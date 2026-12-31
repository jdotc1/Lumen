import AppKit
import SwiftUI
import LumenTokens

// Windows that draw their own structure: a hidden title bar with the app's top bar, and HSplitView columns
// instead of NavigationSplitView and `.inspector`. The same visual language as the toolbar-based workspace,
// and the same rule: every column declares its minimum, and the window's minimum is their sum
// (PRINCIPLES §6).

extension LumenLayout {
    /// A navigator or sidebar column's widths, for HSplitView panes and NavigationSplitView alike.
    public static let sidebarColumn: (min: CGFloat, ideal: CGFloat, max: CGFloat) = (200, 240, 320)
    /// The space macOS's window buttons take at the leading edge of a hidden title bar.
    public static let windowButtonsInset: CGFloat = 78
    /// A custom top bar's height, under the window buttons' band.
    public static let topBarHeight: CGFloat = 44
}

public extension View {
    /// Makes this view a split view column with a declared width range: HSplitView keeps the column
    /// at least `min` wide, and the window can't shrink below its columns' minimums.
    func lumenColumn(min: CGFloat, ideal: CGFloat? = nil, max: CGFloat? = nil) -> some View {
        lumenColumn("Column", min: min, ideal: ideal, max: max)
    }

    /// Paints a NavigationSplitView sidebar (or any list) in the theme's `sidebar.background` instead of
    /// the system's translucent gray material. Apply to the sidebar's content.
    func lumenSidebarBackground() -> some View {
        modifier(LumenSidebarBackgroundModifier())
    }

    /// A sidebar column on `sidebar.background`, with default widths that follow text scale.
    func lumenSidebarColumn() -> some View {
        modifier(LumenSidebarColumnModifier())
    }

    /// A sidebar column with host-selected widths in points, independent of text scale.
    func lumenSidebarColumn(min: CGFloat, ideal: CGFloat, max: CGFloat) -> some View {
        modifier(LumenSidebarColumnModifier(width: (min, ideal, max)))
    }
}

extension View {
    /// A split-view column that reports content wider than itself as `name` (PRINCIPLES §6).
    func lumenColumn(_ name: String, min: CGFloat, ideal: CGFloat?, max: CGFloat?) -> some View {
        lumenColumnWidthWatch(name, isActive: true)
            .frame(minWidth: min, idealWidth: ideal ?? min, maxWidth: max ?? .infinity, maxHeight: .infinity)
    }
}

private struct LumenSidebarBackgroundModifier: ViewModifier {
    @Environment(\.lumenHasNativeSidebar) private var hasNativeSidebar
    @Environment(\.lumenWindowRootScope) private var root
    @Environment(\.lumenPaintsTitleBar) private var paintsTitleBar
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    /// Lumen's title bar is one color across the window, so the sidebar stays below it. In a window that has neither
    /// `lumenPaletteRoot()` nor `lumenWindowChrome()` nothing else colors the bar above the sidebar.
    private var edges: Edge.Set {
        if hasNativeSidebar { return [] }
        return root == nil && !paintsTitleBar ? .all : [.horizontal, .bottom]
    }

    func body(content: Content) -> some View {
        let role = LumenToken.sidebarBackground
        let background = palette[role]
        content
            .scrollContentBackground(.hidden)
            .background(background, ignoresSafeAreaEdges: edges)
            .background { Color.clear.lumenFullBleedBackground(background) }
            #if DEBUG
            .background(LumenSidebarPaletteReporter(role: role, color: background))
            #endif
            .lumenScaffoldMargin(metrics.spacing.s4)
    }
}

#if DEBUG
/// Reports the actual sidebar fill without requiring GPU-backed material pixels in cacheDisplay.
@MainActor
final class LumenSidebarPaletteReportView: NSView, LumenOwnedInkSource {
    var ownedInkRects: [CGRect] { [] }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    var role = LumenToken.sidebarBackground
    var color = Color.clear
}

private struct LumenSidebarPaletteReporter: NSViewRepresentable {
    let role: LumenToken
    let color: Color

    func makeNSView(context: Context) -> LumenSidebarPaletteReportView {
        let view = LumenSidebarPaletteReportView(frame: .zero)
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: LumenSidebarPaletteReportView, context: Context) {
        view.role = role
        view.color = color
    }
}
#endif

