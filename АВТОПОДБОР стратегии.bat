@echo off
chcp 65001 >nul
:: DiscordFix 11.1 - automatic preset selection (beta)
title DiscordFix Auto-Select
cd /d "%~dp0"

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting admin rights...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\autoselect.ps1"
echo:
pause