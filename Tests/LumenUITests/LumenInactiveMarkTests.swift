import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// The inactive-window mark of a selected toolbar icon appears only where the icon itself has
/// drawn, in proportion to that coverage, and never adds opacity. Two dimmings lead there: Lumen's
/// own toggles, whose icons draw themselves, and an app's `.lumenToolbarDimming()`, a filter.
@MainActor final class LumenInactiveMarkTests: XCTestCase {
    struct Case {
        var name: String
        var appearance = "RegularAutomatic"
        var fade = 1.0
        var disabled = false
        var increasedContrast = false
        var accent: LumenColor?
        /// The row shows only this much of the icon.
        var clipWidth: CGFloat?
    }

    static let cases: [Case] = [
        Case(name: "regular"),
        Case(name: "clear", appearance: "ClearAutomatic"),
        Case(name: "tinted", appearance: "TintedAutomatic"),
        Case(name: "hidden", fade: 0),
        Case(name: "half", fade: 0.5),
        Case(name: "clipped", clipWidth: 14),
        Case(name: "increased contrast", increasedContrast: true),
        Case(name: "disabled", disabled: true),
        Case(name: "graphite", accent: "#8C8C8C"),
        Case(name: "near grey", accent: "#85858F"),
        Case(name: "graphite clear", appearance: "ClearAutomatic", accent: "#8C8C8C"),
    ]

    static let size = CGSize(width: 44, height: 44)
    /// Left of the glyph, on the face.
    static let face = CGPoint(x: 12, y: 24)

    /// One selected icon on no ground. `marked` uses the public dimming; otherwise the same grey
    /// filter and fade are applied bare, which is the icon without its mark.
    enum Path: CaseIterable { case lumen, app }

    private struct Subject: View {
        let item: Case
        let active: Bool
        let marked: Bool
        var path = Path.lumen
        var selected = true

        var body: some View {
            let icon = LumenToolbarIcon(isSelected: selected, side: 28) {
                Image(systemName: "circle.fill").font(.system(size: 8))
            }
            .disabled(item.disabled)
            .opacity(item.fade)
            .frame(width: item.clipWidth ?? 28, height: 28, alignment: .leading)
            .modifier(Clip(enabled: item.clipWidth != nil))
            .frame(width: 28, alignment: .leading)
            Group {
                if marked && path == .lumen {
                    icon.modifier(LumenToolbarDimming(iconsDrawInactive: true))
                } else if marked {
                    icon.lumenToolbarDimming()
                } else {
                    icon.saturation(active ? 1 : 0).opacity(active ? 1 : LumenToolbarDimming.inactiveOpacity)
                }
            }
            .padding(8)
            .environment(\.appearsActive, active)
            .environment(\._colorSchemeContrast, item.increasedContrast ? .increased : .standard)
        }

        private struct Clip: ViewModifier {
            let enabled: Bool
            func body(content: Content) -> some View {
                if enabled { content.clipped() } else { content }
            }
        }
    }

    private func render(_ item: Case, dark: Bool, active: Bool, marked: Bool, path: Path = .lumen, selected: Bool = true,
                        ground: CGColor? = nil) throws -> NSBitmapImageRep {
        let palette = TestPack.store().resolvedPalette(tint: item.accent)
        let view = Subject(item: item, active: active, marked: marked, path: path, selected: selected)
            .environment(\.lumenPalette, palette)
            .environment(\.lumenIconAppearance, LumenIconAppearance(item.appearance))
        return try OffscreenPixels(view, size: Self.size, dark: dark, iconAppearance: nil).bitmap(over: ground)
    }

    private func bytes(_ rep: NSBitmapImageRep) throws -> [UInt8] {
        [UInt8](Data(bytes: try XCTUnwrap(rep.bitmapData), count: rep.bytesPerRow * rep.pixelsHigh))
    }

    private func ground(_ dark: Bool) -> CGColor {
        dark ? CGColor(srgbRed: 0.11, green: 0.12, blue: 0.15, alpha: 1) : CGColor(srgbRed: 0.96, green: 0.96, blue: 0.97, alpha: 1)
    }

