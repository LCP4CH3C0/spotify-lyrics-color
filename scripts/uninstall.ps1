# Lyrics Color uninstaller for Windows.
#
# Disables the extension and deletes its files: the extension, the icon, the shortcuts,
# the scheduled task that repairs it after Spotify updates with its script and log,
# and this uninstaller's installed copy with its Start menu entry.
#
# Spicetify itself:
#   - if the Lyrics Color installer was the one that installed Spicetify, this removes
#     Spicetify too and puts Spotify back to its original files, so that nothing is
#     left on the computer. It keeps Spicetify if a theme, a custom app or another
#     extension was added to it in the meantime;
#   - if you already had Spicetify, it is never touched: your themes and other
#     extensions stay as they are.

function Uninstall-LyricsColor {
    $extensionFile = 'lyricsColor.js'
    $markerName = 'lyrics-color-installed-spicetify'

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host 'Do not run this as Administrator. Open a normal PowerShell window and try again.' -ForegroundColor Red
        $script:LyricsColorFailed = $true
        return
    }

    $spicetify = $null
    $cmd = Get-Command spicetify -ErrorAction SilentlyContinue
    if ($cmd) {
        $spicetify = $cmd.Source
    } elseif (Test-Path "$env:LOCALAPPDATA\spicetify\spicetify.exe") {
        $spicetify = "$env:LOCALAPPDATA\spicetify\spicetify.exe"
    }
    if (-not $spicetify) {
        Write-Host 'Spicetify was not found, nothing to remove.' -ForegroundColor Yellow
        return
    }

    $configFile = (& $spicetify -c | Select-Object -Last 1)
    $configDir = if ($configFile) { Split-Path -Parent $configFile.Trim() } else { $null }

    # Decide first whether Spicetify goes too, because the steps are different.
    # It is offered only when the marker says our installer installed it.
    $marker = if ($configDir) { Join-Path $configDir $markerName } else { $null }
    $ownsSpicetify = [bool]($marker -and (Test-Path $marker))
    $removeSpicetify = $false
    $otherUse = $false
    if ($ownsSpicetify) {
        # No question is asked. Spicetify goes away unless something else was added to
        # it after our install: a theme, a custom app or another extension.
        foreach ($line in (Get-Content -Path $configFile.Trim() -ErrorAction SilentlyContinue)) {
            if ($line -match '^\s*(current_theme|custom_apps|extensions)\s*=\s*(.*)$') {
                $values = @($Matches[2] -split '\|' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -ne $extensionFile })
                if ($values.Count -gt 0) { $otherUse = $true }
            }
        }
        # LYRICS_COLOR_REMOVE_SPICETIFY=no keeps Spicetify in any case.
        $removeSpicetify = (-not $otherUse) -and ($env:LYRICS_COLOR_REMOVE_SPICETIFY -notmatch '^(n|no)$')
    }

    # A trailing "-" removes the entry from the extensions list.
    $enabled = (& $spicetify config extensions) -join ' '
    if ($enabled -match [regex]::Escape($extensionFile)) {
        & $spicetify config extensions "$extensionFile-"
        # When Spicetify is going away, "restore" below does the job; "apply" would
        # reopen Spotify, and an open Spotify keeps its files locked.
        if (-not $removeSpicetify) {
            & $spicetify apply
            if ($LASTEXITCODE -ne 0) {
                Write-Host 'Apply failed. Try: spicetify restore backup apply' -ForegroundColor Red
                $script:LyricsColorFailed = $true
                return
            }
        }
    }

    if ($configDir) {
        $targets = @((Join-Path $configDir "Extensions\$extensionFile"), (Join-Path $configDir 'lyrics-color-uninstall.ps1'), (Join-Path $configDir 'lyrics-color-repair.ps1'), (Join-Path $configDir 'lyrics-color-repair.log'))
        # The icon file has a fingerprint in its name (see install.ps1).
        $targets += @(Get-ChildItem -Path $configDir -Filter 'lyrics-color-spotify*.ico' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        foreach ($target in $targets) {
            if (Test-Path $target) {
                Remove-Item -Force -Path $target -Confirm:$false
                Write-Host "Removed $target"
            }
        }
    }

    # The task that put the extension back after Spotify updates (see repair.ps1).
    $repairTask = 'Lyrics Color - repair after Spotify update'
    if (Get-ScheduledTask -TaskName $repairTask -ErrorAction SilentlyContinue) {
        try {
            Unregister-ScheduledTask -TaskName $repairTask -Confirm:$false -ErrorAction Stop
            Write-Host "Removed the scheduled task '$repairTask'"
        } catch {
            Write-Host "Could not remove the scheduled task '$repairTask' ($($_.Exception.Message)). Delete it in Task Scheduler." -ForegroundColor Yellow
        }
    }

    $links = @(
        (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Spotify (Lyrics Color).lnk'),
        (Join-Path ([Environment]::GetFolderPath('Programs')) 'Spotify (Lyrics Color).lnk'),
        (Join-Path ([Environment]::GetFolderPath('Programs')) 'Uninstall Lyrics Color.lnk')
    )
    foreach ($link in $links) {
        if (Test-Path $link) {
            Remove-Item -Force -Path $link -Confirm:$false
            Write-Host "Removed the shortcut $link"
        }
    }
    # The launcher next to the config deletes itself when it was the one that started
    # this. When the uninstaller was started some other way, remove it here.
    if ($configDir) {
        $launcher = Join-Path $configDir 'lyrics-color-uninstall.cmd'
        if ((Test-Path $launcher) -and -not $env:LYRICS_COLOR_FROM_LAUNCHER) {
            Remove-Item -Force -Path $launcher -Confirm:$false
            Write-Host "Removed $launcher"
        }
    }

    Write-Host 'Lyrics Color removed.' -ForegroundColor Green

    if (-not $ownsSpicetify) {
        Write-Host 'Spicetify was already on this computer before Lyrics Color, so it was left as it is.'
        return
    }
    if (-not $removeSpicetify) {
        if ($otherUse) {
            Write-Host 'Spicetify was kept, because it has a theme, a custom app or another extension that Lyrics Color did not add.'
        } else {
            Write-Host 'Spicetify was kept.'
        }
        Write-Host 'To remove it yourself, run: spicetify restore'
        return
    }

    # Spotify must be closed: "restore" replaces files that an open Spotify keeps locked.
    if (Get-Process -Name Spotify -ErrorAction SilentlyContinue) {
        Write-Host 'Closing Spotify to restore its original files...'
        Get-Process -Name Spotify -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 3
    }
    & $spicetify restore
    $restored = ($LASTEXITCODE -eq 0)
    # On the spotify.com version the original interface is the file xpui.spa.
    $siteApps = Join-Path $env:APPDATA 'Spotify\Apps'
    if ($restored -and (Test-Path $siteApps) -and -not (Test-Path (Join-Path $siteApps 'xpui.spa'))) { $restored = $false }
    if (-not $restored) {
        # Spicetify holds the only copy of the original files, so it must not be deleted now.
        Write-Host 'Spicetify could not restore the original Spotify files, so Spicetify was NOT removed.' -ForegroundColor Red
        Write-Host 'Close Spotify completely and run this uninstaller again. If Spotify does not open, reinstall it from https://www.spotify.com/download (your login is kept).' -ForegroundColor Red
        $script:LyricsColorFailed = $true
        return
    }

    # Leave both folders before deleting them: a folder in use cannot be removed.
    Set-Location $env:TEMP
    $binDir = Split-Path -Parent $spicetify
    $folders = @()
    if ((Split-Path -Leaf $configDir) -eq 'spicetify') { $folders += $configDir }
    if ((Split-Path -Leaf $binDir) -eq 'spicetify' -and $binDir.StartsWith($env:LOCALAPPDATA, [StringComparison]::OrdinalIgnoreCase)) { $folders += $binDir }
    foreach ($folder in $folders) {
        if (Test-Path $folder) {
            try {
                Remove-Item -Recurse -Force -Path $folder -Confirm:$false -ErrorAction Stop
                Write-Host "Removed $folder"
            } catch {
                Write-Host "Could not remove $folder ($($_.Exception.Message)). Delete it by hand." -ForegroundColor Yellow
            }
        }
    }

    # The Spicetify installer added its folder to the user's PATH.
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($userPath) {
        $kept = @($userPath -split ';' | Where-Object { $_ -and ($_.TrimEnd('\') -ne $binDir.TrimEnd('\')) })
        $newPath = $kept -join ';'
        if ($newPath -ne $userPath.TrimEnd(';')) {
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
            Write-Host 'Removed Spicetify from the PATH.'
        }
    }

    Write-Host 'Spicetify removed. Spotify is back to its original state. Open Spotify from its own icon.' -ForegroundColor Green
}

$script:LyricsColorFailed = $false
Uninstall-LyricsColor
if ($script:LyricsColorFailed -and $PSCommandPath) { exit 1 }
