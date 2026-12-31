# Lumen principles

Lumen makes Mac apps that behave exactly like Mac apps and still have character. The ideas come
from Panic's workspace (as reviewed by MacStories and noted by Daring Fireball) and from Simon Lou's
thesis on opinionated, expressive, Mac-assed design.

## 1. Compatible with macOS, drawn by Lumen

Lumen separates **behavior** (structure, hierarchy, interaction, system features) from **look**
(color, iconography, typography, shape, motion, microcopy). Behavior must match macOS. The look is
Lumen's, within the standard-element requirement below.
Standard macOS elements (tabs, tab bars, segmented pickers, selection highlights) conform to macOS 27.

| Must work as macOS does | Lumen draws it |
|---|---|
| Windows, the menu bar, context menus and submenus | Icon tiles and colored symbols inside those menus |
| Keyboard shortcuts (⌘N, ⌘, …) and how menus show them | Keycaps in Lumen's own panels (the command menu and launcher are panels, not menus) |
| A separate Settings window (⌘,), changes applied at once | Tiled category tabs and pane headers |
| Controls: keyboard operation, focus, help tags, light/dark, Increase Contrast, Reduce Motion | The controls themselves on Lumen surfaces: checkbox, radio, switch, pop-up, field, slider, mode switcher, tab view |
| Undo, selection, drag and drop, persistence | Selection, focus and motion in the theme's terms (§10) |
| Sidebar, inspector and toolbar hierarchy; key and inactive windows; show/hide shortcuts | Theme-driven chrome, a title bar that glows while active, toggles that draw their region |
| SF Symbols, their grid, weights and template behavior | Lumen glyphs for what SF Symbols lacks, built as custom SF Symbols |

A departure from Mac *behavior* costs people relearning, so Lumen doesn't make one. A departure
from the native *look* outside those standard elements is fine when it's better.

## 2. Expressive enough to create identity, restrained enough to stay legible

- **Color carries meaning first.** Status, evidence and kind colors mean one thing each. The hue
  family (`hue.*`) is for categories and navigation. Saturated color goes on small things (tiles,
  marks, dots); large surfaces stay calm.
- **Keep signifiers.** Interactive things look interactive: carrier shapes, clear focus, real
  contrast. Depth shows hierarchy (a menu above a window), not decoration.
- **Every color is checked.** Text, glyphs, focus rings and categories each have a contrast or
  distinctness rule. A theme that breaks one is told exactly what to fix.

## 3. Personality at the edges, density at the center

Working surfaces stay dense and quiet: the listing, the table, the editor. Personality belongs at
the edges: the welcome window, empty states, icon tiles, Settings. An editor stays plain; its
launcher can have an animated starfield.

## 4. Play is useful

Small delights that never get in the way: a tile with a soft top highlight, a menu that opens with
care, an empty state written by a person. Reduce Motion turns animation off. Increase Contrast
gets its own palettes in the standard theme; other themes fall back to their own values.

## 5. One system, many apps

- An app keeps Lumen's language, or brands it through themes, metrics and its own pack. It never
  forks components.
- Each app's purpose shapes its expression: an analysis tool and a journal should not look the same.
- Themes are data. People can share them, edit them, and check them with Lumen's validator.

## 6. Nothing is ever cut off

No window can be resized small enough to clip its content. SwiftUI centers content wider than its
space, cutting off both edges, so Lumen prevents it at the source:

- Every column declares the least width its content needs: the sidebar with
  `navigationSplitViewColumnWidth(min:)`, the inspector through `.lumenInspector`
  (`LumenLayout.inspectorColumn`), the content column with `.frame(minWidth:)`. A window's minimum
  width is the sum of its noncollapsing columns' minimums.
- Content adapts before it reaches its minimum: rows of controls fold (`ViewThatFits`), chips become
  a menu, grids reflow, previews scale down, tab strips scroll. Nothing is hidden to fit.
