#!/bin/bash
# Assemble "Pen.app" — a double-clickable macOS wrapper that sets
# up the Wine prefix (asking for your SAI folder on first run) and launches SAI
# + the pressure engine together. Output: ./dist/Pen.app
# (Called "SAI Pen Pressure.app" up to 0.3.20. The bundle id and the
# executable keep their old names: changing the id would cost everyone their
# Input Monitoring grant and their settings.)
set -e

REPO="$(cd "$(dirname "$0")" && pwd)"
# A test build sets both of these so macOS treats it as a SEPARATE app. With the
# release's name and bundle id, Input Monitoring and "open Pen"
# resolve to whichever copy macOS knows first (usually /Applications), and the
# test build loops on a permission it can never get.
APP_NAME="${SAIPP_APP_NAME:-Pen}"
APP="$REPO/dist/$APP_NAME.app"
BUNDLE_ID="${SAIPP_BUNDLE_ID:-app.saipenpressure.mac}"
# One source of truth for the version: the latest git tag (v0.1.0 -> 0.1.0).
# Override with SAIPP_VERSION; falls back to 0.0.0-dev outside a tagged repo.
VERSION="${SAIPP_VERSION:-$(git -C "$REPO" describe --tags --abbrev=0 2>/dev/null | sed 's/^v//')}"
VERSION="${VERSION:-0.0.0-dev}"

# What each binary is built from lives in one place — see wacom-helper/sources.txt.
IFS=$'\n' read -r -d '' -a HELPER_SRC  < <(bash "$REPO/tools/sources.sh" helper && printf '\0')
IFS=$'\n' read -r -d '' -a ENCODER_SRC < <(bash "$REPO/tools/sources.sh" encoder && printf '\0')
echo "Version: $VERSION"

# Universal (arm64 + x86_64) so the release runs natively on Apple Silicon AND
# on Intel Macs (#6). Both slices are cross-compiled from whichever machine
# builds; no Intel hardware needed. The x86_64 slice can even be exercised on
# Apple Silicon with `arch -x86_64`, via Rosetta.
# UNIVERSAL=0 builds only the host architecture (faster while iterating).
echo "Building helper (with --app support)..."
if [ "${UNIVERSAL:-1}" = "1" ]; then
  ( cd "$REPO/wacom-helper" \
    && swiftc -O -target x86_64-apple-macos12.0 -o .helper-x86 "${HELPER_SRC[@]}" \
    && swiftc -O -target arm64-apple-macos12.0  -o .helper-arm "${HELPER_SRC[@]}" \
    && lipo -create -output wacom-pressure-helper .helper-x86 .helper-arm \
    && rm -f .helper-x86 .helper-arm )
  echo "  architectures: $(lipo -archs "$REPO/wacom-helper/wacom-pressure-helper")"
else
  ( cd "$REPO/wacom-helper" && swiftc -O -o wacom-pressure-helper "${HELPER_SRC[@]}" )
  echo "  host architecture only (UNIVERSAL=0)"
fi

# The timelapse encoder is a SEPARATE binary, not part of the helper. The
# helper's job is realtime pen input; an encoder doing video work and disk I/O
# in the same process invites jitter on exactly the path this project exists to
# protect. It is also far easier to test standalone against a folder of frames.
echo "Building timelapse encoder..."
if [ "${UNIVERSAL:-1}" = "1" ]; then
  ( cd "$REPO/timelapse-encoder" \
    && swiftc -O -target x86_64-apple-macos12.0 -o .enc-x86 "${ENCODER_SRC[@]}" \
    && swiftc -O -target arm64-apple-macos12.0  -o .enc-arm "${ENCODER_SRC[@]}" \
    && lipo -create -output sai-timelapse-encoder .enc-x86 .enc-arm \
    && rm -f .enc-x86 .enc-arm )
else
  ( cd "$REPO/timelapse-encoder" \
    && swiftc -O -o sai-timelapse-encoder "${ENCODER_SRC[@]}" )
fi

echo "Assembling bundle..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# The main executable must be a REAL Mach-O binary (a shell-script launcher makes
# downloaded/quarantined apps fail to open with error -47). So the compiled
# helper IS the main executable; it auto-detects app mode from being in a .app.
cp "$REPO/wacom-helper/wacom-pressure-helper" "$APP/Contents/MacOS/SAIPenPressure"
chmod +x "$APP/Contents/MacOS/SAIPenPressure"

