import AppKit
import SwiftUI
import LumenTokens

// Panel and navigation pieces for a workspace window: capsule tabs whose icons take their hue when
// selected, filter fields and chips, a log console over a native table, a sidebar switcher and
// sections, document tabs and a status bar of compact menus.

// MARK: Panel tabs

/// One tab in a panel's tab strip.
public struct LumenPanelTab: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let hue: LumenToken

    public init(id: String, title: String, systemImage: String, hue: LumenToken = .accent) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
    }
}

/// A panel's tab strip: the selected tab sits on a soft accent fill and its icon takes its hue;
/// the others stay quiet until hovered.
public struct LumenPanelTabs: View {
    /// Which tabs show their titles: all, or only the selected one (for many tabs in a narrow
    /// panel; the others show their icon, with the title in the help tag).
    public enum Labels: Sendable { case all, selectedOnly }

    @Binding private var selection: String
    private let tabs: [LumenPanelTab]
    private let labels: Labels

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenForcedHover) private var forcedHover
    @Environment(\.lumenTabHoveredID) private var hoveredID
    @State private var hovered: String?
    @FocusState private var focused: Bool

    public init(selection: Binding<String>, tabs: [LumenPanelTab], labels: Labels = .all) {
        _selection = selection
        self.tabs = tabs
        self.labels = labels
    }

    public var body: some View {
        // Adapts to its column (PRINCIPLES §6, tab strips never push the layout wider): every title
        // when they fit, then only the selected tab's, then a strip that scrolls.
        ViewThatFits(in: .horizontal) {
            if labels == .all { strip(.all).fixedSize(horizontal: true, vertical: false) }
            strip(.selectedOnly).fixedSize(horizontal: true, vertical: false)
            ScrollView(.horizontal, showsIndicators: false) { strip(.selectedOnly) }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .lumenSelectionGroup(tabs.map(\.id), selection: $selection, focused: $focused)
        .accessibilityElement(children: .contain)
    }

    private func strip(_ labels: Labels) -> some View {
        HStack(spacing: metrics.spacing.s1) {
            ForEach(tabs) { tab in
                let selected = tab.id == selection
                Button { selection = tab.id } label: {
                    HStack(spacing: metrics.spacing.s2) {
                        LumenSymbol(tab.systemImage).foregroundStyle(selected ? palette.symbolInk(tab.hue, on: .bgElevated) : palette[.fgTertiary])
                        if labels == .all || selected {
                            Text(tab.title).font(metrics.typography.body).foregroundStyle(palette[selected ? .fgPrimary : .fgSecondary])
                                .lineLimit(1).lumenNeverTruncates(tab.title)
                        }
                    }
                    .font(metrics.typography.body)
                    .padding(.horizontal, metrics.spacing.s3)
                    .frame(height: metrics.layout.controlHeight)
                    .modifier(LumenTabActivity())
                    .background {
                        LumenTabChrome(strip: "panel", selected: selected,
                                       hovered: hovered == tab.id || forcedHover || hoveredID == tab.id)
                    }
                    .lumenGroupFocusRing(focused && selected, cornerRadius: LumenTabChrome.radius(metrics: metrics))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .onHover { hovered = $0 ? tab.id : (hovered == tab.id ? nil : hovered) }
                .help(tab.title)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(metrics.spacing.s1)
        .background(palette[.bgInset], in: LumenTabChrome.shape(radius: LumenTabChrome.radius(metrics: metrics) + metrics.spacing.s1))
    }
}

// MARK: Filter field and chips

/// A capsule filter field on `field.background`, with the filter symbol lit while it filters and a
/// clear button once there's text.
public struct LumenFilterField: View {
    @Binding private var text: String
    private let prompt: String
    private let takesInitialFocus: Bool

    @FocusState private var isFocused: Bool
    @State private var handedBackInitialFocus = false
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    /// - Parameter takesInitialFocus: whether the field may keep the focus a new window gives its first
    ///   text field. Off by default: a sidebar filter shouldn't capture typing meant for the content.
    public init(text: Binding<String>, prompt: String = LumenOtherDefaultStrings.filter, takesInitialFocus: Bool = false) {
        _text = text
        self.prompt = prompt
        self.takesInitialFocus = takesInitialFocus
    }

    public var body: some View {
        HStack(spacing: metrics.spacing.s2) {
            LumenSymbol("line.3.horizontal.decrease.circle")
                .foregroundStyle(palette[text.isEmpty ? .fgTertiary : .accent])
                .accessibilityHidden(true)
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(palette[.fgTertiary]))
                .lumenFieldStyle(.plain)
                .focused($isFocused)
                .foregroundStyle(palette[.fgPrimary])
                // Escape clears the filter, then leaves the field, as native search fields do.
                .onExitCommand { if text.isEmpty { isFocused = false } else { text = "" } }
            if !text.isEmpty {
                Button(lumenLocalized(String(localized: "Clear Filter", bundle: .module, comment: "Panels control text.")), systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .lumenIconOnlyControl(lumenLocalized(String(localized: "Clear Filter", bundle: .module, comment: "Panels control text.")))
                    .buttonStyle(.lumenPlain).lumenFocusRing()
                    .foregroundStyle(palette[.fgTertiary])
                    .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.minimumHitTarget)
                    .contentShape(.rect)
                    .help(lumenLocalized(String(localized: "Clear Filter", bundle: .module, comment: "Panels tooltip.")))
            }
        }
        .font(metrics.typography.body)
        .padding(.horizontal, metrics.spacing.s3)
        .frame(height: metrics.layout.controlHeight)
        .background(palette[.fieldBackground], in: .capsule)
        .overlay { Capsule(style: .circular).strokeBorder(palette[LumenFieldChrome.focusToken].opacity(isFocused ? 0.8 : 0), lineWidth: metrics.stroke.regular) }
        .lumenTextComposite()
        // AppKit gives a new window's first text field the focus. Hand it back unless asked to keep
        // it: on the first focus change (that initial grant), not after a guessed delay.
        // A click or Tab into the field is never that grant, even when it's the first focus.
        .onChange(of: isFocused) { _, focused in
            if focused, !takesInitialFocus, !handedBackInitialFocus, text.isEmpty,
               !Self.isDeliberateFocus(NSApp.currentEvent.map { ($0.type, $0.window) }, keyWindow: NSApp.keyWindow) {
                isFocused = false
            }
            handedBackInitialFocus = true
        }
    }

    /// Whether the event behind a focus change is the person moving focus: a click or key press in
    /// the key window. AppKit's initial grant comes with no event, or with the one that opened the
    /// window (a menu click, ⌘N), which belongs to another window.
    static func isDeliberateFocus(_ event: (type: NSEvent.EventType, window: NSWindow?)?, keyWindow: NSWindow?) -> Bool {
        guard let event, let window = event.window, window === keyWindow else { return false }
        return [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown].contains(event.type)
    }
}

/// A row of filter chips, one selected: the selection fills with `chip.selectedBackground`, as in
/// a console's level filter.
public struct LumenFilterChips<Value: Hashable>: View {
    @Binding private var selection: Value
    private let options: [Value]
    private let groups: [[Value]]
    private let title: (Value) -> String
    private let count: ((Value) -> Int?)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @State private var hovered: Value?
    @FocusState private var focused: Bool

    public init(selection: Binding<Value>, options: [Value], title: @escaping (Value) -> String) {
        self.init(selection: selection, groups: [options], title: title, count: nil)
    }

    /// Chips in groups split by hairlines, each with an optional count (such as a key bindings scope bar:
    /// All | Menu, Extensions | Customized, Conflicts (2)).
    public init(selection: Binding<Value>, groups: [[Value]], title: @escaping (Value) -> String, count: ((Value) -> Int?)? = nil) {
        _selection = selection
        self.groups = groups
        options = groups.flatMap(\.self)
        self.title = title
        self.count = count
    }

    /// "Conflicts (2)", or the title alone without a count.
    static func label(_ title: String, count: Int?) -> String { count.map { "\(title) (\($0))" } ?? title }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            strip.fixedSize(horizontal: true, vertical: false)
            LumenPopUp(selection: $selection, options: options, title: { Self.label(title($0), count: count?($0)) }).fixedSize()
            ScrollView(.horizontal) { strip }
                .fixedSize(horizontal: false, vertical: true)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .lumenSelectionGroup(options, selection: $selection, focused: $focused)
        .accessibilityElement(children: .contain)
    }

    private var strip: some View {
        HStack(spacing: metrics.spacing.s1) {
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                if index > 0 {
                    LumenInlineDivider()
                        .padding(.horizontal, metrics.spacing.s1)
                }
                chips(group)
            }
        }
    }

    @ViewBuilder private func chips(_ group: [Value]) -> some View {
            ForEach(group, id: \.self) { option in
                let selected = option == selection
                Button { selection = option } label: {
                    Text(Self.label(title(option), count: count?(option)))
                        .font(metrics.typography.body.weight(selected ? .semibold : .medium))   // 13 pt in a 24 pt control; only the selection is strong
                        .lumenBarItem(Self.label(title(option), count: count?(option)), bar: "filter-chips", role: .label)
                        .lineLimit(1)
                        .lumenNeverTruncates(Self.label(title(option), count: count?(option)))
                        .fixedSize()
                        .foregroundStyle(palette[selected ? .chipSelectedForeground : .fgSecondary])
                        .padding(.horizontal, metrics.spacing.s3)
                        .frame(height: metrics.layout.minimumHitTarget)
                        .background(selected ? palette[.chipSelectedBackground] : hovered == option ? palette.hoverFill(metrics) : .clear,
                                    in: .rect(cornerRadius: metrics.radius.sm, style: .continuous))
                        .lumenGroupFocusRing(focused && selected, cornerRadius: metrics.radius.sm)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .onHover { hovered = $0 ? option : (hovered == option ? nil : hovered) }
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
            }
    }
}

/// A small tinted button for panel actions such as Clear: fg.primary on the soft accent fill.
public struct LumenTintedButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { TintedLabel(configuration: configuration) }

    private struct TintedLabel: View {
        let configuration: Configuration
        @Environment(\.lumenPalette) private var palette
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.isEnabled) private var isEnabled
        var body: some View {
            configuration.label
                .font(metrics.typography.body.weight(.semibold))
                .foregroundStyle(palette[.fgPrimary])
                .padding(.horizontal, metrics.spacing.s3)
                .frame(height: metrics.layout.controlHeight)
                .background(palette[configuration.isPressed ? .bgSelected : .accentSubtle],
                            in: .rect(cornerRadius: metrics.radius.sm, style: .continuous))
                .lumenDisabledFade(isEnabled)
        }
    }
}

