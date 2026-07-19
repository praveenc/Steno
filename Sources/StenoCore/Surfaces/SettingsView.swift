import SwiftUI

/// Settings surface. Configures summarization: the provider key (stored in the
/// Keychain), the enablement toggles, and a read-only view of the active
/// provider. Richer provider editing is deferred to onboarding-setup.
struct SettingsView: View {
    @State private var model = SummarizationSettingsModel()
    @State private var keyInput: String = ""

    var body: some View {
        Form {
            Section("Summarization") {
                Toggle("Summarize meetings", isOn: $model.isEnabled)
                Toggle("Summarize automatically when a meeting ends", isOn: $model.isAutomaticOnEnd)
                    .disabled(!model.isEnabled)
            }

            Section("Provider Key") {
                keySourceRow
                SecureField("Paste a provider key", text: $keyInput)
                HStack {
                    Button("Save Key") {
                        model.saveKey(keyInput)
                        keyInput = ""
                    }
                    .disabled(trimmedKeyInput.isEmpty)
                    Button("Remove Key") { model.removeKey() }
                        .disabled(model.keySource != .keychain)
                }
                Text("The key is stored in your macOS Keychain, never in a settings file.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Active Provider") {
                LabeledContent("Provider", value: model.providerDisplayName)
                LabeledContent("Family", value: model.settings.providerFamily.displayName)
                LabeledContent("Endpoint", value: model.settings.endpointBaseURL.absoluteString)
                LabeledContent("Model", value: model.settings.model)
                LabeledContent("Reasoning", value: model.settings.reasoningEffort.displayName)
            }
        }
        .formStyle(.grouped)
        .navigationTitle(Surface.settings.title)
    }

    private var trimmedKeyInput: String {
        keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// One line describing where the active key comes from, without the secret.
    @ViewBuilder
    private var keySourceRow: some View {
        switch model.keySource {
        case .keychain:
            Label("Key stored in Keychain", systemImage: "key.fill")
                .foregroundStyle(.green)
        case .environment(let name):
            Label("Using environment variable \(name)", systemImage: "terminal")
                .foregroundStyle(.secondary)
        case .awsProfile(let name):
            Label("Using AWS profile \(name)", systemImage: "person.badge.key")
                .foregroundStyle(.secondary)
        case .none:
            Label("No key configured", systemImage: "key")
                .foregroundStyle(.orange)
        }
    }
}

private extension ProviderFamily {
    var displayName: String {
        switch self {
        case .openAICompatible: "OpenAI-compatible"
        case .anthropicMessages: "Anthropic Messages"
        case .bedrockRuntimeSigV4: "Amazon Bedrock (SigV4)"
        }
    }
}

private extension ReasoningEffort {
    var displayName: String {
        switch self {
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }
}
