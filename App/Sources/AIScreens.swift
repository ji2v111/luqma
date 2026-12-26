import SwiftUI
import LuqmaCore

/// The services the user added, with their keys. They stay in the phone's keychain and never sync.
@MainActor @Observable
final class AIStore {
    private struct Saved: Codable { var on: String?, list: [AIAccount] }
    private(set) var list: [AIAccount] = []
    private var on: String?
    var active: AIAccount? { list.first { $0.id == on } ?? list.first }

    init() {
        if let s = Keychain.get("ai"), let v = try? JSONDecoder().decode(Saved.self, from: Data(s.utf8)) { list = v.list; on = v.on }
        else if let old = Keychain.get() {   // the first versions knew only Claude
            list = [AIAccount(id: "claude", key: old, model: "claude-opus-5-6")]; on = "claude"
            if keep() { Keychain.set(nil) }
        }
    }
    @discardableResult private func keep() -> Bool {
        guard let d = try? JSONEncoder().encode(Saved(on: on, list: list)) else { return false }
        return Keychain.set(list.isEmpty ? nil : String(decoding: d, as: UTF8.self), "ai")
    }
    /// Saving a service also makes it the one in use.
    func save(_ a: AIAccount) -> Bool {
        if let i = list.firstIndex(where: { $0.id == a.id }) { list[i] = a } else { list.append(a) }
        on = a.id
        return keep()
    }
    func use(_ id: String) { on = id; keep() }
    func remove(_ id: String) { list.removeAll { $0.id == id }; if on == id { on = nil }; keep() }
    func clear() { list = []; on = nil; keep(); Keychain.set(nil) }

    struct Reply { var data: Data, status: Int, after: String? }
    /// Sends a request and turns connection trouble into words, the same way for every service.
    nonisolated static func send(_ a: AIAccount, _ r: URLRequest) async throws -> Reply {
        do {
            let (d, resp) = try await URLSession.shared.data(for: r)
            let h = resp as? HTTPURLResponse
            return Reply(data: d, status: h?.statusCode ?? 0, after: h?.value(forHTTPHeaderField: "Retry-After"))
        } catch let e as URLError {
            switch e.code {
            case .cancelled: throw CancellationError()
            case .timedOut: throw AIFailure(.time, a.title)
            case .notConnectedToInternet, .dataNotAllowed, .networkConnectionLost, .internationalRoamingOff: throw AIFailure(.offline, a.title)
            default: throw AIFailure(.blocked, a.title)
            }
        }
    }
}
extension AIFailure {
    /// Anything thrown on the way, as one of our own errors.
    init(any e: Error, _ a: AIAccount) { self = e as? AIFailure ?? AIFailure(.other, a.title) }
}

