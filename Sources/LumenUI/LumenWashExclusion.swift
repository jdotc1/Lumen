import AppKit
import SwiftUI

/// Finds the split views an app nests inside a workspace window's own split, so the ambient wash can
/// leave them clean. The workspace tags its own split views (the column split and the content/bottom
/// split) through `LumenOwnSplitMarker`; any other split view found beneath them is nested.
@MainActor
enum LumenOwnSplits {
    private static var tagKey: UInt8 = 0
    private static var watchKey: UInt8 = 0
    static let taggedNotification = Notification.Name("LumenOwnSplitsTagged")
    /// Posted with a window when a split view or a sidebar column has come into it or left it, or the column has
    /// opened or closed. That can be at the end of an animation, when nothing else lays out.
    static let movedNotification = Notification.Name("LumenOwnSplitsMoved")

    static func isOwn(_ view: NSView) -> Bool {
        objc_getAssociatedObject(view, &tagKey) as? Bool == true
    }

    /// Tags every split view above `view` as the workspace's own.
    static func tagAncestors(of view: NSView) {
        var changed = false
        var current = view.superview
        while let ancestor = current {
            if ancestor is NSSplitView, !isOwn(ancestor) {
                objc_setAssociatedObject(ancestor, &tagKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                changed = true
            }
            current = ancestor.superview
        }
        if changed { NotificationCenter.default.post(name: taggedNotification, object: view.window) }
    }

    /// Has the windows told that `split` comes into and leaves, for as long as it lives. AppKit tells only when its
    /// panes get a new size, and SwiftUI lays a new split view out before it puts it into the window.
    static func watch(_ split: NSSplitView) {
        guard objc_getAssociatedObject(split, &watchKey) == nil else { return }
        objc_setAssociatedObject(split, &watchKey, LumenSplitWatch(split), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    static func moved(from old: NSWindow?, to new: NSWindow?) {
        for window in [old, new].compactMap(\.self) { NotificationCenter.default.post(name: movedNotification, object: window) }
    }

    /// The navigation split view below the title bar of `window`, if there is one. macOS gives such a view a
    /// title bar strip of its own while the window's title bar draws a background, and that strip blurs
    /// and fades whatever is at the top of the split view. A split view that reaches the window's top
    /// edge shares the window's own title bar and is left alone.
    static func navigationSplitBelowTitlebar(in window: NSWindow) -> NSSplitView? {
        func find(_ view: NSView) -> NSSplitView? {
            guard !view.isHidden else { return nil }
            if let split = view as? NSSplitView, isNavigation(split), split.bounds.width > 0, split.bounds.height > 0,
               split.convert(split.bounds, to: nil).maxY < window.frame.height - 1 { return split }
            for view in view.subviews { if let split = find(view) { return split } }
            return nil
        }
        return window.contentView.flatMap(find)
    }
    static func isNavigation(_ split: NSSplitView) -> Bool {
        split.isVertical && split.delegate is NSSplitViewController && !isOwn(split)
    }

    /// The outermost nested split views in `window`, as frames in `space`'s coordinates.
    static func nestedFrames(in window: NSWindow, relativeTo space: NSView) -> [CGRect] {
        guard let root = window.contentView else { return [] }
        var frames: [CGRect] = []
        func walk(_ view: NSView, insideOwn: Bool) {
            guard !view.isHiddenOrHasHiddenAncestor else { return }
            if let split = view as? NSSplitView {
                if isOwn(split) {
                    for child in split.subviews { walk(child, insideOwn: true) }
                    return
                }
                if insideOwn {
                    let rect = split.convert(split.bounds, to: space)
                    if rect.width > 0, rect.height > 0 {
                        frames.append(CGRect(x: rect.minX.rounded(), y: rect.minY.rounded(),
                                             width: rect.width.rounded(), height: rect.height.rounded()))
                    }
                    return
                }
            }
            for child in view.subviews { walk(child, insideOwn: insideOwn) }
        }
        walk(root, insideOwn: false)
        return frames
    }
}

@MainActor
private final class LumenSplitWatch {
    private weak var window: NSWindow?
    private var observation: NSKeyValueObservation?

    init(_ split: NSSplitView) {
        window = split.window
        observation = split.observe(\.window) { [weak self] split, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let old = self.window
                self.window = split.window
                LumenOwnSplits.moved(from: old, to: split.window)
            }
        }
    }
}

/// Placed in the workspace's content column: tags the split views that contain it.
struct LumenOwnSplitMarker: NSViewRepresentable {
    func makeNSView(context: Context) -> LumenOwnSplitMarkerView { LumenOwnSplitMarkerView() }
    func updateNSView(_ view: LumenOwnSplitMarkerView, context: Context) { view.tag() }
}

@MainActor
final class LumenOwnSplitMarkerView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); tag() }
    override func layout() { super.layout(); tag() }
    func tag() { if window != nil { LumenOwnSplits.tagAncestors(of: self) } }
}

extension View {
    /// Marks the split views around this view as the workspace's own, so the ambient wash treats any
    /// split nested inside them as app content.
    func lumenMarksOwnSplits() -> some View { background { LumenOwnSplitMarker().frame(width: 0, height: 0) } }
}

/// Reports the nested split frames in the wash overlay's own coordinate space, only when they change.
struct LumenWashExclusionLocator: NSViewRepresentable {
    let onChange: ([CGRect]) -> Void
    func makeNSView(context: Context) -> LumenWashExclusionLocatorView { LumenWashExclusionLocatorView() }
    func updateNSView(_ view: LumenWashExclusionLocatorView, context: Context) {
        view.onChange = onChange
        view.scheduleScan()
    }
}

@MainActor
final class LumenWashExclusionLocatorView: LumenNonpaintingReportView {
    var onChange: (([CGRect]) -> Void)?
    private var last: [CGRect] = []
    private var scanPending = false
    private var observers: [NSObjectProtocol] = []

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        guard let window else { return }
        window.contentView?.postsFrameChangedNotifications = true
        let center = NotificationCenter.default
        let names: [(Notification.Name, AnyObject?)] = [
            (NSSplitView.didResizeSubviewsNotification, nil),
            (NSWindow.didResizeNotification, window),
            (NSView.frameDidChangeNotification, window.contentView),
            (LumenOwnSplits.taggedNotification, window),
            (LumenOwnSplits.movedNotification, window),
        ]
        for (name, object) in names {
            observers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleScan() }
            })
        }
        scheduleScan()
    }

    override func layout() { super.layout(); scheduleScan() }

    func scheduleScan() {
        guard !scanPending else { return }
        scanPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.scanPending = false
            self.scan()
        }
    }

    func scan() {
        guard let window else { return }
        let frames = LumenOwnSplits.nestedFrames(in: window, relativeTo: self)
        guard frames != last else { return }
        last = frames
        onChange?(frames)
    }

    isolated deinit { observers.forEach(NotificationCenter.default.removeObserver) }
}
