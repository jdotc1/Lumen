import LumenTokens
import LumenUI
import SwiftUI
import UniformTypeIdentifiers

// Windows
// Choose by what the window holds: one tool, a saved document, a collection to browse, a project
// with a bottom panel, or steps done in order. A few actions under a menu bar icon take the menu
// bar panel. Give each window its matching scene modifier.
// See also: LumenWelcomeView, .lumenSettingsScene, LumenTopBar, .lumenPaletteRoot

// LumenUtilityWindow
// For: A single window for one job, with a sidebar, content, inspector and status line as you need them.
// Instead: `LumenLibraryWindow` for browsing many items; `LumenWorkspaceWindow` for a bottom panel.
// Shown: Utility Window
struct LumenUtilityWindowExample: View {
    @State private var panels = LumenUtilityPanels(sidebar: true, inspector: true)

    var body: some View {
        LumenUtilityWindow(panels: $panels) {
            FileList()
        } sidebar: {
            FolderList()
        } inspector: {
            FileInfo()
        } statusBar: {
            Text("42 files")
        } topLeading: {
            Text("Downloads")
        }
    }
}

// .lumenUtilityScene
// Part of: LumenUtilityWindow
// For: The scene setup for a utility window: no separate title bar, and a minimum size from its content.
// Shown: Utility Window
struct LumenUtilitySceneExample: Scene {
    var body: some Scene {
        Window("File Checker", id: "checker") {
            UtilityScreen().lumenPaletteRoot()
        }
        .lumenUtilityScene()
    }
}

// LumenWorkspaceWindow
// For: A project window with a sidebar, a main editor, an inspector and a bottom panel that hide.
// Instead: `LumenUtilityWindow` for a tool with no bottom panel; `LumenDocumentWindow` for one file.
// Shown: Binary Inspector Window
struct LumenWorkspaceWindowExample: View {
    @State private var panels = LumenWorkspacePanels(leading: true, bottom: true, trailing: true)

    var body: some View {
        LumenWorkspaceWindow(panels: $panels) {
            EditorArea()
        } sidebar: {
            FolderList()
        } inspector: {
            FileInfo()
        } bottom: {
            ConsoleOutput()
        } topLeading: {
            Text("Website")
        }
    }
}

// .lumenWorkspaceScene
// Part of: LumenWorkspaceWindow
// For: The scene setup for a workspace window: a compact top bar and a minimum size from its content.
// Shown: Split Workspace Window, Binary Inspector Window
struct LumenWorkspaceSceneExample: Scene {
    var body: some Scene {
        Window("Project", id: "project") {
            WorkspaceScreen().lumenPaletteRoot()
        }
        .lumenWorkspaceScene()
    }
}

// LumenDocumentWindow
// For: A window of a document-based app, with the document's name and edited state in the title bar.
// Instead: `LumenUtilityWindow` when there is no file that the person opens and saves.
// Shown: Document Window
struct LumenDocumentWindowExample: View {
    @State private var title = "Trip Notes"
    @State private var text = "Pack the camera."

    var body: some View {
        LumenDocumentWindow(title: $title, isModified: true) {
            TextEditor(text: $text)
        } statusBar: {
            Text("3 words")
        }
    }
}

// .lumenDocumentScene
// Part of: LumenDocumentWindow
// For: The scene setup for a `DocumentGroup`, which keeps the system's window tabs.
// Shown: Document Window
struct LumenDocumentSceneExample: Scene {
    var body: some Scene {
        DocumentGroup(newDocument: NoteFile()) { file in
            NoteScreen(text: file.$document.text).lumenPaletteRoot()
        }
        .lumenDocumentScene()
    }
}

// LumenLibraryWindow
// For: Browsing a collection such as photos or books, with a list of sources and details of the choice.
// Instead: `LumenUtilityWindow` for a tool that isn't about picking items from a collection.
// Shown: Library Window
struct LumenLibraryWindowExample: View {
    @State private var panels = LumenLibraryPanels(sourceList: true, detail: true)

    var body: some View {
        LumenLibraryWindow(panels: $panels) {
            PhotoGrid()
        } sourceList: {
            AlbumList()
        } detail: {
            PhotoDetails()
        } statusBar: {
            Text("128 photos")
        } topLeading: {
            Text("Photos")
        }
    }
}

// .lumenLibraryScene
// Part of: LumenLibraryWindow
// For: The scene setup for a library window: no separate title bar, and a minimum size from its content.
// Shown: Library Window
struct LumenLibrarySceneExample: Scene {
    var body: some Scene {
        Window("Library", id: "library") {
            LibraryScreen().lumenPaletteRoot()
        }
        .lumenLibraryScene()
    }
}

