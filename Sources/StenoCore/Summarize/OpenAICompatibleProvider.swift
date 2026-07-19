import Foundation

/// Summarization over the OpenAI Responses API.
///
/// One implementation reaches AWS Bedrock (via the Mantle endpoint), OpenAI,
/// OpenRouter, and any OpenAI-compatible endpoint: only the base URL, model, and
/// token differ, and those are configuration. Authentication is a bearer token.
struct OpenAICompatibleProvider: SummarizationProvider {
    let baseURL: URL
    let model: String
    let reasoningEffort: ReasoningEffort
    let token: String
    let transport: HTTPTransport

    private struct RequestBody: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        struct Reasoning: Encodable { let effort: String }
        let model: String
        let input: [Message]
        let reasoning: Reasoning
    }

    // The Responses API returns an array of output items, each with content
    // parts that carry text. Some gateways also include an `output_text`
    // convenience field; prefer it when present.
    private struct ResponseEnvelope: Decodable {
        struct Item: Decodable {
            struct Part: Decodable { let text: String? }
            let content: [Part]?
        }
        let output: [Item]?
        let outputText: String?

        enum CodingKeys: String, CodingKey {
            case output
            case outputText = "output_text"
        }
    }

    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
        var httpRequest = URLRequest(url: baseURL.appendingPathComponent("responses"))
        httpRequest.httpMethod = "POST"
        httpRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        httpRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        httpRequest.httpBody = try Self.encodeBody(request, model: model, effort: reasoningEffort)

        let (data, response) = try await transport.send(httpRequest)
        guard (200..<300).contains(response.statusCode) else {
            throw SummarizationError.noAccess("Provider returned HTTP \(response.statusCode)")
        }
        let text = try Self.extractText(from: data)
        return try SummaryDecoding.decodeSummary(fromModelText: text)
    }

    static func encodeBody(
        _ request: SummarizationRequest,
        model: String,
        effort: ReasoningEffort
    ) throws -> Data {
        let body = RequestBody(
            model: model,
            input: [
                .init(role: "system", content: SummaryPrompt.instruction()),
                .init(role: "user", content: SummaryPrompt.userContent(request))
            ],
            reasoning: .init(effort: effort.rawValue)
        )
        return try JSONEncoder().encode(body)
    }

    static func extractText(from data: Data) throws -> String {
        guard let env = try? JSONDecoder().decode(ResponseEnvelope.self, from: data) else {
            throw SummarizationError.decode("Could not decode the provider response envelope")
        }
        if let convenience = env.outputText, !convenience.isEmpty {
            return convenience
        }
        let parts = (env.output ?? []).flatMap { $0.content ?? [] }.compactMap { $0.text }
        let joined = parts.joined()
        guard !joined.isEmpty else {
            throw SummarizationError.decode("Provider response contained no text output")
        }
        return joined
    }
}
