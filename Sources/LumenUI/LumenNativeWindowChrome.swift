import AppKit
import SwiftUI

public extension View {
    /// Keeps the two-row toolbar of a window that needs one. Apply it outside the palette root.
    /// Full-height content stays on.
    func lumenPreservesExpandedToolbar(_ preserves: Bool) -> some View {
        environment(\.lumenPreservesExpandedToolbar, preserves)
    }

    /// Leaves the window's frame alone while Lumen sets up its title bar. For an app that saves its windows' frames
    /// and sets them itself; frames that AppKit saves under an autosave name stay without it. Otherwise the content
    /// keeps its height as the title bar changes, and a window that is saved after that can come back a little taller
    /// or shorter each time. The frame is the window's `frame`, not AppKit's text for one. Apply it outside the palette
    /// root, with whether the window got a saved frame.
    func lumenKeepsWindowFrame(_ keeps: Bool = true) -> some View {
        environment(\.lumenKeepsWindowFrame, keeps)
    }
}

extension EnvironmentValues {
    @Entry var lumenPreservesExpandedToolbar = false
    @Entry var lumenKeepsWindowFrame = false
    @Entry var lumenSettingsWindow = false
    @Entry var lumenIsSettingsWindow = false
    @Entry var lumenHasNativeSidebar = false
    /// Whether `lumenWindowChrome()` colors the title bar above this view.
    @Entry var lumenPaintsTitleBar = false
}

struct LumenSettingsRootKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct LumenWindowPaint: Equatable {
    var glow = false
    var forcedBand = false
}

struct LumenWindowPaintKey: PreferenceKey {
    static let defaultValue = LumenWindowPaint()
    static func reduce(value: inout LumenWindowPaint, nextValue: () -> LumenWindowPaint) {
        let next = nextValue()
        value.glow = value.glow || next.glow
        value.forcedBand = value.forcedBand || next.forcedBand
    }
}

/// How high up the color of a top bar reaches, the highest one where there are several (global coordinates).
struct LumenTitleBarPaintKey: PreferenceKey {
    static let defaultValue = CGFloat.infinity
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
}

extension GeometryProxy {
    /// For `LumenTitleBarPaintKey`: the color fills the safe area above the bar. A bar without one, or in a page that
    /// scrolls, isn't the window's, wherever it is at the moment.
    var lumenTitleBarPaintTop: CGFloat {
        safeAreaInsets.top > 0.5 && bounds(of: .scrollView) == nil ? frame(in: .global).minY - safeAreaInsets.top : .infinity
    }
}

/// Sets up a window's title bar and toolbar for the Lumen roots in it. One per window, shared by all of them.
///
/// What the app sets there, before or later, is what the window returns to once the last root has left. Until
/// then it stands too, except where a root needs something else. A window that the app has taken the title bar
/// from is the app's alone until it has one again.
@MainActor
final class LumenNativeWindowChrome {
    struct Need: Equatable {
        /// The app's own two-row toolbar (`lumenPreservesExpandedToolbar`).
        var preservesExpanded = false
        /// The app has given the window a frame that it saved (`lumenKeepsWindowFrame`).
        var keepsFrame = false
        /// A native sidebar, whose material reaches up behind the title bar.
        var hasNativeSidebar = false
        /// A navigation split view below the title bar, which an opaque title bar would cover with a strip of
        /// its own (`LumenOwnSplits.navigationSplitBelowTitlebar`).
        var hasNavigationSplit = false
        /// A top bar of Lumen's, whose color reaches up behind the title bar (`LumenTitleBarPaintKey`).
        var paintsTitleBar = false
        /// A Settings root (scene identity, scene marker or the stock scaffold). Settings always uses one unified
        /// row: the Settings scene's own `.preference` default is not an application's request for an expanded
        /// toolbar, so the opt-out never applies there.
        var settings = false

        /// Whether something behind the title bar has to show through it.
        var clearsTitleBar: Bool { hasNativeSidebar || hasNavigationSplit || paintsTitleBar }
    }

    private static let windows = NSMapTable<NSWindow, LumenNativeWindowChrome>.weakToStrongObjects()

    static func of(_ window: NSWindow) -> LumenNativeWindowChrome {
        if let chrome = windows.object(forKey: window) { return chrome }
        let chrome = LumenNativeWindowChrome(window)
        windows.setObject(chrome, forKey: window)
        LumenTitleBarFade.start()
        return chrome
    }

    /// Whether a Lumen root in the window has a say in its title bar.
    static func setsUpTitleBar(of window: NSWindow) -> Bool { windows.object(forKey: window)?.needs.all.isEmpty == false }