    private func isNearGrey(_ item: Case) -> Bool { item.name.hasPrefix("graphite") || item.name == "near grey" }

    /// The class guarantee: pixel by pixel, the mark never adds alpha, so it can't draw where the
    /// icon didn't, at any fade, clip or face translucency.
    func testTheMarkNeverAddsOpacity() throws {
        for item in Self.cases {
            for dark in [false, true] {
                let bare = try bytes(try render(item, dark: dark, active: false, marked: false))
                for path in Path.allCases {
                    let marked = try bytes(try render(item, dark: dark, active: false, marked: true, path: path))
                    var most = 0
                    for i in stride(from: 3, to: marked.count, by: 4) { most = max(most, Int(marked[i]) - Int(bare[i])) }
                    XCTAssertLessThanOrEqual(most, 1, "\(path) \(item.name) \(dark ? "dark" : "light"): the mark adds up to \(most) levels of alpha")
                }
            }
        }
    }

    /// Over the bar: the marked face stays as light as the unmarked one and weaker than the active one.
    func testTheMarkedFaceKeepsItsLightnessAndStaysMuted() throws {
        for item in Self.cases where item.fade > 0 && !isNearGrey(item) {
            for dark in [false, true] {
                let ground = ground(dark)
                let marked = Pixel(try render(item, dark: dark, active: false, marked: true, ground: ground), x: Self.face.x, y: Self.face.y)
                let bare = Pixel(try render(item, dark: dark, active: false, marked: false, ground: ground), x: Self.face.x, y: Self.face.y)
                let active = Pixel(try render(item, dark: dark, active: true, marked: true, ground: ground), x: Self.face.x, y: Self.face.y)
                let what = "\(item.name) \(dark ? "dark" : "light"): marked \(marked) bare \(bare) active \(active)"
                print("MARK \(what)")
                XCTAssertLessThanOrEqual(abs(marked.level - bare.level), 6, "lightness. \(what)")
                XCTAssertLessThanOrEqual(marked.chroma, max(bare.chroma + 2, active.chroma), "muted. \(what)")
                if item.name == "clear" { XCTAssertLessThan(marked.chroma, active.chroma, "weaker than active. \(what)") }
            }
        }
    }

    /// Where hue can't mark it (a near-grey accent, or a grey filter above) on reads lighter than off.
    func testOnNeverReadsDarkerThanOff() throws {
        for item in Self.cases where item.fade == 1 && !item.disabled {
            for dark in [false, true] {
                for path in Path.allCases where path == .app || isNearGrey(item) {
                    let ground = ground(dark)
                    let on = Pixel(try render(item, dark: dark, active: false, marked: true, path: path, ground: ground), x: Self.face.x, y: Self.face.y)
                    let off = Pixel(try render(item, dark: dark, active: false, marked: true, path: path, selected: false, ground: ground),
                                    x: Self.face.x, y: Self.face.y)
                    let what = "\(path) \(item.name) \(dark ? "dark" : "light"): on \(on) off \(off)"
                    print("ONOFF \(what)")
                    XCTAssertGreaterThan(on.level, off.level, what)
                }
            }
        }
    }

    /// Off icons and disabled ones look as they did under the grey filter.
    func testOffAndDisabledIconsMatchTheGreyFilter() throws {
        for item in Self.cases where !isNearGrey(item) {
            for dark in [false, true] {
                for selected in [false, true] where !selected || item.disabled {
                    let drawn = try bytes(try render(item, dark: dark, active: false, marked: true, selected: selected, ground: ground(dark)))
                    let bare = try bytes(try render(item, dark: dark, active: false, marked: false, selected: selected, ground: ground(dark)))
                    let largest = zip(drawn, bare).map { abs(Int($0) - Int($1)) }.max() ?? 0
                    XCTAssertLessThanOrEqual(largest, 1, "\(item.name) \(dark ? "dark" : "light") selected \(selected)")
                }
            }
        }
    }

