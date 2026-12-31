import LumenTokens
import LumenUI
import SwiftUI

// Settings
// How many categories? Many: the sidebar settings view. A few: a tab view with the settings tab
// modifier. Inside each, use a pane, native controls, and a settings row where a setting needs more.
// See also: LumenFormSection, LumenSwitch, LumenThemeGallery, LumenBanner, LumenEmptyState

// LumenSettingsPane
// For: One category of a settings window: its icon, title and summary above its settings.
// Instead: `LumenSettingsHeader` when you lay out the rest of the page yourself.
// Shown: Settings, Settings Window
struct LumenSettingsPaneExample: View {
    @State private var reopens = true

    var body: some View {
        LumenSettingsPane("General", systemImage: "gearshape.fill", hue: .hueGraphite,
                          summary: "How the app starts.") {
            Toggle("Reopen windows from last time", isOn: $reopens)
        }
    }
}

// LumenSettingsRow
// For: A setting that needs a line of explanation, with its control at the trailing edge.
// Instead: `Toggle` or `Picker` alone when the name says enough; `LumenSettingsTextRow` for text.
// Shown: Settings, Forms & Controls, Sheets & Settings, Settings Window
struct LumenSettingsRowExample: View {
    @State private var savesDrafts = true

    var body: some View {
        // `.rich` is the pane style made for these rows.
        LumenSettingsPane("Writing", systemImage: "pencil", hue: .hueBlue, style: .rich) {
            LumenSettingsRow("Autosave", description: "Saves notes as you type.") {
                Toggle("Autosave", isOn: $savesDrafts).toggleStyle(.switch)
            }
        }
    }
}

// LumenSettingsSidebarView
// For: A settings window with a sidebar of categories, a search field and Back and Forward.
// Instead: `.lumenSettingsTab` for a few categories that don't need search.
// Shown: Settings Window
struct LumenSettingsSidebarViewExample: View {
    var body: some View {
        // The whole content of the `Settings` scene; see `.lumenSettingsScene`.
        LumenSettingsSidebarView([
            LumenSettingsCategory(id: "app.general", title: "General", systemImage: "gearshape.fill",
                                  hue: .hueGraphite) { GeneralPane() },
            LumenSettingsCategory(id: "app.sync", title: "Sync", systemImage: "arrow.clockwise",
                                  hue: .hueTeal, keywords: ["account"]) { SyncPane() },
        ])
    }
}

// .lumenSettingsScene
// Part of: LumenSettingsSidebarView
// For: Giving the `Settings` scene that holds the sidebar view its title bar and window sizing.
// Shown: Settings Window
struct LumenSettingsSceneExample: Scene {
    var body: some Scene {
        Settings {
            LumenSettingsSidebarView([
                LumenSettingsCategory(id: "app.general", title: "General",
                                      systemImage: "gearshape.fill",
                                      hue: .hueGraphite) { GeneralPane() },
            ])
        }
        .lumenSettingsScene()
    }
}

// .lumenSettingsTab
// For: A settings window with a few categories as tabs, each with a colored icon.
// Instead: `LumenSettingsSidebarView` for many categories or when people need to search.
// Shown: Settings
struct LumenSettingsTabExample: View {
    var body: some View {
        // The content of the `Settings` scene.
        TabView {
            GeneralPane()
                .lumenSettingsTab("General", systemImage: "gearshape.fill", hue: .hueGraphite)
            SyncPane()
                .lumenSettingsTab("Sync", systemImage: "arrow.clockwise", hue: .hueTeal)
        }
    }
}

// LumenAppearanceSettings
// For: A finished Appearance category: row density, following the system accent color and choosing a theme.
// Instead: `LumenThemeGallery` for the themes alone.
// Shown: Settings, Settings Window
struct LumenAppearanceSettingsExample: View {
    var body: some View {
        // Put `.lumenDensityRoot()` on the app's windows so the density choice reaches them.
        LumenAppearanceSettings()
    }
}

// LumenSettingsTextRow
// For: A setting the person types, such as a name, an address or a folder path.
// Instead: `LumenSettingsNumberRow` for a whole number.
// Shown: Settings Window
struct LumenSettingsTextRowExample: View {
    @State private var folder = "~/Music/Library"

    var body: some View {
        Form {
            LumenSettingsTextRow("Library folder", text: $folder, monospaced: true)
        }
        .formStyle(.grouped)
    }
}

// LumenSettingsNumberRow
// For: A whole number within limits, with its unit, such as a timeout or a size.
// Instead: `LumenSettingsRow` with a `Slider` or `Picker` when an exact number doesn't matter.
// Shown: Settings Window
struct LumenSettingsNumberRowExample: View {
    @State private var interval = 30

    var body: some View {
        Form {
            LumenSettingsNumberRow("Save every", value: $interval, in: 5...600, unit: "seconds",
                                   step: 5)
        }
        .formStyle(.grouped)
    }
}

