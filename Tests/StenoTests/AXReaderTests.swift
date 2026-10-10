import Foundation
import Testing
@testable import StenoCore

// Fixture-backed tests for the Accessibility caption readers. These build an
// in-memory AXNode tree that mirrors each platform's known meeting UI layout and
// pin the reader's output, so a change that breaks one platform's parsing is
// caught without a live meeting. The pure string helpers are covered separately
// in MeetingSourceTests.

// MARK: - Zoom

@Suite("Zoom reader (fixture)")
struct ZoomReaderFixtureTests {
    /// Zoom renders captions as an AXTable (desc "Closed caption subtitles") whose
    /// rows hold a cell with an AXImage (speaker in its description) and an
    /// AXStaticText (the caption text in its value).
    private func captionTable(_ rows: [(speaker: String, text: String)]) -> FakeAXNode {
        FakeAXNode(
            role: "AXTable",
            desc: "Closed caption subtitles",
            children: rows.map { row in
                FakeAXNode(role: "AXRow", children: [
                    FakeAXNode(role: "AXCell", children: [
                        .image(speaker: row.speaker),
                        .staticText(row.text),
                    ])
                ])
            }
        )
    }

    @Test("Reads the caption table into ordered speaker and text lines")
    func readsTable() {
        let root = FakeAXNode(children: [
            captionTable([("Alice", "Hello everyone"), ("Bob", "Hi Alice")])
        ])
        let lines = ZoomMeetingSource.readCaptions(root)
        #expect(lines == [
            CapturedLine(speaker: "Alice", text: "Hello everyone"),
            CapturedLine(speaker: "Bob", text: "Hi Alice"),
        ])
    }

    @Test("Skips a row whose caption text is empty")
    func skipsEmptyText() {
        let root = FakeAXNode(children: [
            captionTable([("Alice", "Present"), ("Bob", "")])
        ])
        let lines = ZoomMeetingSource.readCaptions(root)
        #expect(lines == [CapturedLine(speaker: "Alice", text: "Present")])
    }

    @Test("Reports no captions when the table is absent")
    func noTable() {
        let root = FakeAXNode(children: [FakeAXNode(role: "AXGroup")])
        #expect(ZoomMeetingSource.readCaptions(root).isEmpty)
    }

    @Test("hasMeetingWindow is true for the Zoom Meeting window")
    func meetingWindow() {
        let root = FakeAXNode(children: [FakeAXNode(role: "AXWindow", title: "Zoom Meeting")])
        #expect(ZoomMeetingSource.hasMeetingWindow(root))
    }

    @Test("hasMeetingWindow is true when a window subtree holds the caption table")
    func meetingWindowViaTable() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", title: "Some Window", children: [captionTable([("A", "hi")])])
        ])
        #expect(ZoomMeetingSource.hasMeetingWindow(root))
    }

    @Test("hasMeetingWindow is true for the floating video window during a screen share")
    func meetingWindowFloating() {
        // When the meeting video pops out (screen share / minimize), Zoom shows a
        // "zoom floating video window" and drops the "Zoom Meeting" window, the
        // caption table, and the connected-time element. Recognizing this window
        // keeps the session alive instead of timing out and splitting the
        // transcript mid-meeting.
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", title: "zoom floating video window"),
            FakeAXNode(role: "AXWindow", title: "Zoom Workplace")
        ])
        #expect(ZoomMeetingSource.hasMeetingWindow(root))
    }

    @Test("hasMeetingWindow is false for only the Zoom Workplace home window")
    func noMeetingWindowWorkplaceOnly() {
        // The Workplace/home window alone is not a meeting; it is present when
        // Zoom is open but idle, so it must not hold a session open.
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", title: "Zoom Workplace")
        ])
        #expect(!ZoomMeetingSource.hasMeetingWindow(root))
    }

    @Test("hasConnectedTime detects either connected-time marker (screen-share lifeline)")
    func connectedTime() {
        let unmetered = FakeAXNode(children: [
            FakeAXNode(role: "AXStaticText", desc: "My connected time is 00:12:34")
        ])
        let free = FakeAXNode(children: [
            FakeAXNode(role: "AXStaticText", desc: "Time remaining, 39:00")
        ])
        #expect(ZoomMeetingSource.hasConnectedTime(unmetered))
        #expect(ZoomMeetingSource.hasConnectedTime(free))
        #expect(!ZoomMeetingSource.hasConnectedTime(FakeAXNode(children: [.staticText("nothing")])))
    }

    @Test("hasConnectedTime detects the marker in the AX value, as real Zoom stores it")
    func connectedTimeInValue() {
        // Zoom carries the connected-time timer as an AXStaticText VALUE, exactly
        // like the caption text the reader pulls from `valueText`, not as a
        // description. During a screen share this is the only surviving live
        // signal, so missing it fragments the transcript. Model it the way Zoom
        // actually exposes it.
        let unmetered = FakeAXNode(children: [
            FakeAXNode(role: "AXStaticText", value: "My connected time is 00:12:34")
        ])
        let free = FakeAXNode(children: [
            FakeAXNode(role: "AXStaticText", value: "Time remaining, 39:00")
        ])
        #expect(ZoomMeetingSource.hasConnectedTime(unmetered))
        #expect(ZoomMeetingSource.hasConnectedTime(free))
    }

    @Test("parseConnectedElapsed reads paid connected time as elapsed seconds")
    func parseConnectedPaid() {
        #expect(ZoomMeetingSource.parseConnectedElapsed("My connected time is 00:12:34") == 754)
        #expect(ZoomMeetingSource.parseConnectedElapsed("My connected time is 01:00:52") == 3652)
        #expect(ZoomMeetingSource.parseConnectedElapsed("My connected time is 00:00:00") == 0)
    }

    @Test("parseConnectedElapsed converts the free-plan countdown to elapsed seconds")
    func parseConnectedFree() {
        // 40:00 cap. "Time remaining, 39:00" means 1 minute elapsed.
        #expect(ZoomMeetingSource.parseConnectedElapsed("Time remaining, 39:00") == 60)
        #expect(ZoomMeetingSource.parseConnectedElapsed("Time remaining, 40:00") == 0)
        #expect(ZoomMeetingSource.parseConnectedElapsed("Time remaining, 00:30") == 40 * 60 - 30)
    }

    @Test("parseConnectedElapsed returns nil when there is no clock")
    func parseConnectedNone() {
        #expect(ZoomMeetingSource.parseConnectedElapsed("Participants") == nil)
        #expect(ZoomMeetingSource.parseConnectedElapsed("") == nil)
        #expect(ZoomMeetingSource.parseConnectedElapsed("connected time") == nil)
    }

    @Test("readConnectedElapsed finds the timer anywhere in the tree")
    func readConnectedElapsedFromTree() {
        let tree = FakeAXNode(children: [
            FakeAXNode(role: "AXGroup", children: [
                FakeAXNode(role: "AXStaticText", value: "My connected time is 00:05:00")
            ])
        ])
        #expect(ZoomMeetingSource.readConnectedElapsed(tree) == 300)
        // No timer present: nil, so the coordinator's reset check is disabled.
        let none = FakeAXNode(children: [FakeAXNode(role: "AXStaticText", value: "nothing")])
        #expect(ZoomMeetingSource.readConnectedElapsed(none) == nil)
    }

    @Test("Zoom diagnostic renders the roots and caption-bearing nodes")
    func zoomDiagnosticRender() {
        let main = FakeAXNode(role: "AXApplication", children: [
            FakeAXNode(role: "AXWindow", title: "Zoom Meeting", children: [
                FakeAXNode(role: "AXStaticText", value: "My connected time is 00:03:00")
            ])
        ])
        let text = ZoomCaptureDiagnostics.render(roots: [("us.zoom.xos", main)])
        #expect(text.contains("Steno Zoom capture diagnostic"))
        #expect(text.contains("== Root us.zoom.xos =="))
        #expect(text.contains("Zoom Meeting"))
        #expect(text.contains("My connected time is 00:03:00"))
    }

    @Test("Reads a meaningful title, skipping generic UI labels")
    func title() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", title: "Zoom Meeting", children: [
                FakeAXNode(role: "AXUnknown", desc: "Participants"),      // skipped
                FakeAXNode(role: "AXUnknown", desc: "Weekly Planning Sync"),
            ])
        ])
        #expect(ZoomMeetingSource.readTitle(root) == "Weekly Planning Sync")
    }

    @Test("Parses the meeting id from a Meeting ID: value")
    func meetingId() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXStaticText", value: "Meeting ID: 123 456 7890")
        ])
        #expect(ZoomMeetingSource.readMeetingId(root) == "1234567890")
    }
}

