# Contributing

Thanks for wanting to help. This is a small project, and small contributions are welcome.

## The most useful thing right now: test reports

The project is new and most combinations of system and Spotify version are untested. If you install it, please say how it went, whether it worked or not.

1. Follow the flow for your setup in [docs/TESTING.md](docs/TESTING.md).
2. Open an issue using the "Test report" form, or add a line to the results table in that file through a pull request.

Reports from macOS and Linux are the ones most needed.

## Reporting a bug

Open an issue using the "Bug report" form. The versions matter more than anything else, because most problems come from a specific Spotify or Spicetify release:

- your system and its version;
- which Spotify you have (from spotify.com, Microsoft Store, apt, Flatpak) and its version (profile menu > About Spotify);
- your Spicetify version (`spicetify -v`);
- the Lyrics Color version, shown at the bottom of the panel;
- what you did, what you expected and what happened. A screenshot helps.

If the installer failed, paste everything it printed.

For security problems, see [SECURITY.md](SECURITY.md).

## Sending a change

1. Fork the repository and create a branch.
2. Make the change. Keep it small and focused on one thing.
3. Run the tests (below).
4. If the change affects what the user sees or what the installer touches, update the documents that describe it: `README.md`, `SECURITY.md`, `docs/ARCHITECTURE.md`, `docs/TESTING.md`.
5. Add a line under "Unreleased" in `CHANGELOG.md`.
6. Open a pull request and say how you tested it.

### Running the tests

You need Node 22 or newer and bash (Git Bash on Windows works).

```bash
node tests/extension.test.js      # the panel logic
bash tests/install-sh.test.sh     # the macOS and Linux installer, simulated
```

Neither test touches your Spotify. The same tests run on every push, on Linux, macOS and Windows.

To try the extension in your own Spotify, run the installer from your working folder. It uses the local `extension/lyricsColor.js`.

## Ground rules for the code

These keep the project easy to audit, which is the point of it being open:

- **No network requests in the extension.** No analytics, no update checks, no remote fonts or scripts.
- **No build step and no dependencies.** The extension is one plain JavaScript file that can be read top to bottom.
- **The installers never ask for administrator or root rights**, and they only touch what `SECURITY.md` lists. If a change makes the installer touch something new, add it to that list in the same pull request.
- **Validate everything that is loaded from storage or typed by the user** before it reaches CSS or the page.
- **Comments say why**, not what.

## Adding a language

The panel texts are in the `TEXTS` table at the top of `extension/lyricsColor.js`. Copy the `en` block, change the key to the two-letter language code and translate the values. Languages without a block fall back to English.

## If Spotify changes the variable names

This is the most likely way for the project to break. The names are used in two files: `extension/lyricsColor.js` and `userstyle/lyrics-color.user.css`. The README troubleshooting table explains how to find the current names.

## Versions

The project follows [Semantic Versioning](https://semver.org). The version is in three places that must match: the `VERSION` constant in the extension, `@version` in the userstyle, and `CHANGELOG.md`.
