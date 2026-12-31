import AppKit
import SwiftUI
import LumenTokens

// Settings, the Mac way: a separate window (⌘,), tabbed categories for a few panes or a sidebar
// with search for many, native grouped forms and native controls, and every change applied at once
// (no Save button). Lumen's part is the visual language: colored category tiles, pane headers, and
// panel colors from the theme. Window roots also own their navigation chrome and stable frame.

/// A settings pane: a header (tile, title, one-sentence summary) above a native grouped form.
public struct LumenSettingsPane<Content: View>: View {
    private let title: String
    private let summary: String?
    private let systemImage: String
    private let hue: LumenToken
    private let content: Content

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    private let style: LumenSettingsPaneStyle

    public init(_ title: String, systemImage: String, hue: LumenToken, summary: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title, systemImage: systemImage, hue: hue, summary: summary, style: .grouped, content: content)
    }

    /// - Parameter style: `.rich` for `LumenSettingsRow`s in `LumenFormSection`s under the header,
    ///   `.grouped` for a native grouped form.
    public init(_ title: String, systemImage: String, hue: LumenToken, summary: String? = nil,
                style: LumenSettingsPaneStyle, @ViewBuilder content: () -> Content) {
        self.title = title
        self.summary = summary
        self.systemImage = systemImage
        self.hue = hue
        self.style = style
        self.content = content()
    }

    public var body: some View {
        GeometryReader { geometry in
            let widthClass = LumenSettingsWidthClass(width: geometry.size.width)
            Group {
                switch style {
                case .grouped: grouped(widthClass)
                case .rich: rich(widthClass)
                }
            }
            .environment(\.lumenSettingsWidthClass, widthClass)
            .environment(\.lumenSettingsPaneOwnsMeasure, true)
        }
        .background(palette[.panelBackground])
    }

    private func rich(_ widthClass: LumenSettingsWidthClass) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: widthClass.sectionSpacing(metrics)) {
                LumenSettingsHeader(title, systemImage: systemImage, hue: hue, summary: summary)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, widthClass.horizontalPadding(metrics))
            .padding(.top, widthClass.horizontalPadding(metrics))
            .padding(.bottom, metrics.spacing.s9)
            .frame(maxWidth: 640, alignment: .leading)
            .modifier(LumenSettingsNaturalHeight())
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private func grouped(_ widthClass: LumenSettingsWidthClass) -> some View {
        Form {
            Section {
                content
            } header: {
                LumenSettingsHeader(title, systemImage: systemImage, hue: hue, summary: summary)
                    .padding(.bottom, widthClass.sectionSpacing(metrics))
                    // The section header sits at the rows' text; pull it out to the box edge so the
                    // tile does not jump between grouped and rich panes.
                    .padding(.leading, -LumenGroupedFormInsets.row)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        // The form adds its own box margin; Lumen's margin is the rest, so boxes start at the
        // pane padding like a rich pane's rows.
        .contentMargins(.horizontal, max(0, widthClass.horizontalPadding(metrics) - LumenGroupedFormInsets.box),
                        for: .scrollContent)
        .contentMargins(.bottom, metrics.spacing.s9, for: .scrollContent)
        .modifier(LumenSettingsFormMeasure())
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

/// How a `LumenSettingsPane` lays out its settings.
public enum LumenSettingsPaneStyle: Sendable, CaseIterable {
    /// A native grouped form.
    case grouped
    /// Rows with a one-line explanation under each name and the control at the trailing edge, in
    /// titled sections.
    case rich
}

/// One setting in a rich pane: its name, a one-line explanation under it, and the control at the
/// trailing edge (a native `Toggle`, a pop-up `Picker`, or a `LumenModeSwitcher(style: .pill)` for two to
/// four choices). When the pane is narrow, the control moves under the text rather than clipping.
public struct LumenSettingsRow<Control: View>: View {
    private let title: String
    private let description: String?
    private let control: Control
    private var badge: (systemImage: String, help: String)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenSettingsPaneOwnsMeasure) private var paneOwnsMeasure
    @Environment(\.lumenSettingsRowsFillForm) private var fillsForm
    @Environment(\.lumenSettingsQuery) private var query
    @Environment(\.lumenDensity) private var density

    public init(_ title: String, description: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.description = description
        self.control = control()
    }

    /// - Parameter badge: a small glyph after the title saying where the value comes from, with its
    ///   help ("checkmark.seal", "Set by .editorconfig").
    public init(_ title: String, description: String? = nil, badge: (systemImage: String, help: String),
                @ViewBuilder control: () -> Control) {
        self.init(title, description: description, control: control)
        self.badge = badge
    }

    public var body: some View {
        LumenSettingsRowLayout(spacing: metrics.spacing.s4) {
            text
            control.labelsHidden()
        }
        // A pane supplies the shared proposal for settings rows, public form rows and prose.
        // Keep the standalone row's compact measure without introducing a second edge in a pane.
        .frame(maxWidth: paneOwnsMeasure || fillsForm ? .infinity : 480, alignment: .leading)
        .padding(.vertical, density.rowVerticalPadding(detailed: description != nil, in: metrics.layout))
        .frame(minHeight: description == nil ? density.rowHeight(in: metrics.layout) : density.detailedRowHeight(in: metrics.layout))
        // The match band reaches out past the row, so the title keeps the column's leading edge.
        .background {
            RoundedRectangle(cornerRadius: metrics.radius.sm).fill(matchesSearch ? palette[.accentSubtle] : .clear)
                .padding(.horizontal, -metrics.spacing.s2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityHint(description ?? "")
    }

    private var matchesSearch: Bool {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return !needle.isEmpty && title.localizedCaseInsensitiveContains(needle)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s1) {
            HStack(spacing: metrics.spacing.s2) {
                // Inside the match band the letters are marked by emphasis, not a second accent tint
                // (the marker's own tint would vanish into the band).
                LumenHighlightedText(title, matching: matchesSearch ? query.trimmingCharacters(in: .whitespaces) : "", style: .emphasis)
                    .font(metrics.typography.body).foregroundStyle(palette[.fgPrimary])
                if let badge {
                    LumenSymbol(badge.systemImage).font(.system(size: metrics.iconSize.small, weight: .semibold)).foregroundStyle(palette[.accent])
                        .help(badge.help)
                        .accessibilityLabel(badge.help)
                }
            }
            if let description {
                Text(description).font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
                    .lumenWrapsWithoutTruncating()
            }
        }
    }
}

/// The header at the top of a settings pane, also usable on its own.
public struct LumenSettingsHeader: View {
    private let title: String
    private let summary: String?
    private let systemImage: String
    private let hue: LumenToken

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ title: String, systemImage: String, hue: LumenToken, summary: String? = nil) {
        self.title = title
        self.summary = summary
        self.systemImage = systemImage
        self.hue = hue
    }

    public var body: some View {
        HStack(alignment: .top, spacing: metrics.spacing.s5) {
            LumenIconTile(systemImage, hue: hue, size: metrics.layout.tilePaneHeader)
            VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                Text(title).font(metrics.typography.title3).foregroundStyle(palette[.fgPrimary])
                if let summary {
                    Text(summary).font(metrics.typography.callout).foregroundStyle(palette[.fgSecondary])
                        .lumenWrapsWithoutTruncating()
                }
            }
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .lumenReportsMarginElement("settings-pane-header")
    }
}

public extension View {
    /// Makes this view a tab of a Settings `TabView`, with a colored category tile above its title.
    /// Use it inside `Settings { TabView { … } }`.
    func lumenSettingsTab(_ title: String, systemImage: String, hue: LumenToken) -> some View {
        modifier(LumenSettingsTabModifier(title: title, systemImage: systemImage, hue: hue))
    }
}

private struct LumenSettingsTabModifier: ViewModifier {
    let title: String
    let systemImage: String
    let hue: LumenToken
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenStore) private var store

    func body(content: Content) -> some View {
        content.environment(\.lumenSettingsRowsFillForm, true).tabItem {
            Label {
                Text(title)
            } icon: {
                if let image = LumenIconTile.image(systemImage, hue: hue, size: 22, colorScheme: colorScheme,
                                                   tintedBy: palette, store: store) {
                    Image(nsImage: image)
                } else {
                    LumenSymbol(systemImage)
                }
            }
        }
    }
}

// MARK: Sidebar layout

/// One category in a sidebar-style settings window.
public struct LumenSettingsCategory: Identifiable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let hue: LumenToken
    /// Extra words the search field matches, such as the names of the settings inside.
    public let keywords: [String]
    /// The names of the settings in the pane, as their rows title them. A search lists the ones that
    /// match under the category, and the pane marks those rows.
    public var settings: [String] = []
    public let content: () -> AnyView

    public init<Content: View>(id: String, title: String, systemImage: String, hue: LumenToken, keywords: [String] = [],
                               @ViewBuilder content: @escaping () -> Content) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
        self.keywords = keywords
        self.content = { AnyView(content()) }
    }

    public init<Content: View>(id: String, title: String, systemImage: String, hue: LumenToken, keywords: [String] = [],
                               settings: [String], @ViewBuilder content: @escaping () -> Content) {
        self.init(id: id, title: title, systemImage: systemImage, hue: hue, keywords: keywords, content: content)
        self.settings = settings
    }

    /// Whether `query` matches the title, a keyword or a setting (case-insensitive; empty matches all).
    public func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return needle.isEmpty || ([title] + keywords + settings).contains { $0.lowercased().contains(needle) }
    }

    /// The settings whose names contain `query`, in order.
    public func matchingSettings(_ query: String) -> [String] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return settings.filter { $0.lowercased().contains(needle) }
    }
}

