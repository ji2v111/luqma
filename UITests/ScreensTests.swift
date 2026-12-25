import XCTest

final class ScreensTests: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func wait(_ e: XCUIElement, _ what: String, _ t: TimeInterval = 8) { XCTAssertTrue(e.waitForExistence(timeout: t), what) }
    private func has(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }

    /// New user: onboarding, then log a food and see it on Today.
    func testFirstRunAndLogFood() {
        app.launch()
        let name = app.textFields["اسمك"]
        wait(name, "onboarding"); name.tap(); name.typeText("Sara")
        shot("01-onboarding")
        let next = app.buttons["التالي"]
        next.tap(); has("أنزل وزني").tap(); shot("02-goals")
        for _ in 0..<5 { next.tap() }
        shot("03-weekly")
        next.tap()
        let start = app.buttons["ابدأ التسجيل"]
        wait(start, "summary"); shot("04-summary"); start.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons.matching(NSPredicate(format: "label == 'Allow'")).firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }

        let log = app.buttons["سجّل الفطور"]
        wait(log, "today")
        if !log.isHittable { app.swipeUp(velocity: .slow) }
        log.tap()
        let search = app.searchFields.firstMatch
        wait(search, "search"); search.tap(); search.typeText("موز")
        let add = app.buttons["أضف موز"]
        wait(add, "banana result"); shot("05-search"); add.tap()
        let done = app.buttons["تم (1)"]
        wait(done, "logged count"); done.tap()
        wait(has("موز"), "banana on today")
        shot("06-today-logged")
    }

    /// Every main screen opens with data in it.
    func testScreens() {
        app.launchArguments = ["-demo"]
        app.launch()
        wait(has("السعرات"), "today", 15)
        _ = has("الوجبات").waitForExistence(timeout: 8)
        shot("10-today"); app.swipeUp(); shot("11-today-lower")
        app.swipeDown(); app.swipeDown()
        app.buttons["تفاصيل التغذية"].tap(); shot("12-nutrition")
        app.buttons["العناصر"].tap(); shot("13-nutrients")
        app.navigationBars.buttons.firstMatch.tap()
        let diary = app.buttons["عرض اليوميات كاملة"]
        app.swipeUp(); wait(diary, "diary link"); diary.tap(); shot("14-diary")
        let entry = has("كبسة دجاج"); wait(entry, "entry"); entry.tap(); wait(has("حجم الحصة"), "detail"); shot("15-food-detail")
        app.buttons["إغلاق"].firstMatch.tap()

        tab("الخطة"); wait(has("كل الأنواع"), "plan"); shot("20-recipes")
        app.buttons["خطتي"].tap(); app.buttons["أنشئ خطة 7 أيام"].tap(); wait(has("سجّل"), "plan made"); shot("21-plan")
        app.buttons["المقاضي"].tap(); shot("22-groceries")
        tab("التقدم"); wait(has("هذا الأسبوع"), "progress"); shot("30-progress"); app.swipeUp(); shot("31-progress-lower")
        tab("المدرب"); wait(has("تحليل أسبوعك"), "coach"); shot("40-coach")
        tab("تسجيل"); wait(has("وش تبي تسجل"), "add menu"); shot("50-add")
        for (i, t) in ["مسح باركود", "تسجيل صوتي", "تصوير الوجبة", "ماء", "وزن", "تمرين", "صيام"].enumerated() {
            if i > 0 { tab("تسجيل") }
            let b = app.buttons[t]; wait(b, t); if !b.isHittable { app.swipeUp() }; b.tap()
            sleep(1)
            let ok = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons.matching(NSPredicate(format: "label IN {'Allow','OK'}")).firstMatch
            if i == 0, ok.waitForExistence(timeout: 3) { ok.tap() }
            wait(app.buttons["إغلاق"].firstMatch, "\(t) opened"); shot("6\(i)-sheet"); app.buttons["إغلاق"].firstMatch.tap(); sleep(1)
        }
    }

    /// Voice text goes through the parser, review list and diary without a microphone.
    func testTypedPhrase() {
        app.launchArguments = ["-demo"]; app.launch()
        wait(has("السعرات"), "today", 15)
        tab("تسجيل"); let b = app.buttons["تسجيل صوتي"]; wait(b, "voice"); b.tap()
        let field = app.textViews.firstMatch.waitForExistence(timeout: 3) ? app.textViews.firstMatch : app.textFields.firstMatch
        field.tap(); field.typeText("بيضتين و100 جرام رز")
        app.buttons["عرض الأصناف"].tap()
        wait(app.buttons["تسجيل 2 أصناف"], "two foods parsed"); shot("70-review")
        app.buttons["تسجيل 2 أصناف"].tap()
        XCTAssertFalse(app.buttons["تسجيل 2 أصناف"].waitForExistence(timeout: 2))
    }

    func testMoreMenu() {
        app.launchArguments = ["-demo"]; app.launch()
        let more = app.buttons["المزيد"]; wait(more, "more", 15); more.tap(); wait(has("الملف الشخصي"), "menu"); shot("80-more")
        for (i, t) in ["الأهداف", "وجباتي ووصفاتي وأغذيتي", "التقرير الأسبوعي", "التذكيرات", "الإعدادات", "التصدير والنسخ الاحتياطي"].enumerated() {
            let b = app.buttons[t]; wait(b, t); b.tap(); sleep(1); shot("8\(i + 1)-more"); app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        }
    }
    private func tab(_ t: String) { app.tabBars.buttons[t].tap() }
}
