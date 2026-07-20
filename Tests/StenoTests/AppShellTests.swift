import Foundation
import Testing
@testable import StenoCore

@Suite("App shell")
struct AppShellTests {
    @Test("Exactly two surfaces, in the defined order")
    func surfaceSet() {
        #expect(Surface.allCases == [.notes, .settings])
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
}


@MainActor
@Suite("App model wiring")
struct AppModelWiringTests {
    @Test("Notes model and the app share one summarization coordinator")
    func sharesCoordinator() {
        let model = AppModel()
        #expect(model.notes.coordinator === model.summarizer)
    }
}
