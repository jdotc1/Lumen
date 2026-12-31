import AppKit

/// What each Lumen view on one window needs from it.
///
/// A view that leaves keeps its say for two more turns of the main queue. SwiftUI replaces a view by adding the
/// new one, which reports a turn later, and taking the old one out: the window must not change in between.
@MainActor
final class LumenWindowNeeds<Need> {
    private var needs: [ObjectIdentifier: Need] = [:]
    private var leaving: Set<ObjectIdentifier> = []

    var all: [Need] { Array(needs.values) }

    func set(_ need: Need, for view: AnyObject) {
        needs[ObjectIdentifier(view)] = need
        leaving.remove(ObjectIdentifier(view))
    }

    /// `left` runs once the view's need is gone, and never if the view comes back before that.
    func remove(_ view: AnyObject, then left: @escaping @MainActor () -> Void) {
        let view = ObjectIdentifier(view)
        guard needs[view] != nil, leaving.insert(view).inserted else { return }
        DispatchQueue.main.async {
            DispatchQueue.main.async { [self] in
                guard leaving.remove(view) != nil else { return }
                needs[view] = nil
                left()
            }
        }
    }
}

/// Keeps a window large enough for the Lumen roots in it. One per window, shared by all of them.
///
/// Each root says how large the window's frame has to be for its content. Nobody can drag the window smaller than
/// the largest of those, and a window that is short of it grows. A display too small for the content is no reason
/// to hold a window open, so no side has to be longer than the display's.
///
/// The limit is the window's own `minSize`, and the app and SwiftUI set that too. On each side the larger number
/// holds, theirs or the content's, and theirs comes back as soon as the content needs no more. A constraint on the
/// window's frame view would leave their number alone, but it switches the whole window to Auto Layout, where
/// SwiftUI crashes when a sidebar opens beside another split view.
@MainActor
package final class LumenWindowMinimum: NSObject {
    struct Need: Equatable {
        /// The frame the content needs; zero on a side where it asks for nothing.
        var frame = CGSize.zero
        /// Whether the root's layout has caught up with its window. Its numbers are on their way until then.
        var settled = true
    }

    /// Posted for a window once `display` is another one.
    static let displayDidChange = Notification.Name("LumenWindowMinimumDisplayDidChange")
    /// Whether a mouse button is held anywhere.
    static var mouseIsDown: () -> Bool = { NSEvent.pressedMouseButtons != 0 }
    /// How long a full screen change can take. AppKit tells only the window's delegate when one fails.
    static var longestFullScreenChange: TimeInterval = 3

    private static let windows = NSMapTable<NSWindow, LumenWindowMinimum>.weakToStrongObjects()

    static func of(_ window: NSWindow) -> LumenWindowMinimum {
        if let minimum = windows.object(forKey: window) { return minimum }
        let minimum = LumenWindowMinimum(window)
        windows.setObject(minimum, forKey: window)
        return minimum
    }

    /// The frame that the roots in `window` need, as far as its display allows.
    package static func need(of window: NSWindow) -> CGSize { windows.object(forKey: window)?.need ?? .zero }

    /// The smallest frame that the app or SwiftUI asked for, whatever the content needs.
    static func own(of window: NSWindow) -> CGSize { windows.object(forKey: window)?.ownFrame(window) ?? window.minSize }

    /// Takes the view's need back. The limit goes with the last one.
    static func remove(_ view: AnyObject, from window: NSWindow?) {
        guard let window, let minimum = windows.object(forKey: window) else { return }
        minimum.needs.remove(view) { [weak minimum] in minimum?.viewLeft() }
    }

    /// In full screen, or on the way in or out. The title bar band is gone there, and the frame is AppKit's.
    static func fillsScreen(_ window: NSWindow) -> Bool {
        window.styleMask.contains(.fullScreen) || windows.object(forKey: window)?.fullScreenChange != nil
    }

    private weak var window: NSWindow?
    private let needs = LumenWindowNeeds<Need>()
    /// What the content needs, whatever the display.
    private var needed = CGSize.zero
    /// As much of that as the display can show.
    private var need = CGSize.zero
    /// The part of its display the window can use; nil without a display.
    private(set) var display: CGRect?
    /// The window can't have all the room its content needs on this display.
    var exceedsDisplay: Bool { need != needed }

    /// The minimum as the app or SwiftUI set it, and whether they set `contentMinSize`, as SwiftUI does, or `minSize`:
    /// AppKit moves the two with the title bar in different ways. Nil until Lumen has met it.
    private var own: (size: CGSize, isContent: Bool)?
    /// The sides on which the window has Lumen's number.
    private var held = (width: false, height: false)
    /// Every number of Lumen's that the app could have read, with the window's own at that time.
    private var ownWidths: [CGFloat: CGFloat] = [:]
    private var ownHeights: [CGFloat: (value: CGFloat, isContent: Bool)] = [:]
    /// While Lumen sets the minimum, how many such changes are under way. The first is Lumen's, and whoever hears of it
    /// can make another.
    private var changesUnderWay: Int?

    /// The need the window has already had the chance to meet. It grows only for more than this, so a smaller
    /// frame that the app sets on purpose stays.
    private var met = CGSize.zero
    private var growth: DispatchWorkItem?
    private var growingTo: CGSize?
    private var release: DispatchWorkItem?
    private var fullScreenChange: DispatchWorkItem?
    private var observations: [NSKeyValueObservation] = []

    private init(_ window: NSWindow) {
        self.window = window
        super.init()
        observations = [
            window.observe(\.isVisible) { [weak self] _, _ in MainActor.assumeIsolated { self?.grow() } },
            window.observe(\.minSize, options: .prior) { [weak self] _, change in
                let before = change.isPrior
                MainActor.assumeIsolated { self?.minimumChanges(asContent: false, before: before) }
            },
            window.observe(\.contentMinSize, options: .prior) { [weak self] _, change in
                let before = change.isPrior
                MainActor.assumeIsolated { self?.minimumChanges(asContent: true, before: before) }
            },
        ]
        let center = NotificationCenter.default
        for (name, action) in [
            (NSWindow.didResizeNotification, #selector(hold)),
            (NSWindow.didChangeScreenNotification, #selector(update)),
            (NSWindow.didEndLiveResizeNotification, #selector(update)),
            (NSWindow.willEnterFullScreenNotification, #selector(fullScreenWillChange)),
            (NSWindow.willExitFullScreenNotification, #selector(fullScreenWillChange)),
            (NSWindow.didEnterFullScreenNotification, #selector(fullScreenChanged)),
            (NSWindow.didExitFullScreenNotification, #selector(fullScreenChanged)),
        ] {
            center.addObserver(self, selector: action, name: name, object: window)
        }
        center.addObserver(self, selector: #selector(update), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func set(_ need: Need, for view: AnyObject) {
        needs.set(need, for: view)
        update()
    }

    private func viewLeft() {
        guard needs.all.isEmpty else { return update() }
        stopGrowing()
        release?.cancel()
        fullScreenChange?.cancel()
        giveBack()
        observations = []
        NotificationCenter.default.removeObserver(self)
        if let window { Self.windows.removeObject(forKey: window) }
    }

    /// Whether a person can't make the window smaller than `size`.
    func holds(_ size: CGSize) -> Bool {
        guard let window else { return false }
        return window.minSize.width > size.width - 0.5 && window.minSize.height > size.height - 0.5
    }

    @objc private func update() {
        guard let window else { return }
        let area = LumenWindowGeometry.displayArea(window), known = display
        if area != known {
            // Someone who drags a window to another display still holds it when it gets there. Room for all of
            // its content would resize it in their hand.
            if known != nil, Self.mouseIsDown() { waitForRelease() } else { display = area }
        }
        // A root that takes another's place never shows in the window: the need goes up for what has settled, and
        // down once everything has.
        let all = needs.all, settled = all.filter(\.settled)
        let now = settled.reduce(CGSize.zero) { $0.covering($1.frame) }
        needed = settled.count == all.count ? now : needed.covering(now)
        need = needed.limited(to: display?.size)
        // What a window needs in full screen says nothing about its own frame.
        if settled.count == all.count, !Self.fillsScreen(window) { met = met.limited(to: need) }
        hold()
        grow()
        if display != known { NotificationCenter.default.post(name: Self.displayDidChange, object: window) }
    }

    // MARK: The limit

    /// Sets the limit to what the content needs, but never above what the window has. AppKit brings a window that is
    /// under its minimum up to it at the next step of a drag, which would resize it in someone's hand. In full screen
    /// the minimum stays as it was, for the way back.
    @objc private func hold() {
        guard let window, !Self.fillsScreen(window) else { return }
        let theirs = ownFrame(window), limit = need.limited(to: window.frame.size)
        let more = (width: limit.width > theirs.width + 0.5, height: limit.height > theirs.height + 0.5)
        guard more.width || more.height else { return giveBack() }
        let size = CGSize(width: more.width ? Self.marked(limit.width) : theirs.width,
                          height: more.height ? Self.marked(limit.height) : theirs.height)
        // How a number was set that is older than this can't be told. As `minSize` it outlasts Lumen's own setup.
        if own == nil { takeOver(asContent: false) }
        held = more
        if window.minSize != size {
            change { $0.minSize = CGSize(width: size.width, height: size.height - Self.added(to: $0)) }
        }
        remember()
    }

    /// The content needs no more than the app or SwiftUI asked for.
    private func giveBack() {
        guard held.width || held.height, let own else { return }
        held = (false, false)
        change { if own.isContent { $0.contentMinSize = own.size } else { $0.minSize = own.size } }
    }

    /// A whole number of points less a millionth. That is gone in any frame, and tells Lumen's number from the same
    /// number set by the app.
    private static func marked(_ length: CGFloat) -> CGFloat { (length - 0.01).rounded(.up) - 1 / 1_048_576 }

    /// What AppKit adds to a height set as `minSize`: as much as a toolbar, window tabs or an accessory make the title
    /// bar taller than a plain one.
    private static func added(to window: NSWindow) -> CGFloat {
        let mask = window.styleMask.subtracting([.fullSizeContentView, .fullScreen])
        let plain = NSWindow.frameRect(forContentRect: .zero, styleMask: mask).height
        return max(0, window.frame.height - window.contentLayoutRect.height - plain)
    }

    private func ownFrame(_ window: NSWindow) -> CGSize {
        guard held.width || held.height, let own else { return window.minSize }
        guard !own.isContent else { return window.frameRect(forContentRect: CGRect(origin: .zero, size: own.size)).size }
        return CGSize(width: own.size.width, height: own.size.height + Self.added(to: window))
    }

    private func change(_ set: (NSWindow) -> Void) {
        guard let window else { return }
        let outer = changesUnderWay
        changesUnderWay = 0
        set(window)
        changesUnderWay = outer
    }

    /// Whoever else sets the minimum gets the limit back at once. SwiftUI sets it on every update of a hosting view that
    /// is the content view, but never in answer to Lumen.
    private func minimumChanges(asContent: Bool, before: Bool) {
        guard let changes = changesUnderWay else {
            if before { return remember() }
            takeOver(asContent: asContent)
            return hold()
        }
        if before {
            changesUnderWay = changes + 1
        } else if changes > 1 {
            // An app that sets its own as soon as it hears of Lumen's has the last word. Answered every time, neither would.
            changesUnderWay = changes - 1
            takeOver(asContent: asContent)
        }
    }

    /// Keeps what the app or SwiftUI has set. An app that changes one side reads both and sets both, and one that fixed
    /// the window's size for a while sets what it read before: Lumen's number says nothing about what the app wants.
    private func takeOver(asContent: Bool) {
        guard let window else { return }
        var size = asContent ? window.contentMinSize : window.minSize
        if !asContent { size.height -= Self.added(to: window) }
        let width = ownWidths[size.width], height = ownHeights[size.height]
        held = (width != nil, height != nil)
        own = (CGSize(width: width ?? size.width, height: height?.value ?? size.height), height?.isContent ?? asContent)
    }

    private func remember() {
        guard let window, let own else { return }
        if held.width { ownWidths[window.minSize.width] = own.size.width }
        guard held.height else { return }
        for height in [window.minSize.height, window.contentMinSize.height] { ownHeights[height] = (own.size.height, own.isContent) }
    }

    // MARK: Growing

    /// Brings a window that is short of its content up to it, once for each time the content needs more. SwiftUI
    /// does this too where its hosting view sizes the window, for the needs it knows of.
    private func grow() {
        guard let window, mayGrow(window) else { return stopGrowing() }
        guard Self.grown(window.frame, to: need, beyond: met, within: display) != nil else {
            met = met.covering(need)
            return stopGrowing()
        }
        guard growingTo != need else { return }
        stopGrowing()
        growingTo = need
        let work = DispatchWorkItem { [weak self] in self?.growNow() }
        growth = work
        // A moment, so that a layout still settling is measured once.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: work)
    }

    private func mayGrow(_ window: NSWindow) -> Bool {
        window.isVisible && !window.inLiveResize && !Self.fillsScreen(window)
    }

    private func growNow() {
        stopGrowing()
        guard let window, mayGrow(window) else { return }
        guard !Self.mouseIsDown() else { return waitForRelease() }
        let frame = Self.grown(window.frame, to: need, beyond: met, within: display)
        met = met.covering(need)
        if let frame { window.setFrame(frame, display: true) }
    }

    private func stopGrowing() {
        growth?.cancel()
        growth = nil
        growingTo = nil
    }

    /// What a held mouse button puts off comes once it is up. AppKit tells nobody when that is.
    private func waitForRelease() {
        release?.cancel()
        let retry = DispatchWorkItem { [weak self] in self?.update() }
        release = retry
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: retry)
    }

    /// `frame` with room for `minimum` on the sides where the minimum went up past `met`, or nil if none of them
    /// is short. The top left corner stays where it is unless the window would leave `display`.
    static func grown(_ frame: CGRect, to minimum: CGSize, beyond met: CGSize, within display: CGRect?) -> CGRect? {
        var grown = frame
        if minimum.width > met.width + 0.5, frame.width < minimum.width - 0.5 {
            grown.size.width = minimum.width
            if let display { grown.origin.x = max(display.minX, min(frame.minX, display.maxX - minimum.width)) }
        }
        if minimum.height > met.height + 0.5, frame.height < minimum.height - 0.5 {
            grown.size.height = minimum.height
            grown.origin.y = frame.maxY - minimum.height
            if let display { grown.origin.y = max(display.minY, min(grown.origin.y, display.maxY - minimum.height)) }
        }
        return grown == frame ? nil : grown
    }

    // MARK: Full screen

    /// AppKit moves the window itself until the change is over.
    @objc private func fullScreenWillChange() {
        fullScreenChange?.cancel()
        let limit = DispatchWorkItem { [weak self] in self?.fullScreenChanged() }
        fullScreenChange = limit
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.longestFullScreenChange, execute: limit)
        stopGrowing()
    }

    @objc private func fullScreenChanged() {
        fullScreenChange?.cancel()
        fullScreenChange = nil
        update()
    }
}

extension CGSize {
    static let unbounded = CGSize(width: CGFloat.infinity, height: .infinity)
    /// Large enough for both.
    func covering(_ other: CGSize) -> CGSize { CGSize(width: max(width, other.width), height: max(height, other.height)) }
    func limited(to other: CGSize?) -> CGSize {
        guard let other else { return self }
        return CGSize(width: min(width, other.width), height: min(height, other.height))
    }
}
