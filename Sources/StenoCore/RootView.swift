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
/// indicator. On a fresh install the guided setup flow is presented as a sheet
/// over the window; the window (with Notes selected) still opens behind it.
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
        .onChange(of: model.summarizer.status) { _, status in
            // A background summary finished: refresh the Notes list so the new
            // summary appears without the user pressing Refresh.
            if case .done = status { model.notes.refresh() }
        }
        .task { await model.backfill() }
        .sheet(isPresented: onboardingPresented) {
            OnboardingView(model: model)
        }
    }

    /// Drives the setup sheet from the onboarding model. Extracted so the shell
    /// stays declarative and the presentation state has one owner.
    private var onboardingPresented: Binding<Bool> {
        Binding(
            get: { model.onboarding.isPresented },
            set: { model.onboarding.isPresented = $0 }
        )
    }

    @ViewBuilder
    private func detail(for surface: Surface) -> some View {
        switch surface {
        case .notes: NotesView(model: model.notes, settings: model.summarization)
        case .settings:
            SettingsView(
                summarization: model.summarization,
                capture: model.capture,
                onRunSetupAgain: { model.runSetupAgain() }
            )
        }
    }
}
