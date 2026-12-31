import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenCatalog
@_spi(LayoutAudit) @testable import LumenUI

private let wrapped = "rendered-label-wrap"

/// Shared offscreen host for the text rules. SwiftUI creates text accessibility nodes only
/// while accessibility is active, so the host turns it on for the test process.
@MainActor class LumenTextDefectCase: XCTestCase {
    struct Cell {
        let scale: Double
        let dark: Bool
        var label: String { "scale=\(scale) \(dark ? "dark" : "light")" }
    }
    static let cells = [Cell(scale: 1, dark: false), Cell(scale: 1.3, dark: false),
                        Cell(scale: 1, dark: true), Cell(scale: 1.3, dark: true)]

    func host<V: View>(_ view: V, size: CGSize, cell: Cell) -> NSWindow {
        _ = NSApplication.shared
        _ = (NSApp as AnyObject).perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"),
                                         with: NSNumber(value: true), with: "AXEnhancedUserInterface" as NSString)
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: cell.dark ? .darkAqua : .aqua)
        let hosting = NSHostingView(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .lumenPaletteRoot().lumenTextScale(cell.scale))
        hosting.sizingOptions = []
        hosting.sceneBridgingOptions = [.toolbars, .title]
        window.contentView = hosting
        window.setContentSize(size)
        LumenHeadlessHost.order(window)
        settle(window)
        return window
    }

    override func tearDown() async throws {
        _ = (NSApp as AnyObject?)?.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"),
                                           with: NSNumber(value: false), with: "AXEnhancedUserInterface" as NSString)
        try await super.tearDown()
    }

    func settle(_ window: NSWindow) {
        for _ in 0..<25 {
            (window.contentView?.superview)?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
    }

    func analyze(_ window: NSWindow) throws -> LumenRenderedAudit.Result {
        try LumenRenderedAudit.analyze(LumenRenderedAudit.capture(in: window))
    }

    func audit<V: View>(_ view: V, size: CGSize, cell: Cell) throws -> LumenRenderedAudit.Result {
        let window = host(view, size: size, cell: cell)
        defer { window.close() }
        return try analyze(window)
    }

    /// A blank 200 x 100 capture at 2x with the given elements, for exemptions that must differ
    /// in exactly one fact.
    func blank(_ elements: [LumenRenderedAudit.Element],
               draw: (CGContext) -> Void = { _ in }) throws -> LumenRenderedAudit.Capture {
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let context = try XCTUnwrap(CGContext(data: nil, width: 400, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.scaleBy(x: 2, y: 2)
        context.setFillColor(NSColor.white.cgColor)
        context.fill(frame)
        draw(context)
        var capture = LumenRenderedAudit.Capture(image: try XCTUnwrap(context.makeImage()), frame: frame,
            usable: frame, chrome: .zero, exclusions: [], elements: [], clips: [],
            drawingBounds: [], margin: nil, scaffoldMargins: [], reports: [])
        capture.texts = elements
        return capture
    }

    func text(_ source: String, frame: CGRect = CGRect(x: 20, y: 40, width: 100, height: 20),
              identity: String = "text") -> LumenRenderedAudit.Element {
        var element = LumenRenderedAudit.Element(identity: identity, ancestors: [], frame: frame,
                                                 source: source, control: false, clip: nil)
        element.drawnText = true
        return element
    }
}

@MainActor final class LumenLabelWrapTests: LumenTextDefectCase {
    /// Narrow enough that the segmented picker's own label breaks inside both of its words.
    private static let width: CGFloat = 394

    private struct OriginalPicker: View {
        var body: some View {
            Picker("Preview width", selection: .constant(1)) {
                Text("Compact · 440 pt").tag(1); Text("Regular · 640 pt").tag(2); Text("Wide · 900 pt").tag(3)
            }
            .pickerStyle(.segmented)
            .frame(width: LumenLabelWrapTests.width)
            .padding(20)
        }
    }

    /// The first accessibility query can lay a window out again (a segmented picker widens). The
    /// capture's pixels and text frames must come from the same layout.
    func testFirstCaptureFramesMatchItsPixels() throws {
        let view = VStack {
            Button("Open Fixture") {}
            Picker("Editor mode", selection: .constant("Source")) {
                ForEach(["Source", "Preview", "Compare"], id: \.self) { name in
                    // The marking that makes SwiftUI widen the picker on the first query.
                    Text(name).background { Color.clear.accessibilityHidden(true) }.tag(name)
                }
            }.pickerStyle(.segmented)
            Spacer()
        }.frame(maxWidth: .infinity)
        for cell in Self.cells {
            let window = host(view, size: CGSize(width: 832, height: 592), cell: cell)
            let capture = try LumenRenderedAudit.capture(in: window)
            let result = try LumenRenderedAudit.analyze(capture)
            window.close()
            let node = try XCTUnwrap(capture.texts.first { $0.source == "Editor mode" }, cell.label)
            let line = try XCTUnwrap(result.lines.first { $0.text == "Editor mode" },
                                     "\(cell.label): \(result.lines.map(\.text))")
            XCTAssertTrue(node.frame.insetBy(dx: -3, dy: -3).contains(CGPoint(x: line.frame.midX, y: line.frame.midY)),
                          "\(cell.label): node=\(node.frame) line=\(line.frame)")
        }
    }

    func testSegmentedPickerLabelAndCorrectedTwin() throws {
        let size = CGSize(width: 760, height: 220)
        for cell in Self.cells {
            let window = host(OriginalPicker(), size: size, cell: cell)
            let capture = try LumenRenderedAudit.capture(in: window)
            let label = try XCTUnwrap(capture.texts.first { $0.source == "Preview width" }).frame
            let broken = try LumenRenderedAudit.analyze(capture)
            window.close()
            XCTAssertEqual(broken.findings.map(\.rule), [wrapped], "\(cell.label): \(broken.findings)")
            XCTAssertTrue(broken.findingRects.allSatisfy { $0.intersects(label) }, "\(cell.label): \(broken.findingRects)")
            XCTAssertEqual(broken.unresolved[wrapped, default: 0], 0, "\(cell.label): \(broken.lines.map(\.text))")
            let twin = try audit(CatalogPreviewWidthPicker(width: .constant(640))
                .frame(width: Self.width).padding(20), size: size, cell: cell)
            XCTAssertEqual(twin.findings, [], cell.label)
            XCTAssertEqual(twin.unresolved[wrapped, default: 0], 0, cell.label)
        }
    }

    private struct ByDesign: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                LumenPropertyRow(label: "Symbol", value: "square.grid.3x3.fill").frame(width: 190)
                LumenPropertyRow(label: "Symbol", value: "wrench.and.screwdriver.fill").frame(width: 190)
                LumenMetadataRow(label: "Digest", value: "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08")
                    .frame(width: 260)
                LumenMetadataRow(label: "Path", value: "/Volumes/Archive/Projects/quarterly/reports/summary.pdf")
                    .frame(width: 260)
                LumenListRow("Quarterly report", detail: "Updated yesterday").frame(width: 220)
                Text("A wrapped paragraph breaks between its words and never inside an ordinary one of them.")
                    .frame(width: 180, alignment: .leading)
                TextEditor(text: .constant("Preview width information")).frame(width: 60, height: 90)
            }
            .padding(20)
        }
    }

    /// An AppKit label with automatic hyphenation, narrow enough to hyphenate a long word.
    private struct HyphenatingLabel: NSViewRepresentable {
        func makeNSView(context: Context) -> NSTextField {
            let style = NSMutableParagraphStyle()
            style.hyphenationFactor = 1
            let field = NSTextField(wrappingLabelWithString: "")
            field.attributedStringValue = NSAttributedString(string: "internationalization", attributes: [
                .paragraphStyle: style, .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor,
            ])
            return field
        }
        func updateNSView(_ view: NSTextField, context: Context) {}
        func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
            CGSize(width: 80, height: 48)
        }
    }

    private struct Hyphenated: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                HyphenatingLabel()
                Text("\u{8A2D}\u{5B9A}\u{753B}\u{9762}\u{306E}\u{5E45}\u{3092}\u{5909}\u{66F4}\u{3059}\u{308B}")
                    .frame(width: 60, alignment: .leading)
            }
            .padding(20)
        }
    }

    func testCleanControls() throws {
        for cell in Self.cells {
            let window = host(Hyphenated(), size: CGSize(width: 420, height: 320), cell: cell)
            let texts = try LumenRenderedAudit.capture(in: window).texts
            window.close()
            XCTAssertEqual(texts.filter { $0.source == "internationalization" }.count, 1,
                           "one label, one entry: \(texts.map { "\($0.source) \($0.frame)" })")
            for (name, result) in [("by design", try audit(ByDesign(), size: CGSize(width: 420, height: 620), cell: cell)),
                                   ("hyphenated and unspaced", try audit(Hyphenated(), size: CGSize(width: 420, height: 320), cell: cell))] {
                XCTAssertEqual(result.findings.filter { $0.rule == wrapped }, [], "\(name) \(cell.label)")
                if name != "by design" {
                    // Both halves must be read, or the hyphen exemption was never asked anything.
                    let read = result.lines.map(\.text)
                    XCTAssertTrue(read.contains { $0.hasSuffix("-") } && read.contains { $0.hasSuffix("ation") },
                                  "\(cell.label): \(read)")
                }
                print("WRAP-CONTROL \(name) \(cell.label): lines=\(result.lines.map(\.text)) other=\(result.findings.map(\.rule)) unresolved=\(result.unresolved)")
            }
        }
    }

    /// Lines drawn as solid bars, top to bottom, inside one drawn-text element.
    private func wrap(_ source: String, _ reads: [String], confidence: Float = 1, inkPixels: Int = 50,
                      offset: CGFloat = 0, element change: (inout LumenRenderedAudit.Element) -> Void = { _ in },
                      capture edit: (inout LumenRenderedAudit.Capture) -> Void = { _ in }) throws -> LumenRenderedAudit.Result {
        var element = text(source, frame: CGRect(x: 10, y: 10, width: 180, height: 80))
        change(&element)
        let frames = reads.indices.map {
            CGRect(x: 20 + CGFloat($0) * offset, y: 70 - CGFloat($0) * 22, width: 60, height: 14)
        }
        var capture = try blank([element]) { context in
            context.setFillColor(NSColor.black.cgColor)
            for frame in frames { context.fill(frame.insetBy(dx: 6, dy: 3)) }
        }
        edit(&capture)
        return try LumenRenderedAudit.analyze(capture, recognizedLines: zip(reads, frames).map {
            .init(text: $0.0, frame: $0.1, confidence: confidence, inkPixels: inkPixels)
        })
    }

    private func flagged(_ result: LumenRenderedAudit.Result) -> Bool {
        result.findings.contains { $0.rule == wrapped }
    }

    func testEachExemptionDiffersInOneFact() throws {
        XCTAssertTrue(flagged(try wrap("Preview width", ["Previ", "ew width"])))
        XCTAssertTrue(flagged(try wrap("Preview width", ["widt", "h"])))
        XCTAssertFalse(flagged(try wrap("Preview width", ["widt", "z"])), "the pair must be in the source")
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"]) { $0.wrapsByCharacter = true }))
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"]) { $0.textView = true }))
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"]) { $0.drawnText = false }))
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"], confidence: 0.3)))
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"], inkPixels: 3)))
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"], offset: 70)), "side by side")
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ-", "ew width"])), "hyphenated")
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew wid…"])), "ellipsis")
        XCTAssertFalse(flagged(try wrap("Preview width panel", ["Previ", "ew width", "pan…"], element: { _ in },
                                        capture: { $0 = self.withElements($0) })), "already truncated")
        XCTAssertTrue(flagged(try wrap("Preview width panel", ["Previ", "ew width", "panel"], element: { _ in },
                                       capture: { $0 = self.withElements($0) })))
        let item = LumenBarItemReport(bar: "toolbar", label: "Preview width", role: .label, mode: .full,
            ideal: CGSize(width: 100, height: 16), frame: CGRect(x: 10, y: 10, width: 180, height: 80),
            truncation: .tail, fontSize: 13, textScale: 1, pillFrame: nil)
        XCTAssertFalse(flagged(try wrap("Preview width", ["Previ", "ew width"], capture: { $0.barItems = [item] })))
        // Breaks that are not inside an ordinary word.
        for (source, reads) in [("Preview width", ["Preview", "width"]), ("grid.sample", ["grid.", "sample"]),
                                ("grid/sample", ["grid/", "sample"]), ("grid_sample", ["grid_", "sample"]),
                                ("grid:sample", ["grid:", "sample"]), ("extra\u{00AD}ordinary", ["extra", "ordinary"]),
                                ("extra\u{200B}ordinary", ["extra", "ordinary"]), ("LumenWindow", ["Lumen", "Window"]),
                                ("release2024notes", ["release2024no", "tes"]), ("an ox", ["an o", "x"]),
                                ("Sidebar Sidebar", ["Side", "bar"]), ("Preview in form inform", ["in", "form"]),
                                ("\u{8A2D}\u{5B9A}\u{753B}\u{9762}\u{306E}\u{5E45}", ["\u{8A2D}\u{5B9A}\u{753B}", "\u{9762}\u{306E}\u{5E45}"]),
                                ("\u{C124}\u{C815}\u{D654}\u{BA74}\u{B108}\u{BE44}", ["\u{C124}\u{C815}\u{D654}", "\u{BA74}\u{B108}\u{BE44}"])] {
            XCTAssertFalse(flagged(try wrap(source, reads)), "\(source): \(reads)")
        }
        XCTAssertTrue(flagged(try wrap("Sidebar", ["Side", "bar"])))
        let unmatched = try wrap("Preview width", ["Qrs", "tuv"])
        XCTAssertFalse(flagged(unmatched))
        XCTAssertEqual(unmatched.unresolved[wrapped], 1)
        XCTAssertNil(try wrap("Preview width", ["Preview", "width"]).unresolved[wrapped])
    }

    private func withElements(_ capture: LumenRenderedAudit.Capture) -> LumenRenderedAudit.Capture {
        var copy = LumenRenderedAudit.Capture(image: capture.image, frame: capture.frame, usable: capture.usable,
            chrome: capture.chrome, exclusions: capture.exclusions, elements: capture.texts, clips: [],
            drawingBounds: [], margin: nil, scaffoldMargins: [], reports: [])
        copy.texts = capture.texts
        return copy
    }
}

