import ApplicationServices
import Foundation

/// Best-effort, local-only diagnostics for WebEx capture. When a WebEx meeting
/// window is present but the caption reader returns nothing, this records the
/// WebEx Accessibility tree to `~/.steno/logs/webex-capture-diagnostic.txt` so a
/// recurring miss can be pinned to the exact AX structure. It never affects
/// capture and is throttled by the log file's own modification time, so the
/// recursive tree walk cannot run on every poll of a long meeting.
///
/// WebEx hosts the meeting in one of several processes and renders captions in
/// one of three layouts (the structured Captions panel, the unified-hub AXCell
/// rows, or the floating overlay). The reader is transcribed from a prior tool
/// and is the least field-verified of the three platforms, so a real tree dump
/// is the fastest way to see which layout a given WebEx version actually uses.
///
/// This mirrors `ZoomCaptureDiagnostics`. It only captures data; it does not
/// change how captions are read.
enum WebexCaptureDiagnostics {
    /// Minimum seconds between dumps. Bounds the cost over a long meeting and
    /// avoids rewriting the file on every poll.
    static let throttleSeconds: TimeInterval = 60
    /// Depth and node caps bound the dump. Generous on purpose: the WebEx 46.9
    /// captions panel sits at the bottom of the main meeting window, and the
    /// 2026-10-02 dump (capped at 16, walked from the app's children only)
    /// never reached it. The file is local and written at most once a minute.
    static let maxDepth = 40
    static let maxNodes = 20000

    /// Attribute-section bounds. The attribute dump is far more verbose per node
    /// than the tree dump (every AX attribute and its value), so it is capped
    /// tightly: depth 6 through AXChildren, depth 4 through the hidden element
    /// arrays, 300 nodes total.
    static let attributeMaxDepth = 6
    static let attributeArrayDepth = 4
    static let attributeNodeCap = 300
    /// Element-array attributes to walk that are NOT AXChildren. Chromium hangs
    /// its real tree off AXChildrenInNavigationOrder and friends when AXChildren
    /// is empty, which is exactly the 46.9 caption-window case.
    static let nonChildElementArrays = [
        "AXChildrenInNavigationOrder", "AXVisibleChildren", "AXContents",
        "AXTitleUIElement", "AXSections",
    ]

    /// Persists the one-shot Chromium accessibility probe across dumps: which
    /// pids were probed (so the single AX write fires once per process per run)
    /// and the caption-window child count at probe time (so the next dump can
    /// report whether enabling accessibility revealed more children). Marked
    /// @unchecked Sendable because every production access is serialized on the
    /// main actor (CaptureEngine.tick) and tests pass their own instance.
    final class ChromiumProbeState: @unchecked Sendable {
        var probeResult: [pid_t: Int32] = [:]
        var childCountAtProbe: [pid_t: Int] = [:]
        init() {}
    }

    /// Shared probe state for the running app. See ChromiumProbeState.
    static let sharedProbeState = ChromiumProbeState()

    /// The ONE deliberate Accessibility WRITE in all of Steno. WebEx is a
    /// Chromium app, and Chromium gates its full accessibility tree (including
    /// the caption text that is otherwise painted with no AX node) behind the
    /// AXManualAccessibility attribute an assistive client sets on the app
    /// element. We set it once per WebEx process per run, only after the caption
    /// window proved to carry no text-bearing descendant, and never from tests
    /// (which inject a recorder closure instead). We deliberately do NOT set
    /// AXEnhancedUserInterface: it changes window animation behavior for the
    /// user. Returns the AXError raw value for the dump.
    static func enableChromiumAccessibility(pid: pid_t) -> Int32 {
        let app = AXUIElementCreateApplication(pid)
        return AXUIElementSetAttributeValue(
            app, "AXManualAccessibility" as CFString, kCFBooleanTrue
        ).rawValue
    }

    static func logURL(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("logs", isDirectory: true)
            .appendingPathComponent("webex-capture-diagnostic.txt")
    }

