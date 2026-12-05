import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: when `process.run()` threw (a missing executable), SubprocessRunner
// returned the error but its stderr reader thread blocked forever, because
// Steno still held the write end of the stderr pipe. Every failed launch leaked
// a blocked thread. These tests wait on the reader-finished callback with a
// deadline, so a leaked reader shows up as a timeout instead of a hang.

@Suite("Subprocess launch")
struct SubprocessLaunchTests {
    /// Signals once when the stderr reader ends; `wait` gives up after `seconds`.
    private final class DrainSignal: @unchecked Sendable {
        let semaphore = DispatchSemaphore(value: 0)
        func signal() { semaphore.signal() }
        func wait(seconds: Double) async -> Bool {
            let semaphore = semaphore
            return await withCheckedContinuation { continuation in
                DispatchQueue.global().async {
                    continuation.resume(returning: semaphore.wait(timeout: .now() + seconds) == .success)
                }
            }
        }
    }

    private struct LaunchMarker: Error {}

    private static let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789 _-.")

    private static func randomText(_ rng: inout SplitMix64) -> String {
        String((0..<Int.random(in: 0...200, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! })
    }

    /// Run `executable`; return the stdout, or the thrown error.
    private func run(
        _ executable: String, _ arguments: [String], drained: DrainSignal
    ) async -> Result<Data, Error> {
        do {
            let data = try await SubprocessRunner.run(
                executable: executable,
                arguments: arguments,
                timeout: 10,
                timeoutError: { _ in LaunchMarker() },
                failure: { status, err in SummarizationError.noAccess("exit \(status): \(err)") },
                onStderrDrained: { drained.signal() }
            )
            return .success(data)
        } catch {
            return .failure(error)
        }
    }

    @Test("A launch that fails throws and ends the stderr reader")
    func failedLaunchEndsReader() async {
        let drained = DrainSignal()
        let result = await run("/nonexistent/steno-\(UUID().uuidString)", [], drained: drained)
        guard case .failure(let error) = result else {
            Issue.record("expected a launch error, got \(result)")
            return
        }
        #expect(!(error is LaunchMarker), "a failed launch must throw at once, not time out")
        #expect(await drained.wait(seconds: 5), "the stderr reader stayed blocked after a failed launch")
    }

    @Test("Property: every launch ends its reader; runs keep stdout, stderr, and status")
    func propertyReaderAlwaysEnds() async throws {
        var rng = SplitMix64(seed: 0x5EED_0003)
        for iteration in 0..<40 {
            let drained = DrainSignal()
            if Bool.random(using: &rng) {
                let path = "/nonexistent/\(Int.random(in: 0...Int.max, using: &rng))/tool"
                let result = await run(path, [Self.randomText(&rng)], drained: drained)
                if case .success = result { Issue.record("iteration \(iteration): \(path) launched") }
            } else {
                let out = Self.randomText(&rng)
                let err = Self.randomText(&rng)
                let status = Int32.random(in: 0...3, using: &rng)
                let script = "printf '%s' \"$1\"; printf '%s' \"$2\" 1>&2; exit \(status)"
                let result = await run("/bin/sh", ["-c", script, "sh", out, err], drained: drained)
                switch (status, result) {
                case (0, .success(let data)):
                    #expect(String(data: data, encoding: .utf8) == out, "iteration \(iteration): stdout")
                case (_, .failure(SummarizationError.noAccess(let message))) where status != 0:
                    #expect(message == "exit \(status): \(err)", "iteration \(iteration): stderr and status")
                default:
                    Issue.record("iteration \(iteration): status \(status) gave \(result)")
                }
            }
            #expect(await drained.wait(seconds: 5), "iteration \(iteration): the stderr reader stayed blocked")
        }
    }
}
