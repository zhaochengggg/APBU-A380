@echo off
setlocal
chcp 65001 >nul
echo A380 CabinLab  -  standalone demo 27472029
echo F4 rotate  /  F5 cargo  /  F6 standby  /  F7 admit  /  F8 status  /  F9 doors and roof  /  F10 cargo stair escape
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -File "%~dp0CabinLab\src\play.ps1" -Pick
if errorlevel 1 (
  pause
  exit /b 1
)
endlocal
