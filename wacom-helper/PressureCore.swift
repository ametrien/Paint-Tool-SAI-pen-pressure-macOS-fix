// PressureCore.swift — the PURE logic of the pressure helper, extracted so it
// can be unit-tested (tests/CoreTests.swift) without a tablet, permissions, or
// an event tap. PenEngine.swift keeps only the OS glue (CGEventTap, UDP).
//
// Build: this file is compiled TOGETHER with the rest of the helper:
//   swiftc -O -o wacom-pressure-helper $(bash ../tools/sources.sh helper)
//
// Everything here is deterministic input -> output. If you change behaviour
// here, add/adjust a case in tests/CoreTests.swift.

import Foundation

enum PressureCore {

    /// Hard ceiling of the wire format — must match `WTC_MAX_PRESS` in
    /// wintab-src/wintab_core.h. The ACTIVE full scale is chosen at runtime
    /// (see `maxPressure`) and is normally whatever the tablet reports.
    ///
    /// History worth keeping: hard-coding 8191 for issue #21 made stroke width
    /// visibly wobble. Two reasons, both instructive — de-duplication compared
    /// pressure for exact equality, so 1024-level quantisation had been silently
    /// filtering sensor jitter; and the tablet in question only had 4096 levels,
    /// so the extra range was upsampled noise rather than detail. Hence: follow
    /// the hardware, and filter with `pressureDeadband` rather than by accident.
    static let maxPressureCeiling = 8191

    /// What a connected HID device turned out to be.
    enum TabletKind: Equatable {
        case notATablet
        case tablet(fullScale: Int)   // it published its pressure range
        case rangeUnknown             // it IS a tablet, but won't say
    }

    /// Decide what a device is from the only two facts that distinguish them.
    ///
    /// `rangeUnknown` exists because of BLUETOOTH. Over USB a Wacom publishes a
    /// tip-pressure element and its range can simply be read. Over Bluetooth the
    /// same tablet publishes opaque vendor blobs instead — page 0xFF0D, usage
    /// 0x01, whole reports hundreds of bits wide that only Wacom's own driver
    /// decodes — and not one pressure element. Requiring that element therefore
    /// concluded "no tablet connected" about a tablet that was sitting there
    /// working, and the Pen tab said so in a warning triangle while pressure
    /// from that very tablet drove the bar underneath it.
    ///
    /// THE TRAP: a MacBook's own trackpad advertises a digitizer page too — the
    /// STANDARD one, 0x0D. Treating "has a digitizer page" as evidence promotes
    /// the trackpad to a tablet on every Mac alive. Only the VENDOR page counts
    /// on its own, which is the one thing the trackpad does not have.
    static func classifyTablet(pressureSpans: [Int], hasVendorDigitizer: Bool) -> TabletKind {
        // Ignore nonsense: some elements advertise the full 32-bit range.
        let usable = pressureSpans.filter { $0 >= 255 && $0 <= maxPressureCeiling }
        if let best = usable.max() { return .tablet(fullScale: best) }
        return hasVendorDigitizer ? .rangeUnknown : .notATablet
    }

    /// Levels offered in the setup window. 1024 is the long-standing default and
    /// stays first for a reason: it is the quietest.
    static let pressureChoices = [1023, 2047, 4095, 8191]

    /// Active full-scale pressure. Settable so the user can trade resolution
    /// against jitter; both halves of the bridge read the same stored value.
    static var maxPressure = 1023

    /// Which full scale to run at, in precedence order. Pure so the ordering is
    /// pinned by tests rather than by reading four call sites.
    ///
    /// `cached` is the point of this function (issue #27). Detection asks the
    /// hardware once, at helper startup — and a Bluetooth tablet that has idled
    /// out answers nothing at that instant, so `detected` is nil for a reason
    /// that has nothing to do with the tablet's real resolution. Falling
    /// straight through to 1023 silently cost 4x resolution on a 4096-level pen
    /// with no warning anywhere. A value the hardware gave us on a previous run
    /// is a far better guess than the generic default, so remembering the last
    /// successful answer turns a permanent degradation into, at worst, one
    /// coarse session on a brand-new install.
    ///
    /// An explicit user override still beats everything: they can see the
    /// result and we cannot.
    static func resolveMaxPressure(override: Int?, detected: Int?, cached: Int?) -> Int {
        return override ?? detected ?? cached ?? 1023
    }

