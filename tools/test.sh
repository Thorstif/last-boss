#!/usr/bin/env bash
# Run GUT unit tests headlessly.
#   tools/test.sh                          all of tests/unit
#   tools/test.sh tests/unit/combat        one directory
#   tools/test.sh tests/unit/test_x.gd     one file
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

if [[ ! -f addons/gut/gut_cmdln.gd ]]; then
  echo "GUT is not installed (addons/gut). See the battleplan, phase 1." >&2
  exit 2
fi
ensure_import

target="res://$(rel_path "${1:-tests/unit}")"
if [[ "$target" == *.gd ]]; then
  selector=(-gtest="$target")
else
  selector=(-gdir="$target")
fi

"$GODOT" --headless --path "$ROOT" -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "${selector[@]}" -gexit
