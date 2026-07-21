import ApplicationServices

/// Reads an active Slack huddle through Accessibility. Distilled from
/// NoteBuddy's Slack capture engine.
///
/// Captions only exist in Slack's AX tree while the user has the
/// Transcript/Captions panel open; Steno never synthesizes presses to open it
/// (too fragile on Slack's Electron UI), so a huddle with the panel closed
/// simply captures no lines.
struct SlackMeetingSource: MeetingSource {
    static let bundleId = "com.tinyspeck.slackmacgap"

    func currentObservation() -> MeetingObservation? {
        guard let slack = axAppRoot(bundleId: Self.bundleId),
              let window = Self.findHuddleWindow(slack) else { return nil }
        let lines = Self.readCaptions(huddleWindow: window, slackRoot: slack)
        return MeetingObservation(
            platform: .slack,
            meetingId: "",   // Slack huddles expose no stable id; the coordinator treats "" as a continuation
            rawTitle: Self.readTitle(window),
            captions: lines
        )
    }

    // MARK: - Huddle window detection

    /// Pure classification of a Slack window title. Post-call states
    /// ("Huddle ended", "You left the huddle") and the Huddles browser must be
    /// rejected so a lingering window does not look like an active call.
    enum HuddleTitle: Equatable { case active, reject, fallback, unrelated }

    static func classify(_ title: String) -> HuddleTitle {
        let t = title.lowercased()
        guard t.contains("huddle") else { return .unrelated }
        if t.hasPrefix("huddle:") || t.hasPrefix("huddle with ") { return .active }
        if t.contains("preview") { return .reject }
        if t.contains("huddles") { return .reject }
        if t.contains("ended") { return .reject }
        if t.contains("left") { return .reject }
        if t.contains("start") { return .reject }
        if t.contains("join") { return .reject }
        return .fallback
    }

    static func findHuddleWindow(_ slack: AXUIElement) -> AXUIElement? {
        var fallback: AXUIElement?
        for child in axChildren(slack) {
            switch classify(axTitle(child)) {
            case .active: return child
            case .fallback: fallback = fallback ?? child
            case .reject, .unrelated: continue
            }
        }
        return fallback
    }

    // MARK: - Title

    /// Parse a display title out of the huddle window title.
    /// Forms seen: "Huddle: @Person - Amazon - Slack", "Huddle with Person".
    static func readableTitle(fromWindowTitle title: String) -> String {
        if let range = title.range(of: "Huddle: ") {
            let rest = String(title[range.upperBound...])
            let namePart: String
            if let dash = rest.range(of: " - ") {
                namePart = String(rest[..<dash.lowerBound])
            } else {
                namePart = rest
            }
            return "Huddle: " + namePart.replacingOccurrences(of: "@", with: "")
                .trimmingCharacters(in: .whitespaces)
        }
        return title
    }

    static func readTitle(_ window: AXUIElement) -> String {
        readableTitle(fromWindowTitle: axTitle(window))
    }

    // MARK: - Captions

    /// AX roles that can host Slack's caption list. Role-gating the keyword
    /// match keeps an incidental label that merely mentions "caption" from being
    /// mistaken for the transcript container.
    static let captionContainerRoles: Set<String> = ["AXList", "AXScrollArea", "AXGroup", "AXTable"]
    /// Descriptions Slack has used for the caption container across versions.
    static let captionContainerDescs = ["Transcript", "Captions"]
    /// Case-insensitive keywords that mark a caption container when the exact
    /// descriptions above drift in a newer Slack build.
    static let captionKeywords = ["transcript", "caption"]

