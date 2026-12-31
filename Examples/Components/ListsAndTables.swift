import LumenTokens
import LumenUI
import SwiftUI

// Lists and Tables
// Records with columns go in a table, items people open go in a collection (grid or sortable list),
// and other lists are built from list rows. For special jobs there are a checklist tree, a process
// list and a master-detail pane. Above content, choose a page, detail or section header.
// See also: LumenSourceList, LumenSettingsCard, LumenListEditor, LumenVariableTree

// LumenListRow
// For: A line with an icon, a name and optionally a detail or count, in a list you lay out yourself.
// Instead: `LumenSourceList` for a selectable sidebar; `LumenTable` when rows have columns.
// Shown: States & Rows, Conformance, Binary Inspector Window
struct LumenListRowExample: View {
    @State private var selection = "Harbor.jpg"
    let files = ["Harbor.jpg", "Garden.jpg"]

    var body: some View {
        ForEach(files, id: \.self) { file in
            LumenListRow(file, detail: "JPEG image", systemImage: "photo",
                         isSelected: selection == file)
                .onTapGesture { selection = file }
        }
    }
}

// LumenTable
// For: Records compared column by column, with one or several selected, such as tracks or files.
// Instead: `LumenListRow` for one value per line; `LumenCollection` for items people open.
// Shown: Utility Window, Forms & Controls
struct LumenTableExample: View {
    struct Track: Identifiable {
        let id: Int
        let title: String
        let length: String
    }

    @State private var selection: Set<Track.ID> = []
    @State private var playing: Set<Track.ID> = []
    let tracks = [Track(id: 1, title: "Morning", length: "3:12"),
                  Track(id: 2, title: "Harbor", length: "4:05")]

    var body: some View {
        LumenTable(tracks, selection: $selection, columns: [
            .text("Title") { $0.title },
            .text("Length", width: 80, alignment: .trailing) { $0.length }
        ])
        .onOpen { playing = $0 }
        .rowMenu { tracks in
            Button("Play") { playing = tracks }
        }
    }
}

// LumenOutline
// For: Groups inside groups, such as folders, chapters or steps, in columns or as rows alone.
// Instead: `LumenSourceList` for a sidebar with one level; `LumenTable` for records without groups.
// Shown: Outline
struct LumenOutlineExample: View {
    struct Chapter: Identifiable {
        let id: String
        var parts: [Chapter]?
    }

    @State private var expanded: Set<String> = ["Garden"]
    @State private var selection: Set<String> = []
    let book = [Chapter(id: "Garden", parts: [Chapter(id: "Soil"), Chapter(id: "Seeds")]),
                Chapter(id: "Index")]

    var body: some View {
        LumenOutline(book, children: \.parts, expanded: $expanded, selection: $selection) {
            LumenListRow($0.id, systemImage: "doc.text")
        }
        .rowMenu { chapters in
            Button("Print") { print(chapters) }
        }
    }
}

// LumenTableText
// Part of: LumenTable
// For: Text in a cell you build yourself, cut short and given a help tag like the text columns.
// Instead: `LumenTableColumn.text` for a column that holds only text.
// Shown: Utility Window, Forms & Controls
struct LumenTableTextExample: View {
    struct File: Identifiable {
        let id: Int
        let name: String
    }

    @State private var selection: File.ID?

    var body: some View {
        LumenTable([File(id: 1, name: "Itinerary.md")], selection: $selection, columns: [
            LumenTableColumn("Name") { file in
                HStack {
                    Image(systemName: "doc")
                    LumenTableText(file.name, truncationMode: .middle)
                }
            }
        ])
    }
}

// LumenSectionHeader
// For: A small title over a group of content, with room for a button or badge at its end.
// Instead: `LumenSidebarSection` in a sidebar; `LumenInspectorSection` in an inspector.
// Shown: Components, Forms & Controls, Data & Git, Browse, States & Rows
struct LumenSectionHeaderExample: View {
    var body: some View {
        LumenSectionHeader(title: "Recent Orders") {
            Button("Show All") { openFile() }
        }
    }
}

// LumenPageHeader
// For: Titling a page or main pane, with a line of explanation and the page's own buttons.
// Instead: `LumenDetailHeader` for one item's page; `LumenPanelBar` for the top of a panel.
struct LumenPageHeaderExample: View {
    var body: some View {
        LumenPageHeader("Orders", subtitle: "Everything placed this month.",
                        systemImage: "shippingbox") {
            Button("Export…") { openFile() }
        }
    }
}

// LumenCollection
// For: Items people browse and double-click to open, as a grid of icons or a sortable list.
// Instead: `LumenTable` for columns you define; `LumenCarousel` for one row of featured cards.
// Shown: Browse, Library Window
struct LumenCollectionExample: View {
    @State private var selection: String?
    @State private var sort = LumenCollectionSort.title
    let albums = [
        LumenCollectionItem(id: "a1", title: "Holiday", detail: "48 photos", systemImage: "photo"),
        LumenCollectionItem(id: "a2", title: "Garden", detail: "12 photos", systemImage: "photo")
    ]

    var body: some View {
        LumenCollection(albums, mode: .grid, selection: $selection, sort: $sort) { _ in
            openFile()
        }
    }
}

// LumenCollectionControls
// Part of: LumenCollection
// For: Buttons and a slider that let people switch between grid and list and resize the icons.
// Shown: Browse
struct LumenCollectionControlsExample: View {
    @State private var mode = LumenCollectionMode.grid
    @State private var size = 120.0
    @State private var selection: String?
    @State private var sort = LumenCollectionSort.title

