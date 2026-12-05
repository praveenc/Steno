import Foundation

/// Summarizes a meeting by delegating to the local `kiro-cli` command-line tool.
///
/// Authentication is owned entirely by kiro-cli's own login (a Builder ID or an
/// internal sign-in), so Steno stores no secret for this provider. Steno builds
/// the same summarization prompt the HTTP providers use, runs
/// `kiro-cli chat --no-interactive --agent steno-summarizer --model <alias> --trust-tools=`
/// with the prompt on stdin, strips the terminal control sequences kiro-cli prints, and decodes the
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
/// Steno names its own agent rather than relying on kiro-cli's default. Under the
/// v3 agent engine (kiro-cli 2.29, `chat.agentEngine = v3`) the default agent
/// fails to resolve in a non-interactive run ("agent \"default\" not found") and
/// kiro-cli exits 4, so every summary failed. The agent is a workspace agent with
/// no tools and no MCP servers, written into `workingDirectory` before each run;
/// both the v2 and v3 engines load it. Steno passes no `--require-mcp-startup`
/// because it has no MCP surface.
struct KiroCLIProvider: SummarizationProvider {
    let binaryPath: String
    let model: String
    let extraArguments: [String]
    /// Whether a path is an executable file. Injectable so the missing-binary
    /// path is testable without touching the real file system.
    let isExecutable: @Sendable (String) -> Bool
    /// Runs kiro-cli: executable, arguments, and the bytes for its stdin.
    let runProcess: @Sendable (String, [String], Data?) async throws -> Data

    /// Kiro summary generation can legitimately take several minutes for long
    /// transcripts. Keep it bounded, but do not reuse the short helper timeout.
    static let summarizationTimeout: TimeInterval = 20 * 60

    /// The default kiro-cli model alias. This is a kiro-cli alias, not a Bedrock
    /// model id.
    static let defaultModel = "claude-opus-5.5"

    /// The earlier default kiro-cli models. The migration in
    /// `SummarizationSettings.normalized()` bumps a configuration still on one
    /// of these untouched old defaults up to `defaultModel`, so upgrading the
    /// app upgrades an unchanged model choice. A model the user picked is never
    /// touched.
    static let previousDefaultModels: Set<String> = ["claude-sonnet-4.6", "claude-opus-4.6"]

    /// The workspace agent Steno runs kiro-cli with. See `agentDefinition`.
    static let agentName = "steno-summarizer"

    /// A tool-less agent: no tools, nothing auto-approved, no MCP servers, and
    /// file reads denied, so the model answers from the prompt and can touch
    /// nothing. kiro-cli 3.5's agent auto-upgrade rewrites an agent with no
    /// permission rules (adding an fs_read allow for `./**`) and leaves a `.bak`
    /// beside it on every run; one deny rule is a form it leaves alone.
    static let agentDefinition = """
        {
          "name": "\(agentName)",
          "description": "Steno meeting summarizer: answers from the prompt only, with no tools",
          "tools": [],
          "allowedTools": [],
          "permissions": {
            "rules": [
              {
                "capability": "fs_read",
                "match": ["**"],
                "effect": "deny"
              }
            ]
          }
        }
        """

