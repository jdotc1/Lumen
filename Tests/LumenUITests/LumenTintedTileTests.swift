import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// Accent-family tiles follow a root tint (`lumenRoot(tint:)`), as the palette's accent does.
@MainActor final class LumenTintedTileTests: XCTestCase {
    private let tint: LumenColor = "#C2185B"

    /// The tile's ground (light) or glyph (dark), beside a swatch of the palette's accent.
    private func sample(tint: LumenColor?, dark: Bool, hue: LumenToken = .accent) throws -> (tile: Pixel, accent: Pixel) {
        let view = HStack(spacing: 0) {
            LumenIconTile("square.fill", hue: hue, size: 56)
            AccentSwatch(token: hue)
        }
        .lumenRoot(tint: tint)
        let pixels = OffscreenPixels(view, size: CGSize(width: 112, height: 56), dark: dark)
        let rep = try pixels.bitmap()
        // Light: the ground above the symbol. Dark: the ground is neutral and the symbol carries the hue.
        return (Pixel(rep, x: 28, y: dark ? 28 : 5), Pixel(rep, x: 84, y: 28))
    }

    private struct AccentSwatch: View {
        let token: LumenToken
        @Environment(\.lumenPalette) private var palette
        var body: some View { palette[token].frame(width: 56, height: 56) }
    }

    func testAccentTileTakesTheRootTint() throws {
        for dark in [false, true] {
            let plain = try sample(tint: nil, dark: dark), tinted = try sample(tint: tint, dark: dark)
            XCTAssertGreaterThan(tinted.tile.distance(plain.tile), 30, "dark \(dark): tinted \(tinted.tile) plain \(plain.tile)")
            XCTAssertLessThanOrEqual(tinted.tile.distance(tinted.accent), 3,
                                     "dark \(dark): tile \(tinted.tile) palette accent \(tinted.accent)")
        }
    }

    func testHueTilesIgnoreTheRootTint() throws {
        for dark in [false, true] {
            let plain = try sample(tint: nil, dark: dark, hue: .hueTeal), tinted = try sample(tint: tint, dark: dark, hue: .hueTeal)
            XCTAssertLessThanOrEqual(tinted.tile.distance(plain.tile), 4, "dark \(dark): tinted \(tinted.tile) plain \(plain.tile)")
        }
    }

    private var appearances: [LumenAppearance] {
        [false, true].flatMap { dark in [false, true].map { LumenAppearance(isDark: dark, isHighContrast: $0) } }
    }

    func testWithoutATintEveryTokenResolvesAsTheStoreDoes() {
        let store = TestPack.store(registry: .core)
        for token in LumenRegistry.core.tokens {
            for appearance in appearances {
                XCTAssertEqual(LumenTileColors.base(token, for: appearance, store: store, rootTint: nil),
                               store.resolvedColor(token, for: appearance), "\(token)")
            }
        }
    }

    func testHueTokensAreOutsideTheAccentFamily() {
        let store = TestPack.store(registry: .core)
        XCTAssertEqual(store.systemAccentTokens.intersection(LumenToken.hues), [], "a hue token follows the accent")
        for hue in LumenToken.hues {
            for appearance in appearances {
                let plain = LumenTileColors(hue: hue, appearance: appearance, store: store)
                let tinted = LumenTileColors(hue: hue, appearance: appearance, store: store, rootTint: tint)
                XCTAssertEqual(tinted.baseValue, plain.baseValue, "\(hue) ground")
                XCTAssertEqual(tinted.glyphValue, plain.glyphValue, "\(hue) glyph")
            }
        }
    }

    func testSymbolKeepsItsContrastFloorUnderAnyTint() {
        let store = TestPack.store(registry: .core)
        let theme = store.theme(for: .window)
        for tint: LumenColor in [tint, "#FFFFFF", "#FFF6C2", "#000000", "#0A0A2A"] {
            for appearance in appearances {
                let colors = LumenTileColors(hue: .accent, appearance: appearance, store: store, rootTint: tint)
                let what = "\(tint.hexString) dark \(appearance.isDark) high \(appearance.isHighContrast): \(colors.glyphValue.hexString) on \(colors.baseValue.hexString)"
                XCTAssertGreaterThanOrEqual(colors.glyphValue.contrastRatio(against: colors.baseValue), 3, what)
                // The palette's accent is the one the tile starts from.
                let accent = theme.color(.accent, for: appearance, in: store.registry, systemAccent: tint)
                XCTAssertEqual(LumenTileColors.base(.accent, for: appearance, store: store, rootTint: tint), accent, what)
                let flat = LumenTileColors.flat(.accent, appearance: appearance, store: store, rootTint: tint)
                XCTAssertEqual(flat.ground, accent, what)
                XCTAssertGreaterThanOrEqual(flat.ink.contrastRatio(against: flat.ground), 3, what)
            }
        }
    }

    func testMenuImagesFollowTheRootTint() throws {
        let store = TestPack.store()
        func png(_ palette: LumenResolvedPalette?) throws -> Data {
            let image = if let palette {
                LumenIconTile.image("star.fill", hue: .accent, size: 16, colorScheme: .light, tintedBy: palette, store: store)
            } else {
                LumenIconTile.image("star.fill", hue: .accent, size: 16, colorScheme: .light)
            }
            return try XCTUnwrap(try XCTUnwrap(image).tiffRepresentation)
        }
        try assertSamePicture(png(store.resolvedPalette()), png(nil), "no tint draws what the public call draws")
        try assertOtherPicture(png(store.resolvedPalette(tint: tint)), png(nil), "a tint reaches the menu image")
    }
}
