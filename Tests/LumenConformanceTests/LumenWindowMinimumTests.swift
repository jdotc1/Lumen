import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// A person can make a window as small as its content allows and no smaller, however the window was built. The
/// title bar band counts once, and a display too small for the content is no reason to hold a window open. What the
/// app or SwiftUI set as the window's minimum holds where it is larger, and comes back where it isn't.
@MainActor
final class LumenWindowMinimumTests: XCTestCase {
    @Observable final class Model {
        var minimum = CGSize(width: 400, height: 300)
        var showsRegion = true
        var identity = 0
    }

    private struct Content: View {
        let model: Model
        var body: some View { Color.clear.frame(minWidth: model.minimum.width, minHeight: model.minimum.height) }
    }

    /// A window with a bar over its regions. The bar clips what is under it, so the minimum is stated around it.
    private struct Regions: View {
        let model: Model
        var body: some View {
            HStack(spacing: 0) {
                if model.showsRegion { Color.red }
                Color.blue
            }
            .lumenTopBar { LumenTopBar { Text("Leading") } trailing: { Text("Trailing") } }
            .frame(minWidth: model.showsRegion ? 700 : 400, minHeight: model.showsRegion ? 500 : 350)
        }
    }

    /// Moves the content, and counts how often SwiftUI draws it.
    @MainActor @Observable final class Clock {
        var phase = 0.0
        @ObservationIgnored var updates = 0
    }

    /// Content that never stops moving. A timer moves it, so that it moves with the display off too.
    private struct Moving: View {
        let clock: Clock
        var body: some View {
            let _ = (clock.updates += 1)
            Color.gray.opacity(0.5 + 0.4 * sin(clock.phase))
        }
    }

    /// The ways to put SwiftUI content into a window. SwiftUI sizes the window to it only where it is told to.
    private enum Place: CaseIterable {
        case contentView, contentViewSizedBySwiftUI, controller, controllerSizedBySwiftUI, appsView, pinnedInAppsView

        var sizing: NSHostingSizingOptions {
            switch self {
            case .contentView, .controller, .appsView: []
            case .contentViewSizedBySwiftUI, .controllerSizedBySwiftUI, .pinnedInAppsView: [.minSize, .intrinsicContentSize, .maxSize]
            }
        }
    }

    private let gap = LumenMetrics.standard.spacing.s4

