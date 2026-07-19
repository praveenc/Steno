import SwiftUI
import AppKit

/// Record surface. Reflects the capture engine's three phases (needs permission,
/// idle or watching, and capturing) and drives its controls.
///
/// The engine and summarizer are owned by the app shell (`AppModel`) so capture
/// keeps running when the user leaves this tab. This view reads that shared
/// state and drives the engine; it does not create or stop the engine. The
/// saved-transcript to summarize wiring lives in the shell, not here.
struct RecordView: View {
    let model: AppModel

    private var engine: CaptureEngine { model.engine }

    var body: some View {
        VStack {
            switch engine.phase {
            case .needsPermission:
                permission
            case .idle:
                idle
            case .capturing:
                capturing
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
        .navigationTitle(Surface.record.title)
        .onAppear { engine.refreshPermission() }
    }

    // MARK: - Needs permission

    private var permission: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Accessibility access needed")
                .font(.title2.weight(.semibold))
            Text("""
            Steno reads meeting captions through macOS Accessibility. \
            Grant access, then return here.
            """)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 380)

            HStack(spacing: 12) {
                Button("Grant Access") { engine.requestPermission() }
                    .buttonStyle(.borderedProminent)
                Button("Open System Settings") { engine.openSettings() }
                Button("Recheck") { engine.refreshPermission() }
            }
        }
    }

    // MARK: - Idle

    private var idle: some View {
        VStack(spacing: 16) {
            Image(systemName: engine.isPolling ? "dot.radiowaves.left.and.right" : "record.circle")
                .font(.system(size: 48))
                .foregroundStyle(engine.isPolling ? .blue : .secondary)
            Text(engine.isPolling ? "Watching for a meeting" : "Ready to record")
                .font(.title2.weight(.semibold))
            Text(engine.isPolling
                 ? "Steno will start capturing when a Zoom, WebEx, or Slack meeting begins."
                 : "Start watching, then join a meeting. Steno captures the captions to a transcript file.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            if engine.isPolling {
                Button("Stop") { engine.stopCapture() }
                    .buttonStyle(.bordered)
            } else {
                Button("Start Watching") { engine.startPolling() }
                    .buttonStyle(.borderedProminent)
            }

            if let summary = engine.lastSavedSummary {
                lastSaved(summary: summary)
                SummarizationStatusView(status: model.summarizer.status) { reveal($0) }
            }

            if let error = engine.lastError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    /// A chip shown after a session ends, confirming the transcript was stored,
    /// with reveal and manual summarize actions.
    private func lastSaved(summary: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            VStack(alignment: .leading, spacing: 2) {
                Text("Last transcript saved")
                    .font(.callout.weight(.medium))
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            Button("Summarize") { model.summarizeLastTranscript() }
                .buttonStyle(.bordered)
                .controlSize(.small)
            Button("Reveal") { revealLastTranscript() }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(12)
        .frame(maxWidth: 460)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Capturing

    private var capturing: some View {
        VStack(spacing: 20) {
            HStack(spacing: 8) {
                Circle()
                    .fill(.red)
                    .frame(width: 12, height: 12)
                Text("Recording")
                    .font(.title2.weight(.semibold))
            }

            if let session = engine.activeSession {
                VStack(spacing: 6) {
                    Text(session.title)
                        .font(.title3.weight(.medium))
                    Text(session.platform.displayName)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                TimelineView(.periodic(from: session.startedAt, by: 1)) { context in
                    Text(elapsed(from: session.startedAt, to: context.date))
                        .font(.system(.largeTitle, design: .monospaced))
                        .contentTransition(.numericText())
                }
            }

            Text("\(engine.capturedLineCount) lines captured")
                .font(.callout)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                Image(systemName: "square.and.arrow.down")
                Text("Saving continuously to your transcripts folder")
                Button("Show in Finder") { revealTranscriptsFolder() }
                    .buttonStyle(.link)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)

            Button("Stop") { engine.stopCapture() }
                .buttonStyle(.borderedProminent)
                .tint(.red)

            if let error = engine.lastError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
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

    private func elapsed(from start: Date, to now: Date) -> String {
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
