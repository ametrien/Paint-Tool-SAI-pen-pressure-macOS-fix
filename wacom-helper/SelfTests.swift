// SelfTests.swift — the command-line hooks tests/run-tests.sh drives the real
// binary through.
//
// Moved out of main.swift, where they were top-level code; the only change is
// that they now sit inside one function, which main.swift calls from the place
// they used to be. Each hook is inert without its environment variable, and
// each one EXITS when it has run: they run instead of the app, never beside it.
// That is why this file, like the top of main.swift, is left out of the test
// that forbids a bare exit() in the running app (tests/run-tests.sh, "Every
// exit from the running app ends the recording first").

import AppKit
import Foundation

/// Run a self-test hook if the environment asks for one. Returns only when it
/// asks for none.
///
/// Call it where main.swift does, after the prefix paths exist: an earlier
/// version of the first hook read prefixSAIDir before it was set and silently
/// reported "SAI isn't installed".
func runSelfTestIfAsked() {
    /// Self-test entry point for the SAI update, used by tests/run-tests.sh.
    ///
    /// This is the only code in the app that deletes a user's SAI folder and puts
    /// it back, so it is worth a real test rather than a careful reading. The test
    /// points SAI_PREFIX at a throwaway prefix, runs the update, and checks what
    /// survived. Guarded by an environment variable, so it is inert in normal use.
    ///
    /// Placement matters: top-level `let`s in main.swift initialise in file order,
    /// and an earlier version of this hook read prefixSAIDir before it existed and
    /// silently reported "SAI isn't installed".
    if let src = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UPDATE"] {
        let result = updateSAIFromFolder(src)
        print(result ?? "OK")
        exit(result == nil ? 0 : 1)
    }

    /// Self-test hook for the library: file whatever the encoder left in staging,
    /// print where each session went, and exit. Filing MOVES a session's only copy
    /// into a drawing's folder, so it is tested against a real throwaway folder
    /// rather than reasoned about — the same treatment, for the same reason, as the
    /// SAI-update hook above. Inert without the environment variable.
    /// Self-test hook: build the Timelapses tab and print what it actually laid out.
    ///
    /// This exists because the tab shipped BLANK. Every row was built, added and
    /// unhidden — and drawn at zero size, because a stack view used as a scroll
    /// view's documentView is laid out by constraints and it had been left on
    /// autoresizing translation. Nothing about the code reads as wrong; only the
    /// measured frames say so, which is exactly what this prints.
    /// Self-test hook for the bridge check (#29): print what the app would say
    /// about the prefix in SAI_PREFIX, and exit.
    ///
    /// "Is the bridge installed?" became a question with consequences — a wrong yes
    /// sends someone off re-granting permissions and reinstalling their tablet
    /// driver while the actual fault sits in one registry line — so the answer is
    /// asserted against a real throwaway prefix rather than reasoned about. Inert
    /// without the environment variable.
    /// Self-test hook for the in-app update: unpack a local zip, check whether we
    /// would accept it, and (optionally) perform the swap into a throwaway folder.
    ///
    /// The download is the only part not covered here, and it is the part that
    /// cannot quietly do the wrong thing — it either arrives or it doesn't. What can
    /// go quietly wrong is accepting a bundle we shouldn't, or swapping a broken one
    /// over a working app, so those run against real files on a real disk.
    if let zip = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UPDATE_ZIP"] {
        let c = SetupController()
        let work = NSTemporaryDirectory() + "saipp-selftest-\(UUID().uuidString)"
        switch unpackUpdate(zip: zip, into: "\(work)/x") {
        case .failure(let problem):
            print("unpack=failed reason=\(problem.reason)")
            exit(1)
        case .success(let pkg):
            print("unpack=ok version=\(pkg.version) id=\(pkg.bundleID)")
            let cur = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UPDATE_FROM"] ?? "0.0.1"
            let why = verifyUpdate(pkg, currentVersion: cur, isNewer: { c.isNewer($0, than: $1) })
            print("verify=\(why ?? "ok")")
            print("signature=\(c.signatureIsIntact(pkg.appPath) ? "ok" : "damaged")")
            // The guard that actually matters now: where the file came from.
            if let u = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UPDATE_URL"] {
                print("source=\(isOurReleaseURL(u, slug: c.repoSlug) ? "ours" : "refused")")
            }
            if let dest = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UPDATE_DEST"], why == nil {
                // SAIPP_SELFTEST_UPDATE_BREAK makes the copy step fail, by handing
                // the swap a source that isn't there. The installed app must
                // survive that: the swap deletes nothing until the copy has
                // succeeded, and an interrupted update that leaves someone with no
                // app at all is the worst outcome this feature has.
                let source = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UPDATE_BREAK"] != nil
                    ? pkg.appPath + ".does-not-exist"
                    : pkg.appPath
                let started = c.swapAndRelaunch(newApp: source, dest: dest, scriptDir: work, relaunch: false)
                print("swapStarted=\(started)")
            }
            exit(0)
        }
    }

    // The update's web requests against a real (local) server: does a 503 get
    // another try, and does a 404 not. Prints what happened; tests/run-tests.sh
    // serves the answers and reads this.
    if let u = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_FETCH_URL"], let url = URL(string: u) {
        var retries = 0
        let r = fetchWithRetry(url, timeout: 5, delays: [0.05, 0.05, 0.05], onRetry: { _, _ in retries += 1 })
        let body = r.data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        print("status=\(r.status.map(String.init) ?? "none") attempts=\(r.attempts) retries=\(retries) body=\(body)")
        print("says=\(updateFailureText(status: r.status))")
        exit(0)
    }

    // The report redaction is only a safeguard if it is on for someone who never
    // went looking for it, so the DEFAULT is the thing worth asserting.
    if ProcessInfo.processInfo.environment["SAIPP_SELFTEST_REPORT"] != nil {
        print("redactDefault=\(reportRedactEnabled())")
        let sample = "Prefix: \(NSHomeDirectory())/SAI2-pressure"
        let shown = reportRedactEnabled()
            ? ReportCore.redactHome(sample, home: NSHomeDirectory()) : sample
        print("sample=\(shown)")
        setReportRedact(false)
        print("afterOff=\(reportRedactEnabled())")
        setReportRedact(true)
        print("afterOn=\(reportRedactEnabled())")
        exit(0)
    }

    if let mode = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_BRIDGE"] {
        // "repair" exercises the healing path itself against a real prefix — the
        // half that unit tests cannot reach, because putting the key back needs
        // wine. Run it with SAI CLOSED: wineserver rewrites user.reg when it exits
        // and would undo the repair, which is the same reason the app repairs
        // before launching rather than after.
        // "install" runs the whole bridge install and prints whether it worked.
        // Point SAIPP_SELFTEST_WINE at something that isn't wine and it must answer
        // false: before #34 there was no answer at all, which is how a prefix could
        // come out of setup with no override and nobody any the wiser.
        if mode == "install" {
            let w = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_WINE"] ?? wineBin() ?? ""
            print("installBridge=\(installBridge(w))")
            print("override=\(BridgeCheck.overrideValue(inUserReg: readUserReg() ?? "") ?? "-")")
            exit(0)
        }
        // A Mac where Wine is there but cannot start (WineStartCore.swift), and
        // the dialogs that tell the user. Run with SAIPP_SELFTEST_DIALOG_DIR set:
        // alertUser then writes each dialog's script there instead of showing
        // it, and the tests compile it and read what it says.
        // "setup": the whole first setup, SAIPP_SELFTEST_SAI as the SAI folder.
        // "repairwork": what the bridge row's Repair button does.
        // "winestart": the start check alone, and the Wine row it gives.
        // "launch": what Launch does before SAI starts (launchPrepare).
        // "advanced": the Advanced tab's Wine line for that Wine.
        if ["setup", "repairwork", "winestart", "launch", "advanced"].contains(mode) {
            let env = ProcessInfo.processInfo.environment
            let w = env["SAIPP_SELFTEST_WINE"] ?? wineBin() ?? ""
            switch mode {
            case "launch":
                let prep = launchPrepare(env["SAIPP_SELFTEST_SAI"] ?? "", w)
                if case .wineCannotStart(let p) = prep { print("launch=wineCannotStart(\(p))") }
                else { print("launch=\(prep)") }
                // What the window then shows: the dialog's script, and the
                // subtitle line. The script goes to the dialog folder too, so
                // the test compiles it like every other.
                if case .wineCannotStart(let p) = prep {
                    print("subtitle=\(WineStartCore.rowLine(p))")
                    if let dir = env["SAIPP_SELFTEST_DIALOG_DIR"] {
                        try? WineStartCore.fixDialog(p).script
                            .write(toFile: "\(dir)/launch.applescript", atomically: true, encoding: .utf8)
                    }
                }
                print("saiCopied=\(saiInstalledInPrefix())")
                print("dllCopied=\(FileManager.default.fileExists(atPath: bridgeDLLPath()))")
            case "advanced":
                let (state, _) = currentWineFixState(w)
                print("state=\(state)")
                if state == .cannotStart {
                    _ = checkWineStarts(w)          // what the window has by then
                    let line = WineStartCore.advancedLine(g_wineStart.problem(for: w))
                    print("text=\(line.text)")
                    print("button=\(line.button ?? "-")")
                }
            case "setup":
                print("performSetup=\(performSetup(env["SAIPP_SELFTEST_SAI"] ?? "", w, mode: .ensure, quiet: true))")
                print("saiCopied=\(saiInstalledInPrefix())")
                print("dllCopied=\(FileManager.default.fileExists(atPath: bridgeDLLPath()))")
            case "repairwork":
                let o = bridgeRepairWork(w)
                print("outcome=\(o)")
                alertUser(bridgeRepairMessage(o))
            default:
                let r = checkWineStarts(w, reuse: false)
                print("problem=\(r.problem.map { "\($0)" } ?? "none")")
                print("version=\(r.version ?? "-")")
                let row = WineStartCore.wineRow(installed: true, problem: r.problem, viaRosetta: r.viaRosetta)
                print("rowOK=\(row.ok)")
                print("row=\(row.detail)")
                print("button=\(row.fixTitle)")
            }
            exit(0)
        }
        if mode == "repair" {
            print("before=\(BridgeCheck.overrideValue(inUserReg: readUserReg() ?? "") ?? "-")")
            let repaired = ensureBridgeOverride(wineBin())
            print("repaired=\(repaired)")
            // Two answers on purpose. user.reg still names the OLD value for
            // seconds after a repair that worked — wineserver flushes it on exit —
            // so "after" asks wine, and "afterFile" is printed beside it to keep
            // that lag visible rather than surprising. Believing the file here is
            // exactly what made the app report a successful repair as a failure.
            print("after=\(wineBin().flatMap { bridgeOverrideViaWine($0) } ?? "-")")
            print("afterFile=\(BridgeCheck.overrideValue(inUserReg: readUserReg() ?? "") ?? "-")")
            exit(bridgeOverrideInstalled() ? 0 : 1)
        }
        // "probe" runs the far-side test headlessly: the same wtprobe.exe the Pen
        // tab's button runs, so the wiring can be checked without a hand on the
        // tablet. Press the pen while it runs to get past noPackets.
        if mode == "probe" {
            guard let w = wineBin() else { print("probe=nowine"); exit(1) }
            let pr = runBridgeProbe(w, seconds: 5)
            print("parsed=\(pr != nil)")
            print("ours=\(pr?.ours ?? false)")
            print("ctxOpen=\(pr?.contextOpen ?? false)")
            print("msgs=\(pr?.msgs ?? 0) fetched=\(pr?.fetched ?? 0) pmax=\(pr?.pmaxSeen ?? 0)")
            let v = BridgeCheck.probeVerdict(pr)
            print("verdict=\(v)")
            print("detail=\(BridgeCheck.explainProbe(v, pr))")
            exit(v == .working || v == .noPackets ? 0 : 1)
        }
        // "stream" exercises BridgeProbeStream — the class behind the second bar in
        // the Pen tab — outside the GUI, where a stall is visible instead of just
        // being a bar that never moves.
        if mode == "stream" {
            guard let w = wineBin() else { print("stream=nowine"); exit(1) }
            let st = BridgeProbeStream()
            var ticks = 0
            st.onVerdict = { v, _ in print("verdict=\(v)") }
            st.onTick = { t in
                ticks += 1
                if ticks <= 3 || ticks % 20 == 0 { print("tick #\(ticks) p=\(t.pressure) fetched=\(t.fetched)") }
            }
            st.start(w, seconds: 20)
            RunLoop.main.run(until: Date().addingTimeInterval(8))
            st.stop()
            print("ticks=\(ticks)")
            exit(ticks > 0 ? 0 : 1)
        }
        let (st, age) = bridgeStatus()
        // Printed so the tests can skip the cases that assume SAI is closed rather
        // than fail on a machine where it happens to be open.
        print("saiRunning=\(saiRunningInWine())")
        print("installedOK=\(bridgeInstalledOK())")
        print("override=\(BridgeCheck.overrideValue(inUserReg: readUserReg() ?? "") ?? "-")")
        print("verdict=\(BridgeCheck.verdict(st, ageSeconds: age))")
        print("detail=\(bridgeDetailLine())")
        exit(0)
    }

    /// Self-test hook for the uninstall: the most destructive path in the app.
    ///
    /// removeWine is ALWAYS false here. The real thing can move Wine Staging to the
    /// Trash, and a test that did that would reach outside its throwaway directories
    /// and take a real application off the machine running it.
    if let mode = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_UNINSTALL"] {
        let c = SetupController()
        c.performUninstall(keepLicense: mode == "keep", removeWine: false)
        let fm = FileManager.default
        print("prefix exists=\(fm.fileExists(atPath: appPrefix))")
        for f in ["config.txt", "devmode.txt", "installed-src.txt"] {
            print("\(f) exists=\(fm.fileExists(atPath: appSupport() + "/" + f))")
        }
        print("stash \(slcFiles(in: licenseStashDir()).joined(separator: ",")) ")
        let videos = timelapseOutputFolder()
        let names = ((try? fm.contentsOfDirectory(atPath: videos)) ?? []).sorted()
        print("videos \(names.joined(separator: ","))")
        print("index exists=\(fm.fileExists(atPath: timelapseLibraryPath()))")
        exit(0)
    }

    /// Self-test hook for the licence: the one file in this app nobody can recreate.
    ///
    /// It drives the exact sequence performSetup(.rebuild) performs around the point
    /// where it deletes the whole prefix — adopt whatever is in the prefix, delete
    /// the prefix, put it back — because that deletion is where a certificate would
    /// be lost, and every call on the path is a silent `try?`.
    ///
    /// Wine is not involved and cannot be: the wineboot in performSetup takes a
    /// minute and needs a real Wine. What is being tested is the rescue, not the
    /// prefix build.
    if let step = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_LICENSE"] {
        switch step {
        case "rebuild":
            // Exactly performSetup's order, and nothing else.
            adoptLicenseFromSourceFolder(prefixSAIDir)
            try? FileManager.default.removeItem(atPath: appPrefix)
            restoreStashedLicenses()
        case "adopt-source":
            // Picking a SAI folder that already holds a certificate.
            if let n = adoptLicenseFromSourceFolder(CommandLine.arguments.dropFirst().first ?? "") {
                print("adopted \(n)")
            }
        case "install":
            let src = CommandLine.arguments.dropFirst().first ?? ""
            print("installed=\(installLicenseFile(src))")
        case "restore":
            restoreStashedLicenses()
        default:
            break
        }
        for d in licenseDirs {
            for f in slcFiles(in: d) { print("prefix \((d as NSString).lastPathComponent)/\(f)") }
        }
        for f in slcFiles(in: licenseStashDir()) { print("stash \(f)") }
        exit(0)
    }

    /// Self-test hook: where would this session record to? Guards the upgrade path,
    /// where a marker left by an older version pointed outside staging.
    if ProcessInfo.processInfo.environment["SAIPP_SELFTEST_SESSIONBASE"] != nil {
        print(timelapseSessionBase())
        exit(0)
    }

    /// Self-test hook: render a tab to PNGs, light and dark, for looking at a
    /// design without starting the app or SAI. SAIPP_SELFTEST_TAB_PNG names the
    /// tab ("Statistics", "Videos", "Pen", "Setup", "Keys", "Recording" or
    /// "Advanced") and
    /// SAIPP_SELFTEST_PNG_OUT the path stem;
    /// it writes <stem>-light.png and <stem>-dark.png from the settings in
    /// SAIPP_CONFIG_DIR. SAIPP_SELFTEST_SELECT=n selects the first n videos.
    /// For Statistics, SAIPP_SELFTEST_STATS_PAGE (Days, Hours, Weekdays,
    /// Calendar), SAIPP_SELFTEST_STATS_PERIOD (Week, Month, Year, All time) and
    /// SAIPP_SELFTEST_STATS_YEAR pick what it shows; none of them is saved.
    /// SAIPP_SELFTEST_STATS_HOVER=n draws bar n's box as if the pointer were on it.
    /// For Setup, SAIPP_SELFTEST_ALL_STEPS=1 draws it with Show all steps open.
    if let which = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_TAB_PNG"],
       let out = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_PNG_OUT"] {
        _ = NSApplication.shared
        loadStats()
        let env = ProcessInfo.processInfo.environment
        // SAIPP_SELFTEST_STRINGS: a .strings table to draw the tab with, as
        // the app bundle does in that language (ja.lproj: the tab in Japanese).
        if let t = env["SAIPP_SELFTEST_STRINGS"] {
            guard let table = Localize.load(stringsFile: t) else { print("no table at \(t)"); exit(1) }
            Localize.override = table
        }
        func save(_ v: NSView, _ name: String) {
            guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { exit(1) }
            v.cacheDisplay(in: v.bounds, to: rep)
            // cacheDisplay leaves the window background out, so paint it under
            // the snapshot: otherwise dark mode is white text on nothing.
            let img = NSImage(size: v.bounds.size)
            img.lockFocus()
            // Fixed greys close to the system window backgrounds: a dynamic
            // colour resolved inside lockFocus came out light in both modes.
            (name == "dark" ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.93, alpha: 1)).setFill()
            NSRect(origin: .zero, size: v.bounds.size).fill()
            rep.draw(in: NSRect(origin: .zero, size: v.bounds.size), from: .zero, operation: .sourceOver,
                     fraction: 1, respectFlipped: true, hints: nil)
            img.unlockFocus()
            if let tiff = img.tiffRepresentation, let r = NSBitmapImageRep(data: tiff) {
                try? r.representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: "\(out)-\(name).png"))
            }
            print("\(out)-\(name).png")
        }
        for (name, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let c = SetupController()
            // Pen and Setup are made by buildWindow() with the rest of the
            // window, so they are drawn in the real window, taken off the
            // screen first. Nothing here starts the pen engine or SAI:
            // refresh() only reads what is installed.
            if ["Pen", "Setup", "Keys", "Recording", "Advanced"].contains(which) {
                c.reqs = c.makeReqs()
                c.buildWindow()
                c.window.orderOut(nil)
                c.window.appearance = NSAppearance(named: look)
                c.tabView.selectTabViewItem(withIdentifier: which)
                c.advanced = env["SAIPP_SELFTEST_ALL_STEPS"] == "1"
                c.refreshSetupRows()
                c.applyLayout()
                // For tests/run-tests.sh: what the Setup tab shows, in one line.
                // done = steps reported ready, shown = step rows on screen,
                // info = step rows with an ⓘ.
                // For tests/run-tests.sh: the Keys tab in one line, and its ⓘ text
                // as the next line. keys = key rows, warning = the orange line.
                if which == "Keys", env["SAIPP_SELFTEST_KEYS_REPORT"] != nil {
                    print("keys keys=\(c.keyPopups.count) warning=\(c.keysWarning.isHidden ? "hidden" : "shown")")
                    print("keysinfo " + c.keysInfoText().replacingOccurrences(of: "\n", with: " "))
                }
                // For tests/run-tests.sh: the Recording tab's settings as its
                // checkboxes and menu show them, and how many ⓘ it has.
                if which == "Recording", env["SAIPP_SELFTEST_RECORDING_REPORT"] != nil {
                    func infos(_ v: NSView) -> Int { (v is InfoButton ? 1 : 0) + v.subviews.reduce(0) { $0 + infos($1) } }
                    print("recording on=\(c.recCheck.state == .on ? 1 : 0) every=\(c.recEveryStrokeCheck.state == .on ? 1 : 0) "
                          + "high=\(c.recQualityPopup.indexOfSelectedItem) info=\(infos(c.recordingTab)) "
                          + "cards=\(c.recordingTab.arrangedSubviews.filter { $0 is CardView }.count)")
                }
                // For tests/run-tests.sh: the Advanced tab in one line. cards =
                // cards on the tab, dev = the Developer card (Developer mode),
                // info = ⓘ buttons, kofi = Ko-fi buttons on the tab, kofilast =
                // the card holding it is the tab's last one (1) or not (0),
                // the three checkboxes that lost their own titles, as they show,
                // and Pen's language: the one selected, and the menu's items.
                // The Wine line asks Wine its version off the main thread; give
                // it a moment, so the picture shows the answer, not "Checking…".
                if which == "Advanced" { RunLoop.main.run(until: Date().addingTimeInterval(3)) }
                // For tests/run-tests.sh: one line of install-wine.sh's output,
                // fed in as the install would, then what the Wine card shows:
                // bar = hidden, moving (no amount known) or the percent.
                if which == "Advanced", let line = env["SAIPP_SELFTEST_WINE_LINE"] {
                    c.wineInstallName = env["SAIPP_SELFTEST_WINE_NAME"]
                    c.handleWineLine(line)
                    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                    let bar = c.wineCardBar
                    let shown = bar == nil || bar!.isHidden ? "hidden"
                        : bar!.isIndeterminate ? "moving" : String(Int((bar!.doubleValue * 100).rounded()))
                    print("wineprogress bar=\(shown) button=\(c.wineActionBtn.isEnabled ? "on" : "off") "
                          + "text=\(c.wineStatusLabel.stringValue)")
                }
                if which == "Advanced", env["SAIPP_SELFTEST_ADVANCED_REPORT"] != nil {
                    func infos(_ v: NSView) -> Int { (v is InfoButton ? 1 : 0) + v.subviews.reduce(0) { $0 + infos($1) } }
                    func on(_ b: NSButton) -> Int { b.state == .on ? 1 : 0 }
                    func kofis(_ v: NSView) -> Int {
                        ((v as? NSButton)?.action == #selector(SetupController.openKofi) ? 1 : 0)
                            + v.subviews.reduce(0) { $0 + kofis($1) }
                    }
                    let lastCard = c.devSection.arrangedSubviews.last { $0 is CardView }
                    print("advanced cards=\(c.devSection.arrangedSubviews.filter { $0 is CardView }.count) "
                          + "dev=\(c.devCard.isHidden ? "hidden" : "shown") info=\(infos(c.devSection)) "
                          + "kofi=\(kofis(c.devSection)) kofilast=\(lastCard.map { kofis($0) == 1 ? 1 : 0 } ?? 0) "
                          + "devmode=\(on(c.devCheck)) updates=\(on(c.autoUpdateCheck)) redact=\(on(c.redactCheck)) "
                          + "language=\(AppLanguage.allCases[c.languagePopup.indexOfSelectedItem].rawValue) "
                          + "languages=\((0..<c.languagePopup.numberOfItems).map { c.languagePopup.itemTitle(at: $0) }.joined(separator: "/"))")
                }
                if which == "Setup", env["SAIPP_SELFTEST_SETUP_REPORT"] != nil {
                    let done = c.reqs.filter { $0.ok() }.count
                    let shown = c.rowViews.filter { !$0.isHidden }.count
                    let info = c.rowViews.filter { $0.arrangedSubviews.last is InfoButton }.count
                    print("setup card=\(c.stepsCard.isHidden ? "hidden" : "shown") steps=\(c.reqs.count) "
                          + "done=\(done) shown=\(shown) info=\(info) heading=\(c.stepsCard.heading.stringValue)")
                }
                c.window.layoutIfNeeded()
                // For tests/run-tests.sh: how tall the window is against its
                // tab, and whether the tab scrolls. SAIPP_SELFTEST_MAX_HEIGHT
                // stands in for a short screen (maxWindowContentHeight).
                if env["SAIPP_SELFTEST_WINDOW_REPORT"] != nil,
                   let scroll = c.tabView.selectedTabViewItem?.view as? NSScrollView,
                   let doc = scroll.documentView {
                    let clip = scroll.contentView.bounds.height
                    print("window content=\(Int(c.window.contentLayoutRect.height)) tab=\(Int(doc.frame.height)) "
                          + "visible=\(Int(clip)) scrolls=\(doc.frame.height > clip + 0.5 ? "yes" : "no")")
                }
                save(c.window.contentView!, name)
                continue
            }
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: c.rowWidth + 88, height: 560),
                             styleMask: [.titled], backing: .buffered, defer: false)
            w.appearance = NSAppearance(named: look)
            let tab = which == "Videos" ? c.buildLibraryTab() : c.buildStatsTab()
            if which == "Videos", let n = env["SAIPP_SELFTEST_SELECT"].flatMap(Int.init) {
                for k in c.libOrder.prefix(n) { c.libSelection.click(k, modifier: .toggle, order: c.libOrder) }
                c.applyLibrarySelection()
            }
            if which == "Videos" {
                // For a picture of the "Recording now" card without a recording:
                // SAIPP_SELFTEST_LIVE_TEXT is its line, then "|" and the small
                // print. Drawing only; the real line comes from refreshLibraryLive.
                if let t = env["SAIPP_SELFTEST_LIVE_TEXT"] {
                    let p = t.components(separatedBy: "|")
                    c.libLiveLabel.stringValue = p[0]
                    c.libLiveHint.stringValue = p.count > 1 ? p[1] : ""
                    c.libLiveHint.isHidden = p.count < 2
                    c.libLiveDot.textColor = .systemRed
                    c.libLiveCard.isHidden = false
                }
                // For tests/run-tests.sh: the Videos tab in one line. cards =
                // cards on the tab, live = the "Recording now" card, info = ⓘ
                // buttons anywhere on it, bar = the line and buttons under the
                // grid. SAIPP_SELFTEST_FOLDERSWITCH then points it at another
                // folder and reports again, as Choose… on Recording does.
                if env["SAIPP_SELFTEST_VIDEOS_REPORT"] != nil {
                    func infos(_ v: NSView) -> Int { (v is InfoButton ? 1 : 0) + v.subviews.reduce(0) { $0 + infos($1) } }
                    func report() {
                        print("videos cards=\(tab.arrangedSubviews.filter { $0 is CardView }.count) "
                              + "live=\(c.libLiveCard.isHidden ? "hidden" : "shown") info=\(infos(tab)) "
                              + "bar=\(c.libBarViews.allSatisfy { $0.isHidden } ? "hidden" : "shown") "
                              + "heading=\(c.libFooter.stringValue)")
                    }
                    report()
                    if let other = env["SAIPP_SELFTEST_FOLDERSWITCH"] {
                        c.setTimelapseFolder(other)
                        report()
                    }
                }
                w.setContentSize(NSSize(width: c.rowWidth + 88, height: tab.fittingSize.height))
            }
            if which == "Statistics" {
                func pick(_ v: String?, _ titles: [String]) -> Int? {
                    v.flatMap { v in titles.firstIndex { $0.lowercased() == v.lowercased() } }
                }
                if let i = pick(env["SAIPP_SELFTEST_STATS_PAGE"], StatsPage.allCases.map { $0.title }) {
                    c.statsPageSwitch.selectedSegment = i
                }
                if let i = pick(env["SAIPP_SELFTEST_STATS_PERIOD"], StatsPeriod.allCases.map { $0.title }) {
                    c.statsPeriodSwitch.selectedSegment = i
                }
                if let y = env["SAIPP_SELFTEST_STATS_YEAR"].flatMap(Int.init) { c.statsYear = y }
                c.refreshStatsTab()
                c.statsChart.showHover(bar: env["SAIPP_SELFTEST_STATS_HOVER"].flatMap(Int.init))
                // For tests/run-tests.sh: the Statistics tab in one line. cards =
                // CardViews on it (the tiles and the chart are drawn their own
                // way), info = ⓘ buttons, footer = the All time card's text with
                // its line break written as "|".
                if env["SAIPP_SELFTEST_STATS_REPORT"] != nil {
                    func infos(_ v: NSView) -> Int { (v is InfoButton ? 1 : 0) + v.subviews.reduce(0) { $0 + infos($1) } }
                    print("stats cards=\(tab.arrangedSubviews.filter { $0 is CardView }.count) info=\(infos(tab)) "
                          + "export=\(c.statsExportButton.isEnabled ? "on" : "off") "
                          + "footer=\(c.statsFooter.stringValue.replacingOccurrences(of: "\n", with: "|"))")
                }
                // As tall as the tab needs, as the real window is sized.
                w.setContentSize(NSSize(width: c.rowWidth + 88, height: tab.fittingSize.height))
            }
            tab.translatesAutoresizingMaskIntoConstraints = true
            tab.autoresizingMask = [.width, .height]
            tab.frame = w.contentView!.bounds
            w.contentView?.addSubview(tab)
            w.layoutIfNeeded()
            save(w.contentView!, name)
        }
        exit(0)
    }

    if let dir = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_TABLAYOUT"] {
        _ = NSApplication.shared
        let c = SetupController()
        let tab = c.buildLibraryTab()
        // A window, because view layout outside one is undefined — and the bug
        // being guarded against is precisely a view that never gets a size.
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 520),
                         styleMask: [.titled], backing: .buffered, defer: false)
        tab.translatesAutoresizingMaskIntoConstraints = true
        tab.autoresizingMask = [.width, .height]
        tab.frame = w.contentView!.bounds
        w.contentView?.addSubview(tab)
        w.layoutIfNeeded()
        func dump(_ v: NSView, _ depth: Int) {
            // A pull-down's items are menu items, not subviews, so they are listed
            // explicitly or the More menu would be invisible to the test.
            let name = (v as? NSTextField)?.stringValue
                ?? (v as? NSPopUpButton).map { "popup[" + $0.itemTitles.joined(separator: "|") + "]" }
                ?? (v as? NSButton)?.title
                ?? String(describing: type(of: v))
            print(String(format: "%@%@ %.0fx%.0f", String(repeating: "  ", count: depth),
                         name, v.frame.width, v.frame.height))
            for s in v.subviews { dump(s, depth + 1) }
        }
        dump(tab, 0)
        print("rows \(c.libStack.arrangedSubviews.count) "
              + "stack \(Int(c.libStack.frame.width))x\(Int(c.libStack.frame.height))")
        // Counted from the model, never by grepping the dump above: an NSButton has
        // an inner view carrying the same title on some macOS versions, so counting
        // rows by their button text read 2 locally and 4 on CI.
        func hoverRows(_ v: NSView) -> Int {
            (v is HoverVideoView ? 1 : 0) + v.subviews.reduce(0) { $0 + hoverRows($1) }
        }
        let drawn = c.libStore?.lib.drawings.count ?? 0
        print("rows drawings=\(drawn) loose=\(hoverRows(tab) - drawn)")
        // The right-click menu of the first card, and the bar under the grid:
        // menus are not subviews, so the dump above cannot show them.
        if let k = c.libOrder.first, let card = c.libCards[k] {
            print("menu[" + c.libMenu(for: card).items.map { $0.title }.joined(separator: "|") + "]")
            c.libDeselectAll()
        }
        // The "Recording now" line. SAIPP_SELFTEST_LIVE stands in for the
        // encoder: "1" is running, "0" is not. There is no encoder here.
        if let live = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_LIVE"] {
            c.refreshLibraryLive(recording: live == "1")
            w.layoutIfNeeded()
            print("live[\(c.libLiveLabel.stringValue)|\(c.libLiveHint.stringValue)|"
                  + "\(c.libLiveCard.isHidden ? "hidden" : "shown")|\(c.libLiveButton.title)]")
            print("pulse=\(c.livePulseIsOn ? "on" : "off")")
        }
        print("bar[" + [c.libPlayButton, c.libExportButton, c.libRevealButton, c.libDeleteButton]
                  .map { "\($0!.title)=\($0!.isEnabled ? "on" : "off")" }.joined(separator: "|") + "]")

        // Select everything and delete it without the question, as the Delete
        // button does after "Move to Trash". Run with SAIPP_TRASH_DIR so the
        // files land in a test folder, never the real Trash.
        if ProcessInfo.processInfo.environment["SAIPP_SELFTEST_DELETEALL"] != nil {
            c.libSelectAll()
            print("selected \(c.libSelection.count) bar[\(c.libStatus.stringValue)|\(c.libDeleteButton.title)]")
            let failed = c.deleteLibraryKeys(c.libSelection.ordered(c.libOrder), ask: false)
            print("failed \(failed.count)")
            w.layoutIfNeeded()
            let left = c.libStore?.lib.drawings.count ?? 0
            print("after delete drawings=\(left) loose=\(hoverRows(tab) - left) selected=\(c.libSelection.count)")
        }

        // Changing the videos folder must reload the list in place — the whole point
        // being that you do not have to quit the app to see the other folder.
        if let switchTo = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_FOLDERSWITCH"] {
            c.setTimelapseFolder(switchTo)
            w.layoutIfNeeded()
            print("--- after switching to \(switchTo)")
            dump(tab, 0)
            print("rows \(c.libStack.arrangedSubviews.count) "
                  + "stack \(Int(c.libStack.frame.width))x\(Int(c.libStack.frame.height))")
        }

        // Hovering plays the video. The tracking area is AppKit's business; that a
        // row is wired to a player, and lets go of it again, is ours.
        if ProcessInfo.processInfo.environment["SAIPP_SELFTEST_HOVER"] != nil {
            var rows: [HoverVideoView] = []
            func collect(_ v: NSView) {
                if let hv = v as? HoverVideoView { rows.append(hv) }
                for sub in v.subviews { collect(sub) }
            }
            collect(tab)
            print("hoverable \(rows.count)")
            if let first = rows.first {
                first.beginPreview()
                w.layoutIfNeeded()
                print("hover begin previewing=\(first.isPreviewing)")
                // The preview must stay inside the thumbnail. An unclipped player
                // layer draws the video at its own size over the rows below — it
                // covered half the tab before this was checked.
                let inside = first.subviews.allSatisfy {
                    $0.frame.width <= first.bounds.width + 0.5
                        && $0.frame.height <= first.bounds.height + 0.5
                }
                let pf = first.previewFrame
                let layerFits = pf.width > 0 && pf.width <= first.bounds.width + 0.5
                    && pf.height <= first.bounds.height + 0.5
                print("hover box \(Int(first.bounds.width))x\(Int(first.bounds.height))"
                      + " video \(Int(pf.width))x\(Int(pf.height))"
                      + " inside=\(inside) layerFits=\(layerFits) clips=\(first.layer?.masksToBounds ?? false)")
                first.endPreview()
                print("hover end previewing=\(first.isPreviewing)")
            }
            // Moving across rows must leave ONE playing, not one per row crossed.
            for r in rows { r.beginPreview() }
            print("hover concurrent \(rows.filter(\.isPreviewing).count) of \(rows.count)")
            for r in rows { r.endPreview() }
        }
        _ = dir
        exit(0)
    }

    if let dir = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_LEFTOVERS"],
       let enc = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_ENCODER"] {
        // What Pen does at launch for videos 0.4.2 and older left in staging:
        // the real fileLeftoverSessions, filing and rebuilding, on `dir`.
        let store = LibraryStore(videosDir: dir, indexPath: dir + "/.library.json")
        print("leftovers: \(fileLeftoverSessions(store: store, encoder: enc))")
        let onDisk = LibraryStore(videosDir: dir, indexPath: dir + "/.library.json")
        for d in onDisk.lib.drawings.sorted(by: { $0.folder < $1.folder }) {
            let made = FileManager.default.fileExists(atPath: onDisk.videoURL(d).path)
            print("drawing \(d.folder) [\(d.title)] video:\(made ? "yes" : "no")")
        }
        exit(0)
    }

    if let dir = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_LIBRARY"] {
        // SAIPP_SELFTEST_STALE_ANSWER plays the Videos tab: its copy of the
        // library was read BEFORE this filing, and it answers the waiting
        // question after it. See LibraryStore.reload for what that broke.
        let staleAnswer = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_STALE_ANSWER"]
        let tabCopy = staleAnswer == nil ? nil
            : LibraryStore(videosDir: dir, indexPath: dir + "/.library.json")
        let store = LibraryStore(videosDir: dir, indexPath: dir + "/.library.json")
        if store.recoveredFromBrokenIndex { print("recovered from a broken index") }
        // SAIPP_SELFTEST_RUNMAP names a file that stands in for the app's
        // memory of this run of SAI: read before filing, written after. With
        // it, two runs of this hook are one run of SAI; without it, each is a
        // new one.
        let mapPath = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_RUNMAP"]
        var known: [UInt64: RunCanvas] = [:]
        if let mapPath, let data = FileManager.default.contents(atPath: mapPath),
           let m = try? JSONDecoder().decode([String: RunCanvas].self, from: data) {
            for (k, v) in m { if let id = UInt64(k) { known[id] = v } }
        }
        let filedNow = store.fileFinishedSessions(sameRun: known)
        if let mapPath {
            for f in filedNow { if let id = f.canvasId, let c = f.canvas { known[id] = c } }
            let out = Dictionary(uniqueKeysWithValues: known.map { (String($0.key), $0.value) })
            try? JSONEncoder().encode(out).write(to: URL(fileURLWithPath: mapPath))
        }
        for f in filedNow {
            let d = store.lib.drawing(id: f.drawingId)
            print("filed \(f.pieceFile) -> \(d?.folder ?? "?")"
                  + (f.askAbout.map { " ask:\(store.lib.drawing(id: $0)?.folder ?? "?")" } ?? ""))
        }
        // Answering the question is part of the same path and needs the same proof.
        if ProcessInfo.processInfo.environment["SAIPP_SELFTEST_CONFIRM"] == "same",
           let p = store.lib.pending.first {
            store.confirmSame(p)
            print("confirmed same -> \(store.lib.drawing(id: p.candidateId)?.folder ?? "?")")
        }
        if let tabCopy, let p = tabCopy.lib.pending.first {
            if staleAnswer == "same" { tabCopy.confirmSame(p) } else { tabCopy.confirmSeparate(p) }
            print("answered \(staleAnswer ?? "?") from the tab's copy")
        }
        // Printed from disk, not from `store`: what is listed must be what the
        // next launch of the app will see.
        let onDisk = LibraryStore(videosDir: dir, indexPath: dir + "/.library.json")
        for d in onDisk.lib.drawings.sorted(by: { $0.folder < $1.folder }) {
            print("drawing \(d.folder) [\(d.title)]: \(d.ordered.map(\.file).joined(separator: ", "))")
        }
        exit(0)
    }
}
