# Window chrome guarantee

Apply `lumenPaletteRoot()` to every window root. The shared native bridge normalizes preference
and expanded toolbars to unified, preserves visible content height and the top edge, and enables
full-size content. Native styles already using one row remain unchanged. Every root in a window
shares one owner. What the app sets there, before or later, stands unless a root needs something
else, and the window returns to it when the last root leaves. Sheets, popovers and panels without a
title bar keep what their presenter gave them, and an app's own toolbar items keep their priority.

The title bar is clear where something has to show through it: a native sidebar, a navigation split view
under it, or the color of a `LumenTopBar` at the top of the window. Everywhere else it's as the app has it.

An app can take a window's title bar away for a while, to present something, say. Until it has one
again the window is the app's alone. Then Lumen sets it up as before, and it's back where it was, at its
size. macOS drops the window's toolbar along with its title bar, a `LumenTopBar` in it included, and doesn't
bring it back. An app that wants it back keeps it:

```swift
let toolbar = window.toolbar, style = window.styleMask
window.styleMask = .borderless
// Later:
window.styleMask = style
window.toolbar = toolbar
```

Use `Settings { LumenSettingsSidebarView(categories).lumenPaletteRoot() }.lumenSettingsScene()`
for settings. The scene marker also identifies a custom root as Settings, but the rendered audit
reports that it lacks the stock scaffold. Settings uses automatic native toolbar backgrounds;
workspace and document roots keep their configured glow. Native Settings scene identification
also reaches an app-built root that omits the helper.

An app intentionally using an expanded toolbar can add `.lumenPreservesExpandedToolbar(true)`
after `.lumenPaletteRoot()`. The Boolean can change without replacing app content. Full-height
content remains enabled, and the explicit exception is recorded by the layout audit. The opt-out
never applies to Settings windows: they always use one unified row, whether or not a sidebar is
visible.

A window that AppKit brings back at the frame saved under its autosave name keeps that frame. An app that
saves and sets frames itself adds `.lumenKeepsWindowFrame()` after `.lumenPaletteRoot()` to a window it has
given a saved frame. On a window's first opening leave it off (`false`): the content then keeps the height
it was made with.

Settings category labels remain regular weight. Active selection uses `accent.filled` and
`accent.filledForeground`; inactive selection uses `settings.rowSelectedInactive` with the primary
sidebar foreground. Themes can override the latter role; the standard dark value is `#32343A`.

## Icon appearance

`LumenIconTile` reads `AppleIconAppearanceTheme` from the global defaults domain and refreshes
when the system preference changes. It never writes that preference. Regular, Dark, Clear and
Tinted styles with Automatic, Light or Dark modes are parsed defensively; unknown values follow
the window appearance. Clear and Tinted currently use dark tiles, without system wallpaper tint
or clear compositing. Light icons use a solid hue and white glyph. Dark icons use a near-black
ground with a quiet rim and keep the vivid hue, lifting only enough to reach graphic contrast.

Symbols are measured once and cached by name. Ink spanning at least 75 percent of each edge in
a 12 percent bounding-box perimeter band, plus at most 35 percent ink in the three-raster-pixel
band immediately inside it, identifies framed artwork. The empty inner band distinguishes a frame
from a solid fill. Framed artwork reduces from 64 to 52 percent of the tile. Separate multi-mark grids are distinguished by clear internal
gutters on both axes. A DEBUG rendered finding recommends an unframed symbol when appropriate.

## Bottom-panel overflow

`.lumenBottomPanel(isPresented:)` puts the panel's content in a vertical scroll view. Content with
a fixed height taller than the panel keeps that height, and its last row can be scrolled into view.
Content that fits fills the panel without scrolling. A native `List` takes the panel height and
keeps its own scrolling. The content's state carries on when it crosses between fitting and
scrolling, and while the panel is hidden.
