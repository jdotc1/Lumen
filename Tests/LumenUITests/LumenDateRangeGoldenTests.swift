import SwiftUI
import XCTest
import LumenConformance
import LumenTokens
import LumenUI

@MainActor final class LumenDateRangeGoldenTests: XCTestCase {
    func testDateRangeFieldAndMonth() {
        let registry = LumenRegistry.core
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Goldens")
        let variants = LumenSnapshot.Variant.all(for: registry.galleryThemes)
        XCTAssertEqual(variants.count, 6)
        for variant in variants {
            check(DateRangeSubject(), name: "date-range", variant: variant, registry: registry, directory: directory)
        }
        let standard = LumenSnapshot.Variant(themeID: LumenThemes.standardID, colorScheme: .light)
        check(DateRangeSubject().lumenTextScale(1.3), name: "date-range-scale-1.3",
              variant: standard, registry: registry, directory: directory)
        check(DateRangeSubject().environment(\.lumenDensity, .compact), name: "date-range-compact",
              variant: standard, registry: registry, directory: directory)
    }

    private func check<V: View>(_ view: V, name: String, variant: LumenSnapshot.Variant,
                               registry: LumenRegistry, directory: URL) {
        let outcome = LumenSnapshot.verify(view, named: name, size: CGSize(width: 680, height: 560),
            variant: variant, registry: registry, goldenDirectory: directory, renderer: .window)
        if let message = outcome.failureMessage { XCTFail("\(variant.label): \(message)") }
    }
}

private struct DateRangeSubject: View {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 1
        return calendar
    }

    private static func day(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day))!
    }

    /// December 9 through 22, with today on the 30th and the limits from the 3rd.
    private let selection = day(9)..<day(23)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LumenFormRow("Dates") { LumenDateRangeField(selection: .constant(selection)) }
            LumenFormRow("Disabled") { LumenDateRangeField(selection: .constant(selection)).disabled(true) }
            LumenDateRangeField(selection: .constant(selection)).frame(width: 180)
            HStack(alignment: .top, spacing: 16) {
                popover(selection: selection, pending: nil, today: Self.day(30))
                popover(selection: selection, pending: Self.day(16), today: Self.day(16))
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .environment(\.calendar, Self.calendar)
        .environment(\.timeZone, Self.calendar.timeZone)
        .environment(\.locale, Locale(identifier: "en_US"))
    }

    private func popover(selection: Range<Date>, pending: Date?, today: Date) -> some View {
        LumenPopoverContent("Date Range", systemImage: "calendar") {
            LumenDateRangeMonth(selection: selection, in: Self.day(3)...Self.day(31), calendar: Self.calendar,
                                today: today, month: .constant(Self.day(1)), pending: .constant(pending)) { _ in }
        }
    }
}
