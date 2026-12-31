import AppKit
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// Switches, toggles and one-of-several choices write what a person picked, and show what the app has.
@MainActor
final class LumenValueControlPickerTests: LumenControlCase {
    func testBreakpointMarkerAndRowTurnTheBreakpointOnAndOff() throws {
        let marker = Model(false)
        let first = show(Live(model: marker) { LumenBreakpointMarker(isOn: $0, label: "main()") })
        defer { first.close() }
        try press("Breakpoint main()", in: first)
        XCTAssertTrue(marker.value)
        try press("Breakpoint main()", in: first)
        XCTAssertFalse(marker.value)

        let row = Model(true)
        let second = show(Live(model: row) {
            LumenBreakpointRow(isEnabled: $0, locator: "parse(_:)", status: "Armed", tone: .statusSuccess) { EmptyView() }
        })
        defer { second.close() }
        try press("Breakpoint parse(_:)", in: second)
        XCTAssertFalse(row.value)
        XCTAssertEqual(row.writes, 1)
    }

    func testSentenceRowAndIntegrationRowToggleWriteBack() throws {
        let sentence = Model(false)
        let first = show(Live(model: sentence) { LumenSentenceRow(isOn: $0, label: "Wrap long lines") { LumenSentenceText("Wrap lines") } })
        defer { first.close() }
        try press("Wrap long lines", in: first)
        XCTAssertTrue(sentence.value)

        let integration = Model(true)
        let second = show(Live(model: integration) {
            LumenIntegrationRow(isOn: $0, name: "Build notices", status: LumenIntegrationStatus("Ready"))
        })
        defer { second.close() }
        try press("Build notices", in: second)
        XCTAssertFalse(integration.value)
    }

    func testInspectorAndPanelTogglesShowAndHide() throws {
        let inspector = Model(false)
        let first = show(Live(model: inspector) { LumenInspectorToggle(isPresented: $0) })
        defer { first.close() }
        try press("Show Inspector", in: first)
        XCTAssertTrue(inspector.value)
        try press("Hide Inspector", in: first)
        XCTAssertFalse(inspector.value)

        let panel = Model(true)
        let second = show(Live(model: panel) { LumenPanelToggle(edge: .leading, isOn: $0) })
        defer { second.close() }
        try press("Navigator", in: second)
        XCTAssertFalse(panel.value)
        try press("Navigator", in: second)
        XCTAssertTrue(panel.value)
    }

    func testSegmentedControlModeSwitcherAndChipsChooseTheClickedOne() throws {
        let segment = Model("Day")
        let first = show(Live(model: segment) { LumenSegmentedControl(selection: $0, options: ["Day", "Week", "Month"], title: { $0 }) })
        defer { first.close() }
        try press("Week", in: first)
        XCTAssertEqual(segment.value, "Week")

        let mode = Model("Edit")
        let second = show(Live(model: mode) { LumenModeSwitcher(selection: $0, options: ["Edit", "Preview"], title: { $0 }) })
        defer { second.close() }
        try press("Preview", in: second)
        XCTAssertEqual(mode.value, "Preview")

        let chip = Model("All")
        let third = show(Live(model: chip) { LumenFilterChips(selection: $0, options: ["All", "Errors", "Warnings"], title: { $0 }) })
        defer { third.close() }
        try press("Errors", in: third)
        XCTAssertEqual(chip.value, "Errors")
    }

    func testPanelTabsAndTabbedBoxSelectTheClickedTab() throws {
        let panel = Model("log")
        let tabs = [LumenPanelTab(id: "log", title: "Log", systemImage: "doc.text"),
                    LumenPanelTab(id: "output", title: "Output", systemImage: "terminal")]
        let first = show(Live(model: panel) { LumenPanelTabs(selection: $0, tabs: tabs) })
        defer { first.close() }
        try press("Output", in: first)
        XCTAssertEqual(panel.value, "output")

        let box = Model("General")
        let second = show(Live(model: box) { selection in
            LumenTabbedBox(selection: selection, tabs: ["General", "Advanced"], title: { $0 }) { Text("Showing \($0)") }
        })
        defer { second.close() }
        try press("Advanced", in: second)
        XCTAssertEqual(box.value, "Advanced")
        box.value = "General"
        settle(second)
        XCTAssertFalse(drawn("Showing General", in: second).isEmpty, "The box follows the app")
    }

    private let panes = [LumenSidebarItem(id: "files", title: "Files", systemImage: "folder"),
                         LumenSidebarItem(id: "search", title: "Search", systemImage: "magnifyingglass")]

