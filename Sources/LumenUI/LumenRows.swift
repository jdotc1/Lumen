import AppKit
import SwiftUI
import LumenTokens

// Rows in source lists and content lists, the way macOS draws them: a selection that goes quiet in
// an inactive window, a hover fill, a focus ring, and dimmed disabled rows, all from the theme. One
// place decides these, so every app's rows agree.

/// What a row is showing, in the order macOS resolves it.
public enum LumenRowState: Hashable, Sendable {
    case disabled, selected, selectedInactive, focused, hovered, normal

    /// The state for a row from its flags: disabled wins, then selection (quiet in an inactive
    /// window), then keyboard focus, then hover.
    public static func resolve(isSelected: Bool, isFocused: Bool = false, isHovered: Bool = false,
                               isEnabled: Bool = true, isActiveWindow: Bool = true) -> LumenRowState {
        guard isEnabled else { return .disabled }
        if isSelected { return isActiveWindow ? .selected : .selectedInactive }
        if isFocused { return .focused }
        return isHovered ? .hovered : .normal
    }

    public var isSelected: Bool { self == .selected || self == .selectedInactive }
}

/// Where a row lives: a sidebar or source list (the sidebar's roles) or a content list on the canvas.
public enum LumenRowContext: Hashable, Sendable {
    case sidebar, content
}

/// The row colors for a state and context, from a palette.
public struct LumenRowColors {
    public let fill: Color
    public let primary: Color
    public let secondary: Color

    /// How strongly a selected row's detail line shows its title's color: the title's quieter self.
    public static let selectedSecondaryOpacity: Double = 0.76

    public init(_ state: LumenRowState, context: LumenRowContext, palette: LumenResolvedPalette) {
        let sidebar = context == .sidebar
        switch state {
        case .selected:
            fill = palette[sidebar ? .sidebarRowSelected : .bgSelected]
        case .selectedInactive:
            fill = palette[sidebar ? .sidebarRowSelectedInactive : .bgSelectedInactive]
        case .hovered:
            fill = palette[sidebar ? .sidebarRowHover : .bgHover]
        case .focused, .disabled, .normal:
            // Keyboard focus is the ring alone (a ring on a gray fill reads as two states at once).
            fill = .clear
        }
        let primaryToken: LumenToken = sidebar ? .sidebarForeground : .fgPrimary
        let secondaryToken: LumenToken = sidebar ? .sidebarSecondaryForeground : .fgSecondary
        switch state {
        case .disabled:
            primary = palette[.fgDisabled]
            secondary = palette[.fgDisabled]
        case .selected:
            // On the active selection the detail line reads as the title's quieter self (76%), as
            // macOS source lists do; inactive selections fall back to the plain secondary color.
            primary = palette[primaryToken]
            secondary = palette[primaryToken].opacity(Self.selectedSecondaryOpacity)
        default:
            primary = palette[primaryToken]
            secondary = palette[secondaryToken]
        }
    }
}

public extension View {
    /// A row's fill for `state`: the selection, quiet when the window is inactive; the hover fill;
    /// a focus ring for keyboard focus. Read the matching text colors from `LumenRowColors`.
    func lumenRowBackground(_ state: LumenRowState, context: LumenRowContext = .content) -> some View {
        modifier(LumenRowBackground(state: state, context: context))
    }
}

struct LumenRowBackground: ViewModifier {
    let state: LumenRowState
    let context: LumenRowContext
    /// The rows above and below are selected too: the plate runs on to them without corners.
    var joinsAbove = false
    var joinsBelow = false
    /// How far the plate reaches up to the row above when they join, over the line between them.
    var gap: CGFloat = 0
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: metrics.radius.sm, style: .continuous)
        let fill = LumenRowColors(state, context: context, palette: palette).fill
        content
            .background {
                if joinsAbove || joinsBelow {
                    let top = joinsAbove ? 0 : metrics.radius.sm, bottom = joinsBelow ? 0 : metrics.radius.sm
                    UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom,
                                           topTrailingRadius: top, style: .continuous)
                        .fill(fill)
                        .padding(.top, joinsAbove ? -gap : 0)
                } else {
                    shape.fill(fill)
                }
            }
            .overlay { shape.strokeBorder(palette[.borderFocus], lineWidth: metrics.stroke.focus).opacity(state == .focused ? 1 : 0) }
    }
}

