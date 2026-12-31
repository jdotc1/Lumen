import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// Where dragged rows go, in tables, outlines and source lists. SwiftUI does the drag itself.
@MainActor final class LumenRowMovesTests: XCTestCase {
    private struct Node: Identifiable, Equatable {
        let id: String
        var children: [Node]?
        init(_ id: String, _ children: [Node]? = nil) {
            self.id = id
            self.children = children
        }
        var outline: String { id + (children.map { "(" + $0.map(\.outline).joined(separator: " ") + ")" } ?? "") }
    }

    private struct Row: Identifiable { let id: Int }

    private let roots = [Node("a", [Node("a1"), Node("a2")]), Node("b", [Node("b1")]), Node("c"), Node("d", [])]

    private func move(_ ids: Set<String>, before: String?, levels: Int = 0, expanded: Set<String> = ["a", "b"]) -> LumenListMove<String>? {
        LumenRowMoves.move(ids, before: before, levels: levels, rows: LumenOutlineTree.rows(roots, children: \.children, expanded: expanded),
                           roots: roots, children: \.children)
    }

    private func result(_ ids: Set<String>, before: String?, levels: Int = 0, expanded: Set<String> = ["a", "b"]) -> String? {
        move(ids, before: before, levels: levels, expanded: expanded).map { $0.applied(to: roots, children: \.children).map(\.outline).joined(separator: " ") }
    }

    func testAnOutlineRowGoesInFrontOfTheOneItWasDroppedOn() {
        XCTAssertEqual(result(["a2"], before: "a1"), "a(a2 a1) b(b1) c d()")
        XCTAssertEqual(result(["b1"], before: "a2"), "a(a1 b1 a2) b() c d()", "into another group")
        XCTAssertEqual(result(["c"], before: "a"), "c a(a1 a2) b(b1) d()")
        XCTAssertEqual(result(["b1"], before: "a"), "b1 a(a1 a2) b() c d()", "out of every group")
        XCTAssertEqual(result(["a"], before: nil), "b(b1) c d() a(a1 a2)", "a group with what is in it")
    }

    func testBelowTheLastRowOfAGroupItsOwnRowsStayInIt() {
        XCTAssertEqual(result(["a1"], before: "b"), "a(a2 a1) b(b1) c d()")
        XCTAssertEqual(result(["c"], before: "b"), "a(a1 a2) c b(b1) d()", "a row from elsewhere goes between the groups")
    }

    func testRightBelowAnOpenEmptyGroupRowsGoIntoIt() {
        let open: Set<String> = ["a", "b", "d"]
        XCTAssertEqual(result(["c"], before: nil, expanded: open), "a(a1 a2) b(b1) d(c)")
        XCTAssertEqual(result(["a1", "c"], before: nil, expanded: open), "a(a2) b(b1) d(a1 c)")
        XCTAssertNil(move(["d"], before: nil, expanded: open), "not into itself")
        XCTAssertEqual(result(["c"], before: nil), "a(a1 a2) b(b1) d() c", "a closed one takes nothing")
        // Let go where it was, a row stays there.
        let roots = [Node("d", []), Node("e"), Node("c")], rows = LumenOutlineTree.rows(roots, children: \.children, expanded: ["d"])
        XCTAssertNil(LumenRowMoves.move(["e"], before: "e", rows: rows, roots: roots, children: \.children))
        XCTAssertNil(LumenRowMoves.move(["e"], before: "c", rows: rows, roots: roots, children: \.children))
        XCTAssertEqual(LumenRowMoves.move(["c"], before: "e", rows: rows, roots: roots, children: \.children),
                       LumenListMove(ids: ["c"], group: "d", before: nil))
    }

