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

    var helpText: String {
        switch self {
        case .needsPermission: "Accessibility permission needed. Click for details."
        case .notWatching: "Not watching. Click for details."
        case .watching: "Watching for a meeting. Click for details."
        case .recording(let title, _): "Recording \(title). Click for details."
        }
    }

    /// A short secondary line shown under the label in the Notes header.
    var caption: String {
        switch self {
        case .needsPermission: "Grant access to start capturing"
        case .notWatching: "Automatic watching is off"
        case .watching: "Zoom, WebEx, or Slack meetings are captured automatically"
        case .recording: ""
        }
    }

    var systemImage: String {
        switch self {
        case .needsPermission: "lock.shield.fill"
        case .notWatching: "pause.circle"
        case .watching: "dot.radiowaves.left.and.right"
        case .recording: "record.circle.fill"
        }
    }

    var headerTintOpacity: Double {
        switch self {
        case .needsPermission, .recording: 0.06
        case .notWatching, .watching: 0
        }
    }

    /// The SF Symbol shown in the menu bar for this state, so the menu bar glyph
    /// stays a pure function of the capture state alongside `label`/`dotColor`.
    var menuBarSymbol: String { systemImage }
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

/// The capture status presentations. The primary one lives in the Notes surface
/// header (`NotesStatusHeader`), with a compact `CaptureToolbarIndicator` keeping
/// it reachable from every other surface and the menu bar panel carrying it
/// outside the window. All of them read one derived state (`AppModel.captureState`,
/// a `CapturePillState`), render the same text stack (`CaptureStatusFace`), and
/// open the same detail popover (`CaptureDetailPopover`), so they cannot drift.
///
/// The capture lifecycle triggers (start on launch, resume on activation) live
/// in the always-mounted shell (`RootView`), not here, so they fire regardless
/// of which surface, and therefore which status presentation, is mounted.

/// The status text stack shared by the Notes header and the menu bar panel: the
/// meeting title over a live elapsed timer while recording, otherwise the state
/// label over its short caption. Both presentations render the same two lines
/// with the same fonts, so the layout lives here once rather than being
/// maintained twice.
///
/// The leading glyph is not part of this view: the Notes header draws a large
/// circled glyph with a pulse overlay, while the menu bar panel draws a plain
/// inline symbol, so each supplies its own.
struct CaptureStatusFace: View {
    let state: CapturePillState
    /// When true, the caption wraps to as many lines as it needs, for a narrow
    /// container like the menu bar panel. When false, each line is clamped to one,
    /// for the Notes header, which has the window's width and a fixed row height.
    var allowsWrapping = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            switch state {
            case .recording(let title, let startedAt):
                Text(title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    Text("Recording \u{2022} \(CaptureTiming.elapsed(from: startedAt, to: context.date))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            default:
                Text(state.label)
                    .font(.callout.weight(.semibold))
                    .lineLimit(allowsWrapping ? nil : 1)
                Text(state.caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(allowsWrapping ? nil : 1)
                    .fixedSize(horizontal: false, vertical: allowsWrapping)
            }
        }
    }
}

/// The prominent capture status header at the top of the Notes surface. It shows
/// the pulsing state and label while watching and the active meeting's title with
/// a running timer while recording, and opens the shared detail popover on click.
struct NotesStatusHeader: View {
    let model: AppModel
    @State private var showDetail = false

    private var state: CapturePillState { model.captureState }

    var body: some View {
        Button { showDetail.toggle() } label: {
            HStack(spacing: 12) {
                statusGlyph
                CaptureStatusFace(state: state)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(state.dotColor.opacity(state.headerTintOpacity))
        .accessibilityLabel(state.helpText)
        .help(state.helpText)
        .popover(isPresented: $showDetail, arrowEdge: .top) {
            CaptureDetailPopover(model: model)
        }
    }

    /// A round state glyph with a small live pulse for watching and recording.
    private var statusGlyph: some View {
        ZStack {
            Circle()
                .fill(state.dotColor.opacity(0.13))
                .frame(width: 32, height: 32)
            Image(systemName: state.systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(state.dotColor)
        }
        .overlay(alignment: .bottomTrailing) {
            if state.pulses {
                PulsingDot(color: state.dotColor, pulsing: true)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A compact capture status for the window toolbar, so the status stays reachable
/// from surfaces other than Notes. It shows the pulsing dot and, while recording,
/// the elapsed timer, and opens the shared detail popover on click.
struct CaptureToolbarIndicator: View {
    let model: AppModel
    @State private var showDetail = false

    private var state: CapturePillState { model.captureState }

    var body: some View {
        Button { showDetail.toggle() } label: {
            HStack(spacing: 6) {
                Image(systemName: state.systemImage)
                    .foregroundStyle(state.dotColor)
                if case .recording(_, let startedAt) = state {
                    TimelineView(.periodic(from: startedAt, by: 1)) { context in
                        Text(CaptureTiming.elapsed(from: startedAt, to: context.date))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(state.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.helpText)
        .help(state.helpText)
        .popover(isPresented: $showDetail, arrowEdge: .bottom) {
            CaptureDetailPopover(model: model)
        }
    }
}

/// A small live-state dot with an outward halo. Reduce Motion leaves the solid
/// dot in place and suppresses the continuous halo.
struct PulsingDot: View {
    let color: Color
    let pulsing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        ZStack {
            if pulsing && !reduceMotion {
                Circle()
                    .stroke(color.opacity(0.45), lineWidth: 1.5)
                    .frame(width: 7, height: 7)
                    .scaleEffect(expanded ? 2 : 1)
                    .opacity(expanded ? 0 : 1)
            }
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
        }
        .animation(
            pulsing && !reduceMotion
                ? .easeOut(duration: 1.2).repeatForever(autoreverses: false)
                : .default,
            value: expanded
        )
        .onAppear { expanded = pulsing && !reduceMotion }
        .onChange(of: pulsing) { _, now in expanded = now && !reduceMotion }
        .onChange(of: reduceMotion) { _, now in expanded = pulsing && !now }
        .accessibilityHidden(true)
    }
}

/// The capture detail shown when a status presentation is clicked. It carries the
/// live session detail, the last saved transcript actions, the summarization
/// status, and, when permission is missing, the Accessibility grant controls.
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
