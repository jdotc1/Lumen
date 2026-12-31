# Window chrome and the layout audit

The layout audit looks for content that a window cuts off, covers or pushes under its chrome.
[Window chrome guarantee](window-chrome-guarantee.md) says what `lumenPaletteRoot()` does to
prevent this.

## The palette root's window correction

All four `.lumenPaletteRoot()` overloads share a window-root correction. It measures the live
`NSWindow.contentLayoutRect`, accounts for clearance already supplied by SwiftUI, and adds Lumen's
standard chrome-to-content gap only when the window has a chrome band. The measured band follows
title-bar visibility, toolbar style and full-screen changes.

The root is one always-present custom `Layout`; attachment, sizing and overflow only change its
values, so the identity of the views inside is kept. It proposes at least the child's measured
minimum and places content at the usable region's top-leading corner. It adds no horizontal or
bottom page margins and no scroll container. Content overflow extends down and right.

One owner per window limits how small it can get, to what the largest root needs with its
clearance. The limit is the window's own `minSize`, which the app and SwiftUI set too: on each side
the larger number holds, and theirs comes back once the content needs less. Where SwiftUI's hosting
view is the content view, SwiftUI resets the window's minimum and maximum at its next update, so an
app that sets them on the window needs a content view of its own around the hosting view. It is not
a layout constraint, because one on the window's frame view switches the whole window to Auto
Layout, and there SwiftUI crashes when a sidebar opens beside another split view. The limit is never
more than the window has, so it stops a person's drag and does not resize anything by itself. The
owner grows a visible window that is too small each time the content needs more, within the screen's
visible frame, and never in full screen or in someone's hand. Neither the limit nor the size that
the root reports to SwiftUI is more than the screen shows. If the content's minimum exceeds the
screen, the top-leading corner stays in place and the audit reports `content-minimum-screen`, naming
the root view. Offscreen and snapshot hosts have zero insets and are not grown.

Scaffolds report the extent that owns their top bar. The correction exempts a scaffold only when
that extent matches the palette root's whole content frame; a nested scaffold cannot exempt a
sibling control above it. Nested palette roots do not add another correction. Sheets and untitled
transient panels keep their presentation margins.

## Scaffold page margins

Page margins are declarations that the audit reads. Each scaffold reports the rectangle it
occupies, its margin and its nesting depth.

| Declared by | Margin |
|---|---|
| Palette root (when nothing else declares one) | `spacing.s6` (16 pt) |
| Workspace, utility, library, document, wizard and Settings scaffolds | `spacing.s6` (16 pt) |
| `LumenMenuBarPanel` | `spacing.s5` (12 pt) |
| `lumenSidebarBackground()` | `spacing.s4` (8 pt) |
| `LumenSourceList` | the window's measured native source-list inset |

At each ink location the innermost declaration that covers it applies. A nested declaration
overrides the enclosing one only inside its own rectangle. The semantic `page-edge` check uses the
declaration covering the element's center. It and `top-edge` are skipped in Settings, and where a
scaffold or a root split view covers the palette root's whole content; `rendered-margin` still
checks margins there. A uniform sidebar or canvas surface that reaches the window edge counts as
background; a cut glyph on it is still ink.

`LumenStatusBar` and `LumenInspector` add the declared margin themselves. Other content in your app
supplies its own clearance.

## Check an app's windows

`LumenConformance.liveWindow(_ window: NSWindow) -> [Finding]` returns `.layout` findings for an
existing window, including a window without a Lumen root. Call it after layout settles. It does not
resize or present the window. For a SwiftUI root, use the hosted check:

```swift
let findings = LumenConformance.windowLayout(
    sizes: [CGSize(width: 680, height: 480), CGSize(width: 1200, height: 800)],
    chrome: [LumenConformance.WindowChrome(
        titleVisibility: .hidden,
        toolbarStyle: .unifiedCompact,
        toolbar: false,
        fullSizeContentView: true
    )],
    textScales: [1.0, 1.3]
) {
    ContentView().lumenPaletteRoot()
}
```

The hosted check creates real windows, bridges SwiftUI toolbars and checks every combination of the
sizes, chrome configurations and text scales. It does not add a palette root for the caller: include
`lumenPaletteRoot()` to test the correction, or leave it out to test detection. In a DEBUG build it
also captures each window again at a larger size (at least 1800 × 1200) and compares the two, to
find text that was cut at the smaller size.

The hosted check keeps its windows offscreen. It does not activate the app, change the key window
or change the app's activation policy. Run it from a test process: it stops on a precondition if
the app is active.

`LumenConformance.windowLayout(chrome:textScales:)` returns the same check as a `LumenCheck` for the
conformance runner, which supplies the subject, sizes and theme variants.

### In a running app

In a DEBUG build launched with `LUMEN_LAYOUT_AUDIT=1`, `LumenThemeStore.install` starts an app-wide
observer. Without it nothing is captured or checked. The observer checks windows after they are
exposed, resized, made key, change occlusion, or enter or leave full screen, once changes settle. It
logs each new violation once per window as a fault with subsystem `LumenUI` and category
`layout-audit`. The message reads `<window> · <view>: <rule>: <message>`. It does not run the
larger-size comparison. Release builds have no observer.

## Reading a finding

A `Finding` from the checks above has the area `.layout`. Its subject names the window or the hosted
configuration, and its message starts with the rule name. The hosted check also reports
`truncation:` (text clipped against its frame) and `visible-text:` (the same text shown twice).

### Rules from the view and accessibility trees

These run in every build configuration.

