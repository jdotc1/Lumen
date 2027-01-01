# Changelog

Lumen follows semantic versioning (see Docs/ARCHITECTURE.md › Versioning). Every release lists, for
the people moving an app's pin:

- **Breaking:** source changes an app must make.
- **Visual:** things that look or lay out differently with no code change (review snapshots, don't
  record them blind).
- **Validator:** new checks that run on an app's own themes and may flag them.
- **Added** and **Fixed.**

Apps pin exact commits; each release names its commit and tag.

## 2.1.3 (2026-12-31)

### Visual
- The Catalog's Overview no longer shows a banner about the running system.

### Fixed
- `Scripts/install-catalog.sh` strips the build folder's paths from the app, and installs nothing that still holds paths of
  the home folder.

## 2.1.2 (2026-12-31)

### Fixed
- The standard About panel's link goes to https://github.com/jdotc1/Lumen. Before, an app that set no `profileURL:` of its
  own linked to a page that no longer exists.

## 2.1.1 (2026-12-31)

### Added
- Lumen runs on macOS 27.0 and later again; 2.0.0 and 2.1.0 required 27.4. An app can lower its own minimum to 27.0.

### Fixed
- A right-click on one of several selected rows leaves them all selected, also where no menu opens.
- On macOS 27.0 to 27.2, a window's smallest size has room for its title bar again, whether or not SwiftUI counts it.
  2.0.0 left this out with those versions.
- The layout check no longer takes a star of the welcome window for text when it touches a window button.

## 2.1.0 (2026-12-31)

### Visual
- While a row is dragged in an outline, a line at the gap starts where the row's icon or name will be, at the level it will take.
- A drag of several selected rows in a table or an outline lifts all of them, with their number; before, only the row under the pointer. The lines between the rows that stay are all there meanwhile.
- The split top bar's trailing gutter and the space between Settings' Back and Forward follow the theme's spacing scale.
- Disabled `LumenSelectableText` fades by the layout's `disabledOpacity` (0.45 by default, before 0.55).

### Fixed
- A `LumenListRow` in a popover or a sheet opened from an outline row draws its own plate again.
- One drag in the color panel is one undo step in the theme editor.
- A theme editor that stays open after saving a new theme goes on from the saved theme.
- A theme saved from a seed is described by its seed, not as "Based on Seed theme."
- The rendered layout check no longer reports a list's separator lines as cut content.
- `LumenConformance.windowLayout` reports a finding in an active app instead of stopping the process.
- Two concurrency warnings in the date and time fields under strict checking.
- A long `LumenJobList` looks only at the jobs in sight when it scrolls.

## 2.0.1 (2026-12-31)

### Fixed
- A workspace window keeps its panel toggles in a narrow title bar and gives up the status first, also when the toolbar's
  items are installed after the window's content. Before, a window could open without that order until it was resized.

## 2.0.0 (2026-12-31)

### Breaking
- Lumen requires macOS 27.4. Package.swift says 27.3.99, the highest minimum that Xcode 27.3 accepts; an app sets the
  same number, or 27.4 where its Xcode takes it.
- The actions of `LumenItemCard`, `LumenRegisterGrid`, `LumenVariableRow`, `LumenVariableTree`, `LumenEmptyHero`,
  `LumenWelcomeView` and `LumenWelcomePanel` are optional, so a component can tell that it has none. Calls stay as
  they are; only code that keeps one of these initializers as a value names the optional type.
- `LumenSnapshot` is in `LumenConformance`. Tests that use it add `import LumenConformance`; an app itself no longer
  carries it.
- What the layout checks read from Lumen's views is no longer public: the preference keys and entries for columns,
  labels, bars, backlights and window regions (`LumenTruncationKey`, `LumenOverflowKey`, `LumenVisibleTextEntry`,
  `LumenLibraryLayoutEntry` and the like). An app marks its views with the modifiers, such as `lumenNeverTruncates(_:)`
  and `lumenReportsVisibleText`, and runs the checks in `LumenConformance`.

### Visual
- The glow under the title bar of a workspace window (`ambientWash`) tints a light window instead of adding light to
  it, which washed out icons, card borders and the line under the title bar. Dark windows keep the added light.
- The lines of an inspector reach the window's edge. They stopped 16 points short of it, and 8 points short of both
  edges in the detail column of `LumenLibraryWindow`.
- A listing row that draws its own marks (`lumenListingRow`) keeps 9 points free for them, so none covers the first
  character. An app that made this room itself can take its own inset out.
- The unit of a number field stands 6 points from the stepper, as a label does from its field. It stood 2 away.
- A `LumenSettingsRow` in a plain `Form` of a settings window reaches the form's edge. It ended at 480 points.
- In an inactive window the icon of a panel toggle that is on takes the toolbar's own ink instead of a grey
  accent, which was hard to see on its face. The face stays.
- Text that wraps without truncating stays on one line where its row has room for it. It used to take two
  lines beside an icon, a button or a spacer.
- Without an action from the app, some components are something to read and no longer a control: recent items, an
  item card and its Install button, register cards, breakpoint rows without details, and the chevrons of variables.
- The line between two adjustable table columns stands in the middle of the gap. It touched the end of a heading
  aligned to its column's trailing edge.
- A theme with `motion` set to `none` also stops an indeterminate progress ring and the stars of the welcome window.
- In a front window the icon of a panel toggle that is on is lighter in dark windows and darker in light ones where
  its accent was hard to see on its face: at least 3 to 1 in every built-in theme. It went down to 1.9.
- `LumenTokenField` with one line of tokens is as tall as the other fields. It was 12 points taller.
- A pinned document tab gets the room of its pin on top, so its title is cut no sooner than any other.
- Where `LumenSegmentedControl` is too narrow for its segments, it is a `LumenPopUp`, which marks the current choice.
  It was a menu in the accent color without a mark.

