import LumenTokens
import LumenUI
import SwiftUI

// Toolbars
// First ask what draws the bar: `LumenTopBar` for your own, or native toolbar items. Then ask what
// each spot does: name the project, report or control work, go back, show panels or create
// something. Facts about the open document go in a status bar at the bottom.
// See also: LumenWorkspaceWindow, LumenInspectorToggle, LumenPanelBar, .lumenToolbarIcon

// .lumenTopBar
// For: A window that needs its own top bar, with leading, center and trailing content.
// Instead: `LumenWorkspaceWindow` or another window type when one fits; each makes its own bar.
// Shown: Split Workspace Window
struct LumenTopBarModifierExample: View {
    var body: some View {
        // The window's scene needs .lumenWorkspaceScene(), or the same window and toolbar styles.
        LibraryContent()
            .lumenTopBar {
                LumenTopBar {
                    LumenToolbarIdentity("Travel Photos", systemImage: "photo.on.rectangle")
                } trailing: {
                    LumenNewItemButton("New Album") { createAlbum() }
                }
            }
    }
}

// LumenTopBar
// Part of: .lumenTopBar
// For: The bar itself: what goes at the start, in the middle and at the end of the window's top.
// Shown: Split Workspace Window

// .lumenTopBarPlacement
// Part of: .lumenTopBar
// For: Putting the bar under the window buttons instead of on the same row as them.
struct LumenTopBarPlacementExample: View {
    var body: some View {
        LibraryContent()
            .lumenTopBar {
                LumenTopBar {
                    LumenToolbarIdentity("Order Desk", systemImage: "shippingbox.fill")
                } trailing: {
                    LumenNewItemButton("New Order") { createOrder() }
                }
            }
            .lumenTopBarPlacement(.underTitleBar)
    }
}

// LumenToolbarIdentity
// For: Telling people which project, library or file the window is showing, at the start of a bar.
// Instead: `LumenToolbarBreadcrumb` when the place has several levels.
// Shown: Workspace, Utility Window, Library Window, Split Workspace Window, Binary Inspector Window
struct LumenToolbarIdentityExample: View {
    var body: some View {
        LumenToolbarIdentity("Field Notes", subtitle: "~/Documents/Notes",
                             systemImage: "book.closed.fill", hue: .hueTeal)
    }
}

// LumenStatusBar
// For: Small facts and settings about the open document, such as line number or encoding.
// Instead: `.lumenFloatingStatus` to float over the content; `LumenStatusStrip` above a code pane.
// Shown: Workspace Window
struct LumenStatusBarExample: View {
    @State private var encoding = "UTF-8"

    var body: some View {
        LumenStatusBar {
            Text("Line 3, Column 9")
            Spacer()
            LumenStatusMenu("Encoding", selection: $encoding,
                            options: ["UTF-8", "UTF-16"]) { $0 }
        }
    }
}

// LumenTaskCluster
// For: Buttons that start and stop long work, such as Run and Stop, kept together in a toolbar.
// Instead: `LumenToolbarGroup` for related buttons that don't start or stop work.
// Shown: Workspace, Split Workspace Window, Binary Inspector Window
struct LumenTaskClusterExample: View {
    @State private var activity = LumenActivity.idle()

    var body: some View {
        LumenTaskCluster([
            LumenTaskAction("Export", systemImage: "play.fill", role: .start) {
                activity = .working("Exporting photos")
            },
            LumenTaskAction("Stop", systemImage: "stop.fill", role: .stop) {
                activity = .idle()
            },
        ], activity: activity)
    }
}

// LumenToolbarStatus
// For: Progress or a result in a top bar that should take no room while nothing is happening.
// Instead: `LumenActivityStatus` for a status that stays visible, idle included.
// Shown: Workspace, Split Workspace Window, Binary Inspector Window
struct LumenToolbarStatusExample: View {
    @State private var activity: LumenActivity? = .working("Importing photos", progress: 0.4)

    var body: some View {
        LumenToolbarStatus(activity)
    }
}

