import SwiftUI
import StenoCore

/// Steno launches as a single-process macOS app with one main window.
/// All UI lives in StenoCore so it can be tested without this entry point.
@main
struct StenoApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