- Scrolling tab strips fade every edge with hidden content over 24 pt, leaving the overflow
  chevron outside the fade. An unfaded hard clip at a scroll edge is a hidden-truncation finding,
  even if the tab has a full title or is reachable through the overflow menu. No hidden content
  means no fade.
- Tests prove it: `LumenLayout.minimumWidth(of:)` measures the narrowest width a view lays out at,
  and each column's content must fit its minimum (`Tests/LumenCatalogTests`).
- Column overflow is checked too: content wider than its column is shifted, not truncated, so a
  truncation check alone misses it. Every Lumen column (inspector, workspace regions, split-view
  columns and panes, stacked panes, sheet content) reports it, and `LumenConformance.overflow`,
  `.truncation` and `.workspaceWindow` fail on it. Mark an app's own column with
  `.lumenColumnContent(_:)`; mark content inside an app's own scroll view, too.
- Narrow sizing is checked too: a split view sizing its columns measures content at a near-zero
  width, and text that wraps without truncating answers with its height wrapped a few letters per
  line, a minimum taller than the window. Wrap such
  text with `.lumenWrapsWithoutTruncating()`, never bare `.fixedSize(horizontal: false, vertical:
  true)`; `LumenConformance.narrowSizing` fails on a view that balloons when measured 1 pt wide.

Settings measures every category at its initial pane width and uses the tallest natural height,
including its header, sections and bottom inset, for the initial window size. The content height
has a 480 pt floor and a screen-visible-height cap with a margin (720 pt when no screen is
available); category changes do not resize the window, and taller panes scroll above a real bottom
inset. A host can supply its preferred size with `.lumenSettingsPreferredSize(_:)`; users can grow
the window through `.contentMinSize` resizing. Each pane classifies its own width as compact below
560 pt, regular from 560 through 820 pt, or wide above 820 pt. Rows stack their controls only when the label and control do not fit;
wide panes keep a shared readable measure of about 640 pt with balanced surrounding space.
Horizontal padding, section separation, grouped-control insets and row rhythm use metrics tokens,
with compact, regular and comfortable density remaining distinct.

Lumen’s strings are localizable; app strings are the app’s. Lumen resolves its own labels,
prompts and interface text from the LumenUI package string catalog. App-supplied strings
retain their existing API and bundle semantics. Longer text and right-to-left layouts must
meet the same sizing and overflow rules as English.

An app’s own `.xcstrings` cannot override the package bundle’s strings. Languages must be
added to Lumen’s package catalog and shipped in the Lumen version the app consumes. Apps
should report missing languages to Lumen.

### Proportion: text needs room inside its ground

Every bounded text ground follows one proportion contract: toolbar capsules and platters, pills,
chips, badges, buttons, fields, tiles, cards, selection highlights, banners, toasts, palette rows
and tabs. Measure the rendered text block's line boxes against its nearest bounded ground.

- On both vertical edges, inset is at least `max(4 pt, 0.3 × first line height)`.
  Text fills at most 65% of the ground height for one line and 72% for two lines.
- Each horizontal inset is at least the required vertical inset; capsule and pill ends also
  reserve at least half the ground height.
- Stacked lines have a gap of at least 1 pt at standard metrics. Negative spacing is forbidden, with
  the one exception below.
- Adjacent grounds are separated by at least the larger of their inner insets: outer spacing
  must never be tighter than inner spacing.
- If a fixed-height host cannot accommodate two lines with these insets, fill limits and gap,
  collapse to one line and move secondary text to help. Never compress the line spacing.
- The one exception is the compact toolbar identity (`LumenToolbarIdentity`): it keeps its name
  (13 pt) and its location (11 pt) in the toolbar's height by letting the two line boxes overlap by
  1 pt at standard metrics. The letters stay apart. The tall identity stacks its lines without an
  overlap.

