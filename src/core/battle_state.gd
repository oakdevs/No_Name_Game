class_name BattleState
extends RefCounted
## Single source of truth for tactical battle simulation, command execution,
## deterministic rollback snapshots, and read-only tactical queries.
## Pure RefCounted simulation model with zero scene-tree dependencies.

var registry: DataRegistry = null
var map_id: String = ""
var grid: TacticalGrid = TacticalGrid.new()
var rng: BattleRng = BattleRng.new()
var scheduler: TurnScheduler = null
var units: Dictionary = {}
var unit_order: Array[String] = []
var battle_over: bool = false
var winner_faction: String = ""
var difficulty_id: String = "normal"
var used_rollback: bool = false
var support_bonds: Dictionary = {}
var command_log: Array[Dictionary] = []
var _undo_stack: Array[Dictionary] = []
var _triggered_reinforcements: Array[int] = []
var _explored_tiles: Array[Vector2i] = []

const STAFF_HEAL_UNIT_XP: int = 15
const STAFF_HEAL_JOB_XP: int = 15
const ASSIST_SHOVE_XP: int = 10
const ASSIST_REPOSITION_XP: int = 10
const ASSIST_RALLY_XP: int = 12
const ASSIST_DANCE_XP: int = 20
const ASSIST_FALLBACK_SKILLS: Dictionary = {
	"vanguard": ["shove", "rally"],
	"knight": ["shove"],
	"ironbreaker": ["shove"],
	"brigand": ["shove"],
	"berserker": ["shove"],
	"cavalier": ["reposition"],
	"paladin": ["reposition", "rally"],
	"wyvern_rider": ["reposition"],
	"night_ranger": ["reposition"],
	"cleric": ["rally"],
	"lantern_warden": ["rally"],
	"dancer": ["dance"],
}
const ASSIST_LABELS: Dictionary = {
	"shove": "Shove",
	"reposition": "Reposition",
	"rally": "Rally",
	"dance": "Dance",
}
const RESTRICTED_BOSS_MONSTER_CLASSES: PackedStringArray = [
	"frost_monarch",
	"veil_queen",
	"knight_boss",
	"orc_chieftain",
	"goblin_shaman",
	"skeleton_warrior",
]
const RESTRICTED_CLASS_ID_KEYWORDS: PackedStringArray = [
	"boss",
	"monarch",
	"queen",
	"chieftain",
	"goblin",
	"skeleton",
	"orc",
]


static func are_factions_allied(faction_a: String, faction_b: String) -> bool:
	if faction_a == faction_b:
		return true
	return (
		(faction_a == "player" or faction_a == "ally")
		and (faction_b == "player" or faction_b == "ally")
	)


static func are_factions_hostile(faction_a: String, faction_b: String) -> bool:
	return not are_factions_allied(faction_a, faction_b)


static func _alliance_group(faction: String) -> String:
	if faction == "ally":
		return "player"
	return faction


func setup(
	p_registry: DataRegistry,
	p_map_id: String,
	rng_seed: int = 1337,
	p_scheduler: TurnScheduler = null
) -> void:
	registry = p_registry
	map_id = p_map_id
	grid = TacticalGrid.new()
	rng = BattleRng.new(rng_seed)
	scheduler = p_scheduler if p_scheduler != null else PhaseTurnScheduler.new()
	units.clear()
	unit_order.clear()
	battle_over = false
	winner_faction = ""
	used_rollback = false
	support_bonds.clear()
	command_log.clear()
	_undo_stack.clear()
	_triggered_reinforcements.clear()
	_explored_tiles.clear()

	if registry == null:
		return

	var map_def: MapDef = registry.get_map_def(p_map_id)
	if map_def == null:
		return

	grid.setup(map_def, registry)

	for spawn: Dictionary in map_def.spawns:
		var unit: UnitInstance = UnitInstance.create_from_spawn(spawn, registry)
		if unit.unit_id == "":
			continue
		units[unit.unit_id] = unit
		if not unit_order.has(unit.unit_id):
			unit_order.append(unit.unit_id)

	_apply_setup_difficulty()
	scheduler.initialize(get_all_units(false), map_def.factions)

	var startup_events: Array[Dictionary] = []
	_apply_phase_start_terrain_heal(get_current_faction(), startup_events)
	_apply_phase_skill_triggers(get_current_faction(), "on_turn_start", startup_events)
	_spawn_due_reinforcements(get_current_faction(), startup_events)
	_check_battle_over(startup_events)
	_update_explored_tiles()


func validate_command(cmd: BattleCommand) -> Dictionary:
	if cmd == null:
		return { "ok": false, "error": "Command is null." }
	if registry == null:
		return { "ok": false, "error": "BattleState is missing DataRegistry." }
	if scheduler == null:
		return { "ok": false, "error": "BattleState is missing TurnScheduler." }
	if battle_over:
		return { "ok": false, "error": "Battle has already ended." }

	if cmd.type == "end_phase":
		if get_current_faction() == "":
			return { "ok": false, "error": "No active faction phase." }
		return { "ok": true, "error": "" }

	var actor: UnitInstance = get_unit(cmd.actor_id)
	if actor == null:
		return { "ok": false, "error": "Unknown actor unit '%s'." % cmd.actor_id }
	if not actor.alive:
		return { "ok": false, "error": "Unit '%s' is defeated." % cmd.actor_id }
	if not scheduler.can_unit_act(actor):
		return {
			"ok": false,
			"error": "Unit '%s' cannot act during faction '%s' phase." % [cmd.actor_id, get_current_faction()],
		}

	match cmd.type:
		"move":
			return _validate_move(actor, cmd.payload)
		"attack":
			return _validate_attack(actor, cmd.payload)
		"attack_terrain":
			return _validate_attack_terrain(actor, cmd.payload)
		"equip_weapon":
			return _validate_equip_gear(actor, "weapon", int(cmd.payload.get("bag_index", -1)))
		"equip_gear":
			return _validate_equip_gear(
				actor,
				String(cmd.payload.get("slot_id", "")),
				int(cmd.payload.get("bag_index", -1))
			)
		"unequip_gear":
			return _validate_unequip_gear(actor, String(cmd.payload.get("slot_id", "")))
		"use_item":
			return _validate_use_item(actor, cmd.payload)
		"heal":
			return _validate_heal(actor, cmd.payload)
		"swap_positions":
			return _validate_swap_positions(actor, cmd.payload)
		"trade":
			return _validate_trade(actor, cmd.payload)
		"assist":
			return _validate_assist(actor, cmd.payload)
		"change_class":
			return _validate_change_class(actor, cmd.payload)
		"wait":
			return { "ok": true, "error": "" }
		_:
			return { "ok": false, "error": "Unknown command type '%s'." % cmd.type }


func execute(cmd: BattleCommand) -> Dictionary:
	var validation: Dictionary = validate_command(cmd)
	if not bool(validation.get("ok", false)):
		return {
			"ok": false,
			"error": String(validation.get("error", "Invalid command.")),
			"events": [] as Array[Dictionary],
		}

	_undo_stack.append(serialize_snapshot())
	command_log.append(cmd.serialize())

	var events: Array[Dictionary] = []
	match cmd.type:
		"move":
			_execute_move(get_unit(cmd.actor_id), cmd.payload, events)
		"attack":
			_execute_attack(get_unit(cmd.actor_id), cmd.payload, events)
		"attack_terrain":
			_execute_attack_terrain(get_unit(cmd.actor_id), cmd.payload, events)
		"equip_weapon":
			_execute_equip_weapon(get_unit(cmd.actor_id), cmd.payload, events)
		"equip_gear":
			_execute_equip_gear(get_unit(cmd.actor_id), cmd.payload, events)
		"unequip_gear":
			_execute_unequip_gear(get_unit(cmd.actor_id), cmd.payload, events)
		"use_item":
			_execute_use_item(get_unit(cmd.actor_id), cmd.payload, events)
		"heal":
			_execute_heal(get_unit(cmd.actor_id), cmd.payload, events)
		"swap_positions":
			_execute_swap_positions(get_unit(cmd.actor_id), cmd.payload, events)
		"trade":
			_execute_trade(get_unit(cmd.actor_id), cmd.payload, events)
		"assist":
			_execute_assist(get_unit(cmd.actor_id), cmd.payload, events)
		"change_class":
			_execute_change_class(get_unit(cmd.actor_id), cmd.payload, events)
		"wait":
			_execute_wait(get_unit(cmd.actor_id), events)
		"end_phase":
			_execute_end_phase(events)

	_check_battle_over(events)
	_update_explored_tiles()
	return {
		"ok": true,
		"error": "",
		"events": events,
	}


func can_rollback() -> bool:
	return not _undo_stack.is_empty()


func rollback(steps: int = 1) -> Dictionary:
	var events: Array[Dictionary] = []
	if steps <= 0 or _undo_stack.is_empty():
		return { "ok": false, "events": events }

	var actual_steps: int = mini(steps, _undo_stack.size())
	var target_snap: Dictionary = {}
	for _i: int in range(actual_steps):
		target_snap = _undo_stack.pop_back() as Dictionary

	_apply_snapshot(target_snap)
	# Ironman/no-rollback badges must remain unattainable after undoing a move.
	used_rollback = true
	events.append({
		"type": "state_rolled_back",
		"steps": actual_steps,
	})
	return { "ok": true, "events": events }


func get_unit(unit_id: String) -> UnitInstance:
	if not units.has(unit_id):
		return null
	var raw: Variant = units[unit_id]
	if raw is UnitInstance:
		return raw as UnitInstance
	return null


func get_unit_at(pos: Vector2i) -> UnitInstance:
	for uid: String in unit_order:
		var unit: UnitInstance = get_unit(uid)
		if unit != null and unit.alive and unit.pos == pos:
			return unit
	return null


func get_all_units(alive_only: bool = true) -> Array[UnitInstance]:
	var out: Array[UnitInstance] = []
	for uid: String in unit_order:
		var unit: UnitInstance = get_unit(uid)
		if unit == null:
			continue
		if alive_only and not unit.alive:
			continue
		out.append(unit)
	return out


func get_faction_units(faction: String, alive_only: bool = true) -> Array[UnitInstance]:
	var out: Array[UnitInstance] = []
	for uid: String in unit_order:
		var unit: UnitInstance = get_unit(uid)
		if unit == null or unit.faction != faction:
			continue
		if alive_only and not unit.alive:
			continue
		out.append(unit)
	return out


func get_occupied_factions(exclude_unit_id: String = "") -> Dictionary:
	var occupied: Dictionary = {}
	for uid: String in unit_order:
		if uid == exclude_unit_id:
			continue
		var unit: UnitInstance = get_unit(uid)
		if unit != null and unit.alive:
			occupied[unit.pos] = unit.faction
	return occupied


func _get_pathfinding_occupied_factions(exclude_unit_id: String = "") -> Dictionary:
	var occupied: Dictionary = {}
	for uid: String in unit_order:
		if uid == exclude_unit_id:
			continue
		var unit: UnitInstance = get_unit(uid)
		if unit != null and unit.alive:
			occupied[unit.pos] = _alliance_group(unit.faction)
	return occupied


func get_current_faction() -> String:
	if scheduler == null:
		return ""
	return scheduler.get_current_faction()


func get_turn_number() -> int:
	if scheduler == null:
		return 1
	return scheduler.get_turn_number()


func can_unit_act(unit_id: String) -> bool:
	if battle_over or scheduler == null:
		return false
	var unit: UnitInstance = get_unit(unit_id)
	return scheduler.can_unit_act(unit)


func can_swap_formation() -> bool:
	return not battle_over and get_turn_number() == 1 and get_current_faction() == "player"


func get_combat_forecast(
	attacker_id: String,
	defender_id: String,
	attacker_pos_override: Vector2i = Vector2i(-1, -1)
) -> CombatForecast:
	var attacker: UnitInstance = get_unit(attacker_id)
	var defender: UnitInstance = get_unit(defender_id)
	return CombatResolver.forecast(
		attacker,
		defender,
		grid,
		registry,
		get_all_units(true),
		attacker_pos_override,
		support_bonds
	)


func set_support_bonds(bonds_dict: Dictionary) -> void:
	support_bonds.clear()
	for raw_key: Variant in bonds_dict.keys():
		var key_text: String = String(raw_key).strip_edges()
		var parts: PackedStringArray = key_text.split("|")
		if parts.size() != 2:
			continue
		var canonical: String = CampaignManager.make_bond_key(parts[0], parts[1])
		if canonical == "":
			continue
		var raw_val: Variant = bonds_dict[raw_key]
		var points: int = -1
		if raw_val is int:
			points = int(raw_val)
		elif raw_val is float:
			points = int(raw_val)
		elif raw_val is String and (raw_val as String).strip_edges().is_valid_int():
			points = (raw_val as String).strip_edges().to_int()
		if points <= 0:
			continue
		points = clampi(points, 0, 100)
		if points <= 0:
			continue
		var existing: int = int(support_bonds.get(canonical, 0))
		support_bonds[canonical] = maxi(existing, points)


func get_support_bonds() -> Dictionary:
	return support_bonds.duplicate(true)


func get_unit_support_bonus(
	unit_id: String,
	pos_override: Vector2i = Vector2i(-1, -1)
) -> Dictionary:
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null:
		return CombatResolver.compute_support_bonus(
			null,
			pos_override,
			get_all_units(true),
			support_bonds,
			{}
		)
	var unit_pos: Vector2i = pos_override if pos_override != Vector2i(-1, -1) else unit.pos
	return CombatResolver.compute_support_bonus(
		unit,
		unit_pos,
		get_all_units(true),
		support_bonds,
		{}
	)


