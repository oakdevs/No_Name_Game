extends RefCounted
## The eight classes of the second cast (rogue, blade master, dragoon, war monk, bard, alchemist,
## beast tamer, siege engineer): each role happens when it should and not otherwise, players can
## change into and out of them, and their named characters stand on their maps.

## class id -> [character id, character name, faction, map id]
const CAST: Dictionary = {
	"rogue": ["corvin", "Corvin", "player", "dusk_marsh"],
	"blade_master": ["ishiro", "Ishiro", "player", "trial_blitz"],
	"dragoon": ["vargan", "Vargan", "enemy", "frostspire_pass"],
	"war_monk": ["oswin", "Brother Oswin", "player", "demo_skirmish"],
	"bard": ["silvan", "Silvan", "player", "trial_vanguard_seize"],
	"alchemist": ["fizzik", "Fizzik", "enemy", "highland_fortress"],
	"beast_tamer": ["torgal", "Torgal", "enemy", "desert_canyon"],
	"siege_engineer": ["dolgrim", "Dolgrim", "enemy", "trial_last_stand"],
}
const SURE_HIT: int = 1000
const SURE_MISS: int = -1000


func run_tests(t: TestContext) -> void:
	for case_def: Array in [
		["rogue_steps_back_after_attacking", _test_rogue_steps_back],
		["rogue_steps_aside_or_stays_when_blocked", _test_rogue_blocked],
		["rogue_does_not_step_back_when_attacked", _test_rogue_as_defender],
		["rogue_side_cut_only_when_initiating", _test_rogue_side_cut],
		["blade_master_wins_on_the_counter", _test_blade_master],
		["dragoon_gains_from_height_only", _test_dragoon_height],
		["dragoon_crosses_what_infantry_cannot", _test_dragoon_movement],
		["war_monk_heals_neighbours_with_each_hit", _test_war_monk],
		["war_monk_shelter_needs_an_ally", _test_war_monk_shelter],
		["bard_song_strengthens_neighbours_for_one_turn", _test_bard_song],
		["bard_closing_verse_guards_the_enemy_phase", _test_bard_verse],
		["alchemist_splash_hits_foes_beside_the_target", _test_alchemist_splash],
		["alchemist_splash_never_kills_and_needs_a_hit", _test_alchemist_limits],
		["beast_tamer_bite_ignores_armor", _test_beast_tamer_bite],
		["beast_tamer_pack_needs_two_allies", _test_beast_tamer_pack],
		["siege_engineer_breaks_walls_from_afar", _test_siege_engineer_wall],
		["siege_engineer_ai_opens_a_walled_map", _test_siege_engineer_ai],
		["siege_engineer_skills_need_armor_and_rubble", _test_siege_engineer_skills],
		["class_change_to_and_from_each_new_class", _test_class_change],
		["mastered_skills_stay_after_a_class_change", _test_mastery],
		["ai_uses_each_new_class", _test_ai_uses_classes],
		["named_characters_stand_on_their_maps", _test_cast_on_maps],
		["bad_effect_scopes_are_reported", _test_scope_validation],
	]:
		t.run_case(String(case_def[0]), func() -> void: (case_def[1] as Callable).call(t))


## A 9x7 plains map. Each spawn is [unit id, class id or "@character id", faction, x, y].
func _new_battle(spawns: Array, tiles: Array[Dictionary] = []) -> BattleState:
	var reg: DataRegistry = DataRegistry.new()
	reg.load_all()
	var raw_spawns: Array[Dictionary] = []
	for entry: Array in spawns:
		var spawn: Dictionary = {
			"unit_id": entry[0], "character_id": "", "faction": entry[2], "x": entry[3], "y": entry[4],
		}
		if String(entry[1]).begins_with("@"):
			spawn["character_id"] = String(entry[1]).substr(1)
		else:
			spawn["class_id"] = entry[1]
		raw_spawns.append(spawn)
	reg._maps["test_new_classes"] = MapDef.from_dict({
		"id": "test_new_classes", "name": "Test", "width": 9, "height": 7,
		"default_terrain": "plains", "factions": ["player", "enemy"],
		"tiles": tiles, "spawns": raw_spawns,
	})
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_new_classes", 7)
	return state


