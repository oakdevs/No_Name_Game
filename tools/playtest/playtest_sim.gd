extends SceneTree
## Headless automated AI-vs-player playtest simulator.
## Discovers every registered map via DataRegistry.load_all(), runs deterministic
## seeded battles using AiController (plus path-aware navigation fallback for
## player-side units, and seize-tile routing for player units on seize maps), and
## aggregates difficulty/pacing metrics.
##
## Usage:
##   godot --headless --path . --script res://tools/playtest/playtest_sim.gd
##   godot --headless --path . --script res://tools/playtest/playtest_sim.gd -- --seeds 8 --max-turns 25 --map demo_skirmish
##   godot --headless --path . --script res://tools/playtest/playtest_sim.gd -- --seeds 4 --policy ai --out res://tools/playtest/latest_results.json

const DEFAULT_SEEDS: int = 8
const DEFAULT_MAX_TURNS: int = 25
const DEFAULT_SEED_BASE: int = 20260101
const DEFAULT_OUT_PATH: String = "res://tools/playtest/latest_results.json"
const MAX_ERRORS_STORED: int = 25
const MAX_CONSECUTIVE_FAILURES: int = 10


func _initialize() -> void:
	var opts: Dictionary = _parse_args()
	if bool(opts.get("help", false)):
		_print_usage()
		quit(0)
		return

	var start_ms: int = Time.get_ticks_msec()
	print("[playtest_sim] Loading DataRegistry...")
	var reg: DataRegistry = DataRegistry.new()
	var load_errors: Array[String] = reg.load_all()
	if not load_errors.is_empty():
		printerr("[playtest_sim] DataRegistry load errors (%d):" % load_errors.size())
		for err: String in load_errors:
			printerr("  - %s" % err)
	else:
		print("[playtest_sim] DataRegistry loaded cleanly.")

	var manifests: Array[ManifestDef] = reg.get_manifests()
	var pack_summaries: Array[Dictionary] = []
	for m: ManifestDef in manifests:
		pack_summaries.append({
			"id": m.id,
			"name": m.name,
			"version": m.version,
		})

	var all_map_ids: PackedStringArray = reg.list_ids("maps")
	var all_maps_arr: Array[String] = []
	for mid: String in all_map_ids:
		all_maps_arr.append(mid)

	var selected_map_ids: Array[String] = _select_maps(all_map_ids, String(opts.get("map", "")))
	if selected_map_ids.is_empty():
		printerr("[playtest_sim] No maps to simulate. Available maps: %s" % ", ".join(all_maps_arr))
		quit(1)
		return

	var seeds: int = int(opts["seeds"])
	var max_turns: int = int(opts["max_turns"])
	var seed_base: int = int(opts["seed_base"])
	var policy: String = String(opts["policy"])
	var map_filter: String = String(opts.get("map", ""))

	print("[playtest_sim] Packs=%d | registered maps=%d | simulating=%d | seeds=%d max_turns=%d policy=%s" % [
		manifests.size(), all_map_ids.size(), selected_map_ids.size(), seeds, max_turns, policy
	])

	var map_results: Array[Dictionary] = []
	var total_runs: int = 0
	var total_wins: int = 0
	var total_losses: int = 0
	var total_timeouts: int = 0
	var total_failed_commands: int = 0

	for map_index: int in range(selected_map_ids.size()):
		var map_id: String = selected_map_ids[map_index]
		var map_def: MapDef = reg.get_map_def(map_id)
		if map_def == null:
			printerr("[playtest_sim] Map '%s' missing from registry; skipping." % map_id)
			continue

		var obj_type: String = String(map_def.objective.get("type", "rout"))
		print("[%d/%d] %s (%s) %dx%d objective=%s label=\"%s\"%s" % [
			map_index + 1,
			selected_map_ids.size(),
			map_id,
			map_def.name,
			map_def.width,
			map_def.height,
			obj_type,
			String(map_def.objective.get("label", "")),
			" [fog_of_war]" if _is_fog_map(map_def) else "",
		])

		var layout_info: Dictionary = _analyze_layout(reg, map_id, map_def, max_turns)
		var layout_anomalies_raw: Variant = layout_info.get("anomalies", [])
		if layout_anomalies_raw is Array:
			for raw_la: Variant in (layout_anomalies_raw as Array):
				print("   [layout] %s" % String(raw_la))

		var runs: Array[Dictionary] = []
		for seed_idx: int in range(seeds):
			var rng_seed: int = seed_base + map_index * 10007 + seed_idx
			var run_res: Dictionary = _simulate_run(reg, map_def, map_id, rng_seed, max_turns, policy)
			runs.append(run_res)
			var surv_counts: Dictionary = run_res["survivors_by_faction"] as Dictionary
			print("   seed %d/%d (%d): %s turn %d | alive %s | cmds=%d strikes=%d reinf=%d/%d errs=%d" % [
				seed_idx + 1,
				seeds,
				rng_seed,
				String(run_res["outcome"]),
				int(run_res["turns"]),
				_counts_to_text(surv_counts),
				int(run_res["commands"]),
				int(run_res["strikes"]),
				int(run_res["reinforcement_events"]),
				int(run_res["reinforced_units"]),
				int(run_res["failed_commands"]),
			])

		var map_agg: Dictionary = _aggregate_map(map_def, layout_info, runs, seeds)
		map_results.append(map_agg)
		total_runs += int(map_agg["seeds_run"])
		total_wins += int(map_agg["wins"])
		total_losses += int(map_agg["losses"])
		total_timeouts += int(map_agg["timeouts"])
		total_failed_commands += int(map_agg["total_failed_commands"])

	var summary: Dictionary = {
		"generated_at_utc": Time.get_datetime_string_from_system(true),
		"tool": "tools/playtest/playtest_sim.gd",
		"config": {
			"seeds": seeds,
			"max_turns": max_turns,
			"seed_base": seed_base,
			"map_filter": map_filter,
			"policy": policy,
		},
		"registry": {
			"load_errors": load_errors,
			"packs": pack_summaries,
			"map_count": all_map_ids.size(),
			"map_ids": all_maps_arr,
		},
		"totals": {
			"maps_simulated": map_results.size(),
			"runs": total_runs,
			"wins": total_wins,
			"losses": total_losses,
			"timeouts": total_timeouts,
			"failed_commands": total_failed_commands,
		},
		"maps": map_results,
	}

	var out_path: String = String(opts["out"])
	var write_ok: bool = _write_json(out_path, summary)
	var elapsed_ms: int = Time.get_ticks_msec() - start_ms
	_print_table(summary, out_path, write_ok, elapsed_ms)
	quit(0)


