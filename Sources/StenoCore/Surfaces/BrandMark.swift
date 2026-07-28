import SwiftUI

/// The Steno brand mark, drawn in SwiftUI so it renders crisply at any size and
/// needs no bundled image resource. It mirrors `Assets/AppIcon.svg`: a rounded
/// speech bubble with a small tail and a five-bar audio waveform, on the app's
/// purple gradient. Used in-app (Notes empty state, capture status header) to
/// give the app its own identity without an asset catalog.
struct BrandMark: View {
    /// When true, paints the purple rounded-rect background behind the bubble,
    /// matching the app icon. When false, draws just the bubble-and-waveform
    /// glyph in the accent color, for placing on an existing surface.
    var filled = true

    private static let gradient = LinearGradient(
        colors: [Color(red: 0.486, green: 0.424, blue: 0.969),
                 Color(red: 0.294, green: 0.204, blue: 0.780)],
        startPoint: .top,
        endPoint: .bottom
    )

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                if filled {
                    RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                        .fill(Self.gradient)
                }
                Canvas { context, size in
                    let glyph = Self.waveform(in: size)
                    context.fill(
                        glyph,
                        with: .color(filled ? .white : .accentColor),
                        style: FillStyle(eoFill: true)
                    )
                }
                .padding(side * (filled ? 0.2 : 0.08))
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// Builds the speech-bubble-with-tail plus five waveform bars as a single
    /// even-odd path inside a unit-ish box scaled to `size`. Proportions follow
    /// the icon SVG (bubble body, tail notch, and bar heights).
    private static func waveform(in size: CGSize) -> Path {
        let w = size.width
        let h = size.height
        // Map the SVG's 1024 viewBox glyph region onto `size`.
        func x(_ v: CGFloat) -> CGFloat { (v / 1024) * w }
        func y(_ v: CGFloat) -> CGFloat { (v / 1024) * h }

        var path = Path()

        // Speech bubble body with a small tail on the lower-left, matching the
        // icon path's silhouette.
        var bubble = Path()
        bubble.addRoundedRect(
            in: CGRect(x: x(300), y: y(340), width: x(424), height: y(260)),
            cornerSize: CGSize(width: x(70), height: y(70)),
            style: .continuous
        )
        // Tail: a triangle dropping from the lower-left of the bubble.
        var tail = Path()
        tail.move(to: CGPoint(x: x(430), y: y(590)))
        tail.addLine(to: CGPoint(x: x(356), y: y(672)))
        tail.addLine(to: CGPoint(x: x(392), y: y(590)))
        tail.closeSubpath()
        bubble.addPath(tail)
        path.addPath(bubble)

        // Five waveform bars, punched out of the bubble (even-odd) so they read
        // as the bubble's color behind them.
        let bars: [(x: CGFloat, y: CGFloat, w: CGFloat, hgt: CGFloat)] = [
            (398, 427, 30, 86),
            (454, 395, 30, 150),
            (510, 372, 30, 196),
            (566, 401, 30, 138),
            (622, 427, 30, 86)
        ]
        for bar in bars {
            path.addRoundedRect(
                in: CGRect(x: x(bar.x), y: y(bar.y), width: x(bar.w), height: y(bar.hgt)),
                cornerSize: CGSize(width: x(15), height: y(15)),
                style: .continuous
            )
        }
        return path
    }
}
