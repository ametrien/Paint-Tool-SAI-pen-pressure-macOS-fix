// LibraryCore.swift — the PURE logic of the timelapse library: recognising that
// tonight's session continues a drawing started weeks ago, and organising the
// pieces that result.
//
// No AVFoundation, no filesystem, no SAI. Everything here is deterministic
// input -> output so it can be unit-tested with synthesised pixels; the app and
// the encoder supply the moving parts. If you change behaviour here, add or
// adjust a case in tests/LibraryTests.swift.
//
// ---------------------------------------------------------------------------
// WHY IDENTITY IS HARD, AND WHY IT IS SOLVED WITH PIXELS
// ---------------------------------------------------------------------------
// Within one SAI session a canvas is identified by its struct address, which is
// exact (SAI allocates a canvas once and never moves it) and completely useless
// afterwards: quit SAI and the same drawing comes back at a different address.
// So a NEW signal is needed for "this is the drawing I was working on last
// Tuesday", and every obvious candidate breaks:
//
//   canvas title     — the artist renames it; and every unsaved document in SAI
//                      is called "NewCanvas1", so two brand-new drawings are
//                      indistinguishable by name on the day they matter most.
//   document path    — survives a rename of the title, but not Save As, not a
//                      move in Finder, and we do not even have the offset for it
//                      (see TIMELAPSE-PLAN.md; it is an upgrade, not a
//                      prerequisite — `path` here is optional throughout).
//   dimensions       — thousands of drawings are 1000x700.
//
// What survives every rename is what the drawing LOOKS like: reopen a piece of
// work and it looks exactly as you left it — that is why you reopened it. So
// identity is decided on a 16x16 fingerprint of the canvas, compared between the
// closing frame of an existing piece and the opening frame of this session.
//
// ---------------------------------------------------------------------------
// THE RULE THAT MAKES THIS SAFE
// ---------------------------------------------------------------------------
// A wrong "these are the same drawing" welds two unrelated works into one video.
// A wrong "these are different" leaves two entries in a list. Those are not
// equally bad, so the ladder is deliberately asymmetric: it merges only on
// strong evidence, ASKS on plausible evidence, and stays separate otherwise.
// Nothing here ever blocks recording — a session always produces its own valid
// video first, and grouping is metadata applied afterwards.

import Foundation

// MARK: - fingerprints

/// A 16x16 greyscale fingerprint of a canvas.
///
/// Small on purpose. It has to survive re-rendering, a different mip level
/// between sessions, and the odd stray pixel, while still telling two drawings
/// apart — and it gets stored in the index for every piece forever, so it must
/// stay tiny. 256 bytes does both.
struct CanvasSignature: Equatable, Codable {
    static let side = 16

    /// Row-major, `side * side` greyscale samples.
    let cells: [UInt8]
    /// The canvas dimensions this was taken from. Kept for display and for the
    /// resize case; NOT used for matching, because a canvas resized between
    /// sessions is still the same drawing.
    let width: Int
    let height: Int

    var isValid: Bool { cells.count == CanvasSignature.side * CanvasSignature.side }

    /// Box-average a BGRA frame down to the fingerprint grid.
    ///
    /// Averaging rather than sampling matters: a single stroke moves a sampled
    /// pixel not at all or completely, while it moves an average a little. The
    /// distances below assume the smooth version.
    static func fingerprint(bgra: Data, width: Int, height: Int, stride: Int) -> CanvasSignature? {
        guard width > 0, height > 0, stride >= width * 4,
              bgra.count >= stride * height else { return nil }
        var cells = [UInt8](repeating: 0, count: side * side)
        bgra.withUnsafeBytes { raw in
            guard let base = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            for gy in 0..<side {
                // Integer edges, so every source pixel lands in exactly one cell
                // and no row is counted twice or skipped.
                let y0 = height * gy / side, y1 = max(y0 + 1, height * (gy + 1) / side)
                for gx in 0..<side {
                    let x0 = width * gx / side, x1 = max(x0 + 1, width * (gx + 1) / side)
                    var sum = 0, n = 0
                    for y in y0..<min(y1, height) {
                        let row = base + y * stride
                        for x in x0..<min(x1, width) {
                            let p = row + x * 4
                            // Rough luma from BGRA. Exact coefficients do not
                            // matter — both sides of every comparison use this
                            // same function.
                            sum += (Int(p[0]) + 2 * Int(p[1]) + Int(p[2])) / 4
                            n += 1
                        }
                    }
                    cells[gy * side + gx] = n > 0 ? UInt8(min(255, sum / n)) : 0
                }
            }
        }
        return CanvasSignature(cells: cells, width: width, height: height)
    }

