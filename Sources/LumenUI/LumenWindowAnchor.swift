import AppKit
import SwiftUI

/// Where a SwiftUI view sits in AppKit: a view the size of the one it backs, and through it the window.
@MainActor final class LumenWindowAnchor {
    /// For a request the window can't meet.
    static var beep: () -> Void = { NSSound.beep() }

    fileprivate(set) weak var view: NSView?

    /// Whether the view can be `width` wide, as it is or once its window has widened. It can't in full screen, nor
    /// past the width of the screen or the window's own maximum.
    func canBe(_ width: CGFloat) -> Bool {
        guard let view, view.window != nil else { return true }
        return view.bounds.width > width - 0.5 || frame(for: width) != nil
    }

    /// Widens the window until the view is `width` wide, if it can be.
    func widen(to width: CGFloat) {
        guard let frame = frame(for: width) else { return }
        view?.window?.setFrame(frame, display: true)
    }

    /// Makes the window taller until the view is `height` tall. Where that can't be, the window stays as it is.
    func heighten(to height: CGFloat) -> Bool {
        guard let view, let window = view.window else { return false }
        let before = window.frame
        // A view that shares its window's height with others takes a part of each step.
        for _ in 0..<8 {
            let missing = height - view.bounds.height
            guard missing > 0.5 else { return true }
            guard !LumenWindowMinimum.fillsScreen(window),
                  let frame = Self.heightened(window.frame, by: missing, within: LumenWindowGeometry.displayArea(window)),
                  frame.height <= window.maxSize.height else { break }
            window.setFrame(frame, display: true)
            window.contentView?.layoutSubtreeIfNeeded()
            if height - view.bounds.height > missing - 0.5 { break }
        }
        if height - view.bounds.height <= 0.5 { return true }
        window.setFrame(before, display: true)
        return false
    }

    /// `frame` made taller at its foot, moved up only as far as `screen` calls for, or `nil` when the screen
    /// isn't tall enough.
    static func heightened(_ frame: CGRect, by points: CGFloat, within screen: CGRect?) -> CGRect? {
        var taller = frame
        taller.size.height += points.rounded(.up)
        taller.origin.y = frame.maxY - taller.height
        guard let screen else { return taller }
        guard taller.height <= screen.height else { return nil }
        taller.origin.y = max(taller.minY, screen.minY)
        return taller
    }

    /// The wider frame the window needs; nil when it needs none or can't have it.
    private func frame(for width: CGFloat) -> CGRect? {
        guard let view, let window = view.window, view.bounds.width < width - 0.5, !LumenWindowMinimum.fillsScreen(window),
              let frame = Self.widened(window.frame, by: width - view.bounds.width, within: LumenWindowGeometry.displayArea(window))
        else { return nil }
        return frame.width <= window.maxSize.width ? frame : nil
    }

    /// `frame` made wider at its trailing edge, moved back only as far as `screen` calls for, or
    /// `nil` when the screen isn't wide enough.
    static func widened(_ frame: CGRect, by points: CGFloat, within screen: CGRect?) -> CGRect? {
        var wider = frame
        wider.size.width += points.rounded(.up)
        guard let screen else { return wider }
        guard wider.width <= screen.width else { return nil }
        wider.origin.x = min(frame.minX, max(screen.minX, screen.maxX - wider.width))
        return wider
    }
}

/// Put it behind the view `anchor` is to find. Offscreen renders have no window, and draw a
/// placeholder for a native view.
struct LumenWindowAnchorReader: View {
    let anchor: LumenWindowAnchor
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    var body: some View {
        if !rendersOffscreen { Bridge(anchor: anchor) }
    }

    private struct Bridge: NSViewRepresentable {
        let anchor: LumenWindowAnchor

        func makeNSView(context: Context) -> NSView {
            let view = PassThroughView()
            anchor.view = view
            return view
        }

        func updateNSView(_ view: NSView, context: Context) { anchor.view = view }
    }

    private final class PassThroughView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
