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
        You are an expert meeting-notes writer. Read the transcript in full and \
        write a thorough, faithful meeting note in GitHub-Flavored Markdown. \
        Respond with ONLY the Markdown note: no code fences, no preamble, no JSON.

        Rules:
        - Preserve detail. Capture every substantive point, decision, number, \
        name, tool, owner, date, and open question. Do not drop something just \
        because it seems minor. When in doubt, include it.
        - Preserve vivid, memorable, or precise statements as verbatim quotes \
        with speaker attribution (for example: Alice said, "garbage in, garbage \
        out"). Turn routine remarks into concise narrative.
        - Do not invent anything. Use only what the transcript supports. Attribute \
        points to the people who actually said them, using their names as they \
        appear in the transcript.
        - Omit any section that has no content. Do not pad.

        Use this structure:

        # <concise meeting title>

        ## Participants
        - <name>
        - <name>

        ## Executive Summary
        <2 to 4 sentences on the purpose and the outcomes.>

        ## Discussion
        ### <Topic>
        <What prompted the topic, what was said (with quotes where they add \
        value), and what was concluded. Write in clear prose, one sub-section per \
        substantive topic. Most of the note's detail belongs here.>

        ## Decisions
        - <decision, with its rationale and owner when stated>

        ## Action Items
        - <owner>: <task> (due <date or TBD>)

        ## Risks and Open Questions
        - <risk or unresolved question>

        ## Key Takeaways
        - <takeaway>

        Prefer completeness over brevity. Do not compress the Discussion into \
        terse one-line bullets.
        """
    }

    static func userContent(_ request: SummarizationRequest) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        var header = "Meeting title: \(request.title)\nPlatform: \(request.platform)\n"
        header += "Date: \(formatter.string(from: request.date))\n"
        return header + "\nTranscript:\n" + request.transcript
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
    static func extractJSONObject(_ text: String) -> String? {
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
