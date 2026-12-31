import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// What a person typed, opened or selected stays theirs: passing through a field writes nothing,
/// leaving one applies what was typed, and content that starts to scroll carries on as it was.
@MainActor
final class LumenStateKeepingTests: LumenTextDefectCase {
    @MainActor @Observable final class Model<Value> {
        var value: Value { didSet { writes += 1 } }
        @ObservationIgnored var writes = 0
        init(_ value: Value) { self.value = value }
        var binding: Binding<Value> { Binding(get: { self.value }, set: { self.value = $0 }) }
    }

    /// A parent that gives its content the model's binding, as an app's view does.
    struct Live<Value, Content: View>: View {
        let model: Model<Value>
        @ViewBuilder let content: (Binding<Value>) -> Content
        var body: some View { content(model.binding) }
    }

    func views(_ root: NSView?) -> [NSView] { root.map { [$0] + $0.subviews.flatMap { views($0) } } ?? [] }

    func fields(_ window: NSWindow) -> [NSTextField] {
        views(window.contentView).compactMap { $0 as? NSTextField }.filter(\.isEditable)
    }

    func enter(_ field: NSTextField, _ window: NSWindow) {
        XCTAssertTrue(window.makeFirstResponder(field))
        settle(window)
    }

    func replaceText(with text: String, in field: NSTextField, _ window: NSWindow) throws {
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        editor.selectAll(nil)
        editor.insertText(text, replacementRange: editor.selectedRange())
        settle(window)
    }

    func leave(_ window: NSWindow) {
        XCTAssertTrue(window.makeFirstResponder(nil))
        settle(window)
    }

    func show<V: View>(_ view: V, size: CGSize = CGSize(width: 420, height: 200)) -> NSWindow {
        host(view, size: size, cell: Self.cells[0])
    }

    private func resize(_ window: NSWindow, _ size: CGSize) {
        window.setContentSize(size)
        settle(window)
    }

    // MARK: Fields

