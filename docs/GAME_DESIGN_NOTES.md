# Game Design Notes — Challenge, Pacing & Replayability

Design notes for the `tactical_trials` mod pack (`mods/tactical_trials/`,
load order 40, depends only on `base`) and the surrounding game systems. Since
the first draft, several previously proposed systems have been implemented
(difficulty presets, progress/ranks, mission briefing telegraphing, fog of
war, AI upgrades, music, HUD polish); see §5. Everything in §7 remains a
proposal and is not implemented.

## 1. Status & Content Overview

- **Loaded content (current workspace):** 8 packs (`base` + 7 mods:
  `desert_frontier`, `fantasy_bestiary`, `frostspire_campaign`,
  `border_citadel`, `grand_armory`, `tactical_trials`, `nightwatch_campaign`),
  14 maps (6 `defeat_boss`, 4 `rout`, 2 `seize`, 2 `survive_turns`),
  34 characters, 18 classes, 65 items, 32 skills, and 15 terrains combined.
  Base data alone has 6 classes, 7 characters, 12 items, 7 skills, 12 terrains.
- **Implemented systems new since draft:** selectable difficulty presets
  (Story / Normal / Trial enemy stat multipliers), `ProgressManager` clear
  records with S/A/B/C ranks, mission briefing telegraphing (objective,
  forces, threat total, commander, reinforcement waves, cutscene count, clear
  status, fog note), fog of war (core visibility/explored/rollback + board,
  minimap and HUD presentation), the `nightwatch_campaign` fog maps and
  classes/items/skills/characters, path-aware and objective-aware AI,
  procedural `MusicLayer` soundtrack with settings toggles, and HUD
  reinforcement/objective polish.
- **`tactical_trials` scope:** still data-only (`script_hooks` empty), depends
  only on `base`, adds 3 trial characters, 2 items, and 4 non-fog maps. Its
  reference auto-playtest rates below were measured on Normal difficulty.

## 2. Gameplay Loop, Strengths & Remaining Risks

- **Loop:** pick a map from the title screen (mission briefing shows objective,
  forces, threat, commander, waves, briefing length, clear status and fog
  warning) -> pick a difficulty in the pause/settings menu -> play a phase-based
  (Player / Enemy / Ally) battle -> move, attack, trade, swap weapons, use
  consumables, or break terrain -> finish via `rout`, `defeat_boss`,
  `survive_turns`, or `seize`. Actions are serializable `BattleCommand`s with
  seeded RNG, rollback snapshots, and result recording on victory/defeat.
- **Readable tactical core:** weapon triangle (+15 hit / +1 might), 2x armored
  effectiveness, doubling at +4 attack speed, terrain `def`/`res`/`avoid`,
  healing forts (15% max HP at phase start), durability and break auto-equip,
  encumbrance (weight vs. CON reduces AS; overload reduces MOV), destructible
  terrain (forest -> burning forest, bridge/barricade/cracked wall ->
  water/rubble/scorched earth).
- **Player-facing clarity tools:** danger-zone overlay, full rollback/undo,
  combat forecast, class/unit XP and in-battle level-ups, equipment vs. bag slot
  rules, mission briefing, reinforcement banner, result rank/details, and
  optional fog-of-war scouting.
- **Difficulty remains mostly enemy-stat driven.** Story/Normal/Trial scale
  enemy stats (0.85x / 1.0x / 1.15x) but do not change AI behavior, enemy
  composition, reinforcement timing, turn limits, or rewards. Per-map
  modifiers are still absent.
- **AI is stronger but still narrow.** It paths around walls/rivers and
  handles guard release, seize routing, low-HP healing, swapping to a bag
  weapon, and breaking walls, but never trades or changes class; guards still prefer
  holding their post even when out-ranged by 2-range attackers (unless they are
  the last living unit of their faction).
- **Fog of war is a simple uniform radius.** Sight is a 5-tile Manhattan
  radius around living player/ally units with no terrain/height/class
  modifiers, and enemy AI is not fog-limited (only player-side targeting and
  presentation are filtered by fog).
