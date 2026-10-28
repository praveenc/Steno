import SwiftUI
import StenoCore

/// Steno launches as a single-process macOS app with one main window and a menu
/// bar item. All UI lives in StenoCore so it can be tested without this entry
/// point.
///
/// The app owns the long-lived `AppModel` so the Settings menu command (declared
/// at the Scene level) and the window share one instance and one page selection.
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
            // Settings is a page in the main window, so the app menu's item
            // selects it (and reopens the window if it was closed).
            CommandGroup(replacing: .appSettings) {
                SettingsCommandButton(model: model)
            }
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
