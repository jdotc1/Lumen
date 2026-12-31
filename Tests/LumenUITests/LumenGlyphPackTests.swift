import AppKit
import SwiftUI
import XCTest
import os
import LumenConformance
import LumenTokens
@testable import LumenCatalog
@testable import LumenUI

/// Glyph families registered from a manifest and symbol images in a bundle.
@MainActor
final class LumenGlyphPackTests: XCTestCase {
    private var folders: [URL] = []
    private var names: Set<String> = []

    override func tearDown() async throws {
        LumenGlyph.unregister(names)
        for folder in folders { try? FileManager.default.removeItem(at: folder) }
        (folders, names) = ([], [])
    }

    private struct Item {
        var id: String
        var title = "Test"
        var family = "Pack Tests"
        var symbol = "demo.ring"
        var extra = ""
        var json: String { "{\"id\":\"\(id)\",\"title\":\"\(title)\",\"family\":\"\(family)\",\"symbol\":\"\(symbol)\"\(extra)}" }
    }

    /// A bundle with the Catalog's compiled symbols and the given manifest text.
    private func bundle(manifest: String?, named file: String = "glyphs.json") throws -> Bundle {
        let folder = FileManager.default.temporaryDirectory.appending(path: "LumenGlyphPack-\(UUID().uuidString).bundle")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        folders.append(folder)
        let symbols = try XCTUnwrap(CatalogGlyphPack.bundle.url(forResource: "Assets", withExtension: "car"),
                                    "the Catalog's symbol catalog wasn't compiled")
        try FileManager.default.copyItem(at: symbols, to: folder.appending(path: "Assets.car"))
        // A bundle needs an Info.plist for its asset catalog to load.
        let info = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": "lumen.tests.\(UUID().uuidString)"],
                                                      format: .xml, options: 0)
        try info.write(to: folder.appending(path: "Info.plist"))
        if let manifest { try Data(manifest.utf8).write(to: folder.appending(path: file)) }
        return try XCTUnwrap(Bundle(url: folder))
    }

    private func pack(_ items: [Item], version: Int = 1) throws -> Bundle {
        names.formUnion(items.map { "lumen.\($0.id)" }.filter { name in !LumenGlyph.builtIns.contains { $0.symbolName == name } })
        return try bundle(manifest: "{\"version\":\(version),\"glyphs\":[\(items.map(\.json).joined(separator: ","))]}")
    }

    private func assertFails(_ expected: LumenGlyphPackError, _ bundle: Bundle, saying words: [String],
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try LumenGlyph.register(bundle: bundle), file: file, line: line) { error in
            XCTAssertEqual(error as? LumenGlyphPackError, expected, "saw \(error)", file: file, line: line)
            for word in words {
                XCTAssertTrue(error.localizedDescription.contains(word), "“\(error.localizedDescription)” doesn't say \(word)",
                              file: file, line: line)
            }
        }
    }

    // MARK: Errors

    func testAMissingManifestIsReported() throws {
        assertFails(.manifestMissing("glyphs.json"), try bundle(manifest: nil), saying: ["glyphs.json"])
    }

    func testUnreadableJSONIsReported() throws {
        for text in ["{ not json", "{\"glyphs\":[]}", "{\"version\":1,\"glyphs\":[{\"id\":\"pack.a\"}]}"] {
            XCTAssertThrowsError(try LumenGlyph.register(bundle: try bundle(manifest: text))) { error in
                guard case .unreadable(let reason) = error as? LumenGlyphPackError else { return XCTFail("\(text): saw \(error)") }
                XCTAssertFalse(reason.isEmpty, text)
                XCTAssertTrue(error.localizedDescription.contains(reason), "saw \(error.localizedDescription)")
            }
        }
    }

    func testAnUnsupportedVersionIsReported() throws {
        assertFails(.unsupportedVersion(2), try pack([Item(id: "pack.a")], version: 2), saying: ["2"])
    }

    func testEmptyAndInvalidIDsAreReported() throws {
        assertFails(.emptyID(position: 2), try pack([Item(id: "pack.a"), Item(id: "")]), saying: ["2"])
        for id in ["has space", ".leading", "trailing.", "sla/sh", "lumen.own"] {
            assertFails(.invalidID(id), try pack([Item(id: id)]), saying: [id])
        }
    }

    func testADuplicateIDIsReported() throws {
        assertFails(.duplicateID("pack.a"), try pack([Item(id: "pack.a"), Item(id: "pack.a")]), saying: ["pack.a"])
    }

    func testABuiltInIDIsReported() throws {
        assertFails(.builtInID("callGraph"), try pack([Item(id: "callGraph")]), saying: ["callGraph"])
        XCTAssertEqual(LumenGlyph.named("lumen.callGraph")?.title, "Call Graph")
    }

    func testAnIDFromAnotherSourceIsReported() throws {
        try LumenGlyph.register(bundle: try pack([Item(id: "pack.a", title: "First")]))
        assertFails(.alreadyRegistered("pack.a"), try pack([Item(id: "pack.a", title: "Second")]), saying: ["pack.a"])
        XCTAssertEqual(LumenGlyph.named("lumen.pack.a")?.title, "First")
        names.insert("lumen.pack.code")
        LumenGlyph.register([LumenGlyph(id: "pack.code", title: "Code", family: "Pack Tests") { $0.fill.addRect(CGRect(x: 4, y: 4, width: 8, height: 8)) }])
        assertFails(.alreadyRegistered("pack.code"), try pack([Item(id: "pack.code")]), saying: ["pack.code"])
    }

    func testAMissingSymbolAssetIsReported() throws {
        for symbol in ["no.such.symbol", "star.fill"] {
            assertFails(.missingSymbol(id: "pack.a", symbol: symbol), try pack([Item(id: "pack.a", symbol: symbol)]),
                        saying: ["pack.a", symbol])
        }
        assertFails(.missingSymbol(id: "pack.a", symbol: "gone.fill"),
                    try pack([Item(id: "pack.a", extra: ",\"fillSymbol\":\"gone.fill\"")]), saying: ["pack.a", "gone.fill"])
    }

    func testBadRoleSizesAreReported() throws {
        for (role, value) in [("inlin", "20"), ("inline", "0"), ("control", "-4"), ("section", "1025"), ("inline", "1e300")] {
            assertFails(.invalidRoleSizes(id: "pack.a", role: role),
                        try pack([Item(id: "pack.a", extra: ",\"roleSizes\":{\"\(role)\":\(value)}")]), saying: ["pack.a", role])
        }
    }

    func testAnyErrorRegistersNothing() throws {
        let before = LumenGlyph.all.map(\.id)
        assertFails(.missingSymbol(id: "pack.bad", symbol: "nope"),
                    try pack([Item(id: "pack.good"), Item(id: "pack.bad", symbol: "nope")]), saying: ["pack.bad"])
        XCTAssertNil(LumenGlyph.named("lumen.pack.good"))
        XCTAssertEqual(LumenGlyph.all.map(\.id), before)
        // The conflict found last, under the registry's lock.
        try LumenGlyph.register(bundle: try pack([Item(id: "pack.taken")]))
        assertFails(.alreadyRegistered("pack.taken"), try pack([Item(id: "pack.good"), Item(id: "pack.taken")]), saying: ["pack.taken"])
        XCTAssertNil(LumenGlyph.named("lumen.pack.good"))
    }

    // MARK: Registration and drawing

    func testAGoodManifestResolvesByNameAndAppearsInAllAndFamilies() throws {
        let bundle = try pack([Item(id: "pack.b", title: "Bee"), Item(id: "pack.a", title: "Ay")])
        let glyphs = try LumenGlyph.register(bundle: bundle)
        XCTAssertEqual(glyphs.map(\.id), ["pack.b", "pack.a"])
        XCTAssertEqual(LumenGlyph.named("lumen.pack.a")?.title, "Ay")
        XCTAssertTrue(LumenGlyph.all.contains { $0.id == "pack.b" }, "\(LumenGlyph.all.map(\.id))")
        XCTAssertTrue(LumenGlyph.families.contains("Pack Tests"), "\(LumenGlyph.families)")
        XCTAssertEqual(try LumenGlyph.register(bundle: bundle).map(\.id), ["pack.b", "pack.a"], "again is harmless")
        XCTAssertEqual(LumenGlyph.all.filter { $0.id == "pack.a" }.count, 1)
    }

    func testRegisteringInCodeStillReplaces() throws {
        try LumenGlyph.register(bundle: try pack([Item(id: "pack.a")]))
        LumenGlyph.register([LumenGlyph(id: "pack.a", title: "Code", family: "Pack Tests") { _ in }])
        XCTAssertEqual(LumenGlyph.named("lumen.pack.a")?.title, "Code")
    }

    /// The pixels `view` inks on a clear ground, as alpha values.
    private func alphas<V: View>(_ view: V) throws -> [UInt8] {
        let renderer = ImageRenderer(content: view.foregroundStyle(.black).frame(width: 64, height: 64))
        renderer.scale = 1
        return try alphas(XCTUnwrap(renderer.cgImage))
    }

    private func alphas(_ image: CGImage) throws -> [UInt8] {
        var data = [UInt8](repeating: 0, count: 64 * 64 * 4)
        let context = try XCTUnwrap(CGContext(data: &data, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 64))
        return stride(from: 3, to: data.count, by: 4).map { data[$0] }
    }

    private func ink(_ values: [UInt8]) -> Int { values.filter { $0 > 64 }.count }

    private func pixels(_ image: NSImage?) throws -> [UInt8] {
        try alphas(XCTUnwrap(XCTUnwrap(image).cgImage(forProposedRect: nil, context: nil, hints: nil)))
    }

    func testEveryDrawingPathInksAManifestGlyph() throws {
        let glyph = try XCTUnwrap(LumenGlyph.register(bundle: try pack([Item(id: "pack.draw", extra: ",\"fillSymbol\":\"demo.ring.fill\"")])).first)
        let name = glyph.symbolName
        let outline = try alphas(XCTUnwrap(LumenGlyph.symbolImage(for: name)).font(.system(size: 40)))
        let filled = try alphas(XCTUnwrap(LumenGlyph.symbolImage(for: name, filled: true)).font(.system(size: 40)))
        XCTAssertGreaterThan(ink(outline), 100, "outline")
        XCTAssertGreaterThan(ink(filled), ink(outline) + 100, "filled \(ink(filled)) vs outline \(ink(outline))")
        XCTAssertGreaterThan(ink(try alphas(LumenSymbol(name, size: 40))), 100, "LumenSymbol")
        XCTAssertGreaterThan(ink(try alphas(LumenSymbol(name).font(.system(size: 40)))), 100, "LumenSymbol, font sized")
        XCTAssertGreaterThan(ink(try alphas(LumenGlyphView(glyph, size: 48))), 100, "LumenGlyphView")
        XCTAssertGreaterThan(ink(try alphas(glyph.image(size: 48).font(.system(size: 40)))), 100, "image()")
        XCTAssertGreaterThan(ink(try pixels(glyph.templateImage(size: 64, scale: 1))), 100, "templateImage")
        XCTAssertGreaterThan(ink(try pixels(LumenStatusGlyph(name).templateImage())), 100, "status glyph")
        // A tile always inks its ground, so compare with the same tile naming no glyph.
        for (label, tile) in [("tile", { (n: String) in AnyView(LumenIconTile(n, hue: .hueTeal, size: 48)) }),
                              ("highlighted tile", { (n: String) in AnyView(LumenHighlightedTile(systemImage: n, size: 48)) })] {
            let renderer = ImageRenderer(content: tile(name))
            let empty = ImageRenderer(content: tile("lumen.pack.none"))
            try assertOtherPicture(renderer.nsImage?.tiffRepresentation, empty.nsImage?.tiffRepresentation, "\(label) drew no glyph")
        }
    }

    /// Without `fillSymbol`, a tile takes the catalog's `<symbol>.fill`.
    func testATileFallsBackToTheFillSibling() throws {
        try LumenGlyph.register(bundle: try pack([Item(id: "pack.named", extra: ",\"fillSymbol\":\"demo.ring.fill\""),
                                                  Item(id: "pack.implied")]))
        let named = try alphasAndColor(LumenIconTile("lumen.pack.named", hue: .hueTeal, size: 48))
        let implied = try alphasAndColor(LumenIconTile("lumen.pack.implied", hue: .hueTeal, size: 48))
        try assertSamePicture(named, implied, "the tile without fillSymbol drew another form")
    }

    private func alphasAndColor<V: View>(_ view: V) throws -> Data {
        try XCTUnwrap(ImageRenderer(content: view).nsImage?.tiffRepresentation)
    }

    // MARK: Icon scale

    func testIconScaleCatchesARegisteredGlyphBelowItsRoleSize() throws {
        try LumenGlyph.register(bundle: try pack([Item(id: "pack.big", extra: ",\"roleSizes\":{\"inline\":24,\"control\":40}")]))
        let sizes = [CGSize(width: 200, height: 100)]
        let small = LumenConformance.iconScale(sizes: sizes) { LumenIconTile("lumen.pack.big", hue: .hueBlue, size: 16) }
        XCTAssertEqual(small.count, 1, "\(small)")
        XCTAssertTrue(small.first?.description.contains("needs 24 pt") ?? false, "\(small)")
        XCTAssertEqual(LumenConformance.iconScale(sizes: sizes) { LumenIconTile("lumen.pack.big", hue: .hueBlue, size: 24) }, [])
        let control = LumenConformance.iconScale(sizes: sizes) { LumenIconTile("lumen.pack.big", hue: .hueBlue, size: 32).lumenIconRole(.control) }
        XCTAssertTrue(control.first?.description.contains("needs 40 pt") ?? false, "\(control)")
    }

    // MARK: Concurrency

    func testContendingManifestsLeaveOneWholeWinner() throws {
        for round in 0..<12 {
            let shared = "pack.race\(round)"
            let first = try pack([Item(id: "pack.first\(round)"), Item(id: shared)])
            let second = try pack([Item(id: "pack.second\(round)"), Item(id: shared)])
            let collected = OSAllocatedUnfairLock<[(Int, Bool)]>(initialState: [])
            DispatchQueue.concurrentPerform(iterations: 8) { @Sendable index in
                let won = (try? LumenGlyph.register(bundle: index.isMultiple(of: 2) ? first : second)) != nil
                collected.withLock { $0.append((index % 2, won)) }
            }
            let results = collected.withLock { $0 }
            let winners = Set(results.filter(\.1).map(\.0))
            XCTAssertEqual(winners.count, 1, "round \(round): \(results)")
            XCTAssertEqual(results.filter(\.1).count, 4, "every call from the winning source succeeds: \(results)")
            let registered = [LumenGlyph.named("lumen.pack.first\(round)"), LumenGlyph.named("lumen.pack.second\(round)")].compactMap(\.self)
            XCTAssertEqual(registered.count, 1, "round \(round): \(registered.map(\.id))")
        }
    }

    // MARK: Catalog and reference

    func testTheCatalogPackRegisters() {
        XCTAssertEqual(CatalogGlyphPack.glyphs.map(\.id), ["demo.ring", "demo.bars", "demo.kite"])
        XCTAssertTrue(LumenGlyph.families.contains("Catalog (manifest)"), "\(LumenGlyph.families)")
    }

    func testTheReferenceExampleRegisters() throws {
        let page = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Docs/reference/glyph-packs.md")
        let text = try String(contentsOf: page, encoding: .utf8)
        let json = try XCTUnwrap(text.components(separatedBy: "```json\n").dropFirst().first?.components(separatedBy: "```").first)
        let glyphs = try LumenGlyph.register(bundle: try bundle(manifest: json))
        names.formUnion(glyphs.map(\.symbolName))
        XCTAssertFalse(glyphs.isEmpty)
    }
}
