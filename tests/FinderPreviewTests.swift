// FinderPreviewTests.swift — the Setup row for Finder's .sai2 previews
// (wacom-helper/FinderPreviewCore.swift): reading what pluginkit prints, and
// what the row says from that and from the real test.
//
// The pluginkit lines are copied from `pluginkit -m -i <id>` on macOS 26: an
// election column, spaces, then "id(version)".

import Foundation

var failures = 0
func expect(_ cond: Bool, _ name: String,
            file: StaticString = #file, line: UInt = #line) {
    if cond { print("  ok   \(name)") }
    else { print("  FAIL \(name)  (\(file):\(line))"); failures += 1 }
}

typealias FP = FinderPreviewCore

@main
enum FinderPreviewTests {
    static func main() {
        let id = "app.saipenpressure.mac.Thumbnail"

        print("== what pluginkit says about our extension ==")
        expect(FP.registration(pluginkitOutput: "     \(id)(0.4.0.1)\n", id: id) == .on,
               "no choice made in System Settings: on (Quick Look's default)")
        expect(FP.registration(pluginkitOutput: "+    \(id)(0.4.0.1)\n", id: id) == .on,
               "\"+\": turned on")
        // TRAP: "-" is the one that matters. Read as on, a user who turned the
        // previews off would be told they are fine, and Repair would be hidden.
        expect(FP.registration(pluginkitOutput: "-    \(id)(0.4.0.1)\n", id: id) == .off,
               "\"-\": turned off in System Settings")
        expect(FP.registration(pluginkitOutput: "", id: id) == .missing,
               "nothing printed: macOS does not know it")
        expect(FP.registration(pluginkitOutput: "     \(id)(0.4.0.1)\t28E48B9D\t2026-12-12\t/Applications/Pen.app\n (1 plug-in)\n", id: id) == .on,
               "the -v form, with the path and the count line")
        // A test build's id has ours inside it ("...mac.qltest.Thumbnail" does
        // not, but one ending in ours does): another app's extension must not
        // count as ours, and its "-" must not turn ours off.
        expect(FP.registration(pluginkitOutput: "-    x.\(id)(1.0)\n", id: id) == .missing,
               "an id that only ends with ours is not ours")
        expect(FP.registration(pluginkitOutput: "     \(id)Extra(1.0)\n", id: id) == .missing,
               "an id that only starts with ours is not ours")
        expect(FP.registration(pluginkitOutput: "-    x.\(id)(1.0)\n     \(id)(0.4.0.1)\n", id: id) == .on,
               "ours found on the next line, after a look-alike")

        print("== the row ==")
        let works = FP.row(check: .works, thumbnail: .on)
        expect(works.ok && works.detail == "Your drawings show their pictures in Finder",
               "the test drawing got its picture: green")
        // TRAP: before the first answer is in, the row must not be green. It
        // reads the last answer every second, and "not known yet" is not "works".
        expect(FP.row(check: nil, thumbnail: .on) == .init(ok: false, detail: "Checking…"),
               "no answer yet: Checking…, not green")
        expect(FP.row(check: .works, thumbnail: .on, repairing: true)
                   == .init(ok: false, detail: "Repairing…"),
               "while Repair runs: Repairing…")
        // The standalone app answering for us: our own extensions missing, the
        // picture there all the same. That is working previews.
        expect(FP.row(check: .works, thumbnail: .missing).ok,
               "SAI2 Quick Look answering instead: still green")
        // TRAP: only the picture decides. On macOS 26 an extension pluginkit
        // listed as off ("-") was still started and still made the picture
        // (tried 2026-12-12), so going by pluginkit would show a problem that
        // is not there.
        expect(FP.row(check: .works, thumbnail: .off).ok,
               "a picture is green even when pluginkit says off")
        let notSetUp = FP.row(check: .noPicture, thumbnail: .missing)
        expect(!notSetUp.ok && notSetUp.detail.hasPrefix("Not set up"),
               "no picture, not registered: Not set up, Repair sets it up")
        let off = FP.row(check: .noPicture, thumbnail: .off)
        expect(!off.ok && off.detail.hasPrefix("Turned off"),
               "no picture, turned off: says System Settings")
        let onButNothing = FP.row(check: .noPicture, thumbnail: .on)
        expect(!onButNothing.ok && onButNothing.detail.hasPrefix("On, but"),
               "no picture although on: says so, not \"Not set up\"")
        // TRAP: registered and switched on is not the same as working. Only
        // the picture makes it green.
        expect(!FP.row(check: .noPicture, thumbnail: .on).ok,
               "registered and on, but no picture: not green")
        // After Repair, still red: steps to try by hand. Only then.
        let ar = FP.afterRepair
        expect(ar(works) == nil, "after Repair: works, nothing to say")
        expect(ar(FP.row(check: nil, thumbnail: .on)) == nil, "after Repair: still checking, nothing yet")
        expect(ar(FP.row(check: .works, thumbnail: .on, repairing: true)) == nil, "after Repair: still repairing, nothing yet")
        for r in [onButNothing, off, notSetUp] {
            let m = ar(r)
            expect(m?.contains("Applications") == true && m?.contains("Quick Look") == true
                   && m?.contains(FP.quickLookResetCommand) == true,
                   "after Repair: \(r.detail) gives the steps, Quick Look in Settings and the command")
            expect(m.map { !$0.contains("\u{2014}") } == true, "after Repair: no em dash")
        }

        // UI text: no em dashes (they read as a pause the sentence did not need).
        for r in [works, notSetUp, off, onButNothing] {
            expect(!r.detail.contains("\u{2014}"), "no em dash in: \(r.detail)")
        }

        // Telling people, once, that Finder shows their drawings.
        // THE TRAP: 0.4.1 told nobody in the app; and a new user, mid-setup,
        // must not get one more dialog.
        let tell = FinderPreviewCore.shouldAnnounce
        expect(tell(true, false), "announce: someone who uses Pen and was not told is told")
        expect(!tell(true, true), "announce: only once")
        expect(!tell(false, false), "announce: not a new user who has not chosen a SAI folder yet")
        let a = FinderPreviewCore.announcement
        expect(a.contains(".sai2") && a.contains("Finder") && a.contains("space bar"),
               "announce: says what it is and how to see it bigger")
        expect(a.contains("Repair") && a.contains("Finder previews"), "announce: and what to do if no pictures show")
        expect(!a.contains("\u{2014}"), "announce: no em dash")

        print(failures == 0 ? "All FinderPreviewCore tests passed." : "\(failures) FinderPreviewCore test(s) FAILED.")
        exit(failures == 0 ? 0 : 1)
    }
}
