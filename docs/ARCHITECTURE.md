# Architecture

How Spotify Lyrics Color works under the hood, for the curious. No part of this is needed to use the project.

## The short version

Spotify's lyrics view reads its colors from a handful of CSS variables. Spotify fills them in from the album cover. This project sets the same variables with a higher priority, using colors you choose. That is the whole trick. Everything else in the repository exists to get that one CSS rule into Spotify and to let you change it comfortably.

```mermaid
flowchart LR
    A[Album cover] -->|Spotify extracts a palette| B[Inline style on the lyrics container]
    B --> C{CSS cascade}
    D[Your colors] -->|this project, with !important| C
    C -->|your colors win| E[Lyrics view]
```

## How Spotify colors the lyrics

The Spotify desktop app is a web page running inside an embedded Chromium. Its interface is ordinary HTML, CSS and JavaScript, shipped in an archive called `xpui.spa`. The web player at `open.spotify.com` runs largely the same code in your browser.

When a track starts, Spotify's code extracts a palette from the cover art and writes it onto the lyrics container as an inline style, roughly like this:

```html
<div style="--lyrics-color-background: rgb(180, 20, 40);
            --lyrics-color-active: ...;
            --lyrics-color-inactive: ...;
            --lyrics-color-passed: ...;">
```

Spotify's stylesheet then uses those variables, for example `background-color: var(--lyrics-color-background)`. So the page is never painted with a fixed color; it is painted with whatever those variables hold at the moment.

This was confirmed by reading the `xpui.spa` of Spotify 1.3.12: the variables are assigned in JavaScript from the cover palette and consumed in the CSS.

## The override

CSS has a fixed order of precedence. A normal inline style beats a normal stylesheet rule, but a stylesheet rule marked `!important` beats a normal inline style. Spotify's inline values are not marked `!important`, so this rule wins:

```css
* {
  --lyrics-color-background: #1e1e1e !important;
  --lyrics-color-active: #ffffff !important;
  --lyrics-color-passed: #858585 !important;
  --lyrics-color-inactive: #858585 !important;
  --lyrics-color-messaging: #858585 !important;
}
```

The selector is `*` because the container's class names are generated and change between Spotify versions. The variable names have been much more stable than the class names, so the rule targets the names and not the elements. Outside the lyrics view nothing reads these variables, so nothing else changes.

The extension writes the rule with a stronger selector, `:root:root, :root:root *`. The reason was found in testing: Spicetify loads a theme's `user.css` at the end of the page body, after the extension's style element. When a theme sets the same variables with `* { ... !important }`, both rules are `!important`, both have the same specificity, and the later one wins, so the panel had no visible effect. Raising the specificity makes the extension win regardless of load order.

Spotify keeps computing and writing the album palette on every track. The override does not stop that; it just outranks it. Turning the override off brings the album color back immediately.

## Two ways to deliver the same rule

| Delivery | Where the rule lives | Who puts it there |
|---|---|---|
| Spicetify extension (`extension/lyricsColor.js`) | A `<style>` element created at run time | JavaScript running inside Spotify |
| Userstyle (`userstyle/lyrics-color.user.css`) | A stylesheet injected by the browser | The Stylus browser extension |

The extension is the main path because it is the only one that can offer a panel inside Spotify.

## The extension

One file, no dependencies, no build step. What it does when Spotify starts:

```mermaid
sequenceDiagram
    participant S as Spotify window
    participant E as lyricsColor.js
    participant L as Local storage
    S->>E: load the extension
    E->>E: wait until Spicetify's APIs exist
    E->>L: read "lyrics-color:settings"
    L-->>E: saved colors, or nothing
    E->>S: add a style element with the rule
    E->>S: add the menu item and the bottom bar button
    Note over S,E: later, when you use the panel
    S->>E: you pick a color
    E->>L: save
    E->>S: rewrite the style element
```

The parts:

