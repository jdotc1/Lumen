import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// Lists, grids, splits and maps write the row, place or size a person chose.
@MainActor
final class LumenValueControlListTests: LumenControlCase {
    func testStackFrameListSelectsTheClickedFrame() throws {
        let model = Model<Int?>(0)
        let frames = [LumenStackFrame(index: 0, function: "start()", address: 0x1000),
                      LumenStackFrame(index: 1, function: "parse()", address: 0x2000)]
        let window = show(Live(model: model) { LumenStackFrameList(frames, selection: $0) })
        defer { window.close() }
        try press("Frame 1, parse(), 0x2000", in: window)
        XCTAssertEqual(model.value, 1)
    }

    func testHexDumpSelectsTheClickedByte() throws {
        let model = Model<Range<Int>?>(nil)
        let window = show(Live(model: model) { LumenHexDump([0x1a, 0x2b, 0x3c, 0x4d], baseAddress: 0x100, selection: $0) },
                          size: CGSize(width: 700, height: 100))
        defer { window.close() }
        // The row is one element. Its cells are fixed advances of the code font: eight address digits and two
        // spaces, sixteen three-wide hex cells and their gap, two spaces and the four characters.
        let row = try frame("0x100: 1a 2b 3c 4d", in: window)
        let spacing = LumenMetrics.standard.spacing.s2
        let advance = (row.width - spacing * 2 - LumenMetrics.standard.stroke.hairline) / (8 + 2 + 48 + 1 + 2 + 4)
        try clickAt(CGPoint(x: row.minX + spacing + advance * (8 + 2 + 2 * 3 + 1), y: row.midY), in: window)
        XCTAssertEqual(model.value, 2..<3)
    }

    private let files = [LumenCollectionItem(id: "a", title: "Alpha", detail: "one"),
                         LumenCollectionItem(id: "b", title: "Beta", detail: "two")]

    func testCollectionWritesTheClickedItemAndSortColumn() throws {
        for mode in [LumenCollectionMode.grid, .list] {
            let selection = Model<String?>(nil), sort = Model(LumenCollectionSort.title)
            let window = show(LumenCollection(files, mode: mode, selection: selection.binding, sort: sort.binding) { _ in },
                              size: CGSize(width: 600, height: 300))
            defer { window.close() }
            try press(containing: "Beta", in: window)
            XCTAssertEqual(selection.value, "b", "\(mode)")
            guard mode == .list else { continue }
            try press("LOCATION", in: window)
            XCTAssertEqual(sort.value, .detail)
        }
    }

    func testSourceListAndProcessListSelectTheClickedRow() throws {
        let source = Model<String?>("inbox")
        let items = [LumenSourceListItem(id: "inbox", title: "Inbox"), LumenSourceListItem(id: "drafts", title: "Drafts")]
        let first = show(Live(model: source) { LumenSourceList(items, selection: $0) })
        defer { first.close() }
        try press("Drafts", in: first)
        XCTAssertEqual(source.value, "drafts")

        let process = Model<Int32?>(nil)
        let processes = [LumenProcess(pid: 10, name: "sample-server"), LumenProcess(pid: 20, name: "sample-client")]
        let second = show(Live(model: process) { LumenProcessList(processes, selection: $0) })
        defer { second.close() }
        try press("sample-client, process 20", in: second)
        XCTAssertEqual(process.value, 20)
    }

    func testChecklistTreeWritesCheckedLeavesAndSelection() throws {
        let checked = Model<Set<String>>([]), selection = Model<String?>(nil)
        let nodes = [LumenChecklistNode(id: "src", title: "Sources"), LumenChecklistNode(id: "a", title: "a.txt", depth: 1),
                     LumenChecklistNode(id: "b", title: "b.txt", depth: 1)]
        let window = show(LumenChecklistTree(nodes, checked: checked.binding, selection: selection.binding))
        defer { window.close() }
        try press("Include Sources", in: window)
        XCTAssertEqual(checked.value, ["a", "b"])
        try press("Include a.txt", in: window)
        XCTAssertEqual(checked.value, ["b"])
        try press("b.txt", in: window)
        XCTAssertEqual(selection.value, "b")
    }

