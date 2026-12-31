import Foundation
import XCTest

/// Every public Lumen view is exercised somewhere a person or a test looks at it: a Catalog page (so
/// it's seen, and the Catalog rule tests check its labels, tiles and containers) or a golden image.
/// Exercised means built in code there (`Name(`, `Name {`, `Name.factory(`), not named in a comment
/// or a string.
/// Views missing from both today are allow-listed; a new public view must show up in one of them.
final class LumenPublicViewCoverageTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Public views not directly instantiated in the Catalog or golden tests.
    static let knownUnexercised: Set<String> = [
        // The original hand-drawn glyph paths; every built-in glyph now draws as an SF Symbol, and this
        // remains only for app-registered glyphs without one (0.43).
        "LumenGlyphView",
        "LumenInlineField",
        "LumenRadioButton",
        "LumenSidebarActions",
        "LumenStarfield",
        "LumenThemeCard",
        "LumenThemeEditor",
        "LumenVariableRow",
    ]

    /// Public views the Catalog and goldens see only inside another public view that builds them:
    /// view → the view it's drawn in. Exercised when that one is.
    static let shownInside: [String: String] = [
        "LumenLogFilterBar": "LumenLogConsole",   // its bar (LumenPanels.swift)
    ]

    static func swiftFiles(in directory: String) throws -> [URL] {
        let url = root.appending(path: directory, directoryHint: .isDirectory)
        return try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil).filter { $0.pathExtension == "swift" }
    }

    static func publicViews() throws -> Set<String> {
        let pattern = try NSRegularExpression(pattern: #"public struct (Lumen\w+)(<[^>{]*>)?\s*:\s*View\b"#)
        var names: Set<String> = []
        for file in try swiftFiles(in: "Sources/LumenUI") {
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let range = Range(match.range(at: 1), in: text) { names.insert(String(text[range])) }
            }
        }
        return names
    }

    /// `source` with its comments and string literals blanked, so a name only mentioned there (a doc
    /// comment, a label) doesn't count as the view being built.
    static func code(_ source: String) -> String {
        var out = "", chars = Array(source), i = 0
        func at(_ offset: Int) -> Character? { i + offset < chars.count ? chars[i + offset] : nil }
        while i < chars.count {
            if chars[i] == "/", at(1) == "/" {
                while i < chars.count, chars[i] != "\n" { i += 1 }
            } else if chars[i] == "/", at(1) == "*" {
                i += 2
                while i < chars.count, !(chars[i] == "*" && at(1) == "/") { i += 1 }
                i += 2
            } else if chars[i] == "\"" {
                let triple = at(1) == "\"" && at(2) == "\""
                i += triple ? 3 : 1
                while i < chars.count {
                    if chars[i] == "\\" { i += 2; continue }
                    if triple ? (chars[i] == "\"" && at(1) == "\"" && at(2) == "\"") : (chars[i] == "\"" || chars[i] == "\n") { break }
                    i += 1
                }
                i += triple ? 3 : 1
                out.append("\"\"")
            } else {
                out.append(chars[i]); i += 1
            }
        }
        return out
    }

    /// Whether `code` builds `name`: `Name(`, `Name {`, `Name<…>(` or `Name.factory(`, not just
    /// the name (as a whole word, so LumenRow isn't counted as used by LumenRowGroup).
    static func instantiates(_ name: String, in code: String) -> Bool {
        code.range(of: #"\b\#(name)\b(<[^>\n]*>)?\s*(\(|\{|\.\w+\s*[({])"#, options: .regularExpression) != nil
    }

    func testCoverageCountsOnlyCodeThatBuildsTheView() {
        XCTAssertFalse(Self.instantiates("LumenCoverageProbe", in: Self.code("// LumenCoverageProbe()\nlet a = \"LumenCoverageProbe()\"")))
        XCTAssertFalse(Self.instantiates("LumenCoverageProbe", in: Self.code("/* LumenCoverageProbe { } */ struct X: LumenCoverageProbe")))
        XCTAssertTrue(Self.instantiates("LumenCoverageProbe", in: Self.code("VStack { LumenCoverageProbe(\"x\") }")))
        XCTAssertTrue(Self.instantiates("LumenCoverageProbe", in: Self.code("LumenCoverageProbe<Text> { Text(\"x\") }")))
        XCTAssertTrue(Self.instantiates("LumenCoverageProbe", in: Self.code("LumenCoverageProbe.compact(items)")))
        XCTAssertFalse(Self.instantiates("LumenRow", in: Self.code("LumenRowGroup { }")))
    }

    func testEveryPublicViewIsInTheCatalogOrAGolden() throws {
        let views = try Self.publicViews()
        XCTAssertGreaterThan(views.count, 20, "the scan found too few public views")
        var exercised = try Self.swiftFiles(in: "Sources/LumenCatalog").map { try String(contentsOf: $0, encoding: .utf8) }
        exercised += try Self.swiftFiles(in: "Tests/LumenUITests").filter { $0.lastPathComponent.hasSuffix("GoldenTests.swift") }
            .map { try String(contentsOf: $0, encoding: .utf8) }
        let corpus = Self.code(exercised.joined(separator: "\n"))
        let missing = views.filter { name in
            if let container = Self.shownInside[name] { return !Self.instantiates(container, in: corpus) }
            return !Self.instantiates(name, in: corpus)
        }
        let lumenUI = try Self.code(Self.swiftFiles(in: "Sources/LumenUI").map { try String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n"))
        for (name, container) in Self.shownInside {
            XCTAssertTrue(views.contains(container) && Self.instantiates(name, in: lumenUI), "\(container) or a build of \(name) in LumenUI is gone; update shownInside")
        }
        let new = missing.subtracting(Self.knownUnexercised).sorted()
        let stale = Self.knownUnexercised.subtracting(missing).sorted()
        XCTAssertEqual(new, [], "public views in neither the Catalog nor a golden:\n" + new.map { "\"\($0)\"," }.joined(separator: "\n"))
        XCTAssertEqual(stale, [], "allow-listed views are now exercised (or gone); remove them:\n" + stale.joined(separator: "\n"))
    }

    // MARK: Behaviour

    /// Test files that click, type and choose in a hosted control, then read its binding.
    static let behaviourTests = ["LumenStateKeepingTests.swift", "LumenValueControlTests.swift", "LumenOutlineTests.swift",
        "LumenValueControlFieldTests.swift", "LumenValueControlPickerTests.swift", "LumenValueControlListTests.swift",
        "LumenValueControlPanelTests.swift"]

    /// Public views that hold an app's value and have no test there: a control can draw correctly and still
    /// write nothing back. Empty: a new view comes with its test.
    static let knownUntestedBehaviour: Set<String> = []

    static func valueHoldingViews() throws -> Set<String> {
        let view = try NSRegularExpression(pattern: #"^public struct (Lumen\w+)(<[^{\n]*>)?\s*:\s*[^{\n]*\bView\b[^{]*\{"#, options: .anchorsMatchLines)
        let binding = #"(?m)^    ([^/\n]*\s)?(@Binding (\w+ )?var|(let|var) \w+: (\([^)\n]*\) -> )?Binding<)"#
        var names: Set<String> = []
        for file in try swiftFiles(in: "Sources/LumenUI") {
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in view.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let start = Range(match.range, in: text)?.upperBound, let name = Range(match.range(at: 1), in: text) else { continue }
                let end = text.range(of: "\n}\n", range: start..<text.endIndex)?.lowerBound ?? text.endIndex
                if text[start..<end].range(of: binding, options: .regularExpression) != nil { names.insert(String(text[name])) }
            }
        }
        return names
    }

    func testEveryValueHoldingViewHasABehaviourTest() throws {
        let views = try Self.valueHoldingViews()
        XCTAssertGreaterThan(views.count, 40, "the scan found too few views that hold a value")
        let tests = try Self.swiftFiles(in: "Tests/LumenUITests").filter { Self.behaviourTests.contains($0.lastPathComponent) }
        XCTAssertEqual(tests.count, Self.behaviourTests.count)
        let code = try Self.code(tests.map { try String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n"))
        let untested = views.filter { !Self.instantiates($0, in: code) }
        XCTAssertEqual(untested.subtracting(Self.knownUntestedBehaviour).sorted(), [],
                       "These hold an app's value. Add a test to one of the LumenValueControl…Tests files that uses the control and reads the value back.")
        XCTAssertEqual(Self.knownUntestedBehaviour.subtracting(untested).sorted(), [],
                       "These have a behaviour test now, or are gone; take them out of knownUntestedBehaviour.")
    }
}
