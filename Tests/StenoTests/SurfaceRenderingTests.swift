import Foundation
import SwiftUI
import Testing
@testable import StenoCore

/// Renders every surface so SwiftUI actually evaluates its `body`.
///
/// Compiling a view proves nothing about whether it runs: invalid `ForEach`
/// identity, a binding into a missing value, a malformed `Shape` path, or a
/// missing environment value all fail at body-evaluation time, not at compile
/// time. `ImageRenderer` forces that evaluation off-screen.
///
/// Each assertion checks that pixels were actually drawn, not merely that an
/// image came back at the requested size. The size is imposed by the `.frame()`
/// and is reported even for a view that draws nothing, so a size-only check
/// passes on a blank image. This was verified by injecting a NaN into a `Shape`
/// path: the size assertion still passed, the drawn-pixel assertion caught it.
///
/// The tests use each model's real initializer against temporary directories, so
/// the wiring under test is the wiring the app uses.
@MainActor
@Suite("Surface rendering")
struct SurfaceRenderingTests {
    /// Render `view` and return its pixels, or nil when no image came back at the
    /// requested size.
    private func pixels<V: View>(_ view: V, width: CGFloat, height: CGFloat) -> [NSColor]? {
        let renderer = ImageRenderer(content: view.frame(width: width, height: height))
        renderer.scale = 1
        guard let image = renderer.nsImage,
              image.size == CGSize(width: width, height: height),
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        var out: [NSColor] = []
        out.reserveCapacity(bitmap.pixelsWide * bitmap.pixelsHigh)
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                if let color = bitmap.colorAt(x: x, y: y) {
                    out.append(color)
                }
            }
        }
        return out
    }

    /// How many of a render's pixels are not fully transparent.
    private func drawnPixels<V: View>(_ view: V, width: CGFloat, height: CGFloat) -> Int? {
        guard let pixels = pixels(view, width: width, height: height) else { return nil }
        return pixels.count { $0.alphaComponent > 0.01 }
    }

    /// Assert the view rendered at the requested size and drew something.
    private func expectRenders<V: View>(
        _ view: V,
        width: CGFloat,
        height: CGFloat,
        _ label: Comment,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let drawn = drawnPixels(view, width: width, height: height) else {
            Issue.record("\(label): no image at the requested size", sourceLocation: sourceLocation)
            return
        }
        #expect(drawn > 0, label, sourceLocation: sourceLocation)
    }

    /// An app model pointed at temporary directories, with no keychain access and
    /// an empty environment, so rendering touches nothing real.
    func makeModel(
        transcripts: URL,
        summaries: URL,
        source: any MeetingSource = NullMeetingSource(),
        authorizer: any AccessibilityAuthorizing = AlwaysTrustedAuthorizer(),
        profileVerifier: AWSProfileVerifier = .offline(),
        modelDiscovery: ModelDiscovery = .offline
    ) -> AppModel {
        let engine = CaptureEngine(
            source: source,
            store: TranscriptStore(directory: transcripts),
            authorizer: authorizer
        )
        let summarization = SummarizationSettingsModel(
            settingsURL: nil,
            secrets: FakeSecrets(),
            environment: [:],
            profileVerifier: profileVerifier,
            listProfiles: { _ in ["default", "dev", "staging"] },
            modelDiscovery: modelDiscovery
        )
        // The coordinator reads what the settings model holds, as the app's
        // does, so a mode set here applies.
        let coordinator = SummarizationCoordinator(
            settingsProvider: { summarization.settings },
            keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets()),
            transport: FakeTransport(json: sampleSummaryJSON),
            notesDirectory: { _ in summaries },
            // Keep the log inside the temp directory. Without this the default
            // resolves to the real ~/.steno/logs and the test writes into the
            // user's data.
            logsDirectory: { summaries.appendingPathComponent("logs", isDirectory: true) }
        )
        return AppModel(
            engine: engine,
            summarizer: coordinator,
            capture: CaptureSettingsModel(settingsURL: nil),
            summarization: summarization,
            onboarding: OnboardingModel(settingsURL: nil),
            notes: NotesBrowserModel(
                transcriptsDirectory: transcripts,
                coordinator: coordinator
            )
        )
    }

    @Test("The shell renders on both pages and every Settings section")
    func shellRenders() throws {
        let model = makeModel(transcripts: summTempDir(), summaries: summTempDir())

        #expect(model.surface == .notes)
        expectRenders(RootView(model: model), width: 1040, height: 760, "shell on Notes")

        // Settings replaces the detail pane, so it is a separate body path.
        model.surface = .settings
        for category in SettingsCategory.allCases {
            model.settingsCategory = category
            expectRenders(RootView(model: model), width: 1040, height: 760, "shell on Settings \(category)")
        }
    }

    @Test("The Settings menu command renders")
    func settingsCommandRenders() throws {
        let model = makeModel(transcripts: summTempDir(), summaries: summTempDir())
        expectRenders(SettingsCommandButton(model: model), width: 220, height: 44, "Settings command")
    }

    @Test("The shell renders with meetings listed, summarized and not")
    func shellRendersWithEntries() async throws {
        let transcripts = summTempDir()
        let summaries = summTempDir()
        try FileManager.default.createDirectory(at: transcripts, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: summaries, withIntermediateDirectories: true)
        // Two meetings in different calendar weeks, so more than one weekly
        // section is built and the section header path is evaluated.
        for name in [
            "Zoom_standup-1_2026-07-18_09-00-00.txt",
            "Slack_huddle-2_2026-07-04_15-30-00.txt"
        ] {
            try "line one\nline two\n".write(
                to: transcripts.appendingPathComponent(name),
                atomically: true,
                encoding: .utf8
            )
        }
        // Give one of them a note, so the summarized and unsummarized row layouts
        // both render.
        let note = """
        ---
        title: "Weekly planning"
        date: "2026-07-18"
        platform: "Zoom"
        source: "Zoom_standup-1_2026-07-18_09-00-00.txt"
        ---

        # Weekly planning

        ## Overview

        Body.
        """
        try Data(note.utf8).write(to: summaries.appendingPathComponent("2026-07-18 Weekly planning.md"))

        let model = makeModel(transcripts: transcripts, summaries: summaries)
        await model.notes.refresh()
        #expect(model.notes.entries.count == 2)
        #expect(model.notes.entries.contains { $0.hasSummary })
        #expect(model.notes.entries.contains { !$0.hasSummary })

        expectRenders(RootView(model: model), width: 1040, height: 760, "shell with meetings")
    }

    @Test("The menu bar panel renders")
    func menuBarRenders() throws {
        let model = makeModel(transcripts: summTempDir(), summaries: summTempDir())
        expectRenders(MenuBarView(model: model), width: 260, height: 320, "menu bar panel")
    }

    @Test("The provider form renders under every selectable provider")
    func providerFormRendersEveryProvider() throws {
        // Each provider takes a different branch of the form (AWS profile field,
        // key entry, kiro-cli notice, its own hint), so each is drawn once. The
        // settings model writes to a temp file, never the user's real settings.
        let settingsURL = summTempDir().appendingPathComponent("summarization-settings.json")
        let summarization = SummarizationSettingsModel(
            settingsURL: settingsURL,
            secrets: FakeSecrets(),
            environment: [:],
            profileVerifier: .offline(),
            listProfiles: { _ in ["default"] },
            modelDiscovery: .offline
        )
        let capture = CaptureSettingsModel(settingsURL: nil)
        for family in [ProviderFamily.bedrockRuntimeSigV4, .anthropicMessages, .kiroCLI] {
            summarization.selectProvider(family)
            #expect(summarization.selectedProvider == family)
            expectRenders(
                SettingsView(
                    summarization: summarization,
                    capture: capture,
                    category: .provider,
                    onRunSetupAgain: {}
                ),
                width: 760,
                height: 720,
                "provider form under \(family)"
            )
        }
    }

    @Test("General settings render with Screen Recording granted and not granted")
    func generalFormRendersScreenRecordingStates() {
        let summarization = SummarizationSettingsModel(
            settingsURL: nil, secrets: FakeSecrets(), environment: [:], profileVerifier: .offline(), modelDiscovery: .offline
        )
        let capture = CaptureSettingsModel(settingsURL: nil)
        for granted in [true, false] {
            expectRenders(
                SettingsView(summarization: summarization, capture: capture, category: .general,
                             onRunSetupAgain: {}, screenRecordingGranted: { granted }),
                width: 760,
                height: 900,
                "general form, Screen Recording granted: \(granted)"
            )
        }
    }

    @Test("The shared model rows render for every selectable provider")
    func modelChoiceRowsRenderPerProvider() {
        // Settings and the setup wizard both show these rows, so each provider
        // branch (AWS profile, free filter, plain picker) must render alone.
        let summarization = SummarizationSettingsModel(
            settingsURL: nil, secrets: FakeSecrets(), environment: [:], profileVerifier: .offline(), modelDiscovery: .offline
        )
        for family in ProviderFamily.selectable {
            summarization.selectProvider(family)
            expectRenders(
                Form { ModelChoiceRows(summarization: summarization) }.formStyle(.grouped),
                width: 640,
                height: 320,
                "model rows for \(family.displayName)"
            )
        }
    }

    @Test("The Screen Recording row shows its action only when not granted")
    func screenRecordingRowStates() {
        // The row is the whole of the new behavior; render each state alone so
        // a missing branch cannot hide behind the rest of the form.
        expectRenders(ScreenRecordingRow(granted: true, openSettings: {}), width: 320, height: 40, "granted")
        expectRenders(ScreenRecordingRow(granted: false, openSettings: {}), width: 420, height: 40, "not granted")
    }

    @Test("The guided setup renders at every step")
    func onboardingRendersEveryStep() throws {
        let model = makeModel(transcripts: summTempDir(), summaries: summTempDir())
        for _ in 0..<OnboardingStep.allCases.count {
            expectRenders(
                OnboardingView(model: model),
                width: 480,
                height: 470,
                "onboarding step \(model.onboarding.step)"
            )
            model.onboarding.advance()
        }
        #expect(model.onboarding.step == .done)
    }

    @Test("Every capture status presentation renders in every state")
    func statusPresentationsRenderInEveryState() throws {
        let states: [CapturePillState] = [
            .needsPermission,
            .notWatching,
            .watching,
            .recording(title: "Weekly sync", startedAt: Date(timeIntervalSinceReferenceDate: 0)),
            .noCaptions(title: "Huddle: Saba Nasserzadeh", platform: "Slack")
        ]
        for state in states {
            expectRenders(
                CaptureStatusFace(state: state),
                width: 240,
                height: 44,
                "status face \(state.label)"
            )
            expectRenders(
                CaptureStatusFace(state: state, allowsWrapping: true),
                width: 200,
                height: 60,
                "wrapping status face \(state.label)"
            )
            expectRenders(
                PulsingDot(color: state.dotColor, pulsing: state.pulses),
                width: 12,
                height: 12,
                "pulsing dot \(state.label)"
            )
        }
    }

    @Test("The brand mark renders its plate and its glyph at the sizes the app uses")
    func brandMarkRenders() throws {
        // The mark is a white glyph over a purple plate, so a correct render has
        // both. Checking only that pixels were drawn is not enough: a broken glyph
        // path still leaves the plate covering the whole square, which is how an
        // earlier version of this test missed an injected NaN.
        for side in [28.0, 30.0, 34.0, 64.0] as [CGFloat] {
            let rendered = try #require(pixels(BrandMark(), width: side, height: side))
            let opaque = rendered.filter { $0.alphaComponent > 0.5 }
            let area = Int(side * side)
            #expect(opaque.count > area / 2, "brand mark at \(side)pt barely drew")

            // The plate: clearly more blue than red, the brand purple.
            let plate = opaque.count { $0.blueComponent > $0.redComponent + 0.2 }
            // The glyph: near-white and near-neutral.
            let glyph = opaque.count { color in
                color.redComponent > 0.85 && color.greenComponent > 0.85 && color.blueComponent > 0.85
            }
            #expect(plate > 0, "brand mark at \(side)pt drew no purple plate")
            #expect(glyph > 0, "brand mark at \(side)pt drew no white glyph")
        }
    }

    @Test("Every summarization status renders")
    func summarizationStatusRenders() throws {
        let url = URL(fileURLWithPath: "/tmp/note.md")
        // `.idle` renders an EmptyView by design, so it is checked separately: it
        // must produce an image and draw nothing.
        #expect(drawnPixels(SummarizationStatusView(status: .idle), width: 460, height: 60) == 0)

        let visible: [SummarizationCoordinator.Status] = [
            .summarizing(url),
            .done(url),
            .failed("the provider returned no content"),
            .skipped("transcript too short"),
            .notConfigured
        ]
        for status in visible {
            expectRenders(
                SummarizationStatusView(status: status),
                width: 460,
                height: 60,
                "summarization status \(status)"
            )
        }
    }
}

