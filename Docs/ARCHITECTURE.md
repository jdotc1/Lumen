# Lumen architecture

Lumen is an independent macOS design system. Colors have semantic roles, themes are data,
and a validator checks readability. Shared components serve workspace, document, library,
batch-processing and menu-bar apps. Each app keeps its domain pack and chooses its branding
through themes and metrics. Lumen owns its plans and releases independently of client pins.

## Design choices

| Decision | Choice | Why |
|---|---|---|
| Home | Its own repository, consumed through Swift Package Manager | No app owns it. Each app pins a version and upgrades on its own schedule |
| Platform | macOS only, macOS 27 minimum | Clients must raise their deployment target when moving their Lumen pin |
| Language | Swift 6 language mode, strict concurrency | Matches every app |
| Name | Lumen; libraries `LumenTokens`, `LumenUI`, `LumenIntents` (App Intents, opt-in) and `LumenConformance` (app test targets and Catalog metadata); executables `lumen-theme` and `LumenCatalog` | Neutral, not tied to an app |

## Layers

```
┌──────────────────────────────────────────────────────────────┐
│ App packs (in each app's repository)                         │
│   e.g. Examples/InspectorPack: syntax, listing, graph…       │
│   (each app: its own roles, branded themes, metrics)         │
├──────────────────────────────────────────────────────────────┤
│ LumenIntents  (App Intents, opt-in; uses LumenUI)            │
│   the app's commands as one Shortcuts action                 │
├──────────────────────────────────────────────────────────────┤
│ LumenUI  (SwiftUI + AppKit)                                  │
│   theme store · palette environment · scales · density       │
│   components · theme gallery / editor / library · snapshots  │
├──────────────────────────────────────────────────────────────┤
│ LumenConformance  (tests and Catalog metadata)               │
│   themes · layout · shortcuts · coverage · workspace window  │
│   truncation · icon scale · overflow · surface steps         │
│   backlight · visible duplicates · narrow sizing             │
│   window structure · window layout · tab style               │
│   source patterns                                            │
├──────────────────────────────────────────────────────────────┤
│ LumenTokens  (plain Swift, no UI)                            │
│   tokens · specs · packs · registry · themes · validator ·   │
│   export (schema, reference, themes JSON)                    │
└──────────────────────────────────────────────────────────────┘
```

`LumenTokens` has no UI dependency. Command-line tools, tests and build scripts can validate
and export themes without AppKit.

## The model

**Token.** A named color role: `bg.canvas`, `fg.secondary`, `syntax.keyword`. `LumenToken` is an
open type, so apps add roles without editing Lumen.

**Spec.** What Lumen knows about a token (`LumenTokenSpec`):

| Field | Meaning |
|---|---|
| `group` | Where it's listed in the theme editor and the token reference |
| `fallback` | `nil` for a semantic role, which every complete theme defines. Otherwise `.token(x)`, or `.composite(x, alpha:, over:)` for the look of a tint resolved to an opaque, checkable color |
| `surface` | The part of the app whose theme supplies it (see Surfaces) |
| `contrast` | What it must reach as a foreground: `.text(on:)` 4.5:1, `.graphic(on:)` 3:1, or any custom minimum and severity |
| `followsSystemAccent` | Whether it follows the macOS accent color when the app turns that on |
| `summary` | One line for the theme editor and the token reference |

**Pack.** A unit of design system (`LumenPack`) holding:
- tokens and surfaces
- whole themes, such as an app's branded variants
- values for its tokens in themes other packs define (`themeValues`)
- rules
- built-in themes to hide from the gallery (`hidesThemes`)
- tokens moved onto one of its surfaces (`surfaceOverrides`)
- legacy theme-file keys and the tokens they now mean (`renamedKeys`), and retired keys that load
  quietly (`retiredKeys`)
- theme metrics a theme may not set (`lockedMetrics`)

A token that nothing draws anymore is retired rather than drawn again: themes saved long ago may still
carry it, and drawing it would change how they look. `tab.activeFill` and `tab.accentBar` are such
tokens. Reading one still answers, files that set one load without a warning, and nothing offers it.

Lumen ships `LumenPack.core`, plus optional `LumenPack.code` (syntax, code and diff roles) and
`LumenPack.chart` (chart series); each app adds one pack, or a few.

**Registry.** An app's complete vocabulary (`LumenRegistry(packs: [.core, .myApp])`). It merges
pack values into the built-in themes, flattens their inheritance, and answers spec, theme, group
and surface lookups. It's immutable and `Sendable`.

