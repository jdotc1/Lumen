import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// What a window goes through once it is up: full screen, the system's window tabs, another display. AppKit
/// decides its frame there, and the content keeps its room.
///
/// Nothing shows. The window tabs are real; full screen and the displays are acted out.
@MainActor
final class LumenWindowStateTests: XCTestCase {
    @Observable final class Model {
        var minimum = CGSize(width: 500, height: 300)
        @ObservationIgnored var frame = CGRect.zero
    }

    private enum Kind: CaseIterable {
        case content, utility, library, document, workspace

        @MainActor @ViewBuilder func window(_ model: Model) -> some View {
            let content = Color.clear
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { model.frame = $0 }
            switch self {
            case .content:
                content.frame(minWidth: model.minimum.width, maxWidth: .infinity, minHeight: model.minimum.height, maxHeight: .infinity)
            case .utility:
                LumenUtilityWindow(minimumSize: model.minimum) { content } topLeading: { Text("Utility") }
            case .library:
                LumenLibraryWindow(minimumSize: model.minimum) { content } topLeading: { Text("Library") }
            case .document:
                LumenDocumentWindow(title: .constant("Notes"), isModified: false, minimumSize: model.minimum) { content }
            case .workspace:
                LumenWorkspaceWindow(panels: .constant(.init(leading: false, bottom: false, trailing: false))) { content }
                    topLeading: { Text("Workspace") }
                    .contentMinimumWidth(model.minimum.width)
                    .frame(minHeight: model.minimum.height)
            }
        }
    }

    private struct Root: View {
        let kind: Kind
        let model: Model
        var body: some View { kind.window(model).lumenPaletteRoot() }
    }

