import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// A bottom panel that is asked for in a window too short for it: its toggles and the View menu read as off, and
/// turning it on makes the window taller. What the app asked for never changes by itself.
@MainActor
final class LumenBottomPanelRoomTests: XCTestCase {
    @MainActor @Observable final class App {
        var panel = true
        var deck = "log"
        var secondPanel: Bool?
        @ObservationIgnored var menu: Binding<Bool>?
        @ObservationIgnored var panelHeight: CGFloat = 0
        /// The content and the panel together.
        @ObservationIgnored var room: CGFloat = 0
    }

    private struct Root: View {
        @Bindable var app: App

        var body: some View {
            VStack(spacing: 0) {
                Color.clear
                    .lumenBottomPanel(isPresented: $app.panel, minHeight: 120, contentMinHeight: 200) {
                        Color.clear.frame(height: 40).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { app.panelHeight = $0 }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { app.room = $0 }
                if let second = app.secondPanel {
                    Color.clear.lumenBottomPanel(isPresented: .constant(second), minHeight: 30, contentMinHeight: 30) { Color.clear }.frame(height: 100)
                }
                HStack(spacing: 0) {
                    LumenPanelToggle(edge: .bottom, isOn: $app.panel).frame(width: 40, height: 40)
                    Menu(app: app)
                    Spacer()
                }
                .frame(height: 40)
            }
        }
    }

    /// What the window's View menu gets.
    private struct Menu: View {
        let app: App
        @Environment(\.lumenWaitingBottomPanel) private var waiting

        var body: some View {
            let _ = app.menu = Binding { app.panel } set: { app.panel = $0 }.showing(waiting)
            Color.clear.frame(width: 1)
        }
    }

