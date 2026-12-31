import LumenTokens
import LumenUI
import SwiftUI

// Comparing Versions
// Are people reading two versions, looking back through history, or saving a new one? Use the
// comparison header and change stepper around your own diff, the history row, or the commit composer.
// The ref pill and avatar show a branch or a person outside a history row.
// See also: LumenChecklistTree, LumenMinimap

// LumenComparisonHeader
// For: Naming the two versions above a side-by-side comparison, with a menu to pick another one.
// Shown: Data & Git
struct LumenComparisonHeaderExample: View {
    @State private var other = "Yesterday"

    var body: some View {
        LumenComparisonHeader(
            leading: LumenComparisonSide("Current Version", tone: .hueBlue),
            trailing: LumenComparisonSide(other, tone: .hueOrange, choices: [
                LumenBarAction("Yesterday") { other = "Yesterday" },
                LumenBarAction("Last Week") { other = "Last Week" }
            ]))
    }
}

// LumenDiffNavigator
// For: Going from one change to the next in a comparison, and ignoring whitespace differences.
// Shown: Data & Git
struct LumenDiffNavigatorExample: View {
    @State private var change = 1
    @State private var ignoresWhitespace = false

    var body: some View {
        LumenDiffNavigator(status: "\(change) of 5", ignoresWhitespace: $ignoresWhitespace,
                           onPrevious: { change = max(1, change - 1) },
                           onNext: { change = min(5, change + 1) })
    }
}

// LumenHistoryRow
// For: Showing a history of commits, each with its message, hash, branches, time and author.
// Shown: Data & Git
struct LumenHistoryRowExample: View {
    @State private var selected = "4be21c0"

    var body: some View {
        VStack(spacing: 0) {
            LumenHistoryRow(message: "Add shipping notes", hash: "4be21c0",
                            refs: [("main", .branch)], time: "2 h", author: "Robin",
                            isFirst: true, isSelected: selected == "4be21c0")
                .onTapGesture { selected = "4be21c0" }
            LumenHistoryRow(message: "Start the order list", hash: "91d07aa", time: "1 d",
                            author: "Sam", isLast: true, isSelected: selected == "91d07aa")
                .onTapGesture { selected = "91d07aa" }
        }
    }
}

// LumenCommitComposer
// For: Writing a commit message, choosing to amend, and committing with a button or Command-Return.
// Shown: Data & Git
struct LumenCommitComposerExample: View {
    @State private var message = ""
    @State private var amends = false

    var body: some View {
        LumenCommitComposer(message: $message, amends: $amends, author: "Robin",
                            onCommit: { commit(message, amending: amends) })
    }
}

// LumenRefPill
// For: A branch, tag or HEAD named outside a history row, such as in a header or inspector.
// Instead: `LumenHistoryRow` for the refs of a commit in a list; it draws the pills itself.
// Shown: Data & Git
struct LumenRefPillExample: View {
    var body: some View {
        HStack {
            LumenRefPill("main", kind: .branch)
            LumenRefPill("v1.2", kind: .tag)
        }
    }
}

// LumenAvatar
// For: Showing who wrote something when you have only their name, with the same color every time.
// Shown: Data & Git
struct LumenAvatarExample: View {
    var body: some View {
        LumenAvatar("Robin", size: 22)
    }
}

private func commit(_ message: String, amending: Bool) {}
