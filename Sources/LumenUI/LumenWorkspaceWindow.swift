import SwiftUI
import LumenTokens

// The workspace window as one component, so the rules that keep it intact live in Lumen rather than in each
// app: the top bar is pinned at the top (in the title bar band as one unified row, or under the window
// buttons' band) and can never be pushed off screen, every region is always mounted and collapses to zero
// rather than leaving the split view, no region can ask for more height than the window has, and the panel
// toggles and their commands come with it. `LumenConformance.workspaceWindow` checks an app's window keeps
// these rules at every size and panel combination.

/// Which of a workspace window's panels show.
public struct LumenWorkspacePanels: Hashable, Sendable {
    public var leading: Bool
    public var bottom: Bool
    public var trailing: Bool

    public init(leading: Bool = true, bottom: Bool = false, trailing: Bool = true) {
        self.leading = leading
        self.bottom = bottom
        self.trailing = trailing
    }

    /// Every combination of shown and hidden panels, for conformance checks.
    public static let allCombinations: [LumenWorkspacePanels] = [false, true].flatMap { leading in
        [false, true].flatMap { bottom in [false, true].map { LumenWorkspacePanels(leading: leading, bottom: bottom, trailing: $0) } }
    }
}

/// The top bar's frame in the window (global coordinates), reported for `LumenConformance.workspaceWindow`.
package struct LumenTopBarFrameKey: PreferenceKey {
    package static let defaultValue: CGRect? = nil
    package static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

/// The highest top edge of any workspace region (global coordinates), reported for
/// `LumenConformance.workspaceWindow`: no region may start above the top bar's bottom edge.
package struct LumenRegionTopKey: PreferenceKey {
    package static let defaultValue: CGFloat? = nil
    package static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        if let next = nextValue() { value = min(value ?? next, next) }
    }
}

private struct LumenRegionTopReporter: ViewModifier {
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Color.clear.preference(key: LumenRegionTopKey.self, value: proxy.size.height > 0.5 && proxy.size.width > 0.5 ? proxy.frame(in: .global).minY : nil)
            }
        }
    }
}

private struct LumenPinnedTopBar<Bar: View>: ViewModifier {
    let bar: Bar
    /// `nil` takes the environment's (`.lumenTopBarPlacement`, `.unified` by default).
    let placement: LumenTopBarPlacement?

