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
    /// The AWS profile name used to sign Bedrock SigV4 requests, remembered
    /// independently of `keyReference` so it survives a round-trip through the
    /// kiro-cli provider (which drops the profile from `keyReference`). An empty
    /// string means the default or environment AWS profile.
    var awsProfileName: String
    var automaticOnEnd: Bool
    var minimumTranscriptCharacters: Int
    /// nil means the default summaries directory.
    var summariesDirectoryPath: String?
    /// Absolute path to an Obsidian vault to store notes in. Steno writes into a
    /// `Steno` subfolder of it. nil keeps notes in Steno's own folder.
    var notesVaultPath: String?
    /// Absolute path to the application used to open a note from the Notes list.
    /// nil opens with the system default handler for the note file type.
    var notesEditorAppPath: String?
    /// Whether the user has explicitly resolved the note-opening app (picked an
    /// app or chose the system default). While false, the first attempt to open
    /// a note prompts for an app, so a note is never silently forced into an
    /// unwanted default handler.
    var notesEditorChosen: Bool
    /// The most tokens the model may write for one note (`max_tokens`). Sent
    /// only by the families where `ProviderFamily.sendsMaxOutputTokens`.
    var maxOutputTokens: Int
    /// Whether the OpenRouter model list shows free models only.
    var openRouterFreeOnly: Bool

    /// Bounds and step for `maxOutputTokens`, matching the Settings stepper.
    static let minMaxOutputTokens = 1024
    static let maxMaxOutputTokens = 65536
    static let maxOutputTokensStep = 1024
    static let defaultMaxOutputTokens = 10240

    /// Into range, rounded to the nearest step, so the stepper always moves in steps.
    static func clampMaxOutputTokens(_ value: Int) -> Int {
        let stepped = Int((Double(value) / Double(maxOutputTokensStep)).rounded()) * maxOutputTokensStep
        return min(max(stepped, minMaxOutputTokens), maxMaxOutputTokens)
    }

    init(
        enabled: Bool,
        providerFamily: ProviderFamily,
        endpointBaseURL: URL,
        model: String,
        reasoningEffort: ReasoningEffort,
        authScheme: AuthScheme,
        keyReference: KeyReference,
        awsProfileName: String = SummarizationSettings.defaultAWSProfile,
        automaticOnEnd: Bool,
        minimumTranscriptCharacters: Int,
        summariesDirectoryPath: String? = nil,
        notesVaultPath: String? = nil,
        notesEditorAppPath: String? = nil,
        notesEditorChosen: Bool = false,
        maxOutputTokens: Int = SummarizationSettings.defaultMaxOutputTokens,
        openRouterFreeOnly: Bool = false
    ) {
        self.enabled = enabled
        self.providerFamily = providerFamily
        self.endpointBaseURL = endpointBaseURL
        self.model = model
        self.reasoningEffort = reasoningEffort
        self.authScheme = authScheme
        self.keyReference = keyReference
        self.awsProfileName = awsProfileName
        self.automaticOnEnd = automaticOnEnd
        self.minimumTranscriptCharacters = minimumTranscriptCharacters
        self.summariesDirectoryPath = summariesDirectoryPath
        self.notesVaultPath = notesVaultPath
        self.notesEditorAppPath = notesEditorAppPath
        self.notesEditorChosen = notesEditorChosen
        self.maxOutputTokens = SummarizationSettings.clampMaxOutputTokens(maxOutputTokens)
        self.openRouterFreeOnly = openRouterFreeOnly
    }

    /// The AWS CLI's default profile name. A settings file that already names a
    /// profile keeps it; only a file without one takes this.
    static let defaultAWSProfile = "default"

    /// The earlier default Bedrock model ids. The migration in `normalized()`
    /// bumps a Bedrock configuration still on one of these untouched old
    /// defaults up to the current `defaults.model`. A model the user picked is
    /// never touched.
    static let previousBedrockDefaultModels: Set<String> = [
        "global.anthropic.claude-sonnet-4-6", "global.anthropic.claude-opus-4-6"
    ]

    /// Amazon Bedrock runtime in us-west-2, Claude Opus signed with AWS SigV4,
    /// high reasoning, automatic on session end. Credentials come from the AWS
    /// profile named in `awsProfileName` (resolved at call time), so no long-lived
    /// key is stored. `authScheme` is retained for the bearer-based providers and
    /// is unused by the SigV4 path.
    static var defaults: SummarizationSettings {
        SummarizationSettings(
            enabled: true,
            providerFamily: .bedrockRuntimeSigV4,
            endpointBaseURL: URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com")!,
            model: "global.anthropic.claude-opus-5-5",
            reasoningEffort: .high,
            authScheme: .bearer,
            keyReference: .awsProfile(defaultAWSProfile),
            awsProfileName: defaultAWSProfile,
            automaticOnEnd: true,
            minimumTranscriptCharacters: 200,
            summariesDirectoryPath: nil,
            notesVaultPath: nil,
            notesEditorAppPath: nil,
            notesEditorChosen: false
        )
    }

    enum CodingKeys: String, CodingKey {
        case enabled, providerFamily, endpointBaseURL, model, reasoningEffort
        case authScheme, keyReference, awsProfileName, automaticOnEnd, minimumTranscriptCharacters
        case summariesDirectoryPath, notesVaultPath, notesEditorAppPath, notesEditorChosen
        case maxOutputTokens, openRouterFreeOnly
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
        awsProfileName = (try? c.decode(String.self, forKey: .awsProfileName)) ?? d.awsProfileName
        automaticOnEnd = (try? c.decode(Bool.self, forKey: .automaticOnEnd)) ?? d.automaticOnEnd
        minimumTranscriptCharacters = (try? c.decode(Int.self, forKey: .minimumTranscriptCharacters)) ?? d.minimumTranscriptCharacters
        summariesDirectoryPath = try? c.decode(String.self, forKey: .summariesDirectoryPath)
        notesVaultPath = try? c.decode(String.self, forKey: .notesVaultPath)
        notesEditorAppPath = try? c.decode(String.self, forKey: .notesEditorAppPath)
        notesEditorChosen = (try? c.decode(Bool.self, forKey: .notesEditorChosen)) ?? d.notesEditorChosen
        maxOutputTokens = SummarizationSettings.clampMaxOutputTokens(
            (try? c.decode(Int.self, forKey: .maxOutputTokens)) ?? d.maxOutputTokens
        )
        openRouterFreeOnly = (try? c.decode(Bool.self, forKey: .openRouterFreeOnly)) ?? d.openRouterFreeOnly
    }

    /// Self-heal an older settings file that points a Claude model at a Bedrock
    /// endpoint through any non-SigV4 provider. Neither the Bedrock Mantle bearer
    /// path nor the OpenAI path authenticates for Claude on Bedrock from a
    /// pure-Swift app; only SigV4 against the Bedrock runtime does. Rewrite such a
    /// file to the SigV4 runtime provider and the `bedrock-runtime.<region>`
    /// endpoint (region preserved from the old host) so it starts working with no
    /// manual step, and point a non-profile key reference at the default AWS
    /// profile. Any other configuration (OpenAI or gpt-oss models, non-Bedrock
    /// endpoints) is left untouched.
    func normalized() -> SummarizationSettings {
        var s = self
        // Default-bump migration. A configuration still on its provider's
        // earlier default model is moved up to the current default, so
        // upgrading the app upgrades an untouched model choice. Any model the
        // user picked (anything other than the exact old default) is left alone.
        if s.providerFamily == .kiroCLI, KiroCLIProvider.previousDefaultModels.contains(s.model) {
            s.model = KiroCLIProvider.defaultModel
        }
        if s.providerFamily == .bedrockRuntimeSigV4,
           SummarizationSettings.previousBedrockDefaultModels.contains(s.model) {
            s.model = SummarizationSettings.defaults.model
        }
        // The kiro-cli provider owns its own auth and uses a kiro-cli model alias,
        // not a Bedrock model id. Never rewrite it toward the SigV4 path.
        if s.providerFamily == .kiroCLI { return s }
        let host = s.endpointBaseURL.host?.lowercased() ?? ""
        let isBedrockHost = host.contains("bedrock")
        let m = s.model.lowercased()
        let isAnthropicModel = m.contains("anthropic") || m.contains("claude")
        if isBedrockHost, isAnthropicModel, s.providerFamily != .bedrockRuntimeSigV4 {
            s.providerFamily = .bedrockRuntimeSigV4
            let region = BedrockRuntimeProvider.region(fromHost: host)
            if let u = URL(string: "https://bedrock-runtime.\(region).amazonaws.com") {
                s.endpointBaseURL = u
            }
            if case .awsProfile = s.keyReference {
                // Keep the already-configured profile.
            } else {
                s.keyReference = .awsProfile(s.awsProfileName)
            }
        }
        return s
    }

    /// Default settings file location.
    static func defaultURL(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("summarization-settings.json")
    }

    /// Load settings from `url`. A missing file yields the defaults: that is the
    /// first-run contract and never throws. A file that exists but cannot be
    /// read or decoded yields the defaults with summarization disabled: the
    /// defaults turn automatic summarization on, and a damaged file must never
    /// re-enable transmission a user had switched off. The damaged file is left
    /// in place so it can be inspected.
    static func load(from url: URL, fileManager: FileManager = .default) -> SummarizationSettings {
        guard fileManager.fileExists(atPath: url.path) else { return .defaults }
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(SummarizationSettings.self, from: data) else {
            var closed = SummarizationSettings.defaults
            closed.enabled = false
            return closed
        }
        return decoded.normalized()
    }

    func save(to url: URL, fileManager: FileManager = .default) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try encoded().write(to: url, options: .atomic)
    }

    /// The file's exact bytes for these settings.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
