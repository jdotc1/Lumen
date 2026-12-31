import AppKit
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

/// Titles are for people: two may be equal, and one may be renamed or translated. Nothing that Lumen draws,
/// runs or keeps may depend on that.
extension LumenStateKeepingTests {
    private struct Item: Identifiable { let id: Int }

    // MARK: Table columns

    private struct SizedTable: View {
        let widths: Model<[String: CGFloat]>
        let order: Model<[LumenTableSort]>
        let columns: [LumenTableColumn<Item>]

        var table: LumenTable<Item> {
            LumenTable([Item(id: 1)], selection: .constant(nil), sortOrder: order.binding, columnWidths: widths.binding,
                       height: .fitRows(maxVisible: 3), columns: columns)
        }
        var body: some View { table }
    }

    private func column(_ title: String, id: String? = nil) -> LumenTableColumn<Item> {
        let column = id.map { LumenTableColumn(id: $0, title) { (_: Item) in Text("cell") } } ?? LumenTableColumn(title) { _ in Text("cell") }
        return column.sortable()
    }

    /// Where the first part whose text starts with these words is drawn: a row reads as one text.
    private func row(_ start: String, in window: NSWindow) -> CGRect? {
        _ = LumenLayoutAudit.textNodes(in: window)
        settle(window)
        return LumenLayoutAudit.textNodes(in: window).first { $0.source.hasPrefix(start) }.map { window.convertFromScreen($0.frame) }
    }

    func testColumnsWithOneTitleAreDraggedAndSortedAlone() throws {
        for ids in [["Size", "Size#2"], ["first", "second"]] {
            let widths = Model([ids[0]: CGFloat(120), ids[1]: CGFloat(90)])
            let order = Model([LumenTableSort]())
            let columns = ids[0] == "Size" ? [column("Size"), column("Size")] : ids.map { column("Size", id: $0) }
            let window = show(SizedTable(widths: widths, order: order, columns: columns))
            defer { window.close() }

            let titles = drawn("SIZE", in: window).sorted { $0.minX < $1.minX }
            guard titles.count == 2 else { return XCTFail("Two headers for \(ids): \(titles)") }
            try click(CGPoint(x: titles[1].midX, y: titles[1].midY), in: window)
            XCTAssertEqual(order.value, [LumenTableSort(column: ids[1])], "The second header sorts by its own column")
            // Only it shows the arrow: the header's text keeps its place, and the first header gets nothing.
            try click(CGPoint(x: titles[0].midX, y: titles[0].midY), in: window)
            XCTAssertEqual(order.value.map(\.column), ids)

            // A divider is at its column's trailing edge, on the header's line.
            func dragDivider(_ column: Int, by width: CGFloat) throws {
                let cells = drawn("cell", in: window).sorted { $0.minX < $1.minX }
                let start = CGPoint(x: cells[column].minX + (widths.value[ids[column]] ?? 0),
                                    y: try XCTUnwrap(window.contentView).bounds.height - titles[0].midY)
                try drag(from: start, by: CGSize(width: width, height: 0), in: window)
            }
            try dragDivider(1, by: 30)
            XCTAssertEqual(widths.value, [ids[0]: 120, ids[1]: 120], "Dragging the second divider sizes the second column")
            try dragDivider(0, by: 24)
            XCTAssertEqual(widths.value, [ids[0]: 144, ids[1]: 120])
        }
    }

    func testARenamedColumnKeepsItsWidthAndSortOrderUnderItsIdentifier() {
        let widths = Model(["size": CGFloat(150)]), order = Model([LumenTableSort(column: "size")])
        for title in ["Size", "Größe", ""] {
            let table = SizedTable(widths: widths, order: order, columns: [column(title, id: "size"), column("Name")]).table
            XCTAssertEqual(table.resizableWidths(available: 0, natural: ["size": 40, "Name": 60]), [150, 60], title)
            table.selectSortColumn("size")
            XCTAssertEqual(order.value.first?.column, "size")
        }
        // Without an identifier the title is it, so what was saved under a title before stays with that title.
        let old = SizedTable(widths: Model(["Name": 90]), order: order, columns: [column("Name"), column("Name")]).table
        XCTAssertEqual(old.resizableWidths(available: 0, natural: ["Name": 40, "Name#2": 60]), [90, 60])
    }

