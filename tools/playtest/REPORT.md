# Automated Playtest Report — FINAL WAVE-3 SNAPSHOT (Post-Nightwatch Integration)

> **FINAL WAVE-3 SNAPSHOT.** Generated from the current integrated codebase/data: 8 packs and 14 maps (including the new `nightwatch_campaign` fog-of-war maps `dusk_marsh` and `shadow_citadel`), path-aware AI routing with guard-release + allied seize routing, `fog_of_war` enforced by `BattleState`, difficulty presets in the ruleset (not applied by the simulator), and final tuning.
>
> All numbers below come directly from `tools/playtest/latest_results.json` (default 8-seed auto run, generated 2026-12-15T00:57:20Z) and `/tmp/playtest_ai_wave3.json` (pure-AI 4-seed pass, generated 2026-12-15T00:57:39Z).

- **Harness:** `tools/playtest/playtest_sim.gd` (Godot 4.8 headless `SceneTree` script)
- **Default run command:**
  ```zsh
  godot --headless --path . --script res://tools/playtest/playtest_sim.gd
  ```
- **Default configuration:** 8 seeds/map, max 25 turns/run, seed base `20260101`, policy `auto`
- **Coverage:** 8 loaded packs, **14 registered maps**, **112 runs**, 0 `SCRIPT ERROR` / Parse Error / warnings, 0 failed commands, ~30.97 s
- **Packs loaded:** `base`, `desert_frontier`, `fantasy_bestiary`, `frostspire_campaign`, `border_citadel`, `grand_armory`, `tactical_trials`, `nightwatch_campaign` (0 registry load errors)
- **Pure-AI sensitivity command:**
  ```zsh
  godot --headless --path . --script res://tools/playtest/playtest_sim.gd -- --policy ai --seeds 4 --max-turns 25 --out /tmp/playtest_ai_wave3.json
  ```
  Result: **35 wins / 21 losses / 0 timeouts over 56 runs** (0 failed commands, ~14.68 s)
- **Simulator updates (owned path only):** `playtest_sim.gd` received small contract-alignment updates for the new state: allied-faction seize verification/window logic (`BattleState` now lets player-allied units seize), expose `fog_of_war` per map in JSON, and `[fog_of_war]` tags in per-map progress output. Simulation logic/outcomes are otherwise unchanged from the prior harness.

## 1. Methodology & Simulator Summary

- Maps are discovered dynamically with `DataRegistry.load_all()` and `list_ids("maps")`; nothing is hardcoded. Optional CLI args: `--seeds N`, `--max-turns M`, `--map <id[,id]>`, `--out <path>`, `--policy auto|ai`, `--seed-base`, `--help`.
- Each run creates a fresh `BattleState.setup(registry, map_id, seed)`, drives all factions through `BattleState.execute(BattleCommand)` with synchronous event handling (no presenter, visual events ignored, no saves), and stops at `battle_over` or `turns > max_turns`.
- Both sides start from deterministic `AiController.decide_unit_actions(...)` plans. In the default `auto` policy, player-side units keep AI attack/heal plans and otherwise use the simulator's own Dijkstra path-aware navigation/seize routing, and player-faction units do not stay frozen by `guard` profile. Enemy phase (and all factions in `--policy ai`) uses production `AiController`, which now includes path-aware fields, guard-release when the last unit of a faction, and allied-faction seize routing via `state.get_objective_target_tile()`.
- Invalid/rejected commands are recorded, recovered via `wait`/`end_phase`, and flagged; iteration/command caps prevent infinite loops. Objective wins are independently verified, and `get_objective_summary()` strings are captured before/after every run.
- Difficulty presets (`story` 0.85×, `normal` 1.0×, `trial` 1.15× enemy stat multipliers in `data/base/ruleset.json`) are **not applied** by the simulator; all results represent the default normal baseline ruleset (plus `fog_of_war` map flags). Not exercised: presenters/visuals, locomotion, cutscenes, SFX/ambience, UI, saves, rollbacks, terrain attacks, trade/equip/class-change commands.

## 2. Final Results — 14 Maps (Default 8 seeds, `--policy auto`)

