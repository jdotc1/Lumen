import AppKit
import SwiftUI
import LumenTokens
import os

/// A System Settings-style icon tile: a symbol on a rounded square, drawn the way macOS 27 draws its own:
///
/// - Light icons: a solid hue tile and white symbol.
/// - Dark icons: a near-black tile with a vivid symbol, as System Settings does in dark mode.
/// - The global icon appearance follows the system; Clear and Tinted use the dark treatment.
/// - Depth comes from material only: each shape's gentle gradient and a soft hairline rim, lighter
///   at the top. No shadows, sheens or dark edges.
/// - The symbol is an SF Symbol, sized like Apple's (its box is 64% of the tile) and drawn by the
///   system, so it's sharp at every size. A Lumen glyph name (`lumen.disassembly`) uses its SF
///   Symbol equivalent where one exists, and the Lumen glyph otherwise.
///
/// Symbols keep 3:1 against their tile in every hue, theme and appearance. Hues are tokens, so
/// themes recolor tiles like everything else.
public struct LumenIconTile: View {
    public let systemImage: String
    public let hue: LumenToken
    public let size: CGFloat
    private let label: String?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenStore) private var store
    @Environment(\.lumenIconRole) private var role
    @Environment(\.lumenTileBacklight) private var backlit
    @Environment(\.lumenTileHueGround) private var hueGround
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenToolbarCompact) private var toolbarCompact
    @Environment(\.lumenIconAppearance) private var iconAppearance

    /// The symbol's box as a share of the tile.
    static let symbolShare: CGFloat = 0.64
    /// The backlight's strength in dark mode (light mode uses about half): very subtle.
    static let backlightStrength = 0.18
    /// How far past the tile's edge the backlight reaches, as a share of the tile (0.1 = 2.8 pt on a
    /// 28 pt tile): inside the 3–4 pt a tile strip leaves around its tiles.
    static let backlightReach: CGFloat = 0.1

    /// What a tile draws for an app with no icon of its own, and for a name with no symbol.
    static let placeholderSymbol = "square.grid.2x2"

    /// The name a tile draws: `name`, except that the bare rounded-square app symbols ("app",
    /// "app.fill", "app.dashed") read as an empty tile inside the tile, and an unknown SF Symbol
    /// draws nothing, so both draw `placeholderSymbol`.
    static func tileSymbol(for name: String) -> String {
        if ["app", "app.fill", "app.dashed"].contains(name) { return placeholderSymbol }
        if name.hasPrefix("lumen.") { return name }
        // Looked up once per name: tiles redraw in every row of a list.
        if let known = knownSymbols.withLock({ $0[name] }) { return known ? name : placeholderSymbol }
        let exists = NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        knownSymbols.withLock { $0[name] = exists }
        return exists ? name : placeholderSymbol
    }

    private static let knownSymbols = OSAllocatedUnfairLock<[String: Bool]>(initialState: [:])

    /// - Parameters:
    ///   - size: the tile's side in points. Use the role's metric (PRINCIPLES §7): `tileHeader` (28)
    ///     for a pane header, `tileInspectorHeader` (32) for the inspector's, `tileTool` (28) for a tile
    ///     that is a whole control, `tileSection` (28) for section headers, `tileMode` (22) for a mode
    ///     switcher beside its label. Tiles beside text use `tileCompact` (16, never smaller),
    ///     `tileMenu` (18) in one-line menus and rows, `tileRow` (20) in sidebars and `tileRowDetailed`
    ///     (26) in two-line rows; `tileProminent` (32), `tilePaneHeader` (40), `tileHeroCompact` (56),
    ///     `tileHero` (64) and `tileWelcome` (72) carry the larger roles.
    ///   - label: the accessibility label; `nil` hides the tile from VoiceOver (decorative).
    public init(_ systemImage: String, hue: LumenToken, size: CGFloat = 20, label: String? = nil) {
        self.systemImage = systemImage
        self.hue = hue
        self.size = size
        self.label = label
    }

    public var body: some View {
        let appearance = iconAppearance ?? LumenSystemIconAppearance.shared.appearance
        let colors = LumenTileColors(hue: hue, appearance: LumenAppearance(isDark: appearance.isDark(in: colorScheme),
                                                                          isHighContrast: LumenTileContrast.isHigh(contrast, store: store)),
                                     store: store, hueGround: hueGround, rootTint: palette.key.tint)
        let symbol = Self.tileSymbol(for: systemImage)
        let framed = LumenTileSymbolFrame.isFramed(symbol)
        let share = framed ? LumenTileSymbolFrame.reducedShare : Self.symbolShare
        let shape = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
        Group {
            if let image = LumenGlyph.symbolImage(for: symbol, filled: true) {
                image
                    .resizable()
                    .scaledToFit()
                    .font(.system(size: size, weight: .medium))
                    .symbolRenderingMode(.monochrome)
                    .symbolVariant(.fill)   // filled on a colored tile, as Apple pairs them
                    .frame(width: size * share, height: size * share)
            } else if let glyph = LumenGlyph.named(systemImage) {
                LumenGlyphView(glyph, size: size * Self.symbolShare, weight: size <= 28 ? .bold : .regular)
                    .environment(\.lumenGlyphTint, colors.tint)
            }
        }
        .foregroundStyle(LinearGradient(colors: [colors.glyphTop, colors.glyph], startPoint: .top, endPoint: .bottom))
        .frame(width: size, height: size)
        .background(LinearGradient(colors: [colors.top, colors.bottom], startPoint: .top, endPoint: .bottom), in: shape)
        .background {
            if backlit && !toolbarCompact {
                // The backlight: the tile's hue falling softly on the surface just below it. It is a radial
                // falloff with no blur, so it ends at a known edge, `backlightReach` of the tile below and
                // beside it, inside the strip's padding and never across the hairline under the strip. Off
                // in the toolbar, whose item bounds could only clip it.
                Rectangle()
                    .fill(EllipticalGradient(colors: [palette[hue].opacity(colorScheme == .dark ? Self.backlightStrength : Self.backlightStrength * 0.55),
                                                      palette[hue].opacity(0)],
                                             center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                    // An ellipse centred just above the tile's bottom edge, fading to nothing at
                    // `backlightReach` below it and beside it.
                    .frame(width: size * (1 + 2 * Self.backlightReach), height: size * Self.backlightReach * 3)
                    // No blur: the ellipse's own frame is its extent, `backlightReach` past the tile.
                    .lumenBacklightExtent(blur: 0)
                    .offset(y: size * (0.5 - Self.backlightReach * 0.5))
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            // The soft rim: a hairline that catches light along the top and fades down the sides.
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(LumenTileColors.rimTop), .white.opacity(LumenTileColors.rimTop * 0.25),
                                                       .white.opacity(LumenTileColors.rimTop * 0.12)],
                                              startPoint: .topLeading, endPoint: .bottom),
                               lineWidth: max(0.5, size / 56))
        }
        .accessibilityHidden(label == nil)
        .accessibilityLabel(label ?? "")
        .lumenReportsMarginElement("icon-tile")
        .preference(key: LumenIconScaleKey.self, value: scaleFindings())
        .preference(key: LumenTileFrameAdvisoryKey.self, value: frameAdvisories(framed: framed))
    }

    private func scaleFindings() -> Set<String> {
        var findings: Set<String> = []
        // A manifest glyph may ask for more than the role does (`roleSizes`).
        let minimum = max(role.minimumSize(in: metrics.layout), LumenGlyph.named(systemImage)?.asset?.roleSizes[role] ?? 0)
        if size + 0.5 < minimum {
            findings.insert("\(systemImage) tile is \(Int(size)) pt; \(role == .control ? " control" : role == .section ? " section" : "n inline") tile needs \(Int(minimum)) pt")
        }
        return findings
    }

    private func frameAdvisories(framed: Bool) -> Set<String> {
        #if DEBUG
        if framed {
            return ["\(systemImage) frames its tile: perimeter ink exceeds \(Int(LumenTileSymbolFrame.threshold * 100))%; prefer an unframed symbol"]
        }
        #endif
        return []
    }
}

