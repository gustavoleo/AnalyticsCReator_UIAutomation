@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-display-map-45.ps1" %*
exit /b %ERRORLEVEL%
