import Foundation
import Testing
@testable import StenoCore

// Slack 4.53 huddles: detection, title, and caption reading against the tree
// read live on 2026-12-02 (fixture) and against generated trees of the same
// shape (properties). The generator is seeded, so a failing property names the
// seed that reproduces it.

// MARK: - Seeded generator

/// SplitMix64: a small, deterministic generator for property tests.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Slack 4.53 tree builders (shapes from the 2026-12-02 live read)

enum Slack453 {
    /// Nest `node` under `depth` plain AXGroups, as Electron wraps web content.
    static func wrapped(_ node: FakeAXNode, depth: Int) -> FakeAXNode {
        (0..<depth).reduce(node) { inner, _ in FakeAXNode(role: "AXGroup", children: [inner]) }
    }

    static func button(_ desc: String) -> FakeAXNode {
        FakeAXNode(role: "AXButton", desc: desc, title: desc)
    }

    /// One Transcript item: empty avatar group, name group, text group. A growing
    /// line's text group holds runs (older, " ", newer).
    static func item(speaker: String, runs: [String]) -> FakeAXNode {
        FakeAXNode(role: "AXGroup", children: [
            FakeAXNode(role: "AXGroup"),
            FakeAXNode(role: "AXGroup", children: [.staticText(speaker)]),
            FakeAXNode(role: "AXGroup", children: runs.map(FakeAXNode.staticText)),
        ])
    }

    static let header = FakeAXNode(role: "AXGroup", children: [
        FakeAXNode(role: "AXGroup", children: [
            .staticText("Captions are being generated in English (US). "),
            button("Change huddle language"),
        ])
    ])

    static func transcript(_ items: [FakeAXNode]) -> FakeAXNode {
        FakeAXNode(role: "AXGroup", desc: "Captions", title: "Captions", children: [
            FakeAXNode(role: "AXList", desc: "Transcript", title: "Transcript", children: [header] + items)
        ])
    }

    /// One overlay caption wrapper: name, a lone ":", then the text runs.
    static func overlayCaption(speaker: String, runs: [String]) -> FakeAXNode {
        FakeAXNode(role: "AXGroup", children: [.staticText(speaker), .staticText(":")] + runs.map(FakeAXNode.staticText))
    }

    /// An overlay event wrapper, such as the one shown when captions start.
    static let overlayEvent = FakeAXNode(role: "AXGroup", children: [.staticText("Captions have been turned on.")])

    /// The caption overlay shown over the huddle (Captions panel closed), in
    /// the huddle footer, as read live on 2026-12-02 at 18:31Z.
    static func overlay(_ wrappers: [FakeAXNode]) -> FakeAXNode {
        FakeAXNode(role: "AXGroup", children: [FakeAXNode(role: "AXGroup", children: wrappers)])
    }

    /// The huddle window: titled after the channel, with the gallery, the
    /// huddle toolbar's Leave Huddle, and (when captions are on) the transcript.
    static func huddleWindow(channel: String, transcript: FakeAXNode?, wrap: Int) -> FakeAXNode {
        let title = "\(channel) - Amazon - Slack"
        var content: [FakeAXNode] = [
            FakeAXNode(role: "AXToolbar", desc: "Child window toolbar", title: "Child window toolbar"),
            FakeAXNode(role: "AXGroup", desc: "Gallery", title: "Gallery", children: [
                FakeAXNode(role: "AXTable", children: [
                    FakeAXNode(role: "AXRow", children: [
                        FakeAXNode(role: "AXCell", children: [button("video is off, audio is on")])
                    ])
                ])
            ]),
        ]
        if let transcript { content.append(transcript) }
        content.append(FakeAXNode(role: "AXToolbar", desc: "Huddles actions", title: "Huddles actions", children: [
            button("Mute microphone"), button("Leave Huddle"),
        ]))
        return FakeAXNode(role: "AXWindow", title: title, children: [
            wrapped(FakeAXNode(role: "AXGroup", children: content), depth: wrap)
        ])
    }

