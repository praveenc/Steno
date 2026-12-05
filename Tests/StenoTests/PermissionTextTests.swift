import Testing
@testable import StenoCore

// 2026-12-04: every permission text told the user that a rebuild drops the
// grant and to remove Steno with the minus button and add it again. That holds
// only for an ad-hoc signed build; the stable "Steno Local Signing" certificate
// keeps the Accessibility and Screen Recording grants across rebuilds, so a
// signed build sent its users through a needless remove-and-add.
@Suite("Signing-aware permission text")
struct PermissionTextTests {
    static let pane = "System Settings > Privacy & Security > Accessibility"

    @Test("Each surface mentions rebuilds only when the build is ad-hoc signed")
    func textFollowsTheFlag() {
        for adHoc in [true, false] {
            let surfaces: [(String, String)] = [
                ("Notes banner", PermissionText.notesBanner(adHoc: adHoc)),
                ("onboarding", PermissionText.onboardingNotGranted(adHoc: adHoc)),
                ("Settings footer", PermissionText.captureFooter(adHoc: adHoc)),
            ]
            for (surface, text) in surfaces {
                #expect(text.contains("rebuil") == adHoc, "\(surface), ad-hoc \(adHoc): \(text)")
            }
            for (surface, text) in surfaces.prefix(2) {
                #expect(text.contains("minus button") == adHoc, "\(surface), ad-hoc \(adHoc): \(text)")
                #expect(text.contains(Self.pane), "\(surface), ad-hoc \(adHoc): \(text)")
            }
        }
    }

    @Test("The signing check reads the test process's own signature without crashing")
    func signingCheckReturns() {
        let first = SigningIdentity.readIsAdHoc()
        #expect(SigningIdentity.readIsAdHoc() == first)
        #expect(SigningIdentity.isAdHoc == first)
    }
}
