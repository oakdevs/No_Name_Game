# Tile Texture Art Pipeline (`tools/tile_art/`)

Generates the ten seamless 512x512 stylized / painterly terrain top textures in
`assets/textures/terrain_*.png` completely locally and reproducibly. Requires
only `python3` (stdlib) and ImageMagick 7 (`magick`) — no network, no AI image
service, no PIL, no numpy, no external fonts.

## Usage

```sh
python3 tools/tile_art/generate_tiles.py                 # all 10 tiles + preview sheet + seam report
python3 tools/tile_art/generate_tiles.py plains fort ice # rebuild only selected tiles
python3 tools/tile_art/generate_tiles.py --preview       # rebuild preview sheet + seam report only
python3 tools/tile_art/generate_tiles.py --seq           # disable parallel workers (debugging)
```

A full rebuild takes roughly 11 s of generation plus ~8 s for the preview sheet
and seam report (~19 s wall on a multi-core machine; ~75 s with `--seq`).
Intermediate layers go to `/tmp/opencode/tile_art_build/<tile>/` (override with
`TILE_ART_TMP=/some/dir`). Rebuilds are deterministic: every generator is
seeded, ImageMagick never receives wall-clock/random inputs, grain comes from a
seeded Python PRNG, and PNG metadata chunks (`tIME`, `tEXt`, ...) are stripped —
repeated runs are byte-identical (verify with `md5sum`).

## Files

| File | Purpose |
| :--- | :--- |
| `tilekit.py` | Toroidal toolkit: periodic value noise / fBm, toroidal Voronoi (jittered grid + optional domain warp, p-norm, toroidal distances), wrap-aware MVG `TileLayer` (auto-emits wrapped copies of shapes crossing an edge), `-virtual-pixel tile` blur/compositing helpers, periodic grain, PPM/PGM/Png IO and metadata stripping. |
| `tiles_nature.py` | `plains`, `forest`, `desert`, `water`, `snow`, `ice`. |
| `tiles_built.py` | `road`, `fort`, `mountain`, `bridge`. |
| `generate_tiles.py` | CLI entry point; parallel build (one worker process per tile); preview contact sheet; seam metric + `seam_report.json`. |
| `preview_sheet.png` | 5x2 contact sheet; each cell shows a texture tiled 2x2 (256 px per tile) so the wrap seam runs through the centre of every cell. |
| `seam_report.json` | Programmatic seam / luminance metrics for all 10 tiles. |

## Output Textures

| Texture | Content |
| :--- | :--- |
| `terrain_plains.png` | Lush layered greens (cool/warm fBm palettes), soft paint dabs, curved grass-blade tufts, clover, small wildflower clusters, tiny bare-earth patches, gentle sun dapples. |
| `terrain_forest.png` | Darker moss + soil floor, soft canopy shadow pools, warm dappled sun spots, gnarled roots with moss, fallen twigs, pointed autumn leaves, delicate comb-leaf ferns, pebbles, tiny mushrooms. |
| `terrain_road.png` | Winding flagstone band (Voronoi stones with bevels/mortar) crossing packed earth; earth cracks, pebbles, margin cobbles, moss cushions, grass tufts and tiny verge flowers. |
| `terrain_fort.png` | Dressed flagstone courtyard slabs in a running bond of rounded blocks (SDF bevels, directional edge lighting), weathered mortar joints, patchy moss creeping from seams, fine cracks, lichen flecks, joint grass tufts. |
| `terrain_mountain.png` | Fractured crag cells with planar facet lighting, lit/shaded bevels, deep crevices, diagonal stratified bedding bands (cool blue-grey + warm brown), crusty lichen flecks, fracture lines, scree chips. |
| `terrain_desert.png` | Sun-warmed sand with meandering wind ripples computed as periodic wave fields, contour-following painterly crest/trough strokes, dune swells, pebble clusters, two Voronoi dry-mud crack patches. |
| `terrain_water.png` | Deep teal/blue water with two layers of warped Voronoi caustics (bright cores + soft bloom, patchy coverage), soft swells, dark trough strokes, glowing crest strokes, foam flecks and sparkle glints. |
| `terrain_bridge.png` | Four weathered timber deck boards (grain along X/U): periodic flowing grain lines, knots with rings, nail heads with rust halos, drying splits/checks, sun-bleached and damp washes. |
| `terrain_snow.png` (new) | Pale snow with wind-blown drift ridges, blue shadow strokes, bright crest strokes, soft sparkle glints, one exposed rock nook with snow dusting and one exposed glacier-ice patch. |
| `terrain_ice.png` (new) | Pale blue glacier ice: warped Voronoi crystalline facets with planar lighting, frosted bright edges and dark refractive outline, cloudy depth blooms, glossy diagonal sheen, jagged branching internal cracks, highlight shards, frost speckles and sparkles. |

