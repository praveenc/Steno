import Foundation
import Testing
@testable import StenoCore

// These suites cover the pure, AX-free logic distilled from NoteBuddy's proven
// capture engines: title classification, caption parsing, and the composite
// probe order. The live AX readers (findMeeting, readCaptions on real elements)
// are exercised by manual end to end verification against a running meeting.

// MARK: - Captured line rendering

@Suite("Captured line rendering")
struct CapturedLineTests {
    @Test("Renders speaker and text")
    func speakerAndText() {
        #expect(CapturedLine(speaker: "Alice", text: "Hello").rendered == "Alice: Hello")
    }

    @Test("Renders text only when the speaker is empty")
    func textOnly() {
        #expect(CapturedLine(text: "Hello").rendered == "Hello")
    }

    @Test("Trims whitespace around speaker and text")
    func trims() {
        #expect(CapturedLine(speaker: "  Bob  ", text: "  hi  ").rendered == "Bob: hi")
    }

    @Test("renderTranscript joins non-empty rendered lines with newlines")
    func joins() {
        let lines = [
            CapturedLine(speaker: "A", text: "one"),
            CapturedLine(text: ""),
            CapturedLine(speaker: "B", text: "two"),
        ]
        #expect(renderTranscript(lines) == "A: one\nB: two")
    }
}

// MARK: - Slack huddle classification

@Suite("Slack huddle classification")
struct SlackClassifyTests {
    @Test("Active on the huddle prefixes")
    func active() {
        #expect(SlackMeetingSource.classify("Huddle: @Alice - Amazon - Slack") == .active)
        #expect(SlackMeetingSource.classify("Huddle with Alice") == .active)
    }

    @Test("Rejects post-call and browser states")
    func reject() {
        #expect(SlackMeetingSource.classify("Huddle ended") == .reject)
        #expect(SlackMeetingSource.classify("You left the huddle") == .reject)
        #expect(SlackMeetingSource.classify("Huddles") == .reject)
        #expect(SlackMeetingSource.classify("Huddle preview") == .reject)
        #expect(SlackMeetingSource.classify("Start a huddle") == .reject)
        #expect(SlackMeetingSource.classify("Join huddle") == .reject)
    }

    @Test("Unrelated when the title has no huddle")
    func unrelated() {
        #expect(SlackMeetingSource.classify("general - Amazon - Slack") == .unrelated)
    }

    @Test("Falls back for ambiguous huddle titles")
    func fallback() {
        #expect(SlackMeetingSource.classify("Team huddle") == .fallback)
    }
}

// MARK: - Slack readable title

@Suite("Slack readable title")
struct SlackTitleTests {
    @Test("Strips the at-sign and trailing app chrome")
    func stripsChrome() {
        #expect(
            SlackMeetingSource.readableTitle(fromWindowTitle: "Huddle: @Alice Smith - Amazon - Slack")
                == "Huddle: Alice Smith"
        )
    }

    @Test("Passes through titles without the Huddle prefix")
    func passthrough() {
        #expect(SlackMeetingSource.readableTitle(fromWindowTitle: "Huddle with Alice") == "Huddle with Alice")
    }
}

// MARK: - Slack speaker heuristic

@Suite("Slack speaker heuristic")
struct SlackSpeakerHeuristicTests {
    @Test("Known speakers always match")
    func known() {
        #expect(SlackMeetingSource.looksLikeSpeaker("Alice Smith", knownSpeakers: ["Alice Smith"]))
    }

    @Test("Title-cased two to four word names match, sentences do not")
    func nameShape() {
        #expect(SlackMeetingSource.looksLikeSpeaker("Bob Jones", knownSpeakers: []))
        #expect(!SlackMeetingSource.looksLikeSpeaker("hello there friend", knownSpeakers: []))
        #expect(!SlackMeetingSource.looksLikeSpeaker("This is a full sentence here", knownSpeakers: []))
        #expect(!SlackMeetingSource.looksLikeSpeaker("Yeah.", knownSpeakers: []))
    }
}

