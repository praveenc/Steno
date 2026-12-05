import Foundation
import Testing
@testable import StenoCore

@Suite("Summarization settings")
struct SummarizationSettingsTests {
    @Test("Defaults are the Bedrock runtime SigV4 provider in us-west-2 with the Claude Opus model and AWS profile default")
    func defaults() {
        let d = SummarizationSettings.defaults
        #expect(d.enabled)
        #expect(d.providerFamily == .bedrockRuntimeSigV4)
        #expect(d.endpointBaseURL.absoluteString == "https://bedrock-runtime.us-west-2.amazonaws.com")
        #expect(d.model == "global.anthropic.claude-opus-4-6")
        #expect(d.reasoningEffort == .high)
        #expect(d.authScheme == .bearer)
        #expect(d.keyReference == .awsProfile("default"))
        #expect(d.awsProfileName == "default")
        #expect(d.automaticOnEnd)
        #expect(d.minimumTranscriptCharacters == 200)
    }

    @Test("Missing settings file yields defaults")
    func missingFile() {
        let url = summTempDir().appendingPathComponent("nope.json")
        #expect(SummarizationSettings.load(from: url) == .defaults)
    }

    @Test("A damaged settings file fails closed and is left untouched")
    func damagedFileFailsClosed() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("summarization-settings.json")
        let garbage = Data("this is not json {{{".utf8)
        try garbage.write(to: url)

        let loaded = SummarizationSettings.load(from: url)

