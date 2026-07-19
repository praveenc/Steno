import Foundation

/// Persisted first-run state: whether the user has completed the guided setup
/// flow. Kept in its own small file, following the same lenient-decode and
/// defaults contract as `CaptureSettings`, so a missing or partial file loads
/// with a safe default (setup not yet completed).
struct OnboardingState: Codable, Sendable, Equatable {
    var setupCompleted: Bool

    init(setupCompleted: Bool) {
        self.setupCompleted = setupCompleted
    }

    /// A fresh install has not completed setup.
    static var defaults: OnboardingState {
        OnboardingState(setupCompleted: false)
    }

    enum CodingKeys: String, CodingKey {
        case setupCompleted
    }

    // Decode leniently against defaults so an older or partial file still loads.
    init(from decoder: Decoder) throws {
        let d = OnboardingState.defaults
        let c = try decoder.container(keyedBy: CodingKeys.self)
        setupCompleted = (try? c.decode(Bool.self, forKey: .setupCompleted)) ?? d.setupCompleted
    }

    /// Default settings file location, next to the other Steno settings files.
    static func defaultURL(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return base
            .appendingPathComponent("Steno", isDirectory: true)
            .appendingPathComponent("onboarding.json")
    }

    /// Load state from `url`, or return defaults when the file is missing or
    /// unreadable. Never throws for a missing file: defaults are the contract.
    static func load(from url: URL, fileManager: FileManager = .default) -> OnboardingState {
        guard let data = try? Data(contentsOf: url) else { return .defaults }
        guard let decoded = try? JSONDecoder().decode(OnboardingState.self, from: data) else {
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
