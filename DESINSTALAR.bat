@echo off
title Servidor en casa
chcp 65001 >nul
if not exist "%~dp0instalador\Desinstalar.ps1" (
  echo Primero extraiga el ZIP: clic derecho, Extraer todo. Luego abra este archivo en la carpeta extraida.
  pause
  exit /b 1
)
net session >nul 2>&1
if errorlevel 1 (
  echo Responda SI en la ventana que aparece.
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalador\Desinstalar.ps1"
pause
