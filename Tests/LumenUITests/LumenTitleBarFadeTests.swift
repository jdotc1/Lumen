import AppKit
import SwiftUI
import XCTest
import LumenTestSupport
@testable import LumenUI

/// What scrolls up behind a clear title bar is out of sight there: the window's title never stands in the text.
@MainActor final class LumenTitleBarFadeTests: XCTestCase {
    private struct Row: Identifiable { let id: Int }

    private func window(_ page: some View, root: Bool = true) -> NSWindow {
        let split = NavigationSplitView { List { Text("Sidebar") } } detail: { page }.navigationTitle("Title")
        let host = NSHostingView(rootView: root ? AnyView(split.lumenPaletteRoot()) : AnyView(split))
        host.sizingOptions = []
        host.sceneBridgingOptions = [.toolbars, .title]
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 760, height: 420),
                                              styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        LumenHeadlessHost.prepare(window)
        settle(window)
        return window
    }

    private func settle(_ window: NSWindow) {
        for _ in 0..<20 {
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
    }

    private func scroll(in window: NSWindow) throws -> NSScrollView {
        func all(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(all) }
        return try XCTUnwrap(all(try XCTUnwrap(window.contentView)).first { ($0.documentView?.frame.height ?? 0) > 700 })
    }

    private func move(_ scroll: NSScrollView, by distance: CGFloat) {
        var origin = scroll.contentView.bounds.origin
        origin.y += distance
        scroll.contentView.scroll(to: origin)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// From where down the content is whole, below the window's top edge; nil where it isn't faded.
    private func whole(_ scroll: NSScrollView, in window: NSWindow) throws -> CGFloat? {
        let content = try XCTUnwrap(scroll.documentView)
        guard let mask = content.layer?.mask else { return nil }
        let edge = mask.frame.minY + LumenTitleBarFade.height
        XCTAssertTrue(content.isFlipped)
        return window.frame.height - content.convert(CGPoint(x: 0, y: edge), to: nil).y
    }

    func testNoKindOfContentShowsBehindTheTitle() throws {
        let words = ForEach(0..<60) { Text("row \($0)") }
        let kinds: [(String, AnyView)] = [
            ("scroll view", AnyView(ScrollView { VStack { words } })),
            ("form", AnyView(Form { Section { words } }.formStyle(.grouped))),
            ("list", AnyView(List { words })),
            ("table", AnyView(Table((0..<60).map(Row.init)) { TableColumn("Name") { Text("row \($0.id)") } })),
            ("text editor", AnyView(TextEditor(text: .constant((0..<120).map { "line \($0)" }.joined(separator: "\n"))))),
        ]
        for (kind, page) in kinds {
            let window = window(page)
            defer { window.close() }
            XCTAssertTrue(window.titlebarAppearsTransparent, kind)
            let scroll = try scroll(in: window), bar = window.frame.height - window.contentLayoutRect.maxY
            XCTAssertNil(try whole(scroll, in: window), "\(kind), at its top")
            // A table's first rows go under its column titles before they reach the title bar.
            for distance: CGFloat in kind == "table" ? [40, 200] : [3, 40, 200] {
                move(scroll, by: distance)
                XCTAssertEqual(try XCTUnwrap(try whole(scroll, in: window), "\(kind), scrolled by \(distance)"), bar, accuracy: 0.6, kind)
            }
            window.setContentSize(CGSize(width: 700, height: 380))
            settle(window)
            XCTAssertEqual(try XCTUnwrap(try whole(scroll, in: window), "\(kind), in a smaller window"), bar, accuracy: 0.6, kind)
            move(scroll, by: -1000)
            scroll.contentView.scroll(to: CGPoint(x: 0, y: -scroll.contentInsets.top))
            XCTAssertNil(try whole(scroll, in: window), "\(kind), back at its top")
        }
    }

    /// An app's own full-height picture stays, and so does everything in a window without a Lumen root.
    func testContentThatAskedToBeThereStays() throws {
        let tall = ScrollView { Color.red.frame(height: 1200) }
        for (name, page, root) in [("full height", AnyView(tall.ignoresSafeArea(.container, edges: .top)), true), ("no Lumen", AnyView(tall), false)] {
            let window = window(page, root: root)
            defer { window.close() }
            if !root { window.titlebarAppearsTransparent = true }
            let scroll = try scroll(in: window)
            move(scroll, by: 40)
            XCTAssertNil(try whole(scroll, in: window), name)
        }
    }

    /// Under a title bar with a background of its own, macOS sees to it.
    func testNothingStaysFadedUnderATitleBarWithABackground() throws {
        let window = window(ScrollView { Color.red.frame(height: 1200) })
        defer { window.close() }
        let scroll = try scroll(in: window)
        move(scroll, by: 40)
        XCTAssertNotNil(try whole(scroll, in: window))
        window.titlebarAppearsTransparent = false
        LumenTitleBarFade.update(window)
        XCTAssertNil(try whole(scroll, in: window))
    }
}
