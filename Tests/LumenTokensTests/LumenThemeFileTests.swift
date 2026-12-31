import Foundation
import XCTest
@testable import LumenTokens

/// What a theme file says and Lumen doesn't know: kept when the theme changes, and asked about when it looks misspelled.
final class LumenThemeFileTests: XCTestCase {
    private let registry = LumenRegistry.core

    private func json(_ data: Data) throws -> LumenJSON { try JSONDecoder().decode(LumenJSON.self, from: data) }

    /// `source`'s file after `change`, as JSON.
    private func changed(_ source: String, _ change: (inout LumenTheme) -> Void) throws -> LumenJSON {
        var theme = try LumenTheme.reading(Data(source.utf8))
        change(&theme)
        return try json(XCTUnwrap(theme.fileData(), "The file can take the change"))
    }

    // MARK: Changing a theme

    func testAnUnchangedThemeGivesItsFileBackByteForByte() throws {
        for source in [
            "{ \"name\" : \"A\",\n\t\"id\":\"user.a\", \"light\": {\"accent.default\":\"#aabbcc\"}, \"note\": {\"n\": 1.10}}",
            "{\"schemaVersion\":1,\"id\":\"user.a\",\"name\":\"A\",\"light\":{},\"metrics\":{\"typeScale\":1.0}}\n",
        ] {
            let data = Data(source.utf8)
            let theme = try LumenTheme.reading(data)
            // A version 1 file with metrics becomes version 2, which is a change.
            if theme.metrics == nil { XCTAssertEqual(try theme.fileData(), data) }
            else { XCTAssertEqual(try json(XCTUnwrap(theme.fileData()))["schemaVersion"], .integer(2)) }
        }
        XCTAssertNil(try LumenThemes.standard.fileData(), "A theme made in code has no file")
    }

    func testChangingAThemeKeepsEverythingElseInItsFile() throws {
        let source = ##"{"$schema":"./theme.schema.json","author":{"name":"A","tags":["x",null,true]},"id":"user.a","name":"A","light":{"accent.default":"#abcdef","fg.primary":"#111111"},"metrics":{"typeScale":1.1,"later":{"on":true}}}"##
        let file = try json(Data(source.utf8))
        let renamed = try changed(source) { $0.name = "B" }
        var expected = file
        expected["name"] = .string("B")
        expected["schemaVersion"] = .integer(2)
        XCTAssertEqual(renamed, expected, "Only the name changes, and the version that metrics need")

        let recolored = try changed(source) { $0.light?[.fgPrimary] = "#222222" }
        XCTAssertEqual(recolored["light"], .object(["accent.default": .string("#abcdef"), "fg.primary": .string("#222222")]),
                       "The other color keeps its spelling")
        XCTAssertEqual(recolored["$schema"], file["$schema"], "Code editors go on completing the file")
        XCTAssertEqual(recolored["author"], file["author"])

        // The components a color well gives aren't whole 1/255 steps.
        let picked = try changed(source) { $0.light?[.accent] = LumenColor(red: 0.1234, green: 0.5678, blue: 0.9012) }
        XCTAssertEqual(picked["author"], file["author"])
        XCTAssertEqual(picked["light"]?["accent.default"], .string("#1F91E6"))
    }

