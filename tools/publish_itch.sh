#!/usr/bin/env bash
# Builds the itch.io upload and, with --push, uploads it with butler (itch.io's CLI).
#
#   tools/publish_itch.sh            export + build/itch/last-boss-web-<commit>.zip (upload by hand)
#   tools/publish_itch.sh --push     the same, then: butler push build/web <ITCH_TARGET>:html5
#
# For --push: butler on PATH, logged in once with `butler login`, and ITCH_TARGET set to
# "<itch username>/<game page slug>". The game page must already exist on itch.io (butler cannot
# create it). See docs/itch.md.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

push=false
[[ "${1:-}" == "--push" ]] && push=true

if $push; then
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "publish: commit your changes first, so the build stamp names a real commit." >&2
    exit 2
  fi
  if [[ -z "${ITCH_TARGET:-}" ]]; then
    echo 'publish: set ITCH_TARGET="<user>/<game>" (your itch.io page).' >&2
    exit 2
  fi
  if ! command -v butler >/dev/null; then
    echo "publish: butler is not on PATH. See docs/itch.md." >&2
    exit 2
  fi
fi

bash "$ROOT/tools/export_web.sh" || exit 1

version="$(git rev-parse --short HEAD 2>/dev/null || echo nogit)"
mkdir -p build/itch
zip_path="build/itch/last-boss-web-$version.zip"
# itch.io wants index.html at the zip's root. Python's zipfile, because Git Bash has no `zip`.
python - "build/web" "$zip_path" <<'PY' || exit 1
import os, sys, zipfile
src, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
    for name in sorted(os.listdir(src)):
        archive.write(os.path.join(src, name), name)
print(f"zip: {out} ({os.path.getsize(out) / 1e6:.1f} MB)")
PY

if $push; then
  # butler diffs against the last upload, so later pushes only send what changed.
  butler push build/web "$ITCH_TARGET:html5" --userversion "$version" || exit 1
  butler status "$ITCH_TARGET:html5"
fi
