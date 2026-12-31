import LumenTokens
import XCTest
@testable import LumenUI

/// Files of design tokens (DTCG) in the theme gallery.
@MainActor final class LumenTokenFileImportTests: XCTestCase {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "lumen-tokens-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func file(_ text: String, _ name: String) throws -> URL {
        let url = try folder().appending(path: name)
        try Data(text.utf8).write(to: url)
        return url
    }

    func testAnExportedThemeComesBack() throws {
        let store = TestPack.store(folder: try folder())
        let midnight = try XCTUnwrap(store.registry.theme(id: LumenThemes.midnightID))
        let url = try folder().appending(path: "lumen.midnight.tokens.json")
        try LumenDTCG.export(midnight, in: store.registry).write(to: url)
        let (theme, unused) = try store.importThemeFile(from: url)
        XCTAssertEqual(theme.id, "user.midnight")
        XCTAssertEqual(store.theme().id, theme.id)
        XCTAssertEqual(store.theme().color(.bgCanvas, for: .dark, in: store.registry), midnight.color(.bgCanvas, for: .dark, in: store.registry))
        XCTAssertEqual(unused, [])
    }

    func testAnotherToolsFileTakesItsNameAndTheRestOfItsColorsFromTheFirstTheme() throws {
        let store = TestPack.store(folder: try folder())
        let spec = try XCTUnwrap(store.registry.answeredSpecs.first { $0.token == .accent })
        let name = spec.token.rawValue.replacingOccurrences(of: ".", with: "%2E")
        let url = try file("""
            {"light": {"\(spec.group)": {"\(name)": {"$type": "color", "$value": {"colorSpace": "srgb", "components": [0.2, 0.4, 0.8]}}}},
             "brand": {"logo": {"$type": "color", "$value": {"colorSpace": "srgb", "components": [1, 0, 0]}}}}
            """, "Sea Side.tokens")
        let (theme, unused) = try store.importThemeFile(from: url)
        XCTAssertEqual(theme.name, "Sea Side")
        XCTAssertEqual(store.theme().id, theme.id)
        XCTAssertEqual(store.theme().color(.accent, for: .light, in: store.registry).hexString, "#3366CC")
        XCTAssertNotNil(store.theme().dark, "what the file leaves out is the first theme's")
        XCTAssertEqual(unused, ["brand.logo: unknown token path; ignored"])
    }

    func testAFileNameKeepsItsOwnDots() throws {
        let store = TestPack.store(folder: try folder())
        let spec = try XCTUnwrap(store.registry.answeredSpecs.first { $0.token == .accent })
        let name = spec.token.rawValue.replacingOccurrences(of: ".", with: "%2E")
        for (ending, expected) in [("json", "Sea Side 2.0"), ("tokens.json", "Sea Side 3.5"), ("tokens", "Sea Side 4.1")] {
            let url = try file(#"{"light": {"\#(spec.group)": {"\#(name)": {"$type": "color", "$value": {"colorSpace": "srgb", "components": [0.2, 0.4, 0.8]}}}}}"#,
                               "\(expected).\(ending)")
            XCTAssertEqual(try store.importTheme(from: url).name, expected)
        }
    }

    func testAFileWithoutAKnownTokenIsRefusedAndWritesNothing() throws {
        let themes = try folder()
        let store = TestPack.store(folder: themes)
        let url = try file(#"{"brand": {"logo": {"$type": "color", "$value": {"colorSpace": "srgb", "components": [1, 0, 0]}}}}"#, "Brand.tokens.json")
        XCTAssertThrowsError(try store.importTheme(from: url)) { error in
            XCTAssertEqual(error as? LumenThemeImportError, .unreadable("none of its tokens has a name this app knows"))
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: themes.path(percentEncoded: false)), [])
    }

    func testAThemeFileIsNotTakenForTokens() {
        XCTAssertFalse(LumenDTCG.holdsTokens(Data(##"{"id": "a", "name": "A", "light": {"accent": "#112233"}}"##.utf8)))
        XCTAssertFalse(LumenDTCG.holdsTokens(Data("[]".utf8)))
        XCTAssertTrue(LumenDTCG.holdsTokens(Data(#"{"a": {"b": {"$value": 1}}}"#.utf8)))
    }
}
