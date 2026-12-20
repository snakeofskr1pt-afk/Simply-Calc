@echo off
chcp 65001 >nul
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*tray_windows.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
timeout /t 1 >nul
start "" wscript.exe "%~dp0tray_windows.vbs"
echo Tray restarted. Hotkeys: Alt+C / Alt+Shift+C / Alt+Ctrl+C.
timeout /t 3 >nul
