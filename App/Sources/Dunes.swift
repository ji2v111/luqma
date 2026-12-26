import SwiftUI

/// The colors and places of the sky at one hour. web/src/sky.js holds the same table.
struct SkyState {
    var light: [UInt32], dark: [UInt32], stars: Double, clouds: Double
    /// x is a part of the width, y is points from the top.
    var sun: (x: Double, y: Double, up: Bool), moon: (x: Double, y: Double, up: Bool)
    // White text of the dark look crosses the upper sky, so what shines there is dimmed.
    var sunDim: Double { min(1, max(0.15, (sun.y - 215) / 60)) }
    var moonDim: Double { moon.y > 215 || (moon.x > 0.38 && moon.x < 0.58) ? 1 : 0.4 }

    private struct Key { var h: Double, light: [UInt32], dark: [UInt32], stars: Double, clouds: Double }
    private static let nightLight: [UInt32] = [0xC3CCEA, 0xD6D6EE, 0xE9E1EE, 0xFFFFFF, 0xC6CDE2, 0xC6D4DB, 0xCCDCD8]
    private static let nightDark: [UInt32] = [0x0A1730, 0x12394A, 0x1B5551, 0x5FD3A8, 0x1B5450, 0x164641, 0x113631]
    // Sky top, middle, horizon, glow, then three dunes from far to near.
    private static let keys: [Key] = [
        Key(h: 0, light: nightLight, dark: nightDark, stars: 1, clouds: 0),
        Key(h: 4.6, light: nightLight, dark: nightDark, stars: 1, clouds: 0),
        Key(h: 6, light: [0xCFE0EE, 0xFFE0CC, 0xFFD0B4, 0xFF9E6E, 0xEFC8B6, 0xE3CFB8, 0xD0DABF], dark: [0x122138, 0x3A3148, 0x5E3A38, 0xFF9A62, 0x44353F, 0x293A3A, 0x183530], stars: 0.25, clouds: 0.4),
        Key(h: 8, light: [0xCDEAEC, 0xE9F1DA, 0xFFE9BF, 0xFFC96B, 0xF2DAB0, 0xDDE0B4, 0xC9DEBD], dark: [0x0E2E40, 0x1A474C, 0x414A38, 0xFFC46B, 0x33443A, 0x1F4239, 0x15382F], stars: 0, clouds: 0.8),
        Key(h: 12, light: [0xBFE4F0, 0xDDF0EC, 0xFFF2CF, 0xFFE08A, 0xF3E2B6, 0xDAE3B4, 0xC1DEBD], dark: [0x0F3344, 0x184C50, 0x2B5144, 0xFFD98A, 0x284C40, 0x1B433A, 0x14372F], stars: 0, clouds: 1),
        Key(h: 16, light: [0xFFE6B8, 0xFFDFB4, 0xFFE8C8, 0xFFB25E, 0xF6D6AC, 0xE5D9AF, 0xD0DDBA], dark: [0x242B38, 0x4A3A2C, 0x5A4228, 0xFFB050, 0x473D2C, 0x2C3C34, 0x18352E], stars: 0, clouds: 0.8),
        Key(h: 18, light: [0xFFD6B2, 0xFFC4A2, 0xFFD2B2, 0xFF7E4E, 0xF4BBA0, 0xE6C5AC, 0xD2D3B6], dark: [0x241B35, 0x54293A, 0x703A2C, 0xFF7A45, 0x552E30, 0x382F34, 0x1C332E], stars: 0.1, clouds: 0.6),
        Key(h: 19.3, light: [0xD3C7E8, 0xF0CFDB, 0xFFD8C6, 0xFF9A8A, 0xD9C0D1, 0xCFC9D2, 0xCAD6CD], dark: [0x141732, 0x33264A, 0x50304A, 0xF08A7A, 0x382A42, 0x243441, 0x15302C], stars: 0.6, clouds: 0.2),
        Key(h: 20.6, light: nightLight, dark: nightDark, stars: 1, clouds: 0),
        Key(h: 24, light: nightLight, dark: nightDark, stars: 1, clouds: 0),
    ]
    init(_ hour: Double) {
        let rise = 6.0, set = 18.0
        let h = (hour.truncatingRemainder(dividingBy: 24) + 24).truncatingRemainder(dividingBy: 24)
        let i = max(1, Self.keys.firstIndex { $0.h > h } ?? Self.keys.count - 1), a = Self.keys[i - 1], b = Self.keys[i], t = (h - a.h) / (b.h - a.h)
        light = zip(a.light, b.light).map { Self.mix($0, $1, t) }
        dark = zip(a.dark, b.dark).map { Self.mix($0, $1, t) }
        stars = a.stars + (b.stars - a.stars) * t
        clouds = a.clouds + (b.clouds - a.clouds) * t
        let day = (h - rise) / (set - rise)
        let night = (h - set - 0.5 + 24).truncatingRemainder(dividingBy: 24) / (24 - (set - rise) - 1)
        sun = (0.1 + 0.8 * day, 322 - 250 * sin(.pi * day), day > -0.09 && day < 1.09)
        moon = (0.14 + 0.72 * night, 306 - 224 * sin(.pi * night), night >= 0 && night <= 1)
    }
    private static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        var out: UInt32 = 0
        for s: UInt32 in [16, 8, 0] {
            let x = Double((a >> s) & 0xFF), y = Double((b >> s) & 0xFF)
            out |= UInt32((x + (y - x) * t).rounded()) << s
        }
        return out
    }
    static func now(_ d: Date = Date()) -> Double {
        // "-hour 18.5" fixes the clock for screenshots.
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-hour"), let t = ProcessInfo.processInfo.arguments.dropFirst(i + 1).first, let h = Double(t) { return h }
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
    }
}

