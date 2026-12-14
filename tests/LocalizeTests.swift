// LocalizeTests.swift — Pen in Japanese (wacom-helper/Localize.swift): the
// language chosen in Advanced is kept and read back, "Same as the Mac" picks
// what macOS picks, and every dialog still compiles with its Japanese text.
//
// The dialogs go to the real osascript, wrapped in `if false`, so nothing is
// shown. Japanese comes from wacom-helper/ja.lproj/Localizable.strings, the
// file the app ships (Localize.override), passed as the first argument.
//
// tests/localization-check.py checks the table itself: every L() has its
// Japanese, with the same placeholders, and no comparison is made with the
// English of a translated button. This checks what the table goes into.

import Foundation

var failures = 0
func expect(_ cond: Bool, _ name: String, file: StaticString = #file, line: UInt = #line) {
    if cond { print("  ok   \(name)") }
    else { print("  FAIL \(name)  (\(file):\(line))"); failures += 1 }
}

/// Does this AppleScript compile? Wrapped in `if false`, so nothing is shown.
func compiles(_ script: String) -> Bool {
    let f = NSTemporaryDirectory() + "pen-ja-\(getpid()).applescript"
    guard (try? ("if false then\n" + script + "\nend if\n").write(toFile: f, atomically: true, encoding: .utf8)) != nil
    else { return false }
    defer { try? FileManager.default.removeItem(atPath: f) }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = [f]
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    p.waitUntilExit()
    return p.terminationStatus == 0
}

/// The buttons of a dialogScript, as written: {"a", "b"}.
func buttons(in script: String) -> [String] {
    guard let r = script.range(of: "buttons {"),
          let end = script[r.upperBound...].firstIndex(of: "}") else { return [] }
    return script[r.upperBound..<end].components(separatedBy: "\", \"")
        .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
}

