import Foundation
import Testing
@testable import StenoCore

/// Captures the executable, arguments, and stdin handed to the fake
/// subprocess, so a test can assert on the exact kiro-cli invocation.
private final class ArgsBox: @unchecked Sendable {
    var executable = ""
    var arguments: [String] = []
    var input: Data?
}

/// The local kiro-cli provider, its subprocess wiring, and the supporting key
/// reference and normalization behavior. The real subprocess is never run: a
/// fake runProcess and an injected executable check stand in.
@Suite("Kiro CLI provider")
struct KiroCLIProviderTests {

    private func request(transcript: String = "Alice: hello. Bob: hi there.") -> SummarizationRequest {
        SummarizationRequest(
            transcript: transcript,
            title: "Weekly sync",
            platform: "Zoom",
            date: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    @Test("runs kiro-cli non-interactively and decodes the summary")
    func runsAndDecodes() async throws {
        let box = ArgsBox()
        let provider = KiroCLIProvider(
            model: "claude-sonnet-4.6",
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { exe, args, input in
                box.executable = exe
                box.arguments = args
                box.input = input
                return Data(sampleSummaryJSON.utf8)
            }
        )

        let summary = try await provider.summarize(request(transcript: "MARKER-TRANSCRIPT-XYZ"))

        // The prompt travels on stdin: an argument is capped by ARG_MAX and is
        // visible to every local process through ps.
        let stdin = String(decoding: try #require(box.input), as: UTF8.self)
        #expect(stdin.contains("MARKER-TRANSCRIPT-XYZ"))
        #expect(stdin.hasPrefix(SummaryPrompt.instruction()))
        #expect(!box.arguments.contains { $0.contains("MARKER-TRANSCRIPT-XYZ") })

        #expect(summary.title == "Weekly sync")
        #expect(summary.participants == ["Alice", "Bob"])
        #expect(box.executable == "/opt/kiro-cli")
        #expect(box.arguments.contains("chat"))
        #expect(box.arguments.contains("--no-interactive"))
        // Zero tools trusted: the model can never run a file-system or shell tool,
        // so it cannot touch a protected folder such as Downloads.
        #expect(box.arguments.contains("--trust-tools="))
        #expect(!box.arguments.contains("--trust-all-tools"))
        #expect(!box.arguments.contains("-a"))
        #expect(box.arguments.contains("--model"))
        #expect(box.arguments.contains("claude-sonnet-4.6"))
        // Steno's own tool-less agent, never kiro-cli's default: under the v3
        // agent engine (kiro-cli 2.29) the default agent fails to resolve and
        // every summary exited 4. No MCP flag, because Steno has no MCP surface.
        let agent = try #require(box.arguments.firstIndex(of: "--agent"))
        #expect(box.arguments[agent + 1] == KiroCLIProvider.agentName)
        #expect(!box.arguments.contains("--require-mcp-startup"))
    }

    @Test("Kiro summaries use a longer bounded timeout than credential helpers")
    func summaryTimeoutIsProviderSpecific() {
        #expect(SubprocessRunner.defaultTimeout == 180)
        #expect(KiroCLIProvider.summarizationTimeout == 20 * 60)
    }

    @Test("Kiro timeout guidance suggests retrying, not logging in")
    func timeoutGuidanceIsAccurate() {
        guard case .noAccess(let message) = KiroCLIProvider.timeoutError(seconds: 20 * 60) else {
            Issue.record("expected noAccess")
            return
        }
        #expect(message.contains("20 minutes"))
        #expect(message.contains("Retry"))
        #expect(!message.localizedCaseInsensitiveContains("login"))
    }

    @Test("a blank model falls back to the default alias")
    func blankModelFallsBack() async throws {
        let box = ArgsBox()
        let provider = KiroCLIProvider(
            model: "   ",
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { exe, args, _ in
                box.executable = exe
                box.arguments = args
                return Data(sampleSummaryJSON.utf8)
            }
        )
        _ = try await provider.summarize(request())
        #expect(box.arguments.contains(KiroCLIProvider.defaultModel))
    }

    @Test("a missing binary reports not configured")
    func missingBinaryNotConfigured() async {
        let provider = KiroCLIProvider(
            model: "claude-sonnet-4.6",
            binaryPath: "/no/such/kiro-cli",
            isExecutable: { _ in false },
            runProcess: { _, _, _ in Data() }
        )
        do {
            _ = try await provider.summarize(request())
            Issue.record("expected a notConfigured error")
        } catch let error as SummarizationError {
            guard case .notConfigured(let message) = error else {
                Issue.record("expected notConfigured, got \(error)")
                return
            }
            #expect(message.contains("kiro-cli"))
        } catch {
            Issue.record("expected SummarizationError, got \(error)")
        }
    }

    @Test("a nonzero exit surfaces no access without leaking the prompt")
    func nonzeroExitNoAccess() async {
        struct ProcessFailure: Error { let detail = "boom" }
        let provider = KiroCLIProvider(
            model: "claude-sonnet-4.6",
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in throw ProcessFailure() }
        )
        do {
            _ = try await provider.summarize(request(transcript: "SECRET-TRANSCRIPT-CONTENT"))
            Issue.record("expected a noAccess error")
        } catch let error as SummarizationError {
            guard case .noAccess(let message) = error else {
                Issue.record("expected noAccess, got \(error)")
                return
            }
            #expect(message.contains("kiro-cli login"))
            #expect(!message.contains("SECRET-TRANSCRIPT-CONTENT"))
        } catch {
            Issue.record("expected SummarizationError, got \(error)")
        }
    }

    @Test("a SummarizationError from the subprocess passes through unchanged")
    func subprocessSummarizationErrorPassesThrough() async {
        let provider = KiroCLIProvider(
            model: "claude-sonnet-4.6",
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in throw SummarizationError.noAccess("kiro-cli exited 1: not signed in") }
        )
        do {
            _ = try await provider.summarize(request())
            Issue.record("expected a noAccess error")
        } catch let error as SummarizationError {
            #expect(error == .noAccess("kiro-cli exited 1: not signed in"))
        } catch {
            Issue.record("expected SummarizationError, got \(error)")
        }
    }

    @Test("terminal control sequences are stripped before decoding")
    func stripsAnsiBeforeDecoding() async throws {
        let wrapped = "\u{1B}[32m\u{1B}[1m" + sampleSummaryJSON + "\u{1B}[0m\r\n"
        let provider = KiroCLIProvider(
            model: "claude-sonnet-4.6",
            binaryPath: "/opt/kiro-cli",
            isExecutable: { _ in true },
            runProcess: { _, _, _ in Data(wrapped.utf8) }
        )
        let summary = try await provider.summarize(request())
        #expect(summary.title == "Weekly sync")
    }

    @Test("stripTerminalControl removes escape sequences and carriage returns")
    func stripTerminalControlUnit() {
        let input = "\u{1B}[1mhello\u{1B}[0m\rworld\u{1B}[38;5;42m!"
        #expect(KiroCLIProvider.stripTerminalControl(input) == "helloworld!")
    }

    @Test("the subprocess working directory is a real, Steno-owned folder")
    func workingDirectoryIsCreatedUnderBase() {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("steno-kiro-cwd-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: base) }

        let dir = KiroCLIProvider.workingDirectory(baseDirectory: base)

        #expect(dir.lastPathComponent == ".kiro-cwd")
        #expect(dir.deletingLastPathComponent().standardizedFileURL.path == base.standardizedFileURL.path)
        var isDir: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: dir.path, isDirectory: &isDir))
        #expect(isDir.boolValue)
    }

