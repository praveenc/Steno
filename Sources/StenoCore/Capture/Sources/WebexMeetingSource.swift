import ApplicationServices
import Foundation

/// Reads an active Cisco WebEx meeting through Accessibility. Distilled from
/// NoteBuddy's WebEx capture engine.
///
/// WebEx hosts the meeting window in one of several processes depending on
/// version, and renders captions in one of three layouts. We attach to whichever
/// process currently hosts an in-meeting window, then read captions from the
/// best available source: the structured "Captions" panel, the unified-hub
/// AXCell rows, or (only when neither panel is open) the floating overlay.
struct WebexMeetingSource: MeetingSource {
    static let bundleIds = [
        "com.webex.meetingmanager",
        "Cisco-Systems.Spark",
        "com.cisco.washost",
        "com.cisco.webex.Cisco-WebEx-Start",
    ]

    func currentObservation() -> MeetingObservation? {
        guard let (root, window) = Self.findMeeting() else { return nil }
        let lines = Self.readAllCaptions(root)
        return MeetingObservation(
            platform: .webex,
            meetingId: "",   // read-only path exposes no stable id; coordinator treats "" as a continuation
            rawTitle: Self.readTitle(window),
            transcriptText: renderTranscript(lines)
        )
    }

    // MARK: - Detection

    /// The app root and in-meeting window for the first WebEx process that
    /// currently hosts a meeting window, or nil.
    static func findMeeting() -> (root: AXUIElement, window: AXUIElement)? {
        for bid in bundleIds {
            guard let root = axAppRoot(bundleId: bid) else { continue }
            if let window = findMeetingWindow(root) { return (root, window) }
        }
        return nil
    }

    /// The richest window whose subtree carries an in-call toolbar signal.
    static func findMeetingWindow(_ root: AXUIElement) -> AXUIElement? {
        let candidates = axWindows(root).filter { windowHasMeetingToolbar($0) }
        return candidates.max { axChildren($0).count < axChildren($1).count }
    }

    /// True when the subtree looks like a live meeting: a closed-caption or
    /// leave/end button, or the meeting-duration timer. Every signal is a
    /// meeting-only element so the always-running hub process does not mint
    /// phantom sessions.
    static func windowHasMeetingToolbar(_ el: AXUIElement, depth: Int = 0) -> Bool {
        if depth > 14 { return false }
        let role = axRole(el)
        if role == "AXButton" {
            let label = (axTitle(el) + " " + axDesc(el)).lowercased()
            if label.contains("closed caption") || label == "cc" { return true }
            if label.contains("leave meeting") || label.contains("end meeting")
                || label.contains("leave call") || label.contains("end call") { return true }
        }
        if role == "AXStaticText", axDesc(el) == "Meeting duration" { return true }
        for child in axChildren(el) {
            if windowHasMeetingToolbar(child, depth: depth + 1) { return true }
        }
        return false
    }

    // MARK: - Captions (panel > hub cells > floating overlay)

    static func readAllCaptions(_ root: AXUIElement) -> [CapturedLine] {
        let panel = readPanelCaptions(root)
        if !panel.isEmpty { return panel }
        let hub = readHubCellCaptions(root)
        if !hub.isEmpty { return hub }
        return readOverlayCaptions(root)
    }

    /// Locate the "Captions" AXGroup (parent of the per-line groups).
    static func findCaptionsGroup(_ el: AXUIElement, depth: Int = 0) -> AXUIElement? {
        if depth > 16 { return nil }
        if axRole(el) == "AXGroup" {
            if axTitle(el) == "Captions" || axDesc(el) == "Captions" {
                if axChildren(el).contains(where: { axRole($0) == "AXGroup" }) { return el }
            }
        }
        for child in axChildren(el) {
            if let found = findCaptionsGroup(child, depth: depth + 1) { return found }
        }
        return nil
    }

    static func readPanelCaptions(_ root: AXUIElement) -> [CapturedLine] {
        for win in axWindows(root) {
            let lines = readPanelCaptionsInWindow(win)
            if !lines.isEmpty { return lines }
        }
        return []
    }

    static func readPanelCaptionsInWindow(_ window: AXUIElement) -> [CapturedLine] {
        guard let group = findCaptionsGroup(window) else { return [] }
        var out: [CapturedLine] = []
        for line in axChildren(group) where axRole(line) == "AXGroup" {
            let texts = axChildren(line)
                .filter { axRole($0) == "AXStaticText" }
                .compactMap { axString($0, kAXValueAttribute) ?? axString($0, kAXTitleAttribute) }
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

    static func readHubCellCaptions(_ root: AXUIElement) -> [CapturedLine] {
        var out: [CapturedLine] = []
        func scan(_ el: AXUIElement, _ depth: Int) {
            if depth > 26 { return }
            if axRole(el) == "AXCell", let line = parseHubCell(desc: axDesc(el)) { out.append(line) }
            for c in axChildren(el) { scan(c, depth + 1) }
        }
        for w in axWindows(root) { scan(w, 0) }
        return out
    }

    /// UI labels shaped like "Word: text" that are not captions.
    static let floatLabelDenylist = ["status:", "send to:", "host:", "host key:",
        "attendee id:", "access code:", "meeting number:", "url:", "video address:", "audio connection:"]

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
               !floatLabelDenylist.contains(where: { lowerSpk == $0 || lowerSpk.hasPrefix($0) }),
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

    static func readOverlayCaptions(_ root: AXUIElement) -> [CapturedLine] {
        for win in axWindows(root) {
            guard let textEl = findOverlayCaptionText(win) else { continue }
            let raw = axString(textEl, kAXValueAttribute) ?? axString(textEl, kAXTitleAttribute) ?? ""
            let lines = parseOverlay(value: raw)
            if !lines.isEmpty { return lines }
        }
        return []
    }

    /// The float caption element has role "" or AXStaticText, never an
    /// interactive/structural control. Match by value SHAPE only.
    static func findOverlayCaptionText(_ el: AXUIElement, depth: Int = 0) -> AXUIElement? {
        if depth > 14 { return nil }
        let role = axRole(el)
        if role != "AXCell", role != "AXRow", role != "AXButton",
           role != "AXMenuButton", role != "AXPopUpButton", role != "AXCheckBox",
           looksLikeCaptionValue(axValueText(el)) {
            return el
        }
        for child in axChildren(el) {
            if let f = findOverlayCaptionText(child, depth: depth + 1) { return f }
        }
        return nil
    }

    // MARK: - Title

    static func readTitle(_ window: AXUIElement) -> String {
        let title = axTitle(window)
        if !title.isEmpty, title != "Webex" { return title }
        return "Webex Meeting"
    }
}
