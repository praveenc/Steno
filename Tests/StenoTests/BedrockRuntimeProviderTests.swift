import Foundation
import Testing
@testable import StenoCore

/// A credential provider that returns fixed credentials, or throws, for tests.
private struct StubCredentials: AWSCredentialProviding {
    var result: Result<AWSCredentials, SummarizationError>
    func resolve() async throws -> AWSCredentials { try result.get() }

    static func fixed(session: String? = nil) -> StubCredentials {
        StubCredentials(result: .success(AWSCredentials(
            accessKeyId: "AKIDTEST",
            secretAccessKey: "secrettest",
            sessionToken: session
        )))
    }
}

@Suite("Bedrock runtime provider")
struct BedrockRuntimeProviderTests {
    private let request = SummarizationRequest(
        transcript: "This is the transcript content that is well over the minimum length threshold.",
        title: "Weekly sync",
        platform: "Zoom",
        date: Date(timeIntervalSince1970: 1_700_000_000)
    )

    private func envelope(wrapping modelText: String) -> String {
        let data = try! JSONSerialization.data(
            withJSONObject: ["content": [["type": "text", "text": modelText]]]
        )
        return String(data: data, encoding: .utf8)!
    }

    @Test("Signs and posts to the InvokeModel path and decodes the summary")
    func successfulRequest() async throws {
        let transport = FakeTransport(json: envelope(wrapping: sampleSummaryJSON))
        let provider = BedrockRuntimeProvider(
            endpointBaseURL: URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com")!,
            model: "global.anthropic.claude-sonnet-4-6",
            transport: transport,
            credentials: StubCredentials.fixed(session: "sessiontoken")
        )

        let summary = try await provider.summarize(request)
        #expect(summary.title == "Weekly sync")

        let sent = try #require(transport.lastRequest)
        #expect(sent.httpMethod == "POST")
        #expect(sent.url?.absoluteString == "https://bedrock-runtime.us-west-2.amazonaws.com/model/global.anthropic.claude-sonnet-4-6/invoke")
        #expect(sent.value(forHTTPHeaderField: "Authorization")?.hasPrefix("AWS4-HMAC-SHA256 ") == true)
        #expect(sent.value(forHTTPHeaderField: "X-Amz-Date") != nil)
        #expect(sent.value(forHTTPHeaderField: "X-Amz-Content-Sha256") != nil)
        #expect(sent.value(forHTTPHeaderField: "X-Amz-Security-Token") == "sessiontoken")
        #expect(sent.value(forHTTPHeaderField: "Content-Type") == "application/json")

        let body = try #require(sent.httpBody)
        let bodyText = String(data: body, encoding: .utf8) ?? ""
        #expect(bodyText.contains("anthropic_version"))
        #expect(bodyText.contains("bedrock-2023-05-31"))
        #expect(bodyText.contains("max_tokens"))
    }

    @Test("A non-2xx response surfaces the status and body")
    func httpError() async throws {
        let transport = FakeTransport(
            json: "{\"message\":\"Access denied to model\"}",
            statusCode: 403
        )
        let provider = BedrockRuntimeProvider(
            endpointBaseURL: URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com")!,
            model: "global.anthropic.claude-sonnet-4-6",
            transport: transport,
            credentials: StubCredentials.fixed()
        )

        do {
            _ = try await provider.summarize(request)
            Issue.record("expected a thrown error")
        } catch let error as SummarizationError {
            guard case .noAccess(let message) = error else {
                Issue.record("expected noAccess, got \(error)")
                return
            }
            #expect(message.contains("403"))
            #expect(message.contains("Access denied to model"))
        }
    }

    @Test("A credential resolution failure surfaces and never sends a request")
    func credentialFailure() async throws {
        let transport = FakeTransport(json: "{}")
        let provider = BedrockRuntimeProvider(
            endpointBaseURL: URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com")!,
            model: "global.anthropic.claude-sonnet-4-6",
            transport: transport,
            credentials: StubCredentials(result: .failure(.notConfigured("no creds")))
        )

        await #expect(throws: SummarizationError.self) {
            _ = try await provider.summarize(request)
        }
        #expect(transport.lastRequest == nil)
    }

    @Test("Region is parsed from the endpoint host")
    func regionParsing() {
        #expect(BedrockRuntimeProvider.region(fromHost: "bedrock-runtime.eu-west-1.amazonaws.com") == "eu-west-1")
        #expect(BedrockRuntimeProvider.region(fromHost: "bedrock-runtime.us-west-2.amazonaws.com") == "us-west-2")
        #expect(BedrockRuntimeProvider.region(fromHost: "example.com") == "us-west-2")
    }
}