func _parse_args() -> Dictionary:
	var opts: Dictionary = {
		"seeds": DEFAULT_SEEDS,
		"max_turns": DEFAULT_MAX_TURNS,
		"seed_base": DEFAULT_SEED_BASE,
		"map": "",
		"out": DEFAULT_OUT_PATH,
		"policy": "auto",
		"help": false,
	}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		var arg: String = String(args[i])
		if arg == "--help" or arg == "-h":
			opts["help"] = true
			i += 1
		elif arg == "--seeds" and i + 1 < args.size():
			var raw_seeds: String = String(args[i + 1])
			if raw_seeds.is_valid_int():
				opts["seeds"] = clampi(raw_seeds.to_int(), 1, 200)
			else:
				printerr("[playtest_sim] Invalid --seeds '%s'; keeping %d." % [raw_seeds, DEFAULT_SEEDS])
			i += 2
		elif arg == "--max-turns" and i + 1 < args.size():
			var raw_turns: String = String(args[i + 1])
			if raw_turns.is_valid_int():
				opts["max_turns"] = clampi(raw_turns.to_int(), 1, 200)
			else:
				printerr("[playtest_sim] Invalid --max-turns '%s'; keeping %d." % [raw_turns, DEFAULT_MAX_TURNS])
			i += 2
		elif arg == "--seed-base" and i + 1 < args.size():
			var raw_base: String = String(args[i + 1])
			if raw_base.is_valid_int():
				opts["seed_base"] = raw_base.to_int()
			else:
				printerr("[playtest_sim] Invalid --seed-base '%s'; keeping %d." % [raw_base, DEFAULT_SEED_BASE])
			i += 2
		elif arg == "--map" and i + 1 < args.size():
			opts["map"] = String(args[i + 1])
			i += 2
		elif arg == "--out" and i + 1 < args.size():
			opts["out"] = String(args[i + 1])
			i += 2
		elif arg == "--policy" and i + 1 < args.size():
			var raw_policy: String = String(args[i + 1]).strip_edges().to_lower()
			if raw_policy == "auto" or raw_policy == "ai":
				opts["policy"] = raw_policy
			else:
				printerr("[playtest_sim] Unknown --policy '%s' (expected auto|ai); keeping auto." % raw_policy)
			i += 2
		else:
			printerr("[playtest_sim] Unknown/incomplete argument '%s' (ignored)." % arg)
			i += 1
	return opts


func _print_usage() -> void:
	print("Usage: godot --headless --path . --script res://tools/playtest/playtest_sim.gd -- [options]")
	print("  --seeds N        Seeds per map (1-200, default %d)" % DEFAULT_SEEDS)
	print("  --max-turns M    Turn limit per run (1-200, default %d)" % DEFAULT_MAX_TURNS)
	print("  --seed-base B    First RNG seed base (default %d)" % DEFAULT_SEED_BASE)
	print("  --map ID[,ID]    Only simulate listed registered map id(s)")
	print("  --out PATH       JSON output path (default %s)" % DEFAULT_OUT_PATH)
	print("  --policy MODE    auto (default: AiController + path-aware player/ally navigation & seize routing) or ai (pure AiController)")
	print("  --help           Show this message")


func _select_maps(all_ids: PackedStringArray, filter: String) -> Array[String]:
	var out: Array[String] = []
	var trimmed_filter: String = filter.strip_edges()
	if trimmed_filter == "":
		for mid: String in all_ids:
			out.append(mid)
		return out
	for raw_part: String in trimmed_filter.split(",", false):
		var req: String = raw_part.strip_edges()
		if req == "":
			continue
		if all_ids.has(req):
			if not out.has(req):
				out.append(req)
		else:
			printerr("[playtest_sim] Requested map '%s' does not exist in DataRegistry." % req)
	return out


# ==============================================================================
# Per-run simulation
# ==============================================================================

