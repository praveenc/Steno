import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: Settings named the summarization mode but not which provider or
// model would write the summary, so there was no way to tell from the main
// page what a summary would come from. The summarizer line says it in one
// sentence, read from the same settings the summarizer uses.
@MainActor
@Suite("Summarizer line (properties)")
struct SummarizerLinePropertyTests {
    static let models = ["claude-opus-5.5", "global.anthropic.claude-opus-4-7", "claude-sonnet-5", "my-custom-model", "  padded  "]

    @Test("The line names the provider and the model, or says summaries are off")
    func line() {
        var rng = SplitMix64(seed: 3)
        for _ in 0..<400 {
            var s = SummarizationSettings.defaults
            s.providerFamily = ProviderFamily.allCases.randomElement(using: &rng)!
            s.model = Self.models.randomElement(using: &rng)!
            s.enabled = Bool.random(using: &rng)
            let line = SummarizerLine.text(for: s)
            if !s.enabled {
                #expect(line == "Summaries are off", "\(s.providerFamily)")
                continue
            }
            #expect(line.hasPrefix("Summarizing with "), "\(line)")
            #expect(line.contains(SummarizerLine.providerName(s.providerFamily)), "\(line)")
            #expect(line.contains(SummarizerLine.modelName(s.model, family: s.providerFamily)), "\(line)")
            #expect(!line.contains("  ") && line == line.trimmingCharacters(in: .whitespaces), "\(line)")
        }
    }

    @Test("Curated models read by their label; unknown ids read as given")
    func modelNames() {
        #expect(SummarizerLine.modelName("global.anthropic.claude-opus-4-7", family: .bedrockRuntimeSigV4) == "Claude Opus 4.7")
        #expect(SummarizerLine.modelName("claude-opus-5", family: .anthropicMessages) == "Claude Opus 5")
        #expect(SummarizerLine.modelName("claude-opus-5.5", family: .kiroCLI) == "claude-opus-5.5")
        #expect(SummarizerLine.modelName("", family: .kiroCLI) == "its default model")
    }

    @Test("Provider names are short and say nothing about authentication")
    func providerNames() {
        #expect(SummarizerLine.providerName(.kiroCLI) == "Kiro CLI")
        #expect(SummarizerLine.providerName(.bedrockRuntimeSigV4) == "Amazon Bedrock")
        #expect(SummarizerLine.providerName(.anthropicMessages) == "Anthropic")
        #expect(SummarizerLine.text(for: {
            var s = SummarizationSettings.defaults
            s.enabled = true; s.providerFamily = .kiroCLI; s.model = "claude-opus-5.5"
            return s
        }()) == "Summarizing with Kiro CLI, claude-opus-5.5")
    }
}
