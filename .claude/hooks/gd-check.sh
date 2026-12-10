#!/usr/bin/env bash
# PostToolUse hook (Edit|Write): check the Godot file Claude just touched.
#   .gd          -> headless parse check (+ gdlint), via tools/check.sh
#   .tscn/.tres  -> load (and instantiate) it headlessly
# On failure: print the errors to stderr and exit 2, which hands them back to Claude.
set -uo pipefail

input="$(cat)"
file="$(jq -r '.tool_input.file_path // empty' <<<"$input" 2>/dev/null)"
[[ -z "$file" ]] && exit 0

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
file="${file//\\//}"   # Windows paths arrive with backslashes
root="${root//\\//}"
rel="${file#"$root"/}"
case "$rel" in
  addons/*|.godot/*|.test_traces/*|.dev_bridge/*) exit 0 ;;
esac
godot_bin="${GODOT:-godot}"
command -v "$godot_bin" >/dev/null 2>&1 || exit 0   # no Godot here: don't block edits

case "$rel" in
  *.gd)
    out="$("$root/tools/check.sh" "$rel" 2>&1)" || {
      echo "Godot check failed for $rel:" >&2
      echo "$out" | tail -40 >&2
      exit 2
    }
    ;;
  *.tscn|*.tres)
    out="$("$godot_bin" --headless --path "$root" -s res://tools/ci/load_resource.gd -- "$rel" 2>&1)"
    code=$?
    if [[ $code -ne 0 ]] || grep -qE 'SCRIPT ERROR|Parse Error|ERROR:' <<<"$out"; then
      echo "Godot could not load $rel after your edit:" >&2
      echo "$out" | grep -E -A3 'SCRIPT ERROR|Parse Error|ERROR:|FAILED' | head -40 >&2
      exit 2
    fi
    ;;
esac
exit 0