### Added
- `onMove(_:)` on `LumenTable`, `LumenOutline` and `LumenSourceList` lets people drag rows to another place, in an
  outline into other groups and in a source list into other sections (`LumenListMove`). Between two groups of an
  outline, the pointer going to the side chooses the level, so a row can go right below a group's last one.
- `lumenKeepsWindowFrame(_:)` is for an app that saves its windows' frames itself: setting up the title bar then never
  changes the frame that the app gave.
- `rowSwipeActions(edge:allowsFullSwipe:_:)` on the same three puts buttons under a swipe over a row.
- The theme gallery and `LumenThemeStore.importTheme(from:)` open files of design tokens (DTCG).
- `lumenFieldStyle(_:)` and `LumenFieldStyle` are public: a one-line text field that always has its own font's height.
- `LumenThemeStore.selectedTheme(for:)` is public: the theme chosen for a surface, for an app's own theme menu
  to mark. `theme(for:)` is the one drawn, which is another while an open editor previews its changes.

### Fixed
- Text that scrolls up no longer runs through a window's title and toolbar. Beside a native sidebar Lumen makes the
  title bar clear, and macOS then showed the content behind it in full. It fades out there now, in every scroll
  view, form, list, table and text editor of a Lumen window, in Settings and in `LumenInspector`.
- A document tab strip that is too narrow for its tabs opens at the selected one. In a window still being laid out it
  could stay at the first. `LumenConsole` opens at its newest line in the same way.
- A window that AppKit reopens at the frame saved under its autosave name keeps that size. One with a toolbar could come
  back a little taller or shorter each time it opened.
- A double-click in a list is timed by the mouse and not by when the app got to it, so a busy app no longer takes
  it for two clicks.
- A bottom panel that is asked for in a window too short for it reads as off in its toggle and the View menu, and
  turning it on makes the window taller where it can be.
- Closing a large group far above the visible rows of an outline without columns no longer builds thousands of rows
  on the way, which took seconds. Tables were affected in the same way after a change in the number of rows.
- "1 char" and "12 chars" in listings can be translated.
- A welcome window that an app builds itself has no strip of title bar across the top of its colors.
- Beside a native sidebar, `lumenWindowChrome()` colors the title bar as the theme says. The window's own gray, or white
  under a dark theme in a light window, showed there.
- The layout check no longer reports a star of the welcome window that drifts through the title bar.
- In a window with neither `lumenPaletteRoot()` nor `lumenWindowChrome()`, `lumenSidebarColumn()` and
  `lumenSidebarBackground()` color the sidebar up to the window's top again. Since 1.5.0 the system's gray showed in the
  title bar above it.
- A value in the code font starts where a plain value above or below it does. It stood about 2 points to the left.
- The input line of `LumenConsole` has no notches in its corners.
- A color well opens from its whole swatch at every text size, not only from 26 points in the middle.
- The layout check no longer reports a line between two columns that goes on through the title bar.

## 1.5.0 (2026-12-30)

### Added
- `LumenDateRangeField` edits a range of whole days: both days typed in one field, or picked from a
  month in its popover. The value is half open, so it contains every time on the last day.
- `LumenJobList` shows the app's jobs (`LumenJob`, `LumenJobState`) in one card: a mark for the
  state, the title, progress while work waits or runs, a line of detail or the whole error message,
  and cancel, retry and remove where the app gives those actions.
- `LumenRenderedAudit.textScaleDifferential(_:_:ratio:)` compares one window before and after a
  live text-scale change and reports text whose glyphs did not scale with `text-scale-uniformity`.
  It runs only when called.
- `lumenFixedTextSize()` declares text that keeps one size at every text scale. It changes neither
  layout nor drawing.
- `LumenMetrics.Typography.caption2`, for quiet detail beside other text. It grows with the text size.
- `Scene.lumenWorkspaceScene()` completes a `LumenWorkspaceWindow`'s scene: no title bar of its own, the
  compact toolbar band, and a window that stays wide enough for its content. The other window types
  already had such a helper.
- A component index: every public view, control style and modifier by what it is for, how to choose among
  similar ones, and code to copy, in `Docs/reference/components.md`. The Catalog has it as a page with a
  search field, and ⌘K finds each component by name (a period first shows only components). The examples are
  a test target, so they compile and draw, and a test fails when a public component has no entry.
- Everything known by its title can have an `id:` of its own: table columns, actions, task and sidebar
  actions, launch items, checkboxes, stats, status chips, menu sections, and the sections of master lists,
  source lists and variable lists. `LumenCollectionItem` has `groupID:` for its group, so two groups may
  share a name. Saved column widths, sort order and closed groups then survive a renamed or translated
  title. The title stays the default, so nothing changes without an `id:`, except where columns of one table
  share a title: the second is now `Name#2` in the sort order and the saved widths, the third `Name#3`. To
  keep what an app already saved, use the old title as the `id:`.
- `LumenRuleEditor` takes `fieldTitle:` and `comparisonTitle:`, so the rules an app stores need not hold the
  words on screen.
- `lumen-theme` takes `--parent <file>`, once for each file, so it can check, compare, export and import a
  theme whose parent is in another file. `validate` also finds a parent among the files it checks.
- Glyph packs: `LumenGlyph.register(bundle:manifest:)` registers a glyph family from a `glyphs.json`
  and symbol images in the bundle's asset catalog. The glyphs work wherever a built-in does. It is all
  or nothing and throws `LumenGlyphPackError`, which names the glyph and the problem. A manifest glyph
  may set `roleSizes`, which the icon-scale check enforces. See `Docs/reference/glyph-packs.md`.
- `Design/symbols/gen.py --check` says whether the generated symbols match their sources, without
  writing. The Catalog's Glyphs page lists a test pack registered through a manifest.
- `LumenTable` takes a `Set` as its selection: ⌘-click, ⇧-click and a click below the rows do what they do in
  the system's tables, and neighbouring selected rows are drawn as one block. `onOpen(_:)` runs on a double-click
  and `rowMenu(_:)` adds a right-click menu, also in tables that select one row.