        // The defaults would turn automatic summarization on; a damaged file
        // must not do that on the user's behalf.
        #expect(loaded.enabled == false)
        var expected = SummarizationSettings.defaults
        expected.enabled = false
        #expect(loaded == expected)
        // The bytes stay for inspection; nothing rewrote or removed the file.
        #expect(try Data(contentsOf: url) == garbage)
    }

    @Test("A JSON array is a damaged settings file too")
    func nonObjectFailsClosed() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("summarization-settings.json")
        try Data("[1, 2, 3]".utf8).write(to: url)
        #expect(SummarizationSettings.load(from: url).enabled == false)
    }

    @Test("Save then load round-trips")
    func roundTrip() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("settings.json")
        var s = SummarizationSettings.defaults
        s.model = "custom-model"
        s.reasoningEffort = .low
        s.keyReference = .keychain(service: "Steno", account: "provider")
        try s.save(to: url)
        #expect(SummarizationSettings.load(from: url) == s)
    }

    @Test("Partial settings file decodes against defaults")
    func partialDecode() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("partial.json")
        try Data("{ \"enabled\": false, \"model\": \"only-this\" }".utf8).write(to: url)
        let loaded = SummarizationSettings.load(from: url)
        #expect(loaded.enabled == false)
        #expect(loaded.model == "only-this")
        // Everything else falls back to defaults.
        #expect(loaded.reasoningEffort == .high)
        #expect(loaded.endpointBaseURL == SummarizationSettings.defaults.endpointBaseURL)
    }

    @Test("notesVaultPath round-trips, and a file without it decodes to nil")
    func notesVaultRoundTrip() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("vault.json")
        var s = SummarizationSettings.defaults
        s.notesVaultPath = "/Users/me/Obsidian/Work"
        try s.save(to: url)
        #expect(SummarizationSettings.load(from: url).notesVaultPath == "/Users/me/Obsidian/Work")

        // A partial older file with no notesVaultPath decodes to nil.
        try Data("{ \"enabled\": true }".utf8).write(to: url)
        #expect(SummarizationSettings.load(from: url).notesVaultPath == nil)
    }

    @Test("notesEditorAppPath round-trips, and a file without it decodes to nil")
    func notesEditorRoundTrip() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("editor.json")
        var s = SummarizationSettings.defaults
        s.notesEditorAppPath = "/Applications/TextEdit.app"
        try s.save(to: url)
        #expect(SummarizationSettings.load(from: url).notesEditorAppPath == "/Applications/TextEdit.app")

        // A partial older file with no notesEditorAppPath decodes to nil.
        try Data("{ \"enabled\": true }".utf8).write(to: url)
        #expect(SummarizationSettings.load(from: url).notesEditorAppPath == nil)
    }

    @Test("notesEditorChosen round-trips and defaults to false")
    func notesEditorChosenRoundTrip() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("chosen.json")
        #expect(SummarizationSettings.defaults.notesEditorChosen == false)
        var s = SummarizationSettings.defaults
        s.notesEditorChosen = true
        try s.save(to: url)
        #expect(SummarizationSettings.load(from: url).notesEditorChosen == true)

        // An older file without the flag decodes to false.
        try Data("{ \"enabled\": true }".utf8).write(to: url)
        #expect(SummarizationSettings.load(from: url).notesEditorChosen == false)
    }

    @Test("awsProfileName round-trips, and a file without it decodes to default")
    func awsProfileNameRoundTrip() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("profile.json")
        var s = SummarizationSettings.defaults
        s.awsProfileName = "dev"
        try s.save(to: url)
        #expect(SummarizationSettings.load(from: url).awsProfileName == "dev")

        // An older file without awsProfileName decodes to the default profile.
        try Data("{ \"enabled\": true }".utf8).write(to: url)
        #expect(SummarizationSettings.load(from: url).awsProfileName == "default")
    }

    @Test("normalized points a non-profile reference at the remembered AWS profile")
    func normalizeUsesRememberedProfile() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .anthropicMessages
        s.endpointBaseURL = URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com")!
        s.model = "global.anthropic.claude-sonnet-4-6"
        s.keyReference = .environment("AWS_BEARER_TOKEN_BEDROCK")
        s.awsProfileName = "dev"
        let n = s.normalized()
        #expect(n.providerFamily == .bedrockRuntimeSigV4)
        #expect(n.keyReference == .awsProfile("dev"))
    }
    @Test("normalized rewrites a Claude Bedrock Mantle config to the SigV4 runtime provider")
    func normalizeRewritesClaudeToSigV4() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .anthropicMessages
        s.endpointBaseURL = URL(string: "https://bedrock-mantle.us-west-2.api.aws/anthropic/v1")!
        s.model = "global.anthropic.claude-sonnet-4-6"
        s.keyReference = .environment("AWS_BEARER_TOKEN_BEDROCK")
        let n = s.normalized()
        #expect(n.providerFamily == .bedrockRuntimeSigV4)
        #expect(n.endpointBaseURL.absoluteString == "https://bedrock-runtime.us-west-2.amazonaws.com")
        // A non-profile key reference is pointed at the default AWS profile.
        #expect(n.keyReference == .awsProfile("default"))
        // Untouched fields survive.
        #expect(n.model == "global.anthropic.claude-sonnet-4-6")
        #expect(n.enabled == s.enabled)
    }

    @Test("normalized preserves an already-configured AWS profile during migration")
    func normalizeKeepsConfiguredProfile() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .anthropicMessages
        s.endpointBaseURL = URL(string: "https://bedrock-runtime.eu-west-1.amazonaws.com")!
        s.model = "global.anthropic.claude-sonnet-4-6"
        s.keyReference = .awsProfile("dev")
        let n = s.normalized()
        #expect(n.providerFamily == .bedrockRuntimeSigV4)
        #expect(n.endpointBaseURL.absoluteString == "https://bedrock-runtime.eu-west-1.amazonaws.com")
        #expect(n.keyReference == .awsProfile("dev"))
    }

    @Test("normalized leaves an OpenAI gpt-oss Mantle config unchanged")
    func normalizeLeavesOpenAIAlone() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .openAICompatible
        s.endpointBaseURL = URL(string: "https://bedrock-mantle.us-west-2.api.aws/v1")!
        s.model = "openai.gpt-oss-120b"
        let n = s.normalized()
        #expect(n.providerFamily == .openAICompatible)
        #expect(n.endpointBaseURL.absoluteString == "https://bedrock-mantle.us-west-2.api.aws/v1")
        #expect(n.model == "openai.gpt-oss-120b")
    }

    @Test("normalized leaves a non-Mantle Claude endpoint unchanged")
    func normalizeLeavesNonMantleAlone() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .openAICompatible
        s.endpointBaseURL = URL(string: "https://api.anthropic.com/v1")!
        s.model = "claude-3-5-sonnet"
        let n = s.normalized()
        #expect(n.providerFamily == .openAICompatible)
        #expect(n.endpointBaseURL.absoluteString == "https://api.anthropic.com/v1")
    }

    @Test("load self-heals an older Claude-on-OpenAI-path settings file")
    func loadMigratesOldFile() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("old.json")
        let oldShape = """
        {
          "enabled": true,
          "providerFamily": "openAICompatible",
          "endpointBaseURL": "https://bedrock-mantle.us-west-2.api.aws/v1",
          "model": "global.anthropic.claude-sonnet-4-6",
          "reasoningEffort": "high",
          "authScheme": "bearer",
          "keyReference": { "environment": { "name": "AWS_BEARER_TOKEN_BEDROCK" } },
          "automaticOnEnd": true,
          "minimumTranscriptCharacters": 200
        }
        """
        try Data(oldShape.utf8).write(to: url)
        let loaded = SummarizationSettings.load(from: url)
        #expect(loaded.providerFamily == .bedrockRuntimeSigV4)
        #expect(loaded.endpointBaseURL.absoluteString == "https://bedrock-runtime.us-west-2.amazonaws.com")
        #expect(loaded.model == "global.anthropic.claude-sonnet-4-6")
        #expect(loaded.keyReference == .awsProfile("default"))
    }
}

@Suite("Key resolution")
struct KeyResolverTests {
    @Test("Resolves a token from the environment")
    func fromEnvironment() {
        let resolver = KeyResolver(environment: ["TOK": "abc"], secrets: FakeSecrets(values: [:]))
        #expect(resolver.resolve(.environment("TOK")) == "abc")
    }

