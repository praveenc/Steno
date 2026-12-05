import ApplicationServices
import Foundation

/// Best-effort, local-only diagnostics for WebEx capture. When a WebEx meeting
/// window is present but capture has read no caption in it, this records the
/// WebEx Accessibility tree to `~/.steno/logs/webex-capture-diagnostic.txt` so a
/// recurring miss can be pinned to the exact AX structure. It never affects
/// capture and runs at most once per meeting (see `CaptureEngine`), with a
/// throttle on the log file's own modification time as a backstop.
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
    /// never reached it. The file is local and written at most once a meeting.
    static let maxDepth = 40
    static let maxNodes = 20000

    static func logURL(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("logs", isDirectory: true)
            .appendingPathComponent("webex-capture-diagnostic.txt")
    }

    /// Write the dump unless a recent one exists. Best-effort: any failure is
    /// swallowed so diagnostics never disrupt capture. `roots` builds the WebEx
    /// AX roots to record (the process hosting the meeting window plus any
    /// other running WebEx processes), keyed by bundle id, and is called only
    /// when the dump will be written.
    static func dumpIfStale(
        roots: () -> [(bundleId: String, node: any AXNode)],
        chosenWindowTitle: String? = nil,
        fileManager: FileManager = .default
    ) {
        let url = logURL(fileManager: fileManager)
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           let modified = attrs[.modificationDate] as? Date,
           Date().timeIntervalSince(modified) < throttleSeconds {
            return
        }
        let text = render(roots: roots(), chosenWindowTitle: chosenWindowTitle)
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
        // The OCR's live stages (permission, window match, capture, recognition)
        // cannot run in tests; on 2026-10-23 a whole call failed with no record
        // of which one did.
        out += "Last caption OCR: \(ocrOutcome)\n"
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
}
