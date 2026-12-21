# Lyrics Color installer for Windows.
#
# Works in two ways:
#   1. From a clone or ZIP of the repository:   .\scripts\install.ps1   (or double-click install-spotify-lyrics-color.cmd)
#   2. Straight from GitHub, nothing to download by hand:
#        iwr -useb https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.ps1 | iex
#
# What it does, in order:
#   - installs Spicetify if it is missing (official installer);
#   - copies the extension and enables it;
#   - leaves a copy of the uninstaller next to the Spicetify config and an "Uninstall
#     Lyrics Color" entry in the Start menu, so that uninstalling needs neither this
#     folder nor a terminal;
#   - on the spotify.com version, saves repair.ps1 next to the Spicetify config and
#     registers a scheduled task that runs it at logon, to put the extension back
#     after a Spotify update;
#   - patches Spotify (spicetify backup apply);
#   - on the Microsoft Store version, creates a desktop shortcut that starts the patched Spotify.
#
# Everything is wrapped in a function and uses "return", never "exit", so running it
# through "iex" does not close your PowerShell window. When it runs from a file and
# something failed, the last line sets the exit code, for anything that calls it.

function Install-LyricsColor {
    $repo = 'LCP4CH3C0/spotify-lyrics-color'
    $branch = 'main'
    $extensionFile = 'lyricsColor.js'

    function Write-Step($text) { Write-Host "==> $text" -ForegroundColor Cyan }
    function Write-Fail($text) { $script:LyricsColorFailed = $true; Write-Host $text -ForegroundColor Red }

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
    $lyricsColorOwnsSpicetify = $false
    $spicetify = Find-Spicetify
    if (-not $spicetify) {
        $lyricsColorOwnsSpicetify = $true
        Write-Step 'Spicetify not found. Running the official Spicetify installer...'
        try {
            $spicetifyScript = [string](Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/spicetify/cli/main/install.ps1').Content
            # The official script ends by asking whether to also install the Spicetify
            # Marketplace, which this project does not need. Run it without that last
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
    $target = Join-Path $targetDir $extensionFile

    # Remember that Spicetify came with this installer. The uninstaller then offers to
    # remove it too; a Spicetify that was here before is never removed.
    if ($lyricsColorOwnsSpicetify) {
        Set-Content -Path (Join-Path $configDir 'lyrics-color-installed-spicetify') -Value 'Spicetify was installed by the Lyrics Color installer.' -Encoding ASCII
    }

    # Use the file next to this script when there is one; otherwise download it.
    $local = if ($PSScriptRoot) { Join-Path $PSScriptRoot "..\extension\$extensionFile" } else { $null }
    if ($local -and (Test-Path $local)) {
        Copy-Item -Path $local -Destination $target -Force
    } else {
        $url = "https://raw.githubusercontent.com/$repo/$branch/extension/$extensionFile"
        Write-Step "Downloading $url"
        try {
            Invoke-WebRequest -UseBasicParsing $url -OutFile $target
        } catch {
            Write-Fail "Download failed: $($_.Exception.Message)"
            return
        }
    }
    Write-Step "Extension copied to $targetDir"

    # Keep a copy of the uninstaller in a known place, with a small launcher and a Start
    # menu entry for it. The "Uninstall" box in the panel points to that entry, so
    # uninstalling works without this folder and without typing anything.
    $uninstallTarget = Join-Path $configDir 'lyrics-color-uninstall.ps1'
    $localUninstall = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'uninstall.ps1' } else { $null }
    try {
        if ($localUninstall -and (Test-Path $localUninstall)) {
            Copy-Item -Path $localUninstall -Destination $uninstallTarget -Force
        } else {
            Invoke-WebRequest -UseBasicParsing "https://raw.githubusercontent.com/$repo/$branch/scripts/uninstall.ps1" -OutFile $uninstallTarget
        }
    } catch {
        Write-Host "Could not save a copy of the uninstaller: $($_.Exception.Message)" -ForegroundColor Yellow
    }
    if (Test-Path $uninstallTarget) {
        try {
            # The launcher runs the copy, waits for a key so the result can be read, and
            # deletes itself. It leaves this folder first and does all of it in one line,
            # because the uninstaller may delete the folder the launcher is in.
            $launcher = Join-Path $configDir 'lyrics-color-uninstall.cmd'
            $launcherLines = @(
                '@echo off',
                'set LYRICS_COLOR_FROM_LAUNCHER=1',
                'cd /d "%TEMP%"',
                'powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0lyrics-color-uninstall.ps1" & echo. & pause & (goto) 2>nul & del "%~f0" 2>nul'
            )
            Set-Content -Path $launcher -Value $launcherLines -Encoding ASCII
            $uninstallShell = New-Object -ComObject WScript.Shell
            $entry = $uninstallShell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'Uninstall Lyrics Color.lnk'))
            $entry.TargetPath = $launcher
            $entry.WorkingDirectory = $configDir
            $entry.Description = 'Remove the Lyrics Color extension from Spotify'
            $entry.Save()
        } catch {
            Write-Host "Could not create the Start menu entry for uninstalling: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    # After every Spotify update the extension is gone until Spicetify applies again.
    # On the spotify.com version a scheduled task does that at the next Windows logon,
    # and only when Spotify really was updated (see repair.ps1). The Store version does
    # not need it: its shortcut starts Spotify through "spicetify auto". The task runs
    # as you, with no administrator rights, and the uninstaller removes it.
    $repairTask = 'Lyrics Color - repair after Spotify update'
    $repairTarget = Join-Path $configDir 'lyrics-color-repair.ps1'
    if ($isStore) {
        # Left from an install on the spotify.com version.
        Unregister-ScheduledTask -TaskName $repairTask -Confirm:$false -ErrorAction SilentlyContinue
        Remove-Item -Force -Path $repairTarget -Confirm:$false -ErrorAction SilentlyContinue
    } else {
        $localRepair = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'repair.ps1' } else { $null }
        try {
            if ($localRepair -and (Test-Path $localRepair)) {
                Copy-Item -Path $localRepair -Destination $repairTarget -Force
            } else {
                Invoke-WebRequest -UseBasicParsing "https://raw.githubusercontent.com/$repo/$branch/scripts/repair.ps1" -OutFile $repairTarget
            }
            $user = "$env:USERDOMAIN\$env:USERNAME"
            $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
            $trigger.Delay = 'PT30S' # after Spotify, when it starts with Windows
            $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$repairTarget`""
            $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
            $taskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
            Register-ScheduledTask -TaskName $repairTask -Description 'Puts the Lyrics Color extension back after a Spotify update. Does nothing when Spotify was not updated. Removed by "Uninstall Lyrics Color".' -Trigger $trigger -Action $action -Principal $principal -Settings $taskSettings -Force -ErrorAction Stop | Out-Null
            Write-Step 'Scheduled task created: after a Spotify update, the extension comes back at the next Windows logon.'
        } catch {
            Write-Host "Could not set up the repair after Spotify updates: $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host 'Everything else works. After a Spotify update, run this installer again.' -ForegroundColor Yellow
        }
    }

    # "config extensions <name>" appends to the list; skip it when already enabled.
    $enabled = (& $spicetify config extensions) -join ' '
    if ($enabled -notmatch [regex]::Escape($extensionFile)) {
        & $spicetify config extensions $extensionFile
        if ($LASTEXITCODE -ne 0) { Write-Fail 'Could not update the Spicetify config.'; return }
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
                    $icoPath = Join-Path $configDir "lyrics-color-spotify-$fingerprint.ico"
                    Get-ChildItem -Path $configDir -Filter 'lyrics-color-spotify*.ico' -ErrorAction SilentlyContinue |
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
                $shortcut = $shell.CreateShortcut((Join-Path $folder 'Spotify (Lyrics Color).lnk'))
                $shortcut.TargetPath = $spicetify
                $shortcut.Arguments = 'auto'
                $shortcut.WindowStyle = 7 # minimized console
                $shortcut.Description = 'Start Spotify with Spicetify extensions'
                if ($iconLocation) { $shortcut.IconLocation = $iconLocation }
                $shortcut.Save()
            }
            # Ask Windows to refresh its icon cache, so a changed icon shows without a restart.
            try { & "$env:SystemRoot\System32\ie4uinit.exe" -show } catch { }
            Write-Step 'Created the shortcut "Spotify (Lyrics Color)" on the desktop and in the Start menu.'
            Write-Host '    Open Spotify through it from now on. You can pin it to the taskbar.' -ForegroundColor Yellow
            Write-Host '    The normal Spotify icon opens Spotify WITHOUT the colors.' -ForegroundColor Yellow
        } catch {
            Write-Host 'Could not create the shortcuts. Start Spotify with: spicetify auto' -ForegroundColor Yellow
        }
        & $spicetify auto
    } else {
        # The spotify.com version opens patched from its normal icon. A shortcut and icon
        # left from an earlier install on the Microsoft Store version are only confusing
        # here, so they are removed.
        $leftovers = @(
            (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Spotify (Lyrics Color).lnk'),
            (Join-Path ([Environment]::GetFolderPath('Programs')) 'Spotify (Lyrics Color).lnk')
        )
        $leftovers += @(Get-ChildItem -Path $configDir -Filter 'lyrics-color-spotify*.ico' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        foreach ($leftover in $leftovers) {
            if (Test-Path $leftover) {
                Remove-Item -Force -Path $leftover -Confirm:$false -ErrorAction SilentlyContinue
                Write-Host "Removed $leftover (only needed for the Microsoft Store version)."
            }
        }
        Write-Host 'Open Spotify the normal way, from its own icon.' -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host 'Done. In Spotify, click the droplet button in the bottom bar (or profile menu > "Lyrics Color") to pick your colors.' -ForegroundColor Green
    if ($isStore) {
        Write-Host 'After a Spotify update, open Spotify through the "Spotify (Lyrics Color)" shortcut; if the colors are gone, run this installer again.' -ForegroundColor Green
    } else {
        Write-Host 'After a Spotify update, the extension comes back at the next Windows logon. To have it back at once, run this installer again.' -ForegroundColor Green
    }
}

$script:LyricsColorFailed = $false
Install-LyricsColor
if ($script:LyricsColorFailed -and $PSCommandPath) { exit 1 }