- `LumenOutline`: groups inside groups, in a table's columns or as rows alone for a pane or a sidebar. It shares
  the table's selection, opening and menu, and is quick with thousands of rows. `LumenMetrics.Layout` has
  `outlineIndent` for its levels.
- `Scripts/reference-site.sh` builds the reference of all four libraries as one web site, from the comments
  in the code. A release builds it, and stops when a comment documents a parameter that doesn't exist.
- `Scripts/doc-names.py` fails when the README, a guide, a reference page or a comment in the code names
  something that isn't there: a type, a member, a parameter, a theme role, a file or a link. It also fails
  when the README offers something that the release it tells apps to use doesn't have, without saying so. It
  runs with the fast tests. `Docs/reference/README.md` now lists every page.

### Changed
- `tab.activeFill` and `tab.accentBar` are retired: Lumen stopped drawing them in an earlier release, and
  nothing said so. Their constants are deprecated. Reading one still gives a color, and themes that set
  them load without a warning. `LumenRegistry.tokens`, `specs` and `groups`, the theme editor, the token
  reference, new themes and the tokens of a DTCG export no longer list them; `retiredKeys` does. A
  document tab uses `bg.elevated` and `border.default`, as before.
- An unknown theme in `inherits` is reported as "inherits unknown theme …", with what would help.
- A debug build no longer checks its windows on its own. `LumenThemeStore.install` started an observer
  that captured each window and read its text after every resize, expose or focus change. Launch with
  `LUMEN_LAYOUT_AUDIT=1` to turn it on. Release builds never had it, and `LumenConformance` checks are
  unchanged.

### Visual
- The title bar is one color across the window in every theme. Utility, library, workspace and wizard
  windows drew a gray strip of sidebar over its leading end, and so did any `lumenSidebarBackground()`
  that reached the title bar. A `NavigationSplitView` still draws its own.
- In those windows' toolbars, what follows the title starts at least 12 pt after it. A long title used
  to touch the search field.
- Bare icons in a hue (file lists, search results, tabs, tool rows, the sidebar switcher, toolbar
  tasks) darken or lighten just enough to reach 3:1 on their background. In light themes yellow moves
  most, orange and green a little; dark themes keep their colors. Icon tiles are unchanged.
- File lists (`LumenChecklistTree`) center every icon in one 18 pt column, so names line up, and their
  rows follow the list density (26 pt at regular, was 24).
- Tables have the box editable lists have: an 8 pt corner (was 10) and a stronger `border.default` edge.
  Tables, editable lists and master-detail lists now fade when disabled.
- With larger text, icons, tiles, switches, checkboxes and slider thumbs grow too. Small captions that
  stayed at one size (tile names, property types, chips) grow with the rest. The normal size is unchanged.
  The Contrast themes set their text at 110%, so their icons and controls are 10% larger as well.
- `LumenTokenField` chips have even padding, and the entry after them has room and a quieter prompt.
- Pop-ups and pull-downs line up with the text beside them; they sat 2 pt low.
- `LumenHistogram` marks and labels both ends of its scale and separates its bars with a hairline.
- The command palette's highlight has the 6 pt corner other filled rows have.
- The glow below the title bar goes when the window is inactive, as the title bar's own does.
- In an inactive window, Lumen's panel toggles that are on keep a muted accent on their face and
  glyph. With a graphite or near-grey accent they take a lighter face. An on toolbar icon under an
  app's own `.lumenToolbarDimming()` greys as before and takes the lighter face. Off and disabled
  icons, other toolbar pieces and active windows look as before. Lumen's pieces dim themselves, so
  put `.lumenToolbarDimming()` on an app's own items only; around Lumen's toggles it removes their
  muted accent.
- Under a root tint (`lumenRoot(tint:)`, `lumenRootTint`), accent-family icon tiles (including
  `LumenMenuLabel` and Settings tab tiles) and the inks of accent-hued badges and pills now take the
  tinted accent, as the palette does. `LumenMenuLabel.makeMenuItem` and `LumenIconTile.image` have no
  view environment and keep the theme's accent. `hue.*` colors never change, and without a tint nothing changes.
- The workspace ambient wash (`LumenAmbientWash`, all styles) is no longer drawn over a split view an
  app nests inside the workspace's own split, such as a `NavigationSplitView` in the content column.
  Inner content draws clean, at its true colors; the window's own columns, title bar and toolbar keep
  the wash, and a workspace with no nested split renders exactly as before. Lumen finds nested splits
  itself, follows resizes, and declares the same holes to the rendered audit's
  contrast model.
- The tile symbol frame check measures the filled symbol a tile draws, so symbols whose outline reads
  as a frame but whose fill is solid (`folder`, `terminal`, `keyboard`, `rectangle`, `square`) are no
  longer treated as framed and grow from 52% to 64% of the tile.
- `LumenPanelBar`'s horizontal inset is the larger of its 8 pt inset and the window's page margin, so a
  bar placed at a window edge keeps its tile inside the margin; inside a pane it stays 8 pt.
- `LumenWorkspaceWindow` makes room when it is narrow, as the other window types do: the inspector goes
  first, then the sidebar, and both come back when there's room. The window's minimum width is its
  content's (`contentMinimumWidth`, 320 pt unless set). An app that added the side columns to its own
  minimum should take them out, or the window still can't get narrow. `panels` keeps what was asked
  for, so an app no longer needs to hide a panel by width itself.
- Asking for a side region shows it, in every window type, whether with its toggle, its menu item or
  the app turning it on. When both don't fit, the one asked for last stays and the other makes room;
  it used to be the trailing region that gave way every time. When the region and the content's
  minimum width don't fit together, the window widens, up to its screen and its own maximum. Where it
  can't, what shows stays, a toggle beeps, and the region appears once there's room. An app's own
  panel binding is still never written when a region steps aside.
- A side region that goes gives up the keyboard, so nobody types into a field they can't see. Its
  shortcuts keep working.
