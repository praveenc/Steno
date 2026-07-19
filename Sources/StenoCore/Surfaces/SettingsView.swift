import SwiftUI

/// Settings surface. Configures summarization: the provider key (stored in the
/// Keychain), the enablement toggles, and a read-only view of the active
/// provider. Richer provider editing is deferred to onboarding-setup.
struct SettingsView: View {
    @State private var model = SummarizationSettingsModel()
    @Bindable var capture: CaptureSettingsModel
    @State private var keyInput: String = ""

    var body: some View {
        Form {
            Section("Capture") {
                Toggle("Start watching on launch", isOn: $capture.startWatchingOnLaunch)
                Text("Steno begins watching for meetings as soon as it opens, so an active meeting is not missed.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Stepper(
                    value: $capture.graceWindowSeconds,
                    in: CaptureSettings.minGraceSeconds...CaptureSettings.maxGraceSeconds,
                    step: CaptureSettings.graceStepSeconds
                ) {
                    LabeledContent("Wait after a meeting ends", value: "\(capture.graceWindowSeconds)s")
                }
                Text("How long Steno keeps a session open after captions stop, so a quick reconnect stays in one transcript.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Summarization") {
                Picker("Summaries", selection: $model.mode) {
                    ForEach(SummarizationSettingsModel.SummarizationMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Text(summaryModeHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Provider") {
                Picker("Backend", selection: providerBinding) {
                    Text("Amazon Bedrock (SigV4)").tag(ProviderFamily.bedrockRuntimeSigV4)
                    Text("Kiro CLI (local login)").tag(ProviderFamily.kiroCLI)
                }
                Text(providerHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Provider Key") {
                keySourceRow
                if model.selectedProvider == .kiroCLI {
                    Text("Kiro CLI signs in on its own. No key is needed here. If summaries fail, run kiro-cli login in a terminal.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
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
            }

            Section("Active Provider") {
                LabeledContent("Provider", value: model.providerDisplayName)
                LabeledContent("Family", value: model.settings.providerFamily.displayName)
                if model.selectedProvider == .kiroCLI {
                    LabeledContent("Endpoint", value: "Local kiro-cli tool")
                } else {
                    LabeledContent("Endpoint", value: model.settings.endpointBaseURL.absoluteString)
                }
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

    /// Binds the picker to the model's two-option provider selection. Setting a
    /// value switches the whole provider configuration and persists it.
    private var providerBinding: Binding<ProviderFamily> {
        Binding(
            get: { model.selectedProvider },
            set: { model.selectProvider($0) }
        )
    }

    private var summaryModeHint: String {
        switch model.mode {
        case .off:
            return "Steno does not summarize meetings. Choose Manual or Automatic to create summaries."
        case .manual:
            return "Summarize on demand from the Notes tab. Meetings are not summarized automatically."
        case .automatic:
            return "Every meeting is summarized automatically when it ends. You can also summarize from the Notes tab."
        }
    }

    private var providerHint: String {
        switch model.selectedProvider {
        case .kiroCLI:
            return "Uses your local kiro-cli login. No key is stored."
        default:
            return "Signs Bedrock requests with AWS SigV4 from your AWS profile."
        }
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
        case .kiroCLI:
            Label("Using local kiro-cli login", systemImage: "terminal")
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
        case .kiroCLI: "Kiro CLI (local login)"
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
