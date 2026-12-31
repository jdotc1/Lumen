import LumenTokens
import LumenUI
import SwiftUI

// Search and Commands
// What is the person after? A command by name: the command palette. Text inside files: the find
// panel with search results. One typed value: an input palette. Keys to learn: the shortcuts sheet.
// See also: LumenCommandMenu, LumenFilterField, .lumenPanelCommands, .lumenPaneCommands

// .lumenCommandPalette
// For: Letting people find and run any command by typing its name, in a panel that opens with ⌘K.
// Instead: `LumenFindPanel` for searching text; `.lumenCommandMenu` for a short list of actions.
// Shown: Workspace Window
struct LumenCommandPaletteModifierExample: View {
    @State private var showsPalette = false

    var body: some View {
        LibraryContent()
            .lumenCommandPalette(isPresented: $showsPalette, commands: [
                LumenCommand(id: "note.new", "New Note", category: "File",
                             systemImage: "square.and.pencil") { newNote() },
                LumenCommand(id: "note.export", "Export as PDF", category: "File",
                             systemImage: "square.and.arrow.up") { exportNote() },
            ])
    }
}

// LumenViewCommands
// For: Menu bar items for the command palette, showing and hiding side panels and switching tabs.
// Instead: `CommandMenu` for your app's own commands.
// Shown: Workspace Window
struct LumenViewCommandsExample: Commands {
    var body: some Commands {
        // Add to a scene with `.commands`. Panel items act on windows using `.lumenPanelCommands`.
        LumenViewCommands()
    }
}

// .lumenMenuOwnsShortcuts
// Part of: LumenViewCommands
// For: A window of an app with these menu items, so its toolbar and palette don't claim their keys.
// Shown: Workspace Window
struct LumenMenuOwnsShortcutsExample: View {
    var body: some View {
        LibraryContent()
            .lumenMenuOwnsShortcuts()
    }
}

// LumenFindPanel
// For: Searching the text of many files from a sidebar, with a choice of where to look and optional replacing.
// Instead: `LumenFilterField` for filtering one list; `.lumenCommandPalette` for finding commands.
// Shown: Search & Navigation
struct LumenFindPanelExample: View {
    @State private var query = LumenFindQuery()
    @State private var scope = "All Notes"

    var body: some View {
        LumenFindPanel(query: $query, scope: $scope, scopes: ["All Notes", "Open Notes"],
                       scopeTitle: { $0 }, onFind: { find(query) },
                       onReplaceAll: { replaceAll(query) })
    }
}

// LumenSearchResults
// For: Matching lines from many files, grouped by file, where clicking a line opens it.
// Instead: `LumenHighlightedText` for marking matches in a list of your own.
// Shown: Search & Navigation
struct LumenSearchResultsExample: View {
    @State private var collapsed: Set<String> = []

    var body: some View {
        LumenSearchResults([
            LumenSearchFile(id: "notes/trip.txt", name: "trip.txt", matches: [
                LumenSearchMatch(line: 4, text: "Book the train to the coast", ranges: [9..<14]),
            ]),
        ], collapsed: $collapsed) { file, match in
            open(file.id, line: match.line)
        }
    }
}

// .lumenShortcutsSheet
// For: A searchable list of your app's keyboard shortcuts that people open from the Help menu.
// Instead: `LumenShortcutsSheet` when you present the list yourself.
struct LumenShortcutsSheetModifierExample: View {
    var body: some View {
        // Also add `LumenShortcutsCommands()` to the scene: it opens this sheet (⌘/).
        LibraryContent()
            .lumenShortcutsSheet(groups: [
                LumenShortcutGroup(id: "file", title: "File", shortcuts: [
                    LumenShortcut(id: "note.new", title: "New Note", shortcut: .init("n")),
                ]),
            ])
    }
}

// LumenShortcutsCommands
// Part of: .lumenShortcutsSheet
// For: Adding Help › Keyboard Shortcuts to the menu bar, which opens the focused window's list.
struct LumenShortcutsCommandsExample: Commands {
    var body: some Commands {
        LumenShortcutsCommands()
    }
}

// LumenKeycap
// For: Showing a key combination in your own panel or help text; native menus draw their own.
// Shown: Components, Settings, Settings Window
struct LumenKeycapExample: View {
    var body: some View {
        HStack {
            Text("Search the library")
            LumenKeycap(KeyboardShortcut("f", modifiers: [.command, .shift]))
        }
    }
}

// LumenHighlightedText
// For: Marking the matching part of each name in a list that you filter yourself.
// Instead: `LumenSearchResults` for matching lines grouped by file.
// Shown: Search & Navigation
struct LumenHighlightedTextExample: View {
    @State private var query = "sun"

