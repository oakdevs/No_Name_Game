# Data & Mod Pack Schemas

Base game content (`res://data/base/`) and all mods (`user://mods/<mod_id>/`) use the exact same JSON schema and loader. When multiple packs define the same `id`, later packs in load order shallow-merge top-level fields (or replace entries if `"_replace": true`).

## 1. `manifest.json`
```json
{
  "id": "base",
  "name": "Base Tactical Pack",
  "version": "0.1.0",
  "load_order": 0,
  "dependencies": [],
  "script_hooks": {
    "turn_schedulers": {},
    "combat_presenters": {},
    "ai_profiles": {}
  }
}
```
*External scripts in `script_hooks` are opt-in and only loaded when explicitly enabled in user mod config.*

## 2. `ruleset.json`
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
  "elevation_threshold": 0.5,
  "elevation_hit_bonus": 10,
  "elevation_dmg_bonus": 1,
  "difficulty_presets": {
    "story": { "name": "Story", "description": "Relaxed enemy stats for learning the tactics loop.", "enemy_stat_mult": 0.85 },
    "normal": { "name": "Normal", "description": "Intended baseline experience.", "enemy_stat_mult": 1.0 },
    "trial": { "name": "Trial", "description": "Hardened enemies for veterans.", "enemy_stat_mult": 1.15 }
  },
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
*Elevation combat settings: `elevation_threshold` (default `0.5`, clamped `>= 0.1`), `elevation_hit_bonus` (default `10`), and `elevation_dmg_bonus` (default `1`) are all clamped `>= 0`. When `attacker_tile_elevation - defender_tile_elevation >= elevation_threshold`, the attacker gains `+elevation_hit_bonus` Hit and `+elevation_dmg_bonus` Might; when the difference is `<= -elevation_threshold`, the attacker suffers `-elevation_hit_bonus` Hit (and the defender gets the high-ground bonus on their own strikes).*

## 3. `terrains.json`
Array or keyed object of terrain definitions:
```json
{
  "plains": {
    "id": "plains",
    "name": "Plains",
    "avoid": 0,
    "def": 0,
    "res": 0,
    "heal_pct": 0,
    "move_cost": { "infantry": 1, "cavalry": 1, "armored": 1, "flier": 1 },
    "color": "#6b8e4e",
    "default_elevation": 0.0
  },
  "forest": {
    "id": "forest",
    "name": "Forest",
    "avoid": 20,
    "def": 1,
    "res": 0,
    "heal_pct": 0,
    "move_cost": { "infantry": 2, "cavalry": 3, "armored": 2, "flier": 1 },
    "color": "#3d6b35",
    "default_elevation": 0.15
  }
}
```
*A `move_cost` of `-1` (or `>= 99`) means impassable for that movement type.*

