import SwiftUI
import LumenTokens

// Settings controls: the tab strip on the box edge, round radios, and the card table with quiet headers.

// MARK: Tabbed box

/// Where a tabbed box's strip sits.
public enum LumenTabbedBoxStyle: Sendable {
    /// On the top edge of a bordered box, the content inside (such as a settings pane).
    case box
    /// Centered over a hairline at the top of a sheet, the content below (such as a details sheet).
    case header
}

/// Tabs that switch a box's content: a segmented strip sitting on the box's top edge, for settings groups
/// such as Display / Editing / Indentation. The `.header` style puts the same strip at the top of a sheet.
public struct LumenTabbedBox<Tab: Hashable, Content: View>: View {
    @Binding private var selection: Tab
    private let tabs: [Tab]
    private let title: (Tab) -> String
    private let style: LumenTabbedBoxStyle
    private let content: (Tab) -> Content

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @State private var hovered: Tab?

    public init(selection: Binding<Tab>, tabs: [Tab], style: LumenTabbedBoxStyle = .box, title: @escaping (Tab) -> String,
                @ViewBuilder content: @escaping (Tab) -> Content) {
        _selection = selection
        self.tabs = tabs
        self.title = title
        self.style = style
        self.content = content
    }

    /// The strip's rim around its segments: the pill switcher's.
    private var stripRim: CGFloat { metrics.layout.pillRim }

    /// The strip is one control height overall, rim included, as the pill switcher is (one height
    /// and one selection look for "pick one of N", §10); the box's top edge runs through its middle.
    private var stripHeight: CGFloat { metrics.layout.controlHeight }