# our DLL + the Wine installer live in Resources
cp "$REPO/wintab-src/wintab32.dll"  "$APP/Contents/Resources/wintab32.dll"
# Wine's Mac driver with the IOSurface fix, for Wine Staging 11.16 only
# (issue #39). Source and licence: wine-patch/.
cp "$REPO/wine-patch/winemac-iosurface-11.16.so" "$APP/Contents/Resources/winemac-iosurface-11.16.so"
# The bridge probe: a WinTab client the app runs under Wine to test the SAI
# side of the bridge with SAI closed. Shipped rather than built on demand for
# the same reason as the DLL — the user has no mingw.
cp "$REPO/wintab-src/wtprobe.exe"   "$APP/Contents/Resources/wtprobe.exe"
# The GPL 3 says everyone who gets the program gets the licence with it, and
# NOTICE holds the attribution terms that come with it (section 7).
cp "$REPO/LICENSE"                  "$APP/Contents/Resources/LICENSE"
cp "$REPO/NOTICE"                   "$APP/Contents/Resources/NOTICE"
cp "$REPO/install-wine.sh"          "$APP/Contents/Resources/install-wine.sh"
chmod +x "$APP/Contents/Resources/install-wine.sh"
# Ships inside the bundle so it is signed with the app and needs no separate
# Gatekeeper approval. Lives in Resources rather than MacOS: it is a tool the
# app invokes, not a second launchable app.
cp "$REPO/timelapse-encoder/sai-timelapse-encoder" "$APP/Contents/Resources/sai-timelapse-encoder"
chmod +x "$APP/Contents/Resources/sai-timelapse-encoder"