private struct LumenSidebarColumnModifier: ViewModifier {
    var width: (min: CGFloat, ideal: CGFloat, max: CGFloat)?
    @Environment(\.lumenMetrics) private var metrics
    func body(content: Content) -> some View {
        let resolved = width ?? LumenLayout.sidebarColumn(metrics: metrics)
        content
            .lumenColumn("Sidebar", min: resolved.min, ideal: resolved.ideal, max: resolved.max)
            .lumenSidebarBackground()
    }
}

/// An inspector as an HSplitView column, for windows that don't use `.inspector`: the inspector's
/// sections at `LumenLayout.inspectorColumn` widths. Show and hide it by including it or not, and
/// pair it with `LumenInspectorToggle`.
public struct LumenInspectorPane<Content: View>: View {
    private let content: Content
    private var width: (min: CGFloat, ideal: CGFloat, max: CGFloat)?
    @Environment(\.lumenMetrics) private var metrics

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// Sets the host's column widths in points. Omitting this modifier uses scaled defaults.
    public func columnWidth(min: CGFloat, ideal: CGFloat, max: CGFloat) -> Self {
        var copy = self
        copy.width = (min, ideal, max)
        return copy
    }

    public var body: some View {
        let resolved = width ?? LumenLayout.inspectorColumn(metrics: metrics)
        LumenInspector { content }
            .lumenColumn("Inspector", min: resolved.min, ideal: resolved.ideal, max: resolved.max)
    }
}

// MARK: Top bar