## 4. `classes.json` (Class-Driven Progression)
```json
{
  "vanguard": {
    "id": "vanguard",
    "name": "Vanguard",
    "movement_type": "infantry",
    "weapon_categories": ["sword", "lance"],
    "assist_skills": ["shove", "rally"],
    "tags": ["infantry"],
    "base_stats": {
      "hp": 24, "str": 8, "mag": 2, "dex": 7, "spd": 7,
      "lck": 5, "def": 6, "res": 3, "mov": 5, "con": 8
    },
    "mastery_xp": 100,
    "class_skills": [
      { "skill_id": "vanguard_stance", "unlock_job_xp": 0 },
      { "skill_id": "resolve", "unlock_job_xp": 100 }
    ],
    "sprite_id": "class_vanguard"
  }
}
```
*`weapon_categories` accepts `"sword"`, `"lance"`, `"axe"`, `"bow"`, `"tome"`, and `"staff"`. Base `mage` supports `["tome", "staff"]`; the base `cleric` class supports `["staff", "tome"]` (`movement_type: "infantry"`, hp 20 / mag 9 / res 10, `mastery_xp: 80`, class skills `pack_tactics` at 0 Job XP and `resolve` at 80 Job XP, `sprite_id: "class_mage"`).*
- **`assist_skills`** (optional `Array[String]`/`PackedStringArray`, default `[]`): support actions available to the class via `BattleCommand.assist`. Supported IDs are `"shove"` (push adjacent ally one tile away), `"reposition"` (pull adjacent ally across the actor), `"rally"` (grant adjacent allies `power_up` + `guard_up`), and `"dance"` (refresh an already-acted adjacent ally, cannot target another dancer). Base assignments: `vanguard` `["shove", "rally"]`, `cavalier` `["reposition"]`, `brigand`/`knight` `["shove"]`, `cleric` `["rally"]`, `dancer` `["dance"]`, `sword_lord` `["shove"]`; from the packs `halberdier` `["shove"]`, `shrine_guardian` `["reposition"]`; when omitted/empty, `BattleState.get_unit_assist_skills()` falls back to a built-in class-to-assist table.
- **`sight_bonus`** (optional `int`, default `0`, clamped `-2..4`): per-class Fog of War sight radius modifier added to `ruleset.fog_sight_default` (plus `+1` on high ground `elevation >= elevation_threshold` and `torch` potency). Base `cavalier` grants `sight_bonus: 1`; all other base classes default to `0`.
- **`duel_style`** (optional `String`, default `""`; also on `characters.json` entries, where it counts while the character still has its starting class): how the unit fights in the 3D duel. Styles per weapon category (`src/ui/duel/duel_styles.gd`): sword `"sword"`; axe `"axe"`, `"greataxe"`; lance `"pike"`, `"spear"`, `"lantern"`, `"halberd"`, `"dragoon"`. Empty, unknown or meant for another weapon category: the usual style of the weapon in hand. Presentation only, no effect on the rules. Classes with `movement_type` `"cavalry"` or `"flier"` get the 3D duel only with a valid `duel_style`.
- **`dancer` class:** base `dancer` uses `movement_type: "infantry"`, `weapon_categories: ["sword"]`, `assist_skills: ["dance"]`, `tags: ["infantry"]`, `mastery_xp: 80`, `class_skills: []`, `sprite_id: "class_vanguard"`, and base stats hp 19 / str 5 / mag 6 / dex 10 / spd 12 / lck 12 / def 4 / res 7 / mov 5 / con 4.