    func testTakingAMemberAwayLeavesTheUnknownOnesBesideIt() throws {
        let source = ##"{"id":"user.a","name":"A","light":{"accent.default":"#112233"},"metrics":{"typeScale":1.1,"later":3}}"##
        let withoutMetrics = try changed(source) { $0.metrics = nil }
        XCTAssertEqual(withoutMetrics["metrics"], .object(["later": .integer(3)]))
        let plain = try changed(source.replacingOccurrences(of: #","later":3"#, with: "")) { $0.metrics = nil }
        XCTAssertNil(plain["metrics"], "With nothing left in it, the member goes")
        let withoutLight = try changed(source) { $0.light = nil; $0.dark = [.accent: "#445566"] }
        XCTAssertNil(withoutLight["light"])
        XCTAssertEqual(withoutLight["dark"], .object(["accent.default": .string("#445566")]))
    }

    func testAFileEndsAsItDidAndReadsAsTheTheme() throws {
        for ending in ["", "\n"] {
            var theme = try LumenTheme.reading(Data((##"{"id":"user.a","name":"A","note":1,"light":{"accent.default":"#112233"}}"## + ending).utf8))
            theme.light?[.accent] = nil
            let data = try XCTUnwrap(theme.fileData())
            XCTAssertEqual(data.last == 0x0A, ending == "\n")
            let written = try LumenTheme.reading(data)
            XCTAssertEqual(written, theme)
            XCTAssertNotNil(written.light, "An empty palette still declares the light look")
        }
    }

    // MARK: Misspelled fields

    private func messages(_ source: String) throws -> [String] {
        let theme = try LumenTheme.reading(Data(source.utf8))
        return LumenValidator.issues(for: try theme.flattened { registry.theme(id: $0) }, in: registry).map(\.message)
    }

    func testAMisspelledSettingIsReportedWithTheFieldItMeant() throws {
        let found = try messages(##"{"$schema":"s","id":"user.a","name":"A","inherits":"lumen.standard","darkHighcontrast":{},"author":"me","metrics":{"typScale":1.2,"later":1,"depth":{"menu":{"opacity":{"ligt":0.1}},"glow":{"heros":{}}}}}"##)
        XCTAssertEqual(found.filter { $0.contains("theme field") }, [
            "“darkHighcontrast” is not a theme field; it is ignored; did you mean “darkHighContrast”?",
            "“metrics.depth.glow.heros” is not a theme field; it is ignored; did you mean “metrics.depth.glow.hero”?",
            "“metrics.depth.menu.opacity.ligt” is not a theme field; it is ignored; did you mean “metrics.depth.menu.opacity.light”?",
            "“metrics.later” is not a theme field; it is ignored",
            "“metrics.typScale” is not a theme field; it is ignored; did you mean “metrics.typeScale”?",
        ])
    }

    func testAFilesOwnEntriesAreForWhoeverChecksTheFile() throws {
        let source = Data(##"{"$schema":"s","id":"user.a","name":"A","inherits":"lumen.standard","author":"me","sumary":"x","metrics":{"later":1}}"##.utf8)
        let theme = try LumenTheme.reading(source)
        XCTAssertEqual(LumenValidator.unreportedFields(in: theme), ["author"], "“sumary” is reported as a misspelling, “metrics.later” as unknown")
    }

    func testAParentsMisspellingIsTheParentsToReport() throws {
        let parent = try LumenTheme.reading(Data(##"{"id":"user.p","name":"P","inherits":"lumen.standard","metrics":{"typScale":1.2}}"##.utf8))
        let child = try LumenTheme.reading(Data(##"{"id":"user.c","name":"C","inherits":"user.p"}"##.utf8))
        let flat = try child.flattened { $0 == "user.p" ? parent : registry.theme(id: $0) }
        XCTAssertFalse(LumenValidator.issues(for: flat, in: registry).contains { $0.message.contains("typScale") })
        XCTAssertNotEqual(child, try LumenTheme.reading(Data(##"{"id":"user.c","name":"C","inherits":"user.p","metrics":{"typScale":1.2}}"##.utf8)))
    }

    /// The checker and the published schema have to agree on what a theme file may say.
    func testEveryFieldOfThePublishedSchemaIsKnown() throws {
        let schema = try json(Data(LumenExport.themeSchemaJSON(registry).utf8))
        func fields(_ schema: LumenJSON?, _ root: LumenJSON) -> LumenJSON {
            var schema = schema
            if case .string(let reference)? = schema?["$ref"] { schema = root["$defs"]?[String(reference.split(separator: "/").last!)] }
            // A palette's members are colors, for the registry to know.
            guard let properties = schema?["properties"]?.members, schema?["additionalProperties"] == .bool(false) || schema?["$defs"] != nil else { return .null }
            return .object(properties.mapValues { fields($0, root) })
        }
        var known = LumenTheme.fields
        known["$schema"] = nil
        XCTAssertEqual(known.paths(missingFrom: fields(schema, schema)), [], "A field the schema doesn't publish")
        XCTAssertEqual(fields(schema, schema).paths(missingFrom: known), [], "A field the checker would call unknown")
        XCTAssertNotNil(known["metrics"]?["depth"]?["glow"]?["selection"]?["radius"])
    }
}