    func testATableTellsItsColumnsApart() {
        typealias Column = LumenTableColumn<Item>
        func ids(_ columns: [Column]) -> [String] { Column.distinct(columns).map(\.id) }
        XCTAssertEqual(ids([column("A"), column("B")]), ["A", "B"])
        XCTAssertEqual(ids([column(""), column(""), column("")]), ["", "#2", "#3"])
        XCTAssertEqual(ids([column("A"), column("A"), column("A#2")]), ["A", "A#3", "A#2"], "It takes no name that is in use")
        XCTAssertEqual(ids([column("Kind"), column("Type", id: "Kind")]), ["Kind#2", "Kind"], "A title never takes over a given identifier")
        XCTAssertEqual(ids([column("One", id: "x"), column("Two", id: "x")]), ["x", "x#2"])

        let second = Column("A", width: 40, alignment: .trailing) { _ in Text("cell") }
            .minWidth(30).priority(2).sortable().header { Text("glyph") }
        let kept = Column.distinct([column("A"), second])[1]
        XCTAssertEqual(kept.id, "A#2")
        XCTAssertEqual([kept.width, kept.minWidth], [40, 30])
        XCTAssertEqual(kept.priority, 2)
        XCTAssertEqual(kept.alignment, .trailing)
        XCTAssertTrue(kept.isSortable && kept.headerView != nil)

        let named = SizedTable(widths: Model([:]), order: Model([]), columns: [column("A"), column("A"), column("B", id: "b")]).table
        XCTAssertEqual(Column.distinct([column("A"), column("A"), column("B", id: "b")]).map(named.checkedName), ["A", "A#2", "B"])
    }

    // MARK: Elements with one title

    func testElementsWithOneIdentifierAreToldApart() {
        let actions = [LumenAction("Open") {}, LumenAction("Close") {}, LumenAction("Open") {}, LumenAction(id: "Open", "Other") {}]
        XCTAssertEqual(Set(actions.lumenDistinct.map(\.id)).count, 4)
        XCTAssertEqual(actions.lumenDistinct.map(\.element.title), ["Open", "Close", "Open", "Other"])
        XCTAssertEqual(actions.prefix(2).lumenDistinct.map(\.id), Array(actions.lumenDistinct.map(\.id).prefix(2)),
                       "An element keeps its identity when another follows it")
    }

    /// Two equal titles: both are drawn, and each runs its own action.
    func testActionsWithOneTitleEachRunTheirOwn() throws {
        let ran = Model("")
        func run(_ name: String) -> () -> Void { { ran.value = name } }
        let views: [(String, AnyView)] = [
            ("Task cluster", AnyView(LumenTaskCluster([LumenTaskAction("Same", systemImage: "play") { run("first")() },
                                                       LumenTaskAction("Same", systemImage: "hammer") { run("second")() }],
                                                      activity: .idle()))),
            ("Sidebar actions", AnyView(LumenSidebarActions(actions: [LumenSidebarAction("Same", systemImage: "plus", perform: run("first")),
                                                                      LumenSidebarAction("Same", systemImage: "minus", perform: run("second"))]))),
            ("Launch menu", AnyView(LumenLaunchMenu([LumenLaunchItem("Same", systemImage: "doc", hue: .hueBlue, perform: run("first")),
                                                     LumenLaunchItem("Same", systemImage: "folder", hue: .hueTeal, perform: run("second"))]))),
            ("Status strip", AnyView(LumenStatusStrip(actions: [LumenBarAction("Same", systemImage: "plus") { run("first")() },
                                                                LumenBarAction("Same", systemImage: "minus") { run("second")() }]) { Text("Lead") })),
        ]
        for (name, view) in views {
            let window = show(view.padding(20))
            defer { window.close() }
            let frames = drawn("Same", in: window).reduce(into: [CGRect]()) { found, frame in
                if !found.contains(where: { $0.contains(CGPoint(x: frame.midX, y: frame.midY)) || frame.contains(CGPoint(x: $0.midX, y: $0.midY)) }) {
                    found.append(frame)
                }
            }.sorted { ($0.minX, -$0.minY) < ($1.minX, -$1.minY) }
            XCTAssertEqual(frames.count, 2, "\(name) draws both: \(frames)")
            for (frame, expected) in zip(frames, ["first", "second"]) {
                ran.value = ""
                try click(CGPoint(x: frame.midX, y: frame.midY), in: window)
                XCTAssertEqual(ran.value, expected, name)
            }
        }
    }

