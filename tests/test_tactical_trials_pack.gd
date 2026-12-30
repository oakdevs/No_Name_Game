extends RefCounted
## Headless validation suite for the Tactical Trials & Challenge Pack mod:
## - pack manifest wiring and registry loading with all packs
## - map contract checks (objectives, reinforcements, spawns, cutscenes, passability)
## - BattleState setup, objective summaries, reinforcement scheduling
## - seize tile reachability within 8 movement turns using Pathfinder
## - bounded AI-driven command smoke runs on every trial map
## - GAME_DESIGN_NOTES.md presence and non-empty content

const TRIAL_MAP_IDS: PackedStringArray = [
	"trial_blitz",
	"trial_last_stand",
	"trial_vanguard_seize",
	"trial_iron_gauntlet",
]

const EXPECTED_OBJECTIVE_TYPES: Dictionary = {
	"trial_blitz": "defeat_boss",
	"trial_last_stand": "survive_turns",
	"trial_vanguard_seize": "seize",
	"trial_iron_gauntlet": "rout",
}

const EXPECTED_TOP_LEVEL_UNIT_COUNTS: Dictionary = {
	"trial_blitz": 7,
	"trial_last_stand": 5,
	"trial_vanguard_seize": 9,
	"trial_iron_gauntlet": 12,
}

const EXPECTED_REINFORCEMENT_ENTRIES: Dictionary = {
	"trial_blitz": 1,
	"trial_last_stand": 3,
	"trial_vanguard_seize": 2,
	"trial_iron_gauntlet": 2,
}

const ALLOWED_BACKDROPS: PackedStringArray = [
	"border_crossing",
	"ember_vale",
	"desert_canyon",
	"highland_fortress",
	"border_citadel",
]

## Places that only the story shows; the board keeps the look of its backdrop_id.
const SCENE_BACKDROPS: Dictionary = {
	"trial_iron_gauntlet": "trial_arena",
}

const ALLOWED_CUTSCENE_KINDS: PackedStringArray = [
	"dialogue",
	"narration",
	"title_card",
]

const ALLOWED_OBJECTIVE_TYPES: PackedStringArray = [
	"rout",
	"defeat_boss",
	"survive_turns",
	"seize",
]