    /// Write the dump unless a recent one exists. Best-effort: any failure is
    /// swallowed so diagnostics never disrupt capture. `roots` are the WebEx AX
    /// roots to record (the process hosting the meeting window plus any other
    /// running WebEx processes), keyed by bundle id for readability.
    static func dumpIfStale(
        roots: [(bundleId: String, node: any AXNode)],
        chosenWindowTitle: String? = nil,
        fileManager: FileManager = .default
    ) {
        let url = logURL(fileManager: fileManager)
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           let modified = attrs[.modificationDate] as? Date,
           Date().timeIntervalSince(modified) < throttleSeconds {
            return
        }
        let text = render(roots: roots, chosenWindowTitle: chosenWindowTitle)
        try? fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Render each root twice over: its `AXWindows` (every window the app
    /// reports, which is what the caption readers search) and then its
    /// `AXChildren` (the menu bar and anything not listed as a window). The
    /// 2026-10-02 dump walked children only and showed just the floating
    /// window, while the Window menu listed the subject-titled main window too.
    /// The window the reader chose is marked so a missed panel in another
    /// window is obvious.
    static func render(
        roots: [(bundleId: String, node: any AXNode)],
        chosenWindowTitle: String? = nil,
        probe: (pid_t) -> Int32 = enableChromiumAccessibility,
        probeState: ChromiumProbeState = sharedProbeState,
        ocrOutcome: String = WebexCaptionOCR.lastOutcome
    ) -> String {
        let stamp = ISO8601DateFormatter().string(from: Date())
        var out = "Steno WebEx capture diagnostic\n"
        out += "Generated: \(stamp)\n"
        out += "Reason: a WebEx meeting window was found but no captions were read "
        out += "(the caption layout may differ from the panel, hub-cell, or overlay "
        out += "readers, or captions may be off in the meeting).\n"
        out += "Local only. May include caption text; do not share verbatim.\n"

        if let chosenWindowTitle {
            out += "Reader chose window: \"\(chosenWindowTitle)\"\n"
        }
        for (bundleId, node) in roots {
            var count = 0
            let windows = node.windows
            out += "\n== Root \(bundleId) windows (\(windows.count)) ==\n"
            for window in windows {
                let marker = (chosenWindowTitle != nil && window.title == chosenWindowTitle) ? "  <- chosen" : ""
                out += "-- window \"\(window.title)\"\(marker)\n"
                appendTree(window, depth: 0, count: &count, into: &out)
            }
            out += "\n== Root \(bundleId) children ==\n"
            appendTree(node, depth: 0, count: &count, into: &out)
            if count >= maxNodes { out += "[node cap of \(maxNodes) reached; tree truncated]\n" }
            appendAttributeSections(bundleId: bundleId, windows: windows, into: &out)
            appendChromiumProbe(bundleId: bundleId, root: node, probe: probe, state: probeState, into: &out)
            if WebexMeetingSource.findCaptionWindow(node) != nil {
                out += "\n== Root \(bundleId) caption OCR ==\nlast outcome: \(ocrOutcome)\n"
            }
        }
        return out
    }

    private static func appendTree(
        _ el: any AXNode,
        depth: Int,
        count: inout Int,
        into out: inout String
    ) {
        guard depth <= maxDepth, count < maxNodes else { return }
        count += 1
        let indent = String(repeating: "  ", count: depth)
        var line = "role=\(el.role)"
        let desc = el.desc
        let title = el.title
        if !desc.isEmpty { line += " desc=\"\(desc)\"" }
        if !title.isEmpty { line += " title=\"\(title)\"" }
        if el.role == "AXStaticText" || el.role == "AXCell" {
            let val = el.valueText
            if !val.isEmpty { line += " value=\"\(val.prefix(80))\"" }
        }
        // WebEx disables "Start or stop closed captions" outside a call and
        // enables it inside one, so the flag says whether WebEx considers the
        // call live, whichever window is showing it.
        if !el.isEnabled { line += " enabled=false" }
        out += indent + line + "\n"
        for child in el.children {
            appendTree(child, depth: depth + 1, count: &count, into: &out)
        }
    }

    // MARK: - Attribute section

    /// A window earns an attribute dump when its own role is empty or
    /// AXUnknown (the shape of the 46.9 caption window and of Chromium wrappers
    /// that have not been coaxed into exposing their tree), or when a button in
    /// its shallow subtree mentions closed captions. These are precisely the
    /// windows whose caption text is suspected to live in attributes the tree
    /// dump never prints.
    static func windowNeedsAttributeDump(_ window: any AXNode) -> Bool {
        if window.role.isEmpty || window.role == "AXUnknown" { return true }
        return subtreeHasCaptionButton(window, depth: 0)
    }

    private static func subtreeHasCaptionButton(_ el: any AXNode, depth: Int) -> Bool {
        if depth > 3 { return false }
        if el.role == "AXButton",
           (el.title + " " + el.desc).lowercased().contains("closed caption") {
            return true
        }
        for child in el.children {
            if subtreeHasCaptionButton(child, depth: depth + 1) { return true }
        }
        return false
    }

    private static func appendAttributeSections(
        bundleId: String,
        windows: [any AXNode],
        into out: inout String
    ) {
        for window in windows where windowNeedsAttributeDump(window) {
            out += "\n== Root \(bundleId) attributes: window \"\(window.title)\" ==\n"
            if let f = window.frame {
                out += "frame: (\(f.origin.x), \(f.origin.y), \(f.width), \(f.height))\n"
            } else {
                out += "frame: none\n"
            }
            var count = 0
            appendAttributeNode(window, depth: 0, maxDepth: attributeMaxDepth, count: &count, into: &out)
            if count >= attributeNodeCap {
                out += "[attribute node cap of \(attributeNodeCap) reached; truncated]\n"
            }
        }
    }

    /// Dump every attribute name and value of `el`, then recurse through its
    /// AXChildren (to `maxDepth`) and, separately, through any non-AXChildren
    /// element-array attribute (to a shallower depth 4), rendering those hidden
    /// nodes the same way. The 300-node cap bounds the whole walk.
    private static func appendAttributeNode(
        _ el: any AXNode,
        depth: Int,
        maxDepth: Int,
        count: inout Int,
        into out: inout String
    ) {
        guard depth <= maxDepth, count < attributeNodeCap else { return }
        count += 1
        let indent = String(repeating: "  ", count: depth)
        out += "\(indent)node role=\(el.role)\n"
        for name in el.attributeNames.sorted() {
            let rendered = el.describeAttribute(name).map { " = \($0)" } ?? ""
            out += "\(indent)  \(name)\(rendered)\n"
        }
        for child in el.children {
            appendAttributeNode(child, depth: depth + 1, maxDepth: maxDepth, count: &count, into: &out)
        }
        for name in nonChildElementArrays {
            let nodes = el.elementArray(name)
            guard !nodes.isEmpty else { continue }
            out += "\(indent)  via \(name) (\(nodes.count)):\n"
            let limit = min(maxDepth, depth + attributeArrayDepth)
            for n in nodes {
                appendAttributeNode(n, depth: depth + 1, maxDepth: limit, count: &count, into: &out)
            }
        }
    }

    // MARK: - Chromium accessibility probe

    /// Whether any node in the subtree carries non-empty value text. The 46.9
    /// caption window has only Close and More-options buttons (description but
    /// no value), so this is false there, which is the signal to probe.
    static func hasTextBearingDescendant(_ el: any AXNode, depth: Int = 0) -> Bool {
        if depth > 8 { return false }
        if !el.valueText.isEmpty { return true }
        for child in el.children {
            if hasTextBearingDescendant(child, depth: depth + 1) { return true }
        }
        return false
    }

    /// Run the one-shot Chromium accessibility probe for this root and record
    /// the outcome. Fires at most once per pid per run (tracked in `state`): on
    /// the first dump where the caption window exists with no text-bearing
    /// descendant it performs the single AX write via `probe` and records the
    /// AXError code and the caption window's child count. On later dumps it only
    /// reports whether the child count has since grown.
    private static func appendChromiumProbe(
        bundleId: String,
        root: any AXNode,
        probe: (pid_t) -> Int32,
        state: ChromiumProbeState,
        into out: inout String
    ) {
        guard let caption = WebexMeetingSource.findCaptionWindow(root), let pid = root.pid else { return }
        out += "\n== Root \(bundleId) Chromium accessibility probe ==\n"
        let kids = caption.children.count
        if let prior = state.childCountAtProbe[pid] {
            let code = state.probeResult[pid].map { "\($0)" } ?? "n/a"
            out += "already probed (AXManualAccessibility result \(code)); "
            out += "caption window children at probe: \(prior), now: \(kids)"
            out += kids > prior ? " (accessibility revealed more children)\n" : "\n"
            return
        }
        if hasTextBearingDescendant(caption) {
            out += "caption window has a text-bearing descendant; not probed\n"
            return
        }
        let code = probe(pid)
        state.probeResult[pid] = code
        state.childCountAtProbe[pid] = kids
        out += "caption window present, no text-bearing descendant; "
        out += "set AXManualAccessibility -> AXError \(code); caption window children: \(kids)\n"
    }
}
