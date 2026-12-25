import SwiftUI
import LuqmaCore

struct WaterView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var custom = 0.0
    var body: some View {
        let s = model.summary(), cup = model.settings.cupMl
        Form {
            Section {
                VStack(spacing: 8) {
                    ZStack { Ring(value: s.log.waterMl, goal: model.settings.waterGoalMl, color: .water, width: 14)
                        VStack { Text(Fmt.int(s.log.waterMl)).font(.largeTitle.bold().monospacedDigit()); Text("من \(Fmt.int(model.settings.waterGoalMl)) مل").foregroundStyle(.secondary) } }
                    .frame(width: 180, height: 180)
                }
                .frame(maxWidth: .infinity)
            }
            Section("إضافة") { ForEach([cup, 330, 500, 1000], id: \.self) { v in Button("+ \(Fmt.int(v)) مل" + (v == cup ? " (كوب)" : "")) { add(v) } } }
            Section { NumberField(title: "كمية أخرى", value: $custom, unit: "مل"); Button("أضف الكمية") { add(custom) }.disabled(custom <= 0) }
            Button("تصفير ماء اليوم", role: .destructive) { add(-s.log.waterMl) }.disabled(s.log.waterMl == 0)
        }
        .navigationTitle("الماء").navigationBarTitleDisplayMode(.inline).toolbar { CloseButton(dismiss: dismiss) }
    }
    private func add(_ v: Double) { let d = model.day; model.change { try $0.updateLog(d) { $0.waterMl = max(0, $0.waterMl + v) } } }
}

struct ExerciseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var text = ""
    private func ok(_ s: String) -> Bool { text.isEmpty || TextNorm.fold(s).contains(TextNorm.fold(text)) }
    var body: some View {
        List {
            Picker("النوع", selection: $tab) { Text("كارديو").tag(0); Text("مقاومة").tag(1); Text("جداول").tag(2) }.pickerStyle(.segmented).listRowSeparator(.hidden)
            if tab < 2 {
                let recent = recents(tab == 0)
                if text.isEmpty, !recent.isEmpty { Section("آخر تمارينك") { ForEach(recent) { e in NavigationLink(e.name) { ExerciseForm(e: e, met: met(e)) { dismiss() } } } } }
                Section {
                    if tab == 0 { ForEach(Exercises.cardio.filter { ok($0.name) }) { a in NavigationLink(a.name) { form(a.name, true, a.met) } } }
                    else { ForEach(Exercises.strength.filter(ok), id: \.self) { n in NavigationLink(n) { form(n, false, nil) } } }
                    NavigationLink { form(text, tab == 0, nil) } label: { Label("تمرين مخصص", systemImage: "plus") }
                }
            } else { routines }
        }
        .searchable(text: $text, prompt: "ابحث عن تمرين")
        .navigationTitle("تسجيل تمرين").navigationBarTitleDisplayMode(.inline).toolbar { CloseButton(dismiss: dismiss) }
    }
    private func met(_ e: ExerciseEntry) -> Double? { Exercises.cardio.first { $0.name == e.name }?.met }
    private func form(_ n: String, _ cardio: Bool, _ met: Double?) -> some View {
        ExerciseForm(e: ExerciseEntry(date: model.day, name: n, isCardio: cardio, minutes: cardio ? 30 : 0, sets: cardio ? 0 : 3, reps: cardio ? 0 : 10), met: met) { dismiss() }
    }
    private func recents(_ cardio: Bool) -> [ExerciseEntry] {
        var seen = Set<String>()
        return Array(model.read([ExerciseEntry]()) { try $0.store.all(ExerciseEntry.self) }.reversed().filter { $0.isCardio == cardio && seen.insert($0.name).inserted }.prefix(6))
    }
    @ViewBuilder private var routines: some View {
        let list = model.read([Routine]()) { try $0.store.all(Routine.self) }.filter { ok($0.name) }
        let today = model.summary().exercises
        if list.isEmpty { Text("سجّل تمارين يومك ثم احفظها كجدول عشان تعيدها بضغطة.").foregroundStyle(.secondary) }
        ForEach(list) { r in
            Button {
                let d = model.day
                if model.change("انضاف جدول \(r.name)", { j in try j.store.save(all: r.exercises.map { var e = $0; e.id = newID(); e.date = d; return e }) }) { dismiss() }
            } label: { VStack(alignment: .leading) { Text(r.name); Text(r.exercises.map(\.name).joined(separator: "، ")).font(.footnote).foregroundStyle(.secondary) } }
            .foregroundStyle(.primary)
            .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(r) } } }
        }
        if !today.isEmpty { Button("احفظ تمارين اليوم كجدول", systemImage: "square.and.arrow.down") {
            model.change("انحفظ الجدول") { try $0.store.save(Routine(name: "جدول \(dayTitle(model.day))", exercises: today)) } } }
    }
}

