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
}
#endif