// LumenMenuBarPanel
// For: A small panel that opens from a menu bar icon, with your content above Settings and Quit.
// Instead: `LumenUtilityWindow` for work that needs a real window.
// Shown: Menu Bar Panel
struct LumenMenuBarPanelExample: View {
    var body: some View {
        // Place this in a MenuBarExtra that uses .menuBarExtraStyle(.window).
        LumenMenuBarPanel("Backup") {
            Text("Last backup finished at 9:41.")
            Button("Back Up Now") { startBackup() }
                .buttonStyle(.lumenPrimary)
        }
    }
}

// LumenWizardWindow
// For: Setup or installation done in ordered pages, with Go Back, Continue and Cancel.
// Instead: `LumenWizardStep` for one choice in a sheet; `LumenSheet` for a single form.
// Shown: Wizard Window
struct LumenWizardWindowExample: View {
    private let pages = [
        LumenWizardPage(id: "folder", title: "Choose a Folder"),
        LumenWizardPage(id: "review", title: "Review"),
    ]
    @State private var current = 0

    var body: some View {
        LumenWizardWindow(pages: pages, current: $current,
                          onCancel: { closeSetup() }, onFinish: { finishSetup() }) { page in
            Text(page.id == "folder" ? "Pick where your music lives." : "Ready to import.")
        }
    }
}

// .lumenWizardScene
// Part of: LumenWizardWindow
// For: The scene setup for a wizard window: a titled window that can't shrink below the wizard.
// Shown: Wizard Window
struct LumenWizardSceneExample: Scene {
    var body: some Scene {
        Window("Set Up", id: "setup") {
            SetupScreen().lumenPaletteRoot()
        }
        .lumenWizardScene()
    }
}

// LumenWizardSummary
// Part of: LumenWizardWindow
// For: The last page of a wizard, listing what was chosen before the person finishes.
// Shown: Wizard Window
struct LumenWizardSummaryExample: View {
    var body: some View {
        LumenWizardSummary([
            (label: "Folder", value: "~/Music"),
            (label: "Songs", value: "1,204"),
        ])
    }
}

// .lumenWizardPreferredSize
// Part of: LumenWizardWindow
// For: A wizard that should open larger than its minimum size.
struct LumenWizardPreferredSizeExample: View {
    var body: some View {
        SetupScreen()
            .lumenWizardPreferredSize(CGSize(width: 800, height: 560))
    }
}

// .lumenWindowChrome
// For: A themed title bar in a window that doesn't get one from `.lumenPaletteRoot`.
// Instead: `.lumenPaletteRoot` in most apps, because it adds the same title bar itself.
// Shown: Workspace Window
struct LumenWindowChromeExample: View {
    var body: some View {
        // It glows while the window is active only in the `.drawn` chrome style.
        EditorArea()
            .lumenWindowChrome()
    }
}

// LumenTitlebarBackground
// For: Coloring a top bar that you draw yourself under a hidden title bar, as a title bar would be.
// Instead: `.lumenWindowChrome` when the window has the system toolbar.
// Shown: Workspace
struct LumenTitlebarBackgroundExample: View {
    var body: some View {
        Text("Inbox")
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(LumenTitlebarBackground())
    }
}

// LumenWindowDragArea
// For: Letting people drag or double-click a title bar that you draw yourself, like a real one.
// Instead: `LumenTopBar` for a ready top bar, which already handles this.
struct LumenWindowDragAreaExample: View {
    var body: some View {
        Text("Inbox")
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(LumenWindowDragArea())
    }
}

// .lumenPreservesExpandedToolbar
// For: A window that must keep a two-row system toolbar, which Lumen otherwise makes a single row.
struct LumenPreservesExpandedToolbarExample: View {
    var body: some View {
        EditorArea()
            .lumenPaletteRoot()
            .lumenPreservesExpandedToolbar(true)
    }
}

// .lumenKeepsWindowFrame
// For: A window whose size and place your app saves and sets itself, so that it comes back exactly as it was.
struct LumenKeepsWindowFrameExample: View {
    var body: some View {
        EditorArea()
            .lumenPaletteRoot()
            .lumenKeepsWindowFrame()
    }
}

private struct FileList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct FolderList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct FileInfo: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct EditorArea: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct ConsoleOutput: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct PhotoGrid: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct AlbumList: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct PhotoDetails: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct UtilityScreen: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct WorkspaceScreen: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct LibraryScreen: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct SetupScreen: View { var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) } }
private struct NoteScreen: View {
    @Binding var text: String
    var body: some View { TextEditor(text: $text) }
}

private struct NoteFile: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    var text = ""

    init() {}
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private func startBackup() {}
private func closeSetup() {}
private func finishSetup() {}
