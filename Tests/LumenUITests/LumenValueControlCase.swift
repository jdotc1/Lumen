import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

/// What the value control tests share: a person's clicks, drags and keys on a hosted control.
@MainActor class LumenControlCase: LumenRowListCase {
    func views(_ root: NSView?) -> [NSView] { root.map { [$0] + $0.subviews.flatMap { views($0) } } ?? [] }

    /// Views of one kind, in reading order.
    func all<V: NSView>(_ type: V.Type, in window: NSWindow) -> [V] {
        views(window.contentView).compactMap { $0 as? V }.sorted {
            let (a, b) = ($0.convert($0.bounds, to: nil), $1.convert($1.bounds, to: nil))
            return abs(a.midY - b.midY) > 2 ? a.midY > b.midY : a.minX < b.minX
        }
    }

    func fields(_ window: NSWindow) -> [NSTextField] { all(NSTextField.self, in: window).filter(\.isEditable) }

    /// Puts the keyboard in a field or text view and returns the editor that takes the typing.
    func enter(_ view: NSView, _ window: NSWindow) throws -> NSTextView {
        XCTAssertTrue(window.makeFirstResponder(view))
        settle(window)
        // Some fields hand back the first focus a window gives them.
        if (view as? NSTextField)?.currentEditor() == nil, view is NSTextField {
            XCTAssertTrue(window.makeFirstResponder(view))
            settle(window)
        }
        return try XCTUnwrap((view as? NSTextField)?.currentEditor() as? NSTextView ?? view as? NSTextView)
    }

    /// Replaces everything in a field or text view with `text`, staying in it.
    func type(_ text: String, in view: NSView, _ window: NSWindow) throws {
        let editor = try enter(view, window)
        editor.selectAll(nil)
        editor.insertText(text, replacementRange: editor.selectedRange())
        settle(window)
    }

    func leave(_ window: NSWindow) {
        XCTAssertTrue(window.makeFirstResponder(nil))
        settle(window)
    }

    func key(_ code: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags = [], in window: NSWindow) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
    }

    func press(key code: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags = [], in window: NSWindow) throws {
        window.sendEvent(try key(code, characters, flags, in: window))
        settle(window)
    }

    func pressReturn(in window: NSWindow) throws { try press(key: 36, "\r", in: window) }

    func arrow(_ code: UInt16, _ flags: NSEvent.ModifierFlags = [], in window: NSWindow) throws {
        let characters = [123: NSLeftArrowFunctionKey, 124: NSRightArrowFunctionKey,
                          125: NSDownArrowFunctionKey, 126: NSUpArrowFunctionKey][Int(code)]!
        try press(key: code, String(UnicodeScalar(characters)!), flags.union([.numericPad, .function]), in: window)
    }

    // MARK: Finding and clicking

    /// Where the parts with this label are drawn, in window coordinates.
    func drawn(_ label: String, in window: NSWindow) -> [CGRect] {
        // The first accessibility query can lay the window out again, so ask once before reading frames.
        _ = LumenLayoutAudit.textNodes(in: window)
        settle(window)
        return (LumenLayoutAudit.renderedElements(in: window) + LumenLayoutAudit.textNodes(in: window))
            .filter { $0.source == label }.map { window.convertFromScreen($0.frame) }
    }

    /// Every accessibility element under the window's content, or under `root`.
    func elements(in window: NSWindow, under root: NSView? = nil) -> [NSObject] {
        var found: [NSObject] = [], seen: Set<ObjectIdentifier> = []
        func visit(_ node: Any) {
            guard let object = node as? NSObject, seen.insert(ObjectIdentifier(object)).inserted else { return }
            found.append(object)
            guard object.responds(to: NSSelectorFromString("accessibilityChildren")) else { return }
            for child in (object.value(forKey: "accessibilityChildren") as? [Any]) ?? [] { visit(child) }
        }
        _ = LumenLayoutAudit.textNodes(in: window)
        settle(window)
        let top: NSView? = root ?? window.contentView
        visit(top as Any)
        return found
    }

    func text(_ object: NSObject, _ key: String) -> String? {
        object.responds(to: NSSelectorFromString(key)) ? object.value(forKey: key) as? String : nil
    }

    /// The smallest part with this label: a container can share its button's name.
    func frame(_ label: String, in window: NSWindow) throws -> CGRect {
        var frames = drawn(label, in: window)
        if frames.isEmpty {
            frames = elements(in: window).filter { text($0, "accessibilityLabel") == label }
                .compactMap { ($0.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue }
                .filter { !$0.isEmpty }.map { window.convertFromScreen($0) }
        }
        return try XCTUnwrap(frames.min { $0.width * $0.height < $1.width * $1.height }, "Nothing drawn for ‘\(label)’")
    }

    /// Clicks the smallest element whose label has `part` in it, where a row speaks all its columns.
    func press(containing part: String, in window: NSWindow) throws {
        let found = elements(in: window).filter { text($0, "accessibilityLabel")?.contains(part) == true }
            .compactMap { ($0.value(forKey: "accessibilityFrame") as? NSValue).map { window.convertFromScreen($0.rectValue) } }
        let frame = try XCTUnwrap(found.filter { !$0.isEmpty }.min { $0.width * $0.height < $1.width * $1.height },
                                  "No element speaks ‘\(part)’")
        try clickAt(CGPoint(x: frame.midX, y: frame.midY), in: window)
    }

    /// Clicks a point in window coordinates.
    func clickAt(_ point: CGPoint, in window: NSWindow) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)))
        }
        settle(window)
    }

    func press(_ label: String, in window: NSWindow) throws {
        let frame = try frame(label, in: window)
        try clickAt(CGPoint(x: frame.midX, y: frame.midY), in: window)
    }

    /// Presses the mouse at `start` and moves it in small steps, as a hand does. Window coordinates.
    func drag(_ start: CGPoint, to end: CGPoint, in window: NSWindow) throws {
        let steps = 8
        for step in 0...(steps + 1) {
            let type: NSEvent.EventType = step == 0 ? .leftMouseDown : step > steps ? .leftMouseUp : .leftMouseDragged
            let part = CGFloat(min(step, steps)) / CGFloat(steps)
            let location = CGPoint(x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part)
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)))
            settle(window)
        }
    }
}