All output PNGs are opaque 8-bit RGB (`PNG24`), 512x512, stripped and written
with maximum PNG compression.

## How Seamless Tiling Is Guaranteed

Nothing is "edge-blended" after the fact; every stage is toroidal by construction:

* **Noise** is periodic value noise / fBm evaluated directly on the torus with
  integer lattice periods.
* **Voronoi** uses toroidal minimum-image distances on jittered grids and
  periodic warp fields, so stone cells, caustics and rock facets wrap cleanly.
* **Vector layers** (`TileLayer`) compute each shape's bounding box and emit
  extra copies shifted by ±512 px whenever it touches or crosses a canvas edge.
* **Blur and grain** run through ImageMagick with `-virtual-pixel tile`, so
  Gaussian blurs wrap around edges instead of fading to transparent/black.
* **Gradients/shading** fields are computed with wrapped indexing.
* **Per-pixel structured textures** (fort slabs, road band, bridge boards) use
  periodic layouts (wrap-around row bounds, integer harmonics, modulo wrap).

## Seam Verification

`generate_tiles.py` measures, for every texture, the mean per-channel absolute
difference between adjacent columns/rows, **including the wrap-around pair
(last, first)**. A seam would appear as an anomalously large difference across
the wrap pair. A tile passes when the wrap-edge difference is `<= 1.05x` the
99th percentile of its interior adjacent-pair differences (reported in
`seam_report.json` and printed by the CLI). This correctly handles structured
tiles such as `bridge`/`fort` where the wrap edge legitimately crosses a plank
gap or mortar joint. Visual verification is in `preview_sheet.png` (each cell
is a 2x2 tiling with the seam at its centre).

## Design Notes

* Textures target medium contrast and a cohesive saturated-but-balanced
  storybook palette so unit sprites, move/attack overlays and 2.5D lighting stay
  readable. None of the textures bake directional lighting beyond soft top-left
  bevel/crest shading; mipmaps and linear filtering are handled by Godot's
  material settings in `src/view/terrain_props.gd`.
* `terrain_bridge.png` is designed to look good when the bridge tile's geometry
  planks (each a `BoxMesh` mapped 0..1) sample the whole texture: grain runs
  along the board's long axis (X/U) and four boards with nails sit across V.
* `terrain_snow.png` / `terrain_ice.png` use the exact filenames expected by
  `_get_terrain_texture("snow" / "ice")`; `terrain_ice.png` is opaque RGB since
  the ice cap material itself applies alpha/gloss/emission.

## Known Limitations

* Output is opaque RGB; no separate normal/roughness maps are generated.
* The noise/Voronoi passes are pure Python (~1 s per 512x512 Voronoi pass), so
  a full rebuild is ~11 s across parallel workers rather than instant.
* `mountain` lands slightly above the 450 KB soft target (~463 KB) and `water`
  is near it (~437 KB) because of their richer high-frequency detail; all other
  tiles are 278-432 KB.
