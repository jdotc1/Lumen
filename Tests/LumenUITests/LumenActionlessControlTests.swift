import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@testable import LumenUI

/// Where the app gives no action, a component shows no button: nothing that does nothing looks or reads as if it could
/// be clicked. The same component with the action has as many buttons as before.
@MainActor
final class LumenActionlessControlTests: XCTestCase {
    private let recents = [LumenRecentItem(title: "Report", detail: "Documents", systemImage: "doc"),
                           LumenRecentItem(title: "Budget", detail: "Documents", systemImage: "doc")]
    private let registers = [LumenRegister("x0", value: "0x1"), LumenRegister("x1", value: "0x2")]
    private let variable = LumenVariable(id: "a", name: "a", type: "Int", value: "1", disclosure: .collapsed)

    override func setUp() async throws { setAccessibility(true) }
    override func tearDown() async throws { setAccessibility(false) }

    /// SwiftUI builds its accessibility tree only while something reads it.
    private func setAccessibility(_ on: Bool) {
        NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: NSNumber(value: on), with: "AXEnhancedUserInterface" as NSString)
    }

    /// The labels of all buttons in `view`, from the accessibility tree, and of the actions of its elements.
    private func buttons(_ view: some View) -> [String] {
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: view.lumenPaletteRoot(windowChrome: false))
        host.sizingOptions = []
        window.contentView = host
        LumenHeadlessHost.order(window)
        for _ in 0..<10 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        var found: [String] = []
        func visit(_ element: Any, _ depth: Int) {
            let object = element as AnyObject
            func read(_ name: String) -> Any? { object.responds(to: NSSelectorFromString(name)) ? object.value(forKey: name) : nil }
            if read("accessibilityRole") as? String == "AXButton" { found.append(read("accessibilityLabel") as? String ?? "") }
            found += (read("accessibilityCustomActions") as? [NSAccessibilityCustomAction] ?? []).map(\.name)
            if depth < 40 { for child in read("accessibilityChildren") as? [Any] ?? [] { visit(child, depth + 1) } }
        }
        visit(host, 0)
        return found
    }

    func testRecentItemsAreButtonsOnlyWhenTheyOpen() {
        let hero = { (open: ((LumenRecentItem) -> Void)?) in
            LumenEmptyHero("Nothing open", message: "Open a file.", systemImage: "doc", hue: .hueBlue, primary: LumenBarAction("Open…") {},
                           recents: self.recents, onOpenRecent: open)
        }
        XCTAssertEqual(buttons(hero { _ in }).count, 3)
        XCTAssertEqual(buttons(hero(nil)), ["Open…"])
        let panel = { (open: ((LumenRecentItem) -> Void)?) in
            LumenWelcomePanel(appName: "App", markSymbol: "app", actions: [], recents: self.recents, onOpenRecent: open)
        }
        XCTAssertEqual(buttons(panel { _ in }).count - buttons(panel(nil)).count, 2)
        let welcome = { (open: (@MainActor (LumenRecentItem) -> Void)?) in
            LumenWelcomeView(appName: "App", tagline: "Files", markSymbol: "app", actions: [], recents: self.recents, onOpenRecent: open)
        }
        XCTAssertEqual(buttons(welcome { _ in }).count - buttons(welcome(nil)).count, 2)
    }

    func testAnItemCardOffersToInstallOnlyWhereTheAppCan() {
        let card = { (install: (() -> Void)?) in
            LumenItemCard("Tidy", summary: "Formats a file.", systemImage: "text.alignleft", hue: .huePink, state: .available, onInstall: install)
        }
        XCTAssertEqual(buttons(card {}), ["Install"])
        XCTAssertEqual(buttons(card(nil)), [])
    }

    func testRegistersAreButtonsOnlyWhereTheyDoSomething() {
        XCTAssertEqual(buttons(LumenRegisterGrid(registers, onSelect: { _ in })).count, 2)
        XCTAssertEqual(buttons(LumenRegisterGrid(registers)), [])
    }

    func testABreakpointIsAButtonOnlyWhereItOpens() {
        let plain = LumenBreakpointRow(isEnabled: .constant(true), locator: "main", status: "Set", tone: .statusSuccess) { EmptyView() }
        let opens = LumenBreakpointRow(isEnabled: .constant(true), locator: "main", status: "Set", tone: .statusSuccess) { Text("Condition") }
        XCTAssertEqual(buttons(opens).count - buttons(plain).count, 1)
    }

    /// The mark goes, its place stays.
    func testAVariableThatFailedToLoadKeepsItsIndentWithoutAnAction() {
        let widths = [LumenVariable.Disclosure.none, .failed].map { disclosure in
            NSHostingView(rootView: LumenVariableRow(LumenVariable(id: "a", name: "a", type: "Int", value: "1", disclosure: disclosure))
                .fixedSize().lumenPaletteRoot(windowChrome: false)).fittingSize.width
        }
        XCTAssertEqual(widths[0], widths[1])
    }

    func testAVariablesChevronIsAButtonOnlyWhereItOpensSomething() {
        XCTAssertEqual(buttons(LumenVariableRow(variable) {}).count, 1)
        XCTAssertEqual(buttons(LumenVariableRow(variable)), [])
        let sections = [LumenVariableSection("Locals", variables: [variable])]
        XCTAssertEqual(buttons(LumenVariableTree(sections, onToggle: { _ in })).count - buttons(LumenVariableTree(sections)).count, 1)
    }
}
