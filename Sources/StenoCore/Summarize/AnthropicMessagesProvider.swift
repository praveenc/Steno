import Foundation

/// Summarization over the Anthropic Messages API.
///
/// Reachable directly at the Anthropic endpoint (with an `x-api-key` header) or
/// through Bedrock Mantle's Messages family (with a bearer token). The auth
/// header is chosen by `authScheme`. Reasoning-effort mapping to the Anthropic
/// thinking budget is deferred; this provider omits it in v1.
struct AnthropicMessagesProvider: SummarizationProvider {
    /// The Anthropic direct API. The provider appends `messages` to this, so the
    /// version segment belongs here.
    static let defaultBaseURL = URL(string: "https://api.anthropic.com/v1")!
    /// The current Sonnet: fast, and the best cost balance for a meeting note.
    /// Opus and Fable are listed above it in the model catalog for users who
    /// want them.
    static let defaultModel = "claude-sonnet-5"
    /// The environment variable Anthropic's own SDKs read, used as the key
    /// reference when no key is stored in the Keychain.
    static let environmentKeyName = "ANTHROPIC_API_KEY"

    let baseURL: URL
    let model: String
    let token: String
    let authScheme: AuthScheme
    let transport: HTTPTransport
    let maxTokens: Int

    init(
        baseURL: URL,
        model: String,
        token: String,
        authScheme: AuthScheme = .bearer,
        transport: HTTPTransport,
        maxTokens: Int = SummarizationSettings.defaultMaxOutputTokens
    ) {
        self.baseURL = baseURL
        self.model = model
        self.token = token
        self.authScheme = authScheme
        self.transport = transport
        self.maxTokens = maxTokens
    }

    private struct RequestBody: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let maxTokens: Int
        let system: String
        let messages: [Message]

        enum CodingKeys: String, CodingKey {
            case model
            case maxTokens = "max_tokens"
            case system
            case messages
        }
    }

    private struct ResponseEnvelope: Decodable {
        struct Block: Decodable { let text: String? }
        let content: [Block]?
    }

    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
        var httpRequest = URLRequest(url: baseURL.appendingPathComponent("messages"))
        httpRequest.httpMethod = "POST"
        httpRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        httpRequest.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        switch authScheme {
        case .bearer:
            httpRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        case .anthropicApiKey:
            httpRequest.setValue(token, forHTTPHeaderField: "x-api-key")
        }
        httpRequest.httpBody = try Self.encodeBody(request, model: model, maxTokens: maxTokens)

        let (data, response) = try await transport.send(httpRequest)
        guard (200..<300).contains(response.statusCode) else {
            throw SummarizationError.http(status: response.statusCode, body: data)
        }
        let text = try Self.extractText(from: data)
        var summary = try SummaryDecoding.decodeSummary(fromModelText: text)
        summary.cutOffAtTokens = StopReason.cutOffTokens(in: data, maxTokens: maxTokens)
        return summary
    }

    static func encodeBody(
        _ request: SummarizationRequest,
        model: String,
        maxTokens: Int
    ) throws -> Data {
        let body = RequestBody(
            model: model,
            maxTokens: maxTokens,
            system: SummaryPrompt.instruction(),
            messages: [.init(role: "user", content: SummaryPrompt.userContent(request))]
        )
        return try JSONEncoder().encode(body)
    }

    static func extractText(from data: Data) throws -> String {
        guard let env = try? JSONDecoder().decode(ResponseEnvelope.self, from: data) else {
            throw SummarizationError.decode("Could not decode the provider response envelope")
        }
        let joined = (env.content ?? []).compactMap { $0.text }.joined()
        guard !joined.isEmpty else {
            throw SummarizationError.decode("Provider response contained no text output")
        }
        return joined
    }
}