    /// How much variation the fingerprint holds, 0...1.
    ///
    /// THE BLANK-CANVAS PROBLEM: two brand-new documents are both pure white, so
    /// they match each other perfectly and with total confidence. Content is
    /// only evidence of identity when there is content — a featureless
    /// fingerprint must carry no weight at all, or every artist's second new
    /// drawing gets welded onto their first.
    var detail: Double {
        guard isValid else { return 0 }
        let mean = cells.reduce(0) { $0 + Double($1) } / Double(cells.count)
        let variance = cells.reduce(0.0) { $0 + pow(Double($1) - mean, 2) } / Double(cells.count)
        return min(1, sqrt(variance) / 64)
    }

    /// Below this, a fingerprint is a blank sheet of paper and proves nothing.
    static let detailFloor = 0.04

    var isFeatureless: Bool { detail < CanvasSignature.detailFloor }

    /// Mean absolute difference, 0 (identical) ... 1 (opposite).
    ///
    /// Necessary but NOT sufficient for identity — see `similarity`. A canvas
    /// with one stroke on it differs from a canvas with one stroke somewhere
    /// else by very little, because both are almost entirely blank paper.
    static func distance(_ a: CanvasSignature, _ b: CanvasSignature) -> Double {
        guard a.isValid, b.isValid else { return 1 }
        let total = zip(a.cells, b.cells).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        return Double(total) / Double(a.cells.count * 255)
    }

    /// Correlation of the two fingerprints, -1 ... 1. This is what actually
    /// decides identity.
    ///
    /// It asks "is the ink in the SAME PLACES", independently of how much ink
    /// there is — which is exactly the question `distance` cannot answer on a
    /// sparse canvas. Measured on the synthetic canvases in the tests:
    ///
    ///   reopened untouched          dist 0.000  corr +1.00
    ///   same picture, halved        dist 0.013  corr +0.99
    ///   two strokes later           dist 0.005  corr +0.92
    ///   an evening's work later     dist 0.085  corr +0.80
    ///   a different drawing         dist 0.242  corr +0.03
    ///   two canvases, one stroke each, in different places
    ///                               dist 0.050  corr -0.04   <- the case that
    ///                               distance alone would have called identical.
    ///
    /// A featureless fingerprint has no variance to correlate, so this returns 0
    /// for a blank canvas rather than a false +1.
    static func similarity(_ a: CanvasSignature, _ b: CanvasSignature) -> Double {
        guard a.isValid, b.isValid else { return 0 }
        let x = a.cells.map(Double.init), y = b.cells.map(Double.init)
        let mx = x.reduce(0, +) / Double(x.count), my = y.reduce(0, +) / Double(y.count)
        var num = 0.0, dx = 0.0, dy = 0.0
        for i in 0..<x.count {
            let p = x[i] - mx, q = y[i] - my
            num += p * q; dx += p * p; dy += q * q
        }
        guard dx > 0, dy > 0 else { return 0 }
        return num / (dx * dy).squareRoot()
    }
}

// MARK: - the session sidecar