## 5. `characters.json`
Lightweight identity + personal modifiers layered onto the active class:
```json
{
  "rowan": {
    "id": "rowan",
    "name": "Rowan",
    "faction": "player",
    "starting_class_id": "vanguard",
    "stat_mods": { "hp": 2, "spd": 1 },
    "personal_skills": ["duelist_focus"],
    "starting_equipment": {
      "weapon": "iron_sword",
      "accessory": "iron_ring"
    },
    "starting_bag": ["steel_sword", "vulnerary"],
    "portrait_id": "portrait_rowan",
    "sprite_id": "unit_rowan",
    "ai_profile": "aggressive"
  }
}
```
- **`model_id`** (optional `String`, default: the character's `id`): key of the board figure, `res://assets/models/units/mini_<model_id>.glb`, and of the duel model where one of that name exists, shown while the unit is in its starting class. For one person under two character ids: base `aldric_lancer` has `"model_id": "aldric"` and shows the figure of the bestiary's `aldric`. After a class change the class figure is shown as always.

## 6. `items.json`
Unified schema for weapons, accessories, and consumables:
```json
{
  "iron_sword": {
    "id": "iron_sword",
    "name": "Iron Sword",
    "item_type": "weapon",
    "weapon_category": "sword",
    "damage_type": "physical",
    "might": 5,
    "hit": 90,
    "crit": 0,
    "weight": 5,
    "min_range": 1,
    "max_range": 1,
    "max_uses": 30,
    "price": 300,
    "effective_against": [],
    "stat_bonuses": {},
    "granted_skills": []
  },
  "iron_ring": {
    "id": "iron_ring",
    "name": "Guard Ring",
    "item_type": "accessory",
    "max_uses": -1,
    "stat_bonuses": { "def": 2, "res": 1 },
    "granted_skills": []
  },
  "vulnerary": {
    "id": "vulnerary",
    "name": "Vulnerary",
    "item_type": "consumable",
    "category": "consumable",
    "weight": 1,
    "max_uses": 3,
    "effect": { "type": "heal_hp", "amount": 12 }
  },
  "heal_staff": {
    "id": "heal_staff",
    "name": "Heal Staff",
    "item_type": "weapon",
    "category": "staff",
    "weapon_category": "staff",
    "damage_type": "magical",
    "might": 10,
    "hit": 100,
    "crit": 0,
    "weight": 2,
    "min_range": 1,
    "max_range": 1,
    "max_uses": 15,
    "is_magical": true,
    "effective_against": [],
    "stat_bonuses": {},
    "granted_skills": [],
    "effect": {
      "type": "heal_ally",
      "base_heal": 10,
      "mag_scale": 0.5
    }
  },
  "ward_tonic": {
    "id": "ward_tonic",
    "name": "Ward Tonic",
    "item_type": "consumable",
    "category": "consumable",
    "weight": 1,
    "max_uses": 2,
    "effect": {
      "type": "apply_status",
      "status": { "id": "guard_up", "turns": 3, "potency": 3 }
    }
  }
}
```
*`max_uses: -1` denotes infinite durability/uses. `weight`, `category`, `is_magical`, `terrain_tags`, `terrain_damage_bonus`, `can_target_terrain`, and `price` are optional; `category` defaults to `item_type` when omitted.*
- **`price`** (optional `int`, default `0`): explicit Armory buy price in gold. `ItemDef.get_shop_price()` returns `price` when `> 0`; otherwise it computes a deterministic fallback `max(150, might * 40 + max_uses * 8 + (200 if staff) + (180 if accessory))` (so infinite `max_uses` of `-1` subtracts 8). `CampaignManager.buy_item()` charges this price and `sell_convoy_item()` refunds `floor(price * 0.5)`.

### 6.1 Staff, Status & Consumable Effect Fields
- **Staff items:** Recognized when `"category": "staff"` or `"weapon_category": "staff"` (`ItemDef.is_staff()`). Base staves use `"item_type": "weapon"`, `"weapon_category": "staff"`, `"damage_type": "magical"`, `"is_magical": true`, and an `effect` block. Only units whose active class lists `"staff"` in `weapon_categories` may equip/use them; they occupy the `weapon` equipment slot or bag.
- **`effect.type` values** (supported set: `heal_hp`, `heal_ally`, `apply_status`, `cure_status`):
  - `"heal_hp"` — consumable instant healing: `{ "type": "heal_hp", "amount": int }` on self or an adjacent allied unit via `use_item`.
  - `"heal_ally"` — staff healing via the `heal` command: `{ "type": "heal_ally", "base_heal": int, "mag_scale": float }`. Healing is `max(1, round(base_heal + user_mag * mag_scale))`; defaults are `base_heal = item.might` and `mag_scale = 0.5`.
  - `"apply_status"` — consumable status application: `{ "type": "apply_status", "status": { "id": String, "turns": int, "potency": int } }` on self or an adjacent allied unit. Requires non-empty `id` and `turns > 0`. Base items include `ward_tonic` (`guard_up`) and `torch` (`torch`, 3 turns / potency 3, granting `+3` Fog of War sight radius).
  - `"cure_status"` — consumable status cleanse: `{ "type": "cure_status", "statuses": Array[String] }` (defaults to `["poison", "slow"]`) on self or an adjacent allied unit that currently has at least one matching status; emits `status_cured`. Base item: `antidote`.
- **`inflicts_status`** (optional weapon field): `{ "id": String, "turns": int, "potency": int }`. Defaults are `turns = 0`, `potency = 0`; ignored if `id` is empty. When a weapon hit lands on a surviving target, the status is applied and a `status_applied` event is emitted. Supported base status IDs are `poison`, `regen`, `guard_up`, `power_up`, `slow`, and `torch` (behavior in `docs/ARCHITECTURE.md` §3.2). Base weapons also include `horseslayer` (anti-cavalry lance) and `venom_blade` (poison-inflicting sword).

## 7. `skills.json` (Declarative Trigger / Condition / Effect Hooks)
```json
{
  "vanguard_stance": {
    "id": "vanguard_stance",
    "name": "Vanguard Stance",
    "description": "+2 Def when defending.",
    "trigger": "on_defend",
    "conditions": [
      { "type": "is_defender" }
    ],
    "effects": [
      { "stat": "def", "op": "add", "value": 2 }
    ]
  },
  "resolve": {
    "id": "resolve",
    "name": "Resolve",
    "description": "+15 Crit and +10 Hit when HP <= 50%.",
    "trigger": "on_forecast",
    "conditions": [
      { "type": "hp_pct_lte", "value": 0.5 }
    ],
    "effects": [
      { "stat": "crit", "op": "add", "value": 15 },
      { "stat": "hit", "op": "add", "value": 10 }
    ]
  }
}
```
Supported triggers (extensible): `on_forecast`, `on_attack`, `on_defend`, `on_hit`, `on_kill`, `on_turn_start`, `on_turn_end`.
Supported conditions: `is_attacker`, `is_defender`, `hp_pct_lte`, `hp_pct_gte`, `terrain_is`, `weapon_category_is`, `target_has_tag`, `adjacent_ally_count_gte`.
Supported effect ops: `add`, `mul`, `override` on combat/unit stats (`atk`, `def`, `res`, `hit`, `avoid`, `crit`, `crit_avoid`, `attack_speed`, `damage_out`, `damage_in`).

Added with the second cast (each is used by the class named, any skill may use them):
- Condition `elevation_diff_gte` (`value`, default `0.5`): the unit stands at least that much higher than its foe (dragoon).
- Trigger `on_combat_end`: once per fight, for the unit that started it, if it is still standing. Its one effect stat is `step_back` (op `add`): the unit slips `value` tiles away from the foe, straight back if it can, only onto free and harmless ground it could walk on; otherwise it stays (rogue). The step is reported as a `unit_moved` event with `"reason": "step_back"`.
- Effect field `scope` (default `"self"`): `"adjacent_allies"` (allies beside the unit; triggers `on_hit`, `on_turn_start`, `on_turn_end`) or `"target_adjacent_enemies"` (foes beside the one that was hit; trigger `on_hit`). With a scope the effect stat is one of `heal_hp`, `heal_pct`, `damage_out` (never defeats: 1 HP is left) or `status`, which takes a `status` object like `inflicts_status` (war monk, bard, alchemist). Effects on bystanders are reported after `combat_ended`.
```json
{ "stat": "status", "op": "add", "value": 1, "scope": "adjacent_allies", "status": { "id": "power_up", "turns": 1, "potency": 2 } }
```

## 8. `maps/<map_id>.json`
```json
{
  "id": "demo_skirmish",
  "name": "Border Crossing",
  "width": 12,
  "height": 10,
  "default_terrain": "plains",
  "backdrop_id": "border_crossing",
  "fog_of_war": false,
  "factions": ["player", "enemy"],
  "tiles": [
    { "x": 3, "y": 4, "terrain": "forest", "elevation": 0.2 }
  ],
  "spawns": [
    { "unit_id": "player_1", "character_id": "rowan", "faction": "player", "x": 2, "y": 7 }
  ],
  "objective": {
    "type": "rout",
    "label": "Rout all enemy forces"
  },
  "reinforcements": [
    {
      "turn": 2,
      "phase": "enemy",
      "faction": "enemy",
      "spawns": [
        { "unit_id": "reinforcement_1", "character_id": "cavalier_1", "faction": "enemy", "x": 18, "y": 2 }
      ]
    }
  ],
  "intro_cutscene": [
    {
      "kind": "dialogue",
      "speaker": "Rowan",
      "portrait_id": "portrait_rowan",
      "side": "left",
      "text": "Hold the crossing. No raider leaves this valley.",
      "background": "border_crossing"
    }
  ],
  "outro_victory": [ ... ],
  "outro_defeat": [ ... ]
}
```
*Tiles omitted from `tiles` inherit `default_terrain` and its `default_elevation`.*
- `order` (optional integer, default 0): place in the pack's map list. Maps are listed by pack (load order), then `order`, then `name`. A mod that overrides an existing map keeps that map's original pack position.

### 8.1 Optional Map Presentation, Objective & Reinforcement Fields (all optional; defaults preserve legacy behavior)
- `backdrop_id: String` — art key for `res://assets/backdrops/backdrop_<backdrop_id>.png`. Defaults to `map_id`.
- Look of one spawn (in `spawns` and in reinforcement waves; none of these changes a rule): `display_name`, `portrait_id`, `sprite_id` and `model_id`, each a `String` that replaces the character's own. `model_id` is the key of the board figure (`mini_<model_id>.glb`) and of the duel model while the unit is in its starting class; it is saved with the battle. For a named foe built on a shared character, e.g. the Glacier Castellan on `knight_boss`:
  `{ "unit_id": "enemy_3", "character_id": "knight_boss", "faction": "enemy", "x": 12, "y": 2, "display_name": "Glacier Castellan", "portrait_id": "portrait_glacier_castellan", "sprite_id": "unit_glacier_castellan", "model_id": "glacier_castellan" }`
- `fog_of_war: bool` — player-side fog of war toggle (default `false`). When `true`, hostile units are only visible on tiles within `ruleset.fog_sight_default` Manhattan tiles of a living player/ally unit; explored tiles persist per battle snapshot.
- `intro_cutscene`, `outro_victory`, `outro_defeat: Array[Dictionary]` — ordered cutscene beats played before battle start / on victory / on defeat. Empty/omitted = no cutscene. Each beat:
  - `kind: String` — `"dialogue"` (default), `"narration"`, or `"title_card"`.
  - `speaker: String` — display name (optional; default `"Narrator"` for narration).
  - `portrait_id: String` — optional key resolved as `res://assets/portraits/<portrait_id>.png`, falling back to `res://assets/sprites/<portrait_id>.png`, then a monogram.
  - `side: String` — `"left"` (default) or `"right"`.
  - `text: String` — body copy for dialogue/narration.
  - `title: String`, `subtitle: String` — optional title-card copy.
  - `background: String` — optional backdrop key override (`backdrop_<background>.png`).
  - `sfx: String` — optional SfxBank id played on beat reveal.
- `objective: Dictionary` — typed by `MapDef.objective` (always normalized; default `type = "rout"`):
  - `type`: `"rout"` (defeat all hostile factions; legacy default; zero living hostiles also completes), `"defeat_boss"`, `"survive_turns"`, `"seize"`.
  - `boss_id: String` — required for `defeat_boss` (matches a spawn's `unit_id`).
  - `turns: int` — required `>= 1` for `survive_turns` (victory once turn number exceeds `turns`).
  - `tile_x: int`, `tile_y: int` — required in-bounds coordinates for `seize` (victory when a living player- or ally-faction unit stands on the tile).
  - `label: String` — optional HUD display label; empty lets the HUD auto-generate from type/progress.
- `reinforcements: Array[Dictionary]` — one-shot turn-scheduled unit spawns:
  - `turn: int` (required `>= 1`), `phase: String` (optional faction name filter; empty = any phase on that turn), `faction: String` (required), `spawns: Array[Dictionary]` (same schema as top-level `spawns`, each with unique `unit_id`).
  - Reinforcements trigger at most once per entry, at the start of a matching faction phase when `turn_number >= entry.turn`; spawning emits a `reinforcements_arrived` battle event. Entries whose spawns all fail (invalid/duplicate/blocked) are not consumed and retry on later matching phases.

## 9. Persistent Progress (`user://progress.json` via `ProgressManager`)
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
      "last_rank": "A",
      "by_difficulty": {
        "story": { "cleared": false, "clears": 0, "best_turns": 0, "best_rank": "" },
        "normal": { "cleared": true, "clears": 2, "best_turns": 7, "best_rank": "A" },
        "trial": { "cleared": false, "clears": 0, "best_turns": 0, "best_rank": "" }
      },
      "badges": ["no_casualties", "no_rollback"]
    }
  }
}
```
Corrupt/missing files load as empty progress without crashing. `record_result(map_id, victory, turns, rank, difficulty, badges = [])` updates only on victory (increments `clears`/`victories`, lowers `best_turns`, improves `best_rank` by `S > A > B > C`, updates the matching difficulty tier in `by_difficulty`, and merges/sorts unique `badges`) and preserves records for other maps; defeat only records `last_played_turns`/`last_rank`. `compute_rank(turns, friendly_deaths)` returns one of `"S"`, `"A"`, `"B"`, `"C"`: `S` when 0 deaths and turns <= 7; `A` when 0 deaths or turns <= 10; `B` when deaths <= 1 or turns <= 15; otherwise `C`.
- **`by_difficulty`**: object keyed by `"story"`, `"normal"`, `"trial"`; each entry has `{ cleared: bool, clears: int, best_turns: int, best_rank: String }` and is updated independently per difficulty (`ProgressManager.get_difficulty_record(map_id, difficulty)` reads one; legacy records without it synthesize an entry from `best_difficulty`).
- **`badges`**: sorted unique array of challenge badge IDs earned across victories, computed by `ProgressManager.compute_challenge_badges(victory, turns, friendly_deaths, used_rollback, difficulty)`: `no_rollback` (never rolled back), `no_casualties` (0 friendly deaths), `speed_clear` (turns <= 7), `trial_clear` (difficulty `trial`); defeat yields `[]`. Read via `ProgressManager.get_map_badges(map_id)`.
- **`seen_cutscenes`**: optional top-level sorted unique `Array[String]` of seen cutscene keys (e.g. `"demo_skirmish:intro"`, `"demo_skirmish:outro_victory"`), managed via `mark_cutscene_seen()` / `has_seen_cutscene()` / `list_seen_cutscenes()` and consulted when `GameSettings.skip_seen_cutscenes` is `true`.

## 10. Campaign Persistence (`user://campaign.json` via `CampaignManager`)
```json
{
  "schema_version": 1,
  "enabled": false,
  "defeat_mode": "casual",
  "gold": 1200,
  "convoy": [
    { "item_id": "iron_sword", "uses": 30 }
  ],
  "roster": {
    "rowan": {
      "level": 3,
      "xp": 40,
      "active_class_id": "vanguard",
      "job_xp": { "vanguard": 55 },
      "mastered_classes": [],
      "level_bonus_stats": { "hp": 2, "str": 1 },
      "equipment": { "weapon": { "item_id": "iron_sword", "uses": 24 } },
      "bag": [],
      "fallen": false
    }
  },
  "completed_maps": ["demo_skirmish"]
}
```
- `schema_version: int` — must be `1` (invalid/missing version resets to defaults and `load_from_disk()` returns `false`).
- `enabled: bool` (default `false`) — campaign mode toggle.
- `defeat_mode: String` — `"casual"` (default) or `"permadeath"`; unknown values fall back to `"casual"`. In `casual`, fallen units are carried over (`fallen: false`); in `permadeath`, `record_unit_snapshot()` persists `fallen = not alive` and `BattleState.apply_campaign_roster(..., true)` removes them from later battles.
- `gold: int` (default `1200`, clamped `>= 0`) — Armory currency; increased by `record_map_clear(map_id, victory, reward_gold = 400)` (full reward on victory + adds to `completed_maps`, 25% on defeat), spent via `buy_item()`, increased via `sell_convoy_item()` (50% refund).
- `convoy: Array[{ item_id: String, uses: int }]` — shared item storage; `uses: -1` is infinite/unspecified, entries with empty `item_id` are ignored on load, `uses < -1` normalizes to `-1`.
- `roster: Dictionary` (`character_id -> entry`) — carried-over unit progression snapshots with fields `level`, `xp`, `active_class_id`, `job_xp`, `mastered_classes`, `level_bonus_stats`, `equipment`, `bag`, `fallen`.
- `bonds: Dictionary` (`"char_a|char_b" -> int`, optional, default `{}`) — canonical alphabetically sorted character pair keys mapped to support bond points (`0..100`; ranks `C >= 20`, `B >= 50`, `A >= 80`).
- `completed_maps: Array[String]` — unique cleared map IDs in completion order.
- `roster_revision: int` (optional, default `0`) — goes up on every change to a unit's saved state (recorded battle, withdraw, deposit, equip, missing content set aside or returned) and on a campaign reset. Buying, selling and opening the panel do not change it.
- `roster.<id>.missing_content` (optional, omitted when empty) — `{ active_class_id: String, equipment: { slot: item }, bag: [item] }`. Holds the class and items whose data pack is not installed. When the pack is back, equipment returns to its slot if that is free and the class can wield it, otherwise to the bag, or to the convoy when the bag is full. The class returns only if the unit is still on its starting class.
- Campaign, progress, settings, suspend and replay files are written to `<file>.tmp` and then renamed. A campaign or progress file that cannot be read is copied to `<file>.bak` before it is overwritten.

