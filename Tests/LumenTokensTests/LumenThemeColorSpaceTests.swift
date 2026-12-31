import AppKit
import XCTest
@testable import LumenTokens

/// A theme's hex values are components in its color space, so the same digits are another color in
/// another space. Every color that crosses from one space to another is converted, macOS's accent
/// included, and every measurement says which space it is in.
final class LumenThemeColorSpaceTests: XCTestCase {
    private let registry = LumenRegistry(packs: [.core, .code, .chart])

    /// What macOS makes of `color`: the reference for every conversion here.
    private func byMacOS(_ color: LumenColor, from source: LumenColorSpace, to space: LumenColorSpace) throws -> LumenColor {
        let given = switch source {
        case .sRGB: NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
        case .displayP3: NSColor(displayP3Red: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
        }
        let converted = try XCTUnwrap(given.usingColorSpace(space == .sRGB ? .sRGB : .displayP3))
        return LumenColor(red: converted.redComponent, green: converted.greenComponent, blue: converted.blueComponent,
                          alpha: converted.alphaComponent)
    }

    private func assertEqual(_ a: LumenColor?, _ b: LumenColor?, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        guard let a, let b else { return XCTFail("\(message): a color is missing", file: file, line: line) }
        // A tenth of what a hex digit can show.
        for (x, y) in [(a.red, b.red), (a.green, b.green), (a.blue, b.blue), (a.alpha, b.alpha)] {
            XCTAssertEqual(x, y, accuracy: 0.0004, "\(message): \(a) is not \(b)", file: file, line: line)
        }
    }

    func testAColorKeepsItsLookInAnotherSpace() throws {
        let colors: [LumenColor] = ["#FF0000", "#00FF00", "#0000FF", "#FFFFFF", "#000000", "#808080", "#7A5CFF", "#0B8457", "#C41A1680"]
        for color in colors {
            for (source, space) in [(LumenColorSpace.sRGB, LumenColorSpace.displayP3), (.displayP3, .sRGB)] {
                assertEqual(color.converted(from: source, to: space), try byMacOS(color, from: source, to: space), "\(source) to \(space)")
            }
            XCTAssertEqual(color.converted(from: .sRGB, to: .sRGB), color)
            XCTAssertEqual(color.converted(from: .sRGB, to: .displayP3).converted(from: .displayP3, to: .sRGB).hexString, color.hexString)
        }
    }

    func testInheritedColorsAreConvertedToTheChildsSpace() throws {
        for (parentSpace, childSpace) in [(LumenColorSpace.sRGB, LumenColorSpace.displayP3), (.displayP3, .sRGB)] {
            let parent = LumenTheme(id: "parent", name: "Parent", colorSpace: parentSpace,
                                    light: ["accent.default": "#D0301F", "bg.canvas": "#FAF6F0", "app.unknown": "#00C060"],
                                    dark: ["accent.default": "#FF7A6B"],
                                    lightHighContrast: ["accent.default": "#8A0F05", "fg.link": "#0030C0"],
                                    darkHighContrast: ["accent.default": "#FFB0A5"])
            let child = LumenTheme(id: "child", name: "Child", colorSpace: childSpace, inherits: "parent", light: ["bg.canvas": "#FFF0E0"], dark: nil)
            let flat = try child.flattened { $0 == "parent" ? parent : nil }
            XCTAssertEqual(flat.colorSpace, childSpace)
            func inherited(_ color: LumenColor) throws -> LumenColor { try byMacOS(color, from: parentSpace, to: childSpace) }
            assertEqual(flat.light?[.accent], try inherited("#D0301F"), "light")
            assertEqual(flat.light?["app.unknown"], try inherited("#00C060"), "a color this app doesn't know")
            assertEqual(flat.dark?[.accent], try inherited("#FF7A6B"), "dark")
            assertEqual(flat.lightHighContrast?[.accent], try inherited("#8A0F05"), "light contrast")
            assertEqual(flat.lightHighContrast?[.fgLink], try inherited("#0030C0"), "light contrast")
            assertEqual(flat.darkHighContrast?[.accent], try inherited("#FFB0A5"), "dark contrast")
            // The child's own color is already in its space, under Increase Contrast too.
            XCTAssertEqual(flat.light?[.bgCanvas], "#FFF0E0")
            XCTAssertEqual(flat.lightHighContrast?[.bgCanvas], "#FFF0E0")
        }
    }

    func testEveryLevelOfAChainIsConvertedOnce() throws {
        let themes = [
            LumenTheme(id: "root", name: "Root", light: ["accent.default": "#D0301F"], dark: nil),
            LumenTheme(id: "wide", name: "Wide", colorSpace: .displayP3, inherits: "root", light: ["fg.link": "#1F6FEB"], dark: nil),
            // Declares nothing: its colors are in the space it inherits.
            LumenTheme(id: "quiet", name: "Quiet", inherits: "wide", light: ["bg.canvas": "#FFE8D0"], dark: nil),
            LumenTheme(id: "leaf", name: "Leaf", colorSpace: .sRGB, inherits: "quiet", light: ["bg.window": "#EEEEF2"], dark: nil),
        ]
        func flattened(_ id: String) throws -> LumenTheme {
            try XCTUnwrap(themes.first { $0.id == id }).flattened { parent in themes.first { $0.id == parent } }
        }
        let quiet = try flattened("quiet")
        XCTAssertEqual(quiet.colorSpace, .displayP3)
        XCTAssertEqual(quiet.light?[.bgCanvas], "#FFE8D0")
        assertEqual(quiet.light?[.accent], try byMacOS("#D0301F", from: .sRGB, to: .displayP3), "quiet")
        let leaf = try flattened("leaf")
        XCTAssertEqual(leaf.colorSpace, .sRGB)
        XCTAssertEqual(leaf.light?[.accent]?.hexString, "#D0301F", "there and back")
        assertEqual(leaf.light?[.fgLink], try byMacOS("#1F6FEB", from: .displayP3, to: .sRGB), "leaf")
        assertEqual(leaf.light?[.bgCanvas], try byMacOS("#FFE8D0", from: .displayP3, to: .sRGB), "leaf")
        XCTAssertEqual(leaf.light?[.bgWindow], "#EEEEF2")
    }

    /// A partial theme without a parent takes what it lacks from the default theme, whose colors are sRGB.
    func testAColorBorrowedFromTheDefaultThemeKeepsItsLook() throws {
        let theme = LumenTheme(id: "user.wide", name: "Wide", colorSpace: .displayP3, light: ["bg.canvas": "#FFFFFF"], dark: ["bg.canvas": "#101014"])
        let standard = try XCTUnwrap(registry.theme(id: LumenThemes.standardID))
        for appearance in [LumenAppearance.light, .dark] {
            for token in [LumenToken.accent, .statusDanger, .hueGreen, .activityBackground, LumenToken.Code.keyword] {
                assertEqual(theme.color(token, for: appearance, in: registry),
                            try byMacOS(standard.color(token, for: appearance, in: registry), from: .sRGB, to: .displayP3), "\(appearance) \(token)")
            }
            assertEqual(theme.raisedColor(.bgHover, for: appearance, in: registry),
                        try byMacOS(standard.raisedColor(.bgHover, for: appearance, in: registry), from: .sRGB, to: .displayP3), "\(appearance) raised")
        }
    }

    /// macOS gives its accent in sRGB; a root tint is in sRGB too.
    func testTheSystemAccentKeepsItsLookInADisplayP3Theme() throws {
        let midnight = try XCTUnwrap(registry.theme(id: LumenThemes.midnightID))
        XCTAssertEqual(midnight.colorSpace, .displayP3)
        // Bright enough on Midnight's ground to need no lightening.
        let accent: LumenColor = "#FFC600"
        let expected = try byMacOS(accent, from: .sRGB, to: .displayP3)
        assertEqual(midnight.color(.accent, for: .dark, in: registry, systemAccent: accent), expected, "color")
        assertEqual(midnight.withSystemAccent(light: accent, dark: accent, in: registry).dark?[.accent], expected, "written out")
    }

    /// The same theme written in either space looks the same and passes or fails the same checks, with
    /// its own accent or macOS's.
    func testAThemeLooksAndMeasuresTheSameInEitherSpace() throws {
        for id in [LumenThemes.standardID, LumenThemes.ultravioletID, LumenThemes.contrastID] {
            let narrow = try XCTUnwrap(registry.theme(id: id))
            func converted(_ palette: LumenPalette?) -> LumenPalette? { palette?.converted(from: .sRGB, to: .displayP3) }
            var wide = LumenTheme(id: narrow.id, name: narrow.name, colorSpace: .displayP3, isHighContrast: narrow.isHighContrast,
                                  light: converted(narrow.light), dark: converted(narrow.dark),
                                  lightHighContrast: converted(narrow.lightHighContrast), darkHighContrast: converted(narrow.darkHighContrast))
            wide.metrics = narrow.metrics
            for appearance in LumenAppearance.all where narrow.supportedAppearances.contains(appearance.isDark) {
                for accent in [nil, "#0A84FF", "#FF3B30"] as [LumenColor?] {
                    for token in registry.tokens {
                        func color(_ theme: LumenTheme) -> LumenColor {
                            accent.map { theme.color(token, for: appearance, in: registry, systemAccent: $0) } ?? theme.color(token, for: appearance, in: registry)
                        }
                        let distance = color(wide).converted(from: .displayP3, to: .sRGB).perceptualDistance(to: color(narrow), in: .sRGB)
                        // Mixed in the theme's own space, half blue and half white is not quite the same color in both (0.017),
                        // and a deep red may take one step more to carry white text (0.021). A red taken over without
                        // converting it is 0.033 off.
                        XCTAssertLessThan(distance, 0.025, "\(id) \(appearance) \(token) accent \(accent.map(\.hexString) ?? "own")")
                    }
                }
            }
            XCTAssertEqual(LumenValidator.issues(for: wide, in: registry).map(\.message), LumenValidator.issues(for: narrow, in: registry).map(\.message))
        }
    }

    /// A measurement that names no space takes the components for sRGB: wrong in a Display P3 theme, and
    /// only there. So Lumen's code and its example name the space every time.
    func testEveryMeasurementNamesItsSpace() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let measurement = /\.(?:contrastRatio|perceptualDistance|relativeLuminance|oklab)(?!\w)/
        var files = 0, unnamed: [String] = []
        for folder in ["Sources", "Examples"] {
            let paths = try XCTUnwrap(FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil))
            for case let file as URL in paths where file.pathExtension == "swift" {
                files += 1
                let text = try String(contentsOf: file, encoding: .utf8)
                for match in text.matches(of: measurement) {
                    let line = text[text.lineRange(for: match.range)].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !line.hasPrefix("//"), !Self.namesSpace(text[match.range.upperBound...]) { unnamed.append("\(file.lastPathComponent): \(line)") }
                }
            }
        }
        XCTAssertGreaterThan(files, 100)
        XCTAssertEqual(unnamed, [])
        // The scan itself: an `in:` inside another call's parentheses isn't this call's.
        XCTAssertTrue(Self.namesSpace("(against: ground, in: space) >= 3"))
        XCTAssertTrue(Self.namesSpace("(in: space)"))
        XCTAssertFalse(Self.namesSpace("(to: theme.color($0, for: appearance, in: registry)) < 0.09"))
        XCTAssertFalse(Self.namesSpace(" < other.relativeLuminance(in: space)"))
    }

    /// Whether a call's own arguments, which `rest` starts with, include `in:`.
    private static func namesSpace(_ rest: Substring) -> Bool {
        guard rest.first == "(" else { return false }
        var depth = 0, own = ""
        for character in rest {
            if "([{".contains(character) { depth += 1; if depth == 1 { continue } }
            if ")]}".contains(character) { depth -= 1; if depth == 0 { break } }
            if depth == 1 { own.append(character) }
        }
        return own.split(separator: ",").contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("in:") }
    }
}
