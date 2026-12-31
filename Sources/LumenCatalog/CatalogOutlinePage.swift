import SwiftUI
import LumenTokens
import LumenUI

/// A made-up photo archive: years, months, days and photos, 4,424 items in all.
private struct ArchiveItem: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let hue: LumenToken
    private(set) var megabytes: Int
    var children: [ArchiveItem]? {
        didSet { if let children { megabytes = Self.size(of: children) } }
    }

    /// The groups inside this one; `nil` for a day, which holds photos only.
    var folders: [ArchiveItem]? { children.map { $0.filter { $0.children != nil } }.flatMap { $0.isEmpty ? nil : $0 } }
    var photos: [ArchiveItem] { (children ?? [self]).flatMap { $0.children == nil ? [$0] : $0.photos } }

    private static func size(of items: [ArchiveItem]) -> Int { items.reduce(0) { $0 + $1.megabytes } }

    private static func group(_ id: String, _ name: String, _ symbol: String, _ hue: LumenToken, _ children: [ArchiveItem]) -> ArchiveItem {
        ArchiveItem(id: id, name: name, symbol: symbol, hue: hue, megabytes: size(of: children), children: children)
    }

    static let years: [ArchiveItem] = (0..<8).map { offset in
        let year = 2026 - offset
        return group("\(year)", "\(year)", "archivebox", .hueOrange, months.enumerated().map { number, month in
            let monthID = "\(year)/\(number + 1)"
            return group(monthID, month, "calendar", .hueBlue, [3, 8, 14, 21, 27].map { day in
                let dayID = "\(monthID)/\(day)"
                return group(dayID, "\(month) \(day)", "folder", .hueTeal, (1...8).map { photo in
                    ArchiveItem(id: "\(dayID)/\(photo)", name: "Photo \(photo).heic", symbol: "photo", hue: .hueGreen,
                                megabytes: 2 + (photo * 7 + day) % 9, children: nil)
                })
            })
        })
    }
    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
                                 "November", "December"]
}

private struct Chapter: Identifiable {
    let id: String
    var parts: [Chapter]?

    static let book = [Chapter(id: "Garden", parts: [Chapter(id: "Soil"), Chapter(id: "Seeds"), Chapter(id: "Water")]),
                       Chapter(id: "Kitchen", parts: [Chapter(id: "Bread"), Chapter(id: "Soup")]),
                       Chapter(id: "Index")]
}

/// Chapters that can be dragged to another place, and removed with a swipe or from their menu.
private struct BookOutline: View {
    @State private var book = Chapter.book
    @State private var expanded: Set<String> = ["Garden", "Kitchen"]
    @State private var selection: Set<String> = []
    @Environment(\.lumenMetrics) private var metrics

    private func remove(_ ids: Set<String>) {
        book = book.filter { !ids.contains($0.id) }.map { chapter in
            var chapter = chapter
            chapter.parts?.removeAll { ids.contains($0.id) }
            return chapter
        }
        selection.subtract(ids)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LumenOutline(book, children: \.parts, expanded: $expanded, selection: $selection, emptyMessage: "No chapters") {
                LumenListRow($0.id, systemImage: $0.parts == nil ? "doc.text" : "book.closed")
            }
            .onMove { book = $0.applied(to: book, children: \.parts) }
            .rowSwipeActions { id in Button("Remove", role: .destructive) { remove([id]) } }
            .rowMenu { ids in Button("Remove", role: .destructive) { remove(ids) } }
            .padding(.vertical, metrics.spacing.s2)
            .frame(width: 320, height: 260)
            .background(.lumen(.bgElevated), in: RoundedRectangle(cornerRadius: metrics.radius.md, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: metrics.radius.md, style: .continuous).strokeBorder(.lumen(.borderDefault)) }
            HStack(spacing: metrics.spacing.s4) {
                Button("Put Back") { book = Chapter.book }.buttonStyle(.lumenBordered)
                Text("Drag a row to move it, also into another group. Swipe it to the left with two fingers to remove it.")
                    .font(.caption).foregroundStyle(.lumen(.fgTertiary))
            }
        }
    }
}

