import AppKit
import SwiftUI

/// One coordinate system and chrome definition for correction and diagnostics. AppKit's layout
/// rect follows toolbar style, visibility and fullscreen; no title-bar height is assumed here.
@MainActor
struct LumenWindowGeometry {
    let contentBounds: CGRect
    let chromeBand: CGRect
    let trafficLights: [CGRect]
    let toolbarItems: [CGRect]

    /// The part of its display a window can use, on the main display when it is on none; nil without a display.
    /// Without a window, as much as every display has.
    static var displayArea: (NSWindow?) -> CGRect? = { window in
        if let window { return (window.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame }
        let areas = NSScreen.screens.map(\.visibleFrame.size)
        return areas.first.map { CGRect(origin: .zero, size: areas.reduce($0) { $0.limited(to: $1) }) }
    }

    /// The content's room in the window's coordinates, for the content view as it stands. AppKit's rect goes by its
    /// layout engine, which has the wrong place for it from the moment a window first uses Auto Layout until the
    /// window is laid out again, and in a window that is about to grow for its content.
    static func room(_ window: NSWindow) -> CGRect {
        let size = window.contentLayoutRect.size
        let top = (window.contentView?.frame.maxY ?? window.frame.height) - covered(window)
        return CGRect(x: 0, y: top - size.height, width: size.width, height: size.height)
    }

    /// How much of the content view the title bar covers. Its layout rect always has the right size.
    static func covered(_ window: NSWindow) -> CGFloat {
        max(0, window.contentRect(forFrameRect: window.frame).height - window.contentLayoutRect.height)
    }

    init(window: NSWindow) {
        // A sheet shows no title bar, whatever its style mask says.
        contentBounds = window.sheetParent == nil ? window.convertToScreen(Self.room(window))
            : window.contentRect(forFrameRect: window.frame)
        chromeBand = CGRect(x: window.frame.minX, y: contentBounds.maxY,
                            width: window.frame.width,
                            height: max(0, window.frame.maxY - contentBounds.maxY))
        trafficLights = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap {
            guard let button = window.standardWindowButton($0), !button.isHiddenOrHasHiddenAncestor else { return nil }
            return window.convertToScreen(button.convert(button.bounds, to: nil))
        }
        toolbarItems = (window.toolbar?.visibleItems ?? []).compactMap {
            guard let view = $0.view, view.window === window, !view.isHiddenOrHasHiddenAncestor else { return nil }
            return window.convertToScreen(view.convert(view.bounds, to: nil))
        }
    }
}

/// A hosting view of SwiftUI's, whatever it shows.
@MainActor
protocol LumenHostingView: NSView {
    var sizingOptions: NSHostingSizingOptions { get }
    var safeAreaRegions: SafeAreaRegions { get }
}

extension NSHostingView: LumenHostingView {}

/// The complete extent owned by a scaffold, not just evidence that one exists somewhere below
/// the palette root. A stack with a control above a scaffold still needs root protection.
struct LumenChromeOwnerKey: PreferenceKey {
    static let defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value.append(contentsOf: nextValue()) }
}

extension View {
    func lumenOwnsWindowTop() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: LumenChromeOwnerKey.self, value: [proxy.frame(in: .global)])
            }
        }
    }
}


/// Audit-only ownership, independent of whether the scaffold fills its host window.
struct LumenScaffoldMargin: Equatable, Sendable {
    var frame: CGRect
    let margin: CGFloat
    var depth: Int

    static func owner(at point: CGPoint, in declarations: [Self]) -> Self? {
        declarations.filter { $0.frame.contains(point) }.max {
            if $0.depth != $1.depth { return $0.depth < $1.depth }
            return $0.frame.width * $0.frame.height > $1.frame.width * $1.frame.height
        }
    }
}

private struct LumenScaffoldMarginKey: PreferenceKey {
    static let defaultValue: [LumenScaffoldMargin] = []
    static func reduce(value: inout [LumenScaffoldMargin], nextValue: () -> [LumenScaffoldMargin]) {
        value.append(contentsOf: nextValue())
    }
}

