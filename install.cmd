@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-installer.ps1"
if errorlevel 1 ( pause & exit /b 1 )
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0ZeeConvert-AIO.ps1" -Install
pause
