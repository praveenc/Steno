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
        // Reference stays at the default profile reference.
        #expect(model.settings.keyReference == SummarizationSettings.defaults.keyReference)
    }

    @Test("removeKey deletes the value and reverts to the default profile reference")
    func removeKeyRevertsToDefault() {
        let (model, _, secrets) = makeModel()
        model.saveKey("token")
        #expect(model.keySource == .keychain)

        model.removeKey()

        #expect(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account) == nil)
        #expect(model.settings.keyReference == SummarizationSettings.defaults.keyReference)
    }

    @Test("key source reflects the default AWS profile")
    func keySourceAWSProfile() {
        let (model, _, _) = makeModel()
        #expect(model.keySource == .awsProfile("default"))
    }

    @Test("key source reflects a present environment variable")
    func keySourceEnvironment() throws {
        // The family stays SigV4 so normalized() preserves the environment
        // reference instead of migrating it to a profile.
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        var settings = SummarizationSettings.defaults
        settings.keyReference = .environment("AWS_BEARER_TOKEN_BEDROCK")
        try settings.save(to: url)
        let model = SummarizationSettingsModel(
            settingsURL: url,
            secrets: FakeSecrets(),
            environment: ["AWS_BEARER_TOKEN_BEDROCK": "env-token"]
        )
        #expect(model.keySource == .environment("AWS_BEARER_TOKEN_BEDROCK"))
    }

    @Test("key source is none when the configured environment reference is unset")
    func keySourceNone() throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        var settings = SummarizationSettings.defaults
        settings.keyReference = .environment("AWS_BEARER_TOKEN_BEDROCK")
        try settings.save(to: url)
        let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(model.keySource == SummarizationSettingsModel.KeySource.none)
    }

    @Test("summarization mode maps to enablement and automatic-on-end and persists")
    func summarizationModePersists() {
        let (model, url, _) = makeModel()

        model.mode = .off
        #expect(model.mode == .off)
        #expect(SummarizationSettings.load(from: url).enabled == false)

        model.mode = .manual
        #expect(model.mode == .manual)
        var reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.enabled == true)
        #expect(reloaded.automaticOnEnd == false)

        model.mode = .automatic
        #expect(model.mode == .automatic)
        reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.enabled == true)
        #expect(reloaded.automaticOnEnd == true)
    }

    @Test("notes default to Steno's folder, and setting a vault persists")
    func notesVaultSetAndClear() {
        let (model, url, _) = makeModel()
        #expect(model.notesVaultPath == nil)
        #expect(model.notesDestinationDescription.hasSuffix(".steno/summaries"))

        model.setNotesVault("  /Users/me/Vault  ")
        #expect(model.notesVaultPath == "/Users/me/Vault")
        #expect(model.notesDestinationDescription == "/Users/me/Vault")
        #expect(SummarizationSettings.load(from: url).notesVaultPath == "/Users/me/Vault")

        model.setNotesVault(nil)
        #expect(model.notesVaultPath == nil)
        #expect(model.notesDestinationDescription.hasSuffix(".steno/summaries"))
        #expect(SummarizationSettings.load(from: url).notesVaultPath == nil)
    }

    @Test("setNotesVault treats a blank path as clearing the vault")
    func notesVaultBlankClears() {
        let (model, _, _) = makeModel()
        model.setNotesVault("/tmp/x")
        #expect(model.notesVaultPath == "/tmp/x")
        model.setNotesVault("   ")
        #expect(model.notesVaultPath == nil)
    }

    @Test("note editor defaults to system default, and setting an app persists")
    func notesEditorSetAndClear() {
        let (model, url, _) = makeModel()
        #expect(model.notesEditorAppPath == nil)
        #expect(model.notesEditorDescription == "System default")

        model.setNotesEditorApp("  /Applications/TextEdit.app  ")
        #expect(model.notesEditorAppPath == "/Applications/TextEdit.app")
        #expect(model.notesEditorDescription == "TextEdit")
        #expect(SummarizationSettings.load(from: url).notesEditorAppPath == "/Applications/TextEdit.app")

        model.setNotesEditorApp(nil)
        #expect(model.notesEditorAppPath == nil)
        #expect(model.notesEditorDescription == "System default")
        #expect(SummarizationSettings.load(from: url).notesEditorAppPath == nil)
    }

    @Test("setNotesEditorApp treats a blank path as clearing the app")
    func notesEditorBlankClears() {
        let (model, _, _) = makeModel()
        model.setNotesEditorApp("/Applications/Foo.app")
        #expect(model.notesEditorAppPath == "/Applications/Foo.app")
        model.setNotesEditorApp("   ")
        #expect(model.notesEditorAppPath == nil)
        #expect(model.notesEditorDescription == "System default")
    }

    @Test("a fresh install prompts for an editor until the user resolves it")
    func editorPromptGateResolvesOnAppChoice() {
        let (model, _, _) = makeModel()
        #expect(model.shouldPromptForEditor == true)
        model.setNotesEditorApp("/Applications/TextEdit.app")
        #expect(model.shouldPromptForEditor == false)
    }

    @Test("choosing the system default resolves the prompt without setting an app")
    func editorPromptGateResolvesOnSystemDefault() {
        let (model, _, _) = makeModel()
        model.setNotesEditorApp(nil)
        #expect(model.notesEditorAppPath == nil)
        #expect(model.shouldPromptForEditor == false)
    }

    @Test("an editor path from before the chosen flag existed never re-prompts")
    func editorPreconfiguredPathDoesNotPrompt() throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{ \"notesEditorAppPath\": \"/Applications/Zed.app\" }".utf8).write(to: url)
        let model = SummarizationSettingsModel(
            settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(model.notesEditorAppPath == "/Applications/Zed.app")
        #expect(model.shouldPromptForEditor == false)
    }

    @Test("setAWSProfile updates the profile and the live key reference and persists")
    func setAWSProfilePersists() {
        let (model, url, _) = makeModel()
        model.setAWSProfile("  dev  ")
        #expect(model.awsProfileName == "dev")
        #expect(model.settings.keyReference == .awsProfile("dev"))
        let reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.awsProfileName == "dev")
        #expect(reloaded.keyReference == .awsProfile("dev"))
    }

    @Test("setAWSProfile with a blank name means the default profile")
    func setAWSProfileBlank() {
        let (model, _, _) = makeModel()
        model.setAWSProfile("   ")
        #expect(model.awsProfileName == "")
        #expect(model.settings.keyReference == .awsProfile(""))
        #expect(model.keySource == .awsProfile("default"))
    }

    @Test("setModel updates the model and persists")
    func setModelPersists() {
        let (model, url, _) = makeModel()
        model.setModel("  custom.model  ")
        #expect(model.modelIdentifier == "custom.model")
        #expect(SummarizationSettings.load(from: url).model == "custom.model")
    }

    @Test("setModel ignores a blank value and leaves the model unchanged")
    func setModelBlankIgnored() {
        let (model, _, _) = makeModel()
        let before = model.modelIdentifier
        model.setModel("   ")
        #expect(model.modelIdentifier == before)
    }

    @Test("selecting kiro-cli and then Bedrock restores the remembered AWS profile")
    func providerSwitchPreservesProfile() {
        let (model, _, _) = makeModel()
        model.setAWSProfile("dev")
        #expect(model.settings.keyReference == .awsProfile("dev"))

        model.selectProvider(.kiroCLI)
        #expect(model.settings.keyReference == .kiroCLI)
        // The remembered profile survives the switch away from Bedrock.
        #expect(model.awsProfileName == "dev")

        model.selectProvider(.bedrockRuntimeSigV4)
        #expect(model.settings.keyReference == .awsProfile("dev"))
        #expect(model.awsProfileName == "dev")
    }

    // MARK: - Anthropic

    @Test("selecting Anthropic sets the whole configuration and persists it")
    func selectAnthropicConfigures() {
        let (model, url, _) = makeModel()
        model.selectProvider(.anthropicMessages)

        #expect(model.settings.providerFamily == .anthropicMessages)
        #expect(model.settings.endpointBaseURL == AnthropicMessagesProvider.defaultBaseURL)
        #expect(model.settings.endpointBaseURL.absoluteString == "https://api.anthropic.com/v1")
        #expect(model.settings.authScheme == .anthropicApiKey)
        #expect(model.settings.model == AnthropicMessagesProvider.defaultModel)
        #expect(model.settings.reasoningEffort == SummarizationSettings.defaults.reasoningEffort)

        let reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.providerFamily == .anthropicMessages)
        #expect(reloaded.authScheme == .anthropicApiKey)
        #expect(reloaded.model == AnthropicMessagesProvider.defaultModel)
    }

    @Test("Anthropic reads back as the selected provider")
    func anthropicIsSelectedProvider() {
        let (model, _, _) = makeModel()
        #expect(model.selectedProvider == .bedrockRuntimeSigV4)
        model.selectProvider(.anthropicMessages)
        #expect(model.selectedProvider == .anthropicMessages)
    }

    @Test("selecting Anthropic with no stored key points at ANTHROPIC_API_KEY")
    func selectAnthropicWithoutStoredKey() {
        let (model, _, _) = makeModel()
        model.selectProvider(.anthropicMessages)
        #expect(model.settings.keyReference == .environment("ANTHROPIC_API_KEY"))
        #expect(model.keySource == SummarizationSettingsModel.KeySource.none)
    }

    @Test("selecting Anthropic with a stored key uses the Keychain at once")
    func selectAnthropicWithStoredKey() {
        let secrets = FakeSecrets(values: [
            "\(ProviderKeyStore.service)|\(ProviderKeyStore.account)": "sk-ant-stored"
        ])
        let (model, _, _) = makeModel(secrets: secrets)
        model.selectProvider(.anthropicMessages)
        #expect(model.settings.keyReference == .keychain(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        ))
        #expect(model.keySource == .keychain)
    }

    @Test("selecting Anthropic reads a shell-exported key")
    func selectAnthropicReadsEnvironment() {
        let (model, _, _) = makeModel(environment: ["ANTHROPIC_API_KEY": "sk-ant-env"])
        model.selectProvider(.anthropicMessages)
        #expect(model.keySource == .environment("ANTHROPIC_API_KEY"))
    }

    @Test("removing the key under Anthropic reverts to ANTHROPIC_API_KEY")
    func removeKeyUnderAnthropic() {
        let (model, url, secrets) = makeModel()
        model.selectProvider(.anthropicMessages)
        model.saveKey("sk-ant-typed")
        #expect(model.keySource == .keychain)

        model.removeKey()

        #expect(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account) == nil)
        #expect(model.settings.keyReference == .environment("ANTHROPIC_API_KEY"))
        #expect(model.settings.providerFamily == .anthropicMessages)
        #expect(SummarizationSettings.load(from: url).keyReference == .environment("ANTHROPIC_API_KEY"))
    }

    @Test("removing the key under Bedrock keeps a non-default AWS profile")
    func removeKeyUnderBedrockKeepsProfile() {
        let (model, _, _) = makeModel()
        model.setAWSProfile("dev")
        model.saveKey("stray-token")
        #expect(model.settings.keyReference == .keychain(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        ))

        model.removeKey()

        // The reference goes back to the remembered profile, not the app default.
        #expect(model.settings.keyReference == .awsProfile("dev"))
    }

    @Test("a failed Keychain deletion leaves the key referenced and reports it")
    func removeKeyFailureKeepsReference() {
        let (model, url, secrets) = makeModel()
        model.selectProvider(.anthropicMessages)
        model.saveKey("sk-ant-typed")
        #expect(model.keySource == .keychain)
        #expect(model.lastKeyError == nil)

        secrets.failRemove = true
        model.removeKey()

        // The Keychain still holds the key, so the reference must still point at
        // it and the UI must not claim it is gone.
        #expect(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account) == "sk-ant-typed")
        #expect(model.settings.keyReference == .keychain(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        ))
        #expect(model.keySource == .keychain)
        #expect(model.lastKeyError?.contains("Could not remove") == true)
        #expect(SummarizationSettings.load(from: url).keyReference == .keychain(
            service: ProviderKeyStore.service,
            account: ProviderKeyStore.account
        ))

        // Once the Keychain cooperates, the remove goes through and the error clears.
        secrets.failRemove = false
        model.removeKey()
        #expect(model.lastKeyError == nil)
        #expect(model.settings.keyReference == .environment("ANTHROPIC_API_KEY"))
    }

    @Test("the AWS profile survives a Bedrock to Anthropic to Bedrock round trip")
    func anthropicRoundTripPreservesProfile() {
        let (model, _, _) = makeModel()
        model.setAWSProfile("dev")

        model.selectProvider(.anthropicMessages)
        #expect(model.awsProfileName == "dev")
        #expect(model.settings.keyReference != .awsProfile("dev"))

        model.selectProvider(.bedrockRuntimeSigV4)
        #expect(model.settings.keyReference == .awsProfile("dev"))
        #expect(model.settings.authScheme == .bearer)
        #expect(model.settings.model == SummarizationSettings.defaults.model)
    }

    @Test("an OpenAI-compatible configuration still reads as Bedrock in the picker")
    func openAICompatibleReadsAsBedrock() throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        var settings = SummarizationSettings.defaults
        settings.providerFamily = .openAICompatible
        settings.endpointBaseURL = URL(string: "https://api.openai.com/v1")!
        settings.model = "gpt-5"
        try settings.save(to: url)
        let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(model.settings.providerFamily == .openAICompatible)
        #expect(model.selectedProvider == .bedrockRuntimeSigV4)
    }

    @Test("the picker offers Bedrock, Anthropic, OpenRouter, and Kiro CLI, in that order, and nothing else")
    func selectableProviders() {
        // Both pickers iterate this array, so its contents are the picker's contents.
        #expect(ProviderFamily.selectable == [.bedrockRuntimeSigV4, .anthropicMessages, .openRouter, .kiroCLI])
        #expect(!ProviderFamily.selectable.contains(.openAICompatible))
        // Every selectable family reads back as itself and has a label that names it.
        let (model, _, _) = makeModel()
        for family in ProviderFamily.selectable {
            model.selectProvider(family)
            #expect(model.selectedProvider == family)
        }
        #expect(ProviderFamily.selectable.map(\.displayName) == [
            "Amazon Bedrock (SigV4)", "Anthropic (API key)", "OpenRouter (API key)", "Kiro CLI (local login)"
        ])
    }
}

