extends RefCounted
## Headless regression tests for the procedural combat cinema upgrade:
## CombatantRig class identity/pose state machine, CombatAnimationScreen rig integration,
## appearance resolution, portrait medallions, choreography skip/reset and read-only safety.

const ALL_CLASS_IDS: PackedStringArray = [
	"vanguard", "cavalier", "archer", "mage", "brigand", "knight",
	"paladin", "berserker", "dark_mage", "goblin_shaman", "skeleton_warrior",
	"wyvern_rider", "ironbreaker", "frost_warden", "frost_monarch",
	"night_ranger", "lantern_warden", "veil_queen",
]


func run_tests(t: TestContext) -> void:
	t.run_case("combatant_rig_configures_all_18_classes_distinctly", func() -> void:
		_test_rig_all_classes(t)
	)
	t.run_case("combatant_rig_pose_states_animate_advance_and_reset_headless", func() -> void:
		_test_rig_pose_states(t)
	)
	t.run_case("combatant_rig_weapon_override_character_uniqueness_and_fallback", func() -> void:
		_test_rig_variants_and_fallback(t)
	)
	t.run_case("combatant_rig_known_class_honors_equipped_weapon_swap", func() -> void:
		_test_rig_known_class_weapon_swap(t)
	)
	t.run_case("combatant_rig_cleric_and_staff_weapon_visual", func() -> void:
		_test_rig_cleric_and_staff_visual(t)
	)
	t.run_case("combatant_rig_dancer_silk_palette_and_distinctness", func() -> void:
		_test_rig_dancer_spec(t)
	)
	t.run_case("combat_animation_prepares_rigs_portraits_and_resolves_appearance", func() -> void:
		_test_animation_prep_rigs_and_appearance(t)
	)
	t.run_case("combat_animation_skip_choreography_reset_and_readonly", func() -> void:
		_test_animation_choreography_skip_and_reset(t)
	)
	t.run_case("combat_animation_rig_afterimage_and_tint_cleanup", func() -> void:
		_test_animation_rig_afterimage_and_tint_cleanup(t)
	)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + mod data packs should load without errors")
	return reg


func _mount_control(ctrl: Control, t: TestContext) -> Window:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return null
	tree.root.add_child(ctrl)
	if not ctrl.is_node_ready() and ctrl.has_method("_ready"):
		ctrl.call("_ready")
	return tree.root


func _unmount_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var parent: Node = ctrl.get_parent()
	if parent != null:
		parent.remove_child(ctrl)
	ctrl.free()


func _find_character_for_class(reg: DataRegistry, class_id: String) -> String:
	for cid: String in reg.list_ids("characters"):
		var cdef: CharacterDef = reg.get_character_def(cid)
		if cdef != null and cdef.starting_class_id == class_id:
			return cid
	return ""


func _spawn_unit(
	reg: DataRegistry,
	unit_id: String,
	character_id: String,
	faction: String,
	class_override: String = "",
	portrait_override: String = ""
) -> UnitInstance:
	var spawn: Dictionary = {
		"unit_id": unit_id,
		"character_id": character_id,
		"faction": faction,
		"x": 0,
		"y": 0,
	}
	if class_override != "":
		spawn["class_id"] = class_override
	if portrait_override != "":
		spawn["portrait_id"] = portrait_override
	return UnitInstance.create_from_spawn(spawn, reg)


func _assert_pose_finite(t: TestContext, snap: Dictionary, label: String) -> void:
	for key: String in ["state", "elapsed", "duration", "phase", "weapon_angle", "arm_angles", "lean", "crouch", "head_tilt", "cape", "step", "weapon_trail_points"]:
		t.assert_true(snap.has(key), "%s pose snapshot should expose '%s'" % [label, key])
	for float_key: String in ["weapon_angle", "lean", "crouch", "head_tilt", "cape", "step", "elapsed", "duration", "phase"]:
		var val: float = float(snap.get(float_key, 0.0))
		t.assert_true(not is_nan(val) and not is_inf(val), "%s pose '%s' must be finite" % [label, float_key])
	var arms_raw: Variant = snap.get("arm_angles", [])
	t.assert_true(arms_raw is Array, "%s arm_angles should be an array" % label)
	if arms_raw is Array:
		t.assert_eq((arms_raw as Array).size(), 2, "%s arm_angles should expose front/back angles" % label)
	var trail_raw: Variant = snap.get("weapon_trail_points", [])
	t.assert_true(trail_raw is Array, "%s weapon_trail_points should be an array" % label)
	if trail_raw is Array:
		t.assert_gt(float((trail_raw as Array).size()), 0.0, "%s weapon_trail_points should be computed" % label)


func _make_duel_events(p_atk_id: String, p_def_id: String, p_hp_atk: int, p_hp_def: int, weapon_atk: String, weapon_def_id: String, crit: bool = false) -> Array[Dictionary]:
	var damage: int = 24 if crit else 8
	var after_hp: int = maxi(0, p_hp_def - damage)
	return [
		{
			"type": "combat_started",
			"attacker_id": p_atk_id,
			"defender_id": p_def_id,
			"distance": 1,
			"attacker_hp_before": p_hp_atk,
			"defender_hp_before": p_hp_def,
			"attacker_weapon_id": weapon_atk,
			"defender_weapon_id": weapon_def_id,
			"attacker_triangle": 1,
			"defender_triangle": -1,
			"attacker_effective": false,
			"defender_effective": false,
		},
		{
			"type": "combat_strike",
			"attacker_id": p_atk_id,
			"defender_id": p_def_id,
			"weapon_id": weapon_atk,
			"hit": true,
			"crit": crit,
			"damage": damage,
			"base_damage": 8,
			"hit_chance": 92,
			"crit_chance": 12,
			"target_hp_before": p_hp_def,
			"target_hp_after": after_hp,
		},
		{
			"type": "unit_defeated",
			"unit_id": p_def_id,
		},
		{
			"type": "combat_ended",
			"attacker_id": p_atk_id,
			"defender_id": p_def_id,
		},
	]


# ---------------------------------------------------------------------------
# CombatantRig: all 18 classes distinct look
# ---------------------------------------------------------------------------