- A bottom panel (`lumenBottomPanel`) is built the first time it shows and kept from then on, so its
  content sees no `onDisappear` when the panel hides, and its state carries on. While hidden it's
  disabled and takes no room.
- `LumenPermissionsGrid` shows set-user-ID, set-group-ID and sticky in its octal value ("4755"), and
  `octal(_:)` and `mode(from:)` read and write them.
- `LumenLogFilterBar`'s stacked form keeps the hairline before Clear, and its source is a pop-up at
  its natural width when that fits.

### Fixed
- The arc of a `LumenProgressRing` without a value stays in its ring. When the layout moved as the ring appeared,
  the arc glided between the two places for as long as it turned.
- A window with a `LumenSourceList` comes to rest. The hidden view that measures the system's selection inset
  measured again at each layout and so caused the next one, which kept a processor core partly busy for as long as
  the window was open. It now measures once for a window and a width.
- `Scripts/api-check.sh` counts only the changes that an app can meet. A removed `package` declaration, which
  only Lumen's own modules can call, no longer stops a release.
- The rendered layout check no longer reports a row that ends at the edge of a list which scrolls on
  (`rendered-edge`). Whether it did depended on the row's letters.
- Two elements with one title are told apart. In a table both columns sorted and resized together; in a grid
  or menu the second one could run the first one's action; in the command palette and the completion list both
  were highlighted.
- A code value in a property row (`LumenPropertyRow`) no longer has an empty line under it at the widths where
  it only just fits on its lines.
- The dividers of tables, `LumenProportionalSplit`, `LumenSplitEditor` and `LumenStackedSidebar` stay under the
  pointer. They followed it at half the distance. In a table the columns before the dragged one also gave up
  room for it; now they keep their widths, which are saved in `columnWidths` with the dragged column's.
- A table whose columns are together narrower than the table starts them at its leading edge, and its rows,
  with their selection, span the table. It drew all of it in the middle.
- Two commands with one ID no longer take an app's other commands out of Shortcuts. Only that ID fails, and
  the Shortcut says why.
- A theme that inherits from one in another color space shows its parent's colors. They were taken over as
  bare numbers and shifted: a Display P3 theme on a built-in one was a little too vivid everywhere, and a
  color a component derives from another could mix both spaces.
- A system accent or a root tint keeps its color in a Display P3 theme.
- The theme editor can take a color already saved in a theme back to its inherited value.
- Saving, renaming, importing, duplicating and sharing a theme keep what Lumen doesn't know, such as the
  `$schema` line that code editors complete from. Saving in the theme editor writes only what was changed
  there, so an edit made meanwhile in another app stays.
- Several open theme editors no longer overwrite each other's preview: the one edited last shows, and
  closing it brings back the one before. The gallery goes on marking the selected theme while one previews,
  and an editor opened on what the window shows then starts from that theme, not from the preview.
- The theme editor starts in the look of its own window. It took the Mac's.
- A theme whose file was deleted or no longer loads says so when it's renamed, saved or moved to the Trash,
  instead of calling itself built in.
- Theme gallery cards of one row start at the same height, and what's below them starts where they do.
- A theme's name in the gallery wraps only where its card is full. The selected Ultraviolet read "Ultravio-let".
- A window can be made exactly as small as its content allows. Under a unified top bar it stopped one
  title bar too early on current macOS, and where something in the window kept moving it didn't stop at
  all. The limit follows content that comes to need more or less, a title bar that changes and a move
  to another display, and is never more than the display can show.
- A window whose content needs more room than its display has opens no larger than the display.
- A window grows each time its content needs more room, not only the first time, so content that needs
  more later isn't cut off. In full screen it waits until the window is back.
- An app's own minimum window size holds where it is larger than what the content needs, and comes back
  once the content needs less. Lumen put its number in its place for good, and an app that read the
  minimum and changed one side of it took Lumen's other side for its own. (SwiftUI itself resets a window's
  minimum and maximum where its hosting view is the window's content view.)
- An app's own toolbar items keep the priority it gave them (`visibilityPriority`). A unified top bar
  gave the window's other items the highest, so an item meant to go first in a narrow window stayed.
- What an app sets on a window's title bar while a Lumen root is in it (transparency, toolbar style,
  full-size content) stands, unless a root needs something else, and is what the window returns to.
- An app can take a window's title bar away for a while. Until it has one again the window is the app's
  alone, and then it's back where it was, at its size. A window with a toolbar lost its whole height when
  its title bar went. macOS drops the toolbar along with the title bar: an app that wants it back keeps
  `window.toolbar` and sets it again.
- A sheet, a popover or a panel without a title bar keeps its own title bar settings and size when it
  holds a Lumen root or the Settings scaffold. Lumen set it up like a window.
- A window made without full-size content keeps its frame when a Lumen root goes into it. It lost the
  height of its title bar, and one that reopens at its last frame lost it again each time.
- A workspace in a window that an app makes itself has Lumen's title bar. The system's own covered it while
  the sidebar was hidden, and always above a top bar in a row of its own (`.underTitleBar`).
- No line is left along the edge of a window where a side region or a workspace's bottom panel is
  hidden, and the content reaches that edge. The split view drew its divider there, in every window type.
- Lumen roots side by side in one window share one setup, so one that leaves no longer undoes the
  window for the others.
- A window follows a split view or a sidebar that comes or goes, at the end of an animation too. The title
  bar of a workspace stayed clear once its sidebar had closed, the content sat 8 pt too high after a split
  view across the window had gone, and the ambient glow kept a hole where one inside a workspace had been.
- The top of a `NavigationSplitView` below a window's title bar is readable. macOS gave such a view a
  title bar strip of its own, which blurred and faded its first 52 points. A Lumen window that holds one
  now keeps its title bar clear, as it does for a sidebar; the title bar itself looks the same.
