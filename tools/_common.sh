# Shared setup for tools/*.sh. Source it; don't run it.
# Sets ROOT and GODOT, cds to the project root, warns on a Godot version mismatch.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"
cd "$ROOT" || exit 2

# Lines Godot prints for script/engine errors. Exit codes alone are not reliable.
ERR_PATTERN='SCRIPT ERROR|Parse Error|ERROR:|Failed to load script'

if ! command -v "$GODOT" >/dev/null 2>&1; then
  echo "Godot not found. Put it on PATH as 'godot' or set GODOT=/path/to/godot." >&2
  exit 2
fi

want="$(tr -d '[:space:]' < .godot-version 2>/dev/null)"
have="$("$GODOT" --version 2>/dev/null | head -n1)"
if [[ -n "$want" && "$have" != "$want"* ]]; then
  echo "WARNING: .godot-version says $want but '$GODOT --version' is '$have'" >&2
fi

# .godot/ (import cache, global class list) is not committed. Build it once.
ensure_import() {
  if [[ ! -d .godot ]]; then
    echo "First run: importing project (godot --headless --import)..." >&2
    "$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true
  fi
}

# Absolute or ./relative path -> path relative to ROOT.
rel_path() {
  local p="$1"
  p="${p#"$ROOT"/}"
  p="${p#./}"
  p="${p#res://}"
  printf '%s' "$p"
}