extension EnvironmentValues {
    /// The Settings search, so rows whose titles match can mark themselves.
    @Entry var lumenSettingsQuery = ""
}

/// A complete settings window for two or many categories. Use with
/// `Settings { LumenSettingsSidebarView(categories) }.lumenSettingsScene()`.
/// Owns sidebar surfaces, search, selection history, navigation chrome, tint and content sizing.
/// Keep the pane's header; do not add a second toolbar title or rebuild this root from its parts.
public struct LumenSettingsSidebarView: View {
    private let categories: [LumenSettingsCategory]
    private var externalSelection: Binding<String?>?
    @State private var selection: String?
    @State private var query = ""
    @FocusState private var sidebarFocused: Bool
    @State private var history = LumenSettingsHistory()
    @State private var measuredHeights: [String: CGFloat] = [:]
    @State private var fallbackHeights: [String: CGFloat] = [:]
    private var sizingHeights: [String: CGFloat] {
        fallbackHeights.merging(measuredHeights, uniquingKeysWith: { _, natural in natural })
    }
    private var initialIdealSize: CGSize {
        LumenSettingsSizing.idealSize(heights: Array(sizingHeights.values), preferred: preferredSize, visibleHeight: nil)
    }
    @Environment(\.lumenSettingsPreferredSize) private var preferredSize
    @Environment(\.lumenSettingsSizesWindow) private var sizesWindow
    /// Set by an enclosing `lumenPaletteRoot`, whose bridge then owns the native toolbar style.
    @Environment(\.lumenWindowRootScope) private var paletteRootScope

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenResolvedChromeStyle) private var chrome
    @Environment(\.controlActiveState) private var activeState

    public static let sidebarMinWidth: CGFloat = 200
    public static let detailMinWidth: CGFloat = 360
    /// Minimum width accommodates the sidebar, pane and native navigation controls.
    public static let windowMinWidth: CGFloat = 680
    public static let windowIdealWidth: CGFloat = 820

    /// `selection` is the initial category ID. Unknown IDs fall back to the first category.
    public init(_ categories: [LumenSettingsCategory], selection: String? = nil) {
        self.categories = categories
        _selection = State(initialValue: Self.validSelection(selection, in: categories))
    }

    /// Programmatic selection shares the sidebar's navigation history. Unknown or removed IDs
    /// fall back to the first category; an empty category collection shows the empty state.
    public init(_ categories: [LumenSettingsCategory], selection: Binding<String?>) {
        self.init(categories, selection: selection.wrappedValue)
        externalSelection = selection
    }

    /// Explicit initial-selection spelling for hosts that also use binding-based selection.
    public init(_ categories: [LumenSettingsCategory], initialSelection: String?) {
        self.init(categories, selection: initialSelection)
    }

    static func validSelection(_ id: String?, in categories: [LumenSettingsCategory]) -> String? {
        categories.first(where: { $0.id == id })?.id ?? categories.first?.id
    }

    private var categorySelection: Binding<String?> {
        Binding(get: { selection }, set: { visit($0) })
    }

    private func visit(_ next: String?) {
        guard next != selection else { return }
        history.visit(from: categories.contains(where: { $0.id == selection }) ? selection : nil, to: next)
        selection = next
    }

    private func move(backward: Bool) {
        let next = backward ? history.goBack(from: selection) : history.goForward(from: selection)
        guard let next else { return }
        // A historical category remains reachable even when the current query hides it.
        if categories.first(where: { $0.id == next })?.matches(query) == false { query = "" }
        selection = next
    }

    public var body: some View {
        let shown = categories.filter { $0.matches(query) }
        // The category sidebar is always visible, as in System Settings: there is no sidebar
        // toggle, writes from the split view are ignored and the native sidebar item cannot
        // collapse (see `ChromeView.configureSidebar`). The window minimum exceeds both columns'
        // minimums, so the split view never collapses the sidebar to fit.
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(shown, selection: categorySelection) { category in
                Label {
                    VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                        Text(category.title).font(metrics.typography.body).fontWeight(.regular)
                        let found = category.matchingSettings(query)
                        if !found.isEmpty {
                            Text(found.joined(separator: " · ")).font(metrics.typography.caption)
                                .foregroundStyle(palette[selection == category.id && activeState == .key
                                    ? .accentFilledForeground : .sidebarSecondaryForeground]).lineLimit(1).truncationMode(.middle)
                                .help(found.joined(separator: " · "))
                        }
                    }
                } icon: {
                    LumenIconTile(category.systemImage, hue: category.hue, size: metrics.layout.tileRow)
                }
                .foregroundStyle(palette[selection == category.id && activeState == .key
                    ? .accentFilledForeground : .sidebarForeground])
                .frame(minHeight: metrics.layout.settingsRowHeight)
                .listRowInsets(EdgeInsets(top: 0, leading: metrics.spacing.s5,
                                          bottom: 0, trailing: metrics.spacing.s5))
                .listRowBackground(
                    RoundedRectangle(cornerRadius: metrics.radius.sm, style: .continuous)
                        .fill(selection == category.id
                              ? palette[activeState == .key ? .accentFilled : .settingsRowSelectedInactive]
                              : .clear)
                        .padding(.horizontal, (metrics.spacing.s4 + metrics.spacing.s5) / 2)
                )
                .tag(category.id)
            }
            .listStyle(.sidebar)
            .focused($sidebarFocused)
            .environment(\.defaultMinListRowHeight, metrics.layout.settingsRowHeight)
            .scrollContentBackground(.automatic)
            .searchable(text: $query, placement: .sidebar, prompt: lumenLocalized(String(localized: "Search Settings", bundle: .module, comment: "Settings display text.")))
            .onChange(of: query) { _, text in
                let matching = categories.filter { $0.matches(text) }
                if !matching.contains(where: { $0.id == selection }) { visit(matching.first?.id) }
            }
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: Self.sidebarMinWidth, ideal: 220, max: 280)
        } detail: {
            ZStack(alignment: .topLeading) {
                // Keep each category mounted once: every natural height is measured at the same
                // detail width, without duplicate onAppear/task side effects when navigating.
                ForEach(categories) { category in
                    category.content()
                        .modifier(LumenSettingsNaturalHeight(isFallback: true))
                        .environment(\.lumenSettingsMeasurementID, category.id)
                        .lumenSettingsQuery(query)
                        // Rows reach the edge of a plain `Form` as they do in a `LumenSettingsPane`.
                        .environment(\.lumenSettingsRowsFillForm, true)
                        .opacity(category.id == selection && category.matches(query) ? 1 : 0)
                        .allowsHitTesting(category.id == selection && category.matches(query))
                        .accessibilityHidden(category.id != selection || !category.matches(query))
                }
                if !shown.contains(where: { $0.id == selection }) {
                    LumenEmptyState(systemImage: "magnifyingglass", title: lumenLocalized(String(localized: "No matching settings", bundle: .module, comment: "Settings display text.")),
                                    message: lumenLocalized(String(localized: "Try a different word, or clear the search.", bundle: .module, comment: "Settings display text.")), link: LumenAction(lumenLocalized(String(localized: "Clear search", bundle: .module, comment: "Settings display text."))) { query = "" })
                }
            }
            .frame(minWidth: Self.detailMinWidth, maxWidth: .infinity, maxHeight: .infinity)
            .background(palette[.panelBackground])
            .navigationSplitViewColumnWidth(min: Self.detailMinWidth, ideal: Self.detailMinWidth + 120)
        }
        .navigationSplitViewStyle(.balanced)
        .defaultFocus($sidebarFocused, true, priority: .userInitiated)
        .toolbar {
            ToolbarItem(id: "lumen.settings.history", placement: .navigation) {
                HStack(spacing: metrics.spacing.s1) {
                    // Back and Forward are toolbar icons like every other top-bar button,
                    // and native NSButtons, so AppKit keeps their names, enabled state and ⌘[ / ⌘].
                    // `.disabled` keeps SwiftUI's own enabled state (which it writes to the control) in step.
                    LumenToolbarIconNativeButton(title: lumenLocalized(String(localized: "Back", bundle: .module, comment: "Settings tooltip.")),
                                                 systemImage: "chevron.backward", isEnabled: history.canGoBack,
                                                 keyEquivalent: "[", modifiers: .command) { move(backward: true) }
                        .disabled(!history.canGoBack)
                    LumenToolbarIconNativeButton(title: lumenLocalized(String(localized: "Forward", bundle: .module, comment: "Settings tooltip.")),
                                                 systemImage: "chevron.forward", isEnabled: history.canGoForward,
                                                 keyEquivalent: "]", modifiers: .command) { move(backward: false) }
                        .disabled(!history.canGoForward)
                }
                // The item hugs its two buttons, so the platter has no dead middle in any layout.
                .fixedSize()
                .controlSize(.regular)
                // As direct children of the toolbar item viewer, AppKit reports the second button's
                // plain AXDescription as the first's ("Back" twice). Grouping them gives each its own name.
                .accessibilityElement(children: .contain)
            }
            .lumenToolbarPlatter(chrome)
        }
        .preference(key: LumenSettingsRootKey.self, value: true)
        // The scaffold's own chrome modifier reads the Settings marker, so a host without a
        // palette root or `lumenSettingsScene()` still gets native Settings chrome, not the glow.
        .lumenWindowChrome()
        .environment(\.lumenSettingsWindow, true)
        .background(LumenSettingsNativeChrome(heights: sizingHeights, categoryIDs: categories.map(\.id),
                                               preferred: preferredSize, sizesWindow: sizesWindow,
                                               rootScope: paletteRootScope))
        .navigationTitle(categories.first(where: { $0.id == selection })?.title ?? lumenLocalized(String(localized: "Settings", bundle: .module, comment: "Settings display text.")))
        .frame(minWidth: Self.windowMinWidth, idealWidth: initialIdealSize.width,
               minHeight: LumenSettingsSizing.minimumHeight,
               idealHeight: initialIdealSize.height)
        .lumenOwnsWindowTop()
        .lumenScaffoldMargin(metrics.spacing.s6)
        .onPreferenceChange(LumenSettingsNaturalHeightKey.self) { measuredHeights = $0 }
        .onPreferenceChange(LumenSettingsFallbackHeightKey.self) { fallbackHeights = $0 }
        .tint(palette[.accent])
        .onAppear {
            sidebarFocused = true
            synchronizeSelection()
        }
        .onChange(of: selection) { _, _ in
            sidebarFocused = true
            synchronizeSelection()
        }
        .onChange(of: externalSelection?.wrappedValue) { _, next in
            guard externalSelection != nil, next != selection else { return }
            let valid = Self.validSelection(next, in: categories)
            if categories.first(where: { $0.id == valid })?.matches(query) == false { query = "" }
            visit(valid)
            synchronizeSelection()
        }
        .onChange(of: categories.map(\.id)) { _, ids in
            history.retain(ids)
            if !ids.contains(selection ?? "") {
                visit(categories.first(where: { $0.matches(query) })?.id)
            }
            history.discardCurrent(selection)
        }
    }

    private func synchronizeSelection() {
        if let externalSelection, externalSelection.wrappedValue != selection {
            externalSelection.wrappedValue = selection
        }
    }

}

