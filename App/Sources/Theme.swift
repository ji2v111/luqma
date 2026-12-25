import SwiftUI
import LuqmaCore

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { t in
            let h = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
        })
    }
    static let brand = Color(light: 0x0B6E54, dark: 0x4CC9A0)
    static let page = Color(light: 0xF4F3EE, dark: 0x101412)
    static let card = Color(light: 0xFFFFFF, dark: 0x1B211E)
    static let carbs = Color(light: 0xC77A0A, dark: 0xF0B04E)
    static let protein = Color(light: 0x9C3B5E, dark: 0xE58AA9)
    static let fat = Color(light: 0x3E63B8, dark: 0x8FACEF)
    static let water = Color(light: 0x1C7FB0, dark: 0x63BDE8)
    static let over = Color(light: 0xB3372B, dark: 0xF0897E)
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
}

let arabic = Locale(identifier: "ar@calendar=gregorian;numbers=latn")

extension Date {
    func ar(_ style: Date.FormatStyle) -> String { formatted(style.locale(arabic)) }
}
func dayTitle(_ key: String) -> String {
    switch key {
    case Day.key(): "اليوم"
    case Day.add(Day.key(), -1): "أمس"
    case Day.add(Day.key(), 1): "بكرة"
    default: Day.date(key).ar(.dateTime.weekday(.wide).day().month(.wide))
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
                    if let title { Text(title).font(.headline).accessibilityAddTraits(.isHeader) }
                    Spacer()
                    if let action { Button(action.label, action: action.run).font(.subheadline.weight(.semibold)) }
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct Ring: View {
    var value: Double, goal: Double, color: Color, width: CGFloat = 12
    var body: some View {
        let f = goal > 0 ? value / goal : 0
        ZStack {
            Circle().stroke(color.opacity(0.15), lineWidth: width)
            Circle().trim(from: 0, to: min(max(f, 0), 1))
                .stroke(f > 1.05 ? Color.over : color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(width / 2)
        .animation(.easeOut(duration: 0.4), value: f)
        .accessibilityHidden(true)
    }
}

struct Bar: View {
    var value: Double, goal: Double, color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.15))
                Capsule().fill(color).frame(width: g.size.width * min(max(goal > 0 ? value / goal : 0, 0), 1))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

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
            TextField("0", text: $text)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).focused($focused)
                .frame(maxWidth: 110)
                .accessibilityLabel(title)
            if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .onAppear { text = value == 0 ? "" : Fmt.num(value, 2) }
        .onChange(of: text) { _, t in value = max(0, Fmt.parse(t) ?? 0) }
        .onChange(of: value) { _, v in if !focused, v != Fmt.parse(text) ?? 0 { text = v == 0 ? "" : Fmt.num(v, 2) } }
    }
}

struct Empty: View {
    var icon: String, title: String, text: String
    var body: some View { ContentUnavailableView(title, systemImage: icon, description: Text(text)) }
}

struct FoodRow: View {
    @Environment(AppModel.self) private var model
    var name: String, detail: String, calories: Double
    var add: (() -> Void)?
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).lineLimit(2)
                Text(detail).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(model.energy(calories)).monospacedDigit().foregroundStyle(.secondary)
            if let add {
                Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Color.brand).frame(width: 44, height: 44) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("أضف \(name)")
            }
        }
        .contentShape(Rectangle())
    }
}
extension FoodRow {
    init(_ p: Portion, add: (() -> Void)? = nil) {
        self.init(name: p.food.name, detail: [p.food.brand ?? p.food.source.label, p.amountText].joined(separator: " · "), calories: p.nutrients.calories, add: add)
    }
}