    /// Bar position for a setup step whose real progress cannot be observed
    /// (issue #28). `wineboot` prints nothing parseable and takes about a
    /// minute, so there is no true percentage — but a bar frozen for a minute
    /// is read as a hang, which is the complaint this exists to answer.
    ///
    /// Approaches `to` asymptotically and **never reaches it**: only the next
    /// step moves the bar past `to`. So the bar is always moving while work is
    /// happening, yet never claims progress nobody observed. A step that
    /// overruns its estimate keeps creeping, ever more slowly, rather than
    /// sitting at 100% and lying about it.
    ///
    /// `tau = expected/2` puts it ~86% of the way at the expected duration —
    /// far enough to feel like real progress, with headroom left for overrun.
    /// The `1 - 1e-9` clamp is load-bearing, not paranoia: for a long enough
    /// elapsed time `exp(-elapsed/tau)` underflows to exactly 0, the approach
    /// term becomes exactly 1, and the bar lands on `to` — displaying a step as
    /// complete while it is still running. Caught by a test asserting the
    /// invariant, not by inspection.
    static func setupCreep(from: Double, to: Double, elapsed: Double, expected: Double) -> Double {
        let tau = max(0.5, expected / 2)
        let approach = min(1 - 1e-9, 1 - exp(-max(0, elapsed) / tau))
        return from + (to - from) * approach
    }

    static func clampPressure(_ raw: Int) -> Int { max(0, min(maxPressure, raw)) }

    /// PEN FEEL — a response curve applied to the normalised 0…1 pressure
    /// BEFORE it is scaled and sent. Three knobs:
    ///
    ///   gamma = 0  no pressure: any touch is a full-width stroke
    ///   gamma < 1  softer: a light touch already gives thick strokes
    ///   gamma = 1  linear, exactly what the tablet reports (default)
    ///   gamma > 1  firmer: you have to lean on it to get full width
    ///   floor      input at or below this sends 0 (stray grazes make no dot)
    ///   fullAt     input at or above this is a full-width stroke
    ///
    /// Applied on our side, so unlike the level count it needs no agreement with
    /// the DLL and takes effect without restarting SAI. Note this stacks with
    /// the Wacom driver's own curve and with SAI's per-brush Min Size — which is
    /// why the defaults change nothing: no surprises unless asked for.
    static var pressureGamma = 1.0
    static var feelFloor = 0.0
    static var feelFullAt = 1.0

    /// The whole mapping in one pure function, so the live plot draws EXACTLY
    /// what the pen sends (they went through one definition even when it was
    /// only a gamma; keep it that way).
    ///
    /// Order matters: the floor and full-at window is cut out FIRST and the
    /// remaining range is stretched back to 0…1, THEN gamma shapes it. The
    /// other way round, gamma would bend a range that is partly dead, and the
    /// floor would eat a different amount of the stroke for every gamma.
    ///
    /// Nonsense parameters (floor at or above fullAt, from a corrupt settings
    /// file) fall back to linear rather than divide by zero.
    static func feel(_ normalised: Double, gamma: Double, floor: Double, fullAt: Double) -> Double {
        let n = max(0, min(1, normalised))
        var x = n
        if floor > 0 || fullAt < 1 {
            guard floor < fullAt else { return n }      // corrupt: pass through
            if n <= floor { return 0 }
            x = min(1, (n - floor) / (fullAt - floor))
        }
        guard gamma != 1.0, x > 0, x < 1 else { return x }
        // A negative gamma would send MORE than full pressure (pow > 1).
        // clamped() keeps it out of the settings, but this is the last stop
        // before the wire, so it is held here too.
        return pow(x, max(0, gamma))
    }

    /// Endpoints are fixed points of the curve (0→0, 1→1 at fullAt), so a full
    /// press always stays a full press.
    static func curved(_ normalised: Double) -> Double {
        feel(normalised, gamma: pressureGamma, floor: feelFloor, fullAt: feelFullAt)
    }