// MARK: Log console

/// One line in a log console.
public struct LumenLogEntry: Identifiable, Hashable, Sendable {
    public enum Level: String, CaseIterable, Sendable { case log, warning, error }

    public let id: UUID
    public let date: Date
    public let source: String
    public let level: Level
    public let message: String

    public init(id: UUID = UUID(), date: Date, source: String, level: Level = .log, message: String) {
        self.id = id
        self.date = date
        self.source = source
        self.level = level
        self.message = message
    }
}

/// Which levels a log console shows.
public enum LumenLogFilter: String, CaseIterable, Hashable, Sendable {
    case all, errors, warnings, logs

    public var title: String {
        switch self {
        case .all: lumenLocalized(String(localized: "All", bundle: .module, comment: "Log filter scope."))
        case .errors: lumenLocalized(String(localized: "Errors", bundle: .module, comment: "Log filter scope."))
        case .warnings: lumenLocalized(String(localized: "Warnings", bundle: .module, comment: "Log filter scope."))
        case .logs: lumenLocalized(String(localized: "Logs", bundle: .module, comment: "Log filter scope."))
        }
    }

    func admits(_ level: LumenLogEntry.Level) -> Bool {
        switch self {
        case .all: true
        case .errors: level == .error
        case .warnings: level == .warning
        case .logs: level == .log
        }
    }
}

/// A log console: a source menu, a filter field, level chips and Clear above a native table (column
/// resizing, selection, copy) of time, source and message in monospace. Errors and warnings carry their
/// status color.
public struct LumenLogConsole: View {
    private let entries: [LumenLogEntry]
    private let onClear: (() -> Void)?

    @State private var source: String?
    @State private var query = ""
    @State private var selectedLines = Set<LumenLogEntry.ID>()
    @State private var filter: LumenLogFilter
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenCodeFont) private var codeFont

    @Environment(\.lumenEmptyMessage) private var emptyMessage

    public init(_ entries: [LumenLogEntry], filter: LumenLogFilter = .all, onClear: (() -> Void)? = nil) {
        self.entries = entries
        self.onClear = onClear
        _filter = State(initialValue: filter)
    }

    /// Filtered lines and sources, worked out once per change of entries or filter.
    @State private var cache = LumenLogConsoleCache()

    var sources: [String] { cache.sources(for: entries) }

    var shown: [LumenLogEntry] { cache.shown(entries, filter: filter, source: source, query: query) }

    /// The person's code font a point smaller, else the metrics' monospaced caption.
    private var mono: Font { codeFont?.font(sizeDelta: -1) ?? metrics.typography.monoCaption }

    /// What decides whether to follow new lines: the last one, and whether rows may have gone.
    private struct Position: Equatable {
        var last: LumenLogEntry.ID?
        var passes: Int
    }

    /// The selected lines that still show. One that was cleared or filtered away would otherwise
    /// stay selected, unseen, and keep the console from following new lines.
    static func selection(_ selected: Set<LumenLogEntry.ID>, among shown: [LumenLogEntry]) -> Set<LumenLogEntry.ID> {
        var found = Set<LumenLogEntry.ID>()
        for entry in shown.reversed() {
            if found.count == selected.count { break }
            if selected.contains(entry.id) { found.insert(entry.id) }
        }
        return found
    }

    public var body: some View {
        let shown = shown
        VStack(spacing: 0) {
            LumenLogFilterBar(sources: sources, source: $source, query: $query, filter: $filter, onClear: onClear)
                .onChange(of: sources) { _, sources in
                    // A source that's gone (after Clear, say) would leave the menu blank and hide new lines.
                    if let source, !sources.contains(source) { self.source = nil }
                }
            Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
            ScrollViewReader { proxy in
            Table(shown, selection: $selectedLines) {
                TableColumn(lumenLocalized(String(localized: "Time", bundle: .module, comment: "Log table column heading."))) { entry in
                    Text(entry.date, format: LumenLogConsole.timeFormat)
                        .font(mono).foregroundStyle(palette[.fgTertiary])
                }
                .width(min: 96, ideal: 110, max: 130)
                TableColumn(lumenLocalized(String(localized: "Source", bundle: .module, comment: "Log table column heading."))) { entry in
                    Text(entry.source).font(mono).foregroundStyle(palette[.fgSecondary]).lineLimit(1).truncationMode(.middle).help(entry.source)
                }
                .width(min: 70, ideal: 130, max: 170)
                TableColumn(lumenLocalized(String(localized: "Message", bundle: .module, comment: "Log table column heading."))) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.s2) {
                        switch entry.level {
                        case .error: LumenSymbol("xmark.octagon.fill").foregroundStyle(palette[.statusDanger])
                        case .warning: LumenSymbol("exclamationmark.triangle.fill").foregroundStyle(palette[.statusWarning])
                        case .log: EmptyView()
                        }
                        Text(entry.message).font(mono)
                            .foregroundStyle(palette[entry.level == .error ? .statusDanger : .fgPrimary])
                            .textSelection(.enabled)
                    }
                }
            }
            .tableStyle(.inset(alternatesRowBackgrounds: false))
            .scrollContentBackground(.hidden)
            // A filter change that adds or removes thousands of rows builds a fresh table rather than
            // diffing them away (narrowing 100k lines to a few hundred takes SwiftUI's diff
            // over 10 s; building the few hundred takes well under one). Column widths the person
            // dragged return to their defaults then.
            .id(cache.generation)
            .background(palette[.bgCanvas])
            .overlay(alignment: .top) {
                // Over the table, so the console keeps its size: nothing logged, or a filter that hides it all.
                if shown.isEmpty {
                    LumenEmptyState.inline(emptyMessage ?? (entries.isEmpty ? lumenLocalized(String(localized: "Nothing logged yet", bundle: .module, comment: "Panels display text.")) : lumenLocalized(String(localized: "No entries match the filter", bundle: .module, comment: "Panels display text."))),
                                           padding: metrics.spacing.s8)
                }
            }
            // Follows new lines as they arrive, like Console, unless a line is selected to read.
            .onChange(of: Position(last: shown.last?.id, passes: cache.fullPasses)) { old, new in
                // Lines only go in a full pass; appending keeps every one there was.
                let selected = old.passes == new.passes ? selectedLines : Self.selection(selectedLines, among: shown)
                if selected != selectedLines { selectedLines = selected }
                guard selected.isEmpty, old.last != new.last, let last = new.last else { return }
                proxy.scrollTo(last, anchor: .bottom)
            }
            }
        }
    }

    /// 14:36:39.290, 24-hour in every locale (a 12-hour clock without AM/PM would be ambiguous).
    static let timeFormat = Date.VerbatimFormatStyle(
        format: "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits).\(secondFraction: .fractional(3))",
        timeZone: .current, calendar: Calendar(identifier: .gregorian))
}

/// The log console's filtered lines and source list, kept between body evaluations: at
/// 100k entries one filter pass costs hundreds of milliseconds, and the body reads both several
/// times per keystroke and per new line. Holding the entries it last saw means an app's change to
/// its array always copies it, so an unchanged buffer is an exact "nothing changed" test; appended
/// lines (the console's common case) are filtered on their own.
@MainActor final class LumenLogConsoleCache {
    /// Bumped when a filter change adds or removes more rows than SwiftUI's table diffs quickly;
    /// the console gives its table this identity, so such a change builds a fresh table instead.
    private(set) var generation = 0
    static let rebuildThreshold = 1_000
    private var seen: [LumenLogEntry] = []
    private var key: (filter: LumenLogFilter, source: String?, query: String)?
    private var filtered: [LumenLogEntry] = []
    private var sourcesSeen: [LumenLogEntry] = []
    private var sourceSet = Set<String>()
    private var sortedSources: [String] = []
    /// How many full filter passes ran. Between two of them, lines are only ever added.
    private(set) var fullPasses = 0

    static func admits(_ entry: LumenLogEntry, filter: LumenLogFilter, source: String?, query: String) -> Bool {
        filter.admits(entry.level)
            && (source == nil || entry.source == source)
            && (query.isEmpty || entry.message.localizedCaseInsensitiveContains(query) || entry.source.localizedCaseInsensitiveContains(query))
    }