/// Measured shared component extents for bounded visual-change evidence.
struct LumenMarginElementFrame: Equatable, Sendable {
    let role: String
    let frame: CGRect
}

struct LumenMarginElementFrameKey: PreferenceKey {
    static let defaultValue: [LumenMarginElementFrame] = []
    static func reduce(value: inout [LumenMarginElementFrame], nextValue: () -> [LumenMarginElementFrame]) {
        value.append(contentsOf: nextValue())
    }
}

#if DEBUG
/// Native ancestry for first-content tests; preference geometry alone cannot identify
/// a column when SwiftUI creates a separate hosting root for a native split pane.
final class LumenMarginElementProbeView: NSView {
    var role = ""
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
private struct LumenMarginElementProbe: NSViewRepresentable {
    let role: String
    func makeNSView(context: Context) -> LumenMarginElementProbeView {
        let view = LumenMarginElementProbeView()
        view.setAccessibilityElement(false)
        view.role = role
        return view
    }
    func updateNSView(_ view: LumenMarginElementProbeView, context: Context) { view.role = role }
}
#endif

extension View {
    func lumenReportsMarginElement(_ role: String) -> some View {
        background {
            #if DEBUG
            if ProcessInfo.processInfo.environment["LUMEN_SETTINGS_MATRIX_NATIVE_PROBES"] == "1" {
                LumenMarginElementProbe(role: role)
            }
            #endif
            GeometryReader { proxy in
                Color.clear.preference(key: LumenMarginElementFrameKey.self,
                    value: [.init(role: role, frame: proxy.frame(in: .global))])
            }
        }
    }

    func lumenScaffoldMargin(_ margin: CGFloat) -> some View {
        environment(\.lumenScaffoldContentMargin, margin)
        .transformPreference(LumenScaffoldMarginKey.self) { declarations in
            for index in declarations.indices { declarations[index].depth += 1 }
        }
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: LumenScaffoldMarginKey.self,
                    value: [.init(frame: proxy.frame(in: .global), margin: margin, depth: 0)])
            }
        }
    }
}

/// The window a root is in, for the views inside the root. A sheet inherits it from the window that presents it.
@MainActor
final class LumenWindowRootScope {
    weak var window: NSWindow?
    /// The scope of the root around this one.
    weak var outer: LumenWindowRootScope?

    /// Whether another window's content presents what is in `window`.
    func isPresented(in window: NSWindow) -> Bool {
        if let own = self.window, own !== window { return true }
        return outer?.isPresented(in: window) == true
    }
}

extension EnvironmentValues {
    @Entry var lumenWindowRootScope: LumenWindowRootScope? = nil
    /// The innermost scaffold's declared horizontal ink clearance. Shared bottom bars
    /// keep even their capsule stroke inside it; inspector columns add it outside
    /// their own content padding. This is the existing page-margin contract, not a
    /// radius constant. Unattached components have no window margin to consume.
    @Entry var lumenScaffoldContentMargin: CGFloat? = nil
}

private struct LumenWindowMinimumKey: PreferenceKey {
    static let defaultValue = CGSize.zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        value = CGSize(width: max(value.width, next.width), height: max(value.height, next.height))
    }
}

extension View {
    /// Publishes a scaffold's declared content minimum straight to the window root. Measuring the
    /// root content at a zero proposal can miss it: an outer flexible frame with a smaller minimum
    /// answers that proposal with its own minimum and hides what the scaffold inside needs, so the
    /// window would never be grown or held to it and the scaffold would overflow under the chrome.
    func lumenDeclaresWindowMinimum(_ size: CGSize) -> some View {
        preference(key: LumenWindowMinimumKey.self, value: size)
    }
}

