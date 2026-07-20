import Foundation
import Testing
@testable import StenoCore

@Suite("Note opener resolution")
struct NoteOpenerTests {

    private let note = URL(fileURLWithPath: "/notes/2026-07-20 Standup.md")
    private let app = URL(fileURLWithPath: "/Applications/TextEdit.app")

    @Test("a missing note file resolves to none")
    func missingNoteIsNone() {
        let action = NoteOpener.resolve(
            note: note,
            editorAppPath: app.path,
            fileExists: { _ in false },
            appExists: { _ in true }
        )
        #expect(action == .none)
    }

    @Test("a configured app that exists resolves to openWith")
    func configuredAppOpensWith() {
        let action = NoteOpener.resolve(
            note: note,
            editorAppPath: app.path,
            fileExists: { _ in true },
            appExists: { $0 == app }
        )
        #expect(action == .openWith(app: app, file: note))
    }

    @Test("a configured app that no longer exists falls back to default")
    func missingAppFallsBackToDefault() {
        let action = NoteOpener.resolve(
            note: note,
            editorAppPath: app.path,
            fileExists: { _ in true },
            appExists: { _ in false }
        )
        #expect(action == .openDefault(file: note))
    }

    @Test("no configured app resolves to default")
    func noAppResolvesToDefault() {
        let action = NoteOpener.resolve(
            note: note,
            editorAppPath: nil,
            fileExists: { _ in true },
            appExists: { _ in true }
        )
        #expect(action == .openDefault(file: note))
    }

    @Test("a blank configured app resolves to default without probing")
    func blankAppResolvesToDefault() {
        var probed = false
        let action = NoteOpener.resolve(
            note: note,
            editorAppPath: "   ",
            fileExists: { _ in true },
            appExists: { _ in probed = true; return true }
        )
        #expect(action == .openDefault(file: note))
        #expect(probed == false)
    }

    @Test("appDisplayName strips the path and app extension")
    func appDisplayNameStrips() {
        #expect(NoteOpener.appDisplayName(forPath: "/Applications/TextEdit.app") == "TextEdit")
        #expect(NoteOpener.appDisplayName(forPath: "/Applications/Visual Studio Code.app") == "Visual Studio Code")
    }
}
