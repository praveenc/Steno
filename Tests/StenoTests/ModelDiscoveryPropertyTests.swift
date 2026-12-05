import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: the model defaults were stale (Opus 4.6, and its Bedrock id
// `global.anthropic.claude-opus-4-6` is not an inference profile at all) and
// the model list was fixed in code. The defaults move to Opus 5.5, an untouched
// old default follows them, and the picker lists what kiro-cli and Bedrock
// report, falling back to the built-in list.
@Suite("Model defaults and discovery (properties)")
struct ModelDiscoveryPropertyTests {
    static let oldKiro = ["claude-sonnet-4.6", "claude-opus-4.6"]
    static let oldBedrock = ["global.anthropic.claude-sonnet-4-6", "global.anthropic.claude-opus-4-6"]
    static let chosen = [
        "claude-opus-4.7", "claude-haiku-4.5", "global.anthropic.claude-opus-4-7",
        "us.anthropic.claude-sonnet-5", "my-model", "claude-opus-5.5", "global.anthropic.claude-opus-5-5"
    ]

    @Test("The defaults are Claude Opus 5.5 on Bedrock and kiro-cli")
    func defaults() {
        #expect(SummarizationSettings.defaults.model == "global.anthropic.claude-opus-5-5")
        #expect(KiroCLIProvider.defaultModel == "claude-opus-5.5")
    }

    @Test("An untouched old default moves to Opus 5.5; a chosen model stays")
    func migration() {
        var rng = SplitMix64(seed: 55)
        for _ in 0..<500 {
            var s = SummarizationSettings.defaults
            let kiro = Bool.random(using: &rng)
            if kiro {
                s.providerFamily = .kiroCLI
                s.keyReference = .kiroCLI
            }
            let old = kiro ? Self.oldKiro : Self.oldBedrock
            let model = (old + Self.chosen).randomElement(using: &rng)!
            s.model = model
            let n = s.normalized()
            if old.contains(model) {
                #expect(n.model == (kiro ? "claude-opus-5.5" : "global.anthropic.claude-opus-5-5"), "\(model)")
            } else {
                #expect(n.model == model, "\(model)")
            }
            #expect(n.normalized() == n, "\(model)")
        }
    }
}

// MARK: - kiro-cli table parser

@Suite("kiro-cli model list parser (properties)")
struct KiroModelListPropertyTests {
    static let ids = [
        "claude-opus-5.5", "claude-sonnet-5.5", "auto", "gpt-5.6-sol", "kimi-k3",
        "qwen3-coder-next", "amazon-ergo", "claude-haiku-4.5", "glm-5"
    ]
    static let noise = [
        "Available models (* = default):", "", "   ", "Tip: run kiro-cli login", "\u{1B}[2K",
        "Some notice  with  two-space gaps but no rate", "-----", "Note:  see  the docs for model details"
    ]

    private static func gap(_ rng: inout SplitMix64) -> String {
        Bool.random(using: &rng) ? "\t" : String(repeating: " ", count: Int.random(in: 2...9, using: &rng))
    }

    @Test("Every model row parses in order; other lines are skipped")
    func parses() {
        var rng = SplitMix64(seed: 41)
        for _ in 0..<300 {
            let expected = Array(Self.ids.shuffled(using: &rng).prefix(Int.random(in: 0...Self.ids.count, using: &rng)))
            var lines: [String] = []
            for (index, id) in expected.enumerated() {
                if Bool.random(using: &rng) { lines.append(Self.noise.randomElement(using: &rng)!) }
                let mark = index == 0 && Bool.random(using: &rng) ? "* " : String(repeating: " ", count: Int.random(in: 0...3, using: &rng))
                let rate = "\(Int.random(in: 0...9, using: &rng)).\(Int.random(in: 0...99, using: &rng))x credits"
                let description = "Model \(id) with  1M context, and \u{2014} punctuation"
                var row = mark + id + Self.gap(&rng) + rate + Self.gap(&rng) + description
                if Bool.random(using: &rng) { row = "\u{1B}[0m" + row + "\r" }
                lines.append(row)
            }
            if Bool.random(using: &rng) { lines.append(Self.noise.randomElement(using: &rng)!) }
            let text = lines.joined(separator: "\n")
            let parsed = ModelCatalog.parseKiroModels(text)
            #expect(parsed.map(\.id) == expected, "\(text)")
            #expect(parsed.allSatisfy { $0.label == $0.id }, "\(text)")
        }
    }
}

// MARK: - Bedrock ListInferenceProfiles

/// Serves `pages` in order by `nextToken`, recording each request.
private final class PagedTransport: HTTPTransport, @unchecked Sendable {
    let pages: [Data]
    let statusCode: Int
    private(set) var requests: [URLRequest] = []

    init(pages: [Data], statusCode: Int = 200) {
        self.pages = pages
        self.statusCode = statusCode
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let token = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "nextToken" }?.value
        let index = token.flatMap { Int($0.dropFirst(5)) } ?? 0
        let response = HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
        return (pages[index], response)
    }
}

