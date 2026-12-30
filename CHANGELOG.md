# Changelog

All notable changes to this project are listed here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.1] - 2026-12-30

### Changed

- The "Uninstall" button left the panel. It could only erase the saved colors, and uninstalling had to be finished outside Spotify anyway. The panel now says where to uninstall, and "Restore defaults" erases the saved colors.
- The README is in English only.

## [1.3.0] - 2026-12-25

### Added

- With two or more extensions of the family installed, one more Start menu entry, "Uninstall all Spotify lyrics extensions", removes them all at once (on macOS and Linux, `spotify-lyrics-uninstall-all.sh` in the Spicetify config folder). It goes away when only one is left. The uninstall scripts take `all` as a name.

### Changed

- The repair log (`spotify-lyrics-repair.log`) says whether the extensions really are in Spotify after a repair. A repair that leaves them out is logged as failed even when Spicetify reports no error. A check with nothing to do is logged too, once, until it finds something new.

## [1.2.0] - 2026-12-21

### Changed

- The installer, uninstaller and repair script are now shared with the other extensions of the family, [Lyrics Study](https://github.com/LCP4CH3C0/spotify-lyrics-study) and [Audio Visualizer](https://github.com/LCP4CH3C0/spotify-lyrics-audiovisualizer). They can be installed together (`SPOTIFY_LYRICS_EXTENSIONS`, or [spotify-lyrics-suite](https://github.com/LCP4CH3C0/spotify-lyrics-suite) for all three) and share one repair task, "Spotify lyrics extensions - repair after Spotify update". Each extension keeps its own "Uninstall <name>" entry; removing one leaves the others working.
- Renamed files and names, with the old ones removed or renamed by the installer: the repair task (was "Lyrics Color - repair after Spotify update"), `spotify-lyrics-repair.ps1` and `.log`, `spotify-lyrics-uninstall.ps1`, the marker `spotify-lyrics-installed-spicetify`, and on the Microsoft Store version the shortcut "Spotify (Spicetify)" (was "Spotify (Lyrics Color)"; pin the new one if you had pinned the old one). `lyrics-color-uninstall.cmd`, `lyrics-color-uninstall.sh` and the Start menu entry "Uninstall Lyrics Color" keep their names.
- `LYRICS_COLOR_REMOVE_SPICETIFY` is now `SPOTIFY_LYRICS_REMOVE_SPICETIFY`; the old name still works.

## [1.1.0] - 2026-12-21

### Added

- Windows, Spotify from spotify.com: after a Spotify update the extension comes back by itself at the next logon. The installer registers a scheduled task, "Lyrics Color - repair after Spotify update", that runs `spicetify backup apply` when the Spotify version differs from the one Spicetify patched, and `spicetify apply` when Spotify was reinstalled in the same version (its original files are back). Otherwise it does nothing. The uninstaller removes it.
- The droplet button in the bottom bar is shown as on (green, with a dot under it) while the custom colors are on.
- Live tests for Windows in `tests/live/`: one drives the real Spotify through the DevTools port, one runs the installer, a simulated Spotify update with the repair task, and the uninstaller. Not run in CI.

## [1.0.0] - 2026-12-09

First public version.

### Added

- Spicetify extension that replaces the album-colored lyrics background with colors you choose.
- Panel inside Spotify, opened from a button in the bottom bar or from the profile menu:
  - "Custom colors" switch, on by default; off returns to the album color;
  - its own color picker (color square and hue bar) and a hex field for the background, the current line and the other lines;
  - presets, up to five, starting with Gray (default), Black and White;
  - every preset can be renamed, recolored or deleted, with no repeated names or colors;
  - "Save album colors", a preset from the cover colors of the song that is playing, named after the album;
  - opens the lyrics view first when it is not already showing;
  - "Restore defaults", which also removes everything the extension saved;
  - "Uninstall", which erases the saved colors and points to the "Uninstall Lyrics Color" entry in the Start menu;
  - live preview;
  - English, Portuguese, Spanish and Chinese (Simplified), following Spotify's language.
- One-command and double-click installers for Windows, including the Microsoft Store version of Spotify (desktop and Start menu shortcut with the Spotify icon).
- Installer and uninstaller for macOS and Linux.
- The installers leave a copy of the uninstaller next to the Spicetify config, so uninstalling does not need the project folder.
- When the installer was the one that installed Spicetify, the uninstaller removes Spicetify too and puts Spotify back to its original files, unless a theme, a custom app or another extension was added to Spicetify in the meantime. A Spicetify that was already there is never touched.
- `install-spotify-lyrics-color.cmd` and `uninstall-spotify-lyrics-color.cmd` wait for a key before closing, so the result can be read.
- `install-spotify-lyrics-color.cmd` works as a single downloaded file: without the project folder next to it, it fetches the installer script from the repository.
- Userstyle for the web player, with color pickers in Stylus.
- Simulated tests for the panel logic and for the macOS and Linux installer, run in CI.
- Documentation: architecture, security and transparency, test flows.

### Known limits

- Real-world testing so far covers only Windows, on one machine: the Microsoft Store version and the spotify.com version. See `docs/TESTING.md`.
- The web player needs Stylus, a third-party browser extension, and has been tested only in Chrome. The colors are changed in the Stylus menu; there is no panel on the page. A dedicated browser extension is a possibility for later.
- Windows does not run a script downloaded from the internet until it is unblocked (Properties > Unblock). With Smart App Control turned on there is no "run anyway" option. The one-command install is not affected. A signed installer would remove this step and is not planned for now.
- A Spotify update removes the modification until the installer is run again.
- The Microsoft Store version of Spotify must be opened through the "Spotify (Lyrics Color)" shortcut.