## Gives the unit a weapon that always hits or always misses, never crits and has no other side effects.
func _arm(state: BattleState, unit_id: String, item_id: String, hit: int = SURE_HIT) -> UnitInstance:
	var def: ItemDef = state.registry.get_item_def(item_id)
	def.hit = hit
	def.crit = -SURE_HIT
	def.inflicts_status = {}
	var unit: UnitInstance = state.get_unit(unit_id)
	unit.equipment["weapon"] = ItemInstance.from_def(def, "%s_%s" % [unit_id, item_id])
	return unit


func _attack(t: TestContext, state: BattleState, attacker: String, defender: String) -> Array[Dictionary]:
	var result: Dictionary = state.execute(BattleCommand.attack(attacker, defender))
	t.assert_true(bool(result["ok"]), "Attack should be legal: %s" % String(result["error"]))
	return result["events"] as Array[Dictionary]


func _find(events: Array[Dictionary], type: String, skill_id: String = "") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in events:
		if String(event["type"]) == type and (skill_id == "" or String(event.get("skill_id", "")) == skill_id):
			found.append(event)
	return found


func _index_of(events: Array[Dictionary], type: String) -> int:
	for i: int in range(events.size()):
		if String(events[i]["type"]) == type:
			return i
	return -1


func _test_rogue_steps_back(t: TestContext) -> void:
	var state: BattleState = _new_battle([["a", "rogue", "player", 4, 3], ["e", "knight", "enemy", 5, 3]])
	_arm(state, "a", "iron_sword")
	_arm(state, "e", "iron_lance", SURE_MISS)
	var events: Array[Dictionary] = _attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("a").pos, Vector2i(3, 3), "The rogue slips straight back")
	var moves: Array[Dictionary] = _find(events, "unit_moved")
	t.assert_eq(moves.size(), 1, "The step is reported once")
	if moves.size() == 1:
		t.assert_eq(moves[0]["path"], [Vector2i(4, 3), Vector2i(3, 3)] as Array[Vector2i])
	t.assert_gt(_index_of(events, "unit_moved"), _index_of(events, "combat_ended"), "The step comes after the duel")
	t.assert_true(state.get_unit("a").has_acted, "The rogue's turn is over")
	t.assert_true(bool(state.rollback()["ok"]))
	t.assert_eq(state.get_unit("a").pos, Vector2i(4, 3), "Undo takes the step back too")

	state = _new_battle([["a", "vanguard", "player", 4, 3], ["e", "knight", "enemy", 5, 3]])
	_arm(state, "a", "iron_sword")
	_arm(state, "e", "iron_lance", SURE_MISS)
	_attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("a").pos, Vector2i(4, 3), "Other classes stay where they struck")


func _test_rogue_blocked(t: TestContext) -> void:
	var wall: Array[Dictionary] = [{ "x": 3, "y": 3, "terrain": "water" }]
	var state: BattleState = _new_battle([["a", "rogue", "player", 4, 3], ["e", "knight", "enemy", 5, 3]], wall)
	_arm(state, "a", "iron_sword")
	_arm(state, "e", "iron_lance", SURE_MISS)
	_attack(t, state, "a", "e")
	var pos: Vector2i = state.get_unit("a").pos
	t.assert_eq(pos, Vector2i(4, 4), "With water behind him he slips to the side")
	t.assert_eq(TacticalGrid.manhattan(pos, Vector2i(5, 3)), 2, "He is out of melee reach")

	state = _new_battle([
		["a", "rogue", "player", 4, 3], ["e", "knight", "enemy", 5, 3],
		["b1", "archer", "player", 3, 3], ["b2", "archer", "player", 4, 2], ["b3", "archer", "player", 4, 4],
	])
	_arm(state, "a", "iron_sword")
	_arm(state, "e", "iron_lance", SURE_MISS)
	var events: Array[Dictionary] = _attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("a").pos, Vector2i(4, 3), "With no free tile he stays")
	t.assert_empty(_find(events, "unit_moved"))


