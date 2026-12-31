import AppKit
import LumenTestSupport
import LumenTokens
import LumenUI
import SwiftUI
import XCTest
@testable import LumenCatalog

/// Beside a native sidebar, and in a welcome window, the title bar is clear. The theme's color has to be behind it:
/// the window's own is a grey, or white under a dark theme in a light window.
@MainActor
final class LumenTitleBandColorTests: XCTestCase {
    private let registry = LumenRegistry(packs: [.core, .code, .chart])

    private func bitmap(_ view: some View, size: CGSize, store: LumenThemeStore) throws -> NSBitmapImageRep {
        try bitmap(view.lumenPaletteRoot(store: store).environment(\.colorScheme, .light), size: size, dark: false)
    }

    private func bitmap(_ view: some View, size: CGSize, dark: Bool) throws -> NSBitmapImageRep {
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        host.sceneBridgingOptions = [.toolbars, .title]
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.setContentSize(size)
        LumenHeadlessHost.order(window)
        defer { window.close() }
        for _ in 0..<20 {
            (host.superview ?? host).layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        }
        return try XCTUnwrap(NSBitmapImageRep(data: LumenHeadlessHost.png(of: window)))
    }

    /// Whether the color at `point` is the one at `other`, both in points from the top left. The picture has the
    /// display's colors, so it is compared with itself.
    private func check(_ bitmap: NSBitmapImageRep, width: CGFloat, at point: CGPoint, matches other: CGPoint, _ label: String) throws {
        let scale = CGFloat(bitmap.pixelsWide) / width
        func color(_ point: CGPoint) throws -> NSColor {
            try XCTUnwrap(bitmap.colorAt(x: Int(point.x * scale), y: Int(point.y * scale)))
        }
        let seen = try color(point), wanted = try color(other)
        for (seen, wanted) in [(seen.redComponent, wanted.redComponent), (seen.greenComponent, wanted.greenComponent),
                               (seen.blueComponent, wanted.blueComponent)] {
            XCTAssertEqual(seen, wanted, accuracy: 0.02, "\(label) at \(point)")
        }
    }

    func testTheThemeColorsTheTitleBand() throws {
        let store = LumenThemeStore(registry: registry, configuration: LumenStoreConfiguration(appName: "LumenTests",
                                                                                              themesDirectory: URL(fileURLWithPath: "/dev/null/lumen-tests")),
                                    themes: registry.galleryThemes, persistsSelection: false)
        let theme = try XCTUnwrap(store.themes.first { $0.name == "Midnight" })
        // The band has the sidebar's color in this theme.
        XCTAssertEqual(theme.color(.toolbarBackground, for: .light, in: registry), theme.color(.bgSidebar, for: .light, in: registry))
        store.select(theme.id)
        let workspace = try bitmap(WorkspaceDemo(), size: CGSize(width: 1000, height: 660), store: store)
        for y in [4.0, 45] {
            try check(workspace, width: 1000, at: CGPoint(x: 700, y: y), matches: CGPoint(x: 120, y: 500), "Workspace")
        }
        let welcome = try bitmap(CatalogWelcome(), size: CGSize(width: 760, height: 460), store: store)
        for y in [4.0, 30, 38] {
            try check(welcome, width: 760, at: CGPoint(x: 700, y: y), matches: CGPoint(x: 700, y: 440), "Recent")
        }
        try check(welcome, width: 760, at: CGPoint(x: 440, y: 4), matches: CGPoint(x: 20, y: 440), "Welcome")
    }

    /// An app's own `NavigationSplitView`, with nothing from Lumen but the sidebar: no one else colors the title bar.
    func testASidebarAloneReachesTheTopOfTheWindow() throws {
        let view = NavigationSplitView {
            // Not a List, which is black in a picture without a screen.
            Text("One").frame(maxWidth: .infinity, maxHeight: .infinity).lumenSidebarColumn()
        } detail: {
            Color.clear
        }
        for dark in [false, true] {
            let picture = try bitmap(view, size: CGSize(width: 1000, height: 660), dark: dark)
            for y in [4.0, 20] {
                try check(picture, width: 1000, at: CGPoint(x: 120, y: y), matches: CGPoint(x: 120, y: 500), dark ? "Dark" : "Light")
            }
        }
    }
}
