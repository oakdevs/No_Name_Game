---
name: baku-game-art
description: >-
  Short, repo-specific Baku workflow for authoring 3D terrain props
  (assets/models/props), 3D unit miniatures (assets/models/units), and
  2D item icons (assets/icons). Use this instead of the full upstream Baku
  skill for prop/icon/miniature jobs; load the upstream baku skill only for
  advanced Blender work outside that loop.
---

# Baku for Game Props, Minis & Icons

This is the fast path for this repository. It distills the parts of the
upstream Baku skill (`.agents/skills/baku/SKILL.md`) that prop/mini/icon work
actually needs. The upstream skill has ~279 dense lines covering film editing,
audio mastering, fluids, and MCP; skip all of it unless you hit advanced
Blender work listed at the bottom.

Hard contracts live in [`docs/BAKU_ART_PIPELINE.md`](../../../docs/BAKU_ART_PIPELINE.md).
Read that before changing geometry or budgets.

## 1. Session Setup

Environment and binary (installed at `~/.local/bin/ba`):

```bash
export BAKU_RUNTIME_DIR=/tmp/baku
ba --version
```

- One named session per worker (e.g. `ds-baku-biomes`); sessions run one
  command at a time, so never share a session name across concurrent agents.
- Always shut the session down when finished:
  `BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session <name> session.shutdown`
- No heredocs needed. Write a reproducible Psychoscript module under
  `tools/baku/` and invoke the file directly (the script's own header comment
  shows the exact command used for that generator):
  ```bash
  BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session <name> \
    script --timeout_ms 300000 --root <repo> tools/baku/<script>.js
  ```
- `--timeout_ms` (default 600000) excludes renders; a timeout or thrown error
  rolls scene edits back by default. Stop on first failure.
- Need a command's parameters? Run `ba describe <full.command>` or
  `ba describe --full <command>`; don't guess CLI flags.

## 2. Prop Loop (`.glb` terrain props)

1. Copy the structure of an existing generator: `tools/baku/build_structure_props.js`
   (fort, cracked wall, barricade, rubble, seize shrine),
   `tools/baku/build_nature_props.js` (pine, oak, mountain),
   `tools/baku/build_biome_props.js` (desert cactus, snow pine, ice crystal).
2. Each script: `await ba.session.reset({})`, clear scene, make ≤ 6 Principled
   BSDF materials, build parts, then join into **one** mesh object:
   ```js
   bpy.ops.object.join({}, { active_object: root, selected_objects: [root, ...parts] });
   ```
3. Validate inside the script and `throw` on violation (the run rolls back):
   - **≤ 2,500 triangles**, **≤ 6 materials**
   - Base rests at **Blender Z = 0** (Godot Y = 0); tile footprint `±0.46`
   - Passable tile prop: keep the central `0.48 × 0.48` low/open (`Z <= 0.14`)
     so 2D unit sprites at tile center are not buried; single scatter trees
     (`prop_pine.glb`, `prop_oak.glb`) stay centered with canopy radius
     `~0.24–0.32`
   - Impassable obstacle props may fill the tile
4. Export with an explicit object list — never lights, cameras, or the QA
   ground disc:
   ```js
   await ba.asset.export({ path, format: 'GLB', objects: [ob.name], apply_modifiers: true });
   ```
   Expected runtime path: `res://assets/models/props/prop_<key>.glb`
   (the loader builds `prop_<key>.glb` from the terrain prop key).
5. QA: set up a temporary Cycles/EEVEE stage (key/fill/rim area lights +
   ground), render a 4-angle contact sheet with **no saved cameras**:
   ```js
   await ba.render.contact_sheet({
     path: '/tmp/baku_qa/sheet_<key>.png',
     preset: 'scene',
     views: [ /* Hero 3/4, Front, Rear, Tactical Top */ ],
     cols: 2, tile_width: 640, tile_height: 640,
   });
   ```
   Review the PNG with the image reader before declaring done; check floating
   parts, seams, clipped geometry, and washed-out highlights. Remove the QA
   stage objects before building the next prop.
6. Wire-up is automatic if keyed to an existing `_try_instantiate_prop_glb`
   call in `src/view/terrain_props.gd`; the procedural builder remains the
   fallback when the `.glb` is absent.

## 3. Unit Miniature Loop (`.glb` minis)

Same loop, but output goes to `res://assets/models/units/mini_<key>.glb`.
Contracts differ slightly:

- Single joined multi-material mesh, **≤ 2,800 triangles**, **≤ 7 materials**
- Height `~0.92–1.08 m` infantry/casters, `~1.12–1.22 m` mounted/bosses
- Feet at **Z = 0**, footprint within `±0.42`, face **Blender -Y** (Godot `+Z`)
- Class minis: `tools/baku/build_hero_minis.js`,
  `tools/baku/build_martial_minis.js`, `tools/baku/build_boss_and_mod_minis.js`
- Character-specific minis (all 37 roster/named character IDs, plus the 4
  previously-missing class minis): `tools/baku/build_chars_base.js`,
  `build_chars_leads.js`, `build_chars_nightwatch.js`,
  `build_chars_frost_desert.js`, `build_chars_bestiary_a.js`,
  `build_chars_bestiary_b.js`, `build_chars_citadel.js`,
  `build_chars_trials_classes.js`
