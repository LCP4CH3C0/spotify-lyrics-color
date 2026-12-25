# Live test of the Windows installer, the repair task and the uninstaller (spotify.com version).
#
#   powershell -ExecutionPolicy Bypass -File tests\live\install-repair.ps1
#
# Runs on the real computer and changes it, the way a user would:
#   1. scripts\install.ps1 with the three extensions of the family. Lyrics Color comes
#      from this repository; the other two are "downloaded" from a local copy of
#      GitHub built from the clones next to this one (..\spotify-lyrics-study,
#      ..\spotify-lyrics-audiovisualizer). Then checks the extensions, the copies, the
#      Start menu entries, the scheduled task "Spotify lyrics extensions - repair after
#      Spotify update", and that what Lyrics Color 1.1.0 left is gone;
#   2. a Spotify update, simulated: "spicetify restore" puts back Spotify's original
#      files (what an update does) and the [Backup] version in the Spicetify config is
#      set to an older one (what an update leaves behind). Then the scheduled task
#      itself is started, and it must put the extensions back;
#   2b. Spotify reinstalled in the same version with Spotify's own installer
#      (SpotifySetup.exe, downloaded from download.scdn.co and checked to be signed by
#      Spotify AB). It puts xpui.spa back and leaves Spicetify's folder beside it, and the
#      task must notice that, though the version did not change;
#   3. the installed copy of the uninstaller for Lyrics Color alone: the other two and
#      what they share must stay;
#   3b. the same for the other two: then what they share must be gone too;
#   4. scripts\install.ps1 again with the three, so the computer ends as it started.
#
# Spicetify itself is never removed: the uninstaller runs with
# SPOTIFY_LYRICS_REMOVE_SPICETIFY=no.
#
# Needs Spicetify already installed and applied, and Spotify from spotify.com.
# Spotify is closed and reopened several times. Not for CI.

$ErrorActionPreference = 'Continue'

# The installer and Spicetify refuse to run elevated, so this test would only see them
# refuse, and its own steps would change the Spicetify config for nothing.
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'This PowerShell is running as Administrator. Run the test from a normal PowerShell window.' -ForegroundColor Red
    exit 1
}
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$results = New-Object System.Collections.ArrayList
function Check($name, $ok, $detail = '') {
    [void]$results.Add([pscustomobject]@{ Name = $name; Ok = [bool]$ok })
    $mark = if ($ok) { 'PASS' } else { 'FAIL' }
    $color = if ($ok) { 'Green' } else { 'Red' }
    $line = "$mark  $name"
    if ($detail) { $line += "  ($detail)" }
    Write-Host $line -ForegroundColor $color
}
function Stop-Spotify {
    Get-Process Spotify -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 20 -and (Get-Process Spotify -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
}
function Get-BackupVersion($file) {
    $in = $false
    foreach ($line in (Get-Content $file)) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $in = ($Matches[1] -eq 'Backup'); continue }
        if ($in -and $line -match '^\s*version\s*=\s*(\S*)') { return $Matches[1] }
    }
    return ''
}
function Set-BackupVersion($file, $value) {
    $in = $false
    $out = foreach ($line in (Get-Content $file)) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $in = ($Matches[1] -eq 'Backup') }
        elseif ($in -and $line -match '^(\s*version\s*=\s*)\S*') { $line = "$($Matches[1])$value" }
        $line
    }
    Set-Content -Path $file -Value $out -Encoding UTF8
}
function Hash($path) { if (Test-Path $path) { (Get-FileHash $path).Hash } else { 'missing' } }

$spicetify = (Get-Command spicetify -ErrorAction SilentlyContinue).Source
if (-not $spicetify) { $spicetify = "$env:LOCALAPPDATA\spicetify\spicetify.exe" }
$configFile = (& $spicetify -c | Select-Object -Last 1).Trim()
$configDir = Split-Path -Parent $configFile
$apps = Join-Path $env:APPDATA 'Spotify\Apps'
$taskName = 'Spotify lyrics extensions - repair after Spotify update'
$repairCopy = "$configDir\spotify-lyrics-repair.ps1"
$uninstallCopy = "$configDir\spotify-lyrics-uninstall.ps1"
$family = [ordered]@{ lyricsColor = 'Lyrics Color'; lyricsStudy = 'Lyrics Study'; audioVisualizer = 'Audio Visualizer' }
$env:SPOTIFY_LYRICS_REMOVE_SPICETIFY = 'no'

