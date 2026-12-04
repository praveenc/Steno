import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: with No summary on, clicking the Meetings figure did nothing and
// choosing All Meetings in the sidebar kept the filter, so the small x in the
// No summary tile was the only way back (reproduced through Accessibility in
// the installed app). Meetings and No summary are now one choice of list; any
// sidebar choice shows all meetings.
@MainActor
@Suite("Meetings and No summary scope (properties)")
struct ListScopePropertyTests {
    enum Action: CaseIterable { case meetings, noSummary, sidebar }

    @Test("The last choice wins: Meetings or a sidebar item shows all, No summary narrows")
    func lastChoiceWins() {
        for seed in UInt64(1)...500 {
            var rng = SplitMix64(seed: seed)
            let model = NotesBrowserModel(transcriptsDirectory: URL(fileURLWithPath: "/nonexistent"), coordinator: isolatedCoordinator())
            var expected = NotesBrowserModel.ListScope.all
            for _ in 0..<Int.random(in: 1...12, using: &rng) {
                switch Action.allCases.randomElement(using: &rng)! {
                case .meetings: model.listScope = .all; expected = .all
                case .noSummary: model.listScope = .noSummary; expected = .noSummary
                case .sidebar: model.libraryWindowChanged(); expected = .all
                }
                #expect(model.listScope == expected, "seed \(seed)")
            }
        }
    }

    @Test("Each scope lists exactly its meetings; the figures do not move")
    func scopeFilters() {
        let now = Date()
        for seed in UInt64(1)...200 {
            var rng = SplitMix64(seed: seed)
            let entries = (0..<Int.random(in: 0...20, using: &rng)).map { i in
                NoteEntry(
                    transcriptURL: URL(fileURLWithPath: "/t/\(i).txt"),
                    title: "Meeting \(i)", platform: "Zoom",
                    date: now.addingTimeInterval(-Double(Int.random(in: 0...(60 * 86_400), using: &rng))),
                    hasSummary: Bool.random(using: &rng)
                )
            }
            let sections = [NoteSection(id: now, title: "W", subtitle: "", entries: entries)]
            let all = NotesBrowserModel.ListScope.all.apply(to: sections).flatMap { $0.entries }
            let none = NotesBrowserModel.ListScope.noSummary.apply(to: sections).flatMap { $0.entries }
            #expect(all.count == entries.count, "seed \(seed)")
            #expect(none.map(\.id) == entries.filter { !$0.hasSummary }.map(\.id), "seed \(seed)")
            #expect(NotesBrowserModel.stats(for: entries).unsummarized == none.count, "seed \(seed)")
        }
    }
}