Rates are over 8 seeds. `Surv P/A/E` = average living units at end / total fielded (initial + planned reinforcements). `Reinf` = reinforcement events / spawned units across all 8 runs. `Err` = failed commands (all 0).

| Map id | Name | Objective | Dims | Fog | W / L / TO | Win% | Loss% | Timeout% | AvgT | MedT | Surv P/A/E | Reinf ev/units |
| :--- | :--- | :--- | :---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | :---: | :---: |
| `armory_trials` | Armory Trials | defeat_boss | 20x16 | no | 2 / 6 / 0 | 25.0% | 75.0% | 0.0% | 9.50 | 9.5 | 0.38/4 · – · 1.88/11 | 16 / 32 |
| `border_citadel` | Citadel of the Three Bridges | rout | 22x18 | no | 8 / 0 / 0 | 100.0% | 0.0% | 0.0% | 11.25 | 11.0 | 1.63/6 · 3.25/5 · 0.0/12 | 8 / 16 |
| `demo_skirmish` | Border Crossing | rout | 20x16 | no | 6 / 2 / 0 | 75.0% | 25.0% | 0.0% | 5.88 | 6.0 | 1.88/5 · – · 0.5/8 | 0 / 0 |
| `desert_canyon` | Sunscorched Canyon | rout | 20x16 | no | 6 / 2 / 0 | 75.0% | 25.0% | 0.0% | 12.50 | 11.5 | 1.0/5 · – · 1.25/10 | 8 / 16 |
| `dusk_marsh` | Dusk Marsh | defeat_boss | 18x14 | **yes** | 6 / 2 / 0 | 75.0% | 25.0% | 0.0% | 10.00 | 11.0 | 1.13/4 · – · 2.13/16 | 16 / 64 |
| `ember_vale` | Ember Vale Bastion | defeat_boss | 24x18 | no | 2 / 6 / 0 | 25.0% | 75.0% | 0.0% | 5.75 | 5.0 | 0.63/6 · – · 4.25/12 | 8 / 16 |
| `frostspire_pass` | Frostspire Pass | defeat_boss | 22x18 | no | 3 / 5 / 0 | 37.5% | 62.5% | 0.0% | 4.75 | 4.5 | 0.5/4 · – · 6.88/11 | 16 / 32 |
| `glacier_keep` | Glacier Keep | seize | 24x18 | no | 8 / 0 / 0 | 100.0% | 0.0% | 0.0% | 7.25 | 6.5 | 2.5/4 · – · 2.13/9 | 8 / 16 |
| `highland_fortress` | Highland Fortress | survive_turns (6) | 22x18 | no | 5 / 3 / 0 | 62.5% | 37.5% | 0.0% | 6.25 | 7.0 | 1.0/6 · – · 1.38/9 | 0 / 0 |
| `shadow_citadel` | Shadow Citadel | defeat_boss | 20x16 | **yes** | 3 / 5 / 0 | 37.5% | 62.5% | 0.0% | 10.38 | 9.0 | 0.75/4 · – · 1.0/10 | 16 / 24 |
| `trial_blitz` | Trial I - Blitz at the Crossing | defeat_boss | 14x12 | no | 4 / 4 / 0 | 50.0% | 50.0% | 0.0% | 4.63 | 5.0 | 1.13/3 · – · 1.25/5 | 8 / 8 |
| `trial_iron_gauntlet` | Trial IV - Iron Gauntlet | rout | 20x16 | no | 2 / 6 / 0 | 25.0% | 75.0% | 0.0% | 5.00 | 4.0 | 0.5/5 · – · 4.25/10 | 16 / 24 |
| `trial_last_stand` | Trial II - The Last Stand | survive_turns (4) | 16x12 | no | 6 / 2 / 0 | 75.0% | 25.0% | 0.0% | 4.75 | 5.0 | 2.0/3 · – · 0.75/7 | 18 / 22 |
| `trial_vanguard_seize` | Trial III - Vanguard Seize | seize | 18x14 | no | 2 / 6 / 0 | 25.0% | 75.0% | 0.0% | 8.88 | 9.0 | 0.5/4 · – · 1.13/9 | 16 / 32 |

**Totals:** 112 runs = **63 wins (56.3%) / 49 losses (43.8%) / 0 timeouts (0.0%)**; 0 failed commands. **All 14 maps are winnable and every run ended by battle result (no timeouts/stalemates).**