    private func show(_ app: App, height: CGFloat) -> NSWindow {
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 500, height: height),
                                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Root(app: app).lumenPaletteRoot(windowChrome: false))
        host.sizingOptions = []
        window.contentView = host
        window.setContentSize(CGSize(width: 500, height: height))
        LumenHeadlessHost.order(window)
        settle(window)
        return window
    }

    private func settle(_ window: NSWindow) {
        for _ in 0..<40 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
    }

    /// The toggle is at the window's bottom left.
    private func click(in window: NSWindow) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: CGPoint(x: 20, y: 20), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)))
        }
        settle(window)
    }

    func testWithRoomTheToggleTurnsThePanelOffAndOn() throws {
        let app = App(), window = show(app, height: 500), frame = window.frame
        defer { window.close() }
        XCTAssertEqual(app.menu?.wrappedValue, true)
        try click(in: window)
        XCTAssertFalse(app.panel)
        try click(in: window)
        XCTAssertTrue(app.panel)
        XCTAssertEqual(window.frame, frame)
    }

    func testAPanelWithoutRoomReadsAsOffAndMakesRoomWhenAskedFor() throws {
        let app = App(), window = show(app, height: 250)
        defer { window.close() }
        let top = window.frame.maxY
        XCTAssertEqual(app.menu?.wrappedValue, false, "The menu says Show Panel")
        XCTAssertTrue(app.panel, "The app still asks for it")
        try click(in: window)
        XCTAssertTrue(app.panel, "It was on, and a click that shows it doesn't turn it off")
        XCTAssertEqual(app.room, 320, accuracy: 1, "As tall as the content and the panel need")
        XCTAssertEqual(window.frame.maxY, top, accuracy: 0.5, "The title bar stays")
        XCTAssertEqual(app.menu?.wrappedValue, true)
        XCTAssertGreaterThan(app.panelHeight, 0, "The panel is there")

        window.setContentSize(CGSize(width: 500, height: 250))
        settle(window)
        XCTAssertEqual(app.menu?.wrappedValue, false, "It makes way again")
        app.menu?.wrappedValue = true
        settle(window)
        XCTAssertEqual(app.room, 320, accuracy: 1, "The menu makes room too")

        app.panel = false
        window.setContentSize(CGSize(width: 500, height: 250))
        settle(window)
        try click(in: window)
        XCTAssertTrue(app.panel, "Turned on in a short window, it is asked for")
        XCTAssertEqual(app.menu?.wrappedValue, false, "And waits")
    }

    func testAWindowThatCannotBeTallerBeeps() throws {
        let standard = LumenWindowAnchor.beep
        defer { LumenWindowAnchor.beep = standard }
        var beeps = 0
        LumenWindowAnchor.beep = { beeps += 1 }
        let app = App(), window = show(app, height: 250), frame = window.frame
        defer { window.close() }
        window.maxSize = CGSize(width: 2000, height: 330)
        try click(in: window)
        XCTAssertEqual(beeps, 1)
        XCTAssertEqual(window.frame, frame)
        XCTAssertTrue(app.panel)
    }

    /// A window can have several; its toggles can't tell which of them is theirs.
    func testAPanelThatShowsSpeaksForOneThatWaits() {
        let app = App()
        app.secondPanel = true
        let window = show(app, height: 350)
        defer { window.close() }
        XCTAssertEqual(app.menu?.wrappedValue, true)
        app.secondPanel = false
        settle(window)
        XCTAssertEqual(app.menu?.wrappedValue, false)
    }

    /// The usual place of both: the panel in a split view's detail, its toggle in the window's toolbar.
    func testAToggleInTheToolbarKnowsAPanelInASplitView() {
        struct Split: View {
            @Bindable var app: App
            var body: some View {
                NavigationSplitView { Color.clear.navigationSplitViewColumnWidth(200) } detail: {
                    Color.clear.lumenBottomPanel(isPresented: $app.panel, minHeight: 120, contentMinHeight: 200) { Color.clear }
                }
                .toolbar { ToolbarItem(placement: .primaryAction) { Menu(app: app).frame(height: 10) } }
            }
        }
        let app = App()
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 700, height: 600),
                                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: Split(app: app).lumenPaletteRoot())
        host.sizingOptions = []
        host.sceneBridgingOptions = [.toolbars]
        window.contentView = host
        window.setContentSize(CGSize(width: 700, height: 600))
        LumenHeadlessHost.order(window)
        settle(window)
        XCTAssertEqual(app.menu?.wrappedValue, true, "With room")
        window.setContentSize(CGSize(width: 700, height: 300))
        settle(window)
        XCTAssertEqual(app.menu?.wrappedValue, false, "Without")
        app.menu?.wrappedValue = true
        settle(window)
        XCTAssertEqual(app.menu?.wrappedValue, true, "It made the room")
        XCTAssertGreaterThan(window.frame.height, 320)
    }

    func testAViewThatSharesItsWindowGetsItsHeightOrTheWindowStays() throws {
        for (name, others, grows) in [("another flexible view", CGFloat?.none, true), ("a fixed height of its own", 100, false)] {
            let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled, .resizable],
                                                  backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            let anchor = LumenWindowAnchor()
            let host = NSHostingView(rootView: VStack(spacing: 0) {
                Color.clear.background { LumenWindowAnchorReader(anchor: anchor) }.frame(height: others)
                Color.clear
            })
            host.sizingOptions = []
            window.contentView = host
            LumenHeadlessHost.order(window)
            settle(window)
            let frame = window.frame
            XCTAssertEqual(anchor.heighten(to: 150), grows, name)
            settle(window)
            if grows { XCTAssertGreaterThanOrEqual(try XCTUnwrap(anchor.view).bounds.height, 149, name) } else { XCTAssertEqual(window.frame, frame, name) }
        }
    }

    func testATallerWindowKeepsItsTopWhereTheScreenLetsIt() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), frame = CGRect(x: 50, y: 300, width: 500, height: 300)
        XCTAssertEqual(LumenWindowAnchor.heightened(frame, by: 99.5, within: screen), CGRect(x: 50, y: 200, width: 500, height: 400))
        XCTAssertEqual(LumenWindowAnchor.heightened(frame, by: 400, within: screen), CGRect(x: 50, y: 0, width: 500, height: 700), "Up from the screen's foot")
        XCTAssertNil(LumenWindowAnchor.heightened(frame, by: 501, within: screen))
        XCTAssertEqual(LumenWindowAnchor.heightened(frame, by: 501, within: nil)?.height, 801)
    }
}
