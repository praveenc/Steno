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
        #expect(model.keySource == .awsProfile("001"))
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

    @Test("toggling enable and automatic-on-end persists across a reload")
    func togglesPersist() {
        let (model, url, _) = makeModel()
        model.isEnabled = false
        model.isAutomaticOnEnd = false

        let reloaded = SummarizationSettings.load(from: url)
        #expect(reloaded.enabled == false)
        #expect(reloaded.automaticOnEnd == false)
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

    @Test("provider display name is Amazon Bedrock for the default runtime endpoint")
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

    @Test("notes default to Steno's folder, and setting a vault persists")
    func notesVaultSetAndClear() {
        let (model, url, _) = makeModel()
        #expect(model.notesVaultPath == nil)
        #expect(model.notesDestinationDescription == "Steno's folder")

        model.setNotesVault("  /Users/me/Vault  ")
        #expect(model.notesVaultPath == "/Users/me/Vault")
        #expect(model.notesDestinationDescription == "/Users/me/Vault")
        #expect(SummarizationSettings.load(from: url).notesVaultPath == "/Users/me/Vault")

        model.setNotesVault(nil)
        #expect(model.notesVaultPath == nil)
        #expect(model.notesDestinationDescription == "Steno's folder")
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
}