# A local "GitHub" for the other two extensions, from the clones next to this one.
$projects = Split-Path -Parent $root
$raw = Join-Path $env:TEMP 'spotify-lyrics-test-raw'
Remove-Item $raw -Recurse -Force -ErrorAction SilentlyContinue
foreach ($pair in @(@('spotify-lyrics-study', 'lyricsStudy.js'), @('spotify-lyrics-audiovisualizer', 'audioVisualizer.js'))) {
    $folder = New-Item -ItemType Directory -Force -Path (Join-Path $raw "LCP4CH3C0\$($pair[0])\main\extension")
    Copy-Item (Join-Path $projects "$($pair[0])\extension\$($pair[1])") $folder.FullName
}
function Install-Family {
    $env:SPOTIFY_LYRICS_EXTENSIONS = 'lyricsColor,lyricsStudy,audioVisualizer'
    $env:SPOTIFY_LYRICS_RAW_BASE = 'file:///' + ($raw -replace '\\', '/')
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'scripts\install.ps1') | Out-Host
    $code = $LASTEXITCODE
    Remove-Item Env:SPOTIFY_LYRICS_EXTENSIONS, Env:SPOTIFY_LYRICS_RAW_BASE -ErrorAction SilentlyContinue
    return $code
}
function Enabled($file) { (((& $spicetify config extensions) -join ' ') -match [regex]::Escape($file)) }
$startMenu = [Environment]::GetFolderPath('Programs')
$spotifyVersion = (Get-Item (Join-Path $env:APPDATA 'Spotify\Spotify.exe')).VersionInfo.ProductVersion
Write-Host "Spotify $spotifyVersion, Spicetify $(& $spicetify -v), config $configFile"

# ------------------------------------------------------------------ 1. install
Write-Host "`n== 1. Install the three extensions" -ForegroundColor Cyan
$legacyBefore = [bool](Get-ScheduledTask -TaskName 'Lyrics Color - repair after Spotify update' -ErrorAction SilentlyContinue)
$code = Install-Family
Check 'Installer exits with 0' ($code -eq 0) "exit $code"
Check 'Lyrics Color is the file in this repository' ((Hash "$configDir\Extensions\lyricsColor.js") -eq (Hash "$root\extension\lyricsColor.js"))
Check 'The other two are the files of their repositories' (((Hash "$configDir\Extensions\lyricsStudy.js") -eq (Hash "$projects\spotify-lyrics-study\extension\lyricsStudy.js")) -and ((Hash "$configDir\Extensions\audioVisualizer.js") -eq (Hash "$projects\spotify-lyrics-audiovisualizer\extension\audioVisualizer.js")))
Check 'The three enabled in the Spicetify config' ((Enabled 'lyricsColor.js') -and (Enabled 'lyricsStudy.js') -and (Enabled 'audioVisualizer.js'))
Check 'Repair script copied' ((Hash $repairCopy) -eq (Hash "$root\scripts\repair.ps1"))
Check 'Uninstaller copied' ((Hash $uninstallCopy) -eq (Hash "$root\scripts\uninstall.ps1"))
Check 'One "Uninstall <name>" Start menu entry per extension' (@($family.Values | Where-Object { -not (Test-Path "$startMenu\Uninstall $_.lnk") }).Count -eq 0)
Check 'And one entry that removes them all' ((Test-Path "$startMenu\Uninstall all Spotify lyrics extensions.lnk") -and ("$(Get-Content "$configDir\spotify-lyrics-uninstall-all.cmd" -Raw -ErrorAction SilentlyContinue)" -match '-Extensions all'))
$launcher = Get-Content "$configDir\lyrics-study-uninstall.cmd" -Raw -ErrorAction SilentlyContinue
Check 'Each launcher runs the shared uninstaller for its extension' ("$launcher" -match 'spotify-lyrics-uninstall\.ps1" -Extensions lyricsStudy')
Check 'What Lyrics Color 1.1.0 left is gone' ((-not (Get-ScheduledTask -TaskName 'Lyrics Color - repair after Spotify update' -ErrorAction SilentlyContinue)) -and -not (Test-Path "$configDir\lyrics-color-repair.ps1") -and -not (Test-Path "$configDir\lyrics-color-uninstall.ps1")) "old task there before: $legacyBefore"
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
Check 'Scheduled task registered' ([bool]$task)
if ($task) {
    $trigger = $task.Triggers | Select-Object -First 1
    $action = $task.Actions | Select-Object -First 1
    Check 'Task: at logon of this user, 30 s later' (($trigger.CimClass.CimClassName -eq 'MSFT_TaskLogonTrigger') -and ($trigger.Delay -eq 'PT30S') -and ($trigger.UserId -match [regex]::Escape($env:USERNAME))) "$($trigger.CimClass.CimClassName) delay $($trigger.Delay) user $($trigger.UserId)"
    Check 'Task: hidden PowerShell running the installed repair script' (($action.Execute -eq 'powershell.exe') -and ($action.Arguments -match 'WindowStyle Hidden') -and ($action.Arguments -match [regex]::Escape($repairCopy)))
    Check 'Task: without administrator rights' ($task.Principal.RunLevel -eq 'Limited')
}
$dry = & powershell -NoProfile -ExecutionPolicy Bypass -File $repairCopy -DryRun
Check 'Repair, nothing updated: does nothing' ("$dry" -match 'has not changed') "$dry"

