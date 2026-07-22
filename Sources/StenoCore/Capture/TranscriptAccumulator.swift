import Foundation

/// Accumulates a clean, deduplicated transcript from a scrolling, in-place
/// caption view.
///
/// Meeting apps update captions two ways at once: old lines scroll off the top
/// while new ones appear at the bottom (a rolling window), and the newest line
/// grows in place as the speaker talks ("Can you hear" then "Can you hear me"
/// then "Can you hear me now"). A naive line diff double-appends every growth
/// stage. This accumulator, distilled from NoteBuddy's proven capture engine,
/// handles both:
///
/// 1. Exact-duplicate suppression over a BOUNDED rolling window of recent lines,
///    so a line that stays visible across polls is captured once, yet a short
///    utterance like "Yes" can legitimately recur after the window rolls.
/// 2. Progressive-build collapse: when a new line extends a recent line from the
///    same speaker (same prefix, longer text), the shorter partial is replaced
///    in place rather than appended. The reverse (a shorter re-read of a line we
///    already have in full) is ignored.
struct TranscriptAccumulator {
    private(set) var lines: [CapturedLine] = []

    /// Content keys ("speaker\u{1}text") for O(1) exact-duplicate lookup, kept as
    /// a bounded FIFO window so repeats are allowed once the window rolls.
    private var knownKeys: Set<String> = []
    private var keyQueue: [String] = []

    /// Rolling exact-duplicate window size (lines). Matches NoteBuddy's 100.
    static let keyWindow = 100
    /// How far back to look for a same-speaker line to extend. Matches NoteBuddy's 20.
    static let progressiveLookback = 20

    /// Ingest the currently visible caption lines and return the lines that were
    /// newly appended or updated in place (in order), for a live "what changed"
    /// signal. The full deduplicated transcript is always `lines`.
    @discardableResult
    mutating func ingest(visible: [CapturedLine], now: Date = Date()) -> [CapturedLine] {
        var changed: [CapturedLine] = []
        for raw in visible {
            let speaker = raw.speaker.trimmingCharacters(in: .whitespaces)
            let text = raw.text.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }
            let key = Self.key(CapturedLine(speaker: speaker, text: text))

            // 1. Already captured verbatim within the rolling window: skip.
            if knownKeys.contains(key) { continue }

            let lookbackStart = max(0, lines.count - Self.progressiveLookback)

            // 2. Progressive build: candidate extends a recent same-speaker
            //    line. Keep that line's original stamp; the utterance began
            //    then, so its start is the true moment, not this poll's.
            if let idx = lines[lookbackStart...].lastIndex(where: {
                $0.speaker == speaker
                    && text.hasPrefix($0.text)
                    && text.count > $0.text.count
            }) {
                let started = lines[idx].timestamp ?? now
                let grown = CapturedLine(speaker: speaker, text: text, timestamp: started)
                replaceKey(old: Self.key(lines[idx]), new: key)
                lines[idx] = grown
                changed.append(grown)
                continue
            }

            // 3. A shorter re-read of a line we already hold in full: ignore.
            if lines[lookbackStart...].contains(where: {
                $0.speaker == speaker && $0.text.hasPrefix(text)
            }) {
                continue
            }

            // 4. Genuinely new line: append, stamped with this poll's time.
            let appended = CapturedLine(speaker: speaker, text: text, timestamp: now)
            lines.append(appended)
            insertKey(key)
            changed.append(appended)
        }
        return changed
    }

    /// Convenience for callers with flat text (one line per row, no speaker).
    @discardableResult
    mutating func ingest(visibleText: String, now: Date = Date()) -> [CapturedLine] {
        let visible = visibleText
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { CapturedLine(text: $0) }
        return ingest(visible: visible, now: now)
    }

    /// The full deduplicated transcript rendered as plain text.
    var transcriptText: String { renderTranscript(lines) }

    /// The wall-clock span from the first to the last timestamped caption, or nil
    /// when fewer than two lines carry a timestamp or the last is not after the
    /// first. This is the meeting's captured duration, computed from data already
    /// in memory at finalize so the Notes list need not re-read the transcript.
    var capturedDuration: TimeInterval? {
        let stamps = lines.compactMap(\.timestamp)
        guard let first = stamps.first, let last = stamps.last, last > first else { return nil }
        return last.timeIntervalSince(first)
    }

    // MARK: - Key window

    private static func key(_ line: CapturedLine) -> String { "\(line.speaker)\u{1}\(line.text)" }

    private mutating func insertKey(_ key: String) {
        knownKeys.insert(key)
        keyQueue.append(key)
        if keyQueue.count > Self.keyWindow {
            let evicted = keyQueue.removeFirst()
            if !keyQueue.contains(evicted) { knownKeys.remove(evicted) }
        }
    }

    /// Swap a stale key for its progressive replacement so the old shorter text
    /// does not suppress a legitimate later occurrence.
    private mutating func replaceKey(old: String, new: String) {
        if let idx = keyQueue.firstIndex(of: old) {
            keyQueue.remove(at: idx)
            if !keyQueue.contains(old) { knownKeys.remove(old) }
        }
        insertKey(new)
    }
}
