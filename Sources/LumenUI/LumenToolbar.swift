import AppKit
import SwiftUI
import LumenTokens

// Toolbar pieces. The toolbar stays native (`.toolbar { ToolbarItem … }`, customization, overflow,
// full-screen behavior); these are what go inside its items. A constant set of actions, as Mac
// convention expects: the cluster disables what doesn't apply rather than hiding it.

/// What the app is doing, for the activity status and the task cluster.
public enum LumenActivity: Equatable, Sendable {
    case idle(String = LumenOtherDefaultStrings.ready)
    /// `progress` from 0 to 1, or `nil` for indeterminate.
    case working(String, progress: Double? = nil)
    case succeeded(String)
    case failed(String)

    public var isBusy: Bool { if case .working = self { true } else { false } }

    var label: String {
        switch self {
        case .idle(let text), .working(let text, _), .succeeded(let text), .failed(let text): text
        }
    }
}

/// The project's identity at the leading edge of the toolbar: its tile, name and location. It
/// answers "what am I working on?" at a glance.
public struct LumenToolbarIdentity: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String
    private let hue: LumenToken

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenToolbarCompact) private var compact
    @Environment(\.lumenBarIconsOnly) private var iconsOnly

    public init(_ title: String, subtitle: String? = nil, systemImage: String, hue: LumenToken = .accent) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.hue = hue
    }

    public var body: some View {
        // In the window toolbar (the compact band): a 20 pt tile, a 13 pt semibold name over an 11 pt subtitle.
        // No backlight in the toolbar (PRINCIPLES §7): the item's bounds can only clip it.
        HStack(spacing: metrics.spacing.s3) {
            LumenIconTile(systemImage, hue: hue, size: compact ? Self.compactTileSize * metrics.floatingTextGrowth : metrics.layout.tileMode)
                .lumenTileBacklight(false)
            if !iconsOnly {
                VStack(alignment: .leading, spacing: compact ? -metrics.floatingTextGrowth : 0) {
                    LumenCappedWidth(maxWidth: Self.titleMaxWidth * metrics.floatingTextGrowth) {
                        Text(title).font(compact ? .system(size: Self.compactTitleSize * metrics.floatingTextGrowth, weight: .semibold) : metrics.typography.headline)
                            .lumenBarItem(title, bar: "toolbar-identity", role: .freeText)
                            .foregroundStyle(palette[.toolbarForeground]).lineLimit(1)
                            .truncationMode(.middle).help(title)
                    }
                    if let subtitle {
                        // Capped, so a long location (a DerivedData path) shortens in the middle instead
                        // of widening the toolbar item and starving the status.
                        LumenCappedWidth(maxWidth: Self.subtitleMaxWidth * metrics.floatingTextGrowth) {
                            Text(subtitle).font(compact ? .system(size: Self.compactSubtitleSize * metrics.floatingTextGrowth) : metrics.typography.caption)
                                .foregroundStyle(palette[.toolbarSecondaryForeground])
                                .lineLimit(1).truncationMode(.middle)
                        }
                    }
                }
            }
        }
        // Yield to a narrow host; full title and subtitle remain available in help.
        .padding(.trailing, compact ? 0 : metrics.spacing.s2)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(LumenToolbarDimming())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, subtitle].compactMap(\.self).joined(separator: " — "))
        .help([title, subtitle].compactMap(\.self).joined(separator: " — "))
    }

    /// The compact project title in the unified band: a 20 pt tile, a 13 pt semibold name over an 11 pt
    /// location. These baselines grow with the resolved control metrics.
    static let compactTileSize: CGFloat = 20
    static let compactTitleSize: CGFloat = 13
    static let compactSubtitleSize: CGFloat = 11

    /// The widest the location subtitle gets before it shortens in the middle.
    static let subtitleMaxWidth: CGFloat = 240
    static let titleMaxWidth: CGFloat = 240
}

/// Lays its one child out at most `maxWidth` wide, even under `.fixedSize()` (a toolbar item), where
/// a flexible frame would pass the unlimited proposal on and let the child run past it.
struct LumenCappedWidth<Content: View>: View {
    let maxWidth: CGFloat
    @ViewBuilder let content: Content

    var body: some View { CapLayout(maxWidth: maxWidth) { content } }

    private struct CapLayout: Layout {
        let maxWidth: CGFloat
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let child = subviews.first else { return .zero }
            return child.sizeThatFits(ProposedViewSize(width: min(proposal.width ?? maxWidth, maxWidth), height: proposal.height))
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
        }
    }
}

