import SwiftUI

/// Steno's brand color, in one place so the app tint and the brand mark cannot
/// drift apart.
///
/// These are literal sRGB values matching `Assets/AppIcon.svg`, so they do not
/// vary by appearance or contrast setting. Moving them to an asset catalog would
/// be the next step if the mark ever needs a dark-mode or increased-contrast
/// variant.
public extension Color {
    /// The app's purple accent, used as the window tint.
    static let stenoBrand = Color(red: 0.486, green: 0.424, blue: 0.969)

    /// The darker end of the brand gradient, used only by the brand mark's plate.
    static let stenoBrandDark = Color(red: 0.294, green: 0.204, blue: 0.780)

    /// The brand mark's vertical gradient, light at the top.
    static let stenoBrandGradient = LinearGradient(
        colors: [.stenoBrand, .stenoBrandDark],
        startPoint: .top,
        endPoint: .bottom
    )
}
