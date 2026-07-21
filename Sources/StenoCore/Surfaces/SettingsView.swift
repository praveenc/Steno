import SwiftUI
import AppKit

/// Settings surface. Configures capture and summarization: the summarization
/// mode, the provider, and the provider key (stored in the Keychain), plus a
/// read-only view of the active provider, and a control to reopen the guided
/// setup. Summarization state is shared with the setup flow through the injected
/// `SummarizationSettingsModel`, so there is one source of truth.
struct SettingsView: View {
    @Bindable var summarization: SummarizationSettingsModel
    @Bindable var capture: CaptureSettingsModel
    let onRunSetupAgain: () -> Void
    @State private var keyInput: String = ""
    @State private var profileDraft: String = ""
    @State private var modelDraft: String = ""
    @State private var modelOptions: [ModelOption] = []
    @State private var modelIsCustom = false

    var body: some View {
        TabView {
            generalForm
                .tabItem { Label("General", systemImage: "gearshape") }
            providerForm
                .tabItem { Label("AI Provider", systemImage: "sparkles") }
            advancedForm
                .tabItem { Label("Advanced", systemImage: "wrench.and.screwdriver") }
        }
        .navigationTitle(Surface.settings.title)
        .onAppear { seedProviderDrafts() }
        .onChange(of: summarization.selectedProvider) { seedProviderDrafts() }
        .task(id: summarization.selectedProvider) { await loadModelOptions() }
    }