/// What one recording session was, written beside its video by the encoder and
/// read by the app when it files that session into a drawing.
///
/// A WIRE FORMAT BETWEEN TWO PROCESSES, and therefore defined exactly once. It
/// was briefly declared in both the encoder and the app — the same hazard
/// FrameHeader carries a warning about, except that one is unavoidable (C on one
/// side, Swift on the other) and this one was not. LibraryCore is compiled into
/// both binaries, so here it is only true in one place.
struct SessionSidecar: Codable {
    var title: String
    var startedAt: Date
    var frames: Int
    var width: Int
    var height: Int
    var opening: CanvasSignature
    var closing: CanvasSignature
    /// SAI's own name for the canvas while it is open: the address of its
    /// struct. Optional, because sidecars written before 2026-11-15 have none.
    /// Only means anything WITHIN one run of SAI: see LibraryCore.sameRunDrawing.
    var canvasId: UInt64? = nil
}

/// A canvas the app has already filed a piece of during THIS run of SAI.
struct RunCanvas: Codable, Equatable {
    var drawingId: String
    var title: String
    var width: Int
    var height: Int
}

// MARK: - the model

/// One recording session, already encoded into its own playable video.
struct Piece: Codable, Equatable {
    /// File name only, never a path: pieces move between drawing folders when
    /// somebody regroups them, and a stored absolute path would go stale.
    var file: String
    var startedAt: Date
    var frames: Int
    var width: Int
    var height: Int
    /// What the canvas looked like at the start and end of this session.
    var opening: CanvasSignature
    var closing: CanvasSignature
}

/// One drawing: the thing an artist would call "my picture", across however many
/// evenings it took.
struct Drawing: Codable, Equatable {
    var id: String
    /// Display name and folder stem. A LABEL — renaming it never re-identifies
    /// anything, exactly as canvas names work inside a session.
    var title: String
    var folder: String
    /// Document path, when a future build can read one. Optional by design.
    var path: String?
    var pieces: [Piece]

    /// Pieces in capture order. Filing a three-week-old session into an existing
    /// drawing inserts it in the MIDDLE, not at the end — hence sorting on read
    /// rather than trusting append order.
    var ordered: [Piece] { pieces.sorted { $0.startedAt < $1.startedAt } }

    /// The state of the canvas when this drawing was last put down. What a new
    /// session's opening frame is compared against.
    var closing: CanvasSignature? { ordered.last?.closing }

    var lastDrawn: Date? { ordered.last?.startedAt }
    var totalFrames: Int { pieces.reduce(0) { $0 + $1.frames } }
}

/// The whole library. Serialised to JSON in Application Support; the videos
/// themselves are the real artefact, and this is only the bookkeeping that says
/// which belong together.
/// A session that looked like it might continue an existing drawing, filed as
/// its own drawing until somebody says otherwise.
///
/// It is NOT a blocked or half-finished state: the piece is filed, its video
/// exists, and leaving the question unanswered forever is a supported outcome.
/// The only cost of ignoring it is two rows in the library instead of one.
struct Pending: Codable, Equatable {
    /// The piece, as filed — the identity used by the ask-once rule.
    var pieceFile: String
    /// Where it went: a drawing of its own.
    var drawingId: String
    /// What it might belong to instead.
    var candidateId: String
    var askedAt: Date
}

struct Library: Codable, Equatable {
    var drawings: [Drawing] = []
    var pending: [Pending] = []
    /// "sessionFile|drawingId" pairs somebody has already said no to.
    ///
    /// Asking twice about the same pair is how a prompt becomes noise people
    /// dismiss without reading, which is worse than not asking: the one time it
    /// matters, they will click through it too.
    var declined: [String] = []

    static func declineKey(session: String, drawing: String) -> String { "\(session)|\(drawing)" }

    func hasDeclined(session: String, drawing: String) -> Bool {
        declined.contains(Library.declineKey(session: session, drawing: drawing))
    }
}

// MARK: - the ladder

enum Match: Equatable {
    /// Strong evidence. File it automatically, say so, move on.
    case same(String)
    /// Plausible. Record it as its own drawing and ASK — never merge on this.
    case ask(drawing: String, distance: Double)
    /// Nothing to go on. A new drawing, silently.
    case new
}

enum LibraryCore {

