# Theme depth

Theme depth sets the shadows and glows Lumen draws: the `menu` shadow under its menus and completion
lists, the `popover` shadow under the command palette, search panels, notices and toasts, and the `hero` and
`selection` glows. macOS draws the shadow of a native popover, which a theme doesn't change. Your own
views get the same effects from `.lumenElevation(.menu)` or `(.popover)`, and `.lumenGlow(.hero, color:)`
or `(.selection, color:)`. A depth value that no theme in the chain sets keeps the default below.

Set it in the theme file under `metrics.depth`, with `schemaVersion` 2:

```json
{
  "schemaVersion": 2,
  "id": "my.midnight-deep",
  "name": "Midnight Deep",
  "inherits": "lumen.midnight",
  "metrics": {
    "depth": {
      "menu": { "opacity": { "light": 0.18, "dark": 0.48 }, "radius": 14, "y": 5 },
      "popover": { "opacity": { "light": 0.22, "dark": 0.55 }, "radius": 24, "y": 8 }
    }
  }
}
```

Every object and field is optional. `inherits` merges individual fields, including `opacity.light`
and `opacity.dark`.

| Path below `metrics.depth` | Default opacity | Default radius | Default y |
|---|---|---|---|
| `menu` | `light` 0.12, `dark` 0.40 | 10 pt | 4 pt |
| `popover` | `light` 0.14, `dark` 0.45 | 16 pt | 6 pt |
| `glow.hero` | 0.4 | 20 pt | 4 pt |
| `glow.selection` | 0.45 | 8 pt | 0 pt |

Limits, checked after inheritance and defaults (`lumen-theme validate` reports them):

- Opacity is 0–0.6, radius 0–32 pt, and y from 0 to the radius.
- The popover's radius and its opacity, light and dark, are at least the menu's.

A glow's color comes from the view that draws it; the theme sets its opacity, radius and offset.
Metrics the app sets with `.lumenMetrics(_:)` take precedence over the theme. Depth does not change
surface colors.

A pack can lock depth by setting its `lockedMetrics` to `[.depth]`. Any depth declaration in a theme,
own or inherited, even an empty one, is then a validator error and the theme store refuses the theme. The theme editor's
Fix actions don't repair depth findings; edit the declaration by hand.

See the Theme metrics section of the [token reference](token-reference.md).
