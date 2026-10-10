import Foundation
import Testing
@testable import StenoCore

/// The AX-free half of the WebEx OCR caption reader (line grouping) and its
/// wiring as the LAST reader in `readAllCaptions`. No screen, no Vision, no AX
/// is reached from here: the live OCR closure is swapped for a recording fake
/// and restored by every test.
@Suite("WebEx caption OCR", .serialized)
struct WebexCaptionOCRTests {

    // MARK: Grouping

    @Test("A speaker line opens a caption and wrapped lines continue it")
    func grouping() {
        let out = WebexCaptionOCR.captions(fromLines: [
            "SJC25-03.402: It is almost becoming like a hosted platform. So it will",
            "require a lot of scale. Okay, next.",
            "Amit Arora (AWS): Quick question on the budgeting part",
        ])
        #expect(out == [
            CapturedLine(speaker: "SJC25-03.402",
                         text: "It is almost becoming like a hosted platform. So it will require a lot of scale. Okay, next."),
            CapturedLine(speaker: "Amit Arora (AWS)", text: "Quick question on the budgeting part"),
        ])
    }

    @Test("A leading speakerless tail is dropped, not invented")
    func leadingTail() {
        let out = WebexCaptionOCR.captions(fromLines: ["provide more security and g.", "Speaker One: a fresh utterance"])
        #expect(out.map(\.text) == ["a fresh utterance"])
    }

    @Test("Toolbar glyphs, URLs and bare colons are not speakers; real names are")
    func splitSpeaker() throws {
        #expect(WebexCaptionOCR.splitSpeaker("cc") == nil)
        #expect(WebexCaptionOCR.splitSpeaker("https://example.com: not a caption") == nil)
        #expect(WebexCaptionOCR.splitSpeaker(": leading colon") == nil)
        #expect(WebexCaptionOCR.splitSpeaker("no colon here at all") == nil)
        #expect(try #require(WebexCaptionOCR.splitSpeaker("Alice Smith: yes")) == ("Alice Smith", "yes"))
        #expect(try #require(WebexCaptionOCR.splitSpeaker("Peter M. O\u{2019}Donnell (AWS): hi")) == ("Peter M. O\u{2019}Donnell (AWS)", "hi"))
    }

    // MARK: Ordering in readAllCaptions

    /// Swap the OCR seam for a recorder, run `body`, and restore the live
    /// closure. Returns how many times the seam was called.
    private func withRecordingOCR(returning lines: [CapturedLine], _ body: () -> Void) -> Int {
        let saved = WebexMeetingSource.captionWindowOCR
        defer { WebexMeetingSource.captionWindowOCR = saved }
        nonisolated(unsafe) var calls = 0
        WebexMeetingSource.captionWindowOCR = { _ in calls += 1; return lines }
        body()
        return calls
    }

    private let captionWindow = FakeAXNode(title: "Window", frame: CGRect(x: 10, y: 20, width: 600, height: 120), children: [
        FakeAXNode(role: "AXButton", desc: "Close"),
        FakeAXNode(role: "AXButton", desc: "More options for closed captions"),
    ])
    private let meetingWindow = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync ", children: [
        FakeAXNode(role: "AXStaticText", title: "Call duration", value: "33:28"),
        FakeAXNode(role: "AXButton", title: "Closed captions more options"),
    ])
    private let ocrLines = [CapturedLine(speaker: "Alice Smith", text: "read off the pixels")]

    @Test("A structured panel wins and the OCR seam is never consulted")
    func panelBeforeOCR() {
        let panel = FakeAXNode(role: "AXWindow", children: [
            FakeAXNode(role: "AXGroup", title: "Captions", children: [
                FakeAXNode(role: "AXGroup", children: [.staticText("Bob Jones"), .staticText("10:00"), .staticText("from the panel")]),
            ]),
        ])
        let root = FakeAXNode(role: "AXApplication", children: [meetingWindow, panel, captionWindow])
        let calls = withRecordingOCR(returning: ocrLines) {
            #expect(WebexMeetingSource.readAllCaptions(root) == [CapturedLine(speaker: "Bob Jones", text: "from the panel")])
        }
        #expect(calls == 0)
    }

    @Test("With only the 46.9 caption window, the OCR seam's lines are returned")
    func ocrLast() {
        let root = FakeAXNode(role: "AXApplication", children: [meetingWindow, captionWindow])
        let calls = withRecordingOCR(returning: ocrLines) {
            #expect(WebexMeetingSource.readAllCaptions(root) == ocrLines)
        }
        #expect(calls == 1)
    }

    @Test("Without a caption window the OCR seam is never called")
    func noCaptionWindow() {
        let root = FakeAXNode(role: "AXApplication", children: [meetingWindow])
        let calls = withRecordingOCR(returning: ocrLines) {
            #expect(WebexMeetingSource.readAllCaptions(root).isEmpty)
        }
        #expect(calls == 0)
    }

    // MARK: Dedup through the accumulator

    @Test("Three OCR polls of one growing, then scrolled, caption yield one line")
    func dedupAcrossPolls() {
        var acc = TranscriptAccumulator()
        let polls: [[String]] = [
            ["Alice Smith: Can you"],
            ["Alice Smith: Can you hear me"],
            // The strip scrolled: a speakerless tail of the same caption on top,
            // then a fresh caption below it.
            ["hear me", "Bob Jones: Yes, loud and clear"],
        ]
        for lines in polls { acc.ingest(visible: WebexCaptionOCR.captions(fromLines: lines)) }
        #expect(acc.lines.map { CapturedLine(speaker: $0.speaker, text: $0.text) } == [
            CapturedLine(speaker: "Alice Smith", text: "Can you hear me"),
            CapturedLine(speaker: "Bob Jones", text: "Yes, loud and clear"),
        ])
        #expect(acc.lines.filter { $0.speaker == "Alice Smith" }.count == 1)
    }
}
