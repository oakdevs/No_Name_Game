extends RefCounted
## Headless battle fuzzing, invariant verification, rollback fidelity,
## and SaveManager replay determinism integration test suite.

const MAP_SEEDS: Dictionary = {
	"demo_skirmish": 10101,
	"ember_vale": 50505,
	"desert_canyon": 20202,
	"highland_fortress": 30303,
	"border_citadel": 40404,
}
const MAX_FUZZ_TURNS: int = 12
const MAX_FUZZ_COMMANDS_PER_MAP: int = 600
const TEMP_REPLAY_PATH: String = "user://test_fuzz_replay.json"


func run_tests(t: TestContext) -> void:
	_cleanup_file(TEMP_REPLAY_PATH)

	t.run_case("fuzz_all_maps_invariants", func() -> void:
		_test_fuzz_all_maps_invariants(t)
	)
	t.run_case("mid_battle_rollback_and_replay_equivalence", func() -> void:
		_test_mid_battle_rollback_and_replay_equivalence(t)
	)
	t.run_case("full_replay_log_determinism_via_save_manager", func() -> void:
		_test_full_replay_log_determinism_via_save_manager(t)
	)
	t.run_case("change_class_command_and_rollback", func() -> void:
		_test_change_class_command_and_rollback(t)
	)

	_cleanup_file(TEMP_REPLAY_PATH)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must load all packs with 0 errors")
	var manifests: Array[ManifestDef] = reg.get_manifests()
	t.assert_gte(float(manifests.size()), 1.0, "Base data pack should be loaded")
	if not manifests.is_empty():
		t.assert_eq(manifests[0].id, "base", "Base pack should load first")
	for manifest: ManifestDef in manifests:
		t.assert_true(manifest.id != "", "Every loaded manifest must have a non-empty id")
	return reg


func _cleanup_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		var abs_path: String = ProjectSettings.globalize_path(user_path)
		DirAccess.remove_absolute(abs_path)


func _pop_next_ai_command(
	state: BattleState,
	pending_queue: Array[BattleCommand]
) -> BattleCommand:
	if state == null or state.battle_over:
		return null

	if not pending_queue.is_empty():
		var queued: BattleCommand = pending_queue[0]
		pending_queue.remove_at(0)
		return queued

	var active_faction: String = state.get_current_faction()
	if active_faction == "":
		return null

	var next_actor: UnitInstance = null
	for unit: UnitInstance in state.get_faction_units(active_faction, true):
		if state.can_unit_act(unit.unit_id):
			next_actor = unit
			break

	if next_actor == null:
		return BattleCommand.end_phase()

	var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, next_actor.unit_id)
	if plan.is_empty():
		return BattleCommand.wait(next_actor.unit_id)

	var first: BattleCommand = plan[0]
	for i: int in range(1, plan.size()):
		pending_queue.append(plan[i])
	return first


