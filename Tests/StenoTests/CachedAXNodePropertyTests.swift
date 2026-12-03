import Foundation
import ApplicationServices
import Testing
@testable import StenoCore

// The capture poll walked the same Accessibility tree several times per poll;
// every read crossed into the meeting app. On 2026-12-02 one Zoom poll made
// 7,510 reads of 1,305 distinct values (110 ms idle, 275 ms in a meeting), and
// the poll took 18 to 21 percent of Steno's main thread. `CachedAXNode` reads
// each value at most once per poll; these properties pin both halves: the
// readers see exactly the same tree, and no value is read twice.

/// Counts every read of the node it wraps, keyed by node path and attribute.
final class CountingAXNode: AXNode {
    final class Tally { var reads: [String: Int] = [:] }
    private let base: FakeAXNode
    private let path: String
    private let tally: Tally
    init(_ base: FakeAXNode, path: String = "", tally: Tally) { self.base = base; self.path = path; self.tally = tally }
    private func hit(_ k: String) { tally.reads[path + "|" + k, default: 0] += 1 }
    var role: String { hit("role"); return base.role }
    var desc: String { hit("desc"); return base.desc }
    var title: String { hit("title"); return base.title }
    var valueText: String { hit("value"); return base.valueText }
    func attribute(_ name: String) -> String? { hit("a:" + name); return base.attribute(name) }
    var children: [any AXNode] {
        hit("children")
        return base.kids.enumerated().map { CountingAXNode($1, path: path + "/\($0)", tally: tally) }
    }
    // A separate attribute in AX (kAXWindowsAttribute), so separate nodes.
    var windows: [any AXNode] {
        hit("windows")
        return base.kids.enumerated().map { CountingAXNode($1, path: path + "/w\($0)", tally: tally) }
    }
    var isEnabled: Bool { hit("enabled"); return base.isEnabled }
    var frame: CGRect? { hit("frame"); return base.frame }
}

@Suite("Per-poll Accessibility cache (properties)")
struct CachedAXNodePropertyTests {
    static let seeds: [UInt64] = Array(1...200)
    static let roles = ["AXGroup", "AXWindow", "AXStaticText", "AXButton", "AXTable", "AXRow", "AXCell", "AXImage", "AXList"]
    static let labels = ["", "", "", "Closed caption subtitles", "Meeting information", "Leave Huddle",
                         "My connected time is 00:12:07", "Time remaining, 31:20", "Zoom Meeting", "Transcript", "Huddle in "]

    static func tree(_ rng: inout SplitMix64, depth: Int = 0) -> FakeAXNode {
        let kids = depth >= 6 ? [] : (0..<Int.random(in: 0...(depth < 2 ? 5 : 3), using: &rng)).map { _ in tree(&rng, depth: depth + 1) }
        return FakeAXNode(
            role: roles.randomElement(using: &rng)!,
            desc: labels.randomElement(using: &rng)!,
            title: labels.randomElement(using: &rng)!,
            value: Bool.random(using: &rng) ? ["Alice Smith", "Hello there", "Meeting ID: 123 456 7890", "Huddle in ", "team"].randomElement(using: &rng)! : "",
            children: kids
        )
    }

    /// Every reader a poll runs, in the order the sources run them.
    static func poll(_ root: any AXNode) -> String {
        let zoom = [
            "\(ZoomMeetingSource.hasMeetingWindow(root))",
            "\(ZoomMeetingSource.hasConnectedTime(root))",
            "\(ZoomMeetingSource.readCaptions(root))",
            ZoomMeetingSource.readMeetingId(root),
            ZoomMeetingSource.readTitle(root),
            "\(String(describing: ZoomMeetingSource.readConnectedElapsed(root)))",
        ]
        let window = SlackMeetingSource.findHuddleWindow(root)
        let slack = window.map { w in
            ["\(SlackMeetingSource.readCaptions(huddleWindow: w, slackRoot: root))",
             SlackMeetingSource.readTitle(root: root, huddleWindow: w)]
        } ?? ["no huddle"]
        let webex = [
            "\(WebexMeetingSource.readAllCaptions(root, ocr: { _ in [] }))",
            "\(WebexMeetingSource.readAllCaptions(root, ocr: { _ in [] }))",   // the diagnostic check re-reads
        ]
        return (zoom + slack + webex).joined(separator: "\n")
    }

    /// An app root whose windows differ from its children, as in a real app
    /// (children add the menu bars; Zoom lists caption helper windows only as
    /// windows). A cache that served one list for the other would change what
    /// the readers see.
    final class SplitRoot: AXNode {
        let kids: [FakeAXNode], wins: [FakeAXNode]
        init(kids: [FakeAXNode], wins: [FakeAXNode]) { self.kids = kids; self.wins = wins }
        var role: String { "AXApplication" }
        var desc: String { "" }
        var title: String { "" }
        var valueText: String { "" }
        func attribute(_ name: String) -> String? { nil }
        var children: [any AXNode] { kids }
        var windows: [any AXNode] { wins }
    }

