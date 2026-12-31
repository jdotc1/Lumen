import SwiftUI
import LumenTokens
import LumenUI

// Collections, store cards and tab overview components.

struct BrowsePage: View {
    @State private var mode: LumenCollectionMode = .grid
    @State private var size = 100.0
    @State private var selection: String? = "lumen"
    @State private var sort: LumenCollectionSort = .title
    @State private var opened = "Double-click an item to open it."
    @State private var states: [String: LumenItemState] = ["tidy": .available, "neat": .installed, "snippets": .installed,
                                                           "checker": .available]
    @State private var tab: String? = "b"

    private static let items = [
        LumenCollectionItem(id: "lumen", title: "Lumen", detail: "~/Projects/Lumen", systemImage: "lumen.lens", hue: .hueViolet,
                            date: .now.addingTimeInterval(-600), group: "Libraries"),
        LumenCollectionItem(id: "inspector", title: "Inspector", detail: "~/Projects/Inspector", systemImage: "scope", hue: .hueBlue,
                            date: .now.addingTimeInterval(-86_400), group: "Apps"),
        LumenCollectionItem(id: "ImageBatch", title: "Batch Tool", detail: "~/Projects/ImageBatch", systemImage: "cross.case", hue: .hueTeal,
                            date: .now.addingTimeInterval(-3 * 86_400), group: "Apps"),
        LumenCollectionItem(id: "desk", title: "Document Tool", detail: "~/Projects/DocumentTool", systemImage: "doc.richtext", hue: .hueOrange,
                            date: .now.addingTimeInterval(-9 * 86_400), group: "Apps"),
    ]

    private static let cards: [(id: String, title: String, author: String, summary: String, systemImage: String, hue: LumenToken)] = [
        ("tidy", "Tidy", "Ada Example", "Formats a file each time you save it, in the style you chose.", "text.alignleft", .huePink),
        ("neat", "Neat Columns", "Sam Sample", "Lines up tables, comments and values.", "curlybraces", .hueBlue),
        ("snippets", "Snippets", "Lumen", "Short words that grow into whole blocks.", "chevron.left.forwardslash.chevron.right", .hueGreen),
        ("checker", "Checker", "Lumen", "Finds and fixes problems as you type.", "checkmark.shield", .hueViolet),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Browse", summary: "A collection of projects as a list or a grid with its size slider and sort, a store’s carousel of item cards, an item’s detail header, and the tab overview.")

            LumenSectionHeader("Collection")
            VStack(alignment: .leading, spacing: 10) {
                LumenCollectionControls(mode: $mode, size: $size)
                LumenCollection(Self.items, mode: mode, size: size, selection: $selection, sort: $sort) { opened = "Opened \($0.title)" }
                    .frame(maxWidth: 420)
                Text(opened).font(.caption).foregroundStyle(.lumen(.fgTertiary))
            }

            LumenSectionHeader("Store")
            LumenCarousel("Most Popular", ids: Self.cards.map(\.id)) { id in
                if let card = Self.cards.first(where: { $0.id == id }) {
                    LumenItemCard(card.title, author: card.author, summary: card.summary, systemImage: card.systemImage, hue: card.hue,
                                  state: states[card.id] ?? .available, onInstall: { install(card.id) })
                }
            }
            .frame(maxWidth: 420)
            LumenDetailHeader("Snippets", summary: "Short words that grow into whole blocks.", systemImage: "chevron.left.forwardslash.chevron.right",
                              hue: .hueGreen, categories: ["Completions"], meta: ["Version 1.3.6", "3 years ago"],
                              links: [LumenBarAction("Homepage", systemImage: "globe") {},
                                      LumenBarAction("Repository", systemImage: "arrow.triangle.branch") {}],
                              permissions: [("Read & Write Files", "pencil"), ("Network", "antenna.radiowaves.left.and.right")],
                              primary: states["snippets"] == .installed ? LumenBarAction("Uninstall") { states["snippets"] = .available }
                                                                     : LumenBarAction("Install") { install("snippets") },
                              onShare: {})
                .frame(maxWidth: 420)

            LumenSectionHeader("Tab overview")
            LumenTabOverview([
                LumenOverviewTab(id: "a", title: "Package.swift", systemImage: "shippingbox", hue: .hueOrange, isPinned: true) { CatalogThumbnail() },
                LumenOverviewTab(id: "b", title: "LumenExtras.swift", systemImage: "swift", hue: .hueOrange) { CatalogThumbnail() },
                LumenOverviewTab(id: "c", title: "README.md", systemImage: "doc.text", hue: .hueBlue) { CatalogThumbnail() },
                LumenOverviewTab(id: "d", title: "zsh", systemImage: "terminal", hue: .hueTeal) { CatalogThumbnail() },
            ], selection: tab, thumbnailWidth: 150) { tab = $0 }
            .frame(maxWidth: 420)
        }
    }

    private func install(_ id: String) {
        states[id] = .installing(nil)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            states[id] = .installed
        }
    }
}

/// A stand-in document thumbnail: lines of fake code.
struct CatalogThumbnail: View {
    @Environment(\.lumenPalette) private var palette
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach([90, 60, 110, 40, 80], id: \.self) { width in
                RoundedRectangle(cornerRadius: 2).fill(palette[.fgTertiary].opacity(0.5)).frame(width: CGFloat(width), height: 5)
            }
        }
        .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(palette[.bgCanvas])
    }
}