    func testSidebarSwitcherSelectsTheClickedPane() throws {
        let model = Model("files")
        let window = show(Live(model: model) { LumenSidebarSwitcher(selection: $0, items: self.panes) })
        defer { window.close() }
        try press("Search", in: window)
        XCTAssertEqual(model.value, "search")
    }

    func testSidebarPaneGridDocksAndUndocksTheClickedPane() throws {
        let model = Model("")
        let window = show(Live(model: model) { LumenSidebarPaneGrid(self.panes, arrangement: $0) })
        defer { window.close() }
        try press("Search", in: window)
        XCTAssertEqual(LumenToolLayout(encoded: model.value, all: ["files", "search"]).visible, ["files"])
        try press("Search", in: window)
        XCTAssertEqual(LumenToolLayout(encoded: model.value, all: ["files", "search"]).visible, ["files", "search"])
    }

    func testHueSwatchPickerChoosesTheClickedSwatch() throws {
        let model = Model(LumenToken.hueViolet)
        let window = show(Live(model: model) { LumenHueSwatchPicker(selection: $0) })
        defer { window.close() }
        try press("Teal", in: window)
        XCTAssertEqual(model.value, .hueTeal)
    }

    func testOutlineControlsWriteModeDepthAndSorting() throws {
        let mode = Model(LumenOutlineMode.tree), depth = Model(1), sorted = Model(false)
        let window = show(LumenOutlineControls(mode: mode.binding, depth: depth.binding, sortsAlphabetically: sorted.binding))
        defer { window.close() }
        try press("Depth 3", in: window)
        XCTAssertEqual(depth.value, 3)
        try press("In document order", in: window)
        XCTAssertTrue(sorted.value)
        try press("Show as a list", in: window)
        XCTAssertEqual(mode.value, .list)
        try press("Show as a tree", in: window)
        XCTAssertEqual(mode.value, .tree)
    }

    func testDiffNavigatorTogglesIgnoringWhitespace() throws {
        let model = Model(false)
        let window = show(Live(model: model) { LumenDiffNavigator(status: "1 of 3", ignoresWhitespace: $0, onPrevious: {}, onNext: {}) })
        defer { window.close() }
        try press("Ignore Whitespace", in: window)
        XCTAssertTrue(model.value)
        try press("Ignore Whitespace", in: window)
        XCTAssertFalse(model.value)
    }

    func testCollectionControlsWriteModeAndIconSize() throws {
        let mode = Model(LumenCollectionMode.list), size = Model(120.0)
        let window = show(LumenControlsHost(mode: mode, size: size))
        defer { window.close() }
        try press("Grid", in: window)
        XCTAssertEqual(mode.value, .grid)
        let track = try frame("Icon size", in: window)
        try clickAt(CGPoint(x: track.maxX - 1, y: track.midY), in: window)
        XCTAssertEqual(size.value, 200)
        try clickAt(CGPoint(x: track.minX + 1, y: track.midY), in: window)
        XCTAssertEqual(size.value, 60)
        try press("List", in: window)
        XCTAssertEqual(mode.value, .list)
    }

    private struct LumenControlsHost: View {
        let mode: Model<LumenCollectionMode>, size: Model<Double>
        var body: some View { LumenCollectionControls(mode: mode.binding, size: size.binding) }
    }

    func testInspectorSectionWritesWhetherItIsOpen() throws {
        let model = Model(true)
        let window = show(Live(model: model) { LumenInspectorSection("Layout", isExpanded: $0) { Text("Inside") } })
        defer { window.close() }
        try press("Layout", in: window)
        XCTAssertFalse(model.value)
        XCTAssertTrue(drawn("Inside", in: window).isEmpty)
        model.value = true
        settle(window)
        XCTAssertFalse(drawn("Inside", in: window).isEmpty, "The section follows the app")
    }

    func testWelcomeViewWritesShowAtLaunch() throws {
        let model = Model(true)
        let window = show(Live(model: model) {
            LumenWelcomeView(appName: "Sampler", tagline: "A sample app", markSymbol: "star", actions: [], showAtLaunch: $0)
        }, size: CGSize(width: 800, height: 500))
        defer { window.close() }
        try press("Show this window when the app opens", in: window)
        XCTAssertFalse(model.value)
    }

    func testAppearanceSettingsWriteTheClickedTextScale() throws {
        let model = Model(1.0)
        let window = show(Live(model: model) { LumenAppearanceSettings(textScale: $0, showsGallery: false) },
                          size: CGSize(width: 700, height: 500))
        defer { window.close() }
        try press("1.3×", in: window)
        XCTAssertEqual(model.value, 1.3)
    }
}
