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

    /// The row. `check` is nil until the first test is back. Only the picture
    /// decides green. What pluginkit says is used only to word the reason
    /// when there is no picture: on macOS 26 an extension pluginkit listed as
    /// turned off ("-") was still started and still made the picture (tried
    /// 2026-12-12), so "off" proves nothing while the picture comes. Missing
    /// is not held against a picture either: SAI2 Quick Look, the standalone
    /// app, may be the one answering.
    static func row(check: Check?, thumbnail: Registration, repairing: Bool = false) -> Row {
        if repairing { return Row(ok: false, detail: "Repairing…") }
        guard let check = check else { return Row(ok: false, detail: "Checking…") }
        if check == .works { return Row(ok: true, detail: "Your drawings show their pictures in Finder") }
        switch thumbnail {
        case .missing: return Row(ok: false, detail: "Not set up in macOS yet. Repair sets it up.")
        case .off:     return Row(ok: false, detail: "Turned off in System Settings. Repair turns it on.")
        case .on:      return Row(ok: false, detail: "On, but macOS made no picture of a test drawing.")
        }
    }
}