/// A list row: an icon (a tile when it has a hue), a title, an optional detail, and an optional
/// trailing count or badge, at the density's height. It tracks hover and the window's active state
/// itself; the list owns selection.
public struct LumenListRow<Trailing: View>: View {
    private let title: String
    private let detail: String?
    private let systemImage: String?
    private let hue: LumenToken?
    private let isSelected: Bool
    private let isFocused: Bool
    private let explicitContext: LumenRowContext?
    @Environment(\.lumenSidebarRows) private var sidebarRows
    @Environment(\.lumenSidebarRowInset) private var sidebarRowInset
    /// In an outline the row is its content: the outline draws the plate and knows what is selected.
    @Environment(\.lumenOutlineRow) private var surroundingOutline
    /// The row got the outline's environment but isn't in the outline's row: it is in a popover or a sheet from there.
    @State private var isPresentedFromOutline = false
    private var outline: LumenOutlineRowState? { isPresentedFromOutline ? nil : surroundingOutline }
    private var context: LumenRowContext { outline?.context ?? explicitContext ?? (sidebarRows ? .sidebar : .content) }
    private let monospaced: Bool
    private let trailing: Trailing

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenDensity) private var density
    @Environment(\.lumenCodeFont) private var codeFont
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false
    @Environment(\.lumenForcedHover) private var forcedHover   // hover states in tests

    /// Infers sidebar styling inside a stacked sidebar and content styling elsewhere.
    public init(_ title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil,
                isSelected: Bool = false, isFocused: Bool = false,
                monospaced: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.init(title, detail: detail, systemImage: systemImage, hue: hue, isSelected: isSelected, isFocused: isFocused,
                  context: Optional<LumenRowContext>.none, monospaced: monospaced, trailing: trailing)
    }

    /// Uses the given context even when the row is inside a sidebar.
    /// The no-context overload handles omitted arguments; this signature preserves the original API.
    /// - Parameters:
    ///   - monospaced: the title in the code font (symbols, addresses).
    ///   - trailing: a count, badge or keycap at the trailing edge.
    public init(_ title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil,
                isSelected: Bool = false, isFocused: Bool = false, context: LumenRowContext = .content,
                monospaced: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.init(title, detail: detail, systemImage: systemImage, hue: hue, isSelected: isSelected, isFocused: isFocused,
                  context: Optional(context), monospaced: monospaced, trailing: trailing)
    }

    /// An optional explicit context; `nil` infers the row's surrounding sidebar or content area.
    public init(_ title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil,
                isSelected: Bool = false, isFocused: Bool = false, context: LumenRowContext?,
                monospaced: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.hue = hue
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.explicitContext = context
        self.monospaced = monospaced
        self.trailing = trailing()
    }

    public var body: some View {
        let isSelected = outline?.isSelected ?? isSelected
        let state = LumenRowState.resolve(isSelected: isSelected, isFocused: isFocused && outline == nil,
                                          isHovered: outline?.isHovered ?? (isHovered || forcedHover), isEnabled: isEnabled, isActiveWindow: appearsActive)
        let colors = LumenRowColors(state, context: context, palette: palette)
        HStack(spacing: metrics.spacing.s3) {
            if let systemImage {
                if let hue {
                    LumenIconTile(systemImage, hue: hue, size: detail == nil ? metrics.layout.tileMenu : metrics.layout.tileRowDetailed)
                } else {
                    LumenSymbol(systemImage).font(metrics.typography.body)
                        .foregroundStyle(palette[context == .sidebar ? .sidebarAccent : .accent].opacity(isEnabled ? 1 : metrics.layout.disabledOpacity))
                        .frame(width: metrics.iconSize.rowColumn)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                LumenSidebarTitle(title, font: monospaced ? (codeFont?.font() ?? metrics.typography.monoSmall) : metrics.typography.body,
                                  isSelected: isSelected, reservesSelectionWidth: context == .sidebar)
                    .foregroundStyle(colors.primary)
                if let detail {
                    // A monospaced row's detail is code too (an address), so its digits align row to row.
                    Text(detail)
                        .font(monospaced ? (codeFont?.font(sizeDelta: -1) ?? metrics.typography.monoCaption) : metrics.typography.caption)
                        .foregroundStyle(colors.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: metrics.spacing.s2)
            trailing.foregroundStyle(colors.secondary)
        }
        .padding(.horizontal, outline == nil ? metrics.spacing.s3 : 0)
        .frame(minHeight: detail == nil ? density.rowHeight(in: metrics.layout) : density.detailedRowHeight(in: metrics.layout))
        .lumenRowBackground(outline == nil ? state : .normal, context: context)
        .lumenReportsMarginElement("list-row-plate")
        .padding(.horizontal, context == .sidebar && outline == nil ? sidebarRowInset : 0)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onGeometryChange(for: Bool.self) { $0.bounds(of: .named(lumenOutlineRowSpace)) == nil } action: { isPresentedFromOutline = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension LumenListRow where Trailing == EmptyView {
    /// Infers sidebar styling inside a stacked sidebar and content styling elsewhere.
    init(_ title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil,
         isSelected: Bool = false, isFocused: Bool = false, monospaced: Bool = false) {
        self.init(title, detail: detail, systemImage: systemImage, hue: hue, isSelected: isSelected, isFocused: isFocused,
                  context: Optional<LumenRowContext>.none, monospaced: monospaced) { EmptyView() }
    }

    /// Uses the given context even when the row is inside a sidebar.
    init(_ title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil,
         isSelected: Bool = false, isFocused: Bool = false, context: LumenRowContext = .content, monospaced: Bool = false) {
        self.init(title, detail: detail, systemImage: systemImage, hue: hue, isSelected: isSelected, isFocused: isFocused,
                  context: context, monospaced: monospaced) { EmptyView() }
    }

    /// An optional explicit context; `nil` infers the row's surrounding sidebar or content area.
    init(_ title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil,
         isSelected: Bool = false, isFocused: Bool = false, context: LumenRowContext?, monospaced: Bool = false) {
        self.init(title, detail: detail, systemImage: systemImage, hue: hue, isSelected: isSelected, isFocused: isFocused,
                  context: context, monospaced: monospaced) { EmptyView() }
    }
}

/// A count at a row's trailing edge, in a quiet capsule.
public struct LumenCount: View {
    private let value: Int
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ value: Int) { self.value = value }

    /// PRINCIPLES "Proportion": a pill's ends reserve at least half its height, which at the
    /// caption size is more than its cap height; it grows with the text.
    private var endInset: CGFloat { max(metrics.spacing.s3, metrics.spacing.s4 * metrics.floatingTextGrowth) }

    public var body: some View {
        Text(value, format: .number)
            .lumenNumericText(value: value)
            .font(metrics.typography.caption.monospacedDigit())
            .lumenBarItem(value.formatted(), bar: "count", role: .pill, fontSize: 10,
                          pillInsets: CGSize(width: endInset, height: metrics.spacing.s1 / 2))
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, endInset)
            .padding(.vertical, metrics.spacing.s1 / 2)
            .background(palette[.bgInset], in: .capsule)
            .fixedSize().layoutPriority(2)
    }
}

// MARK: Code font

/// The font for code, addresses and other monospaced text, which people often choose for themselves
/// (SF Mono 12 by default). Store it as a string (`"Menlo:13"`, `"system:12"`) with `@AppStorage` and
/// provide it with `.lumenCodeFont(_:)`; Lumen's monospaced text (list rows, the log console,
/// property values) follows it.
public struct LumenCodeFont: Hashable, Sendable, RawRepresentable {
    /// A font family name, or `nil` for the system's monospaced font (SF Mono).
    public var family: String?
    public var size: CGFloat

    public static let sizeRange: ClosedRange<CGFloat> = 9...24
    public static let standard = LumenCodeFont(family: nil, size: 12)

    public init(family: String? = nil, size: CGFloat = 12) {
        self.family = family
        self.size = min(max(size, Self.sizeRange.lowerBound), Self.sizeRange.upperBound)
    }

    /// `"<family>:<size>"`, with `system` for the system font.
    public init?(rawValue: String) {
        let parts = rawValue.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, let size = Double(parts[1]) else { return nil }
        self.init(family: parts[0] == "system" ? nil : String(parts[0]), size: CGFloat(size))
    }

    public var rawValue: String { "\(family ?? "system"):\(Int(size))" }

    /// The SwiftUI font, `sizeDelta` points larger or smaller (bytes one point smaller, say).
    public func font(sizeDelta: CGFloat = 0, weight: Font.Weight = .regular) -> Font {
        let size = min(max(size + sizeDelta, Self.sizeRange.lowerBound), Self.sizeRange.upperBound)
        if let family { return .custom(family, fixedSize: size).weight(weight) }
        return .system(size: size, weight: weight, design: .monospaced)
    }

    /// The AppKit font, for text views; the system monospaced font when the family is missing.
    public func nsFont(sizeDelta: CGFloat = 0, weight: NSFont.Weight = .regular) -> NSFont {
        let size = min(max(size + sizeDelta, Self.sizeRange.lowerBound), Self.sizeRange.upperBound)
        if let family, let font = NSFont(name: family, size: size) ?? NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: size) {
            return font
        }
        return .monospacedSystemFont(ofSize: size, weight: weight)
    }

    /// Installed fixed-pitch font families, for a picker.
    @MainActor
    public static var monospacedFamilies: [String] {
        NSFontManager.shared.availableFontFamilies.filter { family in
            NSFont(name: family, size: 12)?.isFixedPitch == true
                || NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: 12)?.isFixedPitch == true
        }
    }
}

extension EnvironmentValues {
    /// The person's code font, when the app provides one (`.lumenCodeFont(_:)`); `nil` uses the
    /// metrics' monospaced fonts.
    @Entry public var lumenCodeFont: LumenCodeFont? = nil
}

public extension View {
    /// Provides the person's code font to Lumen's monospaced text in this subtree.
    func lumenCodeFont(_ font: LumenCodeFont?) -> some View {
        environment(\.lumenCodeFont, font)
    }
}

/// A Settings control for the code font: family (the system font first) and size.
public struct LumenCodeFontPicker: View {
    @Binding private var selection: LumenCodeFont
    @State private var families: [String] = []

    public init(selection: Binding<LumenCodeFont>) {
        _selection = selection
    }

    public var body: some View {
        LabeledContent(lumenLocalized(String(localized: "Code font", bundle: .module, comment: "Rows control text."))) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: metrics.spacing.s4) { familyPicker; sizePicker }
                VStack(alignment: .trailing, spacing: metrics.spacing.s2) { familyPicker; sizePicker }
            }
        }
        .task { families = LumenCodeFont.monospacedFamilies }
    }

    @Environment(\.lumenMetrics) private var metrics

    private var familyPicker: some View {
        LumenMenuButton {
            familyItem(nil, lumenLocalized(String(localized: "System (SF Mono)", bundle: .module, comment: "Rows display text.")))
            Divider()
            ForEach(families, id: \.self) { familyItem($0, $0) }
        } label: { LumenPopUpLabel(selection.family ?? lumenLocalized(String(localized: "System (SF Mono)", bundle: .module, comment: "Rows display text."))) }
        .accessibilityLabel(lumenLocalized(String(localized: "Family", bundle: .module, comment: "Rows control text.")))
        .accessibilityValue(selection.family ?? lumenLocalized(String(localized: "System (SF Mono)", bundle: .module, comment: "Rows display text.")))
    }

    private var sizePicker: some View {
        LumenNumberField(value: Binding(get: { Double(selection.size) }, set: { selection.size = CGFloat($0) }),
                         in: Double(LumenCodeFont.sizeRange.lowerBound)...Double(LumenCodeFont.sizeRange.upperBound),
                         unit: lumenLocalized(String(localized: "pt", bundle: .module, comment: "Rows display text.")))
    }

    private func familyItem(_ family: String?, _ title: String) -> some View {
        Button { selection.family = family } label: {
            if selection.family == family { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }
}

// MARK: Source list

/// One item in a source list.
public struct LumenSourceListItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let systemImage: String?
    public let hue: LumenToken?
    public let count: Int?
    /// Whether the item can be selected. A disabled item draws dimmed, ignores clicks, and ↑, ↓, Home and End skip it.
    public var isEnabled = true

    /// - Parameter hue: draws the icon as a tile in this hue; `nil` draws it in `sidebar.accent`.
    public init(id: String, title: String, detail: String? = nil, systemImage: String? = nil, hue: LumenToken? = nil, count: Int? = nil) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.hue = hue
        self.count = count
    }

    /// This item, enabled or disabled (it stays visible; a disabled item can't be selected).
    public func enabled(_ isEnabled: Bool) -> LumenSourceListItem {
        var copy = self
        copy.isEnabled = isEnabled
        return copy
    }
}

