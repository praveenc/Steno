import Testing
@testable import StenoCore

@Suite("App shell")
struct AppShellTests {
    @Test("Exactly three surfaces, in the defined order")
    func surfaceSet() {
        #expect(Surface.allCases == [.record, .notes, .settings])
    }

    @Test("Every surface exposes a non-empty title")
    func titlesNonEmpty() {
        for surface in Surface.allCases {
            #expect(!surface.title.isEmpty)
        }
    }
}
