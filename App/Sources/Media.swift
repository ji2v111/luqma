import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import Vision
import LuqmaCore

/// Pictures and barcodes that were chosen or pasted: opens them and says at once whether they can be used.
enum Media {
    struct Opened: Sendable {
        var image: UIImage?
        var verdict: MediaVerdict
        init(image: UIImage?, verdict: MediaVerdict) { self.image = image; self.verdict = verdict }
    }
    static func check(_ image: UIImage) async -> Opened {
        await Task.detached {
            let w = Int(image.size.width * image.scale), h = Int(image.size.height * image.scale)
            let v = gray(image).map { MediaCheck.photo(width: w, height: h, gray: $0.bytes, columns: $0.columns) } ?? MediaCheck.verdict("photo-open")
            return Opened(image: v.state == .bad ? nil : image, verdict: v)
        }.value
    }
    static func check(_ data: Data?) async -> Opened {
        guard let data else { return Opened(image: nil, verdict: MediaCheck.verdict("photo-open")) }
        if data.count > 40_000_000 { return Opened(image: nil, verdict: MediaCheck.verdict("photo-heavy").with("\(data.count / 1_000_000)")) }
        guard let i = UIImage(data: data) else { return Opened(image: nil, verdict: MediaCheck.verdict("photo-open")) }
        return await check(i)
    }
    static func check(_ item: PhotosPickerItem) async -> Opened { await check(try? await item.loadTransferable(type: Data.self)) }

    enum Pasted { case image(UIImage), text(String), problem(MediaVerdict) }
    /// The iPhone may ask before it hands over what was copied.
    @MainActor static func paste() -> Pasted {
        let p = UIPasteboard.general
        if p.hasImages { return p.image.map { .image($0) } ?? .problem(MediaCheck.verdict("paste-denied")) }
        if p.hasStrings || p.hasURLs { return (p.string ?? p.url?.absoluteString).map { .text($0) } ?? .problem(MediaCheck.verdict("paste-denied")) }
        return .problem(MediaCheck.verdict(p.numberOfItems > 0 ? "photo-type" : "paste-empty"))
    }

    nonisolated static func barcode(_ image: UIImage) async -> String? {
        guard let cg = image.cgImage else { return nil }
        let r = await Task.detached {
            let r = VNDetectBarcodesRequest()
            r.symbologies = [.ean13, .ean8, .upce]
            try? VNImageRequestHandler(cgImage: cg).perform([r])
            return r.results?.first?.payloadStringValue
        }.value
        return r.map { MediaCheck.barcode($0).code }.flatMap { $0.isEmpty ? nil : $0 }
    }
    /// A square code instead of a product's bars is a common mix-up, so it gets its own message.
    nonisolated static func qr(_ image: UIImage) async -> Bool {
        guard let cg = image.cgImage else { return false }
        return await Task.detached {
            let r = VNDetectBarcodesRequest()
            r.symbologies = [.qr]
            try? VNImageRequestHandler(cgImage: cg).perform([r])
            return r.results?.isEmpty == false
        }.value
    }
    private nonisolated static func gray(_ image: UIImage) -> (bytes: [UInt8], columns: Int)? {
        guard let cg = image.cgImage else { return nil }
        let k = min(1, 512 / Double(max(cg.width, cg.height))), w = max(1, Int(Double(cg.width) * k)), h = max(1, Int(Double(cg.height) * k))
        var out = [UInt8](repeating: 255, count: w * h)
        let drawn = out.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            c.interpolationQuality = .medium; c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return drawn ? (out, w) : nil
    }
}

