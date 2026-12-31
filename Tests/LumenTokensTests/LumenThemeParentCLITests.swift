import Foundation
import XCTest
@testable import LumenTokens

/// The command-line tool with a theme whose parent is a file of its own.
final class LumenThemeParentCLITests: XCTestCase {
    private let parent = ##"{"id":"user.parent","name":"Parent","inherits":"lumen.standard","light":{"fg.secondary":"#3D4654"}}"##
    private let child = ##"{"id":"user.child","name":"Child","inherits":"user.parent","dark":{"fg.secondary":"#C3CAD6"}}"##

    private struct Result { let status: Int32, output: String, written: [String: String] }

    private func run(_ arguments: [String], files: [String: String]) throws -> Result {
        let folder = FileManager.default.temporaryDirectory.appending(path: "lumen-theme-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for (name, content) in files { try content.write(to: folder.appending(path: name), atomically: true, encoding: .utf8) }
        let process = Process()
        process.executableURL = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appending(path: "lumen-theme")
        process.arguments = arguments
        process.currentDirectoryURL = folder
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        var written: [String: String] = [:]
        for name in try FileManager.default.subpathsOfDirectory(atPath: folder.path) where files[name] == nil {
            written[name] = try? String(contentsOf: folder.appending(path: name), encoding: .utf8)
        }
        return Result(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self), written: written)
    }

    func testAChildIsCheckedWithItsParentNamedOrBesideIt() throws {
        let files = ["parent.json": parent, "child.json": child]
        let named = try run(["validate", "child.json", "--parent", "parent.json"], files: files)
        XCTAssertEqual(named.status, 0, named.output)
        XCTAssertTrue(named.output.hasPrefix("✓ child.json: Child, 0 errors"), named.output)
        XCTAssertFalse(named.output.contains("parent.json"), "A parent that's only named isn't checked itself")
        // In either order, and with the option in front.
        for arguments in [["child.json", "parent.json"], ["parent.json", "child.json"], ["--parent", "parent.json", "child.json"]] {
            let both = try run(["validate"] + arguments, files: files)
            XCTAssertEqual(both.status, 0, both.output)
            XCTAssertTrue(both.output.contains("✓ child.json: Child"), both.output)
        }
    }

    func testTheParentsColorsAreTheOnesChecked() throws {
        let faint = parent.replacingOccurrences(of: ##""light":{"##, with: ##""light":{"fg.primary":"#FEFEFE","##)
        let result = try run(["validate", "child.json", "--parent", "parent.json"], files: ["parent.json": faint, "child.json": child])
        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("✗ child.json: Child"), result.output)
        XCTAssertTrue(result.output.contains("fg.primary"), result.output)
    }

    func testAMissingParentSaysHowToNameIt() throws {
        let result = try run(["validate", "child.json"], files: ["child.json": child])
        XCTAssertEqual(result.status, 1)
        XCTAssertEqual(result.output, "✗ child.json: it inherits unknown theme user.parent; name its file with --parent <file>\n")
        let built = try run(["validate", "a.json"], files: ["a.json": child.replacingOccurrences(of: "user.parent", with: "lumen.standard")])
        XCTAssertEqual(built.status, 0, "A built-in parent needs no file: \(built.output)")
    }

