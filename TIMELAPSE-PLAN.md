# Canvas timelapse — design plan

Status: **shipped** — see the Recording and Videos tabs. Kept as the design record rather than
as a live plan.

Goal: record a timelapse of a SAI session by reading SAI's canvas out of memory, so the
video shows the **true flat canvas** — no UI, no zoom, no pan, no rotation — with one frame
per brush stroke.

Prior art: art-timelapse by cromachina (its page on GitHub is gone) does this
on Windows/Linux by reading `sai2.exe` from **outside** the process. That project is GPL-3.0;
this one was MIT when this was written, and is GPL-3.0 since the release after 0.3.17. See
[Licensing](#licensing): none of its code is copied.

---

## Why our approach differs

art-timelapse reads SAI from another process, and pays for it: `task_for_pid`, a debugger
entitlement, Screen Recording and Accessibility grants, region scanning to find the module
base, and global mouse hooks to guess when a stroke ended.

We already run code **inside** `sai2.exe` — `wintab32.dll` is loaded by SAI as its tablet
driver. From in there:

- reading the canvas is a plain pointer dereference — no mach VM, no entitlement, no prompt;
- the module base is `GetModuleHandle(NULL)`, one call, no region scanning;
- we *are* the input path, so pen-up is known exactly rather than inferred.

The cost of being in-process: a bad pointer crashes SAI and can destroy unsaved artwork.
That single fact drives most of the safety design below.

---

## MVP definition

**Done when:** drawing in SAI for 10 minutes with `WT_TIMELAPSE=1` produces a playable `.mov`
in `~/Movies/SAI Timelapse/` showing the artwork building up — one frame per stroke, full flat
canvas, no UI, correct colours — and SAI never crashes. Feature off by default.

**Non-goals for MVP:** no GUI, no export/resample pass, no multi-canvas selection, no PSD
mode, no pause/resume, no layer isolation, one SAI build supported.

---

## Architecture

```
┌──────────────── sai2.exe (under Wine) ─────────────────┐
│  SAI's canvas                                           │
│         ▲ in-process read (memcpy behind a seam)        │
│  wintab32.dll                                           │
│    ├─ existing: pressure producer thread (UDP 47800)    │
│    └─ NEW timelapse.c   [own thread, opt-in, SEH-guarded]
│         ├─ stroke-end trigger (pressure → 0, debounced) │
│         ├─ find the open canvas                         │
│         ├─ read it at a small size                      │
│         ├─ dedup hash (drops undo/pan/no-op strokes)    │
│         └─ write frame file, atomic rename              │
└─────────────────────────┬───────────────────────────────┘
                          │  frames dir in the prefix
                          ▼
        ┌──── sai-timelapse-encoder (Swift, separate binary) ────┐
        │  watch dir → AVAssetWriter (H.264) → segmented .mov    │
        └─────────────────────────────────────────────────────────┘
```

Separate encoder **process**, not a module in the helper: the helper's job is realtime input,
and an encoder doing GPU work and disk I/O alongside it invites jitter on the pressure path.
It also means the encoder can be tested standalone against a folder of synthetic frames.

---

## Finding the canvas

The place where SAI keeps its open canvases can move with every version. For the versions we
checked it is in a table in `wintab-src/timelapse_core.h`. In any other version the reader looks
for it by itself, and uses what it finds only when it passes the same checks. When nothing passes,
nothing is recorded, and the Recording tab says so.

---

## Phase 0 — the probe (gate) — **done**

The only phase where "it doesn't work" was a real possibility, so it came first.

Behind `WT_TIMELAPSE_PROBE=1`, from inside the DLL: find the open canvas and log its **name +
width/height only**. No pixel data.

Pass condition: logged name matches the open document, dimensions match
*Canvas → Change Resolution*.

Reuses the existing `log_line` / `wtlog.txt` infrastructure — no new plumbing.

---

## Phase 1 — canvas reader

**Status: done.** Files as built:

| File | Contents |
|---|---|
| `wintab-src/timelapse_core.h` | Pure logic — no Win32, no I/O. 40 tests, no SAI needed. |
| `wintab-src/timelapse_win.h` | Win32 glue: validated read, capture thread, frame files. |
| `tests/test_timelapse_core.c` | Synthetic address space; wired into `run-tests.sh`. |

Two deviations from the design, both forced:

**The glue is a header, not `timelapse.c`.** The build command is written out in
`README.md`, `CONTRIBUTING.md`, `TESTING.md`, `.github/workflows/build.yml` and the header of
`wintab32.c`. A second translation unit would need adding to all five, and whichever was
missed would hand somebody a link error. Included by `wintab32.c` instead, exactly as
`wintab_core.h` already is.

**`sai_offsets.ini` deferred.** Offsets are a `TLC_LAYOUT` struct for now — still data rather
than scattered constants, so moving it to a file later is mechanical. Not worth the file I/O
and parser inside SAI's process until there is a second build to support.

**Testability seam.** Every memory access goes through:

```c
typedef int (*read_fn)(void *ctx, uint64_t addr, void *dst, size_t len);
```

Production: a validated `memcpy` (we're in-process). Tests: a synthetic address space built
with `malloc`. This makes the whole tile walk unit-testable with no SAI, no Wine, no tablet —
same philosophy as `wintab_core.h`.

In `timelapse_core.h` (all pure, all tested): offset-table parsing, canvas plausibility
validation, mip-level selection, tile-tree walk and stitch, dedup hash, stroke debounce.

### Safety layers

Unlike art-timelapse, a bad pointer here kills SAI and unsaved work.

- **Opt-in** — `WT_TIMELAPSE=1`, default off (same convention as `WT_NO_CLICK_DEDUP`).
- **Validate before every read** — `VirtualQuery`; require committed + readable. An external
  reader gets a harmless error on a bad pointer; in-process we get an access violation, so
  this check is doing real work.
- **~~SEH backstop~~ — not possible.** `__try`/`__except` is an MSVC extension;
  `x86_64-w64-mingw32-gcc` rejects it (verified, not assumed). The defence is therefore
  inverted: rather than catching faults we make them impossible, via the `VirtualQuery`
  validation above plus the core's plausibility guards. A vectored exception handler
  (`AddVectoredExceptionHandler`, which *does* work) latches the feature off if a fault ever
  occurs, but does not attempt to resume — recovering would mean `longjmp` out of a VEH
  (undefined) or rewriting `RIP`, and adding a fragile mechanism to guard a case validated
  reads already prevent is a bad trade. `tl: FAULT` in the log is the signal to revisit.
- **Fault latch** — on any fault or failed check: log, disable permanently, never retry.
- **Plausibility caps** — dimensions in range, `count_x * count_y` under a ceiling, tile
  pointers non-null. A wrong place must fail these, not be read as a canvas.
- **Dedicated thread** — never SAI's UI thread, never the pressure producer thread.

### Trigger

Stroke-end = pressure returns to zero past a debounce. Must respect the existing latch
behaviour in `PressureCore` (mid-stroke pressure dip), or one stroke becomes five frames.

### Cost control

Smallest mip level above target (default 1024 px), then hash to drop no-op strokes — undo,
pan and toolbar clicks produce byte-identical canvases and must never reach disk.

---

## Phase 2 — transport: file drop

DLL writes raw BGRA + small header into a frames dir in the prefix, as `.tmp` then **atomic
rename** so the consumer never sees a partial file.

Chosen over TCP for the MVP: no protocol, no connection lifecycle, no backpressure logic (the
filesystem is the buffer), survives an encoder restart, and debuggable by opening the file.
~2–3 MB per frame at 1024 px; the consumer deletes as it goes. Cap the dir, drop oldest if the
consumer stalls. TCP on 47801 is the optimisation if churn becomes real — not yet.

---

## Phase 3 — encoder — **done**

`timelapse-encoder/` builds `sai-timelapse-encoder`, shipped in the app bundle's
Resources so it is signed with the app and needs no separate Gatekeeper approval.

| File | Contents |
|---|---|
| `timelapse-encoder/EncoderCore.swift` | Pure logic: header parsing, segment rolling, resample, range. 31 tests. |
| `timelapse-encoder/main.swift` | AVFoundation + filesystem glue. |
| `tests/EncoderTests.swift` | Synthesised headers; no AVFoundation, no frames, no SAI. |

Options: `--fps` (speed), `--max-seconds` (cap length by dropping evenly spaced
frames — the better control, and what art-timelapse does), `--from`/`--to`
(trim), `--segment-frames` (roll), `--keep`, `--watch` (encode as frames appear).

Replaces the ffmpeg scaffolding in `tools/`. Roughly an order of magnitude
faster, since the old path decoded every frame to PNG first.

Frames are deleted as they are consumed unless `--keep`, so disk stays bounded
during a long session.

---

## Phase 3 — original design notes

New Swift binary `sai-timelapse-encoder`, built alongside the helper in `make-app.sh`.

Watch frames dir → `AVAssetWriter` + `AVAssetWriterInputPixelBufferAdaptor`, H.264, BGRA in
directly. PTS synthetic: `CMTime(value: frameIndex, timescale: 30)`. One captured frame = one
output frame; that *is* the timelapse compression.

**Segment rollover matters more than it looks:** an `AVAssetWriter` never given
`finishWriting()` is unplayable, so a crash loses the whole session rather than the tail. Roll
a new segment every ~500 frames. Round dimensions to even (H.264 requirement).

No new macOS permissions — reading a folder and writing to `~/Movies` needs nothing. A quiet
advantage over screen capture, which would have needed a Screen Recording grant (see the TCC
notes in `make-app.sh`).

---

## Testing

Third suite in `tests/run-tests.sh`: `tests/test_timelapse_core.c`, under ASan/UBSan like the
existing C tests. Against a synthetic address space:

- stitch a known 3×2 tile grid → exact pixel layout, including crop to `width`/`height` and
  the alpha drop;
- mip selection returns the smallest level above target;
- dedup: identical canvas → no frame;
- stroke debounce: normal stroke; mid-stroke pressure dip must **not** split; hover-only emits
  nothing; rapid taps;
- plausibility: absurd `count_x * count_y` is rejected.

For each: verify the test genuinely fails when the guard is removed, and leave a comment in the
code naming the trap it protects.

---

## Risk register

| # | Risk | Mitigation |
|---|---|---|
| 1 | The canvas cannot be found | Phase 0 gates everything; nothing is recorded unless every check passes |
| 2 | Reader crashes SAI, loses artwork | Opt-in + `VirtualQuery` + SEH + fault latch + caps |
| 3 | `GetModuleHandle(NULL)` wrong under Wine | Covered by Phase 0 |
| 4 | Tile read stalls drawing | Separate thread; mip level; dedup before write |
| 5 | A SAI update moves the canvas | The reader looks for it again by itself |
| 6 | Mixing licences with art-timelapse | None of its code is copied; this repo is GPL-3.0 too since the release after 0.3.17 |
| 7 | Disk churn | Bounded frames dir, drop oldest |

---

## Licensing

art-timelapse is **GPL-3.0**; this repo was **MIT** when this was written (it is GPL-3.0 since the release after 0.3.17). **No code was copied** — not a line.

What was taken is the *idea*: that SAI's canvas can be read out of the running process, and roughly
where to look. The architecture differs substantially — they read SAI from outside the process, we
run inside it — but the debt for the idea is real and is credited in the README.

---

## Order of work

1. Phase 0 probe → decision gate.
2. `timelapse_core.h` + tests against the synthetic address space — no SAI involved.
3. Wire into `timelapse.c`; dump one real frame; verify BGRA order and stride by eye.
4. Mip selection + dedup; confirm undo/pan produce nothing.
5. Encoder binary, standalone against synthetic frames.
6. End-to-end run; harden guards; docs + CHANGELOG.

Steps 1 and 3 hold the genuine unknowns. Everything after step 2 is testable without a tablet
or Wine.