    /// `new` is `old` with lines added at the end (same first and last-old line).
    private static func appended(_ new: [LumenLogEntry], to old: [LumenLogEntry]) -> Bool {
        guard let first = old.first, let last = old.last, new.count > old.count else { return false }
        return new[0].id == first.id && new[old.count - 1].id == last.id
    }

    func shown(_ entries: [LumenLogEntry], filter: LumenLogFilter, source: String?, query: String) -> [LumenLogEntry] {
        let sameKey = key.map { $0.filter == filter && $0.source == source && $0.query == query } ?? false
        if sameKey && lumenSameStorage(entries, seen) { return filtered }
        if sameKey && Self.appended(entries, to: seen) {
            filtered += entries[seen.count...].filter { Self.admits($0, filter: filter, source: source, query: query) }
        } else {
            let before = filtered.count
            filtered = entries.filter { Self.admits($0, filter: filter, source: source, query: query) }
            fullPasses += 1
            if abs(filtered.count - before) > Self.rebuildThreshold { generation += 1 }
        }
        seen = entries
        key = (filter, source, query)
        return filtered
    }

    func sources(for entries: [LumenLogEntry]) -> [String] {
        if lumenSameStorage(entries, sourcesSeen) { return sortedSources }
        let set = Self.appended(entries, to: sourcesSeen)
            ? sourceSet.union(entries[sourcesSeen.count...].map(\.source))
            : Set(entries.map(\.source))
        if set != sourceSet || sourcesSeen.isEmpty { sortedSources = set.sorted() }
        sourceSet = set
        sourcesSeen = entries
        return sortedSources
    }
}

/// The console's filter bar, separate so it can be used over any log view.
public struct LumenLogFilterBar: View {
    private let sources: [String]
    @Binding private var source: String?
    @Binding private var query: String
    @Binding private var filter: LumenLogFilter
    private let onClear: (() -> Void)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(sources: [String], source: Binding<String?>, query: Binding<String>, filter: Binding<LumenLogFilter>,
                onClear: (() -> Void)? = nil) {
        self.sources = sources
        _source = source
        _query = query
        _filter = filter
        self.onClear = onClear
    }

    public var body: some View {
        LumenLogFilterLayout(spacing: metrics.spacing, controlHeight: metrics.layout.controlHeight) {
            ViewThatFits(in: .horizontal) {
                // Lumen's pop-up, as every other pop-up in a Lumen pane.
                LumenPopUp(selection: $source, options: [nil] + sources.map { Optional($0) }, title: { $0 ?? lumenLocalized(String(localized: "All Sources", bundle: .module, comment: "Panels display text.")) })
                    .accessibilityLabel(lumenLocalized(String(localized: "Source", bundle: .module, comment: "Panels control text.")))
                // Truncates instead of reserving the longest source's width.
                LumenLogSourceMenu(sources: sources, selection: $source)
            }
            LumenFilterField(text: $query)
            // A pop-up where the chips don't fit.
            LumenFilterChips(selection: $filter, options: LumenLogFilter.allCases, title: \.title)
                .accessibilityLabel(lumenLocalized(String(localized: "Level", bundle: .module, comment: "Panels control text.")))
            if let onClear {
                HStack(spacing: metrics.spacing.s4) {
                    // An action, not a sixth level: a plain button set apart from the chips by a hairline.
                    LumenInlineDivider()
                    Button(lumenLocalized(String(localized: "Clear", bundle: .module, comment: "Panels control text.")), action: onClear).buttonStyle(.lumenQuiet).lumenFocusRing().fixedSize()
                }
            }
        }
        .padding(.horizontal, metrics.spacing.s4)
        .padding(.vertical, metrics.spacing.s2)
    }
}

/// The filter bar's source, filter field, levels and Clear: one row with level chips, one row with a
/// level pop-up, or a row each. The controls are the same views in all three, so typing in the field
/// carries on while the bar is resized.
private struct LumenLogFilterLayout: Layout {
    let spacing: LumenMetrics.Spacing
    let controlHeight: CGFloat

    private struct Plan {
        var frames: [CGRect] = []
        var size: CGSize = .zero
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        if proposal.width == .infinity { return CGSize(width: .infinity, height: plan(nil, subviews).size.height) }
        return plan(proposal.width, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, plan(bounds.width, subviews).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .init(frame.size))
        }
    }

    private func plan(_ width: CGFloat?, _ subviews: Subviews) -> Plan {
        let source = subviews[0].sizeThatFits(.unspecified)
        let chips = subviews[2].sizeThatFits(.unspecified)
        // Offered less than the chips need, the levels are a pop-up.
        let popUp = subviews[2].sizeThatFits(.init(width: chips.width - 1, height: nil))
        let clear = subviews.count > 3 ? subviews[3].sizeThatFits(.unspecified) : nil

        func row(_ level: CGSize, fieldMinimum: CGFloat, gap: CGFloat) -> Plan? {
            let fieldMinimum = max(fieldMinimum, 5 * controlHeight)
            let trailing = spacing.s4 + level.width + (clear.map { spacing.s4 + $0.width } ?? 0)
            let least = source.width + 2 * spacing.s4 + gap + fieldMinimum + trailing
            let width = width ?? least
            guard least <= width else { return nil }
            let fieldWidth = min(max(260, fieldMinimum), width - (least - fieldMinimum))
            var sizes = [source, subviews[1].sizeThatFits(.init(width: fieldWidth, height: nil)), level] + (clear.map { [$0] } ?? [])
            sizes[1].width = fieldWidth
            let height = sizes.map(\.height).max() ?? 0
            var x = width - trailing - fieldWidth
            var frames = [CGRect(origin: .zero, size: source)]
            for size in sizes.dropFirst() {
                frames.append(CGRect(origin: CGPoint(x: x, y: 0), size: size))
                x += size.width + spacing.s4
            }
            return Plan(frames: frames.map { $0.offsetBy(dx: 0, dy: (height - $0.height) / 2) }, size: CGSize(width: width, height: height))
        }

        return row(chips, fieldMinimum: 120, gap: spacing.s4) ?? row(popUp, fieldMinimum: 100, gap: 0)
            ?? stacked(width ?? 0, level: popUp, clear: clear, subviews)
    }

    private func stacked(_ width: CGFloat, level: CGSize, clear: CGSize?, _ subviews: Subviews) -> Plan {
        var plan = Plan()
        func add(_ size: CGSize, x: CGFloat = 0, y: CGFloat) {
            plan.frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            plan.size = CGSize(width: max(width, plan.size.width, x + size.width), height: max(plan.size.height, y + size.height))
        }
        add(subviews[0].sizeThatFits(.init(width: width, height: nil)), y: 0)
        var field = subviews[1].sizeThatFits(.init(width: width, height: nil))
        field.width = max(width, field.width)
        add(field, y: plan.size.height + spacing.s2)
        let y = plan.size.height + spacing.s2
        let level = subviews[2].sizeThatFits(.init(width: min(width, level.width), height: nil))
        add(level, y: y)
        if let clear {
            let besideLevel = level.width + spacing.s4 + clear.width <= width
            add(clear, x: besideLevel ? level.width + spacing.s4 : 0,
                y: besideLevel ? y + (level.height - clear.height) / 2 : plan.size.height + spacing.s2)
        }
        return plan
    }
}

