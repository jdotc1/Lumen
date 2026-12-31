import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// The unified top bar leaves a window's smallest size alone: SwiftUI counts the title bar band in the minimum it
/// gives the window.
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

    func testABarLeavesTheMinimumAlone() {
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
}