private let nonuniform = "text-scale-uniformity"

@MainActor final class LumenTextScaleUniformityTests: LumenTextDefectCase {
    @Observable final class Scale { var value = 1.0 }

    private enum Fixture { case ignoresScale, oneFixed, declaredFixed, allScale, hierarchy, small }

    private struct Labels: View {
        let fixture: Fixture
        @Environment(\.lumenMetrics) private var metrics

        var body: some View {
            VStack(alignment: .leading, spacing: 24) {
                switch fixture {
                case .ignoresScale:
                    Text("Highlighted project").font(.system(size: 13))
                    Text("Delayed shipments").font(.system(size: 15))
                case .oneFixed:
                    Text("Highlighted project").font(metrics.typography.body)
                    Text("Delayed shipments").font(.system(size: 13))
                case .declaredFixed:
                    Text("Highlighted project").font(metrics.typography.body)
                    Text("Delayed shipments").font(.system(size: 13)).lumenFixedTextSize()
                case .allScale:
                    Text("Highlighted project").font(metrics.typography.body)
                    Text("Delayed shipments").font(metrics.typography.body)
                case .hierarchy:
                    Text("Highlighted project").font(metrics.typography.body)
                    Text("Pending deliveries").font(metrics.typography.caption)
                    Text("Library shelf").lumenSectionLabel(.fgSecondary)
                case .small:
                    Text("Highlighted project").font(metrics.typography.body)
                    Text("tiny ornaments").font(.system(size: 5))
                }
            }
            .padding(32)
        }
    }

