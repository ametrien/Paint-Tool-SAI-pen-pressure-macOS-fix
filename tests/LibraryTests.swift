// LibraryTests.swift — unit tests for LibraryCore.swift.
//
// No AVFoundation, no SAI, no video: canvases are synthesised as BGRA buffers in
// memory, so the whole identity ladder is exercised without recording anything.
//
// Run:  bash tests/run-tests.sh

import Foundation

var failures = 0
func expect(_ cond: Bool, _ name: String, line: Int = #line) {
    if cond { print("  ok   \(name)") }
    else { print("  FAIL \(name)  (LibraryTests.swift:\(line))"); failures += 1 }
}

// MARK: - synthetic canvases

/// A blank white canvas — what every new document looks like.
func blankCanvas(w: Int = 200, h: Int = 150) -> Data {
    Data(repeating: 0xff, count: w * h * 4)
}

/// A canvas holding `strokes` dark marks. `seed` picks the picture; `strokes`
/// says how far along it is, so the same seed with more strokes models another
/// evening's work on the SAME drawing, and a different seed models a different
/// drawing entirely.
///
/// Two properties the fixture has to have, both learned the hard way:
///
///   * marks are placed as FRACTIONS of the canvas, so the same picture at
///     another size is genuinely that picture scaled — otherwise the resize test
///     is testing nothing.
///   * different seeds must look structurally different, not merely shifted. A
///     first version drew horizontal bands for every seed, which put "another
///     drawing" (0.108) and "same drawing, one evening later" (0.096) at
///     indistinguishable distances and made the thresholds untunable.
func drawnCanvas(w: Int = 200, h: Int = 150, seed: Int = 1, strokes: Int = 8) -> Data {
    var px = [UInt8](repeating: 0xff, count: w * h * 4)
    // bitPattern, not UInt64(_:): the multiply wraps negative and the checked
    // conversion would trap on it.
    var rng = UInt64(bitPattern: Int64(seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407))
    func next() -> Double {
        rng = rng &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double((rng >> 33) % 10_000) / 10_000
    }
    for _ in 0..<strokes {
        let cx = next(), cy = next()
        let rw = 0.08 + next() * 0.22, rh = 0.04 + next() * 0.18
        let x0 = Int(cx * Double(w)), y0 = Int(cy * Double(h))
        let x1 = min(w, x0 + max(1, Int(rw * Double(w))))
        let y1 = min(h, y0 + max(1, Int(rh * Double(h))))
        guard x0 < x1, y0 < y1 else { continue }
        for y in y0..<y1 {
            for x in x0..<x1 {
                let o = (y * w + x) * 4
                px[o] = 0x28; px[o + 1] = 0x28; px[o + 2] = 0x28; px[o + 3] = 0xff
            }
        }
    }
    return Data(px)
}

/// A canvas holding a few SMALL marks — a drawing barely begun.
///
/// The point of this fixture is that two different sparse canvases are very
/// close by mean-absolute distance (almost all of both is blank paper) while
/// being completely uncorrelated. That combination is what the distance-only
/// version of the ladder got wrong, and nothing built from `drawnCanvas` can
/// produce it: its marks are too big.
func sparseCanvas(w: Int = 200, h: Int = 150, seed: Int, marks: Int = 3,
                  scale: Double = 0.06) -> Data {
    var px = [UInt8](repeating: 0xff, count: w * h * 4)
    var rng = UInt64(bitPattern: Int64(seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407))
    func next() -> Double {
        rng = rng &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double((rng >> 33) % 10_000) / 10_000
    }
    for _ in 0..<marks {
        let x0 = Int(next() * Double(w) * 0.9), y0 = Int(next() * Double(h) * 0.9)
        let x1 = min(w, x0 + max(1, Int(scale * Double(w))))
        let y1 = min(h, y0 + max(1, Int(scale * Double(h))))
        for y in y0..<y1 { for x in x0..<x1 {
            let o = (y * w + x) * 4
            px[o] = 0x28; px[o + 1] = 0x28; px[o + 2] = 0x28; px[o + 3] = 0xff
        } }
    }
    return Data(px)
}

func sig(_ d: Data, w: Int = 200, h: Int = 150) -> CanvasSignature {
    CanvasSignature.fingerprint(bgra: d, width: w, height: h, stride: w * 4)!
}

func piece(_ file: String, day: Int, opening: CanvasSignature, closing: CanvasSignature,
           frames: Int = 40) -> Piece {
    Piece(file: file,
          startedAt: Date(timeIntervalSince1970: 1_750_000_000 + Double(day) * 86_400),
          frames: frames, width: opening.width, height: opening.height,
          opening: opening, closing: closing)
}

