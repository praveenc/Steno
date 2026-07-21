import SwiftUI
import AppKit

/// Derived, view-independent capture status for the sidebar indicator. Kept a
/// pure function of the engine's observable state so the mapping is unit tested
/// without a view.
enum CapturePillState: Equatable {
    case needsPermission
    case notWatching
    case watching
    case recording(title: String, startedAt: Date)

    static func derive(
        phase: CaptureEngine.Phase,
        isPolling: Bool,
        session: CaptureSession?
    ) -> CapturePillState {
        switch phase {
        case .needsPermission:
            return .needsPermission
        case .capturing:
            if let session { return .recording(title: session.title, startedAt: session.startedAt) }
            return .watching
        case .idle:
            return isPolling ? .watching : .notWatching
        }
    }

    var label: String {
        switch self {
        case .needsPermission: "Grant Accessibility"
        case .notWatching: "Not watching"
        case .watching: "Watching"
        case .recording: "Recording"
        }
    }

    var dotColor: Color {
        switch self {
        case .needsPermission: .orange
        case .notWatching: .gray
        case .watching: .green
        case .recording: .red
        }
    }

    var pulses: Bool {
        switch self {
        case .watching, .recording: true
        case .needsPermission, .notWatching: false
        }
    }
}

/// Formats an elapsed duration as mm:ss, or h:mm:ss past an hour. Shared by the
/// indicator face and its detail popover.
enum CaptureTiming {
    static func elapsed(from start: Date, to now: Date) -> String {
        let total = max(0, Int(now.timeIntervalSince(start)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

/// The always-visible capture status pinned to the bottom of the sidebar. It
/// replaces the Record surface: a colored, optionally pulsing dot plus a short
/// label, with a popover carrying the live detail and last-saved actions.
///
/// This view also owns the capture lifecycle triggers, since it is guaranteed to
/// mount for the app's lifetime. It starts the model once when it appears and
/// asks it to resume watching whenever the app becomes active, which is how a
/// late Accessibility grant restarts watching without a relaunch.
struct CaptureStatusPill: View {
    let model: AppModel
    @State private var showDetail = false

    private var engine: CaptureEngine { model.engine }

    private var state: CapturePillState {
        CapturePillState.derive(
            phase: engine.phase,
            isPolling: engine.isPolling,
            session: engine.activeSession
        )
    }

    var body: some View {
        Button { showDetail.toggle() } label: {
            HStack(spacing: 8) {
                PulsingDot(color: state.dotColor, pulsing: state.pulses)
                face
                Spacer(minLength: 0)
                Image(systemName: "chevron.up")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .help(helpText)
        .popover(isPresented: $showDetail, arrowEdge: .bottom) {
            CaptureDetailPopover(model: model)
        }
        .onAppear { model.start() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshAndResume()
        }
    }

    @ViewBuilder
    private var face: some View {
        switch state {
        case .recording(let title, let startedAt):
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    Text(CaptureTiming.elapsed(from: startedAt, to: context.date))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        default:
            Text(state.label)
                .font(.callout)
                .lineLimit(1)
        }
    }

    private var helpText: String {
        switch state {
        case .needsPermission: "Accessibility permission needed. Click for details."
        case .notWatching: "Not watching. Click for details."
        case .watching: "Watching for a meeting. Click for details."
        case .recording(let title, _): "Recording \(title). Click for details."
        }
    }
}

/// A small dot that gently pulses its opacity while `pulsing` is true.
private struct PulsingDot: View {
    let color: Color
    let pulsing: Bool
    @State private var dim = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .opacity(pulsing && dim ? 0.3 : 1)
            .animation(
                pulsing ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : .default,
                value: dim
            )
            .onAppear { dim = pulsing }
            .onChange(of: pulsing) { _, now in dim = now }
    }
}

/// The capture detail shown when the sidebar indicator is clicked. It carries the
/// live session detail, the last saved transcript actions, the summarization
/// status, and, when permission is missing, the Accessibility grant controls that
/// used to live on the Record surface.
private struct CaptureDetailPopover: View {
    let model: AppModel

    private var engine: CaptureEngine { model.engine }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch engine.phase {
            case .needsPermission: permission
            case .capturing: capturing
            case .idle: idle
            }

            if let summary = engine.lastSavedSummary {
                Divider()
                lastSaved(summary: summary)
                SummarizationStatusView(status: model.summarizer.status) { reveal($0) }
            }

            if let error = engine.lastError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(16)
        .frame(width: 340, alignment: .leading)
    }

    // MARK: - Needs permission

    private var permission: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Accessibility access needed", systemImage: "lock.shield")
                .font(.headline)
            Text("""
            Steno reads meeting captions through macOS Accessibility. Grant \
            access, then watching resumes on its own.
            """)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Grant Access") { engine.requestPermission() }
                    .buttonStyle(.borderedProminent)
                Button("Open Settings") { engine.openSettings() }
                Button("Recheck") { model.refreshAndResume() }
            }
        }
    }

    // MARK: - Idle (watching or not)

    private var idle: some View {
        VStack(alignment: .leading, spacing: 8) {
            if engine.isPolling {
                Label("Watching for a meeting", systemImage: "dot.radiowaves.left.and.right")
                    .font(.headline)
                Text("Steno starts capturing when a Zoom, WebEx, or Slack meeting begins.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label("Not watching", systemImage: "pause.circle")
                    .font(.headline)
                Text("Turn on Start watching on launch in Settings to capture meetings automatically.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Show Transcripts Folder") { revealTranscriptsFolder() }
                .buttonStyle(.link)
        }
    }

    // MARK: - Capturing

    private var capturing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Recording", systemImage: "record.circle")
                .font(.headline)
                .foregroundStyle(.red)
            if let session = engine.activeSession {
                Text(session.title)
                    .font(.callout.weight(.medium))
                HStack(spacing: 8) {
                    Text(session.platform.displayName)
                    TimelineView(.periodic(from: session.startedAt, by: 1)) { context in
                        Text(CaptureTiming.elapsed(from: session.startedAt, to: context.date))
                            .monospacedDigit()
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            Text("\(engine.capturedLineCount) lines captured")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Stop") { engine.finishCurrentSession() }
                .buttonStyle(.bordered)
            Button("Show in Finder") { revealTranscriptsFolder() }
                .buttonStyle(.link)
        }
    }

    // MARK: - Last saved

    private func lastSaved(summary: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last transcript saved")
                        .font(.callout.weight(.medium))
                    Text(summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 10) {
                Button("Summarize") { model.summarizeLastTranscript() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button("Reveal") { revealLastTranscript() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    // MARK: - Helpers

    private func revealTranscriptsFolder() {
        let dir = engine.transcriptsDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }

    private func revealLastTranscript() {
        if let url = engine.lastSavedURL, FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            revealTranscriptsFolder()
        }
    }

    private func reveal(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
