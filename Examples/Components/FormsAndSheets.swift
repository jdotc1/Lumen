import LumenTokens
import LumenUI
import SwiftUI

// Forms and Sheets
// A sheet frames a task that has to be finished or canceled. Inside it, group labeled controls in
// form sections. For the details of one item shown on a card in a window, use a field list.
// See also: LumenSettingsPane, LumenSettingsRow, LumenInspector, LumenWizardWindow

// LumenSheet
// For: A short task over a window, such as naming something new, that ends in one action or Cancel.
// Instead: `LumenWizardWindow` for several steps; `.lumenInputPalette` to ask for one value;
//   a system alert for a plain yes or no.
// Shown: Sheets & Settings
struct LumenSheetExample: View {
    @State private var isPresented = false
    @State private var name = ""

    var body: some View {
        Button("New Playlist…") { isPresented = true }
            .sheet(isPresented: $isPresented) {
                LumenSheet("New Playlist", systemImage: "music.note.list",
                           onCancel: { isPresented = false },
                           primary: LumenBarAction("Create", isEnabled: !name.isEmpty) {
                               createPlaylist(name)
                               isPresented = false
                           }) {
                    LumenFormRow("Name") { LumenTextField(text: $name) }
                }
                .frame(width: 420, height: 220)
            }
    }
}

// LumenFormSection
// For: A titled group of controls in a sheet or a custom pane.
// Instead: SwiftUI `Section` inside a grouped `Form`; `LumenFieldList` for one item's details.
// Shown: Sheets & Settings, Settings, Settings Window
struct LumenFormSectionExample: View {
    @State private var title = "Summer"
    @State private var copies = 1

    var body: some View {
        LumenFormSection("Print") {
            LumenFormRow("Title") { LumenTextField(text: $title) }
            LumenFormRow("Copies") { LumenNumberField(value: $copies, in: 1...20) }
        }
    }
}

// LumenFormRow
// Part of: LumenFormSection
// For: A label in a fixed column with any control beside it, so the controls of a form line up.
// Instead: `LumenFieldRow` on a field list, with the value at the trailing edge.
// Shown: Forms & Controls, Components

// LumenFieldList
// For: The details of one item, such as an account or a server, edited on a titled card.
// Instead: `LumenFormSection` in a sheet.
// Shown: Forms & Controls
struct LumenFieldListExample: View {
    @State private var address = "files.example.com"
    @State private var password = ""

    var body: some View {
        LumenFieldList("Home Server", systemImage: "server.rack", hue: .hueGreen) {
            LumenFieldRow("Address", text: $address)
            LumenFieldRow("Password", text: $password, secure: true)
        }
    }
}

// LumenFieldRow
// Part of: LumenFieldList
// For: One named value on the card: a plain or secure text field, or any control you give it.
// Shown: Forms & Controls

// LumenInlineField
// Part of: LumenFieldRow
// For: The row's borderless field, written out when you put something else beside it in the row.
// Instead: `LumenTextField` for a bordered field anywhere else.
// Shown: Forms & Controls
struct LumenInlineFieldExample: View {
    @State private var folder = "Photos"

    var body: some View {
        LumenFieldRow("Folder") {
            HStack {
                LumenInlineField(text: $folder, prompt: "(optional)")
                Button("Choose…") { chooseFolder() }
            }
        }
    }
}

private func createPlaylist(_ name: String) {}
private func chooseFolder() {}
