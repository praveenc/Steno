import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: settings save the moment they change, but nothing in the window
// said so, and Steno posts no notification for a setting (its notifications
// are for meetings). A "Saved" mark now shows by the section for two seconds
// after each change, on a clock the tests drive.
@MainActor
@Suite("Saved indicator (properties)")
struct SavedIndicatorTests {
    @Test("Shows for the hold time after the last change, then hides")
    func showsThenHides() {
        var rng = SplitMix64(seed: 5)
        for _ in 0..<300 {
            let saved = SavedIndicator()
            var lastChange: Date?
            let t0 = Date(timeIntervalSinceReferenceDate: 1_000)
            var t = t0
            for _ in 0..<Int.random(in: 1...10, using: &rng) {
                t += Double.random(in: 0...5, using: &rng)
                if Bool.random(using: &rng) { saved.noteChange(at: t); lastChange = t }
                let expected = lastChange.map { t < $0.addingTimeInterval(SavedIndicator.hold) } ?? false
                #expect(saved.isShowing(at: t) == expected)
            }
            if let last = lastChange {
                #expect(saved.isShowing(at: last + SavedIndicator.hold - 0.01))
                #expect(!saved.isShowing(at: last + SavedIndicator.hold))
            }
        }
    }

    @Test("A capture change and a summarization change both mark it")
    func modelsMarkIt() {
        let saved = SavedIndicator()
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.onSaved = { saved.noteChange(at: $0) }
        let now = Date()
        capture.graceWindowSeconds = 45
        #expect(saved.isShowing(at: now + 0.5))
        let later = SavedIndicator()
        let summarization = SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:])
        summarization.onSaved = { later.noteChange(at: $0) }
        summarization.mode = .manual
        #expect(later.isShowing(at: Date() + 0.5))
    }

    @Test("Loading settings does not show it")
    func loadIsSilent() {
        let saved = SavedIndicator()
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.onSaved = { saved.noteChange(at: $0) }
        #expect(!saved.isShowing(at: Date()))
    }
}
