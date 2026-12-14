// Diagnostics.swift — the Developer tab: logs, a health report, the pressure
// recorder, and the buttons that reveal the folders involved.
//
// Moved out of main.swift unchanged. This tab exists because of one lesson
// repeated throughout this project's history: every real fix came from a log or
// a measurement, and the theories that came first were wrong. It is behind dev
// mode because it is for diagnosis, not for drawing.

import AppKit
import Foundation

extension SetupController {

    /// A log that has not been written yet used to say only "Nothing there
    /// yet: <path>". To someone already lost that reads as "this is broken",
    /// which is the wrong turn the DLL log's empty case sent people down in
    /// #29 — the true answer is always "this log appears once X has happened".
    /// So the empty case says what the log is FOR and what makes it exist.
    func openPath(_ p: String, createIfMissing: Bool = false,
                  what: String = "", how: String = "") {
        if !FileManager.default.fileExists(atPath: p) {
            guard createIfMissing else {
                var msg = what.isEmpty ? "" : what + "\n\n"
                msg += L("There's nothing to open yet:\n%@", p)
                if !how.isEmpty { msg += "\n\n" + how }
                alertUser(msg)
                return
            }
            try? "".write(toFile: p, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }

    /// Only install.sh writes this file — it redirects the standalone helper
    /// into the prefix. Inside the .app the pressure engine runs in THIS
    /// process, so unless the prefix was built by the command-line install
    /// there is no helper.log and never will be. Better to say that than to
    /// leave a button that silently never works and let someone conclude the
    /// mac side is dead.
    @objc func openHelperLog() {
        openPath("\(appPrefix)/helper.log",
                 what: L("The helper log is the MAC side of the bridge: what the tablet reported, and what was sent on towards SAI."),
                 how: L("Only the command-line install writes one. This app runs the helper inside itself. Use Health check or the DLL log instead."))
    }

    @objc func openWakeLog() {
        openPath("/tmp/sai-wake.log",
                 what: L("The wake log records the attempts to un-stick SAI's window when Wine leaves it ignoring input (issue #2), and the bridge repairs done at launch."),
                 how: L("It fills up while this app is running SAI. Launch SAI, use it a little, then open this again."))
    }
    /// The DLL writes a log ONLY when SAI was launched with logging switched on
    /// — it is off by default because it flushes a line per pen packet. Saying
    /// "Nothing there yet" without that context reads as "the DLL isn't even
    /// running", which is the wrong conclusion to hand someone who is already
    /// lost: it happened in #29. Offer the switch instead of the shrug.
    @objc func openDLLLog() {
        let path = "\(appPrefix)/drive_c/wtlog.txt"
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.open(URL(fileURLWithPath: path)); return
        }
        if dllLoggingEnabled() {
            alertUser(L("The DLL log is the SAI side of the bridge: one line per pen packet.\n\nNothing to open yet. Logging is already on for the next launch, so start SAI, draw a little, then open this again."))
            return
        }
        let c = osa(dialogScript(L("There's no DLL log yet.\n\nIt is the SAI side of the bridge: one line per pen packet, seen from inside SAI. Read it when pressure reaches this app but not the canvas.\n\nIt is only written when SAI is launched with logging on, which is off by default.\n\nTurn it on for the next launch?"),
                                 buttons: [L("Not now"), L("Turn on")], default: L("Turn on")))
        if c == L("Turn on") {
            setDLLLogging(true)
            alertUser(L("Logging is on.\n\nQuit SAI if it's running, launch it again, draw a little, then open the DLL log."))
        }
    }

    /// What the DLL last reported from inside SAI, in one line. This is the
    /// line that was missing from every field report so far: everything else
    /// people paste describes the mac side, which is rarely where it breaks.
    func bridgeDiagnosticLine() -> String {
        let (st, age) = bridgeStatus()
        guard let st = st, let age = age else {
            return "never seen. SAI has not loaded our DLL, or hasn't run since it was installed"   // en-only: the report
        }
        let v = BridgeCheck.verdict(st, ageSeconds: age)
        return "\(v) · \(Int(age))s ago · open=\(st.open) recv=\(st.recv) posted=\(st.posted) fetched=\(st.fetched) pmax=\(st.pmax) · built \(st.build)"   // en-only: the report
    }
    @objc func revealPrefix() {
        NSWorkspace.shared.selectFile(prefixSAIExe, inFileViewerRootedAtPath: appPrefix)
    }
    // Three explicit folders instead of one ambiguous "Prefix" that opened a
    // Finder window with sai2.exe selected and left you guessing what you were
    // looking at.
    @objc func openSAIInWine()   { openFolder(prefixSAIDir) }     // the copy that RUNS
    /// The folder this .app sits in, with it selected. With a test build and a
    /// release side by side, "which one is this?" is answered by where it is.
    @objc func revealThisApp() {
        let p = Bundle.main.bundlePath
        NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: (p as NSString).deletingLastPathComponent)
    }
    /// Reveal the certificate itself, so "where did it actually go?" is one click.
    @objc func revealLicense() {
        guard let name = installedLicenseName(), let dir = licenseLocations().first else {
            alertUser(L("No license installed yet.\n\nUse Install… on the SAI license row. Licenses come from SYSTEMAX; this app can't provide one."))
            return
        }
        NSWorkspace.shared.selectFile("\(dir)/\(name)", inFileViewerRootedAtPath: dir)
    }
    @objc func openWinePrefix()  { openFolder(appPrefix) }        // the whole bottle
    @objc func openAppSupport()  { openFolder(appSupport()) }     // config, licence stash, recordings
    /// SAI's own brushes, textures and presets: Wine maps the prefix's Documents
    /// to the Mac's ~/Documents (see saiUserFiles in Setup.swift).
    @objc func openBrushesFolder() {
        let p = NSHomeDirectory() + "/Documents/SYSTEMAX Software Development/SAIv2/settings"
        guard FileManager.default.fileExists(atPath: p) else {
            alertUser(L("SAI's settings folder isn't there yet.\n\nStart SAI once from this app, close it, then try again. SAI makes the folder the first time it starts."))
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }
    @objc func openKofi() {
        if let u = URL(string: kofiURL) { NSWorkspace.shared.open(u) }
    }
    func openFolder(_ p: String) {
        guard FileManager.default.fileExists(atPath: p) else { alertUser(L("That folder doesn't exist yet:\n\n%@", p)); return }
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }
    // ---- health check -------------------------------------------------------
    // Verifies every moving part is actually where it has to be. This is the
    // check that would have answered "I removed some files and nothing works"
    // in one click instead of a debugging session.
    func runCapture(_ exe: String, _ args: [String], env: [String: String] = [:]) -> String {
        let p = Process(); p.executableURL = URL(fileURLWithPath: exe); p.arguments = args
        if !env.isEmpty { var e = ProcessInfo.processInfo.environment; env.forEach { e[$0] = $1 }; p.environment = e }
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        do { try p.run() } catch { return "" }
        let d = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(data: d, encoding: .utf8) ?? ""
    }
    @objc func healthCheckTapped() {
        console.string = L("Running health check… (querying the Wine registry, a few seconds)")
        subtitle.stringValue = L("Running health check…")
        DispatchQueue.global().async {
            let report = self.buildHealthReport()
            DispatchQueue.main.async {
                self.console.string = report
                self.console.scrollToEndOfDocument(nil)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(report, forType: .string)
                self.subtitle.stringValue = L("Health check done. Copied to clipboard.")
            }
        }
    }
    func buildHealthReport() -> String {
        let fm = FileManager.default
        var lines: [String] = ["=== Pen health check ===",   // en-only: the report
                               "version \(currentVersion())", ""]
        var problems = 0
        func check(_ label: String, _ ok: Bool, _ detail: String = "", fatal: Bool = true) {
            if !ok && fatal { problems += 1 }
            let mark = ok ? "OK  " : (fatal ? "FAIL" : "warn")
            lines.append("[\(mark)] \(label)\(detail.isEmpty ? "" : "  · \(detail)")")
        }

        // --- Wine
        let wine = wineBin()
        check("Wine runtime", wine != nil, wine ?? "not found in /Applications or $WINE")   // en-only: the report

        // --- source folder
        let src = savedSAIPath()
        check("SAI source folder recorded", src != nil, src ?? "none chosen")   // en-only: the report
        if let s = src {
            check("SAI source still exists", fm.fileExists(atPath: "\(s)/sai2.exe"),   // en-only: the report
                  fm.fileExists(atPath: "\(s)/sai2.exe") ? s : "missing sai2.exe at \(s)", fatal: false)   // en-only: the report
        }

        // --- prefix layout
        check("Wine prefix exists", fm.fileExists(atPath: appPrefix), appPrefix)   // en-only: the report
        check("drive_c exists", fm.fileExists(atPath: "\(appPrefix)/drive_c"))   // en-only: the report
        check("SAI2 folder in prefix", fm.fileExists(atPath: prefixSAIDir), prefixSAIDir)   // en-only: the report
        let exeAttrs = try? fm.attributesOfItem(atPath: prefixSAIExe)
        let exeSize = (exeAttrs?[.size] as? Int) ?? 0
        check("sai2.exe installed", saiInstalledInPrefix(),   // en-only: the report
              exeSize > 0 ? "\(exeSize / 1024 / 1024) MB" : "missing")
        check("install matches selected source", !prefixIsStale(),   // en-only: the report
              prefixIsStale() ? "prefix was built from: \(installedSrcPath() ?? "unknown")" : "")   // en-only: the report

        // --- the bridge
        let sysDLL = "\(appPrefix)/drive_c/windows/system32/wintab32.dll"
        check("wintab32.dll in system32", fm.fileExists(atPath: sysDLL), sysDLL)   // en-only: the report
        if let res = Bundle.main.resourcePath {
            let a = fm.contents(atPath: "\(res)/wintab32.dll")
            let b = fm.contents(atPath: sysDLL)
            if let a = a, let b = b {
                check("wintab32.dll matches this build", a == b,   // en-only: the report
                      a == b ? "" : "installed DLL differs from the one shipped in this app. Reinstall to fix", fatal: false)   // en-only: the report
            }
        }

        // --- registry
        // Read from user.reg rather than asked of wine: instant, works with Wine
        // missing, and it is the SAME read the launch path heals from — so this
        // check can never disagree with what the app actually does.
        check("Wine loads OUR wintab32 (DllOverrides)", bridgeOverrideInstalled(),   // en-only: the report
              BridgeCheck.overrideValue(inUserReg: readUserReg() ?? "")
                ?? "key not set. Wine loads its own wintab32, so SAI draws without pressure. Repair fixes it.")   // en-only: the report
        // Not fatal: SAI is usually closed when someone runs a health check, and
        // "we have never seen the far side" is not the same as "it is broken".
        let (bst, bage) = bridgeStatus()
        check("bridge seen alive inside SAI", BridgeCheck.verdict(bst, ageSeconds: bage) == .working,   // en-only: the report
              bridgeDiagnosticLine(), fatal: false)
        // Read from user.reg, i.e. what Wine will actually use, and compared
        // with the Keys tab. Not fatal: the tab's settings are written at the
        // next launch, so a difference before that is expected, not broken.
        let keys = storedKeyMapping()
        let off = keys.mismatches(againstUserReg: readUserReg() ?? "")
        check("modifier keys in Wine match the Keys tab", off.isEmpty,   // en-only: the report
              off.isEmpty ? keys.summary
                          : "differs: \(off.joined(separator: ", ")). Applied the next time SAI is launched from this app.",   // en-only: the report
              fatal: false)

        // --- licence + runtime files
        check("license (.slc) in prefix", installedLicenseName() != nil,   // en-only: the report
              installedLicenseName().map(maskedLicenseName) ?? "none (SAI can draw but not save)", fatal: false)   // en-only: the report
        check("stashed license backup", !slcFiles(in: licenseStashDir()).isEmpty,   // en-only: the report
              slcFiles(in: licenseStashDir()).map(maskedLicenseName).joined(separator: ", "), fatal: false)
        check("pressure file", fm.fileExists(atPath: "\(appPrefix)/drive_c/wt_pressure.txt"),   // en-only: the report
              "", fatal: false)

        // --- permission
        check("Input Monitoring granted", inputMonitoringGranted(),   // en-only: the report
              inputMonitoringGranted() ? "" : "System Settings → Privacy & Security → Input Monitoring")   // en-only: the report

        lines.append("")
        lines.append(problems == 0
            ? "RESULT: everything checks out."   // en-only: the report
            : "RESULT: \(problems) problem\(problems == 1 ? "" : "s") found. 'Install from scratch' fixes most of them.")   // en-only: the report
        return lines.joined(separator: "\n")
    }
    func wakeLogLineCount() -> Int {
        guard let s = try? String(contentsOfFile: "/tmp/sai-wake.log", encoding: .utf8) else { return 0 }
        return s.split(separator: "\n").count
    }
    @objc func toggleRecord() {
        if recording != nil { stopRecording(); return }
        _ = startPressureEngineOnce()      // so pen counters actually move
        recMaxPressure = 0; recPressSamples = 0
        recording = RecSnapshot(t: Date(), seq: seq, tabletPtr: g_evTabletPtr,
                                tabletMouse: g_evTabletMouse, prox: g_evProx,
                                plainMouse: g_evPlainMouse, wakeLines: wakeLogLineCount())
        recBtn.title = L("■ Stop recording")
        console.string = "● " + L("Recording… reproduce the problem now, then press Stop.")
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self = self, self.recording != nil else { return }
            let p = max(0, lastKeyP)
            if p > 0 { self.recPressSamples += 1 }
            if p > self.recMaxPressure { self.recMaxPressure = p }
        }
        RunLoop.main.add(t, forMode: .common)
        recTimer = t
        wlog("=== RECORDING STARTED ===")
    }
    func stopRecording() {
        guard let r = recording else { return }
        wlog("=== RECORDING STOPPED ===")
        recTimer?.invalidate(); recTimer = nil
        recording = nil
        recBtn.title = L("● Record session")

        let dur = Date().timeIntervalSince(r.t)
        // only the wake-log lines written during the window
        var newLines: [String] = []
        if let s = try? String(contentsOfFile: "/tmp/sai-wake.log", encoding: .utf8) {
            newLines = s.split(separator: "\n").map(String.init).dropFirst(r.wakeLines).map { $0 }
        }
        let win = g_saiWindow.isEmpty ? "none on screen"   // en-only: the report
            : "\(Int(g_saiWindow.width))x\(Int(g_saiWindow.height)) at (\(Int(g_saiWindow.minX)),\(Int(g_saiWindow.minY)))"
        let pct = Int((Double(recMaxPressure) / Double(PressureCore.maxPressure) * 100).rounded())
        // en-only: the report
        var out = """
        === Pen session recording ===
        version   \(currentVersion())      duration  \(String(format: "%.1fs", dur))
        started   \(r.t)

        --- pen ---
        samples streamed to SAI   \(seq - r.seq)
        tablet pointer events     \(g_evTabletPtr - r.tabletPtr)
        tablet-mouse events       \(g_evTabletMouse - r.tabletMouse)
        proximity changes         \(g_evProx - r.prox)
        PLAIN mouse events        \(g_evPlainMouse - r.plainMouse)
        max pressure              \(recMaxPressure)/\(PressureCore.maxPressure) (\(pct)%)
        frames with pen down      \(recPressSamples)
        pen seen this session     \(g_penEverSeen)

        --- SAI ---
        window                    \(win)
        menu strip active         \(!g_saiStrip.isEmpty)
        auto-wake enabled         \(autoWake)

        --- setup ---
        prefix                    \(appPrefix)
        sai2.exe installed        \(saiInstalledInPrefix())
        prefix stale              \(prefixIsStale())
        license                   \(installedLicenseName().map(maskedLicenseName) ?? "none")
        Input Monitoring          \(inputMonitoringGranted())

        --- wake log during recording (\(newLines.count) lines) ---
        """
        out += "\n" + (newLines.isEmpty ? "(nothing, no wake/auto-wake fired)" : newLines.joined(separator: "\n"))   // en-only: the report

        // interpretation, so the numbers mean something without reading the code
        var notes: [String] = []
        if seq - r.seq == 0 { notes.append("• No pen samples reached SAI. Either the pen wasn't used, or Input Monitoring is off.") }   // en-only: the report
        if g_evPlainMouse - r.plainMouse > 0 && g_evTabletMouse - r.tabletMouse == 0 && g_penEverSeen {
            notes.append("• Pen arrived as a PLAIN mouse. The Wacom driver demoted it: the app-switch freeze signature (issue #2).")   // en-only: the report
        }
        if recMaxPressure == 0 && seq - r.seq > 0 { notes.append("• Samples flowed but pressure never exceeded 0: hover only, no contact.") }   // en-only: the report
        if !newLines.isEmpty { notes.append("• Wake activity fired during this window (see above).") }   // en-only: the report
        if !notes.isEmpty { out += "\n\n--- notes ---\n" + notes.joined(separator: "\n") }

        console.string = out
        console.scrollToEndOfDocument(nil)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(out, forType: .string)

        let dir = appSupport() + "/recordings"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withYear, .withMonth, .withDay, .withTime]
        let path = "\(dir)/session-\(f.string(from: r.t).replacingOccurrences(of: ":", with: "-")).log"
        try? out.write(toFile: path, atomically: true, encoding: .utf8)
        subtitle.stringValue = L("Recording saved + copied to clipboard.")
    }
    /// One button for someone with a problem, and deliberately NOT behind
    /// Developer mode.
    ///
    /// Every fact an issue needs, in a single paste: what this build is, what is
    /// installed where, whether Wine loads OUR wintab32 or its own, what the
    /// bridge last reported from inside SAI, and the tail of the log. #29 took
    /// two rounds of questions to establish things that are all in here, and the
    /// person reporting it could not have found them: they were behind a switch
    /// marked Developer.
    @objc func copyProblemReport() {
        subtitle.stringValue = L("Collecting the report…")
        DispatchQueue.global().async {
            var out = self.diagnosticsText()
            out += "\n\n" + self.buildHealthReport()
            if let log = try? String(contentsOfFile: "/tmp/sai-wake.log", encoding: .utf8) {
                let tail = log.components(separatedBy: .newlines).suffix(60)
                    .joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !tail.isEmpty { out += "\n\n=== recent log ===\n" + tail }   // en-only: the report
            }
            // The account name goes no further than this machine: everything
            // below is written to be pasted into a public issue. Advanced has a
            // switch for the case where a full path is the thing being
            // diagnosed, and it is on unless someone turned it off.
            let safe = reportRedactEnabled()
                ? ReportCore.redactHome(out, home: NSHomeDirectory()) : out
            DispatchQueue.main.async {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(safe, forType: .string)
                self.subtitle.stringValue = L("Report copied to the clipboard.")
                alertUser(L("Copied.\n\nPaste it into your bug report. It says what this build is, what is installed, whether Wine loads our pressure bridge, and what SAI last received."))
            }
        }
    }

    @objc func copyDiagnostics() {
        // Asks wine its version and lipo the binary's architectures, so it does
        // not belong on the main thread.
        DispatchQueue.global().async {
            let raw = self.diagnosticsText()
            let text = reportRedactEnabled()
                ? ReportCore.redactHome(raw, home: NSHomeDirectory()) : raw
            DispatchQueue.main.async {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                alertUser(L("Diagnostics copied to the clipboard:") + "\n\n" + text)
            }
        }
    }

    /// Read a sysctl string, e.g. "hw.model" -> "Mac14,10".
    func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    func sysctlInt(_ name: String) -> Int? {
        var v: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &v, &size, nil, 0) == 0 else { return nil }
        return Int(v)
    }

    /// The machine, in the terms that decide what can go wrong here.
    ///
    /// Apple Silicon vs Intel is not idle curiosity: Wine Staging for macOS is
    /// an x86_64 build, so on Apple Silicon it runs under Rosetta, and Apple has
    /// said Rosetta will be cut back. A report that says which one it is, and
    /// what architectures the wine binary actually contains, answers that
    /// without a round of questions.
    func machineLines() -> [String] {
        var out: [String] = []
        let model = sysctlString("hw.model") ?? "?"
        let cpu = sysctlString("machdep.cpu.brand_string") ?? "?"
        #if arch(arm64)
        let appArch = "arm64"
        #elseif arch(x86_64)
        let appArch = "x86_64"
        #else
        let appArch = "?"
        #endif
        let translated = (sysctlInt("sysctl.proc_translated") ?? 0) == 1
        out.append("Mac: \(model) · \(cpu)")
        out.append("this app: \(appArch)\(translated ? " (running under Rosetta)" : "")")   // en-only: the report
        if let w = wineBin() {
            // Whether it STARTS, and if not why: "version unknown" was all a
            // report said about an Intel Wine on an Apple chip without Rosetta.
            let archs = runCapture("/usr/bin/lipo", ["-archs", w]).trimmingCharacters(in: .whitespacesAndNewlines)
            out.append(WineStartCore.wineReportLine(checkWineStarts(w, reuse: false), archs: archs))
        }
        if let line = WineStartCore.rosettaReportLine(WineStartCore.rosettaInstalled()) { out.append(line) }
        let tablets = detectTablets()
        out.append("tablets: " + (tablets.isEmpty ? "none detected"   // en-only: the report
            : tablets.map { t in
                let range = t.fullScale.map { "\($0 + 1) levels" } ?? "range not reported"   // en-only: the report
                return "\(t.name) [\(t.transport)] \(range)"
              }.joined(separator: ", ")))
        out.append("pressure levels in use: \(PressureCore.maxPressure + 1)")   // en-only: the report
        return out
    }

    func diagnosticsText() -> String {
        let fm = FileManager.default
        var os = ProcessInfo.processInfo.operatingSystemVersionString
        os = os.replacingOccurrences(of: "Version ", with: "")
        let lines = [
            "Pen \(currentVersion())",   // en-only: the report
            "macOS: \(os)",
        ] + machineLines() + [
            "Wine path: \(wineBin() ?? "NOT FOUND")",   // en-only: the report
            "Prefix: \(appPrefix)  (exists: \(fm.fileExists(atPath: appPrefix)))",   // en-only: the report
            "SAI source: \(savedSAIPath() ?? "none")",   // en-only: the report
            "SAI installed from: \(installedSrcPath() ?? "unknown")",   // en-only: the report
            "sai2.exe in prefix: \(saiInstalledInPrefix())",   // en-only: the report
            "prefix stale: \(prefixIsStale())",   // en-only: the report
            "license: \(installedLicenseName().map(maskedLicenseName) ?? "none")",
            // "the file is there" was the ONLY thing this used to say about the
            // bridge, and #29 was a machine where the file was there, correct,
            // and never loaded. The next two lines are the ones that answer it.
            "wintab32.dll: \(fm.fileExists(atPath: "\(appPrefix)/drive_c/windows/system32/wintab32.dll")) (\(bridgeDLLMatchesApp() ? "matches this app" : "DIFFERENT from this app, Repair"))",   // en-only: the report
            "DLL override: \(BridgeCheck.overrideValue(inUserReg: readUserReg() ?? "") ?? "MISSING, Wine loads its own wintab32")",   // en-only: the report
            "bridge in SAI: \(bridgeDiagnosticLine())",   // en-only: the report
            "Input Monitoring: \(inputMonitoringGranted())",   // en-only: the report
            "auto-wake: \(autoWake)",   // en-only: the report
            "keys: \(storedKeyMapping().summary)"
                + (storedKeyMapping().mismatches(againstUserReg: readUserReg() ?? "").isEmpty
                   ? "" : " (Wine has something else until SAI is relaunched)"),   // en-only: the report
        ]
        return lines.joined(separator: "\n")
    }
}

/// Advanced › Support on Ko-fi.
let kofiURL = "https://ko-fi.com/ametrien"