/// The activity status in the middle of the toolbar: a capsule that says what's happening, with a
/// thin progress line while working. Status colors carry meaning; the capsule stays calm.
public struct LumenActivityStatus: View {
    private let activity: LumenActivity
    private let width: CGFloat
    private var flexibleMinimum: CGFloat? = nil

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ activity: LumenActivity, width: CGFloat = 300) {
        self.activity = activity
        self.width = width
    }

    /// A status that can yield toolbar space while preserving its mark and percentage.
    /// Its label truncates in the middle; the other initializer takes a fixed width.
    public init(_ activity: LumenActivity, idealWidth: CGFloat, minWidth: CGFloat) {
        self.activity = activity
        self.width = max(0, idealWidth)
        self.flexibleMinimum = min(max(0, minWidth), max(0, idealWidth))
    }

    private var tone: LumenToken {
        switch activity {
        case .idle: .fgSecondary
        case .working: .fgPrimary
        case .succeeded: .statusSuccess
        case .failed: .statusDanger
        }
    }

    public var body: some View {
        // Ideal width first; then the label truncating (free text yields first) down to the
        // readable floor; only below the floor does the status fall back to its mark.
        ViewThatFits(in: .horizontal) {
            if width >= readableMinimum {
                labelledStatus
                labelledStatus.frame(minWidth: readableMinimum, idealWidth: readableMinimum, maxWidth: width)
            }
            markOnly
        }
        .help(activity.label)
    }

    private var readableMinimum: CGFloat {
        max(Self.minimumWidth * metrics.floatingTextGrowth, flexibleMinimum ?? 0)
    }

    var markOnly: some View {
        statusMark
            .frame(minWidth: metrics.layout.minimumHitTarget, minHeight: metrics.layout.controlHeight)
            .background(palette[.activityBackground], in: .capsule)
            .fixedSize()
            .help(activity.label)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(activity.label)
            .accessibilityValue(progressDescription)
    }

    private var progressDescription: String {
        if case .working(_, let progress?) = activity { return progress.formatted(.percent.precision(.fractionLength(0))) }
        return ""
    }

    private var labelledStatus: some View {
        HStack(spacing: metrics.spacing.s3) {
            // A fixed leading slot, so the label starts at one x whichever mark leads it.
            ZStack { statusMark }.frame(width: metrics.iconSize.regular)
            Text(activity.label).lumenBarItem(activity.label, bar: "activity-status", role: .freeText)
                .lineLimit(1).truncationMode(.middle).help(activity.label)
            .font(metrics.typography.callout).foregroundStyle(palette[tone])
            Spacer(minLength: 0)
            if case .working(_, let progress?) = activity {
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false).layoutPriority(1)
                    .lumenNumericText(value: progress)
                    .font(metrics.typography.caption.monospacedDigit()).foregroundStyle(palette[.fgSecondary])
            }
        }
        .padding(.horizontal, metrics.spacing.s4)
        // While a progress line shows, the text sits 1 pt higher so its descenders clear the line.
        .padding(.bottom, hasProgressLine ? 2 : 0)
        // `width` when there's room; narrower (its label truncating) in a tight bar, never clipped.
        .frame(minWidth: readableMinimum, idealWidth: width, maxWidth: width, minHeight: metrics.layout.controlHeight)
        .background(palette[.activityBackground], in: .capsule)
        .overlay(alignment: .bottom) {
            if case .working(_, let progress?) = activity {
                // An inset rounded track inside the capsule's bottom, not a stroke along its edge
                // (which read as a stray underline).
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette[.accent].opacity(0.18))
                        Capsule().fill(palette[.accent])
                            .frame(width: max(2, proxy.size.width * min(max(progress, 0), 1)))
                            .lumenAnimation(.progress, value: progress)
                    }
                    .frame(height: 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .padding(.horizontal, metrics.spacing.s5)
                .padding(.bottom, 2)
            }
        }
        .overlay { Capsule(style: .circular).strokeBorder(palette[.borderSubtle], lineWidth: metrics.stroke.hairline) }
        // Grey and quiet in an inactive window, with the other toolbar pieces.
        .modifier(LumenToolbarDimming())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(activity.label)
        .accessibilityValue({ if case .working(_, let p?) = activity { return lumenLocalized(String(localized: "%lld percent", defaultValue: "\(Int(p * 100)) percent", bundle: .module, comment: "Toolbar message; placeholders contain the related value.")) } else { return "" } }())
    }

    /// The narrowest the capsule gets (and, in the unified top bar, the narrowest it shows at).
    static let minimumWidth: CGFloat = 140

    private var hasProgressLine: Bool {
        if case .working(_, _?) = activity { true } else { false }
    }

    private var statusSymbol: String {
        switch activity {
        case .idle, .working: "circle.fill"
        case .succeeded: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        }
    }

    private var statusMark: some View {
        LumenSymbol(statusSymbol)
            .font(statusSymbol == "circle.fill" ? .system(size: metrics.layout.statusDot) : nil)
            .foregroundStyle(palette[activity.isBusy ? .accent : (statusSymbol == "circle.fill" ? .fgTertiary : tone)])
            .lumenStatusSymbol(value: statusSymbol)
            .symbolEffect(.pulse, isActive: activity.isBusy && !reduceMotion && metrics.motion.isEnabled)
            .accessibilityHidden(activity.isBusy)
    }

}