struct AIBadge: View {
    var id: String, size: CGFloat = 44
    private static let tints: [UInt32] = [0xD97757, 0x10A37F, 0x4B7BEC, 0x6C5CE7, 0x1F2430, 0x4D6BFE, 0xF7801F, 0xE0492F, 0x6A4DF0, 0x16191F, 0x2F6BFF, 0x20808D, 0x39594D, 0x0F6FFF, 0x7B2FF7, 0xF15A29, 0x6FA50A, 0xC98A00, 0x2B5CE6, 0x0C5B45]
    var body: some View {
        let i = AIProvider.all.firstIndex { $0.id == id }, name = i.map { AIProvider.all[$0].name } ?? ""
        Group { if let c = name.first { Text(String(c)).font(.lq(size * 0.44, .bold)) } else { Icon("link", size * 0.44) } }
            .foregroundStyle(.white).frame(width: size, height: size)
            .background(i.flatMap { Self.tints.indices.contains($0) ? Color(hex: Self.tints[$0]) : nil } ?? .brand, in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
            .dynamicTypeSize(.large).accessibilityHidden(true)
    }
}

/// The error, what to do about it, and a countdown when the service says how long to wait.
struct AINotice: View {
    var e: AIFailure, account: AIAccount
    var fixes = true
    var retry: (() -> Void)?
    @State private var until: Date?
    @State private var open = false
    private var icon: String {
        switch e.kind { case .limit, .daily: "timer"; case .offline, .blocked: "cloud-slash"; case .time: "clock"; case .vision: "image"; default: "info" }
    }
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Round(icon, 42, fill: .over.opacity(0.14), tint: .over)
            VStack(alignment: .leading, spacing: 6) {
                Text(e.title).lq(16, .semi, .ink)
                Text(e.text).lq(14, .regular, .mute).lineSpacing(4)
                if let d = e.detail, !d.isEmpty {
                    Button { animate { open.toggle() } } label: { HStack(spacing: 5) { Text(L("رسالة المزود")); Icon(open ? "caret-up" : "caret-down", 13) }.font(.lq(14, .semi)).foregroundStyle(Color.brand).frame(minHeight: 32) }.buttonStyle(.press)
                    if open { Text(verbatim: d).font(.system(size: 13, design: .monospaced)).foregroundStyle(Color.mute).textSelection(.enabled).environment(\.layoutDirection, .leftToRight) }
                }
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    let left = until.map { max(0, Int($0.timeIntervalSince(t.date).rounded(.up))) } ?? 0
                    HStack(spacing: 8) {
                        if let retry, e.canRetry { Button(left > 0 ? L("حاول بعد \(clock(left))") : L("حاول مرة ثانية"), action: retry).buttonStyle(Pill()).disabled(left > 0).opacity(left > 0 ? 0.55 : 1).monospacedDigit() }
                        if fixes, ![.offline, .limit, .busy, .cut].contains(e.kind) { NavigationLink { AISetup(id: account.id) } label: { Text(L("إعدادات المزود")) }.buttonStyle(Pill(fill: .brandSoft, text: .brand)) }
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card(16).rise().accessibilityElement(children: .contain)
        .onAppear { until = e.wait.map { Date().addingTimeInterval($0) } }
        .onChange(of: e) { _, n in until = n.wait.map { Date().addingTimeInterval($0) }; open = false }
    }
    private func clock(_ s: Int) -> String { s >= 3600 ? L("\((s + 3599) / 3600) ساعة") : s >= 60 ? String(format: "%d:%02d", s / 60, s % 60) : L("\(s) ثانية") }
}

private struct Radio: View {
    var on: Bool
    var body: some View {
        Icon("check", 14).foregroundStyle(Color.onBrand).scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0).frame(width: 26, height: 26)
            .background(on ? Color.brand : .clear, in: Circle()).overlay { Circle().strokeBorder(on ? Color.brand : .mute.opacity(0.4), lineWidth: 2) }
    }
}

struct AIView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let mine = model.ai.list, on = model.ai.active?.id, rest = AIProvider.all.filter { p in !mine.contains { $0.id == p.id } }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !mine.isEmpty {
                    Heading(L("مزودوك"))
                    Rows(mine) { a in
                        HStack(spacing: 12) {
                            Button { animate { model.ai.use(a.id) } } label: {
                                HStack(spacing: 12) {
                                    AIBadge(id: a.id)
                                    VStack(alignment: .leading, spacing: 1) { Text(a.title).lq(16, .semi, .ink); Text(verbatim: a.model).lq(13, .regular, .mute).lineLimit(1).truncationMode(.middle) }
                                    Spacer(minLength: 0)
                                    Radio(on: a.id == on)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(Press(scale: 0.98)).accessibilityAddTraits(a.id == on ? .isSelected : [])
                            NavigationLink { AISetup(id: a.id) } label: { Icon("gear", 20).foregroundStyle(Color.mute).frame(width: 40, height: 44) }.buttonStyle(.press).accessibilityLabel(L("إعدادات \(a.title)"))
                        }
                        .padding(.vertical, 9)
                    }
                    Text(L("المختار هو اللي يجاوبك في المدرب ويقرأ صورك.")).lq(13, .regular, .mute).padding(.horizontal, 6)
                }
                Heading(mine.isEmpty ? L("اختر المزود اللي عندك") : L("أضف مزودًا ثانيًا"))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(Array(rest.enumerated()), id: \.element.id) { i, p in
                        NavigationLink { AISetup(id: p.id) } label: {
                            VStack(spacing: 10) { AIBadge(id: p.id, size: 46); Text(p.name.isEmpty ? L("مزود آخر") : p.name).lq(14, .semi, .ink).lineLimit(1).minimumScaleFactor(0.7) }
                                .padding(.horizontal, 6).padding(.vertical, 16).frame(maxWidth: .infinity).background(Color.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                        }
                        .buttonStyle(.press).rise(min(i, 10))
                    }
                }
                Text(L("المفتاح ينحفظ في جهازك فقط، والطلب يروح منه للمزود مباشرة لما تطلب أنت. الاستخدام على حسابك عند المزود.")).lq(13, .regular, .mute).padding(.horizontal, 6)
            }
            .padding(18)
        }
        .background(Color.page).titled(L("الذكاء الاصطناعي")).navigationBarTitleDisplayMode(.inline).sensoryFeedback(.selection, trigger: on)
    }
}

