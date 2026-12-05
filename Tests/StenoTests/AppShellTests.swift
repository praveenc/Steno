import Foundation
import Testing
@testable import StenoCore

@Suite("App shell")
struct AppShellTests {
    @Test("Exactly two pages, in the defined order, each with a title")
    func surfaceSet() {
        #expect(Surface.allCases == [.notes, .settings])
        for surface in Surface.allCases {
            #expect(!surface.title.isEmpty)
        }
    }

    @Test("The Library sidebar lists every meeting first, then this week and this month")
    func librarySet() {
        #expect(NoteTimeWindow.libraryOrder == [.all, .thisWeek, .thisMonth])
        #expect(Set(NoteTimeWindow.libraryOrder) == Set(NoteTimeWindow.allCases))
        for window in NoteTimeWindow.libraryOrder {
            #expect(!window.libraryTitle.isEmpty)
            #expect(!window.systemImage.isEmpty)
        }
    }

    @Test("Settings categories have stable order, labels, and symbols")
    func settingsCategories() {
        #expect(SettingsCategory.allCases == [.general, .provider, .advanced])
        for category in SettingsCategory.allCases {
            #expect(!category.title.isEmpty)
            #expect(!category.systemImage.isEmpty)
        }
    }
}

@Suite("Capture pill state")
struct CapturePillTests {
    @Test("Needs permission maps to the grant state")
    func needsPermission() {
        #expect(
            CapturePillState.derive(phase: .needsPermission, isPolling: false, session: nil)
                == .needsPermission
        )
    }

    @Test("Idle while polling is watching")
    func watchingWhilePolling() {
        #expect(
            CapturePillState.derive(phase: .idle, isPolling: true, session: nil) == .watching
        )
    }

    @Test("Idle while not polling is not watching")
    func notWatchingWhileIdle() {
        #expect(
            CapturePillState.derive(phase: .idle, isPolling: false, session: nil) == .notWatching
        )
    }

    @Test("Capturing with a session is recording with its title and start")
    func recordingWithSession() {
        let start = Date(timeIntervalSince1970: 0)
        let session = CaptureSession(
            platform: .zoom,
            meetingId: "m1",
            title: "Weekly sync",
            startedAt: start
        )
        #expect(
            CapturePillState.derive(phase: .capturing, isPolling: true, session: session)
                == .recording(title: "Weekly sync", startedAt: start)
        )
    }

    @Test("Capturing without a session falls back to watching")
    func capturingWithoutSession() {
        #expect(
            CapturePillState.derive(phase: .capturing, isPolling: true, session: nil) == .watching
        )
    }

    @Test("Each state supplies a non-empty label, help text, and symbol")
    func accessibleStatePresentation() {
        let start = Date(timeIntervalSince1970: 0)
        let states: [CapturePillState] = [
            .needsPermission,
            .notWatching,
            .watching,
            .recording(title: "Weekly sync", startedAt: start),
            .noCaptions(title: "Weekly sync", platform: "Zoom")
        ]
        for state in states {
            #expect(!state.label.isEmpty)
            #expect(!state.helpText.isEmpty)
            #expect(!state.systemImage.isEmpty)
        }
    }

    // 2026-12-04: this test skipped the no-captions state, so its menu bar
    // glyph could go empty or collide with another state's unnoticed.
    // CapturePillState has associated values, so it lists one sample per case.
    @Test("Each state maps to a non-empty menu bar symbol, distinct across states")
    func menuBarSymbols() {
        let start = Date(timeIntervalSince1970: 0)
        let symbols = [
            CapturePillState.needsPermission.menuBarSymbol,
            CapturePillState.notWatching.menuBarSymbol,
            CapturePillState.watching.menuBarSymbol,
            CapturePillState.recording(title: "m", startedAt: start).menuBarSymbol,
            CapturePillState.noCaptions(title: "m", platform: "Zoom").menuBarSymbol
        ]
        for symbol in symbols { #expect(!symbol.isEmpty) }
        // Distinct glyphs so the state reads at a glance in the menu bar.
        #expect(Set(symbols).count == symbols.count)
    }

    // 2026-12-04: the menu bar offered Stop Recording only while recording, so
    // a live meeting with no captions yet could be stopped from the capture
    // popover but not from the menu bar. Both now show Stop from `offersStop`;
    // it must hold exactly while a session is live, which is when the popover
    // shows its capturing section.
    @Test("Stop is offered exactly while a session is live, in every derived state")
    func stopOfferedWhileLive() {
        let phases: [CaptureEngine.Phase] = [.needsPermission, .idle, .capturing]
        for seed in UInt64(1)...200 {
            var rng = SplitMix64(seed: seed)
            let phase = phases.randomElement(using: &rng)!
            let session = Bool.random(using: &rng) ? CaptureSession(
                platform: MeetingPlatform.allCases.randomElement(using: &rng)!,
                meetingId: "m", title: "Weekly sync",
                startedAt: Date(timeIntervalSince1970: Double(Int.random(in: 0...1_000_000, using: &rng)))
            ) : nil
            let state = CapturePillState.derive(phase: phase, isPolling: Bool.random(using: &rng),
                                                session: session, captionsMissing: Bool.random(using: &rng))
            let live = phase == .capturing && session != nil
            #expect(state.offersStop == live, "seed \(seed): \(state)")
        }
    }
}


@MainActor
@Suite("App model wiring")
struct AppModelWiringTests {
    /// An app model over temporary directories and no Keychain, so these
    /// tests never read the user's ~/.steno settings or transcripts.
    private func isolatedAppModel() -> AppModel {
        AppModel(
            engine: CaptureEngine(
                source: NullMeetingSource(),
                store: TranscriptStore(directory: summTempDir()),
                authorizer: AlwaysTrustedAuthorizer()
            ),
            summarizer: isolatedCoordinator(),
            capture: CaptureSettingsModel(settingsURL: nil),
            summarization: SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:]),
            onboarding: OnboardingModel(settingsURL: nil)
        )
    }

    @Test("Notes model and the app share one summarization coordinator")
    func sharesCoordinator() {
        let model = isolatedAppModel()
        #expect(model.notes.coordinator === model.summarizer)
    }

    @Test("The window opens on Notes, and the Settings command selects Settings")
    func surfaceSelection() {
        let model = isolatedAppModel()
        #expect(model.surface == .notes)
        #expect(model.settingsCategory == .general)
        // The Command+, menu item and the sidebar gear both assign the shared model.
        model.surface = .settings
        #expect(model.surface == .settings)
    }

    @Test("Opening provider settings shows the AI Provider section in the window")
    func showProviderSettings() {
        // The provider banner's Open Settings: Settings is a page in this window,
        // so the action selects it rather than opening a Settings scene.
        let model = isolatedAppModel()
        model.showProviderSettings()
        #expect(model.surface == .settings)
        #expect(model.settingsCategory == .provider)
    }
}
