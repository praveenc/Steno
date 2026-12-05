import ApplicationServices
import Foundation

/// Best-effort, local-only diagnostics for Slack huddle capture. When capture
/// has read no caption in a live huddle, this records the Slack Accessibility
/// tree to `~/.steno/logs/slack-capture-diagnostic.txt` so a recurring miss can
/// be pinned to the exact AX structure. It never affects capture and runs at
/// most once per huddle (see `CaptureEngine`), with a throttle on the log
/// file's own modification time as a backstop.
enum SlackCaptureDiagnostics {
    /// Minimum seconds between dumps. Bounds the cost over a long huddle and
    /// avoids rewriting the file on every poll.
    static let throttleSeconds: TimeInterval = 60
    /// Depth and node caps keep the dump readable and small.
    static let maxDepth = 25
    static let maxNodes = 3000

    static func logURL(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("logs", isDirectory: true)
            .appendingPathComponent("slack-capture-diagnostic.txt")
    }

    /// Write the dump unless a recent one exists. Best-effort: any failure is
    /// swallowed so diagnostics never disrupt capture.
    static func dumpIfStale(
        huddleWindow: any AXNode,
        slackRoot: any AXNode,
        fileManager: FileManager = .default
    ) {
        let url = logURL(fileManager: fileManager)
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           let modified = attrs[.modificationDate] as? Date,
           Date().timeIntervalSince(modified) < throttleSeconds {
            return
        }
        let text = render(huddleWindow: huddleWindow, slackRoot: slackRoot)
        try? fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    static func render(huddleWindow: any AXNode, slackRoot: any AXNode) -> String {
        let stamp = ISO8601DateFormatter().string(from: Date())
        var out = "Steno Slack capture diagnostic\n"
        out += "Generated: \(stamp)\n"
        out += "Reason: a Slack huddle was active but no captions were read "
        out += "(the caption layout may differ from the readers, or captions may be off).\n"
        out += "Local only. May include caption text; do not share verbatim.\n\n"

        out += "== Slack windows ==\n"
        for (index, window) in slackRoot.children.enumerated() {
            out += "[\(index)] role=\(window.role) title=\"\(window.title)\" desc=\"\(window.desc)\"\n"
        }

        out += "\n== Huddle window tree ==\n"
        var count = 0
        appendTree(huddleWindow, depth: 0, count: &count, into: &out)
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
        if el.role == "AXStaticText" {
            let val = el.valueText
            if !val.isEmpty { line += " value=\"\(val.prefix(80))\"" }
        }
        out += indent + line + "\n"
        for child in el.children {
            appendTree(child, depth: depth + 1, count: &count, into: &out)
        }
    }
}