func _simulate_run(
	reg: DataRegistry,
	map_def: MapDef,
	map_id: String,
	seed: int,
	max_turns: int,
	policy: String
) -> Dictionary:
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, seed)

	var obj_type: String = String(map_def.objective.get("type", "rout"))
	var seize_tile: Vector2i = Vector2i(
		int(map_def.objective.get("tile_x", -1)),
		int(map_def.objective.get("tile_y", -1))
	)

	var instant_end: bool = state.battle_over
	var initial_counts: Dictionary = _count_factions(state, true)
	var initial_obj_summary: Dictionary = _safe_objective_summary(state)
	var initial_obj_text: String = _format_objective_summary(initial_obj_summary)

	var stats: Dictionary = {
		"commands": 0,
		"combat_rounds": 0,
		"strikes": 0,
		"hits": 0,
		"crits": 0,
		"total_damage": 0,
		"defeats": 0,
		"reinforcement_events": 0,
		"reinforced_units": 0,
		"level_ups": 0,
		"item_uses": 0,
		"last_damage_turn": 0,
		"last_combat_turn": 0,
		"first_combat_turn": 0,
		"reinforcement_log": [],
	}

	var errors: Array[String] = []
	var failed_commands: int = 0
	var safety_cap_hit: bool = false
	var pending: Array[BattleCommand] = []
	var max_commands: int = maxi(600, max_turns * 160 + 400)
	var max_loop_iters: int = max_commands * 5 + 400
	var loop_iters: int = 0
	var consecutive_failures: int = 0

	while not state.battle_over and state.get_turn_number() <= max_turns:
		if int(stats["commands"]) >= max_commands or loop_iters >= max_loop_iters:
			safety_cap_hit = true
			if errors.size() < MAX_ERRORS_STORED:
				errors.append("safety cap reached at turn %d (commands=%d, loop_iters=%d)" % [
					state.get_turn_number(), int(stats["commands"]), loop_iters
				])
			break
		loop_iters += 1

		var active_faction: String = state.get_current_faction()
		if active_faction == "":
			if errors.size() < MAX_ERRORS_STORED:
				errors.append("no active faction at turn %d while battle not over" % state.get_turn_number())
			break

		var cmd: BattleCommand = null
		while not pending.is_empty():
			var candidate: BattleCommand = pending[0]
			pending.remove_at(0)
			if _command_still_valid(state, candidate):
				cmd = candidate
				break
		if cmd == null:
			var actor: UnitInstance = _find_next_actor(state, active_faction)
			if actor == null:
				cmd = BattleCommand.end_phase()
			else:
				var plan: Array[BattleCommand] = _decide_plan(state, actor, obj_type, seize_tile, policy)
				if plan.is_empty():
					cmd = BattleCommand.wait(actor.unit_id)
				else:
					cmd = plan[0]
					for pi: int in range(1, plan.size()):
						pending.append(plan[pi])
		if cmd == null:
			if errors.size() < MAX_ERRORS_STORED:
				errors.append("could not produce command at turn %d" % state.get_turn_number())
			break

		var turn_before: int = state.get_turn_number()
		var res: Dictionary = state.execute(cmd)
		var ok: bool = bool(res.get("ok", false))
		if ok:
			consecutive_failures = 0
			stats["commands"] = int(stats["commands"]) + 1
			_process_events(res.get("events", []), turn_before, stats)
		else:
			failed_commands += 1
			if errors.size() < MAX_ERRORS_STORED:
				errors.append("turn %d faction '%s' %s(%s) rejected: %s" % [
					turn_before, active_faction, cmd.type, cmd.actor_id, String(res.get("error", "unknown error"))
				])
			consecutive_failures += 1
			if consecutive_failures > MAX_CONSECUTIVE_FAILURES:
				errors.append("aborting run after %d consecutive failed commands" % consecutive_failures)
				break
			pending.clear()
			var recovery: Dictionary = _recover_after_failure(state, cmd)
			if bool(recovery.get("ok", false)):
				stats["commands"] = int(stats["commands"]) + 1
				_process_events(recovery.get("events", []), turn_before, stats)
			else:
				errors.append("fallback recovery failed after %s(%s); aborting run" % [cmd.type, cmd.actor_id])
				break

	var turn_reached: int = state.get_turn_number()
	var winner_faction: String = state.winner_faction
	var outcome: String = "timeout"
	if state.battle_over:
		if winner_faction == "player" or winner_faction == "ally":
			outcome = "win"
		elif winner_faction == "enemy":
			outcome = "loss"
		else:
			outcome = "error"
			errors.append("battle ended with invalid winner_faction '%s'" % winner_faction)
	var turns: int = turn_reached if state.battle_over else mini(turn_reached, max_turns)

	var survivors: Dictionary = _count_factions(state, true)
	var spawned_counts: Dictionary = _count_factions(state, false)
	for key: Variant in initial_counts.keys():
		var f: String = String(key)
		if not survivors.has(f):
			survivors[f] = 0
	for key2: Variant in spawned_counts.keys():
		var f2: String = String(key2)
		if not survivors.has(f2):
			survivors[f2] = 0

	var final_summary: Dictionary = _safe_objective_summary(state)
	var final_obj_text: String = _format_objective_summary(final_summary)
	var completed: bool = bool(final_summary.get("completed", false))

	var objective_mismatch: bool = false
	var mismatch_notes: Array[String] = []
	if state.battle_over:
		if (winner_faction == "player" or winner_faction == "ally") and not completed:
			objective_mismatch = true
			mismatch_notes.append("victory (winner=%s) but objective summary completed=false" % winner_faction)
		if winner_faction == "enemy" and completed:
			objective_mismatch = true
			mismatch_notes.append("enemy victory but objective summary completed=true")
		if winner_faction == "player" or winner_faction == "ally":
			var verify_msg: String = _verify_objective_win(state, map_def)
			if verify_msg != "":
				objective_mismatch = true
				mismatch_notes.append(verify_msg)

	var boss_alive: bool = false
	if obj_type == "defeat_boss":
		var boss_id: String = String(map_def.objective.get("boss_id", ""))
		var boss: UnitInstance = state.get_unit(boss_id)
		boss_alive = boss != null and boss.alive

	var hostiles_alive: int = 0
	var hostiles_total: int = 0
	for u: UnitInstance in state.get_all_units(false):
		if BattleState.are_factions_hostile(u.faction, "player"):
			hostiles_total += 1
			if u.alive:
				hostiles_alive += 1
	var all_hostiles_alive: bool = hostiles_total > 0 and hostiles_alive == hostiles_total

	var last_damage_turn: int = int(stats["last_damage_turn"])
	var stalemate: bool = outcome == "timeout" and (
		last_damage_turn == 0 or (turns - last_damage_turn) >= 2
	)

	var anomalies: Array[String] = []
	if instant_end:
		anomalies.append("instant_end: battle ended during setup (winner=%s, outcome=%s, turns=%d)" % [
			winner_faction, outcome, turns
		])
	if outcome == "timeout":
		anomalies.append("timeout at turn %d (phase=%s)" % [turns, state.get_current_faction()])
		if stalemate:
			anomalies.append("stalemate: no damage dealt in final 2 turns (last damage turn=%d)" % last_damage_turn)
	if all_hostiles_alive and hostiles_total > 0:
		var objective_allows_early_win: bool = (obj_type == "defeat_boss" or obj_type == "seize") and outcome == "win"
		if not objective_allows_early_win:
			anomalies.append("all %d hostile unit(s) still alive at end" % hostiles_total)
	if objective_mismatch:
		for note: String in mismatch_notes:
			anomalies.append(note)
	if failed_commands > 0:
		anomalies.append("%d command failure(s) recorded" % failed_commands)
	if safety_cap_hit:
		anomalies.append("safety command/loop cap reached before turn limit")
	if obj_type == "defeat_boss" and boss_alive and (outcome == "timeout" or outcome == "loss"):
		anomalies.append("boss '%s' still alive at end" % String(map_def.objective.get("boss_id", "")))
	if int(stats["combat_rounds"]) == 0 and not instant_end:
		anomalies.append("no combat occurred during the run")

	return {
		"seed": seed,
		"outcome": outcome,
		"winner_faction": winner_faction,
		"turns": turns,
		"turn_reached": turn_reached,
		"instant_end": instant_end,
		"stalemate": stalemate,
		"commands": int(stats["commands"]),
		"failed_commands": failed_commands,
		"errors": errors,
		"combat_rounds": int(stats["combat_rounds"]),
		"strikes": int(stats["strikes"]),
		"hits": int(stats["hits"]),
		"crits": int(stats["crits"]),
		"total_damage": int(stats["total_damage"]),
		"defeats": int(stats["defeats"]),
		"level_ups": int(stats["level_ups"]),
		"item_uses": int(stats["item_uses"]),
		"first_combat_turn": int(stats["first_combat_turn"]),
		"last_damage_turn": last_damage_turn,
		"reinforcement_events": int(stats["reinforcement_events"]),
		"reinforced_units": int(stats["reinforced_units"]),
		"reinforcement_log": stats["reinforcement_log"],
		"initial_units_by_faction": initial_counts.duplicate(true),
		"survivors_by_faction": survivors,
		"spawned_units_by_faction": spawned_counts,
		"hostiles_alive": hostiles_alive,
		"hostiles_total": hostiles_total,
		"all_hostiles_alive": all_hostiles_alive,
		"boss_alive": boss_alive,
		"objective_completed": completed,
		"objective_summary_initial": initial_obj_text,
		"objective_summary_final": final_obj_text,
		"objective_mismatch": objective_mismatch,
		"anomalies": anomalies,
	}


func _command_still_valid(state: BattleState, cmd: BattleCommand) -> bool:
	if cmd == null or state == null or state.battle_over:
		return false
	if cmd.type == "end_phase":
		return state.get_current_faction() != ""
	var unit: UnitInstance = state.get_unit(cmd.actor_id)
	if unit == null or not unit.alive:
		return false
	if unit.faction != state.get_current_faction():
		return false
	if not state.can_unit_act(unit.unit_id):
		return false
	if cmd.type == "move" and unit.has_moved:
		return false
	return true


func _find_next_actor(state: BattleState, active_faction: String) -> UnitInstance:
	for u: UnitInstance in state.get_faction_units(active_faction, true):
		if state.can_unit_act(u.unit_id):
			return u
	return null


