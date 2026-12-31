import SwiftUI
import XCTest
@testable import LumenUI

@MainActor
final class LumenFormsTests: XCTestCase {
    func testNumberFieldClampsAndRoundsToTheStep() {
        XCTAssertEqual(LumenNumberField.normalized(1.26, range: 1...3, step: 0.1)!, 1.3, accuracy: 0.0001)
        XCTAssertEqual(LumenNumberField.normalized(9, range: 1...3, step: 0.1), 3)
        XCTAssertEqual(LumenNumberField.normalized(-2, range: 0...10, step: 1), 0)
        XCTAssertNil(LumenNumberField.normalized(nil, range: 0...10, step: 1))
        XCTAssertNil(LumenNumberField.normalized(.infinity, range: 0...10, step: 1))
    }

    /// R6 Components #5: the number field counts steps from the range's lower bound, as the slider does.
    func testNumberFieldStepsFromTheLowerBoundLikeTheSlider() {
        XCTAssertEqual(LumenNumberField.normalized(1 + 2, range: 1...9, step: 2), 3, "One step up from 1 is 3, not 4")
        XCTAssertEqual(LumenNumberField.nudged(1, by: 1, range: 1...9, step: 2), 3)
        XCTAssertEqual(LumenNumberField.normalized("4", range: 1...9, step: 2), 5, "Typed values land on 1, 3, 5, 7, 9")
        for fraction in stride(from: 0.0, through: 1, by: 0.05) {
            let track = LumenSlider.value(at: fraction, in: 1...9, step: 2)
            XCTAssertEqual(LumenNumberField.normalized(track, range: 1...9, step: 2), track, "The field keeps every track value")
        }
    }

    /// R6 API #2: the whole-number field works in Int, so it neither traps at Int.max nor loses
    /// precision past 2⁵³.
    func testWholeNumberFieldIsExactAcrossInt() {
        let all = Int.min...Int.max
        XCTAssertEqual(LumenNumberField.normalized(String(Int.max), range: 0...Int.max, step: 1), Int.max)
        XCTAssertEqual(LumenNumberField.nudged(Int.max, by: 1, range: 0...Int.max, step: 1), Int.max)
        XCTAssertEqual(LumenNumberField.nudged(Int.min, by: -1, range: all, step: 1), Int.min)
        XCTAssertEqual(LumenNumberField.nudged(Int.max - 1, by: 1, range: 0...Int.max, step: 1), Int.max)
        let big = (1 << 53) + 1   // not representable as a Double
        XCTAssertEqual(LumenNumberField.normalized(String(big), range: all, step: 1), big)
        XCTAssertEqual(LumenNumberField.nudged(big, by: 1, range: all, step: 1), big + 1)
        XCTAssertEqual(LumenNumberField.normalized("1e300", range: 0...Int.max, step: 1), Int.max, "Past Int is the top")
        XCTAssertEqual(LumenNumberField.normalized("-1e300", range: all, step: 1), Int.min)
        XCTAssertEqual(LumenNumberField.normalized("2.6", range: 0...10, step: 1), 3)
        XCTAssertNil(LumenNumberField.normalized("abc", range: 0...10, step: 1))
        // The grid across the whole range, where Int subtraction would overflow.
        XCTAssertEqual(LumenStepping.snapped(Int.max, in: all, step: 2), Int.max, "A step past the top clamps to the top")
        XCTAssertEqual(LumenStepping.snapped(0, in: all, step: 3), 1, "Counted from Int.min, the grid is 1 mod 3 at zero")
        XCTAssertEqual(LumenStepping.snapped(9, in: 0...9, step: 2), 9, "As the Double grid: round, then clamp")
        XCTAssertEqual(LumenNumberField.normalized(9, range: 0...9, step: 2), 9)
    }

