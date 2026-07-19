import Foundation
import Observation

/// Backs the Capture settings section. Owns loading and persisting
/// `CaptureSettings` and notifies an observer when the grace window changes so
/// the running capture engine can apply it live. Kept separate from the view so
/// it is unit testable with a temporary settings file.
@MainActor
@Observable
final class CaptureSettingsModel {
    private(set) var settings: CaptureSettings
    private let settingsURL: URL?

    /// Called when the grace window changes, so the capture engine can update the
    /// live session coordinator without a relaunch. The app wires this on launch.
    @ObservationIgnored var onGraceWindowChange: ((TimeInterval) -> Void)?

    init(settingsURL: URL? = try? CaptureSettings.defaultURL()) {
        self.settingsURL = settingsURL
        if let url = settingsURL {
            self.settings = CaptureSettings.load(from: url)
        } else {
            self.settings = .defaults
        }
    }

    var startWatchingOnLaunch: Bool {
        get { settings.startWatchingOnLaunch }
        set { settings.startWatchingOnLaunch = newValue; persist() }
    }

    var graceWindowSeconds: Int {
        get { settings.graceWindowSeconds }
        set {
            let clamped = CaptureSettings.clampGrace(newValue)
            guard clamped != settings.graceWindowSeconds else { return }
            settings.graceWindowSeconds = clamped
            persist()
            onGraceWindowChange?(TimeInterval(clamped))
        }
    }

    private func persist() {
        guard let url = settingsURL else { return }
        try? settings.save(to: url)
    }
}
