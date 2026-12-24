import SwiftUI

/// Change today's additions by hand (for a meal that does not fit the clock).
struct DayOptionsView: View {
    @ObservedObject var session: Session
    let initial: Set<Occasion>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Occasion.allCases) { o in
                        Toggle(o.title, isOn: Binding(
                            get: { (session.manual ?? initial).contains(o) },
                            set: { on in
                                var s = session.manual ?? initial
                                if on { s.insert(o) } else { s.remove(o) }
                                session.manual = s
                            }))
                    }
                } footer: {
                    Text("השינוי תקף עד שסוגרים את האפליקציה. ביום טוב ובחול המועד מסמנים גם את שם החג.")
                }
                Button("חזרה לפי התאריך") { session.manual = nil; dismiss() }
                    .foregroundStyle(Color.oliveText)
            }
            .tint(Color.olive)
            .navigationTitle("התוספות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } }
            }
        }
    }
}

struct HelpView: View {
    let showGuideAgain: () -> Void
    @AppStorage("diaspora") private var diaspora = false
    @AppStorage("jerusalem") private var jerusalem = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("איך משתמשים") {
                    Text("בוחרים נוסח ופותחים את הברכון. מחליקים ימינה לדף הבא, או לוחצים על החצים.")
                    Text("כפתורי האות למעלה מגדילים ומקטינים. כפתור הסימנייה שומר את הדף.")
                    Text("תוספות היום מסומנות בפס זהוב בצד.")
                    Button("להציג שוב את ההדרכה", action: showGuideAgain)
                        .foregroundStyle(Color.oliveText)
                }
                Section("הגדרות") {
                    Toggle("אני בחוץ לארץ (יום טוב שני)", isOn: $diaspora)
                    Toggle("פורים בירושלים (ט״ו באדר)", isOn: $jerusalem)
                }
                Section("מה חשוב לדעת") {
                    Text("התאריך מחושב בטלפון. זמן השקיעה משוער ולפי ירושלים. ביום כיפור ובמקרים של ספק – שאלו רב.")
                    Text("בלי אינטרנט, בלי פרסומות, בלי הרשמה. שום מידע לא יוצא מהטלפון.")
                }
                Section("מקור הנוסח") {
                    Text("אשכנז וספרד: סידור מצודה (The Metsudah Siddur, 1981), ברישיון CC BY, מאתר ספריא.")
                    Text("עדות המזרח: מהדורת Shaliehsaboo, ברישיון CC0, מאתר ספריא.")
                    Text("מיזם הכלים של גילעד רחמים")
                }
            }
            .tint(Color.olive)
            .navigationTitle("עזרה והגדרות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } }
            }
        }
    }
}

struct GuideView: View {
    let done: () -> Void
    @AppStorage("nusach") private var nusachRaw = Nusach.ashkenaz.rawValue
    @State private var step = 0

    private let pages: [(String, String, String)] = [
        ("book.pages", "ברכון שתמיד בכיס", "ברכת המזון באותיות גדולות, דף אחר דף, גם בלי אינטרנט."),
        ("calendar", "התוספות נכנסות לבד", "שבת, ראש חודש, חגים, חנוכה ופורים – לפי התאריך העברי. אחרי השקיעה בודקים איזה יום נבחר."),
        ("hand.draw", "מחליקים ימינה", "כמו בספר: החלקה ימינה מעבירה לדף הבא. קודם בוחרים נוסח."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("דלג", action: done).frame(minWidth: 60, minHeight: 44)
            }
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: pages[step].0)
                        .font(.system(size: 64))
                        .foregroundStyle(Color.wheat)
                        .accessibilityHidden(true)
                        .padding(.top, 30)
                    Text(pages[step].1)
                        .font(.system(.title, design: .serif).weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    Text(pages[step].2).font(.title3)
                    if step == pages.count - 1 {
                        Choices(options: Nusach.allCases.map { ($0.rawValue, $0.title) }, selected: nusachRaw) { nusachRaw = $0 }
                        Text("מיזם הכלים של גילעד רחמים").font(.footnote).padding(.top, 8)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            Button {
                if step < pages.count - 1 { step += 1 } else { done() }
            } label: {
                Text(step < pages.count - 1 ? "הלאה" : "לברכון")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.cream)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.olive, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("guideNext")
        }
        .padding(24)
        .foregroundStyle(Color.ink)
        .background(Color.paper.ignoresSafeArea())
        .tint(Color.oliveText)
    }
}
