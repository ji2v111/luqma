import SwiftUI
import LuqmaCore

@main
struct LuqmaApp: App {
    @State private var model = Result { try AppModel.launch() }
    var body: some Scene {
        WindowGroup {
            Group {
                switch model {
                case .success(let m): RootView().environment(m)
                case .failure(let e): Empty(icon: "exclamationmark.triangle", title: "تعذر فتح البيانات", text: e.localizedDescription)
                }
            }
            .environment(\.locale, arabic)
            .environment(\.calendar, Day.calendar)
            .environment(\.layoutDirection, .rightToLeft)
            .tint(.brand)
        }
    }
}

enum Tab: Hashable { case today, plan, add, progress, coach }

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var tab = Tab.today
    @State private var adding = false
    @State private var next: Sheet?

    var body: some View {
        Group {
            if model.isSetUp { tabs } else { OnboardingView() }
        }
        .feedback()
    }

    private var tabs: some View {
        @Bindable var model = model
        // The + tab opens the logging menu and never becomes the selected tab.
        let selection = Binding(get: { tab }, set: { new in if new == .add { adding = true } else { tab = new } })
        return TabView(selection: selection) {
            TodayView().tabItem { Label("اليوم", systemImage: "sun.max") }.tag(Tab.today)
            PlanView().tabItem { Label("الخطة", systemImage: "fork.knife") }.tag(Tab.plan)
            Color.page.tabItem { Label("تسجيل", systemImage: "plus.circle.fill") }.tag(Tab.add)
            ProgressTab().tabItem { Label("التقدم", systemImage: "chart.line.uptrend.xyaxis") }.tag(Tab.progress)
            CoachView().tabItem { Label("المدرب", systemImage: "bubble.left.and.text.bubble.right") }.tag(Tab.coach)
        }
        .sheet(isPresented: $adding, onDismiss: { if let n = next { next = nil; model.sheet = n } }) {
            AddMenu { next = $0; adding = false }.presentationDetents([.medium, .large])
        }
        .sheet(item: $model.sheet) { SheetView(sheet: $0) }
        .task { await Steps.shared.sync(model) }
        .onChange(of: phase) { old, p in
            if p == .active {
                // After midnight, move from "yesterday's today" to the new day.
                if model.day == Day.add(Day.key(), -1), old == .background { model.day = Day.key() }
                Task { await Steps.shared.sync(model) }
            }
        }
    }
}

struct AddMenu: View {
    @Environment(AppModel.self) private var model
    var pick: (Sheet) -> Void
    var body: some View {
        let m = model.mealNow
        let main: [(String, String, Sheet)] = [("تسجيل أكل", "magnifyingglass", .logFood(meal: m)), ("مسح باركود", "barcode.viewfinder", .barcode(meal: m)),
                                               ("تسجيل صوتي", "mic", .voice(meal: m)), ("تصوير الوجبة", "camera", .mealScan(meal: m))]
        let more: [(String, String, Sheet)] = [("إضافة سريعة", "bolt", .quickAdd(meal: m)), ("ماء", "drop", .water), ("وزن", "scalemass", .weight),
                                               ("تمرين", "figure.run", .exercise), ("صيام", "timer", .fasting)]
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("وش تبي تسجل؟").font(.title2.bold())
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(main, id: \.0) { i in
                        Button { pick(i.2) } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                Image(systemName: i.1).font(.title2)
                                Text(i.0).font(.headline)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                            .background(Color.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }
                }
                VStack(spacing: 0) {
                    ForEach(more, id: \.0) { i in
                        Button { pick(i.2) } label: {
                            Label(i.0, systemImage: i.1).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
                        }
                        .foregroundStyle(.primary)
                        if i.0 != more.last?.0 { Divider() }
                    }
                }
            }
            .padding(20)
        }
    }
}

struct SheetView: View {
    var sheet: Sheet
    var body: some View {
        NavigationStack {
            switch sheet {
            case .logFood(let m): FoodSearchView(meal: m)
            case .barcode(let m): BarcodeView(meal: m)
            case .voice(let m): VoiceView(meal: m)
            case .mealScan(let m): MealScanView(meal: m)
            case .quickAdd(let m): QuickAddView(meal: m)
            case .water: WaterView()
            case .weight: MeasureEntryView(kind: .weight)
            case .exercise: ExerciseView()
            case .fasting: FastingView()
            case .glp1: GLP1View()
            }
        }
        .feedback()
    }
}

struct CloseButton: ToolbarContent {
    var dismiss: DismissAction
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } }
    }
}

/// Shows the model's toast and alert on whichever sheet is on top; a view under a sheet cannot present an alert.
struct Feedback: ViewModifier {
    @Environment(AppModel.self) private var model
    @State private var level = 0
    func body(content: Content) -> some View {
        let top = level == model.layers
        content
            .overlay(alignment: .top) {
                if top, let t = model.toast {
                    Label(t, systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule()).padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.3), value: model.toast)
            .alert("تنبيه", isPresented: Binding(get: { top && model.alert != nil }, set: { if !$0 { model.alert = nil } })) {
                Button("حسنًا", role: .cancel) {}
            } message: { Text(model.alert ?? "") }
            .onAppear { if level == 0 { model.layers += 1; level = model.layers } }
            .onDisappear { if level > 0 { model.layers -= 1; level = 0 } }
    }
}
extension View { func feedback() -> some View { modifier(Feedback()) } }
