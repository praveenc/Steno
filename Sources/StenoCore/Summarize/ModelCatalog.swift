import Foundation

/// A model a provider can be pointed at: the identifier passed to the provider
/// and a human-facing label for the Settings picker. For kiro-cli the id is a
/// model alias; for Bedrock it is an inference-profile id.
struct ModelOption: Equatable, Sendable, Identifiable {
    let id: String
    let label: String

    init(id: String, label: String? = nil) {
        self.id = id
        if let label, !label.isEmpty {
            self.label = label
        } else {
            self.label = id
        }
    }
}

/// The models a provider offers, and why the live list could not be read.
struct ModelListing: Equatable, Sendable {
    var options: [ModelOption]
    /// A short reason the live list failed; nil when it loaded, or when the
    /// provider has no live list. On failure `options` is the built-in list.
    var failure: String?
}

/// Supplies the selectable models for a provider.
///
/// kiro-cli and Bedrock are listed live: kiro-cli through
/// `kiro-cli chat --list-models`, Bedrock through the control-plane
/// `ListInferenceProfiles` API signed with the configured AWS profile. Each has
/// a built-in list that Settings shows until the live list returns and whenever
/// it fails. The Anthropic direct API is curated: its Models API needs the key
/// before the list can load. The Settings "Custom" field covers anything not
/// listed for any provider.
enum ModelCatalog {
    /// Built-in Bedrock Anthropic inference-profile ids. The default (Opus 5.5)
    /// is listed first so it heads the Settings dropdown.
    static let bedrockModels: [ModelOption] = [
        ModelOption(id: "global.anthropic.claude-opus-5-5", label: "Claude Opus 5.5"),
        ModelOption(id: "global.anthropic.claude-sonnet-5-5", label: "Claude Sonnet 5.5"),
        ModelOption(id: "global.anthropic.claude-opus-5", label: "Claude Opus 5"),
        ModelOption(id: "global.anthropic.claude-sonnet-5", label: "Claude Sonnet 5"),
        ModelOption(id: "global.anthropic.claude-opus-4-8", label: "Claude Opus 4.8"),
        ModelOption(id: "global.anthropic.claude-opus-4-7", label: "Claude Opus 4.7"),
        ModelOption(id: "global.anthropic.claude-sonnet-4-6", label: "Claude Sonnet 4.6")
    ]

    /// Curated Anthropic direct API model ids, from the Anthropic models
    /// overview. The provider default (Sonnet 5) is listed first so it heads the
    /// Settings dropdown.
    static let anthropicModels: [ModelOption] = [
        ModelOption(id: AnthropicMessagesProvider.defaultModel, label: "Claude Sonnet 5"),
        ModelOption(id: "claude-opus-5", label: "Claude Opus 5"),
        ModelOption(id: "claude-fable-5-1", label: "Claude Fable 5.1"),
        ModelOption(id: "claude-haiku-4-5-20251001", label: "Claude Haiku 4.5")
    ]

    /// Built-in kiro-cli model aliases, default first. Each reads by its alias,
    /// the name kiro-cli itself shows.
    static let kiroFallbackModels: [ModelOption] = [
        "claude-opus-5.5", "claude-sonnet-5.5", "claude-opus-5", "claude-sonnet-5",
        "claude-opus-4.8", "claude-opus-4.7", "claude-sonnet-4.6"
    ].map { ModelOption(id: $0) }

    /// Built-in OpenRouter models, shown until the live list loads and when it
    /// fails. The free router heads it as the default.
    static let openRouterModels: [ModelOption] = [
        ModelOption(id: OpenRouterProvider.defaultModel, label: "Free router (picks a free model)")
    ]

    /// Whether an OpenRouter model is free: a `:free` variant, or the free
    /// router. Pricing is not used, since some zero-priced entries are not chat
    /// models.
    static func isFreeOpenRouterModel(_ id: String) -> Bool {
        id.hasSuffix(":free") || id == OpenRouterProvider.defaultModel
    }

    /// The deadline for one live listing call. Settings shows the built-in list
    /// meanwhile, so it stays short.
    static let listTimeout: TimeInterval = 15