func _assert_state_invariants(
	t: TestContext,
	state: BattleState,
	reg: DataRegistry,
	context_label: String
) -> bool:
	var ruleset: RulesetDef = reg.get_ruleset()
	var bag_cap: int = ruleset.bag_capacity if ruleset != null else 6
	var occupied: Dictionary = {}
	var all_ok: bool = true

	for unit: UnitInstance in state.get_all_units(false):
		if unit.bag.size() > bag_cap:
			all_ok = false
			t.assert_lte(
				float(unit.bag.size()),
				float(bag_cap),
				"%s: unit '%s' bag size %d exceeds capacity %d" % [
					context_label, unit.unit_id, unit.bag.size(), bag_cap
				]
			)

		if unit.alive:
			var max_hp: int = unit.get_max_hp(reg)
			if unit.hp <= 0 or unit.hp > max_hp:
				all_ok = false
				t.assert_true(
					unit.hp > 0 and unit.hp <= max_hp,
					"%s: living unit '%s' has out-of-range hp=%d (max=%d)" % [
						context_label, unit.unit_id, unit.hp, max_hp
					]
				)

			if occupied.has(unit.pos):
				all_ok = false
				t.assert_false(
					occupied.has(unit.pos),
					"%s: tile %s occupied by both '%s' and '%s'" % [
						context_label, str(unit.pos), String(occupied[unit.pos]), unit.unit_id
					]
				)
			else:
				occupied[unit.pos] = unit.unit_id

			var in_bounds: bool = state.grid.is_in_bounds(unit.pos)
			if not in_bounds:
				all_ok = false
				t.assert_true(
					in_bounds,
					"%s: living unit '%s' at %s is out of bounds" % [
						context_label, unit.unit_id, str(unit.pos)
					]
				)
			else:
				var move_type: String = unit.get_movement_type(reg)
				var move_cost: int = state.grid.get_move_cost(unit.pos, move_type)
				if move_cost < 0:
					all_ok = false
					t.assert_gte(
						float(move_cost),
						0.0,
						"%s: living unit '%s' (%s) stands on impassable tile %s ('%s')" % [
							context_label,
							unit.unit_id,
							move_type,
							str(unit.pos),
							state.grid.get_terrain_id(unit.pos),
						]
					)

			var eq_weapon: ItemInstance = unit.get_equipped_weapon()
			if eq_weapon != null and not eq_weapon.is_broken():
				var wdef: ItemDef = reg.get_item_def(eq_weapon.item_id)
				if wdef == null or not unit.can_equip_item(wdef, "weapon", reg):
					all_ok = false
					t.assert_true(
						false,
						"%s: living unit '%s' (class '%s') holds incompatible weapon '%s'" % [
							context_label, unit.unit_id, unit.active_class_id, eq_weapon.item_id
						]
					)
		else:
			if unit.hp != 0:
				all_ok = false
				t.assert_eq(
					unit.hp,
					0,
					"%s: defeated unit '%s' should have hp == 0, got %d" % [
						context_label, unit.unit_id, unit.hp
					]
				)

	if all_ok:
		# Record one aggregate pass per invariant check step to keep assertion counts meaningful.
		t.assert_true(true)
	return all_ok


