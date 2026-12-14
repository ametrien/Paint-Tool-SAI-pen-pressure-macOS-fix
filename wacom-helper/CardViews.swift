// CardViews.swift: the pieces the tabs are built from since they were made to
// look like Pen for Android: a card with a small uppercase heading, rows
// with the name on the left and the control on the right, and an ⓘ button
// that keeps an explanation out of sight until it is asked for.
//
// Why: every tab had grey sentences under its controls, and together they
// made the window read like a manual. The text is still all there, one click
// away, in the popover.
//
// Apart from the window code so tests/CardViewTests.swift can build them
// without the rest of the app.

import AppKit

/// The round ⓘ next to a setting. A click opens a popover with the text;
/// a second click, or a click anywhere else, closes it.
final class InfoButton: NSButton {
    /// Asked on every click, so a text that changes (what the tablet reports)
    /// is current when it is read, not when the button was made.
    var text: () -> String
    /// The setting it explains, for VoiceOver: "More about Pen feel".
    let topic: String
    private(set) var popover: NSPopover?
    /// Wide enough for two or three short lines, narrow enough to read.
    static let textWidth: CGFloat = 260

    init(_ topic: String, text: @escaping () -> String) {
        self.text = text
        self.topic = topic
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        imagePosition = .imageOnly
        title = ""
        image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: L("More about %@", topic))
        // Not .labelColor: it should read as a quiet helper, not a control
        // as strong as the popup next to it.
        contentTintColor = .secondaryLabelColor
        target = self
        action = #selector(toggle)
        setAccessibilityLabel(L("More about %@", topic))
        toolTip = L("More about %@", topic)
        setContentHuggingPriority(.required, for: .horizontal)
        widthAnchor.constraint(equalToConstant: 18).isActive = true
        heightAnchor.constraint(equalToConstant: 18).isActive = true
    }
    convenience init(_ topic: String, _ fixed: String) { self.init(topic, text: { fixed }) }
    required init?(coder: NSCoder) { fatalError("not used") }   // en-only

    /// The popover's content: the text as it is now, wrapped at textWidth.
    func makeContent() -> NSViewController {
        let label = NSTextField(wrappingLabelWithString: text())
        label.font = .systemFont(ofSize: 12)
        label.preferredMaxLayoutWidth = Self.textWidth
        label.isSelectable = true
        label.translatesAutoresizingMaskIntoConstraints = false
        let box = NSView()
        box.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
            label.widthAnchor.constraint(equalToConstant: Self.textWidth),
        ])
        let vc = NSViewController()
        vc.view = box
        return vc
    }

    @objc func toggle() {
        if let p = popover, p.isShown { p.performClose(nil); return }
        let p = NSPopover()
        p.behavior = .transient
        p.contentViewController = makeContent()
        popover = p
        // Offscreen (tests, or a window not on screen yet) there is nothing to
        // point at; the content is still made, so it can be checked.
        guard window != nil else { return }
        p.show(relativeTo: bounds, of: self, preferredEdge: .maxY)
    }
}

/// A rounded card with a small uppercase heading, like a card on the Android
/// screen. Add the rows to `body`.
final class CardView: NSView {
    let body = NSStackView()
    let heading = NSTextField(labelWithString: "")
    let width: CGFloat

    init(_ title: String, width: CGFloat) {
        self.width = width
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        heading.stringValue = title.uppercased()
        heading.font = .systemFont(ofSize: 10, weight: .semibold)
        heading.textColor = .secondaryLabelColor
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 8
        body.translatesAutoresizingMaskIntoConstraints = false
        body.addArrangedSubview(heading)
        body.setCustomSpacing(10, after: heading)
        addSubview(body)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: width),
            body.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            body.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            body.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            body.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
        ])
    }
    required init?(coder: NSCoder) { fatalError("not used") }   // en-only

    /// The width inside the padding, for rows that should fill the card.
    var innerWidth: CGFloat { width - 28 }

    /// Adds a view stretched to the card's inner width.
    func addFull(_ v: NSView) {
        body.addArrangedSubview(v)
        v.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
    }

    /// An ⓘ on the heading's line, at the card's right edge, for a card whose
    /// rows are explained together better than one by one.
    func setInfo(_ info: InfoButton) {
        let i = body.arrangedSubviews.firstIndex(of: heading) ?? 0
        body.removeArrangedSubview(heading)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [heading, spacer, info])
        row.orientation = .horizontal
        row.alignment = .centerY
        body.insertArrangedSubview(row, at: i)
        body.setCustomSpacing(10, after: row)
        row.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
    }

    /// A thin line between two rows, as between the rows on Android.
    func addDivider() {
        let line = NSBox()
        line.boxType = .separator
        addFull(line)
    }

    override func draw(_ dirtyRect: NSRect) {
        cardFill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
    }
}

/// The card colour, resolved at draw time so it follows light and dark mode.
/// The same as a Statistics tile, so the tabs look like one app.
var cardFill: NSColor { NSColor.labelColor.withAlphaComponent(0.06) }

/// One row of a card: the setting's name on the left, then its controls,
/// pushed to the right, then the ⓘ if there is one. `titleWidth` lines the
/// controls of several rows up in one column. `infoSpace` keeps the ⓘ's room
/// empty in a row without one, so its control lines up with the rows that
/// have one instead of sitting at the card's edge.
func cardRow(_ title: String, _ controls: [NSView], info: InfoButton? = nil,
             titleWidth: CGFloat? = nil, infoSpace: Bool = false) -> NSStackView {
    let row = NSStackView()
    row.orientation = .horizontal
    row.alignment = .centerY
    row.spacing = 8
    let name = NSTextField(labelWithString: title)
    name.font = .systemFont(ofSize: 13)
    if let w = titleWidth { name.widthAnchor.constraint(equalToConstant: w).isActive = true }
    row.addArrangedSubview(name)
    if titleWidth == nil {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        row.addArrangedSubview(spacer)
    }
    controls.forEach { row.addArrangedSubview($0) }
    if titleWidth != nil {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        row.addArrangedSubview(spacer)
    }
    if let i = info {
        row.addArrangedSubview(i)
    } else if infoSpace {
        let gap = NSView()
        gap.translatesAutoresizingMaskIntoConstraints = false
        gap.widthAnchor.constraint(equalToConstant: 18).isActive = true
        row.addArrangedSubview(gap)
    }
    return row
}