func _test_rogue_as_defender(t: TestContext) -> void:
	var state: BattleState = _new_battle([["a", "knight", "player", 4, 3], ["e", "rogue", "enemy", 5, 3]])
	_arm(state, "a", "iron_lance", SURE_MISS)
	_arm(state, "e", "iron_sword")
	var events: Array[Dictionary] = _attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("e").pos, Vector2i(5, 3), "An attacked rogue holds his tile")
	t.assert_empty(_find(events, "unit_moved"))

	state = _new_battle([["a", "rogue", "player", 4, 3], ["e", "knight", "enemy", 5, 3]])
	_arm(state, "a", "iron_sword").hp = 1
	_arm(state, "e", "iron_lance")
	events = _attack(t, state, "a", "e")
	t.assert_false(state.get_unit("a").alive, "Setup: the counter kills the rogue")
	t.assert_empty(_find(events, "unit_moved"), "The fallen do not slip away")


func _test_rogue_side_cut(t: TestContext) -> void:
	var state: BattleState = _new_battle([["a", "rogue", "player", 4, 3], ["e", "vanguard", "enemy", 5, 3]])
	var rogue: UnitInstance = state.get_unit("a")
	rogue.equipment["weapon"] = ItemInstance.from_def(state.registry.get_item_def("iron_sword"), "s1")
	state.get_unit("e").equipment["weapon"] = ItemInstance.from_def(state.registry.get_item_def("iron_sword"), "s2")
	var attack_before: int = state.get_combat_forecast("a", "e").defender_hit
	var defend_before: int = state.get_combat_forecast("e", "a").attacker_hit
	rogue.job_xp["rogue"] = 100
	t.assert_eq(state.get_combat_forecast("a", "e").defender_hit, attack_before - 20, "Side Cut spoils the counter")
	t.assert_eq(state.get_combat_forecast("e", "a").attacker_hit, defend_before, "It does nothing when he is attacked")


func _test_blade_master(t: TestContext) -> void:
	var state: BattleState = _new_battle([["a", "blade_master", "player", 4, 3], ["e", "brigand", "enemy", 5, 3]])
	var master: UnitInstance = _arm(state, "a", "iron_sword")
	_arm(state, "e", "iron_axe")
	var attacking: CombatForecast = state.get_combat_forecast("a", "e")
	var defending: CombatForecast = state.get_combat_forecast("e", "a")
	t.assert_eq(defending.defender_damage, attacking.attacker_damage + 4, "His counter hits harder than his attack")
	t.assert_true(defending.defender_triggered_skills.has("still_water"))
	t.assert_false(attacking.attacker_triggered_skills.has("still_water"), "Not when he starts the fight")

	t.assert_eq(defending.defender_strikes, 1, "Setup: he is not fast enough to strike twice")
	master.job_xp["blade_master"] = 100
	t.assert_eq(state.get_combat_forecast("e", "a").defender_strikes, 2, "Mastered, he answers twice")
	t.assert_eq(state.get_combat_forecast("a", "e").attacker_strikes, 1, "But he does not attack twice")
	master.hp = 5
	t.assert_eq(state.get_combat_forecast("e", "a").defender_strikes, 1, "Swift Reply ends below half HP")

	master.active_class_id = "archer"
	master.mastered_classes = ["blade_master"]
	_arm(state, "a", "iron_bow")
	state.get_unit("e").pos = Vector2i(6, 3)
	_arm(state, "e", "hand_axe")
	t.assert_false(
		state.get_combat_forecast("e", "a").defender_triggered_skills.has("still_water"),
		"Still Water needs a sword"
	)


