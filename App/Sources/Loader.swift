import SwiftUI
import LuqmaCore

/// Loading: the outer ring of the logo turns once, then the inner ring, then the center, and again.
/// The measures and the timing are those of brand/source/build.py.
struct Loader: View {
    enum Look { case brand, photo, plain(Color) }
    var size: CGFloat = 26
    var look = Look.plain(.brand)
    /// Seconds for the three turns.
    static let lap = 2.4

    var body: some View {
        TimelineView(.animation(paused: !Motion.on)) { t in
            let p = Motion.on ? t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.lap) / Self.lap : 0
            Canvas { c, s in draw(c, s.width, p) }
        }
        .frame(width: size, height: size)
        // The turn is clockwise in both languages.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement().accessibilityLabel(L("يحمّل"))
    }

    private struct Ring { var r: CGFloat, width: CGFloat, end: CGFloat, color: Color }
    private var colors: (outer: Color, inner: Color, core: Color, track: Color) {
        switch look {
        case .brand: (.carbs, .protein, Color(light: 0x0C5B45, dark: 0xFFF8E2), Color(light: 0x0C5B45, dark: 0xFFFFFF).opacity(0.13))
        case .photo: (.saffron, Color(hex: 0xF4708A), .cream, .white.opacity(0.2))
        case .plain(let c): (c, c, c, c.opacity(0.2))
        }
    }

    private func draw(_ c: GraphicsContext, _ width: CGFloat, _ p: Double) {
        var g = c
        g.translateBy(x: width / 2, y: width / 2)
        g.scaleBy(x: width / 736, y: width / 736)
        let k = colors
        ring(g, Ring(r: 316, width: 104, end: 0.86, color: k.outer), track: k.track, turn: Self.ease(p, 0, 0.34))
        ring(g, Ring(r: 186, width: 100, end: 0.74, color: k.inner), track: k.track, turn: Self.ease(p, 0.32, 0.66))
        let d = Self.dot(p), a = d.turn * 2 * Double.pi, r = 98 * d.scale
        let x = d.out * sin(a), y = -d.out * cos(a)
        g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(k.core))
    }

    /// One ring, which carries its bite around with it.
    private func ring(_ c: GraphicsContext, _ s: Ring, track: Color, turn: Double) {
        c.drawLayer { l in
            l.rotate(by: .degrees(turn * 360))
            let circle = Path(ellipseIn: CGRect(x: -s.r, y: -s.r, width: s.r * 2, height: s.r * 2))
            l.stroke(circle, with: .color(track), lineWidth: s.width)
            var arc = Path()
            arc.addArc(center: .zero, radius: s.r, startAngle: .degrees(0.12 * 360 - 90), endAngle: .degrees(Double(s.end) * 360 - 90), clockwise: false)
            l.stroke(arc, with: .color(s.color), style: StrokeStyle(lineWidth: s.width, lineCap: .round))
            l.blendMode = .destinationOut
            l.fill(Path(ellipseIn: CGRect(x: 266 - 214, y: -266 - 214, width: 428, height: 428)), with: .color(.black))
        }
    }

    /// From 0 to 1 between two moments of the lap, slow at both ends.
    static func ease(_ p: Double, _ a: Double, _ b: Double) -> Double {
        let x = min(max((p - a) / (b - a), 0), 1)
        return x < 0.5 ? 4 * x * x * x : 1 - pow(2 - 2 * x, 3) / 2
    }
    /// The center has no edge to follow, so it shrinks and runs a lap inside its place.
    static func dot(_ p: Double) -> (turn: Double, out: Double, scale: Double) {
        let away = ease(p, 0.64, 0.74) - ease(p, 0.88, 0.98)
        let x = min(max((p - 0.64) / 0.34, 0), 1)
        return (x * x * (3 - 2 * x), 76 * away, 1 - 0.54 * away)
    }
}

#if DEBUG
/// Every use of the loading sign on one page, for the pictures the build takes.
struct LoaderBoard: View {
    var body: some View {
        VStack(spacing: 34) {
            Loader(size: 150, look: .brand)
            HStack(spacing: 26) { Loader(size: 72, look: .brand); Loader(size: 30, look: .brand); Loader(size: 24) }
            Button {} label: { Loader(look: .plain(.onBrand)) }.buttonStyle(.primary)
            Loader(size: 72, look: .photo).frame(maxWidth: .infinity, minHeight: 150).background(Color.forest, in: RoundedRectangle(cornerRadius: 28))
        }
        .padding(28).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.page)
    }
}
#endif
