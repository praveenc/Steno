import Foundation
import Testing
@testable import StenoCore

// Tests for the summarization hardening: a bounded subprocess timeout, queue
// dedup by URL, and shell-style credential_process tokenization.

@Suite("Subprocess timeout")
struct SubprocessTimeoutTests {
    @Test("A child that outlives the timeout is terminated and throws")
    func timesOut() async {
        // `sleep 30` would otherwise block far past the test; a 0.3s timeout must
        // terminate it and throw promptly.
        struct MarkerError: Error {}
        do {
            _ = try await SubprocessRunner.run(
                executable: "/bin/sleep",
                arguments: ["30"],
                timeout: 0.3,
                timeoutError: { _ in MarkerError() },
                failure: { _, _ in MarkerError() }
            )
            Issue.record("expected a timeout error, but the call returned")
        } catch is MarkerError {
            // Expected: the watchdog fired and threw the timeout error.
        } catch {
            Issue.record("expected MarkerError, got \(error)")
        }
    }

    @Test("A fast child returns its stdout before the timeout")
    func fastChildSucceeds() async throws {
        let data = try await SubprocessRunner.run(
            executable: "/bin/echo",
            arguments: ["hello"],
            timeout: 5,
            timeoutError: { _ in SummarizationError.noAccess("timeout") },
            failure: { status, err in SummarizationError.noAccess("exit \(status): \(err)") }
        )
        #expect(String(data: data, encoding: .utf8) == "hello\n")
    }

    @Test("Input larger than ARG_MAX reaches the child on stdin")
    func largeInputOnStdin() async throws {
        // 2 MB is twice macOS's 1 MiB ARG_MAX, which an argument cannot carry.
        let input = Data(repeating: UInt8(ascii: "x"), count: 2_000_000)
        let data = try await SubprocessRunner.run(
            executable: "/bin/cat",
            arguments: [],
            input: input,
            timeout: 10,
            timeoutError: { _ in SummarizationError.noAccess("timeout") },
            failure: { status, _ in SummarizationError.noAccess("exit \(status)") }
        )
        #expect(data == input)
    }

    @Test("A child that exits without reading its input does not take Steno down")
    func unreadInputIsHarmless() async throws {
        // Without F_SETNOSIGPIPE the writer would raise SIGPIPE and kill the test process.
        let data = try await SubprocessRunner.run(
            executable: "/bin/echo",
            arguments: ["done"],
            input: Data(repeating: 0, count: 2_000_000),
            timeout: 10,
            timeoutError: { _ in SummarizationError.noAccess("timeout") },
            failure: { status, _ in SummarizationError.noAccess("exit \(status)") }
        )
        #expect(String(data: data, encoding: .utf8) == "done\n")
    }

    @Test("A nonzero exit throws the failure error with stderr")
    func nonzeroExitThrows() async {
        do {
            _ = try await SubprocessRunner.run(
                executable: "/bin/sh",
                arguments: ["-c", "echo oops 1>&2; exit 3"],
                timeout: 5,
                timeoutError: { _ in SummarizationError.noAccess("timeout") },
                failure: { status, err in
                    SummarizationError.noAccess("exit \(status): \(err.trimmingCharacters(in: .whitespacesAndNewlines))")
                }
            )
            Issue.record("expected a failure error")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("exit 3"))
            #expect(message.contains("oops"))
        } catch {
            Issue.record("unexpected error \(error)")
        }
    }
}

/// The production failure builders drop the child's stderr. The message they
/// build goes to the UI and to the permanent summarization log, and a credential
/// helper or a CLI can print a secret to stderr, so the payload must never be
/// carried through, not even a prefix of it. Each test runs the real shipped
/// closure against a real child that prints a marker to stderr and exits nonzero.
@Suite("Subprocess failure text redaction")
struct SubprocessFailureRedactionTests {
    private let marker = "SECRET-STDERR-PAYLOAD-7f3a"

    @Test("credential_process failures carry the exit status and not stderr")
    func credentialProcessRedacts() async {
        do {
            _ = try await AWSCredentialResolver.runProcessDefault(
                "/bin/sh", ["-c", "echo \(marker) 1>&2; exit 3"]
            )
            Issue.record("expected a failure error")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("exited 3"))
            #expect(!message.contains(marker))
            #expect(!message.contains("SECRET"))
        } catch {
            Issue.record("unexpected error \(error)")
        }
    }

    @Test("kiro-cli failures carry the exit status and the login hint, not stderr")
    func kiroRedacts() async {
        do {
            _ = try await KiroCLIProvider.runProcessDefault(
                "/bin/sh", ["-c", "echo \(marker) 1>&2; exit 4"], nil
            )
            Issue.record("expected a failure error")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("exited 4"))
            #expect(message.contains("kiro-cli login"))
            #expect(!message.contains(marker))
            #expect(!message.contains("SECRET"))
        } catch {
            Issue.record("unexpected error \(error)")
        }
    }

    @Test("the model list uses its own short deadline, not the summary one")
    func modelListTimeout() async {
        #expect(ModelCatalog.listTimeout < KiroCLIProvider.summarizationTimeout)
        do {
            _ = try await KiroCLIProvider.runProcess(timeout: 0.2)("/bin/sleep", ["5"], nil)
            Issue.record("expected a timeout")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("timed out"))
        } catch {
            Issue.record("unexpected error \(error)")
        }
    }
}

