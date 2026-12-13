# Known issues

An honest list of the bugs we know about — the symptom, the underlying cause, **what we
tried, and what didn't work** — so nobody re-treads the dead ends.

Issues 1 and 2 are caused by layers **beneath** this project (SAI itself, and Wine's
macOS driver). They are not defects in the pressure bridge, and there is no bridge-side fix
for either without breaking something more important (drawing). Contributions that prove
otherwise are very welcome.

---

## 0. If the pen won't draw at all on v0.1.5 — upgrade (fixed in 0.1.6)

**Symptom.** The pen hovers and the cursor moves, but no stroke is ever painted. Everything
you can check looks perfect, so it reads as a broken install — and reinstalling never helps.

**Why it's so misleading.** Pressure genuinely reaches SAI. `WT_DEBUG=1` on an affected
machine showed a flawless pipeline:

```
producer: open=1 posted=274 recv=274 gaps=0 fetched=274 udp=live
WTPacket #256 press=1023 lat=0ms
```

**Cause.** 0.1.5's click de-dup (the fix for #8) rewrote left-button messages to `WM_NULL`
within 400 ms of a pen-tip transition, scoped to SAI's main window. The canvas is a child of
the main window too, so it ate the `WM_LBUTTONDOWN` that starts every stroke:

```
PEN DOWN press=218
CLICK dedup: ate msg=0x201 dt=6ms        (0x201 = WM_LBUTTONDOWN)
```

**Fix.** Upgrade to 0.1.6, where the de-dup is off by default. On 0.1.5 you can work around
it with `WT_NO_CLICK_DEDUP=1`. Full write-up: issue #19.

**Lesson for future debugging:** when the pen misbehaves, run `WT_DEBUG=1` *first*. It writes
`C:\wtlog.txt` inside the prefix and shows exactly what SAI received and what the DLL did —
it distinguishes "the bridge is broken" from "SAI ignored it" in seconds.

---

## 1. Pen taps don't work on SAI's top menu row ("File", "Edit", …)

**Symptom.** While the pen is in range, tapping SAI's **top menu bar** does nothing. The
canvas, tool panels, brush list and sliders all respond to the pen normally. The
mouse/trackpad clicks the menu fine.

**Cause.** SAI de-duplicates pen-vs-mouse input. When our WinTab stream tells SAI a pen is
present, SAI discards the pen's *synthesized mouse click* on the menu (it expects the "real"
input to arrive as a WinTab packet instead). SAI's menu bar is driven by mouse clicks, not
WinTab packets — so the click is dropped. The canvas and panels are driven by the WinTab
packets themselves, so they're unaffected. With the bridge **off**, the pen is an ordinary
mouse and the menu works — which confirms our stream is the trigger.

**What we tried**

- **Advertised the context as `CXO_SYSTEM` (0x0001) alongside `CXO_MESSAGES`**, exactly like
  a real Wacom driver (it declares the system cursor is integrated with the pen). Result: SAI
  *does* accept the mouse click on the menu — but it then processes **both** the mouse click
  **and** our `buttons=1` WinTab packet, so menus **open and instantly close** (a double
  click). Real Windows drivers avoid this because Windows tags pen-synthesized mouse events
  with a signature (`GetMessageExtraInfo` == `0xFF515700`) so apps can recognise and drop the
  duplicate; Wine's `winemac.drv` mouse events carry no such tag, so SAI can't tell the two
  events are the same tap. **Reverted** — the double-click is worse than the dead menu.
- Confirmed it's **not** our refactor: the behaviour is identical with the pre-refactor DLL.

**Not yet explored (help welcome)**

