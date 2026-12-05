import Foundation
import Testing
@testable import StenoCore

@MainActor
@Suite("Notes browser model")
struct NotesBrowserModelTests {

    /// A coordinator wired to a temp notes directory, no network needed for the
    /// status and listing behavior under test.
    private func makeCoordinator(summariesDir: URL) -> SummarizationCoordinator {
        SummarizationCoordinator(
            settingsProvider: { .defaults },
            keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets()),
            transport: FakeTransport(json: sampleSummaryJSON),
            notesDirectory: { _ in summariesDir },
            // Keep the log inside the temp directory. Without this the default
            // resolves to the real ~/.steno/logs and the test writes into the
            // user's data.
            logsDirectory: { summariesDir.appendingPathComponent("logs", isDirectory: true) }
        )
    }

    private func write(_ name: String, in dir: URL) throws -> URL {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try "content".write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Write a note whose frontmatter `source` keys it to a transcript, so the
    /// browser's index resolves it. Mirrors what SummaryStore.write produces.
    @discardableResult
    private func writeNote(forSource source: String, title: String, in dir: URL) throws -> URL {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let text = """
        ---
        title: "\(title)"
        date: "2026-07-18"
        platform: "Zoom"
        source: "\(source)"
        ---

        # \(title)

        ## Overview

        Body.
        """
        let url = dir.appendingPathComponent("2026-07-18 note-\(UUID().uuidString).md")
        try Data(text.utf8).write(to: url)
        return url
    }

    @Test("refresh lists only transcripts and reports correct summary status")
    func refreshListsAndStatus() async throws {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        let zoom = try write("Zoom_standup-1_2026-07-18_09-00-00.txt", in: transcripts)
        _ = try write("Slack_huddle-2_2026-07-17_15-30-00.txt", in: transcripts)
        _ = try write("notes.md", in: transcripts) // not a transcript

        let coordinator = makeCoordinator(summariesDir: summaries)
        // Give the Zoom meeting a note keyed to its transcript by frontmatter.
        try writeNote(forSource: zoom.lastPathComponent, title: "Zoom standup", in: summaries)

        let model = NotesBrowserModel(transcriptsDirectory: transcripts, coordinator: coordinator)
        await model.refresh()

        #expect(model.entries.count == 2) // the .md file is excluded
        let zoomEntry = try #require(model.entries.first { $0.transcriptURL.lastPathComponent == zoom.lastPathComponent })
        let slackEntry = try #require(model.entries.first { $0.platform == "Slack" })
        #expect(zoomEntry.hasSummary == true)
        #expect(zoomEntry.title == "Zoom standup") // the note's title leads
        #expect(zoomEntry.platform == "Zoom")
        #expect(slackEntry.hasSummary == false)
        #expect(slackEntry.title == "huddle-2")
    }

    @Test("entries are sorted most recent first")
    func sortedMostRecentFirst() async throws {
        let transcripts = summTempDir()
        _ = try write("Zoom_older_2026-07-10_09-00-00.txt", in: transcripts)
        _ = try write("Zoom_newer_2026-07-18_09-00-00.txt", in: transcripts)

        let model = NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: makeCoordinator(summariesDir: summTempDir())
        )
        await model.refresh()

        #expect(model.entries.count == 2)
        #expect(model.entries[0].title == "newer")
        #expect(model.entries[1].title == "older")
    }

    @Test("a transcript whose name does not parse still lists with a fallback")
    func unparseableStillLists() async throws {
        let transcripts = summTempDir()
        _ = try write("randomnotes.txt", in: transcripts)

        let model = NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: makeCoordinator(summariesDir: summTempDir())
        )
        await model.refresh()

        #expect(model.entries.count == 1)
        #expect(model.entries[0].title == "Untitled meeting")
    }

    @Test("The transcript being recorded is marked and carries the live title")
    func recordingEntryIsMarked() async throws {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        let live = try write("Zoom_m-1_2026-07-18_09-00-00.txt", in: transcripts)
        _ = try write("Slack_x_2026-07-17_09-00-00.txt", in: transcripts)
        let model = NotesBrowserModel(transcriptsDirectory: transcripts, coordinator: makeCoordinator(summariesDir: summaries))
        await model.refresh()

        model.recordingProvider = { .init(url: live, title: "Q4 planning with platform leads") }
        let marked = model.entries.filter(\.isRecording)
        #expect(marked.map(\.transcriptURL.lastPathComponent) == [live.lastPathComponent])
        #expect(marked.first?.title == "Q4 planning with platform leads")
        #expect(marked.first?.primaryActionLabel == "Recording")

        // An untitled live session keeps the file-derived title.
        model.recordingProvider = { .init(url: live, title: TitleHygiene.fallback) }
        #expect(model.entries.first { $0.isRecording }?.title == "m-1")

        // The meeting ended: the row is an ordinary unsummarized meeting again.
        model.recordingProvider = { nil }
        #expect(!model.entries.contains { $0.isRecording })
        #expect(model.entries.first { $0.transcriptURL.lastPathComponent == live.lastPathComponent }?.primaryActionLabel == "Summarize")
    }

    @Test("noteURL resolves through the summary store")
    func noteURLResolvesThroughCoordinator() async throws {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        let zoom = try write("Zoom_x_2026-07-18_09-00-00.txt", in: transcripts)
        let noteURL = try writeNote(forSource: zoom.lastPathComponent, title: "Design review", in: summaries)
        let coordinator = makeCoordinator(summariesDir: summaries)
        let model = NotesBrowserModel(transcriptsDirectory: transcripts, coordinator: coordinator)
        await model.refresh()

        let entry = try #require(model.entries.first)
        // The model and the store resolve through the same index, so their URLs
        // match exactly; the written path may differ only by the /private
        // symlink, so compare it by filename.
        #expect(model.noteURL(for: entry) == SummaryStore(directory: summaries).noteURL(forTranscript: zoom))
        #expect(model.noteURL(for: entry)?.lastPathComponent == noteURL.lastPathComponent)
    }

    @Test("noteURL is nil for a meeting with no note")
    func noteURLNilWithoutNote() async throws {
        let transcripts = summTempDir()
        _ = try write("Zoom_x_2026-07-18_09-00-00.txt", in: transcripts)
        let model = NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: makeCoordinator(summariesDir: summTempDir())
        )
        await model.refresh()
        let entry = try #require(model.entries.first)
        #expect(model.noteURL(for: entry) == nil)
    }

    @Test("Meeting summary state supplies non-color status and primary action labels")
    func meetingPresentationLabels() {
        let base = NoteEntry(
            transcriptURL: URL(fileURLWithPath: "/tmp/meeting.txt"),
            title: "Meeting",
            platform: "Zoom",
            date: Date(timeIntervalSince1970: 0),
            hasSummary: false
        )
        #expect(base.summaryStatusLabel == "No summary yet")
        #expect(base.primaryActionLabel == "Summarize")

        let summarized = NoteEntry(
            transcriptURL: base.transcriptURL,
            title: base.title,
            platform: base.platform,
            date: base.date,
            hasSummary: true
        )
        #expect(summarized.summaryStatusLabel == "Summary ready")
        #expect(summarized.primaryActionLabel == "Open Summary")
    }

    @Test("a missing transcripts directory yields an empty list")
    func missingDirectoryEmpty() async {
        let model = NotesBrowserModel(
            transcriptsDirectory: summTempDir().appendingPathComponent("does-not-exist"),
            coordinator: makeCoordinator(summariesDir: summTempDir())
        )
        await model.refresh()
        #expect(model.entries.isEmpty)
    }

    // MARK: - Generated title (notes-generated-titles)

    @Test("a summarized meeting shows its note title over the file id")
    func generatedTitleWins() async throws {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        let zoom = try write("Zoom_standup-1_2026-07-18_09-00-00.txt", in: transcripts)
        let coordinator = makeCoordinator(summariesDir: summaries)
        try writeNote(forSource: zoom.lastPathComponent, title: "Weekly planning sync", in: summaries)

        let model = NotesBrowserModel(transcriptsDirectory: transcripts, coordinator: coordinator)
        await model.refresh()

        let entry = try #require(model.entries.first)
        #expect(entry.title == "Weekly planning sync")
        #expect(entry.hasSummary == true)
    }

    @Test("without a summary the file-derived title stands")
    func fileTitleWithoutSummary() async throws {
        let transcripts = summTempDir()
        _ = try write("Zoom_standup-1_2026-07-18_09-00-00.txt", in: transcripts)
        let model = NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: makeCoordinator(summariesDir: summTempDir())
        )
        await model.refresh()
        #expect(model.entries.first?.title == "standup-1")
    }

    @Test("a generic note title falls back to the file id")
    func genericGeneratedTitleFallsBack() async throws {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        let zoom = try write("Zoom_standup-1_2026-07-18_09-00-00.txt", in: transcripts)
        let coordinator = makeCoordinator(summariesDir: summaries)
        try writeNote(forSource: zoom.lastPathComponent, title: "Meeting", in: summaries)

        let model = NotesBrowserModel(transcriptsDirectory: transcripts, coordinator: coordinator)
        await model.refresh()
        #expect(model.entries.first?.title == "standup-1")
        #expect(model.entries.first?.hasSummary == true)
    }

    @Test("Note title parsing takes the first H1 heading, skipping blank lines")
    func parseH1() {
        #expect(NoteFile.title(fromMarkdown: "# Roadmap review\n\n## Overview\n") == "Roadmap review")
        #expect(NoteFile.title(fromMarkdown: "\n\n# Budget\n") == "Budget")
        #expect(NoteFile.title(fromMarkdown: "> # Blockquoted title\n") == "Blockquoted title")
    }

    @Test("Note title parsing returns nil without a usable heading")
    func parseNoUsableHeading() {
        #expect(NoteFile.title(fromMarkdown: "no heading here\n") == nil)
        #expect(NoteFile.title(fromMarkdown: "# \n") == nil)
        #expect(NoteFile.title(fromMarkdown: "# Untitled\n") == nil)
    }

    // MARK: - Meeting duration (notes-duration)

    @Test("durationLabel formats seconds, minutes, and hours compactly")
    func durationLabelFormats() {
        #expect(NotesBrowserModel.durationLabel(45) == "45s")
        #expect(NotesBrowserModel.durationLabel(59.6) == "1m")
        #expect(NotesBrowserModel.durationLabel(60) == "1m")
        #expect(NotesBrowserModel.durationLabel(12 * 60) == "12m")
        #expect(NotesBrowserModel.durationLabel(60 * 60) == "1h")
        #expect(NotesBrowserModel.durationLabel(65 * 60) == "1h 05m")
        #expect(NotesBrowserModel.durationLabel(2 * 3600 + 30 * 60) == "2h 30m")
    }

    @Test("durationLabel is nil for a sub-second or non-finite span")
    func durationLabelNil() {
        #expect(NotesBrowserModel.durationLabel(0) == nil)
        #expect(NotesBrowserModel.durationLabel(0.4) == nil)
        #expect(NotesBrowserModel.durationLabel(.infinity) == nil)
        #expect(NotesBrowserModel.durationLabel(.nan) == nil)
    }

    @Test("duration is the span from the filename start to the transcript's last write")
    func durationFromStartToLastWrite() async throws {
        let transcripts = summTempDir()
        let url = try write("Zoom_standup-1_2026-07-18_09-00-00.txt", in: transcripts)
        // The filename start is 09:00:00; set the last write ten minutes later.
        let startDate = try #require(TranscriptFileName.parse(url.lastPathComponent)?.start)
        try FileManager.default.setAttributes(
            [.modificationDate: startDate.addingTimeInterval(600)],
            ofItemAtPath: url.path
        )
        let duration = try #require(MeetingContext.fromTranscript(url).duration)
        #expect(abs(duration - 600) < 1)

        let model = NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: makeCoordinator(summariesDir: summTempDir())
        )
        await model.refresh()
        let entryDuration = try #require(model.entries.first?.duration)
        #expect(abs(entryDuration - 600) < 1)
    }

    @Test("duration is nil when the last write is not after the start")
    func durationNilWhenNoLaterWrite() throws {
        let transcripts = summTempDir()
        let url = try write("Zoom_standup-1_2026-07-18_09-00-00.txt", in: transcripts)
        let startDate = try #require(TranscriptFileName.parse(url.lastPathComponent)?.start)
        try FileManager.default.setAttributes(
            [.modificationDate: startDate],
            ofItemAtPath: url.path
        )
        #expect(MeetingContext.fromTranscript(url).duration == nil)
    }

    @Test("an implausibly large mtime span is rejected rather than shown as a fabricated duration")
    func durationRejectsStaleMtime() throws {
        // A legacy transcript (no [timestamp] stamps, no sidecar duration) whose
        // file was touched much later (re-summarize, merge, backup, or editor)
        // must not report a 19-hour meeting from mtime minus the filename start.
        let transcripts = summTempDir()
        let url = try write("Zoom_unknown_2026-07-21_13-33-02.txt", in: transcripts)
        let startDate = try #require(TranscriptFileName.parse(url.lastPathComponent)?.start)
        // Touched ~19.7 hours after the start, the way a next-day touch would.
        try FileManager.default.setAttributes(
            [.modificationDate: startDate.addingTimeInterval(19.7 * 3600)],
            ofItemAtPath: url.path
        )
        #expect(MeetingContext.fromTranscript(url).duration == nil)
    }

    @Test("a plausible mtime span is still used as a fallback")
    func durationKeepsPlausibleMtime() throws {
        let transcripts = summTempDir()
        let url = try write("Zoom_unknown_2026-07-21_13-33-02.txt", in: transcripts)
        let startDate = try #require(TranscriptFileName.parse(url.lastPathComponent)?.start)
        // A normal one-hour meeting finalized a couple of minutes after the last
        // caption stays under the sanity ceiling and is kept.
        try FileManager.default.setAttributes(
            [.modificationDate: startDate.addingTimeInterval(3660)],
            ofItemAtPath: url.path
        )
        let duration = try #require(MeetingContext.fromTranscript(url).duration)
        #expect(abs(duration - 3660) < 1)
    }
}
