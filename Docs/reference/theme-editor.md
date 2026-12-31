# Theme editor

The Colors and Metrics tabs share a window-local editing transaction. Edits preview through the
passed store without persisting its selection. Cancel restores that store; Save selects the saved
theme. Undo and Redo cover color changes, metric changes, resets, and each successful Fix.
The editor starts in its own window's look, light or dark. With several editors open, the store shows
the one edited last, and closing one leaves the others' previews alone. The gallery goes on marking the
theme that is selected, not a preview.

An editor on a user theme works on the file's own colors. The arrow beside a color goes back to the one
the theme would have without its own, and shows only when that is a different one. In a theme without a
parent, a color nothing else gives goes back to the saved one. "Changed only" lists the colors with an
arrow. Changing a normal color also changes it under Increase Contrast, unless a contrast color was
picked in the same session. Saving writes only what the session changed: everything else in the file
stays, including edits made meanwhile in another app and entries Lumen doesn't know.

Metrics left unspecified inherit from the parent and then the app's metrics. Reset removes the
local declaration. Packs can lock each metric; a locked field cannot be changed or reset. Explicit
metrics save as schema 2. An unchanged file retains its original bytes, unless it has metrics and
declares version 1. Opening the Metrics tab never writes defaults. Removing the last metric does not downgrade a file's declared schema.
A shadow hardly shows on a near-black background, so the `depth` settings of such a theme change almost nothing.

## Fix actions

The validator attaches `LumenThemeFix` metadata to supported `LumenIssue` findings.
`LumenValidator.fix(_:in:registry:)` returns a repaired copy or
throws `LumenThemeFixError`; failure applies no partial edit.

- Contrast moves the finding's foreground, including custom rules for dimmed labels, disabled
  toolbar items and keycaps. On raised grounds, a substituted foreground targets its raised token.
  The other token stays unchanged. Lightness moves in OKLCH toward the nearest passing value,
  preserving hue and chroma. Chromatic accent-family roles never reduce chroma; other tokens
  may reduce it only if no lightness at the original chroma passes.
  Repairs also have to pass in their saved hex representation.
- Visibility moves the rule's explicitly named adjustable token, such as a selection fill.
- Opacity sets the named foreground's alpha to 1.
- Numeric metrics clamp to their allowed range: type 0.9–1.3, spacing 1–1.25, uniform radius 0–12 pt.
  Locks and nonnumeric values cannot be repaired by clamping. Depth findings need a manual
  edit: their ranges depend on each other (offset on radius, popover on menu), so a clamp can't repair
  them. Depth declarations survive editor changes.

Findings refresh immediately after Fix. Increase Contrast edits are saved independently, and a
Fix is one undo operation. Unsupported findings stay visible for manual editing.

## New from seed

`LumenTheme.seeded(accentHue:ground:id:name:in:)` is a public throwing LumenTokens API. Hue uses the
HSV wheel from 0 through 360 degrees, with violet at 260 degrees by default. The two
`LumenSeedGround` preferences pair light and dark palettes:

| Preference | Light ground | Dark ground |
| --- | --- | --- |
| Paper / Graphite | Warm paper canvas, `#FBFAF7` | Standard lifted graphite grounds |
| Bright / Deep | Standard white canvas | Contrast's black canvas and lifted charcoal wells |

Both include the standard theme's light and dark Increase Contrast palettes. The system-accent
derivation supplies the role lightness. All chromatic accent roles (including explicit fallback
aliases, selections, focus, links and host-pack selection tokens) then take the original seed's
OKLCH hue. Neutral ink on colored fills is deliberately excluded. Role chroma is bounded to
0.025–0.10: the ceiling leaves room to adjust lightness across the hue wheel, and the floor keeps
quiet tints colored. Before fixing the baseline, gamut mapping tries nearest lightness, then
reduces role chroma by at most half (never below 0.025) if required to carry its ink. Filled roles
include dimmed and keycap ink; selection keeps primary text at 7:1. RGB is never clipped. There is one baseline,
from HSV saturation 0.72 and value 0.85; no global saturation retries.

Fix moves accent lightness at that same hue and chroma. Accent/status and tint/selection separation
participate in the lightness constraints; semantic statuses and syntax/category colors retain
their meanings. Contrast on a colored fill moves its ink; a rule explicitly naming the fill as
adjustable may move its lightness but cannot gray it. An impossible repair reports failure.

Every registered token is materialized in all four palettes; the registry defaults to core.
Supplying the app registry starts from its standard/Contrast pack palettes, including code syntax.
If the code current-line band collides with a derived selection or find tint, only that band moves
along black and white blend paths. The closest passing saved color by OKLab distance is chosen;
all readers must retain their required contrast. A band that already passes stays unchanged.
The candidate then runs supported Fix actions and must finish with zero validator findings,
including after hex serialization, before it is returned. Each repaired palette is rounded before
the next repair so every later constraint measures the eventual saved grounds. Seeds set no metrics. The sheet calls
this API off the main actor, supplies the host's registry and validates against its packs, and
saves and applies only a successful result.

At every 30° of hue, with either ground preference, each chromatic accent-family color of a seeded
theme, after JSON serialization, stays within 20° of the seed's OKLCH hue and keeps at least half its
pre-Fix chroma, never under 0.0125.

Seed miniatures show core color roles, including the derived link, rather than host syntax
numbers. Gallery miniatures retain host syntax previews. Their primary button uses
`accent.filled`/`accent.filledForeground` with a `border.focus` ring.
