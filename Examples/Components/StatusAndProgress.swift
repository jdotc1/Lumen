import LumenTokens
import LumenUI
import SwiftUI

// Status and Progress
// Is there nothing to show, work going on, or a state to report? A whole pane takes an empty,
// loading or error state; part of one takes a progress bar, a ring or a status label, strip or menu.
// See also: LumenBanner, .lumenToasts, LumenWelcomePanel, LumenActivityStatus, LumenStatusBar

// LumenEmptyState
// For: A pane, list or sidebar section that has nothing in it and should say why or what to do next.
// Instead: `LumenEmptyHero` when nothing is open at all; `LumenErrorState` when something failed.
// Shown: Components, Data & Git, Workspace Window, Split Workspace Window, Binary Inspector Window
struct LumenEmptyStateExample: View {
    var body: some View {
        VStack {
            LumenEmptyState.inline("No recent files")
            LumenEmptyState(systemImage: "photo", title: "No photos",
                            message: "Photos you import appear here.",
                            link: LumenAction("Import Photos…") { importPhotos() })
        }
    }
}

// LumenLoadingState
// For: A pane that has nothing to show until some work finishes.
// Instead: `LumenProgressBar` or `LumenProgressRing` when the pane keeps its content during the work.
// Shown: States & Rows
struct LumenLoadingStateExample: View {
    var body: some View {
        LumenLoadingState("Importing photos", message: "120 of 300", progress: 0.4,
                          onCancel: { cancelImport() })
    }
}

// LumenErrorState
// For: A pane that could not load or finish its work, so there is nothing else to show in it.
// Instead: `LumenBanner` when the content is still there.
// Shown: States & Rows
struct LumenErrorStateExample: View {
    var body: some View {
        LumenErrorState("Couldn’t open the file", message: "It was moved or deleted.",
                        recovery: "Choose the file again.", onRetry: { openFile() })
    }
}

// LumenProgressBar
// For: Work going on inside a row, card or pane, shown as a line, whether or not you know how far.
// Instead: `LumenProgressRing` for a small round mark; `LumenLoadingState` for a whole pane.
// Shown: Components, Motion, Utility Window
struct LumenProgressBarExample: View {
    @State private var done: Double? = 0.6

    var body: some View {
        VStack(alignment: .leading) {
            Text("Exporting album")
            LumenProgressBar(done)
        }
        .frame(width: 220)
    }
}

// LumenProgressRing
// For: Work going on where there is only room for a small mark, such as beside a title in a row.
// Instead: `LumenProgressBar` when there is width for a line.
// Shown: Components
struct LumenProgressRingExample: View {
    var body: some View {
        HStack {
            LumenProgressRing(progress: nil)
                .frame(width: 16, height: 16)
            Text("Syncing notes")
        }
    }
}

// LumenJobList
// For: Work your app has queued, is doing or has done, a row a job, with cancel, retry and remove.
// Instead: `LumenProgressBar` for one piece of work; `LumenLoadingState` for a pane with nothing else.
// Shown: States & Rows
struct LumenJobListExample: View {
    @State private var jobs = [
        LumenJob(id: "export", "Export album", state: .running(progress: 0.4)),
        LumenJob(id: "upload", "Upload photos", state: .failed("The server didn’t answer.")),
    ]

    var body: some View {
        LumenJobList(jobs, onCancel: { cancelJob($0) }, onRetry: { retryJob($0) })
    }
}

// LumenStatusLabel
// For: The current state of something that can change, such as Ready, Running or Failed.
// Instead: `LumenBadge` for a fact such as Draft; `LumenStatusStrip` for a whole row over a pane.
struct LumenStatusLabelExample: View {
    var body: some View {
        HStack {
            Text("Nightly backup")
            Spacer()
            LumenStatusLabel("Ready", tone: .statusSuccess)
        }
    }
}

// LumenEmptyHero
// For: A window with nothing open that should say what is missing, with one main button.
// Instead: `LumenWelcomePanel` to greet with your app's name; `LumenEmptyState` for an empty list.
// Shown: States & Rows, Binary Inspector Window
struct LumenEmptyHeroExample: View {
    var body: some View {
        LumenEmptyHero("No album open", message: "Open an album to start editing.",
                       systemImage: "photo.on.rectangle",
                       primary: LumenBarAction("Open Album…") { openFile() },
                       secondary: [LumenBarAction("New Album") {}],
                       recents: [LumenRecentItem(title: "Summer", detail: "~/Pictures/Summer")],
                       onOpenRecent: { _ in openFile() })
    }
}

// LumenStatusStrip
// For: A row over a code or text pane with its source control, state, warnings and icon buttons.
// Instead: `LumenStatusLabel` for the state alone; `LumenStatusBar` for the bar under an editor.
// Shown: Editor, Binary Inspector Window
struct LumenStatusStripExample: View {
    var body: some View {
        LumenStatusStrip(
            status: LumenStripStatus("Saved", tone: .statusSuccess),
            chips: [LumenStripChip("Truncated", help: "Only the first 1,000 lines are shown.")],
            actions: [LumenBarAction("Copy", systemImage: "doc.on.doc") { copyText() }]
        ) {
            Text("orders.csv")
        }
    }
}

// LumenStatusMenu
// For: A setting shown in a status bar that the person changes by clicking it, such as the encoding.
// Instead: `LumenPopUp` for the same choice in a form.
// Shown: Workspace Window
struct LumenStatusMenuExample: View {
    @State private var encoding = "UTF-8"

    var body: some View {
        LumenStatusMenu("Encoding", selection: $encoding, options: ["UTF-8", "UTF-16"]) { $0 }
    }
}

// .lumenFloatingStatus
// For: A few facts floating over the bottom corner of an editor, with a shorter set when narrow.
// Instead: `LumenStatusBar` when the status should have a bar of its own.
// Shown: Workspace
struct LumenFloatingStatusExample: View {
    var body: some View {
        EditorContent()
            .lumenFloatingStatus {
                Text("Ln 12, Col 4")
                Text("UTF-8")
                Text("Spaces: 4")
            } folded: {
                Text("Ln 12, Col 4")
            }
    }
}

// .lumenStatePlacement
// For: Loading, error and empty states side by side that should line up at the top, not be centered.
// Shown: States & Rows
struct LumenStatePlacementExample: View {
    var body: some View {
        HStack(alignment: .top) {
            LumenLoadingState("Loading orders")
            LumenErrorState("No connection", message: "Invoices could not be loaded.")
        }
        .lumenStatePlacement(.top)
    }
}

// .lumenEmptyMessage
// For: Your own sentence for when one of Lumen's lists, such as the log console, has nothing.
// Instead: `LumenEmptyState` for an empty view you build yourself.
struct LumenEmptyMessageExample: View {
    var body: some View {
        LumenLogConsole([])
            .lumenEmptyMessage("Nothing has been imported yet")
    }
}

// .lumenStatusSymbol
// For: An icon that shows a state and should animate into the next one when the state changes.
// Instead: `.lumenNumericText` for a number that changes.
// Shown: Motion
struct LumenStatusSymbolExample: View {
    @State private var isDone = false

    var body: some View {
        Button {
            isDone.toggle()
        } label: {
            Image(systemName: isDone ? "checkmark.circle.fill" : "clock")
                .lumenStatusSymbol(value: isDone)
        }
        .accessibilityLabel(isDone ? "Done" : "Waiting")
    }
}

private struct EditorContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func importPhotos() {}
private func cancelImport() {}
private func cancelJob(_ id: String) {}
private func retryJob(_ id: String) {}
private func openFile() {}
private func copyText() {}