/// An icon above a word, for a row of three.
struct TileLabel: View {
    var icon: String, text: String, strong = false
    var body: some View {
        VStack(spacing: 5) { Icon(icon, 22); Text(text).font(.lq(14, .semi)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85) }
            .foregroundStyle(strong ? Color.onBrand : .brand).padding(.horizontal, 4).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 76, maxHeight: .infinity)
            .background(strong ? Color.brand : .brandSoft, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
struct PasteTile: View {
    var on: (Media.Pasted) -> Void
    var body: some View { Button { on(Media.paste()) } label: { TileLabel(icon: "clipboard-text", text: L("لصق")) }.buttonStyle(.press) }
}

/// Accepted, accepted with a warning, or turned down: why, and what to do.
struct VerdictCard<Extra: View>: View {
    var v: MediaVerdict
    @ViewBuilder var extra: Extra
    @State private var shown = Motion.still
    private var tone: Color { switch v.state { case .ok: .brand; case .warn: .carbs; case .bad: .over } }
    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Icon(v.state == .ok ? "check" : v.state == .warn ? "warning" : "x", 19).foregroundStyle(.white).frame(width: 38, height: 38).background(tone, in: Circle()).scaleEffect(shown ? 1 : 0.4)
            VStack(alignment: .leading, spacing: 3) {
                Text(v.titleText).lq(16, .semi, .ink)
                if !v.why.isEmpty { Text(v.whyText).lq(14, .regular, .mute) }
                if !v.fix.isEmpty { FixLine(text: v.fixText).padding(.top, 6) }
                extra
                if v.state != .ok { NavigationLink { MediaGuide() } label: { Text(L("دليل الصور والباركود")).lq(14, .semi, .brand).frame(minHeight: 40) } }
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .background(tone.opacity(0.11), in: RoundedRectangle(cornerRadius: 26, style: .continuous)).background(Color.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(tone.opacity(0.34), lineWidth: 1.5) }
        .transition(.scale(scale: 0.94).combined(with: .opacity))
        .onAppear { animate(.spring(response: 0.45, dampingFraction: 0.55).delay(0.1)) { shown = true }; UIAccessibility.post(notification: .announcement, argument: v.titleText) }
        .sensoryFeedback(v.state == .ok ? .success : v.state == .warn ? .warning : .error, trigger: "\(shown)\(v.id)")
        .id(v.id + v.args.joined())
    }
}
extension VerdictCard where Extra == EmptyView { init(v: MediaVerdict) { self.init(v: v) { EmptyView() } } }
struct FixLine: View {
    var text: String
    var body: some View { HStack(alignment: .top, spacing: 8) { Icon("lightbulb", 17).foregroundStyle(Color.carbs).padding(.top, 2); Text(text).lq(14, .regular, .ink) } }
}
struct GuideLink: View {
    var body: some View {
        NavigationLink { MediaGuide() } label: { HStack(spacing: 7) { Icon("question", 18); Text(L("وش الصور والباركود المقبول؟")) }.font(.lq(14, .semi)).foregroundStyle(Color.brand).frame(maxWidth: .infinity, minHeight: 44) }
    }
}

/// A real EAN-13, so the picture in the guide can be scanned.
struct BarcodeArt: View {
    var code: String, cut = false
    private static let odd = ["0001101", "0011001", "0010011", "0111101", "0100011", "0110001", "0101111", "0111011", "0110111", "0001011"]
    private static let mixes = ["AAAAAA", "AAGAGG", "AAGGAG", "AAGGGA", "AGAAGG", "AGGAAG", "AGGGAA", "AGAGAG", "AGAGGA", "AGGAGA"]
    private var bars: [Bool] {
        let d = code.compactMap(\.wholeNumberValue); guard d.count == 13 else { return [] }
        func right(_ n: Int) -> String { String(Self.odd[n].map { $0 == "0" ? "1" : "0" }) }
        let mix = Array(Self.mixes[d[0]]), left = (1...6).map { mix[$0 - 1] == "A" ? Self.odd[d[$0]] : String(right(d[$0]).reversed()) }.joined()
        return ("101" + left + "01010" + d[7...].map(right).joined() + "101").map { $0 == "1" }
    }
    var body: some View {
        VStack(spacing: 3) {
            Canvas { c, s in
                let b = bars, w = s.width / CGFloat(max(b.count, 1))
                for (i, on) in b.enumerated() where on && (!cut || i < 58) {
                    let long = i < 3 || i > 91 || (45...49).contains(i)
                    c.fill(Path(CGRect(x: CGFloat(i) * w, y: 0, width: w * 1.02, height: s.height * (long ? 1 : 0.88))), with: .color(.black))
                }
            }
            Text(verbatim: cut ? "6 281007" : "6 281007 023450").font(.lq(9)).tracking(1).foregroundStyle(.black)
        }
        .environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
    }
}

/// The user's guide: what is accepted, how to paste, and every message with its cure.
struct MediaGuide: View {
    @State private var open: String?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                part(0, "barcode", L("الباركود المقبول")) {
                    HStack(spacing: 10) {
                        sample(true, L("كامل ومستقيم")) { BarcodeArt(code: "6281007023450").padding(16) }
                        sample(false, L("مقصوص")) { BarcodeArt(code: "6281007023450", cut: true).padding(16) }
                    }
                    points([L("خطوط طولية وتحتها 8 أو 12 أو 13 رقم، ونتأكد من الرقم أول ما تكتبه أو تلصقه"), L("الأنواع: EAN-13 وEAN-8 وUPC-A وUPC-E، وهي اللي على المنتجات الغذائية"), L("ما نقبل رمز QR ولا باركود الكتب، والباركود اللي يطبعه ميزان المحل ما يدل على منتج")])
                }
                part(1, "image", L("الصورة المقبولة")) {
                    HStack(spacing: 10) {
                        sample(true, L("كامل وواضح")) { Plate("kabsa", 96) }
                        sample(false, L("مهزوز ومظلم")) { ZStack { Color.night; Plate("kabsa", 96).blur(radius: 5).brightness(-0.4) } }
                    }
                    points([L("JPG أو PNG أو WebP أو HEIC، من 200×200 وفوق، ولين 40 ميجا"), L("الأكل: من فوق، والصحن كامل، وجنبه ملعقة لو تقدر عشان يبين حجمه"), L("الملصق: جدول القيم الغذائية كامل ومستقيم، والأرقام مقروءة")])
                }
                part(2, "clipboard-text", L("كيف تلصق؟")) {
                    points([L("الجوال: اضغط على الصورة أو رقم الباركود مطولًا ثم «نسخ»، وارجع هنا واضغط «لصق»"), L("الصورة تبقى على جهازك، وما تنرسل إلا لما تضغط زر القراءة")])
                }
                part(3, "lightbulb", L("طلعت لك رسالة؟ هذا حلها")) { VStack(spacing: 0) { ForEach(MediaCheck.all.filter { $0.state != .ok && $0.id != "paste-key" }, id: \.id) { trouble($0) } } }
            }
            .padding(18)
        }
        .background(Color.page).titled(L("دليل الصور والباركود")).navigationBarTitleDisplayMode(.inline)
    }
    private func part(_ i: Int, _ icon: String, _ t: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) { HStack(spacing: 12) { Round(icon, 42); Text(t).lq(18, .bold).accessibilityAddTraits(.isHeader) }; content() }.card().rise(i)
    }
    private func sample(_ ok: Bool, _ t: String, @ViewBuilder _ art: () -> some View) -> some View {
        VStack(spacing: 7) {
            art().frame(maxWidth: .infinity).frame(height: 118).background(.white).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(ok ? Color.brand : .over, lineWidth: 2) }
            HStack(spacing: 6) { Icon(ok ? "check" : "x", 13); Text(t) }.font(.lq(13, .semi)).foregroundStyle(ok ? Color.brand : .over)
        }
    }
    private func points(_ list: [String]) -> some View {
        VStack(alignment: .leading, spacing: 9) { ForEach(list, id: \.self) { t in HStack(alignment: .top, spacing: 11) { Circle().fill(Color.brand).frame(width: 8, height: 8).padding(.top, 8); Text(t).lq(15) } } }
    }
    private func trouble(_ v: MediaVerdict) -> some View {
        let up = open == v.id
        return VStack(alignment: .leading, spacing: 0) {
            Button { animate(.spring(response: 0.4, dampingFraction: 0.88)) { open = up ? nil : v.id } } label: {
                HStack(spacing: 12) { Circle().fill(v.state == .bad ? Color.over : .carbs).frame(width: 10, height: 10); Text(v.titleText).lq(15, .semi, .ink).multilineTextAlignment(.leading); Spacer(minLength: 0); Icon("caret-down", 15).foregroundStyle(Color.mute).rotationEffect(.degrees(up ? 180 : 0)) }
                    .frame(minHeight: 52).contentShape(Rectangle())
            }
            .buttonStyle(.press)
            if up { VStack(alignment: .leading, spacing: 6) { if !v.why.contains("%@") { Text(v.whyText).lq(14, .regular, .mute) }; FixLine(text: v.fixText) }.padding(.leading, 22).padding(.bottom, 14).transition(.opacity) }
            Color.line.frame(height: 1)
        }
    }
}
