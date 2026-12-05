import CoreGraphics
import Foundation
import ScreenCaptureKit
import Synchronization
import Vision

/// Last-resort caption reader for WebEx 46.9, which paints captions into the
/// bottom of the meeting window with no AX element for the text. Adapted from
/// NoteBuddy's `WebexCaptionOCR.swift` (MIT), which met the same silence on
/// WebEx 46.8 and read 863 captions from the 2026-10-23 call on 46.9.
///
/// It is consulted only when the panel and hub-cell readers came back empty and
/// `findCaptionWindow` found the button-only caption controls, so a WebEx build
/// that exposes captions through AX never reaches it. It captures the meeting
/// window with ScreenCaptureKit, crops the bottom strip, runs Vision text
/// recognition, and returns `Name: text` lines as plain `CapturedLine`s; the
/// existing `TranscriptAccumulator` collapses the strip's word-by-word growth.
///
/// Failure direction: OCR can misread a word, AX silence loses the meeting. A
/// wrong character is visible and correctable in the note; a 0-caption
/// transcript is a meeting that never happened. Err toward reading.
///
/// Permission: Screen Recording is a capability gate, never a crash. Without it
/// this reader returns [], identical to the behaviour before it existed.
enum WebexCaptionOCR {

    // MARK: - Pure half (no screen, no Vision, no AX)

