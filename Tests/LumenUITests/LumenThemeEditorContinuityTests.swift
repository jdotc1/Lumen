import LumenTokens
import XCTest
@testable import LumenUI

/// Undo steps during a drag, and what an editor and a saved theme go by after Save.
@MainActor
final class LumenThemeEditorContinuityTests: XCTestCase {
    private func makeSession(folder: URL) -> LumenThemeEditorSession {
        LumenThemeEditorSession(base: LumenThemes.standard, store: TestPack.store(registry: .core, folder: folder),
                                editsInPlace: false)
    }

    func testOneDragIsOneUndoStepAndTheNextDragIsAnother() throws {
        let session = makeSession(folder: try temporaryFolder())
        var presses: UInt32 = 1
        var isDown = true
        session.pointer = { (presses, isDown) }
        let original = session.draft
        session.setColor("#111111", for: .accent, appearance: .light)
        session.setColor("#222222", for: .accent, appearance: .light)
        // The last change arrives as the button comes up.
        isDown = false
        session.setColor("#333333", for: .accent, appearance: .light)
        let first = session.draft

        (presses, isDown) = (2, true)
        session.setColor("#444444", for: .accent, appearance: .light)
        session.setColor("#555555", for: .accent, appearance: .light)

        session.undo()
        XCTAssertEqual(session.draft, first)
        session.undo()
        XCTAssertEqual(session.draft, original)
        XCTAssertFalse(session.canUndo)
        session.redo()
        XCTAssertEqual(session.draft, first)

        // Changes with the button up, and another color during a press, keep steps of their own.
        (presses, isDown) = (3, false)
        session.setColor("#666666", for: .accent, appearance: .light)
        session.setColor("#777777", for: .accent, appearance: .light)
        session.undo()
        XCTAssertNotEqual(session.draft, first)
        session.undo()
        XCTAssertEqual(session.draft, first)
        isDown = true
        session.setColor("#888888", for: .accent, appearance: .light)
        session.setColor("#999999", for: .accent, appearance: .dark)
        session.undo()
        XCTAssertNotEqual(session.draft, first)
        session.undo()
        XCTAssertEqual(session.draft, first)
    }

    func testAnEditorThatStaysOpenGoesOnFromTheThemeItSaved() throws {
        let session = makeSession(folder: try temporaryFolder())
        session.beginPreview()
        session.setTypeScale(1.1)
        try session.save()
        let first = session.store.theme()
        XCTAssertEqual(session.base.id, first.id)
        XCTAssertFalse(session.canUndo)
        XCTAssertFalse(session.isMetricOverridden(.typeScale))
        XCTAssertEqual(session.draft.metrics?.typeScale, 1.1)

        session.setSpacingScale(1.1)
        try session.save()
        let second = session.store.theme()
        XCTAssertNotEqual(second.id, first.id)
        XCTAssertEqual(session.base.id, second.id)
        XCTAssertEqual(second.metrics?.typeScale, 1.1)
        XCTAssertEqual(second.metrics?.spacingScale, 1.1)
        session.endPreview()
    }

    func testASavedSeedIsDescribedByItsSeed() throws {
        let store = TestPack.store(registry: .core, folder: try temporaryFolder())
        let seed = try LumenTheme.seeded()
        let url = try store.saveUserTheme(name: "Seeded", inheriting: seed, overrides: [:],
                                          highContrastOverrides: [:], metrics: nil)
        XCTAssertEqual(try LumenThemeLibrary.decodeTheme(Data(contentsOf: url)).summary, seed.summary)

        let child = try store.saveUserTheme(name: "Child", inheriting: LumenThemes.standard, overrides: [:],
                                            highContrastOverrides: [:], metrics: nil)
        XCTAssertTrue(try LumenThemeLibrary.decodeTheme(Data(contentsOf: child)).summary.contains(LumenThemes.standard.name))
    }
}
