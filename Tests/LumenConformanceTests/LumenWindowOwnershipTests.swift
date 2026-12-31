import AppKit
@testable import LumenConformance
import LumenTestSupport
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

/// What an app sets on its window is the app's: Lumen works over it, follows later changes and gives it back.
/// A window that someone else presents, such as a sheet or a menu bar panel, isn't set up at all.
@MainActor
final class LumenWindowOwnershipTests: XCTestCase {
    private func settle(_ window: NSWindow, _ turns: Int = 10) { settle([window], turns) }

    private func settle(_ windows: [NSWindow], _ turns: Int = 10) {
        for _ in 0..<turns {
            for window in windows { (window.contentView?.superview ?? window.contentView)?.layoutSubtreeIfNeeded() }
            RunLoop.current.run(until: Date().addingTimeInterval(0.015))
        }
    }

    private func host(_ root: some View) -> NSView {
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        host.sceneBridgingOptions = [.toolbars]
        return host
    }

    /// The root inside a view of the app's own, `top` points below its upper edge. SwiftUI manages a window whose
    /// content view is its own.
    private func holder(_ root: some View, top: CGFloat = 0) -> NSView {
        let holder = NSView(frame: CGRect(x: 0, y: 0, width: 600, height: 400)), host = host(root)
        host.frame = CGRect(x: 0, y: 0, width: 600, height: 400 - top)
        host.autoresizingMask = [.width, .height]
        holder.addSubview(host)
        return holder
    }

    private func window(_ mask: NSWindow.StyleMask = [.titled, .closable, .resizable], panel: Bool = false) -> NSWindow {
        _ = NSApplication.shared
        let rect = CGRect(x: 0, y: 0, width: 600, height: 400)
        return panel ? LumenHeadlessHost.panel(contentRect: rect, styleMask: mask, backing: .buffered, defer: false)
            : LumenHeadlessHost.window(contentRect: rect, styleMask: mask, backing: .buffered, defer: false)
    }

    // MARK: Toolbar items

    /// The app's items used to get the highest priority, and one between the title and the status the lowest.
    func testAnAppsToolbarItemsKeepTheirPriority() throws {
        let root = LumenWorkspaceWindow(panels: .constant(.init())) {
            Color.clear.toolbar {
                ToolbarItem(placement: .navigation) { Button("Back") {} }.visibilityPriority(.high)
                ToolbarItem(placement: .navigation) { Button("Recent") {} }
                ToolbarItem(placement: .primaryAction) { Button("Share") {} }.visibilityPriority(.low)
            }
        } sidebar: { Color.clear } topLeading: {
            LumenToolbarIdentity("Field Notes", systemImage: "doc.fill", hue: .hueOrange)
        } topCenter: {
            LumenToolbarStatus(.working("Saving", progress: 0.4))
        }
        let window = window([.titled, .closable, .resizable, .fullSizeContentView])
        defer { window.close() }
        window.toolbarStyle = .unifiedCompact
        window.contentView = host(root.lumenPaletteRoot())
        window.setContentSize(CGSize(width: 1200, height: 600))
        LumenHeadlessHost.order(window)
        settle(window)
        let toolbar = try XCTUnwrap(window.toolbar)
        for width: CGFloat in [1200, 1000, 760, 1200] {
            window.setContentSize(CGSize(width: width, height: 600))
            settle(window)
            let hosted = toolbar.items.filter { $0.view != nil }
            let own = hosted.filter { LumenTopBarPart($0) == nil }.map(\.visibilityPriority.rawValue)
            XCTAssertEqual(own.count, 3, "\(width)")
            XCTAssertEqual(own.map { $0.signum() }, [1, 0, -1], "\(width): \(own)")
            XCTAssertEqual(hosted.compactMap { LumenTopBarPart($0) }, [.leading, .status, .trailing], "\(width)")
            for item in hosted {
                guard let part = LumenTopBarPart(item) else { continue }
                XCTAssertEqual(item.visibilityPriority, part == .status ? .low : part == .leading ? .standard : .high, "\(width): \(part)")
            }
            XCTAssertTrue(toolbar.items.contains { $0.itemIdentifier == .flexibleSpace && $0.visibilityPriority == .high }, "\(width)")
        }
    }

