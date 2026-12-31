import LumenTokens
import LumenUI
import SwiftUI

// Entry
// Ask what the person is putting in: a line of text, a number, a date or time, several items,
// or a key press. Take the field for that, and an editor when they build a whole list or rule.
// See also: LumenPopUp, LumenSettingsTextRow, LumenSettingsNumberRow, LumenFilterField

// LumenTextField
// For: One line of free text in an inspector or form that your app lays out itself.
// Instead: `LumenComboField` to suggest values; `LumenSettingsTextRow` for a named setting.
// Shown: Settings, Settings Window
struct LumenTextFieldExample: View {
    @State private var title = "Morning walk"

    var body: some View {
        LumenTextField("Photo title", text: $title, onSubmit: { saveTitle(title) })
    }
}

// LumenNumberField
// For: A number the person knows and wants to type or nudge, kept within limits, with its unit.
// Instead: `LumenSlider` to set a level by feel; `LumenSettingsNumberRow` for a named setting.
// Shown: Forms & Controls
struct LumenNumberFieldExample: View {
    @State private var copies = 2

    var body: some View {
        LumenNumberField(value: $copies, in: 1...99, unit: "copies")
    }
}

// LumenComboField
// For: Text that is usually one of a few known values but may also be anything the person types.
// Instead: `LumenPopUp` when only the listed values are allowed.
// Shown: Forms & Controls
struct LumenComboFieldExample: View {
    @State private var genre = "Jazz"

    var body: some View {
        LumenComboField(text: $genre, suggestions: ["Classical", "Jazz", "Folk"], prompt: "Genre")
    }
}

// LumenSlider
// For: A level within a range that people set by dragging, such as volume, opacity or a delay.
// Instead: `LumenNumberField` when the exact figure is what matters.
// Shown: Forms & Controls
struct LumenSliderExample: View {
    @State private var volume = 60.0

    var body: some View {
        LumenSlider(value: $volume, in: 0...100, step: 5, showsField: true, unit: "%")
    }
}

// LumenDateField
// For: A calendar day, such as a due date, typed or stepped in place, or picked from a calendar popover.
// Instead: `LumenTimeField` for the time of day; use both on one `Date` when you need both.
// Shown: Forms & Controls
struct LumenDateFieldExample: View {
    @State private var due = Date.now

    var body: some View {
        LumenDateField(selection: $due, style: .graphicalPopover)
    }
}

// LumenDateRangeField
// For: A span of whole days, such as a trip or a report period, typed or picked from a month.
// Instead: `LumenDateField` for a single day.
// Shown: Forms & Controls
struct LumenDateRangeFieldExample: View {
    @State private var trip = Date.now..<Date.now

    var body: some View {
        LumenDateRangeField(selection: $trip)
    }
}

// LumenTimeField
// For: A time of day, such as when a reminder or a nightly backup should run.
// Instead: `LumenDateField` for the day.
// Shown: Forms & Controls
struct LumenTimeFieldExample: View {
    @State private var reminder = Date.now

    var body: some View {
        LumenTimeField(selection: $reminder)
    }
}

// LumenTokenField
// For: Several short words on one thing, such as tags or recipients, added and removed as chips.
// Instead: `LumenListEditor` for longer entries that each need a row of their own.
// Shown: Forms & Controls
struct LumenTokenFieldExample: View {
    @State private var tags = ["travel", "family"]

    var body: some View {
        LumenTokenField(tokens: $tags, prompt: "Add tag", suggestions: ["travel", "work", "garden"])
    }
}

// LumenStepper
// For: A number changed in small fixed steps with minus and plus, with no typing.
// Instead: `LumenNumberField` when people may want to type the value.
// Shown: Forms & Controls
struct LumenStepperExample: View {
    @State private var guests = 2.0

    var body: some View {
        LumenStepper(value: $guests, in: 1...12, formatter: { "\($0.formatted()) guests" })
    }
}