    @Test("the working directory holds Steno's tool-less kiro-cli agent")
    func workingDirectoryHoldsToolLessAgent() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("steno-kiro-agent-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: base) }

        let dir = KiroCLIProvider.workingDirectory(baseDirectory: base)
        let file = dir.appendingPathComponent(".kiro/agents/\(KiroCLIProvider.agentName).json")
        let json = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(json["name"] as? String == KiroCLIProvider.agentName)
        // No tools at all, so the model can never touch the file system.
        #expect((json["tools"] as? [Any])?.isEmpty == true)
        #expect((json["allowedTools"] as? [Any])?.isEmpty == true)
        #expect(json["mcpServers"] == nil)
        // One deny rule, the smallest form kiro-cli's agent auto-upgrade leaves
        // alone; with no rules it rewrites the file to allow fs_read on ./**.
        let rules = try #require((json["permissions"] as? [String: Any])?["rules"] as? [[String: Any]])
        #expect(rules.count == 1)
        #expect(rules.first?["capability"] as? String == "fs_read")
        #expect(rules.first?["effect"] as? String == "deny")
        #expect(rules.first?["match"] as? [String] == ["**"])

        // A stale or edited file is rewritten on the next run.
        try Data("{}".utf8).write(to: file)
        _ = KiroCLIProvider.workingDirectory(baseDirectory: base)
        let again = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(again["name"] as? String == KiroCLIProvider.agentName)
    }

