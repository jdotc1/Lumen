import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// PRINCIPLES §9 in real windows, the same for every window type: a side region that doesn't fit beside the
/// content makes room and comes back, and one that is asked for shows.
@MainActor
final class LumenSideRegionTests: XCTestCase {
    @MainActor @Observable final class App {
        var sidebar = true { didSet { writes += 1 } }
        var inspector = true { didSet { writes += 1 } }
        /// Nil for a workspace without a bottom panel.
        var bottom: Bool?
        @ObservationIgnored var writes = 0
        @ObservationIgnored weak var window: NSWindow?
        @ObservationIgnored var widths: [String: CGFloat] = [:]
        @ObservationIgnored var content = CGRect.zero
        @ObservationIgnored var states: [String: Set<UUID>] = [:]
        @ObservationIgnored var pressed = 0
    }

    /// Each window type with the same three regions, the same widths and the app's own state.
    enum Kind: String, CaseIterable {
        case utility, library, document, workspace, workspaceUnderTitleBar

        var hasSidebar: Bool { self != .document }
        var isWorkspace: Bool { self == .workspace || self == .workspaceUnderTitleBar }

        @MainActor @ViewBuilder func window(_ app: App) -> some View {
            let sidebar = (min: CGFloat(200), ideal: CGFloat(220), max: CGFloat(300))
            let inspector = (min: CGFloat(240), ideal: CGFloat(280), max: CGFloat(360))
            switch self {
            case .utility:
                LumenUtilityWindow(panels: Binding(get: { .init(sidebar: app.sidebar, inspector: app.inspector) },
                                                   set: { app.sidebar = $0.sidebar; app.inspector = $0.inspector })) {
                    Region("content", app)
                } sidebar: { Region("sidebar", app) } inspector: { Region("inspector", app) } topLeading: { Text("Utility") }
                    .columnWidths(sidebar: sidebar, inspector: inspector)
            case .library:
                LumenLibraryWindow(panels: Binding(get: { .init(sourceList: app.sidebar, detail: app.inspector) },
                                                   set: { app.sidebar = $0.sourceList; app.inspector = $0.detail })) {
                    Region("content", app)
                } sourceList: { Region("sidebar", app) } detail: { Region("inspector", app).frame(height: 300) } topLeading: { Text("Library") }
                    .columnWidths(sourceList: sidebar, detail: inspector)
            case .document:
                LumenDocumentWindow(title: .constant("Notes"), isModified: false,
                                    inspectorPresented: Binding(get: { app.inspector }, set: { app.inspector = $0 })) {
                    Region("content", app)
                } inspector: { Region("inspector", app) }
                    .inspectorWidth(inspector)
            case .workspace, .workspaceUnderTitleBar:
                let panels = Binding<LumenWorkspacePanels>(get: { .init(leading: app.sidebar, bottom: app.bottom == true, trailing: app.inspector) },
                                                           set: { app.sidebar = $0.leading; app.inspector = $0.trailing })
                let placement: LumenTopBarPlacement = self == .workspace ? .unified : .underTitleBar
                if app.bottom == nil {
                    LumenWorkspaceWindow(panels: panels) { Region("content", app) }
                        sidebar: { Region("sidebar", app) } inspector: { Region("inspector", app) } topLeading: { Text("Workspace") }
                        .columnWidths(sidebar: sidebar, inspector: inspector).contentMinimumWidth(640).topBarPlacement(placement)
                } else {
                    LumenWorkspaceWindow(panels: panels) { Region("content", app) }
                        sidebar: { Region("sidebar", app) } inspector: { Region("inspector", app) } bottom: { Color.clear } topLeading: { Text("Workspace") }
                        .columnWidths(sidebar: sidebar, inspector: inspector).contentMinimumWidth(640).topBarPlacement(placement)
                }
            }
        }
    }