- **Progression persistence exists but is thin.** Clears/best turns/best rank
  are stored per map in one record slot shared across difficulties; there are
  no unlocks, rewards, per-difficulty ladders, or squad carry-over yet.
- **Objective mix is broader:** 14 maps include 6 boss kills, 4 routs,
  2 seizes, and 2 survive maps; rout still dominates base/mod skirmishes, and
  only `nightwatch_campaign` (`dusk_marsh`, `shadow_citadel`) uses fog.

## 3. Available Data-Driven Difficulty Levers

| Lever | Where | How it shapes challenge |
| :--- | :--- | :--- |
| Difficulty presets | `ruleset.difficulty_presets` + `GameSettings.difficulty_id` | `story` 0.85, `normal` 1.0, `trial` 1.15 `enemy_stat_mult` on hostile-to-player units (`hp/str/mag/dex/spd/lck/def/res`, not `mov`/`con`), including reinforcements. |
| Enemy composition | `spawns` + `characters.json` | Mix armored knights, axe reavers, cavalry, archers, mages; tailor `stat_mods`, personal skills, starting equipment. |
| AI profile | `ai_profile` on character/spawn | `guard` anchors chokes/forts (releases when last of faction); `ranged` values safe 2-range shots; `aggressive` closes via path-distance field. |
| Reinforcement timing | `reinforcements[]` (`turn`, `phase`, `faction`, `spawns`) | Tempo clocks, rear/flank pressure; one-shot entries are rollback-safe; all are now listed in the briefing by turn/phase. |
| Terrain layout | `tiles[]` + terrains | Chokepoints (`cracked_wall`/`barricade`), healing forts, defense/avoid forests, hazard `burning_forest` (-15% max HP at phase start), destructible bridges/walls. |
| Fog of war | `fog_of_war: true` on map + `ruleset.fog_sight_default` | Hides hostiles beyond Manhattan sight radius; explored tiles persist; hides enemy UI/minimap info and filters player attack targeting. |
| Objectives | `objective.type` | `defeat_boss`, `survive_turns`, `seize`, `rout`; `seize` accepts player or allied unit on tile. |
| Map size & spawn distance | `width`, `height`, coordinates | Tight maps force immediate contact; larger maps enable flanking and reinforcement races. |
| Items/loadouts | `items.json` + `characters.json` | Armor-effective weapons, magic, tonics, and mod gear give explicit answers to enemy defenses. |
| Ruleset (global) | `ruleset.json` | `defeat_mode`, slot rules, doubling threshold, bag/weight rules, presets; shared across packs. |

`tactical_trials` deliberately uses only base classes/items/terrains/backdrops
and no fog maps, leaving fog showcases to `nightwatch_campaign`.

## 4. The Tactical Trials Pack

Each trial targets a distinct difficulty/enjoyment hook with telegraphed
briefings, cutscenes, a reinforcement clock, and no fog of war.

| Map | Size | Objective | Players / Initial enemies / Reinforcements | Backdrop |
| :--- | :--- | :--- | :--- | :--- |
| `trial_blitz` | 14x12 | `defeat_boss` (Commander Thorne) | 3 / 4 / turn-2 enemy flank (1) | `border_crossing` |
| `trial_last_stand` | 16x12 | `survive_turns` (4 turns) | 3 / 2 / waves on enemy turns 1, 2, 3 (1+1+3) | `highland_fortress` |
| `trial_vanguard_seize` | 18x14 | `seize` tile (14,6) | 4 / 5 / turns 2 & 4 (2+2) | `ember_vale` |
| `trial_iron_gauntlet` | 20x16 | `rout` | 5 / 7 / turns 2 & 3 (2+1) | `border_citadel` |

### 4.1 `trial_blitz` — Focus-Fire & Weapon Triangle

- **Intent:** short decapitation strike (~3-7 turns); road lane (y=6) reaches
  the boss line on turn 1 and strikes on turn 2.
- **Key decision:** Thorne (`trial_commander`: armored knight,
  `vanguard_stance`, `guard` AI, 32 HP, high DEF) takes little from plain
  swords, Ishiro's included. Sentinel Kael's `armorslayer` + Maren's
  fire are the reliable answer; Ishiro is strongest when the escorts
  come to him; sword vs. axe triangle rewards screening with him or Kael. Over-commit and the turn-2 flank
  cavalier hits the backline.
