import Foundation
import Observation

/// Runs summarization best-effort and serializes it.
///
/// The pipeline reads a transcript, calls the configured provider, renders
/// Markdown, and writes one summary file. Every failure is caught and recorded
/// as `status`; nothing here can block or break capture. A single-flight guard
/// keeps at most one summarization running at a time; further requests queue and
/// run in order. Launch-time backfill summarizes saved transcripts that still
/// lack a summary.
@MainActor
@Observable
final class SummarizationCoordinator {
    enum Status: Equatable, Sendable {
        case idle
        case summarizing(URL)
        case done(URL)
        case failed(String)
        case skipped(String)
        case notConfigured
    }

    private(set) var status: Status = .idle

    private let settingsProvider: () -> SummarizationSettings
    private let keyResolver: KeyResolver
    private let transport: HTTPTransport
    private let summaryStore: SummaryStore
    private let providerFactory: (SummarizationSettings, String, HTTPTransport) -> SummarizationProvider

    private struct Job { let url: URL; let context: MeetingContext }
    private var pending: [Job] = []
    private var draining = false

    init(
        settingsProvider: @escaping () -> SummarizationSettings,
        keyResolver: KeyResolver,
        transport: HTTPTransport,
        summaryStore: SummaryStore,
        providerFactory: @escaping (SummarizationSettings, String, HTTPTransport) -> SummarizationProvider = SummarizationCoordinator.defaultProviderFactory
    ) {
        self.settingsProvider = settingsProvider
        self.keyResolver = keyResolver
        self.transport = transport
        self.summaryStore = summaryStore
        self.providerFactory = providerFactory
    }

    // MARK: - Triggers

    /// Fire-and-forget entry used by the app on capture session end.
    func handleSessionEnd(transcriptURL: URL, context: MeetingContext) {
        guard settingsProvider().automaticOnEnd else { return }
        Task { await summarize(url: transcriptURL, context: context) }
    }

    /// Fire-and-forget manual entry: runs regardless of the automatic setting.
    func summarizeManually(transcriptURL: URL, context: MeetingContext) {
        Task { await summarize(url: transcriptURL, context: context) }
    }

    /// Summarize saved transcripts that have no summary yet. Ordered by name so
    /// the run is deterministic.
    func backfill(transcriptsDirectory: URL, fileManager: FileManager = .default) async {
        guard settingsProvider().enabled else { return }
        guard let entries = try? fileManager.contentsOfDirectory(
            at: transcriptsDirectory,
            includingPropertiesForKeys: nil
        ) else { return }
        let transcripts = entries
            .filter { $0.pathExtension == "txt" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for transcript in transcripts where !summaryStore.hasSummary(forTranscript: transcript) {
            await summarize(url: transcript, context: .fromTranscript(transcript))
        }
    }

    // MARK: - Serialized entry (single-flight)

    /// Enqueue one transcript and drain the queue serially. If a drain is already
    /// in progress, this appends and returns; the active drain picks it up.
    func summarize(url: URL, context: MeetingContext) async {
        pending.append(Job(url: url, context: context))
        guard !draining else { return }
        draining = true
        while !pending.isEmpty {
            let job = pending.removeFirst()
            await runPipeline(url: job.url, context: job.context)
        }
        draining = false
    }

    // MARK: - Status queries

    /// Whether a summary already exists for a transcript. Reads the same summary
    /// store the pipeline writes to, so the browser and pipeline never disagree.
    func hasSummary(forTranscript url: URL) -> Bool {
        summaryStore.hasSummary(forTranscript: url)
    }

    /// The summary file URL for a transcript (whether or not it exists yet).
    func summaryURL(forTranscript url: URL) -> URL {
        summaryStore.summaryURL(forTranscript: url)
    }

    // MARK: - Pipeline (best-effort)

    private func runPipeline(url: URL, context: MeetingContext) async {
        let settings = settingsProvider()
        guard settings.enabled else { return }
        guard let token = keyResolver.resolve(settings.keyReference) else {
            status = .notConfigured
            return
        }
        let transcript: String
        do {
            transcript = try String(contentsOf: url, encoding: .utf8)
        } catch {
            status = .failed("Could not read the transcript file")
            return
        }
        guard transcript.count >= settings.minimumTranscriptCharacters else {
            status = .skipped("Transcript too short to summarize")
            return
        }
        status = .summarizing(url)
        let provider = providerFactory(settings, token, transport)
        let request = SummarizationRequest(
            transcript: transcript,
            title: context.title,
            platform: context.platform,
            date: context.date,
            duration: context.duration
        )
        do {
            let summary = try await provider.summarize(request)
            let markdown = SummaryMarkdownRenderer.render(summary)
            let output = try summaryStore.write(markdown: markdown, forTranscript: url)
            status = .done(output)
        } catch let error as SummarizationError {
            status = .failed(Self.describe(error))
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    private static func describe(_ error: SummarizationError) -> String {
        switch error {
        case .notConfigured(let message): return message
        case .noAccess(let message): return message
        case .network(let message): return message
        case .decode(let message): return message
        }
    }

    // MARK: - Default wiring

    nonisolated static func defaultProviderFactory(
        settings: SummarizationSettings,
        token: String,
        transport: HTTPTransport
    ) -> SummarizationProvider {
        switch settings.providerFamily {
        case .openAICompatible:
            return OpenAICompatibleProvider(
                baseURL: settings.endpointBaseURL,
                model: settings.model,
                reasoningEffort: settings.reasoningEffort,
                token: token,
                transport: transport
            )
        case .anthropicMessages:
            return AnthropicMessagesProvider(
                baseURL: settings.endpointBaseURL,
                model: settings.model,
                token: token,
                authScheme: settings.authScheme,
                transport: transport
            )
        case .bedrockRuntimeSigV4:
            // `token` carries the AWS profile name resolved by KeyResolver, not a
            // secret. Credentials are fetched fresh per call inside the provider.
            return BedrockRuntimeProvider(
                endpointBaseURL: settings.endpointBaseURL,
                model: settings.model,
                transport: transport,
                credentials: AWSCredentialResolver(profile: token)
            )
        case .kiroCLI:
            // `token` is the non-secret sentinel from KeyResolver and is ignored:
            // kiro-cli owns its own login. The binary is resolved and its
            // presence and sign-in are verified inside the provider at call time.
            return KiroCLIProvider(model: settings.model)
        }
    }

    /// Wire production dependencies: settings loaded from disk, Keychain and
    /// environment key resolution, URLSession transport, and the default
    /// summaries directory (honoring a configured override).
    static func makeDefault() -> SummarizationCoordinator {
        let settingsURL = try? SummarizationSettings.defaultURL()
        let loaded = settingsURL.map { SummarizationSettings.load(from: $0) } ?? .defaults
        let summariesDirectory: URL = {
            if let path = loaded.summariesDirectoryPath, !path.isEmpty {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
            return (try? SummaryStore.defaultDirectory())
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
                    .appendingPathComponent("Steno/summaries", isDirectory: true)
        }()
        return SummarizationCoordinator(
            settingsProvider: {
                guard let url = settingsURL else { return .defaults }
                return SummarizationSettings.load(from: url)
            },
            keyResolver: KeyResolver(),
            transport: URLSessionTransport(),
            summaryStore: SummaryStore(directory: summariesDirectory)
        )
    }
}
