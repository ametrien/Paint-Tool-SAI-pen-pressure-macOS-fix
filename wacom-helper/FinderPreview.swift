// FinderPreview.swift — finds out whether Finder's .sai2 previews work, for the
// Setup row (what the row says is FinderPreviewCore.swift), and repairs them.
//
// "Works" is tested, not assumed. macOS is asked for the thumbnail of a small
// made-up drawing that ships in the app (Resources/preview-check.sai2), the way
// Finder asks for one. A picture back means every link held: macOS knows what a
// .sai2 file is, has an extension for it that is switched on, and the extension
// ran in its sandbox and read the file. Only a real thumbnail counts; the
// generic document icon would come back for any file at all.
//
// The test takes a moment and starts another process, so it runs in the
// background: at launch, when the app comes to the front (at most every ten
// seconds), and after Repair. The row reads the last answer.

import Foundation
import QuickLookThumbnailing

final class FinderPreviewStatus {
    static let shared = FinderPreviewStatus()

    private(set) var check: FinderPreviewCore.Check?
    private(set) var thumbnail = FinderPreviewCore.Registration.missing
    private(set) var repairing = false
    private var checking = false, checkAgain = false, lastCheck = Date.distantPast
    private var waiting: [() -> Void] = []

    var row: FinderPreviewCore.Row {
        FinderPreviewCore.row(check: check, thumbnail: thumbnail, repairing: repairing)
    }

    /// The two extensions' bundle ids: the app's own id plus the name, so a
    /// test build (SAIPP_BUNDLE_ID) looks for its own and not the release's.
    static func extensionID(_ name: String) -> String {
        (Bundle.main.bundleIdentifier ?? "app.saipenpressure.mac") + "." + name
    }

    /// Test again. Main thread. `done` runs on the main thread once the answer
    /// is in. Without `force`, an answer younger than ten seconds stands.
    func update(force: Bool = false, then done: (() -> Void)? = nil) {
        if let done = done { waiting.append(done) }
        if checking { checkAgain = checkAgain || force; return }
        guard force || Date().timeIntervalSince(lastCheck) > 10 else { finish(); return }
        checking = true
        DispatchQueue.global(qos: .utility).async {
            let t = Self.registration(Self.extensionID("Thumbnail"))   // en-only: a name, not text
            Self.askForThumbnail { result in
                DispatchQueue.main.async {
                    self.thumbnail = t; self.check = result
                    self.checking = false; self.lastCheck = Date()
                    if self.checkAgain { self.checkAgain = false; self.update(force: true); return }
                    self.finish()
                }
            }
        }
    }

    private func finish() {
        let w = waiting; waiting = []
        w.forEach { $0() }
    }

    /// Register the app and its two extensions with macOS again, switch both
    /// on, and test. What opening the app from Applications does by itself,
    /// for a Mac where that did not happen or someone turned them off.
    func repair(then done: @escaping () -> Void) {
        guard !repairing else { return }
        repairing = true
        let app = Bundle.main.bundlePath
        DispatchQueue.global(qos: .userInitiated).async {
            Self.run("/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister",
                     ["-f", app])
            for name in ["Thumbnail", "Preview"] {   // en-only: a name, not text
                Self.run("/usr/bin/pluginkit", ["-a", "\(app)/Contents/PlugIns/\(name).appex"])
                Self.run("/usr/bin/pluginkit", ["-e", "use", "-i", Self.extensionID(name)])
            }
            DispatchQueue.main.async {
                self.repairing = false
                self.update(force: true, then: done)
            }
        }
    }

    static func registration(_ id: String) -> FinderPreviewCore.Registration {
        FinderPreviewCore.registration(pluginkitOutput: run("/usr/bin/pluginkit", ["-m", "-i", id]), id: id)
    }

    /// The real test. Calls `done` exactly once, from any thread.
    static func askForThumbnail(_ done: @escaping (FinderPreviewCore.Check) -> Void) {
        guard let sample = Bundle.main.url(forResource: "preview-check", withExtension: "sai2") else {
            return done(.noPicture)
        }
        // A fresh copy every time: Quick Look keeps the pictures it has made,
        // by file, and a kept one would still answer after the extension had
        // been turned off.
        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent("pen-preview-check-\(UUID().uuidString).sai2")
        do { try FileManager.default.copyItem(at: sample, to: copy) } catch { return done(.noPicture) }
        let request = QLThumbnailGenerator.Request(fileAt: copy, size: CGSize(width: 64, height: 64),
                                                   scale: 1, representationTypes: .thumbnail)
        let lock = NSLock()
        var answered = false
        func answer(_ c: FinderPreviewCore.Check) {
            lock.lock(); let first = !answered; answered = true; lock.unlock()
            guard first else { return }
            try? FileManager.default.removeItem(at: copy)
            done(c)
        }
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { rep, _ in
            answer(rep == nil ? .noPicture : .works)
        }
        // An extension that never answers is one that does not work.
        DispatchQueue.global().asyncAfter(deadline: .now() + 15) {
            QLThumbnailGenerator.shared.cancel(request)
            answer(.noPicture)
        }
    }

    @discardableResult
    private static func run(_ tool: String, _ args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        let out = Pipe()
        p.standardOutput = out; p.standardError = Pipe()
        do { try p.run() } catch { return "" }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

/// At launch: tell someone who already uses Pen, once, that Finder shows their
/// drawings (FinderPreviewCore.shouldAnnounce says who, and why).
func announceFinderPreviewsOnce() {
    let marker = appSupport() + "/told-finder-previews.txt"
    guard FinderPreviewCore.shouldAnnounce(setUp: saiReady(),
                                           told: FileManager.default.fileExists(atPath: marker)) else { return }
    // Marked before it shows: told is told, whichever way the dialog closes.
    try? "told \(Date())\n".write(toFile: marker, atomically: true, encoding: .utf8)
    wlog("finder previews: told the person once that Finder shows their drawings")
    alertUser(FinderPreviewCore.announcement)
}
