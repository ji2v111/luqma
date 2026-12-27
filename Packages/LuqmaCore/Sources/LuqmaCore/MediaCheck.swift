import Foundation

/// Says at once whether a barcode or a picture can be used, why not, and what to do. The help page lists the same texts, and web/build.js reads this table.
public struct MediaVerdict: Equatable, Sendable {
    public enum State: String, Sendable { case ok, warn, bad }
    public var id: String, state: State, title: String, why: String, fix: String, args: [String] = []
    public var titleText: String { tr(title) }
    public var whyText: String { filled(why, args) }
    public var fixText: String { tr(fix) }
    public func with(_ args: String...) -> MediaVerdict { var v = self; v.args = args; return v }
}

public enum MediaCheck {
    // id|state|title|why|what to do
    static let table = """
    code|ok|الباركود مقبول|الرقم كامل وصحيح|
    code-empty|bad|ما فيه رقم باركود|ما لقينا أرقام في اللي كتبته أو لصقته|اكتب الأرقام اللي تحت خطوط الباركود
    code-link|bad|هذا مو باركود منتج|اللي لصقته رابط أو نص، أو رمز QR|دوّر على الخطوط الطولية وتحتها 8 أو 12 أو 13 رقم
    code-short|bad|رقم الباركود ناقص|عدد أرقامه %@، والباركود 8 أو 12 أو 13 رقم|اكتب كل الأرقام، حتى الرقم الصغير على الطرف
    code-long|bad|رقم الباركود أطول من اللازم|عدد أرقامه %@، والباركود 8 أو 12 أو 13 رقم|انسخ الأرقام اللي تحت الخطوط فقط
    code-digit|bad|فيه رقم غلط أو ناقص في الباركود|آخر رقم يتحقق من اللي قبله، وهنا ما تطابقوا|قارنه بالمكتوب على المنتج، أو صوّر الباركود بدل ما تكتبه
    code-shop|warn|هذا باركود يطبعه المحل|يبدأ برقم 2، ويخص ميزان المحل أو قسمه وما يدل على منتج معروف|سجّله بالبحث عن اسمه، أو صوّر ملصق القيم الغذائية
    code-book|bad|هذا باركود كتاب|يبدأ برقم 978 أو 979، وهذي أرقام الكتب|امسح باركود منتج غذائي
    code-none|warn|الصورة مقبولة، بس ما فيها باركود واضح|ما لقينا خطوط باركود نقدر نقرأها|قرّب على الخطوط وخلها كاملة ومستقيمة وبدون لمعة، أو اكتب الرقم
    code-wait|warn|لين الحين ما شفنا باركود|الكاميرا شغالة، بس ما قدامها خطوط نقدر نقرأها|خل الخطوط داخل الإطار وعلى بعد شبر وبدون لمعة، أو اكتب الرقم
    code-qr|bad|هذا رمز QR، مو باركود المنتج|المربع المنقّط يفتح رابطًا، وما يدلنا على المنتج|لف العلبة ودوّر على خطوط طولية تحتها أرقام
    code-miss|warn|قرينا الباركود، بس المنتج مو عندنا|الرقم %@ مو في منتجاتنا ولا في Open Food Facts|صوّر جدول القيم الغذائية، أو أضف المنتج بيدك
    code-offline|warn|قرينا الباركود، بس ما فيه نت|الرقم %@ مو محفوظ على جهازك، ونحتاج نت نبحث عنه|جرّب لما يرجع النت، أو أضف المنتج بيدك
    photo|ok|الصورة مقبولة|واضحة، ومقاسها %@|
    photo-type|bad|هذا الملف مو صورة|نقبل الصور فقط: JPG وPNG وWebP وHEIC|لو كان ملف PDF أو مستند، خذ له لقطة شاشة والصقها
    photo-open|bad|ما قدرنا نفتح الصورة|الملف تالف، أو نوعه ما يفتح على هذا الجهاز|افتح الصورة وخذ لها لقطة شاشة، ثم الصقها أو اخترها
    photo-heavy|bad|حجم الصورة كبير|حجمها %@ ميجا، والحد 40|خذ لقطة شاشة للصورة واستخدمها بدلها
    photo-small|bad|الصورة صغيرة|مقاسها %@، وأقل مقاس نقدر نقرأه 200×200|افتح الصورة بحجمها الكامل أول، ثم انسخها أو احفظها
    photo-blank|bad|الصورة فاضية|كلها لون واحد تقريبًا، وما فيها شي نقرأه|تأكد إن العدسة مو مغطاة، وصوّر مرة ثانية
    photo-dark|warn|الصورة مقبولة، بس مظلمة|ممكن تطلع القراءة غلط|صوّر عند ضوء، وابعد ظل الجوال عن الأكل
    photo-bright|warn|الصورة مقبولة، بس الضوء عليها قوي|ممكن تضيع التفاصيل والأرقام|ميّل الجوال شوي لين تروح اللمعة
    photo-blur|warn|الصورة مقبولة، بس مو واضحة|تبدو مهزوزة أو بعيدة عن التركيز|نظّف العدسة، وثبّت الجوال، وخله على بعد شبر
    photo-none|bad|ما شفنا أكل في الصورة|الصورة انفتحت، بس ما تعرفنا على أكل فيها|صوّر الصحن من فوق وهو كامل، أو سجّله بالبحث
    photo-other|bad|هذي مو صورة أكل|اللي في الصورة: %@|صوّر الصحن من فوق وهو كامل، أو سجّله بالبحث
    photo-food|warn|فيها أكل، بس ما عرفنا نوعه|تعرّف الجوال على أكل في الصورة، ونوعه مو من اللي يعرفها|سجّله بالبحث، أو أضف مزود ذكاء اصطناعي يقرأ الصورة كاملة
    photo-next|warn|الصورة مقبولة، بس ما انقرت|قراءة الأكل من الصورة تحتاج مزود ذكاء اصطناعي|أضف المزود من الزر تحت، أو سجّل أكلك بالبحث
    label-none|bad|ما قدرنا نقرأ جدول القيم|الجدول مو ظاهر في الصورة، أو أرقامه مو واضحة|قرّب على الجدول وخله مستقيم وبدون لمعة، أو اكتب القيم بيدك
    label-other|bad|ما فيه جدول قيم غذائية في الصورة|اللي في الصورة: %@|صوّر الجدول اللي على ظهر العلبة، أو اكتب القيم بيدك
    label-next|warn|الصورة مقبولة، بس ما فيها باركود|لو فيها جدول القيم، فقراءته تحتاج مزود ذكاء اصطناعي|صوّر خطوط الباركود، أو أضف المزود من الزر تحت، أو اكتب القيم بيدك
    paste-empty|bad|ما فيه شي منسوخ|الحافظة فاضية|انسخ الصورة أول: اضغط عليها مطولًا ثم «نسخ»، وارجع اضغط «لصق»
    paste-text|bad|المنسوخ نص، مو صورة|هنا نحتاج صورة|اضغط على الصورة نفسها مطولًا ثم «نسخ»، وارجع اضغط «لصق»
    paste-denied|bad|ما انسمح لنا نلصق|الجهاز سألك عن اللصق وما انضغط على السماح|اضغط «لصق» مرة ثانية ووافق لما يسألك
    paste-key|bad|متصفحك ما يدعم زر اللصق|بعض المتصفحات تمنع الموقع من قراءة المنسوخ|اضغط Ctrl وV في الكيبورد، أو اختر الصورة من جهازك
    """
    public static let all: [MediaVerdict] = table.split(separator: "\n").map {
        let c = $0.trimmingCharacters(in: .whitespaces).components(separatedBy: "|")
        return MediaVerdict(id: c[0], state: MediaVerdict.State(rawValue: c[1])!, title: c[2], why: c[3], fix: c[4])
    }
    public static func verdict(_ id: String) -> MediaVerdict { all.first { $0.id == id }! }