struct ExerciseForm: View {
    @Environment(AppModel.self) private var model
    @State var e: ExerciseEntry
    var met: Double?
    var done: () -> Void
    @State private var sets = 0.0
    @State private var reps = 0.0
    @State private var load = 0.0
    var body: some View {
        Form {
            TextField("اسم التمرين", text: $e.name)
            if e.isCardio {
                NumberField(title: "المدة", value: $e.minutes, unit: "دقيقة"); NumberField(title: "السعرات المحروقة", value: $e.calories, unit: "سعرة")
                if met != nil { Text("السعرات محسوبة من وزنك والمدة، وتقدر تعدلها حسب جهازك.").font(.footnote).foregroundStyle(.secondary) }
            } else {
                NumberField(title: "المجموعات", value: $sets); NumberField(title: "التكرارات", value: $reps); NumberField(title: "الوزن", value: $load, unit: model.weightUnit)
                Text("تمارين المقاومة ما تزيد هدف السعرات.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(e.isCardio ? "كارديو" : "مقاومة").navigationBarTitleDisplayMode(.inline)
        .onAppear { sets = Double(e.sets); reps = Double(e.reps); load = model.weightValue(e.weightKg); if e.calories == 0 { estimate() } }
        .onChange(of: e.minutes) { _, _ in estimate() }
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("حفظ") {
            var x = e; x.id = newID(); x.date = model.day; x.sets = Int(min(sets, 999)); x.reps = Int(min(reps, 9999)); x.weightKg = model.kilograms(load)
            if model.change("انحفظ التمرين", { try $0.store.save(x) }) { done() }
        }.disabled(e.name.trimmingCharacters(in: .whitespaces).isEmpty || (e.isCardio ? e.minutes <= 0 : sets <= 0)) } }
    }
    private func estimate() {
        guard let met else { return }
        let w = model.read(70) { try $0.weight(on: model.day) }
        e.calories = GoalMath.exerciseCalories(met: met, weightKg: w, minutes: e.minutes).rounded()
    }
}

// MARK: Fasting

struct FastingCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Card("الصيام المتقطع", action: ("فتح", { model.sheet = .fasting })) {
            if let f = model.read(nil, { try $0.activeFast() }) {
                TimelineView(.periodic(from: .now, by: 60)) { t in
                    HStack { Text("صايم من \(Fmt.num(f.hours(now: t.date))) ساعة").font(.headline); Spacer(); Text("الهدف \(Fmt.num(f.goalHours))").foregroundStyle(.secondary) }
                    Bar(value: f.hours(now: t.date), goal: f.goalHours, color: .brand)
                }
            } else { Text("ما فيه صيام شغال").foregroundStyle(.secondary) }
        }
    }
}

struct FastingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let active = model.read(nil) { try $0.activeFast() }
        Form {
            if let f = active {
                Section {
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        let s = Int(max(0, t.date.timeIntervalSince(f.start)))
                        VStack(spacing: 6) {
                            ZStack { Ring(value: Double(s) / 3600, goal: f.goalHours, color: .brand, width: 14)
                                VStack { Text(String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)).font(.title.bold().monospacedDigit()); Text(f.reached(now: t.date) ? "وصلت هدفك" : "الهدف \(Fmt.num(f.goalHours)) ساعة").foregroundStyle(.secondary) } }
                            .frame(width: 200, height: 200)
                            Text("ينتهي \(f.start.addingTimeInterval(f.goalHours * 3600).ar(.dateTime.weekday(.wide).hour().minute()))").foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    DatePicker("بداية الصيام", selection: Binding(get: { f.start }, set: { d in var x = f; x.start = d; save(x) }), in: ...Date())
                }
                Button("إنهاء الصيام") { var x = f; x.end = Date(); save(x) }.frame(maxWidth: .infinity)
            } else {
                Section {
                    Picker("النمط", selection: Binding(get: { model.settings.fastingHours }, set: { v in model.set { $0.fastingHours = v } })) {
                        ForEach([12.0, 14, 16, 18], id: \.self) { Text("\(Fmt.num($0)):\(Fmt.num(24 - $0))").tag($0) } }.pickerStyle(.segmented)
                    Button("ابدأ الصيام الآن") { save(Fast(start: Date(), goalHours: model.settings.fastingHours)); model.set { $0.showFasting = true } }.frame(maxWidth: .infinity)
                } footer: { Text("الصيام ما يناسب الحوامل والمرضعات ومرضى السكري ومن عنده اضطراب أكل إلا بعد استشارة الطبيب.") }
            }
            let past = model.read([Fast]()) { try $0.store.all(Fast.self) }.filter { $0.end != nil }.reversed()
            if !past.isEmpty { Section("السجل") { ForEach(Array(past.prefix(30))) { f in
                LabeledContent { Text("\(Fmt.num(f.hours())) ساعة").foregroundStyle(f.reached(now: f.end!) ? Color.brand : .secondary) } label: { Text(f.start.ar(.dateTime.weekday(.wide).day().month())) }
                    .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(f) } } } } } }
        }
        .navigationTitle("الصيام المتقطع").navigationBarTitleDisplayMode(.inline).toolbar { CloseButton(dismiss: dismiss) }
    }
    private func save(_ f: Fast) {
        if model.change(nil, { try $0.store.save(f) }) { Reminders.fast(endsAt: f.end == nil ? f.start.addingTimeInterval(f.goalHours * 3600) : nil) }
    }
}

