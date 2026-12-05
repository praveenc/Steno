import Foundation

/// Summarization over the Amazon Bedrock runtime InvokeModel API, signed with
/// SigV4.
///
/// Claude on Bedrock answers on the native Anthropic Messages shape wrapped in
/// Bedrock's invoke envelope (content is an array of typed blocks, and the
/// model version is carried as `anthropic_version`). Credentials are resolved
/// at call time from the environment, a static profile, or a credential_process
/// such as isengardcli, so no long-lived key is stored. It is the default
/// provider family (`SummarizationSettings.defaults`); Anthropic and kiro-cli
/// are the other choices in `ProviderFamily.selectable`.
struct BedrockRuntimeProvider: SummarizationProvider {
    let endpointBaseURL: URL
    let model: String
    let transport: HTTPTransport
    let credentials: AWSCredentialProviding
    let maxTokens: Int

    init(
        endpointBaseURL: URL,
        model: String,
        transport: HTTPTransport,
        credentials: AWSCredentialProviding,
        maxTokens: Int = SummarizationSettings.defaultMaxOutputTokens
    ) {
        self.endpointBaseURL = endpointBaseURL
        self.model = model
        self.transport = transport
        self.credentials = credentials
        self.maxTokens = maxTokens
    }

    private struct RequestBody: Encodable {
        struct Block: Encodable { let type: String; let text: String }
        struct Message: Encodable { let role: String; let content: [Block] }
        let anthropicVersion: String
        let maxTokens: Int
        let system: String
        let messages: [Message]

        enum CodingKeys: String, CodingKey {
            case anthropicVersion = "anthropic_version"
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
        let creds = try await credentials.resolve()
        let url = endpointBaseURL
            .appendingPathComponent("model")
            .appendingPathComponent(model)
            .appendingPathComponent("invoke")
        let region = Self.region(fromHost: url.host ?? "")
        let body = try Self.encodeBody(request, maxTokens: maxTokens)

        var httpRequest = URLRequest(url: url)
        httpRequest.httpMethod = "POST"
        httpRequest.httpBody = body
        httpRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        httpRequest.setValue("application/json", forHTTPHeaderField: "Accept")

        let signed = AWSSigV4.sign(
            method: "POST",
            url: url,
            region: region,
            service: "bedrock",
            payload: body,
            credentials: creds,
            date: Date()
        )
        for (name, value) in signed {
            httpRequest.setValue(value, forHTTPHeaderField: name)
        }

        let (data, response) = try await transport.send(httpRequest)
        guard (200..<300).contains(response.statusCode) else {
            throw SummarizationError.http(status: response.statusCode, body: data)
        }
        let text = try Self.extractText(from: data)
        var summary = try SummaryDecoding.decodeSummary(fromModelText: text)
        summary.cutOffAtTokens = StopReason.cutOffTokens(in: data, maxTokens: maxTokens)
        return summary
    }

    static func encodeBody(_ request: SummarizationRequest, maxTokens: Int) throws -> Data {
        let body = RequestBody(
            anthropicVersion: "bedrock-2023-05-31",
            maxTokens: maxTokens,
            system: SummaryPrompt.instruction(),
            messages: [
                .init(
                    role: "user",
                    content: [.init(type: "text", text: SummaryPrompt.userContent(request))]
                )
            ]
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

    /// Parse the region from a Bedrock runtime host of the form
    /// `bedrock-runtime.<region>.amazonaws.com`. Falls back to us-west-2.
    static func region(fromHost host: String) -> String {
        let parts = host.split(separator: ".")
        if parts.count >= 2, parts[0].hasPrefix("bedrock") {
            return String(parts[1])
        }
        return "us-west-2"
    }
}
