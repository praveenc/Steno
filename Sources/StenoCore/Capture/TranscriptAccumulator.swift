import Foundation

/// Accumulates transcript lines from a scrolling caption view, appending only
/// newly appeared lines.
///
/// Meeting apps typically show only the last N caption lines, so the visible
/// text is not monotonically growing: old lines scroll off the top while new
/// ones appear at the bottom. Each poll we align the tail of what we have
/// already captured with the head of what is currently visible, then append
/// whatever follows the overlap.
struct TranscriptAccumulator {
    private(set) var lines: [String] = []

    /// Ingest the currently visible transcript text and return the lines that
    /// were newly appended (in order).
    @discardableResult
    mutating func ingest(visibleText: String) -> [String] {
        let visible = Self.splitLines(visibleText)
        let appended = Self.newLines(captured: lines, visible: visible)
        lines.append(contentsOf: appended)
        return appended
    }

    static func splitLines(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Given already-captured lines and the currently visible lines, return the
    /// visible lines that are new, using the largest tail/head overlap.
    static func newLines(captured: [String], visible: [String]) -> [String] {
        if captured.isEmpty { return visible }
        if visible.isEmpty { return [] }
        let maxK = min(captured.count, visible.count)
        var overlap = 0
        var k = maxK
        while k >= 1 {
            if Array(captured.suffix(k)) == Array(visible.prefix(k)) {
                overlap = k
                break
            }
            k -= 1
        }
        return Array(visible.dropFirst(overlap))
    }
}
