import Foundation
import Testing
@testable import StenoCore

@Suite("Summarization settings")
struct SummarizationSettingsTests {
    @Test("Defaults are Bedrock Mantle in us-west-2 with the Claude Sonnet profile")
    func defaults() {
        let d = SummarizationSettings.defaults
        #expect(d.enabled)
        #expect(d.providerFamily == .openAICompatible)
        #expect(d.endpointBaseURL.absoluteString == "https://bedrock-mantle.us-west-2.api.aws/v1")
        #expect(d.model == "global.anthropic.claude-sonnet-4-6")
        #expect(d.reasoningEffort == .high)
        #expect(d.authScheme == .bearer)
        #expect(d.keyReference == .environment("AWS_BEARER_TOKEN_BEDROCK"))
        #expect(d.automaticOnEnd)
        #expect(d.minimumTranscriptCharacters == 200)
    }

    @Test("Missing settings file yields defaults")
    func missingFile() {
        let url = summTempDir().appendingPathComponent("nope.json")
        #expect(SummarizationSettings.load(from: url) == .defaults)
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
