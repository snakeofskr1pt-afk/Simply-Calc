@echo off
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tray_windows.ps1" -UninstallAutorun
echo Simply Calc: автозапуск вимкнено (поточний трей не закрито).
timeout /t 2 >nul