func _test_rig_all_classes(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	t.assert_eq(ALL_CLASS_IDS.size(), 18, "Test should cover all 18 class identities")

	var signatures: Dictionary = {}
	var weapon_angles: Dictionary = {}
	for class_id: String in ALL_CLASS_IDS:
		var char_id: String = _find_character_for_class(reg, class_id)
		var spawn: Dictionary = {
			"unit_id": "u_%s" % class_id,
			"character_id": char_id,
			"faction": "player",
			"x": 0,
			"y": 0,
		}
		var unit: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
		t.assert_not_null(unit, "Unit should spawn for class '%s'" % class_id)
		if unit == null:
			continue
		var rig: CombatantRig = CombatantRig.new()
		_mount_control(rig, t)
		rig.configure(unit, reg, true)
		t.assert_eq(rig.class_id, class_id, "Rig class_id should match active class '%s'" % class_id)
		t.assert_eq(rig.class_key, class_id, "Rig class_key should resolve to '%s'" % class_id)
		t.assert_true(rig.config.size() > 0, "Rig config should populate for '%s'" % class_id)
		t.assert_true(rig.weapon_visual != "", "Rig weapon visual should populate for '%s'" % class_id)
		t.assert_true(rig.facing_sign > 0.0, "Left-side rig should face right for '%s'" % class_id)
		var snap: Dictionary = rig.get_pose_snapshot()
		_assert_pose_finite(t, snap, class_id)
		t.assert_eq(String(snap.get("state", "")), "idle", "Fresh rig should start idle for '%s'" % class_id)
		t.assert_eq(String(snap.get("class_key", "")), class_id, "Pose snapshot should include class_key")

		var sig: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
			rig.class_key,
			rig.weapon_visual,
			rig.armor_style,
			rig.shield_style,
			rig.headgear_style,
			rig.mount_type,
			rig.body_style,
			rig.primary_color.to_html(),
			rig.accent_signature(),
		]
		t.assert_false(signatures.has(sig), "Class '%s' visual signature should be unique" % class_id)
		signatures[sig] = class_id
		weapon_angles[rig.weapon_visual] = float(snap.get("weapon_angle", 0.0))

		# Representative class-specific silhouette/gear assertions
		match class_id:
			"vanguard":
				t.assert_eq(rig.weapon_visual, "sword", "vanguard uses sword")
				t.assert_true(rig.shield_style in ["kite", "round"], "vanguard has kite/round shield")
			"cavalier":
				t.assert_eq(rig.mount_type, "horse", "cavalier mounted on horse")
				t.assert_eq(rig.weapon_visual, "lance", "cavalier uses lance")
			"archer":
				t.assert_eq(rig.weapon_visual, "recurve_bow", "archer uses recurve bow")
				t.assert_eq(rig.armor_style, "leather", "archer wears leather")
				t.assert_eq(rig.headgear_style, "hood", "archer has hood")
			"mage":
				t.assert_eq(rig.armor_style, "robe", "mage wears robe")
				t.assert_eq(rig.headgear_style, "circlet", "mage has circlet")
				t.assert_eq(rig.weapon_visual, "arcane_staff", "mage uses arcane staff")
				t.assert_eq(rig.aura_style, "arcane", "mage has arcane aura")
			"brigand":
				t.assert_eq(rig.weapon_visual, "axe", "brigand uses axe")
				t.assert_eq(rig.armor_style, "fur", "brigand wears fur/leather")
			"knight":
				t.assert_eq(rig.armor_style, "plate", "knight wears full plate")
				t.assert_eq(rig.shield_style, "tower", "knight carries tower shield")
				t.assert_eq(rig.weapon_visual, "lance", "knight uses lance")
			"paladin":
				t.assert_eq(rig.mount_type, "horse", "paladin mounted")
				t.assert_eq(rig.cape_style, "royal", "paladin royal cape")
				t.assert_eq(rig.headgear_style, "great_helm_plume", "paladin plumed helm")
				t.assert_eq(rig.aura_style, "holy", "paladin holy aura")
			"berserker":
				t.assert_eq(rig.body_style, "brute", "berserker brute build")
				t.assert_eq(rig.headgear_style, "horns", "berserker horned")
				t.assert_eq(rig.weapon_visual, "huge_axe", "berserker huge axe")
			"dark_mage":
				t.assert_eq(rig.headgear_style, "hood", "dark mage hood")
				t.assert_eq(rig.weapon_visual, "dusk_staff", "dark mage dusk staff")
				t.assert_eq(rig.aura_style, "dark", "dark mage violet aura")
			"goblin_shaman":
				t.assert_eq(rig.body_style, "goblin", "goblin shaman small goblin body")
				t.assert_eq(rig.headgear_style, "mask_feather", "goblin shaman mask/feathers")
				t.assert_eq(rig.weapon_visual, "bone_staff", "goblin shaman bone staff")
			"skeleton_warrior":
				t.assert_eq(rig.body_style, "skeleton", "skeleton warrior bone body")
				t.assert_eq(rig.headgear_style, "skull", "skeleton warrior skull")
				t.assert_eq(rig.armor_style, "bone", "skeleton warrior bone armor")
				t.assert_eq(rig.weapon_visual, "rusty_blade", "skeleton warrior rusty blade")
			"wyvern_rider":
				t.assert_eq(rig.mount_type, "wyvern", "wyvern rider flying wyvern mount")
				t.assert_true(rig.config.get("is_flier", false) == true, "wyvern rider flagged as flier")
			"ironbreaker":
				t.assert_eq(rig.body_style, "stout", "ironbreaker stout dwarf")
				t.assert_eq(rig.shield_style, "tower", "ironbreaker tower shield")
				t.assert_eq(rig.weapon_visual, "war_hammer", "ironbreaker war hammer")
			"frost_warden":
				t.assert_eq(rig.weapon_visual, "ice_spear", "frost warden ice spear")
				t.assert_eq(rig.aura_style, "frost", "frost warden frost aura")
			"frost_monarch":
				t.assert_eq(rig.headgear_style, "icicle_crown", "frost monarch icicle crown")
				t.assert_eq(rig.weapon_visual, "frozen_greatsword", "frost monarch frozen greatsword")
				t.assert_eq(rig.body_style, "undead", "frost monarch undead body")
				t.assert_eq(rig.aura_style, "frost_mist", "frost monarch frost mist")
			"night_ranger":
				t.assert_eq(rig.headgear_style, "moon_hood", "night ranger moon hood")
				t.assert_eq(rig.weapon_visual, "recurve_bow", "night ranger bow")
				t.assert_eq(rig.offhand_style, "sword_hip", "night ranger sword at hip")
				t.assert_eq(rig.aura_style, "moon", "night ranger moon aura")
			"lantern_warden":
				t.assert_eq(rig.weapon_visual, "lantern_spear", "lantern warden lantern-spear")
				t.assert_eq(rig.offhand_style, "tome", "lantern warden tome")
				t.assert_eq(rig.aura_style, "lantern", "lantern warden lantern aura")
			"veil_queen":
				t.assert_eq(rig.headgear_style, "crescent_crown", "veil queen crescent crown")
				t.assert_eq(rig.offhand_style, "dusk_tome", "veil queen floating dusk tome")
				t.assert_eq(rig.weapon_visual, "moon_staff", "veil queen moon staff")
				t.assert_eq(rig.aura_style, "moon", "veil queen moon aura")
		_unmount_control(rig)

	t.assert_eq(signatures.size(), 18, "All 18 classes should produce distinct visual configurations")
	t.assert_gt(float(weapon_angles.size()), 3.0, "Different classes should have distinct idle weapon poses")


