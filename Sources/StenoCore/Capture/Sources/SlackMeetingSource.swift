import ApplicationServices

/// Reads an active Slack huddle through Accessibility. Distilled from
/// NoteBuddy's Slack capture engine.
///
/// Captions are read from Slack's Transcript/Captions panel when it is open,
/// and otherwise from the caption overlay Slack 4.53 shows over the huddle
/// (`readOverlayCaptions`). Steno never synthesizes presses to turn captions
/// on (too fragile on Slack's Electron UI), so a huddle with captions off
/// captures no lines.
struct SlackMeetingSource: MeetingSource {
    static let bundleId = "com.tinyspeck.slackmacgap"

    /// The Slack app root, built fresh per call like `axAppRoot`, and the
    /// diagnostic writer. Tests pass an in-memory tree and a recorder.
    var appRoot: () -> (any AXNode)? = { axAppRoot(bundleId: SlackMeetingSource.bundleId) }
    var dump: (_ huddleWindow: any AXNode, _ slackRoot: any AXNode) -> Void = {
        SlackCaptureDiagnostics.dumpIfStale(huddleWindow: $0, slackRoot: $1)
    }

    func currentObservation() -> MeetingObservation? {
        guard let slack = appRoot(),
              let window = Self.findHuddleWindow(slack) else { return nil }
        return MeetingObservation(
            platform: .slack,
            meetingId: "",   // Slack huddles expose no stable id; the coordinator treats "" as a continuation
            rawTitle: Self.readTitle(root: slack, huddleWindow: window),
            captions: Self.readCaptions(huddleWindow: window, slackRoot: slack)
        )
    }

