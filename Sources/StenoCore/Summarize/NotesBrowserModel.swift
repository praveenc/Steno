import Foundation
import Observation

/// One recorded meeting as shown in the Notes browser. Derived from a transcript
/// file name and its current summary status.
struct NoteEntry: Identifiable, Equatable, Sendable {
    let transcriptURL: URL
    let title: String
    let platform: String
    let date: Date
    let hasSummary: Bool

    var id: URL { transcriptURL }
}

/// Backs the Notes surface. Lists recorded transcripts, derives a row from each
/// file name, reports whether a summary exists, and can summarize or locate any
/// of them. Summarization and summary status both go through one shared
/// `SummarizationCoordinator`, so the browser and the pipeline never disagree
/// about where summaries live.
@MainActor
@Observable
final class NotesBrowserModel {
    private(set) var entries: [NoteEntry] = []

    let coordinator: SummarizationCoordinator
    private let transcriptsDirectory: URL
    private let fileManager: FileManager

    init(
        transcriptsDirectory: URL,
        coordinator: SummarizationCoordinator,
        fileManager: FileManager = .default
    ) {
        self.transcriptsDirectory = transcriptsDirectory
        self.coordinator = coordinator
        self.fileManager = fileManager
    }

    /// Wire the default transcripts directory and a default coordinator.
    static func makeDefault() -> NotesBrowserModel {
        let transcripts = (try? TranscriptStore.defaultDirectory())
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("Steno/transcripts", isDirectory: true)
        return NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: .makeDefault()
        )
    }

    /// Recompute the list and each row's summary status from disk. A missing
    /// transcripts directory yields an empty list rather than an error.
    func refresh() {
        guard let items = try? fileManager.contentsOfDirectory(
            at: transcriptsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            entries = []
            return
        }
        entries = items
            .filter { $0.pathExtension == "txt" }
            .map { url in
                let context = MeetingContext.fromTranscript(url, fileManager: fileManager)
                return NoteEntry(
                    transcriptURL: url,
                    title: context.title,
                    platform: context.platform,
                    date: context.date,
                    hasSummary: coordinator.hasSummary(forTranscript: url)
                )
            }
            .sorted { $0.date > $1.date }
    }

    /// Summarize (or re-summarize) one meeting through the shared pipeline, then
    /// refresh so the row reflects the new status. Awaiting the serialized entry
    /// keeps summarization single-flight.
    func summarize(_ entry: NoteEntry) async {
        await coordinator.summarize(
            url: entry.transcriptURL,
            context: .fromTranscript(entry.transcriptURL, fileManager: fileManager)
        )
        refresh()
    }

    /// The summary file URL for a meeting, resolved through the coordinator.
    func summaryURL(for entry: NoteEntry) -> URL {
        coordinator.summaryURL(forTranscript: entry.transcriptURL)
    }
}