    @ViewBuilder private var generalForm: some View {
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
                Picker("Summaries", selection: $summarization.mode) {
                    ForEach(SummarizationSettingsModel.SummarizationMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Text(summaryModeHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Notes storage") {
                LabeledContent("Notes go to", value: summarization.notesDestinationDescription)
                HStack {
                    Button("Choose Vault...") { chooseVault() }
                    Button("Use Steno's folder") { summarization.setNotesVault(nil) }
                        .disabled(summarization.notesVaultPath == nil)
                }
                Text("Keep notes in Steno's folder, or point Steno at an Obsidian vault. Inside a vault, notes go in a Steno subfolder as YYYY-MM-DD Title.md with frontmatter.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("Open notes with", value: summarization.notesEditorDescription)
                HStack {
                    Button("Choose App...") { chooseEditor() }
                    Button("Use system default") { summarization.setNotesEditorApp(nil) }
                        .disabled(summarization.notesEditorAppPath == nil)
                }
                Text("Choose the app that opens when you click Summary, or use the system default handler for the note file type.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder private var providerForm: some View {
        Form {
            Section("Provider") {
                Picker("Backend", selection: providerBinding) {
                    Text("Amazon Bedrock (SigV4)").tag(ProviderFamily.bedrockRuntimeSigV4)
                    Text("Kiro CLI (local login)").tag(ProviderFamily.kiroCLI)
                }
                Text(providerHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Provider configuration") {
                if summarization.selectedProvider == .bedrockRuntimeSigV4 {
                    TextField("AWS profile", text: $profileDraft)
                        .onSubmit { commitProfile() }
                    Text("The AWS profile used to sign Bedrock requests. Leave blank to use your default or environment AWS profile. Press Return to apply.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Picker("Model", selection: modelSelectionBinding) {
                    ForEach(modelOptions) { option in
                        Text(option.label).tag(option.id)
                    }
                    Text("Custom...").tag("custom")
                }
                if showsCustomModelField {
                    TextField("Model id", text: $modelDraft)
                        .onSubmit { commitModel() }
                    Text("A model identifier or alias that is not in the list. Press Return to apply. A blank value keeps the current model.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("The model this provider uses. Pick Custom to enter an identifier that is not listed.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Provider Key") {
                keySourceRow
                if summarization.selectedProvider == .kiroCLI {
                    Text("Kiro CLI signs in on its own. No key is needed here. If summaries fail, run kiro-cli login in a terminal.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    SecureField("Paste a provider key", text: $keyInput)
                    HStack {
                        Button("Save Key") {
                            summarization.saveKey(keyInput)
                            keyInput = ""
                        }
                        .disabled(trimmedKeyInput.isEmpty)
                        Button("Remove Key") { summarization.removeKey() }
                            .disabled(summarization.keySource != .keychain)
                    }
                    Text("The key is stored in your macOS Keychain, never in a settings file.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Active Provider") {
                LabeledContent("Provider", value: summarization.providerDisplayName)
                LabeledContent("Family", value: summarization.settings.providerFamily.displayName)
                if summarization.selectedProvider == .kiroCLI {
                    LabeledContent("Endpoint", value: "Local kiro-cli tool")
                } else {
                    LabeledContent("Endpoint", value: summarization.settings.endpointBaseURL.absoluteString)
                }
                LabeledContent("Reasoning", value: summarization.settings.reasoningEffort.displayName)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder private var advancedForm: some View {
        Form {
            Section("Logs") {
                Button("Reveal summarization logs") { revealLogs() }
                Text("Steno records one line per summarization attempt (success, skip, or failure) to a log file, so you can see why a meeting was or was not summarized.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Setup") {
                Button("Run setup again") { onRunSetupAgain() }
                Text("Reopen the guided setup to re-check Accessibility access or change your provider. Your existing settings are kept.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var trimmedKeyInput: String {
        keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Seed the editable draft fields from the current settings. Called on
    /// appear and whenever the selected provider changes, so a provider switch
    /// that resets the model is reflected in the field.
    private func seedProviderDrafts() {
        profileDraft = summarization.awsProfileName
        modelDraft = summarization.modelIdentifier
        modelIsCustom = false
    }

    /// Commit the AWS profile draft, then re-seed from the stored value.
    private func commitProfile() {
        summarization.setAWSProfile(profileDraft)
        profileDraft = summarization.awsProfileName
    }

    /// Commit the model draft, then re-seed so an ignored empty submission
    /// snaps the field back to the current model.
    private func commitModel() {
        summarization.setModel(modelDraft)
        modelDraft = summarization.modelIdentifier
    }

    /// Whether the model field shows as free-text custom entry: either the user
    /// picked Custom, or the active model is not one of the listed options.
    private var showsCustomModelField: Bool {
        modelIsCustom || !modelOptions.contains { $0.id == summarization.modelIdentifier }
    }

    /// Binds the model picker. Selecting a listed model commits it immediately;
    /// selecting Custom reveals the text field without changing the model.
    private var modelSelectionBinding: Binding<String> {
        Binding(
            get: { showsCustomModelField ? "custom" : summarization.modelIdentifier },
            set: { newValue in
                if newValue == "custom" {
                    modelIsCustom = true
                } else {
                    modelIsCustom = false
                    summarization.setModel(newValue)
                    modelDraft = newValue
                }
            }
        )
    }

    /// Load the selectable models for the active provider. kiro-cli is queried
    /// live; a failure falls back to a small hardcoded list.
    private func loadModelOptions() async {
        modelOptions = await ModelCatalog.options(for: summarization.selectedProvider)
    }

    private func chooseVault() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.message = "Choose an Obsidian vault (or any folder) for your notes."
        if panel.runModal() == .OK, let url = panel.url {
            summarization.setNotesVault(url.path)
        }
    }

    private func chooseEditor() {
        if let url = NoteOpener.promptForEditorApp() {
            summarization.setNotesEditorApp(url.path)
        }
    }

    private func revealLogs() {
        let dir = summarization.logsDirectory
        let logFile = dir.appendingPathComponent(SummarizationLog.fileName)
        if FileManager.default.fileExists(atPath: logFile.path) {
            NSWorkspace.shared.activateFileViewerSelecting([logFile])
        } else {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            NSWorkspace.shared.open(dir)
        }
    }

    /// Binds the picker to the model's two-option provider selection. Setting a
    /// value switches the whole provider configuration and persists it.
    private var providerBinding: Binding<ProviderFamily> {
        Binding(
            get: { summarization.selectedProvider },
            set: { summarization.selectProvider($0) }
        )
    }

    private var summaryModeHint: String {
        switch summarization.mode {
        case .off:
            return "Steno does not summarize meetings. Choose Manual or Automatic to create summaries."
        case .manual:
            return "Summarize on demand from the Notes tab. Meetings are not summarized automatically."
        case .automatic:
            return "Every meeting is summarized automatically when it ends. You can also summarize from the Notes tab."
        }
    }

    private var providerHint: String {
        switch summarization.selectedProvider {
        case .kiroCLI:
            return "Uses your local kiro-cli login. No key is stored."
        default:
            return "Signs Bedrock requests with AWS SigV4 from your AWS profile."
        }
    }

    /// One line describing where the active key comes from, without the secret.
    @ViewBuilder
    private var keySourceRow: some View {
        switch summarization.keySource {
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