    /// The built-in list for `family`.
    static func builtIn(for family: ProviderFamily) -> [ModelOption] {
        switch family {
        case .anthropicMessages: anthropicModels
        case .bedrockRuntimeSigV4, .openAICompatible: bedrockModels
        case .kiroCLI: kiroFallbackModels
        case .openRouter: openRouterModels
        }
    }

    /// `options` with `model` added at the end when it is not listed, so the
    /// picker always shows the model the settings hold.
    static func including(_ model: String, in options: [ModelOption], family: ProviderFamily) -> [ModelOption] {
        guard !model.isEmpty, !options.contains(where: { $0.id == model }) else { return options }
        let known = builtIn(for: family).first { $0.id == model }
        return options + [known ?? ModelOption(id: model)]
    }

    // MARK: - kiro-cli

    /// List kiro-cli's models. Any failure returns the built-in list with the
    /// reason; this never throws.
    static func discoverKiro(
        binaryPath: String = KiroCLIProvider.resolveBinaryPath(),
        isExecutable: @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) },
        runProcess: @Sendable (String, [String], Data?) async throws -> Data = KiroCLIProvider.runProcess(
            timeout: listTimeout,
            timeoutError: { .noAccess("kiro-cli did not answer within \(Int($0)) seconds") }
        )
    ) async -> ModelListing {
        guard isExecutable(binaryPath) else {
            return ModelListing(options: kiroFallbackModels, failure: "kiro-cli was not found")
        }
        do {
            let data = try await runProcess(binaryPath, ["chat", "--list-models"], nil)
            let parsed = parseKiroModels(String(decoding: data, as: UTF8.self))
            guard !parsed.isEmpty else {
                return ModelListing(options: kiroFallbackModels, failure: "kiro-cli listed no models")
            }
            return ModelListing(options: parsed)
        } catch {
            return ModelListing(options: kiroFallbackModels, failure: reason(error))
        }
    }

    /// Parse the table `kiro-cli chat --list-models` prints:
    /// `[* ]<id>  <rate>  <description>`, columns separated by two or more
    /// spaces or a tab, `*` marking kiro's default. A row needs an id, a rate
    /// that starts with a digit, and a description; any other line (the
    /// heading, blank lines, notices) is skipped. Each model reads by its alias.
    static func parseKiroModels(_ text: String) -> [ModelOption] {
        var seen = Set<String>()
        var options: [ModelOption] = []
        for raw in KiroCLIProvider.stripTerminalControl(text).split(whereSeparator: \.isNewline) {
            var line = Substring(raw.trimmingCharacters(in: .whitespaces))
            if line.hasPrefix("*") { line = line.dropFirst().drop { $0 == " " || $0 == "\t" } }
            let columns = line.split(separator: /\t[ \t]*|  [ \t]*/)
            guard columns.count >= 3,
                  let id = columns.first.map(String.init),
                  id.allSatisfy({ $0.isLetter || $0.isNumber || "._:/-".contains($0) }),
                  columns[1].first?.isNumber == true,
                  seen.insert(id).inserted else { continue }
            options.append(ModelOption(id: id))
        }
        return options
    }

    // MARK: - Bedrock

    /// A short-deadline transport for listing calls; the inference transport
    /// allows an hour per request.
    static let listTransport: HTTPTransport = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = listTimeout
        config.timeoutIntervalForResource = listTimeout
        return URLSessionTransport(session: URLSession(configuration: config))
    }()

    /// The most pages to follow, so a server that repeats a token cannot loop.
    static let maxPages = 20

    /// List the Anthropic Claude inference profiles Bedrock offers in `region`,
    /// following `nextToken`. Any failure returns the built-in list with the
    /// reason; this never throws.
    static func discoverBedrock(
        region: String,
        credentials: AWSCredentialProviding,
        transport: HTTPTransport = listTransport,
        now: @Sendable () -> Date = { Date() }
    ) async -> ModelListing {
        do {
            let creds = try await credentials.resolve()
            var profiles: [BedrockProfile] = []
            var token: String?
            for _ in 0..<maxPages {
                var items = [
                    URLQueryItem(name: "typeEquals", value: "SYSTEM_DEFINED"),
                    URLQueryItem(name: "maxResults", value: "1000")
                ]
                if let token { items.append(URLQueryItem(name: "nextToken", value: token)) }
                var components = URLComponents()
                components.scheme = "https"
                components.host = "bedrock.\(region).amazonaws.com"
                components.path = "/inference-profiles"
                components.percentEncodedQuery = AWSSigV4.canonicalQuery(items)
                guard let url = components.url else { throw SummarizationError.notConfigured("Invalid region \(region)") }

                var request = URLRequest(url: url)
                request.httpMethod = "GET"
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                let signed = AWSSigV4.sign(
                    method: "GET", url: url, region: region, service: "bedrock",
                    payload: Data(), credentials: creds, date: now()
                )
                for (name, value) in signed { request.setValue(value, forHTTPHeaderField: name) }

                let (data, response) = try await transport.send(request)
                guard (200..<300).contains(response.statusCode) else {
                    return ModelListing(options: bedrockModels, failure: httpReason(response.statusCode, data))
                }
                let page = try parseBedrockPage(data)
                profiles += page.profiles
                token = page.nextToken
                if token == nil { break }
            }
            let options = bedrockOptions(profiles)
            guard !options.isEmpty else {
                return ModelListing(options: bedrockModels, failure: "Bedrock listed no Claude models")
            }
            return ModelListing(options: options)
        } catch {
            return ModelListing(options: bedrockModels, failure: reason(error))
        }
    }

    struct BedrockProfile: Equatable, Sendable {
        let id: String
        let name: String
    }

    /// One `ListInferenceProfiles` page: its active Anthropic Claude profiles
    /// and the token for the next page. Other providers' profiles are dropped.
    static func parseBedrockPage(_ data: Data) throws -> (profiles: [BedrockProfile], nextToken: String?) {
        struct Page: Decodable {
            struct Summary: Decodable {
                let inferenceProfileId: String
                let inferenceProfileName: String?
                let status: String?
            }
            let inferenceProfileSummaries: [Summary]?
            let nextToken: String?
        }
        guard let page = try? JSONDecoder().decode(Page.self, from: data) else {
            throw SummarizationError.decode("Bedrock returned an unreadable model list")
        }
        let profiles = (page.inferenceProfileSummaries ?? [])
            .filter { $0.inferenceProfileId.contains("anthropic.claude") && ($0.status ?? "ACTIVE") == "ACTIVE" }
            .map { BedrockProfile(id: $0.inferenceProfileId, name: $0.inferenceProfileName ?? "") }
        let token = page.nextToken.flatMap { $0.isEmpty ? nil : $0 }
        return (profiles, token)
    }

    /// One option per model: the `global.` profile when there is one, else the
    /// `us.` one, else the first listed. Built-in models lead in built-in order;
    /// the rest follow by label, descending, so each family reads newest first.
    /// A label is the profile name from "Claude" on ("US Anthropic Claude Opus
    /// 5.5" reads "Claude Opus 5.5").
    static func bedrockOptions(_ profiles: [BedrockProfile]) -> [ModelOption] {
        func base(_ id: String) -> Substring {
            id.firstIndex(of: ".").map { id[id.index(after: $0)...] } ?? Substring(id)
        }
        func rank(_ id: String) -> Int {
            id.hasPrefix("global.") ? 0 : id.hasPrefix("us.") ? 1 : 2
        }
        var chosen: [Substring: BedrockProfile] = [:]
        var order: [Substring] = []
        for profile in profiles {
            let key = base(profile.id)
            if let current = chosen[key] {
                if rank(profile.id) < rank(current.id) { chosen[key] = profile }
            } else {
                chosen[key] = profile
                order.append(key)
            }
        }
        let options = order.compactMap { chosen[$0] }.map { profile in
            let label = profile.name.range(of: "Claude").map { String(profile.name[$0.lowerBound...]) }
            return ModelOption(id: profile.id, label: label)
        }
        let builtInIds = bedrockModels.map(\.id)
        let known = builtInIds.compactMap { id in options.first { $0.id == id } }
        let rest = options
            .filter { !builtInIds.contains($0.id) }
            .sorted { $0.label.localizedStandardCompare($1.label) == .orderedDescending }
        return known + rest
    }

    // MARK: - OpenRouter

    /// List OpenRouter's models from the public `GET /models`. The free router
    /// leads, then models by label. Any failure returns the built-in list with
    /// the reason; this never throws.
    static func discoverOpenRouter(
        baseURL: URL = OpenRouterProvider.defaultBaseURL,
        transport: HTTPTransport = listTransport
    ) async -> ModelListing {
        var request = URLRequest(url: baseURL.appendingPathComponent("models"))
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await transport.send(request)
            guard (200..<300).contains(response.statusCode) else {
                return ModelListing(options: openRouterModels, failure: "HTTP \(response.statusCode)")
            }
            let options = try parseOpenRouterModels(data)
            guard !options.isEmpty else {
                return ModelListing(options: openRouterModels, failure: "OpenRouter listed no models")
            }
            return ModelListing(options: options)
        } catch {
            return ModelListing(options: openRouterModels, failure: reason(error))
        }
    }

    /// The `data[]` of OpenRouter's model list as options: the free router
    /// first (added when absent), the rest sorted by label. An empty list stays
    /// empty so the caller reports it.
    static func parseOpenRouterModels(_ data: Data) throws -> [ModelOption] {
        struct Page: Decodable {
            struct Model: Decodable { let id: String; let name: String? }
            let data: [Model]
        }
        guard let page = try? JSONDecoder().decode(Page.self, from: data) else {
            throw SummarizationError.decode("OpenRouter returned an unreadable model list")
        }
        guard !page.data.isEmpty else { return [] }
        var seen: Set<String> = [OpenRouterProvider.defaultModel]
        let models = page.data
            .filter { !$0.id.isEmpty && seen.insert($0.id).inserted }
            .map { ModelOption(id: $0.id, label: $0.name) }
            .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
        return openRouterModels + models
    }

    // MARK: - Reasons

    private static func reason(_ error: Error) -> String {
        switch error as? SummarizationError {
        case .notConfigured(let m), .noAccess(let m), .network(let m), .decode(let m): m
        case nil: error.localizedDescription
        }
    }

    /// "HTTP 403: <AWS message>", the message clipped so the footnote stays short.
    private static func httpReason(_ status: Int, _ body: Data) -> String {
        let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        guard let message = (json?["message"] ?? json?["Message"]) as? String, !message.isEmpty else {
            return "HTTP \(status)"
        }
        return "HTTP \(status): " + (message.count > 160 ? String(message.prefix(160)) + "..." : message)
    }
}

