import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Rows that someone dragged to another place in a list with groups.
public struct LumenListMove<ID: Hashable>: Hashable {
    /// The rows, from the first to the last. A group takes what is in it along.
    public let ids: [ID]
    /// The group they go into; `nil` outside every group.
    public let group: ID?
    /// The row of that group they go in front of; `nil` for the group's end.
    public let before: ID?

    public init(ids: [ID], group: ID?, before: ID?) {
        self.ids = ids
        self.group = group
        self.before = before
    }

    /// `roots` with the move done, for data made of values.
    public func applied<Node: Identifiable>(to roots: [Node], children: WritableKeyPath<Node, [Node]?>) -> [Node] where Node.ID == ID {
        var taken: [ID: Node] = [:]
        let moving = Set(ids)
        func without(_ nodes: [Node]) -> [Node] {
            nodes.compactMap { node in
                if moving.contains(node.id) {
                    taken[node.id] = node
                    return nil
                }
                var node = node
                if let below = node[keyPath: children] { node[keyPath: children] = without(below) }
                return node
            }
        }
        var placed = false
        func with(_ nodes: [Node], in group: ID?) -> [Node] {
            var nodes = nodes
            if group == self.group, !placed {
                placed = true
                nodes.insert(contentsOf: ids.compactMap { taken[$0] }, at: before.flatMap { id in nodes.firstIndex { $0.id == id } } ?? nodes.count)
                return nodes
            }
            for index in nodes.indices where !placed {
                if let below = nodes[index][keyPath: children] { nodes[index][keyPath: children] = with(below, in: nodes[index].id) }
            }
            return nodes
        }
        let result = with(without(roots), in: nil)
        return placed ? result : roots   // the group is gone: nothing gets lost
    }
}

extension LumenListMove: Sendable where ID: Sendable {}

/// What a list does with a drag of its rows. Made where the ids are known to be `Sendable`, which SwiftUI asks for.
struct LumenRowReorder<Row: Identifiable> {
    /// The dragged row, or every selected row when it is one of them, and the row they were dropped in front of.
    typealias Move = (_ rows: Set<Row.ID>, _ before: Row.ID?) -> Void
    let move: Move
    let container: (_ list: AnyView, _ isEnabled: Bool, _ selected: @escaping () -> [Row.ID], _ move: @escaping Move) -> AnyView
}

/// A row on the move, for the system to lift every selected one. Other apps get nothing from it.
struct LumenDraggedRow<ID: Hashable & Sendable>: Identifiable, Transferable {
    let id: ID

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .data) { _ in Data() }.visibility(.ownProcess)
    }

    /// None while the rows can't be moved, which stops the drag before it starts.
    static func rows(_ ids: [ID], isEnabled: Bool) -> [LumenDraggedRow] { isEnabled ? ids.map(LumenDraggedRow.init) : [] }
}

extension LumenRowReorder where Row.ID: Sendable {
    init(move: @escaping Move) {
        self.init(move: move) { list, isEnabled, selected, move in
            AnyView(list.reorderContainer(for: Row.self, isEnabled: isEnabled) { difference in
                switch difference.destination.position {
                case .before(let id): move(Set(difference.sources), id)
                case .end: move(Set(difference.sources), nil)
                }
            }
            .dragContainer(for: LumenDraggedRow<Row.ID>.self) { (ids: [Row.ID]) in LumenDraggedRow.rows(ids, isEnabled: isEnabled) }
            .dragContainerSelection(selected())
            .dragPreviewsFormation(.list))
        }
    }
}

