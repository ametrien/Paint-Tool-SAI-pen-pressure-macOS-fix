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
# wine-staging-<tag>-macos-x64.tar.xz. Both are found ("…x64.tar.xz"): looking
# for osx64 only found nothing after the rename.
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
        | grep -oiE 'https://[^"]+/wine-staging-[^"/]+x64\.tar\.xz' | head -1 || true)
fi
if [ -z "$URL" ]; then
  echo ""
  echo "Couldn't find a download automatically. Please install manually:"
  echo "  1. Open https://github.com/Gcenx/macOS_Wine_builds/releases"
  echo "  2. Download a 'wine-staging-…-macos-x64.tar.xz'"
  echo "  3. Extract it and put 'Wine Staging.app' in /Applications"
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
curl -L --progress-bar "$URL" -o "$TMP/wine.tar.xz"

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
