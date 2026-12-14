// Settings.swift — everything the app remembers between launches, and where it
// keeps it.
//
// Moved out of main.swift unchanged. Each setting is a small file in Application
// Support rather than UserDefaults: the same values are read by the DLL running
// inside SAI and by shell one-liners during diagnosis, and a file is the only
// format all three can agree on.
//
// SAIPP_CONFIG_DIR redirects the lot, which is what lets the tests run against
// throwaway folders instead of the real settings.

import Foundation

/// Path whose EXISTENCE means recording is switched OFF.
///
/// Inverted on purpose: recording is on by default, so the common case leaves no
/// file behind and a fresh install records without anyone finding a setting.
/// dev mode uses the opposite polarity because its default is the opposite.
func timelapseOffMarker() -> String { appSupport() + "/timelapse-off.txt" }
/// Is timelapse recording switched on?
///
/// A free function reading the flag file directly, because launchSAIApp() is
/// top-level while the toggle lives on the app delegate. The file IS the source
/// of truth (same pattern as devmode.txt), so there is nothing to keep in sync.
func timelapseRecordingEnabled() -> Bool {
    !FileManager.default.fileExists(atPath: timelapseOffMarker())
}
/// Recording tab: take a frame right after every stroke, as before 0.3.9?
///
/// Off by default. By default the DLL waits until the pen has rested for a
/// second, because a capture running during a stroke made SAI fall behind
/// the pen (8% of pen points merged with Retina on, 0.4% with the wait). The
/// cost of waiting: quick strokes land in one frame together. This brings
/// back one frame per stroke for people who want that more than speed.
/// Read when SAI starts (WT_TIMELAPSE_QUIET_MS), like the rest of recording.
func timelapseEveryStrokeMarker() -> String { appSupport() + "/timelapse-every-stroke.txt" }
func timelapseEveryStroke() -> Bool { FileManager.default.fileExists(atPath: timelapseEveryStrokeMarker()) }
func setTimelapseEveryStroke(_ on: Bool) {
    if on { try? "1".write(toFile: timelapseEveryStrokeMarker(), atomically: true, encoding: .utf8) }
    else { try? FileManager.default.removeItem(atPath: timelapseEveryStrokeMarker()) }
}

/// Recording tab: how big the video is. Recording reads the whole canvas and
/// shrinks it to this many pixels on the longer side (WT_TIMELAPSE_SIZE, read
/// when SAI starts). Standard is the size videos have always been; High has
/// four times the pixels, for fine lines, and heavier files.
let timelapseSizeStandard = 1024, timelapseSizeHigh = 2048
func timelapseQualityMarker() -> String { appSupport() + "/timelapse-quality-high.txt" }
func timelapseQualityHigh() -> Bool { FileManager.default.fileExists(atPath: timelapseQualityMarker()) }
func setTimelapseQualityHigh(_ on: Bool) {
    if on { try? "1".write(toFile: timelapseQualityMarker(), atomically: true, encoding: .utf8) }
    else { try? FileManager.default.removeItem(atPath: timelapseQualityMarker()) }
}
func timelapseFrameSize() -> Int { timelapseQualityHigh() ? timelapseSizeHigh : timelapseSizeStandard }

/// Advanced tab: install updates without being asked?
///
/// Off by default, and not because of the download. Every build is signed
/// differently, so macOS drops the Input Monitoring grant on ANY update — an
/// app that updated itself quietly would stop reading the pen and give no
/// reason. With this on, the update still happens on its own, but the app says
/// what it cost the moment it comes back.
func autoUpdateMarker() -> String { appSupport() + "/auto-update.txt" }
func autoUpdateEnabled() -> Bool { FileManager.default.fileExists(atPath: autoUpdateMarker()) }
func setAutoUpdate(_ on: Bool) {
    if on { try? "1".write(toFile: autoUpdateMarker(), atomically: true, encoding: .utf8) }
    else { try? FileManager.default.removeItem(atPath: autoUpdateMarker()) }
}

/// Developer tab: should our DLL write C:\wtlog.txt on the next SAI launch?
///
/// Off by default — it flushes a line per pen packet, so it is a debugging tool
/// rather than a feature. A marker file, like the flags above, so that
/// launchSAIApp() (a top-level function) can read it without going through the
/// app delegate.
/// Advanced tab: strip the account name out of a copied report?
///
/// ON by default, and stored as an OFF marker for that reason: the report is
/// written to be pasted into a public issue, so the safe state has to be the
/// one someone gets without finding a setting. Turning it off is for the case
/// where a full path is genuinely the thing being diagnosed.
func reportRedactOffMarker() -> String { appSupport() + "/report-redact-off.txt" }
func reportRedactEnabled() -> Bool {
    !FileManager.default.fileExists(atPath: reportRedactOffMarker())
}
func setReportRedact(_ on: Bool) {
    if on { try? FileManager.default.removeItem(atPath: reportRedactOffMarker()) }
    else { try? "".write(toFile: reportRedactOffMarker(), atomically: true, encoding: .utf8) }
}

