import AppKit
import SwiftUI
import LumenTokens

// Selecting, opening and right-clicking rows, for every list of rows an app gives Lumen (`LumenTable`,
// `LumenOutline`): one place decides what a click does, so all of them behave as macOS's own lists do.

/// What a click does to a list's selection when several rows can be selected.
enum LumenRowClick: Sendable {
    /// Selects the row alone.
    case plain
    /// ⌘: adds the row, or takes it out.
    case toggle
    /// ⇧: selects everything from the anchor to the row, in place of the last such range.
    case extend
}

/// The selection of a list with several selected rows, by the rules of macOS's own tables (measured on
/// `NSTableView`, macOS 27.4; `LumenRowSelectionTests` has every measured case).
struct LumenRowSelection<ID: Hashable> {
    private(set) var selected: Set<ID> = []
    /// Where the next ⇧-click's range starts.
    private var anchor: ID?
    /// What the last ⇧-click selected. The next one takes it back before it selects its own range.
    private var range: Set<ID> = []

    /// Takes over a selection the app has set. The anchor and the last range belonged to the old one.
    mutating func adopt(_ selected: Set<ID>) {
        guard selected != self.selected else { return }
        self.selected = selected
        anchor = nil
        range = []
    }

    mutating func clear() {
        selected = []
        anchor = nil
        range = []
    }

    /// A row that is gone from the list leaves the selection with the next click, so nothing a person
    /// can't see is ever part of what they selected.
    ///
    /// - Parameter order: every row's id, from the first row to the last.
    mutating func click(_ id: ID, _ click: LumenRowClick, in order: [ID]) {
        if click != .plain, !selected.isEmpty { selected.formIntersection(order) }
        switch click {
        case .plain:
            selected = [id]
            anchor = id
            range = []
        case .toggle:
            range = []
            if selected.insert(id).inserted {
                anchor = id
            } else {
                selected.remove(id)
                // The next selected row takes over, else the last one before.
                let place = order.firstIndex(of: id) ?? order.endIndex
                anchor = order[place...].first(where: selected.contains) ?? order[..<place].last(where: selected.contains)
            }
        case .extend:
            guard let end = order.firstIndex(of: id) else { return }
            let start = anchor.flatMap { selected.contains($0) ? order.firstIndex(of: $0) : nil }
                ?? order.lastIndex(where: selected.contains) ?? order.startIndex
            guard order.indices.contains(start) else { return }
            let new = Set(order[min(start, end)...max(start, end)])
            selected = selected.subtracting(range).union(new)
            anchor = order[start]
            range = new
        }
    }
}

/// A list's selection, whichever way the app keeps it: one row's id, or a set of them.
struct LumenListSelection<ID: Hashable>: DynamicProperty {
    @Binding private var one: ID?
    @Binding private var several: Set<ID>
    let allowsSeveral: Bool

    init(_ one: Binding<ID?>) {
        _one = one
        _several = .constant([])
        allowsSeveral = false
    }

    init(_ several: Binding<Set<ID>>) {
        _one = .constant(nil)
        _several = several
        allowsSeveral = true
    }

    var ids: Set<ID> { allowsSeveral ? several : one.map { [$0] } ?? [] }

    func contains(_ id: ID) -> Bool { allowsSeveral ? several.contains(id) : one == id }

    func write(_ ids: Set<ID>) {
        if allowsSeveral { several = ids } else { one = ids.first }
    }
}

/// What a list does with its rows beyond selecting them.
struct LumenRowActions<ID: Hashable> {
    /// A double-click: the clicked row, or every selected row when it is one of them.
    var open: ((Set<ID>) -> Void)?
    /// A double-click where nothing opens: a group opens or closes.
    var toggle: ((ID) -> Void)?
    /// A right-click's menu, for the same rows `open` gets.
    var menu: ((Set<ID>) -> AnyView)?
    /// The buttons under a swipe, for the swiped row.
    var swipes: [HorizontalEdge: LumenRowSwipe<ID>] = [:]
}

/// Something to do in a moment, unless it is called off first. Runs where it was started: the main thread.
private final class LumenDelay: NSObject {
    private var action: (() -> Void)?
    var isRunning: Bool { action != nil }

    func start(after interval: TimeInterval, _ action: @escaping () -> Void) {
        cancel()
        self.action = action
        perform(#selector(fire), with: nil, afterDelay: interval, inModes: [.common])
    }

    func cancel() {
        guard isRunning else { return }
        action = nil
        NSObject.cancelPreviousPerformRequests(withTarget: self)
    }

    @objc private func fire() {
        let action = action
        self.action = nil
        action?()
    }
}

/// What a list remembers between clicks. It never causes a redraw: only the app's selection does.
/// Belongs to its list's view, and so to the main thread.
final class LumenRowClicks<ID: Hashable> {
    /// How far the second click of a double-click may be from the first.
    static var reach: CGFloat { 6 }