    /// The main window, titled with the user's view. In a huddle it carries the
    /// bottom bar and the channel header's Leave huddle; outside one, neither.
    /// Its sidebar list holds a "Huddles" row and chat that mentions huddles.
    static func mainWindow(view: String, huddleChannel: String?, wrap: Int, chat: [String] = []) -> FakeAXNode {
        var content: [FakeAXNode] = [
            FakeAXNode(role: "AXOutline", children: [
                FakeAXNode(role: "AXRow", desc: "Huddles", title: "Huddles", children: [.staticText("Huddles")])
            ]),
            FakeAXNode(role: "AXList", title: "\(view) (channel)", children: chat.map(FakeAXNode.staticText) + [
                button("Leave huddle"),   // a chat message's own control: inside a list, never a signal
            ]),
            FakeAXNode(role: "AXToolbar", desc: "Control strip", title: "Control strip"),
        ]
        if let huddleChannel {
            content.append(FakeAXNode(role: "AXGroup", children: [
                .staticText("Huddle in "),
                .staticText(huddleChannel),
                FakeAXNode(role: "AXToolbar", desc: "Huddles actions", title: "Huddles actions", children: [
                    button("Bring huddle to front"), button("Leave Huddle"),
                ]),
            ]))
            content.append(FakeAXNode(role: "AXGroup", children: [button("Leave huddle")]))
        } else {
            content.append(button("Start huddle in \(view)"))
        }
        return FakeAXNode(role: "AXWindow", title: "\(view) - Amazon - Slack", children: [
            wrapped(FakeAXNode(role: "AXGroup", children: content), depth: wrap)
        ])
    }
}

// MARK: - Fixture: the 2026-12-02 live read

@Suite("Slack 4.53 huddle (live fixture)")
struct Slack453FixtureTests {
    static let channel = "guardrails-bedrock-content-swat"
    static let me = "Praveen Chamarthi"

    /// Snapshot 7 (07:30:14Z): four finished lines, captions panel open.
    static let root = FakeAXNode(children: [
        Slack453.huddleWindow(channel: channel, transcript: Slack453.transcript([
            Slack453.item(speaker: me, runs: ["Trying to test this because this is the only Way I can test Sina to be more robust and stuff."]),
            Slack453.item(speaker: me, runs: ["I don't know if this is enough. To Let Sti know."]),
            Slack453.item(speaker: me, runs: ["Capture this."]),
            Slack453.item(speaker: me, runs: ["Steno, it's not Steno. Steno, steno is the right way to pronounce it. You know makes Capturing easier."]),
        ]), wrap: 12),
        Slack453.mainWindow(view: "Slackbot (DM)", huddleChannel: channel, wrap: 11),
    ])

    @Test("The channel-titled huddle window is an active huddle")
    func detects() {
        let window = SlackMeetingSource.findHuddleWindow(Self.root)
        #expect(window?.title == "\(Self.channel) - Amazon - Slack")
    }

    @Test("The title comes from the bottom bar")
    func title() {
        #expect(SlackMeetingSource.readTitle(root: Self.root, huddleWindow: Self.root.children[0]) == "Huddle: \(Self.channel)")
    }

    @Test("All four lines read with the speaker")
    func captions() {
        let lines = SlackMeetingSource.readCaptions(huddleWindow: Self.root.children[0], slackRoot: Self.root)
        #expect(lines.map(\.speaker) == Array(repeating: Self.me, count: 4))
        #expect(lines.first?.text.hasPrefix("Trying to test this") == true)
        #expect(lines.last?.text.hasSuffix("makes Capturing easier.") == true)
    }

    @Test("Snapshot 3: a growing line's runs join with single spaces")
    func growingRuns() {
        let root = FakeAXNode(children: [
            Slack453.huddleWindow(channel: Self.channel, transcript: Slack453.transcript([
                Slack453.item(speaker: Self.me, runs: ["Trying to test this because this is the", " ", "only"]),
            ]), wrap: 12),
        ])
        let lines = SlackMeetingSource.readCaptions(huddleWindow: root.children[0], slackRoot: root)
        #expect(lines == [CapturedLine(speaker: Self.me, text: "Trying to test this because this is the only")])
    }

    @Test("Outside a huddle no Slack window is a huddle")
    func idle() {
        let root = FakeAXNode(children: [
            Slack453.mainWindow(view: "Activity", huddleChannel: nil, wrap: 11, chat: ["A huddle happened. ", " were in the huddle for "]),
        ])
        #expect(SlackMeetingSource.findHuddleWindow(root) == nil)
    }