func _decide_plan(
	state: BattleState,
	actor: UnitInstance,
	obj_type: String,
	seize_tile: Vector2i,
	policy: String
) -> Array[BattleCommand]:
	var base_plan: Array[BattleCommand] = AiController.decide_unit_actions(state, actor.unit_id)
	if policy != "auto":
		return base_plan
	# Enemy phase always uses production AiController. Player-side units (player + ally)
	# get a path-aware approach fallback when AiController cannot attack this turn, so
	# river/bridge maps do not stall on AiController's Manhattan-distance approach scoring.
	if actor.faction != "player" and actor.faction != "ally":
		return base_plan
	for cmd: BattleCommand in base_plan:
		if cmd.type == "attack":
			return base_plan
	# Preserve non-movement actions chosen by AiController (e.g. self-heal with a consumable).
	for cmd2: BattleCommand in base_plan:
		if cmd2.type != "move" and cmd2.type != "wait":
			return base_plan
	if actor.has_moved:
		return base_plan
	# Player-faction units are human-controlled in real play, so do not let a "guard"
	# ai_profile freeze them at spawn. Ally-faction guard NPCs keep holding their posts.
	if actor.ai_profile == "guard" and actor.faction != "player":
		return base_plan
	if obj_type == "seize" and actor.faction == "player":
		return _navigate_toward_goals(state, actor, base_plan, [seize_tile])
	var hostile_positions: Array[Vector2i] = []
	for other: UnitInstance in state.get_all_units(true):
		if other == null or other.unit_id == actor.unit_id:
			continue
		if BattleState.are_factions_hostile(actor.faction, other.faction):
			hostile_positions.append(other.pos)
	if hostile_positions.is_empty():
		return base_plan
	return _navigate_toward_goals(state, actor, base_plan, hostile_positions)


func _navigate_toward_goals(
	state: BattleState,
	actor: UnitInstance,
	base_plan: Array[BattleCommand],
	goal_tiles: Array[Vector2i]
) -> Array[BattleCommand]:
	if actor.has_moved or state.grid == null or state.registry == null:
		return base_plan
	var valid_goals: Array[Vector2i] = []
	for goal: Vector2i in goal_tiles:
		if state.grid.is_in_bounds(goal):
			valid_goals.append(goal)
	if valid_goals.is_empty():
		return base_plan
	var reachable: Dictionary = state.get_reachable_tiles(actor.unit_id)
	if reachable.is_empty():
		return base_plan
	var field: Dictionary = _compute_distance_field(
		state.grid, valid_goals, actor.get_movement_type(state.registry)
	)
	var best_tile: Vector2i = actor.pos
	var has_best: bool = false
	var best_metric: float = 1.0e30
	for key: Variant in reachable.keys():
		var tile: Vector2i = key as Vector2i
		if not field.has(tile):
			continue
		var field_dist: int = int(field[tile])
		var tdef: TerrainDef = state.grid.get_terrain(tile)
		var tscore: float = 0.0
		if tdef != null:
			tscore = float(tdef.def * 3) + float(tdef.avoid) * 0.25 + float(tdef.res)
			if tdef.heal_pct < 0:
				tscore -= 25.0
		var metric: float = float(field_dist) * 100.0 - tscore
		var better: bool = false
		if not has_best or metric < best_metric - 0.0001:
			better = true
		elif absf(metric - best_metric) <= 0.0001:
			if tile.y < best_tile.y or (tile.y == best_tile.y and tile.x < best_tile.x):
				better = true
		if better:
			has_best = true
			best_metric = metric
			best_tile = tile
	if not has_best:
		return base_plan
	if best_tile == actor.pos:
		var stay_cmds: Array[BattleCommand] = [BattleCommand.wait(actor.unit_id)]
		return stay_cmds
	var path: Array[Vector2i] = state.find_move_path(actor.unit_id, best_tile)
	if path.size() >= 2:
		var move_cmds: Array[BattleCommand] = [
			BattleCommand.move(actor.unit_id, path),
			BattleCommand.wait(actor.unit_id),
		]
		return move_cmds
	return base_plan


func _compute_distance_field(
	grid: TacticalGrid,
	sources: Array[Vector2i],
	movement_type: String
) -> Dictionary:
	var dist: Dictionary = {}
	var heap: Array[Vector3i] = []
	for src: Vector2i in sources:
		if not grid.is_in_bounds(src):
			continue
		if not dist.has(src):
			dist[src] = 0
			_heap_push(heap, Vector3i(0, src.x, src.y))
	while not heap.is_empty():
		var cur: Vector3i = _heap_pop(heap)
		var cur_pos: Vector2i = Vector2i(cur.y, cur.z)
		var cur_cost: int = cur.x
		if cur_cost > int(dist.get(cur_pos, 2147483647)):
			continue
		for nxt: Vector2i in grid.get_neighbors(cur_pos):
			var step_cost: int = grid.get_move_cost(nxt, movement_type)
			if step_cost < 0:
				continue
			var new_cost: int = cur_cost + step_cost
			if new_cost < int(dist.get(nxt, 2147483647)):
				dist[nxt] = new_cost
				_heap_push(heap, Vector3i(new_cost, nxt.x, nxt.y))
	return dist


func _heap_push(heap: Array[Vector3i], item: Vector3i) -> void:
	heap.append(item)
	var idx: int = heap.size() - 1
	while idx > 0:
		var parent_idx: int = (idx - 1) >> 1
		var parent_item: Vector3i = heap[parent_idx]
		if parent_item.x <= item.x:
			break
		heap[idx] = parent_item
		heap[parent_idx] = item
		idx = parent_idx


func _heap_pop(heap: Array[Vector3i]) -> Vector3i:
	var top: Vector3i = heap[0]
	var last: Vector3i = heap[heap.size() - 1]
	heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var idx: int = 0
	var size: int = heap.size()
	while true:
		var left: int = (idx << 1) + 1
		if left >= size:
			break
		var right: int = left + 1
		var smallest: int = left
		if right < size and heap[right].x < heap[left].x:
			smallest = right
		var smallest_item: Vector3i = heap[smallest]
		if smallest_item.x >= last.x:
			break
		heap[idx] = smallest_item
		heap[smallest] = last
		idx = smallest
	return top


func _recover_after_failure(state: BattleState, failed_cmd: BattleCommand) -> Dictionary:
	if state.battle_over:
		return {"ok": true, "events": [] as Array[Dictionary]}
	if failed_cmd != null and failed_cmd.type != "end_phase" and failed_cmd.actor_id != "":
		var u: UnitInstance = state.get_unit(failed_cmd.actor_id)
		if u != null and u.alive and state.can_unit_act(u.unit_id):
			return state.execute(BattleCommand.wait(u.unit_id))
	if state.get_current_faction() == "":
		return {"ok": false, "events": [] as Array[Dictionary]}
	return state.execute(BattleCommand.end_phase())


func _process_events(raw_events: Variant, turn_for_stats: int, stats: Dictionary) -> void:
	if not (raw_events is Array):
		return
	for raw_ev: Variant in (raw_events as Array):
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev as Dictionary
		var ev_type: String = String(ev.get("type", ""))
		match ev_type:
			"combat_started":
				stats["combat_rounds"] = int(stats["combat_rounds"]) + 1
				stats["last_combat_turn"] = turn_for_stats
				if int(stats["first_combat_turn"]) == 0:
					stats["first_combat_turn"] = turn_for_stats
			"combat_strike":
				stats["strikes"] = int(stats["strikes"]) + 1
				if bool(ev.get("hit", false)):
					stats["hits"] = int(stats["hits"]) + 1
					var dmg: int = int(ev.get("damage", 0))
					if dmg > 0:
						stats["total_damage"] = int(stats["total_damage"]) + dmg
						stats["last_damage_turn"] = turn_for_stats
				if bool(ev.get("crit", false)):
					stats["crits"] = int(stats["crits"]) + 1
			"unit_defeated":
				stats["defeats"] = int(stats["defeats"]) + 1
				stats["last_combat_turn"] = turn_for_stats
			"reinforcements_arrived":
				stats["reinforcement_events"] = int(stats["reinforcement_events"]) + 1
				var raw_ids: Variant = ev.get("unit_ids", [])
				var spawned_count: int = 0
				var id_list: Array = []
				if raw_ids is Array:
					id_list = raw_ids as Array
					spawned_count = id_list.size()
				stats["reinforced_units"] = int(stats["reinforced_units"]) + spawned_count
				var raw_log: Variant = stats["reinforcement_log"]
				if raw_log is Array:
					(raw_log as Array).append({
						"turn": int(ev.get("turn", turn_for_stats)),
						"faction": String(ev.get("faction", "")),
						"count": spawned_count,
						"unit_ids": id_list.duplicate(),
					})
			"unit_leveled_up":
				stats["level_ups"] = int(stats["level_ups"]) + 1
			"item_used":
				stats["item_uses"] = int(stats["item_uses"]) + 1
			_:
				pass