@main
struct LibraryTests {
    static func main() {

print("LibraryCore tests:")

// MARK: - fingerprints

do {
    let blank = sig(blankCanvas())
    let drawn = sig(drawnCanvas(seed: 1))
    expect(blank.isValid && drawn.isValid, "fingerprint: 16x16 of a canvas is produced")
    expect(CanvasSignature.fingerprint(bgra: Data(repeating: 0, count: 10),
                                       width: 200, height: 150, stride: 800) == nil,
           "fingerprint: a buffer too small for the stated size is refused")
    expect(CanvasSignature.fingerprint(bgra: blankCanvas(), width: 200, height: 150,
                                       stride: 100) == nil,
           "fingerprint: a stride narrower than a row is refused")

    expect(CanvasSignature.distance(drawn, drawn) == 0, "fingerprint: identical canvases are distance 0")
    expect(CanvasSignature.distance(drawn, sig(drawnCanvas(seed: 9))) > LibraryCore.askDistance,
           "fingerprint: two different drawings are far apart")

    // A canvas resized between sessions is still the same drawing, so the
    // fingerprint must be resolution-independent — and close enough to merge
    // automatically, not merely close enough to ask about.
    let small = CanvasSignature.fingerprint(bgra: drawnCanvas(w: 100, h: 75, seed: 1),
                                            width: 100, height: 75, stride: 400)!
    expect(CanvasSignature.distance(drawn, small) < LibraryCore.sameDistance,
           "fingerprint: the same drawing at another size still resembles itself")

    // THE TRAP: blankness. Delete the isFeatureless guard in classify() and the
    // blank-canvas test below goes red — this is the measurement it relies on.
    expect(blank.isFeatureless, "fingerprint: a blank canvas is featureless")
    expect(!drawn.isFeatureless, "fingerprint: a drawn canvas is not featureless")

    // THE TRAP THAT DISTANCE CANNOT CATCH: two canvases one stroke old, marked
    // in different places, are only 0.05 apart — closer than the same drawing
    // after an evening's work (0.085). Judge on distance alone and two unrelated
    // new drawings merge. Correlation is what separates them: -0.04 against
    // +0.80. Delete the similarity term from classify() and the barely-started
    // case below goes red.
    let oneStroke = sig(drawnCanvas(seed: 4, strokes: 1))
    let otherOneStroke = sig(drawnCanvas(seed: 11, strokes: 1))
    expect(CanvasSignature.distance(oneStroke, otherOneStroke) < LibraryCore.askDistance,
           "fingerprint: two sparse canvases are close by distance — which is why distance is not enough")
    expect(CanvasSignature.similarity(oneStroke, otherOneStroke) < LibraryCore.askSimilarity,
           "fingerprint: …but uncorrelated, which is what catches them")
    expect(CanvasSignature.similarity(drawn, drawn) > 0.99,
           "fingerprint: a canvas correlates with itself")
    expect(CanvasSignature.similarity(blank, blank) < LibraryCore.askSimilarity,
           "fingerprint: a blank canvas does not correlate with another blank one")
    expect(CanvasSignature.similarity(drawn, sig(drawnCanvas(seed: 1, strokes: 14)))
           >= LibraryCore.askSimilarity,
           "fingerprint: an evening's work still correlates with where it started")
}

// MARK: - the ladder

let mondayNight = sig(drawnCanvas(seed: 1, strokes: 8))     // where we left off
let tuesdayStart = sig(drawnCanvas(seed: 1, strokes: 8))    // reopened, untouched
let tuesdayEnd = sig(drawnCanvas(seed: 1, strokes: 14))     // an evening's work later
let otherDrawing = sig(drawnCanvas(seed: 9, strokes: 8))

func libraryWithSketch(title: String = "Sketch", path: String? = nil) -> Library {
    var lib = Library()
    _ = lib.addDrawing(title: title, path: path,
                       piece: piece("2026-07-27 2015.mp4", day: 0,
                                    opening: sig(blankCanvas()), closing: mondayNight))
    return lib
}

do {
    let lib = libraryWithSketch()
    let id = lib.drawings[0].id

    expect(LibraryCore.classify(opening: tuesdayStart, title: "Sketch", path: nil,
                                candidates: lib.drawings, sessionFile: "s.mp4",
                                declined: lib) == .same(id),
           "ladder: reopening a drawing continues it")

    // THE QUESTION THAT STARTED THIS: the artist renamed the canvas. Match on
    // the title instead of on the pixels and this goes red.
    expect(LibraryCore.classify(opening: tuesdayStart, title: "final FINAL v3", path: nil,
                                candidates: lib.drawings, sessionFile: "s.mp4",
                                declined: lib) == .same(id),
           "ladder: a renamed canvas is still the same drawing")

    // THE TRAP: two brand-new documents are both pure white and match perfectly.
    // Remove the featureless guard and this welds them together.
    var blankLib = Library()
    _ = blankLib.addDrawing(title: "NewCanvas1", path: nil,
                            piece: piece("a.mp4", day: 0, opening: sig(blankCanvas()),
                                         closing: sig(blankCanvas())))
    expect(LibraryCore.classify(opening: sig(blankCanvas()), title: "NewCanvas1", path: nil,
                                candidates: blankLib.drawings, sessionFile: "b.mp4",
                                declined: blankLib) == .new,
           "ladder: two blank canvases are NOT the same drawing")

    // THE TRAP THE ABOVE CANNOT SET: two barely-begun canvases whose marks are
    // small enough that they are also CLOSE by distance — 0.019, well inside
    // sameDistance — while being uncorrelated at -0.03. Only the correlation
    // term in the `.same` branch stands between this and two unrelated drawings
    // being merged automatically, with no question asked. Delete it and this
    // goes red; every other blankness test stays green.
    var sparseLib = Library()
    _ = sparseLib.addDrawing(title: "NewCanvas1", path: nil,
                             piece: piece("a.mp4", day: 0, opening: sig(blankCanvas()),
                                          closing: sig(sparseCanvas(seed: 4))))
    expect(CanvasSignature.distance(sig(sparseCanvas(seed: 4)), sig(sparseCanvas(seed: 11)))
           < LibraryCore.sameDistance,
           "ladder: two barely-begun canvases are inside the auto-merge DISTANCE…")
    expect(LibraryCore.classify(opening: sig(sparseCanvas(seed: 11)), title: "NewCanvas1",
                                path: nil, candidates: sparseLib.drawings,
                                sessionFile: "b.mp4", declined: sparseLib) == .new,
           "ladder: …and are still not merged, because they do not correlate")

    // THE TRAP FOR THE FEATURELESS GUARD ITSELF: two canvases each holding one
    // faint speck in the SAME place — someone's first mark landing centre-canvas
    // twice. Distance 0.000 and correlation +1.000, so both content tests say
    // "identical" with total confidence; only the detail floor refuses. There is
    // not enough on either canvas to claim anything. Remove the isFeatureless
    // guards, or set detailFloor to 0, and this goes red.
    let faint = sig(sparseCanvas(seed: 4, marks: 1, scale: 0.02))
    var faintLib = Library()
    _ = faintLib.addDrawing(title: "NewCanvas1", path: nil,
                            piece: piece("a.mp4", day: 0, opening: sig(blankCanvas()),
                                         closing: faint))
    expect(CanvasSignature.similarity(faint, faint) > 0.99
           && CanvasSignature.distance(faint, faint) == 0,
           "ladder: one faint speck matches itself perfectly on both measures…")
    expect(LibraryCore.classify(opening: faint, title: "NewCanvas1", path: nil,
                                candidates: faintLib.drawings, sessionFile: "b.mp4",
                                declined: faintLib) == .new,
           "ladder: …and is still refused, as too little to judge on")

    // …and the same for a canvas that is nearly blank rather than exactly
    // blank: two drawings each one stroke old, in different places. This is the
    // case that pins CanvasSignature.detailFloor — literal white would still be
    // rejected with the floor set to zero, but these would silently merge, and
    // "I made two new drawings tonight" is the most ordinary thing in the world.
    var barely = Library()
    _ = barely.addDrawing(title: "NewCanvas1", path: nil,
                          piece: piece("a.mp4", day: 0, opening: sig(blankCanvas()),
                                       closing: sig(drawnCanvas(seed: 4, strokes: 1))))
    expect(LibraryCore.classify(opening: sig(drawnCanvas(seed: 11, strokes: 1)),
                                title: "NewCanvas1", path: nil,
                                candidates: barely.drawings, sessionFile: "b.mp4",
                                declined: barely) == .new,
           "ladder: two barely-started canvases are NOT the same drawing")

    // Same default title, same size, genuinely different pictures. SAI calls
    // every new document NewCanvas1, so the name must not even raise a question.
    var defaults = Library()
    _ = defaults.addDrawing(title: "NewCanvas1", path: nil,
                            piece: piece("a.mp4", day: 0, opening: sig(blankCanvas()),
                                         closing: otherDrawing))
    expect(LibraryCore.classify(opening: tuesdayStart, title: "NewCanvas1", path: nil,
                                candidates: defaults.drawings, sessionFile: "b.mp4",
                                declined: defaults) == .new,
           "ladder: SAI's default name is not evidence of anything")

    // Two different drawings that share a name the ARTIST chose: worth asking
    // about, never worth merging.
    var named = Library()
    _ = named.addDrawing(title: "Sketch", path: nil,
                         piece: piece("a.mp4", day: 0, opening: sig(blankCanvas()),
                                      closing: otherDrawing))
    if case .ask = LibraryCore.classify(opening: tuesdayStart, title: "Sketch", path: nil,
                                        candidates: named.drawings, sessionFile: "b.mp4",
                                        declined: named) {
        expect(true, "ladder: two drawings sharing a chosen name ask rather than merge")
    } else {
        expect(false, "ladder: two drawings sharing a chosen name ask rather than merge")
    }

    // A completely unrelated drawing, no name in common: no question at all.
    expect(LibraryCore.classify(opening: otherDrawing, title: "Other", path: nil,
                                candidates: lib.drawings, sessionFile: "s.mp4",
                                declined: lib) == .new,
           "ladder: an unrelated drawing starts its own entry silently")

    // The path, when a future build can read one, outranks the pixels.
    let pathLib = libraryWithSketch(path: "/Users/a/art/sketch.sai2")
    expect(LibraryCore.classify(opening: otherDrawing, title: "anything",
                                path: "/Users/a/art/sketch.sai2",
                                candidates: pathLib.drawings, sessionFile: "s.mp4",
                                declined: pathLib) == .same(pathLib.drawings[0].id),
           "ladder: a matching document path is identity on its own")
}

// MARK: - which candidate wins

do {
    // Two candidates, and the two measures disagree about which is closer. Built
    // from explicit fingerprints because ordinary canvases rarely separate the
    // two rankings — which is exactly why this line would otherwise rot unpinned.
    //
    //   the RIGHT answer: the same picture, rendered at half strength — a
    //   lower-opacity layer, or a background that was hidden when the file was
    //   reopened. Correlates perfectly (+1.00), but EVERY inked cell differs, so
    //   its distance is the larger of the two.
    //   the decoy: a different drawing that happens to share part of that ink
    //   and has less of its own. Fewer cells differ, so it is nearer by
    //   distance, while correlating distinctly worse.
    //
    // Rank by distance and the decoy wins. Rank by correlation and the real
    // drawing does.
    func signature(_ cells: [UInt8]) -> CanvasSignature {
        CanvasSignature(cells: cells, width: 200, height: 150)
    }
    let n = CanvasSignature.side * CanvasSignature.side
    var pattern = [UInt8](repeating: 255, count: n)
    for i in 0..<n where (i / 16 + i % 16) % 3 == 0 { pattern[i] = 40 }
    // Same picture at half strength: correlation 1, distance large.
    let dimmed = signature(pattern.map { UInt8(255 - (255 - Int($0)) / 2) })
    // Shares 60% of the ink, has none of its own: nearer, correlates worse.
    var partial = pattern
    for i in 0..<n where pattern[i] != 255 && i % 5 < 2 { partial[i] = 255 }

    var lib = Library()
    let right = lib.addDrawing(title: "Portrait", path: nil,
                               piece: piece("p.mp4", day: 0, opening: signature(pattern),
                                            closing: dimmed))
    let decoy = lib.addDrawing(title: "Doodle", path: nil,
                               piece: piece("q.mp4", day: 1, opening: signature(partial),
                                            closing: signature(partial)))
    let opening = signature(pattern)
    expect(CanvasSignature.distance(opening, signature(partial))
           < CanvasSignature.distance(opening, dimmed),
           "candidate: the decoy really is nearer by distance")
    expect(CanvasSignature.similarity(opening, dimmed)
           > CanvasSignature.similarity(opening, signature(partial)),
           "candidate: …and the real drawing really does correlate better")

    switch LibraryCore.classify(opening: opening, title: "Portrait", path: nil,
                                candidates: lib.drawings, sessionFile: "s.mp4",
                                declined: lib) {
    case .same(let id), .ask(let id, _):
        expect(id == right,
               "candidate: the drawing that correlates wins, not the one that is merely near")
        expect(id != decoy, "candidate: and the decoy does not")
    case .new:
        expect(false, "candidate: the drawing that correlates wins, not the one that is merely near")
    }
}

// MARK: - asking once

do {
    var lib = libraryWithSketch()
    _ = lib.addDrawing(title: "Something else", path: nil,
                       piece: piece("x.mp4", day: 1, opening: sig(blankCanvas()),
                                    closing: otherDrawing))
    // Far enough to be a question, not far enough to be certain.
    let progressed = tuesdayEnd
    guard case .ask(let asked, _) = LibraryCore.classify(
        opening: progressed, title: "Sketch", path: nil, candidates: lib.drawings,
        sessionFile: "tonight.mp4", declined: lib) else {
        expect(false, "ask: a session after real progress raises a question"); exit(1)
    }
    expect(true, "ask: a session after real progress raises a question")

    // THE TRAP: a prompt that reappears after "no" is one people learn to
    // dismiss unread. Drop the declined check and this goes red.
    lib.decline(session: "tonight.mp4", drawing: asked)
    expect(LibraryCore.classify(opening: progressed, title: "Sketch", path: nil,
                                candidates: lib.drawings, sessionFile: "tonight.mp4",
                                declined: lib) == .new,
           "ask: saying no is remembered, and never asked again")

    // …but only for that pair. Another session must still be able to ask.
    if case .ask = LibraryCore.classify(opening: progressed, title: "Sketch", path: nil,
                                        candidates: lib.drawings, sessionFile: "another.mp4",
                                        declined: lib) {
        expect(true, "ask: declining one session does not silence the next")
    } else {
        expect(false, "ask: declining one session does not silence the next")
    }
}

// MARK: - naming

do {
    let t0 = Date(timeIntervalSince1970: 1_750_000_000)
    let t1 = t0.addingTimeInterval(86_400)
    expect(LibraryCore.folderName(title: "Sketch", startedAt: t0, taken: []).hasPrefix("Sketch "),
           "naming: a folder keeps the drawing's title")
    // The date is the point: SAI calls every new document NewCanvas1, so a week
    // of sketching used to produce NewCanvas1, NewCanvas1 2, NewCanvas1 3 —
    // names that say only what order they were filed in.
    expect(LibraryCore.folderName(title: "Sketch", startedAt: t0, taken: [])
           == "Sketch " + LibraryCore.stamp(t0),
           "naming: and says when it was started")
    expect(LibraryCore.folderName(title: "NewCanvas1", startedAt: t0, taken: [])
           != LibraryCore.folderName(title: "NewCanvas1", startedAt: t1, taken: []),
           "naming: two drawings with SAI's default name are told apart by date")
    expect(!LibraryCore.folderName(title: "a/b:c", startedAt: t0, taken: []).contains("/"),
           "naming: path separators are stripped")
    expect(LibraryCore.folderName(title: "   ", startedAt: t0, taken: []).hasPrefix("Drawing "),
           "naming: an empty title falls back")
    expect(LibraryCore.folderName(title: "..", startedAt: t0, taken: []).hasPrefix("Drawing "),
           "naming: a name of only dots does not become a directory traversal")

    // THE TRAP: two drawings in one folder would interleave their pieces and
    // rebuild into a single video containing both. Two drawings of the same name
    // started in the same MINUTE is the case the date cannot separate, so the
    // numbering still has to be there.
    let same = "Sketch " + LibraryCore.stamp(t0)
    expect(LibraryCore.folderName(title: "Sketch", startedAt: t0, taken: [same]) == same + " 2",
           "naming: two drawings named alike in one minute still get separate folders")
    expect(LibraryCore.folderName(title: "Sketch", startedAt: t0, taken: [same, same + " 2"])
           == same + " 3", "naming: and a third")
    // Folder names and piece names must agree about how a date is written; they
    // had already started drifting when each built its own formatter.
    expect(LibraryCore.pieceName(startedAt: t0) == LibraryCore.stamp(t0) + ".mp4",
           "naming: a piece is named with the same stamp as a folder")

    let t = Date(timeIntervalSince1970: 1_750_000_000)
    let name = LibraryCore.pieceName(startedAt: t)
    expect(name.hasSuffix(".mp4") && name.count > 8, "naming: a piece is named for when it was drawn")
    let later = LibraryCore.pieceName(startedAt: t.addingTimeInterval(86_400))
    expect(name < later, "naming: piece names sort chronologically as text")

    // THE TRAP: pieces are the append-only archive. Two sessions inside one
    // minute sharing a name would silently overwrite a whole evening's work.
    expect(LibraryCore.uniquePieceName(startedAt: t, taken: [name]) != name,
           "naming: a second session in the same minute does not overwrite the first")

    // THE CASE from 2026-11-18: Make video now twice inside one minute gave
    // "… 1141.mp4" and "… 1141 (2).mp4", and plain text order put (2) first,
    // so the first strokes played in the middle. Swap piecesInOrder for
    // .sorted() and these go red.
    let second = LibraryCore.uniquePieceName(startedAt: t, taken: [name])
    let third = LibraryCore.uniquePieceName(startedAt: t, taken: [name, second])
    let next = LibraryCore.pieceName(startedAt: t.addingTimeInterval(60))
    expect(LibraryCore.piecesInOrder([second, name]) == [name, second],
           "order: THE CASE: the first piece of a minute comes before its (2)")
    expect(LibraryCore.piecesInOrder([next, third, second, name]) == [name, second, third, next],
           "order: (2) and (3) follow the first, and the next minute follows them all")
    expect(LibraryCore.piecesInOrder(["2026-11-18 1141 (10).mp4", "2026-11-18 1141 (9).mp4"])
            == ["2026-11-18 1141 (9).mp4", "2026-11-18 1141 (10).mp4"],
           "order: (10) comes after (9), as a number, not as text")
    expect(LibraryCore.piecesInOrder(["2026-11-18 1142.mp4", "2026-11-18 1141 (2).mp4", "2026-11-18 1141.mp4"])
            == ["2026-11-18 1141.mp4", "2026-11-18 1141 (2).mp4", "2026-11-18 1142.mp4"],
           "order: the real file names from that evening")
    expect(LibraryCore.piecesInOrder(["b (x).mp4", "b.mp4", "a.mp4"]) == ["a.mp4", "b.mp4", "b (x).mp4"],
           "order: a bracket that is not a number is just text, nothing is dropped")
}

// MARK: - the model

do {
    var lib = libraryWithSketch()
    let id = lib.drawings[0].id
    lib.attach(piece("2026-07-29 2141.mp4", day: 2, opening: tuesdayStart, closing: tuesdayEnd), to: id)
    expect(lib.drawing(id: id)?.pieces.count == 2, "model: attaching adds a piece")
    lib.attach(piece("2026-07-29 2141.mp4", day: 2, opening: tuesdayStart, closing: tuesdayEnd), to: id)
    expect(lib.drawing(id: id)?.pieces.count == 2, "model: attaching the same piece twice is a no-op")

    // Filing an OLD session into a drawing puts it in the middle, so order can
    // never be taken from append order.
    lib.attach(piece("2026-07-28 0900.mp4", day: 1, opening: mondayNight, closing: mondayNight), to: id)
    expect(lib.drawing(id: id)?.ordered.map(\.file) == ["2026-07-27 2015.mp4",
                                                       "2026-07-28 0900.mp4",
                                                       "2026-07-29 2141.mp4"],
           "model: pieces are ordered by when they were drawn, not when they were filed")
    expect(lib.drawing(id: id)?.closing == tuesdayEnd,
           "model: a drawing's closing state comes from its LAST piece by date")
}

do {
    // Regrouping: the escape hatch that makes asking safe.
    var lib = Library()
    let a = lib.addDrawing(title: "Sketch", path: nil,
                           piece: piece("2026-07-27 2015.mp4", day: 0,
                                        opening: sig(blankCanvas()), closing: mondayNight))
    let b = lib.addDrawing(title: "Portrait", path: nil,
                           piece: piece("2026-07-28 1000.mp4", day: 1,
                                        opening: sig(blankCanvas()), closing: otherDrawing))
    lib.attach(piece("2026-07-29 2141.mp4", day: 2, opening: tuesdayStart, closing: tuesdayEnd), to: a)

    expect(lib.movePiece(file: "2026-07-29 2141.mp4", from: a, to: b) == "2026-07-29 2141.mp4",
           "regroup: a mis-filed session moves to the right drawing")
    expect(lib.drawing(id: a)?.pieces.count == 1 && lib.drawing(id: b)?.pieces.count == 2,
           "regroup: the piece leaves one drawing and joins the other")

    // THE TRAP: moving into a folder that already holds that file name would
    // overwrite a session on disk. The rename is what stops it.
    var clash = Library()
    let c1 = clash.addDrawing(title: "One", path: nil,
                              piece: piece("2026-07-27 2015.mp4", day: 0,
                                           opening: sig(blankCanvas()), closing: mondayNight))
    let c2 = clash.addDrawing(title: "Two", path: nil,
                              piece: piece("2026-07-27 2015.mp4", day: 0,
                                           opening: sig(blankCanvas()), closing: otherDrawing))
    clash.attach(piece("2026-07-28 0900.mp4", day: 1, opening: mondayNight, closing: mondayNight), to: c1)
    let renamed = clash.movePiece(file: "2026-07-27 2015.mp4", from: c1, to: c2)
    expect(renamed != nil && renamed != "2026-07-27 2015.mp4",
           "regroup: a name clash in the destination renames instead of overwriting")
    expect(Set(clash.drawing(id: c2)?.pieces.map(\.file) ?? []).count == 2,
           "regroup: both sessions survive the move")

    // A drawing with nothing left in it is not a drawing.
    var empties = Library()
    let e1 = empties.addDrawing(title: "Doomed", path: nil,
                                piece: piece("p.mp4", day: 0, opening: sig(blankCanvas()),
                                             closing: mondayNight))
    let e2 = empties.addDrawing(title: "Keeper", path: nil,
                                piece: piece("q.mp4", day: 1, opening: sig(blankCanvas()),
                                             closing: otherDrawing))
    _ = empties.movePiece(file: "p.mp4", from: e1, to: e2)
    expect(empties.drawings.count == 1 && empties.drawings[0].id == e2,
           "regroup: a drawing left with no pieces disappears")

    // Splitting: "no, that was something else", answered a week late.
    var split = Library()
    let s = split.addDrawing(title: "Sketch", path: nil,
                             piece: piece("first.mp4", day: 0, opening: sig(blankCanvas()),
                                          closing: mondayNight))
    split.attach(piece("wrong.mp4", day: 1, opening: otherDrawing, closing: otherDrawing), to: s)
    let newId = split.splitPiece(file: "wrong.mp4", from: s, title: "Actually separate")
    expect(newId != nil && split.drawings.count == 2,
           "regroup: a piece can be split out into its own drawing later")
    expect(split.drawing(id: s)?.pieces.count == 1,
           "regroup: splitting removes it from the original")
}

// MARK: - persistence

do {
    var lib = libraryWithSketch()
    lib.decline(session: "s.mp4", drawing: lib.drawings[0].id)
    let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
    let round = try? dec.decode(Library.self, from: enc.encode(lib))
    expect(round == lib, "persistence: the library round-trips through JSON unchanged")
    // Fingerprints live in the index forever, so their size is a real cost.
    let bytes = (try? enc.encode(lib))?.count ?? 0
    expect(bytes < 8_000, "persistence: one drawing costs well under 8 KB of index")
}

// MARK: - the same canvas, later in the same run of SAI

do {
    // "Make video now", a quick scribble, "Make video now" again: the second
    // piece opens on a canvas that looks nothing like where the first left it.
    let before = sig(drawnCanvas(seed: 1, strokes: 2))
    let after = sig(drawnCanvas(seed: 1, strokes: 40))
    var lib = Library()
    let id = lib.addDrawing(title: "NewCanvas1", path: nil,
                            piece: piece("a.mp4", day: 0, opening: before, closing: before))
    func side(_ title: String, _ w: Int, _ h: Int, _ cid: UInt64?) -> SessionSidecar {
        SessionSidecar(title: title, startedAt: Date(), frames: 1, width: w, height: h,
                       opening: after, closing: after, canvasId: cid)
    }
    let known: [UInt64: RunCanvas] = [0xF00D: RunCanvas(drawingId: id, title: "NewCanvas1", width: 200, height: 150)]

    // THE BUG (2026-11-15): by pixels alone this is not the same drawing, so
    // the second piece became a second video. This is the control: if the
    // fingerprints ever DO accept it, the test below proves nothing.
    let byPixels = LibraryCore.classify(opening: after, title: "NewCanvas1", path: nil,
                                        candidates: lib.drawings, sessionFile: "b.mp4", declined: lib)
    expect(byPixels != .same(id), "same run: the pixels alone would NOT join these two pieces")
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas1", 200, 150, 0xF00D), known: known,
                                      drawings: lib.drawings) == id,
           "same run: the same open canvas joins its drawing, whatever was drawn in between")
    // THE TRAP: the id is an address. Every way it can point at another
    // canvas must fall through to the fingerprints.
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas1", 200, 150, 0xF00D), known: [:],
                                      drawings: lib.drawings) == nil,
           "same run: another run of SAI knows nothing, so the id decides nothing")
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas2", 200, 150, 0xF00D), known: known,
                                      drawings: lib.drawings) == nil,
           "same run: a canvas with another name at the same address is not joined")
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas1", 400, 150, 0xF00D), known: known,
                                      drawings: lib.drawings) == nil,
           "same run: a canvas of another size at the same address is not joined")
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas1", 200, 150, 0xBEEF), known: known,
                                      drawings: lib.drawings) == nil,
           "same run: another canvas open at the same time is not joined")
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas1", 200, 150, nil), known: known,
                                      drawings: lib.drawings) == nil,
           "same run: an old sidecar with no canvas id falls back to the pixels")
    expect(LibraryCore.sameRunDrawing(for: side("NewCanvas1", 200, 150, 0xF00D), known: known,
                                      drawings: []) == nil,
           "same run: a drawing deleted in the meantime is not joined")
    // A sidecar written before the id existed must still be readable, or
    // every session waiting in staging from an older build is stranded.
    let old = #"{"title":"S","startedAt":"2026-07-29T10:00:00Z","frames":3,"width":64,"height":48,"opening":{"cells":[],"width":0,"height":0},"closing":{"cells":[],"width":0,"height":0}}"#
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
    let decoded = try? dec.decode(SessionSidecar.self, from: Data(old.utf8))
    expect(decoded != nil && decoded?.canvasId == nil, "same run: a sidecar from an older build still reads")
    let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
    let round = (try? enc.encode(side("S", 1, 1, 0xFFFF_FFFF_FFFF_FFF0))).flatMap { try? dec.decode(SessionSidecar.self, from: $0) }
    expect(round?.canvasId == 0xFFFF_FFFF_FFFF_FFF0, "same run: a 64-bit canvas id survives the sidecar unchanged")
}