func get_undo_depth() -> int:
	return _undo_stack.size()


func get_objective_summary() -> Dictionary:
	var objective: Dictionary = _get_normalized_objective()
	var obj_type: String = String(objective.get("type", "rout"))
	var win_met: bool = _is_objective_win_condition_met()
	var completed: bool = win_met or (
		battle_over and (winner_faction == "player" or winner_faction == "ally")
	)
	var label: String = String(objective.get("label", ""))
	if label == "":
		label = _auto_objective_label(objective)

	var progress: String = ""
	match obj_type:
		"defeat_boss":
			if completed:
				progress = "Boss defeated"
			else:
				progress = "Defeat %s" % _get_boss_display_name(
					String(objective.get("boss_id", ""))
				)
		"survive_turns":
			var turns: int = maxi(0, int(objective.get("turns", 0)))
			var survived: int = clampi(get_turn_number(), 0, turns)
			if completed:
				progress = "Turns survived: %d/%d" % [survived, turns]
			elif get_turn_number() >= turns:
				progress = "Survive the final turn! (%d/%d)" % [turns, turns]
			else:
				progress = "Turns survived: %d/%d" % [survived, turns]
		"seize":
			if completed:
				progress = "Tile secured"
			else:
				progress = "Seize (%d, %d)" % [
					int(objective.get("tile_x", 0)),
					int(objective.get("tile_y", 0)),
				]
		_:
			progress = "Enemies remaining: %d" % _count_hostile_units(true)

	return {
		"type": obj_type,
		"label": label,
		"completed": completed,
		"progress": progress,
	}


func get_objective_target_tile() -> Vector2i:
	if grid == null:
		return Vector2i(-1, -1)
	var objective: Dictionary = _get_normalized_objective()
	if String(objective.get("type", "rout")) != "seize":
		return Vector2i(-1, -1)
	var tile: Vector2i = Vector2i(
		int(objective.get("tile_x", -1)),
		int(objective.get("tile_y", -1))
	)
	if not grid.is_in_bounds(tile):
		return Vector2i(-1, -1)
	return tile


func is_fog_enabled() -> bool:
	if registry == null or map_id == "":
		return false
	var map_def: MapDef = registry.get_map_def(map_id)
	if map_def == null:
		return false
	return map_def.fog_of_war


func get_unit_sight_radius(unit_id: String) -> int:
	var radius: int = _get_fog_sight_radius()
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null:
		return maxi(1, radius)
	if registry != null:
		var class_def: ClassDef = registry.get_class_def(unit.active_class_id)
		if class_def != null:
			radius += class_def.sight_bonus
	if grid != null and grid.is_in_bounds(unit.pos):
		var elevation: float = grid.get_elevation(unit.pos)
		var threshold: float = 0.5
		if registry != null:
			var ruleset: RulesetDef = registry.get_ruleset()
			if ruleset != null:
				threshold = ruleset.elevation_threshold
		if elevation >= threshold:
			radius += 1
	if unit.has_status("torch"):
		radius += unit.get_status_potency("torch", 3)
	return maxi(1, radius)


func get_visible_tiles(faction: String = "player") -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if grid == null or grid.width <= 0 or grid.height <= 0:
		return result
	if not is_fog_enabled():
		# With fog disabled the entire board is visible for convenience.
		for y: int in range(grid.height):
			for x: int in range(grid.width):
				result.append(Vector2i(x, y))
		return result

	var seen: Dictionary = {}
	for unit: UnitInstance in get_all_units(true):
		if unit == null or not are_factions_allied(unit.faction, faction):
			continue
		var unit_radius: int = get_unit_sight_radius(unit.unit_id)
		var min_x: int = maxi(0, unit.pos.x - unit_radius)
		var max_x: int = mini(grid.width - 1, unit.pos.x + unit_radius)
		var min_y: int = maxi(0, unit.pos.y - unit_radius)
		var max_y: int = mini(grid.height - 1, unit.pos.y + unit_radius)
		for y: int in range(min_y, max_y + 1):
			for x: int in range(min_x, max_x + 1):
				if absi(x - unit.pos.x) + absi(y - unit.pos.y) > unit_radius:
					continue
				var pos: Vector2i = Vector2i(x, y)
				if not seen.has(pos):
					seen[pos] = true
					result.append(pos)
	result.sort_custom(_compare_pos)
	return result


func is_tile_visible(pos: Vector2i, faction: String = "player") -> bool:
	if grid == null or not grid.is_in_bounds(pos):
		return false
	if not is_fog_enabled():
		return true
	for unit: UnitInstance in get_all_units(true):
		if unit == null or not are_factions_allied(unit.faction, faction):
			continue
		var unit_radius: int = get_unit_sight_radius(unit.unit_id)
		if TacticalGrid.manhattan(unit.pos, pos) <= unit_radius:
			return true
	return false


func get_explored_tiles() -> Array[Vector2i]:
	if not is_fog_enabled():
		return []
	var copy: Array[Vector2i] = []
	for pos: Vector2i in _explored_tiles:
		copy.append(pos)
	return copy


func is_unit_visible_to_player(unit_id: String) -> bool:
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive:
		return false
	if not is_fog_enabled():
		return true
	if are_factions_allied(unit.faction, "player"):
		return true
	return is_tile_visible(unit.pos, "player")


func get_upcoming_reinforcements() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var map_def: MapDef = _get_map_def()
	if map_def == null:
		return result
	var entries: Array[Dictionary] = _get_map_reinforcements(map_def)
	for entry_idx: int in range(entries.size()):
		if _triggered_reinforcements.has(entry_idx):
			continue
		var entry: Dictionary = entries[entry_idx]
		var spawn_count: int = 0
		var raw_spawns: Variant = entry.get("spawns", [])
		if raw_spawns is Array:
			spawn_count = (raw_spawns as Array).size()
		var summary: Dictionary = {
			"turn": int(entry.get("turn", 0)),
			"phase": String(entry.get("phase", "")),
			"faction": String(entry.get("faction", "")),
			"count": spawn_count,
		}
		var insert_idx: int = result.size()
		for i: int in range(result.size()):
			if int(result[i].get("turn", 0)) > int(summary.get("turn", 0)):
				insert_idx = i
				break
		result.insert(insert_idx, summary)
	return result


func get_reachable_tiles(unit_id: String, ignore_moved_state: bool = false) -> Dictionary:
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null or grid == null:
		return {}
	if unit.has_moved and not ignore_moved_state:
		return { unit.pos: 0 }
	return Pathfinder.get_reachable_tiles(
		grid,
		unit.pos,
		unit.get_effective_mov(registry),
		unit.get_movement_type(registry),
		_alliance_group(unit.faction),
		_get_pathfinding_occupied_factions(unit_id)
	)


func get_unit_threat_tiles(unit_id: String) -> Dictionary:
	var move_tiles: Array[Vector2i] = []
	var attack_tiles: Array[Vector2i] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null or grid == null:
		return { "move_tiles": move_tiles, "attack_tiles": attack_tiles }

	var reach: Dictionary = get_reachable_tiles(unit_id, true)
	var move_set: Dictionary = {}
	for key: Variant in reach.keys():
		var tile: Vector2i = key as Vector2i
		move_set[tile] = true
		move_tiles.append(tile)
	move_tiles.sort_custom(_compare_pos)

	var threat_seen: Dictionary = {}
	for weapon_def: ItemDef in _get_threat_weapon_defs(unit):
		for tile: Vector2i in Pathfinder.get_attackable_tiles_from_positions(
			grid, move_tiles, weapon_def.min_range, weapon_def.max_range
		):
			if not move_set.has(tile) and not threat_seen.has(tile):
				threat_seen[tile] = true
				attack_tiles.append(tile)
	if not attack_tiles.is_empty():
		attack_tiles.sort_custom(_compare_pos)

	return { "move_tiles": move_tiles, "attack_tiles": attack_tiles }


func is_class_playable(class_id: String) -> bool:
	if class_id == "" or registry == null:
		return false
	var cls_def: ClassDef = registry.get_class_def(class_id)
	if cls_def == null:
		return false
	if RESTRICTED_BOSS_MONSTER_CLASSES.has(class_id):
		return false
	var lower_id: String = class_id.to_lower()
	for keyword: String in RESTRICTED_CLASS_ID_KEYWORDS:
		if lower_id.contains(keyword):
			return false
	if cls_def.tags.has("boss"):
		return false
	return true


func get_allowed_class_ids(unit_id: String) -> Array[String]:
	var allowed: Array[String] = []
	if registry == null:
		return allowed
	var unit: UnitInstance = get_unit(unit_id)
	var starting_class_id: String = _get_unit_starting_class_id(unit)
	var raw_ids: PackedStringArray = registry.list_ids("classes")
	for raw_id: String in raw_ids:
		var class_id: String = raw_id
		if is_class_playable(class_id):
			allowed.append(class_id)
			continue
		if unit == null:
			continue
		if (
			class_id == unit.active_class_id
			or class_id == starting_class_id
			or unit.mastered_classes.has(class_id)
		):
			allowed.append(class_id)
	allowed.sort()
	return allowed


func _get_unit_starting_class_id(unit: UnitInstance) -> String:
	if unit == null or unit.character_id == "":
		return ""
	if registry == null:
		return ""
	var char_def: CharacterDef = registry.get_character_def(unit.character_id)
	if char_def == null:
		return ""
	return char_def.starting_class_id


func find_move_path(unit_id: String, goal: Vector2i) -> Array[Vector2i]:
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null or grid == null:
		return []
	return Pathfinder.find_path(
		grid,
		unit.pos,
		goal,
		unit.get_effective_mov(registry),
		unit.get_movement_type(registry),
		_alliance_group(unit.faction),
		_get_pathfinding_occupied_factions(unit_id)
	)


