# Glass policy

macOS 27 draws the system's chrome in Liquid Glass: toolbar platters, sidebars, popovers,
menus and the floating controls over content. Lumen's §1 separates behavior (must match macOS)
from look (Lumen's). Glass is both: a look, and a system behavior that reacts to Reduce
Transparency, Increase Contrast and, on 27, the user's transparency slider. This document is the
policy for it. PRINCIPLES §11 is its summary.

## Policy overview

Glass is the default. The navigation layer, and only there, uses system glass
through one switch (`LumenChromeStyle`); an app may choose `.drawn` instead. Content never uses
glass. Both styles use the same tokens, metrics, keyboard behavior, focus and selection, so a
theme and a component never know which one is drawing. Contrast is measured against the opaque
fallback, so the blur can add legibility but never supply it.

## Two layers

| Layer | Surfaces | Glass? |
|---|---|---|
| Navigation | The window toolbar's background, the unified top bar's band, the sidebar edge, floating palettes (the ⌘K command palette, the input palette), transient toast stacks, popovers | May use system glass under `.glass` |
| Content | Lists, source lists and sidebar rows, tables, cards and tiles, editors and code views, inspectors, sheets and their bodies, settings panes, status bars, banners, menus (the command menu, context menus, pop-ups) | Never |

“May” is the limit, not a promise: [What each surface draws](#what-each-surface-draws) says what each
surface draws.

The content layer needs a stable, measured ground: the contrast rules (§2, §3) are checked
against tokens, and a surface that changes with what scrolls under it or with a slider cannot be
checked. Menus are dense text over a list: glass under them is glass under content.

## Rules

1. **No glass on glass.** One glass surface at a time along any line of sight. A popover over a
   glass toolbar is the system's popover; a palette over a glass toolbar is one glass sheet with
   opaque rows inside it. Lumen never applies `glassEffect` to a view that sits inside a surface
   that already has it, and never stacks `GlassEffectContainer`s.
2. **Tint only primary actions.** Glass carries the palette's foreground (`fg.*` on
   `toolbar.background`'s role); the accent goes on the one primary action in a bar or palette, as it
   does in `.drawn`.
3. **Contrast is measured against the opaque fallback.** Every foreground on a glass surface meets
   its contrast rule against the token the drawn chrome paints there: `toolbar.background` for the
   toolbar band, `menu.background` for the palette, `sidebar.background` for the sidebar edge. The
   validator checks those tokens, and they are what the glass degrades to; nothing may rely on the
   blur, so Reduce Transparency, Increase Contrast and the 27 slider can only make a surface more
   readable.
4. **Image snapshots show the drawn chrome.** `LumenSnapshot`'s `.image` renderer, the default,
   resolves `.glass` to `.drawn`, so its images and goldens are the same in both styles. The `.window`
   renderer keeps `.glass`, but its capture holds no system glass.
5. **Degrade, never break.** `.glass` draws as `.drawn` when Reduce Transparency is on, and in views
   marked `.lumenRendersOffscreen()` (the `.image` renderer marks them itself). The resolution happens
   once, in the environment, so every surface in a window agrees.
6. **Nothing else changes.** Tokens, metrics, density, keyboard behavior, focus rings, selection
   looks (§10), the title bar's hierarchy and the toolbar's priorities are identical in both
   styles. A theme has no glass keys; a component reads the resolved style only to pick its
   ground.

## The switch

```swift
public enum LumenChromeStyle: String, CaseIterable, Identifiable, Sendable {
    case drawn   // Lumen paints every ground (the fallback)
    case glass   // the navigation layer uses system glass on macOS 27 and later (the default)
}
```

- `LumenStoreConfiguration.chromeStyle` sets an app's style; it defaults to `.glass`; an app that
  wants Lumen's own chrome sets `.drawn`, with `LumenStoreConfiguration(appName:chromeStyle:)` or by
  setting the property.
- `.lumenChromeStyle(_:)` overrides the store's style for a subtree: one window, a preview, a
  golden. It is an environment override, not a second store.
- `\.lumenChromeStyle` is what was asked for; `\.lumenResolvedChromeStyle` is what draws. A
  surface in the navigation layer reads the resolved value and picks its ground; it never reads
  `#available` or Reduce Transparency itself. `LumenChromeStyle.systemSupportsGlass` answers the
  capability for code outside a view; it is always true on supported systems.
- Changing the style at run time must not reset view state: the surfaces
  switch grounds inside `.background {}` and `.overlay {}` closures and value-based modifiers, never
  by branching around their content.

## What each surface draws

| Surface | `.drawn` | `.glass` (macOS 27 and later) |
|---|---|---|
| Window toolbar (`lumenWindowChrome`) | The title bar's gradient while the window is key (`titlebar.activeTop` to `titlebar.activeBottom`), `toolbar.background` when inactive; toolbar items sit on the band with the system platter hidden (`ToolbarContent.lumenToolbarPlatter(_:)` on each item, which `LumenTopBar` applies and an app's own `.toolbar` items adopt); `.lumenSidebarToggle(columnVisibility:)` on a `NavigationSplitView` sidebar replaces the system toggle with a Lumen toolbar icon | The same items and sidebar toggle, with no system platter. The band is flat `toolbar.background` in both window states, so the gradient never sits under glass |
| Unified top bar (`LumenTitlebarBackground`, hidden title bar) | The same band, drawn by Lumen | Flat `toolbar.background`; the items are Lumen's controls, which draw no glass of their own |
| Command palette (⌘K) | `menu.background` in a `radius.xl` continuous rect, a `border.default` hairline, the popover elevation and an 8 % scrim | `glassEffect(.regular)` in the same shape; no hairline (the glass draws its own rim); the same elevation, scrim, rows, row highlight and keycaps. Nothing inside paints a flat band over the glass: the scope track is a `menu.separator` hairline track with no fill, and the footer has no fill in either style; grouping comes from hairlines, spacing and the controls |
| Input palette (`lumenInputPalette`, `lumenGoToLine`) | `menu.background`, a `border.default` hairline, the popover elevation and an 8 % scrim | Unchanged |
| Toasts (`lumenToasts`) | `bg.elevated`, metric radius and border, popover elevation; no scrim | System regular glass over a thick material and an opaque raised backing in the same shape, so page text never reads through; the standard drawn fallback. Each toast is a separate, nonoverlapping floating surface |
| Popovers (`lumenPopover`, `LumenPopoverContent`) | The system popover's material; Lumen draws the content | Unchanged: the system popover is already glass, and rule 1 says Lumen adds none |
| Command menu, context menus, pop-ups | `menu.background`, opaque | Unchanged (content layer) |
| Sidebar (`lumenSidebarBackground`, `lumenSidebarColumn`) | `sidebar.background` | Unchanged |
| Everything in the content layer | Tokens | Unchanged, always |

## Toolbar icons

Every top-bar button is drawn as an app icon, in both
styles: `LumenToolbarIcon`. The rounded square is part of the icon, not a plate or key layered
behind a glyph. Face, light, rim, shadow and glyph are one vector drawing: a single `Canvas` that
resolves the glyph (an SF Symbol or any custom view) as a symbol, so the icon stays sharp at any
size and scale. It is drawn by Lumen and never glass, a capsule or the system's shared toolbar
platter.

Proportions (fractions of the canvas side, `toolbarButton`, 28 pt by default; see
`LumenToolbarIconGeometry`):

- Face: a continuous-corner rounded square, 26/28 of the canvas (26 pt), centered.
- Corner radius: 0.2286 × the face, measured from shipped macOS app icons (Apple publishes no number).
- Glyph: fitted so its longer side is half the face (Apple's app-icon template inner keyline) and
  centered on it. Per-glyph optical scales still apply on top (`LumenTaskCluster.opticalScale`:
  stop 0.78, play 0.9), so heavy glyphs balance light ones.

Light and elevation, all in the same drawing:

- Ground: light bar, white → 0.93 gray; dark bar, 0.33 → 0.24 gray. Hover lifts it (+0.02 light,
  +0.04 dark); press dims it.
- Sheen across the upper half: white 0.14 (light) / 0.09 (dark), halved when pressed, none under
  Increase Contrast.
- Rim: a vertical gradient stroke, max(1 device pixel, 0.0098 × side) wide: bright at the top
  (0.60 light / 0.45 dark), faint at the middle, softer at the foot (0.22 / 0.14). When pressed the
  light inverts (dark top, light foot).
- Edge ring, one device pixel: black 0.11 (light) / 0.55 (dark).
- Shadow, two layers under the face only: contact (black 0.22, 0.019 side down, radius 0.019 side)
  and ambient (black 0.14, 0.038 side down, radius 0.077 side); on a dark bar the contact layer
  is 1.6× and the ambient 2× as strong. Hover
  raises the icon (ambient 0.18, reaching 0.058 side down, radius 0.115 side); press settles it
  (one tight shadow, and the face drops 0.019 side).
- Selected (panel toggles that are on): the face takes an accent tint.

Appearances follow the system icon appearance (`LumenIconAppearance`): Default and Dark as above;
Clear uses a translucent white face with a symmetric rim; Tinted washes the face with the accent;
Increase Contrast doubles the rim and edge-ring widths, strengthens both, and drops the sheen.

`LumenToolbarIconButtonStyle` (and so `LumenTaskCluster`, the sidebar toggle and every app's
toolbar icons), `LumenPanelToggle` and the New Tab button (`LumenNewItemButton`, through
`LumenToolbarIconGlyphButtonStyle`) all draw it. Two toolbar items must be real `NSButton`s, and
draw the same icon from inside one: Settings' Back and Forward (AppKit owns their names, enabled
state and ⌘[ / ⌘]), and toolbar pull-downs, `LumenToolbarIconMenu`, because a SwiftUI `Menu` in a
toolbar becomes the system's menu item, which ignores button styles and draws a bare glyph with a
chevron. Nothing is drawn behind a set of icons: `LumenToolbarGroup` and `LumenPanelToggles` group
by spacing alone, with no capsule. Pane icon buttons
(`LumenPanelIconButtonStyle`) are content, not toolbar, and keep their hover plate.
`LumenToolbarIconTests` guards the proportions, the vector drawing, the elevation and the absence of
any layered plate or glass.

HIG Toolbars recommends borderless symbols; this is a deliberate departure.

## Limits

- `surfaceSteps` and other window captures can't see the command palette's system glass, so a `.glass`
  scan of the palette can report steps over the bare window background. Check the palette on its
  opaque fallback, with `.lumenChromeStyle(.drawn)`: that is what rule 3 measures against.
- The toolbar's overflow (») button is the system's: `lumenToolbarPlatter` can't reach its round
  platter.
- `LumenToolbarStatus(_:minWidth:)` sizes itself to its full label and truncates in the middle only
  when the toolbar has no room. Past `minWidth`, overflow is the system's.
- AppKit picks the current design (toolbar platters, glass) by the SDK a binary was linked against,
  and `swift build` can stamp an older one. If you bundle an app from a `swift build` binary, check
  its stamp with `otool -l`. `Scripts/install-catalog.sh` restamps
  the Catalog with `xcrun vtool`.

## Related settings

- Corners: the glass palette keeps `radius.xl`, a metric like any other.
- Window activity: `.glass` drops the active gradient, so only `.drawn` has a different band in an
  active and an inactive window.
- Scoped stores: the style lives on the store's configuration and resolves through the environment,
  so a second store carries its own.
- Checks: glass checks are ordinary `backlight` and `surfaceSteps` runs on views wrapped in
  `.lumenChromeStyle(.glass)`.
- Catalog: it draws `.glass` and has no switch. Launch it with `LUMEN_CATALOG_CHROME=drawn` to see the
  drawn chrome.
