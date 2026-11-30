@echo off
setlocal
title SAFAR - Wi-Fi IP / Mobile Runner
cd /d "%~dp0.."

call "%~dp0_flutter-setup.bat"
if errorlevel 1 exit /b 1

set "TARGET_IP=%~1"
if not defined TARGET_IP (
  for /f "usebackq delims=" %%I in (`powershell -NoProfile -Command "$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notlike '*VMware*' -and $_.InterfaceAlias -notlike '*vEthernet*' -and $_.InterfaceAlias -notlike '*Bluetooth*' }; $wifi = $ips | Where-Object { $_.InterfaceAlias -like '*Wi-Fi*' -or $_.InterfaceAlias -like '*Wireless*' } | Select-Object -First 1; if (-not $wifi) { $wifi = $ips | Select-Object -First 1 }; if ($wifi) { $wifi.IPAddress }"`) do set "TARGET_IP=%%I"
)
if not defined TARGET_IP set "TARGET_IP=127.0.0.1"

set "TARGET_DEVICE=%~2"
if not defined TARGET_DEVICE set "TARGET_DEVICE=chrome"

set "SAFAR_HOST=0.0.0.0"
echo =========================================================
echo   SAFAR Wi-Fi Network Launcher
echo   Backend (MySQL + Flask): http://%TARGET_IP%:8787
if /i "%TARGET_DEVICE%"=="chrome" (
  echo   Web App (Same Wi-Fi):    http://%TARGET_IP%:8080
) else (
  echo   Target Device (-d):      %TARGET_DEVICE%
)
echo   Note: Allow TCP port 8787 and 8080 in Windows Firewall
echo         if your phone on Wi-Fi cannot connect.
echo =========================================================

netsh advfirewall firewall show rule name="SAFAR Backend 8787" >nul 2>&1 || (
  netsh advfirewall firewall add rule name="SAFAR Backend 8787" dir=in action=allow protocol=TCP localport=8787 >nul 2>&1
  netsh advfirewall firewall add rule name="SAFAR Web 8080" dir=in action=allow protocol=TCP localport=8080 >nul 2>&1
)

if /i "%TARGET_DEVICE%"=="chrome" (
  call "%~dp0start-all-windows.bat" -d chrome --web-hostname %TARGET_IP% --web-port 8080 --dart-define=SAFAR_API_URL=http://%TARGET_IP%:8787
) else (
  call "%~dp0start-all-windows.bat" -d %TARGET_DEVICE% --dart-define=SAFAR_API_URL=http://%TARGET_IP%:8787
)
exit /b %errorlevel%
