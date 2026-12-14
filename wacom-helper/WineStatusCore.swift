// WineStatusCore.swift — which Wine the user has, whether it has the fix for
// the Retina drawing lag (issue #39), and what "Update Wine" should install.
//
// The fix is Wine commit b77a5f9b60 (IOSurface window updates). It was merged
// after Wine 11.21, so the first release with it is expected to be 11.22, and
// every later one (12.0-rc1, 12.0, ...) has it too.
// Until then, Wine Staging 11.16 can get it from our patched driver
// (WinePatchCore.swift, wine-patch/).
//
// No AppKit, no network, no files: the tests compile this file on its own
// (with OsaQuote.swift, for the dialogs' AppleScript).

import Foundation

struct WineVersion: Comparable, Equatable {
    let major: Int, minor: Int
    /// Release candidate number ("12.0-rc1" -> 1). nil for a normal release.
    var rc: Int? = nil
    /// The packager's rebuild number (Gcenx tags like "11.6_1" -> 1). 0 if none.
    var rev: Int = 0

    /// 11.21 < 11.22 < 11.22_1 < 12.0-rc1 < 12.0-rc2 < 12.0.
    static func < (a: WineVersion, b: WineVersion) -> Bool {
        (a.major, a.minor, a.rc ?? Int.max, a.rev) < (b.major, b.minor, b.rc ?? Int.max, b.rev)
    }
    var text: String { "\(major).\(minor)" + (rc.map { "-rc\($0)" } ?? "") }

    /// "wine-11.16 (Staging)", or a release tag like "11.22", "12.0-rc1" or
    /// "11.6_1". Anything else -> nil.
    ///
    /// THE TRAP: release candidates and rebuilds must parse. Wine's yearly
    /// release starts as "12.0-rc1", which is NEWER than every 11.x. When this
    /// returned nil for it, a Wine that has the fix was shown as "can lag", and
    /// Update Wine offered to go back to 11.16. A rebuild tag ("11.22_1") was
    /// skipped the same way, so a fixed release could be passed over.
    static func parse(_ s: String) -> WineVersion? {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("wine-") { t.removeFirst(5) }
        var head = t.split(separator: " ").first.map(String.init) ?? t
        func number(_ x: Substring) -> Int? {
            (!x.isEmpty && x.allSatisfy { $0.isASCII && $0.isNumber }) ? Int(x) : nil
        }
        // "_1": a rebuild of the same Wine by the packager.
        var rev = 0
        if let i = head.lastIndex(of: "_") {
            guard let n = number(head[head.index(after: i)...]) else { return nil }
            rev = n
            head = String(head[..<i])
        }
        // "-rc1": a release candidate.
        var rc: Int? = nil
        if let r = head.range(of: "-rc") {
            guard let n = number(head[r.upperBound...]) else { return nil }
            rc = n
            head = String(head[..<r.lowerBound])
        }
        let parts = head.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, let a = number(parts[0]), let b = number(parts[1]) else { return nil }
        return WineVersion(major: a, minor: b, rc: rc, rev: rev)
    }
}

enum WineFixState: Equatable {
    case notInstalled
    /// Wine is in /Applications but does not start (WineStartCore.swift). It
    /// used to read as notInstalled: "No Wine installed yet" on Advanced,
    /// beside a green Wine row on the Setup tab.
    case cannotStart
    /// Wine itself has the fix (11.22 or newer).
    case fixedUpstream(WineVersion)
    /// Wine Staging 11.16 with our patched driver.
    case patched
    /// Wine Staging 11.16 as shipped: our patch can be added.
    case patchable
    /// Any other Wine: no fix; "Update Wine" applies.
    case needsUpdate(WineVersion?)
}

enum WineStatusCore {
    /// First Wine release expected to contain the fix. Check when 11.22 ships.
    static let firstFixed = WineVersion(major: 11, minor: 22)
    static let patchBase = WineVersion(major: 11, minor: 16)
    /// Gcenx's Wine Staging 11.16, the build our patch is for. Used only with
    /// the brake pulled (see updateTarget), and when the release list cannot
    /// be read or has no 11.16 (otherwise the list's own 11.16 link is used).
    static let patchBaseURL =
        "https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.16/wine-staging-11.16-macos-x64.tar.xz"
    /// Gcenx's Wine Staging 11.23: the first release with the fix built in
    /// (11.22 was skipped). Installed and started on 2026-12-12, see
    /// WINE-VERSIONS.md. What is installed when nothing in the release list
    /// fits: the list cannot be read, or Gcenx renamed its files past our rule.
    static let fallbackFixed = WineVersion(major: 11, minor: 23)
    static let fallbackFixedURL =
        "https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.23/wine-staging-11.23-macos-x64.tar.xz"

