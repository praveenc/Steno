import ApplicationServices
import Foundation

/// Reads an active Cisco WebEx meeting through Accessibility. Distilled from
/// NoteBuddy's WebEx capture engine.
///
/// WebEx hosts the meeting window in one of several processes depending on
/// version, and renders captions in one of three AX layouts or, from 46.9, as
/// pixels with no AX text. We attach to whichever process currently hosts an
/// in-meeting window, then read captions from the best available source: the
/// structured "Captions" panel, the unified-hub AXCell rows, and when neither is
/// present, either OCR of the meeting window (`WebexCaptionOCR`, when the
/// button-only caption window exists) or the floating overlay.
struct WebexMeetingSource: MeetingSource {
    static let bundleIds = [
        "com.webex.meetingmanager",
        "Cisco-Systems.Spark",
        "com.cisco.washost",
        "com.cisco.webex.Cisco-WebEx-Start",
    ]

    /// The app root for a bundle id, built fresh per call like `axAppRoot`,
    /// the caption-strip OCR, and the diagnostic writer. Tests pass an
    /// in-memory tree and recorders.
    var appRoot: (_ bundleId: String, _ includeMenuBars: Bool) -> (any AXNode)? = {
        axAppRoot(bundleId: $0, includeMenuBars: $1)
    }
    var ocr: (any AXNode) -> [CapturedLine] = WebexCaptionOCR.liveRead
    var dump: (_ roots: () -> [(bundleId: String, node: any AXNode)], _ chosenWindowTitle: String?) -> Void = {
        WebexCaptureDiagnostics.dumpIfStale(roots: $0, chosenWindowTitle: $1)
    }

    func currentObservation() -> MeetingObservation? {
        guard let (root, window) = Self.findMeeting(appRoot: appRoot) else { return nil }
        return MeetingObservation(
            platform: .webex,
            meetingId: "",   // read-only path exposes no stable id; coordinator treats "" as a continuation
            rawTitle: Self.readTitle(window),
            captions: Self.readAllCaptions(root, meetingWindow: window, ocr: ocr),
            connectedElapsed: Self.readCallDuration(window)
        )
    }

    /// A meeting window was found but no reader, OCR included, read a caption
    /// in it: the layout may differ from the ones the readers know, or captions
    /// may be off. Record the AX tree, menu bars included, so a fix can be based
    /// on the real structure; the roots are built only when the dump will be
    /// written. Best-effort; it never affects capture.
    func dumpDiagnostics(for platform: MeetingPlatform) {
        guard platform == .webex, let (_, window) = Self.findMeeting(appRoot: appRoot) else { return }
        dump({ Self.bundleIds.compactMap { id in appRoot(id, true).map { (id, $0) } } }, window.title)
    }

    func resetMeetingState(startedAt: Date) { WebexCaptionOCR.resetMeeting(startedAt: startedAt) }

    // MARK: - Detection

    /// The app root and in-meeting window for the first WebEx process that
    /// currently hosts a meeting window, or nil.
    static func findMeeting(appRoot: (String, Bool) -> (any AXNode)?) -> (root: any AXNode, window: any AXNode)? {
        for bid in bundleIds {
            guard let root = appRoot(bid, false) else { continue }
            if let window = findMeetingWindow(root) { return (root, window) }
        }
        return nil
    }

    /// The in-meeting window to read the title from: one whose title is the
    /// meeting subject when WebEx shows one, else the richest window whose
    /// subtree carries an in-call signal. WebEx 46.9 can expose the call in
    /// both its main window and its multitasking floating window, and the
    /// floating one often has more children, so child count alone picked its
    /// chrome title.
    static func findMeetingWindow(_ root: any AXNode) -> (any AXNode)? {
        // The 46.9 caption-controls window holds a closed-captions button too,
        // but it is not the meeting: its title is the chrome "Window", and the
        // caption text OCR needs is painted into the real meeting window.
        let candidates = root.windows.filter { windowHasMeetingToolbar($0) && !isCaptionControlsWindow($0) }
        func hasSubject(_ w: any AXNode) -> Bool {
            TitleHygiene.isReal(TitleHygiene.clean(readTitle(w)))
        }
        return candidates.max { a, b in
            let (sa, sb) = (hasSubject(a), hasSubject(b))
            if sa != sb { return !sa }
            return a.children.count < b.children.count
        }
    }