    /// The layout check tells the items apart by a mark inside each. One that AppKit never had room for has it too,
    /// or the check would take its neighbors for it.
    func testAnItemThatNeverHadRoomIsReported() {
        for isFirst in [true, false] {
            let root = Color.clear
                .lumenTopBar {
                    LumenTopBar { Text("A project").fixedSize() } trailing: {
                        HStack { ForEach(0..<4, id: \.self) { _ in Button("Action") {}.fixedSize() } }
                    }
                }
                .toolbar {
                    ToolbarItem(placement: isFirst ? .navigation : .primaryAction) { Text("The app's own").frame(width: 500) }
                        .visibilityPriority(.high)
                }
                .lumenPaletteRoot()
            for (width, missing) in [(1000, []), (760, ["Leading", "Panels"])] as [(CGFloat, [String])] {
                let (recorder, _) = LumenConformance.layOut(root, size: CGSize(width: width, height: 400))
                XCTAssertEqual(recorder.droppedToolbarItems, missing, "\(width), the app's own item \(isFirst ? "first" : "last")")
            }
        }
    }

    // MARK: Title bar and toolbar

    func testWhatTheAppSetsAfterwardsStandsAndComesBack() {
        let window = window()
        defer { window.close() }
        window.toolbarStyle = .unified
        window.contentView = host(Color.clear.lumenPaletteRoot())
        LumenHeadlessHost.order(window)
        settle(window)
        XCTAssertFalse(window.titlebarAppearsTransparent, "nothing here needs a clear title bar")
        for transparent in [true, false, true] {
            window.titlebarAppearsTransparent = transparent
            settle(window)
            XCTAssertEqual(window.titlebarAppearsTransparent, transparent)
        }
        window.toolbarStyle = .unifiedCompact
        settle(window)
        XCTAssertEqual(window.toolbarStyle, .unifiedCompact)
        window.toolbarStyle = .expanded
        settle(window)
        XCTAssertEqual(window.toolbarStyle, .unified, "one row, unless the app opts out")

        window.contentView = NSView()
        settle(window)
        XCTAssertTrue(window.titlebarAppearsTransparent, "the app's last word")
        XCTAssertEqual(window.toolbarStyle, .expanded, "the app's last word")
        XCTAssertFalse(window.styleMask.contains(.fullSizeContentView), "Lumen's own")
    }

    /// A clear title bar that a root needs is not the app's, and neither is what the app sets over it lost.
    func testARootsNeedCoversWhatTheAppSetsUntilItLeaves() {
        let window = window()
        defer { window.close() }
        window.titlebarAppearsTransparent = true
        window.contentView = host(LumenSettingsSidebarView([
            LumenSettingsCategory(id: "general", title: "General", systemImage: "gearshape.fill", hue: .hueGraphite) { Text("General") },
        ]).lumenPaletteRoot())
        LumenHeadlessHost.order(window)
        settle(window, 20)
        window.titlebarAppearsTransparent = false
        settle(window)
        XCTAssertTrue(window.titlebarAppearsTransparent, "the sidebar reaches up behind it")
        window.contentView = NSView()
        settle(window)
        XCTAssertFalse(window.titlebarAppearsTransparent, "the app's last word")
    }

    /// A top bar of Lumen's paints the title bar, also from a row of its own under it. A bar further down, in a preview
    /// of a window, say, doesn't, wherever its page has scrolled and whatever room the preview has above it.
    func testATitleBarThatLumenPaintsIsClear() {
        let page = Text("Page").frame(maxWidth: .infinity, maxHeight: .infinity)
        func barred(_ placement: LumenTopBarPlacement) -> some View {
            page.lumenTopBar { LumenTopBar { Text("Name") } trailing: { Text("Done") } }.lumenTopBarPlacement(placement)
        }
        func rooted(_ content: some View, top: CGFloat = 0) -> NSView { holder(content.lumenPaletteRoot(), top: top) }
        let row = barred(.underTitleBar), preview = row.safeAreaPadding(.top, 28).frame(height: 150)
        let previews = VStack(spacing: 0) {
            row.frame(height: 120)
            barred(.unified).frame(height: 120)
            LumenTitlebarBackground().frame(height: 120)
            preview
            Color.clear.frame(height: 900)
        }
        let cases: [(String, NSView, Bool)] = [
            ("no bar", rooted(page), false),
            ("in the title bar", rooted(barred(.unified)), true),
            ("in a row under it", rooted(row), true),
            ("under a banner of the app's, where the color ends below the title bar",
             rooted(row.safeAreaInset(edge: .top) { Text("Banner").frame(height: 24) }), false),
            ("in a view that starts further down in the title bar", rooted(row, top: 10), true),
            ("in a view under the title bar", rooted(row, top: 60), false),
            ("further down", rooted(VStack { page; row.frame(height: 120) }), false),
            ("further down, with room above it", rooted(VStack { page; preview }), false),
            ("in a page that scrolls", rooted(ScrollView { previews }), false),
            ("in a list that scrolls", rooted(List { row.frame(height: 120); Color.clear.frame(height: 900) }), false),
        ]
        for (name, content, isClear) in cases {
            let window = window()
            defer { window.close() }
            window.contentView = content
            LumenHeadlessHost.order(window)
            settle(window)
            XCTAssertEqual(window.titlebarAppearsTransparent, isClear, name)
            let views = sequence(first: [content]) { $0.isEmpty ? nil : $0.flatMap(\.subviews) }.joined()
            if let scroll = views.lazy.compactMap({ $0 as? NSScrollView }).first {
                for offset: CGFloat in [20, 60, 180, 300, 400, 500] {
                    scroll.contentView.scroll(to: CGPoint(x: 0, y: offset))
                    settle(window, 3)
                    XCTAssertEqual(window.titlebarAppearsTransparent, isClear, "\(name), by \(offset)")
                }
            }
            window.contentView = NSView()
            settle(window)
            XCTAssertFalse(window.titlebarAppearsTransparent, "\(name): the app's own, once Lumen has left")
        }
    }

