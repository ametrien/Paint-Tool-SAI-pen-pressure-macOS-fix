// Sai2Thumb.swift — the small picture SAI Ver.2 keeps inside every .sai2 file,
// put back together as an ordinary JPEG, for Finder's icons and the space bar
// preview. A port of Sai2Thumb.java from the Android app
// (https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-Android), which
// worked the format out from real files; there is no published description.
//
//   0x00  "SAI-CANVAS-TYPE0"
//   0x40  the chunk table, 16 bytes an entry: tag[4], u32, u64 file offset;
//         it ends at the first entry whose tag is not four letters
//   "thum" chunk (up to the next chunk):
//         u32 width, u32 height, "jssf", u16 width, u16 height, u16 (3),
//         64-byte luma and 64-byte chroma quantisation tables (zigzag order),
//         then for each row of 8x8 blocks ((height + 7) / 8 of them): u16
//         length + that row's JPEG scan data. No end marker: after the last
//         row come 0 to 3 zero bytes (padding to a multiple of 4)
//
// The scan is baseline JPEG, YCbCr 4:4:4, with the standard Huffman tables of
// the JPEG standard (Annex K), and the DC prediction starts over on each block
// row. So the JPEG is: the headers put back, a restart interval of one block
// row, and a restart marker between the rows. All numbers are little-endian.
//
// The picture is the one SAI saves, about 256 pixels on its long side, not the
// canvas: that is why the preview is soft when it is shown large.
//
// Pen and SAI2 Quick Look are both built from this file, each in its own
// repository. Keep the two copies identical: a fix here belongs in both.

import Foundation