func _test_fuzz_all_maps_invariants(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var map_ids: PackedStringArray = reg.list_ids("maps")
	t.assert_gt(float(map_ids.size()), 0.0, "At least one map should load from base/mod packs")

	for map_index: int in range(map_ids.size()):
		var map_id: String = map_ids[map_index]
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def, "Map '%s' must exist in DataRegistry" % map_id)
		if map_def == null:
			continue

		var rng_seed: int = int(MAP_SEEDS.get(map_id, 1337 + map_index * 7919))
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, rng_seed)

		_assert_state_invariants(t, state, reg, "%s(seed=%d) initial" % [map_id, rng_seed])

		var pending_queue: Array[BattleCommand] = []
		var commands_executed: int = 0
		var combat_strikes: int = 0
		var friendly_fire_violations: int = 0
		var factions_acted: Dictionary = {}

		while not state.battle_over and state.get_turn_number() <= MAX_FUZZ_TURNS and commands_executed < MAX_FUZZ_COMMANDS_PER_MAP:
			var cmd: BattleCommand = _pop_next_ai_command(state, pending_queue)
			if cmd == null:
				break

			var step_ctx: String = "%s(seed=%d) step=%d turn=%d faction=%s cmd=%s(%s)" % [
				map_id,
				rng_seed,
				commands_executed + 1,
				state.get_turn_number(),
				state.get_current_faction(),
				cmd.type,
				cmd.actor_id,
			]

			# Track faction participation and forbid allied attack commands.
			if cmd.actor_id != "":
				var pre_actor: UnitInstance = state.get_unit(cmd.actor_id)
				if pre_actor != null:
					factions_acted[pre_actor.faction] = true
					if cmd.type == "attack":
						var pre_target: UnitInstance = state.get_unit(String(cmd.payload.get("target_id", "")))
						if pre_target != null and not BattleState.are_factions_hostile(pre_actor.faction, pre_target.faction):
							friendly_fire_violations += 1
							t.assert_true(
								false,
								"%s: allied attack issued (%s '%s' -> %s '%s')" % [
									step_ctx,
									pre_actor.faction,
									pre_actor.unit_id,
									pre_target.faction,
									pre_target.unit_id,
								]
							)

			var res: Dictionary = state.execute(cmd)
			var ok: bool = bool(res.get("ok", false))
			if not ok:
				t.assert_true(
					false,
					"%s: AI command failed execution: %s" % [step_ctx, String(res.get("error", ""))]
				)
				break

			commands_executed += 1

			# Inspect all emitted events for combat strikes and alliance safety.
			var events: Array[Dictionary] = res.get("events", []) as Array[Dictionary]
			for ev: Dictionary in events:
				var ev_type: String = String(ev.get("type", ""))
				if ev_type == "combat_started" or ev_type == "combat_strike":
					var atk_id: String = String(ev.get("attacker_id", ""))
					var def_id: String = String(ev.get("defender_id", ""))
					var atk_u: UnitInstance = state.get_unit(atk_id)
					var def_u: UnitInstance = state.get_unit(def_id)
					if atk_u != null and def_u != null:
						var hostile: bool = BattleState.are_factions_hostile(atk_u.faction, def_u.faction)
						if not hostile:
							friendly_fire_violations += 1
							t.assert_true(
								false,
								"%s: %s between allied units (%s '%s' -> %s '%s')" % [
									step_ctx,
									ev_type,
									atk_u.faction,
									atk_id,
									def_u.faction,
									def_id,
								]
							)
				if ev_type == "combat_strike":
					combat_strikes += 1

			_assert_state_invariants(t, state, reg, step_ctx)

		t.assert_gt(
			float(commands_executed),
			0.0,
			"%s: AI simulation must execute commands" % map_id
		)
		t.assert_lt(
			float(commands_executed),
			float(MAX_FUZZ_COMMANDS_PER_MAP),
			"%s: simulation hit safety command cap (%d) without completing 12 turns or ending" % [
				map_id, MAX_FUZZ_COMMANDS_PER_MAP
			]
		)
		t.assert_gt(
			float(combat_strikes),
			0.0,
			"%s: expected at least one combat_strike event during AI-vs-AI battle" % map_id
		)
		t.assert_eq(
			friendly_fire_violations,
			0,
			"%s: zero friendly-fire / player-ally attacks permitted" % map_id
		)
		t.assert_eq(
			state.command_log.size(),
			commands_executed,
			"%s: command_log size must equal executed command count" % map_id
		)
		t.assert_eq(
			state.get_undo_depth(),
			commands_executed,
			"%s: undo depth must equal executed command count" % map_id
		)
		if state.battle_over:
			_assert_battle_end_objective_invariants(t, state, map_def, map_id)
		if map_id == "border_citadel":
			t.assert_true(
				factions_acted.has("player") and factions_acted.has("ally") and factions_acted.has("enemy"),
				"border_citadel: all 3 factions (player, ally, enemy) should take actions, saw %s" % str(factions_acted.keys())
			)