    /// Below this distance two canvases are the same drawing continued.
    ///
    /// Reopening a saved file redraws it from the same layer data, so a genuine
    /// continuation is usually near-identical; the tolerance covers a different
    /// mip level or canvas size between sessions, not real drawing.
    ///
    /// Measured against the synthetic canvases in tests/LibraryTests.swift:
    ///   reopened untouched   0.000
    ///   same picture, halved 0.013   <- must still auto-merge
    ///   an evening's work    0.069 … 0.085
    ///   another drawing      0.200 … 0.302
    static let sameDistance = 0.03

    /// Correlation required to merge automatically. This, not the distance, is
    /// the load-bearing test — see CanvasSignature.similarity.
    static let sameSimilarity = 0.90

    /// Correlation required to raise a question. Below it the two canvases have
    /// their ink in unrelated places and there is nothing to ask about.
    static let askSimilarity = 0.55

    /// Between `sameDistance` and this, it is worth asking about — an evening's
    /// work changes a canvas, so a continuation after real progress lands here
    /// rather than at zero.
    ///
    /// The ceiling is deliberate, not a limitation to fix: past it, the canvas
    /// no longer resembles what was left behind, and there is nothing left to
    /// base a claim of identity on. A session that repaints the whole canvas
    /// becomes its own drawing and gets filed by hand — which the library makes
    /// a one-click move.
    ///
    /// Loose (a different drawing measures 0.20…0.30) because `askSimilarity`
    /// does the discriminating; this only keeps a wildly different canvas out
    /// when the correlation happens to be flattering.
    static let askDistance = 0.20

    /// SAI names every new document "NewCanvas1", "NewCanvas2", … so the name
    /// says nothing about which drawing this is.
    static func isDefaultTitle(_ t: String) -> Bool {
        guard t.hasPrefix("NewCanvas") else { return false }
        let rest = t.dropFirst("NewCanvas".count)
        return rest.isEmpty || rest.allSatisfy(\.isNumber)
    }

    /// Which drawing, if any, does a session that OPENS like this belong to?
    ///
    /// `sessionFile` identifies the session for the ask-once rule; `candidates`
    /// is the whole library. Only drawings with a usable closing fingerprint can
    /// match, so a library of blank canvases matches nothing.
    static func classify(opening: CanvasSignature,
                         title: String,
                         path: String?,
                         candidates: [Drawing],
                         sessionFile: String,
                         declined: Library) -> Match {
        // 1. An exact document path is identity, and needs no pixels.
        if let path, !path.isEmpty,
           let hit = candidates.first(where: { $0.path == path }) {
            return .same(hit.id)
        }

        // Content is evidence only when there IS content. A blank opening frame
        // stops the ladder here rather than matching the first blank drawing in
        // the library — see CanvasSignature.detail.
        guard opening.isValid, !opening.isFeatureless else { return .new }

        // The best candidate is the one whose ink is in the most similar places,
        // not the one that merely differs least on average.
        var best: (drawing: Drawing, distance: Double, similarity: Double)?
        for d in candidates {
            guard let closing = d.closing, closing.isValid, !closing.isFeatureless else { continue }
            let sim = CanvasSignature.similarity(opening, closing)
            let dist = CanvasSignature.distance(opening, closing)
            if best == nil || sim > best!.similarity { best = (d, dist, sim) }
        }
        guard let best else { return .new }

        // 2. It looks like where that drawing was left off. Rename, move, Save
        //    As — none of them touch this.
        if best.similarity >= sameSimilarity && best.distance <= sameDistance {
            return .same(best.drawing.id)
        }

        // 3. Plausible, or the weaker title+size agreement. Worth a question,
        //    never worth a silent merge.
        //
        // SAI's own default names are excluded from that agreement: every
        // unsaved document is "NewCanvas1", so treating it as evidence would
        // raise a question about the wrong drawing nearly every time somebody
        // starts a fresh one — and a prompt that is usually wrong is a prompt
        // people learn to dismiss unread.
        let titleAgrees = !title.isEmpty && !isDefaultTitle(title) && title == best.drawing.title
            && opening.width == best.drawing.closing?.width
            && opening.height == best.drawing.closing?.height
        let contentPlausible = best.similarity >= askSimilarity && best.distance <= askDistance
        if contentPlausible || titleAgrees {
            guard !declined.hasDeclined(session: sessionFile, drawing: best.drawing.id) else { return .new }
            return .ask(drawing: best.drawing.id, distance: best.distance)
        }
        return .new
    }
}

