import SwiftUI

/// The app shell: a Library sidebar of time windows over the meeting list, with
/// the capture status in the window toolbar. Settings is its own window (the
/// app's `Settings` scene), so the sidebar only navigates the library.
///
/// The shell owns the app-wide `AppModel` so capture keeps running no matter
/// what the list shows. The capture lifecycle triggers (launch start and resume
/// on activation) and the refresh after a finished summary live here, on the
/// always-mounted shell, rather than in a view that could unmount. On a fresh
/// install the guided setup flow is presented as a sheet over the window; the
/// window still opens behind it.
public struct RootView: View {
    /// Injected and never replaced: the app entry point owns one `AppModel` for
    /// the process lifetime.
    let model: AppModel
    /// The selected library item, restored per window on relaunch.
    @SceneStorage("library.window") private var window: NoteTimeWindow = .all
    @Environment(\.appearsActive) private var appearsActive

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        NavigationSplitView {
            LibrarySidebar(notes: model.notes, selection: $window)
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            NotesView(app: model, model: model.notes, settings: model.summarization, window: window)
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
        .onChange(of: model.summarizer.status) { _, status in
            // A background summary finished: refresh the Notes list so the new
            // summary appears without the user pressing Refresh. This is the one
            // refresh for every completed run, including runs the list started.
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
}

/// The Library sidebar: every meeting, this week, and this month, each with its
/// meeting count. These are the list's time windows, so choosing one narrows the
/// list rather than opening a different page.
private struct LibrarySidebar: View {
    let notes: NotesBrowserModel
    @Binding var selection: NoteTimeWindow

    var body: some View {
        // One reference instant per render, so the three counts agree.
        let now = Date.now
        List(selection: $selection) {
            Section("Library") {
                ForEach(NoteTimeWindow.libraryOrder) { window in
                    Label(window.libraryTitle, systemImage: window.systemImage)
                        .badge(NotesBrowserModel.filter(notes.entries, window: window, now: now).count)
                        .tag(window)
                }
            }
        }
        .listStyle(.sidebar)
    }
}

extension NoteTimeWindow {
    /// Sidebar order: the whole library first, then the narrower windows.
    static let libraryOrder: [NoteTimeWindow] = [.all, .thisWeek, .thisMonth]

    /// The sidebar and window title for this window.
    var libraryTitle: String {
        switch self {
        case .all: "All Meetings"
        case .thisWeek: "This Week"
        case .thisMonth: "This Month"
        }
    }

    var systemImage: String {
        switch self {
        case .all: "tray.full"
        case .thisWeek: "clock"
        case .thisMonth: "calendar"
        }
    }
}
