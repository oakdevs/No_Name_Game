class_name AiController
extends RefCounted
## Deterministic tactical AI decision maker.
## Reads BattleState without mutating it and emits BattleCommand sequences.
## Pure RefCounted simulation module with zero scene-tree dependencies.

const LETHAL_KILL_BONUS: float = 100.0
const SELF_HEAL_HP_THRESHOLD: float = 0.40
const HAZARD_TERRAIN_PENALTY: float = 25.0
const BAG_WEAPON_SWAP_SCORE_MARGIN: float = 1.5
const HEAL_ALLY_HP_THRESHOLD: float = 0.65
const HEAL_THREAT_PENALTY: float = 40.0
const ASSIST_THREAT_PENALTY: float = 40.0


static func decide_unit_actions(state: BattleState, unit_id: String) -> Array[BattleCommand]:
	var actions: Array[BattleCommand] = []
	if state == null or state.battle_over or not state.can_unit_act(unit_id):
		return actions

	var unit: UnitInstance = state.get_unit(unit_id)
	if unit == null or not unit.alive:
		return actions

	var hostiles: Array[UnitInstance] = _get_living_hostiles(state, unit.faction)
	var reachable_tiles: Array[Vector2i] = _get_sorted_candidate_tiles(state, unit)
	var profile: String = unit.ai_profile

	if profile == "guard" and _has_other_same_faction_unit(state, unit):
		return _decide_guard(state, unit, reachable_tiles)
	var released_guard: bool = profile == "guard"
	if released_guard:
		# Last living unit of its faction: release the guard post and behave aggressively.
		profile = "aggressive"

	var seize_tile: Vector2i = Vector2i(-1, -1)
	if BattleState.are_factions_allied(unit.faction, "player"):
		seize_tile = state.get_objective_target_tile()
	var has_valid_seize: bool = seize_tile.x >= 0 and seize_tile.y >= 0

	# Prefer stepping directly onto a reachable seize tile (immediate victory).
	if has_valid_seize and not unit.has_moved and seize_tile != unit.pos:
		if _tile_in_list(reachable_tiles, seize_tile):
			var seize_path: Array[Vector2i] = state.find_move_path(unit_id, seize_tile)
			if seize_path.size() >= 2:
				actions.append(BattleCommand.move(unit_id, seize_path))
				return actions

	if hostiles.is_empty():
		if has_valid_seize and not unit.has_moved:
			var seize_only_route: Dictionary = _pick_field_approach_route(
				state,
				unit,
				reachable_tiles,
				[seize_tile]
			)
			if bool(seize_only_route.get("found", false)):
				var seize_only_tile: Vector2i = seize_only_route["tile"] as Vector2i
				if seize_only_tile != unit.pos:
					var seize_only_path: Array[Vector2i] = state.find_move_path(unit_id, seize_only_tile)
					if seize_only_path.size() >= 2:
						actions.append(BattleCommand.move(unit_id, seize_only_path))
						actions.append(BattleCommand.wait(unit_id))
						return actions
		actions.append(BattleCommand.wait(unit_id))
		return actions

	var staff_index: int = state.find_usable_staff_bag_index(unit)
	if staff_index != -1:
		var heal_plan: Array[BattleCommand] = _build_staff_heal_plan(
			state,
			unit,
			reachable_tiles,
			staff_index
		)
		if not heal_plan.is_empty():
			var lethal_attack: Dictionary = _find_best_attack(
				state,
				unit,
				reachable_tiles,
				profile,
				true,
				not released_guard
			)
			if bool(lethal_attack.get("found", false)):
				return _build_attack_plan(
					state,
					unit,
					lethal_attack["tile"] as Vector2i,
					String(lethal_attack["target_id"]),
					int(lethal_attack.get("bag_index", -1))
				)
			return heal_plan

	var assist_skills: Array[String] = state.get_unit_assist_skills(unit_id)
	if assist_skills.has("dance"):
		var lethal_dance_attack: Dictionary = _find_best_attack(
			state,
			unit,
			reachable_tiles,
			profile,
			true,
			not released_guard
		)
		if bool(lethal_dance_attack.get("found", false)):
			return _build_attack_plan(
				state,
				unit,
				lethal_dance_attack["tile"] as Vector2i,
				String(lethal_dance_attack["target_id"]),
				int(lethal_dance_attack.get("bag_index", -1))
			)
		var dance_plan: Array[BattleCommand] = _build_dance_assist_plan(state, unit, reachable_tiles)
		if not dance_plan.is_empty():
			return dance_plan

	var best_attack: Dictionary = _find_best_attack(
		state,
		unit,
		reachable_tiles,
		profile,
		false,
		not released_guard
	)
	if bool(best_attack.get("found", false)):
		return _build_attack_plan(
			state,
			unit,
			best_attack["tile"] as Vector2i,
			String(best_attack["target_id"]),
			int(best_attack.get("bag_index", -1))
		)

	if assist_skills.has("rally"):
		var rally_plan: Array[BattleCommand] = _build_rally_assist_plan(state, unit, reachable_tiles)
		if not rally_plan.is_empty():
			return rally_plan

	var heal_index: int = _find_healing_consumable_index(state, unit)
	if heal_index >= 0 and _is_low_hp(state, unit):
		actions.append(BattleCommand.use_item(unit_id, heal_index, unit_id))
		return actions

	var terrain_plan: Array[BattleCommand] = _build_terrain_attack_plan(
		state,
		unit,
		reachable_tiles,
		hostiles,
		seize_tile
	)
	if not terrain_plan.is_empty():
		return terrain_plan

	var approach_tile: Vector2i = unit.pos
	if has_valid_seize and not unit.has_moved:
		var seize_route: Dictionary = _pick_field_approach_route(
			state,
			unit,
			reachable_tiles,
			[seize_tile]
		)
		if bool(seize_route.get("found", false)):
			approach_tile = seize_route["tile"] as Vector2i
		else:
			approach_tile = _pick_approach_tile(state, unit, reachable_tiles, hostiles)
	else:
		approach_tile = _pick_approach_tile(state, unit, reachable_tiles, hostiles)
	if approach_tile != unit.pos and not unit.has_moved:
		var move_path: Array[Vector2i] = state.find_move_path(unit_id, approach_tile)
		if move_path.size() >= 2:
			actions.append(BattleCommand.move(unit_id, move_path))

	actions.append(BattleCommand.wait(unit_id))
	return actions


