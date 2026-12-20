#!/usr/bin/env bash
set -euo pipefail

# Simply Calc tray/hotkey helper for Linux (X11).
# - Alt+C: open calculator (launch.sh)
# - Alt+Shift+C: copy selection, evaluate, show result notification + copy result
# Needs: xdotool, xclip or wl-paste isn't used here (X11-focused). python3 for safe eval.

DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LAUNCH="$DIR/launch.sh"

need() { command -v "$1" >/dev/null 2>&1 || { echo "Missing: $1" >&2; return 1; }; }

speak_text() {
  local text="$1"
  if command -v spd-say >/dev/null 2>&1; then
    spd-say "$text" 2>/dev/null &
  elif command -v espeak-ng >/dev/null 2>&1; then
    espeak-ng "$text" 2>/dev/null &
  elif command -v espeak >/dev/null 2>&1; then
    espeak "$text" 2>/dev/null &
  elif command -v piper >/dev/null 2>&1; then
    echo "$text" | piper --output-raw 2>/dev/null | aplay -r 22050 -f S16_LE -t raw - 2>/dev/null &
  else
    notify-send "Simply Calc" "Немає TTS. Встанови: espeak-ng або speech-dispatcher (spd-say)" 2>/dev/null || true
  fi
}

if [ "${1:-}" = "--calc-selection" ] || [ "${1:-}" = "--calc-selection-speak" ]; then
  DO_SPEAK=0
  [ "${1:-}" = "--calc-selection-speak" ] && DO_SPEAK=1
  need xdotool
  if command -v xclip >/dev/null 2>&1; then
    old="$(xclip -o -selection clipboard 2>/dev/null || true)"
    xdotool key --clearmodifiers ctrl+c
    sleep 0.12
    sel="$(xclip -o -selection clipboard 2>/dev/null || true)"
  elif command -v xsel >/dev/null 2>&1; then
    old="$(xsel -ob 2>/dev/null || true)"
    xdotool key --clearmodifiers ctrl+c
    sleep 0.12
    sel="$(xsel -ob 2>/dev/null || true)"
  else
    notify-send "Simply Calc" "Потрібен xclip або xsel" 2>/dev/null || echo "Need xclip/xsel" >&2
    exit 1
  fi

  result="$(python3 - "$sel" <<'PY'
import sys, re, math
s = (sys.argv[1] if len(sys.argv)>1 else '').strip()
s = s.replace(',', '.').replace('×','*').replace('÷','/').replace('−','-').replace(':','/')
s = re.sub(r'[=\?\s]+$', '', s)
if not s or len(s) > 200 or not re.fullmatch(r'[0-9\s\+\-\*\/\%\(\)\.]+', s):
    print('')
    raise SystemExit(0)
s = re.sub(r'(\d+(?:\.\d+)?)%', r'(\1/100)', s)
try:
    val = eval(s, {"__builtins__": {}}, {"pi": math.pi, "e": math.e})
    if isinstance(val, (int, float)) and math.isfinite(float(val)):
        if isinstance(val, float) and val.is_integer() and abs(val) < 1e15:
            print(str(int(val)))
        else:
            print(str(round(float(val), 10)).rstrip('0').rstrip('.'))
    else:
        print('')
except Exception:
    print('')
PY
)"

  if [ -n "$result" ]; then
    if command -v xclip >/dev/null 2>&1; then printf '%s' "$result" | xclip -selection clipboard; fi
    notify-send "Simply Calc" "$sel = $result (скопійовано)" 2>/dev/null || echo "$sel = $result"
    if [ "$DO_SPEAK" = "1" ]; then
      speak_text "$result"
    fi
  else
    notify-send "Simply Calc" "Виділи приклад (наприклад 2+2*5) і натисни Alt+Shift+C" 2>/dev/null || echo "No expression"
    # restore clipboard
    if command -v xclip >/dev/null 2>&1; then printf '%s' "$old" | xclip -selection clipboard 2>/dev/null || true; fi
  fi
  exit 0
fi

if [ "${1:-}" = "--open" ]; then
  exec "$LAUNCH"
fi

# Daemon mode: listens for global hotkeys on X11 (no root).
if ! command -v xdotool >/dev/null 2>&1 && ! command -v xbindkeys >/dev/null 2>&1; then
  cat >&2 <<'EOF'
Потрібно для хоткеїв на Linux (X11): xbindkeys + xdotool + xclip + libnotify (notify-send).
Встанови, напр.:
  sudo pacman -S xbindkeys xdotool xclip libnotify   # Arch/Omarchy
  sudo apt install xbindkeys xdotool xclip libnotify-bin
EOF
  exit 1
fi

if command -v xbindkeys >/dev/null 2>&1; then
  CFG="$(mktemp)"
  cat > "$CFG" <<CFG
"$DIR/tray_linux.sh --open"
  Alt + c

"$DIR/tray_linux.sh --calc-selection"
  Alt + Shift + c

"$DIR/tray_linux.sh --calc-selection-speak"
  Alt + Control + c
CFG
  echo "Simply Calc hotkeys active (X11): Alt+C open, Alt+Shift+C calc, Alt+Ctrl+C calc+speak. Ctrl+C to stop."
  exec xbindkeys -n -f "$CFG"
else
  echo "xbindkeys not found. Bind manually:"
  echo "  Alt+C       -> $DIR/launch.sh"
  echo "  Alt+Shift+C -> $DIR/tray_linux.sh --calc-selection"
  exit 1
fi
