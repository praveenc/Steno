import Foundation
import Testing
@testable import StenoCore

/// Captures the arguments handed to the fake subprocess so a test can assert on
/// the exact kiro-cli invocation.
private final class ArgsBox: @unchecked Sendable {
    var arguments: [String] = []
}

/// The per-provider model catalog: the live kiro-cli and Bedrock lists, the
/// built-in fallbacks, and the curated Anthropic list.
@Suite("Model catalog")
struct ModelCatalogTests {

    /// `kiro-cli chat --list-models` as kiro-cli 3.8.2 printed it on 2026-12-05.
    static let sampleKiroTable = """
    Available models (* = default):

    * auto                 1.00x credits      Models chosen by task for optimal usage and consistent quality
      claude-opus-5.5      2.00x credits      Claude Opus 5.5 model with 1M context window
      claude-sonnet-5.5    1.30x credits      Claude Sonnet 5.5 model with 1M context window
      gpt-5.6-sol          4.40x credits      OpenAI GPT 5.6 Sol with 1M context window
      claude-opus-4.8      2.20x credits      Claude Opus 4.8 model with 1M context window
    """

    @Test("parses the kiro-cli table, preserving order and labeling by alias")
    func parsesKiroTable() {
        let options = ModelCatalog.parseKiroModels(Self.sampleKiroTable)
        #expect(options.map(\.id) == ["auto", "claude-opus-5.5", "claude-sonnet-5.5", "gpt-5.6-sol", "claude-opus-4.8"])
        #expect(options.allSatisfy { $0.label == $0.id })
    }

    @Test("unparsable kiro output yields an empty list")
    func parseFailureIsEmpty() {
        #expect(ModelCatalog.parseKiroModels("not a table").isEmpty)
        #expect(ModelCatalog.parseKiroModels(#"{"models":[]}"#).isEmpty)
    }

    @Test("kiro-cli options come from the live list, invoking --list-models")
    func kiroLiveOptions() async {
        let box = ArgsBox()
        let table = Self.sampleKiroTable
        let listing = await ModelCatalog.discoverKiro(
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, args, _ in box.arguments = args; return Data(table.utf8) }
        )
        #expect(box.arguments == ["chat", "--list-models"])
        #expect(listing.failure == nil)
        #expect(listing.options.first?.id == "auto")
        #expect(listing.options.contains { $0.id == "claude-opus-5.5" })
    }

    @Test("kiro-cli falls back to the built-in list when the binary is missing")
    func kiroMissingBinaryFallback() async {
        let listing = await ModelCatalog.discoverKiro(
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in false },
            runProcess: { _, _, _ in Data() }
        )
        #expect(listing.options == ModelCatalog.kiroFallbackModels)
        #expect(listing.failure == "kiro-cli was not found")
    }

    @Test("kiro-cli falls back when the process fails, carrying the reason")
    func kiroProcessFailureFallback() async {
        let listing = await ModelCatalog.discoverKiro(
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in throw SummarizationError.noAccess("kiro-cli exited 1.") }
        )
        #expect(listing.options == ModelCatalog.kiroFallbackModels)
        #expect(listing.failure == "kiro-cli exited 1.")
    }

    @Test("kiro-cli falls back when the output is unparsable")
    func kiroUnparsableFallback() async {
        let listing = await ModelCatalog.discoverKiro(
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in Data("garbage".utf8) }
        )
        #expect(listing.options == ModelCatalog.kiroFallbackModels)
        #expect(listing.failure != nil)
    }

    @Test("The built-in lists lead with the Opus 5.5 default and carry the current models")
    func builtInLists() {
        #expect(ModelCatalog.bedrockModels.first?.id == SummarizationSettings.defaults.model)
        #expect(ModelCatalog.kiroFallbackModels.first?.id == KiroCLIProvider.defaultModel)
        for version in ["opus-5", "sonnet-5", "opus-4-8", "opus-4-7"] {
            #expect(ModelCatalog.bedrockModels.contains { $0.id == "global.anthropic.claude-\(version)" }, "\(version)")
        }
        #expect(ModelCatalog.bedrockModels.contains { $0.id == "global.anthropic.claude-sonnet-5-5" })
        for alias in ["claude-sonnet-5.5", "claude-opus-5", "claude-sonnet-5", "claude-opus-4.8", "claude-opus-4.7"] {
            #expect(ModelCatalog.kiroFallbackModels.contains { $0.id == alias }, "\(alias)")
        }
        // Not a Bedrock inference profile (2026-12-05 ListInferenceProfiles).
        #expect(!ModelCatalog.bedrockModels.contains { $0.id == "global.anthropic.claude-opus-4-6" })
    }

    @Test("Anthropic returns its curated list, default first, with no Bedrock ids")
    func anthropicCuratedList() {
        let options = ModelCatalog.builtIn(for: .anthropicMessages)
        #expect(options == ModelCatalog.anthropicModels)
        #expect(options.first?.id == AnthropicMessagesProvider.defaultModel)
        // Direct API ids carry no Bedrock inference-profile prefix.
        #expect(!options.contains { $0.id.contains("anthropic.") })
        #expect(!options.contains { $0.id.hasPrefix("global.") })
    }

    @Test("The selected model is listed even when the provider does not report it")
    func selectedModelAlwaysListed() {
        let listed = ModelCatalog.including("my.custom-model", in: ModelCatalog.bedrockModels, family: .bedrockRuntimeSigV4)
        #expect(listed.last == ModelOption(id: "my.custom-model"))
        #expect(listed.count == ModelCatalog.bedrockModels.count + 1)
        let known = ModelCatalog.including("claude-opus-4.7", in: [], family: .kiroCLI)
        #expect(known == [ModelOption(id: "claude-opus-4.7")])
        #expect(ModelCatalog.including("", in: [], family: .kiroCLI).isEmpty)
        #expect(ModelCatalog.including(KiroCLIProvider.defaultModel, in: ModelCatalog.kiroFallbackModels, family: .kiroCLI)
            == ModelCatalog.kiroFallbackModels)
    }
}