- **Tuning:** flank trimmed to one `cavalier_1` (`blitz_flank_1`) after playtest
  showed 2 flank units + 3 escorts caused 75% losses. Briefing calls out both
  the armor answer and the turn-2 flank. Reference Normal auto-playtest
  (8 seeds): 4/8 wins (50%).

### 4.2 `trial_last_stand` — Chokepoint Defense & Fort Rotation

- **Intent:** hold the redoubt for 4 turns (victory when turn > 4). Cracked
  wall at x=5 has a 2-tile gate at (5,5)/(5,6); forts at (4,5), (4,6), (3,4),
  (3,6) grant +2 DEF/+1 RES/+20 avoid and 15% max-HP heal.
- **Key decisions:** Kael anchors the gate fort with `trial_ward_charm` +
  `armorslayer`; Lyra uses high SPD/avoid to double axes/cavalry; Maren covers
  the second gate tile and fires over walls. Rotating wounded units onto the
  spare fort often beats greedy attacks.
- **Waves:** initial archer + Dolgrim, who comes up behind the raiders and shoots
  the cracked wall open; turn-1 `cavalier_1`; turn-2 mage
  "Highland Hexer" (bypasses physical DEF); turn-3 escalation of
  `trial_reaver`, a marksman on the cliff and a raider. All defense-fantasy classes
  (axe/lance/bow/magic) appear. Earlier initial-3 + 1+2+2 waves gave only 1/8
  auto wins; trimming early waves keeps the 4-turn hold tense but winnable.
- **Failure modes:** blocking only one gate tile, ignoring the mage, failing to
  rotate forts, or losing both front holders before turn 4.
- **Tuning:** Normal auto-playtest 3/8 wins (37.5%), losses clustered in the
  final enemy phase. Survive-4 objective, three wave entries, unique IDs, and
  cutscenes preserved.

### 4.3 `trial_vanguard_seize` — Route Choice, Destructible Terrain & Race

- **Intent:** seize fort tile (14,6) within a few turns (static terrain route
  ~4 movement turns; test budget 8) under rear and keep reinforcement pressure.
- **Layout:** river at x=8 with two single-tile bridges:
  - **North bridge (8,3):** exit crosses a 3x3 `burning_forest` band
    (x=10..12, y=2..4): cost 2/tile for infantry, -15% max HP at phase start;
    `Keep Axeman` waits near the exit.
  - **South bridge (8,9):** road approach blocked by a 3-tile barricade
    palisade at (10,8..10). Maren's `fire_tome` from range 2 ignites a
    barricade instantly into scorched earth; axes/siege weapons can break them
    over turns; detours exist but cost tempo.
- **Keep gate:** seize tile is an unoccupied passable fort; `Warden-Captain
  Thorne` guards adjacent (13,6) with `Keep Marksman` covering approaches.
  Cracked walls at (14,4)/(15,4) and (14,8)/(15,8) can be smashed (Steel Sword
  16 dmg vs. 15 HP; armorslayer siege bonus) or players can slip past via
  (14,5)/(14,7).
- **Reinforcements:** turn 2 west-edge riders/raider behind the squad
  (`(0,1)`, `(0,13)`); turn 4 keep executioner + archer.
- **Failure modes:** dithering at the river until waves pile up, exposing
  Maren/Silvan in burning forest, or grinding the boss instead of using tempo.
- **Assumption:** Pathfinder connectivity is measured on initial terrain
  (barricades/cracked walls are obstacles), so destruction is a speed play.
  Normal auto-playtest: 6/8 wins (75%); left unchanged.

### 4.4 `trial_iron_gauntlet` — High-Difficulty Attrition Check

- **Intent:** 5 players (Rowan, Sentinel Kael, Lyra, Maren, Aldric as
  player-faction `cavalier_1`) vs. 7 veteran enemies + 3 reinforcements
  (10 total); expected 5-8 turns.
- **Layout:** road gauntlet at y=8, barricade pinch points (7,7)/(7,9), forts,
  rubble/forest cover, cracked-wall ruins, and three `burning_forest` hazards.