func _test_rig_cleric_and_staff_visual(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	t.assert_true(CombatantRig.KNOWN_CLASSES.has("cleric"), "Cleric should be in CombatantRig.KNOWN_CLASSES")

	var cleric_unit: UnitInstance = _spawn_unit(reg, "u_cleric", "", "player", "cleric")
	t.assert_not_null(cleric_unit, "Synthetic cleric unit should spawn")
	if cleric_unit != null:
		var rig: CombatantRig = CombatantRig.new()
		_mount_control(rig, t)
		rig.configure(cleric_unit, reg, true)
		t.assert_eq(rig.class_id, "cleric", "Cleric rig class_id")
		t.assert_eq(rig.class_key, "cleric", "Cleric rig resolves known class spec")
		t.assert_eq(rig.weapon_visual, "sun_staff", "Cleric uses golden sun_staff")
		t.assert_eq(rig.weapon_category, "staff", "Cleric defaults to staff category")
		t.assert_eq(rig.armor_style, "robe", "Cleric wears liturgical robe")
		t.assert_eq(rig.headgear_style, "circlet", "Cleric wears circlet")
		t.assert_eq(rig.cape_style, "long", "Cleric has long cape")
		t.assert_eq(rig.aura_style, "radiant", "Cleric has radiant aura")
		t.assert_eq(String(rig.config.get("weapon_visual", "")), "sun_staff")
		t.assert_eq(String(rig.config.get("armor", "")), "robe")
		t.assert_eq(String(rig.config.get("aura", "")), "radiant")

		# Distinct from the existing caster classes (mage / veil queen) palette & kit.
		var mage_unit: UnitInstance = _spawn_unit(reg, "u_cleric_cmp_mage", "", "player", "mage")
		if mage_unit != null:
			var mage_rig: CombatantRig = CombatantRig.new()
			mage_rig.configure(mage_unit, reg, true)
			t.assert_ne(rig.weapon_visual, mage_rig.weapon_visual, "Cleric staff differs from mage staff visual")
			t.assert_ne(rig.aura_style, mage_rig.aura_style, "Cleric aura differs from mage aura")
			t.assert_ne(rig.primary_color.to_html(), mage_rig.primary_color.to_html(), "Cleric ivory palette differs from mage violet")
			t.assert_ne(rig.accent_signature(), mage_rig.accent_signature(), "Cleric accent signature differs from mage")
			mage_rig.free()

		# Advances cleanly through every pose state without NaN/Inf.
		for state_name: String in CombatantRig.VALID_STATES:
			rig.reset_pose()
			rig.set_state(state_name, 0.18, {"style": "cast", "crit": true})
			var snap_start: Dictionary = rig.get_pose_snapshot()
			_assert_pose_finite(t, snap_start, "cleric_%s_start" % state_name)
			rig.advance(0.09)
			var snap_mid: Dictionary = rig.get_pose_snapshot()
			_assert_pose_finite(t, snap_mid, "cleric_%s_mid" % state_name)
			rig.advance(0.20)
			var snap_end: Dictionary = rig.get_pose_snapshot()
			_assert_pose_finite(t, snap_end, "cleric_%s_end" % state_name)
			if state_name in ["ko", "victory"]:
				t.assert_eq(rig.get_state(), state_name, "Cleric holds '%s' state" % state_name)
			else:
				t.assert_eq(rig.get_state(), "idle", "Cleric transient '%s' state returns idle" % state_name)
		_unmount_control(rig)

	# Any unit wielding a staff category weapon renders the glowing healing sun_staff.
	var staff_unit: UnitInstance = _spawn_unit(reg, "u_staff_swap", "rowan", "player")
	t.assert_not_null(staff_unit, "Staff-swap vanguard should spawn")
	var staff_def: ItemDef = reg.get_item_def("heal_staff")
	t.assert_not_null(staff_def, "heal_staff item should exist in registry")
	if staff_unit != null and staff_def != null:
		staff_unit.equipment["weapon"] = ItemInstance.from_def(staff_def, "staff_eq_heal_staff")
		var staff_rig: CombatantRig = CombatantRig.new()
		_mount_control(staff_rig, t)
		staff_rig.configure(staff_unit, reg, true)
		t.assert_eq(staff_rig.weapon_category, "staff", "Equipped heal_staff should expose staff category")
		t.assert_eq(staff_rig.weapon_visual, "sun_staff", "Any staff-wielding unit should render sun_staff")
		t.assert_eq(String(staff_rig.get_pose_snapshot().get("weapon_visual", "")), "sun_staff")
		_unmount_control(staff_rig)


func _test_rig_dancer_spec(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	t.assert_true(CombatantRig.KNOWN_CLASSES.has("dancer"), "Dancer should be in CombatantRig.KNOWN_CLASSES")

	# Neutral units keep the plain class palette; the other sides tint the cloth.
	var dancer_unit: UnitInstance = _spawn_unit(reg, "u_dancer", "", "neutral", "dancer")
	t.assert_not_null(dancer_unit, "Synthetic dancer unit should spawn")
	if dancer_unit == null:
		return
	var rig: CombatantRig = CombatantRig.new()
	_mount_control(rig, t)
	rig.configure(dancer_unit, reg, true)
	t.assert_eq(rig.class_id, "dancer", "Dancer rig class_id")
	t.assert_eq(rig.class_key, "dancer", "Dancer rig resolves known class spec")
	t.assert_true(
		rig.weapon_visual in ["curved_blade", "sword"],
		"Dancer weapon visual should be curved_blade or sword (got '%s')" % rig.weapon_visual
	)
	t.assert_eq(rig.weapon_category, "sword", "Dancer defaults to sword category")
	t.assert_eq(rig.armor_style, "robe", "Dancer wears flowing robe silks")
	t.assert_eq(rig.headgear_style, "circlet", "Dancer wears a circlet")
	t.assert_eq(rig.cape_style, "long", "Dancer has a long flowing cape")
	t.assert_eq(rig.aura_style, "radiant", "Dancer has radiant aura")
	t.assert_true(
		rig.primary_color.r > rig.primary_color.g and rig.primary_color.r > rig.primary_color.b,
		"Dancer primary color should be crimson-dominant"
	)
	for side: String in ["player", "enemy"]:
		var side_rig: CombatantRig = CombatantRig.new()
		side_rig.configure(_spawn_unit(reg, "u_dancer_%s" % side, "", side, "dancer"), reg, side == "player")
		var cloth: Color = side_rig.primary_color
		if side == "player":
			t.assert_true(cloth.b > cloth.r and cloth.b > cloth.g, "Player dancer cloth should be blue: %s" % cloth)
		else:
			t.assert_true(cloth.r > cloth.g and cloth.r > cloth.b, "Enemy dancer cloth should be red: %s" % cloth)
		side_rig.free()
	t.assert_true(
		rig.secondary_color.r > rig.secondary_color.b and rig.secondary_color.g > rig.secondary_color.b,
		"Dancer secondary color should be gold-dominant"
	)
	t.assert_eq(String(rig.config.get("weapon_visual", "")), rig.weapon_visual)
	t.assert_eq(String(rig.config.get("armor", "")), "robe")
	t.assert_eq(String(rig.config.get("headgear", "")), "circlet")
	t.assert_eq(String(rig.config.get("cape", "")), "long")
	t.assert_eq(String(rig.config.get("aura", "")), "radiant")

	# Signature must be distinct from all other known classes.
	var dancer_sig: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		rig.class_key,
		rig.weapon_visual,
		rig.armor_style,
		rig.shield_style,
		rig.headgear_style,
		rig.mount_type,
		rig.body_style,
		rig.primary_color.to_html(),
		rig.accent_signature(),
	]
	for other_class: String in CombatantRig.KNOWN_CLASSES:
		if other_class == "dancer":
			continue
		var other_unit: UnitInstance = _spawn_unit(reg, "u_dancer_cmp_%s" % other_class, "", "player", other_class)
		if other_unit == null:
			continue
		var other_rig: CombatantRig = CombatantRig.new()
		other_rig.configure(other_unit, reg, true)
		var other_sig: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
			other_rig.class_key,
			other_rig.weapon_visual,
			other_rig.armor_style,
			other_rig.shield_style,
			other_rig.headgear_style,
			other_rig.mount_type,
			other_rig.body_style,
			other_rig.primary_color.to_html(),
			other_rig.accent_signature(),
		]
		t.assert_ne(other_sig, dancer_sig, "Dancer signature should differ from '%s'" % other_class)
		other_rig.free()

	# Dancer rig cycles cleanly through every pose state without NaN/Inf.
	for state_name: String in CombatantRig.VALID_STATES:
		rig.reset_pose()
		rig.set_state(state_name, 0.18, {"style": "slash", "crit": false})
		_assert_pose_finite(t, rig.get_pose_snapshot(), "dancer_%s_start" % state_name)
		rig.advance(0.09)
		_assert_pose_finite(t, rig.get_pose_snapshot(), "dancer_%s_mid" % state_name)
		rig.advance(0.20)
		_assert_pose_finite(t, rig.get_pose_snapshot(), "dancer_%s_end" % state_name)
	_unmount_control(rig)


