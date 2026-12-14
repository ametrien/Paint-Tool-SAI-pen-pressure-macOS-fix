#!/bin/bash
# app-language-check.sh APP — the built app picks its language the way macOS
# will on someone's Mac: Japanese when the languages put Japanese before
# English, English otherwise, including for a language Pen does not have.
#
#   bash tests/app-language-check.sh dist/Pen.app
#
# tests/run-tests.sh checks the table and the code with no app bundle; only a
# real bundle shows that make-app.sh put the .lproj folders and the
# Info.plist keys where macOS looks. THE TRAPS, measured on copies of the
# bundle (2026-12-14): without ja.lproj nobody gets Japanese, and nothing
# else would say so. Without en.lproj AND both Info.plist keys
# (CFBundleDevelopmentRegion, CFBundleLocalizations), every Mac gets
# Japanese, English ones included; any one of the three keeps English.
#
# The app's Setup tab is drawn off screen (SAIPP_SELFTEST_TAB_PNG, see
# SelfTests.swift) with a throwaway settings folder; nothing opens, and the
# languages are passed for this run only (-AppleLanguages), never stored.
set -u
APP="${1:?usage: app-language-check.sh path/to/Pen.app}"
BIN="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$APP/Contents/Info.plist")"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
fail=0

heading() {   # the Setup card's heading, with these languages first
  SAIPP_CONFIG_DIR="$WORK/cfg" SAIPP_SELFTEST_TAB_PNG=Setup SAIPP_SELFTEST_SETUP_REPORT=1 \
    SAIPP_SELFTEST_PNG_OUT="$WORK/setup" "$BIN" -AppleLanguages "$1" 2>/dev/null \
    | sed -n 's/^setup .* heading=//p' | head -1
}
check() {   # languages, expected start of the heading, what it means
  local got; got="$(heading "$1")"
  case "$got" in
    "$2"*) echo "  ok   $3: $got" ;;
    *) echo "  FAIL $3: the Setup heading is '$got', expected it to start with '$2'"; fail=1 ;;
  esac
}
mkdir -p "$WORK/cfg"
check '(ja)'          'セットアップ'  "a Mac in Japanese gets Japanese"
check '(en)'          'SETUP'         "a Mac in English gets English"
check '(ru, ja)'      'セットアップ'  "Russian, then Japanese: Japanese, the first of Pen's two"
check '(en-GB, ja)'   'SETUP'         "English before Japanese: English"
check '(ru, de)'      'SETUP'         "neither English nor Japanese: English"
[ "$fail" = 0 ] || exit 1
