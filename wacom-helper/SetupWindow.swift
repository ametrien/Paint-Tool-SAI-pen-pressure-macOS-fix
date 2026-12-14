// SetupWindow.swift — building the window and deciding what it shows.
//
// Moved out of main.swift unchanged. buildWindow() makes the Setup, Pen and
// Advanced tabs and collects the rest (Keys, Recording, Videos, each built in
// its own file); applyLayout() then hides what the current state does not need
// and sizes the window to the tab on screen.
//
// The controls it creates are stored properties of the class in main.swift.

import AppKit
import Foundation

extension SetupController {

    func buildWindow() {
        // NOTE: assigns the PROPERTY, not a local — applyLayout() needs it later
        // to measure fittingSize. A `let content = …` here shadows the property
        // and leaves self.content nil.
        content = NSStackView()
        content.orientation = .vertical; content.alignment = .leading; content.spacing = 10
        content.edgeInsets = NSEdgeInsets(top: 18, left: 24, bottom: 18, right: 24)
        content.translatesAutoresizingMaskIntoConstraints = false
        // Setup looks like Pen for Android's screen: the app's name, one
        // status line, the big button, then cards. What used to be footers
        // under the buttons is behind ⓘ buttons (CardViews.swift).
        let icon = NSImageView(image: NSApp.applicationIconImage ?? NSImage())
        icon.widthAnchor.constraint(equalToConstant: 40).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 40).isActive = true
        let name = lbl("Pen", 20, bold: true)
        let head = NSStackView(views: [icon, name])
        head.orientation = .horizontal; head.alignment = .centerY; head.spacing = 10
        content.addArrangedSubview(head)
        subtitle = lbl(L("Let's get everything ready."), 13)
        subtitle.lineBreakMode = .byWordWrapping
        subtitle.preferredMaxLayoutWidth = rowWidth
        content.addArrangedSubview(subtitle)
        content.setCustomSpacing(14, after: subtitle)

