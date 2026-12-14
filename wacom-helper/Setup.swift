// Setup.swift — installing, repairing, updating and removing the Wine prefix
// that SAI runs in.
//
// Moved out of main.swift unchanged. This is where the app does its heaviest and
// least reversible work: it deletes the prefix, copies SAI into it, and can take
// the whole installation away again. The licence rescue that wraps the deletion
// lives in Licence.swift, and the two are meant to be read together.
//
// updateSAIFromFolder is covered by tests/run-tests.sh against a throwaway
// prefix. performSetup itself is not: it needs a real wineboot, so it is on the
// manual checklist in TESTING.md.

import AppKit
import Foundation

/// Which of the two locations actually hold a certificate right now. Shown in
/// the UI because "it says installed but SAI won't save" is impossible to debug
/// blind — seeing the real paths makes a half-install obvious at a glance.
enum SetupMode {
    case ensure     // install only if nothing usable is there (or the source changed)
    case repair     // re-copy SAI + the bridge over the existing prefix; keep licence
    case rebuild    // delete the whole prefix and build it from scratch; restore licence
}
/// Install the pressure bridge (our DLL + the registry overrides) into the prefix.
/// Split out so repair can redo it without touching SAI itself.
/// Stop everything Wine is running for OUR prefix, and wait until it is really
/// gone. Call before anything that deletes or rebuilds the prefix (issue #28).
///
/// `wineserver` is a per-prefix daemon that outlives both SAI and this app.
/// Deleting a prefix while its server is still alive leaves the daemon running
/// against files that no longer exist, and a later `wine` can attach to that
/// stale server instead of starting cleanly — a documented time-sink here: it
/// silently invalidated an entire Wine-version test in one session.
///
/// `-k` terminates the server, `-w` blocks until it has actually exited. Using
/// wineserver's own wait beats sleeping and hoping, because no fixed delay is
/// both short enough to feel instant and long enough to always be right.
///
/// The wait is still bounded: a wedged daemon must not freeze the uninstall
/// dialog. Returning false and carrying on is the better failure — the caller
/// is about to delete the prefix anyway, and a beachball with no explanation is
/// worse than a rare unclean stop.
@discardableResult
func stopWineForPrefix(_ wine: String, timeout: Double = 10) -> Bool {
    let ws = ((wine as NSString).deletingLastPathComponent as NSString)
        .appendingPathComponent("wineserver")
    guard FileManager.default.isExecutableFile(atPath: ws) else { return false }
    let env = ["WINEPREFIX": appPrefix, "WINEDEBUG": "-all"]
    _ = runProc(ws, ["-k"], env: env)                    // terminate it
    let p = runProc(ws, ["-w"], env: env, wait: false)   // …and wait for it to be gone
    let deadline = Date().addingTimeInterval(timeout)
    while p.isRunning && Date() < deadline { usleep(50_000) }
    if p.isRunning { p.terminate(); return false }
    return true
}
/// Install both halves of the bridge into the prefix: our DLL, and the registry
/// override that decides whether Wine ever loads it.
///
/// Returns false when the prefix comes out of here WITHOUT a working bridge, so
/// the caller can say so while the user is still standing in front of it.
///
/// It used to return nothing and check nothing. The `reg add` went out through
/// `try? p.run()`: exit status unread, value never verified, not a line in any
/// log. A write that failed was therefore undetectable by construction — and
/// permanent, because performSetup(.ensure) returns early on every later launch
/// once sai2.exe exists, so nothing revisited it. #29 was a prefix in exactly
/// that state, and #34 is this. The override now goes through the SAME verified
/// path the launch and the Repair button use, rather than a second, unchecked
/// copy of the same command.
@discardableResult
func installBridge(_ wine: String) -> Bool {
    var dllOK = true
    if let res = Bundle.main.resourcePath, FileManager.default.fileExists(atPath: "\(res)/wintab32.dll") {
        let sys = "\(appPrefix)/drive_c/windows/system32"
        try? FileManager.default.createDirectory(atPath: sys, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(atPath: bridgeDLLPath())
        try? FileManager.default.copyItem(atPath: "\(res)/wintab32.dll", toPath: bridgeDLLPath())
        dllOK = bridgeDLLMatchesApp()
        if !dllOK { wlog("bridge: copying wintab32.dll into the prefix FAILED") }
    }
    ensureBridgeOverride(wine)          // verifies through wine, and logs either way
    let overrideOK = bridgeOverrideInstalled()
    wlog("bridge: installed — dll=\(dllOK) override=\(overrideOK)")
    return dllOK && overrideOK
}
// ---- the half of the bridge that lives in the Wine registry ---------------
// Installing our wintab32.dll is only half the job: Wine prefers its OWN
// built-in one unless the prefix says otherwise, so without the DllOverrides
// key the file we so carefully keep up to date is never loaded at all. SAI then
// draws from the plain mouse — strokes appear, pressure is flat, and every
// check the app used to make still passed (#29).
//
// The key was written once, by installBridge(), and nothing looked at it again.
// A prefix that never got it — built by a version older than the marker, or
// left behind by a reset that failed to finish — could not be healed by any
// number of relaunches, because performSetup(.ensure) returns early whenever
// sai2.exe is present. So it is checked on every launch now, and repaired in
// place. Checking is free (user.reg is a text file); repairing costs one wine
// call, and only when something is actually wrong.

/// Where Wine keeps HKEY_CURRENT_USER for this prefix.
func userRegPath() -> String { "\(appPrefix)/user.reg" }

/// Read user.reg as text. Wine writes it UTF-8, but an old prefix can carry
/// bytes that aren't valid UTF-8; latin-1 never fails, and a mis-decoded stray
/// byte elsewhere in the file cannot change the answer we're looking for.
func readUserReg() -> String? {
    if let s = try? String(contentsOfFile: userRegPath(), encoding: .utf8) { return s }
    return try? String(contentsOfFile: userRegPath(), encoding: .isoLatin1)
}

/// Set when we repair the override and verify it through wine. Consulted until
/// user.reg catches up, which can take the whole of an SAI session.
var g_overrideRepairedAt: Date?

/// What user.reg says about wintab32, remembered until the file changes.
///
/// The setup window asks this five times a second through
/// bridgeOverrideInstalled(), and each time meant reading and searching the
/// whole registry file on the thread the pen is read on (RefreshCache.swift).
/// The answer is as fresh as before: a changed file is read again.
let g_userRegOverride = FileStampCache<String?>()
func userRegOverrideValue() -> String? {
    g_userRegOverride.value(for: userRegPath()) {
        readUserReg().flatMap { BridgeCheck.overrideValue(inUserReg: $0) }
    }
}

/// Is this prefix set to load OUR wintab32 rather than Wine's built-in one?
func bridgeOverrideInstalled() -> Bool {
    if BridgeCheck.overrideIsNative(userRegOverrideValue()) { return true }
    // The file lags a repair: wineserver rewrites user.reg only when it exits,
    // so between repairing and that moment the file still names the value we
    // replaced — and while SAI is up, wineserver never exits, so it names it
    // for the entire session. Reading it alone made the app go on accusing a
    // prefix it had just fixed, in the setup row, in Copy diagnostics and in
    // the Repair button's own answer. A repair we verified through wine
    // therefore stands in for the file until the file agrees.
    if let t = g_overrideRepairedAt, Date().timeIntervalSince(t) < 3600 { return true }
    return false
}

/// Put the override back if it is missing or points at the built-in DLL.
///
/// Written through `wine reg add`, never by editing user.reg ourselves: the
/// wineserver holds the registry in memory and rewrites the file when it exits,
/// so a hand-edit made while anything is running is silently reverted. Must
/// therefore happen BEFORE SAI starts — which is where it is called from.
///
/// Returns true when it actually repaired something (so callers can say so).
@discardableResult
func ensureBridgeOverride(_ wine: String?) -> Bool {
    if bridgeOverrideInstalled() { return false }
    guard let w = wine else {
        wlog("bridge: DLL override missing and no Wine to repair it with")
        return false
    }
    wlog("bridge: DllOverrides wintab32 missing or not native, repairing")
    runProc(w, ["reg", "add", "HKCU\\Software\\Wine\\DllOverrides", "/v", "wintab32",   // en-only: the registry
                "/t", "REG_SZ", "/d", "native,builtin", "/f"],   // en-only: the registry
            env: ["WINEPREFIX": appPrefix, "WINEDEBUG": "-all"])
    // Verified through wine, NOT by re-reading user.reg — see bridgeOverrideViaWine.
    let ok = BridgeCheck.overrideIsNative(bridgeOverrideViaWine(w))
    if ok { g_overrideRepairedAt = Date() }
    wlog("bridge: override after repair = \(ok ? "native,builtin" : "STILL MISSING")")   // en-only: the registry
    return ok
}

/// The override as WINESERVER holds it, rather than as user.reg spells it.
///
/// `wine reg add` writes into the registry wineserver keeps in MEMORY; the file
/// on disk only catches up when wineserver exits — measured at ~5s after the
/// last client quits on this machine, and not at all while SAI is up. So a
/// repair that verified itself by re-reading user.reg read back the very value
/// it had just replaced, and called a successful repair a failure: the Repair
/// button answered "Couldn't repair the bridge" and the log said
/// "override after repair = STILL MISSING", both while the key was, seconds
/// later, correct on disk. `reg query` asks the same in-memory registry the
/// write went to, so it answers about what SAI would actually load next.
///
/// Costs a wine spawn, so it is only used to check a write we just made;
/// bridgeOverrideInstalled() keeps reading the file, which is accurate whenever
/// nothing is mid-flight and free enough to call from a UI refresh.
func bridgeOverrideViaWine(_ wine: String) -> String? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: wine)
    p.arguments = ["reg", "query", "HKCU\\Software\\Wine\\DllOverrides", "/v", "wintab32"]   // en-only: the registry
    var e = ProcessInfo.processInfo.environment
    e["WINEPREFIX"] = appPrefix; e["WINEDEBUG"] = "-all"
    p.environment = e
    let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
    guard (try? p.run()) != nil else { return nil }
    // Drain before waiting: reg's output is small, but waiting first on a full
    // pipe is the classic way to deadlock a Process.
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0, let text = String(data: data, encoding: .utf8) else { return nil }
    return BridgeCheck.overrideValue(inRegQuery: text)
}