func _test_dragoon_height(t: TestContext) -> void:
	var tiles: Array[Dictionary] = [
		{ "x": 4, "y": 3, "terrain": "mountain", "elevation": 0.85 },
		{ "x": 4, "y": 5, "terrain": "mountain", "elevation": 0.85 },
		{ "x": 5, "y": 5, "terrain": "mountain", "elevation": 0.85 },
	]
	var state: BattleState = _new_battle([["a", "dragoon", "player", 4, 3], ["e", "vanguard", "enemy", 5, 3]], tiles)
	var dragoon: UnitInstance = _arm(state, "a", "iron_lance")
	var foe: UnitInstance = _arm(state, "e", "iron_sword")
	var above: CombatForecast = state.get_combat_forecast("a", "e")
	t.assert_true(above.attacker_triggered_skills.has("skyfall"), "Skyfall triggers from above")
	dragoon.pos = Vector2i(5, 2)
	var level: CombatForecast = state.get_combat_forecast("a", "e")
	t.assert_false(level.attacker_triggered_skills.has("skyfall"), "Not on level ground")
	t.assert_eq(above.attacker_damage, level.attacker_damage + 5, "+4 from Skyfall, +1 from high ground")
	dragoon.pos = Vector2i(4, 5)
	foe.pos = Vector2i(5, 5)
	t.assert_false(
		state.get_combat_forecast("a", "e").attacker_triggered_skills.has("skyfall"),
		"A mountain alone is not enough when the foe stands as high"
	)
	dragoon.job_xp["dragoon"] = 100
	foe.pos = Vector2i(4, 4)
	t.assert_true(state.get_combat_forecast("e", "a").defender_triggered_skills.has("storm_perch"))
	dragoon.pos = Vector2i(3, 4)
	t.assert_false(state.get_combat_forecast("e", "a").defender_triggered_skills.has("storm_perch"))


func _test_dragoon_movement(t: TestContext) -> void:
	var river: Array[Dictionary] = []
	for y: int in range(7):
		river.append({ "x": 3, "y": y, "terrain": "water" })
	var state: BattleState = _new_battle([
		["a", "dragoon", "player", 2, 3], ["b", "vanguard", "player", 2, 5], ["e", "archer", "enemy", 8, 3],
	], river)
	t.assert_true(state.get_reachable_tiles("a").has(Vector2i(4, 3)), "The dragoon leaps the river")
	t.assert_false(state.get_reachable_tiles("b").has(Vector2i(4, 5)), "Infantry does not")
	t.assert_false(state.get_unit("a").get_tags(state.registry).has("flier"), "Wind magic gets no bonus against him")


func _test_war_monk(t: TestContext) -> void:
	var state: BattleState = _new_battle([
		["a", "war_monk", "player", 4, 3], ["e", "knight", "enemy", 5, 3], ["e2", "archer", "enemy", 4, 4],
		["near", "archer", "player", 3, 3], ["full", "archer", "player", 4, 2], ["far", "archer", "player", 3, 2],
	])
	var monk: UnitInstance = _arm(state, "a", "iron_axe")
	_arm(state, "e", "iron_lance", SURE_MISS)
	for uid: String in ["near", "far", "e2"]:
		state.get_unit(uid).hp = 10
	monk.hp = 10
	var events: Array[Dictionary] = _attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("near").hp, 14, "The ally beside him is healed")
	t.assert_eq(state.get_unit("far").hp, 10, "An ally two tiles away is not")
	t.assert_eq(state.get_unit("e2").hp, 10, "Nor is a foe beside him")
	t.assert_eq(monk.hp, 10, "Nor is he himself")
	var heals: Array[Dictionary] = _find(events, "skill_triggered", "shared_blessing")
	t.assert_eq(heals.size(), 1, "Allies at full HP cause no event")
	if heals.size() == 1:
		t.assert_eq(String(heals[0]["unit_id"]), "near")
		t.assert_eq(String(heals[0]["source_id"]), "a")
	t.assert_gt(_index_of(events, "skill_triggered"), _index_of(events, "combat_ended"), "Shown after the duel")

	state.get_unit("near").hp = 10
	monk.has_acted = false
	_arm(state, "a", "iron_axe", SURE_MISS)
	_attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("near").hp, 10, "A miss heals nobody")


func _test_war_monk_shelter(t: TestContext) -> void:
	var state: BattleState = _new_battle([
		["a", "war_monk", "player", 4, 3], ["b", "archer", "player", 1, 1], ["e", "vanguard", "enemy", 5, 3],
	])
	_arm(state, "a", "iron_axe").job_xp["war_monk"] = 100
	_arm(state, "e", "iron_sword")
	var alone: int = state.get_combat_forecast("e", "a").attacker_damage
	state.get_unit("b").pos = Vector2i(3, 3)
	t.assert_eq(state.get_combat_forecast("e", "a").attacker_damage, alone - 2)