    /// A temp directory holding a fake toolbox bundle: `<root>/sandbox/kiro-cli`
    /// (a bash launcher like the toolbox shim), optionally `<root>/kiro-cli`
    /// (the real executable), and `bin/kiro-cli`, a PATH entry linking to the
    /// launcher, as `~/.local/bin/kiro-cli` does.
    private func fakeToolbox(withExecutable: Bool) throws -> (root: URL, bin: URL) {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("steno-kiro-shim-\(UUID().uuidString)", isDirectory: true)
        let sandbox = root.appendingPathComponent("sandbox", isDirectory: true)
        let bin = root.appendingPathComponent("bin", isDirectory: true)
        try fm.createDirectory(at: sandbox, withIntermediateDirectories: true)
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        let shim = sandbox.appendingPathComponent("kiro-cli")
        try Data("#!/bin/bash\nexec aim sandbox --client kiro-cli \"$@\"\n".utf8).write(to: shim)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shim.path)
        if withExecutable {
            let real = root.appendingPathComponent("kiro-cli")
            try Data([0xCF, 0xFA, 0xED, 0xFE, 0, 0, 0, 0]).write(to: real)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: real.path)
        }
        try fm.createSymbolicLink(at: bin.appendingPathComponent("kiro-cli"), withDestinationURL: shim)
        return (root, bin)
    }

    @Test("a toolbox launcher script resolves to the kiro-cli executable it runs")
    func resolvesPastTheSandboxShim() throws {
        let (root, bin) = try fakeToolbox(withExecutable: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let path = KiroCLIProvider.resolveBinaryPath(environment: ["PATH": bin.path])
        #expect(URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            == root.appendingPathComponent("kiro-cli").resolvingSymlinksInPath().path)
    }

    @Test("KIRO_CLI_PATH wins over the launcher's sibling, as in the shim")
    func kiroCLIPathWins() throws {
        let (root, bin) = try fakeToolbox(withExecutable: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let other = root.appendingPathComponent("other-kiro-cli")
        try Data([0xCF, 0xFA, 0xED, 0xFE]).write(to: other)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: other.path)
        let path = KiroCLIProvider.resolveBinaryPath(environment: ["PATH": bin.path, "KIRO_CLI_PATH": other.path])
        #expect(path == other.path)
    }

    @Test("a launcher with no bundled executable, or a real binary, is used as found")
    func usesFoundBinaryOtherwise() throws {
        let (root, bin) = try fakeToolbox(withExecutable: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let found = bin.appendingPathComponent("kiro-cli").path
        #expect(KiroCLIProvider.resolveBinaryPath(environment: ["PATH": bin.path]) == found)

        let realDir = root.appendingPathComponent("real", isDirectory: true)
        try FileManager.default.createDirectory(at: realDir, withIntermediateDirectories: true)
        let real = realDir.appendingPathComponent("kiro-cli")
        try Data([0xCF, 0xFA, 0xED, 0xFE]).write(to: real)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: real.path)
        #expect(KiroCLIProvider.resolveBinaryPath(environment: ["PATH": realDir.path]) == real.path)
    }

    @Test("the kiro-cli key reference resolves to a non-empty sentinel")
    func keyReferenceResolvesToSentinel() {
        let resolver = KeyResolver(environment: [:], secrets: FakeSecrets())
        let token = resolver.resolve(.kiroCLI)
        #expect(token == "kiro-cli")
    }

    @Test("normalized leaves a kiro-cli configuration with a chosen model untouched")
    func normalizedLeavesKiroCLI() {
        let settings = SummarizationSettings(
            enabled: true,
            providerFamily: .kiroCLI,
            endpointBaseURL: URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com")!,
            model: "claude-opus-4.7",
            reasoningEffort: .high,
            authScheme: .bearer,
            keyReference: .kiroCLI,
            automaticOnEnd: true,
            minimumTranscriptCharacters: 200
        )
        let normalized = settings.normalized()
        #expect(normalized.providerFamily == .kiroCLI)
        #expect(normalized.keyReference == .kiroCLI)
        #expect(normalized.endpointBaseURL == settings.endpointBaseURL)
        #expect(normalized.model == "claude-opus-4.7")
    }
}

