# Rich text, tables and outlines

## Selecting several rows

Pass `selection: Binding<Set<Row.ID>>` instead of `Binding<Row.ID?>`. Clicks then do what they do in the
system's own tables:

- A click selects its row alone, ⌘-click adds a row or takes it out, ⇧-click selects the range from the last
  row clicked. A click below the rows selects nothing.
- Neighbouring selected rows are drawn as one block.
- In the footer, − is on while a selected row is in the table, and the pencil while exactly one is selected.
- The selection may hold ids of rows that aren't there, for example while a filter hides them. The table
  leaves them alone until the next click, and never passes them on.

## Opening rows and the row menu

`onOpen(_:)` runs on a double-click, and `rowMenu(_:)` gives rows a menu for a right-click or a Control-click.
Both work with one selected row or several, and both get a set of ids: every selected row when the clicked one
is among them, and otherwise the clicked row alone.

```swift
LumenTable(files, selection: $selection, columns: columns)
    .onOpen { open($0) }
    .rowMenu { files in
        Button("Open") { open(files) }
        Button("Move to Trash", role: .destructive) { trash(files) }
    }
```

A right-click on a row that isn't selected selects it, so the menu's rows are the ones marked. The menu is
built when it opens. A button or another control in a cell keeps its own clicks. With `onOpen(_:)`, a click on
one of several selected rows takes the others out of the selection a moment later, once it can't be the first
half of a double-click any more.

## Moving rows

With `onMove(_:)` people drag rows to another place, several at a time when they are selected; all of them lift, with their number. The app moves
them in its data. A table hands on what `Array.move` takes; an outline a `LumenListMove`, with the rows, the
group they go into and the row they go in front of:

```swift
LumenTable(tracks, selection: $selection, columns: columns)
    .onMove { tracks.move(fromOffsets: $0, toOffset: $1) }

LumenOutline(book, children: \.parts, expanded: $expanded, selection: $selection) { LumenListRow($0.title) }
    .onMove { book = $0.applied(to: book, children: \.parts) }
```

- A group takes along what is in it, and never goes into itself.
- Rows go into open groups. Dropped below the last row of a group, that group's own rows stay in it; others go
  behind the group.
- Rows sorted by a header can't be dragged: the order says where they go.
- `LumenSourceList` has `onMove(_:)` too. The move's `group` is the section's id, so give sections ids of their own.
- The ids have to be `Sendable`.

`rowSwipeActions(edge:allowsFullSwipe:_:)`, on the same three, puts buttons under a swipe with two fingers over a
row. Offer what they do in the row's menu as well, for people without a trackpad.

```swift
LumenTable(tracks, selection: $selection, columns: columns)
    .rowSwipeActions { track in Button("Remove", role: .destructive) { remove(track) } }
```

## Outlines

`LumenOutline` shows items inside items. It takes the top items, the key path of an item's own items, the ids
of the open groups and the selection:

```swift
LumenOutline(folders, children: \.contents, expanded: $expanded, selection: $selection, columns: [
    .text("Name") { $0.name }, .text("Size", width: 80, alignment: .trailing) { $0.size },
])
```

- `nil` children make a row that stands alone; an empty list makes a group with nothing in it yet.
- With `columns:` it is a table: sorting, column widths, height, footer, `onOpen(_:)` and `rowMenu(_:)` are the
  table's. The app sorts the items inside each group. The first column shows the levels and is always leading.
- Without columns, `row:` draws each item, best with `LumenListRow`, which takes its selection and its place from
  the outline. Such an outline scrolls by itself, except in a `LumenStackedSidebar`, whose panes scroll. Pass
  `context: .sidebar` for one that is a window's sidebar.
- A click on a chevron opens or closes its group and leaves the selection alone. With ⌥ it does so for every group inside too.
  Without `onOpen(_:)`, a double-click on a group does the same as its chevron.
- Closing a group takes its rows out of the selection; when nothing is left of it, the group is selected. When the
  app changes `expanded`, the selection stays as it is.