    private func settle(_ window: NSWindow, _ turns: Int = 8) {
        for _ in 0..<turns {
            (window.contentView?.superview ?? window.contentView)?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.015))
        }
    }

    /// Long enough for a window to grow, too.
    private func settleGrowth(_ window: NSWindow) { settle(window, 14) }

    private func empty(_ size: CGSize, full: Bool = true) -> NSWindow {
        _ = NSApplication.shared
        var mask: NSWindow.StyleMask = [.titled, .closable, .resizable]
        if full { mask.insert(.fullSizeContentView) }
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size), styleMask: mask,
                                              backing: .buffered, defer: false)
        window.toolbarStyle = .unifiedCompact
        return window
    }

    /// A visible window with `root` in it.
    private func open(_ root: some View, in place: Place = .contentView, _ size: CGSize = CGSize(width: 900, height: 700),
                      full: Bool = true, safeAreas: SafeAreaRegions = .all) -> NSWindow {
        let window = empty(size, full: full)
        switch place {
        case .contentView, .contentViewSizedBySwiftUI:
            let host = NSHostingView(rootView: root)
            host.sizingOptions = place.sizing
            host.safeAreaRegions = safeAreas
            host.sceneBridgingOptions = [.toolbars]
            window.contentView = host
        case .controller, .controllerSizedBySwiftUI:
            let controller = NSHostingController(rootView: root)
            controller.sizingOptions = place.sizing
            controller.safeAreaRegions = safeAreas
            window.contentViewController = controller
        case .appsView, .pinnedInAppsView:
            let holder = NSView(frame: CGRect(origin: .zero, size: size))
            let host = NSHostingView(rootView: root)
            host.sizingOptions = place.sizing
            host.safeAreaRegions = safeAreas
            host.frame = holder.bounds
            host.autoresizingMask = [.width, .height]
            holder.addSubview(host)
            if place == .pinnedInAppsView {
                host.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([host.leadingAnchor.constraint(equalTo: holder.leadingAnchor),
                                             host.trailingAnchor.constraint(equalTo: holder.trailingAnchor),
                                             host.topAnchor.constraint(equalTo: holder.topAnchor),
                                             host.bottomAnchor.constraint(equalTo: holder.bottomAnchor)])
            }
            window.contentView = holder
        }
        window.setContentSize(size)
        LumenHeadlessHost.order(window)
        settleGrowth(window)
        return window
    }

    /// A window the app manages itself: its content view is a plain view, and Lumen's roots are inside it.
    private func appWindow(_ roots: [AnyView], minimum: CGSize, size: CGSize = CGSize(width: 900, height: 700)) -> (NSWindow, [NSView]) {
        let window = empty(size)
        let holder = NSView(frame: CGRect(origin: .zero, size: size))
        window.contentView = holder
        window.contentMinSize = minimum
        let hosts = roots.enumerated().map { index, root in
            let host = NSHostingView(rootView: root)
            host.sizingOptions = []
            let width = holder.bounds.width / CGFloat(roots.count)
            host.frame = CGRect(x: CGFloat(index) * width, y: 0, width: width, height: holder.bounds.height)
            host.autoresizingMask = [.width, .height, .minXMargin, .maxXMargin]
            holder.addSubview(host)
            return host
        }
        LumenHeadlessHost.order(window)
        settleGrowth(window)
        return (window, hosts)
    }

    private func band(_ window: NSWindow) -> CGFloat { window.frame.height - window.contentLayoutRect.height }

    private func smallest(_ window: NSWindow) -> CGSize { LumenHeadlessHost.smallestFrame(of: window) }

    /// How often each of them sets the window's minimum while `body` runs. They use different properties for it.
    private func writes(_ window: NSWindow, during body: () -> Void) -> (lumen: Int, swiftUI: Int) {
        nonisolated(unsafe) var written = (lumen: 0, swiftUI: 0)
        let observations = [window.observe(\.minSize) { _, _ in written.lumen += 1 },
                            window.observe(\.contentMinSize) { _, _ in written.swiftUI += 1 }]
        body()
        observations.forEach { $0.invalidate() }
        return written
    }

    /// The smallest frames the window goes through once `change` has run, turn by turn, without repeats. It watches for
    /// 0.2 s. When the Mac is too busy to run it, that time doesn't count.
    private func limits(_ window: NSWindow, after change: () -> Void = {}) -> [CGSize] {
        var seen = [smallest(window)]
        change()
        var watched = 0.0
        while watched < 0.2 {
            let start = Date()
            RunLoop.current.run(mode: .default, before: start.addingTimeInterval(0.005))
            let now = smallest(window)
            if now != seen.last { seen.append(now) }
            watched += min(Date().timeIntervalSince(start), 0.01)
        }
        return Array(seen.dropFirst())
    }

    private func assertSize(_ size: CGSize, _ width: CGFloat, _ height: CGFloat, _ message: String,
                            file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(size.width, width, accuracy: 0.5, message, file: file, line: line)
        XCTAssertEqual(size.height, height, accuracy: 0.5, message, file: file, line: line)
    }

    // MARK: One band, and it holds

    /// The bar and the root each counted the title bar, and undid each other on every step of a resize.
    func testAWindowGoesAsSmallAsItsContentAndOneBandAndHoldsThatWhileItResizes() {
        let content = Color.clear.frame(minWidth: 500, maxWidth: .infinity, minHeight: 300, maxHeight: .infinity)
        let bar = content.lumenTopBar { LumenTopBar { Text("Leading") } center: { Text("Center") } trailing: { Text("Trailing") } }
            .frame(minWidth: 700, minHeight: 500)
        let utility = LumenUtilityWindow(minimumSize: CGSize(width: 500, height: 300)) { Color.clear } topLeading: { Text("Utility") }
        let cases: [(name: String, root: AnyView, place: Place, width: CGFloat, height: CGFloat)] = [
            ("plain content", AnyView(content.lumenPaletteRoot()), .contentView, 500, 300 + gap),
            ("plain content", AnyView(content.lumenPaletteRoot()), .contentViewSizedBySwiftUI, 500, 300 + gap),
            ("a bar", AnyView(bar.lumenPaletteRoot()), .contentView, 700, 500),
            ("a bar", AnyView(bar.lumenPaletteRoot()), .contentViewSizedBySwiftUI, 700, 500),
            ("a bar without a root", AnyView(bar), .contentViewSizedBySwiftUI, 700, 500),
            ("a utility window", AnyView(utility.lumenPaletteRoot()), .contentView, 500, 300),
            ("a utility window", AnyView(utility.lumenPaletteRoot()), .contentViewSizedBySwiftUI, 500, 300),
        ]
        for full in [true, false] {
            for test in cases {
                let window = open(test.root, in: test.place, full: full)
                defer { window.close() }
                let name = "\(test.name), \(test.place), \(full ? "full size" : "below the title bar")"
                assertSize(smallest(window), test.width, test.height + band(window), name)
                for width in [880, 860, 840] {
                    window.setContentSize(CGSize(width: CGFloat(width), height: 690))
                    assertSize(smallest(window), test.width, test.height + band(window), "\(name), \(width) pt wide")
                    settle(window, 3)
                    assertSize(smallest(window), test.width, test.height + band(window), "\(name), \(width) pt wide, settled")
                }
                var moves: [CGSize] = []
                XCTAssertTrue(writes(window) { moves = limits(window) } == (0, 0), "\(name): something still sets the minimum of a window at rest")
                XCTAssertEqual(moves, [], "\(name): the smallest frame still moves in a window at rest")
            }
        }
    }

    func testTheSmallestFrameFollowsTheTitleBar() {
        let bar = Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            .lumenTopBar { LumenTopBar { Text("Leading") } trailing: { Text("Trailing") } }
            .frame(minWidth: 700, minHeight: 500)
        for place in [Place.contentView, .contentViewSizedBySwiftUI] {
            let window = open(bar.lumenPaletteRoot(), in: place)
            defer { window.close() }
            for style in [NSWindow.ToolbarStyle.expanded, .unifiedCompact, .expanded, .unified, .unifiedCompact] {
                window.toolbarStyle = style
                settle(window)
                assertSize(smallest(window), 700, 500 + band(window), "toolbar style \(style.rawValue), \(place)")
            }
        }
    }

    /// A window smaller than its content centers what doesn't fit, so its title bar measured too tall until the
    /// layout had settled. Windows an app builds came out up to 111 points taller than their content.
    func testAWindowThatOpensTooSmallEndsAtExactlyWhatItsContentNeeds() {
        let plain = Color.clear.frame(minWidth: 500, maxWidth: .infinity, minHeight: 300, maxHeight: .infinity)
        // The app's own frame says less than what is inside it needs.
        let hidden = Color.clear.lumenDeclaresWindowMinimum(CGSize(width: 640, height: 420)).frame(minWidth: 300, minHeight: 200)
        let cases: [(name: String, root: AnyView, width: CGFloat, height: CGFloat)] = [
            ("plain content", AnyView(plain.lumenPaletteRoot()), 500, 300), ("a hidden need", AnyView(hidden.lumenPaletteRoot()), 640, 420),
        ]
        for place in Place.allCases {
            for test in cases {
                let window = open(test.root, in: place, CGSize(width: 320, height: 200))
                defer { window.close() }
                let needed = test.height + gap + band(window)
                assertSize(window.frame.size, test.width, needed, "\(test.name), \(place): the window")
                assertSize(smallest(window), test.width, needed, "\(test.name), \(place): as small as it goes")
            }
        }
    }

    /// One constraint on a window's frame view and AppKit lays the whole window out with Auto Layout, for good.
    /// There SwiftUI crashes when a sidebar opens beside another split view.
    func testALimitNeverSwitchesAWindowToAutoLayout() {
        for place in Place.allCases where place != .pinnedInAppsView {
            let model = Model()
            let window = open(Content(model: model).lumenPaletteRoot(), in: place, CGSize(width: 320, height: 200))
            defer { window.close() }
            func check(_ when: String) { XCTAssertFalse(LumenHeadlessHost.usesAutoLayout(window), "\(place): \(when)") }
            check("a window that opened too small")
            model.minimum = CGSize(width: 700, height: 500)
            settleGrowth(window)
            check("the content needs more")
            window.toolbarStyle = .expanded
            window.styleMask.remove(.fullSizeContentView)
            settle(window)
            check("another title bar")
            window.contentView = NSView()
            settle(window)
            check("the root has left")
        }
        let window = open(Content(model: Model()).lumenPaletteRoot(), in: .pinnedInAppsView)
        defer { window.close() }
        XCTAssertTrue(LumenHeadlessHost.usesAutoLayout(window), "the app's own constraints do that, or nothing here is tested")
    }

    // MARK: Whose minimum it is

    /// Where its view is the content view, SwiftUI sets the window's minimum on every update of the content. The
    /// limit was gone from then on. Now Lumen puts it back at once, and that sets off nothing more.
    func testTheLimitHoldsWhileContentMoves() {
        for place in Place.allCases {
            let clock = Clock()
            let timer = Timer(timeInterval: 0.01, repeats: true) { _ in MainActor.assumeIsolated { clock.phase += 0.1 } }
            RunLoop.current.add(timer, forMode: .default)
            defer { timer.invalidate() }
            let root = Moving(clock: clock).lumenDeclaresWindowMinimum(CGSize(width: 640, height: 420))
                .frame(minWidth: 300, minHeight: 200).lumenPaletteRoot()
            let window = open(root, in: place)
            defer { window.close() }
            let updates = clock.updates
            var moves: [CGSize] = []
            let written = writes(window) { moves = limits(window) }
            XCTAssertGreaterThan(clock.updates, updates + 2, "\(place): nothing moved, so nothing here is tested")
            XCTAssertEqual(moves, [], "\(place): the limit comes and goes")
            assertSize(smallest(window), 640, 420 + gap + band(window), "\(place)")
            switch place {
            case .appsView, .pinnedInAppsView: XCTAssertTrue(written == (0, 0), "\(place): \(written), where SwiftUI sets no minimum")
            default:
                XCTAssertGreaterThan(written.swiftUI, 0, "\(place): SwiftUI set no minimum, so nothing here is tested")
                XCTAssertLessThanOrEqual(written.lumen, written.swiftUI, "\(place): one answer each, or they would never stop")
            }
        }
    }

    func testTheAppsOwnMinimumHoldsAndComesBack() {
        let model = Model()
        let (window, hosts) = appWindow([AnyView(Content(model: model).lumenPaletteRoot())], minimum: CGSize(width: 250, height: 200))
        defer { window.close() }
        let above = gap + band(window)
        assertSize(smallest(window), 400, 300 + above, "the content needs more than the app asked for")
        XCTAssertEqual(LumenWindowMinimum.own(of: window), CGSize(width: 250, height: 200), "and the app's number isn't lost")

        window.contentMinSize = CGSize(width: 600, height: 500)
        assertSize(smallest(window), 600, 500, "the app asks for more after the window is up")
        settle(window)
        assertSize(smallest(window), 600, 500, "and keeps it")
        window.minSize = CGSize(width: 300, height: 450)
        assertSize(smallest(window), 400, 450, "through the other property too, never under the content")

        window.contentMinSize.width = 550
        model.minimum = CGSize(width: 400, height: 460)
        settle(window)
        assertSize(smallest(window), 550, 460 + above, "the content needs more height")
        window.contentMinSize.width = 650
        model.minimum = CGSize(width: 400, height: 300)
        settle(window)
        assertSize(smallest(window), 650, 450, "the height falls back to the app's, not to what the content once needed")
        XCTAssertEqual(window.contentMinSize, CGSize(width: 650, height: 450), "each side as the app set it")

        model.minimum = CGSize(width: 700, height: 500)
        settle(window)
        assertSize(smallest(window), 700, 500 + above, "the content needs more on both sides")
        hosts[0].removeFromSuperview()
        settle(window)
        XCTAssertEqual(window.contentMinSize, CGSize(width: 650, height: 450), "the app's minimum, once Lumen has left the window")
    }

    /// Lumen's number and the app's were one value, so an app that read the minimum and wrote it back took over
    /// Lumen's, and a side the app set to what the content needed at the time was lost.
    /// The limit can come before Lumen has set the title bar up, so the app's number can be from another title bar.
    func testAMinimumSetBeforeLumenCameHolds() {
        for full in [true, false] {
            for isShown in [true, false] {
                for (property, set) in [("minSize", { $0.minSize = $1 }), ("contentMinSize", { $0.contentMinSize = $1 })] as [(String, (NSWindow, CGSize) -> Void)] {
                    let size = CGSize(width: 900, height: 700), window = empty(size, full: full)
                    defer { window.close() }
                    window.contentView = NSView(frame: CGRect(origin: .zero, size: size))
                    set(window, CGSize(width: 250, height: 400))
                    if isShown { LumenHeadlessHost.order(window) }
                    let before = window.minSize
                    let host = NSHostingView(rootView: Color.clear.frame(minWidth: 600, minHeight: 100).lumenPaletteRoot())
                    host.sizingOptions = []
                    host.frame = window.contentView?.bounds ?? .zero
                    host.autoresizingMask = [.width, .height]
                    window.contentView?.addSubview(host)
                    settle(window)
                    LumenHeadlessHost.order(window)
                    settleGrowth(window)
                    let name = "\(property), full-size content \(full), \(isShown ? "shown" : "hidden")"
                    XCTAssertTrue(window.styleMask.contains(.fullSizeContentView), "\(name): Lumen hasn't set the window up")
                    XCTAssertEqual(smallest(window).width, 600, "\(name): the content needs more width")
                    XCTAssertGreaterThanOrEqual(smallest(window).height, 400, "\(name): the app's height")
                    XCTAssertLessThanOrEqual(smallest(window).height, before.height, "\(name): and not more than that")
                }
            }
        }
    }

    func testWhatTheAppWritesIsNeverTakenForWhatTheContentNeeds() {
        let model = Model()
        model.minimum = CGSize(width: 600, height: 400)
        let (window, _) = appWindow([AnyView(Content(model: model).lumenPaletteRoot())], minimum: CGSize(width: 250, height: 200))
        defer { window.close() }
        let above = gap + band(window)
        window.contentMinSize = window.contentMinSize
        model.minimum = CGSize(width: 400, height: 300)
        settle(window)
        assertSize(smallest(window), 400, 300 + above, "written back as it was read: it still follows the content")

        model.minimum = CGSize(width: 600, height: 400)
        settle(window)
        window.contentMinSize = CGSize(width: 600, height: 500)
        model.minimum = CGSize(width: 400, height: 300)
        settle(window)
        assertSize(smallest(window), 600, 500, "the app's width, though the content needed the same when it was set")
    }

    /// An app that changes one side reads both and sets both. With a toolbar, AppKit adds its height to a `minSize`
    /// each time, so what the app sets isn't what it reads afterwards.
    func testASideTheAppReadsAndSetsAgainStaysTheContents() {
        for toolbar in [false, true] {
            let model = Model()
            model.minimum = CGSize(width: 600, height: 400)
            let (window, _) = appWindow([AnyView(Content(model: model).lumenPaletteRoot())], minimum: CGSize(width: 250, height: 200))
            defer { window.close() }
            if toolbar { window.toolbar = NSToolbar(identifier: "Test") }
            settle(window)
            window.contentMinSize = CGSize(width: 250, height: 200)
            let name = toolbar ? "with a toolbar" : "without a toolbar"
            func check(_ width: CGFloat, _ height: CGFloat, _ when: String, line: UInt = #line) {
                assertSize(smallest(window), width, height + gap + band(window), "\(name): \(when)", line: line)
            }
            check(600, 400, "at first")
            window.minSize.width = 700
            check(700, 400, "the app asks for more width")
            window.contentMinSize.width = 710
            check(710, 400, "and once more, for its content")
            XCTAssertEqual(LumenWindowMinimum.own(of: window), CGSize(width: 710, height: 200), "\(name): it said nothing new of the height")

            // It keeps the window at one size for a while, and the content comes to need less.
            let before = window.contentMinSize
            window.contentMinSize = CGSize(width: 800, height: 600)
            assertSize(smallest(window), 800, 600, "\(name): one size")
            model.minimum = CGSize(width: 400, height: 350)
            settle(window)
            window.contentMinSize = before
            check(710, 350, "as it was, and the height still follows the content")

            // The title bar changes, and nothing in the window has heard of it yet.
            window.toolbarStyle = .expanded
            window.minSize.width = 720
            settle(window)
            check(720, 350, "another title bar")
            model.minimum = CGSize(width: 400, height: 120)
            settle(window)
            assertSize(smallest(window), 720, 200, "\(name): the content needs less than the app asked for")
        }
    }

    /// The app hears of Lumen's number before Lumen does or after it, depending on which of the two began to observe first.
    func testAnAppThatAlwaysSetsItsOwnMinimumHasTheLastWord() {
        for appIsFirst in [true, false] {
            let own = CGSize(width: 260, height: 210), root = NSView(), window = empty(CGSize(width: 900, height: 700))
            defer { window.close() }
            window.contentView = NSView()
            window.minSize = CGSize(width: 250, height: 200)
            LumenHeadlessHost.order(window)
            settle(window)
            if !appIsFirst { LumenWindowMinimum.of(window).set(.init(), for: root) }
            nonisolated(unsafe) var answers = 0
            let observation = window.observe(\.minSize) { window, _ in
                MainActor.assumeIsolated {
                    guard window.minSize != own else { return }
                    answers += 1
                    window.minSize = own
                }
            }
            let name = appIsFirst ? "the app observes first" : "Lumen observes first"
            LumenWindowMinimum.of(window).set(.init(frame: CGSize(width: 600, height: 400)), for: root)
            XCTAssertEqual(answers, 1, "\(name): one answer")
            XCTAssertEqual(window.minSize, own, name)
            XCTAssertEqual(LumenWindowMinimum.own(of: window), own, "\(name): and Lumen knows whose it is")

            observation.invalidate()
            LumenWindowMinimum.of(window).set(.init(frame: CGSize(width: 610, height: 400)), for: root)
            assertSize(smallest(window), 610, 400, "\(name): the limit, once nobody overrules it")
            LumenWindowMinimum.of(window).set(.init(), for: root)
            XCTAssertEqual(window.minSize, own, "\(name): the content needs nothing more")
        }
    }

    /// Lumen's number goes up with the frame, so it sets the next one while the app still answers the last. With a toolbar
    /// the window has another number than the one that was set.
    func testAnAppThatMakesItsWindowLargerForANewMinimumKeepsItsOwn() {
        let root = NSView(), window = empty(CGSize(width: 300, height: 300))
        defer { window.close() }
        window.contentView = NSView()
        window.toolbar = NSToolbar(identifier: "Test")
        window.toolbarStyle = .unified
        LumenHeadlessHost.order(window)
        settle(window)
        let minimum = LumenWindowMinimum.of(window)
        window.minSize = CGSize(width: 250, height: 200)
        let own = window.minSize
        XCTAssertGreaterThan(own.height, 200, "AppKit adds nothing for a toolbar, so nothing here is tested")
        let observation = window.observe(\.minSize) { window, _ in
            MainActor.assumeIsolated {
                guard window.frame.width < window.minSize.width + 50 else { return }
                window.setFrame(window.frame.insetBy(dx: -50, dy: -50), display: false)
            }
        }
        defer { observation.invalidate() }
        minimum.set(.init(frame: CGSize(width: 600, height: 400)), for: root)
        assertSize(smallest(window), 600, 400, "the limit")
        XCTAssertEqual(LumenWindowMinimum.own(of: window), own)
        minimum.set(.init(), for: root)
        XCTAssertEqual(window.minSize, own, "the content needs nothing more")
    }

    /// AppKit moves a window's minimum with its title bar and tells nobody, and what it does depends on which of the two
    /// properties the app has set.
    func testTheAppsOwnMinimumGoesWithTheTitleBarAsItWouldWithoutLumen() {
        let need = LumenWindowMinimum.Need(frame: CGSize(width: 500, height: 400))
        let changes: [(String, (NSWindow) -> Void)] = [
            ("a toolbar", { $0.toolbar = NSToolbar(identifier: "Test") }), ("two rows", { $0.toolbarStyle = .expanded }),
            ("content below the title bar", { $0.styleMask.remove(.fullSizeContentView) }), ("one row", { $0.toolbarStyle = .unified }),
            ("no toolbar", { $0.toolbar?.isVisible = false }), ("content behind the title bar", { $0.styleMask.insert(.fullSizeContentView) }),
            ("the toolbar again", { $0.toolbar?.isVisible = true }), ("no title bar", { $0.styleMask.remove(.titled) }),
            ("a title bar", { $0.styleMask.insert(.titled) }),
        ]
        for (property, set) in [("minSize", { $0.minSize = $1 }), ("contentMinSize", { $0.contentMinSize = $1 })] as [(String, (NSWindow, CGSize) -> Void)] {
            let root = NSView(), held = empty(CGSize(width: 900, height: 700)), plain = empty(CGSize(width: 900, height: 700))
            defer { [held, plain].forEach { $0.close() } }
            for window in [held, plain] {
                window.contentView = NSView()
                LumenHeadlessHost.order(window)
                settle(window)
            }
            let minimum = LumenWindowMinimum.of(held)
            minimum.set(need, for: root)
            [held, plain].forEach { set($0, CGSize(width: 250, height: 200)) }
            var heights: Set<CGFloat> = [plain.minSize.height]
            for (name, change) in changes {
                [held, plain].forEach { change($0); settle($0) }
                minimum.set(need, for: root)
                assertSize(smallest(held), 500, 400, "\(property), \(name): the limit")
                XCTAssertEqual(LumenWindowMinimum.own(of: held), plain.minSize, "\(property), \(name)")
                heights.insert(plain.minSize.height)
            }
            XCTAssertGreaterThan(heights.count, 1, "\(property): AppKit left the minimum alone, so nothing here is tested")
            LumenWindowMinimum.remove(root, from: held)
            settle(held)
            XCTAssertEqual(held.minSize, plain.minSize, "\(property), once Lumen has left the window")
            [held, plain].forEach { $0.toolbarStyle = .expanded; settle($0) }
            XCTAssertEqual(held.minSize, plain.minSize, "\(property), and with another title bar after that")
        }
    }

    func testWhatTheAppSetsWhileTheTitleBarChangesHolds() {
        let model = Model()
        let (window, _) = appWindow([AnyView(Content(model: model).lumenPaletteRoot())], minimum: CGSize(width: 250, height: 200))
        defer { window.close() }
        let observation = window.observe(\.toolbarStyle) { window, _ in
            MainActor.assumeIsolated { if window.toolbarStyle == .unified { window.contentMinSize = CGSize(width: 650, height: 450) } }
        }
        defer { observation.invalidate() }
        window.toolbarStyle = .expanded
        settle(window)
        XCTAssertEqual(window.toolbarStyle, .unified, "Lumen's change, or nothing here is tested")
        XCTAssertEqual(window.contentMinSize, CGSize(width: 650, height: 450), "the app's, set in the middle of it")
        assertSize(smallest(window), 650, 450, "and it holds")
    }

    // MARK: It follows the content

    /// Lumen made room only once. SwiftUI makes it each time, but only where its hosting view sizes the window.
    func testTheWindowGrowsEachTimeItsContentNeedsMore() {
        for place in Place.allCases {
            let model = Model()
            let window = open(Content(model: model).lumenPaletteRoot(), in: place, CGSize(width: 500, height: 400))
            defer { window.close() }
            assertSize(window.frame.size, 500, 400, "\(place): a window with room for its content keeps its size")
            let above = gap + band(window)
            for minimum in [CGSize(width: 600, height: 500), CGSize(width: 700, height: 600)] {
                model.minimum = minimum
                settleGrowth(window)
                assertSize(smallest(window), minimum.width, minimum.height + above, "\(place): the limit at \(minimum)")
                assertSize(window.frame.size, minimum.width, minimum.height + above, "\(place): the window at \(minimum)")
            }
            model.minimum = CGSize(width: 400, height: 300)
            settleGrowth(window)
            assertSize(smallest(window), 400, 300 + above, "\(place): the limit once the content needs less")
            assertSize(window.frame.size, 700, 600 + above, "\(place): a window never shrinks by itself")

            // Made smaller, then short of room again.
            window.setContentSize(CGSize(width: 450, height: 380))
            settleGrowth(window)
            assertSize(window.frame.size, 450, 380, "\(place): a smaller window that still has the room")
            model.minimum = CGSize(width: 440, height: 500)
            settleGrowth(window)
            assertSize(window.frame.size, 450, 500 + above, "\(place): only the side that is short grows")
        }
    }

    /// The root took the bar's write for the app's own minimum, so hiding a region never lowered it.
    func testHidingARegionLetsTheWindowGetSmaller() {
        for place in [Place.contentView, .contentViewSizedBySwiftUI] {
            let model = Model()
            let window = open(Regions(model: model).lumenPaletteRoot(), in: place)
            defer { window.close() }
            let bar = band(window)
            assertSize(smallest(window), 700, 500 + bar, "both regions")
            window.setContentSize(CGSize(width: 880, height: 690))
            settle(window)
            model.showsRegion = false
            settleGrowth(window)
            assertSize(smallest(window), 400, 350 + bar, "one region")
            model.showsRegion = true
            settleGrowth(window)
            assertSize(smallest(window), 700, 500 + bar, "both regions again")
        }
    }

    func testRootsSideBySideShareTheLimit() {
        let first = Model(), second = Model()
        second.minimum = CGSize(width: 420, height: 500)
        let (window, hosts) = appWindow([AnyView(Content(model: first).lumenPaletteRoot()), AnyView(Content(model: second).lumenPaletteRoot())],
                                        minimum: CGSize(width: 250, height: 200))
        defer { window.close() }
        let above = gap + band(window)
        assertSize(smallest(window), 420, 500 + above, "both")
        XCTAssertEqual(limits(window), [], "two roots undo each other")
        hosts[1].removeFromSuperview()
        settle(window)
        assertSize(smallest(window), 400, 300 + above, "the one that is left")
        hosts[0].removeFromSuperview()
        settle(window)
        assertSize(smallest(window), 250, 200, "neither")
    }

    /// SwiftUI replaces a view by adding the new one and taking the old one out. The window must not notice.
    func testReplacingTheRootChangesNothing() {
        struct Replaced: View {
            let model: Model
            var body: some View { Content(model: model).lumenPaletteRoot().id(model.identity) }
        }
        let model = Model()
        let (window, _) = appWindow([AnyView(Replaced(model: model))], minimum: CGSize(width: 250, height: 200))
        defer { window.close() }
        let mask = window.styleMask, size = window.frame.size
        XCTAssertEqual(limits(window) { model.identity += 1 }, [], "the limit moved while the root was replaced")
        assertSize(smallest(window), 400, 300 + gap + band(window), "after it")
        XCTAssertEqual(window.frame.size, size)
        XCTAssertEqual(window.styleMask, mask)
    }

    func testTheLimitStaysWithTheWindowWhenTheAppChangesItsContentView() throws {
        let window = open(Content(model: Model()).lumenPaletteRoot())
        defer { window.close() }
        let host = try XCTUnwrap(window.contentView)
        let holder = NSView(frame: host.frame)
        window.contentView = holder
        host.frame = holder.bounds
        host.autoresizingMask = [.width, .height]
        holder.addSubview(host)
        settleGrowth(window)
        assertSize(smallest(window), 400, 300 + gap + band(window), "the same root, now inside the app's own view")
        window.contentView = NSView()
        settle(window)
        XCTAssertLessThan(smallest(window).width, 200, "a window without a root is the app's again")
    }

    // MARK: Sizes that others give the window

    /// Lays the window out as soon as it hears of a new size.
    private final class LayingOut: NSObject, NSWindowDelegate {
        func windowDidResize(_ notification: Notification) {
            (notification.object as? NSWindow)?.contentView?.superview?.layoutSubtreeIfNeeded()
        }
    }

    /// What the app does on purpose stays: Lumen acts on a change in the content, not on a small window. Where
    /// SwiftUI sizes the window, SwiftUI brings it back, with or without Lumen.
    func testASmallerFrameTheAppSetsStays() {
        let delegate = LayingOut()
        for place in [Place.contentView, .controller, .appsView] {
            for (hidden, laysOut) in [(false, false), (false, true), (true, false)] {
                let name = "\(place)\(hidden ? ", hidden" : "")\(laysOut ? ", laid out at once" : "")"
                let model = Model()
                let window = open(Content(model: model).lumenPaletteRoot(), in: place, CGSize(width: 600, height: 500))
                defer { window.close() }
                if laysOut { window.delegate = delegate }
                let above = gap + band(window)
                if hidden { window.orderOut(nil) }
                window.setFrame(CGRect(origin: window.frame.origin, size: CGSize(width: 300, height: 250)), display: true)
                settleGrowth(window)
                if hidden { LumenHeadlessHost.order(window) }
                settleGrowth(window)
                assertSize(window.frame.size, 300, 250, "\(name): a frame under the limit")
                assertSize(smallest(window), 300, 250, "\(name): nobody can make it smaller still")
                model.minimum = CGSize(width: 400, height: 350)
                settleGrowth(window)
                assertSize(window.frame.size, 300, 350 + above, "\(name): the content now needs more height, and no more width than before")
                window.setFrame(CGRect(origin: window.frame.origin, size: CGSize(width: 500, height: 500)), display: true)
                settle(window)
                assertSize(smallest(window), 400, 350 + above, "\(name): the limit is back once the window has the room")
            }
        }
    }

    /// AppKit fits a window to its new title bar. A limit that stood in the way of that brought the old size back,
    /// or left the content short of the window by the height of the title bar.
    func testAWindowAtItsSmallestKeepsItsSizeAndItsContentFillsItWhenTheTitleBarChanges() throws {
        let changes: [(String, (NSWindow) -> Void)] = [
            ("content below the title bar", { $0.styleMask.remove(.fullSizeContentView) }),
            ("another toolbar", { $0.toolbarStyle = .expanded }),
            ("both", { $0.toolbarStyle = .expanded; $0.styleMask.remove(.fullSizeContentView) }),
        ]
        for place in Place.allCases {
            for (name, change) in changes {
                let window = open(Content(model: Model()).lumenPaletteRoot(), in: place, CGSize(width: 320, height: 200))
                defer { window.close() }
                let size = window.frame.size
                assertSize(smallest(window), size.width, size.height, "\(name), \(place): the window starts at its smallest")
                change(window)
                settleGrowth(window)
                XCTAssertEqual(window.frame.size, size, "\(name), \(place)")
                XCTAssertEqual(try XCTUnwrap(window.contentView).frame, CGRect(origin: .zero, size: size), "\(name), \(place): the content")
                assertSize(smallest(window), size.width, size.height, "\(name), \(place): and it is still its smallest")
            }
        }
    }

    /// The app hides its toolbar in a window it keeps below its title bar. The window may get shorter, and stays so.
    func testAWindowWithoutLumensSetupFollowsItsToolbar() {
        let window = empty(CGSize(width: 500, height: 400), full: false)
        defer { window.close() }
        window.contentView = NSView(frame: CGRect(x: 0, y: 0, width: 500, height: 400))
        window.toolbar = NSToolbar(identifier: "Test")
        LumenHeadlessHost.order(window)
        settle(window)
        // AppKit takes the toolbar's height off a window only once the window has had a size with it.
        window.setFrame(CGRect(origin: window.frame.origin, size: CGSize(width: 500, height: 480)), display: true)
        settle(window)
        let limit = LumenWindowMinimum.of(window), root = NSView()
        limit.set(.init(frame: window.frame.size), for: root)
        let before = window.frame.height
        window.toolbar?.isVisible = false
        let after = window.frame.height
        XCTAssertLessThan(after, before, "AppKit takes the toolbar's height off the window, or nothing here is tested")
        settleGrowth(window)
        XCTAssertEqual(window.frame.height, after, "the limit gives way")
        XCTAssertEqual(window.contentView?.frame.height ?? 0, window.contentLayoutRect.height, accuracy: 0.5)
        LumenWindowMinimum.remove(root, from: window)
        settle(window)
    }

    /// A window that is resized by hand moves only with that hand. What it is short of comes when they let go.
    func testAWindowKeepsItsSizeInSomeonesHand() {
        let model = Model()
        let window = open(Content(model: model).lumenPaletteRoot(), CGSize(width: 500, height: 400))
        defer { window.close() }
        let above = gap + band(window)
        LumenHeadlessHost.resizeByHand(window) {
            model.minimum = CGSize(width: 600, height: 500)
            settleGrowth(window)
            assertSize(window.frame.size, 500, 400, "the content needs more while someone holds the window")
            window.setContentSize(CGSize(width: 650, height: 400))
            settleGrowth(window)
            assertSize(window.frame.size, 650, 400, "they make it wider")
            XCTAssertEqual(smallest(window).width, 600, accuracy: 0.5, "and from there it can't get too narrow again")
        }
        settleGrowth(window)
        assertSize(window.frame.size, 650, 500 + above, "they let go")
    }

    /// A press on something in the window can make its content need more. The window waits for the release.
    func testAWindowDoesNotGrowUnderAHeldMouseButton() {
        let standard = LumenWindowMinimum.mouseIsDown
        defer { LumenWindowMinimum.mouseIsDown = standard }
        var holdsMouse = true
        LumenWindowMinimum.mouseIsDown = { holdsMouse }
        let model = Model()
        let window = open(Content(model: model).lumenPaletteRoot(), CGSize(width: 500, height: 400))
        defer { window.close() }
        let above = gap + band(window)
        model.minimum = CGSize(width: 600, height: 500)
        settleGrowth(window)
        settleGrowth(window)
        assertSize(window.frame.size, 500, 400, "the button is down")
        holdsMouse = false
        settleGrowth(window)
        settleGrowth(window)
        assertSize(window.frame.size, 600, 500 + above, "it is up")
    }

    // MARK: Displays

    func testTheSmallestFrameFollowsTheDisplay() {
        for place in Place.allCases { followTheDisplay(place) }
    }

    private func followTheDisplay(_ place: Place) {
        let small = CGRect(x: 0, y: 0, width: 900, height: 600), large = CGRect(x: 900, y: 0, width: 1600, height: 1000)
        let standard = (LumenWindowGeometry.displayArea, LumenWindowMinimum.mouseIsDown)
        defer { (LumenWindowGeometry.displayArea, LumenWindowMinimum.mouseIsDown) = standard }
        var area = small, holdsMouse = false
        LumenWindowGeometry.displayArea = { _ in area }
        LumenWindowMinimum.mouseIsDown = { holdsMouse }
        func move(_ window: NSWindow, to display: CGRect) {
            area = display
            NotificationCenter.default.post(name: NSWindow.didChangeScreenNotification, object: window)
        }
        let model = Model()
        model.minimum = CGSize(width: 1100, height: 750)
        let window = open(Content(model: model).lumenPaletteRoot(), in: place, CGSize(width: 800, height: 500))
        defer { window.close() }
        let above = gap + band(window)
        assertSize(smallest(window), 900, 600, "\(place): a display smaller than the content")

        holdsMouse = true
        let size = window.frame.size
        move(window, to: large)
        settleGrowth(window)
        assertSize(smallest(window), 900, 600, "\(place): someone is still dragging the window")
        XCTAssertEqual(window.frame.size, size, "\(place): and it keeps its size in their hand")
        holdsMouse = false
        settleGrowth(window)
        settleGrowth(window)
        assertSize(smallest(window), 1100, 750 + above, "\(place): a display with room")
        assertSize(window.frame.size, 1100, 750 + above, "\(place): the window has room for its content again")

        XCTAssertEqual(limits(window) { move(window, to: small) }.count, 1, "\(place): one step to the new limit")
        settleGrowth(window)
        assertSize(smallest(window), 900, 600, "\(place): back on the small one the window can be made to fit")
        assertSize(window.frame.size, 1100, 750 + above, "\(place): but it doesn't shrink by itself")

        // The display itself changes: another resolution, or a larger Dock.
        area = CGRect(x: 0, y: 0, width: 1000, height: 640)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        settle(window)
        assertSize(smallest(window), 1000, 640, "\(place): the display changed under the window")
    }

    /// SwiftUI sized a window for all of its content before anyone knew its display, and never took that back.
    func testAWindowWithTooMuchContentOpensNoLargerThanItsDisplay() {
        let standard = LumenWindowGeometry.displayArea
        defer { LumenWindowGeometry.displayArea = standard }
        LumenWindowGeometry.displayArea = { _ in CGRect(x: 0, y: 0, width: 900, height: 600) }
        let model = Model()
        model.minimum = CGSize(width: 1100, height: 750)
        for place in Place.allCases {
            nonisolated(unsafe) var largest = CGSize.zero
            let observer = NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: nil, queue: nil) { note in
                let window = note.object as? NSWindow
                MainActor.assumeIsolated { largest = largest.covering(window?.frame.size ?? .zero) }
            }
            defer { NotificationCenter.default.removeObserver(observer) }
            let window = open(Content(model: model).lumenPaletteRoot(), in: place, CGSize(width: 800, height: 500))
            defer { window.close() }
            assertSize(window.frame.size, 900, 600, "\(place)")
            assertSize(largest, 900, 600, "\(place): the largest it was on the way")
        }
    }

    /// SwiftUI opens a window at the size its content first takes, and no display is a limit for a picture or a check
    /// that offers the same content a size.
    func testOnlyWhatSizesAWindowStopsAtTheDisplay() {
        let standard = LumenWindowGeometry.displayArea
        defer { LumenWindowGeometry.displayArea = standard }
        LumenWindowGeometry.displayArea = { _ in CGRect(x: 0, y: 0, width: 900, height: 600) }
        let model = Model()
        model.minimum = CGSize(width: 1100, height: 750)
        let offers = [CGSize(width: 1, height: 1), CGSize(width: 500, height: 400), CGSize(width: 1000, height: 700)]
        let alone = NSHostingController(rootView: Content(model: model).lumenPaletteRoot())
        for offer in offers + [CGSize(width: 240, height: 0)] {
            XCTAssertEqual(alone.sizeThatFits(in: offer), model.minimum, "without a window, offered \(offer)")
        }
        XCTAssertEqual(alone.sizeThatFits(in: .zero), CGSize(width: 900, height: 500), "the smallest window, with room for its title bar")

        let window = empty(CGSize(width: 500, height: 400), full: false)
        defer { window.close() }
        let controller = NSHostingController(rootView: Content(model: model).lumenPaletteRoot())
        controller.sizingOptions = []
        window.contentViewController = controller
        for offer in offers {
            XCTAssertEqual(controller.sizeThatFits(in: offer), CGSize(width: max(offer.width, 900), height: max(offer.height, 600)),
                           "in a window that has yet to open, offered \(offer)")
        }
    }

    /// Content that reaches up behind the title bar starts below it all the same, and the window has room for both,
    /// once. SwiftUI adds the title bar to its number where the hosting view has safe areas, and only there.
    func testContentBehindTheTitleBarHasItsRoomToo() {
        for place in Place.allCases {
            for ignoring in [true, false] {
                let root = Content(model: Model()).lumenPaletteRoot()
                let window = ignoring ? open(root.ignoresSafeArea(), in: place, CGSize(width: 320, height: 200))
                    : open(root, in: place, CGSize(width: 320, height: 200), safeAreas: [])
                defer { window.close() }
                let name = "\(place), \(ignoring ? "content that ignores the safe area" : "a host without one")"
                let height = 300 + gap + band(window)
                assertSize(window.frame.size, 400, height, name)
                assertSize(smallest(window), 400, height, "\(name): the limit")
                if place == .contentViewSizedBySwiftUI || place == .controllerSizedBySwiftUI {
                    assertSize(LumenWindowMinimum.own(of: window), 400, height, "\(name): SwiftUI's number")
                }
            }
        }
    }

    // MARK: Where a window grows to

    func testAGrowingWindowKeepsItsTopLeftCornerOnItsDisplay() {
        let display = CGRect(x: 0, y: 50, width: 1000, height: 700)
        let window = CGRect(x: 100, y: 300, width: 400, height: 300)
        func grown(_ frame: CGRect, _ width: CGFloat, _ height: CGFloat, beyond met: CGSize = .zero) -> CGRect? {
            LumenWindowMinimum.grown(frame, to: CGSize(width: width, height: height), beyond: met, within: display)
        }
        XCTAssertNil(grown(window, 400, 300), "room enough")
        XCTAssertNil(grown(window, 600, 500, beyond: CGSize(width: 600, height: 500)), "nothing new is needed")
        XCTAssertEqual(grown(window, 600, 500), CGRect(x: 100, y: 100, width: 600, height: 500), "the top left corner stays")
        XCTAssertEqual(grown(window, 300, 500), CGRect(x: 100, y: 100, width: 400, height: 500), "only the height is short")
        XCTAssertEqual(grown(window, 600, 500, beyond: CGSize(width: 600, height: 200)), CGRect(x: 100, y: 100, width: 400, height: 500),
                       "the width was smaller before, on purpose")
        XCTAssertEqual(grown(window, 950, 650), CGRect(x: 50, y: 50, width: 950, height: 650), "it moves only as far as the display asks")
        let wide = CGRect(x: -200, y: 300, width: 1400, height: 300)
        XCTAssertEqual(grown(wide, 600, 500), CGRect(x: -200, y: 100, width: 1400, height: 500), "a side with room is left as it is")
    }
}