- **Waiting for Spicetify.** Extensions can load before Spicetify has finished setting up. The file checks for the APIs it needs and retries every 300 ms until they exist.
- **Settings.** One object: an on/off flag (off means "use the album color"), three colors and the list of your own presets. Loading validates every value against a six-digit hex pattern and falls back to the default for anything else, so a corrupt or tampered value cannot inject CSS.
- **Presets.** Up to five, in one list stored in the same settings object, together with the position of the selected one. A fresh install starts with three (Gray, Black, White), and they are ordinary presets: they can be renamed, recolored or deleted. A starting preset is stored by its label until it is renamed, so its name follows Spotify's language. Names are shown as plain text and capped in length; colors pass the same hex check; anything malformed is dropped on load, and if nothing survives the three starting presets come back.
- **Rendering.** One `<style id="lyrics-color-style">` element. With the "Custom colors" switch on, it holds the rule above with your colors. With it off, it is empty, and Spotify's album colors show again. Changing a color rewrites the text of that element, and the browser repaints. That is why there is no restart and no apply step.
- **Panel.** Built with plain DOM calls and shown through Spicetify's popup. There is no framework.
- **Language.** The panel reads Spotify's own language setting through `Spicetify.Locale` and shows its texts in English, Portuguese, Spanish or Chinese (Simplified). Any other language falls back to English. Spotify applies a language change only after a restart, so the panel changes then too, together with the rest of the app. Names the user gave to presets are stored as typed and never translated; only the three starting presets follow the language, and only until they are renamed. Adding one means adding a block to the `TEXTS` table.
- **Opening the lyrics.** Opening the panel shows the lyrics when they are not already showing, by pressing Spotify's own lyrics button. The first version navigated to the lyrics address instead; in Spotify 1.3.12 that opens a different, half-working page, so it was replaced. The button is left alone when the lyrics are already open (pressing would close them) or when it is disabled because the song has no lyrics.
- **Color picker.** The panel draws its own: a saturation and brightness square, a hue bar, and the row's hex field. The browser's native picker cannot be styled or trimmed, and it brings an eyedropper and a format button that do not belong here. The picker keeps hue, saturation and brightness separately from the hex value, because greys have no hue and the bar would otherwise jump back to red.
- **Closing.** Spicetify's popup removes itself in two steps, and if the first throws the popup stays on screen. The extension adds its own handlers to the close button and to clicks outside the panel, which remove the popup if it is still there.
- **Deleting a preset.** Removes the selected preset, then selects and applies its neighbour, so one preset is always selected. The last one left cannot be deleted. The click is stopped before it reaches Spotify's popup, which closes on clicks it no longer recognises as its own.
- **Order of opening.** When the lyrics have to be opened, the panel waits for them: it checks the lyrics button every 100 ms until it reports the lyrics as showing, for up to 2 seconds, and only then opens. Opening both at once made the panel appear, vanish and come back while the page changed underneath.
- **Layout.** Three parts separated by thin lines: the switch with the album button, the colors with the presets, and the footer. The panel keeps its size: only the list of presets can make it taller. The form for a preset opens under the list. Everything else that comes and goes (the color picker, notices, the uninstall steps) floats over the panel instead of pushing its content.
- **Editing a preset.** The form under the list is always visible and always about the selected preset: clicking a preset applies and selects it, and "Save changes" writes the name and the colors now in the panel back to it. Changing a color does not change the preset until it is saved, and the save button only shows while the name or a color differs from what is stored. "+ New" turns the same form into naming a new preset; clicking any preset leaves that.
- **Uninstall.** Spotify gives an extension no way to remove its own file or to run a program. The "Uninstall" link opens a box in the middle of the panel, with the panel faded and locked behind it. On confirmation it erases the saved settings, the one part only code inside Spotify can do, and then says how to finish: close Spotify and, on Windows, choose "Uninstall Lyrics Color" in the Start menu. The installer creates that entry; it starts a copy of the uninstaller kept next to the Spicetify config, so the project folder is not needed. An earlier draft copied a PowerShell command to the clipboard and asked the user to paste it into a terminal. Windows Defender flagged that as "ClickFix", a social-engineering pattern used by malware, and it was right to: software should not train people to do that. The extension does not touch the clipboard.
- **No repeated presets.** A preset is refused if another one has the same name (ignoring case) or exactly the same three colors.
- **Album colors.** Spotify writes the album palette as inline CSS variables on the lyrics container, and they stay there while this extension overrides them. "Save album colors" reads those values, converts them to hex (a see-through text color is mixed with the background) and saves them under the album name, taken from Spicetify's player data.
- **Switch off.** While "Custom colors" is off, everything below the switch is dimmed and locked (no clicks, no keyboard), and the color picker closes. The colors and presets only mean something when they are in use, so the switch has to be turned on first.
- **Restore defaults.** Removes the saved settings from Spotify's storage and returns the panel to its first-install state. The saved settings live inside Spotify, so the uninstaller cannot remove them; this button is the way to do it.
- **Entry points.** A profile menu item and a bottom bar button, both through Spicetify's public APIs. The bar button is optional: if the API is missing, the menu item still works.