### Objective summaries (observed via `get_objective_summary()`)

- `rout` maps: `Enemies remaining: N → 0`, `completed=true` on wins; losses end with enemies remaining and `completed=false`.
- `defeat_boss` maps (including nightwatch): `progress="Defeat Captain Vael"` / `"Defeat Ice King"` / `"Defeat Commander Thorne"` / `"Defeat Dusk Warden Vael"` / `"Defeat Veil Queen"` with `completed=false` until boss death, then `progress="Boss defeated"`, `completed=true`.
- `survive_turns` maps: final-turn while incomplete shows `Survive the final turn! (6/6)` / `(4/4)` with `completed=false`; wins next turn show `Turns survived: 6/6` / `4/4` with `completed=true`.
- `seize` maps: `Seize (12, 4)` / `Seize (14, 6)` until capture, then `progress="Tile secured"`, `completed=true`. Seize can now be completed by any player-allied unit (player or ally); the simulator verifies allied seizure accordingly.
- **Objective mismatches: 0** across all 14 maps / 112 runs (`objective_completed_runs == wins` on every map).

### New Nightwatch campaign maps (fog-of-war)

- **`dusk_marsh` (18x14, defeat_boss "Defeat the Dusk Warden in the fog", fog_of_war=true)** — 4 players (`seren` Night Ranger, `draven` Lantern Warden, `rowan`, `maren`) vs 8 enemies + **8 reinforcements** (4 on turn 2, 4 on turn 3) = 16 fielded. 6 wins (turns 11, 11, 11, 12, 13, 14) and 2 losses (both turn 4). In every win the squad cleared all 16 enemies including boss `marsh_boss` (0 enemies alive, 1–2 players alive); the 2 losses were early wipes during the turn-2/3 flank waves (7–10 enemies alive, boss alive). avgT 10.0 / median 11.0; reinforcement events 16 / 64 units spawned. No layout anomalies (min start distance 7). Bimodal pacing: heavy wave surge decides the map early; surviving it leads to a long 11–14 turn clean-up.
- **`shadow_citadel` (20x16, defeat_boss "Defeat the Veil Queen", fog_of_war=true)** — 4 players vs 7 enemies + 3 reinforcements (2 turn 2, 1 turn 3) = 10 fielded. 3 wins (turns 6, 6, 9; all 10 enemies cleared, boss `citadel_veil_queen` defeated) and 5 losses (turns 7, 9, 10, 17, 19; boss alive in all 5 losses, 1–2 enemies remaining in each loss). avgT 10.38 / median 9.0 / avg win 7.0; 16 events / 24 units. No layout anomalies (min start distance 6). Fair mid-difficulty; note two long 17/19-turn losing tails against the guard boss and surviving guards.
- **Fog-of-war handling:** Both maps declare `fog_of_war: true` (sight radius 5 from `ruleset.fog_sight_default`). `BattleState` now enforces visibility for player-allied targeting: hidden enemies are filtered from attackable targets and attacks on hidden units are rejected (`Target is hidden by fog of war`). All 112 runs (including 16 nightwatch runs) executed with **0 rejected/failed commands**. However, `AiController` and the simulator's auto navigation do not restrict approach goals to visible enemies, so the simulated units effectively know where to walk while still only attacking visible targets; human fog play (blind exploration/ambush risk) will likely be harder/feel different, especially on `dusk_marsh` with 16 enemies. Treat nightwatch results as optimistic on fog difficulty and flag for human playtest.

### Remaining 12 maps: per-map observations

