// WineUI.swift — the Wine part of Advanced: which Wine is installed, whether
// it has the fix for the Retina drawing lag (issue #39), and the buttons to add
// or remove our patch or update Wine. Logic: WineStatusCore / WinePatchCore.

import AppKit

/// Present when the user removed our patch. Missing means: patch wanted.
func winePatchOffFile() -> String { appSupport() + "/wine-patch-off.txt" }
func winePatchWanted() -> Bool { !FileManager.default.fileExists(atPath: winePatchOffFile()) }
func setWinePatchWanted(_ on: Bool) {
    if on { try? FileManager.default.removeItem(atPath: winePatchOffFile()) }
    else { try? "".write(toFile: winePatchOffFile(), atomically: true, encoding: .utf8) }
}

/// `wine --version`, e.g. "wine-11.16 (Staging)". nil if it cannot run. The
/// same check the Setup tab's Wine row shows (WineStartCore.swift), so the two
/// tabs can no longer disagree about whether there is a Wine.
func wineVersionString(_ wine: String) -> String? {
    checkWineStarts(wine).version
}

/// wine: which Wine to look at (the self-test passes a stand-in).
func currentWineFixState(_ wine: String? = wineBin()) -> (WineFixState, String?) {
    guard let wine = wine else { return (.notInstalled, nil) }
    // There, but no answer: not "No Wine installed yet", which is what this
    // said beside a green Wine row on the Setup tab.
    guard let ver = wineVersionString(wine) else { return (.cannotStart, nil) }
    return (WineStatusCore.state(version: ver, driverSHA: sha256Hex(wineMacDriverPath(wine))), ver)
}

/// Gcenx's Wine Staging releases: (tag, staging download URL).
func fetchGcenxStagingReleases() -> [(tag: String, url: String)] {
    guard let url = URL(string: "https://api.github.com/repos/Gcenx/macOS_Wine_builds/releases?per_page=40"),
          let data = try? Data(contentsOf: url),
          let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
    return list.compactMap { r in
        guard let tag = r["tag_name"] as? String,
              let assets = r["assets"] as? [[String: Any]] else { return nil }
        let files = assets.compactMap { a -> (name: String, url: String)? in
            guard let n = a["name"] as? String, let u = a["browser_download_url"] as? String else { return nil }
            return (n, u)
        }
        // Which file is the one is decided in WineStatusCore (Gcenx renamed them once).
        return WineStatusCore.stagingDownload(tag: tag, files: files).map { (tag, $0) }
    }
}

/// The build the last wineInstallTarget() call chose, for the Terminal route.
var g_wineInstallURL: String?

/// Which Wine to install: asks Gcenx's release list, then WineStatusCore
/// decides. Goes to the network, so call it off the main thread.
func wineInstallTarget() -> (version: WineVersion, url: String, patch: Bool) {
    let t = WineStatusCore.updateTarget(releases: fetchGcenxStagingReleases())
    g_wineInstallURL = t.url
    return t
}

extension SetupController {

