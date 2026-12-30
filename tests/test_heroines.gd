extends RefCounted
## The seven heroines: who they are, where they join, what they say there, and the one thing each
## of them does on the board. Pictures and figures are checked by the coverage suites.

## id -> class, map, unit id on that map
const HEROINES: Dictionary = {
	"amara": ["mage", "armory_trials", "player_5"],
	"neris": ["mage", "shadow_citadel", "citadel_neris"],
	"rhaska": ["halberdier", "highland_fortress", "player_7"],
	"samira": ["dancer", "desert_canyon", "player_6"],
	"akane": ["shrine_guardian", "border_citadel", "player_7"],
	"leona": ["sword_lord", "ember_vale", "player_7"],
	"sigrun": ["frost_warden", "glacier_keep", "player_5"],
}
## The enemies who got stronger with them, so that no map got easier: map -> unit id -> character
const COUNTERWEIGHTS: Dictionary = {
	"armory_trials": {"enemy_3": "armory_acolyte", "armory_reinf_2": "armory_acolyte"},
	"shadow_citadel": {"citadel_brigand_1": "cavalier_1", "citadel_reinf_brigand": "cavalier_1"},
	"highland_fortress": {"enemy_2": "boneguard"},
	"desert_canyon": {"enemy_8": "orc_warlord", "desert_reinf_2": "cavalier_1"},
	"border_citadel": {"enemy_2": "highland_scaleblade"},
	"ember_vale": {"enemy_4": "cavalier_1", "ember_reinf_1": "cavalier_1"},
	"glacier_keep": {"enemy_6": "frost_caster"},
}
## Everybody on the map, later waves included: one more than before the heroine came, never two
const MOST_UNITS: Dictionary = {
	"armory_trials": 16,
	"shadow_citadel": 15,
	"highland_fortress": 16,
	"desert_canyon": 16,
	"border_citadel": 24,
	"ember_vale": 19,
	"glacier_keep": 14,
}
const NEW_CLASSES: PackedStringArray = ["sword_lord", "halberdier", "shrine_guardian"]


func run_tests(t: TestContext) -> void:
	t.run_case("heroines_have_complete_data", func() -> void: _test_data(t))
	t.run_case("heroines_join_on_their_map_and_speak_there", func() -> void: _test_maps(t))
	t.run_case("heroines_new_classes_are_playable", func() -> void: _test_classes(t))
	t.run_case("leona_strikes_once_and_hard_and_breaks_walls", func() -> void: _test_leona(t))
	t.run_case("rhaska_takes_half_when_wounded_and_hunts_fliers", func() -> void: _test_rhaska(t))
	t.run_case("akane_mends_pulls_and_is_hard_to_hit_in_line", func() -> void: _test_akane(t))
	t.run_case("neris_slows_what_she_hits", func() -> void: _test_neris(t))
	t.run_case("amara_strikes_hardest_unhurt_with_tomes_from_wren", func() -> void: _test_amara(t))
	t.run_case("samira_dances_and_likes_the_sand", func() -> void: _test_samira(t))
	t.run_case("sigrun_fights_best_on_ice", func() -> void: _test_sigrun(t))


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	t.assert_empty(reg.load_all(), "All packs should load without errors")
	return reg


func _new_state(t: TestContext, map_id: String) -> BattleState:
	var state: BattleState = BattleState.new()
	state.setup(_load_registry(t), map_id, 4711)
	return state


## A duel on open ground: everybody else is far away, both stand on the given terrain.
func _duel(state: BattleState, attacker: String, defender: String, terrain: String, distance: int = 1) -> CombatForecast:
	var a: UnitInstance = state.get_unit(attacker)
	var d: UnitInstance = state.get_unit(defender)
	var others: Array[UnitInstance] = [a, d]
	a.pos = Vector2i(9, 9)
	d.pos = Vector2i(9 + distance, 9)
	for tile: Vector2i in [a.pos, d.pos]:
		state.grid.set_tile_terrain(tile, terrain)
	return CombatResolver.forecast(a, d, state.grid, state.registry, others)


