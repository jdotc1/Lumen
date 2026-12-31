import AppKit
import SwiftUI
import XCTest
import LumenTokens
import LumenUI
@testable import LumenConformance

/// PRINCIPLES §6, narrow sizing (0.51.1): a split view sizing its columns measures content at a
/// near-zero width, and text that wraps without truncating answers with a height that becomes a
/// minimum taller than the window. Every Lumen component built that way is checked here, with the
/// sample content its golden uses.
@MainActor
final class LumenNarrowSizingTests: XCTestCase {
    private let sentence = "No symbols in the current document, so there is nothing to list yet"

    func testTheCheckFlagsTextThatBalloonsWhenMeasuredNarrow() {
        let balloons = LumenConformance.narrowSizing([("wrapping text", AnyView(Text(sentence).fixedSize(horizontal: false, vertical: true)))])
        XCTAssertEqual(balloons.count, 1, "unbounded wrapping text must be a finding")
        let bounded = LumenConformance.narrowSizing([("bounded text", AnyView(
            Text(sentence).lumenWrapsWithoutTruncating()))])
        XCTAssertEqual(bounded.map { $0.description }, [], "a minimum measuring width keeps it bounded")
    }

    /// The measuring width applies to the near-zero sizing pass only. In a
    /// real narrow column the text wraps within the column instead of reporting 120 pt and overflowing.
    func testWrappingTextIsBoundedAtNearZeroAndWrapsWithinARealNarrowColumn() {
        let text = Text(sentence).lumenWrapsWithoutTruncating()
        XCTAssertEqual(LumenConformance.narrowSizing([("near zero", AnyView(text))]).map { $0.description }, [])
        let column = NSHostingController(rootView: text).sizeThatFits(in: CGSize(width: 100, height: 10_000))
        XCTAssertLessThanOrEqual(column.width, 100, "text in a 100 pt column wraps within it")
        let banner = LumenBanner("The binary changed on disk since it was analyzed, and the listing may no longer match it.",
                                 title: "Out of date", actionTitle: "Reanalyze", action: {}, onDismiss: {})
        let bannerSize = NSHostingController(rootView: banner.lumenPaletteRoot()).sizeThatFits(in: CGSize(width: 180, height: 10_000))
        XCTAssertLessThanOrEqual(bannerSize.width, 180, "a long banner in a 180 pt column keeps its close button inside")
    }

    private var components: [(name: String, view: AnyView)] {
        let notice = LumenNotice(source: "Extension: GitHub", title: "GitHub repository detected",
                                 message: "Connect a repository to show issues and pull requests?", systemImage: "arrow.triangle.branch",
                                 primary: LumenBarAction("Connect") {}, secondary: LumenBarAction("Not Now") {})
        let locals = [
            LumenVariable(id: "self", name: "self", type: "Parser", value: "0x600003a1c000", disclosure: .expanded),
            LumenVariable(id: "header", depth: 1, name: "header", type: "UnsafePointer<Header>", value: "0x16fdff2a8", disclosure: .expanded),
            LumenVariable(id: "magic", depth: 2, name: "magic", type: "UInt32", value: "0xfeedfacf"),
        ]
        return [
            ("LumenEmptyState inline", AnyView(LumenEmptyState(sentence, prominence: .inline))),
            ("LumenEmptyState pane", AnyView(LumenEmptyState("Nothing selected", message: sentence, systemImage: "cursorarrow.rays"))),
            ("LumenLoadingState", AnyView(LumenLoadingState("Analyzing", message: sentence, onCancel: {}))),
            ("LumenErrorState", AnyView(LumenErrorState("Couldn’t open the file", message: sentence, recovery: "Choose it again.", onRetry: {}))),
            ("LumenSidebarSection with inline empties", AnyView(VStack(spacing: 0) {
                LumenSidebarSection("Symbols") { LumenEmptyState(sentence, prominence: .inline) }
                LumenSidebarSection("Open Pull Requests") { LumenEmptyState("No open pull requests", prominence: .inline) }
                LumenSidebarSection("Repositories") { LumenEmptyState("No repositories configured", prominence: .inline) }
            })),
            ("LumenEmptyHero", AnyView(LumenEmptyHero("No binary open", message: "Open a macOS executable, app bundle, framework or dylib to begin analysis.",
                                                      systemImage: "cpu", hue: .huePink, primary: LumenBarAction("Open Binary…") {}))),
            ("LumenAddressField", AnyView(LumenAddressField(text: .constant("100000f50"), prompt: "100000f50", prefix: "0x",
                                                            hint: "Hex address, or select an instruction.") { _ in })),
            ("LumenBanner", AnyView(LumenBanner("The binary changed on disk since it was analyzed.", title: "Out of date",
                                                actionTitle: "Reanalyze", action: {}))),
            ("LumenNoticeCard", AnyView(LumenNoticeCard(notice) {})),
            ("LumenCodeSample", AnyView(LumenCodeSample(["workspace ~/MyProject", "workspace extras/index.html --line 740"]))),
            ("LumenItemCard", AnyView(LumenItemCard("Tidy", author: "Ada Example", summary: "Formats a file each time you save it, in the style you chose.",
                                                    systemImage: "text.alignleft", hue: .huePink, state: .available))),
            ("LumenDetailHeader", AnyView(LumenDetailHeader("Snippets", summary: "Short words that grow into whole blocks.",
                                                            systemImage: "chevron.left.forwardslash.chevron.right", hue: .hueGreen,
                                                            categories: ["Completions"], meta: ["Version 1.3.6"], links: [], permissions: [],
                                                            primary: LumenBarAction("Uninstall") {}, onShare: {}))),
            ("LumenEvaluationResult", AnyView(LumenEvaluationResult("Dictionary<String, Array<Int>>", type: "Dictionary<String, Array<Int>>"))),
            ("LumenVariableTree", AnyView(LumenVariableTree([LumenVariableSection("Locals", variables: locals)]))),
            ("LumenConsole", AnyView(LumenConsole(lines: [
                LumenConsoleLine(.command, "breakpoint set -n compute"),
                LumenConsoleLine(.output, "Breakpoint 1: Sample`compute(_:) + 12 at main.swift:42, a long line that wraps instead of truncating"),
            ], input: .constant(""), prompt: "(lldb)", placeholder: "frame variable", onSubmit: { _ in }))),
            ("LumenInspectorHeader", AnyView(LumenInspectorHeader("sub_100003f80", subtitle: "Function · 212 bytes", systemImage: "function", hue: .hueIndigo))),
            ("LumenRadioGroup", AnyView(LumenRadioGroup(selection: .constant("A"), options: ["Only if there are processes other than the login shell", "Never"],
                                                        title: { $0 }))),
            // Settings detail column, sidebar, table and debugger notes, input palette help.
            ("LumenSettingsRow", AnyView(LumenSettingsRow("Reopen windows", description: sentence) { Toggle("", isOn: .constant(true)).labelsHidden() })),
            ("LumenSettingsHeader", AnyView(LumenSettingsHeader("General", systemImage: "gearshape", hue: .hueIndigo, summary: sentence))),
            ("LumenSidebarPaneGrid", AnyView(LumenSidebarPaneGrid([LumenSidebarItem(id: "files", title: "Files", systemImage: "folder")],
                                                                  arrangement: .constant("files")))),
            ("LumenTable footnote", AnyView(LumenTable([NarrowRow(id: 1)], selection: .constant(nil), height: .fitRows(maxVisible: 4),
                                                       footnote: sentence, columns: [LumenTableColumn("Name") { _ in Text("main") }]))),
            ("LumenVariableTree truncation note", AnyView(LumenVariableTree([LumenVariableSection("Locals", variables: locals,
                                                                                                 truncationMessage: sentence)]))),
            ("LumenInputPalette help", AnyView(LumenInputPalette("Go to address", systemImage: "arrow.right", help: sentence) { _ in })),
        ]
    }

