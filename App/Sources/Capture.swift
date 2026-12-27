import SwiftUI
import AVFoundation
import PhotosUI
import Speech
import Vision
import LuqmaCore

/// Finds a product by its barcode: the user's own foods, then the phone's database, then Open Food Facts.
@MainActor enum Products {
    enum Result { case found(Food), missing, offline }
    static func look(_ raw: String, _ model: AppModel) async -> Result {
        let code = FoodDatabase.normalizeBarcode(raw)
        if let mine = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.first(where: { $0.food.barcode == code && !code.isEmpty }) { return .found(mine.food) }
        if let f = model.foods.barcode(raw) { return .found(f) }
        guard let r = OpenFoodFacts.productRequest(raw) else { return .missing }
        do { let (d, _) = try await URLSession.shared.data(for: r); return OpenFoodFacts.parseProduct(d).map { .found($0) } ?? .missing } catch { return .offline }
    }
}

// MARK: Barcode

struct BarcodeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var meal: Int?
    @State private var ask: Pending?
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var found: Portion?
    @State private var missing: String?
    @State private var offline = false
    @State private var busy = false
    @State private var typed = ""
    @State private var photo = false
    @State private var create = false
    @State private var told: MediaVerdict?
    /// A picture without a barcode in it may still show the label.
    @State private var kept: UIImage?
    @State private var pick: PhotosPickerItem?
    private var right: Bool { !MediaCheck.barcode(typed).code.isEmpty }
    private var waiting: Bool { access == .authorized && !busy && found == nil && missing == nil && told == nil && typed.isEmpty }
    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x0A1512))
                if access == .authorized {
                    BarcodeCamera(paused: busy || found != nil || missing != nil, onQR: { if told?.id != "code-qr" { kept = nil; animate { told = MediaCheck.verdict("code-qr") } } }) { c in Task { await look(c) } }.clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    ScanFrame(busy: busy)
                } else if access != .notDetermined {
                    VStack(spacing: 10) { Icon("camera", 34); Text(L("الكاميرا مقفلة")).font(.lq(18, .semi)); Text(L("فعّلها من إعدادات الآيفون، أو اكتب رقم الباركود تحت")).font(.lq(14)).multilineTextAlignment(.center).opacity(0.8) }.foregroundStyle(.white).padding(30)
                }
            }
            if let code = missing { notFound(code).transition(.move(edge: .bottom).combined(with: .opacity)) } else {
                entry
            }
        }
        .padding(18).background(Color.page).animation(Motion.on ? Motion.spring : nil, value: missing)
        .titled(L("مسح الباركود")).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
        .task { if access == .notDetermined { _ = await AVCaptureDevice.requestAccess(for: .video); access = AVCaptureDevice.authorizationStatus(for: .video) } }
        // The camera never stays silent: after a while without a barcode it says what it needs.
        .task(id: waiting) {
            guard waiting, (try? await Task.sleep(for: .seconds(8))) != nil else { return }
            animate { told = MediaCheck.verdict("code-wait") }
        }
        .popup(item: $found) { p in FoodDetailView(portion: p, meal: meal, onLogged: { dismiss() }).feedback() }
        .navigationDestination(isPresented: $photo) { PhotoView(kind: "product", meal: meal, barcode: missing ?? "", given: kept) }
        .onChange(of: pick) { _, p in guard let p else { return }; pick = nil; Task { busy = true; let o = await Media.check(p); busy = false; await open(o) } }
        .navigationDestination(isPresented: $create) { CreateFoodView(barcode: missing ?? "") { p in
            let add = { (i: Int) in model.log([p], meal: i); dismiss() }
            if let meal { add(meal) } else { ask = Pending(name: p.food.title, kcal: p.nutrients.calories, add: add) }
        } }
        .asksMeal($ask)
    }
    @ViewBuilder private var entry: some View {
        if let told {
            VerdictCard(v: told) {
                if kept != nil { Button { photo = true } label: { HStack(spacing: 8) { Icon("image", 19); Text(L("اقرأ الملصق في هذه الصورة")) } }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 48)).padding(.top, 8) }
            }
        }
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                TextField(L("أو اكتب رقم الباركود"), text: $typed).keyboardType(.numberPad)
                if right { Icon("seal-check", 22).foregroundStyle(Color.brand).transition(.scale.combined(with: .opacity)) }
            }
            .padding(.horizontal, 20).frame(minHeight: 52).background(Color.card, in: Capsule()).overlay { Capsule().strokeBorder(Color.brand, lineWidth: right ? 2 : 0) }
            .animation(Motion.on ? Motion.spring : nil, value: right)
            Button { enter(typed) } label: { Round("magnifying-glass", 52, fill: .brand, tint: .onBrand) }.buttonStyle(.press).disabled(typed.isEmpty || busy).accessibilityLabel(L("بحث"))
        }
        .onChange(of: typed) { if told != nil { animate { told = nil } } }
        HStack(spacing: 9) {
            PhotosPicker(selection: $pick, matching: .images) { TileLabel(icon: "image", text: L("صورة باركود")) }.buttonStyle(.press)
            PasteTile { pasted($0) }
            Button { kept = nil; missing = nil; photo = true } label: { TileLabel(icon: "camera", text: L("صوّر الملصق")) }.buttonStyle(.press)
        }
        .fixedSize(horizontal: false, vertical: true)
        GuideLink()
    }
    /// Typed or pasted: says what is wrong with the number before searching for it.
    private func enter(_ raw: String) {
        let c = MediaCheck.barcode(raw)
        kept = nil; animate { told = c.verdict.id == "code" ? nil : c.verdict }
        if !c.code.isEmpty, c.verdict.state != .bad { Task { await look(c.code) } }
    }
    private func pasted(_ p: Media.Pasted) {
        switch p {
        case .image(let i): Task { busy = true; let o = await Media.check(i); busy = false; await open(o) }
        case .text(let t): enter(t)
        case .problem(let v): kept = nil; animate { told = v }
        }
    }
    private func open(_ o: Media.Opened) async {
        guard let i = o.image else { kept = nil; animate { told = o.verdict }; return }
        busy = true; let c = await Media.barcode(i); busy = false
        if let c { enter(c) } else if await Media.qr(i) { kept = nil; animate { told = MediaCheck.verdict("code-qr") } } else { kept = i; animate { told = MediaCheck.verdict("code-none") } }
    }
    private func notFound(_ code: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(offline ? L("المنتج مو محفوظ في جوالك") : L("ما لقينا هالمنتج")).lq(18, .semi)
            Text(offline ? L("نحتاج نت للبحث عنه. تقدر تصوّر الملصق الآن وتنرسل الصورة لحالها أول ما يرجع النت") : L("صوّر ملصق القيم الغذائية ونقراه لك، أو اكتبه بنفسك")).lq(14, .regular, .mute)
            Button { photo = true } label: { HStack(spacing: 8) { Icon("camera", 20); Text(L("صوّر الملصق")) } }.buttonStyle(.primary)
            HStack(spacing: 10) {
                Button(L("أضفه يدويًا")) { create = true }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 48))
                Button(L("امسح غيره")) { missing = nil }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 48))
            }
        }
        .card()
    }
    private func look(_ raw: String) async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        if told != nil { animate { told = nil } }
        switch await Products.look(raw, model) {
        case .found(let f): told = nil; found = Portion(food: f)
        case .missing: offline = false; missing = raw
        case .offline: offline = true; missing = raw
        }
    }
}

