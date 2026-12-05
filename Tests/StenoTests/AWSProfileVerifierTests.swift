import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: Settings took the AWS profile as free text with no way to tell
// whether it signs in. The chosen profile is now verified with one signed STS
// GetCallerIdentity call; these pin the verifier and the Settings state machine
// against a fake transport (success, auth failure, timeout, no credentials).

/// A credential source that returns fixed credentials or throws.
private struct StubProfileCredentials: AWSCredentialProviding {
    var result: Result<AWSCredentials, SummarizationError>
    func resolve() async throws -> AWSCredentials { try result.get() }
}

/// A transport that answers each request after an optional delay, recording
/// what it was sent.
private final class ScriptedTransport: HTTPTransport, @unchecked Sendable {
    let status: Int
    let body: String
    let delay: Duration
    private let lock = NSLock()
    private var _requests: [URLRequest] = []
    var requests: [URLRequest] { lock.withLock { _requests } }

    init(status: Int, body: String, delay: Duration = .zero) {
        self.status = status
        self.body = body
        self.delay = delay
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lock.withLock { _requests.append(request) }
        if delay > .zero { try await Task.sleep(for: delay) }
        let http = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), http)
    }
}

/// Sends a request signed with access key "SLOW" to `slow`, any other to `fast`.
private struct RoutingTransport: HTTPTransport {
    let slow: ScriptedTransport
    let fast: ScriptedTransport
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let auth = request.value(forHTTPHeaderField: "Authorization") ?? ""
        return try await (auth.contains("Credential=SLOW/") ? slow : fast).send(request)
    }
}

private let creds = AWSCredentials(accessKeyId: "AKIDTEST", secretAccessKey: "secrettest", sessionToken: "tok")

private func identityXML(_ account: String) -> String {
    """
    <GetCallerIdentityResponse xmlns="https://sts.amazonaws.com/doc/2011-06-15/">
      <GetCallerIdentityResult>
        <Arn>arn:aws:sts::\(account):assumed-role/Admin/me</Arn>
        <UserId>AROAEXAMPLE:me</UserId>
        <Account>\(account)</Account>
      </GetCallerIdentityResult>
    </GetCallerIdentityResponse>
    """
}

private let deniedXML = """
<ErrorResponse xmlns="https://sts.amazonaws.com/doc/2011-06-15/">
  <Error><Type>Sender</Type><Code>ExpiredToken</Code><Message>The security token included in the request is expired</Message></Error>
</ErrorResponse>
"""

private func verifier(
    _ transport: HTTPTransport,
    credentials: Result<AWSCredentials, SummarizationError> = .success(creds),
    timeout: Duration = .seconds(15)
) -> AWSProfileVerifier {
    AWSProfileVerifier(
        transport: transport,
        credentials: { _ in StubProfileCredentials(result: credentials) },
        timeout: timeout
    )
}

@Suite("AWS profile verification")
struct AWSProfileVerifierTests {
    @Test("A signed GetCallerIdentity in the region yields the account id")
    func success() async throws {
        for seed in UInt64(1)...20 {
            var rng = SplitMix64(seed: seed)
            let account = String(format: "%012llu", UInt64.random(in: 0...999_999_999_999, using: &rng))
            let region = ["us-west-2", "us-east-1", "eu-central-1", "ap-southeast-2"].randomElement(using: &rng)!
            let transport = ScriptedTransport(status: 200, body: identityXML(account))
            let result = await verifier(transport).verify(profile: "p\(seed)", region: region)
            #expect(result == .success(account), "seed \(seed)")

            let request = try #require(transport.requests.first)
            #expect(request.url?.absoluteString == "https://sts.\(region).amazonaws.com/")
            #expect(request.httpMethod == "POST")
            #expect(request.httpBody == Data("Action=GetCallerIdentity&Version=2011-06-15".utf8))
            let auth = try #require(request.value(forHTTPHeaderField: "Authorization"))
            #expect(auth.contains("/\(region)/sts/aws4_request"), "seed \(seed)")
            #expect(request.value(forHTTPHeaderField: "X-Amz-Security-Token") == "tok")
        }
    }

    @Test("An STS rejection fails with its error code and no secret")
    func authFailure() async {
        let transport = ScriptedTransport(status: 403, body: deniedXML)
        let result = await verifier(transport).verify(profile: "p", region: "us-west-2")
        guard case .failure(let failure) = result else {
            Issue.record("expected failure, got \(result)")
            return
        }
        #expect(failure.reason == "AWS rejected the credentials (ExpiredToken)")
        #expect(!failure.reason.contains("secrettest"))
    }

    @Test("A slow STS answer fails at the timeout")
    func timeout() async {
        let transport = ScriptedTransport(status: 200, body: identityXML("123456789012"), delay: .seconds(30))
        let start = ContinuousClock.now
        let result = await verifier(transport, timeout: .milliseconds(100)).verify(profile: "p", region: "us-west-2")
        #expect(ContinuousClock.now - start < .seconds(5))
        #expect(result == .failure(.init(reason: "AWS did not answer in time")))
    }