// MARK: - what is being recorded right now

do {
    // A session in progress: numbered segments plus the sidecar.
    let live = ["session 2026-11-15 1203.Sketch.000.mp4",
                "session 2026-11-15 1203.Sketch.001.mp4",
                "session 2026-11-15 1203.Sketch.json"]
    expect(LibraryCore.unfinishedSessions(in: live) == ["session 2026-11-15 1203.Sketch"],
           "live: segments plus a sidecar are one session being recorded")

    // THE TRAP: a FINISHED video waiting to be filed has the same sidecar and
    // no number. Counting it would say "Recording now" about a recording that
    // has ended.
    expect(LibraryCore.unfinishedSessions(in: ["session A.Sketch.mp4", "session A.Sketch.json"]).isEmpty,
           "live: a finished video waiting to be filed is not being recorded")
    expect(LibraryCore.unfinishedSessions(in: ["session A.Sketch.000.mp4"]).isEmpty,
           "live: a segment with no sidecar has nothing to show")
    expect(LibraryCore.unfinishedSessions(in: []).isEmpty, "live: an empty staging folder is nothing")
    // A dot in the canvas name must not cut the name short, or the sidecar is
    // looked for under the wrong name and the session goes unseen.
    expect(LibraryCore.unfinishedSessions(in: ["s.my.cat v2.003.mp4", "s.my.cat v2.json"]) == ["s.my.cat v2"],
           "live: a canvas name with dots in it keeps its whole name")
    expect(LibraryCore.unfinishedSessions(in: ["s.A.000.mp4", "s.A.json", "s.B.000.mp4", "s.B.json"])
               == ["s.A", "s.B"], "live: two open canvases are two sessions")
    expect(LibraryCore.unfinishedSessions(in: ["s.A.v2.mp4", "s.A.json", "s.A.٣.mp4"]).isEmpty,
           "live: only ASCII digits mark a segment")

    let one = [LiveSession(title: "Sketch", continues: false)]
    let more = [LiveSession(title: "Sketch", continues: true)]
    expect(LibraryCore.liveNote(one, recording: true) == "Recording now: Sketch",
           "live: the line names the canvas being recorded")
    // THE TRAP: no frame count. A number in this line changes with every
    // stroke, so the tab would have to reread and redraw it while you draw.
    expect(LibraryCore.liveNote(one, recording: true).allSatisfy { !$0.isNumber },
           "live: the line carries no number that would need constant updating")
    // With no encoder running the same files are a leftover: "now" is untrue.
    expect(LibraryCore.liveNote(one, recording: false) == "Not a video yet: Sketch",
           "live: without the encoder it does not claim to be recording")
    expect(LibraryCore.liveNote([LiveSession(title: " ", continues: false)], recording: true)
               == "Recording now: Untitled", "live: a canvas with no name is Untitled")
    expect(LibraryCore.liveNote(one + [LiveSession(title: "B", continues: true)], recording: true)
               == "Recording now: 2 canvases", "live: several canvases are counted, not listed")
    expect(LibraryCore.liveNote([], recording: true).isEmpty && LibraryCore.liveHint([], recording: true).isEmpty,
           "live: nothing in staging says nothing")
    expect(LibraryCore.liveHint(one, recording: true) == "Appears here when SAI closes.",
           "live: the hint says when the video arrives")
    expect(LibraryCore.liveHint(more, recording: true) == "Added to this drawing's video when SAI closes.",
           "live: a continuation says which video it joins")
    expect(LibraryCore.liveHint(one, recording: false) == "Left from an earlier session.",
           "live: a leftover says so")
    for t in [LibraryCore.liveNote(one, recording: true), LibraryCore.liveNote(one, recording: false),
              LibraryCore.liveHint(one, recording: true), LibraryCore.liveHint(one, recording: false)] {
        expect(!t.contains("\u{2014}"), "live: no em dash in \"\(t)\"")
    }
}