// 2026-12-04: the toolbar's "Watching for meetings" dot slid in from outside
// its capsule. PulsingDot drove its halo with `.repeatForever` on an @State
// flag set in onAppear, so the toolbar's own layout change on appear joined
// that endless animation and the dot kept arriving from its first position.
// The halo now derives from the clock, not from animated state.
@MainActor
@Suite("Pulsing dot (properties)")
struct PulsingDotTests {
    @Test("The halo is a pure function of time: centered, growing, fading, periodic")
    func haloFromClock() {
        var rng = SplitMix64(seed: 11)
        for _ in 0..<500 {
            let t = Double.random(in: 0...10_000, using: &rng)
            let h = PulsingDot.halo(at: t)
            #expect((1...2).contains(h.scale), "t \(t)")
            #expect((0...1).contains(h.opacity), "t \(t)")
            let later = PulsingDot.halo(at: t + PulsingDot.period)
            #expect(abs(later.scale - h.scale) < 1e-9 && abs(later.opacity - h.opacity) < 1e-9, "t \(t)")
        }
        // Each period starts at the dot and ends twice its size, fully faded.
        let start = PulsingDot.halo(at: 0), end = PulsingDot.halo(at: PulsingDot.period - 1e-9)
        #expect(start.scale == 1 && start.opacity == 1)
        #expect(end.scale > 1.99 && end.opacity < 0.01)
        // Within one period the halo only grows and only fades.
        var last = PulsingDot.halo(at: 0)
        for step in 1..<100 {
            let h = PulsingDot.halo(at: PulsingDot.period * Double(step) / 100)
            #expect(h.scale >= last.scale && h.opacity <= last.opacity)
            last = h
        }
    }

    @Test("The dot uses no state-driven animation")
    func noAnimatedState() {
        // A Mirror of the view lists its stored properties; an @State flag that
        // an animation could carry layout through would show up here.
        let labels = Mirror(reflecting: PulsingDot(color: .green, pulsing: true)).children.compactMap(\.label)
        #expect(!labels.contains { $0.contains("expanded") }, "\(labels)")
    }
}