/// What pressing Repair on the bridge row comes to. Kept apart from the button
/// so the self-test can run exactly these steps against a throwaway prefix
/// (tests/run-tests.sh, "A Mac where Wine cannot start").
enum BridgeRepairOutcome: Equatable {
    /// Nothing can be written: Wine does not start on this Mac.
    case wineCannotStart(WineStartProblem)
    /// Wine starts, and the bridge is still not right afterwards.
    case failed
    case alreadyComplete
    case fixed(overrideRepaired: Bool)
}

/// Blocks while Wine works (up to three starts of it, and the first start in a
/// prefix that never had Wine in it builds the prefix, about a minute), so
/// never on the main thread.
func bridgeRepairWork(_ wine: String) -> BridgeRepairOutcome {
    let wasComplete = bridgeInstalledOK()
    syncBridgeDLL()                      // a file copy: works with or without Wine
    // The registry half needs Wine to run. Asked first, because "Couldn't
    // repair the bridge" with no reason is where a user gave up (YouTube,
    // 2026-11-17): the reason was a Wine that could not start at all.
    if let p = checkWineStarts(wine).problem { return .wineCannotStart(p) }
    let overrideRepaired = ensureBridgeOverride(wine)
    guard bridgeInstalledOK() else { return .failed }
    return wasComplete ? .alreadyComplete : .fixed(overrideRepaired: overrideRepaired)
}