struct LumenRowReorderContainer<Row: Identifiable>: ViewModifier {
    let reorder: LumenRowReorder<Row>?
    var isEnabled = true
    let selected: Set<Row.ID>
    /// All rows from top to bottom, the order in which the selected ones are lifted.
    let order: () -> [Row.ID]
    /// Set to the rows on the move, for as long as they are.
    var held: Binding<Set<Row.ID>>?

    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.isEnabled) private var listIsEnabled

    func body(content: Content) -> some View {
        if let reorder, !rendersOffscreen {
            reorder.container(AnyView(content), isEnabled && listIsEnabled, { order().filter(selected.contains) }) { dragged, before in
                LumenMotion.perform(.reorder, metrics: metrics.motion, reduceMotion: reduceMotion) {
                    held?.wrappedValue = []
                    reorder.move(Self.moving(dragged, selected: selected), before)
                }
            }
            .onDragSessionUpdated { session in
                guard let held else { return }
                var rows: Set<Row.ID> = []
                switch session.phase {
                case .initial, .active: rows = Set(session.draggedItemIDs(for: Row.ID.self))
                default: break
                }
                if held.wrappedValue != rows { held.wrappedValue = rows }
            }
        } else {
            content
        }
    }

    static func moving(_ dragged: Set<Row.ID>, selected: Set<Row.ID>) -> Set<Row.ID> {
        dragged.isSubset(of: selected) ? selected : dragged
    }
}

extension ForEach where ID == Data.Element.ID, Content: View, Data.Element: Identifiable {
    /// Rows that can be dragged where the list has a `LumenRowReorder`.
    @ViewBuilder func lumenReorderable(_ isReorderable: Bool, collection: String? = nil) -> some View {
        if !isReorderable { self } else if let collection { reorderable(collectionID: collection) } else { reorderable() }
    }
}

enum LumenRowMoves {
    /// Where `rows` go in a flat list, as `Array.move(fromOffsets:toOffset:)` takes it; `nil` if nothing would change.
    static func offsets<ID: Hashable>(of rows: Set<ID>, before: ID?, in ids: [ID]) -> (offsets: IndexSet, destination: Int)? {
        let offsets = IndexSet(ids.indices.filter { rows.contains(ids[$0]) })
        var destination = ids.count
        if let before {
            guard let index = ids.firstIndex(of: before) else { return nil }
            destination = index
        }
        var order = Array(ids.indices)
        order.move(fromOffsets: offsets, toOffset: destination)
        return order == Array(ids.indices) ? nil : (offsets, destination)
    }

    /// Where `moved` go in lists one below the other, each a group of its own.
    static func move<ID: Hashable>(_ moved: Set<ID>, before: ID?, into group: ID, groups: [(id: ID, items: [ID])]) -> LumenListMove<ID>? {
        guard let target = groups.first(where: { $0.id == group }), before.map(target.items.contains) ?? true else { return nil }
        let ids = groups.flatMap(\.items).filter(moved.contains)
        guard let next = next(before, in: target.items, skipping: moved), !ids.isEmpty,
              changes(ids, in: target.items, before: next.id) else { return nil }
        return LumenListMove(ids: ids, group: group, before: next.id)
    }

    /// Where rows dropped in front of `before` go in an outline: into the group that `before` is in. Between the last
    /// row of a group and what follows it, rows of that group stay in it. Right below an open group that is empty they
    /// go into it. A group never goes into itself.
    ///
    /// Below the end of a group a drop can mean the group or one of those around it. `levels` is how many levels the
    /// pointer went out (less than zero) or in on its way, and chooses another one than these rules do.
    static func move<Node: Identifiable>(_ moved: Set<Node.ID>, before: Node.ID?, levels: Int = 0, rows: [LumenOutlineRow<Node>], roots: [Node],
                                         children: KeyPath<Node, [Node]?>) -> LumenListMove<Node.ID>? {
        // The groups each row is in, from the outermost one.
        var groups: [[Int]] = [], open: [Int] = []
        for (index, row) in rows.enumerated() {
            open.removeLast(max(0, open.count - row.depth))
            groups.append(open)
            open.append(index)
        }
        let gap = before.map { id in rows.firstIndex { $0.id == id } } ?? rows.count
        guard let gap else { return nil }
        let taken = rows.indices.filter { index in moved.contains(rows[index].id) && !groups[index].contains { moved.contains(rows[$0].id) } }
        guard let first = taken.first else { return nil }
        let below = gap < rows.count ? groups[gap] : []
        guard !below.contains(where: { moved.contains(rows[$0].id) }) else { return nil }
        var group = below.last, next = gap < rows.count ? rows[gap].id : nil
        let above = gap > 0 && !moved.contains(rows[gap - 1].id) && !groups[gap - 1].contains { moved.contains(rows[$0].id) } ? gap - 1 : nil
        // A row that is there already and gets dropped where it was stays: `next` is one of the rows that move.
        if let above, rows[above].isExpanded, (rows[above].node[keyPath: children] ?? []).isEmpty, next.map({ !moved.contains($0) }) ?? true {
            (group, next) = (above, nil)
        } else if let own = groups[first].last, taken.allSatisfy({ groups[$0].last == own }), !below.contains(own), gap > 0, groups[gap - 1].contains(own) {
            (group, next) = (own, nil)
        }
        if levels != 0, let choice = Self.group(levels, from: group, gap: gap, groups: groups, rows: rows, moved: moved, children: children) {
            (group, next) = choice
        }
        let siblings = (group.map { rows[$0].node[keyPath: children] ?? [] } ?? roots).map(\.id)
        let ids = taken.map { rows[$0].id }
        guard let place = Self.next(next, in: siblings, skipping: moved), changes(ids, in: siblings, before: place.id) else { return nil }
        return LumenListMove(ids: ids, group: group.map { rows[$0].id }, before: place.id)
    }