    /// Takes the view's need back. The last one out leaves the window as the app has it.
    static func remove(_ view: AnyObject, from window: NSWindow?) {
        guard let window, let chrome = windows.object(forKey: window) else { return }
        chrome.needs.remove(view) { [weak chrome] in chrome?.viewLeft() }
    }

    /// Whether Lumen sets this window up: its title bar, its toolbar, its size. It does for a titled window of
    /// its own. A sheet, a popover or a menu bar panel belongs to whoever presents it, and what another window
    /// presents may be about to become a sheet: nothing is certain until it shows.
    ///
    /// - Parameter scope: the scope that the views asking for it are in.
    static func setsUp(_ window: NSWindow, for scope: LumenWindowRootScope?) -> Bool {
        window.styleMask.contains(.titled) && window.sheetParent == nil
            && (window.isVisible || !(window.isSheet || scope?.isPresented(in: window) == true))
    }

    static func isSettingsWindow(_ window: NSWindow) -> Bool {
        // The hosted Settings scene test records this identity on the target SDK.
        window.identifier?.rawValue == "com_apple_SwiftUI_Settings_window"
    }

    private weak var window: NSWindow?
    private let needs = LumenWindowNeeds<Need>()

    // What the app has set, last.
    private var style: NSWindow.ToolbarStyle
    private var isTransparent: Bool
    private var isFullSize: Bool

    private var mask: NSWindow.StyleMask
    private var observations: [NSKeyValueObservation] = []
    private var pending = false
    private var writing = false
    /// The app's own change of the title bar, until Lumen has set the window up for it.
    private struct Change {
        /// The frame that the window would have without Lumen. A title bar takes its height along as it goes and
        /// brings it back. Nothing else about it changes the frame.
        var own: CGRect
        /// The frame that AppKit has given it.
        var given: CGRect
        /// Whether the title bar went or came back.
        var isTitleBar = false
    }
    private var change: Change?
    /// Whether the window was at a saved frame, the app's own or AppKit's, when Lumen first set it up. That frame was measured with Lumen's
    /// title bar, so Lumen's own changes leave it alone: a window that gave up the height of a second toolbar row
    /// would save that, and give it up again each time it opens.
    private var keepsFrame: Bool?