func _count_factions(state: BattleState, alive_only: bool) -> Dictionary:
	var counts: Dictionary = {}
	for u: UnitInstance in state.get_all_units(alive_only):
		var f: String = u.faction
		counts[f] = int(counts.get(f, 0)) + 1
	return counts


func _safe_objective_summary(state: BattleState) -> Dictionary:
	if state == null or not state.has_method("get_objective_summary"):
		return {}
	var raw: Variant = state.call("get_objective_summary")
	if raw is Dictionary:
		return raw as Dictionary
	return {}


func _format_objective_summary(summary: Dictionary) -> String:
	if summary.is_empty():
		return "<none>"
	return "%s [type=%s | progress=\"%s\" | completed=%s]" % [
		String(summary.get("label", "")),
		String(summary.get("type", "")),
		String(summary.get("progress", "")),
		str(bool(summary.get("completed", false))),
	]


func _verify_objective_win(state: BattleState, map_def: MapDef) -> String:
	var objective: Dictionary = map_def.objective
	var obj_type: String = String(objective.get("type", "rout"))
	match obj_type:
		"defeat_boss":
			var boss_id: String = String(objective.get("boss_id", ""))
			var boss: UnitInstance = state.get_unit(boss_id)
			if boss == null:
				return "objective mismatch: defeat_boss boss '%s' missing at battle end" % boss_id
			if boss.alive:
				return "objective mismatch: defeat_boss won while boss '%s' is still alive" % boss_id
		"survive_turns":
			var required: int = int(objective.get("turns", 0))
			if state.get_turn_number() <= required:
				return "objective mismatch: survive_turns won at turn %d (required > %d)" % [
					state.get_turn_number(), required
				]
		"seize":
			var tile: Vector2i = Vector2i(
				int(objective.get("tile_x", -1)),
				int(objective.get("tile_y", -1))
			)
			var secured: bool = false
			for u: UnitInstance in state.get_all_units(true):
				if u.pos == tile and BattleState.are_factions_allied(u.faction, "player"):
					secured = true
					break
			if not secured:
				return "objective mismatch: seize won without a living player-side unit on %s" % str(tile)
		_:
			var living_hostiles: int = 0
			for u: UnitInstance in state.get_all_units(true):
				if BattleState.are_factions_hostile(u.faction, "player"):
					living_hostiles += 1
			if living_hostiles != 0:
				return "objective mismatch: rout won with %d hostile unit(s) still alive" % living_hostiles
	return ""


# ==============================================================================
# Map metadata & layout analysis
# ==============================================================================