func run_tests(t: TestContext) -> void:
	t.run_case("registry_loads_with_zero_errors_and_trial_manifest", func() -> void:
		_test_registry_and_manifest(t)
	)
	t.run_case("trial_maps_contract_fields_spawns_reinforcements_cutscenes", func() -> void:
		_test_map_contracts(t)
	)
	t.run_case("trial_battles_setup_unit_counts_and_objective_summaries", func() -> void:
		_test_battle_setup_and_summaries(t)
	)
	t.run_case("trial_reinforcements_spawn_on_schedule", func() -> void:
		_test_reinforcement_schedule(t)
	)
	t.run_case("seize_tile_reachable_within_8_movement_turns", func() -> void:
		_test_seize_reachability(t)
	)
	t.run_case("trial_maps_ai_smoke_commands_execute_cleanly", func() -> void:
		_test_ai_smoke(t)
	)
	t.run_case("game_design_notes_exists_and_non_empty", func() -> void:
		_test_design_notes_doc(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must load base + all mod packs with zero errors")
	return reg


func _test_registry_and_manifest(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var manifests: Array[ManifestDef] = reg.get_manifests()
	t.assert_gte(float(manifests.size()), 2.0, "Base + trial manifests should be loaded")

	var trial_manifest: ManifestDef = null
	for manifest: ManifestDef in manifests:
		if manifest.id == "tactical_trials":
			trial_manifest = manifest
	t.assert_not_null(trial_manifest, "tactical_trials manifest must be registered")
	if trial_manifest != null:
		t.assert_eq(trial_manifest.name, "Tactical Trials & Challenge Pack")
		t.assert_eq(trial_manifest.version, "0.1.0")
		t.assert_eq(trial_manifest.load_order, 40)
		t.assert_eq(trial_manifest.dependencies, ["base"])
		for hook_key: String in ["turn_schedulers", "combat_presenters", "ai_profiles"]:
			var hook_map: Dictionary = trial_manifest.script_hooks.get(hook_key, {}) as Dictionary
			t.assert_empty(hook_map, "tactical_trials script_hooks['%s'] must be empty" % hook_key)

	var map_ids: PackedStringArray = reg.list_ids("maps")
	for map_id: String in TRIAL_MAP_IDS:
		t.assert_true(map_ids.has(map_id), "Map '%s' must be registered" % map_id)
		t.assert_not_null(reg.get_map_def(map_id), "MapDef '%s' must hydrate" % map_id)

	for char_id: String in ["trial_sentinel", "trial_reaver", "trial_commander"]:
		t.assert_not_null(reg.get_character_def(char_id), "Trial character '%s' must exist" % char_id)
	for item_id: String in ["trial_ward_charm", "trial_field_tonic"]:
		t.assert_not_null(reg.get_item_def(item_id), "Trial item '%s' must exist" % item_id)

	# Trial characters only depend on base classes/items.
	var sentinel: CharacterDef = reg.get_character_def("trial_sentinel")
	if sentinel != null:
		t.assert_eq(sentinel.starting_class_id, "vanguard")
		for item_id: String in sentinel.starting_bag:
			t.assert_not_null(reg.get_item_def(item_id), "Sentinel bag item '%s' must resolve" % item_id)
		for slot_key: Variant in sentinel.starting_equipment.keys():
			t.assert_not_null(reg.get_item_def(String(sentinel.starting_equipment[slot_key])),
				"Sentinel equipment '%s' must resolve" % String(slot_key))


func _test_map_contracts(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for map_id: String in TRIAL_MAP_IDS:
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def, "MapDef '%s' must exist" % map_id)
		if map_def == null:
			continue

		t.assert_true(map_def.width >= 14 and map_def.width <= 20,
			"Map '%s' width %d must be within 14..20" % [map_id, map_def.width])
		t.assert_true(map_def.height >= 12 and map_def.height <= 16,
			"Map '%s' height %d must be within 12..16" % [map_id, map_def.height])
		t.assert_true(ALLOWED_BACKDROPS.has(map_def.backdrop_id),
			"Map '%s' backdrop_id '%s' must be a documented existing key" % [map_id, map_def.backdrop_id])
		t.assert_true(map_def.factions.has("player") and map_def.factions.has("enemy"),
			"Map '%s' must include player and enemy factions" % map_id)
		t.assert_not_null(reg.get_terrain(map_def.default_terrain),
			"Map '%s' default terrain must exist" % map_id)

		# Objective contract.
		var objective_type: String = String(map_def.objective.get("type", ""))
		t.assert_true(ALLOWED_OBJECTIVE_TYPES.has(objective_type),
			"Map '%s' objective type '%s' must be supported" % [map_id, objective_type])
		t.assert_eq(objective_type, String(EXPECTED_OBJECTIVE_TYPES[map_id]),
			"Map '%s' objective type must match design" % map_id)
		t.assert_true(String(map_def.objective.get("label", "")) != "",
			"Map '%s' objective label must be non-empty" % map_id)

		# Spawns + reinforcements.
		var top_spawns: Array = map_def.spawns as Array
		t.assert_eq(top_spawns.size(), int(EXPECTED_TOP_LEVEL_UNIT_COUNTS[map_id]),
			"Map '%s' top-level spawn count must match design" % map_id)
		t.assert_eq(map_def.reinforcements.size(), int(EXPECTED_REINFORCEMENT_ENTRIES[map_id]),
			"Map '%s' reinforcement entry count must match design" % map_id)

		var all_spawns: Array[Dictionary] = []
		for raw_top: Variant in top_spawns:
			if raw_top is Dictionary:
				all_spawns.append(raw_top as Dictionary)
		for r_entry: Dictionary in map_def.reinforcements:
			var r_turn: int = int(r_entry.get("turn", 0))
			var r_phase: String = String(r_entry.get("phase", ""))
			var r_faction: String = String(r_entry.get("faction", ""))
			var raw_r_spawns: Variant = r_entry.get("spawns", [])
			t.assert_true(r_turn >= 1, "Map '%s' reinforcement turn must be >= 1" % map_id)
			t.assert_true(r_phase == "" or r_phase == "player" or r_phase == "enemy" or r_phase == "ally",
				"Map '%s' reinforcement phase '%s' must be valid" % [map_id, r_phase])
			t.assert_eq(r_faction, "enemy", "Map '%s' reinforcement faction should be enemy" % map_id)
			t.assert_true(raw_r_spawns is Array and not (raw_r_spawns as Array).is_empty(),
				"Map '%s' reinforcement entry must contain spawns" % map_id)
			if raw_r_spawns is Array:
				for raw_rs: Variant in (raw_r_spawns as Array):
					if raw_rs is Dictionary:
						all_spawns.append(raw_rs as Dictionary)

		t.assert_true(map_def.reinforcements.size() >= 1, "Map '%s' must define reinforcements" % map_id)
		var seen_ids: Dictionary = {}
		var seen_tiles: Dictionary = {}
		var tile_map: Dictionary = map_def.get_tile_map()
		var spawn_by_id: Dictionary = {}
		for spawn: Dictionary in all_spawns:
			var uid: String = String(spawn.get("unit_id", ""))
			var char_id: String = String(spawn.get("character_id", ""))
			var sx: int = int(spawn.get("x", -1))
			var sy: int = int(spawn.get("y", -1))
			var pos: Vector2i = Vector2i(sx, sy)
			t.assert_true(uid != "", "Map '%s' spawn must have non-empty unit_id" % map_id)
			t.assert_false(seen_ids.has(uid), "Map '%s' duplicate unit_id '%s'" % [map_id, uid])
			seen_ids[uid] = true
			spawn_by_id[uid] = spawn
			t.assert_true(sx >= 0 and sx < map_def.width and sy >= 0 and sy < map_def.height,
				"Map '%s' spawn '%s' must be in bounds" % [map_id, uid])
			t.assert_false(seen_tiles.has(pos),
				"Map '%s' spawn '%s' must not share tile %s with '%s'" % [
					map_id, uid, str(pos), String(seen_tiles.get(pos, ""))
				])
			seen_tiles[pos] = uid

			var char_def: CharacterDef = reg.get_character_def(char_id)
			t.assert_not_null(char_def, "Map '%s' spawn '%s' character '%s' must exist" % [map_id, uid, char_id])
			if char_def != null:
				var class_def: ClassDef = reg.get_class_def(char_def.starting_class_id)
				t.assert_not_null(class_def, "Map '%s' spawn '%s' class must exist" % [map_id, uid])
				if class_def != null:
					var terrain_id: String = map_def.default_terrain
					if tile_map.has(pos):
						terrain_id = String((tile_map[pos] as Dictionary).get("terrain", map_def.default_terrain))
					var terrain_def: TerrainDef = reg.get_terrain(terrain_id)
					t.assert_not_null(terrain_def,
						"Map '%s' spawn '%s' terrain '%s' must exist" % [map_id, uid, terrain_id])
					if terrain_def != null:
						var cost: int = terrain_def.get_move_cost(class_def.movement_type)
						t.assert_true(cost >= 0 and cost < 99,
							"Map '%s' spawn '%s' (%s) at %s must be passable on '%s' (cost %d)" % [
								map_id, uid, class_def.movement_type, str(pos), terrain_id, cost
							])

		# Objective-specific contracts.
		if objective_type == "defeat_boss":
			var boss_id: String = String(map_def.objective.get("boss_id", ""))
			t.assert_true(boss_id != "", "Map '%s' defeat_boss requires boss_id" % map_id)
			t.assert_true(spawn_by_id.has(boss_id),
				"Map '%s' boss_id '%s' must match a top-level spawn unit_id" % [map_id, boss_id])
			if spawn_by_id.has(boss_id):
				var boss_spawn: Dictionary = spawn_by_id[boss_id] as Dictionary
				t.assert_eq(String(boss_spawn.get("faction", "")), "enemy",
					"Map '%s' boss must be an enemy spawn" % map_id)
		elif objective_type == "survive_turns":
			var turns: int = int(map_def.objective.get("turns", 0))
			t.assert_true(turns >= 3 and turns <= 5,
				"Map '%s' survive_turns count should be 3..5, got %d" % [map_id, turns])
		elif objective_type == "seize":
			var tx: int = int(map_def.objective.get("tile_x", -1))
			var ty: int = int(map_def.objective.get("tile_y", -1))
			var seize_pos: Vector2i = Vector2i(tx, ty)
			t.assert_true(tx >= 0 and tx < map_def.width and ty >= 0 and ty < map_def.height,
				"Map '%s' seize tile %s must be in bounds" % [map_id, str(seize_pos)])
			t.assert_false(seen_tiles.has(seize_pos),
				"Map '%s' seize tile must not be occupied by any spawn" % map_id)
			var seize_terrain_id: String = map_def.default_terrain
			if tile_map.has(seize_pos):
				seize_terrain_id = String((tile_map[seize_pos] as Dictionary).get("terrain", map_def.default_terrain))
			var seize_tdef: TerrainDef = reg.get_terrain(seize_terrain_id)
			t.assert_not_null(seize_tdef, "Map '%s' seize tile terrain must exist" % map_id)
			if seize_tdef != null:
				for mtype: String in ["infantry", "cavalry", "armored", "flier"]:
					var c: int = seize_tdef.get_move_cost(mtype)
					t.assert_true(c >= 0 and c < 99,
						"Map '%s' seize tile must be passable for %s (cost %d)" % [map_id, mtype, c])
			# A boss-like enemy guards the seize tile area.
			var guard_found: bool = false
			for spawn: Dictionary in all_spawns:
				if String(spawn.get("faction", "")) != "enemy":
					continue
				var spos: Vector2i = Vector2i(int(spawn.get("x", -1)), int(spawn.get("y", -1)))
				if TacticalGrid.manhattan(spos, seize_pos) <= 3:
					guard_found = true
					break
			t.assert_true(guard_found, "Map '%s' must place an enemy guard within 3 tiles of seize tile" % map_id)

		# Cutscene contract: non-empty, valid kinds, 2-5 beats each.
		var cutscene_fields: Dictionary = {
			"intro_cutscene": map_def.intro_cutscene,
			"outro_victory": map_def.outro_victory,
			"outro_defeat": map_def.outro_defeat,
		}
		for field_name: String in cutscene_fields.keys():
			var beats: Array = cutscene_fields[field_name] as Array
			t.assert_true(beats.size() >= 2 and beats.size() <= 5,
				"Map '%s' %s must have 2..5 beats (got %d)" % [map_id, field_name, beats.size()])
			for i: int in range(beats.size()):
				var beat: Dictionary = beats[i] as Dictionary
				var kind: String = String(beat.get("kind", ""))
				t.assert_true(ALLOWED_CUTSCENE_KINDS.has(kind),
					"Map '%s' %s beat %d kind '%s' invalid" % [map_id, field_name, i, kind])
				var beat_bg: String = String(beat.get("background", ""))
				if beat_bg != "":
					t.assert_true(beat_bg == map_def.backdrop_id or beat_bg == String(SCENE_BACKDROPS.get(map_id, "")),
						"Map '%s' %s beat %d background should be its backdrop_id or its own scene" % [map_id, field_name, i])
					t.assert_true(ResourceLoader.exists("res://assets/backdrops/backdrop_%s.png" % beat_bg),
						"Map '%s' %s beat %d background '%s' needs a picture" % [map_id, field_name, i, beat_bg])
				if kind == "dialogue":
					t.assert_true(String(beat.get("speaker", "")) != "",
						"Map '%s' %s beat %d dialogue needs a speaker" % [map_id, field_name, i])
					t.assert_true(String(beat.get("portrait_id", "")) != "",
						"Map '%s' %s beat %d dialogue needs a portrait_id" % [map_id, field_name, i])
					t.assert_true(String(beat.get("text", "")) != "",
						"Map '%s' %s beat %d dialogue needs text" % [map_id, field_name, i])
				elif kind == "narration":
					t.assert_true(String(beat.get("text", "")) != "",
						"Map '%s' %s beat %d narration needs text" % [map_id, field_name, i])
				elif kind == "title_card":
					t.assert_true(String(beat.get("title", "")) != "",
						"Map '%s' %s beat %d title_card needs a title" % [map_id, field_name, i])

	# Last stand enemy variety: archers, mages, cavalry across initial + waves.
	var stand_def: MapDef = reg.get_map_def("trial_last_stand")
	if stand_def != null:
		var class_tags: Dictionary = {}
		var collect: Array = stand_def.spawns.duplicate()
		for r_entry: Dictionary in stand_def.reinforcements:
			var r_spawns: Variant = r_entry.get("spawns", [])
			if r_spawns is Array:
				for rs: Variant in (r_spawns as Array):
					if rs is Dictionary:
						collect.append(rs as Dictionary)
		for raw_s: Variant in collect:
			var s: Dictionary = raw_s as Dictionary
			var ch: CharacterDef = reg.get_character_def(String(s.get("character_id", "")))
			if ch != null:
				class_tags[ch.starting_class_id] = true
		t.assert_true(class_tags.has("archer"), "trial_last_stand must include archers")
		t.assert_true(class_tags.has("mage"), "trial_last_stand must include a mage")
		t.assert_true(class_tags.has("cavalier"), "trial_last_stand must include cavalry")

	# Blitz must have a turn-2 enemy flank reinforcement.
	var blitz_def: MapDef = reg.get_map_def("trial_blitz")
	if blitz_def != null:
		var found_turn2_flank: bool = false
		for r_entry: Dictionary in blitz_def.reinforcements:
			if int(r_entry.get("turn", 0)) == 2 and String(r_entry.get("phase", "")) == "enemy":
				found_turn2_flank = true
		t.assert_true(found_turn2_flank, "trial_blitz must have a turn-2 enemy-phase flank reinforcement")


func _test_battle_setup_and_summaries(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for map_id: String in TRIAL_MAP_IDS:
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def)
		if map_def == null:
			continue
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 20261214)
		t.assert_eq(state.grid.width, map_def.width, "Map '%s' grid width must match" % map_id)
		t.assert_eq(state.grid.height, map_def.height, "Map '%s' grid height must match" % map_id)
		t.assert_eq(state.get_all_units(false).size(), int(EXPECTED_TOP_LEVEL_UNIT_COUNTS[map_id]),
			"Map '%s' setup must spawn exactly the top-level unit count" % map_id)
		t.assert_false(state.battle_over, "Map '%s' battle should not be over at setup" % map_id)

		# Every spawned unit sits unoccupied on its declared tile and on passable terrain.
		var occupied: Dictionary = {}
		for raw_spawn: Variant in (map_def.spawns as Array):
			var spawn: Dictionary = raw_spawn as Dictionary
			var uid: String = String(spawn.get("unit_id", ""))
			var unit: UnitInstance = state.get_unit(uid)
			t.assert_not_null(unit, "Map '%s' unit '%s' must exist after setup" % [map_id, uid])
			if unit == null:
				continue
			var expected_pos: Vector2i = Vector2i(int(spawn.get("x", -1)), int(spawn.get("y", -1)))
			t.assert_eq(unit.pos, expected_pos, "Map '%s' unit '%s' must spawn at declared tile" % [map_id, uid])
			t.assert_false(occupied.has(unit.pos),
				"Map '%s' unit '%s' spawn tile must be unoccupied by another unit" % [map_id, uid])
			occupied[unit.pos] = uid
			t.assert_eq(state.get_unit_at(unit.pos), unit,
				"Map '%s' get_unit_at spawn tile must return '%s'" % [map_id, uid])
			var mtype: String = unit.get_movement_type(reg)
			var move_cost: int = state.grid.get_move_cost(unit.pos, mtype)
			t.assert_true(move_cost >= 0 and move_cost < 99,
				"Map '%s' unit '%s' (%s) must stand on passable terrain (cost %d)" % [
					map_id, uid, mtype, move_cost
				])
			var reachable: Dictionary = state.get_reachable_tiles(uid)
			t.assert_true(reachable.has(unit.pos),
				"Map '%s' unit '%s' should be able to act from its spawn tile" % [map_id, uid])

		var summary: Dictionary = state.get_objective_summary()
		t.assert_eq(summary.size(), 4, "Map '%s' objective summary must have 4 keys" % map_id)
		t.assert_eq(String(summary.get("type", "")), String(EXPECTED_OBJECTIVE_TYPES[map_id]),
			"Map '%s' objective summary type must match map objective" % map_id)
		t.assert_true(String(summary.get("label", "")) != "", "Map '%s' summary label must be non-empty" % map_id)
		t.assert_true(String(summary.get("progress", "")) != "", "Map '%s' summary progress must be non-empty" % map_id)
		t.assert_false(bool(summary.get("completed", true)), "Map '%s' objective must not start completed" % map_id)


func _test_reinforcement_schedule(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for map_id: String in TRIAL_MAP_IDS:
		var map_def: MapDef = reg.get_map_def(map_id)
		if map_def == null:
			t.assert_not_null(map_def)
			continue
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 777)
		var arrived_count: int = 0
		var arrived_ids: Array[String] = []
		var steps: int = 0
		while not state.battle_over and steps < 8:
			var res: Dictionary = state.execute(BattleCommand.end_phase())
			t.assert_true(bool(res.get("ok", false)),
				"Map '%s' end_phase step %d should succeed: %s" % [map_id, steps, String(res.get("error", ""))])
			steps += 1
			for ev: Dictionary in (res.get("events", []) as Array[Dictionary]):
				if String(ev.get("type", "")) == "reinforcements_arrived":
					arrived_count += 1
					var raw_ids: Variant = ev.get("unit_ids", [])
					if raw_ids is Array:
						for uid_v: Variant in (raw_ids as Array):
							arrived_ids.append(String(uid_v))
		t.assert_gte(float(arrived_count), float(EXPECTED_REINFORCEMENT_ENTRIES[map_id]),
			"Map '%s' must fire all %d reinforcement entries within 8 phase ends" % [
				map_id, int(EXPECTED_REINFORCEMENT_ENTRIES[map_id])
			])

		var expected_ids: Array[String] = []
		for r_entry: Dictionary in map_def.reinforcements:
			var raw_spawns: Variant = r_entry.get("spawns", [])
			if raw_spawns is Array:
				for raw_s: Variant in (raw_spawns as Array):
					if raw_s is Dictionary:
						expected_ids.append(String((raw_s as Dictionary).get("unit_id", "")))
		for uid: String in expected_ids:
			t.assert_true(arrived_ids.has(uid),
				"Map '%s' reinforcement '%s' must arrive" % [map_id, uid])
			var spawned: UnitInstance = state.get_unit(uid)
			t.assert_not_null(spawned, "Map '%s' reinforcement unit '%s' must exist in state" % [map_id, uid])
			if spawned != null:
				t.assert_true(spawned.alive, "Map '%s' reinforcement '%s' must be alive" % [map_id, uid])
				var mtype: String = spawned.get_movement_type(reg)
				t.assert_true(state.grid.get_move_cost(spawned.pos, mtype) >= 0,
					"Map '%s' reinforcement '%s' must be on passable terrain" % [map_id, uid])

		# Survive-turns map must award victory once the final turn wraps.
		if map_id == "trial_last_stand":
			t.assert_true(state.battle_over, "trial_last_stand should end after surviving 4 turns")
			t.assert_eq(state.winner_faction, "player", "trial_last_stand should be a player victory when held")


func _test_seize_reachability(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var map_def: MapDef = reg.get_map_def("trial_vanguard_seize")
	t.assert_not_null(map_def, "trial_vanguard_seize must exist")
	if map_def == null:
		return
	var grid: TacticalGrid = TacticalGrid.new()
	grid.setup(map_def, reg)
	var goal: Vector2i = Vector2i(
		int(map_def.objective.get("tile_x", -1)),
		int(map_def.objective.get("tile_y", -1))
	)
	t.assert_true(grid.is_in_bounds(goal), "Seize tile must be in bounds")
	t.assert_eq(grid.get_move_cost(goal, "infantry") >= 0, true,
		"Seize tile must be passable for infantry")
	t.assert_true(grid.get_tile_hp(goal) >= 0, "Seize tile terrain must hydrate")

	var any_reachable: bool = false
	for raw_spawn: Variant in (map_def.spawns as Array):
		var spawn: Dictionary = raw_spawn as Dictionary
		if String(spawn.get("faction", "")) != "player":
			continue
		var char_def: CharacterDef = reg.get_character_def(String(spawn.get("character_id", "")))
		if char_def == null:
			continue
		var class_def: ClassDef = reg.get_class_def(char_def.starting_class_id)
		if class_def == null:
			continue
		var start: Vector2i = Vector2i(int(spawn.get("x", 0)), int(spawn.get("y", 0)))
		var mov: int = int(class_def.base_stats.get("mov", 5))
		var turns: int = _min_movement_turns(
			grid,
			start,
			goal,
			mov,
			class_def.movement_type,
			8
		)
		if turns >= 1 and turns <= 8:
			any_reachable = true
		t.assert_true(turns <= 8,
			"Player spawn '%s' must reach seize tile within 8 movement turns (got %d)" % [
				String(spawn.get("unit_id", "")), turns
			])
	t.assert_true(any_reachable, "Seize tile must be reachable from at least one player spawn within 8 turns")

	# The boss guard is not sitting on the seize tile and is near the area.
	var boss: UnitInstance = null
	for raw_spawn: Variant in (map_def.spawns as Array):
		var spawn: Dictionary = raw_spawn as Dictionary
		if String(spawn.get("character_id", "")) == "trial_commander":
			boss = UnitInstance.create_from_spawn(spawn, reg)
	t.assert_not_null(boss, "trial_vanguard_seize must include the trial_commander boss")
	if boss != null:
		t.assert_ne(boss.pos, goal, "Boss must not occupy the seize tile")
		t.assert_true(TacticalGrid.manhattan(boss.pos, goal) <= 2,
			"Boss should guard the seize tile area")


func _min_movement_turns(
	grid: TacticalGrid,
	start: Vector2i,
	goal: Vector2i,
	mov: int,
	movement_type: String,
	max_turns: int
) -> int:
	if start == goal:
		return 0
	var frontier: Dictionary = { start: true }
	for turn: int in range(1, max_turns + 1):
		var next_frontier: Dictionary = frontier.duplicate()
		for key: Variant in frontier.keys():
			var src: Vector2i = key as Vector2i
			var reachable: Dictionary = Pathfinder.get_reachable_tiles(
				grid,
				src,
				mov,
				movement_type,
				"player",
				{}
			)
			for r_key: Variant in reachable.keys():
				next_frontier[r_key as Vector2i] = true
		frontier = next_frontier
		if frontier.has(goal):
			return turn
	return -1


func _test_ai_smoke(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for map_id: String in TRIAL_MAP_IDS:
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 1337)
		t.assert_eq(state.map_id, map_id, "BattleState should track map_id '%s'" % map_id)

		var pending: Array[BattleCommand] = []
		var commands_executed: int = 0
		var failed_commands: int = 0
		var max_commands: int = 90
		while commands_executed < max_commands and not state.battle_over:
			if state.get_turn_number() > 4:
				break
			var cmd: BattleCommand = null
			if not pending.is_empty():
				cmd = pending[0] as BattleCommand
				pending.remove_at(0)
			else:
				var faction: String = state.get_current_faction()
				if faction == "":
					break
				var actor: UnitInstance = null
				for unit: UnitInstance in state.get_faction_units(faction, true):
					if state.can_unit_act(unit.unit_id):
						actor = unit
						break
				if actor == null:
					cmd = BattleCommand.end_phase()
				else:
					var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, actor.unit_id)
					if plan.is_empty():
						cmd = BattleCommand.wait(actor.unit_id)
					else:
						cmd = plan[0] as BattleCommand
						for i: int in range(1, plan.size()):
							pending.append(plan[i] as BattleCommand)
			if cmd == null:
				break
			var res: Dictionary = state.execute(cmd)
			commands_executed += 1
			if not bool(res.get("ok", false)):
				failed_commands += 1
		t.assert_gt(float(commands_executed), 0.0,
			"Map '%s' AI smoke should execute at least one command" % map_id)
		t.assert_eq(failed_commands, 0,
			"Map '%s' AI smoke must execute every command without errors" % map_id)

		# State remains coherent after the bounded run.
		var summary: Dictionary = state.get_objective_summary()
		t.assert_eq(summary.size(), 4, "Map '%s' summary shape must survive AI run" % map_id)
		t.assert_true(String(summary.get("label", "")) != "", "Map '%s' summary label must stay non-empty" % map_id)
		var occupied: Dictionary = {}
		for unit: UnitInstance in state.get_all_units(true):
			t.assert_true(state.grid.is_in_bounds(unit.pos),
				"Map '%s' living unit '%s' must be in bounds after AI run" % [map_id, unit.unit_id])
			t.assert_false(occupied.has(unit.pos),
				"Map '%s' living units must not overlap at %s" % [map_id, str(unit.pos)])
			occupied[unit.pos] = unit.unit_id
			t.assert_true(unit.hp >= 1 and unit.hp <= unit.get_max_hp(reg),
				"Map '%s' unit '%s' HP must be valid after AI run" % [map_id, unit.unit_id])
			var mtype: String = unit.get_movement_type(reg)
			t.assert_true(state.grid.get_move_cost(unit.pos, mtype) >= 0,
				"Map '%s' unit '%s' must stand on passable terrain after AI run" % [map_id, unit.unit_id])


func _test_design_notes_doc(t: TestContext) -> void:
	var path: String = "res://docs/GAME_DESIGN_NOTES.md"
	t.assert_true(FileAccess.file_exists(path), "docs/GAME_DESIGN_NOTES.md must exist")
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	t.assert_not_null(file, "docs/GAME_DESIGN_NOTES.md must be readable")
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	t.assert_true(text.length() > 1000, "docs/GAME_DESIGN_NOTES.md must contain substantive content")
	t.assert_true(text.find("Tactical Trials") >= 0,
		"docs/GAME_DESIGN_NOTES.md must document the Tactical Trials pack")
	t.assert_true(text.find("Recommendations") >= 0 or text.find("recommendations") >= 0,
		"docs/GAME_DESIGN_NOTES.md must include prioritized recommendations")
	t.assert_true(text.find("trial_blitz") >= 0 and text.find("trial_last_stand") >= 0
		and text.find("trial_vanguard_seize") >= 0 and text.find("trial_iron_gauntlet") >= 0,
		"docs/GAME_DESIGN_NOTES.md must cover every trial map")
