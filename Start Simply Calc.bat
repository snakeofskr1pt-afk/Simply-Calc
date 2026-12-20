@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Simply Calc
cd /d "%~dp0"

echo Stopping old Simply Calc tray...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*tray_windows.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
timeout /t 1 >nul

echo Starting tray...
start "" wscript.exe "%~dp0tray_windows.vbs"

echo Enabling autorun...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tray_windows.ps1" -InstallAutorun >nul 2>nul

echo Done. Hotkeys: Alt+C open / Alt+Shift+C calculate / Alt+Ctrl+C voice.
echo You can close this window.
timeout /t 4 >nul
