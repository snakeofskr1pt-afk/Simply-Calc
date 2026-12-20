#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
chmod +x "$DIR/launch.sh" "$DIR/tray_linux.sh"

AUTOSTART_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
mkdir -p "$AUTOSTART_DIR"
cat > "$AUTOSTART_DIR/simply-calc.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Simply Calc
Comment=Calculator hotkeys (Alt+C / Alt+Shift+C / Alt+Ctrl+C)
Exec=$DIR/tray_linux.sh
Terminal=false
X-GNOME-Autostart-enabled=true
DESK

echo "Simply Calc: autostart entry created at $AUTOSTART_DIR/simply-calc.desktop"
echo
echo "Default hotkeys (X11):"
echo "  Alt+C         - open calculator"
echo "  Alt+Shift+C   - calculate selected expression"
echo "  Alt+Ctrl+C    - calculate and speak result"
echo
echo "Starting tray hotkeys now..."
nohup "$DIR/tray_linux.sh" >/dev/null 2>&1 &
disown || true
echo "Done."
