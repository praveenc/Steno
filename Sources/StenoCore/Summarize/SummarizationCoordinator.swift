import Foundation
import Observation

/// Runs summarization best-effort and serializes it.
///
/// The pipeline reads a transcript, calls the configured provider, renders a
/// note, and writes one note file. Every failure is caught and recorded as
/// `status`; nothing here can block or break capture. A single-flight guard
/// keeps at most one summarization running at a time; further requests queue and
/// run in order. Launch-time backfill summarizes saved transcripts that still
/// lack a note.
///
/// The notes directory is resolved on demand rather than fixed at construction,
/// so changing the notes vault takes effect for the next note without a relaunch.
@MainActor
@Observable
final class SummarizationCoordinator {
    enum Status: Equatable, Sendable {
        case idle
        case summarizing(URL)
        /// `cutOffAt` is the output limit the note stopped at, when it did.
        case done(URL, cutOffAt: Int? = nil)
        case failed(String)
        case skipped(String)
        case notConfigured
    }

    private(set) var status: Status = .idle

    /// Where the settings come from. `AppModel` wires it to the Settings model,
    /// so the summarizer and the Settings page share one in-memory value.
    var settingsProvider: () -> SummarizationSettings
    private let keyResolver: KeyResolver
    private let transport: HTTPTransport
    private let notesDirectory: (SummarizationSettings) -> URL
    private let logsDirectory: () -> URL
    private let providerFactory: (SummarizationSettings, String, HTTPTransport) -> SummarizationProvider

    /// A fresh store over the notes directory for `settings`. Resolved per use
    /// so a vault change is picked up without recreating the coordinator.
    private func store(_ settings: SummarizationSettings) -> SummaryStore {
        SummaryStore(directory: notesDirectory(settings))
    }

    private struct Job { let url: URL; let context: MeetingContext }
    private var pending: [Job] = []
    private var draining = false
    /// The URL of the job currently running, so a re-trigger for the same
    /// transcript is not enqueued a second time while it is in flight.
    private var runningURL: URL?

    /// Whether a transcript belongs to the meeting being recorded. The app wires
    /// it to the capture engine; summarizing such a transcript would write a
    /// partial note, so every trigger is refused in `runPipeline`.
    var isRecording: (URL) -> Bool = { _ in false }
    static let recordingSkipReason = "Meeting is still being recorded"
    /// Why a run did nothing with summarization off, shown and logged so a
    /// Summarize press is never silently ignored.
    static let offSkipReason = "Summaries are off"
    /// Why a written note is incomplete, shown in the Notes banner and logged.
    static func cutOffDetail(_ tokens: Int) -> String {
        "Note was cut off at \(tokens.formatted()) tokens; raise Maximum note length in Settings"
    }

    /// Whether two file URLs name the same file. A directory listing returns
    /// symlink-resolved paths (`/private/var/...`), and the writer's URL may not
    /// be, so a plain `==` misses the match.
    nonisolated static func sameFile(_ a: URL, _ b: URL) -> Bool {
        a.resolvingSymlinksInPath().path == b.resolvingSymlinksInPath().path
    }