    func testCheckboxesWithOneTitleEachChangeTheirOwnValue() throws {
        let values = Model([false, false])
        let window = show(Live(model: values) { values in
            LumenCheckboxGrid([LumenCheckboxItem("Same", isOn: values[0]), LumenCheckboxItem("Same", isOn: values[1])], columns: 1)
        })
        defer { window.close() }
        let frames = drawn("Same", in: window).sorted { $0.midY > $1.midY }
        let last = try XCTUnwrap(frames.last)
        XCTAssertGreaterThan(try XCTUnwrap(frames.first).midY - last.midY, 8)
        try click(CGPoint(x: last.midX, y: last.midY), in: window)
        XCTAssertEqual(values.value, [false, true])
    }

    func testIdentifiersStayWhenTitlesChange() {
        func both<Element: LumenTitleIdentified>(_ make: (String) -> Element, _ named: (String) -> Element, line: UInt = #line) {
            XCTAssertEqual([make("Files").id, make("Dateien").id], ["Files", "Dateien"], line: line)
            XCTAssertEqual([named("Files").id, named("Dateien").id], ["files", "files"], line: line)
        }
        both({ LumenAction($0) {} }, { LumenAction(id: "files", $0) {} })
        both({ LumenAction($0, systemImage: "doc", hue: .hueBlue) {} }, { LumenAction(id: "files", $0, systemImage: "doc", hue: .hueBlue) {} })
        both({ LumenTaskAction($0, systemImage: "doc") {} }, { LumenTaskAction(id: "files", $0, systemImage: "doc") {} })
        both({ LumenSidebarAction($0, systemImage: "doc") {} }, { LumenSidebarAction(id: "files", $0, systemImage: "doc") {} })
        both({ LumenLaunchItem($0, systemImage: "doc", hue: .hueBlue) {} }, { LumenLaunchItem(id: "files", $0, systemImage: "doc", hue: .hueBlue) {} })
        both({ LumenCheckboxItem($0, isOn: .constant(true)) }, { LumenCheckboxItem(id: "files", $0, isOn: .constant(true)) })
        both({ LumenMasterSection($0, items: []) }, { LumenMasterSection(id: "files", $0, items: []) })
        both({ LumenStat($0, value: "1") }, { LumenStat(id: "files", $0, value: "1") })
        both({ LumenStat($0, count: 1) }, { LumenStat(id: "files", $0, count: 1) })
        both({ LumenStripChip($0) }, { LumenStripChip(id: "files", $0) })
        both({ LumenVariableSection($0, variables: []) }, { LumenVariableSection(id: "files", $0, variables: []) })
        both({ LumenSourceListSection($0, items: []) }, { LumenSourceListSection(id: "files", $0, items: []) })
        XCTAssertEqual(LumenMenuEntry.section(id: "files", "Files").id, LumenMenuEntry.section(id: "files", "Dateien").id)
        XCTAssertEqual(LumenAction(id: "a", "Title", help: "Help", accessibilityIdentifier: "ui") {}.help, "Help")
        XCTAssertEqual(LumenAction("Title", help: "Help", accessibilityIdentifier: "ui") {}.accessibilityIdentifier, "ui")
        XCTAssertEqual(LumenStat(id: "a", "Rows", count: 98_800_000).fullValue, LumenStat("Rows", count: 98_800_000).fullValue)
        XCTAssertEqual(LumenTaskAction(id: "a", "Build", systemImage: "hammer", hue: .hueOrange) {}.hue, .hueOrange)
    }

