import AppKit
import SwiftUI
import XCTest
import LumenTestSupport
import LumenUI
@testable import LumenCatalog

/// What scrolls opens at the right place, also on a page that takes a while to be laid out.
@MainActor final class CatalogOpeningPlaceTests: XCTestCase {
    /// The Catalog at one of its pages, laid out until it rests.
    private func open(_ page: String, height: CGFloat = 1000) -> NSWindow {
        setenv("LUMEN_CATALOG_PAGE", page, 1)
        defer { unsetenv("LUMEN_CATALOG_PAGE") }
        let host = NSHostingView(rootView: CatalogView().lumenPaletteRoot())
        host.sizingOptions = []
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 1000, height: height), styleMask: [.titled, .resizable, .fullSizeContentView],
                                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        LumenHeadlessHost.prepare(window)
        for _ in 0..<40 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        }
        return window
    }

    func testTheConsoleShowsItsNewestLine() throws {
        let window = open("debugger", height: 2400)
        defer { window.close() }
        func consoles(_ view: NSView) -> [NSScrollView] {
            ((view as? NSScrollView).map { (100..<200).contains($0.bounds.height) ? [$0] : [] } ?? []) + view.subviews.flatMap(consoles)
        }
        let console = try XCTUnwrap(consoles(try XCTUnwrap(window.contentView)).first { ($0.documentView?.frame.height ?? 0) > $0.contentView.bounds.height + 1 })
        XCTAssertEqual(console.documentVisibleRect.maxY, try XCTUnwrap(console.documentView).frame.height, accuracy: 8, "but for the room below the last line")
    }

    /// The split editor is too narrow for its tabs.
    func testTheSelectedTabOfANarrowPaneIsInSight() throws {
        let window = open("workspace")
        defer { window.close() }
        func strips(_ view: NSView) -> [NSScrollView] {
            let own = (view as? NSScrollView).map { scroll in
                scroll.bounds.height < 60 && (scroll.documentView?.frame.width ?? 0) > scroll.contentView.bounds.width + 1 ? [scroll] : []
            } ?? []
            return own + view.subviews.flatMap(strips)
        }
        let strip = try XCTUnwrap(strips(try XCTUnwrap(window.contentView)).first, "the first pane's strip scrolls")
        let content = try XCTUnwrap(strip.documentView).frame.width
        XCTAssertEqual(strip.contentView.bounds.minX, content - strip.contentView.bounds.width, accuracy: 1, "Listing.swift is the last tab")
    }
}
