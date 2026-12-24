import XCTest
@testable import Birkat

final class BirkatTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Jerusalem")!

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func on(_ y: Int, _ m: Int, _ d: Int, diaspora: Bool = false, jerusalem: Bool = false) -> Set<Occasion> {
        HebrewDay.occasions(on: date(y, m, d), diaspora: diaspora, jerusalem: jerusalem, zone: zone)
    }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testYear5787() {
        XCTAssertTrue(on(2026, 9, 12).isSuperset(of: [.roshHashana, .yomTov, .shabbat]))
        XCTAssertFalse(on(2026, 9, 12).contains(.roshChodesh))
        XCTAssertEqual(on(2026, 9, 26), [.sukkot, .yomTov, .shabbat])
        XCTAssertEqual(on(2026, 10, 3), [.shemini, .yomTov, .shabbat])
        XCTAssertEqual(on(2027, 3, 23), [.purim])
        XCTAssertEqual(on(2027, 4, 22), [.pesach, .yomTov])
        XCTAssertEqual(on(2027, 6, 11), [.shavuot, .yomTov])
    }

    func testChanukah5787() {
        XCTAssertFalse(on(2026, 12, 4).contains(.chanukah))
        for d in 5...12 { XCTAssertTrue(on(2026, 12, d).contains(.chanukah), "\(d) Dec 2026") }
        XCTAssertFalse(on(2026, 12, 13).contains(.chanukah))
    }

    func testPurimKatanAddsNothing() {
        XCTAssertEqual(on(2027, 2, 21), [])
        XCTAssertEqual(on(2027, 2, 22, jerusalem: true), [])
    }

    func testChanukah2020() {
        XCTAssertFalse(on(2020, 12, 10).contains(.chanukah))
        for d in 11...18 { XCTAssertTrue(on(2020, 12, d).contains(.chanukah), "\(d) Dec 2020") }
        XCTAssertFalse(on(2020, 12, 19).contains(.chanukah))
    }

    func testRoshChodeshInChanukah() {
        XCTAssertTrue(on(2024, 12, 31).isSuperset(of: [.roshChodesh, .chanukah]))
        XCTAssertTrue(on(2025, 1, 1).isSuperset(of: [.roshChodesh, .chanukah]))
    }

    func testMigdol() {
        func has(_ o: Set<Occasion>, _ n: Nusach, _ motzash: Bool = false) -> Bool {
            HebrewDay.flags(o, nusach: n, zimun: false, ten: false, motzaeiShabbat: motzash).contains("migdol")
        }
        for n in Nusach.allCases {
            XCTAssertFalse(has([], n))
            XCTAssertFalse(has([.chanukah], n))
            XCTAssertTrue(has([.shabbat], n))
            XCTAssertTrue(has([.roshChodesh], n))
            XCTAssertTrue(has([.pesach, .cholHamoed], n))
            XCTAssertTrue(has([.sukkot, .yomTov], n))
        }
        XCTAssertTrue(has([], .edot, true))
        XCTAssertTrue(has([.purim], .edot))
        XCTAssertFalse(has([], .ashkenaz, true))
        XCTAssertFalse(has([.purim], .sefard))
    }

    func testMealTimeAndSunset() {
        let noon = HebrewDay.mealTime(now: date(2026, 12, 24, 12), diaspora: false, zone: zone)
        XCTAssertFalse(noon.night)
        let late = HebrewDay.mealTime(now: date(2026, 12, 25, 1), diaspora: false, zone: zone)
        XCTAssertTrue(late.night)
        XCTAssertEqual(late.day, date(2026, 12, 24, 12))
        let winter = HebrewDay.jerusalemSunset(date(2026, 12, 24), zone: zone)
        XCTAssertEqual(winter.timeIntervalSince(date(2026, 12, 24, 16)) / 60, 44, accuracy: 8)
        let summer = HebrewDay.jerusalemSunset(date(2027, 6, 21), zone: zone)
        XCTAssertEqual(summer.timeIntervalSince(date(2027, 6, 21, 19)) / 60, 48, accuracy: 8)
    }

    /// Every page of every nusach, on every day of 5787, with and without zimun: no leftover markers.
    func testTextsResolveAllYear() {
        var day = date(2026, 9, 12)
        var seen: Set<Set<String>> = []
        for _ in 0..<386 {
            let o = HebrewDay.occasions(on: day, zone: zone)
            for n in Nusach.allCases {
                for (zimun, ten) in [(false, false), (true, false), (true, true)] {
                    let f = HebrewDay.flags(o, nusach: n, zimun: zimun, ten: ten, motzaeiShabbat: false)
                    guard seen.insert(f.union([n.rawValue])).inserted else { continue }
                    let pages = Book.shared.pages(n, f)
                    XCTAssertGreaterThanOrEqual(pages.count, 6)
                    for p in pages {
                        let visible = p.blocks.filter { $0.visible(f) }
                        XCTAssertFalse(visible.isEmpty, "\(n.rawValue) \(p.key) \(f)")
                        for b in visible {
                            let t = Block.resolve(b.t, f)
                            XCTAssertFalse(t.isEmpty || t.contains("{{") || t.contains("}}") || t.contains("<"),
                                           "\(n.rawValue) \(p.key): \(t)")
                        }
                    }
                }
            }
            day = day.addingTimeInterval(86400)
        }
    }
}