- **`armory_trials` (20x16, defeat_boss)** — 4 vs 7 + 4 reinforcements (turns 2/3). 2 wins (turns 10, 13), 6 losses (turns 4, 6, 8, 9, 13, 13), avg 9.5 / median 9.5. Boss alive in all 6 losses; no timeouts (boss moved off fort). Harder than wave-2's 4/4 snapshot as guard release lets the last enemies/boss chase survivors.
- **`border_citadel` (22x18, rout)** — 6 + 5 ally guards vs 10 + 2 reinforcements (turn 3). **8/0/0 (100%)**, turns 8–19, avg 11.25 / median 11.0 (down from 16.0/16.5). Prior timeout/stalemate issues are gone: guard-release lets the last guards advance, and the simulator's player guard advances from the start. Ally survivors 3.25/5. Objective mismatch: 0.
- **`demo_skirmish` (20x16, rout)** — 5 vs 8, no reinforcements. 6 wins (turns 4, 6, 6, 6, 7, 7), 2 losses (turns 5, 7), avg 5.88 / median 6.0. Stable baseline; no anomalies.
- **`desert_canyon` (20x16, rout)** — 5 vs 8 + 2 reinforcements (turn 3). 6 wins (turns 8, 11, 12, 15, 18, 19), 2 losses (turns 7, 10), avg 12.5 / median 11.5; longest average clear time (12.5). Objective mismatch: 0.
- **`ember_vale` (24x18, defeat_boss)** — 6 vs 10 + 2 reinforcements (turn 3). 2 wins (turns 5, 8), 6 losses (turns 3, 5, 5, 5, 7, 8), avg 5.75 / median 5.0; boss alive in all 6 losses. Harder-than-wave-2 result (was 4/4); quick losses, no timeouts.
- **`frostspire_pass` (22x18, defeat_boss)** — 4 vs 7 + 4 reinforcements (turns 2/3). **Improved to 3/5/0 (37.5%)** from 1/7 (12.5%): wins on turns 5, 5, 6; losses on turns 4, 4, 4, 4, 6; avg 4.75 / median 4.5. Boss alive in 5 losses. No longer the lowest-win map and no timeout risk; still a fast, lethal boss-rush map (avg 6.88/11 enemies alive at end).
- **`glacier_keep` (24x18, seize tile 12,4)** — 4 vs 7 + 2 reinforcements (turn 3). **8/0/0 (100%)** on turns 5–12, avg 7.25 / median 6.5, 2.13/9 enemies alive on average at win (seize bypass intended). Allied seize routing + auto seize navigation produce zero stalls. Objective mismatch: 0.
- **`highland_fortress` (22x18, survive 6 turns)** — 6 vs 9, no reinforcements. 5 wins (all turn 7), 3 losses (turns 4, 5, 6), avg 6.25 / median 7.0. Improved from 4/4 (50%) to 62.5%; final-turn `survive_turns` wording works. Objective mismatch: 0.
- **`trial_blitz` (14x12, defeat_boss)** — 3 vs 4 + 1 reinforcement (turn 2). 4 wins (turns 5, 5, 5, 6), 4 losses (turns 3, 4, 4, 5), avg 4.63 / median 5.0; boss alive in the 4 losses. Objective mismatch: 0.
- **`trial_iron_gauntlet` (20x16, rout)** — 5 vs 7 + 3 reinforcements (turns 2/3). 2 wins (turns 7, 7), 6 losses (turns 3, 3, 4, 4, 4, 8), avg 5.0 / median 4.0. Fast, swingy early fights; no timeouts.
- **`trial_last_stand` (16x12, survive 4 turns)** — 3 vs 2 initial + waves (turn 1: 1, turn 2: 1, turn 3: 3) = 7 fielded. 6 wins (all turn 5, 2–3 players alive, 0 enemies) and 2 losses (turn 4, `Survive the final turn! (4/4)`, `completed=false`). **Key anomaly — wave-skip edge case amplified:** the 6 win runs wiped all 4 enemies from initial spawn + waves 1–2 before the turn-3 enemy phase, so the enemy phase never started and the turn-3 wave (3 units) never spawned (logs show only waves 1 and 2); the 2 loss runs are exactly the runs where wave 3 spawned (logs show waves 1, 2, 3) and wiped the party on turn 4. Thus 18/24 events and 22/40 units triggered on this map (6 skipped events / 18 skipped units), and the 75% win rate depends on the fast-clear wave skip. Objective mismatch: 0.
- **`trial_vanguard_seize` (18x14, seize tile 14,6)** — 4 vs 5 + 4 reinforcements (turns 2/4). 2 wins (both turn 9), 6 losses (turns 6, 8, 8, 10, 10, 11), avg 8.88 / median 9.0. **Notable:** default `auto` scores 2/8 (0/4 first seeds) while pure `AiController` on the same first 4 seeds scores 3/1 (75%), and pure AI wins in 6–10 turns where auto loses. Boss `seize_boss` is dead in all runs (even losses); losses come from remaining enemies/reinforcements. The simulator's custom player-side approach/seize navigation appears to underperform the improved core AI on this map; check seeds manually and consider aligning auto policy with production AI. Objective mismatch: 0.

