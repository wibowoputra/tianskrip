@echo off
setlocal
where bash >nul 2>&1
if errorlevel 1 (
  echo ERROR: bash was not found. Install Git for Windows / Git Bash first.
  exit /b 1
)
bash "%~dp0flow.sh" %*
exit /b %ERRORLEVEL%
