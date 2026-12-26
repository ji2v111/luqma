import SwiftUI
import LuqmaCore

// MARK: Colour

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { t in UIColor(hex: t.userInterfaceStyle == .dark ? dark : light) })
    }
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
    static let page = Color(light: 0xF1F4F0, dark: 0x0C1514)
    static let card = Color(light: 0xFFFFFF, dark: 0x16221F)
    static let ink = Color(light: 0x14231D, dark: 0xEEF5F1)
    static let mute = Color(light: 0x5E6E67, dark: 0x9BADA5)
    static let line = Color(light: 0xE3E9E4, dark: 0x24332F)
    static let brand = Color(light: 0x0C5B45, dark: 0x5FD3A8)
    static let brandSoft = Color(light: 0xDCECE4, dark: 0x1C3A31)
    static let onBrand = Color(light: 0xFFFFFF, dark: 0x08211A)
    static let carbs = Color(light: 0xE59A0C, dark: 0xF6B640)
    static let protein = Color(light: 0xD93A58, dark: 0xF4708A)
    static let fat = Color(light: 0x5E9E34, dark: 0x97D065)
    static let water = Color(light: 0x2391CF, dark: 0x5BBCF0)
    static let over = protein
}
extension UIColor {
    convenience init(hex h: UInt32) {
        self.init(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
    }
}
extension Nutrient {
    var color: Color {
        switch self {
        case .carbs: .carbs
        case .protein: .protein
        case .fat: .fat
        default: .brand
        }
    }
    var short: String { self == .carbs ? L("كارب") : self == .protein ? L("بروتين") : self == .fat ? L("دهون") : name }
}

// MARK: Type

enum FontWeight: String { case regular = "Regular", medium = "Medium", semi = "SemiBold", bold = "Bold" }
extension Font {
    /// Alexandria covers Arabic and Latin, and still follows the user's text size.
    static func lq(_ size: CGFloat, _ w: FontWeight = .regular) -> Font {
        let style: Font.TextStyle = size >= 28 ? .largeTitle : size >= 22 ? .title : size >= 18 ? .title3 : size >= 15 ? .body : size >= 13 ? .footnote : .caption2
        return .custom("LuqmaAlexandria-\(w.rawValue)", size: size, relativeTo: style)
    }
}
extension View {
    func lq(_ size: CGFloat, _ w: FontWeight = .regular, _ c: Color? = nil) -> some View {
        font(.lq(size, w)).foregroundStyle(c.map { AnyShapeStyle($0) } ?? AnyShapeStyle(ForegroundStyle()))
    }
}

// MARK: Motion

enum Motion {
    static let still = ProcessInfo.processInfo.arguments.contains("-still")
    @MainActor static var on: Bool { !still && !UIAccessibility.isReduceMotionEnabled }
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.82)
    static let bouncy = Animation.spring(response: 0.5, dampingFraction: 0.68)
    static let slow = Animation.spring(response: 1.1, dampingFraction: 0.9)
}
@MainActor func animate(_ a: Animation = Motion.spring, _ f: () -> Void) { if Motion.on { withAnimation(a, f) } else { f() } }

struct Press: ButtonStyle {
    var scale = 0.95
    func makeBody(configuration c: Configuration) -> some View {
        c.label.contentShape(Rectangle()).scaleEffect(c.isPressed ? scale : 1).opacity(c.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: c.isPressed)
    }
}
extension ButtonStyle where Self == Press { static var press: Press { Press() } }

/// The main action of a screen.
struct Primary: ButtonStyle {
    var fill = Color.brand
    var text = Color.onBrand
    var height: CGFloat = 56
    func makeBody(configuration c: Configuration) -> some View { Face(c: c, s: self) }
    private struct Face: View {
        let c: Configuration, s: Primary
        @Environment(\.isEnabled) private var on
        var body: some View {
            c.label.font(.lq(17, .semi)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(s.text).padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: s.height).background(s.fill, in: Capsule())
                .opacity(on ? (c.isPressed ? 0.88 : 1) : 0.38).scaleEffect(c.isPressed ? 0.97 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: c.isPressed)
        }
    }
}
extension ButtonStyle where Self == Primary {
    static var primary: Primary { Primary() }
    static var soft: Primary { Primary(fill: .brandSoft, text: .brand) }
}
/// A small filled button inside a card.
struct Pill: ButtonStyle {
    var fill = Color.brand
    var text = Color.onBrand
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.lq(14, .semi)).foregroundStyle(text).padding(.horizontal, 18).frame(minHeight: 40).background(fill, in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle()).scaleEffect(c.isPressed ? 0.95 : 1).animation(.spring(response: 0.25, dampingFraction: 0.7), value: c.isPressed)
    }
}

