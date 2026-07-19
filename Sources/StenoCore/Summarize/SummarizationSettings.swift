import Foundation

/// Persisted summarization configuration.
///
/// Safe defaults let summarization run before any settings UI exists (that UI is
/// onboarding-setup). The bearer token is never stored here: `keyReference` only
/// points at where the secret lives (an environment variable or the Keychain).
struct SummarizationSettings: Codable, Sendable, Equatable {
    var enabled: Bool
    var providerFamily: ProviderFamily
    var endpointBaseURL: URL
    var model: String
    var reasoningEffort: ReasoningEffort
    var authScheme: AuthScheme
    var keyReference: KeyReference
    var automaticOnEnd: Bool
    var minimumTranscriptCharacters: Int
    /// nil means the default summaries directory.
    var summariesDirectoryPath: String?

    init(
        enabled: Bool,
        providerFamily: ProviderFamily,
        endpointBaseURL: URL,
        model: String,
        reasoningEffort: ReasoningEffort,
        authScheme: AuthScheme,
        keyReference: KeyReference,
        automaticOnEnd: Bool,
        minimumTranscriptCharacters: Int,
        summariesDirectoryPath: String? = nil
    ) {
        self.enabled = enabled
        self.providerFamily = providerFamily
        self.endpointBaseURL = endpointBaseURL
        self.model = model
        self.reasoningEffort = reasoningEffort
        self.authScheme = authScheme
        self.keyReference = keyReference
        self.automaticOnEnd = automaticOnEnd
        self.minimumTranscriptCharacters = minimumTranscriptCharacters
        self.summariesDirectoryPath = summariesDirectoryPath
    }

    /// AWS Bedrock Mantle in us-west-2, Claude Sonnet via the Anthropic Messages
    /// API, high reasoning, auth via the Bedrock API key environment variable,
    /// automatic on session end. Claude models must use the Anthropic Messages
    /// path (.../anthropic/v1/messages), not the OpenAI Responses path.
    static var defaults: SummarizationSettings {
        SummarizationSettings(
            enabled: true,
            providerFamily: .anthropicMessages,
            endpointBaseURL: URL(string: "https://bedrock-mantle.us-west-2.api.aws/anthropic/v1")!,
            model: "global.anthropic.claude-sonnet-4-6",
            reasoningEffort: .high,
            authScheme: .bearer,
            keyReference: .environment("AWS_BEARER_TOKEN_BEDROCK"),
            automaticOnEnd: true,
            minimumTranscriptCharacters: 200,
            summariesDirectoryPath: nil
        )
    }

    enum CodingKeys: String, CodingKey {
        case enabled, providerFamily, endpointBaseURL, model, reasoningEffort
        case authScheme, keyReference, automaticOnEnd, minimumTranscriptCharacters
        case summariesDirectoryPath
    }

    // Decode leniently against defaults so a partial or older settings file still
    // loads with every field populated.
    init(from decoder: Decoder) throws {
        let d = SummarizationSettings.defaults
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = (try? c.decode(Bool.self, forKey: .enabled)) ?? d.enabled
        providerFamily = (try? c.decode(ProviderFamily.self, forKey: .providerFamily)) ?? d.providerFamily
        endpointBaseURL = (try? c.decode(URL.self, forKey: .endpointBaseURL)) ?? d.endpointBaseURL
        model = (try? c.decode(String.self, forKey: .model)) ?? d.model
        reasoningEffort = (try? c.decode(ReasoningEffort.self, forKey: .reasoningEffort)) ?? d.reasoningEffort
        authScheme = (try? c.decode(AuthScheme.self, forKey: .authScheme)) ?? d.authScheme
        keyReference = (try? c.decode(KeyReference.self, forKey: .keyReference)) ?? d.keyReference
        automaticOnEnd = (try? c.decode(Bool.self, forKey: .automaticOnEnd)) ?? d.automaticOnEnd
        minimumTranscriptCharacters = (try? c.decode(Int.self, forKey: .minimumTranscriptCharacters)) ?? d.minimumTranscriptCharacters
        summariesDirectoryPath = try? c.decode(String.self, forKey: .summariesDirectoryPath)
    }

    /// Self-heal a settings file that routes an Anthropic (Claude) model through
    /// the OpenAI-compatible path on Bedrock Mantle. That combination never works:
    /// Claude on Mantle only answers on the Anthropic Messages path
    /// (.../anthropic/v1/messages). Rewrite it to the Anthropic Messages family
    /// and the /anthropic/v1 base so an older on-disk file starts working with no
    /// manual step. Any other configuration (OpenAI or gpt-oss models, non-Mantle
    /// endpoints) is left untouched.
    func normalized() -> SummarizationSettings {
        var s = self
        let host = s.endpointBaseURL.host?.lowercased() ?? ""
        let isMantle = host.contains("bedrock-mantle")
        let m = s.model.lowercased()
        let isAnthropicModel = m.contains("anthropic") || m.contains("claude")
        if isMantle, isAnthropicModel, s.providerFamily == .openAICompatible {
            s.providerFamily = .anthropicMessages
            s.authScheme = .bearer
            if var comps = URLComponents(url: s.endpointBaseURL, resolvingAgainstBaseURL: false) {
                comps.path = "/anthropic/v1"
                if let u = comps.url { s.endpointBaseURL = u }
            }
        }
        return s
    }

    /// Default settings file location.
    static func defaultURL(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return base
            .appendingPathComponent("Steno", isDirectory: true)
            .appendingPathComponent("summarization-settings.json")
    }

    /// Load settings from `url`, or return defaults when the file is missing or
    /// unreadable. Never throws for a missing file: defaults are the contract.
    static func load(from url: URL, fileManager: FileManager = .default) -> SummarizationSettings {
        guard let data = try? Data(contentsOf: url) else { return .defaults }
        guard let decoded = try? JSONDecoder().decode(SummarizationSettings.self, from: data) else {
            return .defaults
        }
        return decoded.normalized()
    }

    func save(to url: URL, fileManager: FileManager = .default) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url)
    }
}
