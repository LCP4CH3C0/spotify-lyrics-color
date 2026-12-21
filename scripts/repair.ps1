# Put the Spotify lyrics extensions back after a Spotify update (Windows, spotify.com
# version). Shared by Lyrics Color, Lyrics Study and Audio Visualizer: every repository
# has the same file.
#
# Every Spotify update replaces the files Spicetify changed, so the extensions are gone
# until "spicetify backup apply" runs again. The installer saves a copy of this script
# next to the Spicetify config as spotify-lyrics-repair.ps1 and registers one scheduled
# task, "Spotify lyrics extensions - repair after Spotify update", that runs it hidden
# 30 seconds after you log in to Windows.
#
# It does something only when one of the extensions is enabled and Spotify lost the
# changes:
#   - Spotify was updated: the version of Spotify.exe is not the version of the backup
#     Spicetify made. It runs "spicetify backup apply";
#   - Spotify was reinstalled or repaired in the same version: its original interface
#     file, Apps\xpui.spa, is back (Spicetify replaces it with a folder). It runs
#     "spicetify apply", since the backup of that version is still good.
# Otherwise it exits at once. When it acts, it writes one line to
# spotify-lyrics-repair.log next to the Spicetify config.
#
# The Microsoft Store version does not need it: its "Spotify (Spicetify)" shortcut
# starts Spotify through "spicetify auto", which does the same on every start.
#
# -DryRun says what it would do and changes nothing.
param([switch]$DryRun)

function Repair-SpotifyLyrics {
    $spicetify = $null
    $cmd = Get-Command spicetify -ErrorAction SilentlyContinue
    if ($cmd) { $spicetify = $cmd.Source }
    elseif (Test-Path "$env:LOCALAPPDATA\spicetify\spicetify.exe") { $spicetify = "$env:LOCALAPPDATA\spicetify\spicetify.exe" }
    if (-not $spicetify) { return 'Spicetify not found: nothing to do.' }

    $spotifyExe = Join-Path $env:APPDATA 'Spotify\Spotify.exe'
    if (-not (Test-Path $spotifyExe)) { return 'Spotify from spotify.com not found: nothing to do.' }
    $spotifyVersion = (Get-Item $spotifyExe).VersionInfo.ProductVersion

    $configFile = (& $spicetify -c | Select-Object -Last 1)
    if (-not $configFile -or -not (Test-Path $configFile.Trim())) { return 'Spicetify config not found: nothing to do.' }
    $configFile = $configFile.Trim()

    # [Backup] version = 1.3.14.3042.gfdd7fef95d9f   (Spotify.exe says 1.3.14.3042)
    $backupVersion = ''
    $inBackup = $false
    foreach ($line in (Get-Content -Path $configFile)) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $inBackup = ($Matches[1] -eq 'Backup'); continue }
        if ($inBackup -and $line -match '^\s*version\s*=\s*(\S*)') { $backupVersion = $Matches[1]; break }
    }
    # No backup yet means Spicetify was never applied: not ours to start.
    if (-not $backupVersion) { return 'Spicetify has no backup: nothing to do.' }
    # None of the extensions is enabled (removed by hand): leave Spotify alone.
    if (((& $spicetify config extensions) -join ' ') -notmatch '(lyricsColor|lyricsStudy|audioVisualizer)\.js') { return 'None of the Spotify lyrics extensions is enabled: nothing to do.' }
    $sameVersion = ($backupVersion -eq $spotifyVersion -or $backupVersion.StartsWith("$spotifyVersion."))
    # The official Spotify installer puts xpui.spa back and leaves Spicetify's folder
    # beside it; Spotify then loads the original file and the extensions are gone.
    $original = Test-Path (Join-Path (Split-Path -Parent $spotifyExe) 'Apps\xpui.spa')
    if ($sameVersion -and -not $original) {
        return "Spotify $spotifyVersion has not changed: nothing to do."
    }

    if ($sameVersion) {
        $plan = "Spotify $spotifyVersion was reinstalled (its original files are back): running spicetify apply."
        $commands = @('apply')
    } else {
        $plan = "Spotify was updated ($backupVersion -> $spotifyVersion): running spicetify backup apply."
        $commands = @('backup', 'apply')
    }
    if ($DryRun) { return "Would act. $plan" }

    # An open Spotify is restarted with the extensions. A closed one stays closed.
    $running = [bool](Get-Process -Name Spotify -ErrorAction SilentlyContinue)
    if (-not $running) { $commands += '--no-restart' }
    $output = & $spicetify @commands 2>&1
    $result = if ($LASTEXITCODE -eq 0) { 'done' } else { "failed (exit code $LASTEXITCODE): $(($output | Select-Object -Last 3) -join ' | ')" }

    $log = Join-Path (Split-Path -Parent $configFile) 'spotify-lyrics-repair.log'
    $lines = @(Get-Content -Path $log -ErrorAction SilentlyContinue | Select-Object -Last 49)
    $lines += "$(Get-Date -Format 'yyyy-MM-dd HH:mm') $plan Result: $result"
    Set-Content -Path $log -Value $lines -Encoding UTF8
    return "$plan Result: $result"
}

$message = Repair-SpotifyLyrics
if ($DryRun) { Write-Host $message }
