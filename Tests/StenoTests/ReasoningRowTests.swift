import Foundation
import Testing
@testable import StenoCore

private struct FixedCredentials: AWSCredentialProviding {
    func resolve() async throws -> AWSCredentials {
        AWSCredentials(accessKeyId: "AKIDTEST", secretAccessKey: "secrettest", sessionToken: nil)
    }
}

private final class SentBox: @unchecked Sendable {
    var sent = Data()
}

// 2026-12-04: Settings > AI Provider > Details showed "Reasoning: High" for
// every provider, but only the OpenAI-compatible request carries the effort;
// Bedrock, Anthropic, and kiro-cli ignore it. The row is now gated on
// `ProviderFamily.sendsReasoningEffort`, pinned here against real requests.
@Suite("Reasoning row")
struct ReasoningRowTests {
    /// What the provider the app wires for `family` sends with `effort`: the
    /// HTTP body, or kiro-cli's arguments and stdin. Built through the default
    /// factory, with Bedrock's credentials and kiro-cli's subprocess swapped
    /// for fakes so nothing real is touched.
    private func sent(_ family: ProviderFamily, effort: ReasoningEffort, request: SummarizationRequest) async throws -> Data {
        var settings = SummarizationSettings.defaults
        settings.providerFamily = family
        settings.reasoningEffort = effort
        let transport = FakeTransport(json: "{}")
        let provider = SummarizationCoordinator.defaultProviderFactory(settings: settings, token: "k", transport: transport)
        switch provider {
        case let bedrock as BedrockRuntimeProvider:
            let faked = BedrockRuntimeProvider(
                endpointBaseURL: bedrock.endpointBaseURL,
                model: bedrock.model,
                transport: transport,
                credentials: FixedCredentials(),
                maxTokens: bedrock.maxTokens
            )
            _ = try? await faked.summarize(request)
        case let kiro as KiroCLIProvider:
            let box = SentBox()
            let faked = KiroCLIProvider(
                model: kiro.model,
                binaryPath: "/opt/kiro-cli",
                extraArguments: kiro.extraArguments,
                isExecutable: { _ in true },
                runProcess: { _, args, input in
                    box.sent = Data(args.joined(separator: "\u{0}").utf8) + (input ?? Data())
                    return Data(sampleSummaryJSON.utf8)
                }
            )
            _ = try? await faked.summarize(request)
            return box.sent
        default:
            _ = try? await provider.summarize(request)
        }
        return try canonical(#require(transport.lastRequest?.httpBody))
    }

    /// A JSON body re-serialized with sorted keys: `JSONEncoder` key order can
    /// differ between two encodes of the same value, so raw bytes are not comparable.
    private func canonical(_ body: Data) throws -> Data {
        try JSONSerialization.data(withJSONObject: JSONSerialization.jsonObject(with: body), options: .sortedKeys)
    }

    @Test("The Reasoning row shows exactly for a provider whose request carries the effort")
    func rowMatchesRequest() async throws {
        let efforts = ReasoningEffort.allCases
        for seed in UInt64(1)...20 {
            var rng = SplitMix64(seed: seed)
            let request = SummarizationRequest(
                transcript: "Speaker \(rng.next() % 1000): line \(rng.next())",
                title: "Meeting \(rng.next() % 100)",
                platform: ["Zoom", "Slack", "Teams"].randomElement(using: &rng)!,
                date: Date(timeIntervalSince1970: Double(rng.next() % 2_000_000_000))
            )
            let a = efforts.randomElement(using: &rng)!
            let b = efforts.filter { $0 != a }.randomElement(using: &rng)!
            for family in ProviderFamily.allCases {
                let carries = try await sent(family, effort: a, request: request)
                    != sent(family, effort: b, request: request)
                #expect(
                    family.sendsReasoningEffort == carries,
                    "seed \(seed): \(family) row shown \(family.sendsReasoningEffort), request carries effort \(carries)"
                )
            }
        }
    }
}