/// Corner marks with a light sweeping between them.
struct ScanFrame: View {
    var busy: Bool
    @State private var down = false
    var body: some View {
        ZStack {
            Corners().stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            Capsule().fill(LinearGradient(colors: [.clear, Color(hex: 0x5FD3A8), .clear], startPoint: .leading, endPoint: .trailing)).frame(height: 3).shadow(color: Color(hex: 0x5FD3A8), radius: 8)
                .offset(y: down ? 66 : -66).opacity(busy ? 0 : 1)
            if busy { Loader(size: 64, look: .photo) }
        }
        .frame(width: 272, height: 160).allowsHitTesting(false).accessibilityHidden(true)
        .onAppear { if Motion.on { withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) { down = true } } }
    }
    struct Corners: Shape {
        func path(in r: CGRect) -> Path {
            Path { p in
                let l: CGFloat = 26, k: CGFloat = 22
                for (x, y, sx, sy) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1.0, 1.0), (r.minX, r.maxY, 1.0, -1.0), (r.maxX, r.maxY, -1.0, -1.0)] {
                    p.move(to: CGPoint(x: x, y: y + sy * (l + k)))
                    p.addLine(to: CGPoint(x: x, y: y + sy * k))
                    p.addQuadCurve(to: CGPoint(x: x + sx * k, y: y), control: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x + sx * (l + k), y: y))
                }
            }
        }
    }
}