@main
struct LocalizeTests {
    static func main() {
        guard CommandLine.arguments.count > 1,
              let ja = Localize.load(stringsFile: CommandLine.arguments[1]), ja.count > 100 else {
            print("  FAIL usage: localize-tests path/to/ja.lproj/Localizable.strings (could not read it)")
            exit(1)
        }

        print("The language chosen in Advanced:")
        // A domain of the tests' own, never Pen's (app.saipenpressure.mac):
        // running the tests must not change the language of the Pen in use.
        let domain = "app.saipenpressure.tests.language"
        let d = UserDefaults(suiteName: domain)!
        d.removePersistentDomain(forName: domain)
        defer {
            // Emptied, cfprefsd still leaves the file behind: take that too.
            d.removePersistentDomain(forName: domain)
            try? FileManager.default.removeItem(atPath: NSHomeDirectory() + "/Library/Preferences/\(domain).plist")
        }
        expect(Localize.choice(in: d, domain: domain) == .system, "nothing chosen yet: Same as the Mac")
        Localize.choose(.ja, in: d)
        expect(Localize.choice(in: d, domain: domain) == .ja, "日本語 chosen: read back as 日本語")
        // What macOS reads at the next launch: the app's own AppleLanguages.
        expect(d.persistentDomain(forName: domain)?["AppleLanguages"] as? [String] == ["ja"],
               "日本語 is stored as Pen's own AppleLanguages, [ja], where macOS looks at launch")
        Localize.choose(.en, in: d)
        expect(Localize.choice(in: d, domain: domain) == .en, "English chosen: read back as English")
        // THE TRAP: d.array(forKey:) sees the Mac's own AppleLanguages too, so
        // after this the menu would say English or 日本語, never Same as the Mac.
        Localize.choose(.system, in: d)
        expect(Localize.choice(in: d, domain: domain) == .system,
               "Same as the Mac chosen: read back as Same as the Mac, whatever the Mac's languages are")
        expect(d.persistentDomain(forName: domain)?["AppleLanguages"] == nil,
               "Same as the Mac leaves no AppleLanguages of Pen's own, so the Mac's apply")

        print("What each choice reads back as:")
        expect(AppLanguage.from(appleLanguages: ["ja-JP", "en-US"]) == .ja, "ja-JP: 日本語")
        expect(AppLanguage.from(appleLanguages: ["en-GB"]) == .en, "en-GB: English")
        // Set for Pen in System Settings, a language Pen does not have: it
        // shows English either way, but the menu must not claim English was
        // chosen in Advanced.
        expect(AppLanguage.from(appleLanguages: ["ru-RU"]) == .system, "ru-RU (not one of Pen's): Same as the Mac")
        expect(AppLanguage.from(appleLanguages: nil) == .system, "none: Same as the Mac")

        print("The language Pen shows:")
        expect(Localize.shows(.ja, macLanguages: ["en-GB"]) == "ja", "日本語 on an English Mac: Japanese")
        expect(Localize.shows(.en, macLanguages: ["ja-JP"]) == "en", "English on a Japanese Mac: English")
        expect(Localize.shows(.system, macLanguages: ["ja-JP", "en-US"]) == "ja", "Same as the Mac, Japanese first: Japanese")
        expect(Localize.shows(.system, macLanguages: ["en-GB", "ja-JP"]) == "en", "Same as the Mac, English first: English")
        expect(Localize.shows(.system, macLanguages: ["ru-RU", "ja-JP"]) == "ja",
               "Same as the Mac, Russian then Japanese: Japanese (the first of Pen's two)")
        expect(Localize.shows(.system, macLanguages: ["ru-RU", "de-DE"]) == "en", "Same as the Mac, neither: English")

        print("English where there is no table:")
        Localize.override = nil
        expect(L("Cancel") == "Cancel", "no app bundle: every L() is the English")
        expect(L("Updated to %@.\n\nmacOS has dropped the Input Monitoring permission, because every "
                 + "build of this app is signed differently and it sees a new app. Nothing else changed: "
                 + "SAI, your licence, brushes and settings are untouched.\n\n"
                 + "Grant it again and the pen works as before.", "0.4.2").hasPrefix("Updated to 0.4.2."),
               "a format fills in its value")

        Localize.override = ja
        print("Every Japanese text, in a dialog, compiles (\(ja.count) of them):")
        // 150 dialogs to a script, so this takes a second, not a minute; one
        // at a time only to name the ones that broke it. Not all in one:
        // past 762 dialogs in one script osascript stops with "No result was
        // returned from some part of this expression" (-2763), even inside
        // `if false`, whatever the texts (seen 2026-12-14 at 772 texts).
        let all = ja.values.sorted()
        func dialog(_ v: String) -> String {
            dialogScript(v, buttons: [v, L("Cancel")], default: v, cancel: L("Cancel"), title: v, answer: v)
        }
        var broken: [String] = []
        for start in stride(from: 0, to: all.count, by: 150) {
            let chunk = Array(all[start..<min(start + 150, all.count)])
            if !compiles(chunk.map { "set x to " + dialog($0) }.joined(separator: "\n")) {
                broken += chunk.filter { !compiles(dialog($0)) }
                if broken.isEmpty { broken.append("(a whole group, none on its own) " + chunk[0]) }
            }
        }
        expect(broken.isEmpty, broken.isEmpty ? "all \(all.count) texts, as message, button, title and answer"
               : "texts that break a dialog: \(broken.prefix(5).map { String($0.prefix(40)) })")
        expect(compiles(alertScript(L("Done. SAI is installed in:\n\n%@", "~/SAI2-pressure/drive_c/SAI2"))),
               "an alert in Japanese compiles")

        print("The dialogs made in the cores, in Japanese:")
        // Each: it compiles, its buttons are the Japanese the caller compares
        // the answer with, and a Cancel is named (in Japanese AppleScript does
        // not know キャンセル by itself, and Escape would do nothing).
        let noSAI = SetupAdvice.noSAIDialogScript
        expect(compiles(noSAI), "no SAI found: compiles")
        expect(buttons(in: noSAI) == [ja["Cancel"]!, ja["Open official site"]!, ja["Choose folder…"]!],
               "no SAI found: キャンセル, the site and Choose folder, in Japanese (SetupUI.chooseSAI compares with them)")
        expect(noSAI.contains("cancel button " + osaQuote(ja["Cancel"]!)), "no SAI found: its キャンセル is the cancel button")
        expect(noSAI.contains(osaQuote(ja[
            "Pen didn't find SAI on this Mac.\n\nIf you have it, choose its folder next: the one with sai2.exe in it.\n\n"
            + "If not, SAI comes from SYSTEMAX. Download PaintTool SAI Ver.2 from their site, unzip it, then choose that folder here."]!)),
               "no SAI found: the message is the Japanese one")

        for (gone, name) in [(true, "404"), (false, "network")] {
            let text = WineStatusCore.installFailureText(
                url: "https://github.com/Gcenx/macOS_Wine_builds/releases/download/v11.23/wine-staging-11.23-osx64.tar.xz",
                output: gone ? "curl: (22) The requested URL returned error: 404" : "curl: (6) Could not resolve host",
                previousWineRestored: !gone)
            let s = WineStatusCore.failureDialogScript(text: text, gone: gone)
            expect(compiles(s), "Couldn't install Wine (\(name)): compiles")
            expect(buttons(in: s) == [ja["Close"]!, ja["Try in Terminal"]!, ja["Open releases page"]!],
                   "Couldn't install Wine (\(name)): the buttons SetupUI compares with, in Japanese")
            expect(s.contains("default button " + osaQuote(ja[gone ? "Open releases page" : "Try in Terminal"]!)),
                   "Couldn't install Wine (\(name)): the default button, in Japanese")
            expect(s.contains(osaQuote(WineStatusCore.unquarantineCommand)),
                   "Couldn't install Wine (\(name)): the Terminal command stays as it is, to copy")
        }
        let manual = WineStatusCore.manualInstallDialogScript(text: WineStatusCore.noInstallerText)
        expect(compiles(manual), "Install Wine by hand: compiles")
        expect(buttons(in: manual) == [ja["Close"]!, ja["Open releases page"]!],
               "Install Wine by hand: the button main.swift compares with, in Japanese")

        for p in [WineStartProblem.needsRosetta, .cannotStart(code: 86), .failed(status: 1)] {
            let (s, button) = WineStartCore.fixDialog(p)
            expect(compiles(s), "Wine can't start (\(p)): compiles")
            expect(buttons(in: s).last == button && button.range(of: "[ぁ-んァ-ヶ]", options: .regularExpression) != nil,
                   "Wine can't start (\(p)): the button it answers with is the Japanese one shown (\(button))")
        }

        if failures > 0 { print("\(failures) FAILED"); exit(1) }
        print("all passed")
    }
}