    var body: some View {
        VStack(alignment: .leading) {
            TextField("Filter", text: $query)
            LumenHighlightedText("Sunset over the harbor", matching: query)
        }
    }
}

// .lumenGoToLine
// For: Jumping to a line, or a line and column, that the person types into a floating field.
// Instead: `.lumenInputPalette` for any other single value.
struct LumenGoToLineExample: View {
    @State private var showsGoToLine = false

    var body: some View {
        LibraryContent()
            .toolbar { Button("Go to Line…") { showsGoToLine = true } }
            .lumenGoToLine(isPresented: $showsGoToLine) { line, column in
                jump(to: line, column: column)
            }
    }
}

// .lumenInputPalette
// For: Asking for one value, such as a page number or a name, in a floating field instead of a sheet.
// Instead: `.lumenGoToLine` for line numbers; `LumenSheet` when there is more than one value.
struct LumenInputPaletteModifierExample: View {
    @State private var asksForPage = false

    var body: some View {
        LibraryContent()
            .toolbar { Button("Go to Page…") { asksForPage = true } }
            .lumenInputPalette(isPresented: $asksForPage, placeholder: "Page number",
                               systemImage: "number", isValid: { Int($0) != nil }) { text in
                showPage(Int(text) ?? 1)
            }
    }
}

// LumenShortcutsSheet
// For: The searchable shortcut list in a sheet or utility window that you open yourself.
// Instead: `.lumenShortcutsSheet` to open it from the Help menu.
struct LumenShortcutsSheetExample: View {
    var body: some View {
        LumenShortcutsSheet(groups: [
            LumenShortcutGroup(id: "playback", title: "Playback", shortcuts: [
                LumenShortcut(id: "play", title: "Play or Pause", shortcut: .init(.space)),
            ]),
        ])
    }
}

// .lumenShortcutsPreferredSize
// Part of: LumenShortcutsSheet
// For: Opening the shortcut list at your own width and height; long lists scroll.
struct LumenShortcutsPreferredSizeExample: View {
    var body: some View {
        LumenShortcutsSheet(groups: LumenShortcutsCommands.shortcutGroups)
            .lumenShortcutsPreferredSize(CGSize(width: 480, height: 400))
    }
}

// LumenCommandPalette
// For: The command palette placed inside a window or panel of your own, not floating over one.
// Instead: `.lumenCommandPalette` for the usual palette over a window.
struct LumenCommandPaletteExample: View {
    var body: some View {
        LumenCommandPalette([
            LumenCommand(id: "order.new", "New Order", category: "Orders",
                         systemImage: "plus") { newOrder() },
        ], onDismiss: { closePanel() })
    }
}

// .lumenCommandPaletteSize
// Part of: .lumenCommandPalette
// For: A wider or taller palette, for long command names or many results.
struct LumenCommandPaletteSizeExample: View {
    @State private var showsPalette = false

    var body: some View {
        LibraryContent()
            .lumenCommandPalette(isPresented: $showsPalette, commands: [
                LumenCommand(id: "note.new", "New Note", category: "File",
                             systemImage: "square.and.pencil") { newNote() },
            ])
            .lumenCommandPaletteSize(width: 700, maximumListHeight: 460)
    }
}

// LumenInputPalette
// For: A large field that asks for one value, placed inside a window or panel of your own.
// Instead: `.lumenInputPalette` to float it over a window.
// Shown: Search & Navigation
struct LumenInputPaletteExample: View {
    var body: some View {
        LumenInputPalette("Playlist name", systemImage: "music.note.list",
                          help: "Press Return to create it.",
                          onSubmit: { createPlaylist($0) })
    }
}

// .lumenInputPaletteSize
// Part of: .lumenInputPalette
// For: A wider or taller input palette, for long values or help text.
struct LumenInputPaletteSizeExample: View {
    var body: some View {
        LumenInputPalette("Web address", systemImage: "link", onSubmit: { openAddress($0) })
            .lumenInputPaletteSize(width: 640, maximumContentHeight: nil)
    }
}

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func newNote() {}
private func exportNote() {}
private func newOrder() {}
private func closePanel() {}
private func find(_ query: LumenFindQuery) {}
private func replaceAll(_ query: LumenFindQuery) {}
private func open(_ file: String, line: Int) {}
private func jump(to line: Int, column: Int?) {}
private func showPage(_ page: Int) {}
private func createPlaylist(_ name: String) {}
private func openAddress(_ address: String) {}