Point minima and line gaps scale with resolved density and text metrics, as other layout tokens
do; the fill ratios remain constant. These rules apply to components and shared tokens, never
page-specific repairs. A size-class conflict must be resolved explicitly before changing a
control's established size. Rendered conformance must report the element, measured insets and
fill, and the violated rule; absence of measurement is not evidence of conformance.

## 7. Icons are sized by role and drawn to be read

- A pane's header tile sets the scale (`tileHeader`, `tileInspectorHeader`). A tile that is a whole
  control, such as a tool switcher, is the same size (`tileTool`). Section headers use
  `tileSection`. A tile beside its text is never under 16 pt.
- Unselected tiles keep their full color; the plate behind marks the selection. Fading a tile makes
  it read as smaller and disabled.
- Glyphs under 24 pt draw line work and solid marks only (`LumenGlyph.tintMinimumSize`).
- **A bare icon in a hue reads at 3:1 on what it sits on.** Draw it with
  `palette.symbolInk(_:on:)`, which keeps the hue and moves only its lightness, and only where it
  must: yellow darkens on white, and dark themes keep their colors. A tile's white glyph is not a bare
  icon.
- **Row icons share one column** (`iconSize.large` × 9/8, 18 pt), centered, so every title in a list starts at
  one edge whatever its glyph's width.
- **Icons and controls grow with the text size**, as control heights do: glyphs, tiles, switches,
  checkboxes, badges and slider thumbs. They never shrink below their normal size. Hero marks stand
  above their text and stay as they are. A glyph or label takes its
  font from `metrics`, never a bare system style such as `.caption`, which ignores the setting.
- **Drop shadows come only from `LumenElevation`** (floating menus, popovers). The app icon's
  artwork is the one exception. A glow is light, not depth: `lumenGlow(.hero)` behind a welcome
  tile, `.selection` on a selected graph node.
- **Tile backlight stays inside its strip.** Tile rows (the sidebar switcher, mode tiles) glow
  softly from their tiles, contained so the glow never crosses a hairline. No backlight in the
  toolbar or top bar, where it could only clip.
- Tiles report themselves when undersized for their role (`.lumenIconRole(.control)` marks an app's
  own), and `LumenConformance.iconScale` and `.workspaceWindow` fail on any report.