// MARK: - Slack caption parsing

@Suite("Slack caption parsing")
struct SlackCaptionTests {
    @Test("Groups text runs under the most recent speaker")
    func groups() {
        let texts = ["Alice Smith", "Hello there", "Bob Jones", "Hi back"]
        let lines = SlackMeetingSource.parseCaptions(fromStaticTexts: texts)
        #expect(lines == [
            CapturedLine(speaker: "Alice Smith", text: "Hello there"),
            CapturedLine(speaker: "Bob Jones", text: "Hi back"),
        ])
    }

    @Test("Skips the caption preamble")
    func skipsPreamble() {
        let texts = ["Captions are being generated", "Alice Smith", "Hello"]
        let lines = SlackMeetingSource.parseCaptions(fromStaticTexts: texts)
        #expect(lines == [CapturedLine(speaker: "Alice Smith", text: "Hello")])
    }
}

// MARK: - Slack caption container detection

@Suite("Slack caption container detection")
struct SlackCaptionContainerTests {
    @Test("List-like roles carrying a caption keyword match")
    func matches() {
        #expect(SlackMeetingSource.looksLikeCaptionContainer(role: "AXList", desc: "Transcript", title: ""))
        #expect(SlackMeetingSource.looksLikeCaptionContainer(role: "AXScrollArea", desc: "", title: "Captions"))
        // Descriptor drift: a keyword substring still matches.
        #expect(SlackMeetingSource.looksLikeCaptionContainer(role: "AXList", desc: "Live captions (English)", title: ""))
        // Case-insensitive.
        #expect(SlackMeetingSource.looksLikeCaptionContainer(role: "AXGroup", desc: "TRANSCRIPT", title: ""))
    }

    @Test("Wrong role or missing keyword does not match")
    func rejects() {
        // Right keyword, wrong role: an incidental label is not the container.
        #expect(!SlackMeetingSource.looksLikeCaptionContainer(role: "AXStaticText", desc: "Caption settings", title: ""))
        #expect(!SlackMeetingSource.looksLikeCaptionContainer(role: "AXButton", desc: "Close transcript", title: ""))
        // Right role, no keyword.
        #expect(!SlackMeetingSource.looksLikeCaptionContainer(role: "AXList", desc: "Message list", title: "Thread"))
    }
}

// MARK: - Slack combined caption fallback

@Suite("Slack combined caption fallback")
struct SlackCombinedCaptionTests {
    @Test("Recognizes combined Speaker: text captions")
    func recognizes() {
        #expect(SlackMeetingSource.looksLikeCombinedCaption("Alice Smith: yes that works."))
        #expect(SlackMeetingSource.looksLikeCombinedCaption("JP Ruiz (AWS): I understand this"))
    }

    @Test("Rejects UI labels, single-word speakers, and colon-free lines")
    func rejects() {
        #expect(!SlackMeetingSource.looksLikeCombinedCaption("Status: Connected"))
        #expect(!SlackMeetingSource.looksLikeCombinedCaption("Huddle with Alice Smith"))
        #expect(!SlackMeetingSource.looksLikeCombinedCaption("Captions are being generated"))
        #expect(!SlackMeetingSource.looksLikeCombinedCaption("Send to: everyone"))
        #expect(!SlackMeetingSource.looksLikeCombinedCaption("Hi: yo"))
    }

    @Test("Parses each combined leaf into its own line, dropping chrome")
    func parses() {
        let texts = [
            "Huddle with ",
            "Alice Smith",
            "Alice Smith: yes that works.",
            "Bob Jones: sounds good to me",
        ]
        let lines = SlackMeetingSource.parseCombinedCaptions(fromStaticTexts: texts)
        #expect(lines == [
            CapturedLine(speaker: "Alice Smith", text: "yes that works."),
            CapturedLine(speaker: "Bob Jones", text: "sounds good to me"),
        ])
    }
}

// MARK: - WebEx hub cell parsing

