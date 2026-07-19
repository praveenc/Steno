import Foundation

/// The structured result of summarizing a meeting transcript.
///
/// Providers return this shape as strict JSON; Steno renders it to Markdown
/// deterministically, so the on-disk format is owned by Steno rather than by
/// the model. Optional sections are omitted from the rendered Markdown when
/// they carry no items.
///
/// Decoding is lenient: a model that omits a section still decodes, with that
/// section defaulting to empty. This avoids turning a slightly incomplete
/// response into a hard decode failure.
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

    init(
        title: String,
        overview: String,
        participants: [String] = [],
        keyPoints: [String] = [],
        decisions: [String] = [],
        actionItems: [ActionItem] = [],
        followUps: [String] = [],
        topics: [String]? = nil
    ) {
        self.title = title
        self.overview = overview
        self.participants = participants
        self.keyPoints = keyPoints
        self.decisions = decisions
        self.actionItems = actionItems
        self.followUps = followUps
        self.topics = topics
    }

    enum CodingKeys: String, CodingKey {
        case title, overview, participants, keyPoints, decisions, actionItems, followUps, topics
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
    }
}