- Whether the trigger is specifically the **continuous hover stream** (vs. the tap's own
  packets). The helper has a diagnostic flag for exactly this: run it with **`WT_NO_HOVER=1`**
  (streams only presses — no hover/keepalive) and see whether menu taps start working:
  ```bash
  WT_NO_HOVER=1 WT_PRESSURE_FILE="$HOME/SAI2-pressure/drive_c/wt_pressure.txt" \
    ./wacom-helper/wacom-pressure-helper &
  bash launch-sai2-pressure.sh
  ```
  - If the menu **works** in this mode → the hover stream is the trigger, and a targeted fix
    becomes possible: keep hover streaming everywhere **except** when the pen is over SAI's
    menu strip (the helper can read SAI's window rect and suppress hover there). The cost is
    slightly laggier hover near the top of the window.
  - If the menu **still fails** → the tap's own packets trigger it, and there is no
    bridge-side fix.
- Injecting the Windows pen signature into the mouse event's ExtraInfo would fix it globally,
  but that's a change in **Wine** (`winemac.drv`), not in this project.

**Workaround.** Use the mouse/trackpad for the top menu. Everything else takes the pen.

---

## 2. SAI stops responding to input after switching apps

**Symptom.** After switching to another macOS app and back, SAI's window *looks* focused but
ignores all clicks and keys.

**Cause.** A known **`winemac.drv`** (Wine's macOS driver) bug: on an app switch Wine can fail
to restore the window's **Win32 foreground/active** state even though macOS shows SAI as the
active app. SAI's own `WM_MOUSEACTIVATE` handler then eats every canvas click
(`MA_NOACTIVATEANDEAT`), and the Wacom driver demotes the pen to a plain mouse — canvas dead
to both, menu row still alive. Unrelated to the pressure bridge. (Full investigation:
[issue #2](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/issues/2).)

**Fix (shipped).** Our `wintab32.dll` lives *inside* SAI's process, so on a wake request it
runs a repair routine **on SAI's own UI thread** (marshalled via a thread-scoped
`WH_GETMESSAGE` hook). Three layers were broken, and the wake repairs all of them:

1. **Wineserver foreground** — sometimes parked on the desktop window, and Wine's
   foreground lock refuses `SetForegroundWindow` from a non-foreground process
   (`ERROR_ACCESS_DENIED`). The wake attaches to the foreground owner's input state
   (`AttachThreadInput`) and retries.
2. **The Cocoa key window** — `winemac.drv` only informs macOS on a focus *change*, so
   the wake toggles focus through `NULL` to force the driver call.
3. **SAI's internal "am I active" flag** — the decisive one. SAI only updates it from
   `WM_ACTIVATE`/`WM_ACTIVATEAPP` *messages*; Wine restores activation without a state
   change, so no message is ever generated and SAI keeps eating canvas clicks even with
   every system-side state correct. The wake synthesizes the activation message sequence
   directly into SAI's window proc.

The helper requests this wake automatically when you return to SAI or click a dead canvas
(and again ~0.6 s after the transition settles, so a wake always runs while SAI is properly
active); `⌃⌥⌘Space`, the 🖊 menu-bar item, or the setup-window button trigger it manually.
Every attempt is logged to `C:\wt_wakelog.txt` (helper side: `/tmp/sai-wake.log`). Opt out
with `WT_NO_WIN32_WAKE=1`.

**What we tried / researched**

- **No registry switch fixes it.** We went through the full list of Mac-driver options in
  Wine's source (`dlls/winemac.drv/macdrv_main.c`) — window float, fullscreen capture, cursor
  clipping, Retina, etc. None touch activation / input-queue reattachment. Forum-cited keys
  like `UseTakeFocus` / `GrabFullscreen` are **X11-only** and ignored by the Mac driver.
- **"Update Wine":** already on the newest Gcenx build (**wine-11.10 Staging**). Later
  mainline Wine reworked focus handling; a future Gcenx build may include the fix.
- **macOS-side activation bounces / cross-thread `SetForegroundWindow`** — helped some paths,
  never reliable; the thread-local calls must run on SAI's UI thread (see issue #2).

**Fallback.** If a wake ever fails: `⌃⌥⌘Space`, or switch to a **different Space and back**,
or Cmd-Tab away and click SAI's window body.

*Sources: [Wine winemac.drv source](https://github.com/wine-mirror/wine/blob/master/dlls/winemac.drv/macdrv_main.c),
[winemac input-loss report](https://github.com/Sikarugir-App/Sikarugir/issues/237).*

---

## 3. A screen connected while SAI is open may have no pressure until SAI restarts

**Symptom.** You plug in a screen (or switch from mirrored to extended) while SAI is open. On that
new screen the pen draws in the right place but without pressure, and the menu-bar pen shows a
warning sign: *Screens changed. Restart SAI for pressure there.*

**Why.** SAI learns the tablet's area once, when it opens the tablet at launch. A screen that
appears later lies outside that area. Before [#37](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/issues/37)
the DLL squeezed the whole new desktop into SAI's old area, so ink landed a fifth of a screen off
and the new screen could not be reached. Now the DLL keeps the screen SAI started on exact, and on
a screen outside SAI's area it stops sending tablet packets so SAI takes the pen as a mouse there.

**What we tried.** When the screens change, the DLL also sends SAI the standard WinTab messages a
tablet driver sends (`WT_INFOCHANGE`, `WT_CTXUPDATE`). If SAI answers by reading its tablet area
again, the new screen gets pressure with no restart and the warning never appears. Whether SAI
does is visible in the DLL log: look for `SAI re-read its context`.

**Fix.** Save and restart SAI. Every screen gets pressure from launch.

---

## 4. Wine runs under Rosetta, and Rosetta ends with macOS 28

**Symptom.** Since macOS 26.4, macOS may show a notification when Wine starts, saying support
for Intel-based apps is ending. Nothing is broken yet: SAI, pressure and recording work as before.

**Why.** The Wine this app installs (Gcenx's Wine Staging) is an Intel (x86_64) build, so on an
Apple Silicon Mac it runs through Rosetta. Apple's notice of 1 September 2026 says *macOS 27* is
the *"Final release to support Rosetta"*, and Intel-only apps stop running on Apple Silicon after
it, so from **macOS 28, expected in autumn 2027**. Apple keeps part of Rosetta for *"older,
unmaintained gaming titles that rely on Intel-based frameworks"*; whether Wine counts is not said,
so this project does not rely on it.

**What it does and does not affect.**

| | |
|---|---|
| The app itself | not affected: it is a universal binary, native on Apple Silicon |
| `wintab32.dll`, the timelapse reader, SAI | Windows code running *inside* Wine; Rosetta never sees it, so it lives or dies with Wine |
| Wine | **stops starting on macOS 28.** Gcenx publishes only x86_64 builds so far (named `osx64`, `macos-x64` since 2026-11-30; checked 2026-12-13, up to 11.23) |
| Intel Macs | not affected, but cannot install macOS 27 or later anyway |

**The way out: an Apple Silicon Wine with FEX.** Wine built for Apple Silicon, with the FEX
emulator translating Windows' x86 code (SAI, and our DLL with it) instead of Rosetta. It exists
but is new: WineHQ said in August 2026 that the macOS pieces for native ARM64 Wine are in place,
CodeWeavers' CrossOver 27 preview (July 2026) runs on it, and community builds exist. None is yet a
build this app can install for everyone.

**Plan.**

1. **Watch for an Apple Silicon build** from Gcenx or WineHQ. Wine with the Retina fix built in
   (11.22 or later) is the base; our Retina patch is not needed there.
2. **Test the bridge under it** before switching anyone: pressure (both bars of *Test pen*), the
   wake, the timelapse reading SAI's memory, the pen-port retry, and above all drawing speed,
   since SAI itself would run through FEX rather than Rosetta.
3. **Switch Setup over.** *Install Wine* and *Update Wine* pick x86_64 builds today (a name with
   "staging" and "x64" or "x86_64": `install-wine.sh`, `WineStatusCore.isStagingDownload`); they
   would pick the Apple Silicon build instead, and Advanced › Wine would say which one is in use.
4. **If it is not ready in time:** staying on macOS 27 keeps everything working. Running the
   bridge inside CrossOver 27 is another possible route, untested.

Until then, from 0.4.2 on, the app says it on macOS 28 and later: when Wine cannot start for lack
of Rosetta, the message adds that Apple may no longer run Intel apps like Wine at all there, and
that macOS 27 or earlier keeps working (`WineStartCore.rosettaEnding`). Worded as "may": nobody has
run it on a real macOS 28 yet.

*Copy problem report* already prints the Wine binary's architecture next to the Mac's chip
(`Wine: wine-11.16 (Staging) [x86_64]`), so a report shows at a glance which Wine is in use.

Tracked in [#30](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/issues/30).

---

## Non-bugs (expected — please don't report these)

- **Boxy fast curves over Bluetooth** (~130 Hz report rate) — use a USB data cable (~200 Hz).
- **Low pressure feels non-linear / jumpy** in the raw "Test Tablet Pressure" bar — that's the
  tablet's physical activation-force region; SAI applies its own pressure curve when drawing,
  so strokes feel smooth.
- **Some small panel icons stay tiny at SAI's 200% UI scaling** (the buttons above the layer
  list, the layer's pencil icon), with *Sharp text on Retina screens* on or off. They are
  fixed-size bitmaps (15×15 px and smaller) built into `sai2.exe`, which SAI draws itself in
  software; there is no larger art anywhere in SAI, and nothing in Wine or this app decides
  their size. Sharp text only makes it easier to see, because the text gets crisp and the icons
  cannot. Only SYSTEMAX can change it, with bigger icon art. Details and screenshots in
  [#45](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/issues/45).