# ------------------------------------------------------------------ 2. simulated update + repair by the task
Write-Host "`n== 2. Spotify update, simulated, and repair by the scheduled task" -ForegroundColor Cyan
$realBackup = Get-BackupVersion $configFile
Stop-Spotify
& $spicetify restore | Out-Host
# "restore" opens Spotify again; at logon after an update it is usually closed.
Stop-Spotify
Check 'After the "update", Spotify has its original files (xpui.spa back)' (Test-Path "$apps\xpui.spa")
Set-BackupVersion $configFile '1.3.13.1000.g0000000000'
$dry = & powershell -NoProfile -ExecutionPolicy Bypass -File $repairCopy -DryRun
Check 'Repair dry run sees the update' ("$dry" -match 'Would act') "$dry"
$logFile = "$configDir\spotify-lyrics-repair.log"
Remove-Item $logFile -Force -ErrorAction SilentlyContinue
Start-ScheduledTask -TaskName $taskName
Start-Sleep -Seconds 3
for ($i = 0; $i -lt 150 -and (Get-ScheduledTask -TaskName $taskName).State -eq 'Running'; $i++) { Start-Sleep -Seconds 1 }
$taskInfo = Get-ScheduledTaskInfo -TaskName $taskName
Check 'Task ran to the end with result 0' ($taskInfo.LastTaskResult -eq 0) "result $($taskInfo.LastTaskResult), ran $($taskInfo.LastRunTime)"
$log = Get-Content $logFile -ErrorAction SilentlyContinue
Check 'Task wrote "Result: done" to its log' ("$log" -match 'Result: done') "$log"
Check 'Spotify patched again (xpui.spa replaced by the patched folder)' ((-not (Test-Path "$apps\xpui.spa")) -and (Test-Path "$apps\xpui\index.html"))
Check 'The three extensions inside the patched Spotify' ((Test-Path "$apps\xpui\extensions\lyricsColor.js") -and (Test-Path "$apps\xpui\extensions\lyricsStudy.js") -and (Test-Path "$apps\xpui\extensions\audioVisualizer.js"))
$newBackup = Get-BackupVersion $configFile
Check 'Backup made again, for the installed Spotify' ($newBackup -like "$spotifyVersion*") "backup $newBackup (was $realBackup)"
Check 'Spotify left closed, as it was' (-not (Get-Process Spotify -ErrorAction SilentlyContinue))
$dry = & powershell -NoProfile -ExecutionPolicy Bypass -File $repairCopy -DryRun
Check 'Repair afterwards: nothing to do' ("$dry" -match 'has not changed') "$dry"

