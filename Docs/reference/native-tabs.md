# Native tab reference

## How it was measured, and limits

`swift Scripts/native-tabs-reference.swift <folder>` creates three titled `NSWindow` instances, sets `.preferred` tabbing, joins them with `addTabbedWindow`, and reads their real view geometry. The numbers below are from macOS 27.2. Light and dark appearances have identical geometry. `NSView.bitmapImageRepForCachingDisplay` / `cacheDisplay` render the frame view, with no screen capture, and the windows are never shown, key or main.

`cacheDisplay` does not fully compose the Liquid Glass surface, so the captured images are not a faithful native picture. The measurements use AppKit's actual frames and its public `NSGlassEffectView.cornerRadius`. No native pixel color, active-window appearance or pointer hover was measured.

## Measurements and translation

| Property | Native evidence | Lumen token mapping / limit |
| --- | --- | --- |
| Tab strip | `NSTabBar` height 28 pt; its title-bar accessory region is 36 pt with an 8 pt offset below the strip | `layout.tabHeight` (32 pt standard), with a tab plate `layout.controlHeight` (24 pt) tall inside it and at least `spacing.s1` above and below. |
| Strip horizontal inset | `NSTabBarTrackView` begins 8 pt from each edge of a 720 pt bar | `spacing.s4` = 8 pt |
| Inner track inset | Scroll/tab content starts (2,2) inside a 28 pt track | Document strips have no inset track. The panel picker's track pads its segments by `spacing.s1` = 2 pt |
| Tab height | All three `NSTabButton` frames are 24 pt high | `layout.controlHeight` = 24 pt standard |
| Gap | Tab x/width pairs (0,233), (234,233), (468,232): 1 pt between frames | Each document tab has `stroke.hairline` padding on each side, so 2 pt between plates; the panel picker uses `spacing.s1` |
| Corner radius | Each tab's public `NSGlassEffectView.cornerRadius` = 12 pt, half the 24 pt height | `min(radius.pill, standard control height / 2)`, scaled with the control height. Continuous corners, or true round ends at full radius. AppKit does not expose the glass curve style through public API. |
| Selected fill/stroke | Native `NSGlassEffectView`, style `.regular`; compositing incomplete in cached bitmap | A `bg.elevated` plate with a `border.default` edge in document strips and `border.subtle` in the panel picker, and a subtle accent tint when a tab has an accent. No native color or stroke opacity is claimed. |
| Hover fill | Not measured | `bg.inset` with the `border.default` edge in document strips; `bg.hover` with the hover-opacity metric in the panel picker |
| Close slot | Leading button frame (5,4,16,16) in every tab; balancing trailing spacer also 16 pt | A leading slot of `layout.minimumHitTarget`; no trailing balancing slot |
| Close hover / edited dot | Not drawn in the hidden-window bitmap | A hover-only close button with a circular hover background; the edited dot shares its slot |
| Separators | Separator at x233 next to the selected first tab is hidden; separator at x467 between two unselected tabs is visible | Lumen draws no separators between tabs. Native AppKit is separator-free only next to the selected tab. |
| Title alignment | Native tab label `NSTextField.alignment = .center`; leading close and trailing spacer balance the title | The title follows the close slot and icon, leading-aligned, and truncates in the middle |
| Inactive window | Native labels are dimmed; the exact ratio was not measured | In an inactive window or an unfocused pane, the plate draws at `layout.hoverOpacity` and the content at `layout.pressedOpacity` |
| Panel picker | AppKit `.rounded` `NSSegmentedControl`, three labels, fitting size 338.5 × 24 pt | The same selected and hover plate as tabs, with segments `layout.controlHeight` tall |

The script writes the raw frames, in `native-tabs-geometry.txt`, and its captures into the folder it is given.

## Apple guidance and SDK references

Apple's current [Tab views HIG](https://developer.apple.com/design/human-interface-guidelines/tab-views) describes related, mutually exclusive content panes and recommends margins around the tab view. This supports the inset content/panel picker design. Apple's [Tab bars HIG](https://developer.apple.com/design/human-interface-guidelines/tab-bars), updated June 8, 2026, defines navigation among sections, emphasizes labels, and supplies no additional macOS geometry requirements. Neither page specifies numerical corner radii or inactive opacity; those values must not be attributed to the HIG.

The [AppKit addTabbedWindow documentation](https://developer.apple.com/documentation/appkit/nswindow/addtabbedwindow(_:ordered:)) and the macOS SDK declarations for `NSWindow`, `NSWindowTabGroup`, `NSView`, and `NSGlassEffectView` cover the public window-tabbing APIs and `NSGlassEffectView.cornerRadius`. Private class names in the raw geometry report are observed diagnostics only; implementation does not call private APIs.