    /// Lumen's never-selected icon controls grey their own icons; colored glyphs end up as they did
    /// under the grey filter, which an app's `.lumenToolbarDimming()` around them still applies.
    func testColoredControlsMatchTheGreyFilter() throws {
        let cluster = LumenTaskCluster([LumenTaskAction("Build", systemImage: "hammer", role: .normal) {},
                                        LumenTaskAction("Run", systemImage: "play.fill", role: .start) {},
                                        LumenTaskAction("Stop", systemImage: "stop.fill", role: .stop) {}],
                                       activity: .idle())
        for dark in [false, true] {
            let size = CGSize(width: 150, height: 44)
            let own = try bytes(try OffscreenPixels(cluster.environment(\.appearsActive, false), size: size, dark: dark).bitmap(over: ground(dark)))
            let filtered = try bytes(try OffscreenPixels(cluster.lumenToolbarDimming().environment(\.appearsActive, false),
                                                        size: size, dark: dark).bitmap(over: ground(dark)))
            let largest = zip(own, filtered).map { abs(Int($0) - Int($1)) }.max() ?? 0
            print("CLUSTER \(dark ? "dark" : "light") largest difference \(largest)")
            XCTAssertLessThanOrEqual(largest, 2, dark ? "dark" : "light")
        }
    }

    /// The intended look: face and glyph of an inactive, selected panel toggle.
    func testInactiveToggleKeepsTheIntendedColors() throws {
        for (dark, face, glyph) in [(false, (229, 227, 248), (127, 124, 146)), (true, (63, 62, 86), (136, 135, 157))] {
            let rep = try OffscreenPixels(ToggleBar(), size: CGSize(width: 150, height: 44), dark: dark).bitmap()
            for (name, seen, want) in [("face", Pixel(rep, x: 65, y: 24), face), ("glyph", Pixel(rep, x: 75, y: 25), glyph)] {
                print("INACTIVE \(dark ? "dark" : "light") \(name): \(seen) want \(want)")
                XCTAssertLessThanOrEqual(max(abs(seen.r - want.0), abs(seen.g - want.1), abs(seen.b - want.2)), 3,
                                         "\(dark ? "dark" : "light") \(name): \(seen) want \(want)")
            }
        }
    }

    /// In the front window the icon of a toggle that is on stands out from its face, in every theme, light and dark,
    /// and in each look that the system gives icons.
    func testAnActiveToggleStandsOutFromItsFace() throws {
        for theme in LumenRegistry.core.galleryThemes {
            let store = TestPack.store(registry: .core)
            store.select(theme.id)
            for dark in [false, true] {
                for look in ["RegularAutomatic", "ClearAutomatic", "TintedAutomatic"] {
                    let bar = LumenPanelToggles(leading: .constant(false), bottom: .constant(true), trailing: .constant(false))
                        .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(LumenTitlebarBackground()).environment(\.appearsActive, true).lumenPaletteRoot(store: store)
                    let rep = try OffscreenPixels(bar, size: CGSize(width: 150, height: 44), dark: dark, iconAppearance: LumenIconAppearance(look)).bitmap()
                    let face = Pixel(rep, x: 65, y: 24), glyph = Pixel(rep, x: 75, y: 25)
                    let ratio = (max(face.luminance, glyph.luminance) + 0.05) / (min(face.luminance, glyph.luminance) + 0.05)
                    let what = "\(theme.name) \(dark ? "dark" : "light") \(look): \(String(format: "%.2f", ratio)), face \(face), glyph \(glyph)"
                    print("ACTIVE \(what)")
                    XCTAssertGreaterThanOrEqual(ratio, 3, what)
                }
            }
        }
    }

    private struct ToggleBar: View {
        var body: some View {
            HStack { LumenPanelToggles(leading: .constant(false), bottom: .constant(true), trailing: .constant(false)) }
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(LumenTitlebarBackground())
                .environment(\.appearsActive, false)
        }
    }
}
