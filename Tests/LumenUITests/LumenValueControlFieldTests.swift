import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// Fields, editors, steppers and recorders write what a person typed or stepped to.
@MainActor
final class LumenValueControlFieldTests: LumenControlCase {
    func testTextFieldAndFilterFieldWriteTypedText() throws {
        let plain = Model("old")
        var submitted = 0
        let first = show(Live(model: plain) { LumenTextField(text: $0) { submitted += 1 } })
        defer { first.close() }
        try type("new name", in: try XCTUnwrap(fields(first).first), first)
        XCTAssertEqual(plain.value, "new name")
        try pressReturn(in: first)
        XCTAssertEqual(submitted, 1)
        leave(first)
        plain.value = "from the app"
        settle(first)
        XCTAssertEqual(fields(first).first?.stringValue, "from the app")

        let filter = Model("")
        let second = show(Live(model: filter) { LumenFilterField(text: $0, takesInitialFocus: true) })
        defer { second.close() }
        try type("warn", in: try XCTUnwrap(fields(second).first), second)
        XCTAssertEqual(filter.value, "warn")
        try press("Clear Filter", in: second)
        XCTAssertEqual(filter.value, "")
    }

    func testConsoleWritesTheCommandBeingTypedAndSubmitsIt() throws {
        let model = Model("")
        var commands: [String] = []
        let window = show(Live(model: model) { LumenConsole(lines: [], input: $0) { commands.append($0) } })
        defer { window.close() }
        try type("step over", in: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, "step over")
        try pressReturn(in: window)
        XCTAssertEqual(commands, ["step over"])
        XCTAssertEqual(model.value, "", "The line clears")
    }

    func testAddressFieldKeepsOnlyHexDigitsAndGoesOnReturn() throws {
        let model = Model("")
        var went: [UInt64] = []
        let window = show(Live(model: model) { LumenAddressField(text: $0) { went.append($0) } })
        defer { window.close() }
        try type("0x1f4z", in: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, "1f4")
        try pressReturn(in: window)
        XCTAssertEqual(went, [0x1f4])
    }

    func testWatchListWritesTheTypedExpressionAndAddsIt() throws {
        let model = Model("")
        var added: [String] = []
        let window = show(Live(model: model) {
            LumenWatchList([], newExpression: $0, onEvaluate: {}, onAdd: { added.append($0) }, onRemove: { _ in })
        })
        defer { window.close() }
        try type("count + 1", in: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, "count + 1")
        try pressReturn(in: window)
        XCTAssertEqual(added, ["count + 1"])
    }

    func testCommitComposerWritesTheMessageAndAmend() throws {
        let message = Model(""), amends = Model(false)
        let window = show(LumenCommitComposer(message: message.binding, amends: amends.binding, author: "Sample Person") {},
                          size: CGSize(width: 480, height: 220))
        defer { window.close() }
        try type("Fix the parser", in: try XCTUnwrap(all(NSTextView.self, in: window).first), window)
        XCTAssertEqual(message.value, "Fix the parser")
        try press("Amend", in: window)
        XCTAssertTrue(amends.value)
    }

