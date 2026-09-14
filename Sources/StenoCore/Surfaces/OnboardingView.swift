import SwiftUI
import AppKit

/// The guided first-run setup flow, shown as a sheet over the main window on a
/// fresh install and again on demand from Settings. It walks the user through
/// granting Accessibility and setting up summarization, reusing the same models
/// as Settings so there is one source of truth for each setting.
///
/// Nothing here owns settings state: the provider, key, and mode bind straight
/// to the shared `SummarizationSettingsModel`, and the Accessibility state reads
/// the capture engine. The flow only tracks the current step and the completion
/// marker, via `OnboardingModel`.
struct OnboardingView: View {
    let model: AppModel
    @State private var keyInput: String = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var transitionEdge: Edge = .trailing

    private var onboarding: OnboardingModel { model.onboarding }
    private var engine: CaptureEngine { model.engine }
    private var isGranted: Bool { engine.phase != .needsPermission }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                stepBody
                    .id(onboarding.step)
                    .padding(24)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .asymmetric(
                                insertion: .move(edge: transitionEdge).combined(with: .opacity),
                                removal: .move(edge: transitionEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                            )
                    )
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: onboarding.step)
            Divider()
            footer
        }
        .frame(width: 480, height: 470)
    }

    // MARK: - Header and footer

    private var header: some View {
        HStack(spacing: 12) {
            BrandMark()
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                ProgressView(
                    value: Double(onboarding.step.rawValue + 1),
                    total: Double(OnboardingStep.allCases.count)
                )
                .progressViewStyle(.linear)
                .frame(width: 150)
                .accessibilityLabel("Setup progress")
                .accessibilityValue("Step \(onboarding.step.rawValue + 1) of \(OnboardingStep.allCases.count)")
            }
            Spacer()
            Text("\(onboarding.step.rawValue + 1) of \(OnboardingStep.allCases.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private var footer: some View {
        HStack {
            if onboarding.step != .welcome {
                Button("Back") {
                    transitionEdge = .leading
                    onboarding.back()
                }
            }
            Spacer()
            if onboarding.step == .done {
                Button("Finish") { onboarding.finish() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Continue") {
                    transitionEdge = .trailing
                    onboarding.advance()
                }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private var title: String {
        switch onboarding.step {
        case .welcome: "Welcome to Steno"
        case .accessibility: "Grant Accessibility"
        case .summaries: "Set up summaries"
        case .vault: "Store notes in a vault"
        case .done: "You are all set"
        }
    }

    // MARK: - Steps

    @ViewBuilder
    private var stepBody: some View {
        switch onboarding.step {
        case .welcome: welcomeStep
        case .accessibility: accessibilityStep
        case .summaries: SummariesStep(summarization: model.summarization, keyInput: $keyInput)
        case .vault: VaultStep(summarization: model.summarization)
        case .done: doneStep
        }
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Steno quietly captures your Zoom, WebEx, and Slack meetings and turns each transcript into a short summary.")
                .fixedSize(horizontal: false, vertical: true)
            Label("Watches for meetings on its own, with no manual start", systemImage: "dot.radiowaves.left.and.right")
            Label("Summarizes each meeting when it ends, or on demand", systemImage: "text.append")
            Label("Keeps transcripts and summaries on your Mac", systemImage: "lock.fill")
            Text("This quick setup grants access and picks how summaries are made. It takes about a minute.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var accessibilityStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Steno reads meeting captions through the macOS Accessibility permission. It never types or clicks for you.")
                .fixedSize(horizontal: false, vertical: true)
            if isGranted {
                Label("Accessibility access granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Watching is ready. You can continue.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Label("Accessibility access not granted yet", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                HStack(spacing: 10) {
                    Button("Grant Access") { engine.requestPermission() }
                        .buttonStyle(.borderedProminent)
                    Button("Open System Settings") { engine.openSettings() }
                    Button("Recheck") { model.refreshAndResume() }
                }
                Text("You can continue without granting it now. Steno starts watching on its own the moment you grant access, with no relaunch.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var doneStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Setup complete", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(.green)
            Text("Steno is watching for meetings. When one ends you will find its transcript and summary in the Notes tab.")
                .fixedSize(horizontal: false, vertical: true)
            Text("You can change any of this later in Settings, or reopen this setup from there.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The summaries step: how summaries are produced, which provider makes them,
/// and the provider key. Its own view so the `@Bindable` model is a stored
/// property rather than rebuilt inside a computed property on every evaluation.
private struct SummariesStep: View {
    @Bindable var summarization: SummarizationSettingsModel
    @Binding var keyInput: String

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Summaries").font(.headline)
                Picker("Summaries", selection: $summarization.mode) {
                    ForEach(SummarizationSettingsModel.SummarizationMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text(modeHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Provider").font(.headline)
                Picker("Provider", selection: summarization.providerBinding) {
                    ForEach(ProviderFamily.selectable, id: \.self) { family in
                        Text(family.displayName).tag(family)
                    }
                }
                .labelsHidden()
                keySection
            }
        }
    }

    @ViewBuilder
    private var keySection: some View {
        if summarization.selectedProvider.usesProviderKey {
            KeySourceRow(keySource: summarization.keySource)
            SecureField("Paste a provider key", text: $keyInput)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button("Save Key") {
                    summarization.saveKey(keyInput)
                    keyInput = ""
                }
                .disabled(keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Remove Key") { summarization.removeKey() }
                    .disabled(summarization.keySource != .keychain)
            }
            KeyErrorRow(message: summarization.lastKeyError)
            Text("The key is stored in your macOS Keychain, never in a settings file.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            KeySourceRow(keySource: summarization.keySource)
            Text(noKeyHint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Shown in place of the key field for a provider that takes no key.
    private var noKeyHint: String {
        switch summarization.selectedProvider {
        case .kiroCLI: "Kiro CLI uses its existing login. No key is needed."
        default: "Amazon Bedrock signs requests with your AWS profile. No key is needed."
        }
    }

    private var modeHint: String {
        switch summarization.mode {
        case .off: "Steno does not summarize meetings. Pick Manual or Automatic to create summaries."
        case .manual: "Summarize on demand from the Notes tab."
        case .automatic: "Every meeting is summarized automatically when it ends."
        }
    }
}

/// The vault step: where notes are stored. Its own view for the same reason as
/// `SummariesStep`.
private struct VaultStep: View {
    @Bindable var summarization: SummarizationSettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Steno saves each summary as a Markdown note. Keep them in Steno's own folder, or point Steno at an Obsidian vault so your notes live beside the rest of your writing.")
                .fixedSize(horizontal: false, vertical: true)
            LabeledContent("Notes go to", value: summarization.notesDestinationDescription)
            HStack(spacing: 10) {
                Button("Choose Vault...") { summarization.chooseNotesVault() }
                    .buttonStyle(.borderedProminent)
                Button("Keep in Steno's folder") { summarization.setNotesVault(nil) }
                    .disabled(summarization.notesVaultPath == nil)
            }
            Text("Inside a vault, notes go in a Steno subfolder as YYYY-MM-DD Title.md with frontmatter. You can change this later in Settings.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
