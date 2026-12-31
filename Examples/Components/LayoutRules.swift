import LumenTokens
import LumenUI
import SwiftUI

// Layout Rules
// Ask what must not happen to the text. To let it take more lines, use the wrapping modifier. To
// have layout checks watch a label, column or box, or skip fixed-size text, use those that only
// report. Use the offscreen modifier when you draw views into images yourself.

// .lumenWrapsWithoutTruncating
// For: A sentence or message that should take as many lines as it needs, also in a narrow split view.
// Instead: `.lumenNeverTruncates` for a label that has to stay on one line.
// Shown: Menus, Data & Git, Scale, Wizard Window
struct LumenWrapsWithoutTruncatingExample: View {
    var body: some View {
        Text("These photos are still uploading. Keep the app open until they finish.")
            .lumenWrapsWithoutTruncating()
    }
}

// .lumenNeverTruncates
// For: A one-line title or button label that must never be cut off, so that Lumen's layout checks report it.
// Instead: `.lumenWrapsWithoutTruncating` to keep text from being cut off; this one only reports it.
// Shown: Menu Bar Panel, Binary Inspector Window
struct LumenNeverTruncatesExample: View {
    var body: some View {
        Text("Recently Deleted")
            .font(.headline)
            .lineLimit(1)
            .lumenNeverTruncates("Recently Deleted")
    }
}

// .lumenFixedContainer
// For: A card or tile with a fixed height, so that layout checks report content that doesn't fit.
// Instead: `.lumenNeverTruncates` for one label; `.lumenColumnContent` for width. Not for scroll views.
struct LumenFixedContainerExample: View {
    var body: some View {
        VStack(alignment: .leading) {
            Text("Weekend Mix").font(.headline)
            Text("18 songs")
        }
        .lumenFixedContainer("Playlist card")
        .frame(width: 200, height: 80)
    }
}

// .lumenReportsVisibleText
// For: A column of shortened names, so that layout checks report two different names that look the same.
// Instead: `.lumenNeverTruncates` for a label that must not be shortened at all.
struct LumenReportsVisibleTextExample: View {
    let name = "Holiday photos from the coast, part 2.zip"

    var body: some View {
        Text(name)
            .font(.system(size: 12))
            .lineLimit(1)
            .truncationMode(.middle)
            .lumenReportsVisibleText(name, column: "Files.Name", font: .systemFont(ofSize: 12),
                                     truncation: .middle)
    }
}

// .lumenFixedTextSize
// For: Text that stays one size at every text size on purpose, so that the text size check skips it.
struct LumenFixedTextSizeExample: View {
    var body: some View {
        Text("A4")
            .font(.system(size: 9))
            .lumenFixedTextSize()
    }
}

// .lumenRendersOffscreen
// For: Your own image tests with `ImageRenderer`, which can't draw scroll views, fields or menus.
// Instead: `LumenSnapshot` in `LumenConformance` when Lumen renders the image for you; it already sets this.
struct LumenRendersOffscreenExample: View {
    @State private var query = ""

    var body: some View {
        LumenFilterField(text: $query, prompt: "Filter notes")
            .lumenRendersOffscreen()
    }
}