/// The app's own top bar under a hidden title bar (`.windowStyle(.hiddenTitleBar)`; place it with
/// `.lumenTopBar { }`):
/// leading, center and trailing content on the title bar glow, with a hairline below. Placed with
/// `.lumenTopBar` (or in a `LumenWorkspaceWindow`) it's one unified row by default: its leading
/// content and center become the window toolbar's `.navigation` items and its trailing content a
/// `.primaryAction` item, so they sit on the window buttons' center line in AppKit's compact band
/// (give the scene `.windowToolbarStyle(.unifiedCompact(showsTitle: false))`). With
/// `.lumenTopBarPlacement(.underTitleBar)` it's a SwiftUI row under the window buttons' band,
/// inside the same glow; dragging it moves the window and double-clicking it does what System Settings ›
/// Desktop & Dock says (zoom or minimize), as a real title bar does.
///
/// Free-text content yields before fixed controls. Compact labels and overflow menus preserve
/// the remaining items at narrow widths. Supply full help text for free-text slot content.
public struct LumenTopBar<Leading: View, Center: View, Trailing: View>: View {
    private let leading: Leading
    private let center: Center
    private let trailing: Trailing

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenTopBarHostsInToolbar) private var hostsInToolbar
    @Environment(\.lumenResolvedChromeStyle) private var chromeStyle
    @Environment(\.lumenTopBarWidth) private var barWidth
    @State private var leadingWidth: CGFloat = 0
    @State private var trailingWidth: CGFloat = 0

    public init(@ViewBuilder leading: () -> Leading, @ViewBuilder center: () -> Center, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.center = center()
        self.trailing = trailing()
    }

    public var body: some View {
        if hostsInToolbar {
            // Nothing in the content: the items live in the window's toolbar, which AppKit lays out on
            // the window buttons' center line.
            Color.clear.frame(width: 0, height: 0)
                .background {
                    LumenToolbarPriorities().frame(width: 0, height: 0)
                }
                .accessibilityHidden(true)
                .toolbar { toolbarItems }
        } else {
            row
        }
    }

    /// Leading content, status, and trailing controls are separate native items. Their capped
    /// fitting ladders collapse labels or expose overflow before AppKit removes an item. Native
    /// visibility priorities let the status yield before identity and icon controls.
    @ToolbarContentBuilder private var toolbarItems: some ToolbarContent {
        // Bare on the band in both styles: no shared glass platter behind them (PRINCIPLES §11).
        ToolbarItem(placement: .navigation) { marked(leadingItem, .leading) }.lumenToolbarPlatter(chromeStyle)
        if Center.self != EmptyView.self {
            ToolbarItem(placement: .navigation) { marked(centerItem, .status) }.lumenToolbarPlatter(chromeStyle)
        }
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .primaryAction) { marked(trailingItem, .trailing) }.lumenToolbarPlatter(chromeStyle)
    }

    private func marked(_ item: some View, _ part: LumenTopBarPart) -> some View {
        item.background { LumenTopBarMark(part: part).frame(width: 0, height: 0) }
    }

    private func compact(_ item: some View) -> some View {
        item.fixedSize().environment(\.lumenToolbarCompact, true)
    }

    private var leadingItem: some View {
        LumenCappedWidth(maxWidth: max(metrics.layout.minimumHitTarget,
                                      (barWidth ?? 1200) - Self.toolbarLeadingInset - trailingWidth - Self.toolbarSpacing)) {
            ViewThatFits(in: .horizontal) {
                compact(leading)
                compact(leading).environment(\.lumenBarIconsOnly, true).labelStyle(.iconOnly)
                overflow { leading }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { leadingWidth = $0 }
    }

    private var trailingItem: some View {
        // A trailing gutter to match the leading items' clearance of the window buttons: AppKit
        // alone leaves about 8 pt, which puts the last button against the window's corner.
        LumenCappedWidth(maxWidth: max(metrics.layout.minimumHitTarget,
                                      ((barWidth ?? 1200) - Self.toolbarLeadingInset - Self.toolbarSpacing) / 2)) {
            ViewThatFits(in: .horizontal) {
                compact(trailing)
                compact(trailing).environment(\.lumenBarIconsOnly, true).labelStyle(.iconOnly)
                overflow { trailing }
            }
        }
        .padding(.trailing, trailingGutter)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { trailingWidth = $0 }
    }

    /// The status, told how much room the window leaves it: the window less the window buttons'
    /// inset, the leading and trailing items and AppKit's spacing around the three items.
    private var centerItem: some View {
        let room = barWidth.flatMap { width -> CGFloat? in
            guard leadingWidth > 0, trailingWidth > 0 else { return nil }
            return max(width - Self.toolbarLeadingInset - leadingWidth - trailingWidth - Self.toolbarSpacing - metrics.spacing.s5, 0)
        }
        // AppKit sets navigation items side by side with no space of its own, so a long title touched
        // whatever came next. The gap belongs to the bar, not to what an app puts in it.
        return compact(center).environment(\.lumenToolbarStatusRoom, room).padding(.leading, metrics.spacing.s5)
    }

    /// Added to AppKit's own trailing margin, for about 12 pt from the window's edge.
    private var trailingGutter: CGFloat { metrics.spacing.s2 }

    /// Where AppKit starts the toolbar's items, past the window buttons (85 pt measured on macOS 27).
    private static var toolbarLeadingInset: CGFloat { 90 }
    /// AppKit's spacing between the three items and at the trailing edge, with a margin.
    private static var toolbarSpacing: CGFloat { 40 }

    private func overflow<Items: View>(@ViewBuilder items: () -> Items) -> some View {
        let title = lumenLocalized(String(localized: "More controls", bundle: .module, comment: "SplitLayout control text."))
        return LumenMenuButton(help: title, items: items) {
            LumenToolbarIcon { LumenSymbol("ellipsis") }
        }
        .help(title).accessibilityLabel(title).fixedSize()
    }

    private func contentRow(compact: Bool) -> some View {
        HStack(spacing: metrics.spacing.s5) {
            leading.lineLimit(1).truncationMode(.middle).layoutPriority(-1)
            Spacer(minLength: metrics.spacing.s4)
            center.lineLimit(1).truncationMode(.middle)
                .frame(minWidth: Center.self == EmptyView.self ? 0 : LumenActivityStatus.minimumWidth * metrics.floatingTextGrowth)
                .layoutPriority(-2)
            Spacer(minLength: metrics.spacing.s4)
            trailing.fixedSize()
        }
        .environment(\.lumenBarIconsOnly, compact)
    }

    private var row: some View {
        ViewThatFits(in: .horizontal) {
            contentRow(compact: false)
            contentRow(compact: true).labelStyle(.iconOnly)
            HStack(spacing: metrics.spacing.s3) {
                leading.lineLimit(1).truncationMode(.middle).layoutPriority(-1)
                Spacer(minLength: 0)
                overflow { center; trailing }
            }
            .environment(\.lumenBarIconsOnly, true).labelStyle(.iconOnly)
            overflow { leading; center; trailing }
        }
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: LumenTopBarContentFrameKey.self, value: proxy.frame(in: .global))
            }
        }
        .padding(.horizontal, metrics.spacing.s4)
        .frame(height: LumenLayout.topBarHeight)
        .frame(maxWidth: .infinity)
        .background {
            // The glow (and dragging) also fill the window buttons' band above the bar; only the
            // background extends there, so the bar's content always stays inside the window.
            LumenTitlebarBackground()
                .overlay(LumenWindowDragArea())
                .ignoresSafeArea(.container, edges: .top)
        }
        .background {
            GeometryReader { proxy in Color.clear.preference(key: LumenTitleBarPaintKey.self, value: proxy.lumenTitleBarPaintTop) }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline) }
        .accessibilityElement(children: .contain)
    }
}

