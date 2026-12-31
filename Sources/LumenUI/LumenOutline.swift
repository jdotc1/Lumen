import SwiftUI
import LumenTokens

/// A row an outline shows: an item, how deep it is, and whether its group is open.
struct LumenOutlineRow<Node: Identifiable>: Identifiable {
    let node: Node
    let depth: Int
    let canExpand: Bool
    let isExpanded: Bool
    var id: Node.ID { node.id }
}

enum LumenOutlineTree {
    /// The rows of an outline from top to bottom. Closed groups aren't looked into, so a big tree costs what
    /// it shows. An item that comes up again (in two groups, or inside itself) is shown the first time only:
    /// a list needs every row to be a different one.
    static func rows<Node: Identifiable>(_ roots: [Node], children: KeyPath<Node, [Node]?>, expanded: Set<Node.ID>) -> [LumenOutlineRow<Node>] {
        var result: [LumenOutlineRow<Node>] = []
        var seen = Set<Node.ID>()
        var open = [roots[...]]
        while let node = open.last?.first {
            open[open.count - 1].removeFirst()
            let depth = open.count - 1
            if seen.insert(node.id).inserted {
                let below = node[keyPath: children], isExpanded = below != nil && expanded.contains(node.id)
                result.append(LumenOutlineRow(node: node, depth: depth, canExpand: below != nil, isExpanded: isExpanded))
                if isExpanded, let below { open.append(below[...]) }
            }
            while open.last?.isEmpty == true { open.removeLast() }
        }
        return result
    }

    /// The item and everything under it that can be opened.
    static func groups<Node: Identifiable>(in node: Node, children: KeyPath<Node, [Node]?>) -> Set<Node.ID> {
        var result = Set<Node.ID>(), waiting = [node]
        while let next = waiting.popLast() {
            if let below = next[keyPath: children], result.insert(next.id).inserted { waiting += below }
        }
        return result
    }
}

/// An app's own data as groups inside groups: folders, sections, steps with steps of their own.
///
/// With columns it is a `LumenTable` whose first column shows the levels: sorting, column widths, the footer,
/// `onOpen(_:)` and `rowMenu(_:)` work as they do there. Without columns it is its rows alone, for a pane or a
/// sidebar; give `LumenListRow` as the row and it takes the outline's selection and place.
///
/// - An item whose children are `nil` stands alone. One with an empty list is a group with nothing in it yet.
/// - Click a chevron to open or close its group, or hold ⌥ to do so for every group inside it too. Where nothing
///   opens on a double-click, a double-click on a group's row opens or closes it.
/// - `expanded` holds the ids of the open groups. Save it to bring the outline back as it was.
/// - Closing a group takes its rows out of the selection; if nothing else is selected, the group is.
/// - Only what is shown is worked out and drawn, so thousands of items are fine.
/// - The app sorts the items of each group. Every item needs an id of its own; one that comes up twice is
///   shown the first time.
public struct LumenOutline<Node: Identifiable, Content: View>: View {
    private let roots: [Node]
    private let children: KeyPath<Node, [Node]?>
    @Binding private var expanded: Set<Node.ID>
    private let selection: LumenListSelection<Node.ID>
    private let emptyMessage: String
    private let table: TableParts?
    private let explicitContext: LumenRowContext?
    private let content: (Node) -> Content
    private var actions = LumenRowActions<Node.ID>()
    /// Makes the rows' `LumenRowReorder`, given what finds the place of a drop.
    private var move: ((_ place: @escaping (Set<Node.ID>, Node.ID?) -> LumenListMove<Node.ID>?) -> LumenRowReorder<LumenOutlineRow<Node>>)?

    private struct TableParts {
        let sortOrder: Binding<[LumenTableSort]>?
        let columnWidths: Binding<[String: CGFloat]>?
        let footer: LumenTableFooter?
        let height: LumenTableHeight
        let footnote: String?
        let columns: [LumenTableColumn<Node>]
    }

