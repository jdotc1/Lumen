import LumenConformance
import LumenTestSupport
import AppKit
import SwiftUI
import XCTest
import LumenTokens
@testable import LumenUI

/// Long lists build only the rows near what shows, also after scrolling. Where SwiftUI can't tell that each row is
/// one view, it builds every row instead (see `lumenLazyRows`). Rows are counted, not timed, so the Mac's load doesn't matter.
///
/// `LumenSourceList` isn't here: it takes no closure per row, so nothing tells how many rows it built.
@MainActor
final class LumenLazyRowsTests: XCTestCase {
    /// The ids of the rows whose content was built.
    private final class Built {
        var ids: Set<AnyHashable> = []

        func row<Content: View>(_ id: AnyHashable, _ content: Content) -> Content {
            ids.insert(id)
            return content
        }
    }

    private struct Row: Identifiable { let id: Int }
    private struct Node: Identifiable { let id: String; var children: [Node]? }

    private static let rows = (0..<5_000).map { Row(id: $0) }
    /// 50 open groups of 99 items each: 5,000 rows.
    private static let roots: [Node] = (0..<50).map { group in
        Node(id: "\(group)", children: (0..<99).map { Node(id: "\(group).\($0)", children: nil) })
    }
    private static let groups = Set(roots.map(\.id))

    // MARK: Hosting, as in the interaction budgets: a window that is never shown

    private final class Hosted {
        let window: NSWindow
        let host: NSView
        init(_ window: NSWindow, _ host: NSView) { self.window = window; self.host = host }

        @MainActor func close() {
            window.close()
            window.contentView = nil
        }
    }

    private func settle(_ hosted: Hosted) {
        for _ in 0..<3 {
            RunLoop.current.run(mode: .default, before: Date())
            hosted.host.layoutSubtreeIfNeeded()
            hosted.host.display()
            CATransaction.flush()
        }
    }

    private func host<V: View>(_ view: V, size: CGSize = CGSize(width: 700, height: 800)) -> Hosted {
        let store = LumenSnapshot.store(for: .init(themeID: LumenThemes.standardID, colorScheme: .dark), registry: LumenRegistry(packs: [.core, .code]))
        let root = view.lumenPaletteRoot(store: store).lumenDensityRoot(store: store).lumenMetrics(.standard)
            .environment(\.lumenReportsLayoutChecks, false)
        let hosting = NSHostingView(rootView: AnyView(root))
        hosting.sizingOptions = []
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        let hosted = Hosted(window, hosting)
        settle(hosted)
        return hosted
    }

    private func views<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
        ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { views(type, in: $0) }
    }

    /// Scrolls the tallest scroll view to `fraction` of its document.
    private func scroll(_ hosted: Hosted, to fraction: CGFloat) {
        guard let scrollView = views(NSScrollView.self, in: hosted.host).max(by: { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }),
              let document = scrollView.documentView else { return XCTFail("No scroll view") }
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: max(0, (document.frame.height - scrollView.contentView.bounds.height) * fraction)))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        settle(hosted)
    }

    /// Lays `view` out and scrolls it: only a small part of its 5,000 rows may ever be built.
    private func assertLazy<V: View>(_ view: V, _ built: Built, file: StaticString = #filePath, line: UInt = #line) {
        let hosted = host(view)
        defer { hosted.close() }
        let first = built.ids.count
        XCTAssertGreaterThan(first, 0, "No row was counted", file: file, line: line)
        XCTAssertLessThan(first, 1_000, "Rows built by the first layout", file: file, line: line)
        for fraction: CGFloat in [0.5, 0.51, 1] { scroll(hosted, to: fraction) }
        XCTAssertGreaterThan(built.ids.count, first, "Scrolling built no new row", file: file, line: line)
        XCTAssertLessThan(built.ids.count, 1_000, "Rows built after scrolling", file: file, line: line)
    }

    // MARK: Cases

    func testATableBuildsOnlyTheRowsNearWhatShows() {
        let built = Built()
        assertLazy(LumenTable(Self.rows, selection: .constant(nil), height: .minimum(600), columns: [
            LumenTableColumn("Name") { row in built.row(row.id, Text("Row \(row.id)")) },
        ]), built)
    }

    func testATableWithSwipeActionsAndARowMenuStaysLazy() {
        let built = Built()
        let table = LumenTable(Self.rows, selection: .constant(nil), height: .minimum(600), columns: [
            LumenTableColumn("Name") { row in built.row(row.id, Text("Row \(row.id)")) },
        ])
            .rowSwipeActions(edge: .leading) { _ in Button("Pin") {} }
            .rowSwipeActions(edge: .trailing) { _ in Button("Delete") {} }
            .rowMenu { _ in Button("Open") {} }
        assertLazy(table, built)
    }

    func testAnOutlineInAPaneWithSwipeActionsStaysLazy() {
        let built = Built()
        let outline = LumenOutline(Self.roots, children: \.children, expanded: .constant(Self.groups), selection: .constant(Set<String>())) { node in
            built.row(node.id, LumenListRow(node.id, systemImage: "folder"))
        }
            .rowSwipeActions(edge: .leading) { _ in Button("Pin") {} }
            .rowSwipeActions(edge: .trailing) { _ in Button("Delete") {} }
        let pane = LumenStackedSidebar([LumenStackedPane(id: "items", title: "Items", systemImage: "folder") { outline }],
                                       collapsed: .constant([]))
        assertLazy(pane, built)
    }

    func testAnOutlineInColumnsWithSwipeActionsStaysLazy() {
        let built = Built()
        let outline = LumenOutline(Self.roots, children: \.children, expanded: .constant(Self.groups), selection: .constant(Set<String>()),
                                   height: .minimum(600), columns: [
            LumenTableColumn("Name") { node in built.row(node.id, Text(node.id)) },
        ])
            .rowSwipeActions(edge: .leading) { _ in Button("Pin") {} }
            .rowSwipeActions(edge: .trailing) { _ in Button("Delete") {} }
        assertLazy(outline, built)
    }
}
