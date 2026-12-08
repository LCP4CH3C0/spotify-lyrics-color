# Lyrics Color uninstaller for Windows.
#
# Disables the extension, re-applies and deletes its files: the extension, the icon,
# the shortcuts, and this uninstaller's installed copy with its Start menu entry. The rest of your Spicetify
# setup (themes, other extensions) stays as it is.
# To undo Spicetify completely, run "spicetify restore" instead.

function Uninstall-LyricsColor {
    $extensionFile = 'lyricsColor.js'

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
    if ($configFile) {
        $configDir = Split-Path -Parent $configFile.Trim()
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
    if ($configFile) {
        $launcher = Join-Path (Split-Path -Parent $configFile.Trim()) 'lyrics-color-uninstall.cmd'
        if ((Test-Path $launcher) -and -not $env:LYRICS_COLOR_FROM_LAUNCHER) {
            Remove-Item -Force -Path $launcher -Confirm:$false
            Write-Host "Removed $launcher"
        }
    }

    Write-Host 'Lyrics Color removed.' -ForegroundColor Green
}

$script:LyricsColorFailed = $false
Uninstall-LyricsColor
if ($script:LyricsColorFailed -and $PSCommandPath) { exit 1 }