Spotify defines five variables but, as of version 1.3.12, its stylesheet reads only three: background, active and inactive. `--lyrics-color-passed` is still written by Spotify's code and used nowhere; sung lines are drawn with the inactive color at half opacity. This was found in testing, when changing that color did nothing. The panel therefore offers three colors, and the extension sets `passed` and `messaging` to the inactive color for versions that may still read them.

Sung lines cannot be given their own color without targeting Spotify's generated class names, which change between releases. That fragility is what this project avoids.

The extension makes no network requests and reads no Spotify data. See [SECURITY.md](../SECURITY.md).

## What Spicetify does

[Spicetify](https://github.com/spicetify/cli) is the tool that gets extensions into the desktop app. This project does not patch Spotify itself; it hands one file to Spicetify.

```mermaid
flowchart TD
    A[spicetify backup] --> B[Copy the original xpui.spa to a Backup folder]
    B --> C[Extract it and preprocess the files]
    D[spicetify apply] --> E[Write the processed interface files where Spotify loads them]
    E --> F[Add Spicetify's helper script, your theme CSS and your extensions]
    F --> G[Restart Spotify]
```

- **Backup** keeps the untouched original, which is what `spicetify restore` puts back.
- **Apply** writes a modified copy of the interface with the extras added. Extensions listed in `config-xpui.ini` are copied in and loaded by the page.
- **A Spotify update** replaces the interface files with new originals, which removes the modification. Running apply again restores it. Your colors survive, because they are stored in Spotify's local storage and not in those files.

### The Microsoft Store version

The Store version is installed in `C:\Program Files\WindowsApps`, which is read-only. Spicetify cannot write there, so it writes the modified interface to `%APPDATA%\spicetify\AppX` and starts Spotify with `--app-directory` pointing at that folder. `spicetify auto` does this.

The consequence: starting Spotify from the Start menu runs it without that argument, so it loads the untouched interface and the extension is absent. The modification is not lost; it is just not being loaded. This is why the installer creates a desktop shortcut that runs `spicetify auto`, and why the version from spotify.com is the better choice.

## The installers

`scripts/install.ps1` (Windows) and `scripts/install.sh` (macOS, Linux) do the same thing:

```mermaid
flowchart TD
    A[Start] --> B{Running as admin or root?}
    B -->|yes| X[Stop]
    B -->|no| C{Spotify installed?}
    C -->|no| X
    C -->|yes| D{Spicetify installed?}
    D -->|no| E[Run the official Spicetify installer]
    D -->|yes| F
    E --> F{Extension file next to the script?}
    F -->|yes| G[Copy it]
    F -->|no| H[Download it from this repository]
    G --> I[Enable it in the Spicetify config, once]
    H --> I
    I --> J[spicetify backup apply, falling back to apply]
    J --> K{Windows Store version?}
    K -->|yes| L[Create the desktop shortcut and start Spotify through it]
    K -->|no| N[Remove a shortcut left from an earlier Store install; Windows: register the repair task]
    N --> M[Done]
    L --> M
```

Design choices worth knowing:

- **One installer for the family.** Lyrics Color, Lyrics Study and Audio Visualizer ship the same `install`, `uninstall` and `repair` scripts. A catalog inside them says where each extension comes from; a "product" block at the top (between `# --- product ---` and `# --- end of product ---`) names the ones a repository installs by default, and is the only part that differs between repositories. Everything shared is shared once: one repair task, one uninstaller copy, one Store shortcut, one marker. Each extension gets its own small uninstall launcher, because the panel of each one names its own Start menu entry. The uninstaller removes the shared parts, and Spicetify when the installer brought it, only with the last extension of the family. Lyrics Color 1.1.0 and older had their own task, copies and marker under `lyrics-color-*` names; the installer removes or renames them.
- **No elevation.** Spicetify refuses to run elevated, and files created as administrator would break later runs. The installers stop early instead of failing halfway.
- **Local file first.** When run from a clone or ZIP, the installer uses the extension file beside it and downloads nothing from this repository. The download only happens in one-command mode.
- **Idempotent.** Running the installer twice does not enable the extension twice. This is also what makes "run the installer again" the answer after a Spotify update.
- **Safe under `iex`.** The PowerShell script is wrapped in a function and never calls `exit`, so the one-command install cannot close your terminal window.
- **Updates are a reinstall.** There is no updater. A new version is installed by running the installer again, which overwrites the extension file in place. Settings live in Spotify's local storage, outside that file, so they survive. The extension never checks for updates, because that would need a network request.
- **Repair after Spotify updates (Windows, spotify.com version).** A Spotify update replaces the patched files, and the extension cannot notice, because after an update it is not loaded at all. So the repair has to come from outside Spotify. The installer copies `scripts/repair.ps1` next to the Spicetify config as `spotify-lyrics-repair.ps1` and registers a scheduled task that runs it hidden, 30 seconds after logon (late enough for a Spotify that starts with Windows). The script compares the version of `Spotify.exe` with the `[Backup] version` in `config-xpui.ini`; when they differ it runs `spicetify backup apply`. When they are the same but `Apps\xpui.spa` is back, Spotify was reinstalled in the same version: Spotify's own installer puts the original `xpui.spa` back and leaves Spicetify's `xpui` folder beside it, and Spotify then loads the original file, so the version alone would miss it; the backup of that version is still good, and it runs `spicetify apply`. Either way it restarts Spotify if it was open, leaves it closed otherwise, and logs one line. That line does not rely on the exit code of Spicetify alone: the script looks in the patched files for each enabled extension (its file, its name in `index.html`, no `xpui.spa` left to be loaded instead) and logs a failure when one is missing. A check with nothing to do is logged only when its text differs from the last line, so the log shows the version before an update without growing at every logon. It also does nothing when none of the extensions of the family is enabled. The task runs as the user with limited rights; a logon task for one's own account needs no administrator. A logon task was chosen over a startup-folder entry or a `Run` registry key because it can wait for Spotify and is listed, with a description, in Task Scheduler. The Store version has no task, since `spicetify auto` in its shortcut does the same on every start. `repair.ps1 -DryRun` prints what it would do and changes nothing.
- **The Store shortcut icon.** The shortcut needs an icon, and the Store app's folder name changes with every Spotify update. The installer builds one `.ico` in the Spicetify config folder from the logo images that ship with the installed app, one drawing per size. In those images the green circle touches the edges, which looks cut on a shortcut, so sizes from 32 pixels up are redrawn slightly smaller with a margin. The file name ends in a short fingerprint of the content, because Windows caches icons by path and would keep showing an old drawing; older icon files are deleted.
- **Uninstall leaves nothing behind, without breaking other setups.** The uninstallers always remove this extension and its files. When the installer was the one that installed Spicetify, it leaves a marker file (`spotify-lyrics-installed-spicetify`), and the uninstaller of the last extension of the family then runs `spicetify restore` and deletes Spicetify too, without asking. It does not do so when the Spicetify config shows a theme, a custom app or another extension, and it deletes nothing if the restore fails, because Spicetify holds the only copy of the original Spotify files. Without the marker, Spicetify was there before, so it is never touched and other themes and extensions stay. With two or more extensions of the family installed there is one more launcher, `spotify-lyrics-uninstall-all`, that runs the same uninstaller with `all`: the ones that are there, enabled or with their file in place. The installer writes it by counting the files, so it also appears when they were installed one at a time, and the uninstaller deletes it when fewer than two are left. Each Windows launcher gives the uninstaller its own file name, because a running `.cmd` must delete itself last while the others can go at once.

## The web player path

No Spicetify here. [Stylus](https://github.com/openstyles/stylus) is a browser extension that injects user stylesheets into pages. The userstyle is the same rule, limited to `open.spotify.com`, with the three colors declared as `@var` entries so Stylus shows color pickers for them. Stylus stores your choices and re-injects the stylesheet on every visit.

## Where things are stored

| What | Where |
|---|---|
| Your colors (desktop) | Spotify's local storage, key `lyrics-color:settings` |
| Your colors (web) | Stylus's own storage in the browser |
| The extension file | Spicetify's `Extensions` folder |
| Which extensions are on | `config-xpui.ini` in the Spicetify config folder |
| Spotify's original interface | Spicetify's `Backup` folder |
| The repair after Spotify updates (Windows) | Task Scheduler, "Spotify lyrics extensions - repair after Spotify update"; `spotify-lyrics-repair.ps1` and `.log` in the Spicetify config folder |

## Repository layout

```
extension/lyricsColor.js        the Spicetify extension: rule, storage, panel
userstyle/lyrics-color.user.css web player version for Stylus
scripts/install.ps1             Windows installer
scripts/install.sh              macOS and Linux installer
scripts/uninstall.ps1, .sh      uninstallers
scripts/repair.ps1              Windows: re-applies Spicetify after a Spotify update (run by a scheduled task)
install-spotify-lyrics-color.cmd, uninstall-spotify-lyrics-color.cmd      double-click wrappers for Windows (install-spotify-lyrics-color.cmd also works alone: it fetches the script)
tests/install-sh.test.sh        simulated install and uninstall cycle
tests/live/                     Windows only, not in CI: live tests in the real Spotify (run-live.ps1) and of the installer, the repair task and the uninstaller (install-repair.ps1)
docs/TESTING.md                 test flows and results
docs/ARCHITECTURE.md            this file
CONTRIBUTING.md                 how to report results and bugs, and how to send changes
CHANGELOG.md                    what changed in each version
tests/extension.test.js         simulated use of the panel
SECURITY.md                     everything the code and installers touch
.github/workflows/ci.yml        runs the syntax checks and the simulated tests
```

## What can break, and why

- **Spotify renames the variables.** The whole project depends on five internal names. If Spotify changes them, the rule stops matching and the album color returns. The fix is to update the names in two files, the extension and the userstyle. Nothing else can break silently in that way.
- **Spotify updates.** They remove the Spicetify modification until apply is run again. This is a property of how Spicetify works, not of this extension. On Windows with the spotify.com version the repair task does it at the next logon; elsewhere, running the installer again does.
- **Spicetify lags behind Spotify.** A new Spotify release can be newer than the latest Spicetify supports. Updating Spicetify, or waiting for its next release, is the fix.
- **Spicetify changes its APIs.** The extension uses four small, long-standing ones (local storage, menu, popup, bottom bar button) to keep this risk low.

## Why not a different design

- **Why not patch Spotify directly?** That would mean redoing what Spicetify already does well, for every platform and every Spotify release.
- **Why not hide the background element?** Some existing snippets do that. It depends on generated class names, and it gives no control over the text colors.
- **Why not a custom lyrics page?** Projects such as Lyrics Plus do that and are much larger. The aim here is to keep Spotify's own lyrics view and change only its colors.
- **Why no build step or framework?** A single readable file is easier to audit, which matters for code that runs inside someone's music app.