    @Environment(\.lumenTopBarPlacement) private var environmentPlacement
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenPalette) private var palette
    @State private var bandHeight: CGFloat = 0
    @State private var barWidth: CGFloat = 0

    func body(content: Content) -> some View {
        switch placement ?? environmentPlacement {
        case .underTitleBar: underTitleBar(content)
        case .unified: unified(content)
        }
    }

    private func reported(_ bar: some View) -> some View {
        bar.background {
            GeometryReader { proxy in
                Color.clear.preference(key: LumenTopBarFrameKey.self, value: proxy.frame(in: .global))
            }
        }
    }

    private func underTitleBar(_ content: Content) -> some View {
        // A real row, not a safe-area inset: AppKit-backed split views ignore SwiftUI's insets and
        // would draw under the bar. The bar is sized first; the content takes exactly the space under
        // it (any minimum height) and anything taller is clipped at the bottom, so nothing can push
        // the bar up or slide under it.
        VStack(spacing: 0) {
            reported(bar.lumenWrapsWithoutTruncating())
                .layoutPriority(1)
            content
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                .clipped()
        }
        .preference(key: LumenTopBarPlacementKey.self, value: .underTitleBar)
    }

    private func unified(_ content: Content) -> some View {
        // The bar's content is handed to the window's toolbar (`LumenTopBar` turns into
        // toolbar items), so AppKit puts it on the window buttons' center line in the compact band and
        // owns clicks, dragging and double-click. Here, only what's behind and under it: Lumen's glow
        // filling the band (the toolbar's own background hidden) and the hairline under it. The
        // content starts under the hairline, clipped.
        VStack(spacing: 0) {
            bar.environment(\.lumenTopBarHostsInToolbar, true)
                .environment(\.lumenTopBarWidth, barWidth > 0 ? barWidth : nil)
            // Keep a transparent layout row: AppKit-backed split content touching the safe-area
            // edge can extend into it. The separator itself uses measured window geometry below,
            // never this row's position, which can move when a content minimum overflows.
            Color.clear.frame(height: metrics.stroke.hairline)
            content
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                .clipped()
        }
        .overlay {
            LumenMeasuredChromeSeparator(color: NSColor(palette[.borderSubtle]), thickness: metrics.stroke.hairline)
        }
        .background {
            // The band's height: the safe area's top inset at the window's content edge.
            GeometryReader { proxy in
                Color.clear.preference(key: LumenBandHeightKey.self, value: proxy.safeAreaInsets.top)
                    .preference(key: LumenTitleBarPaintKey.self, value: proxy.lumenTitleBarPaintTop)
            }
        }
        .onPreferenceChange(LumenBandHeightKey.self) { value in MainActor.assumeIsolated { bandHeight = value } }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barWidth = $0 }
        .background(alignment: .top) {
            LumenTitlebarBackground()
                .frame(height: bandHeight)
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: LumenTopBarFrameKey.self, value: bandHeight > 0 ? proxy.frame(in: .global) : nil)
                    }
                }
                .ignoresSafeArea(.container, edges: .top)
                .accessibilityHidden(true)
        }
        .toolbarBackground(.hidden, for: .windowToolbar)
        .modifier(LumenToolbarTitleRemoval())
        .preference(key: LumenTopBarPlacementKey.self, value: .unified)
    }
}

/// The title bar band's height, as the unified placement measures it.
private struct LumenBandHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension View {
    /// The top-bar rule `LumenWorkspaceWindow` and `.lumenTopBar` share.
    func lumenPinnedTopBar<Bar: View>(_ bar: Bar, placement: LumenTopBarPlacement? = nil) -> some View {
        modifier(LumenPinnedTopBar(bar: bar, placement: placement))
            .lumenOwnsWindowTop()
    }

    /// A workspace region: always mounted, zero-sized while hidden, never taller than it's given.
    /// `name` is how a column-overflow report names it (PRINCIPLES §6); a hidden region isn't watched.
    func lumenWorkspaceRegion(_ name: String, shown: Bool, width: (min: CGFloat, ideal: CGFloat, max: CGFloat)? = nil,
                              height: (min: CGFloat, ideal: CGFloat)? = nil) -> some View {
        self
            .lumenColumnWidthWatch(name, isActive: shown)
            .modifier(LumenRegionTopReporter())
            .frame(minWidth: width.map { shown ? $0.min : 0 }, idealWidth: width.map { shown ? $0.ideal : 0 },
                   maxWidth: width.map { shown ? $0.max : 0 } ?? .infinity,
                   minHeight: height.map { shown ? $0.min : 0 } ?? 0, idealHeight: height.map { shown ? $0.ideal : 0 },
                   maxHeight: height == nil || shown ? .infinity : 0, alignment: .top)
            .clipped()
            .lumenRegionPresence(shown)
    }

    /// A side region, there while `sides` shows it.
    func lumenSideRegion(_ name: String, _ region: LumenSideRegions.Region, of sides: LumenSideRegions,
                         width: (min: CGFloat, ideal: CGFloat, max: CGFloat)) -> some View {
        let shown = sides.shown[keyPath: region]
        return modifier(LumenRegionKeyboard(shown: shown)).lumenWorkspaceRegion(name, shown: shown, width: width)
    }

