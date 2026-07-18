import Foundation
import Observation

/// Orchestrates capture: polls a MeetingSource, advances the session
/// coordinator, accumulates transcript lines, and writes them to the session
/// file. Publishes observable state for the Record surface.
///
/// The per-poll logic lives in `tick(now:)`, which is pure enough to unit test
/// with a fake source and a temporary store; the timer only calls it.
@MainActor
@Observable
final class CaptureEngine {
    enum Phase: Equatable { case needsPermission, idle, capturing }

    private(set) var phase: Phase
    private(set) var activeSession: CaptureSession?
    private(set) var capturedLineCount = 0
    private(set) var isPolling = false
    private(set) var lastError: String?

    private let source: MeetingSource
    private let store: TranscriptStore
    private let authorizer: AccessibilityAuthorizing
    private let pollInterval: TimeInterval
    private let calendar: Calendar

    private var coordinator: SessionCoordinator
    private var accumulator = TranscriptAccumulator()
    private var writer: TranscriptWriter?
    private var pollTask: Task<Void, Never>?

    init(
        source: MeetingSource,
        store: TranscriptStore,
        authorizer: AccessibilityAuthorizing,
        graceWindow: TimeInterval = 90,
        pollInterval: TimeInterval = 1.5,
        calendar: Calendar = .current
    ) {
        self.source = source
        self.store = store
        self.authorizer = authorizer
        self.pollInterval = pollInterval
        self.calendar = calendar
        self.coordinator = SessionCoordinator(graceWindow: graceWindow)
        self.phase = authorizer.isTrusted ? .idle : .needsPermission
    }

    /// Wire the production dependencies: null source (until AX sources land),
    /// the default capture directory, and the system Accessibility authorizer.
    static func makeDefault() -> CaptureEngine {
        let dir = (try? TranscriptStore.defaultDirectory())
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("Steno/transcripts", isDirectory: true)
        return CaptureEngine(
            source: CompositeMeetingSource(),
            store: TranscriptStore(directory: dir),
            authorizer: SystemAccessibilityAuthorizer()
        )
    }

    // MARK: - Controls

    func startPolling() {
        guard authorizer.isTrusted else { phase = .needsPermission; return }
        guard pollTask == nil else { return }
        isPolling = true
        if phase == .needsPermission { phase = .idle }
        tick()
        let interval = pollInterval
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { break }
                guard let self else { break }
                self.tick()
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
        isPolling = false
    }

    func requestPermission() { authorizer.requestPrompt() }

    func openSettings() { authorizer.openSettings() }

    func refreshPermission() {
        if authorizer.isTrusted {
            if phase == .needsPermission { phase = .idle }
        } else {
            phase = .needsPermission
        }
    }

    /// Manual Stop: finalize the current session and pause polling.
    func stopCapture() {
        finalize()
        stopPolling()
        coordinator = SessionCoordinator(graceWindow: coordinator.graceWindow)
        phase = authorizer.isTrusted ? .idle : .needsPermission
    }

    // MARK: - Poll cycle (testable)

    func tick(now: Date = Date()) {
        guard authorizer.isTrusted else { phase = .needsPermission; return }
        let observation = source.currentObservation()
        switch coordinator.advance(observation, now: now) {
        case .started(let session):
            beginSession(session, with: observation)
        case .switched(_, let session):
            finalize()
            beginSession(session, with: observation)
        case .continued(let session):
            activeSession = session
            phase = .capturing
            ingest(observation)
        case .ended:
            finalize()
            phase = .idle
        case .idle:
            if coordinator.current == nil {
                activeSession = nil
                phase = .idle
            }
        }
    }

    // MARK: - Internals

    private func beginSession(_ session: CaptureSession, with observation: MeetingObservation?) {
        accumulator = TranscriptAccumulator()
        capturedLineCount = 0
        do {
            writer = try store.makeWriter(for: session, calendar: calendar)
            lastError = nil
        } catch {
            writer = nil
            lastError = "Could not open transcript file: \(error.localizedDescription)"
        }
        activeSession = session
        phase = .capturing
        ingest(observation)
    }

    private func ingest(_ observation: MeetingObservation?) {
        guard let text = observation?.transcriptText, !text.isEmpty else { return }
        let added = accumulator.ingest(visibleText: text)
        guard !added.isEmpty else { return }
        capturedLineCount = accumulator.lines.count
        do {
            try writer?.append(added)
        } catch {
            lastError = "Could not write transcript: \(error.localizedDescription)"
        }
    }

    private func finalize() {
        writer?.close()
        writer = nil
        activeSession = nil
    }
}
