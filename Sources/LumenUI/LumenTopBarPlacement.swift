import AppKit
import SwiftUI
import LumenTokens

// The unified top bar: one compact row. The window buttons and every item share one center line, and there's
// no band above or below it. Editor modes move out of the bar into the content pane's own tab bar
// (`LumenContentTabBar`).
//
// The bar is hosted natively, in the window's NSToolbar. Its leading content and status become `.navigation`
// toolbar items and its trailing content a `.primaryAction` item; the scene uses
// `.windowToolbarStyle(.unifiedCompact(showsTitle: false))`, so AppKit sizes the band (38–40 pt), centers the
// window buttons and the items on one line, and handles clicks, dragging and double-click. The toolbar's own
// background is hidden and Lumen's title bar glow is drawn behind it. (A SwiftUI bar drawn under an empty
// NSToolbar does not work: the toolbar's view covers it.)

/// Where a workspace window's top bar sits.
public enum LumenTopBarPlacement: String, CaseIterable, Sendable {
    /// The bar's content as the window's own toolbar items, one compact row with the window buttons on the
    /// same center line. Lumen's default. The scene needs
    /// `.windowToolbarStyle(.unifiedCompact(showsTitle: false))`.
    case unified
    /// A SwiftUI bar under the window buttons' own band, its glow reaching up behind them.
    case underTitleBar
}

public extension LumenLayout {
    /// The unified top bar's height: AppKit's `.unifiedCompact` band, 40 pt on macOS 27 (38 on
    /// macOS 14–26). A minimum height given to the content leaves the band out; the window's own
    /// minimum adds it.
    static let unifiedTopBarHeight: CGFloat = 40
}

/// The top bar's placement (`LumenWorkspaceWindow`, `.lumenTopBar`), reported for
/// `LumenConformance.workspaceWindow`. A bar that reports none is checked as `.underTitleBar`.
package struct LumenTopBarPlacementKey: PreferenceKey {
    package static let defaultValue: LumenTopBarPlacement? = nil
    package static func reduce(value: inout LumenTopBarPlacement?, nextValue: () -> LumenTopBarPlacement?) { value = nextValue() ?? value }
}