// Same contract as capture settings: after launch the file says what Steno
// uses. The previous-default model bump ran in memory only, so an untouched
// "claude-sonnet-4.6" kept reading as such on disk while Steno used the new
// default. A damaged file is left as is: load falls back to summarization off
// and keeps the file for inspection, so rewriting it would destroy evidence.
@MainActor
@Suite("Summarization settings file matches the app")
struct SummarizationSettingsFileSyncTests {
    private func tempFile() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("StenoSummSync-\(UUID().uuidString)")
            .appendingPathComponent("summarization-settings.json")
    }

    @Test("A migrated model is written back")
    func migratedModelWritten() throws {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"enabled":true,"providerFamily":"kiroCLI","model":"claude-sonnet-4.6"}"#.utf8).write(to: url)
        let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(model.settings.model == KiroCLIProvider.defaultModel)
        #expect(SummarizationSettings.load(from: url) == model.settings)
        #expect(try String(contentsOf: url, encoding: .utf8).contains(KiroCLIProvider.defaultModel))
    }

    @Test("A damaged file is left untouched")
    func damagedUntouched() throws {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let garbage = Data("{not json".utf8)
        try garbage.write(to: url)
        let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(model.settings.enabled == false)
        #expect(try Data(contentsOf: url) == garbage)
    }

    @Test("A file in sync and a missing file are not written")
    func noNeedlessWrite() throws {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        _ = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(!FileManager.default.fileExists(atPath: url.path))
        try SummarizationSettings.defaults.save(to: url)
        let before = try Data(contentsOf: url)
        _ = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        #expect(try Data(contentsOf: url) == before)
    }
}