    init(
        model: String,
        binaryPath: String? = nil,
        extraArguments: [String] = [],
        isExecutable: @escaping @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) },
        runProcess: @escaping @Sendable (String, [String], Data?) async throws -> Data = KiroCLIProvider.runProcessDefault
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
        // The prompt goes on stdin: an argument is capped by ARG_MAX (1 MiB, so
        // a long meeting failed with E2BIG) and is visible to every process via ps.
        let prompt = SummaryPrompt.instruction() + "\n\n" + SummaryPrompt.userContent(request)
        let arguments = [
            "chat",
            "--no-interactive",
            "--agent", KiroCLIProvider.agentName,
            "--model", model,
            "--trust-tools="
        ] + extraArguments

        let data: Data
        do {
            data = try await runProcess(binaryPath, arguments, Data(prompt.utf8))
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
    /// minimal PATH, so the toolbox fallback matters. A launcher script found
    /// either way is followed to the executable it runs (see `bypassLauncher`).
    static func resolveBinaryPath(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fileManager: FileManager = .default
    ) -> String {
        if let path = environment["PATH"] {
            for dir in path.split(separator: ":") where !dir.isEmpty {
                let candidate = "\(dir)/kiro-cli"
                if fileManager.isExecutableFile(atPath: candidate) {
                    return bypassLauncher(candidate, environment: environment, fileManager: fileManager)
                }
            }
        }
        let toolbox = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".toolbox/bin/kiro-cli").path
        if fileManager.isExecutableFile(atPath: toolbox) {
            return bypassLauncher(toolbox, environment: environment, fileManager: fileManager)
        }
        return "kiro-cli"
    }

    /// The kiro-cli executable behind a launcher script, or `path` unchanged.
    ///
    /// The toolbox's `kiro-cli` is a bash shim in `<bundle>/sandbox/` that sets
    /// `KIRO_CLI_PATH` to `<bundle>/kiro-cli` (unless already set to an
    /// executable) and re-runs through `aim sandbox`. The sandbox rewrites
    /// Steno's agent file to add its credentials MCP server and saves a `.bak`
    /// each run, so the tool-less agent never reaches kiro-cli as written. This
    /// computes the same target the shim does and runs it directly.
    static func bypassLauncher(
        _ path: String,
        environment: [String: String],
        fileManager: FileManager = .default
    ) -> String {
        guard let handle = FileHandle(forReadingAtPath: path) else { return path }
        let head = (try? handle.read(upToCount: 2)) ?? Data()
        try? handle.close()
        guard head == Data("#!".utf8) else { return path }
        if let override = environment["KIRO_CLI_PATH"], fileManager.isExecutableFile(atPath: override) {
            return override
        }
        let script = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        let bundled = script.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("kiro-cli").path
        return fileManager.isExecutableFile(atPath: bundled) ? bundled : path
    }

    /// A neutral, Steno-owned working directory for the kiro-cli subprocess.
    ///
    /// A Finder-launched app inherits an arbitrary working directory (often `/`),
    /// and kiro-cli discovers project-level `.kiro` configuration and chat sessions
    /// relative to its working directory. Anchoring the subprocess to an empty
    /// folder inside `~/.steno` keeps that discovery deterministic (no stray tools
    /// or MCP servers pulled in from wherever the app launched) and keeps any
    /// unexpected write inside Steno's own unprotected directory rather than a
    /// TCC-protected user folder such as Downloads. It also holds Steno's
    /// workspace agent (`.kiro/agents/steno-summarizer.json`), rewritten on every
    /// run so a stale or edited copy cannot grant tools. Falls back to the system
    /// temporary directory if the folder cannot be created.
    static func workingDirectory(
        baseDirectory: URL = StenoPaths.baseDirectory(),
        fileManager: FileManager = .default
    ) -> URL {
        let dir = baseDirectory.appendingPathComponent(".kiro-cwd", isDirectory: true)
        let agents = dir.appendingPathComponent(".kiro/agents", isDirectory: true)
        do {
            try fileManager.createDirectory(at: agents, withIntermediateDirectories: true)
            let file = agents.appendingPathComponent("\(agentName).json")
            let wanted = Data(agentDefinition.utf8)
            if fileManager.contents(atPath: file.path) != wanted {
                try wanted.write(to: file, options: .atomic)
            }
            return dir
        } catch {
            return fileManager.temporaryDirectory
        }
    }

    static func timeoutError(seconds: TimeInterval) -> SummarizationError {
        .noAccess(
            "kiro-cli summarization timed out after \(Int(seconds / 60)) minutes and was stopped. Retry the summary."
        )
    }

    /// Run kiro-cli and return its stdout, bounded so a hung child fails one job
    /// instead of stalling the single-flight summarization queue forever. A
    /// nonzero exit becomes a no-access error that carries neither stderr nor
    /// the prompt.
    static let runProcessDefault = runProcess(timeout: summarizationTimeout)

    /// The same runner with a caller-chosen deadline and timeout message, for
    /// short calls such as listing models.
    static func runProcess(
        timeout: TimeInterval,
        timeoutError: @escaping @Sendable (TimeInterval) -> SummarizationError = KiroCLIProvider.timeoutError
    ) -> @Sendable (String, [String], Data?) async throws -> Data {
        { executable, arguments, input in
            try await SubprocessRunner.run(
                executable: executable,
                arguments: arguments,
                currentDirectory: KiroCLIProvider.workingDirectory(),
                input: input,
                timeout: timeout,
                timeoutError: timeoutError,
                failure: { status, _ in
                    // stderr is dropped, not clipped: this message reaches the UI and
                    // the permanent summarization log, and a CLI can print anything
                    // there (a token, a path, a prompt echo).
                    SummarizationError.noAccess(
                        "kiro-cli exited \(status). "
                        + "If you are not signed in, run kiro-cli login; otherwise run it in a terminal to see its output."
                    )
                }
            )
        }
    }
}