/// Whether tiles draw their Increase Contrast look: the system setting, or the active theme being
/// Lumen's Contrast theme (`colorSchemeContrast` is read-only in SwiftUI, so a theme or a snapshot
/// can't set it).
enum LumenTileContrast {
    @MainActor
    static func isHigh(_ system: ColorSchemeContrast, store: LumenThemeStore) -> Bool {
        system == .increased || store.theme(for: .window).id == LumenThemes.contrastID
    }
}

/// The tile's resolved colors for one appearance.
struct LumenTileColors {
    let top: Color
    let bottom: Color
    let glyph: Color
    /// The symbol's lighter top, for its gentle gradient.
    let glyphTop: Color
    /// A Lumen glyph's tint layer inside the tile (glyphs of 24 pt and up): it deepens the ground
    /// under the marks so they keep their contrast.
    let tint: Color
    /// The resolved values, for checks. `baseValue` is the tile's lighter end, the harder case.
    let baseValue: LumenColor
    let glyphValue: LumenColor
    let tintGroundValue: LumenColor

    static let darkTintAlpha = 0.22
    static let lightTintAlpha = 0.35
    static let rimTop = 0.10
    /// The symbol's contrast on a dark tile under Increase Contrast.
    static let highContrastGlyphRatio = 4.5

