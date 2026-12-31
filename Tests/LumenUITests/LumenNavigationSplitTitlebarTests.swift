import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

/// A navigation split view placed below the title bar keeps the top of its content readable.
///
/// While a window's title bar draws a background, macOS gives such a split view a title bar strip of its
/// own, which blurs and fades the first 52 points of the content. The check draws one label at the top of
/// the split view and the same label far below it: the two must look the same.
@MainActor
final class LumenNavigationSplitTitlebarTests: XCTestCase {
    private enum Kind: String, CaseIterable { case workspace, utility, library, plain }
    /// How the split view comes and goes.
    private enum Way: String, CaseIterable { case atOnce, faded, inATab }
    @MainActor private final class Probe: ObservableObject {
        @Published var split = true
        var way = Way.atOnce
        var top = CGRect.zero, low = CGRect.zero
    }

    private struct Label: View {
        let report: (CGRect) -> Void
        var body: some View {
            Text("Open the fixture").font(.system(size: 14)).foregroundStyle(.primary).padding(4)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { report($0) }
        }
    }
    private struct Content: View {
        @ObservedObject var probe: Probe
        var body: some View {
            switch probe.way {
            case .atOnce:
                if probe.split { split } else { other }
            case .faded:
                ZStack { if probe.split { split.transition(.opacity) } else { other } }
            case .inATab:
                TabView(selection: .constant(probe.split)) {
                    Tab("Split", systemImage: "1.circle", value: true) { split }
                    Tab("Other", systemImage: "2.circle", value: false) { other }
                }
            }
        }
        private var other: some View { Text("No split view").frame(maxWidth: .infinity, maxHeight: .infinity) }
        private var split: some View {
            NavigationSplitView {
                Text("Source").navigationSplitViewColumnWidth(120)
            } detail: {
                VStack(spacing: 0) {
                    Label { probe.top = $0 }
                    Spacer(minLength: 0)
                    Label { probe.low = $0 }
                }
                .padding(8).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(nsColor: .textBackgroundColor))
            }
            .padding(16)
        }
    }
    private struct Root: View {
        let kind: Kind
        let probe: Probe
        var body: some View {
            switch kind {
            case .workspace:
                LumenWorkspaceWindow(panels: .constant(.init(leading: false, bottom: false, trailing: false))) {
                    Content(probe: probe)
                } topLeading: { Text("Workspace") }
            case .utility:
                LumenUtilityWindow(minimumSize: .init(width: 640, height: 400)) { Content(probe: probe) } topLeading: { Text("Utility") }
            case .library:
                LumenLibraryWindow(minimumSize: .init(width: 640, height: 400)) { Content(probe: probe) } topLeading: { Text("Library") }
            case .plain:
                VStack(spacing: 0) { Text("Header").frame(height: 40); Content(probe: probe) }
            }
        }
    }

    /// Taller than any of these windows asks for, so none grows after the labels report their places.
    private func window(_ kind: Kind, _ probe: Probe, dark: Bool = false, rooted: Bool = true) -> NSWindow {
        let root = Root(kind: kind, probe: probe).frame(minWidth: 640, minHeight: 460)
        let host = NSHostingView(rootView: rooted ? AnyView(root.lumenPaletteRoot()) : AnyView(root))
        host.sizingOptions = []
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 900, height: 640),
                                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        LumenHeadlessHost.order(window)
        settle(window)
        return window
    }
    private func settle(_ window: NSWindow) {
        for _ in 0..<15 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
    }

    /// The mean difference per channel, 0 to 255, between the label at the top and the one below.
    private func difference(_ window: NSWindow, _ probe: Probe) throws -> Double {
        let image = NSBitmapImageRep(cgImage: try LumenRenderedAudit.capture(in: window).image)
        let scale = CGFloat(image.pixelsWide) / window.frame.width
        XCTAssertGreaterThan(probe.top.width, 60)
        XCTAssertEqual(probe.top.size, probe.low.size)
        XCTAssertGreaterThan(probe.low.minY - probe.top.minY, 150)
        var total = 0.0, count = 0.0
        for y in 0..<Int(probe.top.height * scale) {
            for x in 0..<Int(probe.top.width * scale) {
                func color(_ rect: CGRect) throws -> NSColor {
                    try XCTUnwrap(image.colorAt(x: Int((rect.minX * scale).rounded()) + x, y: Int((rect.minY * scale).rounded()) + y))
                }
                let a = try color(probe.top), b = try color(probe.low)
                total += Double(abs(a.redComponent - b.redComponent) + abs(a.greenComponent - b.greenComponent)
                    + abs(a.blueComponent - b.blueComponent)) * 255 / 3
                count += 1
            }
        }
        return total / count
    }

    func testTheTopOfANestedNavigationSplitIsNotCovered() throws {
        for kind in Kind.allCases {
            for dark in [false, true] {
                let probe = Probe()
                let window = window(kind, probe, dark: dark)
                defer { window.close() }
                XCTAssertTrue(window.titlebarAppearsTransparent, "\(kind)")
                XCTAssertLessThan(try difference(window, probe), 1, "\(kind), \(dark ? "dark" : "light")")
            }
        }
    }

    /// The same window without Lumen: the strip is there, so the comparison above can see it.
    func testTheComparisonSeesTheStrip() throws {
        let probe = Probe()
        let window = window(.plain, probe, rooted: false)
        defer { window.close() }
        XCTAssertFalse(window.titlebarAppearsTransparent)
        XCTAssertGreaterThan(try difference(window, probe), 4)
    }

    /// SwiftUI lays a split view out before it puts it into the window, and one can leave after the last layout.
    func testASplitThatComesAndGoesIsNoticedAndOtherWindowsKeepTheirTitleBar() throws {
        for kind in Kind.allCases {
            for way in Way.allCases where way == .atOnce || kind == .workspace {
                let probe = Probe()
                (probe.split, probe.way) = (false, way)
                let window = window(kind, probe)
                defer { window.close() }
                let before = window.titlebarAppearsTransparent
                if kind == .plain { XCTAssertFalse(before, "nothing here needs a clear title bar") }
                for time in ["first", "again"] where time == "first" || way == .inATab {
                    withAnimation(way == .faded ? .easeOut(duration: 0.1) : nil) { probe.split = true }
                    settle(window)
                    XCTAssertTrue(window.titlebarAppearsTransparent, "\(kind), \(way), \(time)")
                    XCTAssertLessThan(try difference(window, probe), 1, "\(kind), \(way), \(time)")
                    withAnimation(way == .faded ? .easeOut(duration: 0.1) : nil) { probe.split = false }
                    settle(window)
                    XCTAssertEqual(window.titlebarAppearsTransparent, before, "\(kind), \(way), \(time): it has gone")
                }
            }
        }
    }

    /// Some of these windows keep a clear title bar of their own, so each is compared with one that never
    /// held a split view.
    func testTheTitleBarIsAsBeforeOnceTheSplitGoesAway() {
        for kind in Kind.allCases {
            let without = Probe(), probe = Probe()
            without.split = false
            let expected = window(kind, without), window = window(kind, probe)
            defer { expected.close(); window.close() }
            XCTAssertTrue(window.titlebarAppearsTransparent, "\(kind)")
            probe.split = false
            settle(window)
            XCTAssertEqual(window.titlebarAppearsTransparent, expected.titlebarAppearsTransparent, "\(kind)")
        }
    }
}