    /// Where to get Wine by hand.
    static let releasesPage = "https://github.com/Gcenx/macOS_Wine_builds/releases"
    /// After Wine was downloaded by hand: macOS will not start a browser
    /// download until this flag is gone. install-wine.sh does the same.
    static let unquarantineCommand = "xattr -dr com.apple.quarantine \"/Applications/Wine Staging.app\""   // en-only: a command

    /// How to install Wine by hand. `commandBelow`: the dialog shows
    /// unquarantineCommand in a field of its own under the text, where it can
    /// be copied; otherwise the command is written into the steps.
    static func manualSteps(commandBelow: Bool) -> String {
        let example = (fallbackFixedURL as NSString).lastPathComponent
        let last = commandBelow
            ? L("4. Copy the line below into Terminal and press Return, so macOS lets that Wine start. Then reopen Pen.")
            : L("4. Paste this into Terminal and press Return, so macOS lets that Wine start:") + "\n"
              + "    " + unquarantineCommand + "\n" + L("5. Reopen Pen.")
        return L("To install it by hand:") + "\n"
            + L("1. Open %@", releasesPage) + "\n"
            + L("2. Under the newest release, download the file whose name has \"staging\" and \"x64\" (for example %@).", example) + "\n"
            + L("3. Double-click it in Downloads, then move \"Wine Staging.app\" into Applications.") + "\n" + last
    }

    enum InstallFailure: Equatable {
        /// GitHub says the file is not there (404): most likely renamed.
        case gone
        /// The download broke off: no connection, or GitHub not answering.
        case stopped
        /// Anything else (unpacking, no .app inside, the script missing).
        case other
    }

    /// What went wrong, from what install-wine.sh printed.
    static func installFailureKind(output: String) -> InstallFailure {
        // en-only: what install-wine.sh prints, not text for the window
        if output.contains("ERROR: GitHub says this file is not there (404)") { return .gone }   // en-only
        if output.contains("ERROR: the download stopped") { return .stopped }   // en-only
        return .other
    }

    /// The dialog after a failed Wine install: what Pen tried to download,
    /// why it failed as far as it can tell, and how to do it by hand.
    /// `url`: the file the app asked for, nil if install-wine.sh chose.
    /// `previousWineRestored`: Update Wine had moved the old Wine to the Trash
    /// before the download, and it has been put back (installWineInApp).
    static func installFailureText(url: String?, output: String,
                                   previousWineRestored: Bool = false) -> String {
        let file = url.map { ($0 as NSString).lastPathComponent } ?? "Wine"
        let back = previousWineRestored
            ? "\n\n" + L("Your previous Wine is back in place, so SAI works as it did. You can try Update Wine again later.")
            : ""
        return installFailureReason(file: file, output: output) + back + "\n\n" + manualSteps(commandBelow: true)
    }

    /// Terminal did not open for the Terminal route (installWineViaTerminal):
    /// the AppleScript that asks Terminal to run install-wine.sh failed.
    static func noTerminalText(url: String?) -> String {
        let file = url.map { ($0 as NSString).lastPathComponent } ?? "Wine"
        return L("Pen couldn't open Terminal to install %@. macOS may be keeping Pen from controlling "
            + "Terminal: System Settings › Privacy & Security › Automation is where that is allowed.", file)
            + "\n\n" + manualSteps(commandBelow: true)
    }

    /// The "Couldn't install Wine" dialog: the text, the Terminal command in a
    /// field it can be copied from, and three buttons. `gone`: a 404, where
    /// the same download in Terminal would fail the same way, so the releases
    /// page is the default button there.
    static func failureDialogScript(text: String, gone: Bool) -> String {
        let dflt = gone ? L("Open releases page") : L("Try in Terminal")
        return dialogScript(text, buttons: [L("Close"), L("Try in Terminal"), L("Open releases page")],
                            default: dflt, title: L("Couldn't install Wine"),
                            answer: unquarantineCommand, icon: "caution")
    }

    /// When Pen cannot install Wine itself at all (no Terminal, no installer).
    static func manualInstallDialogScript(text: String) -> String {
        dialogScript(text, buttons: [L("Close"), L("Open releases page")], default: L("Open releases page"),
                     title: L("Install Wine by hand"), answer: unquarantineCommand, icon: "caution")
    }

    /// The app has no install-wine.sh in its Resources (a broken copy).
    static var noInstallerText: String {
        L("This copy of Pen is missing its Wine installer, so it can't install Wine by itself.")
            + "\n\n" + manualSteps(commandBelow: true)
    }