static func _has_other_same_faction_unit(state: BattleState, unit: UnitInstance) -> bool:
	if state == null or unit == null:
		return false
	for other: UnitInstance in state.get_faction_units(unit.faction, true):
		if other != null and other.unit_id != unit.unit_id:
			return true
	return false


static func _tile_in_list(tiles: Array[Vector2i], target: Vector2i) -> bool:
	for tile: Vector2i in tiles:
		if tile == target:
			return true
	return false


static func _decide_guard(
	state: BattleState,
	unit: UnitInstance,
	reachable_tiles: Array[Vector2i]
) -> Array[BattleCommand]:
	var stay_tiles: Array[Vector2i] = [unit.pos]
	var best_stay: Dictionary = _find_best_attack(state, unit, stay_tiles, "guard", false)

	var step_tiles: Array[Vector2i] = []
	if not unit.has_moved:
		for tile: Vector2i in reachable_tiles:
			if tile != unit.pos and TacticalGrid.manhattan(unit.pos, tile) <= 1:
				step_tiles.append(tile)
	var best_step_kill: Dictionary = _find_best_attack(state, unit, step_tiles, "guard", true)

	var stay_found: bool = bool(best_stay.get("found", false))
	var step_found: bool = bool(best_step_kill.get("found", false))

	if stay_found and step_found:
		if float(best_step_kill["score"]) > float(best_stay["score"]):
			return _build_attack_plan(
				state,
				unit,
				best_step_kill["tile"] as Vector2i,
				String(best_step_kill["target_id"]),
				int(best_step_kill.get("bag_index", -1))
			)
		return _build_attack_plan(
			state,
			unit,
			best_stay["tile"] as Vector2i,
			String(best_stay["target_id"]),
			int(best_stay.get("bag_index", -1))
		)

	if stay_found:
		return _build_attack_plan(
			state,
			unit,
			best_stay["tile"] as Vector2i,
			String(best_stay["target_id"]),
			int(best_stay.get("bag_index", -1))
		)

	if step_found:
		return _build_attack_plan(
			state,
			unit,
			best_step_kill["tile"] as Vector2i,
			String(best_step_kill["target_id"]),
			int(best_step_kill.get("bag_index", -1))
		)

	var heal_index: int = _find_healing_consumable_index(state, unit)
	if heal_index >= 0 and _is_low_hp(state, unit):
		return [BattleCommand.use_item(unit.unit_id, heal_index, unit.unit_id)]

	var staff_index: int = state.find_usable_staff_bag_index(unit)
	if staff_index != -1:
		var guard_tiles: Array[Vector2i] = [unit.pos]
		var guard_heal: Array[BattleCommand] = _build_staff_heal_plan(
			state,
			unit,
			guard_tiles,
			staff_index
		)
		if not guard_heal.is_empty():
			return guard_heal

	var counter_swap: Array[BattleCommand] = _build_guard_ranged_counter_swap(state, unit)
	if not counter_swap.is_empty():
		return counter_swap

	return [BattleCommand.wait(unit.unit_id)]


static func _build_guard_ranged_counter_swap(
	state: BattleState,
	unit: UnitInstance
) -> Array[BattleCommand]:
	var actions: Array[BattleCommand] = []
	if state == null or state.registry == null or unit == null:
		return actions
	var equipped_inst: ItemInstance = unit.get_equipped_weapon()
	var equipped_def: ItemDef = null
	if equipped_inst != null and not equipped_inst.is_broken():
		equipped_def = state.registry.get_item_def(equipped_inst.item_id)
	if equipped_def != null and equipped_def.min_range <= 2 and equipped_def.max_range >= 2:
		return actions
	if not _has_nearby_ranged_threat(state, unit):
		return actions

	var best_idx: int = -1
	var best_melee_capable: bool = false
	for i: int in range(unit.bag.size()):
		var bag_item: ItemInstance = unit.bag[i]
		if bag_item == null or bag_item.is_broken():
			continue
		var item_def: ItemDef = state.registry.get_item_def(bag_item.item_id)
		if item_def == null or not item_def.is_weapon() or item_def.is_staff():
			continue
		if item_def.min_range > 2 or item_def.max_range < 2:
			continue
		if not unit.can_equip_item(item_def, "weapon", state.registry):
			continue
		var melee_capable: bool = item_def.min_range <= 1 and item_def.max_range >= 2
		if best_idx < 0 or (melee_capable and not best_melee_capable):
			best_idx = i
			best_melee_capable = melee_capable
		if best_melee_capable:
			break

	if best_idx < 0:
		return actions
	actions.append(BattleCommand.equip_weapon(unit.unit_id, best_idx))
	actions.append(BattleCommand.wait(unit.unit_id))
	return actions


static func _has_nearby_ranged_threat(state: BattleState, unit: UnitInstance) -> bool:
	for other: UnitInstance in state.get_all_units(true):
		if other == null or not other.alive:
			continue
		if not BattleState.are_factions_hostile(unit.faction, other.faction):
			continue
		var dist: int = TacticalGrid.manhattan(unit.pos, other.pos)
		if dist >= 2 and dist <= 3:
			return true
		if dist <= 5 and _unit_has_ranged_weapon(state, other):
			return true
	return false


