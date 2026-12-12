// Sai2ThumbTests.swift — the picture inside a .sai2 file, for Finder's icons
// and the space bar preview (quicklook/Sai2Thumb.swift).
//
// tests/fixtures/sai2-thumb.sai2 is the Android app's test file, made by its
// tools/make-sai2-fixture.py: a 37 x 21 thumbnail with red, green, blue and
// white quarters, stored the way SAI Ver.2 stores it, and nothing else. Nobody's
// drawing is in it. Neither side is a multiple of 8, so the edge blocks are
// partial. Real files from SAI (46 drawings) were checked by hand for the
// Android app; they are not in the repository.
//
// Pen and SAI2 Quick Look both run this file, each in its own repository.
// Keep the two copies identical, like quicklook/*.swift.
//
// Usage: sai2thumb-tests <path to sai2-thumb.sai2>

import Foundation
import ImageIO

var failures = 0
func expect(_ cond: Bool, _ name: String,
            file: StaticString = #file, line: UInt = #line) {
    if cond { print("  ok   \(name)") }
    else { print("  FAIL \(name)  (\(file):\(line))"); failures += 1 }
}

let W = 37, H = 21
let fixture = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
let dir = FileManager.default.temporaryDirectory
    .appendingPathComponent("sai2thumb-tests-\(ProcessInfo.processInfo.processIdentifier)")

func file(_ d: [UInt8], _ name: String = "t.sai2") -> URL {
    let u = dir.appendingPathComponent(name)
    try! Data(d).write(to: u)
    return u
}

/// The JPEG decoded by the Mac's own reader (the one Quick Look uses), as RGBA.
struct Decoded {
    let width: Int, height: Int, rgba: [UInt8]
    init?(_ jpeg: Data) {
        guard let src = CGImageSourceCreateWithData(jpeg as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        width = img.width; height = img.height
        var px = [UInt8](repeating: 0, count: width * height * 4)
        let ok: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: img.width, height: img.height,
                                      bitsPerComponent: 8, bytesPerRow: img.width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
            return true
        }
        guard ok else { return nil }
        rgba = px
    }
    /// (x, y) from the top left, as 0xRRGGBB.
    func rgb(_ x: Int, _ y: Int) -> Int {
        let i = (y * width + x) * 4
        return Int(rgba[i]) << 16 | Int(rgba[i + 1]) << 8 | Int(rgba[i + 2])
    }
}

/// JPEG is lossy: a flat colour comes back within a few steps of itself.
func near(_ want: Int, _ got: Int) -> Bool {
    (0..<3).allSatisfy { abs((want >> (8 * $0) & 255) - (got >> (8 * $0) & 255)) <= 8 }
}

func fails(_ d: [UInt8]) -> Bool {
    do { _ = try Sai2Thumb.read(file(d)); return false } catch { return true }
}

/// The "thum" chunk of the fixture, and where its block rows end.
let thumRange = try! Sai2Thumb.thumRange(fixture, length: UInt64(fixture.count))
let thum = Array(fixture[Int(thumRange.lowerBound)..<Int(thumRange.upperBound)])
func rowsEnd(_ t: [UInt8], rows: Int) -> Int {
    var end = 0x92
    for _ in 0..<rows { end += 2 + (Int(t[end]) | Int(t[end + 1]) << 8) }
    return end
}
let fixtureRows = (H + 7) / 8

/// The restart markers (FFD0 to FFD7) in a JPEG's scan, in order.
func restartMarkers(_ j: Data) -> [UInt8] {
    let b = [UInt8](j)
    var sos = 2
    while sos + 1 < b.count, !(b[sos] == 0xff && b[sos + 1] == 0xda) { sos += 1 }
    var found: [UInt8] = []
    var i = sos + 2
    while i + 1 < b.count {
        if b[i] == 0xff, (0xd0...0xd7).contains(b[i + 1]) { found.append(b[i + 1] - 0xd0) }
        i += 1
    }
    return found
}