    /// Labels WebEx puts on the elapsed-since-join timer, by build. The current
    /// client uses `Call duration` in the node's title (seen in a live dump);
    /// `Meeting duration` is kept for older builds. Compared case-insensitively
    /// against both title and description.
    static let durationLabels: Set<String> = ["call duration", "meeting duration"]

    static func isDurationTimer(_ el: any AXNode) -> Bool {
        guard el.role == "AXStaticText" else { return false }
        return durationLabels.contains(el.title.lowercased())
            || durationLabels.contains(el.desc.lowercased())
    }

    /// True when the subtree looks like a live meeting: a closed-caption or
    /// leave/end button, or the meeting-duration timer. Every signal is a
    /// meeting-only element so the always-running hub process does not mint
    /// phantom sessions.
    static func windowHasMeetingToolbar(_ el: any AXNode, depth: Int = 0) -> Bool {
        if depth > 14 { return false }
        let role = el.role
        if role == "AXButton" {
            let label = (el.title + " " + el.desc).lowercased()
            if label.contains("closed caption") || label == "cc" { return true }
            if label.contains("leave meeting") || label.contains("end meeting")
                || label.contains("leave call") || label.contains("end call") { return true }
        }
        if isDurationTimer(el) { return true }
        for child in el.children {
            if windowHasMeetingToolbar(child, depth: depth + 1) { return true }
        }
        return false
    }

    /// WebEx 46.9's closed-captions controls: a separate small window (title
    /// "Window", empty role) whose only AX children are its Close and "More
    /// options for closed captions" buttons, present while captions are on
    /// (2026-10-09, 10-16, 10-23 dumps). The caption text itself is painted
    /// into the meeting window with no AX element. Requiring button-only
    /// children keeps out the meeting window and the older floating overlay,
    /// whose caption text is an AX element the overlay reader can read.
    static let captionWindowMaxChildren = 4

    static func findCaptionWindow(_ root: any AXNode) -> (any AXNode)? {
        root.windows.first(where: isCaptionControlsWindow)
    }

    static func isCaptionControlsWindow(_ window: any AXNode) -> Bool {
        let kids = window.children
        return !kids.isEmpty && kids.count <= captionWindowMaxChildren
            && kids.allSatisfy { $0.role == "AXButton" }
            && kids.contains { ($0.title + " " + $0.desc).lowercased().contains("closed caption") }
    }

    // MARK: - Elapsed timer

    /// Elapsed-since-join seconds from the meeting window's `Call duration`
    /// text, or nil when it is absent or unparseable. Matched by label rather
    /// than by clock shape so a caption timestamp or a chat message can never be
    /// mistaken for it. The node sits directly under the window in the live tree,
    /// so the depth cap is small. Feeds the coordinator's connected-time reset,
    /// which is what lets two back-to-back same-titled WebEx meetings split.
    static func readCallDuration(_ window: any AXNode, depth: Int = 0) -> Int? {
        if depth > 4 { return nil }
        if isDurationTimer(window) {
            return ZoomMeetingSource.parseConnectedElapsed(window.valueText)
        }
        for child in window.children {
            if let elapsed = readCallDuration(child, depth: depth + 1) { return elapsed }
        }
        return nil
    }

    // MARK: - Captions (panel > hub cells > floating overlay)

