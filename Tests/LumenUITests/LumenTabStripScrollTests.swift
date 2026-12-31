import AppKit
import SwiftUI
import XCTest
import LumenTestSupport
@testable import LumenUI

/// A strip too narrow for its tabs opens with the selected tab in sight.
@MainActor final class LumenTabStripScrollTests: XCTestCase {
    private func offset(width: CGFloat, selection: String, inEditor: Bool, from start: CGFloat? = nil, inPage: Bool = false) throws -> (offset: CGFloat, content: CGFloat, visible: CGFloat) {
        let tabs = [LumenDocumentTab(id: "a", title: "Package.swift", systemImage: "shippingbox", hue: .hueOrange, isPinned: true),
                    LumenDocumentTab(id: "b", title: "Listing.swift", systemImage: "swift", hue: .hueOrange)]
        let root: AnyView
        if inEditor {
            let layout = LumenEditorLayout(panes: [LumenEditorPane(id: "L", tabs: tabs, selection: selection)], focusedPaneID: "L")
            root = AnyView(LumenSplitEditor(layout: .constant(layout), minimumPaneWidth: 100) { _ in Color.clear })
        } else {
            root = AnyView(LumenDocumentTabBar(tabs, selection: .constant(selection)))
        }
        let host = NSHostingView(rootView: Group {
            if inPage { ScrollView { VStack { root.frame(height: 120); Color.clear.frame(height: 900) } } } else { root.frame(height: 120) }
        }.frame(maxWidth: .infinity).lumenPaletteRoot())
        host.sizingOptions = []
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: start ?? width, height: 120),
                                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        LumenHeadlessHost.prepare(window)
        defer { window.close() }
        for _ in 0..<20 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
        if start != nil {
            window.setContentSize(CGSize(width: width, height: 120))
            for _ in 0..<20 {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
            }
        }
        func scrolls(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrolls) }
        let scroll = try XCTUnwrap(scrolls(host).last, "the narrow strip scrolls")
        return (scroll.contentView.bounds.minX, scroll.documentView?.frame.width ?? 0, scroll.contentView.bounds.width)
    }

    func testTheSelectedTabIsInSight() throws {
        for inEditor in [false, true] {
            for width in [180.0, 210, 260] {
                let strip = try offset(width: width, selection: "b", inEditor: inEditor)
                print("TAB-STRIP editor=\(inEditor) width=\(width) \(strip)")
                XCTAssertEqual(strip.offset, strip.content - strip.visible, accuracy: 1, "editor \(inEditor), \(width) pt: the last tab is selected")
            }
        }
        for inPage in [false, true] {
            for start in [500.0, 230] {
                let strip = try offset(width: 210, selection: "b", inEditor: true, from: start, inPage: inPage)
                print("TAB-STRIP page=\(inPage) from=\(start) \(strip)")
                XCTAssertEqual(strip.offset, strip.content - strip.visible, accuracy: 1, "page \(inPage), shrunk from \(start) pt")
            }
        }
        XCTAssertEqual(try offset(width: 210, selection: "a", inEditor: true).offset, 0, accuracy: 1)
        XCTAssertEqual(try offset(width: 180, selection: "a", inEditor: true).offset, 0, accuracy: 1, "narrower than a tab")
    }
}
