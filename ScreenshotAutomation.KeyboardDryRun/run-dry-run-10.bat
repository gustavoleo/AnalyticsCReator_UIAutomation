@echo off
setlocal enabledelayedexpansion

REM Run the PowerShell wrapper script that finds the AnalyticsCreator process
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-dry-run-10.ps1"
set "EXIT_CODE=!ERRORLEVEL!"

exit /b !EXIT_CODE!