    func testFullSizeContentStaysOnlyIfTheAppAskedForIt() {
        let cases: [(String, (NSWindow) -> Void, Bool)] = [
            ("never", { _ in }, false),
            ("in passing, with another setting", { $0.styleMask.insert(.miniaturizable) }, false),
            ("afterwards", { $0.styleMask.insert(.fullSizeContentView) }, true),
            ("afterwards, and no more", { $0.styleMask.insert(.fullSizeContentView); $0.styleMask.remove(.fullSizeContentView) }, false),
        ]
        for (name, sets, stays) in cases {
            let window = window()
            defer { window.close() }
            window.contentView = host(Color.clear.lumenPaletteRoot())
            LumenHeadlessHost.order(window)
            settle(window)
            XCTAssertTrue(window.styleMask.contains(.fullSizeContentView), name)
            sets(window)
            settle(window)
            XCTAssertTrue(window.styleMask.contains(.fullSizeContentView), "\(name): Lumen's content reaches the top")
            window.contentView = NSView()
            settle(window)
            XCTAssertEqual(window.styleMask.contains(.fullSizeContentView), stays, name)
        }
    }

    /// The window lost the height of its title bar, and one that remembers its frame lost it each time it came back.
    /// Later it kept its size and climbed by that height instead.
    func testTheAppsFrameStays() {
        for toolbar in [false, true] {
            let content = Text("Name").frame(maxWidth: .infinity, maxHeight: .infinity)
            let root = toolbar ? AnyView(content.lumenTopBar { LumenTopBar { Text("Name") } trailing: { Text("Done") } }) : AnyView(content)
            let window = window()
            defer { window.close() }
            window.toolbarStyle = .unified
            let frame = window.frame
            LumenHeadlessHost.order(window)
            window.contentView = holder(root.lumenPaletteRoot())
            settle(window)
            XCTAssertTrue(window.styleMask.contains(.fullSizeContentView), "toolbar \(toolbar): Lumen is in the window")
            XCTAssertEqual(window.frame, frame, "toolbar \(toolbar): with Lumen in the window")

            for change in ["another toolbar", "no full-size content", "both", "its own style again", "no title bar for a moment"] {
                switch change {
                case "another toolbar": window.toolbarStyle = .expanded
                case "no full-size content": window.styleMask.remove(.fullSizeContentView)
                case "its own style again": window.styleMask = [.titled, .closable, .resizable]
                case "both":
                    window.toolbarStyle = .expanded
                    window.styleMask.remove(.fullSizeContentView)
                default:
                    window.styleMask = .borderless
                    window.styleMask = [.titled, .closable, .resizable]
                }
                settle(window)
                XCTAssertEqual(window.toolbarStyle, .unified, "toolbar \(toolbar), \(change)")
                XCTAssertTrue(window.styleMask.contains(.fullSizeContentView), "toolbar \(toolbar), \(change)")
                XCTAssertEqual(window.frame, frame, "toolbar \(toolbar), \(change): AppKit's part is undone too")
                window.toolbarStyle = .unified
                settle(window)
            }

            window.styleMask.remove(.fullSizeContentView)
            window.setContentSize(CGSize(width: 700, height: 500))
            let larger = window.frame.size
            settle(window)
            XCTAssertEqual(window.frame.size, larger, "toolbar \(toolbar): a size set with another title bar")

            window.contentView = NSView()
            settle(window)
            XCTAssertFalse(window.styleMask.contains(.fullSizeContentView), "toolbar \(toolbar): Lumen has left")
            XCTAssertEqual(window.frame.size, larger, "toolbar \(toolbar): after Lumen has left")
        }
    }