### Cross-cutting anomaly checks (all 112 runs)

| Check | Observed |
| :--- | :--- |
| Zero-win maps | **None.** Lowest: `armory_trials`, `ember_vale`, `trial_iron_gauntlet`, `trial_vanguard_seize` at 2/8 (25%); highest: `border_citadel`, `glacier_keep` at 8/8 (100%) |
| Instant wins / `battle_over` at setup | 0 (`instant_end_runs = 0` on all maps) |
| Stalemates / timeouts | **0 timeouts, 0 stalemates on all 14 maps** in both default `auto` and pure-AI runs. Max battle length 19 turns (border win, desert win, shadow loss); no run reached the 25-turn cap |
| Guard fixed-point / seize stalls | **0** in both modes. Pure-AI `border_citadel` 2/2/0 (previously 1/0/3 stalemates) and pure-AI `glacier_keep` 4/0/0 (previously 0/2/2 seize stalls) |
| Maps ending with all enemies alive | 0 (`all_hostiles_alive_runs = 0`) |
| Objective mismatches | 0 (`objective_mismatch_runs = 0`; `objective_completed_runs == wins` on all 14 maps; every win independently verified) |
| Boss-alive endings | Only in losses/on `defeat_boss` maps: armory 6, ember 6, frostspire 5, shadow 5, blitz 4, dusk 2 (all matching loss counts); never on a win |
| Unreachable / odd spawns | 0 layout anomalies: no duplicate spawn tiles, no out-of-bounds/impassable spawns, no boxed-in units, no unarmed/incompatible starting weapons, no overlapping reinforcement spawns, no invalid reinforcement phases. Min initial player/hostile distance 4 (`border_citadel`, `ember_vale`) to 10 (`frostspire_pass`); nightwatch 7 (`dusk_marsh`) and 6 (`shadow_citadel`) |
| Failed commands / errors | 0 rejected commands, 0 runtime errors across all 112 runs |
| Reinforcement coverage | 12 of 14 maps have waves (no waves on `demo_skirmish`, `highland_fortress`): **20 entries / 40 planned spawns**; observed **154 events / 302 units** out of 160/320 possible. All entries triggered in all runs except `trial_last_stand` wave 3, skipped in the 6/8 win runs (6 events / 18 units) |

## 3. Wave-3 Improvements & Changes vs Wave-2 Final Snapshot

| Map | Wave-2 final (auto, 8 seeds) | Wave-3 final (auto, 8 seeds) | Change |
| :--- | :---: | :---: | :--- |
| `armory_trials` | 4/4/0 | 2/6/0 | 50% → 25%; no timeouts either way |
| `border_citadel` | 6/0/2 | 8/0/0 | Timeouts/stalemates eliminated; 100%; avgT 16.0 → 11.25 |
| `demo_skirmish` | 6/2/0 | 6/2/0 | Stable; avgT 6.0 → 5.88 |
| `desert_canyon` | 6/2/0 | 6/2/0 | Stable 75% |
| `dusk_marsh` | — (new) | 6/2/0 | New fog map; 75% |
| `ember_vale` | 4/4/0 | 2/6/0 | 50% → 25% |
| `frostspire_pass` | 1/7/0 | 3/5/0 | **12.5% → 37.5%** (improved) |
| `glacier_keep` | 6/2/0 | 8/0/0 | 75% → 100%; zero stalls |
| `highland_fortress` | 4/4/0 | 5/3/0 | 50% → 62.5% |
| `shadow_citadel` | — (new) | 3/5/0 | New fog map; 37.5% |
| `trial_blitz` | 4/4/0 | 4/4/0 | Stable 50% |
| `trial_iron_gauntlet` | 3/5/0 | 2/6/0 | 37.5% → 25% |
| `trial_last_stand` | 3/5/0 | 6/2/0 | 37.5% → 75% (depends on wave-3 skip; see above) |
| `trial_vanguard_seize` | 6/2/0 | 2/6/0 | 75% → 25% in auto; pure AI 3/1 (75%) |
| **Totals** | **53/41/2 (96 runs, 12 maps)** | **63/49/0 (112 runs, 14 maps)** | Common 12 maps: 54/42/0 (56.3% win, 0 timeouts) vs 53/41/2 (55.2%, 2 timeouts) before |

