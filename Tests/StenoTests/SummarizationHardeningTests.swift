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
            notesDirectory: { summaries },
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
}