    /// A region that reports its size, and each time its state starts over.
    struct Region: View {
        let name: String
        let app: App
        @State private var id = UUID()
        init(_ name: String, _ app: App) { self.name = name; self.app = app }
        var body: some View {
            Color.clear
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    app.widths[name] = frame.width
                    app.states[name, default: []].insert(id)
                    if name == "content" { app.content = frame }
                }
        }
    }

    func show(_ kind: Kind, _ app: App, width: CGFloat, inAppsView: Bool = false) -> NSWindow {
        let window = window(kind.window(app), width: width, inAppsView: inAppsView)
        app.window = window
        return window
    }

    func window(_ root: some View, width: CGFloat, inAppsView: Bool = false) -> NSWindow {
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: width, height: 560),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.titleVisibility = .hidden
        window.toolbarStyle = .unifiedCompact
        let host = NSHostingView(rootView: root.lumenPaletteRoot())
        host.sizingOptions = []
        host.sceneBridgingOptions = [.toolbars]
        if inAppsView {
            let view = NSView(frame: CGRect(x: 0, y: 0, width: width, height: 560))
            host.frame = view.bounds
            host.autoresizingMask = [.width, .height]
            view.addSubview(host)
            window.contentView = view
        } else {
            window.contentView = host
        }
        window.setContentSize(CGSize(width: width, height: 560))
        LumenHeadlessHost.order(window)
        settle(window)
        return window
    }

    func settle(_ window: NSWindow) {
        for _ in 0..<12 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
    }

    private func shown(_ app: App) -> [String] {
        ["sidebar", "inspector"].filter { (app.widths[$0] ?? 0) > 1 }
    }

    // MARK: Narrowing and widening

    func testEveryWindowTypeMakesTheSameRoomWhenItNarrows() {
        for kind in Kind.allCases {
            let app = App()
            let window = show(kind, app, width: 1300)
            defer { window.close() }
            let top = app.content.minY, clear = window.titlebarAppearsTransparent
            for width: CGFloat in [1300, 1082, 1081, 841, 840, 700.5, 640, 841, 1082] {
                window.setContentSize(CGSize(width: width, height: 560))
                settle(window)
                let expected = kind.hasSidebar ? (width >= 1082 ? ["sidebar", "inspector"] : width >= 841 ? ["sidebar"] : [])
                    : width >= 881 ? ["inspector"] : []
                XCTAssertEqual(shown(app), expected, "\(kind) at \(width)")
                XCTAssertGreaterThanOrEqual(app.content.width, 639.5, "\(kind) at \(width): the content keeps its minimum")
                XCTAssertGreaterThanOrEqual(app.content.minX, -0.5, "\(kind) at \(width)")
                XCTAssertLessThanOrEqual(app.content.maxX, width + 0.5, "\(kind) at \(width): nothing is cut off")
                XCTAssertEqual(app.content.minY, top, accuracy: 0.01, "\(kind) at \(width): the content starts as high as beside its regions")
                XCTAssertEqual(window.titlebarAppearsTransparent, clear, "\(kind) at \(width): the title bar looks as it does above its regions")
                assertNoLine(app, "\(kind) at \(width)")
            }
            XCTAssertEqual(app.writes, 0, "\(kind): making room is never written to the app")
            for (region, states) in app.states { XCTAssertEqual(states.count, 1, "\(kind): the \(region) keeps its state") }
        }
    }

    func testARegionTheAppTurnedOffStaysOff() {
        for kind in Kind.allCases {
            let app = App()
            let window = show(kind, app, width: 1300)
            defer { window.close() }
            app.inspector = false
            settle(window)
            for width: CGFloat in [700, 1300] {
                window.setContentSize(CGSize(width: width, height: 560))
                settle(window)
                XCTAssertFalse(shown(app).contains("inspector"), "\(kind) at \(width)")
                assertNoLine(app, "\(kind) at \(width)")
            }
            XCTAssertEqual(shown(app), kind.hasSidebar ? ["sidebar"] : [], "\(kind)")
            app.sidebar = false
            settle(window)
            assertNoLine(app, "\(kind), both off")
        }
    }

    /// A split view draws its divider beside a hidden pane, too. That left a line along the edge of the window, and
    /// the content a point away from it.
    private func assertNoLine(_ app: App, _ name: String, line: UInt = #line) {
        guard let window = app.window?.contentView?.bounds else { return XCTFail(name, line: line) }
        let shown = shown(app)
        if !shown.contains("sidebar") { XCTAssertEqual(app.content.minX, 0, accuracy: 0.01, "\(name): at the leading edge", line: line) }
        if !shown.contains("inspector") { XCTAssertEqual(app.content.maxX, window.width, accuracy: 0.01, "\(name): at the trailing edge", line: line) }
        if app.bottom != true { XCTAssertEqual(app.content.maxY, window.height, accuracy: 0.01, "\(name): at the bottom edge", line: line) }
    }

    func testAHiddenBottomPanelLeavesNoLineEither() {
        for kind in Kind.allCases where kind.isWorkspace {
            let app = App()
            app.bottom = false
            let window = show(kind, app, width: 1300)
            defer { window.close() }
            for bottom in [false, true, false] {
                app.bottom = bottom
                for height: CGFloat in [560, 401] {
                    window.setContentSize(CGSize(width: 1300, height: height))
                    settle(window)
                    assertNoLine(app, "\(kind), bottom panel \(bottom) at \(height)")
                    if bottom { XCTAssertLessThan(app.content.maxY, height - 100, "\(kind): the panel is there") }
                }
            }
        }
    }

    // MARK: Asking for a region

    /// Clicks a region's toggle where it's drawn: they end the toolbar's last item, the inspector's last.
    private func click(_ region: String, _ kind: Kind, _ app: App, in window: NSWindow) throws {
        let item = try XCTUnwrap(window.toolbar?.items.last { $0.view != nil }?.view, "\(kind)")
        let step = LumenMetrics.standard.layout.minimumHitTarget + LumenMetrics.standard.spacing.s1
        let index: CGFloat = region == "inspector" ? 0 : 1
        let point = item.convert(CGPoint(x: item.bounds.maxX - step * (index + 0.5), y: item.bounds.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)))
        }
        // The regions open and close with an animation.
        for _ in 0..<4 { settle(window) }
        // On a busy Mac that can end in the middle of it: go on until the content has stopped moving.
        var still = 0, last = app.content
        let deadline = Date().addingTimeInterval(20)
        while still < 3, Date() < deadline {
            settle(window)
            still = app.content == last ? still + 1 : 0
            last = app.content
        }
    }

    func testAToggleShowsWhatIsThereAndMakesRoomForWhatIsAskedFor() throws {
        for kind in Kind.allCases where kind != .workspaceUnderTitleBar {
            let app = App()
            let window = show(kind, app, width: 700)
            defer { window.close() }
            XCTAssertEqual(shown(app), [], "\(kind): no room at 700")
            try click("inspector", kind, app, in: window)
            XCTAssertEqual(shown(app), ["inspector"], "\(kind): asked for, so it shows")
            XCTAssertGreaterThanOrEqual(app.content.width, 639.5, "\(kind): beside whole content")
            XCTAssertEqual(window.frame.width, 881, accuracy: 0.5, "\(kind): the window took just the room it needed")
            guard kind.hasSidebar else { continue }
            try click("sidebar", kind, app, in: window)
            XCTAssertEqual(shown(app), ["sidebar"], "\(kind): the one asked for last shows, the other makes room")
            XCTAssertEqual(window.frame.width, 881, accuracy: 0.5, "\(kind)")
            XCTAssertEqual(app.writes, 0, "\(kind): both were on all along")
        }
    }

    /// A button of the app's own is a request like the toolbar's.
    func testARegionTheAppTurnsOnShowsToo() {
        for kind in Kind.allCases {
            let app = App()
            app.inspector = false
            let window = show(kind, app, width: 850)
            defer { window.close() }
            XCTAssertEqual(shown(app), kind.hasSidebar ? ["sidebar"] : [], "\(kind)")
            app.inspector = true
            settle(window)
            XCTAssertEqual(shown(app), ["inspector"], "\(kind)")
            XCTAssertEqual(window.frame.width, 881, accuracy: 0.5, "\(kind): widened once")
        }
    }

    func testTurningBothOnAtOnceAsksForNeither() {
        for kind in Kind.allCases where kind.hasSidebar {
            let app = App()
            (app.sidebar, app.inspector) = (false, false)
            let window = show(kind, app, width: 850)
            defer { window.close() }
            (app.sidebar, app.inspector) = (true, true)
            settle(window)
            XCTAssertEqual(shown(app), ["sidebar"], "\(kind): the inspector makes way first")
            XCTAssertEqual(window.frame.width, 850, accuracy: 0.5, "\(kind)")
        }
    }

    /// The region that was showing used to make way too, and neither showed.
    func testARegionWithoutRoomWaitsForIt() throws {
        let standard = (LumenWindowGeometry.displayArea, LumenWindowAnchor.beep)
        defer { (LumenWindowGeometry.displayArea, LumenWindowAnchor.beep) = standard }
        var beeps = 0
        LumenWindowGeometry.displayArea = { _ in CGRect(x: 0, y: 0, width: 860, height: 700) }
        LumenWindowAnchor.beep = { beeps += 1 }
        for kind in Kind.allCases where kind.hasSidebar && kind != .workspaceUnderTitleBar {
            for asks in ["with its toggle", "in the app"] {
                beeps = 0
                let app = App()
                app.inspector = false
                let window = show(kind, app, width: 860)
                defer { window.close() }
                if asks == "in the app" { app.inspector = true; settle(window) } else { try click("inspector", kind, app, in: window) }
                XCTAssertEqual(shown(app), ["sidebar"], "\(kind), \(asks): what shows stays")
                XCTAssertEqual(window.frame.width, 860, accuracy: 0.5, "\(kind), \(asks)")
                XCTAssertEqual(beeps, asks == "in the app" ? 0 : 1, "\(kind), \(asks): only a command beeps")
                XCTAssertTrue(app.inspector, "\(kind), \(asks): it is still asked for")
                window.setContentSize(CGSize(width: 1300, height: 560))
                settle(window)
                XCTAssertEqual(shown(app), ["sidebar", "inspector"], "\(kind), \(asks): there is room now")
            }
        }
    }

    func testAWindowWidensOnlyAsFarAsItMay() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 700)
        func widened(_ x: CGFloat, _ width: CGFloat, by points: CGFloat) -> CGRect? {
            LumenWindowAnchor.widened(CGRect(x: x, y: 50, width: width, height: 400), by: points, within: screen)
        }
        XCTAssertEqual(widened(100, 600, by: 199.5), CGRect(x: 100, y: 50, width: 800, height: 400), "The leading edge stays")
        XCTAssertEqual(widened(300, 600, by: 200), CGRect(x: 200, y: 50, width: 800, height: 400), "Back from the screen's edge")
        XCTAssertNil(widened(0, 900, by: 200), "No room on this screen")
        XCTAssertEqual(LumenWindowAnchor.widened(.init(x: -5000, y: 0, width: 700, height: 400), by: 100, within: nil)?.width, 800)

        let beep = LumenWindowAnchor.beep
        defer { LumenWindowAnchor.beep = beep }
        LumenWindowAnchor.beep = {}
        for limit in ["its own maximum", "full screen"] {
            let app = App()
            app.inspector = false
            // SwiftUI takes the window's own maximum back where its hosting view is the content view.
            let window = show(.workspace, app, width: 850, inAppsView: limit == "its own maximum")
            defer { window.close() }
            if limit == "full screen" { LumenHeadlessHost.enterFullScreen(window, size: CGSize(width: 850, height: 560)) } else { window.maxSize.width = 870 }
            app.inspector = true
            settle(window)
            XCTAssertEqual(shown(app), ["sidebar"], limit)
            XCTAssertEqual(window.frame.width, 850, accuracy: 0.5, limit)
        }
    }

    /// The regions open and close with an animation, and nothing lays out once that is over.
    func testTheTitleBarIsThatOfAWindowThatOpenedThisWay() throws {
        for kind in Kind.allCases where kind.hasSidebar && kind != .workspaceUnderTitleBar {
            let app = App()
            let window = show(kind, app, width: 1300)
            defer { window.close() }
            for sidebar in [false, true, false] {
                try click("sidebar", kind, app, in: window)
                let other = App()
                other.sidebar = sidebar
                let opened = show(kind, other, width: 1300)
                defer { opened.close() }
                XCTAssertEqual(shown(app), shown(other), "\(kind)")
                XCTAssertEqual(window.titlebarAppearsTransparent, opened.titlebarAppearsTransparent, "\(kind), sidebar \(sidebar)")
                XCTAssertEqual(app.content, other.content, "\(kind), sidebar \(sidebar)")
            }
        }
    }

    // MARK: A hidden region

    func testAHiddenRegionGivesUpTheKeyboardAndKeepsItsShortcuts() throws {
        for kind in [Kind.utility, .workspace] {
            let app = App()
            let panels = Binding(get: { LumenUtilityPanels(sidebar: true, inspector: app.inspector) }, set: { app.inspector = $0.inspector })
            let tags = VStack {
                TextField("Name", text: .constant("Notes"))
                Button("Tags") { app.pressed += 1 }.keyboardShortcut("1")
            }
            let root = kind == .utility
                ? AnyView(LumenUtilityWindow(panels: panels) { Color.clear } inspector: { tags } topLeading: { Text("Utility") })
                : AnyView(LumenWorkspaceWindow(panels: Binding(get: { .init(trailing: app.inspector) }, set: { app.inspector = $0.trailing })) {
                    Color.clear
                } inspector: { tags } topLeading: { Text("Workspace") }.contentMinimumWidth(640))
            let window = window(root, width: 1000)
            defer { window.close() }
            func fields(_ view: NSView?) -> [NSTextField] {
                (view as? NSTextField).map { [$0] } ?? view?.subviews.flatMap { fields($0) } ?? []
            }
            let name = try XCTUnwrap(fields(window.contentView).first { $0.isEditable }, "\(kind)")
            for reason in ["there is no room", "it's turned off"] {
                XCTAssertTrue(window.makeFirstResponder(name) && name.currentEditor() != nil, "\(kind), \(reason)")
                settle(window)
                if reason == "it's turned off" { app.inspector = false } else { window.setContentSize(CGSize(width: 700, height: 560)) }
                for _ in 0..<4 { settle(window) }
                XCTAssertNil(name.currentEditor(), "\(kind), \(reason): nobody sees what is typed there")
                app.pressed = 0
                _ = window.performKeyEquivalent(with: try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                    timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: "1", charactersIgnoringModifiers: "1",
                    isARepeat: false, keyCode: 18)))
                XCTAssertEqual(app.pressed, 1, "\(kind), \(reason): its shortcut still works")
                window.setContentSize(CGSize(width: 1000, height: 560))
                app.inspector = true
                for _ in 0..<4 { settle(window) }
            }
        }
    }

    // MARK: The window's minimum

    func testTheWorkspacesMinimumIsItsContents() {
        func width(_ minimum: CGFloat?, _ placement: LumenTopBarPlacement) -> CGFloat {
            var root = LumenWorkspaceWindow(panels: .constant(.init())) { Color.clear } sidebar: { Text("Sources") }
                inspector: { Text("Tags") } topLeading: { Text("Workspace") }.topBarPlacement(placement)
            if let minimum { root = root.contentMinimumWidth(minimum) }
            return NSHostingController(rootView: root).sizeThatFits(in: .zero).width
        }
        for placement in [LumenTopBarPlacement.unified, .underTitleBar] {
            XCTAssertEqual(width(nil, placement), 320, "\(placement)")
            XCTAssertEqual(width(560, placement), 560, "\(placement)")
        }
    }
}
