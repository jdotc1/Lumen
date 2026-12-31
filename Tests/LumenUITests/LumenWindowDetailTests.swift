import AppKit
import SwiftUI
import XCTest
import LumenTestSupport
import LumenTokens
@testable import LumenUI

/// Small things that show only in a whole window.
@MainActor final class LumenWindowDetailTests: XCTestCase {
    @MainActor @Observable final class Lines { var all = (0..<200).map { LumenConsoleLine(.output, "line \($0)") } }
    private struct Console: View {
        let lines: Lines
        var body: some View { LumenConsole(lines: lines.all, input: .constant("")) { _ in } }
    }

    @MainActor private final class Frames { var values: [String: CGRect] = [:] }

    private func host(_ view: some View, size: CGSize) -> NSWindow {
        let host = NSHostingView(rootView: view.lumenPaletteRoot())
        host.sizingOptions = []
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .resizable],
                                              backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.isReleasedWhenClosed = false
        window.contentView = host
        LumenHeadlessHost.prepare(window)
        for _ in 0..<15 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
        return window
    }

    /// Lines of an inspector go from edge to edge, although its content keeps clear of the window's edge.
    func testInspectorLinesReachBothEdges() throws {
        let window = host(VStack(alignment: .leading, spacing: 0) {
            LumenInspectorHeader("Document", systemImage: "doc.text")
            LumenInspectorSection("Address", systemImage: "scope") { Text("0x1000") }
            Spacer(minLength: 0)
        }.background(Color.white).lumenScaffoldMargin(16), size: CGSize(width: 280, height: 300))
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView)
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
        func lines(atX x: CGFloat) -> [Int] {
            (0..<bitmap.pixelsHigh).filter { y in
                (bitmap.colorAt(x: Int(x * scale), y: y)?.usingColorSpace(.deviceRGB)?.brightnessComponent ?? 1) < 0.97
            }
        }
        let leading = lines(atX: 2), trailing = lines(atX: 278)
        XCTAssertFalse(leading.isEmpty)
        XCTAssertEqual(leading, trailing, "every line that starts at the leading edge ends at the trailing one")
    }

    /// The marks stand before the row's first character, in every state at the same place.
    func testListingMarksLeaveTheTextFree() {
        let states: [LumenListingRowState] = [.init(), .init(isSelected: true), .init(isPatched: true), .init(isProgramCounter: true, isPatched: true)]
        let frames = Frames()
        let window = host(VStack(spacing: 0) {
            ForEach(states.indices, id: \.self) { index in
                Text("100003F00").frame(maxWidth: .infinity, alignment: .leading)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.values["own\(index)"] = $0 }
                    .lumenListingRow(states[index])
            }
            Text("100003F00").frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.values["lanes"] = $0 }
                .lumenListingRow(states[3], drawsLeadingMarks: false)
        }, size: CGSize(width: 300, height: 120))
        defer { window.close() }
        for index in states.indices {
            // A bar of 3, a gap of 1 and the patch mark of 3.
            XCTAssertGreaterThan(frames.values["own\(index)"]?.minX ?? 0, 7, "state \(index)")
            XCTAssertEqual(frames.values["own\(index)"]?.minX, frames.values["own0"]?.minX, "state \(index) lines up")
        }
        XCTAssertEqual(frames.values["lanes"]?.minX, 0, "lanes draw the marks, so the row keeps its whole width")
    }

    func testAUnitStandsAsFarFromTheStepperAsALabelFromItsField() {
        let metrics = LumenMetrics.standard
        func width(_ view: some View) -> CGFloat { NSHostingView(rootView: view.lumenPaletteRoot()).fittingSize.width }
        let gap = width(LumenNumberField(value: .constant(5), in: 0...9, unit: "tokens", width: 52))
            - width(LumenNumberField(value: .constant(5), in: 0...9, width: 52))
            - width(Text("tokens").font(metrics.typography.caption))
        XCTAssertEqual(gap, metrics.spacing.s3, accuracy: 1)
    }

    /// A settings row reaches the trailing edge of a plain `Form` in a settings window.
    func testASettingsRowReachesTheEdgeOfAPlainForm() throws {
        let frames = Frames()
        let window = host(LumenSettingsSidebarView([
            LumenSettingsCategory(id: "a", title: "A", systemImage: "gearshape", hue: .hueBlue) {
                Form {
                    LumenSettingsRow("Provider") {
                        Text("Local").onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.values["value"] = $0 }
                    }
                    Color.clear.frame(height: 10)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.values["row"] = $0 }
                }
                .formStyle(.grouped)
            },
        ]), size: CGSize(width: 900, height: 420))
        defer { window.close() }
        let row = try XCTUnwrap(frames.values["row"])
        XCTAssertGreaterThan(row.width, 500, "wider than a row on its own")
        XCTAssertEqual(try XCTUnwrap(frames.values["value"]).maxX, row.maxX, accuracy: 1)
    }

    /// A console with more lines than fit opens at its newest one.
    func testAConsoleOpensAtItsNewestLineAndFollowsNewOnes() throws {
        let lines = Lines(), window = host(Console(lines: lines), size: CGSize(width: 400, height: 200))
        defer { window.close() }
        func scrolls(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrolls) }
        let scroll = try XCTUnwrap(scrolls(try XCTUnwrap(window.contentView)).first { ($0.documentView?.frame.height ?? 0) > 1000 })
        for when in ["opened", "with ten more lines"] {
            let height = try XCTUnwrap(scroll.documentView).frame.height
            XCTAssertEqual(scroll.documentVisibleRect.maxY, height, accuracy: 8, "\(when), but for the room below the last line")
            lines.all += (0..<10).map { LumenConsoleLine(.output, "new \($0)") }
            for _ in 0..<15 { RunLoop.current.run(until: Date().addingTimeInterval(0.02)) }
        }
    }
}