static func _unit_has_ranged_weapon(state: BattleState, unit: UnitInstance) -> bool:
	if state == null or state.registry == null or unit == null:
		return false
	var weapon_inst: ItemInstance = unit.get_equipped_weapon()
	if weapon_inst == null or weapon_inst.is_broken():
		return false
	var weapon_def: ItemDef = state.registry.get_item_def(weapon_inst.item_id)
	if weapon_def == null or not weapon_def.is_weapon() or weapon_def.is_staff():
		return false
	return weapon_def.max_range >= 2


static func _find_best_attack(
	state: BattleState,
	unit: UnitInstance,
	candidate_tiles: Array[Vector2i],
	profile: String,
	lethal_only: bool,
	allow_bag_weapon_swap: bool = true
) -> Dictionary:
	var best: Dictionary = {
		"found": false,
		"score": -1000000.0,
		"tile": unit.pos,
		"target_id": "",
		"bag_index": -1,
	}
	var equipped_targets: Dictionary = {}
	var equipped_can_strike: bool = true
	if state != null and state.registry != null and unit != null:
		var equipped_inst: ItemInstance = unit.get_equipped_weapon()
		if equipped_inst == null or equipped_inst.is_broken():
			equipped_can_strike = false
		else:
			var equipped_def: ItemDef = state.registry.get_item_def(equipped_inst.item_id)
			if equipped_def == null or not equipped_def.is_weapon() or equipped_def.is_staff():
				equipped_can_strike = false

	if equipped_can_strike:
		for tile: Vector2i in candidate_tiles:
			var enemy_ids: Array[String] = state.get_attackable_enemy_ids(unit.unit_id, tile)
			for enemy_id: String in enemy_ids:
				var enemy: UnitInstance = state.get_unit(enemy_id)
				if enemy == null or not enemy.alive:
					continue
				var fc: CombatForecast = state.get_combat_forecast(unit.unit_id, enemy_id, tile)
				if not _is_worthwhile_attack(state, fc):
					continue

				var is_lethal: bool = (fc.attacker_damage * fc.attacker_strikes) >= enemy.hp and fc.attacker_hit > 0
				if lethal_only and not is_lethal:
					continue

				var score: float = _score_attack(state, unit, enemy, tile, fc, profile, is_lethal)
				equipped_targets[enemy_id] = true
				if not bool(best["found"]) or score > float(best["score"]):
					best["found"] = true
					best["score"] = score
					best["tile"] = tile
					best["target_id"] = enemy_id
					best["bag_index"] = -1

	if allow_bag_weapon_swap:
		var best_bag: Dictionary = _find_best_bag_weapon_attack(
			state,
			unit,
			candidate_tiles,
			profile,
			lethal_only
		)
		if bool(best_bag.get("found", false)):
			if not bool(best["found"]):
				return best_bag
			if (
				equipped_targets.has(String(best_bag["target_id"]))
				and float(best_bag["score"]) > float(best["score"]) + BAG_WEAPON_SWAP_SCORE_MARGIN
			):
				return best_bag

	return best


static func _find_best_bag_weapon_attack(
	state: BattleState,
	unit: UnitInstance,
	candidate_tiles: Array[Vector2i],
	profile: String,
	lethal_only: bool
) -> Dictionary:
	var best_bag: Dictionary = {
		"found": false,
		"score": -1000000.0,
		"tile": unit.pos,
		"target_id": "",
		"bag_index": -1,
	}
	if state == null or state.registry == null or state.grid == null or unit == null:
		return best_bag

	var all_units: Array[UnitInstance] = state.get_all_units(true)
	for bag_index: int in range(unit.bag.size()):
		var bag_item: ItemInstance = unit.bag[bag_index]
		if bag_item == null or bag_item.is_broken():
			continue
		var item_def: ItemDef = state.registry.get_item_def(bag_item.item_id)
		if item_def == null or not item_def.is_weapon() or item_def.is_staff():
			continue
		if not unit.can_equip_item(item_def, "weapon", state.registry):
			continue

		# Evaluate on a lightweight clone so BattleState is never mutated.
		var probe: UnitInstance = UnitInstance.deserialize(unit.serialize())
		var swap_res: Dictionary = probe.swap_weapon_from_bag(bag_index, state.registry)
		if not bool(swap_res.get("ok", false)):
			continue

		var probe_reachable: Dictionary = _get_reachable_map_for_mover(state, unit, probe)
		var probe_tiles: Array[Vector2i] = []
		for tile: Vector2i in candidate_tiles:
			if probe_reachable.has(tile):
				probe_tiles.append(tile)
		if probe_tiles.is_empty():
			continue
		var candidate_best: Dictionary = _find_best_attack_for_probe(
			state,
			unit,
			probe,
			item_def,
			probe_tiles,
			profile,
			lethal_only,
			all_units
		)
		if not bool(candidate_best.get("found", false)):
			continue
		candidate_best["bag_index"] = bag_index
		if (
			not bool(best_bag["found"])
			or float(candidate_best["score"]) > float(best_bag["score"])
		):
			best_bag = candidate_best

	return best_bag


static func _find_best_attack_for_probe(
	state: BattleState,
	unit: UnitInstance,
	probe: UnitInstance,
	weapon_def: ItemDef,
	candidate_tiles: Array[Vector2i],
	profile: String,
	lethal_only: bool,
	all_units: Array[UnitInstance]
) -> Dictionary:
	var best: Dictionary = {
		"found": false,
		"score": -1000000.0,
		"tile": unit.pos,
		"target_id": "",
		"bag_index": -1,
	}
	for tile: Vector2i in candidate_tiles:
		for enemy: UnitInstance in all_units:
			if enemy == null or not enemy.alive:
				continue
			if not BattleState.are_factions_hostile(probe.faction, enemy.faction):
				continue
			if (
				BattleState.are_factions_allied(probe.faction, "player")
				and not state.is_unit_visible_to_player(enemy.unit_id)
			):
				continue
			var dist: int = TacticalGrid.manhattan(tile, enemy.pos)
			if dist < weapon_def.min_range or dist > weapon_def.max_range:
				continue
			var fc: CombatForecast = CombatResolver.forecast(
				probe,
				enemy,
				state.grid,
				state.registry,
				all_units,
				tile
			)
			if not _is_worthwhile_attack(state, fc):
				continue
			var is_lethal: bool = (
				(fc.attacker_damage * fc.attacker_strikes) >= enemy.hp
				and fc.attacker_hit > 0
			)
			if lethal_only and not is_lethal:
				continue
			var score: float = _score_attack(state, unit, enemy, tile, fc, profile, is_lethal)
			if not bool(best["found"]) or score > float(best["score"]):
				best["found"] = true
				best["score"] = score
				best["tile"] = tile
				best["target_id"] = enemy.unit_id
				best["bag_index"] = -1
	return best