/// One action in a task cluster.
public struct LumenTaskAction: Identifiable {
    public enum Role: Sendable { case normal, start, stop }
    public let id: String
    public let title: String
    public let systemImage: String
    public let role: Role
    public let shortcut: KeyboardShortcut?
    public let perform: @MainActor () -> Void
    /// The action's own color (an orange build hammer, say); `nil` uses its role's (start green, stop red,
    /// others the toolbar's foreground, except that a hammer symbol is orange).
    public private(set) var hue: LumenToken?

    public init(_ title: String, systemImage: String, role: Role = .normal, shortcut: KeyboardShortcut? = nil,
                perform: @escaping @MainActor () -> Void) {
        self.init(id: title, title, systemImage: systemImage, role: role, shortcut: shortcut, perform: perform)
    }

    /// An action with an identifier of its own, which stays the same when the title is renamed or translated.
    ///
    /// - Parameter hue: the action's own color (`.hueOrange` for a build hammer); `nil` uses its role's.
    public init(id: String, _ title: String, systemImage: String, role: Role = .normal, hue: LumenToken? = nil,
                shortcut: KeyboardShortcut? = nil, perform: @escaping @MainActor () -> Void) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.shortcut = shortcut
        self.perform = perform
        self.hue = hue
    }

    /// An action in its own color (`hue: .hueOrange` for a build hammer, say).
    public init(_ title: String, systemImage: String, role: Role = .normal, hue: LumenToken, shortcut: KeyboardShortcut? = nil,
                perform: @escaping @MainActor () -> Void) {
        self.init(title, systemImage: systemImage, role: role, shortcut: shortcut, perform: perform)
        self.hue = hue
    }
}

