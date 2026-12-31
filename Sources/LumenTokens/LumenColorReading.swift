import Foundation

extension LumenColor {
    /// The least contrast of a symbol with the surface behind it: 3:1 (WCAG 2.x, non-text), with a
    /// margin for rounding to 8 bits.
    package static let symbolContrast = 3.05

    /// This color with only its OKLab lightness moved, away from `ground`, until its contrast there is
    /// `minimum`; unchanged when it already reads. Its chroma gives way only where a color space can't
    /// show it at that lightness.
    package func reading(on ground: LumenColor, atLeast minimum: Double = symbolContrast,
                         in space: LumenColorSpace = .sRGB) -> LumenColor {
        func reads(_ color: LumenColor) -> Bool { color.over(ground).contrastRatio(against: ground, in: space) >= minimum }
        guard !reads(self) else { return self }
        let lab = oklab(in: space)
        let chroma = hypot(lab.a, lab.b), hue = atan2(lab.b, lab.a)
        func color(_ lightness: Double) -> LumenColor {
            func at(_ chroma: Double) -> LumenColor? {
                LumenValidator.oklchColor(lightness: lightness, chroma: chroma, hue: hue, alpha: alpha, space: space)
            }
            if let full = at(chroma) { return full }
            var shown = 0.0, lost = chroma
            for _ in 0..<12 {
                let middle = (shown + lost) / 2
                if at(middle) != nil { shown = middle } else { lost = middle }
            }
            return at(shown) ?? LumenColor(red: lightness < 0.5 ? 0 : 1, green: lightness < 0.5 ? 0 : 1, blue: lightness < 0.5 ? 0 : 1, alpha: alpha)
        }
        // Black reads better than white on a ground lighter than this luminance.
        let end = ground.relativeLuminance(in: space) > 0.179 ? 0.0 : 1.0
        var failing = lab.l, passing = end
        for _ in 0..<14 {
            let middle = (failing + passing) / 2
            if reads(color(middle)) { passing = middle } else { failing = middle }
        }
        return color(passing)
    }
}
