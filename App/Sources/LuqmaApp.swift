import SwiftUI
import LuqmaCore

@main
struct LuqmaApp: App {
    @State private var model: Result<AppModel, Error>
    @AppStorage("lang") private var lang = Prefs.systemLanguage
    @AppStorage("theme") private var theme = 0

    init() {
        Prefs.applyLanguage(UserDefaults.standard.string(forKey: "lang") ?? Prefs.systemLanguage)
        Prefs.applyFonts()
        if Motion.still { UIView.setAnimationsEnabled(false) }
        _model = State(initialValue: Result { try AppModel.launch() })
    }
    var body: some Scene {
        WindowGroup {
            Group {
                switch model {
                case .success(let m): first.environment(m)
                case .failure(let e): Empty(icon: "info", title: L("تعذر فتح البيانات"), text: e.localizedDescription.undotted)
                }
            }
            .id(lang)
            .environment(\.locale, .app)
            .environment(\.calendar, Day.calendar)
            .environment(\.layoutDirection, lang == "en" ? .leftToRight : .rightToLeft)
            .font(.lq(16)).foregroundStyle(Color.ink).tint(.brand)
            .onAppear { Prefs.applyTheme(theme) }
            .onChange(of: theme) { _, t in Prefs.applyTheme(t) }
            .onChange(of: lang) { if case .success(let m) = model { m.shared.show() } }
        }
    }
}

private extension LuqmaApp {
    @ViewBuilder var first: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-loader") { LoaderBoard() } else { RootView() }
        #else
        RootView()
        #endif
    }
}

/// Language and appearance, which the user can change at any time.
@MainActor enum Prefs {
    /// The recipes that ship beside the first ones, a line for each.
    static let recipeBook = Bundle.main.url(forResource: "recipes", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    static let systemLanguage = (Locale.preferredLanguages.first ?? "ar").hasPrefix("ar") ? "ar" : "en"
    static func applyLanguage(_ l: String) {
        if Lang.table.isEmpty, let u = Bundle.main.url(forResource: "en", withExtension: "json"), let d = try? Data(contentsOf: u) {
            Lang.table = (try? JSONDecoder().decode([String: String].self, from: d)) ?? [:]
            Catalog.learnEnglish(recipeBook)
        }
        Lang.isEnglish = l == "en"
        UIView.appearance().semanticContentAttribute = Lang.isEnglish ? .forceLeftToRight : .forceRightToLeft
    }
    static func setLanguage(_ l: String) {
        applyLanguage(l)
        UserDefaults.standard.set(l, forKey: "lang")
        UserDefaults.standard.set([l], forKey: "AppleLanguages")   // for the system's own prompts after the next launch
    }
    static func applyTheme(_ t: Int) {
        for case let s as UIWindowScene in UIApplication.shared.connectedScenes {
            for w in s.windows { UIView.transition(with: w, duration: 0.35, options: .transitionCrossDissolve) { w.overrideUserInterfaceStyle = [.unspecified, .light, .dark][min(max(t, 0), 2)] } }
        }
    }
    static func applyFonts() {
        func f(_ n: String, _ s: CGFloat) -> UIFont { UIFont(name: "LuqmaAlexandria-" + n, size: s) ?? .systemFont(ofSize: s) }
        UINavigationBar.appearance().titleTextAttributes = [.font: f("SemiBold", 17)]
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: f("Bold", 27)]
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: f("SemiBold", 15)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: f("Medium", 14)], for: .normal)
    }
}