## False for an attack that cannot achieve anything: it always misses, or it deals no damage and
## the weapon inflicts no status.
static func _is_worthwhile_attack(state: BattleState, fc: CombatForecast) -> bool:
	if not fc.attacker_can_attack or fc.attacker_hit <= 0:
		return false
	if fc.attacker_damage > 0:
		return true
	var weapon_def: ItemDef = state.registry.get_item_def(fc.attacker_weapon_id)
	return weapon_def != null and not weapon_def.inflicts_status.is_empty()


static func _score_attack(
	state: BattleState,
	unit: UnitInstance,
	enemy: UnitInstance,
	tile: Vector2i,
	fc: CombatForecast,
	profile: String,
	is_lethal: bool
) -> float:
	var hit_prob: float = float(fc.attacker_hit) / 100.0
	var expected_dmg: float = float(fc.attacker_damage * fc.attacker_strikes) * hit_prob
	var kill_bonus: float = LETHAL_KILL_BONUS if is_lethal else 0.0

	var expected_counter: float = 0.0
	if fc.defender_can_counter:
		var counter_raw: float = float(fc.defender_damage * fc.defender_strikes) * (float(fc.defender_hit) / 100.0)
		if fc.attacker_damage >= enemy.hp:
			expected_counter = counter_raw * (1.0 - hit_prob)
		else:
			expected_counter = counter_raw

	var terrain_bonus: float = _terrain_defense_score(state, tile, not is_lethal)
	var counter_weight: float = 1.5 if profile == "ranged" else 0.8
	var ranged_safety_bonus: float = 0.0
	if profile == "ranged" and not fc.defender_can_counter and fc.distance >= 2:
		ranged_safety_bonus = 15.0

	var move_tie_penalty: float = float(TacticalGrid.manhattan(unit.pos, tile)) * 0.01
	return kill_bonus + expected_dmg + terrain_bonus + ranged_safety_bonus - (expected_counter * counter_weight) - move_tie_penalty


static func _build_attack_plan(
	state: BattleState,
	unit: UnitInstance,
	attack_tile: Vector2i,
	target_id: String,
	bag_index: int = -1
) -> Array[BattleCommand]:
	var plan: Array[BattleCommand] = []
	var mover: UnitInstance = unit
	if bag_index >= 0:
		plan.append(BattleCommand.equip_weapon(unit.unit_id, bag_index))
		var probe: UnitInstance = UnitInstance.deserialize(unit.serialize())
		if bool(probe.swap_weapon_from_bag(bag_index, state.registry).get("ok", false)):
			mover = probe
	if attack_tile != unit.pos and not unit.has_moved:
		var path: Array[Vector2i] = _find_move_path_for_mover(state, unit, mover, attack_tile)
		if path.size() >= 2:
			plan.append(BattleCommand.move(unit.unit_id, path))
	plan.append(BattleCommand.attack(unit.unit_id, target_id))
	return plan


static func _get_reachable_map_for_mover(
	state: BattleState,
	unit: UnitInstance,
	mover: UnitInstance
) -> Dictionary:
	var map: Dictionary = {}
	if unit == null or mover == null or state == null or state.grid == null or state.registry == null:
		if unit != null:
			map[unit.pos] = true
		return map
	if unit.has_moved:
		map[unit.pos] = true
		return map
	map = Pathfinder.get_reachable_tiles(
		state.grid,
		unit.pos,
		mover.get_effective_mov(state.registry),
		mover.get_movement_type(state.registry),
		BattleState._alliance_group(unit.faction),
		_get_pathing_occupied_factions(state, unit.unit_id)
	)
	if map.is_empty():
		map[unit.pos] = true
	return map


static func _find_move_path_for_mover(
	state: BattleState,
	unit: UnitInstance,
	mover: UnitInstance,
	goal: Vector2i
) -> Array[Vector2i]:
	if state == null or state.grid == null or state.registry == null or unit == null or mover == null:
		return []
	return Pathfinder.find_path(
		state.grid,
		unit.pos,
		goal,
		mover.get_effective_mov(state.registry),
		mover.get_movement_type(state.registry),
		BattleState._alliance_group(unit.faction),
		_get_pathing_occupied_factions(state, unit.unit_id)
	)


static func _get_pathing_occupied_factions(state: BattleState, exclude_unit_id: String) -> Dictionary:
	var occupied: Dictionary = {}
	if state == null:
		return occupied
	for other: UnitInstance in state.get_all_units(true):
		if other == null or other.unit_id == exclude_unit_id:
			continue
		occupied[other.pos] = BattleState._alliance_group(other.faction)
	return occupied


static func _pick_approach_tile(
	state: BattleState,
	unit: UnitInstance,
	candidate_tiles: Array[Vector2i],
	hostiles: Array[UnitInstance]
) -> Vector2i:
	if unit == null or unit.has_moved or candidate_tiles.size() <= 1:
		return unit.pos if unit != null else Vector2i(-1, -1)
	if state == null or state.grid == null or state.registry == null:
		return unit.pos

	var goal_tiles: Array[Vector2i] = _collect_approach_goal_tiles(state, unit, hostiles)
	if goal_tiles.is_empty():
		return unit.pos
	var route: Dictionary = _pick_field_approach_route(state, unit, candidate_tiles, goal_tiles)
	if bool(route.get("found", false)):
		return route["tile"] as Vector2i
	return unit.pos


