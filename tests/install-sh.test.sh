#!/usr/bin/env bash
# Simulated install/uninstall cycle for scripts/install.sh and scripts/uninstall.sh.
#
# It does NOT touch your Spotify or your real Spicetify. It creates a temporary HOME
# and puts two fakes first on PATH:
#   - "spicetify", which only records the commands it gets;
#   - "uname", which reports the system being simulated (Linux, then macOS).
# That lets the installer logic be checked on any machine and in CI.
#
# This proves the installer does the right steps. It does not prove that Spotify shows
# the panel; that part is the manual checklist in docs/TESTING.md.
#
# Usage: bash tests/install-sh.test.sh

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# A fake GitHub for the extensions of the other repositories (file:// URLs).
RAW="$TMP/raw"
mkdir -p "$RAW/LCP4CH3C0/spotify-lyrics-study/main/extension"
printf '// fake Lyrics Study\n' > "$RAW/LCP4CH3C0/spotify-lyrics-study/main/extension/lyricsStudy.js"
# Git Bash: curl wants file:///C:/..., not the /tmp path of the shell.
RAW_URL="file://$RAW"
if W="$(cd "$RAW" && pwd -W 2>/dev/null)"; then RAW_URL="file:///$W"; fi

REAL_UNAME="$(command -v uname)"
export REAL_UNAME
STUB_DIR="$TMP/bin"
mkdir -p "$STUB_DIR"

# Fake spicetify: logs every call and keeps a tiny "extensions" list.
cat > "$STUB_DIR/spicetify" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_LOG"
if [ "${1:-}" = "-c" ]; then
  echo "$HOME/.config/spicetify/config-xpui.ini"
elif [ "${1:-}" = "config" ] && [ "${2:-}" = "extensions" ]; then
  if [ -z "${3:-}" ]; then
    cat "$STUB_STATE"
  elif [ "${3%-}" != "$3" ]; then
    grep -v -x "${3%-}" "$STUB_STATE" > "$STUB_STATE.tmp" || true
    mv "$STUB_STATE.tmp" "$STUB_STATE"
  else
    echo "$3" >> "$STUB_STATE"
  fi
fi
exit 0
STUB

# Fake uname: only "-s" is faked, everything else goes to the real one.
cat > "$STUB_DIR/uname" <<'STUB'
#!/usr/bin/env bash
if [ "${1:-}" = "-s" ]; then echo "$TEST_OS"; else exec "$REAL_UNAME" "$@"; fi
STUB

chmod +x "$STUB_DIR/spicetify" "$STUB_DIR/uname"
export PATH="$STUB_DIR:$PATH"

FAILED=0
check() {
  if eval "$2"; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %s\n' "$1"
    FAILED=1
  fi
}

