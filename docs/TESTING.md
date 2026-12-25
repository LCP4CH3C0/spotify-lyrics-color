# Testing

This file is the full test flow for Spotify Lyrics Color, written so that anyone can repeat it and check the results for themselves.

There are two levels:

1. **Simulated tests.** Automatic, run in seconds, touch nothing on your machine. They prove the installer runs the right steps on Linux and macOS, and that the panel logic of the extension is right.
2. **Real tests.** Manual, on a real Spotify. They prove the panel shows up and the colors change. No script can do this part for you, because it needs a logged-in Spotify and a pair of eyes.

## The scenarios

| Code | Scenario | Windows | macOS | Linux |
|---|---|---|---|---|
| A | Desktop app from the Microsoft Store + Spicetify | yes | does not exist | does not exist |
| B | Web player (`open.spotify.com`) + Stylus | yes | yes | yes |
| C | Desktop app from spotify.com (or the distribution package) + Spicetify | yes | yes | yes |

That makes seven cells: A-Windows, B-Windows, B-macOS, B-Linux, C-Windows, C-macOS, C-Linux.

Phones and tablets are out of scope. See the README.

**Current state:** the three Windows cells (A, B and C) have been tested. The macOS and Linux cells have not; see the results table at the end.

## Level 1: simulated tests

### The extension

```bash
node tests/extension.test.js
```

Loads `extension/lyricsColor.js` against a small fake of the browser and of Spicetify, then uses the panel the way a person would: picks a color, types valid and invalid hex values, clicks each preset, saves, replaces and deletes a preset of its own, switches the custom colors off and on, and restarts with saved settings in English and in Portuguese. After each step it checks the CSS that was written and what was saved. It also checks that tampered saved values are ignored and that the extension still works when the bottom bar API is missing.

It checks logic only. It cannot tell whether the panel looks right or whether Spotify repaints; that is Level 2.

### The installer

```bash
bash tests/install-sh.test.sh
```

Works on Linux, macOS and Windows (Git Bash). The test creates a temporary home folder and puts a fake `spicetify` and a fake `uname` first on `PATH`. The fake `spicetify` only writes down the commands it receives. Your real Spotify and Spicetify are never touched.

For each simulated system (Linux, then macOS) it runs this cycle and checks every step:

1. install: the extension file is copied, it is identical to the one in the repository, it is enabled in the config, and `backup apply` is called;
2. install again: nothing is enabled twice;
3. uninstall: the extension is removed from the config and the file is deleted, and `spicetify restore` is **not** called;
4. uninstall again: no error when nothing is left;
5. install after uninstall: everything comes back;
6. uninstall with the "installed by this installer" marker and `SPOTIFY_LYRICS_REMOVE_SPICETIFY=no`: Spicetify is kept and `restore` is not called;
6b. the marker of Lyrics Color 1.1.0 (`lyrics-color-installed-spicetify`) is renamed by the installer;
6c. two extensions of the family, the second downloaded from a fake GitHub on disk: removing one keeps Spicetify and the other; removing the last one restores Spotify and deletes Spicetify;
7. the same marker with a theme in the Spicetify config: Spicetify is kept;
8. the same marker and nothing else in the config: `spicetify restore` is called and the Spicetify folder is deleted, with no question asked.

It also checks that the installer refuses an unknown system without touching anything.

The Windows installer (`scripts/install.ps1`) has no simulated test yet. What is checked for it automatically is the PowerShell syntax and that it refuses to run as Administrator.

## Level 2: real tests

Every real test is the same cycle: **clean, install, check, uninstall, check**. Use the installer from this repository in every case; do not install the extension by hand, because the installer is part of what is being tested.

Write down your Spotify version (profile menu > About Spotify), your Spicetify version (`spicetify -v`) and your OS version before you start.

### The checklist (same for A and C)

Run these after installing. Pick a song whose cover gives a strong color, such as red or pink.

