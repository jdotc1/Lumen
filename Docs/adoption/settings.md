# A complete Settings window

Use the stock sidebar view as the Settings scene's root and apply its Scene helper:

```swift
Settings { LumenSettingsSidebarView(categories) }.lumenSettingsScene()
```

Each category carries its stable ID, title, tile, searchable terms and pane content. Changes apply
immediately through the app's bindings; a Settings window has no Save button.

```swift
private var categories: [LumenSettingsCategory] {
    [
        LumenSettingsCategory(
            id: "general", title: "General", systemImage: "gearshape.fill", hue: .hueGraphite,
            keywords: ["startup"], settings: ["Restore previous workspace"]
        ) {
            LumenSettingsPane(
                "General", systemImage: "gearshape.fill", hue: .hueGraphite,
                summary: "Choose what opens when the app starts.", style: .rich
            ) {
                LumenFormSection("Startup") {
                    LumenSettingsRow("Restore previous workspace") {
                        Toggle("Restore previous workspace", isOn: $restoreWorkspace)
                    }
                }
            }
        },
        LumenSettingsCategory(
            id: "appearance", title: "Appearance", systemImage: "paintpalette.fill", hue: .hueViolet
        ) {
            LumenAppearanceSettings()
        }
    ]
}
```

## What Lumen owns

| Window responsibility | Stock behavior |
| --- | --- |
| Sidebar | Native source-list styling and sidebar material, category tiles and “Search Settings” |
| Navigation | Selection history with Back/Forward at `.navigation`, disabled at the ends, ⌘[ and ⌘] |
| Sidebar visibility | Always visible, as in System Settings: no sidebar-toggle item in the toolbar |
| Chrome title | Selected category as the navigation title beside Back/Forward; no second toolbar title |
| Pane header | Tile, title and summary remain together at the pane's leading edge |
| Surfaces | The sidebar keeps the native sidebar material; the detail pane uses its palette role |
| Layout | Balanced split, measured initial height, resizable content and a shared readable pane measure of about 640 pt |
| Scene | Native unified toolbar style and window defaults through `.lumenSettingsScene()`; the stock root applies the settings tint |

The Settings scene does not inherit the main window's tint; the stock root applies the palette's
accent within that scene. Keep the helper even if the main window already configures its own chrome. Use Lumen's chrome-style configuration to choose
`.drawn` or `.glass`; category count does not require a different window composition.

Do not rebuild the root from `LumenSettingsHeader`, tiles and rows, or wrap it in another split view.
Do not add a labeled “Sidebar” toolbar button, a principal “Settings” title, another category title,
a hidden-titlebar override or extra padding that grows the toolbar band.
The host owns domain controls and data, while the scaffold and its Scene helper own the window.
The system supplies toolbar geometry; the recipe does not position AppKit titlebar frames.
Toolbar items sit bare, without a system platter, in both chrome styles, and neither style adds a
sidebar toggle or a second title. If no `.lumenPaletteRoot()` encloses the stock root, the root
itself keeps the window to one unified toolbar row.

The window minimum width is 680 pt and its ideal/default width is 820 pt. The initial ideal height
comes from the tallest measured category, with a 480 pt floor and a cap at the screen's visible
height less a margin (720 pt without a screen). The sidebar allows 200–280 pt with a 220 pt ideal
width. The Scene uses content-minimum resizing: users can grow the window, and switching categories
does not resize it. Apply `.lumenSettingsPreferredSize(CGSize(width: 900, height: 640))` to the root
for a host-preferred size. See `Docs/reference/settings.md` for width classes, compact row stacking and padded
groups. Settings rows, public form rows, flexible fields, footnotes and disclosure content retain
one trailing edge inside the shared pane measure. Standalone settings rows retain their 480 pt cap.
These are content dimensions, not a hard-coded native titlebar height.

## Selection and external search

Use the initial-selection overload when opening a particular category:

```swift
Settings {
    LumenSettingsSidebarView(categories, initialSelection: "appearance")
}.lumenSettingsScene()
```

Use a binding when the host needs to select a category or observe navigation:

```swift
@State private var selectedSettingsCategory: String? = "general"

// In the app's scene declarations:
Settings {
    LumenSettingsSidebarView(categories, selection: $selectedSettingsCategory)
}.lumenSettingsScene()
```

The existing `selection: String?` initializer remains available. Keep category IDs stable so
navigation can identify destinations. The stock sidebar propagates its query to rows automatically.

For settings rows embedded in another search context, the public modifier forwards a query
without exposing the environment key:

```swift
LumenSettingsRow("Restore previous workspace") {
    Toggle("Restore previous workspace", isOn: $restoreWorkspace)
}
.lumenSettingsQuery(searchText)
```

This hook supports reuse of rows; it is not an invitation to fork the Settings window.

## Real-window acceptance

Open the Catalog's real Settings scene with ⌘, or set `LUMEN_CATALOG_OPEN_SETTINGS=1` at launch.
It adopts the stock scaffold and Scene helper. The Catalog page retains the `TabView` sample to
demonstrate that separate component recipe.

Check these four cases:

| Categories | Chrome | Launch configuration |
| --- | --- | --- |
| 8 | Drawn | `LUMEN_CATALOG_OPEN_SETTINGS=1 LUMEN_CATALOG_CHROME=drawn` |
| 2 | Drawn | Add `LUMEN_CATALOG_SETTINGS_CATEGORIES=2` |
| 8 | Glass | `LUMEN_CATALOG_OPEN_SETTINGS=1 LUMEN_CATALOG_CHROME=glass` |
| 2 | Glass | Add `LUMEN_CATALOG_SETTINGS_CATEGORIES=2` |

Inspect actual window captures for source-list appearance and sidebar material, toolbar controls
and their height, category title placement, and stable proportions with sparse content. A scaled
Catalog tile cannot establish any of those native-window properties. Live-window assertions also
check the source-list table, sidebar material, Back/Forward group, matching control heights
and one chrome title. They count the actual `NSToolbar` sidebar-toggle items (none) and compare the
combined titlebar/toolbar height with a native unified-style reference window. A negative test
checks that a bare host fails these assertions. Applying modifiers or compiling is not runtime
acceptance.

The sparse Catalog Engine sample uses public Lumen rows and controls for a status with a trailing button,
a toggle, a disabled path field with Choose… and Reset actions, a footnote and a disclosure. Its
row controls stack below their labels at compact pane widths, and the group around them has
metrics-based padding above and below. Inspect the default, minimum and wide layouts, including the bottom
inset after scrolling the tall category.
