# Baku Art Pipeline — Headless Blender 5.3 Asset Guide

This repository uses **Baku** (`ba`, headless Blender 5.3 via Psychoscript JS) to author stylized low-poly 3D board props (`.glb`) and consistent 3D-rendered transparent 2D item/HUD icons (`.png`) without manual GUI work or inconsistent AI raster artifacts.

For day-to-day prop, miniature, and icon work, start with the short project-local cheat sheet [`../.agents/skills/baku-game-art/SKILL.md`](../.agents/skills/baku-game-art/SKILL.md) — it distills the session/script/export/QA loop and points back to the upstream skill only for advanced Blender work.
For advanced Blender APIs or when debugging a `ba` call, consult `.agents/skills/baku/SKILL.md` and `.agents/skills/baku/references/js.md` before writing Psychoscript.

---

## 1. Runtime & Session Discipline

- Binary: `ba` (installed at `~/.local/bin/ba`, backed by `~/.local/share/baku/current/`).
- Always set `BAKU_RUNTIME_DIR=/tmp/baku` in scripted/sandboxed runs so sockets stay short and writable.
- **One named session per agent/worker:** Never share a `--session <name>` across concurrent subagents (each session runs one command at a time).
  - Example names: `--session ds-baku-struct`, `--session ds-baku-nature`, `--session ds-baku-icons`.
- **Always shut down your session when done** to free GPU/RAM:
  ```bash
  BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session <name> session.shutdown
  ```
- **Keep source scripts in `tools/baku/`:** Every exported `.glb` or rendered `.png` must be reproducible from a committed Psychoscript module under `tools/baku/`.

---

## 2. 3D Tactical Board Prop Contract (`assets/models/props/*.glb`)

Props are instantiated by `TerrainProps` (`src/view/terrain_props.gd`) inside each tile's `BiomeProps` child node, anchored at the tile's `top_y` surface.

### Coordinate System & Footprint
- **Tile unit size:** `1.0 × 1.0` meters in Blender X/Y (maps 1:1 to `tile_size = 1.0` in Godot X/Z).
- **Grounding:** Resting base of the prop sits at **Blender `Z = 0.0`** (exports to glTF/Godot **`Y = 0.0`**). Add a tiny `-0.015` skirt overlap only where needed to prevent floating seams on beveled tile caps.
- **Passable vs. Impassable Silhouette Rule (CRITICAL):**
  - **Passable tiles where units stand** (`fort`, `forest`, `burning_forest`, `rubble`): keep the **central `0.48 × 0.48` tile core open or low-profile (`Z <= 0.14`)** so 2D billboarded unit sprites standing at `(0, 0)` are never buried inside solid geometry! Frame walls, corner turrets, trees, torches, and boulders cleanly around the tile perimeter/corners.
  - **Single-tree scatter props** (`prop_pine.glb`, `prop_oak.glb`): centered at `(0, 0, 0)` with canopy radius `~0.24–0.32` and height `~0.65–0.90` so `TerrainProps` can place 2–3 trees cleanly at tile corners/edges around an open center.
  - **Impassable obstacle tiles** (`mountain`, `cracked_wall`, `barricade`): may heroically occupy the full `±0.46` footprint and center up to `Z = 0.75–1.15`.

### Performance, Materials & Export Rules
- **Single joined multi-material mesh per `.glb`:** Apply modifiers (bevels, arrays) and join all parts of a prop (`bpy.ops.object.join`) into **one single mesh object** before calling `ba.asset.export`. This guarantees **1 `MeshInstance3D` per prop** in Godot, keeping `test_performance_guards` and `test_map_visual_upgrade` node budgets super lean.
- **Triangle budget:** `≤ 2,500` triangles per prop (stylized faceted / beveled low-poly aesthetic matching our 2.5D diorama).
- **Material budget:** `≤ 6` Principled BSDF materials per prop; rich, grounded fantasy colors (avoid pure white `> 0.90` albedo so directional sunlight never blows out highlights). Use modest roughness (`0.55–0.88` for stone/wood/foliage, `0.30–0.45` metallic for iron/gold) and emissive accents (`Emission Strength 2.5–5.5`) only for flames/crystals/runes.
- **Clean export:** Pass explicit `objects: [joinedMesh.name]` to `ba.asset.export({ path, format: 'GLB', objects, apply_modifiers: true })` — **never export lights, cameras, or preview ground discs**.
- **Avoid n-gon tangent warnings:** Keep faces tris/quads (e.g., use `fill_type: 'TRIANGLE_FAN'` or triangulate/bevel cylinder caps) when practical, though Godot imports cleanly either way.

