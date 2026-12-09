#!/usr/bin/env bash
# Lyrics Color uninstaller for macOS and Linux.
#
# Disables the extension, re-applies and deletes its files, this uninstaller's
# installed copy included.
#
# Spicetify itself:
#   - if the Lyrics Color installer was the one that installed Spicetify, this asks
#     whether to remove Spicetify too and put Spotify back to its original files;
#   - if you already had Spicetify, it is never touched: your themes and other
#     extensions stay as they are.

set -eu

EXTENSION_FILE='lyricsColor.js'

fail() { printf 'error: %s\n' "$1" >&2; exit 1; }

if [ "$(id -u)" = "0" ]; then
  fail 'Do not run this as root or with sudo. Run it as your normal user.'
fi

if command -v spicetify >/dev/null 2>&1; then
  SPICETIFY="$(command -v spicetify)"
elif [ -x "$HOME/.spicetify/spicetify" ]; then
  SPICETIFY="$HOME/.spicetify/spicetify"
else
  printf 'Spicetify was not found, nothing to remove.\n'
  exit 0
fi

# A trailing "-" removes the entry from the extensions list.
if "$SPICETIFY" config extensions 2>/dev/null | grep -q "$EXTENSION_FILE"; then
  "$SPICETIFY" config extensions "$EXTENSION_FILE-"
  "$SPICETIFY" apply || fail 'Apply failed. Try: spicetify restore backup apply'
fi

CONFIG_DIR=''
CONFIG_FILE="$("$SPICETIFY" -c 2>/dev/null | tail -n 1 || true)"
if [ -n "$CONFIG_FILE" ]; then
  CONFIG_DIR="$(dirname "$CONFIG_FILE")"
  for TARGET in "$CONFIG_DIR/Extensions/$EXTENSION_FILE" "$CONFIG_DIR/lyrics-color-uninstall.sh"; do
    if [ -f "$TARGET" ]; then
      rm -f "$TARGET"
      printf 'Removed %s\n' "$TARGET"
    fi
  done
fi

printf 'Lyrics Color removed.\n'

# Spicetify is removed only when the marker says our installer installed it.
MARKER="$CONFIG_DIR/lyrics-color-installed-spicetify"
if [ -z "$CONFIG_DIR" ] || [ ! -f "$MARKER" ]; then
  printf 'Spicetify was already on this computer before Lyrics Color, so it was left as it is.\n'
  exit 0
fi

printf '\nSpicetify was installed by the Lyrics Color installer.\n'
# LYRICS_COLOR_REMOVE_SPICETIFY=yes or no answers the question in advance.
ANSWER="${LYRICS_COLOR_REMOVE_SPICETIFY:-}"
if [ -z "$ANSWER" ]; then
  if [ -t 0 ]; then
    printf 'Remove Spicetify too and put Spotify back to its original files? [Y/n] '
    read -r ANSWER || ANSWER='n'
  else
    printf 'Not asking, because this is not a terminal. Spicetify was kept.\n'
    exit 0
  fi
fi
case "$ANSWER" in
  n|N|no|No|NO)
    rm -f "$MARKER"
    printf 'Spicetify was kept. To remove it later, run: spicetify restore\n'
    exit 0
    ;;
esac

"$SPICETIFY" restore \
  || printf 'warning: Spicetify could not restore the original Spotify files. They may already be original. If Spotify looks wrong, reinstall it.\n' >&2

if [ "$(basename "$CONFIG_DIR")" = "spicetify" ]; then
  rm -rf "$CONFIG_DIR"
  printf 'Removed %s\n' "$CONFIG_DIR"
fi
if [ -d "$HOME/.spicetify" ]; then
  rm -rf "$HOME/.spicetify"
  printf 'Removed %s\n' "$HOME/.spicetify"
fi
printf 'Spicetify removed. Spotify is back to its original state.\n'
printf 'The Spicetify installer may have added a PATH line for ~/.spicetify to your shell profile. It is harmless and can be deleted.\n'