/// Fades and lifts a block in when its screen opens.
struct Rise: ViewModifier {
    var delay: Double
    @State private var shown = Motion.still
    func body(content: Content) -> some View {
        content.opacity(shown ? 1 : 0).offset(y: shown ? 0 : 18)
            .onAppear { if !shown { animate(.spring(response: 0.6, dampingFraction: 0.85).delay(delay)) { shown = true } } }
    }
}
extension View {
    func rise(_ i: Int = 0) -> some View { modifier(Rise(delay: Double(i) * 0.05)) }
    /// iOS 18 grows the tapped card into its page; earlier versions use the normal push.
    @ViewBuilder func zoomSource(_ id: String, _ ns: Namespace.ID) -> some View {
        if #available(iOS 18, *) { matchedTransitionSource(id: id, in: ns) } else { self }
    }
    @ViewBuilder func zoomTarget(_ id: String, _ ns: Namespace.ID) -> some View {
        if #available(iOS 18, *) { navigationTransition(.zoom(sourceID: id, in: ns)) } else { self }
    }
    @ViewBuilder func glass<S: Shape>(_ s: S) -> some View {
        if #available(iOS 26, *) { glassEffect(.regular.interactive(), in: s) }
        else { background(.ultraThinMaterial, in: s).overlay(s.stroke(.white.opacity(0.28), lineWidth: 1)) }
    }
}

// MARK: Language and dates

extension Locale {
    static let arabic = Locale(identifier: "ar@calendar=gregorian;numbers=latn")
    static let english = Locale(identifier: "en_US@calendar=gregorian")
    static var app: Locale { Lang.isEnglish ? english : arabic }
}
extension Date {
    func ar(_ style: Date.FormatStyle) -> String { formatted(style.locale(.app)) }
}
func dayTitle(_ key: String) -> String {
    switch key {
    case Day.key(): L("اليوم")
    case Day.add(Day.key(), -1): L("أمس")
    case Day.add(Day.key(), 1): L("بكرة")
    default: Day.date(key).ar(.dateTime.weekday(.wide).day().month(.wide))
    }
}

// MARK: Icons and drawings

struct Icon: View {
    var name: String
    var size: CGFloat = 22
    init(_ name: String, _ size: CGFloat = 22) { self.name = name; self.size = size }
    var body: some View { Image("icon-" + name).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true) }
    static var back: String { Lang.isEnglish ? "caret-left" : "caret-right" }
    static var forward: String { Lang.isEnglish ? "caret-right" : "caret-left" }
}

