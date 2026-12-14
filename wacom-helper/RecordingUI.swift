// RecordingUI.swift — the Recording tab: whether a timelapse is being captured
// right now, what it has cost so far, and the buttons that end a session early.
//
// Moved out of main.swift unchanged. Kept apart from LibraryUI.swift on purpose,
// because the two tabs answer different questions: this one is about what is
// happening while you draw, and that one is about what has accumulated. The
// status line here is the most important text in the window, and it should not
// have to compete with a scrolling list for room.

import AppKit
import AVKit
import Foundation

extension SetupController {

    /// The Recording tab. Everything about the timelapse lives here so the Setup
    /// tab stays about getting SAI running.
    func buildRecordingTab() {
        recordingTab = NSStackView()
        recordingTab.orientation = .vertical
        recordingTab.alignment = .leading
        recordingTab.spacing = 12
        recordingTab.edgeInsets = NSEdgeInsets(top: 18, left: 24, bottom: 18, right: 24)

        recordingTab.addArrangedSubview(lbl(L("Recording"), 18, bold: true))

        // Three cards, as on Pen for Android: the settings, what is being
        // recorded now, and where the videos go. The sentences that were under
        // the controls, and the tooltips nobody found, are behind ⓘ buttons
        // (CardViews.swift). What needs acting on (SAI must restart, this SAI
        // cannot be recorded) stays in plain view.
        let setCard = CardView(L("Timelapse"), width: rowWidth)
        setCard.setInfo(InfoButton(L("Timelapse"),
            L("Records the canvas, not the screen: no panels, no cursor, no zooming.\n\n"
            + "SAI makes the video when it closes. Coming back to a drawing adds to its video.\n\n"
            + "Undo shows up in the video at your next stroke, not the moment you press it.")))
        recCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(recToggle))
        recCheck.setAccessibilityLabel(L("Record a timelapse while I draw"))
        setCard.addFull(cardRow(L("Record a timelapse while I draw"), [recCheck], infoSpace: true))
        setCard.addDivider()
        recEveryStrokeCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(recEveryStrokeToggle))
        recEveryStrokeCheck.setAccessibilityLabel(L("Record every stroke separately"))
        setCard.addFull(cardRow(L("Every stroke separately"), [recEveryStrokeCheck],
            info: InfoButton(L("Every stroke separately"),
                L("More detail in the video, but drawing may feel slower.\n\n"
                + "Off: a frame is taken once the pen rests for a second."))))
        setCard.addDivider()
        // Video size. Both read the whole canvas; this is only how far it is
        // shrunk. The labels say what changes, not the pixel count alone.
        recQualityPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        recQualityPopup.addItems(withTitles: [L("Standard (1024 px)"), L("High (2048 px)")])
        recQualityPopup.selectItem(at: timelapseQualityHigh() ? 1 : 0)
        recQualityPopup.target = self
        recQualityPopup.action = #selector(recQualityChanged)
        recQualityPopup.controlSize = .small
        setCard.addFull(cardRow(L("Video quality"), [recQualityPopup],
            info: InfoButton(L("Video quality"),
                L("High keeps fine lines sharper. Videos are larger and each frame takes a little longer."))))
        // Only while it matters: a change made with SAI closed simply applies.
        recApplyHint = lbl(L("SAI is open: this applies the next time it starts."), 11, color: .systemOrange)
        recApplyHint.isHidden = true
        setCard.body.addArrangedSubview(recApplyHint)
        recordingTab.addArrangedSubview(setCard)

        // --- now: what has been recorded, and the buttons that act on it ------
        let nowCard = CardView(L("Now"), width: rowWidth)
        recFramesLabel = lbl("", 13, bold: true)
        nowCard.body.addArrangedSubview(recFramesLabel)
        // Which SAI, and whether recording can see its canvases (#56). Shown
        // only while SAI is open and the DLL has said; red when it cannot.
        recSAILabel = lbl("", 11, color: .secondaryLabelColor)
        recSAILabel.usesSingleLineMode = false
        recSAILabel.lineBreakMode = .byWordWrapping
        recSAILabel.preferredMaxLayoutWidth = nowCard.innerWidth
        recSAILabel.isHidden = true
        nowCard.body.addArrangedSubview(recSAILabel)
        recUsageLabel = lbl("", 11, color: .secondaryLabelColor)
        recUsageLabel.usesSingleLineMode = false
        recUsageLabel.lineBreakMode = .byWordWrapping
        recUsageLabel.maximumNumberOfLines = 8
        nowCard.body.addArrangedSubview(recUsageLabel)
        // Hidden, not greyed out, while there is nothing to act on: two dead
        // buttons were the most prominent thing on an idle tab.
        recButtonRow = NSStackView(); recButtonRow.orientation = .horizontal; recButtonRow.spacing = 8
        recMakeBtn = NSButton(title: L("Make video now…"), target: self, action: #selector(makeTimelapseVideo))
        recMakeBtn.bezelStyle = .rounded
        recMakeBtn.keyEquivalent = "\r"
        recDiscardBtn = NSButton(title: L("Discard recording"), target: self,
                                 action: #selector(discardTimelapseFrames))
        recDiscardBtn.bezelStyle = .rounded
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        recButtonRow.addArrangedSubview(recMakeBtn)
        recButtonRow.addArrangedSubview(recDiscardBtn)
        recButtonRow.addArrangedSubview(spacer)
        recButtonRow.addArrangedSubview(InfoButton(L("Make video now"),
            L("Closing SAI makes the video by itself; Make video now only makes one early. "
            + "Recording carries on afterwards.\n\n"
            + "Frames are deleted as they are encoded. Beyond about 2 GB the oldest detail is "
            + "thinned (every 2nd frame) rather than losing the start.")))
        nowCard.body.setCustomSpacing(12, after: recUsageLabel)
        nowCard.addFull(recButtonRow)
        recordingTab.addArrangedSubview(nowCard)

        // --- videos: where they go, and the last one -------------------------
        let vidCard = CardView(L("Videos"), width: rowWidth)
        recFolderLabel = lbl(prettyPath(timelapseOutputFolder()), 11, color: .secondaryLabelColor)
        recFolderLabel.lineBreakMode = .byTruncatingMiddle
        // Without a cap the middle-truncation never kicks in and a long path
        // pushes Choose… off the edge.
        recFolderLabel.translatesAutoresizingMaskIntoConstraints = false
        recFolderLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 190).isActive = true
        recFolderLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let chooseBtn = NSButton(title: L("Choose…"), target: self, action: #selector(chooseTimelapseFolder))
        chooseBtn.bezelStyle = .rounded; chooseBtn.controlSize = .small
        // "Show frames" used to matter when frames sat on disk until you asked
        // for a video. They are now encoded and deleted within a second of
        // being captured, so that button opened an empty folder. It sits with
        // the folder it opens now, not with the buttons that act on a recording.
        let showBtn = NSButton(title: L("Show in Finder"), target: self, action: #selector(revealTimelapseVideos))
        showBtn.bezelStyle = .rounded; showBtn.controlSize = .small
        vidCard.addFull(cardRow(L("Save to"), [recFolderLabel, chooseBtn, showBtn]))

        // Preview. Watching the result is how you find out the length or speed
        // is wrong, and sending people to Finder to check made that a chore.
        // The preview is remembered across launches, which is useful right
        // after making a video and confusing a week later when it shows
        // something unrelated to what is on screen now. So it can be dismissed.
        let previewRow = NSStackView(); previewRow.orientation = .horizontal
        previewRow.alignment = .centerY; previewRow.spacing = 8
        recPreviewLabel = lbl("", 11, color: .secondaryLabelColor)
        recPreviewLabel.lineBreakMode = .byTruncatingMiddle
        recPreviewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        previewRow.addArrangedSubview(recPreviewLabel)
        recHidePreviewBtn = NSButton(title: L("Hide preview"), target: self,
                                     action: #selector(hidePreview))
        recHidePreviewBtn.bezelStyle = .rounded; recHidePreviewBtn.controlSize = .small
        recHidePreviewBtn.isHidden = true
        previewRow.addArrangedSubview(recHidePreviewBtn)
        previewRow.isHidden = true      // shown with the preview, see showPreview()
        vidCard.body.addArrangedSubview(previewRow)
        recPreview = AVPlayerView()
        recPreview.translatesAutoresizingMaskIntoConstraints = false
        recPreview.controlsStyle = .inline
        recPreview.videoGravity = .resizeAspect
        recPreview.heightAnchor.constraint(equalToConstant: 220).isActive = true
        recPreview.isHidden = true
        vidCard.addFull(recPreview)
        recordingTab.addArrangedSubview(vidCard)

        refreshRecordingTab()
        restorePreview()
    }
    func refreshRecordingTab() {
        guard recCheck != nil else { return }
        recCheck.state = timelapseOn ? .on : .off
        recEveryStrokeCheck?.state = timelapseEveryStroke() ? .on : .off
        recQualityPopup?.selectItem(at: timelapseQualityHigh() ? 1 : 0)
        // Frames are encoded away within a second of being captured, so the
        // raw count is near zero while recording. What has been captured lives
        // in the segments, and counting only frames made a working recording
        // look like nothing at all.
        let n = timelapseFrameCount()
        let segs = timelapseSegmentCount()
        recFramesLabel.stringValue = (n == 0 && segs == 0)
            ? (timelapseOn ? L("Nothing recorded yet. Launch SAI and draw.")
                           : L("Recording is off."))
            : (segs > 0
               ? (n == 0 ? L("Recorded and encoded.")
                  : n == 1 ? L("Recorded and encoded, 1 frame still to process")
                  : L("Recorded and encoded, %d frames still to process", n))
               : (n == 1 ? L("1 frame recorded.") : L("%d frames recorded.", n)))
        let hasSomething = n > 0 || segs > 0
        if recButtonRow.isHidden == hasSomething {
            recButtonRow.isHidden = !hasSomething
            applyLayout()
        }
        let pending = recApplyPending && saiProcessRunning()
        if !pending { recApplyPending = false }
        if recApplyHint.isHidden == pending {
            recApplyHint.isHidden = !pending
            applyLayout()
        }
        let use = timelapseUsage(timelapseFramesDir)
        // Hidden when empty: an empty label still takes its share of spacing.
        recUsageLabel.isHidden = use.total == 0
        if use.total == 0 {
            recUsageLabel.stringValue = ""
        } else {
            var lines = [use.canvases.count > 1
                         ? L("Using %@ on disk across %d canvases:", prettyBytes(use.total), use.canvases.count)
                         : L("Using %@ on disk:", prettyBytes(use.total))]
            for c in use.canvases.prefix(6) {
                let frames = c.frames == 1 ? L("1 frame") : L("%d frames", c.frames)
                lines.append("   " + (c.name.isEmpty ? L("(unnamed)") : c.name) + ": "
                             + frames + ", " + prettyBytes(c.bytes))
            }
            if use.canvases.count > 6 { lines.append("   " + L("…and %d more", use.canvases.count - 6)) }
            recUsageLabel.stringValue = lines.joined(separator: "\n")
        }
        recFolderLabel?.stringValue = prettyPath(timelapseOutputFolder())
        refreshRecordingCheck()
    }
    /// The line under the frame count: does recording work with this SAI?
    func refreshRecordingCheck() {
        guard recSAILabel != nil else { return }
        let (st, age) = bridgeStatus()
        let check = timelapseOn ? BridgeCheck.recordingCheck(st, ageSeconds: age) : .unknown
        let text = BridgeCheck.explainRecording(check, sai: prefixSAIName().map(BridgeCheck.saiShortName))
        recSAILabel.stringValue = text ?? ""
        recSAILabel.textColor = (check == .unsupported || check == .unsure) ? .systemRed : .secondaryLabelColor
        if recSAILabel.isHidden != (text == nil) {
            recSAILabel.isHidden = text == nil
            applyLayout()
        }
    }
    /// Show a finished video in the Recording tab. The path is remembered so
    /// the preview survives a relaunch — otherwise the tab looks empty right
    /// after the app restarts, as though nothing had ever been made.
    func showPreview(_ path: String) {
        guard recPreview != nil else { return }
        guard FileManager.default.fileExists(atPath: path) else {
            recPreview.isHidden = true; recPreviewLabel.stringValue = ""
            recPreviewLabel.superview?.isHidden = true; return
        }
        try? path.write(toFile: appSupport() + "/timelapse-last.txt",
                        atomically: true, encoding: .utf8)
        recPreview.player = AVPlayer(url: URL(fileURLWithPath: path))
        recPreview.isHidden = false
        recPreviewLabel.superview?.isHidden = false
        recHidePreviewBtn?.isHidden = false
        recPreviewLabel.stringValue = L("Last video: %@", prettyPath(path))
        applyLayout()
    }
    /// Dismiss the preview and forget the video, so it does not reappear on the
    /// next launch. The file itself is untouched.
    @objc func hidePreview() {
        recPreview?.player?.pause()
        recPreview?.player = nil
        recPreview?.isHidden = true
        recPreviewLabel?.superview?.isHidden = true
        recHidePreviewBtn?.isHidden = true
        recPreviewLabel?.stringValue = ""
        try? FileManager.default.removeItem(atPath: appSupport() + "/timelapse-last.txt")
        applyLayout()
    }
    func restorePreview() {
        guard let p = try? String(contentsOfFile: appSupport() + "/timelapse-last.txt",
                                  encoding: .utf8) else { return }
        showPreview(p.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    @objc func recEveryStrokeToggle() {
        setTimelapseEveryStroke(recEveryStrokeCheck.state == .on)
        recApplyPending = saiProcessRunning()
        refreshRecordingTab()
    }
    @objc func recQualityChanged() {
        setTimelapseQualityHigh(recQualityPopup.indexOfSelectedItem == 1)
        recApplyPending = saiProcessRunning()
        refreshRecordingTab()
    }
    @objc func recToggle() {
        timelapseOn = (recCheck.state == .on)
        recApplyPending = saiProcessRunning()
        refreshRecordingTab()
    }
    @objc func chooseTimelapseFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.allowsMultipleSelection = false
        p.prompt = L("Choose")
        p.directoryURL = URL(fileURLWithPath: timelapseOutputFolder())
        guard p.runModal() == .OK, let url = p.url else { return }
        setTimelapseFolder(url.path)
    }
    /// Point recording at another folder, and show what is in it.
    ///
    /// Separate from the panel so it can be tested, and because refreshing the
    /// Recording tab alone left the Videos tab showing the previous folder's
    /// contents — with a cached store still pointing at the old index.
    func setTimelapseFolder(_ path: String) {
        try? path.write(toFile: appSupport() + "/timelapse-folder.txt",
                        atomically: true, encoding: .utf8)
        libStore = nil
        refreshRecordingTab()
        refreshLibraryTab()
    }
}
