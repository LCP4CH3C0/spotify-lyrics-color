# Installer for Windows, shared by the Spotify lyrics extensions:
#   Lyrics Color      https://github.com/LCP4CH3C0/spotify-lyrics-color
#   Lyrics Study      https://github.com/LCP4CH3C0/spotify-lyrics-study
#   Audio Visualizer  https://github.com/LCP4CH3C0/spotify-lyrics-audiovisualizer
#   all three         https://github.com/LCP4CH3C0/spotify-lyrics-suite
# Every repository has the same file; only the "product" block below differs. It
# says which extensions this copy installs by default.
#
# Works in two ways:
#   1. From a clone or ZIP of the repository:   .\scripts\install.ps1   (or double-click the install-*.cmd file)
#   2. Straight from GitHub, nothing to download by hand:
#        iwr -useb https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.ps1 | iex
#
# To install other extensions than the default, set SPOTIFY_LYRICS_EXTENSIONS before
# running it, for example to "lyricsColor,lyricsStudy".
#
# What it does, in order:
#   - installs Spicetify if it is missing (official installer);
#   - copies each extension and enables it;
#   - leaves a copy of the uninstaller next to the Spicetify config and, for each
#     extension, an "Uninstall <name>" entry in the Start menu, so that uninstalling
#     needs neither this folder nor a terminal;
#   - on the spotify.com version, saves repair.ps1 next to the Spicetify config and
#     registers one scheduled task, shared by the extensions, that runs it at logon to
#     put them back after a Spotify update;
#   - patches Spotify (spicetify backup apply);
#   - on the Microsoft Store version, creates a shortcut that starts the patched Spotify.
#
# Everything is wrapped in a function and uses "return", never "exit", so running it
# through "iex" does not close your PowerShell window. When it runs from a file and
# something failed, the last line sets the exit code, for anything that calls it.

# --- product ---
$SpotifyLyricsProduct = @{
    Name       = 'Lyrics Color'
    Repo       = 'LCP4CH3C0/spotify-lyrics-color'
    Extensions = @('lyricsColor')
}
# --- end of product ---

