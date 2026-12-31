import SwiftUI
import LumenTokens

// A range of whole days. The value is half open: from the start of the first day up to, not
// including, the start of the day after the last, so `contains` is right at any time of the last day.
// Days are only ever counted with a `Calendar`: a day is not always 86,400 seconds, and does not
// always start at midnight.

/// The arithmetic of a date range, over one working calendar.
struct LumenDateRangeDays {
    enum End: Hashable { case first, last }

    /// The day at the other end that a typed day went past and took along. Typing back before it brings it back.
    struct Passed: Equatable {
        let end: End
        let day: Date
        /// The value written then. With any other value the app or the person has moved on.
        let written: Range<Date>
    }

    let calendar: Calendar

    init(_ calendar: Calendar) { self.calendar = calendar }

    /// The environment's calendar in the environment's time zone and locale, with the calendar's own
    /// first weekday (setting a locale may replace it).
    init(_ calendar: Calendar, timeZone: TimeZone, locale: Locale) {
        var working = calendar
        let first = calendar.firstWeekday
        working.timeZone = timeZone
        working.locale = locale
        working.firstWeekday = first
        self.calendar = working
    }

    // MARK: Days

    private func interval(of component: Calendar.Component, for date: Date) -> DateInterval {
        calendar.dateInterval(of: component, for: date) ?? DateInterval(start: date, duration: 0)
    }

    /// The start of the day holding `date`.
    func day(_ date: Date) -> Date { interval(of: .day, for: date).start }

    /// From the start of the earlier day to the start of the day after the later one.
    func range(_ one: Date, _ other: Date) -> Range<Date> {
        day(min(one, other))..<interval(of: .day, for: max(one, other)).end
    }

    func firstDay(_ range: Range<Date>) -> Date { day(range.lowerBound) }

    /// The day holding the instant just before the upper bound; an empty range is its own day.
    func lastDay(_ range: Range<Date>) -> Date {
        guard !range.isEmpty else { return firstDay(range) }
        return day(Date(timeIntervalSinceReferenceDate: range.upperBound.timeIntervalSinceReferenceDate.nextDown))
    }

    // MARK: Limits

    /// The first and last day the limits allow, each including its whole day.
    func days(_ limits: ClosedRange<Date>?) -> ClosedRange<Date>? {
        limits.map { day($0.lowerBound)...day($0.upperBound) }
    }

    func allows(_ date: Date, in limits: ClosedRange<Date>?) -> Bool {
        days(limits).map { $0.contains(day(date)) } ?? true
    }

    func clamp(_ date: Date, to limits: ClosedRange<Date>?) -> Date {
        guard let allowed = days(limits) else { return day(date) }
        return min(max(day(date), allowed.lowerBound), allowed.upperBound)
    }

    /// What an editor may show: the allowed days whole, or no limit for an end that already lies
    /// outside them, which an editor would otherwise move.
    func editorLimits(showing date: Date, _ limits: ClosedRange<Date>?) -> ClosedRange<Date>? {
        guard let allowed = days(limits), allowed.contains(day(date)) else { return nil }
        return allowed.lowerBound...interval(of: .day, for: allowed.upperBound).end.addingTimeInterval(-1)
    }

    // MARK: Typing

    /// The range after a day is typed into one end, and what to remember for the next one typed there.
    func typed(_ date: Date, at end: End, in range: Range<Date>, after passed: Passed? = nil,
               limits: ClosedRange<Date>?) -> (range: Range<Date>, passed: Passed?) {
        let new = clamp(date, to: limits)
        let kept = passed.flatMap { $0.end == end && $0.written == range ? $0.day : nil }
        let other = clamp(kept ?? (end == .first ? lastDay(range) : firstDay(range)), to: limits)
        if end == .first ? new <= other : new >= other { return (self.range(new, other), nil) }
        let written = self.range(new, new)
        return (written, Passed(end: end, day: other, written: written))
    }

    // MARK: Months

    /// The start of the month holding `date`.
    func month(_ date: Date) -> Date { interval(of: .month, for: date).start }

    func month(_ date: Date, by count: Int) -> Date {
        month(calendar.date(byAdding: .month, value: count, to: month(date)) ?? date)
    }

