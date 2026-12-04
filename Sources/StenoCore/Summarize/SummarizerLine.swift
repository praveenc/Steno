import Foundation

/// One sentence naming what writes the summaries: "Summarizing with Kiro CLI,
/// claude-opus-5.5". Read from the same settings the summarizer uses, so it can
/// never name a different provider or model than the next summary comes from.
enum SummarizerLine {
    static func text(for settings: SummarizationSettings) -> String {
        guard settings.enabled else { return "Summaries are off" }
        let model = modelName(settings.model, family: settings.providerFamily)
        return "Summarizing with \(providerName(settings.providerFamily)), \(model)"
    }

    /// The provider and model alone, for a labeled row: "Kiro CLI, claude-opus-5.5".
    static func writer(for settings: SummarizationSettings) -> String {
        "\(providerName(settings.providerFamily)), \(modelName(settings.model, family: settings.providerFamily))"
    }

    /// The provider's name alone. The picker's `displayName` also says how it
    /// authenticates, which is detail for the AI Provider page.
    static func providerName(_ family: ProviderFamily) -> String {
        switch family {
        case .openAICompatible: "an OpenAI-compatible service"
        case .anthropicMessages: "Anthropic"
        case .bedrockRuntimeSigV4: "Amazon Bedrock"
        case .kiroCLI: "Kiro CLI"
        }
    }

    /// A curated model's label, otherwise the id as configured.
    static func modelName(_ id: String, family: ProviderFamily) -> String {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "its default model" }
        let curated: [ModelOption] = switch family {
        case .anthropicMessages: ModelCatalog.anthropicModels
        case .bedrockRuntimeSigV4, .openAICompatible: ModelCatalog.bedrockModels
        case .kiroCLI: ModelCatalog.kiroFallbackModels
        }
        return curated.first { $0.id == trimmed }?.label ?? trimmed
    }
}