# App icon: the pen by gravisio from Flaticon on a light tile, committed ready
# made. tools/make-icon.swift draws it again; the picture it draws from is not
# in the repository (Flaticon's licence), so the build does not redraw it.
cp "$REPO/icon/AppIcon.icns"        "$APP/Contents/Resources/AppIcon.icns"
# The app's text in English and Japanese (Localize.swift). en.lproj, and the
# two Info.plist keys below, each tell macOS the app has English: with none
# of the three, every Mac got Japanese (tests/app-language-check.sh).
for lproj in "$REPO"/wacom-helper/*.lproj; do cp -R "$lproj" "$APP/Contents/Resources/"; done

# Finder's icons and the space bar preview for .sai2 files (quicklook/): two
# Quick Look extensions in Contents/PlugIns. macOS picks them up from the app
# itself, so nobody installs anything else. The type they answer for is
# declared in Info.plist below (SAI2_UTI); the standalone Quick Look app
# declares the same one, so having both installed is harmless.
SAI2_UTI="io.github.ametrien.sai2"
QL_TARGET_ARCHS="$(uname -m)"
[ "${UNIVERSAL:-1}" = "1" ] && QL_TARGET_ARCHS="x86_64 arm64"
build_appex() {  # name, source, principal class, extension point, extra attributes
  local name="$1" X="$APP/Contents/PlugIns/$1.appex/Contents" slices=() arch
  mkdir -p "$X/MacOS"
  for arch in $QL_TARGET_ARCHS; do
    # -e _NSExtensionMain: an extension has no main of its own, Foundation's
    # NSExtensionMain runs it.
    swiftc -O -target "$arch-apple-macos12.0" -parse-as-library -application-extension \
      -module-name "$name" -Xlinker -e -Xlinker _NSExtensionMain \
      -o "$X/MacOS/.$name-$arch" "$REPO/quicklook/Sai2Thumb.swift" "$REPO/quicklook/$2"
    slices+=("$X/MacOS/.$name-$arch")
  done
  lipo -create -output "$X/MacOS/$name" "${slices[@]}"
  rm -f "${slices[@]}"
  cat > "$X/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleDisplayName</key><string>SAI2 $name</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID.$name</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundlePackageType</key><string>XPC!</string>
  <key>CFBundleExecutable</key><string>$name</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSExtension</key>
  <dict>
    <key>NSExtensionPointIdentifier</key><string>$4</string>
    <key>NSExtensionPrincipalClass</key><string>$3</string>
    <key>NSExtensionAttributes</key>
    <dict>
      <key>QLSupportedContentTypes</key><array><string>$SAI2_UTI</string></array>
      $5
    </dict>
  </dict>
</dict>
</plist>
PLIST
}
# The Setup row's test drawing: the app asks macOS for its thumbnail to show
# that the previews work (wacom-helper/FinderPreview.swift). It is the
# made-up four-colour test file, nobody's drawing.
cp "$REPO/tests/fixtures/sai2-thumb.sai2" "$APP/Contents/Resources/preview-check.sai2"
echo "Building the .sai2 Quick Look extensions ($QL_TARGET_ARCHS)..."
build_appex Thumbnail Thumbnail.swift ThumbnailProvider com.apple.quicklook.thumbnail ""
build_appex Preview   Preview.swift   PreviewProvider   com.apple.quicklook.preview \
  "<key>QLIsDataBasedPreview</key><true/>"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>SAIPenPressure</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <!-- English and Japanese (wacom-helper/*.lproj, Localize.swift): macOS
       picks one from the Mac's languages, and lists Pen under Language &
       Region › Applications so it can have its own. -->
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>ja</string></array>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key>
  <string>Pen by ametrien. GNU GPL version 3, see NOTICE. https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix Icon: "Pen" by gravisio from Flaticon, https://www.flaticon.com/free-icons/drawing</string>
  <!-- shown in the permission prompts -->
  <key>NSInputMonitoringUsageDescription</key>
  <string>Reads pen pressure from your drawing tablet to send it to SAI.</string>
  <!-- what a .sai2 file is, so the Quick Look extensions can say they read
       it. Imported, not exported: the format is SAI's, not ours. -->
  <key>UTImportedTypeDeclarations</key>
  <array><dict>
    <key>UTTypeIdentifier</key><string>$SAI2_UTI</string>
    <key>UTTypeDescription</key><string>PaintTool SAI Ver.2 canvas</string>
    <key>UTTypeConformsTo</key><array><string>public.data</string></array>
    <key>UTTypeTagSpecification</key>
    <dict><key>public.filename-extension</key><array><string>sai2</string></array></dict>
  </dict></array>
</dict>
</plist>
PLIST

# --- Code signing -----------------------------------------------------------
# Prefer a REAL signing identity when the machine has one; fall back to ad-hoc.
#
# This used to default to ad-hoc on purpose, reasoning that a distinct identity
# per build keeps permissions from entangling across versions. In practice that
# was backwards: TCC attaches Input Monitoring to a code identity, and an ad-hoc
# signature has no Team ID and a fresh hash every build — so macOS has nothing
# durable to grant to. Every rebuild lost the permission, the list filled with
# duplicate "SAI Pen Pressure" entries, and the system never showed a prompt at
# all. Signing once means granting once.
#
#   SIGN_ID="<name or hash>"   use a specific identity
#   SIGN_ID="-"                force ad-hoc (what CI gets anyway — no certs there)
if [ -z "${SIGN_ID:-}" ]; then
  SIGN_ID="$(security find-identity -v -p codesigning 2>/dev/null \
             | awk -F'"' '/^ *[0-9]+\)/ { print $2; exit }')"
  [ -n "$SIGN_ID" ] && echo "Found a signing identity; using it (SIGN_ID=- forces ad-hoc)."
fi
#
# The Quick Look extensions are signed first, each on its own with the sandbox
# entitlement, and the app after them WITHOUT --deep. `--deep` re-signs every
# bundle inside the app with the app's own (empty) entitlements, which takes
# the sandbox away, and Quick Look then ignores both extensions without a word.
SIGN_AS="${SIGN_ID:--}"
for x in "$APP"/Contents/PlugIns/*.appex; do
  codesign --force --sign "$SIGN_AS" --entitlements "$REPO/quicklook/QuickLook.entitlements" "$x"
done
if [ "$SIGN_AS" != "-" ]; then
  echo "Signing with identity: $SIGN_AS"
  codesign --force --sign "$SIGN_AS" "$APP"
else
  codesign --force --sign - "$APP" 2>/dev/null || true
  echo "Signed ad-hoc — macOS will NOT prompt for Input Monitoring; add the app by hand."
fi

echo ""
echo "Built: $APP"
echo "First launch: right-click the app → Open (unsigned-developer bypass, once)."
echo "The setup window walks through Wine / SAI folder / permissions."