    /// Panel, then hub cells, then either the overlay or, when the button-only
    /// 46.9 caption window exists, OCR of the meeting window: an AX-exposing
    /// WebEx build never screenshots.
    ///
    /// In 46.9 the caption text is painted into the bottom of the meeting
    /// window; the button-only window is just its hover controls. Steno's
    /// screenshots of that small window read nothing for a whole call on
    /// 2026-10-23, while NoteBuddy's OCR of the meeting window's bottom strip
    /// read 863 captions from the same call. With that layout an AX
    /// "Name: text" value is never a caption (the only ones seen were info
    /// rows, the chat panel, and a chat notification), so the overlay reader
    /// is skipped. `ocr` reads a window's caption strip; tests pass a recorder
    /// so they never reach the screen.
    static func readAllCaptions(
        _ root: any AXNode,
        meetingWindow: (any AXNode)? = nil,
        ocr: (any AXNode) -> [CapturedLine] = WebexCaptionOCR.liveRead
    ) -> [CapturedLine] {
        let panel = readPanelCaptions(root)
        if !panel.isEmpty { return panel }
        let hub = readHubCellCaptions(root)
        if !hub.isEmpty { return hub }
        guard findCaptionWindow(root) != nil else { return readOverlayCaptions(root) }
        guard let target = meetingWindow ?? findMeetingWindow(root) else { return [] }
        return ocr(target)
    }

    /// Locate the "Captions" AXGroup (parent of the per-line groups).
    static func findCaptionsGroup(_ el: any AXNode, depth: Int = 0) -> (any AXNode)? {
        if depth > 16 { return nil }
        if el.role == "AXGroup" {
            if el.title == "Captions" || el.desc == "Captions" {
                if el.children.contains(where: { $0.role == "AXGroup" }) { return el }
            }
        }
        for child in el.children {
            if let found = findCaptionsGroup(child, depth: depth + 1) { return found }
        }
        return nil
    }

    static func readPanelCaptions(_ root: any AXNode) -> [CapturedLine] {
        for win in root.windows {
            let lines = readPanelCaptionsInWindow(win)
            if !lines.isEmpty { return lines }
        }
        return []
    }

    static func readPanelCaptionsInWindow(_ window: any AXNode) -> [CapturedLine] {
        guard let group = findCaptionsGroup(window) else { return [] }
        var out: [CapturedLine] = []
        for line in group.children where line.role == "AXGroup" {
            let texts = line.children
                .filter { $0.role == "AXStaticText" }
                .compactMap { $0.attribute(kAXValueAttribute) ?? $0.attribute(kAXTitleAttribute) }
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard texts.count >= 2 else { continue }
            let speaker = texts[0]
            let text = texts.count >= 3 ? texts[2...].joined(separator: " ") : texts[1]
            if !text.isEmpty { out.append(CapturedLine(speaker: speaker, text: text)) }
        }
        return out
    }

    /// Unified-hub captions render as AXCell rows whose description is
    /// "At <H:MM>, <speaker>, <text>. Row N of M".
    static let hubCellCaptionRe = try! NSRegularExpression(
        pattern: #"^At (\d{1,2}:\d{2}(?::\d{2})?),\s*(.*?),\s*(.*?)\.?\s*Row \d+ of \d+$"#,
        options: [.dotMatchesLineSeparators])

