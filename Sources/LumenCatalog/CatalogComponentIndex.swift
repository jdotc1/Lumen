import AppKit
import LumenTokens
import LumenUI
import SwiftUI

/// The component index that `Scripts/component-index.py` makes from the examples in Examples/Components.
struct CatalogComponentFamily: Decodable, Identifiable {
    struct Entry: Decodable, Identifiable {
        let names: [String]
        let use: String
        let instead: String
        let part: String
        let shown: [String]
        let code: String
        var id: String { names[0] }
    }

    let name: String
    let intro: String
    let see: [String]
    let entries: [Entry]
    var id: String { name }
}

enum CatalogIndex {
    typealias Entry = CatalogComponentFamily.Entry
    struct Match: Identifiable {
        let family: String
        let entry: Entry
        var id: String { entry.id }
    }

    static let families: [CatalogComponentFamily] = {
        guard let url = Bundle.module.url(forResource: "components", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([CatalogComponentFamily].self, from: data)) ?? []
    }()
    private static let all = families.flatMap { family in family.entries.map { Match(family: family.name, entry: $0) } }
    private static let byName = Dictionary(all.flatMap { match in match.entry.names.map { ($0, match) } }, uniquingKeysWith: { first, _ in first })

    static func match(named name: String) -> Match? { byName[name] }

    /// The entries that contain every word of the query: those with the words in their name come first.
    static func matches(_ query: String) -> [Match] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        return all.enumerated().compactMap { offset, match -> (rank: Int, offset: Int, match: Match)? in
            let ranks = words.map { rank($0, match) }
            return ranks.contains(nil) ? nil : (ranks.compactMap { $0 }.max() ?? 0, offset, match)
        }
        .sorted { ($0.rank, $0.offset) < ($1.rank, $1.offset) }.map(\.match)
    }

    private static func rank(_ word: String, _ match: Match) -> Int? {
        let names = match.entry.names.map { $0.lowercased() }
        if names.contains(where: { $0.hasPrefix(word) || $0.dropFirst($0.hasPrefix(".") ? 6 : 5).hasPrefix(word) }) { return 0 }
        if names.contains(where: { $0.contains(word) }) { return 1 }
        if match.entry.use.lowercased().contains(word) { return 2 }
        return "\(match.family) \(match.entry.instead)".lowercased().contains(word) ? 3 : nil
    }

    /// One command for each name, for the command palette.
    @MainActor static func commands(open: @escaping (String) -> Void) -> [LumenCommand] {
        all.flatMap { match in
            match.entry.names.map { name in
                LumenCommand(id: "component.\(name)", name, subtitle: match.entry.use.replacing("`", with: ""), category: "Component",
                             systemImage: "puzzlepiece.fill", hue: .hueGreen, keywords: [match.family]) { open(name) }
            }
        }
    }

    // MARK: Links

    static let scheme = "lumen-catalog"

    static func link(_ kind: String, _ value: String) -> URL? {
        var parts = URLComponents()
        (parts.scheme, parts.host, parts.path) = (scheme, kind, "/" + value)
        return parts.url
    }

    /// The text of the index: names in code type, each a link to its own entry where `links` asks for it.
    static func text(_ markdown: String, links: Bool = false) -> AttributedString {
        guard var text = try? AttributedString(markdown: markdown) else { return AttributedString(markdown) }
        guard links else { return text }
        for run in text.runs where run.inlinePresentationIntent?.contains(.code) == true {
            let name = String(text[run.range].characters)
            if match(named: name) != nil { text[run.range].link = link("component", name) }
        }
        return text
    }
}

/// What the index page shows. The window owns it, so that ⌘K can open an entry.
@MainActor @Observable final class CatalogIndexState {
    struct Request: Equatable {
        let entry: String
        let number: Int
    }

    var query = ""
    var openFamilies: Set<String> = []
    var openEntry: String?
    /// The entry that was asked for by name. Asking for the same one again counts too.
    private(set) var request: Request?

    func reveal(_ name: String) {
        guard let match = CatalogIndex.match(named: name) else { return }
        query = ""
        openFamilies.insert(match.family)
        openEntry = match.id
        request = Request(entry: match.id, number: (request?.number ?? 0) + 1)
    }
}

struct ComponentIndexPage: View {
    @Environment(CatalogIndexState.self) private var shared: CatalogIndexState?
    @State private var own = CatalogIndexState()
    private static let mostMatches = 40