## 11. User Settings (`user://settings.json` via `GameSettings`)
```json
{
  "combat_animations_enabled": true,
  "animation_speed": 1.0,
  "sfx_muted": false,
  "difficulty_id": "normal",
  "cutscenes_enabled": true,
  "skip_seen_cutscenes": false,
  "music_enabled": true,
  "master_volume": 1.0,
  "music_volume": 1.0,
  "sfx_volume": 1.0,
  "fullscreen": false,
  "ui_skin_id": "royal_gilt"
}
```
- `ui_skin_id: String` (default `"royal_gilt"`): id of a UI skin (§12). An id no loaded pack has is kept, and the default skin is shown.
- `combat_animations_enabled: bool` (default `true`), `sfx_muted: bool` (default `false`), `cutscenes_enabled: bool` (default `true`), `skip_seen_cutscenes: bool` (default `false`), `music_enabled: bool` (default `true`), `fullscreen: bool` (default `false`).
- `animation_speed: float` (default `1.0`, clamped `0.5–3.0`).
- `difficulty_id: String` (default `"normal"`; accepts `"story"`, `"normal"`, `"trial"`, unknown values fall back to `"normal"`).
- `master_volume`, `music_volume`, `sfx_volume: float` (default `1.0`, linear range `0.0–1.0`, non-numeric/NaN fall back to `1.0`). `PauseControlsMenu` cycles these through `1.0, 0.8, 0.6, 0.4, 0.2, 0.0`; runtime audio converts linear volume via `GameSettings.volume_to_db(linear)` (`<= 0.001` maps to `-80.0` dB).
- Corrupt/missing files are ignored and defaults remain in effect; `load_from_disk()` returns `false` without throwing.