public extension View {
    /// Supplies a search query to settings rows in a custom embedded pane. A stock settings
    /// window propagates its search automatically; hosts need not rebuild its sidebar.
    func lumenSettingsQuery(_ query: String) -> some View {
        environment(\.lumenSettingsQuery, query)
    }
}

public extension Scene {
    /// Completes the stock settings root's window contract. The native unified toolbar puts the
    /// category's title beside Back and Forward. The root owns its palette-derived tint,
    /// because Settings does not inherit the main window's view environment.
    func lumenSettingsScene() -> some Scene {
        windowStyle(.titleBar)
            .environment(\.lumenSettingsWindow, true)
            .windowToolbarStyle(.unified)
            .defaultSize(width: LumenSettingsSidebarView.windowIdealWidth,
                         height: LumenSettingsSizing.minimumHeight)
            .windowResizability(.contentMinSize)
    }
}

/// Owns the settings content size and sidebar selection appearance. Native toolbar style
/// belongs to the shared palette-root bridge, including for app-built Settings roots. When no
/// palette root encloses the scaffold, the scaffold is that single owner, so its window is still
/// one unified row (the Settings scene's own default is the two-row `.preference` style).
private struct LumenSettingsNativeChrome: NSViewRepresentable {
    let heights: [String: CGFloat]
    let categoryIDs: [String]
    let preferred: CGSize?
    let sizesWindow: Bool
    let rootScope: LumenWindowRootScope?
    func makeNSView(context: Context) -> ChromeView { ChromeView() }
    func updateNSView(_ nsView: ChromeView, context: Context) {
        nsView.rootScope = rootScope
        nsView.updateSizing(heights: heights, categoryIDs: categoryIDs, preferred: preferred, enabled: sizesWindow)
        nsView.scheduleConfiguration()
    }
    static func dismantleNSView(_ nsView: ChromeView, coordinator: ()) { nsView.detach(removingFromHierarchy: true) }