private struct ListingCredentials: AWSCredentialProviding {
    var error: SummarizationError?
    func resolve() async throws -> AWSCredentials {
        if let error { throw error }
        return AWSCredentials(accessKeyId: "AKID", secretAccessKey: "SECRET", sessionToken: "TOKEN")
    }
}

@Suite("Bedrock model discovery (properties)")
struct BedrockModelDiscoveryPropertyTests {
    static let models = ["opus-5-5", "sonnet-5-5", "opus-5", "sonnet-5", "opus-4-8", "haiku-5-5", "fable-5-2", "opus-4-6-v1"]
    static let others = ["meta.llama4-maverick-17b-instruct-v1:0", "amazon.nova-pro-v1:0", "mistral.pixtral-large-2502-v1:0", "deepseek.r1-v1:0"]

    private static func summary(_ id: String, _ name: String, _ status: String = "ACTIVE") -> [String: Any] {
        ["inferenceProfileId": id, "inferenceProfileName": name, "status": status, "type": "SYSTEM_DEFINED"]
    }

    @Test("Paged lists keep Anthropic Claude only, one per model, global before us")
    func discovers() async throws {
        var rng = SplitMix64(seed: 97)
        for _ in 0..<150 {
            var summaries: [[String: Any]] = []
            // The prefixes each model may come back with: global, else us, else
            // any regional one listed.
            var expected: [String: Set<String>] = [:]
            for model in Self.models where Bool.random(using: &rng) {
                let prefixes = ["global", "us", "eu", "apac"].filter { _ in Bool.random(using: &rng) }
                guard !prefixes.isEmpty else { continue }
                for prefix in prefixes {
                    summaries.append(Self.summary("\(prefix).anthropic.claude-\(model)", "\(prefix.uppercased()) Anthropic Claude \(model)"))
                }
                expected[model] = prefixes.contains("global") ? ["global"] : prefixes.contains("us") ? ["us"] : Set(prefixes)
            }
            for other in Self.others where Bool.random(using: &rng) {
                summaries.append(Self.summary("us.\(other)", "US \(other)"))
            }
            if Bool.random(using: &rng) {
                summaries.append(Self.summary("us.anthropic.claude-legacy-1", "US Anthropic Claude Legacy", "LEGACY"))
            }
            summaries.shuffle(using: &rng)
            let pageCount = Int.random(in: 1...4, using: &rng)
            let chunk = max(1, (summaries.count + pageCount - 1) / pageCount)
            var pages: [Data] = []
            var start = 0
            repeat {
                let slice = Array(summaries[start..<min(start + chunk, summaries.count)])
                start += chunk
                var body: [String: Any] = ["inferenceProfileSummaries": slice]
                if start < summaries.count { body["nextToken"] = "page-\(pages.count + 1)" }
                pages.append(try JSONSerialization.data(withJSONObject: body))
            } while start < summaries.count

            let transport = PagedTransport(pages: pages)
            let listing = await ModelCatalog.discoverBedrock(
                region: "us-west-2", credentials: ListingCredentials(), transport: transport
            )
            #expect(transport.requests.count == pages.count)
            if expected.isEmpty {
                #expect(listing.options == ModelCatalog.bedrockModels)
                #expect(listing.failure == "Bedrock listed no Claude models")
                continue
            }
            #expect(listing.failure == nil)
            let got = Dictionary(uniqueKeysWithValues: listing.options.map { option in
                (String(option.id.drop { $0 != "." }.dropFirst().dropFirst("anthropic.claude-".count)), String(option.id.prefix { $0 != "." }))
            })
            #expect(Set(got.keys) == Set(expected.keys), "\(listing.options.map(\.id))")
            #expect(got.allSatisfy { expected[$0.key]?.contains($0.value) == true }, "\(listing.options.map(\.id))")
            #expect(listing.options.allSatisfy { $0.label.hasPrefix("Claude ") }, "\(listing.options.map(\.label))")
        }
    }

    @Test("The request is a signed GET of the documented endpoint")
    func request() async throws {
        let page = try JSONSerialization.data(withJSONObject: ["inferenceProfileSummaries": [Self.summary("global.anthropic.claude-opus-5-5", "Global Anthropic Claude Opus 5.5")]])
        let transport = PagedTransport(pages: [page])
        let listing = await ModelCatalog.discoverBedrock(region: "eu-west-1", credentials: ListingCredentials(), transport: transport)
        #expect(listing.options == [ModelOption(id: "global.anthropic.claude-opus-5-5", label: "Claude Opus 5.5")])
        let request = try #require(transport.requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.absoluteString == "https://bedrock.eu-west-1.amazonaws.com/inference-profiles?maxResults=1000&typeEquals=SYSTEM_DEFINED")
        #expect(request.value(forHTTPHeaderField: "Authorization")?.contains("/eu-west-1/bedrock/aws4_request") == true)
        #expect(request.value(forHTTPHeaderField: "X-Amz-Security-Token") == "TOKEN")
    }

