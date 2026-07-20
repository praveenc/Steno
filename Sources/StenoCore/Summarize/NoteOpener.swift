import Foundation

/// Decides how to open a note file from the Notes list, honoring the user's
/// configured editor application when one is set and available.
///
/// The resolution is pure so it can be unit tested without AppKit; the side
/// effecting `open(...)` maps the decision onto `NSWorkspace`.
enum NoteOpener {
    /// What opening a note should do.
    enum Action: Equatable {
        /// The note file does not exist; do nothing.
        case none
        /// Open the note file with a specific application bundle.
        case openWith(app: URL, file: URL)
        /// Open the note file with the system default handler.
        case openDefault(file: URL)
    }

    /// Decide how to open `note`.
    ///
    /// - A missing note file resolves to `.none`.
    /// - A non-blank `editorAppPath` whose application exists resolves to
    ///   `.openWith`.
    /// - Everything else (no preference, blank preference, or a preferred app
    ///   that no longer exists) falls back to `.openDefault` so a stale or empty
    ///   setting never blocks opening the note.
    static func resolve(
        note: URL,
        editorAppPath: String?,
        fileExists: (URL) -> Bool,
        appExists: (URL) -> Bool
    ) -> Action {
        guard fileExists(note) else { return .none }
        if let path = editorAppPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !path.isEmpty {
            let app = URL(fileURLWithPath: path)
            if appExists(app) {
                return .openWith(app: app, file: note)
            }
        }
        return .openDefault(file: note)
    }

    /// A human display name for an application at `path`, e.g. `/Applications/TextEdit.app`
    /// becomes `TextEdit`.
    static func appDisplayName(forPath path: String) -> String {
        URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }
}


#if canImport(AppKit)
import AppKit
import UniformTypeIdentifiers

extension NoteOpener {
    /// Open `note` on screen, honoring the configured `editorAppPath` when set
    /// and available, otherwise using the system default handler. A missing note
    /// file is a no-op.
    @MainActor
    static func open(
        note: URL,
        editorAppPath: String?,
        fileManager: FileManager = .default
    ) {
        let action = resolve(
            note: note,
            editorAppPath: editorAppPath,
            fileExists: { fileManager.fileExists(atPath: $0.path) },
            appExists: { fileManager.fileExists(atPath: $0.path) }
        )
        switch action {
        case .none:
            break
        case let .openWith(app, file):
            NSWorkspace.shared.open(
                [file],
                withApplicationAt: app,
                configuration: NSWorkspace.OpenConfiguration()
            )
        case let .openDefault(file):
            NSWorkspace.shared.open(file)
        }
    }

    /// Present an app chooser (Applications folder, .app bundles only) and
    /// return the selected application, or nil when the user cancels.
    @MainActor
    static func promptForEditorApp() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Choose"
        panel.message = "Choose the app to open your notes with. Steno remembers this; change it later in Settings."
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// Open `note`, prompting once for an app when `shouldPrompt` is true and
    /// persisting the choice through `persistApp`. Cancelling the prompt opens
    /// nothing, so a note is never forced into an unwanted default handler. When
    /// `shouldPrompt` is false, open with `editorAppPath` (or the system default
    /// when it is nil). A missing note file is a no-op.
    @MainActor
    static func openPromptingIfNeeded(
        note: URL,
        editorAppPath: String?,
        shouldPrompt: Bool,
        persistApp: (String) -> Void,
        fileManager: FileManager = .default
    ) {
        guard fileManager.fileExists(atPath: note.path) else { return }
        if shouldPrompt {
            guard let chosen = promptForEditorApp() else { return }
            persistApp(chosen.path)
            open(note: note, editorAppPath: chosen.path, fileManager: fileManager)
        } else {
            open(note: note, editorAppPath: editorAppPath, fileManager: fileManager)
        }
    }
}
#endif
