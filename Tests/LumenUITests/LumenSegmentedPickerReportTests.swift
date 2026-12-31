import AppKit
import SwiftUI
import XCTest
@testable import LumenUI

/// Once an app reads a window through accessibility, SwiftUI gives a segmented picker extra
/// segments when something behind a segment's label is `.accessibilityHidden(true)`. Lumen's
/// label reports sit behind the label, so they must not carry that marking.
@MainActor final class LumenSegmentedPickerReportTests: LumenTextDefectCase {
    private static let names = ["Source", "Preview", "Compare"]

    private static let reports: [(name: String, apply: (String) -> AnyView)] = [
        ("lumenBarItem", { AnyView(Text($0).lumenBarItem($0, bar: "editor-segments", role: .label)) }),
        ("lumenNeverTruncates", { AnyView(Text($0).lumenNeverTruncates($0)) }),
        ("lumenFixedTextSize", { AnyView(Text($0).lumenFixedTextSize()) }),
    ]

    private struct ModePicker: View {
        let label: (String) -> AnyView
        var body: some View {
            Picker("Editor mode", selection: .constant("Source")) {
                ForEach(LumenSegmentedPickerReportTests.names, id: \.self) { label($0).tag($0) }
            }
            .pickerStyle(.segmented).padding(20)
        }
    }

    private func segments(_ view: NSView?) -> [String] {
        guard let view else { return [] }
        if let control = view as? NSSegmentedControl {
            return (0..<control.segmentCount).map { control.label(forSegment: $0) ?? "" }
        }
        return view.subviews.flatMap { segments($0) }
    }

    /// Every label or value an assistive app reads below `element`.
    private func spoken(_ element: Any) -> [String] {
        guard let object = element as? NSObject else { return [] }
        func read(_ name: String) -> Any? {
            let selector = NSSelectorFromString(name)
            return object.responds(to: selector) ? object.perform(selector)?.takeUnretainedValue() : nil
        }
        let own = [read("accessibilityLabel"), read("accessibilityValue")].compactMap { $0 as? String }.filter { !$0.isEmpty }
        return own + ((read("accessibilityChildren") as? [Any]) ?? []).flatMap { spoken($0) }
    }

    private func afterReading<V: View>(_ view: V, _ body: (NSWindow, [String]) -> Void) {
        let window = host(view, size: CGSize(width: 760, height: 220), cell: Self.cells[0])
        defer { window.close() }
        _ = spoken(window)
        settle(window)
        body(window, spoken(window))
    }

    func testReportsKeepAPickersSegmentsOnceAccessibilityReadsIt() {
        for report in Self.reports {
            afterReading(ModePicker(label: report.apply)) { window, _ in
                XCTAssertEqual(self.segments(window.contentView), Self.names, report.name)
            }
        }
    }

    /// The hidden copy a report measures must stay out of what an assistive app reads.
    func testReportsDoNotRepeatTheLabel() {
        func view(_ label: (String) -> AnyView) -> some View {
            VStack(alignment: .leading) {
                label("Alone")
                Button {} label: { label("Pressed") }
                HStack { label("Joined"); Text("row") }.accessibilityElement(children: .combine)
            }.padding(20)
        }
        var plain: [String] = []
        afterReading(view { AnyView(Text($0)) }) { plain = $1.sorted() }
        for name in ["Alone", "Pressed", "Joined"] {
            XCTAssertTrue(plain.contains { $0.contains(name) }, "\(name) not read: \(plain)")
        }
        for report in Self.reports {
            afterReading(view(report.apply)) { XCTAssertEqual($1.sorted(), plain, "\(report.name) in \($0.title)") }
        }
    }
}
