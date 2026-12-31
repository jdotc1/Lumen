import LumenTokens
import LumenUI
import SwiftUI

// Splits and Panels
// Ask what is being divided: two views that share space, document panes with tabs, lists stacked in
// a sidebar, or a panel that hides under the content. The rest size columns and serve those panels.
// See also: LumenWorkspaceWindow, LumenMasterDetail, LumenPanelTabs, LumenPanelToggles

// .lumenBottomPanel
// For: A console or log under the main view that can be hidden and resized by dragging.
// Instead: `LumenProportionalSplit` when both parts always show and keep their shares.
// Shown: Workspace Window, Split Workspace Window, Binary Inspector Window
struct LumenBottomPanelExample: View {
    @State private var showsLog = true

    var body: some View {
        EditorArea()
            .toolbar { LumenPanelToggle(edge: .bottom, isOn: $showsLog) }
            .lumenBottomPanel(isPresented: $showsLog) { LogView() }
    }
}

// .lumenSidebarColumn
// For: The sidebar column of a split view that you lay out yourself, with the sidebar background.
// Instead: `.lumenColumn` for any other column.
// Shown: Split Workspace Window
struct LumenSidebarColumnExample: View {
    var body: some View {
        HSplitView {
            FolderList()
                .lumenSidebarColumn()
            EditorArea()
        }
    }
}

// .lumenColumn
// For: Giving a column of an `HSplitView` a minimum width, so the window can't squeeze it away.
// Instead: `.lumenSidebarColumn` for the sidebar.
// Shown: Split Workspace Window
struct LumenColumnExample: View {
    var body: some View {
        HSplitView {
            FileList()
                .lumenColumn(min: 200, ideal: 260, max: 360)
            EditorArea()
                .lumenColumn(min: 320)
        }
    }
}

// LumenProportionalSplit
// For: Two views with a draggable divider that keep their share of the space as the window resizes.
// Instead: `.lumenBottomPanel` for a part that hides; `.lumenColumn` for set column widths.
// Shown: Components
struct LumenProportionalSplitExample: View {
    @AppStorage("previewRatio") private var ratio = 0.6

    var body: some View {
        LumenProportionalSplit(ratio: $ratio, minimumFirst: 160, minimumSecond: 100) {
            EditorArea()
        } second: {
            PreviewArea()
        }
    }
}

// LumenSplitEditor
// For: Working on several documents side by side, each pane with its own tabs.
// Instead: `LumenDocumentTabBar` for one set of tabs without splits.
// Shown: Workspace
struct LumenSplitEditorExample: View {
    @State private var layout = LumenEditorLayout(panes: [
        LumenEditorPane(tabs: [
            LumenDocumentTab(id: "note-1", title: "Ideas", systemImage: "doc.text"),
        ]),
    ])

    var body: some View {
        LumenSplitEditor(layout: $layout) { pane in
            Text(pane.tabs.first { $0.id == pane.selection }?.title ?? "Nothing open")
        }
    }
}

// LumenStackedSidebar
// For: Two or more lists that share one sidebar, each with a header that collapses it.
// Instead: `LumenSidebarSwitcher` to show one at a time; `LumenSidebarSection` for plain groups.
// Shown: Workspace
struct LumenStackedSidebarExample: View {
    @State private var collapsed: Set<String> = []

    var body: some View {
        LumenStackedSidebar([
            LumenStackedPane(id: "lists", title: "Playlists", systemImage: "music.note.list") {
                PlaylistList()
            },
            LumenStackedPane(id: "queue", title: "Up Next", systemImage: "forward.fill",
                             count: 0, emptyMessage: "Nothing queued") {
                QueueList()
            },
        ], collapsed: $collapsed)
    }
}

// LumenPanelBar
// For: The header of a panel, with its name, its current state and the actions that apply to it.
// Instead: `LumenPanelTabs` to switch views in a panel; `LumenStatusStrip` above a code pane.
// Shown: Binary Inspector Window, Split Workspace Window
struct LumenPanelBarExample: View {
    var body: some View {
        LumenPanelBar("Import", systemImage: "square.and.arrow.down", status: "3 files waiting",
                      secondary: [LumenBarAction("Clear") { clearQueue() }],
                      primary: LumenBarAction("Start") { startImport() })
    }
}

// LumenPanelDeckControls
// For: Choosing which of several bottom panels to show, from a status bar that stays visible.
// Instead: `LumenPanelTabs` for tabs inside the panel; `LumenPanelToggles` when there is only one.
// Shown: States & Rows
struct LumenPanelDeckControlsExample: View {
    private let decks = [
        LumenPanelDeck(id: "log", title: "Activity", systemImage: "text.alignleft"),
        LumenPanelDeck(id: "errors", title: "Problems", systemImage: "exclamationmark.triangle"),
    ]
    @State private var selection = "log"
    @State private var isPresented = false

    var body: some View {
        LumenPanelDeckControls(decks: decks, selection: $selection, isPresented: $isPresented)
    }
}

// .lumenPanelCommands
// For: Letting the View menu show and hide the panels of a window that you lay out yourself.
// Instead: `LumenWorkspaceWindow` or another window type, which does this for its own panels.
// Shown: Workspace Window, Split Workspace Window
struct LumenPanelCommandsExample: View {
    @State private var showsSidebar = true
    @State private var showsInspector = false

    var body: some View {
        // The app's scene also needs .commands { LumenViewCommands() }.
        EditorArea()
            .lumenPanelCommands(leading: $showsSidebar, trailing: $showsInspector)
            .lumenMenuOwnsShortcuts()
    }
}

// .lumenPaneCommands
// For: Putting each pane of your sidebar in the View menu, with Command-1, Command-2 and so on.
// Instead: `.lumenPanelCommands` to show or hide whole regions.
// Shown: Workspace Window
struct LumenPaneCommandsExample: View {
    private let panes = [
        LumenSidebarItem(id: "files", title: "Folders", systemImage: "folder"),
        LumenSidebarItem(id: "find", title: "Search", systemImage: "magnifyingglass"),
    ]
    @State private var pane = "files"

    var body: some View {
        // The app's scene also needs .commands { LumenViewCommands() }.
        EditorArea()
            .lumenPaneCommands(panes, selection: $pane)
    }
}

// .lumenColumnContent
// For: Having Lumen's layout checks report content that is wider than a column you built.
// Instead: `.lumenColumn` when you need to set the column's width.
// Shown: Binary Inspector Window, Library Window
struct LumenColumnContentExample: View {
    var body: some View {
        FileList()
            .lumenColumnContent("File list")
            .frame(minWidth: 220, maxWidth: 360)
    }
}

private struct EditorArea: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct PreviewArea: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct LogView: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct FolderList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct FileList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct PlaylistList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct QueueList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private func clearQueue() {}
private func startImport() {}