**Theme.** JSON with up to four palettes: `light`, `dark`, and their Increase Contrast overlays.
It can `inherits` another theme, also one in another color space: inherited colors are converted, so
they look the same. Resolution order for a token:
1. the theme's own value
2. the spec's fallback, resolved within the same theme (skipped when the theme isn't the default
   and defines none of the fallback's sources, so a partial theme doesn't derive from borrowed values)
3. the registry's default theme
4. black or white

Unknown keys are kept, so one theme file works across apps; each app just flags the keys it
doesn't know. So is everything else in a file that Lumen doesn't know, such as `$schema`, an author's
own fields or a newer app's: renaming, editing, importing, duplicating and sharing a theme change what
was asked for and keep the rest. Lumen reports an unknown field that looks like a misspelling.

### Theme schema 2

`LumenTheme.metrics` is an optional `LumenThemeMetrics` value, independent of the color
palettes. A theme still needs colors or an `inherits` parent. Each metric inherits separately:
the nearest explicit value wins, and an absent value leaves the app's corresponding metrics
unchanged. The Contrast theme declares `typeScale: 1.1`.

| JSON member | Values |
|---|---|
| `radiusProfile` | `"standard"` (4, 6, 8, 10, 12 pt), `"rounded"` (6, 8, 10, 12, 12 pt), or a uniform number from 0 through 12 pt |
| `typeScale` | A typography multiplier from 0.9 through 1.3 |
| `spacingScale` | A spacing-ramp multiplier from 1.0 through 1.25 |
| `motion` | `"standard"`, `"reduced"`, or `"none"` |
| `depth` | Shadows and glows, inherited value by value (see `Docs/reference/theme-depth.md`) |

A theme made in code or in the editor encodes as version 2. A file keeps the version it declares
(1 when it declares none) until it gets metrics, which need 2; removing them doesn't lower it.
An unchanged file keeps its original bytes through a `LumenThemeLibrary` load/encode round trip,
including whitespace, key order and omitted fields. A changed one is written with sorted keys.
Files declaring version 3 or higher follow the existing "needs a newer app" error path.

An app pack's `lockedMetrics: Set<LumenThemeMetrics.Key>` locks individual members; the registry
unions all pack locks. Explicit and inherited declarations of a locked member are validator
errors, and the store refuses to apply them through its import-error path. A lock never silently
clamps a theme. The generated JSON Schema also forbids the registry's locked members.

The palette root resolves the window theme's metrics for its own scoped store and injects
`\.lumenMetrics`. An explicit app `.lumenMetrics` override wins. Type scales above 1 grow the
control and row boxes by the same factor as their text; scales below 1 leave their boxes intact.
The 24 pt `minimumHitTarget` remains a floor. Growing the boxes preserves room for larger type,
as required by PRINCIPLES §6, rather than squeezing it into an unchanged height. Theme radius
values are bounded by half the smallest 24 pt control height; omitting a radius declaration
preserves existing app radii. Motion presets continue to respect system Reduce Motion.

The canonical built-in JSON export includes metrics, and the schema and token reference describe
their bounds, inheritance, and pack locks. `lumen-theme validate` uses the same validator as the
store, including the metric errors. See `Docs/reference/theme-editor.md`,
`Docs/reference/theme-cli.md` and `Docs/reference/dtcg.md`.

**Surface.** Every app has `.window`. An app can add surfaces, such as the inspector example's code editor or
a document canvas, and let the user pick a different theme for each. A token resolves through
its surface's theme. That keeps text and the fill under it from the same theme, so the validator's
same-theme checks stay true when the themes differ.

**Rules.** The validator checks:
- each token's `contrast` requirements
- an opacity check: any token with contrast requirements must be opaque
- each pack's rules: `LumenVisibilityRule`, `LumenDistinctRule`, `LumenContrastPairsRule` (core text
  on another pack's grounds), `LumenLiftRule` (dark grounds step up as they nest), or
  `LumenCustomRule` for anything else
- unknown-key warnings, with a suggested key (prefix, suffix or a near spelling)
- theme metrics (ranges and pack locks) and fields that look misspelled

Colors are measured in the theme's own color space: a Display P3 theme is checked in P3, not
clamped to sRGB. Translucent grounds (a 10% white selection tint) are measured as they appear, laid
over the ground that holds them: a sidebar row over the sidebar, a raised hover or selection over
the card, a menu highlight over the menu, anything else over the canvas. Where a role changes on a
raised ground (a keycap or selection inside a card), every contrast pair that uses it is checked
again there.
Increase Contrast is checked where a theme has its own palette for it.

