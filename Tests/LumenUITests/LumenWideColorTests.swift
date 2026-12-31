import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// What LumenUI works out from a Display P3 theme's colors, it works out in Display P3. The same numbers
/// make a brighter red and a darker green there than in sRGB, enough to pass a check they fail.
@MainActor final class LumenWideColorTests: XCTestCase {
    private let reds = stride(from: 0x40, through: 0x70, by: 1).map { LumenColor(red: 1, green: Double($0) / 255, blue: Double($0) / 255) }
    private let greens = stride(from: 0x60, through: 0xA0, by: 1).map { LumenColor(red: 0, green: Double($0) / 255, blue: 0) }
    private let contrastDark = LumenAppearance(isDark: true, isHighContrast: true)

    /// A store whose `surface` draws a Display P3 theme with `colors` of its own.
    private func store(_ colors: LumenPalette, on surface: LumenSurface = .window, others: [LumenTheme] = []) -> LumenThemeStore {
        var wide = TestPack.registry.theme(id: LumenThemes.standardID)!
        wide.id = "user.wide"
        wide.colorSpace = .displayP3
        wide.light = wide.light?.merging(colors)
        wide.dark = wide.dark?.merging(colors)
        let store = TestPack.store(themes: TestPack.registry.galleryThemes + [wide] + others)
        store.select(wide.id, for: surface)
        return store
    }

    func testATilesSymbolReadsInADisplayP3Theme() {
        for red in reds {
            let store = store([.hueRed: red])
            let tile = LumenTileColors(hue: .hueRed, appearance: .light, store: store)
            XCTAssertGreaterThanOrEqual(tile.glyphValue.contrastRatio(against: tile.baseValue, in: .displayP3), 3, "white on \(red.hexString)")
        }
        for green in greens {
            let store = store([.hueGreen: green])
            for (appearance, minimum) in [(LumenAppearance.dark, 3), (contrastDark, LumenTileColors.highContrastGlyphRatio)] {
                let tile = LumenTileColors(hue: .hueGreen, appearance: appearance, store: store)
                XCTAssertGreaterThanOrEqual(tile.glyphValue.contrastRatio(against: tile.baseValue, in: .displayP3), minimum, "\(green.hexString) \(appearance)")
            }
        }
    }

    /// A letter drawn flat on a hue: white from 3:1, otherwise near-black.
    func testALetterOnAHuePicksItsInkInADisplayP3Theme() {
        for red in reds {
            let letter = LumenTileColors.flat(.hueRed, appearance: .light, store: store([.hueRed: red]))
            let isWhite = letter.ink == LumenColor(red: 1, green: 1, blue: 1)
            XCTAssertEqual(isWhite, red.contrastRatio(against: LumenColor(red: 1, green: 1, blue: 1), in: .displayP3) >= 3, red.hexString)
        }
    }

    func testAPillsTextReadsInADisplayP3Theme() {
        for red in reds {
            let store = store([.hueRed: red])
            let pill = LumenTileColors.pillText(.hueRed, fillAlpha: 0.14, over: .bgCanvas, appearance: .light, store: store)
            XCTAssertGreaterThanOrEqual(pill.ink.contrastRatio(against: pill.fill, in: .displayP3), LumenTileColors.textContrast, red.hexString)
            let strong = LumenRefPill.strengthened(pill.ink, on: pill.fill, isDark: false, in: .displayP3)
            XCTAssertGreaterThanOrEqual(strong.contrastRatio(against: pill.fill, in: .displayP3), LumenRefPill.highContrastText, red.hexString)
        }
    }

    /// The keyword is the editor's (Display P3) and the canvas under it the window's (sRGB).
    func testAPillOverAnotherSurfacesGroundIsMixedInOneSpace() throws {
        var window = try XCTUnwrap(TestPack.registry.theme(id: LumenThemes.standardID))
        window.id = "user.window"
        window.light?[.bgCanvas] = "#30E070"
        let store = store([TestPack.keyword: "#600040"], on: TestPack.editor, others: [window])
        store.select(window.id)
        let pill = LumenTileColors.pillText(TestPack.keyword, fillAlpha: 0.14, over: .bgCanvas, appearance: .light, store: store)
        let ground = LumenColor("#30E070").converted(from: .sRGB, to: .displayP3)
        XCTAssertEqual(pill.fill, LumenColor("#600040").composited(alpha: 0.14, over: ground))
        XCTAssertGreaterThan(ground.perceptualDistance(to: "#30E070", in: .displayP3), 0.03, "the two spaces tell them apart")
    }

    /// An app may still read a color Lumen stopped drawing.
    func testAPaletteAnswersARetiredToken() {
        let store = TestPack.store()
        let palette = store.resolvedPalette()
        XCTAssertEqual(palette["tab.activeFill"].resolve(in: EnvironmentValues()), palette[.bgCanvas].resolve(in: EnvironmentValues()))
        XCTAssertEqual(store.resolvedColor("tab.accentBar", for: .light), store.resolvedColor(.accent, for: .light))
        _ = store.color("tab.accentBar")
        XCTAssertEqual(store.unknownTokens, [])
    }
}
