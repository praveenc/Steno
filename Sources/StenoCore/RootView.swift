import SwiftUI

/// The app shell: a sidebar listing the three surfaces plus the detail pane
/// for the current selection. Record is selected on launch.
public struct RootView: View {
    @State private var selection: Surface? = .record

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
    }

    @ViewBuilder
    private func detail(for surface: Surface) -> some View {
        switch surface {
        case .record: RecordView()
        case .notes: NotesView()
        case .settings: SettingsView()
        }
    }
}
