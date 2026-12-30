@echo off
chcp 65001 >nul
:: DiscordFix 11.5 - БЫСТРАЯ НАСТРОЙКА: лучший конфиг + выбор запуска (просто запустить / в автозапуск)
title DiscordFix Быстрая настройка
cd /d "%~dp0"

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Запрашиваю права администратора...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

powershell -NoProfile -Command "if ($PSVersionTable.PSVersion.Major -ge 3) { exit 0 } else { exit 1 }" >nul 2>&1
if %errorlevel% neq 0 (
    echo [ОШИБКА] Требуется PowerShell 3.0 или новее.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\quicksetup.ps1"
echo:
pause