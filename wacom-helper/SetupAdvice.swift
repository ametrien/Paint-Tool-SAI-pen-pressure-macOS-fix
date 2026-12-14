// SetupAdvice.swift — what Setup says when a step cannot go on by itself, and
// what the person can do by hand. No AppKit, so the tests compile it with
// OsaQuote.swift and Localize.swift alone (tests/WineStartTests.swift).
//
// Wine's own texts live with the code that decides them (WineStatusCore,
// WineStartCore); this is for the steps that have no core of their own.

import Foundation

enum SetupAdvice {
    /// No sai2.exe anywhere Pen looked (Spotlight, then Documents, Downloads,
    /// Desktop and both Applications folders). Shown before the folder picker.
    ///
    /// THE TRAP: the picker used to open with no word about where SAI comes
    /// from. Someone who did not have SAI yet could only pick folders until
    /// one was refused, and with Pen paused there is nobody to ask.
    static var noSAIFound: String {
        L("Pen didn't find SAI on this Mac.\n\n"
        + "If you have it, choose its folder next: the one with sai2.exe in it.\n\n"
        + "If not, SAI comes from SYSTEMAX. Download PaintTool SAI Ver.2 from their site, unzip it, then choose that folder here.")
    }
    /// Its dialog. Buttons: Cancel (ends it), Open official site, Choose folder…
    /// (what SetupController.chooseSAI waits for).
    static var noSAIDialogScript: String {
        dialogScript(noSAIFound, buttons: [L("Cancel"), L("Open official site"), L("Choose folder…")],
                     default: L("Choose folder…"), cancel: L("Cancel"))
    }
}
