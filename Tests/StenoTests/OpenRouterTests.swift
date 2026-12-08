import Foundation
import Testing
@testable import StenoCore

@Suite("OpenRouter provider")
struct OpenRouterProviderTests {
    private let request = SummarizationRequest(
        transcript: "Alice: ship it\nBob: agreed",
        title: "Standup",
        platform: "Zoom",
        date: Date(timeIntervalSince1970: 0)
    )

    private func provider(_ transport: FakeTransport, maxTokens: Int = 4096) -> OpenRouterProvider {
        OpenRouterProvider(
            baseURL: OpenRouterProvider.defaultBaseURL,
            model: "openrouter/free",
            token: "sk-or-test",
            transport: transport,
            maxTokens: maxTokens
        )
    }

    @Test("posts chat completions with a bearer key, attribution, and max_tokens")
    func requestShape() async throws {
        let transport = FakeTransport(json: ##"{"choices":[{"message":{"content":"# Standup\nShipped."},"finish_reason":"stop"}]}"##)
        let summary = try await provider(transport).summarize(request)
        let req = try #require(transport.lastRequest)
        #expect(req.url?.absoluteString == "https://openrouter.ai/api/v1/chat/completions")
        #expect(req.httpMethod == "POST")
        #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer sk-or-test")
        #expect(req.value(forHTTPHeaderField: "X-Title") == "Steno")
        let body = try #require(JSONSerialization.jsonObject(with: req.httpBody ?? Data()) as? [String: Any])
        #expect(body["model"] as? String == "openrouter/free")
        #expect(body["max_tokens"] as? Int == 4096)
        let roles = (body["messages"] as? [[String: Any]])?.compactMap { $0["role"] as? String }
        #expect(roles == ["system", "user"])
        #expect(summary.cutOffAtTokens == nil)
        #expect(summary.body.contains("Shipped."))
    }

    @Test("finish_reason length marks the note as cut off")
    func cutOff() async throws {
        let transport = FakeTransport(json: ##"{"choices":[{"message":{"content":"# Standup\nPartial"},"finish_reason":"length"}]}"##)
        let summary = try await provider(transport, maxTokens: 2048).summarize(request)
        #expect(summary.cutOffAtTokens == 2048)
    }

    @Test("an error object in a 200 response fails with its message")
    func errorInSuccess() async {
        let transport = FakeTransport(json: #"{"error":{"message":"No endpoints found","code":404}}"#)
        await #expect(throws: SummarizationError.noAccess("OpenRouter: No endpoints found")) {
            try await provider(transport).summarize(request)
        }
    }

    @Test("HTTP 429 fails naming the status and OpenRouter's message")
    func rateLimited() async {
        let transport = FakeTransport(json: #"{"error":{"message":"Rate limit exceeded: free-models-per-day"}}"#, statusCode: 429)
        do {
            _ = try await provider(transport).summarize(request)
            Issue.record("expected a failure")
        } catch let SummarizationError.noAccess(message) {
            #expect(message.contains("HTTP 429"))
            #expect(message.contains("free-models-per-day"))
        } catch {
            Issue.record("unexpected error \(error)")
        }
    }

    @Test("the factory builds the OpenRouter provider for its family")
    func factory() {
        var settings = SummarizationSettings.defaults
        settings.providerFamily = .openRouter
        let built = SummarizationCoordinator.defaultProviderFactory(
            settings: settings, token: "k", transport: FakeTransport(json: "{}")
        )
        #expect(built is OpenRouterProvider)
    }
}

@Suite("OpenRouter models")
struct OpenRouterModelTests {
    private let listJSON = #"""
    {"data":[
      {"id":"anthropic/claude-sonnet-5","name":"Anthropic: Claude Sonnet 5"},
      {"id":"meta-llama/llama-4:free","name":"Meta: Llama 4 (free)"},
      {"id":"openrouter/free","name":"Free Models Router"},
      {"id":"","name":"blank"}
    ]}
    """#

    @Test("free means a :free id or the free router")
    func freeRule() {
        #expect(ModelCatalog.isFreeOpenRouterModel("openrouter/free"))
        #expect(ModelCatalog.isFreeOpenRouterModel("meta-llama/llama-4:free"))
        #expect(!ModelCatalog.isFreeOpenRouterModel("anthropic/claude-sonnet-5"))
        #expect(!ModelCatalog.isFreeOpenRouterModel("free/model"))
    }

    @Test("live list: free router first, blanks dropped, rest by label")
    func liveList() async throws {
        let transport = FakeTransport(json: listJSON)
        let listing = await ModelCatalog.discoverOpenRouter(transport: transport)
        #expect(listing.failure == nil)
        #expect(listing.options.map(\.id) == ["openrouter/free", "anthropic/claude-sonnet-5", "meta-llama/llama-4:free"])
        #expect(transport.lastRequest?.url?.absoluteString == "https://openrouter.ai/api/v1/models")
    }

    @Test("a failed listing falls back to the built-in list with the reason")
    func listingFails() async {
        let listing = await ModelCatalog.discoverOpenRouter(transport: FakeTransport(json: "{}", statusCode: 503))
        #expect(listing.options == ModelCatalog.openRouterModels)
        #expect(listing.failure == "HTTP 503")
    }

    @MainActor
    @Test("the free filter limits the picker to free models and persists")
    func freeFilter() async throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        let json = listJSON
        let model = SummarizationSettingsModel(
            settingsURL: url,
            secrets: FakeSecrets(),
            environment: [:],
            modelDiscovery: ModelDiscovery { _ in
                ModelListing(options: (try? ModelCatalog.parseOpenRouterModels(Data(json.utf8))) ?? [])
            }
        )
        model.selectProvider(.openRouter)
        await model.refreshModels()
        #expect(model.modelOptions.count == 3)

        model.openRouterFreeOnly = true
        #expect(model.modelOptions.map(\.id) == ["openrouter/free", "meta-llama/llama-4:free"])
        #expect(SummarizationSettings.load(from: url).openRouterFreeOnly == true)
    }
}

@MainActor
@Suite("OpenRouter settings")
struct OpenRouterSettingsTests {
    private func makeModel(secrets: FakeSecrets = FakeSecrets()) -> (SummarizationSettingsModel, URL) {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        return (SummarizationSettingsModel(settingsURL: url, secrets: secrets, environment: [:]), url)
    }

    @Test("selecting OpenRouter sets endpoint, free default model, and the env key")
    func select() {
        let (model, url) = makeModel()
        model.selectProvider(.openRouter)
        let loaded = SummarizationSettings.load(from: url)
        #expect(loaded.providerFamily == .openRouter)
        #expect(loaded.endpointBaseURL == OpenRouterProvider.defaultBaseURL)
        #expect(loaded.model == "openrouter/free")
        #expect(loaded.keyReference == .environment("OPENROUTER_API_KEY"))
        #expect(model.selectedProvider == .openRouter)
    }

    @Test("Anthropic and OpenRouter keys live in separate Keychain items")
    func separateKeys() {
        let secrets = FakeSecrets()
        let (model, _) = makeModel(secrets: secrets)
        model.selectProvider(.anthropicMessages)
        model.saveKey("anthropic-secret")
        model.selectProvider(.openRouter)
        model.saveKey("openrouter-secret")

        #expect(secrets.value(service: ProviderKeyStore.service, account: "provider-key") == "anthropic-secret")
        #expect(secrets.value(service: ProviderKeyStore.service, account: "openrouter-key") == "openrouter-secret")

        model.selectProvider(.anthropicMessages)
        #expect(model.settings.keyReference == .keychain(service: ProviderKeyStore.service, account: "provider-key"))
        model.selectProvider(.openRouter)
        model.removeKey()
        #expect(secrets.value(service: ProviderKeyStore.service, account: "provider-key") == "anthropic-secret")
        #expect(model.settings.keyReference == .environment("OPENROUTER_API_KEY"))
    }

    @Test("an older settings file loads with the free filter off")
    func olderFile() throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"providerFamily":"openRouter","model":"openrouter/free"}"#.utf8).write(to: url)
        let loaded = SummarizationSettings.load(from: url)
        #expect(loaded.providerFamily == .openRouter)
        #expect(loaded.openRouterFreeOnly == false)
    }
}
