import SwiftUI
import LumenTokens

/// The proportions of a toolbar icon, as fractions of its canvas (the `toolbarButton` frame, 28 pt
/// by default) and of its face. One `side` drives every number, so an icon scales as one vector unit.
public enum LumenToolbarIconGeometry {
    /// The face's side as a share of the canvas: 26 pt on the 28 pt button, leaving one point each
    /// side for the resting shadow. (A Dock icon's face is 824/1024 of its canvas; at toolbar size
    /// that would leave an 11 pt glyph, too small to read, so the toolbar keeps the face large and
    /// the glyph at the app-icon share of the face.)
    public static let faceRatio: CGFloat = 26.0 / 28.0
    /// The face's corner radius as a share of its side, measured from macOS 27 system app icons
    /// (Notes, Calculator; 0.2286 within 0.0025) and drawn with continuous corners.
    public static let cornerRatio: CGFloat = 0.2286
    /// The glyph's longer side as a share of the face: the inner keyline of Apple's app-icon grid
    /// (the 512 pt square around the template's center circle on its 1024 pt canvas).
    public static let glyphRatio: CGFloat = 0.5
    /// How far a pressed icon settles toward the bar, as a share of the face.
    public static let pressRatio: CGFloat = 0.019
}

/// A toolbar button drawn as an app icon: the glyph centered on a continuous-corner rounded square, in the
/// proportions of a macOS 27 app icon, drawn as one vector unit in a single `Canvas`. The rounded square is
/// the icon itself, not a key or plate behind it: face, edge light, ring, elevation shadow and glyph come
/// from one drawing, sized from one number, so the icon scales cleanly to any size and display.
///
/// - The face is a gentle top-to-bottom gradient (Apple's System Light or System Dark icon ground),
///   with a fine bright rim at the top, a softer one at the foot and a hairline ring for edge
///   definition, as macOS 27 app icons show at small sizes.
/// - A short two-layer shadow lifts it off the bar. Hover raises it a little (a longer, softer
///   shadow); pressed settles it toward the bar (the shadow tightens, the face dims slightly).
/// - It adapts like an app icon: light and dark follow the window, the system's Clear and Tinted icon
///   appearances give a translucent or accent-tinted face, and Increase Contrast firms the ring and
///   rim. A selected icon (a panel that is shown) takes a faint accent face.
/// - Never `glassEffect`, a material, a capsule or the system's shared toolbar platter.
///
/// The glyph is any view: an SF Symbol or a Lumen-drawn glyph. Its longer side is fitted to half the
/// face and centered by its frame; give a glyph with off-center visual mass its own small offset.
public struct LumenToolbarIcon<Glyph: View>: View {
    var isHovered: Bool
    var isPressed: Bool
    var isSelected: Bool
    var side: CGFloat?
    let glyph: Glyph

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.displayScale) private var displayScale
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenIconAppearance) private var iconAppearance
    @Environment(\.lumenToolbarIconFaceRatio) private var faceRatio
    @Environment(\.lumenToolbarIconFaceColor) private var faceColor
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.lumenInsideToolbarDimming) private var insideDimming
    @Environment(\.lumenIconsDrawInactive) private var iconsDrawInactive

    /// - Parameters:
    ///   - isHovered: raises the icon a little.
    ///   - isPressed: settles the icon toward the bar.
    ///   - isSelected: a faint accent face, for a toggle that is on.
    ///   - side: the icon's canvas; `nil` uses the `toolbarButton` metric (28 pt by default).
    public init(isHovered: Bool = false, isPressed: Bool = false, isSelected: Bool = false, side: CGFloat? = nil,
                @ViewBuilder glyph: () -> Glyph) {
        self.isHovered = isHovered
        self.isPressed = isPressed
        self.isSelected = isSelected
        self.side = side
        self.glyph = glyph()
    }

    /// How this icon is drawn in a dimmed, inactive toolbar: whether it greys itself, the accent
    /// it keeps to show that it is on, and whether it shows that by a lighter face instead.
    private var inactiveLook: (greys: Bool, accent: Color?, lighter: Bool) {
        guard insideDimming && !appearsActive else { return (false, nil, false) }
        guard isSelected && isEnabled && faceColor == nil else { return (iconsDrawInactive, nil, false) }
        // The muted accent needs a drawing with no grey filter above it.
        return (iconsDrawInactive, iconsDrawInactive ? palette[.accent] : nil, !iconsDrawInactive)
    }

    public var body: some View {
        let canvas = side ?? metrics.layout.toolbarButton
        // The drawing may reach past the canvas by the hover shadow's length; layout keeps the canvas.
        let bleed = (canvas * 0.25).rounded(.up)
        let inactive = inactiveLook
        let look = LumenToolbarIconLook(
            dark: colorScheme == .dark,
            style: Self.style(for: iconAppearance ?? LumenSystemIconAppearance.shared.appearance),
            increasedContrast: contrast == .increased,
            isHovered: isHovered, isPressed: isPressed,
            accent: isSelected || Self.style(for: iconAppearance ?? LumenSystemIconAppearance.shared.appearance) == .tinted ? palette[.accent] : nil,
            selected: isSelected, faceColor: faceColor,
            greys: inactive.greys, markAccent: inactive.accent, lighterFace: inactive.lighter,
            pixel: 1 / max(displayScale, 1))
        let face = canvas * faceRatio
        Canvas { context, size in
            look.draw(in: &context, size: size, face: face, glyph: context.resolveSymbol(id: 0))
        } symbols: {
            glyph.tag(0)
        }
        .frame(width: canvas + 2 * bleed, height: canvas + 2 * bleed)
        .padding(-bleed)
        .frame(width: canvas, height: canvas)
        .accessibilityRepresentation { glyph }
    }

    static func style(for appearance: LumenIconAppearance) -> LumenToolbarIconLook.Style {
        switch appearance.style {
        case .clear: .clear
        case .tinted: .tinted
        case .regular, .dark: .regular
        }
    }
}

