# Simply Calc

Маленький калькулятор (9:16), UI на HTML/CSS/JS + простий Go-сервер.

## Швидкий запуск (Windows, рекомендовано)

Запусти `tray_windows.vbs` — з'явиться іконка в треї.

**Гарячі клавіші:**
- `Alt+C` — відкрити калькулятор (маленьке вікно знизу зліва, поверх усіх)
- `Alt+Shift+C` — виділити область екрана (як `Win+Shift+S`), розпізнати приклад OCR і порахувати його (результат копіюється в буфер)
- `Alt+Ctrl+C` — **голосовий ввід**: скажи приклад уголос, калькулятор порахує і озвучить відповідь

**Автозапуск:** ПКМ по іконці в треї → «Автозапуск з Windows» (або запусти `install_autorun_windows.bat`).
Вимкнути автозапуск: `uninstall_autorun_windows.bat`.

### Голос (Alt+Ctrl+C)
- **Whisper (рекомендовано):** локальний офлайн-рушій `whisper.cpp` + багатомовна модель `ggml-base.bin`. Розуміє українську та англійську: `два плюс два`, `two plus two`.
- **Автоінсталятор:** якщо папки `whisper` ще немає — запусти `Install Voice (Whisper).bat`. Він завантажить рушій (~9 МБ) і модель (~141 МБ), розпакує все в `whisper`, увімкне автозапуск і запустить трей. Якщо рушій уже в папці, повторно нічого не качається.
- Якщо Whisper відсутній, використовується вбудований Windows SAPI (на цьому ПК він розуміє лише англійську: `two plus two`).
- Озвучення відповіді: `System.Speech.Synthesis`; потрібен мікрофон і дозволи на нього.
- Linux: `--calc-selection-speak` озвучує вже виділений/порахований результат через `spd-say`/`espeak-ng` (повноцінний voice-input на Linux не вбудовано).

## Запуск без трея

- Windows: `launch_always_on_top.vbs` (поверх усіх) / `launch.vbs`
- Linux: `./launch.sh`
- Універсально (потрібен Go): `go run .`

## Linux (гарячі клавіші)

X11 (потрібні `xbindkeys xdotool xclip libnotify`):
```bash
chmod +x tray_linux.sh launch.sh
./tray_linux.sh
```
Слухає `Alt+C` (відкрити), `Alt+Shift+C` (порахувати), `Alt+Ctrl+C` (порахувати + озвучити).

Wayland/Hyprland/GNOME/KDE: прив'яжи хоткеї в налаштуваннях свого середовища:
- `Alt+C` → `/шлях/до/Simply Cacl/launch.sh`
- `Alt+Shift+C` → `/шлях/до/Simply Cacl/tray_linux.sh --calc-selection` (Linux: виділений текст, без OCR-рамки)
- `Alt+Ctrl+C` → `/шлях/до/Simply Cacl/tray_linux.sh --calc-selection-speak`

## Файли
- `index.html`, `style.css`, `app.js` — UI
- `main.go`, `go.mod` — локальний сервер (static + open browser)
- `launch*.vbs/.ps1`, `launch.sh` — лончери
- `tray_windows.vbs/.ps1` — трей + гарячі клавіші + автозапуск + TTS (Windows)
- `tray_linux.sh` — гарячі клавіші/обчислення/TTS (Linux/X11)
- `Install Voice (Whisper).bat`, `install_voice.ps1`, `whisper/`, `voice_words.json` — автоінсталятор і локальний голосовий рушій Whisper

> Папку можна переносити — шляхи відносні.

Voice recognition depends on installed Windows speech engines (this PC: en-US/en-GB only). Use English expressions for Alt+Ctrl+C.
