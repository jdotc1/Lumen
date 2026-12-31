import AppKit
import LumenConformance
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// The looks PRINCIPLES §6, §7, §9 and §10 settle, each checked on what is drawn or laid out, with a
/// source scan where the rule is "always use this one".
@MainActor
final class LumenVisualRulesTests: XCTestCase {
    private static let registry = LumenRegistry(packs: [.core, .chart])
    private static var variants: [LumenSnapshot.Variant] { LumenSnapshot.Variant.all(for: registry.galleryThemes) }

    // MARK: Title bar

    // The title bar's color runs the window's full width in both chrome styles: no strip of the
    // sidebar's own above it.
    func testLibraryTitleBarIsOneColorAcross() throws { try assertOneColorAcross("library") { LibraryWindowFixture() } }
    func testWorkspaceTitleBarIsOneColorAcross() throws { try assertOneColorAcross("workspace") { workspace } }
    /// A window without a toolbar, whose content's own backgrounds show in the title bar.
    func testWizardTitleBarIsOneColorAcross() throws { try assertOneColorAcross("wizard") { wizard } }

    private func assertOneColorAcross<Content: View>(_ name: String, @ViewBuilder _ content: () -> Content) throws {
        for style in [LumenChromeStyle.drawn, .glass] {
            for variant in Self.variants {
                for active in [true, false] {
                    try assertOneColorAcross(try window(variant, size: CGSize(width: 1000, height: 540), active: active, style: style, content),
                                             "\(name) \(variant.label) \(style) active=\(active)")
                }
            }
        }
    }

    /// Two lines the toolbar's items don't reach, near the title bar's top and bottom edges.
    private func assertOneColorAcross(_ shot: Shot, _ label: String) throws {
        XCTAssertGreaterThan(shot.titleBar, 30, "\(label): no title bar")
        for y in [3, shot.titleBar - 4] {
            // Medians: the gradient is dithered, and a toolbar button's shadow reaches the lower line.
            func median(_ from: CGFloat, _ to: CGFloat) throws -> [Int] {
                let row = try stride(from: from, to: to, by: 2).map { try shot.color($0, y) }
                return (0..<3).map { channel in row.map { $0[channel] }.sorted()[row.count / 2] }
            }
            let overSidebar = try median(24, 170), rest = try median(300, shot.size.width - 24)
            XCTAssertLessThanOrEqual(difference(overSidebar, rest), 2, "\(label): \(overSidebar) over the sidebar, \(rest) beyond it, at y=\(y)")
        }
    }

    /// A window that an app makes itself has the system's title bar. In a workspace that covered Lumen's color wherever
    /// no sidebar showed, and above a top bar in a row of its own always, so the title bar was another gray than the bar.
    func testAnAppsOwnWindowHasLumensTitleBar() throws {
        let variant = try XCTUnwrap(Self.variants.first { $0.label == "standard-dark" })
        for kind in LumenSideRegionTests.Kind.allCases {
            for (sidebar, active) in [(false, true), (true, true), (false, false)] where kind.hasSidebar || !sidebar {
                func shot(systemTitleBar: Bool) throws -> Shot {
                    let app = LumenSideRegionTests.App()
                    (app.sidebar, app.inspector) = (sidebar, false)
                    return try window(variant, size: CGSize(width: 900, height: 200), active: active, systemTitleBar: systemTitleBar) { kind.window(app) }
                }
                let lumens = try shot(systemTitleBar: false), apps = try shot(systemTitleBar: true)
                for y in [3, lumens.titleBar - 4] {
                    for x in [100.0, 450, 800] {
                        assertClose(try apps.color(x, y), try lumens.color(x, y), "\(kind) sidebar=\(sidebar) active=\(active) at \(x), \(y)")
                    }
                }
            }
        }
    }