    func testSearchResultsWriteWhichFilesAreCollapsed() throws {
        let model = Model<Set<String>>([])
        let files = ["one", "two"].map {
            LumenSearchFile(id: $0, name: "\($0).txt", matches: [LumenSearchMatch(line: 1, text: "needle", ranges: [0..<6])])
        }
        let window = show(Live(model: model) { LumenSearchResults(files, collapsed: $0) { _, _ in } })
        defer { window.close() }
        try press("two.txt, 1 matches", in: window)
        XCTAssertEqual(model.value, ["two"])
        try press("Collapse All", in: window)
        XCTAssertEqual(model.value, ["one", "two"])
        try press("Expand All", in: window)
        XCTAssertEqual(model.value, [])
    }

    func testWizardStepSelectsTheClickedChoice() throws {
        let model = Model<String?>(nil)
        let choices = [LumenWizardChoice(id: "local", title: "Local account", systemImage: "house", hue: .hueBlue),
                       LumenWizardChoice(id: "remote", title: "Remote account", systemImage: "globe", hue: .hueTeal)]
        let window = show(Live(model: model) { LumenWizardStep("Add", choices: choices, selection: $0, onCancel: {}, onNext: {}) },
                          size: CGSize(width: 480, height: 320))
        defer { window.close() }
        try press("Remote account", in: window)
        XCTAssertEqual(model.value, "remote")
    }

    private let tabs = [LumenDocumentTab(id: "a", title: "first.txt", systemImage: "doc"),
                        LumenDocumentTab(id: "b", title: "second.txt", systemImage: "doc")]

    func testDocumentTabBarSelectsTheClickedTab() throws {
        let model = Model<String?>("a")
        let window = show(Live(model: model) { LumenDocumentTabBar(self.tabs, selection: $0) })
        defer { window.close() }
        try press("second.txt", in: window)
        XCTAssertEqual(model.value, "b")
    }

    func testSplitEditorWritesTheTabClickedInAPane() throws {
        let model = Model(LumenEditorLayout(panes: [LumenEditorPane(id: "p", tabs: tabs, selection: "a")]))
        let window = show(Live(model: model) { LumenSplitEditor(layout: $0) { Text("Editing \($0.selection ?? "")") } },
                          size: CGSize(width: 600, height: 300))
        defer { window.close() }
        try press("second.txt", in: window)
        XCTAssertEqual(model.value.panes.first?.selection, "b")
        XCTAssertFalse(drawn("Editing b", in: window).isEmpty, "The pane follows the layout")
    }

    func testSettingsSidebarWritesTheClickedCategory() throws {
        let model = Model<String?>("general")
        let categories = [LumenSettingsCategory(id: "general", title: "General", systemImage: "gear", hue: .hueBlue) { Text("A") },
                          LumenSettingsCategory(id: "editing", title: "Editing", systemImage: "pencil", hue: .hueTeal) { Text("B") }]
        let window = show(Live(model: model) { LumenSettingsSidebarView(categories, selection: $0) },
                          size: CGSize(width: 800, height: 500))
        defer { window.close() }
        try press("Editing", in: window)
        XCTAssertEqual(model.value, "editing")
    }

    func testMinimapMovesTheViewportToTheClickedPlace() throws {
        let model = Model(0.0...0.2)
        // The middle of the map is the middle of the document.
        let window = show(Live(model: model) { LumenMinimap(lineLengths: Array(repeating: 20, count: 100), viewport: $0) },
                          size: CGSize(width: 80, height: 300))
        defer { window.close() }
        try press("Minimap", in: window)
        XCTAssertEqual(model.value.lowerBound, 0.4, accuracy: 0.01)
        XCTAssertEqual(model.value.upperBound, 0.6, accuracy: 0.01)
    }

    func testProportionalSplitWritesTheShareTheDividerWasDraggedTo() throws {
        let model = Model(0.5)
        let window = show(Live(model: model) { LumenProportionalSplit(ratio: $0) { Color.clear } second: { Color.clear } },
                          size: CGSize(width: 300, height: 401))
        defer { window.close() }
        let found = try frame("Resize Panes", in: window)
        // Halfway down: the divider's middle is half of what the two panes share.
        let available = found.midY * 2 - 1
        let start = CGPoint(x: found.midX, y: found.midY)
        try drag(start, to: CGPoint(x: start.x, y: start.y - available * 0.1), in: window)
        XCTAssertEqual(model.value, 0.6, accuracy: 0.02)
    }
}
