import AppKit
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// What a click does to a selection of several rows, as measured on `NSTableView` (macOS 27.4).
final class LumenRowSelectionTests: XCTestCase {
    private let rows = Array(0..<12)

    /// "⌘3=1,3": after a ⌘-click on row 3, rows 1 and 3 are selected.
    private func check(_ steps: String, from selected: Set<Int> = [], line: UInt = #line) throws {
        var selection = LumenRowSelection<Int>()
        selection.adopt(selected)
        for step in steps.split(separator: " ") {
            let parts = step.split(separator: "=", omittingEmptySubsequences: false)
            let row = try XCTUnwrap(Int(parts[0].drop { !$0.isNumber }))
            selection.click(row, step.hasPrefix("⌘") ? .toggle : step.hasPrefix("⇧") ? .extend : .plain, in: rows)
            XCTAssertEqual(selection.selected.sorted(), parts[1].split(separator: ",").compactMap { Int($0) }, "\(step) of \(steps)", line: line)
        }
    }

    func testClicksSelectAsTheyDoInTheSystemsTables() throws {
        try check("2=2 ⇧5=2,3,4,5 ⇧3=2,3 ⇧1=1,2")
        try check("1=1 ⌘3=1,3 ⌘8=1,3,8 ⇧10=1,3,8,9,10 ⇧9=1,3,8,9 ⇧6=1,3,6,7,8")
        try check("2=2 ⇧5=2,3,4,5 ⌘4=2,3,5 ⇧7=2,3,5,6,7")
        try check("2=2 ⌘6=2,6 ⌘6=2 ⇧8=2,3,4,5,6,7,8")
        try check("2=2 ⇧4=2,3,4 ⌘8=2,3,4,8 ⌘6=2,3,4,6,8")
        try check("⇧5=0,1,2,3,4,5 ⇧7=0,1,2,3,4,5,6,7")
        try check("2=2 ⌘2= ⇧4=0,1,2,3,4")
        try check("3=3 ⌘6=3,6 ⇧1=1,2,3,4,5,6 ⇧8=6,7,8")
    }

    func testTheRangeStartsAtTheNextSelectedRowWhenItsStartIsTakenOut() throws {
        try check("2=2 ⌘5=2,5 ⌘10=2,5,10 ⌘5=2,10 ⇧7=2,7,8,9,10")
        try check("2=2 ⌘8=2,8 ⌘10=2,8,10 ⌘8=2,10 ⇧5=2,5,6,7,8,9,10")
        try check("1=1 ⌘4=1,4 ⌘10=1,4,10 ⌘10=1,4 ⇧7=1,4,5,6,7")
        try check("1=1 ⌘4=1,4 ⌘10=1,4,10 ⌘1=4,10 ⇧7=4,5,6,7,10")
        try check("4=4 ⌘8=4,8 ⌘11=4,8,11 ⌘8=4,11 ⇧9=4,9,10,11")
    }

    func testARangeFromASelectionTheAppMadeStartsAtItsLastRow() throws {
        try check("⇧8=5,6,7,8", from: [5])
        try check("⇧8=3,6,7,8", from: [3, 6])
        try check("⇧1=1,2,3,4,5,6", from: [3, 6])
        try check("⇧5=3,5,6,7,8,9", from: [3, 9])
    }

    func testRowsThatAreGoneLeaveWithTheNextClick() throws {
        try check("⌘5=2,5", from: [2, 40, 41])
        try check("⇧5=2,3,4,5", from: [2, 40, 41])
        try check("⌘5=5", from: [40, 41])
        try check("⇧1=0,1", from: [40])
    }

