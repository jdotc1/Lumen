import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// The unified top bar leaves a window's smallest size alone where SwiftUI counts the title bar band in the
/// minimum it gives the window, and asks for the band once per window on the macOS versions where SwiftUI doesn't.
@MainActor
final class LumenTopBarMinimumTests: XCTestCase {
    @Observable final class Model { var height: CGFloat = 300 }

    private struct Content: View {
        let model: Model
        var body: some View { Color.clear.frame(minWidth: 400, minHeight: model.height) }
    }

    /// A window that SwiftUI sizes, without the band in its number, or one with a minimum of the app's own.
    private func window(full: Bool, sizedBySwiftUI model: Model? = nil) -> NSWindow {
        _ = NSApplication.shared
        var mask: NSWindow.StyleMask = [.titled, .closable, .resizable]
        if full { mask.insert(.fullSizeContentView) }
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 800, height: 600),
                                              styleMask: mask, backing: .buffered, defer: false)
        if let model {
            let host = NSHostingView(rootView: Content(model: model))
            host.sizingOptions = [.minSize]
            host.safeAreaRegions = []
            window.contentView = host
        } else {
            window.contentView = NSView()
            window.contentMinSize = CGSize(width: 400, height: 300)
        }
        settle(window)
        return window
    }

    private func addBar(to window: NSWindow) -> LumenToolbarPriorities.PriorityView {
        let bar = LumenToolbarPriorities.PriorityView()
        window.contentView?.addSubview(bar)
        settle(window)
        return bar
    }

    private func remove(_ bar: LumenToolbarPriorities.PriorityView, from window: NSWindow) {
        bar.removeFromSuperview()
        LumenToolbarPriorities.dismantleNSView(bar, coordinator: ())
        settle(window)
    }

    private func settle(_ window: NSWindow) {
        for _ in 0..<3 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.015))
        }
    }

    private func band(_ window: NSWindow) -> CGFloat { window.frame.height - window.contentLayoutRect.height }

    private func assertSmallest(_ window: NSWindow, _ height: CGFloat, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        let size = LumenHeadlessHost.smallestFrame(of: window)
        XCTAssertEqual(size.width, 400, accuracy: 0.5, message, file: file, line: line)
        XCTAssertEqual(size.height, height, accuracy: 0.5, message, file: file, line: line)
    }

    func testABarLeavesTheMinimumAloneWhereSwiftUICountsTheBand() {
        for full in [true, false] {
            for model in [Model(), nil] {
                let window = window(full: full, sizedBySwiftUI: model)
                defer { window.close() }
                let name = "full size: \(full), sized by \(model == nil ? "the app" : "SwiftUI")"
                let outside = full ? 0 : band(window)
                let bar = addBar(to: window)
                window.setContentSize(CGSize(width: 780, height: 590))
                settle(window)
                XCTAssertEqual(window.contentMinSize, CGSize(width: 400, height: 300), name)
                assertSmallest(window, 300 + outside, name)
                remove(bar, from: window)
                XCTAssertEqual(window.contentMinSize, CGSize(width: 400, height: 300), "\(name), without the bar")
                assertSmallest(window, 300 + outside, "\(name), without the bar")
            }
        }
    }

    /// What decides on macOS 27.0 to 27.2 finds out about this Mac's SwiftUI what the tests above show of it.
    func testTheMeasurementTellsWhetherSwiftUICountsTheBand() {
        _ = NSApplication.shared
        XCTAssertTrue(LumenToolbarPriorities.measuresBand())
        XCTAssertFalse(LumenToolbarPriorities.measuresBand(regions: []), "kept from the band, as before 27.3")
    }

    // MARK: macOS 27.0 to 27.2, acted out: this Mac's SwiftUI counts the band, unless it is kept from it

    func testAReplacedBarCountsTheBandOnceAndTheLastOneTakesItBack() {
        LumenToolbarPriorities.systemCountsBand = false
        defer { LumenToolbarPriorities.systemCountsBand = true }
        let model = Model()
        let window = window(full: true, sizedBySwiftUI: model)
        defer { window.close() }
        let band = band(window)
        XCTAssertGreaterThan(band, 20, "no title bar, so nothing here is tested")
        assertSmallest(window, 300, "SwiftUI's own number")
        let first = addBar(to: window)
        assertSmallest(window, 300 + band, "with a bar")

        // SwiftUI remounts the bar: a new view on the same window, the old one still there a moment.
        let second = addBar(to: window)
        assertSmallest(window, 300 + band, "the band was counted twice")
        remove(first, from: window)
        assertSmallest(window, 300 + band, "a remaining bar lost the band")

        for height: CGFloat in [350, 320] {
            model.height = height
            settle(window)
            assertSmallest(window, height + band, "SwiftUI sets the minimum again")
        }
        window.setContentSize(CGSize(width: 780, height: 590))
        settle(window)
        assertSmallest(window, 320 + band, "after a resize")

        // Unified to under the title bar: the last bar goes, and SwiftUI's number is all there is.
        remove(second, from: window)
        assertSmallest(window, 320, "the band stayed in the minimum")
        let third = addBar(to: window)
        assertSmallest(window, 320 + band, "a bar again")
        remove(third, from: window)
    }

    /// An app that sets a minimum itself has said how small its window may be, whatever SwiftUI leaves out of its own.
    func testAMinimumOfTheAppsOwnNeverGetsTheBand() {
        LumenToolbarPriorities.systemCountsBand = false
        defer { LumenToolbarPriorities.systemCountsBand = true }
        let window = window(full: true)
        defer { window.close() }
        let bar = addBar(to: window)
        assertSmallest(window, 300, "with a bar")
        window.contentMinSize = CGSize(width: 400, height: 340)
        settle(window)
        assertSmallest(window, 340, "the app sets another")
        XCTAssertEqual(window.contentMinSize, CGSize(width: 400, height: 340))
        remove(bar, from: window)
    }

    /// A window whose content starts below the title bar has the band outside its content's minimum already.
    func testAWindowBelowItsTitleBarNeverCountsTheBandAgain() {
        LumenToolbarPriorities.systemCountsBand = false
        defer { LumenToolbarPriorities.systemCountsBand = true }
        for model in [Model(), nil] {
            let window = window(full: false, sizedBySwiftUI: model)
            defer { window.close() }
            let bar = addBar(to: window)
            assertSmallest(window, 300 + band(window), "sized by \(model == nil ? "the app" : "SwiftUI")")
            remove(bar, from: window)
        }
    }
}