    private func settle(_ window: NSWindow, _ turns: Int = 14) {
        for _ in 0..<turns {
            (window.contentView?.superview ?? window.contentView)?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.015))
        }
    }

    /// A visible window with Lumen's root in it, as its content view or, where the app keeps that, inside it.
    private func show(_ kind: Kind, _ model: Model, _ size: CGSize = CGSize(width: 760, height: 560), inAppsView: Bool = false,
                      sizing: NSHostingSizingOptions = []) -> NSWindow {
        _ = NSApplication.shared
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size),
                                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.toolbarStyle = .unifiedCompact
        let host = NSHostingView(rootView: Root(kind: kind, model: model))
        host.sizingOptions = sizing
        if inAppsView {
            let holder = NSView(frame: CGRect(origin: .zero, size: size))
            host.frame = holder.bounds
            host.autoresizingMask = [.width, .height]
            holder.addSubview(host)
            window.contentView = holder
        } else {
            host.sceneBridgingOptions = [.toolbars]
            window.contentView = host
        }
        window.setContentSize(size)
        LumenHeadlessHost.order(window)
        settle(window)
        return window
    }

    private func band(_ window: NSWindow) -> CGFloat { window.frame.height - window.contentLayoutRect.height }

    private func smallest(_ window: NSWindow) -> CGSize { LumenHeadlessHost.smallestFrame(of: window) }

    /// Every size the window has while `body` runs, in order.
    private func sizes(_ window: NSWindow, during body: () -> Void) -> [CGSize] {
        nonisolated(unsafe) var sizes: [CGSize] = []
        let token = NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: nil) { _ in
            MainActor.assumeIsolated { sizes.append(window.frame.size) }
        }
        body()
        NotificationCenter.default.removeObserver(token)
        return sizes
    }

    private func assertSize(_ size: CGSize, _ expected: CGSize, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(size.width, expected.width, accuracy: 0.5, message, file: file, line: line)
        XCTAssertEqual(size.height, expected.height, accuracy: 0.5, message, file: file, line: line)
    }

    private func assertRoom(_ model: Model, in window: NSWindow, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(model.frame.minY, band(window) - 0.5, "\(message): the content is under the title bar", file: file, line: line)
        XCTAssertLessThanOrEqual(model.frame.maxY, window.frame.height + 0.5, "\(message): the content is cut off", file: file, line: line)
        XCTAssertGreaterThanOrEqual(model.frame.width, model.minimum.width - 0.5, message, file: file, line: line)
        // A window type's minimum includes the line under its bar.
        XCTAssertGreaterThanOrEqual(model.frame.height, model.minimum.height - 1.5, message, file: file, line: line)
    }

    // MARK: Full screen

    private let screen = CGSize(width: 1440, height: 900)

    func testAWindowKeepsTheFrameItGetsInFullScreenAndAfterIt() {
        for kind in Kind.allCases {
            let model = Model()
            let window = show(kind, model)
            defer { window.close() }
            let size = window.frame.size, minimum = smallest(window)
            assertRoom(model, in: window, "\(kind): at first")
            XCTAssertEqual(sizes(window) {
                LumenHeadlessHost.enterFullScreen(window, size: screen) { settle(window) }
                settle(window)
            }, [screen], "\(kind): in full screen")
            assertRoom(model, in: window, "\(kind): in full screen")
            XCTAssertEqual(sizes(window) {
                LumenHeadlessHost.exitFullScreen(window, size: size) { settle(window) }
                settle(window)
            }, [size], "\(kind): back")
            assertRoom(model, in: window, "\(kind): back")
            assertSize(smallest(window), minimum, "\(kind): the minimum")
        }
    }

    /// In a window whose content view is the app's, where making room is Lumen's to do.
    func testContentThatNeedsMoreInFullScreenGetsItAfterwards() {
        let model = Model()
        let window = show(.content, model, inAppsView: true)
        defer { window.close() }
        let size = window.frame.size, limit = window.minSize
        let above = smallest(window).height - model.minimum.height
        XCTAssertEqual(sizes(window) {
            LumenHeadlessHost.enterFullScreen(window, size: screen) {
                model.minimum = CGSize(width: 800, height: 600)
                settle(window)
                XCTAssertEqual(window.minSize, limit, "the limit is for the way back, too")
            }
            settle(window)
            model.minimum = CGSize(width: 900, height: 700)
            window.toolbarStyle = .expanded
            settle(window)
        }, [screen], "AppKit has the window")
        let needed = CGSize(width: 900, height: 700 + above)
        XCTAssertEqual(sizes(window) {
            LumenHeadlessHost.exitFullScreen(window, size: size) { settle(window) }
            settle(window)
        }, [size, needed], "it grows once, when it is back")
        assertSize(smallest(window), needed, "the minimum")
        assertRoom(model, in: window, "back")
    }

    /// Nobody but the window's delegate hears of a change that fails.
    func testAFullScreenChangeThatFailsIsOverAfterAWhile() {
        let standard = LumenWindowMinimum.longestFullScreenChange
        LumenWindowMinimum.longestFullScreenChange = 60
        defer { LumenWindowMinimum.longestFullScreenChange = standard }
        let model = Model()
        let window = show(.content, model, inAppsView: true)
        defer { window.close() }
        let size = window.frame.size
        NotificationCenter.default.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        model.minimum = CGSize(width: 900, height: 700)
        settle(window)
        assertSize(window.frame.size, size, "it may still be on its way")
        LumenWindowMinimum.longestFullScreenChange = 0.05
        NotificationCenter.default.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        let end = Date().addingTimeInterval(5)
        while window.frame.width < 899, Date() < end { settle(window, 1) }
        settle(window)
        XCTAssertEqual(window.frame.width, 900, accuracy: 0.5, "it never left")
        assertRoom(model, in: window, "it never left")
    }

    // MARK: Window tabs

    /// The tab bar takes its room under the title bar. The content moves down, and the minimum has room for both.
    func testATabBarTakesNoRoomTheContentNeeds() throws {
        for kind in Kind.allCases {
            let models = [Model(), Model()]
            let windows = models.map { show(kind, $0) }
            defer { windows.forEach { $0.close() } }
            let size = windows[0].frame.size, minimum = smallest(windows[0]), titleBar = band(windows[0])
            windows[0].addTabbedWindow(windows[1], ordered: .above)
            windows.forEach { settle($0) }
            let group = try XCTUnwrap(windows[0].tabGroup)
            XCTAssertEqual(group.windows.count, 2)
            let shown = try XCTUnwrap(group.selectedWindow), index = try XCTUnwrap(windows.firstIndex(of: shown))
            let tabBar = band(shown) - titleBar
            XCTAssertGreaterThan(tabBar, 20, "\(kind): no tab bar, so nothing here is tested")
            assertSize(shown.frame.size, size, "\(kind): the window keeps its size")
            assertSize(smallest(shown), CGSize(width: minimum.width, height: minimum.height + tabBar), "\(kind): the minimum with tabs")
            assertRoom(models[index], in: shown, "\(kind): with tabs")

            models[index].minimum = CGSize(width: 800, height: 600)
            settle(shown)
            assertRoom(models[index], in: shown, "\(kind): with tabs, and more in it")
            models[index].minimum = CGSize(width: 500, height: 300)
            settle(shown)

            group.removeWindow(windows[1 - index])
            windows.forEach { settle($0) }
            XCTAssertEqual(band(shown), titleBar, accuracy: 0.5, "\(kind): the tab bar has gone")
            assertSize(smallest(shown), minimum, "\(kind): the minimum without tabs")
            assertRoom(models[index], in: shown, "\(kind): without tabs")
        }
    }

    /// Every tab gets the size of the one in front, whatever is in it.
    func testATabThatNeedsMoreGetsItWhenItComesToTheFront() throws {
        let models = [Model(), Model()]
        models[1].minimum = CGSize(width: 700, height: 500)
        let windows = models.map { show(.content, $0, inAppsView: true) }
        defer { windows.forEach { $0.close() } }
        windows[0].addTabbedWindow(windows[1], ordered: .above)
        let group = try XCTUnwrap(windows[0].tabGroup)
        group.selectedWindow = windows[0]
        windows.forEach { settle($0) }
        windows[0].setContentSize(CGSize(width: 600, height: 450))
        windows.forEach { settle($0) }
        assertSize(windows[0].frame.size, CGSize(width: 600, height: 450), "the tab in front has all it needs")
        group.selectedWindow = windows[1]
        windows.forEach { settle($0) }
        XCTAssertEqual(group.selectedWindow, windows[1])
        assertRoom(models[1], in: windows[1], "the other tab, once it is in front")
    }

    // MARK: Displays

    func testEveryWindowTypeCanFitTheDisplayItMovesTo() {
        let standard = LumenWindowGeometry.displayArea
        defer { LumenWindowGeometry.displayArea = standard }
        for sizing in [NSHostingSizingOptions(), .minSize] {
            for kind in Kind.allCases {
                LumenWindowGeometry.displayArea = { _ in CGRect(x: 0, y: 0, width: 1600, height: 1000) }
                let model = Model()
                model.minimum = CGSize(width: 1000, height: 700)
                let window = show(kind, model, CGSize(width: 1200, height: 820), sizing: sizing)
                defer { window.close() }
                let name = "\(kind)\(sizing.isEmpty ? "" : ", sized by SwiftUI")"
                let size = window.frame.size, minimum = smallest(window)
                XCTAssertGreaterThanOrEqual(minimum.height, 700, name)
                for (display, limit) in [(CGSize(width: 900, height: 600), CGSize(width: 900, height: 600)), (CGSize(width: 1600, height: 1000), minimum)] {
                    LumenWindowGeometry.displayArea = { _ in CGRect(origin: .zero, size: display) }
                    NotificationCenter.default.post(name: NSWindow.didChangeScreenNotification, object: window)
                    settle(window)
                    assertSize(smallest(window), limit, "\(name) on a display of \(display)")
                    assertSize(window.frame.size, size, "\(name) on a display of \(display): the frame is the window's own")
                }
                assertRoom(model, in: window, name)
            }
        }
    }
}