### AI and integration improvements observed
- **Guard-release works:** `AiController` now treats a `guard` unit as aggressive when it is the last living unit of its faction. Pure-AI `border_citadel` no longer stalls (2/2/0, 0 timeouts; prior pure-AI 1/0/3 with 3 guard stalemates), and default auto `border_citadel` rose from 6/0/2 to **8/0/0** with median turns dropping 16.5 → 11.0. All 14 maps and both policies finished with **0 timeouts/stalemates**.
- **Allied seize routing works:** `BattleState` now accepts any player-allied unit on the seize tile, and `AiController` routes allied (`player`/`ally`) units toward `get_objective_target_tile()` (immediate step when reachable, field route otherwise, including when no enemies remain). Pure-AI `glacier_keep` jumped from 0/2/2 (all-seize stalls) to **4/0/0**; default auto `glacier_keep` is **8/0/0**; `trial_vanguard_seize` pure AI is 3/1 (75%).
- **Frostspire improved:** from 1/7 (12.5%) to 3/5 (37.5%) after prior tuning + AI changes; no timeout/attrition issues.
- **Nightwatch maps land in a reasonable band:** 75% (`dusk_marsh`) and 37.5% (`shadow_citadel`), 0 failed commands with fog visibility enforced on attacks, no spawn/layout issues, bosses and objectives behave correctly.
- **No zero-win, instant-win, objective-mismatch, all-enemies-alive, or layout-anomaly outcomes** across 112 runs.

### Changes that made some maps harder in auto
- Guard-release means formerly static guard bosses/guards now advance once their faction is reduced to one unit, reducing "free" safe finishes; several maps shifted toward lower auto win rates (`armory_trials` 50→25%, `ember_vale` 50→25%, `trial_iron_gauntlet` 37.5→25%, `trial_vanguard_seize` 75→25%). Pure-AI results are similarly 25% on `armory_trials`, `ember_vale`, and `trial_blitz`, so this is not purely a simulator artifact. These are now the 25% cluster to watch with human playtests / larger seed counts.

## 4. Pure-AI Sensitivity Pass (`--policy ai --seeds 4 --max-turns 25`)

**Aggregate:** **35 wins / 21 losses / 0 timeouts over 56 runs** (62.5% win / 37.5% loss / 0.0% timeout), 0 failed commands, 14.68 s. Prior wave-2 pure AI (4 seeds) was 21/22/5 over 48 (43.8% win / 45.8% loss / 10.4% timeout); the orchestrator's earlier post-AI-fix 4-seed pass was 18/25/5. Both timeout/stalemate classes are now eliminated.

| Map | `auto` first 4 seeds W/L/TO | pure `ai` 4 seeds W/L/TO | Auto 8-seed win% |
| :--- | :---: | :---: | :---: |
| `armory_trials` | 1/3/0 | 1/3/0 | 25.0% |
| `border_citadel` | 4/0/0 | 2/2/0 | 100.0% |
| `demo_skirmish` | 4/0/0 | 4/0/0 | 75.0% |
| `desert_canyon` | 3/1/0 | 4/0/0 | 75.0% |
| `dusk_marsh` | 4/0/0 | 3/1/0 | 75.0% |
| `ember_vale` | 1/3/0 | 1/3/0 | 25.0% |
| `frostspire_pass` | 2/2/0 | 2/2/0 | 37.5% |
| `glacier_keep` | 4/0/0 | 4/0/0 | 100.0% |
| `highland_fortress` | 3/1/0 | 3/1/0 | 62.5% |
| `shadow_citadel` | 2/2/0 | 3/1/0 | 37.5% |
| `trial_blitz` | 1/3/0 | 1/3/0 | 50.0% |
| `trial_iron_gauntlet` | 2/2/0 | 2/2/0 | 25.0% |
| `trial_last_stand` | 2/2/0 | 2/2/0 | 75.0% |
| `trial_vanguard_seize` | 0/4/0 | 3/1/0 | 25.0% |
| **Total (56 runs)** | **33 / 23 / 0 (58.9%)** | **35 / 21 / 0 (62.5%)** | |

