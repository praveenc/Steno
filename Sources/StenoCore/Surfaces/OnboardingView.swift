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
        .noInitialTextFocus()
    }

    // MARK: - Header and footer

    private var header: some View {
        HStack(spacing: 12) {
            BrandMark()
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.title3.weight(.semibold))
                StepDots(current: onboarding.step)
            }
            Spacer()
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
        VStack(alignment: .leading, spacing: 18) {
            Text("Steno quietly captures your Zoom, WebEx, and Slack meetings and turns each transcript into a short summary.")
                .fixedSize(horizontal: false, vertical: true)
            FeatureRow(
                systemImage: "dot.radiowaves.left.and.right",
                title: "Watches on its own",
                detail: "Capture starts when a meeting begins. There is nothing to press."
            )
            FeatureRow(
                systemImage: "text.append",
                title: "Summarizes each meeting",
                detail: "When it ends, or on demand from the meeting list."
            )
            FeatureRow(
                systemImage: "lock.fill",
                title: "Keeps your files on your Mac",
                detail: "Transcripts and summaries are saved as plain files."
            )
            Text("This setup grants access and picks how summaries are made. It takes about a minute.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var accessibilityStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Steno reads meeting captions through the macOS Accessibility permission. It never types or clicks for you.")
                .fixedSize(horizontal: false, vertical: true)
            if isGranted {
                StatusCard(
                    systemImage: "checkmark.circle.fill",
                    tint: .green,
                    title: "Accessibility access granted",
                    detail: "Watching is ready. You can continue."
                )
            } else {
                StatusCard(
                    systemImage: "exclamationmark.triangle.fill",
                    tint: .orange,
                    title: "Accessibility access not granted yet",
                    detail: PermissionText.onboardingNotGranted(adHoc: model.isAdHocSigned)
                )
                Button("Grant Access\u{2026}") { engine.requestPermission() }
                    .buttonStyle(.borderedProminent)
                Text("You can continue without it and grant access later.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var doneStep: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44))
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Setup complete")
                .font(.title3.weight(.semibold))
            Text("Steno is watching for meetings. When one ends, its transcript and summary appear in the meeting list.")
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("You can change any of this in Settings, or run this setup again from there.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }
}

/// The setup's position as a row of dots, the current step in the tint. Static
/// (no animated widths) so a step change moves nothing but the dot's color.
private struct StepDots: View {
    let current: OnboardingStep

    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingStep.allCases) { step in
                Circle()
                    .fill(step == current ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Setup progress")
        .accessibilityValue("Step \(current.rawValue + 1) of \(OnboardingStep.allCases.count)")
    }
}

/// A tinted symbol tile beside a title and a one-line detail.
private struct FeatureRow: View {
    let systemImage: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A state symbol with a title and detail on a lightly tinted card.
private struct StatusCard: View {
    let systemImage: String
    let tint: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// The summaries step: how summaries are produced, which provider makes them,
/// the provider key, and the model. Its own view so the `@Bindable` model is a stored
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

            VStack(alignment: .leading, spacing: 6) {
                Text("Model").font(.headline)
                ModelChoiceRows(summarization: summarization)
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
            if summarization.selectedProvider == .openRouter {
                Text("Create a key at openrouter.ai/keys. Steno starts on OpenRouter's free router, which costs nothing.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
        case .manual: "Summarize a meeting on demand from the meeting list."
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
                Button("Choose Vault\u{2026}") { summarization.chooseNotesVault() }
                    .buttonStyle(.borderedProminent)
                // A disabled button read as broken; show the active choice instead.
                if summarization.notesVaultPath == nil {
                    Label("Using Steno's folder", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                } else {
                    Button("Use Steno's Folder Instead") { summarization.setNotesVault(nil) }
                }
            }
            Text("Inside a vault, notes go in a Steno subfolder as YYYY-MM-DD Title.md with frontmatter. You can change this later in Settings.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