/// The actions that start and stop work, together with the live state, so what is running and how to stop it
/// are always one glance away. The set stays constant: run (`.start`) is disabled while work runs and stop
/// while nothing does, never hidden; other actions, such as build, stay enabled. In full color: build in its
/// own hue, run green, stop red. A disabled run keeps its color, dimmed (`disabledOpacity`); stop turns gray.
public struct LumenTaskCluster: View {
    private let actions: [LumenTaskAction]
    private let activity: LumenActivity

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ actions: [LumenTaskAction], activity: LumenActivity) {
        self.actions = actions
        self.activity = activity
    }

    public var body: some View {
        HStack(spacing: metrics.spacing.s1) {
            ForEach(distinct: actions) { action in
                let enabled = action.role == .stop ? activity.isBusy : !activity.isBusy || action.role == .normal
                // The color goes on the label: the button style's own foreground yields to it.
                Button(action: action.perform) {
                    Label { Text(action.title) } icon: {
                        // The icon fits every glyph to half its face; the optical scale rides on top
                        // as a render effect, so it survives the fit.
                        LumenSymbol(action.systemImage)
                            .font(.system(size: metrics.layout.toolbarGlyphSize, weight: .regular))
                            .scaleEffect(Self.opticalScale(action.systemImage))
                    }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(color(for: action, enabled: enabled))
                }
                .disabled(!enabled)
                .lumenFocusRing()
                .keyboardShortcut(action.shortcut)
                .help(action.title + (action.shortcut.map { " (\(LumenKeycap.text(for: $0)))" } ?? ""))
            }
        }
        .buttonStyle(LumenToolbarIconButtonStyle())
        // Build and run lose their color in an inactive window, as the panel toggles beside them do.
        .modifier(LumenToolbarDimming(iconsDrawInactive: true))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(lumenLocalized(String(localized: "Tasks", bundle: .module, comment: "Toolbar control text.")))
    }

    /// A build (hammer) action's hue when it has none of its own.
    static let buildHue: LumenToken = .hueOrange

    /// Per-glyph scale so build, run and stop read at one visual size. The toolbar icon fits each
    /// glyph's longer side to half its face, so solid shapes that fill their box (the stop square,
    /// the play triangle) carry more ink than the thin diagonal hammer; they draw smaller, as the
    /// square and triangle keylines sit inside the circle on an app-icon grid.
    static func opticalScale(_ systemImage: String) -> CGFloat {
        switch systemImage {
        case "stop", "stop.fill": 0.78
        case "play", "play.fill": 0.9
        default: 1
        }
    }

    private func color(for action: LumenTaskAction, enabled: Bool) -> Color {
        // Disabled buttons keep their color, except stop, which is gray while nothing
        // runs; the button style dims them once (not twice).
        if !enabled && action.role == .stop { return palette[.toolbarForeground] }
        if let hue = action.hue { return palette.symbolInk(hue, on: .titlebarActiveTop) }
        switch action.role {
        case .start: return palette[.statusSuccess]
        case .stop: return palette[.statusDanger]
        // Build draws in its own hue even when the app passes none (§9: build, run and stop all in color).
        case .normal: return action.systemImage.hasPrefix("hammer") ? palette.symbolInk(Self.buildHue, on: .titlebarActiveTop) : palette[.toolbarForeground]
        }
    }
}

// MARK: The panel icon button

/// An icon button inside a pane, not the toolbar: pane headers, tab strips, status strips, cards,
/// settings rows. Its ink is the content's (`fg.secondary`, `fg.primary` on hover; `.accent` while
/// `isOn`), validated on the grounds panes use, where `.lumenToolbarIcon`'s `toolbar.foreground` is only checked against the
/// title bar. A `minimumHitTarget` (24 pt) square, a `bg.hover` plate at `hoverOpacity`, faded to
/// `disabledOpacity` when disabled. Add `.lumenFocusRing()` when it's a Tab stop.
public struct LumenPanelIconButtonStyle: ButtonStyle {
    private let isOn: Bool
    public init() { self.isOn = false }
    /// A pane-local toggle: `isOn` draws the glyph in `.accent`, with the same hit target and hover.
    public init(isOn: Bool) { self.isOn = isOn }

    public func makeBody(configuration: Configuration) -> some View {
        Tile(configuration: configuration, isOn: isOn)
    }

    private struct Tile: View {
        let configuration: Configuration
        let isOn: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.lumenPalette) private var palette
        @Environment(\.lumenMetrics) private var metrics
        @State private var isHovered = false

        var body: some View {
            let lit = isEnabled && (isHovered || configuration.isPressed)
            configuration.label
                .font(.system(size: metrics.layout.paneActionGlyph))
                .foregroundStyle(palette[isOn ? .accent : lit ? .fgPrimary : .fgSecondary])
                .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.minimumHitTarget)
                .lumenIconOnlyControl()
                .background {
                    RoundedRectangle(cornerRadius: metrics.radius.sm, style: .continuous)
                        .fill(palette[configuration.isPressed ? .bgSelected : .bgHover])
                        .opacity(lit ? metrics.layout.hoverOpacity : 0)
                }
                .opacity(isEnabled ? 1 : metrics.layout.disabledOpacity)
                .contentShape(.rect)
                .onHover { isHovered = $0 }
        }
    }
}

public extension ButtonStyle where Self == LumenPanelIconButtonStyle {
    /// A pane-local toggle (`LumenPanelIconButtonStyle(isOn:)`): the glyph draws in `.accent` while
    /// `isOn`, with the same hit target and hover treatment.
    static func lumenPanelIcon(isOn: Bool) -> LumenPanelIconButtonStyle { LumenPanelIconButtonStyle(isOn: isOn) }
    /// An icon button inside a pane (`LumenPanelIconButtonStyle`); `.lumenToolbarIcon` is for the toolbar.
    static var lumenPanelIcon: LumenPanelIconButtonStyle { LumenPanelIconButtonStyle() }
}
