import SwiftUI
import AppKit
import QuickLook

/// The meeting list. Shows the recorded meetings in the selected library window,
/// grouped by week, with each meeting's summary state and one action to open or
/// create its summary. A slim browser over the transcript files and the
/// Obsidian-style note files (dated Markdown with frontmatter), which live in
/// Steno's folder or a chosen vault.
struct NotesView: View {
    let app: AppModel
    let model: NotesBrowserModel
    let settings: SummarizationSettingsModel
    let window: NoteTimeWindow
    let searchText: String
    @State private var selection: NoteEntry.ID?
    /// The transcript shown in Quick Look, or nil when the panel is closed.
    @State private var previewURL: URL?

    private var actions: NoteActions {
        NoteActions(model: model, settings: settings, preview: { previewURL = $0.transcriptURL })
    }

    var body: some View {
        // Evaluate the grouping once per body, against one reference instant, so
        // the section list, each meeting's section, and the count cannot disagree
        // when a render lands near a calendar week boundary.
        let matching = model.sections(matching: searchText, window: window, now: .now)
        let sections = model.listScope.apply(to: matching)
        let shown = sections.reduce(0) { $0 + $1.entries.count }
        return Group {
            if model.entries.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    // Stats for the library item and search, before the scope,
                    // so the numbers hold still while it changes.
                    StatsStrip(
                        stats: NotesBrowserModel.stats(for: matching.flatMap(\.entries)),
                        scope: Bindable(model).listScope
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    content(sections: sections)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(window.libraryTitle)
        .navigationSubtitle(model.entries.isEmpty ? "" : subtitle(shown))
        .toolbar {
            ToolbarItem(placement: .principal) {
                CaptureStatusCapsule(model: app)
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r", modifiers: .command)
                .help("Reload the meeting list (Command-R)")
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            NotesBanners(app: app, status: model.coordinator.status)
        }
        .task { await model.refresh() }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            VStack(spacing: 12) {
                BrandMark()
                    .frame(width: 56, height: 56)
                Text("No meetings yet")
            }
        } description: {
            Text("Join a Zoom, WebEx, or Slack meeting with captions on. Steno captures it on its own and lists it here.")
        }
    }

    /// The weekly sections, or an empty state when the window or a search hides
    /// every meeting. The sections are passed in rather than recomputed, so every
    /// part of one render sees the same grouping.
    @ViewBuilder
    private func content(sections: [NoteSection]) -> some View {
        if sections.isEmpty {
            noResults
        } else {
            List(selection: $selection) {
                ForEach(sections) { section in
                    Section {
                        ForEach(Array(section.entries.enumerated()), id: \.element.id) { index, entry in
                            NoteRow(
                                entry: entry,
                                actions: actions,
                                isSummarizing: model.coordinator.status == .summarizing(entry.transcriptURL),
                                showsDate: index == 0 || !Calendar.current.isDate(
                                    section.entries[index - 1].date,
                                    inSameDayAs: entry.date
                                )
                            )
                            .listRowSeparator(.hidden)
                        }
                    } header: {
                        WeekHeader(section: section, count: meetingCount(section.entries.count))
                    }
                }
            }
            .listStyle(.inset)
            .contextMenu(forSelectionType: NoteEntry.ID.self) { ids in
                if let entry = entry(for: ids) { menu(for: entry) }
            } primaryAction: { ids in
                if let entry = entry(for: ids) { actions.primary(entry) }
            }
            // Space previews the selected meeting's transcript, as in Finder.
            .onKeyPress(.space) {
                guard let id = selection, let entry = entry(for: [id]) else { return .ignored }
                actions.preview(entry)
                return .handled
            }
            .quickLookPreview($previewURL)
        }
    }

    /// A search miss keeps the standard search state; a window that hides
    /// everything explains itself and points at All Meetings.
    @ViewBuilder
    private var noResults: some View {
        if !searchText.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else if model.listScope == .noSummary {
            ContentUnavailableView {
                Label("Every meeting has a summary", systemImage: "checkmark.circle")
            } description: {
                Text("Nothing \(window.libraryTitle.lowercased()) is waiting for a summary.")
            } actions: {
                Button("Show All Meetings") { model.listScope = .all }
            }
        } else {
            ContentUnavailableView {
                Label("Nothing \(window.libraryTitle.lowercased())", systemImage: window.systemImage)
            } description: {
                Text("No meetings were recorded \(window.libraryTitle.lowercased()). All Meetings lists every one.")
            }
        }
    }

    @ViewBuilder
    private func menu(for entry: NoteEntry) -> some View {
        if entry.canSummarize {
            Button(entry.primaryActionLabel, systemImage: entry.hasSummary ? "doc.text" : "sparkles") {
                actions.primary(entry)
            }
            .disabled(!entry.hasSummary && settings.summariesOff)
            if entry.hasSummary {
                Button("Re-summarize", systemImage: "arrow.clockwise") { actions.summarize(entry) }
                    .disabled(settings.summariesOff)
            }
            Divider()
        }
        Button("Quick Look Transcript", systemImage: "eye") { actions.preview(entry) }
        Button("Reveal Transcript in Finder", systemImage: "folder") { actions.reveal(entry) }
    }

    /// The single meeting a context menu or primary action applies to. The list
    /// is single-selection, so a set holds at most one id.
    private func entry(for ids: Set<NoteEntry.ID>) -> NoteEntry? {
        guard let id = ids.first else { return nil }
        return model.entries.first { $0.id == id }
    }

    /// A short "N meetings" label.
    private func meetingCount(_ count: Int) -> String {
        count == 1 ? "1 meeting" : "\(count) meetings"
    }

    /// The window subtitle: the shown count, and the filter when it is on.
    private func subtitle(_ count: Int) -> String {
        model.listScope == .noSummary ? "\(meetingCount(count)) with no summary" : meetingCount(count)
    }
}

/// What can be done with one meeting, shared by its row, the list's context
/// menu, and its accessibility actions so they always do the same thing.
@MainActor
struct NoteActions {
    let model: NotesBrowserModel
    let settings: SummarizationSettingsModel
    /// Shows the meeting's transcript in Quick Look. The list owns the preview
    /// state, so it supplies this.
    let preview: (NoteEntry) -> Void

    /// Open the summary when there is one, otherwise create it. Nothing for the
    /// meeting being recorded: its summary would be a partial note. With
    /// summaries off, Return still reaches the pipeline, which says why.
    func primary(_ entry: NoteEntry) {
        guard entry.canSummarize else { return }
        if entry.hasSummary, let note = model.noteURL(for: entry) {
            NoteOpener.openPromptingIfNeeded(
                note: note,
                editorAppPath: settings.notesEditorAppPath,
                shouldPrompt: settings.shouldPromptForEditor,
                persistApp: { settings.setNotesEditorApp($0) }
            )
        } else {
            summarize(entry)
        }
    }

    func summarize(_ entry: NoteEntry) {
        Task { await model.summarize(entry) }
    }

    func reveal(_ entry: NoteEntry) {
        if FileManager.default.fileExists(atPath: entry.transcriptURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([entry.transcriptURL])
        }
    }
}

/// A compact row of headline numbers: meetings, total and average time, and
/// how many still need a summary. Each tile carries a soft tint and a tinted
/// symbol for identity; the numbers and labels stay in text colors. Meetings
/// and No summary are one choice of list: the selected one is highlighted, and
/// clicking either shows its meetings.
private struct StatsStrip: View {
    let stats: NoteStats
    @Binding var scope: NotesBrowserModel.ListScope

    var body: some View {
        HStack(spacing: 8) {
            StatTile(
                label: "Meetings",
                systemImage: "person.2.fill",
                value: "\(stats.count)",
                tint: .blue,
                selection: ScopeSelection(scope: $scope, value: .all, help: "Show all meetings")
            )
            StatTile(label: "Total time", systemImage: "clock.fill", value: duration(stats.totalDuration), tint: .indigo)
            StatTile(
                label: "Average",
                systemImage: "timer",
                value: stats.averageDuration.map(duration) ?? "None",
                tint: .teal
            )
            StatTile(
                label: "No summary",
                systemImage: "sparkles",
                value: "\(stats.unsummarized)",
                tint: .orange,
                selection: ScopeSelection(scope: $scope, value: .noSummary, help: "Show only meetings with no summary")
            )
        }
    }

    private func duration(_ interval: TimeInterval) -> String {
        NotesBrowserModel.durationLabel(interval) ?? "0m"
    }
}

/// A stat tile's place in the list scope choice: which scope it selects.
private struct ScopeSelection {
    @Binding var scope: NotesBrowserModel.ListScope
    let value: NotesBrowserModel.ListScope
    let help: String
    var isSelected: Bool { scope == value }
}

/// One stat. With a `selection` it is one of the list scope buttons, like a
/// segment: hover lifts its tint, and while selected it is tinted more strongly
/// and outlined. Clicking it selects its scope; it never turns itself off.
private struct StatTile: View {
    let label: String
    let systemImage: String
    let value: String
    let tint: Color
    var selection: ScopeSelection?
    @State private var hovering = false

    var body: some View {
        if let selection {
            Button { selection.scope = selection.value } label: { face(on: selection.isSelected) }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .help(selection.help)
                .accessibilityLabel(label)
                .accessibilityValue(value)
                .accessibilityAddTraits(selection.isSelected ? .isSelected : [])
                .accessibilityHint(selection.help)
        } else {
            face(on: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .accessibilityValue(value)
        }
    }

    private func face(on: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(value)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if on {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(on ? 0.16 : hovering ? 0.10 : 0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(tint.opacity(on ? 0.55 : 0.12))
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// A week's header: the relative label or date range, its secondary detail on
/// the same line, and the week's meeting count on the trailing edge.
private struct WeekHeader: View {
    let section: NoteSection
    let count: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(section.title)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(section.subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(count)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 10)
        .padding(.bottom, 2)
    }
}

/// One meeting: a date tile, the title over one metadata line, and a single
/// trailing control. The control doubles as the summary state: a purple Summary
/// pill when a note exists, a neutral Summarize button when not.
private struct NoteRow: View {
    let entry: NoteEntry
    let actions: NoteActions
    let isSummarizing: Bool
    /// False for a meeting on the same day as the one above it, so a busy day
    /// shows its date once. The tile's space is kept so titles stay aligned.
    let showsDate: Bool

    var body: some View {
        HStack(spacing: 12) {
            DateTile(date: entry.date)
                .opacity(showsDate ? 1 : 0)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(metadata)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .layoutPriority(1)
            Spacer(minLength: 12)
            // The fixed-width transcript button sits last, so it forms one
            // aligned column whatever the width of the summary control.
            HStack(spacing: 6) {
                trailing
                Button { actions.preview(entry) } label: {
                    Label("Transcript", systemImage: "doc.text.magnifyingglass")
                        .labelStyle(.iconOnly)
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Quick Look the transcript (Space)")
            }
            .fixedSize()
        }
        .padding(.vertical, 4)
        // Combine the row into one accessibility element so the custom actions
        // below attach to a real element. Without this the container is not an
        // element, VoiceOver navigates the loose children instead, and the named
        // actions have nothing to hang off.
        .accessibilityElement(children: .combine)
        .accessibilityValue(entry.summaryStatusLabel)
        // The same actions the context menu offers: none that summarize while
        // the meeting is being recorded or summaries are off, and Re-summarize
        // only with a summary.
        .accessibilityActions {
            if entry.canSummarize {
                if entry.hasSummary || !actions.settings.summariesOff {
                    Button(entry.primaryActionLabel) { actions.primary(entry) }
                }
                if entry.hasSummary && !actions.settings.summariesOff {
                    Button("Re-summarize") { actions.summarize(entry) }
                }
            }
            Button("Quick Look Transcript") { actions.preview(entry) }
            Button("Reveal Transcript") { actions.reveal(entry) }
        }
    }

    /// Platform, start time, and length on one quiet line. The date tile and the
    /// week header already carry the day.
    private var metadata: String {
        var parts = [entry.platform, entry.date.formatted(date: .omitted, time: .shortened)]
        if let duration = entry.duration, let label = NotesBrowserModel.durationLabel(duration) {
            parts.append(label)
        }
        return parts.joined(separator: " \u{00B7} ")
    }

    @ViewBuilder
    private var trailing: some View {
        if entry.isRecording {
            // Red, as `CapturePillState.recording` colors the capsule's dot. Not
            // a button: there is nothing to do with a meeting until it ends.
            HStack(spacing: 6) {
                PulsingDot(color: .red, pulsing: true)
                Text("Recording")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .help("Steno is recording this meeting. Summarize it after it ends.")
        } else if isSummarizing {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Summarizing\u{2026}")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Summarizing \(entry.title)")
        } else if entry.hasSummary {
            Button { actions.primary(entry) } label: {
                Label("Summary", systemImage: "doc.text.fill")
            }
            .buttonStyle(SummaryPillStyle())
            .help("Open the summary (Return)")
        } else {
            Button { actions.primary(entry) } label: {
                Label("Summarize", systemImage: "sparkles")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(actions.settings.summariesOff)
            .help(actions.settings.summariesOff ? SummarizationSettingsModel.offHelp : "Summarize this meeting (Return)")
        }
    }
}

/// The meeting's day as a small calendar tile: the weekday over the day number.
private struct DateTile: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(date.formatted(.dateTime.day()))
                .font(.title3.weight(.medium))
                .monospacedDigit()
        }
        .frame(width: 38, height: 38)
        .background(.quaternary.opacity(0.7), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// A soft purple capsule for the summary-ready state. A custom style because a
/// bordered button would read as one more gray button in the column; the tint
/// marks the meetings that already have a note. Over a selected row (increased
/// background prominence) it switches to the selection's text color so it never
/// sits purple on purple.
private struct SummaryPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SummaryPill(configuration: configuration)
    }

    private struct SummaryPill: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.backgroundProminence) private var prominence
        @State private var hovering = false

        var body: some View {
            let onSelection = prominence == .increased
            let ink = onSelection ? AnyShapeStyle(Color(nsColor: .alternateSelectedControlTextColor)) : AnyShapeStyle(.tint)
            configuration.label
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(ink.opacity(configuration.isPressed ? 0.26 : hovering ? 0.18 : 0.12), in: Capsule())
                .contentShape(Capsule())
                .onHover { hovering = $0 }
        }
    }
}

/// Banners above the list, shown only for states that need the user: missing
/// Accessibility access, a summary that failed, was cut off, or has no
/// provider, and a Summarize press while summaries are off. Progress
/// and success show on the meeting's row instead, so a finished run leaves no bar
/// behind.
private struct NotesBanners: View {
    let app: AppModel
    let status: SummarizationCoordinator.Status
    /// The failure the user closed, so it stays closed until a different status.
    @State private var dismissed: SummarizationCoordinator.Status?

    var body: some View {
        VStack(spacing: 8) {
            if app.engine.phase == .needsPermission {
                Banner(
                    title: "Steno can\u{2019}t see your meetings",
                    message: PermissionText.notesBanner(adHoc: app.isAdHocSigned),
                    systemImage: "lock.shield.fill",
                    tint: .orange
                ) {
                    Button("Grant Access\u{2026}") { app.engine.requestPermission() }
                        .buttonStyle(.borderedProminent)
                }
            }
            if status != dismissed {
                switch status {
                case .failed(let reason):
                    Banner(
                        title: "Summary failed",
                        message: reason,
                        systemImage: "exclamationmark.triangle.fill",
                        tint: .orange
                    ) {
                        dismissButton
                    }
                case .skipped(SummarizationCoordinator.offSkipReason):
                    // Return on a meeting with no summary still reaches the
                    // pipeline while off; say why nothing happened.
                    Banner(
                        title: SummarizationCoordinator.offSkipReason,
                        message: "Turn them on in Settings to summarize meetings.",
                        systemImage: "sparkles",
                        tint: .secondary
                    ) {
                        Button("Open Settings\u{2026}") {
                            app.settingsCategory = .general
                            app.surface = .settings
                        }
                        dismissButton
                    }
                case .done(_, cutOffAt: let tokens?):
                    // The note is written but stopped at the output limit.
                    Banner(
                        title: "Note is incomplete",
                        message: SummarizationCoordinator.cutOffDetail(tokens),
                        systemImage: "text.badge.xmark",
                        tint: .orange
                    ) {
                        Button("Open Settings\u{2026}") { app.showProviderSettings() }
                        dismissButton
                    }
                case .notConfigured:
                    Banner(
                        title: "Summaries need a provider",
                        message: "Add a provider key or sign in to a provider to create summaries.",
                        systemImage: "key.fill",
                        tint: .orange
                    ) {
                        // Settings is a page in this window; a SettingsLink
                        // needs a Settings scene, which Steno does not have.
                        Button("Open Settings\u{2026}") { app.showProviderSettings() }
                        dismissButton
                    }
                default:
                    EmptyView()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, hasBanner ? 8 : 0)
        // A new run clears the dismissal, so a later failure (even with the
        // same reason) shows again.
        .onChange(of: status) { _, _ in dismissed = nil }
    }

    private var hasBanner: Bool {
        if app.engine.phase == .needsPermission { return true }
        guard status != dismissed else { return false }
        switch status {
        case .failed, .notConfigured, .skipped(SummarizationCoordinator.offSkipReason), .done(_, cutOffAt: .some): return true
        default: return false
        }
    }

    private var dismissButton: some View {
        Button {
            dismissed = status
        } label: {
            Label("Dismiss", systemImage: "xmark")
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .help("Dismiss")
    }
}

/// A rounded, lightly tinted notice with a symbol, a title, a message, and its
/// actions on the trailing edge.
private struct Banner<Actions: View>: View {
    let title: String
    let message: String
    let systemImage: String
    let tint: Color
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 12)
            actions
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.2))
        }
        .accessibilityElement(children: .contain)
    }
}