/// Key first; the app checks it, reads the models it may use and picks a good one. The user can pick another.
struct AISetup: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var id: String
    @State private var a: AIAccount
    @State private var models: [String]?
    @State private var busy = false
    @State private var error: AIFailure?
    @State private var find = ""
    @State private var removing = false
    @State private var loaded = false
    init(id: String) { self.id = id; _a = State(initialValue: AIAccount(id: id, key: "")) }

    private var other: Bool { id == "custom" }
    private var old: AIAccount? { model.ai.list.first { $0.id == id } }
    private var clean: AIAccount {
        var x = a
        x.key = a.key.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: #"^[Bb]earer\s+"#, with: "", options: .regularExpression)
        x.model = a.model.trimmingCharacters(in: .whitespaces)
        if other { x.name = a.name?.trimmingCharacters(in: .whitespaces); x.base = a.base?.trimmingCharacters(in: .whitespaces) }
        return x
    }
    private func part(_ k: WritableKeyPath<AIAccount, String>) -> Binding<String> { Binding(get: { a[keyPath: k] }, set: { v in if v != a[keyPath: k] { a[keyPath: k] = v; models = nil; error = nil } }) }
    private func part(_ k: WritableKeyPath<AIAccount, String?>) -> Binding<String> { Binding(get: { a[keyPath: k] ?? "" }, set: { v in if v != a[keyPath: k] ?? "" { a[keyPath: k] = v; models = nil; error = nil } }) }

    var body: some View {
        let p = a.provider
        LQForm {
            Section {
                VStack(spacing: 14) {
                    AIBadge(id: id, size: 84).rise()
                    Text(other ? L("أي خدمة تتكلم بصيغة OpenAI: سيرفرك الخاص أو مزود ما هو بالقائمة.") : L("انسخ مفتاحك من حسابك في \(p.name) والصقه هنا.")).lq(15, .regular, .mute).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
            Section {
                if other {
                    TextField(L("اسم المزود"), text: part(\.name))
                    TextField("", text: part(\.base), prompt: Text(verbatim: "https://…/v1").foregroundStyle(Color.mute)).keyboardType(.URL).code().accessibilityLabel(L("عنوان API"))
                }
                SecureField(L("المفتاح"), text: part(\.key)).code()
                if let u = URL(string: p.keys), !p.keys.isEmpty { Link(destination: u) { HStack { Icon("link", 19); Text(L("افتح صفحة المفاتيح")).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) } }
                if models == nil {
                    Button { Task { await check() } } label: { HStack { if busy { Loader(size: 24) } else { Icon("check", 19) }; Text(L("تحقق من المفتاح")).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) }
                        .disabled(busy || (other ? clean.base?.isEmpty != false : clean.key.isEmpty))
                }
            }
            if let error { AINotice(e: error, account: clean, fixes: false) { Task { if models == nil { await check() } else { await save() } } }.listRowInsets(EdgeInsets()) }
            if let models { pickModel(models) }
            if old != nil { Section { Button(L("حذف المفتاح"), role: .destructive) { removing = true }.action(.over) } }
        }
        .titled(p.name.isEmpty ? L("مزود آخر") : p.name, draft: true).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if models != nil {
                Button { Task { await save() } } label: { if busy { Loader(look: .plain(.onBrand)) } else { Text(L("جرّبه واحفظ")) } }.buttonStyle(.primary).disabled(busy || clean.model.isEmpty)
                    .padding(.horizontal, 18).padding(.vertical, 8).transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .confirmationDialog(L("نحذف مفتاح \(a.title) من جهازك؟"), isPresented: $removing, titleVisibility: .visible) { Button(L("حذف المفتاح"), role: .destructive) { model.ai.remove(id); dismiss() } }
        .task { if !loaded { loaded = true; if let old { a = old; await check() } } }
    }
    @ViewBuilder private func pickModel(_ all: [String]) -> some View {
        let q = find.trimmingCharacters(in: .whitespaces), hits = all.filter { q.isEmpty || $0.localizedCaseInsensitiveContains(q) }
        // The chosen one stays in sight even when the search or the length of the list would hide it.
        let top = Array(hits.prefix(30)), shown = a.model.isEmpty || top.contains(a.model) ? top : [a.model] + top
        Section {
            if all.isEmpty { TextField(L("اسم النموذج"), text: $a.model).code() }
            else {
                if all.count > 8 { TextField(L("ابحث باسم النموذج"), text: $find).code() }
                ForEach(shown, id: \.self) { m in
                    Button { animate { a.model = m } } label: { HStack { Text(verbatim: m).lq(15, .medium, .ink).lineLimit(1).truncationMode(.middle); Spacer(); Radio(on: m == a.model) }.contentShape(Rectangle()) }
                        .accessibilityAddTraits(m == a.model ? .isSelected : [])
                }
                if hits.count > 30 { Text(L("اكتب جزء من الاسم لتشوف الباقي.")).lq(14, .regular, .mute) }
            }
        } header: { HStack { Text(L("النموذج")); Spacer(); if !all.isEmpty { Text(L("\(all.count) متاح")) } } } footer: { Text(L("لقراءة الصور اختر نموذجًا يدعمها.")).font(.lq(13)) }
    }
    private func check() async {
        let c = clean
        busy = true; error = nil
        defer { busy = false }
        do {
            let r = try await AIStore.send(c, AI.models(c)), list = try AI.models(c, r.data, status: r.status, after: r.after)
            guard c.key == clean.key, c.base == clean.base else { return }
            animate { models = list }
            if a.model.isEmpty || !list.contains(a.model), let best = AI.suggested(c, list) { a.model = best }
        } catch is CancellationError {} catch let e as AIFailure {
            // Some services have no list of models: the user types the name instead.
            animate { if e.kind == .model || (other && e.kind == .other) { models = [] } else { error = e } }
        } catch { self.error = AIFailure(any: error, c) }
    }
    private func save() async {
        let c = clean
        busy = true; error = nil
        defer { busy = false }
        do {
            let r = try await AIStore.send(c, AI.test(c))
            _ = try AI.text(c, r.data, status: r.status, after: r.after)
            guard model.ai.save(c) else { model.alert = L("ما قدرنا نحفظ المفتاح."); return }
            model.show(L("\(c.title.isEmpty ? L("المزود") : c.title) جاهز")); dismiss()
        } catch is CancellationError {} catch { animate { self.error = AIFailure(any: error, c) } }
    }
}
private extension View {
    /// Keys, addresses and model names read left to right and must not be corrected.
    func code() -> some View { textInputAutocapitalization(.never).autocorrectionDisabled().environment(\.layoutDirection, .leftToRight) }
}
