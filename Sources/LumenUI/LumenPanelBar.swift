import AppKit
import SwiftUI
import LumenTokens

// Headers for panels and sidebars: a panel bar with one accent action and the rest quiet, a sidebar
// identity row, and a card of counts.

// MARK: Button styles

/// The one action a bar or pane leads with: a filled-accent capsule (`accent.filled`, deep in dark)
/// with its white foreground, control height, 13 pt semibold. Use at most one per bar; the rest are
/// `LumenQuietButtonStyle`. Disabled, it drops the accent for a neutral capsule (faded like every
/// disabled control), so its label stays legible rather than white on a pale accent.
public struct LumenPrimaryButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Chrome(configuration: configuration) }

    private struct Chrome: View {
        let configuration: Configuration
        @Environment(\.lumenPalette) private var palette
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.appearsActive) private var appearsActive
        @State private var isHovered = false
        @Environment(\.lumenForcedHover) private var forcedHover   // hover states in tests

        var body: some View {
            configuration.label
                .font(metrics.typography.body.weight(.semibold))
                .foregroundStyle(palette[isEnabled ? .accentFilledForeground : .fgPrimary])
                .padding(.horizontal, metrics.spacing.s4)
                .frame(minHeight: max(metrics.layout.controlHeight, metrics.layout.minimumHitTarget))
                .background {
                    if isEnabled {
                        Capsule().fill(palette[.accentFilled].opacity(configuration.isPressed ? metrics.layout.pressedOpacity : (isHovered || forcedHover) ? 0.92 : 1))
                    } else {
                        Capsule().fill(palette[.bgInset])
                            .overlay { Capsule(style: .circular).strokeBorder(palette[.borderDefault], lineWidth: metrics.stroke.hairline) }
                    }
                }
                .saturation(!appearsActive ? 0.4 : 1)
                .lumenDisabledFade(isEnabled)
                .contentShape(.capsule)
                .onHover { isHovered = $0 }
        }
    }
}

/// A secondary action beside a primary one: glyph and label in the secondary text color, brightening
/// on hover, with no fill, so the primary action stands alone.
public struct LumenQuietButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Chrome(configuration: configuration) }

    private struct Chrome: View {
        let configuration: Configuration
        @Environment(\.lumenPalette) private var palette
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false
        @Environment(\.lumenForcedHover) private var forcedHover   // hover states in tests

        var body: some View {
            configuration.label
                .font(metrics.typography.body)
                .foregroundStyle(palette[(isHovered || forcedHover) && isEnabled ? .fgPrimary : .fgSecondary])
                .padding(.horizontal, metrics.spacing.s2)
                .frame(minWidth: metrics.layout.minimumHitTarget,
                       minHeight: max(metrics.layout.controlHeight, metrics.layout.minimumHitTarget))
                // The hover plate every Lumen button shows (as the icon buttons beside it do), the
                // one hover fill; pressed darkens it.
                .background(configuration.isPressed ? palette[.bgSelected]
                            : (isHovered || forcedHover) && isEnabled ? palette.hoverFill(metrics) : .clear,
                            in: .rect(cornerRadius: metrics.radius.sm, style: .continuous))
                .lumenDisabledFade(isEnabled)
                .contentShape(.rect)
                .onHover { isHovered = $0 }
        }
    }
}

public extension ButtonStyle where Self == LumenPrimaryButtonStyle {
    static var lumenPrimary: LumenPrimaryButtonStyle { LumenPrimaryButtonStyle() }
}

public extension ButtonStyle where Self == LumenQuietButtonStyle {
    static var lumenQuiet: LumenQuietButtonStyle { LumenQuietButtonStyle() }
}

// MARK: Panel bar

extension View {
    /// Sets an accessibility identifier only when there is one.
    @ViewBuilder func lumenAccessibilityIdentifier(_ identifier: String?) -> some View {
        if let identifier { accessibilityIdentifier(identifier) } else { self }
    }
}

