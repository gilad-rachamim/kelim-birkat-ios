import Foundation
import SwiftUI

enum Nusach: String, CaseIterable, Identifiable {
    case ashkenaz, sefard, edot
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ashkenaz: return "אשכנז"
        case .sefard: return "ספרד"
        case .edot: return "עדות המזרח"
        }
    }
}

struct Block: Decodable {
    let k: String
    let t: String
    var when: [String]?
    var mark: Bool?
    var small: Bool?

    var isRubric: Bool { k == "r" }

    func visible(_ flags: Set<String>) -> Bool { when.map { !flags.isDisjoint(with: $0) } ?? true }

    /// Resolves the {{flag:words}} and {{!flag:words}} markers.
    static func resolve(_ text: String, _ flags: Set<String>) -> String {
        var out = ""
        var rest = Substring(text)
        while let open = rest.range(of: "{{"), let close = rest.range(of: "}}", range: open.upperBound..<rest.endIndex) {
            out += rest[..<open.lowerBound]
            let inside = rest[open.upperBound..<close.lowerBound]
            if let colon = inside.firstIndex(of: ":") {
                var flag = String(inside[..<colon])
                let negate = flag.hasPrefix("!")
                if negate { flag.removeFirst() }
                if flags.contains(flag) != negate { out += inside[inside.index(after: colon)...] }
            }
            rest = rest[close.upperBound...]
        }
        out += rest
        while out.contains("  ") { out = out.replacingOccurrences(of: "  ", with: " ") }
        return out.trimmingCharacters(in: .whitespaces)
    }

    /// "**word**" in the source marks the opening word of a blessing.
    static func styled(_ text: String, size: CGFloat) -> AttributedString {
        var out = AttributedString()
        for (i, part) in text.components(separatedBy: "**").enumerated() where !part.isEmpty {
            var piece = AttributedString(part)
            piece.font = .system(size: i % 2 == 1 ? size * 1.12 : size, weight: i % 2 == 1 ? .bold : .regular)
            out += piece
        }
        return out
    }
}

struct BookPage: Decodable, Identifiable {
    let key: String
    let title: String
    let blocks: [Block]
    var when: [String]?
    var id: String { key }
}

struct Credit: Decodable {
    let ref: String
    let version: String
    let license: String
}

struct Book: Decodable {
    let credits: [String: Credit]
    let nusach: [String: [BookPage]]

    static let shared: Book = {
        let url = Bundle.main.url(forResource: "texts", withExtension: "json")!
        return try! JSONDecoder().decode(Book.self, from: Data(contentsOf: url))
    }()

    func pages(_ n: Nusach, _ flags: Set<String>) -> [BookPage] {
        (nusach[n.rawValue] ?? []).filter { page in page.when.map { !flags.isDisjoint(with: $0) } ?? true }
    }
}
