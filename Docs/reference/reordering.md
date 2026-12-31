# Reordering on macOS 27

Package.swift requires macOS 27.4, so Lumen uses SwiftUI's reorder APIs directly, without
availability branches.

## What reorders

| Component | Drag behavior | How the change is reported |
|---|---|---|
| `LumenDocumentTabBar` | Reorders tabs; accepts tabs dropped from another bar, on a tab or at the end | `LumenTabActions.dropTab`, or the workspace layout in its editor panes |
| `LumenSidebarSwitcher` | Reorders panes and accepts pane drops before a visible item or at the end; its context menu moves left or right | The optional encoded arrangement binding (`LumenToolLayout`) |
| `LumenSidebarPaneGrid` | Reorders its tiles; a tile can be dragged onto the dock | The encoded arrangement binding |
| `LumenTable`, `LumenOutline`, `LumenSourceList` | With `onMove(_:)`, rows go to another place, in an outline into other groups and in a source list into other sections | The action gets a `LumenListMove`; the app changes its data |
| `LumenListEditor` | No drag reorder | |
| `LumenChecklistTree` | No drag reorder | |
| `LumenPanelDeckControls` | No drag reorder | |
| `LumenThemeGallery` | No drag reorder; imports dropped JSON files | |

## How it works

Each reorderable collection uses `reorderContainer(for:isEnabled:move:)` on its container and
`reorderable()` on its `ForEach`. The native placeholder shows where the item will go, and changes use
`metrics.motion.fastCurve` through `LumenMotion`. Stable IDs resolve the move; dropping an item on
itself, next to where it already is, or with an unknown ID does nothing. Multi-item moves keep the
collection's order.

- Between two groups of an outline there is one gap for several places: after the last row of the group, or after
  the group itself. Straight down, a row of that group stays in it, and any
  other goes to the level of the row below the gap. Each indentation that the
  pointer moves to the side takes it one level in or out, within what the gap has. A line at the gap starts where
  the row's icon or name will be, at the level that the drop will take, and follows the pointer.
- Document tabs within one bar: native reorder, reported through `LumenTabActions.dropTab`, once for
  each moved tab. A bar without that callback doesn't reorder, except in the workspace layout's editor
  panes, which record the move in the layout.
- Sidebar pane grid: native reorder writes the arrangement binding and keeps hidden and docked state.
- Sidebar switcher: reorders visible panes while keeping hidden panes' places and the selection. It
  needs an arrangement binding.
- Grid to dock, and tabs between editor panes: these drag a `String` payload. `dragContainer` exports
  it, and the enclosing `dropDestination` takes the drop, using `DropSession.reorderDestination` for
  the insertion point. Separate regions don't share one reorder container.

Offscreen rendering leaves out the interactive container.
