import AppKit
import LumenTokens
import Observation
import SwiftUI
import XCTest
@testable import LumenUI

/// One SwiftUI view graph rendered offscreen with `ImageRenderer`, so a test can flip state in it
/// and read pixels back. No window is made. (A window capture with `cacheDisplay` does not apply
/// `.saturation`, so it can't see an inactive toolbar.)
@MainActor final class OffscreenPixels {
    let renderer: ImageRenderer<AnyView>
    let appearance: NSAppearance
    let size: CGSize

    init(_ view: some View, size: CGSize, dark: Bool, iconAppearance: LumenIconAppearance? = LumenIconAppearance("RegularAutomatic")) {
        self.size = size
        appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        renderer = ImageRenderer(content: AnyView(view
            .environment(\.colorScheme, dark ? .dark : .light)
            .transformEnvironment(\.lumenIconAppearance) { if let iconAppearance { $0 = iconAppearance } }
            .frame(width: size.width, height: size.height)))
        renderer.scale = 2
    }

    /// The current drawing at 2x, redrawn into 8-bit sRGB.
    /// - Parameter ground: a color to lay the drawing over afterwards, as a bar that is not part of
    ///   the view's own graph does.
    func bitmap(over ground: CGColor? = nil) throws -> NSBitmapImageRep {
        var image: CGImage?
        for _ in 0..<2 {
            appearance.performAsCurrentDrawingAppearance { image = renderer.cgImage }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        let cg = try XCTUnwrap(image)
        let context = try XCTUnwrap(CGContext(
            data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        if let ground {
            context.setFillColor(ground)
            context.fill(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return NSBitmapImageRep(cgImage: try XCTUnwrap(context.makeImage()))
    }
}

/// One pixel, 0...255 per channel, at a point measured from the top left.
struct Pixel: CustomStringConvertible {
    let r: Int, g: Int, b: Int

    init(_ rep: NSBitmapImageRep, x: CGFloat, y: CGFloat) {
        var values = [Int](repeating: 0, count: 5)
        rep.getPixel(&values, atX: Int(x * 2), y: Int(y * 2))
        r = values[0]; g = values[1]; b = values[2]
    }

    static func color(_ rep: NSBitmapImageRep, x: CGFloat, y: CGFloat) -> CGColor? {
        let p = Pixel(rep, x: x, y: y)
        return CGColor(srgbRed: CGFloat(p.r) / 255, green: CGFloat(p.g) / 255, blue: CGFloat(p.b) / 255, alpha: 1)
    }

    /// Perceived lightness in 0...255 levels.
    var level: Int { Int((0.3 * Double(r) + 0.59 * Double(g) + 0.11 * Double(b)).rounded()) }

    var chroma: Int { max(r, g, b) - min(r, g, b) }
    var luminance: Double { LumenColor(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255).relativeLuminance }
    var description: String { "rgb(\(r),\(g),\(b)) L=\(String(format: "%.4f", luminance)) chroma=\(chroma)" }
    func distance(_ other: Pixel) -> Int { max(abs(r - other.r), abs(g - other.g), abs(b - other.b)) }
}

@Observable @MainActor final class ToggleProbe {
    var active = true
    var disabled = false
    @ObservationIgnored var count = -1
    var bump = 0
}

/// An off and an on toolbar icon, dimmed as Lumen's own toggles are (`lumens`) or by an app's
/// `.lumenToolbarDimming()`.
struct TwoToggles: View {
    let probe: ToggleProbe
    var nested = false
    var dims = true
    /// Whether the toolbar's ground is drawn in the same graph.
    var grounded = true
    var lumens = true

    var body: some View {
        HStack(spacing: 8) {
            icon(selected: false)
            icon(selected: true)
            Stateful(probe: probe)
        }
        .modifier(Dimmed(enabled: dims, lumens: lumens))
        .modifier(Dimmed(enabled: nested, lumens: false))
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { Ground().opacity(grounded ? 1 : 0) }
        .environment(\.appearsActive, probe.active)
    }

    private struct Ground: View {
        @Environment(\.lumenPalette) private var palette
        var body: some View { palette[.toolbarBackground] }
    }

    private func icon(selected: Bool) -> some View {
        LumenToolbarIcon(isSelected: selected, side: 28) {
            Image(systemName: "circle.fill").font(.system(size: 8))
        }
    }

    private struct Dimmed: ViewModifier {
        let enabled: Bool
        let lumens: Bool
        func body(content: Content) -> some View {
            if enabled { content.modifier(LumenToolbarDimming(iconsDrawInactive: lumens)) } else { content }
        }
    }

    /// App state inside the dimmed content; a flip must not reset it.
    private struct Stateful: View {
        let probe: ToggleProbe
        @State private var count = 0

        var body: some View {
            Color.clear.frame(width: 4, height: 4)
                .onChange(of: probe.bump) { count += 1 }
                .onChange(of: probe.active) { probe.count = count }
        }
    }

    static let size = CGSize(width: 96, height: 44)
    /// A face point clear of the glyph, rim and upper sheen: left of the glyph, just below center.
    static let offFace = CGPoint(x: 8 + 14 - 10, y: 8 + 14 + 2)
    static let onFace = CGPoint(x: 8 + 28 + 8 + 14 - 10, y: 8 + 14 + 2)
}

@MainActor final class LumenInactiveToggleTests: XCTestCase {
    private func faces(_ pixels: OffscreenPixels) throws -> (off: Pixel, on: Pixel) {
        let rep = try pixels.bitmap()
        return (Pixel(rep, x: TwoToggles.offFace.x, y: TwoToggles.offFace.y), Pixel(rep, x: TwoToggles.onFace.x, y: TwoToggles.onFace.y))
    }

    func testRendererAppliesSaturation() throws {
        let pixels = OffscreenPixels(Color(.sRGB, red: 1, green: 0, blue: 0).saturation(0), size: CGSize(width: 12, height: 12), dark: false)
        let seen = Pixel(try pixels.bitmap(), x: 6, y: 6)
        XCTAssertLessThan(seen.chroma, 6, "the offscreen capture must apply .saturation: \(seen)")
    }

    /// On must never be only a darker grey of off, in either window state, flipping in one host.
    func testOnAndOffStayDistinctAcrossAnActiveStateFlip() throws {
        for dark in [false, true] {
            let probe = ToggleProbe()
            let pixels = OffscreenPixels(TwoToggles(probe: probe), size: TwoToggles.size, dark: dark)
            let active = try faces(pixels)
            probe.bump += 1
            _ = try pixels.bitmap()
            probe.active = false
            let inactive = try faces(pixels)
            probe.active = true
            let again = try faces(pixels)
            let scheme = dark ? "dark" : "light"
            print("FACE \(scheme) active off \(active.off) on \(active.on)")
            print("FACE \(scheme) inactive off \(inactive.off) on \(inactive.on)")
            XCTAssertGreaterThanOrEqual(active.on.chroma, 20, "\(scheme) active on face carries the accent: \(active.on)")
            XCTAssertLessThan(inactive.off.chroma, 6, "\(scheme) inactive off face is grey: \(inactive.off)")
            XCTAssertTrue(inactive.on.chroma >= 12 || inactive.on.luminance > inactive.off.luminance,
                          "\(scheme) inactive on \(inactive.on) is only a darker grey than off \(inactive.off)")
            XCTAssertLessThanOrEqual(again.on.distance(active.on), 4, "\(scheme) back to active: \(again.on) was \(active.on)")
            XCTAssertEqual(probe.count, 1, "app state survives the flip")
        }
    }

    /// An app's dimming around another, or around Lumen's own, dims once and is the app's look.
    func testNestedDimmingDoesNotCompound() throws {
        for dark in [false, true] {
            var seen: [(off: Pixel, on: Pixel)] = []
            for (nested, lumens) in [(false, false), (true, false), (true, true)] {
                let probe = ToggleProbe()
                probe.active = false
                let pixels = OffscreenPixels(TwoToggles(probe: probe, nested: nested, lumens: lumens), size: TwoToggles.size, dark: dark)
                seen.append(try faces(pixels))
            }
            for other in seen.dropFirst() {
                XCTAssertLessThanOrEqual(other.on.distance(seen[0].on), 1, "on once \(seen[0].on) twice \(other.on)")
                XCTAssertLessThanOrEqual(other.off.distance(seen[0].off), 1, "off once \(seen[0].off) twice \(other.off)")
            }
        }
    }

    /// A toolbar usually draws its ground outside the dimmed group; the mark must look the same there
    /// as with the ground beneath it in one graph.
    func testTheMarkDoesNotDependOnAGroundInTheSameGraph() throws {
        for dark in [false, true] {
            let probe = ToggleProbe()
            probe.active = false
            let grounded = OffscreenPixels(TwoToggles(probe: probe), size: TwoToggles.size, dark: dark)
            let whole = try grounded.bitmap()
            let ground = try XCTUnwrap(Pixel.color(whole, x: 2, y: 2))
            let bare = try OffscreenPixels(TwoToggles(probe: probe, grounded: false), size: TwoToggles.size, dark: dark)
                .bitmap(over: ground)
            for point in [TwoToggles.offFace, TwoToggles.onFace] {
                let a = Pixel(whole, x: point.x, y: point.y), b = Pixel(bare, x: point.x, y: point.y)
                XCTAssertLessThanOrEqual(a.distance(b), 2, "\(dark ? "dark" : "light") grounded \(a) bare \(b)")
            }
        }
    }

    /// An active window draws what it draws with no dimming at all, under either dimming. The renderer
    /// rounds in more than one way (see `assertSamePicture`), here by 2 levels on up to 352 bytes. The
    /// smallest real change tried, a saturation of 0.97, moves more than 2,000.
    func testActiveDrawingIsUntouched() throws {
        for lumens in [true, false] {
            for dark in [false, true] {
                let dimmed = try OffscreenPixels(TwoToggles(probe: ToggleProbe(), lumens: lumens), size: TwoToggles.size, dark: dark).bitmap()
                let plain = try OffscreenPixels(TwoToggles(probe: ToggleProbe(), dims: false), size: TwoToggles.size, dark: dark).bitmap()
                let a = Data(bytes: try XCTUnwrap(dimmed.bitmapData), count: dimmed.bytesPerRow * dimmed.pixelsHigh)
                let b = Data(bytes: try XCTUnwrap(plain.bitmapData), count: plain.bytesPerRow * plain.pixelsHigh)
                let largest = zip(a, b).map { abs(Int($0) - Int($1)) }.max() ?? 0
                let changed = zip(a, b).filter { $0 != $1 }.count
                let what = "lumens \(lumens) \(dark ? "dark" : "light")"
                XCTAssertEqual(a.count, b.count)
                XCTAssertLessThanOrEqual(largest, 4, what)
                XCTAssertLessThanOrEqual(changed, 1000, "\(what): \(changed) of \(a.count) bytes")
            }
        }
    }
}
