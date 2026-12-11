#!/usr/bin/env bash
# Headless Web export to build/web/. Needs an export preset named "Web" in
# export_presets.cfg and the matching export templates installed.
# Serve locally with:  python3 -m http.server -d build/web 8000
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

if ! grep -q '^name="Web"' export_presets.cfg 2>/dev/null; then
  echo 'No "Web" preset in export_presets.cfg. Create it once in the editor (Project > Export).' >&2
  exit 2
fi
ensure_import
mkdir -p build/web
touch build/.gdignore  # keep Godot from importing the exported PNGs as project assets

# Version stamp: the game reads res://build_info.json (title screen, battle corner, run log).
# Written only for the export and removed after, so editor runs say "dev".
hash="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo nogit)"
if [[ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ]]; then hash="$hash+"; fi
stamp="$hash $(date -u +%Y-%m-%d)"
printf '{"version": "%s"}\n' "$stamp" > "$ROOT/build_info.json"
trap 'rm -f "$ROOT/build_info.json"' EXIT

# The preset exports with the trimmed engine in build/templates/ (tools/build_web_template.py).
# Without it (a fresh checkout), export once with Godot's official template instead.
template="build/templates/web_release_trimmed.zip"
if [[ ! -f "$template" ]]; then
  echo "export: no $template, using the official (larger) template. See tools/build_web_template.py."
  cp export_presets.cfg "$ROOT/.export_presets.cfg.bak"
  trap 'rm -f "$ROOT/build_info.json"; mv -f "$ROOT/.export_presets.cfg.bak" "$ROOT/export_presets.cfg"' EXIT
  sed -i 's|^custom_template/release=.*|custom_template/release=""|' export_presets.cfg
fi

out="$("$GODOT" --headless --path "$ROOT" --export-release "Web" build/web/index.html 2>&1)"
code=$?
echo "$out" | tail -20
if [[ $code -ne 0 ]] || grep -qE "$ERR_PATTERN" <<<"$out" || [[ ! -f build/web/index.html ]]; then
  echo "export: FAILED" >&2
  exit 1
fi
echo "export: OK -> build/web/ ($(du -sh build/web | cut -f1)), build $stamp"
