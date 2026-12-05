import Foundation
import Testing
@testable import StenoCore

/// A unique, empty temporary directory for a single test.
private func captureTempDir() -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("StenoCaptureTests-\(UUID().uuidString)", isDirectory: true)
}

/// An authorizer whose trust can flip between checks, for late-grant tests.
final class ToggleAuthorizer: AccessibilityAuthorizing, @unchecked Sendable {
    var trusted: Bool
    init(trusted: Bool) { self.trusted = trusted }
    var isTrusted: Bool { trusted }
    func requestPrompt() {}
    func openSettings() {}
}

@Suite("Capture settings")
struct CaptureSettingsTests {
    @Test("Clamps the grace window into the allowed range")
    func clampsGrace() {
        #expect(CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 5).graceWindowSeconds == 15)
        #expect(CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 500).graceWindowSeconds == 180)
        #expect(CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 75).graceWindowSeconds == 75)
    }

    @Test("Defaults are watch-on-launch with a 15 second grace window")
    func defaults() {
        #expect(CaptureSettings.defaults.startWatchingOnLaunch == true)
        #expect(CaptureSettings.defaults.graceWindowSeconds == 15)
    }

    @Test("Round trips through save and load")
    func roundTrip() throws {
        let dir = captureTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("capture-settings.json")
        let saved = CaptureSettings(startWatchingOnLaunch: false, graceWindowSeconds: 90)
        try saved.save(to: url)
        let loaded = CaptureSettings.load(from: url)
        #expect(loaded == saved)
        #expect(loaded.startWatchingOnLaunch == false)
        #expect(loaded.graceWindowSeconds == 90)
    }

    @Test("A missing file loads defaults")
    func missingFile() {
        let url = captureTempDir().appendingPathComponent("nope.json")
        #expect(CaptureSettings.load(from: url) == .defaults)
    }
}

@MainActor
@Suite("App model launch")
struct AppModelTests {
    /// An app model whose summarization and onboarding state live in temporary
    /// locations, so these tests never read the user's ~/.steno or Keychain.
    private func makeAppModel(engine: CaptureEngine, capture: CaptureSettingsModel) -> AppModel {
        AppModel(
            engine: engine,
            summarizer: isolatedCoordinator(),
            capture: capture,
            summarization: SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:]),
            onboarding: OnboardingModel(settingsURL: nil)
        )
    }

    private func makeEngine(trusted: Bool, source: MeetingSource = NullMeetingSource()) -> CaptureEngine {
        CaptureEngine(
            source: source,
            store: TranscriptStore(directory: captureTempDir()),
            authorizer: trusted ? AlwaysTrustedAuthorizer() : AlwaysUntrustedAuthorizer()
        )
    }

    @Test("Starts watching on launch when enabled and permitted")
    func autoStartsWhenPermitted() {
        let source = SwitchableMeetingSource()
        let engine = makeEngine(trusted: true, source: source)
        let capture = CaptureSettingsModel(settingsURL: nil)   // defaults: on, 15
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == true)
        #expect(holdsGrace(engine, source: source, seconds: 15))
    }

    @Test("Does not watch on launch when auto-start is off")
    func noAutoStartWhenDisabled() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.startWatchingOnLaunch = false
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)
        #expect(engine.phase == .idle)
    }

    @Test("Stays in needs-permission at launch when not trusted")
    func gatedByPermission() {
        let engine = makeEngine(trusted: false)
        let capture = CaptureSettingsModel(settingsURL: nil)   // auto-start on
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)
        #expect(engine.phase == .needsPermission)
    }

    @Test("A grace window change after launch applies to the live engine")
    func liveGraceChange() {
        let source = SwitchableMeetingSource()
        let engine = makeEngine(trusted: true, source: source)
        let capture = CaptureSettingsModel(settingsURL: nil)   // grace 15
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(holdsGrace(engine, source: source, seconds: 15))
        capture.graceWindowSeconds = 120
        #expect(holdsGrace(engine, source: source, seconds: 120))
    }

    @Test("Start is idempotent")
    func startIdempotent() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == true)
    }

    @Test("A late permission grant resumes watching")
    func resumesWatchingAfterLateGrant() {
        let auth = ToggleAuthorizer(trusted: false)
        let engine = CaptureEngine(
            source: NullMeetingSource(),
            store: TranscriptStore(directory: captureTempDir()),
            authorizer: auth
        )
        let capture = CaptureSettingsModel(settingsURL: nil)   // watch on launch
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)
        #expect(engine.phase == .needsPermission)

        auth.trusted = true
        model.refreshAndResume()
        #expect(engine.isPolling == true)
        #expect(engine.phase == .idle)
    }

    @Test("Turning off start-on-launch stops watching")
    func togglingOffStopsWatching() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == true)

        capture.startWatchingOnLaunch = false
        #expect(engine.isPolling == false)
    }

    @Test("Turning on start-on-launch resumes watching")
    func togglingOnResumesWatching() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.startWatchingOnLaunch = false
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)

        capture.startWatchingOnLaunch = true
        #expect(engine.isPolling == true)
    }
}

