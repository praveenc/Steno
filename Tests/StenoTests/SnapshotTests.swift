import AppKit
import Foundation
import SwiftUI
import Testing
@testable import StenoCore

/// Writes a PNG of every surface, in light and dark, for visual review. Off by
/// default; run it with a target folder:
///
///     STENO_SNAPSHOT_DIR=/tmp/steno-shots Scripts/swift.sh test --filter Snapshots
///
/// Each view is hosted in a real off-screen `NSWindow` and captured from the
/// window server, so lists, forms, toolbars, and Liquid Glass draw as they do in
/// the app (`ImageRenderer` and `cacheDisplay` drop the glass). A process may
/// capture its own windows without Screen Recording permission. The test process
/// is never the active app, so window chrome renders in its inactive state.
@MainActor
@Suite(
    "Snapshots",
    .serialized,
    .enabled(if: ProcessInfo.processInfo.environment["STENO_SNAPSHOT_DIR"] != nil)
)
struct SnapshotTests {
    private let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["STENO_SNAPSHOT_DIR"] ?? "/tmp")

    @Test("Notes")
    func notes() async throws {
        let model = try await populatedModel()
        try await snap("notes", width: 1040, height: 760) { RootView(model: model) }
        try await snap("notes-min", width: 760, height: 520) { RootView(model: model) }

        let empty = makeModel()
        empty.onboarding.isPresented = false
        try await snap("notes-empty", width: 1040, height: 760) { RootView(model: empty) }
    }

    @Test("Capture states")
    func captureStates() async throws {
        let observation = MeetingObservation(
            platform: .zoom,
            meetingId: "m-1",
            rawTitle: "Q4 planning with platform leads",
            captions: [CapturedLine(speaker: "Kyla", text: "Let's start with the roadmap.")]
        )
        let recording = try await populatedModel(source: FakeMeetingSource(Array(repeating: observation, count: 50)))
        recording.engine.tick()
        // A refresh during the meeting (Refresh, a finished summary, a relaunch)
        // lists the transcript being written; show the list as it then looks.
        await recording.notes.refresh()
        try await snap("notes-recording", width: 1040, height: 760) { RootView(model: recording) }
        try await snap("menubar-recording", width: 260, height: 300, chrome: false) { MenuBarView(model: recording) }

        let locked = makeModel(authorizer: AlwaysUntrustedAuthorizer())
        locked.onboarding.isPresented = false
        locked.engine.refreshPermission()
        // The rebuild step shows only on an ad-hoc signed build (2026-12-04).
        for adHoc in [false, true] {
            locked.isAdHocSigned = adHoc
            try await snap("notes-permission-\(adHoc ? "adhoc" : "signed")", width: 1040, height: 760) { RootView(model: locked) }
        }

        // A Slack huddle with captions off (2026-12-03): past 15 seconds with no
        // caption line the capsule and menu bar say so.
        let silent = MeetingObservation(platform: .slack, meetingId: "", rawTitle: "Huddle: Saba Nasserzadeh", captions: [])
        let noCaptions = try await populatedModel(source: FakeMeetingSource(Array(repeating: silent, count: 50)))
        let start = Date()
        noCaptions.engine.tick(now: start)
        noCaptions.engine.tick(now: start.addingTimeInterval(16))
        try await snap("notes-no-captions", width: 1040, height: 760) { RootView(model: noCaptions) }
        try await snap("menubar-no-captions", width: 260, height: 300, chrome: false) { MenuBarView(model: noCaptions) }

        let watching = try await populatedModel()
        // The list scope pair: Meetings selected by default, No summary when chosen.
        try await snap("notes-scope-all", width: 1040, height: 760) { RootView(model: watching) }
        watching.notes.listScope = .noSummary
        try await snap("notes-scope-no-summary", width: 1040, height: 760) { RootView(model: watching) }
        watching.notes.listScope = .all
        try await snap("menubar-watching", width: 260, height: 300, chrome: false) { MenuBarView(model: watching) }
        try await snap("popover-watching", width: 340, height: 200, chrome: false) { CaptureDetailPopover(model: watching) }
    }

    @Test("Summaries off")
    func summariesOff() async throws {
        // Summarize controls disabled with the mode Off (2026-12-04): rows without
        // a summary show a disabled Summarize, rows with one still open it.
        let model = try await populatedModel()
        model.summarization.mode = .off
        try await snap("notes-summaries-off", width: 1040, height: 760) { RootView(model: model) }

        // Return on a meeting without a summary still reaches the pipeline,
        // which skips it and the Notes banner says why.
        let unsummarized = try #require(model.notes.entries.first { !$0.hasSummary })
        await model.notes.summarize(unsummarized)
        #expect(model.summarizer.status == .skipped(SummarizationCoordinator.offSkipReason))
        try await snap("notes-summaries-off-banner", width: 1040, height: 760) { RootView(model: model) }

        // A saved last transcript, so the popover and menu bar offer Summarize.
        let observation = MeetingObservation(
            platform: .zoom,
            meetingId: "m-1",
            rawTitle: "Q4 planning with platform leads",
            captions: [CapturedLine(speaker: "Kyla", text: "Let's start with the roadmap.")]
        )
        let saved = try await populatedModel(source: FakeMeetingSource([observation]))
        saved.summarization.mode = .off
        saved.engine.tick()
        saved.engine.finishCurrentSession()
        _ = try #require(saved.engine.lastSaved)
        try await snap("popover-summaries-off", width: 340, height: 260, chrome: false) { CaptureDetailPopover(model: saved) }
        try await snap("menubar-summaries-off", width: 260, height: 300, chrome: false) { MenuBarView(model: saved) }
    }

    @Test("Settings")
    func settings() async throws {
        let model = try await populatedModel()
        model.surface = .settings
        for category in SettingsCategory.allCases {
            model.settingsCategory = category
            try await snap("settings-\(category.rawValue)", width: 1040, height: 760) { RootView(model: model) }
        }
        // A change just made: the "Saved" mark beside the section picker.
        model.settingsCategory = .general
        model.saved.noteChange(at: .now)
        try await snap("settings-general-saved", width: 1040, height: 760) { RootView(model: model) }
        model.settingsCategory = .provider
        model.summarization.selectProvider(.anthropicMessages)
        try await snap("settings-provider-anthropic", width: 1040, height: 760) { RootView(model: model) }
        model.summarization.selectProvider(.kiroCLI)
        try await snap("settings-provider-kiro", width: 1040, height: 760) { RootView(model: model) }

        // The AWS profile picker (2026-12-04): the chosen profile verified
        // against STS, and one that fails with the reason.
        for (name, status) in [("verified", 200), ("failed", 403)] {
            let profile = try await populatedModel(profileVerifier: .offline(status: status))
            profile.surface = .settings
            profile.settingsCategory = .provider
            try await snap("settings-provider-profile-\(name)", width: 1040, height: 760) { RootView(model: profile) }
        }

        // The live model list failed (2026-12-04): the built-in list and a
        // footnote with the reason.
        let failed = makeModel(modelDiscovery: .failing("HTTP 403: User is not authorized to perform: bedrock:ListInferenceProfiles"))
        failed.onboarding.isPresented = false
        failed.surface = .settings
        failed.settingsCategory = .provider
        await failed.summarization.refreshModels()
        try await snap("settings-provider-models-failed", width: 1040, height: 760) { RootView(model: failed) }
    }

    @Test("Onboarding")
    func onboarding() async throws {
        let model = makeModel()
        for step in OnboardingStep.allCases {
            try await snap("onboarding-\(step.rawValue)", width: 480, height: 470, chrome: false) {
                OnboardingView(model: model)
            }
            if step != .done { model.onboarding.advance() }
        }
    }

    // MARK: - Fixtures

    private func makeModel(
        source: any MeetingSource = NullMeetingSource(),
        authorizer: any AccessibilityAuthorizing = AlwaysTrustedAuthorizer(),
        modelDiscovery: ModelDiscovery = .offline
    ) -> AppModel {
        SurfaceRenderingTests().makeModel(
            transcripts: summTempDir(),
            summaries: summTempDir(),
            source: source,
            authorizer: authorizer,
            modelDiscovery: modelDiscovery
        )
    }

    /// A model over a realistic archive: meetings this week, last week, and a
    /// few weeks back, some summarized, one with a long title, one untitled.
    private func populatedModel(
        source: any MeetingSource = NullMeetingSource(),
        profileVerifier: AWSProfileVerifier = .offline()
    ) async throws -> AppModel {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        let fm = FileManager.default
        try fm.createDirectory(at: transcripts, withIntermediateDirectories: true)
        try fm.createDirectory(at: summaries, withIntermediateDirectories: true)

        let meetings: [(platform: String, title: String, daysAgo: Int, hour: Int, minutes: Int, summarized: Bool)] = [
            ("Zoom", "Q4 roadmap review", 0, 10, 52, true),
            ("Slack", "Design sync", 0, 8, 18, false),
            ("Zoom", "1:1 with Kyla", 1, 15, 30, true),
            ("WebEx", "Customer escalation: billing incident retrospective and follow-ups", 1, 11, 64, true),
            ("Zoom", "Platform standup", 7, 9, 15, true),
            ("Slack", "Hiring debrief", 8, 14, 41, true),
            ("Zoom", "Vendor demo", 9, 16, 37, false),
            ("Zoom", "", 22, 13, 22, false),
            ("WebEx", "Quarterly business review", 24, 10, 88, true)
        ]
        let calendar = Calendar.current
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        for (index, meeting) in meetings.enumerated() {
            let base = calendar.date(byAdding: .day, value: -meeting.daysAgo, to: .now)!
            let start = calendar.date(bySettingHour: meeting.hour, minute: 0, second: 0, of: base)!
            // An untitled meeting keeps the capture's "unknown" id, as real ones do.
            let id = meeting.title.isEmpty ? "unknown" : "m\(index)"
            let name = "\(meeting.platform)_\(id)_\(stamp.string(from: start)).txt"
            let url = transcripts.appendingPathComponent(name)
            try "Speaker: line one\nSpeaker: line two\n".write(to: url, atomically: true, encoding: .utf8)
            if !meeting.title.isEmpty {
                try TranscriptSidecar(
                    title: meeting.title,
                    platform: meeting.platform,
                    startedAt: start,
                    duration: TimeInterval(meeting.minutes * 60)
                ).write(forTranscript: url)
            }
            if meeting.summarized {
                let note = """
                ---
                title: "\(meeting.title)"
                date: "\(day.string(from: start))"
                platform: "\(meeting.platform)"
                source: "\(name)"
                ---

                # \(meeting.title)
                """
                try Data(note.utf8).write(to: summaries.appendingPathComponent("\(day.string(from: start)) \(meeting.title).md"))
            }
        }

        let model = SurfaceRenderingTests().makeModel(
            transcripts: transcripts, summaries: summaries, source: source, profileVerifier: profileVerifier)
        model.onboarding.isPresented = false
        await model.notes.refresh()
        return model
    }

    // MARK: - Capture

    private func snap<V: View>(
        _ name: String,
        width: CGFloat,
        height: CGFloat,
        chrome: Bool = true,
        @ViewBuilder _ view: () -> V
    ) async throws {
        _ = NSApplication.shared
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            // The appearance is set before the content exists, so AppKit controls
            // never draw once in the other appearance and keep stale colors.
            // Created at its final size: a zero-size window lays the toolbar out
            // with every item clipped and leaves an empty overflow chevron.
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                styleMask: chrome
                    ? [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
                    : [.borderless],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: appearance)
            let controller = NSHostingController(rootView: view().tint(.stenoBrand))
            controller.sceneBridgingOptions = .all
            window.contentViewController = controller
            window.backgroundColor = .windowBackgroundColor
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: width, height: height))
            window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
            window.orderFrontRegardless()
            // Sleep between run-loop slices: the sleep frees the main actor so
            // a view's `.task` (the model list, the AWS profile check) resumes
            // before capture, which a run loop spun inside this job never allows.
            for _ in 0..<5 {
                pumpRunLoop(0.1)
                try await Task.sleep(for: .milliseconds(100))
            }

            let image = try #require(windowImage(window.windowNumber))
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent("\(name)-\(suffix).png"))
            window.orderOut(nil)
        }
    }
}

/// Run the main run loop so windows lay out and draw. Kept synchronous:
/// `RunLoop.run(until:)` is unavailable from async code.
private func pumpRunLoop(_ seconds: TimeInterval) {
    RunLoop.main.run(until: .now + seconds)
}

/// `CGWindowListCreateImage` is marked unavailable in the macOS 15+ SDK but still
/// ships, and unlike ScreenCaptureKit it needs no permission for the caller's own
/// windows. Looked up at run time so the test target compiles against the SDK.
private func windowImage(_ windowNumber: Int) -> CGImage? {
    typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
    // RTLD_DEFAULT is (void *)-2 on Darwin and is not imported into Swift.
    guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
    let create = unsafeBitCast(symbol, to: CreateImage.self)
    // Including-window list option, bounds ignoring the shadow, best resolution.
    return create(.null, 1 << 3, UInt32(windowNumber), 1 << 0 | 1 << 3)?.takeRetainedValue()
}