/// What Repair says afterwards. (The window shows wineCannotStart as a dialog
/// with the button that fixes it; this text is the plain version.)
func bridgeRepairMessage(_ o: BridgeRepairOutcome) -> String {
    switch o {
    case .wineCannotStart(let p):
        return WineStartCore.advice(p, button: false)
    case .failed:
        return L("Couldn't repair the bridge.\n\nTry Reinstall… → Repair, which rebuilds this part of the prefix from scratch.")
    case .alreadyComplete:
        return L("The bridge was already complete. Nothing needed fixing.\n\nIf pressure still doesn't reach SAI, try Test pen in the Pen tab.")
    case .fixed(let overrideRepaired):
        return L("Fixed.") + "\n\n" + (overrideRepaired ? L("Wine had been loading its own wintab32; it now loads ours.") + " " : "")
            + L("Restart SAI for this to take effect.")
    }
}

/// What Launch does before SAI starts. Kept apart from the button so the
/// self-test runs exactly these steps (tests/run-tests.sh, "A Mac where Wine
/// cannot start").
enum LaunchPrep: Equatable {
    case wineCannotStart(WineStartProblem)
    case setupFailed
    case ready
}

/// Blocks while Wine works, so never on the main thread.
func launchPrepare(_ sai: String, _ wine: String) -> LaunchPrep {
    // Before anything that needs Wine: does it start? An Intel Wine on an
    // Apple chip without Rosetta does not, and everything below used to fail
    // without a word, then send the window to the Dock as if SAI were
    // running. Free when the window already checked this Wine.
    if let p = checkWineStarts(wine).problem { return .wineCannotStart(p) }
    // An app update ships a new helper AND a new DLL, but the DLL only
    // reaches the prefix if setup runs. Heal it here so the two halves can
    // never drift apart (issue #21).
    ensureBridgeUpToDate(wine)
    // ...and the half of it that lives in the registry. Without this key Wine
    // loads its OWN wintab32 and every line above is wasted work: a prefix in
    // that state used to stay in it forever (#29).
    ensureBridgeOverride(wine)
    return ensureSetup(sai, wine) ? .ready : .setupFailed
}

/// Where our DLL has to end up for Wine to find it.
func bridgeDLLPath() -> String { "\(appPrefix)/drive_c/windows/system32/wintab32.dll" }

/// Is the DLL in the prefix byte-identical to the one shipped in this app?
/// True in dev mode (running outside a bundle), where there is nothing to
/// compare against and a red row would be noise.
func bridgeDLLMatchesApp() -> Bool {
    guard let res = Bundle.main.resourcePath,
          let shipped = FileManager.default.contents(atPath: "\(res)/wintab32.dll") else { return true }
    return FileManager.default.contents(atPath: bridgeDLLPath()) == shipped
}

/// Which of the two kinds of DLL difference the prefix has: an older/foreign
/// file, or a newer one left by another build of this app. Reported, never
/// acted on — Repair does the same thing either way, the row just stops
/// calling a two-copies-installed setup a broken bridge.
func bridgeDLLSkew() -> BridgeCheck.DLLSkew {
    guard let res = Bundle.main.resourcePath else { return .matches }   // dev mode
    let shipped = "\(res)/wintab32.dll"
    let fm = FileManager.default
    guard fm.contents(atPath: shipped) != nil else { return .matches }
    func mtime(_ path: String) -> Date? {
        (try? fm.attributesOfItem(atPath: path)[.modificationDate]) as? Date
    }
    return BridgeCheck.dllSkew(identical: bridgeDLLMatchesApp(),
                               prefixDate: mtime(bridgeDLLPath()),
                               shippedDate: mtime(shipped))
}