@MainActor enum Dishes {
    private static let images = { let c = NSCache<NSString, UIImage>(); c.countLimit = 120; return c }()
    private static var kinds: [String: String?] = [:]
    static func kind(_ f: Food) -> String? {
        let k = f.name + "|" + (f.nameEn ?? "")
        if let hit = kinds[k] { return hit }
        let v = DishArt.kind(f.name) ?? f.nameEn.flatMap(DishArt.kind)
        kinds[k] = .some(v)
        return v
    }
    static func image(_ kind: String, _ side: CGFloat) -> UIImage? {
        let px = side > 130 ? 0 : (side * 3).rounded(), key = "\(kind)@\(px)" as NSString
        if let i = images.object(forKey: key) { return i }
        guard let path = Bundle.main.path(forResource: "dish-" + kind, ofType: "webp"), let full = UIImage(contentsOfFile: path) else { return nil }
        let i = px == 0 ? full : full.preparingThumbnail(of: CGSize(width: px, height: px)) ?? full
        images.setObject(i, forKey: key)
        return i
    }
}
/// The drawing for a food, or a dashed plate when nothing fits.
struct Plate: View {
    var kind: String?, size: CGFloat
    init(_ kind: String?, _ size: CGFloat) { self.kind = kind; self.size = size }
    init(_ food: Food?, _ size: CGFloat) { kind = food.flatMap(Dishes.kind); self.size = size }
    var body: some View {
        Group {
            if let kind, let i = Dishes.image(kind, size) { Image(uiImage: i).resizable().scaledToFit() }
            else {
                Circle().strokeBorder(style: StrokeStyle(lineWidth: max(1.5, size / 34), dash: [size / 12, size / 14])).foregroundStyle(Color.line)
                    .overlay { Icon("fork-knife", size * 0.36).foregroundStyle(Color.mute) }
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

// MARK: Sky

/// The soft gradient behind a screen. It follows the time of day.
struct Sky: View {
    enum Kind { case now, morning, noon, night, evening, coach }
    var kind = Kind.now
    @Environment(\.colorScheme) private var scheme
    @State private var drift = false

    static func at(_ h: Int = Calendar.current.component(.hour, from: Date()), dark: Bool) -> Kind { h >= 5 && h < 11 ? .morning : h >= 11 && h < 17 ? .noon : dark ? .night : .evening }
    private var colors: [UInt32] {
        let dark = scheme == .dark
        switch (kind == .now ? Self.at(dark: dark) : kind, dark) {
        case (.morning, false): return [0xBFE6E2, 0xFFE1A8, 0xFFB89A, 0xE6F5E6]
        case (.morning, true): return [0x12434A, 0x4A3A14, 0x4C2A20, 0x0C1514]
        case (.noon, true): return [0x6B4312, 0x6A2A18, 0x5C1D3A, 0x0C1514]
        case (.evening, false): return [0xC9D2F2, 0xF3C6D8, 0xBFE3DC, 0xE6E9F7]
        case (.night, _), (.evening, true): return [0x123B46, 0x3B2A63, 0x0F5B52, 0x0C1514]
        case (.coach, false): return [0xBDEBD3, 0xFFE3A6, 0xA9DCF2, 0xEEFAF1]
        case (.coach, true): return [0x0F4A38, 0x4B3A12, 0x123F55, 0x0C1514]
        default: return [0xFFD98A, 0xFF9E6B, 0xF7768A, 0xFFE9B8]
        }
    }
    private func blob(_ h: UInt32, _ w: CGFloat, _ t: CGFloat) -> some View {
        let c = Color(hex: h)
        return EllipticalGradient(stops: [.init(color: c, location: 0), .init(color: c.opacity(0.92), location: 0.4), .init(color: c.opacity(0.45), location: 0.7), .init(color: c.opacity(0), location: 1)])
            .frame(width: w + 150, height: t + 150)
    }
    var body: some View {
        let c = colors
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                Color(hex: c[3])
                blob(c[0], 330, 330).position(x: w - 75 + (drift ? -34 : 10), y: 55 + (drift ? 26 : 0))
                blob(c[1], 340, 300).position(x: 60 + (drift ? 30 : -8), y: 120 + (drift ? -18 : 16))
                blob(c[2], 300, 240).opacity(0.75).position(x: w - 160 + (drift ? -46 : 24), y: 330 + (drift ? 18 : -14))
            }
        }
        .frame(height: 530).clipped()
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        .environment(\.layoutDirection, .leftToRight).allowsHitTesting(false).accessibilityHidden(true)
        .onAppear { if Motion.on { withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true } } }
    }
}

/// A scrolling page over a sky that moves slower than the content and stretches when pulled.
struct SkyScroll<Content: View>: View {
    var kind = Sky.Kind.now
    @ViewBuilder var content: Content
    @State private var y: CGFloat = 0
    var body: some View {
        ScrollView {
            content.padding(.horizontal, 18).onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minY } action: { y = $0 }
        }
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                Color.page
                Sky(kind: kind).scaleEffect(y > 0 ? 1 + y / 420 : 1, anchor: .top).offset(y: min(0, y) * 0.55)
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .top) { TopShade().opacity(y < -6 ? 1 : 0).animation(.easeOut(duration: 0.2), value: y < -6) }
    }
}
/// Keeps the clock readable when content scrolls under it.
struct TopShade: View {
    var body: some View {
        GeometryReader { g in
            let h = g.safeAreaInsets.top + 14
            Rectangle().fill(.ultraThinMaterial).overlay(Color.page.opacity(0.55)).frame(height: h)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .offset(y: -g.safeAreaInsets.top)
        }
        .frame(height: 14).allowsHitTesting(false).accessibilityHidden(true)
    }
}

