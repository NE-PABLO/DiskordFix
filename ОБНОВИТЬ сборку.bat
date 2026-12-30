@echo off
chcp 65001 >nul
:: DiscordFix 11.0 updater - GitHub Releases (NE-PABLO/DiskordFix)
title DiscordFix Updater
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\update.ps1"
echo:
pause