/// What the DLL reports from inside SAI, and how many seconds ago it said so.
/// (nil, nil) means the file has never appeared — SAI has not loaded us.
func bridgeStatus() -> (BridgeCheck.Status?, Double?) {
    let path = "\(appPrefix)/drive_c/wt_status.txt"
    guard let text = try? String(contentsOfFile: path, encoding: .utf8),
          let st = BridgeCheck.parseStatus(text) else { return (nil, nil) }
    let mod = (try? FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date) ?? nil
    return (st, mod.map { Date().timeIntervalSince($0) })
}

/// SAI's own name for the build in the prefix, e.g. "PaintTool SAI Ver.2 (64bit)
/// Alpha.2026.10.19". Read from sai2.exe, about 5 MB, so it is kept until the
/// file's size or date changes (a SAI update). nil when it cannot be read.
private var g_saiNameCache: (key: String, name: String?)?
func prefixSAIName() -> String? {
    let attrs = try? FileManager.default.attributesOfItem(atPath: prefixSAIExe)
    guard let size = attrs?[.size] as? Int, let date = attrs?[.modificationDate] as? Date else { return nil }
    let key = "\(size)-\(date.timeIntervalSince1970)"
    if let c = g_saiNameCache, c.key == key { return c.name }
    let name = (try? Data(contentsOf: URL(fileURLWithPath: prefixSAIExe), options: .mappedIfSafe))
        .flatMap { BridgeCheck.saiVersionName(exeData: $0) }
    g_saiNameCache = (key, name)
    return name
}

/// The bridge probe shipped in the bundle. nil in dev mode (running outside a
/// .app), where there is nothing to run and the button says so.
func bridgeProbePath() -> String? {
    guard let res = Bundle.main.resourcePath else { return nil }
    let p = "\(res)/wtprobe.exe"
    return FileManager.default.fileExists(atPath: p) ? p : nil
}

/// Run wtprobe.exe under Wine and read back what the far side actually did.
///
/// This is the half the app could never see. Everything else it checks lives on
/// the mac side; the probe is a real Windows process that loads wintab32.dll
/// through the SAME registry override SAI's load goes through, so a prefix in
/// the #29 state answers here exactly as it answers SAI — with SAI closed and
/// nothing drawn.
///
/// Blocks for `seconds` while it listens. Call it off the main thread.
func runBridgeProbe(_ wine: String, seconds: Int = 5) -> BridgeCheck.Probe? {
    guard let exe = bridgeProbePath() else { return nil }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: wine)
    p.arguments = [exe, "\(seconds)"]
    var e = ProcessInfo.processInfo.environment
    e["WINEPREFIX"] = appPrefix; e["WINEDEBUG"] = "-all"
    p.environment = e
    let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
    guard (try? p.run()) != nil else { return nil }
    // Drain before waiting — see bridgeOverrideViaWine.
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    // A non-zero exit is NOT a failure to report as such: the probe exits 5
    // when it could not open a context, which is a finding, not an error. The
    // output decides; parseProbe returns nil when there is no output to read.
    return String(data: data, encoding: .utf8).flatMap { BridgeCheck.parseProbe($0) }
}

/// Stop every Test pen probe still running. Returns how many there were.
///
/// Called before SAI starts, before a new pen test, and on every way out of
/// the app (stopChildrenBeforeExit). A probe that outlives
/// its test holds the pen port, so SAI cannot (see BridgeCheck section 4).
/// The DLL now retries the port every second, so SAI would get it back once
/// the probe ends anyway, but a probe can live for an hour. Waits, up to
/// `seconds`, until they are really gone, so SAI's DLL does not load while one
/// is still letting go of the port.
///
/// SIGTERM first, SIGKILL for any still there: a probe holds nothing worth a
/// graceful exit, and the wine loader does not always pass a SIGTERM on to
/// the Windows process behind it (see BridgeProbeStream.stop).
@discardableResult
func stopStrayProbes(waitUpTo seconds: Double = 1.5) -> Int {
    let (found, left) = ChildCleanup.stop(find: BridgeCheck.strayProbePIDs, waitUpTo: seconds)
    if found.isEmpty { return 0 }
    if left.isEmpty {
        wlog("probe: stopped \(found.count) leftover Test pen probe(s) \(found) so SAI gets the pen port")
    } else {
        wlog("probe: \(left.count) leftover probe(s) would not stop: \(left); SAI's DLL keeps retrying the pen port")
    }
    return found.count
}

/// A probe kept running ALONGSIDE the pen test, so both halves of the bridge
/// can be watched at the same moment.
///
/// One-shot answers were not enough: the question people actually have is
/// "I can see it being sent — is it being received?", and two numbers taken a
/// minute apart do not answer it. With this the Pen tab shows the value going
/// out and the value arriving inside Wine side by side, from the same stroke.
final class BridgeProbeStream {
    private var proc: Process?
    private var tail = ""            // partial line left over from the last read
    private var header = ""          // the key-per-line preamble, before ticks start
    private var probe: BridgeCheck.Probe?          // the header, kept up to date by ticks
    private var lastVerdict: BridgeCheck.ProbeVerdict?
    private var wine: String?
    private var seconds = 3600
    private var wanted = false                     // start() called, stop() not yet