enum Tab: Hashable { case today, plan, progress, coach }

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var adding = false

    var body: some View {
        ZStack {
            Color.page.ignoresSafeArea()
            if model.isSetUp { tabs.transition(.opacity) } else { OnboardingView().transition(.opacity) }
        }
        .animation(Motion.on ? .easeInOut(duration: 0.4) : nil, value: model.isSetUp)
        .feedback()
    }

    private var tabs: some View {
        @Bindable var model = model
        return GeometryReader { g in
            let low = g.safeAreaInsets.bottom > 0 ? 10.0 : -12.0
            ZStack(alignment: .bottom) {
                TabView(selection: $model.tab) {
                    Group {
                        TodayView().tag(Tab.today)
                        PlanView().tag(Tab.plan)
                        ProgressTab().tag(Tab.progress)
                        CoachView().tag(Tab.coach)
                    }
                    .toolbar(.hidden, for: .tabBar)
                }
                Group {
                    FloatingBar(tab: $model.tab)
                    if adding { AddMenu { s in close { model.sheet = s } }.transition(.opacity) }
                    plus
                }
                .offset(y: low).opacity(model.covered > 0 ? 0 : 1).offset(y: model.covered > 0 ? 130 : 0)
                .animation(Motion.on ? Motion.spring : nil, value: model.covered > 0)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .popup(item: $model.sheet) { SheetView(sheet: $0) }
        .onAppear { model.covered = 0 }
        .task { model.retune(); await Steps.shared.sync(model) }
        .onChange(of: phase) { old, p in
            guard p == .active else { return }
            // After midnight, move from "yesterday's today" to the new day.
            if model.day == Day.add(Day.key(), -1), old == .background { model.day = Day.key() }
            model.retune(); model.cloud.soonSync(0.5); model.shared.run()
            Task { await Steps.shared.sync(model) }
        }
    }

    /// Turns into the menu's close button.
    private var plus: some View {
        Button { animate(Motion.bouncy) { adding.toggle() } } label: {
            Icon("plus", 25).rotationEffect(.degrees(adding ? 135 : 0)).foregroundStyle(adding ? Color(hex: 0x0C5B45) : .onBrand)
                .frame(width: 58, height: 58).background(adding ? .white : Color.brand, in: Circle())
                .shadow(color: Color.brand.opacity(adding ? 0 : 0.4), radius: 10, y: 6)
        }
        .buttonStyle(Press(scale: 0.88)).padding(.bottom, 5)
        .sensoryFeedback(.impact(weight: .medium), trigger: adding)
        .accessibilityLabel(adding ? L("إغلاق") : L("تسجيل"))
    }
    private func close(_ then: @escaping () -> Void) { animate { adding = false }; then() }
}

struct FloatingBar: View {
    @Binding var tab: Tab
    @Namespace private var ns
    var body: some View {
        HStack(spacing: 0) {
            item(.today, "sun-horizon", L("اليوم")); item(.plan, "fork-knife", L("الخطة"))
            Color.clear.frame(maxWidth: .infinity)
            item(.progress, "chart-line-up", L("التقدم")); item(.coach, "sparkle", L("المدرب"))
        }
        .frame(height: 68)
        .background { Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill(Color.card.opacity(0.84))).shadow(color: .black.opacity(0.16), radius: 17, y: 10) }
        .padding(.horizontal, 18).dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: tab)
    }
    private func item(_ t: Tab, _ icon: String, _ name: String) -> some View {
        let on = t == tab
        return Button { animate { tab = t } } label: {
            VStack(spacing: 3) {
                Icon(icon, 23).scaleEffect(on ? 1.12 : 1)
                Text(name).font(.lq(11, on ? .semi : .medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(on ? Color.brand : .mute).frame(maxWidth: .infinity, minHeight: 60)
        }
        .buttonStyle(Press(scale: 0.88)).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct AddMenu: View {
    var pick: (Sheet) -> Void
    @State private var open = Motion.still
    var body: some View {
        let main: [(String, String, UInt32, UInt32, Sheet)] = [
            ("magnifying-glass", L("بحث"), 0xFFFFFF, 0x0C5B45, .logFood(meal: nil)), ("camera", L("صوّر وجبتك"), 0xFFC45C, 0x4A2C00, .mealScan(meal: nil)),
            ("barcode", L("باركود"), 0xFFB3A0, 0x5D1A10, .barcode(meal: nil)), ("microphone", L("قلها بصوتك"), 0xBDEBD3, 0x0A4131, .voice(meal: nil))]
        let more: [(String, String, Sheet)] = [("lightning", L("سريعة"), .quickAdd(meal: nil)), ("drop", L("ماء"), .water), ("scales", L("وزن"), .weight), ("person-simple-run", L("تمرين"), .exercise), ("timer", L("صيام"), .fasting)]
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            Text(L("وش تبي تسجل؟")).lq(30, .bold, .white).minimumScaleFactor(0.7).lineLimit(1).padding(.bottom, 24).step(open, 0)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(main.indices, id: \.self) { i in
                    let t = main[i]
                    Button { pick(t.4) } label: {
                        VStack(alignment: .leading) { Icon(t.0, 30); Spacer(); Text(t.1).lq(17, .semi, Color(hex: t.3)).lineLimit(1).minimumScaleFactor(0.7) }
                            .foregroundStyle(Color(hex: t.3)).padding(18).frame(maxWidth: .infinity, minHeight: 122, alignment: .leading)
                            .background(Color(hex: t.2), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                    }
                    .buttonStyle(.press).accessibilityLabel(t.1).step(open, i + 2)
                }
            }
            Button { pick(.productPhoto(meal: nil, barcode: "")) } label: {
                HStack(spacing: 12) {
                    Icon("image", 24)
                    Text(L("صوّر ملصق منتج ويقراه Claude")).font(.lq(15, .semi)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(); Icon(Icon.forward, 16)
                }
                .padding(.horizontal, 18).frame(minHeight: 56).background(.white.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.press).padding(.top, 12).step(open, 6)
            HStack(alignment: .top) {
                ForEach(more.indices, id: \.self) { i in
                    if i > 0 { Spacer() }
                    Button { pick(more[i].2) } label: {
                        VStack(spacing: 8) { Icon(more[i].0, 25).frame(width: 58, height: 58).background(.white.opacity(0.14), in: Circle()); Text(more[i].1).font(.lq(13, .medium)).lineLimit(1).minimumScaleFactor(0.7) }
                    }
                    .buttonStyle(Press(scale: 0.88)).accessibilityLabel(more[i].1).step(open, 7 + i)
                }
            }
            .padding(.top, 24)
        }
        .foregroundStyle(.white).padding(.horizontal, 24).padding(.bottom, 116)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .background {
            LinearGradient(colors: [Color(hex: 0x073025).opacity(0.88), Color(hex: 0x05221B).opacity(0.97)], startPoint: .top, endPoint: .bottom)
                .background(.ultraThinMaterial).padding(.vertical, -120).ignoresSafeArea()
        }
        .accessibilityAddTraits(.isModal)
        .onAppear { if !open { open = Motion.on ? false : true; DispatchQueue.main.async { open = true } } }
    }
}
private extension View {
    /// Tiles spring up one after another.
    func step(_ open: Bool, _ i: Int) -> some View {
        scaleEffect(open ? 1 : 0.82).opacity(open ? 1 : 0).offset(y: open ? 0 : 36)
            .animation(Motion.on ? .spring(response: 0.45, dampingFraction: 0.72).delay(Double(i) * 0.03) : nil, value: open)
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
            case .mealScan(let m): PhotoView(kind: "meal", meal: m)
            case .productPhoto(let m, let code): PhotoView(kind: "product", meal: m, barcode: code)
            case .quickAdd(let m): QuickAddView(meal: m)
            case .water: WaterView()
            case .weight: MeasureEntryView(kind: .weight)
            case .exercise: ExerciseView()
            case .fasting: FastingView()
            case .glp1: GLP1View()
            case .sync: SyncSheet()
            case .advanced: AdvancedView().toolbar { CloseButton() }
            }
        }
        .font(.lq(16)).foregroundStyle(Color.ink)
        .presentationDetents(sheet == .sync ? [.height(500), .large] : [.large]).presentationCornerRadius(38).presentationBackground(Color.page)
        .presentationDragIndicator(sheet == .sync ? .visible : .hidden)
        .feedback()
    }
}

/// Appearance and language: the same two buttons at the end of the bar on every page.
struct LookButtons: View {
    /// Inside a navigation bar, which draws its own background.
    var bare = false
    /// The page holds something typed that a new language would drop, because the pages are built again.
    var draft = false
    @AppStorage("theme") private var theme = 0
    @State private var asking = false
    private var dark: Bool { theme == 2 || (theme == 0 && UIScreen.main.traitCollection.userInterfaceStyle == .dark) }
    var body: some View {
        if bare { buttons } else { buttons.padding(.horizontal, 3).glass(Capsule()) }
    }
    private var buttons: some View {
        HStack(spacing: 0) {
            Button { theme = dark ? 1 : 2 } label: { Icon(dark ? "sun-horizon" : "moon-stars", 20).frame(width: 38, height: 44).contentShape(Rectangle()) }
                .buttonStyle(.press).accessibilityLabel(dark ? L("الوضع الفاتح") : L("الوضع الداكن"))
            Button { if draft { asking = true } else { flip() } } label: { Text(Lang.isEnglish ? "ع" : "EN").font(.lq(14, .bold)).frame(width: 38, height: 44).contentShape(Rectangle()) }
                .buttonStyle(.press).accessibilityLabel(Lang.isEnglish ? "العربية" : "English")
        }
        .fixedSize().dynamicTypeSize(...DynamicTypeSize.large).sensoryFeedback(.selection, trigger: theme)
        .alert(L("تغيير اللغة يقفل هالصفحة، واللي ما حفظته يروح"), isPresented: $asking) {
            Button(L("غيّر اللغة"), role: .destructive, action: flip)
            Button(L("إلغاء"), role: .cancel) {}
        }
    }
    private func flip() { Prefs.setLanguage(Lang.isEnglish ? "ar" : "en") }
}
extension View {
    /// A page's title, with the look buttons beside it.
    func titled(_ t: String, draft: Bool = false) -> some View {
        navigationTitle(t).toolbar { ToolbarItem(placement: .topBarTrailing) { LookButtons(bare: true, draft: draft) } }
    }
}

struct CloseButton: ToolbarContent {
    @Environment(\.dismiss) private var dismiss
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Icon("x", 18) }.accessibilityLabel(L("إغلاق")) }
    }
}
/// A pushed page inside a tab: the floating bar slides away.
struct Covers: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View { content.onAppear { model.covered += 1 }.onDisappear { model.covered = max(0, model.covered - 1) } }
}
extension View { func covers() -> some View { modifier(Covers()) } }