/// A titled group of source list items; an empty title draws no header.
public struct LumenSourceListSection: Identifiable, Sendable {
    public let title: String
    public let items: [LumenSourceListItem]
    public var id: String { ownID ?? (title.isEmpty ? "untitled" : title) }
    private let ownID: String?

    public init(_ title: String = "", items: [LumenSourceListItem]) {
        ownID = nil
        self.title = title
        self.items = items
    }

    /// A section with an identifier of its own, which stays the same when the title is renamed or translated.
    public init(id: String, _ title: String = "", items: [LumenSourceListItem]) {
        ownID = id
        self.title = title
        self.items = items
    }
}

/// A sidebar source list drawn in the theme: the selection in `sidebar.rowSelected` (quiet in an inactive
/// window) rather than the system's blue highlight, hover fills, density-driven rows. It's one keyboard
/// stop: ↑/↓ move the selection, Home and End jump to the ends.
public struct LumenSourceList: View {
    private let sections: [LumenSourceListSection]
    @Binding private var selection: String?
    private var swipes: [HorizontalEdge: LumenRowSwipe<String>] = [:]
    private var move: ((LumenListMove<String>) -> Void)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var focused: Bool

    public init(sections: [LumenSourceListSection], selection: Binding<String?>) {
        self.sections = sections
        _selection = selection
    }