    final class ChromeView: NSView, LumenOwnedInkSource {
        // This bridge configures native chrome and sizing; its transparent frame paints no ink.
        var ownedInkRects: [CGRect] { [] }
        private weak var ownedWindow: NSWindow?
        private var visibility: NSKeyValueObservation?
        private var scheduled = false
        private weak var sidebarTable: NSTableView?
        private var originalSelectionStyle: NSTableView.SelectionHighlightStyle?
        private weak var pinnedSidebarItem: NSSplitViewItem?
        private var sidebarCollapseObservation: NSKeyValueObservation?
        private var frameBeforeSidebarCollapse: NSRect?
        private var heights: [String: CGFloat] = [:]
        private var categoryIDs: [String] = []
        private var preferred: CGSize?
        private var sizesWindow = true
        private var sizedWindow = false
        private var pendingSize: DispatchWorkItem?
        var rootScope: LumenWindowRootScope?

        func updateSizing(heights: [String: CGFloat], categoryIDs: [String], preferred: CGSize?, enabled: Bool) {
            guard self.heights != heights || self.categoryIDs != categoryIDs || self.preferred != preferred || sizesWindow != enabled else { return }
            self.heights = heights
            self.categoryIDs = categoryIDs
            self.preferred = preferred
            sizesWindow = enabled
            // updateNSView only copies inputs; native geometry changes run on the next turn.
            scheduleConfiguration()
        }

