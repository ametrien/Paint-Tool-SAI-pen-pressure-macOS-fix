// CardViewTests.swift: the ⓘ button and the card the Pen tab is built from
// (wacom-helper/CardViews.swift), made for real offscreen, no window shown.
//
// What it guards:
// - the ⓘ reads its text when clicked, not when it was made. The Pressure
//   levels ⓘ explains which tablet is connected; text captured at build time
//   would name the tablet that was there when the window opened, forever.
// - the popover's text wraps at a fixed width. A one-line label would make a
//   popover as wide as the longest paragraph, off the side of the screen.
// - VoiceOver hears what the ⓘ is about, not just "button".
// - a card's rows fill the card's width inside its padding, and an ⓘ on the
//   heading's line keeps the heading first.

import AppKit

var failures = 0
func expect(_ cond: Bool, _ name: String, file: StaticString = #file, line: UInt = #line) {
    if cond { print("  ok   \(name)") }
    else { print("  FAIL \(name)  (\(file):\(line))"); failures += 1 }
}

/// Every string in a view tree, for finding what a popover shows.
func texts(_ v: NSView) -> [String] {
    var out: [String] = []
    if let t = v as? NSTextField { out.append(t.stringValue) }
    for s in v.subviews { out += texts(s) }
    return out
}
func label(_ v: NSView) -> NSTextField? {
    if let t = v as? NSTextField { return t }
    for s in v.subviews { if let t = label(s) { return t } }
    return nil
}

@main struct CardViewTests {
    static func main() {
        _ = NSApplication.shared

        // --- the text is read on click ----------------------------------------
        var now = "Intuos connected"
        let b = InfoButton("Pressure levels", text: { now })
        now = "No tablet connected"
        b.toggle()
        let shown = b.popover.flatMap { $0.contentViewController?.view }.map(texts) ?? []
        expect(shown == ["No tablet connected"],
               "the ⓘ shows the text as it is when clicked (got \(shown))")

        // --- the popover wraps, at a fixed width -------------------------------
        let long = String(repeating: "A light touch goes further. ", count: 12)
        let w = InfoButton("Curve", long)
        let content = w.makeContent().view
        content.layoutSubtreeIfNeeded()
        let size = content.fittingSize
        expect(abs(size.width - (InfoButton.textWidth + 28)) < 1,
               "a long text keeps the popover \(InfoButton.textWidth + 28) wide (got \(size.width))")
        let lineHeight = NSFont.systemFont(ofSize: 12).boundingRectForFont.height
        expect(size.height > 24 + lineHeight * 3,
               "a long text wraps onto several lines (height \(size.height))")
        expect(label(content)?.isSelectable == true, "the popover's text can be selected and copied")

        // --- what VoiceOver says ------------------------------------------------
        expect(b.accessibilityLabel() == "More about Pressure levels", "VoiceOver: More about Pressure levels")
        expect(b.image != nil, "the ⓘ has its symbol (info.circle exists on macOS 12)")
        expect(b.title.isEmpty, "the ⓘ shows the symbol only, no text")

        // --- a card ------------------------------------------------------------
        let card = CardView("Fine tuning", width: 500)
        expect(card.heading.stringValue == "FINE TUNING", "the heading is uppercase, as on Android")
        expect(card.innerWidth == 472, "inside the padding a 500 card is 472 wide")
        let row = cardRow("Curve", [NSSlider()], info: InfoButton("Curve", "x"))
        card.addFull(row)
        card.setInfo(InfoButton("Fine tuning", "all three"))
        let first = card.body.arrangedSubviews.first as? NSStackView
        expect(first?.arrangedSubviews.first === card.heading, "with an ⓘ on its line the heading stays first")
        expect(first?.arrangedSubviews.last is InfoButton, "the heading's ⓘ is at the end of its line")
        expect(card.body.arrangedSubviews.count == 2, "setInfo replaces the heading, it does not add a second one")

        let host = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 300))
        host.addSubview(card)
        host.layoutSubtreeIfNeeded()
        expect(abs(row.frame.width - 472) < 1, "a row fills the card's inner width (got \(row.frame.width))")
        expect(row.arrangedSubviews.last is InfoButton, "a row's ⓘ is its last view, at the right edge")
        let ib = row.arrangedSubviews.last!
        let edge = ib.convert(ib.bounds, to: card).maxX
        expect(abs(edge - (500 - 14)) < 1, "the row's ⓘ ends at the card's right padding (got \(edge))")

        // --- a row without an ⓘ lines up with one that has it ---------------
        // Recording's first checkbox sat at the card's edge, 26 pt right of
        // the checkboxes under it that have an ⓘ.
        let card2 = CardView("Timelapse", width: 500)
        let c1 = NSButton(checkboxWithTitle: "", target: nil, action: nil)
        let c2 = NSButton(checkboxWithTitle: "", target: nil, action: nil)
        card2.addFull(cardRow("Record", [c1], infoSpace: true))
        card2.addFull(cardRow("Every stroke", [c2], info: InfoButton("Every stroke", "x")))
        let host2 = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 300))
        host2.addSubview(card2)
        host2.layoutSubtreeIfNeeded()
        let x1 = c1.convert(c1.bounds, to: card2).maxX, x2 = c2.convert(c2.bounds, to: card2).maxX
        expect(abs(x1 - x2) < 1, "with infoSpace a control lines up with the one beside an ⓘ (\(x1) vs \(x2))")

        print(failures == 0 ? "CardViews: all ok" : "CardViews: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
