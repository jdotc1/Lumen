# Sidebar edges

All distances are points from the window's leading edge. The stock reference is a
`List(.sidebar)` in a `NavigationSplitView` with 60 rows, measured on macOS 27.2.

| Subject | Window | Sidebar / scroll region | Row / visible selection | Scroller |
|---|---|---|---|---|
| Stock SwiftUI | 1100 × 760 | x 0–240; scroll and clip view y 0–760 | Native row rect x 0–240, height 32; visible selection x 10–230 | x 223–240, width 17; y 0–708 |

The stock selection is inset and rounded. Lumen keeps an inset selection with a
continuous `radius.sm` shape.

## Component decisions

- `LumenSourceList`: each row's hit area spans the column, and the visible selection is
  inset by the window's native source-list inset. The scroll view spans the column.
- `LumenListRow`: sidebar titles reserve semi-bold width and draw semi-bold when
  selected, independently of window activity. Details and counts keep their fonts.
  Content rows do not change weight.
- `LumenStackedSidebar`: caller `LumenListRow`s inherit the sidebar row context and inset
  unless the caller supplies an explicit context.
- `LumenSettingsSidebarView`: scrolling and hit geometry are the native sidebar list's.
  Category titles stay regular weight, and the selection shape uses continuous corners.
- Icon and tool selections are a separate family (PRINCIPLES §10).
