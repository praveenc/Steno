import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: a credential_process with a bare command name (for example
// `isengardcli credential-process ...`) failed, because Process needs a path
// and Steno did no PATH lookup; the AWS CLI finds the command on PATH. A
// Finder-launched app also gets a minimal PATH, so the standard install dirs
// are searched after it. These tests capture the executable handed to the
// runner instead of running it; the fake executables are never executed.

@Suite("credential_process PATH lookup")
struct CredentialProcessPathTests {
    private final class Captured: @unchecked Sendable {
        private let lock = NSLock()
        private var calls: [(String, [String])] = []
        func record(_ executable: String, _ arguments: [String]) {
            lock.lock(); defer { lock.unlock() }
            calls.append((executable, arguments))
        }
        var all: [(String, [String])] {
            lock.lock(); defer { lock.unlock() }
            return calls
        }
    }

    private static let json = Data("""
    {"Version":1,"AccessKeyId":"AKIAPATH","SecretAccessKey":"pathsecret"}
    """.utf8)

    private func makeFile(_ url: URL, executable: Bool) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexit 1\n".utf8).write(to: url)
        try FileManager.default.setAttributes(
            [.posixPermissions: executable ? 0o755 : 0o644], ofItemAtPath: url.path)
    }

    /// Resolve credentials for a profile whose credential_process is `command`.
    private func resolve(
        command: String, path: String?, home: URL, in dir: URL, captured: Captured
    ) async -> Result<AWSCredentials, Error> {
        let configURL = dir.appendingPathComponent("config")
        try? Data("[profile p]\ncredential_process = \(command)\n".utf8).write(to: configURL)
        let resolver = AWSCredentialResolver(
            profile: "p",
            environment: path.map { ["PATH": $0] } ?? [:],
            configURL: configURL,
            credentialsURL: dir.appendingPathComponent("none"),
            homeDirectory: home,
            runProcess: { executable, arguments in
                captured.record(executable, arguments)
                return Self.json
            }
        )
        do { return .success(try await resolver.resolve()) } catch { return .failure(error) }
    }

    @Test("Property: a bare command runs from the first PATH dir that holds it as an executable")
    func propertyPathOrder() async throws {
        var rng = SplitMix64(seed: 0x5EED_0004)
        for iteration in 0..<60 {
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let quoted = Bool.random(using: &rng)
            let name = "steno-cred \(UInt32.random(in: 0...UInt32.max, using: &rng))"
                .replacingOccurrences(of: " ", with: quoted ? " " : "-")
            // Each PATH entry holds an executable, a non-executable, or nothing,
            // or does not exist at all.
            var entries: [String] = []
            var expected: String?
            for index in 0..<Int.random(in: 0...6, using: &rng) {
                let entry = dir.appendingPathComponent("bin\(index)")
                switch Int.random(in: 0...3, using: &rng) {
                case 0:
                    try makeFile(entry.appendingPathComponent(name), executable: true)
                    if expected == nil { expected = entry.appendingPathComponent(name).path }
                case 1:
                    try makeFile(entry.appendingPathComponent(name), executable: false)
                case 2:
                    try FileManager.default.createDirectory(at: entry, withIntermediateDirectories: true)
                default:
                    break
                }
                entries.append(entry.path)
                if Bool.random(using: &rng) { entries.append("") }
            }
            let command = (quoted ? "\"\(name)\"" : name) + " creds --role 'a b'"
            let captured = Captured()
            let result = await resolve(
                command: command, path: entries.joined(separator: ":"),
                home: dir.appendingPathComponent("home"), in: dir, captured: captured)
            if let expected {
                #expect(captured.all.map(\.0) == [expected], "iteration \(iteration): PATH \(entries)")
                #expect(captured.all.first?.1 == ["creds", "--role", "a b"], "iteration \(iteration): arguments")
                #expect((try? result.get())?.accessKeyId == "AKIAPATH", "iteration \(iteration): \(result)")
            } else {
                #expect(captured.all.isEmpty, "iteration \(iteration): ran \(captured.all) for a missing command")
                guard case .failure(SummarizationError.notConfigured(let message)) = result else {
                    Issue.record("iteration \(iteration): expected not-configured, got \(result)")
                    continue
                }
                #expect(message.contains(name), "iteration \(iteration): \(message)")
            }
        }
    }

    @Test("A bare command off PATH is found in the home standard dirs")
    func homeFallback() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let home = dir.appendingPathComponent("home")
        let name = "steno-cred-\(UUID().uuidString)"
        let toolbox = home.appendingPathComponent(".toolbox/bin/\(name)")
        let local = home.appendingPathComponent(".local/bin/\(name)")
        try makeFile(local, executable: true)
        let captured = Captured()
        _ = await resolve(command: name, path: "/usr/bin:/bin", home: home, in: dir, captured: captured)
        #expect(captured.all.map(\.0) == [local.path])
        // ~/.toolbox/bin is searched before ~/.local/bin.
        try makeFile(toolbox, executable: true)
        let again = Captured()
        _ = await resolve(command: name, path: nil, home: home, in: dir, captured: again)
        #expect(again.all.map(\.0) == [toolbox.path])
    }

    @Test("A bare command found in a standard system dir resolves there")
    func systemDirFallback() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let captured = Captured()
        _ = await resolve(command: "true", path: nil, home: dir, in: dir, captured: captured)
        #expect(captured.all.map(\.0) == ["/usr/bin/true"])
    }

    @Test("Absolute and relative commands with a slash pass through unchanged")
    func slashedCommandsUnchanged() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for command in ["/no/such/tool", "./bin/tool", "bin/tool", "\"/Applications/My Tool/cred\""] {
            let captured = Captured()
            _ = await resolve(command: command + " x", path: "/usr/bin", home: dir, in: dir, captured: captured)
            let expected = AWSCredentialResolver.tokenize(command)[0]
            #expect(captured.all.map(\.0) == [expected], "\(command)")
            #expect(captured.all.first?.1 == ["x"], "\(command)")
        }
    }
}
