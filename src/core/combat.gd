class_name CombatResolver
extends RefCounted
## Pure RefCounted Fire Emblem-style combat forecast and deterministic resolution engine.
## Headless simulation only; consumes BattleRng only inside resolve().

const COMBAT_JOB_XP: int = 15
const KILL_BONUS_JOB_XP: int = 35
const COMBAT_UNIT_XP: int = 20
const KILL_BONUS_UNIT_XP: int = 35
const TERRAIN_ATTACK_UNIT_XP: int = 10
const TERRAIN_ATTACK_JOB_XP: int = 8


static func forecast(
	attacker: UnitInstance,
	defender: UnitInstance,
	grid: TacticalGrid,
	registry: DataRegistry,
	all_units: Array[UnitInstance] = [],
	attacker_pos_override: Vector2i = Vector2i(-1, -1),
	support_bonds: Dictionary = {}
) -> CombatForecast:
	var fc: CombatForecast = CombatForecast.new()
	if attacker == null or defender == null or registry == null:
		return fc

	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		ruleset = RulesetDef.new()

	var atk_pos: Vector2i = attacker_pos_override if attacker_pos_override != Vector2i(-1, -1) else attacker.pos
	var def_pos: Vector2i = defender.pos
	var pos_overrides: Dictionary = { attacker.unit_id: atk_pos }

	var atk_sup: Dictionary = compute_support_bonus(attacker, atk_pos, all_units, support_bonds, pos_overrides)
	var def_sup: Dictionary = compute_support_bonus(defender, def_pos, all_units, support_bonds, pos_overrides)
	fc.attacker_support_hit = int(atk_sup.get("hit", 0))
	fc.attacker_support_avoid = int(atk_sup.get("avoid", 0))
	fc.attacker_support_crit = int(atk_sup.get("crit", 0))
	fc.attacker_support_rank = String(atk_sup.get("best_rank", ""))
	fc.defender_support_hit = int(def_sup.get("hit", 0))
	fc.defender_support_avoid = int(def_sup.get("avoid", 0))
	fc.defender_support_crit = int(def_sup.get("crit", 0))
	fc.defender_support_rank = String(def_sup.get("best_rank", ""))

	fc.attacker_id = attacker.unit_id
	fc.defender_id = defender.unit_id
	fc.distance = TacticalGrid.manhattan(atk_pos, def_pos)
	fc.attacker_hp_before = attacker.hp
	fc.defender_hp_before = defender.hp

	var elev_threshold: float = _read_elevation_setting(ruleset, "elevation_threshold", 0.5)
	var elev_hit_bonus: int = roundi(_read_elevation_setting(ruleset, "elevation_hit_bonus", 10.0))
	var elev_dmg_bonus: int = roundi(_read_elevation_setting(ruleset, "elevation_dmg_bonus", 1.0))
	var atk_elev: float = grid.get_elevation(atk_pos) if grid != null else 0.0
	var def_elev: float = grid.get_elevation(def_pos) if grid != null else 0.0
	var elev_diff: float = atk_elev - def_elev
	fc.attacker_elevation_diff = elev_diff
	fc.defender_elevation_diff = -elev_diff

	var atk_w_def: ItemDef = _get_usable_weapon_def(attacker, registry)
	var def_w_def: ItemDef = _get_usable_weapon_def(defender, registry)
	fc.attacker_weapon_id = atk_w_def.id if atk_w_def != null else ""
	fc.defender_weapon_id = def_w_def.id if def_w_def != null else ""

	fc.attacker_can_attack = (
		attacker.alive
		and defender.alive
		and atk_w_def != null
		and fc.distance >= atk_w_def.min_range
		and fc.distance <= atk_w_def.max_range
	)
	fc.defender_can_counter = (
		fc.attacker_can_attack
		and defender.alive
		and def_w_def != null
		and fc.distance >= def_w_def.min_range
		and fc.distance <= def_w_def.max_range
	)

	var atk_cat: String = atk_w_def.weapon_category if atk_w_def != null else ""
	var def_cat: String = def_w_def.weapon_category if def_w_def != null else ""
	var atk_tri: Dictionary = ruleset.get_triangle_bonus(atk_cat, def_cat)
	var def_tri: Dictionary = ruleset.get_triangle_bonus(def_cat, atk_cat)
	fc.attacker_triangle = int(atk_tri.get("advantage", 0))
	fc.defender_triangle = int(def_tri.get("advantage", 0))

	var atk_tags: PackedStringArray = attacker.get_tags(registry)
	var def_tags: PackedStringArray = defender.get_tags(registry)
	fc.attacker_effective = _is_effective(atk_w_def, def_tags)
	fc.defender_effective = _is_effective(def_w_def, atk_tags)

	if not fc.attacker_can_attack:
		return fc

	var atk_terrain: TerrainDef = grid.get_terrain(atk_pos) if grid != null else null
	var def_terrain: TerrainDef = grid.get_terrain(def_pos) if grid != null else null
	var atk_terrain_id: String = grid.get_terrain_id(atk_pos) if grid != null else ""
	var def_terrain_id: String = grid.get_terrain_id(def_pos) if grid != null else ""

	var atk_adj_allies: int = _count_adjacent_allies(attacker, atk_pos, all_units, pos_overrides)
	var def_adj_allies: int = _count_adjacent_allies(defender, def_pos, all_units, pos_overrides)

	var atk_ctx: Dictionary = {
		"is_attacker": true,
		"is_defender": false,
		"terrain_id": atk_terrain_id,
		"weapon_category": atk_cat,
		"target": defender,
		"target_tags": def_tags,
		"adjacent_allies": atk_adj_allies,
		"distance": fc.distance,
		"elevation_diff": elev_diff,
	}
	var def_ctx: Dictionary = {
		"is_attacker": false,
		"is_defender": true,
		"terrain_id": def_terrain_id,
		"weapon_category": def_cat,
		"target": attacker,
		"target_tags": atk_tags,
		"adjacent_allies": def_adj_allies,
		"distance": fc.distance,
		"elevation_diff": -elev_diff,
	}

	var atk_triggers: Array[String] = ["on_forecast", "on_attack"]
	var def_triggers: Array[String] = ["on_forecast", "on_defend"]
	var atk_mod_res: Dictionary = ModifierEngine.evaluate_triggers(atk_triggers, attacker, atk_ctx, registry)
	var def_mod_res: Dictionary = ModifierEngine.evaluate_triggers(def_triggers, defender, def_ctx, registry)

	var atk_mods: Dictionary = atk_mod_res["mods"] as Dictionary
	var def_mods: Dictionary = def_mod_res["mods"] as Dictionary
	fc.attacker_triggered_skills = _copy_string_array(atk_mod_res.get("triggered_skills", []))
	fc.defender_triggered_skills = _copy_string_array(def_mod_res.get("triggered_skills", []))

	var atk_stats: Dictionary = attacker.get_effective_stats(registry)
	var def_stats: Dictionary = defender.get_effective_stats(registry)

	var atk_as: float = _compute_attack_speed(attacker, atk_stats, atk_w_def, atk_mods, registry)
	var def_as: float = _compute_attack_speed(defender, def_stats, def_w_def, def_mods, registry)
	fc.attacker_as = roundi(atk_as)
	fc.defender_as = roundi(def_as)

	var atk_numbers: Dictionary = _compute_strike_numbers(
		atk_stats,
		def_stats,
		atk_w_def,
		atk_as,
		def_as,
		def_terrain,
		atk_tri,
		fc.attacker_effective,
		atk_mods,
		def_mods,
		ruleset,
		elev_diff,
		elev_threshold,
		elev_hit_bonus,
		elev_dmg_bonus,
		fc.attacker_support_hit,
		fc.attacker_support_crit,
		fc.defender_support_avoid
	)
	fc.attacker_damage = int(atk_numbers["damage"])
	fc.attacker_hit = int(atk_numbers["hit"])
	fc.attacker_crit = int(atk_numbers["crit"])
	if (atk_as - def_as) >= float(ruleset.doubling_speed_threshold):
		fc.attacker_strikes = _cap_strikes_to_weapon_uses(attacker, 2, fc.distance, ruleset, registry)
	else:
		fc.attacker_strikes = 1

	if fc.defender_can_counter:
		var def_numbers: Dictionary = _compute_strike_numbers(
			def_stats,
			atk_stats,
			def_w_def,
			def_as,
			atk_as,
			atk_terrain,
			def_tri,
			fc.defender_effective,
			def_mods,
			atk_mods,
			ruleset,
			-elev_diff,
			elev_threshold,
			elev_hit_bonus,
			elev_dmg_bonus,
			fc.defender_support_hit,
			fc.defender_support_crit,
			fc.attacker_support_avoid
		)
		fc.defender_damage = int(def_numbers["damage"])
		fc.defender_hit = int(def_numbers["hit"])
		fc.defender_crit = int(def_numbers["crit"])
		if (def_as - atk_as) >= float(ruleset.doubling_speed_threshold):
			fc.defender_strikes = _cap_strikes_to_weapon_uses(defender, 2, fc.distance, ruleset, registry)
		else:
			fc.defender_strikes = 1

	return fc