func _test_bard_song(t: TestContext) -> void:
	var state: BattleState = _new_battle([
		["a", "bard", "player", 4, 3], ["near", "archer", "player", 3, 3], ["far", "archer", "player", 2, 3],
		["e", "archer", "enemy", 4, 4], ["e2", "archer", "enemy", 8, 6],
	])
	var base_str: int = state.registry.get_class_def("archer").get_base_stat("str")
	state.execute(BattleCommand.end_phase())
	var result: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_unit("near").get_stat("str", state.registry), base_str + 2, "The song strengthens a neighbour")
	t.assert_false(state.get_unit("far").has_status("power_up"), "Not an ally further off")
	t.assert_false(state.get_unit("e").has_status("power_up"), "Not a foe beside him")
	t.assert_false(state.get_unit("a").has_status("power_up"), "Not the bard himself")
	t.assert_eq(_find(result["events"], "status_applied", "marching_song").size(), 1)
	t.assert_true(state.can_unit_act("a"), "Singing does not cost his action")

	state.get_unit("a").pos = Vector2i(6, 0)
	state.execute(BattleCommand.end_phase())
	t.assert_true(state.get_unit("near").has_status("power_up"), "It lasts through the enemy phase")
	state.execute(BattleCommand.end_phase())
	t.assert_false(state.get_unit("near").has_status("power_up"), "And ends once he has walked away")


func _test_bard_verse(t: TestContext) -> void:
	var state: BattleState = _new_battle([
		["a", "bard", "player", 4, 3], ["near", "archer", "player", 3, 3], ["e", "archer", "enemy", 8, 6],
	])
	state.execute(BattleCommand.end_phase())
	t.assert_false(state.get_unit("near").has_status("guard_up"), "Closing Verse has to be learned")
	state.execute(BattleCommand.end_phase())
	state.get_unit("a").job_xp["bard"] = 100
	state.execute(BattleCommand.end_phase())
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_true(state.get_unit("near").has_status("guard_up"), "The neighbour is guarded in the enemy phase")
	state.get_unit("a").pos = Vector2i(6, 0)
	state.execute(BattleCommand.end_phase())
	t.assert_false(state.get_unit("near").has_status("guard_up"), "And no longer in the next own phase")


func _splash_battle() -> BattleState:
	var state: BattleState = _new_battle([
		["a", "alchemist", "player", 3, 3], ["b", "archer", "player", 5, 2],
		["e", "knight", "enemy", 5, 3], ["near", "knight", "enemy", 6, 3], ["far", "knight", "enemy", 7, 3],
	])
	_arm(state, "a", "fire_tome")
	return state


func _test_alchemist_splash(t: TestContext) -> void:
	var state: BattleState = _splash_battle()
	var full: int = state.get_unit("near").hp
	var ally_hp: int = state.get_unit("b").hp
	var damage: int = state.get_combat_forecast("a", "e").attacker_damage
	var events: Array[Dictionary] = _attack(t, state, "a", "e")
	var hits: int = _find(events, "combat_strike").size()
	t.assert_eq(state.get_unit("e").hp, full - damage * hits, "The target takes the weapon damage only")
	t.assert_eq(state.get_unit("near").hp, full - 4 * hits, "The foe beside it is splashed once per hit")
	t.assert_eq(state.get_unit("far").hp, full, "A foe two tiles from the target is not")
	t.assert_eq(state.get_unit("b").hp, ally_hp, "Nor is an ally beside the target")
	t.assert_false(state.get_unit("near").has_status("slow"), "Tar Smoke has to be learned")
	t.assert_gt(_index_of(events, "skill_triggered"), _index_of(events, "combat_ended"), "Shown after the duel")

	state = _splash_battle()
	state.get_unit("a").job_xp["alchemist"] = 100
	_attack(t, state, "a", "e")
	t.assert_true(state.get_unit("near").has_status("slow"), "Mastered, the splash also slows")
	t.assert_false(state.get_unit("e").has_status("slow"), "The target itself is not slowed")


func _test_alchemist_limits(t: TestContext) -> void:
	var state: BattleState = _splash_battle()
	state.get_unit("near").hp = 2
	_attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("near").hp, 1, "The splash leaves 1 HP")
	t.assert_true(state.get_unit("near").alive)

	state = _splash_battle()
	var full: int = state.get_unit("near").hp
	_arm(state, "a", "fire_tome", SURE_MISS)
	_attack(t, state, "a", "e")
	t.assert_eq(state.get_unit("near").hp, full, "A miss splashes nobody")

	state = _splash_battle()
	_arm(state, "e", "javelin", SURE_MISS)
	state.execute(BattleCommand.end_phase())
	_attack(t, state, "e", "a")
	t.assert_eq(state.get_unit("near").hp, full, "Nor does a counter")


