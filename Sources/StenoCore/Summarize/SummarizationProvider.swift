import Foundation

/// Abstraction over a summarization backend.
///
/// The OpenAI-compatible provider and the Anthropic Messages provider both
/// satisfy this, so the backend is selected by configuration, not code.
protocol SummarizationProvider: Sendable {
    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary
}

/// Builds the instruction and user content sent to a model. Shared by every
/// provider so the requested note shape stays identical across backends.
enum SummaryPrompt {
    static func instruction() -> String {
        """
        You are an expert meeting-notes writer producing executive-ready \
        documentation. Read the transcript in full and write a comprehensive, \
        faithful, standalone meeting note in GitHub-Flavored Markdown that a \
        reader who was not present can fully understand. Respond with ONLY the \
        Markdown note: no code fences, no preamble, no JSON.

        Hard rules:
        - Work from this message alone. Do not call any tool, and do not load \
        any skill or resource: the meeting header and transcript below are all \
        you need.
        - Evidence first. Use only what the transcript supports. Do not invent \
        data, metrics, quotes, names, dates, or outcomes.
        - Preserve detail. Capture every substantive point, decision, number, \
        name, tool, command, link, owner, date, and open question. When in \
        doubt, include it in the most relevant topic or the appendix.
        - Attribute points to the people who actually said them, using their \
        names as they appear in the transcript. If a speaker is unclear, say so \
        ("an attendee noted") rather than guessing.
        - Preserve vivid, memorable, or precise statements as verbatim quotes \
        with attribution (for example: Alice said, "garbage in, garbage out"). \
        Turn routine remarks into concise narrative.
        - Proportionality: scale a topic's depth to its substance. A brief aside \
        gets a sentence; a long technical discussion gets multiple paragraphs \
        with specifics. Never pad a thin topic or compress a rich one.
        - Distinguish a decision (an explicit commitment: "we decided", "we're \
        going with") from a discussion (exploration without commitment). When \
        unsure, treat it as discussion.
        - Omit any section that has no real content. Do not emit empty headings \
        or filler.

        Structure (include a section only when the transcript supports it; the \
        starred sections are required):

        # <concise meeting title>

        ## Participants*
        - <name>
        - <name>

        ## Executive Summary*
        <150 to 200 words: the purpose, the business context, the significant \
        decisions, and the critical takeaways. This is the only summary in the \
        note; do not add a second summary at the end.>

        ## Background and Context*
        <Why this meeting happened now, relevant prior threads or decisions, and \
        the context a reader new to the topic needs to follow the rest.>

        ## Discussion*
        ### <Topic>
        <One sub-section per substantive topic. For each, cover in prose: what \
        prompted it; the discussion itself (data points, positions, tools, \
        commands, examples, quotes with attribution); and the decisions or \
        outcomes, or "Informational, no decisions" when none. Most of the \
        note's detail belongs here.>

        ## Key Decisions*
        <A consolidated rollup of every decision from every topic, so a reader \
        finds them all without reading the whole note. For each decision give \
        its rationale and any dependencies or required approvals when stated.>

        ## Action Items*
        <Every commitment or follow-up, grouped by owner. Each item has an owner \
        and a deadline (or an explicit TBD) and a one-line completion criterion.>

        ## Strategic Considerations
        <Longer-term implications, risks with mitigation, and opportunities, \
        when the discussion warrants it.>

        ## Risks and Open Questions
        <Unresolved questions, blockers, and anything asked but not answered, \
        with who owns the follow-up when stated.>

        ## Announcements
        <Product, policy, or organizational updates and any resources or links \
        shared, when present.>

        ## Appendix
        <Meeting metadata (platform, meeting id, duration, attendee count) \
        from the meeting header or the transcript, any commands or links \
        referenced, acronym definitions, and a short FAQ of questions a \
        reader is likely to ask, each with a concise answer.>

        Before finishing, do a quick self-review: is every fact, decision, tool, \
        command, link, and commitment captured somewhere? Does every action item \
        have an owner and a deadline (or TBD)? Is any topic thinner than the \
        transcript warrants? Patch gaps in place; do not rewrite. Prefer \
        completeness over brevity; never compress the Discussion into terse \
        one-line bullets.
        """
    }

