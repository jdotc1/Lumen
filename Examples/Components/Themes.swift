import LumenTokens
import LumenUI
import SwiftUI

// Themes
// First give each window a root: the palette root if your app has themes, the plain root if it
// only needs an accent and light or dark. Then ask what should differ: color, size or row spacing,
// or whether people pick a theme themselves (the gallery and the editor).
// See also: LumenAppearanceSettings, .lumenRaisedGround

// .lumenPaletteRoot
// For: The root of every window in an app with themes, so that all views in it use the theme's colors.
// Instead: `.lumenRoot` when you only want an accent color and light or dark.
// Shown: Themes, Workspace Window, Settings Window, Welcome Window
struct LumenPaletteRootExample: View {
    var body: some View {
        LibraryContent()
            .lumenPaletteRoot()
    }
}

// .lumen
// For: Coloring your own text and backgrounds with the theme's colors, named by what they are for.
// Instead: `@Environment(\.lumenPalette)` under a root tint, a surface or a theme store of the window's own.
// Shown: Browse, Data & Git, Conformance
struct LumenColorExample: View {
    var body: some View {
        Text("Last synced today")
            .foregroundStyle(.lumen(.fgSecondary))
            .padding()
            .background(.lumen(.bgCanvas))
    }
}

// .lumenRoot
// For: A small app that wants Lumen's components in its own accent color, without a theme store.
// Instead: `.lumenPaletteRoot` when the app has a theme store or lets people choose themes.
struct LumenRootExample: View {
    var body: some View {
        LibraryContent()
            .lumenRoot(tint: LumenColor(hex: "#0A7D8C"), appearance: .system)
    }
}

// LumenThemeGallery
// For: A settings page where people choose, import and customize themes.
// Instead: `LumenAppearanceSettings` for a whole appearance page; `LumenThemeCard` for your own grid.
// Shown: Themes
struct LumenThemeGalleryExample: View {
    var body: some View {
        ScrollView {
            LumenThemeGallery()
                .padding()
        }
    }
}

// .lumenDensityRoot
// For: Rows that follow the compact, regular or comfortable spacing the person chose in settings.
// Instead: `.lumenEnvironmentDensityRoot` for a window with a theme store of its own.
// Shown: Workspace Window, Settings Window
struct LumenDensityRootExample: View {
    var body: some View {
        LibraryContent()
            .lumenPaletteRoot()
            .lumenDensityRoot()
    }
}

// .lumenTextScale
// For: A text size setting in your app, from 0.9 to 1.3, that resizes Lumen's components in a window.
// Instead: `.lumenMetrics` when you set the fonts and sizes yourself; it overrides this.
// Shown: Workspace Window, Settings Window
struct LumenTextScaleExample: View {
    @AppStorage("textScale") private var textScale = 1.0

    var body: some View {
        LibraryContent()
            .lumenTextScale(textScale)
            .lumenPaletteRoot()
    }
}

// .lumenMetrics
// For: Your app's own corner radii, spacing, row heights or fonts in place of Lumen's.
// Instead: `.lumenTextScale` when only the size should change with a setting.
// Shown: Motion
struct LumenMetricsExample: View {
    private var metrics: LumenMetrics {
        var metrics = LumenMetrics.standard
        metrics.radius = .uniform(4)
        return metrics
    }

    var body: some View {
        LibraryContent()
            .lumenMetrics(metrics)
            .lumenPaletteRoot()
    }
}

// .lumenSurface
// For: A code editor or document canvas that people can give a different theme from the window.
// Instead: `.lumenPaletteRoot` for a whole window.
struct LumenSurfaceExample: View {
    var body: some View {
        // Your pack lists the surface: `LumenPack(id: "notes", surfaces: [LumenSurface("editor")])`.
        // Inside, color with `@Environment(\.lumenPalette)`; `.lumen(_:)` reads the window's theme.
        EditorContent()
            .lumenSurface(LumenSurface("editor"), ownsEveryColor: true)
    }
}

// .lumenEnvironmentDensityRoot
// For: The row spacing choice in a window that has its own theme store.
// Instead: `.lumenDensityRoot` for windows that use the app's shared store.
struct LumenEnvironmentDensityRootExample: View {
    var documentStore = LumenThemeStore.active

    var body: some View {
        LibraryContent()
            .lumenEnvironmentDensityRoot()
            .lumenPaletteRoot(store: documentStore)
    }
}

// LumenThemeEditor
// For: Letting people change a theme's colors and save the result as a theme of their own.
// Instead: `LumenThemeGallery` for choosing a theme; it already opens this editor.
// Shown: Themes
struct LumenThemeEditorExample: View {
    @State private var isEditing = false

    var body: some View {
        Button("Customize Theme…") { isEditing = true }
            .sheet(isPresented: $isEditing) {
                LumenThemeEditor(basedOn: LumenThemes.standard)
            }
    }
}

// .lumenThemeEditorInspectorWidth
// Part of: LumenThemeEditor
// For: Another width for the editor's column of findings, when the automatic one doesn't suit.
struct LumenThemeEditorInspectorWidthExample: View {
    var body: some View {
        LumenThemeEditor(basedOn: LumenThemes.standard)
            .lumenThemeEditorInspectorWidth(min: 240, ideal: 300, max: 420)
    }
}

// LumenThemeCard
// For: A theme picker that you lay out yourself, with one selectable card for each theme.
// Instead: `LumenThemeGallery` for a complete picker with import and customizing.
// Shown: Themes
struct LumenThemeCardExample: View {
    @State private var chosenID = LumenThemes.standard.id

    var body: some View {
        HStack(alignment: .top) {
            ForEach([LumenThemes.standard, LumenThemes.midnight]) { theme in
                LumenThemeCard(theme: theme, registry: .core,
                               appearance: LumenAppearance(isDark: theme.id == LumenThemes.midnightID),
                               isSelected: theme.id == chosenID) { chosenID = theme.id }
                    .frame(width: 220)
            }
        }
    }
}

// LumenThemeMiniature
// For: A small picture of what a theme looks like, inside a menu, list or card of your own.
// Instead: `LumenThemeCard` when people click it to choose the theme.
// Shown: Themes
struct LumenThemeMiniatureExample: View {
    var body: some View {
        LumenThemeMiniature(theme: LumenThemes.midnight, registry: .core,
                            appearance: LumenAppearance(isDark: true))
            .frame(width: 200)
    }
}

// LumenShowcase
// For: Checking how your theme and metrics look on a sample window while you design them.
// Instead: `LumenThemeMiniature` for a small picture of one theme.
// Shown: Overview, Themes
struct LumenShowcaseExample: View {
    var body: some View {
        LumenShowcase()
            .frame(width: 620, height: 360)
            .lumenPaletteRoot(windowChrome: false)
    }
}

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}

private struct EditorContent: View {
    @Environment(\.lumenPalette) private var palette
    var body: some View { Text("let total = 0").padding().background(palette[.bgCanvas]) }
}
