@echo off
setlocal enabledelayedexpansion

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0prepare-capture-map-45.ps1"
set "EXIT_CODE=!ERRORLEVEL!"

exit /b !EXIT_CODE!