- A Lumen field has the height of its own text. SwiftUI could give it the height of a font used a
  moment before, most often when the text size changed, so its row was too tall or too short and its text
  sat off center or was cut off (macOS 27.4). A `TextField` that an app makes itself can still show it.
- Number fields, and `LumenSlider`'s, read what's typed the way the person's region writes it: "1,000"
  is a thousand in the US and one in Germany. Text that isn't a number in that region changes nothing;
  a comma could be read as a point, so "1,000" became 1. Separators a field shows itself never get in
  the way of adding or deleting a digit.
- Passing through a number, slider or permissions field writes nothing. It used to write back the
  rounded text, losing digits the field doesn't show, and permissions lost the bits above `0o777`. A
  step from a half-typed number starts from that number.
- Search results whose ranges lie outside their text no longer crash; those ranges are ignored.
- `LumenSourceList` shows its rows at once instead of waiting, blank, for a system measurement.
- Content in a sheet, wizard page, stacked pane or floating surface keeps its state and keyboard focus
  when it grows tall enough to scroll, and so does the log filter field when its bar is resized.
- `LumenShortcutRecorder` records only keys typed in its own window, and stops when the person clicks
  elsewhere or the window is no longer the key window.
- `LumenListEditor` shows and removes duplicate strings one at a time. It and `LumenTokenField` add
  what was typed when the person leaves the field. A duplicate stays in the list editor's field to be
  corrected, and Return selects the row that's already there.
- Command palettes that share a recents key no longer push out each other's recents. Typing only a
  scope's prefix keeps the category headings.
- `LumenLogConsole` forgets selected lines that are no longer in the log, so Copy never counts them.
- In an inactive window, a toolbar toggle that is on no longer reads as a darker grey than one that
  is off.
- A segmented picker whose labels use `lumenNeverTruncates`, `lumenBarItem` or `lumenFixedTextSize`
  keeps its own segments when another app reads the window through accessibility. It drew six
  segments for three choices.
- `lumen.` glyph names no longer draw blank in `LumenPageHeader`, `LumenToolbarIconMenu`, the step list
  of `LumenWizardWindow` and the action of `LumenStatusRow`. SF Symbol names draw as before.
- The README, the guides, the reference pages and the comments that Xcode shows were checked against the
  code and corrected. The README said that glass windows keep the system's sidebar button, for example;
  Lumen removes it.

### Validator
- A setting that is no theme field is reported, with the nearest one: always inside `metrics` (`typScale`),
  and at the top level when it nearly spells a field. Such settings did nothing, without a word.
- An Increase Contrast palette that never shows is reported only in a theme without a parent.
- The selected document tab is checked as it's drawn: its plate or its edge has to stand out from the
  strip. The two rules on `tab.activeFill` are gone, since nothing draws it.
- Contrast is measured on converted colors, so a Display P3 theme on an sRGB parent may pass or fail
  where it didn't.
- The rendered audit reads text that the recognizer left out. In a large, dark picture it can skip
  legible lines, so the text rules never saw them; an app's audit may newly report one.
- `LumenConformance`'s check for dropped toolbar items tells a top bar's items from an app's own, which
  it could take for the title or the panel toggles.
- New rule `rendered-text-contrast`, run by every rendered audit: text whose strongest strokes reach less
  than 1.5:1 against what is behind them is reported. Disabled and placeholder text is well above that.
  Text on glass is counted as unresolved, since the system picks its color outside the picture.
- `rendered-label-wrap` sees SwiftUI text only while accessibility is active in the audited process;
  otherwise only AppKit labels are judged. `LumenConformance` window checks do not turn accessibility
  on. A rendered capture now asks for text nodes before it draws, and with accessibility active that
  query can lay the window out again, which changes what every rule sees.
- New rule `rendered-label-wrap`, run by every rendered audit: a drawn string whose line breaks
  between two letters of an ordinary word is reported. Wraps between words, hyphenation,
  separators, character-wrapping fields, text views and scripts written without spaces pass. It can
  newly fail an app's audit where a label was squeezed into fragments.
- `LumenSnapshot` also fails a comparison with more than 8 separate clusters of strong pixel change
  (channel delta of 64 or more, at least 6 pixels each). Many small, dense changes, such as one band
  becoming per-item capsules, previously passed under the percent-of-pixels and densest-patch limits.
  An app's own goldens may newly fail where they had drifted; review those snapshots.

## 1.4.0 (2026-11-13)

### Visual
- Every top-bar button is an app icon (design review 2026-11, note 24): the glyph centered on its own
  continuous-corner rounded square in app-icon proportions, drawn as one vector unit with a subtle
  elevation off the bar. This covers `LumenToolbarIconButtonStyle` (and so `LumenTaskCluster`, the
  sidebar toggle and app toolbar buttons), `LumenPanelToggle`, the New Tab button and Settings' Back
  and Forward. Review toolbar snapshots; Settings' Back and Forward are still native `NSButton`s.
- `LumenToolbarGroup` and `LumenPanelToggles` no longer draw a capsule behind their buttons: each
  button is its own icon, and a group reads as a group by its tighter spacing.
- The rich-text format bar uses pane icon buttons (`LumenPanelIconButtonStyle`): it sits inside the
  field, not on the window's top bar.
- No window offers a Drawn/Glass chrome switch; the Catalog's toggle is gone. The `.drawn` fallback
  for Reduce Transparency and offscreen rendering is unchanged.
- Design review 2026-11 fixes (findings 1–4, 6–9, 12–22): the main sidebar's top rows are no longer
  hidden under a titlebar band, the text scale applies live, segmented controls and Settings panes
  share one selection and leading edge, chart y-axis ticks no longer read as minus signs, form rows
  align on their baselines, and RTL disclosure chevrons mirror.

- Bar labels keep their natural width in every Lumen bar (toolbar, editor bar, header strip, panel
  bar, status bar, tab strip, palette footer). When items don't fit they fall back to icon-only
  (keeping their help and accessibility label) or to an overflow menu; only free text (titles,
  paths, file names) yields, by truncating in the middle with the full text as help. Stats, register
  values and graph details no longer shrink; a stats card stacks instead. Counts and chips hold one
  natural-width line with roomier padding. The status bar, top bar, content tabs, palette scopes and
  footer gained compact and overflow tiers before scrolling. Review bar snapshots.