/// The frame of a top bar's content (global coordinates; `LumenTopBar` reports its leading content
/// when it draws in the window's content), for `LumenConformance.workspaceWindow`: it must not reach
/// under the window buttons. A toolbar-hosted bar's items live in the toolbar and report nothing here.
package struct LumenTopBarContentFrameKey: PreferenceKey {
    package static let defaultValue: CGRect? = nil
    package static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

public extension View {
    /// Where `.lumenTopBar` (and a `LumenWorkspaceWindow` inside this view) puts its bar:
    /// `.unified` (the toolbar-hosted row, the default) or `.underTitleBar` (a SwiftUI bar under the window
    /// buttons' band).
    func lumenTopBarPlacement(_ placement: LumenTopBarPlacement) -> some View {
        environment(\.lumenTopBarPlacement, placement)
    }
}

extension EnvironmentValues {
    @Entry var lumenTopBarPlacement: LumenTopBarPlacement = .unified
    /// Set by the unified placement: `LumenTopBar` hands its content to the window's toolbar.
    @Entry var lumenTopBarHostsInToolbar = false
    /// Inside a toolbar-hosted bar: pieces take compact sizes (a 20 pt tile, a 13 pt name over
    /// an 11 pt subtitle) so they fit the compact band.
    @Entry var lumenToolbarCompact = false
    /// A fitting tier requests icon-only labels, preserving each control's full help and name.
    @Entry var lumenBarIconsOnly: Bool = false
    /// The window's width, from the unified placement's own layout, for the bar's toolbar budget.
    @Entry var lumenTopBarWidth: CGFloat? = nil
    /// The width the unified bar's toolbar leaves for the status: the window less the window buttons,
    /// the leading and trailing items and AppKit's spacing; `nil` until measured. Worked out in
    /// SwiftUI's layout as the window resizes, so the toolbar doesn't overflow (an overflowing toolbar
    /// collapses its flexible space and the panels slide left).
    @Entry var lumenToolbarStatusRoom: CGFloat? = nil
}

/// What one of a top bar's toolbar items holds. SwiftUI gives its items no names, and an app can have its own
/// before, after and between them, so a view inside each one tells.
package enum LumenTopBarPart {
    case leading, status, trailing

    /// Nil for an item that isn't a top bar's.
    @MainActor package init?(_ item: NSToolbarItem) {
        func mark(in view: NSView?) -> LumenTopBarPart? {
            guard let view else { return nil }
            if let mark = view as? LumenTopBarMark.MarkView { return mark.part }
            for view in view.subviews { if let part = mark(in: view) { return part } }
            return nil
        }
        guard let part = mark(in: item.view) else { return nil }
        self = part
    }
}

struct LumenTopBarMark: NSViewRepresentable {
    let part: LumenTopBarPart

    func makeNSView(context: Context) -> MarkView { MarkView(part) }
    func updateNSView(_ nsView: MarkView, context: Context) {}

    final class MarkView: NSView {
        let part: LumenTopBarPart

        init(_ part: LumenTopBarPart) {
            self.part = part
            super.init(frame: .zero)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        /// SwiftUI can put this into the toolbar after the window's content is up, when `PriorityView` has already looked.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in LumenToolbarPriorities.apply(in: self?.window) }
        }
    }
}

/// Owns the native toolbar's overflow priorities. SwiftUI's visibilityPriority changes the overflow
/// layout on macOS 27, packing the panels left when the status overflows, even with a high-priority
/// native spacer.
struct LumenToolbarPriorities: NSViewRepresentable {
    /// Whether SwiftUI counts the title bar band in the minimum it gives a full-size window. It does from
    /// macOS 27.3. Before that the window came out one band short of its content, so there it is measured.
    static var systemCountsBand: Bool = if #available(macOS 27.3, *) { true } else { measuresBand() }

    /// Asks SwiftUI itself, with a window that never shows: 100 pt of content below the band. Without a
    /// telling answer the band counts as left out.
    static func measuresBand(regions: SafeAreaRegions = .all) -> Bool {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 200),
                              styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Color.clear.frame(minWidth: 100, minHeight: 100))
        host.sizingOptions = [.minSize]
        host.safeAreaRegions = regions
        window.contentView = host
        window.contentView?.superview?.layoutSubtreeIfNeeded()
        host.updateConstraintsForSubtreeIfNeeded()
        host.layoutSubtreeIfNeeded()
        defer { window.contentView = nil }
        return max(window.contentMinSize.height, host.fittingSize.height) > 100.5
    }

    @Environment(\.lumenWindowRootScope) private var scope

    func makeNSView(context: Context) -> PriorityView { PriorityView() }

    static func dismantleNSView(_ nsView: PriorityView, coordinator: ()) {
        NotificationCenter.default.removeObserver(nsView)
        nsView.releaseWindow()
    }

    func updateNSView(_ nsView: PriorityView, context: Context) {
        nsView.scope = scope
        nsView.schedule()
    }

    final class PriorityView: NSView {
        weak var scope: LumenWindowRootScope?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private weak var observed: NSWindow?
        private var minimum: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if observed !== window { releaseWindow() }
            if let window, observed !== window {
                NotificationCenter.default.removeObserver(self)
                observed = window
                // SwiftUI can rebuild toolbar items as their content changes during resizing.
                for name in [NSWindow.willStartLiveResizeNotification, NSWindow.didResizeNotification] {
                    NotificationCenter.default.addObserver(self, selector: #selector(windowChanged), name: name, object: window)
                }
                if !LumenToolbarPriorities.systemCountsBand {
                    minimum = window.observe(\.contentMinSize) { [weak self] _, _ in MainActor.assumeIsolated { self?.schedule() } }
                }
            }
            schedule()
        }

        @objc private func windowChanged(_ note: Notification) {
            LumenToolbarPriorities.apply(in: window)
            countBand()
        }

        func schedule() {
            // The toolbar's items exist once SwiftUI has installed them, after this update.
            DispatchQueue.main.async { [weak self] in
                LumenToolbarPriorities.apply(in: self?.window)
                self?.countBand()
            }
        }

        func releaseWindow() {
            LumenWindowMinimum.remove(self, from: observed)
            minimum = nil
            observed = nil
        }

        /// The content lays out under the band. Where SwiftUI leaves the band out of the window's minimum, a
        /// window at that minimum would slide its content up under the toolbar. A minimum that the app sets has
        /// the room the app wants.
        private func countBand() {
            guard !LumenToolbarPriorities.systemCountsBand, let window else { return }
            // SwiftUI's own number: the window's has the band in it once a bar has asked for that.
            let height = LumenWindowMinimum.own(of: window).height
            guard LumenNativeWindowChrome.setsUp(window, for: scope), window.styleMask.contains(.fullSizeContentView),
                  let host = window.contentView as? any LumenHostingView, host.sizingOptions.contains(.minSize), height > 0
            else { return LumenWindowMinimum.remove(self, from: window) }
            let band = window.frame.height - window.contentLayoutRect.height
            LumenWindowMinimum.of(window).set(.init(frame: CGSize(width: 0, height: height + band)), for: self)
        }
    }

    /// The status yields first, then the identity. The icon controls stay longest, and the flexible space
    /// that keeps them at the trailing edge with them. An app's own items keep the priority it gave them.
    @MainActor fileprivate static func apply(in window: NSWindow?) {
        let items = window?.toolbar?.items ?? []
        func set(_ priority: NSToolbarItem.VisibilityPriority, _ item: NSToolbarItem?) {
            if let item, item.visibilityPriority != priority { item.visibilityPriority = priority }
        }
        for (index, item) in items.enumerated() {
            switch LumenTopBarPart(item) {
            case .leading: set(.standard, item)
            case .status: set(.low, item)
            case .trailing:
                set(.high, item)
                set(.high, items[..<index].last { $0.itemIdentifier == .flexibleSpace })
            case nil: break
            }
        }
    }
}

