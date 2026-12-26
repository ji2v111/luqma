import SwiftUI
import LuqmaCore

/// Something ready to log that has no meal yet. `add` runs once the user picks one.
struct Pending: Identifiable {
    let id = newID()
    var name: String, kcal: Double
    /// The user did not ask to add it themselves, so they may also say no.
    var later = false
    var add: (Int) -> Void
}
extension View {
    /// Asks for the meal after everything else is settled.
    func asksMeal(_ p: Binding<Pending?>) -> some View { modifier(MealAsk(item: p)) }
}
private struct MealAsk: ViewModifier {
    @Binding var item: Pending?
    /// Runs after the sheet has gone, because it may close the page underneath as well.
    @State private var chosen: (() -> Void)?
    func body(content: Content) -> some View {
        content.sheet(item: $item, onDismiss: { let c = chosen; chosen = nil; c?() }) { p in
            MealSheet(item: p) { i in if let i { chosen = { p.add(i) } }; item = nil }.directed()
        }
    }
}

struct MealSheet: View {
    @Environment(AppModel.self) private var model
    var item: Pending
    var pick: (Int?) -> Void
    @State private var got: Int?
    private static let art = ["shakshuka", "kabsa", "soup", "dates", "sandwich", "fruit"]
    var body: some View {
        let s = model.summary(), names = model.settings.mealNames
        let rows = (names.count + 1) / 2, height = CGFloat(150 + rows * 164 + (item.later ? 74 : 0))
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 2) {
                    Text(L("وين تضيفها؟")).lq(23, .bold).accessibilityAddTraits(.isHeader)
                    Text(line).lq(15, .regular, .mute).multilineTextAlignment(.center).lineLimit(2)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(names.indices, id: \.self) { i in tile(i, s.mealTotal(i).calories) }
                }
                if item.later { Button(L("مو الآن")) { pick(nil) }.buttonStyle(.soft) }
            }
            .padding(.horizontal, 20).padding(.top, 34).padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize).font(.lq(16)).foregroundStyle(Color.ink)
        .presentationDetents([.height(height), .large])
        .presentationDragIndicator(.visible).presentationCornerRadius(38).presentationBackground(Color.page)
    }
    private var line: String { item.kcal > 0 ? item.name + L("، ") + model.energy(item.kcal) + " " + model.energyUnit : item.name }
    private func tile(_ i: Int, _ kcal: Double) -> some View {
        let on = got == i, near = model.day == Day.key() && i == model.mealNow
        return Button {
            guard got == nil else { return }
            animate(Motion.bouncy) { got = i }
            Task { if Motion.on { try? await Task.sleep(for: .milliseconds(240)) }; pick(i) }
        } label: {
            VStack(spacing: 2) {
                Plate(Self.art[i % Self.art.count], 66).padding(.bottom, 6)
                Text(model.mealName(i)).lq(16, .semi, .ink).lineLimit(1).minimumScaleFactor(0.7)
                Text(kcal > 0 ? "\(model.energy(kcal)) \(model.energyUnit)" : L("فاضية")).lq(13, .regular, .mute).lineLimit(1)
            }
            .padding(.horizontal, 10).padding(.vertical, 15).frame(maxWidth: .infinity)
            .background(on ? Color.brandSoft : .card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.brand.opacity(on ? 1 : near ? 0.45 : 0), lineWidth: 2) }
            .overlay(alignment: .topTrailing) { Round("check", 26, fill: .brand, tint: .onBrand).scaleEffect(on ? 1 : 0.01).opacity(on ? 1 : 0).padding(12) }
            .scaleEffect(on ? 1.04 : 1)
        }
        .buttonStyle(.press).accessibilityLabel(model.mealName(i)).dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.success, trigger: on) { _, n in n }.rise(i + 1)
    }
}