    /// The group `levels` further in or out than `group` among those that a drop at `gap` can mean, and the row there
    /// that the drop is in front of. The rows on the move count as gone. `nil` where there is only one such group.
    private static func group<Node: Identifiable>(_ levels: Int, from group: Int?, gap: Int, groups: [[Int]], rows: [LumenOutlineRow<Node>],
                                                  moved: Set<Node.ID>, children: KeyPath<Node, [Node]?>) -> (Int?, Node.ID?)? {
        func moves(_ index: Int) -> Bool { moved.contains(rows[index].id) || groups[index].contains { moved.contains(rows[$0].id) } }
        // From the outermost group that the drop can be in to the innermost: those around the row above it, and that
        // row itself where it is open with nothing left in it, but none outside the group of the row below.
        var choices: [Int?] = [nil]
        if let above = rows.indices[..<gap].last(where: { !moves($0) }) {
            choices += groups[above].map { $0 }
            let left = (rows[above].node[keyPath: children] ?? []).filter { !moved.contains($0.id) }
            if rows[above].isExpanded, left.isEmpty { choices.append(above) }
        }
        let below = rows.indices[gap...].first { !moves($0) }
        let outermost = below.map { groups[$0].count } ?? 0
        guard choices.count > outermost + 1, let now = choices.firstIndex(of: group) else { return nil }
        let chosen = min(max(now + levels, outermost), choices.count - 1)
        return (choices[chosen], chosen == outermost ? below.map { rows[$0].id } : nil)
    }

    /// The level that rows dropped in front of `before` will be on, as `place` decides the drop. Where the drop changes
    /// nothing they stay on theirs; `nil` where the gap is inside one of them, or none of them is shown.
    static func level<Node: Identifiable>(of moved: Set<Node.ID>, before: Node.ID?, rows: [LumenOutlineRow<Node>],
                                          place: (Set<Node.ID>, Node.ID?) -> LumenListMove<Node.ID>?) -> Int? {
        if let move = place(moved, before) {
            guard let group = move.group else { return 0 }
            return rows.first { $0.id == group }.map { $0.depth + 1 }
        }
        if let before, let gap = rows.firstIndex(where: { $0.id == before }) {
            var depth = rows[gap].depth
            for row in rows[..<gap].reversed() where row.depth < depth {
                if moved.contains(row.id) { return nil }
                depth = row.depth
            }
        }
        return rows.first { moved.contains($0.id) }?.depth
    }

    /// `id`, or the first one after it that doesn't move itself; `nil` where `id` isn't there.
    private static func next<ID: Hashable>(_ id: ID?, in ids: [ID], skipping moved: Set<ID>) -> (id: ID?, Void)? {
        guard let id else { return (nil, ()) }
        guard let index = ids.firstIndex(of: id) else { return nil }
        return (ids[index...].first { !moved.contains($0) }, ())
    }