    // MARK: Selections and recents

    /// What reads as selected below `element`, in reading order.
    private func selectedLabels(_ element: Any) -> [String] {
        guard let object = element as? NSObject else { return [] }
        func read(_ name: String) -> Any? { object.responds(to: NSSelectorFromString(name)) ? object.value(forKey: name) : nil }
        let own = object.responds(to: NSSelectorFromString("isAccessibilitySelected")) && (object.value(forKey: "accessibilitySelected") as? Bool == true)
            ? [object.value(forKey: "accessibilityLabel") as? String ?? ""] : []
        return own + ((read("accessibilityChildren") as? [Any]) ?? []).flatMap { selectedLabels($0) }
    }

    func testOneCompletionIsSelectedWhenTwoHaveOneName() throws {
        let accepted = Model("")
        let items = [LumenCompletion("print", detail: "(String)", kind: .function), LumenCompletion("print", detail: "(Int)", kind: .function)]
        let window = show(LumenCompletionList(items, typed: "pr", selection: .constant("print")) { accepted.value = $0.detail ?? "" })
        defer { window.close() }
        _ = selectedLabels(window)
        settle(window)
        XCTAssertEqual(selectedLabels(window), ["print, (String)"])
        let second = try XCTUnwrap(row("print, (Int)", in: window))
        try click(CGPoint(x: second.midX, y: second.midY), in: window)
        XCTAssertEqual(accepted.value, "(Int)")
    }

    func testPaletteScopesWithOneTitleStayApart() {
        let scopes = [LumenPaletteScope("Files", prefix: nil), LumenPaletteScope("Files", prefix: "/"), LumenPaletteScope("Files", prefix: "#")]
        XCTAssertEqual(["", "x", "/", "/x", "#", "#x"].map { LumenPaletteScope.index(for: $0, in: scopes) }, [0, 0, 1, 1, 2, 2])
        XCTAssertNil(LumenPaletteScope.index(for: "x", in: []))
        let commands = [LumenCommand(id: "a", "Alpha", category: "Go", systemImage: "doc", scope: "Files") {},
                        LumenCommand(id: "b", "Beta", category: "Go", systemImage: "doc", scope: nil) {}]
        let cache = LumenCommandPaletteCache()
        let listed = ["", "/"].map { query in
            let (scope, text) = LumenPaletteScope.resolve(query, in: scopes)
            return cache.rows(commands, scope: scope, query: text, recents: []).map(\.command.id)
        }
        XCTAssertEqual(listed, [["a", "b"], ["a"]], "The second scope lists its own commands, not what the first one showed")

        let window = show(LumenCommandPalette(commands, scopes: scopes, query: "/", recentsKey: nil), size: CGSize(width: 700, height: 420))
        defer { window.close() }
        _ = selectedLabels(window)
        settle(window)
        XCTAssertEqual(selectedLabels(window).count { $0.hasPrefix("Files") }, 1, "\(selectedLabels(window))")
    }

    func testARenamedCommandStaysInTheRecents() {
        func recent(_ command: LumenCommand, _ kept: [String]) -> Bool {
            LumenCommandMatcher.rows([command], query: "", recents: kept).first?.isRecent == true
        }
        XCTAssertTrue(recent(LumenCommand(id: "sidebar", "Seitenleiste", category: "Darstellung", systemImage: "doc") {}, ["sidebar"]))
        XCTAssertFalse(recent(LumenCommand("Seitenleiste", category: "Darstellung", systemImage: "doc") {}, ["View.Sidebar"]))
        XCTAssertTrue(recent(LumenCommand(id: "View.Sidebar", "Seitenleiste", category: "Darstellung", systemImage: "doc") {}, ["View.Sidebar"]),
                      "The old text as the identifier keeps what was saved before")
    }

