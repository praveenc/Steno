import SwiftUI
import AppKit
import CoreGraphics

enum SettingsCategory: String, CaseIterable, Identifiable {
    case general
    case provider
    case advanced

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "General"
        case .provider: "AI Provider"
        case .advanced: "Advanced"
        }
    }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .provider: "sparkles"
        case .advanced: "wrench.and.screwdriver"
        }
    }
}

/// The Settings page in the main window's detail pane: a section picker over
/// one grouped form, kept to a readable width.
struct SettingsPage: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Picker("Settings section", selection: $model.settingsCategory) {
                ForEach(SettingsCategory.allCases) { category in
                    Label(category.title, systemImage: category.systemImage).tag(category)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            // "Saved" beside the section picker, so one place confirms a
            // change on every tab, outside the scrolling form.
            .overlay(alignment: .trailing) {
                SavedBadge(indicator: model.saved)
                    .fixedSize()
                    .offset(x: 12)
                    .alignmentGuide(.trailing) { $0[.leading] }
            }
            .padding(.top, 12)
            .padding(.bottom, 4)

            SettingsView(
                summarization: model.summarization,
                capture: model.capture,
                category: model.settingsCategory,
                onRunSetupAgain: { model.runSetupAgain() },
                adHocSigned: model.isAdHocSigned
            )
            .frame(maxWidth: 640)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(Surface.settings.title)
        .toolbar {
            ToolbarItem(placement: .principal) {
                CaptureStatusCapsule(model: model)
            }
        }
    }
}

/// One Settings section. Configures capture and summarization: the summarization
/// mode, the provider, and the provider key (stored in the Keychain), plus a
/// read-only view of the active endpoint, and a control to reopen the guided
/// setup. Summarization state is shared with the setup flow through the injected
/// `SummarizationSettingsModel`, so there is one source of truth.
struct SettingsView: View {
    @Bindable var summarization: SummarizationSettingsModel
    @Bindable var capture: CaptureSettingsModel
    let category: SettingsCategory
    let onRunSetupAgain: () -> Void
    /// Whether this build is ad-hoc signed, so the footer warns about rebuilds.
    var adHocSigned: Bool = SigningIdentity.isAdHoc
    /// Reads the Screen Recording grant. Injected so tests render both states.
    var screenRecordingGranted: () -> Bool = { CGPreflightScreenCaptureAccess() }
    @State private var screenRecording: Bool?
    @State private var keyInput: String = ""
    @State private var modelDraft: String = ""
    @State private var modelIsCustom = false

    var body: some View {
        Group {
            switch category {
            case .general: generalForm
            case .provider: providerForm
            case .advanced: advancedForm
            }
        }
        .formStyle(.grouped)
        .noInitialTextFocus()
        .onAppear { seedProviderDrafts() }
        .onChange(of: summarization.selectedProvider) { seedProviderDrafts() }
        .task(id: summarization.modelDiscoveryKey) { await summarization.refreshModels() }
    }

    @ViewBuilder private var generalForm: some View {
        Form {
            Section {
                Toggle("Start watching when Steno opens", isOn: $capture.startWatchingOnLaunch)
                LabeledContent("Keep a meeting open after captions stop") {
                    Stepper(
                        value: $capture.graceWindowSeconds,
                        in: CaptureSettings.minGraceSeconds...CaptureSettings.maxGraceSeconds,
                        step: CaptureSettings.graceStepSeconds
                    ) {
                        Text("\(capture.graceWindowSeconds) seconds")
                            .monospacedDigit()
                    }
                }
                LabeledContent("Screen Recording") {
                    ScreenRecordingRow(granted: screenRecording ?? screenRecordingGranted(),
                                       openSettings: ScreenRecordingRow.openSystemSettings)
                }
            } header: {
                Text("Capture")
            } footer: {
                Text(PermissionText.captureFooter(adHoc: adHocSigned))
            }
            // Re-read when Steno comes back from System Settings, where the user grants it.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                screenRecording = screenRecordingGranted()
            }

            Section {
                Picker("Summarize meetings", selection: $summarization.mode) {
                    ForEach(SummarizationSettingsModel.SummarizationMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)
                LabeledContent("Summaries are written by") {
                    Text(SummarizerLine.writer(for: summarization.settings))
                        .foregroundStyle(summarization.settings.enabled ? .primary : .secondary)
                        .textSelection(.enabled)
                }
            } header: {
                Text("Summaries")
            } footer: {
                Text(summaryModeHint)
            }

            Section {
                LabeledContent("Save notes to") {
                    Menu {
                        Button("Steno\u{2019}s Folder") { summarization.setNotesVault(nil) }
                            .disabled(summarization.notesVaultPath == nil)
                        Divider()
                        Button("Choose Vault\u{2026}") { summarization.chooseNotesVault() }
                    } label: {
                        Label(vaultName, systemImage: "folder")
                    }
                    .fixedSize()
                    .help(summarization.notesDestinationDescription)
                }
                LabeledContent("Open notes with") {
                    Menu {
                        Button("System Default") { summarization.setNotesEditorApp(nil) }
                            .disabled(summarization.notesEditorAppPath == nil)
                        Divider()
                        Button("Choose App\u{2026}") { chooseEditor() }
                    } label: {
                        Text(summarization.notesEditorDescription)
                    }
                    .fixedSize()
                }
            } header: {
                Text("Notes")
            } footer: {
                Text("Point Steno at an Obsidian vault to keep notes beside your writing. Inside a vault, notes go in a Steno subfolder as YYYY-MM-DD Title.md with frontmatter.")
            }
        }
    }

