import Foundation

/// How hard the model should think. Mapped per provider: the OpenAI Responses
/// shape carries it as `reasoning.effort`; the Anthropic Messages shape maps it
/// differently (a thinking budget), which is a documented follow-up.
enum ReasoningEffort: String, Codable, Sendable, CaseIterable {
    case low
    case medium
    case high
}

/// The HTTP authentication style a provider uses.
///
/// Bearer covers Bedrock Mantle, OpenAI, OpenRouter, and most OpenAI-compatible
/// endpoints. The Anthropic direct API uses an `x-api-key` header instead.
enum AuthScheme: String, Codable, Sendable {
    case bearer
    case anthropicApiKey
}

/// Which provider implementation to use. The endpoint and model are separate
/// configuration, so one family value covers many concrete endpoints.
enum ProviderFamily: String, Codable, Sendable, CaseIterable {
    case openAICompatible
    case anthropicMessages
    /// Amazon Bedrock runtime InvokeModel, signed with AWS SigV4. The default:
    /// no long-lived key, credentials resolved from an AWS profile at call time.
    case bedrockRuntimeSigV4
    /// The local kiro-cli command-line tool. It owns authentication (a Builder ID
    /// or internal login) and model access, so Steno stores no key for it.
    case kiroCLI
    /// OpenRouter's Chat Completions API with a bearer key; many models, some free.
    case openRouter

    /// The families the provider picker offers, in display order. A family not
    /// listed here can still be configured on disk and summarizes normally, but
    /// the picker reads it as the first entry so it always shows a valid
    /// selection. Families are opened up one change at a time.
    static let selectable: [ProviderFamily] = [.bedrockRuntimeSigV4, .anthropicMessages, .openRouter, .kiroCLI]

    /// Whether this family authenticates with a bearer or API key the user
    /// supplies. Bedrock signs with an AWS profile and kiro-cli owns its own
    /// login, so neither offers a key field: a secret pasted there would be
    /// misread as a profile name.
    var usesProviderKey: Bool {
        switch self {
        case .openAICompatible, .anthropicMessages, .openRouter: true
        case .bedrockRuntimeSigV4, .kiroCLI: false
        }
    }

    /// Whether this family's request carries `reasoningEffort`, so Settings shows
    /// the Reasoning row only where the value has an effect.
    var sendsReasoningEffort: Bool {
        switch self {
        case .openAICompatible: true
        case .anthropicMessages, .bedrockRuntimeSigV4, .kiroCLI, .openRouter: false
        }
    }

    /// Whether this family's request carries `maxOutputTokens` as `max_tokens`,
    /// so Settings shows the Maximum note length row only where it has an effect.
    /// The OpenAI-compatible body sends no output limit; kiro-cli takes none.
    var sendsMaxOutputTokens: Bool {
        switch self {
        case .anthropicMessages, .bedrockRuntimeSigV4, .openRouter: true
        case .openAICompatible, .kiroCLI: false
        }
    }

    /// The label shown in the provider picker and the Active Provider family
    /// row: the provider name, then how it authenticates.
    var displayName: String {
        switch self {
        case .openAICompatible: "OpenAI-compatible"
        case .anthropicMessages: "Anthropic (API key)"
        case .bedrockRuntimeSigV4: "Amazon Bedrock (SigV4)"
        case .kiroCLI: "Kiro CLI (local login)"
        case .openRouter: "OpenRouter (API key)"
        }
    }
}

/// Where the bearer token is read from. The secret itself is never stored here
/// or in the settings file: this is only a pointer to where it lives.
enum KeyReference: Codable, Sendable, Equatable {
    case environment(String)
    case keychain(service: String, account: String)
    /// A named AWS profile (from ~/.aws/config or ~/.aws/credentials) used by the
    /// SigV4 provider. Not a bearer token: it points at where credentials are
    /// resolved, and an empty name means the default profile.
    case awsProfile(String)
    /// A non-secret sentinel for the local kiro-cli provider, which needs no
    /// stored credential: kiro-cli owns its own login.
    case kiroCLI
}

/// Errors surfaced by the summarization path. The coordinator catches all of
/// them, records a status, and never lets any reach capture.
enum SummarizationError: Error, Equatable, Sendable {
    case notConfigured(String)
    case noAccess(String)
    case network(String)
    case decode(String)
}