Notes:
- Pure AI now has **zero stalemates/timeouts**; its earlier guard and seize stalls are resolved.
- Most maps match between `auto` (first 4 seeds) and pure `ai`; differences: `border_citadel` (auto 4/0 vs AI 2/2; auto player guard advances from turn 1), `desert_canyon` (3/1 vs 4/0), `dusk_marsh` (4/0 vs 3/1), `shadow_citadel` (2/2 vs 3/1), and `trial_vanguard_seize` (auto 0/4 vs AI 3/1). The harness's custom player-side wrapper is therefore not strictly stronger than the improved production AI, especially on `trial_vanguard_seize`; treat both as heuristic lower-bound estimates.

## 5. Difficulty & Enjoyment Signals (Wave 3)

- **Win-rate spread:** 25% — `armory_trials`, `ember_vale`, `trial_iron_gauntlet`, `trial_vanguard_seize` (auto); 37.5% — `frostspire_pass`, `shadow_citadel`; 50% — `trial_blitz`; 62.5% — `highland_fortress`; 75% — `demo_skirmish`, `desert_canyon`, `dusk_marsh`, `trial_last_stand`; 100% — `border_citadel`, `glacier_keep`. No zero-win maps; 8/14 maps sit in the 37.5–75% band.
- **Pacing:** medians 4.0–11.5 turns; avg 4.63–12.5; max battle length 19 turns (cap 25 never reached). Fastest maps: `trial_iron_gauntlet`, `frostspire_pass`, `trial_blitz` (medT 4.0–5.0); longest: `desert_canyon` (medT 11.5), `border_citadel` (11.0), `dusk_marsh` (11.0), `armory_trials` (9.5), `shadow_citadel` (9.0).
- **Reinforcements:** 12/14 maps have waves; 20 entries / 40 planned units. Total 154 events / 302 units triggered out of 160/320 possible; all normal except `trial_last_stand` wave-3 skip in 6/8 win runs. Heaviest new load: `dusk_marsh` 8 extra units (two 4-unit waves on turns 2 and 3) vs a 4-player squad, leading to either turn-4 wipes (2/8) or 11–14 turn full clears (6/8); `shadow_citadel` 3 extra units (+2 turn 2, +1 turn 3).
- **Boss/guard balance:** `armory_trials`, `ember_vale`, `trial_blitz`, `frostspire_pass`, `shadow_citadel`, `dusk_marsh` losses all coincide with boss alive; `trial_vanguard_seize` is the opposite (boss dead in every run, including losses) — its difficulty is surviving the reinforcement waves while reaching/seizing, not the guard boss. Guard-release now prevents boss-in-corner stalemates; note bosses now become aggressive when last alive, which contributes to harder auto finishes.
- **Fog-of-war:** BattleState visibility filters player-side attack targets on `dusk_marsh` and `shadow_citadel`; AI approach is not fog-blind, so simulation results don't model human exploration/ambush pressure. Flag both for manual fog playtesting.
- **Difficulty presets:** story (0.85×) / normal (1.0×) / trial (1.15×) enemy stat presets exist but are not simulated; results are normal baseline. Story mode would help very hard 25% maps for less experienced players if tuning is deferred.

## 6. Prioritized Recommendations (Wave 3)