- **Enemy squad:** `trial_commander` champion, `trial_reaver` with `resolve`,
  two cavalry lancers, two flank archers, and mage "Pit Hexer" (base `maren`
  statline spawned as enemy) for mixed damage.
- **Reinforcements:** turn 2 riders/reaver at `(18,1)`/`(18,14)`; turn 3 archer
  at `(19,4)`. The turn-3 brigand was removed after playtest showed 2/8 wins.
- **Key decisions:** use barricades/forts to blunt cavalry, shield Maren/Lyra,
  kill mage/archers before the armored champion, and spend `vulnerary` /
  `trial_field_tonic` instead of hoarding.
- **Failure modes:** trickling into overlapping archer/mage range, ignoring
  flank waves, or letting the champion tie up the squad while the hexer fires.
- **Tuning:** Normal auto-playtest 3/8 wins (37.5%) after trimming one wave
  unit; the intact veteran squad + turn-2 wave keeps its hard identity.

### 4.5 Pack Content Summary

- **Characters (3):** `trial_sentinel` ("Sentinel Kael", vanguard:
  HP+4/STR+1/DEF+1, `duelist_focus`, `armorslayer` + `trial_ward_charm`, bag
  `steel_sword` + `trial_field_tonic`); `trial_reaver` ("Pit Reaver", brigand:
  HP+4/STR+2/SPD+1, `resolve`, `iron_axe` + `hand_axe`); `trial_commander`
  ("Commander Thorne", knight: HP+4/STR+1/RES+2, `vanguard_stance`,
  `iron_lance` + `iron_ring`, bag `javelin`, `guard` AI).
- **Items (2):** `trial_ward_charm` (accessory DEF+1/RES+2, weight 1),
  `trial_field_tonic` (consumable heals 18 HP, 2 uses).
- **Skills:** none added; reuses base `duelist_focus`, `resolve`,
  `vanguard_stance`, and class skills.

## 5. Implemented Since First Draft

- **Selectable difficulty presets (Story / Normal / Trial):**
  - `ruleset.json` defines `difficulty_presets` with `enemy_stat_mult`
    0.85 / 1.0 / 1.15 and `fog_sight_default: 5`.
  - `BattleState.difficulty_id` (default `"normal"`, unknown falls back to
    normal) is set by `main.gd` from `GameSettings.difficulty_id` before
    `setup()`; `setup()` applies the multiplier to hostile-to-player units
    (initial and reinforcements) via `UnitInstance.difficulty_stat_mult`,
    scaling `hp/str/mag/dex/spd/lck/def/res` (not `mov`/`con`), refilling
    enemy HP to scaled max, and persisting mult + `difficulty_id` in snapshots.
  - `GameSettings` persists `difficulty_id`, `cutscenes_enabled`,
    `music_enabled` (plus animations/speed/sfx mute) to `user://settings.json`.
  - `PauseControlsMenu` cycles Story/Normal/Trial and toggles Cutscenes,
    Music, animation speed (0.5x/1x/1.5x/2x); `main.gd` saves settings and
    shows a toast that difficulty applies to new battles. Mid-battle result
    records and detail use the active battle's `BattleState.difficulty_id`.
- **Progress, ranks & title status:**
  - `ProgressManager` (`user://progress.json`, schema §9) stores per-map
    `cleared`, `clears`, `victories`, `best_turns`, `best_rank`,
    `best_difficulty`, `last_played_turns`, `last_rank`; `record_result()`
    updates bests only on victory, `compute_rank(turns, friendly_deaths)`
    returns S (0 deaths and <=7 turns), A (0 deaths or <=10 turns),
    B (<=1 death or <=15 turns), else C. Corrupt/missing files reset safely.
  - On battle end `main.gd` records once per battle, shows `BattleHud`
    result rank badge + detail ("Turns, Survivors, Difficulty") and plays
    victory/defeat music; `TitleScreen` briefing displays "Not yet cleared" or
    "Cleared ✓ — Best Rank / Best turns / N clears".
