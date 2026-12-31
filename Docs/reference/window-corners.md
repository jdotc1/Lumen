# Window corners on macOS 27

Lumen requires macOS 27. `LumenRadius.window` is approximately **16 pt**, measured on
a macOS 27.2 development machine. It is a measured reference for explicit container shapes, not a
replacement for the system's live corner geometry.

## Implementation

- Sheets (the shortcuts sheet included) and both welcome components clip directly with
  `ConcentricRectangle()`.
- Floating status uses `ConcentricRectangle()` for its opaque background and
  `GeometryProxy.concentricCornerRadii` for its inset border. Without a rounded container,
  its geometry is rectangular.
- `LumenConcentricTextView` and `LumenConcentricGlassView` declare
  `.corners(radius: .containerConcentric)`. Both apply `effectiveCornerRadii` through a
  layer mask during layout and `viewDidChangeEffectiveCornerRadii()`. Text-view flipping
  maps the AppKit top/bottom radii into the shape's coordinates.
- `LumenLineNumberRuler` works with an `NSTextView` the app creates. Use
  `LumenConcentricTextView` when you construct a native editor, then install the ruler as usual.
  The Catalog's listing is SwiftUI. Likewise, the native
  glass subclass is available to AppKit hosts; Lumen's own glass surfaces use SwiftUI.

All of these APIs are available at the package's macOS 27 floor.