    public init(_ items: [LumenSourceListItem], selection: Binding<String?>) {
        self.init(sections: [LumenSourceListSection(items: items)], selection: selection)
    }

    /// Lets people drag items to another place, in their own section or in another one. The move's group is the
    /// section's id; give sections ids of their own.
    public func onMove(_ action: @escaping (_ move: LumenListMove<String>) -> Void) -> LumenSourceList {
        var list = self
        list.move = action
        return list
    }

    /// Buttons that a swipe with two fingers over a row uncovers at one edge, for that row. A long swipe does what
    /// the first button does, unless `allowsFullSwipe` is false. Offer the same in a menu: not everyone
    /// has a trackpad.
    public func rowSwipeActions<Items: View>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true,
                                             @ViewBuilder _ actions: @escaping (String) -> Items) -> LumenSourceList {
        var list = self
        list.swipes[edge] = LumenRowSwipe(allowsFullSwipe: allowsFullSwipe) { AnyView(actions($0)) }
        return list
    }

    private var enabledIDs: [String] { sections.flatMap { $0.items.filter(\.isEnabled).map(\.id) } }

    public var body: some View {
        LumenSourceListScroll(scrollsTo: selection) { nativeSelectionInset in
            LazyVStack(alignment: .leading, spacing: 1) {
                ForEach(distinct: sections) { section in
                    if !section.title.isEmpty {
                        Text(section.title)
                            .lumenSectionLabel(.sidebarSecondaryForeground)
                            .lumenReportsMarginElement("source-list-heading-ink")
                            .padding(.horizontal, nativeSelectionInset)
                            .padding(.top, metrics.spacing.s4)
                            .padding(.bottom, metrics.spacing.s1)
                            .lumenReportsMarginElement("source-list-heading")
                            .accessibilityAddTraits(.isHeader)
                    }
                    lumenLazyRows(section.items, swipes: rendersOffscreen ? [:] : swipes,
                                  isReorderable: move != nil && !rendersOffscreen, collection: section.id) { item in
                        LumenListRow(item.title, detail: item.detail, systemImage: item.systemImage, hue: item.hue,
                                     isSelected: item.id == selection, isFocused: focused && item.id == selection, context: .sidebar) {
                            if let count = item.count { LumenCount(count) }
                        }
                        .lumenReportsMarginElement("source-list-row")
                        .id(item.id)
                        .opacity(item.isEnabled ? 1 : 0.4)
                        .onTapGesture { if item.isEnabled { selection = item.id } }
                        .accessibilityAddTraits(.isButton)
                        .disabled(!item.isEnabled)
                    }
                }
            }
            .modifier(Reorder(sections: sections, move: move, isEnabled: isEnabled))
            .modifier(LumenRowSwipeContainer(isActive: !swipes.isEmpty))
        }
        .focusable(interactions: .activate)
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { step(-1) }
        .onKeyPress(.downArrow) { step(1) }
        .onKeyPress(.home) { selection = enabledIDs.first; return .handled }
        .onKeyPress(.end) { selection = enabledIDs.last; return .handled }
        .lumenSidebarBackground()
        .accessibilityElement(children: .contain)
    }

    private func step(_ offset: Int) -> KeyPress.Result {
        selection = LumenSelectionStep.next(enabledIDs, from: selection, by: offset)
        return .handled
    }

    private struct Reorder: ViewModifier {
        let sections: [LumenSourceListSection]
        let move: ((LumenListMove<String>) -> Void)?
        let isEnabled: Bool
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

        func body(content: Content) -> some View {
            if let move, !rendersOffscreen {
                content.reorderContainer(for: LumenSourceListItem.self, in: String.self, isEnabled: isEnabled) { difference in
                    var before: String?
                    if case .before(let id) = difference.destination.position { before = id }
                    guard let change = LumenRowMoves.move(Set(difference.sources), before: before, into: difference.destination.collectionID,
                                                          groups: sections.map { ($0.id, $0.items.map(\.id)) }) else { return }
                    LumenMotion.perform(.reorder, metrics: metrics.motion, reduceMotion: reduceMotion) { move(change) }
                }
            } else {
                content
            }
        }
    }
}