    /// An app can take a window's title bar away for a while, to present something, say. Without one the window is the
    /// app's alone, and every time the title bar comes back the window is where it was, and as large. It lost a title
    /// bar's height each time, or grew or climbed by it, depending on how the app went about it.
    func testATitleBarThatTheAppTakesAwayAndGivesBack() {
        enum Way: CaseIterable { case itsOwnStyle, theStyleItHad, onlyTheTitleBar }
        struct Case {
            let name: String, own: NSWindow.StyleMask, way: Way, hasToolbar: Bool
            /// With Lumen's root in it, and one like it without.
            let window: NSWindow, plain: NSWindow
            var frame = CGRect.zero, smallest = CGSize.zero, toolbar: NSToolbar?
        }
        func takeAway(_ way: Way, _ window: NSWindow) -> NSWindow.StyleMask {
            let had = window.styleMask
            if way == .onlyTheTitleBar { window.styleMask.remove(.titled) } else { window.styleMask = .borderless }
            return had
        }
        func giveBack(_ way: Way, _ window: NSWindow, own: NSWindow.StyleMask, had: NSWindow.StyleMask) {
            switch way {
            case .itsOwnStyle: window.styleMask = own
            case .theStyleItHad: window.styleMask = had
            case .onlyTheTitleBar: window.styleMask.insert(.titled)
            }
        }
        let bits: NSWindow.StyleMask = [.titled, .fullSizeContentView]
        let titled: NSWindow.StyleMask = [.titled, .closable, .resizable]
        var cases: [Case] = []
        for own in [titled, titled.union(.fullSizeContentView)] {
            for hasToolbar in [false, true] {
                for way in Way.allCases {
                    let content = Text("Name").frame(maxWidth: .infinity, maxHeight: .infinity)
                    let root = hasToolbar ? AnyView(content.lumenTopBar { LumenTopBar { Text("Name") } trailing: { Text("Done") } }) : AnyView(content)
                    let window = window(own), plain = self.window(own)
                    window.toolbarStyle = .unified
                    window.contentView = holder(root.frame(minWidth: 420, minHeight: 260).lumenPaletteRoot())
                    cases.append(Case(name: "\(way), \(own == titled ? "a title bar" : "full-size content")\(hasToolbar ? ", a toolbar" : "")",
                                      own: own, way: way, hasToolbar: hasToolbar, window: window, plain: plain))
                }
            }
        }
        defer { for it in cases { it.window.close(); it.plain.close() } }
        for it in cases { LumenHeadlessHost.order(it.window) }
        settle(cases.map(\.window))
        for index in cases.indices {
            cases[index].frame = cases[index].window.frame
            cases[index].smallest = LumenHeadlessHost.smallestFrame(of: cases[index].window)
            cases[index].toolbar = cases[index].window.toolbar
            XCTAssertEqual(cases[index].smallest.width, 420, cases[index].name)
            XCTAssertEqual(cases[index].toolbar != nil, cases[index].hasToolbar, cases[index].name)
            cases[index].plain.setFrame(cases[index].window.frame, display: false)
            XCTAssertTrue(cases[index].window.styleMask.contains(.fullSizeContentView), "\(cases[index].name): Lumen is in the window")
        }
        for round in 1...2 {
            let had = cases.map { (window: takeAway($0.way, $0.window), plain: takeAway($0.way, $0.plain)) }
            settle(cases.map(\.window))
            for it in cases {
                let bare = NSWindow.contentRect(forFrameRect: it.frame, styleMask: it.own)
                XCTAssertEqual(it.window.frame, bare, "\(it.name), round \(round): without its title bar")
                XCTAssertEqual(it.window.styleMask.intersection(bits), it.plain.styleMask.intersection(bits), "\(it.name), round \(round): nothing of Lumen's")
                if !it.hasToolbar { XCTAssertEqual(it.plain.frame, bare, "\(it.name): that is what AppKit does") }
            }
            for (it, had) in zip(cases, had) {
                giveBack(it.way, it.window, own: it.own, had: had.window)
                giveBack(it.way, it.plain, own: it.own, had: had.plain)
                // macOS has dropped the toolbar along with the title bar. The app sets it again, the first time.
                if round == 1 { it.window.toolbar = it.toolbar }
            }
            settle(cases.map(\.window))
            for it in cases {
                XCTAssertEqual(it.window.frame, it.frame, "\(it.name), round \(round): with it again")
                XCTAssertTrue(it.window.styleMask.contains(.fullSizeContentView), "\(it.name), round \(round): Lumen's content reaches the top")
                guard round == 1 else { continue }
                XCTAssertEqual(LumenHeadlessHost.smallestFrame(of: it.window), it.smallest, "\(it.name): as small as it can get")
                if it.hasToolbar { XCTAssertEqual(it.window.toolbar?.visibleItems?.isEmpty, false, "\(it.name): the top bar") }
                if !it.hasToolbar { XCTAssertEqual(it.plain.frame, it.frame, "\(it.name): that is what AppKit does") }
            }
        }
        for it in cases { it.window.contentView = NSView() }
        settle(cases.map(\.window))
        for it in cases {
            XCTAssertEqual(it.window.styleMask.contains(.fullSizeContentView), it.own.contains(.fullSizeContentView), "\(it.name): after Lumen has left")
            XCTAssertEqual(it.window.frame, it.frame, "\(it.name): after Lumen has left")
        }
    }

