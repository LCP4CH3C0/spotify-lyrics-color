#!/usr/bin/env bash
# Installer for macOS and Linux, shared by the Spotify lyrics extensions:
#   Lyrics Color      https://github.com/LCP4CH3C0/spotify-lyrics-color
#   Lyrics Study      https://github.com/LCP4CH3C0/spotify-lyrics-study
#   Audio Visualizer  https://github.com/LCP4CH3C0/spotify-lyrics-audiovisualizer
#   all three         https://github.com/LCP4CH3C0/spotify-lyrics-suite
# Every repository has the same file; only the "product" block below differs. It says
# which extensions this copy installs by default.
#
# Works in two ways:
#   1. From a clone or ZIP of the repository:   ./scripts/install.sh
#   2. Straight from GitHub:
#        curl -fsSL https://raw.githubusercontent.com/LCP4CH3C0/spotify-lyrics-color/main/scripts/install.sh | bash
#
# To install other extensions than the default, set SPOTIFY_LYRICS_EXTENSIONS, for
# example to "lyricsColor,lyricsStudy".
#
# What it does, in order:
#   - installs Spicetify if it is missing (official installer);
#   - copies each extension into the Spicetify extensions folder and enables it;
#   - leaves a copy of the uninstaller next to the Spicetify config, with a small
#     <name>-uninstall.sh for each extension, so that it can be removed later without
#     this folder;
#   - patches Spotify (spicetify backup apply).
#
# It never uses sudo. Written for bash 3.2, the version macOS ships.

set -eu

# --- product ---
PRODUCT_NAME='Lyrics Color'
PRODUCT_REPO='LCP4CH3C0/spotify-lyrics-color'
PRODUCT_EXTENSIONS='lyricsColor'
# --- end of product ---

BRANCH='main'
# Downloads come from GitHub. The tests point this at a local folder (file:///...).
RAW_BASE="${SPOTIFY_LYRICS_RAW_BASE:-https://raw.githubusercontent.com}"

# Every extension of the family: file, name, file prefix, repository, where to find it.
ext_info() {
  case "$1:$2" in
    lyricsColor:file) echo 'lyricsColor.js' ;;
    lyricsColor:name) echo 'Lyrics Color' ;;
    lyricsColor:slug) echo 'lyrics-color' ;;
    lyricsColor:repo) echo 'LCP4CH3C0/spotify-lyrics-color' ;;
    lyricsColor:hint) echo 'click the droplet button in the bottom bar (or profile menu > "Lyrics Color") to pick your colors.' ;;
    lyricsStudy:file) echo 'lyricsStudy.js' ;;
    lyricsStudy:name) echo 'Lyrics Study' ;;
    lyricsStudy:slug) echo 'lyrics-study' ;;
    lyricsStudy:repo) echo 'LCP4CH3C0/spotify-lyrics-study' ;;
    lyricsStudy:hint) echo 'click the button with two letters in the bottom bar (or profile menu > "Lyrics Study") to pick your language. While the lyrics are open, their lines go to Google Translate.' ;;
    audioVisualizer:file) echo 'audioVisualizer.js' ;;
    audioVisualizer:name) echo 'Audio Visualizer' ;;
    audioVisualizer:slug) echo 'audio-visualizer' ;;
    audioVisualizer:repo) echo 'LCP4CH3C0/spotify-lyrics-audiovisualizer' ;;
    audioVisualizer:hint) echo 'click the button with three bars in the bottom bar to show the visualizer (profile menu > "Audio Visualizer" for its settings).' ;;
    *) return 1 ;;
  esac
}

step() { printf '==> %s\n' "$1"; }
warn() { printf 'warning: %s\n' "$1" >&2; }
fail() { printf 'error: %s\n' "$1" >&2; exit 1; }

CHOSEN="$(printf '%s' "${SPOTIFY_LYRICS_EXTENSIONS:-$PRODUCT_EXTENSIONS}" | tr ',;' '  ')"
NAMES=''
for ID in $CHOSEN; do
  ext_info "$ID" file >/dev/null || fail "Unknown extension '$ID'. Known: lyricsColor, lyricsStudy, audioVisualizer."
  NAMES="${NAMES:+$NAMES, }$(ext_info "$ID" name)"
