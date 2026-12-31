import AppKit
import LumenTestSupport
import LumenTokens
import SwiftUI
import XCTest
@testable import LumenUI

/// What a test's click would have put on screen, recorded instead.
@MainActor private enum Caught {
    static var menu: NSMenu?
    static var popovers: [NSPopover] = []
}

extension NSPopover {
    @objc fileprivate func lumenTestShow(relativeTo rect: NSRect, of view: NSView, preferredEdge: NSRectEdge) {
        Caught.popovers.append(self)
    }
}

/// Pop-ups, menus and popovers write the choice made in them.
@MainActor
final class LumenValueControlPanelTests: LumenControlCase {
    /// Runs `body` with menus and popovers recorded, not shown: a menu would take over the pointer, and AppKit
    /// pulls either onto the screen.
    private func catching(_ body: () throws -> Void) throws {
        let show = try XCTUnwrap(class_getInstanceMethod(NSPopover.self, #selector(NSPopover.show(relativeTo:of:preferredEdge:))))
        let record = try XCTUnwrap(class_getInstanceMethod(NSPopover.self, #selector(NSPopover.lumenTestShow(relativeTo:of:preferredEdge:))))
        // Every way AppKit has of opening a menu. The replacements read nothing but the menu.
        let context: AnyClass = try XCTUnwrap(object_getClass(NSMenu.self))
        let instance: @convention(block) (NSMenu) -> Bool = { menu in MainActor.assumeIsolated { Caught.menu = menu }; return false }
        let opening: @convention(block) (AnyObject, NSMenu) -> Bool = { _, menu in MainActor.assumeIsolated { Caught.menu = menu }; return false }
        var replaced: [(Method, IMP)] = []
        func replace(_ kind: AnyClass, _ prefixes: [String], _ block: Any) {
            var count: UInt32 = 0
            guard let methods = class_copyMethodList(kind, &count) else { return }
            defer { free(methods) }
            for index in 0..<Int(count) {
                let name = NSStringFromSelector(method_getName(methods[index]))
                if prefixes.contains(where: name.hasPrefix) {
                    replaced.append((methods[index], method_setImplementation(methods[index], imp_implementationWithBlock(block))))
                }
            }
        }
        replace(NSMenu.self, ["popUpMenu", "_popUpMenu", "_popUpContextMenu"], instance)
        replace(context, ["popUpContextMenu", "_popUpContextMenu"], opening)
        // A borderless menu button goes to the menu's implementation directly, its items filled by then.
        replace(try XCTUnwrap(NSClassFromString("NSCocoaMenuImpl")), ["popUpMenu:"], opening)
        // Should a menu open some other way, it closes before it draws.
        let tracking = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { note in
            nonisolated(unsafe) let menu = note.object as? NSMenu
            MainActor.assumeIsolated {
                Caught.menu = menu
                menu?.cancelTrackingWithoutAnimation()
            }
        }
        method_exchangeImplementations(show, record)
        defer {
            method_exchangeImplementations(record, show)
            NotificationCenter.default.removeObserver(tracking)
            for (method, original) in replaced { method_setImplementation(method, original) }
            Caught.menu = nil
            Caught.popovers = []
        }
        try body()
    }

    /// Clicks the menu button at `frame` and chooses the item with this title in what it opened.
    private func choose(_ title: String, at frame: CGRect, in window: NSWindow) throws {
        Caught.menu = nil
        try clickAt(CGPoint(x: frame.midX, y: frame.midY), in: window)
        try perform(title, in: try XCTUnwrap(Caught.menu, "The click opened no menu"), window)
    }

    private func perform(_ title: String, in menu: NSMenu, _ window: NSWindow) throws {
        menu.update()
        let index = try XCTUnwrap(menu.items.firstIndex { $0.title == title }, "‘\(title)’ is not in \(menu.items.map(\.title))")
        menu.performActionForItem(at: index)
        settle(window)
    }

    /// The menu buttons, leading first.
    private func menuButtons(in window: NSWindow) -> [CGRect] {
        elements(in: window).filter { ["AXMenuButton", "AXPopUpButton"].contains(text($0, "accessibilityRole")) }
            .compactMap { ($0.value(forKey: "accessibilityFrame") as? NSValue).map { window.convertFromScreen($0.rectValue) } }
            .sorted { $0.minX < $1.minX }
    }

    private func menuButton(_ index: Int = 0, in window: NSWindow) throws -> CGRect {
        let buttons = menuButtons(in: window)
        return try XCTUnwrap(buttons.indices.contains(index) ? buttons[index] : nil, "Menu buttons: \(buttons)")
    }

    /// The content of the popover that was asked for, in a window of its own.
    private func popoverWindow() throws -> NSWindow {
        let controller = try XCTUnwrap(Caught.popovers.last?.contentViewController, "No popover was asked for")
        let window = LumenHeadlessHost.window(contentViewController: controller)
        LumenHeadlessHost.order(window)
        settle(window)
        return window
    }

    func testPopUpStatusMenuAndInheritedPickerWriteTheChosenItem() throws {
        try catching {
            let popUp = Model("One")
            let first = show(Live(model: popUp) { LumenPopUp(selection: $0, options: ["One", "Two"], title: { $0 }) })
            defer { first.close() }
            try choose("Two", at: try menuButton(in: first), in: first)
            XCTAssertEqual(popUp.value, "Two")

            let status = Model("Plain")
            let second = show(Live(model: status) { LumenStatusMenu("Format", selection: $0, options: ["Plain", "Rich"], label: { $0 }) })
            defer { second.close() }
            try choose("Rich", at: try menuButton(in: second), in: second)
            XCTAssertEqual(status.value, "Rich")

            let inherited = Model<String?>(nil)
            let third = show(Live(model: inherited) {
                LumenInheritedPicker(selection: $0, options: ["Shown", "Hidden"], inherited: "Shown", title: { $0 })
            })
            defer { third.close() }
            try choose("Hidden", at: try menuButton(in: third), in: third)
            XCTAssertEqual(inherited.value, "Hidden")
            try choose("Default (Shown)", at: try menuButton(in: third), in: third)
            XCTAssertNil(inherited.value)
        }
    }

    /// Too narrow for its segments, the control is a menu, and marks the current choice in it.
    func testANarrowSegmentedControlWritesTheChosenItemAndMarksTheCurrentOne() throws {
        try catching {
            let options = ["Every Day", "Every Week", "Every Month", "Every Year"]
            let model = Model("Every Week")
            let window = show(Live(model: model) {
                LumenSegmentedControl(selection: $0, options: options, title: { $0 }).frame(width: 130)
            })
            defer { window.close() }
            @MainActor func marked(_ expected: String) throws {
                Caught.menu = nil
                let button = try menuButton(in: window)
                XCTAssertLessThanOrEqual(button.width, 130.5)
                try clickAt(CGPoint(x: button.midX, y: button.midY), in: window)
                let menu = try XCTUnwrap(Caught.menu)
                menu.update()
                let items = menu.items.filter { !$0.isSeparatorItem && !$0.title.isEmpty }
                XCTAssertEqual(items.map(\.title), options)
                XCTAssertEqual(items.filter { $0.state == .on }.map(\.title), [expected])
            }
            try marked("Every Week")
            try choose("Every Year", at: try menuButton(in: window), in: window)
            XCTAssertEqual(model.value, "Every Year")
            try marked("Every Year")
        }
    }

    /// The calendar and the clock of a date and a time field: what is picked arrives, within the limits.
    func testDateAndTimePopoversWriteWhatIsPickedWithinTheLimits() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "GMT"))
        func date(_ day: Int, _ hour: Int = 9, _ minute: Int = 30) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute)))
        }
        let limits = try date(5)...date(20)
        for isTime in [false, true] {
            try catching {
                let model = Model(try date(10))
                let window = show(Live(model: model) { value in
                    Group {
                        if isTime { LumenTimeField(selection: value, in: limits, style: .graphicalPopover) }
                        else { LumenDateField(selection: value, in: limits, style: .graphicalPopover) }
                    }
                    .environment(\.calendar, calendar).environment(\.timeZone, calendar.timeZone).environment(\.locale, Locale(identifier: "en_US"))
                })
                defer { window.close() }
                let button = try XCTUnwrap(elements(in: window).first { text($0, "accessibilityRole") == "AXButton" })
                let frame = window.convertFromScreen(try XCTUnwrap(button.value(forKey: "accessibilityFrame") as? NSValue).rectValue)
                try clickAt(CGPoint(x: frame.midX, y: frame.midY), in: window)
                let popover = try popoverWindow()
                defer { popover.close() }
                let pickers = all(NSDatePicker.self, in: popover)
                let graphical = try XCTUnwrap(pickers.first { $0.datePickerStyle == .clockAndCalendar }, "\(pickers)")
                XCTAssertEqual(graphical.dateValue, try date(10))
                XCTAssertTrue(popover.contentView.map { $0.bounds.contains(graphical.convert(graphical.bounds, to: $0)) } ?? false, "cut off")
                @MainActor func pick(_ date: Date) {
                    graphical.dateValue = date
                    graphical.sendAction(graphical.action, to: graphical.target)
                    settle(popover)
                    settle(window)
                }
                let other = isTime ? try date(10, 14, 45) : try date(12)
                pick(other)
                XCTAssertEqual(model.value, other)
                pick(try date(25))
                XCTAssertEqual(model.value, limits.upperBound, "past the last day allowed")
            }
        }
    }

    /// Two days clicked in the calendar that the field's own button opens.
    func testDateRangePopoverWritesTheTwoClickedDaysAndCloses() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "GMT"))
        let locale = Locale(identifier: "en_US")
        func date(_ day: Int) throws -> Date { try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: day))) }
        let days = LumenDateRangeDays(calendar, timeZone: calendar.timeZone, locale: locale)
        try catching {
            let model = Model(try date(10)..<date(13))
            let window = show(Live(model: model) {
                LumenDateRangeField(selection: $0)
                    .environment(\.calendar, calendar).environment(\.timeZone, calendar.timeZone).environment(\.locale, locale)
            })
            defer { window.close() }
            try press("Choose Dates", in: window)
            let popover = try popoverWindow()
            defer { popover.close() }
            try press(days.fullDate(try date(24)), in: popover)
            XCTAssertEqual(model.value, try date(10)..<date(13), "One click changes nothing")
            try press(days.fullDate(try date(17)), in: popover)
            settle(window)
            XCTAssertEqual(model.value, try date(17)..<date(25))
        }
    }

    func testRuleEditorWritesTheChosenMatch() throws {
        try catching {
            let match = Model(LumenRuleMatch.all)
            let conditions = [LumenRuleCondition(field: "name", comparison: "is")]
            let window = show(Live(model: match) {
                LumenRuleEditor(match: $0, conditions: .constant(conditions), fields: ["name"]) { _ in ["is"] }
            }, size: CGSize(width: 640, height: 200))
            defer { window.close() }
            let buttons = menuButtons(in: window)
            let top = try XCTUnwrap(buttons.max { $0.midY < $1.midY })
            try choose(LumenRuleMatch.any.title, at: top, in: window)
            XCTAssertEqual(match.value, .any)
        }
    }

    func testSidebarSwitcherContextMenuWritesTheArrangement() throws {
        try catching {
            let arrangement = Model("")
            let panes = [LumenSidebarItem(id: "files", title: "Files", systemImage: "folder"),
                         LumenSidebarItem(id: "search", title: "Search", systemImage: "magnifyingglass")]
            let window = show(Live(model: arrangement) {
                LumenSidebarSwitcher(selection: .constant("files"), items: panes, arrangement: $0)
            })
            defer { window.close() }
            let pane = try frame("Search", in: window)
            // What a right click there asks the view for.
            let click = try XCTUnwrap(NSEvent.mouseEvent(with: .rightMouseDown, location: CGPoint(x: pane.midX, y: pane.midY),
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            let menu = try XCTUnwrap(window.contentView?.menu(for: click), "The pane has no context menu")
            try perform("Hide Search", in: menu, window)
            XCTAssertEqual(LumenToolLayout(encoded: arrangement.value, all: ["files", "search"]).visible, ["files"])
        }
    }

    func testFontPickerWritesFamilyStyleAndSize() throws {
        try catching {
            let family = Model("Menlo"), style = Model("Regular"), size = Model(12.0)
            let window = show(LumenFontPicker(family: family.binding, style: style.binding, size: size.binding,
                                              families: ["Menlo", "Monaco"]), size: CGSize(width: 600, height: 200))
            defer { window.close() }
            try choose("Bold", at: try menuButton(1, in: window), in: window)
            XCTAssertEqual(style.value, "Bold")
            try choose("Monaco", at: try menuButton(0, in: window), in: window)
            XCTAssertEqual(family.value, "Monaco")
            XCTAssertEqual(style.value, "Regular", "Monaco has no bold, so the style follows")
            try type("18", in: try XCTUnwrap(fields(window).first), window)
            leave(window)
            XCTAssertEqual(size.value, 18)
        }
    }

    func testPanelDeckControlsWriteTheChosenDeckAndShowIt() throws {
        try catching {
            let selection = Model("log"), presented = Model(false)
            let decks = [LumenPanelDeck(id: "log", title: "Log", systemImage: "doc.text"),
                         LumenPanelDeck(id: "output", title: "Output", systemImage: "terminal")]
            let window = show(LumenPanelDeckControls(decks: decks, selection: selection.binding, isPresented: presented.binding))
            defer { window.close() }
            try choose("Output", at: try menuButton(in: window), in: window)
            XCTAssertEqual(selection.value, "output")
            XCTAssertTrue(presented.value, "Choosing a panel shows it")
            try press("Panel", in: window)
            XCTAssertFalse(presented.value)
        }
    }

    func testHuePickerButtonWritesTheSwatchClickedInItsPopover() throws {
        try catching {
            let model = Model(LumenToken.hueViolet)
            let window = show(Live(model: model) { LumenHuePickerButton("Tint", selection: $0) })
            defer { window.close() }
            try press("Tint", in: window)
            let popover = try popoverWindow()
            defer { popover.close() }
            try press("Teal", in: popover)
            XCTAssertEqual(model.value, .hueTeal)
        }
    }

    func testIconPickerWritesTheIconClickedInItsPopover() throws {
        try catching {
            let model = Model("star")
            let choices = [LumenIconChoice(id: "star", systemImage: "star", hue: .hueBlue),
                           LumenIconChoice(id: "leaf", systemImage: "leaf", hue: .hueGreen)]
            let window = show(Live(model: model) { LumenIconPicker(selection: $0, choices: choices) })
            defer { window.close() }
            try press("Choose Icon", in: window)
            let popover = try popoverWindow()
            defer { popover.close() }
            let tiles = elements(in: popover).filter { text($0, "accessibilityRole") == "AXButton" }
                .compactMap { ($0.value(forKey: "accessibilityFrame") as? NSValue).map { popover.convertFromScreen($0.rectValue) } }
                .sorted { $0.minX < $1.minX }
            XCTAssertEqual(tiles.count, 2)
            let second = try XCTUnwrap(tiles.last)
            try clickAt(CGPoint(x: second.midX, y: second.midY), in: popover)
            XCTAssertEqual(model.value, "leaf")
        }
    }
}