    static func readCaptions(huddleWindow: AXUIElement, slackRoot: AXUIElement) -> [CapturedLine] {
        // Primary: a labeled caption container (Transcript/Captions panel) whose
        // children are the alternating speaker/text static texts.
        if let container = findCaptionContainer(huddleWindow: huddleWindow, slackRoot: slackRoot) {
            let lines = parseCaptions(fromStaticTexts: collectStaticTexts(container))
            if !lines.isEmpty { return lines }
        }
        // Fallback: some Slack builds render each caption as a single combined
        // "Speaker: text" static text inside an unlabeled group with no caption
        // descriptor, so the labeled search above finds nothing. Recognize those
        // lines by shape within the huddle window only (never the main workspace
        // window, which holds unrelated chat messages of the same shape).
        let combined = readCombinedCaptions(huddleWindow: huddleWindow)
        if !combined.isEmpty { return combined }
        // Nothing either way. Record the AX structure once (throttled) so a
        // recurring miss is diagnosable; capture never depended on this and keeps
        // reporting an empty huddle.
        SlackCaptureDiagnostics.dumpIfStale(huddleWindow: huddleWindow, slackRoot: slackRoot)
        return []
    }

    /// Locate Slack's caption container. Searches the huddle window first, then
    /// every other Slack window, because newer Slack can render the transcript
    /// panel in the main workspace window rather than the popped-out huddle
    /// window. Within each window it tries Slack's known descriptions first, then
    /// a role-gated keyword match to tolerate descriptor drift.
    static func findCaptionContainer(huddleWindow: AXUIElement, slackRoot: AXUIElement) -> AXUIElement? {
        var windows = [huddleWindow]
        windows.append(contentsOf: axChildren(slackRoot))
        for window in windows {
            for desc in captionContainerDescs {
                if let el = findElement(window, desc: desc, maxDepth: 15) { return el }
            }
            if let el = findKeywordContainer(window) { return el }
        }
        return nil
    }

    /// Depth-first search for a role-gated element whose description or title
    /// contains a caption keyword.
    static func findKeywordContainer(_ el: AXUIElement, depth: Int = 0) -> AXUIElement? {
        guard depth <= 15 else { return nil }
        if looksLikeCaptionContainer(role: axRole(el), desc: axDesc(el), title: axTitle(el)) {
            return el
        }
        for child in axChildren(el) {
            if let found = findKeywordContainer(child, depth: depth + 1) { return found }
        }
        return nil
    }

    /// Pure predicate: whether an element with this role and combined
    /// description/title looks like Slack's caption container. The role must be
    /// a list-like container and the text must contain a caption keyword.
    static func looksLikeCaptionContainer(role: String, desc: String, title: String) -> Bool {
        guard captionContainerRoles.contains(role) else { return false }
        let haystack = (desc + " " + title).lowercased()
        return captionKeywords.contains { haystack.contains($0) }
    }

    /// Collect non-empty AXStaticText values under a container, shallow enough
    /// (depth <= 5) to stay within the caption list and skip surrounding chrome.
    static func collectStaticTexts(_ container: AXUIElement) -> [String] {
        var texts: [String] = []
        func walk(_ el: AXUIElement, depth: Int) {
            guard depth <= 5 else { return }
            if axRole(el) == "AXStaticText" {
                let val = axValueText(el)
                if !val.isEmpty { texts.append(val) }
            }
            for child in axChildren(el) { walk(child, depth: depth + 1) }
        }
        walk(container, depth: 0)
        return texts
    }

    // MARK: - Combined-caption fallback

    /// Speaker-side labels that are UI chrome, not people. Kept small; the
    /// multi-word / parenthesized-org requirement below already rejects most
    /// single-word labels on its own.
    static let combinedCaptionSpeakerDenylist = [
        "send to", "host key", "attendee id", "access code",
        "meeting number", "video address", "audio connection",
    ]

    /// Predicate: a single AXStaticText value that already carries a full
    /// "Speaker: text" caption. Newer Slack renders each caption line as one
    /// static text inside an unlabeled group, so the line is recognized by shape
    /// instead of by a container descriptor. Mirrors the WebEx overlay heuristic:
    /// a multi-word (or parenthesized-org) speaker before ": " and non-empty text.
    static func looksLikeCombinedCaption(_ value: String) -> Bool {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard v.count > 8, let colon = v.range(of: ": ") else { return false }
        let speaker = v[..<colon.lowerBound].trimmingCharacters(in: .whitespaces)
        let text = v[colon.upperBound...].trimmingCharacters(in: .whitespaces)
        guard speaker.count >= 2, speaker.count <= 60, !text.isEmpty,
              speaker.contains(" ") || speaker.contains("(") else { return false }
        let lower = speaker.lowercased()
        return !combinedCaptionSpeakerDenylist.contains { lower == $0 || lower.hasPrefix($0) }
    }

