import CoreGraphics
import Foundation
import Testing
@testable import StenoCore

/// The AX-free half of the WebEx OCR caption reader (line grouping) and its
/// wiring as the LAST reader in `readAllCaptions`. No screen, no Vision, no AX
/// is reached from here: every read passes a recording OCR closure.
@Suite("WebEx caption OCR")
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

    /// Read `root` with a recording OCR in place of the live one. Returns the
    /// captions, how many times the OCR was asked, and the window it was given.
    private func read(_ root: FakeAXNode, ocrReturning lines: [CapturedLine]) -> ([CapturedLine], Int, String?) {
        var calls = 0
        var target: String?
        let out = WebexMeetingSource.readAllCaptions(root, ocr: { w in
            calls += 1; target = w.title; return lines
        })
        return (out, calls, target)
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
        let (out, calls, _) = read(root, ocrReturning: ocrLines)
        #expect(out == [CapturedLine(speaker: "Bob Jones", text: "from the panel")])
        #expect(calls == 0)
    }

    @Test("OCR reads the meeting window, not the caption controls window")
    func ocrReadsMeetingWindow() {
        // 2026-10-23: screenshots of the button-only window read nothing all
        // call; the captions are painted into the meeting window.
        let root = FakeAXNode(role: "AXApplication", children: [captionWindow, meetingWindow])
        let (out, calls, target) = read(root, ocrReturning: ocrLines)
        #expect(out == ocrLines)
        #expect(calls == 1)
        #expect(target == "AWS: FS - Bedrock sync ")
    }

    @Test("With the 46.9 caption window, an AX Name: text value is not a caption")
    func overlaySkippedWithCaptionWindow() {
        // The only Steno lines on 2026-10-23 were a chat notification read by
        // the overlay reader while captions ran in the meeting window.
        let toast = FakeAXNode(role: "AXWindow", children: [
            FakeAXNode(value: "Saurabh Trikande-AWS: Ben- Just so you can share broadly with the team."),
        ])
        let root = FakeAXNode(role: "AXApplication", children: [meetingWindow, toast, captionWindow])
        let (out, calls, _) = read(root, ocrReturning: ocrLines)
        #expect(out == ocrLines)
        #expect(calls == 1)
        let (silent, _, _) = read(root, ocrReturning: [])
        #expect(silent.isEmpty)
    }

    @Test("Without the 46.9 caption window the overlay is read and OCR is never asked")
    func noCaptionWindow() {
        let float = FakeAXNode(role: "AXWindow", children: [
            FakeAXNode(role: "AXStaticText", value: "Bob Jones: from the overlay"),
        ])
        let root = FakeAXNode(role: "AXApplication", children: [meetingWindow, float])
        let (out, calls, _) = read(root, ocrReturning: ocrLines)
        #expect(out == [CapturedLine(speaker: "Bob Jones", text: "from the overlay")])
        #expect(calls == 0)
        let (none, noCalls, _) = read(FakeAXNode(role: "AXApplication", children: [meetingWindow]), ocrReturning: ocrLines)
        #expect(none.isEmpty)
        #expect(noCalls == 0)
    }

    // MARK: Caption strip and truncated names

    @Test("The caption strip is the bottom fifth of the window image")
    func stripIsBottom() throws {
        // 4x10 image: white, with its bottom two rows black (CGContext is
        // bottom-left origin, so rows 0 and 1 are the bottom of the image).
        let ctx = try #require(CGContext(data: nil, width: 4, height: 10, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        ctx.setFillColor(gray: 1, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: 4, height: 10))
        ctx.setFillColor(gray: 0, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: 4, height: 2))
        let image = try #require(ctx.makeImage())
        let strip = try #require(WebexCaptionOCR.captionStrip(of: image))
        #expect(strip.width == 4 && strip.height == 2)
        let out = try #require(CGContext(data: nil, width: 4, height: 2, bitsPerComponent: 8, bytesPerRow: 4,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        out.draw(strip, in: CGRect(x: 0, y: 0, width: 4, height: 2))
        let px = try #require(out.data).bindMemory(to: UInt8.self, capacity: 8)
        #expect((0..<8).allSatisfy { px[$0] == 0 })
    }

    @Test("Truncated speaker names collapse to one spelling")
    func truncatedNames() throws {
        // Spellings from NoteBuddy's 2026-10-23 transcript of the same call.
        for raw in ["Justin Thomas (...", "Justin Thomas (..", "Justin Thomas (\u{2026}"] {
            #expect(try #require(WebexCaptionOCR.splitSpeaker("\(raw): yes")).0 == "Justin Thomas", "\(raw)")
        }
        #expect(try #require(WebexCaptionOCR.splitSpeaker("cksri(AWS): ok")).0 == "cksri(AWS)")
        #expect(try #require(WebexCaptionOCR.splitSpeaker("SJC25-03.402: ok")).0 == "SJC25-03.402")
        var acc = TranscriptAccumulator()
        acc.ingest(visible: WebexCaptionOCR.captions(fromLines: ["Justin Thomas (...: Yeah, and,"]))
        acc.ingest(visible: WebexCaptionOCR.captions(fromLines: ["Justin Thomas (..: Yeah, and, it looks like"]))
        #expect(acc.lines.map(\.text) == ["Yeah, and, it looks like"])
    }

    // MARK: One name per speaker across misreads

    @Test("Misread spellings of one person map to the first spelling seen")
    func speakerNamesAreStable() {
        // Spellings from NoteBuddy's OCR of the 2026-10-23 strip, after the
        // truncation mark is dropped: spacing, Cyrillic look-alikes (U+041D,
        // U+0435), and a first letter or two cut off at the strip edge.
        var names = WebexCaptionOCR.SpeakerNames()
        #expect(names.canonical("Ben Schiborr(He") == "Ben Schiborr(He")
        for variant in ["Ben Schiborr (He", "Ben Schiborr(\u{041D}e", "Ben Schiborr(\u{041D}\u{0435}",
                        "Ben Schiborr(H\u{0435}", "en Schiborr(He", "n Schiborr(He"] {
            #expect(names.canonical(variant) == "Ben Schiborr(He", "\(variant)")
        }
        #expect(names.canonical("Mohamed Omar (A") == "Mohamed Omar (A")
        #expect(names.canonical("ohamed Omar (A") == "Mohamed Omar (A")
        #expect(names.canonical("Mohamed Omar A") == "Mohamed Omar (A")
        #expect(names.canonical("cksri(AWS)") == "cksri(AWS)")
        #expect(names.canonical("cksri (AWS)") == "cksri(AWS)")
    }

    @Test("Different people keep different names")
    func differentPeopleStayApart() {
        var names = WebexCaptionOCR.SpeakerNames()
        #expect(names.canonical("Justin Thomas") == "Justin Thomas")
        #expect(names.canonical("Bhagvan (AWS SA)") == "Bhagvan (AWS SA)")
        #expect(names.canonical("Ana Smith") == "Ana Smith")
        // "na Smith" is a cut first letter of Ana; "Dana Smith" is someone else.
        #expect(names.canonical("Dana Smith") == "Dana Smith")
        #expect(names.canonical("Al") == "Al")
        // A two-character key is too short to claim a longer name's suffix.
        #expect(names.canonical("l") == "l")
    }

    @Test("A growing caption under shifting spellings collapses to one line")
    func shiftingSpellingsCollapse() {
        var names = WebexCaptionOCR.SpeakerNames()
        var acc = TranscriptAccumulator()
        for poll in [["Ben Schiborr(He...: Yeah, yeah."],
                     ["Ben Schiborr (He..: Yeah, yeah. I want to ask"],
                     ["Ben Schiborr(\u{041D}e...: Yeah, yeah. I want to ask you about that"]] {
            acc.ingest(visible: names.apply(WebexCaptionOCR.captions(fromLines: poll)))
        }
        #expect(acc.lines.map { CapturedLine(speaker: $0.speaker, text: $0.text) } == [
            CapturedLine(speaker: "Ben Schiborr(He", text: "Yeah, yeah. I want to ask you about that"),
        ])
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
