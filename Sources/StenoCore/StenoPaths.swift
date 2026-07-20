import Foundation

/// The single per-user base directory for all of Steno's persistent data.
///
/// Steno keeps transcripts, summaries, and its settings together under one hidden
/// folder in the user's home directory (`~/.steno`), rather than scattering them in
/// the macOS Application Support directory. This keeps the data in one place that is
/// easy to reach from a terminal and clearly separate from the app bundle, so it is
/// untouched by reinstalling or deleting the app. The individual stores create their
/// own subdirectories on demand; this type only resolves the path.
enum StenoPaths {
    /// The base directory, `~/.steno`. Resolved from the current user's home
    /// directory; not created here, since the stores that write create it lazily.
    static func baseDirectory(fileManager: FileManager = .default) -> URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".steno", isDirectory: true)
    }
}
