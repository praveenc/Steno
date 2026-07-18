import Foundation

/// The primary navigation surfaces of the app.
///
/// This enum is the single source of truth for the surface set. The
/// `app-shell` spec requires exactly these three, in this order.
enum Surface: String, CaseIterable, Identifiable, Hashable {
    case record
    case notes
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .record: "Record"
        case .notes: "Notes"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .record: "record.circle"
        case .notes: "note.text"
        case .settings: "gearshape"
        }
    }
}
