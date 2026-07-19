import SwiftUI

/// The app shell: a sidebar listing the surfaces plus the detail pane for the
/// current selection, with an always-visible capture status indicator pinned to
/// the bottom of the sidebar. Notes is selected on launch.
///
/// The shell owns the app-wide `AppModel` so capture keeps running no matter
/// which surface is shown. The engine's saved-transcript signal is wired to the
/// summarizer here, at the always-mounted shell, rather than in a surface view
/// that unmounts when the user switches surfaces. The capture lifecycle triggers
/// (launch start and resume on activation) live in the always-mounted status
/// indicator.
public struct RootView: View {
    @State private var selection: Surface? = .notes
    @State private var model = AppModel()

    public init() {}

    public var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(Surface.allCases) { surface in
                    Label(surface.title, systemImage: surface.systemImage)
                        .tag(surface)
                }
            }
            .navigationTitle("Steno")
            .safeAreaInset(edge: .bottom) {
                CaptureStatusPill(model: model)
            }
        } detail: {
            detail(for: selection ?? .notes)
        }
        .onChange(of: model.engine.activeSession) { _, session in
            model.noteActiveSession(session)
        }
        .onChange(of: model.engine.lastSavedURL) { _, url in
            model.handleTranscriptSaved(url)
        }
        .task { await model.backfill() }
    }

    @ViewBuilder
    private func detail(for surface: Surface) -> some View {
        switch surface {
        case .notes: NotesView()
        case .settings: SettingsView(capture: model.capture)
        }
    }
}