| Rule | What it means |
|---|---|
| `chrome` | Content collides with the title bar, toolbar or window buttons |
| `bottom-bar` | Content collides with a bottom bar |
| `content-bounds` | An element lies outside the window's content |
| `ancestor-clip` | An ancestor cuts an element off |
| `control-overlap` | Two interactive controls overlap |
| `top-edge`, `page-edge` | Content is closer to an edge than the declared margin |
| `content-top` | Content starts above the usable region |
| `content-minimum` | The content's minimum exceeds the usable window |
| `content-minimum-screen`, `content-minimum-no-screen` | The minimum does not fit on the screen, or there is no screen to grow on |
| `text-truncation`, `text-ambiguity` | Primary text is truncated, or truncated labels cannot be told apart |
| `bar-free-text-mode`, `bar-label-squeezed`, `bar-label-clipped`, `bar-yield-order`, `bar-pill-proportions` | A bar item is squeezed, clipped, badly proportioned or gives up room in the wrong order |

Toolbar items are excluded from collisions by ownership: sharing a toolbar item's coordinates does
not exempt an unrelated control. Scroll views may hold content offscreen; clipping and collisions in
the visible part are still checked.

### Rules from the window's pixels (DEBUG only)

The audit draws the window's frame view with AppKit bitmap caching and reads text with on-device
Vision. It asks for no screen-recording or accessibility permission.

| Rule | What it means |
|---|---|
| `rendered-chrome`, `rendered-edge`, `rendered-margin` | Drawn ink meets the chrome, an edge or a declared margin. A row cut by the upper or lower edge of a scroll view that has more to show is no finding |
| `rendered-overlap`, `rendered-escape` | Ink from two owners overlaps, or leaves the bounds of the view that draws it |
| `rendered-truncation`, `rendered-text-geometry` | Recognized text is cut, or does not fit where it should |
| `rendered-bar-squeeze`, `rendered-label-wrap` | A bar item is squeezed, or a label wraps. SwiftUI text is visible to the wrap rule only while accessibility is active |
| `rendered-text-contrast` | Text has less than 1.5:1 contrast with its background |
| `rendered-capture` | The window could not be captured or analyzed. This is not a clean result |

For a window with a palette root, the same capture also reports rules about window chrome:
`icon-tile-frame`, `window-toolbar-rows`, `settings-native-background` and `settings-scaffold`.

A separate comparison of two text scales, rule `text-scale-uniformity`, reports text that did not
grow. The checks above do not run it; Lumen's own tests do. `lumenFixedTextSize()` declares an
exception.

App-defined views, including `NSControl` subclasses that paint, count as drawing that the audit
checks. System controls own their own drawing.

## Limits

A clean result is bounded evidence, not proof.

- A fixed-width SwiftUI `Text` clipped between glyphs inside a larger hosting view can have no
  accessibility node and no native clipping boundary. If it stays fixed-width when the window grows,
  the comparison can miss it.
- Identical ink drawn on top of itself can hide which view drew a pixel, and text that OCR cannot
  read is not checked by the text rules.
- Arbitrary ink wholly inside a native control's excluded area can be missed.
- Hosted checks do not exercise a `WindowGroup` or `DocumentGroup` scene and its lifecycle, real
  sheets and file or alert panels, `MenuBarExtra` attachment, or the inactive appearance of chrome.

## The separator under the unified top bar

The shared unified top bar paints its separator at the window's current `contentLayoutRect`
boundary, so content that displaces a SwiftUI stack cannot move it. It follows geometry and toolbar
visibility and uses no fixed title-bar height. A hidden or absent toolbar has no Lumen separator,
and a line that would cross a window button is not drawn.

## Lumen's own tests

Build once, then run the tests you need:

```sh
swift build --build-tests --scratch-path <scratch>
Scripts/run-tests.py release <scratch> --only 'Matrix|LayoutAudit'
```

The `fast` tier leaves out the window matrix, the Catalog tests and the timing and performance
tests; `release` runs everything.

### Window matrix

`LumenWindowLayoutMatrixTests` renders a pairwise sample, not every combination: each pair of values
from any two of these eight dimensions appears in at least one window.

- Window kind: SwiftUI host, hosted sheet root, `NSWindow`, `NSPanel`, workspace, utility, menu bar
  panel, wizard, library, document
- Chrome: hidden title, default title, unified compact, unified
- Toolbar off or on
- Full-size content view off or on
- Composition: stack, navigation, scroll, list, form, status, and several bar layouts
- Text scale 1.0 or 1.3
- Bar width, from the minimum up
- Content minimum below, equal to or above the window size

Every sampled window is rendered in light and dark. A second, larger capture checks for cut text,
except for the bar compositions. The SwiftUI host uses `NSHostingController` with toolbar bridging,
not a `WindowGroup` scene. The tests are split into `testWindowMatrixPart1` to
`testWindowMatrixPart8` and run in DEBUG builds only. They write `report-part<N>.txt`, cell images
and `contact-sheet-part<N>.png` to `.build/test-output/window-matrix/`. Set
`LUMEN_MATRIX_CENSUS=1` to turn accessibility on, so that `rendered-label-wrap` sees SwiftUI text.

`LumenRenderedMutationTests` breaks layouts on purpose to check that the rendered rules catch them.

### Catalog windows

`LumenCatalogLayoutAuditTests.testEveryCatalogWindowAndPresentedSheet` audits the Catalog's windows
in dark appearance at text scale 1.0. It writes `catalog-layout-audit.md`, plus geometry, bitmap and
crop files, under `.build/test-output/catalog-layout/`.