    @State private var clicks = LumenRowClicks<Node.ID>()
    @State private var dragShift = LumenDragShift()
    @State private var rebuilds = 0
    @State private var dropMark: LumenRowDropMark<Node.ID>?
    @State private var places = LumenRowPlaces<Node.ID>()
    @Environment(\.lumenForcedDrop) private var forcedDrop
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenSidebarRows) private var sidebarRows
    @Environment(\.lumenSidebarRowInset) private var sidebarRowInset
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.layoutDirection) private var layoutDirection

    /// The runs of indentation that get their full step. Deeper levels move on by a little only, so the
    /// names in a deep tree keep their room.
    static var fullLevels: Int { 8 }

    private init(_ roots: [Node], children: KeyPath<Node, [Node]?>, expanded: Binding<Set<Node.ID>>, selection: LumenListSelection<Node.ID>,
                 emptyMessage: String, table: TableParts?, context: LumenRowContext?, content: @escaping (Node) -> Content) {
        self.roots = roots
        self.children = children
        _expanded = expanded
        self.selection = selection
        self.emptyMessage = emptyMessage
        self.table = table
        explicitContext = context
        self.content = content
    }

    /// An outline's rows alone, in which several can be selected.
    ///
    /// - Parameters:
    ///   - children: an item's own items; `nil` for one that can't have any.
    ///   - expanded: the ids of the open groups.
    ///   - context: `.sidebar` for a list that is a window's sidebar. `nil` takes it from where the outline is:
    ///     a stacked sidebar's pane, or else content.
    public init(_ roots: [Node], children: KeyPath<Node, [Node]?>, expanded: Binding<Set<Node.ID>>, selection: Binding<Set<Node.ID>>,
                context: LumenRowContext? = nil, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                @ViewBuilder row: @escaping (Node) -> Content) {
        self.init(roots, children: children, expanded: expanded, selection: LumenListSelection(selection), emptyMessage: emptyMessage,
                  table: nil, context: context, content: row)
    }

    /// An outline's rows alone, with one selected.
    public init(_ roots: [Node], children: KeyPath<Node, [Node]?>, expanded: Binding<Set<Node.ID>>, selection: Binding<Node.ID?>,
                context: LumenRowContext? = nil, emptyMessage: String = LumenCoreDefaultStrings.noItems,
                @ViewBuilder row: @escaping (Node) -> Content) {
        self.init(roots, children: children, expanded: expanded, selection: LumenListSelection(selection), emptyMessage: emptyMessage,
                  table: nil, context: context, content: row)
    }

    /// Runs `action` when a row is double-clicked, with that row, or with every selected row when it is one
    /// of them. Groups are opened with it too: their chevrons still open and close them.
    public func onOpen(_ action: @escaping (Set<Node.ID>) -> Void) -> LumenOutline {
        var outline = self
        outline.actions.open = action
        return outline
    }

    /// The menu a right-click or a Control-click opens on a row, for that row, or for every selected row when
    /// it is one of them, as `LumenTable.rowMenu(_:)`.
    public func rowMenu<Items: View>(@ViewBuilder _ menu: @escaping (Set<Node.ID>) -> Items) -> LumenOutline {
        var outline = self
        outline.actions.menu = { AnyView(menu($0)) }
        return outline
    }

    /// Buttons that a swipe with two fingers over a row uncovers at one edge, for that row. A long swipe does what
    /// the first button does, unless `allowsFullSwipe` is false. Offer the same in `rowMenu(_:)`: not everyone
    /// has a trackpad.
    public func rowSwipeActions<Items: View>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true,
                                             @ViewBuilder _ actions: @escaping (Node.ID) -> Items) -> LumenOutline {
        var outline = self
        outline.actions.swipes[edge] = LumenRowSwipe(allowsFullSwipe: allowsFullSwipe) { AnyView(actions($0)) }
        return outline
    }

    // MARK: Groups

    /// Opens or closes a group, and with `all` every group inside it too.
    private func toggle(_ row: LumenOutlineRow<Node>, all: Bool, in rows: [LumenOutlineRow<Node>]) {
        clicks.forget()
        guard isEnabled, row.canExpand else { return }
        let groups = all ? LumenOutlineTree.groups(in: row.node, children: children) : [row.id]
        guard row.isExpanded else { return expanded.formUnion(groups) }
        expanded.subtract(groups)
        guard let place = rows.firstIndex(where: { $0.id == row.id }) else { return }
        let hidden = Set(rows[(place + 1)...].prefix { $0.depth > row.depth }.map(\.id))
        let selected = selection.ids
        guard !selected.isDisjoint(with: hidden) else { return }
        let left = selected.subtracting(hidden).intersection(rows.map(\.id))
        selection.write(left.isEmpty ? [row.id] : left)
    }

    private func actions(_ rows: [LumenOutlineRow<Node>]) -> LumenRowActions<Node.ID> {
        var actions = actions
        actions.toggle = { id in
            if let row = rows.first(where: { $0.id == id }) { toggle(row, all: false, in: rows) }
        }
        return actions
    }

    private func lead(_ row: LumenOutlineRow<Node>, in rows: [LumenOutlineRow<Node>]) -> some View {
        LumenOutlineLead(width: indent(row.depth), canExpand: row.canExpand, isExpanded: row.isExpanded) { toggle(row, all: $0, in: rows) }
    }

    private func indent(_ depth: Int) -> CGFloat {
        CGFloat(min(depth, Self.fullLevels)) * metrics.layout.outlineIndent + CGFloat(max(depth - Self.fullLevels, 0)) * metrics.spacing.s2
    }

    // MARK: Drawing

    public var body: some View {
        let _ = rebuilds
        let rows = LumenOutlineTree.rows(roots, children: children, expanded: expanded)
        if move != nil, !rendersOffscreen {
            let forced = forcedDrop.flatMap { drop in
                mark(drop.moved.compactMap { $0.base as? Node.ID }, before: drop.before?.base as? Node.ID, rows)
            }
            outline(rows, mark: forced ?? dropMark)
                .onDropSessionUpdated { follow($0, rows) }
                .background { LumenDragShift.Reader(shift: dragShift) }
        } else {
            outline(rows, mark: nil)
        }
    }

    /// Keeps the drop mark with the gap and the level as a drag goes on.
    private func follow(_ session: DropSession, _ rows: [LumenOutlineRow<Node>]) {
        var next: LumenRowDropMark<Node.ID>?
        switch session.phase {
        case .entering, .active:
            let dragged = session.localSession?.draggedItemIDs(for: Node.ID.self) ?? []
            if let gap = places.gap(for: Set(dragged), in: rows.map(\.id)) {
                next = mark(dragged, before: gap.before, lift: gap.height / 2, rows)
            }
        default: break
        }
        if dropMark != next { dropMark = next }
    }

    private func mark(_ dragged: [Node.ID], before: Node.ID?, lift: CGFloat = 0, _ rows: [LumenOutlineRow<Node>]) -> LumenRowDropMark<Node.ID>? {
        guard !dragged.isEmpty else { return nil }
        let moved = LumenRowReorderContainer<LumenOutlineRow<Node>>.moving(Set(dragged), selected: selection.ids)
        return LumenRowMoves.level(of: moved, before: before, rows: rows, place: place(rows))
            // After the chevron's room, where the level's icons and names start: before it, the line would stand
            // under the icons one level up.
            .map { LumenRowDropMark(before: before, indent: indent($0) + metrics.layout.outlineIndent, lift: lift) }
    }

    @ViewBuilder private func outline(_ rows: [LumenOutlineRow<Node>], mark: LumenRowDropMark<Node.ID>?) -> some View {
        if let table {
            LumenTable(outline: rows, selection: selection, sortOrder: table.sortOrder, columnWidths: table.columnWidths,
                       emptyMessage: emptyMessage, footer: table.footer, height: table.height, footnote: table.footnote,
                       columns: columns(table.columns, rows), actions: actions(rows), clicks: clicks, reorder: reorder(rows), dropMark: mark,
                       places: reportedPlaces)
        } else {
            list(rows, mark: mark)
        }
    }

    private func columns(_ columns: [LumenTableColumn<Node>], _ rows: [LumenOutlineRow<Node>]) -> [LumenTableColumn<LumenOutlineRow<Node>>] {
        // The levels and the chevron leave the names room, as long as the table has it to give.
        let deepest = rows.lazy.map(\.depth).max() ?? 0
        let least = indent(min(deepest, Self.fullLevels)) + metrics.layout.outlineIndent + 60
        return LumenTableColumn.distinct(columns).enumerated().map { index, column in
            guard index == 0 else { return column.mapped { column.cell($0.node) } }
            return column.mapped(alignment: .leading, minWidth: max(column.minWidth ?? 0, least), growsTo: least) { row in
                AnyView(HStack(spacing: 0) {
                    lead(row, in: rows)
                    column.cell(row.node)
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)   // the column's width, not the cell's own
                .clipped())
            }
        }
    }

    private var isSidebar: Bool { (explicitContext ?? (sidebarRows ? .sidebar : .content)) == .sidebar }

    @ViewBuilder private func list(_ rows: [LumenOutlineRow<Node>], mark: LumenRowDropMark<Node.ID>?) -> some View {
        Group {
            if rows.isEmpty {
                LumenEmptyState(emptyMessage, prominence: .inline).frame(maxWidth: .infinity)
            } else if isSidebar, !sidebarRows {
                LumenSourceListScroll(scrollsTo: selection.ids.count == 1 ? selection.ids.first : nil) { stack(rows, inset: $0, mark: mark) }
                    .lumenSidebarBackground()
            } else if sidebarRows || rendersOffscreen {
                stack(rows, inset: isSidebar ? sidebarRowInset : metrics.spacing.s2, mark: mark)   // a stacked sidebar's pane scrolls
            } else {
                ScrollView { stack(rows, inset: metrics.spacing.s2, mark: mark) }
            }
        }
        .modifier(LumenClickBelowRows(isActive: selection.allowsSeveral) { clicks.clear(selection) })
        .lumenRebuilds($rebuilds, whenRowCountChanges: rows.count)
        .onDisappear { clicks.forget() }
        .accessibilityElement(children: .contain)
    }

    private func stack(_ rows: [LumenOutlineRow<Node>], inset: CGFloat, mark: LumenRowDropMark<Node.ID>?) -> some View {
        clicks.order = { rows.map(\.id) }
        let blocks = LumenSelectionBlocks(selection.ids, in: rows.lazy.map(\.id)), actions = actions(rows)
        let marked = mark.map { inset + metrics.spacing.s2 + $0.indent }
        return LazyVStack(alignment: .leading, spacing: 0) {
            lumenLazyRows(rows, swipes: rendersOffscreen ? [:] : actions.swipes, isReorderable: move != nil && !rendersOffscreen) { row in
                LumenOutlineListRow(isSelected: selection.contains(row.id), context: isSidebar ? .sidebar : .content, inset: inset,
                                    joinsAbove: blocks.joinsAbove.contains(row.id), joinsBelow: blocks.joinsBelow.contains(row.id)) {
                    lead(row, in: rows)
                    content(row.node)
                }
                .modifier(LumenRowInteraction(id: row.id, selection: selection, clicks: clicks, actions: actions))
                .modifier(LumenRowDropLine(leading: mark?.before == row.id ? marked : nil, trailing: inset, lift: mark?.lift ?? 0))
                .modifier(LumenRowPlace(places: reportedPlaces, id: row.id))
            }
        }
        .modifier(LumenRowPlace(places: reportedPlaces))
        .modifier(LumenRowReorderContainer(reorder: reorder(rows), selected: selection.ids, order: { rows.map(\.id) }))
        .modifier(LumenRowSwipeContainer(isActive: !actions.swipes.isEmpty))
        .modifier(LumenRowDropLine(leading: mark?.before == nil ? marked : nil, trailing: inset, lift: mark?.lift ?? 0, alignment: .bottom))
    }

    private var reportedPlaces: LumenRowPlaces<Node.ID>? { move != nil && !rendersOffscreen ? places : nil }

    private func reorder(_ rows: [LumenOutlineRow<Node>]) -> LumenRowReorder<LumenOutlineRow<Node>>? {
        guard let move else { return nil }
        return move(place(rows))
    }

    /// Where a drop goes, for the move itself and for the mark that shows its level during the drag.
    private func place(_ rows: [LumenOutlineRow<Node>]) -> (Set<Node.ID>, Node.ID?) -> LumenListMove<Node.ID>? {
        { [roots, children, dragShift, step = metrics.layout.outlineIndent, rightToLeft = layoutDirection == .rightToLeft] moved, before in
            LumenRowMoves.move(moved, before: before, levels: dragShift.levels(step: step, rightToLeft: rightToLeft), rows: rows, roots: roots, children: children)
        }
    }
}

