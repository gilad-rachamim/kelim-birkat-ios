import XCTest

final class BirkatUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = true }

    // Tuesday in Chanukah, mid-morning
    private func launch(date: String = "2026-12-08T09:00:00Z", seen: Bool = true, args: [String] = []) {
        app.launchEnvironment = ["UITEST_RESET": "1", "UITEST_DATE": date]
        app.launchArguments = ["-seenGuide", seen ? "YES" : "NO"] + args
        app.launch()
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1) // let sheets and page transitions settle
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func tap(_ e: XCUIElement) {
        XCTAssertTrue(e.waitForExistence(timeout: 15), "missing \(e)")
        for _ in 0..<5 where !e.isHittable { app.swipeUp() }
        e.tap()
    }

    private func title() -> String {
        Thread.sleep(forTimeInterval: 1)
        let t = element("pageTitle")
        return t.waitForExistence(timeout: 5) ? t.label : ""
    }

    private func edgeSwipe(from: CGFloat, to: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)))
    }

    func testFirstRunGuide() {
        launch(seen: false)
        XCTAssertTrue(element("guideNext").waitForExistence(timeout: 20))
        audit("0-guide-1")
        tap(element("guideNext"))
        audit("0-guide-2")
        tap(element("guideNext"))
        audit("0-guide-3")
        tap(element("guideNext"))
        XCTAssertTrue(element("open").waitForExistence(timeout: 10))
    }

    func testHomeAndSheets() {
        launch()
        XCTAssertTrue(element("open").waitForExistence(timeout: 20))
        audit("1-home-chanukah")
        let additions = element("additions")
        XCTAssertTrue(additions.waitForExistence(timeout: 5))
        XCTAssertTrue(additions.label.contains("חנוכה"), additions.label)
        app.swipeUp()
        shot("1-home-bottom")
        tap(app.buttons["לשנות ביד את התוספות"])
        audit("2-day-options")
        tap(app.buttons["סגור"])
        tap(app.buttons["עזרה והגדרות"])
        audit("3-help")
        tap(app.buttons["סגור"])
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testEveryPageEveryNusach() {
        for nusach in ["ashkenaz", "sefard", "edot"] {
            // Shabbat that is also Rosh Chodesh in Chanukah is rare; 2026-12-12 is Shabbat Chanukah
            launch(date: "2026-12-12T09:00:00Z", args: ["-nusach", nusach, "-zimun", "YES", "-ten", "YES"])
            tap(element("open"))
            var count = 0
            repeat {
                count += 1
                shot("4-\(nusach)-\(count)")
                if count == 1 || count == 5 { audit("4-\(nusach)-\(count)-audit") }
                app.swipeUp(velocity: .fast)
                app.swipeUp(velocity: .fast)
                shot("4-\(nusach)-\(count)-end")
                let next = app.buttons["הדף הבא"]
                if !next.exists || !next.isEnabled { break }
                next.tap()
            } while count < 12
            XCTAssertGreaterThanOrEqual(count, 6)
            app.terminate()
        }
    }

    func testSwipeTurnsPagesAndBack() {
        launch()
        tap(element("open"))
        let first = title()
        XCTAssertFalse(first.isEmpty)
        app.swipeRight()
        let second = title()
        XCTAssertNotEqual(second, first, "swipe right must turn forward and stay in the reader")
        XCTAssertFalse(second.isEmpty, "swipe right left the reader")
        shot("5-after-swipe-right")
        app.swipeRight()
        let third = title()
        XCTAssertFalse(third.isEmpty, "second swipe right left the reader")
        XCTAssertNotEqual(third, second)
        app.swipeLeft()
        XCTAssertEqual(title(), second, "swipe left must turn back one page")

        // edge swipes: may go back to the cover, must never turn a page
        edgeSwipe(from: 0.995, to: 0.3)
        let afterRightEdge = title()
        print("AUDIT back: right edge -> \(afterRightEdge.isEmpty ? "cover" : afterRightEdge)")
        XCTAssertTrue(afterRightEdge.isEmpty || afterRightEdge == second, "right edge turned a page")
        if afterRightEdge.isEmpty { tap(element("open")); app.swipeRight() }
        let before = title()
        edgeSwipe(from: 0.001, to: 0.8)
        let afterLeftEdge = title()
        print("AUDIT back: left edge -> \(afterLeftEdge.isEmpty ? "cover" : afterLeftEdge)")
        XCTAssertTrue(afterLeftEdge.isEmpty || afterLeftEdge == before, "left edge turned a page")
        XCTAssertTrue(afterRightEdge.isEmpty || afterLeftEdge.isEmpty, "no edge swipe goes back")
        // the back button
        if title().isEmpty { tap(element("open")) }
        tap(app.navigationBars.buttons.element(boundBy: 0))
        XCTAssertTrue(element("open").waitForExistence(timeout: 10), "back button")
    }

    func testBookmarkAndTextSize() {
        launch()
        tap(element("open"))
        app.buttons["הדף הבא"].tap()
        let marked = title()
        tap(app.buttons["לשים סימנייה בדף"])
        for _ in 0..<8 { app.buttons["להגדיל אותיות"].tap() }
        shot("6-bigtext-bookmark")
        app.swipeRight()
        XCTAssertNotEqual(title(), marked, "swipe at the largest text")
        tap(app.navigationBars.buttons.element(boundBy: 0))
        let resume = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "להמשיך מהסימנייה")).firstMatch
        audit("6-home-bookmark")
        tap(resume)
        XCTAssertEqual(title(), marked)
    }
}