    /// Minimum pressure change worth sending, in wire units.
    ///
    /// This is the piece that was missing when 8192 levels first went in: with
    /// exact-equality de-duplication, quantising to 1024 was silently filtering
    /// sensor jitter, and removing it made stroke width visibly wobble. So the
    /// deadband scales with the chosen resolution — one 1024th of full scale,
    /// i.e. the same noise rejection as the old default, at any setting. Real
    /// pressure changes still arrive at the finer resolution; only sub-threshold
    /// jitter is dropped.
    static var pressureDeadband: Int { max(1, maxPressure / 1024) }

    /// Map a global mac cursor location (top-left origin, y-down, points) to
    /// the wire format: position RELATIVE to the virtual-desktop origin,
    /// flipped to bottom-left y-up (the WinTab direction), in 8x fixed point
    /// (preserves sub-pixel precision through the integer protocol).
    static func mapToVirtual(locX: Double, locY: Double,
                             vX: Double, vY: Double, vH: Double) -> (xf: Int, yf: Int) {
        (Int((locX - vX) * 8), Int(((vY + vH) - locY) * 8))
    }

    /// Drop consecutive identical samples (also de-dups any doubled tap events).
    static func isDuplicate(p: Int, xf: Int, yf: Int,
                            lastP: Int, lastX: Int, lastY: Int) -> Bool {
        p == lastP && xf == lastX && yf == lastY
    }

    /// Should this sample be skipped? Exact duplicates always; plus, when the
    /// pen hasn't MOVED, pressure wobble smaller than the deadband.
    ///
    /// Tip transitions are never swallowed: a sample where either side is 0 is
    /// a pen-down or pen-up, and dropping one would lose a stroke boundary.
    /// Movement always passes too — position is what draws the line; only
    /// stationary pressure noise is filtered.
    static func shouldSkip(p: Int, xf: Int, yf: Int,
                           lastP: Int, lastX: Int, lastY: Int,
                           deadband: Int) -> Bool {
        if isDuplicate(p: p, xf: xf, yf: yf, lastP: lastP, lastX: lastX, lastY: lastY) { return true }
        // Redundant with the arithmetic below (abs(diff) < 1 only holds for a
        // duplicate, already returned above), kept because it states the intent
        // of a disabled deadband where a reader looks for it. Verified dead by
        // mutation: removing it reddens nothing.
        guard deadband > 1 else { return false }
        guard xf == lastX, yf == lastY else { return false }   // moved: always send
        guard p > 0, lastP > 0 else { return false }           // tip transition: always send
        return abs(p - lastP) < deadband
    }

    /// KEEPALIVE rule: while the pen hovers in range with no movement, resend
    /// the last sample at a low rate so SAI keeps thinking a pen is present
    /// (the OS arrow cursor flickered back during quiet gaps). ONLY when the
    /// last sample was pen-up/hover (pressure 0): re-sending an actual press
    /// made SAI register spurious extra clicks.
    /// - Parameters:
    ///   - penInRange: the pen is PHYSICALLY in range — a fact about the pen,
    ///     changed only by real proximity/tablet events.
    ///   - secondsSinceMouseUse: how long since a plain mouse/trackpad event.
    ///
    /// The pen-in-range flag used to be cleared by any mouse event, conflating
    /// "the pen is here" with "the pen is what you're using". That mattered
    /// because clicking Launch with the trackpad cleared it, and a pen already
    /// resting on the tablet fires no *new* proximity event — proximity only
    /// reports transitions. So nothing told SAI a pen existed and the macOS
    /// arrow sat over SAI's brush cursor (issue #20).
    ///
    /// Splitting them keeps both behaviours: the keepalive follows the pen, and
    /// a mouse-idle grace period still stops hover packets while the mouse is
    /// actually in use — which is what lets SAI paint with the mouse at all.
    static func keepAliveShouldResend(penInRange: Bool, lastPressure: Int,
                                      secondsSinceLastSend: Double,
                                      secondsSinceMouseUse: Double,
                                      mouseIdleGrace: Double = 1.0) -> Bool {
        penInRange
            && lastPressure == 0
            && secondsSinceLastSend > 0.05
            && secondsSinceMouseUse > mouseIdleGrace
    }

