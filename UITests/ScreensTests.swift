import XCTest

/// Walks through the app the way a person would and keeps a picture of every screen.
final class ScreensTests: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true }

    private func launch(_ args: String..., lang: String = "ar", theme: String? = "1", hour: String = "9") {
        app.launchArguments = ["-lang", lang, "-hour", hour] + (theme.map { ["-theme", $0] } ?? []) + args
        // A slow machine may show a permission question after its test has moved on, and it would cover every later test.
        for _ in 0..<3 where permission.exists { permission.tap(); sleep(1) }
        app.launch()
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func wait(_ e: XCUIElement, _ what: String, _ t: TimeInterval = 8) { XCTAssertTrue(e.waitForExistence(timeout: t), what) }
    private func has(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }
    private func tap(_ s: String) {
        let b = app.buttons[s].firstMatch
        wait(b, "button \(s)")
        for _ in 0..<5 where !b.isHittable { app.swipeUp(velocity: .slow) }
        b.tap()
    }
    private let permission = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons.matching(NSPredicate(format: "label IN {'Allow','OK','سماح','موافق'}")).firstMatch
    private func allow(_ t: TimeInterval = 3) {
        if permission.waitForExistence(timeout: t) { permission.tap() }
    }
    private func close() { app.buttons["إغلاق"].firstMatch.tap(); sleep(1) }

    /// New user: onboarding, then log a food and see it on Today. Motion stays on here.
    func testFirstRunAndLogFood() {
        launch("-empty")
        let name = app.textFields["اسمك"]
        wait(name, "onboarding", 20); shot("01-onboarding"); name.tap(); name.typeText("Sara\n")
        tap("التالي"); has("أزيد وزني").tap(); has("أنزل وزني").tap(); shot("02-goals")
        for _ in 0..<3 { tap("التالي"); sleep(1) }
        shot("03-about")
        tap("التالي"); sleep(1); shot("04-height")
        tap("التالي"); tap("التالي"); sleep(1); shot("05-goal-weight"); tap("التالي"); sleep(1); shot("05-weekly")
        tap("التالي")
        let start = app.buttons["ابدأ التسجيل"]
        wait(start, "summary"); sleep(1); shot("06-summary"); start.tap(); allow()

        tap("سجّل الفطور")
        let search = app.textFields["ابحث عن أكل"]
        wait(search, "search"); sleep(1); shot("07-search-empty"); search.tap(); search.typeText("موز")
        let add = app.buttons["أضف موز"]
        wait(add, "banana result"); shot("08-search"); add.tap()
        wait(app.buttons["تم، 1"], "logged count"); shot("09-search-added"); app.buttons["تم، 1"].tap()
        wait(has("موز"), "banana on today"); shot("09-today-logged")
    }

    func testTabs() {
        // A launch argument outranks the saved setting, so with "-theme" the button could never change anything.
        launch("-demo", "-still", theme: nil)
        wait(has("وجباتك"), "today", 20)
        // Every single tap changes the appearance, whichever one an earlier test left behind. The pictures are taken in light.
        let dark = "الوضع الداكن", light = "الوضع الفاتح"
        var now = app.buttons[dark].firstMatch.exists ? dark : light
        for i in 0..<5 where i < 4 || now == light {
            let then = now == dark ? light : dark
            app.buttons[now].firstMatch.tap(); wait(app.buttons[then].firstMatch, "tap \(i + 1): \(then)"); now = then
        }
        shot("10-today"); app.swipeUp(); shot("11-today-lower"); app.swipeUp(); shot("12-today-end")
        app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast)
        tap("اليوميات"); wait(has("يوميات"), "diary"); shot("13-diary")
        let entry = has("كبسة دجاج"); wait(entry, "entry"); entry.tap(); wait(app.buttons["حجم الحصة"], "detail"); shot("14-food-detail"); close()
        app.navigationBars.buttons.firstMatch.tap()
        tab("الخطة"); wait(has("كل الأنواع"), "plan"); shot("20-recipes"); app.swipeUp(); shot("21-recipes-lower"); app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast)
        tap("خطتي"); tap("ابنِ خطتك"); wait(has("وش وجبات يومك؟"), "plan builder"); sleep(1); shot("22-plan-meals")
        app.buttons["الغداء"].firstMatch.tap(); sleep(1); shot("22-plan-two-meals")
        app.swipeUp(); app.buttons["كل اللحوم"].firstMatch.tap(); shot("22-plan-without"); app.swipeUp(); app.swipeUp(); shot("22-plan-kitchens")
        app.buttons["أنشئ خطة 7 أيام"].firstMatch.tap(); sleep(3); shot("22-plan")
        tap("المقاضي"); sleep(1); shot("23-groceries")
        tab("التقدم"); wait(has("الحالي"), "progress"); shot("30-progress"); app.swipeUp(); shot("31-progress-lower")
        tab("المدرب"); wait(has("وش آكل الحين"), "coach"); shot("40-coach"); app.swipeUp(); shot("41-coach-lower")
        tab("اليوم"); app.buttons["المزيد"].firstMatch.tap(); wait(has("مكتبتي"), "more"); shot("50-more")
    }

    /// Every way to log opens from the + menu.
    func testAddMenu() {
        launch("-demo", "-still")
        wait(has("وجباتك"), "today", 20)
        for (i, t) in ["باركود", "قلها بصوتك", "صوّر وجبتك", "صوّر ملصق منتج ويقراه Claude", "سريعة", "ماء", "وزن", "تمرين", "صيام"].enumerated() {
            tab("تسجيل"); if i == 0 { wait(has("وش تبي تسجل"), "add menu"); shot("60-add") }
            tap(t); sleep(1); if i == 0 { allow(15) }
            wait(app.buttons["إغلاق"].firstMatch, "\(t) opened"); shot("6\(i + 1)-sheet"); close()
        }
    }

    /// A wrong barcode says so at once, and the guide explains what is accepted.
    func testBarcodeCheckAndGuide() {
        launch("-demo", "-still"); wait(has("وجباتك"), "today", 20)
        tab("تسجيل"); tap("باركود"); allow(6)
        let field = app.textFields["أو اكتب رقم الباركود"].firstMatch; wait(field, "barcode field"); field.tap(); field.typeText("6281007023451")
        app.buttons["بحث"].firstMatch.tap(); wait(has("فيه رقم غلط أو ناقص في الباركود"), "wrong digit"); sleep(1); shot("72-barcode-wrong")
        app.buttons["دليل الصور والباركود"].firstMatch.tap(); wait(has("الباركود المقبول"), "guide"); sleep(1); shot("73-media-guide"); app.swipeUp(); sleep(1); shot("74-media-guide-lower")
    }

    /// Favourites have their own page; exercises and routines can be changed; foods move between meals.
    func testManage() {
        launch("-demo", "-still"); wait(has("وجباتك"), "today", 20)
        tab("الخطة"); let favs = app.buttons["favourites"].firstMatch; wait(favs, "favourites row"); shot("80-recipes-favourites"); favs.tap()
        wait(has("تصفّح الوصفات"), "favourites page"); sleep(1); shot("81-favourites-empty"); app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        app.buttons["إضافة للمفضلة"].firstMatch.tap(); wait(has("في المفضلة، وتلقاها في صفحة الوصفات"), "where favourites are"); sleep(4)
        favs.tap(); sleep(1); shot("82-favourites"); app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        tab("تسجيل"); tap("تمرين"); let edit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "عدّل مشي سريع")).firstMatch
        wait(edit, "today's exercise"); sleep(1); shot("83-exercises"); edit.tap(); wait(app.buttons["احذف التمرين"], "edit an exercise"); sleep(1); shot("84-exercise-edit"); app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        tap("جداولي"); tap("احفظ تمارين اليوم كجدول"); wait(app.buttons["احفظ الجدول"], "routine editor"); sleep(1); shot("85-routine-edit")
        tap("أضف تمرين"); wait(app.buttons["مشي بطيء (3 كم/س)"].firstMatch, "exercise list"); app.buttons["مشي بطيء (3 كم/س)"].firstMatch.tap(); wait(app.buttons["أضفه للجدول"], "exercise for the routine"); app.buttons["أضفه للجدول"].tap(); sleep(1)
        wait(app.buttons["احفظ الجدول"], "back in the editor"); shot("86-routine-two"); app.buttons["احفظ الجدول"].tap(); wait(app.buttons["سجّله كله"], "routine card"); sleep(3); shot("87-routines"); close()
        tab("اليوم"); app.swipeDown(velocity: .fast); tap("اليوميات"); wait(app.buttons["تعديل"].firstMatch, "diary"); app.buttons["تعديل"].firstMatch.tap(); sleep(1)
        has("بيض مسلوق").tap(); sleep(1); shot("88-diary-edit"); app.buttons["نقل لوجبة"].firstMatch.tap(); sleep(1); shot("89-diary-move"); app.buttons["العشاء"].firstMatch.tap(); wait(has("انتقل إلى العشاء"), "moved"); shot("89b-diary-moved")
    }

    /// Typed text goes through the phrase parser, the review list and the diary.
    func testTypedPhrase() {
        launch("-demo", "-still"); wait(has("وجباتك"), "today", 20)
        tab("تسجيل"); tap("قلها بصوتك")
        let field = app.textViews.firstMatch.waitForExistence(timeout: 3) ? app.textViews.firstMatch : app.textFields.firstMatch
        field.tap(); field.typeText("بيضتين و100 جرام رز")
        tap("عرض الأصناف"); wait(app.buttons["تسجيل 2 أصناف"], "two foods parsed"); shot("70-review")
        app.buttons["تسجيل 2 أصناف"].tap(); pick("الغداء", "71-which-meal")
        XCTAssertFalse(app.buttons["تسجيل 2 أصناف"].waitForExistence(timeout: 2))
    }

    /// The meal is asked last, on a sheet over whatever was open.
    private func pick(_ meal: String, _ name: String) {
        wait(has("وين تضيفها؟"), "meal sheet"); sleep(1); shot(name)
        let all = app.buttons.matching(NSPredicate(format: "label == %@", meal)).allElementsBoundByIndex
        all.last { $0.isHittable }?.tap(); sleep(1)
    }

    /// A recipe: the short page, the full one, and cooking to the end for one person.
    func testRecipe() {
        launch("-demo", "-still"); wait(has("وجباتك"), "today", 20)
        tab("الخطة"); wait(app.buttons["سعودي"].firstMatch, "kitchens"); app.buttons["سعودي"].firstMatch.tap(); wait(has("وصفة بمقاديرها وأوقاتها"), "a kitchen"); sleep(1); shot("23b-kitchen")
        app.navigationBars.buttons.firstMatch.tap(); sleep(1); tap("أضفها ليومك")
        wait(has("كم أكلت منها؟"), "how much"); shot("24-how-much"); app.buttons["إضافة"].firstMatch.tap(); pick("العشاء", "25-which-meal")
        has("تناسب الباقي من يومك").tap(); wait(app.buttons["الوصفة بالتفصيل"], "recipe"); sleep(1); shot("26-recipe"); app.swipeUp(); shot("27-recipe-lower"); app.swipeDown(velocity: .fast); sleep(1)
        tap("الوصفة بالتفصيل"); wait(app.buttons["ابدأ الطبخ"], "full recipe"); shot("28-full"); app.swipeUp(); shot("29-full-steps")
        app.buttons["ابدأ الطبخ"].tap(); sleep(1); shot("29b-cook")
        for _ in 0..<40 where !app.buttons["سجّل اللي أكلته"].exists { (app.buttons["التالي"].exists ? app.buttons["التالي"] : app.buttons["خلصت"]).firstMatch.tap(); usleep(400_000) }
        wait(app.buttons["سجّل اللي أكلته"], "end of cooking"); shot("29c-cooked")
    }

    /// The coach answers from the phone and turns other subjects away, and a recipe it wrote is added only after it was read to the end.
    func testCoach() {
        launch("-demo", "-still"); wait(has("وجباتك"), "today", 20)
        wait(has("اسأل المدرب"), "the card on today"); tab("المدرب"); tap("كم سعرة في الكبسة؟"); wait(has("من جوالك، بدون توكن"), "a local answer")
        let box = app.textFields["اسأل المدرب"].exists ? app.textFields["اسأل المدرب"] : app.textViews["اسأل المدرب"]
        box.tap(); box.typeText("من هو مؤسس الدولة الأموية"); app.buttons["إرسال"].tap(); wait(has("هذا خارج شغلي"), "another subject"); sleep(1); shot("42-coach-talk")

        launch("-demo", "-still", "-made"); wait(has("وجباتك"), "today", 20); tab("المدرب"); wait(has("راجع الوصفة"), "a proposal"); sleep(1); shot("43-coach-recipe")
        has("راجع الوصفة").tap(); wait(app.buttons["كمّل المراجعة"], "review"); sleep(1); shot("44-review")
        XCTAssertFalse(app.buttons["أضفها لوصفاتي"].exists, "not before it is read")
        for i in 0..<12 where !app.buttons["أضفها لوصفاتي"].exists { app.buttons["كمّل المراجعة"].tap(); sleep(1); if i == 1 { shot("45-review-steps") } }
        wait(app.buttons["أضفها لوصفاتي"], "read to the end"); shot("46-review-end"); app.buttons["أضفها لوصفاتي"].tap(); wait(has("في وصفاتك"), "kept"); sleep(1)
        tab("الخطة"); tap("من المدرب"); wait(has("كتبها المدرب وراجعتها أنت"), "its shelf"); sleep(1); shot("47-coach-shelf")
        has("مكرونة بشاميل بالدجاج").tap(); wait(app.buttons["الوصفة بالتفصيل"], "like a built-in one"); sleep(1); shot("48-coach-kept")
    }

    func testMoreAndSync() {
        // Without the launch switches for look and language: they would win over the buttons this test presses.
        app.launchArguments = ["-demo", "-still", "-AppleLanguages", "(ar)"]; app.launch(); wait(has("وجباتك"), "today", 20)
        app.buttons["متصل بالإنترنت"].firstMatch.tap(); wait(has("كل شي محفوظ"), "sync sheet"); shot("80-sync"); app.swipeDown(velocity: .fast); sleep(1)
        app.buttons["المزيد"].firstMatch.tap()
        for (i, t) in ["الأهداف", "التغذية", "مكتبتي", "التقرير الأسبوعي", "التذكيرات", "الإعدادات", "التصدير والنسخ الاحتياطي", "عن التطبيق ومصادر البيانات"].enumerated() {
            tap(t); sleep(1); shot("8\(i + 1)-more")
            XCTAssertTrue(app.buttons["الوضع الداكن"].firstMatch.exists && app.buttons["English"].firstMatch.exists, "look buttons on \(t)")
            if t == "الإعدادات" { let b = has("إعدادات متقدمة"); for _ in 0..<4 where !b.isHittable { app.swipeUp() }; b.tap(); sleep(1); wait(has("اربط سيرفرك مع Claude"), "advanced"); shot("89-advanced"); app.navigationBars.buttons.firstMatch.tap(); sleep(1) }
            app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        }
        app.buttons["الوضع الداكن"].firstMatch.tap(); wait(app.buttons["الوضع الفاتح"].firstMatch, "dark"); shot("97-dark-more")
        app.buttons["English"].firstMatch.tap(); wait(has("Your meals"), "English"); shot("98-english")
    }

    /// The Shortcut guide for a watch's steps: every step shows, and going back returns to the one before.
    func testStepsGuide() {
        launch("-demo", "-still"); wait(has("وجباتك"), "today", 20)
        app.buttons["المزيد"].firstMatch.tap(); tap("الخطوات"); has("طريقة تجهيز الاختصار").tap()
        for i in 1...12 {
            wait(app.navigationBars["الخطوة \(i) من 12"], "step \(i)"); if [1, 2, 7, 11].contains(i) { shot("88-guide-\(i)") }
            if i == 12 { tap("السابق"); wait(app.navigationBars["الخطوة 11 من 12"], "back"); tap("التالي"); tap("خلصت") } else { tap("التالي") }
        }
        wait(has("طريقة تجهيز الاختصار"), "steps page")
    }

    func testEnglishDark() {
        launch("-demo", "-still", lang: "en", theme: "2", hour: "22.8")
        wait(has("Your meals"), "today", 20); shot("90-en-today"); app.swipeUp(); shot("91-en-today-lower"); app.swipeDown(velocity: .fast)
        tab("Plan"); wait(has("All types"), "plan"); shot("92-en-plan")
        tab("Progress"); wait(has("Current"), "progress"); shot("93-en-progress")
        tab("Coach"); wait(has("What should I eat now"), "coach"); shot("94-en-coach")
        tab("Log"); wait(has("What do you want to log"), "add"); shot("95-en-add"); tap("Search"); let f = app.textFields["Search foods"]; wait(f, "search"); f.tap(); f.typeText("chicken"); sleep(1); shot("96-en-search")
    }
    private func tab(_ t: String) { let b = app.buttons.matching(NSPredicate(format: "label == %@", t)); wait(b.firstMatch, "tab \(t)"); b.element(boundBy: b.count - 1).tap(); sleep(1) }
}