// MARK: - which question to ask now

extension LibraryCore {
    /// The question to ask right after a video was made: only one about a piece
    /// filed by THAT video, identified by its file and the drawing it went to.
    ///
    /// THE TRAP: the first waiting question can be about a session from hours
    /// ago. Asking it right after "Make video now" showed two older recordings
    /// side by side with the old one labelled "Tonight", while the drawing just
    /// made was not in the question at all (2026-11-18). Older questions are
    /// still on the drawing's card in the Videos tab; they are not asked here.
    static func questionAfterFiling(pending: [Pending],
                                    justFiled: [(pieceFile: String, drawingId: String)]) -> Pending? {
        pending.first { p in
            justFiled.contains { $0.pieceFile == p.pieceFile && $0.drawingId == p.drawingId }
        }
    }
}

// MARK: - the same canvas, later in the same run of SAI

extension LibraryCore {
    /// "Make video now" ends a session while the canvas stays open, so the next
    /// piece is the SAME canvas a moment later. That is known for certain, and
    /// needs no pixels: SAI still has it at the same address.
    ///
    /// It was decided by fingerprint instead, like a drawing reopened weeks
    /// later, and that failed exactly here (2026-11-15): one quick scribble
    /// between two "Make video now" presses changed the canvas more than the
    /// ladder accepts, so the second piece became a second drawing, each of
    /// them a video of one frame.
    ///
    /// THE TRAP: the address is only an identity while that canvas is open.
    /// Close it and open another and SAI may hand the new one the same
    /// address, and a later run of SAI reuses addresses freely. So `known` is
    /// what THIS run has filed (the app forgets it when SAI starts or ends),
    /// and the name and size must still be the ones that were filed: a new
    /// canvas at an old address almost always differs in one of them. Anything
    /// that does not fit falls through to the fingerprints, which is the safe
    /// direction: at worst a question, never a silent merge.
    static func sameRunDrawing(for side: SessionSidecar, known: [UInt64: RunCanvas],
                               drawings: [Drawing]) -> String? {
        guard let cid = side.canvasId, cid != 0, let k = known[cid],
              k.title == side.title, k.width == side.width, k.height == side.height,
              drawings.contains(where: { $0.id == k.drawingId }) else { return nil }
        return k.drawingId
    }
}

// MARK: - what is being recorded right now

/// One session that is still in staging: being recorded, or left over and not
/// made into a video yet. What the Videos tab says about it while you draw.
struct LiveSession: Equatable {
    var title: String
    /// True when its opening frame certainly continues a drawing in the library.
    var continues: Bool
}

extension LibraryCore {
    /// The sessions in staging that are not a video yet, as the name each one's
    /// files start with: segments are "<prefix>.NNN.mp4", the sidecar is
    /// "<prefix>.json".
    ///
    /// THE TRAP: a session counts only with BOTH a numbered segment and a
    /// sidecar. A finished video waiting to be filed is "<prefix>.mp4" plus the
    /// same sidecar, and calling that "recording now" would announce a
    /// recording that ended. A segment without a sidecar has no name and no
    /// frame count to show.
    static func unfinishedSessions(in names: [String]) -> [String] {
        let all = Set(names)
        var out = Set<String>()
        for n in names where n.hasSuffix(".mp4") {
            let stem = n.dropLast(4)
            guard let dot = stem.lastIndex(of: ".") else { continue }
            let digits = stem[stem.index(after: dot)...]
            guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { continue }
            let prefix = String(stem[..<dot])
            if !prefix.isEmpty, all.contains(prefix + ".json") { out.insert(prefix) }
        }
        return out.sorted()
    }

