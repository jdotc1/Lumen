import AppKit
import SwiftUI
import XCTest
import LumenConformance
import LumenTokens
@testable import LumenCatalog
@testable import LumenUI

/// Views that take a `systemImage` from the app draw `lumen.` names, not just SF Symbols.
@MainActor
final class LumenSystemImagePathTests: XCTestCase {
    /// Each view that once passed the app's name straight to Apple's image APIs.
    static func subjects(_ name: String) -> [(label: String, view: AnyView, size: CGSize)] {
        [("page header", AnyView(LumenPageHeader("Title", systemImage: name)), CGSize(width: 240, height: 60)),
         ("toolbar icon menu", AnyView(LumenToolbarIconMenu("More", systemImage: name, items: [])), CGSize(width: 48, height: 48)),
         ("wizard step", AnyView(LumenWizardWindow(pages: [LumenWizardPage(id: "a", title: "Step", systemImage: name)],
                                                   current: .constant(0), onCancel: {}, onFinish: {}) { _ in Color.clear }),
          CGSize(width: 720, height: 440)),
         ("status row action", AnyView(LumenStatusRow("Path", value: "value", action: LumenBarAction("Find", systemImage: name) {})),
          CGSize(width: 240, height: 48))]
    }

    static func pixels(_ view: AnyView, _ size: CGSize) throws -> [UInt8] {
        let variant = LumenSnapshot.Variant(themeID: LumenThemes.standardID, colorScheme: .light)
        let png = try XCTUnwrap(LumenSnapshot.render(view, size: size, variant: variant, registry: .core, renderer: .window).png)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: png))
        return Array(UnsafeBufferPointer(start: try XCTUnwrap(bitmap.bitmapData), count: bitmap.bytesPerPlane))
    }

    static func differing(_ a: [UInt8], _ b: [UInt8]) -> Int {
        a.count == b.count ? zip(a, b).filter { abs(Int($0) - Int($1)) > 24 }.count : max(a.count, b.count)
    }

    /// `name` inks something a name with no symbol doesn't.
    private func assertDraws(_ name: String, file: StaticString = #filePath, line: UInt = #line) throws {
        for (blank, named) in zip(Self.subjects("lumen.no.such.glyph"), Self.subjects(name)) {
            let count = Self.differing(try Self.pixels(blank.view, blank.size), try Self.pixels(named.view, named.size))
            XCTAssertGreaterThan(count, 40, "\(named.label) drew nothing for \(name): \(count) values differ from blank",
                                 file: file, line: line)
        }
    }

    func testABuiltInGlyphDraws() throws {
        try assertDraws("lumen.breakpoint")
    }

    func testAManifestGlyphDraws() throws {
        XCTAssertFalse(CatalogGlyphPack.glyphs.isEmpty)
        try assertDraws("lumen.demo.ring")
    }

    func testAnSFSymbolDraws() throws {
        try assertDraws("star.fill")
    }

    /// The views route through `LumenSymbol`, which for an SF Symbol must be `Image(systemName:)`.
    func testLumenSymbolMatchesImageForAnSFSymbol() throws {
        let size = CGSize(width: 64, height: 64)
        for name in ["star.fill", "doc.on.doc", "magnifyingglass"] {
            let font = Font.system(size: 24, weight: .semibold)
            let apple = try Self.pixels(AnyView(Image(systemName: name).font(font)), size)
            let lumen = try Self.pixels(AnyView(LumenSymbol(name).font(font)), size)
            XCTAssertEqual(Self.differing(apple, lumen), 0, name)
        }
    }

    // MARK: Guard

    /// Calls where a name that isn't a literal may reach Apple's API, with how many and why.
    private static let allowed: [String: (count: Int, reason: String)] = [
        "LumenDebugger.swift · name": (1, "console markers pass Lumen's own literals"),
        "LumenEditors.swift · option.systemImage": (1, "LumenValueType's own symbols"),
        "LumenExtras.swift · symbol": (1, "carousel arrows pass Lumen's own chevrons"),
        "LumenGlyph.swift · override": (1, "the lookup itself: a filled SF override"),
        "LumenGlyph.swift · symbol": (1, "the lookup itself: the SF equivalent"),
        "LumenGlyph.swift · name": (2, "LumenSymbol's branch for names that aren't glyphs"),
        "LumenIconAppearance.swift · LumenGlyph.sfFillOverrides[symbol] ?? symbol + \".fill\"": (1, "measures the symbol the lookup returned"),
        "LumenIconAppearance.swift · symbol": (1, "measures the symbol the lookup returned"),
        "LumenIconTile.swift · name": (1, "asks whether an SF Symbol exists; lumen names return earlier"),
        "LumenRichText.swift · symbol": (1, "format buttons pass Lumen's own literals"),
        "LumenStatusGlyph.swift · systemImage": (1, "the branch taken only when the name isn't a glyph"),
        "LumenThemeGallery.swift · systemImage": (1, "LumenThemeActionLabel gets Lumen's own literals"),
        "LumenWorkspaceLayout.swift · symbol": (1, "pane buttons pass Lumen's own symbols"),
        "LumenWorkspaceLayout.swift · magnifySymbol": (1, "one of two literals set just above"),
    ]

    /// The argument of every `systemName:`, `systemSymbolName:` and SwiftUI `systemImage:` in `source`
    /// that isn't a literal.
    static func unroutedNames(in source: String) -> [String] {
        let code = source.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        let characters = Array(code)
        /// The text from `start` to the comma or bracket that ends it.
        func argument(from start: Int) -> String {
            var depth = 0, quoted = false, index = start
            while index < characters.count {
                let c = characters[index]
                if c == "\"" { quoted.toggle() }
                else if !quoted {
                    if "([{".contains(c) { depth += 1 }
                    else if ")]}".contains(c) { if depth == 0 { break }; depth -= 1 }
                    else if c == ",", depth == 0 { break }
                }
                index += 1
            }
            return String(characters[start..<index]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        /// The name of the call whose argument list holds `position`.
        func callee(at position: Int) -> String {
            var depth = 0, index = position - 1
            while index >= 0 {
                if characters[index] == ")" { depth += 1 }
                if characters[index] == "(" { if depth == 0 { break }; depth -= 1 }
                index -= 1
            }
            var start = index
            while start > 0, characters[start - 1].isLetter || characters[start - 1].isNumber { start -= 1 }
            return String(characters[max(start, 0)..<max(index, 0)])
        }
        let apple: Set<String> = ["Label", "Button", "Toggle", "Menu", "Picker", "Tab", "ContentUnavailableView",
                                  "LabeledContent", "MenuBarExtra", "ControlGroup", "Link"]
        let pattern = try! NSRegularExpression(pattern: #"\b(systemName|systemSymbolName|systemImage):\s*"#)
        return pattern.matches(in: code, range: NSRange(code.startIndex..., in: code)).compactMap { match in
            let whole = Range(match.range, in: code)!, label = code[Range(match.range(at: 1), in: code)!]
            let end = code.distance(from: code.startIndex, to: whole.upperBound)
            let start = code.distance(from: code.startIndex, to: whole.lowerBound)
            // Lumen's own views take `systemImage:` too, and look the name up themselves.
            if label == "systemImage", !apple.contains(callee(at: start)) { return nil }
            let value = argument(from: end)
            let literal = #"^"[^"\\]*"$|\?\s*"[^"\\]*"\s*:\s*"[^"\\]*"$"#
            return value.range(of: literal, options: .regularExpression) == nil ? value : nil
        }
    }

    func testTheScannerFindsAnUnroutedName() {
        let source = """
        Image(systemName: name)
        Button(action.title,
               systemImage: action.systemImage ?? "magnifyingglass", action: go)
        Label(f(a, b), systemImage: item.systemImage)
        NSImage(systemSymbolName: other, accessibilityDescription: nil)
        Image(systemName: "star"); Label("x", systemImage: up ? "a" : "b"); LumenIconTile(systemImage: name)
        """
        XCTAssertEqual(Self.unroutedNames(in: source),
                       ["name", "action.systemImage ?? \"magnifyingglass\"", "item.systemImage", "other"])
    }

    func testNoAppNameReachesAppleImageAPIsDirectly() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Sources/LumenUI")
        var found: [String: Int] = [:]
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            where file.pathExtension == "swift" {
            for value in Self.unroutedNames(in: try String(contentsOf: file, encoding: .utf8)) {
                found["\(file.lastPathComponent) · \(value)", default: 0] += 1
            }
        }
        for (key, count) in found.sorted(by: { $0.key < $1.key }) where count != Self.allowed[key]?.count {
            XCTFail("\(key): \(count) direct call(s), \(Self.allowed[key]?.count ?? 0) allowed. Use LumenSymbol or LumenGlyph.symbolImage.")
        }
        for key in Self.allowed.keys.sorted() where found[key] == nil { XCTFail("stale allow-list entry: \(key)") }
    }
}