public extension View {
    /// Puts `bar` (a `LumenTopBar`) at the top of the window, with the content under it. Where the scene
    /// doesn't hide the title bar, `.lumenPaletteRoot()` makes it clear for the bar's color. By default
    /// (`.unified`) the bar's content becomes the window's own toolbar items, on the window
    /// buttons' center line, over Lumen's title bar glow; give the scene
    /// `.windowToolbarStyle(.unifiedCompact(showsTitle: false))` for AppKit's compact band. With
    /// `.lumenTopBarPlacement(.underTitleBar)` the window buttons keep their band at the top and the bar sits
    /// under it, its glow reaching up behind them. Either way the content starts under the bar and can never
    /// push it off screen. Apply to the window's root view, and give
    /// the window its minimum size outside the bar (`.lumenTopBar { … }.frame(minWidth: 640, minHeight: 400)`):
    /// the content takes the room there is.
    func lumenTopBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        // Pinned in the top safe area, with the content clipped to the space under it: content that
        // asks for more height (a collapsing split view, say) can never push the bar off screen.
        lumenPinnedTopBar(bar())
    }
}

public extension LumenTopBar where Center == EmptyView {
    init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.init(leading: leading, center: { EmptyView() }, trailing: trailing)
    }
}

/// An area that behaves like a title bar: drag to move the window, double-click for the user's
/// title bar action. Put it behind custom title bar content.
public struct LumenWindowDragArea: NSViewRepresentable {
    public init() {}
    public func makeNSView(context: Context) -> NSView { DragView() }
    public func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard event.clickCount == 2, let window else {
                super.mouseDown(with: event)
                return
            }
            // System Settings › Desktop & Dock › "Double-click a window's title bar to".
            switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
            case "Minimize": window.performMiniaturize(nil)
            case "None": break
            default: window.performZoom(nil)
            }
        }
    }
}

extension View {
    /// Marks a split view's sidebar column, so the window's chrome knows it holds one. Draws nothing:
    /// the title bar's color runs the window's full width (PRINCIPLES §9).
    func lumenMarksSidebarColumn() -> some View {
        background(LumenSidebarColumnReporter())
    }
}

private struct LumenSidebarColumnReporter: NSViewRepresentable {
    func makeNSView(context: Context) -> LumenSidebarColumnMarker { LumenSidebarColumnMarker() }
    func updateNSView(_ view: LumenSidebarColumnMarker, context: Context) {}
}

@MainActor
final class LumenSidebarColumnMarker: NSView, LumenOwnedInkSource {
    var ownedInkRects: [CGRect] { [] }
    var isShown: Bool { window != nil && !isHiddenOrHasHiddenAncestor && bounds.width > 1 }
    /// The window it last showed in.
    private weak var home: NSWindow?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); tell() }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); tell() }
    override func viewDidHide() { super.viewDidHide(); tell() }
    override func viewDidUnhide() { super.viewDidUnhide(); tell() }

    private func tell() {
        let now = isShown ? window : nil
        guard now !== home else { return }
        LumenOwnSplits.moved(from: home, to: now)
        home = now
    }
}
