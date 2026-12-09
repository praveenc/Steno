/// The permission guidance each surface shows. Only an ad-hoc signed build
/// loses its grants on a rebuild (see `SigningIdentity`), so only that build is
/// told to remove Steno with the minus button and add it again.
enum PermissionText {
    static let accessibilityPane = "System Settings > Privacy & Security > Accessibility"
    private static let readd = "If it is already on, this rebuilt app needs a fresh grant: remove Steno with the minus button, then add it again."

    /// The Notes banner shown while Accessibility access is missing.
    static func notesBanner(adHoc: Bool) -> String {
        let base = "Turn on Steno in \(accessibilityPane)."
        return adHoc ? "\(base) \(readd)" : base
    }

    /// The onboarding Accessibility step before access is granted.
    static func onboardingNotGranted(adHoc: Bool) -> String {
        let base = "Grant Access opens the list. Turn on Steno in \(accessibilityPane)."
        let end = "Steno starts watching as soon as access is on."
        return adHoc ? "\(base) \(readd) \(end)" : "\(base) \(end)"
    }

    /// The Capture section footer in Settings.
    /// Shown under "Not granted". macOS answers for the running app only and
    /// keys the grant on the signature, so a grant made while Steno runs, or one
    /// left from an earlier build, still reads as not granted.
    static let screenRecordingStaleHint = "Already on in System Settings? Quit and reopen Steno. If it still shows here, remove Steno from the list and add it again."

    static func captureFooter(adHoc: Bool) -> String {
        let base = "Watching from launch means an active meeting is never missed. Steno reads captions, so turn them on in each meeting; if a meeting has none, the status says so. The wait keeps a quick reconnect in one transcript. WebEx captions are read from the meeting window, which needs Screen Recording"
        return adHoc ? "\(base); rebuilding this ad-hoc signed Steno drops it." : "\(base)."
    }
}
