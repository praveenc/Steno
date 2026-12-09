import SwiftUI
import AppKit

/// Presentation shared by the Settings page and the guided setup flow.
///
/// Both configure the same summarization settings, so both need the same key
/// source row, the same provider picker binding, and the same vault chooser. They
/// live here once so the two surfaces cannot describe the same state differently.

/// One line describing where the active provider key comes from, without ever
/// showing the secret itself.
struct KeySourceRow: View {
    let keySource: SummarizationSettingsModel.KeySource

    var body: some View {
        switch keySource {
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

/// Whether the chosen AWS profile signs in: a spinner while checking, the
/// account on success, a short reason on failure. Never shows a secret.
struct AWSProfileStatusRow: View {
    let status: SummarizationSettingsModel.AWSProfileStatus

    var body: some View {
        switch status {
        case .unknown:
            Text("Not checked")
                .foregroundStyle(.secondary)
        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Checking\u{2026}").foregroundStyle(.secondary)
            }
        case .verified(let account):
            Label {
                Text("Verified, account \(Text(account).font(.system(.body, design: .monospaced)))")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            .textSelection(.enabled)
        case .failed(let reason):
            Label {
                Text(reason)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .help(reason)
        }
    }
}

/// Whether Steno holds Screen Recording, which only the WebEx screen-text
/// caption reader needs. The grant keys on the code signature, so an ad-hoc
/// rebuild drops it; this row makes that visible before a meeting. It reads the
/// grant and opens System Settings, and never requests it, so showing Settings
/// causes no prompt.
struct ScreenRecordingRow: View {
    let granted: Bool
    let openSettings: () -> Void

    var body: some View {
        if granted {
            Label("Granted", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            VStack(alignment: .trailing, spacing: 4) {
                HStack {
                    Label("Not granted", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Button("Open System Settings", action: openSettings)
                }
                Text(PermissionText.screenRecordingStaleHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    static func openSystemSettings() {
        let path = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        if let url = URL(string: path) { NSWorkspace.shared.open(url) }
    }
}

/// The most recent Keychain failure, shown under the key row so a save or
/// remove that did not take is never silent. Renders nothing when there is none.
struct KeyErrorRow: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension SummarizationSettingsModel {
    /// Binds a provider picker to the model's selectable providers (Amazon
    /// Bedrock, Anthropic, Kiro CLI). Setting a value switches the whole provider
    /// configuration and persists it.
    var providerBinding: Binding<ProviderFamily> {
        Binding(
            get: { self.selectedProvider },
            set: { self.selectProvider($0) }
        )
    }

    /// Binds the AWS profile picker. Choosing a profile persists it.
    var awsProfileBinding: Binding<String> {
        Binding(
            get: { self.awsProfileName },
            set: { self.setAWSProfile($0) }
        )
    }

    /// Ask for a notes vault folder and store the choice. A cancelled panel
    /// leaves the current destination untouched.
    func chooseNotesVault() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.message = "Choose an Obsidian vault (or any folder) for your notes."
        if panel.runModal() == .OK, let url = panel.url {
            setNotesVault(url.path)
        }
    }
}