        // The checklist, in its own card. Built here, placed under the big
        // button further down.
        stepsCard = CardView(L("Setup"), width: rowWidth)
        for (i, r) in reqs.enumerated() {
            let row = NSStackView(); row.orientation = .horizontal; row.alignment = .centerY; row.spacing = 10
            let status = lbl("…", 13, bold: true)
            status.widthAnchor.constraint(equalToConstant: 18).isActive = true
            statusFields.append(status)
            let col = NSStackView(); col.orientation = .vertical; col.alignment = .leading; col.spacing = 1
            col.addArrangedSubview(lbl(r.title, 12, bold: true))
            let detail = lbl(r.detail, 11, color: .secondaryLabelColor)
            detail.lineBreakMode = .byTruncatingMiddle
            detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            detailFields.append(detail)
            col.addArrangedSubview(detail)
            col.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let btn = NSButton(title: r.fixTitle, target: self, action: #selector(fixTapped(_:)))
            btn.tag = i; btn.bezelStyle = .rounded; btn.controlSize = .small
            btn.setContentHuggingPriority(.required, for: .horizontal)
            fixButtons.append(btn)
            let spacer = NSView()
            spacer.widthAnchor.constraint(greaterThanOrEqualToConstant: 8).isActive = true
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            row.addArrangedSubview(status); row.addArrangedSubview(col); row.addArrangedSubview(spacer)
            // "Show ▸" sits before the main action so the primary button stays
            // in the same column down the whole checklist.
            if r.extraTitle != nil {
                let extra = NSButton(title: r.extraTitle!, target: self, action: #selector(extraTapped(_:)))
                extra.tag = i; extra.bezelStyle = .rounded; extra.controlSize = .small
                extra.setContentHuggingPriority(.required, for: .horizontal)
                extraButtons.append(extra)
                row.addArrangedSubview(extra)
            } else {
                extraButtons.append(nil)
            }
            row.addArrangedSubview(btn)
            if let text = r.info { row.addArrangedSubview(InfoButton(r.title, text)) }
            rowViews.append(row)
            stepsCard.addFull(row)
        }

        // --- automatic setup: the one button that does the whole checklist ----
        autoBtn = NSButton(title: L("Set up everything automatically"), target: self, action: #selector(autoSetup))
        autoBtn.bezelStyle = .rounded; autoBtn.controlSize = .large
        autoBtn.widthAnchor.constraint(equalToConstant: rowWidth).isActive = true
        content.addArrangedSubview(autoBtn)

        // Live Wine download progress, piped from install-wine.sh's curl.
        wineRow = NSStackView(); wineRow.orientation = .horizontal
        wineRow.alignment = .centerY; wineRow.spacing = 10
        wineBar = PressureBar()
        wineBar.widthAnchor.constraint(equalToConstant: 200).isActive = true
        wineBar.heightAnchor.constraint(equalToConstant: 12).isActive = true
        wineLabel = lbl("", 11, color: .secondaryLabelColor)
        wineRow.addArrangedSubview(wineBar); wineRow.addArrangedSubview(wineLabel)
        wineRow.isHidden = true
        content.addArrangedSubview(wineRow)

        // --- primary action ---------------------------------------------------
        launchBtn = NSButton(title: L("Launch SAI with Pressure"), target: self, action: #selector(launchTapped))
        launchBtn.bezelStyle = .rounded; launchBtn.keyEquivalent = "\r"; launchBtn.controlSize = .large
        launchBtn.widthAnchor.constraint(equalToConstant: rowWidth).isActive = true
        content.addArrangedSubview(launchBtn)
        content.setCustomSpacing(14, after: launchBtn)
        content.addArrangedSubview(stepsCard)

        // --- while SAI is open: Wake and Auto-wake, one card --------------------
        wakeCard = CardView(L("While SAI is open"), width: rowWidth)
        let wakeBtn = NSButton(title: L("Wake SAI"), target: self, action: #selector(wakeSAI))
        wakeBtn.bezelStyle = .rounded; wakeBtn.controlSize = .small
        wakeCard.addFull(cardRow(L("SAI stopped taking the pen"), [wakeBtn],
            info: InfoButton(L("Wake SAI"),
                L("Brings SAI back when its window does not react to the pen, usually after switching apps.\n\n"
                + "Also from the pen icon in the menu bar, the Dock icon's menu, or ⌃⌥⌘Space."))))
        wakeCard.addDivider()
        autoWakeCheck = NSButton(checkboxWithTitle: "", target: self,
                                 action: #selector(autoWakeCheckToggled))
        autoWakeCheck.setAccessibilityLabel(L("Wake SAI by itself"))
        wakeCard.addFull(cardRow(L("Wake SAI by itself"), [autoWakeCheck],
            info: InfoButton(L("Auto-wake"),
                L("Wakes SAI for you when you come back to it from another app, "
                + "or when a click on it does nothing."))))
        // advancedBtn goes in the tools row further down, with the other things
        // that are about the app rather than about SAI running right now.
        advancedBtn = NSButton(title: L("Show all steps ⌄"), target: self, action: #selector(toggleAdvanced))
        advancedBtn.bezelStyle = .rounded; advancedBtn.controlSize = .small
        content.addArrangedSubview(wakeCard)

        testHint = lbl(L("Press your pen on the tablet. Both bars should move."), 10, color: .secondaryLabelColor)
        testHint.preferredMaxLayoutWidth = rowWidth
        testHint.isHidden = true
        barRow = NSStackView(); barRow.orientation = .horizontal; barRow.alignment = .centerY; barRow.spacing = 10
        pressureBar = PressureBar()
        pressureBar.widthAnchor.constraint(equalToConstant: 240).isActive = true
        pressureBar.heightAnchor.constraint(equalToConstant: 12).isActive = true
        // Show the RAW value and the scale, not just a percent — the whole point
        // of issue #21 is how many distinct levels actually arrive, and a
        // percentage hides that completely.
        pressureLabel = lbl("0 / \(PressureCore.maxPressure)", 11, bold: true)
        pressureLabel.widthAnchor.constraint(equalToConstant: 150).isActive = true
        barRow.addArrangedSubview(pressureBar); barRow.addArrangedSubview(pressureLabel)
        barRow.isHidden = true


        // --- pressure resolution, in Settings ---------------------------------
        // Auto follows the tablet's own HID report; the explicit choices are an
        // override for people who want to experiment. Above the tablet's real
        // count you get noise, not detail, so the UI says so.
        // The Pen tab is three cards, as on Pen for Android: what the
        // pen sends, the fine tuning, and the test. The explanations that
        // used to sit under each control in grey are behind ⓘ buttons
        // (CardViews.swift), so the tab shows settings, not paragraphs.
        pressurePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        settingsTab = NSStackView()
        settingsTab.orientation = .vertical; settingsTab.alignment = .leading; settingsTab.spacing = 12
        settingsTab.edgeInsets = NSEdgeInsets(top: 18, left: 24, bottom: 18, right: 24)
        settingsTab.addArrangedSubview(lbl("Pen", 18, bold: true))
        // Defended explicitly: a stack short of room compresses by this
        // priority, and the default let real controls collapse silently.
        defer {
            settingsTab.arrangedSubviews.forEach {
                if !($0 is PenScratchView) {
                    $0.setContentCompressionResistancePriority(.required, for: .vertical)
                }
            }
        }

        pressurePopup.controlSize = .small
        pressurePopup.target = self
        pressurePopup.action = #selector(pressureChoiceChanged)
        pressurePopup.addItem(withTitle: L("Auto"))
        for v in PressureCore.pressureChoices { pressurePopup.addItem(withTitle: "\(v + 1)") }
        // Which tablet and why this number, as refreshPressureUI() words it,
        // read when the ⓘ is clicked. On the tab itself it shows only when
        // something is wrong (no tablet), see refreshPressureUI().
        pressureInfo = lbl("", 11, color: .secondaryLabelColor)
        pressureInfo.lineBreakMode = .byWordWrapping
        pressureInfo.usesSingleLineMode = false
        pressureInfo.isHidden = true
        let pressureCard = CardView(L("Pressure"), width: rowWidth)
        pressureCard.addFull(cardRow(L("Pressure levels"), [pressurePopup],
            info: InfoButton(L("Pressure levels"), text: { [weak self] in
                let now = (self?.pressureInfo.stringValue ?? "")
                    .replacingOccurrences(of: "⚠️ ", with: "")
                return (now.isEmpty ? "" : now + ".\n\n")
                    + L("Auto uses what the tablet reports. A number above the tablet's own adds noise, not detail.")
            })))
        pressureInfo.preferredMaxLayoutWidth = pressureCard.innerWidth
        pressureCard.body.addArrangedSubview(pressureInfo)

        // Pen feel: applied on our side before the value is sent, so it needs no
        // agreement with the DLL and no SAI restart. Stacks with the Wacom
        // driver's own curve and SAI's per-brush Min Size — hence Normal default.
        feelPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        feelPopup.controlSize = .small
        feelPopup.target = self; feelPopup.action = #selector(feelChanged)
        penProfiles = savedPenProfiles()
        selectedProfile = nil
        if let m = PenFeelCore.matchName(currentFeel(), profiles: penProfiles),
           penProfiles.contains(where: { $0.name == m }) { selectedProfile = m }
        pressureCard.addDivider()
        pressureCard.addFull(cardRow(L("Pen feel"), [feelPopup],
            info: InfoButton(L("Pen feel"),
                L("How the pen responds. A change applies right away, without restarting SAI.\n\n"
                + "The sliders under Fine tuning are this same setting, in detail."))))
        settingsTab.addArrangedSubview(pressureCard)

        // --- one-button recovery, in Settings ---------------------------------
        // The whole point: a single obvious action that rebuilds everything, for
        // when the prefix is broken and you don't want to reason about which
        // half is at fault.
        // One quiet row for everything that is about the app rather than about
        // drawing: three rows of identical grey buttons made Uninstall look as
        // ordinary as Wake, and nothing said which buttons belonged together.
        // Recessed bezels only show on hover, so this row reads as secondary
        // next to Launch.
        scratchRow = NSStackView(); scratchRow.orientation = .horizontal
        scratchRow.alignment = .centerY; scratchRow.spacing = 4
        advancedBtn.bezelStyle = .recessed
        scratchRow.addArrangedSubview(advancedBtn)
        // Visible, not in the menu, and outside Developer mode on purpose: the
        // person who needs it is the one reporting a fault, and in #29
        // everything worth pasting was behind a switch they had no reason to find.
        let reportBtn = NSButton(title: L("Copy problem report"), target: self, action: #selector(copyProblemReport))
        reportBtn.bezelStyle = .recessed; reportBtn.controlSize = .small
        scratchRow.addArrangedSubview(reportBtn)
        setupReportBtn = reportBtn
        // Update is routine (SAI Ver.2 is a rolling preview); Reset and
        // Uninstall are not, and sit under a separator so they are never the
        // thing a stray click lands on.
        let more = NSPopUpButton(frame: .zero, pullsDown: true)
        more.bezelStyle = .recessed; more.controlSize = .small
        more.addItem(withTitle: L("More"))             // a pull-down's title is item 0
        func item(_ t: String, _ sel: Selector, _ tip: String) {
            let i = NSMenuItem(title: t, action: sel, keyEquivalent: "")
            i.target = self; i.toolTip = tip
            more.menu?.addItem(i)
        }
        item(L("Show app in Finder"), #selector(revealThisApp),
             L("Open the folder this app is in, with the app selected."))
        item(L("Show SAI folder"), #selector(openSAIInWine),
             L("Open the copy of SAI that runs, inside Wine."))
        item(L("Brushes & textures folder"), #selector(openBrushesFolder),
             L("Open SAI's settings folder, where brush packs and presets go."))
        item(L("Update SAI…"), #selector(updateSAITapped),
             L("Point at a newer SAI folder. Keeps your licence, brushes and preferences."))
        more.menu?.addItem(.separator())
        item(L("Reset everything & reinstall…"), #selector(installFromScratch), L("Keeps your SAI folder and licence."))
        item(L("Uninstall…"), #selector(uninstallEverything), L("Keeps your SAI folder and licence."))
        scratchRow.addArrangedSubview(more)
        // NOT appended to rowViews — that array is index-locked to `reqs` and an
        // extra entry would desync applyLayout()'s loop. It's Settings-only.
        // The footers that were here (how to wake, where SAI runs from, the
        // SYSTEMAX notice) are in the Wake ⓘ and the ⓘ by the version.

        // --- the Advanced tab ---------------------------------------------------
        // Cards, as on the other tabs: General, Display, Wine, and Developer,
        // which only shows in Developer mode. The grey lines and tooltips that
        // explained each control are behind ⓘ buttons (CardViews.swift).
        devSection = NSStackView(); devSection.orientation = .vertical
        devSection.alignment = .leading; devSection.spacing = 12
        devSection.addArrangedSubview(lbl(L("Advanced"), 18, bold: true))

        let general = CardView(L("General"), width: rowWidth)
        // Language first: someone who cannot read the window looks for it at
        // the top. Its Japanese name says "Language" in English too, for the
        // person who got Japanese without asking for it. "Pen's", because the
        // Display card has a Language row of its own, for SAI's menus.
        languagePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        languagePopup.controlSize = .small
        for c in AppLanguage.allCases { languagePopup.addItem(withTitle: languageMenuTitle(c)) }
        languagePopup.selectItem(at: AppLanguage.allCases.firstIndex(of: Localize.choice) ?? 0)
        languagePopup.target = self; languagePopup.action = #selector(languageChosen)
        languagePopup.setAccessibilityLabel(L("Pen's language"))
        general.addFull(cardRow(L("Pen's language"), [languagePopup],
            info: InfoButton(L("Pen's language"),
                L("Same as the Mac: Japanese when Japanese comes before English in the Mac's languages "
                + "(System Settings › General › Language & Region), English otherwise.\n\n"
                + "A change applies after Pen restarts."))))
        general.addDivider()
        // Updates live here rather than behind developer mode: this is a setting
        // people actually want, and the tab is called Advanced for that reason.
        autoUpdateCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(autoUpdateToggled))
        autoUpdateCheck.setAccessibilityLabel(L("Install updates automatically"))
        autoUpdateCheck.state = autoUpdateEnabled() ? .on : .off
        general.addFull(cardRow(L("Install updates automatically"), [autoUpdateCheck], infoSpace: true))
        general.addDivider()
        // Shown without Developer mode: adding a brush pack is an everyday thing.
        // The steps are in the README; the button saves finding the folder.
        let brushBtn = NSButton(title: L("Open ▸"), target: self, action: #selector(openBrushesFolder))
        brushBtn.bezelStyle = .rounded; brushBtn.controlSize = .small
        brushBtn.setAccessibilityLabel(L("Open the brushes and textures folder"))
        general.addFull(cardRow(L("Brushes and textures"), [brushBtn],
            info: InfoButton(L("Brushes and textures"),
                L("Opens SAI's settings folder. Copy brush packs into the folders of the same name, "
                + "with SAI closed.\n\nSettings from a PC go here the same way."))))
        general.addDivider()
        devCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleDevCheck))
        devCheck.setAccessibilityLabel(L("Developer mode"))
        general.addFull(cardRow(L("Developer mode"), [devCheck],
            info: InfoButton(L("Developer mode"),
                L("Shows folders, logs and tools for tracking down a problem, in a card below."))))
        devSection.addArrangedSubview(general)

        // Here and not on its own tab: a test for issue #39, not a release feature yet.
        // Shown without Developer mode too: the person with blurry text is not
        // the person digging through logs.
        devSection.addArrangedSubview(buildDisplaySection())
        devSection.addArrangedSubview(buildWineSection())

        devCard = CardView(L("Developer"), width: rowWidth)
        devCard.setInfo(InfoButton(L("Developer"),
            L("Record session: press it, reproduce the problem, then press Stop.\n\n"
            + "Health check, Diagnostics and Copy problem report copy what they find to the clipboard.\n\n"
            + "The box at the bottom follows the wake log.")))
        // A choice a person makes, not a diagnostic, but it only matters to
        // someone copying reports, and they are here.
        redactCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(redactToggled))
        redactCheck.setAccessibilityLabel(L("Hide my user name in copied reports"))
        redactCheck.state = reportRedactEnabled() ? .on : .off
        devCard.addFull(cardRow(L("Hide my user name in reports"), [redactCheck],
            info: InfoButton(L("Hide my user name"),
                L("Paths become ~/… instead of /Users/you/… . Turn it off only if a full path is the problem."))))
        devCard.addDivider()
        func buttons(_ items: [(String, Selector)]) -> [NSButton] {
            items.map { (t, s) in
                let b = NSButton(title: t, target: self, action: s)
                b.bezelStyle = .rounded; b.controlSize = .small
                return b
            }
        }
        // Folders first: "where did my SAI actually go?" is the question the
        // whole copy-into-the-prefix model raises, so answer it with a button.
        devCard.addFull(cardRow(L("Folders"), buttons([(L("SAI in Wine ▸"), #selector(openSAIInWine)),
                                                    (L("License ▸"), #selector(revealLicense)),
                                                    (L("Wine prefix ▸"), #selector(openWinePrefix)),
                                                    (L("App data ▸"), #selector(openAppSupport))])))
        devCard.addFull(cardRow(L("Logs"), buttons([(L("Diagnostics"), #selector(copyDiagnostics)),
                                                 (L("Helper log"), #selector(openHelperLog)),
                                                 (L("Wake log"), #selector(openWakeLog)),
                                                 (L("DLL log"), #selector(openDLLLog))])))
        recBtn = NSButton(title: L("● Record session"), target: self, action: #selector(toggleRecord))
        recBtn.bezelStyle = .rounded; recBtn.controlSize = .small
        let hc = NSButton(title: L("Health check"), target: self, action: #selector(healthCheckTapped))
        hc.bezelStyle = .rounded; hc.controlSize = .small
        // The same button as on Setup. Duplicated deliberately: this is where
        // someone already digging through logs expects to find it.
        let devReportBtn = NSButton(title: L("Copy problem report"), target: self, action: #selector(copyProblemReport))
        devReportBtn.bezelStyle = .rounded; devReportBtn.controlSize = .small
        devCard.addFull(cardRow(L("Tools"), [recBtn, hc, devReportBtn]))
        devSection.addArrangedSubview(devCard)

        // Ko-fi, in its own card at the very bottom of the tab, below Developer
        // when that shows: for everyone, but not among the settings.
        let supportCard = CardView(L("Other"), width: rowWidth)
        let kofiBtn = NSButton(title: "Ko-fi ♥", target: self, action: #selector(openKofi))
        kofiBtn.bezelStyle = .rounded; kofiBtn.controlSize = .small
        kofiBtn.toolTip = kofiURL
        kofiBtn.setAccessibilityLabel(L("Support ametrien on Ko-fi"))
        supportCard.addFull(cardRow(L("Support ametrien"), [kofiBtn],
            info: InfoButton(L("Support ametrien"),
                L("This app is free. If it helps you, you can buy me a matcha on Ko-fi."))))
        devSection.addArrangedSubview(supportCard)

        // Pen feel, precisely: the dropdown picks five presets, these expose
        // the three knobs of the feel (PressureCore.feel) with a live plot of
        // all three together. Press the pen while the test is running and the
        // dot tracks the mapping, which beats reasoning about a number.
        let tuneCard = CardView(L("Fine tuning"), width: rowWidth)
        // One ⓘ for the three knobs, on the heading's line: three ⓘ in a row
        // could not reach the card's right edge past the plot, and the
        // three are easier to understand side by side anyway.
        tuneCard.setInfo(InfoButton(L("Fine tuning"),
            L("Curve: 1.00 is what the tablet reports. Lower, a light touch goes further. "
            + "Higher, you press harder for the same line. 0, no pressure at all.\n\n"
            + "Light touch: pressure below this is ignored, so a line does not start with a thin hair.\n\n"
            + "Full width at: from this much force on, the line is at full width, "
            + "so you do not have to press all the way.\n\n"
            + "The square shows the result: how hard you press, across, and what SAI gets, up.")))
        // Columns sized for the longest value, "0.00 (no pressure)" (about
        // 95 pt in 11 pt): name, slider and value add up to 350, the plot is
        // 84, and the card's 472 leaves the gap between them.
        func feelRow(_ title: String, _ min: Double, _ max: Double,
                     _ sel: Selector) -> (NSStackView, NSSlider, NSTextField) {
            let s = NSSlider(value: min, minValue: min, maxValue: max, target: self, action: sel)
            s.controlSize = .small
            s.widthAnchor.constraint(equalToConstant: 130).isActive = true
            let l = lbl("", 11)
            l.widthAnchor.constraint(equalToConstant: 104).isActive = true
            let row = cardRow(title, [s, l], titleWidth: 100)
            return (row, s, l)
        }
        let (gRow, gs, gl) = feelRow(L("Curve"), 0.0, 2.50, #selector(gammaSliderMoved))
        gammaSlider = gs; gammaLabel = gl
        gammaSlider.doubleValue = PressureCore.pressureGamma
        let fl: NSStackView, fa: NSStackView
        (fl, floorSlider, floorLabel) = feelRow(L("Light touch"), 0.0, 0.30, #selector(feelSliderMoved))
        (fa, fullAtSlider, fullAtLabel) = feelRow(L("Full width at"), 0.50, 1.0, #selector(feelSliderMoved))
        let knobs = NSStackView(views: [gRow, fl, fa])
        knobs.orientation = .vertical; knobs.alignment = .leading; knobs.spacing = 8
        curveView = GammaCurveView()
        curveView.widthAnchor.constraint(equalToConstant: 84).isActive = true
        curveView.heightAnchor.constraint(equalToConstant: 84).isActive = true
        curveView.setAccessibilityLabel(L("Pen feel curve"))
        let tuneRow = NSStackView(views: [knobs, NSView(), curveView])
        tuneRow.orientation = .horizontal; tuneRow.alignment = .centerY; tuneRow.spacing = 12
        tuneCard.addFull(tuneRow)
        settingsTab.addArrangedSubview(tuneCard)

        // TWO bars, one button. The question is never "what is being sent" or
        // "what is being received" on its own — it is whether the second bar
        // follows the first, and only one stroke seen in both places answers
        // it. In #29 the top bar moved perfectly and the bottom one would have
        // sat at zero, which is the entire report in one glance.
        let testCard = CardView(L("Test"), width: rowWidth)
        testBtn = NSButton(title: L("Test pen"), target: self, action: #selector(testTapped))
        testBtn.bezelStyle = .rounded; testBtn.controlSize = .small
        testCard.addFull(cardRow(L("From the pen to SAI"), [testBtn],
            info: InfoButton(L("Test pen"),
                L("Press Test pen and draw on the tablet. The first bar is what this app sends, "
                + "the second what SAI receives. If the second stays empty while the first moves, "
                + "a line under the bars says why."))))
        sentCaption = lbl(L("sending"), 9, color: .tertiaryLabelColor)
        sentCaption.isHidden = true
        testCard.body.addArrangedSubview(sentCaption)
        testCard.body.addArrangedSubview(barRow)
        recvCaption = lbl(L("receiving"), 9, color: .tertiaryLabelColor)
        recvCaption.isHidden = true
        testCard.body.addArrangedSubview(recvCaption)
        recvRow = NSStackView(); recvRow.orientation = .horizontal
        recvRow.alignment = .centerY; recvRow.spacing = 10
        recvBar = PressureBar()
        recvBar.widthAnchor.constraint(equalToConstant: 240).isActive = true
        recvBar.heightAnchor.constraint(equalToConstant: 12).isActive = true
        recvLabel = lbl("", 11, bold: true)
        recvLabel.widthAnchor.constraint(equalToConstant: 150).isActive = true
        recvRow.addArrangedSubview(recvBar); recvRow.addArrangedSubview(recvLabel)
        recvRow.isHidden = true
        testCard.body.addArrangedSubview(recvRow)
        testHint.preferredMaxLayoutWidth = testCard.innerWidth
        testCard.body.addArrangedSubview(testHint)
        probeHint = lbl("", 10, color: .secondaryLabelColor)
        probeHint.preferredMaxLayoutWidth = testCard.innerWidth
        probeHint.isHidden = true
        testCard.body.addArrangedSubview(probeHint)
        settingsTab.addArrangedSubview(testCard)

        // The scratch pad is NOT here on purpose. It repeatedly cost the pen
        // settings their place on this tab — most recently by absorbing the
        // stack's layout in a way that pushed them out — and the settings
        // matter more than a nice-to-have preview of the pen feel. The
        // PenScratchView class is kept because it works and may find a better
        // home (its own tab, or a sheet), but nothing on this tab uses it.

        // No Clear button: strokes fade on their own, so the pad is always ready.
        // Live console: the tail of the wake log, so you can watch auto-wake and
        // setup decisions without leaving the window.
        consoleScroll = NSScrollView()
        consoleScroll.hasVerticalScroller = true
        consoleScroll.borderType = .bezelBorder
        consoleScroll.widthAnchor.constraint(equalToConstant: devCard.innerWidth).isActive = true
        consoleScroll.heightAnchor.constraint(equalToConstant: 130).isActive = true
        console = NSTextView()
        console.isEditable = false
        console.font = .monospacedSystemFont(ofSize: 9, weight: .regular)
        console.autoresizingMask = [.width]
        consoleScroll.documentView = console
        devCard.body.addArrangedSubview(consoleScroll)
        // Deliberately NOT added to `content` any more — it lives in its own tab.
        devSection.edgeInsets = NSEdgeInsets(top: 18, left: 24, bottom: 18, right: 24)

        // --- version + update check ------------------------------------------
        let verRow = NSStackView(); verRow.orientation = .horizontal; verRow.alignment = .centerY; verRow.spacing = 8
        versionLabel = lbl(L("Version %@", currentVersion()), 10, color: .tertiaryLabelColor)
        updateLabel = lbl("", 10, color: .secondaryLabelColor)
        // if the label ever gets long again, truncate it with "…" instead of
        // stretching the row / squeezing the button off the window
        updateLabel.lineBreakMode = .byTruncatingTail
        updateLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // Two buttons, because they answer different questions: "install it"
        // and "what is it". One button that did both meant the only way to
        // update was to go and read a web page first.
        notesBtn = NSButton(title: L("What's new"), target: self, action: #selector(openReleasePage))
        notesBtn.bezelStyle = .rounded; notesBtn.controlSize = .small; notesBtn.isHidden = true
        updateBtn = NSButton(title: L("Update now"), target: self, action: #selector(updateNowTapped))
        updateBtn.bezelStyle = .rounded
        updateBtn.controlSize = .small
        updateBtn.isHidden = true
        verRow.addArrangedSubview(versionLabel)
        verRow.addArrangedSubview(updateLabel)
        verRow.addArrangedSubview(notesBtn)
        verRow.addArrangedSubview(updateBtn)
        verRow.addArrangedSubview(InfoButton("Pen", text: {
            L("SAI runs from a copy in %@. "
            + "The folder you chose is only needed to install it again.\n\n"
            + "PaintTool SAI is by SYSTEMAX. This app is not made by them: "
            + "bring your own licence (systemax.jp).", (appPrefix as NSString).abbreviatingWithTildeInPath)
        }))
        content.addArrangedSubview(verRow)

        // Reset and Uninstall are installation actions, so they live on Setup
        // with Launch and Wake — not on Pen, which is about how the pen behaves.
        // Inserted after the secondary action row rather than appended, which
        // would strand them below the footers and the version line.
        if let after = content.arrangedSubviews.firstIndex(of: wakeCard) {
            content.insertArrangedSubview(scratchRow, at: after + 1)
        } else {
            content.addArrangedSubview(scratchRow)
        }
        content.setCustomSpacing(16, after: wakeCard)

        buildRecordingTab()

        // Three tabs rather than one column. Setup, recording and developer
        // tools are unrelated concerns, and stacking them meant scrolling past
        // all of them to reach any one.
        tabView = NSTabView()
        tabView.translatesAutoresizingMaskIntoConstraints = false
        // Recording is about what is happening now; Timelapses is what has
        // accumulated. Keeping them apart matters because the recording status
        // line is the most important text in the window and should not have to
        // compete with a scrolling list.
        // The identifier stays English: tabViewDidSelect and friends
        // (main.swift) know the tabs by it. Only the title is translated.
        for (id, title, view) in [("Setup", L("Setup"), content!),            // en-only: identifiers
                                  ("Pen", "Pen", settingsTab!),               // en-only
                                  // Its own tab, not a corner of Pen or Advanced:
                                  // it is where people look when Alt does nothing.
                                  ("Keys", L("Keys"), buildKeysTab()),        // en-only
                                  ("Recording", L("Recording"), recordingTab!),   // en-only
                                  ("Videos", L("Videos"), buildLibraryTab()),     // en-only
                                  ("Statistics", L("Statistics"), buildStatsTab()), // en-only
                                  ("Advanced", L("Advanced"), devSection!)] {     // en-only
            // NSTabViewItem positions its view (now the scroll view from
            // tabScroll) with the autoresizing mask, not constraints. Leaving translatesAutoresizingMaskIntoConstraints
            // false gave every tab a zero-sized stack: the controls were all
            // there and unhidden, but laid out at (0,0,0,0). The only thing
            // that showed was the scratch pad, which has explicit size
            // constraints — and with a zero-bounds parent, nothing clipped it,
            // so it drew over the whole window.
            // The tab item holds a scroll view, and the scroll view the stack
            // (tabScroll below), so a tab taller than the screen scrolls.
            let item = NSTabViewItem(identifier: id)
            item.label = title
            item.view = tabScroll(view)
            tabView.addTabViewItem(item)
        }

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: rowWidth + 48, height: 400),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Pen"
        window.contentView = tabView
        // Delegate assigned only now: addTabViewItem() above selects a tab
        // synchronously, and reacting to that before the window exists is what
        // crashed on launch.
        tabView.delegate = self
        window.isReleasedWhenClosed = false
        if let src = ProcessInfo.processInfo.environment["SAIPP_TEST_UPDATE"] {
            let r = updateSAIFromFolder(src)
            try? (r ?? "OK").write(toFile: "/tmp/updresult.txt", atomically: true, encoding: .utf8)
            exit(0)
        }
        applyLayout()               // sizes the window to whichever tier is showing
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    @objc func toggleAdvanced() {
        advanced.toggle()
        if !advanced { stopTest() }
        applyLayout()
    }
    @objc func toggleDevCheck() {
        devMode = (devCheck.state == .on)      // persists + rebuilds the menus
        applyLayout()
    }

    /// Show only what the current tier needs, then shrink/grow the window to fit.
    /// Simple mode hides any requirement that's already satisfied — a finished
    /// setup collapses to a title, one status line and the Launch button.
    func applyLayout() {
        // addTabViewItem() selects the first tab immediately, which fires
        // tabView(_:didSelect:) -> applyLayout() while buildWindow() is still
        // running and `window` is nil. Force-unwrapping it there crashed the app
        // on launch. Cheap guard, and it also covers any future early caller.
        guard window != nil else { return }
        for (i, r) in reqs.enumerated() {
            let ok = r.ok()
            rowViews[i].isHidden = advanced ? false : ok
        }
        let done = reqs.filter { $0.ok() }.count
        // The automatic path is only worth offering while something is missing.
        let needsWork = reqs.contains { $0.required && !$0.ok() }
        autoBtn.isHidden = !needsWork || autoRunning
        launchBtn.isHidden = needsWork && !autoRunning
        // The checklist card goes away with its last row: a finished setup is
        // the status line and Launch, nothing to scroll past. Its heading
        // counts what is ready, which the green line under it used to say.
        stepsCard.isHidden = rowViews.allSatisfy { $0.isHidden }
        stepsCard.heading.stringValue = L("SETUP · %d OF %d READY", done, reqs.count)
        // devSection lives in its own tab now; never hide it wholesale.
        devCheck.state = devMode ? .on : .off
        consoleScroll.isHidden = !devMode
        devCard.isHidden = !devMode
        autoWakeCheck?.state = autoWake ? .on : .off
        advancedBtn.title = advanced ? L("Show all steps ⌃") : L("Show all steps ⌄")
        if devMode && advanced { updateConsole() }
        window.layoutIfNeeded()
        // Measure the tab actually on screen: the tabs differ a lot in height,
        // and sizing to Setup while Developer is showing clips the console.
        let shown = ((tabView?.selectedTabViewItem?.view as? NSScrollView)?.documentView as? NSStackView)
            ?? content
        let fit = shown!.fittingSize
        // The tab bar and its insets are NOT part of the tab's content area, so
        // sizing the window to the stack's fittingSize alone left the bottom of
        // every tab clipped by roughly the height of the tab strip.
        var chromeW: CGFloat = 0, chromeH: CGFloat = 0
        if let tv = tabView {
            chromeW = max(0, tv.frame.width - tv.contentRect.width)
            chromeH = max(0, tv.frame.height - tv.contentRect.height)
        }
        // A couple of points of slack. Measuring chrome from the current frame
        // is inherently one layout behind, and being even slightly short is not
        // a cosmetic problem — the stack compresses its contents to fit.
        var want = NSSize(width: max(rowWidth + 48, fit.width + chromeW),
                          height: fit.height + chromeH + 4)
        // Never taller than the screen. Advanced in Developer mode is taller
        // than a laptop screen, and the window ran off the bottom with the log
        // out of reach. Past the screen the tab scrolls instead (tabScroll).
        let maxH = maxWindowContentHeight()
        if want.height > maxH {
            want.height = maxH
            // A scroller that takes room (a mouse, or "Show scroll bars:
            // Always") would otherwise cover the cards' right edge.
            if NSScroller.preferredScrollerStyle == .legacy {
                want.width += NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
            }
        }
        // Only resize on a real change — applyLayout() runs from the 1s refresh
        // timer, and setting the same size every tick makes the window shimmer.
        if abs(window.contentLayoutRect.height - want.height) > 0.5
            || abs(window.contentLayoutRect.width - want.width) > 0.5 {
            // The top edge stays where it is, as in System Settings: the tab
            // bar does not jump when a tab is taller or shorter. Then the
            // window is kept on the screen.
            let top = window.frame.maxY
            window.setContentSize(want)
            var f = window.frame
            f.origin.y = top - f.height
            if let vis = (window.screen ?? NSScreen.main)?.visibleFrame {
                if f.maxY > vis.maxY { f.origin.y = vis.maxY - f.height }
                if f.minY < vis.minY { f.origin.y = vis.minY }
            }
            window.setFrameOrigin(f.origin)
        }
    }

    /// The tallest the window's content may be: the screen's height without
    /// the menu bar, the Dock and the title bar. SAIPP_SELFTEST_MAX_HEIGHT
    /// stands in for a short screen in tests/run-tests.sh.
    func maxWindowContentHeight() -> CGFloat {
        if let h = ProcessInfo.processInfo.environment["SAIPP_SELFTEST_MAX_HEIGHT"].flatMap(Double.init) {
            return CGFloat(h)
        }
        guard let vis = (window?.screen ?? NSScreen.main)?.visibleFrame else { return .greatestFiniteMagnitude }
        let probe = NSRect(x: 0, y: 0, width: 100, height: 100)
        let titleBar = (window?.frameRect(forContentRect: probe).height ?? 128) - 100
        return vis.height - titleBar
    }

    /// One tab, in a scroll view. The stack keeps its own height (top, leading
    /// and width pinned, the bottom deliberately not), so it scrolls when the
    /// window is shorter than it and sits at the top otherwise. The trap the
    /// Videos grid documents applies here too: a documentView left on
    /// autoresizing translation lays out at zero size and the tab is blank.
    func tabScroll(_ stack: NSView) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.contentView = TopAnchoredClipView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = stack
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
        ])
        // NSTabViewItem sizes its view with the autoresizing mask (see above).
        scroll.translatesAutoresizingMaskIntoConstraints = true
        scroll.autoresizingMask = [.width, .height]
        return scroll
    }

    /// Tail of the wake log — the one that records setup, wake and auto-wake.
    func updateConsole() {
        guard let s = try? String(contentsOfFile: "/tmp/sai-wake.log", encoding: .utf8) else {
            console.string = L("(no log yet. It appears once SAI is launched or a wake fires)"); return
        }
        let tail = s.split(separator: "\n").suffix(150).joined(separator: "\n")
        guard tail != console.string else { return }
        console.string = tail
        console.scrollToEndOfDocument(nil)
    }
}
