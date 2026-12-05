import SwiftUI
import AppKit

/// The menu bar popover: an always-present, at-a-glance capture status plus the
/// handful of actions that make sense away from the main window. It reuses the
/// shared `AppModel` and the same derived `CapturePillState` the toolbar capsule
/// uses, so the menu bar is another presentation, not a parallel implementation.
///
/// It offers no manual capture start; the engine watches on its own. Stop
/// Recording appears while a session is live, with or without captions, from
/// the same `offersStop` the capture popover uses. Opening the main
/// window or Settings (a page in that window) brings the window to the front
/// through a small AppKit activation helper, because the panel can be used while
/// another app is in front or with no Steno window open.
public struct MenuBarView: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    public init(model: AppModel) {
        self.model = model
    }

    private var engine: CaptureEngine { model.engine }

    private var state: CapturePillState { model.captureState }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            Divider()
            actions
        }
        .padding(12)
        .frame(width: 280)
    }

    // MARK: - Header

    /// One status card: the state symbol, then the meeting title over its timer
    /// while recording, or the state over a short caption. The menu bar icon
    /// already identifies the app, so the card carries no brand mark.
    private var header: some View {
        HStack(spacing: 10) {
            StatusGlyph(state: state)
            CaptureStatusFace(state: state, allowsWrapping: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(alignment: .leading, spacing: 2) {
            if engine.phase == .needsPermission {
                MenuBarButton("Grant Accessibility Access\u{2026}", systemImage: "lock.shield") {
                    NSApplication.shared.activate()
                    engine.requestPermission()
                }
            }
            if state.offersStop {
                MenuBarButton("Stop Recording", systemImage: "stop.circle") {
                    engine.finishCurrentSession()
                }
            }
            MenuBarButton("Open Steno", systemImage: "macwindow") {
                openMainWindow()
            }
            MenuBarButton("Summarize Last Transcript", systemImage: "sparkles") {
                model.summarizeLastTranscript()
            }
            .disabled(engine.lastSaved == nil || model.summarization.summariesOff)
            .help(model.summarization.summariesOff ? SummarizationSettingsModel.offHelp : "Summarize the last transcript")
            MenuBarButton("Show Transcripts Folder", systemImage: "folder") {
                revealTranscriptsFolder()
            }
            Divider().padding(.vertical, 4)
            MenuBarButton("Settings\u{2026}", systemImage: "gearshape") {
                model.surface = .settings
                openMainWindow()
            }
            MenuBarButton("Quit Steno", systemImage: "power") {
                NSApplication.shared.terminate(nil)
            }
        }
    }

    private func openMainWindow() {
        WindowActivation.openMainWindow(using: openWindow)
    }

    private func revealTranscriptsFolder() {
        let dir = engine.transcriptsDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }
}

/// The application menu's Settings item (Command-comma).
///
/// A `View` rather than a bare `Button` in the app's `commands` block, because
/// `@Environment` is unavailable in an `App` struct and this needs `openWindow`:
/// the menu bar item keeps Steno running after the main window is closed, so the
/// command must be able to bring the window back rather than only selecting a
/// page in a window that is not on screen.
public struct SettingsCommandButton: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        Button("Settings\u{2026}") {
            model.surface = .settings
            WindowActivation.openMainWindow(using: openWindow)
        }
        .keyboardShortcut(",", modifiers: .command)
    }
}

/// A full-width, left-aligned menu row styled to read like a native menu item:
/// an icon, a label, and a hover highlight, with real press feedback.
private struct MenuBarButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 18)
                    .foregroundStyle(.secondary)
                Text(title)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hovering || focused ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(.clear))
            )
        }
        .buttonStyle(.plain)
        .focused($focused)
        .opacity(isEnabled ? 1 : 0.45)
        .onHover { hovering = $0 }
    }
}

/// Brings the app forward from outside the main window's view tree. `openWindow`
/// reopens or focuses the window; `NSApplication.activate()` then brings the app
/// to the front over other apps.
///
/// The menu bar popover and the Settings menu command both need this exact
/// pair, and both can be invoked with no window on screen (the menu bar item
/// keeps the app alive after the window is closed), so the sequence lives here
/// once rather than in each call site. An AppKit-only bring-to-front cannot substitute: it
/// cannot recreate a window the user has closed.
@MainActor
enum WindowActivation {
    /// Open or focus the single main window, then bring the app forward.
    static func openMainWindow(using openWindow: OpenWindowAction) {
        openWindow(id: StenoWindow.main)
        NSApplication.shared.activate()
    }
}
