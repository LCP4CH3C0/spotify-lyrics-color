# Lyrics Color uninstaller for Windows.
#
# Disables the extension, re-applies and deletes its files: the extension, the icon,
# the shortcuts, and this uninstaller's installed copy with its Start menu entry.
#
# Spicetify itself:
#   - if the Lyrics Color installer was the one that installed Spicetify, this asks
#     whether to remove Spicetify too and put Spotify back to its original files, so
#     that nothing is left on the computer;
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

    # A trailing "-" removes the entry from the extensions list.
    $enabled = (& $spicetify config extensions) -join ' '
    if ($enabled -match [regex]::Escape($extensionFile)) {
        & $spicetify config extensions "$extensionFile-"
        & $spicetify apply
        if ($LASTEXITCODE -ne 0) {
            Write-Host 'Apply failed. Try: spicetify restore backup apply' -ForegroundColor Red
            $script:LyricsColorFailed = $true
            return
        }
    }

    $configFile = (& $spicetify -c | Select-Object -Last 1)
    $configDir = if ($configFile) { Split-Path -Parent $configFile.Trim() } else { $null }
    if ($configDir) {
        $targets = @((Join-Path $configDir "Extensions\$extensionFile"), (Join-Path $configDir 'lyrics-color-uninstall.ps1'))
        # The icon file has a fingerprint in its name (see install.ps1).
        $targets += @(Get-ChildItem -Path $configDir -Filter 'lyrics-color-spotify*.ico' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        foreach ($target in $targets) {
            if (Test-Path $target) {
                Remove-Item -Force -Path $target -Confirm:$false
                Write-Host "Removed $target"
            }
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

    # Spicetify is removed only when the marker says our installer installed it.
    $marker = if ($configDir) { Join-Path $configDir $markerName } else { $null }
    if (-not $marker -or -not (Test-Path $marker)) {
        Write-Host 'Spicetify was already on this computer before Lyrics Color, so it was left as it is.'
        return
    }

    Write-Host ''
    Write-Host 'Spicetify was installed by the Lyrics Color installer.'
    # LYRICS_COLOR_REMOVE_SPICETIFY=yes or no answers the question in advance.
    $answer = $env:LYRICS_COLOR_REMOVE_SPICETIFY
    if (-not $answer) {
        try {
            $answer = Read-Host 'Remove Spicetify too and put Spotify back to its original files? [Y/n]'
        } catch {
            $answer = 'n'
        }
    }
    if ($answer -and $answer.Trim() -match '^(n|no)$') {
        Remove-Item -Force -Path $marker -Confirm:$false
        Write-Host 'Spicetify was kept. To remove it later, run: spicetify restore'
        return
    }

    & $spicetify restore
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Spicetify could not restore the original Spotify files. They may already be original (a Spotify update does that). If Spotify looks wrong, reinstall it.' -ForegroundColor Yellow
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

    Write-Host 'Spicetify removed. Spotify is back to its original state.' -ForegroundColor Green
}

$script:LyricsColorFailed = $false
Uninstall-LyricsColor
if ($script:LyricsColorFailed -and $PSCommandPath) { exit 1 }
