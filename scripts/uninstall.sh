#!/usr/bin/env bash
# Lyrics Color uninstaller for macOS and Linux.
#
# Disables the extension, re-applies and deletes its files, this uninstaller's
# installed copy included.
#
# Spicetify itself:
#   - if the Lyrics Color installer was the one that installed Spicetify, this removes
#     Spicetify too and puts Spotify back to its original files. It keeps Spicetify if
#     a theme, a custom app or another extension was added to it in the meantime;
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

CONFIG_DIR=''
CONFIG_FILE="$("$SPICETIFY" -c 2>/dev/null | tail -n 1 || true)"
if [ -n "$CONFIG_FILE" ]; then
  CONFIG_DIR="$(dirname "$CONFIG_FILE")"
fi

# Decide first whether Spicetify goes too, because the steps are different.
# It is offered only when the marker says our installer installed it.
MARKER="$CONFIG_DIR/lyrics-color-installed-spicetify"
OWNS_SPICETIFY=0
REMOVE_SPICETIFY=0
OTHER_USE=0
if [ -n "$CONFIG_DIR" ] && [ -f "$MARKER" ]; then
  OWNS_SPICETIFY=1
  REMOVE_SPICETIFY=1
  # No question is asked. Spicetify goes away unless something else was added to it
  # after our install: a theme, a custom app or another extension.
  if [ -f "$CONFIG_FILE" ]; then
    OTHER="$(sed -n -E 's/^[[:space:]]*(current_theme|custom_apps|extensions)[[:space:]]*=[[:space:]]*(.*)$/\2/p' "$CONFIG_FILE" \
      | tr '|' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -v -x -e '' -e "$EXTENSION_FILE" || true)"
    if [ -n "$OTHER" ]; then
      REMOVE_SPICETIFY=0
      OTHER_USE=1
    fi
  fi
  # LYRICS_COLOR_REMOVE_SPICETIFY=no keeps Spicetify in any case.
  case "${LYRICS_COLOR_REMOVE_SPICETIFY:-}" in
    n|N|no|No|NO) REMOVE_SPICETIFY=0 ;;
  esac
fi

# A trailing "-" removes the entry from the extensions list.
if "$SPICETIFY" config extensions 2>/dev/null | grep -q "$EXTENSION_FILE"; then
  "$SPICETIFY" config extensions "$EXTENSION_FILE-"
  # When Spicetify is going away, "restore" below does the job.
  if [ "$REMOVE_SPICETIFY" = "0" ]; then
    "$SPICETIFY" apply || fail 'Apply failed. Try: spicetify restore backup apply'
  fi
fi

if [ -n "$CONFIG_DIR" ]; then
  for TARGET in "$CONFIG_DIR/Extensions/$EXTENSION_FILE" "$CONFIG_DIR/lyrics-color-uninstall.sh"; do
    if [ -f "$TARGET" ]; then
      rm -f "$TARGET"
      printf 'Removed %s\n' "$TARGET"
    fi
  done
fi

printf 'Lyrics Color removed.\n'

if [ "$OWNS_SPICETIFY" = "0" ]; then
  printf 'Spicetify was already on this computer before Lyrics Color, so it was left as it is.\n'
  exit 0
fi
if [ "$REMOVE_SPICETIFY" = "0" ]; then
  if [ "$OTHER_USE" = "1" ]; then
    printf 'Spicetify was kept, because it has a theme, a custom app or another extension that Lyrics Color did not add.\n'
  else
    printf 'Spicetify was kept.\n'
  fi
  printf 'To remove it yourself, run: spicetify restore\n'
  exit 0
fi

# Spicetify holds the only copy of the original files: delete it only after a good restore.
if ! "$SPICETIFY" restore; then
  fail 'Spicetify could not restore the original Spotify files, so Spicetify was NOT removed. Close Spotify and run this uninstaller again.'
fi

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
