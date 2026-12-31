import AppKit
import SwiftUI
import XCTest
import LumenTestSupport
import LumenTokens
@_spi(LayoutAudit) @testable import LumenUI

/// The workspace's ambient wash covers the window's own surfaces and leaves an app's nested split
/// view clean.
@MainActor
final class LumenAmbientWashNestedSplitTests: XCTestCase {
    private struct NestedDetail: View {
        var body: some View {
            NavigationSplitView(columnVisibility: .constant(.all)) {
                List { Text("Source A"); Text("Source B") }
            } detail: {
                VStack(spacing: 0) {
                    Color.orange.frame(height: 60)
                    Button("Open Fixture") {}
                    ForEach(0..<4) { Text("Detail row \($0)") }
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @Observable final class Content {
        var nested: Bool
        init(nested: Bool) { self.nested = nested }
    }

    private struct Subject: View {
        let wash: LumenAmbientWash
        let content: Content
        var body: some View {
            LumenWorkspaceWindow(panels: .constant(LumenWorkspacePanels())) {
                ZStack { if content.nested { NestedDetail().transition(.opacity) } else { Color.orange } }
            } sidebar: {
                VStack { Text("Workspace sidebar"); Spacer() }
            } inspector: {
                Color.clear
            } bottom: {
                Color.clear
            } topLeading: {
                Text("Project")
            }
            .ambientWash(wash)
            .lumenPaletteRoot()
            .environment(\.appearsActive, true)   // the glow shows only in an active window
        }
    }

    private struct Rendered {
        let window: NSWindow
        let host: NSView
        let content: Content
        let bitmap: NSBitmapImageRep
    }

    private func render(_ wash: LumenAmbientWash, nested: Bool = true, dark: Bool = false,
                        size: CGSize = CGSize(width: 1100, height: 640)) throws -> Rendered {
        let content = Content(nested: nested)
        let host = NSHostingView(rootView: Subject(wash: wash, content: content))
        host.sizingOptions = []
        let window = LumenHeadlessHost.window(contentRect: CGRect(origin: .zero, size: size),
                                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                                              backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.contentView = host
        for _ in 0..<12 {
            (host.superview ?? host).layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        }
        let bitmap = NSBitmapImageRep(cgImage: try LumenRenderedAudit.capture(in: window).image)
        return Rendered(window: window, host: host, content: content, bitmap: bitmap)
    }

    private func pixel(_ rendered: Rendered, _ point: CGPoint) -> [Int] {
        let bitmap = rendered.bitmap
        let scale = CGFloat(bitmap.pixelsWide) / rendered.host.bounds.width
        let color = bitmap.colorAt(x: Int(point.x * scale), y: Int(point.y * scale))!.usingColorSpace(.deviceRGB)!
        return [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * 255).rounded()) }
    }

    func testTheWashStopsAtANestedSplitAndKeepsTheWorkspaceSidebar() throws {
        let washed = try render(.falling)
        defer { washed.window.close() }
        let clean = try render(.none)
        defer { clean.window.close() }

        let capture = try LumenRenderedAudit.capture(in: washed.window)
        let wash = try XCTUnwrap(capture.fullBleedWashes.first, "the wash declares its geometry")
        XCTAssertFalse(wash.excluded.isEmpty, "a nested split is excluded from the declared wash")

        // The nested split's own frame, in window coordinates (top-left origin, host space).
        let nested = LumenOwnSplits.nestedFrames(in: washed.window, relativeTo: washed.host)
        XCTAssertEqual(nested.count, 1, "\(nested)")
        let frame = try XCTUnwrap(nested.first)
        XCTAssertGreaterThan(frame.width, 300)
        let screenFrame = washed.window.convertToScreen(washed.host.convert(frame, to: nil))
        XCTAssertEqual(wash.excluded.count, 1)
        let hole = try XCTUnwrap(wash.excluded.first)
        XCTAssertEqual(hole.minX, screenFrame.minX, accuracy: 1.5)
        XCTAssertEqual(hole.minY, screenFrame.minY, accuracy: 1.5)
        XCTAssertEqual(hole.width, screenFrame.width, accuracy: 1.5)
        XCTAssertEqual(hole.height, screenFrame.height, accuracy: 1.5)
        // The audit's contrast model: no wash pigment inside the hole, some outside it.
        let inside = CGPoint(x: screenFrame.midX, y: screenFrame.maxY - 12)
        XCTAssertFalse(wash.excluded.filter { $0.contains(inside) }.isEmpty)

        // Pixels: inside the nested split's top region the wash is absent; the workspace's own
        // sidebar top is still washed.
        let top = CGPoint(x: frame.midX + 40, y: frame.minY + 12)
        let inner = pixel(washed, top), innerClean = pixel(clean, top)
        for (a, b) in zip(inner, innerClean) { XCTAssertEqual(a, b, accuracy: 2, "nested top \(inner) vs \(innerClean)") }
        let sidebar = CGPoint(x: 60, y: 200)
        let own = pixel(washed, sidebar), ownClean = pixel(clean, sidebar)
        XCTAssertGreaterThan(zip(own, ownClean).map { abs($0 - $1) }.max() ?? 0, 4,
                             "the workspace's own sidebar keeps the wash: \(own) vs \(ownClean)")
    }

    /// Added light would whiten the ink of a light window. There the wash tints, and what the audit
    /// computes for the ground is what is drawn; in a dark window it goes on adding light.
    func testTheWashNeverWhitensALightWindow() throws {
        for dark in [false, true] {
            let washed = try render(.falling, nested: false, dark: dark)
            defer { washed.window.close() }
            let clean = try render(.none, nested: false, dark: dark)
            defer { clean.window.close() }
            let wash = try XCTUnwrap(LumenRenderedAudit.capture(in: washed.window).fullBleedWashes.first)
            XCTAssertEqual(wash.tints, !dark)
            for y in stride(from: 60.0, to: 300, by: 40) {
                let point = CGPoint(x: 40, y: y)
                let drawn = pixel(washed, point), ground = pixel(clean, point)
                for (a, b) in zip(drawn, ground) {
                    if dark { XCTAssertGreaterThanOrEqual(a, b - 1, "dark, y \(y)") } else { XCTAssertLessThanOrEqual(a, b + 1, "light, y \(y)") }
                }
                let screen = washed.window.convertToScreen(washed.host.convert(CGRect(origin: point, size: .zero), to: nil)).origin
                let model = wash.applied(to: (Double(ground[0]), Double(ground[1]), Double(ground[2])), at: screen)
                for (a, b) in zip(drawn, [model.0, model.1, model.2]) {
                    XCTAssertEqual(Double(a), b, accuracy: 6, "\(dark ? "dark" : "light"), y \(y): \(drawn) for \(model)")
                }
            }
        }
    }

    func testAWorkspaceWithoutANestedSplitDeclaresNoHoles() throws {
        let plain = try render(.falling, nested: false)
        defer { plain.window.close() }
        let capture = try LumenRenderedAudit.capture(in: plain.window)
        XCTAssertEqual(capture.fullBleedWashes.first?.excluded.count, 0)
    }

    func testTheHoleFollowsAResize() throws {
        let rendered = try render(.falling)
        defer { rendered.window.close() }
        let before = LumenOwnSplits.nestedFrames(in: rendered.window, relativeTo: rendered.host)
        rendered.window.setContentSize(CGSize(width: 900, height: 600))
        for _ in 0..<10 {
            (rendered.host.superview ?? rendered.host).layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        }
        let capture = try LumenRenderedAudit.capture(in: rendered.window)
        let after = LumenOwnSplits.nestedFrames(in: rendered.window, relativeTo: rendered.host)
        XCTAssertNotEqual(before, after)
        let hole = try XCTUnwrap(capture.fullBleedWashes.first?.excluded.first)
        let screen = rendered.window.convertToScreen(rendered.host.convert(try XCTUnwrap(after.first), to: nil))
        XCTAssertEqual(hole.width, screen.width, accuracy: 1.5)
    }

    /// A split view can leave at the end of an animation, when nothing lays out any more.
    func testTheHoleComesAndGoesWithTheSplit() throws {
        let rendered = try render(.falling, nested: false)
        defer { rendered.window.close() }
        for nested in [true, false, true, false] {
            withAnimation(.easeOut(duration: 0.1)) { rendered.content.nested = nested }
            for _ in 0..<12 {
                (rendered.host.superview ?? rendered.host).layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.03))
            }
            let capture = try LumenRenderedAudit.capture(in: rendered.window)
            XCTAssertEqual(capture.fullBleedWashes.first?.excluded.count, nested ? 1 : 0, nested ? "it came" : "it has gone")
        }
    }

    /// Writes proof renders when LUMEN_WASH_RENDER_DIR is set.
    func testWriteProofRenders() throws {
        guard let dir = ProcessInfo.processInfo.environment["LUMEN_WASH_RENDER_DIR"] else { throw XCTSkip("no render dir") }
        for dark in [false, true] {
            let rendered = try render(.falling, dark: dark)
            defer { rendered.window.close() }
            let data = try XCTUnwrap(rendered.bitmap.representation(using: .png, properties: [:]))
            let none = try render(.none, dark: dark)
            defer { none.window.close() }
            try XCTUnwrap(none.bitmap.representation(using: .png, properties: [:]))
                .write(to: URL(fileURLWithPath: dir).appendingPathComponent("none-\(dark ? "dark" : "light").png"))
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("wash-\(dark ? "dark" : "light").png"))
        }
    }
}