/// A permanent layout boundary: attachment and overflow only change numeric proposals.
/// The final subview reports the content minimum without participating in its layout.
private struct LumenWindowContentLayout: Layout {
    /// The inset the content is placed with, and the one its window is sized by.
    let topInset: CGFloat
    let sizingInset: CGFloat
    let anchorsOverflow: Bool
    /// The most a window can give the content. What its display has no room for is out of reach.
    let room: CGSize
    /// How much of `room` a title bar that nobody has measured yet may take.
    let titleBar: CGFloat
    /// Whether SwiftUI may open a window at the size the content takes.
    let opensWindow: Bool

    private func minimum(_ subviews: Subviews) -> CGSize {
        subviews.dropLast().reduce(CGSize.zero) { result, child in
            let size = child.sizeThatFits(.zero)
            return CGSize(width: max(result.width, size.width.isFinite ? size.width : 0),
                          height: max(result.height, size.height.isFinite ? size.height : 0))
        }
    }

    /// The content's minimum height at `width`, not at zero width: there every ViewThatFits
    /// takes its stacked fallback and wrapping text measures at its narrowest, so the zero-width
    /// height would become the floor at every width (an inspector reported 784 pt for 504 pt of
    /// content, a wide header reported its stacked height). Unbounded, unspecified and
    /// below-minimum widths keep the zero-proposal minimum. Measuring and placement share it, so
    /// content is never proposed taller than the container reported itself.
    private func heightFloor(_ subviews: Subviews, width: CGFloat?, minimum: CGSize) -> CGFloat {
        guard let width, width.isFinite, width > minimum.width else { return minimum.height }
        return subviews.dropLast().reduce(CGFloat.zero) { result, child in
            let height = child.sizeThatFits(ProposedViewSize(width: width, height: 0)).height
            return max(result, height.isFinite ? height : 0)
        }
    }

    private func contentProposal(_ proposal: ProposedViewSize, minimum: CGSize, floorHeight: CGFloat) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { max($0, minimum.width) },
                         height: proposal.height.map { max($0 - topInset, floorHeight) })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let minimum = minimum(subviews)
        // Preserve the child's response to the proposal. In particular, do not turn a
        // minimum/ideal/unbounded query into a finite viewport or clamp it before measuring.
        let offered = ProposedViewSize(width: proposal.width, height: proposal.height.map {
            $0.isFinite && topInset > 0 ? max(0, $0 - topInset) : $0
        })
        let response = subviews.dropLast().reduce(CGSize.zero) { result, child in
            let size = child.sizeThatFits(offered)
            return CGSize(width: max(result.width, size.width), height: max(result.height, size.height))
        }
        let floorHeight = heightFloor(subviews, width: proposal.width, minimum: minimum)
        let hasViewport = proposal.height.map { $0.isFinite && $0 > 0 } == true
        let natural = CGSize(width: max(minimum.width, response.width),
                             height: max(floorHeight, response.height) + (hasViewport ? topInset : sizingInset))
        // Offered nothing, the content says how small its window can be. SwiftUI grows the window to that at once.
        if proposal == .zero {
            return CGSize(width: min(natural.width, room.width), height: min(natural.height, room.height - titleBar))
        }
        // An oversized layout response is centered by the host before placeSubviews runs.
        // Accept a real viewport at the outer attached root; retain minimum/ideal queries
        // and the full child minimum so overflow is placed only at the trailing/bottom edge.
        func extent(_ natural: CGFloat, _ offered: CGFloat?, _ room: CGFloat) -> CGFloat {
            guard let offered, offered.isFinite, offered > 0 else { return natural }
            return min(natural, anchorsOverflow ? offered : opensWindow ? max(offered, room) : .infinity)
        }
        return CGSize(width: extent(natural.width, proposal.width, room.width),
                      height: extent(natural.height, proposal.height, room.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let minimum = minimum(subviews)
        let offered = contentProposal(ProposedViewSize(bounds.size), minimum: minimum,
                                      floorHeight: heightFloor(subviews, width: bounds.width, minimum: minimum))
        let origin = CGPoint(x: bounds.minX, y: bounds.minY + topInset)
        for child in subviews.dropLast() {
            child.place(at: origin, anchor: .topLeading, proposal: offered)
        }
        subviews.last?.place(at: bounds.origin, anchor: .topLeading,
                             proposal: ProposedViewSize(minimum))
    }
}