    var body: some View {
        VStack {
            LumenCollectionControls(mode: $mode, size: $size)
            LumenCollection([LumenCollectionItem(id: "a1", title: "Holiday")], mode: mode,
                            size: size, selection: $selection, sort: $sort) { _ in openFile() }
        }
    }
}

// LumenStatusRow
// For: A line such as "Location: ~/Music" that states a fact, with an optional button to act on it.
// Instead: `LumenPropertyRow` in an inspector; `LumenSettingsStatusRow` in Settings.
// Shown: Forms & Controls
struct LumenStatusRowExample: View {
    var body: some View {
        LumenStatusRow("Library", value: "~/Music/Library", monospaced: true,
                       action: LumenBarAction("Show in Finder") { openFile() })
    }
}

// LumenMasterDetail
// For: A settings pane where picking an entry in a short grouped list shows its options beside it.
// Instead: `LumenSourceList` in a split view for a window's own sidebar.
// Shown: Forms & Controls
struct LumenMasterDetailExample: View {
    @State private var selection: String? = "import"

    var body: some View {
        LumenMasterDetail([
            LumenMasterSection("Events", items: [
                LumenMasterItem(id: "import", title: "After import", isConfigured: true),
                LumenMasterItem(id: "export", title: "After export")
            ])
        ], selection: $selection) { item in
            Text("Options for \(item.title)")
        }
        .frame(height: 240)
    }
}

// LumenChecklistTree
// For: Choosing which files in nested folders to include, where ticking a folder ticks all inside.
// Instead: `LumenCheckboxGrid` for a flat set of options.
// Shown: Data & Git
struct LumenChecklistTreeExample: View {
    @State private var checked: Set<String> = ["trip/plan"]
    @State private var selection: String?

    var body: some View {
        LumenChecklistTree([
            LumenChecklistNode(id: "trip", title: "Trip", systemImage: "folder"),
            LumenChecklistNode(id: "trip/plan", title: "Itinerary.md", depth: 1),
            LumenChecklistNode(id: "trip/bags", title: "Packing list.md", depth: 1)
        ], checked: $checked, selection: $selection)
    }
}

// LumenOutlineControls
// For: Buttons above your own outline to switch tree or flat list, set the open depth and sort.
// Instead: `LumenCollectionControls` to switch a collection between grid and list.
// Shown: Data & Git
struct LumenOutlineControlsExample: View {
    @State private var mode = LumenOutlineMode.tree
    @State private var depth = 2
    @State private var sortsAlphabetically = false

    var body: some View {
        LumenOutlineControls(mode: $mode, depth: $depth,
                             sortsAlphabetically: $sortsAlphabetically)
    }
}

// LumenDetailHeader
// For: Introducing one item on its own page, such as an add-on, with its facts and a main action.
// Instead: `LumenPageHeader` for a plain page title; `LumenInspectorHeader` in an inspector.
// Shown: Browse, Library Window
struct LumenDetailHeaderExample: View {
    var body: some View {
        LumenDetailHeader("Sepia Filters", summary: "Warm tones for your photos.",
                          systemImage: "camera.filters", categories: ["Photo"],
                          meta: ["Version 2.1"],
                          primary: LumenBarAction("Install") { openFile() })
    }
}

// LumenCarousel
// For: Showing a few featured cards in one row that scrolls sideways, as a store front does.
// Instead: `LumenCollection` when people need to see, sort or select all the items.
// Shown: Browse
struct LumenCarouselExample: View {
    let themes = ["Dawn", "Dusk", "Forest"]

    var body: some View {
        LumenCarousel("New Themes", ids: themes) { name in
            LumenItemCard(name, summary: "A color theme.", systemImage: "paintpalette",
                          state: .installed)
                .frame(width: 260)
        }
    }
}

// LumenItemCard
// For: Offering things people can install, such as themes or add-ons, as cards to browse.
// Instead: `LumenManagedToolRow` for a helper tool in settings; `LumenCollection` for own files.
// Shown: Browse
struct LumenItemCardExample: View {
    @State private var state = LumenItemState.available

    var body: some View {
        LumenItemCard("Sepia Filters", summary: "Warm tones for your photos.",
                      systemImage: "camera.filters", state: state,
                      onInstall: { state = .installed })
    }
}

// LumenProcessList
// For: Picking a running process, for example one for a debugging tool to attach to.
// Instead: `LumenTable` for other records with several facts each.
// Shown: Sheets & Settings
struct LumenProcessListExample: View {
    @State private var selection: Int32?

    var body: some View {
        LumenProcessList([
            LumenProcess(pid: 412, name: "PhotoImporter", path: "/usr/local/bin/importer"),
            LumenProcess(pid: 97, name: "indexer", user: "root", isPrivileged: true)
        ], selection: $selection) { _ in openFile() }
    }
}

// .lumenRowBackground
// For: A row with your own layout that should look selected, hovered or focused as list rows do.
// Instead: `LumenListRow` when an icon, name, detail and trailing item are enough.
struct LumenRowBackgroundExample: View {
    @State private var isSelected = true
    @State private var isHovered = false
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        HStack {
            Text("Harbor")
            Spacer()
            Text("4:05")
        }
        .padding(6)
        .lumenRowBackground(.resolve(isSelected: isSelected, isHovered: isHovered,
                                     isActiveWindow: appearsActive))
        .onHover { isHovered = $0 }
        .onTapGesture { isSelected.toggle() }
    }
}

private func openFile() {}
