import ApplicationServices
import Foundation

/// Best-effort, local-only diagnostics for Zoom capture. When a Zoom meeting is
/// active (a meeting window, a caption root, or the connected-time timer was
/// seen) but capture has read no caption in it, this records the Zoom
/// Accessibility tree to `~/.steno/logs/zoom-capture-diagnostic.txt` so a
/// recurring miss (most notably captions moving out of reach during a screen
/// share) can be pinned to the exact AX structure. It never affects capture and
/// runs at most once per meeting (see `CaptureEngine`), with a throttle on the
/// log file's own modification time as a backstop.
///
/// This mirrors `SlackCaptureDiagnostics`. It only captures data; it does not
/// change how captions are read.
enum ZoomCaptureDiagnostics {
    /// Minimum seconds between dumps. Bounds the cost over a long meeting and
    /// avoids rewriting the file on every poll.
    static let throttleSeconds: TimeInterval = 60
    /// Depth and node caps keep the dump readable and small.
    static let maxDepth = 14
    static let maxNodes = 4000

    static func logURL(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("logs", isDirectory: true)
            .appendingPathComponent("zoom-capture-diagnostic.txt")
    }

    /// Write the dump unless a recent one exists. Best-effort: any failure is
    /// swallowed so diagnostics never disrupt capture. `roots` builds the Zoom
    /// AX roots to record (the main app plus any caption-helper processes),
    /// keyed by bundle id, and is called only when the dump will be written.
    static func dumpIfStale(
        roots: () -> [(bundleId: String, node: any AXNode)],
        fileManager: FileManager = .default
    ) {
        let url = logURL(fileManager: fileManager)
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           let modified = attrs[.modificationDate] as? Date,
           Date().timeIntervalSince(modified) < throttleSeconds {
            return
        }
        let text = render(roots: roots())
        try? fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    static func render(roots: [(bundleId: String, node: any AXNode)]) -> String {
        let stamp = ISO8601DateFormatter().string(from: Date())
        var out = "Steno Zoom capture diagnostic\n"
        out += "Generated: \(stamp)\n"
        out += "Reason: a Zoom meeting was active but no captions were read "
        out += "(a screen share may have moved the caption table out of reach, "
        out += "or captions may be off in the meeting).\n"
        out += "Local only. May include caption text; do not share verbatim.\n"

        for (bundleId, node) in roots {
            out += "\n== Root \(bundleId) ==\n"
            var count = 0
            appendTree(node, depth: 0, count: &count, into: &out)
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