func get_attackable_tiles(unit_id: String, from_pos: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null or grid == null:
		return []
	var weapon_def: ItemDef = _get_usable_weapon_def(unit)
	if weapon_def == null:
		return []
	var origin: Vector2i = from_pos if from_pos != Vector2i(-1, -1) else unit.pos
	return Pathfinder.get_tiles_in_range(grid, origin, weapon_def.min_range, weapon_def.max_range)


func get_attackable_terrain_tiles(unit_id: String, from_pos: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null or grid == null:
		return result
	var weapon_def: ItemDef = _get_usable_weapon_def(unit)
	if weapon_def == null:
		return result
	var origin: Vector2i = from_pos if from_pos != Vector2i(-1, -1) else unit.pos
	if not grid.is_in_bounds(origin):
		return result

	var in_range: Array[Vector2i] = Pathfinder.get_tiles_in_range(
		grid,
		origin,
		weapon_def.min_range,
		weapon_def.max_range
	)
	for tile: Vector2i in in_range:
		if _can_unit_target_tile(unit, tile, weapon_def, origin):
			result.append(tile)
	return result


func get_terrain_attack_preview(unit_id: String, target_pos: Vector2i) -> Dictionary:
	return CombatResolver.preview_terrain_attack(get_unit(unit_id), target_pos, grid, registry)


func get_attackable_enemy_ids(unit_id: String, from_pos: Vector2i = Vector2i(-1, -1)) -> Array[String]:
	var result: Array[String] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null or grid == null:
		return result
	var weapon_def: ItemDef = _get_usable_weapon_def(unit)
	if weapon_def == null:
		return result

	var origin: Vector2i = from_pos if from_pos != Vector2i(-1, -1) else unit.pos
	if not grid.is_in_bounds(origin):
		return result

	for uid: String in unit_order:
		var other: UnitInstance = get_unit(uid)
		if other == null or not other.alive or not are_factions_hostile(unit.faction, other.faction):
			continue
		if are_factions_allied(unit.faction, "player") and not is_unit_visible_to_player(uid):
			continue
		var dist: int = TacticalGrid.manhattan(origin, other.pos)
		if dist >= weapon_def.min_range and dist <= weapon_def.max_range:
			result.append(uid)

	return result


func get_adjacent_ally_ids(unit_id: String, same_faction_only: bool = true) -> Array[String]:
	var result: Array[String] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive:
		return result

	for uid: String in unit_order:
		if uid == unit_id:
			continue
		var other: UnitInstance = get_unit(uid)
		if other == null or not other.alive:
			continue
		if same_faction_only:
			if other.faction != unit.faction:
				continue
		elif not are_factions_allied(unit.faction, other.faction):
			continue
		if TacticalGrid.manhattan(unit.pos, other.pos) == 1:
			result.append(uid)

	return result


func get_unit_assist_skills(unit_id: String) -> Array[String]:
	var result: Array[String] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null:
		return result
	var class_id: String = unit.active_class_id
	var raw_skills: Variant = null
	if registry != null:
		var cls_def: ClassDef = registry.get_class_def(class_id)
		if cls_def != null:
			raw_skills = cls_def.get("assist_skills")
	if raw_skills is PackedStringArray:
		for raw_sid: String in (raw_skills as PackedStringArray):
			if raw_sid != "" and not result.has(raw_sid):
				result.append(raw_sid)
	elif raw_skills is Array:
		for raw_sid_v: Variant in (raw_skills as Array):
			var raw_sid: String = String(raw_sid_v)
			if raw_sid != "" and not result.has(raw_sid):
				result.append(raw_sid)
	if result.is_empty():
		var fallback_raw: Variant = ASSIST_FALLBACK_SKILLS.get(class_id, [])
		if fallback_raw is Array:
			for raw_sid_v: Variant in (fallback_raw as Array):
				var raw_sid: String = String(raw_sid_v)
				if raw_sid != "" and not result.has(raw_sid):
					result.append(raw_sid)
	return result


func get_assist_targets(
	unit_id: String,
	assist_id: String,
	from_pos: Vector2i = Vector2i(-1, -1)
) -> Array[String]:
	var result: Array[String] = []
	var actor: UnitInstance = get_unit(unit_id)
	if actor == null or not actor.alive or registry == null or grid == null:
		return result
	if not get_unit_assist_skills(unit_id).has(assist_id):
		return result
	var origin: Vector2i = from_pos if from_pos != Vector2i(-1, -1) else actor.pos
	if not grid.is_in_bounds(origin):
		return result

	for uid: String in unit_order:
		if uid == actor.unit_id:
			continue
		var other: UnitInstance = get_unit(uid)
		if other == null or not other.alive:
			continue
		if not are_factions_allied(actor.faction, other.faction):
			continue
		if TacticalGrid.manhattan(origin, other.pos) != 1:
			continue
		match assist_id:
			"shove":
				var dest: Vector2i = other.pos + (other.pos - origin)
				if _is_valid_assist_destination(dest, other):
					result.append(uid)
			"reposition":
				var dest: Vector2i = origin + (origin - other.pos)
				if _is_valid_assist_destination(dest, other):
					result.append(uid)
			"rally":
				result.append(uid)
			"dance":
				if other.faction == actor.faction and other.has_acted and other.active_class_id != "dancer":
					result.append(uid)
	return result


func _is_valid_assist_destination(dest: Vector2i, moving_unit: UnitInstance) -> bool:
	if grid == null or registry == null or moving_unit == null:
		return false
	if not grid.is_in_bounds(dest):
		return false
	if get_unit_at(dest) != null:
		return false
	return grid.get_move_cost(dest, moving_unit.get_movement_type(registry)) >= 0


func get_available_assists(unit_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive:
		return result
	for assist_id: String in get_unit_assist_skills(unit_id):
		var targets: Array[String] = get_assist_targets(unit_id, assist_id)
		if targets.is_empty():
			continue
		var label: String = String(ASSIST_LABELS.get(assist_id, assist_id.capitalize()))
		result.append({
			"id": assist_id,
			"label": label,
			"targets": targets,
		})
	return result


func _can_unit_use_staff(unit: UnitInstance) -> bool:
	if unit == null or registry == null:
		return false
	var cls_def: ClassDef = registry.get_class_def(unit.active_class_id)
	if cls_def == null:
		return false
	return cls_def.can_use_weapon("staff")


func _is_unbroken_staff_inst(unit: UnitInstance, item_inst: ItemInstance) -> bool:
	if item_inst == null or item_inst.is_broken():
		return false
	if not _can_unit_use_staff(unit):
		return false
	var item_def: ItemDef = registry.get_item_def(item_inst.item_id)
	return item_def != null and item_def.is_staff()


func find_usable_staff_bag_index(unit: UnitInstance) -> int:
	if unit == null or registry == null:
		return -1
	if not _can_unit_use_staff(unit):
		return -1
	var equipped: ItemInstance = unit.get_equipped_weapon()
	if _is_unbroken_staff_inst(unit, equipped):
		return -2
	for i: int in range(unit.bag.size()):
		var bag_item: ItemInstance = unit.bag[i]
		if bag_item == null or bag_item.is_broken():
			continue
		var item_def: ItemDef = registry.get_item_def(bag_item.item_id)
		if item_def != null and item_def.is_staff():
			return i
	return -1


func _get_usable_staff_def_and_bag_index(unit: UnitInstance) -> Dictionary:
	var bag_index: int = find_usable_staff_bag_index(unit)
	if bag_index == -1:
		return { "ok": false, "error": "Unit has no usable staff.", "item_def": null, "bag_index": -1 }
	var staff_item_id: String = ""
	if bag_index == -2:
		var equipped: ItemInstance = unit.get_equipped_weapon()
		if equipped != null:
			staff_item_id = equipped.item_id
	elif bag_index >= 0 and bag_index < unit.bag.size():
		var bag_item: ItemInstance = unit.bag[bag_index]
		if bag_item != null:
			staff_item_id = bag_item.item_id
	var staff_def: ItemDef = registry.get_item_def(staff_item_id) if staff_item_id != "" else null
	if staff_def == null or not staff_def.is_staff():
		return { "ok": false, "error": "Unit has no usable staff.", "item_def": null, "bag_index": -1 }
	return { "ok": true, "error": "", "item_def": staff_def, "bag_index": bag_index }


func get_healable_ally_ids(unit_id: String, from_pos: Vector2i = Vector2i(-1, -1)) -> Array[String]:
	var result: Array[String] = []
	var unit: UnitInstance = get_unit(unit_id)
	if unit == null or not unit.alive or registry == null:
		return result
	var staff_info: Dictionary = _get_usable_staff_def_and_bag_index(unit)
	if not bool(staff_info.get("ok", false)):
		return result
	var staff_def: ItemDef = staff_info.get("item_def", null) as ItemDef
	if staff_def == null:
		return result
	var origin: Vector2i = from_pos if from_pos != Vector2i(-1, -1) else unit.pos
	for uid: String in unit_order:
		var other: UnitInstance = get_unit(uid)
		if other == null or not other.alive:
			continue
		if other.unit_id == unit.unit_id:
			continue
		if not are_factions_allied(unit.faction, other.faction):
			continue
		var dist: int = TacticalGrid.manhattan(origin, other.pos)
		if dist < staff_def.min_range or dist > staff_def.max_range:
			continue
		if other.hp < other.get_max_hp(registry):
			result.append(uid)
	return result


## Weapons whose range counts as a threat. Enemies switch weapons for free, so their bag counts too.
func _get_threat_weapon_defs(unit: UnitInstance) -> Array[ItemDef]:
	var defs: Array[ItemDef] = []
	var equipped: ItemDef = _get_usable_weapon_def(unit)
	if equipped != null:
		defs.append(equipped)
	if unit != null and are_factions_hostile(unit.faction, "player"):
		for inst: ItemInstance in unit.bag:
			if inst == null or inst.is_broken():
				continue
			var d: ItemDef = registry.get_item_def(inst.item_id)
			if d != null and d.is_weapon() and not d.is_staff() and unit.can_equip_item(d, "weapon", registry):
				defs.append(d)
	return defs


func get_danger_zone(faction: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if grid == null or registry == null:
		return result

	var seen: Dictionary = {}
	var fog_culling: bool = is_fog_enabled() and not are_factions_allied(faction, "player")
	for unit: UnitInstance in get_faction_units(faction, true):
		if fog_culling and not is_unit_visible_to_player(unit.unit_id):
			continue
		var weapon_defs: Array[ItemDef] = _get_threat_weapon_defs(unit)
		if weapon_defs.is_empty():
			continue
		var reachable: Dictionary = get_reachable_tiles(unit.unit_id, true)
		var positions: Array[Vector2i] = []
		for key: Variant in reachable.keys():
			positions.append(key as Vector2i)
		for weapon_def: ItemDef in weapon_defs:
			for tile: Vector2i in Pathfinder.get_attackable_tiles_from_positions(
				grid, positions, weapon_def.min_range, weapon_def.max_range
			):
				if not seen.has(tile):
					seen[tile] = true
					result.append(tile)

	result.sort_custom(_compare_pos)
	return result


func serialize_snapshot() -> Dictionary:
	var order_copy: Array[String] = []
	var serialized_units: Dictionary = {}
	for uid: String in unit_order:
		order_copy.append(uid)
		var unit: UnitInstance = get_unit(uid)
		if unit != null:
			serialized_units[uid] = unit.serialize()

	var log_copy: Array[Dictionary] = []
	for entry: Dictionary in command_log:
		log_copy.append(entry.duplicate(true))

	var rng_snap: Dictionary = rng.serialize() if rng != null else {}
	if rng_snap.has("seed"):
		rng_snap["seed_str"] = str(int(rng_snap["seed"]))
	if rng_snap.has("state"):
		rng_snap["state_str"] = str(int(rng_snap["state"]))

	var triggered_copy: Array[int] = []
	for entry_idx: int in _triggered_reinforcements:
		triggered_copy.append(entry_idx)

	var explored_out: Array[Dictionary] = []
	for pos_i: Vector2i in _explored_tiles:
		explored_out.append({ "x": pos_i.x, "y": pos_i.y })

	return {
		"map_id": map_id,
		"grid_overrides": grid.serialize_overrides() if grid != null else {},
		"rng": rng_snap,
		"scheduler": scheduler.serialize() if scheduler != null else {},
		"unit_order": order_copy,
		"units": serialized_units,
		"battle_over": battle_over,
		"winner_faction": winner_faction,
		"difficulty_id": difficulty_id,
		"used_rollback": used_rollback,
		"support_bonds": support_bonds.duplicate(true),
		"triggered_reinforcements": triggered_copy,
		"explored_tiles": explored_out,
		"command_log": log_copy,
	}


func restore_snapshot(snap: Dictionary) -> void:
	_undo_stack.clear()
	_apply_snapshot(snap)


func _apply_snapshot(snap: Dictionary) -> void:
	var snap_map_id: String = String(snap.get("map_id", map_id))
	map_id = snap_map_id

	if registry != null and map_id != "" and (grid == null or grid.map_id != map_id):
		var map_def: MapDef = registry.get_map_def(map_id)
		if map_def != null:
			if grid == null:
				grid = TacticalGrid.new()
			grid.setup(map_def, registry)

	if grid != null:
		var raw_overrides: Variant = snap.get("grid_overrides", {})
		if raw_overrides is Dictionary:
			grid.deserialize_overrides(raw_overrides as Dictionary)
		else:
			grid.deserialize_overrides({})

	if rng == null:
		rng = BattleRng.new()
	var raw_rng: Variant = snap.get("rng", {})
	if raw_rng is Dictionary:
		var rng_data: Dictionary = (raw_rng as Dictionary).duplicate(true)
		if rng_data.has("seed_str") and String(rng_data["seed_str"]).is_valid_int():
			rng_data["seed"] = String(rng_data["seed_str"]).to_int()
		if rng_data.has("state_str") and String(rng_data["state_str"]).is_valid_int():
			rng_data["state"] = String(rng_data["state_str"]).to_int()
		rng.deserialize(rng_data)

	units.clear()
	unit_order.clear()
	var raw_units: Variant = snap.get("units", {})
	var raw_order: Variant = snap.get("unit_order", [])
	if raw_order is Array:
		for entry: Variant in (raw_order as Array):
			var uid: String = String(entry)
			if uid != "" and not unit_order.has(uid):
				unit_order.append(uid)

	if raw_units is Dictionary:
		var units_dict: Dictionary = raw_units as Dictionary
		for key: Variant in units_dict.keys():
			var uid: String = String(key)
			var udata: Variant = units_dict[key]
			if udata is Dictionary:
				var restored_unit: UnitInstance = UnitInstance.deserialize(udata as Dictionary)
				units[uid] = restored_unit
				if not unit_order.has(uid):
					unit_order.append(uid)

	if scheduler == null:
		scheduler = PhaseTurnScheduler.new()
	var raw_sched: Variant = snap.get("scheduler", {})
	if raw_sched is Dictionary:
		scheduler.deserialize(raw_sched as Dictionary)

	battle_over = bool(snap.get("battle_over", false))
	winner_faction = String(snap.get("winner_faction", ""))
	used_rollback = bool(snap.get("used_rollback", false))
	if snap.has("difficulty_id"):
		var restored_difficulty: String = String(snap.get("difficulty_id", "normal"))
		difficulty_id = restored_difficulty if restored_difficulty != "" else "normal"

	support_bonds.clear()
	var raw_support_bonds: Variant = snap.get("support_bonds", {})
	if raw_support_bonds is Dictionary:
		set_support_bonds(raw_support_bonds as Dictionary)

	_triggered_reinforcements.clear()
	var raw_triggered: Variant = snap.get("triggered_reinforcements", [])
	if raw_triggered is Array:
		for entry: Variant in (raw_triggered as Array):
			var entry_idx: int = int(entry)
			if entry_idx >= 0 and not _triggered_reinforcements.has(entry_idx):
				_triggered_reinforcements.append(entry_idx)

	_restore_explored_tiles(snap.get("explored_tiles", []))

	command_log.clear()
	var raw_log: Variant = snap.get("command_log", [])
	if raw_log is Array:
		for entry: Variant in (raw_log as Array):
			if entry is Dictionary:
				command_log.append((entry as Dictionary).duplicate(true))


func _validate_move(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	if actor.has_moved:
		return { "ok": false, "error": "Unit '%s' has already moved this turn." % actor.unit_id }

	var path: Array[Vector2i] = _extract_path(payload)
	if path.is_empty():
		return { "ok": false, "error": "Move path is empty." }
	if path[0] != actor.pos:
		return {
			"ok": false,
			"error": "Move path must start at actor position %s, got %s." % [str(actor.pos), str(path[0])],
		}

	var check: Dictionary = Pathfinder.validate_path(
		grid,
		path,
		actor.get_effective_mov(registry),
		actor.get_movement_type(registry),
		_alliance_group(actor.faction),
		_get_pathfinding_occupied_factions(actor.unit_id)
	)
	if not bool(check.get("ok", false)):
		return { "ok": false, "error": String(check.get("error", "Invalid move path.")) }

	return { "ok": true, "error": "" }


func _validate_attack(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var target_id: String = String(payload.get("target_id", ""))
	if target_id == "":
		return { "ok": false, "error": "Missing target_id for attack." }

	var target: UnitInstance = get_unit(target_id)
	if target == null:
		return { "ok": false, "error": "Unknown target unit '%s'." % target_id }
	if not target.alive:
		return { "ok": false, "error": "Target unit '%s' is already defeated." % target_id }
	if are_factions_allied(actor.faction, target.faction):
		return { "ok": false, "error": "Cannot attack allied unit '%s'." % target_id }
	if are_factions_allied(actor.faction, "player") and not is_unit_visible_to_player(target_id):
		return { "ok": false, "error": "Target is hidden by fog of war." }

	var weapon_def: ItemDef = _get_usable_weapon_def(actor)
	if weapon_def == null:
		return { "ok": false, "error": "Unit '%s' has no usable equipped weapon." % actor.unit_id }

	var dist: int = TacticalGrid.manhattan(actor.pos, target.pos)
	if dist < weapon_def.min_range or dist > weapon_def.max_range:
		return {
			"ok": false,
			"error": "Target '%s' at distance %d is out of weapon range [%d..%d]." % [
				target_id, dist, weapon_def.min_range, weapon_def.max_range
			],
		}

	return { "ok": true, "error": "" }


func _validate_attack_terrain(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var target_pos: Vector2i = _extract_pos(payload, "target_pos")
	if grid == null or not grid.is_in_bounds(target_pos):
		return { "ok": false, "error": "Target tile %s is out of bounds." % str(target_pos) }

	var weapon_def: ItemDef = _get_usable_weapon_def(actor)
	if weapon_def == null:
		return { "ok": false, "error": "Unit '%s' has no usable equipped weapon." % actor.unit_id }

	var dist: int = TacticalGrid.manhattan(actor.pos, target_pos)
	if dist < weapon_def.min_range or dist > weapon_def.max_range:
		return {
			"ok": false,
			"error": "Target tile %s at distance %d is out of weapon range [%d..%d]." % [
				str(target_pos), dist, weapon_def.min_range, weapon_def.max_range
			],
		}

	if not grid.is_tile_targetable(target_pos, weapon_def):
		return {
			"ok": false,
			"error": "Tile %s cannot be targeted with '%s'." % [str(target_pos), weapon_def.id],
		}

	var preview: Dictionary = CombatResolver.preview_terrain_attack(actor, target_pos, grid, registry)
	if not bool(preview.get("ok", false)):
		return { "ok": false, "error": String(preview.get("error", "Cannot attack terrain.")) }

	if bool(preview.get("will_transform", false)):
		var occupant: UnitInstance = get_unit_at(target_pos)
		if occupant != null and occupant.alive:
			var to_tid: String = String(preview.get("to_terrain_id", ""))
			var to_tdef: TerrainDef = registry.get_terrain(to_tid)
			if to_tdef == null or to_tdef.get_move_cost(occupant.get_movement_type(registry)) < 0:
				return { "ok": false, "error": "Cannot collapse terrain under occupying unit." }

	return { "ok": true, "error": "" }


func _can_unit_target_tile(
	unit: UnitInstance,
	target_pos: Vector2i,
	weapon_def: ItemDef,
	from_pos: Vector2i = Vector2i(-1, -1)
) -> bool:
	if unit == null or not unit.alive or grid == null or registry == null or weapon_def == null:
		return false
	if not grid.is_in_bounds(target_pos):
		return false
	var origin: Vector2i = from_pos if from_pos != Vector2i(-1, -1) else unit.pos
	var dist: int = TacticalGrid.manhattan(origin, target_pos)
	if dist < weapon_def.min_range or dist > weapon_def.max_range:
		return false
	if not grid.is_tile_targetable(target_pos, weapon_def):
		return false

	var preview: Dictionary = CombatResolver.preview_terrain_attack(unit, target_pos, grid, registry, origin)
	if not bool(preview.get("ok", false)):
		return false

	if bool(preview.get("will_transform", false)):
		var occupant: UnitInstance = get_unit_at(target_pos)
		if occupant != null and occupant.alive:
			var to_tid: String = String(preview.get("to_terrain_id", ""))
			var to_tdef: TerrainDef = registry.get_terrain(to_tid)
			if to_tdef == null or to_tdef.get_move_cost(occupant.get_movement_type(registry)) < 0:
				return false

	return true


func _validate_equip_gear(actor: UnitInstance, slot_id: String, bag_index: int) -> Dictionary:
	if slot_id == "":
		return { "ok": false, "error": "Missing equipment slot_id." }
	if bag_index < 0 or bag_index >= actor.bag.size():
		return { "ok": false, "error": "Invalid bag index %d." % bag_index }

	var candidate: ItemInstance = actor.bag[bag_index]
	if candidate == null:
		return { "ok": false, "error": "Bag slot %d is empty." % bag_index }
	if candidate.is_broken():
		return { "ok": false, "error": "Cannot equip broken item '%s'." % candidate.item_id }

	var item_def: ItemDef = registry.get_item_def(candidate.item_id)
	if item_def == null:
		return { "ok": false, "error": "Unknown item definition '%s'." % candidate.item_id }
	if not actor.can_equip_item(item_def, slot_id, registry):
		return {
			"ok": false,
			"error": "Unit '%s' cannot equip '%s' in slot '%s'." % [actor.unit_id, candidate.item_id, slot_id],
		}

	return { "ok": true, "error": "" }


func _validate_unequip_gear(actor: UnitInstance, slot_id: String) -> Dictionary:
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		return { "ok": false, "error": "Missing RulesetDef." }
	if slot_id == "" or (not actor.equipment.has(slot_id) and not ruleset.equipment_slots.has(slot_id)):
		return { "ok": false, "error": "Unknown equipment slot '%s'." % slot_id }
	if actor.get_equipped(slot_id) == null:
		return { "ok": false, "error": "Equipment slot '%s' is empty." % slot_id }
	if actor.bag.size() >= ruleset.bag_capacity:
		return {
			"ok": false,
			"error": "Inventory bag is full (capacity %d)." % ruleset.bag_capacity,
		}
	return { "ok": true, "error": "" }


func _get_curable_statuses(item_def: ItemDef) -> Array[String]:
	var curable: Array[String] = []
	if item_def != null:
		var raw_statuses: Variant = item_def.effect.get("statuses", [])
		if raw_statuses is Array:
			for raw_status: Variant in (raw_statuses as Array):
				var status_id: String = String(raw_status).strip_edges()
				if status_id != "" and not curable.has(status_id):
					curable.append(status_id)
		elif raw_statuses is PackedStringArray:
			for raw_status: String in (raw_statuses as PackedStringArray):
				var status_id: String = raw_status.strip_edges()
				if status_id != "" and not curable.has(status_id):
					curable.append(status_id)
	if curable.is_empty():
		curable.append("poison")
		curable.append("slow")
	return curable


func _validate_use_item(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var bag_index: int = int(payload.get("bag_index", -1))
	if bag_index < 0 or bag_index >= actor.bag.size():
		return { "ok": false, "error": "Invalid bag index %d." % bag_index }

	var item_inst: ItemInstance = actor.bag[bag_index]
	if item_inst == null:
		return { "ok": false, "error": "Bag slot %d is empty." % bag_index }
	if item_inst.is_broken():
		return { "ok": false, "error": "Item '%s' has no uses left." % item_inst.item_id }

	var item_def: ItemDef = registry.get_item_def(item_inst.item_id)
	if item_def == null or not item_def.is_consumable():
		return { "ok": false, "error": "Item '%s' is not a consumable." % item_inst.item_id }

	var effect_type: String = String(item_def.effect.get("type", ""))
	if effect_type != "heal_hp" and effect_type != "apply_status" and effect_type != "cure_status":
		return { "ok": false, "error": "Unsupported consumable effect '%s'." % effect_type }

	var target_id: String = String(payload.get("target_id", ""))
	if target_id == "":
		target_id = actor.unit_id
	var target: UnitInstance = get_unit(target_id)
	if target == null or not target.alive:
		return { "ok": false, "error": "Invalid consumable target '%s'." % target_id }
	if not are_factions_allied(actor.faction, target.faction):
		return { "ok": false, "error": "Cannot use item on hostile unit '%s'." % target_id }
	if target.unit_id != actor.unit_id and TacticalGrid.manhattan(actor.pos, target.pos) != 1:
		return { "ok": false, "error": "Target '%s' must be self or adjacent ally." % target_id }

	if effect_type == "heal_hp":
		if int(item_def.effect.get("amount", 0)) <= 0:
			return { "ok": false, "error": "Consumable '%s' has non-positive heal amount." % item_def.id }
		if target.hp >= target.get_max_hp(registry):
			return { "ok": false, "error": "Target '%s' is already at full HP." % target_id }
	elif effect_type == "apply_status":
		var raw_status: Variant = item_def.effect.get("status", {})
		if not (raw_status is Dictionary):
			return { "ok": false, "error": "Consumable '%s' has invalid status effect." % item_def.id }
		var status_dict: Dictionary = raw_status as Dictionary
		var status_id: String = String(status_dict.get("id", ""))
		var status_turns: int = int(status_dict.get("turns", 0))
		if status_id == "" or status_turns <= 0:
			return { "ok": false, "error": "Consumable '%s' has invalid status definition." % item_def.id }
	else:
		var curable: Array[String] = _get_curable_statuses(item_def)
		var has_curable: bool = false
		for status_id: String in curable:
			if target.has_status(status_id):
				has_curable = true
				break
		if not has_curable:
			return { "ok": false, "error": "Target has no curable status effects." }

	return { "ok": true, "error": "" }


func _resolve_staff_for_heal(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var empty_result: Dictionary = {
		"ok": false,
		"error": "",
		"item_inst": null,
		"item_def": null,
		"bag_index": -1,
	}
	if actor == null or registry == null:
		empty_result["error"] = "Invalid heal actor."
		return empty_result
	if not _can_unit_use_staff(actor):
		empty_result["error"] = "Unit '%s' cannot use staves." % actor.unit_id
		return empty_result

	var requested_bag_index: int = int(payload.get("bag_index", -1))
	if requested_bag_index >= 0:
		if requested_bag_index >= actor.bag.size():
			empty_result["error"] = "Invalid bag index %d." % requested_bag_index
			return empty_result
		var bag_item: ItemInstance = actor.bag[requested_bag_index]
		if bag_item == null or bag_item.is_broken():
			empty_result["error"] = "Bag slot %d does not contain an unbroken staff." % requested_bag_index
			return empty_result
		var bag_def: ItemDef = registry.get_item_def(bag_item.item_id)
		if bag_def == null or not bag_def.is_staff():
			empty_result["error"] = "Item '%s' is not a staff." % bag_item.item_id
			return empty_result
		return {
			"ok": true,
			"error": "",
			"item_inst": bag_item,
			"item_def": bag_def,
			"bag_index": requested_bag_index,
		}

	var equipped: ItemInstance = actor.get_equipped_weapon()
	if equipped != null and not equipped.is_broken():
		var equipped_def: ItemDef = registry.get_item_def(equipped.item_id)
		if equipped_def != null and equipped_def.is_staff():
			return {
				"ok": true,
				"error": "",
				"item_inst": equipped,
				"item_def": equipped_def,
				"bag_index": -2,
			}

	var fallback_index: int = find_usable_staff_bag_index(actor)
	if fallback_index >= 0:
		var fallback_item: ItemInstance = actor.bag[fallback_index]
		var fallback_def: ItemDef = registry.get_item_def(fallback_item.item_id)
		if fallback_def != null and fallback_def.is_staff():
			return {
				"ok": true,
				"error": "",
				"item_inst": fallback_item,
				"item_def": fallback_def,
				"bag_index": fallback_index,
			}

	empty_result["error"] = "Unit '%s' has no usable staff." % actor.unit_id
	return empty_result


func _validate_heal(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var staff_res: Dictionary = _resolve_staff_for_heal(actor, payload)
	if not bool(staff_res.get("ok", false)):
		return { "ok": false, "error": String(staff_res.get("error", "No usable staff.")) }
	var staff_def: ItemDef = staff_res.get("item_def", null) as ItemDef
	if staff_def == null:
		return { "ok": false, "error": "No usable staff." }

	var target_id: String = String(payload.get("target_id", ""))
	if target_id == "":
		return { "ok": false, "error": "Missing target_id for heal." }
	var target: UnitInstance = get_unit(target_id)
	if target == null or not target.alive:
		return { "ok": false, "error": "Invalid heal target '%s'." % target_id }
	if target.unit_id == actor.unit_id:
		return { "ok": false, "error": "Unit '%s' cannot heal itself with a staff." % actor.unit_id }
	if not are_factions_allied(actor.faction, target.faction):
		return { "ok": false, "error": "Cannot heal hostile unit '%s'." % target_id }
	if target.hp >= target.get_max_hp(registry):
		return { "ok": false, "error": "Target '%s' is already at full HP." % target_id }
	var dist: int = TacticalGrid.manhattan(actor.pos, target.pos)
	if dist < staff_def.min_range or dist > staff_def.max_range:
		return {
			"ok": false,
			"error": "Target '%s' at distance %d is out of staff range [%d..%d]." % [
				target_id, dist, staff_def.min_range, staff_def.max_range
			],
		}

	return { "ok": true, "error": "" }


func _validate_swap_positions(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	if not can_swap_formation():
		return { "ok": false, "error": "Formation swaps are only available during Turn 1 Player Phase." }
	var partner_id: String = String(payload.get("partner_id", ""))
	if partner_id == "" or partner_id == actor.unit_id:
		return { "ok": false, "error": "Invalid swap partner '%s'." % partner_id }
	var partner: UnitInstance = get_unit(partner_id)
	if partner == null or not partner.alive:
		return { "ok": false, "error": "Swap partner '%s' is unavailable." % partner_id }
	if actor.faction != "player" or partner.faction != "player":
		return { "ok": false, "error": "Formation swaps require two player units." }
	if actor.has_moved or actor.has_acted or partner.has_moved or partner.has_acted:
		return { "ok": false, "error": "Formation swap requires both units to be unused this turn." }
	if grid == null:
		return { "ok": false, "error": "Battle grid is unavailable." }
	if grid.get_move_cost(partner.pos, actor.get_movement_type(registry)) < 0:
		return { "ok": false, "error": "Actor cannot stand on partner tile." }
	if grid.get_move_cost(actor.pos, partner.get_movement_type(registry)) < 0:
		return { "ok": false, "error": "Partner cannot stand on actor tile." }
	return { "ok": true, "error": "" }


func _validate_trade(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var partner_id: String = String(payload.get("partner_id", ""))
	if partner_id == "" or partner_id == actor.unit_id:
		return { "ok": false, "error": "Invalid trade partner '%s'." % partner_id }

	var partner: UnitInstance = get_unit(partner_id)
	if partner == null or not partner.alive:
		return { "ok": false, "error": "Trade partner '%s' is unavailable." % partner_id }
	if partner.faction != actor.faction:
		return { "ok": false, "error": "Cannot trade with non-allied unit '%s'." % partner_id }
	if TacticalGrid.manhattan(actor.pos, partner.pos) != 1:
		return { "ok": false, "error": "Trade partner '%s' must be adjacent." % partner_id }

	var give_index: int = int(payload.get("give_index", -1))
	var take_index: int = int(payload.get("take_index", -1))
	if give_index < 0 and take_index < 0:
		return { "ok": false, "error": "Trade requires at least one valid give_index or take_index." }

	if give_index >= 0:
		if give_index >= actor.bag.size() or actor.bag[give_index] == null:
			return { "ok": false, "error": "Invalid actor give_index %d." % give_index }
	if take_index >= 0:
		if take_index >= partner.bag.size() or partner.bag[take_index] == null:
			return { "ok": false, "error": "Invalid partner take_index %d." % take_index }

	var ruleset: RulesetDef = registry.get_ruleset()
	var cap: int = ruleset.bag_capacity if ruleset != null else 6
	if give_index >= 0 and take_index < 0 and partner.bag.size() >= cap:
		return { "ok": false, "error": "Partner '%s' bag is full (capacity %d)." % [partner_id, cap] }
	if take_index >= 0 and give_index < 0 and actor.bag.size() >= cap:
		return { "ok": false, "error": "Actor '%s' bag is full (capacity %d)." % [actor.unit_id, cap] }

	return { "ok": true, "error": "" }


func _validate_assist(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var assist_id: String = String(payload.get("assist_id", ""))
	if assist_id == "":
		return { "ok": false, "error": "Missing assist_id for assist." }
	if not get_unit_assist_skills(actor.unit_id).has(assist_id):
		return {
			"ok": false,
			"error": "Unit '%s' cannot use assist '%s'." % [actor.unit_id, assist_id],
		}
	var target_id: String = String(payload.get("target_id", ""))
	if target_id == "":
		return { "ok": false, "error": "Missing target_id for assist." }
	var targets: Array[String] = get_assist_targets(actor.unit_id, assist_id)
	if not targets.has(target_id):
		return {
			"ok": false,
			"error": "Invalid target '%s' for assist '%s'." % [target_id, assist_id],
		}
	return { "ok": true, "error": "" }


func _execute_move(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var path: Array[Vector2i] = _extract_path(payload)
	var from_pos: Vector2i = actor.pos
	var dest: Vector2i = path[path.size() - 1]
	actor.pos = dest
	actor.has_moved = true

	var path_copy: Array[Vector2i] = []
	for step: Vector2i in path:
		path_copy.append(step)

	events.append({
		"type": "unit_moved",
		"unit_id": actor.unit_id,
		"from": from_pos,
		"to": dest,
		"path": path_copy,
	})


func _execute_attack(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var target: UnitInstance = get_unit(String(payload.get("target_id", "")))
	var combat_events: Array[Dictionary] = CombatResolver.resolve(
		actor,
		target,
		grid,
		registry,
		rng,
		get_all_units(true),
		support_bonds
	)
	for ev: Dictionary in combat_events:
		events.append(ev)

	if actor != null and actor.alive and are_factions_allied(actor.faction, "player"):
		for other: UnitInstance in get_all_units(true):
			if other == null or other.unit_id == actor.unit_id:
				continue
			if not are_factions_allied(other.faction, "player"):
				continue
			if TacticalGrid.manhattan(actor.pos, other.pos) == 1:
				_award_bond_pair(actor, other, 5, events)

	_apply_combat_end_skills(actor, target, events)
	scheduler.on_unit_acted(actor)
	_check_battle_over(events)
	if not battle_over:
		_advance_phase_if_needed(events)


## on_combat_end skills of the unit that started the fight, if it is still standing.
func _apply_combat_end_skills(
	actor: UnitInstance,
	target: UnitInstance,
	events: Array[Dictionary]
) -> void:
	if actor == null or not actor.alive or target == null or grid == null or registry == null:
		return
	var weapon_def: ItemDef = _get_usable_weapon_def(actor)
	var ctx: Dictionary = {
		"is_attacker": true,
		"is_defender": false,
		"terrain_id": grid.get_terrain_id(actor.pos),
		"weapon_category": weapon_def.weapon_category if weapon_def != null else "",
		"target": target,
		"target_tags": target.get_tags(registry),
		"adjacent_allies": get_adjacent_ally_ids(actor.unit_id, false).size(),
		"distance": TacticalGrid.manhattan(actor.pos, target.pos),
		"elevation_diff": grid.get_elevation(actor.pos) - grid.get_elevation(target.pos),
	}
	var trigger_list: Array[String] = ["on_combat_end"]
	var mods: Dictionary = ModifierEngine.evaluate_triggers(trigger_list, actor, ctx, registry)["mods"] as Dictionary
	var steps: int = roundi(ModifierEngine.apply_stat(0.0, mods, "step_back"))
	if steps <= 0:
		return
	var from_pos: Vector2i = actor.pos
	var path: Array[Vector2i] = [from_pos]
	path.append_array(CombatResolver.get_step_back_path(
		actor, target.pos, steps, grid, registry, get_all_units(true)
	))
	if path.size() < 2:
		return
	actor.pos = path[path.size() - 1]
	events.append({
		"type": "unit_moved",
		"unit_id": actor.unit_id,
		"from": from_pos,
		"to": actor.pos,
		"path": path,
		"reason": "step_back",
	})


func _execute_attack_terrain(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var target_pos: Vector2i = _extract_pos(payload, "target_pos")
	var terrain_events: Array[Dictionary] = CombatResolver.resolve_terrain_attack(
		actor,
		target_pos,
		grid,
		registry,
		rng
	)
	for ev: Dictionary in terrain_events:
		events.append(ev)

	scheduler.on_unit_acted(actor)
	_check_battle_over(events)
	if not battle_over:
		_advance_phase_if_needed(events)


func _execute_equip_weapon(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var bag_index: int = int(payload.get("bag_index", -1))
	var res: Dictionary = actor.swap_weapon_from_bag(bag_index, registry)
	var equipped: ItemInstance = actor.get_equipped_weapon()
	var item_id: String = equipped.item_id if equipped != null else ""
	var ended_turn: bool = bool(res.get("ends_turn", false))

	events.append({
		"type": "weapon_equipped",
		"unit_id": actor.unit_id,
		"item_id": item_id,
		"bag_index": bag_index,
		"ended_turn": ended_turn,
	})

	if ended_turn:
		scheduler.on_unit_acted(actor)
		_advance_phase_if_needed(events)


func _execute_equip_gear(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var slot_id: String = String(payload.get("slot_id", ""))
	var bag_index: int = int(payload.get("bag_index", -1))
	var res: Dictionary = actor.equip_gear_from_bag(slot_id, bag_index, registry)
	var equipped: ItemInstance = actor.get_equipped(slot_id)
	var item_id: String = equipped.item_id if equipped != null else ""
	var ended_turn: bool = bool(res.get("ends_turn", false))

	events.append({
		"type": "gear_equipped",
		"unit_id": actor.unit_id,
		"slot_id": slot_id,
		"item_id": item_id,
		"bag_index": bag_index,
		"ended_turn": ended_turn,
	})

	if ended_turn:
		scheduler.on_unit_acted(actor)
		_advance_phase_if_needed(events)


func _validate_change_class(actor: UnitInstance, payload: Dictionary) -> Dictionary:
	var new_class_id: String = String(payload.get("class_id", ""))
	if new_class_id == "":
		return { "ok": false, "error": "Target class_id is required." }
	if new_class_id == actor.active_class_id:
		return { "ok": false, "error": "Unit is already class '%s'." % new_class_id }
	var cls_def: ClassDef = registry.get_class_def(new_class_id)
	if cls_def == null:
		return { "ok": false, "error": "Unknown class '%s'." % new_class_id }
	if (
		actor.faction == "player"
		and not is_class_playable(new_class_id)
		and new_class_id != actor.active_class_id
		and new_class_id != _get_unit_starting_class_id(actor)
		and not actor.mastered_classes.has(new_class_id)
	):
		return {
			"ok": false,
			"error": "Class '%s' is not available for player class change." % cls_def.name,
		}
	# Check terrain passability for new movement type on current tile.
	if grid != null and grid.get_move_cost(actor.pos, cls_def.movement_type) < 0:
		return { "ok": false, "error": "Class '%s' cannot stand on current terrain." % cls_def.name }
	# Check that full bag won't block stowing an incompatible weapon.
	var cur_wep: ItemInstance = actor.get_equipped_weapon()
	if cur_wep != null and not cur_wep.is_broken():
		var wdef: ItemDef = registry.get_item_def(cur_wep.item_id)
		if wdef != null and not cls_def.can_use_weapon(wdef.weapon_category):
			var ruleset: RulesetDef = registry.get_ruleset()
			var cap: int = ruleset.bag_capacity if ruleset != null else 6
			var has_compat_in_bag: bool = false
			for bitem: ItemInstance in actor.bag:
				if bitem != null and not bitem.is_broken():
					var bdef: ItemDef = registry.get_item_def(bitem.item_id)
					if bdef != null and bdef.is_weapon() and cls_def.can_use_weapon(bdef.weapon_category):
						has_compat_in_bag = true
						break
			if actor.bag.size() >= cap and not has_compat_in_bag:
				return { "ok": false, "error": "Bag is full; cannot stow incompatible weapon during class change." }
	return { "ok": true, "error": "" }


func _execute_change_class(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var prev_class_id: String = actor.active_class_id
	var new_class_id: String = String(payload.get("class_id", ""))
	if actor.change_class(new_class_id, registry):
		events.append({
			"type": "class_changed",
			"unit_id": actor.unit_id,
			"from_class_id": prev_class_id,
			"to_class_id": new_class_id,
		})


func _execute_unequip_gear(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var slot_id: String = String(payload.get("slot_id", ""))
	var prev_item: ItemInstance = actor.get_equipped(slot_id)
	var item_id: String = prev_item.item_id if prev_item != null else ""
	var res: Dictionary = actor.unequip_gear_to_bag(slot_id, registry)
	var ended_turn: bool = bool(res.get("ends_turn", false))

	events.append({
		"type": "gear_unequipped",
		"unit_id": actor.unit_id,
		"slot_id": slot_id,
		"item_id": item_id,
		"ended_turn": ended_turn,
	})

	if ended_turn:
		scheduler.on_unit_acted(actor)
		_advance_phase_if_needed(events)


func _execute_use_item(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var bag_index: int = int(payload.get("bag_index", -1))
	var target_id: String = String(payload.get("target_id", ""))
	if target_id == "":
		target_id = actor.unit_id
	var target: UnitInstance = get_unit(target_id)
	var item_inst: ItemInstance = actor.bag[bag_index]
	var item_def: ItemDef = registry.get_item_def(item_inst.item_id)

	var effect_type: String = String(item_def.effect.get("type", ""))
	var hp_before: int = target.hp
	var healed: int = 0
	var applied_status: Dictionary = {}
	var cured_statuses: Array[String] = []
	if effect_type == "heal_hp":
		var amount: int = int(item_def.effect.get("amount", 0))
		var max_hp: int = target.get_max_hp(registry)
		target.hp = mini(max_hp, target.hp + amount)
		healed = target.hp - hp_before
	elif effect_type == "apply_status":
		var raw_status: Variant = item_def.effect.get("status", {})
		if raw_status is Dictionary:
			var status_dict: Dictionary = raw_status as Dictionary
			var status_id: String = String(status_dict.get("id", ""))
			var status_turns: int = int(status_dict.get("turns", 0))
			var status_potency: int = int(status_dict.get("potency", 0))
			target.add_status(status_id, status_turns, status_potency)
			applied_status = {
				"id": status_id,
				"turns": status_turns,
				"potency": status_potency,
			}
	elif effect_type == "cure_status":
		var curable: Array[String] = _get_curable_statuses(item_def)
		var target_status_ids: Array[String] = target.get_status_ids()
		for status_id: String in target_status_ids:
			if curable.has(status_id):
				target.remove_status(status_id)
				cured_statuses.append(status_id)

	var used_item_id: String = item_inst.item_id
	var depleted: bool = item_inst.consume_use(1)
	var remaining_uses: int = item_inst.uses
	if depleted or item_inst.is_broken():
		actor.bag.remove_at(bag_index)

	events.append({
		"type": "item_used",
		"unit_id": actor.unit_id,
		"target_id": target.unit_id,
		"item_id": used_item_id,
		"effect_type": effect_type,
		"amount": healed,
		"hp_before": hp_before,
		"hp_after": target.hp,
		"remaining_uses": remaining_uses,
		"depleted": depleted,
	})

	if effect_type == "apply_status" and not applied_status.is_empty():
		events.append({
			"type": "status_applied",
			"unit_id": target.unit_id,
			"source_id": actor.unit_id,
			"status_id": String(applied_status.get("id", "")),
			"turns": int(applied_status.get("turns", 0)),
			"potency": int(applied_status.get("potency", 0)),
		})
	elif effect_type == "cure_status":
		events.append({
			"type": "status_cured",
			"unit_id": actor.unit_id,
			"target_id": target.unit_id,
			"item_id": item_def.id,
			"cured_statuses": cured_statuses,
			"remaining_uses": remaining_uses,
			"depleted": depleted,
		})

	scheduler.on_unit_acted(actor)
	_advance_phase_if_needed(events)


func _execute_heal(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var staff_res: Dictionary = _resolve_staff_for_heal(actor, payload)
	var staff_inst: ItemInstance = staff_res.get("item_inst", null) as ItemInstance
	var staff_def: ItemDef = staff_res.get("item_def", null) as ItemDef
	var staff_bag_index: int = int(staff_res.get("bag_index", -1))
	if staff_inst == null or staff_def == null:
		return
	var target: UnitInstance = get_unit(String(payload.get("target_id", "")))
	if target == null:
		return

	var mag: int = int(actor.get_effective_stats(registry).get("mag", 0))
	var heal_amt: int = staff_def.get_heal_amount(mag)
	var hp_before: int = target.hp
	var max_hp: int = target.get_max_hp(registry)
	target.hp = mini(max_hp, target.hp + heal_amt)
	var actual_healed: int = target.hp - hp_before

	var staff_item_id: String = staff_inst.item_id
	var depleted: bool = staff_inst.consume_use(1)
	var remaining_uses: int = staff_inst.uses
	if staff_bag_index >= 0:
		if (depleted or staff_inst.is_broken()) and staff_bag_index < actor.bag.size():
			if actor.bag[staff_bag_index] == staff_inst:
				actor.bag.remove_at(staff_bag_index)
			else:
				for i: int in range(actor.bag.size()):
					if actor.bag[i] == staff_inst:
						actor.bag.remove_at(i)
						break
	elif staff_bag_index == -2:
		if depleted or staff_inst.is_broken():
			actor.equipment["weapon"] = null
			actor.auto_equip_next_weapon(registry)

	events.append({
		"type": "unit_healed",
		"unit_id": actor.unit_id,
		"target_id": target.unit_id,
		"item_id": staff_item_id,
		"amount": actual_healed,
		"hp_before": hp_before,
		"hp_after": target.hp,
		"remaining_uses": remaining_uses,
		"depleted": depleted,
	})

	_award_bond_pair(actor, target, 8, events)

	CombatResolver._award_and_emit_job_xp(actor, STAFF_HEAL_JOB_XP, registry, events)
	CombatResolver._award_and_emit_unit_xp(actor, STAFF_HEAL_UNIT_XP, registry, rng, events)

	scheduler.on_unit_acted(actor)
	_advance_phase_if_needed(events)


func _execute_swap_positions(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var partner: UnitInstance = get_unit(String(payload.get("partner_id", "")))
	if actor == null or partner == null:
		return
	var actor_pos: Vector2i = actor.pos
	var partner_pos: Vector2i = partner.pos
	actor.pos = partner_pos
	partner.pos = actor_pos
	events.append({
		"type": "units_swapped",
		"unit_a": actor.unit_id,
		"unit_b": partner.unit_id,
		"pos_a": actor.pos,
		"pos_b": partner.pos,
	})


func _execute_trade(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	var partner_id: String = String(payload.get("partner_id", ""))
	var partner: UnitInstance = get_unit(partner_id)
	var give_index: int = int(payload.get("give_index", -1))
	var take_index: int = int(payload.get("take_index", -1))

	var given_item_id: String = ""
	var taken_item_id: String = ""

	if give_index >= 0 and take_index >= 0:
		var actor_item: ItemInstance = actor.bag[give_index]
		var partner_item: ItemInstance = partner.bag[take_index]
		given_item_id = actor_item.item_id
		taken_item_id = partner_item.item_id
		actor.bag[give_index] = partner_item
		partner.bag[take_index] = actor_item
	elif give_index >= 0:
		var given_item: ItemInstance = actor.bag[give_index]
		given_item_id = given_item.item_id
		actor.bag.remove_at(give_index)
		partner.bag.append(given_item)
	elif take_index >= 0:
		var taken_item: ItemInstance = partner.bag[take_index]
		taken_item_id = taken_item.item_id
		partner.bag.remove_at(take_index)
		actor.bag.append(taken_item)

	events.append({
		"type": "items_traded",
		"unit_id": actor.unit_id,
		"partner_id": partner.unit_id,
		"give_index": give_index,
		"take_index": take_index,
		"given_item_id": given_item_id,
		"taken_item_id": taken_item_id,
	})


func _execute_assist(actor: UnitInstance, payload: Dictionary, events: Array[Dictionary]) -> void:
	if actor == null:
		return
	var assist_id: String = String(payload.get("assist_id", ""))
	var target_id: String = String(payload.get("target_id", ""))
	var target: UnitInstance = get_unit(target_id)
	match assist_id:
		"shove":
			if target == null:
				return
			var origin: Vector2i = actor.pos
			var from_pos: Vector2i = target.pos
			var to_pos: Vector2i = from_pos + (from_pos - origin)
			target.pos = to_pos
			_update_explored_tiles()
			events.append({
				"type": "unit_assisted",
				"assist_id": "shove",
				"unit_id": actor.unit_id,
				"target_id": target.unit_id,
				"from_pos": from_pos,
				"to_pos": to_pos,
			})
			_award_bond_pair(actor, target, 8, events)
			CombatResolver._award_and_emit_job_xp(actor, ASSIST_SHOVE_XP, registry, events)
			CombatResolver._award_and_emit_unit_xp(actor, ASSIST_SHOVE_XP, registry, rng, events)
			scheduler.on_unit_acted(actor)
			_check_battle_over(events)
			if not battle_over:
				_advance_phase_if_needed(events)
		"reposition":
			if target == null:
				return
			var origin: Vector2i = actor.pos
			var from_pos: Vector2i = target.pos
			var to_pos: Vector2i = origin + (origin - from_pos)
			target.pos = to_pos
			_update_explored_tiles()
			events.append({
				"type": "unit_assisted",
				"assist_id": "reposition",
				"unit_id": actor.unit_id,
				"target_id": target.unit_id,
				"from_pos": from_pos,
				"to_pos": to_pos,
			})
			_award_bond_pair(actor, target, 8, events)
			CombatResolver._award_and_emit_job_xp(actor, ASSIST_REPOSITION_XP, registry, events)
			CombatResolver._award_and_emit_unit_xp(actor, ASSIST_REPOSITION_XP, registry, rng, events)
			scheduler.on_unit_acted(actor)
			_check_battle_over(events)
			if not battle_over:
				_advance_phase_if_needed(events)
		"rally":
			var affected_ids: Array[String] = get_assist_targets(actor.unit_id, "rally")
			events.append({
				"type": "unit_assisted",
				"assist_id": "rally",
				"unit_id": actor.unit_id,
				"target_id": target_id,
				"affected_ids": affected_ids,
			})
			for ally_uid: String in affected_ids:
				var ally: UnitInstance = get_unit(ally_uid)
				if ally == null or not ally.alive:
					continue
				ally.add_status("power_up", 2, 3)
				events.append({
					"type": "status_applied",
					"unit_id": ally.unit_id,
					"source_id": actor.unit_id,
					"status_id": "power_up",
					"turns": 2,
					"potency": 3,
				})
				ally.add_status("guard_up", 2, 3)
				events.append({
					"type": "status_applied",
					"unit_id": ally.unit_id,
					"source_id": actor.unit_id,
					"status_id": "guard_up",
					"turns": 2,
					"potency": 3,
				})
				_award_bond_pair(actor, ally, 6, events)
			CombatResolver._award_and_emit_job_xp(actor, ASSIST_RALLY_XP, registry, events)
			CombatResolver._award_and_emit_unit_xp(actor, ASSIST_RALLY_XP, registry, rng, events)
			scheduler.on_unit_acted(actor)
			_advance_phase_if_needed(events)
		"dance":
			if target == null:
				return
			target.has_moved = false
			target.has_acted = false
			events.append({
				"type": "unit_assisted",
				"assist_id": "dance",
				"unit_id": actor.unit_id,
				"target_id": target.unit_id,
			})
			_award_bond_pair(actor, target, 8, events)
			CombatResolver._award_and_emit_job_xp(actor, ASSIST_DANCE_XP, registry, events)
			CombatResolver._award_and_emit_unit_xp(actor, ASSIST_DANCE_XP, registry, rng, events)
			scheduler.on_unit_acted(actor)
			_advance_phase_if_needed(events)


func _award_bond_pair(
	unit_a: UnitInstance,
	unit_b: UnitInstance,
	delta: int,
	events: Array[Dictionary]
) -> void:
	if unit_a == null or unit_b == null:
		return
	if not unit_a.alive or not unit_b.alive:
		return
	if not are_factions_allied(unit_a.faction, "player"):
		return
	if not are_factions_allied(unit_b.faction, "player"):
		return
	if delta <= 0:
		return
	var char_a: String = unit_a.character_id.strip_edges()
	var char_b: String = unit_b.character_id.strip_edges()
	if char_a == "" or char_b == "" or char_a == char_b:
		return
	var key: String = CampaignManager.make_bond_key(char_a, char_b)
	if key == "":
		return
	var old_points: int = clampi(int(support_bonds.get(key, 0)), 0, 100)
	var new_points: int = clampi(old_points + delta, 0, 100)
	if new_points <= old_points:
		return
	support_bonds[key] = new_points
	var old_rank: String = CampaignManager.rank_for_points(old_points)
	var new_rank: String = CampaignManager.rank_for_points(new_points)
	var ranked_up: bool = _bond_rank_tier(new_rank) > _bond_rank_tier(old_rank)
	events.append({
		"type": "bond_gained",
		"char_a": char_a,
		"char_b": char_b,
		"unit_a": unit_a.unit_id,
		"unit_b": unit_b.unit_id,
		"points": new_points,
		"rank": new_rank,
		"ranked_up": ranked_up,
	})


static func _bond_rank_tier(rank: String) -> int:
	match rank:
		"C":
			return 1
		"B":
			return 2
		"A":
			return 3
		_:
			return 0


func _execute_wait(actor: UnitInstance, events: Array[Dictionary]) -> void:
	scheduler.on_unit_acted(actor)
	events.append({
		"type": "unit_waited",
		"unit_id": actor.unit_id,
	})
	_advance_phase_if_needed(events)


func _execute_end_phase(events: Array[Dictionary]) -> void:
	_sync_scheduler_protected_factions()
	var phase_events: Array[Dictionary] = scheduler.force_end_phase(get_all_units(false))
	_handle_phase_transition_events(phase_events, events)


func _advance_phase_if_needed(events: Array[Dictionary]) -> void:
	_sync_scheduler_protected_factions()
	var phase_events: Array[Dictionary] = scheduler.advance_if_needed(get_all_units(false))
	_handle_phase_transition_events(phase_events, events)


func _sync_scheduler_protected_factions() -> void:
	if scheduler == null or not scheduler.has_method("set_protected_factions"):
		return
	var protected: Array[String] = []
	var map_def: MapDef = _get_map_def()
	if map_def == null or battle_over:
		scheduler.call("set_protected_factions", protected)
		return
	var entries: Array[Dictionary] = _get_map_reinforcements(map_def)
	if entries.is_empty():
		scheduler.call("set_protected_factions", protected)
		return
	var current_turn: int = get_turn_number()
	var current_faction: String = get_current_faction()
	var order: Array[String] = map_def.factions if not map_def.factions.is_empty() else ["player", "enemy"]
	var cur_idx: int = order.find(current_faction)
	for entry_idx: int in range(entries.size()):
		if _triggered_reinforcements.has(entry_idx):
			continue
		var entry: Dictionary = entries[entry_idx]
		var req_turn: int = int(entry.get("turn", 0))
		var req_phase: String = String(entry.get("phase", ""))
		var target_faction: String = req_phase if req_phase != "" else String(entry.get("faction", ""))
		if target_faction == "":
			continue
		var f_idx: int = order.find(target_faction)
		var next_turn_for_faction: int = current_turn
		if cur_idx >= 0 and f_idx >= 0 and f_idx <= cur_idx:
			next_turn_for_faction = current_turn + 1
		if req_turn <= next_turn_for_faction and not protected.has(target_faction):
			protected.append(target_faction)
	scheduler.call("set_protected_factions", protected)


func _handle_phase_transition_events(
	phase_events: Array[Dictionary],
	events: Array[Dictionary]
) -> void:
	for ev: Dictionary in phase_events:
		var ev_type: String = String(ev.get("type", ""))
		if ev_type == "phase_ended":
			var outgoing_faction: String = String(ev.get("faction", ""))
			_apply_phase_skill_triggers(outgoing_faction, "on_turn_end", events)
			events.append(ev)
		elif ev_type == "phase_started":
			events.append(ev)
			var incoming_faction: String = String(ev.get("faction", get_current_faction()))
			_apply_phase_start_terrain_heal(incoming_faction, events)
			_apply_phase_start_statuses(incoming_faction, events)
			_apply_phase_skill_triggers(incoming_faction, "on_turn_start", events)
			_spawn_due_reinforcements(incoming_faction, events)
			_check_battle_over(events)
		else:
			events.append(ev)
	_check_battle_over(events)


func _apply_phase_skill_triggers(
	faction: String,
	trigger: String,
	events: Array[Dictionary]
) -> void:
	if faction == "" or trigger == "" or registry == null:
		return

	var trigger_list: Array[String] = [trigger]
	for unit: UnitInstance in get_faction_units(faction, true):
		var terrain_id: String = grid.get_terrain_id(unit.pos) if grid != null else ""
		var weapon_def: ItemDef = _get_usable_weapon_def(unit)
		var adj_allies: int = get_adjacent_ally_ids(unit.unit_id, false).size()
		var ctx: Dictionary = {
			"is_attacker": false,
			"is_defender": false,
			"terrain_id": terrain_id,
			"weapon_category": weapon_def.weapon_category if weapon_def != null else "",
			"adjacent_allies": adj_allies,
		}
		var eval_res: Dictionary = ModifierEngine.evaluate_triggers(trigger_list, unit, ctx, registry)
		var raw_skills: Variant = eval_res.get("triggered_skills", [])
		if not (raw_skills is Array) or (raw_skills as Array).is_empty():
			continue

		var max_hp: int = unit.get_max_hp(registry)
		for raw_sid: Variant in (raw_skills as Array):
			var skill_id: String = String(raw_sid)
			var skill_def: SkillDef = registry.get_skill_def(skill_id)
			if skill_def == null:
				continue
			for effect: Dictionary in skill_def.effects:
				if String(effect.get("scope", "self")) != "self":
					events.append_array(CombatResolver.apply_scoped_effect(
						effect, skill_id, trigger, unit, null, get_all_units(true), registry
					))
					continue
				var stat: String = String(effect.get("stat", ""))
				var op: String = String(effect.get("op", "add"))
				var val: float = float(effect.get("value", 0.0))
				if op != "add":
					continue

				match stat:
					"heal_hp":
						var raw_heal: int = roundi(val)
						if raw_heal > 0:
							var hp_before: int = unit.hp
							unit.hp = mini(max_hp, unit.hp + raw_heal)
							var applied: int = unit.hp - hp_before
							if applied > 0:
								events.append({
									"type": "skill_triggered",
									"unit_id": unit.unit_id,
									"skill_id": skill_id,
									"trigger": trigger,
									"effect_stat": stat,
									"amount": applied,
									"hp_after": unit.hp,
								})
					"heal_pct":
						if val > 0.0:
							var raw_heal: int = maxi(1, roundi(float(max_hp) * val))
							var hp_before: int = unit.hp
							unit.hp = mini(max_hp, unit.hp + raw_heal)
							var applied: int = unit.hp - hp_before
							if applied > 0:
								events.append({
									"type": "skill_triggered",
									"unit_id": unit.unit_id,
									"skill_id": skill_id,
									"trigger": trigger,
									"effect_stat": stat,
									"amount": applied,
									"hp_after": unit.hp,
								})
					_:
						pass


func _apply_phase_start_terrain_heal(faction: String, events: Array[Dictionary]) -> void:
	if faction == "" or grid == null or registry == null:
		return

	for unit: UnitInstance in get_faction_units(faction, true):
		var terrain: TerrainDef = grid.get_terrain(unit.pos)
		if terrain == null or terrain.heal_pct == 0:
			continue
		var max_hp: int = unit.get_max_hp(registry)
		if terrain.heal_pct > 0:
			if unit.hp >= max_hp:
				continue
			var raw_heal: int = maxi(1, roundi(float(max_hp) * float(terrain.heal_pct) / 100.0))
			var hp_before: int = unit.hp
			unit.hp = mini(max_hp, unit.hp + raw_heal)
			var healed: int = unit.hp - hp_before
			if healed > 0:
				events.append({
					"type": "terrain_heal",
					"unit_id": unit.unit_id,
					"terrain_id": terrain.id,
					"amount": healed,
					"hp_before": hp_before,
					"hp_after": unit.hp,
				})
		elif terrain.heal_pct < 0 and unit.hp > 1:
			var raw_dmg: int = maxi(1, roundi(float(max_hp) * float(absi(terrain.heal_pct)) / 100.0))
			var hp_before: int = unit.hp
			unit.hp = maxi(1, unit.hp - raw_dmg)
			var applied: int = hp_before - unit.hp
			if applied > 0:
				events.append({
					"type": "terrain_damage",
					"unit_id": unit.unit_id,
					"terrain_id": terrain.id,
					"amount": applied,
					"hp_after": unit.hp,
				})


func _apply_phase_start_statuses(faction: String, events: Array[Dictionary]) -> void:
	if faction == "" or registry == null:
		return
	for unit: UnitInstance in get_faction_units(faction, true):
		var ticks: Array[Dictionary] = unit.tick_statuses(registry)
		for rec: Dictionary in ticks:
			events.append({
				"type": "status_tick",
				"unit_id": unit.unit_id,
				"status_id": String(rec["id"]),
				"hp_before": int(rec["hp_before"]),
				"hp_after": int(rec["hp_after"]),
				"delta": int(rec["delta"]),
				"turns_remaining": int(rec["turns_remaining"]),
				"expired": bool(rec["expired"]),
			})


func _check_battle_over(events: Array[Dictionary]) -> void:
	if battle_over:
		return

	var has_players: bool = not get_faction_units("player", false).is_empty()
	var has_allies: bool = not get_faction_units("ally", false).is_empty()
	var player_alive: int = get_faction_units("player", true).size()
	var ally_alive: int = get_faction_units("ally", true).size()

	if (has_players and player_alive == 0) or (not has_players and has_allies and ally_alive == 0):
		battle_over = true
		winner_faction = "enemy"
		events.append({
			"type": "battle_ended",
			"winner_faction": winner_faction,
		})
	elif _is_objective_win_condition_met():
		battle_over = true
		winner_faction = "player" if has_players else "ally"
		events.append({
			"type": "battle_ended",
			"winner_faction": winner_faction,
		})


func _get_fog_sight_radius() -> int:
	var radius: int = 5
	if registry != null:
		var ruleset: RulesetDef = registry.get_ruleset()
		if ruleset != null:
			radius = ruleset.fog_sight_default
	return maxi(1, radius)


func _update_explored_tiles() -> void:
	if not is_fog_enabled():
		_explored_tiles.clear()
		return
	var seen: Dictionary = {}
	var merged: Array[Vector2i] = []
	for pos: Vector2i in _explored_tiles:
		if not seen.has(pos):
			seen[pos] = true
			merged.append(pos)
	for pos: Vector2i in get_visible_tiles("player"):
		if not seen.has(pos):
			seen[pos] = true
			merged.append(pos)
	merged.sort_custom(_compare_pos)
	_explored_tiles = merged


func _restore_explored_tiles(raw: Variant) -> void:
	_explored_tiles.clear()
	if not (raw is Array):
		return
	for entry: Variant in (raw as Array):
		var pos: Vector2i = Vector2i(-1, -1)
		if entry is Dictionary:
			var entry_dict: Dictionary = entry as Dictionary
			pos = Vector2i(int(entry_dict.get("x", -1)), int(entry_dict.get("y", -1)))
		elif entry is Vector2i:
			pos = entry as Vector2i
		elif entry is Array and (entry as Array).size() >= 2:
			var pair: Array = entry as Array
			pos = Vector2i(int(pair[0]), int(pair[1]))
		else:
			continue
		if grid != null and not grid.is_in_bounds(pos):
			continue
		if pos.x < 0 or pos.y < 0:
			continue
		if not _explored_tiles.has(pos):
			_explored_tiles.append(pos)


func _apply_setup_difficulty() -> void:
	difficulty_id = _resolve_difficulty_id()
	var mult: float = _get_current_enemy_stat_mult()
	for uid: String in unit_order:
		var unit: UnitInstance = get_unit(uid)
		if unit == null:
			continue
		if are_factions_hostile(unit.faction, "player"):
			unit.difficulty_stat_mult = mult
			unit.hp = unit.get_max_hp(registry)
		else:
			unit.difficulty_stat_mult = 1.0


func _resolve_difficulty_id() -> String:
	var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null
	if ruleset == null:
		return "normal"
	if not ruleset.difficulty_presets.is_empty():
		if ruleset.difficulty_presets.has(difficulty_id):
			return difficulty_id
		return "normal"
	if difficulty_id == "":
		return "normal"
	return "normal"


func _get_difficulty_preset_for(id: String) -> Dictionary:
	var fallback: Dictionary = {
		"name": "Normal",
		"description": "",
		"enemy_stat_mult": 1.0,
	}
	if registry == null:
		return fallback
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		return fallback
	var lookup_id: String = id
	if not ruleset.difficulty_presets.is_empty():
		if not ruleset.difficulty_presets.has(lookup_id):
			lookup_id = "normal"
	var preset: Dictionary = ruleset.get_difficulty_preset(lookup_id)
	if not preset.is_empty():
		return preset
	return fallback


func _get_current_enemy_stat_mult() -> float:
	var preset: Dictionary = _get_difficulty_preset_for(difficulty_id)
	var raw_mult: Variant = preset.get("enemy_stat_mult", 1.0)
	var mult: float = 1.0
	if raw_mult is float or raw_mult is int:
		mult = float(raw_mult)
	return maxf(0.1, mult)


func _get_map_def() -> MapDef:
	if registry == null or map_id == "":
		return null
	return registry.get_map_def(map_id)


func _get_normalized_objective() -> Dictionary:
	var raw: Dictionary = {}
	var map_def: MapDef = _get_map_def()
	if map_def != null:
		var raw_objective: Variant = map_def.get("objective")
		if raw_objective is Dictionary:
			raw = raw_objective as Dictionary

	var obj_type: String = String(raw.get("type", "rout"))
	if obj_type == "":
		obj_type = "rout"
	if obj_type != "rout" and obj_type != "defeat_boss" and obj_type != "survive_turns" and obj_type != "seize":
		obj_type = "rout"

	var boss_id: String = String(raw.get("boss_id", ""))
	if obj_type == "defeat_boss" and boss_id == "":
		obj_type = "rout"

	return {
		"type": obj_type,
		"label": String(raw.get("label", "")),
		"boss_id": boss_id,
		"turns": int(raw.get("turns", 0)),
		"tile_x": int(raw.get("tile_x", 0)),
		"tile_y": int(raw.get("tile_y", 0)),
	}


func _auto_objective_label(objective: Dictionary) -> String:
	var obj_type: String = String(objective.get("type", "rout"))
	match obj_type:
		"defeat_boss":
			return "Defeat the boss"
		"survive_turns":
			return "Survive %d turns" % int(objective.get("turns", 0))
		"seize":
			return "Seize the objective"
		_:
			return "Rout all enemies"


func _get_boss_display_name(boss_id: String) -> String:
	if boss_id == "":
		return "the boss"
	var boss: UnitInstance = get_unit(boss_id)
	if boss != null and boss.display_name != "":
		return boss.display_name
	return boss_id


func _is_objective_win_condition_met() -> bool:
	if _get_map_def() == null:
		return false
	var objective: Dictionary = _get_normalized_objective()
	var obj_type: String = String(objective.get("type", "rout"))
	match obj_type:
		"defeat_boss":
			var boss_id: String = String(objective.get("boss_id", ""))
			if boss_id == "":
				return false
			var boss: UnitInstance = get_unit(boss_id)
			return boss != null and not boss.alive
		"survive_turns":
			var turns: int = int(objective.get("turns", 0))
			return turns >= 1 and get_turn_number() > turns
		"seize":
			if grid == null:
				return false
			var tile: Vector2i = Vector2i(
				int(objective.get("tile_x", 0)),
				int(objective.get("tile_y", 0))
			)
			if not grid.is_in_bounds(tile):
				return false
			for unit: UnitInstance in get_all_units(true):
				if unit.pos == tile and are_factions_allied(unit.faction, "player"):
					return true
			return false
		_:
			return _count_hostile_units(true) == 0


func _count_hostile_units(alive_only: bool) -> int:
	var count: int = 0
	for uid: String in unit_order:
		var unit: UnitInstance = get_unit(uid)
		if unit == null:
			continue
		if not are_factions_hostile(unit.faction, "player"):
			continue
		if alive_only and not unit.alive:
			continue
		count += 1
	return count


func _get_map_reinforcements(map_def: MapDef) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if map_def == null:
		return entries
	var raw_entries: Variant = map_def.get("reinforcements")
	if raw_entries is Array:
		for raw_entry: Variant in (raw_entries as Array):
			if raw_entry is Dictionary:
				entries.append(raw_entry as Dictionary)
	return entries


func _spawn_due_reinforcements(faction: String, events: Array[Dictionary]) -> void:
	if faction == "" or registry == null or grid == null:
		return
	var map_def: MapDef = _get_map_def()
	if map_def == null:
		return
	var entries: Array[Dictionary] = _get_map_reinforcements(map_def)
	if entries.is_empty():
		return

	var current_turn: int = get_turn_number()
	for entry_idx: int in range(entries.size()):
		if _triggered_reinforcements.has(entry_idx):
			continue
		var entry: Dictionary = entries[entry_idx]
		var required_turn: int = int(entry.get("turn", 0))
		if current_turn < required_turn:
			continue
		var required_phase: String = String(entry.get("phase", ""))
		if required_phase != "" and required_phase != faction:
			continue

		var entry_faction: String = String(entry.get("faction", ""))
		var spawned_ids: Array[String] = []
		var raw_spawns: Variant = entry.get("spawns", [])
		if raw_spawns is Array:
			for raw_spawn: Variant in (raw_spawns as Array):
				if not (raw_spawn is Dictionary):
					continue
				var spawn: Dictionary = (raw_spawn as Dictionary).duplicate(true)
				if String(spawn.get("faction", "")) == "" and entry_faction != "":
					spawn["faction"] = entry_faction
				var spawned_unit_id: String = _spawn_reinforcement_unit(spawn)
				if spawned_unit_id != "":
					spawned_ids.append(spawned_unit_id)

		if not spawned_ids.is_empty():
			_triggered_reinforcements.append(entry_idx)
			var event_faction: String = entry_faction if entry_faction != "" else faction
			events.append({
				"type": "reinforcements_arrived",
				"turn": current_turn,
				"faction": event_faction,
				"unit_ids": spawned_ids,
			})


func _spawn_reinforcement_unit(spawn: Dictionary) -> String:
	if registry == null:
		return ""
	var unit_id: String = String(spawn.get("unit_id", ""))
	if unit_id == "" or units.has(unit_id):
		return ""

	var unit: UnitInstance = UnitInstance.create_from_spawn(spawn, registry)
	if unit == null or unit.unit_id == "" or units.has(unit.unit_id):
		return ""
	if are_factions_hostile(unit.faction, "player"):
		unit.difficulty_stat_mult = _get_current_enemy_stat_mult()
		unit.hp = unit.get_max_hp(registry)
	else:
		unit.difficulty_stat_mult = 1.0

	var occupied: Dictionary = {}
	for other: UnitInstance in get_all_units(true):
		occupied[other.pos] = true
	var preferred: Vector2i = Vector2i(int(spawn.get("x", 0)), int(spawn.get("y", 0)))
	var movement_type: String = unit.get_movement_type(registry)
	var placed: Vector2i = _find_free_spawn_position(preferred, occupied, movement_type)
	if placed.x < 0 or placed.y < 0:
		return ""
	unit.pos = placed
	units[unit.unit_id] = unit
	if not unit_order.has(unit.unit_id):
		unit_order.append(unit.unit_id)
	return unit.unit_id


func _find_free_spawn_position(
	preferred: Vector2i,
	occupied: Dictionary,
	movement_type: String = ""
) -> Vector2i:
	if grid == null or grid.width <= 0 or grid.height <= 0:
		return Vector2i(-1, -1)
	if grid.is_in_bounds(preferred) and not occupied.has(preferred):
		if movement_type == "" or grid.get_move_cost(preferred, movement_type) >= 0:
			return preferred
	var best: Vector2i = Vector2i(-1, -1)
	var best_dist: int = 2147483647
	for y: int in range(grid.height):
		for x: int in range(grid.width):
			var tile: Vector2i = Vector2i(x, y)
			if occupied.has(tile):
				continue
			if movement_type != "" and grid.get_move_cost(tile, movement_type) < 0:
				continue
			var dist: int = TacticalGrid.manhattan(preferred, tile)
			if (
				best.x < 0
				or dist < best_dist
				or (
					dist == best_dist
					and (tile.y < best.y or (tile.y == best.y and tile.x < best.x))
				)
			):
				best = tile
				best_dist = dist
	return best


func _get_usable_weapon_def(unit: UnitInstance) -> ItemDef:
	if unit == null or registry == null:
		return null
	var weapon_inst: ItemInstance = unit.get_equipped_weapon()
	if weapon_inst == null or weapon_inst.is_broken():
		return null
	var weapon_def: ItemDef = registry.get_item_def(weapon_inst.item_id)
	if weapon_def == null or not weapon_def.is_weapon() or weapon_def.is_staff():
		return null
	if not unit.can_equip_item(weapon_def, "weapon", registry):
		return null
	return weapon_def


func apply_campaign_roster(roster_map: Dictionary, permadeath: bool = false) -> Array[String]:
	var applied: Array[String] = []
	if roster_map.is_empty():
		return applied

	if permadeath:
		var surviving_player_ids: Array[String] = []
		for uid: String in unit_order:
			var unit: UnitInstance = get_unit(uid)
			if unit == null or unit.faction != "player":
				continue
			if roster_map.has(unit.character_id):
				var raw_entry: Variant = roster_map.get(unit.character_id)
				if raw_entry is Dictionary and _roster_entry_is_fallen(raw_entry as Dictionary):
					continue
			surviving_player_ids.append(uid)
		if not surviving_player_ids.is_empty():
			var removed_ids: Array[String] = []
			for uid: String in unit_order:
				var unit: UnitInstance = get_unit(uid)
				if unit == null or unit.faction != "player":
					continue
				if not roster_map.has(unit.character_id):
					continue
				var raw_entry: Variant = roster_map.get(unit.character_id)
				if raw_entry is Dictionary and _roster_entry_is_fallen(raw_entry as Dictionary):
					removed_ids.append(uid)
			for removed_id: String in removed_ids:
				units.erase(removed_id)
				unit_order.erase(removed_id)

	var order_copy: Array[String] = []
	for uid: String in unit_order:
		order_copy.append(uid)
	for uid: String in order_copy:
		var unit: UnitInstance = get_unit(uid)
		if unit == null or unit.faction != "player":
			continue
		if unit.character_id == "" or not roster_map.has(unit.character_id):
			continue
		var raw_entry: Variant = roster_map.get(unit.character_id)
		if not (raw_entry is Dictionary):
			continue
		_apply_roster_entry(unit, raw_entry as Dictionary)
		applied.append(uid)
	return applied


func export_player_unit_snapshots() -> Array[Dictionary]:
	var snapshots: Array[Dictionary] = []
	for uid: String in unit_order:
		var unit: UnitInstance = get_unit(uid)
		if unit == null or unit.faction != "player":
			continue
		snapshots.append(unit.serialize())
	return snapshots


func _roster_entry_is_fallen(entry: Dictionary) -> bool:
	if bool(entry.get("fallen", false)) or bool(entry.get("dead", false)):
		return true
	if entry.has("alive") and not bool(entry.get("alive", true)):
		return true
	if String(entry.get("status", "")) == "fallen":
		return true
	return false


func _apply_roster_entry(unit: UnitInstance, entry: Dictionary) -> void:
	if unit == null:
		return

	if entry.has("active_class_id") and registry != null:
		var class_id: String = String(entry.get("active_class_id", ""))
		if class_id != "":
			var cls_def: ClassDef = registry.get_class_def(class_id)
			if cls_def != null:
				var passable: bool = true
				if grid != null:
					passable = (
						grid.is_in_bounds(unit.pos)
						and grid.get_move_cost(unit.pos, cls_def.movement_type) >= 0
					)
				if passable:
					unit.active_class_id = class_id

	if entry.has("level"):
		unit.level = maxi(1, int(entry.get("level", unit.level)))
	if entry.has("xp"):
		unit.xp = maxi(0, int(entry.get("xp", unit.xp)))

	if entry.has("level_bonus_stats"):
		var raw_bonus: Variant = entry.get("level_bonus_stats", {})
		if raw_bonus is Dictionary:
			unit.level_bonus_stats.clear()
			for stat_key: Variant in (raw_bonus as Dictionary).keys():
				unit.level_bonus_stats[String(stat_key)] = int((raw_bonus as Dictionary)[stat_key])

	if entry.has("job_xp"):
		var raw_job_xp: Variant = entry.get("job_xp", {})
		if raw_job_xp is Dictionary:
			unit.job_xp.clear()
			for cid_key: Variant in (raw_job_xp as Dictionary).keys():
				unit.job_xp[String(cid_key)] = maxi(0, int((raw_job_xp as Dictionary)[cid_key]))
	if unit.active_class_id != "" and not unit.job_xp.has(unit.active_class_id):
		unit.job_xp[unit.active_class_id] = 0

	if entry.has("mastered_classes"):
		var raw_mastered: Variant = entry.get("mastered_classes", [])
		if raw_mastered is Array or raw_mastered is PackedStringArray:
			unit.mastered_classes.clear()
			for raw_cid: Variant in raw_mastered:
				var cid: String = String(raw_cid)
				if cid != "" and not unit.mastered_classes.has(cid):
					unit.mastered_classes.append(cid)

	var spawn_weapon: ItemInstance = unit.get_equipped_weapon()
	if entry.has("equipment"):
		_apply_roster_equipment(unit, entry.get("equipment"))
	if entry.has("bag"):
		_apply_roster_bag(unit, entry.get("bag"))
	# A unit saved without a weapon takes one from its bag. The spawn weapon is the last resort,
	# for a unit whose last weapon broke.
	if unit.get_equipped_weapon() == null and registry != null:
		unit.auto_equip_next_weapon(registry)
		if unit.get_equipped_weapon() == null and spawn_weapon != null:
			if unit.can_equip_item(registry.get_item_def(spawn_weapon.item_id), "weapon", registry):
				unit.equipment["weapon"] = spawn_weapon

	unit.hp = unit.get_max_hp(registry)
	unit.alive = true


func _apply_roster_equipment(unit: UnitInstance, raw: Variant) -> void:
	if unit == null or not (raw is Dictionary):
		return
	var equip_dict: Dictionary = raw as Dictionary
	for slot_key: Variant in equip_dict.keys():
		var slot_id: String = String(slot_key)
		var raw_item: Variant = equip_dict[slot_key]
		# A slot saved empty stays empty, or the spawn default would duplicate the unequipped item.
		if raw_item == null:
			unit.equipment[slot_id] = null
			continue
		var item_inst: ItemInstance = _create_roster_item_instance(
			raw_item,
			"%s_roster_eq_%s" % [unit.unit_id, slot_id]
		)
		if item_inst != null:
			unit.equipment[slot_id] = item_inst


func _apply_roster_bag(unit: UnitInstance, raw: Variant) -> void:
	if unit == null:
		return
	var raw_items: Array = []
	if raw is Array:
		raw_items = raw as Array
	elif raw is PackedStringArray:
		for raw_id: String in (raw as PackedStringArray):
			raw_items.append(raw_id)
	else:
		return
	var cap: int = 6
	if registry != null:
		var ruleset: RulesetDef = registry.get_ruleset()
		if ruleset != null:
			cap = maxi(0, ruleset.bag_capacity)
	unit.bag.clear()
	for i: int in range(raw_items.size()):
		if unit.bag.size() >= cap:
			break
		var item_inst: ItemInstance = _create_roster_item_instance(
			raw_items[i],
			"%s_roster_bag_%d" % [unit.unit_id, i]
		)
		if item_inst != null:
			unit.bag.append(item_inst)


func _create_roster_item_instance(raw_item: Variant, fallback_instance_id: String) -> ItemInstance:
	if registry == null or raw_item == null:
		return null
	var item_id: String = ""
	var explicit_instance_id: String = ""
	var has_uses: bool = false
	var uses_value: int = -1
	if raw_item is String or raw_item is StringName:
		item_id = String(raw_item)
	elif raw_item is Dictionary:
		var item_dict: Dictionary = raw_item as Dictionary
		item_id = String(item_dict.get("item_id", item_dict.get("id", "")))
		explicit_instance_id = String(item_dict.get("instance_id", ""))
		if item_dict.has("uses"):
			has_uses = true
			uses_value = int(item_dict.get("uses", -1))
	else:
		return null
	if item_id == "":
		return null
	var item_def: ItemDef = registry.get_item_def(item_id)
	if item_def == null:
		return null
	var instance_id: String = explicit_instance_id if explicit_instance_id != "" else fallback_instance_id
	var item_inst: ItemInstance = ItemInstance.from_def(item_def, instance_id)
	if item_inst == null:
		return null
	if has_uses:
		item_inst.uses = uses_value
	return item_inst


static func _extract_pos(payload: Dictionary, key: String) -> Vector2i:
	if not payload.has(key):
		return Vector2i(-1, -1)
	var raw: Variant = payload[key]
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array and (raw as Array).size() >= 2:
		var pair: Array = raw as Array
		return Vector2i(int(pair[0]), int(pair[1]))
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("x") and d.has("y"):
			return Vector2i(int(d["x"]), int(d["y"]))
	return Vector2i(-1, -1)


static func _extract_path(payload: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var raw: Variant = payload.get("path", [])
	if not (raw is Array):
		return path
	for step: Variant in (raw as Array):
		if step is Vector2i:
			path.append(step as Vector2i)
		elif step is Array and (step as Array).size() >= 2:
			var pair: Array = step as Array
			path.append(Vector2i(int(pair[0]), int(pair[1])))
		elif step is Dictionary:
			var d: Dictionary = step as Dictionary
			path.append(Vector2i(int(d.get("x", 0)), int(d.get("y", 0))))
	return path


static func _compare_pos(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
