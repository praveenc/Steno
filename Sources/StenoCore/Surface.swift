import Foundation

/// The primary navigation surfaces of the app.
///
/// This enum is the single source of truth for the surface set. The
/// `app-shell` spec requires exactly these two, in this order. Capture status is
/// no longer a surface: it lives in the always-visible sidebar indicator.
enum Surface: String, CaseIterable, Identifiable, Hashable {
    case notes
    case settings

    var id: String { rawValue }

    var title: String {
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