/// Settings model behavior for selecting the kiro-cli provider.
@MainActor
@Suite("Kiro CLI provider selection")
struct KiroCLIProviderSelectionTests {

    private func makeModel(url: URL) -> SummarizationSettingsModel {
        SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
    }

    @Test("selecting kiro-cli persists the choice and needs no key")
    func selectKiroCLIPersists() throws {
        let dir = summTempDir()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("settings.json")

        let model = makeModel(url: url)
        model.selectProvider(.kiroCLI)

        #expect(model.selectedProvider == .kiroCLI)
        #expect(model.settings.providerFamily == .kiroCLI)
        #expect(model.settings.keyReference == .kiroCLI)
        #expect(model.settings.model == KiroCLIProvider.defaultModel)
        #expect(model.keySource == .kiroCLI)

        // Reload from disk: the choice survives, unchanged by normalization.
        let reloaded = makeModel(url: url)
        #expect(reloaded.settings.providerFamily == .kiroCLI)
        #expect(reloaded.settings.keyReference == .kiroCLI)
    }

    @Test("selecting Bedrock restores the SigV4 default")
    func selectBedrockRestoresDefault() throws {
        let dir = summTempDir()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("settings.json")

        let model = makeModel(url: url)
        model.selectProvider(.kiroCLI)
        model.selectProvider(.bedrockRuntimeSigV4)

        #expect(model.selectedProvider == .bedrockRuntimeSigV4)
        #expect(model.settings.providerFamily == .bedrockRuntimeSigV4)
        if case .awsProfile = model.settings.keyReference {
            // Restored to the profile-based default.
        } else {
            Issue.record("expected an awsProfile key reference, got \(model.settings.keyReference)")
        }
        #expect(model.settings.endpointBaseURL == SummarizationSettings.defaults.endpointBaseURL)
    }
}

/// Opt-in end-to-end check against the real kiro-cli on this machine: set
/// STENO_LIVE_KIRO_TRANSCRIPT to a transcript path to run it. Off by default so
/// the suite never spends a model call or depends on a login. It writes nothing:
/// the summary is decoded and checked in memory.
@Suite("Kiro CLI provider (live)")
struct KiroCLIProviderLiveTests {
    @Test("summarizes a real transcript through the installed kiro-cli",
          .enabled(if: ProcessInfo.processInfo.environment["STENO_LIVE_KIRO_TRANSCRIPT"] != nil))
    func liveSummary() async throws {
        let path = try #require(ProcessInfo.processInfo.environment["STENO_LIVE_KIRO_TRANSCRIPT"])
        let transcript = try String(contentsOfFile: path, encoding: .utf8)
        let model = ProcessInfo.processInfo.environment["STENO_LIVE_KIRO_MODEL"] ?? KiroCLIProvider.defaultModel
        let summary = try await KiroCLIProvider(model: model).summarize(SummarizationRequest(
            transcript: transcript, title: "Live check", platform: "Zoom", date: Date()))
        #expect(!summary.title.isEmpty)
        #expect(!summary.body.isEmpty || !summary.overview.isEmpty)
    }
}
