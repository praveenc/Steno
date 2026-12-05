import SwiftUI
import AppKit

/// Derived, view-independent capture status for the toolbar capsule. Kept a
/// pure function of the engine's observable state so the mapping is unit tested
/// without a view.
enum CapturePillState: Equatable {
    case needsPermission
    case notWatching
    case watching
    case recording(title: String, startedAt: Date)
    /// A live meeting with no captions yet: Steno is capturing nothing.
    case noCaptions(title: String, platform: String)

    static func derive(
        phase: CaptureEngine.Phase,
        isPolling: Bool,
        session: CaptureSession?,
        captionsMissing: Bool = false
    ) -> CapturePillState {
        switch phase {
        case .needsPermission:
            return .needsPermission
        case .capturing:
            guard let session else { return .watching }
            if captionsMissing { return .noCaptions(title: session.title, platform: session.platform.displayName) }
            return .recording(title: session.title, startedAt: session.startedAt)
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
        case .noCaptions: "No captions"
        }
    }

    /// The capsule's text when no meeting is recording: the label, spelled out
    /// where the bare label would be ambiguous in a toolbar.
    var capsuleLabel: String {
        switch self {
        case .watching: "Watching for meetings"
        case .needsPermission: "Accessibility needed"
        default: label
        }
    }

    var dotColor: Color {
        switch self {
        case .needsPermission: .orange
        case .notWatching: .gray
        case .watching: .green
        case .recording: .red
        case .noCaptions: .orange
        }
    }

    var pulses: Bool {
        switch self {
        case .watching, .recording: true
        case .needsPermission, .notWatching, .noCaptions: false
        }
    }

    var helpText: String {
        switch self {
        case .needsPermission: "Accessibility permission needed. Click for details."
        case .notWatching: "Not watching. Click for details."
        case .watching: "Watching for a meeting. Click for details."
        case .recording(let title, _): "Recording \(title). Click for details."
        case .noCaptions(let title, let platform): "No captions in \(title). Turn on captions in \(platform) so Steno can capture it."
        }
    }

    /// A short secondary line shown under the label in the status card.
    var caption: String {
        switch self {
        case .needsPermission: "Grant access to start capturing"
        case .notWatching: "Automatic watching is off"
        case .watching: "Zoom, WebEx, or Slack meetings are captured automatically"
        case .recording: ""
        case .noCaptions(_, let platform): "Turn on captions in \(platform)"
        }
    }

    var systemImage: String {
        switch self {
        case .needsPermission: "lock.shield.fill"
        case .notWatching: "pause.circle"
        case .watching: "dot.radiowaves.left.and.right"
        case .recording: "record.circle.fill"
        case .noCaptions: "captions.bubble"
        }
    }

    /// The SF Symbol shown in the menu bar for this state, so the menu bar glyph
    /// stays a pure function of the capture state alongside `label`/`dotColor`.
    var menuBarSymbol: String { systemImage }