/// Outlines: in columns with several thousand rows, and as rows alone beside a table.
struct OutlinePage: View {
    @State private var archive = ArchiveItem.years
    @State private var expanded: Set<String> = ["2026", "2026/1", "2026/1/3"]
    @State private var selection: Set<String> = ["2026/1/3/2", "2026/1/3/3", "2026/1/3/4", "2026/1/3/6"]
    @State private var widths: [String: CGFloat] = [:]
    @State private var opened = "Double-click a row to open it, right-click for its menu, or drag it to another place."
    @State private var folder: String? = "2026/1/3"
    @State private var openFolders: Set<String> = ["2026", "2026/1"]
    @State private var photos: Set<String> = ["2026/1/3/3", "2026/1/3/4"]
    @Environment(\.lumenMetrics) private var metrics

    private static let groups: Set<String> = {
        func ids(_ items: [ArchiveItem]) -> [String] { items.flatMap { item in item.children.map { [item.id] + ids($0) } ?? [] } }
        return Set(ids(ArchiveItem.years))
    }()

    private func find(_ id: String?) -> ArchiveItem? {
        func search(_ items: [ArchiveItem]) -> ArchiveItem? {
            for item in items {
                if let found = item.id == id ? item : search(item.children ?? []) { return found }
            }
            return nil
        }
        return id == nil ? nil : search(archive)
    }

    private func open(_ ids: Set<String>) {
        opened = ids.count == 1 ? "Opened \(find(ids.first)?.name ?? "")" : "Opened \(ids.count) items"
    }

    private func name(_ item: ArchiveItem) -> some View {
        HStack(spacing: metrics.spacing.s3) {
            LumenIconTile(item.symbol, hue: item.hue, size: metrics.layout.tileMenu)
            LumenTableText(item.name)
        }
    }

    private var folders: some View {
        LumenOutline(archive, children: \.folders, expanded: $openFolders, selection: $folder) { item in
            LumenListRow(item.name, systemImage: item.symbol, hue: item.hue) { LumenCount(item.children?.count ?? 0) }
        }
        .padding(.vertical, metrics.spacing.s2)
        .frame(height: 300)
        .background(.lumen(.bgElevated), in: RoundedRectangle(cornerRadius: metrics.radius.md, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: metrics.radius.md, style: .continuous).strokeBorder(.lumen(.borderDefault)) }
    }

    private var folderPhotos: some View {
        LumenTable(find(folder)?.photos ?? [], selection: $photos, emptyMessage: "Select a folder",
                   footer: LumenTableFooter(onRemove: { photos = [] }), height: .minimum(236), columns: [
            LumenTableColumn("Photo") { name($0) },
            .text("Size", width: 90, alignment: .trailing) { "\($0.megabytes) MB" },
        ])
        .onOpen { open($0) }
        .rowMenu { ids in Button("Open") { open(ids) } }
        .frame(height: 300)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Outline", summary: "An app’s own data as groups inside groups, with columns or as rows alone, and a table with several rows selected.")

            LumenSectionHeader("In columns")
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button("Expand All") { expanded = Self.groups }
                    Button("Collapse All") { expanded = [] }
                    Button("Put Back") { archive = ArchiveItem.years }
                }
                .buttonStyle(.lumenBordered)
                LumenOutline(archive, children: \.children, expanded: $expanded, selection: $selection, columnWidths: $widths,
                             height: .fitRows(maxVisible: 14), columns: [
                    LumenTableColumn(id: "name", "Name") { name($0) }.minWidth(200),
                    .text("Items", width: 80, alignment: .trailing) { $0.children.map { "\($0.count)" } ?? "–" },
                    .text("Size", width: 90, alignment: .trailing) { "\($0.megabytes) MB" },
                ])
                .onMove { archive = $0.applied(to: archive, children: \.children) }
                .onOpen { open($0) }
                .rowMenu { ids in
                    Button("Open") { open(ids) }
                    Button("Deselect") { selection.subtract(ids) }
                }
                Text(opened).font(.caption).foregroundStyle(.lumen(.fgTertiary))
            }

            LumenSectionHeader("Rows alone, beside a table")
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    folders.frame(width: 240)
                    folderPhotos.frame(minWidth: 320)
                }
                VStack(spacing: 16) {
                    folders
                    folderPhotos
                }
            }
            Text("⌘-click adds a row to the selection or takes it out; ⇧-click selects a range. A click below the rows clears it.")
                .font(.caption).foregroundStyle(.lumen(.fgTertiary))

            LumenSectionHeader("Rows to move")
            BookOutline()
        }
    }
}