func _assert_battle_end_objective_invariants(
	t: TestContext,
	state: BattleState,
	map_def: MapDef,
	map_id: String
) -> void:
	var winner: String = state.winner_faction
	t.assert_true(
		winner == "player" or winner == "ally" or winner == "enemy",
		"%s: ended battle must declare valid winner_faction, got '%s'" % [map_id, winner]
	)
	var summary: Dictionary = state.get_objective_summary()
	if winner == "enemy":
		t.assert_false(
			bool(summary.get("completed", true)),
			"%s: enemy victory must not mark player objective completed" % map_id
		)
		var has_players: bool = not state.get_faction_units("player", false).is_empty()
		if has_players:
			t.assert_eq(
				state.get_faction_units("player", true).size(),
				0,
				"%s: defeated player faction must have 0 living units" % map_id
			)
		else:
			t.assert_eq(
				state.get_faction_units("ally", true).size(),
				0,
				"%s: defeated ally faction must have 0 living units" % map_id
			)
		return

	t.assert_true(
		bool(summary.get("completed", false)),
		"%s: objective summary must be completed on player/ally victory" % map_id
	)
	var objective: Dictionary = map_def.objective if map_def != null else {}
	var obj_type: String = String(objective.get("type", "rout"))
	match obj_type:
		"defeat_boss":
			var boss_id: String = String(objective.get("boss_id", ""))
			var boss: UnitInstance = state.get_unit(boss_id)
			t.assert_not_null(boss, "%s: boss '%s' must exist" % [map_id, boss_id])
			if boss != null:
				t.assert_false(
					boss.alive,
					"%s: defeat_boss victory requires boss '%s' to be defeated" % [map_id, boss_id]
				)
		"survive_turns":
			var required_turns: int = int(objective.get("turns", 0))
			t.assert_gt(
				float(state.get_turn_number()),
				float(required_turns),
				"%s: survive_turns victory requires turn > %d" % [map_id, required_turns]
			)
		"seize":
			var tile: Vector2i = Vector2i(
				int(objective.get("tile_x", -1)),
				int(objective.get("tile_y", -1))
			)
			var secured: bool = false
			for unit: UnitInstance in state.get_all_units(true):
				if unit.pos == tile and BattleState.are_factions_allied(unit.faction, "player"):
					secured = true
					break
			t.assert_true(
				secured,
				"%s: seize victory requires a living allied unit on %s" % [map_id, str(tile)]
			)
		_:
			var living_hostiles: int = 0
			for unit: UnitInstance in state.get_all_units(true):
				if BattleState.are_factions_hostile(unit.faction, "player"):
					living_hostiles += 1
			t.assert_eq(
				living_hostiles,
				0,
				"%s: rout victory requires 0 living hostile units" % map_id
			)