# ---------------------------------------------------------------------------
# CombatantRig: pose state machine & animation
# ---------------------------------------------------------------------------

func _test_rig_pose_states(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var unit: UnitInstance = _spawn_unit(reg, "u_rowan", "rowan", "player")
	var rig: CombatantRig = CombatantRig.new()
	# Deliberately not added to tree: advance() must be deterministic/headless-safe.
	rig.configure(unit, reg, true)
	rig.reset_pose()
	_assert_pose_finite(t, rig.get_pose_snapshot(), "reset")
	t.assert_eq(rig.get_state(), "idle", "Rig should start idle")
	t.assert_eq(float(rig.get_pose_snapshot().get("elapsed", 1.0)), 0.0, "Reset elapsed should be 0")

	# Idle advances breathing/cape/weapon micro-motion without whole-body hopping.
	var idle0: Dictionary = rig.get_pose_snapshot()
	rig.advance(0.42)
	var idle1: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "idle", "Idle remains idle after advance")
	_assert_pose_finite(t, idle1, "idle")
	var idle_moved: bool = (
		absf(float(idle1["weapon_angle"]) - float(idle0["weapon_angle"])) > 0.0005
		or absf(float(idle1["cape"]) - float(idle0["cape"])) > 0.0005
		or absf(float(idle1["lean"]) - float(idle0["lean"])) > 0.0005
	)
	t.assert_true(idle_moved, "Idle animation should subtly move weapon/cape/lean over time")

	# Windup: weapon-arm anticipation + torso coil/crouch, then returns idle after duration.
	rig.reset_pose()
	var base_snap: Dictionary = rig.get_pose_snapshot()
	rig.set_state("windup", 0.2, {"style": "slash", "crit": false})
	var wind0: Dictionary = rig.get_pose_snapshot()
	rig.advance(0.1)
	var wind_mid: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "windup", "Windup state active mid-duration")
	t.assert_true(absf(float(wind_mid["phase"]) - 0.5) < 0.05, "Windup phase ~0.5 mid-duration")
	_assert_pose_finite(t, wind_mid, "windup")
	t.assert_gt(
		absf(float(wind_mid["weapon_angle"]) - float(wind0["weapon_angle"])),
		0.05,
		"Windup weapon arm should animate"
	)
	t.assert_gt(float(wind_mid["crouch"]), float(base_snap["crouch"]) - 0.5, "Windup should crouch/step")
	rig.advance(0.15)
	t.assert_eq(rig.get_state(), "idle", "Transient windup should return to idle after duration")

	# Attack styles: limbs/weapon/trail animate through full arc/thrust/cast/release.
	for style_name: String in ["slash", "heavy", "thrust", "bow_release", "cast", "claw"]:
		rig.reset_pose()
		rig.set_state("attack", 0.3, {"style": style_name, "crit": true})
		var atk0: Dictionary = rig.get_pose_snapshot()
		_assert_pose_finite(t, atk0, "attack_start_%s" % style_name)
		t.assert_true(bool(atk0.get("crit", false)), "Crit option should be exposed in snapshot")
		t.assert_gt(float((atk0["weapon_trail_points"] as Array).size()), 2.0, "Attack should compute weapon trail points")
		rig.advance(0.15)
		var atk_mid: Dictionary = rig.get_pose_snapshot()
		t.assert_eq(rig.get_state(), "attack", "Attack state active mid-swing (%s)" % style_name)
		t.assert_true(absf(float(atk_mid["phase"]) - 0.5) < 0.08, "Attack phase ~0.5 (%s)" % style_name)
		_assert_pose_finite(t, atk_mid, "attack_mid_%s" % style_name)
		var tip_mid: Vector2 = atk_mid.get("weapon_tip", Vector2.ZERO) as Vector2
		var tip_start: Vector2 = atk0.get("weapon_tip", Vector2.ZERO) as Vector2
		var limb_delta: float = (
			absf(float(atk_mid["weapon_angle"]) - float(atk0["weapon_angle"]))
			+ absf(float(atk_mid["lean"]) - float(atk0["lean"]))
			+ absf(float(atk_mid["step"]) - float(atk0["step"]))
			+ absf(float(atk_mid["front_arm_angle"]) - float(atk0["front_arm_angle"]))
			+ absf(float(atk_mid.get("bow_draw", 0.0)) - float(atk0.get("bow_draw", 0.0)))
			+ (tip_mid - tip_start).length() * 0.02
		)
		t.assert_gt(limb_delta, 0.05, "Attack style '%s' should animate weapon/limbs/trail" % style_name)
		if style_name in ["slash", "heavy", "claw"]:
			t.assert_gt(
				absf(float(atk_mid["weapon_angle"]) - float(atk0["weapon_angle"])),
				0.1,
				"Attack style '%s' should sweep weapon angle" % style_name
			)
		rig.advance(0.2)
		t.assert_eq(rig.get_state(), "idle", "Attack style '%s' returns idle after duration" % style_name)

	# Explicit phase option supported for deterministic tests/debug.
	rig.set_state("attack", 0.4, {"style": "slash", "phase": 0.5})
	var explicit_phase: Dictionary = rig.get_pose_snapshot()
	t.assert_true(absf(float(explicit_phase["phase"]) - 0.5) < 0.01, "set_state phase option should position pose phase")
	t.assert_true(absf(float(explicit_phase["elapsed"]) - 0.2) < 0.01, "Phase option should sync elapsed")
	rig.reset_pose()

	# Cast: staff/orb raise, rune glow, robe billow.
	rig.reset_pose()
	rig.set_state("cast", 0.3, {"style": "cast"})
	var cast0: Dictionary = rig.get_pose_snapshot()
	rig.advance(0.15)
	var cast1: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "cast", "Cast state active")
	t.assert_gt(float(cast1.get("cast_glow", 0.0)), 0.3, "Cast state raises rune/orb glow")
	t.assert_gt(absf(float(cast1["weapon_angle"]) - float(cast0["weapon_angle"])), 0.02, "Cast raises staff arm")
	rig.advance(0.2)
	t.assert_eq(rig.get_state(), "idle", "Cast returns idle after duration")

	# Dodge: grounded side-step lean/step + cape trail, no vertical hop field.
	rig.set_state("dodge", 0.2, {})
	rig.advance(0.1)
	var dodge_mid: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "dodge", "Dodge state active")
	t.assert_lt(float(dodge_mid["lean"]), -0.05, "Dodge should lean grounded away")
	t.assert_lt(float(dodge_mid["step"]), -1.0, "Dodge should shift footwork")
	t.assert_gt(float(dodge_mid["cape"]), 0.3, "Dodge should whip cape follow-through")
	rig.advance(0.12)
	t.assert_eq(rig.get_state(), "idle", "Dodge returns idle")

	# Hit: stagger recoil + flash.
	rig.set_state("hit", 0.22, {"crit": false})
	rig.trigger_flash(0.12, Color(1.0, 0.6, 0.5))
	rig.advance(0.05)
	var hit_mid: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "hit", "Hit state active")
	t.assert_lt(float(hit_mid["lean"]), -0.05, "Hit should recoil/stagger backward")
	t.assert_gt(float(hit_mid["flash"]), 0.0, "Hit flash should be visible")
	t.assert_lt(float(hit_mid["head_tilt"]), -0.02, "Hit should snap head")
	rig.advance(0.2)
	t.assert_eq(rig.get_state(), "idle", "Hit returns idle after duration")

	# Guard: shield/weapon brace.
	rig.set_state("guard", 0.3, {})
	rig.advance(0.1)
	var guard_mid: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "guard", "Guard state active")
	t.assert_gt(float(guard_mid.get("shield_raise", 0.0)), 0.2, "Guard should raise shield")
	t.assert_gt(float(guard_mid["crouch"]), 1.0, "Guard should brace/crouch")
	rig.advance(0.25)
	t.assert_eq(rig.get_state(), "idle", "Guard returns idle")

	# KO: kneel then collapse to ground with fade, stays collapsed.
	rig.reset_pose()
	rig.set_state("ko", 0.5, {})
	rig.advance(0.13)
	var ko_kneel: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "ko", "KO state active during kneel")
	t.assert_gt(float(ko_kneel["crouch"]), 8.0, "KO first kneels/crouches")
	rig.advance(0.14)
	var ko_fall: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "ko", "KO remains active during fall")
	t.assert_gt(float(ko_fall.get("ko_rotation", 0.0)), 0.3, "KO falls toward ground")
	t.assert_lt(float(ko_fall["alpha"]), 0.95, "KO fades as it collapses")
	rig.advance(0.23)
	var ko_final: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "ko", "KO stays collapsed after duration")
	t.assert_gte(float(ko_final.get("ko_rotation", 0.0)), 1.0, "KO ends collapsed on ground")
	t.assert_true(absf(float(ko_final["phase"]) - 1.0) < 0.01, "KO clamps at final phase")

	# Reset restores idle neutral.
	rig.reset_pose()
	var reset_snap: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "idle", "reset_pose restores idle")
	t.assert_eq(float(reset_snap["elapsed"]), 0.0, "reset_pose clears elapsed")
	t.assert_eq(float(reset_snap["phase"]), 0.0, "reset_pose clears phase")
	t.assert_eq(float(reset_snap.get("ko_rotation", 0.0)), 0.0, "reset_pose clears collapse rotation")
	t.assert_eq(float(reset_snap["alpha"]), 1.0, "reset_pose restores full alpha")

	# Victory: weapon raise heroic stance, holds while state stays victory.
	rig.set_state("victory", 0.3, {})
	var vic0: Dictionary = rig.get_pose_snapshot()
	rig.advance(0.15)
	var vic1: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(rig.get_state(), "victory", "Victory state active")
	_assert_pose_finite(t, vic1, "victory")
	t.assert_gt(
		absf(float(vic1["weapon_angle"]) - float(vic0["weapon_angle"])),
		0.05,
		"Victory raises weapon into heroic stance"
	)
	rig.advance(0.6)
	t.assert_eq(rig.get_state(), "victory", "Victory pose holds after duration")
	rig.reset_pose()

	rig.free()


