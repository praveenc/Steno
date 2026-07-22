import ApplicationServices

/// Reads an active Zoom meeting through Accessibility. Distilled from
/// NoteBuddy's Zoom capture engine.
///
/// Zoom splits its AX tree across processes: `us.zoom.xos` (main) owns meeting
/// lifecycle and metadata, while the captions table can move into a helper
/// (`us.zoom.caphost` / `us.zoom.CptHost`) when the panel is floated or during
/// screen share. We read metadata from the main root and captions from
/// whichever root currently hosts the table.
struct ZoomMeetingSource: MeetingSource {
    static let mainBundleId = "us.zoom.xos"
    static let captionRootBundleIds = ["us.zoom.xos", "us.zoom.caphost", "us.zoom.CptHost"]
    static let captionTableDesc = "Closed caption subtitles"
    /// Substrings on Zoom's connected-time element that prove a live call.
    /// Unmetered accounts show "My connected time is HH:MM:SS"; the free
    /// 40-minute plan shows "Time remaining, ...". Either one survives a
    /// screen share when the meeting window and caption table are unreachable.
    static let connectedTimeMarkers = ["connected time", "Time remaining"]

    func currentObservation() -> MeetingObservation? {
        guard let main = axAppRoot(bundleId: Self.mainBundleId) else { return nil }
        let captionRoot = Self.findCaptionRoot()
        let active = Self.isMeetingActive(
            hasWindow: Self.hasMeetingWindow(main),
            hasCaptionRoot: captionRoot != nil,
            hasConnectedTime: Self.hasConnectedTime(main)
        )
        guard active else { return nil }

        let lines = Self.readCaptions(captionRoot ?? main)
        return MeetingObservation(
            platform: .zoom,
            meetingId: Self.readMeetingId(main),
            rawTitle: Self.readTitle(main),
            captions: lines
        )
    }

    /// True while the Zoom app is running, even if no meeting observation is
    /// available. During a screen share Zoom hides the meeting window and can
    /// move the caption table beyond AX reach; the app itself stays alive, so
    /// we hold the session on the long process-running timeout rather than
    /// finalizing and fragmenting the transcript.
    func isCaptureProcessRunning() -> Bool {
        axAppRoot(bundleId: Self.mainBundleId) != nil
    }

    // MARK: - Detection

    /// The AX root whose tree currently contains the captions AXTable, probing
    /// the main process first, then the caption helpers. Role-aware so the
    /// share-mode floating wrapper window (same desc) is skipped.
    static func findCaptionRoot() -> (any AXNode)? {
        for bundleId in captionRootBundleIds {
            guard let root = axAppRoot(bundleId: bundleId) else { continue }
            if findElement(root, role: "AXTable", desc: captionTableDesc, maxDepth: 8) != nil {
                return root
            }
        }
        return nil
    }

    static func hasMeetingWindow(_ zoom: any AXNode) -> Bool {
        for child in zoom.children {
            if child.title == "Zoom Meeting" { return true }
            if findElement(child, role: "AXTable", desc: captionTableDesc, maxDepth: 5) != nil { return true }
        }
        return findElement(zoom, role: "AXTable", desc: captionTableDesc, maxDepth: 7) != nil
    }

    /// Whether any signal proves a live Zoom call. The connected-time timer is
    /// the screen-share lifeline: while sharing, Zoom hides the "Zoom Meeting"
    /// window and can move the caption table beyond AX reach, but the
    /// connected-time element stays in the floating toolbar / share status bar.
    /// Treating its absence as "no meeting" fragmented one long shared meeting
    /// into several transcripts and weakened the summarized notes.
    static func isMeetingActive(hasWindow: Bool, hasCaptionRoot: Bool, hasConnectedTime: Bool) -> Bool {
        hasWindow || hasCaptionRoot || hasConnectedTime
    }