// LumenSettingsButtonRow
// For: Buttons that act on the settings above them, lined up with the controls in a form.
// Shown: Settings Window
struct LumenSettingsButtonRowExample: View {
    var body: some View {
        Form {
            LumenSettingsButtonRow {
                Button("Restore Defaults") { restoreDefaults() }
                Button("Sync Now") { syncNow() }
            }
        }
        .formStyle(.grouped)
    }
}

// LumenSettingsStatusRow
// For: Telling how something stands, such as a connection or a last backup, inside a settings form.
// Instead: `LumenIntegrationRow` when the person can also switch it on or off.
// Shown: Settings Window
struct LumenSettingsStatusRowExample: View {
    var body: some View {
        Form {
            LumenSettingsStatusRow("Backup", detail: "The last backup finished today.",
                                   tone: .success)
        }
        .formStyle(.grouped)
    }
}

// LumenSettingsEmptyRow
// For: A settings section with nothing to list yet, with an optional button that fixes that.
// Instead: `LumenEmptyState` when a whole page or pane is empty.
// Shown: Settings Window
struct LumenSettingsEmptyRowExample: View {
    var body: some View {
        Form {
            LumenSettingsEmptyRow("No folders added", detail: "Add a folder to watch for photos.",
                                  actionTitle: "Add Folder…") { addFolder() }
        }
        .formStyle(.grouped)
    }
}

// LumenIntegrationRow
// For: A helper tool or service the person switches on, showing whether it was found or is running.
// Instead: `LumenSettingsStatusRow` for a state alone; `LumenManagedToolRow` for a tool your app installs.
// Shown: Forms & Controls
struct LumenIntegrationRowExample: View {
    @State private var isOn = true

    var body: some View {
        LumenSettingsCard {
            LumenIntegrationRow(isOn: $isOn, name: "Spell Checker", detail: "Checks notes as you type",
                                status: .running, onRefresh: { checkAgain() })
        }
    }
}

// LumenSettingsCard
// For: A few related rows in one rounded box, with lines between them, outside a grouped form.
// Instead: `.lumenCard` for other content; `LumenSettingsPane` already draws boxes in its default style.
// Shown: Forms & Controls, Wizard Window
struct LumenSettingsCardExample: View {
    @State private var includesSubfolders = true
    @State private var showsHidden = false

    var body: some View {
        LumenSettingsCard {
            Toggle("Include subfolders", isOn: $includesSubfolders)
            Toggle("Show hidden files", isOn: $showsHidden)
        }
    }
}

// LumenSettingsGroup
// For: Rows and controls that belong together in a rich pane, set apart by space and not by a box.
// Instead: `LumenSettingsCard` for a visible box; `LumenFormSection` when the group needs a title.
// Shown: Settings, Settings Window
struct LumenSettingsGroupExample: View {
    @State private var path = ""

    var body: some View {
        LumenSettingsGroup {
            LumenSettingsRow("Export folder", description: "Where finished files are saved.") {
                Button("Choose…") { chooseFolder() }
            }
            TextField("Folder path", text: $path)
        }
    }
}

// LumenSettingsHeader
// For: The icon, title and summary at the top of a settings page that you lay out yourself.
// Instead: `LumenSettingsPane`, which already has this header.
// Shown: Sheets & Settings, Settings Window
struct LumenSettingsHeaderExample: View {
    var body: some View {
        LumenSettingsHeader("Appearance", systemImage: "paintpalette.fill", hue: .hueViolet,
                            summary: "Theme, color and density.")
    }
}

// .lumenSettingsQuery
// For: Highlighting the settings rows that match a search field you provide yourself.
// Instead: `LumenSettingsSidebarView` when you use that window; its own search already does this.
struct LumenSettingsQueryExample: View {
    @State private var query = ""
    @State private var playsSounds = true

    var body: some View {
        VStack {
            TextField("Search Settings", text: $query)
            LumenSettingsRow("Play sounds") {
                Toggle("Play sounds", isOn: $playsSounds)
            }
            .lumenSettingsQuery(query)
        }
    }
}

// .lumenSettingsPreferredSize
// Part of: LumenSettingsSidebarView
// For: Opening the settings window at your own size instead of one fitted to the tallest category.
struct LumenSettingsPreferredSizeExample: View {
    var body: some View {
        LumenSettingsSidebarView([
            LumenSettingsCategory(id: "app.general", title: "General", systemImage: "gearshape.fill",
                                  hue: .hueGraphite) { GeneralPane() },
        ])
        .lumenSettingsPreferredSize(CGSize(width: 900, height: 600))
    }
}

private struct GeneralPane: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private struct SyncPane: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private func restoreDefaults() {}
private func syncNow() {}
private func addFolder() {}
private func checkAgain() {}
private func chooseFolder() {}