/// The header of a panel or deck (a debugger, say): its tile and title, its state, then quiet
/// secondary actions, an optional accessory (transport controls, a scope pop-up) and at most one
/// primary action at the trailing edge. A state with a tone shows its mark (a dot; a cross for an
/// error, a triangle for a warning). When the bar is narrow the secondary actions drop to glyphs
/// first; the compact bar preserves the state's mark and full help text.
public struct LumenPanelBar: View {
    private let title: String
    private let systemImage: String
    private let hue: LumenToken
    private let status: LumenStripStatus?
    private let secondary: [LumenBarAction]
    private let primary: LumenBarAction?
    private let accessory: AnyView?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenScaffoldContentMargin) private var windowMargin

    /// The bar's own 8 pt inset, or the window's page margin where that is larger, so a bar placed
    /// bare at a window edge keeps its tile inside the margin. Inside a pane the margin is unset or
    /// smaller, and the inset stays 8 pt.
    private var horizontalInset: CGFloat { max(metrics.spacing.s4, windowMargin ?? 0) }

    public init(_ title: String, systemImage: String, hue: LumenToken = .accent, status: String? = nil,
                secondary: [LumenBarAction] = [], primary: LumenBarAction? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
        self.status = status.map { LumenStripStatus($0, tone: .fgTertiary) }
        self.secondary = secondary
        self.primary = primary
        accessory = nil
    }

    /// - Parameters:
    ///   - statusLabel: the panel's state with its tone (`.statusDanger` for "Backend unavailable").
    ///   - accessory: controls between the secondary actions and the primary one, such as a
    ///     debugger's transport buttons (`LumenToolbarIconButtonStyle`, spaced, not separated by pipes).
    public init<Accessory: View>(_ title: String, systemImage: String, hue: LumenToken = .accent,
                                 statusLabel: LumenStripStatus?, secondary: [LumenBarAction] = [],
                                 primary: LumenBarAction? = nil, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
        status = statusLabel
        self.secondary = secondary
        self.primary = primary
        self.accessory = Accessory.self == EmptyView.self ? nil : AnyView(accessory())
    }

    /// A state with its tone, and no accessory.
    public init(_ title: String, systemImage: String, hue: LumenToken = .accent, statusLabel: LumenStripStatus?,
                secondary: [LumenBarAction] = [], primary: LumenBarAction? = nil) {
        self.init(title, systemImage: systemImage, hue: hue, statusLabel: statusLabel, secondary: secondary,
                  primary: primary) { EmptyView() }
    }

    public var body: some View {
        // Free-text titles yield first; actions collapse to glyphs and the state keeps its words
        // until the compact bar shows only its mark.
        ViewThatFits(in: .horizontal) {
            bar(labels: true)
            bar(labels: false)
            compactBar
        }
        .padding(.horizontal, horizontalInset)
        .frame(minHeight: metrics.layout.paneHeaderHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel([title, status?.spokenLabel ?? status?.title].compactMap(\.self).joined(separator: ", "))
    }

    private var compactBar: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s2) {
            HStack(spacing: metrics.spacing.s3) {
                LumenIconTile(systemImage, hue: hue, size: metrics.layout.tileHeader)
                VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                    Text(title).font(metrics.typography.headline).foregroundStyle(palette[.fgPrimary])
                        .lineLimit(1).truncationMode(.middle).help(title)
                    if let status {
                        ViewThatFits(in: .horizontal) {
                            LumenStatusLabel(status).font(metrics.typography.callout.weight(.medium))
                            LumenSymbol(status.tone == .statusDanger ? "xmark.octagon.fill" : status.tone == .statusWarning ? "exclamationmark.triangle.fill" : "circle.fill")
                                .foregroundStyle(palette[status.tone]).fixedSize()
                                .help(status.title).accessibilityLabel(status.spokenLabel ?? status.title)
                                .accessibilityValue(status.spokenValue ?? "")
                        }
                    }
                }
            }
            ScrollView(.horizontal) { actions(labels: false) }
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, metrics.spacing.s2)
    }

    private func bar(labels: Bool) -> some View {
        HStack(spacing: metrics.spacing.s3) {
            LumenIconTile(systemImage, hue: hue, size: metrics.layout.tileHeader)
            Text(title).font(metrics.typography.headline)
                .lumenBarItem(title, bar: "panel-bar", role: .freeText)
                .foregroundStyle(palette[.fgPrimary])
                .lineLimit(1).truncationMode(.middle).help(title).layoutPriority(-1)
            if let status {
                LumenStatusLabel(status)
                    .lumenBarItem(status.title, bar: "panel-bar", role: .label, fontSize: 12)
                    .font(metrics.typography.callout.weight(.medium))
                    .fixedSize().layoutPriority(1)
            }
            Spacer(minLength: metrics.spacing.s3)
            actions(labels: labels)
        }
    }

    private func actions(labels: Bool) -> some View {
        HStack(spacing: metrics.spacing.s2) {
            ForEach(distinct: secondary) { action in
                Button(action: action.perform) {
                    HStack(spacing: metrics.spacing.s2) {
                        if let symbol = action.systemImage { LumenSymbol(symbol) }
                        if labels || action.systemImage == nil { Text(action.title).lineLimit(1).lumenNeverTruncates(action.title) }
                    }
                }
                .buttonStyle(.lumenQuiet)
                .lumenIconOnlyControl(action.title, isActive: !labels && action.systemImage != nil)
                .lumenFocusRing()
                .disabled(!action.isEnabled)
                .help(action.help ?? action.title)
                .accessibilityLabel(action.title)
                .lumenAccessibilityIdentifier(action.accessibilityIdentifier)
            }
            if let accessory {
                accessory
            }
            if let primary {
                Button(primary.title, action: primary.perform)
                    .buttonStyle(.lumenPrimary)
                    .lumenFocusRing(cornerRadius: metrics.radius.pill)
                    .disabled(!primary.isEnabled)
                    .lumenAccessibilityIdentifier(primary.accessibilityIdentifier)
                    .fixedSize()
            }
        }
        .fixedSize()
    }
}