func _analyze_layout(
	reg: DataRegistry,
	map_id: String,
	map_def: MapDef,
	max_turns: int
) -> Dictionary:
	var anomalies: Array[String] = []
	var info: Dictionary = {
		"anomalies": anomalies,
		"min_hostile_distance": -1,
	}
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, 1)
	var units: Array[UnitInstance] = state.get_all_units(false)
	if units.is_empty():
		anomalies.append("map has no units at setup")

	var pos_map: Dictionary = {}
	var player_side_units: Array[UnitInstance] = []
	var hostile_units: Array[UnitInstance] = []
	for u: UnitInstance in units:
		if pos_map.has(u.pos):
			anomalies.append("duplicate spawn tile %s shared by '%s' and '%s'" % [
				str(u.pos), String(pos_map[u.pos]), u.unit_id
			])
		else:
			pos_map[u.pos] = u.unit_id

		if not state.grid.is_in_bounds(u.pos):
			anomalies.append("unit '%s' spawns out of bounds at %s" % [u.unit_id, str(u.pos)])
		else:
			var move_type: String = u.get_movement_type(reg)
			var cost: int = state.grid.get_move_cost(u.pos, move_type)
			if cost < 0:
				anomalies.append("unit '%s' (%s) spawns on impassable terrain '%s' at %s" % [
					u.unit_id, move_type, state.grid.get_terrain_id(u.pos), str(u.pos)
				])

		var weapon_inst: ItemInstance = u.get_equipped_weapon()
		if weapon_inst == null:
			anomalies.append("unit '%s' starts with no equipped weapon" % u.unit_id)
		else:
			var wdef: ItemDef = reg.get_item_def(weapon_inst.item_id)
			if wdef == null or not wdef.is_weapon():
				anomalies.append("unit '%s' equipped item '%s' is not a valid weapon" % [
					u.unit_id, weapon_inst.item_id
				])
			elif not u.can_equip_item(wdef, "weapon", reg):
				anomalies.append("unit '%s' starts with incompatible weapon '%s'" % [
					u.unit_id, weapon_inst.item_id
				])

		if state.grid.is_in_bounds(u.pos):
			var reach: Dictionary = state.get_reachable_tiles(u.unit_id)
			if reach.size() <= 1:
				anomalies.append("unit '%s' is boxed in at spawn (no reachable tile beyond %s)" % [
					u.unit_id, str(u.pos)
				])

		if BattleState.are_factions_hostile(u.faction, "player"):
			hostile_units.append(u)
		elif u.faction == "player" or u.faction == "ally":
			player_side_units.append(u)

	if player_side_units.is_empty():
		anomalies.append("map has no player-side (player/ally) units at setup")
	if hostile_units.is_empty():
		anomalies.append("map has no hostile units at setup")

	var min_dist: int = 999999
	for pu: UnitInstance in player_side_units:
		for hu: UnitInstance in hostile_units:
			var d: int = TacticalGrid.manhattan(pu.pos, hu.pos)
			if d < min_dist:
				min_dist = d
	if min_dist < 999999:
		info["min_hostile_distance"] = min_dist
		if min_dist <= 1:
			anomalies.append("opposing spawns start adjacent (min distance %d)" % min_dist)

	var objective: Dictionary = map_def.objective
	var obj_type: String = String(objective.get("type", "rout"))
	if obj_type == "seize":
		var stile: Vector2i = Vector2i(
			int(objective.get("tile_x", -1)),
			int(objective.get("tile_y", -1))
		)
		if not state.grid.is_in_bounds(stile):
			anomalies.append("seize tile %s is out of bounds" % str(stile))
		else:
			var player_move_types: Dictionary = {}
			for pu2: UnitInstance in player_side_units:
				player_move_types[pu2.get_movement_type(reg)] = true
			var any_passable: bool = false
			for mt_key: Variant in player_move_types.keys():
				if state.grid.get_move_cost(stile, String(mt_key)) >= 0:
					any_passable = true
			if not any_passable and not player_move_types.is_empty():
				anomalies.append("seize tile %s is impassable for all player-side movement types" % str(stile))
			var occ: UnitInstance = state.get_unit_at(stile)
			if occ != null and BattleState.are_factions_allied(occ.faction, "player"):
				anomalies.append("friendly unit '%s' starts on seize tile %s (instant seize at setup)" % [
					occ.unit_id, str(stile)
				])
		var has_player_side_for_seize: bool = not state.get_faction_units("player", true).is_empty() or not state.get_faction_units("ally", true).is_empty()
		if not has_player_side_for_seize:
			anomalies.append("seize map has no player-side (player/ally) units")
	elif obj_type == "defeat_boss":
		var boss_id: String = String(objective.get("boss_id", ""))
		var boss: UnitInstance = state.get_unit(boss_id)
		if boss == null:
			anomalies.append("defeat_boss boss_id '%s' does not exist in setup units" % boss_id)
		elif BattleState.are_factions_allied(boss.faction, "player"):
			anomalies.append("defeat_boss boss_id '%s' is not hostile (faction=%s)" % [boss_id, boss.faction])
	elif obj_type == "survive_turns":
		var required: int = int(objective.get("turns", 0))
		if required >= max_turns:
			anomalies.append("survive_turns requires surviving %d turns (win needs turn > %d), exceeding simulation max_turns=%d" % [
				required, required, max_turns
			])

	var seen_spawn_pos: Dictionary = {}
	for u2: UnitInstance in units:
		seen_spawn_pos[u2.pos] = u2.unit_id
	for ri: int in range(map_def.reinforcements.size()):
		var entry: Dictionary = map_def.reinforcements[ri]
		var r_phase: String = String(entry.get("phase", ""))
		if r_phase != "" and not map_def.factions.has(r_phase):
			anomalies.append("reinforcement entry %d phase '%s' is not in map.factions %s" % [
				ri, r_phase, str(map_def.factions)
			])
		var r_turn: int = int(entry.get("turn", 0))
		if r_turn > max_turns:
			anomalies.append("reinforcement entry %d scheduled at turn %d beyond max_turns=%d" % [
				ri, r_turn, max_turns
			])
		var raw_spawns: Variant = entry.get("spawns", [])
		if not (raw_spawns is Array):
			continue
		for raw_sp: Variant in (raw_spawns as Array):
			if not (raw_sp is Dictionary):
				continue
			var sp: Dictionary = raw_sp as Dictionary
			var uid: String = String(sp.get("unit_id", ""))
			var spos: Vector2i = Vector2i(int(sp.get("x", -1)), int(sp.get("y", -1)))
			if not state.grid.is_in_bounds(spos):
				anomalies.append("reinforcement spawn '%s' at %s is out of bounds" % [uid, str(spos)])
			elif seen_spawn_pos.has(spos):
				anomalies.append("reinforcement spawn '%s' at %s overlaps another spawn ('%s')" % [
					uid, str(spos), String(seen_spawn_pos[spos])
				])
			else:
				seen_spawn_pos[spos] = uid
			var ch_id: String = String(sp.get("character_id", ""))
			var ch: CharacterDef = reg.get_character_def(ch_id)
			if ch == null:
				anomalies.append("reinforcement spawn '%s' references unknown character '%s'" % [uid, ch_id])
			else:
				var cdef: ClassDef = reg.get_class_def(ch.starting_class_id)
				if cdef != null and state.grid.is_in_bounds(spos):
					var r_cost: int = state.grid.get_move_cost(spos, cdef.movement_type)
					if r_cost < 0:
						anomalies.append("reinforcement spawn '%s' (%s) sits on impassable terrain at %s" % [
							uid, cdef.movement_type, str(spos)
						])
	return info


func _is_fog_map(map_def: MapDef) -> bool:
	if map_def == null:
		return false
	var raw: Variant = map_def.get("fog_of_war")
	if raw == null:
		return false
	if raw is bool:
		return bool(raw)
	return String(raw).strip_edges().to_lower() == "true"


func _build_roster(map_def: MapDef) -> Dictionary:
	var roster: Dictionary = {}
	for spawn: Dictionary in map_def.spawns:
		var f: String = String(spawn.get("faction", ""))
		var c: String = String(spawn.get("character_id", ""))
		if not roster.has(f):
			roster[f] = {}
		var fac_roster: Dictionary = roster[f] as Dictionary
		fac_roster[c] = int(fac_roster.get(c, 0)) + 1
	return roster


func _build_planned_reinforcements(map_def: MapDef) -> Dictionary:
	var schedule: Array[Dictionary] = []
	var planned_spawns: int = 0
	var by_faction: Dictionary = {}
	for entry: Dictionary in map_def.reinforcements:
		var raw_spawns: Variant = entry.get("spawns", [])
		var spawn_count: int = 0
		if raw_spawns is Array:
			spawn_count = (raw_spawns as Array).size()
		planned_spawns += spawn_count
		var faction: String = String(entry.get("faction", ""))
		by_faction[faction] = int(by_faction.get(faction, 0)) + spawn_count
		schedule.append({
			"turn": int(entry.get("turn", 0)),
			"phase": String(entry.get("phase", "")),
			"faction": faction,
			"spawns": spawn_count,
		})
	return {
		"planned_entries": map_def.reinforcements.size(),
		"planned_spawns": planned_spawns,
		"planned_spawns_by_faction": by_faction,
		"schedule": schedule,
	}


# ==============================================================================
# Aggregation
# ==============================================================================

