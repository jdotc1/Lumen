import LumenTokens
import LumenUI
import SwiftUI

// Code and Logs
// Is it code to read, lines the app logged, or part of a disassembly? Use a listing or sample, the
// log console, or the listing-row, string and graph pieces. Syntax colors need the theme registry
// to include the code pack: `LumenRegistry(packs: [.core, .code])`.
// See also: LumenConsole, LumenHexDump, LumenCodeFontPicker

// LumenCodeListing
// For: Read-only source code with line numbers and one line marked, such as an excerpt around an error.
// Instead: `LumenCodeSample` for commands; a text view with `LumenLineNumberRuler` for long files.
// Shown: Editor, Binary Inspector Window
struct LumenCodeListingExample: View {
    let lines = [
        [LumenCodeRun("func", LumenToken.Code.keyword), LumenCodeRun(" total() -> Int {")],
        [LumenCodeRun("    return", LumenToken.Code.keyword), LumenCodeRun(" prices.sum")],
        [LumenCodeRun("}")]
    ]

    var body: some View {
        // The colors need the code pack in your registry: `LumenRegistry(packs: [.core, .code])`.
        LumenCodeListing(lines, currentLine: 1, firstLineNumber: 12)
    }
}

// LumenLogConsole
// For: Timestamped messages from your app or its plug-ins that people filter, search and copy.
// Instead: `LumenConsole` for a debugger transcript where people type commands.
// Shown: Workspace Window
struct LumenLogConsoleExample: View {
    @State private var entries = [
        LumenLogEntry(date: .now, source: "sync", message: "Uploaded 12 photos"),
        LumenLogEntry(date: .now, source: "sync", level: .error, message: "beach.jpg is too large")
    ]

    var body: some View {
        LumenLogConsole(entries, onClear: { entries = [] })
    }
}

// LumenLogFilterBar
// For: Source, search, level and Clear controls over your own log view, which does the filtering.
// Instead: `LumenLogConsole` when a table of time, source and message will do; it includes this bar.
// Shown: Workspace Window
struct LumenLogFilterBarExample: View {
    @State private var source: String?
    @State private var query = ""
    @State private var filter = LumenLogFilter.all

    var body: some View {
        VStack(spacing: 0) {
            LumenLogFilterBar(sources: ["sync", "import"], source: $source, query: $query,
                              filter: $filter, onClear: { clearLog() })
            FilteredLog(source: source, query: query, filter: filter)
        }
    }
}

// LumenCodeSample
// For: Commands that people read or copy, in help text or a settings pane.
// Instead: `LumenCodeListing` for source code with line numbers and syntax colors.
// Shown: Forms & Controls
struct LumenCodeSampleExample: View {
    var body: some View {
        LumenCodeSample(["notes export --format pdf", "notes sync"], prompt: "$")
    }
}

// .lumenCodeFont
// For: Making the code, logs and other monospaced text Lumen draws use the font a person chose.
// Instead: `LumenCodeFontPicker` for the control where they choose it.
// Shown: States & Rows, Binary Inspector Window
struct LumenCodeFontExample: View {
    @AppStorage("codeFont") private var font = LumenCodeFont.standard

    var body: some View {
        LumenCodeSample(["make build"])
            .lumenCodeFont(font)
    }
}

// LumenMinimap
// For: A long document in miniature beside it, to see which part is visible and click or drag to move.
// Shown: Data & Git
struct LumenMinimapExample: View {
    let lineLengths = [24, 40, 38, 0, 16, 52, 31, 8]
    @State private var viewport = 0.0...0.4

    var body: some View {
        LumenMinimap(lineLengths: lineLengths, viewport: $viewport)
            .frame(height: 200)
    }
}

// .lumenListingRow
// For: Rows of a disassembly you lay out, marked as selected, stopped at, patched or tagged.
// Instead: `LumenCodeListing` for plain source; `.lumenRowBackground` for rows of an ordinary list.
// Shown: Editor, Workspace Window, Binary Inspector Window
struct LumenListingRowExample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("mov  x0, x19")
                .frame(maxWidth: .infinity, alignment: .leading)
                .lumenListingRow(LumenListingRowState(isSelected: true))
            HStack {
                LumenProgramCounterMarker()
                Text("ret")
                Spacer()
            }
            .lumenListingRow(LumenListingRowState(isProgramCounter: true))
        }
        .font(.body.monospaced())
    }
}

// LumenProgramCounterMarker
// Part of: .lumenListingRow
// For: The arrow in the gutter that shows which instruction the debugger is stopped at.
// Shown: Editor

// LumenBranchLanes
// Part of: .lumenListingRow
// For: Arrows beside a disassembly that show where each jump goes.
// Shown: Editor, Binary Inspector Window
struct LumenBranchLanesExample: View {
    let code = ["cbz  x1, done", "add  x0, x0, x1", "done: ret"]
    let states = [LumenListingRowState(), LumenListingRowState(isSelected: true),
                  LumenListingRowState()]

    var body: some View {
        HStack(spacing: 0) {
            LumenBranchLanes([LumenBranchLane(fromRow: 0, toRow: 2)], rowHeight: 20,
                             rowCount: code.count, rowStates: states)
            VStack(spacing: 0) {
                ForEach(code.indices, id: \.self) { row in
                    Text(code[row])
                        .frame(maxWidth: .infinity, minHeight: 20, maxHeight: 20, alignment: .leading)
                        .lumenListingRow(states[row], drawsLeadingMarks: false)
                }
            }
        }
        .font(.body.monospaced())
    }
}

// LumenStringLiteral
// For: A quoted string in code, with its escapes and format specifiers in their own colors.
// Instead: `LumenStringRow` for a list of strings with their addresses.
// Shown: Components
struct LumenStringLiteralExample: View {
    var body: some View {
        // The colors need the code pack in your registry: `LumenRegistry(packs: [.core, .code])`.
        LumenStringLiteral("\"%d files copied\\n\"")
    }
}

// LumenStringRow
// For: A list of the strings found in a program, each with its address and section.
// Instead: `LumenStringLiteral` for a string inside a line of code.
// Shown: Editor, Binary Inspector Window
struct LumenStringRowExample: View {
    let strings = ["Could not open %s\\n", "/usr/share/dict/words"]
    @State private var selected = 0

    var body: some View {
        VStack(spacing: 2) {
            ForEach(strings.indices, id: \.self) { index in
                LumenStringRow(strings[index], address: 0x1000 + UInt64(index * 32),
                               section: "__cstring", isSelected: index == selected)
                    .onTapGesture { selected = index }
            }
        }
    }
}

// LumenGraphNode
// For: One block of a control-flow graph; you place the blocks and draw the lines between them.
// Shown: Editor, Binary Inspector Window
struct LumenGraphNodeExample: View {
    var body: some View {
        LumenGraphNode("Block 2", detail: "0x1000–0x101c", count: 8, state: .selected)
            .frame(width: 170, height: 62)
    }
}

// LumenGraphEdgeBadge
// Part of: LumenGraphNode
// For: The T or F on a line between two blocks, to show which way a branch goes.
// Shown: Editor, Binary Inspector Window
struct LumenGraphEdgeBadgeExample: View {
    @State private var isSelected = false

    var body: some View {
        LumenGraphEdgeBadge(.taken, isSelected: isSelected, onSelect: { isSelected.toggle() })
    }
}

private struct FilteredLog: View {
    let source: String?
    let query: String
    let filter: LumenLogFilter
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func clearLog() {}
