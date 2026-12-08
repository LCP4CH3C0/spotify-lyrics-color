#!/usr/bin/env bash
# Lyrics Color uninstaller for macOS and Linux.
#
# Disables the extension, re-applies and deletes its files, this uninstaller's
# installed copy included. The rest of your Spicetify
# setup (themes, other extensions) stays as it is.
# To undo Spicetify completely, run "spicetify restore" instead.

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