// LumenActivityStatus
// For: Saying at all times what the app is doing, whether ready, working, done or failed.
// Instead: `LumenToolbarStatus` in a top bar, where an idle app should show nothing.
// Shown: Toolbar, Workspace
struct LumenActivityStatusExample: View {
    var body: some View {
        LumenActivityStatus(.working("Syncing library", progress: 0.6))
    }
}

// LumenPanelToggles
// For: Buttons that show and hide the window's sidebar, bottom panel and inspector.
// Instead: `LumenPanelToggle` for a single region placed on its own.
// Shown: Workspace Window, Split Workspace Window
struct LumenPanelTogglesExample: View {
    @State private var showsSidebar = true
    @State private var showsInspector = false

    var body: some View {
        LumenPanelToggles(leading: $showsSidebar, trailing: $showsInspector)
    }
}

// LumenPanelToggle
// For: One button that shows and hides one region, placed where you want it.
// Instead: `LumenPanelToggles` for several at once; `LumenInspectorToggle` for an inspector.
// Shown: Workspace
struct LumenPanelToggleExample: View {
    @State private var showsSidebar = true

    var body: some View {
        LumenPanelToggle(edge: .leading, isOn: $showsSidebar)
    }
}

// LumenNewItemButton
// For: The plus button that creates a new tab, document or item from a top bar.
// Shown: Workspace Window, Split Workspace Window
struct LumenNewItemButtonExample: View {
    var body: some View {
        LumenNewItemButton("New Note") { createNote() }
    }
}

// .lumenLaunchMenu
// For: Letting a button offer several kinds of thing to create, each with a large icon.
// Instead: `LumenToolbarIconMenu` for a short native menu of commands.
// Shown: Workspace Window, Split Workspace Window, Binary Inspector Window
struct LumenLaunchMenuModifierExample: View {
    @State private var isPresented = false

    var body: some View {
        LumenNewItemButton { isPresented = true }
            .lumenLaunchMenu(isPresented: $isPresented, items: [
                LumenLaunchItem("Note", systemImage: "note.text", hue: .hueYellow) {
                    createNote()
                },
                LumenLaunchItem("Album", systemImage: "photo.stack", hue: .hueBlue) {
                    createAlbum()
                },
            ])
    }
}

// LumenLaunchMenu
// Part of: .lumenLaunchMenu
// For: The same list of things to create, for an app that shows it in its own popover or panel.
// Shown: Workspace Window, Split Workspace Window, Binary Inspector Window

// LumenWorkspaceToolbar
// For: The start of a project window's bar, with the project's name and the controls that run it.
// Instead: `LumenToolbarIdentity` alone when there is nothing to run.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenWorkspaceToolbarExample: View {
    var body: some View {
        LumenWorkspaceToolbar {
            LumenToolbarIdentity("Weather Station", subtitle: "main", systemImage: "cloud.sun.fill")
        } tasks: {
            LumenTaskCluster([
                LumenTaskAction("Run", systemImage: "play.fill", role: .start) { runProject() },
                LumenTaskAction("Stop", systemImage: "stop.fill", role: .stop) {},
            ], activity: .idle())
        }
    }
}

// LumenNavigationButtons
// For: Back and Forward buttons for an app where people move through places they have visited.
struct LumenNavigationButtonsExample: View {
    @State private var page = 2

    var body: some View {
        LumenNavigationButtons(canGoBack: page > 1, canGoForward: page < 5,
                               back: { page -= 1 }, forward: { page += 1 })
    }
}

// LumenToolbarGroup
// For: Setting related toolbar buttons close together so they read as one group.
// Instead: `LumenNavigationButtons` for Back and Forward; `LumenTaskCluster` for start and stop.
struct LumenToolbarGroupExample: View {
    var body: some View {
        LumenToolbarGroup {
            Button("Open", systemImage: "folder") { openFile() }
                .help("Open")
            Button("Share", systemImage: "square.and.arrow.up") { shareFile() }
                .help("Share")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.lumenToolbarIcon)
    }
}