    func buildWineSection() -> CardView {
        let card = CardView(L("Wine"), width: rowWidth)
        card.setInfo(InfoButton(L("Wine"),
            L("Wine is what runs SAI on the Mac. This says which Wine you have, and whether "
            + "it draws smoothly with Sharp text on Retina screens turned on.")))
        wineStatusLabel = lbl(L("Checking…"), 11, color: .secondaryLabelColor)
        wineStatusLabel.preferredMaxLayoutWidth = card.innerWidth
        wineStatusLabel.lineBreakMode = .byWordWrapping
        wineStatusLabel.usesSingleLineMode = false
        card.body.addArrangedSubview(wineStatusLabel)
        wineCardBar = NSProgressIndicator()
        wineCardBar.style = .bar
        wineCardBar.controlSize = .small
        wineCardBar.minValue = 0; wineCardBar.maxValue = 1
        wineCardBar.isHidden = true
        wineCardBar.widthAnchor.constraint(equalToConstant: card.innerWidth).isActive = true
        card.body.addArrangedSubview(wineCardBar)
        wineActionBtn = NSButton(title: "", target: self, action: #selector(wineActionTapped))
        wineActionBtn.bezelStyle = .rounded
        wineActionBtn.controlSize = .small
        wineActionBtn.isHidden = true
        card.body.addArrangedSubview(wineActionBtn)
        refreshWineSection()
        return card
    }

    /// Progress of finding or installing Wine, in both places it can be
    /// watched from: Setup's Wine row and the Wine card here. `fraction` nil:
    /// busy, amount not known, so the bar moves on its own.
    ///
    /// THE TRAP: Update Wine is pressed HERE, but the download's bar was only
    /// on the Setup tab. This card said "Looking for the newest Wine…" over a
    /// greyed-out button for the whole download and looked frozen (2026-12-12).
    func showWineProgress(_ text: String, fraction: Double?) {
        wineLabel?.stringValue = text
        if let f = fraction { wineBar?.value = CGFloat(f) }
        guard wineStatusLabel != nil, wineCardBar != nil else { return }
        wineStatusLabel.stringValue = text
        wineCardBar.isHidden = false
        if let f = fraction {
            wineCardBar.stopAnimation(nil)
            wineCardBar.isIndeterminate = false
            wineCardBar.doubleValue = f
        } else {
            wineCardBar.isIndeterminate = true
            wineCardBar.startAnimation(nil)
        }
        wineActionBtn.isEnabled = false
        applyLayout()
    }
    func endWineProgress() {
        wineCardBar?.stopAnimation(nil)
        wineCardBar?.isHidden = true
    }

    /// `wine --version` takes a moment under Rosetta, so off the main thread.
    func refreshWineSection() {
        guard wineStatusLabel != nil else { return }
        DispatchQueue.global(qos: .utility).async {
            let (state, ver) = currentWineFixState()
            DispatchQueue.main.async { self.showWineState(state, ver) }
        }
    }

    private func showWineState(_ state: WineFixState, _ ver: String?) {
        // An install running: its progress stays on screen until it ends.
        if wineProc != nil { return }
        endWineProgress()
        let name = ver ?? "Wine"
        var text = "", button: String? = nil
        switch state {
        case .notInstalled:
            text = L("No Wine installed yet. Install it on the Setup tab.")
        case .cannotStart:
            (text, button) = WineStartCore.advancedLine(g_wineStart.problem(for: wineBin()))
        case .fixedUpstream:
            text = L("%@. This Wine has the fix for smooth drawing with sharp text built in.", name)
        case .patched:
            text = L("%@ with our patch: Wine's Mac display driver with the IOSurface fix "
                 + "(Wine commit b77a5f9b60, backported). Smooth drawing with sharp text.", name)
            button = L("Remove patch")
        case .patchable:
            text = L("%@, original. Our patch for smooth drawing with sharp text can be added.", name)
            button = L("Add patch")
        case .needsUpdate:
            text = L("%@. Drawing with sharp text can lag with this Wine.", name)
            button = L("Update Wine for sharper, faster drawing")
        }
        if case .patchable = state, !winePatchWanted() { text += " " + L("You removed it earlier.") }
        wineStatusLabel.stringValue = text
        wineActionBtn.title = button ?? ""
        wineActionBtn.isHidden = button == nil
        wineActionBtn.isEnabled = wineProc == nil
        applyLayout()
    }

    @objc func wineActionTapped() {
        let (state, _) = currentWineFixState()
        switch state {
        case .patched:   changePatch(wanted: false)
        case .patchable: changePatch(wanted: true)
        case .needsUpdate: updateWine()
        case .cannotStart:
            if let p = g_wineStart.problem(for: wineBin()) { offerWineStartFix(p) } else { refreshWineSection() }
        default: refreshWineSection()
        }
    }

    /// Add or remove our patch. Applied now if SAI is closed, otherwise the
    /// next time SAI starts (prepareDisplaySettingsForLaunch).
    private func changePatch(wanted: Bool) {
        setWinePatchWanted(wanted)
        guard let wine = wineBin() else { return }
        if saiProcessRunning() {
            alertUser(L("Done. It applies the next time SAI starts."))
        } else if syncWineMacDriver(wine, wantPatched: wanted) {
            stopWineForPrefix(wine)
        }
        refreshWineSection()
    }

    private func updateWine() {
        guard !saiProcessRunning() else {
            alertUser(L("Please quit SAI first (save your work), then press Update Wine again."))
            return
        }
        wineActionBtn.isEnabled = false
        showWineProgress(L("Looking for the newest Wine…"), fraction: nil)
        DispatchQueue.global(qos: .userInitiated).async {
            let target = wineInstallTarget()
            let current = wineBin().flatMap(wineVersionString).flatMap(WineVersion.parse)
            DispatchQueue.main.async { self.confirmAndInstall(target, current: current) }
        }
    }

    private func confirmAndInstall(_ t: (version: WineVersion, url: String, patch: Bool), current: WineVersion?) {
        // Say plainly when this goes BACK to an older Wine: until Wine ships the
        // fix (11.22), the only fixed Wine we have is 11.16 with our patch.
        let older = current.map { t.version < $0 } ?? false
        let what: String
        if t.patch && older {
            what = L("This installs an older Wine (Wine Staging %@, you have %@) with our patch, "
                 + "because Wine with the fix built in is not out yet.", t.version.text, current!.text)
        } else if t.patch {
            what = L("This installs Wine Staging %@ with our patch.", t.version.text)
        } else {
            what = L("This installs Wine Staging %@, which has the fix built in.", t.version.text)
        }
        let a = NSAlert()
        a.messageText = older ? L("Install an older Wine with the fix?") : L("Update Wine?")
        a.informativeText = what + " " + L("It is a download of about 230 MB.") + "\n\n"
            + L("Your current Wine goes to the Trash, so you can put it back. "
            + "Your SAI, licence, brushes and settings stay as they are.")
        a.addButton(withTitle: L("Update Wine"))
        a.addButton(withTitle: L("Cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { refreshWineSection(); return }
        guard !saiProcessRunning() else { alertUser(L("Please quit SAI first.")); refreshWineSection(); return }

        if let wine = wineBin() { stopWineForPrefix(wine) }
        let app = "/Applications/Wine Staging.app"
        if FileManager.default.fileExists(atPath: app) {
            // THE TRAP: the old Wine goes to the Trash BEFORE the download,
            // because install-wine.sh will not replace a Wine that is there.
            // When the download then failed (Gcenx renamed its files on
            // 2026-11-30), the person was left with no Wine at all, SAI could
            // not start, and the failure dialog only said how to download one.
            // So where it went is kept, and a failed install puts it back
            // (WineTrash.swift, SetupController.putBackTrashedWine).
            var trashed: NSURL?
            do { try FileManager.default.trashItem(at: URL(fileURLWithPath: app), resultingItemURL: &trashed) }
            catch { alertUser(L("Couldn't move the current Wine to the Trash:\n\n%@", error.localizedDescription)); refreshWineSection(); return }
            wineTrashedCopy = trashed as URL?
        }
        setWinePatchWanted(true)
        afterWineInstall = { [weak self] in
            if t.patch, let wine = wineBin() { syncWineMacDriver(wine, wantPatched: true) }
            self?.refreshWineSection()
        }
        installWineInApp(url: t.url, name: "Wine Staging \(t.version.text)")   // en-only: a name
    }
}

/// Does the Wine SAI runs have the fix for the Retina lag? Our patched driver
/// (or the original 11.16 that the launch will patch, if the patch is wanted),
/// or Wine 11.22+. Read from files plus `wine --version`; call off the main
/// thread when possible.
func wineHasRetinaFix() -> Bool {
    switch currentWineFixState().0 {
    case .fixedUpstream, .patched: return true
    case .patchable: return winePatchWanted() && bundledPatchedDriver() != nil
    default: return false
    }
}