    /// Both are called on the main queue.
    var onTick: ((BridgeCheck.Tick) -> Void)?
    var onVerdict: ((BridgeCheck.ProbeVerdict, BridgeCheck.Probe?) -> Void)?

    func start(_ wine: String, seconds: Int = 3600) {
        stop()
        // One left by an earlier app would hold the pen port, and this test's
        // received bar would show nothing while the pen worked.
        stopStrayProbes()
        self.wine = wine
        self.seconds = seconds
        wanted = true
        launch()
    }

    /// Start one probe process. Called again by relaunchIfWanted() whenever the
    /// last one ended, which is how a Repair reaches a test that is ALREADY
    /// running: a probe against a broken prefix exits in under a second (there
    /// is no context to open), so without retrying, the received bar reads
    /// "starting…" until the whole app is restarted — which is exactly what it
    /// did after the first successful Repair.
    private func launch() {
        guard let wine = wine else { return }
        let seconds = self.seconds
        guard let exe = bridgeProbePath() else { report(.didNotRun, nil); return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: wine)
        p.arguments = [exe, "\(seconds)"]
        var e = ProcessInfo.processInfo.environment
        e["WINEPREFIX"] = appPrefix; e["WINEDEBUG"] = "-all"
        p.environment = e
        let out = Pipe(); p.standardOutput = out
        // stderr goes nowhere rather than into a pipe nobody drains: this
        // process can live for the whole of a pen test, and a full stderr pipe
        // would block wine mid-write with no sign of why.
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { report(.didNotRun, nil); return }
        proc = p

        // A dedicated reader rather than readabilityHandler: the handler never
        // fired here at all — the probe streamed perfectly into a shell pipe
        // while the second bar sat at "starting…" — and a blocking read on a
        // thread of our own is both simpler and something we can reason about.
        let fh = out.fileHandleForReading
        Thread.detachNewThread { [weak self] in
            while true {
                let data = fh.availableData          // blocks until there is some
                if data.isEmpty { break }            // EOF: the probe has gone
                guard let self = self else { return }
                if let chunk = String(data: data, encoding: .utf8) { self.consume(chunk) }
            }
            // Reaching EOF without a tick is itself the answer — no context,
            // or Wine's own DLL — and it is the most important one there is.
            self?.flushVerdict()
            self?.relaunchIfWanted()
        }
    }

    private func consume(_ chunk: String) {
        tail += chunk
        for line in BridgeCheck.takeLines(&tail) {
            if let t = BridgeCheck.parseTick(line) {
                // The first tick ends the preamble; every tick after it keeps
                // the counters current, so the sentence tracks the bars instead
                // of freezing at what was true before the pen was touched.
                sealHeader()
                probe = BridgeCheck.merging(probe, t)
                publishVerdict()
                DispatchQueue.main.async { self.onTick?(t) }
            } else {
                header += line + "\n"
            }
        }
    }

    /// Try again shortly, so long as the test is still running. Slow enough
    /// that a permanently broken prefix is not a spin loop, quick enough that
    /// pressing Repair feels like it worked.
    private func relaunchIfWanted() {
        guard wanted else { return }
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self = self, self.wanted else { return }
            self.tail = ""; self.header = ""; self.probe = nil; self.lastVerdict = nil
            self.launch()
        }
    }

    private func sealHeader() {
        guard probe == nil else { return }
        probe = BridgeCheck.parseProbe(header)
    }

    /// Only on a CHANGE: this is reached ten times a second.
    private func publishVerdict() {
        let v = BridgeCheck.probeVerdict(probe)
        guard v != lastVerdict else { return }
        lastVerdict = v
        report(v, probe)
    }

    private func flushVerdict() {
        sealHeader()
        publishVerdict()
    }

    private func report(_ v: BridgeCheck.ProbeVerdict, _ p: BridgeCheck.Probe?) {
        DispatchQueue.main.async { self.onVerdict?(v, p) }
    }

    func stop() {
        wanted = false
        if let p = proc {
            p.terminationHandler = nil
            // Closing our end first is what actually stops it: the probe exits
            // when a tick cannot be written. terminate() alone leaves it
            // running, because the signal goes to the wine loader and does not
            // reliably reach the Windows process behind it — which is how four
            // stray probes came to be running at once.
            try? (p.standardOutput as? Pipe)?.fileHandleForReading.close()
            if p.isRunning { p.terminate() }
            // ...and if it is still there a moment later, insist.
            let pid = p.processIdentifier
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                if p.isRunning { kill(pid, SIGKILL) }
            }
        }
        proc = nil
        tail = ""; header = ""; probe = nil; lastVerdict = nil
    }
}

