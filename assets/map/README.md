# World map art

The map uses two compositions for the same neighborhood. The shop leads to
Match-3, the house to Hidden Object, and the picnic to Cat.io.

| Layout | PNG art canvas | Godot design canvas |
|---|---:|---:|
| Portrait | 240 × 400 | 480 × 800 |
| Landscape | 640 × 400 | 1280 × 800 |

The loader displays each art pixel as two design units with nearest-neighbor
filtering. Both compositions share the three 64 × 64 building and picnic
sprites, each the size of four 32 × 32 tiles. Terrain, paths and decorations
use separate layers. Buttons and story text are drawn by Godot.

| Location | Portrait sprite origin | Landscape sprite origin |
|---|---:|---:|
| Shop | (62, 214) | (236, 274) |
| House | (286, 348) | (576, 274) |
| Picnic | (90, 540) | (916, 274) |

Origins are in Godot design units. Location buttons are positioned in
`scenes/map/WorldMap.gd`. Keep the entrances and buttons aligned when moving a
landmark. The map fits the available area proportionally and uses a matching
meadow background around the composition on other aspect ratios.

## Manifests

The active layouts are `map_manifest.json` and `map_manifest.landscape.json`.
Both are included in the Linux PCK export used by the Aurora OS package. The
files with `.example.json` suffixes are inactive templates.

An active manifest declares `complete: true`, a matching `canvas` and a list
of `layers`. Each layer declares its name, texture path, position, size,
z-index and whether it is required. The required layer names are
`map_background`, `main_path`, `shop_building`, `home_building` and
`party_picnic`. Use negative z-indices for the background and path. Interactive
controls are drawn at z-index 10. If the pack is incomplete or invalid, the
loader shows the built-in map for that orientation.

Run the manifest validator after importing any new PNGs in Godot.

```sh
godot --headless --path . --script res://tools/validate_map_assets.gd
```
