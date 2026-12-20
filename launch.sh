#!/usr/bin/env bash
set -euo pipefail

# Simply Calc launcher for Linux.
# Opens the UI in Chrome/Chromium app-mode (small window, bottom-left).
# Fallback: default browser.

DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INDEX="$DIR/index.html"

WIDTH="${WIDTH:-340}"
HEIGHT="${HEIGHT:-620}"
MARGIN="${MARGIN:-16}"

if [ ! -f "$INDEX" ]; then
  echo "Не знайдено index.html поруч зі скриптом." >&2
  exit 1
fi

# Bottom-left position (best effort; works on X11). On Wayland many WMs ignore --window-position.
X="$MARGIN"
Y="$MARGIN"
if command -v xdotool >/dev/null 2>&1; then
  # xdotool getdisplaygeometry gives WIDTH HEIGHT
  read -r SW SH <<<"$(xdotool getdisplaygeometry 2>/dev/null || echo '1920 1080')"
  Y=$(( SH - HEIGHT - MARGIN - 48 ))
  if [ "$Y" -lt 0 ]; then Y="$MARGIN"; fi
fi

BROWSER=""
for c in google-chrome-stable google-chrome chromium-browser chromium microsoft-edge-stable microsoft-edge brave-browser; do
  if command -v "$c" >/dev/null 2>&1; then BROWSER="$c"; break; fi
done

URI="file://$INDEX"
PROFILE="${XDG_CACHE_HOME:-$HOME/.cache}/simply-calc-profile"
mkdir -p "$PROFILE"

if [ -n "$BROWSER" ]; then
  "$BROWSER" \
    --app="$URI" \
    --window-size="$WIDTH,$HEIGHT" \
    --window-position="$X,$Y" \
    --user-data-dir="$PROFILE" \
    --no-first-run \
    --no-default-browser-check \
    >/dev/null 2>&1 &
  disown || true
  exit 0
fi

# Fallback
if command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$URI" >/dev/null 2>&1 &
else
  echo "Відкрий у браузері: $URI"
fi
