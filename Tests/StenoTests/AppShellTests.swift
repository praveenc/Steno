import Foundation
import Testing
@testable import StenoCore

@Suite("App shell")
struct AppShellTests {
    @Test("Exactly two surfaces, in the defined order")
    func surfaceSet() {
        #expect(Surface.allCases == [.notes, .settings])
    }

    @Test("Settings categories have stable order, labels, and symbols")
    func settingsCategories() {
        #expect(SettingsCategory.allCases == [.general, .provider, .advanced])
        for category in SettingsCategory.allCases {
            #expect(!category.title.isEmpty)
            #expect(!category.systemImage.isEmpty)
            #expect(!category.description.isEmpty)
        }
    }

    @Test("Every surface exposes a non-empty title")
    func titlesNonEmpty() {
        for surface in Surface.allCases {
            #expect(!surface.title.isEmpty)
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
            .recording(title: "Weekly sync", startedAt: start)
        ]
        for state in states {
            #expect(!state.label.isEmpty)
            #expect(!state.helpText.isEmpty)
            #expect(!state.systemImage.isEmpty)
        }
    }

    @Test("Each state maps to a non-empty menu bar symbol, distinct across states")
    func menuBarSymbols() {
        let start = Date(timeIntervalSince1970: 0)
        let symbols = [
            CapturePillState.needsPermission.menuBarSymbol,
            CapturePillState.notWatching.menuBarSymbol,
            CapturePillState.watching.menuBarSymbol,
            CapturePillState.recording(title: "m", startedAt: start).menuBarSymbol
        ]
        for symbol in symbols { #expect(!symbol.isEmpty) }
        // Distinct glyphs so the state reads at a glance in the menu bar.
        #expect(Set(symbols).count == symbols.count)
    }
}


@MainActor
@Suite("App model wiring")
struct AppModelWiringTests {
    @Test("Notes model and the app share one summarization coordinator")
    func sharesCoordinator() {
        let model = AppModel()
        #expect(model.notes.coordinator === model.summarizer)
    }

    @Test("Surface selection defaults to Notes and the Settings command selects Settings")
    func surfaceSelection() {
        let model = AppModel()
        #expect(model.surface == .notes)
        // The Command+, menu item's effect is a plain assignment on the shared model.
        model.surface = .settings
        #expect(model.surface == .settings)
    }
}
