import Foundation
import Testing
@testable import StenoCore

private func request() -> SummarizationRequest {
    SummarizationRequest(
        transcript: "Alice: hello\nBob: hi",
        title: "Weekly sync",
        platform: "Zoom",
        date: Date(timeIntervalSinceReferenceDate: 0)
    )
}

@Suite("Summary JSON decoding")
struct SummaryDecodingTests {
    @Test("Plain JSON object decodes")
    func plain() throws {
        let s = try SummaryDecoding.decodeSummary(fromModelText: sampleSummaryJSON)
        #expect(s.title == "Weekly sync")
        #expect(s.participants == ["Alice", "Bob"])
        #expect(s.actionItems.first?.owner == "Alice")
    }

    @Test("Fenced JSON is unwrapped and decoded")
    func fenced() throws {
        let fenced = "```json\n\(sampleSummaryJSON)\n```"
        let s = try SummaryDecoding.decodeSummary(fromModelText: fenced)
        #expect(s.title == "Weekly sync")
    }

    @Test("Prose-wrapped JSON is extracted")
    func prose() throws {
        let wrapped = "Here is your summary:\n\(sampleSummaryJSON)\nHope that helps."
        let s = try SummaryDecoding.decodeSummary(fromModelText: wrapped)
        #expect(s.decisions == ["Ship Friday"])
    }

    @Test("Missing sections default to empty (lenient decode)")
    func lenient() throws {
        let partial = "{ \"title\": \"Quick chat\", \"overview\": \"Nothing decided.\" }"
        let s = try SummaryDecoding.decodeSummary(fromModelText: partial)
        #expect(s.title == "Quick chat")
        #expect(s.participants.isEmpty)
        #expect(s.actionItems.isEmpty)
        #expect(s.topics == nil)
    }

    @Test("Empty output throws a decode error")
    func emptyThrows() {
        #expect(throws: SummarizationError.self) {
            _ = try SummaryDecoding.decodeSummary(fromModelText: "   \n  ")
        }
    }

    @Test("A Markdown note becomes the body, with title and participants parsed")
    func markdownNote() throws {
        let md = """
        # Telemetry scoping

        ## Participants
        - Alice
        - Bob

        ## Executive Summary
        The team scoped the telemetry work.

        ## Discussion
        ### Rollout
        Alice said, "ship it Friday". Bob raised a risk.
        """
        let s = try SummaryDecoding.decodeSummary(fromModelText: md)
        #expect(s.title == "Telemetry scoping")
        #expect(s.participants == ["Alice", "Bob"])
        #expect(s.body.contains("Alice said, \"ship it Friday\"."))
        #expect(s.overview.isEmpty)
        #expect(s.keyPoints.isEmpty)
    }

    @Test("A fenced Markdown note is unwrapped into the body")
    func fencedMarkdown() throws {
        let md = "```markdown\n# Sync\n\n## Participants\n- Cara\n\nBody text.\n```"
        let s = try SummaryDecoding.decodeSummary(fromModelText: md)
        #expect(s.title == "Sync")
        #expect(s.participants == ["Cara"])
        #expect(s.body.contains("Body text."))
        #expect(!s.body.contains("```"))
    }

    @Test("Prose with no JSON object and no heading becomes the body")
    func proseBody() throws {
        let s = try SummaryDecoding.decodeSummary(fromModelText: "just some prose, no heading")
        #expect(s.title.isEmpty)
        #expect(s.body == "just some prose, no heading")
    }
}

@Suite("Summary prompt")
struct SummaryPromptTests {
    @Test("The instruction requests the rich standalone structure and evidence rules")
    func richStructure() {
        let p = SummaryPrompt.instruction()
        // Required rich sections are named.
        #expect(p.contains("Executive Summary"))
        #expect(p.contains("Background and Context"))
        #expect(p.contains("Discussion"))
        #expect(p.contains("Key Decisions"))
        #expect(p.contains("Action Items"))
        // Optional rich sections are offered.
        #expect(p.contains("Strategic Considerations"))
        #expect(p.contains("Appendix"))
        // Still asks for Participants so the frontmatter can be seeded.
        #expect(p.contains("Participants"))
        // Evidence-first guardrails survive.
        #expect(p.lowercased().contains("do not invent"))
        #expect(p.contains("ONLY the"))
        // Owner + deadline expectation for action items.
        #expect(p.contains("owner") && p.contains("deadline"))
    }

    @Test("User content carries the meeting header then the transcript")
    func userContentShape() {
        let content = SummaryPrompt.userContent(request())
        #expect(content.contains("Meeting title: Weekly sync"))
        #expect(content.contains("Platform: Zoom"))
        #expect(content.contains("Transcript:"))
        #expect(content.contains("Alice: hello"))
    }

    @Test("A known duration is sent as a header line before the transcript")
    func userContentDuration() throws {
        var r = request()
        r.duration = 65 * 60
        let content = SummaryPrompt.userContent(r)
        let line = try #require(content.range(of: "Duration: 1h 05m\n"))
        let transcript = try #require(content.range(of: "Transcript:"))
        #expect(line.upperBound <= transcript.lowerBound)
    }

    @Test("An unknown or sub-minute duration sends no Duration line")
    func userContentNoDuration() {
        #expect(!SummaryPrompt.userContent(request()).contains("Duration:"))
        var short = request()
        short.duration = 30
        #expect(!SummaryPrompt.userContent(short).contains("Duration:"))
    }

    @Test("The instruction forbids tools and skills")
    func instructionForbidsTools() {
        let p = SummaryPrompt.instruction()
        #expect(p.contains("Do not call any tool"))
        #expect(p.contains("load any skill or resource"))
    }

