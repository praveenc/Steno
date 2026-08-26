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
    /// Injected and never replaced: the app entry point owns one `AppModel` for
    /// the process lifetime. `@Bindable` rather than `@State` because the sidebar
    /// needs a binding to `surface`, and because a `@State` box would latch the
    /// first value and ignore later ones (the passed-value-as-state hazard).
    @Bindable var model: AppModel
    @State private var settingsCategory: SettingsCategory = .general
    @Environment(\.appearsActive) private var appearsActive

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    BrandMark()
                        .frame(width: 28, height: 28)
                    Text("Steno")
                        .font(.headline)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Divider()

                if model.surface == .settings {
                    Button {
                        model.surface = .notes
                    } label: {
                        Label("Back to Notes", systemImage: "chevron.left")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .help("Back to Notes")

                    Divider()

                    Text("Settings")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                        .padding(.bottom, 4)

                    List(SettingsCategory.allCases, selection: $settingsCategory) { category in
                        Label(category.title, systemImage: category.systemImage)
                            .fontWeight(settingsCategory == category ? .semibold : .regular)
                            .tag(category)
                    }
                    .listStyle(.sidebar)
                    .accessibilityLabel("Settings categories")
                } else {
                    List(selection: $model.surface) {
                        ForEach(Surface.allCases) { surface in
                            Label(surface.title, systemImage: surface.systemImage)
                                .fontWeight(model.surface == surface ? .semibold : .regular)
                                .tag(surface)
                        }
                    }
                    .listStyle(.sidebar)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 230)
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
        // A late Accessibility grant starts watching without a relaunch. Driven by
        // `appearsActive` rather than a `didBecomeActiveNotification` publisher:
        // the SDK points at this environment value for exactly this question, and
        // it needs no Combine subscription. The shell stays mounted behind the
        // onboarding sheet, so this covers activation during setup too.
        .onChange(of: appearsActive) { _, active in
            if active { model.refreshAndResume() }
        }
        .onChange(of: model.engine.lastSaved) { _, saved in
            Task { await model.handleTranscriptSaved(saved) }
        }
        .onChange(of: model.summarizer.status) { _, status in
            // A background summary finished: refresh the Notes list so the new
            // summary appears without the user pressing Refresh. This is the one
            // refresh for every completed run, including runs the Notes surface
            // started itself.
            if case .done = status {
                Task { await model.notes.refresh() }
            }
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
                category: $settingsCategory,
                onRunSetupAgain: { model.runSetupAgain() }
            )
        }
    }
}
