# Simply Calc — Instructions (English)

## What it is
**Simply Calc** is a small calculator that lives in the system tray (near the clock) and opens as an always-on-top window in the bottom-left corner. Handy for quick math without switching apps.

Calculator window size: compact **9:16** (small, out of the way).

---

## Quick start (1 file)
1. Open the `Simply Cacl` folder.
2. Run **`Start Simply Calc.bat`** (double-click).
3. Done: a tray icon appears, hotkeys work, autorun is enabled.

> That's it. No extra setup needed.

---

## Hotkeys (default)

| Shortcut | Action |
|---|---|
| `Alt + C` | Open/show the calculator (small bottom-left window, always on top) |
| `Alt + Shift + C` | Draw a screen region (like `Win+Shift+S`), recognize the expression with OCR, and calculate it. The result appears bottom-left and is copied to the clipboard |
| `Alt + Ctrl + C` | **Voice mode**: say the expression out loud — the calculator listens, calculates, and speaks the answer |

### How "calculate from screen" works (Alt+Shift+C)
1. Press `Alt + Shift + C` — the screen dims, like the `Win+Shift+S` snipping tool.
2. Drag a rectangle around the expression in any app (browser, notepad, messenger, etc.), e.g. `(25+5)*3`.
3. Release the mouse — OCR reads the text, evaluates it, shows the result bottom-left, and copies the answer to the clipboard.
4. `Esc` — cancel the selection.

> On Linux this hotkey still uses the old behavior (calculates already-selected text via `--calc-selection`), without the OCR overlay.

### How voice mode works (Alt+Ctrl+C)
1. Press `Alt + Ctrl + C`.
2. Say the expression in Ukrainian or English: `два плюс два`, `two plus two`.
3. The calculator (local Whisper) recognizes it, calculates it, and speaks the answer back (also shows and copies it).

> Whisper runs offline after installation. If it is missing, run `Install Voice (Whisper).bat` to download the engine and model, enable autorun, and start the tray. Without Whisper, the built-in Windows SAPI is used (English only).

Supported: `+ - * / ( ) . , %` (e.g. `1000*15%`).

---

## Autorun
After running `Start Simply Calc.bat`, autorun is already enabled (Simply Calc starts with Windows and stays in the tray).

- **Enable manually:** run `install_autorun_windows.bat`, or right-click the tray icon → "Autorun with Windows" (Автозапуск з Windows).
- **Disable:** run `uninstall_autorun_windows.bat` or uncheck it in the tray menu.

Autorun is stored in `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` (current user only, no admin rights required).

---

## Tray icon (near the clock)
- Double-click the icon — open the calculator.
- Right-click — menu:
  - Open calculator (Alt+C)
  - Calculate selected (Alt+Shift+C)
  - Calculate and speak (Alt+Ctrl+C)
  - Autorun with Windows (checkbox)
  - Exit

---

## Voice mode (Alt+Ctrl+C)
`Alt + Ctrl + C` is a voice calculator: you say the expression, it answers by voice.

- Recognition: built-in Windows Speech Recognition (`System.Speech.Recognition`).
- Speech output: built-in Windows TTS (`System.Speech.Synthesis`).
- Requires a microphone and microphone permission.
- For best recognition in your language, install the corresponding Windows speech/language pack (Settings → Time & language → Language & region / Speech). Basic English expressions like "two plus two" usually work out of the box.
- Add TTS voices: **Settings → Time & language → Speech → Manage voices / Add voices**.

If nothing is recognized, the app shows a hint and does not break anything.

Error notifications are limited to once per minute and stop once the error is gone.

---

## Troubleshooting

**Hotkeys don't work:**
- The shortcut may already be taken by another program. Close apps that might capture `Alt+C` / `Alt+Shift+C` / `Alt+Ctrl+C` and run `Start Simply Calc.bat` again.
- Make sure the tray app is running (icon near the clock). If not — run `tray_windows.vbs`.

**Calculator doesn't open:**
- **Microsoft Edge** or **Google Chrome** is required for app-mode window. If neither is installed, it falls back to the default browser.

**Alt+Shift+C doesn't calculate anything:**
- Draw the rectangle around just the expression; don't include extra words.
- Only simple math expressions are supported: numbers, `+ - * / ( ) % . ,` (also `× ÷ −`).
- If the text is small, select a bigger area or zoom the page in.

**You moved the folder and it stopped working:**
- Just run `Start Simply Calc.bat` again from the new location (it updates autorun to the new path).

---

## Files (what's what)
- `Start Simply Calc.bat` — **main file**: starts everything at once (tray + hotkeys + autorun).
- `tray_windows.vbs` / `tray_windows.ps1` — tray app and hotkeys.
- `launch_always_on_top.vbs` / `launch.ps1` — open calculator always-on-top.
- `launch.vbs` / `launch.ps1` — open calculator (normal window).
- `index.html`, `style.css`, `app.js` — calculator UI.
- `main.go` — local server (for Go / cross-platform run).
- `install_autorun_windows.bat` / `uninstall_autorun_windows.bat` — autorun on/off.

## Linux
X11 (needs `xbindkeys xdotool xclip libnotify`):
```bash
chmod +x SETUP_LINUX.sh
./SETUP_LINUX.sh
```
This creates an autostart entry and listens for `Alt+C`, `Alt+Shift+C`, `Alt+Ctrl+C`.

On Wayland/Hyprland/GNOME/KDE bind hotkeys in your DE/WM settings:
- `Alt+C` → `/path/to/Simply Cacl/launch.sh`
- `Alt+Shift+C` → `/path/to/Simply Cacl/tray_linux.sh --calc-selection`
- `Alt+Ctrl+C` → `/path/to/Simply Cacl/tray_linux.sh --calc-selection-speak`

**Important for voice:** Whisper supports Ukrainian and English. The built-in Windows SAPI on this PC has only English recognizers (en-US / en-GB), so it is only a fallback.
