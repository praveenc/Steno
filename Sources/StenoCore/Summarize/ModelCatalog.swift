import Foundation

/// A model a provider can be pointed at: the identifier passed to the provider
/// and a human-facing label for the Settings picker. For kiro-cli the id is a
/// model alias; for Bedrock it is an inference-profile id.
struct ModelOption: Equatable, Sendable, Identifiable {
    let id: String
    let label: String

    init(id: String, label: String? = nil) {
        self.id = id
        if let label, !label.isEmpty {
            self.label = label
        } else {
            self.label = id
        }
    }
}

/// Supplies the selectable models for a provider.
///
/// kiro-cli is queried live (`kiro-cli chat --list-models --format json`), which
/// is fast and always current; a small hardcoded list is the fallback when the
/// tool is missing, not signed in, or prints something unparsable. Bedrock has
/// no cheap listing (the control-plane `ListInferenceProfiles` API needs a
/// separate endpoint and IAM permission), so its list is a curated set of
/// Anthropic inference-profile ids. The Anthropic direct API is also curated:
/// its Models API needs the key before the list can load, and a fixed list
/// matches how Bedrock is handled. The Settings "Custom" field covers anything
/// not listed for any provider.
enum ModelCatalog {
    /// Curated Bedrock Anthropic inference-profile ids. The current default
    /// (Opus 4.6) is listed first so it heads the Settings dropdown.
    static let bedrockModels: [ModelOption] = [
        ModelOption(id: "global.anthropic.claude-opus-4-6", label: "Claude Opus 4.6"),
        ModelOption(id: "global.anthropic.claude-opus-4-7", label: "Claude Opus 4.7"),
        ModelOption(id: "global.anthropic.claude-sonnet-4-6", label: "Claude Sonnet 4.6")
    ]

    /// Curated Anthropic direct API model ids, from the Anthropic models
    /// overview. The provider default (Sonnet 5) is listed first so it heads the
    /// Settings dropdown.
    static let anthropicModels: [ModelOption] = [
        ModelOption(id: AnthropicMessagesProvider.defaultModel, label: "Claude Sonnet 5"),
        ModelOption(id: "claude-opus-5", label: "Claude Opus 5"),
        ModelOption(id: "claude-fable-5-1", label: "Claude Fable 5.1"),
        ModelOption(id: "claude-haiku-4-5-20251001", label: "Claude Haiku 4.5")
    ]

    /// Fallback kiro-cli models used when the live list cannot be read.
    static let kiroFallbackModels: [ModelOption] = [
        ModelOption(id: "claude-opus-4.6"),
        ModelOption(id: "claude-sonnet-4.6")
    ]

    /// The deadline for `kiro-cli chat --list-models`. Settings waits on it, and
    /// a slow list falls back to `kiroFallbackModels`, so it stays short.
    static let listTimeout: TimeInterval = 15

    /// The models to offer for `family`. For kiro-cli this runs the CLI off the
    /// caller's task; any failure falls back to `kiroFallbackModels` and never
    /// throws, so the Settings picker always has something to show. The other
    /// families return their curated lists.
    static func options(
        for family: ProviderFamily,
        binaryPath: String = KiroCLIProvider.resolveBinaryPath(),
        isExecutable: @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) },
        runProcess: @Sendable (String, [String], Data?) async throws -> Data = KiroCLIProvider.runProcess(timeout: listTimeout)
    ) async -> [ModelOption] {
        switch family {
        case .anthropicMessages:
            return anthropicModels
        case .bedrockRuntimeSigV4, .openAICompatible:
            return bedrockModels
        case .kiroCLI:
            break
        }
        guard isExecutable(binaryPath) else { return kiroFallbackModels }
        do {
            let data = try await runProcess(binaryPath, ["chat", "--list-models", "--format", "json"], nil)
            let parsed = parseKiroModels(data)
            return parsed.isEmpty ? kiroFallbackModels : parsed
        } catch {
            return kiroFallbackModels
        }
    }

    /// Parse the JSON printed by `kiro-cli chat --list-models --format json` into
    /// options, preserving the order kiro reports and using the model name as the
    /// label. Returns an empty array on any decode failure so the caller falls
    /// back to a hardcoded list.
    static func parseKiroModels(_ data: Data) -> [ModelOption] {
        struct Response: Decodable {
            struct Model: Decodable {
                let modelId: String
                let modelName: String?
                enum CodingKeys: String, CodingKey {
                    case modelId = "model_id"
                    case modelName = "model_name"
                }
            }
            let models: [Model]
        }
        guard let response = try? JSONDecoder().decode(Response.self, from: data) else { return [] }
        return response.models.map { ModelOption(id: $0.modelId, label: $0.modelName) }
    }
}