1. **P1 — Resolve auto-policy vs production-AI divergence on `trial_vanguard_seize`:** auto 2/8 (0/4 first seeds) vs pure AI 3/4 (75%); core `AiController` now has path-aware + seize routing that supersedes the auto wrapper's custom approach. Consider deferring `auto` to production `AiController` (or only overriding player guard freeze) and rerun; also manually inspect `trial_vanguard_seize` and the auto losses on `armory_trials`/`ember_vale`/`trial_iron_gauntlet` with 16+ seeds.
2. **P1 — Decide `trial_last_stand` wave-3 skip semantics:** 6/8 win runs win because all enemies are dead before the turn-3 enemy phase, so wave 3 never spawns; the only 2 losses are the wave-3 runs. If waves are meant to be unavoidable, schedule them on turn advance/phase start regardless of whether the enemy faction is alive (or have a forced spawn before the phase) — expect a lower win rate; if skipping is a deliberate fast-clear reward, document it and consider treating 75% as conditional.
3. **P2 — Watch the 25% auto cluster (`armory_trials`, `ember_vale`, `trial_iron_gauntlet`, `trial_vanguard_seize`):** especially `ember_vale` (base-pack progression map, 25% auto and 25% pure AI, quick turn 3–8 losses) and `armory_trials` (25% both modes, boss alive in all 6 losses). Small trims (one fewer reinforcement or enemy, or slightly more favorable player starting position/gear) may be warranted if these are intended as mid-campaign rather than expert challenges; verify with human playtest and larger seeds.
4. **P2 — Nightwatch fog/first experiences:** `dusk_marsh` works (75%) but its 8-reinforcement surge vs 4 players is binary (turn-4 wipes vs 11–14 turn full clears); consider softening the turn-2/3 waves or adding a 5th/stronger player tool if human fog play drags. For `shadow_citadel` (37.5%), two 17/19-turn losing tails suggest checking late-game attrition against the Veil Queen's guard + remaining enemies. Most importantly, run a real fog-of-war playtest: the simulator's AI moves toward hidden enemies, so human blind-play difficulty is not represented by these rates.
5. **P3 — Border/Glacier 100% auto:** `border_citadel` 8/0/0 (pure AI 2/2) and `glacier_keep` 8/0/0 (pure AI 4/0) are now stall-free but may feel easy if encountered late; if desired, slightly reduce player-side edge on border (auto player guard advances from turn 1) or add pressure near the glacier seize tile. Both are working as designed with objective variety; low priority.
6. **P3 — Difficulty presets & fog integration coverage:** simulator currently runs normal ruleset only; if story/trial presets are intended for campaign difficulty, add optional preset support/verification (stat multiplier application) and smoke-test `story`/`trial` on the 25% maps. Also consider adding fog-aware exploration to the auto player so nightwatch maps are tested under hidden information.
7. **P3 — Keep `survive_turns` messaging and objective verification:** 0 objective mismatches; `Survive the final turn! (N/N)` wording is clear. No action needed.

## 7. Limitations

- **AI-vs-AI, not a human playtest.** The default auto-player uses `AiController` plus its own heuristic player-side navigation/guard handling; it does not coordinate focus fire, trade items, swap gear, change class, attack terrain, or kite; the custom wrapper is not guaranteed to outperform the improved production `AiController` (as seen on `trial_vanguard_seize`).
- **Fog-of-war is only partially simulated in policy:** `BattleState` enforces visibility on player-allied attack targeting/validation (0 command failures), but neither core `AiController` nor the auto wrapper restricts movement goals to visible/explored enemies. Nightwatch results assume omniscient positioning toward hidden enemies and likely overstate human fog-of-war performance.
- **Difficulty presets not applied:** story/normal/trial enemy stat multipliers in `ruleset.json` are not used by the simulator; all results are normal (1.0×) baseline.
- **Sample size:** 8 seeds/map = 12.5% granularity per map for auto; pure-AI pass uses 4 seeds = 25% granularity (14 maps × 4 = 56 runs). Single-run swings (e.g., `trial_last_stand` 6/8 vs 3/5, `trial_vanguard_seize` auto vs AI) need 16+ seeds or human confirmation.
- **Turn cap:** max 25 turns; no run timed out (longest 19 turns), so all observed battle outcomes are natural resolutions under the current rules.
- **Reinforcement causality not isolated:** no wave-disabled control runs; `trial_last_stand` wave-3 skip shows the scheduler's dead-faction phase skipping affects reinforcement timing.
- **Scope:** presenters, locomotion, visuals, cutscenes, ambience/SFX, UI, saves, rollbacks, terrain attacks, gear/class/trade commands, and difficulty-preset UI were not exercised; only battle simulation, AI decisions, objectives, fog visibility checks, and reinforcement events were.
- **Snapshot timing:** results reflect the 8 packs / 14 maps registered at 2026-12-15T00:57:20Z; rerun the default command after further data/AI changes.
