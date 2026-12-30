# Noname Tactical RPG

**A moddable, data-driven Fire Emblem-style turn-based tactical RPG built in Godot 4.8 (standard GDScript, no .NET).**

Noname Tactical RPG pairs a pure, headless `RefCounted` simulation core (deterministic seeded RNG, snapshot rollback, replay logs, objective-driven battles, scheduled reinforcements, difficulty presets, fog of war) with a rotatable 2.5D diorama board, grounded weighted unit locomotion, a procedural articulated combat theatre, cinematic story cutscenes, per-map progress and ranks, and a fully procedural audio engine (44 synthesized SFX, 6 looping biome ambiences, and 5 looping music tracks). All content — maps, classes, characters, items, skills, terrains, objectives, cutscenes, rulesets, difficulty presets — lives in layered JSON packs under `data/base/` and `mods/`, so new campaigns and art can be added without touching code.

**At a glance:** 8 data packs, 14 playable maps (rout, defeat-boss, survive-turns, seize; 2 with fog of war), 31 classes, 57 characters each with a unique sprite, 3 difficulty presets, per-map progress/rank persistence, 3-faction alliances, destructible terrain, 10 generated backdrops, 61 character portraits, 75 sprite PNGs (55 unit sprites + 20 class fallbacks), 69 Baku-rendered 256×256 item/HUD icons, 76 3D unit miniatures (one for every character and class), 12 Baku-rendered 3D combat flipbooks (6 normal + 6 specialized crit), 10 seamless 512px terrain textures, reproducible local art generators, a headless AI playtest simulator, and 50 automated headless test suites.

---