/// Shows the model's toast and alert on whichever sheet is on top; a view under a sheet cannot present an alert.
struct Feedback: ViewModifier {
    @Environment(AppModel.self) private var model
    @State private var level = 0
    func body(content: Content) -> some View {
        let top = level == model.layers
        content
            .overlay(alignment: .top) {
                if top, let t = model.toast {
                    HStack(spacing: 10) {
                        Icon(model.undo == nil ? "check" : "trash", 18).foregroundStyle(Color(hex: model.undo == nil ? 0x8FE0BD : 0xFFB3A0)); Text(t).font(.lq(14, .semi)).foregroundStyle(.white).lineLimit(2)
                        if model.undo != nil { Button { model.undo?() } label: { Text(L("تراجع")).font(.lq(14, .bold)).foregroundStyle(.white).padding(.horizontal, 13).frame(minHeight: 36).background(.white.opacity(0.16), in: Capsule()) }.buttonStyle(.press).padding(.trailing, -8).padding(.vertical, -5) }
                    }
                        .padding(.horizontal, 18).padding(.vertical, 12).background(Color(hex: model.undo == nil ? 0x0A3A2C : 0x571B30), in: Capsule())
                        .shadow(color: .black.opacity(0.2), radius: 14, y: 6).padding(.top, 8).padding(.horizontal, 24)
                        .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .animation(Motion.on ? Motion.bouncy : nil, value: model.toast)
            .alert(L("تنبيه"), isPresented: Binding(get: { top && model.alert != nil }, set: { if !$0 { model.alert = nil } })) {
                Button(L("حسنًا"), role: .cancel) {}
            } message: { Text(model.alert ?? "") }
            .onAppear { if level == 0 { model.layers += 1; level = model.layers } }
            .onDisappear { if level > 0 { model.layers -= 1; level = 0 } }
    }
}
extension View { func feedback() -> some View { modifier(Feedback()) } }