/// Unlike the full-width option picker, the compact bar measures only its visible source label.
private struct LumenLogSourceMenu: View {
    let sources: [String]
    @Binding var selection: String?
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    var body: some View {
        if rendersOffscreen {
            label
        } else {
            Menu {
                Picker(lumenLocalized(String(localized: "Source", bundle: .module, comment: "Filter log entries by source.")), selection: $selection) {
                    Text(lumenLocalized(String(localized: "All Sources", bundle: .module, comment: "Panels control text."))).tag(String?.none)
                    ForEach(sources, id: \.self) { Text($0).tag(Optional($0)) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                label
            }
            .menuStyle(.button)
            .buttonStyle(.lumenBare)
            .menuIndicator(.hidden)
            .accessibilityLabel(lumenLocalized(String(localized: "Source", bundle: .module, comment: "Panels control text.")))
        }
    }

    private var label: some View {
        HStack(spacing: metrics.spacing.s2) {
            Text(selection ?? lumenLocalized(String(localized: "All Sources", bundle: .module, comment: "Panels display text.")))
                .font(metrics.typography.body)
                .foregroundStyle(palette[.fgPrimary])
                .lineLimit(1).truncationMode(.middle)
                .help(selection ?? lumenLocalized(String(localized: "All Sources", bundle: .module, comment: "Panels display text.")))
                .frame(maxWidth: .infinity, alignment: .leading)
            LumenSymbol("chevron.up.chevron.down")
                .font(.system(size: metrics.layout.disclosureGlyph, weight: .bold))
                .foregroundStyle(palette[.fgTertiary])
                .lumenBesideTitle()
        }
        .padding(.horizontal, metrics.spacing.s4)
        .padding(.vertical, metrics.spacing.s1)
        .frame(minHeight: metrics.layout.controlHeight)
        .lumenChrome(.popUp)
    }
}

// MARK: Sidebar switcher and sections

/// One pane a sidebar switcher selects.
public struct LumenSidebarItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let hue: LumenToken?
    /// Set on the pane's button, for UI tests.
    public var accessibilityIdentifier: String?

    /// - Parameter hue: the selected icon's color; `nil` uses `sidebar.accent`.
    public init(id: String, title: String, systemImage: String, hue: LumenToken? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
    }

    /// - Parameter accessibilityIdentifier: set on the pane's button, for UI tests.
    public init(id: String, title: String, systemImage: String, hue: LumenToken? = nil, accessibilityIdentifier: String?) {
        self.init(id: id, title: title, systemImage: systemImage, hue: hue)
        self.accessibilityIdentifier = accessibilityIdentifier
    }
}

/// How a sidebar switcher draws its panes.
public enum LumenSidebarSwitcherStyle: Sendable {
    /// Glyphs, the current one on a quiet `sidebar.rowSelected` fill in its hue.
    case fill
    /// Each pane's glyph in a colored tile, the current one raised on a card, as the mode switcher
    /// draws modes.
    case tiles
}

/// A row of glyphs at the top or the foot of a sidebar that switches between its panes (files, search,
/// source control…), the current one marked. With `arrangement:` the glyphs reorder by dragging, and with
/// `shortcuts:` ⌘1 to ⌘9 choose a pane, as in Xcode's navigators.
public struct LumenSidebarSwitcher: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @Binding private var selection: String
    private let items: [LumenSidebarItem]
    private let shortcuts: Bool
    private let arrangement: Binding<String>?
    private let style: LumenSidebarSwitcherStyle

    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lumenMenuOwnsShortcuts) private var menuOwnsShortcuts
    @State private var hovered: String?
    @FocusState private var focused: Bool

    /// - Parameters:
    ///   - shortcuts: ⌘1…⌘9 for the visible panes, in order (none when the menu owns them:
    ///     `.lumenMenuOwnsShortcuts()` with `.lumenPaneCommands`).
    ///   - arrangement: the person's order and hidden panes, as `LumenToolLayout.encoded` (store it
    ///     with `@AppStorage`). With it, each pane's context menu moves it left or right, hides it, shows
    ///     all and resets; without it the panes are fixed.
    public init(selection: Binding<String>, items: [LumenSidebarItem], shortcuts: Bool = true, arrangement: Binding<String>? = nil) {
        self.init(selection: selection, items: items, shortcuts: shortcuts, arrangement: arrangement, style: .fill)
    }

    /// - Parameter style: `.tiles` draws each pane in its hue's tile (`item.hue`, else the accent).
    public init(selection: Binding<String>, items: [LumenSidebarItem], shortcuts: Bool = true, arrangement: Binding<String>? = nil,
                style: LumenSidebarSwitcherStyle) {
        _selection = selection
        self.items = items
        self.shortcuts = shortcuts
        self.arrangement = arrangement
        self.style = style
    }

    private var layout: LumenToolLayout {
        LumenToolLayout(encoded: arrangement?.wrappedValue ?? "", all: items.map(\.id))
    }

    private var visibleItems: [LumenSidebarItem] {
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return layout.visible.compactMap { byID[$0] }
    }

    public var body: some View {
        let shown = visibleItems
        HStack(spacing: 0) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                let selected = item.id == selection
                Button { selection = item.id } label: {
                    paneLabel(item, selected: selected)
                        .frame(maxWidth: .infinity, minHeight: metrics.layout.toolbarButton)
                        .lumenGroupFocusRing(focused && selected, cornerRadius: LumenTabChrome.radius(metrics: metrics, base: metrics.radius.sm))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .onHover { hovered = $0 ? item.id : (hovered == item.id ? nil : hovered) }
                .keyboardShortcut(shortcuts && !menuOwnsShortcuts ? LumenShortcuts.pane(index + 1) : nil)
                .help(item.title + (shortcuts && index < 9 ? " (⌘\(index + 1))" : ""))
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
                .lumenAccessibilityIdentifier(item.accessibilityIdentifier)
                .contextMenu { if arrangement != nil { arrangementMenu(for: item) } }

            }
            .reorderable()
        }
        .modifier(LumenReorderBehavior(items: shown, isEnabled: arrangement != nil,
                                      payload: { lumenPaneDragPrefix + $0 }, move: { change in
            update { $0.reorder(change) }
        }, externalDrop: arrangement == nil ? nil : { strings, destination in
            guard let string = strings.first, string.hasPrefix(lumenPaneDragPrefix) else { return }
            let before: String?
            if case .before(let id) = destination?.position { before = id } else { before = nil }
            update { $0.dock(String(string.dropFirst(lumenPaneDragPrefix.count)), before: before) }
        }))
        .lumenSelectionGroup(shown.map(\.id), selection: $selection, focused: $focused)
        .lumenTileBacklight(style == .tiles)
        .lumenBacklightContainer("Sidebar switcher")
        // Tiles: the first plate starts at the sidebar's leading edge, where the hairline and the
        // section tiles below start, so the column has one leading edge.
        .padding(.horizontal, style == .tiles ? 0 : metrics.spacing.s2)
        // Centered in the space above the hairline; tiles leave room under them for their contained
        // backlight, which ends before the hairline.
        .padding(.bottom, metrics.stroke.hairline)
        .frame(height: style == .tiles ? max(metrics.layout.subheaderHeight, metrics.layout.tileTool + metrics.spacing.s4) : metrics.layout.subheaderHeight)
        .overlay(alignment: .bottom) { Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(lumenLocalized(String(localized: "Sidebar panes", bundle: .module, comment: "Panels control text.")))
    }

    @ViewBuilder
    private func paneLabel(_ item: LumenSidebarItem, selected: Bool) -> some View {
        switch style {
        case .fill:
            LumenSymbol(item.systemImage)
                .font(.system(size: metrics.iconSize.regular, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? palette.symbolInk(item.hue ?? .sidebarAccent, on: .sidebarRowSelected)
                                 : palette[hovered == item.id ? .sidebarForeground : .sidebarSecondaryForeground])
                .frame(maxWidth: .infinity, minHeight: metrics.layout.toolbarButton)
                .modifier(LumenTabActivity())
                .background { LumenTabChrome(strip: "sidebar", selected: selected, hovered: hovered == item.id, radius: metrics.radius.sm) }
        case .tiles:
            // Full color whether selected or not: the plate behind marks the selection. Fading or
            // graying unselected tiles would make them read as smaller and disabled.
            LumenIconTile(item.systemImage, hue: item.hue ?? .accent, size: metrics.layout.tileTool)
                .lumenIconRole(.control)
                .frame(maxWidth: .infinity, minHeight: metrics.layout.tileTool + 6)
                .modifier(LumenTabActivity())
                .background { LumenTabChrome(strip: "sidebar", selected: selected, hovered: hovered == item.id, radius: metrics.radius.sm) }
        }
    }

    @ViewBuilder
    private func arrangementMenu(for item: LumenSidebarItem) -> some View {
        let layout = layout
        let left = layoutDirection == .rightToLeft ? 1 : -1
        Button(lumenLocalized(String(localized: "Move Left", bundle: .module, comment: "Panels control text."))) { update { $0.move(item.id, by: left) } }.disabled(!layout.canMove(item.id, by: left))
        Button(lumenLocalized(String(localized: "Move Right", bundle: .module, comment: "Panels control text."))) { update { $0.move(item.id, by: -left) } }.disabled(!layout.canMove(item.id, by: -left))
        Divider()
        // The pane on screen and the last visible pane can't be hidden.
        Button(lumenLocalized(String(localized: "Hide %@", defaultValue: "Hide \(item.title)", bundle: .module, comment: "Panels control text."))) { update { _ = $0.hide(item.id) } }
            .disabled(item.id == selection || layout.visible.count <= 1)
        Button(lumenLocalized(String(localized: "Show All", bundle: .module, comment: "Panels control text."))) { update { $0.showAll() } }.disabled(layout.hidden.isEmpty)
        Button(lumenLocalized(String(localized: "Reset Order", bundle: .module, comment: "Panels control text."))) { update { $0.reset() } }.disabled(layout.isDefault)
    }

    private func update(_ change: (inout LumenToolLayout) -> Void) {
        var next = layout
        change(&next)
        LumenMotion.perform(.toolLayout, metrics: metrics.motion, reduceMotion: reduceMotion) {
            arrangement?.wrappedValue = next.encoded
        }
    }
}

/// The person's arrangement of a row of tools or panes: their order and which are hidden. It stores as
/// one string (`"symbols,-search,files"`: hidden ones marked `-`, empty for the default), which an app
/// keeps in `@AppStorage`. Tools added later appear at the end; unknown ones are dropped; at least one
/// tool stays visible.
public struct LumenToolLayout: Hashable, Sendable {
    public private(set) var order: [String]
    public private(set) var hidden: Set<String>
    private let defaultOrder: [String]

    public init(all: [String]) {
        order = all
        hidden = []
        defaultOrder = all
    }

    public init(encoded: String, all: [String]) {
        self.init(all: all)
        var seen = Set<String>()
        var parsedOrder: [String] = []
        var parsedHidden = Set<String>()
        for entry in encoded.split(separator: ",") {
            let isHidden = entry.hasPrefix("-")
            let id = String(isHidden ? entry.dropFirst() : entry[...])
            guard all.contains(id), seen.insert(id).inserted else { continue }
            parsedOrder.append(id)
            if isHidden { parsedHidden.insert(id) }
        }
        order = parsedOrder + all.filter { !seen.contains($0) }
        hidden = parsedHidden
        if visible.isEmpty { hidden.removeAll() }
    }