func _test_mid_battle_rollback_and_replay_equivalence(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "border_citadel", 90210)

	var pending_queue: Array[BattleCommand] = []

	# Execute first 10 AI commands on border_citadel (seed 90210).
	for step: int in range(10):
		t.assert_false(state.battle_over, "border_citadel should still be active before step %d" % (step + 1))
		var cmd: BattleCommand = _pop_next_ai_command(state, pending_queue)
		t.assert_not_null(cmd, "Expected valid AI command at step %d" % (step + 1))
		var res: Dictionary = state.execute(cmd)
		t.assert_true(
			bool(res.get("ok", false)),
			"Step %d command %s(%s) must succeed: %s" % [
				step + 1, cmd.type, cmd.actor_id, String(res.get("error", ""))
			]
		)

	t.assert_eq(state.command_log.size(), 10, "Command log should contain 10 commands at checkpoint")
	t.assert_eq(state.get_undo_depth(), 10, "Undo stack depth should be 10 at checkpoint")

	var snap_10_json: String = _sim_snapshot_json(state)

	# Execute 5 more commands and store their serialized forms for exact replay.
	var replay_five: Array[Dictionary] = []
	for offset: int in range(5):
		t.assert_false(state.battle_over, "border_citadel should still be active before step %d" % (11 + offset))
		var cmd: BattleCommand = _pop_next_ai_command(state, pending_queue)
		t.assert_not_null(cmd, "Expected valid AI command at step %d" % (11 + offset))
		replay_five.append(cmd.serialize())
		var res: Dictionary = state.execute(cmd)
		t.assert_true(
			bool(res.get("ok", false)),
			"Step %d command %s(%s) must succeed: %s" % [
				11 + offset, cmd.type, cmd.actor_id, String(res.get("error", ""))
			]
		)

	t.assert_eq(state.command_log.size(), 15, "Command log should contain 15 commands before rollback")
	var snap_a_json: String = _sim_snapshot_json(state)
	var rng_a: Dictionary = state.rng.serialize()
	var units_a: Dictionary = _capture_unit_fidelity_map(state)

	# Rollback 5 steps and verify exact equivalence to step-10 checkpoint.
	var rb: Dictionary = state.rollback(5)
	t.assert_true(bool(rb.get("ok", false)), "rollback(5) must succeed")
	t.assert_eq(state.get_undo_depth(), 10, "Undo stack depth must return to 10 after rollback(5)")
	t.assert_eq(state.command_log.size(), 10, "Command log must return to 10 entries after rollback(5)")
	t.assert_eq(
		_sim_snapshot_json(state),
		snap_10_json,
		"State after rollback(5) must be bit-for-bit identical to step-10 snapshot"
	)

	# Re-execute the exact same 5 commands.
	for i: int in range(replay_five.size()):
		var cmd: BattleCommand = BattleCommand.deserialize(replay_five[i])
		var res: Dictionary = state.execute(cmd)
		t.assert_true(
			bool(res.get("ok", false)),
			"Re-executed command %d (%s) must succeed: %s" % [
				i + 1, cmd.type, String(res.get("error", ""))
			]
		)

	var snap_b_json: String = _sim_snapshot_json(state)
	var rng_b: Dictionary = state.rng.serialize()
	var units_b: Dictionary = _capture_unit_fidelity_map(state)

	t.assert_eq(snap_b_json, snap_a_json, "Final snapshot B after rollback + replay must match snapshot A bit-for-bit")
	t.assert_eq(rng_b, rng_a, "Exact RNG seed and internal state must match after rollback + replay")
	t.assert_eq(
		JSON.stringify(units_b),
		JSON.stringify(units_a),
		"Every unit's HP, position, and weapon/bag durability must match identically"
	)

	# Also advance until at least one combat_strike occurs (if none happened in steps 11..15)
	# and verify rollback(1) + re-execute across a live RNG-consuming combat command!
	var combat_checked: bool = false
	var guard_steps: int = 0
	while not combat_checked and not state.battle_over and guard_steps < 120:
		var cmd: BattleCommand = _pop_next_ai_command(state, pending_queue)
		if cmd == null:
			break
		var pre_combat_json: String = JSON.stringify(state.serialize_snapshot())
		var cmd_ser: Dictionary = cmd.serialize()
		var res: Dictionary = state.execute(cmd)
		t.assert_true(bool(res.get("ok", false)), "Follow-up AI command must succeed")
		guard_steps += 1

		var has_strike: bool = false
		for ev: Dictionary in (res.get("events", []) as Array[Dictionary]):
			if String(ev.get("type", "")) == "combat_strike":
				has_strike = true
				break

		if has_strike:
			var post_a_json: String = JSON.stringify(state.serialize_snapshot())
			var post_a_rng: Dictionary = state.rng.serialize()
			var rb_combat: Dictionary = state.rollback(1)
			t.assert_true(bool(rb_combat.get("ok", false)), "rollback(1) across combat command must succeed")
			t.assert_eq(
				JSON.stringify(state.serialize_snapshot()),
				pre_combat_json,
				"State rolled back across combat must restore pre-combat RNG, HP, and weapon durability"
			)
			var re_res: Dictionary = state.execute(BattleCommand.deserialize(cmd_ser))
			t.assert_true(bool(re_res.get("ok", false)), "Re-executing combat command must succeed")
			t.assert_eq(
				JSON.stringify(state.serialize_snapshot()),
				post_a_json,
				"Re-executed combat command must reproduce bit-for-bit identical post-combat snapshot"
			)
			t.assert_eq(
				state.rng.serialize(),
				post_a_rng,
				"Re-executed combat command must reproduce identical post-combat RNG state"
			)
			combat_checked = true

	t.assert_true(combat_checked, "Expected to verify rollback + replay across at least one RNG-consuming combat strike")


func _sim_snapshot_json(state: BattleState) -> String:
	var snap: Dictionary = state.serialize_snapshot()
	snap.erase("used_rollback")
	return JSON.stringify(snap)


func _capture_unit_fidelity_map(state: BattleState) -> Dictionary:
	var out: Dictionary = {}
	for unit: UnitInstance in state.get_all_units(false):
		var weapon: ItemInstance = unit.get_equipped_weapon()
		var bag_summary: Array[Dictionary] = []
		for item: ItemInstance in unit.bag:
			bag_summary.append({
				"id": item.item_id,
				"uses": item.uses,
			})
		out[unit.unit_id] = {
			"hp": unit.hp,
			"alive": unit.alive,
			"pos": [unit.pos.x, unit.pos.y],
			"has_acted": unit.has_acted,
			"has_moved": unit.has_moved,
			"weapon_id": weapon.item_id if weapon != null else "",
			"weapon_uses": weapon.uses if weapon != null else -1,
			"bag": bag_summary,
		}
	return out


