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
        // Evaluate the grouping once per body, against one reference instant, so
        // the section list, each meeting's section, and the count cannot disagree
        // when a render lands near a calendar week boundary.
        let sections = model.sections(matching: searchText, window: window, now: .now)
        return Group {
            if model.entries.isEmpty {
                emptyState
            } else {
                content(sections: sections)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(Surface.notes.title)
        .toolbar {
            Button {
                Task { await model.refresh() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                NotesStatusHeader(model: app)
                if model.coordinator.status != .idle {
                    Divider()
                    SummarizationStatusView(status: model.coordinator.status) { url in
                        openSummary(url)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                    .background(.bar)
                }
                Divider()
            }
        }
        .task { await model.refresh() }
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
        VStack(spacing: 14) {
            BrandMark()
                .frame(width: 64, height: 64)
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

    /// The grouped meeting list with search. Meetings are bucketed into weekly
    /// sections, newest first. When a query hides every meeting, a
    /// search-specific empty state replaces the list. The sections are passed in
    /// rather than recomputed, so every part of one render sees the same grouping.
    private func content(sections: [NoteSection]) -> some View {
        Group {
            if sections.isEmpty {
                noResults
            } else {
                List {
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.entries) { entry in
                                NoteRowView(entry: entry, model: model, settings: settings)
                                    .listRowSeparator(.hidden)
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
        .safeAreaInset(edge: .top) { topBar(sections: sections) }
    }

    /// A distinct empty state: a search miss keeps the standard search state; a
    /// window that hides everything explains itself and points at All.
    @ViewBuilder
    private var noResults: some View {
        if !searchText.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            ContentUnavailableView {
                Label("No meetings in \(window.label)", systemImage: "calendar.badge.exclamationmark")
            } description: {
                Text("No meetings fall in \(window.label). Choose All to see every meeting.")
            }
        }
    }

    /// A top bar with the count of shown meetings and the time-window picker.
    private func topBar(sections: [NoteSection]) -> some View {
        HStack(spacing: 12) {
            Text(statLine(sections: sections))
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
        .padding(.vertical, 7)
        .background(.bar)
    }

    /// The count of meetings currently shown, after the window and search.
    private func statLine(sections: [NoteSection]) -> String {
        let count = sections.reduce(0) { $0 + $1.entries.count }
        return meetingCount(count)
    }

    /// A week header: the relative label or date range on the left, the week
    /// number (and, for recent weeks, the range) as secondary text on the right.
    private func sectionHeader(_ section: NoteSection) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(section.title)
                    .font(.headline)
                Text(section.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(meetingCount(section.entries.count))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 6)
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
        HStack(alignment: .center, spacing: 12) {
            summaryState
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(1)
                metadata
            }
            Spacer(minLength: 12)
            actions
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovering ? Color.primary.opacity(0.045) : .clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu { secondaryActionMenu }
        // Combine the row into one accessibility element so the custom actions
        // below attach to a real element. Without this the container is not an
        // element, VoiceOver navigates the loose children instead, and the named
        // actions have nothing to hang off.
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: entry.primaryActionLabel) {
            performPrimaryAction()
        }
        .accessibilityAction(named: "Reveal Transcript") { reveal(entry.transcriptURL) }
        .accessibilityAction(named: "Re-summarize") {
            if entry.hasSummary { Task { await model.summarize(entry) } }
        }
    }

    /// A compact date and time without the year (the section header already
    /// carries the week and year): "Jul 23, 8:30 AM".
    private var dateText: String {
        entry.date.formatted(
            .dateTime.month(.abbreviated).day().hour().minute()
        )
    }

    /// Summary state uses a symbol and a label, so it never depends on color.
    private var summaryState: some View {
        Image(systemName: entry.hasSummary ? "doc.text.fill" : "doc.text")
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(entry.hasSummary ? Color.accentColor : Color.secondary)
            .frame(width: 20)
            .help(entry.summaryStatusLabel)
            .accessibilityLabel(entry.summaryStatusLabel)
    }

    /// Metadata stays on one quiet line beneath the title.
    private var metadata: some View {
        HStack(spacing: 6) {
            Text(entry.platform)
                .font(.caption.weight(.medium))
            Text("\u{2022}")
            Text(dateText)
            if let duration = entry.duration,
               let label = NotesBrowserModel.durationLabel(duration) {
                Text("\u{2022}")
                Text(label)
                    .monospacedDigit()
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    /// Keep one state-appropriate action visible. A native overflow menu keeps
    /// secondary actions compact and fully available without hover.
    @ViewBuilder
    private var actions: some View {
        if isSummarizing {
            ProgressView()
                .controlSize(.small)
                .frame(width: 90)
                .accessibilityLabel("Summarizing \(entry.title)")
        } else {
            HStack(spacing: 4) {
                Menu {
                    Button("Reveal Transcript", systemImage: "doc.text.magnifyingglass") {
                        reveal(entry.transcriptURL)
                    }
                    if entry.hasSummary {
                        Button("Re-summarize", systemImage: "arrow.clockwise") {
                            Task { await model.summarize(entry) }
                        }
                    }
                } label: {
                    Label("More actions", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .help("More actions")

                if entry.hasSummary {
                    Button { performPrimaryAction() } label: {
                        Label(entry.primaryActionLabel, systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button { performPrimaryAction() } label: {
                        Label(entry.primaryActionLabel, systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .controlSize(.small)
        }
    }

    @ViewBuilder
    private var secondaryActionMenu: some View {
        Button("Reveal Transcript", systemImage: "doc.text.magnifyingglass") {
            reveal(entry.transcriptURL)
        }
        if entry.hasSummary {
            Button("Re-summarize", systemImage: "arrow.clockwise") {
                Task { await model.summarize(entry) }
            }
        }
        Button(
            entry.primaryActionLabel,
            systemImage: entry.hasSummary ? "arrow.up.forward.app" : "sparkles"
        ) {
            performPrimaryAction()
        }
    }

    private func performPrimaryAction() {
        if entry.hasSummary, let note = model.noteURL(for: entry) {
            open(note)
        } else {
            Task { await model.summarize(entry) }
        }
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