static func _pick_field_approach_route(
	state: BattleState,
	unit: UnitInstance,
	candidate_tiles: Array[Vector2i],
	goal_tiles: Array[Vector2i]
) -> Dictionary:
	if unit == null:
		return { "found": false, "tile": Vector2i(-1, -1) }
	if unit.has_moved or candidate_tiles.size() <= 1:
		return { "found": true, "tile": unit.pos }
	if state == null or state.grid == null or state.registry == null:
		return { "found": false, "tile": unit.pos }
	if goal_tiles.is_empty():
		return { "found": false, "tile": unit.pos }

	var occupied_factions: Dictionary = state.get_occupied_factions(unit.unit_id)
	var movement_type: String = unit.get_movement_type(state.registry)
	var field: Dictionary = _compute_distance_field(
		state.grid,
		goal_tiles,
		movement_type,
		unit.faction,
		occupied_factions
	)
	if field.is_empty():
		return { "found": false, "tile": unit.pos }

	var best_tile: Vector2i = unit.pos
	var has_best: bool = false
	var best_score: float = -1000000000.0
	if field.has(unit.pos):
		has_best = true
		best_score = _approach_field_score(state, unit.pos, int(field[unit.pos]))

	for tile: Vector2i in candidate_tiles:
		if not field.has(tile):
			continue
		var score: float = _approach_field_score(state, tile, int(field[tile]))
		if not has_best or score > best_score + 0.0001:
			has_best = true
			best_score = score
			best_tile = tile
		elif absf(score - best_score) <= 0.0001:
			# Preserve the current tile on exact ties to prevent oscillation; otherwise
			# break ties deterministically by scan order (y, then x).
			if best_tile != unit.pos and _compare_pos(tile, best_tile):
				best_tile = tile

	return { "found": has_best, "tile": best_tile }


static func _approach_field_score(state: BattleState, tile: Vector2i, path_distance: int) -> float:
	var terrain_val: float = _terrain_defense_score(state, tile, true)
	return -float(path_distance) * 20.0 + terrain_val


static func _collect_approach_goal_tiles(
	state: BattleState,
	unit: UnitInstance,
	hostiles: Array[UnitInstance]
) -> Array[Vector2i]:
	var goals: Array[Vector2i] = []
	var seen: Dictionary = {}
	if state == null or state.grid == null or state.registry == null or unit == null:
		return goals
	var grid: TacticalGrid = state.grid
	var movement_type: String = unit.get_movement_type(state.registry)
	var occupied_factions: Dictionary = state.get_occupied_factions(unit.unit_id)

	for enemy: UnitInstance in hostiles:
		if enemy == null or not enemy.alive:
			continue
		var added_for_enemy: bool = false
		var attack_tiles: Array[Vector2i] = state.get_attackable_tiles(unit.unit_id, enemy.pos)
		if not attack_tiles.is_empty():
			for raw_tile: Vector2i in attack_tiles:
				if not _is_valid_goal_tile(grid, raw_tile, movement_type, occupied_factions, seen):
					continue
				seen[raw_tile] = true
				goals.append(raw_tile)
				added_for_enemy = true
		if not added_for_enemy:
			for raw_tile: Vector2i in grid.get_neighbors(enemy.pos):
				if not _is_valid_goal_tile(grid, raw_tile, movement_type, occupied_factions, seen):
					continue
				seen[raw_tile] = true
				goals.append(raw_tile)
				added_for_enemy = true
		if not added_for_enemy and grid.is_in_bounds(enemy.pos) and not seen.has(enemy.pos):
			seen[enemy.pos] = true
			goals.append(enemy.pos)

	return goals


static func _is_valid_goal_tile(
	grid: TacticalGrid,
	tile: Vector2i,
	movement_type: String,
	occupied_factions: Dictionary,
	seen: Dictionary
) -> bool:
	if grid == null or not grid.is_in_bounds(tile) or seen.has(tile):
		return false
	if grid.get_move_cost(tile, movement_type) < 0:
		return false
	if occupied_factions.has(tile):
		return false
	return true


static func _compute_distance_field(
	grid: TacticalGrid,
	sources: Array[Vector2i],
	movement_type: String,
	unit_faction: String,
	occupied_factions: Dictionary
) -> Dictionary:
	var best_cost: Dictionary = {}
	var heap_costs: Array[int] = []
	var heap_nodes: Array[Vector2i] = []
	if grid == null:
		return best_cost

	for source: Vector2i in sources:
		if not grid.is_in_bounds(source):
			continue
		if best_cost.has(source):
			continue
		best_cost[source] = 0
		_heap_push(heap_costs, heap_nodes, 0, source)

	while not heap_nodes.is_empty():
		var popped: Vector3i = _heap_pop(heap_costs, heap_nodes)
		var current: Vector2i = Vector2i(popped.x, popped.y)
		var curr_cost: int = popped.z
		if curr_cost > int(best_cost.get(current, 2147483647)):
			continue
		var enter_current_cost: int = grid.get_move_cost(current, movement_type)
		if enter_current_cost < 0:
			continue

		for next_pos: Vector2i in grid.get_neighbors(current):
			if grid.get_move_cost(next_pos, movement_type) < 0:
				continue
			if occupied_factions.has(next_pos):
				var occ_faction: String = String(occupied_factions[next_pos])
				if not BattleState.are_factions_allied(unit_faction, occ_faction):
					continue
			var new_cost: int = curr_cost + enter_current_cost
			if not best_cost.has(next_pos) or new_cost < int(best_cost[next_pos]):
				best_cost[next_pos] = new_cost
				_heap_push(heap_costs, heap_nodes, new_cost, next_pos)

	return best_cost


