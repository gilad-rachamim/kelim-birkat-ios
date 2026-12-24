import Foundation

/// The occasions that add words to Birkat HaMazon.
enum Occasion: String, CaseIterable, Identifiable {
    case shabbat, roshChodesh, yomTov, cholHamoed, pesach, shavuot, sukkot, shemini, roshHashana, chanukah, purim

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shabbat: return "שבת"
        case .roshChodesh: return "ראש חודש"
        case .yomTov: return "יום טוב"
        case .cholHamoed: return "חול המועד"
        case .pesach: return "פסח"
        case .shavuot: return "שבועות"
        case .sukkot: return "סוכות"
        case .shemini: return "שמיני עצרת"
        case .roshHashana: return "ראש השנה"
        case .chanukah: return "חנוכה"
        case .purim: return "פורים"
        }
    }
}

/// Pure date logic. Months are numbered as Foundation's Hebrew calendar does:
/// Tishrei 1 ... Kislev 3 ... Adar I 6 (leap years only), Adar / Adar II 7, Nisan 8 ... Elul 13.
enum HebrewDay {
    static func calendar(_ zone: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .hebrew)
        c.timeZone = zone
        return c
    }

    static func gregorian(_ zone: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    static func occasions(on date: Date, diaspora: Bool = false, jerusalem: Bool = false,
                          zone: TimeZone = .current) -> Set<Occasion> {
        let cal = calendar(zone)
        let c = cal.dateComponents([.month, .day], from: date)
        guard let month = c.month, let day = c.day else { return [] }
        var out: Set<Occasion> = []

        if gregorian(zone).component(.weekday, from: date) == 7 { out.insert(.shabbat) }
        if day == 30 || (day == 1 && month != 1) { out.insert(.roshChodesh) }

        switch (month, day) {
        case (1, 1), (1, 2):
            out.formUnion([.roshHashana, .yomTov])
        case (1, 15):
            out.formUnion([.sukkot, .yomTov])
        case (1, 16):
            out.formUnion([.sukkot, diaspora ? .yomTov : .cholHamoed])
        case (1, 17...21):
            out.formUnion([.sukkot, .cholHamoed])
        case (1, 22):
            out.formUnion([.shemini, .yomTov])
        case (1, 23) where diaspora:
            out.formUnion([.shemini, .yomTov])
        case (8, 15), (8, 21):
            out.formUnion([.pesach, .yomTov])
        case (8, 16):
            out.formUnion([.pesach, diaspora ? .yomTov : .cholHamoed])
        case (8, 17...20):
            out.formUnion([.pesach, .cholHamoed])
        case (8, 22) where diaspora:
            out.formUnion([.pesach, .yomTov])
        case (10, 6):
            out.formUnion([.shavuot, .yomTov])
        case (10, 7) where diaspora:
            out.formUnion([.shavuot, .yomTov])
        case (7, 14) where !jerusalem, (7, 15) where jerusalem:
            out.insert(.purim)
        default:
            break
        }

        // Chanukah: eight days from 25 Kislev (Kislev has 29 or 30 days, so count back by date).
        for back in 0..<8 {
            guard let earlier = cal.date(byAdding: .day, value: -back, to: date) else { continue }
            let e = cal.dateComponents([.month, .day], from: earlier)
            if e.month == 3 && e.day == 25 { out.insert(.chanukah) }
        }
        return out
    }

    /// Text flags for a set of occasions, as used by texts.json.
    static func flags(_ o: Set<Occasion>, nusach: Nusach, zimun: Bool, ten: Bool, motzaeiShabbat: Bool) -> Set<String> {
        var f: Set<String> = []
        for x in o {
            switch x {
            case .shabbat: f.insert("shabbat")
            case .roshChodesh: f.insert("rc")
            case .yomTov: f.insert("yomtov")
            case .cholHamoed: f.insert("chm")
            case .roshHashana: f.insert("rh")
            default: f.insert(x.rawValue)
            }
        }
        if f.contains("rc") || f.contains("yomtov") || f.contains("chm") { f.insert("yaaleh") }
        if f.contains("chanukah") || f.contains("purim") { f.insert("nisim") }
        if !o.isEmpty { f.insert("special") } else { f.insert("weekday") }
        if !f.isDisjoint(with: ["pesach", "shavuot", "sukkot", "shemini"]) { f.insert("moed") }
        // "Migdol" on days with Musaf; Edot HaMizrach also on Motzaei Shabbat and Purim.
        let musaf = !f.isDisjoint(with: ["shabbat", "rc", "yomtov", "chm"])
        if musaf || (nusach == .edot && (motzaeiShabbat || f.contains("purim"))) { f.insert("migdol") }
        if f.contains("yomtov") && f.contains("shabbat") { f.insert("ytshabbat") }
        if f.contains("rh") && f.contains("shabbat") { f.insert("rhshabbat") }
        if zimun {
            f.insert("zimun")
            if ten { f.insert("ten") }
        }
        return f
    }

    /// What is added to the blessing, in words.
    static func additionNames(_ o: Set<Occasion>) -> [String] {
        var out: [String] = []
        if o.contains(.shabbat) { out.append("רצה (שבת)") }
        if !o.isDisjoint(with: [.roshChodesh, .yomTov, .cholHamoed]) { out.append("יעלה ויבוא") }
        if o.contains(.chanukah) { out.append("על הניסים (חנוכה)") }
        if o.contains(.purim) { out.append("על הניסים (פורים)") }
        if !out.isEmpty { out.append("הרחמן של היום") }
        return out
    }

    static func gematria(_ n: Int) -> String {
        var rest = n % 1000
        var letters = ""
        let table: [(Int, String)] = [(400, "ת"), (300, "ש"), (200, "ר"), (100, "ק"), (90, "צ"), (80, "פ"), (70, "ע"),
                                      (60, "ס"), (50, "נ"), (40, "מ"), (30, "ל"), (20, "כ"), (10, "י"), (9, "ט"),
                                      (8, "ח"), (7, "ז"), (6, "ו"), (5, "ה"), (4, "ד"), (3, "ג"), (2, "ב"), (1, "א")]
        while rest > 0 {
            if rest == 15 { letters += "טו"; break }
            if rest == 16 { letters += "טז"; break }
            let step = table.first { $0.0 <= rest }!
            letters += step.1
            rest -= step.0
        }
        if letters.count == 1 { return letters + "׳" }
        letters.insert("״", at: letters.index(before: letters.endIndex))
        return letters
    }

    static func label(_ date: Date, zone: TimeZone = .current) -> String {
        let cal = calendar(zone)
        let c = cal.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return "" }
        let leap = (7 * y + 1) % 19 < 7
        let names = [1: "תשרי", 2: "חשוון", 3: "כסלו", 4: "טבת", 5: "שבט", 6: "אדר א׳", 7: leap ? "אדר ב׳" : "אדר",
                     8: "ניסן", 9: "אייר", 10: "סיוון", 11: "תמוז", 12: "אב", 13: "אלול"]
        return "\(gematria(d)) ב\(names[m] ?? "") \(gematria(y))"
    }

    /// Approximate sunset in Jerusalem (a few minutes of accuracy), computed on the phone.
    static func jerusalemSunset(_ date: Date, zone: TimeZone = .current) -> Date {
        let lat = 31.778, lon = 35.235
        let local = gregorian(zone).dateComponents([.year, .month, .day], from: date)
        let utc = gregorian(TimeZone(identifier: "UTC")!)
        let midnight = utc.date(from: local)!
        let n = Double(utc.ordinality(of: .day, in: .year, for: midnight)!)
        let g = 2 * Double.pi / 365 * (n - 1)
        let eqTime = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
        let decl = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g)
        let rad = Double.pi / 180
        let cosH = cos(90.833 * rad) / (cos(lat * rad) * cos(decl)) - tan(lat * rad) * tan(decl)
        let hourAngle = acos(cosH) / rad
        let minutes = 720 - 4 * (lon - hourAngle) - eqTime
        return midnight.addingTimeInterval(minutes * 60)
    }

    /// The civil day the current meal belongs to (a meal after midnight still belongs to the evening before),
    /// and whether it is already night, so the Hebrew date is the next one.
    static func mealTime(now: Date, diaspora: Bool, zone: TimeZone = .current) -> (day: Date, night: Bool) {
        let cal = gregorian(zone)
        let shifted = now.addingTimeInterval(-4 * 3600)
        let day = cal.date(bySettingHour: 12, minute: 0, second: 0, of: shifted)!
        let dusk = diaspora
            ? cal.date(bySettingHour: 19, minute: 0, second: 0, of: day)!
            : jerusalemSunset(day, zone: zone).addingTimeInterval(18 * 60)
        return (day, now >= dusk)
    }

    static func hebrewDate(day: Date, night: Bool, zone: TimeZone = .current) -> Date {
        night ? gregorian(zone).date(byAdding: .day, value: 1, to: day)! : day
    }
}
