#!/bin/bash
# Download & install Gcenx "Wine Staging" for macOS into /Applications.
# Used by Pen.app when Wine is missing, and runnable on its own.
#
# The app always says which build to install, through WINE_URL: the newest Wine
# that has the fix for the Retina drawing lag, or Wine Staging 11.16, which it
# then patches (wacom-helper/WineStatusCore.swift). Run by hand with no
# WINE_URL, this takes the newest build, which may have no fix; the app's
# Advanced › Wine then offers the right one.
#
# Pick a specific build:  WINE_URL="https://…/wine-staging-…-macos-x64.tar.xz" ./install-wine.sh
#
# Gcenx's file names: wine-staging-<tag>-osx64.tar.xz until 2026-11-30, then
# wine-staging-<tag>-macos-x64.tar.xz. Looking for osx64 only found nothing after
# that rename. So any .tar.* whose file name says "staging" and "x64" (or
# "x86_64") is taken, the same rule as WineStatusCore.isStagingDownload.
set -euo pipefail

# WINE_DEST is for tests/run-tests.sh only, so it can install into a scratch folder.
DEST="${WINE_DEST:-/Applications/Wine Staging.app}"
echo "==================================================="
echo "  Wine Staging installer for macOS (Gcenx build)"
echo "==================================================="

if [ -x "$DEST/Contents/Resources/wine/bin/wine" ]; then
  echo "✅ Wine Staging is already installed at:"
  echo "   $DEST"
  echo "You can close this window and reopen Pen."
  exit 0
fi

URL="${WINE_URL:-}"
if [ -z "$URL" ]; then
  echo "Finding the latest Wine Staging build for macOS…"
  URL=$(curl -fsSL "https://api.github.com/repos/Gcenx/macOS_Wine_builds/releases?per_page=30" \
        | grep -oiE 'https://[^"]+\.tar\.[a-z0-9]+' \
        | grep -iE '/[^/]*staging[^/]*$' | grep -iE '/[^/]*(x64|x86_64)[^/]*$' | head -1 || true)
fi
# The same steps as WineStatusCore.manualSteps, which the app shows.
by_hand() {
  echo "  1. Open https://github.com/Gcenx/macOS_Wine_builds/releases"
  echo "  2. Download a 'wine-staging-…-macos-x64.tar.xz' (the name may differ a little:"
  echo "     it has 'staging' and 'x64' in it)"
  echo "  3. Double-click it, then move 'Wine Staging.app' into /Applications"
  echo "  4. Run this, so macOS lets that Wine start:"
  echo "     xattr -dr com.apple.quarantine \"/Applications/Wine Staging.app\""
}
if [ -z "$URL" ]; then
  echo ""
  echo "Couldn't find a download automatically. Please install manually:"
  by_hand
  exit 1
fi

echo ""
# The file name says which Wine this is (wine-staging-11.23-macos-x64.tar.xz).
echo "Wine build: ${URL##*/}"
echo "Downloading (~250 MB, this can take a few minutes):"
echo "  $URL"
echo ""
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# -f: a missing file (404) is an error here, not GitHub's "Not Found" page
# saved as the download and then failing at "Extracting". The two ERROR lines
# are read by the app (WineStatusCore.installFailureKind): keep their wording.
# -Y/-y: give up when under 1 KB/s for 60 s. A stalled download otherwise
# never ends, and the app (and automatic setup) would wait for it forever.
rc=0
code=$(curl -fL -Y 1000 -y 60 --progress-bar -w '%{http_code}' "$URL" -o "$TMP/wine.tar.xz") || rc=$?
if [ "$rc" != 0 ]; then
  echo ""
  if [ "$code" = 404 ]; then
    echo "ERROR: GitHub says this file is not there (404):"
    echo "  $URL"
    echo "Gcenx has probably renamed its files again. Please install manually:"
  else
    # An HTTP code only when the server answered with an error: a download that
    # stalled or broke off after "200" is curl's doing (28: too slow, 56: cut off).
    case "$code" in 4*|5*) what="HTTP $code" ;; *) what="curl error $rc" ;; esac
    echo "ERROR: the download stopped ($what):"
    echo "  $URL"
    echo "Check the internet connection and try again, or install manually:"
  fi
  by_hand
  exit 1
fi

echo ""
echo "Extracting…"
tar -xf "$TMP/wine.tar.xz" -C "$TMP"
APP="$(find "$TMP" -maxdepth 3 -name '*.app' -type d | head -1 || true)"
if [ -z "$APP" ]; then echo "ERROR: no .app found inside the download."; exit 1; fi

echo "Installing to $DEST …"
rm -rf "$DEST"
mv "$APP" "$DEST"
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true   # avoid Gatekeeper blocking it

# What was really installed, from the new Wine itself, not from the link.
VER="$("$DEST/Contents/Resources/wine/bin/wine" --version 2>/dev/null || true)"
echo ""
echo "✅ Done! Wine Staging is installed: ${VER:-version not known}"
echo "   Now reopen 'Pen' — it will find Wine and continue."
