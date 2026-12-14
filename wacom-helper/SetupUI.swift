// SetupUI.swift — the Setup tab and the first-run flow: choosing a SAI folder,
// installing Wine, granting Input Monitoring, reinstalling, uninstalling.
//
// Moved out of main.swift unchanged. It is the largest tab because it is the one
// somebody uses once and then never again, and every step of it can fail in a way
// that needs explaining rather than a spinner.
//
// The destructive half of the uninstall is performUninstall, kept separate from
// the dialogs above it so the tests can drive it against a throwaway install.

import AppKit
import Foundation

extension SetupController {

    @objc func updateSAITapped() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L("Update")
        panel.message = L("Choose the folder containing the newer sai2.exe")
        if let cur = installedSrcPath() {
            panel.directoryURL = URL(fileURLWithPath: (cur as NSString).deletingLastPathComponent)
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }

        if saiWindowIsOpen() {
            alertUser(L("Quit SAI first. Its files are in use while it runs."))
            return
        }
        if let problem = updateSAIFromFolder(url.path) {
            alertUser(problem)
        } else {
            alertUser(L("SAI updated.\n\nYour licence, brushes and preferences were kept."))
        }
        refresh(); applyLayout()
    }
    @objc func extraTapped(_ sender: NSButton) {
        reqs[sender.tag].extraAction?()
    }
    @objc func fixTapped(_ sender: NSButton) {
        reqs[sender.tag].fix()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.refresh() }
    }
    /// Find folders that actually contain sai2.exe, so we can OFFER the right
    /// one instead of dropping the user into a blank file picker and hoping they
    /// remember where they unzipped it. Spotlight first (instant, whole disk),
    /// with a shallow scan of the usual places as a fallback when Spotlight is
    /// disabled or the folder isn't indexed.
    func findSAIFolders() -> [String] {
        var out: [String] = []
        func consider(_ dir: String) {
            guard FileManager.default.fileExists(atPath: "\(dir)/sai2.exe") else { return }
            guard !dir.hasPrefix(appPrefix) else { return }     // our own copy: a destination, not a source
            guard !out.contains(dir) else { return }
            out.append(dir)
        }
        for line in runCapture("/usr/bin/mdfind", ["kMDItemFSName == 'sai2.exe'"]).split(separator: "\n") {   // en-only: a Spotlight query
            consider((String(line) as NSString).deletingLastPathComponent)
        }
        if out.isEmpty {
            let home = NSHomeDirectory()
            let roots = ["\(home)/Documents", "\(home)/Downloads", "\(home)/Desktop",
                         "\(home)/Applications", "/Applications"]
            for root in roots {
                consider(root)
                for sub in ((try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []) {
                    consider("\(root)/\(sub)")
                }
            }
        }
        return out
    }
    func chooseSAI() {
        // Suggest what we found before opening a picker.
        let found = findSAIFolders()
        if let best = found.first {
            let shown = (best as NSString).abbreviatingWithTildeInPath
            if found.count == 1 {
                // The folder name goes through osaQuote: a quote in it would
                // otherwise end the AppleScript string, and the dialog would
                // fail to compile and never appear (OsaQuote.swift).
                let c = osa(dialogScript(L("Found SAI here:\n\n%@\n\nUse this folder?", shown),
                                         buttons: [L("Choose another…"), L("Use this folder")], default: L("Use this folder")))
                if c == L("Use this folder") { adoptSAIFolder(best); return }
            } else {
                // several installs — let the user pick which one
                let items = found.map { osaQuote(($0 as NSString).abbreviatingWithTildeInPath) }.joined(separator: ", ")
                if let picked = osa("choose from list {\(items)} with prompt \(osaQuote(L("Found more than one SAI folder. Pick the one to use:"))) "
                                    + "OK button name \(osaQuote(L("Use this folder"))) cancel button name \(osaQuote(L("Choose another…")))"),
                   picked != "false" {
                    let full = found.first { ($0 as NSString).abbreviatingWithTildeInPath == picked }
                    if let f = full { adoptSAIFolder(f); return }
                }
            }
        }
        if found.isEmpty {
            // No SAI anywhere: say where it comes from before the picker
            // (SetupAdvice.noSAIFound). "Cancel" ends it, as before.
            let c = osa(SetupAdvice.noSAIDialogScript)
            if c == L("Open official site") { openOfficialSAISite(); return }
            guard c == L("Choose folder…") else { return }
        }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false
        // Open the picker somewhere useful rather than at the last-used folder.
        panel.directoryURL = URL(fileURLWithPath: (found.first as NSString?)?.deletingLastPathComponent
                                 ?? savedSAIPath().map { ($0 as NSString).deletingLastPathComponent }
                                 ?? NSHomeDirectory() + "/Documents")
        panel.prompt = L("Choose")
        panel.message = found.isEmpty
            ? L("Select your SAI Ver.2 folder (the one containing sai2.exe)")
            : L("Select your SAI Ver.2 folder (we found one at %@)", (found[0] as NSString).abbreviatingWithTildeInPath)
        if panel.runModal() == .OK, let url = panel.url {
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("sai2.exe").path) {
                adoptSAIFolder(url.path)
            } else {
                alertUser(L("That folder doesn't contain sai2.exe. Pick the folder that directly contains sai2.exe."))
            }
        }
        refresh()
    }
    /// Record a chosen source folder and, if the prefix already holds a
    /// different build, offer to apply it now. Picking a folder used to change
    /// nothing but a label (issue #11).
    func adoptSAIFolder(_ path: String) {
        saveSAIPath(path)
        // If their folder already holds a certificate, say so now rather than
        // leaving them to hunt for a file they clearly already have.
        if let lic = adoptLicenseFromSourceFolder(path) {
            let where_ = installedLicenseName() != nil
                ? L("It's installed in every folder SAI might read it from, and saved so a rebuild can restore it.")
                : L("Saved. It installs automatically when SAI is set up.")
            alertUser(L("License detected ✅\n\n%@ was already in the folder you picked.", maskedLicenseName(lic)) + "\n\n" + where_)
        }
        if saiInstalledInPrefix() && prefixIsStale() {
            let c = osa(dialogScript(L("Copy this SAI into the Wine prefix now?\n\nSAI runs from a copy inside %@. Until it's copied, SAI will keep running the previous version.",
                                       (prefixSAIDir as NSString).abbreviatingWithTildeInPath),
                                     buttons: [L("Later"), L("Reinstall now")], default: L("Reinstall now")))
            if c == L("Reinstall now") { doReinstall(mode: .repair) }
        }
        refresh()
    }
    /// Is this copy ad-hoc signed? If so macOS will never prompt for Input
    /// Monitoring, because there's no durable identity to attach the grant to.
    /// `codesign` reports on stderr, hence the merged capture.
    func isAdHocSigned() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        p.arguments = ["-dv", Bundle.main.bundlePath]
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
        do { try p.run() } catch { return false }
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        p.waitUntilExit()
        return out.contains("adhoc")
    }
    /// Make macOS ask again. Once Input Monitoring has been answered for an app
    /// identity, `IOHIDRequestAccess` silently returns the cached answer forever
    /// and the only route left is hunting the app down in a file picker.
    /// `tccutil reset` clears the entry so the native prompt fires again.
    ///
    /// Deliberately narrow and deliberately not silent: it targets THIS app's
    /// bundle id only (never a blanket reset), it can only REMOVE a grant —
    /// never add one, you still approve in System Settings — and it asks first.
    @objc func resetOwnPermission() {
        // No fallback identifier: tccutil with a guessed one would clear the
        // wrong entry, or nothing, and say neither.
        guard let bid = Bundle.main.bundleIdentifier else {
            alertUser(L("Couldn't work out which permission entry to clear.")); return
        }
        let c = osa(dialogScript(L("Make macOS ask for Input Monitoring again?\n\nThis clears only this app's own permission entry, so the system prompt reappears.\n\nYou still approve it in System Settings. The app will relaunch."),
                                 buttons: [L("Cancel"), L("Reset & ask again")], default: L("Reset & ask again"),
                                 cancel: L("Cancel"), icon: "caution"))
        guard c == L("Reset & ask again") else { return }
        _ = runCapture("/usr/bin/tccutil", ["reset", "ListenEvent", bid])
        // The prompt only fires on a fresh launch, so bounce ourselves. Through
        // endRecordingAndExit, never a bare exit(): see there for why.
        endRecordingAndExit(relaunch: true)
    }
    /// Granting Input Monitoring means finding this app in a file picker, which
    /// is the fiddliest step in the whole setup. Do the finding FOR the user:
    /// open the right Settings pane, reveal the app in Finder so it can be
    /// dragged straight in, and put its path on the clipboard to paste.
    /// A dialog that belongs to THIS app.
    ///
    /// alertUser() goes through osascript, and an osascript dialog belongs to
    /// osascript: it can open behind the window you just clicked in. Fine for an
    /// afterthought, useless for instructions someone is waiting on — Grant and
    /// Update now both looked like buttons that did nothing, while their
    /// explanation sat behind the window.
    /// This copy's name for the Input Monitoring steps, quoted. Pen, or Pen and
    /// the old file name for a copy that updated itself (appNamesForInstructions).
    func ourAppNames() -> String {
        appNamesForInstructions(bundleName: Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String,
                                bundlePath: Bundle.main.bundlePath)
    }

    func appAlert(_ text: String, title: String = "Pen") {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.alertStyle = .informational
        a.runModal()
    }

    @objc func grantInputMonitoring() {
        // Keep this DUMB and linear: request, open the right Settings pane, help
        // the user find the app. An earlier version branched into "reset and
        // relaunch" first and returned early — which meant Grant stopped opening
        // Settings at all and just bounced the app back to this same dialog.
        // Opening Settings is the step that actually works; never skip it.
        // ("Ask again" still exists as its own button for the genuinely stuck
        // case, but it is not on the path of the normal Grant flow.)
        let appPath = Bundle.main.bundlePath
        // Already granted: the same two windows are still useful — this is where
        // the leftovers from older builds are turned off — but the instructions
        // for granting would be nonsense, so it says the other thing instead.
        if inputMonitoringGranted() {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appPath)])
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
            appAlert(L("This app already has Input Monitoring, and the pen is being read.\n\n"
                + "The list that just opened shows every build of this app separately, as Pen or by its old name, SAI Pen Pressure. "
                + "Only the one at the path below is live. The others can be turned off or removed with −.\n\n"
                + "The live one is at:\n%@", appPath))
            return
        }
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)      // no-op if already answered
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(appPath, forType: .string)
        // Finder first, Settings second: whichever opens last is the one in front,
        // and the list is where the work happens. Our own dialog comes after
        // both, because it is the only one that explains what to do with them.
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appPath)])
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
        let names = ourAppNames()
        appAlert(L("Turn ON %1$@ in the list that just opened.\n\n"
            + "If it isn't listed, click + and either:\n"
            + "  • drag %1$@ from the Finder window that just opened, or\n"
            + "  • press ⇧⌘G and paste (⌘V). The path is already on your clipboard.\n\n"
            + "This app's path:\n%2$@\n\n"
            + "Tip: older builds have their own entries, as Pen or by the old name, SAI Pen Pressure. "
            + "Only the one at the path above is this build. Turn off or remove the others.", names, appPath))
    }
    @objc func openOfficialSAISite() {
        if let u = URL(string: SetupController.saiOfficialURL) { NSWorkspace.shared.open(u) }
    }
    func chooseLicense() {
        if installedLicenseName() == nil {
            let c = osa(dialogScript(L("You need your own SAI license certificate (.slc).\n\nPaintTool SAI is commercial software by SYSTEMAX. Buy a license and download your .slc from the official site. This app is not affiliated with SYSTEMAX and cannot supply or activate a license.\n\nIt only copies a .slc you already own into the folder SAI reads."),
                                     buttons: [L("Cancel"), L("Open official site"), L("I have my .slc")],
                                     default: L("I have my .slc"), cancel: L("Cancel")))
            if c == L("Open official site") { openOfficialSAISite(); return }
            if c != L("I have my .slc") { return }
        }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false; panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.prompt = L("Install")
        panel.message = L("Select your SAI license certificate (.slc)")
        // .slc isn't a registered system type, so filter loosely and validate the
        // extension ourselves — a hard UTType filter can grey out the real file.
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard url.pathExtension.lowercased() == "slc" else {
            alertUser(L("That isn't a .slc certificate:\n\n%@\n\nPick the sai-*.slc file you downloaded from SYSTEMAX.", url.lastPathComponent))
            return
        }
        if installLicenseFile(url.path) {
            // Show the REAL paths. SAI reads the certificate from a different
            // folder depending on the build, so "installed" alone doesn't tell
            // you whether the build you run will actually find it.
            let paths = licenseLocations()
                .map { "  \(($0 as NSString).abbreviatingWithTildeInPath)/\(url.lastPathComponent)" }
                .joined(separator: "\n")
            alertUser(L("License installed. Copied to both places SAI might read it:\n\n%@\n\n"
                + "Older SAI builds read it next to sai2.exe; the 2026-07-12 \"Major Renovated\" preview reads it from settings/. "
                + "Copying both means whichever build you run finds it.\n\n"
                + "Quit SAI completely and relaunch for it to take effect (closing the window isn't enough).", paths))
        } else {
            alertUser(L("Couldn't copy the license into the Wine prefix. Check that %@ is writable, then try again.",
                        (prefixSAIDir as NSString).abbreviatingWithTildeInPath))
        }
        refresh()
    }
    // ---- reinstall / repair (issue #10) -------------------------------------
    func reinstallMenu() {
        guard let wine = wineBin() else {
            alertUser(L("Wine isn't installed yet. Install it first (top row).")); return
        }
        guard savedSAIPath() != nil else { chooseSAI(); return }
        _ = wine
        let prefix = (appPrefix as NSString).abbreviatingWithTildeInPath
        let c = osa(dialogScript(L("How much do you want to reinstall?\n\n• Repair: copy SAI and the pressure bridge back into the existing Wine prefix. Keeps your license and Wine settings. Try this first.\n\n• Full rebuild: delete %@ entirely and build it from scratch. Use this if the prefix is damaged. Your license is saved and put back automatically.", prefix),
                                 buttons: [L("Cancel"), L("Full rebuild…"), L("Repair")], default: L("Repair"),
                                 cancel: L("Cancel"), icon: "caution"))
        if c == L("Repair") { doReinstall(mode: .repair) }
        if c == L("Full rebuild…") {
            let ok = osa(dialogScript(L("Delete and rebuild %@?\n\nEverything in that folder is removed, including anything you put there by hand. SAI is copied in again from your source folder, and your saved license is restored.", prefix),
                                      buttons: [L("Cancel"), L("Rebuild")], default: L("Cancel"), cancel: L("Cancel"), icon: "caution"))
            if ok == L("Rebuild") { doReinstall(mode: .rebuild) }
        }
    }
    // ONE button: a true factory reset. Wipes the prefix, FORGETS every
    // remembered path, optionally removes Wine, then starts setup from zero.
    // Deliberately keeps the licence stash — re-buying a certificate is not a
    // reasonable price for "reinstall", and it's the one thing we can't recreate.
    @objc func installFromScratch() {
        let hadWine = wineBin() != nil
        let ours = wineInstalledByUs()
        let c = osa(dialogScript(L("Reset everything and start over?\n\nThis will:\n\n"
                                   + "• delete %@ (the whole Wine prefix)\n• forget your saved SAI folder\n• forget which build was installed\n"
                                   + "• KEEP your saved license, and put it back afterwards\n\n"
                                   + "Then it asks you to pick your SAI folder again and rebuilds from scratch. Takes about a minute.",
                                   (appPrefix as NSString).abbreviatingWithTildeInPath),
                                 buttons: [L("Cancel"), L("Reset everything")], default: L("Cancel"), cancel: L("Cancel"), icon: "caution"))
        guard c == L("Reset everything") else { return }

        // Wine is shared with any other Windows app you run, so never remove it
        // silently. If WE installed it for SAI we say so and default to removing;
        // otherwise we default to keeping it.
        var removeWine = false
        if hadWine {
            let q = ours
                ? L("Also remove Wine?\n\nThis app installed Wine Staging for SAI, so removing it should be safe. It goes to the Trash and you can reinstall it from this window anytime.")
                : L("Also remove Wine?\n\nWine Staging was not installed by this app; you may be using it for other Windows programs. Keeping it is the safe choice.")
            let def = ours ? L("Move Wine to Trash") : L("Keep Wine")
            let w = osa(dialogScript(q, buttons: [L("Keep Wine"), L("Move Wine to Trash")], default: def, icon: "caution"))
            removeWine = (w == L("Move Wine to Trash"))
        }

        // --- wipe -------------------------------------------------------------
        try? FileManager.default.removeItem(atPath: appPrefix)
        try? FileManager.default.removeItem(atPath: appSupport() + "/config.txt")
        try? FileManager.default.removeItem(atPath: appSupport() + "/installed-src.txt")
        if removeWine {
            try? FileManager.default.trashItem(at: URL(fileURLWithPath: "/Applications/Wine Staging.app"), resultingItemURL: nil)
            try? FileManager.default.removeItem(atPath: appSupport() + "/wine-ours.txt")
        }
        refresh()

        if removeWine || wineBin() == nil {
            alertUser(L("Reset done. Everything was removed.\n\nInstall Wine again from this window, then pick your SAI folder and Launch. Your license is saved and will be restored automatically."))
            return
        }
        // --- rebuild ----------------------------------------------------------
        chooseSAI()                                   // forgotten on purpose: ask again
        guard savedSAIPath() != nil else {
            alertUser(L("Reset done. Choose your SAI folder in this window whenever you're ready. Your license is saved and will be restored."))
            return
        }
        doReinstall(mode: .rebuild)
    }
    /// Drive the bar across one setup step (issue #28).
    ///
    /// `wineboot` produces nothing we can parse and takes about a minute, so
    /// there is no real percentage to show. Instead the bar approaches the
    /// step's end asymptotically — fast at first, slower as it goes — and
    /// **never arrives on its own**: only the next step (or completion) moves
    /// it past `to`. So it always looks alive, and it never claims progress it
    /// hasn't actually observed. A step that overruns its estimate keeps
    /// creeping, ever more slowly, instead of sitting at 100% and lying.
    func setupStep(from: Double, to: Double, label: String, expected: Double) {
        setupTimer?.invalidate()
        wineRow.isHidden = false
        wineLabel.stringValue = label
        wineBar.value = CGFloat(from)
        applyLayout()
        let started = Date()
        setupTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.wineBar.value = CGFloat(PressureCore.setupCreep(
                from: from, to: to,
                elapsed: Date().timeIntervalSince(started), expected: expected))
        }
        RunLoop.main.add(setupTimer!, forMode: .common)   // keep ticking during menu tracking
    }
    func setupFinished(_ ok: Bool) {
        setupTimer?.invalidate(); setupTimer = nil
        wineBar.value = ok ? 1 : 0
        wineLabel.stringValue = ok ? L("Done ✅") : L("Setup failed.")
        DispatchQueue.main.asyncAfter(deadline: .now() + (ok ? 2 : 4)) { [weak self] in
            self?.wineRow.isHidden = true; self?.applyLayout()
        }
    }
    /// Pull the last "NN.N%" out of a curl progress-bar chunk.
    /// A line from install-wine.sh, shown on Setup's Wine row and in the Wine
    /// card (what it means: WineStatusCore.installProgress).
    func handleWineLine(_ line: String) {
        DispatchQueue.main.async {
            guard let p = WineStatusCore.installProgress(line: line, name: self.wineInstallName) else { return }
            self.showWineProgress(p.text, fraction: p.fraction)
        }
    }
    /// Setup's "Install Wine". Picks the build first (wineInstallTarget), then
    /// installs it and, for 11.16, adds our patch, unless the user removed the
    /// patch earlier. The launch would add it too; doing it here means
    /// Advanced › Wine is right from the start.
    @objc func installWineInApp() {
        guard wineProc == nil, !wineChoosing else { return }
        wineChoosing = true
        wineRow.isHidden = false
        wineBar.value = 0
        showWineProgress(L("Finding the right Wine…"), fraction: nil)
        DispatchQueue.global(qos: .userInitiated).async {
            let t = wineInstallTarget()
            DispatchQueue.main.async {
                self.wineChoosing = false
                wlog("wine install: Wine Staging \(t.version.text)\(t.patch ? " plus our patch" : ", fix built in")")
                self.afterWineInstall = { [weak self] in
                    if t.patch, winePatchWanted(), let wine = wineBin() {
                        syncWineMacDriver(wine, wantPatched: true)
                    }
                    self?.refreshWineSection()
                }
                self.installWineInApp(url: t.url, name: "Wine Staging \(t.version.text)")   // en-only: a name
            }
        }
    }

    /// `url`: the Gcenx build to install. nil leaves the choice to
    /// install-wine.sh, which takes the newest: only for running it by hand.
    /// `name`: what it is, "Wine Staging 11.23", shown while it downloads.
    func installWineInApp(url: String?, name: String? = nil) {
        guard wineProc == nil else { return }
        wineInstallName = name
        wlog("wine install: downloading " + (url.map { ($0 as NSString).lastPathComponent } ?? "the newest build"))
        guard let sh = Bundle.main.resourcePath.map({ "\($0)/install-wine.sh" }),
              FileManager.default.fileExists(atPath: sh) else {
            wineRow.isHidden = true; applyLayout()
            _ = putBackTrashedWine()
            installWineViaTerminal(); finishWineInstall(false); return
        }
        markWineInstalledByUs()
        wineRow.isHidden = false
        wineBar.value = 0
        showWineProgress(L("Starting…"), fraction: 0)

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [sh]
        if let url = url {
            var env = ProcessInfo.processInfo.environment
            env["WINE_URL"] = url
            p.environment = env
        }
        let pipe = Pipe()
        p.standardOutput = pipe; p.standardError = pipe
        wineOutBuf = ""
        wineInstallOutput = ""
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            guard let self = self else { return }
            let d = h.availableData
            guard !d.isEmpty, let s = String(data: d, encoding: .utf8) else { return }
            self.wineOutBuf += s
            self.wineInstallOutput = String((self.wineInstallOutput + s).suffix(20_000))
            // curl redraws its bar with \r, so split on BOTH terminators and treat
            // the trailing partial chunk as a live progress line.
            let parts = self.wineOutBuf.components(separatedBy: CharacterSet(charactersIn: "\r\n"))
            self.wineOutBuf = parts.last ?? ""
            for l in parts.dropLast() { self.handleWineLine(l) }
            self.handleWineLine(self.wineOutBuf)
        }
        p.terminationHandler = { [weak self] _ in
            pipe.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.wineProc = nil
                let ok = wineBin() != nil
                // Update Wine moved the old Wine to the Trash first: put it back
                // when the new one did not arrive (WineUI.confirmAndInstall).
                // Decided after `ok`, which is about the NEW Wine.
                let restored = ok ? self.forgetTrashedWine() : self.putBackTrashedWine()
                self.wineLabel.stringValue = ok ? L("Wine installed ✅")
                    : restored ? L("Wine update failed. Your previous Wine is back.")
                    : L("Wine install failed. See the message for what to do.")
                self.wineInstallName = nil
                if !ok { self.endWineProgress(); self.refreshWineSection() }
                if ok { self.afterWineInstall?() }
                self.afterWineInstall = nil
                self.wineBar.value = ok ? 1 : 0
                self.refresh()
                // Installed is not the same as able to start: on an Apple chip
                // without Rosetta it is not. Find out now, while the person is
                // looking at this row, rather than at Launch.
                // The line then names the Wine that was really installed, from
                // its own `wine --version`, and stays a few seconds to be read.
                if ok, let w = wineBin() {
                    DispatchQueue.global().async {
                        let ver = wineVersionString(w)
                        wlog("wine install: installed " + (ver ?? "a Wine that gives no version"))
                        let r = checkWineStarts(w, reuse: false)
                        wlog("wine install: the new Wine " + (r.problem.map { "DOES NOT START, \($0)" } ?? "starts"))
                        DispatchQueue.main.async {
                            self.wineLabel.stringValue = WineStatusCore.installedLine(versionOutput: ver) + " ✅"
                            self.refresh()
                            if let p = r.problem { self.offerWineStartFix(p) }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                                self.wineRow.isHidden = true; self.applyLayout()
                            }
                        }
                    }
                }
                if !ok {
                    // Say what was tried and why it failed, and how to install by
                    // hand, with the Terminal command in a field it can be copied
                    // from. On a 404 (Gcenx renamed its files again) running the
                    // same download in Terminal would only fail the same way, so
                    // the releases page is the default there.
                    let out = self.wineInstallOutput
                    let kind = WineStatusCore.installFailureKind(output: out)
                    wlog("wine install: FAILED (\(kind)) \(url ?? "the newest build")")
                    let text = WineStatusCore.installFailureText(url: url, output: out,
                                                                 previousWineRestored: restored)
                    NSApp.activate(ignoringOtherApps: true)
                    let c = osa(WineStatusCore.failureDialogScript(text: text, gone: kind == .gone))
                    if c == L("Open releases page") { NSWorkspace.shared.open(URL(string: WineStatusCore.releasesPage)!) }
                    if c == L("Try in Terminal") { installWineViaTerminal() }
                }
                // Last, after the dialog: automatic setup carries on or stops here.
                self.finishWineInstall(ok)
            }
        }
        do { try p.run(); wineProc = p } catch {
            _ = putBackTrashedWine()
            wineRow.isHidden = true; installWineViaTerminal(); finishWineInstall(false)
        }
    }

    /// Update Wine moved the old Wine to the Trash before the download
    /// (WineUI.confirmAndInstall says why). The new one did not arrive: put
    /// the old one back, unless a Wine is there after all. On EVERY way an
    /// install can end without Wine, not only when the script ran and failed.
    func putBackTrashedWine() -> Bool {
        defer { wineTrashedCopy = nil }
        guard let old = wineTrashedCopy else { return false }
        let back = WineTrash.putBack(old, to: "/Applications/Wine Staging.app")
        wlog("wine install: previous Wine put back from the Trash: \(back)")
        return back
    }
    /// The new Wine is there: the old one stays in the Trash.
    func forgetTrashedWine() -> Bool { wineTrashedCopy = nil; return false }
    // ---- automatic setup ----------------------------------------------------
    // Walks every required step in order and does each one itself, pausing only
    // where macOS or a licence genuinely needs a human. Replaces "read five rows,
    // work out which button to press, repeat".
    @objc func autoSetup() {
        guard !autoRunning else { return }
        autoRunning = true
        autoBtn.isEnabled = false
        DispatchQueue.global().async { self.autoSteps() }
    }
    func step(_ n: Int, _ msg: String) {
        DispatchQueue.main.async { self.subtitle.stringValue = L("Step %d/5: %@", n, msg) }
    }
    /// Run a main-thread UI call from the background and wait for its result.
    func onMain<T>(_ work: @escaping () -> T) -> T {
        if Thread.isMainThread { return work() }
        var out: T!
        DispatchQueue.main.sync { out = work() }
        return out
    }
    func autoSteps() {
        defer { DispatchQueue.main.async { self.autoRunning = false; self.autoBtn.isEnabled = true; self.refresh() } }

        // 1 — Wine
        if wineBin() == nil {
            step(1, L("installing Wine…"))
            let go = onMain { osa(dialogScript(L("Automatic setup will now install Wine.\n\nIt's a download of about 250 MB. Its progress shows on the Wine row, and setup carries on by itself when it's done."),
                                               buttons: [L("Cancel"), L("Install Wine")], default: L("Install Wine"), cancel: L("Cancel"))) }
            guard go == L("Install Wine") else { return }
            // THE TRAP: this used to start install-wine.sh in Terminal and then
            // look for Wine every 2 s for up to 20 minutes. When the download
            // failed in seconds (Gcenx renamed its files on 2026-11-30), or
            // Terminal never opened, the window still said "waiting for Wine to
            // finish installing" for 20 minutes. Now it is the same in-app
            // install as Setup's button: it reports back when it ends, and a
            // failure stops here at once, after its own dialog has said why and
            // how to install Wine by hand. A stalled download ends too: curl
            // gives up after 60 s at under 1 KB/s (install-wine.sh).
            let done = DispatchSemaphore(value: 0)
            var installed = false
            onMain {
                self.wineInstallDone = { ok in installed = ok; done.signal() }
                self.installWineInApp()
            }
            done.wait()
            guard installed, wineBin() != nil else {
                wlog("auto setup: stopped, Wine did not install")
                step(1, L("stopped: Wine is not installed"))
                return
            }
        }
        guard let wine = wineBin() else { return }
        // Wine is there; does it start? (WineStartCore.swift) Nothing after
        // this step can work if it does not, so stop here and say why.
        if let p = checkWineStarts(wine).problem {
            wlog("auto setup: stopped, Wine does not start: \(p)")
            onMain { self.offerWineStartFix(p) }
            return
        }

        // 2 — SAI source folder
        if savedSAIPath() == nil {
            step(2, L("finding your SAI folder…"))
            let found = onMain { self.findSAIFolders() }
            if found.count == 1 {
                let c = onMain { osa(dialogScript(L("Found SAI here:\n\n%@\n\nUse this folder?", (found[0] as NSString).abbreviatingWithTildeInPath),
                                                  buttons: [L("Choose another…"), L("Use this folder")], default: L("Use this folder"))) }
                if c == L("Use this folder") { onMain { saveSAIPath(found[0]) } } else { onMain { self.chooseSAI() } }
            } else {
                onMain { self.chooseSAI() }
            }
            guard savedSAIPath() != nil else {
                onMain { alertUser(L("Automatic setup stopped: no SAI folder chosen.\n\nRun it again whenever you're ready. It resumes from here.")) }
                return
            }
        }
        guard let src = savedSAIPath() else { return }

        // 3 — build the prefix
        if !saiInstalledInPrefix() || prefixIsStale() {
            step(3, L("building the Wine prefix and copying SAI… (about a minute)"))
            // performSetup has already said why, in its own words (the folder is
            // gone, no sai2.exe, Wine does not start, no disk space). A second
            // dialog saying "check the SAI folder" was wrong for most of those.
            guard performSetup(src, wine, mode: .ensure, quiet: true) else {
                wlog("auto setup: stopped, the Wine prefix was not built")
                step(3, L("stopped: see the message for why"))
                return
            }
        }

        // 4 — licence
        if installedLicenseName() == nil {
            step(4, L("installing your license…"))
            let c = onMain { osa(dialogScript(L("Do you have your SAI license file (.slc)?\n\nSAI runs and draws without it, but can't save. Licenses come from SYSTEMAX; this project is not affiliated with them and cannot provide one."),
                                              buttons: [L("Skip for now"), L("Open official site"), L("I have my .slc")], default: L("I have my .slc"))) }
            if c == L("Open official site") { onMain { self.openOfficialSAISite() } }
            else if c == L("I have my .slc") { onMain { self.chooseLicense() } }
        }

        // 5 — permission
        if !inputMonitoringGranted() {
            step(5, L("granting Input Monitoring…"))
            onMain { self.grantInputMonitoring() }
            var waited = 0
            while !inputMonitoringGranted() && waited < 180 {
                Thread.sleep(forTimeInterval: 2); waited += 2
            }
        }

        // done
        let ok = wineBin() != nil && saiInstalledInPrefix() && inputMonitoringGranted()
        DispatchQueue.main.async {
            self.subtitle.stringValue = ok ? L("All set. Click Launch.") : L("Almost there. Finish the red items below.")
            let lic = installedLicenseName() == nil ? "\n\n" + L("No license installed yet. SAI will run but can't save.") : ""
            alertUser(ok
                ? L("Setup complete.\n\nSAI is installed in %@.", (prefixSAIDir as NSString).abbreviatingWithTildeInPath) + lic + "\n\n"
                  + L("Click \"Launch SAI with Pressure\", then in SAI turn on Others → Options → Pen Tablet → Use WinTab API and restart SAI.")
                : L("Automatic setup finished what it could. The remaining red items in the window need you.") + lic)
        }
    }
    // Remove everything this project created, and NOTHING the user brought.
    // Their SAI source folder and their original .slc are never touched — those
    // are inputs we copied FROM, not things we own.
    /// Everything the uninstall actually DELETES, with the questions already
    /// answered. Separate from the dialogs so it can be tested against a
    /// throwaway prefix — this is the most destructive path in the app, and the
    /// dialog above it makes promises ("KEPT (yours, never touched)") that only
    /// this code can keep.
    func performUninstall(keepLicense: Bool, removeWine: Bool) {
        let fm = FileManager.default
        // Stop Wine before the prefix disappears underneath it (#28), otherwise
        // the daemon lives on against deleted files and can be inherited by the
        // next launch.
        if let w = wineBin() { stopWineForPrefix(w) }
        try? fm.removeItem(atPath: appPrefix)
        for f in ["config.txt", "installed-src.txt", "devmode.txt", "wine-ours.txt",
                  "timelapse-session.txt"] {
            try? fm.removeItem(atPath: appSupport() + "/" + f)
        }
        try? fm.removeItem(atPath: appSupport() + "/recordings")
        try? fm.removeItem(atPath: appSupport() + "/bin")
        if !keepLicense { try? fm.removeItem(atPath: licenseStashDir()) }
        // NOTHING here touches the videos folder. Timelapses are the user's
        // work, they live outside our folders (~/Movies by default), and the
        // index that says which sessions belong together lives in there with
        // them — deleting either would throw away finished videos to remove an
        // installation.
        if removeWine {
            try? fm.trashItem(at: URL(fileURLWithPath: "/Applications/Wine Staging.app"),
                              resultingItemURL: nil)
        }
    }
    @objc func uninstallEverything() {
        let fm = FileManager.default
        let src = savedSAIPath()
        let srcExists = src.map { fm.fileExists(atPath: "\($0)/sai2.exe") } ?? false
        let keptLine = srcExists
            ? "\n\n" + L("KEPT (yours, never touched):\n• %@", (src! as NSString).abbreviatingWithTildeInPath)
            : "\n\n" + L("Your own SAI folder is never touched.")
        let c = osa(dialogScript(L("Remove Pen's installation?\n\nWILL BE DELETED:\n• %@ (Wine prefix + the SAI copy inside it)\n• saved settings: chosen folder, dev mode, recordings",
                                   (appPrefix as NSString).abbreviatingWithTildeInPath) + keptLine,
                                 buttons: [L("Cancel"), L("Remove")], default: L("Cancel"), cancel: L("Cancel"), icon: "caution"))
        guard c == L("Remove") else { return }

        // The licence is the one thing we cannot recreate — ask before dropping it.
        var keepLicense = true
        if !slcFiles(in: licenseStashDir()).isEmpty {
            let l = osa(dialogScript(L("Keep your saved license copy?\n\nWe hold a copy of %@ so a future reinstall can restore it. Your ORIGINAL .slc file wherever you downloaded it is never touched either way.",
                                       slcFiles(in: licenseStashDir()).map(maskedLicenseName).joined(separator: ", ")),
                                     buttons: [L("Delete it too"), L("Keep license")], default: L("Keep license")))
            keepLicense = (l != L("Delete it too"))
        }

        var removeWine = false
        if wineBin() != nil {
            let ours = wineInstalledByUs()
            let q = ours
                ? L("Also remove Wine?\n\nThis app installed Wine Staging for SAI, so removing it should be safe.")
                : L("Also remove Wine?\n\nWine Staging was not installed by this app; you may use it for other Windows programs. Keeping it is the safe choice.")
            let def = ours ? L("Move Wine to Trash") : L("Keep Wine")
            removeWine = (osa(dialogScript(q, buttons: [L("Keep Wine"), L("Move Wine to Trash")], default: def, icon: "caution"))
                          == L("Move Wine to Trash"))
        }

        performUninstall(keepLicense: keepLicense, removeWine: removeWine)
        devMode = false
        refresh()
        let licNote = keepLicense && !slcFiles(in: licenseStashDir()).isEmpty
            ? "\n\n" + L("Your license copy was kept and will be restored on the next install.")
            : ""
        alertUser(L("Removed.") + licNote + "\n\n"
                  + L("This app itself is still here. Quit it and drag it to the Trash if you're done, or pick your SAI folder again to reinstall."))
    }
    /// Did THIS app install Wine? Set when the user takes our "Install Wine"
    /// path, so a reset can tell "installed for SAI" from "the user's own Wine".
    func wineInstalledByUs() -> Bool {
        FileManager.default.fileExists(atPath: appSupport() + "/wine-ours.txt")
    }
    func markWineInstalledByUs() {
        try? "1".write(toFile: appSupport() + "/wine-ours.txt", atomically: true, encoding: .utf8)
    }
    /// Put both halves of the bridge back: our DLL in the prefix, and the Wine
    /// setting that makes SAI load it instead of Wine's own.
    ///
    /// Deliberately a plain button rather than another entry in the reinstall
    /// menu. It writes only what is actually missing, takes a second, and keeps
    /// SAI, the licence and every setting exactly where they are — so there is
    /// nothing to warn about and no reason to make someone read a dialog first.
    ///
    /// The work (bridgeRepairWork) runs off the main thread. It starts Wine up
    /// to three times, and the first start in a prefix Wine never ran in builds
    /// the prefix, which takes about a minute: on the main thread that was a
    /// frozen window, with no sign anything was happening.
    /// The Finder previews row's Repair: register the app's Quick Look
    /// extensions again and switch them on (FinderPreview.swift).
    @objc func repairFinderPreview() {
        FinderPreviewStatus.shared.repair { [weak self] in
            DispatchQueue.main.async {
                self?.refresh()
                // Still not green after Repair: what else to try by hand.
                if let m = FinderPreviewCore.afterRepair(FinderPreviewStatus.shared.row) { alertUser(m) }
            }
        }
        refresh()                                                          // shows "Repairing…"
    }

    @objc func repairBridge() {
        guard let wine = wineBin() else {
            alertUser(L("Install Wine first. The bridge lives inside the Wine prefix.")); return
        }
        guard !bridgeRepairing else { return }      // a second press while the first is at work
        bridgeRepairing = true
        refresh()
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = bridgeRepairWork(wine)
            wlog("bridge: Repair pressed: \(outcome)")
            DispatchQueue.main.async {
                self.bridgeRepairing = false
                self.refresh()
                if case .wineCannotStart(let p) = outcome { self.offerWineStartFix(p) }
                else { alertUser(bridgeRepairMessage(outcome)) }
            }
        }
    }

    // ---- a Wine that is there but cannot start (WineStartCore.swift) --------

    /// Say why Wine does not start, and offer the fix in the same dialog.
    func offerWineStartFix(_ p: WineStartProblem) {
        let d = WineStartCore.fixDialog(p)
        guard osa(d.script) == d.button else { return }
        if p == .needsRosetta { installRosetta() } else { reinstallWine() }
    }

    /// Apple's own installer for Rosetta (WineStartCore.rosettaInstallScript).
    /// Whether it worked is decided by starting Wine again afterwards
    /// (WineStartCore.afterRosettaInstall), not by what the installer printed.
    func installRosetta() {
        guard !rosettaInstalling else { return }
        rosettaInstalling = true
        refresh()
        DispatchQueue.global(qos: .userInitiated).async {
            wlog("rosetta: installing")
            _ = osa(WineStartCore.rosettaInstallScript)
            let after = WineStartCore.afterRosettaInstall(wineBin().map { checkWineStarts($0, reuse: false) })
            wlog("rosetta: afterwards: \(after)")
            DispatchQueue.main.async {
                self.rosettaInstalling = false
                self.refresh()
                self.refreshWineSection()
                if case .otherProblem(let p) = after { self.offerWineStartFix(p) }
                else if let m = WineStartCore.afterRosettaMessage(after) { alertUser(m) }
            }
        }
    }

    /// Wine is there but broken: put a fresh copy in its place, the way Update
    /// Wine does. The old one goes to the Trash, so it can be put back.
    func reinstallWine() {
        guard wineProc == nil, !wineChoosing else { return }
        let app = "/Applications/Wine Staging.app"
        if FileManager.default.fileExists(atPath: app) {
            do { try FileManager.default.trashItem(at: URL(fileURLWithPath: app), resultingItemURL: nil) }
            catch {
                alertUser(L("Couldn't move the current Wine to the Trash:\n\n%@", error.localizedDescription))
                return
            }
        }
        installWineInApp()
    }

    /// Advanced › General › Pen's language. Stored at once; the window changes at
    /// the next launch (Localize.choose), so Pen offers to restart, but only
    /// when the language shown would really change, and never while SAI is
    /// open: SAI gets its pressure from Pen, and quitting Pen leaves SAI
    /// drawing without it (stopChildrenBeforeExit).
    @objc func languageChosen() {
        let all = AppLanguage.allCases
        let i = languagePopup.indexOfSelectedItem
        guard all.indices.contains(i) else { return }
        let before = Localize.shows(Localize.choice, macLanguages: Localize.macLanguages)
        Localize.choose(all[i])
        let after = Localize.shows(all[i], macLanguages: Localize.macLanguages)
        wlog("language: \(all[i].rawValue), shows \(after) (was \(before))")
        guard after != before else { return }
        if saiProcessRunning() {
            alertUser(L("Pen shows the new language the next time it opens.\n\n"
                + "SAI is open and gets its pen pressure from Pen, so Pen does not restart now."))
            return
        }
        let c = osa(dialogScript(L("Pen shows the new language after it restarts."),
                                 buttons: [L("Later"), L("Restart Pen")], default: L("Restart Pen"), cancel: L("Later")))
        guard c == L("Restart Pen") else { return }
        endRecordingAndExit(relaunch: true)
    }

    @objc func autoUpdateToggled() {
        setAutoUpdate(autoUpdateCheck.state == .on)
        wlog("update: automatic = \(autoUpdateEnabled())")
    }

    @objc func redactToggled() {
        setReportRedact(redactCheck.state == .on)
        wlog("report: hide user name = \(reportRedactEnabled())")
    }

    func doReinstall(mode: SetupMode) {
        guard let wine = wineBin(), let src = savedSAIPath() else { refresh(); return }
        let wasRunning = running
        subtitle.stringValue = mode == .rebuild ? L("Rebuilding the Wine prefix…") : L("Reinstalling SAI…")
        launchBtn.isEnabled = false
        // wineboot + a full copy takes ~a minute; off the main thread so the
        // window keeps drawing instead of beachballing.
        DispatchQueue.global().async {
            // performSetup runs off the main thread, so every step report has to
            // hop back before it touches the UI.
            let ok = performSetup(src, wine, mode: mode) { from, to, label, expected in
                DispatchQueue.main.async {
                    self.setupStep(from: from, to: to, label: label, expected: expected)
                }
            }
            DispatchQueue.main.async {
                self.setupFinished(ok)
                self.running = wasRunning
                self.refresh()
                if ok {
                    let lic = installedLicenseName().map { "\n\n" + L("License in place: %@", maskedLicenseName($0)) }
                        ?? "\n\n" + L("No license found. Use Install… on the license row if you need to save.")
                    alertUser(L("Done. SAI is installed in:\n\n%@", (prefixSAIDir as NSString).abbreviatingWithTildeInPath) + lic)
                } else {
                    // performSetup has said why in a dialog; this line stays.
                    self.subtitle.stringValue = g_wineStart.problem(for: wine).map { WineStartCore.rowLine($0) }
                        ?? L("Reinstall failed. Check the SAI source folder.")
                }
            }
        }
    }
    @objc func toggleDevMode(_ sender: NSMenuItem) { devMode.toggle() }
    // Uninstall Wine on request: move "Wine Staging.app" to the Trash (reversible)
    // after confirming. Deliberately leaves the Wine prefix (~/SAI2-pressure) and
    // its SAI setup + license .slc untouched — only the Wine runtime is removed.
    func uninstallWine() {
        let path = "/Applications/Wine Staging.app"
        guard FileManager.default.fileExists(atPath: path) else {
            alertUser(L("Wine Staging isn't in /Applications, so there's nothing to uninstall."))
            refresh(); return
        }
        let choice = osa(dialogScript(L("Move 'Wine Staging.app' to the Trash?\n\nThis removes the Wine runtime. Your SAI setup and license (in ~/SAI2-pressure) are kept, and you can reinstall Wine anytime from this window."),
                                      buttons: [L("Cancel"), L("Move to Trash")], default: L("Cancel"), cancel: L("Cancel"), icon: "caution"))
        guard choice == L("Move to Trash") else { refresh(); return }
        do {
            try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
            alertUser(L("Wine was moved to the Trash. Reopen this window's Install Wine option whenever you want it back."))
        } catch {
            alertUser(L("Couldn't remove Wine automatically. Drag 'Wine Staging.app' from /Applications to the Trash yourself.\n\n(%@)", error.localizedDescription))
        }
        refresh()
    }
    func relaunchForPermission() {
        // Tap couldn't be created — Input Monitoring isn't (yet) granted to THIS
        // app build. Guide the user to grant it, open the right Settings pane,
        // and reopen the app (macOS applies the grant on a fresh launch).
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
        // The name from this copy, not a literal: a test build has its own
        // name and its own row in Input Monitoring, and pointing at the
        // release's row sent someone round in circles. The names come quoted,
        // so the text goes through osaQuote rather than into the script as is.
        let text = L("Couldn't read the tablet yet.\n\nIn System Settings → Privacy & Security → Input Monitoring, turn ON %@, then reopen this app.", ourAppNames())
        _ = osa(dialogScript(text, buttons: [L("Reopen now")], default: L("Reopen now"), icon: "caution"))
        // An SAI window left open from before starts the live encoder (see
        // refresh()), so there can be one running even here.
        endRecordingAndExit(relaunch: true)
    }
}

/// The Language menu: each language in its own words, so it can be found
/// whatever the window is in. Only "Same as the Mac" is translated.
func languageMenuTitle(_ c: AppLanguage) -> String {
    switch c {
    case .system: return L("Same as the Mac")
    case .en:     return "English"   // en-only: its own name
    case .ja:     return "日本語"     // en-only: its own name
    }
}