public extension LumenOutline where Node.ID: Sendable {
    /// Lets people drag rows to another place, in their own group or in another open one, also an empty one, several at
    /// a time when they are selected. Right below a group's last row a drop can mean the group or what is around it: a
    /// row of the group stays in it and a row from elsewhere stays outside, unless the pointer goes at least one
    /// level's indentation to the side on the way, out or in. `action` moves the rows in the app's data; where that is
    /// made of values, `roots = move.applied(to: roots, children: \.children)` does it. Rows sorted by a header stay where they are.
    func onMove(_ action: @escaping (_ move: LumenListMove<Node.ID>) -> Void) -> LumenOutline {
        var outline = self
        outline.move = { place in LumenRowReorder { moved, before in if let move = place(moved, before) { action(move) } } }
        return outline
    }
}

public extension LumenOutline where Content == EmptyView {
    /// An outline in columns, the first of which shows the levels. Several rows can be selected.
    ///
    /// - Parameters:
    ///   - children: an item's own items; `nil` for one that can't have any.
    ///   - expanded: the ids of the open groups.
    ///   - sortOrder: makes `sortable()` headers buttons; the app sorts the items of each group.
    ///   - columnWidths: lets people drag the dividers; saved under the columns' ids.
    init(_ roots: [Node], children: KeyPath<Node, [Node]?>, expanded: Binding<Set<Node.ID>>, selection: Binding<Set<Node.ID>>,
         sortOrder: Binding<[LumenTableSort]>? = nil, columnWidths: Binding<[String: CGFloat]>? = nil,
         emptyMessage: String = LumenCoreDefaultStrings.noItems, footer: LumenTableFooter? = nil, height: LumenTableHeight = .minimum(120),
         footnote: String? = nil, columns: [LumenTableColumn<Node>]) {
        self.init(roots, children: children, expanded: expanded, selection: LumenListSelection(selection), emptyMessage: emptyMessage,
                  table: TableParts(sortOrder: sortOrder, columnWidths: columnWidths, footer: footer, height: height, footnote: footnote, columns: columns),
                  context: nil) { _ in EmptyView() }
    }

