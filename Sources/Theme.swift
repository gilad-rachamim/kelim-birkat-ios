import SwiftUI
import UIKit

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { t in
            let v = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }

    static let paper = Color(light: 0xFBF6E7, dark: 0x191B12)
    static let ink = Color(light: 0x26261A, dark: 0xF0EAD6)
    static let olive = Color(light: 0x4B5A1E, dark: 0x5C6E27)
    static let oliveText = Color(light: 0x45531B, dark: 0xD9C27A)
    static let wheat = Color(light: 0xC99A2E, dark: 0xD9B355)
    static let cream = Color(light: 0xFBF3DA, dark: 0xF7EFD6)
    static let ribbon = Color(light: 0x8E2430, dark: 0xB8404C)
}

/// The double rule of an old printed booklet.
struct BookFrame: ViewModifier {
    var color: Color
    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(color, lineWidth: 2))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(color.opacity(0.6), lineWidth: 1).padding(5))
    }
}

/// Side by side when it fits, stacked with very large text.
struct Choices<T: Hashable>: View {
    let options: [(T, String)]
    let selected: T
    let pick: (T) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { buttons(oneLine: true) }
            VStack(spacing: 8) { buttons(oneLine: false) }
        }
    }

    private func buttons(oneLine: Bool) -> some View {
        ForEach(options, id: \.0) { value, title in
            Button { pick(value) } label: {
                Text(title)
                    .font(.body.weight(value == selected ? .bold : .regular))
                    .lineLimit(oneLine ? 1 : nil)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(value == selected ? Color.cream : Color.ink)
                    .background(value == selected ? Color.olive : Color.clear, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.wheat, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(value == selected ? .isSelected : [])
        }
    }
}