func dllLogMarker() -> String { appSupport() + "/dlllog-on.txt" }
func dllLoggingEnabled() -> Bool { FileManager.default.fileExists(atPath: dllLogMarker()) }
func setDLLLogging(_ on: Bool) {
    if on { try? "1".write(toFile: dllLogMarker(), atomically: true, encoding: .utf8) }
    else { try? FileManager.default.removeItem(atPath: dllLogMarker()) }
}

/// Where finished videos are written. Defaults to ~/Movies; the Recording tab
/// can point it anywhere.
func timelapseOutputFolder() -> String {
    if let s = try? String(contentsOfFile: appSupport() + "/timelapse-folder.txt", encoding: .utf8),
       case let t = s.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty,
       FileManager.default.fileExists(atPath: t) {
        return t
    }
    // Our own folder rather than dumping into ~/Movies alongside everything
    // else. Created on demand so the Choose panel has somewhere to open.
    let d = NSString(string: "~/Movies/SAI Timelapses").expandingTildeInPath
    try? FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true)
    return d
}
/// Index into the export-length popup: 30s, 1m, 2m, everything.
///
/// This used to cap the recording itself. It no longer does: a drawing's video
/// is kept at full length and lossless, and a cap makes a separate copy when you
/// export one. Capping the archive meant re-timing already re-timed material
/// every time a drawing gained another evening.
func storedTimelapseLengthIndex() -> Int {
    guard let s = try? String(contentsOfFile: appSupport() + "/timelapse-length.txt", encoding: .utf8),
          let i = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)), (0...3).contains(i)
    else { return 3 }          // "Everything" — never silently drop someone's work
    return i
}
/// The export length the Export dialog was last left on.
func storeTimelapseLengthIndex(_ i: Int) {
    try? String(max(0, min(i, 3)))
        .write(toFile: appSupport() + "/timelapse-length.txt", atomically: true, encoding: .utf8)
}
/// Seconds for the chosen length, or 0 meaning "keep every frame".
func timelapseMaxSeconds() -> Int {
    [30, 60, 120, 0][storedTimelapseLengthIndex()]
}
/// What one canvas has cost on disk so far.
struct TLCanvasUsage { let name: String; let frames: Int; let bytes: Int64 }
/// Frames are raw BGRA, roughly 3 MB each, so the folder grows fast enough that
/// people deserve to see the number rather than discover it. Grouped by canvas
/// id (the struct address) exactly as the encoder groups, so the breakdown here
/// matches the videos that will come out.
func timelapseUsage(_ dir: String) -> (total: Int64, canvases: [TLCanvasUsage]) {
    let fm = FileManager.default
    guard let names = try? fm.contentsOfDirectory(atPath: dir) else { return (0, []) }
    var total: Int64 = 0
    var frames: [UInt64: Int] = [:]
    var bytes: [UInt64: Int64] = [:]
    var labels: [UInt64: String] = [:]
    for n in names where n.hasSuffix(".frame") {
        let path = "\(dir)/\(n)"
        let sz = (try? fm.attributesOfItem(atPath: path)[.size] as? Int64) ?? 0
        total += sz
        // Read only the header, never the pixels: a folder of 2000 frames is
        // gigabytes, and this runs every time the tab refreshes.
        guard let fh = FileHandle(forReadingAtPath: path),
              let head = try? fh.read(upToCount: 112), head.count >= 112 else { continue }
        try? fh.close()
        let id = head.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 40, as: UInt64.self) }
        frames[id, default: 0] += 1
        bytes[id, default: 0] += sz
        if labels[id] == nil {
            let raw = head.subdata(in: 48..<112).prefix(while: { $0 != 0 })
            labels[id] = String(decoding: raw, as: UTF8.self)
        }
    }
    let list = frames.keys.sorted().map {
        TLCanvasUsage(name: labels[$0] ?? String(format: "canvas-%llx", $0),   // en-only
                      frames: frames[$0] ?? 0, bytes: bytes[$0] ?? 0)
    }
    return (total, list)
}
func prettyBytes(_ b: Int64) -> String {
    let mb = Double(b) / 1_048_576
    return mb >= 1024 ? String(format: "%.1f GB", mb / 1024) : String(format: "%.0f MB", mb)
}
/// Shorten a path for display: the home directory becomes ~.
func prettyPath(_ p: String) -> String {
    let h = NSHomeDirectory()
    return p.hasPrefix(h) ? "~" + p.dropFirst(h.count) : p
}
func appSupport() -> String {
    // where the saved SAI-folder config lives; override with SAIPP_CONFIG_DIR
    // (used to test the first-run wizard without clobbering a real config).
    let d = ProcessInfo.processInfo.environment["SAIPP_CONFIG_DIR"].map { ($0 as NSString).expandingTildeInPath }
        ?? NSString(string: "~/Library/Application Support/SAIPenPressure").expandingTildeInPath
    try? FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true)
    return d
}
func savedSAIPath() -> String? {
    guard let s = try? String(contentsOfFile: appSupport() + "/config.txt", encoding: .utf8) else { return nil }
    let p = s.trimmingCharacters(in: .whitespacesAndNewlines); return p.isEmpty ? nil : p
}
/// Stored override, if the user set one explicitly. nil = follow the tablet.
func storedMaxPressureOverride() -> Int? {
    guard let s = try? String(contentsOfFile: appSupport() + "/pmax.txt", encoding: .utf8),
          let v = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)),
          v >= 255, v <= PressureCore.maxPressureCeiling else { return nil }
    return v
}
/// Full scale to run at: an explicit override if set, otherwise whatever the
/// tablet reports, otherwise 1023. Asking the hardware beats guessing — and
/// beats asking the user, who mostly doesn't know and can't verify a wrong answer
/// (setting more levels than the tablet has adds noise, not detail).
/// The last full scale a tablet actually reported, remembered across launches.
/// Separate from `pmax.txt`, which is the USER's explicit override — writing
/// detection results there would silently turn Auto into a permanent pin.
func cachedDetectedFullScale() -> Int? {
    guard let s = try? String(contentsOfFile: appSupport() + "/pmax-detected.txt", encoding: .utf8),
          let v = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)),
          v >= 255, v <= PressureCore.maxPressureCeiling else { return nil }
    return v
}
func cacheDetectedFullScale(_ v: Int) {
    try? "\(v)".write(toFile: appSupport() + "/pmax-detected.txt", atomically: true, encoding: .utf8)
}
func savedMaxPressure() -> Int {
    let detected = detectTabletFullScale()
    if let d = detected { cacheDetectedFullScale(d) }      // remember for a sleepy next start
    return PressureCore.resolveMaxPressure(override: storedMaxPressureOverride(),
                                           detected: detected,
                                           cached: cachedDetectedFullScale())
}
func saveMaxPressure(_ v: Int) {
    try? "\(v)".write(toFile: appSupport() + "/pmax.txt", atomically: true, encoding: .utf8)
    PressureCore.maxPressure = v
}
/// Mirror the setting into the prefix so the DLL picks it up on next SAI launch.
func writeMaxPressureForDLL() {
    let dir = "\(appPrefix)/drive_c"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try? "\(PressureCore.maxPressure)".write(toFile: "\(dir)/wt_pmax.txt", atomically: true, encoding: .ascii)
}
// Pen feel. feel.txt holds "gamma floor fullAt"; gamma.txt is what builds up
// to 0.3.10 wrote (gamma only) and is still read when feel.txt is missing, so
// an upgrade keeps the feel the user had. saveFeel writes BOTH, so going back
// to an older build keeps at least the gamma.
func savedFeel() -> PenFeel {
    if let s = try? String(contentsOfFile: appSupport() + "/feel.txt", encoding: .utf8) {
        let p = s.split(separator: " ").compactMap { Double($0) }
        if p.count == 3 { return PenFeel(gamma: p[0], floor: p[1], fullAt: p[2]).clamped() }
    }
    guard let s = try? String(contentsOfFile: appSupport() + "/gamma.txt", encoding: .utf8),
          let v = Double(s.trimmingCharacters(in: .whitespacesAndNewlines)) else { return .normal }
    return PenFeel(gamma: v, floor: 0, fullAt: 1).clamped()
}
func saveFeel(_ raw: PenFeel) {
    let f = raw.clamped()
    try? String(format: "%.2f %.2f %.2f", f.gamma, f.floor, f.fullAt)
        .write(toFile: appSupport() + "/feel.txt", atomically: true, encoding: .utf8)
    try? String(format: "%.2f", f.gamma).write(toFile: appSupport() + "/gamma.txt", atomically: true, encoding: .utf8)
    applyFeel(f)
}
func applyFeel(_ f: PenFeel) {
    PressureCore.pressureGamma = f.gamma
    PressureCore.feelFloor = f.floor
    PressureCore.feelFullAt = f.fullAt
}

