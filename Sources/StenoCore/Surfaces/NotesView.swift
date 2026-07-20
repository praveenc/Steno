import SwiftUI
import AppKit

/// Notes surface. Lists recorded meetings, shows whether each has a summary, and
/// lets the user summarize or open any of them. A slim browser over the
/// transcript files and the Obsidian-style note files (dated Markdown with
/// frontmatter), which live in Steno's folder or a chosen vault.
struct NotesView: View {
    let model: NotesBrowserModel
    @State private var searchText = ""

    var body: some View {
        Group {
            if model.entries.isEmpty {
                emptyState
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(Surface.notes.title)
        .toolbar {
            Button {
                model.refresh()
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
        }
        .safeAreaInset(edge: .bottom) { statusBar }
        .onAppear { model.refresh() }
    }

    /// A single status banner for the active or most recent summarization. Because
    /// summarization is single-flight, one line accurately reflects the whole tab.
    @ViewBuilder
    private var statusBar: some View {
        if model.coordinator.status != .idle {
            SummarizationStatusView(status: model.coordinator.status) { url in
                openSummary(url)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.bar)
        }
    }

    private func openSummary(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "note.text")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No meetings yet")
                .font(.title2.weight(.semibold))
            Text("""
            Recorded meetings show up here. Join a Zoom, WebEx, or Slack \
            meeting and Steno captures it automatically.
            """)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 380)
        }
        .padding(32)
    }

    private var visibleSections: [NoteSection] {
        model.sections(matching: searchText)
    }

    /// The grouped meeting list with search. Meetings are bucketed into weekly
    /// sections, newest first. When a query hides every meeting, a
    /// search-specific empty state replaces the list.
    private var content: some View {
        Group {
            if visibleSections.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                List {
                    ForEach(visibleSections) { section in
                        Section {
                            ForEach(section.entries) { entry in
                                NoteRowView(entry: entry, model: model)
                            }
                        } header: {
                            sectionHeader(section)
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Search meetings")
    }

    /// A week header: the relative label or date range on the left, the week
    /// number (and, for recent weeks, the range) as secondary text on the right.
    private func sectionHeader(_ section: NoteSection) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(section.title)
                .font(.headline)
            Spacer(minLength: 8)
            Text(section.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// One meeting row: title, platform and date, summary status, and actions.
private struct NoteRowView: View {
    let entry: NoteEntry
    let model: NotesBrowserModel

    private var isSummarizing: Bool {
        model.coordinator.status == .summarizing(entry.transcriptURL)
    }

    var body: some View {
        HStack(spacing: 12) {
            statusIcon
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(entry.platform) \u{2022} \(entry.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            actions
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var statusIcon: some View {
        if entry.hasSummary {
            Image(systemName: "doc.text.fill")
                .foregroundStyle(.green)
                .help("Summary ready")
        } else {
            Image(systemName: "doc.text")
                .foregroundStyle(.secondary)
                .help("No summary yet")
        }
    }

    @ViewBuilder
    private var actions: some View {
        if isSummarizing {
            ProgressView().controlSize(.small)
        } else {
            Button(entry.hasSummary ? "Re-summarize" : "Summarize") {
                Task { await model.summarize(entry) }
            }
            .controlSize(.small)
        }
        Button("Transcript") { reveal(entry.transcriptURL) }
            .controlSize(.small)
        if entry.hasSummary, let note = model.noteURL(for: entry) {
            Button("Summary") { open(note) }
                .controlSize(.small)
        }
    }

    private func reveal(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    private func open(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
        }
    }
}
