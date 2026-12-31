import XCTest
@testable import LumenTokens

/// The two document-tab colors Lumen stopped drawing when tabs took macOS's shape. An app that reads one
/// and a theme that sets one work as before; nothing offers them to anyone new.
final class LumenRetiredTokenTests: XCTestCase {
    private let registry = LumenRegistry(packs: [.core, .code, .chart])
    private let fill: LumenToken = "tab.activeFill", bar: LumenToken = "tab.accentBar"

    func testRetiredTokensAnswerAsBefore() throws {
        XCTAssertEqual(registry.retiredTokens, [fill, bar])
        let standard = try XCTUnwrap(registry.theme(id: LumenThemes.standardID))
        let ultraviolet = try XCTUnwrap(registry.theme(id: LumenThemes.ultravioletID))
        XCTAssertEqual(ultraviolet.color(fill, for: .dark, in: registry), "#18111F")
        for appearance in [LumenAppearance.light, .dark] {
            XCTAssertEqual(standard.color(fill, for: appearance, in: registry), standard.color(.bgCanvas, for: appearance, in: registry))
            XCTAssertEqual(standard.color(bar, for: appearance, in: registry), standard.color(.accent, for: appearance, in: registry))
            XCTAssertEqual(standard.color(bar, for: appearance, in: registry, systemAccent: "#FF9F0A"), "#FF9F0A",
                           "macOS's accent as it is: the bar never had to read as text")
        }
        XCTAssertTrue(registry.systemAccentTokens.contains(bar))
        XCTAssertTrue(try LumenCSS.export(ultraviolet, in: registry).contains("--lumen-tab-activeFill: #18111F;"))
    }

    /// An app's own pack may build on a retired token: fall back to it, move it, or rename an old key to it.
    func testAnAppsPackMayStillNameARetiredToken() throws {
        let editor = LumenSurface("editor")
        let app = LumenPack(id: "app", tokens: [LumenTokenSpec("app.tab", group: "App", fallback: .token(bar))], surfaces: [editor],
                            surfaceOverrides: [fill: editor], renamedKeys: ["tabs.selected": fill])
        let registry = LumenRegistry(packs: [.core, app])
        let standard = try XCTUnwrap(registry.theme(id: LumenThemes.standardID))
        XCTAssertEqual(standard.color("app.tab", for: .light, in: registry), standard.color(.accent, for: .light, in: registry))
        XCTAssertTrue(registry.systemAccentTokens.contains("app.tab"))
        XCTAssertEqual(registry.surface(of: fill), editor)
    }

    func testNothingOffersARetiredToken() throws {
        let schema = try JSONSerialization.jsonObject(with: Data(LumenExport.themeSchemaJSON(registry).utf8)) as? [String: Any]
        let palette = (schema?["$defs"] as? [String: Any])?["palette"] as? [String: Any]
        let properties = try XCTUnwrap(palette?["properties"] as? [String: [String: Any]])
        let seeded = try LumenTheme.seeded(in: registry)
        for token in registry.retiredTokens {
            XCTAssertFalse(registry.tokens.contains(token))
            XCTAssertFalse(registry.groups.contains { $0.tokens.contains(token) })
            XCTAssertFalse(LumenExport.tokenReferenceMarkdown(registry).contains(token.rawValue))
            XCTAssertNotEqual(LumenValidator.suggestion(for: String(token.rawValue.dropLast()), in: registry), token)
            XCTAssertFalse(LumenToken.allNames(in: seeded).contains(token.rawValue))
            XCTAssertEqual(properties[token.rawValue]?["deprecated"] as? Bool, true, "An editor strikes it through")
            XCTAssertEqual(properties[token.rawValue]?["description"] as? String, "Retired; Lumen doesn't draw it.")
        }
    }

    func testAThemeThatSetsARetiredTokenStaysQuiet() throws {
        var theme = try XCTUnwrap(registry.theme(id: LumenThemes.standardID))
        let before = LumenValidator.issues(for: theme, in: registry)
        // The canvas's text would not read on this, which stopped mattering when tabs stopped drawing it.
        theme.light?[fill] = "#101010"
        theme.light?[bar] = "#FF00FF"
        XCTAssertEqual(LumenValidator.issues(for: theme, in: registry), before)
    }

    /// Design-tool files exported before the tokens were retired still name them.
    func testADesignToolFileThatNamesARetiredTokenImports() throws {
        let theme = try XCTUnwrap(registry.theme(id: LumenThemes.standardID))
        var document = try LumenDTCG.object(LumenDTCG.export(theme, in: registry))
        let path = ["light", LumenDTCG.escaped("Window Chrome"), LumenDTCG.escaped(fill.rawValue)]
        LumenDTCG.set(["$type": "color", "$value": LumenDTCG.colorValue("#E0E0F0", space: .sRGB)], at: path, in: &document)
        let result = try LumenDTCG.importTheme(LumenDTCG.json(document), in: registry)
        XCTAssertEqual(result.issues.map(\.message), [])
        XCTAssertEqual(result.theme.light?[fill], "#E0E0F0")
    }