# ------------------------------------------------------------------ 2b. reinstall with Spotify's installer
Write-Host "`n== 2b. Spotify reinstalled in the same version, with Spotify's own installer" -ForegroundColor Cyan
$setup = Join-Path $env:TEMP 'lyrics-color-test-SpotifySetup.exe'
try {
    Invoke-WebRequest -UseBasicParsing 'https://download.scdn.co/SpotifySetup.exe' -OutFile $setup
} catch { Write-Host "Download failed: $($_.Exception.Message)" -ForegroundColor Yellow }
$signature = Get-AuthenticodeSignature $setup -ErrorAction SilentlyContinue
$signed = $signature -and $signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match 'CN=Spotify AB'
Check 'Official installer downloaded and signed by Spotify AB' $signed "$($signature.Status) $($signature.SignerCertificate.Subject)"
if ($signed) {
    Stop-Spotify
    $process = Start-Process $setup -ArgumentList '/silent' -PassThru
    $process.WaitForExit(600000) | Out-Null
    Start-Sleep -Seconds 10
    Stop-Spotify
    $installedNow = (Get-Item (Join-Path $env:APPDATA 'Spotify\Spotify.exe')).VersionInfo.ProductVersion
    $index = Get-Content "$apps\xpui\index.html" -Raw -ErrorAction SilentlyContinue
    Check 'Installer put the original xpui.spa back, beside the patched folder' ((Test-Path "$apps\xpui.spa") -and $index) "Spotify $installedNow"
    $dry = & powershell -NoProfile -ExecutionPolicy Bypass -File $repairCopy -DryRun
    Check 'Repair dry run sees the reinstall' ("$dry" -match 'Would act') "$dry"
    Start-ScheduledTask -TaskName $taskName
    Start-Sleep -Seconds 3
    for ($i = 0; $i -lt 150 -and (Get-ScheduledTask -TaskName $taskName).State -eq 'Running'; $i++) { Start-Sleep -Seconds 1 }
    $log = Get-Content $logFile -Tail 1 -ErrorAction SilentlyContinue
    Check 'Task put the extensions back after the reinstall' (("$log" -match 'reinstalled.*Result: done') -and -not (Test-Path "$apps\xpui.spa") -and ((Get-Content "$apps\xpui\index.html" -Raw) -match 'lyricsColor\.js') -and ((Get-Content "$apps\xpui\index.html" -Raw) -match 'lyricsStudy\.js')) "$log"
}
Remove-Item $setup -Force -ErrorAction SilentlyContinue