### Visual QA Before Finishing
- Render a 4-angle contact sheet (`Hero 3/4`, `Front`, `Rear`, `Tactical Top`) to `/tmp/baku_qa/sheet_<prop>.png` via `ba.render.contact_sheet` and inspect for floating parts, gaps, clipping, or washed-out colors.

---

## 2.1 3D Character Tabletop Miniatures (`assets/models/units/mini_<key>.glb`)

`UnitView` (`src/view/unit_view.gd`) loads optional stylized low-poly 3D tabletop miniature figurines from `res://assets/models/units/mini_<key>.glb`, mounted inside `_sprite_holder` at `PEDESTAL_HEIGHT`, with seamless fallback to 2D `Sprite3D` billboards when absent.

### Miniature Proportions & Export Contract
- **Scale & Grounding:** Feet/hooves rest cleanly at **Blender `Z = 0.0`** (exports to Godot `Y = 0.0` atop the unit's faction pedestal disc). Total height **`~0.92–1.08` meters** for infantry/casters (`~1.12–1.22` m for mounted cavalry/wyvern/bosses) so miniatures match `TARGET_SPRITE_HEIGHT = 1.02` and clear the overhead HP bar (`Y = 1.30`) without overlapping!
- **Footprint:** Keep boots/hooves/weapon tips cleanly within `±0.42` X/Y so adjacent units never interpenetrate.
- **Facing:** Character faces **Blender `-Y`** (exports to Godot **`+Z`** forward — facing the default tactical camera cleanly!).
- **Single joined multi-material mesh:** Bake bevels via evaluated depsgraph (`meshes.new_from_object`) and join all parts into **one single mesh object** before `ba.asset.export` (`format: 'GLB'`, `objects: [joined.name]`, `apply_modifiers: true`).
- **Budgets:** **`≤ 2,800` triangles** and **`≤ 7` Principled BSDF materials** per miniature.
- **Silhouette & Readability:** Heroic slightly chunky tabletop-RPG proportions (like *Fire Emblem* / *Final Fantasy Tactics* / *HeroForge* miniatures): bold readable class weapons, capes/hoods/helms/plumes/mounts, clear warm skin tones & rich armor/fabric contrast so every class is recognizable at a glance from tactical camera height!
- **QA:** Render a 4-angle contact sheet (`Hero 3/4`, `Front`, `Rear`, `Tactical Top`) to `/tmp/baku_qa/sheet_mini_<key>.png`.

### Character-Specific Minis & Class Coverage
`UnitView._resolve_mini_key()` prefers the unit's own figure, `mini_<key>.glb`, while the unit is in its starting class (key = `model_id` of the map spawn, else `model_id` of the character, else the character id; see DATA_SCHEMAS.md), then `mini_<active_class_id>.glb`, then the `MINI_CLASS_FALLBACKS` table, and finally the 2D billboard. All 37 roster/named characters have character-specific minis (`tools/baku/build_chars_*.js`), and all 20 classes have a class mini (the 4 previously-missing classes — `berserker`, `ironbreaker`, `goblin_shaman`, `frost_warden` — are built by `build_chars_trials_classes.js`). Character minis follow the same budgets/grounding/facing contract as class minis; the generic class scripts remain the fallback for class changes.

All 76 miniatures are now built in plain Python with the parts kit `tools/mini_mesh/kit.py`, one script `tools/mini_mesh/build_<name>.py` per figure (the eight classes of the new recruits share the script of their character). `build_wyvern_rider.py` takes the wyvern from the present `.glb` and builds the rider. The scripts in the tables below made the former figures; running them would overwrite the present ones.

| Script | Minis |
| :--- | :--- |
| `build_hero_minis.js` | class minis: `vanguard`, `archer`, `mage`, `cleric`, `dancer` (+ `class_cleric.png`, `class_dancer.png`) |
| `build_martial_minis.js` | class minis: `knight`, `cavalier`, `brigand`, `paladin`, `wyvern_rider` |
| `build_boss_and_mod_minis.js` | class minis: `dark_mage`, `night_ranger`, `lantern_warden`, `skeleton_warrior`, `frost_monarch`, `veil_queen` |
| `build_chars_base.js` | `rowan`, `lyra`, `maren`, `brigand_1`, `cavalier_1` |
| `build_chars_leads.js` | `archer_1`, `knight_boss`, `wren`, `cedric`, `faye` |
| `build_chars_nightwatch.js` | `armory_reaver`, `armory_acolyte`, `seren`, `draven`, `veil_queen` |
| `build_chars_frost_desert.js` | `eira`, `ice_king`, `frost_caster`, `goblin_raider`, `orc_warlord` |
| `build_chars_bestiary_a.js` | `thrain`, `aldric`, `krex`, `rattlebones`, `boneguard` |
| `build_chars_bestiary_b.js` | `malakor`, `zogzog`, `brug_chieftain`, `vexis`, `crag` |
| `build_chars_citadel.js` | `dune_duelist`, `garrison_captain`, `citadel_warden`, `wall_archer`, `trial_sentinel` |
| `build_chars_trials_classes.js` | `trial_reaver`, `trial_commander` + missing class minis `berserker`, `ironbreaker`, `goblin_shaman`, `frost_warden` |

### v2 Detail & Uniqueness Iteration Modules (`tools/baku/iterate_*.js`)
All 56 miniatures were subsequently rebuilt through 28 parallel iteration modules — `iterate_char01.js` … `iterate_char18.js` (37 character minis, 2–3 per module) and `iterate_class01.js` … `iterate_class10.js` (19 generic class minis, `veil_queen` handled by `iterate_char07.js`). These modules are self-contained (copyable helper toolkit + builders + in-script tri/material/height/grounding/footprint validation + 4-angle QA sheets under `/tmp/baku_qa/iterate_<key>.png`) and overwrite only their assigned `mini_<key>.glb` files. They produced richer heraldry, sculpted hair/faces/beards, layered armor/cloth folds, ornate weapons/shields, distinct palettes/silhouettes for every generic class, and clearer separation between class-generic and character-specific minis; all remain within ≤ 2,800 tris / ≤ 7 materials. Run any module in its own session via the usual `ba --session <name> script --root <repo> tools/baku/iterate_<group>.js` command (do not share sessions across concurrent workers).

---

## 3. 3D-Rendered 2D Item & HUD Icons (`assets/icons/icon_<id>.png`)

> The game now shows painted icons on a shared enamel plate (`tools/item_icons/compose.py`). This section describes the former rendered ones; running these scripts overwrites the painted icons.

`IconLibrary` (`src/ui/icon_library.gd`) automatically discovers `res://assets/icons/icon_<item_id>.png` with zero GDScript edits. All **69** bundled icons (item icons, category fallbacks, class-emblem badges, HUD badges, Grand Armory and Nightwatch items) are rendered through Baku; the old 32/64px flat SVG icons are superseded.

### Icon Render Contract
- **Resolution & Format:** `256 × 256` RGBA PNG with transparent background (`C.scene.render.film_transparent = true`, `C.scene.render.image_settings.color_mode = 'RGBA'`).
- **Framing:** Orthographic or crisp 65mm perspective camera tilted at a classic tactical RPG 3/4 diagonal angle; item fills **~72–82%** of the frame with clean padding on all 4 edges (never clipped).
- **Lighting:** Warm key light + crisp cool rim light + gentle fill so every weapon/consumable/staff silhouette pops sharply against dark slate UI panels (`TacticalUiTheme`) even when downscaled to `32×32` in menus.
- **QA:** Render a contact sheet tiling all generated icon PNGs (`ba.render.contact_sheet({ path: '/tmp/baku_qa/sheet_icons.png', images: [...] })`) and inspect readability at small size.

### Icon Generator Modules (`tools/baku/render_icons_*.js`)
Each module is self-contained (camera/light studio plus 3D builders) and writes only its own icons, so workers can run in parallel with separate `--session` names and disjoint output sets:

| Script | Icons |
| :--- | :--- |
| `render_item_icons.js` | 7 base items: `torch`, `antidote`, `horseslayer`, `venom_blade`, `heal_staff`, `mend_staff`, `ward_tonic` |
| `render_icons_blades.js` | 6 swords: `armorslayer`, `fencing_sword`, `iron_sword`, `piercing_rapier`, `scimitar`, `steel_sword` |
| `render_icons_heavy.js` | 7 heavy weapons: `oathkeeper_blade`, `titan_greatsword`, `berserker_axe`, `executioner_axe`, `hand_axe`, `iron_axe`, `reaper_axe` |
| `render_icons_polearms.js` | 6 lances: `guardian_lance`, `halberd_lance`, `iron_lance`, `javelin`, `lantern_spear`, `short_spear` |
| `render_icons_bows.js` | 5 bows: `iron_bow`, `longbow`, `moonlit_bow`, `recurve_bow`, `stalker_bow` |
| `render_icons_tomes_storm.js` | 6 tomes: `aether_tome`, `fire_tome`, `firestorm_tome`, `gale_tome`, `tempest_tome`, `thunder_tome` |
| `render_icons_tomes_arcane.js` | 5 tomes: `dusk_tome`, `meteor_tome`, `miasma_tome`, `radiant_tome`, `starlight_tome` |
| `render_icons_trinkets.js` | 6 accessories/reagents: `hunter_talisman`, `iron_ring`, `sage_circlet`, `speed_charm`, `moon_herb`, `phoenix_feather` |
| `render_icons_cloaks.js` | 4 wearables: `bulwark_cloak`, `desert_cloak`, `shadow_cloak`, `windstep_boots` |
| `render_icons_consumables.js` | 4 consumables: `field_tonic`, `herb_salve`, `royal_elixir`, `vulnerary` |
| `render_icons_categories.js` | 7 category/class-emblem fallbacks: `cat_accessory`, `cat_axe`, `cat_bow`, `cat_consumable`, `cat_lance`, `cat_sword`, `cat_tome` |
| `render_icons_badges.js` | 6 HUD/class badges: `boot`, `effective`, `hp_heart`, `shield`, `tri_down`, `tri_up` |

Run a module with its own session, then shut the session down:
```bash
BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-ic-<group> \
  script --timeout_ms 600000 --root <repo> tools/baku/render_icons_<group>.js
BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-ic-<group> session.shutdown
```
The legacy SVG generators under `tools/armory_art/` and `tools/nightwatch_art/` are retained only for historical SVG sources/preview sheets; they refuse to overwrite `assets/icons/` unless explicitly forced with `--force-legacy`.

---

## 3.1 Baku Combat Animation Flipbooks (`assets/animations/combat/<style>.png`)

The side-view `CombatAnimationScreen` draws procedural `CombatantRig` fighters, and during `attack`/`cast` states optionally swaps the procedurally drawn body for a Baku-rendered 3D flipbook when `res://assets/animations/combat/<style>.png` exists and is imported. Missing/unimported strips fall back to the procedural rig.

### Flipbook Contract
- **Styles (6):** `slash`, `thrust`, `heavy`, `claw`, `bow_release`, `cast` (matching `CombatAnimationScreen._resolve_attack_style` / `CombatantRig` style opts).
- **Layout:** one horizontal RGBA PNG strip per style: **8 frames left-to-right, 320×320 per cell → 2560×320**, transparent background, 8-bit RGBA.
- **Facing & camera:** fighter faces screen-right (+X in Blender). Fixed orthographic side camera at `[0, -6, 0.68]`, target `[0, 0, 0.68]`, `ortho_scale = 1.7`; feet on `z = 0` map to approximately `(160, 288)` in every 320×320 cell.
- **Timing:** 8 frames span phase 0→1: frames 1–2 anticipation/windup, 3–6 active strike with emissive 3D trail/VFX meshes, 7–8 recovery. Full body, weapon, and VFX stay inside the cell with ≥4 px transparent margin.
- **Real 3D only:** articulated primitive/beveled 3D fighter + emissive 3D arc/orb/projectile geometry; no flat 2D overlays or imported images. Warm key + cool rim lighting/AgX look; EEVEE with transparent film (or low-sample Cycles) is fine.
- **Reproducible scripts:** `tools/baku/render_combat_anim_melee.js` (`slash`, `thrust`), `render_combat_anim_beasts.js` (`heavy`, `claw`), `render_combat_anim_ranged.js` (`bow_release`, `cast`). Each renders 8 frames to `/tmp/baku_canim_<group>/` via `ba.render.frame`, builds an 8-frame QA contact sheet, and assembles the final strip with `magick +append` (see the script header / companion `assemble_combat_anim_*.sh`).

### Specialized Critical-Hit Flipbooks (`assets/animations/combat/crit_<style>.png`)
When a strike is a critical hit, `CombatantRig` prefers the six **crit** strips (`crit_slash`, `crit_thrust`, `crit_heavy`, `crit_claw`, `crit_bow_release`, `crit_cast`) over the normal style strip, falling back to the normal strip and then the procedural rig when a crit strip is missing/unimported. Crit strips follow the exact same 2560×320 / 8×320×320 / facing-right / feet-anchor `(160, 288)` contract and contain the larger charge/aura, multi-layer strike trails, impact starburst, debris and aftermath beats. Each crit style has its own script `tools/baku/render_combat_anim_crit_<style>.js` + `assemble_combat_anim_crit_<style>.sh` (run in its own `ds-baku-crit-<style>` session); see `docs/art_showcase/crit_animations_all.png` for the preview sheet.

Run a group in its own Baku session:
```bash
BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-canim-<group> \
  script --timeout_ms 600000 --root <repo> tools/baku/render_combat_anim_<group>.js
BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-canim-<group> session.shutdown
```
After adding/replacing strips, run `XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --import --quit` so `CombatantRig` can load them, then run the combat cinema + Baku combat animation test suites.

---

## 4. Godot Integration & Verification

1. **Optional `.glb` loading with procedural fallback:**
   - `TerrainProps` caches `PackedScene`s from `res://assets/models/props/prop_<key>.glb` via `ResourceLoader.exists(path)` + `load(path)`.
   - If a `.glb` is absent or not yet imported, `TerrainProps` seamlessly falls back to its procedural mesh builders so unit tests and minimal mods never break.
   - Keep `TerrainProps` node naming contracts intact where tests check prefixes (e.g., `forest` still spawns `Pine_*`, `Oak_*`, `Bush_*`, `MossRock_1`).
2. **Import & Verify after adding/updating assets:**
   ```bash
   mkdir -p /tmp/godot_xdg
   XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --import --quit
   XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --script res://tests/test_runner.gd -- --suite test_map_visual_upgrade
   XDG_DATA_HOME=/tmp/godot_xdg godot --headless --path . --script res://tests/test_runner.gd -- --suite test_performance_guards
   ```
3. **In-game Before/After Visual Check (on GPU/Wayland):**
   ```bash
   XDG_DATA_HOME=/tmp/godot_xdg godot --path . -- --map demo_skirmish --seed 1337 --screenshot /tmp/baku_qa/after_demo_skirmish.png
   ```
