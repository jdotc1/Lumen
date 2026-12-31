import LumenTokens
import LumenUI
import SwiftUI

// Icons
// Is it a mark in text or a button, or a colored square that identifies something? Use a symbol
// for the first and an icon tile for the second. A glyph view draws one glyph at a size you set.
// See also: LumenSymbolBadge, LumenToolbarIcon, LumenAppIcon

// LumenSymbol
// For: An icon by name, either a system symbol or one of Lumen's own, at the size of the text.
// Instead: `LumenIconTile` for a colored square icon.
// Shown: Glyphs, Motion, Menu Bar Panel
struct LumenSymbolExample: View {
    var body: some View {
        HStack {
            LumenSymbol("folder")
            Text("Documents")
        }
    }
}

// LumenIconTile
// For: A solid colored square icon for a section or for an item that has no picture of its own.
// Instead: `LumenSymbol` for a mark in text; `LumenSymbolBadge` for a tiny tinted one in a row.
// Shown: Icon Tiles, Glyphs, Popovers, Split Workspace Window, Binary Inspector Window
struct LumenIconTileExample: View {
    var body: some View {
        HStack {
            LumenIconTile("music.note", hue: .huePink)
            Text("Playlists")
        }
    }
}

// .lumenIconRole
// Part of: LumenIconTile
// For: A tile that heads a section or is a whole button, so that layout tests expect it larger.
struct LumenIconRoleExample: View {
    var body: some View {
        Button {
            showLibrary()
        } label: {
            LumenIconTile("books.vertical", hue: .hueBlue, size: 28, label: "Library")
                .lumenIconRole(.control)
        }
        .buttonStyle(.lumenPlain)
    }
}

// LumenGlyphView
// For: One of Lumen's drawn glyphs, or one your app drew in code, at an exact size.
// Instead: `LumenSymbol` when you have a name and want it to match the text.
struct LumenGlyphViewExample: View {
    var body: some View {
        LumenGlyphView(.lens, size: 48, label: "Search")
    }
}

// .lumenIconOnlyControl
// For: Your own icon-only button, so that layout tests fail when its click area is too small.
// Instead: `.lumenToolbarIcon` or `.lumenPanelIcon`, which already include this check.
// Shown: Split Workspace Window
struct LumenIconOnlyControlExample: View {
    var body: some View {
        Button {
            addItem()
        } label: {
            Image(systemName: "plus")
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add")
        .lumenIconOnlyControl("Add")
    }
}

private func showLibrary() {}
private func addItem() {}