done
[ -n "$NAMES" ] || fail 'No extension to install.'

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
    warn "Spotify was not found. Install it and open it once before using $NAMES."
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

# Remember that Spicetify came with this installer. The uninstaller of the last
# extension then removes it too; a Spicetify that was here before is never removed.
# Lyrics Color 1.1.0 and older wrote this marker under another name.
if [ "$INSTALLED_SPICETIFY" = "1" ] || [ -f "$CONFIG_DIR/lyrics-color-installed-spicetify" ]; then
  printf 'Spicetify was installed by the installer of the Spotify lyrics extensions.\n' > "$CONFIG_DIR/spotify-lyrics-installed-spicetify"
  rm -f "$CONFIG_DIR/lyrics-color-installed-spicetify"
fi

# Use the file next to this script when it is from the same repository; otherwise
# download it.
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
ROOT=''
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
  ROOT="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)"
fi
get_file() { # repository, path in it, destination
  if [ -n "$ROOT" ] && [ "$1" = "$PRODUCT_REPO" ] && [ -f "$ROOT/$2" ]; then
    cp "$ROOT/$2" "$3"
  else
    step "Downloading $RAW_BASE/$1/$BRANCH/$2"
    curl -fsSL "$RAW_BASE/$1/$BRANCH/$2" -o "$3"
  fi
}

for ID in $CHOSEN; do
  get_file "$(ext_info "$ID" repo)" "extension/$(ext_info "$ID" file)" "$TARGET_DIR/$(ext_info "$ID" file)" \
    || fail "Could not get $(ext_info "$ID" name)."
done
step "$NAMES copied to $TARGET_DIR"

# Keep a copy of the uninstaller in a known place, and for each extension a small
# script that runs it for that one. The "Uninstall" box in the Lyrics Color panel
# names lyrics-color-uninstall.sh, so uninstalling works without this folder.
if get_file "$PRODUCT_REPO" 'scripts/uninstall.sh' "$CONFIG_DIR/spotify-lyrics-uninstall.sh"; then
  for ID in $CHOSEN; do
    {
      printf '#!/usr/bin/env bash\n'
      printf '# Removes %s. Written by the installer of the Spotify lyrics extensions.\n' "$(ext_info "$ID" name)"
      printf 'exec bash "$(dirname "$0")/spotify-lyrics-uninstall.sh" %s "$@"\n' "$ID"
    } > "$CONFIG_DIR/$(ext_info "$ID" slug)-uninstall.sh"
  done
  # With two or more of the family installed, now or before, one more script removes
  # them all. The uninstaller deletes it when fewer than two are left.
  COUNT=0
  for ID in lyricsColor lyricsStudy audioVisualizer; do
    if [ -f "$TARGET_DIR/$(ext_info "$ID" file)" ]; then COUNT=$((COUNT + 1)); fi
  done
  if [ "$COUNT" -ge 2 ]; then
    {
      printf '#!/usr/bin/env bash\n'
      printf '# Removes every Spotify lyrics extension. Written by their installer.\n'
      printf 'exec bash "$(dirname "$0")/spotify-lyrics-uninstall.sh" all "$@"\n'
    } > "$CONFIG_DIR/spotify-lyrics-uninstall-all.sh"
  fi
else
  warn 'Could not save a copy of the uninstaller.'
fi

# "config extensions <name>" appends to the list; skip the ones already enabled.
for ID in $CHOSEN; do
  FILE="$(ext_info "$ID" file)"
  if ! "$SPICETIFY" config extensions 2>/dev/null | grep -q "$FILE"; then
    "$SPICETIFY" config extensions "$FILE" || fail 'Could not update the Spicetify config.'
  fi
done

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

printf '\nDone: %s.\n' "$NAMES"
for ID in $CHOSEN; do
  printf 'In Spotify, %s\n' "$(ext_info "$ID" hint)"
done
printf 'After a Spotify update, run this installer again.\n'
