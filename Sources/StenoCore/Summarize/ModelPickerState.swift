import Foundation

/// The model picker's rules, lifted out of the Settings view so they can be
/// tested without a UI harness.
///
/// The picker offers the provider's listed models plus a "Custom..." entry that
/// reveals a free-text field. Three rules govern it, and each is a decision the
/// view used to make inline:
///
/// - Choosing Custom is sticky: the field stays revealed until the user picks a
///   listed model, so a half-typed identifier is not discarded by a redraw.
/// - An active model that is not in the list reads as custom, so a model
///   configured elsewhere (or carried over from a provider switch) is shown in
///   the field rather than silently mismatching the picker.
/// - Selecting a listed model commits it immediately; selecting Custom commits
///   nothing, because the user has not typed an identifier yet.
struct ModelPickerState: Equatable {
    /// The tag the picker uses for the free-text entry, distinct from any model
    /// identifier.
    static let customTag = "custom"

    /// The models offered for the active provider.
    var options: [ModelOption]
    /// The model the settings currently hold.
    var activeModel: String
    /// Whether the user explicitly chose Custom.
    var userChoseCustom: Bool

    init(options: [ModelOption] = [], activeModel: String = "", userChoseCustom: Bool = false) {
        self.options = options
        self.activeModel = activeModel
        self.userChoseCustom = userChoseCustom
    }

    /// Whether the free-text model field is shown: the user picked Custom, or the
    /// active model is not one of the listed options.
    var showsCustomField: Bool {
        userChoseCustom || !options.contains { $0.id == activeModel }
    }

    /// The tag the picker should show as selected.
    var selectionTag: String {
        showsCustomField ? Self.customTag : activeModel
    }

    /// What selecting `tag` in the picker should do.
    enum Selection: Equatable {
        /// Reveal the free-text field without changing the model.
        case revealCustomField
        /// Commit this model identifier.
        case commit(String)
    }

    /// Resolve a picker selection into an action, without performing it, so the
    /// mapping is testable and the view only carries it out.
    static func selection(for tag: String) -> Selection {
        tag == customTag ? .revealCustomField : .commit(tag)
    }
}
