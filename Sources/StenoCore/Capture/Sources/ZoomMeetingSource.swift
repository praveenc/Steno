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

    func currentObservation() -> MeetingObservation? {
        guard let main = axAppRoot(bundleId: Self.mainBundleId) else { return nil }
        let captionRoot = Self.findCaptionRoot()
        guard Self.hasMeetingWindow(main) || captionRoot != nil else { return nil }

        let lines = Self.readCaptions(captionRoot ?? main)
        return MeetingObservation(
            platform: .zoom,
            meetingId: Self.readMeetingId(main),
            rawTitle: Self.readTitle(main),
            transcriptText: renderTranscript(lines)
        )
    }

    // MARK: - Detection

    /// The AX root whose tree currently contains the captions AXTable, probing
    /// the main process first, then the caption helpers. Role-aware so the
    /// share-mode floating wrapper window (same desc) is skipped.
    static func findCaptionRoot() -> AXUIElement? {
        for bundleId in captionRootBundleIds {
            guard let root = axAppRoot(bundleId: bundleId) else { continue }
            if findElement(root, role: "AXTable", desc: captionTableDesc, maxDepth: 8) != nil {
                return root
            }
        }
        return nil
    }

    static func hasMeetingWindow(_ zoom: AXUIElement) -> Bool {
        for child in axChildren(zoom) {
            if axTitle(child) == "Zoom Meeting" { return true }
            if findElement(child, role: "AXTable", desc: captionTableDesc, maxDepth: 5) != nil { return true }
        }
        return findElement(zoom, role: "AXTable", desc: captionTableDesc, maxDepth: 7) != nil
    }

    // MARK: - Captions

    static func readCaptions(_ root: AXUIElement) -> [CapturedLine] {
        guard let table = findElement(root, role: "AXTable", desc: captionTableDesc) else { return [] }
        var lines: [CapturedLine] = []
        for row in axChildren(table) {
            for cell in axChildren(row) {
                var speaker = "", text = ""
                for child in axChildren(cell) {
                    switch axRole(child) {
                    case "AXImage": speaker = axDesc(child)
                    case "AXStaticText": text = axValueText(child)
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

    static func readTitle(_ zoom: AXUIElement) -> String {
        var title = ""
        for window in axChildren(zoom) {
            let windowTitle = axTitle(window)
            let isZoomMeeting = windowTitle == "Zoom Meeting"
            let hasMeetingContent = !isZoomMeeting
                && findElement(window, role: "AXTable", desc: captionTableDesc, maxDepth: 5) != nil
            guard isZoomMeeting || hasMeetingContent else { continue }

            for child in axChildren(window) {
                let d = axDesc(child)
                if title.isEmpty, axRole(child) == "AXUnknown", d.count > 3,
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
                outer: for child in axChildren(panel) {
                    for sub in axChildren(child) where axRole(sub) == "AXStaticText" {
                        let val = axValueText(sub)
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

    static func readMeetingId(_ zoom: AXUIElement) -> String {
        var foundLabel = false
        var candidate = ""
        func search(_ el: AXUIElement, depth: Int = 0) {
            guard depth <= 12, candidate.isEmpty else { return }
            let val = axValueText(el)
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
            for c in axChildren(el) { search(c, depth: depth + 1) }
        }
        search(zoom)
        return candidate
    }
}