    /// Whether a session is live and can be stopped. The capture popover and the
    /// menu bar panel both show Stop Recording from this, so they cannot disagree.
    var offersStop: Bool {
        switch self {
        case .recording, .noCaptions: true
        case .needsPermission, .notWatching, .watching: false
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

/// The capture status presentations: the toolbar capsule in the main window and
/// the status card in the menu bar panel. Both read one derived state
/// (`AppModel.captureState`, a `CapturePillState`) and open or embed the same
/// detail (`CaptureDetailPopover`), so they cannot drift.
///
/// The capture lifecycle triggers (start on launch, resume on activation) live
/// in the always-mounted shell (`RootView`), not here.

/// The status text stack in the menu bar panel's status card: the meeting title
/// over a live elapsed timer while recording, otherwise the state label over its
/// short caption. The leading glyph (`StatusGlyph`) is supplied by the caller.
struct CaptureStatusFace: View {
    let state: CapturePillState
    /// When true, the caption wraps to as many lines as it needs, for a narrow
    /// container like the menu bar panel. When false, each line is clamped to one.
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

/// The capture status in the main window's toolbar: a live dot and "Watching for
/// meetings", or while recording the meeting's title and a running timer. Click
/// for the detail popover. Toolbar placement gives it the system glass capsule.
struct CaptureStatusCapsule: View {
    let model: AppModel
    @State private var showDetail = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var state: CapturePillState { model.captureState }

    var body: some View {
        Button { showDetail.toggle() } label: {
            HStack(spacing: 7) {
                indicator
                switch state {
                case .recording(let title, let startedAt):
                    Text(title)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 220, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                    TimelineView(.periodic(from: startedAt, by: 1)) { context in
                        Text(CaptureTiming.elapsed(from: startedAt, to: context.date))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                default:
                    Text(state.capsuleLabel)
                        .lineLimit(1)
                }
            }
            .font(.callout)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(state.helpText)
        .help(state.helpText)
        .popover(isPresented: $showDetail, arrowEdge: .bottom) {
            CaptureDetailPopover(model: model)
        }
    }

    /// A live dot while watching, a pulsing record symbol while recording, and a
    /// symbol for each resting state, so no state depends on color alone.
    @ViewBuilder
    private var indicator: some View {
        switch state {
        case .watching:
            PulsingDot(color: state.dotColor, pulsing: true)
        case .recording:
            Image(systemName: "record.circle.fill")
                .foregroundStyle(.red)
                .symbolEffect(.pulse, isActive: !reduceMotion)
        case .needsPermission:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        case .noCaptions:
            Image(systemName: state.systemImage)
                .foregroundStyle(.orange)
        case .notWatching:
            Image(systemName: "pause.circle")
                .foregroundStyle(.secondary)
        }
    }
}

/// The state's symbol in a softly tinted circle, with a live pulse while
/// watching or recording. Used by the menu bar panel and the detail popover.
struct StatusGlyph: View {
    let state: CapturePillState
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            Circle()
                .fill(state.dotColor.opacity(0.14))
            Image(systemName: state.systemImage)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(state.dotColor)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if state.pulses {
                PulsingDot(color: state.dotColor, pulsing: true)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A small live-state dot with an outward halo. The halo is drawn from the
/// clock (`TimelineView`), not from animated state: a `.repeatForever`
/// animation started in `onAppear` also caught the toolbar's own layout change
/// on appear, so the dot kept sliding in from outside its capsule (2026-12-04).
/// The dot itself never moves. Reduce Motion shows the solid dot only.
struct PulsingDot: View {
    let color: Color
    let pulsing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// One halo cycle, in seconds.
    static let period: TimeInterval = 1.2

    /// The halo at time `t`: scale from 1 to 2 and opacity from 1 to 0 over
    /// each period, eased out.
    static func halo(at t: TimeInterval) -> (scale: Double, opacity: Double) {
        let phase = t.truncatingRemainder(dividingBy: period) / period
        let eased = 1 - (1 - phase) * (1 - phase)
        return (1 + eased, 1 - eased)
    }

    var body: some View {
        ZStack {
            if pulsing && !reduceMotion {
                TimelineView(.animation) { context in
                    let h = Self.halo(at: context.date.timeIntervalSinceReferenceDate)
                    Circle()
                        .stroke(color.opacity(0.45), lineWidth: 1.5)
                        .frame(width: 7, height: 7)
                        .scaleEffect(h.scale)
                        .opacity(h.opacity)
                }
            }
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
        }
        // The halo grows to twice the dot; reserve that space so it never
        // shifts the capsule's text or spills past its edge.
        .frame(width: 14, height: 14)
        .accessibilityHidden(true)
    }
}

/// The capture detail shown when a status presentation is clicked. It carries the
/// live session detail, the last saved transcript actions, the summarization
/// status, and, when permission is missing, the Accessibility grant controls.
struct CaptureDetailPopover: View {
    let model: AppModel

    private var engine: CaptureEngine { model.engine }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                StatusGlyph(state: model.captureState)
                CaptureStatusFace(state: model.captureState, allowsWrapping: true)
            }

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

            // What a summary of this or the next meeting would come from.
            Label(SummarizerLine.text(for: model.summarization.settings), systemImage: "sparkles")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = engine.lastError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 320, alignment: .leading)
    }

    // MARK: - Needs permission

    /// Status only: the banner above the meeting list carries the one Grant
    /// Access action in the window, so the popover does not ask a second time.
    private var permission: some View {
        Text("Steno reads meeting captions through macOS Accessibility. Grant access from the banner on the meeting list; watching starts on its own once access is on.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Idle (watching or not)

    private var idle: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !engine.isPolling {
                Text("Turn on \u{201C}Start watching when Steno opens\u{201D} in Settings to capture meetings automatically.")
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if let session = engine.activeSession {
                    Text(session.platform.displayName)
                    Text("\u{00B7}")
                }
                Text(engine.capturedLineCount == 1 ? "1 line captured" : "\(engine.capturedLineCount) lines captured")
                    .monospacedDigit()
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                if model.captureState.offersStop {
                    Button("Stop Recording", systemImage: "stop.fill") { engine.finishCurrentSession() }
                }
                Button("Show in Finder") { revealTranscriptsFolder() }
            }
            .controlSize(.small)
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
                    .disabled(model.summarization.summariesOff)
                    .help(model.summarization.summariesOff ? SummarizationSettingsModel.offHelp : "Summarize the last transcript")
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