- **Mission briefing telegraphing:** `TitleScreen` briefing reads the selected
  `MapDef` and shows objective type tag + label (with survive-turn count),
  player/ally/enemy counts, "Enemy threat: N total (initial + reinforcements)",
  commander name for `defeat_boss` maps, reinforcement waves by turn/phase
  (with truncation for many waves), briefing cutscene beat count, fog warning
  ("FOG OF WAR — hidden enemies until scouted"), and progress status.
- **Fog of war (core + presentation) and `nightwatch_campaign`:**
  - `MapDef.fog_of_war` (default false) enables fog. `BattleState` exposes
    `is_fog_enabled`, `get_visible_tiles`, `is_tile_visible`,
    `get_explored_tiles`, `is_unit_visible_to_player`: Manhattan sight radius
    `ruleset.fog_sight_default` around living player-allied units; explored
    tiles are persisted in snapshots/rollback (`explored_tiles`); player/ally
    units are always visible; hostile units are visible only on visible tiles;
    hidden hostiles are filtered from `get_attackable_enemy_ids` and rejected
    in attack validation ("Target is hidden by fog of war.").
  - `BoardView.set_fog_visibility` dims unrevealed tiles, more darkly reveals
    explored-but-not-currently-visible tiles, and hides unseen hostile
    `UnitView`s; `BattleHud.update_minimap` hides/dims hidden minimap info;
    `BattleHud.update_objective` shows a "FOG OF WAR" tag while fog is active.
  - `nightwatch_campaign` (load_order 50, depends only on `base`) adds two fog
    `defeat_boss` maps and new content:
    - `dusk_marsh` (18x14): 5 players (Seren, Draven, Rowan, Maren, Corvin) vs.
      8 initial enemies + 8 reinforcements on enemy turns 2 and 3 (16 total);
      boss `marsh_boss` ("Dusk Warden Vael", `knight_boss` class).
    - `shadow_citadel` (20x16): 5 players vs. 7 initial + 3 reinforcements on
      turns 2 and 3 (10 total); boss `citadel_veil_queen` ("Veil Queen").
    - New classes: `night_ranger` (bow/sword, MOV 6, SPD 11),
      `lantern_warden` (lance/tome), `veil_queen` (tome/sword). New characters:
      `seren`, `draven`, `veil_queen`, `neris`. New skills: `night_stalker`,
      `lantern_ward`, `veil_curse`, `shadow_step`, `wisplight`. New items:
      `moonlit_bow`, `lantern_spear`, `dusk_tome`, `starlight_tome`,
      `witch_lantern`, `shadow_cloak`, `moon_herb`. Both maps have full cutscene trios and backdrops.
- **AI upgrades (`src/core/ai_controller.gd`):**
  - Path-aware routing: Dijkstra distance fields over terrain movement costs
    and hostility blockers toward tiles in weapon range (or adjacent to
    melee-only targets), avoiding the old Manhattan-bank/wall stalling.
  - `guard` units hold posts while another same-faction unit lives; the last
    living unit of a faction is released to aggressive behavior.
  - Player-allied units on `seize` maps route toward `BattleState`'s
    `get_objective_target_tile()` and step directly onto a reachable seize
    tile for immediate victory.
  - Low-HP self-heal: units at <=40% max HP with a healing consumable in bag
    use it when they have no available attack plan (guard branch also heals
    when idle); attack scoring, ranged safety preference, lethal bonus, and
    hazard-avoidance heuristics remain.
  - **Still absent:** weapon swapping/effective selection, trade, terrain
    attacks, class change, support/healer logic, and fog-limited enemy vision.
- **Audio, cutscene skip & HUD polish:**
  - `MusicLayer` provides five procedural in-memory looping tracks (`title`,
    `battle`, `boss`, `victory`, `defeat`); `main.gd` selects `boss` for
    `defeat_boss` maps and `battle` otherwise, plays victory/defeat stings,
    and gates playback on `GameSettings.music_enabled`. Pause menu has Music
    ON/OFF and Cutscenes ON/OFF toggles persisted to settings; disabling
    cutscenes skips intro/outro cutscenes globally (headless never plays them).
  - `BattleHud.show_reinforcements_banner` flashes "REINFORCEMENTS — FACTION
    (count)" with the `reinforcements` SFX when `reinforcements_arrived` fires;
    objective panel shows fog tag and result panel shows rank badge/detail.

