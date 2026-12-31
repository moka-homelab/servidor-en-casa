@echo off
title Servidor en casa
chcp 65001 >nul
if not exist "%~dp0instalador\Instalar.ps1" (
  echo Primero extraiga el ZIP: clic derecho, Extraer todo. Luego abra este archivo en la carpeta extraida.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalador\Instalar.ps1" -Simular
