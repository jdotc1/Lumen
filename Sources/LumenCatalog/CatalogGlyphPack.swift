import Foundation
import LumenUI

/// The Catalog's test glyphs, registered from `Resources/glyphs.json` as an app registers its own.
enum CatalogGlyphPack {
    static let bundle = Bundle.module

    /// Registers once, on first use: at launch, or when the Glyphs page is built on its own.
    static let glyphs: [LumenGlyph] = {
        do {
            return try LumenGlyph.register(bundle: bundle)
        } catch {
            assertionFailure("The Catalog's glyph pack didn't register: \(error.localizedDescription)")
            return []
        }
    }()
}