    @Test("The 18:31Z overlay reads every caption with its speaker")
    func overlay() {
        let saba = "Saba Nasserzadeh"
        let root = FakeAXNode(children: [
            Slack453.huddleWindow(channel: saba, transcript: Slack453.overlay([
                Slack453.overlayCaption(speaker: saba, runs: ["I'm"]),
                Slack453.overlayCaption(speaker: Self.me, runs: ["work on you."]),
                Slack453.overlayCaption(speaker: saba, runs: ["already overwhelmed with."]),
                Slack453.overlayCaption(speaker: Self.me, runs: ["Doings."]),
                Slack453.overlayCaption(speaker: saba, runs: ["There are 5 new tools that I have to basically get accumulated this week,", " ", "so"]),
            ]), wrap: 15),
            Slack453.mainWindow(view: "Mohammad Shafiullah, Ryan Taylor, Saba Nasserzadeh (DM)", huddleChannel: nil, wrap: 11),
        ])
        let window = SlackMeetingSource.findHuddleWindow(root)
        #expect(window?.title == "\(saba) - Amazon - Slack")
        let lines = window.map { SlackMeetingSource.readCaptions(huddleWindow: $0, slackRoot: root) } ?? []
        #expect(lines.map(\.speaker) == [saba, Self.me, saba, Self.me, saba])
        #expect(lines.last?.text == "There are 5 new tools that I have to basically get accumulated this week, so")
    }
}

// MARK: - Properties

@Suite("Slack 4.53 huddle (properties)")
struct Slack453PropertyTests {
    static let seeds: [UInt64] = Array(1...300)
    static let words = ["so", "the", "budget", "Way", "I", "Q3", "plan", "is", "fine", "Bedrock", "OK", "we", "ship", "Friday", "it's"]
    static let names = ["Praveen Chamarthi", "Naseer Sayyad", "Saba Nasserzadeh", "JP Ruiz (AWS)", "Keith Rice"]
    static let channels = ["guardrails-bedrock-content-swat", "strat-si-capacity", "Saba Nasserzadeh", "team"]
    static let views = ["Slackbot (DM)", "Activity", "general (Channel)", "Huddles - Team"]

    static func sentence(_ rng: inout SplitMix64, words count: ClosedRange<Int> = 3...14) -> [String] {
        (0..<Int.random(in: count, using: &rng)).map { _ in words.randomElement(using: &rng)! }
    }

    /// A random Slack app root. `inHuddle` decides whether any window holds a
    /// leave control; the huddle may be popped out or docked in the main window.
    static func tree(_ rng: inout SplitMix64, inHuddle: Bool) -> (root: FakeAXNode, channel: String, lines: [CapturedLine]) {
        let channel = channels.randomElement(using: &rng)!
        let view = views.randomElement(using: &rng)!
        let lines = (0..<Int.random(in: 0...5, using: &rng)).map { _ in
            CapturedLine(speaker: names.randomElement(using: &rng)!, text: sentence(&rng).joined(separator: " "))
        }
        let items = lines.map { Slack453.item(speaker: $0.speaker, runs: [$0.text]) }
        var windows: [FakeAXNode] = []
        if inHuddle {
            let popped = Bool.random(using: &rng)
            if popped {
                windows.append(Slack453.huddleWindow(channel: channel, transcript: Slack453.transcript(items), wrap: Int.random(in: 0...12, using: &rng)))
                windows.append(Slack453.mainWindow(view: view, huddleChannel: channel, wrap: Int.random(in: 0...11, using: &rng)))
            } else {
                var main = Slack453.mainWindow(view: view, huddleChannel: channel, wrap: Int.random(in: 0...11, using: &rng))
                main.kids.append(Slack453.transcript(items))
                windows.append(main)
            }
        } else {
            let chat = (0..<Int.random(in: 0...3, using: &rng)).map { _ in
                "\(names.randomElement(using: &rng)!): \(sentence(&rng).joined(separator: " "))"
            }
            windows.append(Slack453.mainWindow(view: view, huddleChannel: nil, wrap: Int.random(in: 0...11, using: &rng), chat: chat))
        }
        windows.shuffle(using: &rng)
        return (FakeAXNode(children: windows), channel, lines)
    }