// MARK: Sheets

extension View {
    /// Sheets do not take the app's reading direction from the screen that opens them, so each one sets it.
    func directed() -> some View {
        environment(\.locale, .app).environment(\.calendar, Day.calendar)
            .environment(\.layoutDirection, Lang.isEnglish ? .leftToRight : .rightToLeft)
    }
    func popup<Item: Identifiable, C: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> C) -> some View {
        sheet(item: item) { content($0).directed() }
    }
    func popup<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        sheet(isPresented: isPresented) { content().directed() }
    }
}

// MARK: Waves, rings, bars

func wavePath(_ s: CGSize, level: Double, amp: Double, phase: Double, cycles: Double = 1.2) -> Path {
    Path { p in
        p.move(to: CGPoint(x: 0, y: s.height))
        for x in stride(from: 0, through: s.width + 4, by: 4) {
            p.addLine(to: CGPoint(x: x, y: s.height * (1 - level) + sin(x / max(s.width, 1) * .pi * 2 * cycles + phase) * amp))
        }
        p.addLine(to: CGPoint(x: s.width + 4, y: s.height)); p.closeSubpath()
    }
}
/// Water that keeps moving; `level` animates when it changes.
struct Waves: View, Animatable {
    var level: Double
    var amp = 6.0
    var front: [Color]
    var back: Color
    var animatableData: Double { get { level } set { level = newValue } }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 40, paused: !Motion.on)) { t in
            let p = Motion.on ? t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000) : 0.3
            Canvas { c, s in
                c.fill(wavePath(s, level: level + 0.035, amp: amp + 1, phase: 2 - p * 1.1), with: .color(back))
                c.fill(wavePath(s, level: level, amp: amp, phase: 0.3 + p * 1.6), with: .linearGradient(Gradient(colors: front), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The day's calories as liquid filling a glass ball inside a progress ring.
struct Orb: View {
    @Environment(\.colorScheme) private var scheme
    var eaten: Double, goal: Double, number: String, value: Double, caption: String
    @State private var level = 0.0
    private var target: Double { min(max(goal > 0 ? eaten / goal : 0, 0), 1) }
    var body: some View {
        let dark = scheme == .dark, over = goal > 0 && eaten > goal * 1.02
        ZStack {
            Circle().stroke(.white.opacity(dark ? 0.12 : 0.5), lineWidth: 7).padding(3.5)
            Circle().trim(from: 0, to: level).stroke(over ? Color.over : Color.brand, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90)).padding(3.5)
            Circle().fill(.white.opacity(dark ? 0.08 : 0.69)).padding(15)
            Waves(level: level * 0.97, front: over ? [Color(hex: dark ? 0x9A3450 : 0xF9A9B6), Color(hex: dark ? 0x571B30 : 0xE4607A)] : [Color(hex: dark ? 0x23896A : 0x8FE0BD), Color(hex: dark ? 0x0C4838 : 0x3DB288)],
                  back: (over ? Color.over : Color(hex: dark ? 0x23896A : 0x8FE0BD)).opacity(0.35)).clipShape(Circle()).padding(15)
            VStack(spacing: 2) {
                Text(number).font(.lq(54, .bold)).tracking(-2).contentTransition(.numericText(value: value)).lineLimit(1).minimumScaleFactor(0.5)
                Text(caption).font(.lq(14, .medium))
            }
            .foregroundStyle(dark ? Color(hex: 0xEEF5F1) : Color(hex: 0x0B3B2E)).padding(.horizontal, 30)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .frame(width: 216, height: 216)
        .onAppear { animate(Motion.slow) { level = target } }
        .onChange(of: target) { _, t in animate(Motion.slow) { level = t } }
        .animation(Motion.on ? Motion.spring : nil, value: number)
        .accessibilityElement(children: .ignore).accessibilityLabel(L("السعرات")).accessibilityValue("\(number) \(caption)")
    }
}

struct Ring: View {
    var value: Double
    var goal: Double
    var color: Color
    var width: CGFloat = 6
    var warns = true
    @State private var shown = 0.0
    private var f: Double { goal > 0 ? value / goal : 0 }
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: width)
            Circle().trim(from: 0, to: min(max(shown, 0), 1)).stroke(warns && f > 1.05 ? Color.over : color, style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .padding(width / 2).accessibilityHidden(true)
        .onAppear { animate(Motion.slow) { shown = f } }
        .onChange(of: f) { _, v in animate(Motion.slow) { shown = v } }
    }
}
struct Bar: View {
    var value: Double
    var goal: Double
    var color: Color
    var height: CGFloat = 7
    @State private var shown = 0.0
    private var f: Double { min(max(goal > 0 ? value / goal : 0, 0), 1) }
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.18))
                Capsule().fill(color).frame(width: f > 0 ? max(height, g.size.width * shown) : 0)
            }
        }
        .frame(height: height).accessibilityHidden(true)
        .onAppear { animate(Motion.slow) { shown = f } }
        .onChange(of: f) { _, v in animate(Motion.slow) { shown = v } }
    }
}
/// Carbs, protein and fat side by side.
struct MacroRow: View {
    @Environment(AppModel.self) private var model
    var food: Nutrients, goal: Nutrients
    var body: some View {
        HStack(spacing: 16) { ForEach([Nutrient.carbs, .protein, .fat]) { NutrientCell(n: $0, food: food, goal: goal) } }
    }
}
struct NutrientCell: View {
    @Environment(AppModel.self) private var model
    var n: Nutrient
    var food: Nutrients
    var goal: Nutrients
    var mode = 0
    var body: some View {
        let net = n == .carbs && model.settings.netCarbs, v = net ? food.netCarbs : food[n], g = goal[n]
        VStack(alignment: .leading, spacing: 0) {
            Text(net ? L("صافي الكارب") : n.short).lq(13, .regular, .mute).lineLimit(1).minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(mode == 2 ? "\(Fmt.int(g > 0 ? v / g * 100 : 0))%" : Fmt.big(mode == 1 ? g - v : v)).lq(19, .bold, .ink).contentTransition(.numericText())
                if mode < 2 { Text(mode == 1 ? n.unit : "/ \(Fmt.big(g))\(n.unit)").lq(13, .regular, .mute) }
            }
            .lineLimit(1).minimumScaleFactor(0.6).padding(.bottom, 7)
            Bar(value: v, goal: g, color: n.isLimit && v > g ? .over : n.color)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}
/// Where the energy comes from, as three small segments.
struct MacroStrip: View {
    var n: Nutrients
    var body: some View {
        let p: [(Color, Double)] = [(.protein, n.protein * 4), (.carbs, n.carbs * 4), (.fat, n.fat * 9)].filter { $0.1 > 0.4 }, t = max(p.map(\.1).reduce(0, +), 0.001)
        HStack(spacing: 2) { ForEach(p.indices, id: \.self) { i in Capsule().fill(p[i].0).frame(width: max(4, (52 - CGFloat(p.count - 1) * 2) * p[i].1 / t)) } }
            .frame(width: 52, height: 5, alignment: .leading).accessibilityHidden(true)
    }
}

// MARK: Surfaces

extension View {
    func card(_ pad: CGFloat = 18, radius: CGFloat = 28) -> some View {
        padding(pad).frame(maxWidth: .infinity, alignment: .leading).background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}
struct Card<Content: View>: View {
    var title: String?
    var action: (label: String, run: () -> Void)?
    @ViewBuilder var content: Content
    init(_ title: String? = nil, action: (label: String, run: () -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.action = action; self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if title != nil || action != nil {
                HStack {
                    if let title { Text(title).lq(17, .semi, .ink).accessibilityAddTraits(.isHeader) }
                    Spacer()
                    if let action { Button(action.label, action: action.run).font(.lq(14, .semi)).foregroundStyle(Color.brand).frame(minHeight: 30).buttonStyle(.press) }
                }
            }
            content
        }
        .card()
    }
}
struct Heading: View {
    var text: String, link: (String, () -> Void)?
    init(_ t: String, link: (String, () -> Void)? = nil) { text = t; self.link = link }
    var body: some View {
        HStack {
            Text(text).lq(18, .semi, .ink).accessibilityAddTraits(.isHeader)
            Spacer()
            if let link { Button(link.0, action: link.1).font(.lq(14, .semi)).foregroundStyle(Color.brand).buttonStyle(.press) }
        }
        .padding(.top, 8)
    }
}
struct Round: View {
    var icon: String
    var size: CGFloat = 44
    var fill = Color.brandSoft
    var tint = Color.brand
    init(_ icon: String, _ size: CGFloat = 44, fill: Color = .brandSoft, tint: Color = .brand) { self.icon = icon; self.size = size; self.fill = fill; self.tint = tint }
    var body: some View { Icon(icon, size * 0.46).foregroundStyle(tint).frame(width: size, height: size).background(fill, in: Circle()) }
}
struct Chips<T: Hashable>: View {
    var items: [(T, String)]
    @Binding var pick: T
    @Namespace private var ns
    var body: some View {
        ScrollViewReader { r in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.0) { v, t in
                    let on = v == pick
                    Button { animate { pick = v } } label: {
                        Text(t).lq(14, .medium, on ? .onBrand : .ink).padding(.horizontal, 16).frame(minHeight: 40)
                            .background { if on { Capsule().fill(Color.brand).matchedGeometryEffect(id: "on", in: ns) } else { Capsule().fill(Color.card) } }
                    }
                    .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).id(v)
                }
            }
        }
        .scrollClipDisabled().sensoryFeedback(.selection, trigger: pick)
        // Right-to-left rows can open a little off their start, so bring the picked one into view once they are laid out.
        .task { try? await Task.sleep(for: .milliseconds(60)); r.scrollTo(pick, anchor: .center) }
        .onChange(of: pick) { _, v in animate { r.scrollTo(v, anchor: .center) } }
        }
    }
}

