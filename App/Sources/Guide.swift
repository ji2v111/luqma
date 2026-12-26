import SwiftUI
import LuqmaCore

/// How to bring the watch's steps from Health, one screen a step. web/src/guide.js shows the same pictures.
struct ShortcutGuide: View {
    private struct Step { var img: String?, title: String, text: String, word: String? = nil, open = false }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(AppModel.self) private var model
    /// Kept, since the user goes back and forth between Luqma and Shortcuts.
    @AppStorage("guideStep") private var at = 0
    @State private var back = false
    private let steps: [Step] = [
        Step(img: "new", title: L("أنشئ اختصارًا جديدًا"), text: L("افتح تطبيق الاختصارات Shortcuts، واضغط علامة الزائد فوق."), open: true),
        Step(img: "find", title: L("أضف البحث في صحتي"), text: L("اضغط خانة البحث تحت، واكتب هالكلمة، ثم اختر Find Health Samples."), word: "Health"),
        Step(img: "today", title: L("حدّد خطوات اليوم"), text: L("خلّ Type على Steps. بعدها اضغط is in the last وغيّرها إلى is today.")),
        Step(img: "source", title: L("اختر الساعة فقط"), text: L("اضغط Add Filter واختر Source، ثم ساعتك بدل iPhone اللي في الصورة. كذا ما تنحسب الخطوات مرتين.")),
        Step(img: "stats", title: L("أضف الجمع"), text: L("ارجع لخانة البحث تحت، واكتب هالكلمة، ثم اختر Calculate Statistics."), word: "Statistics"),
        Step(img: "sum", title: L("خلّه يجمع الخطوات"), text: L("اضغط كلمة Average الزرقاء، واختر Sum.")),
        Step(img: nil, title: L("أضف لقمة"), text: L("من خانة البحث اكتب هالكلمة، واختر تسجيل الخطوات، وحط فيه نتيجة Sum."), word: "Luqma"),
        Step(img: "name", title: L("سمّه"), text: L("اضغط الاسم فوق، ثم Rename، واكتب هالاسم. بعدها ارجع بالسهم."), word: "Steps To Luqma"),
        Step(img: "auto", title: L("افتح الأتمتة"), text: L("اضغط Automation تحت، ثم علامة الزائد فوق.")),
        Step(img: "autoapp", title: L("اختر App"), text: L("انزل في القائمة واضغط App.")),
        Step(img: "autowhen", title: L("حدّد متى يشتغل"), text: L("اضغط Choose واختر لقمة. خلّ Is Opened وRun Immediately مختارين، ثم Next.")),
        Step(img: nil, title: L("اختر اختصارك"), text: L("اضغط Steps To Luqma من القائمة. خلص التجهيز، وتوصل خطواتك لحالها."))
    ]
    private var i: Int { min(max(at, 0), steps.count - 1) }

    var body: some View {
        let s = steps[i], last = i == steps.count - 1
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 5) { ForEach(steps.indices, id: \.self) { k in Capsule().fill(k <= i ? Color.brand : .brandSoft).frame(height: 5) } }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 14) {
                    picture(s)
                    Text(s.title).lq(25, .bold).accessibilityAddTraits(.isHeader)
                    Text(s.text).lq(17).lineSpacing(6)
                    if let w = s.word { word(w) }
                    if s.open { Button(L("افتح تطبيق الاختصارات")) { openURL(URL(string: "shortcuts://create-shortcut")!) }.buttonStyle(.soft) }
                    if i == 0 { Text(L("الصور من آيفون لغته الإنجليزية. تلقى نفس الأزرار في نفس الأماكن بأسمائها العربية، فابحث عن الكلمة بالعربي.")).lq(14, .regular, .mute).lineSpacing(4) }
                }
                .id(i).transition(.asymmetric(insertion: .move(edge: back ? .leading : .trailing).combined(with: .opacity), removal: .opacity))
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
        }
        .background(Color.page.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 10) {
                if i > 0 { Button(L("السابق")) { go(i - 1) }.buttonStyle(.soft).frame(width: 120) }
                Button(last ? L("خلصت") : L("التالي")) { if last { at = 0; model.toast = nil; dismiss() } else { go(i + 1) } }.buttonStyle(.primary)
            }
            .padding(.horizontal, 20).padding(.vertical, 12).background(Color.page)
        }
        .sensoryFeedback(.selection, trigger: i)
        .titled(L("الخطوة %@ من %@", "\(i + 1)", "\(steps.count)"))
    }
    private func go(_ n: Int) { back = n < i; animate(.spring(response: 0.45, dampingFraction: 0.86)) { at = n } }
    @ViewBuilder private func picture(_ s: Step) -> some View {
        Group {
            if let n = s.img, let p = Bundle.main.path(forResource: "guide-" + n, ofType: "webp"), let u = UIImage(contentsOfFile: p) {
                Image(uiImage: u).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).frame(maxHeight: 400).accessibilityLabel(s.title)
            } else { Icon(s.word == nil ? "check" : "sneaker-move", 44).foregroundStyle(Color.brand).frame(width: 96, height: 96).background(Color.brandSoft, in: Circle()).padding(34) }
        }
        .frame(maxWidth: .infinity, minHeight: 126).padding(12)
        .background(s.img == nil ? Color.card : Color(hex: 0xF2F1F6), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 16, y: 10)
    }
    private func word(_ w: String) -> some View {
        Button { UIPasteboard.general.string = w; model.toast = L("انتسخت الكلمة") } label: {
            HStack { Text(verbatim: w).lq(22, .bold); Spacer(); Icon("copy", 18).foregroundStyle(Color.brand); Text(L("نسخ")).lq(15, .semi, .brand) }
                .padding(.horizontal, 20).frame(minHeight: 60).background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.brand.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [7, 5])) }
        }
        .buttonStyle(.press)
    }
}