    func testNeighboursFormOneBlock() {
        let blocks = LumenSelectionBlocks([0, 1, 4, 6, 7, 8, 99], in: rows)
        XCTAssertEqual(blocks.joinsAbove, [1, 7, 8])
        XCTAssertEqual(blocks.joinsBelow, [0, 6, 7])
        XCTAssertEqual(blocks.hidesLine, [1, 2, 4, 5, 6, 7, 8, 9], "The line under the header stays above row 0")
        XCTAssertEqual(blocks.count, 6)
        let one = LumenSelectionBlocks([3], in: rows)
        XCTAssertEqual(one.hidesLine, [3, 4])
        XCTAssertTrue(one.joinsAbove.isEmpty && one.joinsBelow.isEmpty)

        // While rows are held, the ones left have their lines, but for next to a selected row that stays.
        XCTAssertEqual(LumenSelectionBlocks([3], held: [3], in: rows).hidesLine, [3])
        XCTAssertEqual(LumenSelectionBlocks([2, 3, 5], held: [2, 3, 5], in: rows).hidesLine, [2, 3, 5])
        XCTAssertEqual(LumenSelectionBlocks([2, 3, 5], held: [2, 3, 5], in: rows).joinsAbove, [3])
        XCTAssertEqual(LumenSelectionBlocks([3], held: [4], in: rows).hidesLine, [3, 4, 5])
    }
}

/// What a list does with clicks over time, with the clock in the test's hands.
@MainActor
final class LumenRowClicksTests: XCTestCase {
    typealias Model<Value> = LumenStateKeepingTests.Model<Value>

    private let selected = Model<Set<Int>>([])
    private var opened: [Set<Int>] = []
    private var toggled: [Int] = []
    private let clicks = LumenRowClicks<Int>()
    private var selection: LumenListSelection<Int> { LumenListSelection(selected.binding) }
    private var opens: LumenRowActions<Int> { LumenRowActions(open: { self.opened.append($0) }) }

    override func setUp() async throws { clicks.order = { Array(0..<12) } }

    private func click(_ row: Int, at time: TimeInterval, x: CGFloat = 20, interval: TimeInterval = 0.5, _ actions: LumenRowActions<Int>? = nil) {
        clicks.click(row, at: CGPoint(x: x, y: 5), time: time, interval: interval, selection: selection, actions: actions ?? opens)
    }

    func testTwoClicksInOnePlaceOpenTheRow() {
        click(3, at: 10)
        click(3, at: 10.3)
        XCTAssertEqual(opened, [[3]])
        click(3, at: 10.5)
        XCTAssertEqual(opened, [[3]], "A third click starts over")
        click(4, at: 10.6)
        click(4, at: 11.2)
        XCTAssertEqual(opened, [[3]], "Too slow")
        click(5, at: 12)
        click(5, at: 12.2, x: 200)
        XCTAssertEqual(opened, [[3]], "Two places in one row")
        click(5, at: 13)
        click(6, at: 13.1)
        XCTAssertEqual(opened, [[3]], "Two rows")
        XCTAssertEqual(selected.value, [6])
    }

    func testADoubleClickOnTheSelectionOpensAllOfItAndOneBesideItOnlyItsRow() {
        selected.value = [2, 3, 5, 77]
        click(3, at: 10)
        XCTAssertEqual(selected.value, [2, 3, 5, 77], "A second click may still come")
        click(3, at: 10.2)
        XCTAssertEqual(opened, [[2, 3, 5]], "Without the row that is gone")
        XCTAssertFalse(clicks.isWaiting)
        click(8, at: 11)
        click(8, at: 11.2)
        XCTAssertEqual(opened.last, [8])
        XCTAssertEqual(selected.value, [8])
    }

    func testAClickOnTheSelectionLeavesOnlyItsRowOnceNoSecondClickCanCome() async throws {
        selected.value = [2, 3, 5]
        click(3, at: 10, LumenRowActions())
        XCTAssertEqual(selected.value, [3], "Nothing opens, so there is nothing to wait for")
        selected.value = [2, 3, 5]
        click(3, at: 20, interval: 0.05)
        XCTAssertEqual(selected.value, [2, 3, 5])
        try await Task.sleep(for: .seconds(0.3))
        XCTAssertEqual(selected.value, [3])
    }

