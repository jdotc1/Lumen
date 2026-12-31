import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// A debug build photographs its windows only when it's asked to.
@MainActor
final class LumenLayoutAuditObserverTests: XCTestCase {
    func testOnlyTheSwitchAsksForIt() {
        XCTAssertFalse(LumenLayoutAuditObserver.isRequested([:]))
        XCTAssertFalse(LumenLayoutAuditObserver.isRequested(["LUMEN_LAYOUT_AUDIT": "0"]))
        XCTAssertTrue(LumenLayoutAuditObserver.isRequested(["LUMEN_LAYOUT_AUDIT": "1"]))
    }

    func testInstallingAStoreStartsNothing() async throws {
        try XCTSkipIf(LumenLayoutAuditObserver.isRequested(), "The switch is on for this run")
        LumenThemeStore.install(.shared, watchesThemesFolder: false)
        // A started observer would be set up by the next turn of the main actor.
        for _ in 0..<5 { await Task.yield() }
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(LumenLayoutAuditObserver.isRunning)
    }
}