func _test_full_replay_log_determinism_via_save_manager(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var replay_seed: int = 777777
	var orig: BattleState = BattleState.new()
	orig.setup(reg, "highland_fortress", replay_seed)

	var pending_queue: Array[BattleCommand] = []
	var executed: int = 0
	while executed < 25 and not orig.battle_over:
		var cmd: BattleCommand = _pop_next_ai_command(orig, pending_queue)
		t.assert_not_null(cmd, "Expected AI command %d on highland_fortress" % (executed + 1))
		if cmd == null:
			break
		var res: Dictionary = orig.execute(cmd)
		t.assert_true(
			bool(res.get("ok", false)),
			"highland_fortress command %d (%s) must succeed: %s" % [
				executed + 1, cmd.type, String(res.get("error", ""))
			]
		)
		executed += 1

	t.assert_eq(executed, 25, "Should execute exactly 25 AI commands on highland_fortress")
	t.assert_eq(orig.command_log.size(), 25, "orig.command_log should have 25 entries")

	var save_err: Error = SaveManager.save_replay(orig.map_id, replay_seed, orig.command_log, TEMP_REPLAY_PATH)
	t.assert_eq(save_err, OK, "SaveManager.save_replay should return OK")
	t.assert_true(FileAccess.file_exists(TEMP_REPLAY_PATH), "Replay file should exist on disk")

	var loaded: Dictionary = SaveManager.load_replay(TEMP_REPLAY_PATH)
	t.assert_true(bool(loaded.get("ok", false)), "SaveManager.load_replay should succeed: %s" % String(loaded.get("error", "")))
	t.assert_eq(String(loaded.get("map_id", "")), "highland_fortress")
	t.assert_eq(int(loaded.get("rng_seed", 0)), replay_seed)

	var loaded_commands: Array[Dictionary] = loaded.get("commands", []) as Array[Dictionary]
	t.assert_eq(loaded_commands.size(), 25, "Loaded replay should contain all 25 commands")

	var fresh: BattleState = BattleState.new()
	fresh.setup(reg, String(loaded["map_id"]), int(loaded["rng_seed"]))

	for i: int in range(loaded_commands.size()):
		var cmd: BattleCommand = BattleCommand.deserialize(loaded_commands[i])
		var res: Dictionary = fresh.execute(cmd)
		t.assert_true(
			bool(res.get("ok", false)),
			"Fresh replay command %d (%s) must succeed: %s" % [
				i + 1, cmd.type, String(res.get("error", ""))
			]
		)

	t.assert_eq(fresh.get_turn_number(), orig.get_turn_number(), "Replayed turn number must match")
	t.assert_eq(fresh.get_current_faction(), orig.get_current_faction(), "Replayed active faction must match")
	t.assert_eq(fresh.rng.serialize(), orig.rng.serialize(), "Replayed RNG seed and state must match")
	t.assert_eq(
		JSON.stringify(fresh.serialize_snapshot()),
		JSON.stringify(orig.serialize_snapshot()),
		"Fresh BattleState replayed from SaveManager log must match original snapshot bit-for-bit"
	)

	_cleanup_file(TEMP_REPLAY_PATH)
	t.assert_false(FileAccess.file_exists(TEMP_REPLAY_PATH), "Temporary replay file should be deleted cleanly")


func _test_change_class_command_and_rollback(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)

	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 (Rowan) must exist on demo_skirmish")
	t.assert_eq(rowan.active_class_id, "vanguard")
	t.assert_eq(rowan.get_movement_type(reg), "infantry")

	var orig_stats: Dictionary = rowan.get_effective_stats(reg).duplicate(true)
	var orig_hp: int = rowan.hp
	var orig_max_hp: int = rowan.get_max_hp(reg)
	var orig_unit_json: String = JSON.stringify(rowan.serialize())
	var orig_snap_json: String = _sim_snapshot_json(state)
	var depth_before: int = state.get_undo_depth()

	# 1. Valid class change: vanguard -> cavalier (also verify command JSON round-trip)
	var cc_cmd_raw: BattleCommand = BattleCommand.change_class("player_1", "cavalier")
	var cc_cmd_parsed: Variant = JSON.parse_string(JSON.stringify(cc_cmd_raw.serialize()))
	t.assert_true(cc_cmd_parsed is Dictionary, "Serialized change_class command must be valid JSON")
	var cc_cmd: BattleCommand = BattleCommand.deserialize(cc_cmd_parsed as Dictionary)
	t.assert_eq(cc_cmd.type, "change_class")
	t.assert_eq(cc_cmd.actor_id, "player_1")
	t.assert_eq(String(cc_cmd.payload.get("class_id", "")), "cavalier")

	var cc_res: Dictionary = state.execute(cc_cmd)
	t.assert_true(bool(cc_res.get("ok", false)), "change_class(player_1, cavalier) must succeed")
	t.assert_eq(state.get_undo_depth(), depth_before + 1, "Valid change_class should push 1 undo snapshot")

	rowan = state.get_unit("player_1")
	t.assert_eq(rowan.active_class_id, "cavalier")
	t.assert_eq(rowan.get_movement_type(reg), "cavalry")
	t.assert_eq(rowan.get_stat("mov", reg), 7, "Cavalier mov should update to 7 (was 5)")
	t.assert_eq(rowan.get_max_hp(reg), orig_max_hp - 2, "Cavalier max HP should update to 24 (was 26)")
	t.assert_eq(rowan.hp, rowan.get_max_hp(reg), "HP should clamp to new lower max HP on class change")
	t.assert_ne(
		JSON.stringify(rowan.get_effective_stats(reg)),
		JSON.stringify(orig_stats),
		"Effective stats must update after class change"
	)

	var found_event: bool = false
	for ev: Dictionary in (cc_res.get("events", []) as Array[Dictionary]):
		if String(ev.get("type", "")) == "class_changed":
			found_event = true
			t.assert_eq(String(ev.get("unit_id", "")), "player_1")
			t.assert_eq(String(ev.get("from_class_id", "")), "vanguard")
			t.assert_eq(String(ev.get("to_class_id", "")), "cavalier")
	t.assert_true(found_event, "class_changed event must be emitted")

	# 2. Rollback 1 step -> verify complete round-trip restoration
	var rb_res: Dictionary = state.rollback(1)
	t.assert_true(bool(rb_res.get("ok", false)), "rollback(1) after change_class must succeed")
	t.assert_eq(state.get_undo_depth(), depth_before)

	rowan = state.get_unit("player_1")
	t.assert_eq(rowan.active_class_id, "vanguard")
	t.assert_eq(rowan.get_movement_type(reg), "infantry")
	t.assert_eq(rowan.hp, orig_hp)
	t.assert_eq(rowan.get_max_hp(reg), orig_max_hp)
	t.assert_eq(
		JSON.stringify(rowan.get_effective_stats(reg)),
		JSON.stringify(orig_stats),
		"Original effective stats must be restored after rollback"
	)
	t.assert_eq(
		JSON.stringify(rowan.serialize()),
		orig_unit_json,
		"Original weapon, equipment, bag, HP, and job_xp must be restored after rollback"
	)
	t.assert_eq(
		_sim_snapshot_json(state),
		orig_snap_json,
		"Entire BattleState snapshot must match pre-change_class state after rollback"
	)

	# 3. Class change with incompatible weapon (vanguard sword -> mage tome) + rollback fidelity
	var mage_res: Dictionary = state.execute(BattleCommand.change_class("player_1", "mage"))
	t.assert_true(bool(mage_res.get("ok", false)), "change_class(player_1, mage) should succeed and stow sword")
	rowan = state.get_unit("player_1")
	t.assert_eq(rowan.active_class_id, "mage")
	t.assert_null(rowan.get_equipped_weapon(), "Incompatible iron_sword should be unequipped for mage")
	t.assert_eq(rowan.bag.size(), 3, "Incompatible iron_sword should be stowed in bag (2 -> 3)")

	var rb_mage: Dictionary = state.rollback(1)
	t.assert_true(bool(rb_mage.get("ok", false)), "rollback(1) after mage change_class must succeed")
	rowan = state.get_unit("player_1")
	t.assert_eq(rowan.active_class_id, "vanguard")
	t.assert_not_null(rowan.get_equipped_weapon(), "Equipped iron_sword must be restored after rollback")
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword")
	t.assert_eq(rowan.bag.size(), 2, "Bag size must be restored to 2 after rollback")
	t.assert_eq(JSON.stringify(rowan.serialize()), orig_unit_json)

	# 4. Invalid change_class: unknown class, same class -> fail cleanly without pushing undo snapshot
	var depth_inv: int = state.get_undo_depth()
	var log_inv: int = state.command_log.size()

	var unknown_res: Dictionary = state.execute(BattleCommand.change_class("player_1", "not_a_real_class"))
	t.assert_false(bool(unknown_res.get("ok", false)), "Unknown class_id must fail validation")
	t.assert_eq(state.get_undo_depth(), depth_inv, "Unknown class failure must not push undo snapshot")
	t.assert_eq(state.command_log.size(), log_inv, "Unknown class failure must not append command_log")

	var same_res: Dictionary = state.execute(BattleCommand.change_class("player_1", "vanguard"))
	t.assert_false(bool(same_res.get("ok", false)), "Changing to same class must fail validation")
	t.assert_eq(state.get_undo_depth(), depth_inv, "Same-class failure must not push undo snapshot")
	t.assert_eq(state.command_log.size(), log_inv, "Same-class failure must not append command_log")

	# 5. Invalid change_class on impassable terrain:
	# Move infantry archer player_2 (Lyra at (7, 12)) onto mountain tile (1, 13) over 2 turns via legal commands,
	# then attempt change_class to cavalry ("cavalier") and armored ("knight"), which cannot stand on mountain.
	var step1_path: Array[Vector2i] = state.find_move_path("player_2", Vector2i(2, 12))
	t.assert_true(step1_path.size() >= 2, "player_2 should have valid path from (7,12) to (2,12)")
	t.assert_true(bool(state.execute(BattleCommand.move("player_2", step1_path))["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]), "End turn 1 player phase")
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]), "End turn 1 enemy phase")

	var step2_path: Array[Vector2i] = state.find_move_path("player_2", Vector2i(1, 13))
	t.assert_true(step2_path.size() >= 2, "player_2 should have valid path from (2,12) onto mountain (1,13)")
	t.assert_true(bool(state.execute(BattleCommand.move("player_2", step2_path))["ok"]))
	t.assert_eq(state.grid.get_terrain_id(state.get_unit("player_2").pos), "mountain")

	var depth_mtn: int = state.get_undo_depth()
	var log_mtn: int = state.command_log.size()

	var mtn_cav_res: Dictionary = state.execute(BattleCommand.change_class("player_2", "cavalier"))
	t.assert_false(bool(mtn_cav_res.get("ok", false)), "Changing to cavalry on mountain must fail cleanly")
	t.assert_eq(state.get_undo_depth(), depth_mtn, "Impassable terrain failure (cavalier) must not push undo snapshot")
	t.assert_eq(state.command_log.size(), log_mtn, "Impassable terrain failure (cavalier) must not append command_log")
	t.assert_eq(state.get_unit("player_2").active_class_id, "archer")

	var mtn_knt_res: Dictionary = state.execute(BattleCommand.change_class("player_2", "knight"))
	t.assert_false(bool(mtn_knt_res.get("ok", false)), "Changing to armored on mountain must fail cleanly")
	t.assert_eq(state.get_undo_depth(), depth_mtn, "Impassable terrain failure (knight) must not push undo snapshot")
	t.assert_eq(state.command_log.size(), log_mtn, "Impassable terrain failure (knight) must not append command_log")
	t.assert_eq(state.get_unit("player_2").active_class_id, "archer")
