import Foundation

/// The "what's new" part of a GitHub release body, split into headings, bullets and paragraphs
/// for the update window. The install steps and changelog link that follow are for the GitHub
/// page, not for someone updating from inside the app, so they're left out.
struct ReleaseNotes: Equatable {
    enum Block: Equatable {
        case heading(String)
        case bullet(String)
        case paragraph(String)
    }

    /// A block with its place in the notes, for SwiftUI lists.
    struct Item: Identifiable {
        let id: Int
        let block: Block
    }

    let blocks: [Block]

    var items: [Item] { blocks.enumerated().map { Item(id: $0.offset, block: $0.element) } }

    init(_ body: String) {
        var blocks: [Block] = []
        for raw in body.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("#") {
                let title = line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)
                if title.caseInsensitiveCompare("Install") == .orderedSame { break }
                if !title.isEmpty { blocks.append(.heading(title)) }
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                blocks.append(.bullet(String(line.dropFirst(2))))
            } else if line.hasPrefix("**Full Changelog**") {
                break
            } else {
                blocks.append(.paragraph(line))
            }
        }
        self.blocks = blocks
    }

    var isEmpty: Bool { blocks.isEmpty }

    /// The first change's bold title without its trailing period, e.g. "Holiday sound", for the
    /// update notification. Nil when the notes have no bullet that starts in bold.
    var headline: String? {
        for block in blocks {
            guard case .bullet(let text) = block, text.hasPrefix("**") else { continue }
            let rest = text.dropFirst(2)
            guard let end = rest.range(of: "**") else { continue }
            var title = String(rest[..<end.lowerBound]).trimmingCharacters(in: .whitespaces)
            while title.hasSuffix(".") || title.hasSuffix(":") { title.removeLast() }
            if !title.isEmpty { return title }
        }
        return nil
    }
}
