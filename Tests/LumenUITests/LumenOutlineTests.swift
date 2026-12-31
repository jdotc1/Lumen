import AppKit
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

final class LumenOutlineTreeTests: XCTestCase {
    /// A class, so that an item can be inside itself; it counts how often its items are asked for.
    private final class Node: Identifiable {
        let id: String
        var items: [Node]?
        var asked = 0
        var children: [Node]? { asked += 1; return items }
        init(_ id: String, _ items: [Node]? = nil) { self.id = id; self.items = items }
    }

    private func shown(_ roots: [Node], _ expanded: Set<String>) -> [String] {
        LumenOutlineTree.rows(roots, children: \.children, expanded: expanded).map {
            String(repeating: ".", count: $0.depth) + $0.id + ($0.canExpand ? ($0.isExpanded ? "-" : "+") : "")
        }
    }

    func testOnlyOpenGroupsShowTheirItems() {
        let inner = Node("inner", [Node("deep")]), closed = Node("closed", [inner])
        let roots = [Node("a", [Node("a1"), inner, Node("a2")]), Node("empty", []), Node("leaf"), Node("b", [closed])]
        XCTAssertEqual(shown(roots, []), ["a+", "empty+", "leaf", "b+"])
        XCTAssertEqual(shown(roots, ["a", "empty", "leaf", "deep"]), ["a-", ".a1", ".inner+", ".a2", "empty-", "leaf", "b+"])
        XCTAssertEqual(shown(roots, ["a", "inner"]), ["a-", ".a1", ".inner-", "..deep", ".a2", "empty+", "leaf", "b+"])
        XCTAssertEqual(closed.asked, 0, "Inside a closed group")
        XCTAssertEqual(shown([], ["a"]), [])
    }

    /// Two rows with one id break a list, and an item inside itself would never end.
    func testAnItemThatComesUpAgainIsShownOnce() {
        let shared = Node("shared", [Node("x")]), loop = Node("loop")
        loop.items = [Node("y"), loop]
        XCTAssertEqual(shown([Node("a", [shared]), Node("b", [shared, Node("b1")]), loop], ["a", "b", "shared", "loop"]),
                       ["a-", ".shared-", "..x", "b-", ".b1", "loop-", ".y"])
        XCTAssertEqual(LumenOutlineTree.groups(in: loop, children: \.children), ["loop"])
        XCTAssertEqual(LumenOutlineTree.groups(in: Node("r", [shared, Node("e", []), Node("l")]), children: \.children), ["r", "shared", "e"])
    }

    func testATreeAsDeepAsItIsLongIsNoProblem() {
        var node = Node("0")
        for id in 1...20_000 { node = Node("\(id)", [node]) }
        XCTAssertEqual(LumenOutlineTree.rows([node], children: \.children, expanded: Set((0...20_000).map(String.init))).last?.depth, 20_000)
        while let next = node.items?.first { node.items = nil; node = next }   // or freeing it recurses
    }
}

@MainActor
final class LumenOutlineTests: LumenRowListCase {
    private struct Node: Identifiable {
        let id: String
        var children: [Node]?
    }
    private struct State: Equatable {
        var expanded: Set<String> = []
        var selected: Set<String> = []
    }

    private let roots = [
        Node(id: "a", children: [Node(id: "a1", children: [Node(id: "a1x"), Node(id: "a1y")]), Node(id: "a2")]),
        Node(id: "b", children: []),
        Node(id: "c"),
    ]
    private var places: [String: CGRect] = [:]
    private var opened: [Set<String>] = []

