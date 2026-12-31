import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

/// Controls that hold a value write what a person did back to their binding.
extension LumenStateKeepingTests {
    /// Where the parts with this label are drawn, in window coordinates.
    func drawn(_ label: String, in window: NSWindow) -> [CGRect] {
        // The first accessibility query can lay the window out again, so ask once before reading frames.
        _ = LumenLayoutAudit.textNodes(in: window)
        settle(window)
        return (LumenLayoutAudit.renderedElements(in: window) + LumenLayoutAudit.textNodes(in: window))
            .filter { $0.source == label }.map { window.convertFromScreen($0.frame) }
    }

    /// Clicks the smallest part with this label: a container can share its button's name.
    func press(_ label: String, in window: NSWindow) throws {
        let frame = try XCTUnwrap(drawn(label, in: window).min { $0.width * $0.height < $1.width * $1.height },
                                  "Nothing drawn for ‘\(label)’")
        try click(CGPoint(x: frame.midX, y: frame.midY), in: window)
    }

    private func pressReturn(in window: NSWindow) throws {
        window.sendEvent(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
            isARepeat: false, keyCode: 36)))
        settle(window)
    }

    /// Focuses a field and replaces its text, staying in it.
    private func edit(_ field: NSTextField, to text: String, _ window: NSWindow) throws {
        enter(field, window)
        // Some fields hand back the first focus a window gives them.
        if field.currentEditor() == nil { enter(field, window) }
        try replaceText(with: text, in: field, window)
    }

    private func retype(_ text: String, into field: NSTextField, _ window: NSWindow) throws {
        try edit(field, to: text, window)
        leave(window)
    }

    private func fieldsFromTheTop(_ window: NSWindow) -> [NSTextField] {
        fields(window).sorted { $0.convert($0.bounds, to: nil).midY > $1.convert($1.bounds, to: nil).midY }
    }

    // MARK: Date range

    func testDateRangeFieldWritesKeptOrderAtOnceAndAPassedEndOnLeaving() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        func date(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
        }
        let model = Model(date(3, 10)..<date(3, 13))
        let window = show(Live(model: model) {
            LumenDateRangeField(selection: $0)
                .environment(\.calendar, calendar)
                .environment(\.timeZone, calendar.timeZone)
                .environment(\.locale, Locale(identifier: "en_US"))
        })
        defer { window.close() }
        /// The editors, first day then last.
        let editors = LumenDateRangeTests.editors(window.contentView)
            .sorted { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }
        XCTAssertEqual(editors.count, 2)
        let first = try XCTUnwrap(editors.first)
        func arrow(_ code: UInt16, _ character: Int) throws {
            let text = String(UnicodeScalar(character)!)
            window.sendEvent(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: [.numericPad, .function], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)))
            settle(window)
        }
        XCTAssertTrue(window.makeFirstResponder(first))
        settle(window)
        leave(window)
        XCTAssertEqual(model.writes, 0, "Passing through writes nothing")
        XCTAssertTrue(window.makeFirstResponder(first))
        settle(window)

        // The month is selected first: down to February keeps the order.
        try arrow(125, NSDownArrowFunctionKey)
        XCTAssertEqual(model.value, date(2, 10)..<date(3, 13))
        XCTAssertEqual(model.writes, 1)

        // Up twice is April, past the last day, which comes along: what the field shows is what the app has.
        try arrow(126, NSUpArrowFunctionKey)
        XCTAssertEqual(model.value, date(3, 10)..<date(3, 13))
        try arrow(126, NSUpArrowFunctionKey)
        XCTAssertEqual(model.value, date(4, 10)..<date(4, 11))
        XCTAssertEqual(editors.map(\.dateValue), [date(4, 10), date(4, 10)])

        // One back brings the last day back. Leaving writes nothing.
        try arrow(125, NSDownArrowFunctionKey)
        XCTAssertEqual(model.value, date(3, 10)..<date(3, 13))
        XCTAssertEqual(model.writes, 4)
        try arrow(126, NSUpArrowFunctionKey)
        leave(window)
        XCTAssertEqual(model.value, date(4, 10)..<date(4, 11))
        XCTAssertEqual(model.writes, 5)

        // After leaving, the last day stays where it went.
        XCTAssertTrue(window.makeFirstResponder(first))
        settle(window)
        try arrow(125, NSDownArrowFunctionKey)
        XCTAssertEqual(model.value, date(3, 10)..<date(4, 11))

        // The app sets a range while the editor has the focus: that one counts, also after leaving.
        try arrow(126, NSUpArrowFunctionKey)
        try arrow(126, NSUpArrowFunctionKey)
        XCTAssertEqual(model.value, date(5, 10)..<date(5, 11))
        model.value = date(6, 1)..<date(6, 8)
        settle(window)
        XCTAssertEqual(editors.map(\.dateValue), [date(6, 1), date(6, 7)])
        leave(window)
        XCTAssertEqual(model.value, date(6, 1)..<date(6, 8))
    }

    // MARK: Key/value editor

    private var settingsEntries: [LumenKeyValue] {
        [LumenKeyValue(key: "alpha", value: "1"), LumenKeyValue(key: "beta", value: "2"),
         LumenKeyValue(key: "gamma", value: "3")]
    }

    func testKeyValueEditorWritesAnEditedKeyAndValueBack() throws {
        let model = Model(settingsEntries)
        let window = show(Live(model: model) { LumenKeyValueEditor(entries: $0) }, size: CGSize(width: 600, height: 300))
        defer { window.close() }
        try press("beta", in: window)
        let value = try XCTUnwrap(fields(window).first { $0.stringValue == "2" }, "The selected row edits in place")
        try retype("20", into: value, window)
        XCTAssertEqual(model.value.map(\.value), ["1", "20", "3"])
        let key = try XCTUnwrap(fields(window).first { $0.stringValue == "beta" })
        try retype("delta", into: key, window)
        XCTAssertEqual(model.value.map(\.key), ["alpha", "delta", "gamma"])
        XCTAssertEqual(model.value.map(\.value), ["1", "20", "3"])
    }

    func testKeyValueEditorAddsARow() throws {
        let model = Model(settingsEntries)
        let window = show(Live(model: model) { LumenKeyValueEditor(entries: $0) }, size: CGSize(width: 600, height: 300))
        defer { window.close() }
        try press("Add", in: window)
        XCTAssertEqual(model.value.map(\.key), ["alpha", "beta", "gamma", "key1"])
        XCTAssertEqual(model.value.last?.value, "")
        XCTAssertEqual(model.writes, 1)
    }

    func testKeyValueEditorRemovesTheSelectedRow() throws {
        let model = Model(settingsEntries)
        let window = show(Live(model: model) { LumenKeyValueEditor(entries: $0) }, size: CGSize(width: 600, height: 300))
        defer { window.close() }
        try press("beta", in: window)
        try press("Remove", in: window)
        XCTAssertEqual(model.value.map(\.key), ["alpha", "gamma"])
        XCTAssertEqual(model.writes, 1)
    }

    // MARK: Text fields

    func testComboFieldKeepsTypedTextThatIsNotASuggestion() throws {
        let model = Model("Light")
        let window = show(Live(model: model) { LumenComboField(text: $0, suggestions: ["Light", "Dark"]) })
        defer { window.close() }
        try retype("Sepia", into: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, "Sepia")
    }

    func testInlineFieldWritesTypedTextBack() throws {
        for secure in [false, true] {
            let model = Model("Draft")
            let window = show(Live(model: model) { LumenInlineField(text: $0, secure: secure) })
            defer { window.close() }
            try retype("Final chapters", into: try XCTUnwrap(fields(window).first), window)
            XCTAssertEqual(model.value, "Final chapters", "secure: \(secure)")
        }
    }

    func testSettingsTextRowWritesTypedTextBack() throws {
        let model = Model("Draft chapters")
        let window = show(Live(model: model) { LumenSettingsTextRow("Folder name", text: $0) },
                          size: CGSize(width: 600, height: 200))
        defer { window.close() }
        try retype("Final chapters", into: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, "Final chapters")
    }

    func testSettingsNumberRowWritesATypedNumberBack() throws {
        let model = Model(100)
        let window = show(Live(model: model) {
            LumenSettingsNumberRow("History length", value: $0, in: 0...10_000, unit: "lines")
        }, size: CGSize(width: 600, height: 200))
        defer { window.close() }
        try retype("2500", into: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, 2500)
        XCTAssertEqual(model.writes, 1)
    }

    func testCommandFieldWritesItsInputsAndRunsOnReturnAndOnItsButton() throws {
        let model = Model(["", ""])
        var runs = 0
        let window = show(Live(model: model) { text in
            LumenCommandField("set", parts: [LumenCommandPart(text[0], prompt: "name"),
                                             LumenCommandPart(text[1], prompt: "value")],
                              actionTitle: "Apply") { runs += 1 }
        }, size: CGSize(width: 520, height: 200))
        defer { window.close() }
        let inputs = fields(window).sorted { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }
        XCTAssertEqual(inputs.count, 2)
        try retype("theme", into: try XCTUnwrap(inputs.first), window)
        let value = try XCTUnwrap(inputs.last)
        try edit(value, to: "dark", window)
        try pressReturn(in: window)
        XCTAssertEqual(model.value, ["theme", "dark"])
        XCTAssertEqual(runs, 1, "Return runs it")
        try press("Apply", in: window)
        XCTAssertEqual(runs, 2, "So does the button")
    }

    // MARK: Find panel

    func testFindPanelWritesTheQueryAndRunsItsActions() throws {
        let model = Model(LumenFindQuery())
        var finds = 0, replacements = 0
        let window = show(Live(model: model) { query in
            LumenFindPanel(query: query, scope: .constant("Document"), scopes: ["Document", "Folder"], scopeTitle: { $0 },
                           onFind: { finds += 1 }, onReplaceAll: { replacements += 1 })
        }, size: CGSize(width: 320, height: 320))
        defer { window.close() }
        let inputs = fieldsFromTheTop(window)
        XCTAssertEqual(inputs.count, 2)
        let pattern = try XCTUnwrap(inputs.first), replacement = try XCTUnwrap(inputs.last)

        try edit(pattern, to: "draft", window)
        try pressReturn(in: window)
        XCTAssertEqual(model.value.pattern, "draft")
        XCTAssertEqual(finds, 1, "Return in the pattern finds")
        leave(window)

        try retype("final", into: replacement, window)
        XCTAssertEqual(model.value.replacement, "final")
        XCTAssertEqual(model.value.pattern, "draft")

        try press("Case sensitive", in: window)
        XCTAssertTrue(model.value.caseSensitive)
        try press("Case sensitive", in: window)
        XCTAssertFalse(model.value.caseSensitive)

        try press("Find", in: window)
        XCTAssertEqual(finds, 2)
        try press("Replace All", in: window)
        XCTAssertEqual(replacements, 1)
    }

    func testFindPanelClearButtonEmptiesOnlyItsOwnField() throws {
        let model = Model(LumenFindQuery(pattern: "draft", replacement: "final"))
        let window = show(Live(model: model) { query in
            LumenFindPanel(query: query, scope: .constant("Document"), scopes: ["Document"], scopeTitle: { $0 },
                           onFind: {}, onReplaceAll: {})
        }, size: CGSize(width: 320, height: 320))
        defer { window.close() }
        let top = try XCTUnwrap(drawn("Clear", in: window).max { $0.midY < $1.midY })
        try click(CGPoint(x: top.midX, y: top.midY), in: window)
        XCTAssertEqual(model.value.pattern, "")
        XCTAssertEqual(model.value.replacement, "final")
    }

    // MARK: Choices

    func testCompletionListAcceptsTheClickedItem() throws {
        let items = [LumenCompletion("append", kind: .function), LumenCompletion("apply", kind: .function),
                     LumenCompletion("appearance", kind: .property)]
        var accepted: [String] = []
        let window = show(LumenCompletionList(items, typed: "app", selection: .constant("append")) { accepted.append($0.id) },
                          size: CGSize(width: 420, height: 260))
        defer { window.close() }
        try press("apply", in: window)
        XCTAssertEqual(accepted, ["apply"])
    }

    func testRegisterGridHandsBackTheClickedRegister() throws {
        let registers = [LumenRegister("x0", value: "0x1000"), LumenRegister("x1", value: "0x2000")]
        var selected: [LumenRegister] = []
        let window = show(LumenRegisterGrid(registers) { selected.append($0) })
        defer { window.close() }
        let card = try XCTUnwrap(drawn("x1, 0x2000", in: window).first)
        // On the name line: the value under it is selectable text.
        try click(CGPoint(x: card.midX, y: card.maxY - 8), in: window)
        XCTAssertEqual(selected, [registers[1]])
    }

    func testSwitchTurnsOnAndOff() throws {
        let model = Model(false)
        let window = show(Live(model: model) { LumenSwitch(isOn: $0, label: "Wrap lines") })
        defer { window.close() }
        try press("Wrap lines", in: window)
        XCTAssertTrue(model.value)
        try press("Wrap lines", in: window)
        XCTAssertFalse(model.value)
        XCTAssertEqual(model.writes, 2)
    }

    func testRadioGroupSelectsTheClickedOption() throws {
        let model = Model("Light")
        let window = show(Live(model: model) { selection in
            LumenRadioGroup(selection: selection, options: ["Light", "Dark", "Sepia"], title: { $0 })
        })
        defer { window.close() }
        try press("Dark", in: window)
        XCTAssertEqual(model.value, "Dark")
        try press("Sepia", in: window)
        XCTAssertEqual(model.value, "Sepia")
    }

    func testCheckboxGridChangesOnlyTheClickedBox() throws {
        let model = Model([false, true, false])
        let window = show(Live(model: model) { isOn in
            LumenCheckboxGrid([LumenCheckboxItem("Line numbers", isOn: isOn[0]),
                               LumenCheckboxItem("Minimap", isOn: isOn[1]),
                               LumenCheckboxItem("Ruler", isOn: isOn[2])])
        })
        defer { window.close() }
        try press("Ruler", in: window)
        XCTAssertEqual(model.value, [false, true, true])
        try press("Minimap", in: window)
        XCTAssertEqual(model.value, [false, false, true])
    }

    func testMasterDetailSelectsTheClickedItem() throws {
        let model = Model<String?>("general")
        let sections = [LumenMasterSection("Settings", items: [LumenMasterItem(id: "general", title: "General"),
                                                              LumenMasterItem(id: "editing", title: "Editing")])]
        let window = show(Live(model: model) { selection in
            LumenMasterDetail(sections, selection: selection) { item in Text("Showing \(item.id)") }
        }, size: CGSize(width: 600, height: 300))
        defer { window.close() }
        try press("Editing", in: window)
        XCTAssertEqual(model.value, "editing")
        XCTAssertFalse(drawn("Showing editing", in: window).isEmpty, "The detail follows the selection")
    }

    // MARK: Colors and fonts

    /// The wells are set and sent their action, as the system color panel does, without opening it.
    private func choose(_ color: NSColor, in well: NSColorWell, _ window: NSWindow) {
        well.color = color
        XCTAssertTrue(well.sendAction(well.action, to: well.target))
        settle(window)
    }

    private func components(_ color: Color) throws -> [Int] {
        let color = try XCTUnwrap(NSColor(color).usingColorSpace(.sRGB))
        return [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * 255).rounded()) }
    }

    func testColorWellWritesTheChosenColor() throws {
        let model = Model(Color(.sRGB, red: 0, green: 0, blue: 1))
        let window = show(Live(model: model) { LumenColorWell("Background", color: $0) })
        defer { window.close() }
        let well = try XCTUnwrap(views(window.contentView).compactMap { $0 as? NSColorWell }.first)
        choose(NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), in: well, window)
        XCTAssertEqual(try components(model.value), [255, 0, 0])
    }

    /// Every part of the swatch is the well, with larger text too.
    func testColorWellTakesClicksOverItsWholeSwatch() throws {
        for scale in [1, 1.3] {
            var swatch = CGSize.zero
            let window = show(LumenColorWell("Background", color: .constant(.red))
                .onGeometryChange(for: CGSize.self) { $0.size } action: { swatch = $0 }
                .lumenTextScale(scale))
            defer { window.close() }
            let content = try XCTUnwrap(window.contentView)
            let well = try XCTUnwrap(views(content).compactMap { $0 as? NSColorWell }.first)
            XCTAssertGreaterThan(swatch.width, 26, "scale \(scale)")
            let center = well.convert(CGPoint(x: well.bounds.midX, y: well.bounds.midY), to: content.superview)
            for x in [-1.0, 0, 1] {
                for y in [-1.0, 0, 1] {
                    let point = CGPoint(x: center.x + x * (swatch.width / 2 - 1.5), y: center.y + y * (swatch.height / 2 - 1.5))
                    XCTAssertTrue(content.hitTest(point)?.isDescendant(of: well) == true, "scale \(scale) at \(x), \(y) of \(swatch)")
                }
            }
        }
    }

    func testColorGridWritesOnlyTheChosenCell() throws {
        let blue = Color(.sRGB, red: 0, green: 0, blue: 1)
        let model = Model([blue, blue, blue, blue])
        let window = show(Live(model: model) { colors in
            LumenColorGrid(rows: ["Red", "Green"], columns: ["Normal", "Bright"]) { colors[$0 * 2 + $1] }
        })
        defer { window.close() }
        /// Reading order: rows from the top, then columns from the leading edge.
        func place(_ view: NSView) -> (Int, Int) {
            let frame = view.convert(view.bounds, to: nil)
            return (-Int(frame.midY.rounded()), Int(frame.midX.rounded()))
        }
        let wells = views(window.contentView).compactMap { $0 as? NSColorWell }.sorted { place($0) < place($1) }
        XCTAssertEqual(wells.count, 4)
        choose(NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), in: try XCTUnwrap(wells.dropFirst(2).first), window)
        XCTAssertEqual(try model.value.map { try components($0) },
                       [[0, 0, 255], [0, 0, 255], [255, 0, 0], [0, 0, 255]])
    }

    func testCodeFontPickerWritesATypedSizeAndKeepsTheFamily() throws {
        let model = Model(LumenCodeFont(family: "Menlo", size: 12))
        let window = show(Live(model: model) { LumenCodeFontPicker(selection: $0) }, size: CGSize(width: 520, height: 200))
        defer { window.close() }
        try retype("18", into: try XCTUnwrap(fields(window).first), window)
        XCTAssertEqual(model.value, LumenCodeFont(family: "Menlo", size: 18))
    }
}