/// A settings-style form in the app's own colours and type.
struct LQForm<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        Form { Group { content }.listRowBackground(Color.card).listRowSeparatorTint(.line) }
            .scrollContentBackground(.hidden).background(Color.page.ignoresSafeArea()).font(.lq(16)).foregroundStyle(Color.ink).textCase(nil)
            .scrollDismissesKeyboard(.interactively).listSectionSpacing(18)
    }
}
extension View {
    /// Colours a plain button in a form; the form's own ink would otherwise hide that it can be pressed.
    func action(_ c: Color = .brand) -> some View { foregroundStyle(c).font(.lq(16, .semi)) }
}
struct Empty: View {
    var icon: String, title: String, text: String
    var body: some View {
        VStack(spacing: 12) {
            Round(icon, 76)
            Text(title).lq(19, .semi, .ink)
            Text(text).lq(15, .regular, .mute).multilineTextAlignment(.center)
        }
        .padding(28).frame(maxWidth: .infinity)
    }
}
struct Notice: View {
    var icon = "info"
    var text: String
    var tint = Color.over
    var body: some View {
        HStack(alignment: .top, spacing: 10) { Icon(icon, 20); Text(text).font(.lq(14)).frame(maxWidth: .infinity, alignment: .leading) }
            .foregroundStyle(tint).padding(14).background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

// MARK: Input

/// A number field that takes Arabic or Western digits.
struct NumberField: View {
    var title: String
    @Binding var value: Double
    var unit = ""
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", text: $text).keyboardType(.decimalPad).multilineTextAlignment(.trailing).focused($focused).font(.lq(17, .semi)).frame(maxWidth: 110).accessibilityLabel(title)
            if !unit.isEmpty { Text(unit).foregroundStyle(Color.mute) }
        }
        .contentShape(Rectangle()).onTapGesture { focused = true }
        .onAppear { text = value == 0 ? "" : Fmt.num(value, 2) }
        .onChange(of: text) { _, t in value = max(0, Fmt.parse(t) ?? 0) }
        .onChange(of: value) { _, v in if !focused, v != Fmt.parse(text) ?? 0 { text = v == 0 ? "" : Fmt.num(v, 2) } }
    }
}

