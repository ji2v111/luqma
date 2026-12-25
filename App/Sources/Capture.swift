import SwiftUI
import AVFoundation
import PhotosUI
import Speech
import Vision
import LuqmaCore

// MARK: Barcode

struct BarcodeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var meal: Int
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var found: Portion?
    @State private var missing: String?
    @State private var busy = false
    @State private var typed = ""
    var body: some View {
        VStack(spacing: 16) {
            if access == .authorized {
                BarcodeCamera(paused: busy || found != nil || missing != nil) { c in Task { await look(c) } }
                    .overlay { RoundedRectangle(cornerRadius: 16).stroke(.white, lineWidth: 3).frame(width: 270, height: 150) }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else if access == .notDetermined { Spacer(); ProgressView(); Spacer() }
            else { Empty(icon: "camera", title: "الكاميرا مقفلة", text: "فعّلها من إعدادات الآيفون، أو اكتب رقم الباركود تحت.") }
            if busy { ProgressView("نبحث عن المنتج") }
            HStack {
                TextField("أو اكتب رقم الباركود", text: $typed).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                Button("بحث") { let c = typed; Task { await look(c) } }.disabled(typed.isEmpty || busy)
            }
        }
        .padding(16)
        .navigationTitle("مسح الباركود").navigationBarTitleDisplayMode(.inline)
        .toolbar { CloseButton(dismiss: dismiss) }
        .task { if access == .notDetermined { _ = await AVCaptureDevice.requestAccess(for: .video); access = AVCaptureDevice.authorizationStatus(for: .video) } }
        .sheet(item: $found) { p in NavigationStack { FoodDetailView(portion: p, meal: meal, onLogged: { dismiss() }) } }
        .sheet(isPresented: Binding(get: { missing != nil }, set: { if !$0 { missing = nil } })) {
            NavigationStack { CreateFoodView(barcode: missing ?? "") { p in model.log([p], meal: meal); dismiss() } }
        }
    }
    private func look(_ raw: String) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let code = FoodDatabase.normalizeBarcode(raw)
        if let mine = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.first(where: { $0.food.barcode == code && !code.isEmpty }) { found = Portion(food: mine.food); return }
        if let f = model.foods.barcode(raw) { found = Portion(food: f); return }
        guard let r = OpenFoodFacts.productRequest(raw) else { return }
        do {
            let (d, _) = try await URLSession.shared.data(for: r)
            if let f = OpenFoodFacts.parseProduct(d) { found = Portion(food: f) } else { model.show("المنتج مو موجود، أضفه أنت"); missing = raw }
        } catch { model.alert = "المنتج مو محفوظ في الجوال، ونحتاج إنترنت للبحث عنه." }
    }
}

struct BarcodeCamera: UIViewControllerRepresentable {
    var paused: Bool
    var onCode: (String) -> Void
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ c: Controller, context: Context) { c.onCode = onCode; c.paused = paused }

    final class Controller: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
        var onCode: ((String) -> Void)?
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
            o.metadataObjectTypes = [.ean13, .ean8, .upce, .code128].filter { o.availableMetadataObjectTypes.contains($0) }
            preview.videoGravity = .resizeAspectFill
            view.layer.addSublayer(preview)
        }
        override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview.frame = view.bounds }
        override func viewWillAppear(_ a: Bool) { super.viewWillAppear(a); let s = session; queue.async { s.startRunning() } }
        override func viewDidDisappear(_ a: Bool) { super.viewDidDisappear(a); let s = session; queue.async { s.stopRunning() } }
        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard !paused, let code = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
            if let last, last.0 == code, Date().timeIntervalSince(last.1) < 3 { return }
            last = (code, Date())
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onCode?(code)
        }
    }
}

// MARK: Review list shared by voice and meal scan

struct ReviewList: View {
    @Environment(AppModel.self) private var model
    @Binding var items: [Portion]
    @State var meal: Int
    var done: () -> Void
    var body: some View {
        Form {
            MealPicker(meal: $meal)
            PortionsSection(title: "راجع الأصناف والكميات", items: $items)
            Section { MacroLine(n: items.map(\.nutrients).total()) }
            Button { model.log(items, meal: meal); done() } label: { Text("تسجيل \(items.count) أصناف").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).disabled(items.isEmpty)
        }
    }
}

// MARK: Voice

@MainActor @Observable
final class Dictation {
    var text = ""
    var listening = false
    var error: String?
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?