enum Sai2Thumb {
    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ why: String) { description = why }
    }
    struct Picture { let jpeg: Data; let width: Int; let height: Int }

    static let magic = Array("SAI-CANVAS-TYPE0".utf8)
    static let table = 0x40
    /// A thumbnail is a few tens of KB; anything far bigger is not one.
    static let maxThumb: UInt64 = 4 << 20

    /// The thumbnail of the .sai2 file at `url`.
    static func read(_ url: URL) throws -> Picture {
        let f = try FileHandle(forReadingFrom: url)
        defer { try? f.close() }
        let length = try f.seekToEnd()
        try f.seek(toOffset: 0)
        let head = [UInt8](try f.read(upToCount: 4096) ?? Data())
        let range = try thumRange(head, length: length)
        let size = range.upperBound - range.lowerBound
        guard size <= maxThumb else { throw Failure("thumbnail chunk too big: \(size)") }
        try f.seek(toOffset: range.lowerBound)
        return try toJpeg([UInt8](try f.read(upToCount: Int(size)) ?? Data()))
    }

    /// Where the "thum" chunk is. `head` is the start of the file, `length`
    /// its whole length. The chunk ends where the next chunk starts.
    static func thumRange(_ head: [UInt8], length: UInt64) throws -> Range<UInt64> {
        guard head.count >= table, head.starts(with: magic) else { throw Failure("not a SAI Ver.2 canvas") }
        var offsets: [UInt64] = [], start: UInt64?
        var at = table
        while at + 16 <= head.count, isTag(head, at) {
            let offset = le(head, at + 8, 8)
            offsets.append(offset)
            if head[at..<at + 4].elementsEqual("thum".utf8) { start = offset }
            at += 16
        }
        guard let s = start else { throw Failure("no thumbnail in the file") }
        guard s < length else { throw Failure("thumbnail past the end of the file") }
        let end = offsets.filter { $0 > s && $0 < length }.min() ?? length
        return s..<end
    }

    /// The "thum" chunk -> a JPEG file.
    static func toJpeg(_ t: [UInt8]) throws -> Picture {
        guard t.count >= 0x92 + 2 else { throw Failure("thumbnail chunk too short") }
        guard t[8..<12].elementsEqual("jssf".utf8) else { throw Failure("unknown thumbnail encoding") }
        let w = Int(le(t, 0, 4)), h = Int(le(t, 4, 4))
        guard (1...0xffff).contains(w), (1...0xffff).contains(h) else { throw Failure("bad thumbnail size \(w)x\(h)") }
        let rows = (h + 7) / 8

        var out: [UInt8] = [0xff, 0xd8]                                      // SOI
        func segment(_ marker: UInt8, _ body: [UInt8]) {
            let n = body.count + 2
            out += [0xff, marker, UInt8(n >> 8), UInt8(n & 0xff)]
            out += body
        }
        func pair(_ v: Int) -> [UInt8] { [UInt8(v >> 8), UInt8(v & 0xff)] }
        segment(0xdb, [0] + Array(t[0x12..<0x52]) + [1] + Array(t[0x52..<0x92]))   // DQT
        segment(0xc0, [8] + pair(h) + pair(w) + [3, 1, 0x11, 0, 2, 0x11, 1, 3, 0x11, 1])  // SOF0
        for table in huffman { segment(0xc4, table) }                         // DHT
        segment(0xdd, pair((w + 7) / 8))                                      // DRI: one block row
        segment(0xda, [3, 1, 0x00, 2, 0x11, 3, 0x11, 0, 63, 0])               // SOS

        // Exactly `rows` rows: the file has no end marker (what follows is 0
        // to 3 zero bytes, in the 48 real files the Android app was checked on).
        var at = 0x92
        for row in 0..<rows {
            guard at + 2 <= t.count else { throw Failure("thumbnail cut short at row \(row) of \(rows)") }
            let n = Int(le(t, at, 2))
            at += 2
            guard n > 0 else { throw Failure("empty row \(row) of \(rows)") }
            guard at + n <= t.count else { throw Failure("thumbnail row \(row) past the end") }
            if row > 0 { out += [0xff, 0xd0 + UInt8((row - 1) % 8)] }           // RSTn
            out += t[at..<at + n]
            at += n
        }
        out += [0xff, 0xd9]                                                   // EOI
        return Picture(jpeg: Data(out), width: w, height: h)
    }

    private static func isTag(_ d: [UInt8], _ at: Int) -> Bool {
        d[at..<at + 4].allSatisfy { (65...90).contains($0) || (97...122).contains($0) }
    }

    private static func le(_ d: [UInt8], _ at: Int, _ n: Int) -> UInt64 {
        (0..<n).reduce(0) { $0 | UInt64(d[at + $1]) << (8 * $1) }
    }

    /// JPEG Annex K tables: class/id, 16 counts, the values.
    private static let huffman: [[UInt8]] = [
        table(0x00, "00010501010101010100000000000000", "000102030405060708090a0b"),
        table(0x10, "0002010303020403050504040000017d",
              "01020300041105122131410613516107227114328191a1082342b1c11552d1f02433627282090a161718191a25262728292a3435363738393a434445464748494a535455565758595a636465666768696a737475767778797a838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9cad2d3d4d5d6d7d8d9dae1e2e3e4e5e6e7e8e9eaf1f2f3f4f5f6f7f8f9fa"),
        table(0x01, "00030101010101010101010000000000", "000102030405060708090a0b"),
        table(0x11, "00020102040403040705040400010277",
              "000102031104052131061241510761711322328108144291a1b1c109233352f0156272d10a162434e125f11718191a262728292a35363738393a434445464748494a535455565758595a636465666768696a737475767778797a82838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9cad2d3d4d5d6d7d8d9dae2e3e4e5e6e7e8e9eaf2f3f4f5f6f7f8f9fa"),
    ]

    private static func table(_ id: UInt8, _ counts: String, _ values: String) -> [UInt8] {
        [id] + hex(counts) + hex(values)
    }

    private static func hex(_ s: String) -> [UInt8] {
        let c = Array(s)
        return stride(from: 0, to: c.count, by: 2).map { UInt8(String(c[$0...$0 + 1]), radix: 16)! }
    }
}