// MARK: - WebEx

@Suite("WebEx reader (fixture)")
struct WebexReaderFixtureTests {
    /// The structured Captions panel: an AXGroup titled "Captions" whose children
    /// are per-line AXGroups of [speaker, timestamp, text] static texts.
    private func captionsPanel(_ lines: [(String, String)]) -> FakeAXNode {
        FakeAXNode(
            role: "AXGroup",
            title: "Captions",
            children: lines.map { speaker, text in
                FakeAXNode(role: "AXGroup", children: [
                    .staticText(speaker),
                    .staticText("00:01"),
                    .staticText(text),
                ])
            }
        )
    }

    @Test("Reads the structured captions panel")
    func panel() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [captionsPanel([("Alice", "hello"), ("Bob", "hi there")])])
        ])
        let lines = WebexMeetingSource.readAllCaptions(root)
        #expect(lines == [
            CapturedLine(speaker: "Alice", text: "hello"),
            CapturedLine(speaker: "Bob", text: "hi there"),
        ])
    }

    @Test("Falls back to hub AXCell rows when no panel is present")
    func hubCells() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [
                FakeAXNode(role: "AXCell", desc: "At 03:57, JP Ruiz (AWS), I understand. Row 41 of 43"),
                FakeAXNode(role: "AXCell", desc: "At 03:58, Ana, Sounds good. Row 42 of 43"),
            ])
        ])
        let lines = WebexMeetingSource.readAllCaptions(root)
        #expect(lines == [
            CapturedLine(speaker: "JP Ruiz (AWS)", text: "I understand"),
            CapturedLine(speaker: "Ana", text: "Sounds good"),
        ])
    }

    @Test("Falls back to the floating overlay when neither panel nor hub cells exist")
    func overlay() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [
                FakeAXNode(role: "AXStaticText", value: "Alice Smith: Hello everyone\nBob Jones: Thanks")
            ])
        ])
        let lines = WebexMeetingSource.readAllCaptions(root)
        #expect(lines == [
            CapturedLine(speaker: "Alice Smith", text: "Hello everyone"),
            CapturedLine(speaker: "Bob Jones", text: "Thanks"),
        ])
    }

    @Test("Prefers the panel over hub cells when both are present")
    func panelWinsOverHub() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [
                captionsPanel([("Panel", "from panel")]),
                FakeAXNode(role: "AXCell", desc: "At 03:57, Hub, from hub. Row 1 of 1"),
            ])
        ])
        let lines = WebexMeetingSource.readAllCaptions(root)
        #expect(lines == [CapturedLine(speaker: "Panel", text: "from panel")])
    }

    @Test("Detects a meeting window by an in-call toolbar signal")
    func meetingWindowDetection() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [
                FakeAXNode(role: "AXButton", title: "Leave meeting")
            ])
        ])
        #expect(WebexMeetingSource.findMeetingWindow(root) != nil)
        // A window with no in-call control is not a meeting window.
        let idle = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [FakeAXNode(role: "AXButton", title: "Settings")])
        ])
        #expect(WebexMeetingSource.findMeetingWindow(idle) == nil)
    }

    /// A meeting window shaped like the 2026-09-11 live dump: title, Meeting
    /// Info button, the meeting name as a static text, the `Call duration`
    /// timer with its label in the node title and the clock in its value, then
    /// the toolbar.
    private func liveMeetingWindow(duration: String) -> FakeAXNode {
        FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync ", children: [
            FakeAXNode(role: "AXButton", title: "Meeting Info"),
            FakeAXNode(role: "AXStaticText", value: "AWS: FS - Bedrock sync "),
            FakeAXNode(role: "AXStaticText", title: "Call duration", value: duration),
            FakeAXNode(role: "AXButton", title: "Closed captions more options"),
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
        ])
    }

    /// The multitasking floating window exactly as the 2026-10-02 diagnostic
    /// recorded it: the Call duration timer, the video grid, and the call
    /// buttons, no caption tree. It has more children than a sparse main
    /// window, so the old richest-subtree rule picked it and its chrome title.
    private func floatingWindow(duration: String = "23:30") -> FakeAXNode {
        FakeAXNode(role: "AXWindow", title: "Webex multitasking floating window", children: [
            FakeAXNode(role: "AXImage", desc: "application icon"),
            FakeAXNode(role: "AXStaticText", value: "Webex"),
            FakeAXNode(role: "AXStaticText", title: "Call duration", value: duration),
            FakeAXNode(role: "AXButton", title: "Hide video view"),
            FakeAXNode(role: "AXScrollArea", children: [
                FakeAXNode(role: "AXList", title: "Video Grid Area", children: [
                    FakeAXNode(role: "AXGroup", title: "Chaitanya, , , , Video on, ", children: [
                        FakeAXNode(role: "AXStaticText", value: "Chaitanya"),
                        FakeAXNode(role: "AXStaticText", value: "Unverified"),
                    ]),
                ]),
            ]),
            FakeAXNode(role: "AXButton", title: "Unmute"),
            FakeAXNode(role: "AXButton", title: "Stop video"),
            FakeAXNode(role: "AXButton"),
            FakeAXNode(role: "AXButton"),
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
        ])
    }

    @Test("The subject window is chosen over a richer floating window")
    func prefersSubjectWindow() throws {
        let main = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync ", children: [
            FakeAXNode(role: "AXStaticText", title: "Call duration", value: "23:30"),
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
        ])
        let root = FakeAXNode(role: "AXApplication", title: "Webex", children: [floatingWindow(), main])
        let chosen = try #require(WebexMeetingSource.findMeetingWindow(root))
        #expect(TitleHygiene.clean(WebexMeetingSource.readTitle(chosen)) == "AWS: FS - Bedrock sync")
        // Order does not matter: the subject wins from either position.
        let reversed = FakeAXNode(role: "AXApplication", title: "Webex", children: [main, floatingWindow()])
        let again = try #require(WebexMeetingSource.findMeetingWindow(reversed))
        #expect(TitleHygiene.clean(WebexMeetingSource.readTitle(again)) == "AWS: FS - Bedrock sync")
    }

    @Test("The floating window alone is a meeting with no real title")
    func floatingWindowAloneIsGeneric() throws {
        let root = FakeAXNode(role: "AXApplication", title: "Webex", children: [floatingWindow()])
        let chosen = try #require(WebexMeetingSource.findMeetingWindow(root))
        #expect(!TitleHygiene.isReal(TitleHygiene.clean(WebexMeetingSource.readTitle(chosen))))
        #expect(WebexMeetingSource.readCallDuration(chosen) == 23 * 60 + 30)
    }

    @Test("Meeting-information rows are never read as captions")
    func infoRowsAreNotCaptions() {
        // The overlay reader matched "Access Code: 24820641177" from the
        // meeting info panel in every 2026-10-02 transcript. The denylist
        // entries ended in a colon and were compared against the speaker with
        // the colon stripped, so they never matched; "Status: Connected" only
        // passed the old test because "Status" has no space.
        for row in ["Access Code: 24820641177", "Host Key: 123456", "Meeting Number: 2482 064 1177",
                    "Attendee ID: 7788", "Video Address: 24820641177@meet.webex.com",
                    "Audio Connection: Use computer audio"] {
            #expect(!WebexMeetingSource.looksLikeCaptionValue(row), "\(row)")
            let window = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [
                FakeAXNode(role: "AXButton", title: "Leave meeting"),
                FakeAXNode(role: "AXStaticText", value: row),
            ])
            let root = FakeAXNode(role: "AXApplication", children: [window])
            #expect(WebexMeetingSource.readAllCaptions(root).isEmpty, "\(row)")
        }
        // A real two-word speaker is still a caption, including names that
        // begin with a denylisted label: the match is exact, not a prefix.
        #expect(WebexMeetingSource.looksLikeCaptionValue("Ruchi Agrawal: brb, back in a minute"))
        for speaker in ["Urlich Becker", "Hostetler, Jane", "Hosting Team (AWS)", "Statuser Jones"] {
            #expect(WebexMeetingSource.looksLikeCaptionValue("\(speaker): we can start now"), "\(speaker)")
        }
    }

    @Test("Reads the Call duration timer as elapsed-since-join seconds")
    func callDuration() {
        #expect(WebexMeetingSource.readCallDuration(liveMeetingWindow(duration: "09:24")) == 9 * 60 + 24)
        #expect(WebexMeetingSource.readCallDuration(liveMeetingWindow(duration: "1:02:05")) == 3600 + 120 + 5)
        #expect(WebexMeetingSource.readCallDuration(liveMeetingWindow(duration: "00:00")) == 0)
    }

    @Test("No Call duration text yields no elapsed value")
    func callDurationAbsent() {
        let window = FakeAXNode(role: "AXWindow", children: [
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
            // A caption-shaped clock in an unlabeled static text must not be
            // mistaken for the timer.
            FakeAXNode(role: "AXStaticText", value: "03:57"),
        ])
        #expect(WebexMeetingSource.readCallDuration(window) == nil)
        // Unparseable value: label present, no clock.
        #expect(WebexMeetingSource.readCallDuration(liveMeetingWindow(duration: "connecting")) == nil)
    }

    @Test("Call duration beyond the depth cap is ignored")
    func callDurationDepthCap() {
        var node = FakeAXNode(role: "AXStaticText", title: "Call duration", value: "05:00")
        for _ in 0..<5 { node = FakeAXNode(role: "AXGroup", children: [node]) }
        let window = FakeAXNode(role: "AXWindow", children: [node])
        #expect(WebexMeetingSource.readCallDuration(window) == nil)
    }

    @Test("Call duration alone marks a window as in-meeting")
    func callDurationIsMeetingSignal() {
        let onlyTimer = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [
                FakeAXNode(role: "AXStaticText", title: "Call duration", value: "00:42")
            ])
        ])
        #expect(WebexMeetingSource.findMeetingWindow(onlyTimer) != nil)
        // The older label still counts.
        let older = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [
                FakeAXNode(role: "AXStaticText", desc: "Meeting duration", value: "00:42")
            ])
        ])
        #expect(WebexMeetingSource.findMeetingWindow(older) != nil)
        // A plain static text is not a signal.
        let plain = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", children: [FakeAXNode(role: "AXStaticText", value: "00:42")])
        ])
        #expect(WebexMeetingSource.findMeetingWindow(plain) == nil)
    }

    @Test("WebEx diagnostic renders the roots and caption-bearing nodes")
    func webexDiagnosticRender() {
        let root = FakeAXNode(role: "AXApplication", children: [
            FakeAXNode(role: "AXWindow", title: "Webex Meeting", children: [
                FakeAXNode(role: "AXCell", desc: "At 03:57, JP Ruiz (AWS), I understand. Row 41 of 43"),
                FakeAXNode(role: "AXStaticText", value: "Alice: hello everyone"),
            ])
        ])
        let text = WebexCaptureDiagnostics.render(roots: [("com.webex.meetingmanager", root)])
        #expect(text.contains("Steno WebEx capture diagnostic"))
        #expect(text.contains("== Root com.webex.meetingmanager windows (1) =="))
        #expect(text.contains("== Root com.webex.meetingmanager children =="))
        #expect(text.contains("Webex Meeting"))
        // The AXCell caption row is recorded, so a real hub-cell layout that the
        // reader missed is visible in the dump.
        #expect(text.contains("At 03:57, JP Ruiz (AWS)"))
        #expect(text.contains("Alice: hello everyone"))
    }

    @Test("WebEx diagnostic walks every window deep and marks the chosen one")
    func webexDiagnosticDepthAndChosen() {
        // The 2026-10-02 dump was capped at depth 16 and walked the app's
        // children only, so it held the floating window and none of the main
        // window's captions panel. A panel nested 30 deep in the main window
        // must now appear, under the window list, with the chosen window marked.
        var deep = FakeAXNode(role: "AXStaticText", value: "Ruchi Agrawal: deep caption text")
        for _ in 0..<30 { deep = FakeAXNode(role: "AXGroup", children: [deep]) }
        let main = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
            deep,
        ])
        let floating = FakeAXNode(role: "AXWindow", title: "Webex multitasking floating window")
        let root = FakeAXNode(role: "AXApplication", title: "Webex", children: [floating, main])

        let text = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", root)],
            chosenWindowTitle: "AWS: FS - Bedrock sync"
        )
        #expect(text.contains("Reader chose window: \"AWS: FS - Bedrock sync\""))
        #expect(text.contains("-- window \"AWS: FS - Bedrock sync\"  <- chosen"))
        #expect(text.contains("-- window \"Webex multitasking floating window\"\n"))
        #expect(text.contains("deep caption text"))
        #expect(text.contains("== Root Cisco-Systems.Spark windows (2) =="))
    }

    @Test("WebEx diagnostic records whether the captions toggle is enabled")
    func webexDiagnosticRecordsEnabledState() {
        // WebEx disables Meetings & Calls > Meeting & Call Controls > Start or
        // stop closed captions outside a call and enables it during one. The
        // flag shows in the dump only when false, so an enabled tree stays
        // uncluttered.
        func root(enabled: Bool) -> FakeAXNode {
            FakeAXNode(role: "AXApplication", title: "Webex", children: [
                FakeAXNode(role: "AXMenuBar", children: [
                    FakeAXNode(role: "AXMenuItem", title: "Start or stop closed captions", enabled: enabled),
                    FakeAXNode(role: "AXMenuItem", title: "Open Dialpad"),
                ])
            ])
        }
        let off = WebexCaptureDiagnostics.render(roots: [("Cisco-Systems.Spark", root(enabled: false))])
        #expect(off.contains("title=\"Start or stop closed captions\" enabled=false"))
        #expect(!off.contains("title=\"Open Dialpad\" enabled=false"))

        let on = WebexCaptureDiagnostics.render(roots: [("Cisco-Systems.Spark", root(enabled: true))])
        #expect(on.contains("title=\"Start or stop closed captions\"\n"))
        #expect(!on.contains("enabled=false"))
    }

    @Test("A stray chat line does not suppress the diagnostic")
    func structuredCaptionsGateTheDump() {
        // The overlay reader matches any "Name: text" value. A chat message in
        // the window is not a caption layout, so the dump must still be due.
        let chatOnly = FakeAXNode(role: "AXApplication", children: [
            FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [
                FakeAXNode(role: "AXButton", title: "Leave meeting"),
                FakeAXNode(role: "AXStaticText", value: "Ruchi Agrawal: brb"),
            ])
        ])
        #expect(!WebexMeetingSource.readAllCaptions(chatOnly).isEmpty)
        #expect(!WebexMeetingSource.hasStructuredCaptions(chatOnly))

        let withHub = FakeAXNode(role: "AXApplication", children: [
            FakeAXNode(role: "AXWindow", children: [
                FakeAXNode(role: "AXCell", desc: "At 03:57, JP Ruiz (AWS), I understand. Row 41 of 43"),
            ])
        ])
        #expect(WebexMeetingSource.hasStructuredCaptions(withHub))
    }

    /// The 2026-10-09 WebEx 46.9 tree: the captions panel is its own small
    /// window whose only children are two buttons, beside the meeting window,
    /// which also holds a closed-captions button but carries the call timer.
    @Test("Finds the 46.9 caption window and not the meeting window")
    func captionWindow() throws {
        let panel = FakeAXNode(title: "Window", children: [
            FakeAXNode(role: "AXButton", desc: "Close"),
            FakeAXNode(role: "AXButton", desc: "More options for closed captions"),
        ])
        let unknown = FakeAXNode(role: "AXUnknown", title: "Window")
        let main = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync ", children: [
            FakeAXNode(role: "AXStaticText", title: "Call duration", value: "33:28"),
            FakeAXNode(role: "AXButton", title: "Closed captions more options"),
        ])
        let root = FakeAXNode(role: "AXApplication", children: [main, unknown, panel])
        let found = try #require(WebexMeetingSource.findCaptionWindow(root))
        #expect(found.children.count == 2)
        // Without the panel window nothing qualifies: not the meeting window,
        // not the empty AXUnknown window.
        #expect(WebexMeetingSource.findCaptionWindow(
            FakeAXNode(role: "AXApplication", children: [main, unknown])) == nil)
        // The older floating overlay carries its caption text as an AX element,
        // so it is the overlay reader's, not this layout.
        let olderFloat = FakeAXNode(title: "Window", children: [
            FakeAXNode(role: "AXButton", desc: "More options for closed captions"),
            FakeAXNode(value: "Alice Smith: Hello everyone"),
        ])
        #expect(WebexMeetingSource.findCaptionWindow(
            FakeAXNode(role: "AXApplication", children: [main, olderFloat])) == nil)
    }
}

