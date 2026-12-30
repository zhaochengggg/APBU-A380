@echo off
setlocal
chcp 65001 >nul
echo A380 CabinLab  -  standalone demo 27472029
echo E interact or unstrap  /  Left click load or take  /  Q drop  /  W,S climb  /  Space let go
echo F4 turn  /  F5 cargo  /  F6 standby  /  F7 admit  /  F8 status  /  F9 interact  /  F10 stair escape
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -File "%~dp0CabinLab\src\play.ps1" -Pick
if errorlevel 1 (
  pause
  exit /b 1
)
endlocal
