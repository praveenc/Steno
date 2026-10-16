import CoreGraphics
import Foundation
import ScreenCaptureKit
import Synchronization
import Vision

/// Last-resort caption reader for WebEx 46.9, whose closed-captions panel is a
/// separate small window with no AX element for the caption text (2026-10-09
/// dump: two buttons, nothing else). Adapted from NoteBuddy's
/// `WebexCaptionOCR.swift` (MIT), which met the same silence on WebEx 46.8.
///
/// It is consulted only after the three AX readers (panel, hub cells, overlay)
/// came back empty and `findCaptionWindow` found the button-only panel, so a
/// WebEx build that exposes captions through AX never reaches it. It captures
/// that one window's pixels with ScreenCaptureKit, runs Vision text recognition,
/// and returns `Name: text` lines as plain `CapturedLine`s; the existing
/// `TranscriptAccumulator` collapses the strip's word-by-word growth exactly as
/// it does for the AX overlay.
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
    /// digits, dots, hyphens, parentheses and the curly apostrophe are allowed.
    static let speakerAllowed = CharacterSet.alphanumerics
        .union(CharacterSet(charactersIn: " .'()-@&_\u{2019}"))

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
        return (speaker, text)
    }

    // MARK: - Capture half (never reached from tests)

    /// Vision confidence floor. NoteBuddy's live strip read at 1.00 on every
    /// caption line; 0.45 keeps ordinary anti-aliased text and drops the
    /// toolbar glyph fragments that read at 0.30 to 0.50.
    static let minimumConfidence: Float = 0.45
    /// Minimum seconds between two captures. Matches the engine's poll period,
    /// so at most one screenshot plus OCR runs per poll.
    static let minPollInterval: TimeInterval = 1.5
    /// A result older than this is stale (the capture task is wedged or the
    /// panel is gone) and is reported as no captions rather than replayed.
    static let maxResultAge: TimeInterval = 5
    /// Tolerance when matching the AX window frame to an `SCWindow` frame.
    static let frameTolerance: CGFloat = 4

    /// Latest OCR result and the capture-task bookkeeping, behind one lock.
    /// The reader is called synchronously on the main actor each poll while
    /// capture and OCR are async and slow, so the poll returns the newest
    /// finished result and only kicks off a new capture when none is running.
    private struct State {
        var requestedAccess = false
        var inFlight = false
        var lastStart = Date.distantPast
        var completedAt = Date.distantPast
        var lines: [CapturedLine] = []
        var lastOutcome = "not run"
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
    /// caption window and, when nothing is in flight and the interval has
    /// passed, start the next capture. The default `readAllCaptions` OCR.
    static func liveRead(_ window: any AXNode) -> [CapturedLine] {
        guard let pid = window.pid, let frame = window.frame else {
            record("caption window reports no pid or frame")
            return []
        }
        guard ensureScreenCaptureAccess() else {
            record("Screen Recording not granted")
            return []
        }
        let now = Date()
        let (start, lines) = state.withLock { s -> (Bool, [CapturedLine]) in
            let start = !s.inFlight && now.timeIntervalSince(s.lastStart) >= minPollInterval
            if start { s.inFlight = true; s.lastStart = now }
            let fresh = now.timeIntervalSince(s.completedAt) <= maxResultAge
            return (start, fresh ? s.lines : [])
        }
        if start {
            Task.detached(priority: .utility) {
                let result = await capture(pid: pid, frame: frame)
                state.withLock { s in
                    s.inFlight = false
                    s.completedAt = Date()
                    s.lines = result
                }
            }
        }
        return lines
    }

    /// Capture ONLY the caption window (so overlapping windows are excluded)
    /// and recognise its text. The window is located by pid and FRAME, never
    /// by title: WebEx titles it "Window", and the AX frame is the one fact the
    /// Accessibility grant alone can read.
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
        guard let image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        else {
            record("window capture failed")
            return []
        }
        let lines = recognizeLines(in: image)
        let out = captions(fromLines: lines)
        record("captured \(image.width)x\(image.height), \(lines.count) text lines, \(out.count) captions; "
            + "lines: \(lines.prefix(6).map { String($0.prefix(80)) })")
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
