import LumenConformance
import LumenTokens
import LumenUI
import SwiftUI
import XCTest

/// A table with several selected rows, and outlines in columns, as rows alone and in a stacked sidebar.
@MainActor final class LumenOutlineGoldenTests: XCTestCase {
    func testTablesAndOutlinesWithSeveralSelectedRows() {
        let registry = LumenRegistry.core
        let standard = LumenSnapshot.Variant(themeID: LumenThemes.standardID, colorScheme: .light)
        for variant in LumenSnapshot.Variant.all(for: registry.galleryThemes) { check(Subject(), name: "outline", variant: variant, registry: registry) }
        check(Subject().lumenTextScale(1.3), name: "outline-scale-1.3", variant: standard, registry: registry)
        check(Subject().environment(\.lumenDensity, .compact), name: "outline-compact", variant: standard, registry: registry)
    }

    private func check<V: View>(_ view: V, name: String, variant: LumenSnapshot.Variant, registry: LumenRegistry) {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Goldens")
        let outcome = LumenSnapshot.verify(view, named: name, size: CGSize(width: 760, height: 560), variant: variant, registry: registry,
                                           goldenDirectory: directory, renderer: .window)
        if let message = outcome.failureMessage { XCTFail("\(variant.label): \(message)") }
    }
}

private struct Subject: View {
    struct Item: Identifiable {
        let id: String
        var children: [Item]?
    }
    private let items = [
        Item(id: "Chapters", children: [Item(id: "Drafts", children: [Item(id: "Opening"), Item(id: "Harbor"), Item(id: "Return")]), Item(id: "Notes")]),
        Item(id: "Pictures", children: []),
        Item(id: "Index"),
    ]
    @State private var expanded: Set<String> = ["Chapters", "Drafts"]
    @State private var selection: Set<String> = ["Drafts", "Opening", "Harbor", "Pictures"]
    @State private var one: String? = "Harbor"
    @State private var widths: [String: CGFloat] = [:]
    @Environment(\.lumenMetrics) private var metrics

    private func title(_ text: String) -> some View { Text(text).font(metrics.typography.headline) }

    var body: some View {
        HStack(alignment: .top, spacing: metrics.spacing.s6) {
            VStack(alignment: .leading, spacing: metrics.spacing.s4) {
                title("Table · several rows")
                LumenTable(items[0].children![0].children! + [items[0].children![1], items[2]], selection: .constant(["Opening", "Harbor", "Notes"]),
                           footer: LumenTableFooter(onAdd: {}, onRemove: {}, onEdit: {}), height: .fitRows(maxVisible: 6), columns: [
                    .text("Name") { $0.id }, .text("Letters", width: 70, alignment: .trailing) { "\($0.id.count)" },
                ])
                title("Outline · in columns")
                LumenOutline(items, children: \.children, expanded: $expanded, selection: $selection, columnWidths: $widths, height: .fitRows(maxVisible: 8),
                             columns: [.text("Name") { $0.id }, .text("Letters", width: 70, alignment: .trailing) { "\($0.id.count)" }])
            }
            VStack(alignment: .leading, spacing: metrics.spacing.s4) {
                title("Outline · rows alone")
                LumenOutline(items, children: \.children, expanded: $expanded, selection: $selection) {
                    LumenListRow($0.id, systemImage: $0.children == nil ? "doc.text" : "folder")
                }
                .frame(height: 210)
                title("In a stacked sidebar")
                LumenStackedSidebar([LumenStackedPane(id: "items", title: "Items", systemImage: "folder", count: 3) {
                    LumenOutline(items, children: \.children, expanded: $expanded, selection: $one) {
                        LumenListRow($0.id, systemImage: $0.children == nil ? "doc.text" : "folder", hue: .hueBlue)
                    }
                }], collapsed: .constant([]))
                .frame(height: 250)
            }
            .frame(width: 300)
        }
        .padding(metrics.spacing.s6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.lumen(.bgWindow))
    }
}