    /// A region that stays mounted while it's hidden: nothing to see, click or hear, and since its
    /// labels and tiles aren't on screen, they don't report to the conformance checks.
    func lumenRegionPresence(_ shown: Bool) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
            .transformPreference(LumenTruncationKey.self) { if !shown { $0 = [] } }
            .transformPreference(LumenIconScaleKey.self) { if !shown { $0 = [] } }
            .transformPreference(LumenOverflowKey.self) { if !shown { $0 = [] } }
            .transformPreference(LumenBacklightKey.self) { if !shown { $0 = [] } }
    }
}

/// A region that goes gives up the keyboard, so nobody types into a field they can't see. Its shortcuts keep working.
private struct LumenRegionKeyboard: ViewModifier {
    let shown: Bool
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content.focused($isFocused).onChange(of: shown) { _, shown in if !shown { isFocused = false } }
    }
}

/// A workspace window: a top bar with the panel toggles at its trailing edge, a sidebar, the main content,
/// an inspector, and a bottom panel under the content. Hide and show panels through `panels`; the toggles,
/// the View menu commands (⌃⌘S, ⇧⌘Y, ⌥⌘I through `LumenViewCommands`) and the regions all follow it. Leave
/// out a region the window doesn't have, and its toggle is left out too.
///
/// Where the window is too narrow for everything, the inspector makes way first, then the sidebar, and
/// they come back when there is room (PRINCIPLES §9). `panels` keeps what was asked for; the toggles show
/// what is there. Turning a side region on always shows it: the other one makes way, or the window widens.
///
/// The top bar is one unified row by default: its content becomes the window's own toolbar
/// items (`topLeading` and `topCenter` as `.navigation` items, `topTrailing` with the panel toggles
/// and New Tab as a `.primaryAction` item), on the window buttons' center line, over Lumen's title
/// bar glow. Pair the root with `.lumenWorkspaceScene()` and `.lumenPaletteRoot()`:
///
/// ```swift
/// Window("Workspace", id: "workspace") { WorkspaceView().lumenPaletteRoot() }
///     .lumenWorkspaceScene()
/// ```
///
/// `.topBarPlacement(.underTitleBar)` instead draws a SwiftUI bar under the window buttons' own band. For
/// the usual toolbar arrangement put `LumenWorkspaceToolbar` in `topLeading` and `LumenToolbarStatus` in
/// `topCenter`, and give the content a `LumenContentTabBar` for its editor modes or tabs.
public struct LumenWorkspaceWindow<Leading: View, Center: View, Trailing: View, Sidebar: View, Content: View,
                                   Inspector: View, Bottom: View>: View {
    @Binding private var panels: LumenWorkspacePanels
    @State private var sideMemory = LumenSideRegions.Memory()
    private let topLeading: Leading
    private let topCenter: Center
    private let topTrailing: Trailing
    private let sidebar: Sidebar
    private let content: Content
    private let inspector: Inspector
    private let bottom: Bottom
    private var wash: LumenAmbientWash = .falling
    private var embeddedBottom: Binding<Bool>?
    private var shortcuts: LumenViewShortcuts = .standard
    private var sidebarWidthOverride: (min: CGFloat, ideal: CGFloat, max: CGFloat)?
    private var sidebarWidth: (min: CGFloat, ideal: CGFloat, max: CGFloat) {
        sidebarWidthOverride ?? LumenLayout.sidebarColumn(metrics: metrics)
    }
    private var inspectorWidthOverride: (min: CGFloat, ideal: CGFloat, max: CGFloat)?
    private var inspectorWidth: (min: CGFloat, ideal: CGFloat, max: CGFloat) {
        inspectorWidthOverride ?? LumenLayout.inspectorColumn(metrics: metrics)
    }
    private var contentMinWidth: CGFloat = 320
    private var placement: LumenTopBarPlacement?
    private var newItem: (title: String, action: () -> Void)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    /// - Parameters:
    ///   - panels: which panels show.
    ///   - content: the main content, between the sidebar and the inspector, over the bottom panel.
    ///   - sidebar: the leading panel. Leave a panel out when the window doesn't have it, and its
    ///     toggle is left out too.
    ///   - inspector: the trailing panel.
    ///   - bottom: the panel under the content.
    ///   - topLeading: the top bar's content after the window buttons.
    ///   - topCenter: the top bar's content in the middle.
    ///   - topTrailing: the top bar's content at the end, before the panel toggles.
    public init(panels: Binding<LumenWorkspacePanels>,
                @ViewBuilder content: () -> Content,
                @ViewBuilder sidebar: () -> Sidebar = { EmptyView() },
                @ViewBuilder inspector: () -> Inspector = { EmptyView() },
                @ViewBuilder bottom: () -> Bottom = { EmptyView() },
                @ViewBuilder topLeading: () -> Leading,
                @ViewBuilder topCenter: () -> Center = { EmptyView() },
                @ViewBuilder topTrailing: () -> Trailing = { EmptyView() }) {
        _panels = panels
        self.content = content()
        self.sidebar = sidebar()
        self.inspector = inspector()
        self.bottom = bottom()
        self.topLeading = topLeading()
        self.topCenter = topCenter()
        self.topTrailing = topTrailing()
    }

    /// The window's warm tint (`.falling`, the title bar's glow reaching down, by default); `.none`
    /// turns it off.
    public func ambientWash(_ wash: LumenAmbientWash) -> Self {
        var copy = self
        copy.wash = wash
        return copy
    }

    /// A bottom panel the content draws itself (one built from state the content owns): the window
    /// adds the bottom toggle and ⇧⌘Y for it, in its usual place among the toggles, but no bottom region.
    /// Ignored when the window has its own `bottom`.
    public func bottomPanelToggle(_ isPresented: Binding<Bool>) -> Self {
        var copy = self
        copy.embeddedBottom = isPresented
        return copy
    }

    /// The panel shortcuts the toggles' help tags name, when the app's menu uses its own (or the
    /// user's rebound) set rather than `LumenViewShortcuts.standard`.
    public func panelShortcuts(_ shortcuts: LumenViewShortcuts) -> Self {
        var copy = self
        copy.shortcuts = shortcuts
        return copy
    }

    /// Where the top bar sits: `.unified` (the default unless `.lumenTopBarPlacement` says otherwise) or
    /// `.underTitleBar`.
    public func topBarPlacement(_ placement: LumenTopBarPlacement) -> Self {
        var copy = self
        copy.placement = placement
        return copy
    }

    /// Adds a New Tab button (`LumenNewItemButton`) at the very end of the top bar, after the panel toggles.
    /// To attach a `.lumenLaunchMenu`, draw the button in `topTrailing` instead. The title defaults to
    /// "New Tab", not the bare button's generic "New": in a workspace window it opens a tab.
    public func newItemButton(_ title: String = LumenOtherDefaultStrings.newTab, action: @escaping () -> Void) -> Self {
        var copy = self
        copy.newItem = (title, action)
        return copy
    }

    /// The sidebar's and inspector's widths, when the app's differ from Lumen's
    /// (`LumenLayout.sidebarColumn`, `LumenLayout.inspectorColumn`). Each starts at its ideal.
    public func columnWidths(sidebar: (min: CGFloat, ideal: CGFloat, max: CGFloat) = LumenLayout.sidebarColumn,
                             inspector: (min: CGFloat, ideal: CGFloat, max: CGFloat) = LumenLayout.inspectorColumn) -> Self {
        var copy = self
        copy.sidebarWidthOverride = sidebar
        copy.inspectorWidthOverride = inspector
        return copy
    }

    /// The editor column's minimum, including an embedded bottom panel (320 pt unless you set it), and with
    /// it the window's. Don't add the side columns to the window's minimum: they make way when there is no room.
    public func contentMinimumWidth(_ width: CGFloat) -> Self {
        var copy = self
        copy.contentMinWidth = width.isFinite ? max(0, width) : 320
        return copy
    }

    private var hasSidebar: Bool { Sidebar.self != EmptyView.self }
    private var hasInspector: Bool { Inspector.self != EmptyView.self }
    private var hasBottom: Bool { Bottom.self != EmptyView.self }

    private var sides: LumenSideRegions {
        LumenSideRegions(memory: $sideMemory, app: Binding(get: { .init(sidebar: panels.leading, inspector: panels.trailing) }, set: {
            panels = .init(leading: $0.sidebar, bottom: panels.bottom, trailing: $0.inspector)
        }), contentMinimum: contentMinWidth, sidebarMinimum: hasSidebar ? sidebarWidth.min : nil,
                         inspectorMinimum: hasInspector ? inspectorWidth.min : nil)
    }

    public var body: some View {
        let sides = sides
        let leading = sides.toggle(\.sidebar), trailing = sides.toggle(\.inspector)
        let bottomToggle = hasBottom ? $panels.bottom : embeddedBottom
        HSplitView {
            if hasSidebar {
                sidebar
                    .lumenSidebarBackground()
                    .lumenSideRegion("Sidebar", \.sidebar, of: sides, width: sidebarWidth)
                    .lumenMarksSidebarColumn()
            }
            VSplitView {
                content
                    .lumenColumnWidthWatch("Content", isActive: true)
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                    .clipped()
                    .lumenMarksOwnSplits()
                    .modifier(LumenRegionTopReporter())
                if hasBottom {
                    bottom.lumenWorkspaceRegion("Bottom panel", shown: panels.bottom, height: (min: 120, ideal: 220))
                }
            }
            .lumenSplitHides(hasBottom && !panels.bottom ? .bottom : [])
            .frame(minWidth: contentMinWidth, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .layoutPriority(1)
            if hasInspector {
                inspector.lumenSideRegion("Inspector", \.inspector, of: sides, width: inspectorWidth)
            }
        }
        .lumenSplitHides(sides.hiddenEdges)
        .modifier(sides)
        .background(palette[.bgCanvas])
        .lumenPinnedTopBar(
            LumenTopBar {
                topLeading
            } center: {
                topCenter
            } trailing: {
                HStack(spacing: metrics.spacing.s4) {
                    topTrailing
                    // New Tab right beside the toggles, at their spacing.
                    HStack(spacing: metrics.spacing.s1) {
                        if leading != nil || bottomToggle != nil || trailing != nil {
                            LumenPanelToggles(leading: leading, bottom: bottomToggle, trailing: trailing, shortcuts: shortcuts, registersShortcuts: false)
                        }
                        if let newItem {
                            LumenNewItemButton(newItem.title, action: newItem.action)
                        }
                    }
                }
            },
            placement: placement
        )
        .lumenScaffoldMargin(metrics.spacing.s6)
        .lumenAmbientWash(wash, strength: 0.09)
        .lumenPanelCommands(leading: leading, bottom: bottomToggle, trailing: trailing)
        .frame(minWidth: contentMinWidth)
        .lumenDeclaresWindowMinimum(CGSize(width: contentMinWidth, height: 0))
    }
}

public extension Scene {
    /// Completes a workspace window: no title bar of its own, the compact band its top bar sits in, and a
    /// window that stays wide enough for its content. The other window types have the same helper.
    func lumenWorkspaceScene() -> some Scene {
        windowStyle(.hiddenTitleBar)
            .windowToolbarStyle(.unifiedCompact(showsTitle: false))
            .windowResizability(.contentMinSize)
    }
}

// MARK: Ambient wash

/// A subtle tint of the theme's accent over a whole window, for themes that want warmth (Midnight's
/// pink glow). It sits over every surface without blocking clicks and stays faint enough that text
/// contrast holds. In dark windows it adds light; in light ones it tints like a filter, so ink, borders
/// and hairlines keep their contrast.
///
/// The wash belongs to the window's own surfaces. It is not drawn over the frame of a split view an
/// app nests inside the window's split (for example a `NavigationSplitView` in the content column),
/// so an inner split's content draws clean, at its true colors; the window's own columns, title bar
/// and toolbar keep the wash. Lumen finds nested splits itself, follows them through resizes and
/// sidebar collapse, and declares the same holes to the rendered audit's contrast model.
public enum LumenAmbientWash: String, CaseIterable, Sendable {
    /// No tint.
    case none
    /// The accent rising from the bottom edge and fading out toward the top.
    case rising
    /// The title bar's glow reaching down into the window, fading out by its middle. Like the title
    /// bar's own, it shows only while the window is active.
    case falling
    /// The accent gathered in the bottom corners, as light pooling.
    case pooled
}

private struct LumenAmbientWashModifier: ViewModifier {
    let wash: LumenAmbientWash
    let strength: Double
    @Environment(\.lumenPalette) private var palette
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.colorScheme) private var colorScheme
    /// Nested split frames, in the overlay's own coordinates. Empty means the wash draws unmasked.
    @State private var excluded: [CGRect] = []

    func body(content: Content) -> some View {
        content.overlay {
            washLayer
                .modifier(LumenWashHoles(excluded: excluded))
                .blendMode(tints ? .multiply : .plusLighter)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .background {
                    if wash != .none {
                        GeometryReader { _ in
                            LumenWashExclusionLocator { frames in
                                if frames != excluded { excluded = frames }
                            }
                            .frame(width: 0, height: 0)
                        }
                        .ignoresSafeArea()
                    }
                }
        }
    }

    /// Light added to a light surface only whitens what is drawn on it.
    private var tints: Bool { colorScheme == .light }

    @ViewBuilder private var washLayer: some View {
        switch wash {
        case .none:
            EmptyView()
        case .rising:
            LumenDeclaredLinearWash(stops: [.init(color: palette[.accent].opacity(strength), location: 0),
                                   .init(color: palette[.accent].opacity(strength * 0.35), location: 0.45),
                                   .init(color: .clear, location: 1)],
                           startPoint: .bottom, endPoint: .top, tints: tints, excluded: excluded)
        // The glow falls from the title bar, so it goes when an inactive window's bar goes flat.
        case .falling where !appearsActive:
            EmptyView()
        case .falling:
            LumenDeclaredLinearWash(stops: [.init(color: palette[.titlebarActiveTop].opacity(strength * 4), location: 0),
                                   .init(color: palette[.accent].opacity(strength * 0.6), location: 0.25),
                                   .init(color: .clear, location: 0.6)],
                           startPoint: .top, endPoint: .bottom, tints: tints, excluded: excluded)
        case .pooled:
            ZStack {
                RadialGradient(colors: [palette[.accent].opacity(strength * 1.4), .clear], center: .bottomLeading, startRadius: 0, endRadius: 700)
                RadialGradient(colors: [palette[.accent].opacity(strength * 1.1), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 600)
            }
        }
    }
}

/// Cuts the given frames out of a view with an even-odd mask; with none, it adds nothing at all.
private struct LumenWashHoles: ViewModifier {
    let excluded: [CGRect]
    func body(content: Content) -> some View {
        if excluded.isEmpty {
            content
        } else {
            content.mask {
                GeometryReader { geometry in
                    Path { path in
                        path.addRect(CGRect(origin: .zero, size: geometry.size))
                        for hole in excluded { path.addRect(hole) }
                    }
                    .fill(Color.black, style: FillStyle(eoFill: true))
                }
            }
        }
    }
}

public extension View {
    /// Tints the whole window faintly with the theme's accent. Apply to the window's root view.
    /// - Parameter strength: the tint's strongest opacity; 0.06–0.12 keeps text contrast intact.
    func lumenAmbientWash(_ wash: LumenAmbientWash, strength: Double = 0.08) -> some View {
        modifier(LumenAmbientWashModifier(wash: wash, strength: strength))
    }
}