// MARK: - WebEx chat exclusion

@Suite("WebEx chat is never captured as captions")
struct WebexChatExclusionTests {
    static let actionHint = "Press Enter key to navigate to the action buttons"

    /// One chat row shaped like the 2026-10-09 WebEx 46.9 dump: an AXCell whose
    /// desc is "<text>, <sender>, <time>, <action hint>" with child static texts
    /// for sender and time and an AXScrollArea > AXTextArea holding the body.
    /// `bodyValue` is the AXTextArea value, unknown in the dump; tested both as
    /// the bare message and as "Sender: message".
    private func chatRow(text: String, sender: String, time: String, bodyValue: String) -> FakeAXNode {
        FakeAXNode(role: "AXCell", desc: "\(text), \(sender), \(time), \(Self.actionHint)", children: [
            FakeAXNode(role: "AXButton"),
            FakeAXNode(role: "AXStaticText", value: sender),
            FakeAXNode(role: "AXStaticText", value: time),
            FakeAXNode(role: "AXScrollArea", children: [
                FakeAXNode(role: "AXTextArea", value: bodyValue),
            ]),
        ])
    }

    /// The chat panel subtree: the "thread conversation history, list" scroll
    /// area over a table of chat rows, exactly the 2026-10-09 shape. The two
    /// real transcript lines are included, one with the curly apostrophe.
    private func chatPanel() -> FakeAXNode {
        FakeAXNode(role: "AXScrollArea", desc: "thread conversation history, list", children: [
            FakeAXNode(role: "AXScrollArea", children: [
                FakeAXNode(role: "AXTable", children: [
                    FakeAXNode(role: "AXRow", children: [chatRow(
                        text: "pulled into another call", sender: "Ruchi Agrawal",
                        time: "1:22 PM", bodyValue: "pulled into another call")]),
                    FakeAXNode(role: "AXRow", children: [chatRow(
                        text: "gtg ttys", sender: "Peter M. O\u{2019}Donnell (AWS)",
                        time: "1:31 PM", bodyValue: "Peter M. O\u{2019}Donnell (AWS): gtg ttys")]),
                ]),
            ]),
        ])
    }

