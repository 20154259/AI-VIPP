@echo off
setlocal

REM Change to the directory of this script
cd /d "%~dp0"

REM Run the PowerShell setup script (create/use venv, install, launch)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup_vipp.ps1"

REM If there was an error, keep the window open so the user can read it
if %ERRORLEVEL% NEQ 0 (
  echo.
  echo Script failed with error code %ERRORLEVEL%.
  pause
)

endlocal
