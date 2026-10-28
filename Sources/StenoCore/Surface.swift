import Foundation

/// Identifiers for the app's windows, shared so the scene declaration and the
/// menu bar's reopen action refer to the same single window.
public enum StenoWindow {
    public static let main = "steno.main"
}

/// The two pages of the main window: the meeting list and Settings. Settings
/// stays in the window (opened from the sidebar's gear, Command-comma, or the
/// menu bar) so changing a setting never means juggling a second window.
public enum Surface: String, CaseIterable, Identifiable, Hashable {
    case notes
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .notes: "Notes"
        case .settings: "Settings"
        }
    }
}