# ------------------------------------------------------------------ 3. uninstall one
Write-Host "`n== 3. Uninstall Lyrics Color alone (the installed copy, as its Start menu entry runs it)" -ForegroundColor Cyan
$othersBefore = @((& $spicetify config extensions) | Where-Object { $_ -and $family.Keys -notcontains ($_ -replace '\.js$', '') })
function Uninstall-Some($ids) {
    # A copy, since the uninstaller of the last extension deletes its own file.
    Copy-Item $uninstallCopy "$env:TEMP\spotify-lyrics-uninstall-test.ps1" -Force
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\spotify-lyrics-uninstall-test.ps1" -Extensions $ids | Out-Host
    $code = $LASTEXITCODE
    Remove-Item "$env:TEMP\spotify-lyrics-uninstall-test.ps1" -Force -ErrorAction SilentlyContinue
    return $code
}
$code = Uninstall-Some 'lyricsColor'
Check 'Uninstaller exits with 0' ($code -eq 0) "exit $code"
Check 'Lyrics Color disabled, its file, launcher and Start menu entry removed' ((-not (Enabled 'lyricsColor.js')) -and -not (Test-Path "$configDir\Extensions\lyricsColor.js") -and -not (Test-Path "$configDir\lyrics-color-uninstall.cmd") -and -not (Test-Path "$startMenu\Uninstall Lyrics Color.lnk"))
Check 'The other two untouched' ((Enabled 'lyricsStudy.js') -and (Enabled 'audioVisualizer.js') -and (Test-Path "$startMenu\Uninstall Lyrics Study.lnk") -and (Test-Path "$configDir\audio-visualizer-uninstall.cmd"))
Check 'What they share stays: task, repair script, uninstaller copy, the entry that removes them all' ((Test-Path "$startMenu\Uninstall all Spotify lyrics extensions.lnk") -and [bool](Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) -and (Test-Path $repairCopy) -and (Test-Path $uninstallCopy))
$index = Get-Content "$apps\xpui\index.html" -Raw -ErrorAction SilentlyContinue
Check 'Spotify no longer loads Lyrics Color, still loads the other two' ($index -and ($index -notmatch 'lyricsColor\.js') -and ($index -match 'lyricsStudy\.js') -and ($index -match 'audioVisualizer\.js')) "loads: $(([regex]::Matches("$index", 'extensions/[\w.-]+\.js') | ForEach-Object Value) -join ', ')"

# ------------------------------------------------------------------ 3b. uninstall the rest
Write-Host "`n== 3b. Uninstall the other two" -ForegroundColor Cyan
$code = Uninstall-Some 'all'
Check 'Uninstaller exits with 0' ($code -eq 0) "exit $code"
Check 'Both disabled and their files removed' ((-not (Enabled 'lyricsStudy.js')) -and (-not (Enabled 'audioVisualizer.js')) -and -not (Test-Path "$configDir\Extensions\lyricsStudy.js") -and -not (Test-Path "$configDir\Extensions\audioVisualizer.js"))
Check 'Scheduled task removed' (-not (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue))
Check 'Repair script and log removed' (-not (Test-Path $repairCopy) -and -not (Test-Path $logFile))
Check 'Uninstaller copy, launchers and Start menu entries removed' (-not (Test-Path $uninstallCopy) -and -not (Get-ChildItem "$configDir\*-uninstall*.cmd" -ErrorAction SilentlyContinue) -and -not (Test-Path "$startMenu\Uninstall all Spotify lyrics extensions.lnk") -and (@($family.Values | Where-Object { Test-Path "$startMenu\Uninstall $_.lnk" }).Count -eq 0))
$othersAfter = @((& $spicetify config extensions) | Where-Object { $_ })
Check 'Spicetify and its other extensions kept' ((Test-Path $spicetify) -and (@($othersBefore | Where-Object { $othersAfter -notcontains $_ }).Count -eq 0)) "others: $($othersAfter -join ', ')"
$index = Get-Content "$apps\xpui\index.html" -Raw -ErrorAction SilentlyContinue
Check 'Spotify still patched, and loads none of the three' ($index -and ($index -notmatch '(lyricsColor|lyricsStudy|audioVisualizer)\.js')) "loads: $(([regex]::Matches("$index", 'extensions/[\w.-]+\.js') | ForEach-Object Value) -join ', ')"

# ------------------------------------------------------------------ 4. install again
Write-Host "`n== 4. Install the three again, to leave the computer as it was" -ForegroundColor Cyan
$code = Install-Family
Check 'Reinstalled: the three, the task and the Start menu entries back' (($code -eq 0) -and (Enabled 'lyricsColor.js') -and (Enabled 'lyricsStudy.js') -and (Enabled 'audioVisualizer.js') -and [bool](Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) -and (Test-Path "$startMenu\Uninstall Lyrics Color.lnk"))
Remove-Item $raw -Recurse -Force -ErrorAction SilentlyContinue

$failed = @($results | Where-Object { -not $_.Ok }).Count
Write-Host "`n$(@($results | Where-Object { $_.Ok }).Count) passed, $failed failed."
exit $failed
