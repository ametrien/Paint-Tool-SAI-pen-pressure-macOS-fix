// WineTrash.swift — Update Wine's safety net: the old Wine back from the Trash.
//
// Update Wine moves /Applications/Wine Staging.app to the Trash BEFORE the
// download, because install-wine.sh will not replace a Wine that is there.
//
// THE TRAP: when the download then failed (Gcenx renamed its files on
// 2026-11-30, or the connection dropped), the person was left with no Wine at
// all, SAI could not start, and the failure dialog only said how to download
// one. Now every way an install can end without Wine puts the old one back
// (SetupController.putBackTrashedWine), and never over a Wine that is there.
//
// Foundation only: the tests run it on real folders (tests/WinePatchTests.swift).

import Foundation

enum WineTrash {
    /// Move `old` (where the Trash put the previous Wine) back to `app`.
    /// False, and nothing moved, when there was no previous Wine, it is no
    /// longer in the Trash, or a Wine is at `app` already.
    static func putBack(_ old: URL?, to app: String, fm: FileManager = .default) -> Bool {
        guard let old = old, fm.fileExists(atPath: old.path), !fm.fileExists(atPath: app) else { return false }
        return (try? fm.moveItem(at: old, to: URL(fileURLWithPath: app))) != nil
    }
}
