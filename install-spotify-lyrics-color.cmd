@echo off
rem Spotify Lyrics Color - installer for Windows.
rem Works inside the project folder or as a single downloaded file:
rem without the folder, it fetches the installer script from GitHub.
if exist "%~dp0scripts\install.ps1" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1"
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; iwr -useb https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.ps1 | iex"
)
echo.
pause