extension EnvironmentValues {
    /// The face's share of the canvas, `LumenToolbarIconGeometry.faceRatio` unless overridden.
    @Entry var lumenToolbarIconFaceRatio: CGFloat = LumenToolbarIconGeometry.faceRatio
    /// A colored face in place of the neutral ground; `nil` keeps the neutral ground.
    @Entry var lumenToolbarIconFaceColor: Color? = nil
}

/// The color of an icon on the accent face of a toggle that is on. The accent alone can come close to that face,
/// which has the same hue, above all in dark themes.
enum LumenToolbarIconInk {
    /// The least contrast of a graphic is 3:1; the rest is room for the face getting lighter under the pointer.
    static let contrast = 3.2

    /// `color`, moved toward white or black just far enough to stand out from the face.
    static func clear(_ color: Color, accent: Color, bar: Color, style: LumenToolbarIconLook.Style, in environment: EnvironmentValues) -> Color {
        let dark = environment.colorScheme == .dark
        let look = LumenToolbarIconLook(dark: dark, style: style, increasedContrast: false, isHovered: false, isPressed: false,
                                        accent: accent, selected: true, faceColor: nil, pixel: 1)
        func plain(_ color: Color) -> LumenColor {
            let color = color.resolve(in: environment)
            return LumenColor(red: Double(color.red), green: Double(color.green), blue: Double(color.blue), alpha: Double(color.opacity))
        }
        // The face's own shadow shows through a clear one.
        let bar = look.shadows(1).reduce(plain(bar)) { below, shadow in
            LumenColor(red: 0, green: 0, blue: 0, alpha: 1).composited(alpha: shadow.opacity, over: below)
        }
        let tint = plain(accent), share = LumenToolbarIconLook.selectedShare(dark: dark), ink = plain(color)
        let faces = look.groundStops.map { tint.composited(alpha: share, over: plain($0).over(bar)) }
        func contrast(_ ink: LumenColor) -> Double { faces.map { ink.over($0).contrastRatio(against: $0, in: .sRGB) }.min() ?? 21 }
        if contrast(ink) >= Self.contrast { return color }
        let white = LumenColor(red: 1, green: 1, blue: 1, alpha: 1), black = LumenColor(red: 0, green: 0, blue: 0, alpha: 1)
        for end in dark ? [white, black] : [black, white] {
            for step in 1...20 {
                let candidate = end.composited(alpha: Double(step) * 0.05, over: ink)
                if contrast(candidate) >= Self.contrast {
                    return Color(.sRGB, red: candidate.red, green: candidate.green, blue: candidate.blue, opacity: candidate.alpha)
                }
            }
        }
        return color
    }
}

/// The colors, light and shadows of one toolbar icon in one state, and the drawing itself.
struct LumenToolbarIconLook {
    enum Style { case regular, clear, tinted }