    @Test("Windows and children stay distinct through the cache")
    func windowsDistinct() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let root = SplitRoot(kids: [Self.tree(&rng), FakeAXNode(role: "AXMenuBar")], wins: [Self.tree(&rng)])
            #expect(Self.poll(CachedAXNode(root)) == Self.poll(root), "seed \(seed)")
        }
    }

    @Test("Every reader returns the same result through the cache")
    func sameResult() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let root = Self.tree(&rng)
            #expect(Self.poll(CachedAXNode(root)) == Self.poll(root), "seed \(seed)")
        }
    }

    @Test("Through the cache a poll reads each value at most once")
    func readsOnce() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let tally = CountingAXNode.Tally()
            // One root per poll, shared by every reader, as `currentObservation` does.
            _ = Self.poll(CachedAXNode(CountingAXNode(Self.tree(&rng), tally: tally)))
            let repeated = tally.reads.filter { $0.value > 1 }
            #expect(repeated.isEmpty, "seed \(seed): \(repeated.prefix(3))")
        }
    }

    @Test("A missing attribute is asked for once, not on every read")
    func missingAttributeReadOnce() {
        let tally = CountingAXNode.Tally()
        let node = CachedAXNode(CountingAXNode(FakeAXNode(role: "AXStaticText"), tally: tally))
        // The WebEx readers fall back from value to title on every element.
        for _ in 0..<3 { _ = node.attribute(kAXValueAttribute) ?? node.attribute(kAXTitleAttribute) }
        #expect(tally.reads["|a:\(kAXValueAttribute)"] == 1)
        #expect(tally.reads["|a:\(kAXTitleAttribute)"] == 1)
    }

    @Test("Without the cache the same poll repeats reads (the bug)")
    func uncachedRepeats() {
        var repeatedTrees = 0
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let tally = CountingAXNode.Tally()
            _ = Self.poll(CountingAXNode(Self.tree(&rng), tally: tally))
            if tally.reads.values.contains(where: { $0 > 1 }) { repeatedTrees += 1 }
        }
        #expect(repeatedTrees == Self.seeds.count)
    }
}

// While the screen is locked (seen 2026-12-03 00:20 to 05:58, macOS 26.7.3),
// an app root lists itself as its first child, and its windows as itself. A
// reader that descends children then walks the root again at every level up
// to its depth cap; idle Zoom grew from 363 to 1,847 nodes, 11 of them copies
// of the root. `AXElementNode` drops a child equal to its own element.
@Suite("Self-referencing Accessibility roots")
struct SelfChildTests {
    /// A node whose first child is itself, as `AXUIElementCopyAttributeValue`
    /// returns for a locked-screen app root.
    final class SelfLoopRoot: AXNode {
        let rest: [FakeAXNode]
        init(rest: [FakeAXNode]) { self.rest = rest }
        var role: String { "AXApplication" }
        var desc: String { "" }
        var title: String { "zoom.us" }
        var valueText: String { "" }
        func attribute(_ name: String) -> String? { nil }
        var children: [any AXNode] { [self] + rest }
        var windows: [any AXNode] { [self] }
    }

    @Test("A live app root never lists itself among its children")
    func liveRootHasNoSelfChild() throws {
        // Steno's own process is an app with a root; read it like any other.
        let root = AXElementNode(AXUIElementCreateApplication(getpid()))
        for child in root.children {
            let el = try #require(child as? AXElementNode)
            #expect(!CFEqual(el.element, root.element))
        }
        for window in root.windows {
            let el = try #require(window as? AXElementNode)
            #expect(!CFEqual(el.element, root.element))
        }
    }

    @Test("selfFree drops only an element equal to its parent")
    func selfFree() {
        let parent = AXUIElementCreateApplication(getpid())
        let other = AXUIElementCreateApplication(1)
        let kept = AXElementNode.selfFree([parent, other, parent], parent: parent)
        #expect(kept.count == 1)
        #expect(CFEqual(kept[0], other))
    }
}

@Suite("Menu bars in capture roots")
struct CaptureRootMenuBarTests {
    static let app = FakeAXNode(role: "AXApplication", children: [
        FakeAXNode(role: "AXWindow", title: "Zoom Meeting"),
        FakeAXNode(role: "AXMenuBar", children: [
            FakeAXNode(role: "AXMenuBarItem", title: "Window", children: [
                FakeAXNode(role: "AXMenuItem", title: "Zoom Meeting"),
                FakeAXNode(role: "AXMenuItem", title: "Start or stop closed captions", enabled: false),
            ])
        ]),
    ])

    @Test("A capture root leaves out menu bars; a diagnostic root keeps them")
    func dropsOnlyForCapture() {
        #expect(CachedAXNode(Self.app, dropsMenuBars: true).children.map(\.role) == ["AXWindow"])
        #expect(CachedAXNode(Self.app).children.map(\.role) == ["AXWindow", "AXMenuBar"])
        let dump = WebexCaptureDiagnostics.render(roots: [("Cisco-Systems.Spark", CachedAXNode(Self.app))])
        #expect(dump.contains("Start or stop closed captions"))
    }

    @Test("A menu bar nested below the root is left out too")
    func nestedMenuBar() {
        // While the screen is locked the root repeats as a child, so its menu
        // bars sit a level down; the capture view must drop them there too.
        let nested = FakeAXNode(role: "AXApplication", children: [Self.app])
        let inner = CachedAXNode(nested, dropsMenuBars: true).children.first?.children.map(\.role)
        #expect(inner == ["AXWindow"])
    }

    @Test("Without menu bars a capture root reads nothing beneath them")
    func readsNothingUnderMenus() {
        for seed in CachedAXNodePropertyTests.seeds {
            var rng = SplitMix64(seed: seed)
            var root = CachedAXNodePropertyTests.tree(&rng)
            root.kids.append(Self.app.kids[1])
            let tally = CountingAXNode.Tally()
            _ = CachedAXNodePropertyTests.poll(CachedAXNode(CountingAXNode(root, tally: tally), dropsMenuBars: true))
            let menuIndex = "/\(root.kids.count - 1)/"
            #expect(!tally.reads.keys.contains { $0.hasPrefix(menuIndex) }, "seed \(seed)")
        }
    }
}