    private func meetingWindow(_ extra: [FakeAXNode]) -> FakeAXNode {
        FakeAXNode(role: "AXApplication", children: [
            FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync ", children: [
                FakeAXNode(role: "AXStaticText", title: "Call duration", value: "33:28"),
                FakeAXNode(role: "AXButton", title: "Leave meeting"),
            ] + extra),
        ])
    }

    @Test("Chat messages are not read as captions")
    func chatNotCaptured() {
        let root = meetingWindow([chatPanel()])
        #expect(WebexMeetingSource.readAllCaptions(root).isEmpty)
        #expect(!WebexMeetingSource.hasStructuredCaptions(root))
    }

    // The three guards overlap in the realistic tree, so each is also tested in
    // isolation: a chat shape only the one guard under test can reject. Fault
    // injection removes that guard and the matching isolated test fails.

    @Test("A bare AXTextArea body is excluded by the AXTextArea guard")
    func textAreaGuard() {
        // No conversation-history scroll area, no action-hint cell: only the
        // AXTextArea role guard stands between this body and the overlay reader.
        let root = meetingWindow([
            FakeAXNode(role: "AXTextArea", value: "Ruchi Agrawal: pulled into another call"),
        ])
        #expect(WebexMeetingSource.readAllCaptions(root).isEmpty)
    }

    @Test("An action-hint AXCell is excluded by the cell guard")
    func cellGuard() {
        // The caption-shaped value lives in a plain AXStaticText under a cell
        // whose desc ends with the action hint: only the AXCell guard rejects it.
        let root = meetingWindow([
            FakeAXNode(role: "AXCell", desc: "gtg ttys, Peter M. O\u{2019}Donnell (AWS), 1:31 PM, \(Self.actionHint)", children: [
                FakeAXNode(role: "AXStaticText", value: "Peter M. O\u{2019}Donnell (AWS): gtg ttys"),
            ]),
        ])
        #expect(WebexMeetingSource.readAllCaptions(root).isEmpty)
    }

    @Test("A conversation-history scroll area is excluded by the scroll-area guard")
    func scrollAreaGuard() {
        // A plain AXStaticText caption value directly under the history scroll
        // area (no cell, no text area): only the scroll-area guard rejects it.
        let root = meetingWindow([
            FakeAXNode(role: "AXScrollArea", desc: "thread conversation history, list", children: [
                FakeAXNode(role: "AXStaticText", value: "Ruchi Agrawal: pulled into another call"),
            ]),
        ])
        #expect(WebexMeetingSource.readAllCaptions(root).isEmpty)
    }

    @Test("A real float caption beside the chat is still read")
    func floatBesideChatStillRead() {
        let root = meetingWindow([
            chatPanel(),
            FakeAXNode(role: "AXStaticText", value: "Alice Smith: Hello everyone"),
        ])
        #expect(WebexMeetingSource.readAllCaptions(root) == [
            CapturedLine(speaker: "Alice Smith", text: "Hello everyone"),
        ])
    }
}