    public var visible: [String] { order.filter { !hidden.contains($0) } }
    public var isDefault: Bool { order == defaultOrder && hidden.isEmpty }

    /// The stored form; empty for the default arrangement.
    public var encoded: String {
        isDefault ? "" : order.map { hidden.contains($0) ? "-" + $0 : $0 }.joined(separator: ",")
    }

    /// Whether `id` can move `offset` places among the visible tools.
    public func canMove(_ id: String, by offset: Int) -> Bool {
        guard let index = visible.firstIndex(of: id) else { return false }
        return visible.indices.contains(index + offset)
    }

    /// Moves `id` past the visible tool `offset` places away; hidden tools keep their relative place.
    public mutating func move(_ id: String, by offset: Int) {
        guard offset != 0, canMove(id, by: offset), let from = visible.firstIndex(of: id) else { return }
        let neighbor = visible[from + offset]
        order.removeAll { $0 == id }
        guard let anchor = order.firstIndex(of: neighbor) else { return }
        order.insert(id, at: offset > 0 ? anchor + 1 : anchor)
    }

    /// Hides `id`, refusing to hide the last visible tool. Returns whether it was hidden.
    @discardableResult
    public mutating func hide(_ id: String) -> Bool {
        guard !hidden.contains(id), visible.count > 1 else { return false }
        hidden.insert(id)
        return true
    }

    public mutating func showAll() { hidden.removeAll() }

    /// Shows `id` where it was.
    public mutating func show(_ id: String) { hidden.remove(id) }

    /// Shows `id` and moves it before the visible tool `before` (to the end for `nil`): a pane dropped
    /// on the dock.
    public mutating func dock(_ id: String, before: String?) {
        guard order.contains(id), id != before else { return }
        hidden.remove(id)
        order.removeAll { $0 == id }
        if let before, let anchor = order.firstIndex(of: before) {
            order.insert(id, at: anchor)
        } else {
            order.append(id)
        }
    }

    /// Reorders the displayed collection without changing which panes are docked.
    mutating func reorder(_ change: LumenReorderMove) {
        var iterator = change.result.makeIterator()
        let movedCollection = Set(change.result)
        order = order.map { movedCollection.contains($0) ? (iterator.next() ?? $0) : $0 }
    }

    public mutating func reset() {
        order = defaultOrder
        hidden.removeAll()
    }
}

/// A sidebar section with a count (such as Documents or Images): its glyph in a tile, its title and
/// count, then its rows, or, while the count is zero, one quiet line saying what will appear there,
/// not a "No items" placeholder row.
public struct LumenSidebarCountSection<Content: View>: View {
    private let title: String
    private let systemImage: String
    private let hue: LumenToken
    private let count: Int
    private let emptyMessage: String
    private let content: Content

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ title: String, systemImage: String, hue: LumenToken, count: Int, emptyMessage: String,
                @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
        self.count = count
        self.emptyMessage = emptyMessage
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s2) {
            HStack(spacing: metrics.spacing.s3) {
                LumenIconTile(systemImage, hue: hue, size: metrics.layout.tileSection)
                    .lumenIconRole(.section)
                Text(title).font(metrics.typography.headline).foregroundStyle(palette[.sidebarForeground])
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .lumenNeverTruncates(title)
                Spacer(minLength: metrics.spacing.s2)
                LumenCount(count)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if count == 0 {
                // The inline empty state, leading at the title's inset; the section's own spacing pads it,
                // less the 2 pt a callout line adds over a caption line, so the section keeps its height.
                LumenEmptyState.inline(emptyMessage, leading: true, padding: 0)
                    .padding(.leading, metrics.layout.tileSection + metrics.spacing.s3)
                    .padding(.top, -metrics.spacing.s1)
            } else {
                content
            }
        }
        .padding(.vertical, metrics.spacing.s2)
    }
}

/// A sidebar section: a bold title with optional accessory buttons over a hairline, then its content
/// (rows, or an empty state).
public struct LumenSidebarSection<Accessory: View, Content: View>: View {
    private let title: String
    private let accessory: Accessory
    private let content: Content

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ title: String, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.title = title
        self.accessory = accessory()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: metrics.spacing.s2) {
                    heading.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    headerAccessory
                }
                VStack(alignment: .leading, spacing: metrics.spacing.s2) {
                    heading.fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        headerAccessory
                        ScrollView(.horizontal) { headerAccessory }
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, metrics.spacing.s2)
            }
            .padding(.horizontal, metrics.spacing.s4)
            .frame(minHeight: metrics.layout.subheaderHeight)
            .overlay(alignment: .bottom) {
                // Full width, as the switcher's hairline above it (§8: bands run the pane's full width).
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
            }
            content.frame(maxWidth: .infinity)
        }
    }

    private var heading: some View {
        Text(title)
            .font(metrics.typography.sectionLabel)
            .tracking(metrics.typography.sectionLabelTracking)
            .textCase(.uppercase)
            .foregroundStyle(palette[.sidebarSecondaryForeground])
            .accessibilityAddTraits(.isHeader)
    }

    private var headerAccessory: some View {
        // Preserve the host's native button treatment in both header arrangements.
        accessory.buttonStyle(.borderless).labelStyle(.iconOnly)
            .foregroundStyle(palette[.sidebarSecondaryForeground])
    }
}

/// A button in a sidebar section's header, for `LumenSidebarSection(_:actions:content:)`.
public struct LumenSidebarAction: Identifiable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let perform: () -> Void

    public init(_ title: String, systemImage: String, perform: @escaping () -> Void) {
        self.init(id: title, title, systemImage: systemImage, perform: perform)
    }

    /// A button with an identifier of its own, which stays the same when the title is renamed or translated.
    public init(id: String, _ title: String, systemImage: String, perform: @escaping () -> Void) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.perform = perform
    }
}

/// The header buttons Lumen draws for `actions:`: 24 pt targets with focus rings and help tags.
public struct LumenSidebarActions: View {
    let actions: [LumenSidebarAction]
    public var body: some View {
        HStack(spacing: 0) {
            ForEach(distinct: actions) { action in
                // LumenSymbol, so glyph names (lumen.…) draw as well as SF Symbols.
                Button(action: action.perform) { LumenSymbol(action.systemImage) }
                    .buttonStyle(.lumenPlain)
                    .lumenIconOnlyControl(action.title)
                    .accessibilityLabel(action.title)
                    .lumenFocusRing()
                    .help(action.title)
            }
        }
    }
}

public extension LumenSidebarSection where Accessory == LumenSidebarActions {
    /// A section whose header buttons Lumen draws: full-size targets, focus rings and help tags.
    init(_ title: String, actions: [LumenSidebarAction], @ViewBuilder content: () -> Content) {
        self.init(title, accessory: { LumenSidebarActions(actions: actions) }, content: content)
    }
}

public extension LumenSidebarSection where Accessory == EmptyView {
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(title, accessory: { EmptyView() }, content: content)
    }
}

// MARK: Document tabs

/// One open document.
public struct LumenDocumentTab: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let hue: LumenToken
    /// A preview tab, replaced by the next file you open: shown in italics.
    public let isPreview: Bool
    /// Unsaved changes: a dot where the close button appears on hover.
    public let isEdited: Bool
    /// Pinned: kept at the front with a pin before its icon, and spared by Close Others and Close All.
    public var isPinned: Bool = false
    /// Subtly tints the selected rounded plate for a distinct kind of tab (a terminal in teal).
    /// `nil` keeps the neutral selected fill.
    public var accent: LumenToken?
    /// The file's path, for Copy Path in the tab's menu.
    public var path: String?

    public init(id: String, title: String, systemImage: String, hue: LumenToken = .fgSecondary, isPreview: Bool = false, isEdited: Bool = false) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
        self.isPreview = isPreview
        self.isEdited = isEdited
    }

    public init(id: String, title: String, systemImage: String, hue: LumenToken = .fgSecondary, isPreview: Bool = false, isEdited: Bool = false,
                isPinned: Bool, accent: LumenToken? = nil, path: String? = nil) {
        self.init(id: id, title: title, systemImage: systemImage, hue: hue, isPreview: isPreview, isEdited: isEdited)
        self.isPinned = isPinned
        self.accent = accent
        self.path = path
    }
}

/// What a document tab's context menu and drag-and-drop can do. Each action left `nil` is left out
/// of the menu.
public struct LumenTabActions {
    public var closeOthers: ((LumenDocumentTab) -> Void)?
    public var closeAll: (() -> Void)?
    public var togglePin: ((LumenDocumentTab) -> Void)?
    /// Opens a copy of the tab in a new split at that edge.
    public var duplicateInSplit: ((LumenDocumentTab, LumenSplitEdge) -> Void)?
    /// A tab (by id) was dropped on this bar, to go before the tab at that index (the end for `count`).
    public var dropTab: ((String, Int) -> Void)?
    /// `dropTab` with the pane the tab was dragged from, when its bar named one
    /// (`lumenTabDragPane`); used instead of `dropTab` when set.
    var moveTab: ((String, String?, Int) -> Void)?

    public init(closeOthers: ((LumenDocumentTab) -> Void)? = nil, closeAll: (() -> Void)? = nil,
                togglePin: ((LumenDocumentTab) -> Void)? = nil, duplicateInSplit: ((LumenDocumentTab, LumenSplitEdge) -> Void)? = nil,
                dropTab: ((String, Int) -> Void)? = nil) {
        self.closeOthers = closeOthers
        self.closeAll = closeAll
        self.togglePin = togglePin
        self.duplicateInSplit = duplicateInSplit
        self.dropTab = dropTab
    }
}