| # | Check | Expected |
|---|---|---|
| 1 | Look at the bottom bar, left of the lyrics button, and at the profile menu (top right) | There is a droplet button in the bar and a "Lyrics Color" item in the menu |
| 2 | Click each one | The same panel opens with a "Custom colors" switch, a preview, three colors (background, current line, other lines) and three presets. If the lyrics were not open, they open behind the panel |
| 3 | Play the song and open the lyrics, without touching the panel first | Background is dark grey (`#1e1e1e`), current line is white: custom colors are on by default after a first install |
| 4 | Skip to a song with a different cover color | Background stays dark grey |
| 5 | In the panel, click the background color. Drag in the color square and on the hue bar | A small box with a color square and a hue bar floats under that color, with no eyedropper and no format button, and the rest of the panel does not move. The lyrics view changes while you drag, with no restart. Clicking the color again, or anywhere else in the panel, closes the picker |
| 6 | Type a hex value such as `#003344` in a hex field and press Tab | The color applies. An invalid value snaps back to the previous one |
| 7 | Click each preset (Gray, Black, White) | The lyrics view follows each one, the clicked preset is highlighted, and the form under the list shows its name. A preset is always highlighted, and the form is always visible, with "Delete" and "Save changes" and no "Cancel" |
| 7b | Pick your own colors, click "+ New", type a name, click "Save". Click another preset, then yours. Restart Spotify | Your preset appears at the end of the list, selected. It applies its colors when clicked and is still there, and still selected, after the restart. The name field stops at 50 characters and shows a counter. At five presets "+ New" and the album button are switched off |
| 7f | Select Black, change a color and the name, click "Save changes". Then click "Delete" | The starting preset takes the new name and colors; no extra preset is created. "Delete" removes the selected preset, the panel stays open, and the neighbouring preset becomes selected and applied. The last preset left cannot be deleted. "Save changes" only shows while the name or a color differs from the selected preset |
| 7g | Try to save a preset with a name that exists, then with the exact colors of an existing preset | Both are refused, with a message saying why |
| 7i | Click "Uninstall" at the bottom. Cancel. Click it again and confirm | A box opens in the middle with the panel dimmed behind it. Cancel changes nothing. Confirming erases the saved colors and presets (the panel returns to Gray) and shows two steps: close Spotify, then "Uninstall Lyrics Color" in the Start menu. Nothing is copied to the clipboard |
| 7k | Close Spotify. In the Start menu, run "Uninstall Lyrics Color" | A window shows what was removed and waits for a key. Afterwards the extension, the icon, both "Spotify (Spicetify)" shortcuts, the Start menu entry, `lyrics-color-uninstall.cmd` and `spotify-lyrics-uninstall.ps1` are gone (the last two stay while another extension of the family is installed) |
| 7h | With lyrics showing, click "Save the album colors as a preset", at the top | A preset named after the album appears, with the colors the lyrics have when the switch is off. The colors in use do not change. Clicking again for the same album is refused |
| 7j | Open the color picker, "Uninstall", click "Restore defaults" once, switch off and on | The panel never changes size. Only the presets part (the list and the form under it) may change its height |
| 7c | Close the panel with the ×, open it again and click outside it | The panel closes both ways |
| 7d | From the home screen, with a song that has lyrics, click the droplet | Spotify's normal lyrics view opens first, the same one the lyrics button opens, and then the panel opens once, without flashing. With the lyrics already open, they stay open |
| 7e | Click "Restore defaults" twice | The first click asks for confirmation. The second returns to Gray, switch on, with the three starting presets and none of yours |
| 8 | Turn the "Custom colors" switch off, then skip through a few songs | The album color comes back and changes from song to song. Turning the switch on brings your colors back. While it is off, the colors, the presets and the album button are dimmed and cannot be clicked; only the switch, "Restore defaults" and "Uninstall" work |
| 9 | Choose a color, close Spotify, open it again | Your color is still there |
| 10 | Look at the rest of Spotify (home, playlists, your theme) | Nothing else changed |
| 11 | Change Spotify's language (Settings > Language) between English, Portuguese, Spanish and Chinese, restart, open the panel | The panel texts follow the language. Any other language shows English |
| 11b | Run the installer a second time, then look in the Spicetify config folder | Your colors and presets are kept. No new files appeared: still one `lyricsColor.js`, one `.ico` (Store version only) and the same shortcuts |
| 12 | With a Spicetify theme or snippet that also sets the lyrics colors active, change a color in the panel | The panel still wins. This failed before the selector fix of 2026-12-08. Note that with such a theme active, switching "Custom colors" off shows the theme's colors and not the album color, because the theme is then the one in charge |

### The checklist for B (web player)

| # | Check | Expected |
|---|---|---|
| 1 | Install the userstyle in Stylus | Stylus shows "Spotify Lyrics Color" as active on `open.spotify.com` |
| 2 | Play a song with a strong cover color and open the lyrics | Background is dark grey, current line is white |
| 3 | Skip to a song with a different cover color | Background stays dark grey |
| 4 | Stylus icon > gear next to the style > change the background | The page changes as you pick |
| 5 | Disable the style in Stylus | The album color comes back |
| 6 | Reload the page with the style enabled | Your colors are still there |