    func testThePointerGoingToTheSideChoosesTheLevel() {
        XCTAssertEqual(result(["a1"], before: "b", levels: -1), "a(a2) a1 b(b1) c d()", "out of its group")
        XCTAssertEqual(result(["a2"], before: "b", levels: -1), "a(a1) a2 b(b1) c d()", "the last row, let go where it was")
        XCTAssertEqual(result(["b1"], before: "c", levels: -1), "a(a1 a2) b() b1 c d()", "the only row of a group")
        XCTAssertEqual(result(["c"], before: "b", levels: 1), "a(a1 a2 c) b(b1) d()", "into the group above")
        XCTAssertEqual(result(["c"], before: "b", levels: 7), "a(a1 a2 c) b(b1) d()", "no further in than there is a group")
        XCTAssertEqual(result(["a1"], before: "b", levels: -7), "a(a2) a1 b(b1) c d()")
        XCTAssertEqual(result(["c"], before: "a2", levels: -1), "a(a1 c a2) b(b1) d()", "between two rows of a group there is no other")
        XCTAssertEqual(result(["b1"], before: "a", levels: 1), "b1 a(a1 a2) b() c d()", "nothing is above the first row")
        XCTAssertNil(move(["a"], before: "b", levels: 1), "not into itself")
        // An open empty group right above the row, which is let go where it was, or taken elsewhere past it.
        let roots = [Node("d", []), Node("e"), Node("c")], rows = LumenOutlineTree.rows(roots, children: \.children, expanded: ["d"])
        for before in ["e", "c"] {
            XCTAssertEqual(LumenRowMoves.move(["e"], before: before, levels: 1, rows: rows, roots: roots, children: \.children),
                           LumenListMove(ids: ["e"], group: "d", before: nil))
        }
        XCTAssertEqual(LumenRowMoves.move(["c"], before: "e", levels: -1, rows: rows, roots: roots, children: \.children),
                       LumenListMove(ids: ["c"], group: nil, before: "e"))
    }

    /// The level that is marked during a drag is the one the drop takes.
    func testTheMarkedLevelIsTheOneTheDropTakes() {
        let rows = LumenOutlineTree.rows(roots, children: \.children, expanded: ["a", "b"])
        func level(_ ids: Set<String>, _ before: String?, _ levels: Int = 0) -> Int? {
            LumenRowMoves.level(of: ids, before: before, rows: rows) { move($0, before: $1, levels: levels) }
        }
        XCTAssertEqual(level(["c"], "b"), 0)
        XCTAssertEqual(level(["c"], "b", 1), 1, "into the group above")
        XCTAssertEqual(level(["a1"], "b"), 1)
        XCTAssertEqual(level(["a1"], "b", -1), 0, "out of its group")
        XCTAssertEqual(level(["a1"], "a2"), 1, "it stays where it is")
        XCTAssertNil(level(["a"], "a2"), "a gap inside the group on the move")
        XCTAssertNil(level(["gone"], "c"))
    }

    /// The gap is read from where the rows stand, as a recorded drag of the last row up to the third had them.
    func testTheGapIsWhereTheRowsMakeRoom() {
        let ids = ["a", "b", "c", "d", "e"]
        func gap(_ tops: [CGFloat?], dragging: Set<String> = ["e"]) -> String? {
            let places = LumenRowPlaces<String>()
            places.height = 135
            for (id, top) in zip(ids, tops) { places.rows[id] = top.map { $0...($0 + 27) } }
            return places.gap(for: dragging, in: ids).map { $0.before ?? "end" }
        }
        XCTAssertEqual(gap([0, 27, 54, 81, 108]), "end", "just picked up")
        XCTAssertEqual(gap([0, 27, 54, 108, 108]), "d")
        XCTAssertEqual(gap([0, 27, 64, 108, 108]), "d", "on its way")
        XCTAssertEqual(gap([0, 27, 75, 108, 108]), "c")
        XCTAssertEqual(gap([27, 54, 81, 108, 108]), "a")
        XCTAssertEqual(gap([0, 0, 27, 81, 108], dragging: ["a"]), "d", "a row from the top")
        XCTAssertEqual(gap([0, 27, 54, 108, nil]), "d", "the held row's own place is out of sight")
        XCTAssertNil(gap([0, 27, 54, 81, 108], dragging: []))
        XCTAssertNil(gap([nil, nil, 81, 108, 108]), "it may be further up, out of sight")
    }