// The user's saved pen feel profiles (PenFeelCore), up to three.
func savedPenProfiles() -> [PenProfile] {
    PenFeelCore.parse((try? String(contentsOfFile: appSupport() + "/pen-profiles.txt", encoding: .utf8)) ?? "")
}
func savePenProfiles(_ list: [PenProfile]) {
    try? PenFeelCore.serialize(list).write(toFile: appSupport() + "/pen-profiles.txt",
                                           atomically: true, encoding: .utf8)
}
func saveSAIPath(_ p: String) { try? p.write(toFile: appSupport() + "/config.txt", atomically: true, encoding: .utf8) }

/// Keys tab: what each Mac modifier key sends to SAI. Missing file = defaults
/// (KeyMapping.defaults), so a fresh install gets Alt on left Option without
/// anyone finding the setting. See KeysCore.swift for why.
func keyMappingFile() -> String { appSupport() + "/keys.txt" }
func storedKeyMapping() -> KeyMapping {
    guard let s = try? String(contentsOfFile: keyMappingFile(), encoding: .utf8) else {
        return .defaults
    }
    return KeyMapping.parse(s)
}
func storeKeyMapping(_ m: KeyMapping) {
    if m == .defaults { try? FileManager.default.removeItem(atPath: keyMappingFile()) }
    else { try? m.serialized.write(toFile: keyMappingFile(), atomically: true, encoding: .utf8) }
}