function Install-SpotifyLyrics {
    $product = $SpotifyLyricsProduct
    $branch = 'main'
    # Every extension of the family and where it comes from. Slug names its files.
    $catalog = [ordered]@{
        lyricsColor     = @{ File = 'lyricsColor.js'; Name = 'Lyrics Color'; Slug = 'lyrics-color'; Repo = 'LCP4CH3C0/spotify-lyrics-color'
                             Hint = 'click the droplet button in the bottom bar (or profile menu > "Lyrics Color") to pick your colors.' }
        lyricsStudy     = @{ File = 'lyricsStudy.js'; Name = 'Lyrics Study'; Slug = 'lyrics-study'; Repo = 'LCP4CH3C0/spotify-lyrics-study'
                             Hint = 'click the button with two letters in the bottom bar (or profile menu > "Lyrics Study") to pick your language. While the lyrics are open, their lines go to Google Translate.' }
        audioVisualizer = @{ File = 'audioVisualizer.js'; Name = 'Audio Visualizer'; Slug = 'audio-visualizer'; Repo = 'LCP4CH3C0/spotify-lyrics-audiovisualizer'
                             Hint = 'click the button with three bars in the bottom bar to show the visualizer (profile menu > "Audio Visualizer" for its settings).' }
    }
    # Downloads come from GitHub. The tests point this at a local folder (file:///...).
    $rawBase = if ($env:SPOTIFY_LYRICS_RAW_BASE) { $env:SPOTIFY_LYRICS_RAW_BASE.TrimEnd('/') } else { 'https://raw.githubusercontent.com' }

    function Write-Step($text) { Write-Host "==> $text" -ForegroundColor Cyan }
    function Write-Fail($text) { $script:SpotifyLyricsFailed = $true; Write-Host $text -ForegroundColor Red }

    $chosen = if ($env:SPOTIFY_LYRICS_EXTENSIONS) { @($env:SPOTIFY_LYRICS_EXTENSIONS -split '[,; ]+' | Where-Object { $_ }) } else { @($product.Extensions) }
    foreach ($id in $chosen) {
        if (-not $catalog.Contains($id)) {
            Write-Fail "Unknown extension '$id'. Known: $($catalog.Keys -join ', ')."
            return
        }
    }
    $names = ($chosen | ForEach-Object { $catalog[$_].Name }) -join ', '

    # Spicetify refuses to run elevated, and files created as admin break later runs.
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Fail 'Do not run this as Administrator. Open a normal PowerShell window and try again.'
        return
    }

    # Spotify must be installed and opened once, otherwise Spicetify has nothing to patch.
    $isStore = [bool](Get-AppxPackage -Name 'SpotifyAB.SpotifyMusic' -ErrorAction SilentlyContinue)
    $isSite = Test-Path "$env:APPDATA\Spotify\Spotify.exe"
    if (-not $isStore -and -not $isSite) {
        Write-Fail 'Spotify is not installed. Install it from https://www.spotify.com/download, log in once, then run this again.'
        return
    }
    if ($isSite) { $isStore = $false } # the spotify.com version wins when both are present

    $prefs = if ($isStore) {
        Get-ChildItem "$env:LOCALAPPDATA\Packages\SpotifyAB.SpotifyMusic_*\LocalState\Spotify\prefs" -ErrorAction SilentlyContinue | Select-Object -First 1
    } else {
        Get-Item "$env:APPDATA\Spotify\prefs" -ErrorAction SilentlyContinue
    }
    if (-not $prefs) {
        Write-Fail 'Open Spotify once and log in, close it, then run this again.'
        return
    }

    function Find-Spicetify {
        $cmd = Get-Command spicetify -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
        if (Test-Path "$env:LOCALAPPDATA\spicetify\spicetify.exe") { return "$env:LOCALAPPDATA\spicetify\spicetify.exe" }
        return $null
    }

    # The Spicetify installer below runs in this same scope and has its own variables
    # (one of them is called $installedSpicetify), so this name must stay unique.
    $spotifyLyricsOwnsSpicetify = $false
    $spicetify = Find-Spicetify
    if (-not $spicetify) {
        $spotifyLyricsOwnsSpicetify = $true
        Write-Step 'Spicetify not found. Running the official Spicetify installer...'
        try {
            $spicetifyScript = [string](Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/spicetify/cli/main/install.ps1').Content
            # The official script ends by asking whether to also install the Spicetify
            # Marketplace, which these extensions do not need. Run it without that last
            # part. If the script changes and the part is not found, run all of it.
            $marketplacePart = $spicetifyScript.IndexOf('#region Marketplace')
            if ($marketplacePart -gt 0) { $spicetifyScript = $spicetifyScript.Substring(0, $marketplacePart) }
            Invoke-Expression $spicetifyScript
        } catch {
            Write-Fail "Could not install Spicetify: $($_.Exception.Message)"
            Write-Fail 'Install it by hand (https://spicetify.app/docs/getting-started) and run this again.'
            return
        }
        $spicetify = Find-Spicetify
        if (-not $spicetify) {
            Write-Fail 'Spicetify still not found after install. Close and reopen PowerShell, then run this again.'
            return
        }
    }

    # "spicetify -c" prints the config file path; extensions live next to it.
    $configFile = (& $spicetify -c | Select-Object -Last 1)
    $configDir = if ($configFile) { Split-Path -Parent $configFile.Trim() } else { $null }
    if (-not $configDir -or -not (Test-Path $configDir)) { $configDir = Join-Path $env:APPDATA 'spicetify' }
    $targetDir = Join-Path $configDir 'Extensions'
    New-Item -ItemType Directory -Force -Path $targetDir | Out-Null

    # Lyrics Color 1.1.0 and older had their own uninstaller copy, repair task and
    # marker. The shared ones below replace them.
    Unregister-ScheduledTask -TaskName 'Lyrics Color - repair after Spotify update' -Confirm:$false -ErrorAction SilentlyContinue
    foreach ($old in 'lyrics-color-uninstall.ps1', 'lyrics-color-repair.ps1', 'lyrics-color-repair.log') {
        Remove-Item -Force -Path (Join-Path $configDir $old) -Confirm:$false -ErrorAction SilentlyContinue
    }

    # Remember that Spicetify came with this installer. The uninstaller of the last
    # extension then removes it too; a Spicetify that was here before is never removed.
    $marker = Join-Path $configDir 'spotify-lyrics-installed-spicetify'
    $legacyMarker = Join-Path $configDir 'lyrics-color-installed-spicetify'
    if ($spotifyLyricsOwnsSpicetify -or (Test-Path $legacyMarker)) {
        Set-Content -Path $marker -Value 'Spicetify was installed by the installer of the Spotify lyrics extensions.' -Encoding ASCII
        Remove-Item -Force -Path $legacyMarker -Confirm:$false -ErrorAction SilentlyContinue
    }

    # Use the file next to this script when it is from the same repository; otherwise
    # download it.
    function Get-FamilyFile($repo, $relative, $destination) {
        $local = if ($PSScriptRoot -and $repo -eq $product.Repo) { Join-Path $PSScriptRoot "..\$relative" } else { $null }
        if ($local -and (Test-Path $local)) {
            Copy-Item -Path $local -Destination $destination -Force
        } else {
            $url = "$rawBase/$repo/$branch/$relative"
            Write-Step "Downloading $url"
            Invoke-WebRequest -UseBasicParsing $url -OutFile $destination
        }
    }

    foreach ($id in $chosen) {
        $extension = $catalog[$id]
        try {
            Get-FamilyFile $extension.Repo "extension/$($extension.File)" (Join-Path $targetDir $extension.File)
        } catch {
            Write-Fail "Could not get $($extension.Name): $($_.Exception.Message)"
            return
        }
    }
    Write-Step "$names copied to $targetDir"

    # Keep a copy of the uninstaller in a known place, with a small launcher and a Start
    # menu entry for each extension. The "Uninstall" box in the Lyrics Color panel points
    # to its entry, so uninstalling works without this folder and without typing anything.
    $uninstallTarget = Join-Path $configDir 'spotify-lyrics-uninstall.ps1'
    try {
        Get-FamilyFile $product.Repo 'scripts/uninstall.ps1' $uninstallTarget
    } catch {
        Write-Host "Could not save a copy of the uninstaller: $($_.Exception.Message)" -ForegroundColor Yellow
    }
    if (Test-Path $uninstallTarget) {
        # With two or more of the family installed, now or before, one more entry removes
        # them all. The uninstaller deletes it when fewer than two are left.
        $entries = @($chosen | ForEach-Object { @{ Name = $catalog[$_].Name; Launcher = "$($catalog[$_].Slug)-uninstall.cmd"; Argument = $_; Description = "Remove the $($catalog[$_].Name) extension from Spotify" } })
        if (@($catalog.Values | Where-Object { Test-Path (Join-Path $targetDir $_.File) }).Count -ge 2) {
            $entries += @{ Name = 'all Spotify lyrics extensions'; Launcher = 'spotify-lyrics-uninstall-all.cmd'; Argument = 'all'; Description = 'Remove Lyrics Color, Lyrics Study and Audio Visualizer from Spotify' }
        }
        foreach ($item in $entries) {
            try {
                # The launcher runs the copy for its extension, waits for a key so the
                # result can be read, and deletes itself. It leaves this folder first and
                # does all of it in one line, because the uninstaller may delete the folder.
                $launcher = Join-Path $configDir $item.Launcher
                $launcherLines = @(
                    '@echo off',
                    'set SPOTIFY_LYRICS_FROM_LAUNCHER=%~nx0',
                    'cd /d "%TEMP%"',
                    "powershell -NoProfile -ExecutionPolicy Bypass -File `"%~dp0spotify-lyrics-uninstall.ps1`" -Extensions $($item.Argument) & echo. & pause & (goto) 2>nul & del `"%~f0`" 2>nul"
                )
                Set-Content -Path $launcher -Value $launcherLines -Encoding ASCII
                $uninstallShell = New-Object -ComObject WScript.Shell
                $entry = $uninstallShell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) "Uninstall $($item.Name).lnk"))
                $entry.TargetPath = $launcher
                $entry.WorkingDirectory = $configDir
                $entry.Description = $item.Description
                $entry.Save()
            } catch {
                Write-Host "Could not create the Start menu entry for uninstalling $($item.Name): $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    }

    # After every Spotify update the extensions are gone until Spicetify applies again.
    # On the spotify.com version a scheduled task does that at the next Windows logon,
    # and only when Spotify really lost the changes (see repair.ps1). One task serves
    # every extension of the family. The Store version does not need it: its shortcut
    # starts Spotify through "spicetify auto". The task runs as you, with no
    # administrator rights, and the uninstaller of the last extension removes it.
    $repairTask = 'Spotify lyrics extensions - repair after Spotify update'
    $repairTarget = Join-Path $configDir 'spotify-lyrics-repair.ps1'
    if ($isStore) {
        # Left from an install on the spotify.com version.
        Unregister-ScheduledTask -TaskName $repairTask -Confirm:$false -ErrorAction SilentlyContinue
        Remove-Item -Force -Path $repairTarget -Confirm:$false -ErrorAction SilentlyContinue
    } else {
        try {
            Get-FamilyFile $product.Repo 'scripts/repair.ps1' $repairTarget
            $user = "$env:USERDOMAIN\$env:USERNAME"
            $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
            $trigger.Delay = 'PT30S' # after Spotify, when it starts with Windows
            $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$repairTarget`""
            $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
            $taskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
            Register-ScheduledTask -TaskName $repairTask -Description 'Puts the Spotify lyrics extensions (Lyrics Color, Lyrics Study, Audio Visualizer) back after a Spotify update. Does nothing when Spotify did not lose them. Removed with the last of them.' -Trigger $trigger -Action $action -Principal $principal -Settings $taskSettings -Force -ErrorAction Stop | Out-Null
            Write-Step 'Scheduled task created: after a Spotify update, the extensions come back at the next Windows logon.'
        } catch {
            Write-Host "Could not set up the repair after Spotify updates: $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host 'Everything else works. After a Spotify update, run this installer again.' -ForegroundColor Yellow
        }
    }

    # "config extensions <name>" appends to the list; skip the ones already enabled.
    foreach ($id in $chosen) {
        $file = $catalog[$id].File
        $enabled = (& $spicetify config extensions) -join ' '
        if ($enabled -notmatch [regex]::Escape($file)) {
            & $spicetify config extensions $file
            if ($LASTEXITCODE -ne 0) { Write-Fail 'Could not update the Spicetify config.'; return }
        }
    }

    if (Get-Process -Name Spotify -ErrorAction SilentlyContinue) {
        Write-Host 'Spotify is open. It will be closed and reopened to apply the changes; the music stops for a few seconds.' -ForegroundColor Yellow
    }
    Write-Step 'Patching Spotify...'
    if ($isStore) {
        Write-Host 'Microsoft Store version detected. Spicetify supports it only partly; see the README.' -ForegroundColor Yellow
        # Spicetify asks "Continue backing up anyway? [y/N]" for the Store version.
        'y' | & $spicetify backup apply
    } else {
        & $spicetify backup apply
    }
    if ($LASTEXITCODE -ne 0) {
        # A backup already exists from an earlier run: apply alone is enough.
        & $spicetify apply
    }
    if ($LASTEXITCODE -ne 0) {
        Write-Fail 'Spicetify could not patch Spotify.'
        Write-Fail 'If the lines above say that Spotify cannot be backed up, Spotify still has files changed by an older Spicetify: reinstall Spotify from https://www.spotify.com/download (your login is kept) and run this again.'
        Write-Fail 'Otherwise try: spicetify restore backup apply'
        return
    }

    # Lyrics Color 1.1.0 and older made a "Spotify (Lyrics Color)" shortcut on the
    # Microsoft Store version. The extensions now share "Spotify (Spicetify)".
    $legacyFiles = @(
        (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Spotify (Lyrics Color).lnk'),
        (Join-Path ([Environment]::GetFolderPath('Programs')) 'Spotify (Lyrics Color).lnk')
    )
    $legacyFiles += @(Get-ChildItem -Path $configDir -Filter 'lyrics-color-spotify*.ico' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
    foreach ($legacy in $legacyFiles) {
        if (Test-Path $legacy) {
            Remove-Item -Force -Path $legacy -Confirm:$false -ErrorAction SilentlyContinue
            if ($legacy -like '*.lnk') { Write-Host "Removed the old shortcut $legacy. If it was pinned to the taskbar, pin ""Spotify (Spicetify)"" in its place." -ForegroundColor Yellow }
        }
    }

    if ($isStore) {
        # The patched Store version only starts through "spicetify auto".
        # Two shortcuts: desktop, and Start menu so that it shows up when you search
        # for "Spotify" and can be pinned to the taskbar in place of the Store tile.
        try {
            $shell = New-Object -ComObject WScript.Shell
            # Give the shortcuts the Spotify icon. The Store folder name changes with every
            # Spotify update, so the logos that ship with the installed app are packed into
            # a stable .ico file next to the Spicetify config.
            #
            # In the app's logo files the green circle touches all four edges of the image.
            # Used as they are, the circle looks cut on a shortcut. So each size is redrawn
            # here from the largest logo, a little smaller and centered, which leaves a
            # margin around the circle like other Windows icons have. One drawing per size
            # Windows may ask for goes into the .ico, so none has to be stretched.
            # An .ico is a 6-byte header, one 16-byte entry per image, then the PNG files.
            $iconLocation = $null
            $package = Get-AppxPackage -Name 'SpotifyAB.SpotifyMusic' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($package) {
                $exe = Join-Path $package.InstallLocation 'Spotify.exe'
                $images = @()
                $logo = Join-Path $package.InstallLocation 'Assets\Square44x44Logo.targetsize-256_altform-unplated.png'
                if (Test-Path $logo) {
                    try {
                        Add-Type -AssemblyName System.Drawing
                        $source = [System.Drawing.Image]::FromFile($logo)
                        foreach ($size in 16, 20, 24, 32, 40, 48, 64, 72, 96, 256) {
                            # The smallest sizes are used as they ship: they are drawn by hand
                            # for those sizes, and shrinking the large logo that far blurs
                            # the three lines into a smudge.
                            $small = Join-Path $package.InstallLocation "Assets\Square44x44Logo.targetsize-${size}_altform-unplated.png"
                            if ($size -le 24 -and (Test-Path $small)) {
                                $images += [pscustomobject]@{ Size = $size; Bytes = [IO.File]::ReadAllBytes($small) }
                                continue
                            }
                            # The circle takes 88% of the box; at least one pixel of margin.
                            $margin = [Math]::Max(1, [int][Math]::Round($size * 0.06))
                            $bitmap = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
                            $graphics.Clear([System.Drawing.Color]::Transparent)
                            $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                            $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                            $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                            $graphics.DrawImage($source, $margin, $margin, $size - 2 * $margin, $size - 2 * $margin)
                            $graphics.Dispose()
                            $pngStream = New-Object IO.MemoryStream
                            $bitmap.Save($pngStream, [System.Drawing.Imaging.ImageFormat]::Png)
                            $bitmap.Dispose()
                            $images += [pscustomobject]@{ Size = $size; Bytes = $pngStream.ToArray() }
                        }
                        $source.Dispose()
                    } catch {
                        # Drawing is not available: fall back to the Spotify.exe icon below.
                        $images = @()
                    }
                }
                if ($images.Count -gt 0) {
                    $stream = New-Object IO.MemoryStream
                    $writer = New-Object IO.BinaryWriter($stream)
                    $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$images.Count) # reserved, type icon, image count
                    $offset = 6 + 16 * $images.Count
                    foreach ($image in $images) {
                        $dimension = if ($image.Size -ge 256) { 0 } else { $image.Size }                     # 0 means 256
                        $writer.Write([byte]$dimension); $writer.Write([byte]$dimension)                      # width, height
                        $writer.Write([byte]0); $writer.Write([byte]0)                                        # palette, reserved
                        $writer.Write([uint16]1); $writer.Write([uint16]32)                                   # planes, bits per pixel
                        $writer.Write([uint32]$image.Bytes.Length); $writer.Write([uint32]$offset)            # data size, data offset
                        $offset += $image.Bytes.Length
                    }
                    foreach ($image in $images) { $writer.Write($image.Bytes) }
                    $writer.Flush()
                    # Windows remembers the picture of an icon file by its path, and keeps
                    # showing the old picture when the file changes. So the file name carries
                    # a short fingerprint of its content: a new drawing gets a new name, and
                    # the same drawing keeps the same name however often the installer runs.
                    $icoBytes = $stream.ToArray()
                    $sha = [Security.Cryptography.SHA256]::Create()
                    $fingerprint = -join ($sha.ComputeHash($icoBytes)[0..3] | ForEach-Object { $_.ToString('x2') })
                    $icoPath = Join-Path $configDir "spotify-lyrics-icon-$fingerprint.ico"
                    Get-ChildItem -Path $configDir -Filter 'spotify-lyrics-icon*.ico' -ErrorAction SilentlyContinue |
                        Where-Object { $_.FullName -ne $icoPath } |
                        Remove-Item -Force -Confirm:$false -ErrorAction SilentlyContinue
                    [IO.File]::WriteAllBytes($icoPath, $icoBytes)
                    $iconLocation = "$icoPath,0"
                } elseif (Test-Path $exe) {
                    $iconLocation = "$exe,0"
                }
            }
            $folders = @(
                [Environment]::GetFolderPath('Desktop'),
                [Environment]::GetFolderPath('Programs')
            )
            foreach ($folder in $folders) {
                $shortcut = $shell.CreateShortcut((Join-Path $folder 'Spotify (Spicetify).lnk'))
                $shortcut.TargetPath = $spicetify
                $shortcut.Arguments = 'auto'
                $shortcut.WindowStyle = 7 # minimized console
                $shortcut.Description = 'Start Spotify with Spicetify extensions'
                if ($iconLocation) { $shortcut.IconLocation = $iconLocation }
                $shortcut.Save()
            }
            # Ask Windows to refresh its icon cache, so a changed icon shows without a restart.
            try { & "$env:SystemRoot\System32\ie4uinit.exe" -show } catch { }
            Write-Step 'Created the shortcut "Spotify (Spicetify)" on the desktop and in the Start menu.'
            Write-Host '    Open Spotify through it from now on. You can pin it to the taskbar.' -ForegroundColor Yellow
            Write-Host '    The normal Spotify icon opens Spotify WITHOUT the extensions.' -ForegroundColor Yellow
        } catch {
            Write-Host 'Could not create the shortcuts. Start Spotify with: spicetify auto' -ForegroundColor Yellow
        }
        & $spicetify auto
    } else {
        # The shortcut and its icon are only for the Microsoft Store version.
        $leftovers = @(
            (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Spotify (Spicetify).lnk'),
            (Join-Path ([Environment]::GetFolderPath('Programs')) 'Spotify (Spicetify).lnk')
        )
        $leftovers += @(Get-ChildItem -Path $configDir -Filter 'spotify-lyrics-icon*.ico' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        foreach ($leftover in $leftovers) {
            if (Test-Path $leftover) {
                Remove-Item -Force -Path $leftover -Confirm:$false -ErrorAction SilentlyContinue
                Write-Host "Removed $leftover (only needed for the Microsoft Store version)."
            }
        }
        Write-Host 'Open Spotify the normal way, from its own icon.' -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host "Done: $names." -ForegroundColor Green
    foreach ($id in $chosen) { Write-Host "In Spotify, $($catalog[$id].Hint)" -ForegroundColor Green }
    if ($isStore) {
        Write-Host 'After a Spotify update, open Spotify through the "Spotify (Spicetify)" shortcut; if the extensions are gone, run this installer again.' -ForegroundColor Green
    } else {
        Write-Host 'After a Spotify update, the extensions come back at the next Windows logon. To have them back at once, run this installer again.' -ForegroundColor Green
    }
}

$script:SpotifyLyricsFailed = $false
Install-SpotifyLyrics
if ($script:SpotifyLyricsFailed -and $PSCommandPath) { exit 1 }