    /// The line the Videos tab shows. Empty when there is nothing to say.
    /// `recording` is whether the encoder is running: without it the same
    /// files are a leftover, and "now" would be untrue.
    ///
    /// No frame count, on purpose: a number that grows with every stroke would
    /// have to be read and redrawn all the time, while somebody is drawing.
    /// This line only changes when a recording starts or ends.
    static func liveNote(_ sessions: [LiveSession], recording: Bool) -> String {
        guard !sessions.isEmpty else { return "" }
        let what: String
        if sessions.count == 1 {
            let t = sessions[0].title.trimmingCharacters(in: .whitespacesAndNewlines)
            what = t.isEmpty ? L("Untitled") : t
        } else {
            what = L("%d canvases", sessions.count)
        }
        return recording ? L("Recording now: %@", what) : L("Not a video yet: %@", what)
    }

    /// The small print under that line: when it turns into a video.
    static func liveHint(_ sessions: [LiveSession], recording: Bool) -> String {
        guard !sessions.isEmpty else { return "" }
        guard recording else { return L("Left from an earlier session.") }
        if sessions.count == 1, sessions[0].continues {
            return L("Added to this drawing's video when SAI closes.")
        }
        return L("Appears here when SAI closes.")
    }
}

// MARK: - the staging folder's file names

extension LibraryCore {
    /// A part number as the encoder writes it ("%03d"): plain ASCII digits.
    static func isPartNumber<S: StringProtocol>(_ s: S) -> Bool {
        !s.isEmpty && s.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Whether the last dot-separated part of `name` is such a number.
    static func lastPartIsNumber(_ name: String) -> Bool {
        guard let last = name.split(separator: ".").last else { return false }
        return isPartNumber(last)
    }

    /// Whether `file` in the staging folder is an unfinished part of a
    /// recording, given everything in that folder (`names`).
    ///
    /// While SAI is open the encoder writes a canvas's recording as numbered
    /// parts, "<prefix>.000.mp4", "<prefix>.001.mp4", with the session's
    /// sidecar "<prefix>.json" beside them. --finalize joins the parts into
    /// "<prefix>.mp4", which therefore has a sidecar under its own name; a
    /// part never has one.
    ///
    /// THE TRAP: the number alone is not enough. Up to 0.4.2 a canvas whose
    /// name was only a number once the DLL had written its non-English
    /// letters as '?' (新規キャンバス1 -> "???????1" -> "1") finished as
    /// "<stem>.1.mp4". Read as part 1 of "<stem>", it was never filed, Make
    /// video said it could not build the video, and the next Make video
    /// joined it into "<stem>.mp4", away from its sidecar. The encoder no
    /// longer names a video like that (EncoderCore.fileLabel); its own
    /// sidecar tells the ones left over apart.
    static func isUnfinishedPart(_ file: String, in names: Set<String>) -> Bool {
        guard file.hasSuffix(".mp4") else { return false }
        let base = String(file.dropLast(4))
        guard base.split(separator: ".").count >= 2, lastPartIsNumber(base) else { return false }
        return !names.contains(base + ".json")
    }

    /// The sidecar of the finished video `video` among the staging folder's
    /// `names`: "<base>.json" for "<base>.mp4"; nil when it has none.
    ///
    /// One more, for what 0.4.2 and older left behind (see isUnfinishedPart):
    /// "<stem>.1.mp4" joined into "<stem>.mp4" by a later Make video, its
    /// sidecar still "<stem>.1.json". When exactly one such numbered sidecar
    /// is left, with nothing else of "<stem>.1" beside it, it is this video's.
    /// With two (two canvases joined into one video) nobody guesses: the video
    /// stays for a human, as before.
    static func sidecarName(forVideo video: String, in names: Set<String>) -> String? {
        guard video.hasSuffix(".mp4") else { return nil }
        let base = String(video.dropLast(4))
        if names.contains(base + ".json") { return base + ".json" }
        let head = base + "."
        var orphans: [String] = []
        for n in names where n.hasPrefix(head) && n.hasSuffix(".json") {
            let middle = n.dropFirst(head.count).dropLast(5)
            guard isPartNumber(middle) else { continue }
            let prefix = head + middle + "."
            if names.contains(where: { $0 != n && $0.hasPrefix(prefix) }) { continue }
            orphans.append(n)
        }
        return orphans.count == 1 ? orphans[0] : nil
    }
}

// MARK: - naming

extension LibraryCore {
    /// A timestamp for names: sortable, and identical on every machine.
    ///
    /// DateFormatter with a fixed POSIX locale, deliberately. The modern
    /// replacement — `Date.formatted(.verbatim(...))` — needs macOS 13, and this
    /// app deploys to macOS 12; the localised styles that ARE available on 12
    /// produce different text on a machine set to another locale, which is fine
    /// for a label and wrong for a file name that has to sort chronologically.
    ///
    /// One function rather than a formatter built at each use: folder names and
    /// piece names have to agree, and they had already started drifting.
    static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HHmm"   // en-only
        f.locale = Locale(identifier: "en_US_POSIX")   // en-only
        f.timeZone = TimeZone.current
        return f.string(from: date)
    }

