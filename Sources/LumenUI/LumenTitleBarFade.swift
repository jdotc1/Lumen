import AppKit

/// Fades out what scrolls up behind a clear title bar, so the window's title never stands in the text.
///
/// macOS blurs scrolled content under a title bar with a background of its own. Lumen makes the title bar clear
/// where something has to show through it (`LumenNativeWindowChrome`), and macOS then leaves the content as it is.
/// Its hard scroll edge doesn't help: in a clear title bar it does nothing for a form, a list or a text editor.
///
/// Only the content fades. The background behind it stays, whoever draws it, so the strip has the column's color in
/// every theme. A scroll view that takes the title bar's height for its own content (`ignoresSafeArea`) has asked
/// to be seen there and is left alone.
@MainActor
enum LumenTitleBarFade {
    /// Above the title bar's lower edge, where no title reaches. Below it the content is whole, as it is at rest.
    nonisolated static let height: CGFloat = 6

    private static let faded = NSHashTable<NSView>.weakObjects()
    private static var observer: (any NSObjectProtocol)?

    /// AppKit says when a scroll view has scrolled or got another size, before it draws.
    static func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: nil, queue: nil) { note in
            guard Thread.isMainThread else { return }
            nonisolated(unsafe) let object = note.object
            MainActor.assumeIsolated {
                guard let clip = object as? NSClipView, let scroll = clip.superview as? NSScrollView, scroll.contentView === clip else { return }
                update(scroll)
            }
        }
    }

    /// After a change of the window's title bar.
    static func update(_ window: NSWindow) {
        func visit(_ view: NSView) {
            if let scroll = view as? NSScrollView { update(scroll) }
            view.subviews.forEach(visit)
        }
        window.contentView.map(visit)
    }

    private static func update(_ scroll: NSScrollView) {
        guard let content = scroll.documentView else { return }
        guard let edge = edge(over: content, in: scroll) else {
            if faded.contains(content) {
                faded.remove(content)
                if content.layer?.mask is Mask { content.layer?.mask = nil }
            }
            return
        }
        guard let layer = content.layer, layer.mask == nil || layer.mask is Mask else { return }
        let mask = layer.mask as? Mask ?? Mask()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        mask.show(below: edge, in: content.bounds, isFlipped: content.isFlipped)
        if layer.mask !== mask { layer.mask = mask }
        CATransaction.commit()
        faded.add(content)
    }

    /// The title bar's lower edge in the content's coordinates, if some of the content is above it.
    private static func edge(over content: NSView, in scroll: NSScrollView) -> CGFloat? {
        guard let window = scroll.window, window.styleMask.contains(.titled), window.titlebarAppearsTransparent,
              LumenNativeWindowChrome.setsUpTitleBar(of: window) else { return nil }
        let bar = window.contentLayoutRect.maxY, frame = scroll.convert(scroll.bounds, to: nil)
        // The scroll view reaches up behind the title bar and keeps its content clear of it.
        guard frame.minY < bar, frame.maxY - bar > 1, scroll.contentInsets.top > frame.maxY - bar - 1 else { return nil }
        let edge = content.convert(CGPoint(x: 0, y: bar), from: nil).y
        return (content.isFlipped ? edge - content.bounds.minY : content.bounds.maxY - edge) > 0.5 ? edge : nil
    }

    private final class Mask: CALayer {
        private let whole = CALayer(), fade = CAGradientLayer()

        override init() {
            super.init()
            whole.backgroundColor = .black
            fade.colors = [CGColor.clear, CGColor.black]
            addSublayer(whole)
            addSublayer(fade)
        }
        override init(layer: Any) { super.init(layer: layer) }
        required init?(coder: NSCoder) { nil }

        func show(below edge: CGFloat, in bounds: CGRect, isFlipped: Bool) {
            // Wider than the content: a shadow or a focus ring may reach past it.
            let x = bounds.minX - 100, width = bounds.width + 200, height = LumenTitleBarFade.height
            if isFlipped {
                whole.frame = CGRect(x: x, y: edge, width: width, height: max(0, bounds.maxY - edge) + 100)
                fade.frame = CGRect(x: x, y: edge - height, width: width, height: height)
            } else {
                whole.frame = CGRect(x: x, y: bounds.minY - 100, width: width, height: max(0, edge - bounds.minY) + 100)
                fade.frame = CGRect(x: x, y: edge, width: width, height: height)
            }
            fade.startPoint = CGPoint(x: 0.5, y: isFlipped ? 0 : 1)
            fade.endPoint = CGPoint(x: 0.5, y: isFlipped ? 1 : 0)
            frame = whole.frame.union(fade.frame)
            self.bounds = frame
        }
    }
}