    /// The app can keep the window's style, with what Lumen had added to it, for longer than Lumen stays.
    func testATitleBarThatComesBackAfterLumenHasLeft() {
        let window = window(), root = NSObject()
        defer { window.close() }
        LumenHeadlessHost.order(window)
        let frame = window.frame
        LumenNativeWindowChrome.of(window).set(.init(hasNativeSidebar: true), for: root)
        settle(window)
        XCTAssertTrue(window.titlebarAppearsTransparent, "the sidebar reaches up behind it")
        let kept = window.styleMask
        XCTAssertTrue(kept.contains(.fullSizeContentView))
        window.styleMask = .borderless
        settle(window)
        XCTAssertFalse(window.titlebarAppearsTransparent, "nothing reaches up behind a title bar that isn't there")
        LumenNativeWindowChrome.remove(root, from: window)
        settle(window)
        window.styleMask = kept
        settle(window)
        XCTAssertFalse(window.styleMask.contains(.fullSizeContentView), "Lumen's own")
        XCTAssertFalse(window.titlebarAppearsTransparent)
        XCTAssertEqual(window.frame, frame)
    }

    /// Each root used to take what the other had set for the app's own.
    func testRootsSideBySideShareOneSetup() {
        let window = window()
        defer { window.close() }
        let holder = NSView(frame: CGRect(x: 0, y: 0, width: 600, height: 400))
        window.contentView = holder
        window.toolbarStyle = .expanded
        let hosts = (0..<2).map { index in
            let host = host(Color.clear.lumenPaletteRoot())
            host.frame = CGRect(x: CGFloat(index) * 300, y: 0, width: 300, height: 400)
            holder.addSubview(host)
            return host
        }
        LumenHeadlessHost.order(window)
        settle(window)
        XCTAssertTrue(window.styleMask.contains(.fullSizeContentView))
        XCTAssertEqual(window.toolbarStyle, .unified)
        nonisolated(unsafe) var changes: [String] = []
        let observations = [window.observe(\.styleMask) { _, _ in changes.append("style mask") },
                            window.observe(\.toolbarStyle) { _, _ in changes.append("toolbar style") }]
        hosts[0].removeFromSuperview()
        settle(window)
        observations.forEach { $0.invalidate() }
        XCTAssertEqual(changes, [], "the other root still needs the setup, all the time")
        XCTAssertTrue(window.styleMask.contains(.fullSizeContentView))
        XCTAssertEqual(window.toolbarStyle, .unified)
        hosts[1].removeFromSuperview()
        settle(window)
        XCTAssertFalse(window.styleMask.contains(.fullSizeContentView), "nobody needs it")
        XCTAssertEqual(window.toolbarStyle, .expanded, "the app's own")
    }

    // MARK: Windows that someone else presents