/// Hides the window toolbar's own title.
struct LumenToolbarTitleRemoval: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar(removing: .title)
    }
}

// MARK: The toolbar's groups

/// The slanted hairline between a toolbar's groups, such as the project, the tasks and the status.
public struct LumenToolbarDivider: View {
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenToolbarCompact) private var compact

    public init() {}

    public var body: some View {
        Rectangle()
            .fill(palette[.borderDefault])
            .frame(width: metrics.stroke.hairline, height: compact ? 18 : 22)
            .rotationEffect(.degrees(18))
            .padding(.horizontal, metrics.spacing.s1)
            .accessibilityHidden(true)
    }
}

/// The leading part of a workspace toolbar: the app mark (opens the launcher), a slash, the project (its tile,
/// name and branch or location; `LumenToolbarIdentity`), a slash, then the task controls
/// (`LumenTaskCluster`) with the task configuration pop-up after them. Put it in a
/// `LumenWorkspaceWindow`'s `topLeading` (or a `LumenTopBar`'s `leading`), with
/// `LumenToolbarStatus` in the center slot; the panel toggles and New Tab follow at the trailing edge.
///
/// ```swift
/// LumenWorkspaceWindow(panels: $panels) { … } topLeading: {
///     LumenWorkspaceToolbar {
///         Button { showsLauncher = true } label: { LumenIconTile("scope", hue: .huePink, size: 20) }
///     } project: {
///         LumenToolbarIdentity("helper", subtitle: "arm64e · Mach-O executable", systemImage: "doc.fill", hue: .hueOrange)
///     } tasks: {
///         LumenTaskCluster(tasks, activity: activity)
///     } configuration: {
///         LumenPopUpLabel("arm64e", symbol: "cpu")
///     }
/// } topCenter: {
///     LumenToolbarStatus(activity)
/// }
/// .newItemButton("New Tab") { … }
/// ```
public struct LumenWorkspaceToolbar<AppMark: View, Project: View, Tasks: View, Configuration: View>: View {
    private let appMark: AppMark
    private let project: Project
    private let tasks: Tasks
    private let configuration: Configuration