    func testNumberFieldWritesOnlyWhatWasTyped() throws {
        let model = Model(1.23456)
        let window = show(Live(model: model) { LumenNumberField(value: $0, in: 0...100, step: 0.01, fractionDigits: 2) })
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first)
        enter(field, window)
        leave(window)
        XCTAssertEqual(model.writes, 0, "Passing through")
        XCTAssertEqual(model.value, 1.23456, "keeps what the field rounds for show")
        enter(field, window)
        model.value = 7.5
        settle(window)
        XCTAssertEqual(LumenNumberText.double(field.stringValue), 7.5, "An untouched field follows its value while focused")
        leave(window)
        XCTAssertEqual(model.writes, 1, "Only the outside change")
        enter(field, window)
        try replaceText(with: "42", in: field, window)
        model.value = 8
        settle(window)
        XCTAssertEqual(field.stringValue, "42", "Typing isn't replaced")
        leave(window)
        XCTAssertEqual(model.value, 42, "Leaving applies what was typed")
    }

    /// The value lives in the parent's `@State`, and the parent's body never reads it.
    private struct StateHost: View {
        @State private var decimal = 1.5
        @State private var whole = 3
        let expose: (Binding<Double>, Binding<Int>) -> Void
        var body: some View {
            VStack {
                LumenNumberField(value: $decimal, in: 0...100, step: 0.5, fractionDigits: 1)
                LumenNumberField(value: $whole, in: 0...100)
            }
            .onAppear { expose($decimal, $whole) }
        }
    }

    func testNumberFieldFollowsAChangeMadeElsewhere() throws {
        var decimal: Binding<Double>?, whole: Binding<Int>?
        let window = show(StateHost { decimal = $0; whole = $1 })
        defer { window.close() }
        XCTAssertEqual(fields(window).map { LumenNumberText.double($0.stringValue) }, [1.5, 3])
        decimal?.wrappedValue = 7.5
        whole?.wrappedValue = 9
        settle(window)
        XCTAssertEqual(fields(window).map { LumenNumberText.double($0.stringValue) }, [7.5, 9])
        let field = try XCTUnwrap(fields(window).first)
        enter(field, window)
        decimal?.wrappedValue = 8.5
        settle(window)
        XCTAssertEqual(LumenNumberText.double(field.stringValue), 8.5, "Also while an untouched field has the focus")
    }

    func testGroupedFieldTakesOneDigitMoreOrLess() throws {
        let model = Model(10_000)
        let window = show(Live(model: model) {
            LumenNumberField(value: $0, in: 0...9_999_999, step: 1, unit: "", minimumDigits: 7, usesGrouping: true)
        })
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first)
        XCTAssertGreaterThan(field.stringValue.count, 5, "It shows its grouping: \(field.stringValue)")
        enter(field, window)
        try replaceText(with: String(field.stringValue.dropLast()), in: field, window)
        leave(window)
        XCTAssertEqual(model.value, 1_000)
        enter(field, window)
        try replaceText(with: field.stringValue + "0", in: field, window)
        leave(window)
        XCTAssertEqual(model.value, 10_000)
    }

    func testSliderFieldWritesOnlyWhatWasTyped() throws {
        let model = Model(0.123456789)
        let window = show(Live(model: model) { LumenSlider(value: $0, in: 0...100, showsField: true) })
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first)
        enter(field, window)
        leave(window)
        XCTAssertEqual(model.writes, 0)
        enter(field, window)
        try replaceText(with: "12abc", in: field, window)
        leave(window)
        XCTAssertEqual(model.writes, 0, "Text that isn't a number changes nothing")
        enter(field, window)
        try replaceText(with: "12", in: field, window)
        leave(window)
        XCTAssertEqual(model.value, 12)
    }

    func testPermissionsFieldKeepsSpecialAndTypeBits() throws {
        let model = Model(0o104755)
        let window = show(Live(model: model) { LumenPermissionsGrid(mode: $0) })
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first)
        enter(field, window)
        leave(window)
        XCTAssertEqual(model.writes, 0)
        XCTAssertEqual(model.value, 0o104755)
        enter(field, window)
        try replaceText(with: "0600", in: field, window)
        leave(window)
        XCTAssertEqual(model.value, 0o100600, "Typing sets the shown digits and keeps the file's type")
    }

    func testTokenFieldAndListEditorKeepTextWhenLeft() throws {
        let tokens = Model(["swift"])
        var window = show(Live(model: tokens) { LumenTokenField(tokens: $0) })
        enter(try XCTUnwrap(fields(window).first), window)
        try replaceText(with: "appkit", in: try XCTUnwrap(fields(window).first), window)
        leave(window)
        XCTAssertEqual(tokens.value, ["swift", "appkit"])
        window.close()

        let items = Model(["*.o"])
        window = show(Live(model: items) { LumenListEditor(items: $0) })
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first)
        enter(field, window)
        try replaceText(with: "*.log", in: field, window)
        leave(window)
        XCTAssertEqual(items.value, ["*.o", "*.log"])
        XCTAssertEqual(field.stringValue, "")
        enter(field, window)
        try replaceText(with: "*.o", in: field, window)
        leave(window)
        XCTAssertEqual(items.value, ["*.o", "*.log"])
        XCTAssertEqual(field.stringValue, "*.o", "A duplicate stays to be corrected")
    }

    func click(_ point: CGPoint, in window: NSWindow) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)))
        }
        settle(window)
    }

    /// Leaving the Add field for a row must not move the selection off the row that was clicked.
    func testDeleteRemovesTheRowThatWasClickedWithADuplicateStillTyped() throws {
        for typed in ["", "*.o"] {
            let items = Model(["*.o", "*.log"])
            let window = show(Live(model: items) { LumenListEditor(items: $0) })
            defer { window.close() }
            let field = try XCTUnwrap(fields(window).first)
            enter(field, window)
            if !typed.isEmpty { try replaceText(with: typed, in: field, window) }
            let add = field.convert(CGPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil)
            // The last row, "*.log", is one row above the Add field.
            try click(CGPoint(x: add.x, y: add.y + LumenMetrics.standard.layout.rowHeightRegular), in: window)
            let delete = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: "\u{7F}", charactersIgnoringModifiers: "\u{7F}",
                isARepeat: false, keyCode: 51))
            window.sendEvent(delete)
            settle(window)
            XCTAssertEqual(items.value, ["*.o"], "With ‘\(typed)’ in the Add field")
        }
    }

    func testLogConsoleForgetsSelectedLinesThatAreGone() {
        let lines = (0..<4).map { LumenLogEntry(date: .now, source: "app", message: "\($0)") }
        let selected: Set = [lines[0].id, lines[3].id]
        XCTAssertEqual(LumenLogConsole.selection(selected, among: lines), selected)
        XCTAssertEqual(LumenLogConsole.selection(selected, among: Array(lines.dropFirst())), [lines[3].id])
        XCTAssertEqual(LumenLogConsole.selection(selected, among: []), [])
    }

    // MARK: Content that starts to scroll

    /// Reports each time its state starts over.
    private struct Probe: View {
        let height: Model<CGFloat>
        let made: (UUID) -> Void
        @State private var id = UUID()
        @State private var text = ""
        var body: some View {
            VStack(alignment: .leading) {
                TextField("Name", text: $text)
                Color.clear.frame(width: 50, height: height.value)
            }
            .onAppear { made(id) }
            .onChange(of: id) { _, id in made(id) }
        }
    }

    /// Grows the content past its container and back with a field focused and half-typed.
    private func assertKeepsState<V: View>(_ name: String, size: CGSize, @ViewBuilder _ container: (Probe) -> V) throws {
        let height = Model<CGFloat>(20)
        var made: [UUID] = []
        let window = show(container(Probe(height: height) { made.append($0) }), size: size)
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first, name)
        enter(field, window)
        try replaceText(with: "half-typed", in: field, window)
        for next in [900, 20] as [CGFloat] {
            height.value = next
            settle(window)
            XCTAssertTrue(fields(window).contains(field), "\(name): the same field at \(next)")
            XCTAssertNotNil(field.currentEditor(), "\(name): still focused at \(next)")
            XCTAssertEqual(field.stringValue, "half-typed", "\(name) at \(next)")
            let scrolls = views(window.contentView).compactMap { $0 as? NSScrollView }
                .contains { ($0.documentView?.frame.height ?? 0) > $0.contentView.bounds.height + 1 }
            XCTAssertEqual(scrolls, next == 900, "\(name): scrolls only when it has to")
        }
        XCTAssertEqual(Set(made).count, 1, name)
    }

    func testContentKeepsItsStateWhenItStartsToScroll() throws {
        try assertKeepsState("Sheet", size: CGSize(width: 420, height: 360)) { probe in
            LumenSheet("Edit", systemImage: "pencil", onCancel: {}, primary: LumenBarAction("Save") {}) { probe }
        }
        try assertKeepsState("Wizard", size: CGSize(width: 760, height: 520)) { probe in
            LumenWizardWindow(pages: [.init(id: "a", title: "Start"), .init(id: "b", title: "End")], current: .constant(0),
                              onCancel: {}, onFinish: {}) { _ in probe }
        }
        try assertKeepsState("Stacked pane", size: CGSize(width: 300, height: 320)) { probe in
            LumenStackedSidebar([LumenStackedPane(id: "a", title: "Outline", systemImage: "list.bullet") { probe }],
                              collapsed: .constant([]))
        }
        try assertKeepsState("Floating surface", size: CGSize(width: 420, height: 360)) { probe in
            LumenFloatingViewport(maximumHeight: 300) { probe }
        }
    }

    /// A sheet is as tall as its content, and gets shorter again.
    func testSheetHeightFollowsItsContentBothWays() {
        let height = Model<CGFloat>(40)
        let host = NSHostingView(rootView: LumenSheet("Edit", systemImage: "pencil", onCancel: {},
                                                      primary: LumenBarAction("Save") {}) {
            Probe(height: height) { _ in }
        }.frame(width: 420).lumenPaletteRoot())
        host.sizingOptions = [.intrinsicContentSize]
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 420, height: 300),
                                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        /// Sized to its ideal each time, as a sheet is.
        func ideal(_ content: CGFloat) -> CGFloat {
            height.value = content
            settle(window)
            resize(window, CGSize(width: 420, height: host.intrinsicContentSize.height))
            return host.intrinsicContentSize.height
        }
        let short = ideal(40), tall = ideal(240), again = ideal(40)
        XCTAssertEqual(tall - short, 200, accuracy: 2)
        XCTAssertEqual(again, short, accuracy: 1)
    }

    func testLogFilterFieldKeepsTypingWhileTheBarIsResized() throws {
        let query = Model("")
        let window = show(LumenLogFilterBar(sources: ["app", "network"], source: .constant(nil), query: query.binding,
                                            filter: .constant(.all), onClear: {}), size: CGSize(width: 900, height: 200))
        defer { window.close() }
        let field = try XCTUnwrap(fields(window).first)
        enter(field, window)   // a filter field hands back the first focus a window gives it
        enter(field, window)
        try replaceText(with: "timeout", in: field, window)
        var tops: Set<Int> = []
        for width: CGFloat in [900, 480, 420, 240, 900] {
            resize(window, CGSize(width: width, height: 200))
            XCTAssertTrue(fields(window).first === field, "width \(width)")
            XCTAssertNotNil(field.currentEditor(), "width \(width)")
            let frame = field.convert(field.bounds, to: nil)
            XCTAssertLessThanOrEqual(frame.maxX, width, "width \(width)")
            tops.insert(Int(frame.maxY))
        }
        XCTAssertGreaterThan(tops.count, 1, "The narrow bar stacked its rows")
        XCTAssertEqual(query.value, "timeout")
    }
}