    @Test("A missing or blank environment value resolves to nil")
    func missingEnvironment() {
        let resolver = KeyResolver(environment: ["TOK": "   "], secrets: FakeSecrets(values: [:]))
        #expect(resolver.resolve(.environment("TOK")) == nil)
        #expect(resolver.resolve(.environment("OTHER")) == nil)
    }

    @Test("Resolves a token from the Keychain store")
    func fromKeychain() {
        let resolver = KeyResolver(
            environment: [:],
            secrets: FakeSecrets(values: ["Steno|provider": "secret"])
        )
        #expect(resolver.resolve(.keychain(service: "Steno", account: "provider")) == "secret")
        #expect(resolver.resolve(.keychain(service: "Steno", account: "missing")) == nil)
    }
}

@Suite("Transcript filename parsing")
struct TranscriptFileNameParseTests {
    @Test("Round-trips make and parse")
    func roundTrip() {
        let start = Date(timeIntervalSinceReferenceDate: 100000)
        let name = TranscriptFileName.make(platform: .zoom, meetingId: "abc", start: start)
        let parsed = TranscriptFileName.parse(name)
        #expect(parsed?.platform == "Zoom")
        #expect(parsed?.meetingId == "abc")
        #expect(parsed?.start != nil)
    }

    @Test("Parses an unknown-id filename")
    func unknownId() {
        let parsed = TranscriptFileName.parse("Zoom_unknown_2026-07-18_11-21-24.txt")
        #expect(parsed?.platform == "Zoom")
        #expect(parsed?.meetingId == "unknown")
        #expect(parsed?.start != nil)
    }

    @Test("Rejects a malformed name")
    func malformed() {
        #expect(TranscriptFileName.parse("random.txt") == nil)
    }
}

@Suite("Notes directory resolution")
struct NotesDirectoryResolutionTests {
    @Test("A configured vault resolves to its Steno subfolder")
    func vaultResolvesToSubfolder() {
        var s = SummarizationSettings.defaults
        s.notesVaultPath = "/Users/me/Vault"
        let dir = SummarizationCoordinator.resolveNotesDirectory(s)
        #expect(dir.path == "/Users/me/Vault/Steno")
    }

    @Test("A legacy summaries override wins when no vault is set")
    func overrideResolves() {
        var s = SummarizationSettings.defaults
        s.notesVaultPath = nil
        s.summariesDirectoryPath = "/tmp/custom-summaries"
        let dir = SummarizationCoordinator.resolveNotesDirectory(s)
        #expect(dir.path == "/tmp/custom-summaries")
    }

    @Test("The default summaries folder is used when nothing is configured")
    func defaultResolves() {
        var s = SummarizationSettings.defaults
        s.notesVaultPath = nil
        s.summariesDirectoryPath = nil
        let dir = SummarizationCoordinator.resolveNotesDirectory(s)
        #expect(dir.lastPathComponent == "summaries")
    }

    @Test("A vault takes precedence over a summaries override")
    func vaultBeatsOverride() {
        var s = SummarizationSettings.defaults
        s.notesVaultPath = "/Users/me/Vault"
        s.summariesDirectoryPath = "/tmp/custom-summaries"
        let dir = SummarizationCoordinator.resolveNotesDirectory(s)
        #expect(dir.path == "/Users/me/Vault/Steno")
    }
}


@Suite("Default model bump migration")
struct DefaultModelMigrationTests {
    @Test("kiro-cli on the previous default model is bumped to the current default")
    func kiroBumpsOldDefault() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .kiroCLI
        s.keyReference = .kiroCLI
        s.model = KiroCLIProvider.previousDefaultModel
        let n = s.normalized()
        #expect(n.model == KiroCLIProvider.defaultModel)
        #expect(n.model == "claude-opus-4.6")
    }

    @Test("kiro-cli on a chosen model is left alone")
    func kiroKeepsChosenModel() {
        var s = SummarizationSettings.defaults
        s.providerFamily = .kiroCLI
        s.keyReference = .kiroCLI
        s.model = "claude-opus-4.7"
        let n = s.normalized()
        #expect(n.model == "claude-opus-4.7")
    }

    @Test("Bedrock on the previous default model is bumped to the current default")
    func bedrockBumpsOldDefault() {
        var s = SummarizationSettings.defaults
        s.model = SummarizationSettings.previousBedrockDefaultModel
        let n = s.normalized()
        #expect(n.model == "global.anthropic.claude-opus-4-6")
    }

    @Test("Bedrock on a chosen model is left alone")
    func bedrockKeepsChosenModel() {
        var s = SummarizationSettings.defaults
        s.model = "global.anthropic.claude-opus-4-7"
        let n = s.normalized()
        #expect(n.model == "global.anthropic.claude-opus-4-7")
    }
}