struct BarcodeCamera: UIViewControllerRepresentable {
    var paused: Bool
    var onQR: () -> Void
    var onCode: (String) -> Void
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ c: Controller, context: Context) { c.onCode = onCode; c.onQR = onQR; c.paused = paused }

    final class Controller: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
        var onCode: ((String) -> Void)?
        var onQR: (() -> Void)?
        var paused = false
        private let session = AVCaptureSession()
        private let queue = DispatchQueue(label: "camera")
        private lazy var preview = AVCaptureVideoPreviewLayer(session: session)
        private var last: (String, Date)?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .black
            guard let d = AVCaptureDevice.default(for: .video), let i = try? AVCaptureDeviceInput(device: d), session.canAddInput(i) else { return }
            session.addInput(i)
            let o = AVCaptureMetadataOutput()
            guard session.canAddOutput(o) else { return }
            session.addOutput(o)
            o.setMetadataObjectsDelegate(self, queue: .main)
            o.metadataObjectTypes = [.ean13, .ean8, .upce, .code128, .qr].filter { o.availableMetadataObjectTypes.contains($0) }
            preview.videoGravity = .resizeAspectFill
            view.layer.addSublayer(preview)
        }
        override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview.frame = view.bounds }
        override func viewWillAppear(_ a: Bool) { super.viewWillAppear(a); let s = session; queue.async { s.startRunning() } }
        override func viewDidDisappear(_ a: Bool) { super.viewDidDisappear(a); let s = session; queue.async { s.stopRunning() } }
        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard !paused else { return }
            // Packs often carry both kinds; the product's own bars win.
            guard let code = objects.first(where: { $0.type != .qr }).flatMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }) else { if objects.contains(where: { $0.type == .qr }) { onQR?() }; return }
            if let last, last.0 == code, Date().timeIntervalSince(last.1) < 3 { return }
            last = (code, Date())
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onCode?(code)
        }
    }
}

// MARK: Review list shared by voice and meal photos

struct ReviewList: View {
    @Environment(AppModel.self) private var model
    @Binding var items: [Portion]
    var meal: Int?
    @State private var ask: Pending?
    /// The meal they went to, for whoever says so.
    var logged: (Int) -> Void = { _ in }
    var done: () -> Void
    var body: some View {
        LQForm {
            Section { MacroLine(n: items.map(\.nutrients).total()).padding(.vertical, 6) }
            PortionsSection(title: L("راجع الأصناف والكميات"), items: $items)
        }
        .safeAreaInset(edge: .bottom) {
            Button(L("تسجيل \(items.count) أصناف")) {
                let list = items, add = { (i: Int) in model.log(list, meal: i); logged(i); done() }
                if let meal { add(meal) } else { ask = Pending(name: list.prefix(3).map(\.food.title).joined(separator: L("، ")), kcal: list.map(\.nutrients).total().calories, add: add) }
            }.buttonStyle(.primary).disabled(items.isEmpty).padding(.horizontal, 18).padding(.bottom, 8)
        }
        .asksMeal($ask)
    }
}

// MARK: Voice

@MainActor @Observable
final class Dictation {
    var text = ""
    var listening = false
    var error: String?
    /// 0…1, for the moving bars.
    var loudness = 0.0
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?

    /// Ends the iOS 26 analyzer.
    @ObservationIgnored private var finish: (() -> Void)?
    /// Results of an earlier recording may arrive late; they are not for this one.
    @ObservationIgnored private var run = 0