/// Where a new split opens beside the current pane.
public enum LumenSplitEdge: Sendable, Hashable, CaseIterable {
    case leading, trailing

    var title: String { self == .leading ? lumenLocalized(String(localized: "Duplicate Tab in Split On Left", bundle: .module, comment: "Panels display text.")) : lumenLocalized(String(localized: "Duplicate Tab in Split On Right", bundle: .module, comment: "Panels display text.")) }
}

extension EnvironmentValues {
    /// Whether the pane holding this tab bar has focus: unfocused panes' active tabs go quiet.
    @Entry var lumenPaneIsFocused = true
    /// The split-editor pane holding this tab bar: its dragged tabs carry it, so a drop takes the tab
    /// from that pane even when the same tab is open in another.
    @Entry var lumenTabDragPane: String?
}

/// Dragged tabs carry their id with this prefix, so other text drops are ignored.
let lumenTabDragPrefix = "lumen.tab:"
/// Separates a dragged tab's id from the pane it came from.
private let lumenTabDragPaneSeparator: Character = "\u{1F}"

/// A dragged tab's payload: the prefix, its id and, from a split-editor pane, that pane.
func lumenTabDragPayload(_ tabID: String, pane: String?) -> String {
    lumenTabDragPrefix + tabID + (pane.map { String(lumenTabDragPaneSeparator) + $0 } ?? "")
}

/// The tab id and source pane in a dropped payload; `nil` for anything that isn't a dragged tab.
func lumenTabDragContents(_ payload: String) -> (tabID: String, pane: String?)? {
    guard payload.hasPrefix(lumenTabDragPrefix) else { return nil }
    let body = payload.dropFirst(lumenTabDragPrefix.count)
    guard let separator = body.lastIndex(of: lumenTabDragPaneSeparator) else { return (String(body), nil) }
    return (String(body[..<separator]), String(body[body.index(after: separator)...]))
}

/// Dragged sidebar panes carry their id with this prefix.
let lumenPaneDragPrefix = "lumen.pane:"

/// A tab's drag source and context menu, left off where they can't render (golden images).
private struct TabInteractions<Menu: View>: ViewModifier {
    let tab: LumenDocumentTab
    let menu: Menu
    let enabled: Bool
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenTabDragPane) private var dragPane

    func body(content: Content) -> some View {
        if enabled {
            content
                .contextMenu { menu }
        } else {
            content
        }
    }
}

/// A document tab bar with a rounded selected plate and leading close/edited slot.
/// Each tab shows its file type in color; an explicit accent subtly tints its selected plate.
public struct LumenDocumentTabBar: View {
    private let tabs: [LumenDocumentTab]
    @Binding private var selection: String?
    private let onClose: ((LumenDocumentTab) -> Void)?
    private let actions: LumenTabActions

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Kept as state: a request made before the window has settled is not lost, as one to a scroll reader is.
    @State private var scrollPosition = ScrollPosition(idType: String.self)
    @FocusState private var focused: Bool
    @Environment(\.lumenTabDragPane) private var dragPane
    @Environment(\.lumenDocumentTabPlacement) private var placement

    nonisolated private static var scrollSpace: String { "lumen.documentTabs" }

    public init(_ tabs: [LumenDocumentTab], selection: Binding<String?>, onClose: ((LumenDocumentTab) -> Void)? = nil) {
        self.init(tabs, selection: selection, onClose: onClose, actions: LumenTabActions())
    }

    /// - Parameter actions: the tab menu's actions and where dropped tabs go. Pinned tabs always
    ///   come first.
    public init(_ tabs: [LumenDocumentTab], selection: Binding<String?>, onClose: ((LumenDocumentTab) -> Void)? = nil,
                actions: LumenTabActions) {
        self.tabs = tabs.filter(\.isPinned) + tabs.filter { !$0.isPinned }
        _selection = selection
        self.onClose = onClose
        self.actions = actions
    }

    public var body: some View {
        // Shrink equally to the scaled minimum, then keep every tab in a continuous strip.
        ViewThatFits(in: .horizontal) {
            LumenDocumentTabLayout(pinnedCount: tabs.prefix(while: \.isPinned).count,
                                   minimumWidth: minimumTabWidth, pinWidth: pinWidth, placement: placement) {
                tabViews
            }
            .modifier(reorderBehavior)
            HStack(spacing: 0) {
                GeometryReader { geometry in
                    if rendersOffscreen {
                        // Use the same content widths and selected scroll position as the live strip.
                        // All tabs are placed contiguously, including the clipped edge neighbours.
                        let maskPlacement = LumenDocumentTabPlacement()
                        LumenTabWindowLayout(selectedIndex: tabs.firstIndex { $0.id == selection } ?? 0,
                                             pinnedCount: tabs.prefix(while: \.isPinned).count,
                                             minimumWidth: min(minimumTabWidth, geometry.size.width), pinWidth: pinRoom(in: geometry.size.width), placement: placement,
                                             maskPlacement: maskPlacement) {
                            tabViews
                            LumenTabScrollEdge(leading: true).hidden()
                            LumenTabScrollEdge(leading: false).hidden()
                        }
                            .mask { LumenTabRecordedMask(placement: maskPlacement) }
                            .clipped()
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LumenDocumentTabLayout(pinnedCount: tabs.prefix(while: \.isPinned).count,
                                                   minimumWidth: min(minimumTabWidth, geometry.size.width), pinWidth: pinRoom(in: geometry.size.width)) {
                                tabViews
                            }
                            .scrollTargetLayout()
                            .modifier(reorderBehavior)
                            .frame(minWidth: geometry.size.width)
                        }
                        .scrollPosition($scrollPosition, anchor: .center)
                        .modifier(LumenTabScrollEdgeMask())
                        .coordinateSpace(.named(Self.scrollSpace))
                        .onAppear { revealSelection() }
                        .onScrollGeometryChange(for: [CGFloat].self) { [$0.containerSize.width, $0.contentSize.width] } action: { _, _ in
                            revealSelection()
                        }
                        .onChange(of: tabs.map(\.id)) { _, _ in revealSelection() }
                        .onChange(of: selection) { _, _ in
                            LumenMotion.perform(.scroll, metrics: metrics.motion, reduceMotion: reduceMotion) { revealSelection() }
                        }
                    }
                }
                LumenMenuButton(help: lumenLocalized(String(localized: "Open Documents", bundle: .module, comment: "Panels display text."))) {
                    ForEach(tabs) { tab in
                        Button(tab.title) { selection = tab.id }
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(metrics.typography.callout)
                        .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.controlHeight)
                }
                .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.controlHeight)
                .lumenIconOnlyControl(lumenLocalized(String(localized: "Open Documents", bundle: .module, comment: "Panels control text.")))
                .help(lumenLocalized(String(localized: "Open Documents", bundle: .module, comment: "Panels tooltip.")))
            }
        }
        .lumenSelectionGroup(tabs.map { Optional($0.id) }, selection: $selection, focused: $focused)
        // Window › Select Previous/Next Tab (⇧⌘[ ⇧⌘]) through LumenViewCommands; these wrap.
        .focusedSceneValue(\.lumenTabs, LumenTabNavigation(
            previous: { selection = LumenSelectionStep.next(tabs.map(\.id), from: selection, by: -1, wraps: true) },
            next: { selection = LumenSelectionStep.next(tabs.map(\.id), from: selection, by: 1, wraps: true) }))
        .padding(.horizontal, metrics.spacing.s4)
        .frame(height: metrics.layout.tabHeight)
        .background(palette[.bgWindow])
        .overlay(alignment: .bottom) { Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline) }

        .accessibilityElement(children: .contain)
        .accessibilityLabel(lumenLocalized(String(localized: "Open documents", bundle: .module, comment: "Panels control text.")))
    }
}

final class LumenDocumentTabPlacement: Sendable {
    typealias Measurement = (frames: [CGRect], width: CGFloat, overflow: Bool)
    private let storage = LumenLock<Measurement?>(nil)
    var measurement: Measurement? { storage.withLock { $0 } }
    func record(_ frames: [CGRect], _ width: CGFloat, _ overflow: Bool) {
        storage.withLock { $0 = (frames, width, overflow) }
    }
}

extension EnvironmentValues {
    /// Internal geometry measurement for offscreen regression fixtures; does not update view state.
    @Entry var lumenDocumentTabPlacement: LumenDocumentTabPlacement? = nil
}

/// Equal-width document tabs with a scaled minimum, independent of title length.
/// The ideal (minimum) width tells ViewThatFits when scrolling becomes necessary.
struct LumenDocumentTabLayout: Layout {
    let pinnedCount: Int
    let minimumWidth: CGFloat
    /// The room of a pinned tab's pin, on top of `minimumWidth`, so its title gets as much as any other.
    var pinWidth: CGFloat = 0
    var placement: LumenDocumentTabPlacement? = nil