        private func scheduleInitialSize() {
            pendingSize?.cancel()
            guard sizesWindow, !sizedWindow, let window = ownedWindow,
                  LumenNativeWindowChrome.setsUp(window, for: rootScope) else { return }
            // Resolve a host's width before measuring wrapped pane content.
            let width = LumenSettingsSizing.idealSize(heights: [], preferred: preferred, visibleHeight: nil).width
            if preferred != nil, abs(window.contentLayoutRect.width - width) > 0.5 {
                var frame = window.frame
                frame.size.width = width
                window.setFrame(frame, display: false)
            }
            guard categoryIDs.allSatisfy({ (heights[$0] ?? 0) > 0 }) else { return }
            let work = DispatchWorkItem { [weak self, weak window] in
                guard let self, let window, window === self.ownedWindow, !window.inLiveResize,
                      self.sizesWindow, !self.sizedWindow,
                      LumenNativeWindowChrome.setsUp(window, for: self.rootScope) else { return }
                self.sizedWindow = true
                let band = window.frame.height - window.contentLayoutRect.height
                let size = LumenSettingsSizing.idealSize(heights: Array(self.heights.values), preferred: self.preferred,
                                                       visibleHeight: window.screen?.visibleFrame.height, toolbarHeight: band)
                var frame = window.frame
                frame.origin.y += frame.height - size.height - band
                frame.size = CGSize(width: size.width, height: size.height + band)
                if let screen = window.screen {
                    frame.origin.y = max(screen.visibleFrame.minY, min(frame.origin.y, screen.visibleFrame.maxY - frame.height))
                }
                window.setFrame(frame, display: false)
            }
            pendingSize = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window !== ownedWindow else { return }
            detach()
            guard let window else { return }
            ownedWindow = window
            visibility = window.observe(\.isVisible) { [weak self] window, _ in
                MainActor.assumeIsolated { if window.isVisible { self?.scheduleConfiguration() } }
            }
            scheduleConfiguration()
        }

