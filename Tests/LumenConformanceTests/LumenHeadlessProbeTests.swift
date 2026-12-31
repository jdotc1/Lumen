import AppKit
import LumenHeadlessGuard
import LumenTestSupport
import XCTest

@MainActor
final class LumenHeadlessProbeTests: XCTestCase {
    /// The process guard prevents presentation and activation of a test window.
    func testGuardedHostNeverShowsOrActivates() {
        XCTAssertTrue(LumenHeadlessGuardInstalled(), "Every test bundle must load the process guard")
        let before = NSWorkspace.shared.frontmostApplication?.processIdentifier
        XCTAssertNotNil(before)
        XCTAssertNotEqual(before, ProcessInfo.processInfo.processIdentifier)
        let window = LumenHeadlessHost.window(contentRect: .init(x: 0, y: 0, width: 160, height: 90),
                                             styleMask: [.titled], backing: .buffered, defer: false)
        defer { window.close() }
        window.title = "Headless safety probe"
        window.contentView = NSView(frame: .init(x: 0, y: 0, width: 160, height: 90))
        LumenHeadlessHost.order(window)
        LumenHeadlessGuardBeginExpectedAttempt(window, "makeKeyAndOrderFront:")
        window.makeKeyAndOrderFront(nil)
        XCTAssertEqual(LumenHeadlessGuardEndExpectedAttempt(), 1, "Guard must catch before AppKit dispatch")
        window.setContentSize(.init(width: 310, height: 170))
        window.contentView?.layoutSubtreeIfNeeded()
        window.update()
        XCTAssertEqual(window.constrainFrameRect(window.frame, to: NSScreen.main), window.frame)
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        LumenHeadlessGuardCheck()
        let after = NSWorkspace.shared.frontmostApplication?.processIdentifier
        // Someone at the Mac may switch apps meanwhile; what matters is that this process never comes forward.
        XCTAssertNotEqual(after, ProcessInfo.processInfo.processIdentifier)
        XCTAssertFalse(NSApp.isActive)
        XCTAssertFalse(window.isKeyWindow)
        XCTAssertFalse(window.isMainWindow)
        XCTAssertFalse(window.canBecomeKey)
        XCTAssertFalse(window.canBecomeMain)
        XCTAssertEqual(window.alphaValue, 0)
        XCTAssertTrue(window.ignoresMouseEvents)
        XCTAssertTrue(window.isExcludedFromWindowsMenu)
        XCTAssertFalse(NSScreen.screens.contains { $0.frame.intersects(window.frame) })
        let snapshot = LumenHeadlessGuardSnapshot()
        XCTAssertEqual(snapshot["violations"] as? Int, 0)
        XCTAssertEqual(snapshot["visible"] as? Int, 0)
        XCTAssertEqual(snapshot["intersecting"] as? Int, 0)
        print("HEADLESS PROBE: frontmostBefore=\(String(describing: before)); frontmostAfter=\(String(describing: after)); process=\(ProcessInfo.processInfo.processIdentifier); \(snapshot)")
    }

    /// macOS draws some text fields through a window that always says it is key. The guard goes by what
    /// AppKit recorded, or a test showing such a field fails whenever that window is around.
    func testAWindowThatOnlyClaimsToBeKeyIsNotAViolation() {
        let window = ClaimsKeyWindow(contentRect: .init(x: 0, y: 0, width: 40, height: 20), styleMask: .borderless,
                                     backing: .buffered, defer: false)
        defer { window.close() }
        XCTAssertTrue(window.isKeyWindow)
        XCTAssertNil(NSApp.keyWindow)
        let snapshot = LumenHeadlessGuardSnapshot()
        XCTAssertEqual(snapshot["violations"] as? Int, 0)
        XCTAssertEqual(snapshot["key"] as? Int, 0)
    }

    /// Where a window sits on its screen is part of what a test has to see. Parked windows went to a place that
    /// depended on their size alone, so a window could wander without any test noticing.
    func testAWindowBeyondEveryScreenStaysWhereItIsPut() throws {
        let window = LumenHeadlessHost.window(contentRect: .init(x: 0, y: 0, width: 300, height: 200),
                                             styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        defer { window.close() }
        let parked = window.frame
        let larger = CGRect(x: parked.minX - 70, y: parked.minY - 90, width: parked.width + 40, height: parked.height + 60)
        window.setFrame(larger, display: false)
        XCTAssertEqual(window.frame, larger)
        window.setFrameOrigin(parked.origin)
        XCTAssertEqual(window.frame, CGRect(origin: parked.origin, size: larger.size))
        window.setFrameTopLeftPoint(CGPoint(x: larger.minX, y: larger.maxY))
        XCTAssertEqual(window.frame, larger)
        window.setContentSize(CGSize(width: 200, height: 100))
        window.update()
        XCTAssertEqual(CGPoint(x: window.frame.minX, y: window.frame.maxY), CGPoint(x: larger.minX, y: larger.maxY), "AppKit keeps the top left corner")

        // On a screen, or close to one, it goes far off again.
        let screen = try XCTUnwrap(NSScreen.screens.first).frame
        let left = try XCTUnwrap(NSScreen.screens.map(\.frame.minX).min()), bottom = try XCTUnwrap(NSScreen.screens.map(\.frame.minY).min())
        for (name, put) in [
            ("its frame", { $0.setFrame(CGRect(origin: screen.origin, size: larger.size), display: false) }),
            ("its origin", { $0.setFrameOrigin(CGPoint(x: screen.midX, y: screen.midY)) }),
            ("its top left corner", { $0.setFrameTopLeftPoint(CGPoint(x: screen.minX, y: screen.maxY)) }),
            ("just left of it", { $0.setFrameOrigin(CGPoint(x: left - $0.frame.width - 10, y: bottom - 200_000)) }),
            ("just below it", { $0.setFrameOrigin(CGPoint(x: left - 200_000, y: bottom - $0.frame.height - 10)) }),
        ] as [(String, (NSWindow) -> Void)] {
            put(window)
            XCTAssertLessThan(window.frame.maxX, left - 5000, name)
            XCTAssertLessThan(window.frame.maxY, bottom - 5000, name)
        }
    }

    /// A button or a key that someone holds down at the Mac while the tests run is theirs.
    func testNobodysHandsReachATest() throws {
        for name in ["pressedMouseButtons", "modifierFlags"] {
            let method = try XCTUnwrap(class_getClassMethod(NSEvent.self, NSSelectorFromString(name)))
            var image = Dl_info()
            XCTAssertNotEqual(dladdr(unsafeBitCast(method_getImplementation(method), to: UnsafeRawPointer.self), &image), 0, name)
            XCTAssertFalse(String(cString: image.dli_fname).contains("/AppKit.framework/"), "\(name) is still AppKit's own")
        }
        XCTAssertEqual(NSEvent.pressedMouseButtons, 0)
        XCTAssertEqual(NSEvent.modifierFlags, [])
    }

    private final class ClaimsKeyWindow: NSWindow {
        override var isKeyWindow: Bool { true }
    }
}