// MARK: Sidebar header and stats

/// The identity at the top of a sidebar: a tile, a title and a subtitle (a project and its folder, say).
public struct LumenSidebarHeader: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String
    private let hue: LumenToken

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ title: String, subtitle: String? = nil, systemImage: String, hue: LumenToken = .accent) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.hue = hue
    }

    public var body: some View {
        HStack(spacing: metrics.spacing.s3) {
            LumenIconTile(systemImage, hue: hue, size: metrics.layout.tileHeader)
            VStack(alignment: .leading, spacing: metrics.spacing.s1 / 2) {
                Text(title).font(metrics.typography.headline).foregroundStyle(palette[.sidebarForeground]).lineLimit(1)
                    .truncationMode(.middle).help(title)
                if let subtitle {
                    Text(subtitle).font(metrics.typography.caption).foregroundStyle(palette[.sidebarSecondaryForeground])
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One count in a stats card.
public struct LumenStat: Identifiable, Hashable, Sendable {
    public let label: String
    public let value: String
    /// The exact value, shown as help and spoken, when `value` is abbreviated ("98.8M").
    public var fullValue: String?
    public var id: String { ownID ?? label }
    private let ownID: String?

    public init(_ label: String, value: String) {
        self.init(ownID: nil, label, value: value)
    }

    /// A value with an identifier of its own, which stays the same when the label is renamed or
    /// translated.
    public init(id: String, _ label: String, value: String) {
        self.init(ownID: id, label, value: value)
    }

    /// A count: in full up to six digits, then in compact notation ("98.8M") with the exact count as
    /// help, so a large count never cuts off (a cut number is wrong data, not short text).
    public init(_ label: String, count: Int) {
        self.init(ownID: nil, label, count: count)
    }

    /// A count with an identifier of its own, which stays the same when the label is renamed or
    /// translated.
    public init(id: String, _ label: String, count: Int) {
        self.init(ownID: id, label, count: count)
    }

    private init(ownID: String?, _ label: String, value: String) {
        self.ownID = ownID
        self.label = label
        self.value = value
    }

    private init(ownID: String?, _ label: String, count: Int) {
        if abs(count) >= Self.compactThreshold {
            self.init(ownID: ownID, label, value: count.formatted(.number.notation(.compactName).precision(.significantDigits(1...3))))
            fullValue = count.formatted()
        } else {
            self.init(ownID: ownID, label, value: count.formatted())
        }
    }

    /// Counts from here up are shown in compact notation.
    public static let compactThreshold = 1_000_000
}

/// A few counts side by side in a card (targets, functions and cross-references, say): each value large,
/// its label small beneath, in equal columns. The card stacks when the columns do not fit.
public struct LumenStatsCard: View {
    private let stats: [LumenStat]

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ stats: [LumenStat]) {
        self.stats = stats
    }


    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: metrics.spacing.s2) {
                ForEach(distinct: stats) { stat in LumenStatCell(stat).fixedSize().frame(maxWidth: .infinity) }
            }
            VStack(spacing: metrics.spacing.s2) {
                ForEach(distinct: stats) { stat in LumenStatCell(stat) }
            }
            ScrollView(.horizontal) {
                VStack(spacing: metrics.spacing.s2) {
                    ForEach(distinct: stats) { stat in LumenStatCell(stat).fixedSize() }
                }
            }.fixedSize(horizontal: false, vertical: true)
        }
        .lumenCard(padding: metrics.spacing.s3)
        // Keep each row's natural height even inside a short container.
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// One count: its value large (`typography.stat`), its label small beneath. The cell of
/// `LumenStatsCard`, and of any summary that shows counts (the inspector summary), so they agree.
/// Values retain their natural size; labels may drop to help in a narrow column.
public struct LumenStatCell: View {
    private let stat: LumenStat
    /// The value's font; `nil` uses `typography.stat`. A denser summary passes a smaller role.
    private let valueFont: Font?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ stat: LumenStat, valueFont: Font? = nil) {
        self.stat = stat
        self.valueFont = valueFont
    }

    public var body: some View {
        VStack(spacing: metrics.spacing.s1 / 2) {
            Text(stat.value)
                .lumenNumericText(value: stat.value)
                .font(valueFont ?? metrics.typography.stat)
                .foregroundStyle(palette[.fgPrimary])
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .lumenNeverTruncates(stat.value)
            ViewThatFits(in: .horizontal) {
                Text(stat.label).font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                Color.clear.frame(width: 0, height: 0)
            }
        }
        .help([stat.fullValue ?? stat.value, stat.label].joined(separator: " "))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lumenLocalized(String(localized: "%@ %@", defaultValue: "\(stat.fullValue ?? stat.value) \(stat.label)", bundle: .module, comment: "PanelBar control text.")))
    }
}