/// Dunes under a sky that follows the clock: the sun crosses by day, a crescent and stars by night.
struct Sky: View {
    /// Fixes the time, for a screen that has its own. Otherwise it follows the clock.
    var hour: Double?
    var body: some View {
        if let hour { SkyScene(hour: hour) } else { TimelineView(.everyMinute) { t in SkyScene(hour: SkyState.now(t.date)) } }
    }
}

private struct SkyScene: View {
    var hour: Double
    @Environment(\.colorScheme) private var scheme
    @State private var slide = false
    @State private var shown = false
    private static let dunes: [(y: Double, amp: Double, k: Double, phase: Double, time: Double)] = [(322, 24, 2, 0.4, 260), (366, 20, 2, 2.2, 200), (412, 17, 3, 4.1, 150), (478, 11, 2, 1.1, 110)]

    // Split into small typed pieces: as one expression it is too much for the compiler.
    var body: some View {
        let s = SkyState(hour)
        let c: [Color] = (dark ? s.dark : s.light).map { Color(hex: $0) }
        GeometryReader { g in scene(s, c, g.size.width) }
            .frame(height: 530).clipped()
            .animation(.easeInOut(duration: 1.4), value: hour)
            .environment(\.layoutDirection, .leftToRight).allowsHitTesting(false).accessibilityHidden(true)
            .onAppear {
                guard Motion.on else { shown = true; return }
                withAnimation(.spring(response: 1.3, dampingFraction: 0.86)) { shown = true }
                withAnimation(.linear(duration: 170).repeatForever(autoreverses: true)) { slide = true }
            }
    }
    private var dark: Bool { scheme == .dark }
    private var drop: CGFloat { shown ? 0 : 110 }