    /// `names` are foods to listen for.
    func start(_ locale: String, names: [String]) async {
        error = nil; run += 1
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard speech == .authorized, mic else { error = L("فعّل الميكروفون والتعرف على الكلام من إعدادات الآيفون، أو اكتب أكلك"); return }
        if #available(iOS 26, *), await analyze(locale, run) { return }
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: locale)), r.isAvailable else { error = L("التعرف على الكلام غير متاح الآن. اكتب أكلك"); return }
        do {
            try Self.openMicrophone()
            let e = AVAudioEngine(), req = SFSpeechAudioBufferRecognitionRequest(), id = run
            req.shouldReportPartialResults = true; req.contextualStrings = names
            if r.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
            Self.tap(e, { req.append($0) }) { [weak self] v in Task { @MainActor in self?.loudness = v } }
            engine = e; request = req
            e.prepare(); try e.start()
            listening = true
            task = r.recognitionTask(with: req) { [weak self] res, err in
                let t = res?.bestTranscription.formattedString, end = err != nil || res?.isFinal == true
                Task { @MainActor in
                    guard let self, self.run == id else { return }
                    if let t, !t.isEmpty { self.text = t }
                    if end { self.stop() }
                }
            }
        } catch { self.error = L("تعذر تشغيل الميكروفون"); stop() }
    }
    private static func openMicrophone() throws {
        let s = AVAudioSession.sharedInstance()
        try s.setCategory(.record, mode: .measurement, options: .duckOthers)
        try s.setActive(true, options: .notifyOthersOnDeactivation)
    }

    /// Apple's newer model, on the device. False when this iPhone or language lacks it; the first time it is fetched for the next recording,
    /// so nobody waits for a download.
    @available(iOS 26, *)
    private func analyze(_ locale: String, _ id: Int) async -> Bool {
        guard SpeechTranscriber.isAvailable, let l = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: locale)) else { return false }
        let model = SpeechTranscriber(locale: l, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
        guard await SpeechTranscriber.installedLocales.contains(where: { $0.identifier(.bcp47) == l.identifier(.bcp47) }) else {
            Task.detached { try? await AssetInventory.assetInstallationRequest(supporting: [model])?.downloadAndInstall() }
            return false
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [model]) else { return false }
        let analyzer = SpeechAnalyzer(modules: [model]), (input, feed) = AsyncStream<AnalyzerInput>.makeStream(), e = AVAudioEngine()
        do {
            try await analyzer.start(inputSequence: input)
            try Self.openMicrophone()
            guard let convert = Converter(from: e.inputNode.outputFormat(forBus: 0), to: format) else { throw CocoaError(.featureUnsupported) }
            Self.tap(e, { b in if let c = convert(b) { feed.yield(AnalyzerInput(buffer: c)) } }) { [weak self] v in Task { @MainActor in self?.loudness = v } }
            e.prepare(); try e.start()
        } catch {
            feed.finish(); e.inputNode.removeTap(onBus: 0); await analyzer.cancelAndFinishNow()
            return false
        }
        engine = e; listening = true
        finish = { feed.finish(); Task { try? await analyzer.finalizeAndFinishThroughEndOfInput() } }
        Task { [weak self] in
            var said = ""
            do {
                for try await r in model.results {
                    let piece = String(r.text.characters)
                    guard let self, self.run == id else { return }
                    let all = said + piece
                    if r.isFinal { said = all }
                    if !all.isEmpty { self.text = all }
                }
            } catch { if let self, self.run == id { self.stop() } }
        }
        return true
    }
    /// The tap runs on the audio thread, so it must not inherit the main actor.
    nonisolated private static func tap(_ e: AVAudioEngine, _ use: @escaping (AVAudioPCMBuffer) -> Void, _ level: @escaping @Sendable (Double) -> Void) {
        e.inputNode.installTap(onBus: 0, bufferSize: 1024, format: e.inputNode.outputFormat(forBus: 0)) { b, _ in
            use(b)
            guard let d = b.floatChannelData?[0], b.frameLength > 0 else { return }
            var sum: Float = 0
            for i in 0..<Int(b.frameLength) { sum += d[i] * d[i] }
            level(min(1, Double((sum / Float(b.frameLength)).squareRoot()) * 9))
        }
    }
    func stop() {
        guard listening || engine != nil else { return }
        listening = false; loudness = 0
        engine?.stop(); engine?.inputNode.removeTap(onBus: 0); engine = nil
        request?.endAudio(); request = nil; task = nil
        finish?(); finish = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Turns the microphone's sound into the format the speech model asks for. Used only on the audio thread.
private final class Converter {
    private let c: AVAudioConverter
    init?(from a: AVAudioFormat, to b: AVAudioFormat) {
        guard let c = AVAudioConverter(from: a, to: b) else { return nil }
        c.primeMethod = .none; self.c = c
    }
    private final class Once: @unchecked Sendable {
        var buffer: AVAudioPCMBuffer?
        init(_ b: AVAudioPCMBuffer) { buffer = b }
        func take() -> AVAudioPCMBuffer? { defer { buffer = nil }; return buffer }
    }
    func callAsFunction(_ b: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let size = AVAudioFrameCount((Double(b.frameLength) * c.outputFormat.sampleRate / c.inputFormat.sampleRate).rounded(.up)) + 1
        guard let out = AVAudioPCMBuffer(pcmFormat: c.outputFormat, frameCapacity: size) else { return nil }
        let once = Once(b)
        let status = c.convert(to: out, error: nil) { _, s in let x = once.take(); s.pointee = x == nil ? .noDataNow : .haveData; return x }
        return status == .error || out.frameLength == 0 ? nil : out
    }
}

struct VoiceView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var meal: Int?
    @State private var d = Dictation()
    @State private var items: [Portion]?
    @AppStorage("voiceLocale") private var locale = Lang.isEnglish ? "en-US" : "ar-SA"
    var body: some View {
        Group {
            if items != nil { ReviewList(items: Binding(get: { items ?? [] }, set: { items = $0 }), meal: meal) { dismiss() }.transition(.move(edge: .trailing).combined(with: .opacity)) }
            else { speak }
        }
        .titled(L("تسجيل صوتي"), draft: true).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }.onDisappear { d.stop() }
    }
    private var speak: some View {
        ScrollView {
            VStack(spacing: 20) {
                Chips(items: [("ar-SA", "العربية"), ("en-US", "English")], pick: $locale).disabled(d.listening)
                TextField(L("مثال: بيضتين وكوب حليب و100 جرام رز"), text: $d.text, axis: .vertical).font(.lq(20, .medium)).lineLimit(3...8).frame(minHeight: 110, alignment: .top).card(20)
                if let e = d.error { Notice(text: e) }
                Button { if d.listening { d.stop() } else { Task { await d.start(locale, names: names) } } } label: {
                    ZStack {
                        ForEach(0..<3, id: \.self) { i in
                            Circle().fill(Color.brand.opacity(0.13)).frame(width: 104, height: 104).scaleEffect(d.listening ? 1 + d.loudness * (0.35 + Double(i) * 0.4) + Double(i) * 0.1 : 1)
                        }
                        Round(d.listening ? "stop" : "microphone", 104, fill: .brand, tint: .onBrand)
                    }
                    .animation(Motion.on ? .easeOut(duration: 0.12) : nil, value: d.loudness)
                }
                .buttonStyle(.press).padding(.vertical, 26).sensoryFeedback(.impact(weight: .medium), trigger: d.listening).accessibilityLabel(d.listening ? L("إيقاف") : L("تكلم"))
                Text(d.listening ? L("نسمعك، قل وش أكلت وكم") : L("اضغط وتكلم، أو اكتب فوق")).lq(15, .regular, .mute)
            }
            .padding(18)
        }
        .scrollDismissesKeyboard(.interactively).background(Color.page)
        .safeAreaInset(edge: .bottom) { Button(L("عرض الأصناف")) { analyze() }.buttonStyle(.primary).disabled(d.text.trimmingCharacters(in: .whitespaces).isEmpty).padding(.horizontal, 18).padding(.bottom, 8) }
    }
    /// What the user eats most, then Saudi dishes; the recognizer takes up to 100.
    private var names: [String] {
        let foods = model.read([Portion]()) { try $0.history(byFrequency: true, limit: 60) }.map(\.food) + model.foods.dishes(of: "سعودي")
        return Array(foods.map { locale.hasPrefix("ar") ? $0.name : $0.nameEn ?? $0.name }.prefix(100))
    }
    private func analyze() {
        d.stop()
        let db = model.foods, mine = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.map(\.food)
        let parsed = PhraseParser { !db.search($0, limit: 1).isEmpty }.parse(d.text)
        let hits = parsed.compactMap { $0.resolve(in: db, extra: mine) }
        if hits.isEmpty { d.error = L("ما تعرفنا على أي صنف. جرّب تكتب اسم الأكل والكمية") } else {
            if hits.count < parsed.count { model.show(L("فيه \(parsed.count - hits.count) ما تعرفنا عليه")) }
            animate { items = hits }
        }
    }
}