    /// The list's rows now, from the first to the last.
    var order: () -> [ID] = { [] }
    private var memory = LumenRowSelection<ID>()
    /// `several` is what was selected before the wait below ended.
    private var last: (id: ID, place: CGPoint, time: TimeInterval, several: Set<ID>?)?
    private var opensMenu = false
    private let waiting = LumenDelay()

    /// A click on one of several selected rows leaves them selected for as long as a second click would
    /// still open them all, as macOS's lists do. Every other event ends that wait.
    var isWaiting: Bool { waiting.isRunning }

    func forget() {
        waiting.cancel()
        last = nil
    }

    /// The selected rows when `id` is one of them, else the row alone. Never a row that is gone.
    func targets(_ id: ID, _ selection: LumenListSelection<ID>) -> Set<ID> {
        guard selection.contains(id) else { return [id] }
        let selected = selection.ids
        return selected.count > 1 ? selected.intersection(order()) : selected
    }

    /// When the mouse button was used, not when the app got round to it: a busy main thread hands over the second
    /// click of a double-click late. An event that an earlier click had already, or one that isn't a click (a tap
    /// that comes from somewhere else), says nothing about the time.
    static func time(of event: NSEvent?, after last: TimeInterval?, now: TimeInterval) -> TimeInterval {
        guard let event, event.type == .leftMouseUp || event.type == .leftMouseDown,
              event.timestamp > last ?? 0, event.timestamp <= now else { return now }
        return event.timestamp
    }

    func click(_ id: ID, at place: CGPoint, event: NSEvent? = nil, time: TimeInterval = ProcessInfo.processInfo.systemUptime,
               interval: TimeInterval, selection: LumenListSelection<ID>, actions: LumenRowActions<ID>) {
        if opensMenu { return opensMenu = false }   // a Control-click, which opened the menu
        let previous = last, time = Self.time(of: event, after: last?.time, now: time)
        forget()
        if let previous, previous.id == id, time - previous.time <= interval,
           hypot(place.x - previous.place.x, place.y - previous.place.y) <= Self.reach {
            // The wait ended before this click was handed over, though it came in time.
            if let several = previous.several, selection.ids == [id] { selection.write(several) }
            if !selection.contains(id) { apply(id, .plain, to: selection) }
            if let open = actions.open { return open(targets(id, selection)) }
            if let toggle = actions.toggle { return toggle(id) }
        }
        last = (id, place, time, nil)
        let selected = selection.ids
        guard selected.count > 1, selected.contains(id), actions.open != nil else {
            return apply(id, .plain, to: selection)
        }
        waiting.start(after: interval) { [weak self] in
            guard let self else { return }
            guard selection.ids == selected, order().contains(id) else { return }
            apply(id, .plain, to: selection)
            last?.several = selected
        }
    }

    /// A ⌘-click or a ⇧-click.
    func click(_ id: ID, _ click: LumenRowClick, selection: LumenListSelection<ID>) {
        forget()
        apply(id, click, to: selection)
    }

    /// The mouse button that opens the menu went down: a row that isn't selected is, before the menu shows.
    func pressForMenu(_ id: ID, control: Bool, selection: LumenListSelection<ID>) {
        forget()
        opensMenu = control
        if !selection.contains(id) { apply(id, .plain, to: selection) }
    }

    /// An ordinary press, so what a Control-click left behind doesn't swallow the click it starts.
    func press() { opensMenu = false }

    /// A click below the last row.
    func clear(_ selection: LumenListSelection<ID>) {
        forget()
        memory.clear()
        if !selection.ids.isEmpty { selection.write([]) }
    }

    private func apply(_ id: ID, _ click: LumenRowClick, to selection: LumenListSelection<ID>) {
        memory.adopt(selection.ids)
        memory.click(id, click, in: click == .plain ? [] : order())
        selection.write(memory.selected)
    }
}

/// A row's clicks. Belongs on the whole row, edge to edge: there is no place between two rows that
/// belongs to neither.
struct LumenRowInteraction<ID: Hashable>: ViewModifier {
    let id: ID
    let selection: LumenListSelection<ID>
    let clicks: LumenRowClicks<ID>
    let actions: LumenRowActions<ID>
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        taps(content.contentShape(.rect))
            .onTapGesture(coordinateSpace: .local) { place in
                clicks.click(id, at: place, event: NSApp.currentEvent, interval: NSEvent.doubleClickInterval, selection: selection, actions: actions)
            }
            .modifier(LumenRowMenuModifier(id: id, selection: selection, clicks: clicks, menu: actions.menu, isEnabled: isEnabled))
    }