    let dark: Bool
    let style: Style
    let increasedContrast: Bool
    let isHovered: Bool
    let isPressed: Bool
    /// The accent mixed into a selected or tinted face.
    let accent: Color?
    let selected: Bool
    let faceColor: Color?
    /// In an inactive window, with no filter above: draw every color grey.
    var greys = false
    /// The accent a selected icon keeps, muted, in an inactive window.
    var markAccent: Color? = nil
    /// A selected icon in an inactive window marked by a lighter face instead.
    var lighterFace = false
    /// Set while drawing a muted mark: every color is drawn grey, carrying this accent's hue.
    private var tone: Color.Resolved? = nil

    /// The least spread between an accent's channels (0...1) that still marks a face once muted and
    /// dimmed; below it (graphite and near greys) the face is lightened instead.
    static let minimumAccentSpread: Float = 0.25
    /// How much of the accent's color the muted mark keeps, and how strongly it is laid on.
    static let mutedSaturation: Float = 0.4
    static let mutedStrength: Float = 0.8
    /// One device pixel, in points: the thinnest line that still draws.
    let pixel: CGFloat

    func draw(in context: inout GraphicsContext, size: CGSize, face side: CGFloat, glyph: GraphicsContext.ResolvedSymbol?) {
        let G = LumenToolbarIconGeometry.self
        let drop = isPressed ? side * G.pressRatio : 0
        let rect = CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2 + drop, width: side, height: side)
        let radius = side * G.cornerRatio
        let face = RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)

        // Elevation: a tight contact shadow and a longer ambient one, cast by a solid copy of the face.
        for layer in shadows(side) {
            var shadow = context
            shadow.addFilter(.shadow(color: .black.opacity(layer.opacity), radius: layer.radius, x: 0, y: layer.y, options: .shadowOnly))
            shadow.fill(face, with: .color(.black))
        }

        // An accent with too little color (graphite and near greys) can't mark the face once muted
        // and dimmed; a lighter face keeps "on" from reading darker than "off".
        var look = self
        if let markAccent {
            let accent = markAccent.resolve(in: context.environment)
            let spread = max(accent.red, accent.green, accent.blue) - min(accent.red, accent.green, accent.blue)
            if spread >= Self.minimumAccentSpread { look.tone = accent } else { look.lighterFace = true }
        }
        // A muted mark takes its colors one by one (`ink`), never as a filter over the whole face:
        // shifting hue after compositing leaves sRGB at the white and black edges. Grey alone
        // stays inside it, so an icon that only greys is filtered whole.
        guard greys && look.tone == nil else {
            look.drawFace(in: &context, rect: rect, radius: radius, face: face, side: side, glyph: glyph)
            return
        }
        var grey = context
        grey.addFilter(.saturation(0))
        grey.drawLayer { look.drawFace(in: &$0, rect: rect, radius: radius, face: face, side: side, glyph: glyph) }
    }

    /// The hue and saturation the muted accent adds to a grey without changing its lightness (as a
    /// color blend would), one offset per channel.
    static func hueOffset(_ accent: Color.Resolved) -> (red: Float, green: Float, blue: Float) {
        let lightness = 0.3 * accent.red + 0.59 * accent.green + 0.11 * accent.blue
        let share = mutedSaturation * mutedStrength
        return (share * (accent.red - lightness), share * (accent.green - lightness), share * (accent.blue - lightness))
    }

    /// `color` as this drawing lays it down: unchanged, or for a muted mark grey plus the accent's
    /// hue, at the same opacity.
    private func ink(_ color: Color, in environment: EnvironmentValues) -> Color {
        guard let tone else { return color }
        let resolved = color.resolve(in: environment)
        let grey = 0.2126 * resolved.red + 0.7152 * resolved.green + 0.0722 * resolved.blue
        let offset = Self.hueOffset(tone)
        func channel(_ shift: Float) -> Double { Double(min(max(grey + shift, 0), 1)) }
        return Color(.sRGB, red: channel(offset.red), green: channel(offset.green), blue: channel(offset.blue),
                     opacity: Double(resolved.opacity))
    }

    /// The face of a muted mark: ground, accent and sheen composited here, then greyed and shifted
    /// as one color, so the hue lands on what the eye sees and stays inside sRGB.
    private func mutedFaceStops(_ accent: Color, sheen: Double, in environment: EnvironmentValues) -> [Gradient.Stop] {
        let ground = groundStops.map { $0.resolve(in: environment) }
        let tint = accent.resolve(in: environment)
        // Source over, in premultiplied components (red, green, blue, alpha).
        func premultiplied(_ color: Color.Resolved) -> SIMD4<Float> {
            SIMD4(color.red * color.opacity, color.green * color.opacity, color.blue * color.opacity, color.opacity)
        }
        func over(_ top: SIMD4<Float>, _ below: SIMD4<Float>) -> SIMD4<Float> { top + below * (1 - top.w) }
        return (0...8).map { step in
            let y = Float(step) / 8
            var color = premultiplied(ground[0]) * (1 - y) + premultiplied(ground[1]) * y
            color = over(premultiplied(tint), color)
            let white = Float(sheen) * max(0, 1 - y * 2)
            color = over(SIMD4(repeating: white), color)
            let straight = color / max(color.w, .ulpOfOne)
            let flat = Color(.sRGB, red: Double(straight.x), green: Double(straight.y), blue: Double(straight.z), opacity: Double(color.w))
            return .init(color: ink(flat, in: environment), location: CGFloat(y))
        }
    }

    private func inks(_ stops: [Gradient.Stop], in environment: EnvironmentValues) -> [Gradient.Stop] {
        stops.map { .init(color: ink($0.color, in: environment), location: $0.location) }
    }

    private func drawFace(in context: inout GraphicsContext, rect: CGRect, radius: CGFloat, face: Path, side: CGFloat,
                          glyph: GraphicsContext.ResolvedSymbol?) {
        let G = LumenToolbarIconGeometry.self
        let top = CGPoint(x: rect.midX, y: rect.minY)
        let foot = CGPoint(x: rect.midX, y: rect.maxY)
        let environment = context.environment

        // The face: its ground, then any accent or color, then a faint sheen over the upper half.
        // A muted mark lays all of that down as one fill (`mutedFaceStops`).
        let sheen = increasedContrast ? 0 : (dark ? 0.09 : 0.14) * (isPressed ? 0.5 : 1)
        let share = selected ? Self.selectedShare(dark: dark) : (dark ? 0.26 : 0.14)
        if tone != nil, let accent {
            context.fill(face, with: .linearGradient(Gradient(stops: mutedFaceStops(accent.opacity(share), sheen: sheen, in: environment)),
                                                     startPoint: top, endPoint: foot))
        } else {
            context.fill(face, with: .linearGradient(Gradient(colors: groundStops), startPoint: top, endPoint: foot))
            if let faceColor {
                context.fill(face, with: .linearGradient(Gradient(colors: [faceColor.mix(with: .white, by: 0.10), faceColor.mix(with: .black, by: 0.08)]),
                                                         startPoint: top, endPoint: foot))
            } else if let accent, !lighterFace || style == .clear {
                // Clear's ground is already white, so lightening it changes nothing there: a lighter
                // face takes white in the accent's place.
                context.fill(face, with: .color((lighterFace ? .white : accent).opacity(share)))
            }
            if sheen > 0 {
                context.fill(face, with: .linearGradient(Gradient(stops: [.init(color: .white.opacity(sheen), location: 0),
                                                                          .init(color: .white.opacity(0), location: 1)]),
                                                         startPoint: top, endPoint: CGPoint(x: rect.midX, y: rect.minY + side * 0.5)))
            }
        }

        // The rim: a fine bright line inside the edge, strongest at the top, softer at the foot.
        let rimWidth = max(pixel, side * 0.0098) * (increasedContrast ? 2 : 1)
        let rim = RoundedRectangle(cornerRadius: max(0, radius - rimWidth / 2), style: .continuous)
            .path(in: rect.insetBy(dx: rimWidth / 2, dy: rimWidth / 2))
        context.stroke(rim, with: .linearGradient(Gradient(stops: inks(rimStops, in: environment)), startPoint: top, endPoint: foot), lineWidth: rimWidth)

        // The ring: a hairline on the edge that separates the icon from the bar.
        context.stroke(face, with: .color(ink(ringColor, in: environment)), lineWidth: pixel * (increasedContrast ? 2 : 1))

        // The glyph, its longer side fitted to half the face and centered on it.
        if let glyph, glyph.size.width > 0, glyph.size.height > 0 {
            let scale = side * G.glyphRatio / max(glyph.size.width, glyph.size.height)
            var ink = context
            ink.translateBy(x: rect.midX, y: rect.midY)
            ink.scaleBy(x: scale, y: scale)
            guard let tone else {
                ink.draw(glyph, at: .zero, anchor: .center)
                return
            }
            // The app's glyph view has no color to ask for, so it alone is filtered: greyed, then
            // shifted to the accent's hue.
            let offset = Self.hueOffset(tone)
            var shift = ColorMatrix()
            (shift.r5, shift.g5, shift.b5) = (offset.red, offset.green, offset.blue)
            ink.addFilter(.colorMatrix(shift))
            ink.drawLayer { layer in
                var grey = layer
                grey.addFilter(.saturation(0))
                grey.drawLayer { $0.draw(glyph, at: .zero, anchor: .center) }
            }
        }
    }

    /// How much accent a selected face has.
    static func selectedShare(dark: Bool) -> Double { dark ? 0.34 : 0.20 }

    struct Shadow { let opacity: Double; let y: CGFloat; let radius: CGFloat }

    func shadows(_ side: CGFloat) -> [Shadow] {
        let weight = dark ? 1.6 : 1
        if isPressed { return [Shadow(opacity: 0.12 * weight, y: side * 0.010, radius: side * 0.019)] }
        let contact = Shadow(opacity: 0.22 * weight, y: side * 0.019, radius: side * 0.019)
        let ambient = isHovered ? Shadow(opacity: 0.18 * (dark ? 1.55 : 1), y: side * 0.058, radius: side * 0.115)
                                : Shadow(opacity: 0.14 * (dark ? 2 : 1), y: side * 0.038, radius: side * 0.077)
        return [contact, ambient]
    }

    /// Apple's System Light and System Dark icon grounds, lifted on hover and dimmed when pressed.
    /// A lighter face moves each toward white at the same alpha.
    var groundStops: [Color] {
        guard lighterFace else { return plainGroundStops }
        return plainGroundStops.map { stop in
            let color = stop.resolve(in: EnvironmentValues())
            let toward: Float = dark ? 0.22 : 1
            func lifted(_ value: Float) -> Double { Double(value + (1 - value) * toward) }
            return Color(.sRGB, red: lifted(color.red), green: lifted(color.green), blue: lifted(color.blue),
                         opacity: Double(color.opacity))
        }
    }

    private var plainGroundStops: [Color] {
        let lift = isHovered && !isPressed ? (dark ? 0.04 : 0.02) : 0
        let dim = isPressed ? (dark ? 0.03 : 0.05) : 0
        switch style {
        case .clear:
            return dark ? [Color(white: 1, opacity: 0.16 + lift - dim), Color(white: 1, opacity: 0.08 + lift - dim)]
                        : [Color(white: 1, opacity: 0.62 + lift - dim), Color(white: 1, opacity: 0.42 + lift - dim)]
        case .regular, .tinted:
            return dark ? [Color(white: 0.33 + lift - dim), Color(white: 0.24 + lift - dim)]
                        : [Color(white: 1 - dim), Color(white: 0.93 + lift - dim)]
        }
    }

    var rimStops: [Gradient.Stop] {
        let boost = increasedContrast ? 1.5 : 1
        if isPressed {
            return [.init(color: .black.opacity(dark ? 0.22 : 0.06), location: 0),
                    .init(color: .white.opacity(0.02), location: 0.5),
                    .init(color: .white.opacity((dark ? 0.10 : 0.30) * boost), location: 1)]
        }
        // Clear icons light their rim evenly, top and foot, as Apple's Clear appearance does.
        let topLight = dark ? 0.45 : 0.60, footLight = style == .clear ? topLight : (dark ? 0.14 : 0.22)
        return [.init(color: .white.opacity(min(1, topLight * boost)), location: 0),
                .init(color: .white.opacity(dark ? 0.03 : 0.04), location: 0.5),
                .init(color: .white.opacity(min(1, footLight * boost)), location: 1)]
    }

    var ringColor: Color {
        let base = dark ? 0.55 : 0.11
        return .black.opacity(increasedContrast ? min(1, base * 2.4) : base)
    }
}

/// The button style for top-bar buttons that draw their own glyph (the panel toggles, New Tab): a
/// borderless hit area whose label is drawn as a toolbar icon (`LumenToolbarIcon`). The caller
/// tracks hover, since a style can't own state across presses.
struct LumenToolbarIconGlyphButtonStyle: ButtonStyle {
    var isHovered: Bool
    var isSelected: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        IconBody(configuration: configuration, isHovered: isHovered, isSelected: isSelected)
    }

    private struct IconBody: View {
        let configuration: Configuration
        let isHovered: Bool
        let isSelected: Bool
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            LumenToolbarIcon(isHovered: isEnabled && isHovered, isPressed: isEnabled && configuration.isPressed, isSelected: isSelected) {
                configuration.label
            }
            .lumenDisabledFade(isEnabled)
            .frame(minWidth: metrics.layout.minimumHitTarget, minHeight: metrics.layout.minimumHitTarget)
            .contentShape(.rect)
        }
    }
}