    // MARK: Barcodes

    /// The number inside what was typed, pasted or scanned, and whether it is a product's barcode.
    public static func barcode(_ raw: String) -> (code: String, verdict: MediaVerdict) {
        let text = String(raw.map { $0.wholeNumberValue.map { Character(String($0)) } ?? $0 })
        // A pasted sentence may hold the number: "Barcode: 6 281007 023450".
        let runs = text.split { !($0.isNumber || $0 == " " || $0 == "-") }.map { $0.filter(\.isNumber) }.filter { !$0.isEmpty }
        if let hit = runs.first(where: { [8, 12, 13, 14].contains($0.count) && valid($0) }), !text.contains("://") { return (full(hit), kind(full(hit))) }
        let digits = text.filter(\.isNumber)
        if text.contains(where: \.isLetter) { return ("", verdict("code-link")) }
        if digits.isEmpty { return ("", verdict("code-empty")) }
        if digits.count > 14 { return ("", verdict("code-long").with("\(digits.count)")) }
        if ![8, 12, 13, 14].contains(digits.count) { return ("", verdict("code-short").with("\(digits.count)")) }
        return ("", verdict("code-digit"))
    }
    private static func kind(_ c: String) -> MediaVerdict {
        if c.count == 13, c.hasPrefix("978") || c.hasPrefix("979") { return verdict("code-book") }
        if c.count == 13 && (c.hasPrefix("2") || c.hasPrefix("02")) || c.count == 12 && c.hasPrefix("2") { return verdict("code-shop") }
        return verdict("code")
    }
    /// The last digit is worked out from the others: from the right, every second digit counts three times.
    private static func checks(_ c: String) -> Bool {
        let d = c.compactMap(\.wholeNumberValue)
        return d.reversed().enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 1 ? 3 : 1) } % 10 == 0
    }
    private static func valid(_ c: String) -> Bool { c.contains { $0 != "0" } && (checks(c) || c.count == 8 && upcE(c) != nil) }
    /// The short American form leaves out zeros; this puts them back.
    private static func upcE(_ c: String) -> String? {
        let d = Array(c); guard d.count == 8, d[0] == "0" || d[0] == "1" else { return nil }
        let m = d[1...6].map(String.init)
        let mid = switch m[5] {
        case "0", "1", "2": m[0] + m[1] + m[5] + "0000" + m[2] + m[3] + m[4]
        case "3": m[0] + m[1] + m[2] + "00000" + m[3] + m[4]
        case "4": m[0] + m[1] + m[2] + m[3] + "00000" + m[4]
        default: m[0] + m[1] + m[2] + m[3] + m[4] + "0000" + m[5]
        }
        let full = String(d[0]) + mid + String(d[7])
        return checks(full) ? full : nil
    }
    private static func full(_ c: String) -> String { c.count == 8 && !checks(c) ? upcE(c) ?? c : c }

    // MARK: Pictures

    /// `gray` is the picture in shades of gray, made small enough that its long side is at most 512.
    public static func photo(width: Int, height: Int, gray: [UInt8], columns: Int) -> MediaVerdict {
        let size = "\(width)×\(height)"
        if min(width, height) < 200 { return verdict("photo-small").with(size) }
        guard columns > 2, gray.count >= columns * 3 else { return verdict("photo-open") }
        let n = Double(gray.count), mean = gray.reduce(0.0) { $0 + Double($1) } / n
        let spread = (gray.reduce(0.0) { $0 + (Double($1) - mean) * (Double($1) - mean) } / n).squareRoot()
        if spread < 3 { return verdict("photo-blank") }
        if mean < 38 { return verdict("photo-dark") }
        if mean > 243 && spread < 22 { return verdict("photo-bright") }
        return sharpest(gray, columns) < 26 ? verdict("photo-blur") : verdict("photo").with(size)
    }
    /// How sharp the sharpest edges are: a clear picture has some edges that change fully within a point or two.
    static func sharpest(_ g: [UInt8], _ w: Int) -> Int {
        let h = g.count / w
        var count = [Int](repeating: 0, count: 1021)
        for y in 1..<(h - 1) { for x in 1..<(w - 1) {
            let i = y * w + x
            count[abs(4 * Int(g[i]) - Int(g[i - 1]) - Int(g[i + 1]) - Int(g[i - w]) - Int(g[i + w]))] += 1
        } }
        var left = max(1, (w - 2) * (h - 2) / 500)      // the top 0.2%
        for v in stride(from: 1020, through: 0, by: -1) { left -= count[v]; if left <= 0 { return v } }
        return 0
    }
}