static func _heap_less(costs: Array[int], nodes: Array[Vector2i], a: int, b: int) -> bool:
	if costs[a] != costs[b]:
		return costs[a] < costs[b]
	var na: Vector2i = nodes[a]
	var nb: Vector2i = nodes[b]
	if na.y != nb.y:
		return na.y < nb.y
	return na.x < nb.x


static func _heap_swap(costs: Array[int], nodes: Array[Vector2i], a: int, b: int) -> void:
	var tmp_cost: int = costs[a]
	costs[a] = costs[b]
	costs[b] = tmp_cost
	var tmp_node: Vector2i = nodes[a]
	nodes[a] = nodes[b]
	nodes[b] = tmp_node


static func _heap_push(costs: Array[int], nodes: Array[Vector2i], cost: int, node: Vector2i) -> void:
	costs.append(cost)
	nodes.append(node)
	var idx: int = nodes.size() - 1
	while idx > 0:
		var parent_idx: int = (idx - 1) >> 1
		if _heap_less(costs, nodes, idx, parent_idx):
			_heap_swap(costs, nodes, idx, parent_idx)
			idx = parent_idx
		else:
			break


static func _heap_pop(costs: Array[int], nodes: Array[Vector2i]) -> Vector3i:
	var top_cost: int = costs[0]
	var top_node: Vector2i = nodes[0]
	var last: int = nodes.size() - 1
	if last == 0:
		costs.pop_back()
		nodes.pop_back()
		return Vector3i(top_node.x, top_node.y, top_cost)
	costs[0] = costs[last]
	nodes[0] = nodes[last]
	costs.pop_back()
	nodes.pop_back()
	var size: int = nodes.size()
	var idx: int = 0
	while true:
		var left: int = (idx << 1) + 1
		var right: int = left + 1
		var smallest: int = idx
		if left < size and _heap_less(costs, nodes, left, smallest):
			smallest = left
		if right < size and _heap_less(costs, nodes, right, smallest):
			smallest = right
		if smallest == idx:
			break
		_heap_swap(costs, nodes, idx, smallest)
		idx = smallest
	return Vector3i(top_node.x, top_node.y, top_cost)


static func _terrain_defense_score(
	state: BattleState,
	tile: Vector2i,
	penalize_hazard: bool = true
) -> float:
	if state == null or state.grid == null:
		return 0.0
	var tdef: TerrainDef = state.grid.get_terrain(tile)
	if tdef == null:
		return 0.0
	var score: float = float(tdef.def * 3) + float(tdef.avoid) * 0.25 + float(tdef.res)
	if penalize_hazard and tdef.heal_pct < 0:
		score -= HAZARD_TERRAIN_PENALTY
	return score


static func _build_staff_heal_plan(
	state: BattleState,
	unit: UnitInstance,
	candidate_tiles: Array[Vector2i],
	staff_index: int
) -> Array[BattleCommand]:
	var actions: Array[BattleCommand] = []
	if state == null or unit == null or state.registry == null or state.grid == null:
		return actions
	var staff_def: ItemDef = _get_staff_def_for_index(state, unit, staff_index)
	if staff_def == null:
		return actions
	var injured_allies: Array[UnitInstance] = _get_injured_allies(state, unit)
	if injured_allies.is_empty():
		return actions

	var threat_tiles: Dictionary = _collect_hostile_threat_tiles(state, unit.faction)
	var movement_type: String = unit.get_movement_type(state.registry)
	var best_found: bool = false
	var best_tile: Vector2i = unit.pos
	var best_ally_id: String = ""
	var best_safety: float = -1000000000.0
	var best_hp_ratio: float = 1000000.0
	var best_move_dist: int = 2147483647

	for tile: Vector2i in candidate_tiles:
		if state.grid.get_move_cost(tile, movement_type) < 0:
			continue
		var safety: float = _terrain_defense_score(state, tile, true)
		if threat_tiles.has(tile):
			safety -= HEAL_THREAT_PENALTY
		for ally: UnitInstance in injured_allies:
			var dist: int = TacticalGrid.manhattan(tile, ally.pos)
			if dist < staff_def.min_range or dist > staff_def.max_range:
				continue
			var max_hp: int = maxi(1, ally.get_max_hp(state.registry))
			var hp_ratio: float = float(ally.hp) / float(max_hp)
			var move_dist: int = TacticalGrid.manhattan(unit.pos, tile)
			var is_better: bool = false
			if not best_found:
				is_better = true
			elif safety > best_safety + 0.0001:
				is_better = true
			elif absf(safety - best_safety) <= 0.0001:
				if hp_ratio < best_hp_ratio - 0.0001:
					is_better = true
				elif absf(hp_ratio - best_hp_ratio) <= 0.0001 and move_dist < best_move_dist:
					is_better = true
			if is_better:
				best_found = true
				best_tile = tile
				best_ally_id = ally.unit_id
				best_safety = safety
				best_hp_ratio = hp_ratio
				best_move_dist = move_dist

	if not best_found:
		return actions

	if best_tile != unit.pos and not unit.has_moved:
		var path: Array[Vector2i] = state.find_move_path(unit.unit_id, best_tile)
		if path.size() < 2:
			return []
		actions.append(BattleCommand.move(unit.unit_id, path))
	actions.append(BattleCommand.heal(unit.unit_id, best_ally_id, staff_index))
	return actions


static func _get_staff_def_for_index(
	state: BattleState,
	unit: UnitInstance,
	staff_index: int
) -> ItemDef:
	if state == null or state.registry == null or unit == null:
		return null
	if staff_index == -2:
		var equipped: ItemInstance = unit.get_equipped_weapon()
		if equipped == null:
			return null
		return state.registry.get_item_def(equipped.item_id)
	if staff_index >= 0 and staff_index < unit.bag.size():
		var bag_item: ItemInstance = unit.bag[staff_index]
		if bag_item == null:
			return null
		return state.registry.get_item_def(bag_item.item_id)
	return null


