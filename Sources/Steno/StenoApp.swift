import SwiftUI
import StenoCore

/// Steno launches as a single-process macOS app with one main window.
/// All UI lives in StenoCore so it can be tested without this entry point.
///
/// The app owns the long-lived `AppModel` so the Settings menu command (declared
/// here at the Scene level) and the shell share one instance and one surface
/// selection.
@main
struct StenoApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("Steno", id: StenoWindow.main) {
            RootView(model: model)
                .tint(Color(red: 0.486, green: 0.424, blue: 0.969))
                .frame(minWidth: 880, minHeight: 620)
        }
        .defaultSize(width: 1040, height: 760)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings\u{2026}") { model.surface = .settings }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }

        // An always-present menu bar item: the icon reflects the capture state
        // and the popover carries the live status and quick actions. Additive to
        // the dock icon and main window, not a replacement.
        MenuBarExtra("Steno", systemImage: model.menuBarSymbol) {
            MenuBarView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
