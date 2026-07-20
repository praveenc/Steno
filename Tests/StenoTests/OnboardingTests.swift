import Foundation
import Testing
@testable import StenoCore

/// A unique temp file URL for onboarding state, inside its own directory.
private func onboardingTempURL() -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("StenoOnboardingTests-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("onboarding.json")
}

@Suite("Onboarding state")
struct OnboardingStateTests {
    @Test("Defaults to setup not completed")
    func defaults() {
        #expect(OnboardingState.defaults.setupCompleted == false)
    }

    @Test("Round trips through save and load")
    func roundTrip() throws {
        let url = onboardingTempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let saved = OnboardingState(setupCompleted: true)
        try saved.save(to: url)
        #expect(OnboardingState.load(from: url) == saved)
    }

    @Test("A missing file loads defaults")
    func missingFile() {
        #expect(OnboardingState.load(from: onboardingTempURL()) == .defaults)
    }
}

@MainActor
@Suite("Onboarding model")
struct OnboardingModelTests {
    @Test("A fresh install needs setup and presents the flow")
    func freshNeedsSetup() {
        let model = OnboardingModel(settingsURL: onboardingTempURL())
        #expect(model.isSetupNeeded == true)
        #expect(model.isPresented == true)
        #expect(model.step == .welcome)
    }

    @Test("A completed marker skips setup")
    func completedSkips() throws {
        let url = onboardingTempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try OnboardingState(setupCompleted: true).save(to: url)
        let model = OnboardingModel(settingsURL: url)
        #expect(model.isSetupNeeded == false)
        #expect(model.isPresented == false)
    }

    @Test("Advance walks the steps and stops at the last")
    func advanceWalks() {
        let model = OnboardingModel(settingsURL: onboardingTempURL())
        #expect(model.step == .welcome)
        model.advance(); #expect(model.step == .accessibility)
        model.advance(); #expect(model.step == .summaries)
        model.advance(); #expect(model.step == .vault)
        model.advance(); #expect(model.step == .done)
        model.advance(); #expect(model.step == .done)
    }

    @Test("Steps run welcome, accessibility, summaries, vault, done")
    func stepOrder() {
        #expect(OnboardingStep.allCases.count == 5)
        #expect(OnboardingStep.allCases == [.welcome, .accessibility, .summaries, .vault, .done])
        // The vault step sits between summaries and done.
        #expect(OnboardingStep.summaries.rawValue == OnboardingStep.vault.rawValue - 1)
        #expect(OnboardingStep.done.rawValue == OnboardingStep.vault.rawValue + 1)
    }

    @Test("Back walks the steps and stops at the first")
    func backWalks() {
        let model = OnboardingModel(settingsURL: onboardingTempURL())
        model.advance(); model.advance()
        model.back(); #expect(model.step == .accessibility)
        model.back(); #expect(model.step == .welcome)
        model.back(); #expect(model.step == .welcome)
    }

    @Test("Finishing marks setup complete and persists across reload")
    func finishPersists() {
        let url = onboardingTempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let model = OnboardingModel(settingsURL: url)
        model.finish()
        #expect(model.isPresented == false)
        #expect(model.isSetupNeeded == false)
        let reloaded = OnboardingModel(settingsURL: url)
        #expect(reloaded.isSetupNeeded == false)
        #expect(reloaded.isPresented == false)
    }

    @Test("Present again reopens from the first step without clearing completion")
    func presentAgainKeepsCompletion() {
        let url = onboardingTempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let model = OnboardingModel(settingsURL: url)
        model.finish()
        #expect(model.isPresented == false)

        model.presentAgain()
        #expect(model.isPresented == true)
        #expect(model.step == .welcome)
        let reloaded = OnboardingModel(settingsURL: url)
        #expect(reloaded.isSetupNeeded == false)
    }
}

@MainActor
@Suite("Onboarding shell wiring")
struct OnboardingShellTests {
    private func makeAppModel(
        trusted: Bool,
        onboardingURL: URL,
        summarization: SummarizationSettingsModel
    ) -> (AppModel, ToggleAuthorizer) {
        let auth = ToggleAuthorizer(trusted: trusted)
        let engine = CaptureEngine(
            source: NullMeetingSource(),
            store: TranscriptStore(directory: summTempDir()),
            authorizer: auth
        )
        let model = AppModel(
            engine: engine,
            summarizer: .makeDefault(),
            capture: CaptureSettingsModel(settingsURL: nil),
            summarization: summarization,
            onboarding: OnboardingModel(settingsURL: onboardingURL)
        )
        return (model, auth)
    }

    @Test("Run setup again re-presents the flow and resumes after a late grant")
    func runSetupAgainRepresentsAndResumes() {
        let url = onboardingTempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let summarization = SummarizationSettingsModel(
            settingsURL: summTempDir().appendingPathComponent("summarization-settings.json"),
            secrets: FakeSecrets(),
            environment: [:]
        )
        let (model, auth) = makeAppModel(trusted: false, onboardingURL: url, summarization: summarization)
        model.onboarding.finish()
        #expect(model.onboarding.isPresented == false)

        auth.trusted = true
        model.runSetupAgain()
        defer { model.engine.stopPolling() }
        #expect(model.onboarding.isPresented == true)
        #expect(model.onboarding.step == .welcome)
        #expect(model.engine.isPolling == true)
    }

    @Test("Saving a key during setup stores it in the Keychain, not the settings file")
    func setupKeySaveGoesToKeychain() throws {
        let summURL = summTempDir().appendingPathComponent("summarization-settings.json")
        let secrets = FakeSecrets()
        let summarization = SummarizationSettingsModel(
            settingsURL: summURL,
            secrets: secrets,
            environment: [:]
        )
        let onboardingURL = onboardingTempURL()
        defer { try? FileManager.default.removeItem(at: onboardingURL.deletingLastPathComponent()) }
        let (model, _) = makeAppModel(trusted: true, onboardingURL: onboardingURL, summarization: summarization)
        defer { model.engine.stopPolling() }

        model.summarization.saveKey("setup-entered-token")

        #expect(secrets.value(service: ProviderKeyStore.service, account: ProviderKeyStore.account) == "setup-entered-token")
        let raw = try String(contentsOf: summURL, encoding: .utf8)
        #expect(!raw.contains("setup-entered-token"))
    }
}