struct LumenWindowSafeArea: ViewModifier {
    let contentName: String
    @Environment(\.lumenWindowRootScope) private var ancestorScope
    @Environment(\.lumenScaffoldContentMargin) private var ancestorMargin
    @State private var scope = LumenWindowRootScope()
    @Environment(\.lumenSettingsWindow) private var explicitSettings
    @Environment(\.lumenPreservesExpandedToolbar) private var preservesExpanded
    @Environment(\.lumenKeepsWindowFrame) private var keepsFrame
    @State private var detectedSettings = false
    @State private var settingsScaffold = false
    @State private var nativeSplitOwnsTop = false
    @State private var hasNativeSidebar = false
    @State private var chromePaint = LumenWindowPaint()
    @State private var titleBarPaintTop = CGFloat.infinity
    @State private var framedTileSymbols: Set<String> = []
    @State private var bottomPanel = LumenBottomPanelRoom()
    @Environment(\.lumenWaitingBottomPanel) private var inheritedWaitingPanel
    private var isSettings: Bool { explicitSettings || detectedSettings || settingsScaffold }
    @State private var nested = false
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenReportsLayoutChecks) private var reportsChecks
    @Environment(\.isPresented) private var isPresented
    @State private var measuredTop: CGFloat = 0
    /// How much of that SwiftUI leaves out of the window's size.
    @State private var uncountedTop: CGFloat = 0
    /// The most the window can give this root; nil until that has been measured.
    @State private var measuredRoom: CGSize?
    @State private var eligible = false
    @State private var owners: [CGRect] = []
    @State private var scaffoldMargins: [LumenScaffoldMargin] = []
    @State private var wizard: [LumenWizardLayoutEntry] = []
    @State private var menu: [LumenMenuBarPanelLayoutEntry] = []
    @State private var barItems: [LumenBarItemReport] = []
    @State private var fixedTextRegions: [CGRect] = []
    @State private var bottomBars: [CGRect] = []
    @State private var contentFrame = CGRect.zero
    @State private var minimum = CGSize.zero
    @State private var truncated: Set<String> = []
    @State private var visibleTexts: Set<LumenVisibleTextEntry> = []

    private var ownsTop: Bool {
        if isSettings || nativeSplitOwnsTop { return true }
        let extents = owners + wizard.filter { $0.region == .window }.map(\.frame)
            + menu.filter { $0.region == .panel }.map(\.frame)
        return extents.contains { owner in
            owner.width > 0 && abs(owner.minY - contentFrame.minY) < 1
                && abs(owner.minX - contentFrame.minX) < 1
                && abs(owner.maxX - contentFrame.maxX) < 1
                && abs(owner.maxY - contentFrame.maxY) < 1
        }
    }
    private var applies: Bool { eligible && !nested && !ownsTop }
    /// SwiftUI sizes a window before the root is in it, and doesn't take that back. So the first answers go by
    /// the displays. If they are short, SwiftUI grows the window once the room is measured.
    private var room: CGSize {
        if let measuredRoom { return measuredRoom }
        guard ancestorScope == nil, let area = LumenWindowGeometry.displayArea(nil) else { return .unbounded }
        return area.size
    }
    private var watches: Bool {
        #if DEBUG
        true
        #else
        reportsChecks
        #endif
    }

    func body(content: Content) -> some View {
        LumenWindowContentLayout(topInset: applies ? measuredTop + metrics.spacing.s4 : 0,
                                 sizingInset: applies ? uncountedTop + metrics.spacing.s4 : 0,
                                 anchorsOverflow: eligible && !nested,
                                 room: room, titleBar: measuredRoom == nil ? 100 : 0, opensWindow: isPresented) {
            content
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { contentFrame = $0 }
            GeometryReader { measured in
                Color.clear.preference(key: LumenWindowMinimumKey.self, value: measured.size)
            }
            .allowsHitTesting(false)
            .hidden()
        }
        .environment(\.lumenWindowRootScope, scope)
        .environment(\.lumenIsSettingsWindow, isSettings)
        .environment(\.lumenHasNativeSidebar, hasNativeSidebar)
        .environment(\.lumenWaitingBottomPanel, bottomPanel == .init() ? inheritedWaitingPanel : bottomPanel.shows ? nil : bottomPanel.waiting)
        .environment(\.lumenScaffoldContentMargin, ancestorMargin ?? metrics.spacing.s6)
        .environment(\.lumenReportsLayoutChecks, watches)
        .background {
            GeometryReader { proxy in
                let top = applies ? measuredTop + metrics.spacing.s4 : 0
                LumenWindowSafeAreaBridge(globalFrame: proxy.frame(in: .global), contentFrame: contentFrame,
                                          minimum: minimum, contentName: contentName, extra: CGSize(width: 0, height: top), gap: metrics.spacing.s4,
                                          ownsTop: ownsTop, scope: scope, ancestorScope: ancestorScope,
                                          settings: isSettings, settingsScaffold: settingsScaffold,
                                          preservesExpanded: preservesExpanded, keepsFrame: keepsFrame, paint: chromePaint, titleBarPaintTop: titleBarPaintTop,
                                          framedTileSymbols: framedTileSymbols,
                                          detectedSettings: { detectedSettings = $0 },
                                          detectedRootSplit: { nativeSplitOwnsTop = $0; hasNativeSidebar = $1 },
                                          detectedRoom: { measuredRoom = $0 },
                                          margin: metrics.spacing.s6, scaffoldMargins: scaffoldMargins,
                                          truncated: truncated, visibleTexts: visibleTexts, barItems: barItems,
                                          fixedTextRegions: fixedTextRegions,
                                          bottomBars: bottomBars + wizard.filter { $0.region == .bottomBar }.map(\.frame)
                                              + menu.filter { $0.region == .footer }.map(\.frame)) { top, uncounted, active, isNested in
                    measuredTop = top
                    uncountedTop = uncounted
                    eligible = active
                    nested = isNested
                }
            }
        }
        .onPreferenceChange(LumenSettingsRootKey.self) { settingsScaffold = $0 }
        .onPreferenceChange(LumenWindowPaintKey.self) { chromePaint = $0 }
        .onPreferenceChange(LumenBottomPanelRoom.Key.self) { bottomPanel = $0 }
        .onPreferenceChange(LumenTitleBarPaintKey.self) { titleBarPaintTop = $0 }
        .onPreferenceChange(LumenTileFrameAdvisoryKey.self) { framedTileSymbols = $0 }
        .onPreferenceChange(LumenScaffoldMarginKey.self) { scaffoldMargins = $0 }
        .onPreferenceChange(LumenChromeOwnerKey.self) { owners = $0 }
        .onPreferenceChange(LumenWizardLayoutKey.self) { wizard = $0 }
        .onPreferenceChange(LumenMenuBarPanelLayoutKey.self) { menu = $0 }
        .onPreferenceChange(LumenBarItemKey.self) { barItems = $0 }
        .onPreferenceChange(LumenFixedTextSizeKey.self) { fixedTextRegions = $0 }
        .onPreferenceChange(LumenBottomBarFrameKey.self) { bottomBars = $0 }
        .onPreferenceChange(LumenWindowMinimumKey.self) { minimum = $0 }
        .onPreferenceChange(LumenTruncationKey.self) { truncated = $0 }
        .onPreferenceChange(LumenVisibleTextKey.self) { visibleTexts = $0 }
        .transformPreference(LumenWindowMinimumKey.self) { $0 = .zero }
    }

}