    @Test("A huddle is found exactly when a window holds a leave control")
    func detection() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let inHuddle = Bool.random(using: &rng)
            let (root, _, _) = Self.tree(&rng, inHuddle: inHuddle)
            #expect((SlackMeetingSource.findHuddleWindow(root) != nil) == inHuddle, "seed \(seed)")
        }
    }

    @Test("A huddle's title is Huddle: <channel> whichever window is first")
    func title() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let (root, channel, _) = Self.tree(&rng, inHuddle: true)
            guard let window = SlackMeetingSource.findHuddleWindow(root) else {
                Issue.record("seed \(seed): no huddle"); continue
            }
            #expect(SlackMeetingSource.readTitle(root: root, huddleWindow: window) == "Huddle: \(channel)", "seed \(seed)")
        }
    }

    @Test("Every transcript item reads back as its speaker and text, in order")
    func captions() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let (root, _, lines) = Self.tree(&rng, inHuddle: true)
            guard let window = SlackMeetingSource.findHuddleWindow(root) else {
                Issue.record("seed \(seed): no huddle"); continue
            }
            #expect(SlackMeetingSource.readCaptions(huddleWindow: window, slackRoot: root) == lines, "seed \(seed)")
        }
    }

    @Test("A caption growing by runs accumulates to one single-spaced line per utterance")
    func growth() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            // Utterances by alternating speakers; each grows a few words per poll.
            // While growing, Slack shows [older, " ", newer]; once done, one run.
            var speaker = Self.names.randomElement(using: &rng)!
            let utterances: [(String, [String])] = (0..<Int.random(in: 1...4, using: &rng)).map { _ in
                speaker = Self.names.filter { $0 != speaker }.randomElement(using: &rng)!
                return (speaker, Self.sentence(&rng, words: 2...16))
            }
            var acc = TranscriptAccumulator()
            var done: [FakeAXNode] = []
            for (who, words) in utterances {
                var shown = 1
                while shown < words.count {
                    let next = min(words.count, shown + Int.random(in: 1...3, using: &rng))
                    let live = Slack453.item(speaker: who, runs: [
                        words[..<shown].joined(separator: " "), " ", words[shown..<next].joined(separator: " "),
                    ])
                    let root = FakeAXNode(children: [Slack453.huddleWindow(channel: "team", transcript: Slack453.transcript(done + [live]), wrap: 6)])
                    acc.ingest(visible: SlackMeetingSource.readCaptions(huddleWindow: root.children[0], slackRoot: root))
                    shown = next
                }
                done.append(Slack453.item(speaker: who, runs: [words.joined(separator: " ")]))
                let root = FakeAXNode(children: [Slack453.huddleWindow(channel: "team", transcript: Slack453.transcript(done), wrap: 6)])
                acc.ingest(visible: SlackMeetingSource.readCaptions(huddleWindow: root.children[0], slackRoot: root))
            }
            let expected = utterances.map { CapturedLine(speaker: $0.0, text: $0.1.joined(separator: " ")) }
            #expect(acc.lines.map { CapturedLine(speaker: $0.speaker, text: $0.text) } == expected, "seed \(seed)")
        }
    }

    @Test("Combined Speaker: text chat in a channel-titled window is never read as captions")
    func noChatAsCaptions() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let channel = Self.channels.randomElement(using: &rng)!
            let chat = (1...Int.random(in: 1...4, using: &rng)).map { _ in
                "\(Self.names.randomElement(using: &rng)!): \(Self.sentence(&rng).joined(separator: " "))"
            }
            // A docked huddle, captions off: the main window holds chat of the
            // combined shape outside any list.
            var main = Slack453.mainWindow(view: "\(channel) (Channel)", huddleChannel: channel, wrap: Int.random(in: 0...8, using: &rng))
            main.kids.append(FakeAXNode(role: "AXGroup", children: chat.map(FakeAXNode.staticText)))
            let root = FakeAXNode(children: [main])
            guard let window = SlackMeetingSource.findHuddleWindow(root) else {
                Issue.record("seed \(seed): no huddle"); continue
            }
            #expect(SlackMeetingSource.readCaptions(huddleWindow: window, slackRoot: root).isEmpty, "seed \(seed)")
        }
    }

    /// The reader used to write the Slack diagnostic itself, so every test of an
    /// empty huddle overwrote the user's real ~/.steno/logs file (the 2026-11-22
    /// "diagnostic" was test fixture output). Only the live poll may write it.
    @Test("Reading captions never writes the diagnostic file")
    func readerWritesNothing() throws {
        let url = SlackCaptureDiagnostics.logURL()
        let stamp = { (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date }
        let before = stamp()
        // A write is throttled to once a minute by the file's own age; age it so a
        // regression's first write cannot hide behind the throttle.
        if before.map({ Date().timeIntervalSince($0) < SlackCaptureDiagnostics.throttleSeconds }) == true {
            return  // written in the last minute (a live poll): the check would be blind
        }
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let channel = Self.channels.randomElement(using: &rng)!
            let root = FakeAXNode(children: [
                Slack453.huddleWindow(channel: channel, transcript: Bool.random(using: &rng) ? Slack453.transcript([]) : nil, wrap: Int.random(in: 0...12, using: &rng)),
                Slack453.mainWindow(view: Self.views.randomElement(using: &rng)!, huddleChannel: channel, wrap: 4),
            ])
            let window = try #require(SlackMeetingSource.findHuddleWindow(root), "seed \(seed)")
            #expect(SlackMeetingSource.readCaptions(huddleWindow: window, slackRoot: root).isEmpty, "seed \(seed)")
        }
        #expect(stamp() == before)
    }

    @Test("Every overlay caption reads back in order, events skipped, whichever window is first")
    func overlayCaptions() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let channel = Self.channels.randomElement(using: &rng)!
            var expected: [CapturedLine] = []
            var wrappers: [FakeAXNode] = Bool.random(using: &rng) ? [Slack453.overlayEvent] : []
            for _ in 0..<Int.random(in: 1...5, using: &rng) {
                let who = Self.names.randomElement(using: &rng)!
                let words = Self.sentence(&rng)
                let cut = Int.random(in: 0..<words.count, using: &rng)
                // A growing caption shows [older, " ", newer]; a finished one, one run.
                // A growing caption shows [older, " ", newer] (live reads: no
                // trailing space on the older run); a finished one, one run.
                let runs = cut == 0 ? [words.joined(separator: " ")]
                    : [words[..<cut].joined(separator: " "), " ", words[cut...].joined(separator: " ")]
                wrappers.append(Slack453.overlayCaption(speaker: who, runs: runs))
                expected.append(CapturedLine(speaker: who, text: words.joined(separator: " ")))
            }
            var windows = [
                Slack453.huddleWindow(channel: channel, transcript: Slack453.overlay(wrappers), wrap: Int.random(in: 0...15, using: &rng)),
                Slack453.mainWindow(view: Self.views.randomElement(using: &rng)!, huddleChannel: channel, wrap: Int.random(in: 0...11, using: &rng)),
            ]
            windows.shuffle(using: &rng)
            let root = FakeAXNode(children: windows)
            guard let window = SlackMeetingSource.findHuddleWindow(root) else {
                Issue.record("seed \(seed): no huddle"); continue
            }
            #expect(SlackMeetingSource.readCaptions(huddleWindow: window, slackRoot: root) == expected, "seed \(seed)")
        }
    }

    @Test("Overlay-shaped chat inside a list is never read as captions")
    func overlayShapeInList() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let channel = Self.channels.randomElement(using: &rng)!
            let fakes = (1...Int.random(in: 1...4, using: &rng)).map { _ in
                Slack453.overlayCaption(speaker: Self.names.randomElement(using: &rng)!, runs: [Self.sentence(&rng).joined(separator: " ")])
            }
            var main = Slack453.mainWindow(view: "\(channel) (Channel)", huddleChannel: channel, wrap: Int.random(in: 0...8, using: &rng))
            main.kids.append(FakeAXNode(role: "AXList", children: [FakeAXNode(role: "AXGroup", children: fakes)]))
            let root = FakeAXNode(children: [main])
            guard let window = SlackMeetingSource.findHuddleWindow(root) else {
                Issue.record("seed \(seed): no huddle"); continue
            }
            #expect(SlackMeetingSource.readCaptions(huddleWindow: window, slackRoot: root).isEmpty, "seed \(seed)")
        }
    }
}
