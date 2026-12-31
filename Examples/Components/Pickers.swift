import LumenTokens
import LumenUI
import SwiftUI

// Pickers
// Ask what is being picked: any color (color well, or a grid of them), one of the theme's hues
// (hue swatches in a row, or a hue button that opens them), an icon, or a font.
// See also: LumenPopUp, LumenSwitch, LumenThemeGallery, LumenAppearanceSettings

// LumenColorWell
// For: Letting people choose any color, such as a highlight or background, in the system color panel.
// Instead: `LumenHueSwatchPicker` for a category color that should follow the theme.
// Shown: Forms & Controls
struct LumenColorWellExample: View {
    @State private var highlight = Color.yellow

    var body: some View {
        LumenColorWell("Highlight", color: $highlight)
    }
}

// LumenHueSwatchPicker
// For: A color for a folder, tag or label, chosen from the theme's hues shown side by side.
// Instead: `LumenHuePickerButton` when there is only room for one control.
// Shown: Split Workspace Window
struct LumenHueSwatchPickerExample: View {
    @State private var hue = LumenToken.hueBlue

    var body: some View {
        LumenHueSwatchPicker(selection: $hue)
    }
}

// LumenHuePickerButton
// For: The same choice of hue in a tight row, such as in an inspector, with the swatches in a popover.
// Instead: `LumenHueSwatchPicker` when there is room to show them all.
// Shown: Popovers
struct LumenHuePickerButtonExample: View {
    @State private var hue = LumenToken.hueGreen

    var body: some View {
        LumenHuePickerButton("Folder Color", selection: $hue)
    }
}

// LumenCodeFontPicker
// For: The Settings control where people choose the monospaced font and size your app shows code in.
// Instead: `LumenFontPicker` when the style matters too, or for fonts that aren't monospaced.
// Shown: States & Rows
struct LumenCodeFontPickerExample: View {
    @AppStorage("editor.codeFont") private var codeFont = LumenCodeFont.standard

    var body: some View {
        LumenCodeFontPicker(selection: $codeFont)
    }
}

// LumenFontPicker
// For: Choosing a font by family, style and size, from monospaced families unless you pass others.
// Instead: `LumenCodeFontPicker` for the code font that Lumen's monospaced text follows.
// Shown: Forms & Controls
struct LumenFontPickerExample: View {
    @State private var family = "Menlo"
    @State private var style = "Regular"
    @State private var size = 14.0

    var body: some View {
        LumenFontPicker(family: $family, style: $style, size: $size)
    }
}

// LumenIconPicker
// For: Letting people give an item, such as a notebook or a project, an icon from a set you offer.
// Shown: Forms & Controls
struct LumenIconPickerExample: View {
    @State private var icon = "book"

    var body: some View {
        LumenIconPicker(selection: $icon, choices: [
            LumenIconChoice(id: "book", systemImage: "book.fill", hue: .hueBlue),
            LumenIconChoice(id: "star", systemImage: "star.fill", hue: .hueYellow),
            LumenIconChoice(id: "leaf", systemImage: "leaf.fill", hue: .hueGreen)
        ])
    }
}

// LumenColorGrid
// For: Many related colors edited together, named by row and column, such as a color scheme.
// Instead: `LumenColorWell` for one or two colors.
// Shown: Forms & Controls
struct LumenColorGridExample: View {
    @State private var colors: [[Color]] = [[.black, .gray], [.red, .pink]]

    var body: some View {
        LumenColorGrid(rows: ["Text", "Accent"], columns: ["Normal", "Bright"]) { row, column in
            $colors[row][column]
        }
    }
}

// LumenSwatchStrip
// For: A small preview of a set of colors, beside the name of a color scheme. It isn't clickable.
// Instead: `LumenSwatchMenuLabel` for the same preview on a menu item.
// Shown: Forms & Controls
struct LumenSwatchStripExample: View {
    var body: some View {
        HStack {
            LumenSwatchStrip([.red, .orange, .yellow, .green, .blue])
            Text("Sunset")
        }
    }
}

// LumenSwatchMenuLabel
// For: Menu items that each choose a color scheme and show its colors.
// Instead: `LumenSwatchStrip` outside a menu.
// Shown: Forms & Controls
struct LumenSwatchMenuLabelExample: View {
    @State private var scheme = "sunset"

    var body: some View {
        Menu("Color Scheme") {
            Button { scheme = "sunset" } label: {
                LumenSwatchMenuLabel("Sunset", colors: [.red, .orange, .yellow])
            }
            Button { scheme = "ocean" } label: {
                LumenSwatchMenuLabel("Ocean", colors: [.blue, .teal, .mint])
            }
        }
    }
}