/// Everything the app can check about the bridge without SAI running.
func bridgeInstalledOK() -> Bool { bridgeDLLMatchesApp() && bridgeOverrideInstalled() }

/// Is SAI — the one running inside OUR Wine prefix — on screen right now?
///
/// Not saiWindowIsOpen(): that matches any window whose owner name contains
/// "sai", and this app was called "SAI Pen Pressure" (a copy that updated
/// itself still is, on disk; it is Pen now). It excludes its own pid,
/// which is enough for its own callers, but not for this one — a second copy of
/// the app, or a helper binary asking the same question, sees our setup window
/// and answers yes. Here the answer decides whether to accuse the bridge of
/// never loading, so a false yes is a fabricated fault. Caught by the bridge
/// tests, which run a second binary while the app is open.
func saiRunningInWine() -> Bool {
    let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                           kCGNullWindowID) as? [[String: Any]]) ?? []
    for w in list {
        guard (w[kCGWindowLayer as String] as? Int ?? 0) == 0 else { continue }
        let owner = (w[kCGWindowOwnerName as String] as? String ?? "").lowercased()
        if owner.contains("pen pressure") { continue }   // en-only          // that's us, whoever is asking
        if owner.contains("sai2") || owner.contains("wine") { return true }
    }
    return false
}

/// One line for the setup window.
///
/// Order is the whole design here. What the DLL reports from INSIDE SAI outranks
/// anything we can check from out here: if SAI is drawing points from the pen
/// right now, a row announcing that something is broken is simply wrong (a
/// mismatched DLL file, for instance, only matters from the next launch). Our
/// own checks take over the moment that live answer is missing — and when SAI is
/// on screen with nothing to say for itself, THAT is the report from #29, and it
/// gets said in as many words.
///
/// Every line here is kept under about sixty characters: the row truncates, and
/// a warning cut off mid-sentence ("— Repair replac") is worse than a short one.
func bridgeDetailLine() -> String {
    let (st, age) = bridgeStatus()
    let live: BridgeCheck.Verdict? = (age.map { $0 <= 5 } ?? false)
        ? BridgeCheck.verdict(st, ageSeconds: age) : nil

    // Screens changed under a running SAI (#37). Above "Working": the pen does
    // work, but not with pressure on every screen, and that is the news.
    if let notice = BridgeCheck.explain(BridgeCheck.screenNotice(st, ageSeconds: age)) {
        return notice
    }
    if let v = live, v != .notLoaded {
        return BridgeCheck.explain(v, st) + (bridgeInstalledOK() ? "" : " " + L("(Repair pending.)"))
    }
    // Nothing is set up yet. The bridge is installed together with SAI on the
    // first Launch, and anything sterner reads as a fault on a machine that has
    // simply never been set up — which is exactly how it read the first time
    // this row was seen on a fresh install.
    if !saiInstalledInPrefix() { return L("Installed with SAI when you press Launch.") }
    if !FileManager.default.fileExists(atPath: bridgeDLLPath()) {
        return L("Our wintab32.dll isn't in the prefix. Press Repair.")
    }
    if !bridgeDLLMatchesApp() {
        return BridgeCheck.explainSkew(bridgeDLLSkew())
    }
    if !bridgeOverrideInstalled() {
        return L("Wine loads its own wintab32, not ours. Press Repair.")
    }
    // Our files are right, SAI is up, and the far side is silent: it never
    // loaded us. This is the sentence that would have ended #29 on day one.
    if saiRunningInWine() { return BridgeCheck.explain(.notLoaded, st) }
    return L("Ready. While SAI runs, this row shows what it gets.")
}