extension SummarizationError {
    /// Build a `.noAccess` error from a non-success HTTP response, folding in a
    /// trimmed snippet of the response body so the surfaced message names the
    /// real cause (an unsupported model, an invalid token) instead of a bare
    /// status code. The body is provider error text, never the request token.
    static func http(status: Int, body: Data) -> SummarizationError {
        let text = String(data: body, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else {
            return .noAccess("Provider returned HTTP \(status)")
        }
        let clipped = text.count > 300 ? String(text.prefix(300)) + "..." : text
        return .noAccess("Provider returned HTTP \(status): \(clipped)")
    }
}

/// The content and context handed to a provider to summarize one meeting.
struct SummarizationRequest: Sendable {
    var transcript: String
    var title: String
    var platform: String
    var date: Date
    var duration: TimeInterval?

    init(
        transcript: String,
        title: String,
        platform: String,
        date: Date,
        duration: TimeInterval? = nil
    ) {
        self.transcript = transcript
        self.title = title
        self.platform = platform
        self.date = date
        self.duration = duration
    }
}

/// Lightweight meeting context, derived from a capture session at session end or
/// parsed from a transcript filename during backfill. The model still infers
/// participants and its own title from the transcript; this only seeds context.
struct MeetingContext: Sendable, Equatable {
    var title: String
    var platform: String
    var date: Date
    var duration: TimeInterval?

    init(title: String, platform: String, date: Date, duration: TimeInterval? = nil) {
        self.title = title
        self.platform = platform
        self.date = date
        self.duration = duration
    }

    /// The largest meeting length the modification-time fallback will trust. The
    /// timestamp span (from the caption stamps) and the persisted sidecar
    /// duration are exact and are not subject to this ceiling; only the mtime
    /// guess is, because a later file touch inflates it without bound. Twelve
    /// hours comfortably covers a real meeting while rejecting a next-day touch.
    static let maxPlausibleMtimeDuration: TimeInterval = 12 * 3600

    /// Best-effort context from a transcript file name and its modification date.
    static func fromTranscript(_ url: URL, fileManager: FileManager = .default) -> MeetingContext {
        let parsed = TranscriptFileName.parse(url.lastPathComponent)
        let id = parsed?.meetingId ?? ""
        // Prefer the real title captured in the sidecar; fall back to the meeting
        // id from the file name, then to a safe default.
        let sidecar = TranscriptSidecar.load(forTranscript: url, fileManager: fileManager)
        let title: String
        if let sidecar, TitleHygiene.isReal(sidecar.title) {
            title = sidecar.title
        } else {
            title = (id.isEmpty || id == "unknown") ? "Untitled meeting" : id
        }
        let mtime = (try? fileManager.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? nil
        let start = parsed?.start
        // Duration prefers the value persisted in the sidecar at finalize, so the
        // Notes list need not re-read the whole transcript on every refresh. When
        // it is absent (a legacy transcript, or a sidecar written before this
        // field), fall back to the caption timestamp span read from the body,
        // then to the file-name start to modification-time estimate. The mtime
        // estimate is only a guess: any later touch (re-summarize, merge, backup,
        // or an editor) moves mtime far past the real end, so a span beyond a
        // sane ceiling is rejected as fabricated rather than shown as a
        // multi-hour meeting.
        let duration: TimeInterval? = {
            if let stored = sidecar?.duration, stored > 0 {
                return stored
            }
            if let text = try? String(contentsOf: url, encoding: .utf8),
               let span = TranscriptTimestamp.span(in: text),
               span.last > span.first {
                return span.last.timeIntervalSince(span.first)
            }
            guard let start, let mtime, mtime > start else { return nil }
            let estimate = mtime.timeIntervalSince(start)
            // A real meeting rarely runs past this; a larger mtime gap is almost
            // certainly a later file touch, so prefer no duration over a wrong one.
            guard estimate <= maxPlausibleMtimeDuration else { return nil }
            return estimate
        }()
        return MeetingContext(
            title: title,
            platform: parsed?.platform ?? "Meeting",
            date: start ?? mtime ?? Date(),
            duration: duration
        )
    }
}
