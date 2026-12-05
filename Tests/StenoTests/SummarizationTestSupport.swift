import Foundation
@testable import StenoCore

// MARK: - Fakes shared across the summarization test suites

/// A transport that returns canned data and status, and records the last request
/// so tests can assert on the URL, headers, and body without any network.
final class FakeTransport: HTTPTransport, @unchecked Sendable {
    let data: Data
    let statusCode: Int
    private(set) var lastRequest: URLRequest?

    init(json: String, statusCode: Int = 200) {
        self.data = Data(json.utf8)
        self.statusCode = statusCode
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lastRequest = request
        let http = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: nil
        )!
        return (data, http)
    }
}

/// A provider that returns a fixed result, for coordinator tests.
struct StubProvider: SummarizationProvider {
    let result: Result<MeetingSummary, SummarizationError>
    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
        try result.get()
    }
}

/// Tracks the maximum number of concurrent summarize calls, to prove the
/// single-flight guard serializes work.
actor ConcurrencyTracker {
    private(set) var current = 0
    private(set) var maxObserved = 0
    private(set) var totalEntered = 0
    func enter() { current += 1; maxObserved = max(maxObserved, current); totalEntered += 1 }
    func leave() { current -= 1 }
}

/// A provider that yields and sleeps mid-call so overlapping submissions would
/// interleave if not serialized.
struct TrackingProvider: SummarizationProvider {
    let tracker: ConcurrencyTracker
    let summary: MeetingSummary
    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
        await tracker.enter()
        await Task.yield()
        try? await Task.sleep(nanoseconds: 2_000_000)
        await tracker.leave()
        return summary
    }
}

/// An in-memory secret store keyed by "service|account", supporting read,
/// write, and delete so settings tests never touch the real Keychain.
final class FakeSecrets: SecretStore, @unchecked Sendable {
    private var storage: [String: String]
    /// When set, `remove` throws instead of deleting, to model a Keychain that
    /// refuses the operation.
    var failRemove = false
    init(values: [String: String] = [:]) { self.storage = values }
    func value(service: String, account: String) -> String? {
        storage["\(service)|\(account)"]
    }
    func set(_ value: String, service: String, account: String) throws {
        storage["\(service)|\(account)"] = value
    }
    func remove(service: String, account: String) throws {
        if failRemove { throw KeychainError.unexpectedStatus(-25300) }
        storage["\(service)|\(account)"] = nil
    }
}

extension SummaryStore {
    /// Whether a note exists for `transcript`. Production reads the index once
    /// per pass instead, so this lives in the test target.
    func hasSummary(forTranscript transcript: URL) -> Bool {
        noteURL(forTranscript: transcript) != nil
    }
}

/// A unique, empty temporary directory for one test's files.
func summTempDir() -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("StenoSumm-\(UUID().uuidString)", isDirectory: true)
}

/// A coordinator over a temporary directory, with summarization off and no
/// network, so a test that builds an `AppModel` never reads the user's
/// `~/.steno` settings or writes notes or logs there. An `AppModel` replaces
/// its settings with the Settings model it is given.
@MainActor
func isolatedCoordinator(directory: URL = summTempDir()) -> SummarizationCoordinator {
    SummarizationCoordinator(
        settingsProvider: {
            var settings = SummarizationSettings.defaults
            settings.enabled = false
            return settings
        },
        keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets()),
        transport: FakeTransport(json: sampleSummaryJSON),
        notesDirectory: { _ in directory },
        logsDirectory: { directory.appendingPathComponent("logs", isDirectory: true) },
        // Never the real provider: an `AppModel`'s Settings model can turn
        // summarization on, and the Bedrock default would read AWS credentials.
        providerFactory: { _, _, _ in StubProvider(result: .failure(.network("isolated"))) }
    )
}

/// A sample MeetingSummary as JSON, as a model would emit it.
let sampleSummaryJSON = """
{
  "title": "Weekly sync",
  "overview": "Reviewed progress and agreed next steps.",
  "participants": ["Alice", "Bob"],
  "keyPoints": ["Launch on track"],
  "decisions": ["Ship Friday"],
  "actionItems": [{ "owner": "Alice", "task": "Send notes" }],
  "followUps": ["Confirm window"],
  "topics": null
}
"""

/// Fixed credentials, so a test verifier never reads ~/.aws or runs a helper.
private struct OfflineCredentials: AWSCredentialProviding {
    func resolve() async throws -> AWSCredentials {
        AWSCredentials(accessKeyId: "AKIDTEST", secretAccessKey: "secrettest")
    }
}

extension AWSProfileVerifier {
    /// A verifier that never leaves the process: STS answers with `status`,
    /// account 123456789012 on success and ExpiredToken otherwise. Views that
    /// verify on appear use it in tests in place of `.live`.
    static func offline(status: Int = 200) -> AWSProfileVerifier {
        let body = status == 200
            ? "<GetCallerIdentityResponse><GetCallerIdentityResult><Account>123456789012</Account></GetCallerIdentityResult></GetCallerIdentityResponse>"
            : "<ErrorResponse><Error><Code>ExpiredToken</Code></Error></ErrorResponse>"
        return AWSProfileVerifier(
            transport: FakeTransport(json: body, statusCode: status),
            credentials: { _ in OfflineCredentials() }
        )
    }
}

extension ModelDiscovery {
    /// Lists the built-in models and never runs kiro-cli or calls Bedrock, so a
    /// rendered Settings page stays offline.
    static var offline: ModelDiscovery {
        ModelDiscovery { ModelListing(options: ModelCatalog.builtIn(for: $0.family)) }
    }

    /// Fails every live list with `reason`, as a missing permission would.
    static func failing(_ reason: String) -> ModelDiscovery {
        ModelDiscovery { ModelListing(options: ModelCatalog.builtIn(for: $0.family), failure: reason) }
    }
}