/// Keep the DLL inside the prefix identical to the one shipped in this app.
///
/// The helper and the DLL are a matched pair: they share `maxPressure` /
/// `WTC_MAX_PRESS` over a wire format with no version field. A new helper
/// scaling to 8191 against an old DLL that clamps at 1023 would pin every
/// stroke at full pressure — worse than the quantisation it fixes (issue #21).
///
/// Users update the app without re-running setup all the time, which would
/// leave a stale DLL in the prefix forever. So check on every launch and heal
/// it: a byte compare of a 138 KB file is far cheaper than that failure mode.
@discardableResult
func ensureBridgeUpToDate(_ wine: String?) -> Bool {
    guard let res = Bundle.main.resourcePath else { return false }
    let shipped = "\(res)/wintab32.dll"
    let sys = "\(appPrefix)/drive_c/windows/system32"
    let installed = "\(sys)/wintab32.dll"
    guard let want = FileManager.default.contents(atPath: shipped) else { return false }
    if FileManager.default.contents(atPath: installed) == want { return false }   // already current
    wlog("bridge: installed wintab32.dll differs from the shipped one, updating")
    try? FileManager.default.createDirectory(atPath: sys, withIntermediateDirectories: true)
    try? FileManager.default.removeItem(atPath: installed)
    guard (try? FileManager.default.copyItem(atPath: shipped, toPath: installed)) != nil else { return false }
    if let w = wine {                        // re-assert the override, harmless if already set
        runProc(w, ["reg", "add", "HKCU\\Software\\Wine\\DllOverrides", "/v", "wintab32",   // en-only: the registry
                    "/t", "REG_SZ", "/d", "native,builtin", "/f"],   // en-only: the registry
                env: ["WINEPREFIX": appPrefix, "WINEDEBUG": "-all"])
    }
    return true
}
@discardableResult
func performSetup(_ saiSrc: String, _ wine: String, mode: SetupMode = .ensure, quiet: Bool = false,
                  progress: SetupProgress? = nil) -> Bool {
    if mode == .ensure, saiInstalledInPrefix(), !prefixIsStale() { return true }

    // Fail fast (before the ~1-minute wineboot) with a SPECIFIC message if the
    // chosen SAI folder is gone or doesn't actually contain sai2.exe — e.g. the
    // user moved/deleted it after picking it, or picked the wrong level.
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: saiSrc, isDirectory: &isDir), isDir.boolValue else {
        alertUser(L("The SAI folder you chose can't be found anymore:\n\n%@\n\nIt may have been moved, renamed, or deleted. Reopen the app and choose your SAI Ver.2 folder again.", saiSrc))
        try? FileManager.default.removeItem(atPath: appSupport() + "/config.txt")   // clear the stale path so the app re-asks
        return false
    }
    guard FileManager.default.fileExists(atPath: "\(saiSrc)/sai2.exe") else {
        alertUser(L("That folder doesn't contain sai2.exe:\n\n%@\n\nPick the folder that DIRECTLY contains sai2.exe (usually named like \"SAI Ver.2 64bit ...\").", saiSrc))
        try? FileManager.default.removeItem(atPath: appSupport() + "/config.txt")
        return false
    }

    // Wine has to START, not just be there. On an Apple chip without Rosetta
    // the Intel Wine cannot, and going on built half a prefix: SAI and our DLL
    // copied (plain files), no registry (that takes Wine), the bridge row red,
    // Repair useless, and not a word about why (WineStartCore.swift). Checked
    // before anything is touched, so a Mac where Wine cannot run is left as it
    // was, and Launch after installing Rosetta does the whole setup properly.
    if let problem = checkWineStarts(wine).problem {
        wlog("setup: stopped before it began, Wine does not start: \(problem)")
        alertUser(WineStartCore.advice(problem, button: false))
        return false
    }

    // Take any certificate in the SOURCE folder under management before we touch
    // anything. Adopting only when the user PICKS a folder (adoptSAIFolder) was
    // not enough: anyone who chose their folder in an earlier version never
    // picks again, so the stash stayed empty and a rebuild still lost the
    // licence — the fix shipped without reaching the people who needed it.
    // Doing it here covers first setup, repair and rebuild alike, and it must
    // happen BEFORE the prefix is deleted. Reading from saiSrc, which we never
    // modify, so a rebuild cannot destroy what we are about to copy.
    adoptLicenseFromSourceFolder(saiSrc)

    if !quiet {
        let what = mode == .rebuild ? L("Rebuilding the Wine prefix from scratch.")
                 : (saiInstalledInPrefix() ? L("Reinstalling SAI into the Wine prefix.")
                                           : L("Setting up SAI for the first time."))
        alertUser(what + " " + L("This takes about a minute. Wait for SAI to appear."))
    }

    let env = ["WINEPREFIX": appPrefix, "WINEDEBUG": "-all"]
    // Everything below rewrites the prefix, so nothing may still be using it —
    // including a wineserver left over from a previous session (#28).
    progress?(0.00, 0.06, L("Stopping Wine…"), 1)
    stopWineForPrefix(wine)
    if mode == .rebuild {
        // The whole point of a rebuild: nothing from the old prefix survives.
        // The licence is restored afterwards from our own stash, not from here —
        // so anything the prefix holds and the stash does not must be rescued
        // NOW. The later "keep any certificate already in there" step cannot
        // help: it guards prefixSAIDir, and the line below deletes the whole
        // prefix above it.
        adoptLicenseFromSourceFolder(prefixSAIDir)
        progress?(0.06, 0.12, L("Removing the old Wine prefix…"), 3)
        try? FileManager.default.removeItem(atPath: appPrefix)
    }
    // By far the longest step, and the one that made the window look frozen.
    progress?(0.12, 0.70, L("Preparing the Wine environment… (about a minute)"), 60)
    runProc(wine, ["wineboot", "-u"], env: env)

    // Re-copy SAI. For repair/rebuild the destination is cleared first, so files
    // deleted from the source don't linger and a broken install can't survive.
    if mode != .ensure, FileManager.default.fileExists(atPath: prefixSAIDir) {
        progress?(0.70, 0.74, L("Clearing the old SAI copy…"), 2)
        // keep any certificate that's already in there
        for f in slcFiles(in: prefixSAIDir) { installLicenseFile("\(prefixSAIDir)/\(f)") }
        try? FileManager.default.removeItem(atPath: prefixSAIDir)
    }
    try? FileManager.default.createDirectory(atPath: prefixSAIDir, withIntermediateDirectories: true)
    progress?(0.74, 0.94, L("Copying SAI into the Wine prefix…"), 12)
    runProc("/bin/cp", ["-R", "\(saiSrc)/.", prefixSAIDir])
    guard saiInstalledInPrefix() else {
        alertUser(L("Something went wrong copying SAI into the Wine prefix. Check that you have free disk space and that the SAI folder is readable, then reopen the app and try again.")); return false
    }

    progress?(0.94, 1.00, L("Installing the pressure bridge…"), 2)
    let bridgeOK = installBridge(wine)
    restoreStashedLicenses()
    setInstalledSrcPath(saiSrc)          // the prefix now matches this source
    // A bridge that didn't install is NOT a failed setup: SAI is in the prefix
    // and runs, and every later launch tries the override again. But it is the
    // difference between drawing with pressure and drawing without, so it is
    // said out loud here rather than discovered a week later in an issue (#34).
    if !bridgeOK && !quiet {
        alertUser(L("SAI is installed, but the Wine setting that makes it load the pressure driver could not be written.\n\nPressure won't work until it is. Press Repair on the \"Pressure bridge\" row in the setup window, or just press Launch, which tries again every time."))
    }
    return saiInstalledInPrefix()
}
/// What in the prefix's SAI folder is kept across a SAI update. A SAI update
/// replaces the program and puts these back.
///
///   sai2.ini    SAI's menu language and pen tablet options ([Locale],
///               [PenTablet]); the Language menu writes lang here too
///   settings/   a copy of the licence (sai-*.slc), nothing else
///   history.txt SAI's own list of changes, which comes with each build. It is
///               not the user's: keeping it leaves the old build's list beside
///               the new sai2.exe (seen 2026-11-20 with 10.19)
///
/// The user's brushes, textures, tool presets, swatches and window layout are
/// NOT in this folder. SAI Ver.2 keeps them in Documents\SYSTEMAX Software
/// Development\SAIv2\settings, and the prefix's Documents
/// (drive_c/users/<name>/Documents) is Wine's link to the Mac's ~/Documents.
/// So they live in ~/Documents/SYSTEMAX Software Development/SAIv2/settings,
/// outside the prefix: Update SAI, Repair, Full rebuild, Reset and Uninstall
/// never touch them (removing the prefix removes the link, not the folder).
///
/// Licences (*.slc) are handled separately by the existing stash, because they
/// can also live outside this folder.
let saiUserFiles = ["sai2.ini", "settings", "history.txt"]
/// Swap in a newer SAI without redoing the whole install.
///
/// SAI Ver.2 is a rolling preview and gets updated often, so "replace the
/// program, keep everything of mine" is the common case. A full Reinstall would
/// do it, but it also reboots the Wine prefix and clears the SAI folder, which
/// costs a minute and loses brushes and preferences for no reason. This copies
/// the new build over the old one and puts the user's files back.
///
/// Returns nil on success, or a message describing what stopped it.
func updateSAIFromFolder(_ newSrc: String) -> String? {
    let fm = FileManager.default
    guard fm.fileExists(atPath: "\(newSrc)/sai2.exe") else {
        return L("That folder doesn't contain sai2.exe.\n\n%@\n\nPick the folder that DIRECTLY contains sai2.exe.", newSrc)
    }
    guard fm.fileExists(atPath: prefixSAIDir) else {
        return L("SAI isn't installed in the Wine prefix yet. Use Reinstall or Repair first.")
    }

    // Stash the user's files somewhere the copy cannot reach.
    let stash = NSTemporaryDirectory() + "sai-update-stash-\(UUID().uuidString)"
    try? fm.createDirectory(atPath: stash, withIntermediateDirectories: true)
    defer { try? fm.removeItem(atPath: stash) }

    var saved: [String] = []
    for name in saiUserFiles where fm.fileExists(atPath: "\(prefixSAIDir)/\(name)") {
        if (try? fm.copyItem(atPath: "\(prefixSAIDir)/\(name)", toPath: "\(stash)/\(name)")) != nil {
            saved.append(name)
        }
    }
    // Licences go through the existing stash, which also covers copies kept
    // outside this folder.
    for f in slcFiles(in: prefixSAIDir) { _ = installLicenseFile("\(prefixSAIDir)/\(f)") }

    // Clear and re-copy, so files removed in the new build do not linger. This
    // is why the user's files had to be stashed rather than merely copied over.
    try? fm.removeItem(atPath: prefixSAIDir)
    try? fm.createDirectory(atPath: prefixSAIDir, withIntermediateDirectories: true)
    runProc("/bin/cp", ["-R", "\(newSrc)/.", prefixSAIDir])
    guard saiInstalledInPrefix() else {
        return L("Copying the new SAI into the Wine prefix failed. Check free disk space and that the folder is readable.")
    }

    // Put the user's files back, overwriting anything the new build shipped
    // under the same name — their settings win over the defaults.
    for name in saved {
        try? fm.removeItem(atPath: "\(prefixSAIDir)/\(name)")
        try? fm.copyItem(atPath: "\(stash)/\(name)", toPath: "\(prefixSAIDir)/\(name)")
    }
    restoreStashedLicenses()
    setInstalledSrcPath(newSrc)
    return nil
}