    /// An outline in columns, with one row selected.
    init(_ roots: [Node], children: KeyPath<Node, [Node]?>, expanded: Binding<Set<Node.ID>>, selection: Binding<Node.ID?>,
         sortOrder: Binding<[LumenTableSort]>? = nil, columnWidths: Binding<[String: CGFloat]>? = nil,
         emptyMessage: String = LumenCoreDefaultStrings.noItems, footer: LumenTableFooter? = nil, height: LumenTableHeight = .minimum(120),
         footnote: String? = nil, columns: [LumenTableColumn<Node>]) {
        self.init(roots, children: children, expanded: expanded, selection: LumenListSelection(selection), emptyMessage: emptyMessage,
                  table: TableParts(sortOrder: sortOrder, columnWidths: columnWidths, footer: footer, height: height, footnote: footnote, columns: columns),
                  context: nil) { _ in EmptyView() }
    }
}

/// What comes before an outline row's content: its levels, and the chevron's place, which a row without a
/// chevron keeps too, so names on one level line up.
private struct LumenOutlineLead: View {
    let width: CGFloat
    let canExpand: Bool
    let isExpanded: Bool
    let toggle: (_ all: Bool) -> Void
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenDensity) private var density

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: width, height: 1)
            if canExpand {
                LumenDisclosureChevron(isExpanded: isExpanded, size: metrics.layout.disclosureGlyph)
                    .foregroundStyle(palette[.fgTertiary])
                    .lumenAnimation(.disclosure, value: isExpanded)
                    .frame(width: metrics.layout.outlineIndent, height: density.rowHeight(in: metrics.layout))
                    .contentShape(.rect)
                    .gesture(TapGesture().modifiers(.option).onEnded { toggle(true) })
                    .onTapGesture { toggle(false) }
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(isExpanded ? lumenLocalized(String(localized: "Collapse", bundle: .module, comment: "The chevron of an open group in an outline."))
                                                   : lumenLocalized(String(localized: "Expand", bundle: .module, comment: "The chevron of a closed group in an outline.")))
                    .accessibilityAction { toggle(false) }
            } else {
                Color.clear.frame(width: metrics.layout.outlineIndent, height: 1)
            }
        }
    }
}

