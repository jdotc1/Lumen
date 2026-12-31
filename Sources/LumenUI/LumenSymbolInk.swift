import AppKit
import SwiftUI
import LumenTokens

extension LumenResolvedPalette {
    /// `hue` for a bare symbol on `ground`: the same hue with its lightness moved just until it reads
    /// there (`LumenColor.symbolContrast`). A hue that already reads, and a token that isn't a hue,
    /// draw as they are. Icon tiles don't need it: their glyph is white on the hue.
    ///
    /// A component that draws an icon in a hue on one of Lumen's surfaces uses this, never
    /// `palette[hue]` (PRINCIPLES §9; a source check keeps it so).
    func symbolInk(_ hue: LumenToken, on ground: LumenToken) -> Color {
        guard hue.rawValue.hasPrefix("hue.") else { return self[hue] }
        let request = LumenSymbolInk.Request(palette: key, hue: hue, ground: ground)
        if let color = LumenSymbolInk.colors.withLock({ $0[request] }) { return color }
        // The tokens are dynamic, so the lightness is chosen at draw time in the look being drawn.
        let ink = NSColor(self[hue]), paper = NSColor(self[ground]), canvas = NSColor(self[.bgCanvas])
        let color = Color(nsColor: NSColor(name: nil) { appearance in
            var result = ink
            appearance.performAsCurrentDrawingAppearance {
                guard let own = LumenColor(ink, in: .displayP3), let paper = LumenColor(paper, in: .displayP3),
                      let canvas = LumenColor(canvas, in: .displayP3) else { return }
                result = own.reading(on: paper.over(canvas), in: .displayP3).nsColor(in: .displayP3)
            }
            return result
        })
        LumenSymbolInk.colors.withLock {
            if $0.count > 512 { $0.removeAll() }   // themes come and go; stay small
            $0[request] = color
        }
        return color
    }
}

private enum LumenSymbolInk {
    struct Request: Hashable {
        let palette: LumenPaletteKey
        let hue, ground: LumenToken
    }

    /// One color per palette, hue and ground, so an unchanged row compares equal and isn't redrawn.
    static let colors = LumenLock<[Request: Color]>([:])
}
