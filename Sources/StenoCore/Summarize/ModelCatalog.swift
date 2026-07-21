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
/// Anthropic inference-profile ids. The Settings "Custom" field covers anything
/// not listed for either provider.
enum ModelCatalog {
    /// Curated Bedrock Anthropic inference-profile ids. The current default
    /// (Opus 4.6) is listed first so it heads the Settings dropdown.
    static let bedrockModels: [ModelOption] = [
        ModelOption(id: "global.anthropic.claude-opus-4-6", label: "Claude Opus 4.6"),
        ModelOption(id: "global.anthropic.claude-opus-4-7", label: "Claude Opus 4.7"),
        ModelOption(id: "global.anthropic.claude-sonnet-4-6", label: "Claude Sonnet 4.6")
    ]

    /// Fallback kiro-cli models used when the live list cannot be read.
    static let kiroFallbackModels: [ModelOption] = [
        ModelOption(id: "claude-opus-4.6"),
        ModelOption(id: "claude-sonnet-4.6")
    ]

    /// The models to offer for `family`. For kiro-cli this runs the CLI off the
    /// caller's task; any failure falls back to `kiroFallbackModels` and never
    /// throws, so the Settings picker always has something to show.
    static func options(
        for family: ProviderFamily,
        binaryPath: String = KiroCLIProvider.resolveBinaryPath(),
        isExecutable: @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) },
        runProcess: @Sendable (String, [String]) async throws -> Data = KiroCLIProvider.runProcessDefault
    ) async -> [ModelOption] {
        guard family == .kiroCLI else { return bedrockModels }
        guard isExecutable(binaryPath) else { return kiroFallbackModels }
        do {
            let data = try await runProcess(binaryPath, ["chat", "--list-models", "--format", "json"])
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
