// Localize.swift — the app in English or Japanese, as the Mac's language says.
//
// The English text is the key: L("Wake SAI") is "Wake SAI" in English and
// whatever ja.lproj/Localizable.strings says in Japanese. macOS picks the
// language from the Mac's preferred languages, the first of English and
// Japanese in that list. Any other language: English. Pen can also have
// its own, from Advanced › General › Pen's language or from System Settings ›
// General › Language & Region › Applications (the same setting).
//
// Text with a value in it is a format: L("Downloading %@… %@%%", name, pct),
// so Japanese can put the value where its sentence needs it.
//
// THE TRAP: the key must be the literal text, joined with + at most, never
// "\(x)" inside: the table cannot hold every value, and a key it does not
// hold shows English in a Japanese window without a word.
// tests/localization-check.py fails on that, on any L() without its
// Japanese, and on text the user sees that is not in L() at all.
//
// Foundation only, so every core the tests compile on its own can use it.
// Where there is no app bundle (the tests), every L() is the English.

import Foundation

func L(_ english: String) -> String { Localize.text(english) }

func L(_ english: String, _ args: CVarArg...) -> String {
    String(format: Localize.text(english), arguments: args)
}

/// For text that is shown in the window AND written into the problem
/// report: `en` true gives the English, which the report always is, whatever
/// language the window speaks. Still an L(), so the checker sees the key.
func L(_ english: String, en: Bool) -> String { en ? english : Localize.text(english) }

func L(_ english: String, en: Bool, _ args: CVarArg...) -> String {
    String(format: en ? english : Localize.text(english), arguments: args)
}

/// Advanced › General › Pen's language. `system`: whatever the Mac's languages say
/// (English for any language but Japanese).
enum AppLanguage: String, CaseIterable {
    case system, en, ja

    /// The setting is the app's own AppleLanguages, the same one System
    /// Settings › General › Language & Region › Applications writes for Pen.
    /// So macOS's own parts of the window (Open panels, Cancel in a file
    /// dialog) follow too, and a choice made there shows here.
    /// nil: no setting of Pen's own (follow the Mac).
    var appleLanguages: [String]? {
        switch self {
        case .system: return nil
        case .en:     return ["en"]
        case .ja:     return ["ja"]
        }
    }

    /// From the app's own AppleLanguages. A language Pen does not have
    /// (set in System Settings for Pen) counts as the Mac's: it shows English
    /// either way, and the menu should not claim English was chosen here.
    static func from(appleLanguages: [String]?) -> AppLanguage {
        guard let first = appleLanguages?.first?.lowercased() else { return .system }
        if first == "ja" || first.hasPrefix("ja-") { return .ja }
        if first == "en" || first.hasPrefix("en-") { return .en }
        return .system
    }
}

enum Localize {
    /// For the tests: the Japanese table to use instead of the app's, to
    /// see a Japanese text (Localize.load(stringsFile:)).
    static var override: [String: String]?

    static func text(_ english: String) -> String {
        if let t = override { return t[english] ?? english }
        return Bundle.main.localizedString(forKey: english, value: english, table: nil)
    }

    /// Is the app showing Japanese? For the few things that are not text:
    /// a wider column, the SAI site's Japanese page.
    static var isJapanese: Bool {
        if let t = override { return !t.isEmpty }
        return Bundle.main.preferredLocalizations.first == "ja"
    }

    /// What Advanced › General › Pen's language is set to.
    static var choice: AppLanguage {
        guard let id = Bundle.main.bundleIdentifier else { return .system }
        return choice(in: .standard, domain: id)
    }

    /// THE TRAP: read from Pen's own domain only. d.array(forKey:) would also
    /// see the Mac's global AppleLanguages, which every Mac has, so the menu
    /// would never show "Same as the Mac" again once anything was chosen.
    static func choice(in d: UserDefaults, domain: String) -> AppLanguage {
        AppLanguage.from(appleLanguages: d.persistentDomain(forName: domain)?["AppleLanguages"] as? [String])
    }

    /// Takes effect at the next launch: the bundle settles its language when
    /// the app starts, and the window is already built in the old one.
    static func choose(_ c: AppLanguage) { choose(c, in: .standard) }

    static func choose(_ c: AppLanguage, in d: UserDefaults) {
        if let langs = c.appleLanguages { d.set(langs, forKey: "AppleLanguages") }
        else { d.removeObject(forKey: "AppleLanguages") }
        // Pen may restart right after this; the next launch must find it.
        d.synchronize()
    }

    /// The Mac's own languages, most wanted first, whatever Pen is set to.
    static var macLanguages: [String] {
        CFPreferencesCopyAppValue("AppleLanguages" as CFString, kCFPreferencesAnyApplication) as? [String] ?? []
    }

    /// The language `c` shows Pen in, "en" or "ja", so the restart is offered
    /// only when the window would really change. "Same as the Mac" is what
    /// macOS picks from Pen's two: the first of them in the Mac's languages
    /// (Japanese only if it comes before English), English if neither is
    /// there. Asked of macOS itself rather than worked out here.
    static func shows(_ c: AppLanguage, macLanguages: [String]) -> String {
        switch c {
        case .en: return "en"
        case .ja: return "ja"
        case .system:
            return Bundle.preferredLocalizations(from: ["en", "ja"], forPreferences: macLanguages).first ?? "en"
        }
    }

    /// A .strings file as a table (for the tests).
    static func load(stringsFile path: String) -> [String: String]? {
        NSDictionary(contentsOfFile: path) as? [String: String]
    }
}
