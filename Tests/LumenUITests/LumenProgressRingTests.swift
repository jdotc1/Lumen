import AppKit
import SwiftUI
import XCTest
import LumenTestSupport
@testable import LumenUI

@MainActor final class LumenProgressRingTests: XCTestCase {
    /// Moves its ring down in the update in which the ring starts to turn, as a page does that is still being laid out.
    private struct MovingRing: View {
        @State private var top: CGFloat = 10
        var body: some View {
            VStack(spacing: 0) {
                Color.clear.frame(height: top)
                LumenProgressRing(progress: nil).frame(width: 20, height: 20)
                Spacer(minLength: 0)
            }
            .frame(width: 60, height: 200)
            .onAppear { top = 150 }
        }
    }

    /// The animation that turns the arc must not take its place along: the arc glided between the two places without end.
    func testTheArcOfATurningRingStaysInItsRing() throws {
        let host = NSHostingView(rootView: MovingRing().lumenPaletteRoot())
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 60, height: 200), styleMask: .borderless,
                                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        LumenHeadlessHost.prepare(window)
        defer { window.close() }
        var arcPixels = 0
        var stray = 0.0
        var sides = Set<Bool>()
        // Take the pictures first and read them afterwards: reading takes time in which the arc turns on. Eight can
        // still all fall on one side, so take more until both were seen.
        var rounds = 0
        while rounds < 1 || (sides.count < 2 && rounds < 10) {
            rounds += 1
            var pictures: [NSBitmapImageRep] = []
            for _ in 0..<8 {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.11))
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: bitmap)
                pictures.append(bitmap)
            }
            for bitmap in pictures {
                let scale = Double(bitmap.pixelsHigh) / 200
                var left = 0, right = 0
                for (x, y) in try coloredPoints(in: bitmap) {
                    let place = Double(y) / scale
                    if (148...172).contains(place) {
                        arcPixels += 1
                        if Double(x) / scale < 30 { left += 1 } else { right += 1 }
                    } else { stray = max(stray, 150 - place, place - 170) }
                }
                if left != right { sides.insert(left > right) }
            }
        }
        XCTAssertGreaterThan(arcPixels, 100, "the arc is drawn")
        XCTAssertEqual(sides.count, 2, "the arc turns from one side to the other")
        XCTAssertEqual(stray, 0, "points between the arc and its ring")
    }

    /// The pixels in a clear color, from the top left.
    private func coloredPoints(in bitmap: NSBitmapImageRep) throws -> [(x: Int, y: Int)] {
        let image = try XCTUnwrap(bitmap.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        var points: [(x: Int, y: Int)] = []
        for start in stride(from: 0, to: bytes.count, by: 4) where bytes[start + 3] > 127 {
            let most = max(bytes[start], bytes[start + 1], bytes[start + 2])
            let least = min(bytes[start], bytes[start + 1], bytes[start + 2])
            // The saturation, over 0.35.
            guard Int(most - least) * 100 > Int(most) * 35 else { continue }
            points.append((start / 4 % image.width, start / 4 / image.width))
        }
        return points
    }
}
