@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Simply Calc - Setup

cd /d "%~dp0"

echo ==========================================
echo   Simply Calc - setup (Windows)
echo ==========================================
echo.

echo [1/3] Запуск трея (гарячі клавіші)...
wscript.exe "%~dp0tray_windows.vbs"

echo [2/3] Увімкнення автозапуску...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tray_windows.ps1" -InstallAutorun

echo [3/3] Готово.
echo.
echo Гарячі клавіші (за замовчуванням):
echo   Alt+C         - відкрити калькулятор
echo   Alt+Shift+C   - порахувати виділений приклад
echo   Alt+Ctrl+C    - порахувати і озвучити відповідь
echo.
echo Іконка Simply Calc з'явиться в треї (біля годинника).
echo Щоб вийти - ПКМ по іконці в треї -^> Вийти.
echo.
pause
