import Foundation

/// The text of a field that edits a value, and whether the person has changed it.
///
/// A field writes its value only from text the person edited: passing through a field (Tab, a click
/// elsewhere) never writes, even when the text shows less than the value holds, such as a rounded
/// fraction. Until it's edited, the text follows the value, also while the field has the focus.
struct LumenFieldDraft: Equatable {
    var text: String
    /// What the value read as when the text was last set from it.
    private var shown: String

    init(_ value: String = "") {
        text = value
        shown = value
    }

    /// The text the person typed, or `nil` while the field still shows its value.
    var edited: String? { text == shown ? nil : text }

    /// The same for a field that shows a number: the grouping it drew itself never spoils an edit.
    func editedNumber(locale: Locale = .current) -> String? {
        edited.map { LumenNumberText.withoutOwnGrouping($0, shown: shown, locale: locale) }
    }

    /// The value reads as `value` now. Text being edited stays; it's applied when editing ends.
    mutating func follow(_ value: String) {
        if edited == nil { text = value }
        shown = value
    }

    /// Editing ended: show the value, whatever was typed.
    mutating func reset(to value: String) {
        text = value
        shown = value
    }
}