    /// However long the title is, what follows it in the bar starts at least 12 pt later.
    func testTitleKeepsItsDistance() throws {
        let variant = try XCTUnwrap(Self.variants.first { $0.label == "standard-light" })
        for width in [120.0, 400] {
            let shot = try window(variant) {
                LumenWorkspaceWindow(panels: .constant(LumenWorkspacePanels(leading: false, bottom: false, trailing: false))) {
                    Color.clear
                } sidebar: { EmptyView() } inspector: { EmptyView() } bottom: { EmptyView() } topLeading: {
                    Color(.sRGB, red: 1, green: 0, blue: 0).frame(width: width, height: 16)
                } topCenter: {
                    Color(.sRGB, red: 0, green: 0, blue: 1).frame(width: 160, height: 16)
                }
            }
            let y = shot.titleBar / 2
            var red: [CGFloat] = [], blue: [CGFloat] = []
            for x in stride(from: 0, to: shot.size.width, by: 0.5) {
                let c = try shot.color(x, y)
                if c[0] > 200, c[1] < 90, c[2] < 90 { red.append(x) }
                if c[2] > 200, c[0] < 90, c[1] < 90 { blue.append(x) }
            }
            // The close button is red too, so only what is as wide as the title counts.
            let title = try XCTUnwrap(red.last), next = try XCTUnwrap(blue.first)
            XCTAssertGreaterThan(red.count, Int(width), "title not drawn")
            XCTAssertGreaterThanOrEqual(next - title - 0.5, LumenMetrics.standard.spacing.s5, "gap after a \(width) pt title")
        }
    }

    // MARK: Icons

