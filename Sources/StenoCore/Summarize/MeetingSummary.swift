import Foundation

/// The structured result of summarizing a meeting transcript.
///
/// Providers now return a rich, free-form Markdown note in `body`, with `title`
/// and `participants` pulled out for the note filename and the YAML frontmatter.
/// The bullet fields (`overview`, `keyPoints`, ...) are the legacy structured
/// shape: still decoded when a model returns JSON, and still rendered
/// deterministically when `body` is empty, so older providers and tests keep
/// working.
///
/// Decoding is lenient: a model that omits a field still decodes, with that
/// field defaulting to empty. This avoids turning a slightly incomplete response
/// into a hard decode failure.
struct MeetingSummary: Codable, Equatable, Sendable {
    /// One action item, with an optional owner.
    struct ActionItem: Codable, Equatable, Sendable {
        var owner: String?
        var task: String

        init(owner: String? = nil, task: String) {
            self.owner = owner
            self.task = task
        }
    }

    var title: String
    var overview: String
    var participants: [String]
    var keyPoints: [String]
    var decisions: [String]
    var actionItems: [ActionItem]
    var followUps: [String]
    /// Optional: some meetings warrant a topic list, most do not.
    var topics: [String]?
    /// The full, free-form Markdown note when a provider writes prose directly.
    /// Empty for the legacy JSON shape, which is rendered from the fields above.
    var body: String
    /// The output limit the provider hit when the model stopped at it, so the
    /// note is cut off; nil otherwise. Not part of the model's JSON.
    var cutOffAtTokens: Int?

    init(
        title: String,
        overview: String = "",
        participants: [String] = [],
        keyPoints: [String] = [],
        decisions: [String] = [],
        actionItems: [ActionItem] = [],
        followUps: [String] = [],
        topics: [String]? = nil,
        body: String = ""
    ) {
        self.title = title
        self.overview = overview
        self.participants = participants
        self.keyPoints = keyPoints
        self.decisions = decisions
        self.actionItems = actionItems
        self.followUps = followUps
        self.topics = topics
        self.body = body
    }

    enum CodingKeys: String, CodingKey {
        case title, overview, participants, keyPoints, decisions, actionItems, followUps, topics, body
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        overview = (try? c.decode(String.self, forKey: .overview)) ?? ""
        participants = (try? c.decode([String].self, forKey: .participants)) ?? []
        keyPoints = (try? c.decode([String].self, forKey: .keyPoints)) ?? []
        decisions = (try? c.decode([String].self, forKey: .decisions)) ?? []
        actionItems = (try? c.decode([ActionItem].self, forKey: .actionItems)) ?? []
        followUps = (try? c.decode([String].self, forKey: .followUps)) ?? []
        topics = try? c.decode([String].self, forKey: .topics)
        body = (try? c.decode(String.self, forKey: .body)) ?? ""
        cutOffAtTokens = nil
    }
}

extension MeetingSummary {
    /// Whether this value carries any summary content. A stray brace span inside
    /// a Markdown note can decode to an all-empty value; that is not a real JSON
    /// summary and should fall through to Markdown handling.
    var isNonTrivial: Bool {
        !title.isEmpty
            || !overview.isEmpty
            || !participants.isEmpty
            || !keyPoints.isEmpty
            || !decisions.isEmpty
            || !actionItems.isEmpty
            || !followUps.isEmpty
            || (topics?.isEmpty == false)
            || !body.isEmpty
    }

    /// Build a summary from a free-form Markdown note. The whole note becomes the
    /// `body`; the first H1 seeds the `title`; a `## Participants` (or
    /// `## Attendees`) bullet list seeds `participants` for the frontmatter.
    /// Everything else stays empty, since the body carries the full content.
    static func fromMarkdown(_ text: String) -> MeetingSummary {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return MeetingSummary(
            title: firstH1(in: trimmed) ?? "",
            participants: participants(in: trimmed),
            body: trimmed
        )
    }

    /// The text of the first level-one Markdown heading, or nil when there is none.
    private static func firstH1(in text: String) -> String? {
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            // Tolerate a heading a model wrapped in a blockquote ("> # Title").
            let line = TitleHygiene.stripBlockquoteMarker(
                String(rawLine).trimmingCharacters(in: .whitespaces)
            )
            guard line.hasPrefix("# ") else { continue }
            let title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            return title.isEmpty ? nil : title
        }
        return nil
    }

    /// The names listed under a `## Participants` or `## Attendees` heading, with
    /// wikilink brackets, bold markers, trailing role parentheticals, and person
    /// tags stripped. Collection stops at the next heading or the first non-list
    /// line, so only the participants list is read.
    private static func participants(in text: String) -> [String] {
        let lines = text.components(separatedBy: "\n")
        var collecting = false
        var out: [String] = []
        for rawLine in lines {
            let line = TitleHygiene.stripBlockquoteMarker(
                rawLine.trimmingCharacters(in: .whitespaces)
            )
            if line.hasPrefix("## ") {
                if collecting { break }
                let heading = String(line.dropFirst(3))
                    .trimmingCharacters(in: .whitespaces)
                    .lowercased()
                collecting = (heading == "participants" || heading == "attendees")
                continue
            }
            guard collecting else { continue }
            if line.isEmpty { continue }
            guard line.hasPrefix("- ") || line.hasPrefix("* ") else { break }
            if let name = cleanParticipant(String(line.dropFirst(2))) {
                out.append(name)
            }
        }
        return out
    }

    /// Reduce one participant bullet to a bare name: drop wikilink brackets and
    /// bold markers, then cut a trailing role parenthetical or `#tag`.
    private static func cleanParticipant(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        s = s.replacingOccurrences(of: "[[", with: "")
        s = s.replacingOccurrences(of: "]]", with: "")
        s = s.replacingOccurrences(of: "**", with: "")
        if let paren = s.firstIndex(of: "(") { s = String(s[..<paren]) }
        if let hash = s.firstIndex(of: "#") { s = String(s[..<hash]) }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: " :"))
        return s.isEmpty ? nil : s
    }
}