// MARK: - which question to ask after "Make video now"
do {
    let t = Date(timeIntervalSince1970: 0)
    let old = Pending(pieceFile: "2026-11-18 1223.mp4", drawingId: "d1223",
                      candidateId: "dOld", askedAt: t)
    let now = Pending(pieceFile: "2026-11-18 1230.mp4", drawingId: "d1230",
                      candidateId: "dOld", askedAt: t)
    // THE TRAP: an older question waits first in the list. Asking `pending.first`
    // showed it right after a new drawing was made, about two old recordings.
    expect(LibraryCore.questionAfterFiling(pending: [old], justFiled: [("2026-11-18 1230.mp4", "d1230")]) == nil,
           "ask after filing: an older waiting question is not asked about a new video")
    expect(LibraryCore.questionAfterFiling(pending: [old, now], justFiled: [("2026-11-18 1230.mp4", "d1230")]) == now,
           "ask after filing: the question about the piece just filed is the one asked")
    // Piece names are timestamps, so two drawings can each hold a piece with the
    // same name. The drawing it went to is part of the identity.
    expect(LibraryCore.questionAfterFiling(pending: [old], justFiled: [("2026-11-18 1223.mp4", "dOther")]) == nil,
           "ask after filing: same file name in another drawing is not the same piece")
    expect(LibraryCore.questionAfterFiling(pending: [old, now], justFiled: []) == nil,
           "ask after filing: nothing filed, nothing asked")
}