private struct LumenWindowSafeAreaBridge: NSViewRepresentable {
    let globalFrame: CGRect
    let contentFrame: CGRect
    let minimum: CGSize
    let contentName: String
    let extra: CGSize
    let gap: CGFloat
    let ownsTop: Bool
    let scope: LumenWindowRootScope
    let ancestorScope: LumenWindowRootScope?
    let settings: Bool
    let settingsScaffold: Bool
    let preservesExpanded: Bool
    let keepsFrame: Bool
    let paint: LumenWindowPaint
    let titleBarPaintTop: CGFloat
    let framedTileSymbols: Set<String>
    let detectedSettings: @MainActor (Bool) -> Void
    let detectedRootSplit: @MainActor (Bool, Bool) -> Void
    let detectedRoom: @MainActor (CGSize) -> Void
    let margin: CGFloat?
    let scaffoldMargins: [LumenScaffoldMargin]
    let truncated: Set<String>
    let visibleTexts: Set<LumenVisibleTextEntry>
    let barItems: [LumenBarItemReport]
    let fixedTextRegions: [CGRect]
    let bottomBars: [CGRect]
    let measured: @MainActor (CGFloat, CGFloat, Bool, Bool) -> Void

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {
        scope.outer = ancestorScope
        view.input = self
        view.schedule()
    }
    static func dismantleNSView(_ view: Probe, coordinator: ()) { view.detach() }