    private static func changes<ID: Hashable>(_ moved: [ID], in ids: [ID], before: ID?) -> Bool {
        guard Set(moved).isSubset(of: ids) else { return true }
        var result = ids.filter { !moved.contains($0) }
        result.insert(contentsOf: moved, at: before.flatMap(result.firstIndex) ?? result.count)
        return result != ids
    }
}

/// How far to the side the pointer went during a drag in the view that this is the background of. SwiftUI tells a list
/// the row that something was dropped in front of, but not the place.
@MainActor final class LumenDragShift {
    fileprivate(set) var start: CGPoint?
    static var pointer: () -> CGPoint = { NSEvent.mouseLocation }

    /// Whole levels of `step` points, to the leading side less than zero. A drag straight down is none.
    func levels(step: CGFloat, rightToLeft: Bool = false) -> Int {
        guard let start, step > 0 else { return 0 }
        let shift = Self.pointer().x - start.x
        return Int(((rightToLeft ? -shift : shift) / step).rounded(.towardZero))
    }

    func began(at point: CGPoint) { start = point }

    struct Reader: NSViewRepresentable {
        let shift: LumenDragShift
        func makeNSView(context: Context) -> ReaderView { ReaderView(shift) }
        func updateNSView(_ view: ReaderView, context: Context) {}
        static func dismantleNSView(_ view: ReaderView, coordinator: ()) { view.stop() }
    }

    final class ReaderView: NSView {
        private let shift: LumenDragShift
        private var monitor: Any?

        init(_ shift: LumenDragShift) {
            self.shift = shift
            super.init(frame: .zero)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                if let self, let window = event.window, window === self.window {
                    self.shift.began(at: window.convertPoint(toScreen: event.locationInWindow))
                }
                return event
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}

// MARK: The drop mark

/// Where an outline marks the gap of a drag: above the row `before`, or below the last row where that is `nil`,
/// from `indent` on, which is where the level that the rows will be on starts.
struct LumenRowDropMark<ID: Hashable>: Equatable {
    let before: ID?
    let indent: CGFloat
    /// From the gap's lower edge up to the line.
    var lift: CGFloat = 0
}

/// Where the rows of a list stand, to see the gap that the system opens among them during a drag. The drop session
/// has no destination before the drop (macOS 27.4), but the rows are already where they make room for it.
/// Belongs to its list's view, and so to the main thread.
final class LumenRowPlaces<ID: Hashable> {
    var rows: [ID: ClosedRange<CGFloat>] = [:]
    var height: CGFloat = 0

    /// The gap that `dragged` left the rows with: the row after it, `nil` at the end, and how high it is. While it
    /// moves from one place to the next there are two, and the higher one counts, from half a row on.
    func gap(for dragged: Set<ID>, in ids: [ID]) -> (before: ID?, height: CGFloat)? {
        // The held row's own place can have scrolled out of sight; then the lowest row stands in for it.
        let known = dragged.compactMap { rows[$0] }
        let held = (known.isEmpty ? Array(rows.values) : known).map { $0.upperBound - $0.lowerBound }.min() ?? 0
        guard !dragged.isEmpty, held > 0 else { return nil }
        var best: (before: ID?, height: CGFloat)?
        // Rows out of sight aren't there; a gap is only known between two that are, or at an end.
        var end: CGFloat? = 0
        func look(_ before: ID?, _ start: CGFloat) {
            guard let end, start - end >= held / 2, start - end > best?.height ?? 0 else { return }
            best = (before, start - end)
        }
        for id in ids where !dragged.contains(id) {
            let row = rows[id]
            if let row { look(id, row.lowerBound) }
            end = row?.upperBound
        }
        look(nil, height)
        return best
    }
}

private let lumenRowPlacesSpace = "lumen-row-places"

/// Reports a row, or the stack of all of them, to a `LumenRowPlaces`.
struct LumenRowPlace<ID: Hashable>: ViewModifier {
    let places: LumenRowPlaces<ID>?
    /// The row; `nil` for the stack.
    var id: ID?

