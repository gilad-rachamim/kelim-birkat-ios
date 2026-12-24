import SwiftUI
import UIKit

/// One page of the booklet at a time. Swiping right (the Hebrew direction) turns forward.
struct ReaderView: View {
    @ObservedObject var session: Session
    let start: String

    @AppStorage("nusach") private var nusachRaw = Nusach.ashkenaz.rawValue
    @AppStorage("zimun") private var zimun = false
    @AppStorage("ten") private var ten = false
    @AppStorage("diaspora") private var diaspora = false
    @AppStorage("jerusalem") private var jerusalem = false
    @AppStorage("textSize") private var textSize = 26.0
    @AppStorage("bookmark") private var bookmark = ""
    @ScaledMetric(relativeTo: .body) private var scale = 1.0
    @State private var index = 0
    @State private var started = false

    private var flags: Set<String> {
        HebrewDay.flags(session.occasions(diaspora: diaspora, jerusalem: jerusalem),
                        nusach: Nusach(rawValue: nusachRaw) ?? .ashkenaz,
                        zimun: zimun, ten: ten, motzaeiShabbat: session.motzaeiShabbat)
    }

    private var size: CGFloat { CGFloat(textSize) * min(max(scale, 1), 1.6) }

    var body: some View {
        let flags = self.flags
        let pages = Book.shared.pages(Nusach(rawValue: nusachRaw) ?? .ashkenaz, flags)
        let current = min(index, pages.count - 1)
        let page = pages[current]

        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(page.title)
                        .font(.system(size: size * 0.95, weight: .bold, design: .serif))
                        .foregroundStyle(Color.oliveText)
                        .frame(maxWidth: .infinity)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("pageTitle")
                    Rectangle().fill(Color.wheat).frame(height: 1.5).padding(.horizontal, 60).accessibilityHidden(true)
                    ForEach(Array(page.blocks.enumerated().filter { $0.element.visible(flags) }), id: \.offset) { _, block in
                        BlockView(block: block, flags: flags, size: size)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .id(page.key)
            .transition(.opacity)
            .overlay(alignment: .topTrailing) {
                if bookmark == page.key { Ribbon().padding(.trailing, 14).allowsHitTesting(false) }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 40, coordinateSpace: .global).onEnded { drag in
                    let x = drag.translation.width
                    guard abs(x) > 70, abs(x) > abs(drag.translation.height) * 1.8 else { return }
                    // a swipe that starts at the screen edge is the system "back"
                    let width = UIScreen.main.bounds.width
                    guard drag.startLocation.x > 30, drag.startLocation.x < width - 30 else { return }
                    turn(x > 0 ? 1 : -1, pages.count)
                }
            )

            footer(current, pages.count)
        }
        .background(Color.paper.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { textSize = max(18, textSize - 3) } label: { Image(systemName: "textformat.size.smaller") }
                    .accessibilityLabel("להקטין אותיות")
                Button { textSize = min(48, textSize + 3) } label: { Image(systemName: "textformat.size.larger") }
                    .accessibilityLabel("להגדיל אותיות")
                Button { bookmark = bookmark == page.key ? "" : page.key } label: {
                    Image(systemName: bookmark == page.key ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(bookmark == page.key ? "להסיר את הסימנייה" : "לשים סימנייה בדף")
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: index)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !started {
                started = true
                index = pages.firstIndex { $0.key == start } ?? 0
            }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func turn(_ step: Int, _ count: Int) {
        let next = min(max(index + step, 0), count - 1)
        withAnimation(.easeInOut(duration: 0.25)) { index = next }
    }

    private func footer(_ current: Int, _ count: Int) -> some View {
        HStack(spacing: 12) {
            Button { turn(-1, count) } label: {
                Image(systemName: "chevron.backward").font(.title2.weight(.semibold)).frame(width: 64, height: 48)
            }
            .disabled(current == 0)
            .accessibilityLabel("הדף הקודם")
            Spacer()
            Text("דף \(HebrewDay.gematria(current + 1)) מתוך \(HebrewDay.gematria(count))")
                .font(.footnote)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Spacer()
            Button { turn(1, count) } label: {
                Image(systemName: "chevron.forward").font(.title2.weight(.semibold)).frame(width: 64, height: 48)
            }
            .disabled(current == count - 1)
            .accessibilityLabel("הדף הבא")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .overlay(alignment: .top) { Rectangle().fill(Color.wheat.opacity(0.7)).frame(height: 1) }
    }
}

struct BlockView: View {
    let block: Block
    let flags: Set<String>
    let size: CGFloat

    var body: some View {
        if block.isRubric {
            Text(Block.resolve(block.t, flags))
                .font(.system(size: max(size * 0.62, 15), design: .serif).italic())
                .foregroundStyle(Color.oliveText)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if block.mark == true {
            // the margin bar marks words that are said only today
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(Color.wheat).frame(width: 4).accessibilityHidden(true)
                words
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(Color.wheat.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .combine)
            .accessibilityHint("תוספת להיום")
        } else {
            words
        }
    }

    private var words: some View {
        Text(Block.styled(Block.resolve(block.t, flags), size: block.small == true ? size * 0.85 : size))
            .lineSpacing(size * 0.3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The booklet's ribbon marker.
struct Ribbon: View {
    var body: some View {
        RibbonShape().fill(Color.ribbon).frame(width: 18, height: 74)
            .shadow(radius: 2, y: 2)
            .accessibilityHidden(true)
    }
}

struct RibbonShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY - 12))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
