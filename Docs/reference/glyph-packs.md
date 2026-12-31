# Glyph packs: a family of glyphs from a manifest

An app can add a whole family of glyphs without writing drawings in Swift: a `glyphs.json` file and
symbol images in the same bundle's asset catalog.

## Register

```swift
// Once, at launch. `.module` is the SwiftPM target's resource bundle; an app target uses `.main`.
try LumenGlyph.register(bundle: .module)                        // reads glyphs.json
try LumenGlyph.register(bundle: .module, manifest: "shop.json") // or another file name
```

Each glyph then works by its name, `lumen.<id>`, wherever Lumen takes a `systemImage`, as a built-in
does: `LumenIconTile("lumen.shop.ring", hue: .hueTeal, size: 28)`, `LumenSymbol("lumen.shop.ring")`,
menus, badges and status items. The call returns the glyphs, and they appear in `LumenGlyph.all` and
`LumenGlyph.families`.

In a SwiftPM target, declare the folder that holds both files:

```swift
.executableTarget(name: "Shop", dependencies: ["LumenUI"], resources: [.process("Resources")])
```

## The manifest

`Resources/glyphs.json`, next to `Resources/Glyphs.xcassets`:

```json
{
  "version": 1,
  "glyphs": [
    { "id": "shop.ring", "title": "Ring", "family": "Shop",
      "symbol": "demo.ring", "fillSymbol": "demo.ring.fill" },
    { "id": "shop.kite", "title": "Kite", "family": "Shop",
      "symbol": "demo.kite", "fillSymbol": "demo.kite.fill",
      "roleSizes": { "inline": 18, "control": 32 } }
  ]
}
```

| Key | Meaning |
|---|---|
| `version` | `1`. |
| `id` | Unique: ASCII letters, digits, `.`, `-` and `_`, with no leading or trailing dot and no `lumen.` prefix. Prefix it with your app's own word so it can't collide. |
| `title` | The name for people, and the glyph's accessibility label. |
| `family` | The heading it is listed under. |
| `symbol` | A symbol image set in the bundle's asset catalog: the outline form, used beside text. |
| `fillSymbol` | Optional. The filled form, used on tiles. Without it tiles use `symbol`, or `<symbol>.fill` if the catalog has one. |
| `roleSizes` | Optional. The least tile size, in points, the glyph needs as `inline`, `control` or `section` (`LumenIconRole`). It only raises a role's own minimum, and `LumenConformance.iconScale` reports a smaller tile. |

Other keys are ignored. A symbol glyph has no separate tint layer, so there is no tint size to set.

## Symbol images

Each symbol is an SF Symbols template (`<name>.symbolset`). Export one from the SF Symbols app, or
generate one as this repository does with [`Design/symbols/gen.py`](../../Design/symbols/README.md).
The asset catalog must be compiled into the bundle (`Assets.car`); Xcode and the SwiftPM build in
current Xcode releases do that.

The example above uses the symbols of the Catalog's test pack
(`Sources/LumenCatalog/Resources`), which registers itself the same way.

## Errors

Registration is all or nothing: any problem throws a `LumenGlyphPackError`, whose
`localizedDescription` names the glyph and the problem, and no glyph from the manifest registers.

| Case | Cause |
|---|---|
| `manifestMissing` | The bundle has no file of that name. |
| `unreadable` | Not JSON, or a required key is missing or of the wrong type. |
| `unsupportedVersion` | `version` isn't 1. |
| `emptyID`, `invalidID` | An id is empty or has characters it can't. |
| `duplicateID` | The id is listed twice. |
| `builtInID` | The id is one of Lumen's own. |
| `alreadyRegistered` | Another manifest, or code, registered the id first. |
| `missingSymbol` | `symbol` or `fillSymbol` isn't a symbol in the bundle's asset catalog. |
| `invalidRoleSizes` | An unknown role, or a size that isn't above zero and at most 1024. |

Registering the same manifest again is harmless, unless code has since replaced one of its glyphs: then it throws `alreadyRegistered`. `LumenGlyph.register(_:)` in code
replaces any registered glyph with the same id, a manifest's included, and never a built-in.
