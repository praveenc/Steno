import Foundation
import Observation

/// The steps of the guided first-run setup, in order.
enum OnboardingStep: Int, CaseIterable, Identifiable, Sendable {
    case welcome
    case accessibility
    case summaries
    case vault
    case done

    var id: Int { rawValue }
}

/// Backs the guided first-run setup flow. Owns only the current step and the
/// persisted completion marker; the provider, key, and capture settings stay in
/// their own models so there is one source of truth for each. Kept separate from
/// the view so navigation and completion are unit testable with a temporary
/// settings file.
@MainActor
@Observable
final class OnboardingModel {
    /// The current step in the flow.
    private(set) var step: OnboardingStep = .welcome

    /// Whether the setup sheet is showing. Drives the sheet presentation, and
    /// starts true when setup has not been completed, so a fresh install is
    /// guided on first launch.
    var isPresented: Bool

    private(set) var state: OnboardingState
    private let settingsURL: URL?

    init(settingsURL: URL? = try? OnboardingState.defaultURL()) {
        self.settingsURL = settingsURL
        let loaded: OnboardingState
        if let url = settingsURL {
            loaded = OnboardingState.load(from: url)
        } else {
            loaded = .defaults
        }
        self.state = loaded
        self.isPresented = !loaded.setupCompleted
    }

    /// Whether the guided setup still needs to run (it has not been completed).
    var isSetupNeeded: Bool { !state.setupCompleted }

    /// Move to the next step, stopping at the last one.
    func advance() {
        guard let next = OnboardingStep(rawValue: step.rawValue + 1) else { return }
        step = next
    }

    /// Move to the previous step, stopping at the first one.
    func back() {
        guard let prev = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        step = prev
    }

    /// Finish setup: mark it complete, persist, and dismiss the flow.
    func finish() {
        state.setupCompleted = true
        persist()
        isPresented = false
    }

    /// Re-present the flow from the first step without clearing the completion
    /// marker or any provider or capture settings. Used by the Run setup again
    /// control in Settings, so a reinstall that dropped the Accessibility grant
    /// can be walked again.
    func presentAgain() {
        step = .welcome
        isPresented = true
    }

    private func persist() {
        guard let url = settingsURL else { return }
        try? state.save(to: url)
    }
}
