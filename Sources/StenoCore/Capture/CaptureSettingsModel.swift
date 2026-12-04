import Foundation
import Observation

/// Backs the Capture settings section. Owns loading and persisting
/// `CaptureSettings` and notifies observers when the grace window or the
/// watch-on-launch toggle changes, so the running capture engine can react
/// without a relaunch. Kept separate from the view so it is unit testable with a
/// temporary settings file.
@MainActor
@Observable
final class CaptureSettingsModel {
    private(set) var settings: CaptureSettings
    private let settingsURL: URL?

    /// Called when the grace window changes, so the capture engine can update the
    /// live session coordinator without a relaunch. The app wires this on launch.
    @ObservationIgnored var onGraceWindowChange: ((TimeInterval) -> Void)?

    /// Called after a change the user made is saved, with the time, so the
    /// Settings page can confirm it. Not called for the write-back at load.
    @ObservationIgnored var onSaved: ((Date) -> Void)?

    /// Called when the watch-on-launch toggle changes, so the app can start or
    /// stop watching live. The app wires this on launch.
    @ObservationIgnored var onStartWatchingChange: ((Bool) -> Void)?

    init(settingsURL: URL? = try? CaptureSettings.defaultURL()) {
        self.settingsURL = settingsURL
        if let url = settingsURL {
            self.settings = CaptureSettings.load(from: url)
            // What the file says must be what Steno uses. Loading can change a
            // value (the one-time move of an old 30, clamping, rounding to a
            // step); write that back now rather than at the next change.
            if FileManager.default.fileExists(atPath: url.path),
               (try? Data(contentsOf: url)) != (try? settings.encoded()) {
                write()
            }
        } else {
            self.settings = .defaults
        }
    }

    var startWatchingOnLaunch: Bool {
        get { settings.startWatchingOnLaunch }
        set {
            guard newValue != settings.startWatchingOnLaunch else { return }
            settings.startWatchingOnLaunch = newValue
            persist()
            onStartWatchingChange?(newValue)
        }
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

    /// Save a change the user made, and say so.
    private func persist() {
        write()
        onSaved?(Date())
    }

    private func write() {
        guard let url = settingsURL else { return }
        try? settings.save(to: url)
    }
}