- An icon-only control keeps a full hit area, at least `minimumHitTarget` (24 pt) on each side.
  Mark it with `.lumenIconOnlyControl()` (Lumen's own are marked, as is every
  `LumenToolbarIconButtonStyle` button) and it reports itself when undersized. A titled button
  shown as an icon uses `.labelStyle(.iconOnly)`. A source scan of Lumen fails on an unmarked bare-icon
  `Button`; its allow-list holds only parts of a larger control whose hit area is the whole (a
  stepper's halves).

## 8. One surface per pane

A pane is one surface. Its column header, gutter, rulers and listing share the pane's background,
separated by hairlines, and a band (a section header, the current line, a selection) runs the
pane's full width. An inset band or a tinted gutter makes edges start at different x, and the
background steps like a staircase. `LumenConformance.surfaceSteps` renders a pane in a real
offscreen window and fails where two flat background colors meet at a vertical edge inside it
(color steps of 2 to 60). `headerHeight:` also fails a column header whose surface differs from the
pane's (opt-in: a full-width band of its own color is legal). Smooth gradients aren't detected.

**In dark, grounds step up as they nest.** A well (a field, a stat cell, a list box, a console
input) is lighter than the surface holding it: `bg.inset` is a step above the canvas,
`bg.insetRaised` a step above `bg.elevated`. Cards, popovers, sheets and menus apply
`.lumenRaisedGround()`, so the components inside take the raised well; apply it to a custom card.
Light is exempt. The validator's `LumenLiftRule` warns about a dark theme whose wells sit darker than
their ground.

## 9. One top bar row, on the window buttons' line

A workspace window's top bar is one compact row. **Every item sits on the window
buttons' center line**, with no empty title strip above and no band below. The bar is native:
`LumenWorkspaceWindow` and `.lumenTopBar` (`LumenTopBarPlacement.unified`, the default) hand their
content to the window's toolbar, and `.windowToolbarStyle(.unifiedCompact(showsTitle: false))` on
the scene makes AppKit size the band (40 pt on macOS 27), center the items, and handle clicks,
dragging and double-click. Lumen hides the toolbar's background, makes the title bar clear and draws its
glow behind it, also in a window that an app makes itself. Don't wrap toolbar items in stacks or padding
that shift them off the line. `.underTitleBar` keeps the older 44 pt SwiftUI bar under the buttons for an
app that isn't ready to move.

**The title bar is one color across the window**, over the sidebar too, in every theme and in active and
inactive windows. A sidebar never extends its own surface up into it. (A `NavigationSplitView`'s sidebar is
the system's to draw. In a window without `lumenPaletteRoot()` and `lumenWindowChrome()` nothing of Lumen's
colors the bar, and the sidebar's color goes up to the window's top.) The bar's glow reaches down into the
window only while the window is active, as the bar's own does.

**Nothing scrolls through the title.** Under a clear title bar, what scrolls up fades out in the 6 pt above
the bar's lower edge, in every kind of scroll view, and the column's own background stays. An app does
nothing for it. Only a page that takes the title bar's height for itself (`ignoresSafeArea` at the top) is
seen there, and has to keep its text clear of the title. Under a title bar with a background, macOS blurs
the content by itself.

**A title keeps at least 12 pt (`spacing.s5`) from what follows it**, however long it is. The bar adds
the gap, not the app.

Left to right:

1. **App mark** (20 pt tile; opens the launcher), a slash (`LumenToolbarDivider`).
2. **Project**: a 20 pt tile, a 13 pt semibold name and, under it, an 11 pt branch or location
   (`LumenToolbarIdentity`). A long one shortens in the middle; help has both in full. It opens the
   project's settings. Then a slash.
3. **Tasks**: build, run, stop (`LumenTaskCluster`, glyphs at the toolbar glyph size, optically
   matched), in full color: build in its hue, run green, stop red. Build and run stay colored but
   dimmed when they don't apply; stop is gray while nothing runs. Then the task configuration
   pop-up. (`LumenWorkspaceToolbar` arranges 1–3.)
4. **Status**, temporary: a slash and the activity capsule while work runs or just finished;
   nothing while idle (`LumenToolbarStatus`). It gives way first: it narrows to the room left and
   shows only its mark when its label wouldn't fit whole.
5. At the trailing edge, the **panel toggles** and **New Tab** (`LumenNewItemButton`). Never dropped.

Editor tabs and modes live in the content pane's own tab bar (`LumenContentTabBar`), on the pane's
surface (§8). `LumenConformance.workspaceWindow` checks the real window: the band starts at the
window's top edge with the buttons centered in it, the window has a toolbar, every item's center is
on the buttons' center line (±1 pt) and none reaches under the buttons, the leading group and the
panel toggles are never dropped (the status may give way), and no panel starts under the band.

**Adaptive window regions:** when space runs short, collapse the inspector first, then the sidebar;
content never collapses, and the window minimum is the content minimum. Restore automatically in
reverse order when space returns. Explicit toggle, menu or binding choices persist: an explicitly
hidden region never auto-restores; the region asked for last collapses after the other, but still
before content clips. Bound state is explicit, and resizing never overwrites intent. Otherwise
regions retain inspector-first order. Asking for a region shows it, whether with its toggle, its menu
command or the app turning it on: the other region makes room, and when the region and the content's
minimum still don't fit, the window widens. A window that can't widen (full screen, a narrow screen,
its own maximum) keeps what it shows, and the region appears once there is room. A region that goes
gives up the keyboard. Every window type with side regions uses this one rule (`LumenSideRegions`).

## 10. One look per role

**Selection** has five families, each with one look:

| Family | Look |
|---|---|
| Navigation lists and tables (source lists, sidebars, `LumenTable`) | Quiet: `bg.selected` (inactive: `bg.selectedInactive`); in a sidebar, `sidebar.rowSelected` (inactive: `sidebar.rowSelectedInactive`), which fall back to them. Outside Settings, selected sidebar titles are semi-bold in active and inactive windows; reserve their semi-bold width so selection never shifts text. Subtitles and count badges keep their normal weight |
| Menus, pickers, command results, completion, master-detail lists, history rows, collections and filter chips | Filled: `accent.filled` under `accent.filledForeground` (white); rows inset with `radius.sm` |
| Tabs and segmented pickers (document and panel tabs, mode switchers, tabbed boxes, palette scopes) | Shared continuous rounded chrome: a `bg.elevated` plate with a `border.subtle` hairline, and `bg.hover` for hover. Document tabs sit on the window's own background, so their plate takes a `border.default` edge and their hover is `bg.inset`. Segmented controls and pill mode switchers sit in a `bg.inset` well with a `border.default` hairline (`LumenTabWell`), and their selected plate takes a `border.default` hairline (plus a faint accent tint in dark), so the selection reads against the track in every theme; optional document accent stays a subtle pill tint. `radius.md` scales with control height; inactive windows dim the chrome |
| Tool tiles | A plate behind the selected item |
| Code rows (listings, hex) | A full-width band with an accent bar |

Sidebar hit areas and scroll regions reach the window and column edges on macOS 27. Visible row selections remain inset, in a `radius.sm` continuous rectangle; padding belongs inside the full-width hit area.

**One filled-accent look.** Every filled accent shape (primary buttons, checked checkboxes and
radios, a switch that's on, selected chips, filled selections) uses `accent.filled` with white text
and glyphs: in dark a deep tone of the accent. The bright `accent` is for lines, glyphs, links,
tints and focus only, never a fill under dark text. Keycaps on a filled row turn to light outlines.

**One-line controls are 24 pt** (`metrics.layout.controlHeight`) with 13 pt text
(`typography.body`): text, search, combo, number, address, find, command and filter fields,
pop-ups, pull-downs, push buttons, and the pill switcher overall. Toolbar icon buttons stay 28 pt.
A `TextField` in Lumen takes its style from `lumenFieldStyle(_:)`, right behind the field: SwiftUI can give a
one-line field another font's height, and this keeps it at its own.

**Search and filter fields are pills; fields that hold a value are rounded rectangles** (`radius.sm`).
The shape says whether typing narrows what is shown or changes what is stored.

**A pop-up lines up with the words around it by its title.** Its arrows and any leading glyph don't set
its text baseline.

**List boxes:** tables, editable lists and the list of a master-detail share one box
(`lumenChrome(.listBox)`): `bg.elevated`, `radius.md`, a `border.default` hairline, and the one
disabled fade. Cards keep `radius.lg` and `border.subtle`.

**Chips:** badges, pills, tags and every in-component chip share one spec: captionEmphasized in a
`radius.sm` continuous rect, `s3` across and `s1` above and below.

**Labels:** section group labels and table column headers share one uppercase, tracked small style
(`typography.sectionLabel`, one tracking, `fg.tertiary` or the surface's secondary foreground).
Tile sections keep Title Case titles. Tags and badges are sentence case.

**Status glyphs:** error and danger are an xmark in an octagon (`xmark.octagon.fill`, in
`status.danger`: error states, console and debugger markers, status chips, banners), warning a
triangle (`exclamationmark.triangle.fill`, in `status.warning`).

**Boolean switches use `LumenSwitch`.** The system switch (`Toggle` with the default style) measures 1.28:1 in dark and 1.24:1 in light against its surround, below the 3:1 non-text contrast bar; `LumenSwitch` measures 3.51:1. Use `LumenSwitch` for every boolean in a Lumen window. A native switch is acceptable only where the system owns the control (a system sheet or panel Lumen does not draw).

## 11. Glass

macOS 27 draws the system's chrome in Liquid Glass. Lumen treats glass as both a look and a
behavior (§1): Reduce Transparency, Increase Contrast and the transparency slider govern it. The
policy is [GLASS.md](GLASS.md); this is its summary.

- **Two layers.** Only the navigation layer (the window toolbar's background, the unified top bar's
  band, the sidebar edge, floating palettes, toasts, popovers) may use system glass. Today the ⌘K
  command palette and toasts do; popovers are the system's own; the toolbar's band is a flat
  `toolbar.background`. The content layer (lists, tables, cards, editors, inspectors, sheets,
  settings panes, status bars, menus) never uses glass.
- **No glass on glass.** One glass surface along any line of sight: the palette is one glass sheet
  with opaque rows; a popover over it is the system's popover and Lumen adds none.
- **Tint only primary actions.** Glass carries the palette's foreground; the accent goes on the one
  primary action in a bar or palette, as it does in `.drawn`.
- **Contrast is measured against the opaque fallback.** Every foreground on a glass surface meets
  its rule against the token the drawn chrome paints there (`toolbar.background`,
  `menu.background`, `sidebar.background`). The blur may add legibility, never supply it, so
  Reduce Transparency and the slider can only make a surface more readable.
- **Glass is the default from 1.0.** `LumenChromeStyle.glass` is the default;
  goldens, the validator and the Catalog's pages are recorded in `.drawn`, which `.glass` resolves
  to in offscreen renders. An app opts out per store (`LumenStoreConfiguration.chromeStyle`) or per
  subtree (`.lumenChromeStyle(.drawn)`); `.glass` draws as `.drawn` under Reduce Transparency and
  in offscreen renders, and changes no token, metric, keyboard behavior, focus or selection.
- **One style in an app, no switch.** An app picks its chrome style in code; no window offers a
  person a Drawn/Glass switch.
- **Every toolbar button is an app icon.** Each top-bar button is drawn as one app-icon unit
  (`LumenToolbarIcon`): the glyph centered on its own continuous-corner rounded square in app-icon
  proportions, with face, light, rim, shadow and glyph in a single vector drawing that scales
  cleanly, lifted off the bar by a subtle elevation so it reads as a physical clickable button.
  Hover raises it and press settles it. The rounded square belongs to the icon; it is never a
  plate layered behind a glyph, glass or the system toolbar platter. See
  [GLASS.md](GLASS.md#toolbar-icons).

## 12. A window component ships as a whole window

A settings window, workspace or other component intended to be a window's root owns its chrome:
toolbar style and items, sidebar list style, palette surfaces, title placement and frame. If a
native behavior can only be configured on the Scene, Lumen supplies a companion Scene helper and
the integration example includes it. An app supplies its content and state; it must not need to rebuild
the root from tiles, rows and headers to obtain the intended window.

**A window component owns the native window geometry.** Toolbar height, history button size,
window title placement, window sizing and scene tint remain coherent with sparse and populated
content in both `.drawn` and `.glass` chrome. The Catalog demonstrates these properties in
real windows as well as component previews.

**Settings has one chrome title rule.** The selected category is the native navigation title beside
the Back/Forward group. Never add another category title as a toolbar item or leave it floating
alone in an empty band. The pane retains its own tile, title and summary: that header introduces
the content, while the navigation title identifies the current destination. Back and Forward have
matching control sizes. The sidebar is always visible, so the actual native toolbar has no
sidebar-toggle item, no labeled “Sidebar” item and no principal “Settings” text. Measure
the combined titlebar/toolbar height against the system's unified-style reference; a compact-style
modifier alone is not proof of compact geometry.

Settings windows follow the system Settings composition: one unified toolbar row, native detail
chrome without a glow or forced toolbar band, and a full-height native sidebar with search below
the traffic lights. Category rows use regular body labels, 20 pt tiles and a 32 pt rhythm; active
selection uses the filled accent with white text, inactive selection a muted ground with primary
text. Grouped forms keep one leading label and trailing control per row; descriptions are captions,
monospacing belongs to values, empty sections show explanatory text and actions align trailing.

All the palette roots in a window, app-built ones too, share one owner of its title bar and one of how
small it can get. Preference and expanded toolbar styles normalize to unified while preserving visible
content height and the top edge; full-size content lets sidebars reach the top.

**What is the app's stays the app's.** Lumen sets up windows with a title bar. A sheet, a popover or a
panel without one belongs to whoever presents it. An app's own toolbar items keep their priority. What
the app sets on the window, before or later, stands unless a root needs something else, and the window
returns to it when the last root leaves. Its minimum size is one of those: the larger of the app's and
what the content needs holds, up to what the display shows, and the app's comes back once the content
needs less.

An app with an intentional expanded toolbar can opt out with `lumenPreservesExpandedToolbar(true)`
outside its palette root; Settings windows ignore the opt-out and stay unified. Settings scenes
and scaffold markers suppress the workspace glow; the
rendered audit reports two-row chrome, settings paint and settings roots missing the scaffold.

### Why the stock root owns the window

Tiles, header and rows alone don't make a Settings window. It also needs an explicit sidebar list
style and surfaces, a search prompt, selection history, a balanced split, a stable frame and scene
chrome and tint. A scaled preview can't show that any of these is missing, and rows that read the
search query only through an internal key can't be reused without copying behavior.

The stock scaffold and its Scene helper provide all of these, as the Catalog's Settings window
shows. A window composed again from the parts can keep the system's sidebar toggle, a second title
and a tall band. Toolbar ownership and removal scope must be established from a real window's
items and geometry, not from source modifiers. Two sparse categories must use a proportionate stable
content height, and trailing row controls stay within a bounded measure.

## Checklist for a new component

1. Which Mac behavior does it touch? Match it (keyboard, focus, menus, appearance).
2. How does it look? Express that only through tokens (`LumenToken`) and metrics
   (`LumenMetrics`), so every app and theme can restyle it, and in the role's look (§10).
3. Which colors carry text or meaning? Give each one a contrast or distinctness rule.
4. Does it read in light, dark, Increase Contrast and Reduce Motion?
5. Add a golden image (or a Catalog page, for native controls that can't render offscreen). A window
   root also requires real Catalog window captures and live-window checks (§12).
6. What's the narrowest it can be? Make it adapt down to that width, and test it with
   `LumenLayout.minimumWidth(of:)`.
7. Does it draw a ground? Then it is content and never glass, unless [GLASS.md](GLASS.md) lists
   it in the navigation layer; only there does it read `\.lumenResolvedChromeStyle` (§11).
8. Does it wrap an app's view? Keep that view in one branch whatever the motion, scale or theme
   policy, never override an app's own setting with `false`, and test a policy flip in one host.

### Hero and welcome actions

`LumenBarAction` describes a compact action:
optional glyph, enabled state, help and an accessibility identifier. A hero supplies its primary
and secondary placement. `LumenWelcomeAction` describes a welcome tile: subtitle, hue, keyboard
shortcut and primary emphasis, with a main-actor action. These are distinct capabilities, not
interchangeable aliases. Reusing their visual parts does not require replacing either public model.

Any common action model must specify enabled state, help, accessibility identifiers, shortcuts,
subtitles and actor isolation for both presentations. Preserve existing initializer signatures and
call-site inference during any migration; do not replace the hero initializer in a polish release.

**Superseded in 1.0 (2026-11-06).** The unification that last paragraph asked for shipped as one
`LumenAction` with a `Role` (`.bar`, `.welcome`, `.hero`). It carries every field both models had:
title, subtitle, glyph, hue, shortcut, primary emphasis, enabled state, help, an accessibility
identifier and a main-actor action. Both existing initializer shapes still compile, and
`LumenBarAction` and `LumenWelcomeAction` remain as aliases of `LumenAction`, so call sites keep
their inference. The hero initializer is unchanged.