        func scheduleConfiguration() {
            guard !scheduled else { return }
            scheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.scheduled = false
                guard let window = self.ownedWindow, window === self.window else { return }
                self.configureWindowStyle(window)
                self.configureSidebar(in: window.contentView)
                self.scheduleInitialSize()
            }
        }

        private func configureWindowStyle(_ window: NSWindow) {
            guard rootScope == nil, LumenNativeWindowChrome.setsUp(window, for: nil) else {
                return LumenNativeWindowChrome.remove(self, from: window)
            }
            // The category sidebar is always visible, so its material owns the title bar band.
            LumenNativeWindowChrome.of(window).set(.init(hasNativeSidebar: true, settings: true), for: self)
        }

        private func sourceList(in view: NSView?) -> NSTableView? {
            guard let view else { return nil }
            if let table = view as? NSTableView, table.effectiveStyle == .sourceList { return table }
            return view.subviews.lazy.compactMap { self.sourceList(in: $0) }.first
        }

        private func configureSidebar(in view: NSView?) {
            guard let table = sourceList(in: view) else { return }
            pinSidebar(containing: table)
            if table !== sidebarTable {
                restoreSelectionStyle()
                sidebarTable = table
                originalSelectionStyle = table.selectionHighlightStyle
                // The native table attaches after SwiftUI evaluates default focus. Establish the
                // same initial target once, after the detail fields have joined the window.
                ownedWindow?.initialFirstResponder = table
                ownedWindow?.makeFirstResponder(table)
            }
            // Keep native selection, keyboard navigation and table semantics. Only the fill
            // comes from the row's palette role instead of AppKit's grey selection material.
            table.selectionHighlightStyle = .none
        }

        /// The category sidebar never collapses: not by dragging the divider, not through View ›
        /// Toggle Sidebar, and not when the window narrows. The split view item belongs to this
        /// scaffold's own NavigationSplitView and goes away with it, so nothing is restored.
        private func pinSidebar(containing table: NSTableView) {
            var view: NSView? = table.superview
            while let current = view {
                if let split = current as? NSSplitView, let controller = split.delegate as? NSSplitViewController {
                    for item in controller.splitViewItems where item.behavior == .sidebar {
                        if item.canCollapse { item.canCollapse = false }
                        // A collapse the guard below undoes must not leave the window resized.
                        if item.collapseBehavior != .preferResizingSiblingsWithFixedSplitView {
                            item.collapseBehavior = .preferResizingSiblingsWithFixedSplitView
                        }
                        if item.isCollapsed { item.isCollapsed = false }
                        observeCollapse(of: item)
                    }
                    return
                }
                view = current.superview
            }
        }