/// Drag to choose a number. Ticks pass under a fixed needle with a light tap on each step.
struct Ruler: View {
    @Binding var value: Double
    var range: ClosedRange<Double>, step: Double, label: String
    var major = 10
    var spacing: CGFloat = 11
    var height: CGFloat = 92
    var unit = ""
    var text: (Double) -> String = { Fmt.num($0, 2) }
    @State private var pos = 0.0
    @State private var start: Double?
    private func snap(_ v: Double) -> Double { min(max((v / step).rounded() * step, range.lowerBound), range.upperBound) }
    private func set(_ v: Double) { pos = min(max(v, range.lowerBound), range.upperBound); let s = snap(pos); if abs(s - value) > step / 100 { value = s } }
    var body: some View {
        Marks(pos: pos, range: range, step: step, major: major, spacing: spacing, text: text)
            .frame(height: height).frame(maxWidth: .infinity)
            .overlay(alignment: .top) { Capsule().fill(Color.brand).frame(width: 5, height: height * 0.72) }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 6)
                .onChanged { g in if start == nil { start = pos }; set(start! - Double(g.translation.width / spacing) * step) }
                .onEnded { g in
                    let end = snap((start ?? pos) - Double(g.predictedEndTranslation.width / spacing) * step)
                    start = nil
                    animate(.spring(response: 0.5, dampingFraction: 0.95)) { pos = end; value = end }
                })
            .environment(\.layoutDirection, .leftToRight)
            .onAppear { pos = value }
            .onChange(of: value) { _, v in if start == nil, abs(v - pos) > step / 2 { animate { pos = v } } }
            .sensoryFeedback(.selection, trigger: value)
            .accessibilityElement(children: .ignore).accessibilityLabel(label).accessibilityValue("\(text(value)) \(unit)")
            .accessibilityAdjustableAction { d in value = snap(value + (d == .increment ? step : -step)) }
    }
    private struct Marks: View, Animatable {
        var pos: Double, range: ClosedRange<Double>, step: Double, major: Int, spacing: CGFloat, text: (Double) -> String
        var animatableData: Double { get { pos } set { pos = newValue } }
        var body: some View {
            Canvas { c, s in
                let mid = s.width / 2, n = Int(mid / spacing) + 1, at = pos / step, base = Int(at.rounded())
                for i in (base - n)...(base + n) {
                    let v = Double(i) * step
                    guard v >= range.lowerBound - step / 2, v <= range.upperBound + step / 2 else { continue }
                    let x = mid + CGFloat(Double(i) - at) * spacing, big = i % major == 0, half = major % 2 == 0 && i % (major / 2) == 0
                    let fade = max(0, 1 - Double(abs(x - mid) / mid))
                    let h = s.height * (big ? 0.52 : half ? 0.42 : 0.3)
                    c.fill(Path(roundedRect: CGRect(x: x - 1.25, y: s.height * 0.08, width: 2.5, height: h), cornerRadius: 1.25), with: .color(Color.ink.opacity(fade * (big ? 0.8 : 0.38))))
                    if big, abs(x - mid) > 16 { c.draw(Text(text(v)).font(.lq(14, .semi)).foregroundStyle(Color.mute.opacity(min(1, fade * 1.6))), at: CGPoint(x: x, y: s.height * 0.84)) }
                }
            }
        }
    }
}
/// A big number over a ruler; tapping the number lets you type it.
struct RulerField: View {
    @Binding var value: Double
    var range: ClosedRange<Double>, step: Double, unit: String, label: String
    var places = 1
    var size: CGFloat = 84
    var major = 10
    @State private var typing = false
    @State private var text = ""
    var body: some View {
        VStack(spacing: 22) {
            Button { text = Fmt.num(value, places); typing = true } label: {
                VStack(spacing: 2) {
                    Text(String(format: "%.\(places)f", value)).font(.lq(size, .bold)).tracking(-3).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText(value: value))
                    Text(unit).lq(18, .semi, .mute)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.press).accessibilityLabel(L("اكتب الرقم")).accessibilityValue("\(Fmt.num(value, places)) \(unit)")
            Ruler(value: $value, range: range, step: step, label: label, major: major, unit: unit)
        }
        .animation(Motion.on ? .snappy(duration: 0.18) : nil, value: value)
        .alert(label, isPresented: $typing) {
            TextField(unit, text: $text).keyboardType(.decimalPad)
            Button(L("تم")) { if let v = Fmt.parse(text) { value = min(max(v, range.lowerBound), range.upperBound) } }
            Button(L("إلغاء"), role: .cancel) {}
        }
    }
}

