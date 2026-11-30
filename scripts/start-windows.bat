@echo off
setlocal
title SAFAR - Start App
call "%~dp0_flutter-run.bat" %*
if errorlevel 1 (
  echo.
  echo Failed to start SAFAR.
  if /i not "%SAFAR_NO_PAUSE%"=="1" pause
  exit /b 1
)
exit /b 0
