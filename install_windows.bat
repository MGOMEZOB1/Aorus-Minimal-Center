@echo off
title Instalador - Aorus Minimal Center
echo ====================================================
echo   Instalando Aorus Minimal Center para Windows...
echo ====================================================

set "DEST=%LOCALAPPDATA%\AorusMinimalCenter"
if not exist "%DEST%" mkdir "%DEST%"

copy /Y "%~dp0AorusMinimalCenter.ps1" "%DEST%\AorusMinimalCenter.ps1" >nul
if exist "%~dp0app.ico" copy /Y "%~dp0app.ico" "%DEST%\app.ico" >nul

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ws = New-Object -ComObject WScript.Shell; " ^
  "$paths = @(\"$env:USERPROFILE\Desktop\Aorus Minimal Center.lnk\", \"$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Aorus Minimal Center.lnk\"); " ^
  "foreach ($p in $paths) { " ^
  "  $sc = $ws.CreateShortcut($p); " ^
  "  $sc.TargetPath = 'powershell.exe'; " ^
  "  $sc.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"' + $env:LOCALAPPDATA + '\AorusMinimalCenter\AorusMinimalCenter.ps1\"'; " ^
  "  $sc.WorkingDirectory = $env:LOCALAPPDATA + '\AorusMinimalCenter'; " ^
  "  if (Test-Path ($env:LOCALAPPDATA + '\AorusMinimalCenter\app.ico')) { $sc.IconLocation = $env:LOCALAPPDATA + '\AorusMinimalCenter\app.ico,0' }; " ^
  "  $sc.Save() " ^
  "}"

echo.
echo [OK] Aorus Minimal Center instalado correctamente.
echo Acceso directo creado en el Escritorio y en el Menu Inicio.
echo.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%DEST%\AorusMinimalCenter.ps1"
pause

