import Foundation

/// Summarizes a meeting by delegating to the local `kiro-cli` command-line tool.
///
/// Authentication is owned entirely by kiro-cli's own login (a Builder ID or an
/// internal sign-in), so Steno stores no secret for this provider. Steno builds
/// the same summarization prompt the HTTP providers use, runs
/// `kiro-cli chat --no-interactive --model <alias> --trust-tools= "<prompt>"`,
/// strips the terminal control sequences kiro-cli prints, and decodes the
/// resulting Markdown note into the shared `MeetingSummary`.
///
/// The summarization prompt inlines the full transcript as text, and Steno reads
/// the transcript and writes the note itself, so kiro-cli needs no tools at all.
/// `--trust-tools=` (an empty trust set) grants zero tools. That is both the
/// tightest possible scope and the reason `--no-interactive` never hangs: with no
/// tool to run there is no trust prompt to block on, and the model can never touch
/// the file system (this is what stopped the "access your Downloads folder"
/// prompt). The subprocess also runs in a neutral, Steno-owned working directory
/// (see `workingDirectory`) so kiro-cli discovers no project-level `.kiro` config
/// and any stray write stays inside `~/.steno`, never a protected user folder.
///
/// Unlike NoteBuddy, Steno passes no `--agent` or `--require-mcp-startup`: it has
/// no MCP surface, so the default agent handles a plain summarization prompt.
struct KiroCLIProvider: SummarizationProvider {
    let binaryPath: String
    let model: String
    let extraArguments: [String]
    /// Whether a path is an executable file. Injectable so the missing-binary
    /// path is testable without touching the real file system.
    let isExecutable: @Sendable (String) -> Bool
    let runProcess: @Sendable (String, [String]) async throws -> Data

    /// The default kiro-cli model alias. This is a kiro-cli alias, not a Bedrock
    /// model id.
    static let defaultModel = "claude-opus-4.6"

    /// The previous default kiro-cli model. The migration in
    /// `SummarizationSettings.normalized()` bumps a configuration still on this
    /// untouched old default up to `defaultModel`, so upgrading the app upgrades
    /// an unchanged model choice. A model the user picked is never touched.
    static let previousDefaultModel = "claude-sonnet-4.6"

    init(
        model: String,
        binaryPath: String? = nil,
        extraArguments: [String] = [],
        isExecutable: @escaping @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) },
        runProcess: @escaping @Sendable (String, [String]) async throws -> Data = KiroCLIProvider.runProcessDefault
    ) {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        self.model = trimmed.isEmpty ? KiroCLIProvider.defaultModel : trimmed
        self.binaryPath = binaryPath ?? KiroCLIProvider.resolveBinaryPath()
        self.extraArguments = extraArguments
        self.isExecutable = isExecutable
        self.runProcess = runProcess
    }

    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
        guard isExecutable(binaryPath) else {
            throw SummarizationError.notConfigured(
                "kiro-cli was not found. Install it, or make sure it is on your PATH, "
                + "then select the kiro-cli provider again."
            )
        }
        let prompt = SummaryPrompt.instruction() + "\n\n" + SummaryPrompt.userContent(request)
        let arguments = [
            "chat",
            "--no-interactive",
            "--model", model,
            "--trust-tools="
        ] + extraArguments + [prompt]

        let data: Data
        do {
            data = try await runProcess(binaryPath, arguments)
        } catch let error as SummarizationError {
            throw error
        } catch {
            throw SummarizationError.noAccess(
                "kiro-cli failed: \(error.localizedDescription). "
                + "If you are not signed in, run kiro-cli login."
            )
        }

        let raw = String(data: data, encoding: .utf8) ?? ""
        let cleaned = KiroCLIProvider.stripTerminalControl(raw)
        return try SummaryDecoding.decodeSummary(fromModelText: cleaned)
    }

    // MARK: - Helpers

    /// Remove the ANSI CSI escape sequences and carriage returns kiro-cli prints
    /// for its terminal UI, so only the model text remains for JSON extraction.
    static func stripTerminalControl(_ text: String) -> String {
        let pattern = "\u{1B}\\[[0-9;]*[a-zA-Z]|\r"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
    }

    /// Resolve the kiro-cli binary: an executable found on PATH wins, then the
    /// standard toolbox location, else the bare name (which fails cleanly as a
    /// not-configured error at call time). A Finder-launched app inherits only a
    /// minimal PATH, so the toolbox fallback matters.
    static func resolveBinaryPath(fileManager: FileManager = .default) -> String {
        let env = ProcessInfo.processInfo.environment
        if let path = env["PATH"] {
            for dir in path.split(separator: ":") where !dir.isEmpty {
                let candidate = "\(dir)/kiro-cli"
                if fileManager.isExecutableFile(atPath: candidate) { return candidate }
            }
        }
        let toolbox = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".toolbox/bin/kiro-cli").path
        if fileManager.isExecutableFile(atPath: toolbox) { return toolbox }
        return "kiro-cli"
    }

    /// A neutral, Steno-owned working directory for the kiro-cli subprocess.
    ///
    /// A Finder-launched app inherits an arbitrary working directory (often `/`),
    /// and kiro-cli discovers project-level `.kiro` configuration and chat sessions
    /// relative to its working directory. Anchoring the subprocess to an empty
    /// folder inside `~/.steno` keeps that discovery deterministic (no stray tools
    /// or MCP servers pulled in from wherever the app launched) and keeps any
    /// unexpected write inside Steno's own unprotected directory rather than a
    /// TCC-protected user folder such as Downloads. Falls back to the system
    /// temporary directory if the folder cannot be created.
    static func workingDirectory(
        baseDirectory: URL = StenoPaths.baseDirectory(),
        fileManager: FileManager = .default
    ) -> URL {
        let dir = baseDirectory.appendingPathComponent(".kiro-cwd", isDirectory: true)
        do {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        } catch {
            return fileManager.temporaryDirectory
        }
    }

    /// A holder for stderr bytes written on one queue and read on another, gated
    /// by a DispatchGroup so the write happens-before the read.
    private final class DataBox: @unchecked Sendable {
        var data = Data()
    }

    /// Run kiro-cli and return its stdout. The blocking work runs off the main
    /// thread inside a continuation; stderr is drained on its own queue so a
    /// large error stream cannot deadlock the stdout read. A nonzero exit becomes
    /// a no-access error carrying a trimmed stderr snippet, never the prompt.
    static let runProcessDefault: @Sendable (String, [String]) async throws -> Data = { executable, arguments in
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                process.currentDirectoryURL = KiroCLIProvider.workingDirectory()
                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                let errorBox = DataBox()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global(qos: .utility).async {
                    errorBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                group.wait()

                guard process.terminationStatus == 0 else {
                    let errText = String(data: errorBox.data, encoding: .utf8) ?? ""
                    continuation.resume(
                        throwing: SummarizationError.noAccess(
                            "kiro-cli exited \(process.terminationStatus): "
                            + "\(String(errText.prefix(200))). If you are not signed in, run kiro-cli login."
                        )
                    )
                    return
                }
                continuation.resume(returning: outData)
            }
        }
    }
}