    /// - Parameter hueGround: the hue as the ground in dark mode too (color swatches), rather than
    ///   the near-black tile.
    /// - Parameter rootTint: the root tint of the palette around the tile (`palette.key.tint`), which
    ///   accent-family hues take, as the palette's own colors do.
    init(hue: LumenToken, appearance: LumenAppearance, store: LumenThemeStore, hueGround: Bool = false, rootTint: LumenColor? = nil) {
        let theme = store.theme(for: store.registry.surface(of: hue))
        let base = Self.base(hue, for: appearance, store: store, rootTint: rootTint)
        let space = theme.colorSpace
        let white = LumenColor(red: 1, green: 1, blue: 1), black = LumenColor(red: 0, green: 0, blue: 0)
        func color(_ c: LumenColor) -> Color { Color(nsColor: c.nsColor(in: space)) }
        if appearance.isDark && !hueGround {
            // A near-black neutral ground keeps each hue vivid.
            // The gradient stays close to the native system tile appearance.
            let groundTop = appearance.isHighContrast ? LumenColor(red: 0.14, green: 0.15, blue: 0.18) : LumenColor(red: 30.0 / 255, green: 30.0 / 255, blue: 30.0 / 255)
            let groundBottom = appearance.isHighContrast ? LumenColor(red: 0.07, green: 0.07, blue: 0.09) : LumenColor(red: 16.0 / 255, green: 17.0 / 255, blue: 16.0 / 255)
            var ink = base
            var lift = 0.0
            while ink.contrastRatio(against: groundTop, in: space) < 3, lift < 1 { lift = min(1, lift + 0.005); ink = white.composited(alpha: lift, over: base) }
            if appearance.isHighContrast {
                // Increase Contrast darkens the ground; the symbol lifts to 4.5:1 and never ends up
                // dimmer than on the standard dark tile.
                let standard = LumenTileColors(hue: hue, appearance: LumenAppearance(isDark: true, isHighContrast: false), store: store, rootTint: rootTint)
                while ink.contrastRatio(against: groundTop, in: space) < Self.highContrastGlyphRatio
                        || ink.relativeLuminance(in: space) < standard.glyphValue.relativeLuminance(in: space), lift < 1 {
                    lift = min(1, lift + 0.05); ink = white.composited(alpha: lift, over: base)
                }
            }
            top = color(groundTop); bottom = color(groundBottom)
            glyph = color(ink); glyphTop = color(ink)
            let tintGround = black.composited(alpha: Self.darkTintAlpha, over: groundTop)
            tint = .black.opacity(Self.darkTintAlpha)
            baseValue = groundTop; glyphValue = ink; tintGroundValue = tintGround
        } else {
            // A white symbol on a solid vivid hue. Deepen a bright hue only enough to keep 3:1;
            // adding white to the ground washed out the system's Light-icon appearance.
            var ground = base
            var depth = 0.0
            while white.contrastRatio(against: ground, in: space) < 3, depth < 1 {
                depth = min(1, depth + 0.005)
                ground = black.composited(alpha: depth, over: base)
            }
            top = color(ground); bottom = color(ground)
            glyph = .white; glyphTop = .white
            tint = .black.opacity(Self.darkTintAlpha)
            baseValue = ground
            glyphValue = white
            tintGroundValue = black.composited(alpha: Self.darkTintAlpha, over: ground)
        }
    }
}

