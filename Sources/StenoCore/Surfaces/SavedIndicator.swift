import SwiftUI
import Observation

/// Confirms a setting was saved: shows for `hold` seconds after the last
/// change. Settings save the moment they change, with no Save button, so this
/// is the only sign in the window that a change took.
@MainActor
@Observable
final class SavedIndicator {
    static let hold: TimeInterval = 2
    private(set) var lastChange: Date?

    func noteChange(at date: Date) { lastChange = date }

    /// Compared as instants, not as an elapsed difference: `(t + 2) - t` can
    /// round below 2, which would hold the mark one tick too long.
    func isShowing(at now: Date) -> Bool {
        guard let lastChange else { return false }
        return now >= lastChange && now < lastChange.addingTimeInterval(Self.hold)
    }
}

/// "Saved" with a check, beside a Settings section header, for two seconds
/// after a change. Fades in and out; Reduce Motion shows and hides it at once.
struct SavedBadge: View {
    let indicator: SavedIndicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let showing = indicator.isShowing(at: context.date)
            Label("Saved", systemImage: "checkmark.circle.fill")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .opacity(showing ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: showing)
                .accessibilityHidden(!showing)
        }
    }
}