    private init(_ window: NSWindow) {
        self.window = window
        style = window.toolbarStyle
        isTransparent = window.titlebarAppearsTransparent
        mask = window.styleMask
        isFullSize = mask.contains(.fullSizeContentView)
        observations = [
            window.observe(\.toolbarStyle, options: [.prior, .new]) { [weak self] _, change in
                MainActor.assumeIsolated { change.isPrior ? self?.titleBarWillChange() : self?.styleChanged() }
            },
            window.observe(\.styleMask, options: [.prior, .new]) { [weak self] _, change in
                MainActor.assumeIsolated { change.isPrior ? self?.titleBarWillChange() : self?.maskChanged() }
            },
            window.observe(\.titlebarAppearsTransparent) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.transparencyChanged() }
            },
        ]
    }

    func set(_ need: Need, for view: AnyObject) {
        needs.set(need, for: view)
        schedule()
    }

    private func viewLeft() {
        guard needs.all.isEmpty else { return schedule() }
        if let window { restore(window) }
    }

    // MARK: What the app sets

    private func titleBarWillChange() {
        guard !writing, let window, change?.given != window.frame else { return }
        change = Change(own: window.frame, given: window.frame)
    }

    private func styleChanged() {
        guard !writing, let window else { return }
        style = window.toolbarStyle
        change?.given = window.frame
        schedule()
    }

    private func transparencyChanged() {
        guard !writing, let window else { return }
        isTransparent = window.titlebarAppearsTransparent
        schedule()
    }

    /// A mask set again as it was is the app asking for all of it, full-size content too. In one that differs
    /// elsewhere, full-size content may only have come along from what Lumen added. Without a title bar the content
    /// has nothing to reach up under, so the mask says nothing about it.
    private func maskChanged() {
        guard !writing, let window else { return }
        let before = ownMask
        if window.styleMask.contains(.titled) {
            if !window.styleMask.contains(.fullSizeContentView) {
                isFullSize = false
            } else if window.styleMask == mask {
                isFullSize = true
            }
        }
        mask = window.styleMask
        if let own = change?.own, before.contains(.titled) != mask.contains(.titled) {
            // The content stays where it is, as AppKit has it.
            let content = NSWindow.contentRect(forFrameRect: own, styleMask: before)
            change?.own = NSWindow.frameRect(forContentRect: content, styleMask: ownMask)
            change?.isTitleBar = true
        }
        change?.given = window.frame
        schedule()
    }

    /// The window's style mask without what Lumen has added to it.
    private var ownMask: NSWindow.StyleMask { isFullSize ? mask : mask.subtracting(.fullSizeContentView) }

    // MARK: What the window gets

    private func schedule() {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pending = false
            self.apply()
        }
    }

    private func apply() {
        guard let window else { return }
        let needs = needs.all
        guard !needs.isEmpty, window.styleMask.contains(.titled) else { return restore(window) }
        let sidebar = needs.contains(where: \.hasNativeSidebar)
        if keepsFrame == nil { keepsFrame = needs.contains(where: \.keepsFrame) || Self.isAtSavedFrame(window) }
        setTransparent(isTransparent || needs.contains(where: \.clearsTitleBar), in: window)
        // Native sidebar material must own the band even in Settings scenes and
        // when an application requests an expanded toolbar for other window kinds.
        // Settings windows are unified whether or not their sidebar is visible.
        let keepsTwoRows = needs.contains(where: \.preservesExpanded) && !sidebar
            && !needs.contains(where: \.settings) && !Self.isSettingsWindow(window)
        setTitleBar(Self.hasTwoRows(style) && !keepsTwoRows ? .unified : style, isFullSize: true, in: window)
    }

    /// Leaves the window as the app has it. One without a title bar can get it back from a style mask that the app
    /// has kept, with what Lumen had added, so Lumen watches it until then.
    private func restore(_ window: NSWindow) {
        setTitleBar(style, isFullSize: isFullSize && window.styleMask.contains(.fullSizeContentView), in: window)
        setTransparent(isTransparent, in: window)
        guard needs.all.isEmpty, window.styleMask.contains(.titled) else { return }
        observations = []
        Self.windows.removeObject(forKey: window)
        LumenTitleBarFade.update(window)
    }

    /// Whether AppKit has given the window the size that it saved under the window's autosave name. A window that
    /// can't be resized gets its place back only.
    static func isAtSavedFrame(_ window: NSWindow, in defaults: UserDefaults = .standard) -> Bool {
        guard !window.frameAutosaveName.isEmpty, window.styleMask.contains(.resizable),
              let saved = defaults.string(forKey: "NSWindow Frame \(window.frameAutosaveName)") else { return false }
        guard let saved = frame(in: saved), let own = frame(in: window.frameDescriptor) else { return false }
        return abs(saved.width - own.width) < 1 && abs(saved.height - own.height) < 1
    }

    /// The frame in a text that AppKit saves. Where the content ends below the title bar, AppKit leaves out the
    /// toolbar's height as it saves, and adds the toolbar's height as it brings the window back.
    private static func frame(in saved: String) -> CGRect? {
        let numbers = saved.split(separator: " ").compactMap { Double($0) }
        return numbers.count >= 4 ? CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]) : nil
    }

    private static func hasTwoRows(_ style: NSWindow.ToolbarStyle) -> Bool { style == .preference || style == .expanded }

    private func setTransparent(_ value: Bool, in window: NSWindow) {
        guard window.titlebarAppearsTransparent != value else { return }
        writing = true
        window.titlebarAppearsTransparent = value
        writing = false
        LumenTitleBarFade.update(window)
    }

    /// After a change of the app's, the window gets the frame that it would have without Lumen. For one of Lumen's
    /// own the content keeps its height and the window its top edge, or the whole frame stays (`keepsFrame`).
    private func setTitleBar(_ style: NSWindow.ToolbarStyle, isFullSize: Bool, in window: NSWindow) {
        // A frame that was set since the app's change stays.
        let change = change.flatMap { $0.given == window.frame ? $0 : nil }
        self.change = nil
        let height = window.contentLayoutRect.height, top = window.frame.maxY
        // AppKit saved this one with Lumen's title bar, where the toolbar is over the content and all of it counts. An
        // app has its frames from the window.
        let saved = needs.all.contains(where: \.keepsFrame) ? window.frame : Self.frame(in: window.frameDescriptor) ?? window.frame
        let changesSize = window.styleMask.contains(.fullSizeContentView) != isFullSize
        guard window.toolbarStyle != style || changesSize || change?.isTitleBar == true else { return }
        writing = true
        if window.toolbarStyle != style { window.toolbarStyle = style }
        if changesSize { window.styleMask.formSymmetricDifference(.fullSizeContentView) }
        writing = false
        mask = window.styleMask
        // The toolbar finds its height as it lays out. AppKit then sizes the window by its constraints, and with a
        // hosting view pinned inside the content view it counts the title bar twice.
        window.layoutIfNeeded()
        guard !LumenWindowMinimum.fillsScreen(window) else { return }
        var frame = window.frame
        if let change {
            frame = change.own
        } else if keepsFrame == true {
            frame = saved
        } else {
            frame.size.height += height - window.contentLayoutRect.height
            frame.origin.y = top - frame.height
        }
        if frame != window.frame { window.setFrame(frame, display: false) }
    }
}
