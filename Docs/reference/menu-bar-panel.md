# Menu bar panel

The menu bar and expanded-window lifecycle belong to macOS. Lumen draws the panel inside a
SwiftUI `MenuBarExtra` with `.menuBarExtraStyle(.window)`. Deployment is macOS 27.4.

## Expanded interface: not used

AppKit's `NSStatusItem` expanded-interface session (macOS 27.0) lets a custom status-item window
take part in system menu tracking and navigation. `MenuBarExtra` exposes no `NSStatusItem` handle
or delegate bridge, so Lumen does not use it: no custom status item, window positioning, event
monitor or presentation.

Apple references: https://developer.apple.com/documentation/appkit/nsstatusitem/expandedinterfacedelegate
and https://developer.apple.com/documentation/swiftui/menubarextra.

## Panel and glyph APIs

`LumenMenuBarPanel` accepts an optional title, trailing `accessory` builder, scrolling `content`
builder, optional `footer` builder and `showsFooter`. Its standard footer invokes the environment's
`openSettings` action and terminates the host application on Quit. It does not create a window.
The width defaults to `LumenLayout.popoverWidth` (280 pt, the width Lumen popovers use).
`maximumHeight` defaults to `LumenLayout.panelMaxHeight` (480 pt) and bounds the whole panel;
the panel hugs its measured header, content and footer below that limit. The scrolling viewport
is capped at the supplied maximum minus the measured header and footer (including dividers).
Header and footer stay outside the scroll view; a smaller host can further constrain the viewport.

`LumenStatusGlyph("lumen.lens", attention: .badge).image` supplies the extra's label image.
`templateImage()` also returns the AppKit template, or nil for an unknown symbol. Attention is
`.none`, `.badge` (dot), or `.attention` (exclamation mark); all marks are monochrome.

`WindowKind.menuBarPanel` uses the shared truncation/overflow findings, checks that supplied
header/footer regions exist and fit, and permits vertical overflow only inside scrolling content.
It does not apply native title-bar or traffic-light rules to a menu bar panel.

## Catalog

The Catalog installs a `MenuBarExtra` while it runs, labeled Lumen Agent. It uses the same
`CatalogMenuBarPanel` as the Menu Bar Panel page: sync status, two local demo toggles and recent
file activity. The demo does not watch or modify files. The system owns presentation and dismissal.