func _test_data(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var bag_capacity: int = reg.get_ruleset().bag_capacity
	for id: String in HEROINES.keys():
		var def: CharacterDef = reg.get_character_def(id)
		t.assert_not_null(def, "Character '%s' should exist" % id)
		if def == null:
			continue
		t.assert_eq(def.name, id.capitalize())
		t.assert_eq(def.faction, "player", "%s is a recruit" % id)
		t.assert_eq(def.starting_class_id, String(HEROINES[id][0]), "%s's class" % id)
		t.assert_eq(def.portrait_id, "portrait_" + id)
		t.assert_eq(def.sprite_id, "unit_" + id)
		t.assert_lte(def.starting_bag.size(), bag_capacity, "%s's bag fits" % id)
		for skill_id: String in def.personal_skills:
			t.assert_not_null(reg.get_skill_def(skill_id), "%s: skill '%s' should exist" % [id, skill_id])
		var unit: UnitInstance = UnitInstance.create_from_spawn({ "unit_id": id, "character_id": id }, reg)
		t.assert_not_null(unit.get_equipped_weapon(), "%s starts armed" % id)
		t.assert_eq(unit.bag.size(), def.starting_bag.size(), "%s: every bag item should exist" % id)
		var items: Array[ItemInstance] = [unit.get_equipped_weapon()]
		items.append_array(unit.bag)
		for item: ItemInstance in items:
			var item_def: ItemDef = reg.get_item_def(item.item_id)
			if item_def.is_weapon():
				t.assert_true(unit.can_equip_item(item_def, "weapon", reg), "%s can use '%s'" % [id, item.item_id])
		t.assert_eq(unit.get_weight_speed_penalty(reg), 0, "%s carries her own weapon with ease" % id)


func _test_maps(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for id: String in HEROINES.keys():
		var map_id: String = String(HEROINES[id][1])
		for other_id: String in reg.list_ids("maps"):
			var map_def: MapDef = reg.get_map_def(other_id)
			var on_start: Array[String] = []
			for spawn: Dictionary in map_def.spawns:
				if String(spawn["character_id"]) == id:
					on_start.append(String(spawn["unit_id"]))
			t.assert_eq(on_start.size(), 1 if other_id == map_id else 0, "%s joins on %s, not on %s" % [id, map_id, other_id])
			# Saved levels and items are laid over the player's units when the battle starts, so
			# a recruit who only arrives in a later wave would come without them.
			for wave: Dictionary in map_def.reinforcements:
				for spawn: Dictionary in wave["spawns"]:
					t.assert_ne(String(spawn["character_id"]), id, "%s is there from the first turn" % id)

		var characters: Dictionary = {}
		var own_def: MapDef = reg.get_map_def(map_id)
		var all_spawns: Array = own_def.spawns.duplicate()
		for wave: Dictionary in own_def.reinforcements:
			all_spawns.append_array(wave["spawns"])
		for spawn: Dictionary in all_spawns:
			if String(spawn["faction"]) == "enemy":
				characters[String(spawn["unit_id"])] = String(spawn["character_id"])
		var stronger: Dictionary = COUNTERWEIGHTS[map_id]
		for enemy_id: String in stronger.keys():
			t.assert_eq(String(characters.get(enemy_id, "")), String(stronger[enemy_id]), "%s: '%s' makes up for %s" % [map_id, enemy_id, id])
		t.assert_true(all_spawns.size() <= int(MOST_UNITS[map_id]), "%s is not more crowded than one recruit makes it (%d units)" % [map_id, all_spawns.size()])

		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 4711)
		var unit: UnitInstance = state.get_unit(String(HEROINES[id][2]))
		t.assert_not_null(unit, "%s should stand on %s" % [id, map_id])
		if unit == null:
			continue
		t.assert_eq(unit.character_id, id)
		t.assert_eq(unit.faction, "player")
		t.assert_gt(float(state.get_reachable_tiles(unit.unit_id).size()), 1.0, "%s can move away from her place" % id)

		var lines: Array[Dictionary] = []
		for beat: Dictionary in reg.get_map_def(map_id).intro_cutscene:
			if String(beat.get("speaker", "")) == unit.display_name:
				lines.append(beat)
		t.assert_eq(lines.size(), 1, "%s should have one line in the opening scene of %s" % [id, map_id])
		for beat: Dictionary in lines:
			t.assert_eq(String(beat["portrait_id"]), "portrait_" + id)
			t.assert_lte(String(beat["text"]).length(), 170, "%s's line should fit the text box" % id)


func _test_classes(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "demo_skirmish")
	for class_id: String in NEW_CLASSES:
		var def: ClassDef = state.registry.get_class_def(class_id)
		t.assert_not_null(def, "Class '%s' should exist" % class_id)
		if def == null:
			continue
		t.assert_true(state.is_class_playable(class_id), "Class '%s' is open to the player" % class_id)
		t.assert_false(def.assist_skills.is_empty(), "Class '%s' has an assist" % class_id)
		t.assert_false(def.class_skills.is_empty(), "Class '%s' has skills" % class_id)
		for entry: Dictionary in def.class_skills:
			t.assert_not_null(state.registry.get_skill_def(String(entry["skill_id"])), "Skill '%s' should exist" % entry["skill_id"])


func _test_leona(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "ember_vale")
	var leona: UnitInstance = state.get_unit("player_7")
	var attack: CombatForecast = _duel(state, "player_7", "enemy_1", "plains")
	t.assert_true(attack.attacker_triggered_skills.has("single_stroke"))
	t.assert_eq(attack.attacker_strikes, 1, "One stroke when she attacks")
	var defense: CombatForecast = _duel(state, "enemy_1", "player_7", "plains")
	t.assert_gt(float(attack.attacker_damage), float(defense.defender_damage), "Her stroke is stronger than her counter")
	t.assert_eq(attack.attacker_as, defense.defender_as - 4, "She is slower while she swings")

	var brigand: UnitInstance = state.get_unit("enemy_1")
	brigand.level_bonus_stats["spd"] = 2
	t.assert_eq(_duel(state, "player_7", "enemy_1", "plains").defender_strikes, 2, "A quick foe answers twice")

	var greatsword: ItemDef = state.registry.get_item_def(leona.get_equipped_weapon().item_id)
	leona.pos = Vector2i(13, 13)
	t.assert_eq(state.grid.get_terrain_id(Vector2i(13, 12)), "barricade", "Setup: a barricade beside her")
	t.assert_true(bool(state.execute(BattleCommand.attack_terrain("player_7", Vector2i(13, 12)))["ok"]), "She can strike a wall")
	t.assert_ne(state.grid.get_terrain_id(Vector2i(13, 12)), "barricade", "One blow of the %s breaks a barricade" % greatsword.name)


func _test_rhaska(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "highland_fortress")
	var rhaska: UnitInstance = state.get_unit("player_7")
	var fresh: CombatForecast = _duel(state, "enemy_1", "player_7", "plains")
	t.assert_gt(float(fresh.attacker_damage), 1.0, "Setup: the marauder hurts her")
	rhaska.hp = rhaska.get_max_hp(state.registry) / 2
	var wounded: CombatForecast = _duel(state, "enemy_1", "player_7", "plains")
	t.assert_true(wounded.defender_triggered_skills.has("hold_fast"))
	t.assert_eq(wounded.attacker_damage, roundi(fresh.attacker_damage * 0.5), "Wounded, she takes half")
	t.assert_false(_duel(state, "player_7", "enemy_1", "plains").attacker_triggered_skills.has("wing_clipper"), "No wings on a berserker")
	t.assert_true(_duel(state, "player_7", "enemy_8", "plains").attacker_triggered_skills.has("wing_clipper"), "Vexis flies")


func _test_akane(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "border_citadel")
	var akane: UnitInstance = state.get_unit("player_7")
	var friend: UnitInstance = state.get_unit("player_2")
	var foe: UnitInstance = state.get_unit("enemy_2")
	akane.pos = Vector2i(10, 12)
	friend.pos = Vector2i(10, 14)
	foe.pos = Vector2i(11, 12)
	var alone: CombatForecast = state.get_combat_forecast("enemy_2", "player_7")
	friend.pos = Vector2i(10, 13)
	var in_line: CombatForecast = state.get_combat_forecast("enemy_2", "player_7")
	t.assert_gt(float(alone.attacker_hit), 20.0, "Setup: the raider can hit her")
	t.assert_eq(in_line.attacker_hit, alone.attacker_hit - 20, "Beside an ally the bells lead blows astray")

	friend.hp = 5
	t.assert_true(state.get_healable_ally_ids("player_7").has("player_2"), "She can mend a friend")
	foe.pos = Vector2i(10, 1)
	t.assert_true(bool(state.execute(BattleCommand.assist("player_7", "reposition", "player_2"))["ok"]), "She can pull a friend back")
	t.assert_eq(friend.pos, Vector2i(10, 11), "He stands on her other side")


func _test_neris(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "shadow_citadel")
	var neris: UnitInstance = state.get_unit("citadel_neris")
	var foe: UnitInstance = state.get_unit("citadel_cavalier")
	neris.pos = Vector2i(9, 9)
	foe.pos = Vector2i(9, 11)
	foe.level_bonus_stats["hp"] = 50
	foe.hp = foe.get_max_hp(state.registry)
	var before: Dictionary = foe.get_effective_stats(state.registry)
	# Hits are rolled: her light finds the rider within a few tries.
	for i: int in range(12):
		if foe.has_status("slow"):
			break
		CombatResolver.resolve(neris, foe, state.grid, state.registry, state.rng, [neris, foe] as Array[UnitInstance])
	t.assert_true(foe.has_status("slow"), "Her lantern slows whom it hits")
	var after: Dictionary = foe.get_effective_stats(state.registry)
	t.assert_eq(int(after["mov"]), int(before["mov"]) - 2)
	t.assert_lt(int(after["spd"]), int(before["spd"]))
	var has_torch: bool = neris.bag.any(func(item: ItemInstance) -> bool: return item.item_id == "torch")
	t.assert_true(has_torch, "She brings light into the fog")


func _test_amara(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "armory_trials")
	var unhurt: CombatForecast = _duel(state, "player_5", "enemy_boss", "plains", 2)
	state.get_unit("player_5").hp -= 1
	var hurt: CombatForecast = _duel(state, "player_5", "enemy_boss", "plains", 2)
	t.assert_eq(unhurt.attacker_damage, hurt.attacker_damage + 3, "Her star falls hardest while nobody has touched her")
	t.assert_gt(float(unhurt.attacker_hit), float(hurt.attacker_hit))
	var amara: CharacterDef = state.registry.get_character_def("amara")
	var wren: CharacterDef = state.registry.get_character_def("wren")
	for tome: String in ["firestorm_tome", "radiant_tome"]:
		t.assert_false(wren.starting_bag.has(tome), "Wren gave '%s' away" % tome)
		t.assert_true(
			amara.starting_bag.has(tome) or String(amara.starting_equipment["weapon"]) == tome, "Amara has '%s' now" % tome
		)


func _test_samira(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "desert_canyon")
	var rowan: UnitInstance = state.get_unit("player_1")
	state.get_unit("player_6").pos = rowan.pos + Vector2i(0, 1)
	rowan.has_acted = true
	t.assert_true(bool(state.execute(BattleCommand.assist("player_6", "dance", "player_1"))["ok"]), "She dances for Rowan")
	t.assert_true(state.can_unit_act("player_1"), "Rowan acts again")
	t.assert_true(_duel(state, "player_6", "enemy_3", "desert").attacker_triggered_skills.has("sand_stride"))
	t.assert_false(_duel(state, "player_6", "enemy_3", "road").attacker_triggered_skills.has("sand_stride"))


func _test_sigrun(t: TestContext) -> void:
	var state: BattleState = _new_state(t, "glacier_keep")
	var on_ice: CombatForecast = _duel(state, "enemy_6", "player_5", "ice")
	var on_plains: CombatForecast = _duel(state, "enemy_6", "player_5", "plains")
	t.assert_true(on_ice.defender_triggered_skills.has("ice_runner"))
	t.assert_eq(on_ice.defender_damage, on_plains.defender_damage + 3)
	t.assert_lt(on_ice.attacker_hit, on_plains.attacker_hit, "She is hard to hit on ice")
