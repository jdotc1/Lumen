import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// Lumen measures a window when something tells it to. A change that nobody tells of, such as one at the end of an
/// animation, would leave the title bar, the smallest size or the content's place as they were before it.
@MainActor
final class LumenWindowUpToDateTests: XCTestCase {
    @Observable final class App {
        var sidebar = true
        var header = false
        var split = false
        var tall = false
        var tools = true
        var signedIn = true
    }

    private enum Kind: CaseIterable { case workspace, utility, content, nativeSplit, sidebarList }

    private struct Root: View {
        let kind: Kind
        let app: App

        var body: some View {
            if app.signedIn { window } else { Text("Sign in").frame(maxWidth: .infinity, maxHeight: .infinity) }
        }

        @ViewBuilder private var window: some View {
            switch kind {
            case .workspace:
                LumenWorkspaceWindow(panels: Binding(get: { .init(leading: app.sidebar) }, set: { app.sidebar = $0.leading })) { content }
                    sidebar: { Text("Sources") } topLeading: { Text("Workspace") } topTrailing: { if app.tools { Button("Add") {} } }
            case .utility:
                LumenUtilityWindow(panels: Binding(get: { .init(sidebar: app.sidebar) }, set: { app.sidebar = $0.sidebar })) { content }
                    sidebar: { Text("Sources") } topLeading: { Text("Utility") } topTrailing: { if app.tools { Button("Add") {} } }
            case .content:
                content.toolbar { if app.tools { ToolbarItem { Button("Add") {} } } }
            case .nativeSplit:
                NavigationSplitView(columnVisibility: Binding(get: { app.sidebar ? .all : .detailOnly }, set: { app.sidebar = $0 != .detailOnly })) {
                    List { Text("Sources") }
                } detail: { content }
                    .toolbar { if app.tools { ToolbarItem { Button("Add") {} } } }
            case .sidebarList:
                HSplitView {
                    if app.sidebar { List { Text("Sources") }.listStyle(.sidebar).frame(minWidth: 160, maxWidth: 240, maxHeight: .infinity) }
                    content
                }
            }
        }

        private var content: some View {
            VStack(spacing: 0) {
                if app.header { Text("Header").frame(height: 40) }
                if app.split {
                    NavigationSplitView { Text("Source") } detail: { Text("Open").frame(maxWidth: .infinity, maxHeight: .infinity) }.padding(16)
                } else {
                    Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minHeight: app.tall ? 420 : nil)
        }
    }

    /// The ways a window can hold its content.
    private enum Place: CaseIterable { case contentView, contentViewSizedBySwiftUI, controller, appsView }

    private func show(_ kind: Kind, _ app: App, in place: Place) -> NSWindow {
        let size = CGSize(width: 1100, height: 640)
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size),
                                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let root = Root(kind: kind, app: app).lumenPaletteRoot()
        if place == .controller {
            let controller = NSHostingController(rootView: root)
            controller.sceneBridgingOptions = [.toolbars]
            window.contentViewController = controller
            window.setContentSize(size)
        } else {
            let host = NSHostingView(rootView: root)
            if place != .contentViewSizedBySwiftUI { host.sizingOptions = [] }
            host.sceneBridgingOptions = [.toolbars]
            if place == .appsView {
                let holder = NSView(frame: CGRect(origin: .zero, size: size))
                host.frame = holder.bounds
                host.autoresizingMask = [.width, .height]
                holder.addSubview(host)
                window.contentView = holder
            } else {
                window.contentView = host
            }
        }
        LumenHeadlessHost.order(window)
        return window
    }

    /// Until nothing has moved for a while. What the windows are like then.
    private func settle(_ windows: [NSWindow]) -> [[String]] {
        var last: [[String]] = [], still = 0
        for _ in 0..<100 where still < 8 {
            for window in windows {
                window.contentView?.superview?.layoutSubtreeIfNeeded()
                window.displayIfNeeded()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.015))
            let now = windows.map(state)
            still = now == last ? still + 1 : 0
            last = now
        }
        return last
    }

    private func state(_ window: NSWindow) -> [String] {
        let content = LumenWindowAuditReports.record(for: window).contentFrame ?? .zero
        return [window.titlebarAppearsTransparent ? "clear title bar" : "opaque title bar", "window \(window.frame.size)",
                "smallest \(LumenHeadlessHost.smallestFrame(of: window))", "content \(content.size), \(window.frame.maxY - content.maxY) from the top"]
    }

    func testMeasuringAWindowOnceMoreChangesNothing() {
        _ = NSApplication.shared
        let there: [(String, ReferenceWritableKeyPath<App, Bool>)] = [
            ("the tools", \.tools), ("the sidebar", \.sidebar), ("a header", \.header), ("a split view", \.split), ("more height", \.tall),
        ]
        let between: [(String, ReferenceWritableKeyPath<App, Bool>)] = [("signing out", \.signedIn), ("signing in", \.signedIn)]
        // Back the way it came, and once more in the same order: there the sidebar returns beside an open split view.
        let orders = [there.reversed(), there].map { back in there + between + back.map { ("\($0), back", $1) } }
        let shown = Kind.allCases.flatMap { kind in
            Place.allCases.enumerated().map { index, place in
                let app = App(), animated = index % 2 == 1
                return (name: "\(kind), \(place)\(animated ? ", animated" : "")", changes: orders[index / 2], animated: animated,
                        app: app, window: show(kind, app, in: place))
            }
        }
        let windows = shown.map(\.window)
        defer { windows.forEach { $0.close() } }
        var last = settle(windows)
        for step in orders[0].indices {
            for one in shown {
                withAnimation(one.animated ? .easeOut(duration: 0.06) : nil) { one.app[keyPath: one.changes[step].1].toggle() }
            }
            let now = settle(windows)
            XCTAssertNotEqual(now, last, "step \(step): nothing changed, so nothing here is tested")
            for window in windows { NotificationCenter.default.post(name: NSWindow.didExposeNotification, object: window) }
            last = settle(windows)
            for (index, one) in shown.enumerated() { XCTAssertEqual(last[index], now[index], "\(one.name): \(one.changes[step].0)") }
        }
    }
}