    func start(_ locale: String) async {
        error = nil
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard speech == .authorized, mic else { error = "فعّل الميكروفون والتعرف على الكلام من إعدادات الآيفون، أو اكتب أكلك."; return }
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: locale)), r.isAvailable else { error = "التعرف على الكلام غير متاح الآن. اكتب أكلك."; return }
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.record, mode: .measurement, options: .duckOthers)
            try s.setActive(true, options: .notifyOthersOnDeactivation)
            let e = AVAudioEngine(), req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            Self.tap(e, req)
            e.prepare(); try e.start()
            engine = e; request = req; listening = true
            task = r.recognitionTask(with: req) { [weak self] res, err in
                let t = res?.bestTranscription.formattedString, end = err != nil || res?.isFinal == true
                Task { @MainActor in
                    if let t, !t.isEmpty { self?.text = t }
                    if end { self?.stop() }
                }
            }
        } catch { self.error = "تعذر تشغيل الميكروفون."; stop() }
    }
    /// The tap runs on the audio thread, so it must not inherit the main actor.
    nonisolated private static func tap(_ e: AVAudioEngine, _ req: SFSpeechAudioBufferRecognitionRequest) {
        e.inputNode.installTap(onBus: 0, bufferSize: 1024, format: e.inputNode.outputFormat(forBus: 0)) { b, _ in req.append(b) }
    }
    func stop() {
        guard listening || engine != nil else { return }
        listening = false
        engine?.stop(); engine?.inputNode.removeTap(onBus: 0); engine = nil
        request?.endAudio(); request = nil; task = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

struct VoiceView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var meal: Int
    @State private var d = Dictation()
    @State private var items: [Portion]?
    @AppStorage("voiceLocale") private var locale = "ar-SA"
    var body: some View {
        Group {
            if items != nil { ReviewList(items: Binding(get: { items ?? [] }, set: { items = $0 }), meal: meal) { dismiss() } }
            else {
                Form {
                    Section { TextField("مثال: بيضتين وكوب حليب و100 جرام رز", text: $d.text, axis: .vertical).lineLimit(3...8) }
                    Section {
                        Picker("اللغة", selection: $locale) { Text("العربية").tag("ar-SA"); Text("English").tag("en-US") }.disabled(d.listening)
                        Button { if d.listening { d.stop() } else { Task { await d.start(locale) } } } label: {
                            Label(d.listening ? "إيقاف" : "تكلم", systemImage: d.listening ? "stop.circle.fill" : "mic.circle.fill").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 52)
                        }
                        if let e = d.error { Text(e).foregroundStyle(Color.over) }
                    }
                    Button("عرض الأصناف") { analyze() }.disabled(d.text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationTitle("تسجيل صوتي").navigationBarTitleDisplayMode(.inline)
        .toolbar { CloseButton(dismiss: dismiss) }
        .onDisappear { d.stop() }
    }
    private func analyze() {
        d.stop()
        let db = model.foods, mine = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.map(\.food)
        let parsed = PhraseParser { !db.search($0, limit: 1).isEmpty }.parse(d.text)
        let hits = parsed.compactMap { $0.resolve(in: db, extra: mine) }
        if hits.isEmpty { d.error = "ما تعرفنا على أي صنف. جرّب تكتب اسم الأكل والكمية." } else {
            if hits.count < parsed.count { model.show("فيه \(parsed.count - hits.count) ما تعرفنا عليه") }
            items = hits
        }
    }
}

// MARK: Meal scan

struct MealScanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var meal: Int
    @State private var pick: PhotosPickerItem?
    @State private var camera = false
    @State private var image: UIImage?
    @State private var hint = ""
    @State private var items: [Portion]?
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        Group {
            if items != nil { ReviewList(items: Binding(get: { items ?? [] }, set: { items = $0 }), meal: meal) { dismiss() } }
            else {
                Form {
                    if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 280).clipShape(RoundedRectangle(cornerRadius: 14)).frame(maxWidth: .infinity) }
                    Section {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("التقط صورة", systemImage: "camera") { camera = true } }
                        PhotosPicker(selection: $pick, matching: .images) { Label("اختر من الصور", systemImage: "photo") }
                    }
                    let key = Keychain.get()
                    Section {
                        if key != nil { TextField("ملاحظة تساعد التقدير (اختياري)", text: $hint) }
                        Button { Task { await scan(key) } } label: { if busy { HStack { ProgressView(); Text("نحلل الصورة") } } else { Text("تحليل الوجبة") } }.disabled(image == nil || busy)
                        if let error { Text(error).foregroundStyle(Color.over) }
                    } footer: {
                        Text(key != nil ? "تُرسل الصورة إلى Claude لتقدير الكميات. النتيجة تقديرية وتقدر تعدلها."
                                        : "التحليل داخل الجوال: يتعرف على نوع الأكل فقط، والكمية تحددها أنت. لتقدير الكمية أضف مفتاح Claude من الإعدادات.")
                    }
                }
            }
        }
        .navigationTitle("تصوير الوجبة").navigationBarTitleDisplayMode(.inline)
        .toolbar { CloseButton(dismiss: dismiss) }
        .fullScreenCover(isPresented: $camera) { CameraPicker { image = $0 }.ignoresSafeArea() }
        .onChange(of: pick) { _, p in Task { if let d = try? await p?.loadTransferable(type: Data.self), let i = UIImage(data: d) { image = i } } }
    }

    private func scan(_ key: String?) async {
        guard let image else { return }
        busy = true; error = nil
        defer { busy = false }
        let small = image.resized(min(1, 1280 / max(image.size.width, image.size.height)))
        do {
            let foods: [Food]
            if let key, let jpeg = small.jpegData(compressionQuality: 0.8) {
                let (d, r) = try await URLSession.shared.data(for: Claude.mealScan(key: key, jpeg: jpeg, hint: hint))
                foods = try Claude.meal(d, status: (r as? HTTPURLResponse)?.statusCode ?? 0)
            } else {
                var seen = Set<String>()
                foods = try await Self.labels(small).compactMap { FoodLabels.food($0, model.foods) }.filter { seen.insert($0.id).inserted }
            }
            if foods.isEmpty { error = "ما تعرفنا على أكل في الصورة. جرّب صورة أوضح أو سجّل بالبحث." } else { items = foods.map { Portion(food: $0) } }
        } catch let e as Claude.Failure { error = e.message } catch { self.error = "تعذر التحليل. تأكد من الإنترنت وحاول مرة ثانية." }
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
