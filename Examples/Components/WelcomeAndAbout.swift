import LumenTokens
import LumenUI
import SwiftUI

// Welcome and About
// Ask where the greeting appears: in a window of its own, or inside a window that has nothing open
// yet. The rest serve first run and identity: setup steps, tools, permissions, drops, icon, About.
// See also: LumenWizardWindow, LumenEmptyHero, LumenIconTile, LumenEmptyState

// LumenWelcomeView
// For: The content of a welcome window shown before anything is open, with main actions and recents.
// Instead: `LumenWelcomePanel` for a greeting inside a window that is already open.
// Shown: Welcome, Welcome Window, Document Welcome Window
struct LumenWelcomeViewExample: View {
    @AppStorage("showWelcome") private var showAtLaunch = true
    private let recents = [
        LumenRecentItem(title: "Field Notes", detail: "~/Documents/Field Notes"),
    ]

    var body: some View {
        // Place this in a Window with .windowStyle(.hiddenTitleBar).
        LumenWelcomeView(
            appName: "Notebook", tagline: "Notes in order.", markSymbol: "book.closed.fill",
            actions: [
                LumenWelcomeAction("New Notebook", systemImage: "plus", hue: .hueOrange,
                                   isPrimary: true) { newNotebook() },
                LumenWelcomeAction("Open…", systemImage: "folder.fill", hue: .hueBlue) {
                    openFile()
                },
            ],
            recents: recents, showAtLaunch: $showAtLaunch,
            onOpenRecent: { item in openRecent(item.detail) })
    }
}

// LumenWelcomePanel
// For: Greeting people by your app's name inside a window that has nothing open yet.
// Instead: `LumenEmptyHero` when one main button should stand out; `LumenWelcomeView` for its own window.
// Shown: States & Rows
struct LumenWelcomePanelExample: View {
    var body: some View {
        LumenWelcomePanel(
            appName: "Notebook", tagline: "Open a notebook to start.",
            markSymbol: "book.closed.fill",
            actions: [
                LumenWelcomeAction("Open…", systemImage: "folder.fill", hue: .hueBlue) {
                    openFile()
                },
            ])
    }
}

// .lumenWelcomeMinimumSize
// Part of: LumenWelcomeView
// For: A welcome window that needs a minimum size other than the usual 700 by 440 points.
struct LumenWelcomeMinimumSizeExample: View {
    var body: some View {
        WelcomeScreen()
            .lumenWelcomeMinimumSize(CGSize(width: 600, height: 400))
    }
}

// .lumenWelcomeRecentColumnWidth
// Part of: LumenWelcomeView
// For: A wider or narrower list of recents, for example when file paths are long.
struct LumenWelcomeRecentColumnWidthExample: View {
    var body: some View {
        WelcomeScreen()
            .lumenWelcomeRecentColumnWidth(360)
    }
}

// LumenAboutCommands
// For: Replacing the About menu item so its panel shows your copyright line, link and credits.
struct LumenAboutCommandsExample: Commands {
    var body: some Commands {
        // Pass your own, or the panel names Lumen's author. The link's label doesn't change.
        LumenAboutCommands(copyrightHolder: "Your Name",
                           profileURL: URL(string: "https://example.com")!,
                           credits: "Icons by the design team.")
    }
}

// LumenStarfield
// For: A slowly drifting field of stars behind a launch or title screen that you design yourself.
// Instead: `LumenWelcomeView` or `LumenEmptyHero` when you want a ready screen; both have it.
// Shown: Welcome, Welcome Window
struct LumenStarfieldExample: View {
    var body: some View {
        ZStack {
            LumenStarfield(seed: 7)
            Text("Season Two").font(.largeTitle)
        }
        .frame(height: 240)
    }
}

// LumenAppIcon
// For: Showing a large app icon made from a symbol when you have no icon artwork.
// Instead: `LumenIconTile` for a small tile in a row, header or list.
// Shown: Components
struct LumenAppIconExample: View {
    var body: some View {
        LumenAppIcon("book.closed.fill", hue: .hueOrange, size: 128)
    }
}

// LumenWizardStep
// For: A step in a sheet where the person picks one of a few things and goes to the next step.
// Instead: `LumenWizardWindow` for a whole setup with pages of any content.
// Shown: Forms & Controls
struct LumenWizardStepExample: View {
    @State private var selection: String?

    var body: some View {
        LumenWizardStep("Add an Account", choices: [
            LumenWizardChoice(id: "mail", title: "Email", systemImage: "envelope.fill",
                              hue: .hueBlue),
            LumenWizardChoice(id: "cal", title: "Calendar", systemImage: "calendar",
                              hue: .hueRed),
        ], selection: $selection, step: 1, of: 2,
           onCancel: { closeSheet() }, onNext: { showNextStep() })
    }
}

// LumenPermissionsGrid
// For: Editing Unix file permissions as checkboxes or as an octal number.
// Shown: Forms & Controls
struct LumenPermissionsGridExample: View {
    @State private var mode = 0o644

    var body: some View {
        LumenPermissionsGrid(mode: $mode)
    }
}

// LumenManagedToolRow
// For: A helper tool that your app can install, listed with its version and a menu of actions.
// Instead: `LumenIntegrationRow` for one people switch on; `LumenItemCard` for things to browse.
// Shown: Forms & Controls
struct LumenManagedToolRowExample: View {
    @State private var state = LumenToolInstallState.available

    var body: some View {
        LumenManagedToolRow("Spelling Pack", version: "2.1",
                            detail: "Checks spelling in more languages.",
                            state: state, onInstall: { state = .installing }) {
            Button("Copy Link") { copyLink() }
        }
    }
}

// LumenDropZone
// For: Marking where people can drag files or items, in a place where your code takes the drop.
// Instead: `LumenEmptyState` for an empty area that doesn't accept drops.
// Shown: Workspace Window
struct LumenDropZoneExample: View {
    @State private var isTargeted = false

    var body: some View {
        LumenDropZone("Drop photos here", isTargeted: isTargeted)
            .dropDestination(for: URL.self) { urls, _ in
                importPhotos(urls)
                return true
            } isTargeted: { isTargeted = $0 }
    }
}

private struct WelcomeScreen: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private func newNotebook() {}
private func openFile() {}
private func openRecent(_ path: String) {}
private func closeSheet() {}
private func showNextStep() {}
private func copyLink() {}
private func importPhotos(_ urls: [URL]) {}
