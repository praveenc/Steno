import Foundation

/// Abstraction over a summarization backend.
///
/// The OpenAI-compatible provider and the Anthropic Messages provider both
/// satisfy this, so the backend is selected by configuration, not code.
protocol SummarizationProvider: Sendable {
    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary
}

/// Builds the instruction and user content sent to a model. Shared by both
/// providers so the requested JSON shape stays identical across backends.
enum SummaryPrompt {
    static func instruction() -> String {
        """
        You summarize meeting transcripts. Respond with ONLY a JSON object, with \
        no prose and no code fences, using exactly these keys:
        {
          "title": string,
          "overview": string,
          "participants": [string],
          "keyPoints": [string],
          "decisions": [string],
          "actionItems": [{ "owner": string or null, "task": string }],
          "followUps": [string],
          "topics": [string] or null
        }
        Infer participants from the speakers in the transcript. Keep every entry \
        concise. Use an empty array (or null for topics) when a section has no \
        content. Do not invent content that is not supported by the transcript.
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
/// Models sometimes wrap JSON in code fences or add stray prose. This strips a
/// fence and, failing a clean parse, extracts the outermost brace-delimited
/// object before decoding. A parse failure is a `decode` error handled
/// best-effort by the coordinator.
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
        guard let json = extractJSONObject(text), let data = json.data(using: .utf8) else {
            throw SummarizationError.decode("Model output did not contain a JSON object")
        }
        do {
            return try JSONDecoder().decode(MeetingSummary.self, from: data)
        } catch {
            throw SummarizationError.decode("Could not decode the summary JSON")
        }
    }
}