    static func widths(intrinsic: [CGFloat], pinnedCount: Int, available: CGFloat?, minimum: CGFloat, pin: CGFloat = 0) -> [CGFloat] {
        let pins = min(max(pinnedCount, 0), intrinsic.count)
        let normalCount = intrinsic.count - pins
        let pinnedWidths = intrinsic.prefix(pins).map { min($0, minimum + pin) }
        let pinnedWidth = pinnedWidths.reduce(0, +)
        let offered = available.flatMap { $0.isFinite ? max(0, $0) : nil } ?? 0
        guard normalCount > 0 else {
            // Even an all-pinned strip uses its full offered width.
            let extra = intrinsic.isEmpty ? 0 : max(0, offered - pinnedWidth) / CGFloat(pins)
            return pinnedWidths.map { $0 + extra }
        }
        let normalWidth = max(minimum, (offered - pinnedWidth) / CGFloat(normalCount))
        return pinnedWidths + Array(repeating: normalWidth, count: normalCount)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let widths = Self.widths(intrinsic: sizes.map(\.width), pinnedCount: pinnedCount,
                                 available: proposal.width, minimum: minimumWidth, pin: pinWidth)
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 0
        return CGSize(width: max(widths.reduce(0, +), offered), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = Self.widths(intrinsic: subviews.map { $0.sizeThatFits(.unspecified).width },
                                 pinnedCount: pinnedCount, available: bounds.width, minimum: minimumWidth, pin: pinWidth)
        placement?.record(LumenTabWindowLayout.frames(widths: widths, selected: 0, available: bounds.width), bounds.width, false)
        var x = bounds.minX
        for index in subviews.indices {
            subviews[index].place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                                 proposal: ProposedViewSize(width: widths[index], height: bounds.height))
            x += widths[index]
        }
    }
}

/// A deterministic scroll viewport for cached drawing. Nothing is removed or parked off-strip.
/// The overflow menu remains available in this rendering path as well as the live scroll view.
struct LumenTabWindowLayout: Layout {
    let selectedIndex: Int
    let pinnedCount: Int
    let minimumWidth: CGFloat
    /// The room of a pinned tab's pin, on top of `minimumWidth`, so its title gets as much as any other.
    var pinWidth: CGFloat = 0
    var placement: LumenDocumentTabPlacement? = nil
    var maskPlacement: LumenDocumentTabPlacement? = nil

    static func frames(widths: [CGFloat], selected: Int, available: CGFloat) -> [CGRect] {
        guard !widths.isEmpty else { return [] }
        let selected = min(max(selected, 0), widths.count - 1)
        let total = widths.reduce(0, +)
        let center = widths.prefix(selected).reduce(0, +) + widths[selected] / 2
        let offset = min(max(0, center - available / 2), max(0, total - available))
        var x = -offset
        return widths.map { width in
            defer { x += width }
            return CGRect(x: x, y: 0, width: width, height: 1)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? subviews.dropLast(2).map { $0.sizeThatFits(.unspecified).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count >= 2 else { return }
        let tabs = subviews.dropLast(2)
        let widths = LumenDocumentTabLayout.widths(intrinsic: tabs.map { $0.sizeThatFits(.unspecified).width },
            pinnedCount: pinnedCount, available: bounds.width, minimum: minimumWidth, pin: pinWidth)
        let frames = Self.frames(widths: widths, selected: selectedIndex, available: bounds.width)
        placement?.record(frames, bounds.width, true)
        maskPlacement?.record(frames, bounds.width, true)
        let hidden = LumenTabHiddenEdges(contentMinX: frames.first?.minX ?? 0,
                                        contentMaxX: frames.last?.maxX ?? 0, viewport: bounds.width)
        let fadeWidth = min(LumenTabScrollEdge.width, bounds.width / 2)
        subviews[subviews.count - 2].place(at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: hidden.leading ? fadeWidth : 0, height: bounds.height))
        subviews[subviews.count - 1].place(at: CGPoint(x: bounds.maxX, y: bounds.minY), anchor: .topTrailing,
            proposal: ProposedViewSize(width: hidden.trailing ? fadeWidth : 0, height: bounds.height))
        for index in tabs.indices {
            subviews[index].place(at: CGPoint(x: bounds.minX + frames[index].minX, y: bounds.minY), anchor: .topLeading,
                                 proposal: ProposedViewSize(width: frames[index].width, height: bounds.height))
        }
    }
}

extension LumenDocumentTabBar {
    private func revealSelection() {
        if let selection { scrollPosition.scrollTo(id: selection, anchor: .center) }
    }

    private var minimumTabWidth: CGFloat { Self.minimumTabWidth(metrics) }
    private var pinWidth: CGFloat { metrics.iconSize.micro + 3 * metrics.spacing.s2 }
    /// A pinned tab is never wider than the strip, which would cut its title.
    private func pinRoom(in width: CGFloat) -> CGFloat { max(0, min(pinWidth, width - minimumTabWidth)) }

    /// The scaled width below which a tab's title would truncate in the equal-width strip.
    static func minimumTabWidth(_ metrics: LumenMetrics) -> CGFloat {
        metrics.layout.controlHeight * 6 + 2 * metrics.stroke.hairline
    }

    private var tabViews: some View {
        ForEach(tabs) { tab in
            DocumentTabView(tab: tab, isSelected: tab.id == selection, isFocused: focused, onSelect: { selection = tab.id },
                            onClose: onClose.map { close in { close(tab) } }, actions: actions)

        }
        .reorderable()
    }

    private var reorderBehavior: LumenReorderBehavior<LumenDocumentTab> {
        LumenReorderBehavior(items: tabs, isEnabled: actions.dropTab != nil || actions.moveTab != nil,
                             payload: { lumenTabDragPayload($0, pane: dragPane) }, move: { change in
            Self.apply(change, actions: actions, pane: dragPane)
        }, externalDrop: actions.dropTab == nil && actions.moveTab == nil ? nil : { strings, destination in
            let index: Int
            if case .before(let id) = destination?.position { index = tabs.firstIndex { $0.id == id } ?? tabs.count }
            else { index = tabs.count }
            _ = drop(strings, at: index)
        })
    }

    static func apply(_ change: LumenReorderMove, actions: LumenTabActions, pane: String?) {
        for step in change.steps {
            if let move = actions.moveTab { move(step.id, pane, step.offset) }
            else { actions.dropTab?(step.id, step.offset) }
        }
    }

