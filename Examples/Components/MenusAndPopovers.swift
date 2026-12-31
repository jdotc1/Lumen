import LumenTokens
import LumenUI
import SwiftUI

// Menus and Popovers
// A list of actions? Keep a native menu and add menu labels; use a command menu only for subtitles
// or keycaps in a popover. Text or controls: the popover modifier, or its content view for buttons.
// See also: .lumenCommandPalette, .lumenLaunchMenu, LumenPullDownButton, LumenInfoButton

// LumenMenuLabel
// For: A colored icon on a native menu item; macOS decides whether to show it, and macOS 27 usually hides it.
// Instead: `.lumenCommandMenu` when items need a subtitle and icons that always show.
// Shown: Menus
struct LumenMenuLabelExample: View {
    var body: some View {
        Menu("Actions") {
            Button { duplicate() } label: {
                LumenMenuLabel("Duplicate", systemImage: "doc.on.doc.fill", hue: .hueBlue)
            }
            Button(role: .destructive) { delete() } label: {
                LumenMenuLabel("Delete", systemImage: "trash.fill", hue: .hueRed)
            }
        }
    }
}

// .lumenPopover
// For: A short explanation or a few details under a titled header, opened from a button.
// Instead: `LumenPopoverContent` when it ends in buttons; `LumenInfoButton` for one message behind an icon.
// Shown: Popovers
struct LumenPopoverExample: View {
    @State private var showsDetails = false

    var body: some View {
        Button("Photo Details") { showsDetails = true }
            .lumenPopover(isPresented: $showsDetails, title: "Harbor at dusk",
                          subtitle: "4032 × 3024", systemImage: "photo") {
                Text("Taken on June 3 and edited once.")
            }
    }
}

// LumenPopoverContent
// For: A popover that ends in buttons such as Cancel and Export, shown with your own `.popover`.
// Instead: `.lumenPopover` when it needs no buttons at the bottom.
// Shown: Popovers
struct LumenPopoverContentExample: View {
    @State private var isExporting = false

    var body: some View {
        Button("Export…") { isExporting = true }
            .popover(isPresented: $isExporting) {
                LumenPopoverContent("Export Playlist", systemImage: "square.and.arrow.up") {
                    Text("Saves the track list as a text file.")
                } footer: {
                    Button("Cancel") { isExporting = false }
                    Button("Export") { exportPlaylist() }.keyboardShortcut(.defaultAction)
                }
            }
    }
}

// .lumenCommandMenu
// For: Quick actions from a button that need subtitles, colored icons or visible key combinations.
// Instead: `Menu` for ordinary actions; `.lumenCommandPalette` when people search by name.
// Shown: Menus
struct LumenCommandMenuModifierExample: View {
    @State private var showsMenu = false

    var body: some View {
        Button("Add") { showsMenu = true }
            .lumenCommandMenu(isPresented: $showsMenu, entries: [
                .item(id: "add.note", "Note", subtitle: "A blank page",
                      systemImage: "note.text", hue: .hueYellow) { addNote() },
                .separator(),
                .item(id: "add.import", "Import Files…",
                      systemImage: "square.and.arrow.down", hue: .hueBlue) { importFiles() },
            ])
    }
}

// LumenCommandMenu
// For: A list of actions with subtitles or keycaps in a panel or overlay that you present yourself.
// Instead: `.lumenCommandMenu` to open it in a popover from a button.
// Shown: Menus
struct LumenCommandMenuExample: View {
    var body: some View {
        LumenCommandMenu([
            .section("Sort By"),
            .item(id: "sort.name", "Name", isChecked: true) { sort(by: "name") },
            .item(id: "sort.date", "Date Added") { sort(by: "date") },
        ], onDismiss: { closePanel() })
    }
}

// .lumenCommandMenuMaximumHeight
// Part of: .lumenCommandMenu
// For: A long command menu that should start scrolling at a height you choose.
struct LumenCommandMenuMaximumHeightExample: View {
    var body: some View {
        LumenCommandMenu((1...30).map { number in
            .item(id: "chapter.\(number)", "Chapter \(number)")
        })
        .lumenCommandMenuMaximumHeight(240)
    }
}

private func duplicate() {}
private func delete() {}
private func exportPlaylist() {}
private func addNote() {}
private func importFiles() {}
private func sort(by key: String) {}
private func closePanel() {}
