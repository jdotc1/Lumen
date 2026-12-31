import AppKit
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// Every divider that people drag stays under the pointer.
extension LumenStateKeepingTests {
    /// Presses the mouse at `start` and moves it in small steps, as a hand does. Coordinates run from the
    /// top left corner of the window's content.
    func drag(from start: CGPoint, by offset: CGSize, in window: NSWindow) throws {
        let height = try XCTUnwrap(window.contentView).bounds.height
        let steps = 8
        for step in 0...(steps + 1) {
            let type: NSEvent.EventType = step == 0 ? .leftMouseDown : step > steps ? .leftMouseUp : .leftMouseDragged
            let part = CGFloat(min(step, steps)) / CGFloat(steps)
            let location = CGPoint(x: start.x + offset.width * part, y: height - start.y - offset.height * part)
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)))
            settle(window)
        }
    }

    private struct Row: Identifiable { let id: Int }

    /// Fills its place and reports where that is. The hidden copy that a table measures says nothing.
    private struct Place: View {
        let name: String
        let places: Model<[String: CGRect]>
        @Environment(\.lumenTableMeasuring) private var isMeasuredCopy

        var body: some View {
            Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !isMeasuredCopy { places.value[name] = $0 } }
        }
    }

    /// Columns that don't fill their table start at its leading edge, and the row still fills it.
    func testNarrowColumnsStartAtTheLeadingEdgeOfTheirTable() throws {
        func columns(_ places: Model<[String: CGRect]>, width: CGFloat?) -> [LumenTableColumn<Row>] {
            [LumenTableColumn("Name", width: width) { _ in Place(name: "cell", places: places).frame(height: 10) }
                .header { Place(name: "header", places: places) }]
        }
        let height = LumenTableHeight.fitRows(maxVisible: 3)
        let tables: [(name: String, view: (Binding<Int?>, Model<[String: CGRect]>) -> LumenTable<Row>)] = [
            ("a saved width", { selection, places in
                LumenTable([Row(id: 1)], selection: selection, columnWidths: .constant(["Name": 120]), height: height,
                           columns: columns(places, width: nil))
            }),
            ("a fixed width", { selection, places in
                LumenTable([Row(id: 1)], selection: selection, height: height, columns: columns(places, width: 120))
            }),
        ]
        let spacing = LumenMetrics.standard.spacing
        for table in tables {
            let places = Model([String: CGRect]()), selection = Model<Int?>(nil)
            let window = show(Live(model: selection) { table.view($0, places) }, size: CGSize(width: 640, height: 200))
            defer { window.close() }
            for name in ["header", "cell"] {
                let place = try XCTUnwrap(places.value[name], "\(table.name), \(name)")
                XCTAssertEqual(place.minX, spacing.s5 + spacing.s2, accuracy: 0.5, "\(table.name), \(name)")
                XCTAssertEqual(place.width, 120, accuracy: 0.5, "\(table.name), \(name)")
            }
            let content = try XCTUnwrap(window.contentView), cell = try XCTUnwrap(places.value["cell"])
            try click(CGPoint(x: 600, y: content.bounds.height - cell.midY), in: window)
            XCTAssertEqual(selection.value, 1, "\(table.name): the row ends before the table does")
        }
    }

    func testEveryDividerFollowsThePointer() throws {
        let vertical = CGSize(width: 0, height: 40), horizontal = CGSize(width: 56, height: 0)
        func split(_ axis: LumenProportionalSplitAxis) -> (Model<[String: CGRect]>) -> AnyView {
            { places in
                AnyView(Live(model: Model(0.5)) { ratio in
                    LumenProportionalSplit(ratio: ratio, axis: axis) { Place(name: "a", places: places) } second: { Place(name: "b", places: places) }
                })
            }
        }
        let gap = LumenMetrics.standard.spacing.s5   // between two columns, with the line in its middle
        let dividers: [(name: String, offset: CGSize, grip: CGFloat, view: (Model<[String: CGRect]>) -> AnyView)] = [
            ("Proportional split, one above the other", vertical, 0.5, split(.vertical)),
            ("Proportional split, side by side", horizontal, 0.5, split(.horizontal)),
            ("Split editor", horizontal, 0.5, { places in
                let panes = ["a", "b"].map { LumenEditorPane(id: $0, tabs: [LumenDocumentTab(id: $0, title: $0, systemImage: "doc")], selection: $0) }
                return AnyView(Live(model: Model(LumenEditorLayout(panes: panes))) { layout in
                    LumenSplitEditor(layout: layout) { Place(name: $0.id, places: places) }
                })
            }),
            ("Stacked sidebar", vertical, LumenStackedSidebar.gripHeight / 2, { places in
                AnyView(LumenStackedSidebar(["a", "b"].map { name in
                    LumenStackedPane(id: name, title: name, systemImage: "folder") { Place(name: name, places: places) }
                }, collapsed: .constant([])))
            }),
            ("Bottom panel", vertical, 0.5, { places in
                AnyView(Live(model: Model(CGFloat(160))) { height in
                    Place(name: "a", places: places).lumenBottomPanel(isPresented: .constant(true), height: height) { Place(name: "b", places: places) }
                })
            }),
            // Without saved widths the columns share the room, and those before the dragged one keep their part.
            ("Table, the second of three columns", horizontal, gap / 2, { places in
                AnyView(Live(model: Model([String: CGFloat]())) { widths in
                    LumenTable([Row(id: 1)], selection: .constant(nil), columnWidths: widths, height: .fitRows(maxVisible: 3), columns: [
                        LumenTableColumn("Name") { _ in Text("cell") },
                        LumenTableColumn("Kind") { _ in Text("cell") }.header { Place(name: "a", places: places) },
                        LumenTableColumn("Size") { _ in Text("cell") },
                    ])
                })
            }),
            ("Table, the last of two columns", CGSize(width: -56, height: 0), gap / 2, { places in
                AnyView(Live(model: Model([String: CGFloat]())) { widths in
                    LumenTable([Row(id: 1)], selection: .constant(nil), columnWidths: widths, height: .fitRows(maxVisible: 3), columns: [
                        LumenTableColumn("Name") { _ in Text("cell") },
                        LumenTableColumn("Size") { _ in Text("cell") }.header { Place(name: "a", places: places) },
                    ])
                })
            }),
        ]
        for divider in dividers {
            let places = Model([String: CGRect]())
            let window = show(divider.view(places), size: CGSize(width: 640, height: 480))
            defer { window.close() }
            let before = try XCTUnwrap(places.value["a"], divider.name)
            let start = divider.offset.width != 0 ? CGPoint(x: before.maxX + divider.grip, y: before.midY)
                : CGPoint(x: before.midX, y: before.maxY + divider.grip)
            try drag(from: start, by: divider.offset, in: window)
            let after = try XCTUnwrap(places.value["a"])
            XCTAssertEqual(after.maxX - before.maxX, divider.offset.width, accuracy: 1, divider.name)
            XCTAssertEqual(after.maxY - before.maxY, divider.offset.height, accuracy: 1, divider.name)
        }
    }
}