    /// Six weeks of seven cells from the calendar's first weekday, so a month grid keeps one height.
    /// A cell of another month is `nil`.
    func grid(_ date: Date) -> [Date?] {
        let month = interval(of: .month, for: date)
        let lead = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
        // Counted from the middle of the first day, which every day has.
        let base = calendar.date(byAdding: .hour, value: 12, to: month.start) ?? month.start
        return (0..<42).map { index in
            guard let other = calendar.date(byAdding: .day, value: index - lead, to: base),
                  other >= month.start, other < month.end else { return nil }
            return day(other)
        }
    }

    /// The weekdays' shortest names, from the calendar's first weekday.
    var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = (calendar.firstWeekday - 1) % max(symbols.count, 1)
        return Array(symbols[first...] + symbols[..<first])
    }

    private var locale: Locale { calendar.locale ?? .current }

    private func style(_ base: Date.FormatStyle) -> Date.FormatStyle {
        var style = base
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        style.locale = locale
        return style
    }

    func monthTitle(_ date: Date) -> String { date.formatted(style(.dateTime.year().month(.wide))) }

    func fullDate(_ date: Date) -> String { date.formatted(style(Date.FormatStyle(date: .complete, time: .omitted))) }

    func dayNumber(_ date: Date) -> String {
        calendar.component(.day, from: date).formatted(.number.locale(locale))
    }
}