// MARK: Rows

struct FoodRow: View {
    @Environment(AppModel.self) private var model
    var name: String, detail: String, nutrients: Nutrients
    var plate: String?? = nil
    /// Tapping the row changes the amount, which a pencil says.
    var edit = false
    /// Logs the food, then calls back so the check shows only once it is really in the diary.
    var add: ((@escaping () -> Void) -> Void)?
    @State private var done = false
    var body: some View {
        HStack(spacing: 12) {
            if let plate { Plate(plate, 46) }
            VStack(alignment: .leading, spacing: 4) {
                Text(name).lq(16, .semi, .ink).lineLimit(2).multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    MacroStrip(n: nutrients)
                    if edit {
                        HStack(spacing: 6) { Text(detail).lineLimit(1); Icon("note-pencil", 16) }.font(.lq(13, .semi)).foregroundStyle(Color.brand)
                            .padding(.horizontal, 11).frame(minHeight: 28).background(Color.brandSoft, in: Capsule())
                    } else { Text(detail).lq(13, .regular, .mute).lineLimit(1) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(model.energy(nutrients.calories)).lq(17, .semi, .ink)
            if let add {
                Button { add { animate(Motion.bouncy) { done = true } } } label: {
                    Round(done ? "check" : "plus", fill: done ? .brand : .brandSoft, tint: done ? .onBrand : .brand).scaleEffect(done ? 1.06 : 1)
                }
                .buttonStyle(.press).sensoryFeedback(.success, trigger: done) { _, n in n }.accessibilityLabel(L("أضف \(name)"))
            }
        }
        .padding(.vertical, 9).contentShape(Rectangle())
    }
}
extension FoodRow {
    init(edit p: Portion) { self.init(name: p.food.title, detail: p.amountText, nutrients: p.nutrients, plate: .some(Dishes.kind(p.food)), edit: true) }
    init(_ p: Portion, add: ((@escaping () -> Void) -> Void)? = nil) {
        self.init(name: p.food.title, detail: [p.amountText, p.food.brand.map(tr) ?? (p.food.source == .usda ? nil : p.food.source.label)].compactMap { $0 }.joined(separator: L("، ")), nutrients: p.nutrients, plate: .some(Dishes.kind(p.food)), add: add)
    }
}
/// Rows in one card with hairlines between them.
struct Rows<D: RandomAccessCollection, ID: Hashable, Row: View>: View {
    var data: D, id: KeyPath<D.Element, ID>
    @ViewBuilder var row: (D.Element) -> Row
    init(_ d: D, id: KeyPath<D.Element, ID>, @ViewBuilder row: @escaping (D.Element) -> Row) { data = d; self.id = id; self.row = row }
    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(data, id: id) { e in
                row(e)
                if e[keyPath: id] != data.last?[keyPath: id] { Color.line.frame(height: 1) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 5).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}
extension Rows where D.Element: Identifiable, ID == D.Element.ID {
    init(_ d: D, @ViewBuilder row: @escaping (D.Element) -> Row) { self.init(d, id: \.id, row: row) }
}