func _aggregate_map(
	map_def: MapDef,
	layout_info: Dictionary,
	runs: Array[Dictionary],
	seeds_requested: int
) -> Dictionary:
	var seeds_run: int = runs.size()
	var wins: int = 0
	var player_wins: int = 0
	var ally_wins: int = 0
	var losses: int = 0
	var timeouts: int = 0
	var error_outcomes: int = 0
	var instant_end_runs: int = 0
	var stalemate_runs: int = 0
	var all_hostiles_alive_runs: int = 0
	var objective_completed_runs: int = 0
	var objective_mismatch_runs: int = 0
	var runs_with_errors: int = 0
	var total_failed_commands: int = 0
	var total_commands: int = 0
	var total_reinf_events: int = 0
	var total_reinf_units: int = 0
	var runs_with_reinf: int = 0
	var runs_with_combat: int = 0
	var sum_first_combat_turn: float = 0.0
	var sum_combat_rounds: float = 0.0
	var sum_strikes: float = 0.0
	var sum_defeats: float = 0.0

	var turns_all: Array[float] = []
	var turns_wins: Array[float] = []
	var survivor_sums: Dictionary = {}
	var survivor_keys: Array[String] = []
	var unique_final_summaries: Array[String] = []
	var objective_summary_strings: Array[String] = []
	var anomaly_counts: Dictionary = {}
	var error_messages: Array[String] = []

	var initial_units: Dictionary = {}
	if not runs.is_empty():
		var raw_init: Variant = runs[0].get("initial_units_by_faction", {})
		if raw_init is Dictionary:
			initial_units = (raw_init as Dictionary).duplicate(true)

	for run: Dictionary in runs:
		var outcome: String = String(run.get("outcome", "timeout"))
		if outcome == "win":
			wins += 1
			if String(run.get("winner_faction", "")) == "ally":
				ally_wins += 1
			else:
				player_wins += 1
			turns_wins.append(float(int(run.get("turns", 0))))
		elif outcome == "loss":
			losses += 1
		elif outcome == "timeout":
			timeouts += 1
		else:
			error_outcomes += 1

		turns_all.append(float(int(run.get("turns", 0))))
		total_commands += int(run.get("commands", 0))
		var failed: int = int(run.get("failed_commands", 0))
		total_failed_commands += failed
		if failed > 0:
			runs_with_errors += 1
		if bool(run.get("instant_end", false)):
			instant_end_runs += 1
		if bool(run.get("stalemate", false)):
			stalemate_runs += 1
		if bool(run.get("all_hostiles_alive", false)):
			all_hostiles_alive_runs += 1
		if bool(run.get("objective_completed", false)):
			objective_completed_runs += 1
		if bool(run.get("objective_mismatch", false)):
			objective_mismatch_runs += 1

		var r_events: int = int(run.get("reinforcement_events", 0))
		total_reinf_events += r_events
		total_reinf_units += int(run.get("reinforced_units", 0))
		if r_events > 0:
			runs_with_reinf += 1

		var combat_rounds: int = int(run.get("combat_rounds", 0))
		sum_combat_rounds += float(combat_rounds)
		sum_strikes += float(int(run.get("strikes", 0)))
		sum_defeats += float(int(run.get("defeats", 0)))
		if combat_rounds > 0:
			runs_with_combat += 1
			sum_first_combat_turn += float(int(run.get("first_combat_turn", 0)))

		var raw_surv: Variant = run.get("survivors_by_faction", {})
		if raw_surv is Dictionary:
			var surv_dict: Dictionary = raw_surv as Dictionary
			for key: Variant in surv_dict.keys():
				var f: String = String(key)
				if not survivor_sums.has(f):
					survivor_sums[f] = 0
					survivor_keys.append(f)
				survivor_sums[f] = int(survivor_sums[f]) + int(surv_dict[key])

		var raw_anoms: Variant = run.get("anomalies", [])
		if raw_anoms is Array:
			for raw_a: Variant in (raw_anoms as Array):
				var a_text: String = String(raw_a)
				anomaly_counts[a_text] = int(anomaly_counts.get(a_text, 0)) + 1

		var raw_errors: Variant = run.get("errors", [])
		if raw_errors is Array:
			for raw_e: Variant in (raw_errors as Array):
				var e_text: String = String(raw_e)
				if not error_messages.has(e_text):
					error_messages.append(e_text)

		var final_text: String = String(run.get("objective_summary_final", ""))
		if not unique_final_summaries.has(final_text):
			unique_final_summaries.append(final_text)
		objective_summary_strings.append("seed %d: %s => %s" % [
			int(run.get("seed", 0)),
			String(run.get("objective_summary_initial", "")),
			final_text,
		])

	var denom: float = float(maxi(1, seeds_run))
	var avg_turns: float = _round2(_avg(turns_all))
	var median_turns: float = _round2(_median(turns_all))
	var avg_win_turns: float = _round2(_avg(turns_wins))
	var win_rate: float = _round4(float(wins) / denom)
	var loss_rate: float = _round4(float(losses) / denom)
	var timeout_rate: float = _round4(float(timeouts) / denom)
	var stalemate_rate: float = _round4(float(stalemate_runs) / denom)

	var avg_survivors: Dictionary = {}
	for f: String in survivor_keys:
		avg_survivors[f] = _round2(float(int(survivor_sums[f])) / denom)

	var layout_anomalies: Array[String] = []
	var raw_layout: Variant = layout_info.get("anomalies", [])
	if raw_layout is Array:
		for raw_la: Variant in (raw_layout as Array):
			var la_text: String = String(raw_la)
			if not layout_anomalies.has(la_text):
				layout_anomalies.append(la_text)

	var run_anomalies: Array[String] = []
	var anomaly_entries: Array[Dictionary] = []
	for key: Variant in anomaly_counts.keys():
		anomaly_entries.append({"text": String(key), "count": int(anomaly_counts[key])})
	anomaly_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["count"]) != int(b["count"]):
			return int(a["count"]) > int(b["count"])
		return String(a["text"]) < String(b["text"])
	)
	for entry: Dictionary in anomaly_entries:
		run_anomalies.append("%s (x%d run(s))" % [String(entry["text"]), int(entry["count"])])

	var merged_anomalies: Array[String] = []
	for la: String in layout_anomalies:
		merged_anomalies.append("layout: %s" % la)
	for ra: String in run_anomalies:
		merged_anomalies.append(ra)

	var obj_type: String = String(map_def.objective.get("type", "rout"))
	var obj_label: String = String(map_def.objective.get("label", ""))
	var factions_copy: Array[String] = []
	for f: String in map_def.factions:
		factions_copy.append(f)

	var planned_reinf: Dictionary = _build_planned_reinforcements(map_def)

	return {
		"map_id": map_def.id,
		"name": map_def.name,
		"width": map_def.width,
		"height": map_def.height,
		"dimensions": "%dx%d" % [map_def.width, map_def.height],
		"fog_of_war": _is_fog_map(map_def),
		"factions": factions_copy,
		"objective_type": obj_type,
		"objective_label": obj_label,
		"objective_summary_initial": String(runs[0].get("objective_summary_initial", "")) if not runs.is_empty() else "",
		"objective_summary_final_samples": unique_final_summaries,
		"objective_summaries": objective_summary_strings,
		"initial_units": initial_units,
		"initial_roster": _build_roster(map_def),
		"layout_min_hostile_distance": int(layout_info.get("min_hostile_distance", -1)),
		"layout_anomalies": layout_anomalies,
		"seeds_requested": seeds_requested,
		"seeds_run": seeds_run,
		"wins": wins,
		"player_wins": player_wins,
		"ally_wins": ally_wins,
		"losses": losses,
		"timeouts": timeouts,
		"error_outcomes": error_outcomes,
		"win_rate": win_rate,
		"loss_rate": loss_rate,
		"timeout_rate": timeout_rate,
		"stalemate_rate": stalemate_rate,
		"zero_win": wins == 0,
		"avg_turns": avg_turns,
		"median_turns": median_turns,
		"avg_win_turns": avg_win_turns,
		"avg_survivors_by_faction": avg_survivors,
		"objective_completed_runs": objective_completed_runs,
		"objective_completed_rate": _round4(float(objective_completed_runs) / denom),
		"objective_mismatch_runs": objective_mismatch_runs,
		"instant_end_runs": instant_end_runs,
		"stalemate_runs": stalemate_runs,
		"all_hostiles_alive_runs": all_hostiles_alive_runs,
		"reinforcements_planned": planned_reinf,
		"reinforcements": {
			"triggered_events_total": total_reinf_events,
			"spawned_units_total": total_reinf_units,
			"runs_with_reinforcements": runs_with_reinf,
			"avg_events_per_run": _round2(float(total_reinf_events) / denom),
		},
		"combat": {
			"runs_with_combat": runs_with_combat,
			"avg_combat_rounds": _round2(sum_combat_rounds / denom),
			"avg_strikes": _round2(sum_strikes / denom),
			"avg_defeats": _round2(sum_defeats / denom),
			"avg_first_combat_turn": _round2(
				sum_first_combat_turn / float(maxi(1, runs_with_combat))
			) if runs_with_combat > 0 else 0.0,
		},
		"total_commands": total_commands,
		"avg_commands": _round2(float(total_commands) / denom),
		"total_failed_commands": total_failed_commands,
		"runs_with_errors": runs_with_errors,
		"errors": error_messages,
		"run_anomalies": run_anomalies,
		"anomalies": merged_anomalies,
		"runs": runs,
	}