    public var body: some View {
        switch style {
        case .box:
            ZStack(alignment: .top) {
                content(selection)
                    .padding(.horizontal, metrics.spacing.s6)
                    .padding(.top, metrics.spacing.s6 + stripHeight / 2)
                    .padding(.bottom, metrics.spacing.s6)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .lumenChrome(.card)
                    .padding(.top, stripHeight / 2)
                foldingStrip
            }
        case .header:
            VStack(spacing: 0) {
                foldingStrip.padding(.vertical, metrics.spacing.s5)
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                content(selection).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    /// The strip, or a pop-up of the tabs when the box is too narrow for every tab (§6: rows of
    /// controls fold rather than overflow).
    private var foldingStrip: some View {
        ViewThatFits(in: .horizontal) {
            strip
            LumenPopUp(selection: $selection, options: tabs, title: title)
                .frame(height: stripHeight)
        }
    }

    private var strip: some View {
        HStack(spacing: metrics.spacing.s1) {
            ForEach(tabs, id: \.self) { tab in
                let selected = tab == selection
                Button { selection = tab } label: {
                    Text(title(tab))
                        .font(selected ? metrics.typography.bodyEmphasized : metrics.typography.body)
                        .foregroundStyle(palette[selected ? .fgPrimary : .fgSecondary])
                        .modifier(LumenTabActivity())
                        .lineLimit(1)
                        .lumenNeverTruncates(title(tab))
                        .padding(.horizontal, metrics.spacing.s5 - metrics.spacing.s1)
                        .frame(height: stripHeight - 2 * stripRim)
                        .background {
                            LumenTabChrome(strip: "tabbed-box", selected: selected, hovered: hovered == tab)
                        }
                        .contentShape(LumenTabChrome.shape(radius: LumenTabChrome.radius(metrics: metrics)))
                }
                .buttonStyle(.lumenBare)
                .onHover { hovered = $0 ? tab : (hovered == tab ? nil : hovered) }
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(stripRim)
        // The pill switcher's track: a field's well with a control's edge.
        .background(palette[.bgInset], in: LumenTabChrome.shape(radius: LumenTabChrome.radius(metrics: metrics)))
        .overlay {
            LumenTabChrome.shape(radius: LumenTabChrome.radius(metrics: metrics))
                .strokeBorder(palette[.borderDefault], lineWidth: metrics.stroke.hairline)
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
    }
}

// MARK: Radio group

/// One round radio and its label, drawn like `.lumenCheckbox`: the filled accent (`accent.filled`)
/// and a white dot when chosen, a `border.control` ring when not. `LumenRadioGroup` lays several
/// out; use this alone for custom layouts.
public struct LumenRadioButton: View {
    private let title: String
    private let isSelected: Bool
    private let action: () -> Void

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.isEnabled) private var isEnabled

    public init(_ title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.s3) {
                let size = metrics.layout.toggleIndicator
                Circle()
                    .fill(isSelected ? palette[.accentFilled] : palette[.bgInset])
                    .overlay { Circle().strokeBorder(palette[isSelected ? .accentFilled : .borderControl], lineWidth: metrics.stroke.hairline) }
                    .overlay { if isSelected { Circle().fill(palette[.accentFilledForeground]).frame(width: (size * 0.4).rounded(), height: (size * 0.4).rounded()) } }
                    .frame(width: size, height: size)
                    .lumenSeatsOnText()
                Text(title).foregroundStyle(palette[.fgPrimary]).lumenWrapsWithoutTruncating()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.lumenBare)
        .lumenDisabledFade(isEnabled)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// A choice of one among a few, as round radios in a column. An option can own detail (a list, a
/// field) indented under it, enabled only while that option is chosen, such as a list of names
/// under "Only if there are processes other than:".
public struct LumenRadioGroup<Value: Hashable, Detail: View>: View {
    @Binding private var selection: Value
    private let options: [Value]
    private let title: (Value) -> String
    private let detail: (Value) -> Detail

    @Environment(\.lumenMetrics) private var metrics

    /// - Parameter detail: what sits under an option; return `EmptyView()` for options without any.
    public init(selection: Binding<Value>, options: [Value], title: @escaping (Value) -> String,
                @ViewBuilder detail: @escaping (Value) -> Detail) {
        _selection = selection
        self.options = options
        self.title = title
        self.detail = detail
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s4) {
            ForEach(options, id: \.self) { option in
                VStack(alignment: .leading, spacing: metrics.spacing.s3) {
                    LumenRadioButton(title(option), isSelected: option == selection) { selection = option }
                    detail(option)
                        .padding(.leading, metrics.layout.toggleIndicator + metrics.spacing.s3)
                        .disabled(option != selection)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

public extension LumenRadioGroup where Detail == EmptyView {
    init(selection: Binding<Value>, options: [Value], title: @escaping (Value) -> String) {
        self.init(selection: selection, options: options, title: title) { _ in EmptyView() }
    }
}

// MARK: Table

/// Header sort state. The caller sorts its rows; a table only reads and updates this order.
public struct LumenTableSort: Hashable, Sendable {
    /// The column's `id`: its title, or the `id:` it was given. Of columns with one title and no `id:`,
    /// the first has the title and the next ones "Title#2", "Title#3".
    public var column: String
    public var ascending: Bool

    public init(column: String, ascending: Bool = true) {
        self.column = column
        self.ascending = ascending
    }
}

/// A column of a `LumenTable`: a header and how each row draws in it.
///
/// A table keeps widths and sort order under the column's `id`, which is the title unless you give one.
/// Give one when the app saves either of them, when a title can change or is translated, and when
/// columns with one title can be hidden or moved. Widths that were already saved under a title keep
/// applying when `id:` is that old title, written as a literal.
public struct LumenTableColumn<Row>: Identifiable {
    public let id: String
    /// Whether the app gave the id. One that comes from a title never displaces it.
    let hasOwnID: Bool
    let title: String
    let width: CGFloat?
    let alignment: Alignment
    let cell: (Row) -> AnyView
    var minWidth: CGFloat?
    var headerView: AnyView?
    var priority: Double = 0
    var isSortable = false
    /// A fixed width grows up to this where the table has the room (an outline's levels).
    var growsTo: CGFloat?

    /// - Parameter width: a fixed width; `nil` shares the remaining space.
    public init<Cell: View>(_ title: String, width: CGFloat? = nil, alignment: Alignment = .leading,
                            @ViewBuilder cell: @escaping (Row) -> Cell) {
        id = title
        hasOwnID = false
        self.title = title
        self.width = width
        self.alignment = alignment
        self.cell = { AnyView(cell($0)) }
    }

    /// A column with an identifier of its own: its saved width and place in the sort order stay when the
    /// title is renamed or translated.
    ///
    /// - Parameter width: a fixed width; `nil` shares the remaining space.
    public init<Cell: View>(id: String, _ title: String, width: CGFloat? = nil, alignment: Alignment = .leading,
                            @ViewBuilder cell: @escaping (Row) -> Cell) {
        self.id = id
        hasOwnID = true
        self.title = title
        self.width = width
        self.alignment = alignment
        self.cell = { AnyView(cell($0)) }
    }

    private init(copying other: LumenTableColumn, id: String) {
        self.init(id: id, hasOwnID: other.hasOwnID, title: other.title, width: other.width, alignment: other.alignment, cell: other.cell,
                  minWidth: other.minWidth, headerView: other.headerView, priority: other.priority, isSortable: other.isSortable)
    }

    /// The same column for rows of another kind, with its own cell, alignment and least width.
    func mapped<Other>(alignment: Alignment? = nil, minWidth: CGFloat? = nil, growsTo: CGFloat? = nil,
                       cell: @escaping (Other) -> AnyView) -> LumenTableColumn<Other> {
        var column = LumenTableColumn<Other>(id: id, hasOwnID: hasOwnID, title: title, width: width, alignment: alignment ?? self.alignment, cell: cell,
                                minWidth: minWidth ?? self.minWidth, headerView: headerView, priority: priority, isSortable: isSortable)
        column.growsTo = growsTo
        return column
    }

    private init(id: String, hasOwnID: Bool, title: String, width: CGFloat?, alignment: Alignment, cell: @escaping (Row) -> AnyView,
                 minWidth: CGFloat?, headerView: AnyView?, priority: Double, isSortable: Bool) {
        self.id = id
        self.hasOwnID = hasOwnID
        self.title = title
        self.width = width
        self.alignment = alignment
        self.cell = cell
        self.minWidth = minWidth
        self.headerView = headerView
        self.priority = priority
        self.isSortable = isSortable
    }

    /// The columns as a table keeps them: no two with one id, because everything in a table, from a
    /// saved width to a cell's identity, goes by it. Of columns with one id the first keeps it and the
    /// next become `id#2`, `id#3`. An `id:` from the app goes before a title, so a title that happens to
    /// be the same never takes over what was saved for that column.
    static func distinct(_ columns: [LumenTableColumn]) -> [LumenTableColumn] {
        let ids = Set(columns.map(\.id))
        guard ids.count < columns.count else { return columns }
        var result = columns
        var taken = Set<String>()
        for index in columns.indices.filter({ columns[$0].hasOwnID }) + columns.indices.filter({ !columns[$0].hasOwnID })
        where !taken.insert(columns[index].id).inserted {
            var number = 2
            while ids.contains("\(columns[index].id)#\(number)") || !taken.insert("\(columns[index].id)#\(number)").inserted {
                number += 1
            }
            result[index] = LumenTableColumn(copying: columns[index], id: "\(columns[index].id)#\(number)")
        }
        return result
    }

    /// The least width of a shared column, so it keeps a readable share when the table is narrow
    /// (about 9 characters for names and types in an inspector).
    public func minWidth(_ width: CGFloat) -> LumenTableColumn {
        var column = self
        column.minWidth = width
        return column
    }

    /// Draws the header as a view (a glyph for an evidence column). The title stays the column's
    /// accessibility label and help tag.
    public func header<Header: View>(@ViewBuilder _ header: () -> Header) -> LumenTableColumn {
        var column = self
        column.headerView = AnyView(header())
        return column
    }

    /// Makes this header update the table's sort-order binding. The caller owns row sorting.
    public func sortable() -> LumenTableColumn {
        var column = self
        column.isSortable = true
        return column
    }

    /// The order shared columns give up width when the table is narrow: higher keeps its width
    /// longer (default 0). Each column shrinks to its `minWidth` before the next priority shrinks.
    public func priority(_ priority: Double) -> LumenTableColumn {
        var column = self
        column.priority = priority
        return column
    }
}

/// How a table's shared columns split its width. No column cuts its text while another has slack:
/// each wants its natural one-line width (at least its minimum) and gets an equal share of what's
/// left. Short of room, columns shrink from the lowest priority up, each to its minimum (ties shrink
/// in proportion), and only then below their minimums, all in proportion.
enum LumenTableLayout {
    static func widths(natural: [CGFloat], minimums: [CGFloat], priorities: [Double], available: CGFloat) -> [CGFloat] {
        let available = max(available, 0)
        var widths = zip(natural, minimums).map { max($0, $1) }
        guard !widths.isEmpty else { return [] }
        let wanted = widths.reduce(0, +)
        if wanted <= available {
            let share = (available - wanted) / CGFloat(widths.count)
            return widths.map { $0 + share }
        }
        var deficit = wanted - available
        for priority in Set(priorities).sorted() {
            let group = widths.indices.filter { priorities[$0] == priority }
            let room = group.reduce(CGFloat(0)) { $0 + max(widths[$1] - minimums[$1], 0) }
            guard room > 0 else { continue }
            let take = min(deficit, room)
            for index in group { widths[index] -= max(widths[index] - minimums[index], 0) * take / room }
            deficit -= take
            if deficit <= 0.001 { return widths }
        }
        let total = widths.reduce(0, +)
        return total > 0 ? widths.map { $0 * available / total } : widths
    }
}

/// Natural one-line widths of shared columns, by column id.
private struct LumenTableNaturalWidthKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: max)
    }
}

private struct LumenTableWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension EnvironmentValues {
    /// True inside the hidden copy a table lays out to measure a cell's natural width.
    @Entry var lumenTableMeasuring = false
}

/// Reports the natural one-line width of a cell or header, from a hidden copy laid out unconstrained.
private struct LumenTableMeasure: ViewModifier {
    let id: String

    func body(content: Content) -> some View {
        content.background {
            content
                .fixedSize()
                .hidden()
                .environment(\.lumenTableMeasuring, true)
                .environment(\.lumenVisibleTextColumn, nil)   // the full-width copy shows nothing
                .background {
                    GeometryReader { natural in
                        Color.clear.preference(key: LumenTableNaturalWidthKey.self, value: [id: natural.size.width])
                    }
                }
                .accessibilityHidden(true)
        }
    }
}

public extension LumenTableColumn {
    /// A column of text, monospaced for keys, paths and escape sequences.
    @MainActor static func text(_ title: String, width: CGFloat? = nil, alignment: Alignment = .leading, monospaced: Bool = false,
                     value: @escaping (Row) -> String) -> LumenTableColumn {
        LumenTableColumn(title, width: width, alignment: alignment) { row in
            LumenTableText(value(row), monospaced: monospaced)
        }
    }

    /// A column of text that ends where `truncationMode` says: `.middle` for values that differ at
    /// the end (members sharing a stem, types sharing a module prefix).
    @MainActor static func text(_ title: String, width: CGFloat? = nil, alignment: Alignment = .leading, monospaced: Bool = false,
                                truncationMode: Text.TruncationMode, value: @escaping (Row) -> String) -> LumenTableColumn {
        LumenTableColumn(title, width: width, alignment: alignment) { row in
            LumenTableText(value(row), monospaced: monospaced, truncationMode: truncationMode)
        }
    }

    /// A column of text with an identifier of its own: its saved width and place in the sort order stay
    /// when the title is renamed or translated.
    @MainActor static func text(id: String, _ title: String, width: CGFloat? = nil, alignment: Alignment = .leading,
                                monospaced: Bool = false, truncationMode: Text.TruncationMode = .tail,
                                value: @escaping (Row) -> String) -> LumenTableColumn {
        LumenTableColumn(id: id, title, width: width, alignment: alignment) { row in
            LumenTableText(value(row), monospaced: monospaced, truncationMode: truncationMode)
        }
    }
}

/// A cell's text in the table's type. Text too long for its cell is shortened with an ellipsis, not
/// clipped, and shows in full as a help tag.
public struct LumenTableText: View {
    private let text: String
    private let monospaced: Bool
    private var truncationMode: Text.TruncationMode = .tail

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenCodeFont) private var codeFont
    @Environment(\.lumenTableMeasuring) private var measuring
    @Environment(\.lumenReportsLayoutChecks) private var reportsChecks

    /// A cell may end in an ellipsis, but it always shows at least this many characters first: a
    /// name cut to two letters tells the reader nothing.
    public static let minimumVisibleCharacters = 8

    public init(_ text: String, monospaced: Bool = false) {
        self.text = text
        self.monospaced = monospaced
    }

    /// Text that ends where `truncationMode` says. With `.middle` the floor is 4 characters each
    /// side of the ellipsis ("Calc…Mode"); with `.head`, the last 8.
    public init(_ text: String, monospaced: Bool = false, truncationMode: Text.TruncationMode) {
        self.init(text, monospaced: monospaced)
        self.truncationMode = truncationMode
    }

    public var body: some View {
        let font = monospaced ? (codeFont ?? .standard).font(sizeDelta: -1) : metrics.typography.callout
        Text(text)
            .font(font)
            .foregroundStyle(palette[.fgPrimary])
            .lineLimit(1)
            .truncationMode(truncationMode)
            .help(text)
            .background {
                // Reports the cell to the truncation checks when it shows fewer than the minimum
                // characters before its ellipsis. The table's own hidden measuring copy skips this.
                if !measuring && reportsChecks { minimumWidthWatch(font) }
            }
            // What the cell shows at its width, for the check that two values in one column never
            // shorten to the same text. The column comes from `LumenTable` (unset in the measuring copy).
            .lumenReportsVisibleText(text, font: nsFont, truncation: truncationMode)
    }

    /// The AppKit face the cell draws in, for measuring what it shows.
    private var nsFont: NSFont {
        monospaced ? (codeFont ?? .standard).nsFont(sizeDelta: -1) : NSFont.preferredFont(forTextStyle: .callout)
    }

    private func minimumWidthWatch(_ font: Font) -> some View {
        let n = Self.minimumVisibleCharacters
        // Text barely over the floor must show in full: "Find Nex…" is wider than "Find Next", so the
        // eight-character form would report a cell that shows every character.
        let shortest: String = if text.count <= n + 2 {
            text
        } else {
            switch truncationMode {
            case .middle: String(text.prefix(n / 2)) + "…" + String(text.suffix(n - n / 2))
            case .head: "…" + String(text.suffix(n))
            default: String(text.prefix(n)) + "…"
            }
        }
        return GeometryReader { actual in
            Text(shortest).font(font).fixedSize().hidden()
                .background {
                    GeometryReader { needed in
                        Color.clear.preference(key: LumenTruncationKey.self,
                                               value: actual.size.width + 0.5 < needed.size.width   // a column squeezed to nothing counts too
                                                   ? ["\(text) (fewer than \(n) characters show)"] : [])
                    }
                }
        }
        .accessibilityHidden(true)
    }
}

/// A lazy stack doesn't pass preferences up, so each row hands its cells' truncation and
/// visible-text reports to the table, which reports them for the conformance checks. Only where
/// checks run (`lumenReportsLayoutChecks`): each report writes the table's state, and in a shipping
/// app that would re-evaluate the whole table for every row scrolled in or out.
private struct LumenTableRowReports<ID: Hashable>: ViewModifier {
    let isActive: Bool
    @Binding var truncations: [ID: Set<String>]
    @Binding var visibleTexts: [ID: Set<LumenVisibleTextEntry>]
    let id: ID

    func body(content: Content) -> some View {
        if isActive {
            content
                .onPreferenceChange(LumenTruncationKey.self) { labels in
                    MainActor.assumeIsolated {
                        if truncations[id, default: []] != labels { truncations[id] = labels.isEmpty ? nil : labels }
                    }
                }
                .onPreferenceChange(LumenVisibleTextKey.self) { entries in
                    MainActor.assumeIsolated {
                        if visibleTexts[id, default: []] != entries { visibleTexts[id] = entries.isEmpty ? nil : entries }
                    }
                }
                // A row scrolled out of a lazy stack stops reporting.
                .onDisappear { truncations[id] = nil; visibleTexts[id] = nil }
        } else {
            content
        }
    }
}

/// A table's bottom bar: + and − (and ✎ when rows can be edited), then a trailing text action
/// ("Restore Defaults"). Pass `nil` for a button the table doesn't offer; − and ✎ need a selection.
public struct LumenTableFooter {
    let onAdd: (() -> Void)?
    let onRemove: (() -> Void)?
    let onEdit: (() -> Void)?
    let trailing: (title: String, action: () -> Void)?

    public init(onAdd: (() -> Void)? = nil, onRemove: (() -> Void)? = nil, onEdit: (() -> Void)? = nil,
                trailing: (title: String, action: () -> Void)? = nil) {
        self.onAdd = onAdd
        self.onRemove = onRemove
        self.onEdit = onEdit
        self.trailing = trailing
    }
}

/// How tall a `LumenTable`'s rows area is.
public enum LumenTableHeight: Sendable, Equatable {
    /// At least this tall, so an empty table still reads as a table; rows past it scroll.
    case minimum(CGFloat)
    /// Hugs its rows, up to `maxVisible` of them, then scrolls (such as a member list in an inspector):
    /// no hand estimate of row heights, and no dead band under the last row.
    case fitRows(maxVisible: Int)
}

/// Rows in columns on a card like `LumenSettingsCard`: quiet headers in capitals, hairlines between
/// rows, the selection in `bg.selected`, a message when empty, and the +/− footer inside the card.
/// Cells are any view, so a column can hold a field, a pop-up or a checkbox for editing in place.
public struct LumenTable<Row: Identifiable>: View {
    private let rows: [Row]
    private let columns: [LumenTableColumn<Row>]
    private let selection: LumenListSelection<Row.ID>
    private var actions = LumenRowActions<Row.ID>()
    var reorder: LumenRowReorder<Row>?
    /// Where an outline marks the gap of a drag.
    private var dropMark: LumenRowDropMark<Row.ID>?
    private var places: LumenRowPlaces<Row.ID>?
    @State private var heldRows: Set<Row.ID> = []
    /// An outline's rows come and go with a click on a chevron. Its table keeps them in one scroll view even
    /// while all of them fit, so what a cell holds is still there afterwards.
    private var keepsScrollView = false
    /// An outline's own memory of clicks, which its chevrons take part in.
    private var outlineClicks: LumenRowClicks<Row.ID>?
    private let emptyMessage: String
    private let footer: LumenTableFooter?
    private let height: LumenTableHeight
    private let footnote: String?
    private var sortOrder: Binding<[LumenTableSort]>?
    private var userWidths: Binding<[String: CGFloat]>?
    @State private var dragStartWidths: [String: CGFloat] = [:]
    @State private var ownClicks = LumenRowClicks<Row.ID>()
    private var clicks: LumenRowClicks<Row.ID> { outlineClicks ?? ownClicks }

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.lumenDensity) private var density
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.lumenReportsLayoutChecks) private var reportsChecks
    /// Cells' truncation reports, carried out of the scrolling rows (a lazy stack in a scroll view
    /// doesn't pass preferences up) so the conformance checks see them.
    @State private var cellTruncations: [Row.ID: Set<String>] = [:]
    /// Cells' visible-text reports (`.lumenReportsVisibleText`), carried out the same way.
    @State private var cellVisibleTexts: [Row.ID: Set<LumenVisibleTextEntry>] = [:]
    @State private var naturalWidths: [String: CGFloat] = [:]
    @State private var tableWidth: CGFloat = 0
    @State private var rebuilds = 0
    /// Measured row heights, for `.fitRows`.
    @State private var rowHeights: [Row.ID: CGFloat] = [:]

    /// - Parameters:
    ///   - selection: the selected row; click a row to select it.
    ///   - emptyMessage: shown in place of rows when there are none.
    ///   - footer: the +/− bar under the rows; `nil` for none.
    ///   - minHeight: the least height of the rows area, so an empty table still reads as a table.
    ///   - columns: the columns, left to right; a column without a width shares the rest.
    public init(_ rows: [Row], selection: Binding<Row.ID?>, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                footer: LumenTableFooter? = nil, minHeight: CGFloat = 120, columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: selection, emptyMessage: emptyMessage, footer: footer, height: .minimum(minHeight),
                  footnote: nil, columns: columns)
    }

    /// - Parameters:
    ///   - height: `.fitRows(maxVisible:)` hugs the rows; `.minimum(_:)` keeps a least height.
    ///   - footnote: a note under the rows, in caption type on the cells' text column ("Unknown
    ///     layout: offsets aren't recorded").
    public init(_ rows: [Row], selection: Binding<Row.ID?>, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                footer: LumenTableFooter? = nil, height: LumenTableHeight, footnote: String? = nil,
                columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: LumenListSelection(selection), emptyMessage: emptyMessage, footer: footer,
                  height: height, footnote: footnote, columns: columns)
    }

    /// A table in which several rows can be selected, as in Finder: a click selects one row, ⌘ adds or takes
    /// out one, ⇧ selects a range, and a click below the rows selects none.
    ///
    /// - Parameters:
    ///   - selection: the selected rows. Rows that are gone leave it with the next click.
    ///   - sortOrder: makes `sortable()` headers buttons; the caller supplies rows in that order.
    ///   - columnWidths: lets people drag the dividers; saved under the columns' ids.
    ///   - footer: its − is on with any row selected, its ✎ with exactly one.
    public init(_ rows: [Row], selection: Binding<Set<Row.ID>>, sortOrder: Binding<[LumenTableSort]>? = nil,
                columnWidths: Binding<[String: CGFloat]>? = nil, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                footer: LumenTableFooter? = nil, height: LumenTableHeight = .minimum(120), footnote: String? = nil,
                columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: LumenListSelection(selection), emptyMessage: emptyMessage, footer: footer,
                  height: height, footnote: footnote, columns: columns)
        self.sortOrder = sortOrder
        self.userWidths = columnWidths
    }

    init(_ rows: [Row], selection: LumenListSelection<Row.ID>, emptyMessage: String, footer: LumenTableFooter?,
         height: LumenTableHeight, footnote: String?, columns: [LumenTableColumn<Row>]) {
        self.rows = rows
        self.columns = LumenTableColumn.distinct(columns)
        self.selection = selection
        self.emptyMessage = emptyMessage
        self.footer = footer
        self.height = height
        self.footnote = footnote
    }

    /// Sortable headers edit `sortOrder`; the caller supplies rows in that order. Supplying
    /// `columnWidths` enables divider dragging and horizontal overflow without shrinking columns.
    /// Both go by the columns' ids: an app that saves them gives its columns an `id:`.
    public init(_ rows: [Row], selection: Binding<Row.ID?>, sortOrder: Binding<[LumenTableSort]>,
                columnWidths: Binding<[String: CGFloat]>? = nil, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                footer: LumenTableFooter? = nil, minHeight: CGFloat = 120, columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: selection, emptyMessage: emptyMessage, footer: footer,
                  minHeight: minHeight, columns: columns)
        self.sortOrder = sortOrder
        self.userWidths = columnWidths
    }