    func testRuleEditorWritesATypedValueAndAddsAndRemovesConditions() throws {
        let match = Model(LumenRuleMatch.all)
        let conditions = Model([LumenRuleCondition(field: "name", comparison: "is")])
        let window = show(LumenRuleEditorHost(match: match, conditions: conditions), size: CGSize(width: 640, height: 260))
        defer { window.close() }
        try type("draft", in: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(conditions.value.map(\.value), ["draft"])
        leave(window)
        try press("Add Condition", in: window)
        XCTAssertEqual(conditions.value.map(\.value), ["draft", ""])
        let lower = try XCTUnwrap(drawn("Remove Condition", in: window).min { $0.midY < $1.midY })
        try clickAt(CGPoint(x: lower.midX, y: lower.midY), in: window)
        XCTAssertEqual(conditions.value.map(\.value), ["draft"])
    }

    private struct LumenRuleEditorHost: View {
        let match: Model<LumenRuleMatch>, conditions: Model<[LumenRuleCondition]>
        var body: some View {
            LumenRuleEditor(match: match.binding, conditions: conditions.binding, fields: ["name", "kind"]) { _ in ["is", "contains"] }
        }
    }

    func testRichTextViewWritesWhatWasTyped() throws {
        let model = Model(AttributedString("old"))
        let window = show(Live(model: model) { LumenRichTextView(text: $0) })
        defer { window.close() }
        try type("new notes", in: try XCTUnwrap(all(NSTextView.self, in: window).first), window)
        XCTAssertEqual(String(model.value.characters), "new notes")
    }

    func testSelectableTextWritesTheSelectionMadeWithKeys() throws {
        let model = Model(NSRange(location: 0, length: 0))
        let window = show(Live(model: model) { LumenSelectableText("alpha beta", selection: $0) })
        defer { window.close() }
        let text = try XCTUnwrap(all(NSTextView.self, in: window).first)
        XCTAssertTrue(window.makeFirstResponder(text))
        text.setSelectedRange(NSRange(location: 0, length: 0))
        settle(window)
        for _ in 0..<3 { try arrow(124, .shift, in: window) }
        XCTAssertEqual(model.value, NSRange(location: 0, length: 3))
        model.value = NSRange(location: 6, length: 4)
        settle(window)
        XCTAssertEqual(text.selectedRange(), NSRange(location: 6, length: 4))
    }

    func testStepperWritesEachStep() throws {
        let model = Model(9.0)
        let window = show(Live(model: model) { LumenStepper(value: $0, in: 0...10) })
        defer { window.close() }
        try press("Increase", in: window)
        XCTAssertEqual(model.value, 10)
        try press("Decrease", in: window)
        XCTAssertEqual(model.value, 9)
        XCTAssertEqual(model.writes, 2)
    }

    func testDateAndTimeFieldsWriteSteppedValues() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        func date(_ month: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: 10, hour: hour))!
        }
        func window<V: View>(_ view: V) -> NSWindow {
            show(view.environment(\.calendar, calendar).environment(\.timeZone, calendar.timeZone)
                .environment(\.locale, Locale(identifier: "en_US")))
        }
        for isTime in [false, true] {
            let model = Model(date(3, 8))
            let host = window(Live(model: model) { selection in
                Group { if isTime { LumenTimeField(selection: selection) } else { LumenDateField(selection: selection) } }
            })
            defer { host.close() }
            let editor = try XCTUnwrap(all(NSDatePicker.self, in: host).first)
            XCTAssertTrue(host.makeFirstResponder(editor))
            settle(host)
            // The first part is selected: the month, or the hour.
            try arrow(126, in: host)
            XCTAssertEqual(model.value, isTime ? date(3, 9) : date(4, 8), "time: \(isTime)")
            model.value = date(6, 12)
            settle(host)
            XCTAssertEqual(editor.dateValue, date(6, 12))
        }
    }

    func testDocumentWindowWritesTheTypedTitle() throws {
        let model = Model("Untitled")
        let window = show(Live(model: model) { LumenDocumentWindow(title: $0, isModified: false) { Text("Body") } },
                          size: CGSize(width: 700, height: 450))
        defer { window.close() }
        /// The title field is in the toolbar, outside the window's content.
        let title = try XCTUnwrap(views(window.contentView?.superview).compactMap { $0 as? NSTextField }.first { $0.stringValue == "Untitled" })
        try type("Chapter one", in: title, window)
        XCTAssertEqual(model.value, "Chapter one")
    }

    func testDocumentWindowToolbarToggleWritesWhetherTheInspectorShows() throws {
        let model = Model(true)
        let window = show(Live(model: model) {
            LumenDocumentWindow(title: .constant("Notes"), isModified: false, inspectorPresented: $0) { Text("Body") } inspector: { Text("Details") }
        }, size: CGSize(width: 900, height: 450))
        defer { window.close() }
        for shown in [false, true] {
            let toggle = try XCTUnwrap(elements(in: window, under: window.contentView?.superview)
                .first { text($0, "accessibilityLabel") == "Inspector" }, "The toolbar has the inspector's toggle")
            let frame = window.convertFromScreen(try XCTUnwrap(toggle.value(forKey: "accessibilityFrame") as? NSValue).rectValue)
            try clickAt(CGPoint(x: frame.midX, y: frame.midY), in: window)
            XCTAssertEqual(model.value, shown)
        }
    }

    func testShortcutRecorderWritesTheTypedShortcutAndClearsIt() throws {
        let model = Model<KeyboardShortcut?>(nil)
        let window = show(Live(model: model) { LumenShortcutRecorder(shortcut: $0) })
        defer { window.close() }
        try press("⌘", in: window)
        // Recording listens to the app's events, so the key goes through the app.
        NSApp.sendEvent(try key(40, "k", .command, in: window))
        settle(window)
        XCTAssertEqual(model.value, KeyboardShortcut("k", modifiers: .command))
        try press("Clear", in: window)
        XCTAssertNil(model.value)
    }
}