### A-Windows: Microsoft Store version

1. **Clean.** Double-click `uninstall-spotify-lyrics-color.cmd`. Close Spotify.
2. **Install.** Double-click `install-spotify-lyrics-color.cmd`, or paste the one-line command from the README in a normal PowerShell window.
   - Expected: the installer says "Microsoft Store version detected", finishes with "Done", creates the shortcut "Spotify (Spicetify)" on the desktop and in the Start menu, and opens Spotify.
3. **Check.** Run the checklist. Open Spotify only through the shortcut.
4. **Store-specific checks.**
   - Close Spotify and open it through the shortcut again: the panel is still there.
   - Open Spotify through the Start menu instead: the panel is **not** there. This is the known Store limit, not a failure.
5. **Uninstall.** Double-click `uninstall-spotify-lyrics-color.cmd`.
   - Expected: "Lyrics Color removed", both shortcuts are gone.
6. **Check.** Open Spotify: no "Lyrics Color" item in the menu, lyrics use the album color again.

### C-Windows: version from spotify.com

1. **Prepare.** If you have the Store version, remove it (Settings > Apps > Spotify > Uninstall), install Spotify from https://www.spotify.com/download, open it, log in and close it.
2. **Clean.** Double-click `uninstall-spotify-lyrics-color.cmd`.
3. **Install.** Double-click `install-spotify-lyrics-color.cmd`, or use the one-line command.
   - Expected: no Store warning, no "Spotify (Spicetify)" shortcut (one left from an earlier Store install is removed), a line saying the scheduled task was created, ends with "Done".
4. **Check.** Open Spotify from the Start menu and run the checklist.
   - Repair task: in Task Scheduler there is "Spotify lyrics extensions - repair after Spotify update", running as you, at logon. `powershell -ExecutionPolicy Bypass -File "$env:APPDATA\spicetify\spotify-lyrics-repair.ps1" -DryRun` says "has not changed: nothing to do" and names the extensions found in Spotify. After a real Spotify update, log out and in: within a minute Spotify reopens with the droplet button, and `spotify-lyrics-repair.log` has a line with the two versions, "Result: done." and the names of the extensions.
5. **Uninstall.** Double-click `uninstall-spotify-lyrics-color.cmd`.
6. **Check.** No "Lyrics Color" item, album colors are back, and the repair task, `spotify-lyrics-repair.ps1` and its log are gone (they stay while another extension of the family is installed).
   - With two or more of the family: "Uninstall all Spotify lyrics extensions" is in the Start menu, removes them all, and is gone when only one is left.
7. **Fresh machine check, if you can.** Repeat steps 3 and 4 on a Windows user that never had Spicetify, to test the part where the installer installs Spicetify.

### C-macOS

1. **Prepare.** Install Spotify from https://www.spotify.com/download, open it, log in, quit it (Cmd+Q).
2. **Clean.** `bash scripts/uninstall.sh`
3. **Install.** `bash scripts/install.sh`
   - Expected: ends with "Done". macOS may ask permission for the terminal to change an app; allow it.
4. **Check.** Open Spotify and run the checklist.
5. **Uninstall.** `bash scripts/uninstall.sh`
6. **Check.** No "Lyrics Color" item, album colors are back.

### C-Linux

Note which package you have: the official apt repository, Flatpak, or your distribution package. Snap is not supported by Spicetify; with Snap the expected result is that the installer stops with a clear message and changes nothing.

1. **Prepare.** Install Spotify, open it, log in, close it. For apt and distribution packages, Spicetify needs write access to the Spotify folder; follow the Spicetify note for your package: https://spicetify.app/docs/advanced-usage/installation
2. **Clean.** `bash scripts/uninstall.sh`
3. **Install.** `bash scripts/install.sh`
   - Expected: ends with "Done". If it stops on permissions, the message points to the Spicetify page above.
4. **Check.** Open Spotify and run the checklist.
5. **Uninstall.** `bash scripts/uninstall.sh`
6. **Check.** No "Lyrics Color" item, album colors are back.

### B on Windows, macOS and Linux

Same steps on the three systems. Test at least one Chromium browser (Chrome, Edge, Brave) and Firefox.

1. **Clean.** Remove "Spotify Lyrics Color" from Stylus if it is there.
2. **Install.** Install Stylus, then open `userstyle/lyrics-color.user.css` in raw view and accept the install.
3. **Check.** Run the web player checklist.
4. **Uninstall.** Delete the style in Stylus.
5. **Check.** Reload: album colors are back.

## Level 3: live automated tests (Windows)