// MARK: - staging names: parts against finished videos
do {
    let s: Set<String> = ["a.Sketch.000.mp4", "a.Sketch.json", "b.1.mp4", "b.1.json", "c.mp4", "c.1.json",
                          "d.mp4", "d.1.json", "d.2.json", "e.mp4", "e.1.json", "e.1.000.mp4"]
    expect(LibraryCore.isUnfinishedPart("a.Sketch.000.mp4", in: s), "staging: a numbered part")
    expect(!LibraryCore.isUnfinishedPart("b.1.mp4", in: s), "staging: 0.4.2's b.1.mp4 has its own sidecar: finished")
    expect(!LibraryCore.isUnfinishedPart("1.mp4", in: s), "staging: a lone number is no part")
    expect(LibraryCore.sidecarName(forVideo: "b.1.mp4", in: s) == "b.1.json", "staging: own sidecar")
    expect(LibraryCore.sidecarName(forVideo: "c.mp4", in: s) == "c.1.json", "staging: the one sidecar a joined leftover lost")
    expect(LibraryCore.sidecarName(forVideo: "d.mp4", in: s) == nil, "staging: two lost sidecars, nobody guesses")
    expect(LibraryCore.sidecarName(forVideo: "e.mp4", in: s) == nil, "staging: a sidecar with parts beside it is theirs")
}

if failures > 0 {
    print("FAILED: \(failures) test(s)")
    exit(1)
}
print("All LibraryCore tests passed.")
    }
}