    static func userContent(_ request: SummarizationRequest) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        var header = "Meeting title: \(request.title)\nPlatform: \(request.platform)\n"
        header += "Date: \(formatter.string(from: request.date))\n"
        // Under a minute is a near-empty capture; "45s" in a note's Appendix reads as an error.
        if let duration = request.duration, duration >= 60,
           let label = NotesBrowserModel.durationLabel(duration) {
            header += "Duration: \(label)\n"
        }
        return header + "\nTranscript:\n" + request.transcript
    }
}

/// Reads the `stop_reason` that the Anthropic Messages API and Bedrock
/// InvokeModel (Anthropic models) both return beside the content.
enum StopReason {
    private struct Envelope: Decodable {
        let stopReason: String?
        enum CodingKeys: String, CodingKey { case stopReason = "stop_reason" }
    }

    /// `maxTokens` when the response stopped at the output limit, so the note
    /// is cut off; nil for any other or missing stop reason.
    static func cutOffTokens(in data: Data, maxTokens: Int) -> Int? {
        let reason = (try? JSONDecoder().decode(Envelope.self, from: data))?.stopReason
        return reason == "max_tokens" ? maxTokens : nil
    }
}

/// Turns model text into a `MeetingSummary`, defensively.
///
/// The prompt asks for a Markdown note, so the whole (fence-stripped) response
/// becomes the note `body`, with a title and participants pulled out for the
/// filename and frontmatter. For robustness, a response that is actually a JSON
/// object (an older provider, or a model that ignored the instruction) still
/// decodes into the legacy structured shape. An empty response is a `decode`
/// error handled best-effort by the coordinator.
enum SummaryDecoding {
    private static func extractJSONObject(_ text: String) -> String? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```") {
            if let firstNewline = s.firstIndex(of: "\n") {
                s = String(s[s.index(after: firstNewline)...])
            }
            if let closingFence = s.range(of: "```", options: .backwards) {
                s = String(s[..<closingFence.lowerBound])
            }
            s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if s.hasPrefix("{") && s.hasSuffix("}") { return s }
        if let open = s.firstIndex(of: "{"),
           let close = s.lastIndex(of: "}"),
           open < close {
            return String(s[open...close])
        }
        return nil
    }

    static func decodeSummary(fromModelText text: String) throws -> MeetingSummary {
        let cleaned = stripCodeFence(text)
        guard !cleaned.isEmpty else {
            throw SummarizationError.decode("Model output was empty")
        }
        if let json = decodeJSON(cleaned) { return json }
        return MeetingSummary.fromMarkdown(cleaned)
    }

    /// Try to read the legacy JSON shape. Returns nil when there is no JSON
    /// object, when it fails to parse, or when it carries no content (a stray
    /// brace span inside a Markdown note), so the caller falls back to Markdown.
    private static func decodeJSON(_ text: String) -> MeetingSummary? {
        guard let json = extractJSONObject(text), let data = json.data(using: .utf8) else {
            return nil
        }
        guard let summary = try? JSONDecoder().decode(MeetingSummary.self, from: data),
              summary.isNonTrivial else {
            return nil
        }
        return summary
    }

    /// Strip one wrapping ``` code fence, if present, and trim.
    private static func stripCodeFence(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.hasPrefix("```") else { return s }
        if let firstNewline = s.firstIndex(of: "\n") {
            s = String(s[s.index(after: firstNewline)...])
        }
        if let closingFence = s.range(of: "```", options: .backwards) {
            s = String(s[..<closingFence.lowerBound])
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
