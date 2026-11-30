@echo off
setlocal
title SAFAR - Start MySQL + Python Backend + App
REM ---- Edit these if your MySQL setup is different ----
set SAFAR_DB_USER=root
set SAFAR_DB_PASS=2805
set SAFAR_DB_HOST=127.0.0.1
set SAFAR_DB_PORT=3306
set SAFAR_DB_NAME=safar
set MYSQLSVC=MySQL80
REM -------------------------------------------------------

cd /d "%~dp0.."

echo [1/4] Checking MySQL service %MYSQLSVC% ...
sc query "%MYSQLSVC%" | find "RUNNING" >nul 2>&1
if errorlevel 1 (
  echo Starting MySQL service %MYSQLSVC% ...
  net start "%MYSQLSVC%" >nul 2>&1
  sc query "%MYSQLSVC%" | find "RUNNING" >nul 2>&1
  if errorlevel 1 (
    net session >nul 2>&1 || (
      echo Requesting administrator privileges to start %MYSQLSVC% ...
      powershell -NoProfile -Command "Start-Process '%~f0' -Verb RunAs"
      exit /b
    )
    echo MySQL service "%MYSQLSVC%" is not running. Check the service name in Windows "Services" and edit MYSQLSVC in this file.
    if /i not "%SAFAR_NO_PAUSE%"=="1" pause
    exit /b 1
  )
) else (
  echo MySQL service %MYSQLSVC% is already running.
)

echo [2/4] Ensuring SAFAR MySQL schema ...
set "MYSQL_EXE="
for /f "delims=" %%M in ('where mysql 2^>nul') do (
  set "MYSQL_EXE=%%M"
  goto :_got_mysql
)
if exist "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" set "MYSQL_EXE=C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
:_got_mysql
if not defined MYSQL_EXE (
  echo mysql.exe not in PATH. Add MySQL "bin" folder to PATH.
  if /i not "%SAFAR_NO_PAUSE%"=="1" pause
  exit /b 1
)
set "MYSQL_PWD=%SAFAR_DB_PASS%"
"%MYSQL_EXE%" -u"%SAFAR_DB_USER%" < "database\safar_mysql_schema.sql"
if errorlevel 1 (
  set "MYSQL_PWD="
  echo Could not connect/apply MySQL schema. Check SAFAR_DB_USER/SAFAR_DB_PASS.
  if /i not "%SAFAR_NO_PAUSE%"=="1" pause
  exit /b 1
)
set "MYSQL_PWD="

echo [3/4] Preparing Python backend ^& Flutter project ...
call "%~dp0_flutter-setup.bat"
if errorlevel 1 (
  if /i not "%SAFAR_NO_PAUSE%"=="1" pause
  exit /b 1
)

echo [4/4] Starting Python Flask backend + SAFAR app ...
call "%~dp0_flutter-run.bat" %*
if errorlevel 1 (
  echo.
  echo Failed to start SAFAR.
  if /i not "%SAFAR_NO_PAUSE%"=="1" pause
  exit /b 1
)
if /i not "%SAFAR_NO_PAUSE%"=="1" pause
exit /b 0