    /// Folder name for a drawing: its title, then when it was started.
    ///
    /// The date is there because the title very often is not distinguishing. SAI
    /// calls every new document NewCanvas1, so a week of sketching produced
    /// "NewCanvas1", "NewCanvas1 2", "NewCanvas1 3" — names that say only which
    /// order they happened to be filed in. "NewCanvas1 2026-07-30 1357" says
    /// which drawing it is.
    ///
    /// Title first so a folder listing groups a drawing's own name together, and
    /// numbering still resolves the remaining case of two drawings with one title
    /// started in the same minute.
    static func folderName(title: String, startedAt: Date, taken: Set<String>) -> String {
        let base = folderStem(title: title)
        let stem = "\(base) \(stamp(startedAt))"
        guard taken.contains(stem) else { return stem }
        var n = 2
        while taken.contains("\(stem) \(n)") { n += 1 }
        return "\(stem) \(n)"
    }

    /// The title part of a folder name, cleaned for the filesystem.
    static func folderStem(title: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        var stem = title.components(separatedBy: bad).joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // A name of only dots would be "." or ".." on disk.
        if stem.trimmingCharacters(in: CharacterSet(charactersIn: ".")).isEmpty { stem = "" }
        if stem.isEmpty { stem = "Drawing" }   // en-only: a file name
        if stem.count > 60 { stem = String(stem.prefix(60)).trimmingCharacters(in: .whitespaces) }
        return stem
    }

    /// File name for one session's piece. Sorts chronologically as text, which
    /// is what a file browser and the rebuild both want.
    static func pieceName(startedAt: Date) -> String {
        "\(stamp(startedAt)).mp4"
    }

    /// Make a piece name unique inside its folder. A second session inside the
    /// same minute would otherwise overwrite the first — and pieces are the
    /// append-only archive, so overwriting one loses a whole session.
    static func uniquePieceName(startedAt: Date, taken: Set<String>) -> String {
        let base = pieceName(startedAt: startedAt)
        guard taken.contains(base) else { return base }
        let stem = String(base.dropLast(4))
        var n = 2
        while taken.contains("\(stem) (\(n)).mp4") { n += 1 }
        return "\(stem) (\(n)).mp4"
    }

