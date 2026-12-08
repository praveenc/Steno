import Foundation
import Observation

/// Keychain coordinates for the provider key that Steno stores on the user's
/// behalf. A single fixed item; the settings key reference points at it.
enum ProviderKeyStore {
    static let service = "dev.steno.Steno"
    /// The Anthropic key's account (the original single key, so a saved key
    /// keeps working).
    static let account = "provider-key"
    static let openRouterAccount = "openrouter-key"

    /// Each key provider's own item, so saving one key never replaces another.
    static func account(for family: ProviderFamily) -> String {
        family == .openRouter ? openRouterAccount : account
    }
}

/// Backs the Settings page. Owns loading, editing, and persisting
/// `SummarizationSettings`, plus writing and clearing the provider key in the
/// Keychain. Kept separate from the SwiftUI view so the behavior is unit
/// testable with an injected fake secret store and a temporary settings file.
@MainActor
@Observable
final class SummarizationSettingsModel {
    /// How the active provider key resolves, for display only. Never carries the
    /// secret itself.
    enum KeySource: Equatable {
        case keychain
        case environment(String)
        case awsProfile(String)
        case kiroCLI
        case none
    }

    /// How summaries are produced, as one user-facing choice that maps onto the
    /// two persisted booleans (enablement and automatic-on-end).
    enum SummarizationMode: String, CaseIterable, Identifiable, Sendable {
        case off
        case manual
        case automatic

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .off: "Off"
            case .manual: "Manual"
            case .automatic: "Automatic"
            }
        }
    }

    private(set) var settings: SummarizationSettings
    private let settingsURL: URL?
    private let secrets: SecretStore
    private let environment: [String: String]

    /// Called after a change the user made is saved, with the time, so the
    /// Settings page can confirm it. Not called for the write-back at load.
    @ObservationIgnored var onSaved: ((Date) -> Void)?

    /// Verifies the chosen AWS profile against STS. Injected so tests use a
    /// fake transport and credential source.
    @ObservationIgnored private let profileVerifier: AWSProfileVerifier
    /// Lists the AWS profile names on this Mac for the given environment.
    @ObservationIgnored private let listProfiles: ([String: String]) -> [String]
    /// Lists the models the Settings picker offers. Injectable so tests never
    /// run kiro-cli or call Bedrock.
    @ObservationIgnored let modelDiscovery: ModelDiscovery

    init(
        settingsURL: URL? = SummarizationSettings.defaultURL(),
        secrets: SecretStore = KeychainSecretStore(),
        environment: [String: String] = ProcessInfo.processInfo.environment,
        profileVerifier: AWSProfileVerifier = .live,
        listProfiles: @escaping ([String: String]) -> [String] = { AWSCredentialResolver.discoverProfiles(environment: $0) },
        modelDiscovery: ModelDiscovery = .shared
    ) {
        self.settingsURL = settingsURL
        self.secrets = secrets
        self.environment = environment
        self.profileVerifier = profileVerifier
        self.listProfiles = listProfiles
        self.modelDiscovery = modelDiscovery
        if let url = settingsURL {
            self.settings = SummarizationSettings.load(from: url)
            // What the file says must be what Steno uses: write back a value
            // load changed (the default-model bump). A file that does not
            // decode is left as is; load keeps it for inspection.
            if let data = try? Data(contentsOf: url),
               (try? JSONDecoder().decode(SummarizationSettings.self, from: data)) != nil,
               data != (try? settings.encoded()) {
                write()
            }
        } else {
            self.settings = .defaults
        }
    }

    // MARK: - Mode (persists on change)

    /// The summarization mode, derived from and written back to the two booleans:
    /// off when disabled, else automatic when running on session end, else manual.
    var mode: SummarizationMode {
        get {
            guard settings.enabled else { return .off }
            return settings.automaticOnEnd ? .automatic : .manual
        }
        set {
            switch newValue {
            case .off:
                settings.enabled = false
            case .manual:
                settings.enabled = true
                settings.automaticOnEnd = false
            case .automatic:
                settings.enabled = true
                settings.automaticOnEnd = true
            }
            persist()
        }
    }

    /// Whether summarization is off. The one switch every Summarize control
    /// reads to disable itself; opening an existing note stays available.
    var summariesOff: Bool { mode == .off }
    /// The help text a disabled Summarize control shows.
    static let offHelp = "Summaries are off. Turn them on in Settings."

    // MARK: - Notes storage

    /// The configured Obsidian vault path for notes, or nil when notes are kept
    /// in Steno's own folder.
    var notesVaultPath: String? { settings.notesVaultPath }

    /// A human label for where notes are stored: the vault path, or the folder
    /// summarization writes to (home shown as `~`), so first run names a real place.
    var notesDestinationDescription: String {
        if let vault = settings.notesVaultPath, !vault.isEmpty { return vault }
        return (SummarizationCoordinator.resolveNotesDirectory(settings).path as NSString).abbreviatingWithTildeInPath
    }

    /// Store notes in an Obsidian vault (Steno writes into its `Steno`
    /// subfolder), or pass nil to keep them in Steno's own folder. Persists
    /// immediately; the next note is written and read at the new location.
    func setNotesVault(_ path: String?) {
        let trimmed = path?.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.notesVaultPath = (trimmed?.isEmpty ?? true) ? nil : trimmed
        persist()
    }

    // MARK: - Notes editor

    /// The configured application path used to open a note, or nil when the
    /// system default handler is used.
    var notesEditorAppPath: String? { settings.notesEditorAppPath }

    /// A human label for the note-opening app: the app's display name, or a
    /// plain description when the system default handler is used.
    var notesEditorDescription: String {
        if let path = settings.notesEditorAppPath, !path.isEmpty {
            return NoteOpener.appDisplayName(forPath: path)
        }
        return "System default"
    }

    /// Open notes with a specific application, or pass nil to use the system
    /// default handler. Persists immediately.
    func setNotesEditorApp(_ path: String?) {
        let trimmed = path?.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.notesEditorAppPath = (trimmed?.isEmpty ?? true) ? nil : trimmed
        settings.notesEditorChosen = true
        persist()
    }

    /// Whether the first attempt to open a note should prompt for an app. True
    /// only until the user resolves the choice, either by picking an app or by
    /// choosing the system default. A path configured before this flag existed
    /// counts as resolved, so an upgrade never re-prompts.
    var shouldPromptForEditor: Bool {
        !settings.notesEditorChosen && (settings.notesEditorAppPath?.isEmpty ?? true)
    }

    // MARK: - Logs

    /// The directory where summarization attempt logs are written.
    var logsDirectory: URL { SummarizationLog.defaultDirectory() }

    // MARK: - Key management

    /// Store a provider key in the Keychain and point the settings reference at
    /// it. A blank value is ignored: use `removeKey()` to clear a stored key.
    func saveKey(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            try secrets.set(trimmed, service: ProviderKeyStore.service, account: activeKeyAccount)
            settings.keyReference = .keychain(service: ProviderKeyStore.service, account: activeKeyAccount)
            lastKeyError = nil
            persist()
        } catch {
            // If the Keychain write fails, leave the reference and the stored
            // settings unchanged so nothing points at a missing key, and say so.
            lastKeyError = "Could not store the key in the Keychain: \(error.localizedDescription)"
        }
    }

    /// Delete the stored key and revert the reference to the active provider's
    /// default, so resolution falls back to whatever that provider reads without
    /// a stored key: the remembered AWS profile for Bedrock, the shell-provided
    /// `ANTHROPIC_API_KEY` for Anthropic. The reference changes only after the
    /// deletion succeeds: a failed delete leaves the key stored and referenced,
    /// and reports the failure, so the UI never claims a key is gone while the
    /// Keychain still holds it.
    func removeKey() {
        do {
            try secrets.remove(service: ProviderKeyStore.service, account: activeKeyAccount)
        } catch {
            lastKeyError = "Could not remove the key from the Keychain: \(error.localizedDescription)"
            return
        }
        lastKeyError = nil
        settings.keyReference = defaultKeyReference(for: settings.providerFamily)
        persist()
    }

    /// The most recent Keychain failure, for the key row to show. Nil after a
    /// successful save or remove.
    private(set) var lastKeyError: String?

    /// The active provider's Keychain account.
    private var activeKeyAccount: String { ProviderKeyStore.account(for: settings.providerFamily) }

    /// Whether `family`'s Keychain item currently holds a value.
    private func hasStoredKey(for family: ProviderFamily) -> Bool {
        nonEmpty(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account(for: family))) != nil
    }

    /// The stored key for `family` when there is one, else its default.
    private func keyReference(for family: ProviderFamily) -> KeyReference {
        hasStoredKey(for: family)
            ? .keychain(service: ProviderKeyStore.service, account: ProviderKeyStore.account(for: family))
            : defaultKeyReference(for: family)
    }

    /// The key reference a family falls back to when no key is stored for it.
    private func defaultKeyReference(for family: ProviderFamily) -> KeyReference {
        switch family {
        case .bedrockRuntimeSigV4:
            return .awsProfile(settings.awsProfileName)
        case .anthropicMessages:
            return .environment(AnthropicMessagesProvider.environmentKeyName)
        case .kiroCLI:
            return .kiroCLI
        case .openRouter:
            return .environment(OpenRouterProvider.environmentKeyName)
        case .openAICompatible:
            return SummarizationSettings.defaults.keyReference
        }
    }

    // MARK: - Provider selection

    /// Switch the summarization provider and persist the choice. Each branch
    /// sets the family, endpoint, model, and key reference together so no
    /// provider is left with another's endpoint or credential pointer. Amazon
    /// Bedrock signs requests with SigV4 using an AWS profile; Anthropic calls
    /// the Messages API with an API key from the Keychain or the environment;
    /// the local kiro-cli provider delegates to the kiro-cli tool and needs no
    /// key. Any other family maps to the Bedrock default.
    func selectProvider(_ family: ProviderFamily) {
        let d = SummarizationSettings.defaults
        switch family {
        case .kiroCLI:
            settings.providerFamily = .kiroCLI
            settings.keyReference = .kiroCLI
            settings.model = KiroCLIProvider.defaultModel
            settings.endpointBaseURL = URL(string: "https://kiro-cli.local")!
            settings.authScheme = d.authScheme
        case .anthropicMessages:
            settings.providerFamily = .anthropicMessages
            settings.endpointBaseURL = AnthropicMessagesProvider.defaultBaseURL
            settings.authScheme = .anthropicApiKey
            settings.model = AnthropicMessagesProvider.defaultModel
            settings.reasoningEffort = d.reasoningEffort
            // A key the user already saved is used at once; otherwise fall back
            // to the shell variable so a key exported there works with no UI step.
            settings.keyReference = keyReference(for: .anthropicMessages)
        case .openRouter:
            settings.providerFamily = .openRouter
            settings.endpointBaseURL = OpenRouterProvider.defaultBaseURL
            settings.authScheme = .bearer
            settings.model = OpenRouterProvider.defaultModel
            settings.reasoningEffort = d.reasoningEffort
            settings.keyReference = keyReference(for: .openRouter)
        default:
            settings.providerFamily = .bedrockRuntimeSigV4
            settings.keyReference = .awsProfile(settings.awsProfileName)
            settings.model = d.model
            settings.endpointBaseURL = d.endpointBaseURL
            settings.reasoningEffort = d.reasoningEffort
            settings.authScheme = d.authScheme
        }
        persist()
    }

    /// The active provider as one of the picker's entries. A family that is not
    /// yet offered in the picker (OpenAI-compatible, until its own change) reads
    /// as the first entry: a `Picker` whose selection matches no tag renders
    /// empty.
    var selectedProvider: ProviderFamily {
        ProviderFamily.selectable.contains(settings.providerFamily)
            ? settings.providerFamily
            : ProviderFamily.selectable[0]
    }

    // MARK: - Editable provider fields

    /// The remembered AWS profile name used to sign Bedrock SigV4 requests. An
    /// empty string means the default or environment AWS profile.
    var awsProfileName: String { settings.awsProfileName }

    /// The active model identifier or alias for the selected provider.
    var modelIdentifier: String { settings.model }

    /// Set the AWS profile used for Bedrock SigV4 signing and persist it. The
    /// name is remembered independently so it survives selecting the kiro-cli
    /// provider and switching back. When Bedrock is the active provider the live
    /// key reference is updated too. An empty name is allowed and means the
    /// default or environment AWS profile.
    func setAWSProfile(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.awsProfileName = trimmed
        if settings.providerFamily == .bedrockRuntimeSigV4 {
            settings.keyReference = .awsProfile(trimmed)
        }
        persist()
    }

    /// The most tokens a note may use, clamped to the stepper's range and
    /// steps. Persists on change, so "Saved" shows.
    var maxOutputTokens: Int {
        get { settings.maxOutputTokens }
        set {
            let clamped = SummarizationSettings.clampMaxOutputTokens(newValue)
            guard clamped != settings.maxOutputTokens else { return }
            settings.maxOutputTokens = clamped
            persist()
        }
    }

    // MARK: - AWS profile discovery and verification

    /// Whether the chosen AWS profile signs in, for the Settings row.
    enum AWSProfileStatus: Equatable, Sendable {
        case unknown
        case checking
        case verified(account: String)
        case failed(String)
    }

    /// One entry of the AWS profile picker.
    struct AWSProfileOption: Hashable, Identifiable {
        let name: String
        let label: String
        var id: String { name }
    }

    /// The AWS profiles found in the config and credentials files, refreshed
    /// by `refreshAWSProfiles()`.
    private(set) var awsProfiles: [String] = []

    /// The result of the latest `verifyAWSProfile()`.
    private(set) var awsProfileStatus: AWSProfileStatus = .unknown

    /// Bumped by each verification so a slower, older one (a credential_process
    /// can take seconds) never overwrites the answer for a newer choice.
    @ObservationIgnored private var verification = 0

    /// The picker's entries: the discovered profiles, plus the configured one
    /// when it is not among them, so a profile that is set but missing stays
    /// selected and visible instead of the picker showing nothing.
    var awsProfileOptions: [AWSProfileOption] {
        var options = awsProfiles.map { AWSProfileOption(name: $0, label: $0) }
        let current = settings.awsProfileName
        if !awsProfiles.contains(current) {
            let label = current.isEmpty ? "AWS_PROFILE or default" : "\(current) (not found)"
            options.insert(AWSProfileOption(name: current, label: label), at: 0)
        }
        return options
    }

    /// Re-read the profile names from the AWS config and credentials files.
    func refreshAWSProfiles() {
        awsProfiles = listProfiles(environment)
    }

    /// Resolve credentials for the configured profile and make one STS
    /// GetCallerIdentity call in the Bedrock endpoint's region. Waits off the
    /// main actor; shows `.checking` meanwhile.
    func verifyAWSProfile() async {
        verification += 1
        let mine = verification
        let profile = settings.awsProfileName
        let region = BedrockRuntimeProvider.region(fromHost: settings.endpointBaseURL.host ?? "")
        awsProfileStatus = .checking
        let result = await profileVerifier.verify(profile: profile, region: region)
        guard mine == verification else { return }
        switch result {
        case .success(let account): awsProfileStatus = .verified(account: account)
        case .failure(let failure): awsProfileStatus = .failed(failure.reason)
        }
    }

    // MARK: - Model list

    /// The last list `refreshModels` loaded, with the key it was loaded for.
    private var modelListing: (key: ModelDiscovery.Key, listing: ModelListing)?

    /// What the model list depends on: the provider, and for Bedrock the AWS
    /// profile and region. A change reloads the list.
    var modelDiscoveryKey: ModelDiscovery.Key {
        ModelDiscovery.Key(family: selectedProvider, settings: settings)
    }

    /// The models the picker offers: the live list once it loaded for the
    /// current provider and profile, else the built-in list.
    var modelOptions: [ModelOption] {
        let options = if let modelListing, modelListing.key == modelDiscoveryKey {
            modelListing.listing.options
        } else {
            ModelCatalog.builtIn(for: selectedProvider)
        }
        guard selectedProvider == .openRouter, settings.openRouterFreeOnly else { return options }
        return options.filter { ModelCatalog.isFreeOpenRouterModel($0.id) }
    }

    /// Whether the OpenRouter model list shows free models only. Persists on
    /// change. The configured model stays listed either way (the picker adds it).
    var openRouterFreeOnly: Bool {
        get { settings.openRouterFreeOnly }
        set {
            settings.openRouterFreeOnly = newValue
            persist()
        }
    }

    /// Why the live list for the current provider failed, or nil.
    var modelListFailure: String? {
        guard let modelListing, modelListing.key == modelDiscoveryKey else { return nil }
        return modelListing.listing.failure
    }

    /// Load the live model list for the current provider and profile. The
    /// listing runs off the main actor; the built-in list shows until it
    /// returns. A result for a key that is no longer current is dropped.
    func refreshModels() async {
        let key = modelDiscoveryKey
        let listing = await modelDiscovery.listing(for: key)
        guard key == modelDiscoveryKey else { return }
        modelListing = (key, listing)
    }

    /// Set the model identifier or alias for the active provider and persist it.
    /// A blank value is ignored so the model is never cleared to an empty string.
    func setModel(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        settings.model = trimmed
        persist()
    }

    // MARK: - Derived

    /// The active key source, mirroring how `KeyResolver` resolves the current
    /// reference. Only the reference is consulted, never a fallback chain, so the
    /// display matches what summarization will actually use.
    var keySource: KeySource {
        switch settings.keyReference {
        case .keychain(let service, let account):
            if nonEmpty(secrets.value(service: service, account: account)) != nil {
                return .keychain
            }
            return .none
        case .environment(let name):
            if nonEmpty(environment[name]) != nil {
                return .environment(name)
            }
            return .none
        case .awsProfile(let name):
            return .awsProfile(name.isEmpty ? "default" : name)
        case .kiroCLI:
            return .kiroCLI
        }
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    /// Save a change the user made, and say so.
    private func persist() {
        write()
        onSaved?(Date())
    }

    private func write() {
        guard let url = settingsURL else { return }
        try? settings.save(to: url)
    }
}
