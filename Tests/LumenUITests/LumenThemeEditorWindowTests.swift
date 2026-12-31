import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

@MainActor
final class LumenThemeEditorWindowTests: LumenTextDefectCase {
    private func views<V: NSView>(_ kind: V.Type, in view: NSView?) -> [V] {
        guard let view else { return [] }
        return ((view as? V).map { [$0] } ?? []) + view.subviews.flatMap { views(kind, in: $0) }
    }

    /// What `element` and everything below it answers to `name`.
    private func read(_ name: String, below element: Any) -> [String] {
        guard let object = element as? NSObject else { return [] }
        func value(_ name: String) -> Any? {
            let selector = NSSelectorFromString(name)
            return object.responds(to: selector) ? object.perform(selector)?.takeUnretainedValue() : nil
        }
        let children = (value("accessibilityChildren") as? [Any] ?? []) + ((object as? NSView)?.subviews ?? [])   // a list's rows are views
        return ((value(name) as? String).map { [$0] } ?? []) + children.flatMap { read(name, below: $0) }
    }

    /// The Mac may be dark while the window is light, or the other way round.
    func testTheEditorOpensInItsWindowsLook() throws {
        let token = try XCTUnwrap(LumenRegistry.core.groups.first?.tokens.first)
        for dark in [false, true] {
            let store = TestPack.store(registry: .core)
            let window = host(LumenThemeEditor(base: LumenThemes.standard, store: store), size: CGSize(width: 900, height: 700), cell: Cell(scale: 1, dark: dark))
            defer { window.close() }
            let wells = views(NSColorWell.self, in: window.contentView).filter { !$0.isHiddenOrHasHiddenAncestor }
            let first = try XCTUnwrap(wells.max { $0.convert($0.bounds, to: nil).midY < $1.convert($1.bounds, to: nil).midY })
            let color = try XCTUnwrap(first.color.usingColorSpace(.sRGB))
            XCTAssertEqual(LumenColor(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent).hexString,
                           LumenThemes.standard.color(token, for: LumenAppearance(isDark: dark), in: .core).hexString, "\(token.rawValue), \(dark ? "dark" : "light") window")
        }
    }

    func testHelpSaysWhatSavingAndRevertingDo() throws {
        let folder = try temporaryFolder()
        try write(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"\##(LumenRegistry.core.groups[0].tokens[0].rawValue)":"#F4F6FA"}}"##, "own.json", in: folder)
        let store = TestPack.store(registry: .core, folder: folder)
        let own = try XCTUnwrap(store.themes.first { $0.id == "user.own" })
        let inherited = LumenThemes.standard.color(LumenRegistry.core.groups[0].tokens[0], for: .light, in: .core).hexString
        for inPlace in [true, false] {
            let window = host(LumenThemeEditor(base: own, store: store, editsInPlace: inPlace), size: CGSize(width: 900, height: 700), cell: Self.cells[0])
            defer { window.close() }
            _ = read("accessibilityHelp", below: window)
            settle(window)
            let help = read("accessibilityHelp", below: window)
            XCTAssertEqual(help.contains("Save the changes to this theme"), inPlace, "\(help)")
            XCTAssertEqual(help.contains("Save as a user theme"), !inPlace, "\(help)")
            XCTAssertEqual(help.contains("Revert to \(inherited)"), inPlace, "A new theme on this one has changed nothing yet: \(help)")
        }
    }

    func testTheGalleryOffersTheSelectedThemeWhileAnEditorPreviews() throws {
        let store = TestPack.store(registry: .core)
        store.select(LumenThemes.midnightID)
        let session = LumenThemeEditorSession(base: LumenThemes.contrast, store: store, editsInPlace: false)
        session.beginPreview()
        defer { session.endPreview() }
        let window = host(LumenThemeGallery(store: store), size: CGSize(width: 700, height: 900), cell: Self.cells[0])
        defer { window.close() }
        _ = read("accessibilityLabel", below: window)
        settle(window)
        let labels = read("accessibilityLabel", below: window) + read("accessibilityTitle", below: window)
        XCTAssertTrue(labels.contains("Customize \(LumenThemes.midnight.name)…"), "\(labels)")
        XCTAssertTrue(labels.contains("Duplicate \(LumenThemes.midnight.name)"), "\(labels)")
    }

    /// The name shares its row with the check mark and the look's symbol, and has the rest of it.
    func testACardsNameWrapsOnlyWhereTheCardIsFull() {
        func height(_ name: String, selected: Bool, width: CGFloat) -> CGFloat {
            var theme = LumenThemes.ultraviolet
            theme.name = name
            let card = LumenThemeCard(theme: theme, registry: .core, appearance: .dark, isSelected: selected) {}
            return NSHostingController(rootView: card.frame(width: width)).sizeThatFits(in: CGSize(width: width, height: 2000)).height
        }
        for width: CGFloat in [196, 220, 260] {
            for selected in [false, true] {
                let line = height("A", selected: selected, width: width)
                for name in ["Midnight", "Ultraviolet", "Ultraviolet Custom"] {
                    XCTAssertEqual(height(name, selected: selected, width: width), line, accuracy: 0.5, "\(name), \(width) wide, selected: \(selected)")
                }
                XCTAssertGreaterThan(height(String(repeating: "Long name ", count: 6), selected: selected, width: width), line + 8, "A name that doesn't fit wraps")
            }
        }
    }

    /// Cards with short and long descriptions in one row, and the actions below them.
    func testTheGallerysCardsAndActionsLineUp() throws {
        var short = LumenThemes.standard, long = LumenThemes.standard
        (short.id, short.summary) = ("user.short", "Short.")
        (long.id, long.summary) = ("user.long", String(repeating: "A description that needs several lines. ", count: 4))
        let store = TestPack.store(registry: .core, themes: [short, long])
        let size = CGSize(width: 480, height: 620)
        let window = host(LumenThemeGallery(store: store), size: size, cell: Self.cells[0])
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView)
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / size.width
        let ground = try XCTUnwrap(bitmap.colorAt(x: bitmap.pixelsWide - 1, y: bitmap.pixelsHigh - 1))
        func isInk(_ x: Int, _ y: Int) -> Bool {
            guard let color = bitmap.colorAt(x: x, y: y) else { return false }
            return abs(color.redComponent - ground.redComponent) + abs(color.greenComponent - ground.greenComponent)
                + abs(color.blueComponent - ground.blueComponent) + abs(color.alphaComponent - ground.alphaComponent) > 0.02
        }
        func top(_ x: CGFloat) throws -> CGFloat {
            CGFloat(try XCTUnwrap((0..<bitmap.pixelsHigh).first { isInk(Int(x * scale), $0) })) / scale
        }
        func left(_ rows: Range<Int>) throws -> CGFloat {
            CGFloat(try XCTUnwrap((0..<bitmap.pixelsWide).first { x in rows.contains { isInk(x, $0) } })) / scale
        }
        XCTAssertEqual(try top(120), try top(360), accuracy: 0.5, "Both miniatures start at the top of the row")
        // The actions are the last rows with anything drawn in them.
        let inked = (0..<bitmap.pixelsHigh).filter { y in stride(from: 0, to: bitmap.pixelsWide, by: 2).contains { isInk($0, y) } }
        let bottom = try XCTUnwrap(inked.last), cards = try left(0..<Int(100 * scale))
        let actions = try left((bottom - Int(60 * scale))..<bottom)
        XCTAssertGreaterThan(cards, 1)
        XCTAssertGreaterThanOrEqual(actions, cards - 0.5, "The actions start where the cards do")
        XCTAssertLessThanOrEqual(actions, cards + 6)
    }
}