    private struct Root: View {
        let scale: Scale
        let fixture: Fixture
        var body: some View { Labels(fixture: fixture).lumenTextScale(scale.value) }
    }

    /// One window, captured before and after a live text-scale change.
    private func change(_ fixture: Fixture, dark: Bool) throws
        -> (base: LumenRenderedAudit.Result, scaled: LumenRenderedAudit.Result, result: LumenRenderedAudit.Result) {
        let scale = Scale()
        let window = host(Root(scale: scale, fixture: fixture), size: CGSize(width: 420, height: 260),
                          cell: Cell(scale: 1, dark: dark))
        defer { window.close() }
        let base = try analyze(window)
        scale.value = 1.3
        settle(window)
        let scaled = try analyze(window)
        return (base, scaled, LumenRenderedAudit.textScaleDifferential(base, scaled, ratio: 1.3))
    }

    func testBrokenWindowsAndCorrectedTwin() throws {
        for dark in [false, true] {
            for (fixture, targets) in [(Fixture.ignoresScale, ["Highlighted project", "Delayed shipments"]),
                                       (.oneFixed, ["Delayed shipments"])] {
                let (base, scaled, result) = try change(fixture, dark: dark)
                XCTAssertEqual(base.findings + scaled.findings, [], "\(fixture) dark=\(dark)")
                XCTAssertEqual(result.findings.map(\.rule), targets.map { _ in nonuniform }, "\(fixture) dark=\(dark): \(result.findings)")
                XCTAssertEqual(Set(result.findings.map(\.view)), Set(targets), "\(fixture) dark=\(dark): \(result.findings)")
                for (finding, rect) in zip(result.findings, result.findingRects) {
                    let line = try XCTUnwrap(scaled.lines.first { $0.text == finding.view })
                    XCTAssertTrue(rect.intersects(line.frame), "\(fixture) dark=\(dark): \(rect) \(line.frame)")
                }
                XCTAssertEqual(result.unresolved[nonuniform, default: 0], 0, "\(fixture) dark=\(dark)")
            }
            for fixture in [Fixture.allScale, .declaredFixed, .hierarchy] {
                let (_, _, result) = try change(fixture, dark: dark)
                XCTAssertEqual(result.findings, [], "\(fixture) dark=\(dark): \(result.findings)")
                XCTAssertEqual(result.unresolved[nonuniform, default: 0], 0, "\(fixture) dark=\(dark): \(result.lines.map(\.text))")
            }
            let (_, _, small) = try change(.small, dark: dark)
            XCTAssertEqual(small.findings, [], "dark=\(dark): \(small.findings)")
            XCTAssertGreaterThanOrEqual(small.unresolved[nonuniform, default: 0], 1,
                                        "dark=\(dark): \(small.lines.map(\.text))")
        }
    }