@Suite("credential_process tokenization")
struct CredentialProcessTokenizeTests {
    @Test("Splits a plain command on whitespace")
    func plain() {
        #expect(AWSCredentialResolver.tokenize("aws-vault exec dev") == ["aws-vault", "exec", "dev"])
    }

    @Test("Keeps a double-quoted spaced path as one token")
    func quotedPath() {
        #expect(
            AWSCredentialResolver.tokenize("\"/Applications/My Tool/cred\" --profile dev")
                == ["/Applications/My Tool/cred", "--profile", "dev"]
        )
    }

    @Test("Keeps a single-quoted argument together")
    func quotedArg() {
        #expect(
            AWSCredentialResolver.tokenize("helper --json 'a b c'")
                == ["helper", "--json", "a b c"]
        )
    }

    @Test("Collapses runs of whitespace and trims edges")
    func extraWhitespace() {
        #expect(AWSCredentialResolver.tokenize("  a   b\tc  ") == ["a", "b", "c"])
    }

    @Test("Empty input yields no tokens")
    func empty() {
        #expect(AWSCredentialResolver.tokenize("   ").isEmpty)
    }
}

@Suite("Summarization queue dedup")
@MainActor
struct SummarizationDedupTests {
    private let longTranscript = String(
        repeating: "Alice: this is a line of meeting dialogue. ", count: 20
    )

    private func writeTranscript(_ text: String, in dir: URL, name: String) -> URL {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try? Data(text.utf8).write(to: url)
        return url
    }

    @Test("Re-triggering a transcript already in flight runs the pipeline once")
    func duplicateEnqueueRunsOnce() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir, name: "Zoom_m1_2026-07-18_10-00-00.txt")
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let tracker = ConcurrencyTracker()
        let coordinator = SummarizationCoordinator(
            settingsProvider: { .defaults },
            keyResolver: KeyResolver(environment: ["AWS_BEARER_TOKEN_BEDROCK": "tok"], secrets: FakeSecrets(values: [:])),
            transport: FakeTransport(json: "{}"),
            notesDirectory: { _ in summaries },
            logsDirectory: { summaries.appendingPathComponent("logs") }
        ) { _, _, _ in
            TrackingProvider(tracker: tracker, summary: MeetingSummary(title: "Weekly sync", overview: "x"))
        }

        let ctx = MeetingContext(title: "Weekly sync", platform: "Zoom", date: Date())
        // Fire the same transcript three times concurrently. The first is enqueued
        // and drains; the other two see it running or pending and are dropped.
        async let a: Void = coordinator.summarize(url: transcript, context: ctx)
        async let b: Void = coordinator.summarize(url: transcript, context: ctx)
        async let c: Void = coordinator.summarize(url: transcript, context: ctx)
        _ = await (a, b, c)

        // The provider ran exactly once for the transcript.
        #expect(await tracker.maxObserved == 1)
        // And crucially only one invocation total, not three serialized ones.
        #expect(await tracker.totalEntered == 1)
    }

    // 2026-12-04: the duplicate-job check compared URLs with `==`, so the same
    // transcript named through a symlink or as /private/var vs /var queued twice
    // and billed the model twice. Every other match uses `sameFile`.
    @Test("The same transcript under different spellings enqueues once")
    func differentSpellingsRunOnce() async throws {
        for seed: UInt64 in 1...20 {
            var rng = SplitMix64(seed: seed)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let transcript = writeTranscript(longTranscript, in: dir, name: "Zoom_m\(seed)_2026-07-18_10-00-00.txt")
            let link = dir.appendingPathComponent("link-\(seed).txt")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: transcript)
            // The temp directory lives under /var, a symlink to /private/var.
            let resolved = transcript.resolvingSymlinksInPath()
            let unresolved = URL(fileURLWithPath: resolved.path.replacingOccurrences(of: "/private/var/", with: "/var/"))
            let spellings = [transcript, link, resolved, unresolved]
            let picks = (0..<Int.random(in: 2...6, using: &rng)).map { _ in spellings.randomElement(using: &rng)! }
            let distinct = Set(picks.map(\.path)).count

            let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
            let tracker = ConcurrencyTracker()
            let coordinator = SummarizationCoordinator(
                settingsProvider: { .defaults },
                keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets(values: [:])),
                transport: FakeTransport(json: "{}"),
                notesDirectory: { _ in summaries },
                logsDirectory: { summaries.appendingPathComponent("logs") }
            ) { _, _, _ in
                TrackingProvider(tracker: tracker, summary: MeetingSummary(title: "Weekly sync", overview: "x"))
            }
            let ctx = MeetingContext(title: "Weekly sync", platform: "Zoom", date: Date())
            await withTaskGroup(of: Void.self) { group in
                for url in picks { group.addTask { await coordinator.summarize(url: url, context: ctx) } }
            }
            let runs = await tracker.totalEntered
            #expect(runs == 1, "seed \(seed) spellings \(distinct) runs \(runs)")
        }
    }
}
