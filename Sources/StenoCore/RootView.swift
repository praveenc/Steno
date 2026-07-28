import SwiftUI

/// The app shell: a sidebar listing the surfaces plus the detail pane for the
/// current selection. The capture status is presented as a header on the Notes
/// surface and, so it stays reachable from every surface, as a compact indicator
/// in the window toolbar. Notes is selected on launch.
///
/// The shell owns the app-wide `AppModel` so capture keeps running no matter
/// which surface is shown. The engine's saved-transcript signal is wired to the
/// summarizer here, at the always-mounted shell, rather than in a surface view
/// that unmounts when the user switches surfaces. The capture lifecycle triggers
/// (launch start and resume on activation) also live here, on the always-mounted
/// shell, so they fire regardless of which status presentation is on screen. On
/// a fresh install the guided setup flow is presented as a sheet over the window;
/// the window (with Notes selected) still opens behind it.
public struct RootView: View {
    @State private var model: AppModel

    /// The app entry point injects its own long-lived model so the Scene-level
    /// Settings command and the shell share one instance. Previews and tests can
    /// use the default initializer.
    public init(model: AppModel = AppModel()) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        NavigationSplitView {
            List(selection: $model.surface) {
                ForEach(Surface.allCases) { surface in
                    Label(surface.title, systemImage: surface.systemImage)
                        .tag(surface)
                }
            }
            .navigationTitle("Steno")
        } detail: {
            detail(for: model.surface)
        }
        .toolbar {
            // Notes carries the prominent status header, so the toolbar indicator
            // is only needed on the other surfaces to keep the status reachable
            // everywhere. Place it on the trailing edge, clear of Settings' tab
            // picker.
            if model.surface != .notes {
                ToolbarItem(placement: .primaryAction) {
                    CaptureToolbarIndicator(model: model)
                }
            }
        }
        .onAppear { model.start() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshAndResume()
        }
        .onChange(of: model.engine.lastSaved) { _, saved in
            model.handleTranscriptSaved(saved)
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
        case .notes: NotesView(app: model, model: model.notes, settings: model.summarization)
        case .settings:
            SettingsView(
                summarization: model.summarization,
                capture: model.capture,
                onRunSetupAgain: { model.runSetupAgain() }
            )
        }
    }
}
