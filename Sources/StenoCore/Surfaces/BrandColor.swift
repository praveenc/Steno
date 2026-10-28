import SwiftUI
import AppKit

/// Steno's brand color, in one place so the app tint and the brand mark cannot
/// drift apart.
public extension Color {
    /// The app's purple accent, used as the window tint and for accent text.
    ///
    /// Appearance-aware so accent text stays legible: a deeper purple in light
    /// mode (about 5.6:1 on white) and a lighter one in dark mode (about 6.6:1 on
    /// the dark window background). The icon's own purple is 3.9:1 on white,
    /// under the 4.5:1 floor for text.
    static let stenoBrand = Color(nsColor: NSColor(name: "stenoBrand") { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.639, green: 0.588, blue: 1.000, alpha: 1)
            : NSColor(srgbRed: 0.380, green: 0.310, blue: 0.890, alpha: 1)
    })

    /// The brand mark's plate gradient, light at the top. Literal sRGB values
    /// matching `Assets/AppIcon.svg`, so the mark looks like the app icon in
    /// every appearance.
    static let stenoBrandGradient = LinearGradient(
        colors: [
            Color(red: 0.486, green: 0.424, blue: 0.969),
            Color(red: 0.294, green: 0.204, blue: 0.780)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}
