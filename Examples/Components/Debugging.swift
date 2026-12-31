import LumenTokens
import LumenUI
import SwiftUI

// Debugging
// What is the person looking at in the stopped program? Use the call stack list, the variable tree,
// the watch list, the breakpoint row, the register grid or the hex dump. For commands, use the
// console when people type anything, or the command field for one action with fixed inputs.
// See also: LumenLogConsole, .lumenListingRow, LumenProgramCounterMarker

// LumenStackFrameList
// For: The calls that led to where the program stopped, so people can pick a frame to inspect.
// Shown: Debugger
struct LumenStackFrameListExample: View {
    let frames = [
        LumenStackFrame(index: 0, function: "total(_:)", address: 0x1f50, location: "Cart.swift:42"),
        LumenStackFrame(index: 1, function: "start", address: 0x2a10, isSystem: true)
    ]
    @State private var selection: Int? = 0

    var body: some View {
        ScrollView {
            LumenStackFrameList(frames, selection: $selection)
        }
    }
}

// LumenVariableTree
// For: The variables of the selected frame, in groups, with values that open to show their members.
// Instead: `LumenWatchList` for expressions people type; `LumenRegisterGrid` for CPU registers.
// Shown: Debugger
struct LumenVariableTreeExample: View {
    let locals = [
        LumenVariable(id: "order", name: "order", type: "Order", value: "2 items",
                      disclosure: .expanded),
        LumenVariable(id: "order.total", depth: 1, name: "total", type: "Int", value: "42",
                      changed: true)
    ]

    var body: some View {
        ScrollView {
            LumenVariableTree([LumenVariableSection("Locals", variables: locals)],
                              onToggle: { toggle($0) })
        }
    }
}

// LumenVariableRow
// For: One variable in a list you lay out yourself.
// Instead: `LumenVariableTree` for groups of variables with their types lined up.
// Shown: Debugger
struct LumenVariableRowExample: View {
    var body: some View {
        LumenVariableRow(LumenVariable(id: "count", name: "count", type: "Int", value: "42"))
    }
}

// LumenConsole
// For: A debugger's transcript, with a line at the bottom for typing commands, or read-only without one.
// Instead: `LumenLogConsole` for log messages to filter; `LumenCommandField` for one fixed action.
// Shown: Debugger
struct LumenConsoleExample: View {
    @State private var lines = [LumenConsoleLine(.stop, "Stopped at breakpoint 1")]
    @State private var input = ""

    var body: some View {
        LumenConsole(lines: lines, input: $input) { command in
            lines.append(LumenConsoleLine(.command, command))
        }
    }
}

// LumenBreakpointRow
// For: A list of saved breakpoints that people turn on and off, edit and delete.
// Instead: `LumenBreakpointMarker` for only the on/off arrow, in a row of your own.
// Shown: Debugger
struct LumenBreakpointRowExample: View {
    @State private var isEnabled = true

    var body: some View {
        LumenBreakpointRow(isEnabled: $isEnabled, locator: "total(_:)", scope: "Cart.swift:42",
                           status: isEnabled ? "Armed" : "Off",
                           tone: isEnabled ? .statusSuccess : .fgTertiary, hits: 3,
                           onDelete: { deleteBreakpoint() })
    }
}

// LumenBreakpointMarker
// For: Turning one breakpoint on or off from a gutter or a row you lay out.
// Instead: `LumenBreakpointRow` for a list of breakpoints with their state and hit counts.
// Shown: Components, Debugger
struct LumenBreakpointMarkerExample: View {
    @State private var isOn = true

    var body: some View {
        LumenBreakpointMarker(isOn: $isOn, label: "Cart.swift line 42")
    }
}

// LumenWatchList
// For: Expressions people add and keep, with an Evaluate button for their values at this stop.
// Instead: `LumenVariableTree` for the variables the frame already has.
// Shown: Debugger
struct LumenWatchListExample: View {
    @State private var watches = [LumenWatch(id: "w1", expression: "items.count", value: "2")]
    @State private var newExpression = ""

    var body: some View {
        LumenWatchList(watches, newExpression: $newExpression, onEvaluate: { evaluate() },
                       onAdd: { watches.append(LumenWatch(id: UUID().uuidString, expression: $0)) },
                       onRemove: { id in watches.removeAll { $0.id == id } })
    }
}

// LumenCommandField
// For: One debugger action with fixed inputs, such as evaluating an expression or writing memory.
// Instead: `LumenConsole` when people may type any command.
// Shown: Debugger
struct LumenCommandFieldExample: View {
    @State private var expression = "items.count"

    var body: some View {
        VStack(alignment: .leading) {
            LumenCommandField("expr",
                              parts: [LumenCommandPart($expression, prompt: "Expression")],
                              actionTitle: "Evaluate", onRun: { evaluate() })
            LumenEvaluationResult("2", type: "Int")
        }
    }
}

// LumenEvaluationResult
// Part of: LumenCommandField
// For: The value and type an expression came to, or why it failed, under the field that ran it.
// Shown: Debugger

// LumenRegisterGrid
// For: CPU registers, with the ones that changed since the last stop marked.
// Instead: `LumenVariableTree` for named variables in the source.
// Shown: Debugger
struct LumenRegisterGridExample: View {
    let registers = [
        LumenRegister("x0", value: "0x0000000000000001", changed: true),
        LumenRegister("sp", value: "0x000000016fdff280", role: "stack")
    ]

    var body: some View {
        LumenRegisterGrid(registers, onSelect: { edit($0) })
    }
}

// LumenHexDump
// For: Raw memory or file bytes with addresses and ASCII, where people select a range.
// Shown: Debugger, Binary Inspector Window
struct LumenHexDumpExample: View {
    let bytes = Array("Hello, world!".utf8)
    @State private var selection: Range<Int>?

    var body: some View {
        ScrollView {
            LumenHexDump(bytes, baseAddress: 0x1000, selection: $selection)
        }
    }
}

private func toggle(_ variable: LumenVariable) {}
private func deleteBreakpoint() {}
private func evaluate() {}
private func edit(_ register: LumenRegister) {}