    /// Recognized lines over solid bars whose ink height in device pixels is `ink`.
    private func result(_ reads: [(String, Int)], confidence: Float = 1, fixed: [CGRect] = [],
                        width: Int = 400, bandInset: CGFloat = 0) throws -> LumenRenderedAudit.Result {
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100), scale = CGFloat(width) / 200
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: width / 2, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(NSColor.white.cgColor)
        context.fill(frame)
        context.setFillColor(NSColor.black.cgColor)
        var lines: [LumenRenderedAudit.Line] = []
        for (index, read) in reads.enumerated() {
            let ink = CGRect(x: 20, y: 70 - CGFloat(index) * 40, width: 40, height: CGFloat(read.1) / 2)
            context.fill(ink)
            lines.append(.init(text: read.0, frame: ink.insetBy(dx: -1, dy: -1 + bandInset), confidence: confidence,
                               inkPixels: 100))
        }
        var capture = LumenRenderedAudit.Capture(image: try XCTUnwrap(context.makeImage()), frame: frame, usable: frame,
            chrome: .zero, exclusions: [], elements: [], clips: [], drawingBounds: [], margin: nil,
            scaffoldMargins: [], reports: [])
        capture.fixedTextRegions = fixed
        return try LumenRenderedAudit.analyze(capture, recognizedLines: lines)
    }

    func testEachExemptionDiffersInOneFact() throws {
        func compare(_ base: LumenRenderedAudit.Result, _ scaled: LumenRenderedAudit.Result,
                     ratio: CGFloat = 1.3) -> (Int, Int) {
            let result = LumenRenderedAudit.textScaleDifferential(base, scaled, ratio: ratio)
            return (result.findings.count, result.unresolved[nonuniform, default: 0])
        }
        let base = try result([("Label", 20)])
        XCTAssertTrue(compare(base, try result([("Label", 20)])) == (1, 0), "unscaled")
        XCTAssertTrue(compare(base, try result([("Label", 26)])) == (0, 0), "scaled")
        XCTAssertTrue(compare(base, try result([("Label", 34)])) == (1, 0), "scaled too far")
        XCTAssertTrue(compare(base, try result([("Label", 20)], fixed: [CGRect(x: 10, y: 60, width: 80, height: 30)])) == (0, 0))
        XCTAssertTrue(compare(base, try result([("Other", 20)])) == (0, 0), "read differently")
        XCTAssertTrue(compare(base, try result([("Label", 20)], confidence: 0.3)) == (0, 0), "unsure read")
        XCTAssertTrue(compare(base, try result([("Label", 20), ("Label", 20)])) == (0, 0), "not unique")
        XCTAssertTrue(compare(base, try result([("Label", 20)], width: 200)) == (0, 1), "another pixel scale")
        XCTAssertTrue(compare(base, try result([("Label", 20)]), ratio: 1.05) == (0, 1), "ratio too small to tell")
        XCTAssertTrue(compare(try result([("Label", 10)]), try result([("Label", 10)])) == (0, 1), "too small to tell")
        XCTAssertTrue(compare(base, try result([("Label", 20)], bandInset: 3)) == (0, 1), "ink reaches the search edge")
    }
}