        /// `canCollapse` stops the divider drag but not View › Toggle Sidebar, which collapses the
        /// item programmatically. Undo any collapse on the next turn of the run loop so the menu
        /// command cannot leave Settings without its categories and with no control to restore them.
        private func observeCollapse(of item: NSSplitViewItem) {
            guard pinnedSidebarItem !== item else { return }
            pinnedSidebarItem = item
            sidebarCollapseObservation = item.observe(\.isCollapsed, options: [.new, .prior]) { [weak self] _, change in
                if change.isPrior {
                    // Taken just before the change: the undo below puts the window back at this frame.
                    let frame = MainActor.assumeIsolated { self?.ownedWindow?.frame }
                    MainActor.assumeIsolated { self?.frameBeforeSidebarCollapse = frame }
                    return
                }
                guard change.newValue == true else { return }
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    let frame = self.frameBeforeSidebarCollapse
                    self.pinnedSidebarItem?.isCollapsed = false
                    if let frame, let window = self.ownedWindow, window.frame != frame {
                        window.setFrame(frame, display: true)
                    }
                }
            }
        }

        private func restoreSelectionStyle(removingFromHierarchy: Bool = false) {
            defer {
                sidebarTable = nil
                originalSelectionStyle = nil
            }
            // A selection-style assignment reloads AppKit's rows. During dismantle that can
            // reenter SwiftUI's already-invalidating row graph, even before window becomes nil.
            guard !removingFromHierarchy, let table = sidebarTable, let originalSelectionStyle,
                  let window = table.window, window === ownedWindow,
                  let parent = table.superview, let content = window.contentView,
                  table.isDescendant(of: content), table.selectionHighlightStyle == .none else { return }
            DispatchQueue.main.async { [weak self, weak table, weak window, weak parent] in
                guard let self, let table, let window, let parent,
                      self.ownedWindow === window, self.window === window,
                      self.sidebarTable !== table, table.window === window,
                      table.superview === parent, let content = window.contentView,
                      table.isDescendant(of: content), table.selectionHighlightStyle == .none else { return }
                table.selectionHighlightStyle = originalSelectionStyle
            }
        }

        func detach(removingFromHierarchy: Bool = false) {
            pendingSize?.cancel()
            pendingSize = nil
            sizedWindow = false
            sidebarCollapseObservation = nil
            pinnedSidebarItem = nil
            restoreSelectionStyle(removingFromHierarchy: removingFromHierarchy || window !== ownedWindow)
            LumenNativeWindowChrome.remove(self, from: ownedWindow)
            visibility = nil
            ownedWindow = nil
        }
    }
}

/// Value history tracks category destinations independently of the host binding.
struct LumenSettingsHistory {
    private(set) var back: [String] = []
    private(set) var forward: [String] = []
    var canGoBack: Bool { !back.isEmpty }
    var canGoForward: Bool { !forward.isEmpty }

    mutating func visit(from current: String?, to next: String?) {
        guard current != next else { return }
        if let current { back.append(current) }
        forward.removeAll()
    }
    mutating func goBack(from current: String?) -> String? {
        while back.last == current, !back.isEmpty { back.removeLast() }
        guard let previous = back.popLast() else { return nil }
        if let current { forward.append(current) }
        return previous
    }
    mutating func goForward(from current: String?) -> String? {
        while forward.last == current, !forward.isEmpty { forward.removeLast() }
        guard let next = forward.popLast() else { return nil }
        if let current { back.append(current) }
        return next
    }
    mutating func discardCurrent(_ current: String?) {
        while back.last == current, !back.isEmpty { back.removeLast() }
        while forward.last == current, !forward.isEmpty { forward.removeLast() }
    }
    mutating func retain(_ ids: [String]) {
        let valid = Set(ids)
        back.removeAll { !valid.contains($0) }
        forward.removeAll { !valid.contains($0) }
    }
}

/// A ready-made Appearance pane: row density, the system accent switch and the theme gallery,
/// each applied at once and saved through the store (density and accent persist only in a store
/// that persists its selection). Pair it with `.lumenDensityRoot(store:)` on the app's windows.
public struct LumenAppearanceSettings: View {
    /// The store passed to `init(store:showsGallery:)`; `nil` uses the window's (`\.lumenStore`).
    private let explicitStore: LumenThemeStore?
    private let showsGallery: Bool
    private var textScale: Binding<Double>? = nil
    private var textScaleSteps: [Double] = []
    @Environment(\.lumenStore) private var environmentStore

    /// Settings for the store of the window they appear in: the one `.lumenPaletteRoot(store:)`
    /// injected.
    /// - Parameter showsGallery: `false` for apps that show the gallery in a pane of its own.
    public init(showsGallery: Bool = true) {
        explicitStore = nil
        self.showsGallery = showsGallery
    }

    /// Settings for `store`. Without a store argument, `init(showsGallery:)` (the window's store)
    /// is chosen.
    /// - Parameter showsGallery: `false` for apps that show the gallery in a pane of its own.
    public init(store: LumenThemeStore = .active, showsGallery: Bool = true) {
        explicitStore = store
        self.showsGallery = showsGallery
    }

