#!/usr/bin/env bash
# Stop hook: before Claude finishes a turn that changed Godot files, require a clean
# parse check and passing unit tests. Exit 2 sends Claude back to fix them.
# Scenarios are not run here (too slow); the CLAUDE.md definition of done covers them.
set -uo pipefail

input="$(cat)"
# Already continuing because of this hook: let it stop rather than loop.
[[ "$(jq -r '.stop_hook_active // false' <<<"$input" 2>/dev/null)" == "true" ]] && exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
command -v "${GODOT:-godot}" >/dev/null 2>&1 || exit 0

changed="$({ git diff --name-only HEAD -- '*.gd' '*.tscn' '*.tres'; \
             git ls-files --others --exclude-standard -- '*.gd' '*.tscn' '*.tres'; } 2>/dev/null)"
[[ -z "$changed" ]] && exit 0

if ! out="$(tools/check.sh --changed 2>&1)"; then
  echo "Not done yet: parse/lint errors in changed files." >&2
  echo "$out" | tail -40 >&2
  exit 2
fi

if [[ -f addons/gut/gut_cmdln.gd ]] && ! out="$(tools/test.sh 2>&1)"; then
  echo "Not done yet: unit tests are failing." >&2
  echo "$out" | tail -60 >&2
  exit 2
fi
exit 0