    /// What marks the selected document tab: a raised plate, or its edge. The check this replaces
    /// measured the color nothing drew.
    func testTheSelectedDocumentTabMustShow() throws {
        func issues(plate: LumenColor, edge: LumenColor) throws -> (LumenTheme, [LumenIssue]) {
            var theme = try XCTUnwrap(registry.theme(id: LumenThemes.standardID))
            theme.light?[.bgWindow] = "#F2F2F5"
            theme.light?[.bgElevated] = plate
            theme.light?[.borderDefault] = edge
            return (theme, LumenValidator.issues(for: theme, in: registry).filter { $0.message.contains("selected tab") })
        }
        XCTAssertEqual(try issues(plate: "#FFFFFF", edge: "#F2F2F5").1, [], "the plate marks it")
        XCTAssertEqual(try issues(plate: "#F2F2F5", edge: "#C8C8D0").1, [], "the edge marks it")
        let (theme, found) = try issues(plate: "#F2F2F5", edge: "#F1F1F4")
        XCTAssertEqual(found.map(\.severity), [.warning])
        let fixed = try LumenValidator.fix(try XCTUnwrap(found.first), in: theme, registry: registry)
        XCTAssertFalse(LumenValidator.issues(for: fixed, in: registry).contains { $0.message.contains("selected tab") })
    }
}

/// Settings that change nothing say so.
final class LumenThemeCoverageTests: XCTestCase {
    /// Every role of Lumen's own packs is drawn by a component, or its summary (in the token reference
    /// and in a code editor's completion) says that none does. A drawn role also draws what it falls back
    /// to and, on a card, its raised twin.
    func testEveryRoleIsDrawnOrSaysItIsNot() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func swift(_ folder: String, except skipped: [String] = []) throws -> String {
            let paths = try XCTUnwrap(FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil))
            return try paths.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" && !skipped.contains($0.lastPathComponent) }
                .map { try String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n")
        }
        // The gallery's miniatures and the editor show a role; they don't use it for what it means.
        let components = try swift("Sources/LumenUI", except: ["LumenThemeGallery.swift", "LumenThemeEditor.swift"])
        let declarations = try swift("Sources/LumenTokens")
        var names: [String: String] = [:]
        for match in declarations.matches(of: /static let `?(\w+)`?: LumenToken = "([^"]+)"/) { names[String(match.2)] = String(match.1) }
        let series = Set(LumenToken.Chart.series.map(\.rawValue)), registry = LumenRegistry(packs: [.core, .code, .chart])
        // `.accent` and not `.accentSoft`; the code and chart roles by their full names, `Code.keyword`.
        let named = try registry.specs.map(\.token).filter { token in
            let key = token.rawValue, name = try XCTUnwrap(series.contains(key) ? "series" : names[key], key)
            let owner = key.hasPrefix("chart.") ? "Chart" : ["syntax.", "code.", "diff."].contains { key.hasPrefix($0) } ? "Code" : ""
            return try components.contains(Regex("\(owner)\\.\(name)(?!\\w)")) || components.contains("\"\(key)\"")
        }
        let twins = LumenTheme.raisedSubstitutions
        let drawn = Set(named).union(twins.filter { named.contains($0.key) }.map(\.value))
        var undrawn: Set<String> = []
        for spec in registry.specs {
            let key = spec.token.rawValue
            let isDrawn = drawn.contains(spec.token) || drawn.contains { registry.reaches([spec.token], from: $0) }
            if !isDrawn { undrawn.insert(key) }
            XCTAssertEqual(isDrawn, !spec.summary.contains("Lumen's components"), "\(key): \(isDrawn ? "drawn" : "not drawn"), “\(spec.summary)”")
        }
        XCTAssertTrue(undrawn.contains("accent.soft"), "the scan sees a role nothing draws")
        XCTAssertLessThan(undrawn.count, 20)
    }

    func testContrastColorsForALookTheThemeLacksAreReported() throws {
        let registry = LumenRegistry.core
        func messages(_ theme: LumenTheme) -> [String] {
            LumenValidator.issues(for: theme, in: registry).map(\.message).filter { $0.contains("has no effect") }
        }
        var midnight = try XCTUnwrap(registry.theme(id: LumenThemes.midnightID))
        XCTAssertEqual(messages(midnight), [])
        midnight.lightHighContrast = ["accent.default": "#4A2FD0"]
        XCTAssertEqual(messages(midnight), ["“lightHighContrast” has no effect: the theme has no “light” colors"])
        midnight.lightHighContrast = [:]
        XCTAssertEqual(messages(midnight), [], "an empty palette sets nothing")
        // A theme that still inherits may get the look from its parent.
        XCTAssertEqual(messages(LumenTheme(id: "user.a", name: "A", inherits: LumenThemes.standardID, light: nil, dark: nil,
                                           lightHighContrast: ["accent.default": "#4A2FD0"])), [])
    }
}

private extension LumenToken {
    /// Every key any of the theme's palettes sets.
    static func allNames(in theme: LumenTheme) -> Set<String> {
        Set([theme.light, theme.dark, theme.lightHighContrast, theme.darkHighContrast].flatMap { $0.map { Array($0.colors.keys) } ?? [] })
    }
}
