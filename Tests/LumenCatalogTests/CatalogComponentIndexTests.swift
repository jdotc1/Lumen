import LumenConformance
import LumenUI
import SwiftUI
import XCTest
@testable import LumenCatalog

@MainActor
final class CatalogComponentIndexTests: XCTestCase {
    private var entries: [CatalogIndex.Entry] { CatalogIndex.families.flatMap(\.entries) }

    func testSearchFindsAComponentByItsNameAndByWhatItIsFor() {
        XCTAssertGreaterThan(entries.count, 250)
        func names(_ query: String) -> [String] { CatalogIndex.matches(query).map(\.id) }
        XCTAssertEqual(names("LumenBanner").first, "LumenBanner")
        XCTAssertEqual(names("banner").first, "LumenBanner")
        XCTAssertEqual(names(".lumenCard").first, ".lumenCard")
        XCTAssertEqual(names("card").first, ".lumenCard", "A name that starts with the word comes before one that contains it")
        XCTAssertEqual(names("message corner"), [".lumenNotices"], "What it is for finds it too")
        XCTAssertTrue(names("LumenPlainButtonStyle").contains(".lumenPlain"), "Every name of an entry finds it")
        XCTAssertEqual(names("  "), [])
        XCTAssertEqual(names("zzz"), [])
        XCTAssertEqual(names("BANNER"), names("banner"))
    }

    /// What the index links to can be opened: another entry, a page or a window.
    func testEveryLinkLeadsSomewhere() {
        for entry in entries {
            for place in entry.shown {
                XCTAssertTrue(CatalogPage(rawValue: place) != nil || CatalogWindowPlace(rawValue: place) != nil, "\(entry.id): \(place)")
            }
            let text = CatalogIndex.text(entry.instead, links: true)
            for run in text.runs {
                guard let link = run.link else { continue }
                XCTAssertEqual(link.host(), "component")
                XCTAssertNotNil(CatalogIndex.match(named: String(link.path(percentEncoded: false).dropFirst())), "\(entry.id): \(link)")
            }
        }
        XCTAssertEqual(CatalogIndex.link("place", "Forms & Controls")?.path(percentEncoded: false), "/Forms & Controls")
        XCTAssertEqual(CatalogIndex.text("Use `LumenBanner` or `Toggle`.", links: true).runs.compactMap(\.link).count, 1)
    }

    func testTheCommandPaletteOpensAnEntry() throws {
        let state = CatalogIndexState()
        let commands = CatalogIndex.commands { state.reveal($0) }
        XCTAssertEqual(commands.count, entries.flatMap(\.names).count)
        XCTAssertEqual(Set(commands.map(\.id)).count, commands.count)
        XCTAssertTrue(commands.allSatisfy { $0.subtitle?.contains("`") == false })
        XCTAssertEqual(Set(CatalogPalette.scoped(commands).map(\.scope)), ["Components"])
        state.query = "list"
        try XCTUnwrap(commands.first { $0.title == "LumenPlainButtonStyle" }).perform()
        XCTAssertEqual(state.query, "")
        XCTAssertEqual(state.openEntry, ".lumenPlain")
        XCTAssertEqual(state.openFamilies, ["Buttons"])
        let first = state.request
        state.reveal(".lumenPlain")
        XCTAssertNotEqual(state.request, first, "Asking again scrolls to it again")
        state.reveal("LumenNothing")
        XCTAssertEqual(state.openEntry, ".lumenPlain")
    }

    /// The page fits its column closed, searching and with an entry open.
    func testThePageKeepsItsLabels() {
        func page(_ change: (CatalogIndexState) -> Void) -> some View {
            let state = CatalogIndexState()
            change(state)
            return ScrollView {
                CatalogPageView(page: .index).frame(maxWidth: .infinity, alignment: .topLeading)
            }.environment(state)
        }
        let sizes = [CatalogLayout.pageMinWidth, 1100].map { CGSize(width: $0, height: 3000) }
        for (name, change) in [("closed", { _ in }), ("an entry", { $0.reveal("LumenBanner") }), ("a long entry", { $0.reveal(".lumenPlain") }),
                               ("a search", { $0.query = "list" }), ("no match", { $0.query = "zzz" })] as [(String, (CatalogIndexState) -> Void)] {
            XCTAssertEqual(LumenConformance.truncation(sizes: sizes) { page(change) }, [], name)
            XCTAssertEqual(LumenConformance.overflow(sizes: sizes) { page(change) }, [], name)
        }
    }
}