    /// The chosen vault's folder name (the full path is in the tooltip), or
    /// Steno's own folder.
    private var vaultName: String {
        guard let path = summarization.notesVaultPath, !path.isEmpty else { return "Steno\u{2019}s Folder" }
        return URL(fileURLWithPath: path).lastPathComponent
    }

    @ViewBuilder private var providerForm: some View {
        Form {
            Section {
                Picker("Provider", selection: summarization.providerBinding) {
                    ForEach(ProviderFamily.selectable, id: \.self) { family in
                        Text(family.displayName).tag(family)
                    }
                }
                if summarization.selectedProvider == .bedrockRuntimeSigV4 {
                    Picker("AWS profile", selection: summarization.awsProfileBinding) {
                        ForEach(summarization.awsProfileOptions) { option in
                            Text(option.label).tag(option.name)
                        }
                    }
                    LabeledContent("Sign-in") {
                        AWSProfileStatusRow(status: summarization.awsProfileStatus)
                    }
                    // Runs when the row appears (Settings opens on this page or
                    // Bedrock is chosen) and again for each new profile.
                    .task(id: summarization.awsProfileName) {
                        summarization.refreshAWSProfiles()
                        await summarization.verifyAWSProfile()
                    }
                }
                if summarization.selectedProvider == .openRouter {
                    Toggle("Free models only", isOn: $summarization.openRouterFreeOnly)
                }
                Picker("Model", selection: modelSelectionBinding) {
                    ForEach(pickerState.options) { option in
                        Text(option.label).tag(option.id)
                    }
                    Divider()
                    Text("Custom\u{2026}").tag(ModelPickerState.customTag)
                }
                if let modelListFailure = summarization.modelListFailure {
                    Text("Couldn\u{2019}t load models: \(modelListFailure)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                if showsCustomModelField {
                    LabeledContent("Model ID") {
                        TextField("Model ID", text: $modelDraft)
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .font(.system(.body, design: .monospaced))
                            .onSubmit { commitModel() }
                    }
                }
                // A provider without a key signs in on its own; one status row
                // says how, in place of a credentials section with nothing to do.
                if !summarization.selectedProvider.usesProviderKey {
                    LabeledContent("Credentials") {
                        KeySourceRow(keySource: summarization.keySource)
                    }
                }
            } footer: {
                Text(providerFooter)
            }

            if summarization.selectedProvider.usesProviderKey {
                Section {
                    KeySourceRow(keySource: summarization.keySource)
                    SecureField("API key", text: $keyInput, prompt: Text("Paste a key"))
                    HStack {
                        KeyErrorRow(message: summarization.lastKeyError)
                        Spacer()
                        Button("Remove Key", role: .destructive) { summarization.removeKey() }
                            .disabled(summarization.keySource != .keychain)
                        Button("Save Key") {
                            summarization.saveKey(keyInput)
                            keyInput = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(trimmedKeyInput.isEmpty)
                    }
                } header: {
                    Text("API Key")
                } footer: {
                    Text("The key is stored in your macOS Keychain, never in a settings file.")
                }
            }

            Section("Details") {
                LabeledContent("Endpoint") {
                    if summarization.selectedProvider == .kiroCLI {
                        Text("Local kiro-cli tool")
                    } else {
                        Text(summarization.settings.endpointBaseURL.absoluteString)
                            .font(.system(.body, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(summarization.settings.endpointBaseURL.absoluteString)
                    }
                }
                // The configured family, not the picker's: a hidden OpenAI-compatible
                // setup reads as Bedrock in the picker but does send the effort.
                if summarization.settings.providerFamily.sendsReasoningEffort {
                    LabeledContent("Reasoning", value: summarization.settings.reasoningEffort.displayName)
                }
                if summarization.settings.providerFamily.sendsMaxOutputTokens {
                    LabeledContent("Maximum note length") {
                        Stepper(
                            value: $summarization.maxOutputTokens,
                            in: SummarizationSettings.minMaxOutputTokens...SummarizationSettings.maxMaxOutputTokens,
                            step: SummarizationSettings.maxOutputTokensStep
                        ) {
                            Text("\(summarization.maxOutputTokens.formatted()) tokens")
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var advancedForm: some View {
        Form {
            Section {
                LabeledContent("Summarization log") {
                    Button("Show in Finder") { revealLogs() }
                }
            } header: {
                Text("Troubleshooting")
            } footer: {
                Text("One line per summarization attempt (success, skip, or failure), so you can see why a meeting was or was not summarized.")
            }

            Section {
                LabeledContent("Guided setup") {
                    Button("Run Setup Again\u{2026}") { onRunSetupAgain() }
                }
            } header: {
                Text("Setup")
            } footer: {
                Text("Re-checks Accessibility access and walks through summaries again. Your settings are kept.")
            }
        }
    }

    private var trimmedKeyInput: String {
        keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Seed the editable draft fields from the current settings. Called on
    /// appear and whenever the selected provider changes, so a provider switch
    /// that resets the model is reflected in the field.
    private func seedProviderDrafts() {
        modelDraft = summarization.modelIdentifier
        modelIsCustom = false
    }

    /// Commit the model draft, then re-seed so an ignored empty submission
    /// snaps the field back to the current model.
    private func commitModel() {
        summarization.setModel(modelDraft)
        modelDraft = summarization.modelIdentifier
    }

    /// The picker's rules live in `ModelPickerState`, so this view only reflects
    /// them and carries out the resolved action. The model the settings hold is
    /// always listed, even when the provider's list does not include it.
    private var pickerState: ModelPickerState {
        ModelPickerState(
            options: ModelCatalog.including(
                summarization.modelIdentifier,
                in: summarization.modelOptions,
                family: summarization.selectedProvider
            ),
            activeModel: summarization.modelIdentifier,
            userChoseCustom: modelIsCustom
        )
    }

    /// Whether the model field shows as free-text custom entry.
    private var showsCustomModelField: Bool { pickerState.showsCustomField }

    /// Binds the model picker. Selecting a listed model commits it immediately;
    /// selecting Custom reveals the text field without changing the model.
    private var modelSelectionBinding: Binding<String> {
        Binding(
            get: { pickerState.selectionTag },
            set: { newValue in
                switch ModelPickerState.selection(for: newValue) {
                case .revealCustomField:
                    modelIsCustom = true
                case .commit(let model):
                    modelIsCustom = false
                    summarization.setModel(model)
                    modelDraft = model
                }
            }
        )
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

    private var summaryModeHint: String {
        switch summarization.mode {
        case .off:
            return "Steno does not summarize meetings. Choose Manual or Automatic to create summaries."
        case .manual:
            return "Summarize a meeting on demand from the meeting list."
        case .automatic:
            return "Every meeting is summarized when it ends. You can also summarize any meeting from the list."
        }
    }

    /// The provider's footer: what the provider uses, then how the model field
    /// applies, since it commits on Return rather than on every keystroke.
    private var providerFooter: String {
        var lines = [providerHint]
        if summarization.selectedProvider == .bedrockRuntimeSigV4 {
            lines.append("Profiles are read from your AWS config and credentials files.")
        }
        if showsCustomModelField {
            lines.append("Press Return to apply a typed value.")
        }
        return lines.joined(separator: " ")
    }

    private var providerHint: String {
        switch summarization.selectedProvider {
        case .kiroCLI:
            return "Uses your local kiro-cli login. No key is stored."
        case .anthropicMessages:
            return "Calls the Anthropic Messages API with your API key, stored in the Keychain."
        case .openRouter:
            return "Calls OpenRouter with your API key, stored in the Keychain. Free models cost nothing but have daily limits."
        default:
            return "Signs Bedrock requests with AWS SigV4 from your AWS profile."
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
