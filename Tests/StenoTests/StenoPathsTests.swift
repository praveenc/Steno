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
    func resolversUnderBase() {
        let base = StenoPaths.baseDirectory().path
        #expect(TranscriptStore.defaultDirectory().path.hasPrefix(base))
        #expect(SummaryStore.defaultDirectory().path.hasPrefix(base))
        #expect(SummarizationSettings.defaultURL().path.hasPrefix(base))
        #expect(CaptureSettings.defaultURL().path.hasPrefix(base))
        #expect(OnboardingState.defaultURL().path.hasPrefix(base))
    }

    @Test("Defaults keep their expected file and folder names")
    func expectedLeafNames() {
        #expect(TranscriptStore.defaultDirectory().lastPathComponent == "transcripts")
        #expect(SummaryStore.defaultDirectory().lastPathComponent == "summaries")
        #expect(SummarizationSettings.defaultURL().lastPathComponent == "summarization-settings.json")
        #expect(CaptureSettings.defaultURL().lastPathComponent == "capture-settings.json")
        #expect(OnboardingState.defaultURL().lastPathComponent == "onboarding.json")
    }
}