## 12. UI Skins (`<pack>/ui_skins/<id>.json`)
One file per UI theme. A mod adds a skin with a new `id`, or changes a shipped one: `palette`, `fonts`, `styles`, `textures` and `layout` are merged entry by entry. Pictures and fonts given as a plain file name are looked up in `<pack>/ui_skins/<id>/`, then in `res://assets/ui/skins/<id>/`; full `res://` or `user://` paths also work. `DataRegistry.load_all()` reports missing entries and files; the game then shows a plain box, colour or font instead.
```json
{
  "id": "royal_gilt", "name": "Royal Gilt", "order": 1,
  "description": "Navy enamel in polished gold.",
  "texture_scale": 2, "filter": "linear",
  "palette": { "panel": "#1a2340", "text": "#f2e8d0" },
  "fonts": { "regular": { "path": "res://assets/fonts/X.ttf", "wght": 500, "baseline": 0.0, "scale": 1.0 } },
  "styles": {
    "card": { "texture": "card.png", "margins": [30, 30, 30, 30], "expand": [0, 0, 0, 0], "edges": "tile_fit",
      "fill": { "texture": "tile.png" }, "fill_inset": [4, 4, 4, 4], "content": [12, 8, 12, 8] },
    "row": { "color": "#00000000" }
  },
  "textures": { "logo": "logo.png" },
  "layout": { "title": "flank", "action_menu": "popup", "margin": 16 }
}
```
- Numbers are units of the 1280x720 base; pictures are drawn at `texture_scale` times that size. `filter` is `linear` or `nearest` (pixel art, placed on even units). Lists of four are left, top, right, bottom.
- `palette`: hex colours (`#RRGGBB` or `#RRGGBBAA`), never the name of another entry. Required: `ink`, `scrim`, `panel`, `raised`, `edge`, `text`, `text_dim`, `text_faint`, `text_heading`, `on_focus`, `on_button`, `accent`, `blue`, `red`, `green`, `blue_field`, `red_field`, `green_field`, `on_field`, `health_high`, `health_mid`, `health_low`, `xp`. Optional: `text_shadow`. Text needs a contrast of 4.5:1, `text_faint` 3:1.
- `fonts`: `display`, `heading`, `regular`, `medium`, `bold`. Only `path` is required; pixel fonts set `pixel: true` and `size_step`.
- `styles`: a box is flat (`color`, optional `border` and `border_width`; both may name a palette entry) or a nine-slice `texture` with `margins`. `edges` is `stretch`, `tile` or `tile_fit`; `fill` is a texture, a `color` or a `top`/`bottom` gradient under the frame; `expand` is the part of the picture outside the box (baked shadow); `content` is the padding, required for bordered boxes that hold text. The required boxes are `REQUIRED_STYLES` in `src/data/ui_skin_rules.gd`; `objective` is optional and falls back to `slim`.
- `textures`, all optional: `logo`, `emblem`, `rule`, `title_ornament`, `cursor`, `icon_attack`, `icon_items`, `icon_swap`, `icon_wait`, `icon_player`, `icon_enemy`, `arrow_left`, `arrow_right`, `arrow_down`, `backdrop`. `rule` and `title_ornament` may be a box instead of a file name.
- `layout`: `title` (`flank`, `strip`, `column`, `console`), `logo` (`center`, `left`, `in_menu`), `briefing` (`right`, `bottom_right`, `top_right`, `bottom`, `console`), `action_menu` (`popup`, `dock_left`, `bar`), `menu_align` (`left`, `center`), `screen_border` (a box around the whole screen), `margin`.