func _test_beast_tamer_bite(t: TestContext) -> void:
	var state: BattleState = _new_battle([["a", "beast_tamer", "player", 4, 3], ["e", "knight", "enemy", 5, 3]])
	_arm(state, "a", "iron_axe")
	var foe: UnitInstance = _arm(state, "e", "iron_lance", SURE_MISS)
	foe.level_bonus_stats["def"] = 50
	var full: int = foe.hp
	t.assert_eq(state.get_combat_forecast("a", "e").attacker_damage, 0, "Setup: the armor stops the whip")
	var events: Array[Dictionary] = _attack(t, state, "a", "e")
	t.assert_eq(foe.hp, full - 3 * _find(events, "skill_triggered", "hyena_bite").size(), "The hyena bites through")
	t.assert_lt(foe.hp, full)

	state = _new_battle([["a", "vanguard", "player", 4, 3], ["e", "beast_tamer", "enemy", 5, 3]])
	_arm(state, "a", "iron_sword", SURE_MISS)
	_arm(state, "e", "iron_axe")
	t.assert_empty(_find(_attack(t, state, "a", "e"), "skill_triggered"), "No bite when he only strikes back")
	state = _new_battle([["a", "beast_tamer", "player", 4, 3], ["e", "knight", "enemy", 5, 3]])
	_arm(state, "a", "iron_axe", SURE_MISS)
	t.assert_empty(_find(_attack(t, state, "a", "e"), "skill_triggered"), "No bite without a hit")


func _test_beast_tamer_pack(t: TestContext) -> void:
	var state: BattleState = _new_battle([
		["a", "beast_tamer", "player", 4, 3], ["b1", "archer", "player", 3, 3], ["b2", "archer", "player", 0, 0],
		["e", "vanguard", "enemy", 5, 3],
	])
	_arm(state, "a", "iron_axe").job_xp["beast_tamer"] = 100
	_arm(state, "e", "iron_sword")
	var one: CombatForecast = state.get_combat_forecast("a", "e")
	t.assert_false(one.attacker_triggered_skills.has("circling_pack"), "One ally is no pack")
	state.get_unit("b2").pos = Vector2i(4, 2)
	var two: CombatForecast = state.get_combat_forecast("a", "e")
	t.assert_eq(two.attacker_damage, one.attacker_damage + 3)


func _test_siege_engineer_wall(t: TestContext) -> void:
	var wall: Array[Dictionary] = [{ "x": 5, "y": 3, "terrain": "cracked_wall" }]
	var state: BattleState = _new_battle([["a", "siege_engineer", "player", 1, 3], ["e", "archer", "enemy", 8, 6]], wall)
	_arm(state, "a", "siege_crossbow")
	var result: Dictionary = state.execute(BattleCommand.attack_terrain("a", Vector2i(5, 3)))
	t.assert_true(bool(result["ok"]), String(result["error"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(5, 3)), "rubble", "One bolt from four tiles away breaks the wall")
	state.get_unit("a").has_acted = false
	t.assert_false(
		bool(state.validate_command(BattleCommand.attack_terrain("a", Vector2i(2, 3)))["ok"]),
		"He cannot aim at what is right in front of him"
	)

	state = _new_battle([["a", "archer", "player", 3, 3], ["e", "archer", "enemy", 8, 6]], wall)
	_arm(state, "a", "iron_bow")
	state.execute(BattleCommand.attack_terrain("a", Vector2i(5, 3)))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(5, 3)), "cracked_wall", "An archer's arrow does not")
	_arm(state, "a", "siege_crossbow")
	t.assert_gte(float(state.get_unit("a").get_weight_speed_penalty(state.registry)), 8.0, "The crossbow is too heavy for an archer")
	state.get_unit("a").active_class_id = "siege_engineer"
	t.assert_eq(state.get_unit("a").get_weight_speed_penalty(state.registry), 0, "But not for the engineer")


