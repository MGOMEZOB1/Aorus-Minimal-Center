@echo off
title Desinstalador - Aorus Minimal Center
echo Desinstalando Aorus Minimal Center...
rmdir /S /Q "%LOCALAPPDATA%\AorusMinimalCenter" 2>nul
del /F /Q "%USERPROFILE%\Desktop\Aorus Minimal Center.lnk" 2>nul
del /F /Q "%APPDATA%\Microsoft\Windows\Start Menu\Programs\Aorus Minimal Center.lnk" 2>nul
echo [OK] Aorus Minimal Center desinstalado por completo.
pause
