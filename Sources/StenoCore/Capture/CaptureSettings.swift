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
    /// finished meeting waits before its transcript finalizes. Values sit on the
    /// settings stepper's 15 second steps.
    static let minGraceSeconds = 15
    static let maxGraceSeconds = 180
    static let graceStepSeconds = 15

    init(startWatchingOnLaunch: Bool, graceWindowSeconds: Int) {
        self.startWatchingOnLaunch = startWatchingOnLaunch
        self.graceWindowSeconds = CaptureSettings.clampGrace(graceWindowSeconds)
    }

    /// Watch on launch, with a 15 second grace window.
    static var defaults: CaptureSettings {
        CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 15)
    }

    /// Into range, rounded to the nearest step (a stored 75 from an older
    /// build stays 75; 70 becomes 75), so the stepper always moves in steps.
    static func clampGrace(_ value: Int) -> Int {
        let stepped = Int((Double(value) / Double(graceStepSeconds)).rounded()) * graceStepSeconds
        return min(max(stepped, minGraceSeconds), maxGraceSeconds)
    }

    enum CodingKeys: String, CodingKey {
        case version, startWatchingOnLaunch, graceWindowSeconds
    }

    /// Settings file format. Version 2 (2026-12-04) lowered the grace floor
    /// from 30 to 15 seconds; files written before carry no version.
    static let currentVersion = 2

    // Decode leniently against defaults so a partial or older settings file still
    // loads with every field populated, and clamp the grace window into range.
    init(from decoder: Decoder) throws {
        let d = CaptureSettings.defaults
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startWatchingOnLaunch = (try? c.decode(Bool.self, forKey: .startWatchingOnLaunch)) ?? d.startWatchingOnLaunch
        var seconds = (try? c.decode(Int.self, forKey: .graceWindowSeconds)) ?? d.graceWindowSeconds
        // An unversioned 30 was the old floor, "as short as it went": move it
        // to the new floor. The next save writes a version, so this runs once.
        if (try? c.decode(Int.self, forKey: .version)) == nil, seconds == 30 {
            seconds = Self.minGraceSeconds
        }
        graceWindowSeconds = CaptureSettings.clampGrace(seconds)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Self.currentVersion, forKey: .version)
        try c.encode(startWatchingOnLaunch, forKey: .startWatchingOnLaunch)
        try c.encode(graceWindowSeconds, forKey: .graceWindowSeconds)
    }

    /// Default settings file location, next to the summarization settings file.
    static func defaultURL(fileManager: FileManager = .default) throws -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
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
        try encoded().write(to: url, options: .atomic)
    }

    /// The file's exact bytes for these settings.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
