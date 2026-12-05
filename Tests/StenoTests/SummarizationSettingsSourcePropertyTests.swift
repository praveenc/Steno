import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: the summarizer read the settings file 2 to 3 times per run (the
// settings closure and the notes directory closure each loaded it from disk)
// while the Settings model held the same settings in memory. Edited outside
// the app, the file and the model disagreed, and the run used the file. A
// change made mid-run could also mix values: the provider came from the
// settings read at the start and the notes directory from a later read.

@MainActor
@Suite("Summarization settings source (properties)")
struct SummarizationSettingsSourcePropertyTests {
    static let long = String(repeating: "Alice: this is a line of meeting dialogue. ", count: 20)

    final class Counter { var reads = 0 }

    /// What the provider was built from, and a hook to edit settings mid-run.
    final class Probe: @unchecked Sendable {
        var models: [String] = []
        var midRun: (@MainActor () -> Void)?
    }

    struct EditingProvider: SummarizationProvider {
        let probe: Probe
        func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
            await MainActor.run { probe.midRun?() }
            return MeetingSummary(title: "t", overview: "o")
        }
    }

    @Test("A run uses the Settings model's in-memory settings, read once per run")
    func runReadsModelOnce() async throws {
        for seed: UInt64 in 1...20 {
            var rng = SplitMix64(seed: seed)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let settingsURL = dir.appendingPathComponent("summarization-settings.json")
            let model = SummarizationSettingsModel(settingsURL: settingsURL, secrets: FakeSecrets(), environment: [:])
            model.setModel("model-\(seed)")
            model.setNotesVault(dir.appendingPathComponent("modelVault").path)

            // Edited outside the app: the file now disagrees with the model.
            var outside = model.settings
            outside.model = "file-model"
            outside.notesVaultPath = dir.appendingPathComponent("fileVault").path
            try outside.save(to: settingsURL)

            let probe = Probe()
            // What `makeDefault` wires, over a temporary settings file.
            let coordinator = SummarizationCoordinator(
                settingsProvider: { SummarizationSettings.load(from: settingsURL) },
                keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets()),
                transport: FakeTransport(json: "{}"),
                logsDirectory: { dir.appendingPathComponent("logs", isDirectory: true) },
                providerFactory: { settings, _, _ in
                    probe.models.append(settings.model)
                    return EditingProvider(probe: probe)
                }
            )
            let app = AppModel(
                engine: CaptureEngine(
                    source: NullMeetingSource(),
                    store: TranscriptStore(directory: dir.appendingPathComponent("transcripts")),
                    authorizer: AlwaysTrustedAuthorizer()
                ),
                summarizer: coordinator,
                capture: CaptureSettingsModel(settingsURL: nil),
                summarization: model,
                onboarding: OnboardingModel(settingsURL: nil)
            )
            let counter = Counter()
            let wired = coordinator.settingsProvider
            coordinator.settingsProvider = { counter.reads += 1; return wired() }

            let runs = Int.random(in: 1...4, using: &rng)
            for run in 0..<runs {
                let expected = model.settings
                // Half the runs change the vault while the provider is working.
                let late = dir.appendingPathComponent("late\(run)").path
                let editMidRun = Bool.random(using: &rng)
                probe.midRun = editMidRun ? { @MainActor in model.setNotesVault(late) } : nil
                let transcript = dir.appendingPathComponent("Zoom_m\(run)_2026-07-18_10-00-0\(run).txt")
                try Self.long.write(to: transcript, atomically: true, encoding: .utf8)

                await coordinator.summarize(url: transcript, context: .init(title: "", platform: "Zoom", date: Date()))

                guard case .done(let note, _) = coordinator.status else {
                    Issue.record("seed \(seed) run \(run) status \(coordinator.status)")
                    continue
                }
                let notesDir = SummarizationCoordinator.resolveNotesDirectory(expected).path
                #expect(note.deletingLastPathComponent().path == notesDir, "seed \(seed) run \(run) note \(note.path) want \(notesDir)")
                #expect(probe.models.last == expected.model, "seed \(seed) run \(run) model \(probe.models.last ?? "none")")
            }
            #expect(counter.reads == runs, "seed \(seed) reads \(counter.reads) runs \(runs)")
            _ = app
        }
    }
}