The registry checks its packs when it's built: every fallback names a registered token, no fallback
chain loops, theme ids are unique and every built-in theme's parent exists.

The theme editor, the gallery's badges and import all use the same validator.

**Store.** A `LumenThemeStore` holds an app's registry, the themes it offers, each surface's
selection and the accent mode, and resolves colors from them. Views get it from the environment:
`.lumenPaletteRoot(store:)` injects the store (`\.lumenStore`), its resolved palette
(`\.lumenPalette`) and its window theme's forced appearance, and every Lumen view below reads
those, never a global. So stores are scoped per window:
- An app with one store calls `LumenThemeStore.install(_:)` once; `.lumenPaletteRoot()` with no
  argument, and anything outside a root, uses that shared store.
- A second store (`LumenThemeStore(configuration:registry:)`, non-persisting by default) drawing
  another window or a preview lives beside it. A root without an argument inside its subtree keeps
  it; the theme gallery and Appearance settings follow it unless given a store.
- `LumenThemeStore.active` is the shared store, or a task-local override that tests and variant
  snapshots install with `withActiveStore(_:_:)`. The global lookups read it: `.lumen(_:)`, `Lumen.palette` and
  `Lumen.theme(for:)`; so does the environment's default store (`\.lumenStore` outside any root), per lookup.
  Inside a root, `.lumenEnvironmentDensityRoot()` and `LumenThemeEditor(basedOn:)` read `\.lumenStore`
  instead, and so follow a scoped store (apply them before, so inside, the root). `LumenSnapshot`'s store-based renders don't install an override, so a view
  that still reads one of those shows it in its golden.

## What lives where

