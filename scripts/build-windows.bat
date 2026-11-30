@echo off
setlocal
title SAFAR - Verify ^& Build
call "%~dp0_flutter-setup.bat"
if errorlevel 1 goto :fail

echo [1/4] Running Flutter static analysis ...
call flutter analyze
if errorlevel 1 goto :fail

echo [2/4] Running Flutter tests ...
call flutter test --no-test-assets
if errorlevel 1 goto :fail

echo [3/4] Running Python backend tests ...
if exist ".venv\Scripts\python.exe" (
  ".venv\Scripts\python.exe" -m unittest discover -s backend -p "test_*.py" -v
  if errorlevel 1 goto :fail
) else (
  echo Skipping Python tests ^(no .venv found^).
)

if /i "%~1"=="check" (
  echo [4/4] Checks passed ^(APK build skipped via "check" argument^).
  exit /b 0
)

echo [4/4] Building debug APK ...
call flutter build apk --debug
if errorlevel 1 (
  echo.
  echo APK build failed. If Windows Smart App Control blocked impellerc.exe ^(OS error 4551^),
  echo run "scripts\build-windows.bat check" for analyze + tests, or "scripts\start-windows.bat" to run in browser.
  goto :fail
)

echo All checks and APK build succeeded.
exit /b 0

:fail
echo.
echo Build/verification failed.
if /i not "%SAFAR_NO_PAUSE%"=="1" pause
exit /b 1