// MARK: - WebEx attribute diagnostic

@Suite("WebEx attribute diagnostic")
struct WebexAttributeDiagnosticTests {
    /// The 46.9 caption window: title "Window", empty role, only two buttons,
    /// one mentioning closed captions. This is what `windowNeedsAttributeDump`
    /// and `findCaptionWindow` key on.
    private func captionWindow(children: [FakeAXNode]) -> FakeAXNode {
        FakeAXNode(title: "Window", children: children)
    }

    private var captionButtons: [FakeAXNode] {
        [
            FakeAXNode(role: "AXButton", desc: "Close"),
            FakeAXNode(role: "AXButton", desc: "More options for closed captions"),
        ]
    }

    @Test("Hidden AXChildrenInNavigationOrder text appears in the attribute section")
    func attributeSectionShowsHiddenText() {
        // The caption window's AXChildren are the two chrome buttons, but its
        // real text hangs off AXChildrenInNavigationOrder, which the tree dump
        // never walks. The attribute section must surface it.
        let hiddenText = FakeAXNode(
            role: "AXStaticText",
            attrs: ["AXValue": "\"Ruchi Agrawal: live caption text\""]
        )
        let window = FakeAXNode(
            title: "Window",
            frame: CGRect(x: 10, y: 20, width: 300, height: 80),
            arrays: ["AXChildrenInNavigationOrder": [hiddenText]],
            children: captionButtons
        )
        let root = FakeAXNode(role: "AXApplication", children: [window])
        let text = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", root)],
            probe: { _ in 0 },
            probeState: .init()
        )
        #expect(text.contains("attributes: window \"Window\""))
        #expect(text.contains("frame: (10.0, 20.0, 300.0, 80.0)"))
        #expect(text.contains("via AXChildrenInNavigationOrder (1):"))
        #expect(text.contains("Ruchi Agrawal: live caption text"))
    }

    @Test("The dump records the last OCR outcome only when a caption window exists")
    func ocrOutcomeSection() {
        let window = captionWindow(children: captionButtons)
        let withPanel = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", FakeAXNode(role: "AXApplication", children: [window]))],
            probe: { _ in 0 }, probeState: .init(), ocrOutcome: "Screen Recording not granted")
        #expect(withPanel.contains("caption OCR ==\nlast outcome: Screen Recording not granted"))
        let main = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
        ])
        let without = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", FakeAXNode(role: "AXApplication", children: [main]))],
            probe: { _ in 0 }, probeState: .init(), ocrOutcome: "x")
        #expect(!without.contains("caption OCR"))
    }

    @Test("A normal meeting window with no captions button gets no attribute section")
    func noAttributeSectionForOrdinaryWindow() {
        let main = FakeAXNode(role: "AXWindow", title: "AWS: FS - Bedrock sync", children: [
            FakeAXNode(role: "AXStaticText", title: "Call duration", value: "05:00"),
            FakeAXNode(role: "AXButton", title: "Leave meeting"),
        ])
        let root = FakeAXNode(role: "AXApplication", children: [main])
        let text = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", root)],
            probe: { _ in 0 },
            probeState: .init()
        )
        #expect(!text.contains("attributes: window"))
        #expect(!WebexCaptureDiagnostics.windowNeedsAttributeDump(main))
    }

    @Test("The Chromium probe fires at most once per pid and prints its result code")
    func probeOncePerPid() {
        // A caption window with no text-bearing descendant and a pid is the
        // probe trigger. Across repeated dumps the AX write must happen once;
        // later dumps only report the before/after child count.
        let window = captionWindow(children: captionButtons)
        let root = FakeAXNode(role: "AXApplication", pid: 4242, children: [window])
        let state = WebexCaptureDiagnostics.ChromiumProbeState()
        var calls: [pid_t] = []
        let probe: (pid_t) -> Int32 = { pid in calls.append(pid); return -25204 }

        let first = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", root)], probe: probe, probeState: state)
        #expect(calls == [4242])
        #expect(first.contains("set AXManualAccessibility -> AXError -25204"))

        let second = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", root)], probe: probe, probeState: state)
        #expect(calls == [4242])   // not called again
        #expect(second.contains("already probed (AXManualAccessibility result -25204)"))
    }

    @Test("A caption window that already bears text is not probed")
    func noProbeWhenTextPresent() {
        // The window still qualifies as a caption window (button-only children),
        // but one button carries value text, so hasTextBearingDescendant is true
        // and the probe must be skipped.
        let window = captionWindow(children: [
            FakeAXNode(role: "AXButton", desc: "Close"),
            FakeAXNode(role: "AXButton", desc: "More options for closed captions", value: "Alice: hi"),
        ])
        let root = FakeAXNode(role: "AXApplication", pid: 7, children: [window])
        var called = false
        let text = WebexCaptureDiagnostics.render(
            roots: [("Cisco-Systems.Spark", root)],
            probe: { _ in called = true; return 0 },
            probeState: .init()
        )
        #expect(!called)
        #expect(text.contains("has a text-bearing descendant; not probed"))
    }
}