## 6. Difficulty & Fun Assessment / Tuning Observations

- **Difficulty presets change balance unevenly by design.** They are pure
  enemy stat multipliers: Story (-15% enemy stats) makes early maps forgiving
  and softens Trial maps, while Trial (+15% enemy HP/offense/defense) can make
  3-unit maps (`trial_blitz`, `trial_last_stand`) and fog maps noticeably
  harsher without changing AI or wave timing. There is no per-difficulty
  reward or rank weighting yet, so high-skill play has little extrinsic reason
  to pick Trial.
- **Trial reference rates (Normal, `tools/playtest/playtest_sim.gd`, 8 seeds,
  max 25 turns, auto policy):** `trial_blitz` 4/8 (50%), `trial_last_stand`
  6/8 (75%), `trial_iron_gauntlet` 2/8 (25%), `trial_vanguard_seize` 2/8
  (25%). These come from the final 14-map `tools/playtest/latest_results.json`
  snapshot (8 packs / 14 maps, 112 runs, generated 2026-12-15T00:57:20Z) and
  may shift on Story/Trial.
- **Nightwatch fog-map rates (Normal, same final harness, 8 seeds):**
  `dusk_marsh` 6/8 (75%, avg 10.0 turns, 0 errors) and `shadow_citadel` 3/8
  (37.5%, avg 10.4 turns, 0 errors). Caveats: the simulator is
  AI-vs-AI, exercises core fog visibility/attack filtering, and does not
  evaluate board/minimap dimming or human scouting fun.
- **Fog risks:** uniform Manhattan radius 5 ignores terrain/height/class and
  line of sight; enemy AI is not blinded by fog while player targeting is, so
  fog is an asymmetric player handicap. `dusk_marsh` also fields 15 enemies
  across two turn-2/3 waves, making it the harder fog endurance test.
- **Rank thresholds interact oddly with map length/content.** S requires
  0 deaths AND <=7 turns; A triggers on 0 deaths OR <=10 turns; B on <=1 death
  OR <=15 turns; else C. Thus a long no-death clear (e.g., `trial_vanguard_seize`
  at 12 turns) gets A, while one death on a fast map (<=10 turns) also gets A.
  Short survive maps can yield S easily if no one falls; one death + >15 turns
  drops straight to C. Consider difficulty- or objective-aware thresholds.
- **Progress records share one slot across difficulties.** `best_rank`/
  `best_turns` are global bests (even a Story clear can set S), and
  `best_difficulty` is overwritten by the most recent victory rather than tied
  to the best run. There are no unlocks or per-difficulty records yet;
  `TitleScreen` only displays status.
- **Difficulty settings apply at battle setup.** Changing difficulty mid-battle
  only affects future battles; the result record/detail uses the active
  battle's `difficulty_id`, which is consistent but worth surfacing in UI.
- **AI checkpoint verified in code/tests:** path-aware movement, guard release,
  allied seize routing, and no-attack low-HP healing work; AI still does not
  swap weapons, trade, break terrain, or use support classes. Guard units can
  still be kited by range-2 attackers while allies remain alive.
- **Cutscene toggle is global off, not per-scene "seen" skip;** briefing still
  shows beat count, so repeat attempts are fast when disabled.

## 7. Remaining Recommendations (Proposals — NOT Implemented)