    /// PEN-UP LATCH (pen tap = double click bug): a light tap, or lifting away
    /// but staying near the surface, can make the tablet's pressure dip through
    /// zero and back — one physical touch reported as TWO (field log: DOWN/UP
    /// then DOWN again at the same spot 72 ms later). So a pen-up is not sent
    /// immediately: it is held for `latch` seconds, and if pressure returns
    /// within that window CLOSE to where the pen went up, the dip is absorbed
    /// and the touch continues as one. Returns true when the returning press is
    /// that same touch (bounce), false when it is a genuine new touch.
    /// Coordinates are in the 8x fixed-point wire format; `radiusF` 48 = 6 pt (field-log bounces re-touch within ~2 pt).
    /// Human double-taps run slower than `latch`, so they still pass.
    static func upLatchAbsorbs(secondsSincePenUp: Double, xf: Int, yf: Int,
                               upX: Int, upY: Int,
                               latch: Double = 0.15, radiusF: Int = 48) -> Bool {
        secondsSincePenUp < latch && abs(xf - upX) <= radiusF && abs(yf - upY) <= radiusF
    }

    // ---- STROKE-START DIAGNOSIS: when was each sample made, and when sent ----
    //
    // Each datagram to the DLL ends with three extra numbers so the DLL's
    // stroke-start trace (wtc_st_* in wintab_core.h) can say WHERE a late
    // sample lost its time: `ev` when macOS stamped the pen event, `tx` when
    // we sent it, both in microseconds, and `n`, how many pen samples have
    // reached emit() so far. `ev` late = the tablet, its radio or its driver.
    // `ev` on time but `tx` late = this app. Both on time but late in the DLL
    // = Wine. A jump in `n` larger than the jump in seq = samples our own
    // rules dropped (dedup, deadband, the pen-up latch, the menu strip).
    //
    // All three are sent modulo 2^31 so they fit the DLL's 32-bit sscanf on
    // Windows, where `long` is 32 bits. The DLL only ever subtracts two of
    // them a few milliseconds apart, modulo 2^31 again, so the wrap (every
    // 35 minutes for the times) is harmless.
    //
    // A DLL from before this reads the first six fields and ignores the rest.
    static let wireMask = 0x7FFF_FFFF

    // CONTROL LINES on the same port (wtc_parse_control in wintab_core.h says
    // why): a pinch and a wake request used to reach the DLL only through two
    // files it had to keep opening. A sample line starts with a digit, a
    // control line with a letter and a space, so neither is taken for the other.

    /// "Z <steps>": zoom by this many steps now. A change, not a running
    /// total. nil for no change. More than 64 either way is sent as 64, the
    /// most the DLL accepts in one line.
    static let zoomMaxSteps = 64
    static func zoomLine(steps: Int) -> String? {
        guard steps != 0 else { return nil }
        return "Z \(max(-zoomMaxSteps, min(zoomMaxSteps, steps)))"   // en-only
    }

    /// What one wake request is called, in the datagram and in wt_wake.txt
    /// alike, so the DLL knows them for the same request. `run` is different
    /// for every start of the app. THE TRAP: a bare counter starts again at 1
    /// when the app restarts while SAI stays open, the DLL has seen "1"
    /// before, and that wake is silently skipped.
    static func wakeToken(run: Int, seq: Int) -> String { "r\(run)n\(seq)" }