    /// A comma or a point means what it means where the person is, and never something in between.
    func testTypedNumbersFollowTheRegionsSeparators() {
        let us = Locale(identifier: "en_US"), german = Locale(identifier: "de_DE")
        func whole(_ text: String, _ locale: Locale) -> Int? {
            LumenNumberField.normalized(text, range: 0...10_000_000, step: 1, locale: locale)
        }
        XCTAssertEqual(whole("1,000", us), 1_000)
        XCTAssertEqual(whole("1.000", german), 1_000)
        XCTAssertEqual(whole("1.000", us), 1)
        XCTAssertEqual(whole("1,000", german), 1)
        XCTAssertEqual(LumenNumberText.double("1,5", locale: german), 1.5)
        XCTAssertEqual(LumenNumberText.double("1.234.567,25", locale: german), 1_234_567.25)
        XCTAssertEqual(LumenNumberText.double("-.5", locale: us), -0.5)
        for (text, locale) in [("1,5", us), ("1.5", german), ("1,00", us), ("1,0000", us), (",100", us), ("1.5.2", us),
                               ("1.000,5", us), ("12abc", us), ("", us), ("-", us), (".", us), ("nan", us), ("0x10", us)] {
            XCTAssertNil(LumenNumberText.double(text, locale: locale), "\(text) in \(locale.identifier)")
        }
        XCTAssertEqual(LumenNumberText.double("10,00,000", locale: Locale(identifier: "en_IN")), 1_000_000)
        XCTAssertEqual(LumenNumberText.double("1 234,5", locale: Locale(identifier: "fr_FR")), 1_234.5, "A typed space groups")
        XCTAssertEqual(LumenNumberText.double("1'234", locale: Locale(identifier: "de_CH")), 1_234, "So does a straight apostrophe")
        XCTAssertEqual(LumenNumberText.double("\u{200E}\u{2212}12", locale: us), -12)
        // What a field shows always reads back.
        for id in ["en_US", "de_DE", "fr_FR", "de_CH", "en_IN", "ar_EG", "sv_SE", "pt_PT"] {
            let locale = Locale(identifier: id)
            for value in [-1_234_567.5, 0, 0.25, 98_765] {
                XCTAssertEqual(LumenNumberText.double(value.formatted(.number.locale(locale)), locale: locale), value, id)
            }
        }
    }

    /// A field that shows "10,000" is edited digit by digit; its own separators end up anywhere.
    func testAFieldsOwnGroupingNeverSpoilsAnEdit() {
        let us = Locale(identifier: "en_US"), german = Locale(identifier: "de_DE")
        func number(_ shown: String, _ typed: String, _ locale: Locale) -> Double? {
            var draft = LumenFieldDraft(shown)
            draft.text = typed
            return draft.editedNumber(locale: locale).flatMap { LumenNumberText.double($0, locale: locale) }
        }
        XCTAssertEqual(number("10,000", "10,00", us), 1_000, "Backspace at the end")
        XCTAssertEqual(number("10,000", "10,0000", us), 100_000, "One more digit")
        XCTAssertEqual(number("1,234,567", "1,24,567", us), 124_567, "One less in the middle")
        XCTAssertEqual(number("1,234.5", "1,24.5", us), 124.5)
        XCTAssertEqual(number("10.000", "10.00", german), 1_000)
        XCTAssertEqual(number("10,000", "2,500", us), 2_500)
        XCTAssertNil(number("250", "1,5", us), "A separator the person typed still has to make sense")
        XCTAssertNil(number("10,000", "12abc", us))
        XCTAssertNil(number("10,000", "10,000", us), "Nothing edited")
    }

    func testRemovingOneOfTwoEqualRowsLeavesTheOther() {
        let rows = LumenListEditor.rows(["a", "b", "a"])
        XCTAssertEqual(Set(rows).count, 3, "Every row has an identity of its own")
        XCTAssertEqual(LumenListEditor.removing(rows[2], from: ["a", "b", "a"]), ["a", "b"])
        XCTAssertEqual(LumenListEditor.removing(rows[0], from: ["a", "b", "a"]), ["b", "a"])
        XCTAssertEqual(LumenListEditor.removing(rows[2], from: ["a", "b"]), ["a", "b"], "A row that's gone removes nothing")
    }

    func testListEditorRefusesBlanksAndDuplicates() {
        XCTAssertEqual(LumenListEditor.adding(" Build/** ", to: ["*.swift"]), ["*.swift", "Build/**"])
        XCTAssertNil(LumenListEditor.adding("   ", to: []))
        XCTAssertNil(LumenListEditor.adding("*.swift", to: ["*.swift"]))
    }

    func testInheritedPickerNamesTheDefault() {
        XCTAssertEqual(LumenInheritedPicker<String>.label(for: nil, inherited: "HTML", defaultLabel: "Global Default", title: { $0 }),
                       "Global Default (HTML)")
        XCTAssertEqual(LumenInheritedPicker<String>.label(for: "Swift", inherited: "HTML", defaultLabel: "Default", title: { $0 }), "Swift")
    }

    func testSettingsSearchMatchesSettingNamesAndListsThem() {
        let pane = LumenSettingsCategory(id: "a", title: "Appearance", systemImage: "paintpalette", hue: .hueViolet,
                                         settings: ["Listing font", "Font size", "Density"]) { EmptyView() }
        XCTAssertTrue(pane.matches("dens"))
        XCTAssertEqual(pane.matchingSettings("font"), ["Listing font", "Font size"])
        XCTAssertEqual(pane.matchingSettings(""), [])
        XCTAssertFalse(pane.matches("python"))
    }
}