func _test_siege_engineer_ai(t: TestContext) -> void:
	var wall: Array[Dictionary] = []
	for y: int in range(7):
		wall.append({ "x": 4, "y": y, "terrain": "cracked_wall" })
	var state: BattleState = _new_battle([["p", "vanguard", "player", 0, 3], ["e", "@dolgrim", "enemy", 8, 3]], wall)
	state.execute(BattleCommand.end_phase())
	var broke_wall: bool = false
	for command: BattleCommand in AiController.decide_unit_actions(state, "e"):
		t.assert_true(bool(state.execute(command)["ok"]), "The plan should be legal")
		broke_wall = broke_wall or command.type == "attack_terrain"
	t.assert_true(broke_wall, "With the foe behind a wall, the engineer opens it")
	var rubble: int = 0
	for y: int in range(7):
		rubble += int(state.grid.get_terrain_id(Vector2i(4, y)) == "rubble")
	t.assert_eq(rubble, 1)


func _test_siege_engineer_skills(t: TestContext) -> void:
	var tiles: Array[Dictionary] = [{ "x": 1, "y": 3, "terrain": "rubble", "elevation": 0.0 }]
	var state: BattleState = _new_battle([
		["a", "siege_engineer", "player", 1, 3], ["k", "knight", "enemy", 5, 3], ["v", "vanguard", "enemy", 4, 4],
	], tiles)
	_arm(state, "a", "siege_crossbow")
	t.assert_true(state.get_combat_forecast("a", "k").attacker_triggered_skills.has("crank_shot"))
	t.assert_false(state.get_combat_forecast("a", "v").attacker_triggered_skills.has("crank_shot"))
	state.get_unit("a").job_xp["siege_engineer"] = 100
	state.get_unit("v").pos = Vector2i(2, 3)
	_arm(state, "v", "iron_sword")
	t.assert_true(state.get_combat_forecast("v", "a").defender_triggered_skills.has("dug_in"))
	state.get_unit("a").pos = Vector2i(2, 2)
	t.assert_false(state.get_combat_forecast("v", "a").defender_triggered_skills.has("dug_in"))


func _test_class_change(t: TestContext) -> void:
	for class_id: String in CAST:
		var state: BattleState = _new_battle([["a", "@rowan", "player", 4, 3], ["e", "archer", "enemy", 8, 6]])
		t.assert_true(state.get_allowed_class_ids("a").has(class_id), "Players can choose %s" % class_id)
		var rowan: UnitInstance = state.get_unit("a")
		var items_before: int = rowan.bag.size() + 1
		var result: Dictionary = state.execute(BattleCommand.change_class("a", class_id))
		t.assert_true(bool(result["ok"]), "Rowan becomes %s: %s" % [class_id, String(result["error"])])
		t.assert_eq(rowan.active_class_id, class_id)
		var cls: ClassDef = state.registry.get_class_def(class_id)
		t.assert_true(rowan.get_active_skill_ids(state.registry).has(String(cls.class_skills[0]["skill_id"])))
		var weapon: ItemInstance = rowan.get_equipped_weapon()
		t.assert_eq(rowan.bag.size() + int(weapon != null), items_before, "No item is lost as %s" % class_id)
		if weapon != null:
			t.assert_true(cls.can_use_weapon(state.registry.get_item_def(weapon.item_id).weapon_category))
		t.assert_true(bool(state.execute(BattleCommand.change_class("a", "vanguard"))["ok"]), "And back from %s" % class_id)
		t.assert_not_null(rowan.get_equipped_weapon(), "Rowan holds a sword again after %s" % class_id)
		t.assert_false(
			rowan.get_active_skill_ids(state.registry).has(String(cls.class_skills[0]["skill_id"])),
			"An unmastered class leaves no skill behind"
		)


func _test_mastery(t: TestContext) -> void:
	for class_id: String in CAST:
		var state: BattleState = _new_battle([["a", class_id, "player", 4, 3], ["e", "archer", "enemy", 8, 6]])
		var unit: UnitInstance = state.get_unit("a")
		var cls: ClassDef = state.registry.get_class_def(class_id)
		t.assert_eq(cls.class_skills.size(), 2, "%s has a first and a mastery skill" % class_id)
		t.assert_eq(int(cls.class_skills[1]["unlock_job_xp"]), cls.mastery_xp)
		t.assert_true(bool(unit.award_job_xp(cls.mastery_xp, state.registry)["newly_mastered"]))
		t.assert_true(unit.change_class("knight", state.registry))
		for entry: Dictionary in cls.class_skills:
			t.assert_true(unit.get_active_skill_ids(state.registry).has(String(entry["skill_id"])))


