# Spotify Lyrics Color

Choose the colors of the Spotify lyrics view, instead of the color Spotify takes from the album cover.

A small open-source extension for the Spotify desktop app on Windows. It adds a panel inside Spotify where you pick the background and text colors of the lyrics. Changes apply instantly, with no restart and no file to edit.

[Leia em português](#em-português)

![The Lyrics Color panel over the lyrics, with a custom preset applied](docs/images/custom-colors.png)

## The problem

Spotify paints the lyrics page with the dominant color of the album cover. With some songs that means a very bright background, such as neon red or hot pink, behind white text, which is tiring to read for more than a few lines.

There is no setting to change it. Users have asked for one in the Spotify Community since 2020, including as an accessibility request, and it has not been delivered ([details](#why-there-is-no-official-option)).

I started using Spotify to study English by reading lyrics along with the songs, so this affected me daily. The Spotify desktop app is built on Chromium, which means its interface is HTML and CSS, and I took advantage of that to build this extension. This project is the result: a fix for a long-standing problem, and a documented case study of how the lyrics view is built.

## Install on Windows

1. Install Spotify from [spotify.com/download](https://www.spotify.com/download) (recommended) or from the [Microsoft Store](https://apps.microsoft.com/detail/9ncbcszsjrsb). Open it and log in at least once.
2. [Download `install-spotify-lyrics-color.cmd`](https://github.com/LCP4CH3C0/spotify-lyrics-color/releases/latest/download/install-spotify-lyrics-color.cmd). If the browser asks, choose to keep the file.
3. Unblock it: right-click the file > **Properties** > tick **Unblock** at the bottom of the General tab > **OK**.
4. Double-click `install-spotify-lyrics-color.cmd`.

Spotify restarts with a droplet button in the bottom bar. That is all.

**Why step 3?** Windows marks every file downloaded from the internet, and it does not run a marked script. On Windows 11 with Smart App Control turned on, a double-click only shows "Smart App Control blocked a file that may be unsafe", with no option to continue. Ticking "Unblock" removes the mark from this one file and changes nothing else in Windows. The file is about ten lines long, so you can open it in Notepad first and read what it does: it fetches the rest of the installer from this repository.

![The bottom of the Properties window, with an arrow pointing at the Unblock box](docs/images/unblock.png)

Prefer not to unblock a file? Use the one-command install under "Other ways to install" below: it saves no script to disk, so there is nothing for Windows to block.

You do not need to know which Windows version of Spotify you have (spotify.com or Microsoft Store): the installer detects it. **After a Spotify update**, the droplet button disappears, because the update replaces the patched files. Run the installer again; your colors are kept.

<details>
<summary>What the installer does</summary>

1. installs [Spicetify](https://spicetify.app), the open-source tool that loads extensions into Spotify, if you do not have it, without the optional Spicetify Marketplace;
2. copies the extension and enables it;
3. patches Spotify, which restarts once;
4. on the spotify.com version, registers a scheduled task that puts the extension back after a Spotify update (see [After a Spotify update](#after-a-spotify-update));
5. on the Microsoft Store version, creates the "Spotify (Spicetify)" shortcut on the desktop and in the Start menu.

Your current Spicetify theme and other extensions are not changed. To read a script before running it, see [SECURITY.md](SECURITY.md), which also lists every file and setting the installer changes.

</details>

<details>
<summary>Other ways to install: one command, the whole project, or by hand</summary>

**The whole project.** [Download the ZIP](https://github.com/LCP4CH3C0/spotify-lyrics-color/archive/refs/heads/main.zip), unblock the ZIP **before** unzipping it (Properties > Unblock, as in step 3), unzip it and double-click `install-spotify-lyrics-color.cmd`. In this mode the installer uses the files in the folder and downloads nothing from this repository. If you unzip first, every file inside carries the mark and Windows blocks `install-spotify-lyrics-color.cmd`.

**One command.** The same installer without downloading the project. In a **normal** PowerShell window (not "Run as administrator"):

```powershell
iwr -useb https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.ps1 | iex
```

**By hand.** If you already use Spicetify:

```powershell
Copy-Item .\extension\lyricsColor.js "$env:APPDATA\spicetify\Extensions\"
spicetify config extensions lyricsColor.js
spicetify backup apply
```

</details>

## Using the panel

Click the droplet button in the bottom bar, to the left of the lyrics button. If the lyrics are not open, it opens them first and then shows the panel, so you see each change as you make it. The same panel is in the profile menu (top right) under **Lyrics Color**.

![The droplet button in the bottom bar, next to the lyrics button](docs/images/droplet-button.png)

![The panel with the default colors](docs/images/panel.png)

| Part of the panel | What it does |
|---|---|
| "Custom colors" switch | On by default. Off gives the lyrics back to Spotify, which colors them from the album cover again. While it is off, the rest of the panel is locked. |
| "Save the album colors as a preset" | Saves the colors Spotify took from the cover of the song that is playing, as a preset named after the album. |
| Preview | Shows the three colors together. |
| Background, current line, other lines | A color picker and a hex field for each. |
| Presets | Up to five. One is always selected. The form below the list renames it, saves the colors now in the panel into it, or deletes it. A preset cannot reuse the name or the exact colors of another. |
| "+ New" | Saves the colors now in the panel as a new preset, with a name of up to 50 characters. |
| "Restore defaults" | Back to the first-install state. Asks for a second click. |
| "Uninstall" | Erases your saved colors and tells you how to finish. |

## Features

- **Three colors:** background, current line and other lines, each with a color picker and a hex field.
- **Presets:** up to five, starting with Gray (the default), Black and White. Rename, recolor or delete any of them.
- **Album colors as a preset:** save the colors Spotify took from the current cover, named after the album.
- **On/off switch:** go back to Spotify's album colors at any time; your colors are kept.
- **Instant:** every change shows on the lyrics as you make it and is saved on that device.
- **Four languages:** English, Portuguese, Spanish and Chinese (Simplified), following the language Spotify is set to. After changing the language in Spotify's settings, restart Spotify: like the rest of the app, the panel only changes then.
- **No network requests, no data collected.** Everything it does is documented: [architecture](docs/ARCHITECTURE.md), [what the code and the installer touch](SECURITY.md) and [how it is tested](docs/TESTING.md).

The default is a dark grey background (`#1e1e1e`) with white text, the same colors as the VS Code editor I use for programming every day, chosen for long reading. Everything can be customized.

## Built on Spicetify

[Spicetify](https://spicetify.app) is an open-source tool for customizing the Spotify desktop app in general: themes, extensions, whole new pages. It can do far more than this project does, and it is worth a look if you like to tinker.

My problem was narrower: only the lyrics, and only so I could study. So this project uses Spicetify for one thing and automates the rest. The installer downloads Spicetify, sets up what is needed and adds the extension, so you do not have to learn the tool to get readable lyrics.

## Supported platforms

This project was built for **Windows, with the Spotify app installed from spotify.com**. That is the recommended setup: you install once and use Spotify the normal way.

The three ways of using it on Windows have been tested: the app from spotify.com, the app from the Microsoft Store, and the web player. For macOS and Linux I built a version together with Claude, Anthropic's AI assistant, but I have not validated it yet: I have little experience with those systems, I do not own a Mac, and I have not set up a Linux machine for it.

| Platform | Support | What to know |
|---|---|---|
| Windows, Spotify from [spotify.com](https://www.spotify.com/download) | **Recommended.** Tested. | Install and use Spotify as usual. |
| Windows, Spotify from the Microsoft Store | Works well. Tested. | Spotify must be opened through the "Spotify (Spicetify)" shortcut the installer creates. [Details](#microsoft-store-version). |
| Web player (`open.spotify.com`) | Works with a third-party browser extension. Tested in Chrome. | Colors only: no panel and no presets. [Details](#web-player). |
| macOS and Linux | Version built with Claude, **not validated yet**. | [Details](#macos-and-linux). |
| Phones and tablets | Not supported. | The mobile apps have no extension mechanism. Changing colors there would mean distributing a modified copy of the Spotify app, which this project will not do. |

## Microsoft Store version

It works well, with one thing to remember: open Spotify through the **"Spotify (Spicetify)"** shortcut (desktop and Start menu; you can pin it to the taskbar). The normal Spotify icon opens it without the colors.

This comes from Spicetify, which supports the Store version only partly. For the same reason you may have to run the installer again if the colors are gone after closing Spotify.

To avoid this, switch to the version from spotify.com: uninstall the Store app (Windows Settings > Apps), install Spotify from [spotify.com/download](https://www.spotify.com/download), log in, and run the installer again. It removes the shortcut, which is no longer needed.

## Web player

The web player needs a browser extension, because a browser cannot apply a permanent style to a site by itself. Today this project uses [Stylus](https://github.com/openstyles/stylus), an open-source extension made by other people.

1. Install Stylus: [Chrome, Edge, Brave](https://chromewebstore.google.com/detail/stylus/clngdbkpkpeebahjckkjfobafhncgmne) or [Firefox](https://addons.mozilla.org/firefox/addon/styl-us/).
2. Open [this link](https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/userstyle/lyrics-color.user.css). Stylus shows the style and an "Install style" button; click it.
3. Open `https://open.spotify.com`, play a song and open the lyrics.

To change the colors, click the Stylus icon and then the gear next to "Spotify Lyrics Color". The page updates as you pick. To remove it, disable or delete the style in Stylus.

What is different from the desktop app: the colors are chosen in the Stylus menu, not on the Spotify page. There is no droplet button, no panel and no presets, because a style can change colors but cannot add a button. A dedicated browser extension with the same panel is on the [roadmap](#roadmap).

## macOS and Linux

I built the macOS and Linux version together with Claude, Anthropic's AI assistant, but I have not validated it yet: I do not own a Mac and have not set up a Linux machine for it. The installer and uninstaller pass simulated tests; they have not run on a real Mac or Linux machine. If there is demand, I will validate them.

To try them, download the project and run in its folder (no `sudo`):

```bash
bash scripts/install.sh
```

On Linux, Spotify installed as a Snap cannot be modified by Spicetify. Use the apt repository, Flatpak or your distribution package. If you test either system, please [report the result](docs/TESTING.md).

## Uninstall

On Windows: in the panel click "Uninstall" and confirm, close Spotify, then open the Start menu and choose **"Uninstall Lyrics Color"**. This works even if you deleted the project folder. If you have [other extensions of the family](#other-extensions-of-the-family) too, **"Uninstall all Spotify lyrics extensions"** removes them all at once.

From the project folder: double-click `uninstall-spotify-lyrics-color.cmd` on Windows, or run `bash scripts/uninstall.sh` on macOS and Linux.

The uninstaller disables the extension and deletes its files, its shortcuts and the scheduled task that repairs it after Spotify updates. What happens to Spicetify depends on who installed it:

- **The Lyrics Color installer installed Spicetify:** the uninstaller removes Spicetify too, once no other extension of the family is left. Spotify is closed, goes back to its original files, and the Spicetify folders are deleted, so nothing is left on the computer. The exception: if you added a theme, a custom app or another extension to Spicetify in the meantime, Spicetify is kept.
- **You already had Spicetify:** it is never touched. Your themes and other extensions stay. To undo Spicetify yourself, run `spicetify restore`.

Your colors and presets are saved inside Spotify, where the uninstaller cannot reach. The "Uninstall" button in the panel erases them first; without it they come back if you install again.

The panel never copies a command to your clipboard and never asks you to paste anything into a terminal. That is how a common kind of malware works, and antivirus programs flag it.

## Updating

Run the installer again, after downloading the project again if you use the downloaded folder. Your colors and presets are kept, and nothing is left behind: the installer overwrites the same few files every time.

The extension never checks for updates by itself, because it makes no network requests. The version you have is shown at the bottom of the panel, and [CHANGELOG.md](CHANGELOG.md) lists what changed in each one.

### After a Spotify update

Every Spotify update replaces the files Spicetify changed, so the droplet button and your colors disappear until Spicetify applies again. This is how Spicetify works, for every extension and theme.

On Windows, with Spotify from spotify.com, the installer takes care of it. It creates a scheduled task named **"Spotify lyrics extensions - repair after Spotify update"**, shared with the [other extensions of the family](#other-extensions-of-the-family) when you have them. The task runs about 30 seconds after you log in to Windows and compares the version of Spotify with the version Spicetify last patched:

- **Same version, still patched:** it does nothing and exits.
- **Same version, but Spotify was reinstalled or repaired** with its own installer, which puts Spotify's original files back: it runs `spicetify apply`, the same way as below.
- **Spotify was updated:** it runs `spicetify backup apply` in the background. If Spotify is open, it **closes and reopens by itself**, with the extension back; the music stops for a few seconds. If Spotify is closed, it stays closed.

Each repair adds one line to `spotify-lyrics-repair.log` in the Spicetify config folder (`%APPDATA%\spicetify`), saying whether the extensions really are back. A check with nothing to do adds a line only when it finds something new.

Good to know:

- A PowerShell window may flash for a moment at logon. That is the task.
- The task runs as you, without administrator rights, and does nothing else. You can see it, run it or disable it in Task Scheduler (Start menu > "Task Scheduler" > Task Scheduler Library).
- Spotify usually updates while it is open, so the extension comes back at the **next** logon, not at once. To have it back right away, run the installer again.
- "Uninstall Lyrics Color" removes the task, its script and its log, unless another extension of the family still uses them.
- The Microsoft Store version gets no task: its "Spotify (Spicetify)" shortcut already repairs on every start. macOS and Linux get no task either: run the installer again after an update.

What the task cannot fix: Spotify sometimes changes its interface in an update, and then the extension itself has to be changed. See [Tested with](#tested-with) for the Spotify versions that were checked.

## How it works

The Spotify client computes a palette from the album cover and writes it as CSS custom properties in an inline `style` attribute on the lyrics container. The stylesheet then paints the page with `background-color: var(--lyrics-color-background)`.

A stylesheet declaration marked `!important` beats a normal inline declaration. So setting the same properties with `!important` replaces the album palette everywhere the lyrics view reads it, and nothing outside the lyrics view changes.

The extension adds one `<style>` element with that rule and rewrites it when you change a color, which is why no restart is needed. Your choices are stored in Spotify's local storage.

| Variable | Controls | Default |
|---|---|---|
| `--lyrics-color-background` | page background | `#1e1e1e` |
| `--lyrics-color-active` | line being sung | `#ffffff` |
| `--lyrics-color-inactive` | every other line, sung or upcoming | `#858585` |
| `--lyrics-color-passed`, `--lyrics-color-messaging` | nothing in current Spotify versions | same as inactive |

Spotify still defines a separate color for lines already sung, but current versions do not use it: sung lines are drawn with the "other lines" color, dimmed. That is why the panel has three colors and not four.

These variable names are internal to Spotify. They have been stable for a long time, but Spotify can rename them in any release. The full explanation is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Tested with

The three Windows setups have been tested, on one Windows 11 machine (25H2, build 26200) with Spotify 1.3.12 and Spicetify 2.46.7. The spotify.com version was tested again with Spotify 1.3.14 and Spicetify 2.46.7, including the repair after an update. macOS and Linux have not.

What decides whether it works is mostly the **Spotify version**, because Spotify can rename the internal names the extension relies on in any release, and the Spicetify version, which must support that Spotify. The Windows version matters little: Spicetify runs on Windows 10 and 11, and nothing in the extension depends on the Windows build. A Spotify newer than the one listed here will most likely work; if it does not, please [open an issue](CONTRIBUTING.md) with your Spotify version.

| Setup | Status |
|---|---|
| Windows, Spotify from spotify.com | Works: installer, normal Spotify icon, bottom bar button, panel, colors, uninstaller, full removal of Spicetify, and a new install that downloads Spicetify from scratch. |
| Windows, Spotify from the Microsoft Store | Works: installer, shortcut, bottom bar button, panel, color changes, presets, the on/off switch, uninstaller. |
| Web player with Stylus | Works in Chrome: installing the style from a link, the colors on the lyrics, changing them in Stylus, disabling the style, reloading the page. Other browsers not tested. |
| macOS and Linux | Not run on a real machine. The installer passes the simulated tests. |

The panel logic and the macOS/Linux installer also have automated simulated tests. The test flows and the table of results are in [docs/TESTING.md](docs/TESTING.md). If you run them, please add your result.

## Troubleshooting

| Problem | Fix |
|---|---|
| "Smart App Control blocked a file that may be unsafe", or "Windows protected your PC" | The file still has the mark of a download. Right-click it > Properties > tick "Unblock" > OK, then run it again. For a ZIP, unblock the ZIP before unzipping. Or use the one-command install. |
| `spicetify` is not recognized | Make sure the window is **not** elevated, then close and reopen PowerShell. Otherwise call `& "$env:LOCALAPPDATA\spicetify\spicetify.exe"` directly. |
| `... is not a valid path` | Spicetify points at an old Spotify install. Run `spicetify config spotify_path "$env:APPDATA\Spotify" prefs_path "$env:APPDATA\Spotify\prefs"`. |
| Store version opens without the extension | Open it through the "Spotify (Spicetify)" shortcut, or run `spicetify auto`. |
| "Lyrics Color" is missing from the profile menu | Run `spicetify config extensions` and check that `lyricsColor.js` is listed, then `spicetify apply`. |
| Background still follows the cover | Spotify may have renamed the variables. Run `spicetify enable-devtools`, press `Ctrl+Shift+I` in Spotify, inspect the lyrics container and look for the current `--lyrics-*` names. In the browser, use `F12`. Please open an issue with what you find. |
| Colors gone after a Spotify update | On Windows with Spotify from spotify.com they come back at the next logon (see [After a Spotify update](#after-a-spotify-update)). To have them back at once, or on other setups, run the installer again. If that fails: `spicetify restore backup apply`. |
| Spotify closed and reopened by itself shortly after logging in to Windows | Spotify had been updated and the repair task put the extension back. See [After a Spotify update](#after-a-spotify-update). |
| The panel is still in the old language after changing Spotify's language | Restart Spotify. Spotify itself only applies a new language after a restart, and the panel follows it. |
| Spotify shows a blank window after apply | `spicetify restore`, then `spicetify update` and try again. Your Spotify version may be newer than Spicetify supports. |

## Roadmap

Planned or under consideration, with no dates promised:

- **A dedicated browser extension for the web player**, with the same droplet button and panel as the desktop app, replacing the need for Stylus. Publishing to the Chrome Web Store has a fee and a review process, so this will be evaluated first.
- **Validation on macOS and Linux** on real machines.
- **Review of the Spanish and Chinese texts** by native speakers.
- **More browsers** tested for the web player.

## Why there is no official option

As of December 2026, Spotify has no setting for the lyrics background on any platform. The color comes from the album cover by design. Users have asked for a toggle or a fixed color in the Spotify Community since 2020, and the answer from Spotify has been that no such option exists:

- [Toggle on/off the dynamic background color of the lyrics](https://community.spotify.com/t5/Live-Ideas/Other-Toggle-on-off-the-dynamic-background-color-of-the-lyrics/idi-p/5256331)
- [Lyric Font and Background Color Accessibility Settings](https://community.spotify.com/t5/Live-Ideas/Lyric-Font-and-Background-Color-Accessibility-Settings/idi-p/6583224)
- [Can I change the background color on Lyrics viewer on PC app](https://community.spotify.com/t5/App-Features/Can-I-change-the-background-color-on-Lyrics-viewer-on-PC-app/td-p/5571719)

If you want this built in, vote on those ideas.

## Other extensions of the family

Lyrics Color is one of three Spicetify extensions for the lyrics screen. Each has its own repository, and they share one installer, so they can be installed together and live side by side:

| Extension | What it does |
|---|---|
| **Lyrics Color** (this one) | Your own colors for the lyrics screen |
| [Lyrics Study](https://github.com/LCP4CH3C0/spotify-lyrics-study) | A translation under each lyrics line and the translation of a word on hover, for learning a language with music |
| [Audio Visualizer](https://github.com/LCP4CH3C0/spotify-lyrics-audiovisualizer) | Bars that move with the song, behind the lyrics |

[spotify-lyrics-suite](https://github.com/LCP4CH3C0/spotify-lyrics-suite) installs the three at once. To add one of them with this installer, set `SPOTIFY_LYRICS_EXTENSIONS` first, for example in PowerShell:

```powershell
$env:SPOTIFY_LYRICS_EXTENSIONS = 'lyricsColor,lyricsStudy'
iwr -useb https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.ps1 | iex
```

Each extension gets its own "Uninstall <name>" entry in the Start menu, and with two or more installed there is also "Uninstall all Spotify lyrics extensions". Removing one leaves the others working; the repair task and, if the installer brought it, Spicetify itself go with the last one.

## Related projects

Other tools touch the same area and may suit you better:

- [Lyrics Plus](https://github.com/spicetify/cli/tree/main/CustomApps/lyrics-plus), a Spicetify custom app with its own lyrics page, lyrics providers and color fields. It is a separate lyrics view, not a restyle of the built-in one.
- [Moegi](https://github.com/sglkc/moegi), a Chromium extension for the web player with lyric colors, translation and romanization.
- "Pretty Lyrics" and "Dark Lyrics" in the [Spicetify Marketplace](https://github.com/spicetify/marketplace) snippets. Fixed CSS: the first hides the colored background, the second turns it into a dark gradient. No color choice.
- [Black&White Lyrics](https://userstyles.world/style/16551), a userstyle for the web player with fixed colors.

What this project adds: the built-in lyrics view of the desktop app, colors you choose in a panel with instant effect, and an installer that sets everything up.

## Contributing

Test reports are the most useful contribution right now, especially on macOS and Linux. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to report a result, a bug or a change, and how to run the tests.

## Disclaimer

This project is not affiliated with or endorsed by Spotify. The desktop method relies on [Spicetify](https://github.com/spicetify/cli), which modifies the local Spotify client files. Use it at your own risk. `spicetify restore` or reinstalling Spotify brings back the original files.

## License

[MIT](LICENSE)

## Em português

**Spotify Lyrics Color** deixa você escolher as cores da tela de letras do Spotify, em vez da cor que o Spotify tira da capa do álbum.

**O problema**

O Spotify pinta a tela da letra com a cor predominante da capa. Em algumas músicas isso vira um fundo muito brilhante, como vermelho neon ou rosa choque, com texto branco por cima, o que cansa a vista em poucas linhas. Não existe configuração para mudar isso, e os usuários pedem essa opção no fórum do Spotify desde 2020.

Eu comecei a usar o Spotify para estudar inglês lendo as letras junto com as músicas, então esse problema me atrapalhava todo dia. O aplicativo do Spotify é construído sobre o Chromium, ou seja, a interface dele é HTML e CSS, e aproveitei isso para criar esta extensão de código aberto.

**Como instalar no Windows**

1. Instale o Spotify por [spotify.com/download](https://www.spotify.com/download) (recomendado) ou pela [Microsoft Store](https://apps.microsoft.com/detail/9ncbcszsjrsb). Abra e faça login pelo menos uma vez.
2. [Baixe o `install-spotify-lyrics-color.cmd`](https://github.com/LCP4CH3C0/spotify-lyrics-color/releases/latest/download/install-spotify-lyrics-color.cmd). Se o navegador perguntar, escolha manter o arquivo.
3. Desbloqueie o arquivo: botão direito > **Propriedades** > marque **Desbloquear** no fim da aba Geral > **OK**.
4. Dê dois cliques em `install-spotify-lyrics-color.cmd`.

O passo 3 é necessário porque o Windows marca todo arquivo baixado da internet e não executa um script marcado. No Windows 11 com o Controle de Aplicativo Inteligente ligado, aparece "O Controle de Aplicativo Inteligente bloqueou um arquivo que pode não ser seguro", sem opção de continuar. Marcar "Desbloquear" tira a marca só desse arquivo. Ele tem cerca de dez linhas, e você pode abri-lo no Bloco de Notas antes para ler o que faz.

O Spotify reinicia com um botão de gota na barra de baixo.

**Como usar**

Clique no botão de gota para escolher o fundo, a linha atual e as outras linhas, salvar até cinco predefinições ou voltar para as cores do álbum. O painel aparece em português quando o Spotify está em português.

O padrão é fundo cinza escuro com texto branco, as mesmas cores do editor do VS Code que uso para programar no dia a dia, mas tudo pode ser personalizado.

**Sobre o Spicetify**

O [Spicetify](https://spicetify.app) é uma ferramenta de código aberto para personalizar o aplicativo do Spotify de forma geral: temas, extensões e até páginas novas. Ele faz muito mais do que este projeto, e vale conhecer.

O meu problema era mais específico: só a tela de letras, para conseguir estudar. Então este projeto usa o Spicetify para uma coisa só e automatiza o resto: o instalador baixa o Spicetify, ajusta o que precisa e adiciona a extensão, sem você precisar aprender a ferramenta.

**Onde funciona**

Os três cenários do Windows foram testados: Spotify de spotify.com, Spotify da Microsoft Store e web player, no Windows 11 (25H2), com o Spotify 1.3.12 e o Spicetify 2.46.7. A versão de spotify.com foi testada de novo com o Spotify 1.3.14, incluindo o reparo depois de uma atualização. O que mais pesa é a versão do Spotify, porque ela pode mudar os nomes internos que a extensão usa. A versão do Windows quase não influencia.

- **Windows, com o Spotify baixado de spotify.com:** é o ambiente para o qual o projeto foi feito, e o recomendado. Instala uma vez e usa o Spotify normalmente.
- **Windows, com o Spotify da Microsoft Store:** funciona bem, com um detalhe: o Spotify precisa ser aberto pelo atalho "Spotify (Spicetify)" que o instalador cria.
- **Web player (`open.spotify.com`):** funciona com o Stylus, uma extensão de navegador feita por terceiros. Nesse caso só as cores mudam, sem o painel e sem predefinições. Uma extensão própria está nos planos.
- **macOS e Linux:** criei uma versão junto com o Claude, mas ainda não validei: tenho pouca experiência com esses sistemas, não tenho Mac e não montei uma máquina Linux para isso. Se houver procura, eu valido.
- **Celular e tablet:** não funciona.

**Depois de uma atualização do Spotify**

Toda atualização do Spotify desfaz o que o Spicetify mudou, e o botão de gota some até o Spicetify aplicar de novo. No Windows, com o Spotify de spotify.com, o instalador cria uma tarefa agendada chamada **"Spotify lyrics extensions - repair after Spotify update"**, que cuida disso sozinha (a mesma tarefa serve para as outras extensões da família, se você tiver):

- Ela roda uns 30 segundos depois que você entra no Windows. Se o Spotify não mudou de versão e continua com o Spicetify aplicado, não faz nada. Se ele foi reinstalado na mesma versão, ela também aplica o Spicetify de novo.
- Se o Spotify foi atualizado, ela aplica o Spicetify de novo em segundo plano. Se o Spotify estiver aberto, ele **fecha e abre sozinho**, já com a extensão, e a música para por alguns segundos. Uma janela do PowerShell pode piscar por um instante.
- Como o Spotify costuma se atualizar enquanto está aberto, a extensão volta no **próximo** login. Para ter na hora, rode o instalador de novo.
- A tarefa roda com o seu usuário, sem permissão de administrador, e aparece no Agendador de Tarefas, onde dá para desativá-la. O desinstalador a remove.
- Cada reparo fica registrado em `%APPDATA%\spicetify\spotify-lyrics-repair.log`, com as versões do Spotify e se as extensões voltaram mesmo.
- Na versão da Microsoft Store não há tarefa: o atalho "Spotify (Spicetify)" já faz isso a cada abertura.

**Desinstalar**

Menu Iniciar > **"Uninstall Lyrics Color"**. Se você tiver mais de uma extensão da família, **"Uninstall all Spotify lyrics extensions"** tira todas de uma vez. Se foi este instalador que trouxe o Spicetify, ele sai junto com a última, e o Spotify volta ao original.

O restante deste README está em inglês.