func _avg(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total: float = 0.0
	for v: float in values:
		total += v
	return total / float(values.size())


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted_vals: Array[float] = values.duplicate()
	sorted_vals.sort()
	var n: int = sorted_vals.size()
	var mid: int = floori(float(n) / 2.0)
	if n % 2 == 1:
		return sorted_vals[mid]
	return (sorted_vals[mid - 1] + sorted_vals[mid]) * 0.5


func _round2(value: float) -> float:
	return snappedf(value, 0.01)


func _round4(value: float) -> float:
	return snappedf(value, 0.0001)


# ==============================================================================
# Output
# ==============================================================================

func _write_json(out_path: String, data: Dictionary) -> bool:
	var abs_path: String = out_path
	if out_path.begins_with("res://") or out_path.begins_with("user://"):
		abs_path = ProjectSettings.globalize_path(out_path)
	var dir_path: String = abs_path.get_base_dir()
	if dir_path != "":
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
		if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
			printerr("[playtest_sim] Could not create output directory '%s' (err=%d)." % [dir_path, mk_err])
	var file: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if file == null:
		printerr("[playtest_sim] Failed to open '%s' for writing (err=%d)." % [
			abs_path, FileAccess.get_open_error()
		])
		return false
	file.store_string(JSON.stringify(data, "\t", true))
	file.close()
	return true


func _counts_to_text(counts: Dictionary) -> String:
	var keys: Array[String] = []
	for key: Variant in counts.keys():
		keys.append(String(key))
	keys.sort()
	var parts: Array[String] = []
	for key2: String in keys:
		parts.append("%s=%d" % [key2, int(counts[key2])])
	return " ".join(parts)


func _survivor_col(map_res: Dictionary, faction: String) -> String:
	var initial: Dictionary = {}
	var raw_initial: Variant = map_res.get("initial_units", {})
	if raw_initial is Dictionary:
		initial = raw_initial as Dictionary
	var planned_by_faction: Dictionary = {}
	var raw_reinf: Variant = map_res.get("reinforcements_planned", {})
	if raw_reinf is Dictionary:
		var raw_by: Variant = (raw_reinf as Dictionary).get("planned_spawns_by_faction", {})
		if raw_by is Dictionary:
			planned_by_faction = raw_by as Dictionary
	var fielded: int = int(initial.get(faction, 0)) + int(planned_by_faction.get(faction, 0))
	if fielded <= 0:
		return "-"
	var avg_surv: Dictionary = {}
	var raw_avg: Variant = map_res.get("avg_survivors_by_faction", {})
	if raw_avg is Dictionary:
		avg_surv = raw_avg as Dictionary
	var avg_val: float = float(avg_surv.get(faction, 0.0))
	return "%.1f/%d" % [avg_val, fielded]


func _print_table(summary: Dictionary, out_path: String, write_ok: bool, elapsed_ms: int) -> void:
	var config: Dictionary = summary.get("config", {}) as Dictionary
	var totals: Dictionary = summary.get("totals", {}) as Dictionary
	var raw_maps: Variant = summary.get("maps", [])
	var maps: Array = raw_maps as Array if raw_maps is Array else []

	print("")
	print("=== Playtest Simulation Summary (seeds=%d, max_turns=%d, policy=%s) ===" % [
		int(config.get("seeds", 0)), int(config.get("max_turns", 0)), String(config.get("policy", ""))
	])
	print("%-20s %-12s %-8s %6s %6s %6s %6s %6s %7s %7s %7s %6s %4s" % [
		"Map", "Objective", "W/L/TO", "Win%", "Loss%", "TO%", "AvgT", "MedT", "SurvP", "SurvA", "SurvE", "Reinf", "Err"
	])
	for raw_map: Variant in maps:
		if not (raw_map is Dictionary):
			continue
		var m: Dictionary = raw_map as Dictionary
		var wlto: String = "%d/%d/%d" % [
			int(m.get("wins", 0)), int(m.get("losses", 0)), int(m.get("timeouts", 0))
		]
		var reinf: Dictionary = m.get("reinforcements", {}) as Dictionary
		print("%-20s %-12s %-8s %6.1f %6.1f %6.1f %6.1f %6.1f %7s %7s %7s %6d %4d" % [
			String(m.get("map_id", "")),
			String(m.get("objective_type", "")),
			wlto,
			float(m.get("win_rate", 0.0)) * 100.0,
			float(m.get("loss_rate", 0.0)) * 100.0,
			float(m.get("timeout_rate", 0.0)) * 100.0,
			float(m.get("avg_turns", 0.0)),
			float(m.get("median_turns", 0.0)),
			_survivor_col(m, "player"),
			_survivor_col(m, "ally"),
			_survivor_col(m, "enemy"),
			int(reinf.get("triggered_events_total", 0)),
			int(m.get("total_failed_commands", 0)),
		])
	print("Legend: W/L/TO = win/loss/timeout counts; SurvP/A/E = avg survivors / total fielded (initial + planned reinforcements); Reinf = total reinforcement events triggered across all runs; Err = failed commands.")

	print("")
	print("Map notes (objective summaries & anomalies):")
	for raw_map2: Variant in maps:
		if not (raw_map2 is Dictionary):
			continue
		var m2: Dictionary = raw_map2 as Dictionary
		print("- %s (%s): %s" % [
			String(m2.get("map_id", "")),
			String(m2.get("name", "")),
			String(m2.get("objective_summary_initial", "")),
		])
		var raw_samples: Variant = m2.get("objective_summary_final_samples", [])
		if raw_samples is Array:
			for raw_s: Variant in (raw_samples as Array):
				print("    final: %s" % String(raw_s))
		var raw_anoms: Variant = m2.get("anomalies", [])
		if raw_anoms is Array:
			for raw_a: Variant in (raw_anoms as Array):
				print("    [signal] %s" % String(raw_a))

	print("")
	print("Totals: maps=%d runs=%d wins=%d losses=%d timeouts=%d failed_commands=%d elapsed=%.2fs" % [
		int(totals.get("maps_simulated", 0)),
		int(totals.get("runs", 0)),
		int(totals.get("wins", 0)),
		int(totals.get("losses", 0)),
		int(totals.get("timeouts", 0)),
		int(totals.get("failed_commands", 0)),
		float(elapsed_ms) / 1000.0,
	])
	if write_ok:
		print("[playtest_sim] JSON written to %s" % out_path)
	else:
		printerr("[playtest_sim] Failed to write JSON to %s" % out_path)
