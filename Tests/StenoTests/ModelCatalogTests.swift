import Foundation
import Testing
@testable import StenoCore

/// Captures the arguments handed to the fake subprocess so a test can assert on
/// the exact kiro-cli invocation.
private final class ArgsBox: @unchecked Sendable {
    var arguments: [String] = []
}

/// The per-provider model catalog: parsing the live kiro-cli model list, the
/// fallback when it cannot be read, and the hardcoded Bedrock list.
@Suite("Model catalog")
struct ModelCatalogTests {

    private let sampleKiroJSON = """
    {"models":[
      {"model_name":"auto","description":"Auto","model_id":"auto"},
      {"model_name":"claude-opus-4.6","description":"Claude Opus 4.6","model_id":"claude-opus-4.6"},
      {"model_name":"claude-sonnet-4.6","description":"Claude Sonnet 4.6","model_id":"claude-sonnet-4.6"}
    ],"default_model":"auto"}
    """

    @Test("parses the kiro-cli list, preserving order and using model_name as the label")
    func parsesKiroList() {
        let options = ModelCatalog.parseKiroModels(Data(sampleKiroJSON.utf8))
        #expect(options.map(\.id) == ["auto", "claude-opus-4.6", "claude-sonnet-4.6"])
        #expect(options.first?.label == "auto")
        #expect(options.contains { $0.id == "claude-opus-4.6" })
    }

    @Test("unparsable kiro output yields an empty list")
    func parseFailureIsEmpty() {
        #expect(ModelCatalog.parseKiroModels(Data("not json".utf8)).isEmpty)
    }

    @Test("an id with no name falls back to the id as its label")
    func labelFallsBackToId() {
        let options = ModelCatalog.parseKiroModels(Data(#"{"models":[{"model_id":"bare"}]}"#.utf8))
        #expect(options == [ModelOption(id: "bare")])
        #expect(options.first?.label == "bare")
    }

    @Test("kiro-cli options come from the live list, invoking --list-models")
    func kiroLiveOptions() async {
        let box = ArgsBox()
        let json = sampleKiroJSON
        let options = await ModelCatalog.options(
            for: .kiroCLI,
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, args, _ in box.arguments = args; return Data(json.utf8) }
        )
        #expect(box.arguments.contains("--list-models"))
        #expect(box.arguments.contains("--format"))
        #expect(options.map(\.id) == ["auto", "claude-opus-4.6", "claude-sonnet-4.6"])
    }

    @Test("kiro-cli falls back to a hardcoded list when the binary is missing")
    func kiroMissingBinaryFallback() async {
        let options = await ModelCatalog.options(
            for: .kiroCLI,
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in false },
            runProcess: { _, _, _ in Data() }
        )
        #expect(options == ModelCatalog.kiroFallbackModels)
    }

    @Test("kiro-cli falls back when the process fails")
    func kiroProcessFailureFallback() async {
        let options = await ModelCatalog.options(
            for: .kiroCLI,
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in throw SummarizationError.noAccess("boom") }
        )
        #expect(options == ModelCatalog.kiroFallbackModels)
    }

    @Test("kiro-cli falls back when the output is unparsable")
    func kiroUnparsableFallback() async {
        let options = await ModelCatalog.options(
            for: .kiroCLI,
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in Data("garbage".utf8) }
        )
        #expect(options == ModelCatalog.kiroFallbackModels)
    }

    @Test("Bedrock returns the curated Anthropic list including Claude Opus 4.6")
    func bedrockCuratedList() async {
        let options = await ModelCatalog.options(for: .bedrockRuntimeSigV4)
        #expect(options.contains { $0.id == "global.anthropic.claude-opus-4-6" })
        #expect(options == ModelCatalog.bedrockModels)
    }

    @Test("Anthropic returns its curated list, default first, with no Bedrock ids")
    func anthropicCuratedList() async {
        let options = await ModelCatalog.options(for: .anthropicMessages)
        #expect(options == ModelCatalog.anthropicModels)
        #expect(options.first?.id == AnthropicMessagesProvider.defaultModel)
        // Direct API ids carry no Bedrock inference-profile prefix.
        #expect(!options.contains { $0.id.contains("anthropic.") })
        #expect(!options.contains { $0.id.hasPrefix("global.") })
    }
}