    @Test("The Appendix takes metadata from the meeting header")
    func appendixUsesHeader() {
        #expect(SummaryPrompt.instruction().contains("from the meeting header or the transcript"))
    }
}

@Suite("OpenAI-compatible provider")
struct OpenAICompatibleProviderTests {
    private func envelope(_ modelText: String) -> String {
        let escaped = modelText
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        return "{ \"output\": [ { \"content\": [ { \"text\": \"\(escaped)\" } ] } ] }"
    }

    @Test("Builds a Responses request and decodes a summary")
    func happyPath() async throws {
        let transport = FakeTransport(json: envelope(sampleSummaryJSON))
        let provider = OpenAICompatibleProvider(
            baseURL: URL(string: "https://bedrock-mantle.us-west-2.api.aws/v1")!,
            model: "global.anthropic.claude-sonnet-4-6",
            reasoningEffort: .high,
            token: "test-token",
            transport: transport
        )
        let summary = try await provider.summarize(request())
        #expect(summary.title == "Weekly sync")

        let req = try #require(transport.lastRequest)
        #expect(req.url?.absoluteString.hasSuffix("/responses") == true)
        #expect(req.httpMethod == "POST")
        #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer test-token")
        let body = String(data: req.httpBody ?? Data(), encoding: .utf8) ?? ""
        #expect(body.contains("global.anthropic.claude-sonnet-4-6"))
        #expect(body.contains("\"effort\":\"high\""))
    }

    @Test("Prefers the output_text convenience field when present")
    func convenience() async throws {
        let escaped = sampleSummaryJSON
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        let json = "{ \"output_text\": \"\(escaped)\", \"output\": [] }"
        let transport = FakeTransport(json: json)
        let provider = OpenAICompatibleProvider(
            baseURL: URL(string: "https://api.openai.com/v1")!,
            model: "gpt-x",
            reasoningEffort: .medium,
            token: "k",
            transport: transport
        )
        let summary = try await provider.summarize(request())
        #expect(summary.title == "Weekly sync")
    }

    @Test("Non-2xx status surfaces the code and the response body")
    func httpError() async {
        let transport = FakeTransport(
            json: "{\"message\":\"model not supported on responses\"}",
            statusCode: 400
        )
        let provider = OpenAICompatibleProvider(
            baseURL: URL(string: "https://api.openai.com/v1")!,
            model: "m",
            reasoningEffort: .low,
            token: "k",
            transport: transport
        )
        do {
            _ = try await provider.summarize(request())
            Issue.record("Expected a failure")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("400"))
            #expect(message.contains("model not supported on responses"))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}

@Suite("Anthropic Messages provider")
struct AnthropicMessagesProviderTests {
    private func envelope(_ modelText: String) -> String {
        let escaped = modelText
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        return "{ \"content\": [ { \"type\": \"text\", \"text\": \"\(escaped)\" } ] }"
    }

    @Test("Builds a Messages request with bearer auth and decodes a summary")
    func bearer() async throws {
        let transport = FakeTransport(json: envelope(sampleSummaryJSON))
        let provider = AnthropicMessagesProvider(
            baseURL: URL(string: "https://bedrock-mantle.us-west-2.api.aws/v1")!,
            model: "global.anthropic.claude-sonnet-4-6",
            token: "test-token",
            authScheme: .bearer,
            transport: transport
        )
        let summary = try await provider.summarize(request())
        #expect(summary.title == "Weekly sync")

        let req = try #require(transport.lastRequest)
        #expect(req.url?.absoluteString.hasSuffix("/messages") == true)
        #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer test-token")
        #expect(req.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        let body = String(data: req.httpBody ?? Data(), encoding: .utf8) ?? ""
        #expect(body.contains("\"max_tokens\""))
    }

    @Test("Uses the x-api-key header for the Anthropic direct scheme")
    func apiKey() async throws {
        let transport = FakeTransport(json: envelope(sampleSummaryJSON))
        let provider = AnthropicMessagesProvider(
            baseURL: URL(string: "https://api.anthropic.com/v1")!,
            model: "claude",
            token: "sk-ant",
            authScheme: .anthropicApiKey,
            transport: transport
        )
        _ = try await provider.summarize(request())
        let req = try #require(transport.lastRequest)
        #expect(req.value(forHTTPHeaderField: "x-api-key") == "sk-ant")
        #expect(req.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test("Non-2xx status surfaces the code and the response body")
    func httpError() async {
        let transport = FakeTransport(
            json: "{\"error\":{\"message\":\"invalid bearer token\"}}",
            statusCode: 401
        )
        let provider = AnthropicMessagesProvider(
            baseURL: URL(string: "https://bedrock-mantle.us-west-2.api.aws/v1")!,
            model: "global.anthropic.claude-sonnet-4-6",
            token: "bad",
            authScheme: .bearer,
            transport: transport
        )
        do {
            _ = try await provider.summarize(request())
            Issue.record("Expected a failure")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("401"))
            #expect(message.contains("invalid bearer token"))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}


@Suite("URLSession transport")
struct URLSessionTransportTests {
    @Test("the production session allows an hour per request, not URLSession's minute")
    func longInferenceTimeout() {
        // A large transcript can take Claude on Bedrock many minutes; AWS
        // recommends a client read timeout of at least 3600 seconds. The
        // URLSession default of 60 seconds fails a healthy request.
        let transport = URLSessionTransport()
        #expect(URLSessionTransport.requestTimeout == 3600)
        #expect(transport.session.configuration.timeoutIntervalForRequest == 3600)
        #expect(transport.session.configuration.timeoutIntervalForResource == 3600)
    }
}
