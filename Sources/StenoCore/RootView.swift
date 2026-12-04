import SwiftUI

/// The app shell: a Library sidebar of time windows over the meeting list, with
/// the capture status in the window toolbar. A footer bar under the sidebar
/// holds the Settings gear; Settings opens in the detail pane, in this window.
///
/// The shell owns the app-wide `AppModel` so capture keeps running no matter
/// which page shows. The capture lifecycle triggers (launch start and resume on
/// activation) and the refresh after a finished summary live here, on the
/// always-mounted shell, rather than in a view that could unmount. On a fresh
/// install the guided setup flow is presented as a sheet over the window; the
/// window still opens behind it.
public struct RootView: View {
    /// Injected and never replaced: the app entry point owns one `AppModel` for
    /// the process lifetime.
    let model: AppModel
    /// The selected library item, restored per window on relaunch.
    @SceneStorage("library.window") private var window: NoteTimeWindow = .all
    /// The meeting search. Owned by the shell so the field is in the toolbar on
    /// every page: typing from Settings goes straight to the matching meetings.
    @State private var searchText = ""
    @Environment(\.appearsActive) private var appearsActive

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        NavigationSplitView {
            LibrarySidebar(notes: model.notes, selection: librarySelection)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    SidebarFooter(model: model)
                }
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            switch model.surface {
            case .notes:
                NotesView(
                    app: model,
                    model: model.notes,
                    settings: model.summarization,
                    window: window,
                    searchText: searchText
                )
            case .settings:
                SettingsPage(model: model)
            }
        }
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search meetings")
        .onChange(of: searchText) { _, text in
            if !text.isEmpty { model.surface = .notes }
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

    /// The sidebar selection: the chosen library item while the list shows,
    /// nothing while Settings shows. Choosing an item returns to the list.
    private var librarySelection: Binding<NoteTimeWindow?> {
        Binding(
            get: { model.surface == .notes ? window : nil },
            set: { newValue in
                guard let newValue else { return }
                window = newValue
                model.surface = .notes
                model.notes.libraryWindowChanged()
            }
        )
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
    @Binding var selection: NoteTimeWindow?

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

/// A slim bar along the bottom of the sidebar with the Settings gear, so
/// Settings is one click away from anywhere in the window. The gear shows in the
/// tint while Settings is open; clicking it again returns to the list.
private struct SidebarFooter: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 4) {
                Button {
                    model.surface = model.surface == .settings ? .notes : .settings
                } label: {
                    Label("Settings", systemImage: "gearshape")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 15))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                // On the button, not the label: the borderless style tints its
                // label with the accent otherwise.
                .foregroundStyle(model.surface == .settings ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .help(model.surface == .settings ? "Back to meetings" : "Settings (Command-comma)")
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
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