// MARK: Photos

/// A photo of a meal or of a product's label. A barcode in the picture is looked up first.
/// The rest needs an AI service with the user's own key, or the linked Claude.
struct PhotoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var kind: String
    var meal: Int?
    var barcode = ""
    var given: UIImage?
    @State private var told: MediaVerdict?
    @State private var pick: PhotosPickerItem?
    @State private var camera = false
    @State private var image: UIImage?
    @State private var note = ""
    @State private var items: [Portion]?
    @State private var found: Portion?
    @State private var code = ""
    @State private var busy = false
    @State private var sent = false
    @State private var error: String?
    @State private var failure: AIFailure?
    @State private var ask: Pending?
    @State private var create = false
    private var product: Bool { kind == "product" }
    /// The picture could be opened, but nothing in it can be logged: offer the other ways.
    private var nothing: Bool {
        guard image != nil, let id = told?.id else { return false }
        return id.hasPrefix("label-") || ["photo-none", "photo-other", "photo-food", "photo-next", "code-qr", "code-miss", "code-offline"].contains(id)
    }

    var body: some View {
        Group {
            if items != nil { ReviewList(items: Binding(get: { items ?? [] }, set: { items = $0 }), meal: meal) { dismiss() }.transition(.move(edge: .trailing).combined(with: .opacity)) }
            else if sent { sentPage.transition(.opacity) }
            else { shoot }
        }
        .titled(product ? L("تصوير منتج") : L("تصوير الوجبة"), draft: true).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
        .fullScreenCover(isPresented: $camera) { CameraPicker { i in Task { await use(Media.check(i)) } }.ignoresSafeArea() }
        .onChange(of: pick) { _, p in guard let p else { return }; pick = nil; Task { busy = true; let o = await Media.check(p); busy = false; await use(o) } }
        .task { if let given, image == nil { await use(Media.check(given)) } }
        .popup(item: $found) { p in FoodDetailView(portion: p, meal: meal, onLogged: { dismiss() }).feedback() }
        .navigationDestination(isPresented: $create) { CreateFoodView(barcode: code.isEmpty ? barcode : code) { p in
            let add = { (i: Int) in model.log([p], meal: i); dismiss() }
            if let meal { add(meal) } else { ask = Pending(name: p.food.title, kcal: p.nutrients.calories, add: add) }
        } }
        .asksMeal($ask)
    }

    private var shoot: some View {
        let key = model.ai.active, linked = model.cloud.link != nil, height: CGFloat = image != nil && told.map { $0.state != .ok } == true ? 190 : 300
        return ScrollViewReader { page in ScrollView {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 34, style: .continuous).fill(LinearGradient(colors: product ? [Color(hex: 0xCBE9F8), Color(hex: 0x8CCBEB)] : [Color(hex: 0xFFD98A), Color(hex: 0xFFB45A)], startPoint: .top, endPoint: .bottom))
                    if let image { Image(uiImage: image).resizable().scaledToFill().frame(maxWidth: .infinity).frame(height: height).clipped().transition(.scale(scale: 0.9).combined(with: .opacity)) }
                    else { VStack(spacing: 10) { Icon(product ? "barcode" : "fork-knife", 54); Text(product ? L("صوّر الباركود أو جدول القيم الغذائية") : L("صوّر الصحن من فوق وخله كامل في الصورة")).font(.lq(15, .medium)).multilineTextAlignment(.center) }.foregroundStyle(product ? Color(hex: 0x0A3A57) : Color(hex: 0x4A2C00)).padding(30) }
                    if busy { Color.black.opacity(0.35); Loader(size: 72, look: .photo) }
                }
                .frame(height: height).clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous)).id("top")
                if let told { VerdictCard(v: told) { next(told, reads: linked || key != nil || !product) } }
                if let failure, let key { AINotice(e: failure, account: key) { Task { await scan(key) } } }
                if let error { Notice(text: error) }
                sources
                if linked || key != nil { TextField(product ? L("كم أكلت؟ مثل: نص علبة (اختياري)") : L("ملاحظة تساعد التقدير (اختياري)"), text: $note, axis: .vertical).padding(.horizontal, 20).frame(minHeight: 54).background(Color.card, in: RoundedRectangle(cornerRadius: 27, style: .continuous)) }
                Text(explain(key, linked)).lq(13, .regular, .mute).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                if !linked, key == nil { NavigationLink { AIView() } label: { HStack(spacing: 8) { Icon("sparkle", 18); Text(L("أضف مزود ذكاء اصطناعي")) } }.buttonStyle(.soft) }
                if told == nil || told?.state == .ok { GuideLink() }
            }
            .padding(18)
        }
        // Every answer stands right under the picture, so the page goes back up to it.
        .onChange(of: told?.id) { animate { page.scrollTo("top", anchor: .top) } }
        .onChange(of: failure != nil || error != nil) { _, on in if on { animate { page.scrollTo("top", anchor: .top) } } }
        }
        .scrollDismissesKeyboard(.interactively).background(Color.page)
        .safeAreaInset(edge: .bottom) {
            if image != nil {
                VStack(spacing: 8) {
                    if linked { Button { send() } label: { HStack(spacing: 8) { Icon("sparkle", 19); Text(L("أرسلها إلى Claude")) } }.buttonStyle(nothing ? .soft : .primary) }
                    if key != nil || !product && !nothing { Button(key.map { L("اقرأها الآن مع \($0.title)") } ?? L("تعرّف عليها في الجوال")) { Task { await scan(key) } }.buttonStyle(linked || nothing ? .soft : .primary) }
                }
                .disabled(busy).padding(.horizontal, 18).padding(.vertical, 8).transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
    /// Under the verdict: what is left to do, or the other ways to log when the picture gave nothing.
    @ViewBuilder private func next(_ v: MediaVerdict, reads: Bool) -> some View {
        if nothing {
            HStack(spacing: 8) {
                Button { if case .logFood = model.sheet { dismiss() } else { model.sheet = .logFood(meal: meal) } } label: { way("magnifying-glass", L("سجّله بالبحث")) }
                if product { Button { create = true } label: { way("note-pencil", L("اكتب القيم")) } }
                else { NavigationLink { QuickAddView(meal: meal) } label: { way("lightning", L("سعرات فقط")) } }
            }
            .buttonStyle(.press).padding(.top, 12)
        } else if v.state == .ok, image != nil, reads { FixLine(text: L("باقي خطوة: اضغط زر القراءة تحت")).padding(.top, 6) }
    }
    private func way(_ icon: String, _ t: String) -> some View {
        HStack(spacing: 6) { Icon(icon, 17); Text(t).lineLimit(1).minimumScaleFactor(0.75) }.font(.lq(14, .semi)).foregroundStyle(Color.brand).padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 46).background(Color.brandSoft, in: Capsule())
    }
    private func explain(_ key: AIAccount?, _ linked: Bool) -> String {
        if let key { return L("تُرسل الصورة من جهازك إلى \(key.title) لما تضغط. النتيجة تقديرية وتقدر تعدلها") }
        if linked { return L("تمر الصورة على سيرفرك إلى Claude، وترجع القيم والكميات ليومياتك. تنحذف من السيرفر أول ما يخلص أو بعد 24 ساعة كحد أقصى") }
        return product ? L("إذا الباركود واضح في الصورة نبحث عنه فورًا. قراءة الملصق نفسه تحتاج مزود ذكاء اصطناعي") : L("بدون مزود ذكاء اصطناعي يتعرف الجوال على نوع الأكل فقط، والكمية تحددها أنت")
    }
    private var sentPage: some View {
        VStack(spacing: 16) {
            Spacer()
            Round("sparkle", 96, fill: .brand, tint: .onBrand).rise()
            Text(model.cloud.online ? L("في الطريق إلى Claude") : L("محفوظة لين يرجع النت")).lq(24, .bold).rise(1)
            Text(L("افتح Claude وقل له: اقرأ صور لقمة. بعدها ترجع القيم والكميات ليومك لحالها")).lq(16, .regular, .mute).multilineTextAlignment(.center).rise(2)
            Spacer()
            Button { UIPasteboard.general.string = L("اقرأ صور لقمة المنتظرة وسجّلها"); UIApplication.shared.open(Cloud.openClaude); dismiss() } label: { Text(L("انسخ الطلب وافتح Claude")) }.buttonStyle(.primary)
            Button(L("تمام")) { dismiss() }.buttonStyle(.soft)
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.page)
    }

    private var sources: some View {
        HStack(spacing: 9) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { camera = true } label: { TileLabel(icon: "camera", text: image == nil ? L("التقط صورة") : L("صورة ثانية"), strong: image == nil) }.buttonStyle(.press) }
            PhotosPicker(selection: $pick, matching: .images) { TileLabel(icon: "image", text: L("من الصور")) }.buttonStyle(.press)
            PasteTile { p in
                switch p {
                case .image(let i): Task { await use(Media.check(i)) }
                case .text: animate { told = MediaCheck.verdict("paste-text") }
                case .problem(let v): animate { told = v }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    private func use(_ o: Media.Opened) async {
        error = nil; failure = nil; code = ""
        animate { image = o.image; told = o.verdict }
        // The camera may already see a barcode we know.
        guard let i = o.image else { return }
        guard let c = await Media.barcode(i) else {
            if product {
                if await Media.qr(i) { animate { told = MediaCheck.verdict("code-qr") } }
                else if model.ai.active == nil, model.cloud.link == nil { animate { told = MediaCheck.verdict("label-next") } }
            }
            return
        }
        code = c
        busy = true; defer { busy = false }
        switch await Products.look(c, model) {
        case .found(let f): animate { told = MediaCheck.verdict("code") }; found = Portion(food: f)
        case .missing: animate { told = MediaCheck.verdict("code-miss").with(c) }
        case .offline: animate { told = MediaCheck.verdict("code-offline").with(c) }
        }
    }
    private func send() {
        let hint = note.trimmingCharacters(in: .whitespaces)
        if let meal { send(to: meal) } else { ask = Pending(name: hint.isEmpty ? product ? L("منتج") : L("وجبة") : hint, kcal: 0) { send(to: $0) } }
    }
    private func send(to meal: Int) {
        guard let image else { return }
        if model.cloud.send(image, kind: kind, day: model.day, meal: meal, note: note.trimmingCharacters(in: .whitespaces), barcode: code.isEmpty ? barcode : code) { animate { sent = true } }
        else { error = L("ما قدرنا نحفظ الصورة") }
    }
    private func scan(_ key: AIAccount?) async {
        guard let image else { return }
        busy = true; error = nil; failure = nil
        defer { busy = false }
        let small = image.resized(min(1, 1280 / max(image.size.width, image.size.height)))
        do {
            let foods: [Food]
            var id = product ? "label-none" : "photo-none", what = ""
            if let key, let jpeg = small.jpegData(compressionQuality: 0.8) {
                let r = try await AIStore.send(key, AI.photo(key, jpeg: jpeg, label: product, hint: note.trimmingCharacters(in: .whitespaces)))
                (foods, what) = try AI.foods(key, r.data, status: r.status, after: r.after)
                if !what.isEmpty { id = product ? "label-other" : "photo-other" }
            } else {
                var seen = Set<String>()
                let labels = try await Self.labels(small)
                if labels.contains("food") { id = "photo-food" }
                foods = labels.compactMap { FoodLabels.food($0, model.foods) }.filter { seen.insert($0.id).inserted }
            }
            if foods.isEmpty { animate { told = what.isEmpty ? MediaCheck.verdict(id) : MediaCheck.verdict(id).with(what) } } else { animate { items = foods.map(Portion.weighed) } }
        } catch let e as AIFailure { animate { failure = e } } catch is CancellationError {} catch { self.error = L("تعذر التحليل. تأكد من الإنترنت وحاول مرة ثانية") }
    }

    nonisolated private static func labels(_ image: UIImage) async throws -> [String] {
        guard let cg = image.cgImage else { return [] }
        return try await Task.detached {
            let r = VNClassifyImageRequest()
            try VNImageRequestHandler(cgImage: cg).perform([r])
            return (r.results ?? []).filter { $0.confidence > 0.25 }.map(\.identifier)
        }.value
    }
}

/// Maps the on-device classifier's labels to foods; anything not listed is ignored rather than guessed.
enum FoodLabels {
    static let map: [String: String] = [
        "rice": "رز أبيض مطبوخ", "pizza": "بيتزا مارغريتا", "hamburger": "برجر لحم", "burger": "برجر لحم", "fries": "بطاطس مقلية", "french_fries": "بطاطس مقلية",
        "salad": "سلطة خضراء", "pasta": "مكرونة بالصلصة", "spaghetti": "مكرونة بالصلصة", "sushi": "سوشي رول", "steak": "ستيك لحم", "kebab": "كباب لحم",
        "falafel": "فلافل", "hummus": "حمص بالطحينة", "bread": "خبز أبيض", "croissant": "كرواسون سادة", "donut": "دونات", "doughnut": "دونات", "cake": "كيك شوكولاتة",
        "cheesecake": "تشيز كيك", "ice_cream": "آيس كريم فانيلا", "chocolate": "شوكولاتة بالحليب", "banana": "موز", "apple": "تفاح", "orange": "برتقال", "grape": "عنب",
        "strawberry": "فراولة", "watermelon": "بطيخ", "mango": "مانجو", "pineapple": "أناناس", "kiwi": "كيوي", "pomegranate": "رمان", "avocado": "أفوكادو", "tomato": "طماطم",
        "cucumber": "خيار", "carrot": "جزر", "broccoli": "بروكلي مطبوخ", "corn": "ذرة", "egg": "بيض مسلوق", "omelet": "بيض أومليت", "omelette": "بيض أومليت", "fried_egg": "بيض مقلي",
        "cheese": "جبن شيدر", "yogurt": "زبادي كامل الدسم", "coffee": "قهوة سوداء", "tea": "شاي بدون سكر", "popcorn": "فشار", "shrimp": "روبيان مطبوخ", "salmon": "سلمون مطبوخ",
        "soup": "شوربة عدس", "noodles": "نودلز سريعة التحضير", "oatmeal": "شوفان جاف", "sandwich": "ساندويتش فلافل", "olive": "زيتون", "date_fruit": "تمر",
    ]
    static func food(_ label: String, _ db: FoodDatabase) -> Food? { map[label.lowercased()].flatMap(db.named) }
}

struct CameraPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    var onImage: (UIImage) -> Void
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c
    }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let p: CameraPicker
        init(_ p: CameraPicker) { self.p = p }
        func imagePickerController(_ c: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let i = info[.originalImage] as? UIImage { p.onImage(i) }
            p.dismiss()
        }
        func imagePickerControllerDidCancel(_ c: UIImagePickerController) { p.dismiss() }
    }
}