run_cycle() {
  export TEST_OS="$1"
  local label="$2"
  local work="$TMP/$TEST_OS"
  export HOME="$work/home"
  export STUB_LOG="$work/calls.log"
  export STUB_STATE="$work/extensions.txt"
  mkdir -p "$HOME/.config/spicetify"
  : > "$STUB_LOG"
  : > "$STUB_STATE"
  local ext="$HOME/.config/spicetify/Extensions/lyricsColor.js"
  local code

  echo
  echo "=== $label"

  echo '--- install (first run)'
  bash "$ROOT/scripts/install.sh" > "$work/install1.txt" 2>&1; code=$?
  check 'installer exits with success' "[ $code -eq 0 ]"
  check 'extension file is copied' "[ -f '$ext' ]"
  check 'copied file matches the repository file' "cmp -s '$ext' '$ROOT/extension/lyricsColor.js'"
  check 'a copy of the uninstaller is left next to the config' "cmp -s '$HOME/.config/spicetify/spotify-lyrics-uninstall.sh' '$ROOT/scripts/uninstall.sh'"
  check 'with lyrics-color-uninstall.sh, the name the panel gives' "grep -q 'spotify-lyrics-uninstall.sh\" lyricsColor' '$HOME/.config/spicetify/lyrics-color-uninstall.sh'"
  check 'extension is enabled in the config' "grep -q -x 'config extensions lyricsColor.js' '$STUB_LOG'"
  check 'Spotify is patched with backup apply' "grep -q -x 'backup apply' '$STUB_LOG'"
  check 'installer never calls restore' "! grep -q 'restore' '$STUB_LOG'"
  if [ "$code" -ne 0 ]; then echo 'Installer output:'; cat "$work/install1.txt"; fi

  echo '--- install (second run, already enabled)'
  bash "$ROOT/scripts/install.sh" > "$work/install2.txt" 2>&1; code=$?
  check 'second run exits with success' "[ $code -eq 0 ]"
  check 'extension is not enabled twice' "[ \"\$(grep -c -x 'config extensions lyricsColor.js' '$STUB_LOG')\" = '1' ]"

  echo '--- uninstall, through lyrics-color-uninstall.sh'
  bash "$HOME/.config/spicetify/lyrics-color-uninstall.sh" > "$work/uninstall1.txt" 2>&1; code=$?
  check 'uninstaller exits with success' "[ $code -eq 0 ]"
  check 'extension is removed from the config' "grep -q -x 'config extensions lyricsColor.js-' '$STUB_LOG'"
  check 'extension file is deleted' "[ ! -f '$ext' ]"
  check 'the uninstaller copies are deleted' "[ ! -f '$HOME/.config/spicetify/lyrics-color-uninstall.sh' ] && [ ! -f '$HOME/.config/spicetify/spotify-lyrics-uninstall.sh' ]"
  check 'uninstaller does not restore the whole Spicetify setup' "! grep -q 'restore' '$STUB_LOG'"

  echo '--- uninstall again (nothing left)'
  bash "$ROOT/scripts/uninstall.sh" > "$work/uninstall2.txt" 2>&1; code=$?
  check 'second uninstall exits with success' "[ $code -eq 0 ]"

  echo '--- install again after uninstall'
  bash "$ROOT/scripts/install.sh" > "$work/install3.txt" 2>&1; code=$?
  check 'reinstall exits with success' "[ $code -eq 0 ]"
  check 'extension file is back' "[ -f '$ext' ]"

  echo '--- Spicetify that came with the installer: kept when SPOTIFY_LYRICS_REMOVE_SPICETIFY=no'
  local marker="$HOME/.config/spicetify/spotify-lyrics-installed-spicetify"
  : > "$marker"
  SPOTIFY_LYRICS_REMOVE_SPICETIFY=no bash "$ROOT/scripts/uninstall.sh" > "$work/uninstall3.txt" 2>&1; code=$?
  check 'uninstaller exits with success' "[ $code -eq 0 ]"
  check 'Spotify is not restored' "! grep -q 'restore' '$STUB_LOG'"
  check 'the Spicetify folder stays' "[ -d '$HOME/.config/spicetify' ]"

  echo '--- Spicetify that came with the installer: kept when it has a theme of its own'
  bash "$ROOT/scripts/install.sh" > "$work/install5.txt" 2>&1
  : > "$marker"
  printf 'current_theme = SomeTheme\nextensions = lyricsColor.js\ncustom_apps = \n' > "$HOME/.config/spicetify/config-xpui.ini"
  bash "$ROOT/scripts/uninstall.sh" > "$work/uninstall5.txt" 2>&1; code=$?
  check 'uninstaller exits with success' "[ $code -eq 0 ]"
  check 'Spotify is not restored' "! grep -q 'restore' '$STUB_LOG'"
  check 'the Spicetify folder stays' "[ -d '$HOME/.config/spicetify' ]"

  echo '--- marker of Lyrics Color 1.1.0: renamed by the installer'
  rm -f "$marker"
  : > "$HOME/.config/spicetify/lyrics-color-installed-spicetify"
  bash "$ROOT/scripts/install.sh" > "$work/install6.txt" 2>&1
  check 'the old marker becomes the shared one' "[ -f '$marker' ] && [ ! -f '$HOME/.config/spicetify/lyrics-color-installed-spicetify' ]"

  echo '--- two extensions of the family (the other one downloaded)'
  : > "$STUB_LOG"
  SPOTIFY_LYRICS_EXTENSIONS='lyricsColor,lyricsStudy' SPOTIFY_LYRICS_RAW_BASE="$RAW_URL" \
    bash "$ROOT/scripts/install.sh" > "$work/install7.txt" 2>&1; code=$?
  check 'installer exits with success' "[ $code -eq 0 ]"
  check 'the other extension is downloaded from its repository' "cmp -s '$HOME/.config/spicetify/Extensions/lyricsStudy.js' '$RAW/LCP4CH3C0/spotify-lyrics-study/main/extension/lyricsStudy.js'"
  check 'both are enabled, Lyrics Color only once' "grep -q -x 'config extensions lyricsStudy.js' '$STUB_LOG' && [ \"\$(grep -c -x 'lyricsColor.js' '$STUB_STATE')\" = '1' ]"
  check 'each one has its uninstall script' "[ -f '$HOME/.config/spicetify/lyrics-color-uninstall.sh' ] && [ -f '$HOME/.config/spicetify/lyrics-study-uninstall.sh' ]"
  all="$HOME/.config/spicetify/spotify-lyrics-uninstall-all.sh"
  check 'and there is one that removes them all' "grep -q 'spotify-lyrics-uninstall.sh\" all' '$all'"
  if [ "$code" -ne 0 ]; then echo 'Installer output:'; cat "$work/install7.txt"; fi
  printf 'current_theme = \nextensions = lyricsColor.js|lyricsStudy.js\ncustom_apps = \n' > "$HOME/.config/spicetify/config-xpui.ini"
  bash "$HOME/.config/spicetify/lyrics-color-uninstall.sh" > "$work/uninstall6.txt" 2>&1 < /dev/null; code=$?
  check 'removing one exits with success' "[ $code -eq 0 ]"
  check 'Spicetify stays while the other one uses it' "! grep -q 'restore' '$STUB_LOG' && grep -q 'Lyrics Study still uses it' '$work/uninstall6.txt'"
  check 'with one left, the script that removes them all is gone' "[ ! -f '$all' ]"
  check 'the other one is untouched' "[ -f '$HOME/.config/spicetify/Extensions/lyricsStudy.js' ] && grep -q -x 'lyricsStudy.js' '$STUB_STATE'"
  check 'the shared uninstaller stays' "[ -f '$HOME/.config/spicetify/spotify-lyrics-uninstall.sh' ] && [ ! -f '$HOME/.config/spicetify/lyrics-color-uninstall.sh' ]"
  printf 'current_theme = \nextensions = lyricsStudy.js\ncustom_apps = \n' > "$HOME/.config/spicetify/config-xpui.ini"
  bash "$HOME/.config/spicetify/lyrics-study-uninstall.sh" > "$work/uninstall7.txt" 2>&1 < /dev/null; code=$?
  check 'removing the last one exits with success' "[ $code -eq 0 ]"
  check 'then Spicetify goes: Spotify restored, folder deleted' "grep -q -x 'restore' '$STUB_LOG' && [ ! -d '$HOME/.config/spicetify' ]"
  mkdir -p "$HOME/.config/spicetify"

  echo '--- two extensions, removed at once'
  SPOTIFY_LYRICS_EXTENSIONS='lyricsColor,lyricsStudy' SPOTIFY_LYRICS_RAW_BASE="$RAW_URL" \
    bash "$ROOT/scripts/install.sh" > "$work/install8.txt" 2>&1
  rm -f "$marker"
  printf 'current_theme = \nextensions = lyricsColor.js|lyricsStudy.js\ncustom_apps = \n' > "$HOME/.config/spicetify/config-xpui.ini"
  bash "$all" > "$work/uninstall8.txt" 2>&1 < /dev/null; code=$?
  check 'exits with success' "[ $code -eq 0 ]"
  check 'both are disabled and their files deleted' "! grep -q -E 'lyrics(Color|Study)' '$STUB_STATE' && [ ! -f '$HOME/.config/spicetify/Extensions/lyricsColor.js' ] && [ ! -f '$HOME/.config/spicetify/Extensions/lyricsStudy.js' ]"
  check 'no uninstall script is left' "[ -z \"\$(ls '$HOME/.config/spicetify' | grep uninstall)\" ]"

  echo '--- Spicetify that came with the installer: removed without a question'
  bash "$ROOT/scripts/install.sh" > "$work/install4.txt" 2>&1
  : > "$marker"
  printf 'current_theme = \nextensions = lyricsColor.js\ncustom_apps = \n' > "$HOME/.config/spicetify/config-xpui.ini"
  bash "$ROOT/scripts/uninstall.sh" > "$work/uninstall4.txt" 2>&1 < /dev/null; code=$?
  check 'uninstaller exits with success' "[ $code -eq 0 ]"
  check 'Spotify is restored to its original files' "grep -q -x 'restore' '$STUB_LOG'"
  check 'the Spicetify folder is deleted' "[ ! -d '$HOME/.config/spicetify' ]"
}

run_cycle Linux 'Simulated Linux'
run_cycle Darwin 'Simulated macOS'

echo
echo '=== Unsupported system'
export TEST_OS='SomethingElse' HOME="$TMP/other" STUB_LOG="$TMP/other.log" STUB_STATE="$TMP/other.txt"
mkdir -p "$HOME"; : > "$STUB_LOG"; : > "$STUB_STATE"
bash "$ROOT/scripts/install.sh" > "$TMP/other-out.txt" 2>&1; code=$?
check 'installer refuses an unknown system' "[ $code -ne 0 ]"
check 'and touches nothing' "[ ! -s '$STUB_LOG' ]"

echo
if [ "$FAILED" -ne 0 ]; then
  echo 'Some checks FAILED.'
  exit 1
fi
echo 'All checks passed.'
