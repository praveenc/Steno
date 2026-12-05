import Foundation

/// Runs an external process with a bounded timeout and returns its stdout.
///
/// Both the local kiro-cli provider and the AWS `credential_process` path shell
/// out to a child process. Without a deadline a hung child (a stuck auth prompt,
/// a wedged network call, a helper waiting on input) blocks forever, and because
/// summarization is single-flight, one hung child stalls the whole queue. This
/// runner terminates a child that exceeds `timeout` and throws, so a hang fails
/// one job instead of freezing summarization until relaunch.
///
/// The blocking work runs off the main thread inside a continuation. stderr is
/// drained on its own queue so a large error stream cannot deadlock the stdout
/// read. The continuation is resumed exactly once, guarded by an atomic flag, so
/// a race between a natural exit and the watchdog cannot double-resume.
enum SubprocessRunner {
    /// The default timeout, for short-lived helpers such as credential_process.
    /// kiro-cli summarization passes its own longer deadline
    /// (`KiroCLIProvider.summarizationTimeout`). This is a safety net for a
    /// truly stuck child, not a tight SLA.
    static let defaultTimeout: TimeInterval = 180

    /// A holder for bytes written on one queue and read on another, gated by a
    /// DispatchGroup so the write happens-before the read.
    private final class DataBox: @unchecked Sendable {
        var data = Data()
    }

    /// Ensures the continuation is resumed exactly once across the natural-exit
    /// and watchdog paths.
    private final class ResumeOnce: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        /// Returns true for the first caller only.
        func claim() -> Bool {
            lock.lock(); defer { lock.unlock() }
            if done { return false }
            done = true
            return true
        }
    }

    /// How a nonzero exit is turned into an error, so each caller keeps its own
    /// message (kiro-cli vs credential_process) and its stderr snippet.
    typealias FailureBuilder = @Sendable (_ status: Int32, _ stderr: String) -> Error

    /// Run `executable` with `arguments`, optionally in `currentDirectory`, and
    /// return stdout. When `input` is set it is written to the child's stdin,
    /// which carries any size, unlike an argument (capped by ARG_MAX). Throws
    /// `timeoutError` if the child does not exit within `timeout`; throws
    /// `failure(status, stderr)` on a nonzero exit. `onStderrDrained` is called
    /// when the stderr reader ends, so a test can prove no reader stays blocked.
    static func run(
        executable: String,
        arguments: [String],
        currentDirectory: URL? = nil,
        input: Data? = nil,
        timeout: TimeInterval = defaultTimeout,
        timeoutError: @escaping @Sendable (TimeInterval) -> Error,
        failure: @escaping FailureBuilder,
        onStderrDrained: (@Sendable () -> Void)? = nil
    ) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                if let currentDirectory { process.currentDirectoryURL = currentDirectory }
                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe
                let inPipe = input.map { _ in Pipe() }
                if let inPipe { process.standardInput = inPipe }

                let errorBox = DataBox()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global(qos: .utility).async {
                    errorBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                    onStderrDrained?()
                }

                do {
                    try process.run()
                } catch {
                    // A launched Process closes the child's pipe ends in Steno;
                    // a failed launch does not, so the stderr reader would wait
                    // forever on a write end only Steno holds. Close them here.
                    try? errPipe.fileHandleForWriting.close()
                    try? outPipe.fileHandleForWriting.close()
                    try? inPipe?.fileHandleForReading.close()
                    group.wait()
                    continuation.resume(throwing: error)
                    return
                }

                // Write stdin on its own queue so a child that writes output
                // before it finishes reading cannot deadlock against this write.
                // F_SETNOSIGPIPE turns a child that exits unread into EPIPE, not
                // a SIGPIPE that kills Steno; the exit status decides the outcome.
                if let input, let inPipe {
                    let writer = inPipe.fileHandleForWriting
                    _ = fcntl(writer.fileDescriptor, F_SETNOSIGPIPE, 1)
                    DispatchQueue.global(qos: .utility).async {
                        try? writer.write(contentsOf: input)
                        try? writer.close()
                    }
                }

                let resume = ResumeOnce()

                // Watchdog: if the child outlives the timeout, terminate it. Its
                // pipe ends then close, so the reads below unblock, and we resume
                // with a timeout error (first claimant wins).
                let watchdog = DispatchWorkItem {
                    guard resume.claim() else { return }
                    process.terminate()
                    // Fall back to SIGKILL if it ignores SIGTERM shortly after.
                    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2) {
                        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                    }
                    continuation.resume(throwing: timeoutError(timeout))
                }
                DispatchQueue.global(qos: .userInitiated)
                    .asyncAfter(deadline: .now() + timeout, execute: watchdog)

                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                group.wait()
                watchdog.cancel()

                // If the watchdog already fired and claimed the resume, stop.
                guard resume.claim() else { return }

                guard process.terminationStatus == 0 else {
                    let errText = String(data: errorBox.data, encoding: .utf8) ?? ""
                    continuation.resume(throwing: failure(process.terminationStatus, errText))
                    return
                }
                continuation.resume(returning: outData)
            }
        }
    }
}