    /// Piece files in capture order, for joining them into one video.
    ///
    /// THE TRAP: plain text order is NOT capture order once uniquePieceName
    /// has added " (2)". A space sorts before the dot, so "2026-11-18 1141 (2).mp4"
    /// came before "2026-11-18 1141.mp4", and the second session of that minute
    /// played first. Seen on 2026-11-18 after pressing Make video now twice
    /// within a minute: the first strokes turned up in the middle of the video.
    /// So the " (n)" is taken off and compared as a number, with no suffix as 1.
    static func piecesInOrder(_ names: [String]) -> [String] {
        func key(_ name: String) -> (String, Int) {
            var stem = name.hasSuffix(".mp4") ? String(name.dropLast(4)) : name
            var n = 1
            if stem.hasSuffix(")"), let open = stem.range(of: " (", options: .backwards),
               let v = Int(stem[open.upperBound..<stem.index(before: stem.endIndex)]), v >= 2 {
                n = v
                stem = String(stem[..<open.lowerBound])
            }
            return (stem, n)
        }
        return names.sorted { a, b in
            let ka = key(a), kb = key(b)
            return ka.0 != kb.0 ? ka.0 < kb.0 : (ka.1 != kb.1 ? ka.1 < kb.1 : a < b)
        }
    }
}

// MARK: - mutations

extension Library {
    func drawing(id: String) -> Drawing? { drawings.first { $0.id == id } }

    /// A stable id that does not depend on the title (which changes) or on the
    /// canvas address (which is meaningless tomorrow).
    static func newId(startedAt: Date, salt: Int) -> String {
        String(format: "d%08x%02x", UInt32(truncatingIfNeeded: Int(startedAt.timeIntervalSince1970)), salt & 0xff)
    }

    mutating func addDrawing(title: String, path: String?, piece: Piece) -> String {
        let id = Library.newId(startedAt: piece.startedAt, salt: drawings.count)
        let folder = LibraryCore.folderName(title: title, startedAt: piece.startedAt,
                                            taken: Set(drawings.map(\.folder)))
        drawings.append(Drawing(id: id, title: title, folder: folder, path: path, pieces: [piece]))
        return id
    }

    /// Append-only: attaching never rewrites an existing piece, it only adds one
    /// to the list. That is what makes a mis-filed session recoverable by moving
    /// a file rather than by un-merging a video.
    mutating func attach(_ piece: Piece, to id: String) {
        guard let i = drawings.firstIndex(where: { $0.id == id }) else { return }
        guard !drawings[i].pieces.contains(where: { $0.file == piece.file }) else { return }
        drawings[i].pieces.append(piece)
    }

    /// Move a piece between drawings — the regrouping escape hatch. Returns the
    /// piece's new file name, which may have been renamed to avoid a clash in
    /// the destination folder.
    @discardableResult
    mutating func movePiece(file: String, from: String, to: String) -> String? {
        guard let src = drawings.firstIndex(where: { $0.id == from }),
              let dst = drawings.firstIndex(where: { $0.id == to }), src != dst,
              let pi = drawings[src].pieces.firstIndex(where: { $0.file == file }) else { return nil }
        var piece = drawings[src].pieces.remove(at: pi)
        let taken = Set(drawings[dst].pieces.map(\.file))
        if taken.contains(piece.file) {
            piece.file = LibraryCore.uniquePieceName(startedAt: piece.startedAt, taken: taken)
        }
        drawings[dst].pieces.append(piece)
        // A drawing with no pieces left is not a drawing; leaving it behind
        // would litter the library with empty rows nobody can act on.
        if drawings[src].pieces.isEmpty { drawings.remove(at: src) }
        return piece.file
    }

    /// Split a piece out into a drawing of its own — the answer to "no, that was
    /// something else", available long after the question was asked.
    @discardableResult
    mutating func splitPiece(file: String, from: String, title: String) -> String? {
        guard let src = drawings.firstIndex(where: { $0.id == from }),
              let pi = drawings[src].pieces.firstIndex(where: { $0.file == file }) else { return nil }
        let piece = drawings[src].pieces.remove(at: pi)
        if drawings[src].pieces.isEmpty { drawings.remove(at: src) }
        return addDrawing(title: title, path: nil, piece: piece)
    }

    mutating func decline(session: String, drawing: String) {
        let k = Library.declineKey(session: session, drawing: drawing)
        if !declined.contains(k) { declined.append(k) }
    }
}
