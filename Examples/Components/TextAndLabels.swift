import LumenTokens
import LumenUI
import SwiftUI

// Text and Labels
// For a small label ask what it says: a state (badge), how many (count), which category (tag),
// a name with its value (pill) or what kind of thing (symbol badge). Long text: read or edit?
// See also: LumenStatusLabel, LumenKeycap, LumenHighlightedText, LumenCodeListing

// LumenBadge
// For: A short fact about something, such as Draft or Signed, colored by what it means.
// Instead: `LumenStatusLabel` for a state such as Running; `LumenTag` for a category.
// Shown: Components, Glyphs, Settings Window
struct LumenBadgeExample: View {
    var body: some View {
        LumenBadge("Shipped", systemImage: "checkmark.circle.fill", tone: .success)
    }
}

// LumenCount
// For: How many things a row or section holds, at its trailing edge.
// Instead: `LumenBadge` when the number needs a word or a warning color.
// Shown: States & Rows
struct LumenCountExample: View {
    var body: some View {
        LumenListRow("Inbox", systemImage: "tray") {
            LumenCount(12)
        }
    }
}

// LumenTag
// For: Which category something belongs to, shown as a colored dot and its name.
// Instead: `LumenBadge` for a state such as a warning or success.
// Shown: Components
struct LumenTagExample: View {
    var body: some View {
        LumenTag("Recipes", token: .hueOrange)
    }
}

// LumenPill
// For: A small fact that needs its name, such as a version number or a total of songs.
// Instead: `LumenBadge` for a single word; `LumenPropertyRow` for a line in an inspector.
// Shown: Components, Glyphs
struct LumenPillExample: View {
    var body: some View {
        HStack {
            LumenPill(label: "version", value: "2.1.0")
            LumenPill(label: "songs", value: "48", style: .metric)
        }
    }
}

// LumenSymbolBadge
// For: A tiny colored icon that says what kind of thing a row is, such as a file type.
// Instead: `LumenBadge` when the kind should be spelled out.
// Shown: Components
struct LumenSymbolBadgeExample: View {
    var body: some View {
        LumenSymbolBadge(systemImage: "photo", token: .hueTeal, label: "Image")
    }
}

// LumenSelectableText
// For: Long read-only text, such as a report or transcript, that people select, copy and search.
// Instead: SwiftUI `Text` for short text; `LumenRichTextView` when people edit it.
// Shown: States & Rows
struct LumenSelectableTextExample: View {
    private let report = "Import finished.\n128 photos added.\n2 duplicates skipped."

    var body: some View {
        LumenSelectableText(report, accessibilityLabel: "Import report")
            .frame(height: 120)
    }
}

// LumenRichTextView
// For: Text the person writes with bold, italic, underline and lists, such as a note.
// Instead: `LumenSelectableText` to show text that can't be edited.
// Shown: Forms & Controls
struct LumenRichTextViewExample: View {
    @State private var note = AttributedString("Bring the tickets.")

    var body: some View {
        LumenRichTextView(text: $note, showsFormatBar: true)
    }
}

// .lumenTagTint
// For: Tinting a whole row in the color the person tagged it with.
// Instead: `LumenTag` to name the category in words.
struct LumenTagTintExample: View {
    var body: some View {
        LumenListRow("Tax papers", systemImage: "doc")
            .lumenTagTint(.orange)
    }
}

// .lumenNumericText
// For: A number that changes on screen and should roll to its new value instead of jumping.
// Shown: Motion
struct LumenNumericTextExample: View {
    @State private var plays = 41

    var body: some View {
        Button { plays += 1 } label: {
            Text("\(plays) plays")
                .lumenNumericText(value: plays)
        }
    }
}
