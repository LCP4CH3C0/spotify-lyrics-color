# Uninstaller for Windows, shared by the Spotify lyrics extensions (Lyrics Color,
# Lyrics Study, Audio Visualizer). Every repository has the same file; only the
# "product" block below differs, and it says which extensions to remove when none
# is named.
#
#   .\scripts\uninstall.ps1                          the extensions of this repository
#   .\scripts\uninstall.ps1 -Extensions lyricsStudy  only that one
#   .\scripts\uninstall.ps1 -Extensions all          every one of the family you have
#
# The installer leaves a copy of this file next to the Spicetify config, and for each
# extension an "Uninstall <name>" entry in the Start menu that runs it for that one.
# With two or more installed there is also "Uninstall all Spotify lyrics extensions".
#
# For each extension removed: disables it and deletes its file, its Start menu entry
# and its launcher. With the last extension of the family it also deletes what they
# share: the scheduled task that repairs them after Spotify updates with its script
# and log, the Microsoft Store shortcut with its icon, and this uninstaller's copy.
#
# Spicetify itself:
#   - if the installer of these extensions was the one that installed Spicetify, the
#     last uninstall removes Spicetify too and puts Spotify back to its original
#     files, so that nothing is left on the computer. It keeps Spicetify while a
#     theme, a custom app or another extension still uses it;
#   - if you already had Spicetify, it is never touched: your themes and other
#     extensions stay as they are.

param([string[]]$Extensions)

# --- product ---
$SpotifyLyricsProduct = @{
    Name       = 'Lyrics Color'
    Repo       = 'LCP4CH3C0/spotify-lyrics-color'
    Extensions = @('lyricsColor')
}
# --- end of product ---