    func testLumensColumnComponentsStayBoundedWhenMeasuredNarrow() {
        XCTAssertEqual(LumenConformance.narrowSizing(components).map { $0.description }, [])
    }

    // MARK: Text that has room stays on its line

    /// A stack gave a short text that wraps an equal share of the row before the views after it had theirs, so a name
    /// in front of an icon took two lines in a row with room for one. Now it takes as many as it does alone.
    func testTextStaysOnItsLineInARowWithRoom() {
        func height(_ view: some View, _ width: CGFloat) -> CGFloat {
            NSHostingController(rootView: view.fixedSize(horizontal: false, vertical: true)).sizeThatFits(in: CGSize(width: width, height: 10_000)).height
        }
        let icon = Color.red.frame(width: 16, height: 16)
        for words in ["Show all", "Reopen the last document", "The server didn't answer after three tries. Check the network connection, then retry."] {
            let name = Text(words).lumenWrapsWithoutTruncating()
            let ideal = NSHostingController(rootView: Text(words).fixedSize()).sizeThatFits(in: CGSize(width: 10_000, height: 10_000)).width
            let rows: [(String, CGFloat, AnyView)] = [   // what the views beside the text take
                ("behind an icon", 24, AnyView(HStack(spacing: 8) { icon; name })),
                ("in front of an icon", 24, AnyView(HStack(spacing: 8) { name; icon })),
                ("between two icons", 48, AnyView(HStack(spacing: 8) { icon; name; icon })),
                ("with a spacer", 48, AnyView(HStack(spacing: 8) { icon; name; Spacer(minLength: 0); icon }.padding(.trailing, -8))),
            ]
            for (label, beside, row) in rows {
                for width in stride(from: 60, to: ideal + 40, by: 7) {
                    XCTAssertLessThan(height(row, beside + width), max(16, height(Text(words), width)) + 0.5, "\(words) \(label), with \(width) points for it")
                }
            }
        }
    }

    /// The minimum of a row is that of its parts, in whole points as before, and at it nothing wraps for want of
    /// the hair that a text says it can do without.
    func testTheAllowanceNeverCostsALine() {
        for words in ["Name", "Reopen the last document", "No symbols in the current document yet"] {
            let text = Text(words).lumenWrapsWithoutTruncating()
            let host = NSHostingController(rootView: text), ideal = host.sizeThatFits(in: CGSize(width: 10_000, height: 10_000))
            for width in stride(from: ideal.width.rounded(.up), to: ideal.width + 30, by: 0.5) {
                XCTAssertEqual(host.sizeThatFits(in: CGSize(width: width, height: 10_000)).height, ideal.height, "\(words) at \(width)")
            }
            let least = host.sizeThatFits(in: CGSize(width: 1, height: 10_000))
            XCTAssertEqual(host.sizeThatFits(in: CGSize(width: least.width, height: 10_000)).height, least.height, "\(words) at its minimum")
        }
    }
}

private struct NarrowRow: Identifiable { let id: Int }