    /// True when Zoom's connected-time timer is present anywhere in the main
    /// app tree (`us.zoom.xos`), which keeps the element reachable throughout a
    /// screen share even after the meeting window and caption table drop out.
    /// Zoom exposes the timer text as an AXStaticText value (the same attribute
    /// the caption reader pulls), so this checks both value and description; a
    /// desc-only search silently missed it and let long shared meetings split.
    static func hasConnectedTime(_ zoom: any AXNode) -> Bool {
        connectedTimeMarkers.contains { findElement(zoom, descOrValue: $0, maxDepth: 8) != nil }
    }

    // MARK: - Captions

    static func readCaptions(_ root: any AXNode) -> [CapturedLine] {
        guard let table = findElement(root, role: "AXTable", desc: captionTableDesc) else { return [] }
        var lines: [CapturedLine] = []
        for row in table.children {
            for cell in row.children {
                var speaker = "", text = ""
                for child in cell.children {
                    switch child.role {
                    case "AXImage": speaker = child.desc
                    case "AXStaticText": text = child.valueText
                    default: break
                    }
                }
                if !text.isEmpty { lines.append(CapturedLine(speaker: speaker, text: text)) }
            }
        }
        return lines
    }

    // MARK: - Title (non-invasive)

    static let skipTitleMarkers = ["Participants", "chat tab control", "Meeting chat",
                                   "Closed caption", "Chat list", "Meeting info",
                                   "Share content", "Share screen"]

    static func readTitle(_ zoom: any AXNode) -> String {
        var title = ""
        for window in zoom.children {
            let windowTitle = window.title
            let isZoomMeeting = windowTitle == "Zoom Meeting"
            let hasMeetingContent = !isZoomMeeting
                && findElement(window, role: "AXTable", desc: captionTableDesc, maxDepth: 5) != nil
            guard isZoomMeeting || hasMeetingContent else { continue }

            for child in window.children {
                let d = child.desc
                if title.isEmpty, child.role == "AXUnknown", d.count > 3,
                   !skipTitleMarkers.contains(where: { d.contains($0) }) {
                    title = d
                }
            }
        }
        // Meeting Info panel fallback when the title is missing or generic.
        if title.isEmpty || title.hasSuffix("Zoom Meeting") {
            let panel = findElement(zoom, desc: "Meeting information", maxDepth: 8)
                ?? findElement(zoom, desc: "Meeting info", maxDepth: 8)
            if let panel {
                let skip = ["Meeting ID", "Host", "Invite", "Passcode", "http", "Topic",
                            "Meeting info", "meeting info"]
                outer: for child in panel.children {
                    for sub in child.children where sub.role == "AXStaticText" {
                        let val = sub.valueText
                        if !val.isEmpty, val.count > 3, !skip.contains(where: { val.contains($0) }) {
                            title = val
                            break outer
                        }
                    }
                }
            }
        }
        return title
    }

    // MARK: - Meeting id (non-invasive: only reads an already-open Meeting Info panel)

    static func readMeetingId(_ zoom: any AXNode) -> String {
        var foundLabel = false
        var candidate = ""
        func search(_ el: any AXNode, depth: Int = 0) {
            guard depth <= 12, candidate.isEmpty else { return }
            let val = el.valueText
            if val.hasPrefix("Meeting ID:") {
                let digits = val.replacingOccurrences(of: "Meeting ID:", with: "")
                    .trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: " ", with: "")
                if !digits.isEmpty, digits.allSatisfy(\.isNumber) { candidate = digits; return }
            }
            if val == "Meeting ID" { foundLabel = true }
            if foundLabel {
                let trimmed = val.replacingOccurrences(of: " ", with: "")
                if (9...12).contains(trimmed.count), trimmed.allSatisfy(\.isNumber) {
                    candidate = trimmed; return
                }
            }
            for c in el.children { search(c, depth: depth + 1) }
        }
        search(zoom)
        return candidate
    }
}