    /// "K <token>": wake request. The token is letters and digits only, at
    /// most 31 of them (the DLL's limit); anything else gives nil.
    static func wakeLine(token: String) -> String? {
        guard !token.isEmpty, token.utf8.count <= 31,
              token.utf8.allSatisfy({ ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) })
        else { return nil }
        return "K \(token)"
    }

    //
    // The tenth field says whether `ev` is a real event time (1) or not (0):
    // nil here, sent as 0 with a 0 in the ev place. See eventStampUs for why
    // an unknown time is never sent as if it were known.
    static func wireLine(seq: Int, p: Int, xf: Int, yf: Int, wf: Int, hf: Int,
                         evUs: Int?, txUs: Int, n: Int) -> String {
        "\(seq) \(p) \(xf) \(yf) \(wf) \(hf) \((evUs ?? 0) & wireMask) \(txUs & wireMask) \(n & wireMask) \(evUs == nil ? 0 : 1)"
    }

    /// A pen event's own time in microseconds, or nil when its stamp cannot
    /// be used.
    ///
    /// Apple documents CGEvent.timestamp as "roughly, nanoseconds since
    /// startup". On Apple silicon one mach tick is 125/3 ns, and whether the
    /// stamp is in ticks or in nanoseconds is not something to take on trust:
    /// a wrong guess stretches or shrinks every interval 41.7x. So the stamp is
    /// tried as both, and the reading that lands on a RECENT moment wins: an
    /// event in the tap is at most moments old.
    ///
    /// THE TRAP, and why this is asked for EVERY event rather than decided
    /// once: the first version looked at one event, took whichever clock was
    /// nearer, and trusted every stamp after that. In the field run of
    /// 2026-11-14 the stamps then came out the same on every sample, and the
    /// day before the same Mac had been judged "ticks", that day
    /// "nanoseconds": the stamps were not near "now" on either clock. A stamp
    /// like that must come back as nil ("unknown"), because a made-up time
    /// reads in the DLL's trace as "the tablet delivered on time", which
    /// blames this app for delays that may be the tablet's.
    ///
    /// THE SECOND TRAP: there are three units, not two. The same session of
    /// 2026-11-14 logged a gesture event (type 29) stamped in nanoseconds, a
    /// mouse move (type 5) in ticks and a tablet proximity event (type 24) in
    /// MICROSECONDS: raw=146508753911 against nowNs=146508754168958, 0.26 ms
    /// old. Tried only as nanoseconds or ticks it was "unusable", so pen
    /// events carried no time. Microseconds are now the third reading.
    ///
    /// Nanoseconds are tried first, so a 1/1 timebase (where both readings
    /// agree) is simply nanoseconds. The three readings are 1000x and 41.7x
    /// apart, so outside the first seconds after startup at most one of them
    /// can land within eventStampMaxAgeUs of now.
    static let eventStampMaxAgeUs = 2_000_000     // older than this is not "this event"
    static let eventStampAheadUs  = 5_000         // clock reads are not simultaneous

    enum StampUnit { case nanoseconds, ticks, microseconds }

    static func eventStampUs(stamp: UInt64, nowNs: UInt64, numer: UInt32, denom: UInt32)
        -> (us: Int, unit: StampUnit)? {
        guard stamp != 0 else { return nil }      // an event that was never stamped
        let nowUs = Int(truncatingIfNeeded: nowNs / 1000)
        func recent(_ us: Int) -> Bool {
            us <= nowUs + eventStampAheadUs && nowUs - us <= eventStampMaxAgeUs
        }
        let asNs = eventStampUs(stamp, isTicks: false, numer: numer, denom: denom)
        if recent(asNs) { return (asNs, .nanoseconds) }
        let asTicks = eventStampUs(stamp, isTicks: true, numer: numer, denom: denom)
        if recent(asTicks) { return (asTicks, .ticks) }
        let asUs = Int(truncatingIfNeeded: stamp)
        if recent(asUs) { return (asUs, .microseconds) }
        return nil
    }

    /// An event stamp in microseconds, given which clock it is in.
    static func eventStampUs(_ stamp: UInt64, isTicks: Bool, numer: UInt32, denom: UInt32) -> Int {
        guard isTicks, denom != 0 else { return Int(truncatingIfNeeded: stamp / 1000) }
        // Whole part and remainder separately, so the multiply cannot overflow
        // for any uptime (the plain `stamp * numer / denom` would only after
        // centuries on today's timebases, but a timebase is not ours to assume).
        let d = UInt64(denom), n = UInt64(numer)
        let ns = (stamp / d) &* n &+ (stamp % d) * n / d
        return Int(truncatingIfNeeded: ns / 1000)
    }

    /// Union of all display bounds = the full virtual desktop, in the global
    /// top-left-origin space CGEvent.location uses. The pen position is
    /// reported within THIS combined space so a 2nd monitor maps correctly
    /// instead of producing a doubled cursor.
    static func virtualUnion(of rects: [(x: Double, y: Double, w: Double, h: Double)])
        -> (x: Double, y: Double, w: Double, h: Double)? {
        guard !rects.isEmpty else { return nil }
        var minX = Double.greatestFiniteMagnitude, minY = Double.greatestFiniteMagnitude
        var maxX = -Double.greatestFiniteMagnitude, maxY = -Double.greatestFiniteMagnitude
        for r in rects {
            minX = min(minX, r.x); minY = min(minY, r.y)
            maxX = max(maxX, r.x + r.w); maxY = max(maxY, r.y + r.h)
        }
        return (minX, minY, maxX - minX, maxY - minY)
    }
}