    init(
        settingsProvider: @escaping () -> SummarizationSettings,
        keyResolver: KeyResolver,
        transport: HTTPTransport,
        notesDirectory: @escaping (SummarizationSettings) -> URL = SummarizationCoordinator.resolveNotesDirectory,
        logsDirectory: @escaping () -> URL = { SummarizationLog.defaultDirectory() },
        providerFactory: @escaping (SummarizationSettings, String, HTTPTransport) -> SummarizationProvider = SummarizationCoordinator.defaultProviderFactory
    ) {
        self.settingsProvider = settingsProvider
        self.keyResolver = keyResolver
        self.transport = transport
        self.notesDirectory = notesDirectory
        self.logsDirectory = logsDirectory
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

    /// Summarize saved transcripts that have no note yet. Ordered by name so the
    /// run is deterministic. Automatic mode only: Manual means on demand, so a
    /// launch must not summarize without a user action.
    func backfill(transcriptsDirectory: URL, fileManager: FileManager = .default) async {
        let settings = settingsProvider()
        guard settings.enabled, settings.automaticOnEnd else { return }
        guard let entries = try? fileManager.contentsOfDirectory(
            at: transcriptsDirectory,
            includingPropertiesForKeys: nil
        ) else { return }
        let transcripts = entries
            .filter { $0.pathExtension == "txt" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        // One index pass; the transcripts we act on are all distinct, so a note
        // written mid-loop never needs to reappear in this snapshot.
        let notes = store(settings).index(fileManager: fileManager)
        for transcript in transcripts where notes[transcript.lastPathComponent] == nil {
            await summarize(url: transcript, context: .fromTranscript(transcript))
        }
    }

    // MARK: - Serialized entry (single-flight)

    /// Enqueue one transcript and drain the queue serially. If a drain is already
    /// in progress, this appends and returns; the active drain picks it up. A
    /// transcript already running or already queued is not enqueued again, so
    /// repeated triggers (automatic-on-end plus a manual or re-summarize click)
    /// collapse to one run rather than billing the model twice for the same file.
    func summarize(url: URL, context: MeetingContext) async {
        let alreadyKnown = runningURL.map { Self.sameFile($0, url) } ?? false
            || pending.contains { Self.sameFile($0.url, url) }
        guard !alreadyKnown else { return }
        pending.append(Job(url: url, context: context))
        guard !draining else { return }
        draining = true
        while !pending.isEmpty {
            let job = pending.removeFirst()
            runningURL = job.url
            await runPipeline(url: job.url, context: job.context)
            runningURL = nil
        }
        draining = false
    }

    // MARK: - Status queries

    /// The store over the current notes directory, for the browser to index off
    /// the main actor. Resolving it reads only the settings; `index()` reads
    /// every note.
    func notesStore() -> SummaryStore {
        store(settingsProvider())
    }

    // MARK: - Pipeline (best-effort)

    private func runPipeline(url: URL, context: MeetingContext) async {
        // One snapshot per run, so a change made mid-run cannot mix values.
        let settings = settingsProvider()

        // Append one best-effort log line for a terminal outcome. Never throws;
        // logging must not block or break summarization or capture.
        func log(_ outcome: String, detail: String? = nil, noteFile: String? = nil, durationMs: Int? = nil) {
            SummarizationLog.record(
                SummarizationLogEntry(
                    timestamp: Date(),
                    transcript: url.lastPathComponent,
                    provider: settings.providerFamily.rawValue,
                    model: settings.model,
                    outcome: outcome,
                    detail: detail,
                    noteFile: noteFile,
                    durationMs: durationMs
                ),
                directory: logsDirectory()
            )
        }

        guard settings.enabled else {
            status = .skipped(Self.offSkipReason)
            log("skipped", detail: Self.offSkipReason)
            return
        }

        guard !isRecording(url) else {
            status = .skipped(Self.recordingSkipReason)
            log("skipped", detail: Self.recordingSkipReason)
            return
        }

        guard let token = keyResolver.resolve(settings.keyReference) else {
            status = .notConfigured
            log("notConfigured", detail: "No resolvable provider key")
            return
        }
        let transcript: String
        do {
            // Strip the leading [timestamp] brackets so the model sees the same
            // bare "Speaker: text" transcript it was tuned on; the stamps are
            // only there to measure duration, not summarization signal.
            transcript = TranscriptTimestamp.strip(try String(contentsOf: url, encoding: .utf8))
        } catch {
            status = .failed("Could not read the transcript file")
            log("failed", detail: "Could not read the transcript file")
            return
        }
        guard transcript.count >= settings.minimumTranscriptCharacters else {
            status = .skipped("Transcript too short to summarize")
            log("skipped", detail: "Transcript too short to summarize")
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
        let started = Date()
        do {
            var summary = try await provider.summarize(request)
            // A real captured title (from the live session or the transcript
            // sidecar) is the scheduled meeting name and should win over the
            // AI-generated one for the note title, file name, and heading.
            if TitleHygiene.isReal(context.title) {
                summary.title = context.title
            }
            let output = try store(settings).write(
                summary: summary,
                forTranscript: url,
                date: context.date,
                platform: context.platform
            )
            status = .done(output, cutOffAt: summary.cutOffAtTokens)
            log(
                "done",
                detail: summary.cutOffAtTokens.map(Self.cutOffDetail),
                noteFile: output.lastPathComponent,
                durationMs: Self.elapsedMs(since: started)
            )
        } catch let error as SummarizationError {
            let message = Self.describe(error)
            status = .failed(message)
            log("failed", detail: message, durationMs: Self.elapsedMs(since: started))
        } catch {
            status = .failed(error.localizedDescription)
            log("failed", detail: error.localizedDescription, durationMs: Self.elapsedMs(since: started))
        }
    }

    /// Rounded wall-clock milliseconds from `start` to now.
    private static func elapsedMs(since start: Date) -> Int {
        Int((Date().timeIntervalSince(start) * 1000).rounded())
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
        case .openRouter:
            return OpenRouterProvider(
                baseURL: settings.endpointBaseURL,
                model: settings.model,
                token: token,
                transport: transport,
                maxTokens: settings.maxOutputTokens
            )
        case .anthropicMessages:
            return AnthropicMessagesProvider(
                baseURL: settings.endpointBaseURL,
                model: settings.model,
                token: token,
                authScheme: settings.authScheme,
                transport: transport,
                maxTokens: settings.maxOutputTokens
            )
        case .bedrockRuntimeSigV4:
            // SigV4 has no bearer key. The profile comes from the persisted
            // setting, never from `token`: the key reference can point at a
            // Keychain item (an older file, or a key saved for another provider),
            // and reading that value as a profile name would put the secret into
            // the credential lookup and, through its error text, into the log.
            return BedrockRuntimeProvider(
                endpointBaseURL: settings.endpointBaseURL,
                model: settings.model,
                transport: transport,
                credentials: AWSCredentialResolver(profile: settings.awsProfileName),
                maxTokens: settings.maxOutputTokens
            )
        case .kiroCLI:
            // `token` is the non-secret sentinel from KeyResolver and is ignored:
            // kiro-cli owns its own login. The binary is resolved and its
            // presence and sign-in are verified inside the provider at call time.
            return KiroCLIProvider(model: settings.model)
        }
    }

    /// The effective notes directory for a settings value: a configured vault's
    /// `Steno` subfolder, else a legacy summaries override, else the default
    /// summaries folder.
    nonisolated static func resolveNotesDirectory(_ settings: SummarizationSettings) -> URL {
        if let vault = settings.notesVaultPath, !vault.isEmpty {
            return URL(fileURLWithPath: vault, isDirectory: true)
                .appendingPathComponent("Steno", isDirectory: true)
        }
        if let path = settings.summariesDirectoryPath, !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        return SummaryStore.defaultDirectory()
    }

    /// Wire production dependencies: settings loaded from disk, Keychain and
    /// environment key resolution, URLSession transport, and a notes directory
    /// resolved from each run's settings (honoring a configured vault or
    /// override). The disk read keeps a standalone coordinator usable; the app
    /// replaces it with its Settings model in `AppModel.init`.
    static func makeDefault() -> SummarizationCoordinator {
        let settingsURL = SummarizationSettings.defaultURL()
        return SummarizationCoordinator(
            settingsProvider: { SummarizationSettings.load(from: settingsURL) },
            keyResolver: KeyResolver(),
            transport: URLSessionTransport()
        )
    }
}
