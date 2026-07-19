import Foundation
import Testing
@testable import StenoCore

@MainActor
@Suite("Summarization settings model")
struct SummarizationSettingsModelTests {

    /// A model wired to a temp settings file and an injected fake secret store.
    private func makeModel(
        environment: [String: String] = [:],
        secrets: FakeSecrets = FakeSecrets()
    ) -> (SummarizationSettingsModel, URL, FakeSecrets) {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        let model = SummarizationSettingsModel(
            settingsURL: url,
            secrets: secrets,
            environment: environment
        )
        return (model, url, secrets)
    }

    @Test("saveKey stores the value and points settings at the Keychain")
    func saveKeyStoresAndReferences() throws {
        let (model, url, secrets) = makeModel()

        model.saveKey("  bedrock-token  ")

        #expect(
            secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account)
                == "bedrock-token"
        )
        #expect(model.settings.keyReference == .keychain(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        ))
        #expect(model.keySource == .keychain)

        // The reference (not the secret) is what persists to disk.
        let reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.keyReference == .keychain(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        ))
    }

    @Test("saveKey never writes the secret into the settings file")
    func saveKeyDoesNotPersistSecret() throws {
        let (model, url, _) = makeModel()
        model.saveKey("super-secret-value")
        let raw = try String(contentsOf: url, encoding: .utf8)
        #expect(!raw.contains("super-secret-value"))
    }

    @Test("blank keys are ignored")
    func blankKeyIgnored() {
        let (model, _, secrets) = makeModel()
        model.saveKey("   ")
        #expect(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account) == nil)
        // Reference stays at the default environment reference.
        #expect(model.settings.keyReference == SummarizationSettings.defaults.keyReference)
    }

    @Test("removeKey deletes the value and reverts to the environment reference")
    func removeKeyRevertsToEnvironment() {
        let (model, _, secrets) = makeModel()
        model.saveKey("token")
        #expect(model.keySource == .keychain)

        model.removeKey()

        #expect(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account) == nil)
        #expect(model.settings.keyReference == SummarizationSettings.defaults.keyReference)
    }

    @Test("key source reflects a present environment variable")
    func keySourceEnvironment() {
        let (model, _, _) = makeModel(environment: ["AWS_BEARER_TOKEN_BEDROCK": "env-token"])
        #expect(model.keySource == .environment("AWS_BEARER_TOKEN_BEDROCK"))
    }

    @Test("key source is none when neither Keychain nor environment has a token")
    func keySourceNone() {
        let (model, _, _) = makeModel(environment: [:])
        #expect(model.keySource == SummarizationSettingsModel.KeySource.none)
    }

    @Test("toggling enable and automatic-on-end persists across a reload")
    func togglesPersist() {
        let (model, url, _) = makeModel()
        model.isEnabled = false
        model.isAutomaticOnEnd = false

        let reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.enabled == false)
        #expect(reloaded.automaticOnEnd == false)
    }

    @Test("provider display name is Amazon Bedrock for the default Mantle endpoint")
    func providerNameBedrock() {
        let (model, _, _) = makeModel()
        #expect(model.providerDisplayName == "Amazon Bedrock")
    }

    @Test("provider display name follows the configured endpoint host")
    func providerNameFromEndpoint() throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        var settings = SummarizationSettings.defaults
        settings.endpointBaseURL = URL(string: "https://api.openai.com/v1")!
        try settings.save(to: url)
        let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(model.providerDisplayName == "OpenAI")
    }
}