// MARK: GLP-1

struct GLP1Card: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Card("إبر GLP-1", action: ("فتح", { model.sheet = .glp1 })) {
            if let d = model.read([Dose](), { try $0.store.all(Dose.self) }).max(by: { $0.at < $1.at }) {
                Text("آخر جرعة: \(d.medication) \(d.amount)، \(d.at.ar(.dateTime.weekday(.wide).day().month()))")
            } else { Text("ما سجلت جرعات").foregroundStyle(.secondary) }
        }
    }
}

struct GLP1View: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var at = Date()
    @State private var med = ""
    @State private var amount = ""
    @State private var site = "البطن"
    @State private var symptom = "غثيان"
    @State private var severity = 1
    var body: some View {
        let doses = model.read([Dose]()) { try $0.store.all(Dose.self) }.sorted { $0.at > $1.at }
        let sym = model.read([Symptom]()) { try $0.store.between(Symptom.self, Day.add(Day.key(), -30), Day.key()) }.reversed()
        Form {
            Section {
                TextField("اسم الدواء", text: $med); TextField("الجرعة كما وصفها الطبيب", text: $amount)
                Picker("مكان الحقن", selection: $site) { ForEach(["البطن", "الفخذ", "أعلى الذراع"], id: \.self) { Text($0) } }
                DatePicker("الوقت", selection: $at)
                Button("تسجيل الجرعة") { let d = Dose(at: at, medication: med, amount: amount, site: site); model.change("انحفظت الجرعة") { try $0.store.save(d) } }.disabled(med.isEmpty)
            } footer: { Text("للتسجيل فقط. التطبيق ما يتحقق من الدواء ولا الجرعة ولا ينبه على التداخلات. للتذكير أضف تنبيهًا من صفحة التذكيرات.") }
            Section("كيف تحس اليوم؟") {
                Picker("العرض", selection: $symptom) { ForEach(["غثيان", "إمساك", "إسهال", "حموضة", "تعب", "صداع", "فقدان شهية"], id: \.self) { Text($0) } }
                Picker("الشدة", selection: $severity) { Text("خفيف").tag(1); Text("متوسط").tag(2); Text("شديد").tag(3) }.pickerStyle(.segmented)
                Button("تسجيل العرض") { let s = Symptom(date: Day.key(), name: symptom, severity: severity); model.change("انحفظ العرض") { try $0.store.save(s) } }
            }
            if !doses.isEmpty { Section("الجرعات") { ForEach(doses) { d in LabeledContent("\(d.medication) \(d.amount)", value: d.at.ar(.dateTime.day().month().hour().minute()))
                .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(d) } } } } } }
            if !sym.isEmpty { Section("أعراض آخر 30 يوم") { ForEach(Array(sym)) { s in LabeledContent(s.name, value: "\(["", "خفيف", "متوسط", "شديد"][min(max(s.severity, 0), 3)]) · \(dayTitle(s.date))")
                .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(s) } } } } } }
        }
        .onAppear { if let l = doses.first { med = l.medication; amount = l.amount; site = l.site } }
        .navigationTitle("متابعة GLP-1").navigationBarTitleDisplayMode(.inline).toolbar { CloseButton(dismiss: dismiss) }
    }
}