- A toolbar status that can't show its whole label shows its mark (with the label as help) instead
  of disappearing. `LumenActivityStatus` truncates its label down to its readable width, then shows
  its mark. `LumenCount` pills reserve half their height at each end, so they are slightly wider.
- Bar text that used to wrap in its last fallback (a breadcrumb activity, a stacked sidebar pane
  header) stays on one line and truncates in the middle, with the full text as help.
- Catalog and sample text use neutral names (a binary inspector demo, sample workspaces and paths).

### Validator
- New layout-audit rules: `bar-label-squeezed`, `bar-label-clipped`, `bar-free-text-mode`,
  `bar-yield-order` and `bar-pill-proportions` (padding at least the cap height, horizontal padding
  at least vertical), plus a native toolbar check that a visible item is never narrower than its
  fitting size. The rendered audit adds `rendered-bar-squeeze` (owned ink narrower than 0.96 of the
  natural text width). Lumen's own bar components report their items.

### Added
- `LumenFlowLayout` gains `alignsColumns:`, so wrapped lines share their columns; the 1.3
  initializer `init(spacing:lineSpacing:)` is kept.
- `LumenBarItemReport`, `LumenBarItemKey` and `.lumenBarItem(_:bar:role:mode:fontSize:pillInsets:)`:
  an app's own bar items report their natural and allocated size so the bar rules can check them.
- `LumenToolbarIcon`: the app-icon toolbar button drawing, for apps that build their own controls.
- `LumenToolbarIconMenu`: a toolbar pull-down drawn as a toolbar icon. A SwiftUI `Menu` in a toolbar
  becomes the system's menu item, which ignores button styles and draws a bare glyph with a chevron.
- `LumenMetadataRow`: a label and a selectable value that wraps at any character (hashes, paths,
  bundle IDs, long hex) and never truncates. It follows the Lumen text scale, mirrors in right-to-left
  layouts, lines up with `LumenPropertyRow`'s label column and keeps the exact string for copying.
- `LumenSelectableText`: read-only, selectable text for large content (reports, dumps), backed by a
  native text view with non-contiguous layout. `LumenTextHighlight` marks exact `NSRange` or
  `String.Index` ranges (`.match` on `accent.subtle`, `.current` with an accent underline), and
  `LumenTextReveal` scrolls a range into view. Ranges are clamped and never split a character. A
  `pages:` initializer and `offset(ofPage:in:separator:)` cover paged content.
- `View.lumenExactText(_:)`: text fields inside it keep exactly what is typed or pasted, for
  entitlement keys, identifiers and hex. Smart quotes and dashes, text replacement, spelling and
  grammar correction, link detection, completion, inline prediction, Writing Tools and smart
  insert/delete are all off. The shared field editor is restored when editing moves to another field.
- `.lumenRoot(tint:appearance:windowChrome:)` and `LumenRootAppearance`: an app with no
  `LumenThemeStore` sets the Lumen accent and light, dark or system appearance with one modifier at
  its root. Accent roles are derived from the tint with the system accent's contrast rules.
  `\.lumenRootTint`, `LumenThemeStore.resolvedPalette(tint:)` and `LumenPaletteKey.tint` expose the
  same to store-backed apps, which are unchanged when no tint is set. See
  `Docs/adoption/minimal-palette.md`.
- `LumenProportionalSplit`: a two-pane split (top over bottom, or side by side) whose panes keep
  their ratio as the window resizes. Its divider can be dragged, moved from the keyboard and adjusted
  with VoiceOver. Each pane has a minimum size, and the app persists the `ratio` binding with
  `@AppStorage` or `@SceneStorage`. See `Docs/reference/proportional-split.md`.

### Fixed
- `LumenStatusBar` fills its width again in its full and icon-only tiers, so a `Spacer` pushes
  trailing items to the trailing edge instead of centering the whole bar.
- `LumenComparisonHeader` keeps both side capsules at their natural width at the leading edge of
  their halves instead of stretching and centering them, and its secondary detail wraps to two caption
  lines before it truncates, instead of dropping out.
- `LumenHexDump` draws a selected byte run as one continuous band again; each selected byte had
  picked up a rounded shape of its own.
- The layout audit's content-bounds and ancestor-clip messages name the element's kind and frame.
- `LumenSelectableText` shows its find indicator only in a visible window; in an offscreen window
  it opened an overlay window of its own.
- `LumenStatusStrip` keeps its leading text at full width whenever the strip has room; the
  middle's spacer had taken that room, so the leading text vanished even in a wide pane. When
  narrow, the leading text still shortens first, before the chips fold.
- The rendered bar-squeeze check compares measured ink with the label's glyph ink, not its advance,
  so a short label such as a count is no longer reported as squeezed.
