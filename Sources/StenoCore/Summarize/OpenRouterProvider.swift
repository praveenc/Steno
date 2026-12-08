import Foundation

/// Summarization through OpenRouter's Chat Completions API.
///
/// One key reaches hundreds of models, some free (ids ending in `:free`, and the
/// `openrouter/free` router, which picks a free model per request). The request
/// is non-streaming; the note is the first choice's message content.
struct OpenRouterProvider: SummarizationProvider {
    static let defaultBaseURL = URL(string: "https://openrouter.ai/api/v1")!
    /// The free router: a fresh key works at once and never bills.
    static let defaultModel = "openrouter/free"
    /// The variable OpenRouter's docs use, read when no key is stored.
    static let environmentKeyName = "OPENROUTER_API_KEY"
    /// App attribution headers OpenRouter reads; they carry no secret.
    static let appTitle = "Steno"
    static let appReferer = "https://github.com/praveenc/Steno"

    let baseURL: URL
    let model: String
    let token: String
    let transport: HTTPTransport
    let maxTokens: Int

    private struct RequestBody: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let messages: [Message]
        let maxTokens: Int

        enum CodingKeys: String, CodingKey {
            case model, messages
            case maxTokens = "max_tokens"
        }
    }

    private struct ResponseEnvelope: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message?
            let finishReason: String?
            enum CodingKeys: String, CodingKey { case message; case finishReason = "finish_reason" }
        }
        struct ErrorBody: Decodable { let message: String? }
        let choices: [Choice]?
        let error: ErrorBody?
    }

    func summarize(_ request: SummarizationRequest) async throws -> MeetingSummary {
        var httpRequest = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        httpRequest.httpMethod = "POST"
        httpRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        httpRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        httpRequest.setValue(Self.appTitle, forHTTPHeaderField: "X-Title")
        httpRequest.setValue(Self.appReferer, forHTTPHeaderField: "HTTP-Referer")
        httpRequest.httpBody = try Self.encodeBody(request, model: model, maxTokens: maxTokens)

        let (data, response) = try await transport.send(httpRequest)
        guard (200..<300).contains(response.statusCode) else {
            throw SummarizationError.http(status: response.statusCode, body: data)
        }
        let (text, finishReason) = try Self.extractText(from: data)
        var summary = try SummaryDecoding.decodeSummary(fromModelText: text)
        summary.cutOffAtTokens = finishReason == "length" ? maxTokens : nil
        return summary
    }

    static func encodeBody(_ request: SummarizationRequest, model: String, maxTokens: Int) throws -> Data {
        let body = RequestBody(
            model: model,
            messages: [
                .init(role: "system", content: SummaryPrompt.instruction()),
                .init(role: "user", content: SummaryPrompt.userContent(request))
            ],
            maxTokens: maxTokens
        )
        return try JSONEncoder().encode(body)
    }

    /// The first choice's text and finish reason. An `error` object (OpenRouter
    /// can report an upstream failure inside a 200) fails with its message.
    static func extractText(from data: Data) throws -> (text: String, finishReason: String?) {
        guard let env = try? JSONDecoder().decode(ResponseEnvelope.self, from: data) else {
            throw SummarizationError.decode("Could not decode the provider response envelope")
        }
        let choice = env.choices?.first
        if let text = choice?.message?.content, !text.isEmpty {
            return (text, choice?.finishReason)
        }
        if let message = env.error?.message, !message.isEmpty {
            throw SummarizationError.noAccess("OpenRouter: \(message)")
        }
        throw SummarizationError.decode("Provider response contained no text output")
    }
}