    private func scene(_ s: SkyState, _ c: [Color], _ w: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            backdrop(c)
            Stars().opacity(dark ? s.stars : s.stars * 0.9)
            sun(s, c[3]).position(x: w * CGFloat(s.sun.x), y: CGFloat(s.sun.y)).opacity(s.sun.up ? 1 : 0).offset(y: drop)
            moon(s, c[3]).position(x: w * CGFloat(s.moon.x), y: CGFloat(s.moon.y)).opacity(s.moon.up ? 1 : 0).offset(y: drop)
            clouds(w).opacity(s.clouds * (dark ? 0.1 : 0.6))
            ForEach(0..<4, id: \.self) { i in dune(i, i == 3 ? Color.page : c[4 + i], w) }
        }
        .frame(width: w, height: 530, alignment: .topLeading)
    }
    private func backdrop(_ c: [Color]) -> some View {
        let stops: [Gradient.Stop] = [.init(color: c[0], location: 0), .init(color: c[1], location: 0.36), .init(color: c[2], location: 0.62)]
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
    }
    private func glow(_ color: Color, _ opacity: Double, _ radius: CGFloat) -> some View {
        let colors: [Color] = [color.opacity(opacity), color.opacity(0)]
        return RadialGradient(colors: colors, center: .center, startRadius: 0, endRadius: radius).frame(width: radius * 2, height: radius * 2)
    }
    private func sun(_ s: SkyState, _ color: Color) -> some View {
        let disc = Color(hex: dark ? 0xFFDFA0 : 0xFFF8E2)
        return ZStack {
            glow(color, dark ? 0.34 : 0.6, 200)
            Circle().fill(disc).frame(width: 66, height: 66).opacity(dark ? s.sunDim : 1)
        }
    }
    private func moon(_ s: SkyState, _ color: Color) -> some View {
        let disc = Color(hex: dark ? 0xF6E7BE : 0xFFFDF2)
        return ZStack {
            glow(color, dark ? 0.24 : 0.8, 130)
            Crescent().fill(disc).frame(width: 42, height: 42).opacity(dark ? s.moonDim : 1)
        }
    }
    private func clouds(_ w: CGFloat) -> some View {
        let first: CGFloat = slide ? w + 40 : -160
        let second: CGFloat = slide ? -200 : w * 0.72
        return ZStack(alignment: .topLeading) {
            cloud(120, 24).offset(x: first, y: 104)
            cloud(170, 30).offset(x: second, y: 196)
        }
    }
    private func dune(_ i: Int, _ color: Color, _ w: CGFloat) -> some View {
        let d = Self.dunes[i]
        let x: CGFloat = slide ? -w * 1.6 : 0
        let y: CGFloat = shown ? 0 : 46 + CGFloat(i) * 22
        let move: Animation? = slide ? Animation.linear(duration: d.time).repeatForever(autoreverses: false) : nil
        return Dune(y: d.y, amp: d.amp, k: d.k, phase: d.phase).fill(color)
            .frame(width: w * 3.2).offset(x: x).animation(move, value: slide).offset(y: y)
    }
    private func cloud(_ w: Double, _ h: Double) -> some View {
        ZStack { Capsule().frame(width: w, height: h * 0.6).offset(y: h * 0.2); Ellipse().frame(width: w * 0.5, height: h).offset(x: -w * 0.08) }.foregroundStyle(.white).blur(radius: 7)
    }
}

/// Two equal halves side by side, so sliding by half the width never shows a seam.
private struct Dune: Shape {
    var y: Double, amp: Double, k: Double, phase: Double
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.height))
        for i in 0...160 {
            let a = Double(i) / 80 * 2 * .pi
            let big: Double = amp * sin(a * k + phase)
            let small: Double = amp * 0.4 * sin(a * (k + 1) + phase * 2.1)
            p.addLine(to: CGPoint(x: r.width * Double(i) / 160, y: y + big + small))
        }
        p.addLine(to: CGPoint(x: r.width, y: r.height))
        p.closeSubpath()
        return p
    }
}

private struct Crescent: Shape {
    func path(in r: CGRect) -> Path {
        Path(ellipseIn: r).subtracting(Path(ellipseIn: r.offsetBy(dx: r.width * 0.3, dy: -r.height * 0.14)))
    }
}

private struct Stars: View {
    private static let list: [(x: Double, y: Double, r: Double, o: Double)] = (0..<46).map { i in
        func rand(_ k: Double) -> Double {
            let v: Double = sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453
            return abs(v).truncatingRemainder(dividingBy: 1)
        }
        let x: Double = rand(1), y: Double = 8 + rand(2) * 290, r: Double = 1 + rand(3) * 1.7, o: Double = 0.4 + rand(4) * 0.6
        return (x: x, y: y, r: r, o: o)
    }
    var body: some View {
        Canvas { ctx, size in
            for s in Self.list { ctx.fill(Path(ellipseIn: CGRect(x: s.x * size.width, y: s.y, width: s.r, height: s.r)), with: .color(.white.opacity(s.o))) }
        }
    }
}
