#!/usr/bin/env bash
# Parse-check GDScript headlessly (plus gdlint when installed).
#   tools/check.sh              every .gd outside addons/
#   tools/check.sh --changed    only .gd files modified or untracked in git
#   tools/check.sh FILE...      specific files
# Warnings promoted to errors in project.godot (e.g. untyped_declaration) fail here too.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
ensure_import

files=()
if [[ "${1:-}" == "--changed" ]]; then
  mapfile -t files < <({ git diff --name-only HEAD -- '*.gd'; git ls-files --others --exclude-standard -- '*.gd'; } 2>/dev/null | sort -u)
elif [[ $# -gt 0 ]]; then
  for f in "$@"; do files+=("$(rel_path "$f")"); done
else
  mapfile -t files < <(find . -name '*.gd' -not -path './addons/*' -not -path './.godot/*' \
    -not -path './.test_traces/*' -not -path './.dev_bridge/*' | sed 's|^\./||' | sort)
fi

fail=0
checked=0
for f in "${files[@]}"; do
  [[ -f "$f" && "$f" != addons/* ]] || continue
  checked=$((checked + 1))
  out="$("$GODOT" --headless --path "$ROOT" --check-only --script "res://$f" 2>&1)"
  code=$?
  if [[ $code -ne 0 ]] || grep -qE "$ERR_PATTERN" <<<"$out"; then
    echo "FAIL $f"
    grep -E -A4 "$ERR_PATTERN" <<<"$out" | head -40
    fail=1
  fi
done

if command -v gdlint >/dev/null 2>&1 && [[ $checked -gt 0 ]]; then
  lint_files=()
  for f in "${files[@]}"; do [[ -f "$f" && "$f" != addons/* ]] && lint_files+=("$f"); done
  gdlint "${lint_files[@]}" || fail=1
fi

if [[ $fail -eq 0 ]]; then echo "check: OK ($checked files)"; fi
exit $fail
