@echo off
if "%SAFAR_SETUP_DONE%"=="1" exit /b 0
cd /d "%~dp0.."

where flutter >nul 2>nul || (
  if exist "C:\flutter\bin\flutter.bat" (
    set "PATH=C:\flutter\bin;%PATH%"
  ) else (
    echo Flutter not found in PATH. Install from https://docs.flutter.dev/get-started/install/windows
    exit /b 1
  )
)

for /f "delims=" %%F in ('where flutter') do (
  set "FLUTTER_BIN=%%~dpF"
  goto :_got_flutter_bin
)
:_got_flutter_bin
set "PATH=%FLUTTER_BIN%;%PATH%"

if not exist "android\app" (
  call flutter create . --project-name safar --platforms=android,windows,web --org in.safar --no-overwrite
  if errorlevel 1 exit /b 1
)
if not exist "web\index.html" (
  call flutter create . --project-name safar --platforms=android,windows,web --org in.safar --no-overwrite
  if errorlevel 1 exit /b 1
)

call flutter pub get
if errorlevel 1 exit /b 1
set "SAFAR_SETUP_DONE=1"
exit /b 0