func _test_ai_uses_classes(t: TestContext) -> void:
	for class_id: String in CAST:
		var state: BattleState = _new_battle([
			["p", "archer", "player", 2, 3], ["p2", "knight", "player", 2, 4],
			["e", "@" + String(CAST[class_id][0]), "enemy", 6, 3], ["e2", "vanguard", "enemy", 8, 6],
		])
		state.execute(BattleCommand.end_phase())
		var attacked: bool = false
		for command: BattleCommand in AiController.decide_unit_actions(state, "e"):
			var result: Dictionary = state.execute(command)
			t.assert_true(bool(result["ok"]), "%s: %s" % [class_id, String(result["error"])])
			attacked = attacked or command.type == "attack"
		t.assert_true(attacked, "The AI attacks with %s when it can reach a foe" % class_id)


func _test_cast_on_maps(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	t.assert_empty(reg.load_all())
	for class_id: String in CAST:
		var entry: Array = CAST[class_id]
		var character: CharacterDef = reg.get_character_def(String(entry[0]))
		t.assert_not_null(character, "%s exists" % String(entry[0]))
		if character == null:
			continue
		t.assert_eq(character.name, String(entry[1]))
		t.assert_eq(character.faction, String(entry[2]))
		t.assert_eq(character.starting_class_id, class_id)
		t.assert_eq(character.portrait_id, "portrait_" + character.id)
		t.assert_eq(character.sprite_id, "unit_" + character.id)
		var state: BattleState = BattleState.new()
		state.setup(reg, String(entry[3]), 7)
		var found: int = 0
		for unit: UnitInstance in state.get_all_units(true):
			if unit.character_id == character.id:
				found += 1
				t.assert_eq(unit.faction, character.faction)
				t.assert_eq(unit.get_weight_speed_penalty(reg), 0, "%s is not slowed by the starting gear" % character.id)
				t.assert_true(state.can_unit_act(unit.unit_id) or unit.faction == "enemy")
		t.assert_eq(found, 1, "%s stands on %s once, from the start" % [character.id, String(entry[3])])
		var speaks: bool = false
		for beat: Dictionary in reg.get_map_def(String(entry[3])).intro_cutscene:
			if String(beat.get("portrait_id", "")) == character.portrait_id:
				speaks = String(beat.get("speaker", "")) == character.name and String(beat.get("text", "")) != ""
		t.assert_true(speaks, "%s has a line in the opening scene" % character.name)


func _test_scope_validation(t: TestContext) -> void:
	var bad: Array[Dictionary] = [
		{ "trigger": "on_hit", "effect": { "stat": "heal_hp", "op": "add", "value": 1, "scope": "everyone" } },
		{ "trigger": "on_attack", "effect": { "stat": "heal_hp", "op": "add", "value": 1, "scope": "adjacent_allies" } },
		{ "trigger": "on_turn_start", "effect": { "stat": "damage_out", "op": "add", "value": 1, "scope": "target_adjacent_enemies" } },
		{ "trigger": "on_hit", "effect": { "stat": "atk", "op": "add", "value": 1, "scope": "adjacent_allies" } },
		{ "trigger": "on_hit", "effect": { "stat": "status", "op": "add", "value": 1, "scope": "adjacent_allies" } },
		{ "trigger": "on_attack", "effect": { "stat": "step_back", "op": "add", "value": 1 } },
	]
	var reg: DataRegistry = DataRegistry.new()
	for entry: Dictionary in bad:
		var skill: SkillDef = SkillDef.from_dict({
			"id": "bad", "name": "Bad", "trigger": entry["trigger"], "conditions": [], "effects": [entry["effect"]],
		})
		var errors: Array[String] = []
		reg._validate_skill_effect_scope(skill, 0, skill.effects[0], errors)
		t.assert_eq(errors.size(), 1, "Should be reported once: %s -> %s" % [str(entry), str(errors)])
