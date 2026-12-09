#!/usr/bin/env bash
# Lyrics Color installer for macOS and Linux.
#
# Works in two ways:
#   1. From a clone or ZIP of the repository:   ./scripts/install.sh
#   2. Straight from GitHub:
#        curl -fsSL https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.sh | bash
#
# What it does, in order:
#   - installs Spicetify if it is missing (official installer);
#   - copies the extension into the Spicetify extensions folder and enables it;
#   - leaves a copy of the uninstaller next to the Spicetify config, so that it can be
#     run later without this folder;
#   - patches Spotify (spicetify backup apply).
#
# It never uses sudo. Written for bash 3.2, the version macOS ships.

set -eu

REPO='LCP4CH3C0/spotify-lyrics-color'
BRANCH='main'
EXTENSION_FILE='lyricsColor.js'

step() { printf '==> %s\n' "$1"; }
warn() { printf 'warning: %s\n' "$1" >&2; }
fail() { printf 'error: %s\n' "$1" >&2; exit 1; }

# Spicetify refuses to run as root, and root-owned files break later runs.
if [ "$(id -u)" = "0" ]; then
  fail 'Do not run this as root or with sudo. Run it as your normal user.'
fi

OS="$(uname -s)"
case "$OS" in
  Darwin|Linux) ;;
  *) fail "Unsupported system: $OS. On Windows use scripts/install.ps1." ;;
esac

# Spotify must be installed and opened once, otherwise Spicetify has nothing to patch.
if [ "$OS" = "Darwin" ]; then
  if [ ! -d "/Applications/Spotify.app" ] && [ ! -d "$HOME/Applications/Spotify.app" ]; then
    warn 'Spotify.app was not found in Applications. Install it from https://www.spotify.com/download and open it once.'
  fi
else
  if command -v snap >/dev/null 2>&1 && snap list spotify >/dev/null 2>&1; then
    fail 'Spotify is installed as a Snap. Spicetify cannot modify Snap packages. Install Spotify from the official apt repository, Flatpak or your distribution package instead.'
  fi
  if ! command -v spotify >/dev/null 2>&1 \
     && ! (command -v flatpak >/dev/null 2>&1 && flatpak info com.spotify.Client >/dev/null 2>&1); then
    warn 'Spotify was not found. Install it and open it once before using Lyrics Color.'
  fi
fi

find_spicetify() {
  if command -v spicetify >/dev/null 2>&1; then
    command -v spicetify
  elif [ -x "$HOME/.spicetify/spicetify" ]; then
    printf '%s\n' "$HOME/.spicetify/spicetify"
  fi
}

INSTALLED_SPICETIFY=0
SPICETIFY="$(find_spicetify)"
if [ -z "$SPICETIFY" ]; then
  INSTALLED_SPICETIFY=1
  step 'Spicetify not found. Running the official Spicetify installer...'
  curl -fsSL https://raw.githubusercontent.com/spicetify/cli/main/install.sh | sh \
    || fail 'Could not install Spicetify. Install it by hand (https://spicetify.app/docs/getting-started) and run this again.'
  SPICETIFY="$(find_spicetify)"
  [ -n "$SPICETIFY" ] || fail 'Spicetify still not found after install. Open a new terminal and run this again.'
fi

# "spicetify -c" prints the config file path; extensions live next to it.
CONFIG_FILE="$("$SPICETIFY" -c 2>/dev/null | tail -n 1 || true)"
if [ -n "$CONFIG_FILE" ] && [ -d "$(dirname "$CONFIG_FILE")" ]; then
  CONFIG_DIR="$(dirname "$CONFIG_FILE")"
else
  CONFIG_DIR="$HOME/.config/spicetify"
fi
TARGET_DIR="$CONFIG_DIR/Extensions"
mkdir -p "$TARGET_DIR"
TARGET="$TARGET_DIR/$EXTENSION_FILE"

# Remember that Spicetify came with this installer. The uninstaller then offers to
# remove it too; a Spicetify that was here before is never removed.
if [ "$INSTALLED_SPICETIFY" = "1" ]; then
  printf 'Spicetify was installed by the Lyrics Color installer.\n' > "$CONFIG_DIR/lyrics-color-installed-spicetify"
fi

# Use the file next to this script when there is one; otherwise download it.
LOCAL=''
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
  LOCAL="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)/extension/$EXTENSION_FILE"
fi
if [ -n "$LOCAL" ] && [ -f "$LOCAL" ]; then
  cp "$LOCAL" "$TARGET"
else
  URL="https://raw.githubusercontent.com/$REPO/$BRANCH/extension/$EXTENSION_FILE"
  step "Downloading $URL"
  curl -fsSL "$URL" -o "$TARGET" || fail 'Download failed.'
fi
step "Extension copied to $TARGET_DIR"

# Keep a copy of the uninstaller in a known place. The "Uninstall" box in the panel
# gives a command that runs this copy, so uninstalling works without this folder.
UNINSTALL_TARGET="$CONFIG_DIR/lyrics-color-uninstall.sh"
LOCAL_UNINSTALL=''
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
  LOCAL_UNINSTALL="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)/uninstall.sh"
fi
if [ -n "$LOCAL_UNINSTALL" ] && [ -f "$LOCAL_UNINSTALL" ]; then
  cp "$LOCAL_UNINSTALL" "$UNINSTALL_TARGET" || warn 'Could not save a copy of the uninstaller.'
else
  curl -fsSL "https://raw.githubusercontent.com/$REPO/$BRANCH/scripts/uninstall.sh" -o "$UNINSTALL_TARGET" \
    || warn 'Could not save a copy of the uninstaller.'
fi

# "config extensions <name>" appends to the list; skip it when already enabled.
if ! "$SPICETIFY" config extensions 2>/dev/null | grep -q "$EXTENSION_FILE"; then
  "$SPICETIFY" config extensions "$EXTENSION_FILE" || fail 'Could not update the Spicetify config.'
fi

if pgrep -x -i spotify >/dev/null 2>&1; then
  warn 'Spotify is open. It will be closed and reopened to apply the changes; the music stops for a few seconds.'
fi
step 'Patching Spotify...'
# First run needs a backup; later runs already have one and only need apply.
if ! "$SPICETIFY" backup apply; then
  if ! "$SPICETIFY" apply; then
    if [ "$OS" = "Linux" ]; then
      warn 'On Linux, Spicetify needs write access to the Spotify folder. See https://spicetify.app/docs/advanced-usage/installation#spotify-installed-from-aur'
    fi
    fail 'Apply failed. Try: spicetify restore backup apply'
  fi
fi

printf '\nDone. In Spotify, click the droplet button in the bottom bar (or profile menu > "Lyrics Color") to pick your colors.\n'
printf 'After a Spotify update, run this installer again.\n'
