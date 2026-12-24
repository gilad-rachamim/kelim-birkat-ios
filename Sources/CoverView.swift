import SwiftUI

struct CoverView: View {
    @StateObject private var session = Session()
    @AppStorage("seenGuide") private var seenGuide = false
    @AppStorage("nusach") private var nusachRaw = Nusach.ashkenaz.rawValue
    @AppStorage("zimun") private var zimun = false
    @AppStorage("ten") private var ten = false
    @AppStorage("diaspora") private var diaspora = false
    @AppStorage("jerusalem") private var jerusalem = false
    @AppStorage("bookmark") private var bookmark = ""
    @Environment(\.scenePhase) private var phase

    @State private var path: [String] = []
    @State private var showGuide = false
    @State private var showHelp = false
    @State private var showDay = false

    private var nusach: Nusach { Nusach(rawValue: nusachRaw) ?? .ashkenaz }
    private var occasions: Set<Occasion> { session.occasions(diaspora: diaspora, jerusalem: jerusalem) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 18) {
                    cover
                    today
                    VStack(alignment: .leading, spacing: 8) {
                        Text("הנוסח").font(.headline).accessibilityAddTraits(.isHeader)
                        Choices(options: Nusach.allCases.map { ($0.rawValue, $0.title) }, selected: nusachRaw) { nusachRaw = $0 }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("זימון (שלושה ומעלה)", isOn: $zimun)
                        if zimun { Toggle("עשרה ומעלה", isOn: $ten) }
                    }
                    .tint(Color.olive)
                    Text("מיזם הכלים של גילעד רחמים")
                        .font(.footnote)
                        .foregroundStyle(Color.ink.opacity(0.75))
                        .padding(.top, 6)
                }
                .padding(20)
                .foregroundStyle(Color.ink)
            }
            .background(Color.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showHelp = true } label: { Image(systemName: "questionmark.circle") }
                        .accessibilityLabel("עזרה והגדרות")
                }
            }
            .navigationTitle("הברכון")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: String.self) { start in
                ReaderView(session: session, start: start)
            }
        }
        .onAppear { if !seenGuide { showGuide = true } }
        .onChange(of: phase) { _, p in if p == .active { session.refresh(diaspora: diaspora) } }
        .fullScreenCover(isPresented: $showGuide) {
            GuideView { seenGuide = true; showGuide = false }
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(isPresented: $showHelp) {
            HelpView(showGuideAgain: {
                showHelp = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { showGuide = true }
            })
            .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(isPresented: $showDay) {
            DayOptionsView(session: session, initial: occasions)
                .environment(\.layoutDirection, .rightToLeft)
        }
    }

    private var cover: some View {
        VStack(spacing: 14) {
            Text("ברכת המזון")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text("נוסח \(nusach.title)").font(.title3)
            Button { path = ["opening"] } label: {
                Text("לפתוח את הברכון")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color(light: 0x26261A, dark: 0x26261A))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 54)
                    .background(Color(light: 0xE8C468, dark: 0xE8C468), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("open")
            if let page = Book.shared.pages(nusach, flags).first(where: { $0.key == bookmark }) {
                Button { path = [page.key] } label: {
                    Label("להמשיך מהסימנייה: \(page.title)", systemImage: "bookmark.fill")
                        .font(.body.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(Color.cream)
        .padding(.vertical, 34)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity)
        .modifier(BookFrame(color: Color(light: 0xE8C468, dark: 0xE8C468)))
        .padding(10)
        .background(Color.olive, in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 5)
    }

    private var flags: Set<String> {
        HebrewDay.flags(occasions, nusach: nusach, zimun: zimun, ten: ten, motzaeiShabbat: session.motzaeiShabbat)
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("איזה יום בברכה?").font(.headline).accessibilityAddTraits(.isHeader)
            Choices(options: [(false, "ביום: \(session.label(night: false))"),
                              (true, "אחרי צאת הכוכבים: \(session.label(night: true))")],
                    selected: session.night) { session.night = $0; session.manual = nil }
            Text("סעודה שהתחילה לפני השקיעה – בוחרים ״ביום״. ברירת המחדל לפי שקיעה משוערת בירושלים; בספק שאלו רב.")
                .font(.footnote)
                .foregroundStyle(Color.ink.opacity(0.8))
            let names = HebrewDay.additionNames(occasions)
            Text(names.isEmpty ? "אין תוספות מיוחדות" : "מוסיפים: " + names.joined(separator: " · "))
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.oliveText)
                .accessibilityIdentifier("additions")
            Button { showDay = true } label: {
                Text(session.manual == nil ? "לשנות ביד את התוספות" : "שונה ביד – לעריכה")
                    .underline()
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