    @Environment(\.lumenMetrics) private var metrics

    /// Leave out a slot the app doesn't have (`EmptyView`), and its slash goes with it.
    public init(@ViewBuilder appMark: () -> AppMark = { EmptyView() },
                @ViewBuilder project: () -> Project,
                @ViewBuilder tasks: () -> Tasks = { EmptyView() },
                @ViewBuilder configuration: () -> Configuration = { EmptyView() }) {
        self.appMark = appMark()
        self.project = project()
        self.tasks = tasks()
        self.configuration = configuration()
    }

    public var body: some View {
        HStack(spacing: metrics.spacing.s4) {
            if AppMark.self != EmptyView.self {
                appMark
                LumenToolbarDivider()
            }
            project
            if Tasks.self != EmptyView.self || Configuration.self != EmptyView.self {
                LumenToolbarDivider()
                HStack(spacing: metrics.spacing.s4) {
                    tasks
                    if Tasks.self != EmptyView.self && Configuration.self != EmptyView.self { LumenToolbarDivider() }
                    configuration.fixedSize()
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
    }
}

/// A temporary status for the top bar's center slot: a slash and the activity
/// capsule, left-aligned right after the leading groups (not centered), shown only while there's
/// something to say: work running, or its result. Idle, it's empty and the bar shows nothing there.
/// In the window toolbar it gives way first, and the trailing panels keep their place. With a `width:` it
/// takes that width, growing up to the room the bar's fixed groups leave when its label is longer; when the
/// label doesn't fit whole, or the room isn't known yet, only its mark shows. With a `minWidth:` it is at
/// least that wide and as wide as its label needs; with less room the label is cut in the middle.
public struct LumenToolbarStatus: View {
    private let activity: LumenActivity?
    private let width: CGFloat
    private var flexibleMinimum: CGFloat? = nil

    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenToolbarCompact) private var compact
    @Environment(\.lumenToolbarStatusRoom) private var room
    @State private var needed: CGFloat = 0
    @State private var nativeRoom: CGFloat?

    /// The narrowest labelled capsule before it falls back to its mark.
    static var minimumWidth: CGFloat { LumenActivityStatus.minimumWidth }

    /// - Parameter activity: what's happening; `nil` or `.idle` shows nothing.
    public init(_ activity: LumenActivity?, width: CGFloat = 300) {
        self.activity = activity
        self.width = width
    }

    /// A content-sized window-toolbar status. The full label and percentage determine its width;
    /// native toolbar item frames limit it to the room left by the other items. Only then does the
    /// label truncate in the middle. At `minWidth`, AppKit owns any further overflow.
    public init(_ activity: LumenActivity?, minWidth: CGFloat) {
        self.activity = activity
        self.width = 0
        self.flexibleMinimum = max(0, minWidth)
    }

    private var shown: LumenActivity? {
        guard let activity else { return nil }
        if case .idle = activity { return nil }
        return activity
    }

    public var body: some View {
        if let flexibleMinimum {
            if let shown {
                let decoration = metrics.spacing.s4 + metrics.stroke.hairline + 2 * metrics.spacing.s1
                let available = (room ?? nativeRoom).map { max(0, $0 - decoration) }
                // Each rendered text run can round outward independently at a pixel boundary.
                let preferred = max(flexibleMinimum, needed.rounded(.up) + 1)
                let fitted = min(preferred, available ?? preferred)
                HStack(spacing: metrics.spacing.s4) {
                    LumenToolbarDivider()
                    LumenActivityStatus(shown, idealWidth: fitted, minWidth: flexibleMinimum)
                }
                .background { naturalWidth(of: shown) }
                .background {
                    if room == nil {
                        LumenNativeStatusRoom(minimum: flexibleMinimum + decoration, trailingGutter: metrics.spacing.s4, room: $nativeRoom)
                    }
                }
            }
        } else if compact {
            // In the window toolbar: its preferred `width`, growing past it up to the room the other
            // items leave (less the slash) when the label is longer. Preserve its mark when the
            // full label does not fit or the room is not yet known.
            let available = room.map { $0 - metrics.spacing.s4 - 8 } ?? 0
            Group {
                if let shown, needed > 0, available >= max(Self.minimumWidth * metrics.floatingTextGrowth, needed) {
                    capsule(shown, width: min(available, max(width, needed)))
                } else {
                    if let shown { LumenActivityStatus(shown).markOnly }
                }
            }
            .background {
                if let shown { naturalWidth(of: shown) }
            }
        } else {
            // Fills the center slot so its content starts at the slot's leading edge.
            HStack(spacing: metrics.spacing.s4) {
                if let shown { capsule(shown, width: width) }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func capsule(_ activity: LumenActivity, width: CGFloat) -> some View {
        HStack(spacing: metrics.spacing.s4) {
            LumenToolbarDivider()
            LumenActivityStatus(activity, width: width)
        }
    }

    /// The capsule's width at its label's natural length (its mark, label and percentage, as
    /// `LumenActivityStatus` lays them out), measured without drawing.
    private func naturalWidth(of activity: LumenActivity) -> some View {
        HStack(spacing: metrics.spacing.s3) {
            Color.clear.frame(width: metrics.iconSize.regular, height: 1)
            Text(activity.label).font(metrics.typography.callout)
            if flexibleMinimum != nil { Spacer(minLength: 0).frame(width: 0) }
            if case .working(_, .some) = activity {
                Text("100%").font(metrics.typography.caption.monospacedDigit())
            }
        }
        .padding(.horizontal, metrics.spacing.s4)
        .fixedSize()
        .hidden()
        .accessibilityHidden(true)
        .background {
            GeometryReader { proxy in Color.clear.preference(key: LumenStatusWidthKey.self, value: proxy.size.width) }
        }
        .onPreferenceChange(LumenStatusWidthKey.self) { value in MainActor.assumeIsolated { needed = value } }
    }
}

private struct LumenStatusWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// The content pane's tab bar, at the top of the pane on the pane's own surface (PRINCIPLES §8: no
/// band of its own, a hairline under it): the place for editor tabs and editor modes in a workspace window,
/// out of the top bar. Put a rounded `LumenModeSwitcher` or a
/// `LumenDocumentTabBar` in it, and trailing actions after it.
///
/// ```swift
/// VStack(spacing: 0) {
///     LumenContentTabBar {
///         LumenModeSwitcher(selection: $mode, options: modes, style: .underline, title: \.title, systemImage: \.glyph)
///     }
///     editor
/// }
/// ```
public struct LumenContentTabBar<Tabs: View, Trailing: View>: View {
    private let tabs: Tabs
    private let trailing: Trailing

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(@ViewBuilder tabs: () -> Tabs, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.tabs = tabs()
        self.trailing = trailing()
    }

    private var tabRow: some View {
        HStack(spacing: metrics.spacing.s5) {
            tabs.fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: metrics.spacing.s4)
            trailing.fixedSize()
        }
    }

    /// The bar's height: Lumen's one tab-bar height (`layout.tabHeight`, 32 pt), shared with the
    /// document tab bar and the split panes' tab strips.
    public static var height: CGFloat { LumenMetrics.standard.layout.tabHeight }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            tabRow
            tabRow.environment(\.lumenBarIconsOnly, true).labelStyle(.iconOnly)
            ScrollView(.horizontal) {
                tabRow.fixedSize(horizontal: true, vertical: false)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .environment(\.lumenTabStripName, "content")
        .padding(.horizontal, metrics.spacing.s6)
        .padding(.vertical, metrics.spacing.s1)
        .frame(minHeight: metrics.layout.tabHeight)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) { Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline) }
        .accessibilityElement(children: .contain)
    }
}
