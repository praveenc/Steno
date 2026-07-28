import Foundation

/// Identifiers for the app's windows, shared so the scene declaration and the
/// menu bar's reopen action refer to the same single window.
public enum StenoWindow {
    public static let main = "steno.main"
}

/// The primary navigation surfaces of the app.
///
/// This enum is the single source of truth for the surface set. The
/// `app-shell` spec requires exactly these two, in this order. Capture status is
/// no longer a surface: it lives in the always-visible sidebar indicator.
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

    var systemImage: String {
        switch self {
        case .notes: "note.text"
        case .settings: "gearshape"
        }
    }
}