    /// The app was busy, so the wait was over before it got to the second click of a double-click.
    func testADoubleClickThatIsHandledLateStillOpensTheWholeSelection() async throws {
        selected.value = [2, 3, 5]
        click(3, at: 10, interval: 0.05)
        try await Task.sleep(for: .seconds(0.3))
        XCTAssertEqual(selected.value, [3])
        click(3, at: 10.04, interval: 0.05)
        XCTAssertEqual(opened, [[2, 3, 5]])
        XCTAssertEqual(selected.value, [2, 3, 5])

        click(3, at: 20, interval: 0.05)
        try await Task.sleep(for: .seconds(0.3))
        selected.value = [3, 9]
        click(3, at: 20.04, interval: 0.05)
        XCTAssertEqual(opened.last, [3, 9], "Not what the app has selected since")
    }

    func testAClicksTimeIsTheMouseButtons() throws {
        func event(_ type: NSEvent.EventType, _ time: TimeInterval) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(with: type, location: .zero, modifierFlags: [], timestamp: time, windowNumber: 0,
                                             context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
        }
        XCTAssertEqual(LumenRowClicks<Int>.time(of: try event(.leftMouseUp, 98), after: nil, now: 100), 98)
        XCTAssertEqual(LumenRowClicks<Int>.time(of: try event(.leftMouseUp, 98), after: 97.8, now: 100), 98)
        XCTAssertEqual(LumenRowClicks<Int>.time(of: try event(.leftMouseUp, 98), after: 98, now: 100), 100, "An event that a click has had")
        XCTAssertEqual(LumenRowClicks<Int>.time(of: try event(.leftMouseUp, 0), after: nil, now: 100), 100, "An event without a time")
        XCTAssertEqual(LumenRowClicks<Int>.time(of: try event(.leftMouseUp, 101), after: nil, now: 100), 100)
        XCTAssertEqual(LumenRowClicks<Int>.time(of: try event(.mouseMoved, 98), after: nil, now: 100), 100)
        XCTAssertEqual(LumenRowClicks<Int>.time(of: nil, after: nil, now: 100), 100)
    }

    /// Each of these comes before the wait is over, and what it did stays.
    func testEverythingElseThatHappensEndsTheWait() async throws {
        let events: [(String, Set<Int>, () -> Void)] = [
            ("a click on another selected row", [5], { self.click(5, at: 10.1, interval: 0.05) }),
            ("a ⌘-click", [2, 5], { self.clicks.click(3, .toggle, selection: self.selection) }),
            ("a ⇧-click", [2, 3, 5, 6, 7], { self.clicks.click(7, .extend, selection: self.selection) }),
            ("the menu", [2, 3, 5], { self.clicks.pressForMenu(2, selection: self.selection) }),
            ("a click below the rows", [], { self.clicks.clear(self.selection) }),
            ("the app", [9], { self.selected.value = [9] }),
            ("the list going away", [2, 3, 5], { self.clicks.forget() }),
            ("the row going away", [2, 3, 5], { self.clicks.order = { [2, 5] } }),
        ]
        for (name, expected, event) in events {
            clicks.forget()
            clicks.order = { Array(0..<12) }
            selected.value = [2, 3, 5]
            clicks.press()   // the button goes down first, as before every click
            click(3, at: 10, interval: 0.05)
            XCTAssertTrue(clicks.isWaiting, name)
            event()
            try await Task.sleep(for: .seconds(0.2))
            XCTAssertEqual(selected.value, expected, name)
        }
    }