static func resolve(
	attacker: UnitInstance,
	defender: UnitInstance,
	grid: TacticalGrid,
	registry: DataRegistry,
	rng: BattleRng,
	all_units: Array[UnitInstance] = [],
	support_bonds: Dictionary = {}
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if attacker == null or defender == null or registry == null:
		return events

	var active_rng: BattleRng = rng if rng != null else BattleRng.new()
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		ruleset = RulesetDef.new()

	var initial_fc: CombatForecast = forecast(attacker, defender, grid, registry, all_units, Vector2i(-1, -1), support_bonds)
	if not initial_fc.attacker_can_attack:
		return events

	events.append({
		"type": "combat_started",
		"attacker_id": attacker.unit_id,
		"defender_id": defender.unit_id,
		"attacker_weapon_id": initial_fc.attacker_weapon_id,
		"defender_weapon_id": initial_fc.defender_weapon_id,
		"distance": initial_fc.distance,
		"attacker_hp_before": attacker.hp,
		"defender_hp_before": defender.hp,
		"attacker_damage": initial_fc.attacker_damage,
		"attacker_hit": initial_fc.attacker_hit,
		"attacker_crit": initial_fc.attacker_crit,
		"defender_can_counter": initial_fc.defender_can_counter,
		"defender_damage": initial_fc.defender_damage,
		"defender_hit": initial_fc.defender_hit,
		"defender_crit": initial_fc.defender_crit,
		"attacker_triangle": initial_fc.attacker_triangle,
		"defender_triangle": initial_fc.defender_triangle,
		"attacker_effective": initial_fc.attacker_effective,
		"defender_effective": initial_fc.defender_effective,
		"attacker_triggered_skills": _copy_string_array(initial_fc.attacker_triggered_skills),
		"defender_triggered_skills": _copy_string_array(initial_fc.defender_triggered_skills),
		"attacker_elevation_diff": initial_fc.attacker_elevation_diff,
		"defender_elevation_diff": initial_fc.defender_elevation_diff,
	})

	# Strike schedule: Attacker 1 -> Defender counter 1 -> Attacker follow-up -> Defender follow-up
	var strike_plan: Array[Dictionary] = []
	if initial_fc.attacker_strikes >= 1:
		strike_plan.append({ "is_attacker": true })
	if initial_fc.defender_can_counter and initial_fc.defender_strikes >= 1:
		strike_plan.append({ "is_attacker": false })
	if initial_fc.attacker_strikes >= 2:
		strike_plan.append({ "is_attacker": true })
	if initial_fc.defender_can_counter and initial_fc.defender_strikes >= 2:
		strike_plan.append({ "is_attacker": false })

	var strike_index: int = 0
	var atk_bonus_job_xp: int = 0
	var def_bonus_job_xp: int = 0
	# What a strike does to bystanders is reported after combat_ended: the duel shows only two units.
	var bystander_events: Array[Dictionary] = []
	for step: Dictionary in strike_plan:
		if not attacker.alive or not defender.alive:
			break

		var is_atk_strike: bool = bool(step["is_attacker"])
		var striker: UnitInstance = attacker if is_atk_strike else defender
		var target: UnitInstance = defender if is_atk_strike else attacker

		var w_inst: ItemInstance = striker.get_equipped_weapon()
		var w_def: ItemDef = _get_usable_weapon_def(striker, registry)
		if w_inst == null or w_def == null:
			continue
		if initial_fc.distance < w_def.min_range or initial_fc.distance > w_def.max_range:
			continue

		var expected_weapon_id: String = initial_fc.attacker_weapon_id if is_atk_strike else initial_fc.defender_weapon_id
		var strike_damage: int = initial_fc.attacker_damage if is_atk_strike else initial_fc.defender_damage
		var strike_hit: int = initial_fc.attacker_hit if is_atk_strike else initial_fc.defender_hit
		var strike_crit: int = initial_fc.attacker_crit if is_atk_strike else initial_fc.defender_crit

		# If a weapon broke earlier in this combat and auto-equipped a replacement,
		# recompute numbers for the newly equipped weapon.
		if w_def.id != expected_weapon_id:
			var updated_fc: CombatForecast = forecast(attacker, defender, grid, registry, all_units, Vector2i(-1, -1), support_bonds)
			if is_atk_strike:
				if not updated_fc.attacker_can_attack:
					continue
				strike_damage = updated_fc.attacker_damage
				strike_hit = updated_fc.attacker_hit
				strike_crit = updated_fc.attacker_crit
			else:
				if not updated_fc.defender_can_counter:
					continue
				strike_damage = updated_fc.defender_damage
				strike_hit = updated_fc.defender_hit
				strike_crit = updated_fc.defender_crit

		var hit_roll: int = active_rng.roll_100()
		var did_hit: bool = hit_roll < strike_hit
		var crit_roll: int = -1
		var did_crit: bool = false
		var damage_dealt: int = 0
		var target_hp_before: int = target.hp

		if did_hit:
			crit_roll = active_rng.roll_100()
			did_crit = crit_roll < strike_crit
			if did_crit:
				damage_dealt = maxi(0, roundi(float(strike_damage) * ruleset.crit_multiplier))
			else:
				damage_dealt = maxi(0, strike_damage)
			target.hp = maxi(0, target.hp - damage_dealt)

		events.append({
			"type": "combat_strike",
			"attacker_id": striker.unit_id,
			"defender_id": target.unit_id,
			"is_counter": not is_atk_strike,
			"strike_index": strike_index,
			"weapon_id": w_def.id,
			"hit_roll": hit_roll,
			"hit_chance": strike_hit,
			"hit": did_hit,
			"crit_roll": crit_roll,
			"crit_chance": strike_crit,
			"crit": did_crit,
			"base_damage": strike_damage,
			"damage": damage_dealt,
			"target_hp_before": target_hp_before,
			"target_hp_after": target.hp,
		})
		strike_index += 1

		var strike_ctx: Dictionary = {}
		if did_hit:
			strike_ctx = _build_strike_context(
				striker,
				target,
				is_atk_strike,
				w_def,
				grid,
				registry,
				all_units,
				initial_fc.distance
			)
			_apply_on_hit_triggers(striker, target, strike_ctx, registry, events, all_units, bystander_events)

		# Check defeat & evaluate on_kill BEFORE consuming weapon durability so
		# weapon-granted on_kill skills fire accurately on the weapon's final use.
		var target_defeated: bool = false
		if target.hp <= 0:
			target.hp = 0
			target.alive = false
			target_defeated = true
			events.append({
				"type": "unit_defeated",
				"unit_id": target.unit_id,
				"killer_id": striker.unit_id,
				"defeat_mode": ruleset.defeat_mode,
			})
			if striker.alive:
				if strike_ctx.is_empty():
					strike_ctx = _build_strike_context(
						striker,
						target,
						is_atk_strike,
						w_def,
						grid,
						registry,
						all_units,
						initial_fc.distance
					)
				var kill_bonus_xp: int = _apply_on_kill_triggers(striker, strike_ctx, registry, events)
				if is_atk_strike:
					atk_bonus_job_xp += kill_bonus_xp
				else:
					def_bonus_job_xp += kill_bonus_xp

		# Apply weapon-inflicted status effects when a hit lands on a surviving target.
		if did_hit and target.alive and target.hp > 0:
			var raw_inflict: Variant = w_def.get("inflicts_status")
			if raw_inflict is Dictionary and not (raw_inflict as Dictionary).is_empty():
				var inflict: Dictionary = raw_inflict as Dictionary
				var status_id: String = String(inflict.get("id", ""))
				if status_id != "":
					var status_turns: int = int(inflict.get("turns", 0))
					var status_potency: int = int(inflict.get("potency", 0))
					target.add_status(status_id, status_turns, status_potency)
					events.append({
						"type": "status_applied",
						"unit_id": target.unit_id,
						"source_id": striker.unit_id,
						"status_id": status_id,
						"turns": status_turns,
						"potency": status_potency,
					})

		# Check collateral terrain impact on hit (e.g. fire igniting forest under defender).
		if did_hit and grid != null:
			var target_tdef: TerrainDef = grid.get_terrain(target.pos)
			var trans: Dictionary = target_tdef.get_transition_for_weapon(w_def) if target_tdef != null else {}
			if bool(trans.get("instant", false)):
				var new_tid: String = String(trans.get("target_terrain", ""))
				var new_tdef: TerrainDef = registry.get_terrain(new_tid)
				if (
					new_tdef != null
					and new_tid != target_tdef.id
					and (not target.alive or new_tdef.get_move_cost(target.get_movement_type(registry)) >= 0)
				):
					if grid.set_tile_terrain(target.pos, new_tid):
						events.append({
							"type": "terrain_changed",
							"pos": target.pos,
							"from_terrain": target_tdef.id,
							"to_terrain": new_tid,
							"reason": "combat_impact",
							"actor_id": striker.unit_id,
							"weapon_id": w_def.id,
						})

		# Consume 1 weapon durability per strike executed.
		var broken_item_id: String = w_inst.item_id
		var just_broke: bool = w_inst.consume_use(1)
		if just_broke:
			var auto_equipped_id: String = ""
			var weapon_rule: Dictionary = ruleset.get_slot_rule("weapon")
			if bool(weapon_rule.get("auto_replace_on_break", false)):
				var replacement: ItemInstance = striker.auto_equip_next_weapon(registry)
				if replacement != null:
					auto_equipped_id = replacement.item_id
			events.append({
				"type": "weapon_broken",
				"unit_id": striker.unit_id,
				"item_id": broken_item_id,
				"auto_equipped_id": auto_equipped_id,
			})

		if target_defeated:
			break

	# Award Job XP and Unit XP to living combat participants.
	if attacker.alive:
		var atk_xp: int = COMBAT_JOB_XP + (KILL_BONUS_JOB_XP if not defender.alive else 0) + atk_bonus_job_xp
		_award_and_emit_job_xp(attacker, atk_xp, registry, events)
		var atk_unit_xp: int = COMBAT_UNIT_XP + (KILL_BONUS_UNIT_XP if not defender.alive else 0)
		_award_and_emit_unit_xp(attacker, atk_unit_xp, registry, active_rng, events)

	if defender.alive:
		var def_xp: int = COMBAT_JOB_XP + (KILL_BONUS_JOB_XP if not attacker.alive else 0) + def_bonus_job_xp
		_award_and_emit_job_xp(defender, def_xp, registry, events)
		var def_unit_xp: int = COMBAT_UNIT_XP + (KILL_BONUS_UNIT_XP if not attacker.alive else 0)
		_award_and_emit_unit_xp(defender, def_unit_xp, registry, active_rng, events)

	events.append({
		"type": "combat_ended",
		"attacker_id": attacker.unit_id,
		"defender_id": defender.unit_id,
		"attacker_hp_after": attacker.hp,
		"defender_hp_after": defender.hp,
		"attacker_alive": attacker.alive,
		"defender_alive": defender.alive,
	})
	events.append_array(bystander_events)

	return events


static func preview_terrain_attack(
	attacker: UnitInstance,
	target_pos: Vector2i,
	grid: TacticalGrid,
	registry: DataRegistry,
	attacker_pos_override: Vector2i = Vector2i(-1, -1)
) -> Dictionary:
	if attacker == null or not attacker.alive or grid == null or registry == null:
		return _terrain_preview_error("Invalid terrain attack context.")
	if not grid.is_in_bounds(target_pos):
		return _terrain_preview_error("Target tile %s is out of bounds." % str(target_pos))

	var weapon_def: ItemDef = _get_usable_weapon_def(attacker, registry)
	if weapon_def == null:
		return _terrain_preview_error("Unit '%s' has no usable equipped weapon." % attacker.unit_id)
	if not weapon_def.can_target_terrain:
		return _terrain_preview_error("Weapon '%s' cannot target terrain." % weapon_def.id)

	var atk_pos: Vector2i = attacker_pos_override if attacker_pos_override != Vector2i(-1, -1) else attacker.pos
	var dist: int = TacticalGrid.manhattan(atk_pos, target_pos)
	if dist < weapon_def.min_range or dist > weapon_def.max_range:
		return _terrain_preview_error("Target tile %s at distance %d is out of range [%d..%d]." % [
			str(target_pos), dist, weapon_def.min_range, weapon_def.max_range
		])

	if not grid.is_tile_targetable(target_pos, weapon_def):
		return _terrain_preview_error("Tile %s cannot be targeted with '%s'." % [str(target_pos), weapon_def.id])

	var tdef: TerrainDef = grid.get_terrain(target_pos)
	if tdef == null:
		return _terrain_preview_error("Target tile has no TerrainDef.")

	var trans: Dictionary = tdef.get_transition_for_weapon(weapon_def)
	var stats: Dictionary = attacker.get_effective_stats(registry)
	var is_magical: bool = weapon_def.damage_type == "magical"
	var off_stat: int = int(stats.get("mag" if is_magical else "str", 0))
	var base_dmg: int = maxi(1, off_stat + weapon_def.might + weapon_def.terrain_damage_bonus)
	var dmg_mult: float = float(trans.get("damage_mult", 1.0))
	var damage: int = maxi(1, roundi(float(base_dmg) * dmg_mult))

	var trans_target: String = String(trans.get("target_terrain", ""))
	var to_terrain_id: String = trans_target if trans_target != "" else tdef.destroyed_terrain
	var tile_hp_before: int = grid.get_tile_hp(target_pos)
	var tile_max_hp: int = grid.get_tile_max_hp(target_pos)
	var valid_target_terrain: bool = to_terrain_id != "" and registry.get_terrain(to_terrain_id) != null
	var instant_trigger: bool = bool(trans.get("instant", false)) and valid_target_terrain and to_terrain_id != tdef.id
	var tile_hp_after: int = 0 if instant_trigger else maxi(0, tile_hp_before - damage)
	var will_transform: bool = instant_trigger or (
		tile_max_hp > 0
		and tile_hp_before - damage <= 0
		and valid_target_terrain
	)

	return {
		"ok": true,
		"error": "",
		"weapon_id": weapon_def.id,
		"damage": damage,
		"tile_hp_before": tile_hp_before,
		"tile_hp_after": tile_hp_after,
		"tile_max_hp": tile_max_hp,
		"from_terrain_id": tdef.id,
		"to_terrain_id": to_terrain_id,
		"will_transform": will_transform,
		"instant_trigger": instant_trigger,
	}


static func resolve_terrain_attack(
	attacker: UnitInstance,
	target_pos: Vector2i,
	grid: TacticalGrid,
	registry: DataRegistry,
	rng: BattleRng
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var preview: Dictionary = preview_terrain_attack(attacker, target_pos, grid, registry)
	if not bool(preview.get("ok", false)):
		return events

	var active_rng: BattleRng = rng if rng != null else BattleRng.new()
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		ruleset = RulesetDef.new()

	var w_inst: ItemInstance = attacker.get_equipped_weapon()
	var weapon_id: String = String(preview["weapon_id"])
	var tdef: TerrainDef = grid.get_terrain(target_pos)
	var from_terrain_id: String = String(preview["from_terrain_id"])
	var to_terrain_id: String = String(preview["to_terrain_id"])
	var damage: int = int(preview["damage"])
	var hp_before: int = int(preview["tile_hp_before"])
	var hp_after: int = hp_before
	var max_hp: int = int(preview["tile_max_hp"])
	var instant_trigger: bool = bool(preview["instant_trigger"])
	var destroyed: bool = false

	if instant_trigger:
		hp_after = 0
		destroyed = true
	else:
		var dmg_res: Dictionary = grid.damage_tile(target_pos, damage)
		hp_before = int(dmg_res["hp_before"])
		hp_after = int(dmg_res["hp_after"])
		max_hp = int(dmg_res["max_hp"])
		destroyed = bool(dmg_res["destroyed"])

	var transformed: bool = false
	if (instant_trigger or destroyed) and to_terrain_id != "" and to_terrain_id != from_terrain_id:
		var new_elev: float = tdef.destroyed_elevation if (tdef != null and tdef.has_destroyed_elevation) else NAN
		transformed = grid.set_tile_terrain(target_pos, to_terrain_id, new_elev)

	events.append({
		"type": "terrain_attacked",
		"attacker_id": attacker.unit_id,
		"target_pos": target_pos,
		"weapon_id": weapon_id,
		"damage": damage,
		"hp_before": hp_before,
		"hp_after": hp_after,
		"max_hp": max_hp,
		"transformed": transformed,
		"from_terrain": from_terrain_id,
		"to_terrain": to_terrain_id if transformed else from_terrain_id,
		"instant_trigger": instant_trigger,
	})

	if transformed:
		events.append({
			"type": "terrain_changed",
			"pos": target_pos,
			"from_terrain": from_terrain_id,
			"to_terrain": to_terrain_id,
			"reason": "terrain_attack",
			"actor_id": attacker.unit_id,
			"weapon_id": weapon_id,
		})

	if w_inst != null:
		var broken_item_id: String = w_inst.item_id
		var just_broke: bool = w_inst.consume_use(1)
		if just_broke:
			var auto_equipped_id: String = ""
			var weapon_rule: Dictionary = ruleset.get_slot_rule("weapon")
			if bool(weapon_rule.get("auto_replace_on_break", false)):
				var replacement: ItemInstance = attacker.auto_equip_next_weapon(registry)
				if replacement != null:
					auto_equipped_id = replacement.item_id
			events.append({
				"type": "weapon_broken",
				"unit_id": attacker.unit_id,
				"item_id": broken_item_id,
				"auto_equipped_id": auto_equipped_id,
			})

	_award_and_emit_job_xp(attacker, TERRAIN_ATTACK_JOB_XP, registry, events)
	_award_and_emit_unit_xp(attacker, TERRAIN_ATTACK_UNIT_XP, registry, active_rng, events)
	return events


static func _terrain_preview_error(err: String) -> Dictionary:
	return {
		"ok": false,
		"error": err,
		"weapon_id": "",
		"damage": 0,
		"tile_hp_before": 0,
		"tile_hp_after": 0,
		"tile_max_hp": 0,
		"from_terrain_id": "",
		"to_terrain_id": "",
		"will_transform": false,
		"instant_trigger": false,
	}


static func _build_strike_context(
	striker: UnitInstance,
	target: UnitInstance,
	is_atk_strike: bool,
	weapon_def: ItemDef,
	grid: TacticalGrid,
	registry: DataRegistry,
	all_units: Array[UnitInstance],
	distance: int
) -> Dictionary:
	var terrain_id: String = grid.get_terrain_id(striker.pos) if grid != null else ""
	var adj_allies: int = _count_adjacent_allies(striker, striker.pos, all_units, {})
	var elevation_diff: float = 0.0
	if grid != null and target != null:
		elevation_diff = grid.get_elevation(striker.pos) - grid.get_elevation(target.pos)
	var target_tags: PackedStringArray = target.get_tags(registry) if target != null else PackedStringArray()
	return {
		"is_attacker": is_atk_strike,
		"is_defender": not is_atk_strike,
		"terrain_id": terrain_id,
		"weapon_category": weapon_def.weapon_category if weapon_def != null else "",
		"target": target,
		"target_tags": target_tags,
		"adjacent_allies": adj_allies,
		"distance": distance,
		"elevation_diff": elevation_diff,
	}


static func _apply_on_hit_triggers(
	striker: UnitInstance,
	target: UnitInstance,
	context: Dictionary,
	registry: DataRegistry,
	events: Array[Dictionary],
	all_units: Array[UnitInstance] = [],
	bystander_events: Array[Dictionary] = []
) -> void:
	if striker == null or not striker.alive or registry == null:
		return
	var triggers: Array[String] = ["on_hit"]
	var eval_res: Dictionary = ModifierEngine.evaluate_triggers(triggers, striker, context, registry)
	var triggered_skills: Array[String] = _copy_string_array(eval_res.get("triggered_skills", []))
	if triggered_skills.is_empty():
		return

	var max_hp: int = striker.get_max_hp(registry)
	for skill_id: String in triggered_skills:
		var skill_def: SkillDef = registry.get_skill_def(skill_id)
		if skill_def == null:
			continue
		for effect: Dictionary in skill_def.effects:
			var stat: String = String(effect.get("stat", ""))
			if String(effect.get("scope", "self")) != "self":
				bystander_events.append_array(
					apply_scoped_effect(effect, skill_id, "on_hit", striker, target, all_units, registry)
				)
				continue
			var op: String = String(effect.get("op", "add"))
			var val: float = float(effect.get("value", 0.0))
			if op != "add":
				continue

			match stat:
				"heal_hp":
					var raw_heal: int = roundi(val)
					if raw_heal > 0:
						var hp_before: int = striker.hp
						striker.hp = mini(max_hp, striker.hp + raw_heal)
						var applied: int = striker.hp - hp_before
						if applied > 0:
							events.append({
								"type": "skill_triggered",
								"unit_id": striker.unit_id,
								"skill_id": skill_id,
								"trigger": "on_hit",
								"effect_stat": stat,
								"amount": applied,
								"hp_after": striker.hp,
							})
				"heal_pct":
					if val > 0.0:
						var raw_heal: int = maxi(1, roundi(float(max_hp) * val))
						var hp_before: int = striker.hp
						striker.hp = mini(max_hp, striker.hp + raw_heal)
						var applied: int = striker.hp - hp_before
						if applied > 0:
							events.append({
								"type": "skill_triggered",
								"unit_id": striker.unit_id,
								"skill_id": skill_id,
								"trigger": "on_hit",
								"effect_stat": stat,
								"amount": applied,
								"hp_after": striker.hp,
							})
				"damage_out":
					var bonus_dmg: int = roundi(val)
					if bonus_dmg > 0 and target != null and target.hp > 0:
						var target_hp_before: int = target.hp
						target.hp = maxi(0, target.hp - bonus_dmg)
						var applied: int = target_hp_before - target.hp
						if applied > 0:
							events.append({
								"type": "skill_triggered",
								"unit_id": striker.unit_id,
								"target_id": target.unit_id,
								"skill_id": skill_id,
								"trigger": "on_hit",
								"effect_stat": stat,
								"amount": applied,
								"hp_after": striker.hp,
								"target_hp_after": target.hp,
							})
				_:
					pass


## Applies a skill effect whose "scope" reaches units other than its owner and returns the events.
## Damage to bystanders never defeats them.
static func apply_scoped_effect(
	effect: Dictionary,
	skill_id: String,
	trigger: String,
	owner: UnitInstance,
	target: UnitInstance,
	all_units: Array[UnitInstance],
	registry: DataRegistry
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if String(effect.get("op", "add")) != "add":
		return events
	var stat: String = String(effect.get("stat", ""))
	var val: float = float(effect.get("value", 0.0))
	for unit: UnitInstance in _get_scope_units(String(effect.get("scope", "self")), owner, target, all_units):
		var hp_before: int = unit.hp
		match stat:
			"heal_hp", "heal_pct":
				var max_hp: int = unit.get_max_hp(registry)
				var heal: int = roundi(val) if stat == "heal_hp" else maxi(1, roundi(float(max_hp) * val))
				unit.hp = maxi(hp_before, mini(max_hp, hp_before + heal))
				if unit.hp > hp_before:
					events.append({
						"type": "skill_triggered",
						"unit_id": unit.unit_id,
						"source_id": owner.unit_id,
						"skill_id": skill_id,
						"trigger": trigger,
						"effect_stat": stat,
						"amount": unit.hp - hp_before,
						"hp_after": unit.hp,
					})
			"damage_out":
				unit.hp = mini(hp_before, maxi(1, hp_before - roundi(val)))
				if unit.hp < hp_before:
					events.append({
						"type": "skill_triggered",
						"unit_id": owner.unit_id,
						"target_id": unit.unit_id,
						"skill_id": skill_id,
						"trigger": trigger,
						"effect_stat": stat,
						"amount": hp_before - unit.hp,
						"hp_after": owner.hp,
						"target_hp_after": unit.hp,
					})
			"status":
				var status: Dictionary = effect.get("status", {}) as Dictionary
				var status_id: String = String(status.get("id", ""))
				var turns: int = int(status.get("turns", 0))
				var potency: int = int(status.get("potency", 0))
				if status_id == "" or turns <= 0:
					continue
				unit.add_status(status_id, turns, potency)
				events.append({
					"type": "status_applied",
					"unit_id": unit.unit_id,
					"source_id": owner.unit_id,
					"skill_id": skill_id,
					"status_id": status_id,
					"turns": turns,
					"potency": potency,
				})
	return events


static func _get_scope_units(
	scope: String,
	owner: UnitInstance,
	target: UnitInstance,
	all_units: Array[UnitInstance]
) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = []
	if owner == null:
		return result
	for unit: UnitInstance in all_units:
		if unit == null or not unit.alive or unit == owner or unit == target:
			continue
		var allied: bool = _are_factions_allied(owner.faction, unit.faction)
		match scope:
			"adjacent_allies":
				if allied and TacticalGrid.manhattan(owner.pos, unit.pos) == 1:
					result.append(unit)
			"target_adjacent_enemies":
				if not allied and target != null and TacticalGrid.manhattan(target.pos, unit.pos) == 1:
					result.append(unit)
	return result


## Tiles the unit skips back over after a fight, first to last. Each step leads away from the foe,
## straight back if it can, and only onto free, harmless ground the unit could walk on.
static func get_step_back_path(
	unit: UnitInstance,
	foe_pos: Vector2i,
	steps: int,
	grid: TacticalGrid,
	registry: DataRegistry,
	all_units: Array[UnitInstance]
) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if unit == null or grid == null or registry == null:
		return path
	var movement_type: String = unit.get_movement_type(registry)
	var pos: Vector2i = unit.pos
	for i: int in range(steps):
		var away: Vector2i = pos - foe_pos
		var along_x: Vector2i = Vector2i(1 if away.x >= 0 else -1, 0)
		var along_y: Vector2i = Vector2i(0, 1 if away.y >= 0 else -1)
		var options: Array[Vector2i] = [along_x, along_y]
		if absi(away.y) > absi(away.x):
			options = [along_y, along_x]
		if away.x == 0:
			options.append(-along_x)
		if away.y == 0:
			options.append(-along_y)
		var next: Vector2i = pos
		for option: Vector2i in options:
			var tile: Vector2i = pos + option
			if not grid.is_in_bounds(tile) or grid.get_move_cost(tile, movement_type) < 0:
				continue
			var terrain: TerrainDef = grid.get_terrain(tile)
			if terrain != null and terrain.heal_pct < 0:
				continue
			var occupied: bool = false
			for other: UnitInstance in all_units:
				if other != null and other.alive and other != unit and other.pos == tile:
					occupied = true
					break
			if not occupied:
				next = tile
				break
		if next == pos:
			break
		pos = next
		path.append(pos)
	return path


static func _apply_on_kill_triggers(
	striker: UnitInstance,
	context: Dictionary,
	registry: DataRegistry,
	events: Array[Dictionary]
) -> int:
	var bonus_job_xp: int = 0
	if striker == null or not striker.alive or registry == null:
		return bonus_job_xp

	var triggers: Array[String] = ["on_kill"]
	var eval_res: Dictionary = ModifierEngine.evaluate_triggers(triggers, striker, context, registry)
	var triggered_skills: Array[String] = _copy_string_array(eval_res.get("triggered_skills", []))
	if triggered_skills.is_empty():
		return bonus_job_xp

	var max_hp: int = striker.get_max_hp(registry)
	for skill_id: String in triggered_skills:
		var skill_def: SkillDef = registry.get_skill_def(skill_id)
		if skill_def == null:
			continue
		for effect: Dictionary in skill_def.effects:
			var stat: String = String(effect.get("stat", ""))
			var op: String = String(effect.get("op", "add"))
			var val: float = float(effect.get("value", 0.0))
			if op != "add":
				continue

			match stat:
				"heal_hp":
					var raw_heal: int = roundi(val)
					if raw_heal > 0:
						var hp_before: int = striker.hp
						striker.hp = mini(max_hp, striker.hp + raw_heal)
						var applied: int = striker.hp - hp_before
						if applied > 0:
							events.append({
								"type": "skill_triggered",
								"unit_id": striker.unit_id,
								"skill_id": skill_id,
								"trigger": "on_kill",
								"effect_stat": stat,
								"amount": applied,
								"hp_after": striker.hp,
							})
				"heal_pct":
					if val > 0.0:
						var raw_heal: int = maxi(1, roundi(float(max_hp) * val))
						var hp_before: int = striker.hp
						striker.hp = mini(max_hp, striker.hp + raw_heal)
						var applied: int = striker.hp - hp_before
						if applied > 0:
							events.append({
								"type": "skill_triggered",
								"unit_id": striker.unit_id,
								"skill_id": skill_id,
								"trigger": "on_kill",
								"effect_stat": stat,
								"amount": applied,
								"hp_after": striker.hp,
							})
				"job_xp":
					var xp_amt: int = roundi(val)
					if xp_amt > 0:
						bonus_job_xp += xp_amt
						events.append({
							"type": "skill_triggered",
							"unit_id": striker.unit_id,
							"skill_id": skill_id,
							"trigger": "on_kill",
							"effect_stat": stat,
							"amount": xp_amt,
							"hp_after": striker.hp,
						})
				_:
					pass

	return bonus_job_xp


static func _are_factions_allied(faction_a: String, faction_b: String) -> bool:
	if faction_a == faction_b:
		return true
	return (
		(faction_a == "player" or faction_a == "ally")
		and (faction_b == "player" or faction_b == "ally")
	)


static func _award_and_emit_job_xp(
	unit: UnitInstance,
	amount: int,
	registry: DataRegistry,
	events: Array[Dictionary]
) -> void:
	var xp_res: Dictionary = unit.award_job_xp(amount, registry)
	var gained: int = int(xp_res.get("gained", 0))
	if gained <= 0:
		return
	events.append({
		"type": "job_xp_gained",
		"unit_id": unit.unit_id,
		"class_id": unit.active_class_id,
		"gained": gained,
		"total": int(xp_res.get("total", 0)),
		"newly_mastered": bool(xp_res.get("newly_mastered", false)),
		"newly_unlocked_skills": _copy_string_array(xp_res.get("newly_unlocked_skills", [])),
	})


static func _award_and_emit_unit_xp(
	unit: UnitInstance,
	amount: int,
	registry: DataRegistry,
	rng: BattleRng,
	events: Array[Dictionary]
) -> void:
	var xp_res: Dictionary = unit.award_xp(amount, registry, rng)
	var gained: int = int(xp_res.get("gained", 0))
	if gained <= 0:
		return
	var raw_gains: Variant = xp_res.get("stat_gains", {})
	var gains_copy: Dictionary = (raw_gains as Dictionary).duplicate(true) if raw_gains is Dictionary else {}
	var leveled_up: bool = bool(xp_res.get("leveled_up", false))
	var level_before: int = int(xp_res.get("level_before", unit.level))
	var level_after: int = int(xp_res.get("level_after", unit.level))

	events.append({
		"type": "xp_gained",
		"unit_id": unit.unit_id,
		"gained": gained,
		"xp_before": int(xp_res.get("xp_before", 0)),
		"xp_after": int(xp_res.get("xp_after", 0)),
		"level_before": level_before,
		"level_after": level_after,
		"leveled_up": leveled_up,
		"stat_gains": gains_copy,
	})

	if leveled_up:
		events.append({
			"type": "unit_leveled_up",
			"unit_id": unit.unit_id,
			"old_level": level_before,
			"new_level": level_after,
			"stat_gains": gains_copy.duplicate(true),
		})


static func _get_usable_weapon_def(unit: UnitInstance, registry: DataRegistry) -> ItemDef:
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


## Strikes the unit can really make: once its weapon breaks, it only goes on if the weapon that
## auto-equip picks can reach.
static func _cap_strikes_to_weapon_uses(
	unit: UnitInstance,
	strikes: int,
	distance: int,
	ruleset: RulesetDef,
	registry: DataRegistry
) -> int:
	var weapon_inst: ItemInstance = unit.get_equipped_weapon()
	if weapon_inst == null or weapon_inst.uses < 0 or weapon_inst.uses >= strikes:
		return strikes
	if bool(ruleset.get_slot_rule("weapon").get("auto_replace_on_break", false)):
		var bag_index: int = unit.find_next_weapon_bag_index(registry)
		if bag_index >= 0:
			var next_def: ItemDef = registry.get_item_def(unit.bag[bag_index].item_id)
			if not next_def.is_staff() and distance >= next_def.min_range and distance <= next_def.max_range:
				return strikes
	return weapon_inst.uses


static func _is_effective(weapon_def: ItemDef, target_tags: PackedStringArray) -> bool:
	if weapon_def == null or weapon_def.effective_against.is_empty() or target_tags.is_empty():
		return false
	for tag: String in weapon_def.effective_against:
		if target_tags.has(tag):
			return true
	return false


static func _count_adjacent_allies(
	unit: UnitInstance,
	unit_pos: Vector2i,
	all_units: Array[UnitInstance],
	pos_overrides: Dictionary
) -> int:
	var count: int = 0
	for other: UnitInstance in all_units:
		if other == null or not other.alive:
			continue
		if other.unit_id == unit.unit_id:
			continue
		if not _are_factions_allied(unit.faction, other.faction):
			continue
		var other_pos: Vector2i = other.pos
		if pos_overrides.has(other.unit_id):
			other_pos = pos_overrides[other.unit_id] as Vector2i
		if TacticalGrid.manhattan(unit_pos, other_pos) == 1:
			count += 1
	return count


static func _compute_attack_speed(
	unit: UnitInstance,
	stats: Dictionary,
	weapon_def: ItemDef,
	mods: Dictionary,
	registry: DataRegistry
) -> float:
	var spd: int = int(stats.get("spd", 0))
	var penalty: int = 0
	if unit != null and registry != null:
		penalty = unit.get_weight_speed_penalty(registry)
	else:
		var con: int = int(stats.get("con", 0))
		var weight: int = weapon_def.weight if weapon_def != null else 0
		penalty = maxi(0, weight - con)
	var base_as: float = maxf(0.0, float(spd - penalty))
	return maxf(0.0, ModifierEngine.apply_stat(base_as, mods, "attack_speed"))


static func compute_support_bonus(
	unit: UnitInstance,
	unit_pos: Vector2i,
	all_units: Array[UnitInstance],
	support_bonds: Dictionary,
	pos_overrides: Dictionary = {}
) -> Dictionary:
	var partners: Array[String] = []
	var result: Dictionary = {
		"hit": 0,
		"avoid": 0,
		"crit": 0,
		"best_rank": "",
		"partners": partners,
	}
	if unit == null or support_bonds.is_empty():
		return result

	var total_hit: int = 0
	var total_avoid: int = 0
	var total_crit: int = 0
	var best_rank: String = ""
	var best_tier: int = 0

	for other: UnitInstance in all_units:
		if other == null or not other.alive:
			continue
		if other.unit_id == unit.unit_id:
			continue
		if not BattleState.are_factions_allied(unit.faction, other.faction):
			continue
		var other_pos: Vector2i = other.pos
		if pos_overrides.has(other.unit_id):
			other_pos = pos_overrides[other.unit_id] as Vector2i
		if TacticalGrid.manhattan(unit_pos, other_pos) != 1:
			continue
		var key: String = CampaignManager.make_bond_key(unit.character_id, other.character_id)
		if key == "" or not support_bonds.has(key):
			continue
		var points: int = _support_points(support_bonds[key])
		var rank: String = CampaignManager.rank_for_points(points)
		if rank == "":
			continue
		var bonuses: Dictionary = CampaignManager.get_bonuses_for_rank(rank)
		total_hit += int(bonuses.get("hit", 0))
		total_avoid += int(bonuses.get("avoid", 0))
		total_crit += int(bonuses.get("crit", 0))
		var tier: int = _support_rank_tier(rank)
		if tier > best_tier:
			best_tier = tier
			best_rank = rank
		partners.append(other.character_id)

	result["hit"] = clampi(total_hit, 0, 20)
	result["avoid"] = clampi(total_avoid, 0, 20)
	result["crit"] = clampi(total_crit, 0, 15)
	result["best_rank"] = best_rank
	result["partners"] = partners
	return result


static func _support_points(raw: Variant) -> int:
	if raw is int:
		return clampi(int(raw), 0, 100)
	if raw is float:
		return clampi(int(raw), 0, 100)
	if raw is String:
		var text: String = (raw as String).strip_edges()
		if text.is_valid_int():
			return clampi(text.to_int(), 0, 100)
	return 0


static func _support_rank_tier(rank: String) -> int:
	match rank:
		"C":
			return 1
		"B":
			return 2
		"A":
			return 3
		_:
			return 0


static func _compute_strike_numbers(
	my_stats: Dictionary,
	opp_stats: Dictionary,
	my_weapon: ItemDef,
	_my_as: float,
	opp_as: float,
	opp_terrain: TerrainDef,
	tri_bonus: Dictionary,
	is_effective: bool,
	my_mods: Dictionary,
	opp_mods: Dictionary,
	ruleset: RulesetDef,
	elevation_diff: float = 0.0,
	elevation_threshold: float = 0.5,
	elevation_hit_bonus: int = 10,
	elevation_dmg_bonus: int = 1,
	my_support_hit: int = 0,
	my_support_crit: int = 0,
	opp_support_avoid: int = 0
) -> Dictionary:
	var tri_might: int = int(tri_bonus.get("might", 0))
	var tri_hit: int = int(tri_bonus.get("hit", 0))

	var elev_hit: int = 0
	var elev_might: int = 0
	if elevation_diff >= elevation_threshold:
		elev_hit = elevation_hit_bonus
		elev_might = elevation_dmg_bonus
	elif elevation_diff <= -elevation_threshold:
		elev_hit = -elevation_hit_bonus

	var weapon_might: float = float(my_weapon.might)
	if is_effective:
		weapon_might *= ruleset.effectiveness_multiplier
	weapon_might += float(tri_might)
	weapon_might += float(elev_might)

	var is_magical: bool = my_weapon.damage_type == "magical"
	var off_stat: int = int(my_stats.get("mag" if is_magical else "str", 0))
	var def_stat: int = int(opp_stats.get("res" if is_magical else "def", 0))
	var opp_terrain_mit: int = 0
	var opp_terrain_avoid: int = 0
	if opp_terrain != null:
		opp_terrain_mit = opp_terrain.res if is_magical else opp_terrain.def
		opp_terrain_avoid = opp_terrain.avoid

	var final_atk: float = ModifierEngine.apply_stat(float(off_stat) + weapon_might, my_mods, "atk")
	var mit_stat_name: String = "res" if is_magical else "def"
	var final_mit: float = ModifierEngine.apply_stat(float(def_stat + opp_terrain_mit), opp_mods, mit_stat_name)

	var raw_dmg: float = maxf(0.0, final_atk - final_mit)
	var mod_dmg: float = ModifierEngine.apply_stat(raw_dmg, my_mods, "damage_out")
	mod_dmg = ModifierEngine.apply_stat(mod_dmg, opp_mods, "damage_in")
	var final_damage: int = maxi(0, roundi(mod_dmg))

	var my_dex: int = int(my_stats.get("dex", 0))
	var my_lck: int = int(my_stats.get("lck", 0))
	var opp_lck: int = int(opp_stats.get("lck", 0))

	var base_hit: float = float(my_weapon.hit) + float(my_dex * 2) + floorf(float(my_lck) / 2.0) + float(tri_hit) + float(elev_hit)
	var final_hit_rating: float = ModifierEngine.apply_stat(base_hit, my_mods, "hit")
	var base_avoid: float = opp_as * 2.0 + float(opp_lck) + float(opp_terrain_avoid)
	var final_avoid: float = ModifierEngine.apply_stat(base_avoid, opp_mods, "avoid")
	var final_hit: int = clampi(
		roundi(final_hit_rating + float(my_support_hit) - (final_avoid + float(opp_support_avoid))),
		0,
		100
	)

	var base_crit: float = float(my_weapon.crit) + floorf(float(my_dex) / 2.0)
	var final_crit_rating: float = ModifierEngine.apply_stat(base_crit, my_mods, "crit")
	var final_crit_avoid: float = ModifierEngine.apply_stat(float(opp_lck), opp_mods, "crit_avoid")
	var final_crit: int = clampi(
		roundi(final_crit_rating + float(my_support_crit) - final_crit_avoid),
		0,
		100
	)

	return {
		"damage": final_damage,
		"hit": final_hit,
		"crit": final_crit,
	}


static func _read_elevation_setting(ruleset: RulesetDef, key: String, fallback: float) -> float:
	if ruleset == null:
		return fallback
	var raw: Variant = ruleset.get(key)
	if raw is int or raw is float:
		return float(raw)
	return fallback


static func _copy_string_array(source: Variant) -> Array[String]:
	var out: Array[String] = []
	if source is Array:
		for item: Variant in (source as Array):
			out.append(String(item))
	return out