    var body: some View {
        @Bindable var state = shared ?? own
        let matches = CatalogIndex.matches(state.query)
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Component Index", summary: "Find a component by its name or by what it is for, then copy its code. ⌘K finds them too; type a period first to see only components.")
            LumenFilterField(text: $state.query, prompt: "Search components")
                .frame(maxWidth: 360)
            if state.query.allSatisfy(\.isWhitespace) {
                ForEach(CatalogIndex.families) { family in
                    FamilySection(family: family, state: state)
                }
            } else if matches.isEmpty {
                LumenEmptyState("No Matching Components", message: "Try another word for what it does, such as list, message or color.",
                                systemImage: "puzzlepiece")
                    .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(matches.prefix(Self.mostMatches)) { EntryRow(match: $0, showsFamily: true, state: state) }
                }
                if matches.count > Self.mostMatches {
                    Text("\(Self.mostMatches) of \(matches.count) shown. Add a word to narrow the search.")
                        .font(.callout).foregroundStyle(.lumen(.fgSecondary))
                }
            }
        }
    }
}

private struct FamilySection: View {
    let family: CatalogComponentFamily
    let state: CatalogIndexState

    private var isOpen: Bool { state.openFamilies.contains(family.name) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                if isOpen { state.openFamilies.remove(family.name) } else { state.openFamilies.insert(family.name) }
            } label: {
                HStack(spacing: 8) {
                    Disclosure(isOpen: isOpen)
                    Text(family.name).font(.headline)
                    LumenCount(family.entries.count)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.lumenPlain)
            VStack(alignment: .leading, spacing: 8) {
                Text(CatalogIndex.text(family.intro)).foregroundStyle(.lumen(.fgSecondary))
                if isOpen {
                    if !family.see.isEmpty {
                        labeled("See also", CatalogIndex.text(family.see.map { "`\($0)`" }.joined(separator: ", "), links: true))
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(family.entries) { EntryRow(match: .init(family: family.name, entry: $0), showsFamily: false, state: state) }
                    }
                }
            }
            .padding(.leading, Disclosure.width + 8)
        }
    }
}

private struct EntryRow: View {
    let match: CatalogIndex.Match
    let showsFamily: Bool
    let state: CatalogIndexState

    private var entry: CatalogIndex.Entry { match.entry }
    private var isOpen: Bool { state.openEntry == entry.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            Button { state.openEntry = isOpen ? nil : entry.id } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Disclosure(isOpen: isOpen)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.names.joined(separator: ", ")).font(.body.monospaced().weight(.medium))
                        Text(CatalogIndex.text(entry.use)).foregroundStyle(.lumen(.fgSecondary))
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 12)
                    if showsFamily { Text(match.family).font(.callout).foregroundStyle(.lumen(.fgTertiary)) }
                }
                .padding(.vertical, 9)
                .contentShape(.rect)
            }
            .buttonStyle(.lumenPlain)
            if isOpen { details.padding(.leading, Disclosure.width + 8).padding(.bottom, 16) }
        }
        .id(entry.id)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !entry.instead.isEmpty { labeled("Instead", CatalogIndex.text(entry.instead, links: true)) }
            if !entry.part.isEmpty { labeled("Part of", CatalogIndex.text("`\(entry.part)`", links: true)) }
            if !entry.shown.isEmpty { labeled("In the Catalog", places) }
            if !entry.code.isEmpty { CodeWithCopy(code: entry.code) }
        }
    }

    private var places: AttributedString {
        entry.shown.reduce(into: AttributedString()) { text, place in
            var name = AttributedString(place)
            name.link = CatalogIndex.link("place", place)
            text += (text.characters.isEmpty ? AttributedString() : AttributedString(", ")) + name
        }
    }
}

private func labeled(_ label: String, _ text: AttributedString) -> some View {
    Text("\(Text(label + "  ").foregroundStyle(.lumen(.fgTertiary)))\(Text(text))")
}

private struct Disclosure: View {
    static let width: CGFloat = 12
    let isOpen: Bool

    var body: some View {
        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.lumen(.fgTertiary))
            .rotationEffect(.degrees(isOpen ? 90 : 0))
            .frame(width: Self.width)
            .accessibilityHidden(true)
    }
}

private struct CodeWithCopy: View {
    let code: String
    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LumenCodeSample(code.components(separatedBy: "\n").map { $0.isEmpty ? " " : $0 }, prompt: nil)
            Button(isCopied ? "Copied" : "Copy Code", systemImage: isCopied ? "checkmark" : "doc.on.doc") {
                NSPasteboard.general.clearContents()
                isCopied = NSPasteboard.general.setString(code, forType: .string)
            }
            .buttonStyle(.lumenBordered)
        }
    }
}