extension LumenTileColors {
    static let nearBlack = LumenColor(red: 0.08, green: 0.08, blue: 0.08)

    /// `token`'s color as the palette draws it: derived from the root tint for accent-family tokens
    /// when there is one, otherwise the store's (which follows the system accent).
    static func base(_ token: LumenToken, for appearance: LumenAppearance, store: LumenThemeStore, rootTint: LumenColor?) -> LumenColor {
        guard let rootTint, store.systemAccentTokens.contains(token) else { return store.resolvedColor(token, for: appearance) }
        let theme = store.theme(for: store.registry.surface(of: token))
        return theme.color(token, for: appearance, in: store.registry, systemAccent: rootTint)
    }

    /// Ink for a letter or symbol drawn flat on `base` (avatars, completion kinds): white whenever
    /// it reaches 3:1, as on System Settings' tiles; near-black when it doesn't and black reads better.
    /// `space` is the color space `base` is in, and so the ink.
    static func ink(on base: LumenColor, in space: LumenColorSpace) -> LumenColor {
        let white = LumenColor(red: 1, green: 1, blue: 1), black = LumenColor(red: 0, green: 0, blue: 0)
        let whiteRatio = base.contrastRatio(against: white, in: space)
        return whiteRatio >= 3 || whiteRatio >= base.contrastRatio(against: black, in: space) ? white : nearBlack
    }

    /// The minimum contrast for text on a colored ground: WCAG AA for small text.
    static let textContrast = 4.5

    /// The color space of the theme `token` comes from, which is the one its color is in.
    static func space(of token: LumenToken, store: LumenThemeStore) -> LumenColorSpace {
        store.theme(for: store.registry.surface(of: token)).colorSpace
    }

    /// `token` as text on a tinted pill: a fill of `token` at `fillAlpha` over `ground`. The color is
    /// pushed toward white (dark) or black (light) until it reads at 4.5:1 on that fill. Both results
    /// are in the color space of `token`'s theme; `ground` may come from another surface's theme.
    static func pillText(_ token: LumenToken, fillAlpha: Double, over ground: LumenToken, appearance: LumenAppearance,
                         store: LumenThemeStore, rootTint: LumenColor? = nil) -> (ink: LumenColor, fill: LumenColor) {
        let base = Self.base(token, for: appearance, store: store, rootTint: rootTint)
        let space = Self.space(of: token, store: store)
        let below = Self.base(ground, for: appearance, store: store, rootTint: rootTint)
            .converted(from: Self.space(of: ground, store: store), to: space)
        let fill = base.composited(alpha: fillAlpha, over: below)
        let toward = appearance.isDark ? LumenColor(red: 1, green: 1, blue: 1) : LumenColor(red: 0, green: 0, blue: 0)
        var ink = base
        var amount = 0.0
        while ink.contrastRatio(against: fill, in: space) < textContrast, amount < 1 {
            amount = min(1, amount + 0.05)
            ink = toward.composited(alpha: amount, over: base)
        }
        return (ink, fill)
    }

