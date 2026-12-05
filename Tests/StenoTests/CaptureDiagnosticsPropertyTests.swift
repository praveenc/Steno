import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: the capture diagnostics ran during normal capture. WebEx dumped
// whenever its structured readers were empty, which is every poll of the 46.9
// and 46.10 OCR caption layout; each such poll built a menu-bar root for every
// WebEx bundle id and re-ran the structured readers, and about once a minute
// walked up to 20,000 nodes on the main thread. Zoom and Slack dumped on every
// poll with no visible captions. A dump is for the meeting where nothing is
// read: at most once per meeting, never when any path reads captions.
//
// 2026-12-04: Zoom built a separate `us.zoom.xos` root for its caption-root
// probe, so the per-poll cache was not shared and the same values were read
// from Zoom twice per poll.

/// What the sources asked to dump, and how many diagnostic roots they built.
final class DumpRecorder {
    var dumps: [MeetingPlatform] = []
    var menuRootBuilds = 0
}

@MainActor
@Suite("Capture diagnostics (properties)")
struct CaptureDiagnosticsPropertyTests {
    static let seeds: [UInt64] = Array(1...40)
    static let t0 = Date(timeIntervalSinceReferenceDate: 8_000_000)
    static let names = ["Ben Schiborr (He...", "JP Ruiz (AWS)", "Amit Arora (AWS)", "Keith Rice"]
    static let words = ["so", "the", "budget", "is", "fine", "we", "ship", "Friday"]

