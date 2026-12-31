import LumenTokens
import LumenUI
import SwiftUI

// Inspectors
// `.lumenInspector` adds the column: put a header or summary card first, then collapsible sections.
// In a section, a property row shows a value, a metadata row a very long one, and an inspector row
// holds a control. Use the inspector pane only when the column is part of your own `HSplitView`.
// See also: LumenUtilityWindow, LumenDocumentWindow, .lumenPanelCommands, LumenStatusRow

// .lumenInspector
// For: A column on the trailing side of a view, for details of the selection, that can be hidden.
// Instead: `LumenInspectorPane` in an `HSplitView`; `LumenUtilityWindow`, which has its own column.
struct LumenInspectorModifierExample: View {
    @State private var showsInspector = true

    var body: some View {
        LibraryContent()
            .lumenInspector(isPresented: $showsInspector) {
                LumenInspectorHeader("Harbor.jpg", subtitle: "JPEG image", systemImage: "photo")
                LumenInspectorSection("Information") {
                    LumenPropertyRow(label: "Size", value: "2.4 MB", monospaced: false)
                }
            }
            .toolbar { LumenInspectorToggle(isPresented: $showsInspector) }
    }
}

// LumenInspectorHeader
// For: Saying at the top of an inspector which item it is describing, by name and kind.
// Instead: `LumenInspectorSummary` when there is an identifier to copy, a link or counts to show.
// Shown: Utility Window, Document Window, Split Workspace Window
struct LumenInspectorHeaderExample: View {
    var body: some View {
        LumenInspectorHeader("Meeting notes", subtitle: "Text document",
                             systemImage: "doc.text", hue: .hueBlue)
    }
}

// LumenInspectorSection
// For: A group of related details or controls in an inspector that the person can collapse.
// Instead: `LumenSettingsCard` for app settings; `LumenSidebarSection` in a sidebar.
// Shown: Utility Window, Document Window, Library Window, Split Workspace Window, Binary Inspector Window
struct LumenInspectorSectionExample: View {
    @SceneStorage("inspector.camera") private var isExpanded = true

    var body: some View {
        LumenInspectorSection("Camera", systemImage: "camera.fill", hue: .hueOrange,
                              isExpanded: $isExpanded) {
            LumenPropertyRow(label: "Aperture", value: "f/2.8", monospaced: false)
            LumenPropertyRow(label: "Exposure", value: "1/250 s", monospaced: false)
        }
    }
}

// LumenPropertyRow
// For: One labeled value to read in an inspector or popover, with a Copy button on hover.
// Instead: `LumenMetadataRow` for hashes and long paths; `LumenInspectorRow` to change a value.
// Shown: Popovers, Components, Binary Inspector Window
struct LumenPropertyRowExample: View {
    var body: some View {
        LumenPropertyRow(label: "Order", value: "A-10482")
        LumenPropertyRow(label: "Status", value: "Shipped", monospaced: false)
    }
}

// LumenInspectorRow
// For: A labeled control, such as a picker or a switch, that changes the selected item.
// Instead: `LumenPropertyRow` to only show a value; `LumenSettingsRow` in Settings.
// Shown: Utility Window, Document Window, Library Window
struct LumenInspectorRowExample: View {
    @State private var rating = 3

    var body: some View {
        LumenInspectorRow("Rating") {
            Picker("Rating", selection: $rating) {
                ForEach(1...5, id: \.self) { Text("\($0)") }
            }
        }
    }
}

// LumenMetadataRow
// For: A long value that must be shown whole and copied exactly, such as a checksum or file path.
// Instead: `LumenPropertyRow` for short values and words.
// Shown: Components
struct LumenMetadataRowExample: View {
    var body: some View {
        LumenMetadataRow(label: "Path",
                         value: "/Volumes/Archive/Photos/2025/Harbor/IMG_0042-edited-final.jpg")
    }
}

// .lumenInspectorEmptyState
// For: One centered message in place of the whole inspector while nothing is selected.
// Instead: `LumenEmptyState` for an empty main area or list.
// Shown: Binary Inspector Window
struct LumenInspectorEmptyStateExample: View {
    @State private var selection: String?

    var body: some View {
        LumenInspector {
            LumenInspectorHeader(selection ?? "", systemImage: "photo")
        }
        .lumenInspectorEmptyState(selection == nil, message: "Select a photo to see its details.")
    }
}

// LumenInspectorSummary
// For: The top of an inspector when the selection has an identifier to copy, a link or counts.
// Instead: `LumenInspectorHeader` when a name and kind are enough.
// Shown: Editor, Binary Inspector Window
struct LumenInspectorSummaryExample: View {
    var body: some View {
        LumenInspectorSummary(kind: "Order", title: "A-10482", link: "Spring sale",
                              detail: "Placed yesterday",
                              stats: [LumenStat("items", count: 3), LumenStat("parcels", count: 1)],
                              onOpenLink: { openFile() })
    }
}

// LumenStatsCard
// For: A few related counts side by side, such as how many photos, videos and albums there are.
// Instead: `LumenStatCell` for one count in your own layout; `LumenBarChart` to compare many.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenStatsCardExample: View {
    var body: some View {
        LumenStatsCard([
            LumenStat("Photos", count: 248),
            LumenStat("Videos", count: 12),
            LumenStat("Albums", count: 5)
        ])
    }
}

// LumenStatCell
// For: One large number with a small label under it, placed in your own layout.
// Instead: `LumenStatsCard` for several counts together on a card.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenStatCellExample: View {
    var body: some View {
        LumenStatCell(LumenStat("Songs", count: 1_204))
    }
}

// LumenReferenceRow
// For: A clickable place that refers to the current item, such as a line in a file that links to it.
// Instead: `LumenListRow` for an ordinary item with an icon and a name.
// Shown: Debugger, Editor, Data & Git, Binary Inspector Window
struct LumenReferenceRowExample: View {
    var body: some View {
        LumenReferenceRow("Itinerary.md:12", kind: "link") { openFile() }
        LumenReferenceRow("Packing list.md:3", kind: "mention") { openFile() }
    }
}

// LumenInspectorToggle
// For: Showing and hiding an inspector from the toolbar, with the Option-Command-I shortcut.
// Instead: `LumenPanelToggle` or `LumenPanelToggles` for other side and bottom panels.
struct LumenInspectorToggleExample: View {
    @State private var showsInspector = true

    var body: some View {
        LumenInspectorToggle(isPresented: $showsInspector)
    }
}

// LumenInspectorPane
// For: An inspector that is one column of your own `HSplitView`, shown by including it or not.
// Instead: `.lumenInspector` for the usual system inspector column.
// Shown: Split Workspace Window
struct LumenInspectorPaneExample: View {
    @State private var showsInspector = true

    var body: some View {
        HSplitView {
            LibraryContent()
            if showsInspector {
                LumenInspectorPane {
                    LumenInspectorHeader("Harbor.jpg", systemImage: "photo")
                }
            }
        }
    }
}

// LumenInspector
// For: Making the inspector column yourself, for example with SwiftUI's own `.inspector` modifier.
// Instead: `.lumenInspector`, which already includes it, so don't put one inside the other.
// Shown: Utility Window, Document Window
struct LumenInspectorExample: View {
    @State private var showsInspector = true

    var body: some View {
        LibraryContent()
            .inspector(isPresented: $showsInspector) {
                LumenInspector {
                    LumenInspectorHeader("Harbor.jpg", systemImage: "photo")
                }
            }
    }
}

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func openFile() {}