    private func drop(_ items: [String], at index: Int) -> Bool {
        guard let item = items.first, let dragged = lumenTabDragContents(item) else { return false }
        if let moveTab = actions.moveTab {
            moveTab(dragged.tabID, dragged.pane, index)
        } else if let dropTab = actions.dropTab {
            dropTab(dragged.tabID, index)
        } else {
            return false
        }
        return true
    }
}

/// The close slot and icon keep their ideal sizes; the title receives every remaining point.
/// There is no trailing balance slot, and only the pill applies its inner padding.
struct LumenDocumentTabContentLayout: Layout {
    let spacing: CGFloat
    let tabID: String
    var measurements: LumenDocumentTabTitles? = nil

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(width: proposal.width ?? sizes.reduce(0) { $0 + $1.width } + 2 * spacing,
                      height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        let slot = subviews[0].sizeThatFits(.unspecified)
        let icon = subviews[1].sizeThatFits(.unspecified)
        let titleX = slot.width + icon.width + 2 * spacing
        let available = max(0, bounds.width - titleX)
        let titleProposal = ProposedViewSize(width: available, height: bounds.height)
        let ideal = subviews[2].sizeThatFits(.unspecified)
        let rendered = subviews[2].sizeThatFits(titleProposal)
        measurements?.record(tabID, .init(contentWidth: bounds.width, leadingWidth: titleX,
                                      available: available, ideal: ideal.width, rendered: rendered.width))
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(slot))
        subviews[1].place(at: CGPoint(x: bounds.minX + slot.width + spacing, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(icon))
        subviews[2].place(at: CGPoint(x: bounds.minX + titleX, y: bounds.midY), anchor: .leading,
                          proposal: titleProposal)
    }
}

final class LumenDocumentTabTitles: Sendable {
    struct Measurement: Sendable {
        let contentWidth: CGFloat
        let leadingWidth: CGFloat
        let available: CGFloat
        let ideal: CGFloat
        let rendered: CGFloat
    }
    private let truncationStorage = LumenLock<[String: Bool]>([:])
    var truncations: [String: Bool] { truncationStorage.withLock { $0 } }
    func recordTruncation(_ id: String, _ truncated: Bool) { truncationStorage.withLock { $0[id] = truncated } }
    private let storage = LumenLock<[String: Measurement]>([:])
    var values: [String: Measurement] { storage.withLock { $0 } }
    func record(_ id: String, _ measurement: Measurement) { storage.withLock { $0[id] = measurement } }
}

extension EnvironmentValues {
    @Entry var lumenDocumentTabTitles: LumenDocumentTabTitles? = nil
}

private struct DocumentTabView: View {
    let tab: LumenDocumentTab
    let isSelected: Bool
    let isFocused: Bool
    let onSelect: () -> Void
    let onClose: (() -> Void)?
    var actions = LumenTabActions()

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenPaneIsFocused) private var paneIsFocused
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.lumenForcedHover) private var forcedHover
    @Environment(\.lumenTabHoveredID) private var hoveredID
    @State private var isHovered = false
    @State private var closeIsHovered = false
    @Environment(\.lumenDocumentTabTitles) private var titleMeasurements

    private var hovered: Bool { isHovered || forcedHover || hoveredID == tab.id }

    var body: some View {
        LumenDocumentTabContentLayout(spacing: metrics.spacing.s2, tabID: tab.id, measurements: titleMeasurements) {
            ZStack {
                if let onClose, hovered {
                    Button(lumenLocalized(String(localized: "Close %@", defaultValue: "Close \(tab.title)", bundle: .module, comment: "Panels control text.")), systemImage: "xmark", action: onClose)
                        .labelStyle(.iconOnly)
                        .lumenIconOnlyControl(lumenLocalized(String(localized: "Close Tab", bundle: .module, comment: "Panels control text.")))
                        .buttonStyle(.plain)
                        .font(.system(size: metrics.iconSize.micro, weight: .bold))
                        .foregroundStyle(palette[.fgSecondary])
                        .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.minimumHitTarget)
                        .background(palette.hoverFill(metrics).opacity(closeIsHovered ? 1 : 0), in: Circle())
                        .contentShape(Circle())
                        .onHover { closeIsHovered = $0 }
                        .focusable(false)
                        .help(lumenLocalized(String(localized: "Close Tab", bundle: .module, comment: "Panels tooltip.")))
                } else if tab.isEdited {
                    Circle().fill(palette[.fgSecondary]).frame(width: metrics.layout.statusDot, height: metrics.layout.statusDot).accessibilityLabel(lumenLocalized(String(localized: "Edited", bundle: .module, comment: "Panels control text.")))
                }
            }
            .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.minimumHitTarget)
            HStack(spacing: metrics.spacing.s2) {
                if tab.isPinned {
                    LumenSymbol("pin.fill").font(.system(size: metrics.iconSize.micro)).foregroundStyle(palette[.fgTertiary]).accessibilityHidden(true)
                }
                LumenSymbol(tab.systemImage).foregroundStyle(palette.symbolInk(tab.hue, on: .bgInset))
            }
            .fixedSize()
            Text(tab.title)
                .italic(tab.isPreview)
                .foregroundStyle(palette[isSelected && paneIsFocused ? .fgPrimary : .fgSecondary])
                .lineLimit(1)
                .truncationMode(.middle)
                .help(tab.title)
                .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                    let _ = layouts.first.map { titleMeasurements?.recordTruncation(tab.id, $0.layout.isTruncated) }
                    Color.clear
                }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(metrics.typography.callout)
        .modifier(LumenTabActivity())
        .padding(.horizontal, metrics.spacing.s2)
        // A pinned tab is as wide as its title, which needs more room before the round end.
        .padding(.trailing, tab.isPinned ? metrics.spacing.s2 : 0)
        .frame(maxWidth: .infinity, minHeight: metrics.layout.controlHeight)
        .background {
            LumenTabChrome(strip: "document", selected: isSelected, hovered: hovered,
                           focused: paneIsFocused, accent: tab.accent)
        }
        .lumenGroupFocusRing(isFocused && isSelected, cornerRadius: LumenTabChrome.radius(metrics: metrics))
        .contentShape(LumenTabChrome.shape(radius: LumenTabChrome.radius(metrics: metrics)))
        .onTapGesture(perform: onSelect)
        .onHover { isHovered = $0 }
        .modifier(TabInteractions(tab: tab, menu: menu, enabled: !rendersOffscreen))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tabSpokenTitle)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction(.default, onSelect)
        .padding(.horizontal, metrics.stroke.hairline)
        .padding(.vertical, max(metrics.spacing.s1, (metrics.layout.tabHeight - metrics.layout.controlHeight) / 2))
    }
    private var tabSpokenTitle: String {
        switch (tab.isPinned, tab.isEdited) {
        case (true, true): lumenLocalized(String(localized: "%@, pinned, edited", defaultValue: "\(tab.title), pinned, edited", bundle: .module, comment: "Tab title followed by pinned and edited states."))
        case (true, false): lumenLocalized(String(localized: "%@, pinned", defaultValue: "\(tab.title), pinned", bundle: .module, comment: "Tab title followed by pinned state."))
        case (false, true): lumenLocalized(String(localized: "%@, edited", defaultValue: "\(tab.title), edited", bundle: .module, comment: "Tab title followed by edited state."))
        case (false, false): tab.title
        }
    }

    @ViewBuilder private var menu: some View {
        if let onClose { Button(lumenLocalized(String(localized: "Close Tab", bundle: .module, comment: "Panels control text.")), action: onClose) }
        if let closeOthers = actions.closeOthers { Button(lumenLocalized(String(localized: "Close Other Tabs", bundle: .module, comment: "Panels control text."))) { closeOthers(tab) } }
        if let closeAll = actions.closeAll { Button(lumenLocalized(String(localized: "Close All Tabs", bundle: .module, comment: "Panels control text.")), action: closeAll) }
        if let togglePin = actions.togglePin {
            Divider()
            Button(tab.isPinned ? lumenLocalized(String(localized: "Unpin Tab", bundle: .module, comment: "Panels display text.")) : lumenLocalized(String(localized: "Pin Tab", bundle: .module, comment: "Panels display text."))) { togglePin(tab) }
        }
        if let path = tab.path {
            Divider()
            Button(lumenLocalized(String(localized: "Copy Path", bundle: .module, comment: "Panels control text."))) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(path, forType: .string)
            }
        }
        if let duplicate = actions.duplicateInSplit {
            Divider()
            ForEach(LumenSplitEdge.allCases, id: \.self) { edge in Button(edge.title) { duplicate(tab, edge) } }
        }
    }

}

// MARK: Status bar

/// Bottom-bar extents in the same global coordinate space as the window root reports.
struct LumenBottomBarFrameKey: PreferenceKey {
    static let defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    func lumenReportsBottomBar() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: LumenBottomBarFrameKey.self,
                                       value: [proxy.frame(in: .global)])
            }
        }
    }
}

/// The editor's status bar: compact items grouped in a hairline capsule.
/// Labels retain their natural width, then use icons or the overflow menu. Text defaults to
/// one line with middle truncation; callers supply help for free-text titles and paths.
public struct LumenStatusBar<Content: View>: View {
    private let content: Content
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenScaffoldContentMargin) private var windowMargin

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        // ViewThatFits picks the first tier whose ideal width fits, so a chosen tier never squeezes
        // its labels; it is laid out at the full width, letting a Spacer push trailing items out.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: metrics.spacing.s4) { content }
                .frame(maxWidth: .infinity)
            HStack(spacing: metrics.spacing.s4) { content }
                .labelStyle(.iconOnly).environment(\.lumenBarIconsOnly, true)
                .frame(maxWidth: .infinity)
            LumenMenuButton(help: lumenLocalized(String(localized: "Status details", bundle: .module, comment: "Panels control text."))) {
                content
            } label: {
                LumenSymbol("ellipsis").frame(minWidth: metrics.layout.minimumHitTarget, minHeight: metrics.layout.minimumHitTarget)
            }
            .accessibilityLabel(lumenLocalized(String(localized: "Status details", bundle: .module, comment: "Panels control text.")))
            .fixedSize()
            ScrollView(.horizontal) {
                HStack(spacing: metrics.spacing.s4) { content }.fixedSize(horizontal: true, vertical: false)
            }
            .fixedSize(horizontal: false, vertical: true)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .lineLimit(1).truncationMode(.middle)
        .font(metrics.typography.caption)
        .foregroundStyle(palette[.fgSecondary])
        .padding(.horizontal, max(metrics.spacing.s4, metrics.layout.minimumHitTarget / 2))
        .frame(minHeight: metrics.layout.minimumHitTarget)
        .overlay { Capsule(style: .circular).strokeBorder(palette[.borderSubtle], lineWidth: metrics.stroke.hairline) }
        .lumenReportsBottomBar()
        .lumenTextComposite()
        // The outline is ink too: the scaffold clearance belongs outside the capsule.
        .padding(.horizontal, windowMargin ?? 0)
        .lumenReportsMarginElement("status bar")
    }
}

/// A status bar item that picks one of several values: the value and a small chevron, opening a
/// native menu.
public struct LumenStatusMenu<Value: Hashable>: View {
    private let title: String
    @Binding private var selection: Value
    private let options: [Value]
    private let label: (Value) -> String

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.font) private var font

    /// - Parameters:
    ///   - title: the menu's spoken name ("Encoding").
    ///   - label: the text for a value, shown in the bar and in the menu.
    public init(_ title: String, selection: Binding<Value>, options: [Value], label: @escaping (Value) -> String) {
        self.title = title
        _selection = selection
        self.options = options
        self.label = label
    }

    public var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.self) { Text(label($0)).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            // One Text, so the chevron stays after the value (a borderless menu puts images first). The
            // font goes on the label itself: a borderless menu ignores the one it inherits, so the
            // values would be 13 pt beside the bar's caption text.
            Text("\(Text("\(label(selection)) "))\(Text(Image(systemName: "chevron.down")).font(.system(size: metrics.layout.disclosureGlyph, weight: .bold)))")
                .font(font ?? metrics.typography.caption)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(palette[.fgSecondary])
        .foregroundStyle(palette[.fgSecondary])
        // The borderless menu style draws no focus ring of its own.
        .lumenFocusRing(cornerRadius: metrics.radius.xs, inset: -3)
        .fixedSize()
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(label(selection))
    }
}

public extension ButtonStyle where Self == LumenTintedButtonStyle {
    /// `LumenTintedButtonStyle`: a quiet accent-tinted button.
    static var lumenTinted: LumenTintedButtonStyle { LumenTintedButtonStyle() }
}