    // MARK: Groups and rules

    func testAClosedGroupStaysClosedWhenItsTitleOrTheOrderChanges() throws {
        struct Shelf: Equatable { var title = "Recent", sort = LumenCollectionSort.title }
        let shelf = Model(Shelf())
        let window = show(Live(model: shelf) { shelf in
            LumenCollection([LumenCollectionItem(id: "1", title: "Zebra", detail: "a", groupID: "r", group: shelf.wrappedValue.title),
                             LumenCollectionItem(id: "2", title: "Ant", detail: "b", groupID: "r", group: nil),
                             LumenCollectionItem(id: "3", title: "Mole", detail: "c", groupID: "s", group: "Recent")],
                            mode: .list, selection: .constant(nil), sort: shelf.sort, onOpen: { _ in })
        }, size: CGSize(width: 520, height: 320))
        defer { window.close() }
        func shown() -> [String] { ["Zebra", "Ant", "Mole"].filter { row($0 + ", ", in: window) != nil } }
        XCTAssertEqual(shown(), ["Zebra", "Ant", "Mole"])
        let header = try XCTUnwrap(row("Recent, 2", in: window))
        try click(CGPoint(x: header.midX, y: header.midY), in: window)
        XCTAssertEqual(shown(), ["Mole"], "Two groups with one title close alone")
        shelf.value.title = "Zuletzt"
        settle(window)
        XCTAssertEqual(shown(), ["Mole"], "A renamed group stays closed")
        for sort in LumenCollectionSort.allCases {
            shelf.value.sort = sort
            settle(window)
            XCTAssertNotNil(row("Zuletzt, 2", in: window), "Sorted by \(sort) the closed group keeps its header")
        }
        XCTAssertEqual(LumenCollection.grouped([LumenCollectionItem(id: "1", title: "A", group: "G"), LumenCollectionItem(id: "2", title: "B")]).map(\.0),
                       ["", "G"])
    }

    func testRulesKeepValuesAndShowTitles() throws {
        let conditions = Model([LumenRuleCondition(field: "name", comparison: "contains.ignoring.case.and.diacritics", value: "x")])
        let titles = ["name": "Dateiname", "kind": "Art", "contains.ignoring.case.and.diacritics": "enthält", "is": "ist"]
        func editor(_ conditions: Binding<[LumenRuleCondition]>, _ long: String) -> some View {
            LumenRuleEditor(match: .constant(.any), conditions: conditions, fields: ["name", "kind"], fieldTitle: { titles[$0] ?? "?" },
                            comparisons: { $0 == "name" ? [long, "is"] : ["is"] }, comparisonTitle: { titles[$0] ?? "enthält" })
        }
        let window = show(Live(model: conditions) { editor($0, "contains.ignoring.case.and.diacritics") }, size: CGSize(width: 620, height: 200))
        defer { window.close() }
        let shown = try XCTUnwrap(drawn("enthält", in: window).first)
        XCTAssertFalse(drawn("Dateiname", in: window).isEmpty)
        XCTAssertTrue(drawn("name", in: window).isEmpty, "A stored value is never shown")
        try press("Add Condition", in: window)
        XCTAssertEqual(conditions.value.map(\.field), ["name", "name"])
        XCTAssertEqual(conditions.value.map(\.comparison), Array(repeating: "contains.ignoring.case.and.diacritics", count: 2))

        // The menu is as wide as its titles, whatever the values are called.
        let short = Model([LumenRuleCondition(field: "name", comparison: "has", value: "x")])
        let other = show(Live(model: short) { editor($0, "has") }, size: CGSize(width: 620, height: 200))
        defer { other.close() }
        XCTAssertEqual(shown.minX, try XCTUnwrap(drawn("enthält", in: other).first).minX, accuracy: 0.5)
    }
}