    private struct Setup: Equatable, CustomStringConvertible {
        let mask: UInt, frame: CGSize, minimum: CGSize, narrowest: CGFloat, style: Int, transparent: Bool
        @MainActor init(_ window: NSWindow) {
            // Not `minSize`, which goes up with the title bar when SwiftUI puts a toolbar in it.
            (mask, frame, minimum) = (window.styleMask.rawValue, window.frame.size, window.contentMinSize)
            narrowest = LumenHeadlessHost.smallestFrame(of: window).width
            (style, transparent) = (window.toolbarStyle.rawValue, window.titlebarAppearsTransparent)
        }
        var description: String { "mask \(mask), frame \(frame), minimum \(minimum), at least \(narrowest) wide, toolbar \(style), transparent \(transparent)" }
    }

    private var contents: [(String, AnyView)] {
        let settings = LumenSettingsSidebarView([
            LumenSettingsCategory(id: "general", title: "General", systemImage: "gearshape.fill", hue: .hueGraphite) { Text("General") },
        ])
        return [
            ("a root", AnyView(Text("Name").frame(minWidth: 700, minHeight: 500).lumenPaletteRoot())),
            ("roots in each other", AnyView(Text("Name").frame(minWidth: 700, minHeight: 500).lumenPaletteRoot().lumenPaletteRoot())),
            ("a bar", AnyView(Text("Name").lumenTopBar { LumenTopBar { Text("Name") } trailing: { Text("Done") } }
                .frame(minWidth: 700, minHeight: 500).lumenPaletteRoot())),
            ("settings", AnyView(settings)),
            ("settings in a root", AnyView(settings.lumenPaletteRoot())),
        ]
    }

    func testAPanelWithoutATitleBarKeepsItsOwnSetup() {
        for (name, content) in contents {
            let window = window([.borderless, .nonactivatingPanel], panel: true)
            defer { window.close() }
            window.contentMinSize = CGSize(width: 200, height: 100)
            let before = Setup(window)
            window.contentView = holder(content)
            LumenHeadlessHost.order(window)
            settle(window, 20)
            XCTAssertEqual(Setup(window), before, name)
        }
    }

    func testASheetKeepsItsOwnSetup() {
        let parent = window()
        defer { parent.close() }
        for (name, content) in contents {
            // The scaffold sizes a window of its own at once, and nobody can tell what one of the app's will be.
            for origin in name.hasPrefix("settings") ? ["from another root"] : ["from another root", "from the app"] {
                let window = window()
                defer { LumenHeadlessHost.makeSheet(window, on: nil); window.close() }
                window.contentMinSize = CGSize(width: 200, height: 100)
                window.toolbarStyle = .expanded
                let before = Setup(window)
                let scope = LumenWindowRootScope()
                scope.window = parent
                window.contentView = holder(content.environment(\.lumenWindowRootScope, origin == "from the app" ? nil : scope))
                settle(window, 20)
                if origin == "from another root" { XCTAssertEqual(Setup(window), before, "\(name), \(origin): before it shows") }
                LumenHeadlessHost.makeSheet(window, on: parent)
                LumenHeadlessHost.order(window)
                settle(window, 20)
                XCTAssertEqual(Setup(window), before, "\(name), \(origin)")
            }
        }
    }

    /// Whatever its style mask says. The checks took a sheet's own top for content under a title bar.
    func testASheetHasNoTitleBarForItsContentToRunUnder() {
        let parent = window(), window = window([.titled, .fullSizeContentView])
        LumenHeadlessHost.makeSheet(window, on: parent)
        defer { LumenHeadlessHost.makeSheet(window, on: nil); window.close(); parent.close() }
        let size = window.frame.size
        window.contentView = holder(Color.clear.frame(minWidth: size.width, minHeight: size.height).lumenPaletteRoot())
        LumenHeadlessHost.order(window)
        settle(window, 20)
        XCTAssertEqual(window.frame.size, size)
        XCTAssertEqual(LumenLayoutAudit.findings(in: window).filter { $0.rule.hasPrefix("content-") }, [])
    }

    /// The same content in a window of its own, so the tests above can fail.
    func testATitledWindowOfItsOwnIsSetUp() {
        for (name, content) in contents {
            for panel in [false, true] {
                let window = window(panel: panel)
                defer { window.close() }
                window.toolbarStyle = .expanded
                window.contentView = holder(content)
                LumenHeadlessHost.order(window)
                settle(window, 20)
                XCTAssertTrue(window.styleMask.contains(.fullSizeContentView), "\(name), panel \(panel)")
                XCTAssertEqual(window.toolbarStyle, .unified, "\(name), panel \(panel)")
                if !name.hasPrefix("settings") { XCTAssertGreaterThanOrEqual(LumenHeadlessHost.smallestFrame(of: window).width, 700, "\(name), panel \(panel)") }
            }
        }
    }
}
