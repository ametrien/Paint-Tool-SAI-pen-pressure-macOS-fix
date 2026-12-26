#!/bin/bash
# Pen's wintab32.dll in a real Wine, with a stand-in for SAI: does it work, and does
# it leave every byte of the program alone? Needs mingw-w64 and Wine Staging.
# Usage: bash tests/wine/run.sh   (WINE=/path/to/wine for another one,
#        SRC=/path/to/wintab-src to try an older DLL)
# Uses a new Wine folder of its own and removes it; your own one is not touched.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; SRC="${SRC:-$HERE/../../wintab-src}"
WINE="${WINE:-/Applications/Wine Staging.app/Contents/Resources/wine/bin/wine}"
WORK="$(mktemp -d)"
export WINEPREFIX="$WORK/prefix" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml="
trap '"$(dirname "$WINE")/wineserver" -k 2>/dev/null || true; rm -rf "$WORK"' EXIT
x86_64-w64-mingw32-gcc -O2 -Wall -Wextra -Werror -o "$WORK/redirect_in_wine.exe" "$HERE/redirect_in_wine.c" -luser32 -lgdi32
x86_64-w64-mingw32-windres "$SRC/wintab32.rc" -O coff -o "$WORK/res.o"
x86_64-w64-mingw32-gcc -shared -O2 -o "$WORK/pen-wintab32.dll" "$SRC/wintab32.c" "$WORK/res.o" "$SRC/wintab32.def" \
  -lgdi32 -luser32 -lws2_32 -municode
cd "$WORK"
"$WINE" wineboot -i >/dev/null 2>&1
echo "== without the rename fix =="
WT_NO_RENAME_FIX=1 "$WINE" redirect_in_wine.exe bug | tr -d '\r'; [ "${PIPESTATUS[0]}" = 0 ]
echo "== with it =="
"$WINE" redirect_in_wine.exe fixed | tr -d '\r'; [ "${PIPESTATUS[0]}" = 0 ]