    func body(content: Content) -> some View {
        if let places {
            if let id {
                content
                    .onGeometryChange(for: ClosedRange<CGFloat>.self) {
                        let frame = $0.frame(in: .named(lumenRowPlacesSpace))
                        return frame.minY...max(frame.minY, frame.maxY)
                    } action: { places.rows[id] = $0 }
                    .onDisappear { places.rows[id] = nil }
            } else {
                content
                    .coordinateSpace(.named(lumenRowPlacesSpace))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { places.height = $0 }
            }
        } else {
            content
        }
    }
}

/// The line of a `LumenRowDropMark`, at one edge of the view.
struct LumenRowDropLine: ViewModifier {
    /// From the leading edge to where the line starts; `nil` draws none.
    let leading: CGFloat?
    let trailing: CGFloat
    var lift: CGFloat = 0
    var alignment = Alignment.top
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    func body(content: Content) -> some View {
        content.overlay(alignment: alignment) {
            if let leading {
                Capsule().fill(palette[.borderFocus])
                    .frame(height: metrics.stroke.focus)
                    .offset(y: -lift)
                    .lumenReportsMarginElement("outline-drop-mark")
                    .padding(.leading, leading)
                    .padding(.trailing, trailing)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// A drag held over an outline, for tests: a window that isn't on screen has no drag of its own.
struct LumenForcedDrop {
    let moved: [AnyHashable]
    let before: AnyHashable?
}

extension EnvironmentValues {
    /// Marks the gap in every outline inside as if these rows were held there (tests only).
    @Entry var lumenForcedDrop: LumenForcedDrop? = nil
}

// MARK: Swipes

/// The buttons a swipe over a row uncovers at one of its edges.
struct LumenRowSwipe<ID: Hashable> {
    let allowsFullSwipe: Bool
    let buttons: (ID) -> AnyView
}

/// The rows of a lazy list, each with its swipe buttons.
///
/// A lazy list builds only the rows in sight as long as SwiftUI knows that every row is one view before it builds it.
/// Modifiers around a row that choose something (`if`) can hide that; the list then builds every row it has whenever it
/// scrolls. So what a row chooses stays in a stack of its own, and the edges that have buttons are chosen here, once for all rows.
@MainActor @ViewBuilder
func lumenLazyRows<Row: Identifiable, Content: View>(_ rows: [Row], swipes: [HorizontalEdge: LumenRowSwipe<Row.ID>],
                                                     isReorderable: Bool, collection: String? = nil,
                                                     @ViewBuilder content: @escaping (Row) -> Content) -> some View {
    if let leading = swipes[.leading], let trailing = swipes[.trailing] {
        ForEach(rows) { row in
            VStack(spacing: 0) { content(row) }
                .swipeActions(edge: .leading, allowsFullSwipe: leading.allowsFullSwipe) { leading.buttons(row.id) }
                .swipeActions(edge: .trailing, allowsFullSwipe: trailing.allowsFullSwipe) { trailing.buttons(row.id) }
        }
        .lumenReorderable(isReorderable, collection: collection)
    } else if let leading = swipes[.leading] {
        ForEach(rows) { row in
            VStack(spacing: 0) { content(row) }
                .swipeActions(edge: .leading, allowsFullSwipe: leading.allowsFullSwipe) { leading.buttons(row.id) }
        }
        .lumenReorderable(isReorderable, collection: collection)
    } else if let trailing = swipes[.trailing] {
        ForEach(rows) { row in
            VStack(spacing: 0) { content(row) }
                .swipeActions(edge: .trailing, allowsFullSwipe: trailing.allowsFullSwipe) { trailing.buttons(row.id) }
        }
        .lumenReorderable(isReorderable, collection: collection)
    } else {
        ForEach(rows) { row in VStack(spacing: 0) { content(row) } }
            .lumenReorderable(isReorderable, collection: collection)
    }
}

struct LumenRowSwipeContainer: ViewModifier {
    let isActive: Bool
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    func body(content: Content) -> some View {
        if isActive, !rendersOffscreen { content.swipeActionsContainer() } else { content }
    }
}