    func testWhereNothingOpensADoubleClickTogglesItsRowOnly() {
        let toggles = LumenRowActions<Int>(toggle: { self.toggled.append($0) })
        selected.value = [2, 3]
        click(3, at: 10, toggles)
        XCTAssertEqual(selected.value, [3])
        click(3, at: 10.2, toggles)
        XCTAssertEqual(toggled, [3])
        click(4, at: 11, toggles)
        clicks.forget()   // a click on the row's chevron
        click(4, at: 11.2, toggles)
        XCTAssertEqual(toggled, [3], "Two clicks with another between them")
    }

    func testTheMenusRowsAreTheSelectionOrTheRowAlone() {
        selected.value = [2, 3, 77]
        XCTAssertEqual(clicks.targets(3, selection), [2, 3])
        XCTAssertEqual(clicks.targets(8, selection), [8])
        clicks.pressForMenu(3, selection: selection)
        XCTAssertEqual(selected.value, [2, 3, 77], "A right-click on the selection keeps it")
        click(3, at: 9)
        XCTAssertFalse(clicks.isWaiting, "The click that opened the menu isn't one on the row")
        clicks.pressForMenu(8, selection: selection)
        XCTAssertEqual(selected.value, [8])
        selected.value = [7, 8]
        click(8, at: 10)
        XCTAssertFalse(clicks.isWaiting, "Nor is it when it selected the row")
        click(8, at: 11)
        XCTAssertTrue(clicks.isWaiting)
        clicks.forget()
    }

    func testAListWithOneSelectedRowAlwaysSelectsTheClickedOne() {
        let one = Model<Int?>(nil)
        let selection = LumenListSelection(one.binding)
        clicks.click(4, at: .zero, time: 1, interval: 0.5, selection: selection, actions: opens)
        XCTAssertEqual(one.value, 4)
        clicks.click(4, at: .zero, time: 1.1, interval: 0.5, selection: selection, actions: opens)
        XCTAssertEqual(opened, [[4]])
        clicks.pressForMenu(6, selection: selection)
        XCTAssertEqual(one.value, 6)
    }
}

/// Real events in a window nobody sees.
@MainActor class LumenRowListCase: LumenTextDefectCase {
    typealias Model<Value> = LumenStateKeepingTests.Model<Value>
    typealias Live<Value, Content: View> = LumenStateKeepingTests.Live<Value, Content>

    func show<V: View>(_ view: V, size: CGSize = CGSize(width: 420, height: 300)) -> NSWindow {
        host(view, size: size, cell: Self.cells[0])
    }

    /// Clicks `times` times. Coordinates run from the top left corner of the window's content. Settling takes longer
    /// than a double-click may, so without it the next click comes in time to be the second one.
    func click(_ x: CGFloat, _ y: CGFloat, _ flags: NSEvent.ModifierFlags = [], times: Int = 1, settles: Bool = true,
               in window: NSWindow) throws {
        for count in 1...times {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(try event(type, x, y, flags, count: count, in: window))
            }
        }
        if settles { settle(window) }
    }

    func event(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, _ flags: NSEvent.ModifierFlags = [], count: Int = 1,
               in window: NSWindow) throws -> NSEvent {
        let height = try XCTUnwrap(window.contentView).bounds.height
        return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: height - y), modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0,
            clickCount: count, pressure: type == .leftMouseDown ? 1 : 0))
    }
}

@MainActor
final class LumenTableSelectionTests: LumenRowListCase {
    private struct Row: Identifiable { let id: Int }
    private var rows: [Row] { (0..<5).map { Row(id: $0) } }