    /// Group OCR lines into captions. A line shaped `Speaker: text` opens a
    /// block; a speakerless line is a wrapped continuation of the open block.
    /// A LEADING speakerless fragment (the tail of a caption that scrolled off
    /// the top) is dropped: it belongs to a caption the previous poll already
    /// captured, and inventing a speaker for it would corrupt the transcript.
    static func captions(fromLines lines: [String]) -> [CapturedLine] {
        var out: [CapturedLine] = []
        var current: CapturedLine?
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if let (speaker, text) = splitSpeaker(line) {
                if let c = current { out.append(c) }
                current = CapturedLine(speaker: speaker, text: text)
            } else {
                current?.text += " " + line
            }
        }
        if let c = current { out.append(c) }
        return out.filter { $0.text.count >= 2 }
    }

    /// Characters a speaker name may contain. WebEx names include room
    /// endpoints like "SJC25-03.402", suffixed names like "Amit Arora (AWS)",
    /// and typographic apostrophes as in "Peter M. O\u{2019}Donnell (AWS)", so
    /// digits, dots, hyphens, parentheses and the curly apostrophe are allowed,
    /// plus the ellipsis WebEx uses to truncate long names.
    static let speakerAllowed = CharacterSet.alphanumerics
        .union(CharacterSet(charactersIn: " .'()-@&_\u{2019}\u{2026}"))

    /// WebEx truncates long names in the strip ("Justin Thomas (...") and OCR
    /// reads the ellipsis as two or three dots or U+2026 (all seen in
    /// NoteBuddy's 2026-10-23 transcript). Dropping the truncation mark keeps
    /// one speaker per person, so a growing caption still collapses into one
    /// line instead of repeating under each spelling.
    static func normalizeSpeaker(_ speaker: String) -> String {
        var s = speaker
        while let last = s.last, ".\u{2026}( ".contains(last) { s.removeLast() }
        return s
    }

    /// `Speaker: text` to (Speaker, text), or nil. The speaker is short (2 to
    /// 50 characters), starts alphanumerically, and is not a URL scheme, so
    /// toolbar glyphs ("cc") and links never open a caption block.
    static func splitSpeaker(_ line: String) -> (String, String)? {
        guard let range = line.range(of: ": ") else { return nil }
        let speaker = String(line[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
        let text = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        guard speaker.count >= 2, speaker.count <= 50, !text.isEmpty,
              let first = speaker.unicodeScalars.first, CharacterSet.alphanumerics.contains(first),
              !speaker.lowercased().hasPrefix("http"),
              speaker.unicodeScalars.allSatisfy({ speakerAllowed.contains($0) }) else { return nil }
        let name = normalizeSpeaker(speaker)
        return name.count >= 2 ? (name, text) : nil
    }

    /// One spelling per speaker across OCR reads.
    ///
    /// NoteBuddy's OCR of the 2026-10-23 strip spelled six people 34 ways after
    /// the truncation mark was dropped: a space before the parenthesis or not,
    /// Cyrillic look-alikes ("\u{041D}e" for "He"), and a first letter or two cut
    /// off at the strip's edge. `TranscriptAccumulator` collapses a growing
    /// caption only within one speaker, so each spelling split it into a new
    /// line. This maps every spelling to the first one seen for that person
    /// in the current meeting.
    struct SpeakerNames {
        private var byKey: [String: String] = [:]

        /// Cyrillic letters OCR reads in place of their Latin twins.
        private static let lookAlikes: [Character: Character] = [
            "\u{0410}": "a", "\u{0430}": "a", "\u{0412}": "b", "\u{0415}": "e", "\u{0435}": "e",
            "\u{041D}": "h", "\u{043D}": "h", "\u{041A}": "k", "\u{041C}": "m", "\u{041E}": "o",
            "\u{043E}": "o", "\u{0420}": "p", "\u{0440}": "p", "\u{0421}": "c", "\u{0441}": "c",
            "\u{0422}": "t", "\u{0425}": "x", "\u{0445}": "x", "\u{0423}": "y", "\u{0443}": "y",
        ]

        /// Letters and digits only, lowercased, look-alikes folded to Latin.
        static func key(_ name: String) -> String {
            String(name.lowercased().compactMap { ch -> Character? in
                if let latin = lookAlikes[ch] { return latin }
                return ch.isLetter || ch.isNumber ? ch : nil
            })
        }

        /// The first spelling seen for this person. A key equal to a known one,
        /// or that known key with its first one or two characters cut off, is
        /// the same person; a key of three characters or fewer only matches
        /// exactly, so a short name never claims a longer one.
        mutating func canonical(_ name: String) -> String {
            let k = Self.key(name)
            guard !k.isEmpty else { return name }
            if let known = byKey[k] { return known }
            if k.count > 3, let match = byKey.first(where: { known, _ in
                known.count > k.count && known.count - k.count <= 2 && known.hasSuffix(k)
            }) {
                byKey[k] = match.value
                return match.value
            }
            byKey[k] = name
            return name
        }

        mutating func apply(_ lines: [CapturedLine]) -> [CapturedLine] {
            lines.map { CapturedLine(speaker: canonical($0.speaker), text: $0.text, timestamp: $0.timestamp) }
        }
    }

    // MARK: - Capture half (never reached from tests)

    /// Vision confidence floor. NoteBuddy's live strip read at 1.00 on every
    /// caption line; 0.45 keeps ordinary anti-aliased text and drops the
    /// toolbar glyph fragments that read at 0.30 to 0.50.
    static let minimumConfidence: Float = 0.45
    /// Minimum seconds between two captures. Matches the engine's poll period,
    /// so at most one screenshot plus OCR runs per poll.
    static let minPollInterval: TimeInterval = 1.5
    /// How early a poll may run and still capture. The poll loop sleeps 1.5 s
    /// after each tick, so ticks drift by tenths of a second; gating at exactly
    /// the period skipped every capture whose poll ran early (one per 3 s).
    static let pollJitterTolerance: TimeInterval = 0.25
    /// A result older than this is stale (the capture task is wedged or the
    /// panel is gone) and is reported as no captions rather than replayed.
    static let maxResultAge: TimeInterval = 5
    /// Tolerance when matching the AX window frame to an `SCWindow` frame.
    static let frameTolerance: CGFloat = 4
    /// Fraction of the meeting window's height, from the bottom, that holds the
    /// caption strip. NoteBuddy measured captions at 7 to 15 percent and the
    /// toolbar at about 21 percent (46.8), and its 0.20 crop read the 2026-10-23
    /// call on 46.9 in full.
    static let stripHeightFraction: CGFloat = 0.20

    /// The bottom strip of a window image. CGImage cropping is top-left origin.
    static func captionStrip(of image: CGImage) -> CGImage? {
        let height = Int(CGFloat(image.height) * stripHeightFraction)
        guard height > 0 else { return nil }
        return image.cropping(to: CGRect(x: 0, y: image.height - height, width: image.width, height: height))
    }

    /// The capture-task bookkeeping and latest result, clock-free so tests can
    /// drive it with a fake clock and fake results. The reader is called
    /// synchronously on the main actor each poll while capture and OCR are
    /// async and slow, so a poll returns the newest finished result and only
    /// starts a new capture when none is running.
    struct Reads {
        private(set) var inFlight = false
        private var lastStart = Date.distantPast
        private var completedAt = Date.distantPast
        private var lines: [CapturedLine] = []
        private var names = SpeakerNames()
        private var meetingStart = Date.distantPast

        /// One poll at `now`: the latest result while fresh, and the start time
        /// of the capture to run now, if one should start.
        mutating func poll(now: Date) -> (lines: [CapturedLine], start: Date?) {
            let start = !inFlight && now.timeIntervalSince(lastStart) >= minPollInterval - pollJitterTolerance
            if start { inFlight = true; lastStart = now }
            let fresh = now.timeIntervalSince(completedAt) <= maxResultAge
            return (fresh ? lines : [], start ? now : nil)
        }

        /// The capture started at `startedAt` finished at `now` with `result`.
        /// A capture started before the current meeting only frees the gate:
        /// its lines and spellings belong to the previous meeting. Kept lines
        /// are stamped with the capture's start, so the engine can drop a
        /// result read before its session began.
        mutating func finish(_ result: [CapturedLine], startedAt: Date, now: Date) {
            inFlight = false
            guard startedAt >= meetingStart else { return }
            completedAt = now
            lines = names.apply(result).map {
                CapturedLine(speaker: $0.speaker, text: $0.text, timestamp: startedAt)
            }
        }

        /// A meeting began at `start`: forget the last result and the speaker
        /// spellings. The gate (`inFlight`, `lastStart`) is kept so captures
        /// never overlap across the boundary.
        mutating func reset(meetingStart start: Date) {
            meetingStart = start
            completedAt = .distantPast
            lines = []
            names = SpeakerNames()
        }
    }

    private struct State {
        var requestedAccess = false
        var lastOutcome = "not run"
        var reads = Reads()
    }
    private static let state = Mutex(State())

    /// What the last OCR attempt did, for the WebEx diagnostic dump: the live
    /// stages (permission, window match, capture, recognition) cannot be
    /// exercised in tests, so the first real meeting has to say which one failed.
    static var lastOutcome: String { state.withLock { $0.lastOutcome } }
    private static func record(_ outcome: String) { state.withLock { $0.lastOutcome = outcome } }

    /// Ask for Screen Recording ONCE per process if not already granted. The
    /// prompt is the user-visible capability gate; a second request would only
    /// nag, and the answer is re-read by preflight on every poll anyway.
    static func ensureScreenCaptureAccess() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        let firstAsk = state.withLock { s in
            defer { s.requestedAccess = true }
            return !s.requestedAccess
        }
        return firstAsk ? CGRequestScreenCaptureAccess() : false
    }

    /// One synchronous poll: return the latest finished OCR result for the
    /// meeting window and, when nothing is in flight and the interval has
    /// passed, start the next capture. The default `readAllCaptions` OCR.
    static func liveRead(_ window: any AXNode) -> [CapturedLine] {
        guard let pid = window.pid, let frame = window.frame else {
            record("meeting window reports no pid or frame")
            return []
        }
        guard ensureScreenCaptureAccess() else {
            record("Screen Recording not granted")
            return []
        }
        let (lines, start) = state.withLock { $0.reads.poll(now: Date()) }
        if let start {
            Task.detached(priority: .utility) {
                let result = await capture(pid: pid, frame: frame)
                state.withLock { $0.reads.finish(result, startedAt: start, now: Date()) }
            }
        }
        return lines
    }

    /// A meeting began at `start`: see `Reads.reset`.
    static func resetMeeting(startedAt start: Date) { state.withLock { $0.reads.reset(meetingStart: start) } }

    /// Capture ONLY the meeting window (so overlapping windows are excluded),
    /// crop its caption strip, and recognise the text. The window is located by
    /// pid and FRAME, never by title: another app's window titles are withheld
    /// until Screen Recording is granted, and the AX frame needs only the
    /// Accessibility grant.
    static func capture(pid: pid_t, frame: CGRect) async -> [CapturedLine] {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) else {
            record("no shareable content")
            return []
        }
        let owned = content.windows.filter { $0.owningApplication?.processID == pid }
        guard let window = owned.first(where: { framesMatch($0.frame, frame) }) else {
            record("no window of pid \(pid) matched AX frame \(frame); pid windows: \(owned.map(\.frame))")
            return []
        }
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        // Capture at native pixel density: OCR on a downsampled strip loses
        // the thin glyphs in small caption text.
        let scale = CGFloat(filter.pointPixelScale)
        config.width = Int(window.frame.width * scale)
        config.height = Int(window.frame.height * scale)
        config.showsCursor = false
        guard let image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config),
              let strip = captionStrip(of: image)
        else {
            record("window capture failed")
            return []
        }
        let lines = recognizeLines(in: strip)
        let out = captions(fromLines: lines)
        record("captured \(image.width)x\(image.height), strip \(strip.width)x\(strip.height), "
            + "\(lines.count) text lines, \(out.count) captions; lines: \(lines.prefix(6).map { String($0.prefix(80)) })")
        return out
    }

    static func framesMatch(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= frameTolerance && abs(a.minY - b.minY) <= frameTolerance
            && abs(a.width - b.width) <= frameTolerance && abs(a.height - b.height) <= frameTolerance
    }

    /// Recognised text lines, top to bottom, above the confidence floor.
    static func recognizeLines(in image: CGImage) -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        guard (try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])) != nil else { return [] }
        let found: [(y: CGFloat, text: String)] = (request.results ?? []).compactMap { obs in
            guard let top = obs.topCandidates(1).first, top.confidence >= minimumConfidence else { return nil }
            return (obs.boundingBox.minY, top.string)
        }
        // Vision's origin is bottom-left; larger y is higher on screen.
        return found.sorted { $0.y > $1.y }.map(\.text)
    }
}
