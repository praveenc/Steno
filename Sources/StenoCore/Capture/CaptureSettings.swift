import Foundation

/// Persisted capture configuration: whether Steno starts watching for meetings
/// as soon as it launches, and how long a session stays open after captions stop
/// (the leave and rejoin grace window).
///
/// Kept separate from summarization settings because this is capture behavior,
/// written to its own file so the two domains stay independent. Uses the same
/// lenient decode and defaults contract as `SummarizationSettings`.
struct CaptureSettings: Codable, Sendable, Equatable {
    var startWatchingOnLaunch: Bool
    var graceWindowSeconds: Int

    /// Bounds for the grace window, in seconds. The floor keeps a quick
    /// mid-meeting reconnect inside one transcript; the ceiling bounds how long a
    /// finished meeting waits before its transcript finalizes. The step is the
    /// stepper increment the settings UI uses.
    static let minGraceSeconds = 30
    static let maxGraceSeconds = 180
    static let graceStepSeconds = 15

    init(startWatchingOnLaunch: Bool, graceWindowSeconds: Int) {
        self.startWatchingOnLaunch = startWatchingOnLaunch
        self.graceWindowSeconds = CaptureSettings.clampGrace(graceWindowSeconds)
    }

    /// Watch on launch, with a 60 second grace window.
    static var defaults: CaptureSettings {
        CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 60)
    }

    static func clampGrace(_ value: Int) -> Int {
        min(max(value, minGraceSeconds), maxGraceSeconds)
    }

    enum CodingKeys: String, CodingKey {
        case startWatchingOnLaunch, graceWindowSeconds
    }

    // Decode leniently against defaults so a partial or older settings file still
    // loads with every field populated, and clamp the grace window into range.
    init(from decoder: Decoder) throws {
        let d = CaptureSettings.defaults
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startWatchingOnLaunch = (try? c.decode(Bool.self, forKey: .startWatchingOnLaunch)) ?? d.startWatchingOnLaunch
        let seconds = (try? c.decode(Int.self, forKey: .graceWindowSeconds)) ?? d.graceWindowSeconds
        graceWindowSeconds = CaptureSettings.clampGrace(seconds)
    }

    /// Default settings file location, next to the summarization settings file.
    static func defaultURL(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return base
            .appendingPathComponent("Steno", isDirectory: true)
            .appendingPathComponent("capture-settings.json")
    }

    /// Load settings from `url`, or return defaults when the file is missing or
    /// unreadable. Never throws for a missing file: defaults are the contract.
    static func load(from url: URL, fileManager: FileManager = .default) -> CaptureSettings {
        guard let data = try? Data(contentsOf: url) else { return .defaults }
        guard let decoded = try? JSONDecoder().decode(CaptureSettings.self, from: data) else {
            return .defaults
        }
        return decoded
    }

    func save(to url: URL, fileManager: FileManager = .default) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url)
    }
}