/// What a row inside an outline takes from it: the outline draws the plate and knows what is selected.
struct LumenOutlineRowState: Equatable {
    let isSelected: Bool
    let isHovered: Bool
    let context: LumenRowContext
}

extension EnvironmentValues {
    @Entry var lumenOutlineRow: LumenOutlineRowState? = nil
}

/// The coordinate space of an outline's row. A popover or a sheet opened from the row takes on the row's
/// environment, but not its coordinate spaces.
let lumenOutlineRowSpace = "lumen-outline-row"

/// A row of an outline without columns: its plate, and a point of room above it that belongs to the row.
private struct LumenOutlineListRow<Content: View>: View {
    let isSelected: Bool
    let context: LumenRowContext
    let inset: CGFloat
    let joinsAbove: Bool
    let joinsBelow: Bool
    @ViewBuilder let content: Content
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenDensity) private var density
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.lumenForcedHover) private var forcedHover
    @State private var isHovered = false

    private static var gap: CGFloat { 1 }

    var body: some View {
        let state = LumenRowState.resolve(isSelected: isSelected, isHovered: isHovered || forcedHover, isEnabled: isEnabled, isActiveWindow: appearsActive)
        HStack(spacing: 0) { content }
            .environment(\.lumenOutlineRow, LumenOutlineRowState(isSelected: isSelected, isHovered: state == .hovered, context: context))
            .coordinateSpace(.named(lumenOutlineRowSpace))
            .foregroundStyle(LumenRowColors(state, context: context, palette: palette).primary)
            .padding(.leading, metrics.spacing.s2)
            .padding(.trailing, metrics.spacing.s3)
            .frame(maxWidth: .infinity, minHeight: density.rowHeight(in: metrics.layout), alignment: .leading)
            .modifier(LumenRowBackground(state: state, context: context, joinsAbove: joinsAbove, joinsBelow: joinsBelow, gap: Self.gap))
            .padding(.horizontal, inset)
            .padding(.top, Self.gap)
            .contentShape(.rect)
            .onHover { isHovered = $0 }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