@main
enum Sai2ThumbTests {
    static func main() {
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        print("== the fixture comes out as the right picture ==")
        do {
            let p = try Sai2Thumb.read(file(fixture))
            expect(p.width == W && p.height == H, "size is \(W) x \(H) (got \(p.width) x \(p.height))")
            let j = [UInt8](p.jpeg)
            expect(j.starts(with: [0xff, 0xd8]) && j.suffix(2).elementsEqual([0xff, 0xd9]),
                   "starts like a JPEG and ends like one")
            if let d = Decoded(p.jpeg) {
                expect(d.width == W && d.height == H, "the Mac's JPEG reader sees \(W) x \(H)")
                // the middle of each quarter, and corners in the partial edge blocks
                expect(near(0xff0000, d.rgb(4, 4)), "red quarter")
                expect(near(0x00ff00, d.rgb(30, 4)), "green quarter")
                expect(near(0x0000ff, d.rgb(4, 17)), "blue quarter")
                expect(near(0xffffff, d.rgb(30, 17)), "white quarter")
                expect(near(0xffffff, d.rgb(W - 1, H - 1)), "last pixel, in the partial corner block")
                expect(near(0x0000ff, d.rgb(0, 16)), "first pixel of the last block row")
            } else { expect(false, "the Mac's JPEG reader opens it") }
        } catch { expect(false, "reads the fixture (\(error))") }

        print("== the chunk table ==")
        // The "intg" entry after "thum" points at the end of the thumbnail; the
        // thumbnail ends there, not at the end of the file.
        let longer = try! Sai2Thumb.thumRange(fixture, length: UInt64(fixture.count) + 1000)
        expect(longer == 0x60..<UInt64(fixture.count), "the thumbnail ends where the next chunk starts")

        print("== each quantisation table goes to its own channel ==")
        // The first table in the chunk is brightness (Y), the second colour
        // (Cb, Cr). TRAP: in the fixture both start with the same DC step (2),
        // so a flat picture comes out the same with the tables swapped. Here the
        // DC steps are made different. The white quarter has brightness only,
        // no colour: brightness read with a step twice too big stays white
        // (clipped), with one half too small it comes out grey (about 192).
        for (yStep, cStep, want, what) in [(4, 1, 0xffffff, "white"), (1, 4, 0xc0c0c0, "grey")] {
            var d = fixture
            d[Int(thumRange.lowerBound) + 0x12] = UInt8(yStep)
            d[Int(thumRange.lowerBound) + 0x52] = UInt8(cStep)
            if let p = try? Sai2Thumb.read(file(d)), let img = Decoded(p.jpeg) {
                expect(near(want, img.rgb(30, 17)),
                       "Y step \(yStep), colour step \(cStep): the white quarter is \(what)"
                       + " (got \(String(img.rgb(30, 17), radix: 16)))")
            } else { expect(false, "reads the fixture with DC steps \(yStep) and \(cStep)") }
        }

        print("== broken files are refused, not drawn as garbage ==")
        var notSai = fixture; notSai[0] = UInt8(ascii: "X")
        expect(fails(notSai), "a file that is not a SAI Ver.2 canvas")
        var noThum = fixture; for i in 0x40..<0x44 { noThum[i] = UInt8(ascii: "x") }   // "thum" -> "xxxx"
        expect(fails(noThum), "a file with no thumbnail chunk")
        var otherEncoding = fixture; otherEncoding[Int(thumRange.lowerBound) + 8] = UInt8(ascii: "p")  // jssf -> pssf
        expect(fails(otherEncoding), "a thumbnail in an encoding other than jssf")
        expect(fails(Array(fixture.dropLast(40))), "a file cut short")
        var tooHigh = fixture; tooHigh[Int(thumRange.lowerBound) + 4] = 40   // 21 high -> 40: 5 block rows, the file has 3
        expect(fails(tooHigh), "a height that asks for more block rows than the file has")
        var lastRowShort = thum; lastRowShort = Array(lastRowShort[..<(rowsEnd(thum, rows: fixtureRows) - 1)])
        expect((try? Sai2Thumb.toJpeg(lastRowShort)) == nil, "a last block row cut short by one byte")

        // A thumbnail chunk bigger than 4 MB is not a thumbnail: reading it would
        // load whatever the table points at. The file is made long with a sparse
        // truncate, and the "intg" entry moved past 4 MB.
        do {
            var huge = fixture
            let far = UInt64(0x60 + (4 << 20) + 16)
            for k in 0..<8 { huge[0x50 + 8 + k] = UInt8(far >> (8 * UInt64(k)) & 0xff) }
            let u = file(huge, "huge.sai2")
            let h = try FileHandle(forWritingTo: u)
            try h.truncate(atOffset: far + 16); try h.close()
            expect((try? Sai2Thumb.read(u)) == nil, "a thumbnail chunk over 4 MB")
        } catch { expect(false, "making the over-4-MB file (\(error))") }

        print("== what follows the last row ==")
        // SAI's files have no end marker after the last row, only 0 to 3 zero bytes
        // (all four seen in 48 real files). The Android app's first version waited for
        // a zero length and failed on every real file. TRAP: reading "until a zero
        // length" passes with padding 1 to 3 and fails with 0.
        for pad in 0...3 {
            let padded = Array(thum[..<rowsEnd(thum, rows: fixtureRows)]) + [UInt8](repeating: 0, count: pad)
            if let p = try? Sai2Thumb.toJpeg(padded), let d = Decoded(p.jpeg) {
                expect(d.width == W && near(0xffffff, d.rgb(30, 17)), "\(pad) zero bytes after the rows")
            } else { expect(false, "\(pad) zero bytes after the rows") }
        }

        print("== more than eight block rows: the restart markers go round ==")
        // JPEG has eight restart markers, RST0 to RST7, used in turn. The fixture has
        // three block rows, so it only ever needs RST0 and RST1; a real thumbnail of
        // 256 pixels has 32. This one repeats the fixture's rows (each row starts its
        // own DC prediction, so a row can be moved) to 12 rows, 96 pixels high. TRAP:
        // without the "% 8" the ninth marker is FFD8, which is the start of a JPEG,
        // and an RST counted from the wrong row (row % 8) is accepted by most readers
        // as a glitch, so the marker order is checked directly.
        do {
            var rowsData: [[UInt8]] = []
            var at = 0x92
            for _ in 0..<fixtureRows {
                let n = Int(thum[at]) | Int(thum[at + 1]) << 8
                rowsData.append(Array(thum[at..<at + 2 + n])); at += 2 + n
            }
            let tall = 12
            var t = Array(thum[..<0x92])
            t[4] = UInt8(tall * 8); t[5] = 0; t[6] = 0; t[7] = 0
            for r in 0..<tall { t += rowsData[r % fixtureRows] }
            let p = try Sai2Thumb.toJpeg(t)
            expect(restartMarkers(p.jpeg) == (0..<(tall - 1)).map { UInt8($0 % 8) },
                   "RST0 to RST7, then RST0 again: \(restartMarkers(p.jpeg))")
            if let d = Decoded(p.jpeg) {
                expect(d.height == tall * 8, "the Mac's JPEG reader sees all \(tall) rows")
                // row 9 is a copy of row 0 (red | green), row 11 of row 2 (blue | white)
                expect(near(0xff0000, d.rgb(4, 9 * 8 + 4)) && near(0x00ff00, d.rgb(30, 9 * 8 + 4)),
                       "row 9, after the markers went round, is red and green")
                expect(near(0x0000ff, d.rgb(4, 11 * 8 + 2)) && near(0xffffff, d.rgb(30, 11 * 8 + 2)),
                       "the last row is blue and white")
            } else { expect(false, "the Mac's JPEG reader opens the 12-row picture") }
        } catch { expect(false, "making the 12-row picture (\(error))") }

        print(failures == 0 ? "All Sai2Thumb tests passed." : "\(failures) Sai2Thumb test(s) FAILED.")
        try? FileManager.default.removeItem(at: dir)
        exit(failures == 0 ? 0 : 1)
    }
}