    /// Sortable and optionally resizable columns with a row-fitting or minimum height.
    public init(_ rows: [Row], selection: Binding<Row.ID?>, sortOrder: Binding<[LumenTableSort]>,
                columnWidths: Binding<[String: CGFloat]>? = nil, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                footer: LumenTableFooter? = nil, height: LumenTableHeight, footnote: String? = nil,
                columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: selection, emptyMessage: emptyMessage, footer: footer,
                  height: height, footnote: footnote, columns: columns)
        self.sortOrder = sortOrder
        self.userWidths = columnWidths
    }

    /// Resizable columns without sorting. Double-click a divider to restore its measured natural width.
    public init(_ rows: [Row], selection: Binding<Row.ID?>, columnWidths: Binding<[String: CGFloat]>,
                emptyMessage: String = LumenCoreDefaultStrings.noItems, footer: LumenTableFooter? = nil,
                minHeight: CGFloat = 120, columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: selection, emptyMessage: emptyMessage, footer: footer,
                  minHeight: minHeight, columns: columns)
        self.userWidths = columnWidths
    }

    /// Resizable columns without sorting, with a row-fitting or minimum height.
    public init(_ rows: [Row], selection: Binding<Row.ID?>, columnWidths: Binding<[String: CGFloat]>,
                emptyMessage: String = LumenCoreDefaultStrings.noItems, footer: LumenTableFooter? = nil,
                height: LumenTableHeight, footnote: String? = nil, columns: [LumenTableColumn<Row>]) {
        self.init(rows, selection: selection, emptyMessage: emptyMessage, footer: footer,
                  height: height, footnote: footnote, columns: columns)
        self.userWidths = columnWidths
    }

    /// An outline's table.
    init(outline rows: [Row], selection: LumenListSelection<Row.ID>, sortOrder: Binding<[LumenTableSort]>?, columnWidths: Binding<[String: CGFloat]>?,
         emptyMessage: String, footer: LumenTableFooter?, height: LumenTableHeight, footnote: String?, columns: [LumenTableColumn<Row>],
         actions: LumenRowActions<Row.ID>, clicks: LumenRowClicks<Row.ID>, reorder: LumenRowReorder<Row>? = nil,
         dropMark: LumenRowDropMark<Row.ID>? = nil, places: LumenRowPlaces<Row.ID>? = nil) {
        self.init(rows, selection: selection, emptyMessage: emptyMessage, footer: footer, height: height, footnote: footnote, columns: columns)
        self.sortOrder = sortOrder
        userWidths = columnWidths
        self.actions = actions
        outlineClicks = clicks
        keepsScrollView = true
        self.reorder = reorder
        self.dropMark = dropMark
        self.places = places
    }

    /// Runs `action` when a row is double-clicked, with that row, or with every selected row when it is one
    /// of them. A control in a cell keeps its own clicks.
    public func onOpen(_ action: @escaping (Set<Row.ID>) -> Void) -> LumenTable {
        var table = self
        table.actions.open = action
        return table
    }

    /// The menu a right-click or a Control-click opens on a row, for that row, or for every selected row when
    /// it is one of them. A row that isn't selected is selected first, so the menu's rows are the ones marked.
    ///
    /// The menu is built when it opens, not while the table draws.
    public func rowMenu<Items: View>(@ViewBuilder _ menu: @escaping (Set<Row.ID>) -> Items) -> LumenTable {
        var table = self
        table.actions.menu = { AnyView(menu($0)) }
        return table
    }

    /// Buttons that a swipe with two fingers over a row uncovers at one edge, for that row. A long swipe does what
    /// the first button does, unless `allowsFullSwipe` is false. Offer the same in `rowMenu(_:)`: not everyone
    /// has a trackpad.
    public func rowSwipeActions<Items: View>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true,
                                             @ViewBuilder _ actions: @escaping (Row.ID) -> Items) -> LumenTable {
        var table = self
        table.actions.swipes[edge] = LumenRowSwipe(allowsFullSwipe: allowsFullSwipe) { AnyView(actions($0)) }
        return table
    }

    /// One row's height before it has been measured: a row and its hairline.
    private var estimatedRowHeight: CGFloat { density.rowHeight(in: metrics.layout) + metrics.stroke.hairline }

    public var body: some View {
        let _ = rebuilds
        clicks.order = { [rows] in rows.map(\.id) }   // not `self`, which holds `clicks`
        return VStack(spacing: 0) {
            if userWidths != nil {
                // Header and rows share one horizontal scroll position. The viewport is measured
                // below, outside this explicitly sized content, so content never drives its proposal.
                ScrollView(.horizontal) {
                    VStack(spacing: 0) {
                        header
                        reportedRowsArea
                    }
                    .frame(width: max(tableWidth, (columnWidths ?? []).reduce(0, +) + columnInsets))
                }
                .frame(height: resizableHeight)
            } else {
                header
                reportedRowsArea
            }
            if let footnote {
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                    .padding(.horizontal, metrics.spacing.s2)
                Text(footnote)
                    .font(metrics.typography.caption)
                    .foregroundStyle(palette[.fgTertiary])
                    .lumenWrapsWithoutTruncating()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, metrics.spacing.s5 + metrics.spacing.s2)   // the cells' text column
                    .padding(.vertical, metrics.spacing.s3)
            }
            if let footer {
                // Inset like the header's and the rows' hairlines: one rule for every line in the table.
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                    .padding(.horizontal, metrics.spacing.s2)
                footerBar(footer)
            }
        }
        // Measure the pane's proposal, not the minimum sustained by cached column widths.
        .frame(minWidth: 0, maxWidth: .infinity)
        .background {
            if !rendersOffscreen {
                GeometryReader { proxy in Color.clear.preference(key: LumenTableWidthKey.self, value: proxy.size.width) }
            }
        }
        .onPreferenceChange(LumenTableNaturalWidthKey.self) { widths in
            MainActor.assumeIsolated { if naturalWidths != widths { naturalWidths = widths } }
        }
        .onPreferenceChange(LumenTableWidthKey.self) { width in
            MainActor.assumeIsolated { if tableWidth != width { tableWidth = width } }
        }
        // A table inside a table measures its own columns only.
        .transformPreference(LumenTableNaturalWidthKey.self) { $0 = [:] }
        .transformPreference(LumenTableWidthKey.self) { $0 = 0 }
        .lumenChrome(.listBox)
        .lumenRebuilds($rebuilds, whenRowCountChanges: rows.count)
        // Rows that are gone no longer report truncations. Only tracked where there are reports or
        // measured heights to prune (mapping every id on each body would cost every scroll step).
        .onChange(of: reportsChecks || measuresRows ? rows.map(\.id) : []) { _, ids in
            let current = Set(ids)
            cellTruncations = cellTruncations.filter { current.contains($0.key) }
            cellVisibleTexts = cellVisibleTexts.filter { current.contains($0.key) }
            rowHeights = rowHeights.filter { current.contains($0.key) }
        }
        .onDisappear { clicks.forget() }
        .accessibilityElement(children: .contain)
    }

    /// A horizontal scroll view otherwise accepts spare vertical space even when its rows hug.
    /// Seed with the normal row estimate so the first layout has room to measure every visible row.
    private var resizableHeight: CGFloat? {
        guard case .fitRows(let maxVisible) = height else { return nil }
        let headerHeight = density.rowHeight(in: metrics.layout)
        if rows.isEmpty { return headerHeight + metrics.stroke.hairline + emptyHeight }
        let count = rendersOffscreen ? rows.count : min(rows.count, max(1, maxVisible))
        return headerHeight + rows.prefix(count).reduce(CGFloat(0)) {
            $0 + (rowHeights[$1.id] ?? estimatedRowHeight)
        }
    }

    private var reportedRowsArea: some View {
        rowsArea
            .transformPreference(LumenTruncationKey.self) { labels in
                for row in cellTruncations.values { labels.formUnion(row) }
            }
            .transformPreference(LumenVisibleTextKey.self) { entries in
                for row in cellVisibleTexts.values { entries.formUnion(row) }
            }
    }

    /// The rows, or the empty message under the header's hairline. One view per case, so the
    /// height applies to the whole area (a frame on a `Group` of two views would frame each one, and the
    /// empty table's hairline would float in a band of its own).
    @ViewBuilder private var rowsArea: some View {
        if rows.isEmpty {
            VStack(spacing: 0) {
                // The header keeps its hairline with no rows under it, as with rows.
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                    .padding(.horizontal, metrics.spacing.s2)
                // The inline empty state, centered in the rows' area.
                LumenEmptyState(emptyMessage, prominence: .inline)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(minHeight: emptyHeight)
        } else {
            switch height {
            case .minimum(let minHeight):
                Group {
                    if rendersOffscreen {
                        rowStack.frame(maxHeight: .infinity, alignment: .top)
                    } else {
                        ScrollView { rowStack }
                    }
                }
                .modifier(LumenClickBelowRows(isActive: selection.allowsSeveral) { clicks.clear(selection) })
                .frame(minHeight: minHeight)
            case .fitRows(let maxVisible):
                if rendersOffscreen || rows.count <= maxVisible && !keepsScrollView {
                    rowStack.lumenWrapsWithoutTruncating()
                } else {
                    let visible = rows.prefix(max(maxVisible, 1)).reduce(CGFloat(0)) { $0 + (rowHeights[$1.id] ?? estimatedRowHeight) }
                    ScrollView { rowStack }.frame(height: visible).scrollDisabled(rows.count <= maxVisible)
                }
            }
        }
    }

    private var emptyHeight: CGFloat {
        switch height {
        case .minimum(let minHeight): minHeight
        case .fitRows: 2 * density.rowHeight(in: metrics.layout)
        }
    }

    private var measuresRows: Bool {
        if case .fitRows = height { return !rendersOffscreen }
        return false
    }

    /// The gap between columns and the two outer cell insets.
    private var columnInsets: CGFloat {
        metrics.spacing.s5 * CGFloat(max(columns.count - 1, 0)) + 2 * (metrics.spacing.s5 + metrics.spacing.s2)
    }

    /// Bound widths are explicit in every renderer. Tables without them use their measured allocation
    /// live and equal sharing offscreen.
    private var columnWidths: [CGFloat]? {
        if userWidths != nil {
            return resizableWidths(available: max(0, tableWidth - columnInsets), natural: naturalWidths)
        }
        guard !rendersOffscreen, tableWidth > 0 else { return nil }
        let flexible = columns.indices.filter { columns[$0].width == nil }
        guard !flexible.isEmpty, flexible.allSatisfy({ naturalWidths[columns[$0].id] != nil }) else { return nil }
        let fixed = columns.compactMap(fixedWidth).reduce(0, +)
        let spacing = metrics.spacing.s5 * CGFloat(max(columns.count - 1, 0))
        let padding = 2 * (metrics.spacing.s5 + metrics.spacing.s2)
        let shared = LumenTableLayout.widths(natural: flexible.map { naturalWidths[columns[$0].id] ?? 0 },
                                             minimums: flexible.map { columns[$0].minWidth ?? 0 },
                                             priorities: flexible.map { columns[$0].priority },
                                             available: tableWidth - fixed - spacing - padding)
        var widths = columns.map { fixedWidth($0) ?? 0 }
        for (index, width) in zip(flexible, shared) { widths[index] = width }
        return widths
    }

    /// A column's fixed width, grown into the room the others leave: never so far that the table outgrows its
    /// pane, or that a column that shares the room has no place for a word.
    private func fixedWidth(_ column: LumenTableColumn<Row>) -> CGFloat? {
        guard let width = column.width, let most = column.growsTo, most > width, tableWidth > 0 else { return column.width }
        let others = columns.reduce(0) { $0 + ($1.width ?? max($1.minWidth ?? 0, 60)) }
        return min(most, width + max(tableWidth - columnInsets - others, 0))
    }

    @ViewBuilder private func sized<Content: View>(_ content: Content, _ column: LumenTableColumn<Row>, width: CGFloat?) -> some View {
        if userWidths != nil {
            content.modifier(LumenTableMeasure(id: column.id))
                .frame(width: width, alignment: column.alignment)
        } else if rendersOffscreen, let least = column.width, let most = column.growsTo, most > least {
            content.frame(minWidth: least, maxWidth: most, alignment: column.alignment)
        } else if rendersOffscreen {
            content
                .frame(width: column.width, alignment: column.alignment)
                .frame(minWidth: column.minWidth, maxWidth: column.width == nil ? .infinity : nil, alignment: column.alignment)
        } else if column.width != nil {
            content.frame(width: fixedWidth(column), alignment: column.alignment)
        } else {
            let measured = content.modifier(LumenTableMeasure(id: column.id))
            if let width {
                measured.frame(width: width, alignment: column.alignment)
            } else {
                // Before the table has measured itself: no minimums here, or they'd push the table past
                // its container, and it would then measure that inflated width (a narrow inspector
                // would clip on both edges). The measured widths apply the minimums, and they
                // yield when the table has no room.
                measured.frame(maxWidth: .infinity, alignment: column.alignment)
            }
        }
    }

    private var header: some View {
        let widths = columnWidths
        return HStack(spacing: metrics.spacing.s5) {
            ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                sized(interactiveHeader(column), column, width: widths?[index])
                    .overlay(alignment: .trailing) {
                        if userWidths != nil {
                            resizeDivider(column, width: widths?[index] ?? 0, isLast: index == columns.count - 1)
                        }
                    }
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.horizontal, metrics.spacing.s5 + metrics.spacing.s2)
        .frame(height: density.rowHeight(in: metrics.layout))
        .frame(maxWidth: .infinity, alignment: .leading)   // columns narrower than the table leave their room at its end
    }

    @ViewBuilder private func interactiveHeader(_ column: LumenTableColumn<Row>) -> some View {
        if column.isSortable, sortOrder != nil {
            Button { selectSortColumn(column.id) } label: {
                HStack(spacing: metrics.spacing.s2) {
                    headerCell(column)
                    if let order = sortOrder?.wrappedValue.first(where: { $0.column == column.id }) {
                        LumenSymbol(order.ascending ? "chevron.up" : "chevron.down")
                            .font(.system(size: metrics.layout.disclosureGlyph, weight: .semibold))
                            .foregroundStyle(palette[.fgTertiary])
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else {
            headerCell(column)
        }
    }

    /// The last column keeps its drag handle but draws no line: with nothing after it, the line
    /// would read as the edge of an empty extra column.
    private func resizeDivider(_ column: LumenTableColumn<Row>, width: CGFloat, isLast: Bool) -> some View {
        Rectangle().fill(palette[.borderSubtle].opacity(isLast ? 0 : 1))
            .frame(width: metrics.stroke.hairline)
            .padding(.vertical, metrics.spacing.s2)
            .frame(width: metrics.spacing.s5, height: density.rowHeight(in: metrics.layout))
            .contentShape(.rect)
            // In the middle of the gap after its column, so it touches neither a heading at the column's end nor the next one.
            .offset(x: metrics.spacing.s5 * (layoutDirection == .rightToLeft ? -1 : 1))
            .onTapGesture(count: 2) { resetColumnWidth(column.id, naturalWidth: naturalWidths[column.id]) }
            .gesture(DragGesture.lumenDivider
                .onChanged { value in
                    let start = dragStartWidths[column.id] ?? width
                    let kept = dragStartWidths[column.id] == nil ? sharedWidths(before: column.id) : [:]
                    dragStartWidths[column.id] = start
                    resizeColumn(column.id, to: start + value.translation.width * (layoutDirection == .rightToLeft ? -1 : 1),
                                 tableWidth: tableWidth, keeping: kept)
                }
                .onEnded { _ in dragStartWidths[column.id] = nil })
            .help(lumenLocalized(String(localized: "Drag to resize; double-click to reset", bundle: .module, comment: "Controls help text.")))
    }

    /// Shared by header actions and focused behavior tests. No comparator or row mutation lives here.
    func selectSortColumn(_ id: String) {
        guard let sortOrder, columns.contains(where: { $0.id == id && $0.isSortable }) else { return }
        let current = sortOrder.wrappedValue
        let ascending = current.first?.column == id ? !(current.first?.ascending ?? false) : true
        sortOrder.wrappedValue = [LumenTableSort(column: id, ascending: ascending)] + current.filter { $0.column != id }
    }

    /// The widths on screen of the columns before `id` that share the spare room. A drag gives each its own:
    /// if they made way for the dragged column, its divider would fall behind the pointer.
    func sharedWidths(before id: String) -> [String: CGFloat] {
        let explicit = userWidths?.wrappedValue ?? [:]
        let shared = zip(columns, columnWidths ?? []).prefix { $0.0.id != id }.filter { $0.0.width == nil && explicit[$0.0.id] == nil }
        return Dictionary(shared.map { ($0.0.id, $0.1) }) { first, _ in first }
    }

    func resizeColumn(_ id: String, to width: CGFloat, tableWidth: CGFloat, keeping kept: [String: CGFloat] = [:]) {
        guard let userWidths, let column = columns.first(where: { $0.id == id }),
              width.isFinite, tableWidth.isFinite, tableWidth > 0 else { return }
        let minimum = max(0, column.minWidth ?? 0)
        // A minimum wider than the viewport must still be preserved; the horizontal scroller owns it.
        var widths = userWidths.wrappedValue.merging(kept) { saved, _ in saved }
        widths[id] = min(max(width, minimum), max(minimum, tableWidth))
        userWidths.wrappedValue = widths
    }

    func resetColumnWidth(_ id: String, naturalWidth: CGFloat?) {
        guard let userWidths, let column = columns.first(where: { $0.id == id }) else { return }
        if let naturalWidth, naturalWidth.isFinite {
            userWidths.wrappedValue[id] = max(naturalWidth, max(0, column.minWidth ?? 0))
        } else {
            userWidths.wrappedValue.removeValue(forKey: id)
        }
    }

    /// Explicit values are caller state, never a measurement cache. Unbound columns keep their
    /// fixed or natural/minimum widths; any remaining space is shared without squeezing siblings.
    func resizableWidths(available: CGFloat, natural: [String: CGFloat]) -> [CGFloat] {
        let explicit = userWidths?.wrappedValue ?? [:]
        var widths = columns.map { column in
            let proposed = explicit[column.id] ?? column.width ?? natural[column.id] ?? 0
            return max(proposed.isFinite ? proposed : 0, max(0, column.minWidth ?? 0))
        }
        let flexible = columns.indices.filter { explicit[columns[$0].id] == nil && columns[$0].width == nil }
        let extra = max(0, available - widths.reduce(0, +))
        if !flexible.isEmpty {
            for index in flexible { widths[index] += extra / CGFloat(flexible.count) }
        }
        return widths
    }

    @ViewBuilder private func headerCell(_ column: LumenTableColumn<Row>) -> some View {
        if let headerView = column.headerView {
            headerView
                .foregroundStyle(palette[.fgTertiary])
                .help(column.title)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(column.title)
        } else {
            // The one section-label style, shared with group labels.
            Text(column.title)
                .lumenSectionLabel()
                .lumenNeverTruncates(column.title.uppercased())
        }
    }

    private var rowStack: some View {
        // The hairlines between rows give way next to the selection plate, which already separates
        // its row; the header's hairline (above the first row) stays.
        let blocks = LumenSelectionBlocks(selection.ids, held: heldRows, in: rows.lazy.map(\.id))
        let marked = dropMark.map { metrics.spacing.s2 + metrics.spacing.s5 + $0.indent }
        return LazyVStack(spacing: 0) {
            lumenLazyRows(rows, swipes: rendersOffscreen ? [:] : actions.swipes, isReorderable: reorder != nil && !rendersOffscreen) { row in
                VStack(spacing: 0) {
                    // The row hairlines share the selection band's inset (§8), so the band and the
                    // lines above and below it start and end at the same x.
                    Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                        .padding(.horizontal, metrics.spacing.s2)
                        .opacity(blocks.hidesLine.contains(row.id) ? 0 : 1)
                    cells(row, blocks)
                }
                .modifier(LumenRowInteraction(id: row.id, selection: selection, clicks: clicks, actions: actions))
                .modifier(LumenTableRowHeight(isActive: measuresRows) { height in
                    if rowHeights[row.id] != height { rowHeights[row.id] = height }
                })
                .modifier(LumenTableRowReports(isActive: reportsChecks, truncations: $cellTruncations, visibleTexts: $cellVisibleTexts, id: row.id))
                .modifier(LumenRowDropLine(leading: dropMark?.before == row.id ? marked : nil, trailing: metrics.spacing.s2, lift: dropMark?.lift ?? 0))
                .modifier(LumenRowPlace(places: places, id: row.id))
            }
        }
        .modifier(LumenRowPlace(places: places))
        .modifier(LumenRowReorderContainer(reorder: reorder, isEnabled: sortOrder?.wrappedValue.isEmpty ?? true, selected: selection.ids, order: { rows.map(\.id) }, held: $heldRows))
        .modifier(LumenRowSwipeContainer(isActive: !actions.swipes.isEmpty))
        .modifier(LumenRowDropLine(leading: dropMark?.before == nil ? marked : nil, trailing: metrics.spacing.s2, lift: dropMark?.lift ?? 0, alignment: .bottom))
    }

    /// What the layout checks call a column: its title, or its id when another column has the title too,
    /// so they never compare the texts of two columns.
    func checkedName(_ column: LumenTableColumn<Row>) -> String {
        columns.count { $0.title == column.title } == 1 ? column.title : column.id
    }

    private func cells(_ row: Row, _ blocks: LumenSelectionBlocks<Row.ID>) -> some View {
        let selected = selection.contains(row.id)
        let widths = columnWidths
        return HStack(spacing: metrics.spacing.s5) {
            ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                sized(column.cell(row).environment(\.lumenVisibleTextColumn, reportsChecks ? checkedName(column) : nil), column, width: widths?[index])
            }
        }
        .padding(.horizontal, metrics.spacing.s5)
        .frame(maxWidth: .infinity, minHeight: density.rowHeight(in: metrics.layout), alignment: .leading)
        // The navigation family's quiet selection, from the one row rule: it goes quieter when the
        // window loses key, as every content list does (§10).
        .modifier(LumenRowBackground(state: .resolve(isSelected: selected, isActiveWindow: appearsActive), context: .content,
                                     joinsAbove: blocks.joinsAbove.contains(row.id), joinsBelow: blocks.joinsBelow.contains(row.id),
                                     gap: metrics.stroke.hairline))
        .padding(.horizontal, metrics.spacing.s2)
        // Each row is its own element and keeps its cells addressable, so fields in a cell stay editable.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func footerBar(_ footer: LumenTableFooter) -> some View {
        // Of several rows, only the ones in the table count: a button is never on for a row nobody sees.
        let shown = selection.allowsSeveral ? LumenSelectionBlocks(selection.ids, in: rows.lazy.map(\.id)).count : selection.ids.count
        let canRemove = shown > 0, canEdit = shown == 1 && selection.ids.count == 1
        return HStack(spacing: 0) {
            if let onAdd = footer.onAdd { footerButton("plus", lumenLocalized(String(localized: "Add", bundle: .module, comment: "Controls text.")), action: onAdd, enabled: true) }
            if let onRemove = footer.onRemove {
                if footer.onAdd != nil { divider }
                footerButton("minus", lumenLocalized(String(localized: "Remove", bundle: .module, comment: "Controls text.")), action: onRemove, enabled: canRemove)
            }
            if let onEdit = footer.onEdit {
                if footer.onAdd != nil || footer.onRemove != nil { divider }
                footerButton("pencil", lumenLocalized(String(localized: "Edit", bundle: .module, comment: "Controls text.")), action: onEdit, enabled: canEdit)
            }
            Spacer(minLength: metrics.spacing.s4)
            if let trailing = footer.trailing {
                Button(trailing.title, action: trailing.action)
                    .buttonStyle(.plain)
                    .font(metrics.typography.caption.weight(.medium))
                    .foregroundStyle(palette[.fgSecondary])
                    .padding(.trailing, metrics.spacing.s4)
            }
        }
        .padding(.horizontal, metrics.spacing.s2)
        .frame(height: metrics.layout.subheaderHeight)
    }

    private var divider: some View {
        LumenInlineDivider()
    }

    private func footerButton(_ symbol: String, _ title: String, action: @escaping () -> Void, enabled: Bool) -> some View {
        LumenGlyphButton(systemImage: symbol, title: title, enabled: enabled, action: action)
    }
}

public extension LumenTable where Row.ID: Sendable {
    /// Lets people drag rows to another place, several at a time when they are selected. `action` moves them in the
    /// app's data: `rows.move(fromOffsets: offsets, toOffset: destination)`. Rows sorted by a header stay where the
    /// order puts them.
    func onMove(_ action: @escaping (_ offsets: IndexSet, _ destination: Int) -> Void) -> LumenTable {
        var table = self
        table.reorder = LumenRowReorder { [rows] moved, before in
            if let change = LumenRowMoves.offsets(of: moved, before: before, in: rows.map(\.id)) { action(change.offsets, change.destination) }
        }
        return table
    }
}

/// Reports a row's height while active (a `.fitRows` table sizes itself from its first rows).
private struct LumenTableRowHeight: ViewModifier {
    let isActive: Bool
    let report: (CGFloat) -> Void

    func body(content: Content) -> some View {
        if isActive {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { report($0) }
        } else {
            content
        }
    }
}