@Suite("WebEx hub cell parsing")
struct WebexHubCellTests {
    @Test("Extracts speaker and text, dropping the timestamp and row counter")
    func parses() {
        let line = WebexMeetingSource.parseHubCell(desc: "At 03:57, JP Ruiz (AWS), I understand. Row 41 of 43")
        #expect(line == CapturedLine(speaker: "JP Ruiz (AWS)", text: "I understand"))
    }

    @Test("Uses Unknown when the speaker field is empty")
    func unknownSpeaker() {
        let line = WebexMeetingSource.parseHubCell(desc: "At 03:57, , hello there everyone. Row 1 of 2")
        #expect(line == CapturedLine(speaker: "Unknown", text: "hello there everyone"))
    }

    @Test("Returns nil for non-caption cells")
    func nonCaption() {
        #expect(WebexMeetingSource.parseHubCell(desc: "Participants") == nil)
    }
}

// MARK: - WebEx overlay parsing

@Suite("WebEx overlay parsing")
struct WebexOverlayTests {
    @Test("Recognizes speaker-shaped caption values")
    func recognizes() {
        #expect(WebexMeetingSource.looksLikeCaptionValue("John Smith: Hello everyone welcome"))
        #expect(WebexMeetingSource.looksLikeCaptionValue("JP Ruiz (AWS): I understand this"))
    }

    @Test("Rejects UI labels, short values, and colon-free lines")
    func rejects() {
        #expect(!WebexMeetingSource.looksLikeCaptionValue("Status: Connected"))
        #expect(!WebexMeetingSource.looksLikeCaptionValue("Hi: yo"))
        #expect(!WebexMeetingSource.looksLikeCaptionValue("no colon here at all"))
    }

    @Test("Parses speaker to text lines, dropping malformed ones")
    func parsesOverlay() {
        let raw = "John Smith: Hello everyone\nGarbageWithoutColon\nJP Ruiz: Thanks"
        let lines = WebexMeetingSource.parseOverlay(value: raw)
        #expect(lines == [
            CapturedLine(speaker: "John Smith", text: "Hello everyone"),
            CapturedLine(speaker: "JP Ruiz", text: "Thanks"),
        ])
    }
}

// MARK: - Zoom meeting-active signal

@Suite("Zoom meeting-active signal")
struct ZoomMeetingActiveTests {
    @Test("Any single positive signal keeps the meeting active")
    func anySignal() {
        #expect(ZoomMeetingSource.isMeetingActive(hasWindow: true, hasCaptionRoot: false, hasConnectedTime: false))
        #expect(ZoomMeetingSource.isMeetingActive(hasWindow: false, hasCaptionRoot: true, hasConnectedTime: false))
        // The screen-share case: window and caption table gone, timer alone holds.
        #expect(ZoomMeetingSource.isMeetingActive(hasWindow: false, hasCaptionRoot: false, hasConnectedTime: true))
    }

    @Test("No signal reports no meeting")
    func noSignal() {
        #expect(!ZoomMeetingSource.isMeetingActive(hasWindow: false, hasCaptionRoot: false, hasConnectedTime: false))
    }
}

// MARK: - Composite probe order

@Suite("Composite meeting source")
struct CompositeMeetingSourceTests {
    private func obs(_ platform: MeetingPlatform, _ title: String) -> MeetingObservation {
        MeetingObservation(platform: platform, meetingId: "", rawTitle: title, transcriptText: "")
    }

    @Test("Returns the first source that reports a meeting")
    func firstActive() {
        let webex = obs(.webex, "B")
        let composite = CompositeMeetingSource(sources: [
            FakeMeetingSource([nil]),
            FakeMeetingSource([webex]),
            FakeMeetingSource([obs(.zoom, "C")]),
        ])
        #expect(composite.currentObservation() == webex)
    }

    @Test("Returns nil when no source reports a meeting")
    func none() {
        let composite = CompositeMeetingSource(sources: [
            FakeMeetingSource([nil]),
            FakeMeetingSource([nil]),
        ])
        #expect(composite.currentObservation() == nil)
    }
}