// LumenToolbarIconMenu
// For: A toolbar button that opens a menu and looks like the other toolbar buttons.
// Instead: `.lumenLaunchMenu` for large choices of what to create.
// Shown: Library Window
struct LumenToolbarIconMenuExample: View {
    @State private var sortsByDate = true

    var body: some View {
        LumenToolbarIconMenu("Sort", systemImage: "arrow.up.arrow.down", items: [
            .init("By Name", isOn: !sortsByDate) { sortsByDate = false },
            .init("By Date", isOn: sortsByDate) { sortsByDate = true },
        ])
    }
}

// LumenToolbarIcon
// For: Giving the toolbar button look to something that isn't a button or menu, like a drag handle.
// Instead: `.lumenToolbarIcon` for an ordinary button; `LumenToolbarIconMenu` for a menu.
struct LumenToolbarIconExample: View {
    let file = URL(filePath: "/tmp/Itinerary.md")

    var body: some View {
        LumenToolbarIcon {
            Image(systemName: "doc")
        }
        .draggable(file)
        .help("Drag the file")
        .accessibilityLabel("File")
    }
}

// LumenToolbarDivider
// For: A slanted line between two groups in a bar you lay out yourself.
// Instead: `LumenWorkspaceToolbar` when the groups are project, run controls and setting.
// Shown: Workspace, Split Workspace Window, Binary Inspector Window
struct LumenToolbarDividerExample: View {
    var body: some View {
        HStack {
            LumenToolbarIdentity("Recipes", systemImage: "book.fill")
            LumenToolbarDivider()
            LumenActivityStatus(.succeeded("All changes saved"))
        }
    }
}

// LumenToolbarBreadcrumb
// For: Showing where the person is as a path of levels in the toolbar, with running work after it.
// Instead: `LumenToolbarIdentity` for a single name with a subtitle.
// Shown: Workspace Window, Workspace
struct LumenToolbarBreadcrumbExample: View {
    var body: some View {
        LumenToolbarBreadcrumb(["Music", "Live Recordings"], systemImage: "music.note.list",
                               activity: .working("Scanning 16 of 92", progress: 0.17))
    }
}

// .lumenToolbarDimming
// For: Your own view in a toolbar that should turn gray when its window is inactive.
struct LumenToolbarDimmingExample: View {
    var body: some View {
        Label("3 online", systemImage: "person.2.fill")
            .foregroundStyle(.green)
            .lumenToolbarDimming()
    }
}

// .lumenToolbarPlatter
// For: A native toolbar item that should sit bare on the bar, without the system's glass bubble.
// Shown: Workspace Window
struct LumenToolbarPlatterExample: View {
    var body: some View {
        LibraryContent()
            .toolbar {
                ToolbarItem {
                    Button("Share", systemImage: "square.and.arrow.up") { shareFile() }
                }
                .lumenToolbarPlatter(.glass)
            }
    }
}

// .lumenChromeStyle
// For: Choosing for one window between system glass and Lumen's own painted bars.
struct LumenChromeStyleExample: View {
    var body: some View {
        LibraryContent()
            .lumenChromeStyle(.drawn)
    }
}

// LumenAddressField
// For: Typing a hexadecimal memory address to jump to, in a debugger or binary viewer.
// Instead: `LumenNumberField` for an ordinary number.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenAddressFieldExample: View {
    @State private var digits = ""

    var body: some View {
        LumenAddressField(text: $digits, hint: "Enter a hex address.") { address in
            jump(to: address)
        }
    }
}

// .lumenBarItem
// For: Having Lumen's layout checks watch a label in a bar you built, to catch it being cut off.
struct LumenBarItemExample: View {
    var body: some View {
        HStack {
            Text("Now Playing")
                .font(.system(size: 13))
                .lumenBarItem("Now Playing", bar: "player", role: .label)
            Spacer()
        }
    }
}

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func createAlbum() {}
private func createOrder() {}
private func createNote() {}
private func runProject() {}
private func openFile() {}
private func shareFile() {}
private func jump(to address: UInt64) {}
