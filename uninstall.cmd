@echo off
rem Double-click uninstaller. Runs scripts\uninstall.ps1 without changing the PowerShell policy.
rem The window waits for a key at the end, so the result can be read.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\uninstall.ps1"
echo.
pause