    @Test("Any failure shows the built-in list and a reason")
    func fallback() async throws {
        let denied = Data(#"{"message":"User is not authorized to perform: bedrock:ListInferenceProfiles"}"#.utf8)
        let cases: [(HTTPTransport, AWSCredentialProviding, String)] = [
            (PagedTransport(pages: [denied], statusCode: 403), ListingCredentials(),
             "HTTP 403: User is not authorized to perform: bedrock:ListInferenceProfiles"),
            (PagedTransport(pages: [Data("<html>".utf8)]), ListingCredentials(), "Bedrock returned an unreadable model list"),
            (PagedTransport(pages: [Data()], statusCode: 500), ListingCredentials(), "HTTP 500"),
            (PagedTransport(pages: [Data()]), ListingCredentials(error: .notConfigured("No AWS profile named 001")), "No AWS profile named 001")
        ]
        for (transport, credentials, reason) in cases {
            let listing = await ModelCatalog.discoverBedrock(region: "us-west-2", credentials: credentials, transport: transport)
            #expect(listing.options == ModelCatalog.bedrockModels, "\(reason)")
            #expect(listing.failure == reason)
        }
    }

    @Test("A repeating nextToken stops after the page limit")
    func pageLimit() async throws {
        let page = try JSONSerialization.data(withJSONObject: [
            "inferenceProfileSummaries": [Self.summary("us.anthropic.claude-opus-5", "US Anthropic Claude Opus 5")],
            "nextToken": "page-0"
        ])
        let transport = PagedTransport(pages: [page])
        let listing = await ModelCatalog.discoverBedrock(region: "us-west-2", credentials: ListingCredentials(), transport: transport)
        #expect(transport.requests.count == ModelCatalog.maxPages)
        #expect(listing.options.map(\.id) == ["us.anthropic.claude-opus-5"])
    }
}

// MARK: - Cache

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func next() -> Int { lock.lock(); defer { lock.unlock() }; value += 1; return value }
}

@Suite("Model discovery cache")
struct ModelDiscoveryCacheTests {
    @Test("A loaded list is cached per provider and profile; a failure is retried")
    func cache() async {
        let calls = Counter()
        let discovery = ModelDiscovery { key in
            let n = calls.next()
            if key.awsProfile == "broken" { return ModelListing(options: ModelCatalog.bedrockModels, failure: "boom") }
            return ModelListing(options: [ModelOption(id: "\(key.family)-\(key.awsProfile)-\(n)")])
        }
        var settings = SummarizationSettings.defaults
        let bedrock = ModelDiscovery.Key(family: .bedrockRuntimeSigV4, settings: settings)
        let first = await discovery.listing(for: bedrock)
        #expect(await discovery.listing(for: bedrock) == first)

        settings.awsProfileName = "other"
        let other = ModelDiscovery.Key(family: .bedrockRuntimeSigV4, settings: settings)
        #expect(await discovery.listing(for: other) != first)
        // The profile only matters to Bedrock.
        #expect(ModelDiscovery.Key(family: .kiroCLI, settings: settings) == ModelDiscovery.Key(family: .kiroCLI, settings: .defaults))

        settings.awsProfileName = "broken"
        let broken = ModelDiscovery.Key(family: .bedrockRuntimeSigV4, settings: settings)
        #expect(await discovery.listing(for: broken).failure == "boom")
        #expect(await discovery.listing(for: broken).failure == "boom")
        // bedrock once, other once, broken twice: the next call is the fifth.
        #expect(calls.next() == 5)
    }
}

// MARK: - Settings model

@MainActor
@Suite("Settings model list")
struct SettingsModelListTests {
    @Test("Built-in until the live list loads; a failure keeps it and says why; a profile change reloads")
    func list() async {
        let calls = Counter()
        let discovery = ModelDiscovery { key in
            _ = calls.next()
            if key.awsProfile == "denied" { return ModelListing(options: ModelCatalog.bedrockModels, failure: "HTTP 403") }
            return ModelListing(options: [ModelOption(id: "live-\(key.family)")])
        }
        let model = SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:], modelDiscovery: discovery)
        #expect(model.modelOptions == ModelCatalog.bedrockModels)
        #expect(model.modelListFailure == nil)
        await model.refreshModels()
        #expect(model.modelOptions == [ModelOption(id: "live-bedrockRuntimeSigV4")])

        model.selectProvider(.kiroCLI)
        #expect(model.modelOptions == ModelCatalog.kiroFallbackModels)
        await model.refreshModels()
        #expect(model.modelOptions == [ModelOption(id: "live-kiroCLI")])

        model.selectProvider(.bedrockRuntimeSigV4)
        model.setAWSProfile("denied")
        #expect(model.modelOptions == ModelCatalog.bedrockModels)
        await model.refreshModels()
        #expect(model.modelOptions == ModelCatalog.bedrockModels)
        #expect(model.modelListFailure == "HTTP 403")
        // The default model is always listed, so the picker never reads it as custom.
        #expect(ModelPickerState(options: ModelCatalog.including(model.modelIdentifier, in: model.modelOptions, family: .bedrockRuntimeSigV4),
                                 activeModel: model.modelIdentifier).showsCustomField == false)
    }
}