- The rendered text-geometry check treats text that recognition reads across adjacent segments of
  one native control (a segmented picker's labels and divider) as owned by that control, not as one
  segment's text crossing its boundary. The rendered-overlap check likewise treats a segmented
  control's bezel (one connected shape across its segments in dark mode) as owned by the control.
- The rendered truncation differential no longer reports two complete button labels that recognition
  merges at the larger layout when their recognition boxes overlap by a few points or a capsule edge
  between them reads as a lone bar glyph.

### Deprecated
- `lumenNeverTruncates(_:minimumScale:)`: keep labels at their natural size and use a compact or
  overflow presentation instead.

## 1.3.0 (2026-11-12)

### Visual
- Toolbar glass bubbles are gone in both chrome styles: `lumenToolbarPlatter(_:)` always hides the system platter, and `.lumenSidebarToggle(columnVisibility:)` always replaces the system toggle with the bare outline button. Command palette and toast glass are unchanged.

### Added
- `LumenSourceListItem.isEnabled` and `.enabled(_:)`: a source-list item can be shown but not selectable.
  `LumenSourceList` dims it, ignores clicks on it, and ↑, ↓, Home and End skip it. Existing items are enabled.
- `LumenDropZone.intrinsicHeight(_:)`: the zone at its content's height instead of filling the offered
  height, for a zone inside a stack or list. The default still fills.

### Fixed
- The rendered audit resolved a full-bleed pigment under the app-wide appearance, so a dark window's
  sidebar read as ink; it now resolves under the window's own appearance.
- The rendered audit now finds text or a control that is cut off by a window or clip edge, text that
  collides with an image or control that covers it, and light text on a dark background that the
  accurate OCR model alone missed. The Welcome starfield draws nothing in offscreen captures, so the
  audit measures layout rather than decorative stars.

## 1.2.0 (2026-11-12)

### Added
- `View.lumenEnvironmentDensityRoot()`: a density root that follows the store in `\.lumenStore`, for a
  window or subtree with a store of its own. Apply it before (inside) the palette root or
  `.environment(\.lumenStore, _)`; modifiers added later are outer, and the environment flows inward.
- `LumenThemeEditor(basedOn:editsInPlace:)`: an editor that edits in the environment's store at render
  time. A different store in the environment starts a fresh editing session.
- Doc comments on the palette and density roots state the ordering rule (a root reads only what is
  above it), and `LumenStoreConfiguration.defaultsSuiteName` documents the bundle-identifier case.

### Fixed
- **Settings:** the Back and Forward history buttons now announce distinct accessible names to
  VoiceOver and other accessibility clients (both read "Back" before).

## 1.1.1 (2026-11-12)

### Fixed
- **Debug builds no longer crash at launch on macOS 27.3.** The Debug-only layout-audit observer that
  `LumenThemeStore.install` starts read SwiftUI accessibility labels as `String`. SwiftUI can answer
  with an `NSAttributedString`, and the bridge raised an Objective-C exception inside a main-actor
  task. Any Debug build that installed a store could crash; Release builds do not run the observer.
  The window checks in `LumenConformance` share that audit code and read labels the same way now.
- `lumenPaletteRoot` no longer reports its content's zero-width (fully stacked) height as its minimum
  at every width, which made conformance overflow checks and `fittingSize` measure inspectors and page
  headers too tall. The root now floors and places its content at the minimum for the proposed width.
- **Settings:** windows always use one unified toolbar row, even without a palette root or
  `lumenSettingsScene()`, and `lumenPreservesExpandedToolbar(true)` does not change that. The category
  sidebar is always visible: there is no sidebar toggle, the divider cannot collapse it, and
  View > Toggle Sidebar cannot collapse it either, nor resize the window. Back/Forward hugs its two
  buttons. A pane wider than its 640 pt measure is centred in every width class, not only above 820 pt.
- `LumenMenuBarPanel` draws its text with the environment's palette, so a panel under a second
  store's `lumenPaletteRoot(store:)` uses that store's colors. The doc comments on `.lumen(_:)`,
  `Lumen.palette`, `Lumen.theme(for:)`, `lumenDensityRoot`, `LumenThemeEditor` and
  `LumenThemeGallery(store:)` now say that they read the active store and name the alternative.
- A `LumenStoreConfiguration.defaultsSuiteName` equal to the app's bundle identifier now resolves to
  the standard defaults, so apps no longer get Foundation's launch warning about using the app's own
  bundle identifier as an `NSUserDefaults` suite name. The Catalog follows the same rule.

### Visual
- Settings windows lose the sidebar toggle (the `lumen.settings.sidebar` toolbar item), put the
  history buttons and title at the leading edge of one toolbar row, and centre the pane when the
  window is wider than the pane's measure. Review the Settings snapshots; don't record them blind.

### Validator
- `LumenConformance.surfaceSteps` no longer reports a shape enclosed by one ground that is no larger
  than a row icon tile (`tileRowDetailed`, 26 pt at standard metrics) in either direction, so tile
  plates close to the ground, such as Midnight's, no longer need an exclusion. It reports fewer
  findings and no new ones.

## 1.1.0 (2026-11-12)

### Added
- **About-panel credit links:** `LumenAboutCredit(name:url:)`, with `credits: [LumenAboutCredit]`
  and an optional `creditsHeading:` on `LumenAboutPanel.options`, `LumenAboutPanel.show` and
  `LumenAboutCommands`. Each credit is its own line; one with a URL is a clickable link. The
  string `credits:` overloads are unchanged.

## 1.0.0 (2026-11-12)

### Breaking
This is the 1.0 bundle. It lists exactly these changes. `Scripts/api-check.sh` against
0.63.0 reports 13 digester findings in LumenUI and none in LumenTokens, LumenIntents or
LumenConformance; the findings below account for all of them.

- **One `LumenAction` with a `Role` (`.bar`, `.welcome`, `.hero`)** replaces the two action models.
  `LumenBarAction` and `LumenWelcomeAction` stay as aliases of it, and both initializer shapes still
  compile, so call sites need no change. `systemImage` is now optional on the type; code that read
  `LumenWelcomeAction.systemImage` as a non-optional `String` must unwrap it.
- **`LumenEmptyState` takes `link: LumenAction?`** in place of `actionTitle:`/`action:`, and
  `lumenInspectorEmptyState` follows the same shape. The deprecated `actionTitle:`/`action:`
  overloads are removed; pass `link: LumenAction("Title") { … }`.
- **`LumenItemCard` and `LumenDetailHeader` default to `.hueBlue`** instead of `.accent`. Pass
  `hue: .accent` for the previous look.
- **`Lumen.color(_:)` and `Lumen.nsColor(_:)` are removed.** Read the palette from
  `@Environment(\.lumenPalette)`, or `store.color(_:)` from a store you hold.
- **Removed deprecated members:** `LumenSettingsSidebarView.stableContentHeight`,
  `LumenSettingsSidebarView.windowMaxHeight` and `LumenToolbarStatus.init(_:idealWidth:minWidth:)`.
- **Theme `schemaVersion` 2 is the default write format.** A theme made in code, and every built-in
  theme in `builtin-themes.json`, now writes `"schemaVersion": 2`. A version-1 file you load keeps
  version 1 and round-trips byte for byte until you add metrics to it. Tools that insist on
  version 1 must accept 2.
- **Platform floor:** macOS 27 (D9), unchanged since 0.57; recorded here as the 1.0 floor.
- **`LumenConformance` static functions** stay as wrappers over the `LumenCheck` types, which run
  the same code; they are not removed in 1.0 (they stay in 1.0).

### Fixed
- `LumenBanner` wraps its message and drops its action to its own line when narrow, instead of
  exceeding the proposed width; `lumenWrapsWithoutTruncating(minimumMeasureWidth:)` lets a view
  choose its measuring floor.
- The `welcome-panel` goldens match the flat icon tiles every other golden already shows.
- Pill-shaped tab chrome draws true semicircular ends; a continuous full-radius corner flattens into a
  squircle on macOS 27.
- Rich-text format buttons are icon-only toolbar buttons with a tooltip and an accessibility title.
- Snapshots pin the icon appearance, so goldens no longer vary with the Mac's icon style setting.

### Known issues
- The live-window audit tests in `LumenAuditProductionCompositionTests` (sidebar wash, split sidebar,
  transparent helper divider, workspace band) report off-screen edge slivers on macOS 27. They fail
  identically on 0.63.0's parent commit, so they are not a regression; the render-based checks pass.

### Changed
- **Visual:** `LumenChromeStyle.glass` is now the default chrome style (`LumenStoreConfiguration.chromeStyle`, `LumenChromeStyle.resolve`, the Catalog's saved default). Apps that want the previous look set `chromeStyle: .drawn`. Offscreen renders and Reduce Transparency still draw `.drawn`, so goldens are unchanged.

## 0.63.0 (2026-11-05)

### Added
- Tests proving a Settings window hosted without `.lumenSettingsScene()` still gets one unified toolbar row with adjacent Back/Forward, plus gated proof renders and an audit test for two-row Settings chrome.
- Gated offscreen review gallery of current UI and documented text proportion guarantees for bounded grounds.
- English source string catalog for package-owned interface labels, prompts, help and default text.
- Headless pseudo-localization checks with expanded text and right-to-left layout.

### Changed
- Package interface text resolves from its module bundle; caller-supplied text keeps its existing behavior.
- Directional controls and workspace chrome follow leading and trailing layout.

### Fixed
- Mirror directional dragging, disclosure glyphs and overflow indicators in right-to-left interfaces.
- Preserve left-to-right ordering for source code, addresses and hexadecimal data.

## 0.62.2 (2026-11-04)

### Fixed
- Bottom panels scroll rigid content that exceeds their height while preserving panel state and nested scrolling.
- Let bottom panels resize to the height available above the content minimum.
- Apply fractional and absolute height caps on presentation while allowing subsequent dragging beyond them.

## 0.62.1 (2026-10-26)

### Fixed
- Keep native sidebar material full-height behind the titlebar across settings and window scaffolds.
- Use the accent focus ring across text, number, search and address fields; align Settings control wells and fills.
- Omit the native text ownership reporter during offscreen rendering while preserving live-window reporting.
- Refresh workspace goldens for the system icon tile appearance.

## 0.62.0 (2026-10-26)

- Settings windows match macOS System Settings with one unified toolbar row, a full-height sidebar, and accent selection.
- Shared window chrome guarantees consistent native geometry for app-built windows.
- Icon tiles follow the system icon appearance.
- Framed symbols use sizing that preserves their artwork within icon tiles.
- New settings form rows provide labeled text and numeric fields, status, empty states, and trailing actions.

## 0.61.0 (2026-10-24)

- Theme tokens, scoped stores, editable color and depth metrics, validated theme files, and command-line theme exchange.
- Consistent controls, rich text, tables, charts, source lists, inspectors, developer tools, and feedback surfaces.
- Workspace, document, utility, library, welcome, wizard, settings, and menu-bar window compositions with native macOS 27 chrome.
- Shared text scale, density, container-relative corners, window activity, and drawn or glass appearance.
- Layout conformance checks identify clipped text, overlapping content, insufficient margins, and drawing outside native boundaries. Offscreen test hosting preserves the embedding application's activation policy.
- The Catalog demonstrates components and complete sample windows using synthetic data.

## 0.60.0 (2026-10-23)

- Added application text scaling and density-aware control sizing.
- Added themed bar and line charts, histograms computed from observations, legends, and empty states.
- Added utility-window composition with responsive sidebars and inspectors, plus window-structure checks.

## 0.59.0 (2026-10-23)

- Added theme schema 2 with inherited metrics, depth, and configurable locks.
- Added theme editing with undo, contrast fixes, seed generation, DTCG exchange, CSS export, and command-line comparisons.
- Added window-owned toast notifications and searchable keyboard shortcuts.

## 0.58.0 (2026-10-23)

- Raised the minimum deployment target to macOS 27.
- Added complete settings-window composition, native activity handling, and container-relative corners.
- Added configurable native menu image visibility.

## 0.57.0 (2026-10-23)

- Added scoped theme stores, extensible conformance checks, and drawn or glass chrome.
- Improved toolbar sizing, sidebar toggles, and command-palette scrolling.
- Deprecated global color lookup in favor of the current environment or an explicit store.

## 0.56.2 (2026-10-18)

- Improved quiet-button sizing and hex-dump scrolling.
- Improved native split-view sizing on supported systems.

## 0.56.1 (2026-10-17)

- Corrected hidden-region appearance checks and accent derivation naming.

## 0.56.0 (2026-10-16)

- Added an optional maximum height for bottom panels.
- Improved inspector sizing during split-view measurement.