    /// Where a row's name is, but not in the hidden copy that a table measures. Rows that went away keep theirs.
    private struct Name: View {
        let id: String
        let report: (CGRect) -> Void
        @Environment(\.lumenTableMeasuring) private var isMeasuredCopy
        var body: some View {
            Text(id).onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !isMeasuredCopy { report($0) } }
        }
    }

    /// All the room of its column, but not in that copy.
    private struct Room: View {
        let report: (CGRect) -> Void
        @Environment(\.lumenTableMeasuring) private var isMeasuredCopy
        var body: some View {
            Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !isMeasuredCopy { report($0) } }
        }
    }

    private enum Form: CaseIterable { case table, rows, sidebar }

    @ViewBuilder private func outline(_ form: Form, _ state: Binding<State>, opens: Bool) -> some View {
        let name = { (node: Node) in Name(id: node.id) { self.places[node.id] = $0 } }
        switch form {
        case .table:
            let table = LumenOutline(roots, children: \.children, expanded: state.expanded, selection: state.selected, columns: [
                LumenTableColumn("Name") { name($0) }, .text("Id", width: 80) { $0.id },
            ])
            if opens { table.onOpen { self.opened.append($0) } } else { table }
        case .rows, .sidebar:
            let rows = LumenOutline(roots, children: \.children, expanded: state.expanded, selection: state.selected,
                                    context: form == .sidebar ? .sidebar : nil) { name($0) }
            if opens { rows.onOpen { self.opened.append($0) } } else { rows }
        }
    }

    private func start(_ form: Form, _ state: State, opens: Bool = true) -> (Model<State>, NSWindow) {
        places = [:]
        opened = []
        let model = Model(state)
        return (model, show(Live(model: model) { self.outline(form, $0, opens: opens) }))
    }

    /// Clicks a row on its name, or on its chevron.
    private func click(_ id: String, chevron: Bool = false, _ flags: NSEvent.ModifierFlags = [], times: Int = 1, settles: Bool = true,
                       in window: NSWindow) throws {
        let place = try XCTUnwrap(places[id], id)
        try click(chevron ? place.minX - LumenMetrics.standard.layout.outlineIndent / 2 : place.midX, place.midY, flags, times: times,
                  settles: settles, in: window)
    }

    func testAChevronOpensItsGroupAndNothingElse() throws {
        for form in Form.allCases {
            let (model, window) = start(form, State(selected: ["c"]))
            defer { window.close() }
            try click("a", chevron: true, in: window)
            XCTAssertEqual(model.value, State(expanded: ["a"], selected: ["c"]), "\(form)")
            XCTAssertEqual(places["a1"]!.minX - places["a"]!.minX, LumenMetrics.standard.layout.outlineIndent, accuracy: 0.01, "\(form)")
            XCTAssertEqual(places["a2"]!.minX, places["a1"]!.minX, accuracy: 0.01, "\(form): a row without a chevron keeps its place")
            try click("a", chevron: true, in: window)
            XCTAssertEqual(model.value, State(selected: ["c"]), "\(form)")
            try click("a", chevron: true, .option, in: window)
            XCTAssertEqual(model.value, State(expanded: ["a", "a1"], selected: ["c"]), "\(form)")
            try click("a", chevron: true, .option, in: window)
            XCTAssertEqual(model.value, State(selected: ["c"]), "\(form)")
            XCTAssertEqual(opened, [], "\(form)")
        }
    }

    func testClosingAGroupTakesItsRowsOutOfTheSelection() throws {
        let open: Set<String> = ["a", "a1"]
        for (before, after) in [(["a1x", "a2", "c"], ["c"]), (["a1x"], ["a"]), (["a", "a1x"], ["a"]), (["c"], ["c"]), ([], []),
                                (["a1x", "gone"], ["a"]), (["gone"], ["gone"])] as [(Set<String>, Set<String>)] {
            let (model, window) = start(.table, State(expanded: open, selected: before))
            defer { window.close() }
            try click("a", chevron: true, in: window)
            XCTAssertEqual(model.value, State(expanded: ["a1"], selected: after), "\(before.sorted())")
        }
    }

    func testClicksSelectAndOpenAsInATable() throws {
        for form in Form.allCases {
            let (model, window) = start(form, State(expanded: ["a"]))
            defer { window.close() }
            try click("a1", in: window)
            XCTAssertEqual(model.value.selected, ["a1"], "\(form)")
            try click("c", .shift, in: window)
            XCTAssertEqual(model.value.selected, ["a1", "a2", "b", "c"], "\(form)")
            try click("a2", .command, in: window)
            XCTAssertEqual(model.value.selected, ["a1", "b", "c"], "\(form)")
            try click("b", times: 2, in: window)
            XCTAssertEqual(opened, [["a1", "b", "c"]], "\(form)")
            try click("a", times: 2, in: window)
            XCTAssertEqual(opened.last, ["a"], "\(form)")
            XCTAssertEqual(model.value.expanded, ["a"], "\(form): the app opens it")
            try click(200, 290, in: window)
            XCTAssertEqual(model.value.selected, [], "\(form): below the rows")
        }
    }

    func testADoubleClickOpensAGroupWhereNothingElseDoes() throws {
        for form in Form.allCases {
            let (model, window) = start(form, State(), opens: false)
            defer { window.close() }
            try click("a", times: 2, in: window)
            XCTAssertEqual(model.value, State(expanded: ["a"], selected: ["a"]), "\(form)")
            try click("c", times: 2, in: window)
            XCTAssertEqual(model.value, State(expanded: ["a"], selected: ["c"]), "\(form)")
        }
    }

    /// A click on one of several selected rows leaves the others selected until no second click can come; then it would be
    /// the only one. A click on a chevron in between ends that.
    func testAChevronEndsWhatTheClickBeforeItBegan() throws {
        for form in Form.allCases {
            let (model, window) = start(form, State(selected: ["a", "c"]))
            defer { window.close() }
            try click("a", settles: false, in: window)
            try click("a", chevron: true, in: window)
            RunLoop.current.run(until: Date().addingTimeInterval(NSEvent.doubleClickInterval + 0.2))
            XCTAssertEqual(model.value, State(expanded: ["a"], selected: ["a", "c"]), "\(form)")
        }
    }

    /// What a row holds is still there after another group opens or closes, also where that makes the
    /// table scroll.
    func testRowsKeepWhatTheyHoldWhenAGroupOpens() throws {
        final class Count { var made: [String: Int] = [:] }
        struct Holder: View {
            let id: String
            let count: Count
            @Environment(\.lumenTableMeasuring) private var isMeasuredCopy
            @SwiftUI.State private var token = UUID()
            var body: some View { Text(id).onChange(of: token, initial: true) { if !isMeasuredCopy { count.made[id, default: 0] += 1 } } }
        }
        for height in [LumenTableHeight.fitRows(maxVisible: 4), .minimum(120)] {
            let count = Count(), model = Model(State())
            let window = show(Live(model: model) { state in
                LumenOutline(self.roots, children: \.children, expanded: state.expanded, selection: state.selected, height: height,
                             columns: [LumenTableColumn("Name") { Holder(id: $0.id, count: count) }])
            })
            defer { window.close() }
            let first = count.made["a"]   // a table draws once to find its width
            for expanded in [["a", "a1"], [], ["a"]] as [Set<String>] {
                model.value.expanded = expanded
                settle(window)
                XCTAssertEqual(count.made["a"], first, "\(height), \(expanded)")
            }
        }
    }

    /// `LumenListRow` in an outline: one plate, the outline's, and no inset of its own.
    func testAListRowTakesItsStateFromTheOutline() throws {
        var seen: [String: LumenOutlineRowState] = [:]
        struct Reader: View {
            let report: (LumenOutlineRowState?) -> Void
            @Environment(\.lumenOutlineRow) private var state
            var body: some View { Color.clear.frame(width: 1, height: 1).onChange(of: state, initial: true) { report(state) } }
        }
        for form in [Form.rows, .sidebar] {
            let window = show(LumenOutline(roots, children: \.children, expanded: .constant([]), selection: .constant(Set(["a", "b"])),
                                           context: form == .sidebar ? .sidebar : nil) { node in
                LumenListRow(node.id, systemImage: "folder") { Reader { seen[node.id] = $0 } }
            })
            defer { window.close() }
            let context: LumenRowContext = form == .sidebar ? .sidebar : .content
            XCTAssertEqual(seen, ["a": .init(isSelected: true, isHovered: false, context: context),
                                  "b": .init(isSelected: true, isHovered: false, context: context),
                                  "c": .init(isSelected: false, isHovered: false, context: context)], "\(form)")
        }
    }

    /// The line at the gap of a drag starts at the indent of the level the row will take, from the leading edge.
    func testTheDropMarkStartsAtTheIndentOfItsLevel() throws {
        let columns = [LumenTableColumn<Node>("Name") { Text($0.id) }]
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            for isTable in [false, true] {
                // How far the line starts from the leading edge when `moved` is held in front of `before`.
                func start(_ moved: String, _ before: String?) throws -> CGFloat {
                    var marks: [LumenMarginElementFrame] = []
                    let outline = isTable
                        ? AnyView(LumenOutline(roots, children: \.children, expanded: .constant(["a"]), selection: .constant(Set<String>()),
                                               columns: columns).onMove { _ in })
                        : AnyView(LumenOutline(roots, children: \.children, expanded: .constant(["a"]),
                                               selection: .constant(Set<String>())) { Text($0.id) }.onMove { _ in })
                    let window = show(outline
                        .environment(\.lumenForcedDrop, LumenForcedDrop(moved: [moved], before: before.map { AnyHashable($0) }))
                        .environment(\.layoutDirection, direction)
                        .onPreferenceChange(LumenMarginElementFrameKey.self) { marks = $0.filter { $0.role == "outline-drop-mark" } })
                    defer { window.close() }
                    XCTAssertEqual(marks.count, 1, "\(moved) before \(before ?? "the end")")
                    let frame = try XCTUnwrap(marks.first).frame
                    return direction == .leftToRight ? frame.minX : try XCTUnwrap(window.contentView).bounds.width - frame.maxX
                }
                let outer = try start("c", "a"), inner = try start("a2", "a1")
                XCTAssertEqual(inner - outer, LumenMetrics.standard.layout.outlineIndent, accuracy: 0.5, "\(direction), table: \(isTable)")
                let spacing = LumenMetrics.standard.spacing
                XCTAssertEqual(outer, spacing.s2 + (isTable ? spacing.s5 : spacing.s2) + LumenMetrics.standard.layout.outlineIndent, accuracy: 0.5,
                               "after the room for the chevron: \(direction), table: \(isTable)")
                XCTAssertEqual(try start("a1", nil), outer, accuracy: 0.5, "at the end, outside every group: \(direction), table: \(isTable)")
            }
        }
    }

    /// A popover or a sheet opened from a row takes on the row's environment. A `LumenListRow` there is not the
    /// outline's row: it keeps the room around its own plate, which a row of the outline leaves to the outline.
    func testAListRowPresentedFromARowDrawsItsOwnPlate() throws {
        var edges: [String: CGFloat] = [:]
        func row(_ name: String) -> some View {
            LumenListRow(name) { Color.clear.frame(width: 1, height: 1).onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxX } action: { edges[name] = $0 } }
        }
        let state = LumenOutlineRowState(isSelected: false, isHovered: false, context: .content)
        let alone = show(VStack(spacing: 0) {
            row("own")
            row("presented").environment(\.lumenOutlineRow, state)
        })
        defer { alone.close() }
        XCTAssertEqual(try XCTUnwrap(edges["presented"]), try XCTUnwrap(edges["own"]), accuracy: 0.5)
        let outline = show(LumenOutline([Node(id: "in")], children: \.children, expanded: .constant([]),
                                        selection: .constant(Set<String>())) { row($0.id) })
        defer { outline.close() }
        // The outline's inset and the row's trailing padding, with none of the list row's own.
        let spacing = LumenMetrics.standard.spacing
        XCTAssertEqual(try XCTUnwrap(edges["in"]), 420 - spacing.s2 - spacing.s3, accuracy: 0.5)
    }

    /// The names in a deep tree keep their room in a narrow table.
    func testDeepLevelsLeaveRoomForTheirNames() throws {
        var node = Node(id: "30")
        for level in (0..<30).reversed() { node = Node(id: "\(level)", children: [node]) }
        let window = show(LumenOutline([node], children: \.children, expanded: .constant(Set((0..<30).map(String.init))), selection: .constant(Set<String>()),
                                       height: .minimum(900), columns: [LumenTableColumn("Name", width: 60) { node in
                                                     Name(id: node.id) { self.places[node.id] = $0 }.foregroundStyle(.red) },
                                                 LumenTableColumn("Id", width: 80) { node in
                                                     Color.clear.overlay { Name(id: "") { _ in } }
                                                         .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { self.places["second"] = $0 }
                                                 }]), size: CGSize(width: 420, height: 1_000))
        defer { window.close() }
        let step = { (level: Int) in self.places["\(level)"]!.minX - self.places["\(level - 1)"]!.minX }
        XCTAssertEqual(step(8), 16, accuracy: 0.01)
        XCTAssertEqual(step(9), LumenMetrics.standard.spacing.s2, accuracy: 0.01)
        // The second column begins after the first and the gap; a name has its 60 points before that.
        let second = try XCTUnwrap(places["second"]).minX - LumenMetrics.standard.spacing.s5
        XCTAssertGreaterThanOrEqual(second - places["8"]!.minX, 59.5, "a name lies inside its column")
        XCTAssertGreaterThan(places["30"]!.minX, second, "the deepest name begins after its column")
        let host = try XCTUnwrap(window.contentView)
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let scale = Double(bitmap.pixelsWide) / host.bounds.width
        for y in stride(from: Int(60 * scale), to: bitmap.pixelsHigh, by: 2) {
            for x in Int((second + 1) * scale)..<Int((second + 60) * scale) {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), color.redComponent - color.greenComponent > 0.4 else { continue }
                return XCTFail("a name is drawn over the next column at \(Double(x) / scale), \(Double(y) / scale)")
            }
        }
    }

    /// The room a deep level needs comes from what the table has to spare, never from the pane beside it.
    func testDeepLevelsKeepTheTableInItsPane() throws {
        var node = Node(id: "8")
        for level in (0..<8).reversed() { node = Node(id: "\(level)", children: [node]) }
        let all = Set((0..<8).map(String.init))
        for (width, sharesRoom) in [(260.0, false), (300, false), (300, true), (420, false), (420, true)] {
            let model = Model(Set<String>())
            let window = show(Live(model: model) { expanded in
                LumenOutline([node], children: \.children, expanded: expanded, selection: .constant(Set<String>()), height: .minimum(380), columns: [
                    LumenTableColumn("Name", width: 120) { node in Name(id: node.id) { self.places[node.id] = $0 } },
                    LumenTableColumn("Size", width: sharesRoom ? nil : 80) { _ in
                        Room { self.places["size"] = $0 }
                    },
                ])
            }, size: CGSize(width: width, height: 420))
            defer { window.close() }
            let name = "\(width) points, second column \(sharesRoom ? "shared" : "fixed")"
            let root = try XCTUnwrap(places["0"]).minX
            model.value = all
            settle(window)
            settle(window)
            XCTAssertEqual(try XCTUnwrap(places["0"]).minX, root, accuracy: 0.01, "\(name): the table keeps its place")
            let size = try XCTUnwrap(places["size"])
            XCTAssertLessThanOrEqual(size.maxX, width, name)
            XCTAssertGreaterThanOrEqual(size.width, 59.5, name)
            if width == 420 {
                XCTAssertGreaterThanOrEqual(size.minX - LumenMetrics.standard.spacing.s5 - places["8"]!.minX, 59.5, "\(name): where there is room, the names get it")
            }
        }
    }

    private final class Item: Identifiable {
        let id: String
        var children: [Item]?
        init(_ id: String, _ children: [Item]? = nil) { (self.id, self.children) = (id, children) }
    }

    /// What a list remembers between clicks must not keep the list, and with it the app's rows and actions.
    func testAListGoesWithItsWindow() {
        weak var item: Item?
        func show(_ name: String, _ view: (Item) -> AnyView) {
            autoreleasepool {
                let made = Item("a", [Item("a1")])
                item = made
                let window = self.show(view(made))
                window.contentView = nil
                window.close()
            }
            let end = Date().addingTimeInterval(2)
            while item != nil, Date() < end { autoreleasepool { _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02)) } }
            XCTAssertNil(item, name)
        }
        show("no list") { item in AnyView(Text(item.id)) }
        show("table, one row") { AnyView(LumenTable([$0], selection: .constant("a" as String?), columns: [.text("Id") { $0.id }])) }
        show("table, several rows") {
            AnyView(LumenTable([$0], selection: .constant(["a"]), columns: [.text("Id") { $0.id }]).onOpen { _ in })
        }
        show("outline in columns") {
            AnyView(LumenOutline([$0], children: \.children, expanded: .constant(["a"]), selection: .constant(["a"]), columns: [.text("Id") { $0.id }]))
        }
        show("outline, rows alone") {
            AnyView(LumenOutline([$0], children: \.children, expanded: .constant(["a"]), selection: .constant(["a"])) { Text($0.id) })
        }
    }

    private struct Counted: View {
        @State private var clicks = 0
        let report: (Int) -> Void
        var body: some View { Color.clear.onAppear { clicks += 1; report(clicks) } }
    }

    /// An app disables a list while it saves; what its rows hold is still there afterwards.
    func testDisablingAListKeepsItsRows() {
        for form in ["table", "outline in columns", "outline, rows alone"] {
            var appearances = 0
            let model = Model(false)
            let window = show(Live(model: model) { disabled in
                Group {
                    switch form {
                    case "table":
                        LumenTable(self.roots, selection: .constant(Set<String>()), columns: [LumenTableColumn("Name") { _ in
                            Counted { _ in appearances += 1 } }])
                    case "outline in columns":
                        LumenOutline(self.roots, children: \.children, expanded: .constant([]), selection: .constant(Set<String>()),
                                     columns: [LumenTableColumn("Name") { _ in Counted { _ in appearances += 1 } }])
                    default:
                        LumenOutline(self.roots, children: \.children, expanded: .constant([]), selection: .constant(Set<String>())) { _ in
                            Counted { _ in appearances += 1 }
                        }
                    }
                }
                .disabled(disabled.wrappedValue)
            })
            defer { window.close() }
            let before = appearances
            XCTAssertGreaterThan(before, 0, form)
            for disabled in [true, false] {
                model.value = disabled
                settle(window)
                XCTAssertEqual(appearances, before, "\(form): rows appeared anew when disabled became \(disabled)")
            }
        }
    }

    /// Counts how often it is built. It has a text: SwiftUI gives a plain color its size without building the row.
    private struct Built: View {
        let id: Int
        let report: () -> Void
        var body: some View { let _ = report(); Text("Row \(id)") }
    }

    /// The rows below a group that closes far above are the ones in sight. `LazyVStack` built and measured every row
    /// before them to find out where they are now: seconds, for thousands of them.
    func testClosingAGroupFarAboveBuildsNoRowsOnTheWay() throws {
        struct Item: Identifiable { let id: Int; var items: [Item]? }
        let roots = (0..<5).map { group in Item(id: group * 1_000, items: (1...300).map { Item(id: group * 1_000 + $0) }) }
        for form in ["rows", "sidebar", "pane", "columns", "columns of a fixed width", "table"] {
            var built = 0
            let model = Model(Set(roots.map(\.id)))
            func row(_ item: Item) -> Built { Built(id: item.id) { built += 1 } }
            let window = show(Live(model: model) { expanded in
                switch form {
                case "rows", "sidebar":
                    LumenOutline(roots, children: \.items, expanded: expanded, selection: .constant(Set<Int>()),
                                 context: form == "sidebar" ? .sidebar : .content) { row($0) }
                case "pane":
                    LumenStackedSidebar([LumenStackedPane(id: "items", title: "Items", systemImage: "folder") {
                        LumenOutline(roots, children: \.items, expanded: expanded, selection: .constant(Set<Int>())) { row($0) }
                    }], collapsed: .constant([]))
                case "table":
                    LumenTable(LumenOutlineTree.rows(roots, children: \.items, expanded: expanded.wrappedValue), selection: .constant(Set<Int>()),
                               columns: [LumenTableColumn("Name", width: 200) { row($0.node) }])
                default:
                    LumenOutline(roots, children: \.items, expanded: expanded, selection: .constant(Set<Int>()),
                                 columns: [LumenTableColumn("Name", width: form == "columns" ? nil : 200) { row($0) }])
                }
            })
            defer { window.close() }
            func scrollViews(_ view: NSView) -> [NSScrollView] { [view as? NSScrollView].compactMap(\.self) + view.subviews.flatMap(scrollViews) }
            let scroll = try XCTUnwrap(scrollViews(XCTUnwrap(window.contentView)).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
            let clip = scroll.contentView
            func end() -> CGFloat { (scroll.documentView?.frame.height ?? 0) - clip.bounds.height }
            for _ in 0..<4 {
                clip.scroll(to: CGPoint(x: 0, y: end()))
                scroll.reflectScrolledClipView(clip)
                settle(window)
            }
            let height = end()
            built = 0
            model.value.remove(0)
            settle(window)
            XCTAssertLessThan(end(), height - 5_000, "\(form): the group closed")
            XCTAssertEqual(clip.bounds.minY, end(), accuracy: 1, "\(form): still at the end")
            XCTAssertLessThan(built, 100, "\(form): of the 1,200 rows left")
        }
    }
}