/// One month of days to pick a range from: the first click holds a day, the second, before or after
/// it, gives the range. The month shown and the day held are the caller's state.
package struct LumenDateRangeMonth: View {
    private let selection: Range<Date>
    private let limits: ClosedRange<Date>?
    private let days: LumenDateRangeDays
    private let today: Date
    @Binding private var month: Date
    @Binding private var pending: Date?
    private let onSelect: (Range<Date>) -> Void

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.isEnabled) private var isEnabled

    package init(selection: Range<Date>, in limits: ClosedRange<Date>? = nil, calendar: Calendar, today: Date,
                 month: Binding<Date>, pending: Binding<Date?>, onSelect: @escaping (Range<Date>) -> Void) {
        self.selection = selection
        self.limits = limits
        self.days = LumenDateRangeDays(calendar)
        self.today = today
        _month = month
        _pending = pending
        self.onSelect = onSelect
    }

    /// The two ends drawn: only the day held while there is one.
    private var ends: (first: Date, last: Date) {
        if let pending { return (days.day(pending), days.day(pending)) }
        return (days.firstDay(selection), days.lastDay(selection))
    }

    package var body: some View {
        let cells = days.grid(month)
        let allowed = days.days(limits)
        VStack(spacing: metrics.spacing.s2) {
            HStack(spacing: metrics.spacing.s2) {
                LumenGlyphButton(systemImage: "chevron.backward",
                                 title: lumenLocalized(String(localized: "Previous Month", bundle: .module, comment: "Date range button.")),
                                 enabled: allowed.map { days.month(month) > days.month($0.lowerBound) } ?? true) {
                    month = days.month(month, by: -1)
                }
                Text(days.monthTitle(month))
                    .font(metrics.typography.bodyEmphasized)
                    .foregroundStyle(palette[.fgPrimary])
                    .lineLimit(1)
                    .lumenNeverTruncates(days.monthTitle(month))
                    .frame(maxWidth: .infinity)
                LumenGlyphButton(systemImage: "chevron.forward",
                                 title: lumenLocalized(String(localized: "Next Month", bundle: .module, comment: "Date range button.")),
                                 enabled: allowed.map { days.month(month) < days.month($0.upperBound) } ?? true) {
                    month = days.month(month, by: 1)
                }
            }
            VStack(spacing: metrics.spacing.s1) {
                HStack(spacing: 0) {
                    ForEach(Array(days.weekdaySymbols.enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(metrics.typography.caption)
                            .foregroundStyle(palette[.fgSecondary])
                            .lineLimit(1)
                            .lumenNeverTruncates(name)
                            .frame(minWidth: metrics.layout.minimumHitTarget, maxWidth: .infinity,
                                   minHeight: metrics.layout.controlHeight)
                            .accessibilityHidden(true)
                    }
                }
                ForEach(0..<6, id: \.self) { week in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            let index = week * 7 + column
                            if index < cells.count, let date = cells[index] {
                                cell(date, column: column)
                            } else {
                                Color.clear.frame(minWidth: metrics.layout.minimumHitTarget, maxWidth: .infinity)
                                    .frame(height: metrics.layout.controlHeight)
                            }
                        }
                    }
                }
            }
        }
    }

    private func cell(_ date: Date, column: Int) -> some View {
        let (first, last) = ends
        let isEnd = date == first || date == last
        let isBetween = date > first && date < last
        let isToday = date == days.day(today)
        let allowed = days.allows(date, in: limits)
        let shape = RoundedRectangle(cornerRadius: metrics.radius.sm, style: .continuous)
        return Button {
            if let held = pending {
                pending = nil
                onSelect(days.range(held, date))
            } else {
                pending = date
            }
        } label: {
            Text(days.dayNumber(date))
                .font(metrics.typography.body.monospacedDigit())
                .foregroundStyle(palette[isEnd ? .accentFilledForeground : .fgPrimary])
                .lineLimit(1)
                .lumenNeverTruncates(days.dayNumber(date))
                .frame(minWidth: metrics.layout.minimumHitTarget, maxWidth: .infinity)
                .frame(height: metrics.layout.controlHeight)
                .background {
                    ZStack {
                        // The band runs from end to end; under an end it covers only the inner half,
                        // and it is rounded where a week cuts it.
                        if first < last, isBetween || isEnd {
                            let leading = isBetween && column == 0, trailing = isBetween && column == 6
                            HStack(spacing: 0) {
                                Color.clear.overlay { if date != first { palette[.bgSelected] } }
                                Color.clear.overlay { if date != last { palette[.bgSelected] } }
                            }
                            .clipShape(UnevenRoundedRectangle(
                                topLeadingRadius: leading ? metrics.radius.sm : 0,
                                bottomLeadingRadius: leading ? metrics.radius.sm : 0,
                                bottomTrailingRadius: trailing ? metrics.radius.sm : 0,
                                topTrailingRadius: trailing ? metrics.radius.sm : 0, style: .continuous))
                        }
                        if isEnd {
                            // Today's ring stays apart from the fill under it.
                            shape.fill(palette[.accentFilled])
                                .padding(isToday ? metrics.stroke.focus + metrics.stroke.hairline : 0)
                                .frame(maxWidth: metrics.layout.controlHeight)
                        }
                        if isToday {
                            shape.strokeBorder(palette[.accent], lineWidth: metrics.stroke.regular)
                                .frame(maxWidth: metrics.layout.controlHeight)
                        }
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.lumenBare)
        .lumenDisabledFade(allowed && isEnabled)
        .disabled(!allowed)
        .accessibilityLabel(days.fullDate(date))
        .accessibilityAddTraits(isEnd || isBetween ? .isSelected : [])
    }
}

/// The calendar button's popover: the grid, with the month shown and the day held new at each opening.
struct LumenDateRangePicker: View {
    let selection: Range<Date>
    let limits: ClosedRange<Date>?
    let calendar: Calendar
    let today: Date
    let onSelect: (Range<Date>) -> Void
    @State private var month: Date
    @State private var pending: Date?

    init(selection: Range<Date>, in limits: ClosedRange<Date>?, calendar: Calendar, today: Date,
         onSelect: @escaping (Range<Date>) -> Void) {
        self.selection = selection
        self.limits = limits
        self.calendar = calendar
        self.today = today
        self.onSelect = onSelect
        let days = LumenDateRangeDays(calendar)
        _month = State(initialValue: days.month(days.clamp(days.firstDay(selection), to: limits)))
    }

    var body: some View {
        LumenDateRangeMonth(selection: selection, in: limits, calendar: calendar, today: today,
                            month: $month, pending: $pending, onSelect: onSelect)
    }
}

/// A first and a last day in one field, with a calendar to pick both.
///
/// The value runs from the start of the first day up to, not including, the start of the day after
/// the last, so a time anywhere on the last day is inside it:
///
/// ```swift
/// @State private var week = monday..<nextMonday   // Monday through Sunday
/// LumenDateRangeField(selection: $week)
/// let shown = entries.filter { week.contains($0.date) }
/// ```
///
/// Both days of `limits` are allowed, whatever their time of day. A value that isn't on day starts,
/// or lies outside the limits, is shown and left as it is until the person edits it.
///
/// A day typed past the other end takes that end along. Typing back before it, without leaving that part
/// of the field, brings the other end back.
public struct LumenDateRangeField: View {
    @Binding private var selection: Range<Date>
    private let limits: ClosedRange<Date>?

    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenPalette) private var palette
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.locale) private var locale
    @Environment(\.fontResolutionContext) private var fontContext
    /// Until the editor it was typed in is left.
    @State private var passed: LumenDateRangeDays.Passed?
    @State private var showsCalendar = false
    @FocusState private var focused: LumenDateRangeDays.End?

    public init(selection: Binding<Range<Date>>, in limits: ClosedRange<Date>? = nil) {
        _selection = selection
        self.limits = limits
    }

    private var days: LumenDateRangeDays { LumenDateRangeDays(calendar, timeZone: timeZone, locale: locale) }

    public var body: some View {
        // Read here: the closure of an alignment guide may run off the main actor.
        let baseline = centredBaseline
        let halfLine = metrics.layout.controlHeight / 2
        ViewThatFits(in: .horizontal) {
            HStack(spacing: metrics.spacing.s2) {
                editor(.first)
                Text(verbatim: "–").foregroundStyle(palette[.fgSecondary]).accessibilityHidden(true)
                editor(.last)
                button
            }
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + baseline }
            .alignmentGuide(.lastTextBaseline) { $0[VerticalAlignment.center] + baseline }
            HStack(spacing: metrics.spacing.s2) {
                VStack(alignment: .leading, spacing: 0) {
                    editor(.first)
                    editor(.last)
                }
                button
            }
            .alignmentGuide(.firstTextBaseline) { _ in halfLine + baseline }
            .alignmentGuide(.lastTextBaseline) { $0.height - halfLine + baseline }
        }
        .font(metrics.typography.body)
        .foregroundStyle(palette[.fgPrimary])
        .padding(.leading, metrics.layout.fieldInset)
        .padding(.trailing, metrics.spacing.s1)
        .lumenChrome(.field, focused: focused != nil)
    }

    private func shownDay(_ end: LumenDateRangeDays.End) -> Date {
        end == .first ? days.firstDay(selection) : days.lastDay(selection)
    }

    private func editor(_ end: LumenDateRangeDays.End) -> some View {
        let shown = shownDay(end)
        return LumenEntryNativeDatePicker(selection: Binding(get: { shown }, set: { type($0, at: end) }),
                                          range: days.editorLimits(showing: shown, limits), dateOnly: true,
                                          onFocusLost: { if passed?.end == end { passed = nil } })
            .fixedSize()
            .focused($focused, equals: end)
            .frame(height: metrics.layout.controlHeight)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(end == .first
                ? lumenLocalized(String(localized: "First day", bundle: .module, comment: "Date range field label."))
                : lumenLocalized(String(localized: "Last day", bundle: .module, comment: "Date range field label.")))
    }

    private var button: some View {
        LumenGlyphButton(systemImage: "calendar",
                         title: lumenLocalized(String(localized: "Choose Dates", bundle: .module, comment: "Date range button."))) {
            showsCalendar.toggle()
        }
        .lumenPopover(isPresented: $showsCalendar,
                      title: lumenLocalized(String(localized: "Date Range", bundle: .module, comment: "Date range popover title.")),
                      systemImage: "calendar") {
            LumenDateRangePicker(selection: selection, in: limits, calendar: days.calendar, today: .now) { range in
                passed = nil
                selection = range
                showsCalendar = false
            }
        }
    }

    private func type(_ date: Date, at end: LumenDateRangeDays.End) {
        guard days.day(date) != shownDay(end) else { return }
        let result = days.typed(date, at: end, in: selection, after: passed, limits: limits)
        passed = result.passed
        selection = result.range
    }

    /// How far below the centre the baseline of one centred line of body text sits.
    private var centredBaseline: CGFloat {
        let font = metrics.typography.body.resolve(in: fontContext).ctFont
        return (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
    }
}
