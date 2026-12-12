# Which Wine the app installs

Pen runs SAI in Wine. It installs **Wine Staging** from Gcenx's macOS builds
(https://github.com/Gcenx/macOS_Wine_builds/releases) into `/Applications/Wine Staging.app`.
This page says which build it picks, and why. Written 2026-12-12, for the release after 0.3.20.

## The rule

The app reads Gcenx's release list and takes **the newest Wine Staging 11.22 or later**. Those have
the fix for the Retina drawing lag built in: Wine commit `b77a5f9b60`, "winemac: Use IOSurface to
update native window layers instead of CGImage" (background: `RETINA-LAG-FINDINGS.md`). They are
installed as they are, with no patch.

If there is none, or the list cannot be read (offline, GitHub not answering), it installs
**Wine Staging 11.16 and adds our patched display driver** (`wine-patch/`): the same fix, backported.

It never takes a build just because it is the newest. 11.17 to 11.21 have no fix, and our patch does
not fit them.

Code: `WineStatusCore.updateTarget`, `WineStatusCore.isStagingDownload` and `firstFixed` in
`wacom-helper/WineStatusCore.swift`. The list is read by `fetchGcenxStagingReleases` in
`wacom-helper/WineUI.swift`.

### Which tags count

| Tag | Read as | Has the fix |
|---|---|---|
| `11.23` | 11.23 | yes |
| `11.22_1` (a Gcenx rebuild) | 11.22, rebuild 1 | yes, and preferred over `11.22` |
| `12.0-rc1` | 12.0, release candidate 1 | yes |
| `12.0` | 12.0 | yes, and preferred over its candidates |
| `11.22-rc1` | a candidate of 11.22 | no |
| `11.21` and older | | no |
| `12.0rc1`, `v12.0`, `12.0.1`, `wine-12` | not a version | ignored |

### Which file

In each release, the file `wine-staging-<tag>-…x64.tar.xz`. On 2026-11-30 Gcenx renamed every file:
`wine-staging-<tag>-osx64.tar.xz` became `wine-staging-<tag>-macos-x64.tar.xz`. Both names are
accepted. Never taken: `wine-devel-…` and `wine-stable-…` files, arm64 builds, and a release
candidate's file under the release's own tag.

Up to 0.3.20 the app asked for the old name only. After the rename it found no release at all, fell
back to the 11.16 link, which had become a 404, and **Install Wine and Update Wine failed for
everyone**. `install-wine.sh` looked for `osx64` only too, and stopped with "Couldn't find a download
automatically".

## Today (2026-12-12)

Gcenx's newest release is **11.23**, published 2026-12-04. Gcenx skipped 11.22.

| Who | Gets |
|---|---|
| A new user: Setup › Install Wine, or Set up everything automatically | Wine Staging 11.23, no patch |
| Advanced › Wine › Update Wine, offered for any Wine without the fix | Wine Staging 11.23, no patch. The old Wine goes to the Trash. |
| Wine Staging 11.16 with our patch | Nothing. Not asked to move. |
| Wine 11.22 or newer | Nothing |

Checked for 11.23:

- The `wine-11.23` tag contains `b77a5f9b60`. No later change to `dlls/winemac.drv` up to 11.23
  reverts it.
- Wine Staging 11.23 still adds its `winemac.drv-no-flicker-patch`. It is the same change as in
  11.16, apart from code style (`BOOL` became `bool`).
- Upstream still copies the whole window into the IOSurface on every flush, as our 11.16 patch does.
- 11.23 also has `d9590c210a`, "winemac: In GetDeviceCaps(), don't double HORZ/VERTRES in retina
  mode", which our 11.16 patch does not. Watch pen position and SAI's size with Sharp text on.
- Installed with Update Wine on a Mac on 2026-12-12: about 25 seconds, and the new Wine starts.

Still to check on a device: drawing with Sharp text on, that the pen lands where it touches, and a
short recording.

Not checked: Gcenx re-uploaded 11.16 on 2026-11-30 under the new name. The app patches 11.16 only
when its display driver is byte for byte the original (SHA-256 in `WinePatchCore.swift`). If the
re-upload changed that file, the 11.16 route installs a Wine the app leaves unpatched. While 11.23 is
out this route is not taken, except offline.

## Other ways Wine gets installed

- **First start with no Wine** (the dialog before the setup window): `install-wine.sh` runs in
  Terminal with no build chosen, and takes the newest Wine Staging in Gcenx's list. That is 11.23
  today. It does not apply the rule above, but every release since 11.22 has the fix.
- **`install-wine.sh` by hand**: the newest Wine Staging, or the one given as
  `WINE_URL="https://…/wine-staging-…-macos-x64.tar.xz"`.

## Sharp text on Retina screens

On by default only where drawing does not lag: Wine 11.22 or newer, or 11.16 with our patch (or the
original 11.16 that the app is about to patch). With any other Wine it is left as Wine has it, which
is off for most. A choice made in Advanced always wins. Code: `DisplayCore.wanted`.

A Wine the app does not recognise counts as having no fix: for example 11.16 with a display driver
built by hand. Sharp text is then left as it was, and Advanced › Wine offers Update Wine.

## What the app shows

- While it works, on Setup's Wine row and in Advanced › Wine: "Downloading Wine Staging 11.23… 42.0%"
  with a bar, then "Extracting…" and "Installing to /Applications…" with a moving bar.
- When done: "Wine Staging 11.23 installed ✅". The version comes from the new Wine's own
  `wine --version`, so it names what was really installed, not what was asked for.
- The log: `wine install: downloading wine-staging-11.23-macos-x64.tar.xz`, then
  `wine install: installed wine-11.23 (Staging)` and `wine install: the new Wine starts`.
- In Terminal, `install-wine.sh` prints `Wine build: <file>` before the download and
  `Wine Staging is installed: <version>` at the end.

## If 11.23 turns out bad

To send new users to 11.16 with our patch again, raise `firstFixed` in
`wacom-helper/WineStatusCore.swift` past the bad version (for example to 11.24), update the tests in
`tests/WinePatchTests.swift` that name it, and release. Advanced › Wine then offers anyone on the bad
Wine an update to 11.16 with our patch.

## Tests

`tests/WinePatchTests.swift`: which tags and files count, Gcenx's list as it is on 2026-12-12 giving
11.23, the 11.16 link, and the progress and "installed" lines. `tests/run-tests.sh` runs
`install-wine.sh` for real against a stand-in `curl` (old names, new names, a chosen build, a
release with no staging file) and checks that the Wine card shows the download's progress.