    @Test("A profile with no credentials fails before any request")
    func noCredentials() async {
        let transport = ScriptedTransport(status: 200, body: identityXML("123456789012"))
        let result = await verifier(transport, credentials: .failure(.notConfigured("No AWS credentials for profile \"x\"")))
            .verify(profile: "x", region: "us-west-2")
        #expect(result == .failure(.init(reason: "No credentials for this profile")))
        #expect(transport.requests.isEmpty)
    }

    @Test("A credential_process failure shows its message")
    func credentialProcessFailure() async {
        let transport = ScriptedTransport(status: 200, body: identityXML("123456789012"))
        let message = "AWS credential_process exited 1. Run it in a terminal to see its output."
        let result = await verifier(transport, credentials: .failure(.noAccess(message)))
            .verify(profile: "x", region: "us-west-2")
        #expect(result == .failure(.init(reason: message)))
    }
}

@MainActor
@Suite("AWS profile picker state")
struct AWSProfilePickerStateTests {
    private func model(
        _ transport: HTTPTransport,
        profiles: [String] = ["default", "dev"],
        timeout: Duration = .seconds(15)
    ) -> SummarizationSettingsModel {
        SummarizationSettingsModel(
            settingsURL: nil,
            secrets: FakeSecrets(),
            environment: [:],
            profileVerifier: verifier(transport, timeout: timeout),
            listProfiles: { _ in profiles }
        )
    }

    @Test("Verification moves from unknown through checking to verified")
    func verified() async {
        let m = model(ScriptedTransport(status: 200, body: identityXML("123456789012"), delay: .milliseconds(200)))
        #expect(m.awsProfileStatus == .unknown)
        let task = Task { await m.verifyAWSProfile() }
        while m.awsProfileStatus == .unknown { await Task.yield() }
        #expect(m.awsProfileStatus == .checking)
        await task.value
        #expect(m.awsProfileStatus == .verified(account: "123456789012"))
    }

    @Test("A rejected profile shows the reason, and a timeout shows it too")
    func failures() async {
        let denied = model(ScriptedTransport(status: 403, body: deniedXML))
        await denied.verifyAWSProfile()
        #expect(denied.awsProfileStatus == .failed("AWS rejected the credentials (ExpiredToken)"))

        let slow = model(ScriptedTransport(status: 200, body: identityXML("1"), delay: .seconds(30)), timeout: .milliseconds(100))
        await slow.verifyAWSProfile()
        #expect(slow.awsProfileStatus == .failed("AWS did not answer in time"))
    }

    @Test("Only the latest verification sets the status")
    func latestWins() async {
        // Profile "slow" answers late with one account; "dev" at once with another.
        let slow = ScriptedTransport(status: 200, body: identityXML("111111111111"), delay: .milliseconds(300))
        let fast = ScriptedTransport(status: 200, body: identityXML("222222222222"))
        let m = SummarizationSettingsModel(
            settingsURL: nil,
            secrets: FakeSecrets(),
            environment: [:],
            profileVerifier: AWSProfileVerifier(
                transport: RoutingTransport(slow: slow, fast: fast),
                credentials: { profile in
                    StubProfileCredentials(result: .success(AWSCredentials(
                        accessKeyId: profile == "slow" ? "SLOW" : "FAST", secretAccessKey: "s")))
                }
            ),
            listProfiles: { _ in ["dev", "slow"] }
        )
        m.setAWSProfile("slow")
        let first = Task { await m.verifyAWSProfile() }
        while slow.requests.isEmpty { await Task.yield() }
        m.setAWSProfile("dev")
        await m.verifyAWSProfile()
        #expect(m.awsProfileStatus == .verified(account: "222222222222"))
        await first.value
        // The older, slower check finished last and must not overwrite.
        #expect(m.awsProfileStatus == .verified(account: "222222222222"))
    }

    @Test("Options list the discovered profiles, and keep a set but missing one marked not found")
    func options() {
        for seed in UInt64(1)...30 {
            var rng = SplitMix64(seed: seed)
            let found = Set((0..<Int.random(in: 0...5, using: &rng)).map { _ in AWSProfilePropertyTests.name(&rng) })
            let profiles = AWSProfilePropertyTests.ordered(found)
            let m = model(ScriptedTransport(status: 200, body: ""), profiles: profiles)
            m.refreshAWSProfiles()
            let current = Bool.random(using: &rng) && !profiles.isEmpty
                ? profiles.randomElement(using: &rng)!
                : "missing-\(seed)"
            m.setAWSProfile(current)
            let options = m.awsProfileOptions
            #expect(options.filter { $0.name == current }.count == 1, "seed \(seed)")
            if found.contains(current) {
                #expect(options.map(\.name) == profiles, "seed \(seed)")
            } else {
                #expect(options.first == .init(name: current, label: "\(current) (not found)"), "seed \(seed)")
                #expect(Array(options.dropFirst().map(\.name)) == profiles, "seed \(seed)")
            }
        }
    }
}