// LumenListEditor
// For: A list of short strings the person adds to and removes from, such as ignored file names.
// Instead: `LumenTokenField` for a few short tags; `LumenKeyValueEditor` for names with values.
// Shown: Forms & Controls
struct LumenListEditorExample: View {
    @State private var ignored = ["*.tmp", "*.log"]

    var body: some View {
        LumenListEditor(items: $ignored, addPrompt: "Add pattern", monospaced: true)
    }
}

// LumenSentenceRow
// For: A setting that reads best as a sentence with its controls inside, such as a limit on uploads.
// Instead: `LumenSettingsRow` for a plain name with one control.
// Shown: Forms & Controls
struct LumenSentenceRowExample: View {
    @State private var limits = true
    @State private var speed = 500

    var body: some View {
        LumenSentenceRow(isOn: $limits, label: "Limit uploads") {
            LumenSentenceText("Limit uploads to")
            LumenNumberField(value: $speed, in: 50...5000, step: 50)
            LumenSentenceText("KB/s")
        }
    }
}

// LumenSentenceText
// Part of: LumenSentenceRow
// For: The words between the controls of such a sentence.
// Shown: Forms & Controls

// LumenKeyValueEditor
// For: Pairs of names and values that the person makes up, such as environment variables.
// Instead: `LumenListEditor` for single strings.
// Shown: Forms & Controls
struct LumenKeyValueEditorExample: View {
    @State private var fields = [
        LumenKeyValue(key: "artist", value: "Unknown"),
        LumenKeyValue(key: "year", value: "2024")
    ]

    var body: some View {
        LumenKeyValueEditor(entries: $fields)
    }
}

// LumenShortcutRecorder
// For: Letting people choose their own keyboard shortcut for a command.
// Shown: Search & Navigation
struct LumenShortcutRecorderExample: View {
    @State private var shortcut: KeyboardShortcut? = KeyboardShortcut("n", modifiers: .command)

    var body: some View {
        LumenShortcutRecorder(shortcut: $shortcut)
    }
}

// .lumenExactText
// For: Keys, identifiers and hashes that must stay as typed, with no smart quotes or autocorrection.
struct LumenExactTextExample: View {
    @State private var licenseKey = ""

    var body: some View {
        LumenTextField("License key", text: $licenseKey, monospaced: true)
            .lumenExactText()
    }
}

// .lumenFieldStyle
// For: A plain `TextField` of your own, for a bar or a row where `LumenTextField` is too much. It keeps its font's height.
// Instead: `LumenTextField` for a field in a form, `LumenInlineField` in a `LumenFieldRow`.
struct LumenFieldStyleExample: View {
    @State private var caption = ""

    var body: some View {
        TextField("Caption", text: $caption)
            .lumenFieldStyle(.plain)
            .font(.title3)
    }
}

// LumenRuleEditor
// For: Rules the person builds from conditions, such as a saved search or a mail filter.
// Shown: Forms & Controls
struct LumenRuleEditorExample: View {
    @State private var match = LumenRuleMatch.all
    @State private var conditions = [
        LumenRuleCondition(field: "Name", comparison: "contains", value: "draft")
    ]

    var body: some View {
        LumenRuleEditor(match: $match, conditions: $conditions, fields: ["Name", "Kind"],
                        comparisons: { _ in ["is", "contains"] })
    }
}

// LumenCompletionList
// For: Suggestions under the cursor while someone types in an editor or command line you built.
// Instead: `LumenComboField` for a field with a fixed set of suggestions.
// Shown: Search & Navigation
struct LumenCompletionListExample: View {
    @State private var selection: String? = "swift.print"

    var body: some View {
        LumenCompletionList([
            LumenCompletion(id: "swift.print", "print", detail: "(String)", kind: .function),
            LumenCompletion(id: "task.priority", "priority", detail: "Int", kind: .property)
        ], typed: "pri", selection: $selection, onAccept: { insert($0.name) })
    }
}

private func saveTitle(_ title: String) {}
private func insert(_ text: String) {}