- Closed groups aren't looked into, and only visible rows are drawn. An item that comes up twice, or inside
  itself, is shown the first time only.
- Levels indent by `LumenMetrics.Layout.outlineIndent`; from the ninth on by less, so names keep their room.

## Table sorting

Mark sortable columns with `LumenTableColumn("Name") { … }.sortable()`. Pass a
`sortOrder: Binding<[LumenTableSort]>` to the table initializer. Each sort value contains
`column: String` (the column's ID) and `ascending: Bool`; it is Hashable and Sendable.

A column's ID is its title unless it has one of its own: `LumenTableColumn(id: "name", "Name") { … }`.
Give it one wherever the sort order or the widths are saved, since a renamed or translated title would
lose them. If they were already saved under the title, use that old title as the `id:`. Columns with
one title sort and resize separately; without an `id:` the second one is `Name#2`.

Lumen contains no comparator. The caller supplies rows in the desired order, for example by
sorting a computed rows property using the binding. Clicking a different sortable header promotes
it to the primary key ascending, retaining other keys as secondary keys; clicking the primary
again flips it. Each sorted column shows a quiet chevron. Unmarked headers remain inert.

Both `minHeight:` and `height:` initializers support sorting, optionally together with resizing.

## Column resizing

Pass `columnWidths: Binding<[String: CGFloat]>`, by column ID, with or without `sortOrder:`, to enable
header dividers. Widths are column content widths, excluding the table's outer padding and intercolumn gaps.
Drag a divider to resize the column on its left. The columns before that one keep the widths they have, so
the drag saves those too; the columns after it share what is left. When every column has its own width and
together they are narrower than the table, they start at its leading edge. The width is clamped to
`.minWidth(_:)` and the viewport width; when the minimum itself is wider than the viewport, the minimum wins. Double-click
restores the measured natural header/cell width, floored by the minimum, even for a column originally
created with a fixed width.

Explicit widths are caller state. Narrowing the table never rewrites them. Unbound columns retain
their fixed or natural/minimum widths, sharing surplus room; overflow scrolls horizontally with
headers and rows together. The outer viewport is measured separately from the scrolling content,
so a content width cannot drive the measurement that allocated it. Without a width binding,
columns that have no fixed width shrink by priority (`.priority(_:)`). Row selection is the quiet
navigation selection described in PRINCIPLES §10.

## Rich text

`LumenRichTextView(text: Binding<AttributedString>, maxHeight: CGFloat = 180)` hosts an `NSTextView`
on Lumen's field surface, with body typography resolved through the theme and app text scale,
palette text/selection colors, a focus ring and the standard disabled fade. Plain and semantic
bold/italic runs acquire the body font; explicit native font runs retain their formatting. Editing
round-trips Foundation/AppKit attributes in the binding. The view grows with its text to the text
area's `maxHeight`, then scrolls vertically. The optional bar adds its own height above that limit.

Use the separate `init(text:maxHeight:showsFormatBar:)` initializer for compact Bold, Italic,
Underline and Bulleted List buttons in `LumenPanelIconButtonStyle`. The list button opens
AppKit's standard list panel for bullets or numbering. The field remains the formatting target.

Add `TextEditingCommands()` and `TextFormattingCommands()` to the host scene's `.commands` for
system editing and Format menus. While the field is first responder, its native text view handles
⌘B/⌘I/⌘U before host menu and SwiftUI button shortcuts, using the same native formatting actions as
the compact bar. Attaching the first field installs a process-wide `NSWindow.performKeyEquivalent`
method replacement: it offers only these three shortcuts to a focused editable Lumen editor before
calling the original window implementation. Other events retain normal host routing. A host window
override that consumes the event without calling `super` can bypass this boundary. No event monitor
or application activation is used. AppKit owns undo. The text container follows the viewport
width, rewraps after text or attribute changes, and invalidates its measured height so the field grows
or scrolls after formatting as well as typing. The Catalog's Forms & Controls page demonstrates the
scene integration.
