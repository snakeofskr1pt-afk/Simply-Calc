@echo off
setlocal
chcp 65001 >nul
title Simply Calc - Install Voice (Whisper)
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_voice.ps1"
echo.
pause
