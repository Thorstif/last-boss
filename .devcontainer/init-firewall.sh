#!/bin/bash
# Outbound firewall for the Claude Code sandbox: default-deny, then allow only the hosts the
# work needs (Anthropic API, GitHub, npm, PyPI). Same approach as Anthropic's reference
# devcontainer. Run as root at every container start (devcontainer.json: postStartCommand).
#
# Why: with permission prompts skipped, a prompt injection in a downloaded asset or web page
# must not be able to send data anywhere. Everything not listed here is rejected.
set -euo pipefail
IFS=$'\n\t'

# Hosts to allow. Add one per line; each is resolved to its IPv4 addresses at start-up.
ALLOWED_DOMAINS=(
  api.anthropic.com
  statsig.anthropic.com
  console.anthropic.com
  claude.ai
  sentry.io
  registry.npmjs.org
  pypi.org
  files.pythonhosted.org
  # VS Code server and extensions, needed when attached from VS Code.
  marketplace.visualstudio.com
  vscode.blob.core.windows.net
  update.code.visualstudio.com
)

# 1. Keep Docker's internal DNS rules, then start from an empty rule set.
DOCKER_DNS_RULES=$(iptables-save -t nat | grep "127\.0\.0\.11" || true)
iptables -F
iptables -X
iptables -t nat -F
iptables -t nat -X
iptables -t mangle -F
iptables -t mangle -X
ipset destroy allowed-domains 2>/dev/null || true
if [ -n "$DOCKER_DNS_RULES" ]; then
  iptables -t nat -N DOCKER_OUTPUT 2>/dev/null || true
  iptables -t nat -N DOCKER_POSTROUTING 2>/dev/null || true
  echo "$DOCKER_DNS_RULES" | xargs -L 1 iptables -t nat
fi

# 2. Always allowed: DNS, and loopback (dev servers, the dev bridge).
iptables -A OUTPUT -p udp --dport 53 -j ACCEPT
iptables -A INPUT -p udp --sport 53 -j ACCEPT
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# 3. The allow-list: GitHub's published ranges plus the resolved domains.
ipset create allowed-domains hash:net

echo "Fetching GitHub IP ranges..."
gh_ranges=$(curl -fsS --connect-timeout 10 https://api.github.com/meta)
if ! echo "$gh_ranges" | jq -e '.web and .api and .git' >/dev/null; then
  echo "ERROR: GitHub meta response is missing web/api/git ranges" >&2
  exit 1
fi
while read -r cidr; do
  if [[ ! "$cidr" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}/[0-9]{1,2}$ ]]; then
    echo "ERROR: unexpected range from GitHub: $cidr" >&2
    exit 1
  fi
  ipset add -exist allowed-domains "$cidr"
done < <(echo "$gh_ranges" | jq -r '(.web + .api + .git)[]' | grep -v ':' | aggregate -q)

for domain in "${ALLOWED_DOMAINS[@]}"; do
  echo "Resolving $domain..."
  ips=$(dig +short A "$domain" | grep -E '^[0-9]{1,3}(\.[0-9]{1,3}){3}$' || true)
  if [ -z "$ips" ]; then
    echo "ERROR: could not resolve $domain" >&2
    exit 1
  fi
  while read -r ip; do
    ipset add -exist allowed-domains "$ip"
  done <<<"$ips"
done

# 4. Let the host network in and out, so a phone on the LAN can reach a served build.
HOST_IP=$(ip route | awk '/default/ {print $3; exit}')
if [ -z "$HOST_IP" ]; then
  echo "ERROR: could not detect the host network" >&2
  exit 1
fi
HOST_NETWORK=$(echo "$HOST_IP" | sed 's/\.[0-9]*$/.0\/24/')
iptables -A INPUT -s "$HOST_NETWORK" -j ACCEPT
iptables -A OUTPUT -d "$HOST_NETWORK" -j ACCEPT

# 5. Default-deny, then allow replies and the allow-list.
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT DROP
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -m set --match-set allowed-domains dst -j ACCEPT
# Fail fast instead of hanging on anything else.
iptables -A OUTPUT -j REJECT --reject-with icmp-admin-prohibited

# 6. Prove it: a host that is not listed must be unreachable, a listed one must work.
echo "Verifying firewall..."
if curl --connect-timeout 5 -s https://example.com >/dev/null 2>&1; then
  echo "ERROR: example.com is reachable, the firewall is not blocking" >&2
  exit 1
fi
if ! curl --connect-timeout 5 -fs https://api.github.com/zen >/dev/null 2>&1; then
  echo "ERROR: api.github.com is unreachable, the allow-list is wrong" >&2
  exit 1
fi
echo "Firewall active: only the allow-listed hosts are reachable."
