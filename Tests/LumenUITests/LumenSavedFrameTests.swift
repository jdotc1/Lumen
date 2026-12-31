import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// A window that AppKit brings back at its saved frame keeps that frame, however often it opens. One with a title bar
/// of two rows used to lose the height of the second each time.
@MainActor
final class LumenSavedFrameTests: XCTestCase {
    private let styles: [(String, NSWindow.ToolbarStyle)] = [("expanded", .expanded), ("preference", .preference), ("unified", .unified)]

    /// Opens a window as an app does: made with its content size, set up, then given its saved frame.
    private func open(_ name: String, _ style: NSWindow.ToolbarStyle, fullSize: Bool, resizable: Bool = true) -> (frame: CGRect, content: CGFloat) {
        var mask: NSWindow.StyleMask = [.titled, .closable]
        if resizable { mask.insert(.resizable) }
        if fullSize { mask.insert(.fullSizeContentView) }
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 100, y: 100, width: 600, height: 400), styleMask: mask, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let toolbar = NSToolbar(identifier: "saved-frame")
        window.toolbar = toolbar
        window.toolbarStyle = style
        let holder = NSView(frame: CGRect(x: 0, y: 0, width: 600, height: 400))
        let host = NSHostingView(rootView: Text("Name").frame(maxWidth: .infinity, maxHeight: .infinity).lumenPaletteRoot())
        host.sizingOptions = []
        host.frame = holder.bounds
        host.autoresizingMask = [.width, .height]
        holder.addSubview(host)
        window.contentView = holder
        if !name.isEmpty { window.setFrameAutosaveName(name) }
        LumenHeadlessHost.order(window)
        for _ in 0..<12 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        let result = (window.frame, window.contentLayoutRect.height)
        if !name.isEmpty { save(window, name) }
        window.close()
        window.setFrameAutosaveName("")
        return result
    }

    /// An app that saves the frame itself sets it before the window shows, without a name for AppKit.
    private func openAtOwn(_ frame: CGRect?, _ style: NSWindow.ToolbarStyle, fullSize: Bool, keeps: Bool) -> CGRect {
        var mask: NSWindow.StyleMask = [.titled, .closable, .resizable]
        if fullSize { mask.insert(.fullSizeContentView) }
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 100, y: 100, width: 600, height: 400), styleMask: mask, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.toolbar = NSToolbar(identifier: "own-frame")
        window.toolbarStyle = style
        let holder = NSView(frame: CGRect(x: 0, y: 0, width: 600, height: 400))
        let host = NSHostingView(rootView: Text("Name").frame(maxWidth: .infinity, maxHeight: .infinity)
            .lumenPaletteRoot().lumenKeepsWindowFrame(keeps && frame != nil))
        host.sizingOptions = []
        host.frame = holder.bounds
        host.autoresizingMask = [.width, .height]
        holder.addSubview(host)
        window.contentView = holder
        if let frame { window.setFrame(frame, display: false) }
        LumenHeadlessHost.order(window)
        for _ in 0..<12 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        defer { window.close() }
        return window.frame
    }

    func testAFrameThatTheAppSavesItselfStays() {
        var changedWithout = false
        for (label, style) in styles {
            for fullSize in [false, true] {
                let first = openAtOwn(nil, style, fullSize: fullSize, keeps: true)
                var frame = first
                for opening in 2...4 {
                    frame = openAtOwn(frame, style, fullSize: fullSize, keeps: true)
                    XCTAssertEqual(frame.size, first.size, "\(label), full size \(fullSize), opening \(opening)")
                }
                changedWithout = changedWithout || openAtOwn(first, style, fullSize: fullSize, keeps: false).size != first.size
            }
        }
        XCTAssertTrue(changedWithout, "Without the modifier every window kept its frame too, so nothing here is tested")
    }

    /// Saves what AppKit would, at a place on the screen: it doesn't bring back a frame that no screen shows, and the
    /// windows of a test are on none.
    private func save(_ window: NSWindow, _ name: String) {
        let screen = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1728, height: 1079)
        let size = window.frameDescriptor.split(separator: " ")[2...3].joined(separator: " ")
        let place = [screen.minX + 100, screen.minY + 100].map { "\(Int($0))" }.joined(separator: " ")
        let whole = [screen.minX, screen.minY, screen.width, screen.height].map { "\(Int($0)) " }.joined()
        UserDefaults.standard.set("\(place) \(size) \(whole)", forKey: "NSWindow Frame \(name)")
    }

    private func withName(_ body: (String) -> Void) {
        let name = "lumen-test-\(UUID().uuidString)"
        body(name)
        NSWindow.removeFrame(usingName: name)
        XCTAssertNil(UserDefaults.standard.string(forKey: "NSWindow Frame \(name)"), "Nothing stays in the settings")
    }

    func testAWindowKeepsItsSavedFrameEachTimeItOpens() {
        for (label, style) in styles {
            for fullSize in [false, true] {
                withName { name in
                    let first = open(name, style, fullSize: fullSize)
                    for opening in 2...5 {
                        let next = open(name, style, fullSize: fullSize)
                        XCTAssertEqual(next.frame, first.frame, "\(label), full size \(fullSize), opening \(opening)")
                    }
                }
            }
        }
    }

    /// Without a saved frame the content gets the height it was made with, as before.
    func testAFirstOpeningIsAsWithoutAName() {
        for (label, style) in styles {
            for fullSize in [false, true] {
                withName { name in
                    let named = open(name, style, fullSize: fullSize), plain = open("", style, fullSize: fullSize)
                    XCTAssertEqual(named.frame.size, plain.frame.size, "\(label), full size \(fullSize)")
                    XCTAssertEqual(named.content, plain.content, "\(label), full size \(fullSize)")
                }
            }
        }
    }

    func testWhatCountsAsTheSavedFrame() throws {
        let suite = "lumen-test-\(UUID().uuidString)"
        let settings = try temporarySettingsSuite()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: settings))
        func check(_ saved: String?, resizable: Bool = true, named: Bool = true) -> Bool {
            let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 600, height: 400),
                                                  styleMask: resizable ? [.titled, .resizable] : [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.setFrameAutosaveName(""); window.close(); NSWindow.removeFrame(usingName: suite) }
            if named { window.setFrameAutosaveName(suite) }
            window.setFrame(CGRect(x: 10, y: 20, width: 600, height: 432), display: false)
            defaults.set(saved, forKey: "NSWindow Frame \(suite)")
            return LumenNativeWindowChrome.isAtSavedFrame(window, in: defaults)
        }
        XCTAssertTrue(check("300 40 600 432 0 0 1728 1079 "), "Somewhere else on the screen, as large")
        XCTAssertFalse(check("10 20 600 460 0 0 1728 1079 "))
        XCTAssertFalse(check(nil))
        XCTAssertFalse(check("not a frame"))
        XCTAssertFalse(check("10 20 600 432 0 0 1728 1079 ", resizable: false))
        XCTAssertFalse(check("10 20 600 432 0 0 1728 1079 ", named: false))
    }
}