| Priority | Proposal | Effort | Expected Impact |
| :--- | :--- | :--- | :--- |
| P1 | **Per-map optional challenge modifiers with rewards/tags** (e.g., No Rollback, Clear by turn N, No Casualties, Low-level squad) as data flags evaluated at battle end, granting badges/unlocks. | Medium | High |
| P1 | **Meta progression beyond clear records:** per-difficulty records, difficulty-weighted ranks (e.g., Trial S > Normal S), unlock flags/cosmetics/codex, linked-campaign squad carry-over or late-trial preset loadouts. | Med-High | High |
| P1 | **AI depth:** weapon swapping for triangle/effective damage, guard units switching to ranged backup weapons, terrain-destruction behavior for siege axes/mages, trade/support/class-change behavior, and anti-kite rules. | Med-High | High |
| P2 | **Fog-of-war depth:** sight bonuses/items (torches, scouts), terrain/height/class-dependent vision and line-of-sight, fog-limited enemy AI or partial detection, and fog-aware reinforcement/ambush rules. | Medium | High |
| P2 | **Fog/reinforcement presentation polish:** compass/sector telegraphing and a wave timeline in HUD (beyond turn/phase in briefing), optional first-wave danger preview, and clearer "survive final enemy phase" countdown wording. | Low-Med | Medium-High |
| P2 | **Build/item synergy expansion:** more base-accessible effective tags (anti-cavalry lance, anti-flier bow), support consumables (rally/status), movement/terrain accessories, and more class options. | Medium | High |
| P3 | **Replay & sharing tools:** replay viewer/export, local turn-par leaderboards, seeded daily/gauntlet variants, and challenge ratings shown on the result screen. | Medium-High | Medium |
| P3 | **Cutscene/briefing QoL:** "skip seen cutscenes only" vs. global off, auto-advance briefing text speed setting, and persistent briefing-dismissed preference. | Low | Medium |
| P3 | **Non-stat difficulty levers:** per-preset reinforcement offsets or extra/fewer waves, AI aggression/coordination tiers, and turn-limit adjustments instead of only multipliers. | Medium | High |

## 8. Validation & Assumptions

- `tactical_trials` depends only on `base`, uses base terrains, base classes/skills plus its own blade master, bard and siege engineer, and existing portrait/backdrop keys, and uses unique `trial_*` IDs so it loads alongside all other packs with zero errors.
- `tests/test_tactical_trials_pack.gd` asserts zero registry errors, manifest fields, per-map schema/objective/reinforcement/cutscene contracts, spawn passability, setup counts/objective summaries, reinforcement scheduling, Pathfinder seize reachability within 8 turns, bounded AI smoke runs, and this document's existence.
- Loader gap still present: `DataRegistry.load_all()` validates top-level spawn passability but not reinforcement spawn-tile passability/occupancy at load time; the trial and Nightwatch pack tests cover those at the pack level.
- Playtest figures are AI-vs-AI (`playtest_sim.gd`, `auto` policy, Normal difficulty); human results vary, especially with fog scouting or survival play. `tools/playtest/latest_results.json` and `REPORT.md` both reflect the final wave-3 snapshot (8 packs, 14 maps, 112 runs: 63 wins / 49 losses / 0 timeouts / 0 failed commands).
- Unimplemented items in §7 are proposals only and are not claimed to exist in engine code.

## 9. Classes of the Second Cast

Each has one job on the board that no other class has:

- **Rogue** (Corvin, `dusk_marsh`): strikes and slips a tile back out of reach.
- **Blade master** (Ishiro, `trial_blitz`): wins on the counter, stronger when attacked than when attacking.
- **Dragoon** (Vargan, enemy, `frostspire_pass`): crosses water, walls and cliffs on foot and hits harder from height.
- **War monk** (Brother Oswin, `demo_skirmish`): heals the allies beside him by landing hits.
- **Bard** (Silvan, `trial_vanguard_seize`): strengthens his neighbours just by standing there; his action stays free.
- **Alchemist** (Fizzik, enemy, `highland_fortress`): every hit splashes the foes beside the target; punishes clumping.
- **Beast tamer** (Torgal, enemy, `desert_canyon`): each hit adds a bite that armor does not stop.
- **Siege engineer** (Dolgrim, enemy, `trial_last_stand`): breaks walls from 3-4 tiles away and digs in on the rubble.

No map holds more than one unit more than before, the recruit: on `dusk_marsh`, `ember_vale`,
`desert_canyon`, `highland_fortress`, `glacier_keep`, `border_citadel`, `armory_trials` and
`shadow_citadel` one joins, and one or two enemies who were there anyway got a stronger kind, a better
post or orders to attack, so that the map stays as hard as it was. On `demo_skirmish`, `trial_blitz` and
`trial_vanguard_seize` the recruit stands in for Talia or Lyra, who play on the other maps.