@MainActor
@Suite("App model and the Notes list")
struct AppModelNotesListTests {
    /// 2026-12-02 10:31: a Slack huddle started a session, captured no lines,
    /// and ended. The engine removed its empty transcript, but the Notes list
    /// had scanned the file while recording and kept an "Untitled meeting" row
    /// for a file that no longer existed.
    @Test("A session that ends with no lines leaves no row in the Notes list")
    func emptySessionLeavesNoRow() async {
        let dir = captureTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let empty = MeetingObservation(platform: .slack, meetingId: "", rawTitle: "Huddle: Saba", captions: [])
        let engine = CaptureEngine(
            source: FakeMeetingSource([empty, empty, nil, nil]),
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            graceWindow: 30
        )
        let model = AppModel(
            engine: engine,
            summarizer: isolatedCoordinator(),
            capture: CaptureSettingsModel(settingsURL: nil),
            summarization: SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:]),
            onboarding: OnboardingModel(settingsURL: nil)
        )
        // Wire the app model (the saved-transcript hand-off) without its poll
        // loop: launch auto-start is off, so the test drives every tick.
        model.capture.startWatchingOnLaunch = false
        model.start()
        let t0 = Date(timeIntervalSinceReferenceDate: 9_000_000)
        engine.tick(now: t0)
        engine.tick(now: t0.addingTimeInterval(1.5))
        await model.notes.refresh()   // the list scans while the huddle is live
        #expect(model.notes.entries.count == 1)
        engine.tick(now: t0.addingTimeInterval(3))     // gone: grace starts
        engine.tick(now: t0.addingTimeInterval(200))   // past the grace window: ends
        #expect(engine.activeSession == nil)
        await model.discardRefresh?.value
        #expect(model.notes.entries.isEmpty)
    }
}

// 2026-12-04: the Settings stepper stopped at 30 seconds (the floor), so the
// wait after a meeting could not go below it. The wait is now 15 to 180
// seconds in 15 second steps, defaulting to 15.
@Suite("Grace window range (properties)")
struct GraceWindowRangeTests {
    @Test("The default wait is 15 seconds, and the floor is 15")
    func defaultAndFloor() {
        #expect(CaptureSettings.defaults.graceWindowSeconds == 15)
        #expect(CaptureSettings.minGraceSeconds == 15)
        #expect(CaptureSettings.graceStepSeconds == 15)
        #expect(SessionCoordinator().graceWindow == 15)
    }

    @Test("Any stored value clamps into 15 to 180 and lands on a 15 second step")
    func clampsToStep() {
        var rng = SplitMix64(seed: 42)
        for _ in 0..<2000 {
            let raw = Int.random(in: -100...1000, using: &rng)
            let v = CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: raw).graceWindowSeconds
            #expect((15...180).contains(v), "\(raw) -> \(v)")
            #expect(v % 15 == 0, "\(raw) -> \(v)")
            if (15...180).contains(raw), raw % 15 == 0 { #expect(v == raw) }
        }
    }

