import LumenTestSupport
import LumenTokens
import XCTest
@testable import LumenUI
@testable import LumenCatalog

@MainActor
final class CatalogThemeMenuTests: XCTestCase {
    /// While the theme editor shows a draft, the draft is the theme drawn, and no command matched it: the chosen one
    /// was offered as if it weren't.
    func testTheChosenThemeStaysMarkedWhileTheEditorPreviewsAnother() throws {
        let store = LumenThemeStore(configuration: .init(appName: "Theme menu"), registry: .core)
        store.select(LumenThemes.midnightID)
        let session = LumenThemeEditorSession(base: LumenThemes.contrast, store: store, editsInPlace: false)
        session.beginPreview()
        defer { session.endPreview() }
        XCTAssertNotEqual(store.theme().id, LumenThemes.midnightID)
        XCTAssertEqual(CatalogPalette.themes(store: store).filter { !$0.isEnabled }.map(\.id), ["theme.\(LumenThemes.midnightID)"])
    }
}
