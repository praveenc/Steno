import SwiftUI

/// The app shell: a sidebar listing the three surfaces plus the detail pane for
/// the current selection. Record is selected on launch.
///
/// The shell owns the app-wide `AppModel` so capture keeps running no matter
/// which surface is shown. The engine's saved-transcript signal is wired to the
/// summarizer here, at the always-mounted shell, rather than in a surface view
/// that unmounts when the user switches tabs.
public struct RootView: View {
    @State private var selection: Surface? = .record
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
        } detail: {
            detail(for: selection ?? .record)
        }
        .onAppear { model.start() }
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
        case .record: RecordView(model: model)
        case .notes: NotesView()
        case .settings: SettingsView(capture: model.capture)
        }
    }
}
