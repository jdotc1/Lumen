import LumenTokens
import LumenUI
import SwiftUI

// Choices
// Is it on or off, or one of several? On or off: a checkbox in a form, a switch for something that
// takes effect at once. One of several: segments or radios to show them all, a pop-up to save room.
// See also: LumenModeSwitcher, LumenStatusMenu, LumenSlider

// .lumenCheckbox, LumenCheckboxStyle
// For: An option in a form or list that is on or off, with its words beside the box.
// Instead: `LumenSwitch` for turning a whole feature on or off.
// Shown: Forms & Controls, Wizard Window, Menu Bar Panel
struct LumenCheckboxExample: View {
    @State private var showsLineNumbers = true

    var body: some View {
        Toggle("Show line numbers", isOn: $showsLineNumbers)
            .toggleStyle(.lumenCheckbox)
    }
}

// LumenSwitch
// For: Turning a feature on or off at once, with your own text beside it because it draws none.
// Instead: `.lumenCheckbox` for one of several options in a form.
// Shown: Forms & Controls, Settings, Sheets & Settings, Data & Git, Settings Window
struct LumenSwitchExample: View {
    @State private var syncs = true

    var body: some View {
        HStack {
            Text("Sync library")
            Spacer()
            LumenSwitch(isOn: $syncs, label: "Sync library")
        }
    }
}

// LumenPopUp
// For: One choice from a list that is too long or too wide to show at once.
// Instead: `LumenSegmentedControl` for a few short choices; `LumenPullDownButton` for actions.
// Shown: Wizard Window, Split Workspace Window, Binary Inspector Window
struct LumenPopUpExample: View {
    @State private var format = "JPEG"

    var body: some View {
        LumenPopUp(selection: $format, options: ["JPEG", "PNG", "TIFF"]) { $0 }
    }
}

// LumenPopUpLabel
// For: The pop-up look on a menu you build yourself, when its items are not just a list of values.
// Instead: `LumenPopUp` for a plain choice from a list.
// Shown: Menus
struct LumenPopUpLabelExample: View {
    var body: some View {
        Menu {
            Button("Summer") {}
            Divider()
            Button("New Album…") { newAlbum() }
        } label: {
            LumenPopUpLabel("Summer", width: 160)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }
}

// LumenSegmentedControl
// For: Two to four short choices that should all be visible in one row of a form.
// Instead: `LumenModeSwitcher` for switching what a pane shows; `LumenPopUp` for a longer list.
// Shown: Forms & Controls, Motion
struct LumenSegmentedControlExample: View {
    @State private var size = "Medium"

    var body: some View {
        LumenSegmentedControl(selection: $size, options: ["Small", "Medium", "Large"]) { $0 }
    }
}

// LumenRadioGroup
// For: One of a few choices that need full phrases, or a field of their own under one of them.
// Instead: `LumenSegmentedControl` for short words in a row; `LumenPopUp` for a long list.
// Shown: Forms & Controls
struct LumenRadioGroupExample: View {
    @State private var choice = "all"

    var body: some View {
        LumenRadioGroup(selection: $choice, options: ["all", "selected"]) {
            $0 == "all" ? "Export every photo" : "Export only the selected photos"
        }
    }
}

// LumenRadioButton
// For: Radio buttons you lay out yourself, such as side by side or among other controls.
// Instead: `LumenRadioGroup` for an ordinary column of them.
struct LumenRadioButtonExample: View {
    @State private var isPortrait = true

    var body: some View {
        HStack {
            LumenRadioButton("Portrait", isSelected: isPortrait) { isPortrait = true }
            LumenRadioButton("Landscape", isSelected: !isPortrait) { isPortrait = false }
        }
    }
}

// LumenCheckboxGrid
// For: Many related on or off options that would make too tall a single column.
// Instead: `.lumenCheckbox` for one or a few.
// Shown: Forms & Controls
struct LumenCheckboxGridExample: View {
    @State private var title = true
    @State private var artist = true
    @State private var year = false
    @State private var genre = false

    var body: some View {
        LumenCheckboxGrid([
            LumenCheckboxItem("Title", isOn: $title),
            LumenCheckboxItem("Artist", isOn: $artist),
            LumenCheckboxItem("Year", isOn: $year),
            LumenCheckboxItem("Genre", isOn: $genre),
        ])
    }
}

// LumenDependentGroup
// For: Settings that only make sense while another setting is on.
// Shown: Forms & Controls
struct LumenDependentGroupExample: View {
    @State private var backsUp = true
    @State private var includesVideos = false

    var body: some View {
        VStack(alignment: .leading) {
            Toggle("Back up photos", isOn: $backsUp)
                .toggleStyle(.lumenCheckbox)
            LumenDependentGroup(enabled: backsUp) {
                Toggle("Include videos", isOn: $includesVideos)
                    .toggleStyle(.lumenCheckbox)
            }
        }
    }
}

// LumenInheritedPicker
// For: A choice that follows an app-wide default unless the person overrides it for this item.
// Instead: `LumenPopUp` when there is no default to follow.
// Shown: Forms & Controls
struct LumenInheritedPickerExample: View {
    @State private var format: String?

    var body: some View {
        LumenInheritedPicker(selection: $format, options: ["JPEG", "PNG"], inherited: "JPEG") { $0 }
    }
}

private func newAlbum() {}
