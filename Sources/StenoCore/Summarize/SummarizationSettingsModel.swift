import Foundation
import Observation

/// Keychain coordinates for the provider key that Steno stores on the user's
/// behalf. A single fixed item; the settings key reference points at it.
enum ProviderKeyStore {
    static let service = "dev.steno.Steno"
    static let account = "provider-key"
}

/// Backs the Settings surface. Owns loading, editing, and persisting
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
        case none
    }

    private(set) var settings: SummarizationSettings
    private let settingsURL: URL?
    private let secrets: SecretStore
    private let environment: [String: String]

    init(
        settingsURL: URL? = try? SummarizationSettings.defaultURL(),
        secrets: SecretStore = KeychainSecretStore(),
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        self.settingsURL = settingsURL
        self.secrets = secrets
        self.environment = environment
        if let url = settingsURL {
            self.settings = SummarizationSettings.load(from: url)
        } else {
            self.settings = .defaults
        }
    }

    // MARK: - Toggles (persist on change)

    var isEnabled: Bool {
        get { settings.enabled }
        set { settings.enabled = newValue; persist() }
    }

    var isAutomaticOnEnd: Bool {
        get { settings.automaticOnEnd }
        set { settings.automaticOnEnd = newValue; persist() }
    }

    // MARK: - Key management

    /// Store a provider key in the Keychain and point the settings reference at
    /// it. A blank value is ignored: use `removeKey()` to clear a stored key.
    func saveKey(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            try secrets.set(
                trimmed,
                service: ProviderKeyStore.service,
                account: ProviderKeyStore.account
            )
            settings.keyReference = .keychain(
                service: ProviderKeyStore.service,
                account: ProviderKeyStore.account
            )
            persist()
        } catch {
            // Best-effort: if the Keychain write fails, leave the reference and
            // the stored settings unchanged so nothing points at a missing key.
        }
    }

    /// Delete the stored key and revert the reference to the default environment
    /// variable, so resolution falls back to the shell-provided token.
    func removeKey() {
        try? secrets.remove(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        )
        settings.keyReference = SummarizationSettings.defaults.keyReference
        persist()
    }

    // MARK: - Derived

    /// A friendly name for the active provider, derived from the endpoint host.
    /// The default is Amazon Bedrock through the runtime endpoint (SigV4).
    var providerDisplayName: String {
        let host = settings.endpointBaseURL.host?.lowercased() ?? ""
        if host.contains("bedrock") { return "Amazon Bedrock" }
        if host.contains("anthropic") { return "Anthropic" }
        if host.contains("openrouter") { return "OpenRouter" }
        if host.contains("openai") { return "OpenAI" }
        return host.isEmpty ? "Custom provider" : host
    }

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
        }
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private func persist() {
        guard let url = settingsURL else { return }
        try? settings.save(to: url)
    }
}