| Concern | Lumen core | App pack |
|---|---|---|
| Surfaces, text, borders, accent (including the filled accent), status, window chrome including chrome foregrounds, sidebar accent, the activity background and the title bar glow | ✓ | |
| Optional packs: code and syntax (`LumenPack.code`), chart series (`LumenPack.chart`) | ✓ (opt-in) | uses or extends them |
| Built-in themes Lumen, Midnight, Ultraviolet, Contrast | ✓ (the shared roles' values) | adds values for its own roles; may brand and hide |
| Contrast, visibility, distinctness and lift rule types | ✓ | instantiates them for its roles |
| Store, palette environment, density, motion and scales | ✓ (`LumenUI`) | |
| Generic components: badge, pill, tag, count, section header (`LumenSectionHeader`), property row, empty state (`LumenEmptyState` with `Prominence` `.inline`/`.pane`, `LumenEmptyState.inline(_:ink:leading:padding:)`, `.lumenEmptyMessage`), toolbar button (`LumenToolbarIconButtonStyle`), panel icon button (`LumenPanelIconButtonStyle`, `.lumenPanelIcon`, `isOn:` for a toggled-on accent ink), symbol badge (`LumenSymbolBadge`), button styles (`.lumenPrimary`, `.lumenQuiet`, `.lumenBordered`, `.lumenTinted`, `.lumenPlain`) | ✓ (`LumenUI`) | |
| Depth (`LumenElevation`): elevation, glow, tile backlight, raised grounds, ambient wash | ✓ (`LumenUI`) | |
| Layout rules: column minimums (`LumenLayout`), never-truncates and fixed-container marks, wrapping text that stays bounded when a split view measures it narrow (`.lumenWrapsWithoutTruncating`), column overflow, icon roles and icon-only hit areas | ✓ (`LumenUI`) | marks its own columns and labels |
| Conformance (`LumenConformance`): the checks an app runs when updating Lumen, and offscreen snapshots (`LumenSnapshot`, drawn by `LumenSnapshot.Renderer` `.image` or a never-shown `.window`) | ✓ | runs them in its tests |
| Expressive components: icon tiles and the `hue.*` family, native menu labels, keycaps, the command menu with submenus, settings panes, tabs and sidebar; the welcome window and starfield; toolbar identity, activity status and task cluster; inspector header, sections, rows and toggle; hue swatches and picker; popover content, info button; glyphs, custom SF Symbols (or SF Symbol equivalents) that resolve from `lumen.` names anywhere a `systemImage` goes (with the `menu.*`, `panel.*`, `welcome.*`, `inspector.background` roles) | ✓ (`LumenUI`) | its own hues, if it needs categories beyond the ten |
| Lumen Catalog app (`swift run LumenCatalog`) | ✓ | |
| Theme gallery, editor, library (import, export, trash, live reload) | ✓ (`LumenUI`) | |
| Domain roles: listing rows, object kinds, graph edges, debugger, evidence, terminal (the inspector example defines its own syntax roles instead of adding `LumenPack.code`) | | the inspector example |
| Domain components: evidence badge, kind badge glyph map | | the app |
| Domain glyphs beyond Lumen's families | | registered by each app (`LumenGlyph.register`) |
| Command palette (`LumenCommandPalette`): matching, ranking, recents, scopes picked by pill or typed prefix (`LumenPaletteScope`, an Open Quickly), presentation, View menu item | ✓ (`LumenUI`) | the commands and their scopes |
| Workspace pieces: title bar glow, breadcrumb, panel toggles, bottom panel, panel tabs, filter field and chips, log console, sidebar switcher and sections, document tabs, status bar, new-item button and launch menu, dock zone (with the `titlebar.*`, `layoutToggle.on`, `chip.*`, `field.background` roles) and the Ultraviolet theme | ✓ (`LumenUI`, `LumenTokens`) | |
| Workspace window (`LumenWorkspaceWindow`, `LumenTopBarPlacement`): the window frame, unified top bar, panel regions and toggles; split layout (`LumenSplitLayout.swift`) for a window built from `HSplitView` columns | ✓ (`LumenUI`) | the regions' contents |
| Other windows: document (`LumenDocumentWindow`), library (`LumenLibraryWindow`), utility (`LumenUtilityWindow`), wizard (`LumenWizardWindow`) and menu-bar panel (`LumenMenuBarPanel`) | ✓ (`LumenUI`) | their contents |
| Panel bar and sheets (`LumenPanelBar`, `LumenSheet`): pane headers with a status and actions; sheets with a footer status and primary action | ✓ (`LumenUI`) | |
| Mode switcher (`LumenModeSwitcher`: tiles, pill, underline) and address field (`LumenAddressField`) | ✓ (`LumenUI`) | |
| Workspace layout (`LumenWorkspaceLayout.swift`): split editor panes, each with its own tab bar, tabs dragged between panes; stacked sidebar panes that collapse and share their height | ✓ (`LumenUI`) | the editors and pane contents |
| Search (`LumenSearch.swift`): find panel with replace and scope, results grouped by file, highlighted matches, the input palette and Go To Line | ✓ (`LumenUI`) | the search itself; Lumen draws the results |
| Forms (`LumenForms.swift`, plus the settings row badge in `LumenSettings.swift`): number field, sentence rows, dependent groups, checkbox style and grid, inherited picker, settings card, help button, integration row, switch, list editor, master-detail, flow layout | ✓ (`LumenUI`) | its settings |
| Controls (`LumenControls.swift`): tabbed box, radio group, table with its add/remove footer | ✓ (`LumenUI`) | |
| Editors (`LumenEditors.swift`): pull-down button, slider with ticks and field, combo field, key/value editor, rule editor | ✓ (`LumenUI`) | |
| Pickers (`LumenPickers.swift`): color well and grid, swatch strip and menu label, icon picker, wizard step, field list, permissions grid, managed tool row | ✓ (`LumenUI`) | |
| Data views (`LumenDataViews.swift`): notices, outline controls, ref pills, avatars, history rows, comparison header, diff navigator, floating status, minimap | ✓ (`LumenUI`) | its data (commits, diffs, documents) |
| Tools (`LumenTools.swift`): sidebar pane grid, shortcut recorder, completion list, collection with its controls | ✓ (`LumenUI`) | its completions and items |
| Debugger (`LumenDebugger.swift`): stack frames, registers, console, breakpoints, hex dump, command field, watches, variable tree, process list | ✓ (`LumenUI`) | its debugger model |
| Code (`LumenCodePane.swift`, `LumenListing.swift`, `LumenGraph.swift`): code listing, status strip, line-number ruler, listing rows, branch lanes, string rows, graph nodes and edge badges | ✓ (`LumenUI`) | its code and graph |
| Extras (`LumenExtras.swift`): tab overview, checklist tree, commit composer, font picker, code sample, status row, store item card, carousel, detail header | ✓ (`LumenUI`) | |
| Theme miniature | ✓ generic | may supply its own |

## Conformance checks

`LumenCheck: Sendable` gives each rule an instance `id`, `title`, and `owner` (default `"Lumen"`),
plus `@MainActor run(in:)`. `LumenCheckContext` is a plain value containing a registry, optional
extra themes, sizes, snapshot variants, and an optional `(name: String, view: AnyView)` subject.
It is not Sendable: views remain on the main actor. Nil themes means the registry's built-ins;
an explicit empty array means no themes. A source-only check ignores rendering inputs.

`LumenConformance.run(_:in:)` runs contexts in supplied order, and checks in supplied order
within each context. It returns each check's `Finding` values unchanged, including duplicates;
it does not deduplicate, rewrite subjects, or add a reporting side effect. Checks decide which
sizes and variants they use. Give a source-only check one context to avoid reading it repeatedly.
Lumen's built-in checks are internal conforming types; the static entry points forward to the same
implementations. Geometry helpers use an
offscreen window; rendered checks that take a context draw each variant with a snapshot store.

`lumenReportsLayoutChecks` is a Boolean SwiftUI environment flag, not a reporter. It
controls whether tables, bar items and tab strips collect their layout reports, and defaults on when
XCTest is loaded. `.lumenPaletteRoot()` also turns it on for its subtree in a Debug build. Callers
outside tests can opt in through the subject's environment.

Lumen ships the protocol, the runner and its checks, among them `forbiddenSourcePatterns(_:in:)`,
`windowStructure(kind:)`, `windowLayout(chrome:textScales:)` and `tabStyle(requiring:)`.
The source helper reads the specified UTF-8 files, matching literal, case-sensitive,
non-overlapping strings, including comments and string literals. Duplicate files/patterns are
checked once. Unreadable files and empty patterns produce coverage findings.

There is no minimum-text-size check and no label check.

`Examples/InspectorPack/InspectorStyleRatchet.swift` demonstrates an app-owned source check with an
allowed occurrence budget. The caller supplies files and a budget, and the check reads only those.
Its test exercises the accepted boundary and the
failure above it through the public runner.

The Catalog's Conformance page lists Lumen checks and groups app checks by their declared `owner`.
It displays metadata only, never running checks or reading source files while browsing. The
Catalog and the Inspector example therefore link LumenConformance; consuming apps should still
keep checks in their test targets.

## API naming

The labels below are the rule for new components and for any new initializer. An older label that
differs stays until a breaking release, since renaming it breaks callers.

**The second line.** One name per kind of view:
- `subtitle:` the line under a header's title: `LumenInspectorHeader`, `.lumenPopover` content,
  `LumenSheet`, `LumenToolbarIdentity`, `LumenSidebarHeader`. A palette command's second line is
  also `subtitle:`.
- `detail:` the second line of a row or an item in a list: `LumenListRow`, `LumenGraphNode`,
  `LumenCollection` items, completions, recent items. (A palette command's `detail:` is the text at
  the row's trailing edge.)
- `summary:` the description on a card or a settings page: `LumenSettingsPane`,
  `LumenSettingsHeader`, `LumenItemCard`, `LumenDetailHeader`.
- `message:` the body of a state or a notice, a sentence or two: `LumenEmptyState`,
  `LumenLoadingState`, `LumenErrorState`, `LumenNoticeCard`, `LumenInfoButton`.

**Actions.** One label per role:
- `perform:` the closure a model value runs: `LumenBarAction`, `LumenTaskAction`, `LumenLaunchItem`,
  palette commands, welcome actions. The value describes the action (title, symbol, shortcut) and
  `perform:` comes last, as a trailing closure.
- `action:` the closure of a view whose only job is to be pressed, as SwiftUI's `Button` has it:
  `LumenNewItemButton`, `.newItemButton`. A parameter that takes a whole action value
  (`LumenBarAction`) is named for its place instead (`primary:`, `secondary:`).
  A state's link is `link:` (a `LumenAction`) on `LumenEmptyState` and `.lumenInspectorEmptyState`;
  it replaced `actionTitle:`/`action:`, which 1.0 removed.
  `LumenLoadingState` and `LumenErrorState` use `onCancel:`/`onRetry:`.
- `onX:` an event a view reports, named for the event: `onSelect:`, `onOpen:`, `onClose:`,
  `onDismiss:`, `onToggle:`, `onInstall:`, `onActivate:`.

**Identity.** A model value that is known by its title takes an optional `id:` before the title:
`LumenTableColumn`, `LumenCommand`, `LumenAction` and the other actions, sections, chips and tiles. The title
is the default. Whatever an app saves about such a value (column widths, sort order, recent commands, closed
groups) is saved under its ID, so give an `id:` where something is saved: titles are renamed and translated.
Elements with one title are still drawn, run and selected separately. Only a command's ID must be unique,
because a menu, the palette and Shortcuts all find the command by it.

**Default hue.** A `hue:` parameter defaults to `.accent` for the app's own controls and anything
that marks a choice. Items that stand for documents and files default to `.fgSecondary`, so a list of
files stays quiet (document tabs, overview tabs, search files, checklist nodes). Items that stand for
things outside the app default to `.hueBlue` (inspector summaries, graph nodes, collection items,
recent items, processes, the info button). A component with its own identity names it: a managed
tool's orange, a notice's graphite. The New button is one of the app's own controls: since 0.50 it
draws the accent (pass `hue:` or `sparkHue:` for another color). `LumenItemCard` and `LumenDetailHeader`
stand for store extensions, outside the app, so since 1.0 they default to `.hueBlue` like
`LumenCollectionItem`; pass `.accent` for the previous look.

## Versioning

- Semantic versioning. Adding a token or component is a minor version. Renaming or removing a
  token is a major version, and needs an alias period: the old key keeps resolving for a release.
- The theme file format is versioned separately (`schemaVersion`, currently 2). A newer file loads
  as "needs a newer app" instead of failing silently.
- Built-in values can change in minor versions as long as every built-in still passes the validator
  in every registry that a Lumen test exercises.
- Releases are cut only with `Scripts/release.sh <version>`. It refuses to tag until the changelog has
  the entry; the app icon, docs and theme-value checks pass; the API check against the previous release
  passes (on a break, the changelog's newest entry must have a **Breaking** section); the build has no
  warnings; and every test passes with goldens. The version is committed and tagged after that, so a
  release that stops leaves the checkout as it was, with one exception: if theme values changed and the
  changelog doesn't report them yet, it writes the report into CHANGELOG.md for you to review and
  commit. It pushes nothing.
- The documents are checked too. `Scripts/doc-names.py` fails when a guide, a reference page or a comment
  names something that isn't in the code, and `Scripts/component-index.py --check` when a component has no
  entry in the [component index](reference/components.md); both also run with the fast tests. A release
  builds the reference pages from the comments with `Scripts/reference-site.sh` and leaves them as a web
  site in `.build/releases/<version>`.
- `Scripts/merge-check.sh` (set up with `--install`) checks each merge into main: a build without
  warnings, then `Scripts/run-tests.py fast`, which is every test but the window matrix, the Catalog
  audits and the timings. Those run at a release. Files that passed in one checkout of the clone aren't checked
  again in another.
- The CI workflow runs only when started by hand. It targets `macos-27`, and can run once GitHub ships
  that image. A release is checked with `Scripts/release.sh` on a macOS 27.4 development machine.
- Releases are annotated tags (`v0.2.0`) on the commits apps pin, and CHANGELOG.md lists each one's
  breaking, visual and validator changes, so moving a pin starts from the changelog rather than the
  commit log. Before 1.0, a minor version could carry source changes; they're listed under
  Breaking.

## Guarantees, enforced by tests

- Every built-in theme defines every semantic role and passes the validator with zero issues.
- Foregrounds (any token with contrast requirements, components included) are opaque: the
  validator rejects translucent values in built-in and imported themes (the rejection is tested
  through the example domain pack), and the theme editor offers no opacity for them.
  A translucent color in a pack's pair rule is measured composited.
- Lumen's shortcuts are distinct and clear of macOS's own; glyph marks keep 3:1 over their tint
  layer in every tile and text color; selection groups stop at their ends (see KEYBOARD.md).
- Every token appears in exactly one group.
- Export describes every registered token.
- An example app pack (tokens, a surface, theme values, a branded theme, a rule) merges without
  touching core values, and its themes pass the validator.

## Localization

`LumenUI/Resources/Localizable.xcstrings` owns Lumen’s interface text, with English as the
source language and module-bundle lookups. App-supplied strings keep their existing API and
bundle semantics. Pseudo-localization, a layout test mode that pads Lumen's text, is off by
default. Through the `LumenLocalizationChecks` SPI, `LumenConformance.truncation` and `.overflow`
take `pseudoLocale: true`, which pads Lumen's text with accented letters to at least 1.3 times its
length and lays the view out right to left. Launching with `LUMEN_PSEUDO_LOCALE=1` pads the text for
the whole process, built-in names included. This mode does not translate app content, and each check
restores the previous setting.