    /// `hue` resolved as a flat ground, and the ink that reads on it.
    static func flat(_ hue: LumenToken, appearance: LumenAppearance, store: LumenThemeStore,
                     rootTint: LumenColor? = nil) -> (ground: LumenColor, ink: LumenColor) {
        let base = Self.base(hue, for: appearance, store: store, rootTint: rootTint)
        return (base, ink(on: base, in: space(of: hue, store: store)))
    }

    /// The ink for a letter drawn on `palette[hue]`, as a SwiftUI color.
    static func inkColor(on hue: LumenToken, appearance: LumenAppearance, store: LumenThemeStore, rootTint: LumenColor? = nil) -> Color {
        Color(nsColor: flat(hue, appearance: appearance, store: store, rootTint: rootTint).ink.nsColor(in: space(of: hue, store: store)))
    }
}

/// A menu label with a Lumen icon tile, for native menus (`Menu`, `.contextMenu`, `CommandMenu`).
///
/// Native menus keep their structure: highlighting, keyboard navigation, submenus, shortcuts and
/// accessibility all stay the system's. Lumen adds only the colored tile, rendered as a
/// non-template image. AppKit decides its visibility (usually hidden on macOS 27).
public struct LumenMenuLabel: View {
    public let title: String
    public let systemImage: String
    public let hue: LumenToken

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenStore) private var store

    public init(_ title: String, systemImage: String, hue: LumenToken) {
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
    }

    /// Builds an item for an AppKit menu. Set its target/action (or submenu) as usual.
    /// Ordinary images keep the system default; reserve `imageCarriesMeaning` for a theme
    /// swatch or status color. SwiftUI `Menu` labels do not expose their backing `NSMenuItem`.
    @MainActor
    public func makeMenuItem(imageCarriesMeaning: Bool = false, colorScheme: ColorScheme = .light,
                             scale: CGFloat = 2) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.image = LumenIconTile.image(systemImage, hue: hue, size: 16, colorScheme: colorScheme, scale: scale)
        item.preferredImageVisibility = imageCarriesMeaning ? .visible : .automatic
        return item
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            if let image = LumenIconTile.image(systemImage, hue: hue, size: 16, colorScheme: colorScheme, scale: max(displayScale, 2),
                                               tintedBy: palette, store: store) {
                Image(nsImage: image)
            } else {
                LumenSymbol(systemImage)
            }
        }
    }
}

public extension LumenIconTile {
    /// The tile rendered as an `NSImage` (not a template), for places that take images: native
    /// menu items, settings tab icons, the Dock tile.
    @MainActor
    static func image(_ systemImage: String, hue: LumenToken, size: CGFloat, colorScheme: ColorScheme,
                      scale: CGFloat = 2) -> NSImage? {
        render(LumenIconTile(systemImage, hue: hue, size: size).environment(\.colorScheme, colorScheme).padding(0.5),
               size: size, scale: scale)
    }
}

extension LumenIconTile {
    /// `image(_:hue:size:colorScheme:scale:)` for a view under a root tint: the renderer starts
    /// from an empty environment, so the tinted palette and its store are handed on. Without a tint
    /// it draws exactly what the public call draws.
    @MainActor
    static func image(_ systemImage: String, hue: LumenToken, size: CGFloat, colorScheme: ColorScheme, scale: CGFloat = 2,
                      tintedBy palette: LumenResolvedPalette, store: LumenThemeStore) -> NSImage? {
        guard palette.key.tint != nil else {
            return image(systemImage, hue: hue, size: size, colorScheme: colorScheme, scale: scale)
        }
        return render(LumenIconTile(systemImage, hue: hue, size: size)
            .environment(\.lumenPalette, palette).environment(\.lumenStore, store)
            .environment(\.colorScheme, colorScheme).padding(0.5), size: size, scale: scale)
    }

    @MainActor
    private static func render(_ content: some View, size: CGFloat, scale: CGFloat) -> NSImage? {
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        guard let cgImage = renderer.cgImage else { return nil }
        let image = NSImage(cgImage: cgImage, size: NSSize(width: size + 1, height: size + 1))
        image.isTemplate = false
        return image
    }
}