static func _get_injured_allies(state: BattleState, unit: UnitInstance) -> Array[UnitInstance]:
	var injured: Array[UnitInstance] = []
	if state == null or state.registry == null or unit == null:
		return injured
	for other: UnitInstance in state.get_all_units(true):
		if other == null or not other.alive:
			continue
		if other.unit_id == unit.unit_id:
			continue
		if not BattleState.are_factions_allied(unit.faction, other.faction):
			continue
		var max_hp: int = maxi(1, other.get_max_hp(state.registry))
		if float(other.hp) / float(max_hp) <= HEAL_ALLY_HP_THRESHOLD:
			injured.append(other)
	return injured


static func _collect_hostile_threat_tiles(state: BattleState, my_faction: String) -> Dictionary:
	var threat_tiles: Dictionary = {}
	if state == null:
		return threat_tiles
	for other: UnitInstance in state.get_all_units(true):
		if other == null or not other.alive:
			continue
		if not BattleState.are_factions_hostile(my_faction, other.faction):
			continue
		var info: Dictionary = state.get_unit_threat_tiles(other.unit_id)
		var raw_attack_tiles: Variant = info.get("attack_tiles", [])
		if not (raw_attack_tiles is Array):
			continue
		for raw_tile: Variant in (raw_attack_tiles as Array):
			if raw_tile is Vector2i:
				threat_tiles[raw_tile as Vector2i] = true
	return threat_tiles


static func _get_living_hostiles(state: BattleState, my_faction: String) -> Array[UnitInstance]:
	var hostiles: Array[UnitInstance] = []
	for other: UnitInstance in state.get_all_units(true):
		if BattleState.are_factions_hostile(my_faction, other.faction):
			hostiles.append(other)
	return hostiles


static func _get_sorted_candidate_tiles(state: BattleState, unit: UnitInstance) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if unit.has_moved:
		tiles.append(unit.pos)
		return tiles

	var reachable: Dictionary = state.get_reachable_tiles(unit.unit_id)
	for key: Variant in reachable.keys():
		tiles.append(key as Vector2i)
	if tiles.is_empty():
		tiles.append(unit.pos)
	tiles.sort_custom(_compare_pos)
	return tiles


static func _is_low_hp(state: BattleState, unit: UnitInstance) -> bool:
	var max_hp: int = maxi(1, unit.get_max_hp(state.registry))
	return unit.hp < max_hp and (float(unit.hp) / float(max_hp)) <= SELF_HEAL_HP_THRESHOLD


static func _find_healing_consumable_index(state: BattleState, unit: UnitInstance) -> int:
	if state == null or state.registry == null or unit == null:
		return -1
	for i: int in range(unit.bag.size()):
		var item_inst: ItemInstance = unit.bag[i]
		if item_inst == null or item_inst.is_broken():
			continue
		var item_def: ItemDef = state.registry.get_item_def(item_inst.item_id)
		if item_def == null or not item_def.is_consumable():
			continue
		if String(item_def.effect.get("type", "")) == "heal_hp" and int(item_def.effect.get("amount", 0)) > 0:
			return i
	return -1


static func _build_dance_assist_plan(
	state: BattleState,
	unit: UnitInstance,
	reachable_tiles: Array[Vector2i]
) -> Array[BattleCommand]:
	var actions: Array[BattleCommand] = []
	if state == null or state.registry == null or unit == null:
		return actions
	var threat_tiles: Dictionary = _collect_hostile_threat_tiles(state, unit.faction)
	var movement_type: String = unit.get_movement_type(state.registry)
	var best_found: bool = false
	var best_tile: Vector2i = unit.pos
	var best_target_id: String = ""
	var best_score: float = -1000000000.0

	for tile: Vector2i in reachable_tiles:
		if state.grid != null and state.grid.get_move_cost(tile, movement_type) < 0:
			continue
		var target_ids: Array[String] = state.get_assist_targets(unit.unit_id, "dance", tile)
		if target_ids.is_empty():
			continue
		var terrain_score: float = _terrain_defense_score(state, tile, true)
		var threat_penalty: float = ASSIST_THREAT_PENALTY if threat_tiles.has(tile) else 0.0
		var move_penalty: float = float(TacticalGrid.manhattan(unit.pos, tile)) * 0.01
		for target_id: String in target_ids:
			var target: UnitInstance = state.get_unit(target_id)
			if target == null or not target.alive:
				continue
			var stats: Dictionary = target.get_effective_stats(state.registry)
			var offense: float = float(
				maxi(int(stats.get("str", 0)), int(stats.get("mag", 0)))
				+ int(stats.get("spd", 0))
			)
			var score: float = offense + terrain_score - threat_penalty - move_penalty
			if not best_found or score > best_score + 0.0001:
				best_found = true
				best_score = score
				best_tile = tile
				best_target_id = target_id

	if not best_found:
		return actions
	if best_tile != unit.pos and not unit.has_moved:
		var path: Array[Vector2i] = state.find_move_path(unit.unit_id, best_tile)
		if path.size() < 2:
			return actions
		actions.append(BattleCommand.move(unit.unit_id, path))
	actions.append(BattleCommand.assist(unit.unit_id, "dance", best_target_id))
	return actions


