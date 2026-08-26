import SwiftUI

/// The Steno brand mark, drawn in SwiftUI so it renders crisply at any size and
/// needs no bundled image resource. It mirrors `Assets/AppIcon.svg`: a rounded
/// speech bubble with a small tail and a five-bar audio waveform, on the app's
/// purple gradient. Used in-app (Notes empty state, capture status header,
/// onboarding, menu bar) to give the app its own identity without an asset
/// catalog.
struct BrandMark: View {
    var body: some View {
        BrandGlyph()
            .fill(.white, style: FillStyle(eoFill: true))
            .background {
                BrandPlate().fill(Color.stenoBrandGradient)
            }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// The mark's rounded purple plate. A `Shape` so its corner radius scales with the
/// side without a `GeometryReader` to measure it.
struct BrandPlate: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let square = CGRect(
            x: rect.midX - side / 2,
            y: rect.midY - side / 2,
            width: side,
            height: side
        )
        return RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
            .path(in: square)
    }
}

/// The bubble-and-waveform glyph as a single even-odd path, so the bars read as
/// the plate showing through rather than as separately filled shapes.
///
/// A `Shape` rather than a `GeometryReader` wrapping a `Canvas`: `path(in:)` is
/// handed the rect, so the side length no longer has to be recovered from a
/// geometry proxy, and the result composes with the standard `fill` modifiers.
struct BrandGlyph: Shape {
    /// Inset of the drawing box inside the square, as a fraction of the side.
    /// Matches the padding the icon leaves around the glyph.
    var inset: CGFloat = 0.2

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let boxSide = side * (1 - inset * 2)
        let originX = rect.midX - side / 2 + side * inset
        let originY = rect.midY - side / 2 + side * inset
        // Map the SVG's 1024 viewBox onto the drawing box, so the glyph keeps the
        // size and position the icon defines.
        func x(_ v: CGFloat) -> CGFloat { originX + (v / 1024) * boxSide }
        func y(_ v: CGFloat) -> CGFloat { originY + (v / 1024) * boxSide }
        func d(_ v: CGFloat) -> CGFloat { (v / 1024) * boxSide }

        var path = Path()

        // Speech bubble body with a small tail on the lower left, matching the
        // icon path's silhouette.
        path.addRoundedRect(
            in: CGRect(x: x(300), y: y(340), width: d(424), height: d(260)),
            cornerSize: CGSize(width: d(70), height: d(70)),
            style: .continuous
        )
        var tail = Path()
        tail.move(to: CGPoint(x: x(430), y: y(590)))
        tail.addLine(to: CGPoint(x: x(356), y: y(672)))
        tail.addLine(to: CGPoint(x: x(392), y: y(590)))
        tail.closeSubpath()
        path.addPath(tail)

        // Five waveform bars, punched out of the bubble by the even-odd fill so
        // they read as the plate showing through.
        let bars: [(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
            (398, 427, 30, 86),
            (454, 395, 30, 150),
            (510, 372, 30, 196),
            (566, 401, 30, 138),
            (622, 427, 30, 86)
        ]
        for bar in bars {
            path.addRoundedRect(
                in: CGRect(x: x(bar.x), y: y(bar.y), width: d(bar.width), height: d(bar.height)),
                cornerSize: CGSize(width: d(15), height: d(15)),
                style: .continuous
            )
        }
        return path
    }
}
