import Foundation
import Testing
@testable import StenoCore

@Suite("Storage location")
struct StenoPathsTests {
    @Test("Base directory is the .steno folder in the user's home")
    func baseIsHomeDotSteno() {
        let base = StenoPaths.baseDirectory()
        #expect(base.lastPathComponent == ".steno")
        #expect(
            base.deletingLastPathComponent().path
                == FileManager.default.homeDirectoryForCurrentUser.path
        )
    }

    @Test("Every default data path resolves under the .steno base directory")
    func resolversUnderBase() throws {
        let base = StenoPaths.baseDirectory().path
        #expect(try TranscriptStore.defaultDirectory().path.hasPrefix(base))
        #expect(try SummaryStore.defaultDirectory().path.hasPrefix(base))
        #expect(try SummarizationSettings.defaultURL().path.hasPrefix(base))
        #expect(try CaptureSettings.defaultURL().path.hasPrefix(base))
        #expect(try OnboardingState.defaultURL().path.hasPrefix(base))
    }

    @Test("Defaults keep their expected file and folder names")
    func expectedLeafNames() throws {
        #expect(try TranscriptStore.defaultDirectory().lastPathComponent == "transcripts")
        #expect(try SummaryStore.defaultDirectory().lastPathComponent == "summaries")
        #expect(try SummarizationSettings.defaultURL().lastPathComponent == "summarization-settings.json")
        #expect(try CaptureSettings.defaultURL().lastPathComponent == "capture-settings.json")
        #expect(try OnboardingState.defaultURL().lastPathComponent == "onboarding.json")
    }
}
