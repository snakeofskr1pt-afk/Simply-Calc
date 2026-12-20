@echo off
setlocal
cd /d "%~dp0"
wscript.exe "%~dp0tray_windows.vbs"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tray_windows.ps1" -InstallAutorun
echo Simply Calc: трей запущено + автозапуск увімкнено.
timeout /t 2 >nul
