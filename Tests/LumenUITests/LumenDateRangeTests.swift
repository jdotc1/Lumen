import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

@MainActor final class LumenDateRangeTests: LumenTextDefectCase {
    private func days(_ zone: String = "GMT", _ identifier: Calendar.Identifier = .gregorian,
                      locale: String = "en_US", firstWeekday: Int = 1) -> LumenDateRangeDays {
        var calendar = Calendar(identifier: identifier)
        calendar.firstWeekday = firstWeekday
        return LumenDateRangeDays(calendar, timeZone: TimeZone(identifier: zone)!, locale: Locale(identifier: locale))
    }

    /// A Gregorian wall-clock time in a zone, whatever calendar is under test.
    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0,
                      zone: String = "GMT") -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    // MARK: Days

    func testARangeRunsFromADaysStartToTheDayAfterTheLast() {
        let days = days()
        let range = days.range(date(2026, 3, 10, 15), date(2026, 3, 12, 9))
        XCTAssertEqual(range, date(2026, 3, 10)..<date(2026, 3, 13))
        XCTAssertTrue(range.contains(date(2026, 3, 12, 23, 59)))
        XCTAssertEqual(days.range(date(2026, 3, 12, 9), date(2026, 3, 10, 15)), range, "Either order")
        XCTAssertEqual(days.firstDay(range), date(2026, 3, 10))
        XCTAssertEqual(days.lastDay(range), date(2026, 3, 12))
    }

    func testReadingAnUnalignedOrEmptyRange() {
        let days = days()
        let unaligned = date(2026, 3, 10, 15)..<date(2026, 3, 12, 9)
        XCTAssertEqual(days.firstDay(unaligned), date(2026, 3, 10))
        XCTAssertEqual(days.lastDay(unaligned), date(2026, 3, 12))
        let empty = date(2026, 3, 10)..<date(2026, 3, 10)
        XCTAssertEqual(days.lastDay(empty), date(2026, 3, 10), "An empty range is its own day")
        let midDay = date(2026, 3, 10, 8)..<date(2026, 3, 10, 8)
        XCTAssertEqual(days.lastDay(midDay), date(2026, 3, 10))
    }

    func testDaysAcrossSummerTimeBothWays() {
        let zone = "America/New_York"
        let days = days(zone)
        // Forward on 8 March 2026 (23 hours), back on 1 November (25 hours).
        for (month, day, hours) in [(3, 8, 23.0), (11, 1, 25.0)] {
            let range = days.range(date(2026, month, day, 12, zone: zone), date(2026, month, day, 12, zone: zone))
            XCTAssertEqual(range.lowerBound, date(2026, month, day, zone: zone))
            XCTAssertEqual(range.upperBound, date(2026, month, day + 1, zone: zone))
            XCTAssertEqual(range.upperBound.timeIntervalSince(range.lowerBound), hours * 3600)
            XCTAssertEqual(days.lastDay(range), range.lowerBound)
            let week = days.grid(date(2026, month, 15, zone: zone)).compactMap { $0 }
            XCTAssertEqual(week, (1...week.count).map { date(2026, month, $0, zone: zone) })
        }
    }

    func testADayWithoutAMidnight() {
        // Santiago's clocks go from midnight to 1:00 on 6 September 2026.
        let zone = "America/Santiago"
        let days = days(zone)
        let gap = days.day(date(2026, 9, 6, 12, zone: zone))
        XCTAssertEqual(gap, date(2026, 9, 6, 1, zone: zone))
        let range = days.range(date(2026, 9, 5, 12, zone: zone), gap)
        XCTAssertEqual(range, date(2026, 9, 5, zone: zone)..<date(2026, 9, 7, zone: zone))
        let grid = days.grid(date(2026, 9, 15, zone: zone)).compactMap { $0 }
        XCTAssertEqual(grid.count, 30)
        XCTAssertEqual(grid[5], gap)
        XCTAssertEqual(grid[6], date(2026, 9, 7, zone: zone), "The next day starts at midnight again")
    }

    func testTheGridStartsOnTheCalendarsFirstWeekday() {
        // 1 December 2026 is a Tuesday.
        for (first, lead, symbols) in [(1, 2, ["S", "M", "T", "W", "T", "F", "S"]),
                                       (2, 1, ["M", "T", "W", "T", "F", "S", "S"])] {
            let days = days(firstWeekday: first)
            let grid = days.grid(date(2026, 12, 15))
            XCTAssertEqual(grid.count, 42)
            XCTAssertEqual(grid.firstIndex { $0 != nil }, lead)
            XCTAssertEqual(grid.compactMap { $0 }.count, 31)
            XCTAssertEqual(days.weekdaySymbols, symbols)
        }
    }

    func testFrenchNamesKeepTheCalendarsFirstWeekday() {
        let days = days(locale: "fr_FR", firstWeekday: 1)
        XCTAssertEqual(days.calendar.firstWeekday, 1, "A French locale alone would start on Monday")
        XCTAssertEqual(days.weekdaySymbols, ["D", "L", "M", "M", "J", "V", "S"])
        XCTAssertEqual(days.monthTitle(date(2026, 12, 1)), "décembre 2026")
        XCTAssertEqual(days.fullDate(date(2026, 12, 1)), "mardi 1 décembre 2026")
    }

    func testAJapaneseCalendar() {
        let days = days("Asia/Tokyo", .japanese, locale: "en_US")
        let zone = "Asia/Tokyo"
        let range = days.range(date(2026, 12, 30, zone: zone), date(2027, 1, 2, zone: zone))
        XCTAssertEqual(range, date(2026, 12, 30, zone: zone)..<date(2027, 1, 3, zone: zone))
        XCTAssertEqual(days.grid(date(2027, 1, 15, zone: zone)).compactMap { $0 }.count, 31)
        XCTAssertEqual(days.month(date(2026, 12, 30, zone: zone), by: 1), date(2027, 1, 1, zone: zone))
        XCTAssertEqual(days.dayNumber(date(2026, 12, 30, zone: zone)), "30")
        XCTAssertTrue(days.monthTitle(date(2026, 12, 1, zone: zone)).contains("Reiwa"),
                      days.monthTitle(date(2026, 12, 1, zone: zone)))
    }

    // MARK: Limits and typing

    func testLimitsInTheMiddleOfADayAllowThatWholeDay() {
        let days = days()
        let limits = date(2026, 3, 10, 15)...date(2026, 3, 20, 9)
        XCTAssertTrue(days.allows(date(2026, 3, 10), in: limits))
        XCTAssertTrue(days.allows(date(2026, 3, 20, 23), in: limits))
        XCTAssertFalse(days.allows(date(2026, 3, 9, 23), in: limits))
        XCTAssertFalse(days.allows(date(2026, 3, 21), in: limits))
        XCTAssertEqual(days.clamp(date(2026, 3, 1), to: limits), date(2026, 3, 10))
        XCTAssertEqual(days.clamp(date(2026, 4, 1), to: limits), date(2026, 3, 20))
    }

    func testLimitsWithinOneDay() {
        let days = days()
        let limits = date(2026, 3, 10, 9)...date(2026, 3, 10, 17)
        XCTAssertTrue(days.allows(date(2026, 3, 10), in: limits))
        XCTAssertEqual(days.typed(date(2026, 3, 14), at: .last, in: date(2026, 3, 10)..<date(2026, 3, 11), limits: limits).range,
                       date(2026, 3, 10)..<date(2026, 3, 11))
    }

    func testEditorsGetWholeDaysAndNoLimitForAnEndOutsideThem() {
        let days = days()
        let limits = date(2026, 3, 10, 15)...date(2026, 3, 20, 9)
        XCTAssertEqual(days.editorLimits(showing: date(2026, 3, 12), limits),
                       date(2026, 3, 10)...date(2026, 3, 21).addingTimeInterval(-1))
        XCTAssertNil(days.editorLimits(showing: date(2026, 3, 2), limits))
        XCTAssertNil(days.editorLimits(showing: date(2026, 3, 12), nil))
    }

    func testADayTypedPastTheOtherEndTakesItAlongAndGivesItBack() {
        let days = days()
        let start = date(2026, 3, 10)..<date(2026, 3, 13)
        func one(_ day: Int) -> Range<Date> { date(2026, 3, day)..<date(2026, 3, day + 1) }
        XCTAssertEqual(days.typed(date(2026, 3, 11), at: .first, in: start, limits: nil).range, date(2026, 3, 11)..<date(2026, 3, 13))
        XCTAssertEqual(days.typed(date(2026, 3, 12), at: .first, in: start, limits: nil).range, one(12))
        XCTAssertEqual(days.typed(date(2026, 3, 10), at: .last, in: start, limits: nil).range, one(10))
        XCTAssertNil(days.typed(date(2026, 3, 12), at: .first, in: start, limits: nil).passed, "the same day passes nothing")

        for (end, past, further, back, restored) in [(LumenDateRangeDays.End.first, 15, 20, 11, date(2026, 3, 11)..<date(2026, 3, 13)),
                                                     (.last, 5, 2, 11, date(2026, 3, 10)..<date(2026, 3, 12))] {
            let first = days.typed(date(2026, 3, past), at: end, in: start, limits: nil)
            XCTAssertEqual(first.range, one(past), "\(end)")
            let second = days.typed(date(2026, 3, further), at: end, in: first.range, after: first.passed, limits: nil)
            XCTAssertEqual(second.range, one(further), "\(end)")
            let third = days.typed(date(2026, 3, back), at: end, in: second.range, after: second.passed, limits: nil)
            XCTAssertEqual(third.range, restored, "\(end)")
            XCTAssertNil(third.passed, "\(end)")

            let app = date(2026, 3, 1)..<date(2026, 3, 29)
            XCTAssertEqual(days.typed(date(2026, 3, 11), at: end, in: app, after: first.passed, limits: nil).range,
                           end == .first ? date(2026, 3, 11)..<date(2026, 3, 29) : date(2026, 3, 1)..<date(2026, 3, 12), "\(end): the app's own value")
            let other: LumenDateRangeDays.End = end == .first ? .last : .first
            let across = days.typed(date(2026, 3, past), at: other, in: first.range, after: first.passed, limits: nil)
            XCTAssertEqual(across.range, one(past), "\(end): the other part of the field")
        }
    }

    func testAWriteClampsBothEnds() {
        let days = days()
        let limits = date(2026, 3, 10)...date(2026, 3, 20)
        let outside = date(2026, 3, 1)..<date(2026, 3, 31)
        XCTAssertEqual(days.typed(date(2026, 3, 12), at: .first, in: outside, limits: limits).range,
                       date(2026, 3, 12)..<date(2026, 3, 21))
        XCTAssertEqual(days.typed(date(2026, 3, 12), at: .last, in: outside, limits: limits).range,
                       date(2026, 3, 10)..<date(2026, 3, 13))
    }

    // MARK: The month grid

    private final class Picks {
        var ranges: [Range<Date>] = []
        var months: [Date] = []
    }

    private func grid(_ picks: Picks, limits: ClosedRange<Date>? = nil) -> NSWindow {
        let days = days()
        return host(LumenDateRangePicker(selection: date(2026, 12, 7)..<date(2026, 12, 10), in: limits,
                                         calendar: days.calendar, today: date(2026, 12, 30)) { picks.ranges.append($0) }
                        .frame(width: 260).padding(12),
                    size: CGSize(width: 300, height: 320), cell: Self.cells[0])
    }

    private func press(_ label: String, in window: NSWindow) throws {
        _ = LumenLayoutAudit.textNodes(in: window)
        settle(window)
        let frames = (LumenLayoutAudit.renderedElements(in: window) + LumenLayoutAudit.textNodes(in: window))
            .filter { $0.source == label }.map { window.convertFromScreen($0.frame) }
        let frame = try XCTUnwrap(frames.min { $0.width * $0.height < $1.width * $1.height },
                                  "Nothing drawn for ‘\(label)’")
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: CGPoint(x: frame.midX, y: frame.midY),
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)))
        }
        settle(window)
    }

    private func label(_ day: Int, month: Int = 12) -> String { days().fullDate(date(2026, month, day)) }

    func testTwoClicksInEitherOrderGiveTheRangeAndOneGivesNothing() throws {
        for (first, second) in [(14, 18), (18, 14)] {
            let picks = Picks()
            let window = grid(picks)
            defer { window.close() }
            try press(label(first), in: window)
            XCTAssertEqual(picks.ranges, [], "One click changes nothing")
            try press(label(second), in: window)
            XCTAssertEqual(picks.ranges, [date(2026, 12, 14)..<date(2026, 12, 19)])
        }
    }

    func testTheArrowsChangeTheMonthAndADayOutsideTheLimitsCannotBePicked() throws {
        let picks = Picks()
        let window = grid(picks, limits: date(2026, 11, 20, 13)...date(2026, 12, 20, 2))
        defer { window.close() }
        try press(label(21), in: window)
        try press(label(22), in: window)
        XCTAssertEqual(picks.ranges, [])
        try press("Previous Month", in: window)
        try press(label(19, month: 11), in: window)
        try press(label(20, month: 11), in: window)
        try press(label(23, month: 11), in: window)
        XCTAssertEqual(picks.ranges, [date(2026, 11, 20)..<date(2026, 11, 24)])
    }

    // MARK: The field

    func testReadingNeverWrites() {
        var writes = 0
        let stored = date(2026, 3, 2, 15)..<date(2026, 3, 30, 9)
        let binding = Binding(get: { stored }, set: { _ in writes += 1 })
        let window = host(LumenDateRangeField(selection: binding, in: date(2026, 3, 10)...date(2026, 3, 20))
            .environment(\.timeZone, TimeZone(identifier: "GMT")!),
                          size: CGSize(width: 420, height: 120), cell: Self.cells[0])
        defer { window.close() }
        let editors = Self.editors(window.contentView)
        XCTAssertEqual(editors.map(\.dateValue).sorted(), [date(2026, 3, 2), date(2026, 3, 30)],
                       "Both ends show as stored, outside the limits")
        XCTAssertEqual(writes, 0)
    }

    static func editors(_ view: NSView?) -> [LumenEntryNativeDatePicker.Editor] {
        guard let view else { return [] }
        if let editor = view as? LumenEntryNativeDatePicker.Editor { return [editor] }
        return view.subviews.flatMap { editors($0) }
    }

    func testANarrowFieldFoldsAndDoesNotOverflow() throws {
        let field = LumenDateRangeField(selection: .constant(date(2026, 3, 10)..<date(2026, 3, 13)))
        for (name, cell, density, width) in [("standard", Self.cells[0], LumenDensity.regular, CGFloat(180)),
                                             ("text 1.3", Self.cells[1], .regular, 210),
                                             ("compact", Self.cells[0], .compact, 180)] {
            for (offered, folds) in [(CGFloat(400), false), (width, true)] {
                let window = host(field.environment(\.lumenDensity, density).frame(width: offered),
                                  size: CGSize(width: 420, height: 160), cell: cell)
                defer { window.close() }
                let editors = Self.editors(window.contentView).map { $0.convert($0.bounds, to: nil) }
                XCTAssertEqual(editors.count, 2, name)
                guard editors.count == 2 else { continue }
                XCTAssertEqual(abs(editors[0].midY - editors[1].midY) > 8, folds, "Two lines: \(name) at \(offered)")
                _ = LumenLayoutAudit.textNodes(in: window)
                settle(window)
                let button = try XCTUnwrap((LumenLayoutAudit.renderedElements(in: window)
                    + LumenLayoutAudit.textNodes(in: window)).first { $0.source == "Choose Dates" }, name)
                for frame in editors + [window.convertFromScreen(button.frame)] {
                    XCTAssertGreaterThanOrEqual(frame.minX, -0.5, "\(name) at \(offered)")
                    XCTAssertLessThanOrEqual(frame.maxX, offered + 0.5, "\(name) at \(offered)")
                }
            }
        }
    }
}
