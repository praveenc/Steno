import SwiftUI
import AppKit

/// Notes surface. Lists recorded meetings, shows whether each has a summary, and
/// lets the user summarize or open any of them. A slim browser over the
/// transcript files and the Obsidian-style note files (dated Markdown with
/// frontmatter), which live in Steno's folder or a chosen vault.
struct NotesView: View {
    let app: AppModel
    let model: NotesBrowserModel
    let settings: SummarizationSettingsModel
    @State private var searchText = ""
    @State private var window: NoteTimeWindow = .all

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
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                NotesStatusHeader(model: app)
                Divider()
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
        NoteOpener.openPromptingIfNeeded(
            note: url,
            editorAppPath: settings.notesEditorAppPath,
            shouldPrompt: settings.shouldPromptForEditor,
            persistApp: { settings.setNotesEditorApp($0) }
        )
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            BrandMark()
                .frame(width: 72, height: 72)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var visibleSections: [NoteSection] {
        model.sections(matching: searchText, window: window)
    }

    /// The grouped meeting list with search. Meetings are bucketed into weekly
    /// sections, newest first. When a query hides every meeting, a
    /// search-specific empty state replaces the list.
    private var content: some View {
        Group {
            if visibleSections.isEmpty {
                noResults
            } else {
                List {
                    ForEach(visibleSections) { section in
                        Section {
                            ForEach(section.entries) { entry in
                                NoteRowView(entry: entry, model: model, settings: settings)
                            }
                        } header: {
                            sectionHeader(section)
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .searchable(text: $searchText, prompt: "Search meetings")
        .safeAreaInset(edge: .top) { topBar }
    }

    /// A distinct empty state: a search miss keeps the standard search state; a
    /// window that hides everything explains itself and points at All.
    @ViewBuilder
    private var noResults: some View {
        if !searchText.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            ContentUnavailableView {
                Label("No meetings in \(window.label)", systemImage: "calendar")
            } description: {
                Text("No meetings fall in \(window.label). Choose All to see every meeting.")
            }
        }
    }

    /// A top bar with the count of shown meetings and the time-window picker.
    private var topBar: some View {
        HStack(spacing: 12) {
            Text(statLine)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Picker("Time window", selection: $window) {
                ForEach(NoteTimeWindow.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    /// The count of meetings currently shown, after the window and search.
    private var statLine: String {
        let count = visibleSections.reduce(0) { $0 + $1.entries.count }
        return count == 1 ? "1 meeting" : "\(count) meetings"
    }

    /// A week header: the relative label or date range on the left, the week
    /// number (and, for recent weeks, the range) as secondary text on the right.
    private func sectionHeader(_ section: NoteSection) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(section.title)
                .font(.headline)
            Text(meetingCount(section.entries.count))
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(section.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// A short "N meetings" label for a section's meeting count.
    private func meetingCount(_ count: Int) -> String {
        count == 1 ? "1 meeting" : "\(count) meetings"
    }
}

/// One meeting row: title, platform and date, summary status, and actions.
private struct NoteRowView: View {
    let entry: NoteEntry
    let model: NotesBrowserModel
    let settings: SummarizationSettingsModel
    @State private var hovering = false

    private var isSummarizing: Bool {
        model.coordinator.status == .summarizing(entry.transcriptURL)
    }

    var body: some View {
        HStack(spacing: 10) {
            statusDot
            Text(entry.title)
                .font(.body.weight(.medium))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 12)
            metadata
            actions
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovering ? Color.primary.opacity(0.04) : .clear)
        )
        .onHover { hovering = $0 }
    }

    /// A compact date and time without the year (the section header already
    /// carries the week and year): "Jul 23, 8:30 AM".
    private var dateText: String {
        entry.date.formatted(
            .dateTime.month(.abbreviated).day().hour().minute()
        )
    }

    /// A small leading dot: accent when the meeting has a summary, gray when not.
    private var statusDot: some View {
        Circle()
            .fill(entry.hasSummary ? Color.accentColor : Color.secondary.opacity(0.35))
            .frame(width: 7, height: 7)
            .help(entry.hasSummary ? "Summary ready" : "No summary yet")
    }

    /// Right-aligned metadata that never truncates: a platform tag, the date, and
    /// a duration pill when known. The title truncates instead, so the client,
    /// date, and length always stay visible.
    private var metadata: some View {
        HStack(spacing: 8) {
            Text(entry.platform)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(.quaternary.opacity(0.5), in: Capsule())
            Text(dateText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let duration = entry.duration,
               let label = NotesBrowserModel.durationLabel(duration) {
                Text(label)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary.opacity(0.5), in: Capsule())
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// Always-visible bordered buttons, so each action has real press feedback
    /// and a clear label. The primary Summarize action is tinted; while a run is
    /// in flight the button group is replaced by a spinner. A fixed height keeps
    /// the row from reflowing under the pointer.
    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 6) {
            if isSummarizing {
                ProgressView().controlSize(.small)
            } else {
                Button(entry.hasSummary ? "Re-summarize" : "Summarize") {
                    Task { await model.summarize(entry) }
                }
                .controlSize(.small)
                .tint(entry.hasSummary ? nil : .accentColor)
                Button("Transcript") { reveal(entry.transcriptURL) }
                    .controlSize(.small)
                if entry.hasSummary, let note = model.noteURL(for: entry) {
                    Button("Summary") { open(note) }
                        .controlSize(.small)
                }
            }
        }
        .buttonStyle(.bordered)
        .frame(height: 22)
    }

    private func reveal(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    private func open(_ url: URL) {
        NoteOpener.openPromptingIfNeeded(
            note: url,
            editorAppPath: settings.notesEditorAppPath,
            shouldPrompt: settings.shouldPromptForEditor,
            persistApp: { settings.setNotesEditorApp($0) }
        )
    }
}