    /// Reports where its content is, but not from the hidden copy that a table measures.
    private struct Place: ViewModifier {
        let name: String
        let report: (String, CGRect) -> Void
        @Environment(\.lumenTableMeasuring) private var isMeasuredCopy
        func body(content: Content) -> some View {
            content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !isMeasuredCopy { report(name, $0) } }
        }
    }

    private var opened: [Set<Int>] = []
    private var pressed: [String] = []
    private var places: [String: CGRect] = [:]
    private func columns() -> [LumenTableColumn<Row>] {
        [.text("Name") { "Row \($0.id)" },
         LumenTableColumn("Action", width: 120) { row in
             HStack {
                 Button { self.pressed.append("button \(row.id)") } label: { Color.gray.frame(width: 30, height: 14) }
                     .buttonStyle(.plain).modifier(Place(name: "button \(row.id)") { self.places[$0] = $1 })
                 Color.gray.frame(width: 30, height: 14).onTapGesture { self.pressed.append("tap \(row.id)") }
                     .modifier(Place(name: "tap \(row.id)") { self.places[$0] = $1 })
             }
         }]
    }

    /// The middle of a row, from the button in it.
    private func y(_ row: Int) -> CGFloat { places["button \(row)"]?.midY ?? .nan }

    private func table(_ selection: Binding<Set<Int>>) -> LumenTable<Row> {
        LumenTable(rows, selection: selection, columns: columns()).onOpen { self.opened.append($0) }
    }

    func testClicksWithKeysSelectSeveralRows() throws {
        let model = Model<Set<Int>>([])
        let window = show(Live(model: model) { self.table($0) })
        defer { window.close() }
        try click(40, y(1), in: window)
        XCTAssertEqual(model.value, [1])
        try click(40, y(3), .command, in: window)
        XCTAssertEqual(model.value, [1, 3])
        try click(40, y(3), .command, in: window)
        XCTAssertEqual(model.value, [1])
        try click(40, y(3), .shift, in: window)
        XCTAssertEqual(model.value, [1, 2, 3])
        try click(40, y(4), [.command, .shift], in: window)
        XCTAssertEqual(model.value, [1, 2, 3, 4])
        XCTAssertEqual(opened, [])
        try click(40, y(2), times: 2, in: window)
        XCTAssertEqual(opened, [[1, 2, 3, 4]])
        try click(40, y(0), times: 2, in: window)
        XCTAssertEqual(opened.last, [0])
    }

    /// A row takes its clicks from edge to edge and up to its neighbours; only below the last is there room.
    func testOnlyAClickBelowTheRowsClearsTheSelection() throws {
        let model = Model<Set<Int>>([2])
        let window = show(Live(model: model) { self.table($0).padding(.horizontal, 20) })
        defer { window.close() }
        try click(40, 280, in: window)
        XCTAssertEqual(model.value, [], "Also one row")
        for (x, name) in [(CGFloat(21), "leading edge"), (398, "trailing edge")] {
            try click(200, y(4), in: window)   // or two of these would be a double-click
            model.value = [0, 1]
            try click(x, y(2), in: window)
            XCTAssertEqual(model.value, [2], name)
        }
        model.value = [0, 1]
        try click(40, (y(2) + y(3)) / 2, in: window)
        XCTAssertTrue(model.value == [2] || model.value == [3], "The line between two rows: \(model.value)")
        model.value = [0, 1]
        try click(40, 280, .command, in: window)
        XCTAssertEqual(model.value, [])
    }

    /// A click on a control right after one on its row is no double-click, and keys don't take it away.
    func testWhatIsInACellKeepsItsClicks() throws {
        let model = Model<Set<Int>>([])
        let window = show(Live(model: model) { self.table($0) })
        defer { window.close() }
        for name in ["button", "tap"] {
            let x = try XCTUnwrap(places["\(name) 1"]).midX
            pressed = []
            try click(40, y(1), in: window)
            try click(x, y(1), in: window)
            try click(x, y(2), .command, in: window)
            XCTAssertEqual(pressed, ["\(name) 1", "\(name) 2"])
            XCTAssertEqual(opened, [], name)
            XCTAssertEqual(model.value, [1], name)
        }
    }

    /// Also in tables that select one row, and on nothing else than before.
    func testATableWithOneSelectedRowIgnoresKeysAndRoomBelow() throws {
        let model = Model<Int?>(nil)
        let window = show(Live(model: model) { LumenTable(self.rows, selection: $0, columns: self.columns()).onOpen { self.opened.append($0) } })
        defer { window.close() }
        try click(40, y(1), in: window)
        try click(40, y(3), .command, in: window)
        XCTAssertEqual(model.value, 3)
        try click(40, y(3), .command, in: window)
        XCTAssertEqual(model.value, 3)
        try click(40, 280, in: window)
        XCTAssertEqual(model.value, 3)
        opened = []
        try click(40, y(2), times: 2, in: window)
        XCTAssertEqual(opened, [[2]])
    }

    /// Asks for a menu where AppKit would, writes down its items, and opens nothing.
    private final class MenuHost<Content: View>: NSHostingView<Content> {
        var menus: [[String]] = []
        var selectionThen: (() -> Set<Int>)?
        var selections: [Set<Int>] = []
        override func menu(for event: NSEvent) -> NSMenu? {
            menus.append(super.menu(for: event)?.items.map(\.title) ?? [])
            if let selectionThen { selections.append(selectionThen()) }
            return nil
        }
    }

    func testARightClickSelectsItsRowAndTheMenuIsForTheSelection() throws {
        for disabled in [false, true] {
            let model = Model<Set<Int>>([1, 2])
            var built = 0
            let window = show(Color.clear)
            defer { window.close() }
            let hosting = MenuHost(rootView: Live(model: model) { selection in
                self.table(selection).rowMenu { rows in
                    let _ = built += 1
                    Button(String("Open \(rows.sorted())")) {}
                    Button("Delete") {}
                }.disabled(disabled)
            }.lumenPaletteRoot())
            hosting.selectionThen = { model.value }
            hosting.sizingOptions = []
            window.contentView = hosting
            settle(window)
            XCTAssertEqual(built, 0, "The app's menu is built for a click, not for each row that draws")
            window.sendEvent(try event(.rightMouseDown, 40, y(2), in: window))
            window.sendEvent(try event(.rightMouseUp, 40, y(2), in: window))
            settle(window)
            // As long as a click on a selected row waits before it selects that row alone.
            RunLoop.current.run(until: Date().addingTimeInterval(NSEvent.doubleClickInterval + 0.2))
            XCTAssertEqual(model.value, [1, 2])
            window.sendEvent(try event(.rightMouseDown, 40, y(4), in: window))
            window.sendEvent(try event(.rightMouseUp, 40, y(4), in: window))
            settle(window)
            if disabled {
                XCTAssertEqual(model.value, [1, 2], "disabled")
            } else {
                XCTAssertEqual(hosting.menus, [["Open [1, 2]", "Delete"], ["Open [4]", "Delete"]])
                XCTAssertEqual(hosting.selections, [[1, 2], [4]], "Selected before the menu shows")
                XCTAssertEqual(model.value, [4])
            }
        }
    }

    func testFooterButtonsNeedRowsThatAreThere() throws {
        var removed = 0, edited = 0
        let model = Model<Set<Int>>([])
        let window = show(Live(model: model) { selection in
            LumenTable(self.rows, selection: selection, footer: LumenTableFooter(onRemove: { removed += 1 }, onEdit: { edited += 1 }),
                       columns: self.columns())
        })
        defer { window.close() }
        let bar = 300 - LumenMetrics.standard.layout.subheaderHeight / 2
        for (selected, canRemove, canEdit) in [([], false, false), ([1], true, true), ([1, 2], true, false), ([77], false, false),
                                               ([1, 77], true, false)] as [(Set<Int>, Bool, Bool)] {
            model.value = selected
            settle(window)
            removed = 0
            edited = 0
            try click(16, bar, in: window)
            try click(46, bar, in: window)
            XCTAssertEqual([removed, edited], [canRemove ? 1 : 0, canEdit ? 1 : 0], "\(selected.sorted())")
        }
    }
}
