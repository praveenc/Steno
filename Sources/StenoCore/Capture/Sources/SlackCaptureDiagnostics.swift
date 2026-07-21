import ApplicationServices
import Foundation

/// Best-effort, local-only diagnostics for Slack huddle capture. When a live
/// huddle yields no caption container, this records the Slack Accessibility
/// tree to `~/.steno/logs/slack-capture-diagnostic.txt` so a recurring miss can
/// be pinned to the exact AX structure. It never affects capture and is
/// throttled by the log file's own modification time, so the recursive tree
/// walk cannot run on every poll of a long huddle.
enum SlackCaptureDiagnostics {
    /// Minimum seconds between dumps. Bounds the cost over a long huddle and
    /// avoids rewriting the file on every poll.
    static let throttleSeconds: TimeInterval = 60
    /// Depth and node caps keep the dump readable and small.
    static let maxDepth = 12
    static let maxNodes = 3000

    static func logURL(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("logs", isDirectory: true)
            .appendingPathComponent("slack-capture-diagnostic.txt")
    }

    /// Write the dump unless a recent one exists. Best-effort: any failure is
    /// swallowed so diagnostics never disrupt capture.
    static func dumpIfStale(
        huddleWindow: AXUIElement,
        slackRoot: AXUIElement,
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

    static func render(huddleWindow: AXUIElement, slackRoot: AXUIElement) -> String {
        let stamp = ISO8601DateFormatter().string(from: Date())
        var out = "Steno Slack capture diagnostic\n"
        out += "Generated: \(stamp)\n"
        out += "Reason: a Slack huddle was active but no caption container was found.\n"
        out += "Local only. May include caption text; do not share verbatim.\n\n"

        out += "== Slack windows ==\n"
        for (index, window) in axChildren(slackRoot).enumerated() {
            out += "[\(index)] role=\(axRole(window)) title=\"\(axTitle(window))\" desc=\"\(axDesc(window))\"\n"
        }

        out += "\n== Huddle window tree ==\n"
        var count = 0
        appendTree(huddleWindow, depth: 0, count: &count, into: &out)
        return out
    }

    private static func appendTree(
        _ el: AXUIElement,
        depth: Int,
        count: inout Int,
        into out: inout String
    ) {
        guard depth <= maxDepth, count < maxNodes else { return }
        count += 1
        let indent = String(repeating: "  ", count: depth)
        var line = "role=\(axRole(el))"
        let desc = axDesc(el)
        let title = axTitle(el)
        if !desc.isEmpty { line += " desc=\"\(desc)\"" }
        if !title.isEmpty { line += " title=\"\(title)\"" }
        if axRole(el) == "AXStaticText" {
            let val = axValueText(el)
            if !val.isEmpty { line += " value=\"\(val.prefix(80))\"" }
        }
        out += indent + line + "\n"
        for child in axChildren(el) {
            appendTree(child, depth: depth + 1, count: &count, into: &out)
        }
    }
}
