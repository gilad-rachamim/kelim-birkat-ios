import Foundation
import SwiftUI

/// Today's choices. Nothing here leaves the phone; manual changes last until the app is closed.
final class Session: ObservableObject {
    @Published var night: Bool
    @Published var manual: Set<Occasion>?
    @Published private(set) var day: Date

    init() {
        let t = HebrewDay.mealTime(now: Session.now(), diaspora: UserDefaults.standard.bool(forKey: "diaspora"))
        day = t.day
        night = t.night
    }

    static func now() -> Date {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["UITEST_DATE"], let d = ISO8601DateFormatter().date(from: s) {
            return d
        }
        #endif
        return Date()
    }

    /// Called when the app returns to the screen: a new meal starts from the clock again.
    func refresh(diaspora: Bool) {
        let t = HebrewDay.mealTime(now: Session.now(), diaspora: diaspora)
        if t.day != day {
            day = t.day
            night = t.night
            manual = nil
        }
    }

    var date: Date { HebrewDay.hebrewDate(day: day, night: night) }

    func label(night: Bool) -> String { HebrewDay.label(HebrewDay.hebrewDate(day: day, night: night)) }

    func occasions(diaspora: Bool, jerusalem: Bool) -> Set<Occasion> {
        manual ?? HebrewDay.occasions(on: date, diaspora: diaspora, jerusalem: jerusalem)
    }

    /// Saturday night: the meal is after Shabbat went out.
    var motzaeiShabbat: Bool { night && HebrewDay.gregorian().component(.weekday, from: day) == 7 }
}