    /// Inside the plain tap, so ⌘ and ⇧ go before it, and at the usual priority, so a control or a
    /// gesture in a cell goes before all of them.
    @ViewBuilder private func taps(_ row: some View) -> some View {
        if selection.allowsSeveral {
            row
                .gesture(TapGesture().modifiers(.command).onEnded { clicks.click(id, .toggle, selection: selection) })
                .gesture(TapGesture().modifiers(.shift).onEnded { clicks.click(id, .extend, selection: selection) })
        } else {
            row
        }
    }
}

private struct LumenRowMenuModifier<ID: Hashable>: ViewModifier {
    let id: ID
    let selection: LumenListSelection<ID>
    let clicks: LumenRowClicks<ID>
    let menu: ((Set<ID>) -> AnyView)?
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if let menu {
            content
                .contextMenu { LumenRowMenu(id: id, selection: selection, clicks: clicks, menu: menu) }
                .gesture(LumenMenuPress(
                    onPress: { control in if isEnabled { clicks.pressForMenu(id, control: control, selection: selection) } },
                    onOrdinaryPress: { clicks.press() }))
        } else {
            content
        }
    }
}

/// A view of its own, so the app's menu and the rows it is for are worked out when the menu opens. In the
/// `contextMenu` closure itself they would be with every redraw of every row.
private struct LumenRowMenu<ID: Hashable>: View {
    let id: ID
    let selection: LumenListSelection<ID>
    let clicks: LumenRowClicks<ID>
    let menu: (Set<ID>) -> AnyView

    var body: some View { menu(clicks.targets(id, selection)) }
}

/// Tells of the press that opens a context menu, before AppKit asks for the menu.
private struct LumenMenuPress: NSGestureRecognizerRepresentable {
    let onPress: (_ control: Bool) -> Void
    let onOrdinaryPress: () -> Void

    func makeNSGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.delaysPrimaryMouseButtonEvents = false
        return recognizer
    }

    func updateNSGestureRecognizer(_ recognizer: Recognizer, context: Context) {
        recognizer.onPress = onPress
        recognizer.onOrdinaryPress = onOrdinaryPress
    }

    /// Fails at once: it only listens, and leaves the click to everyone else.
    final class Recognizer: NSGestureRecognizer {
        var onPress: ((Bool) -> Void)?
        var onOrdinaryPress: (() -> Void)?

        override func rightMouseDown(with event: NSEvent) {
            onPress?(false)
            state = .failed
        }

        override func mouseDown(with event: NSEvent) {
            if event.modifierFlags.contains(.control) { onPress?(true) } else { onOrdinaryPress?() }
            state = .failed
        }
    }
}

/// The room below a list's last row: a click there selects nothing. `isActive` must not change while the list
/// lives: its rows would start anew. A disabled list needs nothing here, for its clicks don't arrive.
struct LumenClickBelowRows: ViewModifier {
    let isActive: Bool
    let clear: () -> Void

    func body(content: Content) -> some View {
        if isActive { content.contentShape(.rect).onTapGesture(perform: clear) } else { content }
    }
}

/// Which selected rows touch: neighbours draw as one block, with corners only at its ends.
struct LumenSelectionBlocks<ID: Hashable> {
    private(set) var joinsAbove: Set<ID> = []
    private(set) var joinsBelow: Set<ID> = []
    /// Rows whose line above gives way: next to a selection, which already separates its row.
    private(set) var hidesLine: Set<ID> = []
    /// How many of the selected rows are in the list.
    private(set) var count = 0

    /// The rows of `held` are on the move: the lines of the others are as if those were gone.
    init(_ selected: Set<ID>, held: Set<ID> = [], in order: some Sequence<ID>) {
        guard !selected.isEmpty else { return }
        var previous: ID?, last: ID?   // the row above, and the last one that is not on the move
        for id in order {
            let isSelected = selected.contains(id), isHeld = held.contains(id)
            if let above = isHeld ? previous : last, isSelected || selected.contains(above) { hidesLine.insert(id) }
            if !isHeld { last = id }
            if let previous, isSelected || selected.contains(previous) {
                if isSelected, selected.contains(previous) {
                    joinsAbove.insert(id)
                    joinsBelow.insert(previous)
                }
            }
            if isSelected { count += 1 } else if count == selected.count, !isHeld { return }
            previous = id
        }
    }
}
