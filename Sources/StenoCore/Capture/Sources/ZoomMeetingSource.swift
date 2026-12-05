import AppKit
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

    /// The app root for a bundle id, built fresh per call like `axAppRoot`,
    /// the diagnostic writer, and the process probe. Tests pass an in-memory
    /// tree, a recorder, and a fixed answer.
    var appRoot: (_ bundleId: String, _ includeMenuBars: Bool) -> (any AXNode)? = {
        axAppRoot(bundleId: $0, includeMenuBars: $1)
    }
    var dump: (_ roots: () -> [(bundleId: String, node: any AXNode)]) -> Void = {
        ZoomCaptureDiagnostics.dumpIfStale(roots: $0)
    }
    var isRunning: (_ bundleId: String) -> Bool = {
        !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
    }

    func currentObservation() -> MeetingObservation? {
        guard let main = appRoot(Self.mainBundleId, false) else { return nil }
        let captionRoot = Self.findCaptionRoot(main: main, appRoot: appRoot)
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
            captions: lines,
            connectedElapsed: Self.readConnectedElapsed(main)
        )
    }

    /// True while the Zoom app is running, even if no meeting observation is
    /// available. During a screen share Zoom hides the meeting window and can
    /// move the caption table beyond AX reach; the app itself stays alive, so
    /// we hold the session on the long process-running timeout rather than
    /// finalizing and fragmenting the transcript. Answers only for Zoom: a
    /// running Zoom app says nothing about a WebEx or Slack session.
    func isCaptureProcessRunning(for platform: MeetingPlatform) -> Bool {
        platform == .zoom && isRunning(Self.mainBundleId)
    }

    /// No caption was read in an active meeting: the caption table may sit out
    /// of reach or captions may be off. Record the AX tree, menu bars included,
    /// so a fix can be based on the real structure; the roots are built only
    /// when the dump will be written. Best-effort; it never affects capture.
    func dumpDiagnostics(for platform: MeetingPlatform) {
        guard platform == .zoom else { return }
        dump {
            Self.captionRootBundleIds.compactMap { id in appRoot(id, true).map { (id, $0) } }
        }
    }

    // MARK: - Detection

    /// The AX root whose tree currently contains the captions AXTable, probing
    /// the main process first, then the caption helpers. Role-aware so the
    /// share-mode floating wrapper window (same desc) is skipped. `main` is the
    /// poll's main root, reused so its reads are cached once per poll.
    static func findCaptionRoot(main: any AXNode, appRoot: (String, Bool) -> (any AXNode)?) -> (any AXNode)? {
        for bundleId in captionRootBundleIds {
            guard let root = bundleId == mainBundleId ? main : appRoot(bundleId, false) else { continue }
            if findElement(root, role: "AXTable", desc: captionTableDesc, maxDepth: 8) != nil {
                return root
            }
        }
        return nil
    }

    /// Meeting window titles that prove a live call. "Zoom Meeting" is the
    /// normal in-meeting window; "zoom floating video window" is the popped-out
    /// video shown when the meeting is minimized or someone screen shares, when
    /// Zoom drops the "Zoom Meeting" window, the caption table, and the
    /// connected-time element. Recognizing the floating window keeps one session
    /// alive across a share instead of timing out and splitting the transcript.
    /// "Zoom Workplace" is the home/idle window and is deliberately excluded, so
    /// an open-but-idle Zoom does not hold a session.
    static let meetingWindowTitles = ["Zoom Meeting", "zoom floating video window"]

    static func hasMeetingWindow(_ zoom: any AXNode) -> Bool {
        for child in zoom.children {
            if meetingWindowTitles.contains(child.title) { return true }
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

    /// The free-plan meeting cap in seconds, used to normalize the countdown
    /// "Time remaining" into elapsed-since-join so both plans share one rule.
    static let freePlanCapSeconds = 40 * 60

    /// Elapsed-since-join seconds parsed from Zoom's connected-time timer, or nil
    /// when the timer is not shown. Reads the first connected-time element in the
    /// main tree (value or description, as with `hasConnectedTime`) and parses it
    /// with `parseConnectedElapsed`. Monotonic within a meeting, reset on a new
    /// join, so the session coordinator can split back-to-back meetings by it.
    static func readConnectedElapsed(_ zoom: any AXNode) -> Int? {
        for marker in connectedTimeMarkers {
            guard let node = findElement(zoom, descOrValue: marker, maxDepth: 8) else { continue }
            let text = node.valueText.isEmpty ? node.desc : node.valueText
            if let elapsed = parseConnectedElapsed(text) { return elapsed }
        }
        return nil
    }

    /// Normalize a connected-time string to elapsed-since-join seconds.
    ///
    /// - Paid: "My connected time is HH:MM:SS" -> H*3600 + M*60 + S (elapsed).
    /// - Free: "Time remaining, MM:SS" (a countdown) -> cap - remaining, clamped
    ///   at zero, so it also rises within a meeting and resets on a new join.
    ///
    /// Pure and unit tested. Returns nil for text with no parseable clock.
    static func parseConnectedElapsed(_ text: String) -> Int? {
        guard let clock = firstClock(in: text) else { return nil }
        let isCountdown = text.localizedCaseInsensitiveContains("remaining")
        if isCountdown {
            return max(0, freePlanCapSeconds - clock)
        }
        return clock
    }

    /// The first H:MM:SS or MM:SS clock found in a string, as total seconds, or
    /// nil. Tolerant of surrounding words and punctuation.
    private static func firstClock(in text: String) -> Int? {
        var parts: [Int] = []
        var current = ""
        var runs: [[Int]] = []
        func flush() {
            if !parts.isEmpty { runs.append(parts); parts = [] }
        }
        for ch in text {
            if ch.isNumber {
                current.append(ch)
            } else if ch == ":" {
                if let n = Int(current) { parts.append(n) } else { flush(); current = ""; continue }
                current = ""
            } else {
                if let n = Int(current), !parts.isEmpty { parts.append(n) }
                current = ""
                flush()
            }
        }
        if let n = Int(current), !parts.isEmpty { parts.append(n) }
        flush()
        // Prefer the first run that looks like a clock (2 or 3 components).
        guard let clock = runs.first(where: { $0.count == 2 || $0.count == 3 }) else { return nil }
        return clock.reduce(0) { $0 * 60 + $1 }
    }

    // MARK: - Captions

    static func readCaptions(_ root: any AXNode) -> [CapturedLine] {
        guard let table = findElement(root, role: "AXTable", desc: captionTableDesc) else { return [] }
        var lines: [CapturedLine] = []
        for row in table.children {
            for cell in row.children {
                // Before Zoom 7.2.2 the speaker was an AXImage description;
                // since, it is the cell's first AXStaticText. The caption is
                // always the last static text.
                let image = cell.children.first { $0.role == "AXImage" }
                let texts = cell.children.filter { $0.role == "AXStaticText" }.map(\.valueText)
                guard let text = texts.last, !text.isEmpty else { continue }
                let speaker = image?.desc ?? (texts.count > 1 ? texts[0] : "")
                lines.append(CapturedLine(speaker: speaker, text: text))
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