    /// A bare icon in a hue reads at 3:1 wherever Lumen draws one, in every theme and look; a hue that
    /// already reads there is left alone.
    func testColoredIconsRead() throws {
        let hues: [LumenToken] = [.hueViolet, .hueIndigo, .hueBlue, .hueTeal, .hueGreen, .hueYellow, .hueOrange, .hueRed, .huePink, .hueGraphite]
        let grounds: [LumenToken] = [.bgCanvas, .bgInset, .bgElevated, .sidebarBackground, .sidebarRowSelected, .titlebarActiveTop]
        var moved = 0
        for variant in Self.variants {
            let palette = LumenSnapshot.store(for: variant, registry: Self.registry).resolvedPalette()
            let dark = variant.colorScheme == .dark
            for name in [dark ? .darkAqua : .aqua, dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua] as [NSAppearance.Name] {
                try XCTUnwrap(NSAppearance(named: name)).performAsCurrentDrawingAppearance {
                    let read = { (color: Color) in LumenColor(NSColor(color), in: .displayP3)! }
                    for ground in grounds {
                        let paper = read(palette[ground]).over(read(palette[.bgCanvas]))
                        for hue in hues {
                            let own = read(palette[hue]), ink = read(palette.symbolInk(hue, on: ground))
                            let label = "\(variant.label) \(name.rawValue) \(hue.rawValue) on \(ground.rawValue)"
                            XCTAssertGreaterThanOrEqual(ink.over(paper).contrastRatio(against: paper, in: .displayP3), 3, label)
                            if own.over(paper).contrastRatio(against: paper, in: .displayP3) >= LumenColor.symbolContrast {
                                XCTAssertLessThan(own.perceptualDistance(to: ink, in: .displayP3), 0.004, "\(label): changed needlessly")
                            } else {
                                moved += 1
                            }
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(moved, 0, "no built-in hue needs the rule, so this proves nothing")
    }

    /// Only the lightness moves, and only as far as it must.
    func testReadingColorKeepsItsHue() {
        let yellow: LumenColor = "#FFCC00", white: LumenColor = "#FFFFFF"
        let ink = yellow.reading(on: white)
        XCTAssertGreaterThanOrEqual(ink.contrastRatio(against: white), 3)
        XCTAssertLessThan(ink.contrastRatio(against: white), 3.2)
        XCTAssertLessThan(abs(atan2(ink.oklab.b, ink.oklab.a) - atan2(yellow.oklab.b, yellow.oklab.a)), 0.03)
        XCTAssertEqual(LumenColor("#1040A0").reading(on: white), "#1040A0")
        XCTAssertGreaterThanOrEqual(LumenColor("#202060").reading(on: "#101010").contrastRatio(against: "#101010"), 3)
    }

    func testNoIconDrawsAPlainHue() throws {
        let pattern = #"LumenSymbol\([^\n]*\n?[^\n]*foregroundStyle\([^\n]*palette\[[^\]\n]*[hH]ue\b[^\]\n]*\]"#
        assertNone(try offenders(of: pattern), "Icons in a plain hue; use palette.symbolInk(_:on:)")
    }

    /// Every name in a file list starts at one edge, whatever its icon's width.
    func testFileNamesStartAtOneEdge() throws {
        let icons = ["folder", "swift", "curlybraces", "photo", "text.alignleft", "doc", "link"]
        let widths = icons.map { icon in
            size(of: LumenChecklistTree([LumenChecklistNode(id: "a", title: "Name", systemImage: icon, hue: .hueBlue)],
                                        checked: .constant([]), selection: .constant(nil)).fixedSize()).width
        }
        XCTAssertEqual(widths.max()!, widths.min()!, accuracy: 0.01, "\(zip(icons, widths).map { "\($0): \($1)" })")
    }

    // MARK: Fields, pop-ups and charts

    /// The title alone sets a pop-up's text baseline, so it lines up with the words around it.
    func testPopUpsLineUpWithText() {
        let plain = baseline(of: Text("Default").font(LumenMetrics.standard.typography.body).frame(height: LumenMetrics.standard.layout.controlHeight))
        let controls: [(String, AnyView)] = [
            ("LumenPopUp", AnyView(LumenPopUp(selection: .constant("Default"), options: ["Default", "Glass"], title: { $0 }))),
            ("LumenInheritedPicker", AnyView(LumenInheritedPicker(selection: .constant("Default" as String?), options: ["Default", "Glass"], inherited: "Glass", title: { $0 }))),
            ("LumenPullDownButton", AnyView(LumenPullDownButton("Default", systemImage: "plus", showsTitle: true) { Button("One") {} })),
        ]
        for (name, control) in controls {
            XCTAssertEqual(baseline(of: control), plain, accuracy: 0.6, name)
        }
    }

    /// A histogram labels both ends of its scale, and as many edges between as fit.
    func testHistogramLabelsItsEdges() {
        let histogram = LumenHistogramPresentation(values: [0, 1, 1, 2, 3, 4, 8], binCount: 4)
        XCTAssertEqual(histogram.edges.map(histogram.label), ["0", "2", "4", "6", "8"])
        XCTAssertEqual(LumenHistogramPresentation(values: [0, 0.5], binCount: 4).edges.count, 5)
        XCTAssertTrue(LumenHistogramPresentation(values: []).edges.isEmpty)
        XCTAssertEqual(LumenHistogramPresentation.labelled(edges: 5, width: 400, labelWidth: 30), [0, 1, 2, 3, 4])
        XCTAssertEqual(LumenHistogramPresentation.labelled(edges: 0, width: 400, labelWidth: 30), [])
        for edges in 2...60 {
            for width in [80.0, 200, 640] {
                let shown = LumenHistogramPresentation.labelled(edges: edges, width: width, labelWidth: 34).sorted()
                XCTAssertEqual(shown.first, 0)
                XCTAssertEqual(shown.last, edges - 1)
                for (a, b) in zip(shown, shown.dropFirst()) where shown.count > 2 {
                    XCTAssertGreaterThanOrEqual(Double(b - a) * width / Double(edges - 1), 33.9, "\(edges) edges in \(width) pt")
                }
            }
        }
    }

    // MARK: Lists

    /// Tables and list boxes share one box: `radius.md`, a `border.default` hairline, and the one
    /// disabled fade.
    func testListBoxesShareOneLook() throws {
        XCTAssertEqual(LumenChromeKind.listBox.radius, \.md)
        struct Entry: Identifiable { let id = 1 }
        let size = CGSize(width: 320, height: 160)
        for label in ["standard-light", "standard-dark"] {
            let variant = try XCTUnwrap(Self.variants.first { $0.label == label })
            func edges(_ box: some View, enabled: Bool) throws -> [[Int]] {
                let shot = try window(variant, size: size, toolbar: false) {
                    box.frame(width: 280, height: 120).disabled(!enabled).padding(20)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.lumen(.bgCanvas))
                }
                // The left edge's hairline halfway down, and the fill beside it.
                return [try shot.color(20, 100), try shot.color(23, 100)]
            }
            let editor = LumenListEditor(items: .constant([]), addPrompt: "Add", minHeight: 80)
            let table = LumenTable([Entry()], selection: .constant(nil), minHeight: 120, columns: [.text("Name") { _ in "Row" }])
            let on = try (edges(editor, enabled: true), edges(table, enabled: true))
            let off = try (edges(editor, enabled: false), edges(table, enabled: false))
            assertClose(on.0[0], on.1[0], "\(label): border")
            assertClose(off.0[0], off.1[0], "\(label): disabled border")
            XCTAssertGreaterThan(difference(on.0[0], off.0[0]), 6, "\(label): a disabled list editor doesn't fade")
            XCTAssertGreaterThan(difference(on.1[0], off.1[0]), 6, "\(label): a disabled table doesn't fade")
        }
        assertNone(try offenders(of: #"background\(palette\[\.bgElevated\], in: \.rect\(cornerRadius: metrics\.radius\.md[^\n]*\)\s*\n\s*\.overlay \{\s*\n[^\n]*radius\.md[^\n]*borderDefault"#),
                   "A list box drawn by hand; use lumenChrome(.listBox)")
    }

    func testFileListRowsFollowDensity() {
        let nodes = (0..<10).map { LumenChecklistNode(id: "\($0)", title: "Name", systemImage: "doc", hue: .hueBlue) }
        func height(_ count: Int, _ density: LumenDensity) -> CGFloat {
            size(of: LumenChecklistTree(Array(nodes.prefix(count)), checked: .constant([]), selection: .constant(nil))
                .environment(\.lumenDensity, density).frame(width: 240)).height
        }
        for density in [LumenDensity.compact, .regular, .comfortable] {
            let row = density.rowHeight(in: LumenMetrics.standard.layout)
            XCTAssertEqual((height(10, density) - height(5, density)) / 5, row, accuracy: 1, "\(density)")
        }
        XCTAssertGreaterThan(height(5, .comfortable), height(5, .compact))
    }

    func testOneHoverFill() throws {
        assertNone(try offenders(of: #"palette\[\.bgHover\]\.opacity\((palette\.key\.raised|metrics\.layout\.hoverOpacity)"#, except: ["LumenUI/LumenChrome.swift"]),
                   "A hover fill written out; use palette.hoverFill(metrics)")
    }

    /// The title bar's glow leaves an inactive window, and so does its reach into the window.
    func testInactiveWindowHasNoGlow() throws {
        for variant in Self.variants {
            let shot = try window(variant, active: false) { workspace }
            let top = try shot.color(shot.size.width - 60, shot.titleBar + 6), bottom = try shot.color(shot.size.width - 60, shot.size.height - 20)
            XCTAssertLessThanOrEqual(difference(top, bottom), 1, "\(variant.label): glow below an inactive title bar")
        }
    }

    // MARK: Text size

    /// Icons and controls grow with the text; at the normal size, and below it, nothing moves.
    func testIconsAndControlsGrowWithText() {
        let normal = LumenMetrics.resolving(nil), large = LumenMetrics.resolving(nil, textScale: 1.3), small = LumenMetrics.resolving(nil, textScale: 0.9)
        func check(_ name: String, _ value: (LumenMetrics) -> CGFloat) {
            XCTAssertEqual(value(normal), value(.standard), name)
            XCTAssertEqual(value(small), value(.standard), "\(name) shrinks")
            XCTAssertEqual(value(large) / value(normal), 1.3, accuracy: 0.5 / value(normal) + 0.001, name)
        }
        for path in [\LumenMetrics.IconSize.micro, \.xsmall, \.small, \.regular, \.large, \.rowColumn, \.badge] { check("\(path)") { $0.iconSize[keyPath: path] } }
        for path in [\LumenMetrics.Layout.controlHeight, \.toggleIndicator, \.switchHeight, \.sliderThumb, \.disclosureGlyph, \.paneActionGlyph,
                     \.toolbarGlyphSize, \.statusDot, \.tileInspectorHeader, \.tileHeader, \.tileTool, \.tileSection, \.tileMode, \.tileCompact,
                     \.tileMenu, \.tileRow, \.tileRowDetailed, \.tileProminent, \.tilePaneHeader] { check("\(path)") { $0.layout[keyPath: path] } }
        // The larger of two tiles stays the larger.
        let tiles = [\LumenMetrics.Layout.tileCompact, \.tileMenu, \.tileRow, \.tileMode, \.tileRowDetailed, \.tileHeader, \.tileInspectorHeader,
                     \.tilePaneHeader, \.tileHeroCompact, \.tileHero, \.tileWelcome].map { large.layout[keyPath: $0] }
        XCTAssertEqual(tiles, tiles.sorted(), "The tile scale changed order at the largest text")
    }

    /// A checkbox and a radio button stay centered on their title's capitals at every text size.
    func testCheckboxesSitOnTheirTitles() throws {
        for scale in [1, 1.15, 1.3] {
            let font = NSFont.systemFont(ofSize: 13 * scale), box = LumenMetrics.resolving(nil, textScale: scale).layout.toggleIndicator
            // The box's bottom hangs a fifth of it below the baseline.
            XCTAssertEqual(box / 2 - box / 5, font.capHeight / 2, accuracy: 0.6, "\(scale)")
            let row = LumenMetrics.resolving(nil, textScale: scale).layout.rowHeightRegular
            XCTAssertLessThan(box, row, "\(scale)")
        }
        assertNone(try offenders(of: #"firstTextBaseline\) \{ \$0\[\.bottom\] - [0-9]"#, in: "LumenUI/"), "A control seated by a fixed offset; use lumenSeatsOnText()")
    }

    /// Text and glyphs take their size from the metrics: a bare system style ignores the text size.
    func testNoFontIgnoresTheTextSize() throws {
        assertNone(try offenders(of: #"\.font\(\.(largeTitle|title[23]?|headline|subheadline|body|callout|footnote|caption2?)\b"#, in: "LumenUI/"), "Fonts that don't follow the text size")
    }

    // MARK: Switches

    func testEverySwitchIsLumens() throws {
        assertNone(try offenders(of: #"\.toggleStyle\(\.switch\)"#), "System switches; use LumenSwitch")
    }

    // MARK: Drawing

    private struct Shot: @unchecked Sendable {   // drawn and read on the main thread
        let bitmap: NSBitmapImageRep
        let size: CGSize
        let titleBar: CGFloat

        /// The color at a point from the window's top left, as 0–255.
        func color(_ x: CGFloat, _ y: CGFloat) throws -> [Int] {
            let scale = CGFloat(bitmap.pixelsWide) / size.width
            let color = try XCTUnwrap(bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB))
            return [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * 255).rounded()) }
        }
    }

    private func window<Content: View>(_ variant: LumenSnapshot.Variant, size: CGSize = CGSize(width: 1000, height: 420),
                                       toolbar: Bool = true, active: Bool = true, systemTitleBar: Bool = false, style: LumenChromeStyle = .drawn,
                                       @ViewBuilder _ content: () -> Content) throws -> Shot {
        let store = LumenSnapshot.store(for: variant, registry: Self.registry)
        let view = content()
        return try LumenThemeStore.withActiveStore(store) {
            try MainActor.assumeIsolated {
                let host = NSHostingView(rootView: view.lumenPaletteRoot(store: store).lumenChromeStyle(style)
                    .environment(\.colorScheme, variant.colorScheme).environment(\.displayScale, 2)
                    .environment(\.appearsActive, active).environment(\.controlActiveState, active ? .key : .inactive))
                host.sizingOptions = []
                if toolbar { host.sceneBridgingOptions = [.toolbars] }
                let window = LumenHeadlessHost.window(
                    contentRect: CGRect(origin: .zero, size: size),
                    styleMask: toolbar ? [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView] : [.borderless],
                    backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.animationBehavior = .none
                window.appearance = NSAppearance(named: variant.colorScheme == .dark ? .darkAqua : .aqua)
                if toolbar {
                    window.titleVisibility = .hidden
                    window.titlebarAppearsTransparent = !systemTitleBar
                    window.toolbarStyle = .unifiedCompact
                }
                window.contentView = host
                LumenHeadlessHost.prepare(window)
                LumenHeadlessHost.order(window)
                defer { window.close() }
                for _ in 0..<14 {
                    (host.superview ?? host).layoutSubtreeIfNeeded()
                    window.displayIfNeeded()
                    RunLoop.current.run(until: Date().addingTimeInterval(0.03))
                }
                let bitmap = try XCTUnwrap(NSBitmapImageRep(data: LumenHeadlessHost.png(of: window)))
                return Shot(bitmap: bitmap, size: window.frame.size, titleBar: window.frame.height - window.contentLayoutRect.height)
            }
        }
    }

    private var wizard: some View {
        LumenWizardWindow(pages: [.init(id: "folder", title: "Folder"), .init(id: "options", title: "Options")], current: .constant(0),
                          onCancel: {}, onFinish: {}) { _ in Text("Choose a folder") }
    }

    private var workspace: some View {
        LumenWorkspaceWindow(panels: .constant(LumenWorkspacePanels(leading: true, bottom: false, trailing: false))) {
            Color.clear
        } sidebar: {
            LumenSourceList(sections: [LumenSourceListSection("Project", items: [
                LumenSourceListItem(id: "a", title: "Sources", systemImage: "folder", hue: .hueBlue),
            ])], selection: .constant("a"))
        } inspector: { EmptyView() } bottom: { EmptyView() } topLeading: {
            LumenToolbarIdentity("Sample Project", subtitle: "main", systemImage: "hammer.fill", hue: .hueIndigo)
        } topCenter: {
            LumenFilterField(text: .constant(""), prompt: "Search files").frame(width: 160)
        }
    }

    private func size(of view: some View) -> CGSize {
        NSHostingController(rootView: view.lumenPaletteRoot()).sizeThatFits(in: CGSize(width: 2000, height: 2000))
    }

    private func baseline(of view: some View) -> CGFloat {
        let box = BaselineBox()
        _ = size(of: BaselineProbe(box: box) { view })
        return box.value
    }

    private func difference(_ a: [Int], _ b: [Int]) -> Int { zip(a, b).map { abs($0 - $1) }.max() ?? 0 }
    private func assertClose(_ a: [Int], _ b: [Int], _ label: String, line: UInt = #line) {
        XCTAssertLessThanOrEqual(difference(a, b), 2, "\(label): \(a) and \(b)", line: line)
    }

    // MARK: Source scans

    private func assertNone(_ offenders: [String], _ message: String, line: UInt = #line) {
        XCTAssertTrue(offenders.isEmpty, "\(message): \(offenders)", line: line)
    }

    private func offenders(of pattern: String, in folder: String = "", except: Set<String> = []) throws -> [String] {
        let sources = try LumenTestOutput.packageRoot().appending(path: "Sources")
        let regex = try NSRegularExpression(pattern: pattern)
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var found: [String] = [], read = 0
        for case let url as URL in walker where url.pathExtension == "swift" {
            let path = String(url.path.dropFirst(sources.path.count + 1))
            guard path.hasPrefix(folder), !except.contains(path) else { continue }
            read += 1
            let text = try String(contentsOf: url, encoding: .utf8) as NSString
            for match in regex.matches(in: text as String, range: NSRange(location: 0, length: text.length)) {
                found.append("\(path):\(text.substring(to: match.range.location).components(separatedBy: "\n").count)")
            }
        }
        XCTAssertGreaterThan(read, 50, "the scan read almost nothing")
        return found
    }
}

private final class BaselineBox: @unchecked Sendable { var value: CGFloat = .nan }

/// Lays out one view and records where its first text baseline falls.
private struct BaselineProbe: Layout {
    let box: BaselineBox

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let dimensions = subviews[0].dimensions(in: .unspecified)
        box.value = dimensions[.firstTextBaseline]
        return CGSize(width: dimensions.width, height: dimensions.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: .unspecified)
    }
}