    /// Rows report where they really stand, also when something else than a drag keeps them apart, and no longer
    /// once they are gone.
    func testRowsReportTheirPlaces() {
        let places = LumenRowPlaces<String>()
        func list(_ ids: [String]) -> some View {
            VStack(spacing: 0) {
                ForEach(ids, id: \.self) { id in
                    Color.clear.frame(height: 20).modifier(LumenRowPlace(places: places, id: id)).padding(.top, id == "b" ? 20 : 0)
                }
            }
            .modifier(LumenRowPlace<String>(places: places))
        }
        let host = NSHostingView(rootView: list(["held", "a", "b"]))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 200), styleMask: [], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        func settle(until done: () -> Bool) {
            let end = Date(timeIntervalSinceNow: 5)
            while !done(), Date() < end { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02)) }
        }
        settle { places.rows.count == 3 && places.height > 0 }
        XCTAssertEqual(places.height, 80)
        XCTAssertEqual(places.rows["b"], 60...80)
        host.rootView = list(["held", "a"])
        settle { places.rows.count == 2 }
        XCTAssertEqual(places.rows.keys.sorted(), ["a", "held"])
    }

    func testADeepGroupOffersEachLevelAroundIt() {
        let roots = [Node("a", [Node("b", [Node("x"), Node("y")])]), Node("z")]
        let rows = LumenOutlineTree.rows(roots, children: \.children, expanded: ["a", "b"])
        func result(_ levels: Int) -> String? {
            LumenRowMoves.move(["x"], before: "z", levels: levels, rows: rows, roots: roots, children: \.children)
                .map { $0.applied(to: roots, children: \.children).map(\.outline).joined(separator: " ") }
        }
        XCTAssertEqual(result(0), "a(b(y x)) z")
        XCTAssertEqual(result(-1), "a(b(y) x) z")
        XCTAssertEqual(result(-2), "a(b(y)) x z")
    }

    func testOnlyWholeLevelsCountAndTheyFollowTheReadingDirection() {
        let shift = LumenDragShift(), pointer = LumenDragShift.pointer
        defer { LumenDragShift.pointer = pointer }
        LumenDragShift.pointer = { CGPoint(x: 100, y: 0) }
        XCTAssertEqual(shift.levels(step: 16), 0, "no drag was seen")
        for (start, levels) in [(100, 0), (85, 0), (115, 0), (84, 1), (116, -1), (60, 2)] {
            shift.began(at: CGPoint(x: start, y: 300))
            XCTAssertEqual(shift.levels(step: 16), levels, "from \(start)")
            XCTAssertEqual(shift.levels(step: 16, rightToLeft: true), -levels, "from \(start), right to left")
        }
    }

    func testAGroupNeverGoesIntoItself() {
        XCTAssertNil(move(["a"], before: "a2"))
        XCTAssertNil(move(["a", "c"], before: "a1"))
    }

    func testSeveralRowsKeepTheirOrderAndAGroupsRowsComeAlongOnce() {
        XCTAssertEqual(result(["d", "a1", "b1"], before: "c"), "a(a2) b() a1 b1 d() c")
        XCTAssertEqual(move(["a", "a1", "a2"], before: "c")?.ids, ["a"])
        XCTAssertEqual(result(["a1", "a2"], before: "a2"), nil, "nothing would change")
    }

    func testADropThatChangesNothingOrNamesAMissingRowIsNoMove() {
        XCTAssertNil(move(["a1"], before: "a2"))
        XCTAssertNil(move(["d"], before: nil))
        XCTAssertNil(move(["c"], before: "gone"))
        XCTAssertNil(move(["gone"], before: "c"))
        XCTAssertNil(move([], before: "c"))
    }

    func testAMoveIntoAGroupThatIsGoneLosesNothing() {
        let stale = LumenListMove(ids: ["c"], group: "gone", before: nil)
        XCTAssertEqual(stale.applied(to: roots, children: \.children), roots)
    }

    func testATableHandsOnOffsetsAsArraysTakeThem() throws {
        var rows = [1, 2, 3, 4].map(Row.init), calls = 0
        let table = LumenTable(rows, selection: .constant(nil), columns: [LumenTableColumn("N") { Text("\($0.id)") }])
            .onMove { offsets, destination in
                calls += 1
                rows.move(fromOffsets: offsets, toOffset: destination)
            }
        let reorder = try XCTUnwrap(table.reorder)
        reorder.move([4, 1], 3)
        XCTAssertEqual(rows.map(\.id), [2, 1, 4, 3])
        reorder.move([1], 2)
        XCTAssertEqual(calls, 1, "the row is already there")
        reorder.move([2], nil)
        XCTAssertEqual(calls, 2)
    }

    func testADragOfASelectedRowTakesTheSelectionAlong() {
        XCTAssertEqual(LumenRowReorderContainer<Row>.moving([2], selected: [1, 2, 4]), [1, 2, 4])
        XCTAssertEqual(LumenRowReorderContainer<Row>.moving([3], selected: [1, 2, 4]), [3])
    }

    func testTheSystemLiftsEveryDraggedRowAndNoneWhileTheyCannotMove() {
        XCTAssertEqual(LumenDraggedRow.rows([4, 1, 2], isEnabled: true).map(\.id), [4, 1, 2])
        XCTAssertTrue(LumenDraggedRow.rows([4, 1, 2], isEnabled: false).isEmpty)
    }

    func testSourceListItemsGoIntoTheSectionTheyWereDroppedIn() {
        let sections: [(id: String, items: [String])] = [("top", ["a", "b"]), ("rest", ["c"]), ("empty", [])]
        func move(_ ids: Set<String>, _ before: String?, _ group: String) -> LumenListMove<String>? {
            LumenRowMoves.move(ids, before: before, into: group, groups: sections)
        }
        XCTAssertEqual(move(["b"], "a", "top"), LumenListMove(ids: ["b"], group: "top", before: "a"))
        XCTAssertEqual(move(["a"], nil, "empty"), LumenListMove(ids: ["a"], group: "empty", before: nil))
        XCTAssertEqual(move(["c", "a"], "b", "top"), LumenListMove(ids: ["a", "c"], group: "top", before: "b"))
        XCTAssertNil(move(["a"], "b", "top"))
        XCTAssertNil(move(["a"], "c", "top"), "the row in front is in another section")
        XCTAssertNil(move(["a"], nil, "gone"))
    }

    /// The modifiers are there and leave the lists' layout as it was.
    func testListsWithMovesAndSwipesLayOutAsBefore() {
        let rows = [1, 2, 3].map(Row.init), columns = [LumenTableColumn<Row>("N") { Text("\($0.id)") }]
        let sections = [LumenSourceListSection(id: "s", "S", items: [LumenSourceListItem(id: "a", title: "A")])]
        func size(_ view: some View) -> CGSize {
            let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: .borderless, backing: .buffered, defer: false)
            let host = NSHostingView(rootView: view.fixedSize(horizontal: false, vertical: true).frame(width: 400).lumenPaletteRoot())
            window.isReleasedWhenClosed = false
            window.contentView = host
            LumenHeadlessHost.prepare(window)
            defer { window.close() }
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            return host.fittingSize
        }
        let table = LumenTable(rows, selection: .constant(nil), columns: columns)
        XCTAssertEqual(size(table.onMove { _, _ in }.rowSwipeActions { _ in Button("Delete") {} }), size(table))
        let outline = LumenOutline(roots, children: \.children, expanded: .constant(["a"]), selection: .constant(String?.none)) { Text($0.id) }
        XCTAssertEqual(size(outline.onMove { _ in }.rowSwipeActions(edge: .leading) { _ in Button("Pin") {} }), size(outline))
        let list = LumenSourceList(sections: sections, selection: .constant(nil))
        XCTAssertEqual(size(list.onMove { _ in }.rowSwipeActions { _ in Button("Delete") {} }), size(list))
    }
}
