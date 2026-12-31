import LumenTokens
import LumenUI
import SwiftUI

// Buttons
// Where does the button sit, and how much should it stand out? Words: primary, bordered, quiet or
// tinted. Icon only: toolbar or pane. Menu or explanation: pull-down, info or help button.
// See also: LumenToolbarIconMenu, LumenNewItemButton, LumenPopUp

// .lumenPrimary, LumenPrimaryButtonStyle
// For: The one main action of a bar, pane or window, so use it no more than once in each.
// Instead: `.lumenBordered` or `.lumenQuiet` for every other action beside it.
// Shown: Utility Window, Library Window, Document Window, Wizard Window
struct LumenPrimaryExample: View {
    var body: some View {
        Button("Place Order") { placeOrder() }
            .buttonStyle(.lumenPrimary)
    }
}

// .lumenBordered, LumenBorderedButtonStyle
// For: An ordinary button with a visible edge, often one that opens a popover, panel or sheet.
// Instead: `.lumenPrimary` for the main action; `.lumenQuiet` when it should not draw attention.
// Shown: Popovers, Menus
struct LumenBorderedExample: View {
    @State private var showsFilters = false

    var body: some View {
        Button("Filters…") { showsFilters = true }
            .buttonStyle(.lumenBordered)
            .popover(isPresented: $showsFilters) {
                Text("Filter options").padding()
            }
    }
}

// .lumenQuiet, LumenQuietButtonStyle
// For: A secondary action such as Cancel or Later beside a primary one, with no fill until hover.
// Instead: `.lumenBordered` when it needs a visible edge to be found.
struct LumenQuietExample: View {
    var body: some View {
        HStack {
            Button("Later") {}
                .buttonStyle(.lumenQuiet)
            Button("Install") { installUpdate() }
                .buttonStyle(.lumenPrimary)
        }
    }
}

// .lumenPanelIcon, LumenPanelIconButtonStyle
// For: An icon button inside a pane, header or row, including one that stays lit while it is on.
// Instead: `.lumenToolbarIcon` for a button in the window's toolbar.
struct LumenPanelIconExample: View {
    @State private var isPinned = false

    var body: some View {
        Button("Pin", systemImage: isPinned ? "pin.fill" : "pin") { isPinned.toggle() }
            .labelStyle(.iconOnly)
            .buttonStyle(.lumenPanelIcon(isOn: isPinned))
            .lumenFocusRing()
            .help("Pin")
    }
}

// .lumenToolbarIcon, LumenToolbarIconButtonStyle
// For: An icon button in the window's toolbar.
// Instead: `.lumenPanelIcon` for an icon button inside a pane, tab strip or card.
// Shown: Utility Window, Library Window
struct LumenToolbarIconStyleExample: View {
    var body: some View {
        Button("Share", systemImage: "square.and.arrow.up") { shareSelection() }
            .labelStyle(.iconOnly)
            .buttonStyle(.lumenToolbarIcon)
            .lumenFocusRing()
            .help("Share")
    }
}

// .lumenTinted, LumenTintedButtonStyle
// For: A small action inside a panel that should be noticed without being the main action.
// Instead: `.lumenPrimary` for the main action; `.lumenBordered` for a neutral button.
struct LumenTintedExample: View {
    var body: some View {
        Button("Rescan Library") { rescanLibrary() }
            .buttonStyle(.lumenTinted)
    }
}

// .lumenPlain, LumenPlainButtonStyle
// For: A button whose label you draw yourself, such as a tile or a row, with no fill or edge added.
// Instead: `.lumenPanelIcon` for an ordinary icon button, which also shows hover.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenPlainExample: View {
    var body: some View {
        Button {
            openAlbum()
        } label: {
            VStack {
                Image(systemName: "photo.stack")
                    .font(.largeTitle)
                Text("Summer")
            }
        }
        .buttonStyle(.lumenPlain)
        .lumenFocusRing()
    }
}

// LumenPullDownButton
// For: An icon that opens a menu of actions, such as Add or More.
// Instead: `LumenPopUp` to choose a value; `LumenToolbarIconMenu` for a menu in a toolbar.
// Shown: Menus, Forms & Controls
struct LumenPullDownButtonExample: View {
    var body: some View {
        LumenPullDownButton("Add", systemImage: "plus") {
            Button("New Note") { addNote() }
            Button("New Folder") {}
        }
    }
}

// LumenInfoButton
// For: An explanation with a heading, one click away beside a setting, status or column header.
// Instead: `LumenHelpButton` for a short note with no heading.
// Shown: Popovers
struct LumenInfoButtonExample: View {
    var body: some View {
        HStack {
            Text("Offline copies")
            LumenInfoButton("Offline copies",
                            message: "Downloaded albums play without a network connection.")
        }
    }
}

// LumenHelpButton
// For: A round question mark beside a setting that opens a sentence or two of help.
// Instead: `LumenInfoButton` when the explanation needs a heading.
// Shown: Forms & Controls
struct LumenHelpButtonExample: View {
    var body: some View {
        HStack {
            Text("Keep originals")
            LumenHelpButton("The unedited file stays beside the edited one.")
        }
    }
}

// .lumenFocusRing
// For: Showing keyboard focus on a plain or custom-drawn button or menu, after its button style.
// Shown: Split Workspace Window
struct LumenFocusRingExample: View {
    var body: some View {
        Button("Show All") { showAll() }
            .buttonStyle(.plain)
            .lumenFocusRing()
    }
}

// .lumenCompactControl
// For: A quiet filled background with a thin edge for a small control of your own in a header.
// Instead: `.lumenBordered` for an ordinary button.
struct LumenCompactControlExample: View {
    var body: some View {
        Button("12 selected") { showAll() }
            .buttonStyle(.plain)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .lumenCompactControl()
            .lumenFocusRing()
    }
}

private func placeOrder() {}
private func installUpdate() {}
private func shareSelection() {}
private func rescanLibrary() {}
private func openAlbum() {}
private func addNote() {}
private func showAll() {}