- `UnitView` loads `mini_<character_id>.glb` in the starting class, then
  `mini_<active_class_id>.glb`, then fallback keys, with 2D sprite fallback.
- v2 detail/uniqueness pass modules (all 56 minis rebuilt): `iterate_char01..18.js`
  (2–3 characters each) and `iterate_class01..10.js` (generic class minis).
  Outputs overwrite the same `mini_<key>.glb`; QA at
  `/tmp/baku_qa/iterate_<key>.png`. Check `docs/BAKU_ART_PIPELINE.md` §2.1.

## 4. Item Icon Loop (`.png`)

All 69 icons in `assets/icons/` are Baku-rendered. The code is split by
subject group under `tools/baku/render_icons_*.js` (see the table in
`docs/BAKU_ART_PIPELINE.md` §3: blades, heavy, polearms, bows,
tomes_storm, tomes_arcane, trinkets, cloaks, consumables, categories,
badges, plus the original 7-icon `render_item_icons.js`). Each group is
self-contained so it can run in its own Baku session and write only its own
disjoint PNGs. Use any of them as the template:

1. `clearAll()` then a studio setup with a camera, transparent film, and
   key/fill/rim area lights.
2. Build the item from primitives, rotate to a 3/4 angle, then auto-frame:
   ```js
   await ba.camera.fit({ objects: names, fill: 0.78, apply: true });
   await ba.render.frame({ path: 'assets/icons/icon_<item_id>.png' });
   ```
3. Output contract: **256 × 256 RGBA PNG, transparent background**, item fills
   ~72–82% of frame, never clipped. `IconLibrary` auto-discovers
   `res://assets/icons/icon_<item_id>.png` (no GDScript edits).
4. QA with an image contact sheet:
   ```js
   await ba.render.contact_sheet({
     path: '/tmp/baku_qa/sheet_icons.png',
     images: renderedPaths, tile_width: 256,
   });
   ```
   Check readability at small sizes against the dark slate UI.

### Combat animation flipbooks (`assets/animations/combat/<style>.png`)

The duel screen's `CombatantRig` also plays optional Baku-rendered 3D
flipbooks during `attack`/`cast` states, with fallback to the procedural
rig when a strip is missing. Contract: 6 styles (`slash`, `thrust`, `heavy`,
`claw`, `bow_release`, `cast`), 8 frames of 320×320 in a 2560×320 RGBA strip,
facing screen-right, feet anchored at cell `(160, 288)`. Scripts:
`tools/baku/render_combat_anim_melee.js`, `render_combat_anim_beasts.js`,
`render_combat_anim_ranged.js`, assembled with `magick +append` via the
companion `assemble_combat_anim_*.sh`. Specialized critical-hit strips
(`crit_<style>.png`) use `tools/baku/render_combat_anim_crit_<style>.js` +
`assemble_combat_anim_crit_<style>.sh` and are auto-selected when
`CombatantRig` receives `{"crit": true}` (fallback: normal strip → procedural).
Full contract in `docs/BAKU_ART_PIPELINE.md` §3.1.

## 5. Godot Import & Verification

After creating/updating assets:

```bash
mkdir -p /tmp/godot_xdg
XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --import --quit
XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --script res://tests/test_runner.gd -- --suite test_map_visual_upgrade
XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --script res://tests/test_runner.gd -- --suite test_performance_guards
```

Optional in-game screenshot check on GPU/Wayland:
`XDG_DATA_HOME=/tmp/godot_xdg godot --path . -- --map demo_skirmish --seed 1337 --screenshot /tmp/baku_qa/after_demo_skirmish.png`.

## 6. Psychoscript Gotchas

- Operators take keyword arguments as one object:
  `bpy.ops.mesh.primitive_uv_sphere_add({radius: 1, location: [0, 0, 1]})`.
- Mathutils has no operator overloading: use `v.mul(2)`, `v.add(u)`,
  `m.matmul(v)` — `v * 2` throws.
- Collections: `D.objects.get(name)`, `D.materials.new(name)`; missing key is
  `null`. Compare identity with `===`.
- Blender 5.3: use named sockets (`Base Color`, `Roughness`, `Metallic`,
  `Emission Color`, `Emission Strength`); `ShaderNodeMix` by socket names;
  `mesh.calc_loop_triangles()` before reading `loop_triangles`.
- `ob.matrix_world` refreshes only after `C.view_layer.update()`.
- Results over 32 KiB set `result` to `null`; read `result_file` or return less.
  Check `warnings` and `problems` in the script output.

## 7. When to Load the Full Upstream Skill

Open `.agents/skills/baku/SKILL.md` (and its `references/js.md`,
`references/animation.md`, `references/scene.md`) only for things outside the
prop/mini/icon loop: complex modifiers/bulk mesh ops, camera solve, animation
and keyframes, physics/fluid bakes, extension packages, film `ba edit`
assembly, audio mixing, or multi-agent task stores. Prefer reading the
relevant section rather than loading the whole skill.