    /// Settings for the window's store, with an app-owned text-scale preference.
    /// Apply the preference with `.lumenTextScale(_:)` at each window root.
    /// - Parameter textScaleSteps: Distinct scale choices, in display order.
    public init(textScale: Binding<Double>, textScaleSteps: [Double] = [1, 1.15, 1.3],
                showsGallery: Bool = true) {
        explicitStore = nil
        self.showsGallery = showsGallery
        self.textScale = textScale
        self.textScaleSteps = textScaleSteps
    }

    /// Settings for `store`, with an app-owned text-scale preference.
    /// Apply the preference with `.lumenTextScale(_:)` at each window root.
    /// - Parameter textScaleSteps: Distinct scale choices, in display order.
    public init(store: LumenThemeStore, textScale: Binding<Double>,
                textScaleSteps: [Double] = [1, 1.15, 1.3], showsGallery: Bool = true) {
        explicitStore = store
        self.showsGallery = showsGallery
        self.textScale = textScale
        self.textScaleSteps = textScaleSteps
    }

    public var body: some View {
        let store = explicitStore ?? environmentStore
        // Keyed by the store, so the density storage follows a store swapped in the environment.
        // Its own width class, so its boxes share the pane padding of a `LumenSettingsPane`.
        GeometryReader { geometry in
            LumenAppearanceSettingsForm(store: store, showsGallery: showsGallery,
                                        textScale: textScale, textScaleSteps: textScaleSteps)
                .id(ObjectIdentifier(store))
                .environment(\.lumenSettingsWidthClass, LumenSettingsWidthClass(width: geometry.size.width))
        }
    }
}

private struct LumenAppearanceSettingsForm: View {
    let store: LumenThemeStore
    let showsGallery: Bool
    let textScale: Binding<Double>?
    let textScaleSteps: [Double]
    @AppStorage private var densityRaw: String

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenSettingsWidthClass) private var widthClass

    init(store: LumenThemeStore, showsGallery: Bool, textScale: Binding<Double>?, textScaleSteps: [Double]) {
        self.store = store
        self.showsGallery = showsGallery
        self.textScale = textScale
        self.textScaleSteps = textScaleSteps
        _densityRaw = AppStorage(wrappedValue: LumenDensity.regular.rawValue, store.configuration.densityDefaultsKey,
                                 store: store.configuration.defaults)
    }

    var body: some View {
        Form {
            Section {
                if let textScale {
                    LabeledContent(lumenLocalized(String(localized: "Text scale", bundle: .module, comment: "Settings control text."))) {
                        LumenModeSwitcher(selection: textScale, options: textScaleSteps, style: .pill,
                                          title: { "\($0)×" })
                            .lumenModeSwitcherPlacement(.content)
                    }
                }
                // Lumen's own controls in Lumen's own settings: the pill switcher and the themed checkbox.
                LabeledContent(lumenLocalized(String(localized: "Density", bundle: .module, comment: "Settings control text."))) {
                    LumenModeSwitcher(selection: $densityRaw, options: LumenDensity.allCases.map(\.rawValue), style: .pill,
                                      title: { LumenDensity(rawValue: $0)?.label ?? $0 })
                        .lumenModeSwitcherPlacement(.content)
                }
                .disabled(!store.persistsSelection)
                Toggle(lumenLocalized(String(localized: "Use the system accent color", bundle: .module, comment: "Settings control text.")), isOn: Binding(get: { store.usesSystemAccent }, set: { store.setUsesSystemAccent($0) }))
                    .toggleStyle(.lumenCheckbox)
            } header: {
                LumenSettingsHeader(lumenLocalized(String(localized: "Appearance", bundle: .module, comment: "Appearance settings heading.")), systemImage: "paintpalette.fill", hue: .hueViolet,
                                    summary: lumenLocalized(String(localized: "Theme, accent and how tightly rows are packed.", bundle: .module, comment: "Description of appearance settings.")))
                    .padding(.bottom, metrics.spacing.s3)
                    // At the box edge, as in `LumenSettingsPane`.
                    .padding(.leading, -LumenGroupedFormInsets.row)
            }
            if showsGallery {
                Section(lumenLocalized(String(localized: "Theme", bundle: .module, comment: "Theme selection section."))) { LumenThemeGallery(store: store) }
            }
        }
        .formStyle(.grouped)
        .contentMargins(.horizontal, max(0, widthClass.horizontalPadding(metrics) - LumenGroupedFormInsets.box),
                        for: .scrollContent)
        .contentMargins(.bottom, metrics.spacing.s9, for: .scrollContent)
        .modifier(LumenSettingsFormMeasure())
        .scrollContentBackground(.hidden)
        // The same readable column as `LumenSettingsPane`.
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(palette[.panelBackground])
    }
}

extension EnvironmentValues {
    @Entry var lumenSettingsPaneOwnsMeasure = false
    /// True in the pages of a settings window: rows go to the edge of a plain `Form`, and nothing else changes.
    @Entry var lumenSettingsRowsFillForm = false
}
