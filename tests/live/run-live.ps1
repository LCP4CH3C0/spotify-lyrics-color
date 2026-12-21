# Live test of the extension inside the real Spotify (Windows, spotify.com version).
#
#   powershell -ExecutionPolicy Bypass -File tests\live\run-live.ps1 [-Shots <folder>]
#
# Closes Spotify and opens it again with the DevTools port on 127.0.0.1:9222 (and with
# the Chromium switches that keep a covered window drawing, so the test does not need
# Spotify in front), runs live.test.mjs, then closes Spotify and opens it the normal
# way: the debugging port is never left open, because any program on the computer
# could drive Spotify through it.
#
# Needs Node 22 or newer, Spotify logged in, and the extensions applied with Spicetify.
# The music stops: the test plays a song of its own.

param([string]$Shots = (Join-Path $env:TEMP 'lyrics-color-live-shots'))

$spotify = Join-Path $env:APPDATA 'Spotify\Spotify.exe'
if (-not (Test-Path $spotify)) { Write-Host 'Spotify from spotify.com not found.' -ForegroundColor Red; exit 1 }
if (-not (Get-Command node -ErrorAction SilentlyContinue)) { Write-Host 'Node not found.' -ForegroundColor Red; exit 1 }

function Stop-Spotify {
    Get-Process Spotify -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 20 -and (Get-Process Spotify -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
}

Stop-Spotify
Start-Process $spotify -ArgumentList '--remote-debugging-port=9222', '--remote-allow-origins=http://127.0.0.1', '--disable-backgrounding-occluded-windows', '--disable-renderer-backgrounding', '--disable-background-timer-throttling'
$ready = $false
for ($i = 0; $i -lt 60 -and -not $ready; $i++) {
    Start-Sleep -Milliseconds 500
    try { $ready = [bool]((Invoke-WebRequest -UseBasicParsing -TimeoutSec 2 'http://127.0.0.1:9222/json').Content -match 'xpui') } catch { }
}
if (-not $ready) { Write-Host 'Spotify did not open the debugging port.' -ForegroundColor Red; Stop-Spotify; Start-Process $spotify; exit 1 }

& node (Join-Path $PSScriptRoot 'live.test.mjs') $Shots
$code = $LASTEXITCODE

Start-Sleep -Seconds 3
Stop-Spotify
Start-Process $spotify
exit $code