static func _build_rally_assist_plan(
	state: BattleState,
	unit: UnitInstance,
	reachable_tiles: Array[Vector2i]
) -> Array[BattleCommand]:
	var actions: Array[BattleCommand] = []
	if state == null or state.registry == null or unit == null:
		return actions
	var threat_tiles: Dictionary = _collect_hostile_threat_tiles(state, unit.faction)
	var movement_type: String = unit.get_movement_type(state.registry)
	var best_found: bool = false
	var best_tile: Vector2i = unit.pos
	var best_target_id: String = ""
	var best_score: float = -1000000000.0

	for tile: Vector2i in reachable_tiles:
		if state.grid != null and state.grid.get_move_cost(tile, movement_type) < 0:
			continue
		var target_ids: Array[String] = state.get_assist_targets(unit.unit_id, "rally", tile)
		if target_ids.is_empty():
			continue
		var unbuffed_ids: Array[String] = []
		for target_id: String in target_ids:
			var ally: UnitInstance = state.get_unit(target_id)
			if ally == null or not ally.alive:
				continue
			if not ally.has_status("power_up") or not ally.has_status("guard_up"):
				unbuffed_ids.append(target_id)
		if unbuffed_ids.is_empty():
			continue
		var score: float = (
			float(unbuffed_ids.size()) * 20.0
			+ _terrain_defense_score(state, tile, true)
		)
		if threat_tiles.has(tile):
			score -= ASSIST_THREAT_PENALTY
		score -= float(TacticalGrid.manhattan(unit.pos, tile)) * 0.01
		if not best_found or score > best_score + 0.0001:
			best_found = true
			best_score = score
			best_tile = tile
			best_target_id = unbuffed_ids[0]

	if not best_found:
		return actions
	if best_tile != unit.pos and not unit.has_moved:
		var path: Array[Vector2i] = state.find_move_path(unit.unit_id, best_tile)
		if path.size() < 2:
			return actions
		actions.append(BattleCommand.move(unit.unit_id, path))
	actions.append(BattleCommand.assist(unit.unit_id, "rally", best_target_id))
	return actions


static func _build_terrain_attack_plan(
	state: BattleState,
	unit: UnitInstance,
	reachable_tiles: Array[Vector2i],
	hostiles: Array[UnitInstance],
	seize_tile: Vector2i
) -> Array[BattleCommand]:
	var actions: Array[BattleCommand] = []
	if state == null or state.registry == null or state.grid == null or unit == null:
		return actions
	if not unit.alive:
		return actions

	var goal_tiles: Array[Vector2i] = []
	for hostile: UnitInstance in hostiles:
		if hostile != null and hostile.alive:
			goal_tiles.append(hostile.pos)
	var has_valid_seize: bool = (
		seize_tile.x >= 0
		and seize_tile.y >= 0
		and state.grid.is_in_bounds(seize_tile)
	)
	if has_valid_seize:
		goal_tiles.append(seize_tile)
	if goal_tiles.is_empty():
		return actions

	var approach_tile: Vector2i = unit.pos
	if not unit.has_moved:
		if has_valid_seize:
			var seize_route: Dictionary = _pick_field_approach_route(
				state,
				unit,
				reachable_tiles,
				[seize_tile]
			)
			if bool(seize_route.get("found", false)):
				approach_tile = seize_route["tile"] as Vector2i
			else:
				approach_tile = _pick_approach_tile(state, unit, reachable_tiles, hostiles)
		else:
			approach_tile = _pick_approach_tile(state, unit, reachable_tiles, hostiles)

	var origins: Array[Vector2i] = [approach_tile]

	var movement_type: String = unit.get_movement_type(state.registry)
	var best_found: bool = false
	var best_score: float = -1000000000.0
	var best_origin: Vector2i = unit.pos
	var best_target: Vector2i = Vector2i(-1, -1)

	for origin: Vector2i in origins:
		if not state.grid.is_in_bounds(origin):
			continue
		if origin != unit.pos and state.grid.get_move_cost(origin, movement_type) < 0:
			continue
		var origin_goal_dist: int = _min_goal_distance(origin, goal_tiles)
		var terrain_tiles: Array[Vector2i] = state.get_attackable_terrain_tiles(unit.unit_id, origin)
		for target_pos: Vector2i in terrain_tiles:
			var tdef: TerrainDef = state.grid.get_terrain(target_pos)
			if tdef == null or not tdef.is_destructible():
				continue
			if state.grid.get_tile_hp(target_pos) <= 0:
				continue
			if state.grid.get_move_cost(target_pos, "infantry") >= 0:
				continue
			if state.grid.get_move_cost(target_pos, "cavalry") >= 0:
				continue
			var target_goal_dist: int = _min_goal_distance(target_pos, goal_tiles)
			if target_goal_dist > origin_goal_dist:
				continue
			if (
				target_goal_dist == origin_goal_dist
				and TacticalGrid.manhattan(origin, target_pos) != 1
			):
				continue
			var preview: Dictionary = CombatResolver.preview_terrain_attack(
				unit,
				target_pos,
				state.grid,
				state.registry,
				origin
			)
			if not bool(preview.get("ok", false)):
				continue
			var move_dist: int = TacticalGrid.manhattan(unit.pos, origin)
			var will_transform: bool = bool(preview.get("will_transform", false))
			var score: float = (
				-float(move_dist) * 10.0
				+ (30.0 if will_transform else 0.0)
				- float(target_goal_dist) * 0.1
			)
			if not best_found or score > best_score + 0.0001:
				best_found = true
				best_score = score
				best_origin = origin
				best_target = target_pos

	if not best_found:
		return actions
	if best_origin != unit.pos and not unit.has_moved:
		var move_path: Array[Vector2i] = state.find_move_path(unit.unit_id, best_origin)
		if move_path.size() < 2:
			return actions
		actions.append(BattleCommand.move(unit.unit_id, move_path))
	var attack_cmd: BattleCommand = BattleCommand.attack_terrain(unit.unit_id, best_target)
	if best_origin == unit.pos:
		var validation: Dictionary = state.validate_command(attack_cmd)
		if not bool(validation.get("ok", false)):
			return []
	actions.append(attack_cmd)
	return actions


static func _min_goal_distance(pos: Vector2i, goal_tiles: Array[Vector2i]) -> int:
	var best_dist: int = 2147483647
	for goal: Vector2i in goal_tiles:
		var dist: int = TacticalGrid.manhattan(pos, goal)
		if dist < best_dist:
			best_dist = dist
	return best_dist


static func _compare_pos(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
