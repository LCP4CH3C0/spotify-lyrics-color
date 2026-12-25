# Security and transparency

This project changes how an app on your computer looks, and its installer runs commands for you. You should be able to check what it does before trusting it. This page lists everything it touches, so you do not have to take anyone's word for it.

The whole project is small on purpose. The installer, the uninstaller and the repair script are shared, word for word, with the [other extensions of the family](README.md#other-extensions-of-the-family); only a short "product" block at the top of the installer and uninstaller differs, and it names the extensions installed by default. The files that matter:

| File | Size | What to look for |
|---|---|---|
| `extension/lyricsColor.js` | about 1040 lines | The code that runs inside Spotify |
| `scripts/install.ps1` | about 430 lines | Windows installer |
| `scripts/repair.ps1` | about 115 lines | Windows, spotify.com version: re-applies Spicetify after a Spotify update. The installer copies it next to the Spicetify config as `spotify-lyrics-repair.ps1` and runs it from a scheduled task at logon |
| `scripts/install.sh` | about 215 lines | macOS and Linux installer |
| `scripts/uninstall.ps1`, `scripts/uninstall.sh` | about 260 and 185 lines | Uninstallers. The installer also leaves a copy next to the Spicetify config (`spotify-lyrics-uninstall.ps1` or `.sh`) and, for the extension, a small script that runs it: on Windows a launcher (`lyrics-color-uninstall.cmd`) with a Start menu entry "Uninstall Lyrics Color", on macOS and Linux `lyrics-color-uninstall.sh` |
| `userstyle/lyrics-color.user.css` | about 20 lines | Web player version, CSS only |

## What the extension does

- Adds one `<style>` element to the Spotify window, with five CSS color variables.
- Opens the lyrics when you open the panel, if they are not already showing, by pressing Spotify's own lyrics button.
- Adds one item, "Lyrics Color", to the profile menu and one button to the bottom bar. Both open the color panel.
- Saves your colors and the presets you create in Spotify's local storage on your computer, under the key `lyrics-color:settings`.

## What the extension does not do

- It makes **no network requests**. There is no `fetch`, no `XMLHttpRequest`, no WebSocket and no external script or font in the file. You can confirm with a search.
- It does not read your account, playlists, listening history, token or any Spotify data. The only Spotify APIs it uses are the menu, the bottom bar button, the popup, local storage, and the language setting. It also presses the lyrics button that is already on the page, and reads two things from Spotify, both kept on your device: the album name of the song that is playing and the colors Spotify wrote on the lyrics container, when you click "Save album colors".
- It does not collect or send anything. There is no analytics and no telemetry.
- It does not load code from the internet at run time. What you install is exactly the file in this repository.

Color values typed in the panel are accepted only if they match a six-digit hex color (`#rrggbb`), so text typed there cannot inject other CSS. Preset names are shown as plain text, never as HTML, and are limited to 50 characters and 5 presets. The same checks run again every time the saved settings are loaded.

## What the installer does

In order:

1. Stops if it is run as Administrator (Windows) or root (macOS, Linux). It never asks for elevated rights and never uses `sudo`.
2. Checks that Spotify is installed.
3. If Spicetify is missing, downloads and runs the **official Spicetify installer** from `raw.githubusercontent.com/spicetify/cli`. On Windows it runs that script without its last part, which only asks whether to also install the Spicetify Marketplace; this project does not need it.
4. Copies `lyricsColor.js` into the Spicetify `Extensions` folder. In one-command mode the file is downloaded from this repository on `raw.githubusercontent.com`. When you ask for another extension of the family with `SPOTIFY_LYRICS_EXTENSIONS`, its file is downloaded from its own repository there.
   It also leaves a copy of the uninstaller next to the Spicetify config and, on Windows, a Start menu entry that runs it, so uninstalling does not need the project folder.
5. Runs `spicetify config extensions lyricsColor.js`.
6. Runs `spicetify backup apply`. This is the step that modifies Spotify's local files; Spicetify keeps a backup of the originals.
7. Windows with the spotify.com version only: copies `repair.ps1` next to the Spicetify config and registers a scheduled task, "Spotify lyrics extensions - repair after Spotify update", one for all the extensions of the family. The task runs that script hidden, as you and without administrator rights, 30 seconds after you log in. The script reads two version numbers (`Spotify.exe` and the `[Backup]` entry of `config-xpui.ini`) and the list of enabled extensions; it also checks whether Spotify's original interface file, `Apps\xpui.spa`, is back. When one of the extensions of the family is enabled and the versions differ, it runs `spicetify backup apply`; when the version is the same but `xpui.spa` is back (Spotify was reinstalled), it runs `spicetify apply`. Either way it adds one line to `spotify-lyrics-repair.log`, saying whether the extensions are back in the files of Spotify; otherwise it changes nothing, and adds a line only when it finds something new. It contacts no address.
8. Windows with the Microsoft Store version only: creates the shortcut "Spotify (Spicetify)" on the desktop and in the Start menu. It runs `spicetify auto`. With the spotify.com version, a shortcut and icon left from an earlier Store install are deleted instead.

Those two addresses are the only places the installer contacts. It sends nothing about you or your machine.

Files and settings it changes:

| What | Where |
|---|---|
| The extension file | `%APPDATA%\spicetify\Extensions\` on Windows, `~/.config/spicetify/Extensions/` on macOS and Linux |
| One line in the Spicetify config | `config-xpui.ini`, the `extensions` entry |
| Spotify's interface files | patched by Spicetify, with a backup |
| A copy of the uninstaller, `spotify-lyrics-uninstall.ps1` or `.sh`, and for each extension a small script that runs it: `lyrics-color-uninstall.cmd` on Windows, `lyrics-color-uninstall.sh` on macOS and Linux | The Spicetify config folder |
| The Start menu entry "Uninstall Lyrics Color" | Windows only |
| With another extension of the family installed: `spotify-lyrics-uninstall-all.cmd` or `.sh`, which removes them all, and on Windows its Start menu entry "Uninstall all Spotify lyrics extensions" | The Spicetify config folder and the Start menu |
| The scheduled task "Spotify lyrics extensions - repair after Spotify update", its script `spotify-lyrics-repair.ps1` and, after its first check, `spotify-lyrics-repair.log` (at most 50 lines) | Task Scheduler and the Spicetify config folder; Windows, spotify.com version only |
| A one-line marker file, `spotify-lyrics-installed-spicetify`, written only when this installer was the one that installed Spicetify | The Spicetify config folder |
| Two shortcuts (desktop and Start menu) and their icon file, `spotify-lyrics-icon-<fingerprint>.ico`, drawn from the logo of your installed Spotify into the Spicetify config folder | Windows Store version only |

It does not change your Spicetify theme, other extensions, the registry, startup programs or system settings. The one thing that runs at logon is the scheduled task above, which is listed in Task Scheduler and can be disabled there.

Running the installer again, for an update or after a Spotify update, overwrites these same files. It creates no temporary files and no extra copies, and the repair log keeps only its last 50 lines, so nothing piles up. Spicetify's own `Backup` and `Extracted` folders are also replaced on each run, not added to.

## Read before you run

The one-command install pipes a script from the internet into your shell. That is convenient, and it also means you run whatever is at that address at that moment. If that bothers you, do it in two steps:

```powershell
# Windows
iwr -useb https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.ps1 -OutFile install.ps1
notepad install.ps1   # read it
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Or download the ZIP, read the files and run the installer from the folder. Windows does not run a script that carries the mark of a download, so unblock the ZIP first (right-click > Properties > Unblock) and unzip it after that. In that mode the installer uses the local extension file and downloads nothing from this repository.

For the strictest option, skip the installer and follow "Manual install" in the README: three commands that you type yourself.

## What you are trusting besides this project

- **Spicetify.** This project is an extension for [Spicetify](https://github.com/spicetify/cli), an open-source tool that modifies the Spotify desktop client. Spicetify does the patching. If you do not want Spotify's files modified at all, use the web player version, which is only a stylesheet in the Stylus browser extension.
- **Spotify's terms.** Modifying the client is not something Spotify supports. This project is not affiliated with Spotify. Use it at your own risk.

## Undoing everything

- Remove this extension: use "Uninstall" in the panel and then the Start menu entry "Uninstall Lyrics Color", or run the uninstaller (`uninstall-spotify-lyrics-color.cmd`, or `bash scripts/uninstall.sh`).
- If this installer was the one that installed Spicetify, the uninstaller also removes Spicetify: it closes Spotify, runs `spicetify restore`, checks that the original files are back, and only then deletes the Spicetify config folder and program folder and, on Windows, removes Spicetify from the user PATH. It keeps Spicetify if the config shows a theme, a custom app or another extension, or if the restore fails. If you already had Spicetify, the uninstaller never touches it.
- The extension never writes to your clipboard and never asks you to paste a command into a terminal.
- Remove every Spicetify change: `spicetify restore`.
- Reinstalling Spotify also brings back the original files.

## How this is tested

The test flows, including the simulated installer tests, are in [docs/TESTING.md](docs/TESTING.md). You can run them yourself.

## Reporting a problem

If you find a security problem, please open an issue in this repository. If it is something that should not be public yet, say so in the issue without the details and a private channel will be arranged.