    private static func installFailureReason(file: String, output: String) -> String {
        let why: String
        switch installFailureKind(output: output) {
        case .gone:
            why = L("Pen tried to download %@ from Gcenx's Wine builds, but GitHub says that file is "
                + "not there (404). Gcenx has probably renamed its files again, so this Pen asks for "
                + "a name that no longer exists.", file)
        case .stopped:
            why = L("The download of %@ stopped before it finished. Check the internet connection "
                + "and try again.", file)
        case .other:
            let said = output.components(separatedBy: CharacterSet(charactersIn: "\r\n"))
                .last { $0.hasPrefix("ERROR:") }
            why = L("Installing %@ didn't finish.", file) + (said.map { "\n\n" + L("The installer said: %@", $0) } ?? "")
        }
        return why
    }

    /// Is `name` the Wine Staging download in Gcenx's release `tag`?
    ///
    /// THE TRAP: one exact file name. On 2026-11-30 Gcenx renamed every file,
    /// wine-staging-<tag>-osx64.tar.xz became wine-staging-<tag>-macos-x64.tar.xz.
    /// The app asked for the old name only, so it found no release at all, fell
    /// back to the 11.16 link, which was now a 404, and Install Wine and Update
    /// Wine stopped working for everyone, with 11.23 (the fix built in) out.
    ///
    /// So the rule is loose on purpose, to survive the next rename too: the
    /// name says "staging" and "x64" (or "x86_64"), anywhere and in any order,
    /// and it is a tar archive (.tar.xz, .tar.gz, .tar.zst ...: install-wine.sh
    /// unpacks any of them). Still never taken: wine-devel and wine-stable (no
    /// "staging"), an arm64 build (no "x64"), a .pkg, .dmg or .zip, and a file
    /// whose name carries versions none of which is the release's own (11.1 vs
    /// 11.16, 12.0 vs 12.0-rc1). A name with no version in it counts: the
    /// release it sits in says which Wine it is.
    static func isStagingDownload(_ name: String, tag: String) -> Bool {
        let n = name.lowercased()
        guard n.contains("staging"), n.contains("x64") || n.contains("x86_64"),
              n.contains(".tar.") else { return false }
        let named = versions(in: n)
        return named.isEmpty || named.contains(withoutRebuild(tag.lowercased()))
    }