    static func parseHubCell(desc d: String) -> CapturedLine? {
        guard d.hasPrefix("At ") else { return nil }
        let r = NSRange(d.startIndex..<d.endIndex, in: d)
        guard let m = hubCellCaptionRe.firstMatch(in: d, options: [], range: r) else { return nil }
        func grp(_ i: Int) -> String {
            guard let rr = Range(m.range(at: i), in: d) else { return "" }
            return String(d[rr]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let speaker = grp(2), text = grp(3)
        guard !text.isEmpty else { return nil }
        return CapturedLine(speaker: speaker.isEmpty ? "Unknown" : speaker, text: text)
    }

    static func readHubCellCaptions(_ root: any AXNode) -> [CapturedLine] {
        var out: [CapturedLine] = []
        func scan(_ el: any AXNode, _ depth: Int) {
            if depth > 26 { return }
            if el.role == "AXCell", let line = parseHubCell(desc: el.desc) { out.append(line) }
            for c in el.children { scan(c, depth + 1) }
        }
        for w in root.windows { scan(w, 0) }
        return out
    }

    /// Meeting-information labels shaped like "Label: value" that are not
    /// captions, lowercased and without the colon: they are compared against
    /// the speaker after the ": " has been split off. With the colon kept they
    /// never matched, and "Access Code: ..." landed in every 2026-10-02
    /// transcript. Matched exactly, not by prefix: "Host" must not reject a
    /// speaker named "Hostetler", nor "url" one named "Urlich".
    static let floatLabelDenylist: Set<String> = ["status", "send to", "host", "host key",
        "attendee id", "access code", "meeting number", "url", "video address", "audio connection"]

    /// A real float caption value has at least one line shaped like
    /// "<Speaker Name>: <text>" where the speaker is not a UI label.
    static func looksLikeCaptionValue(_ v: String) -> Bool {
        guard v.count > 8 else { return false }
        for line in v.components(separatedBy: "\n") {
            guard let colon = line.range(of: ": ") else { continue }
            let speaker = line[..<colon.lowerBound].trimmingCharacters(in: .whitespaces)
            let text = line[colon.upperBound...].trimmingCharacters(in: .whitespaces)
            let lowerSpk = speaker.lowercased()
            if speaker.count >= 2, speaker.count <= 60, !text.isEmpty,
               !floatLabelDenylist.contains(lowerSpk),
               speaker.contains(" ") || speaker.contains("(") {
                return true
            }
        }
        return false
    }

    static func parseOverlay(value raw: String) -> [CapturedLine] {
        var out: [CapturedLine] = []
        for rawLine in raw.components(separatedBy: "\n") {
            let l = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !l.isEmpty, let colon = l.range(of: ": ") else { continue }
            let speaker = String(l[..<colon.lowerBound]).trimmingCharacters(in: .whitespaces)
            let text = String(l[colon.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !speaker.isEmpty, !text.isEmpty, speaker.count < 60 {
                out.append(CapturedLine(speaker: speaker, text: text))
            }
        }
        return out
    }

    static func readOverlayCaptions(_ root: any AXNode) -> [CapturedLine] {
        for win in root.windows {
            guard let textEl = findOverlayCaptionText(win) else { continue }
            let raw = textEl.attribute(kAXValueAttribute) ?? textEl.attribute(kAXTitleAttribute) ?? ""
            let lines = parseOverlay(value: raw)
            if !lines.isEmpty { return lines }
        }
        return []
    }

    /// A WebEx chat subtree, which the overlay reader must never read as a
    /// caption. In the 2026-10-09 WebEx 46.9 tree the chat lives under an
    /// AXScrollArea described "thread conversation history, list"; each message
    /// is an AXCell whose desc ends with the action-button hint and whose body
    /// is an AXScrollArea > AXTextArea. The real float caption element is role
    /// "" or AXStaticText and is never an AXTextArea, so excluding these shapes
    /// cannot drop a genuine caption. The AXTextArea values are not printed in
    /// the dump, so the message body shape is unknown; all three guards are
    /// applied so a body of "text" or "Sender: text" is excluded either way.
    static let chatHistoryMarker = "conversation history"
    /// The tail every chat cell's desc ends with: "Press Enter key to navigate
    /// to the action buttons" on 46.9, "Press Enter to navigate to the action
    /// buttons" on 46.10 (2026-11-20 dump). Matched on the part both share.
    static let chatCellActionHint = "to navigate to the action buttons"

    static func isChatSubtree(_ el: any AXNode) -> Bool {
        switch el.role {
        case "AXTextArea": return true
        case "AXScrollArea": return el.desc.lowercased().contains(chatHistoryMarker)
        case "AXCell": return el.desc.hasSuffix(chatCellActionHint)
        default: return false
        }
    }

    /// The float caption element has role "" or AXStaticText, never an
    /// interactive/structural control. Match by value SHAPE only, and never
    /// descend into a chat subtree.
    static func findOverlayCaptionText(_ el: any AXNode, depth: Int = 0) -> (any AXNode)? {
        if depth > 14 { return nil }
        if isChatSubtree(el) { return nil }
        let role = el.role
        if role != "AXCell", role != "AXRow", role != "AXButton",
           role != "AXMenuButton", role != "AXPopUpButton", role != "AXCheckBox",
           looksLikeCaptionValue(el.valueText) {
            return el
        }
        for child in el.children {
            if let f = findOverlayCaptionText(child, depth: depth + 1) { return f }
        }
        return nil
    }

    // MARK: - Title

    static func readTitle(_ window: any AXNode) -> String {
        let title = window.title
        if !title.isEmpty, title != "Webex" { return title }
        return "Webex Meeting"
    }
}
