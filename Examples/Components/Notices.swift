import LumenTokens
import LumenUI
import SwiftUI

// Notices
// Choose by how long the message matters. A banner stays with the content it is about, a notice
// waits in a corner until the person deals with it, and a toast says that something is done and goes.
// See also: LumenErrorState, LumenEmptyState, .lumenFloatingStatus

// LumenBanner
// For: A message about the page or pane under it that stays until its cause is gone or it is closed.
// Instead: `.lumenToasts` for something that is over; `LumenErrorState` when there is nothing else to show.
// Shown: Overview, States & Rows
struct LumenBannerExample: View {
    @State private var isShown = true

    var body: some View {
        if isShown {
            LumenBanner("Only 2 GB are left on this disk.", title: "Almost full", tone: .warning,
                        actionTitle: "Free Up Space…", action: { showStorage() },
                        onDismiss: { isShown = false })
        }
    }
}

// .lumenNotices
// For: Messages that wait in the top trailing corner of a window until the person acts on them.
// Instead: `.lumenToasts` when there is nothing to decide.
// Shown: Data & Git
struct LumenNoticesExample: View {
    @State private var notices = [
        LumenNotice(source: "Updates", title: "Version 2.1 is ready",
                    message: "It installs when you quit.",
                    primary: LumenBarAction("Install Now") { installUpdate() },
                    secondary: LumenBarAction("Later") {})
    ]

    var body: some View {
        LibraryContent()
            .lumenNotices($notices)
    }
}

// LumenNoticeCard
// Part of: .lumenNotices
// For: One such message, for an app that places the card itself.
// Shown: Data & Git

// .lumenToasts
// For: Saying briefly that something is done, with an optional Undo, without stopping the person.
// Instead: `LumenBanner` for something that is still true; `.lumenNotices` for something to decide.
// Shown: States & Rows
struct LumenToastsExample: View {
    @State private var toasts = LumenToastCenter()

    var body: some View {
        Button("Delete Draft") {
            toasts.post(LumenToast(title: "Draft deleted", tone: .success,
                                   action: .init("Undo") { restoreDraft() }))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .lumenToasts(toasts)
    }
}

// .lumenToastWidth
// Part of: .lumenToasts
// For: Toasts that need to be wider or narrower in one window, set after `.lumenToasts`.

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func showStorage() {}
private func installUpdate() {}
private func restoreDraft() {}