    /// A huddle in which capture read no caption line: record the AX structure
    /// so a recurring miss is diagnosable. Here, not in the pure reader, so
    /// tests of the reader never write to the user's ~/.steno.
    func dumpDiagnostics(for platform: MeetingPlatform) {
        guard platform == .slack, let slack = appRoot(), let window = Self.findHuddleWindow(slack) else { return }
        dump(window, slack)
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

    /// The active huddle's window. Evidence in order: a window titled
    /// `Huddle:` or `Huddle with` (Slack before 4.53); a window holding a Leave
    /// Huddle control (Slack 4.53 titles the huddle window after its channel and
    /// the main window after the user's view, so no title names the huddle);
    /// then an ambiguous huddle title.
    static func findHuddleWindow(_ slack: any AXNode) -> (any AXNode)? {
        let windows = slack.children
        if let active = windows.first(where: { classify($0.title) == .active }) { return active }
        if let live = windows.first(where: { hasLeaveControl($0) }) { return live }
        return windows.first { classify($0.title) == .fallback }
    }

    /// Subtrees that hold content, not huddle chrome: chat and channel lists,
    /// the sidebar outline, the gallery table, and the menu bar. A message's own
    /// controls must never read as the user's call, and skipping them keeps the
    /// walk to the window chrome (about 180 of 650 nodes in an idle main window).
    static let leaveSearchSkippedRoles: Set<String> = ["AXList", "AXOutline", "AXTable", "AXMenuBar"]

    /// Whether a window holds the Leave Huddle button that Slack shows only
    /// while the user is in a call: the huddle toolbar's and bottom bar's
    /// `Leave Huddle`, or the channel header's `Leave huddle`.
    static func hasLeaveControl(_ el: any AXNode, depth: Int = 0) -> Bool {
        if el.role == "AXButton", el.desc.caseInsensitiveCompare("Leave huddle") == .orderedSame { return true }
        guard depth < 25, !leaveSearchSkippedRoles.contains(el.role) else { return false }
        return el.children.contains { hasLeaveControl($0, depth: depth + 1) }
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

    /// The huddle's title. A `Huddle:` or `Huddle with` window title is read as
    /// before. Otherwise Slack 4.53's bottom bar names the call (`Huddle in `
    /// or `Huddle with ` then the channel or person), the same in every window
    /// state; window titles there change as the user browses, and the
    /// coordinator would split the call on each change. An ambiguous huddle
    /// title is kept as the last resort, and no title becomes the safe default.
    static func readTitle(root: any AXNode, huddleWindow: any AXNode) -> String {
        if classify(huddleWindow.title) == .active { return readableTitle(fromWindowTitle: huddleWindow.title) }
        for window in root.children {
            if let name = bottomBarHuddleName(window) { return "Huddle: " + name }
        }
        return classify(huddleWindow.title) == .fallback ? huddleWindow.title : ""
    }

    static let bottomBarHuddleLabels: Set<String> = ["Huddle in", "Huddle with"]

    /// The name after a `Huddle in` or `Huddle with` static text among its
    /// siblings, searched outside content subtrees like the leave control.
    static func bottomBarHuddleName(_ el: any AXNode, depth: Int = 0) -> String? {
        guard depth < 25, !leaveSearchSkippedRoles.contains(el.role) else { return nil }
        let kids = el.children
        for (i, kid) in kids.enumerated() where kid.role == "AXStaticText" && i + 1 < kids.count {
            let label = kid.valueText.trimmingCharacters(in: .whitespaces)
            let name = kids[i + 1].valueText.trimmingCharacters(in: .whitespaces)
            if bottomBarHuddleLabels.contains(label), kids[i + 1].role == "AXStaticText", !name.isEmpty { return name }
        }
        for kid in kids {
            if let name = bottomBarHuddleName(kid, depth: depth + 1) { return name }
        }
        return nil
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

    static func readCaptions(huddleWindow: any AXNode, slackRoot: any AXNode) -> [CapturedLine] {
        // Primary: a labeled caption container (Transcript/Captions panel) whose
        // children are the alternating speaker/text static texts.
        if let container = findCaptionContainer(huddleWindow: huddleWindow, slackRoot: slackRoot) {
            let items = parseCaptionItems(container)
            if !items.isEmpty { return items }
            let lines = parseCaptions(fromStaticTexts: collectStaticTexts(container))
            if !lines.isEmpty { return lines }
        }
        // Slack 4.53's caption overlay, shown over the huddle when the
        // Captions panel is closed. Searched in every window: the huddle window
        // is not always first in window order.
        for window in [huddleWindow] + slackRoot.children {
            let overlay = readOverlayCaptions(window)
            if !overlay.isEmpty { return overlay }
        }
        // Fallback: some Slack builds render each caption as a single combined
        // "Speaker: text" static text inside an unlabeled group with no caption
        // descriptor, so the labeled search above finds nothing. Recognize those
        // lines by shape within a huddle-titled window only: a huddle found by
        // its leave control may be the main workspace window, whose chat holds
        // messages of the same shape.
        if classify(huddleWindow.title) != .unrelated {
            let combined = readCombinedCaptions(huddleWindow: huddleWindow)
            if !combined.isEmpty { return combined }
        }
        return []
    }

    /// Locate Slack's caption container. Searches the huddle window first, then
    /// every other Slack window, because newer Slack can render the transcript
    /// panel in the main workspace window rather than the popped-out huddle
    /// window. Within each window it tries Slack's known descriptions first, then
    /// a role-gated keyword match to tolerate descriptor drift.
    static func findCaptionContainer(huddleWindow: any AXNode, slackRoot: any AXNode) -> (any AXNode)? {
        var windows = [huddleWindow]
        windows.append(contentsOf: slackRoot.children)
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
    static func findKeywordContainer(_ el: any AXNode, depth: Int = 0) -> (any AXNode)? {
        guard depth <= 15 else { return nil }
        if looksLikeCaptionContainer(role: el.role, desc: el.desc, title: el.title) {
            return el
        }
        for child in el.children {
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

    /// Slack 4.53 Transcript items: each list child, once single-child wrappers
    /// are unwrapped, holds an avatar group, a name group, and a text group. An
    /// item with exactly two text-bearing children reads as speaker (the first)
    /// and text (the second, its runs joined), so a growing line split into
    /// runs (older, " ", newer) neither gains extra spaces nor has a title-cased
    /// run mistaken for a speaker. The header item (one text-bearing child)
    /// reads as nothing.
    static func parseCaptionItems(_ container: any AXNode) -> [CapturedLine] {
        var list = container
        while list.role != "AXList", list.children.count == 1 { list = list.children[0] }
        return list.children.compactMap { item in
            var node = item
            while node.children.count == 1 { node = node.children[0] }
            let parts = node.children.map { joinedRuns(collectStaticTexts($0)) }.filter { !$0.isEmpty }
            guard parts.count == 2 else { return nil }
            return CapturedLine(speaker: parts[0], text: parts[1])
        }
    }

    /// Join text runs with single spaces, dropping whitespace-only runs.
    static func joinedRuns(_ runs: [String]) -> String {
        runs.joined(separator: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: - Caption overlay (Slack 4.53)

    /// One overlay caption: the name, a lone `:`, then the text runs (older,
    /// " ", newer while the line grows). Seen live on 2026-12-02. A lone `:`
    /// anywhere after the name means several captions, not one.
    static func overlayLine(_ wrapper: any AXNode) -> CapturedLine? {
        let texts = collectStaticTexts(wrapper)
        guard texts.count >= 3, texts[1] == ":", !texts[2...].contains(":") else { return nil }
        let speaker = texts[0].trimmingCharacters(in: .whitespaces)
        let text = joinedRuns(Array(texts[2...]))
        guard !speaker.isEmpty, !text.isEmpty else { return nil }
        return CapturedLine(speaker: speaker, text: text)
    }

    /// The overlay: a group of groups, at least one of them a caption (others
    /// are events such as "Captions have been turned on."). Searched outside
    /// content subtrees, so a chat list can never match.
    static func findOverlay(_ el: any AXNode, depth: Int = 0) -> (any AXNode)? {
        guard depth < 30, !leaveSearchSkippedRoles.contains(el.role) else { return nil }
        let kids = el.children
        if el.role == "AXGroup", !kids.isEmpty, kids.allSatisfy({ $0.role == "AXGroup" }),
           kids.contains(where: { overlayLine($0) != nil }) {
            return el
        }
        for kid in kids {
            if let found = findOverlay(kid, depth: depth + 1) { return found }
        }
        return nil
    }

    static func readOverlayCaptions(_ window: any AXNode) -> [CapturedLine] {
        findOverlay(window)?.children.compactMap(overlayLine) ?? []
    }

    /// Collect non-empty AXStaticText values under a container, shallow enough
    /// (depth <= 5) to stay within the caption list and skip surrounding chrome.
    static func collectStaticTexts(_ container: any AXNode) -> [String] {
        var texts: [String] = []
        func walk(_ el: any AXNode, depth: Int) {
            guard depth <= 5 else { return }
            if el.role == "AXStaticText" {
                let val = el.valueText
                if !val.isEmpty { texts.append(val) }
            }
            for child in el.children { walk(child, depth: depth + 1) }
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
    static func collectCaptionLikeStaticTexts(_ root: any AXNode, maxDepth: Int = 20) -> [String] {
        var texts: [String] = []
        func walk(_ el: any AXNode, depth: Int) {
            guard depth <= maxDepth else { return }
            if el.role == "AXStaticText" {
                let v = el.valueText
                if looksLikeCombinedCaption(v) { texts.append(v) }
            }
            for child in el.children { walk(child, depth: depth + 1) }
        }
        walk(root, depth: 0)
        return texts
    }

    /// Content-based fallback: scan the huddle window for AXStaticText leaves that
    /// are themselves full "Speaker: text" captions. Used when no labeled caption
    /// container exists. Scoped to the huddle window so unrelated chat messages in
    /// the main workspace window are never mistaken for captions.
    static func readCombinedCaptions(huddleWindow: any AXNode) -> [CapturedLine] {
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
                lines.append(CapturedLine(speaker: speaker, text: joinedRuns([captionText])))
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
