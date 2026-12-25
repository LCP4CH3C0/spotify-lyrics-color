#!/usr/bin/env bash
# Uninstaller for macOS and Linux, shared by the Spotify lyrics extensions (Lyrics
# Color, Lyrics Study, Audio Visualizer). Every repository has the same file; only the
# "product" block below differs, and it says which extensions to remove when none is
# named.
#
#   ./scripts/uninstall.sh                the extensions of this repository
#   ./scripts/uninstall.sh lyricsStudy    only that one
#   ./scripts/uninstall.sh all            every one of the family
#
# The installer leaves a copy of this file next to the Spicetify config, with a small
# <name>-uninstall.sh for each extension that runs it for that one, and with two or more
# installed, spotify-lyrics-uninstall-all.sh.
#
# For each extension removed: disables it, re-applies and deletes its files. With the
# last extension of the family it also deletes this uninstaller's copy.
#
# Spicetify itself:
#   - if the installer of these extensions was the one that installed Spicetify, the
#     last uninstall removes Spicetify too and puts Spotify back to its original files.
#     It keeps Spicetify while a theme, a custom app or another extension still uses it;
#   - if you already had Spicetify, it is never touched: your themes and other
#     extensions stay as they are.

set -eu

# --- product ---
PRODUCT_NAME='Lyrics Color'
PRODUCT_REPO='LCP4CH3C0/spotify-lyrics-color'
PRODUCT_EXTENSIONS='lyricsColor'
# --- end of product ---

ext_info() {
  case "$1:$2" in
    lyricsColor:file) echo 'lyricsColor.js' ;;
    lyricsColor:name) echo 'Lyrics Color' ;;
    lyricsColor:slug) echo 'lyrics-color' ;;
    lyricsStudy:file) echo 'lyricsStudy.js' ;;
    lyricsStudy:name) echo 'Lyrics Study' ;;
    lyricsStudy:slug) echo 'lyrics-study' ;;
    audioVisualizer:file) echo 'audioVisualizer.js' ;;
    audioVisualizer:name) echo 'Audio Visualizer' ;;
    audioVisualizer:slug) echo 'audio-visualizer' ;;
    *) return 1 ;;
  esac
}
FAMILY='lyricsColor lyricsStudy audioVisualizer'

fail() { printf 'error: %s\n' "$1" >&2; exit 1; }

CHOSEN="$*"
[ -n "$CHOSEN" ] || CHOSEN="$PRODUCT_EXTENSIONS"
CHOSEN="$(printf '%s' "$CHOSEN" | tr ',;' '  ')"
case " $CHOSEN " in *' all '*) CHOSEN="$FAMILY" ;; esac
NAMES=''
CHOSEN_FILES=''
for ID in $CHOSEN; do
  ext_info "$ID" file >/dev/null || fail "Unknown extension '$ID'. Known: $FAMILY all."
  NAMES="${NAMES:+$NAMES, }$(ext_info "$ID" name)"
  CHOSEN_FILES="$CHOSEN_FILES $(ext_info "$ID" file)"
done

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

is_chosen_file() { case " $CHOSEN_FILES " in *" $1 "*) return 0 ;; esac; return 1; }

# The other extensions of the family that stay enabled.
ENABLED="$("$SPICETIFY" config extensions 2>/dev/null || true)"
REMAINING=''
REMAINING_COUNT=0
for ID in $FAMILY; do
  FILE="$(ext_info "$ID" file)"
  if ! is_chosen_file "$FILE" && printf '%s\n' "$ENABLED" | grep -q "$FILE"; then
    REMAINING="${REMAINING:+$REMAINING, }$(ext_info "$ID" name)"
    REMAINING_COUNT=$((REMAINING_COUNT + 1))
  fi
done

# Decide first whether Spicetify goes too, because the steps are different. Only when
# the marker says our installer installed it (Lyrics Color 1.1.0 and older wrote it
# under another name), and nothing else uses it.
OWNS_SPICETIFY=0
REMOVE_SPICETIFY=0
OTHER_USE=0
if [ -n "$CONFIG_DIR" ] && { [ -f "$CONFIG_DIR/spotify-lyrics-installed-spicetify" ] || [ -f "$CONFIG_DIR/lyrics-color-installed-spicetify" ]; }; then
  OWNS_SPICETIFY=1
  REMOVE_SPICETIFY=1
  [ -z "$REMAINING" ] || OTHER_USE=1
  # Anything else added to Spicetify: a theme, a custom app or another extension.
  if [ -f "$CONFIG_FILE" ]; then
    for VALUE in $(sed -n -E 's/^[[:space:]]*(current_theme|custom_apps|extensions)[[:space:]]*=[[:space:]]*(.*)$/\2/p' "$CONFIG_FILE" | tr '|' '\n'); do
      is_chosen_file "$VALUE" || OTHER_USE=1
    done
  fi
  [ "$OTHER_USE" = "0" ] || REMOVE_SPICETIFY=0
  # SPOTIFY_LYRICS_REMOVE_SPICETIFY=no keeps Spicetify in any case.
  case "${SPOTIFY_LYRICS_REMOVE_SPICETIFY:-${LYRICS_COLOR_REMOVE_SPICETIFY:-}}" in
    n|N|no|No|NO) REMOVE_SPICETIFY=0 ;;
  esac
fi

# A trailing "-" removes the entry from the extensions list.
CHANGED=0
for FILE in $CHOSEN_FILES; do
  if "$SPICETIFY" config extensions 2>/dev/null | grep -q "$FILE"; then
    "$SPICETIFY" config extensions "$FILE-"
    CHANGED=1
  fi
done
# When Spicetify is going away, "restore" below does the job.
if [ "$CHANGED" = "1" ] && [ "$REMOVE_SPICETIFY" = "0" ]; then
  "$SPICETIFY" apply || fail 'Apply failed. Try: spicetify restore backup apply'
fi

remove_file() {
  if [ -f "$1" ]; then
    rm -f "$1"
    printf 'Removed %s\n' "$1"
  fi
}
if [ -n "$CONFIG_DIR" ]; then
  for ID in $CHOSEN; do
    remove_file "$CONFIG_DIR/Extensions/$(ext_info "$ID" file)"
    remove_file "$CONFIG_DIR/$(ext_info "$ID" slug)-uninstall.sh"
  done
  if [ "$REMAINING_COUNT" -lt 2 ]; then
    remove_file "$CONFIG_DIR/spotify-lyrics-uninstall-all.sh"
  fi
  if [ -z "$REMAINING" ]; then
    remove_file "$CONFIG_DIR/spotify-lyrics-uninstall.sh"
  fi
fi

printf '%s removed.\n' "$NAMES"

if [ "$OWNS_SPICETIFY" = "0" ]; then
  printf 'Spicetify was already on this computer before these extensions, so it was left as it is.\n'
  exit 0
fi
if [ "$REMOVE_SPICETIFY" = "0" ]; then
  if [ -n "$REMAINING" ]; then
    printf 'Spicetify was kept, because %s still uses it.\n' "$REMAINING"
    exit 0
  elif [ "$OTHER_USE" = "1" ]; then
    printf 'Spicetify was kept, because it has a theme, a custom app or another extension that was added to it later.\n'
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