function Uninstall-SpotifyLyrics($requested) {
    $catalog = [ordered]@{
        lyricsColor     = @{ File = 'lyricsColor.js'; Name = 'Lyrics Color'; Slug = 'lyrics-color' }
        lyricsStudy     = @{ File = 'lyricsStudy.js'; Name = 'Lyrics Study'; Slug = 'lyrics-study' }
        audioVisualizer = @{ File = 'audioVisualizer.js'; Name = 'Audio Visualizer'; Slug = 'audio-visualizer' }
    }
    function Write-Fail($text) { $script:SpotifyLyricsFailed = $true; Write-Host $text -ForegroundColor Red }

    # A launcher passes "-Extensions a,b" as one string.
    $chosen = @($requested | ForEach-Object { $_ -split '[,; ]+' } | Where-Object { $_ })
    if ($chosen.Count -eq 0) { $chosen = @($SpotifyLyricsProduct.Extensions) }
    $all = $chosen -contains 'all'
    if ($all) { $chosen = @($catalog.Keys) }
    foreach ($id in $chosen) {
        if (-not $catalog.Contains($id)) { Write-Fail "Unknown extension '$id'. Known: $($catalog.Keys -join ', '), all."; return }
    }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Fail 'Do not run this as Administrator. Open a normal PowerShell window and try again.'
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

    # "all" means the ones that are here: enabled, or with their file still in place.
    if ($all) {
        $enabled = (& $spicetify config extensions) -join ' '
        $present = @($chosen | Where-Object { $enabled -match [regex]::Escape($catalog[$_].File) -or ($configDir -and (Test-Path (Join-Path $configDir "Extensions\$($catalog[$_].File)"))) })
        if ($present.Count -gt 0) { $chosen = $present }
    }
    $files = @($chosen | ForEach-Object { $catalog[$_].File })
    $names = ($chosen | ForEach-Object { $catalog[$_].Name }) -join ', '

    # What uses Spicetify besides the extensions being removed: other extensions of the
    # family, or anything else (a theme, a custom app, another extension).
    $familyFiles = @($catalog.Values | ForEach-Object { $_.File })
    $remaining = @()
    $otherUse = $false
    if ($configFile) {
        foreach ($line in (Get-Content -Path $configFile.Trim() -ErrorAction SilentlyContinue)) {
            if ($line -match '^\s*(current_theme|custom_apps|extensions)\s*=\s*(.*)$') {
                $values = @($Matches[2] -split '\|' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $files -notcontains $_ })
                if ($values.Count -gt 0) { $otherUse = $true }
                if ($Matches[1] -eq 'extensions') { $remaining = @($values | Where-Object { $familyFiles -contains $_ }) }
            }
        }
    }
    $lastOfFamily = ($remaining.Count -eq 0)

    # Decide first whether Spicetify goes too, because the steps are different. Only
    # when the marker says our installer installed it (older Lyrics Color versions
    # wrote the marker under another name), and nothing else uses it.
    $markers = @()
    if ($configDir) { $markers = @('spotify-lyrics-installed-spicetify', 'lyrics-color-installed-spicetify' | ForEach-Object { Join-Path $configDir $_ } | Where-Object { Test-Path $_ }) }
    $ownsSpicetify = ($markers.Count -gt 0)
    # SPOTIFY_LYRICS_REMOVE_SPICETIFY=no keeps Spicetify in any case.
    $keepAsked = ($env:SPOTIFY_LYRICS_REMOVE_SPICETIFY -match '^(n|no)$') -or ($env:LYRICS_COLOR_REMOVE_SPICETIFY -match '^(n|no)$')
    $removeSpicetify = $ownsSpicetify -and (-not $otherUse) -and (-not $keepAsked)

    # A trailing "-" removes the entry from the extensions list.
    $changed = $false
    foreach ($file in $files) {
        $enabled = (& $spicetify config extensions) -join ' '
        if ($enabled -match [regex]::Escape($file)) {
            & $spicetify config extensions "$file-"
            $changed = $true
        }
    }
    # When Spicetify is going away, "restore" below does the job; "apply" would reopen
    # Spotify, and an open Spotify keeps its files locked.
    if ($changed -and -not $removeSpicetify) {
        & $spicetify apply
        if ($LASTEXITCODE -ne 0) {
            Write-Fail 'Apply failed. Try: spicetify restore backup apply'
            return
        }
    }

    function Remove-Found($paths) {
        foreach ($path in $paths) {
            if ($path -and (Test-Path $path)) {
                Remove-Item -Force -Path $path -Confirm:$false
                Write-Host "Removed $path"
            }
        }
    }
    function Remove-Task($name) {
        if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) {
            try {
                Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction Stop
                Write-Host "Removed the scheduled task '$name'"
            } catch {
                Write-Host "Could not remove the scheduled task '$name' ($($_.Exception.Message)). Delete it in Task Scheduler." -ForegroundColor Yellow
            }
        }
    }

    $programs = [Environment]::GetFolderPath('Programs')
    $desktop = [Environment]::GetFolderPath('Desktop')
    foreach ($id in $chosen) {
        $extension = $catalog[$id]
        $paths = @((Join-Path $programs "Uninstall $($extension.Name).lnk"))
        if ($configDir) {
            $paths += Join-Path $configDir "Extensions\$($extension.File)"
            # The launcher that started this deletes itself when done. It gives its file
            # name; the ones written by 1.2.0 and older give "1".
            $launcher = "$($extension.Slug)-uninstall.cmd"
            if (@('1', $launcher) -notcontains $env:SPOTIFY_LYRICS_FROM_LAUNCHER) { $paths += Join-Path $configDir $launcher }
        }
        Remove-Found $paths
    }
    # The entry that removes them all is of no use with fewer than two left.
    if ($remaining.Count -lt 2) {
        $paths = @((Join-Path $programs 'Uninstall all Spotify lyrics extensions.lnk'))
        if ($configDir -and $env:SPOTIFY_LYRICS_FROM_LAUNCHER -ne 'spotify-lyrics-uninstall-all.cmd') { $paths += Join-Path $configDir 'spotify-lyrics-uninstall-all.cmd' }
        Remove-Found $paths
    }
    # Left by Lyrics Color 1.1.0 and older, which had its own copies of these.
    if ($chosen -contains 'lyricsColor') {
        Remove-Task 'Lyrics Color - repair after Spotify update'
        if ($configDir) { Remove-Found @('lyrics-color-uninstall.ps1', 'lyrics-color-repair.ps1', 'lyrics-color-repair.log' | ForEach-Object { Join-Path $configDir $_ }) }
    }

    if ($lastOfFamily) {
        # What the extensions share. The repair task is described in repair.ps1.
        Remove-Task 'Spotify lyrics extensions - repair after Spotify update'
        $shared = @(
            (Join-Path $desktop 'Spotify (Spicetify).lnk'), (Join-Path $programs 'Spotify (Spicetify).lnk'),
            (Join-Path $desktop 'Spotify (Lyrics Color).lnk'), (Join-Path $programs 'Spotify (Lyrics Color).lnk')
        )
        if ($configDir) {
            $shared += @('spotify-lyrics-uninstall.ps1', 'spotify-lyrics-repair.ps1', 'spotify-lyrics-repair.log' | ForEach-Object { Join-Path $configDir $_ })
            # The icon files have a fingerprint in their name (see install.ps1).
            $shared += @(Get-ChildItem -Path $configDir -Filter '*.ico' -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'spotify-lyrics-icon*' -or $_.Name -like 'lyrics-color-spotify*' } | ForEach-Object { $_.FullName })
        }
        Remove-Found $shared
    }

    Write-Host "$names removed." -ForegroundColor Green

    if (-not $ownsSpicetify) {
        Write-Host 'Spicetify was already on this computer before these extensions, so it was left as it is.'
        return
    }
    if (-not $removeSpicetify) {
        if (-not $lastOfFamily) {
            Write-Host "Spicetify was kept, because $(($remaining | ForEach-Object { $f = $_; ($catalog.Values | Where-Object { $_.File -eq $f }).Name }) -join ', ') still uses it."
        } elseif ($otherUse) {
            Write-Host 'Spicetify was kept, because it has a theme, a custom app or another extension that was added to it later.'
        } else {
            Write-Host 'Spicetify was kept.'
        }
        if ($lastOfFamily) { Write-Host 'To remove it yourself, run: spicetify restore' }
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
        Write-Fail 'Spicetify could not restore the original Spotify files, so Spicetify was NOT removed.'
        Write-Fail 'Close Spotify completely and run this uninstaller again. If Spotify does not open, reinstall it from https://www.spotify.com/download (your login is kept).'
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

$script:SpotifyLyricsFailed = $false
Uninstall-SpotifyLyrics $Extensions
if ($script:SpotifyLyricsFailed -and $PSCommandPath) { exit 1 }