    func testAnUnusableParentIsReportedAndFails() throws {
        for (parent, reason) in [
            (#"{"id":"user.parent""#, "parent.json: "),
            (parent.replacingOccurrences(of: #"{"id""#, with: #"{"schemaVersion":99,"id""#), "parent.json: needs a newer Lumen (theme format 99)"),
            (parent.replacingOccurrences(of: "user.parent", with: "lumen.standard"), "id “lumen.standard” is a built-in theme's"),
        ] {
            for command in [["validate", "child.json"], ["contrast", "child.json"], ["export", "--format", "css", "child.json", "out.css"]] {
                let result = try run(command + ["--parent", "parent.json"], files: ["parent.json": parent, "child.json": child])
                XCTAssertEqual(result.status, 1, "\(command): \(result.output)")
                XCTAssertTrue(result.output.contains(reason), "\(command): \(result.output)")
                XCTAssertNil(result.written["out.css"])
            }
        }
        // A child that needs the unreadable file says so rather than asking for it again.
        let broken = try run(["validate", "child.json", "--parent", "parent.json"], files: ["parent.json": "{", "child.json": child])
        XCTAssertTrue(broken.output.contains("✗ child.json: it inherits unknown theme user.parent; parent.json can't be read"), broken.output)
        let alone = child.replacingOccurrences(of: "user.parent", with: "lumen.standard")
        let unneeded = try run(["validate", "child.json", "--parent", "gone.json"], files: ["child.json": alone])
        XCTAssertEqual(unneeded.status, 1, "A file that was named and can't be used is an error even if nothing needs it")
        XCTAssertTrue(unneeded.output.contains("✓ child.json"), unneeded.output)
    }

    func testTwoFilesWithOneIDMatterOnlyToTheirChild() throws {
        let files = ["one.json": parent, "two.json": parent.replacingOccurrences(of: "Parent", with: "Other"), "child.json": child,
                     "alone.json": child.replacingOccurrences(of: "user.parent", with: "lumen.standard")]
        let result = try run(["validate", "one.json", "two.json", "child.json", "alone.json"], files: files)
        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.output.contains("✗ child.json: it inherits user.parent, and 2 files declare that id: one.json, two.json"), result.output)
        for file in ["one.json", "two.json", "alone.json"] { XCTAssertTrue(result.output.contains("✓ \(file)"), result.output) }
        // One file given twice is one file.
        let twice = try run(["validate", "one.json", "./one.json", "child.json", "--parent", "one.json"], files: files)
        XCTAssertEqual(twice.status, 0, twice.output)
    }

    func testReportsAndExportsTakeAParentFile() throws {
        let files = ["parent.json": parent, "child.json": child]
        let contrast = try run(["contrast", "child.json", "--parent", "parent.json"], files: files)
        XCTAssertEqual(contrast.status, 0, contrast.output)
        let diff = try run(["diff", "lumen.standard", "child.json", "--parent", "parent.json", "--format", "json"], files: files)
        XCTAssertEqual(diff.status, 0, diff.output)
        XCTAssertTrue(diff.output.contains("#3D4654"), "The parent's light color is part of the difference")
        let css = try run(["export", "--format", "css", "child.json", "out.css", "--parent", "parent.json"], files: files)
        XCTAssertEqual(css.status, 0, css.output)
        XCTAssertTrue(css.written["out.css"]?.uppercased().contains("#3D4654") == true)

        let exported = try run(["export", "--format", "dtcg", "child.json", "out", "--parent", "parent.json"], files: files)
        XCTAssertEqual(exported.status, 0, exported.output)
        let (_, tokens) = try XCTUnwrap(exported.written.first)
        XCTAssertTrue(tokens.contains(#""inherits" : "user.parent""#) || tokens.contains(#""inherits":"user.parent""#), "The child's own file is what's embedded")
        let withoutParent = try run(["import", "--format", "dtcg", "tokens.json", "-o", "back.json"], files: ["tokens.json": tokens])
        XCTAssertEqual(withoutParent.status, 1)
        XCTAssertTrue(withoutParent.output.contains("name its file with --parent <file>"), withoutParent.output)
        let imported = try run(["import", "--format", "dtcg", "tokens.json", "-o", "back.json", "--parent", "parent.json"],
                               files: ["tokens.json": tokens, "parent.json": parent])
        XCTAssertEqual(imported.status, 0, imported.output)
        XCTAssertEqual(imported.written["back.json"], child, "An untouched export comes back byte for byte")
    }

    func testAParentWhereThereIsNoneIsRefused() throws {
        let files = ["parent.json": parent, "child.json": child]
        for arguments in [["export", "out", "--parent", "parent.json"], ["export", "--format", "dtcg", "--all", "out", "--parent", "parent.json"]] {
            let result = try run(arguments, files: files)
            XCTAssertNotEqual(result.status, 0, "\(arguments)")
            XCTAssertTrue(result.output.contains("--parent goes with one theme file"), result.output)
            XCTAssertTrue(result.written.isEmpty)
        }
        for arguments in [["validate"], ["validate", "--parent", "parent.json"], ["validate", "child.json", "--parent"]] {
            let result = try run(arguments, files: files)
            XCTAssertEqual(result.status, 2, "\(arguments): \(result.output)")
            XCTAssertTrue(result.output.hasPrefix("usage: lumen-theme validate"), result.output)
        }
    }

    func testAnEntryLumenDoesntKnowIsReportedOnce() throws {
        let file = ##"{"id":"user.a","name":"A","inherits":"lumen.standard","author":"me","darkHighcontrast":{},"metrics":{"typScale":1.1}}"##
        let result = try run(["validate", "a.json"], files: ["a.json": file])
        XCTAssertEqual(result.status, 0, result.output)
        for name in ["author", "darkHighcontrast", "metrics.typScale"] {
            XCTAssertEqual(result.output.components(separatedBy: "“\(name)” is not a theme field").count - 1, 1, result.output)
        }
        XCTAssertTrue(result.output.contains("0 errors, 3 warnings"), result.output)
    }
}