// MARK: - Slack

@Suite("Slack reader (fixture)")
struct SlackReaderFixtureTests {
    /// A labeled caption container (desc "Transcript") holding the alternating
    /// speaker/text static texts Slack renders.
    private func labeledContainer(_ texts: [String]) -> FakeAXNode {
        FakeAXNode(role: "AXList", desc: "Transcript", children: texts.map(FakeAXNode.staticText))
    }

    @Test("Reads a labeled caption container")
    func labeled() {
        let huddle = FakeAXNode(role: "AXWindow", title: "Huddle with Team", children: [
            labeledContainer(["Alice Smith", "Hello there", "Bob Jones", "Hi back"])
        ])
        let root = FakeAXNode(children: [huddle])
        let lines = SlackMeetingSource.readCaptions(huddleWindow: huddle, slackRoot: root)
        #expect(lines == [
            CapturedLine(speaker: "Alice Smith", text: "Hello there"),
            CapturedLine(speaker: "Bob Jones", text: "Hi back"),
        ])
    }

    @Test("Falls back to combined Speaker: text leaves in an unlabeled group")
    func combinedFallback() {
        let huddle = FakeAXNode(role: "AXWindow", title: "Huddle with Team", children: [
            FakeAXNode(role: "AXGroup", children: [
                .staticText("Alice Smith: yes that works."),
                .staticText("Bob Jones: sounds good to me"),
            ])
        ])
        let root = FakeAXNode(children: [huddle])
        let lines = SlackMeetingSource.readCaptions(huddleWindow: huddle, slackRoot: root)
        #expect(lines == [
            CapturedLine(speaker: "Alice Smith", text: "yes that works."),
            CapturedLine(speaker: "Bob Jones", text: "sounds good to me"),
        ])
    }

    @Test("Finds the caption container in a sibling window, not the huddle window")
    func crossWindow() {
        let huddle = FakeAXNode(role: "AXWindow", title: "Huddle with Team")
        let mainWindow = FakeAXNode(role: "AXWindow", title: "workspace", children: [
            labeledContainer(["Carol Lee", "Over here"])
        ])
        let root = FakeAXNode(children: [huddle, mainWindow])
        let lines = SlackMeetingSource.readCaptions(huddleWindow: huddle, slackRoot: root)
        #expect(lines == [CapturedLine(speaker: "Carol Lee", text: "Over here")])
    }

    @Test("Reports no captions for a huddle with no caption content")
    func empty() {
        let huddle = FakeAXNode(role: "AXWindow", title: "Huddle with Team", children: [
            FakeAXNode(role: "AXGroup", children: [.staticText("Some unrelated chrome")])
        ])
        let root = FakeAXNode(children: [huddle])
        #expect(SlackMeetingSource.readCaptions(huddleWindow: huddle, slackRoot: root).isEmpty)
    }

    @Test("findHuddleWindow rejects post-call and browser windows")
    func rejectsPostCall() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", title: "Huddle ended"),
            FakeAXNode(role: "AXWindow", title: "Huddles"),
        ])
        #expect(SlackMeetingSource.findHuddleWindow(root) == nil)
    }

    @Test("findHuddleWindow selects an active huddle window")
    func selectsActive() {
        let root = FakeAXNode(children: [
            FakeAXNode(role: "AXWindow", title: "general - Amazon - Slack"),
            FakeAXNode(role: "AXWindow", title: "Huddle: @Alice - Amazon - Slack"),
        ])
        let window = SlackMeetingSource.findHuddleWindow(root)
        #expect(window?.title == "Huddle: @Alice - Amazon - Slack")
    }
}
