import LumenTokens
import LumenUI
import SwiftUI

// Tabs
// Ask what a tab switches. Open files are document tabs, views of one thing are a mode
// switcher, parts of a panel are panel tabs and pages of one box are a tabbed box. The content tab
// bar is the strip that holds tabs at the top of a pane.
// See also: LumenSplitEditor, LumenSegmentedControl, LumenSidebarSwitcher, .lumenSettingsTab

// LumenDocumentTabBar
// For: Several open files or pages that people switch between and close.
// Instead: `LumenSplitEditor` for side-by-side panes that each have tabs.
// Shown: Workspace Window
struct LumenDocumentTabBarExample: View {
    @State private var selection: String? = "doc-1"
    @State private var tabs = [
        LumenDocumentTab(id: "doc-1", title: "Itinerary.md", systemImage: "doc.text"),
        LumenDocumentTab(id: "doc-2", title: "Budget.csv", systemImage: "tablecells",
                         isEdited: true),
    ]

    var body: some View {
        LumenDocumentTabBar(tabs, selection: $selection) { tab in
            tabs.removeAll { $0.id == tab.id }
            if selection == tab.id { selection = tabs.first?.id }
        }
    }
}

// LumenModeSwitcher
// For: A few ways of viewing the same content, such as list, grid and map.
// Instead: `LumenSegmentedControl` for a choice in a form; `LumenPanelTabs` to switch panel content.
// Shown: Debugger, Editor, Sheets & Settings, Split Workspace Window, Binary Inspector Window
struct LumenModeSwitcherExample: View {
    @State private var mode = "List"

    var body: some View {
        LumenModeSwitcher(selection: $mode, options: ["List", "Grid", "Map"], style: .pill,
                          title: { $0 })
    }
}

// .lumenModeSwitcherPlacement
// Part of: LumenModeSwitcher
// For: A switcher that takes toolbar colors while it sits in a pane, or pane colors in a top bar.
struct LumenModeSwitcherPlacementExample: View {
    @State private var mode = "Edit"

    var body: some View {
        LumenModeSwitcher(selection: $mode, options: ["Edit", "Preview"], title: { $0 })
            .lumenModeSwitcherPlacement(.content)
    }
}

// LumenContentTabBar
// For: The strip at the top of a pane that holds its view switcher or document tabs.
// Instead: `LumenDocumentTabBar` alone when the pane has only file tabs and no extra buttons.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenContentTabBarExample: View {
    @State private var mode = "Write"

    var body: some View {
        LumenContentTabBar {
            LumenModeSwitcher(selection: $mode, options: ["Write", "Preview"],
                              style: .underline, title: { $0 })
        } trailing: {
            Button("Share") { shareNote() }
        }
    }
}

// LumenPanelTabs
// For: Switching what a side or bottom panel shows, with an icon on each tab.
// Instead: `LumenDocumentTabBar` for things people close; `LumenSidebarSwitcher` in a sidebar.
// Shown: Workspace Window
struct LumenPanelTabsExample: View {
    @State private var selection = "info"

    var body: some View {
        LumenPanelTabs(selection: $selection, tabs: [
            LumenPanelTab(id: "info", title: "Details", systemImage: "info.circle"),
            LumenPanelTab(id: "history", title: "History", systemImage: "clock"),
        ])
    }
}

// LumenTabbedBox
// For: Splitting one group of settings or details into a few named pages inside a box or sheet.
// Instead: `.lumenSettingsTab` for the top-level tabs of a Settings window.
// Shown: Forms & Controls
struct LumenTabbedBoxExample: View {
    @State private var selection = "Display"

    var body: some View {
        LumenTabbedBox(selection: $selection, tabs: ["Display", "Editing"], title: { $0 }) { tab in
            if tab == "Display" {
                Text("Choose how notes look.")
            } else {
                Text("Choose how typing behaves.")
            }
        }
    }
}

// LumenTabOverview
// For: A grid of thumbnails of every open tab, so people can pick one by how it looks.
// Instead: `LumenDocumentTabBar` for everyday switching.
// Shown: Browse
struct LumenTabOverviewExample: View {
    @State private var selection = "tab-1"

    var body: some View {
        LumenTabOverview([
            LumenOverviewTab(id: "tab-1", title: "Harbor.jpg", systemImage: "photo") {
                Color.blue
            },
            LumenOverviewTab(id: "tab-2", title: "Forest.jpg", systemImage: "photo") {
                Color.green
            },
        ], selection: selection) { selection = $0 }
    }
}

private func shareNote() {}