/// The per-app-run cache of live model lists, keyed by provider, AWS profile,
/// and region. Only a list that loaded is cached, so a failure is retried the
/// next time Settings asks.
actor ModelDiscovery {
    struct Key: Hashable, Sendable {
        let family: ProviderFamily
        let awsProfile: String
        let region: String

        /// The key for `settings`: the profile and region only matter to Bedrock.
        init(family: ProviderFamily, settings: SummarizationSettings) {
            self.family = family
            let bedrock = family == .bedrockRuntimeSigV4
            awsProfile = bedrock ? settings.awsProfileName : ""
            region = bedrock ? BedrockRuntimeProvider.region(fromHost: settings.endpointBaseURL.host ?? "") : ""
        }
    }

    static let shared = ModelDiscovery()

    private var cache: [Key: [ModelOption]] = [:]
    private let fetch: @Sendable (Key) async -> ModelListing

    init(fetch: @escaping @Sendable (Key) async -> ModelListing = ModelDiscovery.liveFetch) {
        self.fetch = fetch
    }

    func listing(for key: Key) async -> ModelListing {
        if let options = cache[key] { return ModelListing(options: options) }
        let listing = await fetch(key)
        if listing.failure == nil { cache[key] = listing.options }
        return listing
    }

    static let liveFetch: @Sendable (Key) async -> ModelListing = { key in
        switch key.family {
        case .kiroCLI:
            await ModelCatalog.discoverKiro()
        case .bedrockRuntimeSigV4:
            await ModelCatalog.discoverBedrock(
                region: key.region,
                credentials: AWSCredentialResolver(profile: key.awsProfile)
            )
        case .openRouter:
            await ModelCatalog.discoverOpenRouter()
        case .anthropicMessages, .openAICompatible:
            ModelListing(options: ModelCatalog.builtIn(for: key.family))
        }
    }
}