// MARK: Toolbar groups

/// Toolbar buttons that belong together (back and forward; Open, Ask, Go to, Browsers), set close
/// together so a bar of icons reads as a few clear groups. Each button is its own toolbar icon and
/// nothing is drawn behind the group (no capsule). Put `LumenToolbarIconButtonStyle` buttons inside; give
/// each a help tag naming it.
public struct LumenToolbarGroup<Content: View>: View {
    private let content: Content
    @Environment(\.lumenMetrics) private var metrics

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: metrics.spacing.s1) { content }
            .modifier(LumenToolbarDimming())
            .accessibilityElement(children: .contain)
    }
}

/// Back and forward, as a toolbar group: chevrons with help tags, dimmed when there's nowhere to go.
/// Shortcuts stay with the menu bar (Go › Back ⌘[, Forward ⌘]).
public struct LumenNavigationButtons: View {
    private let canGoBack: Bool
    private let canGoForward: Bool
    private let back: () -> Void
    private let forward: () -> Void

    public init(canGoBack: Bool, canGoForward: Bool, back: @escaping () -> Void, forward: @escaping () -> Void) {
        self.canGoBack = canGoBack
        self.canGoForward = canGoForward
        self.back = back
        self.forward = forward
    }

    public var body: some View {
        LumenToolbarGroup {
            Button(lumenLocalized(String(localized: "Back", bundle: .module, comment: "PanelBar control text.")), systemImage: "chevron.backward", action: back)
                .labelStyle(.iconOnly).buttonStyle(LumenToolbarIconButtonStyle()).lumenIconOnlyControl(lumenLocalized(String(localized: "Back", bundle: .module, comment: "PanelBar control text."))).lumenFocusRing()
                .disabled(!canGoBack).help(lumenLocalized(String(localized: "Back", bundle: .module, comment: "PanelBar tooltip.")))
            Button(lumenLocalized(String(localized: "Forward", bundle: .module, comment: "PanelBar control text.")), systemImage: "chevron.forward", action: forward)
                .labelStyle(.iconOnly).buttonStyle(LumenToolbarIconButtonStyle()).lumenIconOnlyControl(lumenLocalized(String(localized: "Forward", bundle: .module, comment: "PanelBar control text."))).lumenFocusRing()
                .disabled(!canGoForward).help(lumenLocalized(String(localized: "Forward", bundle: .module, comment: "PanelBar tooltip.")))
        }
    }
}

// MARK: Empty inspector

public extension View {
    /// While `isEmpty`, an inspector shows one centered message in place of its sections, so no paragraph is
    /// repeated in every section. The sections return with a selection.
    func lumenInspectorEmptyState(_ isEmpty: Bool, title: String = LumenOtherDefaultStrings.nothingSelected, message: String,
                                  systemImage: String = "cursorarrow.rays") -> some View {
        modifier(LumenInspectorEmptyModifier(isEmpty: isEmpty, title: title, message: message, systemImage: systemImage))
    }

    /// The same, with one next step under the message, shown as a link ("Open a Binary…").
    func lumenInspectorEmptyState(_ isEmpty: Bool, title: String = LumenOtherDefaultStrings.nothingSelected, message: String,
                                  systemImage: String = "cursorarrow.rays", link: LumenAction) -> some View {
        modifier(LumenInspectorEmptyModifier(isEmpty: isEmpty, title: title, message: message, systemImage: systemImage, link: link))
    }
}

private struct LumenInspectorEmptyModifier: ViewModifier {
    let isEmpty: Bool
    let title: String
    let message: String
    let systemImage: String
    var link: LumenAction?
    @Environment(\.lumenPalette) private var palette

    func body(content: Content) -> some View {
        if isEmpty {
            // The pane empty state as is: it already insets itself s8 (no second padding).
            LumenEmptyState(title, message: message, systemImage: systemImage, link: link)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette[.inspectorBackground])
        } else {
            content
        }
    }
}