    /// The WebEx 46.9 layout: a meeting window and the button-only caption
    /// controls window, with no caption text in Accessibility.
    static func webexOCRLayout(_ rng: inout SplitMix64) -> FakeAXNode {
        let meeting = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [
            FakeAXNode(role: "AXStaticText", title: "Call duration", value: "12:07"),
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
        ])
        let controls = FakeAXNode(title: "Window", children: [
            FakeAXNode(role: "AXButton", desc: "Close"),
            FakeAXNode(role: "AXButton", desc: "More options for closed captions"),
        ])
        return FakeAXNode(role: "AXApplication", children: Bool.random(using: &rng) ? [meeting, controls] : [controls, meeting])
    }

    static func ocrLines(_ rng: inout SplitMix64) -> [CapturedLine] {
        (1...Int.random(in: 1...4, using: &rng)).map { _ in
            CapturedLine(speaker: names.randomElement(using: &rng)!,
                         text: (1...Int.random(in: 2...8, using: &rng)).map { _ in words.randomElement(using: &rng)! }.joined(separator: " "))
        }
    }

    /// A silent meeting tree for `platform`: the meeting is detected, no caption is shown.
    static func silentTree(_ platform: MeetingPlatform, _ rng: inout SplitMix64) -> FakeAXNode {
        switch platform {
        case .zoom:
            FakeAXNode(role: "AXApplication", children: [FakeAXNode(role: "AXWindow", title: "Zoom Meeting")])
        case .webex:
            FakeAXNode(role: "AXApplication", children: [
                FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [FakeAXNode(role: "AXButton", title: "Leave meeting")])
            ])
        case .slack:
            FakeAXNode(children: [Slack453.huddleWindow(channel: "team", transcript: nil, wrap: Int.random(in: 0...6, using: &rng))])
        }
    }

    /// The production composite with every source reading `world` instead of
    /// the live apps, and dumping into `recorder` instead of ~/.steno.
    static func composite(
        world: @escaping () -> (platform: MeetingPlatform, tree: FakeAXNode)?,
        ocr: @escaping (any AXNode) -> [CapturedLine] = { _ in [] },
        recorder: DumpRecorder
    ) -> CompositeMeetingSource {
        func root(_ platform: MeetingPlatform, _ bundleId: String, _ wanted: String, _ menus: Bool) -> (any AXNode)? {
            guard let w = world(), w.platform == platform, bundleId == wanted else { return nil }
            if menus { recorder.menuRootBuilds += 1 }
            return CachedAXNode(w.tree, dropsMenuBars: !menus)
        }
        var zoom = ZoomMeetingSource()
        zoom.appRoot = { root(.zoom, $0, ZoomMeetingSource.mainBundleId, $1) }
        zoom.dump = { _ in recorder.dumps.append(.zoom) }
        zoom.isRunning = { _ in world()?.platform == .zoom }
        var webex = WebexMeetingSource()
        webex.appRoot = { root(.webex, $0, WebexMeetingSource.bundleIds[0], $1) }
        webex.ocr = ocr
        webex.dump = { _, _ in recorder.dumps.append(.webex) }
        var slack = SlackMeetingSource()
        slack.appRoot = { root(.slack, SlackMeetingSource.bundleId, SlackMeetingSource.bundleId, false) }
        slack.dump = { _, _ in recorder.dumps.append(.slack) }
        return CompositeMeetingSource(sources: [zoom, webex, slack])
    }

    static func engine(_ source: MeetingSource) -> CaptureEngine {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("StenoDiagnostics-\(UUID().uuidString)")
        return CaptureEngine(source: source, store: TranscriptStore(directory: dir),
                             authorizer: AlwaysTrustedAuthorizer(), graceWindow: 15)
    }

    @Test("A WebEx meeting whose OCR reads captions never dumps or builds diagnostic roots")
    func ocrCaptionsDoNotDump() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let tree = Self.webexOCRLayout(&rng)
            let lines = Self.ocrLines(&rng)
            // The OCR is asynchronous, so its first polls return nothing.
            let lag = Int.random(in: 0...8, using: &rng)
            let polls = Int.random(in: 12...40, using: &rng)
            var poll = 0
            let recorder = DumpRecorder()
            let source = Self.composite(world: { (.webex, tree) }, ocr: { _ in poll < lag ? [] : lines }, recorder: recorder)
            let eng = Self.engine(source)
            for i in 0..<polls {
                poll = i
                eng.tick(now: Self.t0.addingTimeInterval(Double(i) * 1.5))
            }
            #expect(eng.capturedLineCount > 0, "seed \(seed)")
            #expect(recorder.dumps.isEmpty, "seed \(seed): \(recorder.dumps.count) dumps")
            #expect(recorder.menuRootBuilds == 0, "seed \(seed): \(recorder.menuRootBuilds) diagnostic roots")
        }
    }

    @Test("A meeting where nothing is read dumps exactly once")
    func silentMeetingDumpsOnce() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let platform = MeetingPlatform.allCases.randomElement(using: &rng)!
            let tree = Self.silentTree(platform, &rng)
            // Two silent meetings, each past the no-captions limit, apart for
            // longer than the grace window.
            let first = Int.random(in: 11...40, using: &rng)
            let gap = Int.random(in: 12...20, using: &rng)
            let second = Int.random(in: 11...40, using: &rng)
            var live = true
            let recorder = DumpRecorder()
            let eng = Self.engine(Self.composite(world: { live ? (platform, tree) : nil }, recorder: recorder))
            for i in 0..<(first + gap + second) {
                live = i < first || i >= first + gap
                eng.tick(now: Self.t0.addingTimeInterval(Double(i) * 1.5))
                if i == first - 1 {
                    #expect(recorder.dumps == [platform], "seed \(seed): first meeting \(recorder.dumps)")
                }
            }
            #expect(recorder.dumps == [platform, platform], "seed \(seed): \(recorder.dumps)")
        }
    }

    @Test("A Zoom poll reads each value of its app once")
    func zoomReadsRootOnce() {
        var active = 0
        for seed in CachedAXNodePropertyTests.seeds {
            var rng = SplitMix64(seed: seed)
            let tree = CachedAXNodePropertyTests.tree(&rng)
            let tally = CountingAXNode.Tally()
            var builds = 0
            var zoom = ZoomMeetingSource()
            zoom.appRoot = { bid, menus in
                guard bid == ZoomMeetingSource.mainBundleId else { return nil }
                builds += 1
                return CachedAXNode(CountingAXNode(tree, tally: tally), dropsMenuBars: !menus)
            }
            zoom.dump = { _ in }
            zoom.isRunning = { $0 == ZoomMeetingSource.mainBundleId }
            // As `CaptureEngine.tick` polls: the observation, then the process
            // probe when there is none.
            if zoom.currentObservation() == nil {
                _ = zoom.isCaptureProcessRunning(for: .zoom)
            } else {
                active += 1
            }
            let repeated = tally.reads.filter { $0.value > 1 }
            #expect(repeated.isEmpty, "seed \(seed): \(repeated.prefix(3))")
            #expect(builds == 1, "seed \(seed): \(builds) roots")
        }
        #expect(active > 0)
    }
}