## Table of Contents
1. [Quick Start](#quick-start)
2. [Controls](#controls)
3. [Gameplay Features](#gameplay-features)
4. [Maps & Mod Packs](#maps--mod-packs)
5. [Art, Audio & Tools](#art-audio--tools)
6. [Architecture Overview](#architecture-overview)
7. [Testing & Verification](#testing--verification)
8. [Troubleshooting & FAQ](#troubleshooting--faq)
9. [Documentation & Workflow Links](#documentation--workflow-links)
10. [License](#license)

---

## Quick Start

### Requirements
- **Godot 4.8** standard build (GDScript, **not** the .NET/Mono build). `project.godot` declares features `"4.8", "GL Compatibility"` and uses the GL Compatibility renderer (1280×720 base viewport, `canvas_items` stretch, aspect `expand`).
- A desktop session or virtual display (e.g. `xvfb-run`) for visual play, cutscenes, and screenshots; the simulation, playtest simulator, and tests run fully headless.
- Optional for art regeneration: `python3` (stdlib) + ImageMagick 7 (`magick`); the Grand Armory and Nightwatch icon generators additionally use `librsvg`/`cairo` and ImageMagick.
- Optional: `python3` for quick JSON syntax validation of data packs.

### Run the Game
```bash
# Import assets and refresh the class_name cache (first run or after adding scripts/art)
godot --headless --path . --import --quit

# Launch the normal game (title screen -> choose map -> Start Skirmish)
godot --path .
```

Optional user arguments after `--` (parsed by `src/main.gd::_parse_cli_args`):
```bash
# Choose the map used for the title-screen 3D backdrop; with --screenshot, starts that map directly.
# Unknown map IDs fall back to the first registered map.
godot --path . -- --map dusk_marsh

# Boot straight into battle (skipping the title screen and intro cutscenes), select the first
# player unit, wait a few frames, save a PNG, and quit.
godot --path . -- --screenshot /tmp/tactics_preview.png

# On headless Linux with no display, capture via a virtual framebuffer:
xvfb-run -a godot --path . -- --screenshot /tmp/tactics_preview.png

# Headless mode still accepts --screenshot but prints SCREENSHOT_SKIPPED_HEADLESS and exits 0.
```

`--map <map_id>` expects a map **ID** (e.g. `dusk_marsh`, `demo_skirmish`, `frostspire_pass`); without `--screenshot` it sets the map rendered behind the title screen, and the title screen still lets you pick any of the 14 loaded maps from its selector. Intro and outro cutscenes are skipped in headless mode, in presenter fast mode, in `--screenshot` instant-battle mode, and when `Cutscenes` is toggled OFF in settings.

### Headless Tests
```bash
# Run every suite discovered in res://tests/test_*.gd (30 suites currently)
godot --headless --path . --script res://tests/test_runner.gd

# Run a single suite by file basename
godot --headless --path . --script res://tests/test_runner.gd -- --suite test_combat_cinematics
```
The runner exits `0` only when all suites pass with zero failed assertions, and discovers suites dynamically (`test_runner.gd` and `test_context.gd` are excluded helpers).

### Parse Check & Layer Isolation
From `.agents/skills/godot-headless-verify/SKILL.md`:
```bash
# Strict GDScript parse/type check of the orchestrator entry script
godot --headless --path . --check-only --script res://src/main.gd

# Layer-isolation audit: src/data and src/core must never touch scene-tree/Node types
grep -rnE '\b(extends\s+(Node|Node2D|Node3D|Control|CanvasItem|Sprite3D|Camera3D)|SceneTree|get_tree\(|add_child\()' src/data src/core || echo "Layer isolation OK"
```
Repeat `--check-only` for any new standalone entry script not referenced by `src/main.gd`.

### Tools: Playtest Simulator & Art Generators
```bash
# Headless AI-vs-player balance simulator (discovers all 14 loaded maps)
godot --headless --path . --script res://tools/playtest/playtest_sim.gd

# Narrow a run (options: --seeds N, --max-turns M, --map id[,id], --out <path>,
# --policy auto|ai, --seed-base N, --help)
godot --headless --path . --script res://tools/playtest/playtest_sim.gd -- \
  --seeds 8 --max-turns 25 --map demo_skirmish,dusk_marsh

# Regenerate all generated illustration/portrait/sprite art
# (10 backdrops, 26 portraits, 19 unit sprites, 18 class fallbacks, 1 title strip)
./tools/art/build_all.sh

# Regenerate the 10 seamless 512px terrain textures + preview sheet + seam report
python3 tools/tile_art/generate_tiles.py

# Render the former 69 icons (one script per subject group); this overwrites the painted ones
# (see docs/BAKU_ART_PIPELINE.md section 3 for the full module table)
BAKU_RUNTIME_DIR=/tmp/baku ~/.local/bin/ba --session ds-baku-ic-blades \
  script --timeout_ms 600000 --root . tools/baku/render_icons_blades.js
```

---

## Controls

All controls are semantic actions owned by `InputConfig` / `InputRouter` (`src/input/`). Keyboard, mouse, and gamepad work simultaneously; the active device is auto-detected and the HUD hint bar updates accordingly.

### Default Bindings

| Semantic Action | Keyboard / Mouse | Gamepad | In-Game Use |
| :--- | :--- | :--- | :--- |
| `confirm` | Enter, Space, Z | A | Select tile/unit, confirm menu item, advance cutscene / combat |
| `cancel` | Esc, Backspace, X, Right Mouse Button (tap) | B | Cancel/back, close menus, skip cutscene / combat animation |
| `move_up` | W, Up Arrow | D-Pad Up (or Left Stick) | Move board cursor / menu focus |
| `move_down` | S, Down Arrow | D-Pad Down (or Left Stick) | Move board cursor / menu focus |
| `move_left` | A, Left Arrow | D-Pad Left (or Left Stick) | Move board cursor / cycle map on title |
| `move_right` | D, Right Arrow | D-Pad Right (or Left Stick) | Move board cursor / cycle map on title |
| `camera_rot_left` | Q | LB (Left Shoulder) | Snap-rotate camera 90° left |
| `camera_rot_right` | E | RB (Right Shoulder) | Snap-rotate camera 90° right |
| `camera_zoom_in` | `=`, Page Up, Mouse Wheel Up | — (not bound by default) | Zoom camera in |
| `camera_zoom_out` | `-`, Page Down, Mouse Wheel Down | — (not bound by default) | Zoom camera out |
| `danger_zone` | Tab | Y | Toggle enemy threat-range overlay |
| `inspect` | I | X | Open unit inspect panel (or terrain summary toast) |
| `rollback` | U, R | Back / Select | Undo last action(s) |
| `end_turn` | T | Right Stick click (R3) | End Player Phase |
| `pause` | F1, P | Start | Open Pause & Controls menu |

Note: keyboard `A` is `move_left`; gamepad `A` (South button) is `confirm`.

### Mouse, Camera & HUD Interaction
- **Left click** a tile/unit: select, move, confirm target, or click through menus/briefing controls.
- **Hover** the mouse over the board to move the cursor.
- **Right-click tap** = `cancel` (board, cutscene skip, animation skip). Pressing and **dragging with the right button** (past a 6 px threshold) pans the camera instead of cancelling. In the Pause/Controls menu, right-click always cancels an active rebind capture.
- **Middle-mouse drag** pans the camera. **Mouse wheel** zooms in/out.
- Direction keys/stick repeat with a 0.28 s initial delay and 0.11 s interval; left stick deadzone is 0.45.
- **HUD panels absorb pointer input:** hovering/clicking over HUD panels (turn banner, objective panel, unit/terrain cards, hints bar, minimap, result overlay) never clicks through to the board underneath. The hints bar is width-constrained (max 560 px) and wraps within 1280×720.

### Title Screen & Mission Briefing
- Title screen shows the live 2.5D board backdrop plus generated title hero art (`assets/backdrops/backdrop_title.png`, `assets/ui/title_silhouette.png`) with procedural fallbacks.
- Controls: map selector showing every loaded map (14 with all packs), `Continue Suspend Save` (only shown when `user://saves/suspend_save.json` is valid), `Start Skirmish`, `Controls & Bindings`, `Quit`. Up/down moves focus, left/right cycles the map selector when focused, confirm/click activates.
- **MISSION BRIEFING panel** updates with the selected map and shows:
  - Objective type tag and label, force counts (Player / Allied / Enemy), enemy threat total (initial + reinforcements with breakdown), commander name for `defeat_boss` maps, listed reinforcement waves (turn and phase, capped with "+N more"), and whether an intro cutscene briefing exists.
  - **Progress status** from `ProgressManager`: `Not yet cleared` or `Cleared ✓ — Best Rank X · Best N turns · M clears` (fields shown when available).
  - **Fog note:** `FOG OF WAR — hidden enemies until scouted` on maps that enable fog.

### Menus, Remapping & In-Game Overlays
- **Pause & Controls menu** (`pause` in battle, or `Controls & Bindings` on the title screen):
  - Battle actions: `Resume`, `End Turn`, `Rollback / Undo`, `Save & Suspend`.
  - System actions: `Reset Controls to Defaults`, `Return to Title`, `Quit`.
  - **Gameplay Settings** (all persisted immediately to `user://settings.json`):
    - `Combat Animations: ON/OFF` — toggles the side-view `CombatAnimationScreen` vs. on-map presentation.
    - `Sound FX: ON/OFF` — mutes/unmutes `SfxBank` and `AmbienceLayer` (music is controlled separately).
    - `Difficulty: Story/Normal/Trial` — cycles presets; applies to **new battles** started after the change.
    - `Cutscenes: ON/OFF` — gates intro/outro story cutscenes.
    - `Music: ON/OFF` — enables/disables `MusicLayer`.
    - `Animation Speed: 0.5x/1.0x/1.5x/2.0x` — cycles animation speed (stored in `animation_speed`, clamped 0.5–3.0). It scales both the side-view combat theatre and on-map presentation (movement, attack styles, combat beat waits, and enemy-phase pacing).
  - **Controls Remapping:** every semantic action row has a `Rebind` button. The next key, mouse button, or gamepad button pressed becomes that action's primary binding; **Esc or Right-Click cancels capture without changing bindings**; **a key/button already owned by another action is rejected** with a status message so primary bindings stay conflict-free. Successful rebinds apply immediately and auto-save to **`user://controls.json`**.
- **HUD quick-action buttons** (top-left turn banner): `End Turn`, `Undo`, `Danger Zone`, `Menu`. The battle result overlay offers `Restart Battle` and `Return to Title` (confirm activates the focused button; `rollback` is also accepted during the result/outro state to rewind past defeat/victory if undo history exists). On victory the overlay shows the **rank badge** (`RANK S/A/B/C`) plus a detail line (`Turns N • Survivors A/B • Difficulty: ...`); on defeat the detail line is still shown without a rank badge.
- **Objective panel:** shows the current battle objective label, live progress text, complete state, and a `FOG OF WAR` tag when fog is active.
- **Reinforcement banner:** flashes across the HUD when a reinforcement wave spawns (e.g. `REINFORCEMENTS — ENEMY (2)`), paired with the `reinforcements` SFX and on-board spawn-in beats.
- **Interactive minimap** (top-right): rendered from the current `BattleState` (terrain, units, camera/cursor marker). **Click or drag** on it to move the board cursor and focus the camera continuously; click the `–` / `+` header button to collapse/expand. When fog of war is active, unseen hostile markers are hidden and unrevealed/explored tiles are dimmed. Hidden on the title screen and while another blocking UI screen is open.
- **Action menu** (on a player unit after move/selection): `Attack`, `Strike Terrain` (only when destructible/transformable terrain is in range), `Items & Gear`, `Trade` (only when adjacent to an ally), `Wait`. The selection marker slides between rows with a short pulse on focus (no continuous per-frame bob).
- **Inspect panel:** read stats, skills, equipment, and inventory; for an actionable player unit it also offers a **Class Change** section.
- **Story cutscene screen (`StoryCutsceneScreen`):** letterboxed modal with typewriter text (40 chars/sec), location/backdrop art with slow drift, portrait art, and dialogue / narration / title-card beats. `confirm` (Enter/Space/Z/gamepad A) or **left-click** completes the typewriter or advances to the next beat; `cancel` (Esc/X/gamepad B) or **Right-Click** skips the whole cutscene. On-screen hint: `Enter/Space advance • Esc skip`.
- **Combat animation screen:** during `CombatAnimationScreen` playback, `Esc`, `cancel`, Right-Click, or clicking outside the panel skips the rest of the animation after an 80 ms grace period; `confirm`/left-click skips after a 240 ms grace period. Playback speed follows the `Animation Speed` setting (0.5x/1.0x/1.5x/2.0x).

---

## Gameplay Features

### Turn Flow, Factions & Objectives
- **Phase-based turns** (`PhaseTurnScheduler`): Player → Enemy → Ally phases; any faction other than `player` is driven by `AiController` during its phase.
- **Three-faction alliances:** `player` and `ally` are allied and both hostile to `enemy` (e.g., `border_citadel` deploys player, ally, and enemy forces). Allied units can secure `seize` tiles, and player-allied AI units route toward seize tiles.
- **Battle objectives** (data-driven via each map's optional `objective` block; defaults to `rout`):
  - `rout` — defeat all hostile (enemy) units; also completes if there are zero living hostiles at setup.
  - `defeat_boss` — defeat the unit whose `unit_id` matches `boss_id` (validation accepts a top-level spawn or a reinforcement spawn).
  - `survive_turns` — victory once the turn number exceeds `turns` (e.g. survive 6 turns by completing turn 6 and reaching turn 7).
  - `seize` — victory when a living player- or ally-faction unit stands on (`tile_x`, `tile_y`).
- Objective completion emits `battle_ended` with `winner_faction` (`"player"` or `"ally"`); the HUD/controller treat both as a win. Defeat occurs when all `player` units fall (or all allies if no player units exist).
- **Objective summary for HUD:** `BattleState.get_objective_summary()` returns `{type, label, completed, progress}` (e.g., `Enemies remaining: N`, `Boss defeated`, `Turns survived: 3/6`, `Seize (12, 4)` / `Tile secured`). On a final-turn `survive_turns` loss, progress can read `N/N` with `completed=false` because victory requires the turn number to exceed `turns`.
- **Reinforcements:** map `reinforcements[]` entries spawn once at the start of a matching faction phase when `turn_number >= entry.turn` (empty `phase` matches any phase). Spawns use the map spawn schema; occupied or invalid tiles are skipped/relocated to the nearest free passable tile; an entry that spawned nothing stays retryable on a later matching phase. Spawning emits `reinforcements_arrived` (`turn`, `faction`, `unit_ids`), is persisted in snapshots (`triggered_reinforcements`), is undone and retriggerable by rollback, and newly spawned units are added to `units`/`unit_order`.
- **Story cutscenes:** each `MapDef` may define `intro_cutscene`, `outro_victory`, and `outro_defeat` beat arrays (`dialogue`, `narration`, `title_card`, with speaker, portrait, side, background, title/subtitle, and optional SFX). In display mode `src/main.gd` plays the intro after battle setup and the outro before the final result overlay; cutscenes are skipped in headless/fast/`--screenshot` mode and whenever `GameSettings.cutscenes_enabled` is off. Cutscenes are strictly presentational and never mutate `BattleState`.
- **Deterministic RNG:** every action runs through a seeded `BattleRng` (default seed `1337` in `src/main.gd`); each successful `BattleCommand` pushes a snapshot including RNG state.

### Difficulty Presets
- `ruleset.json` defines `difficulty_presets` (parsed into `RulesetDef.difficulty_presets`, read with `RulesetDef.get_difficulty_preset(id)`), and `GameSettings.difficulty_id` (`story` / `normal` / `trial`, default `normal`, persisted in `user://settings.json`, unknown values fall back to `normal`).
- The Pause/Controls `Difficulty` button cycles `Story` → `Normal` → `Trial`. `src/main.gd` applies the current setting to `BattleState.difficulty_id` before `setup()` for each **new** battle; changing difficulty mid-battle does not alter the active battle (and a resumed suspend save keeps the difficulty saved in its snapshot, which tracks `BattleState.difficulty_id`).
- `setup()` resolves `enemy_stat_mult` from the preset and applies it to each hostile-to-player unit via `UnitInstance.difficulty_stat_mult`. That multiplier scales `hp`, `str`, `mag`, `dex`, `spd`, `lck`, `def`, and `res` in `get_effective_stats()` (never `mov` or `con`), affects max HP, forecasts, and combat, persists in unit snapshots, and is also applied to spawned reinforcements. Player and ally units remain unscaled.

| Preset | `enemy_stat_mult` | Notes |
| :--- | :---: | :--- |
| `story` | 0.85 | Relaxed enemy stats for learning the tactics loop |
| `normal` | 1.00 | Intended baseline experience |
| `trial` | 1.15 | Hardened enemies for veterans (stacks conceptually with the Tactical Trials maps) |

### Fog of War
- Maps opt in with `"fog_of_war": true` in `maps/<map_id>.json` (`MapDef.fog_of_war`, default `false`). In the bundled content, only the two Nightwatch maps (`dusk_marsh`, `shadow_citadel`) enable fog; all other maps behave as before.
- **Core rules (`BattleState`):**
  - `is_fog_enabled()` reflects the map flag; with fog disabled, the whole board is visible and explored tiles are empty.
  - Sight uses a Manhattan radius (`ruleset.fog_sight_default`, default 5) around each living unit allied with the queried faction (`get_visible_tiles(faction = "player")`, `is_tile_visible(pos, faction)`), sorted deterministically.
  - `is_unit_visible_to_player(unit_id)` keeps player/ally units always visible; hostile units are visible only while standing on a player-visible tile. Hidden hostile units are filtered out of `get_attackable_enemy_ids` and rejected by attack validation (`Target is hidden by fog of war.`).
  - `get_explored_tiles()` returns the union of tiles ever seen by the player alliance during the battle. Explored tiles are stored JSON-safe in snapshots under `"explored_tiles"` (list of `{x, y}` entries), restored on rollback/suspend resume, and updated after each executed action/setup.
- **Presentation:**
  - `BoardView.set_fog_visibility(visible, explored, enabled)` renders two combined overlay meshes: unrevealed tiles are dimmed at alpha 0.82 and explored-but-not-currently-visible tiles at alpha 0.48. Fog sits at render priority 1 (below danger 2, move 3, attack/terrain-target 4, path 5, cursor 6–7), is preserved across overlay clears, tile rebuilds, and unit syncs, and resets cleanly on board rebuild/disable.
  - Unseen hostile `UnitView`s are hidden (including selection/hover rings, HP bars, class emblem/trim, and contact shadows); visibility is re-applied on rebuild/sync/rollback.
  - The objective panel shows a `FOG OF WAR` tag, the minimap hides unseen hostile markers and dims unrevealed/explored tiles, and the title-screen mission briefing notes fog on the selected map.
- **Limitations:** sight is a plain radius (terrain and walls do not block line of sight), exploration is per-battle (it is saved/restored in suspend snapshots but not accumulated in `user://progress.json`), AI approach scoring does not restrict itself to visible enemies (hidden units still cannot be attacked), and no other bundled map enables fog yet.

### Progress, Ranks & Results
- `ProgressManager` (`src/data/progress_manager.gd`, pure `RefCounted`) persists per-map clear records to **`user://progress.json`** (schema documented in `docs/DATA_SCHEMAS.md` §9):
```json
{
  "schema_version": 1,
  "maps": {
    "demo_skirmish": {
      "cleared": true,
      "clears": 2,
      "victories": 2,
      "best_turns": 7,
      "best_rank": "A",
      "best_difficulty": "normal",
      "last_played_turns": 7,
      "last_rank": "A"
    }
  }
}
```
- **Recording in `src/main.gd`:** when a result is presented (after any victory/defeat outro), the controller computes friendly deaths as the starting living player + ally unit count minus living player + ally units at the end (the starting count is snapshotted so suspend/resume keeps it accurate), computes a rank with `ProgressManager.compute_rank(turns, friendly_deaths)`, and calls `ProgressManager.record_result(map_id, victory, turns, rank, difficulty)` once per battle (using the active battle's `difficulty_id`), then saves to disk. If a finished battle is rolled back and finished again, the result is re-recorded with the new outcome.
  - **Victory:** sets `cleared = true`, increments `clears` and `victories`, lowers `best_turns` when improved, improves `best_rank` under `S > A > B > C`, and records `best_difficulty` as the difficulty of that winning run.
  - **Every result (win or defeat):** updates `last_played_turns` and `last_rank` (defeats record `C` for `last_rank` and do not set/clear victory bests).
- **Rank thresholds (`compute_rank(turns, friendly_deaths)`):**

| Rank | Condition |
| :--- | :--- |
| `S` | 0 friendly deaths and turns ≤ 7 |
| `A` | 0 friendly deaths, or turns ≤ 10 |
| `B` | friendly deaths ≤ 1, or turns ≤ 15 |
| `C` | everything else |

- **UI:**
  - The result overlay (`BattleHud.show_battle_result(victory, summary, rank, detail)`) shows the rank badge on victory and a detail line (`Turns N • Survivors A/B • Difficulty: X`) for both outcomes.
  - The title-screen mission briefing reloads progress on boot/return to title and shows `Cleared ✓ — Best Rank X · Best N turns · M clears` or `Not yet cleared` for the selected map.
  - Corrupt or missing `user://progress.json` loads as empty progress without crashing. Public API: `load_from_disk`, `save_to_disk`, `record_result`, `get_map_record`, `has_cleared`, `list_cleared_maps`, `reset`, static `compute_rank`.

### Class-Driven Units, Identity & Progression
- Units inherit stats, movement type, weapon categories, and unlockable skills from their active class (`classes.json`), layered with personal `stat_mods`, `personal_skills`, and permanent level-up bonuses from their character definition (`characters.json`).
- **Unit appearance resolution (on-board and in combat):** every one of the 57 characters has a unique unit sprite (`assets/sprites/<sprite_id>.png`), and 20 classes have a distinct class fallback sprite (`class_<class_id>.png`); the newer classes belong to one character each and use that character's sprite. `UnitView` and `CombatAnimationScreen` resolve visuals as follows:
  - If the unit's `active_class_id` differs from its character's `starting_class_id` (**class changed**), the active class's sprite (`ClassDef.sprite_id`, e.g. `class_vanguard`, or `class_<active_class_id>`) is used.
  - Otherwise the unit's unique character sprite (`unit.sprite_id`) is used, falling back to the active class sprite and then a procedural faction-tinted monogram emblem.
  - Changing class back (or rollback) restores the unique character sprite live.
- **Class emblem & trim:** each `UnitView` shows a floating **ClassEmblem** badge beside the HP bar using the class family's icon (`icon_cat_sword`, `icon_cat_lance`, `icon_cat_axe`, `icon_cat_bow`, `icon_cat_tome`, `icon_shield` for armored, `icon_boot` for fliers, claw family, with procedural fallback) and a matching accent color on a pedestal `ClassTrimRing`. Both hide with fog/death and update on class change/rollback. Flier classes get a tiny hover (`0.018` amplitude); grounded classes stay planted with scale-only breathing. An occasional weapon/armor glint cycles deterministically per unit (~4.6 s period).
- **Unit XP & Level-Up:** 100 XP per level. Combat awards 20 XP (+35 kill bonus), terrain strikes award 10 XP. Each level-up rolls growth-based stat gains from the class definition and guarantees at least 2 stat increases. The HUD shows XP gain and level-up banners.
- **Job XP & Mastery:** combat awards 15 Job XP (+35 kill bonus), terrain strikes award 8 Job XP. Reaching a class's `mastery_xp` masters it (`mastered_classes`), and `class_skills` unlock at their `unlock_job_xp` thresholds. Mastered classes keep contributing their unlocked skills after switching class.
- **Class Change:** available from the unit inspect panel for actionable player units (`change_class` command). The core validates that the new class exists, can stand on the unit's current terrain, and can stow an incompatible equipped weapon (rejecting if the bag is full and no compatible bag weapon exists). Class change is rollback-safe and switches the on-board/duel appearance to the new class sprite.

### Equipment Slots vs. Inventory Bag
Configuration lives in `ruleset.json` (`equipment_slots`, `slot_rules`, `bag_capacity`, weight/encumbrance fields).
- **Equipment slots** (`weapon`, `accessory` by default) are separate from the **bag** (default capacity 6).
- **Weapon swap is free:** swapping a weapon between `equipment["weapon"]` and the bag does not end the unit's turn (`unequip_ends_turn: false`, `equip_ends_turn: false`). Weapon swapping is also available directly from the combat forecast panel.
- **Broken weapons auto-replace:** when a weapon reaches 0 uses, the first usable, unbroken weapon in the bag that matches the class's weapon permissions is auto-equipped, including mid-combat.
- **Accessory gear costs a turn:** unequipping an accessory from its slot into the bag ends the unit's turn (`unequip_ends_turn: true`).
- **Consumables:** e.g. Vulnerary heals HP, depletes uses, and ends the unit's turn. The inventory/trade panel shows item icons, load warnings, and tab/row feedback with short fades and pulses.
- **Trade:** adjacent allies can exchange bag items (`trade` command), including on 3-faction maps.
- **Weight & Encumbrance:**
  - Equipped weight above the unit's `con` reduces attack speed (`attack_speed`), affecting doubling.
  - Effective load = equipped weight + `bag_weight_factor` (0.5) × bag weight, compared to carry capacity = `carry_capacity_base` (4) + `carry_capacity_per_con` (2) × `con`. Going over capacity applies a movement penalty (`encumbrance_mov_penalty`, default 1) and shows a warning in the inventory panel's `Load` pill.

### Combat, Forecast & Skills
- **Weapon triangle:** Sword → Axe → Lance → Sword, awarding +15 Hit and +1 Might at advantage (and the inverse at disadvantage), data-driven via `ruleset.weapon_triangle`.
- **Effectiveness:** `effective_against` target tags multiply weapon might by `effectiveness_multiplier` (default 2.0; e.g., Armorslayer vs. armored units).
- **Doubling & counters:** a unit doubles when its attack speed exceeds the opponent's by `doubling_speed_threshold` (default 4). Defenders counterattack if they survive and the attacker is within their weapon range. Critical hits multiply damage by `crit_multiplier` (3.0).
- **Terrain modifiers:** avoid, def, res, and healing bonuses from terrain (e.g., Fort +2 Def / +1 Res / +20 Avoid and 15% phase-start heal; Forest +1 Def / +20 Avoid; Snow/Ice cost 2 movement for infantry and 3 for cavalry).
- **Forecast:** `CombatResolver.forecast` computes hit/damage/crit/strikes without advancing RNG. The forecast panel shows both sides' stats, triangle/effectiveness badges, allows equipping a bag weapon before confirming, and animates HP bars/badge pops on open and weapon swap. Forecasts include difficulty scaling on hostile units.
- **Declarative skill hooks (`skills.json`):** no GDScript needed.
  - Triggers: `on_forecast`, `on_attack`, `on_defend`, `on_hit`, `on_kill`, `on_turn_start`, `on_turn_end`.
  - Conditions: `is_attacker`, `is_defender`, `hp_pct_lte`, `hp_pct_gte`, `terrain_is`, `weapon_category_is`, `target_has_tag`, `adjacent_ally_count_gte`.
  - Effects: `add`, `mul`, `override` on `atk`, `def`, `res`, `hit`, `avoid`, `crit`, `crit_avoid`, `attack_speed`, `damage_out`, `damage_in` (plus specialized effects used by bundled mods for healing, bonus damage, and bonus Job XP).
- **AI (`AiController`):** deterministic, with profiles `aggressive`, `ranged`, and `guard`.
  - Attack scoring uses forecast values (lethal bonus, terrain defense, counter risk, hazard avoidance, ranged safety) and self-heals with consumables at low HP.
  - **Path-aware approach:** approach tiles are chosen with Dijkstra distance fields over movement costs toward goal tiles near hostiles (so units route to bridges and wall openings) with terrain-defense tie-breaking, rather than greedy Manhattan distance.
  - **Guard behavior:** `guard` units hold their post (attacking from place or a 1-tile lethal step) while other living same-faction units exist; when a guard is the **last living unit of its faction**, it releases from its post and behaves aggressively.
  - **Seize routing:** AI units allied with the player route toward the objective tile on `seize` maps (`BattleState.get_objective_target_tile()`), stepping onto a reachable tile immediately when possible.
  - AI units do not swap weapons, trade, break terrain, or change class.

### Destructible & Transformable Terrain
Terrains can carry `max_hp`, `destroyed_terrain`, `destroyed_elevation`, and tag-keyed `terrain_transitions`. Weapons carry `terrain_tags` (e.g. `axe`, `fire`, `siege`) and some have a `terrain_damage_bonus`.

| Terrain | HP | Transitions (base pack) |
| :--- | :--- | :--- |
| `forest` | 15 | `fire` → `burning_forest` (instant); `axe` → `plains` (1.5× damage); else `plains` |
| `fort` | 25 | `siege` → `rubble` (1.5×); else `rubble` |
| `bridge` | 20 | `siege` → `water` (1.5×); `fire` → `water` (1.25×); else `water` |
| `cracked_wall` | 15 | `siege` → `rubble` (1.5×); else `rubble` |
| `barricade` | 12 | `fire` → `scorched_earth` (instant); `axe` → `plains` (1.5×); else `plains` |
| `burning_forest` | 10 | Collapses to `scorched_earth`; deals hazard damage at phase start (heal_pct −15) |

- **Strike Terrain:** the action menu offers `Strike Terrain` when a destructible/transformable tile is in weapon range and the weapon's tags match a transition rule. The HUD terrain card previews expected damage, tile HP, and resulting terrain; the 3D tile hot-swaps on resolution with debris/spark burst effects.
- **Collateral fire:** magical fire attacks against a unit standing in a forest can ignite that tile.
- **Hazard & AI:** burning forests damage units in them at phase start and are penalized in AI positioning.
- **Frostspire additions:** `snow` (Snowfield) and `ice` (Ice Sheet) terrains with dedicated sculpted 3D snow/ice tiles, props, and 512px cap textures.

### Rollback / Undo, Danger Zone & Persistence
- **Rollback / undo:** each successful command snapshots `BattleState` (units including `difficulty_stat_mult`, grid/terrain HP and types, turn scheduler, RNG, XP/levels, triggered reinforcements, explored fog tiles, difficulty ID). The `Undo`/`rollback` action rewinds at least one step and continues past AI-phase snapshots so you land in your own Player Phase. Cancelling the action menu right after moving automatically reverts the move. Rollback is also available from the pause menu and from the battle-over state; rolling back a finished battle restores the pre-end state and re-enables result recording for a new outcome.
- **Undo history limitation:** `BattleState.restore_snapshot()` (used by `Continue Suspend Save`) clears the undo stack. A resumed suspend save cannot be rolled back before the point where it was saved; fresh undo entries accumulate from there.
- **Danger Zone:** toggles the union of enemy reachable/attackable tiles (`get_danger_zone("enemy")`) as a board overlay.
- **Suspend Save & Continue:** `Save & Suspend` in the pause menu writes the full snapshot (including `difficulty_id`, `triggered_reinforcements`, `explored_tiles`) plus metadata (`map_id`, `map_name`, `turn`, `faction`) to **`user://saves/suspend_save.json`** via `SaveManager` and returns to the title screen, where `Continue Suspend Save` loads it. The file is deleted when a battle ends.
- **Replay Log:** `SaveManager.save_replay(map_id, rng_seed, command_log, path)` / `load_replay(path)` persist and validate `{schema_version, map_id, rng_seed, rng_seed_str, commands}` JSON; default replay directory constant is `user://saves/replays`. Replaying the logged serialized `BattleCommand`s reproduces identical battle state and RNG (verified by tests, including objectives, reinforcement timing, difficulty, and fog exploration). There is no in-game replay viewer UI yet; replays are a data/service API.
- **Settings:** `GameSettings` persists to **`user://settings.json`**:
  - `combat_animations_enabled` (default `true`) — side-view `CombatAnimationScreen` vs. on-map presentation.
  - `animation_speed` (default `1.0`, clamped `0.5`–`3.0`; UI steps `0.5x/1.0x/1.5x/2.0x`) — scales combat theatre, on-map presenter/UnitView animations, and enemy-phase pacing.
  - `sfx_muted` (default `false`) — mutes `SfxBank` and disables `AmbienceLayer`.
  - `difficulty_id` (default `"normal"`, valid `story`/`normal`/`trial`) — applied to new battles.
  - `cutscenes_enabled` (default `true`) — gates intro/outro cutscenes.
  - `music_enabled` (default `true`) — enables/disables `MusicLayer`.

### Presentation
- **2.5D Diorama Board (`src/view/`):**
  - Elevated 3D tiles with stratified sides, optional 512px seamless painterly terrain textures for all 10 terrain types (including snow/ice), and **biome weather + mood lighting**. Biome is derived from the map's backdrop hint or terrain composition for `plains`, `ember`, `frost`, `desert`, `highland`, and `citadel`.
  - **Mood lighting & framing:** warmer golden cinematic key light, warm rim/back light, ACES tonemapping, sky gradients, ambient light, fog, exposure moods per biome, and a stepped diorama plinth with a carved trim band and perimeter curb rails.
  - **Particle weather layers** that follow the camera focus: drifting embers and warm haze (`ember`), snowflakes and frost glints (`frost`), dust motes (`desert`), leaves and mist (`highland`), fireflies and pollen (`citadel`), soft pollen (`plains`).
  - **Terrain richness (`TerrainProps`):** up to 4 deterministic cached albedo cap material variants per terrain, `CapRim` perimeter frames, flat edge bevel sampling, anisotropic texture filtering, and denser biome props with deterministic placement (density chances: forest 78%, snow/ice 58%, plains 52%, desert 48%, water 42%, road 42%). Snow and ice get dedicated caps, columns, and props.
  - **Tactical overlays & cursor:** crisp 64×64 overlay textures with corner L-brackets and diagonal hatch, flat ground-hugging path preview, grounded golden tile cursor (bob ≤ ±0.005), and re-tiered render priorities: fog 1 < danger zone 2 < move 3 < attack/terrain-target 4 < path 5 < cursor 6–7.
  - **Fog overlay:** two combined meshes with alpha 0.82 (unrevealed) / 0.48 (explored); unseen hostile views hidden.
- **Unit billboards, identity & grounded locomotion (`UnitView`):**
  - 2D billboarded `Sprite3D` units with static texture caching, class-aware sprite resolution, procedural monograms fallback, floating HP bars, popups, a **ClassEmblem** badge + pedestal `ClassTrimRing`, and a soft **contact shadow** under each unit that respects fog visibility, death, and rollback state.
  - **Grounded weighted movement:** no vertical hop arcs (Y stays locked to ground/surface heights), trapezoidal ease with 15% acceleration / 15% deceleration, per-step timing from 0.27 s for a 1-tile move to ~0.72 s for a 4-tile move (including landing settle), elevation-change slowdown (up to +20% step weight), facing along travel, smooth snap/skip/rollback sync, and footstep dust puffs on footfalls.
  - **On-map weapon-style attacks (`play_attack_style`):** optional `style` on `play_attack_lunge` / `play_attack_style` selects grounded choreography by weapon category (resolved via `resolve_attack_style`): **sword** dash-slash, **axe** cleave with shockwave/dust, **lance** braced thrust with speed lines, **bow** recoil with release streak, **tome** cast circle + orb, **claw** arcs. Root vertical lift stays ≤ 0.03 (grounded), base durations range 0.26–0.40 s, and `animation_speed_scale` (clamped 0.25–4.0) scales move/lunge/dodge/attack durations.
  - **Impact & reactions:** spawn drop (0.30 s total: drop + contact-shadow settle), hit/crit reactions (flash, shake, damage/crit popups, ground shockwave), dodge slide with `MISS` popup, heal aura, skill banners, defeat animation, and planted idle with scale-only breathing (fliers get a tiny 0.018 hover; grounded classes have none). All animations are strictly read-only against `BattleState`.
- **Tactical Camera (`TacticalCamera`):** 45° base yaw with 90° snap rotation (4 quarters), 46° pitch, zoom 6.5–24.0, smooth tile focus, drag pan, board-bounds clamping, and `trigger_shake(intensity, duration)`.
- **Combat Presenters (`CombatPresenter`):**
  - `OnMapCombatPresenter` plays movement, spawn-in, reinforcement waves, weapon-style attacks (including ranged projectiles), hit/crit/miss, weapon break, skill triggers, terrain heal/damage/attacks/changes, item use, XP/level-up/Job XP, and defeats on the 2.5D board. Its `speed_scale` (clamped 0.25–4.0) is wired from `GameSettings.animation_speed` by `src/main.gd` and scales movement/combat waits (tightened beat pauses: 0.08 / 0.05 / 0.14 / 0.12 / 0.32 s), UnitView movement/lunge/dodge/attack-style animations, ranged projectile durations, and attack-style SFX selection (`swing_light`, `swing_heavy`, `thrust_lance`, `bow_release`, `magic_charge`, plus `armor_clang`/`guard_block` on armored targets and `unit_fall` on defeats, with guarded fallbacks). `src/main.gd` also divides enemy-phase pacing pauses (0.45 s and 0.12 s) by the same animation speed. `fast_mode` (automatic in headless) skips waits while still resolving events and HUD updates.
  - `CombatAnimationScreen` is a read-only side-view combat theatre built around procedural articulated fighters:
    - **`CombatantRig` (`src/ui/combatant_rig.gd`):** `Control`-based procedural articulated 2D fighter rig with class-distinct visual configs for all **18 classes** (mounted horse cavalier/paladin, wyvern flier, robed mages, armored knights, hooded rangers, etc.), per-character palette/accent variation derived from unit/character IDs, and a deterministic pose state machine (`idle`, `windup`, `attack` with styles `slash`/`heavy`/`thrust`/`bow_release`/`cast`/`claw`, `cast`, `dodge`, `hit`, `guard`, `ko` collapse, `victory`) advanced by `advance(delta)` and inspected via `get_pose_snapshot()`. Choreography is grounded (no whole-body hop arcs).
    - **Theatre upgrades:** full-screen map cinematic backdrop with parallax (from `assets/backdrops/backdrop_<backdrop_id>.png` with arena fallback), shorter **VS intro plates** (0.22 s slide / 0.08 s hold) with names/weapons, terrain-aware arena backdrop, rig-driven melee/ranged/magic strikes with weapon-specific SFX, hit-stop, crit cut-in freeze-frame + screen flash + panel punch, stage screen shake, **portrait medallions** and class-tinted HUD cards, HP bars, damage/crit/miss/heal popups, dodge afterimages, cast sigils, projectiles, impact bursts, and rig-following **weapon trails** (slash/cleave/thrust/claw colors), ground dust puffs, skill/terrain banners, **VICTORY/DEFEAT outro poses** (0.30 s beat / 0.16 s hold), weapon-break/defeat sequences, and XP/level-up/class-mastery progression sequences. Legacy `_left_sprite`/`_right_sprite` textures are still populated for compatibility/fallback. All sequences scale with `animation_speed` and support the skip controls described above.
- **UI motion polish:**
  - `UiScreen` provides shared headless-safe motion helpers (`can_animate`, `animate_popup_open`, `pulse_control`, `flash_modulate`, `wire_press_feedback`, `cancel_control_motion`, shared pivot binding; durations around 0.10–0.12 s for fast/panel motions, 0.18 s HP bar tween, 0.11 s stack fade).
  - `UiStack` plays non-blocking fade/slide/scale entrances (~0.11 s fade) on push/replace while preserving synchronous `depth()`/child order and focus locking.
  - `ActionMenu` slides/pulses its selection marker between rows (no continuous per-frame bob); `CombatForecastPanel` animates HP bars and badge/label pops on open and weapon swaps; `InventoryPanel` fades views/trade status, pulses tabs, and fades marked rows; `UnitInspectPanel` reveals the class-change panel and adds hover sprite feedback; buttons get a subtle press-scale feedback.
- **HUD (`BattleHud`):** turn/faction banner with unit counts and clickable quick actions, **objective panel** (with `FOG OF WAR` tag), **reinforcements banner**, unit card (HP, XP, level, class, loadout, status), terrain card (bonuses, elevation, tile HP, destruction preview), contextual control hints, status toasts, XP/level-up/phase banners, battle result overlay (rank badge + detail line), and the collapsible, fog-aware interactive minimap. HUD panels block click-through and the hints bar fits inside 1280 px widths.
- **Title Screen (`TitleScreen`):** generated hero backdrop (`assets/backdrops/backdrop_title.png`) + foreground silhouette strip (`assets/ui/title_silhouette.png`) with procedural fallback, map selector for all loaded maps, and the MISSION BRIEFING panel (objective, forces, threat, commander, reinforcement schedule, cutscene note, clear/rank progress, fog note).

### Audio
- **SFX Bank (`SfxBank`, `src/audio/sfx_bank.gd`):** synthesizes **44** mono 16-bit 22,050 Hz `AudioStreamWAV` clips in memory at startup (zero external audio files) with a 6-player pool, per-SFX gain balance, retrigger cooldowns, pitch jitter, and safe headless/dummy-audio behavior.
  - Legacy 21 IDs (`SFX_IDS` / `list_sfx()`): `cursor`, `confirm`, `cancel`, `move_step`, `attack_melee`, `attack_ranged`, `attack_magic`, `hit`, `crit`, `miss`, `heal`, `break_weapon`, `terrain_hit`, `terrain_break`, `terrain_ignite`, `phase_player`, `phase_enemy`, `level_up`, `xp_tick`, `victory`, `defeat`.
  - Expansion 23 IDs (`EXTRA_SFX_IDS`, surfaced via `list_all_sfx()` / `has_sfx()` / `play()` / `get_stream()`): 15 cinematic/UI clips (`crit_impact`, `spell_cast`, `spell_impact`, `dodge_whoosh`, `unit_spawn`, `reinforcements`, `objective_complete`, `cutscene_page`, `cutscene_impact`, `victory_stinger`, `defeat_stinger`, `ui_hover`, `ui_open`, `ui_close`, `weather_thunder`) plus 8 combat-feel clips (`swing_light`, `swing_heavy`, `thrust_lance`, `bow_release`, `guard_block`, `armor_clang`, `magic_charge`, `unit_fall`).
- **Ambience Layer (`AmbienceLayer`, `src/audio/ambience_layer.gd`):** procedural looping biome pads/wind/fire/crackle textures (one internal `AudioStreamPlayer`, 2.4 s seamless loop with crossfade, default −16 dB, lazily generated and cached per biome). Biomes: `plains`, `ember`, `frost`, `desert`, `highland`, `citadel`. API: `set_biome`, `get_current_biome`, `start`, `stop`, `set_ambience_enabled`, `has_biome`, `list_biomes`, `get_ambience_stream`; signal `biome_changed`. `src/main.gd` picks the biome per battle map, starts ambience on battle start/resume, stops it on the title screen, and ties it to the `Sound FX` setting.
- **Music Layer (`MusicLayer`, `src/audio/music_layer.gd`):** procedural looping soundtrack (one internal `AudioStreamPlayer`, 22,050 Hz 16-bit mono, zero external audio files, lazily synthesized and cached) with **5 tracks**:
  - `title` (8.0 s heroic mid-tempo fanfare), `battle` (7.5 s driving tactical pulse), `boss` (6.4 s darker/faster minor-key tension), `victory` (3.2 s bright C-major fanfare), `defeat` (3.6 s somber D-minor phrase).
  - API: `set_track(track_id, restart = false) -> bool`, `get_current_track()`, `list_tracks()`, `start()`, `stop()`, `set_music_enabled(bool)`, `is_music_enabled()`, `music_enabled`, `volume_db` (default −14 dB), `is_started()`, `is_playing()`, `get_track_stream(track_id)`, signal `track_changed(track_id)`; headless/dummy-audio safe.
  - `src/main.gd` wires music: `title` on the title screen, `battle` on regular maps, `boss` on `defeat_boss` maps, and `victory`/`defeat` on the result overlay; playback is gated by `GameSettings.music_enabled` and the `Music: ON/OFF` toggle.

---

## Maps & Mod Packs

### Bundled Maps (14)

| Map ID | Display Name | Size | Factions (initial spawns) | Objective | Fog | Reinf. entries | Pack |
| :--- | :--- | :--- | :--- | :--- | :---: | :---: | :--- |
| `demo_skirmish` | Border Crossing | 20×16 | player 5, enemy 8 | `rout` | No | 0 | `base` |
| `ember_vale` | Ember Vale Bastion | 24×18 | player 7, enemy 10 | `defeat_boss` (Captain Vael) | No | 1 | `base` |
| `desert_canyon` | Sunscorched Canyon | 20×16 | player 6, enemy 8 | `rout` | No | 1 | `desert_frontier` |
| `highland_fortress` | Highland Fortress | 22×18 | player 7, enemy 9 | `survive_turns` (6) | No | 0 | `fantasy_bestiary` |
| `frostspire_pass` | Frostspire Pass | 22×18 | player 4, enemy 7 | `defeat_boss` (Ice King) | No | 2 | `frostspire_campaign` |
| `glacier_keep` | Glacier Keep | 24×18 | player 5, enemy 7 | `seize` (12, 4) | No | 1 | `frostspire_campaign` |
| `border_citadel` | Citadel of the Three Bridges | 22×18 | player 7, ally 5, enemy 10 | `rout` | No | 1 | `border_citadel` |
| `armory_trials` | Armory Trials | 20×16 | player 5, enemy 7 | `defeat_boss` (Captain Vael) | No | 2 | `grand_armory` |
| `trial_blitz` | Trial I - Blitz at the Crossing | 14×12 | player 3, enemy 4 | `defeat_boss` (Commander Thorne) | No | 1 | `tactical_trials` |
| `trial_last_stand` | Trial II - The Last Stand | 16×12 | player 3, enemy 2 | `survive_turns` (4) | No | 3 | `tactical_trials` |
| `trial_vanguard_seize` | Trial III - Vanguard Seize | 18×14 | player 4, enemy 5 | `seize` (14, 6) | No | 2 | `tactical_trials` |
| `trial_iron_gauntlet` | Trial IV - Iron Gauntlet | 20×16 | player 5, enemy 7 | `rout` | No | 2 | `tactical_trials` |
| `dusk_marsh` | Dusk Marsh | 18×14 | player 5, enemy 8 | `defeat_boss` (Dusk Warden) | **Yes** | 2 | `nightwatch_campaign` |
| `shadow_citadel` | Shadow Citadel | 20×16 | player 5, enemy 7 | `defeat_boss` (Veil Queen) | **Yes** | 2 | `nightwatch_campaign` |

All 14 maps define a `backdrop_id`, objective, intro cutscene, victory/defeat outros, and 12 of them include reinforcement waves. Backdrop keys map to the 12 images in `assets/backdrops/` (`border_crossing`, `ember_vale`, `desert_canyon`, `highland_fortress`, `frostspire_pass`, `glacier_keep`, `border_citadel`, `dusk_marsh`, `shadow_citadel`, `armory` and `trial_arena` for story scenes only, plus `title` for the title screen); the other trial scenes reuse existing backdrops.

### Bundled Packs (8)

| Pack ID | Folder | Load Order | Dependencies | Content |
| :--- | :--- | :---: | :--- | :--- |
| `base` | `data/base/` | 0 | — | 2 maps, 10 classes (incl. `sword_lord`), 12 characters (incl. `leona`), 20 items (incl. `greatsword`), 10 skills (incl. `single_stroke`), 12 terrains, ruleset (difficulty presets + fog sight) |
| `desert_frontier` | `mods/desert_frontier/` | 10 | `base` | `desert` terrain, `desert_canyon` map, 5 characters (incl. `samira`), 2 items, 3 skills |
| `fantasy_bestiary` | `mods/fantasy_bestiary/` | 20 | `base` | 9 classes (wyvern rider, paladin, dark mage, berserker, skeleton warrior, goblin shaman, ironbreaker, halberdier), 13 characters (incl. `rhaska`), 9 items (incl. `drake_halberd`), 9 skills (incl. `hold_fast`, `wing_clipper`), `highland_fortress` map |
| `frostspire_campaign` | `mods/frostspire_campaign/` | 20 | `base` | `snow` and `ice` terrains; `frost_warden` and `frost_monarch` classes; characters `eira`, `ice_king`, `frost_caster`, `sigrun`; 4 items (`frost_spear`, `ice_crown`, `rime_greatsword`, `frost_tome`); 6 skills (incl. `ice_runner`); maps `frostspire_pass` and `glacier_keep`; `unit_eira`/`unit_ice_king` sprites and `portrait_eira`/`portrait_ice_king` portraits |
| `border_citadel` | `mods/border_citadel/` | 30 | `base`, `fantasy_bestiary` | 3-faction `border_citadel` map, `shrine_guardian` class, 3 ally characters and the recruit `akane`, 2 items, 5 skills (incl. `bell_ward`) |
| `grand_armory` | `mods/grand_armory/` | 30 | `base` | 29 items (21 weapons: 8 tomes, 4 swords, 3 lances, 3 axes, 3 bows; 5 accessories; 3 consumables), 9 skills (incl. `falling_star`), 6 characters (incl. `wren`, `cedric`, `faye`, `amara`), `armory_trials` map, 29 Baku-rendered 256×256 3D icons |
| `tactical_trials` | `mods/tactical_trials/` | 40 | `base` | 3 trial characters (`trial_sentinel`, `trial_reaver`, `trial_commander`), 2 items (`trial_ward_charm`, `trial_field_tonic`), 4 challenge maps (`trial_blitz`, `trial_last_stand`, `trial_vanguard_seize`, `trial_iron_gauntlet`); no new skills |
| `nightwatch_campaign` | `mods/nightwatch_campaign/` | 50 | `base` | 4 classes (`night_ranger` bow/sword scout, `lantern_warden` lance/tome guardian, `veil_queen` tome/sword boss); characters `seren`, `draven`, `veil_queen`, `neris`; 7 items (`moonlit_bow`, `lantern_spear`, `dusk_tome`, `starlight_tome`, `witch_lantern`, `shadow_cloak`, `moon_herb`); 7 skills (`night_stalker`, `lantern_ward`, `veil_curse`, `shadow_step`, `wisplight`); fog-of-war maps `dusk_marsh` and `shadow_citadel` with cutscenes and reinforcements; 6 custom icons, 2 backdrops (`dusk_marsh`, `shadow_citadel`), 3 unit sprites (`unit_seren`, `unit_draven`, `unit_veil_queen`) |

Across all 8 packs there are **31 classes** and **57 characters**, and every character has a unique `sprite_id` / unit sprite (verified by `test_data_registry`). When `load_order` ties, packs sort by `id` alphabetically. Full load order with all bundled packs: `base`, `desert_frontier`, `fantasy_bestiary`, `frostspire_campaign`, `border_citadel`, `grand_armory`, `tactical_trials`, `nightwatch_campaign`. Design rationale and point-in-time proposals for future difficulty work are recorded in [`docs/GAME_DESIGN_NOTES.md`](docs/GAME_DESIGN_NOTES.md); note that global difficulty presets described there as future work have since been implemented in the engine, while per-map modifiers/reward tracks remain proposals.

### Data Layout & Layering Rules
`DataRegistry` (`src/data/data_registry.gd`) loads packs in this order:
1. `res://data/base/` (always first).
2. Discovered mod packs from `user://mods/<mod_id>/`, bundled dev packs from `res://mods/<mod_id>/`, and any optional `extra_pack_dirs` passed to `load_all()`. Duplicate directories are skipped; base is never loaded twice.
3. Mod packs are sorted by `manifest.json` → `load_order` ascending, then `id`. Every declared dependency must be present or a load error is returned.

Each pack directory may contain:
- `manifest.json` (required) — `id`, `name`, `version`, `load_order`, `dependencies`, `script_hooks`.
- `ruleset.json` — top-level keys override the accumulated ruleset (with `"_replace": true`, the ruleset is cleared first).
- `terrains.json`, `classes.json`, `characters.json`, `items.json`, `skills.json` — dictionary (or array) of entities keyed by `id`.
- `maps/<map_id>.json` — one map per file, supporting `backdrop_id`, `fog_of_war`, `objective`, `reinforcements`, `intro_cutscene`, `outro_victory`, and `outro_defeat`.

**Ruleset schema (`ruleset.json`) — including difficulty presets and fog sight:**
```json
{
  "doubling_speed_threshold": 4,
  "crit_multiplier": 3.0,
  "weapon_triangle": {
    "sword": { "strong_against": ["axe"], "hit_bonus": 15, "might_bonus": 1 },
    "axe": { "strong_against": ["lance"], "hit_bonus": 15, "might_bonus": 1 },
    "lance": { "strong_against": ["sword"], "hit_bonus": 15, "might_bonus": 1 }
  },
  "effectiveness_multiplier": 2.0,
  "defeat_mode": "casual",
  "bag_capacity": 6,
  "fog_sight_default": 5,
  "difficulty_presets": {
    "story": { "name": "Story", "description": "Relaxed enemy stats for learning the tactics loop.", "enemy_stat_mult": 0.85 },
    "normal": { "name": "Normal", "description": "Intended baseline experience.", "enemy_stat_mult": 1.0 },
    "trial": { "name": "Trial", "description": "Hardened enemies for veterans.", "enemy_stat_mult": 1.15 }
  },
  "carry_capacity_base": 4,
  "carry_capacity_per_con": 2,
  "bag_weight_factor": 0.5,
  "encumbrance_mov_penalty": 1,
  "equipment_slots": ["weapon", "accessory"],
  "slot_rules": {
    "weapon": {
      "allowed_item_types": ["weapon"],
      "equip_ends_turn": false,
      "unequip_ends_turn": false,
      "auto_replace_on_break": true
    },
    "accessory": {
      "allowed_item_types": ["accessory"],
      "equip_ends_turn": false,
      "unequip_ends_turn": true,
      "auto_replace_on_break": false
    }
  }
}
```
`difficulty_presets` entries must contain `name`, `description`, and a numeric `enemy_stat_mult` (clamped to ≥ 0.05); invalid entries are ignored, and unknown difficulty IDs fall back to `normal`. `fog_sight_default` is clamped to ≥ 1.

**Merge semantics:** entities merge by `id` across packs in load order. A later pack's entry **shallow-merges its top-level fields** onto the existing entity (provided fields replace earlier values; nested dictionaries/arrays are replaced, not deep-merged). Add `"_replace": true` to replace an entity completely.

**Validation:** `load_all()` returns an `Array[String]` of errors (empty = OK) covering: missing manifests/dependencies, JSON/schema issues, unknown terrain/character/class/item/skill references, incompatible starting weapons, oversized starting bags, unknown skill triggers, out-of-bounds tiles or duplicate tile coordinates, spawns out of bounds or on impassable terrain, **objective validity** (supported type; `defeat_boss` boss_id must match a top-level or reinforcement spawn; `survive_turns` requires `turns >= 1`; `seize` tile in bounds), **cutscene beat structure/kind validation** (art is optional and falls back procedurally), and **reinforcement validation** (turn ≥ 1, required faction and non-empty spawns, unique non-empty `unit_id`s across all spawns and reinforcements, bounds, character refs, passable tiles). Data tests also verify that every character across all packs has a non-empty, unique `sprite_id`; all 34 resolve to existing PNGs under `assets/sprites/`.

### Script Hooks (Opt-In Security)
Manifests may declare `script_hooks` under `turn_schedulers`, `combat_presenters`, and `ai_profiles`. `ModExtensionLoader` (`src/data/mod_extension_loader.gd`) loads them **only when explicitly enabled via `set_enabled(true)` — disabled by default** — and `DataRegistry.load_all()` never auto-executes mod scripts. When enabled, the loader rejects path traversal and absolute paths, resolves scripts inside the declaring pack directory, requires the file to exist, and verifies the script inherits the expected base type. All 8 bundled packs ship empty `script_hooks` and are data-only. Prefer declarative JSON skills/items/maps whenever possible; only enable script hooks for packs you trust.

### Create Your Own Mod Pack

Put a folder in `user://mods/<mod_id>/` (local install) or `mods/<mod_id>/` (bundled with the project). A complete minimal pack is a manifest plus JSON files; see [`docs/DATA_SCHEMAS.md`](docs/DATA_SCHEMAS.md) for every field and default.

**1. `manifest.json`**
```json
{
  "id": "my_mod",
  "name": "My Mod Pack",
  "version": "0.1.0",
  "load_order": 10,
  "dependencies": ["base"],
  "script_hooks": {
    "turn_schedulers": {},
    "combat_presenters": {},
    "ai_profiles": {}
  }
}
```

**2. `terrains.json`**
```json
{
  "marsh": {
    "id": "marsh",
    "name": "Marsh",
    "avoid": 10,
    "def": 0,
    "res": 0,
    "heal_pct": 0,
    "move_cost": { "infantry": 2, "cavalry": 3, "armored": 2, "flier": 1 },
    "color": "#4f6f5a",
    "default_elevation": 0.05
  }
}
```

**3. `skills.json`**
```json
{
  "riposte": {
    "id": "riposte",
    "name": "Riposte",
    "description": "+2 Def and +10 Hit when defending.",
    "trigger": "on_defend",
    "conditions": [
      { "type": "is_defender" }
    ],
    "effects": [
      { "stat": "def", "op": "add", "value": 2 },
      { "stat": "hit", "op": "add", "value": 10 }
    ]
  }
}
```

**4. `classes.json`**
```json
{
  "sentinel": {
    "id": "sentinel",
    "name": "Sentinel",
    "movement_type": "infantry",
    "weapon_categories": ["sword"],
    "tags": ["infantry"],
    "base_stats": {
      "hp": 22, "str": 7, "mag": 1, "dex": 7, "spd": 6,
      "lck": 4, "def": 6, "res": 2, "mov": 5, "con": 7
    },
    "mastery_xp": 100,
    "class_skills": [
      { "skill_id": "riposte", "unlock_job_xp": 0 }
    ],
    "sprite_id": "class_sentinel"
  }
}
```
*Class `sprite_id` values are optional art keys resolved as `assets/sprites/<sprite_id>.png`; the bundled classes use `class_<class_id>` (all 18 have generated fallback sprites). A class used only by a mod can omit its sprite and rely on the procedural monogram fallback, or add `assets/sprites/class_<class_id>.png` inside the mod pack.*

**5. `items.json`**
```json
{
  "my_blade": {
    "id": "my_blade",
    "name": "Marsh Blade",
    "item_type": "weapon",
    "weapon_category": "sword",
    "damage_type": "physical",
    "might": 6,
    "hit": 95,
    "crit": 5,
    "weight": 5,
    "min_range": 1,
    "max_range": 1,
    "max_uses": 25,
    "effective_against": [],
    "stat_bonuses": {},
    "granted_skills": []
  }
}
```
*Set `"max_uses": -1` for infinite durability. Optional `terrain_tags` (e.g. `["siege"]`, `["axe"]`, `["fire"]`) and `terrain_damage_bonus` let a weapon trigger terrain transitions.*

**6. `characters.json`**
```json
{
  "my_hero": {
    "id": "my_hero",
    "name": "Hero",
    "faction": "player",
    "starting_class_id": "sentinel",
    "stat_mods": { "hp": 2 },
    "personal_skills": [],
    "starting_equipment": {
      "weapon": "my_blade",
      "accessory": "iron_ring"
    },
    "starting_bag": ["vulnerary"],
    "sprite_id": "unit_rowan",
    "ai_profile": "aggressive"
  },
  "my_raider": {
    "id": "my_raider",
    "name": "Marsh Raider",
    "faction": "enemy",
    "starting_class_id": "brigand",
    "stat_mods": {},
    "personal_skills": [],
    "starting_equipment": { "weapon": "iron_axe" },
    "starting_bag": [],
    "sprite_id": "unit_brigand",
    "ai_profile": "aggressive"
  }
}
```
*`brigand`, `iron_axe`, `iron_ring`, `vulnerary`, and the `unit_*` sprite IDs come from the base pack this mod depends on. Give each character its own `sprite_id` (and PNG) to keep unique on-board identity.*

**7. `maps/my_arena.json`** — including optional backdrop, `fog_of_war`, objective, a reinforcement wave, and cutscene beats:
```json
{
  "id": "my_arena",
  "name": "My Arena",
  "width": 6,
  "height": 5,
  "default_terrain": "plains",
  "backdrop_id": "border_crossing",
  "fog_of_war": false,
  "factions": ["player", "enemy"],
  "tiles": [
    { "x": 2, "y": 2, "terrain": "marsh", "elevation": 0.1 }
  ],
  "spawns": [
    { "unit_id": "player_1", "character_id": "my_hero", "faction": "player", "x": 1, "y": 3 },
    { "unit_id": "enemy_1", "character_id": "my_raider", "faction": "enemy", "x": 4, "y": 1 }
  ],
  "objective": {
    "type": "defeat_boss",
    "boss_id": "enemy_reinf_1",
    "label": "Defeat the Raid Captain"
  },
  "reinforcements": [
    {
      "turn": 2,
      "phase": "enemy",
      "faction": "enemy",
      "spawns": [
        { "unit_id": "enemy_reinf_1", "character_id": "my_raider", "faction": "enemy", "x": 5, "y": 0 }
      ]
    }
  ],
  "intro_cutscene": [
    {
      "kind": "dialogue",
      "speaker": "Hero",
      "portrait_id": "portrait_rowan",
      "side": "left",
      "background": "border_crossing",
      "text": "The marsh crossing is ours to hold."
    }
  ],
  "outro_victory": [
    { "kind": "title_card", "title": "Victory", "subtitle": "The crossing is secured." }
  ]
}
```
Omitted tiles inherit `default_terrain` and its `default_elevation`. Set `"fog_of_war": true` to enable fog of war on the map. `objective` defaults to `{"type": "rout"}` when omitted; `phase: ""` in a reinforcement entry matches any phase. `outro_defeat` works the same as `outro_victory`.

**Overriding base content:** include only the entity `id` and the fields to change; add `"_replace": true` to swap the whole entity.
```json
{
  "iron_sword": {
    "id": "iron_sword",
    "might": 6,
    "weight": 4
  }
}
```

**Validate your pack:**
```bash
# 1. JSON syntax check (adjust path if your pack lives in user://mods)
python3 -c 'import glob, json; [json.load(open(p)) for p in glob.glob("data/**/*.json", recursive=True) + glob.glob("mods/**/*.json", recursive=True)]; print("JSON syntax OK")'

# 2. Run the headless registry/data validation suites
godot --headless --path . --script res://tests/test_runner.gd -- --suite test_data_registry
godot --headless --path . --script res://tests/test_runner.gd -- --suite test_data_validation_edge_cases
```
Load errors are also printed at startup prefixed with `[DataRegistry]` and returned by `DataRegistry.load_all()`.

---

## Art, Audio & Tools

Every visual lookup is data-ID-driven with a graceful procedural fallback, so dropping in properly named PNGs changes the look without code edits.

### Asset Layout

| Path | Contents | Naming / Resolution |
| :--- | :--- | :--- |
| `assets/backdrops/` | **12** painted 1664×936 backdrops: `backdrop_border_crossing`, `backdrop_ember_vale`, `backdrop_desert_canyon`, `backdrop_highland_fortress`, `backdrop_frostspire_pass`, `backdrop_glacier_keep`, `backdrop_border_citadel`, `backdrop_dusk_marsh`, `backdrop_shadow_citadel`, `backdrop_armory`, `backdrop_trial_arena`, `backdrop_title` | Map cutscene and combat-theatre backdrops resolve `res://assets/backdrops/backdrop_<key>.png` (map `backdrop_id` or beat `background` override); title uses `backdrop_title.png`. Missing art falls back to procedural gradient/vignette backdrops. |
| `assets/portraits/` | **26** 512×512 portraits: 5 core cast (`rowan`, `lyra`, `maren`, `eira`, `ice_king`) + 21 wave-2 portraits covering the full roster (Nightwatch leads `seren`, `draven`, `veil_queen` plus `aldric`, `brigand`, `cavalier`, `cedric`, `citadel_warden`, `dark_mage`, `enemy_archer`, `faye`, `garrison_captain`, `goblin_shaman`, `knight_boss`, `krex`, `orc_chieftain`, `skeleton`, `thrain`, `wall_archer`, `wren`, `wyvern`) | Cutscene speakers and combat portrait medallions resolve `res://assets/portraits/<portrait_id>.png` (with `portrait_` prefix handling for bare IDs), falling back to sprites then a procedural monogram plate/label. |
| `assets/sprites/` | **52** transparent RGBA PNGs: **34** `unit_*.png` (one unique sprite per character across all packs) and **18** `class_*.png` fallback sprites (one per class) | Unit billboards, inspect/inventory art, and duel-rig identity. **Resolution order:** if the unit's `active_class_id` differs from its character's `starting_class_id` (class changed), use the active class sprite (`ClassDef.sprite_id` → `class_<active_class_id>`); otherwise use the unit's unique `unit.sprite_id`, then the active class sprite, then a procedural 64×64 faction-tinted monogram emblem. Checked in `res://assets/sprites/` then loaded mod pack dirs / `user://mods/*/assets/sprites/`. 19 unit sprites (5 wave 2 + 14 wave 3) and all 18 class sprites are generated by `tools/art`; the other 15 unit sprites are pre-existing source assets. |
| `assets/textures/` | **10** seamless 512×512 RGB painterly terrain cap textures: `terrain_plains`, `terrain_forest`, `terrain_road`, `terrain_fort`, `terrain_mountain`, `terrain_desert`, `terrain_water`, `terrain_bridge`, `terrain_snow`, `terrain_ice` | Optional top-cap texture by terrain ID (`terrain_<terrain_id>.png`), layered with terrains' flat biome color, cap material variants, 3D props, and (for snow/ice) dedicated sculpted tiles. Missing textures fall back to flat color + props. |
| `assets/icons/` | **94** painted 256×256 RGBA PNGs: one for every item (`icon_<item_id>.png`), 7 categories (`icon_cat_<category>.png`), 5 weapon signs without a plate for very small places (`icon_sign_<category>.png`) and the badges `effective`, `hp_heart`, `shield`, `boot` (`tri_up`/`tri_down` are drawn by `IconLibrary`) | Item icons resolve `icon_<item_id>.png`, then `icon_cat_<weapon_category>.png` / `icon_cat_<item_type>.png`. All items lie on the same round enamel plate; `tools/item_icons/compose.py` puts a painted item on it. |
| `assets/models/units/` | **56** Baku-authored low-poly 3D tabletop miniatures (`mini_<key>.glb`): all 20 classes + all 37 character IDs (class minis remain the fallback after class changes; `mini_veil_queen.glb` serves both the class and character key), detail-iterated in v2 (`tools/baku/iterate_*.js`) for richer silhouettes, unique gear/faces/heraldry, and more iconic generic class minis | `UnitView` resolves `mini_<character_id>.glb` while in the starting class, then `mini_<active_class_id>.glb`, then `MINI_CLASS_FALLBACKS`, then the 2D `Sprite3D` billboard. Each mini is one joined multi-material mesh, ≤ 2,800 tris, ≤ 7 materials, grounded at Y=0, facing +Z in Godot. Reproduced by `tools/baku/build_hero_minis.js`, `build_martial_minis.js`, `build_boss_and_mod_minis.js`, `build_chars_*.js`, and the 28 v2 `iterate_*.js` modules (see `docs/BAKU_ART_PIPELINE.md` §2.1). |
| `assets/animations/combat/` | **12** Baku-rendered 3D combat flipbook strips, each **2560×320 RGBA** (8 cells of 320×320): 6 normal (`slash`, `thrust`, `heavy`, `claw`, `bow_release`, `cast`) + 6 specialized crit strips (`crit_slash`, `crit_thrust`, `crit_heavy`, `crit_claw`, `crit_bow_release`, `crit_cast`) | `CombatantRig` swaps its procedural body for the active style's flipbook during `attack`/`cast` states (frame from `_phase`, mirrored for right-side fighters, anchored at cell feet `(160, 288)`), and prefers `crit_<style>` when `crit` is true, falling back to normal → procedural 2D rig. Reproduced by `tools/baku/render_combat_anim_{melee,beasts,ranged}.js` and `render_combat_anim_crit_<style>.js` (see `docs/BAKU_ART_PIPELINE.md` §3.1). |
| `assets/ui/` | **8** PNGs: `panel_slate`, `panel_parchment`, `button_normal`, `button_hover`, `button_pressed`, `title_emblem`, `cursor_pointer`, `title_silhouette` | 9-slice panels/buttons, title emblem, cursor, and the 1280×300 title foreground silhouette strip; missing textures fall back to `StyleBoxFlat`/procedural drawing. |

### Dropping in New Art
- **New character look:** add `assets/sprites/<sprite_id>.png` (or `mods/<pack>/assets/sprites/<sprite_id>.png`) and set a unique `sprite_id` in `characters.json` / map spawns.
- **Class fallback / class-change sprite:** add `assets/sprites/class_<class_id>.png` and point the class's `sprite_id` at `class_<class_id>` (or rely on `class_<class_id>` convention). Class-change and combat fallbacks use this sprite.
- **New terrain texture:** add `assets/textures/terrain_<terrain_id>.png` (512×512 seamless works best) for a terrain ID defined in `terrains.json`.
- **New item icon:** paint the item at 1024×1024 on a transparent ground, lay it on the plate with `tools/item_icons/compose.py`, which writes `assets/icons/icon_<item_id>.png` (optionally `icon_cat_<category>.png` as fallback).
- **New portrait/backdrop:** add `assets/portraits/<portrait_id>.png` with `portrait_id` on the character or beat, and `assets/backdrops/backdrop_<key>.png` referenced via `backdrop_id`/`background`.
- Mod-pack sprites and backdrops resolve from loaded pack directories / `user://mods/*/assets/...` as well, so mods can ship their own art.
- After adding images under `res://`, re-run `godot --headless --path . --import --quit` so Godot imports them.

### Reproducible Art & Map Generators (`tools/`)
All generated art is built locally from code (no network, AI image service, or external fonts) and is deterministic/byte-identical across runs:
- **`tools/art/`** — python3 (stdlib) + ImageMagick 7 (`magick`):
  - `mk.py` (MVG illustration toolkit), `scenery.py` (landscapes/architecture vocabulary).
  - `backdrops.py` → the first 10 backdrops as drawn by code (1280×720). The game now shows painted ones; running this overwrites them.
  - `portraits.py` → 5 × 512×512 core-cast portraits; `portraits_wave2.py` → 21 × 512×512 wave-2 portraits (Nightwatch leads + roster coverage).
  - `sprites.py` → 5 × 256×256 RGBA unit sprites (`unit_eira`, `unit_ice_king`, `unit_seren`, `unit_draven`, `unit_veil_queen`); `sprites_wave3.py` → 14 × 256×256 RGBA unique character sprites (`unit_cedric`, `unit_wren`, `unit_faye`, `unit_trial_sentinel`, `unit_trial_reaver`, `unit_trial_commander`, `unit_orc_warlord`, `unit_crag`, `unit_thrain`, `unit_goblin_raider`, `unit_frost_caster`, `unit_wall_archer`, `unit_garrison_captain`, `unit_boneguard`); `class_sprites.py` → 18 × 256×256 RGBA class fallback sprites (including the three Nightwatch classes).
  - `silhouette.py` → `assets/ui/title_silhouette.png` (1280×300 RGBA).
  - Run all via `./tools/art/build_all.sh` or individually (e.g. `python3 tools/art/sprites_wave3.py unit_orc_warlord unit_boneguard`). See [`tools/art/README.md`](tools/art/README.md).
- **`tools/tile_art/`** — python3 (stdlib) + ImageMagick 7 (`magick`), toroidal-by-construction generators for the **10 seamless 512×512 terrain textures** (`tilekit.py`, `tiles_nature.py`, `tiles_built.py`, `generate_tiles.py`), plus `preview_sheet.png` (2×2 tiling contact sheet) and `seam_report.json` (wrap-seam metrics; passes when wrap-edge difference ≤ 1.05× the interior p99). Full rebuild ≈ 11 s generation + ~8 s preview/report on a multi-core machine; CLI supports tile names and `--preview` / `--seq`. See [`tools/tile_art/README.md`](tools/tile_art/README.md).
- **`tools/baku/`** — reproducible Baku (headless Blender 5.3) generators:
  - **Former icons (69), replaced in the game by painted ones:** `render_item_icons.js` (7 base item icons) plus 11 parallel worker modules `render_icons_blades.js`, `render_icons_heavy.js`, `render_icons_polearms.js`, `render_icons_bows.js`, `render_icons_tomes_storm.js`, `render_icons_tomes_arcane.js`, `render_icons_trinkets.js`, `render_icons_cloaks.js`, `render_icons_consumables.js`, `render_icons_categories.js`, `render_icons_badges.js` → all 69 `assets/icons/icon_*.png` at 256×256 RGBA. Each module renders only its own disjoint icon set; see `docs/BAKU_ART_PIPELINE.md` §3.
  - **3D props & unit miniatures:** 12 terrain prop `.glb`s + 56 unit miniatures — original class minis (`build_hero_minis.js`, `build_martial_minis.js`, `build_boss_and_mod_minis.js`), 41 character/class minis in `build_chars_*.js` (8 files), and 28 v2 detail-iteration modules `iterate_char01..18.js` + `iterate_class01..10.js` → 56 `assets/models/units/mini_*.glb` covering all 20 classes and all 37 character IDs; see `docs/BAKU_ART_PIPELINE.md` §2.1.
  - **Combat animations (12 strips):** normal `render_combat_anim_melee.js` (`slash`, `thrust`), `render_combat_anim_beasts.js` (`heavy`, `claw`), `render_combat_anim_ranged.js` (`bow_release`, `cast`) + crit `render_combat_anim_crit_<style>.js` (6 scripts) and `assemble_combat_anim_*.sh` → six normal + six crit 8-frame 2560×320 flipbooks under `assets/animations/combat/`; see `docs/BAKU_ART_PIPELINE.md` §3.1.
- **Before/after visual showcase:** `docs/art_showcase/` — `icons_before_after.png`, `characters_before_after.png`, `characters_after_grid.png`, `characters_v1_v2.png`, `characters_v2_after_grid.png`, `board_before_after.png`, `board_v2_after.png`, `combat_before_after.png`, `combat_animations_all.png`, `combat_normal_vs_crit.png`, `crit_before_after.png`, `crit_animations_all.png`.
- **`tools/armory_art/generate_icons.py`** (legacy SVG source) — old 64×64 Grand Armory SVG generator; refuses to overwrite Baku icons unless run with `--force-legacy`.
- **`tools/nightwatch_art/`** — `generate_icons.py` is the legacy 64×64 Nightwatch SVG generator (refuses to overwrite Baku icons unless run with `--force-legacy`; preview sheet `tools/nightwatch_art/preview_sheet.png`); `build_maps.py` deterministically regenerates `mods/nightwatch_campaign/maps/dusk_marsh.json` and `shadow_citadel.json` (base-pack terrains only, fog enabled, cutscenes/objectives/reinforcements).

### Audio Pipeline
- `SfxBank` generates 44 SFX at startup in memory (21 legacy + 23 expansion clips: 15 cinematic/UI + 8 combat-feel, 16-bit mono 22,050 Hz WAV, pooled playback, cooldowns, gain balancing, mute); no audio assets are required and headless/dummy-audio runs are safe.
- `AmbienceLayer` generates one seamless loop per biome (`plains`, `ember`, `frost`, `desert`, `highland`, `citadel`) lazily and caches it; `src/main.gd` sets the biome per map and toggles ambience with the `Sound FX` setting.
- `MusicLayer` generates 5 seamless loops (`title`, `battle`, `boss`, `victory`, `defeat`) lazily and caches them; `src/main.gd` switches tracks on title/battle (boss for `defeat_boss` maps)/result and respects the `Music` setting.
- All three audio layers are fully procedural and headless-safe; extending audio today means adding synthesized clip/track/biome definitions in code (there is no file-based audio drop-in path yet). `Sound FX` controls SFX + ambience; `Music` is a separate toggle.

### Playtest Simulator & Balance Tooling (`tools/playtest/`)
- `tools/playtest/playtest_sim.gd` — headless `SceneTree` AI-vs-player simulator that discovers every registered map via `DataRegistry`, runs seeded deterministic battles using `BattleState.execute` + `AiController` (with path-aware navigation and seize-tile routing for player-side units in the default `auto` policy; `--policy ai` runs pure `AiController` for all units), and records outcomes, turns, survivors, objectives, reinforcement events, command errors, and anomalies. The simulator runs at default `normal` difficulty (difficulty presets are not applied by the simulator) and does not use presenters/cutscenes/SFX/UI.
  - Command: `godot --headless --path . --script res://tools/playtest/playtest_sim.gd` (options: `--seeds`, `--max-turns`, `--map`, `--out`, `--policy auto|ai`, `--seed-base`, `--help`). Default output path: `res://tools/playtest/latest_results.json`.
  - `tools/playtest/latest_results.json` — machine-readable results of the most recent run. Latest recorded run (14 maps × 8 seeds, all 8 packs including `nightwatch_campaign`, generated `2026-12-15T00:57:20Z`): **112 runs, 63 wins (56.3%), 49 losses (43.8%), 0 timeouts, 0 failed commands, 0 registry errors**; all 14 maps are winnable and every run ended by a battle result.
  - `tools/playtest/REPORT.md` — human-readable **FINAL WAVE-3 SNAPSHOT** analysis synchronized with that same 8-pack / 14-map / 112-run dataset (methodology, per-map observations, pure-AI sensitivity pass, tuning suggestions, limitations). After changing data or balance, rerun the simulator and refresh the report.
  - Known simulator limitation for the two fog maps: hidden enemies cannot be targeted, but AI/simulator navigation can still approach unseen enemies, so `dusk_marsh`/`shadow_citadel` win rates are optimistic compared with human fog play.
- `docs/GAME_DESIGN_NOTES.md` — challenge/pacing design notes for `tactical_trials`, implemented data-driven difficulty levers, and a point-in-time list of future proposals (per-map challenge modifiers, reward/meta progression, deeper AI); treat its "future work" list as proposals rather than a description of current engine features.

---

## Architecture Overview

### Layer Ownership

| Directory | Owner Role | Allowed Dependencies | Forbidden Dependencies |
| :--- | :--- | :--- | :--- |
| `data/base/**`, `src/data/**` | `data-architect` | Godot built-ins, `src/data/**` | `src/core`, `src/view`, `src/ui`, `src/input`, `Node` |
| `src/core/**` | `core-engineer` | `src/data/**`, `src/core/**` | `src/view`, `src/ui`, `src/input`, `Node`/`SceneTree` |
| `src/view/**` | `view-engineer` | `src/data/**`, `src/core/**` (read-only queries & events) | Mutating `BattleState`, `src/ui` |
| `src/input/**`, `src/ui/**` | `ui-input-engineer` | `src/data/**`, `src/core/**` (read-only + creating `BattleCommand`s), `src/input/**` | Direct `BattleState` mutation, `src/view` internals |
| `project.godot`, `scenes/main.tscn`, `src/main.gd`, `docs/**` | `orchestrator` | Wires all layers together | — |
| `tests/**` | Shared (owned per test file by layer owner) | Target layer + `tests/test_runner.gd` | — |

`src/audio/` (`SfxBank`, `AmbienceLayer`, `MusicLayer`) is a Node-based presentation-support layer wired by `src/main.gd`; it never reads or mutates simulation state.

### Key Contracts
- **Pure simulation (`src/data/`, `src/core/`):** every class extends `RefCounted` with zero `Node`/`SceneTree`/`Control`/`Node3D` references; runs under `godot --headless`.
- **Single mutation path — `BattleCommand` + `BattleState`:** UI, AI, and tests never mutate `BattleState` directly. Every action is a serializable typed `BattleCommand` (`move`, `attack`, `attack_terrain`, `equip_weapon`, `unequip_gear`, `equip_gear`, `use_item`, `trade`, `change_class`, `wait`, `end_phase`) executed via:
  - `BattleState.setup(registry, map_id, rng_seed = 1337, scheduler = null)` — resolves and applies difficulty scaling, spawns units (with startup-due reinforcements), explores initial fog tiles, and checks objectives at setup. Set `difficulty_id` before calling `setup()`.
  - `validate_command(cmd) -> { ok, error }`
  - `execute(cmd) -> { ok, error, events }` — pushes a rollback snapshot (including RNG state, terrain, XP, triggered reinforcements, explored fog tiles, difficulty) and emits ordered `BattleEvent` dictionaries (including `reinforcements_arrived`, `battle_ended` with `winner_faction`).
  - `can_rollback()`, `rollback(steps = 1) -> { ok, events }`, `get_undo_depth()`
  - `serialize_snapshot()` / `restore_snapshot(snap)` — snapshots units (incl. `difficulty_stat_mult`), grid overrides, turn scheduler, RNG, winner, `difficulty_id`, `triggered_reinforcements`, and `explored_tiles` (JSON-safe `{x, y}` list); `restore_snapshot` clears the undo stack.
  - Read-only queries: `get_combat_forecast`, `get_reachable_tiles`, `get_attackable_tiles`, `get_attackable_terrain_tiles`, `get_terrain_attack_preview`, `get_attackable_enemy_ids`, `get_adjacent_ally_ids`, `get_danger_zone`, `get_objective_summary() -> { type, label, completed, progress }`, `get_objective_target_tile()`, and fog queries (`is_fog_enabled`, `get_visible_tiles`, `is_tile_visible`, `get_explored_tiles`, `is_unit_visible_to_player`).
- **Difficulty & fog contracts:** `RulesetDef.get_difficulty_preset(id)` normalizes unknown IDs to `normal` and returns `{id, name, description, enemy_stat_mult}`; `UnitInstance.difficulty_stat_mult` scales the 8 combat stats in `get_effective_stats()` (not `mov`/`con`) and serializes with the unit; `BattleState.difficulty_id` defaults to `"normal"`, falls back to `"normal"` for unknown preset IDs, and is persisted in snapshots. Fog visibility uses `ruleset.fog_sight_default` Manhattan radius around living units allied with the queried faction; hidden hostile units are rejected as attack targets (`"Target is hidden by fog of war."`).
- **Pluggable `TurnScheduler`:** base API `initialize`, `get_current_faction`, `get_turn_number`, `can_unit_act`, `on_unit_acted`, `advance_if_needed`, `force_end_phase`, `serialize`/`deserialize`. Default: `PhaseTurnScheduler` (Player → Enemy → Ally).
- **Combat pipeline:** `CombatResolver.forecast` (no RNG advance) → class/character stats (incl. difficulty scaling) → weapon & gear bonuses → terrain → weapon triangle & effectiveness → declarative `ModifierEngine` hooks → doubling & counter check. `CombatResolver.resolve` consumes `BattleRng` deterministically, applies HP/durability/auto-equip/defeat rules, awards XP/Job XP, and emits events.
- **AI contract:** `AiController.decide_unit_actions` returns deterministic `BattleCommand` lists; guard units hold posts while other same-faction units live and release when last; player-allied units route toward `get_objective_target_tile()` on seize maps; approach uses Dijkstra distance fields; low-HP self-heal uses consumables.
- **Data/persistence contracts:** `ProgressManager` (pure `RefCounted`, `user://progress.json`) exposes `load_from_disk`, `save_to_disk`, `record_result`, `get_map_record`, `has_cleared`, `list_cleared_maps`, `reset`, and static `compute_rank(turns, friendly_deaths)`. `GameSettings` (pure `RefCounted`, `user://settings.json`) exposes `combat_animations_enabled`, `animation_speed` (clamped 0.5–3.0), `sfx_muted`, `difficulty_id` (valid `story`/`normal`/`trial`), `cutscenes_enabled`, `music_enabled`.
- **Appearance & identity contract:** every character has a unique sprite file (`unit_*`) and every class has a `class_*` fallback sprite. `UnitView` and `CombatAnimationScreen._resolve_unit_sprite` use the active class sprite when `active_class_id` differs from the character's `starting_class_id` (class changed), otherwise the unique character `sprite_id`, then class sprite, then procedural monogram. `UnitView` exposes `get_resolved_sprite_id()`, `get_resolved_character_id()`, `get_resolved_starting_class_id()`, `get_resolved_class_id()`, `get_class_emblem_id()`, `get_last_attack_style()`, `get_attack_style_duration()`, and `animation_speed_scale` (clamped 0.25–4.0), plus `play_attack_style(target_world_pos, style, camera)` and an optional `style` argument on `play_attack_lunge` (styles: `sword`, `axe`, `lance`, `bow`, `tome`, `claw`). Class identity visuals (`ClassEmblem`, pedestal `ClassTrimRing`) hide under fog/death and refresh on class change/rollback.
- **`CombatantRig` (`src/ui/combatant_rig.gd`):** `class_name CombatantRig extends Control`, a read-only procedural articulated side-view fighter rig for `CombatAnimationScreen`. Public surface: `configure(unit, registry, is_left)`, `set_state(state, duration = 0.3, opts = {})` (`idle`, `windup`, `attack`, `cast`, `dodge`, `hit`, `guard`, `ko`, `victory`), `advance(delta)`, `get_state()`, `get_pose_snapshot()`, `reset_pose()`, `trigger_flash()`, `set_facing()`, `accent_signature()`. It renders class-distinct silhouettes/gear/weapons/mounts for all 18 classes with per-character palette variation and deterministic pose sampling; `CombatAnimationScreen` drives rigs in place of static sprite-only animation while legacy `_left_sprite`/`_right_sprite` textures remain populated for compatibility/fallback.
- **Presentation contracts:** `CombatPresenter` base class (`play_combat`, `bind_context`, `play_events`) is read-only against `BattleState`. `OnMapCombatPresenter.speed_scale` (clamped 0.25–4.0) scales on-map movement/combat waits, unit animations, and projectiles; `src/main.gd` wires it from `GameSettings.animation_speed` and applies the same speed divisor to enemy-phase pacing. `BoardView.set_fog_visibility(visible_tiles, explored_tiles, enabled)` dims tiles/hides unseen hostiles and cleans up on rebuild/disable. `BattleHud.update_objective(summary, fog_enabled = false)`, `show_reinforcements_banner(text)`, `update_minimap(state, cursor, fog_visible_tiles = [], fog_explored_tiles = [], fog_enabled = false)`, and `show_battle_result(victory, summary, rank = "", detail = "")` remain backward-compatible with shorter calls.
- **Input & UI contracts:** `InputRouter` emits semantic signals (`action_triggered`, `direction_pressed`, `pointer_moved`, `pointer_clicked`, `camera_pan_drag`, `device_changed`, plus `binding_captured`, `binding_capture_cancelled`, `binding_capture_rejected`) and owns conflict-free `InputConfig` bindings persisted to `user://controls.json`. `UiStack` routes `UiScreen` modals (`push_screen`, `pop_screen`, `replace_screen`, `top_screen`, `dispatch_action`, `is_blocking_board_input`, synchronous `depth()`/child order) with non-blocking entrance fades. `UiScreen` adds shared headless-safe motion helpers (`can_animate`, `animate_popup_open`, `pulse_control`, `flash_modulate`, `wire_press_feedback`, `cancel_control_motion`). `PauseControlsMenu` emits `difficulty_changed`, `cutscene_enabled_toggled`, `music_enabled_toggled`, `animation_speed_changed` with matching setters. `StoryCutsceneScreen` (`configure`, `play`, `advance`, `request_skip`, `was_skipped`, signal `finished(skipped)`) is purely presentational. `TitleScreen.configure(registry, progress = null)` shows clear status/best rank/turns and fog notes in the briefing.
- **Audio contracts:** `SfxBank` (Node; 21 legacy `SFX_IDS` + 23 `EXTRA_SFX_IDS` = 44 clips; `play`, `stop_all`, `has_sfx`, `list_sfx`, `list_all_sfx`, `get_stream`, `muted`, `volume_db`), `AmbienceLayer` (Node; 6 biomes), and `MusicLayer` (Node; 5 tracks; `set_track`, `get_current_track`, `list_tracks`, `start`, `stop`, `set_music_enabled`, `is_music_enabled`, `music_enabled`, `volume_db`, `get_track_stream`, signal `track_changed`). All are headless/dummy-audio safe.
- **Orchestrator (`src/main.gd`):** single integration node wiring `DataRegistry`, `GameSettings`, `ProgressManager`, `BattleState`, `BoardView`, `OnMapCombatPresenter`, `InputRouter`, `SfxBank`, `AmbienceLayer`, `MusicLayer`, `BattleHud`, `UiStack`, `TitleScreen`, `StoryCutsceneScreen`, `CombatAnimationScreen`, and `PauseControlsMenu`. It loads progress on boot/title, applies `difficulty_id` to new battles, gates cutscenes on `cutscenes_enabled`, syncs fog to board/HUD/minimap on every HUD refresh, wires `animation_speed` into the combat theatre, on-map presenter, and enemy-phase pacing, records results + rank + detail and persists progress when presenting battle results, and switches title/battle/boss/victory/defeat music tracks.

### Directory Tree
```text
.
├── project.godot              # Godot 4.8 project config (GL Compatibility, 1280x720)
├── scenes/main.tscn           # Minimal bootstrap scene (root Node + src/main.gd)
├── src/
│   ├── main.gd                # Orchestrator: CLI, lifecycle, cutscenes, fog, progress, music/ambience, speed
│   ├── data/                  # Pure RefCounted data layer
│   │   ├── data_registry.gd   # Layered JSON loader, merger, map/objective/reinforcement validator
│   │   ├── mod_extension_loader.gd  # Opt-in external script hook loader
│   │   ├── game_settings.gd   # user://settings.json (difficulty, cutscenes, music, speed, audio)
│   │   ├── progress_manager.gd # user://progress.json per-map clear records + rank computation
│   │   ├── save_manager.gd    # Suspend saves + replay logs
│   │   └── schemas/           # Typed defs: manifest, ruleset, terrain, class, character, item, skill, map
│   ├── core/                  # Pure RefCounted simulation
│   │   ├── battle_state.gd    # Commands, snapshots, rollback, objectives, reinforcements, difficulty, fog
│   │   ├── command.gd, rng.gd, grid.gd, pathfinder.gd
│   │   ├── unit.gd, item_instance.gd
│   │   ├── combat.gd, combat_forecast.gd, modifier_engine.gd
│   │   ├── turn_scheduler.gd, phase_turn_scheduler.gd
│   │   └── ai_controller.gd   # Profiles, forecast scoring, Dijkstra approach, guard release, seize routing
│   ├── view/                  # Read-only 2.5D presentation
│   │   ├── board_view.gd      # Tiles, overlays, fog overlay, biome mood lighting + weather
│   │   ├── terrain_props.gd   # Variant caps, CapRim, dense props incl. snow/ice
│   │   ├── unit_view.gd       # Class-aware sprites/emblems, grounded locomotion, attack styles, VFX
│   │   ├── tactical_camera.gd
│   │   └── combat_presenter.gd, on_map_combat_presenter.gd (speed_scale, attack styles, SFX)
│   ├── input/
│   │   ├── input_config.gd    # 15 semantic actions, conflict-free bindings, user://controls.json
│   │   └── input_router.gd    # Mouse/keyboard/gamepad router + cancellable/conflict-safe capture
│   ├── ui/                    # Stack-based UI screens (UiStack / UiScreen + motion helpers)
│   │   ├── title_screen.gd    # Hero backdrop, map selector, MISSION BRIEFING (progress + fog)
│   │   ├── story_cutscene_screen.gd
│   │   ├── combat_animation_screen.gd # Rig-driven cinematic theatre + VFX + medallions
│   │   ├── combatant_rig.gd   # Procedural articulated 18-class 2D fighter rig
│   │   ├── battle_hud.gd      # Turn banner, objective/FOW, minimap, cards, banners, result rank/detail
│   │   ├── pause_controls_menu.gd # Battle actions + difficulty/cutscene/music/speed/audio/settings
│   │   ├── action_menu.gd, combat_forecast_panel.gd
│   │   ├── inventory_panel.gd, unit_inspect_panel.gd
│   │   └── ui_theme.gd, icon_library.gd, ui_stack.gd, ui_screen.gd
│   └── audio/
│       ├── sfx_bank.gd        # 44 procedural clips (21 legacy + 23 expansion)
│       ├── ambience_layer.gd  # 6 procedural looping biome ambiences
│       └── music_layer.gd     # 5 procedural looping music tracks
├── data/base/                 # Base pack: manifest, ruleset, terrains, classes, characters, items, skills, maps/
├── mods/                      # Bundled packs: desert_frontier, fantasy_bestiary, frostspire_campaign,
│                              #   border_citadel, grand_armory, tactical_trials, nightwatch_campaign
├── assets/                    # backdrops/, portraits/, sprites/, textures/, icons/, ui/
├── tools/
│   ├── art/                   # Local python3 + ImageMagick generators (backdrops, portraits, sprites, wave3, class fallbacks, silhouette)
│   ├── armory_art/            # Grand Armory SVG -> PNG icon generator, SVG sources, preview sheet
│   ├── nightwatch_art/        # Nightwatch SVG -> PNG icon generator + deterministic fog-map generator
│   ├── tile_art/              # Seamless 512px terrain texture generator, preview sheet, seam report
│   └── playtest/              # Headless AI playtest simulator, REPORT.md, latest_results.json
├── tests/                     # Headless test runner + 30 suites
├── docs/                      # ARCHITECTURE.md, DATA_SCHEMAS.md, SUBAGENT_WORKFLOW.md, GAME_DESIGN_NOTES.md
├── .agents/skills/            # godot-headless-verify, author-data-pack, orchestrate-feature
└── AGENTS.md
```

---

## Testing & Verification

Run all suites with:
```bash
godot --headless --path . --script res://tests/test_runner.gd
```
**Last verified on Godot `4.8.stable` in this tree: 30 suites, 222 cases, 17,421 assertions, 0 failures.** Suites are discovered automatically from `tests/test_*.gd` and share the typed assertion helper `tests/test_context.gd` (`TestContext`).

| Suite | Focus |
| :--- | :--- |
| `test_audio_expansion` | Legacy 21-clip `SFX_IDS`/`list_sfx()` contract; 23 expansion clips (15 cinematic/UI + 8 combat-feel) valid/non-silent/deterministic; combat-feel SFX durations and headless playback; cooldown/mute/headless safety; `AmbienceLayer` all-biome loops, loop metadata, determinism, headless safety; `MusicLayer` 5 tracks valid WAV + loop metadata, deterministic stream reuse, invalid track/signal semantics, start/stop/enabled/volume headless safety. |
| `test_battle_fuzz_integration` | Fuzzes maps for invariants; mid-battle rollback and full replay-log determinism through `SaveManager` (with objectives/reinforcements); `change_class` command + rollback. |
| `test_combat_and_mods` | Weapon triangle, effectiveness, terrain/range/counter rules, `ModifierEngine` conditions/ops, declarative skills in forecast, doubling + deterministic resolve, mid-combat weapon break auto-equip, Job XP mastery and defeat events. |
| `test_combat_cinematics` | `CombatantRig` configures all 18 classes distinctly; pose states animate/advance/reset headless; weapon override, character palette uniqueness and fallback; `CombatAnimationScreen` prepares rigs, portrait medallions and resolves class-change-aware appearance; skip choreography reset and read-only safety. |
| `test_cutscene_and_cinematic_ui` | `StoryCutsceneScreen` all beat kinds, typewriter/confirm, skip via cancel/mouse/empty; HUD objective summaries & reinforcement banner; HUD click-blocking and 1280 px hints fit; HUD result rank/detail and fog-aware minimap; pause menu settings (difficulty/cutscene/music/speed) and layout; cinematic animation skip/cleanup; title screen hero backdrop; MISSION BRIEFING objectives/telegraphing/selection plus progress/rank clear status, fog note, and null fallback. |
| `test_data_registry` | Base pack load, typed schema helpers, mod override vs `_replace`, cross-reference validation, `ModExtensionLoader` opt-in gating, map optional §8.1 schema fields, `fog_of_war` parsing, **unique character `sprite_id`s across all packs**, all packs + Frostspire content load cleanly. |
| `test_data_validation_edge_cases` | Incompatible starting weapons, unknown skill triggers, mod loader traversal/absolute path rejection, dir-access map/mod discovery, map objective validation errors, reinforcement/cutscene validation errors (boss in reinforcement, duplicates, malformed beats, passability). |
| `test_difficulty_and_fog` | Difficulty presets scaling enemy stats/HP, unknown fallback & setup preserving ID, forecast changes with unscaled player/ally units, scaling applied to reinforcements, unit/snapshot/rollback persistence; fog disabled full-grid/empty-explored behavior, fog visible radius/alliances/sorted, hidden hostile attack filtering, explored-tile snapshot/rollback/suspend round-trip, objective target tile for seize/non-seize. |
| `test_equipment_rules` | Free weapon swap + follow-up action, accessory unequip ends turn, break auto-equip, adjacent-ally trade rules, consumable heal/depletion/end-turn. |
| `test_grand_armory_pack` | Grand Armory manifest/files, clean load with all packs, 29-item schema, 8 skills, 29 loadable non-empty icons, 3 characters + starting equipment, `armory_trials` map schema/spawns/reinforcements, balance sanity and anti-stall guards. |
| `test_grid_pathfinding` | `BattleRng` determinism/rollback, grid terrain costs, occupancy rules, pathfinding around water/bridge, path validation, melee/bow/tome ranges. |
| `test_input_config` | All 15 default actions bound, formatting/hints, remap persistence, missing-file defaults, `InputMap` registration, conflict rejection & unique primaries, router capture cancel/conflict rejection, pause menu capture flows. |
| `test_map_visual_upgrade` | Board visual regression: material cache & node budget, grounded/idempotent/ordered cursor/path/overlays, `TerrainProps` richness + bounded cap variants + top-y contract, lighting and biome moods finite. |
| `test_milestone3_ui_and_features` | Settings persistence, terrain attack UI flow + 3D tile hot-swap + rollback, animation screen read-only/skip, HUD XP/level-up display, 21-clip legacy `SfxBank` contract + cooldown/headless safety. |
| `test_movement_feel` | Grounded `UnitView` move path with no hop and exact finish, snap/skip/rollback sync, contact shadow grounding + fog/death toggles, planted idle (no vertical drift), grounded lunge/dodge restoring exactly, presenter `unit_moved` fast/non-fast preserving state. |
| `test_nightwatch_campaign_pack` | Nightwatch manifest/files and zero-error load with all packs, 6-item schema/weights/uses/granted skills, 6 icons loadable + `IconLibrary` resolution, 4 skills wired and evaluated through `ModifierEngine`, 3 characters spawn, 2 maps' fog/objectives/cutscenes/boss, passable unique spawns/reinforcements, battle setup fog/objective summaries, scheduled reinforcements. |
| `test_objectives_and_reinforcements` | Objective summary defaults/null safety, rout progress/completion/zero-hostile setup, `defeat_boss` victory/edges, `survive_turns` victory-after-required-turns, `seize` player/allied victory + enemy non-victory, reinforcement timing/phase, snapshot restore/backward compat, rollback retrigger, deterministic replay, invalid/duplicate placement fallback, new-unit activation, retryable failed spawns, all loaded maps' summary shape. |
| `test_performance_guards` | CI-safe performance/stability budgets: registry load + state setup across all maps, pathfinding/danger-zone/AI stress determinism, board build/rebuild node budget, fog-of-war board + minimap stability, camera bounds/zoom/picking, HUD minimap scalability, difficulty setup + progress manager budget, music/ambience synthesis budget and cleanup, scene-tree mount/unmount lifecycle. |
| `test_progress_manager` | Missing/corrupt files reset to empty, `record_result` victory/defeat semantics and best updates, `list_cleared_maps`/reset/serialize/deserialize, save/load round-trip merging and validation, rank thresholds. |
| `test_rollback_and_turns` | `BattleCommand` JSON round-trip, move/attack/rollback restoring exact state + RNG, player→enemy AI loop + fort heal, AI ranged/self-heal, pathing around rivers/walls, guard holding post, guard last-unit release, allied seize routing, suspend-save round-trip, victory detection and command lockout. |
| `test_save_manager` | Suspend save round-trip and identical post-load combat, corrupt/missing save handling, delete cleanup, replay determinism, 64-bit seed preservation. |
| `test_settings_and_terrain_data` | `GameSettings` defaults/clamping/disk round-trip/corrupt handling, destructible terrain schema, item weights/tags, encumbrance config, ruleset fog sight & difficulty presets, registry validation, Frostspire snow/ice terrains, mod loader scheme rejection. |
| `test_skill_triggers_and_allies` | `on_hit`/`on_kill`/`on_turn_start`/`on_turn_end` triggers, 3-faction alliance semantics and victory/defeat, class-change full-bag and HP-clamp edge cases. |
| `test_tactical_trials_pack` | Trial manifest/load with zero errors, 4 trial map contracts (objectives, spawns, reinforcements, cutscenes), battle setup counts and objective summaries, reinforcement schedules, seize-tile reachability within 8 movement turns, bounded AI smoke runs, `GAME_DESIGN_NOTES.md` presence. |
| `test_ui_integration_smoke` | Mounts `scenes/main.tscn`: title boot and start all 14 maps, inspect/class change cleanup, suspend/continue flow, action-menu cancel reverting a move, `UiStack` leak check, minimap sync + click navigation, cinematic wiring/objective HUD/reinforcements/ambience, difficulty/progress/music settings & fog wiring (mission/boss track selection, story scaling, result rank + persisted clear record, title briefing status, fog overlay/hud/minimap). |
| `test_ui_motion` | Headless UI motion/feedback checks: `UiStack` depth/children lifecycle and headless transitions; `ActionMenu` marker/focus/signals; `CombatForecastPanel` bars/badges and read-only state; `InventoryPanel` refresh/signals and read-only state; `UnitInspectPanel` class reveal/signals and read-only state. |
| `test_unit_and_turns` | `ItemInstance` lifecycle/serialization, class-driven stats + Job XP mastery, class change, weapon swap/auto-equip, accessory rules/bag capacity, unit serialization, `PhaseTurnScheduler` flow/serialization. |
| `test_unit_identity_and_feel` | `UnitView` class-aware appearance resolution (class change → class sprite, otherwise unique character sprite, fallback monogram); class emblem identity/visibility; grounded weapon-style attacks and `animation_speed_scale` clamping; `OnMapCombatPresenter.speed_scale` clamps/timings/events and read-only behavior. |
| `test_view_cinematic_fx` | Snow/ice/unknown `TerrainProps` fallback, `BoardView` biome weather/mood + rebuild cleanup, `UnitView` animations read-only/guards, presenter reinforcements and combat events fast/non-fast, overlay idempotency and rebuild invalidation, fog visibility hides hostiles, dims tiles, idempotent. |
| `test_weight_and_destructible_terrain` | Weight/encumbrance attack-speed and MOV penalties, unit XP/level-up stats + serialization, direct terrain attacks (wall/forest/bridge), collateral fire igniting forest, burning-forest phase damage + AI avoidance, rollback/suspend save restoring terrain and XP. |

Use `-- --suite <name>` to run one suite while iterating. Some UI suites mount the main scene and use temporary files under `user://` (including backups/restores of the suspend-save and progress slots) and clean up after themselves. The separate playtest simulator (`tools/playtest/playtest_sim.gd`) can be run for full balance sweeps beyond unit tests.

---

## Troubleshooting & FAQ

**The game starts headless but `--screenshot` creates no PNG.**
`src/main.gd` detects `DisplayServer.get_name() == "headless"`, prints `SCREENSHOT_SKIPPED_HEADLESS: <path>`, and exits `0` — headless mode has no rendered viewport to capture. Run with a real display or `xvfb-run -a godot --path . -- --screenshot /tmp/preview.png`. Headless/fast/`--screenshot` runs also skip intro/outro cutscenes and combat-theatre sequences by design, and `OnMapCombatPresenter` enables `fast_mode` automatically under headless so tests don't wait on animation timers.

**I get parse errors about unknown `class_name`s after pulling new files.**
Refresh imports and the global class cache:
```bash
godot --headless --path . --import --quit
```
Then re-run `godot --headless --path . --check-only --script res://src/main.gd` (the first import is also needed to generate `.import` files for new PNGs under `res://assets/` and `res://mods/`). Delete the `.godot/` cache only if it is stale or corrupted, then re-import.

**The project fails to open or parse in my editor.**
This repository targets **Godot 4.8 standard (GDScript)** with the GL Compatibility renderer. Check `godot --version`; earlier 4.x releases may reject newer syntax/tagged types used here, and the .NET build is not required.

**A mod fails to load or a map/character is missing.**
On startup look for `[DataRegistry] <error>` lines; `DataRegistry.load_all()` also returns the error list. Common causes: missing/invalid `manifest.json`, missing dependency ID, JSON syntax errors, unknown terrain/character/item/class/skill references, class-incompatible starting weapons, starting bags over `bag_capacity`, spawns or reinforcement spawns out of bounds/on impassable terrain, duplicate tile coordinates, duplicate or empty `unit_id`s across spawns/reinforcements, invalid objectives (unknown type, `defeat_boss` boss_id not matching any spawn or reinforcement unit_id, `survive_turns` turns < 1, out-of-bounds `seize` tile), malformed cutscene/reinforcement arrays or beat kinds, unknown skill triggers, or broken `maps/*.json`. Validate JSON with the `python3` one-liner in the mod walkthrough and run the data suites. All discovered packs under `mods/` and `user://mods/` load automatically (there is no in-game mod enable/disable toggle yet); remove or rename a folder to exclude it.

**Bundled mod content affects the base game.**
Packs under `res://mods/` are auto-loaded alongside `user://mods/`. Base entities are only changed by a pack that overrides the same ID; bundled packs mainly add new IDs and maps. Remove a bundled pack folder from `mods/` if you need to test base-only content.

**Why did my unit change appearance after class change?**
By design: when a unit's `active_class_id` differs from its character's `starting_class_id`, `UnitView` and the combat theatre resolve the active class's sprite (`class_<class_id>` / `ClassDef.sprite_id`) instead of the character's unique sprite so the new class is readable on the board. Reverting to the starting class (or undoing the class change via rollback) restores the unique character sprite. All 57 characters have unique `unit_*` sprites, and 20 classes have `class_*` fallback sprites. Classes added only by a mod without their own `class_*.png` fall back to the procedural monogram emblem.

**Why do the fighters in the combat theatre look like vector figures instead of PNG sprites?**
`CombatAnimationScreen` now drives procedural articulated `CombatantRig` fighters (drawn in code from class specs + character-derived palettes) rather than animating the static unit PNGs directly. This is intentional: there are no frame-sheet/skeleton assets, so every pose (windup, slash/heavy/thrust/bow_release/cast/claw attacks, cast, dodge, hit, guard, KO, victory) is sampled procedurally and deterministically. The legacy `_left_sprite`/`_right_sprite` texture nodes are still populated with the resolved unit/class PNGs for compatibility and fallback; portrait medallions use the actual `assets/portraits/*.png` art when present.

**How does Animation Speed affect the game?**
The Pause/Controls `Animation Speed` setting (`0.5x/1.0x/1.5x/2.0x` in the UI) is stored in `animation_speed` (clamped 0.5–3.0) and drives three things: the side-view `CombatAnimationScreen` sequence timings, `OnMapCombatPresenter.speed_scale` (clamped 0.25–4.0, scaling waits, UnitView move/lunge/dodge/attack-style durations, and projectiles), and the enemy-phase pacing pauses (0.45 s and 0.12 s divided by the speed). It does not change gameplay rules or simulation results.

**How does difficulty work? Which battles does a difficulty change affect?**
`Difficulty` in the Pause/Controls menu (Story 0.85×, Normal 1.0×, Trial 1.15×) is saved to `user://settings.json` and applied when a **new** battle starts. Mid-battle changes do not alter the active battle; a resumed suspend save keeps the difficulty stored in its snapshot. The multiplier scales hostile-to-player units and spawned enemy reinforcements on `hp/str/mag/dex/spd/lck/def/res` only (`mov`/`con` are never scaled); player and ally units are unaffected. Progress records store the difficulty of the active battle (`best_difficulty` is updated on victories to the winning difficulty; `last_rank`/`last_played_turns` are updated for every recorded result). The headless playtest simulator runs at default `normal` difficulty.

**Why is there no fog on my favorite map? What are the fog limitations?**
Fog of war is opt-in per map via `"fog_of_war": true`; only `dusk_marsh` and `shadow_citadel` (Nightwatch campaign) enable it. Sight is a Manhattan radius (`ruleset.fog_sight_default`, default 5) around living player/ally units — terrain and walls do not block line of sight. Hidden hostile units cannot be targeted, are hidden on the board/minimap, and appear when a unit moves into sight. Explored tiles are kept per battle and restored by rollback and suspend saves, but exploration resets when a new battle starts and is not written to `user://progress.json`. AI approach ignores visibility (it can walk toward unseen enemies even though it cannot attack them), so fog maps are harder for human players than simulator win rates suggest.

**Why didn't my result save a rank or clear? / How do I reset progress?**
Only victories set `cleared`, increment `clears`/`victories`, and improve `best_rank`/`best_turns`; defeats only update `last_played_turns`/`last_rank` and show the detail line without a rank badge. Ranks use turns and friendly deaths (player + ally losses relative to the starting living player + ally count): S = 0 deaths and ≤ 7 turns, A = 0 deaths or ≤ 10 turns, B = ≤ 1 death or ≤ 15 turns, otherwise C. Progress lives in `user://progress.json`; delete that file to wipe all clear records, best ranks, and best turn counts (corrupt/missing files load as empty).

**Where did cutscenes, music, or fast combat animations go?**
Check the Pause & Controls menu (`Controls & Bindings` on the title screen): `Cutscenes: ON/OFF` gates intro/outro cutscenes, `Music: ON/OFF` gates `MusicLayer`, `Sound FX: ON/OFF` controls SFX + biome ambience, `Combat Animations` switches between the side-view theatre and on-map presentation, and `Animation Speed` cycles `0.5x/1.0x/1.5x/2.0x`. Headless mode also skips cutscenes and uses fast battle presentation, and `--screenshot` mode skips intro cutscenes.

**Why did my undo history disappear after Continue Suspend Save?**
`BattleState.restore_snapshot()` clears the rollback/undo stack. A resumed suspend save plays forward from the saved state; it cannot undo actions from before the save. Fresh undo entries work normally after resuming.

**Why does the objective panel show `Turns survived: 6/6` without completion?**
`survive_turns` victory fires once the turn number **exceeds** `turns` (e.g., after surviving turn 6's enemy phase and entering turn 7). On a loss during the final required turn the progress text can show `N/N` with `completed=false` (the playtest report notes the HUD phrasing for this state as `Survive the final turn!`).

**Rebinding a key says it was rejected or nothing happened.**
Esc and Right-Click cancel an active rebind capture; a key/button already assigned to another action is rejected to keep bindings conflict-free. Use `Reset Controls to Defaults` (or delete `user://controls.json`) to restore defaults.

**Where are my settings, controls, progress, and saves stored? Where do I reset them?**
All persistent user files live under Godot's `user://` directory (on Linux typically `~/.local/share/godot/app_userdata/Noname Tactical RPG/`):

| File / Folder | Written By | Reset / Delete To |
| :--- | :--- | :--- |
| `user://controls.json` | `InputConfig` / `InputRouter` on rebind or `Reset Controls to Defaults` | Delete the file (defaults regenerate) or use `Reset Controls to Defaults` in the Pause/Controls menu. |
| `user://settings.json` | `GameSettings` on any settings toggle (combat animations, SFX mute, difficulty, cutscenes, music, animation speed) | Delete the file to restore defaults (`difficulty_id="normal"`, `cutscenes_enabled=true`, `music_enabled=true`, `combat_animations_enabled=true`, `sfx_muted=false`, `animation_speed=1.0`). |
| `user://progress.json` | `ProgressManager` whenever a battle result is presented | Delete the file to clear all per-map clear records, best ranks/turns/difficulty, and last-result fields. |
| `user://saves/suspend_save.json` | `SaveManager.save_suspend` ("Save & Suspend") | Delete the file to clear the suspend save; it is also deleted automatically when a battle ends. Invalid/corrupt files are ignored by the title screen. |
| `user://saves/replays/` | `SaveManager` default replay directory constant (APIs/tests pass explicit paths) | Delete saved replay JSON files as needed. |

**Tests print errors or fail on the second run.**
Ensure no other Godot instance is editing `user://` files at the same time, run the import step first, and start from a clean cache. The runner only returns exit code `0` when all suites report `PASS` with zero failures. `test_ui_integration_smoke` backs up and restores `user://progress.json` / suspend files it touches.

**There is no sound in headless runs.**
Expected — `SfxBank`, `AmbienceLayer`, and `MusicLayer` detect dummy/headless audio and skip playback safely. Sound plays in normal desktop runs; use the Pause/Controls `Sound FX` and `Music` toggles independently.

**Is the playtest report in sync with the data?**
Yes as of the latest recorded run: both `tools/playtest/latest_results.json` and `tools/playtest/REPORT.md` (FINAL WAVE-3 SNAPSHOT) cover 8 packs, 14 maps, and 112 runs (63 wins / 49 losses / 0 timeouts / 0 failed commands, generated `2026-12-15T00:57:20Z`). After changing maps or balance, rerun `godot --headless --path . --script res://tools/playtest/playtest_sim.gd` and refresh the report; remember the simulator is AI-vs-AI at `normal` difficulty, not a human playtest, and fog-map results are optimistic because AI navigation ignores visibility.

**Feature limitations to be aware of.**
Combat theatre fighters are procedural `CombatantRig` drawings — there are no skeleton/animation frame-sheet assets, and legacy sprite textures remain populated only for compatibility/fallback; class change displays the active class sprite instead of the character's unique sprite; fog is enabled only on Nightwatch maps with simple radius sight (no wall/terrain line-of-sight blocking) and per-battle exploration; no per-map challenge modifiers/reward tracks or in-game replay viewer; AI units do not swap weapons, trade, break terrain, or change class; all audio (SFX/ambience/music) and art are procedural/generated with no file-based audio drop-in; undoing past an AI phase can require multiple rollback steps because the main controller rewinds to your Player Phase; simulator/art/tile tools are developer-facing scripts, not in-game menus; `GAME_DESIGN_NOTES.md` future-work items are proposals, not commitments.

---

## Documentation & Workflow Links

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — layer ownership, cross-layer contracts, command/event model, presentation/input/UI/audio contracts (including difficulty, fog, progress, music, appearance resolution, `CombatantRig`, presenter speed, and settings UI).
- [`docs/DATA_SCHEMAS.md`](docs/DATA_SCHEMAS.md) — JSON schemas for manifests, rulesets (difficulty presets + fog sight), terrains, classes, characters, items, skills, maps (§8.1 fog/objectives/reinforcements/cutscenes), and §9 persistent progress.
- [`docs/GAME_DESIGN_NOTES.md`](docs/GAME_DESIGN_NOTES.md) — Tactical Trials design rationale, implemented difficulty levers, playtest observations, and point-in-time future proposals.
- [`docs/SUBAGENT_WORKFLOW.md`](docs/SUBAGENT_WORKFLOW.md) — four-phase orchestrator/subagent protocol, ownership boundaries, and reporting standard.
- [`AGENTS.md`](AGENTS.md) — core rules and invariants for all contributors.
- [`.agents/skills/godot-headless-verify/SKILL.md`](.agents/skills/godot-headless-verify/SKILL.md) — import, parse check, layer-isolation grep, headless tests, and screenshot verification.
- [`.agents/skills/author-data-pack/SKILL.md`](.agents/skills/author-data-pack/SKILL.md) — data pack authoring conventions and validation checklist.
- [`.agents/skills/orchestrate-feature/SKILL.md`](.agents/skills/orchestrate-feature/SKILL.md) — multi-agent feature orchestration runbook.
- [`tools/art/README.md`](tools/art/README.md) — local vector/raster illustration pipeline (backdrops, portraits, unit/wave-3/class sprites, title silhouette).
- [`tools/tile_art/README.md`](tools/tile_art/README.md) — seamless 512px terrain texture generator, tiling guarantees, seam verification, and limitations.
- [`tools/playtest/REPORT.md`](tools/playtest/REPORT.md) — FINAL WAVE-3 AI-vs-player playtest methodology, per-map observations, sensitivity analysis, and tuning suggestions.

---

## License

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)

Except as noted below, this project is licensed under the [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE) (`LicenseRef-MITNC-1.0`) — MIT-style permissive terms for everyone except Anthropic, PBC and its affiliates (including Claude, Claude Code, and Anthropic-operated crawlers, pipelines, and models), which are excluded from all rights. See [`LICENSE`](LICENSE) for the full terms. This is a source-available license, not OSI-approved open source.

### Third-party carve-out

`.agents/skills/baku/` is **not** authored by oakdevs and is **excluded** from the MITNC-1.0 license above. It contains documentation copied verbatim from the upstream Baku CLI distribution (matching Baku 0.7.1) and remains under its original upstream terms: the GNU General Public License, version 3 or (at your option) any later version (`GPL-3.0-or-later`). A copy of the upstream Baku license notice is included at [`.agents/skills/baku/LICENSE`](.agents/skills/baku/LICENSE). All other files in this repository — including `.agents/skills/baku-game-art/` and the project's own art-generation scripts — are original project work under MITNC-1.0.
