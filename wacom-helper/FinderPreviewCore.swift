// FinderPreviewCore.swift — what the Setup row for Finder's .sai2 previews
// (quicklook/) says, from facts gathered in the background by
// FinderPreview.swift. Pure, so tests/FinderPreviewTests.swift can go through
// every case without touching macOS's list of extensions.

enum FinderPreviewCore {
    /// What macOS knows of one of our two extensions.
    enum Registration: Equatable { case missing, off, on }

    /// The answer to the real test: did macOS make a picture of the test drawing?
    enum Check: Equatable { case works, noPicture }

    struct Row: Equatable { let ok: Bool; let detail: String }

    /// What `pluginkit -m -i <id>` printed, read for `id`. A line looks like
    /// "-    app.saipenpressure.mac.Thumbnail(0.4.1)": the first column is the
    /// choice made in System Settings, "-" turned off, "+" turned on, a space
    /// for none, which for Quick Look means on. No line for `id`: macOS does
    /// not know the extension. Only the election column and spaces may come
    /// before the id, so "x.app.saipenpressure.mac.Thumbnail" is not ours.
    static func registration(pluginkitOutput out: String, id: String) -> Registration {
        for line in out.split(separator: "\n") {
            guard let at = line.range(of: id + "(") else { continue }
            let before = line[..<at.lowerBound]
            guard before.allSatisfy({ " \t+-!=".contains($0) }) else { continue }
            return before.contains("-") ? .off : .on
        }
        return .missing
    }

    /// After Repair, when the row is still not green: what else can be done
    /// by hand. nil when it works (or is still checking).
    ///
    /// THE TRAP: Repair was the end of the road. When it did not help, the row
    /// said "On, but macOS made no picture" and nothing else, and with Pen
    /// paused nobody answers questions. These are steps to try, not a known
    /// cause: opening the app from Applications registers the extensions
    /// (FinderPreview.repair), and qlmanage makes Quick Look start over.
    static func afterRepair(_ row: Row) -> String? {
        guard !row.ok, row.detail != L("Checking…"), row.detail != L("Repairing…") else { return nil }
        return L("Finder previews still don't work after Repair.") + "\n\n"
            + L("Things to try by hand:") + "\n"
            + L("1. Put Pen in your Applications folder and open it from there once.") + "\n"
            + L("2. In System Settings, turn Pen on for Quick Look: General › Login Items & Extensions on macOS 15 and later, Privacy & Security › Extensions on older macOS.") + "\n"
            + L("3. Paste this into Terminal and press Return, so Quick Look starts over:") + "\n"
            + "    " + quickLookResetCommand + "\n\n"
            + L("Then press Repair again.")
    }
    static let quickLookResetCommand = "qlmanage -r && qlmanage -r cache"   // en-only: a command

    /// The row. `check` is nil until the first test is back. Only the picture
    /// decides green. What pluginkit says is used only to word the reason
    /// when there is no picture: on macOS 26 an extension pluginkit listed as
    /// turned off ("-") was still started and still made the picture (tried
    /// 2026-12-12), so "off" proves nothing while the picture comes. Missing
    /// is not held against a picture either: SAI2 Quick Look, the standalone
    /// app, may be the one answering.
    static func row(check: Check?, thumbnail: Registration, repairing: Bool = false) -> Row {
        if repairing { return Row(ok: false, detail: L("Repairing…")) }
        guard let check = check else { return Row(ok: false, detail: L("Checking…")) }
        if check == .works { return Row(ok: true, detail: L("Your drawings show their pictures in Finder")) }
        switch thumbnail {
        case .missing: return Row(ok: false, detail: L("Not set up in macOS yet. Repair sets it up."))
        case .off:     return Row(ok: false, detail: L("Turned off in System Settings. Repair turns it on."))
        case .on:      return Row(ok: false, detail: L("On, but macOS made no picture of a test drawing."))
        }
    }

    /// Tell this person, once, that Finder shows their drawings? Only someone
    /// who already uses Pen (`setUp`: a SAI folder is chosen), and only once.
    ///
    /// THE TRAP: 0.4.1 brought the previews and told nobody in the app. The
    /// update notice names only the version, so everyone who updated had to
    /// find the Finder previews row in Setup by chance. A new user is in the
    /// middle of setting up (Wine, permissions) and sees that row anyway, so a
    /// dialog then would only be one more to click away.
    static func shouldAnnounce(setUp: Bool, told: Bool) -> Bool { setUp && !told }

    /// The one-time dialog.
    static var announcement: String {
        L("""
        New in Pen: your drawings show in Finder.

        A .sai2 file now shows its picture as its icon. Select it and press the space bar to see it bigger, without opening SAI. It comes with Pen, there is nothing to install.

        No pictures? Press Repair on the Finder previews row in Setup.
        """)
    }
}
