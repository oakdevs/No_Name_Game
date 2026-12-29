class_name CombatForecast
extends RefCounted
## Pure RefCounted combat preview model produced by CombatResolver.forecast()
## without consuming RNG or mutating simulation state.

var attacker_id: String = ""
var defender_id: String = ""
var attacker_weapon_id: String = ""
var defender_weapon_id: String = ""
var distance: int = 0
var attacker_can_attack: bool = false
var defender_can_counter: bool = false
var attacker_damage: int = 0
var attacker_hit: int = 0
var attacker_crit: int = 0
var attacker_strikes: int = 0
var defender_damage: int = 0
var defender_hit: int = 0
var defender_crit: int = 0
var defender_strikes: int = 0
var attacker_triangle: int = 0
var defender_triangle: int = 0
var attacker_effective: bool = false
var defender_effective: bool = false
var attacker_triggered_skills: Array[String] = []
var defender_triggered_skills: Array[String] = []
var attacker_hp_before: int = 0
var defender_hp_before: int = 0
var attacker_as: int = 0
var defender_as: int = 0
var attacker_elevation_diff: float = 0.0
var defender_elevation_diff: float = 0.0
var attacker_support_hit: int = 0
var attacker_support_avoid: int = 0
var attacker_support_crit: int = 0
var attacker_support_rank: String = ""
var defender_support_hit: int = 0
var defender_support_avoid: int = 0
var defender_support_crit: int = 0
var defender_support_rank: String = ""


## HP of both sides (x = attacker, y = defender) if every hit lands, in the order CombatResolver
## strikes. Whoever falls does not strike again.
func projected_hp() -> Vector2i:
	var atk_hp: int = attacker_hp_before
	var def_hp: int = defender_hp_before
	if not attacker_can_attack:
		return Vector2i(atk_hp, def_hp)
	for round_index: int in range(maxi(attacker_strikes, defender_strikes)):
		if round_index < attacker_strikes and atk_hp > 0:
			def_hp = maxi(0, def_hp - attacker_damage)
		if defender_can_counter and round_index < defender_strikes and def_hp > 0:
			atk_hp = maxi(0, atk_hp - defender_damage)
	return Vector2i(atk_hp, def_hp)


func to_dict() -> Dictionary:
	var atk_skills: Array[String] = []
	for sid: String in attacker_triggered_skills:
		atk_skills.append(sid)

	var def_skills: Array[String] = []
	for sid: String in defender_triggered_skills:
		def_skills.append(sid)

	return {
		"attacker_id": attacker_id,
		"defender_id": defender_id,
		"attacker_weapon_id": attacker_weapon_id,
		"defender_weapon_id": defender_weapon_id,
		"distance": distance,
		"attacker_can_attack": attacker_can_attack,
		"defender_can_counter": defender_can_counter,
		"attacker_damage": attacker_damage,
		"attacker_hit": attacker_hit,
		"attacker_crit": attacker_crit,
		"attacker_strikes": attacker_strikes,
		"defender_damage": defender_damage,
		"defender_hit": defender_hit,
		"defender_crit": defender_crit,
		"defender_strikes": defender_strikes,
		"attacker_triangle": attacker_triangle,
		"defender_triangle": defender_triangle,
		"attacker_effective": attacker_effective,
		"defender_effective": defender_effective,
		"attacker_triggered_skills": atk_skills,
		"defender_triggered_skills": def_skills,
		"attacker_hp_before": attacker_hp_before,
		"defender_hp_before": defender_hp_before,
		"attacker_as": attacker_as,
		"defender_as": defender_as,
		"attacker_elevation_diff": attacker_elevation_diff,
		"defender_elevation_diff": defender_elevation_diff,
		"attacker_support_hit": attacker_support_hit,
		"attacker_support_avoid": attacker_support_avoid,
		"attacker_support_crit": attacker_support_crit,
		"attacker_support_rank": attacker_support_rank,
		"defender_support_hit": defender_support_hit,
		"defender_support_avoid": defender_support_avoid,
		"defender_support_crit": defender_support_crit,
		"defender_support_rank": defender_support_rank,
	}
