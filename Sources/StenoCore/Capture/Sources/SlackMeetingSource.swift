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
        let lines = Self.readCaptions(window)
        return MeetingObservation(
            platform: .slack,
            meetingId: "",   // Slack huddles expose no stable id; the coordinator treats "" as a continuation
            rawTitle: Self.readTitle(window),
            transcriptText: renderTranscript(lines)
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

    static func readCaptions(_ window: AXUIElement) -> [CapturedLine] {
        let transcript = findElement(window, desc: "Transcript", maxDepth: 15)
            ?? findElement(window, desc: "Captions", maxDepth: 15)
        guard let transcript else { return [] }

        var texts: [String] = []
        func collectTexts(_ el: AXUIElement, depth: Int = 0) {
            guard depth <= 5 else { return }
            if axRole(el) == "AXStaticText" {
                let val = axValueText(el)
                if !val.isEmpty { texts.append(val) }
            }
            for child in axChildren(el) { collectTexts(child, depth: depth + 1) }
        }
        collectTexts(transcript)
        return parseCaptions(fromStaticTexts: texts)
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