    /// Pure parse of combined "Speaker: text" caption static texts into lines.
    /// Each leaf carries its own speaker, unlike the alternating speaker/text
    /// layout that parseCaptions(fromStaticTexts:) handles. Non-caption values
    /// are dropped.
    static func parseCombinedCaptions(fromStaticTexts texts: [String]) -> [CapturedLine] {
        var lines: [CapturedLine] = []
        for t in texts {
            let v = t.trimmingCharacters(in: .whitespacesAndNewlines)
            guard looksLikeCombinedCaption(v), let colon = v.range(of: ": ") else { continue }
            let speaker = String(v[..<colon.lowerBound]).trimmingCharacters(in: .whitespaces)
            let text = String(v[colon.upperBound...]).trimmingCharacters(in: .whitespaces)
            lines.append(CapturedLine(speaker: speaker, text: text))
        }
        return lines
    }

    /// Collect AXStaticText values that look like combined captions. Scans deeper
    /// than collectStaticTexts because the caption group can sit well inside the
    /// huddle window's web area.
    static func collectCaptionLikeStaticTexts(_ root: AXUIElement, maxDepth: Int = 20) -> [String] {
        var texts: [String] = []
        func walk(_ el: AXUIElement, depth: Int) {
            guard depth <= maxDepth else { return }
            if axRole(el) == "AXStaticText" {
                let v = axValueText(el)
                if looksLikeCombinedCaption(v) { texts.append(v) }
            }
            for child in axChildren(el) { walk(child, depth: depth + 1) }
        }
        walk(root, depth: 0)
        return texts
    }

    /// Content-based fallback: scan the huddle window for AXStaticText leaves that
    /// are themselves full "Speaker: text" captions. Used when no labeled caption
    /// container exists. Scoped to the huddle window so unrelated chat messages in
    /// the main workspace window are never mistaken for captions.
    static func readCombinedCaptions(huddleWindow: AXUIElement) -> [CapturedLine] {
        parseCombinedCaptions(fromStaticTexts: collectCaptionLikeStaticTexts(huddleWindow))
    }

    /// Pure parse of Slack's flat static-text list into speaker/text lines.
    /// Slack renders captions as alternating "Speaker", "text", "text"... so we
    /// group text runs under the most recent speaker-looking token.
    static func parseCaptions(fromStaticTexts texts: [String]) -> [CapturedLine] {
        let startIdx = texts.firstIndex {
            !$0.contains("Captions are being generated") && !$0.contains("Change huddle language")
        } ?? 0
        var lines: [CapturedLine] = []
        var idx = startIdx
        while idx < texts.count - 1 {
            let speaker = texts[idx]
            idx += 1
            var knownSpeakers = Set(lines.map(\.speaker))
            knownSpeakers.insert(speaker)
            var captionText = ""
            while idx < texts.count {
                let val = texts[idx]
                if !captionText.isEmpty, looksLikeSpeaker(val, knownSpeakers: knownSpeakers) { break }
                captionText += (captionText.isEmpty ? "" : " ") + val
                idx += 1
            }
            if !captionText.trimmingCharacters(in: .whitespaces).isEmpty {
                lines.append(CapturedLine(speaker: speaker, text: captionText))
            }
        }
        return lines
    }

    /// Heuristic: a token looks like a speaker name if it is a known speaker or
    /// 2 to 4 title-cased words with no sentence punctuation.
    static func looksLikeSpeaker(_ text: String, knownSpeakers: Set<String>) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return false }
        if knownSpeakers.contains(trimmed) { return true }
        let words = trimmed.split(separator: " ")
        if (2...4).contains(words.count) {
            return words.allSatisfy { $0.first?.isUppercase == true && !$0.contains(".") && !$0.contains(",") }
        }
        return false
    }
}