/// How a sidebar's own list scrolls: under the title bar, with a scrim there, and rows inset as the system's
/// source lists inset theirs. For every list that is a sidebar (`LumenSourceList`, `LumenOutline`).
struct LumenSourceListScroll<ID: Hashable, Rows: View>: View {
    /// Brings this row into view when it changes.
    let scrollsTo: ID?
    @ViewBuilder let rows: (_ selectionInset: CGFloat) -> Rows

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    /// The system's usual inset until this window's is measured, so the list never waits for that.
    @State private var nativeSelectionInset = LumenNativeSourceListInsetReader.usualInset

    var body: some View {
        // As in LumenInspector: under a toolbar, the scroll view would inset its content by the
        // toolbar's height a second time. Extend it under the toolbar and pad by the measured inset.
        GeometryReader { geometry in
        ScrollViewReader { proxy in
            ScrollView {
                rows(nativeSelectionInset)
                // Fills its column and never pushes it: rows truncate their titles instead, so a
                // narrow column can't center the list and cut its leading edge. A list that still
                // can't fit (a long section label) reports itself.
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, metrics.spacing.s2)
                .padding(.top, geometry.safeAreaInsets.top)
                .lumenColumnWidthWatch("Source list", columnWidth: geometry.size.width)
            }
            .frame(width: geometry.size.width)
            .ignoresSafeArea(.container, edges: .top)
            // The scroll view runs under the titlebar, so scrolled rows would otherwise draw beneath
            // the window buttons. A scrim in the sidebar fill covers that band; rows fade out below it.
            // An overlay's content keeps the safe area even though its host ignores it: without its
            // own `ignoresSafeArea` the scrim would sit one titlebar-height below the titlebar, hiding the
            // first rows and leaving the window buttons over scrolled rows.
            .overlay(alignment: .top) {
                LumenSourceListTopScrim(height: geometry.safeAreaInsets.top, color: palette[.sidebarBackground])
                    .lumenReportsMarginElement("source-list-top-scrim")
                    .ignoresSafeArea(.container, edges: .top)
            }
            .onChange(of: scrollsTo) { _, id in if let id { proxy.scrollTo(id) } }
        }
        }
        .background {
            LumenNativeSourceListInsetReader { nativeSelectionInset = $0 }
        }
        .environment(\.lumenSidebarRowInset, nativeSelectionInset)
        .lumenScaffoldMargin(nativeSelectionInset)
    }
}

/// Covers the titlebar band above a scrolling sidebar list in the sidebar's own fill, fading to
/// clear just below it, so rows never draw under the window buttons. Draws nothing without an inset.
struct LumenSourceListTopScrim: View {
    static let fadeHeight: CGFloat = 8
    let height: CGFloat
    let color: Color

    var body: some View {
        if height > 0 {
            VStack(spacing: 0) {
                color.frame(height: height)
                LinearGradient(colors: [color, color.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.fadeHeight)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
