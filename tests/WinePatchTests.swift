// WinePatchTests.swift — unit tests for WinePatchCore (swapping Wine's Mac driver).

import Foundation

var failures = 0
func expect(_ cond: Bool, _ name: String, file: StaticString = #file, line: UInt = #line) {
    if cond { print("  ok   \(name)") }
    else { print("  FAIL \(name)  (\(file):\(line))"); failures += 1 }
}

/// Does this AppleScript compile? Wrapped in `if false`, so nothing is shown.
func compiles(_ script: String) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = ["-e", "if false then", "-e", script, "-e", "end if"]
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    try! p.run(); p.waitUntilExit()
    return p.terminationStatus == 0
}

@main
struct WinePatchTests {
    static func main() {
        print("WinePatchCore tests:")
        let orig = WinePatchCore.originalSHA256, ours = WinePatchCore.patchedSHA256
        let other = String(repeating: "ab", count: 32)
        func act(_ c: String?, _ b: String?, _ w: Bool) -> WineDriverAction {
            WinePatchCore.action(current: c, backup: b, wantPatched: w)
        }

        // Retina on: patch only the exact original.
        expect(act(orig, nil, true) == .install, "on: the known 11.16 original gets patched")
        expect(act(ours, orig, true) == .none, "on: already patched, nothing to do")
        expect(act(other, nil, true) == .unknownWine, "on: any other Wine is left alone")
        expect(act(nil, nil, true) == .none, "on: no Wine installed, nothing to do")
        expect(act(orig.uppercased(), nil, true) == .install, "hashes compare case-insensitively")

        // THE TRAP: a second install must never happen on a patched file,
        // because the backup is written from the installed file.
        expect(act(ours, nil, true) != .install && act(ours, ours, true) != .install,
               "on: never 'install' over our own file (it would become the backup)")

        // Retina off: undo only our own change, and only with a valid backup.
        expect(act(ours, orig, false) == .restore, "off: patched + original backup -> restore")
        expect(act(ours, nil, false) == .cannotRestore, "off: no backup -> leave the patched driver")
        expect(act(ours, ours, false) == .cannotRestore,
               "off: a backup that is not the original is never restored")
        expect(act(ours, other, false) == .cannotRestore, "off: a foreign backup is never restored")
        expect(act(orig, orig, false) == .none, "off: already original, nothing to do")
        expect(act(other, orig, false) == .none, "off: another Wine is never touched")

        // --- WineStatusCore -----------------------------------------------
        print("WineStatusCore tests:")
        let v = WineVersion.parse
        expect(v("wine-11.16 (Staging)") == WineVersion(major: 11, minor: 16), "version: wine --version is parsed")
        expect(v("11.22") == WineVersion(major: 11, minor: 22), "version: a release tag is parsed")
        expect(v("11.9")! < v("11.10")!, "version: 11.9 < 11.10 (numbers, not text)")
        expect(v("garbage") == nil && v("") == nil && v("11") == nil && v("11.22.1") == nil
               && v("11.x") == nil && v("11.22-rc") == nil && v("11.22-rcx") == nil
               && v("11.22_") == nil && v("11.22_x") == nil && v("-rc1") == nil && v(".5") == nil,
               "version: odd strings are not guessed")

        // THE TRAP: release candidates. Wine's yearly release starts as
        // "12.0-rc1", newer than every 11.x. Parsed as nil, a Wine with the fix
        // was shown as "can lag" and Update Wine offered to go back to 11.16.
        expect(v("wine-12.0-rc1 (Staging)") == WineVersion(major: 12, minor: 0, rc: 1),
               "version: wine --version of a release candidate is parsed")
        expect(v("12.0-rc1") == WineVersion(major: 12, minor: 0, rc: 1), "version: a release candidate tag is parsed")
        expect(v("12.0-rc1")!.text == "12.0-rc1" && v("11.22")!.text == "11.22", "version: shown as Wine writes it")
        expect(v("11.22")! < v("12.0-rc1")!, "version: 12.0-rc1 is newer than 11.22")
        expect(v("12.0-rc1")! < v("12.0-rc2")! && v("12.0-rc9")! < v("12.0-rc10")!, "version: rc numbers in order")
        expect(v("12.0-rc6")! < v("12.0")!, "version: the release is newer than its candidates")
        expect(v("12.0")! < v("12.1")! && v("12.0-rc1")! != v("12.0")!, "version: 12.0 < 12.1, and rc1 is not 12.0")
        // Gcenx rebuilds a release under a tag like "11.6_1".
        expect(v("11.6_1") == WineVersion(major: 11, minor: 6, rev: 1), "version: a rebuild tag is parsed")
        expect(v("11.22")! < v("11.22_1")! && v("11.22_1")! < v("11.23")!, "version: a rebuild sits after its release")
        expect(v("12.0-rc1_1") == WineVersion(major: 12, minor: 0, rc: 1, rev: 1), "version: a rebuilt candidate")

        func st(_ ver: String?, _ sha: String?) -> WineFixState { WineStatusCore.state(version: ver, driverSHA: sha) }
        expect(st(nil, nil) == .notInstalled, "state: no Wine")
        expect(st("wine-11.22 (Staging)", other) == .fixedUpstream(v("11.22")!), "state: 11.22 has the fix itself")
        expect(st("wine-12.0 (Staging)", other) == .fixedUpstream(v("12.0")!), "state: newer majors too")
        expect(st("wine-11.16 (Staging)", ours) == .patched, "state: 11.16 with our driver")
        expect(st("wine-11.16 (Staging)", orig) == .patchable, "state: 11.16 as shipped can be patched")
        // THE TRAP: a different 11.16 build must not be offered our patch.
        expect(st("wine-11.16 (Staging)", other) == .needsUpdate(v("11.16")),
               "state: an 11.16 with an unknown driver is not patchable")
        expect(st("wine-11.21 (Staging)", other) == .needsUpdate(v("11.21")), "state: 11.21 needs an update")
        // THE TRAP: these have the fix. needsUpdate here means "drawing can lag"
        // on screen, sharp text off by default, and an offer of an older Wine.
        expect(st("wine-12.0-rc1 (Staging)", other) == .fixedUpstream(v("12.0-rc1")!),
               "state: 12.0-rc1 has the fix itself")
        expect(st("wine-12.0-rc4 (Staging)", orig) == .fixedUpstream(v("12.0-rc4")!),
               "state: a release candidate is never offered our 11.16 patch")
        expect(st("wine-11.0-rc3 (Staging)", other) == .needsUpdate(v("11.0-rc3")),
               "state: an old release candidate (before the fix) needs an update")
        expect(st("wine-11.22-rc1", other) == .needsUpdate(v("11.22-rc1")),
               "state: a candidate OF the first fixed release does not count as fixed")

        let none: [(tag: String, url: String)] = [("11.20", "u20"), ("11.21", "u21")]
        let t1 = WineStatusCore.updateTarget(releases: none)
        expect(t1.version == v("11.23")! && !t1.patch && t1.url == WineStatusCore.fallbackFixedURL,
               "update: no fixed release in the list -> 11.23 from the link in the app, no patch")
        let t2 = WineStatusCore.updateTarget(releases: none + [("11.23", "u23"), ("11.22", "u22")])
        expect(t2.version == v("11.23")! && !t2.patch && t2.url == "u23",
               "update: the newest fixed release wins, no patch")
        let t3 = WineStatusCore.updateTarget(releases: [("11.22-rc1", "x"), ("nonsense", "y")])
        expect(!t3.patch && t3.url == WineStatusCore.fallbackFixedURL,
               "update: tags that are not versions, or are before the fix, are ignored")

        // THE TRAP: what Setup installs for a new user. On 2026-11-10 Gcenx's
        // list looked like this, newest first, and "take the newest" gave
        // 11.21: no fix, and our patch does not fit it.
        let today: [(tag: String, url: String)] = [("11.21", "u21"), ("11.20", "u20"), ("11.18", "u18"),
            ("11.17", "u17"), ("11.16", "u16"), ("11.6_1", "u6"), ("11.0_1", "u0")]
        let t4 = WineStatusCore.updateTarget(releases: today)
        expect(t4.url == WineStatusCore.fallbackFixedURL && !t4.patch && t4.version == v("11.23")!,
               "install: with no fixed Wine in the list, a new user gets 11.23, not the newest listed")
        expect(t4.url != "u21", "install: never the newest build just because it is the newest")
        let t5 = WineStatusCore.updateTarget(releases: [])
        expect(t5.url == WineStatusCore.fallbackFixedURL && !t5.patch && t5.version == v("11.23")!,
               "install: offline (no release list) gives 11.23, whose link is in the app")
        // December: the first release candidate is the newest build.
        let t6 = WineStatusCore.updateTarget(releases: [("12.0-rc1", "urc1")] + today)
        expect(t6.url == "urc1" && !t6.patch && t6.version == v("12.0-rc1")!,
               "install: 12.0-rc1 has the fix, so it is installed, not 11.16")
        let t7 = WineStatusCore.updateTarget(releases: [("12.0-rc1", "urc1"), ("11.22", "u22")] + today)
        expect(t7.url == "urc1" && !t7.patch, "install: 12.0-rc1 wins over 11.22")
        let t8 = WineStatusCore.updateTarget(releases: [("12.0-rc2", "urc2"), ("12.0", "u120"), ("12.0-rc1", "urc1")])
        expect(t8.url == "u120", "install: the release wins over its candidates, whatever the order")
        let t9 = WineStatusCore.updateTarget(releases: [("11.22", "u22"), ("11.22_1", "u22b")] + today)
        expect(t9.url == "u22b" && !t9.patch, "install: a rebuild of a fixed release wins over the first build")

        // The Terminal route gets the same build as the in-app install.
        let ic = WineStatusCore.installCommand
        expect(ic("/A B/install-wine.sh", WineStatusCore.patchBaseURL)
               == "WINE_URL='\(WineStatusCore.patchBaseURL)' bash '/A B/install-wine.sh'",
               "terminal: the chosen build is passed to the script")
        expect(ic("/x.sh", nil) == "bash '/x.sh'", "terminal: no build chosen, the script runs as before")
        // The command sits inside an AppleScript string in double quotes.
        for bad in ["https://a/b'c", "https://a/b\"c", "https://a/b\\c", "https://a/$(x)", "https://a/`x`",
                    "https://a/b c", "http://a/b", "file:///a"] {
            expect(ic("/x.sh", bad) == "bash '/x.sh'", "terminal: an unsafe URL is not passed on (\(bad))")
        }

        // Which file in a Gcenx release is the Wine Staging download.
        // THE TRAP: on 2026-11-30 Gcenx renamed every file from
        // wine-staging-<tag>-osx64.tar.xz to wine-staging-<tag>-macos-x64.tar.xz.
        // The app matched the old name exactly, found no release, and its 11.16
        // link was a 404: Install Wine and Update Wine broke for everyone.
        let isDL = WineStatusCore.isStagingDownload
        expect(isDL("wine-staging-11.23-macos-x64.tar.xz", "11.23"), "files: the new name counts (macos-x64)")
        expect(isDL("wine-staging-11.16-osx64.tar.xz", "11.16"), "files: the old name still counts (osx64)")
        expect(isDL("Wine-Staging-11.23-macOS-x64.tar.xz", "11.23"), "files: any case")
        expect(isDL("wine-staging-11.22_1-macos-x64.tar.xz", "11.22_1"), "files: a Gcenx rebuild's tag")
        expect(isDL("wine-staging-12.0-rc1-macos-x64.tar.xz", "12.0-rc1"), "files: a release candidate's own file")
        expect(!isDL("wine-devel-11.23-macos-x64.tar.xz", "11.23"), "files: not wine-devel")
        expect(!isDL("wine-stable-11.0-macos-x64.tar.xz", "11.0"), "files: not wine-stable")
        expect(!isDL("wine-staging-11.23-macos-arm64.tar.xz", "11.23"), "files: not an arm64 build")
        expect(!isDL("wine-staging-11.23-macos-x64.pkg", "11.23"), "files: not a .pkg")
        expect(!isDL("wine-staging-11.16-macos-x64.tar.xz", "11.1"), "files: 11.1 is not 11.16")
        expect(!isDL("wine-staging-12.0-rc1-macos-x64.tar.xz", "12.0"), "files: 12.0 does not take 12.0-rc1's file")
        expect(!isDL("wine-staging-11.22-macos-x64.tar.xz", "11.23"), "files: another release's file")
        // THE TRAP, again: the next rename. Prefix plus "x64.tar.xz" caught
        // osx64 -> macos-x64 but not much else. The rule now is "staging" and
        // "x64" anywhere in a tar archive's name. Putting the prefix rule back
        // fails all of these but the macOS-version one.
        expect(isDL("wine-staging-11.24-macos-x86_64.tar.xz", "11.24"), "rename: x86_64 instead of x64")
        expect(isDL("wine-staging-11.24-macos-x64.tar.zst", "11.24"), "rename: another tar compression")
        expect(isDL("wine-11.24-staging-macos-x64.tar.xz", "11.24"), "rename: the words in another order")
        expect(isDL("wine-staging-macos-x64.tar.xz", "11.24"), "rename: no version in the name, the release says it")
        expect(isDL("wine-staging-11.24-macos-10.15-x64.tar.xz", "11.24"), "rename: a macOS version next to Wine's")
        expect(isDL("wine-staging-11.22-macos-x64.tar.xz", "11.22_1"), "rename: a rebuild's file without the _1")
        expect(isDL("wine-staging-osx64.tar.xz", "11.24"), "rename: osx64 still counts as x64")
        // ...and the loose rule still refuses what is not the download.
        expect(!isDL("wine-staging-11.24-macos-x64.dmg", "11.24"), "rename: not a .dmg")
        expect(!isDL("wine-staging-11.24-macos-x64.zip", "11.24"), "rename: not a .zip")
        expect(!isDL("wine-staging-11.24-macos-arm64.tar.xz", "11.24"), "rename: not arm64, wherever the words sit")
        expect(!isDL("wine-devel-11.24-macos-x86_64.tar.xz", "11.24"), "rename: not wine-devel with x86_64")
        expect(!isDL("wine-staging-11.24-macos-10.15-x64.tar.xz", "11.2"), "rename: 11.2 is not 11.24 or 10.15")
        expect(!isDL("wine-staging-12.0-rc1-x86_64.tar.zst", "12.0"), "rename: 12.0 still does not take rc1's file")
        let vs = WineStatusCore.versions(in:)
        expect(vs("wine-staging-12.0-rc1_2-macos-10.15-x64.tar.xz") == ["12.0-rc1", "10.15"],
               "versions: a candidate with a rebuild, and a macOS version")
        expect(vs("wine-staging-macos-x86_64.tar.xz").isEmpty, "versions: x64 and x86_64 are not versions")
        // Two files fit: the plain build, not a symbols archive next to it.
        let twoFit: [(name: String, url: String)] = [
            ("wine-staging-11.24-macos-x64-dsym.tar.xz", "https://g/11.24/dsym"),
            ("wine-staging-11.24-macos-x64.tar.xz", "https://g/11.24/plain")]
        expect(WineStatusCore.stagingDownload(tag: "11.24", files: twoFit) == "https://g/11.24/plain",
               "files: when two fit, the shortest name")

        // Gcenx's 11.23 release as it is on 2026-12-12: devel first, then staging.
        let files23: [(name: String, url: String)] = [
            ("wine-devel-11.23-macos-x64.tar.xz", "https://g/11.23/wine-devel-11.23-macos-x64.tar.xz"),
            ("wine-staging-11.23-macos-x64.tar.xz", "https://g/11.23/wine-staging-11.23-macos-x64.tar.xz")]
        expect(WineStatusCore.stagingDownload(tag: "11.23", files: files23)
               == "https://g/11.23/wine-staging-11.23-macos-x64.tar.xz", "files: 11.23's staging file, not devel")
        expect(WineStatusCore.stagingDownload(tag: "11.23", files: [files23[0]]) == nil,
               "files: a release with only devel gives nothing")
        // The whole route on Gcenx's list of 2026-12-12, newest first: 11.23
        // (the fix built in) is installed, with no patch. With the old exact
        // name nothing matched and this gave 11.16 plus a dead link.
        let dec12 = ["11.23", "11.21", "11.20", "11.18", "11.17", "11.16"].compactMap { tag -> (tag: String, url: String)? in
            let f = [("wine-devel-\(tag)-macos-x64.tar.xz", "https://g/\(tag)/d"),
                     ("wine-staging-\(tag)-macos-x64.tar.xz", "https://g/\(tag)/s")]
            return WineStatusCore.stagingDownload(tag: tag, files: f).map { (tag, $0) }
        }
        expect(dec12.count == 6, "install: every release on 2026-12-12 has a staging file found")
        let t10 = WineStatusCore.updateTarget(releases: dec12)
        expect(t10.version == v("11.23")! && !t10.patch && t10.url == "https://g/11.23/s",
               "install: on 2026-12-12 a new user gets Wine Staging 11.23, the fix built in")
        // The 11.16 link for the patch route (and offline) is the name that exists now.
        expect(WineStatusCore.patchBaseURL.hasSuffix("/11.16/wine-staging-11.16-macos-x64.tar.xz"),
               "install: the 11.16 link uses Gcenx's current file name")
        expect(isDL((WineStatusCore.patchBaseURL as NSString).lastPathComponent, "11.16"),
               "install: and that name is one the release list would find too")
        // THE TRAP: the fallback was 11.16 plus our patch, from a link in the
        // app that went dead when Gcenx renamed old releases' files too. It is
        // 11.23 now: out, checked, the fix built in, and today's file name.
        expect(WineStatusCore.fallbackFixedURL.hasSuffix("/11.23/wine-staging-11.23-macos-x64.tar.xz"),
               "fallback: the 11.23 link uses Gcenx's current file name")
        expect(isDL((WineStatusCore.fallbackFixedURL as NSString).lastPathComponent, "11.23"),
               "fallback: and that name is one the release list would find too")
        expect(WineStatusCore.fallbackFixed >= WineStatusCore.firstFixed,
               "fallback: 11.23 has the fix, so it needs no patch")
        // The brake (a fixed Wine found bad, firstFixed raised past it): back to
        // 11.16 plus our patch, with 11.16's link from the list when it is there.
        let brake = v("11.24")!
        let renamed = [("11.23", "https://g/11.23/new-name"), ("11.16", "https://g/11.16/new-name")]
        let t11 = WineStatusCore.updateTarget(releases: renamed, firstFixed: brake)
        expect(t11.url == "https://g/11.16/new-name" && t11.patch && t11.version == v("11.16")!,
               "brake: 11.23 does not count, 11.16 plus patch, its link from the list")
        let t12 = WineStatusCore.updateTarget(releases: [("11.16_1", "https://g/11.16_1/x")], firstFixed: brake)
        expect(t12.url == WineStatusCore.patchBaseURL && t12.patch,
               "brake: a rebuild of 11.16 is not the build our patch fits, the link in the app is used")
        let t13 = WineStatusCore.updateTarget(releases: [], firstFixed: brake)
        expect(t13.url == WineStatusCore.patchBaseURL && t13.patch, "brake: offline, 11.16 plus patch")

        // A failed install says what was tried, why, and how to do it by hand.
        let fk = WineStatusCore.installFailureKind
        let ft = { (u: String?, o: String) in WineStatusCore.installFailureText(url: u, output: o) }
        let u23 = WineStatusCore.fallbackFixedURL
        let gone = "Wine build: wine-staging-11.23-macos-x64.tar.xz\n\nERROR: GitHub says this file is not there (404):\n  \(u23)\n"
        expect(fk(gone) == .gone, "failure: a 404 is read as gone")
        let gt = ft(u23, gone)
        expect(gt.contains("wine-staging-11.23-macos-x64.tar.xz") && gt.contains("renamed") && gt.contains("404"),
               "failure: gone names the file it tried and says it was probably renamed")
        expect(gt.contains(WineStatusCore.releasesPage) && gt.contains("\"staging\" and \"x64\"")
               && gt.contains("the line below"),
               "failure: and how to install by hand, the command in the field below")
        let net = "ERROR: the download stopped (curl error 6):\n  \(u23)\n"
        expect(fk(net) == .stopped && ft(u23, net).contains("internet connection"),
               "failure: a broken download says to check the connection")
        let tarFail = "Extracting…\nERROR: no .app found inside the download.\n"
        expect(fk(tarFail) == .other && ft(nil, tarFail).contains("The installer said: ERROR: no .app found"),
               "failure: anything else quotes the installer's own ERROR line")
        expect(fk("") == .other && ft(nil, "").hasPrefix("Installing Wine didn't finish."),
               "failure: no output, no URL: still a message and the steps")
        let manual = WineStatusCore.manualSteps(commandBelow: false)
        expect(manual.contains(WineStatusCore.unquarantineCommand) && !manual.contains("the line below"),
               "manual: without the field, the command is in the steps")
        // Update Wine put the old Wine back (SetupUI.installWineInApp): the
        // dialog says so, because "SAI no longer starts" is what someone with
        // no Wine left would otherwise fear. And only then.
        let back = WineStatusCore.installFailureText(url: u23, output: gone, previousWineRestored: true)
        expect(back.contains("previous Wine is back") && back.contains("renamed") && back.contains(WineStatusCore.releasesPage),
               "update failed: the old Wine is back, said along with why and the steps")
        expect(!gt.contains("previous Wine"), "install failed: no word of a previous Wine that was never there")

        // Pen cannot install Wine itself at all: no Terminal, no installer.
        let nt = WineStatusCore.noTerminalText(url: u23)
        expect(nt.contains("couldn't open Terminal") && nt.contains("wine-staging-11.23-macos-x64.tar.xz")
               && nt.contains("Automation") && nt.contains(WineStatusCore.releasesPage),
               "no Terminal: says so, names the file and where macOS allows it, and the steps")
        expect(WineStatusCore.noInstallerText.contains("missing its Wine installer")
               && WineStatusCore.noInstallerText.contains(WineStatusCore.releasesPage),
               "no installer: says so, and the steps")

        // The dialogs. A dialog whose AppleScript does not compile is never
        // seen at all (OsaQuote.swift), so each is compiled here.
        for gone in [true, false] {
            let d = WineStatusCore.failureDialogScript(text: back, gone: gone)
            expect(compiles(d), "failure dialog (gone: \(gone)): compiles, so it is seen")
            expect(d.contains(osaQuote(WineStatusCore.unquarantineCommand)), "failure dialog: the command in its field")
            expect(d.contains("default button \"\(gone ? "Open releases page" : "Try in Terminal")\""),
                   "failure dialog: a 404 defaults to the releases page, the same download would fail again")
        }
        for t in [nt, WineStatusCore.noInstallerText] {
            let d = WineStatusCore.manualInstallDialogScript(text: t)
            expect(compiles(d) && d.contains("\"Open releases page\"") && d.contains(osaQuote(WineStatusCore.unquarantineCommand)),
                   "by-hand dialog: compiles, the releases page button and the command")
        }

        for t in [gt, ft(u23, net), ft(nil, tarFail), manual, back, nt, WineStatusCore.noInstallerText] {
            expect(!t.contains("\u{2014}"), "failure: no em dash in what the dialog shows")
        }

        // What Setup says once Wine is installed, from the new Wine itself.
        let il = WineStatusCore.installedLine
        expect(il("wine-11.23 (Staging)") == "Wine Staging 11.23 installed", "installed: names Staging and the version")
        expect(il("wine-11.23 (Staging)\n") == "Wine Staging 11.23 installed", "installed: a trailing newline is fine")
        expect(il("wine-12.0-rc1 (Staging)") == "Wine Staging 12.0-rc1 installed", "installed: a release candidate")
        expect(il("wine-11.16") == "Wine 11.16 installed", "installed: a Wine that is not Staging")
        expect(il(nil) == "Wine installed", "installed: no answer from Wine, no made-up version")
        expect(il("command not found") == "Wine installed", "installed: an answer that is not a version")

        // What each line of install-wine.sh shows while Wine installs.
        let ip = WineStatusCore.installProgress
        let dl = ip("######################                         42.0%", "Wine Staging 11.23")
        expect(dl?.text == "Downloading Wine Staging 11.23… 42.0%" && dl?.fraction == 0.42,
               "progress: curl's bar becomes the named download and its share")
        expect(ip("####  42.0%", nil)?.text == "Downloading Wine… 42.0%", "progress: no name, just Wine")
        expect(ip("#################################### 100.0%", "W")?.fraction == 1, "progress: 100% is the end")
        expect(ip("Extracting…", "W").map { $0.text == "Extracting…" && $0.fraction == nil } == true,
               "progress: extracting has no amount, so the bar moves")
        expect(ip("Installing to /Applications/Wine Staging.app …", "W")?.fraction == nil,
               "progress: installing has no amount either")
        expect(ip("Finding the latest Wine Staging build for macOS…", nil)?.fraction == nil,
               "progress: finding the build, a moving bar")
        expect(ip("✅ Done! Wine Staging is installed: wine-11.23 (Staging)", "W")?.fraction == 1,
               "progress: done fills the bar")
        expect(ip("Wine build: wine-staging-11.23-macos-x64.tar.xz", "W") == nil, "progress: other lines change nothing")
        expect(ip("   ", "W") == nil, "progress: an empty line changes nothing")
        expect(WineStatusCore.percent(in: "#### 7.5%") == 7.5 && WineStatusCore.percent(in: "no number") == nil,
               "progress: the percent is read from before the %")

        // Update Wine's safety net (WineTrash.swift), on real folders.
        let tdir = NSTemporaryDirectory() + "winetrash-\(UUID().uuidString)"
        let fm = FileManager.default
        let trashed = URL(fileURLWithPath: tdir + "/Trash/Wine Staging.app")
        let apps = tdir + "/Applications/Wine Staging.app"
        func makeWine(_ path: String, _ mark: String) {
            try! fm.createDirectory(atPath: path, withIntermediateDirectories: true)
            try! mark.write(toFile: path + "/mark", atomically: true, encoding: .utf8)
        }
        func mark(_ path: String) -> String? { try? String(contentsOfFile: path + "/mark", encoding: .utf8) }
        try! fm.createDirectory(atPath: tdir + "/Applications", withIntermediateDirectories: true)
        makeWine(trashed.path, "old")
        expect(WineTrash.putBack(trashed, to: apps) && mark(apps) == "old" && !fm.fileExists(atPath: trashed.path),
               "put back: the install failed, the old Wine is in Applications again")
        // A Wine is there (the new one did arrive, or the person put one
        // there): it is never replaced by the old one.
        try? fm.removeItem(at: trashed); makeWine(trashed.path, "old")
        try? fm.removeItem(atPath: apps); makeWine(apps, "new")
        expect(!WineTrash.putBack(trashed, to: apps) && mark(apps) == "new" && mark(trashed.path) == "old",
               "put back: never over a Wine that is there, and the old one stays in the Trash")
        try? fm.removeItem(atPath: apps)
        expect(!WineTrash.putBack(nil, to: apps) && !fm.fileExists(atPath: apps),
               "put back: no previous Wine (a first install), nothing to put back")
        try? fm.removeItem(at: trashed)
        expect(!WineTrash.putBack(trashed, to: apps) && !fm.fileExists(atPath: apps),
               "put back: emptied from the Trash meanwhile, false and nothing made up")
        try? fm.removeItem(atPath: tdir)

        if failures > 0 { print("\(failures) FAILED"); exit(1) }
        print("All WinePatchCore tests passed.")
    }
}
