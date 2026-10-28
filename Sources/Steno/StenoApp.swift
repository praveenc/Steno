import SwiftUI
import StenoCore

/// Steno launches as a single-process macOS app with one main window, a
/// Settings window, and a menu bar item. All UI lives in StenoCore so it can be
/// tested without this entry point.
///
/// The app owns the long-lived `AppModel` so every scene shares one instance.
@main
struct StenoApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("Steno", id: StenoWindow.main) {
            RootView(model: model)
                .tint(.stenoBrand)
                .frame(minWidth: 760, minHeight: 520)
        }
        .defaultSize(width: 1000, height: 720)
        .commands {
            SidebarCommands()
        }

        // The standard Settings window: the app menu's Settings item and
        // Command-comma open it, with or without the main window on screen.
        Settings {
            SettingsWindow(model: model)
                .tint(.stenoBrand)
        }

        // An always-present menu bar item: the icon reflects the capture state
        // and the popover carries the live status and quick actions. Additive to
        // the dock icon and main window, not a replacement.
        MenuBarExtra("Steno", systemImage: model.menuBarSymbol) {
            MenuBarView(model: model)
                .tint(.stenoBrand)
        }
        .menuBarExtraStyle(.window)
    }
}