    @MainActor
    @Test("Stepping down from any value reaches 15 and stays there")
    func stepsDown() {
        for start in stride(from: 15, through: 180, by: 15) {
            let model = CaptureSettingsModel(settingsURL: nil)
            model.graceWindowSeconds = start
            for _ in 0..<20 { model.graceWindowSeconds -= CaptureSettings.graceStepSeconds }
            #expect(model.graceWindowSeconds == 15, "from \(start)")
        }
    }
}

// The old floor was 30, so a stored 30 most likely means "as short as it would
// go". A settings file without a version moves that one value to the new
// floor, once; any other stored value, and any versioned file, is kept.
@Suite("Grace window migration")
struct GraceWindowMigrationTests {
    private func load(_ json: String) throws -> CaptureSettings {
        try JSONDecoder().decode(CaptureSettings.self, from: Data(json.utf8))
    }

    @Test("An unversioned 30 becomes 15; other values are kept")
    func migratesOldFloor() throws {
        #expect(try load(#"{"graceWindowSeconds":30,"startWatchingOnLaunch":true}"#).graceWindowSeconds == 15)
        for v in [45, 60, 90, 180] {
            #expect(try load(#"{"graceWindowSeconds":\#(v),"startWatchingOnLaunch":true}"#).graceWindowSeconds == v)
        }
    }

    @Test("A saved file is versioned, so a chosen 30 stays 30")
    func versionedKeeps30() throws {
        let saved = CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 30)
        let data = try JSONEncoder().encode(saved)
        #expect(String(decoding: data, as: UTF8.self).contains("\"version\""))
        #expect(try JSONDecoder().decode(CaptureSettings.self, from: data).graceWindowSeconds == 30)
    }
}

// 2026-12-04: after the one-time move of a stored 30 to 15, Settings showed
// and used 15 while ~/.steno/capture-settings.json still said 30, because the
// file was only written on a change. What a settings file says must be what
// Steno uses: loading a file that decodes to anything else rewrites it.
@MainActor
@Suite("Capture settings file matches the app (properties)")
struct CaptureSettingsFileSyncTests {
    private func tempFile() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("StenoSettingsSync-\(UUID().uuidString)")
            .appendingPathComponent("capture-settings.json")
    }

    private func write(_ json: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: url)
    }

    @Test("After launch the file decodes to exactly what the app uses")
    func fileMatchesAfterLoad() throws {
        var rng = SplitMix64(seed: 7)
        for _ in 0..<300 {
            let url = tempFile()
            defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            // Old and odd files: unversioned or versioned, any wait, a missing key.
            let seconds = Int.random(in: -30...400, using: &rng)
            var fields = [#""graceWindowSeconds":\#(seconds)"#]
            if Bool.random(using: &rng) { fields.append(#""startWatchingOnLaunch":\#(Bool.random(using: &rng))"#) }
            if Bool.random(using: &rng) { fields.append(#""version":2"#) }
            try write("{" + fields.shuffled(using: &rng).joined(separator: ",") + "}", to: url)

            let model = CaptureSettingsModel(settingsURL: url)
            let onDisk = CaptureSettings.load(from: url)
            #expect(onDisk == model.settings, "file \(fields)")
            #expect(model.graceWindowSeconds == onDisk.graceWindowSeconds, "file \(fields)")
        }
    }

    @Test("The 2026-12-04 file: 30, unversioned, becomes 15 on disk")
    func ownersFile() throws {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try write(#"{"graceWindowSeconds":30,"startWatchingOnLaunch":true}"#, to: url)
        let model = CaptureSettingsModel(settingsURL: url)
        #expect(model.graceWindowSeconds == 15)
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.contains(#""graceWindowSeconds" : 15"#))
        #expect(text.contains(#""version" : 2"#))
    }

    @Test("A file already in sync is not rewritten")
    func inSyncUntouched() throws {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 45).save(to: url)
        let before = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        Thread.sleep(forTimeInterval: 1.1)
        _ = CaptureSettingsModel(settingsURL: url)
        let after = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        #expect(before == after)
    }

    @Test("A missing file stays missing until the user changes a setting")
    func missingStaysMissing() {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let model = CaptureSettingsModel(settingsURL: url)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        model.graceWindowSeconds = 30
        #expect(CaptureSettings.load(from: url).graceWindowSeconds == 30)
    }
}