# ---------------------------------------------------------------------------
# CombatantRig: weapon category override, per-character accents, fallback specs
# ---------------------------------------------------------------------------

func _test_rig_variants_and_fallback(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return

	# Same class, different characters -> per-character palette accents differ.
	var vanguard_a: UnitInstance = _spawn_unit(reg, "ua", "rowan", "player")
	var vanguard_b: UnitInstance = _spawn_unit(reg, "ub", "cedric", "player")
	t.assert_not_null(vanguard_a, "rowan spawns")
	t.assert_not_null(vanguard_b, "cedric spawns")
	if vanguard_a != null and vanguard_b != null:
		var rig_a: CombatantRig = CombatantRig.new()
		var rig_b: CombatantRig = CombatantRig.new()
		rig_a.configure(vanguard_a, reg, true)
		rig_b.configure(vanguard_b, reg, true)
		t.assert_eq(rig_a.class_key, rig_b.class_key, "Both characters share Vanguard class silhouette")
		var differs: bool = (
			rig_a.token_color != rig_b.token_color
			or rig_a.primary_color != rig_b.primary_color
			or rig_a.trim_color != rig_b.trim_color
			or rig_a.hair_color != rig_b.hair_color
		)
		t.assert_true(differs, "Per-character hash should vary palette accent/hair for same class")
		t.assert_true(String(rig_a.config.get("character_key", "")) != String(rig_b.config.get("character_key", "")), "Config should include unique character key")
		rig_a.free()
		rig_b.free()

	# Equipped weapon category different from class default overrides weapon visuals and facing mirrors on right.
	var changed_mage_unit: UnitInstance = _spawn_unit(reg, "rowan_mage_rig", "rowan", "player", "mage")
	t.assert_not_null(changed_mage_unit, "class-changed mage unit spawns")
	if changed_mage_unit != null:
		var rig_c: CombatantRig = CombatantRig.new()
		rig_c.configure(changed_mage_unit, reg, false)
		t.assert_true(rig_c.facing_sign < 0.0, "Right-side rig should mirror to face left")
		t.assert_eq(rig_c.class_key, "mage", "Class-changed rig keeps active class identity")
		t.assert_eq(rig_c.armor_style, "robe", "Class-changed rig uses Mage robe silhouette")
		t.assert_eq(rig_c.headgear_style, "circlet", "Class-changed rig uses Mage circlet")
		t.assert_eq(rig_c.weapon_category, "sword", "Rig weapon category follows actually equipped weapon (sword)")
		t.assert_eq(rig_c.weapon_visual, "sword", "Class-changed Mage honors equipped sword weapon visual")
		rig_c.free()

	# Unknown class fallback specs by weapon/movement never crash and still draw valid configs.
	var fallback_factory: UnitInstance = _spawn_unit(reg, "fallback_u", "", "enemy", "mystery_warlord")
	t.assert_not_null(fallback_factory, "Fallback/spawn unit should be created")
	if fallback_factory != null:
		var rig_f: CombatantRig = CombatantRig.new()
		_mount_control(rig_f, t)
		rig_f.configure(fallback_factory, reg, true)
		t.assert_eq(rig_f.class_id, "mystery_warlord", "Fallback rig preserves raw active class id")
		t.assert_true(rig_f.config.size() > 0, "Fallback rig builds a valid config")
		t.assert_true(rig_f.weapon_visual != "", "Fallback rig resolves a valid weapon visual")
		rig_f.set_state("attack", 0.2, {"style": "slash"})
		rig_f.advance(0.1)
		_assert_pose_finite(t, rig_f.get_pose_snapshot(), "fallback")
		_unmount_control(rig_f)


func _test_rig_known_class_weapon_swap(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return

	# Cavalier: keeps signature lance on default category, switches visual for sword/axe.
	var cavalier: UnitInstance = _spawn_unit(reg, "u_cav_swap", "rowan", "player", "cavalier")
	t.assert_not_null(cavalier, "Cavalier test unit should spawn")
	if cavalier != null:
		var lance_def: ItemDef = reg.get_item_def("iron_lance")
		var sword_def: ItemDef = reg.get_item_def("iron_sword")
		var axe_def: ItemDef = reg.get_item_def("iron_axe")
		cavalier.equipment["weapon"] = ItemInstance.from_def(lance_def, "cav_eq_lance")
		var rig: CombatantRig = CombatantRig.new()
		rig.configure(cavalier, reg, true)
		t.assert_eq(rig.weapon_category, "lance", "Cavalier default category is lance")
		t.assert_eq(rig.weapon_visual, "lance", "Cavalier keeps signature lance visual on default category")
		cavalier.equipment["weapon"] = ItemInstance.from_def(sword_def, "cav_eq_sword")
		rig.configure(cavalier, reg, true)
		t.assert_eq(rig.weapon_category, "sword", "Cavalier weapon category updates to sword")
		t.assert_eq(rig.weapon_visual, "sword", "Cavalier equipping sword changes weapon visual")
		cavalier.equipment["weapon"] = ItemInstance.from_def(axe_def, "cav_eq_axe")
		rig.configure(cavalier, reg, true)
		t.assert_eq(rig.weapon_visual, "axe", "Cavalier equipping axe changes weapon visual")
		rig.free()

	# Night Ranger: bow default, sword swap.
	var ranger: UnitInstance = _spawn_unit(reg, "u_nr_swap", "rowan", "player", "night_ranger")
	t.assert_not_null(ranger, "Night Ranger test unit should spawn")
	if ranger != null:
		var bow_def: ItemDef = reg.get_item_def("iron_bow")
		var sword_def2: ItemDef = reg.get_item_def("iron_sword")
		ranger.equipment["weapon"] = ItemInstance.from_def(bow_def, "nr_eq_bow")
		var rig2: CombatantRig = CombatantRig.new()
		rig2.configure(ranger, reg, true)
		t.assert_eq(rig2.weapon_visual, "recurve_bow", "Night Ranger keeps signature recurve bow on default category")
		ranger.equipment["weapon"] = ItemInstance.from_def(sword_def2, "nr_eq_sword")
		rig2.configure(ranger, reg, true)
		t.assert_eq(rig2.weapon_category, "sword", "Night Ranger weapon category updates to sword")
		t.assert_eq(rig2.weapon_visual, "sword", "Night Ranger equipping sword changes weapon visual")
		rig2.free()


# ---------------------------------------------------------------------------
# CombatAnimationScreen: rig creation, portraits, appearance resolution
# ---------------------------------------------------------------------------

func _test_animation_prep_rigs_and_appearance(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 should exist on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 should exist on demo_skirmish")
	if p1 == null or e1 == null:
		return

	# Appearance resolution: unchanged classes use unit sprite; class-changed units prefer active class sprite.
	var base_info: Dictionary = CombatAnimationScreen._resolve_unit_sprite(p1, reg)
	t.assert_true(bool(base_info.get("is_real", false)), "Rowan should resolve real unit sprite")
	t.assert_not_null(base_info.get("texture", null), "Resolved unit sprite texture should be non-null")
	t.assert_false(bool(base_info.get("class_changed", true)), "Unchanged class should not be flagged class_changed")
	var rowan_sprite_id: String = String(base_info.get("sprite_id", ""))
	t.assert_eq(rowan_sprite_id, p1.sprite_id, "Unchanged class should prefer unit.sprite_id")

	var changed_unit: UnitInstance = _spawn_unit(reg, "rowan_mage", "rowan", "player", "mage")
	t.assert_not_null(changed_unit, "Class-changed Rowan test unit should spawn")
	if changed_unit != null:
		t.assert_eq(changed_unit.active_class_id, "mage", "Changed test unit active class should be mage")
		var changed_info: Dictionary = CombatAnimationScreen._resolve_unit_sprite(changed_unit, reg)
		t.assert_true(bool(changed_info.get("class_changed", false)), "Changed class should be detected")
		t.assert_eq(
			String(changed_info.get("sprite_id", "")),
			"class_mage",
			"Class-changed unit should resolve active class sprite before unit sprite"
		)
		t.assert_not_null(changed_info.get("texture", null), "Class-changed sprite texture should resolve")
		t.assert_ne(String(changed_info.get("sprite_id", "")), p1.sprite_id, "Class-changed sprite differs from character sprite")

	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_mount_control(screen, t)
	screen._reset_combat_state()
	var events: Array[Dictionary] = _make_duel_events(
		"player_1",
		"enemy_1",
		p1.hp,
		e1.hp,
		"iron_sword",
		"iron_axe",
		false
	)
	t.assert_true(screen._prepare_duel_stage(events, state), "Stage preparation should succeed read-only")

	t.assert_not_null(screen._left_rig, "Left CombatantRig should be built")
	t.assert_not_null(screen._right_rig, "Right CombatantRig should be built")
	var left_rig: CombatantRig = screen._left_rig
	var right_rig: CombatantRig = screen._right_rig
	t.assert_true(left_rig.visible, "Left rig should be visible after prepare")
	t.assert_true(right_rig.visible, "Right rig should be visible after prepare")
	t.assert_true(left_rig.is_left, "Left rig should face right")
	t.assert_false(right_rig.is_left, "Right rig should face left")
	t.assert_eq(left_rig.class_id, p1.active_class_id, "Left rig class matches player_1 active class")
	t.assert_eq(right_rig.class_id, e1.active_class_id, "Right rig class matches enemy_1 active class")
	t.assert_eq(left_rig.unit_id, p1.unit_id, "Left rig tracks unit id")
	t.assert_eq(right_rig.unit_id, e1.unit_id, "Right rig tracks unit id")
	var p1_weapon: ItemInstance = p1.get_equipped_weapon()
	var p1_wdef: ItemDef = reg.get_item_def(p1_weapon.item_id) if p1_weapon != null else null
	if p1_wdef != null:
		t.assert_eq(left_rig.weapon_category, p1_wdef.weapon_category, "Left rig weapon category matches equipped weapon")
	var left_snap_before: Dictionary = left_rig.get_pose_snapshot()
	_assert_pose_finite(t, left_snap_before, "prepared_left")
	t.assert_eq(String(left_snap_before.get("state", "")), "idle", "Prepared rig starts idle")

	# Legacy sprite fields remain populated (compatibility) while rigs render in front.
	t.assert_not_null(screen._left_sprite.texture, "Legacy _left_sprite.texture must stay populated")
	t.assert_not_null(screen._right_sprite.texture, "Legacy _right_sprite.texture must stay populated")
	t.assert_false(screen._left_sprite.visible, "Legacy left sprite hidden while rig active")
	t.assert_false(screen._right_sprite.visible, "Legacy right sprite hidden while rig active")

	# Portrait medallions + class color trim in HUD cards.
	t.assert_not_null(screen._left_portrait_medallion, "Left portrait medallion should exist")
	t.assert_not_null(screen._right_portrait_medallion, "Right portrait medallion should exist")
	t.assert_true(screen._left_portrait_medallion.visible, "Left portrait medallion should be visible")
	t.assert_true(screen._right_portrait_medallion.visible, "Right portrait medallion should be visible")
	var rowan_portrait: Texture2D = CombatAnimationScreen._resolve_portrait_texture(p1.portrait_id)
	if rowan_portrait != null:
		t.assert_not_null(screen._left_portrait_texture.texture, "Left portrait medallion texture should populate")
		t.assert_true(screen._left_portrait_texture.visible, "Left portrait texture should be visible when resolved")
		t.assert_false(screen._left_portrait_fallback.visible, "Left monogram fallback hidden when portrait art exists")
	else:
		t.assert_true(screen._left_portrait_fallback.visible, "Portrait fallback monogram shows when portrait art missing")
		t.assert_gt(float(screen._left_portrait_fallback.text.length()), 0.0, "Portrait fallback monogram should show initial")
	t.assert_not_null(screen._left_class_swatch, "Left class color swatch should exist")
	t.assert_eq(screen._left_class_swatch.color, left_rig.class_color, "HUD class swatch should use rig class color")
	t.assert_eq(screen._right_class_swatch.color, right_rig.class_color, "Right HUD class swatch should use rig class color")

	# Missing portrait asset falls back to class-tinted monogram safely.
	var no_portrait_unit: UnitInstance = _spawn_unit(reg, "u_noportrait", "rowan", "player", "", "definitely_missing_portrait_asset")
	if no_portrait_unit != null:
		screen._populate_portrait_medallion(true, no_portrait_unit, left_rig.class_color)
		t.assert_true(screen._left_portrait_fallback.visible, "Missing portrait should fall back to monogram")
		t.assert_false(screen._left_portrait_texture.visible, "Missing portrait texture rect should hide")
		t.assert_gt(float(screen._left_portrait_fallback.text.length()), 0.0, "Monogram fallback should show initial")

	# Different class matchup updates both rigs (archer vs mage/caster etc).
	var p2_id: String = ""
	var e2_id: String = ""
	for uid: String in state.unit_order:
		var u: UnitInstance = state.get_unit(uid)
		if u == null:
			continue
		if u.faction == "player" and p2_id == "" and u.unit_id != "player_1" and u.active_class_id != p1.active_class_id:
			p2_id = uid
		if u.faction == "enemy" and e2_id == "" and u.unit_id != "enemy_1" and u.active_class_id != e1.active_class_id:
			e2_id = uid
	if p2_id != "" and e2_id != "":
		var p2: UnitInstance = state.get_unit(p2_id)
		var e2: UnitInstance = state.get_unit(e2_id)
		var prev_left_class: String = left_rig.class_key
		var prev_right_class: String = right_rig.class_key
		var p2_weapon: ItemInstance = p2.get_equipped_weapon()
		var e2_weapon: ItemInstance = e2.get_equipped_weapon()
		var events2: Array[Dictionary] = _make_duel_events(
			p2.unit_id,
			e2.unit_id,
			p2.hp,
			e2.hp,
			p2_weapon.item_id if p2_weapon != null else "",
			e2_weapon.item_id if e2_weapon != null else "",
			false
		)
		t.assert_true(screen._prepare_duel_stage(events2, state), "Second matchup stage preparation succeeds")
		t.assert_eq(screen._left_rig.class_id, p2.active_class_id, "Left rig updates to new active class")
		t.assert_eq(screen._right_rig.class_id, e2.active_class_id, "Right rig updates to new active class")
		t.assert_ne(screen._left_rig.class_key, prev_left_class, "New left class yields different rig class key")
		t.assert_ne(screen._right_rig.class_key, prev_right_class, "New right class yields different rig class key")
		t.assert_eq(screen._left_rig.facing_sign, 1.0, "Left rig remains facing right")
		t.assert_eq(screen._right_rig.facing_sign, -1.0, "Right rig remains facing left")

	screen._reset_combat_state()
	_unmount_control(screen)


func _test_animation_rig_afterimage_and_tint_cleanup(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 exists")
	t.assert_not_null(e1, "enemy_1 exists")
	if p1 == null or e1 == null:
		return
	var events: Array[Dictionary] = _make_duel_events(
		"player_1", "enemy_1", p1.hp, e1.hp, "iron_sword", "iron_axe", false
	)
	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_mount_control(screen, t)
	screen._reset_combat_state()
	t.assert_true(screen._prepare_duel_stage(events, state), "Stage prepare for afterimage test")
	t.assert_not_null(screen._left_rig, "Left rig exists")
	if screen._left_rig != null:
		# Defensive afterimage spawns translucent CombatantRig clone, not hidden sprite texture.
		screen._spawn_dodge_afterimage(true, Vector2(18.0, 0.0))
		t.assert_eq(screen._dodge_afterimages.size(), 1, "Rig-based dodge afterimage should spawn")
		t.assert_eq(screen._vfx_layer._ghosts.size(), 0, "Hidden TextureRect sprite fallback should not be used when rig is visible")
		# Visual tint applies to visible rig and resets cleanly.
		screen._left_rig.set_visual_tint(Color(0.7, 1.4, 0.9, 1.0))
		t.assert_ne(screen._left_rig.modulate, Color.WHITE, "Visual tint should affect visible rig modulate")
		screen._reset_combat_state()
		t.assert_eq(screen._dodge_afterimages.size(), 0, "Reset clears dodge afterimage ghosts")
		t.assert_eq(screen._left_rig.modulate, Color.WHITE, "Reset restores rig modulate to white")
		t.assert_eq(screen._right_rig.modulate, Color.WHITE, "Reset restores right rig modulate to white")
	screen._reset_combat_state()
	_unmount_control(screen)


# ---------------------------------------------------------------------------
# CombatAnimationScreen: skip fast paths, non-skip pose setup, reset, read-only
# ---------------------------------------------------------------------------

func _test_animation_choreography_skip_and_reset(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 exists")
	t.assert_not_null(e1, "enemy_1 exists")
	if p1 == null or e1 == null:
		return

	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var events: Array[Dictionary] = _make_duel_events(
		"player_1",
		"enemy_1",
		p1.hp,
		e1.hp,
		"iron_sword",
		"iron_axe",
		true
	)

	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_mount_control(screen, t)
	screen._reset_combat_state()
	t.assert_true(screen._prepare_duel_stage(events, state), "Stage prep before skip test succeeds")
	var crit_event: Dictionary = events[1]
	var defeat_event: Dictionary = events[2]

	# Skip flow must remain prompt and fast-path every handler headlessly.
	screen.request_skip()
	t.assert_true(screen.was_skipped(), "was_skipped reflects request_skip")
	t.assert_true(screen._skip_requested, "_skip_requested set")
	screen._play_combat_strike(crit_event, state, null)
	t.assert_eq(
		screen._right_hp_display,
		float(int(crit_event.get("target_hp_after", 0))),
		"Skipped crit strike fast-forwards target HP visual to event result"
	)
	screen._play_unit_defeated(defeat_event, state, null)
	t.assert_eq(screen._right_hp_display, 0.0, "Skipped defeat fast-forwards target HP visual to 0")
	if screen._right_rig != null:
		screen._right_rig.set_state("ko", 0.01, {"phase": 1.0})
	t.assert_false(screen._right_fighter_pivot.visible, "Skipped defeat fast path hides fighter pivot")
	screen._play_versus_intro(state)
	screen._play_finishing_beat(events, state, null)
	t.assert_false(screen._versus_layer.visible, "Skipped versus intro keeps overlay hidden")
	t.assert_false(screen._outro_layer.visible, "Skipped finishing beat keeps outro hidden")

	# VFX layer new trail/dust/style methods are headless-safe and clear.
	screen._vfx_layer.start_weapon_trail([
		Vector2(200.0, 120.0), Vector2(260.0, 150.0), Vector2(320.0, 190.0)
	], Color("#dbeafe"), 0.2)
	t.assert_true(screen._vfx_layer.has_active_vfx(), "Weapon trail activates VFX")
	screen._vfx_layer.start_ground_dust(Vector2(300.0, 236.0), Color("#d9c7a3"), 1.0, 0.28)
	screen._vfx_layer.start_slash(Vector2(300.0, 150.0), 1.0, true, "heavy")
	screen._vfx_layer.update_impact(0.5)
	screen._vfx_layer._process(0.08)
	t.assert_true(screen._vfx_layer.has_active_vfx(), "Dust/slash/heavy VFX remains active mid-duration")
	screen._vfx_layer.clear_vfx()
	t.assert_false(screen._vfx_layer.has_active_vfx(), "clear_vfx clears trail/dust/slash/cutin/flash")

	# _reset_combat_state clears stale rig/VFX/offsets/pivot transforms between combats.
	screen._reset_combat_state()
	t.assert_false(screen._skip_requested, "Reset clears _skip_requested")
	t.assert_eq(screen._left_base_offset, Vector2.ZERO, "Reset clears left offset")
	t.assert_eq(screen._right_base_offset, Vector2.ZERO, "Reset clears right offset")
	t.assert_true(screen._left_fighter_pivot.visible, "Reset restores left pivot visibility")
	t.assert_true(screen._right_fighter_pivot.visible, "Reset restores right pivot visibility")
	t.assert_false(screen._vfx_layer.has_active_vfx(), "Reset clears all VFX")
	t.assert_eq(screen._left_rig.get_state(), "idle", "Reset restores left rig idle")
	t.assert_eq(screen._right_rig.get_state(), "idle", "Reset restores right rig idle")
	t.assert_eq(screen._left_rig.get_pose_snapshot().get("elapsed", 1.0), 0.0, "Reset restores left rig elapsed")

	# Re-prepare after reset keeps legacy textures + rigs ready.
	t.assert_true(screen._prepare_duel_stage(events, state), "Re-prepare after reset succeeds")
	t.assert_not_null(screen._left_sprite.texture, "Legacy left texture preserved after reset/reprepare")
	t.assert_not_null(screen._right_sprite.texture, "Legacy right texture preserved after reset/reprepare")
	t.assert_true(screen._left_rig.visible and screen._right_rig.visible, "Rigs visible after re-prepare")

	# Non-skip choreography runs headlessly to completion without hanging (not in live tree => no frame awaits).
	screen._play_combat_strike(crit_event, state, null)
	t.assert_true(true, "Non-skip critical strike choreography completed headlessly with rigs/VFX")
	screen._resolve_strike_impact(true, 1.0, Vector2(400.0, 140.0), true, "heavy", true, false, true, 0, e1.hp, e1.hp, null, "slash")
	t.assert_true(true, "Miss/dodge impact choreography completed headlessly with afterimage trail")
	screen._reset_combat_state()
	screen._prepare_duel_stage(events, state)

	# Non-skip finishing beat sets winner victory pose + leaves loser collapsed.
	var events_lethal: Array[Dictionary] = _make_duel_events(
		"player_1", "enemy_1", p1.hp, 1, "iron_sword", "iron_axe", false
	)
	var events_defeat: Array[Dictionary] = _make_duel_events(
		"player_1", "enemy_1", 1, 1, "iron_sword", "iron_axe", false
	)
	screen._reset_combat_state()
	screen._prepare_duel_stage(events_defeat, state)
	screen._play_unit_defeated({"type": "unit_defeated", "unit_id": "enemy_1"}, state, null)
	t.assert_eq(screen._right_rig.get_state(), "ko", "Non-skip defeat sets loser rig KO pose")
	t.assert_true(screen._right_fighter_pivot.visible, "Non-skip defeat leaves collapsed rig visible on stage")
	screen._play_finishing_beat(events_lethal, state, null)
	t.assert_true(screen._outro_layer.visible, "Non-skip finishing beat presents outro overlay")
	t.assert_true(screen._outro_label.text.ends_with(" defeated"), "A kill names the fallen enemy, not VICTORY")
	t.assert_eq(screen._left_rig.get_state(), "victory", "Winner rig holds victory pose")
	t.assert_eq(screen._right_rig.get_state(), "ko", "Loser rig stays collapsed")
	t.assert_false(screen._skip_requested, "Non-skip finishing beat should not mark skipped")
	var events_fallen: Array[Dictionary] = [{"type": "unit_defeated", "unit_id": "player_1"}]
	screen._reset_combat_state()
	screen._prepare_duel_stage(events, state)
	screen._play_finishing_beat(events_fallen, state, null)
	t.assert_true(screen._outro_label.text.ends_with(" has fallen"), "A lost player unit is named, not DEFEAT")

	screen._play_versus_intro(state)
	t.assert_false(screen._versus_layer.visible, "Headless versus intro completes/hides promptly")

	# Strictly read-only: BattleState snapshot unchanged after all UI/VFX/rig operations.
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		before_snapshot,
		"CombatAnimationScreen/CombatantRig must never mutate BattleState"
	)

	screen._reset_combat_state()
	_unmount_control(screen)