    /// The Wine versions written in a file name, each without a rebuild
    /// suffix: "wine-staging-12.0-rc1-macos-10.15-x64.tar.xz" -> ["12.0-rc1",
    /// "10.15"]. A version has a dot, so "x64" and "x86_64" are not versions.
    static func versions(in name: String) -> [String] {
        let re = try! NSRegularExpression(
            pattern: "(?<![0-9.])([0-9]+\\.[0-9]+(?:-rc[0-9]+)?)(?:_[0-9]+)?(?![0-9])")
        let ns = name as NSString
        return re.matches(in: name, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range(at: 1)) }
    }

    /// "11.22_1" -> "11.22": a Gcenx rebuild is the same Wine, and its file
    /// may or may not carry the "_1".
    static func withoutRebuild(_ tag: String) -> String {
        guard let i = tag.lastIndex(of: "_"),
              !tag[tag.index(after: i)...].isEmpty,
              tag[tag.index(after: i)...].allSatisfy({ $0.isASCII && $0.isNumber }) else { return tag }
        return String(tag[..<i])
    }

    /// The Wine Staging download among one release's files (name, URL). When
    /// more than one fits, the shortest name: the plain build, not a debug or
    /// symbols archive Gcenx might put next to it.
    static func stagingDownload(tag: String, files: [(name: String, url: String)]) -> String? {
        files.filter { isStagingDownload($0.name, tag: tag) }
            .min { $0.name.count < $1.name.count }?.url
    }

    /// The number before the last "%" in a line of curl's progress bar,
    /// "######    42.0%" -> 42.0. nil if there is none.
    static func percent(in s: String) -> Double? {
        guard let pctIdx = s.lastIndex(of: "%") else { return nil }
        var digits = ""
        var i = pctIdx
        while i > s.startIndex {
            i = s.index(before: i)
            let c = s[i]
            if c.isNumber || c == "." { digits.insert(c, at: digits.startIndex) } else { break }
        }
        return Double(digits)
    }

    /// One line of install-wine.sh's output as what to show: the text, and how
    /// far it is (0...1), or nil for a step that cannot say (a moving bar).
    /// nil for a line that changes nothing. `name`: "Wine Staging 11.23".
    static func installProgress(line: String, name: String?) -> (text: String, fraction: Double?)? {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        if let p = percent(in: t), t.contains("#") || t.hasSuffix("%") {
            let f = min(max(p / 100, 0), 1)
            return (L("Downloading %@…", name ?? "Wine") + " " + String(format: "%.1f%%", p), f)
        }
        // The contains() strings are what install-wine.sh prints: en-only.
        if t.contains("Extracting") { return (L("Extracting…"), nil) }
        if t.contains("Installing to") { return (L("Installing to /Applications…"), nil) }   // en-only match
        if t.contains("Finding the latest") { return (L("Finding the latest Wine build…"), nil) }   // en-only match
        if t.contains("Done!") { return (L("Wine installed."), 1) }
        return nil
    }

    /// What Setup says once Wine is in place, from the new Wine's own
    /// `wine --version`, so it names what was really installed, not what was
    /// asked for. "wine-11.23 (Staging)" -> "Wine Staging 11.23 installed".
    static func installedLine(versionOutput: String?) -> String {
        guard let out = versionOutput, let v = WineVersion.parse(out) else { return L("Wine installed") }
        let name = (out.localizedCaseInsensitiveContains("staging") ? "Wine Staging " : "Wine ") + v.text   // en-only: a name
        return L("%@ installed", name)
    }

    /// - version: `wine --version` output, nil if no Wine.
    /// - driverSHA: SHA-256 of its lib/wine/x86_64-unix/winemac.so.
    static func state(version: String?, driverSHA: String?) -> WineFixState {
        guard let raw = version else { return .notInstalled }
        let v = WineVersion.parse(raw)
        if let v = v, v >= firstFixed { return .fixedUpstream(v) }
        // Identify 11.16 by its driver bytes, not only its version string: a
        // different 11.16 build (another packager) must not get our patch.
        switch driverSHA?.lowercased() {
        case WinePatchCore.patchedSHA256?:  return .patched
        case WinePatchCore.originalSHA256?: return .patchable
        default:                            return .needsUpdate(v)
        }
    }

    /// What Setup's "Install Wine" and Advanced's "Update Wine" install: the
    /// newest Gcenx Wine Staging release that has the fix. If nothing in the
    /// list fits, 11.23 from the link written into the app.
    ///
    /// The brake: if a fixed Wine turns out bad, raise firstFixed past it.
    /// With firstFixed above 11.23 the fallback is 11.16 plus our patch again
    /// (the `firstFixed` parameter is for the tests to pull it).
    ///
    /// THE TRAP: Setup must use this too, never "the newest build". The newest
    /// one can be a Wine without the fix that our patch does not fit (11.17 to
    /// 11.21), and then a new user starts with drawing that lags with sharp
    /// text, and is told to install an older Wine a minute after installing.
    /// An empty list (offline, GitHub not answering) gives 11.23.
    ///
    /// THE TRAP: the fallback was 11.16 plus our patch, from a link written
    /// into the app. Gcenx renames the files of old releases too, so on
    /// 2026-11-30 that link became a 404 and nobody could install Wine. 11.23
    /// is out and checked, has the fix without a patch, and its link is the
    /// name Gcenx uses now. If that goes stale too, the failed install says
    /// what it tried and how to install by hand (installFailureText).
    /// - releases: (tag, staging .tar.xz download URL) from Gcenx's GitHub.
    static func updateTarget(releases: [(tag: String, url: String)],
                             firstFixed: WineVersion = WineStatusCore.firstFixed)
        -> (version: WineVersion, url: String, patch: Bool) {
        let fixed = releases.compactMap { r -> (WineVersion, String)? in
            guard let v = WineVersion.parse(r.tag), v >= firstFixed else { return nil }
            return (v, r.url)
        }.max { $0.0 < $1.0 }
        if let f = fixed { return (f.0, f.1, false) }
        if fallbackFixed >= firstFixed { return (fallbackFixed, fallbackFixedURL, false) }
        // The brake is pulled: 11.16 plus our patch. Its link from the list
        // when it is there (same rule as every release), and exactly "11.16":
        // a rebuild ("11.16_1") may carry another winemac.so our patch does not fit.
        let base = releases.first { $0.tag == patchBase.text }?.url ?? patchBaseURL
        return (patchBase, base, true)
    }

    /// The shell command that runs install-wine.sh for one chosen build, for
    /// the Terminal route. The command ends up inside an AppleScript string in
    /// double quotes, so a URL with a quote or a backslash in it is not passed
    /// on (the script then picks a build by itself).
    static func installCommand(script: String, url: String?) -> String {
        let run = "bash '\(script)'"
        guard let u = url, u.hasPrefix("https://"),
              !u.contains(where: { "'\"\\ $`\n".contains($0) }) else { return run }
        return "WINE_URL='\(u)' \(run)"   // en-only: a command
    }
}
