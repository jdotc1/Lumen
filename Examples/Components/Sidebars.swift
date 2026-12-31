import LumenTokens
import LumenUI
import SwiftUI

// Sidebars
// Start with what the sidebar holds: fixed places to go to are a source list, your own content goes
// in titled sections (a count section when the number matters), and several panes need a switcher.
// To narrow rows, use the filter field for typed text and the chips for a few fixed choices.
// See also: LumenStackedSidebar, .lumenSidebarColumn, LumenListRow, LumenSectionHeader

// LumenSourceList
// For: A sidebar of places to go to, one of them selected, that also works with the arrow keys.
// Instead: `LumenSidebarSection` for your own rows; `LumenTable` for records with several columns.
// Shown: Utility Window, Library Window, Split Workspace Window
struct LumenSourceListExample: View {
    @State private var selection: String? = "all"

    var body: some View {
        LumenSourceList(sections: [
            LumenSourceListSection("Library", items: [
                LumenSourceListItem(id: "all", title: "All Notes", systemImage: "note.text", count: 24),
                LumenSourceListItem(id: "pinned", title: "Pinned", systemImage: "pin", count: 3),
                LumenSourceListItem(id: "trash", title: "Trash", systemImage: "trash")
            ])
        ], selection: $selection)
    }
}

// .lumenSidebarBackground
// For: A sidebar or list that should have the theme's solid color instead of the system's gray glass.
// Instead: `.lumenSidebarColumn` when the sidebar is a split view column that also needs its widths.
// Shown: Search & Navigation, Components, Workspace Window, Editor, Workspace, Data & Git
struct LumenSidebarBackgroundExample: View {
    var body: some View {
        List {
            Text("Inbox")
            Text("Archive")
        }
        .lumenSidebarBackground()
    }
}

// .lumenSidebarToggle
// For: The show and hide sidebar button of a `NavigationSplitView`, drawn like other Lumen buttons.
struct LumenSidebarToggleExample: View {
    @State private var visibility = NavigationSplitViewVisibility.all

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            LibrarySidebar()
                .lumenSidebarToggle(columnVisibility: $visibility)
        } detail: {
            LibraryContent()
        }
    }
}

// LumenSidebarSection
// For: A titled block of your own sidebar rows or other content, with optional buttons by the title.
// Instead: `LumenSidebarCountSection` to show how many there are; `LumenSectionHeader` for a title only.
// Shown: Workspace Window
struct LumenSidebarSectionExample: View {
    var body: some View {
        LumenSidebarSection("Playlists", actions: [
            LumenSidebarAction("New Playlist", systemImage: "plus") { addPlaylist() }
        ]) {
            LumenListRow("Morning", systemImage: "music.note.list")
            LumenListRow("Focus", systemImage: "music.note.list")
        }
    }
}

// LumenSidebarActions
// Part of: LumenSidebarSection
// For: The small buttons beside a section title; you get them by passing `actions:` to the section.
// Shown: Workspace Window

// LumenSidebarCountSection
// For: A sidebar group whose size matters, with one line saying what will appear while it is empty.
// Instead: `LumenSidebarSection` when a count means nothing or the title needs buttons.
// Shown: Components, Binary Inspector Window
struct LumenSidebarCountSectionExample: View {
    let bookmarks = ["Chapter 1", "Appendix"]

    var body: some View {
        LumenSidebarCountSection("Bookmarks", systemImage: "bookmark.fill", hue: .hueYellow,
                                 count: bookmarks.count,
                                 emptyMessage: "Pages you bookmark appear here.") {
            ForEach(bookmarks, id: \.self) { LumenListRow($0, systemImage: "bookmark") }
        }
    }
}

// LumenSidebarHeader
// For: Naming, at the top of a sidebar, the project or library that everything below belongs to.
// Instead: `LumenToolbarIdentity` for a name in the toolbar; `LumenInspectorHeader` for a selection.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenSidebarHeaderExample: View {
    var body: some View {
        LumenSidebarHeader("Holiday Photos", subtitle: "248 items",
                           systemImage: "photo.stack.fill", hue: .huePink)
    }
}

// LumenFilterField
// For: Narrowing the rows already on screen by what the person types.
// Instead: `LumenFilterChips` for a few fixed choices; `LumenSearchResults` for search hits.
// Shown: Library Window, Workspace Window
struct LumenFilterFieldExample: View {
    @State private var query = ""
    let files = ["Budget.csv", "Itinerary.md", "Packing list.txt"]

    var body: some View {
        VStack(alignment: .leading) {
            LumenFilterField(text: $query, prompt: "Filter files")
            ForEach(files.filter { query.isEmpty || $0.localizedStandardContains(query) },
                    id: \.self) {
                LumenListRow($0, systemImage: "doc")
            }
        }
    }
}

// LumenFilterChips
// For: Narrowing a list by one of a few fixed choices that stay in view, such as All or Favorites.
// Instead: `LumenFilterField` for typed text; `LumenSegmentedControl` to choose a setting or a view.
// Shown: Search & Navigation, Library Window
struct LumenFilterChipsExample: View {
    @State private var filter = "All"

    var body: some View {
        LumenFilterChips(selection: $filter, options: ["All", "Favorites", "Recent"],
                         title: { $0 })
    }
}

// LumenSidebarSwitcher
// For: A row of icons that changes which pane the sidebar shows, such as files, search or outline.
// Instead: `LumenStackedSidebar` to see several at once; `LumenSourceList` to choose what the main area shows.
// Shown: Workspace Window, States & Rows, Binary Inspector Window
struct LumenSidebarSwitcherExample: View {
    @State private var pane = "files"
    @AppStorage("sidebar.panes") private var arrangement = ""

    var body: some View {
        LumenSidebarSwitcher(selection: $pane, items: [
            LumenSidebarItem(id: "files", title: "Files", systemImage: "folder"),
            LumenSidebarItem(id: "search", title: "Search", systemImage: "magnifyingglass"),
            LumenSidebarItem(id: "outline", title: "Outline", systemImage: "list.bullet.indent")
        ], arrangement: $arrangement)
    }
}

// LumenSidebarPaneGrid
// For: Letting people choose, from all your sidebar panes, which ones the switcher offers.
// Instead: `LumenSidebarSwitcher` to move between the panes already chosen.
// Shown: Workspace
struct LumenSidebarPaneGridExample: View {
    @AppStorage("sidebar.panes") private var arrangement = ""

    var body: some View {
        LumenSidebarPaneGrid([
            LumenSidebarItem(id: "files", title: "Files", systemImage: "folder"),
            LumenSidebarItem(id: "search", title: "Search", systemImage: "magnifyingglass"),
            LumenSidebarItem(id: "tags", title: "Tags", systemImage: "tag")
        ], arrangement: $arrangement)
    }
}

// .lumenSidebarRowInset
// Part of: LumenListRow
// For: A sidebar row whose highlight stays in from the edges while clicks count across the column.
// Shown: Binary Inspector Window
struct LumenSidebarRowInsetExample: View {
    @State private var isSelected = false

    var body: some View {
        LumenListRow("Drafts", systemImage: "folder", isSelected: isSelected, context: .sidebar)
            .lumenSidebarRowInset(12)
            .onTapGesture { isSelected = true }
    }
}

private struct LibrarySidebar: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func addPlaylist() {}
