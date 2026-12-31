@echo off
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Instalar-Panel.ps1" -Desinstalar
pause
