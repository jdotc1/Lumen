import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// Floating surfaces and lists (command menu, keycaps, shortcut recorder, address
/// field).
@MainActor
final class LumenFloatingSurfacesTests: XCTestCase {
    // MARK: Command menu ids

    func testSeparatorIDsAreStableAcrossBuilds() {
        // A menu built in a `body` must not change its ids on every parent update.
        XCTAssertEqual(LumenMenuEntry.separator().id, LumenMenuEntry.separator().id)
        XCTAssertEqual(LumenMenuEntry.separator("a").id, "separator:a")
    }

    func testItemsWithOneTitleCanTakeDistinctIDs() {
        let first = LumenMenuEntry.item(id: "file.open", "Open")
        let second = LumenMenuEntry.item(id: "project.open", "Open")
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertEqual(LumenMenuEntry.item("Open").id, "item:Open", "The title stays the default id")
        XCTAssertNotEqual(LumenMenuEntry.submenu(id: "a", "Recent", []).id, LumenMenuEntry.submenu(id: "b", "Recent", []).id)
    }

    // MARK: Command menu icon column

    func testAnIconAnywhereInAListKeepsTheIconColumn() {
        XCTAssertTrue(LumenCommandMenu.hasIcons([.item("Calculator", systemImage: "app"), .separator(), .item("Clear Menu")]))
        XCTAssertFalse(LumenCommandMenu.hasIcons([.item("Cut"), .item("Copy")]))
    }

    // MARK: Keycaps

    func testHighGlyphsAreLoweredToTheCapsMiddle() {
        XCTAssertGreaterThan(LumenKeycap.opticalDrop(for: "↩"), 0)
        XCTAssertGreaterThan(LumenKeycap.opticalDrop(for: "⌃"), 0)
        XCTAssertEqual(LumenKeycap.opticalDrop(for: "K"), 0)
        XCTAssertEqual(LumenKeycap.opticalDrop(for: "esc"), 0)
    }

    func testWordAndGlyphKeysShareOneHeight() {
        let glyph = NSHostingView(rootView: LumenKeycap(["⌘"]).fixedSize()).fittingSize
        let word = NSHostingView(rootView: LumenKeycap(["Space"]).fixedSize()).fittingSize
        XCTAssertEqual(glyph.height, LumenKeycap.height, accuracy: 0.5)
        XCTAssertEqual(word.height, LumenKeycap.height, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(glyph.width, LumenKeycap.height - 0.5, "One-glyph keys are at least square")
    }

    // MARK: Shortcut recorder

    private func keyDown(_ characters: String, keyCode: UInt16, modifiers: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
                                       context: nil, characters: characters, charactersIgnoringModifiers: characters,
                                       isARepeat: false, keyCode: keyCode))
    }

    func testRecorderRecordsMenuOwnedKeyEquivalents() throws {
        // ⌘N goes to the main menu before keyDown; the local monitor sees it first.
        XCTAssertEqual(LumenShortcutRecorder.recorderAction(for: try keyDown("n", keyCode: 45, modifiers: .command)),
                       .record(KeyboardShortcut("n", modifiers: .command)))
        XCTAssertEqual(LumenShortcutRecorder.recorderAction(for: try keyDown("s", keyCode: 1, modifiers: [.command, .shift])),
                       .record(KeyboardShortcut("s", modifiers: [.command, .shift])))
    }

    func testRecorderEscapeCancelsDeleteClearsPlainLettersAreIgnored() throws {
        XCTAssertEqual(LumenShortcutRecorder.recorderAction(for: try keyDown("\u{1B}", keyCode: 53)), .cancel)
        XCTAssertEqual(LumenShortcutRecorder.recorderAction(for: try keyDown("\u{7F}", keyCode: 51)), .clear)
        XCTAssertEqual(LumenShortcutRecorder.recorderAction(for: try keyDown("a", keyCode: 0)), .ignore)
        XCTAssertEqual(LumenShortcutRecorder.recorderAction(for: try keyDown("\u{7F}", keyCode: 51, modifiers: .command)),
                       .record(KeyboardShortcut(.delete, modifiers: .command)), "⌘⌫ is a shortcut, not Clear")
    }

    /// The monitor sees the whole app's events; only the recorder's own window records.
    func testRecorderLeavesOtherWindowsAndClicksElsewhereAlone() throws {
        func window(_ content: NSView) -> NSWindow {
            let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200),
                                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = content
            return window
        }
        let field = NSView(frame: CGRect(x: 20, y: 100, width: 130, height: 24)), root = NSView()
        let own = window(root), other = window(NSView())
        defer { own.close(); other.close() }
        root.addSubview(field)
        func key(in window: NSWindow) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                                           windowNumber: window.windowNumber, context: nil, characters: "s",
                                           charactersIgnoringModifiers: "s", isARepeat: false, keyCode: 1))
        }
        func click(_ type: NSEvent.EventType = .leftMouseDown, at point: CGPoint, in window: NSWindow) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
                                             windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }
        let inside = CGPoint(x: 60, y: 110), outside = CGPoint(x: 250, y: 20)
        XCTAssertEqual(LumenShortcutRecorder.route(try key(in: own), field: field), .record)
        XCTAssertEqual(LumenShortcutRecorder.route(try key(in: other), field: field), .pass)
        XCTAssertEqual(LumenShortcutRecorder.route(try key(in: own), field: nil), .pass)
        XCTAssertEqual(LumenShortcutRecorder.route(try click(at: inside, in: own), field: field), .pass)
        XCTAssertEqual(LumenShortcutRecorder.route(try click(at: outside, in: own), field: field), .stop)
        XCTAssertEqual(LumenShortcutRecorder.route(try click(.rightMouseDown, at: outside, in: own), field: field), .stop)
        XCTAssertEqual(LumenShortcutRecorder.route(try click(at: inside, in: other), field: field), .stop)
    }

    // MARK: Address field

    func testAProgrammatic0xValueShowsOnePrefix() {
        XCTAssertEqual(LumenAddressField.sanitize("0x00000001000FFFFF"), "00000001000FFFFF")
        XCTAssertEqual(LumenAddressField.sanitize("0X1f"), "1f")
        XCTAssertEqual(LumenAddressField.sanitize("0x0x10"), "010", "Only one leading prefix is dropped; the rest is filtered")
    }
}