    final class Probe: NSView, LumenOwnedInkSource {
        // Geometry-only bridge: its transparent extent is never a drawing boundary.
        var ownedInkRects: [CGRect] { [] }
        var input: LumenWindowSafeAreaBridge?
        private var observations: [NSKeyValueObservation] = []
        private var lastDetectedSettings: Bool?
        private var lastRootSplit: Bool?
        private var lastNativeSidebar: Bool?
        private var pending = false
        private var lastTop: CGFloat?
        private var lastUncounted: CGFloat?
        private var lastEligible: Bool?
        private var lastVisible: Bool?
        private var lastNested: Bool?
        private var lastViewport: CGSize?
        private var lastRoom: CGSize?
        private weak var ownedWindow: NSWindow?
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            detach()
            if let window {
                ownedWindow = window
                observations = [
                    window.observe(\.contentLayoutRect, options: [.new]) { [weak self] _, _ in
                        Task { @MainActor [weak self] in self?.schedule() }
                    },
                    window.observe(\.isVisible) { [weak self] window, _ in
                        MainActor.assumeIsolated { if window.isVisible { self?.schedule() } }
                    },
                ]
                for name in [NSWindow.didResizeNotification, NSWindow.didEnterFullScreenNotification,
                             NSWindow.didExitFullScreenNotification, NSWindow.didExposeNotification,
                             LumenWindowMinimum.displayDidChange, LumenOwnSplits.movedNotification] {
                    NotificationCenter.default.addObserver(self, selector: #selector(changed), name: name, object: window)
                }
                NotificationCenter.default.addObserver(self, selector: #selector(splitChanged),
                                                       name: NSSplitView.didResizeSubviewsNotification, object: nil)
            }
            schedule()
        }
        override func layout() { super.layout(); schedule() }
        @objc private func changed(_ notification: Notification) { schedule() }
        /// A split view can change deep inside the content without this view laying out again.
        @objc private func splitChanged(_ notification: Notification) {
            guard let split = notification.object as? NSSplitView, split.window == nil || split.window === window else { return }
            LumenOwnSplits.watch(split)
            if split.window != nil { schedule() }
        }
        func detach() {
            lastDetectedSettings = nil
            lastRootSplit = nil
            lastNativeSidebar = nil
            lastRoom = nil
            LumenNativeWindowChrome.remove(self, from: ownedWindow)
            LumenWindowMinimum.remove(self, from: ownedWindow)
            ownedWindow = nil
            input?.scope.window = nil
            observations = []
            NotificationCenter.default.removeObserver(self)
        }
        func schedule() {
            guard !pending else { return }
            pending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.pending = false
                self.measure()
            }
        }
        private func measure() {
            guard let window, let input else { return }
            input.scope.window = window
            let nested = input.ancestorScope?.window === window
            let setsUp = !nested && LumenNativeWindowChrome.setsUp(window, for: input.ancestorScope)
            if !nested {
                let detected = LumenNativeWindowChrome.isSettingsWindow(window)
                if detected != lastDetectedSettings {
                    lastDetectedSettings = detected
                    input.detectedSettings(detected)
                }
            }
            let geometry = LumenWindowGeometry(window: window)
            let frame = window.convertToScreen(convert(bounds, to: nil))
            // Sheets and untitled transient panels own their own presentation margins.
            let hasBand = geometry.chromeBand.height > 0.5
            let active = setsUp && window.isVisible && hasBand
            let top = max(0, frame.maxY - geometry.contentBounds.maxY)
            // SwiftUI adds the title bar to every size it asks a window for, as the hosting view's safe area, even for
            // content that ignores it. Only where the app has switched that off does the root have to add it.
            let host = sequence(first: self as NSView, next: \.superview).lazy.compactMap { $0 as? any LumenHostingView }.first
            let uncounted = host?.safeAreaRegions.contains(.container) == false ? min(top, LumenWindowGeometry.covered(window)) : 0
            func screen(_ rect: CGRect) -> CGRect {
                CGRect(x: frame.minX + rect.minX - input.globalFrame.minX,
                       y: frame.maxY - (rect.maxY - input.globalFrame.minY),
                       width: rect.width, height: rect.height)
            }
            // Compare with the app subtree, not the probe/viewport. Applying or removing
            // our inset moves both extents together, so ownership does not feed back into
            // itself. A header stacked above a split makes its top lower and cannot qualify.
            let appFrame = screen(input.contentFrame)
            func containsSidebarMaterial(_ view: NSView) -> Bool {
                if let column = view as? LumenSidebarColumnMarker, column.isShown { return true }
                if let effect = view as? NSVisualEffectView, effect.material == .sidebar,
                   !effect.isHiddenOrHasHiddenAncestor { return true }
                return view.subviews.contains(where: containsSidebarMaterial)
            }
            var nativeSidebar = false
            func rootSplit(in view: NSView) -> NSSplitView? {
                if let split = view as? NSSplitView, split.isVertical, !split.isHiddenOrHasHiddenAncestor {
                    let rect = window.convertToScreen(split.convert(split.bounds, to: nil))
                    let expectedTop = min(appFrame.maxY, geometry.contentBounds.maxY)
                    if appFrame.width > 0, appFrame.height > 0,
                       rect.minX < appFrame.minX + 1, // or past it, see lumenSplitHides
                       rect.maxX > appFrame.maxX - 1,
                       rect.minY >= appFrame.minY - 1,
                       rect.maxY >= expectedTop - 1 {
                        nativeSidebar = (split.delegate as? NSSplitViewController)?.splitViewItems
                            .contains(where: { $0.behavior == .sidebar }) == true || containsSidebarMaterial(split)
                        return split
                    }
                }
                for view in view.subviews { if let split = rootSplit(in: view) { return split } }
                return nil
            }
            let topSplit = nested ? nil : window.contentView.flatMap(rootSplit)
            let lowerSplit = setsUp ? LumenOwnSplits.navigationSplitBelowTitlebar(in: window) : nil
            let splitOwnsTop = topSplit != nil
            for split in [topSplit, lowerSplit].compactMap(\.self) { LumenOwnSplits.watch(split) }
            if setsUp {
                let paintTop = frame.maxY + input.globalFrame.minY - input.titleBarPaintTop
                LumenNativeWindowChrome.of(window).set(.init(preservesExpanded: input.preservesExpanded, keepsFrame: input.keepsFrame,
                                                             hasNativeSidebar: nativeSidebar,
                                                             hasNavigationSplit: lowerSplit != nil,
                                                             paintsTitleBar: paintTop > geometry.contentBounds.maxY + 0.5,
                                                             settings: input.settings), for: self)
            } else {
                LumenNativeWindowChrome.remove(self, from: window)
                LumenWindowMinimum.remove(self, from: window)
                send(.unbounded)
            }
            if splitOwnsTop != lastRootSplit || nativeSidebar != lastNativeSidebar {
                lastRootSplit = splitOwnsTop
                lastNativeSidebar = nativeSidebar
                input.detectedRootSplit(splitOwnsTop, nativeSidebar)
            }
            if lastTop != top || lastUncounted != uncounted || lastEligible != active || lastNested != nested
                || lastViewport != geometry.contentBounds.size || lastVisible != window.isVisible {
                lastTop = top
                lastUncounted = uncounted
                lastEligible = active
                lastVisible = window.isVisible
                lastNested = nested
                lastViewport = geometry.contentBounds.size
                input.measured(top, uncounted, active, nested)
            }
            guard !nested else { return }
            let report = LumenWindowAuditReports.record(for: window)
            report.lumenRooted = true
            report.settingsWindow = input.settings
            report.settingsScaffold = input.settingsScaffold
            report.paintsWindowGlow = input.paint.glow
            report.forcesToolbarBand = input.paint.forcedBand
            report.preservesExpandedToolbar = input.preservesExpanded
            report.framedTileSymbols = input.framedTileSymbols
            report.truncated = input.truncated
            report.visibleTexts = input.visibleTexts
            report.barItems = input.barItems.map {
                var item = $0
                item.frame = screen(item.frame)
                item.pillFrame = item.pillFrame.map(screen)
                return item
            }
            for item in report.barItems where item.role == .label && item.mode == .full {
                report.visibleTexts.insert(.init(column: item.bar, text: item.label, visible: item.label))
            }
            report.bottomBars = input.bottomBars.map(screen)
            report.fixedTextRegions = input.fixedTextRegions.map(screen)
            report.pageMargin = input.margin
            report.scaffoldMargins = input.scaffoldMargins.map {
                .init(frame: screen($0.frame), margin: $0.margin, depth: $0.depth)
            }
            report.ownsTopBar = input.ownsTop
            report.contentMinimum = input.minimum
            report.contentMinimumView = input.contentName
            report.contentFrame = screen(input.contentFrame)
            report.overflowIsReachable = false
            report.minimumEnforced = false
            report.minimumGrowthHasNoScreen = false
            report.contentMinimumExceedsScreen = false
            guard setsUp else { return }
            // The band is in the frame but not in the content's room. Below it comes the root's own gap, which the
            // content has only while the window shows. The window needs it either way.
            let outside = max(0, window.frame.height - geometry.contentBounds.height)
            let gap = hasBand && !input.ownsTop ? input.gap : 0
            let need = CGSize(width: max(0, input.minimum.width),
                              height: input.minimum.height > 0 ? input.minimum.height + gap + outside : 0)
            guard need.width.isFinite, need.height.isFinite else { return }
            // The layout has settled once it has the inset this window calls for.
            let inset = active && !input.ownsTop ? top + input.gap : 0
            let minimum = LumenWindowMinimum.of(window)
            minimum.set(.init(frame: need, settled: abs(input.extra.height - inset) < 0.5), for: self)
            send(minimum.display.map { CGSize(width: $0.width, height: $0.height - outside) } ?? .unbounded)
            report.minimumEnforced = minimum.holds(need)
            report.minimumGrowthHasNoScreen = minimum.display == nil
            report.contentMinimumExceedsScreen = minimum.exceedsDisplay
        }
        private func send(_ room: CGSize) {
            guard room != lastRoom else { return }
            lastRoom = room
            input?.detectedRoom(room)
        }
    }
}