Two scripts in `tests/live/` drive the real Spotify on the machine they run on. They are not run in CI: they need Spotify logged in, the network, and Spicetify applied. Run them from a normal PowerShell window, not as Administrator (the installer and Spicetify refuse to run elevated, and so does the test).

**`run-live.ps1`** (needs Node 22 or newer) closes Spotify, opens it with the DevTools port on 127.0.0.1:9222, runs `live.test.mjs` and opens Spotify again the normal way, so the port is never left open. The test plays a song with lyrics (Shape of You), then checks that the extension is loaded, that the droplet opens the lyrics and then the panel, that each starting preset paints the background and the lines with its colors, that the current line takes the "current line" color, that the switch gives the album color back and that "Restore defaults" empties the storage. It saves screenshots, puts back what the extension saved, and leaves the song that was playing paused.

The test is split in two: `harness.mjs` (connecting, playing the song, putting things back) and `lyrics-color.section.mjs` (the checks). The harness is shared, unchanged, with the other extensions of the family, [Lyrics Study](https://github.com/LCP4CH3C0/spotify-lyrics-study) and [Audio Visualizer](https://github.com/LCP4CH3C0/spotify-lyrics-audiovisualizer), so their sections can run in one pass.

**`install-repair.ps1`** runs the real installer with the three extensions of the family: Lyrics Color from this repository, Lyrics Study and Audio Visualizer "downloaded" from a local copy of GitHub built from their clones next to this one (`SPOTIFY_LYRICS_RAW_BASE` points the installer at it). It checks the files, the Start menu entries, the one scheduled task, and that what Lyrics Color 1.1.0 left (its own task and copies) is gone. Then it simulates a Spotify update (`spicetify restore` puts back the original files and the backup version in the config is set to an older one) and starts the scheduled task itself, which must patch Spotify again. It also reinstalls Spotify in the same version with Spotify's own installer (`SpotifySetup.exe` from `download.scdn.co`, checked to be signed by Spotify AB) and checks that the task puts the extensions back. Then it runs the installed copy of the uninstaller for Lyrics Color alone (the other two and the task must stay), then with `all` for the other two (then everything shared must be gone), and installs the three again. The removal of Spicetify itself is not part of it: the test sets `SPOTIFY_LYRICS_REMOVE_SPICETIFY=no`. The simulated cycle in Level 1 covers that part.

## Results

One line per test run. Add yours through a pull request.

| Cell | Date | Versions | Result | Notes |
|---|---|---|---|---|
| Simulated installer, Linux and macOS | 2026-12-08 | run on Windows 11 with Git Bash | All checks passed | Simulation only, no real Spotify |
| Simulated extension logic | 2026-12-08 | Node 22+, run on Windows 11 | All checks passed | Simulation only, no real Spotify |
| A-Windows | 2026-12-08 | Spotify 1.3.12 (Store), Spicetify 2.46.7, Windows 11 | Pass | Several rounds on one machine. Confirmed in the real app: installer, shortcut, bottom bar button, panel in Portuguese, color changes on the current song, the switch returning to the album color for each song, saving and deleting presets. Found and fixed along the way: a leftover theme overriding the extension (the selector was made stronger), the "lines already sung" color that Spotify 1.3.12 no longer reads (removed from the panel), the panel closing when a preset was deleted, and opening the lyrics by address, which showed a broken page (now done through Spotify's own button). The newest panel (one list of presets, its own color picker, the uninstall box) was later used in the real app, and the uninstaller removed the extension, the shortcuts and the icon. Spanish and Chinese were not checked in the real app. |
| C-Windows | 2026-12-08 | Spotify 1.3.12 (spotify.com), Spicetify 2.46.7, Windows 11 | Pass | Same machine as A, after removing the Store app. The installer detected the spotify.com version and the panel and colors work from the normal Spotify icon. The uninstaller removed the extension and Spotify went back to the album colors. Spicetify was already installed in this round. |
| C-Windows, full removal | 2026-12-09 | Spotify from spotify.com, Spicetify downloaded by the installer that day, Windows 11 | Pass | Same machine. Uninstalled through the Start menu entry and answered yes to removing Spicetify: Spotify went back to its original files and both Spicetify folders were deleted. Then `install-spotify-lyrics-color.cmd` installed Spicetify from scratch and the panel came back. |
| C-Windows, single downloaded `install-spotify-lyrics-color.cmd` | 2026-12-09 | Spotify from spotify.com, Spicetify 2.46.7 downloaded by the installer, Windows 11 with Smart App Control on | Pass, after unblocking | `install-spotify-lyrics-color.cmd` downloaded from the release page, with no project folder. A double-click was blocked by Smart App Control with no option to continue; the same happened with `install-spotify-lyrics-color.cmd` from the extracted ZIP. After Properties > Unblock on the single file, it ran, installed Spicetify from scratch and the droplet button appeared. Unblocking the ZIP before extracting was not tried. |
| C-Windows, one-command install | 2026-12-09 | Same machine | Pass | The one-line PowerShell command from the README, against the public repository. |
| B-Windows, public link | 2026-12-09 | Chrome with Stylus, Windows 11 | Pass | The `.user.css` link in the README opened the Stylus install page from the public repository. |
| C-Windows, full removal without a question | 2026-12-09 | Spotify from spotify.com, Spicetify 2.46.7 installed by the installer, Windows 11 | Pass | Run from the project folder. The installer installed Spicetify without the Marketplace question and wrote the marker by itself. The uninstaller, started from the Start menu with Spotify open, closed Spotify, restored the original files and deleted Spicetify with no question. Found and fixed on the way: the marker was never written, because the official Spicetify script reuses a variable name; and an earlier uninstaller deleted Spicetify even when the restore had failed with Spotify open, which left Spotify needing a reinstall. |
| B-Windows | 2026-12-08 | Chrome with Stylus, Windows 11 | Pass | Stylus opened its install page from an address ending in `.user.css`, the lyrics took the colors, the Stylus pickers changed them, disabling the style brought the album color back, and the colors were still there after a reload. Firefox and other browsers not tested. |
| C-Windows, live automated (`run-live.ps1`) | 2026-12-21 | Spotify 1.3.14.3042 (spotify.com), Spicetify 2.46.7, Windows 11 | Pass, 19 of 19 | Lyrics Color together with Lyrics Study and Audio Visualizer in the real app (9 of 19 checks are Lyrics Color's; run alone, 9 of 9). Found on the way: the window covered by another one stops drawing, which made the hover and the visualizer look broken (the script now starts Spotify with the switches that keep it drawing); Bohemian Rhapsody has no audio analysis in Spotify, so it cannot be the test song. |
| C-Windows, install, update repair, uninstall (`install-repair.ps1`) | 2026-12-21 | Same | Pass, 29 of 29 | Run without administrator rights. The scheduled task, started after a simulated update with Spotify closed, patched Spotify again, wrote "Result: done" and left Spotify closed. The uninstaller removed the task, the copies and the Start menu entry and kept Spicetify with the prototypes. A real update by Spotify's own updater has not been seen yet. |
| C-Windows, `install-repair.ps1` with the reinstall | 2026-12-21 | Same | Pass, 33 of 33 | Spotify's own installer, run over a patched Spotify of the same version, put `xpui.spa` back and left the patched `xpui` folder: Spotify loaded the original, Spicetify and the extension were gone, and the repair task did nothing because the version had not changed. Fixed in `repair.ps1` (it now also looks for `xpui.spa`) and checked again in the real app. An update in that same state (original `xpui.spa` beside the old folder, older backup version) was repaired by `spicetify backup apply`. A downgrade to test Spotify's own updater was not possible: Spotify's CDN refuses old installers (403). |
| C-Windows, `install-repair.ps1`, shared installer (1.2.0) | 2026-12-21 | Same | Pass, 40 of 40 | Started from a 1.1.0 install: the installer removed the old task and copies and renamed the Spicetify marker. The three extensions installed together, one task repaired all three after the simulated update and after the reinstall with Spotify's installer. Uninstalling Lyrics Color alone kept the other two loaded in Spotify and the task in place; uninstalling the other two removed the task, the copies, the launchers and the Start menu entries. |
| C-Windows, `install-repair.ps1` and live tests, 1.3.0 | 2026-12-25 | Same | Pass, 41 of 41 and 20 of 20 | Started from a computer without Spicetify, installed with the installer of spotify-lyrics-suite. The repair log named the three extensions as back in Spotify after the simulated update and after the reinstall. |
| C-Windows, Start menu entries, by hand | 2026-12-25 | Same | Pass | The three removed one by one in another order (1.2.0), and later all at once with "Uninstall all Spotify lyrics extensions" (1.3.0). Both times nothing was left: no Spicetify folders, task, shortcuts or PATH entry, and Spotify had its original files. A real update by Spotify's own updater has still not been seen. |
| B-macOS | | | Not tested yet | |
| B-Linux | | | Not tested yet | |
| C-macOS | | | Not tested yet | |
| C-Linux | | | Not tested yet | |
