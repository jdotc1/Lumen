# Reference index

Every page of `Docs/reference` and `Docs/adoption`, and the policies above them. `Scripts/doc-names.py`
checks that this index is complete and that the pages name only what is in the code. The component index,
the token reference, the theme schema and the export of the built-in themes are generated.

## Policies

| Topic | Document |
|---|---|
| Design principles, and the checklist for a new component | [`../PRINCIPLES.md`](../PRINCIPLES.md) |
| Glass: which surfaces use system glass, the `LumenChromeStyle` switch, the contrast fallback | [`../GLASS.md`](../GLASS.md) (summary in `../PRINCIPLES.md` §11) |
| Keyboard behavior | [`../KEYBOARD.md`](../KEYBOARD.md) |
| Architecture: modules, tokens, packs, versioning, checks | [`../ARCHITECTURE.md`](../ARCHITECTURE.md) |

## Components

| Topic | Document |
|---|---|
| Component index: every component by what it is for, which one to use, code for each | [`components.md`](components.md) |
| Charts and their colors: `LumenPack.chart` | [`charts.md`](charts.md) |
| Dates and times: `LumenDateField`, `LumenTimeField`, `LumenDateRangeField` | [`entry-controls.md`](entry-controls.md) |
| Exact text entry: `.lumenExactText()` for keys, identifiers and hex | [`exact-text.md`](exact-text.md) |
| Jobs under way and done: `LumenJobList` | [`jobs.md`](jobs.md) |
| Largest widths and heights of palettes and other floating surfaces | [`floating-surface-sizing.md`](floating-surface-sizing.md) |
| Motion: the `LumenMotion.Transition` cases, and how to add one | [`motion.md`](motion.md) |
| Proportional two-pane split: `LumenProportionalSplit` | [`proportional-split.md`](proportional-split.md) |
| Toasts and the shortcut reference sheet | [`toasts-shortcuts.md`](toasts-shortcuts.md) |
| Reordering by dragging: which components do it, and how each reports it | [`reordering.md`](reordering.md) |
| Tables: several selected rows, opening, row menus, sorting, resizing; outlines; rich text | [`rich-text-tables.md`](rich-text-tables.md) |
| Text size and density chosen by the person: `.lumenTextScale(_:)`, `.lumenDensityRoot(_:)` | [`text-scale-density.md`](text-scale-density.md) |
| Glyph packs: a glyph family from `glyphs.json` and symbol images | [`glyph-packs.md`](glyph-packs.md) |
| App Intents: `LumenIntents` | [`app-intents.md`](app-intents.md) |

## Windows

| Topic | Document |
|---|---|
| What Lumen promises for window chrome, and how the layout checks measure it | [`window-chrome-guarantee.md`](window-chrome-guarantee.md), [`window-chrome-layout-audit.md`](window-chrome-layout-audit.md) |
| Settings: the window, its sidebar and panes, and native form rows | [`settings.md`](settings.md), [`settings-form-rows.md`](settings-form-rows.md) |
| Document window | [`document-window.md`](document-window.md) |
| Library window: `LumenLibraryWindow` | [`library-window.md`](library-window.md) |
| Menu bar panel | [`menu-bar-panel.md`](menu-bar-panel.md) |
| Wizard and first-run window: `LumenWizardWindow` | [`wizard-window.md`](wizard-window.md) |
| Measured macOS 27 geometry: corners, sidebar edges, window tabs | [`window-corners.md`](window-corners.md), [`sidebar-edges.md`](sidebar-edges.md), [`native-tabs.md`](native-tabs.md) |

## Themes and tools

| Topic | Document |
|---|---|
| Token reference: every role, bound and inheritance rule | [`token-reference.md`](token-reference.md) |
| Theme JSON Schema and built-in theme export | [`theme.schema.json`](theme.schema.json), [`builtin-themes.json`](builtin-themes.json) |
| Theme depth: shadows and glows | [`theme-depth.md`](theme-depth.md) |
| Theme editor | [`theme-editor.md`](theme-editor.md) |
| Theme command line: `lumen-theme` | [`theme-cli.md`](theme-cli.md) |
| DTCG and CSS interchange: how Lumen JSON maps to Design Tokens and CSS | [`dtcg.md`](dtcg.md) |
| App icon guide: template, generator, native checks, appearance previews | [`app-icon.md`](app-icon.md) |

## Adopting Lumen

| Topic | Document |
|---|---|
| A small SwiftUI app | [`../adoption/small-app.md`](../adoption/small-app.md) |
| The palette and metrics alone, without a theme store | [`../adoption/minimal-palette.md`](../adoption/minimal-palette.md) |
| A single-window batch utility | [`../adoption/batch-utility.md`](../adoption/batch-utility.md) |
| A complete Settings window | [`../adoption/settings.md`](../adoption/settings.md) |
| One sidebar for several workspaces | [`../adoption/multi-workspace-sidebar.md`](../adoption/multi-workspace-sidebar.md) |
| An app that already has its own design system | [`../adoption/migrating-a-design-system.md`](../adoption/migrating-a-design-system.md) |
| Pinning a version, upgrading, and reporting something Lumen lacks | [`../adoption/clients.md`](../adoption/clients.md) |
