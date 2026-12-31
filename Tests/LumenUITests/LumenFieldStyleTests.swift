import AppKit
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// SwiftUI can give a one-line `TextField` the height of a font used before it (macOS 27.4): its row too tall or
/// too short, its text off center or cut off. `lumenFieldStyle` keeps every field in Lumen at its own font's.
@MainActor final class LumenFieldStyleTests: XCTestCase {
    // MARK: Every field

    /// Each `TextField(…)` in `source` that `.lumenFieldStyle(…)` doesn't follow at once, by line. With a `.font`
    /// in between, the style would measure another font than the field's.
    static func unstyled(in source: String) -> [Int] {
        var lines: [Int] = []
        for start in source.ranges(of: /\bTextField\(/) {
            let line = source[..<start.lowerBound].split(separator: "\n", omittingEmptySubsequences: false)
            guard !line.last!.contains("//") else { continue }
            var end = source.index(before: start.upperBound), depth = 0, quoted = false
            repeat {
                switch source[end] {
                case "\\": end = source.index(after: end)
                case "\"": quoted.toggle()
                case "(" where !quoted: depth += 1
                case ")" where !quoted: depth -= 1
                default: break
                }
                end = source.index(after: end)
            } while depth > 0 && end < source.endIndex
            if source[end...].prefixMatch(of: /\s*\.lumenFieldStyle\(/) == nil { lines.append(line.count) }
        }
        return lines
    }

    func testEveryFieldTakesItsStyleHere() throws {
        // The system draws an alert's field itself and takes only its title and text.
        let allowed = ["LumenThemeGallery.swift": 1]
        var found: [String: Int] = [:]
        for file in try FileManager.default.contentsOfDirectory(at: LumenWrapFixedSizeScanTests.sources,
                                                                includingPropertiesForKeys: nil)
        where file.pathExtension == "swift" {
            let lines = Self.unstyled(in: try String(contentsOf: file, encoding: .utf8))
            if !lines.isEmpty { found[file.lastPathComponent] = lines.count }
            if lines.count > allowed[file.lastPathComponent, default: 0] {
                XCTFail("\(file.lastPathComponent):\(lines) has a TextField without .lumenFieldStyle(…) right behind it")
            }
        }
        XCTAssertEqual(found, allowed, "allow-listed fields that no longer occur")
    }

    func testTheScanFindsAFieldWithoutTheStyle() {
        XCTAssertEqual(Self.unstyled(in: #"""
            TextField("a (b", text: $a, prompt: Text(b)).lumenFieldStyle(.plain)
            TextField("Editing \(name)", text: Binding(get: { a }, set: { a = $0 }))
                .lumenFieldStyle(.bordered)
            TextField("", text: $a).font(.body).lumenFieldStyle(.plain)
            TextField("", text: $a)
                .textFieldStyle(.plain)
            // TextField("", text: $a)
            LumenTextField("", text: $a)
            """#), [4, 5])
    }

    // MARK: The right height

    private struct Field: View {
        var font: Font?
        var style = LumenFieldStyle.plain
        var body: some View { TextField("", text: .constant("Agjpq")).lumenFieldStyle(style).font(font).frame(width: 90) }
    }

    /// A height a field already has is never looked up again, so the rule has to be SwiftUI's own. A macOS with
    /// another one shows here.
    func testTheHeightIsTheOneSwiftUIMeans() {
        let heights = SystemLineHeights()
        defer { heights.stop() }
        var fonts: [(String, Font?)] = [("none", nil), ("serif", .system(.body, design: .serif)),
                                        ("Avenir", .custom("Avenir Next", size: 15)), ("tight", .body.leading(.tight))]
        for scale in [0.9, 1, 1.3] {
            let type = LumenMetrics.resolving(nil, textScale: scale).typography
            fonts += [("body", type.body), ("digits", type.body.monospacedDigit()), ("query", type.paletteQuery),
                      ("title", type.callout.weight(.semibold)), ("caption", type.caption), ("code", type.monoSmall)]
                .map { ("\($0.0) at \(scale)", $0.1) }
        }
        var seen: Set<CGFloat> = []
        for (name, font) in fonts {
            for size in [ControlSize.mini, .small, .regular, .large, .extraLarge] {
                for style in [LumenFieldStyle.plain, .bordered] {
                    // An app can set a design for a whole view, fields without a font of their own included.
                    for design in [nil, Font.Design.serif] {
                        var system: CGFloat = 0, ours: CGFloat = 0
                        let field = TextField("", text: .constant("Ag")), before = heights.lookups
                        let view = NSHostingView(rootView: VStack {
                            Group {
                                if style == .plain { field.textFieldStyle(.plain) } else { field.textFieldStyle(.roundedBorder) }
                            }.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { system = $0 }
                            field.lumenFieldStyle(style)
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { ours = $0 }
                        }.font(font).fontDesign(design).controlSize(size))
                        view.frame = CGRect(x: 0, y: 0, width: 90, height: 120)
                        view.layoutSubtreeIfNeeded()
                        let label = "\(name), \(style), \(size), \(String(describing: design))"
                        XCTAssertEqual(ours, system, accuracy: 0.01, label)
                        XCTAssertLessThanOrEqual(heights.lookups - before, 2, "\(label): one lookup for each field")
                        seen.insert(system)
                    }
                }
            }
        }
        XCTAssertGreaterThan(seen.count, 8, "the fonts have different heights")
    }

    // MARK: Wrong heights, on purpose

    private func fields(in view: NSView) -> [NSTextField] {
        (view as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? view.subviews.flatMap(fields)
    }

    /// The fields that aren't as tall as a line of their own font, border included.
    private func wrong(in view: NSView) -> [String] {
        fields(in: view).compactMap { field in
            let right = LumenFieldStyleModifier.measure.defaultLineHeight(for: field.font!) + (field.isBezeled ? 8 : 0)
            // A frame is on whole pixels.
            return abs(field.frame.height - right) < 1.01 ? nil : "\(field.frame.height) pt for \(right)"
        }
    }

    private func window<V: View>(_ content: V) -> NSWindow {
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 900, height: 700),
                                              styleMask: [.titled, .resizable, .fullSizeContentView],
                                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = NSHostingView(rootView: content)
        view.sizingOptions = []
        view.sceneBridgingOptions = .toolbars // a document's title is in its toolbar
        window.contentView = view
        LumenHeadlessHost.order(window)
        for _ in 0..<5 {
            view.superview!.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.002))
        }
        return window
    }

    func testAFieldWithAWrongHeightGetsItsOwn() {
        let heights = SystemLineHeights()
        defer { heights.stop() }
        for style in [LumenFieldStyle.plain, .bordered] {
            for font in [nil, .body, .title2, .system(size: 22)] as [Font?] {
                for error in [-6, 6] as [CGFloat] {
                    for count in [1, 3] {
                        let label = "\(style), \(String(describing: font)), \(count) off by \(error)"
                        let right = LumenFieldStyleModifier.height(of: font, style: style, controlSize: .regular,
                                                                   in: EnvironmentValues().fontResolutionContext)
                        heights.makeWrong(count, by: error)
                        let view = NSHostingView(rootView: Field(font: font, style: style))
                        XCTAssertEqual(view.fittingSize.height, right, accuracy: 0.01, label)
                        view.frame.size = view.fittingSize
                        view.layoutSubtreeIfNeeded()
                        XCTAssertEqual(fields(in: view).count, 1, label)
                        XCTAssertEqual(wrong(in: view), [], label)
                        XCTAssertEqual(heights.wrongLeft, 0, "\(label): SwiftUI got the wrong heights")
                    }
                }
            }
        }
    }

    /// Text sizes change over and over, with two wrong heights in a row each time: the second would stay if SwiftUI
    /// weren't offered another height to measure the field in. Twenty changes also use up the eight twin fonts.
    func testAFieldKeepsUpWithItsFont() {
        let heights = SystemLineHeights()
        defer { heights.stop() }
        let view = NSHostingView(rootView: Field(font: .body))
        view.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        view.layoutSubtreeIfNeeded()
        for round in 1...20 {
            heights.makeWrong(2, by: -6)
            view.rootView = Field(font: round.isMultiple(of: 2) ? .body : .title2)
            view.layoutSubtreeIfNeeded()
            XCTAssertEqual(heights.wrongLeft, 0, "SwiftUI got the wrong heights")
            XCTAssertEqual(wrong(in: view), [], "change \(round)")
        }
    }

    /// The text size changes under someone typing.
    func testAFieldStaysTheOneBeingEdited() throws {
        let heights = SystemLineHeights()
        defer { heights.stop() }
        let window = window(Field(font: .body))
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView as? NSHostingView<Field>)
        let field = try XCTUnwrap(fields(in: view).first)
        XCTAssertTrue(window.makeFirstResponder(field))
        let editor = try XCTUnwrap(field.currentEditor())
        editor.selectedRange = NSRange(location: 2, length: 1)
        heights.makeWrong(2, by: -6)
        view.rootView = Field(font: .title2)
        window.layoutIfNeeded()
        XCTAssertEqual(heights.wrongLeft, 0, "SwiftUI got the wrong heights")
        XCTAssertEqual(wrong(in: view), [])
        XCTAssertTrue(fields(in: view).first === field, "the field was replaced")
        XCTAssertTrue(field.currentEditor() === editor)
        XCTAssertEqual(editor.selectedRange, NSRange(location: 2, length: 1))
    }

    /// If every height were "wrong", a new macOS would have another rule: the field stops asking and has SwiftUI's
    /// height, as it would without the style, until the two agree again.
    func testAFieldGivesWayToAnotherRule() {
        let heights = SystemLineHeights()
        defer { heights.stop() }
        func right(_ font: Font) -> CGFloat {
            LumenFieldStyleModifier.height(of: font, style: .plain, controlSize: .regular,
                                           in: EnvironmentValues().fontResolutionContext)
        }
        heights.makeWrong(.max, by: 6)
        let before = heights.lookups
        let view = NSHostingView(rootView: Field(font: .title2))
        view.frame.size = CGSize(width: 90, height: 60)
        for _ in 0..<5 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.005))
        }
        XCTAssertEqual(heights.lookups - before, 1 + LumenFieldStyleModifier.mostInARow)
        XCTAssertEqual(view.fittingSize.height, right(.title2) + 6, accuracy: 0.0001)
        heights.makeWrong(0, by: 0)
        view.rootView = Field(font: .body)
        view.layoutSubtreeIfNeeded()
        XCTAssertEqual(view.fittingSize.height, right(.body), accuracy: 0.0001)
        heights.makeWrong(2, by: 6)
        view.rootView = Field(font: .title2)
        view.layoutSubtreeIfNeeded()
        XCTAssertEqual(heights.wrongLeft, 0, "SwiftUI got the wrong heights")
        XCTAssertEqual(view.fittingSize.height, right(.title2), accuracy: 0.0001, "the field asks again")
        XCTAssertEqual(wrong(in: view), [])
    }

    func testEveryLumenFieldGetsItsOwnHeight() {
        let store = TestPack.store(registry: .core)
        let text = Binding.constant("Agjpq"), command = LumenCommand("Open", category: "File", systemImage: "doc") {}
        let controls: [(String, fields: Int, AnyView)] = [
            ("text field", 1, AnyView(LumenTextField("Name", text: text))),
            ("code field", 1, AnyView(LumenTextField("Path", text: text, monospaced: true))),
            ("slider", 1, AnyView(LumenSlider(value: .constant(3), in: 0...9, showsField: true))),
            ("tokens", 1, AnyView(LumenTokenField(tokens: .constant(["Swift"])))),
            ("number", 1, AnyView(LumenNumberField(value: .constant(3), in: 0...9))),
            ("list", 1, AnyView(LumenListEditor(items: .constant([])))),
            ("filter", 1, AnyView(LumenFilterField(text: text))),
            ("inline", 1, AnyView(LumenInlineField(text: text))),
            ("input palette", 1, AnyView(LumenInputPalette("Go to line", systemImage: "number", onSubmit: { _ in }))),
            ("command palette", 1, AnyView(LumenCommandPalette([command], recentsKey: nil))),
            ("console", 1, AnyView(LumenConsole(lines: [], input: text, onSubmit: { _ in }))),
            ("watches", 1, AnyView(LumenWatchList([], newExpression: text, onEvaluate: {}, onAdd: { _ in }, onRemove: { _ in }))),
            ("document title", 1, AnyView(LumenDocumentWindow(title: text, isModified: false) { Color.clear })),
            ("theme editor", 2, AnyView(LumenThemeEditor(base: store.theme(), store: store))),
            ("theme from seed", 2, AnyView(LumenThemeSeedSheet(store: store))),
        ]
        let heights = SystemLineHeights()
        defer { heights.stop() }
        for (name, count, control) in controls {
            for error in [-6, 6] as [CGFloat] {
                heights.makeWrong(3, by: error)
                let window = window(control.lumenPaletteRoot())
                defer { window.close() }
                let all = window.contentView!.superview!
                XCTAssertGreaterThanOrEqual(fields(in: all).count, count, name)
                XCTAssertEqual(wrong(in: all), [], "\(name), off by \(error)")
                XCTAssertEqual(heights.wrongLeft, 0, "\(name): SwiftUI got the wrong heights")
            }
        }
    }

    // MARK: Wrong heights, as they happen

    /// Fonts that come and go hand their addresses on. Without the style about one round in four of these had a
    /// field with another font's height.
    func testFieldsStayRightWhileFontsComeAndGo() {
        struct Page: View {
            let scale: CGFloat
            var body: some View {
                VStack {
                    Field(font: .body.scaled(by: scale).monospacedDigit())
                    Field(font: .body.scaled(by: scale), style: .bordered)
                    Field(font: .title2.scaled(by: scale))
                }
            }
        }
        let view = NSHostingView(rootView: Page(scale: 1))
        view.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        let context = EnvironmentValues().fontResolutionContext
        var problems: [String] = []
        for round in 1...400 {
            for scale in [1.3, 1] as [CGFloat] {
                autoreleasepool {
                    view.rootView = Page(scale: scale - CGFloat(round) * 0.000_01)
                    view.layoutSubtreeIfNeeded()
                    problems += wrong(in: view).map { "round \(round): \($0)" }
                }
                for other in 0..<20 {
                    autoreleasepool {
                        let font = Font.body.scaled(by: 1.1 + CGFloat(round * 20 + other) * 0.000_000_1)
                        _ = font.resolve(in: context).ctFont
                    }
                }
            }
        }
        XCTAssertEqual(problems, [])
    }
}

/// SwiftUI's own lookups of line heights, which can be made to come out wrong, as its memory of them can. The fonts
/// it asks about are kept until `stop()`: no address is used twice, so its memory is never wrong by itself.
@MainActor private final class SystemLineHeights {
    private typealias LineHeight = @convention(c) (NSLayoutManager, Selector, NSFont) -> CGFloat
    private let method = class_getInstanceMethod(NSLayoutManager.self, #selector(NSLayoutManager.defaultLineHeight(for:)))!
    private let system: IMP
    private var fonts: [NSFont] = []
    private var error: CGFloat = 0
    private var pages = 0
    private(set) var wrongLeft = 0
    var lookups: Int { fonts.count }

    init() {
        system = method_getImplementation(method)
        let lineHeight = unsafeBitCast(system, to: LineHeight.self)
        let block: @convention(block) (NSLayoutManager, NSFont) -> CGFloat = { [unowned self] manager, font in
            let height = lineHeight(manager, #selector(NSLayoutManager.defaultLineHeight(for:)), font)
            guard manager !== LumenFieldStyleModifier.measure else { return height }
            fonts.append(font)
            guard wrongLeft > 0 else { return height }
            wrongLeft -= 1
            return height + error
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        forget()
    }

    /// The next `count` heights SwiftUI looks up are off by `error`.
    func makeWrong(_ count: Int, by error: CGFloat) {
        forget()
        self.error = error
        wrongLeft = count
    }

    func stop() {
        forget()
        method_setImplementation(method, system)
    }

    /// SwiftUI remembers three heights. Seven new fonts in one layout replace them all.
    private func forget() {
        wrongLeft = 0
        pages += 1
        let scale = 1 + CGFloat(pages) * 0.000_1
        let page = NSHostingView(rootView: VStack {
            ForEach(0..<7) { TextField("", text: .constant("")).font(.system(size: 30 + CGFloat($0)).scaled(by: scale)) }
        })
        page.frame = CGRect(x: 0, y: 0, width: 100, height: 500)
        page.layoutSubtreeIfNeeded()
    }
}
