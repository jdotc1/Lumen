import AppKit
import LumenConformance
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// A theme with `motion: none` stops what moves by itself too.
@MainActor final class LumenStillThemeTests: XCTestCase {
    /// How many times a view's picture changes in about half a second. The system may round a color differently from one
    /// drawing to the next, so a pixel counts once a channel has moved by more than 8 of 255.
    private func changes(_ view: some View, size: CGSize, moving: Bool) throws -> Int {
        var theme = try XCTUnwrap(LumenRegistry.core.theme(id: LumenThemes.midnightID))
        var metrics = LumenThemeMetrics()
        metrics.motion = moving ? .standard : LumenThemeMetrics.Motion.none
        theme.metrics = metrics
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height)
            .lumenPaletteRoot(store: TestPack.store(registry: .core, themes: [theme]), windowChrome: false))
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        LumenHeadlessHost.prepare(window)
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        var changes = 0, last: Data?
        for _ in 0..<6 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.08))
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let picture = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            if let last, LumenSnapshot.compare(last, picture, channelTolerance: 8).differingPixelFraction > 0 { changes += 1 }
            last = picture
        }
        return changes
    }

    func testTheProgressRing() throws {
        let ring = LumenProgressRing(progress: nil), size = CGSize(width: 24, height: 24)
        XCTAssertGreaterThan(try changes(ring, size: size, moving: true), 0)
        XCTAssertEqual(try changes(ring, size: size, moving: false), 0)
    }

    func testTheWelcomeStars() throws {
        let stars = LumenStarfield(), size = CGSize(width: 200, height: 120)
        XCTAssertGreaterThan(try changes(stars, size: size, moving: true), 0)
        XCTAssertEqual(try changes(stars, size: size, moving: false), 0)
    }

    func testCharacterCounts() {
        XCTAssertEqual(LumenStringRow.characters(1), "1 char")
        XCTAssertEqual(LumenStringRow.characters(12), "12 chars")
    }
}
