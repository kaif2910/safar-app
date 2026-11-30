@echo off
call "%~dp0_flutter-setup.bat"
if errorlevel 1 exit /b 1

REM Detect PC Wi-Fi IPv4 (falls back to any active LAN IPv4)
set "SAFAR_LAN_IP="
for /f "usebackq delims=" %%I in (`powershell -NoProfile -Command "$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notlike '*VMware*' -and $_.InterfaceAlias -notlike '*vEthernet*' -and $_.InterfaceAlias -notlike '*Bluetooth*' }; $wifi = $ips | Where-Object { $_.InterfaceAlias -like '*Wi-Fi*' -or $_.InterfaceAlias -like '*Wireless*' } | Select-Object -First 1; if (-not $wifi) { $wifi = $ips | Select-Object -First 1 }; if ($wifi) { $wifi.IPAddress }"`) do set "SAFAR_LAN_IP=%%I"
if not defined SAFAR_HOST set "SAFAR_HOST=0.0.0.0"

REM Ensure Python virtualenv and start Flask+MySQL backend on 0.0.0.0:8787
if exist "backend\app.py" (
  if not exist ".venv\Scripts\python.exe" (
    where python >nul 2>nul && (
      echo Setting up Python backend virtualenv ...
      python -m venv .venv
      call ".venv\Scripts\pip.exe" install -r backend\requirements.txt
    )
  )
  if exist ".venv\Scripts\python.exe" (
    powershell -NoProfile -Command "try { $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8787/health' -UseBasicParsing -TimeoutSec 1; if ($r.Content -match 'python-flask') { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>&1
    if errorlevel 1 (
      echo Starting SAFAR Python Flask backend on http://%SAFAR_HOST%:8787 ...
      if defined SAFAR_LAN_IP echo   Wi-Fi / LAN Backend URL: http://%SAFAR_LAN_IP%:8787
      start /b "" ".venv\Scripts\python.exe" backend\app.py > "build\python_backend.log" 2>&1
      powershell -NoProfile -Command "for ($i=0; $i -lt 15; $i++) { Start-Sleep -Milliseconds 300; try { $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8787/health' -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200) { exit 0 } } catch {} }; exit 1" >nul 2>&1
    )
  )
)

REM If Android ADB is available and a USB device is connected, map 127.0.0.1:8787 directly over USB
set "SAFAR_ADB="
for /f "delims=" %%A in ('where adb 2^>nul') do (
  set "SAFAR_ADB=%%A"
  goto :_got_adb
)
if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "SAFAR_ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
:_got_adb
if defined SAFAR_ADB (
  "%SAFAR_ADB%" reverse tcp:8787 tcp:8787 >nul 2>&1 && echo Android USB tunnel active: adb reverse tcp:8787 tcp:8787
)

set "SAFAR_RUN_ARGS=%*"
if not "%~1"=="" goto :_run_app

set "SAFAR_DEVICE="
set "SAFAR_DEV_JSON=%TEMP%\safar_devices_%RANDOM%.json"
call flutter devices --machine > "%SAFAR_DEV_JSON%" 2>nul
if exist "%SAFAR_DEV_JSON%" (
  findstr /i /c:"\"id\": \"edge\"" "%SAFAR_DEV_JSON%" >nul 2>nul && set "SAFAR_DEVICE=edge"
  findstr /i /c:"\"id\": \"chrome\"" "%SAFAR_DEV_JSON%" >nul 2>nul && set "SAFAR_DEVICE=chrome"
  for /f "usebackq delims=" %%D in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$j=Get-Content -Raw '%SAFAR_DEV_JSON%';$i=$j.IndexOf([char]91);if($i -ge 0){$a=ConvertFrom-Json $j.Substring($i);foreach($d in $a){if($d.targetPlatform -like 'android*'){$d.id;break}}}"`) do set "SAFAR_DEVICE=%%D"
  del "%SAFAR_DEV_JSON%" >nul 2>nul
)
if defined SAFAR_DEVICE set "SAFAR_RUN_ARGS=-d %SAFAR_DEVICE%"

:_run_app
if defined SAFAR_RUN_ARGS (
  echo Launching SAFAR with: flutter run %SAFAR_RUN_ARGS%
) else (
  echo Launching SAFAR with: flutter run
)
call flutter run %SAFAR_RUN_ARGS%
set "RUN_ERR=%errorlevel%"
if not "%RUN_ERR%"=="0" (
  echo.
  echo Note: If Flutter crashed on impellerc.exe ^(OS error 4551 / Application Control policy^),
  echo Windows Smart App Control is blocking Flutter's unsigned shader compiler ^(impellerc.exe^).
  echo You can still verify the app via "scripts\build-windows.bat check" ^(analyze + tests^).
)
exit /b %RUN_ERR%
