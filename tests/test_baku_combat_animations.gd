extends RefCounted
## Headless tests for optional Baku-rendered 3D combat animation flipbooks in CombatantRig.
## Covers style resolution, cache/miss behavior, procedural fallback, frame selection/clamping,
## facing/draw safety, state transitions, afterimage copies, read-only safety, and cleanup.
## Deterministic both before (assets absent -> forced misses/fake sheets) and after real strips import.

const EXPECTED_STYLES: PackedStringArray = [
	"slash", "thrust", "heavy", "claw", "bow_release", "cast",
]


class RecordingRig extends CombatantRig:
	var recorded_calls: Array[Dictionary] = []

	func set_state(state: String, duration: float = 0.3, opts: Dictionary = {}) -> void:
		recorded_calls.append({"state": state, "opts": opts.duplicate(true)})
		super.set_state(state, duration, opts)

	func has_recorded_state(state_name: String, style: String) -> bool:
		for call: Dictionary in recorded_calls:
			if String(call.get("state", "")) != state_name:
				continue
			var opts: Dictionary = call.get("opts", {}) as Dictionary
			if String(opts.get("style", "")) == style:
				return true
		return false

	func has_recorded_crit_state(state_name: String, style: String, crit_value: bool = true) -> bool:
		for call: Dictionary in recorded_calls:
			if String(call.get("state", "")) != state_name:
				continue
			var opts: Dictionary = call.get("opts", {}) as Dictionary
			if String(opts.get("style", "")) == style and bool(opts.get("crit", false)) == crit_value:
				return true
		return false


func run_tests(t: TestContext) -> void:
	t.run_case("baku_combat_constants_paths_and_style_aliases", func() -> void:
		_test_constants_and_aliases(t)
	)
	t.run_case("baku_combat_style_resolution_all_six_styles_and_defaults", func() -> void:
		_test_style_resolution(t)
	)
	t.run_case("baku_combat_cache_clear_miss_and_real_asset_probe", func() -> void:
		_test_cache_behavior(t)
	)
	t.run_case("baku_combat_procedural_fallback_when_sheet_absent", func() -> void:
		_test_procedural_fallback(t)
	)
	t.run_case("baku_combat_flipbook_frames_monotonic_and_phase_clamped", func() -> void:
		_test_frames_and_clamping(t)
	)
	t.run_case("baku_combat_state_transitions_clear_flipbook_selection", func() -> void:
		_test_state_transitions(t)
	)
	t.run_case("baku_combat_facing_mirroring_draw_and_afterimage_copy", func() -> void:
		_test_facing_draw_and_copy(t)
	)
	t.run_case("baku_combat_screen_style_opts_and_readonly_safety", func() -> void:
		_test_screen_opts_and_readonly(t)
	)
	t.run_case("baku_combat_orphan_and_cache_cleanup", func() -> void:
		_test_cleanup(t)
	)
	t.run_case("baku_combat_crit_aliases_paths_and_cache", func() -> void:
		_test_crit_aliases_paths_and_cache(t)
	)
	t.run_case("baku_combat_crit_activation_and_fallback", func() -> void:
		_test_crit_activation_and_fallback(t)
	)
	t.run_case("baku_combat_crit_explicit_style_frames_and_state_gating", func() -> void:
		_test_crit_explicit_style_frames_and_state_gating(t)
	)
	t.run_case("baku_combat_crit_readonly_screen_choreography", func() -> void:
		_test_crit_screen_choreography(t)
	)
	t.run_case("baku_combat_crit_cleanup_and_cache", func() -> void:
		_test_crit_cleanup_and_cache(t)
	)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _make_test_sheet() -> Texture2D:
	var cell: Vector2 = CombatantRig.COMBAT_ANIM_CELL_SIZE
	var width: int = int(cell.x) * CombatantRig.COMBAT_ANIM_FRAMES
	var height: int = int(cell.y)
	var img: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for i: int in range(CombatantRig.COMBAT_ANIM_FRAMES):
		var hue: float = float(i) / float(CombatantRig.COMBAT_ANIM_FRAMES)
		img.fill_rect(Rect2(float(i) * cell.x, 0.0, cell.x, cell.y), Color.from_hsv(hue, 0.6, 0.8, 0.5))
	return ImageTexture.create_from_image(img)


func _make_style_loadable(style: String) -> void:
	# Prefer the real imported strip; otherwise inject an in-memory contract-shaped sheet.
	var path: String = CombatantRig.combat_anim_path(style)
	if CombatantRig._combat_anim_cache.has(path):
		var cached: Variant = CombatantRig._combat_anim_cache[path]
		if cached is Texture2D:
			return
	else:
		var real_tex: Texture2D = CombatantRig.load_combat_anim_sheet(style)
		if real_tex != null:
			return
	CombatantRig._combat_anim_cache[path] = _make_test_sheet()


func _force_style_miss(style: String) -> void:
	CombatantRig._combat_anim_cache[CombatantRig.combat_anim_path(style)] = null


func _inject_style_sheet(style: String, sheet: Texture2D = null) -> Texture2D:
	var tex: Texture2D = sheet if sheet != null else _make_test_sheet()
	CombatantRig._combat_anim_cache[CombatantRig.combat_anim_path(style)] = tex
	return tex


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


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + mod data packs should load without errors")
	return reg


func _make_duel_events(p_atk_id: String, p_def_id: String, p_hp_atk: int, p_hp_def: int) -> Array[Dictionary]:
	return [
		{
			"type": "combat_started",
			"attacker_id": p_atk_id,
			"defender_id": p_def_id,
			"distance": 1,
			"attacker_hp_before": p_hp_atk,
			"defender_hp_before": p_hp_def,
			"attacker_weapon_id": "iron_sword",
			"defender_weapon_id": "iron_axe",
			"attacker_triangle": 0,
			"defender_triangle": 1,
			"attacker_effective": false,
			"defender_effective": false,
		},
		{
			"type": "combat_strike",
			"attacker_id": p_atk_id,
			"defender_id": p_def_id,
			"weapon_id": "iron_sword",
			"hit": true,
			"crit": false,
			"damage": 8,
			"base_damage": 8,
			"hit_chance": 92,
			"crit_chance": 5,
			"target_hp_before": p_hp_def,
			"target_hp_after": maxi(0, p_hp_def - 8),
		},
		{
			"type": "combat_ended",
			"attacker_id": p_atk_id,
			"defender_id": p_def_id,
		},
	]


# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------

func _test_constants_and_aliases(t: TestContext) -> void:
	t.assert_eq(CombatantRig.COMBAT_ANIM_DIR, "res://assets/animations/combat/", "Combat anim dir contract")
	t.assert_eq(CombatantRig.COMBAT_ANIM_STYLES.size(), 6, "Six combat anim styles")
	for style: String in EXPECTED_STYLES:
		t.assert_true(CombatantRig.COMBAT_ANIM_STYLES.has(style), "COMBAT_ANIM_STYLES contains '%s'" % style)
		var path: String = CombatantRig.combat_anim_path(style)
		t.assert_eq(path, "res://assets/animations/combat/%s.png" % style, "Sheet path for '%s'" % style)
	t.assert_eq(CombatantRig.COMBAT_ANIM_FRAMES, 8, "Eight frames per strip")
	t.assert_eq(CombatantRig.COMBAT_ANIM_CELL_SIZE, Vector2(320.0, 320.0), "320x320 cells")
	t.assert_eq(CombatantRig.COMBAT_ANIM_CELL_FEET_ANCHOR, Vector2(160.0, 288.0), "Feet anchor constant")
	t.assert_gt(CombatantRig.COMBAT_ANIM_DRAW_SCALE, 0.0, "Draw scale tuning positive")

	# Cell-space feet anchor maps onto local rig origin (0, 0) before origin transform.
	var draw_rect: Rect2 = CombatantRig.flipbook_draw_rect()
	var anchor: Vector2 = CombatantRig.COMBAT_ANIM_CELL_FEET_ANCHOR * CombatantRig.COMBAT_ANIM_DRAW_SCALE
	t.assert_eq(draw_rect.position + anchor, CombatantRig.COMBAT_ANIM_DRAW_OFFSET, "Feet anchor maps to local rig origin")
	t.assert_eq(draw_rect.size, CombatantRig.COMBAT_ANIM_CELL_SIZE * CombatantRig.COMBAT_ANIM_DRAW_SCALE, "Draw rect preserves cell size")
	var first_src: Rect2 = CombatantRig.flipbook_source_rect(0)
	var last_src: Rect2 = CombatantRig.flipbook_source_rect(CombatantRig.COMBAT_ANIM_FRAMES - 1)
	t.assert_eq(first_src, Rect2(0.0, 0.0, 320.0, 320.0), "Frame 0 source cell")
	t.assert_eq(last_src, Rect2(2240.0, 0.0, 320.0, 320.0), "Frame 7 source cell")
	t.assert_eq(last_src.end.x, 2560.0, "Last cell ends at 2560px strip width")

	# Aliases normalize sensibly; unknown/empty returns "".
	var aliases: Dictionary = {
		"slash": "slash", "SWORD": "slash", " blade ": "slash",
		"thrust": "thrust", "lance": "thrust", "spear": "thrust",
		"heavy": "heavy", "axe": "heavy", "hammer": "heavy",
		"claw": "claw", "claws": "claw",
		"bow_release": "bow_release", "bow": "bow_release", "arrow": "bow_release",
		"cast": "cast", "magic": "cast", "spell": "cast", "tome": "cast",
		"": "", "unknown_style": "", "dodge": "",
	}
	for raw: String in aliases.keys():
		t.assert_eq(
			CombatantRig.normalize_combat_anim_style(raw),
			String(aliases[raw]),
			"Style alias '%s' normalization" % raw
		)
	t.assert_eq(CombatantRig.combat_anim_path("not_a_style"), "", "Unknown style has no sheet path")


func _test_style_resolution(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	for style: String in EXPECTED_STYLES:
		_make_style_loadable(style)
		t.assert_true(CombatantRig.has_combat_anim_style(style), "Style '%s' should be loadable (real or injected)" % style)

	var rig: CombatantRig = CombatantRig.new()
	rig.weapon_visual = "sword"

	# Explicit style opts resolve for every style during attack.
	for style: String in EXPECTED_STYLES:
		rig.set_state("attack", 0.4, {"style": style, "phase": 0.5})
		t.assert_eq(rig.get_active_flipbook_style(), style, "Attack explicit style '%s' active" % style)
		t.assert_not_null(rig.get_active_flipbook_sheet(), "Attack style '%s' has active sheet" % style)

	# Cast state with cast style / defaults.
	rig.set_state("cast", 0.4, {"style": "cast"})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "Cast state activates cast flipbook")
	rig.set_state("cast", 0.4, {})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "Cast state default resolves cast")

	# Aliases in opts map to canonical sheets.
	rig.set_state("attack", 0.4, {"style": "bow"})
	t.assert_eq(rig.get_active_flipbook_style(), "bow_release", "bow alias -> bow_release")
	rig.set_state("attack", 0.4, {"style": "magic"})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "magic alias -> cast")
	rig.set_state("attack", 0.4, {"style": "spell"})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "spell alias -> cast")

	# Default style from weapon visual when opts omit style during attack.
	var weapon_defaults: Dictionary = {
		"sword": "slash",
		"lance": "thrust",
		"axe": "heavy",
		"recurve_bow": "bow_release",
		"arcane_staff": "cast",
		"claw": "claw",
	}
	for visual: String in weapon_defaults.keys():
		rig.weapon_visual = visual
		rig.set_state("attack", 0.3, {})
		t.assert_eq(
			rig.get_active_flipbook_style(),
			String(weapon_defaults[visual]),
			"Attack default style for weapon visual '%s'" % visual
		)

	# Unknown explicit style gracefully falls back to the weapon/state default.
	rig.weapon_visual = "sword"
	rig.set_state("attack", 0.3, {"style": "definitely_unknown"})
	t.assert_eq(rig.get_active_flipbook_style(), "slash", "Unknown explicit style falls back to default")

	rig.free()
	CombatantRig.clear_combat_anim_cache()


func _test_cache_behavior(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	t.assert_true(CombatantRig._combat_anim_cache.is_empty(), "Cache empty after clear")

	t.assert_null(CombatantRig.load_combat_anim_sheet("not_a_real_style"), "Invalid style loads null")
	t.assert_false(CombatantRig.has_combat_anim_style("not_a_real_style"), "Invalid style has false")
	t.assert_true(CombatantRig._combat_anim_cache.is_empty(), "Invalid style does not pollute cache")

	for style: String in EXPECTED_STYLES:
		var path: String = CombatantRig.combat_anim_path(style)
		t.assert_false(CombatantRig._combat_anim_cache.has(path), "Cache clean for '%s' before load" % style)
		var loaded: Texture2D = CombatantRig.load_combat_anim_sheet(style)
		t.assert_true(CombatantRig._combat_anim_cache.has(path), "Load caches result (including null miss) for '%s'" % style)
		var loaded_again: Texture2D = CombatantRig.load_combat_anim_sheet(style)
		if loaded != null:
			t.assert_not_null(loaded_again, "Cached hit returns texture for '%s'" % style)
			t.assert_eq(loaded_again, loaded, "Cached hit returns same texture instance for '%s'" % style)
		else:
			t.assert_null(loaded_again, "Cached null miss stays null for '%s'" % style)

		# Force a confirmed miss even after real assets import; null miss is cached until clear.
		_force_style_miss(style)
		t.assert_null(CombatantRig.load_combat_anim_sheet(style), "Forced null miss returns null for '%s'" % style)
		t.assert_false(CombatantRig.has_combat_anim_style(style), "Forced null miss reports absent for '%s'" % style)
		t.assert_true(CombatantRig._combat_anim_cache.has(path), "Forced null miss is cached for '%s'" % style)

	# Injecting a texture into cache acts as a cache hit without touching disk.
	var tex: Texture2D = _make_test_sheet()
	CombatantRig._combat_anim_cache[CombatantRig.combat_anim_path("slash")] = tex
	t.assert_eq(CombatantRig.load_combat_anim_sheet("slash"), tex, "Injected cache hit returns texture")
	t.assert_true(CombatantRig.has_combat_anim_style("slash"), "Injected cache hit reports present")

	var slash_asset_expected: bool = ResourceLoader.exists(CombatantRig.combat_anim_path("slash"))
	CombatantRig.clear_combat_anim_cache()
	t.assert_true(CombatantRig._combat_anim_cache.is_empty(), "clear_combat_anim_cache empties all entries")
	var reloaded_slash: Texture2D = CombatantRig.load_combat_anim_sheet("slash")
	if slash_asset_expected:
		t.assert_not_null(reloaded_slash, "Imported slash strip loads after clear")
		t.assert_true(CombatantRig.has_combat_anim_style("slash"), "Imported slash strip reports present after clear")
	else:
		t.assert_null(reloaded_slash, "Missing slash strip loads null after clear")
		t.assert_false(CombatantRig.has_combat_anim_style("slash"), "Missing slash strip reports absent after clear")
	CombatantRig.clear_combat_anim_cache()


func _test_procedural_fallback(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	_force_style_miss("slash")
	_force_style_miss("cast")
	_force_style_miss("crit_slash")
	_force_style_miss("crit_cast")

	var rig: CombatantRig = CombatantRig.new()
	_mount_control(rig, t)

	rig.set_state("attack", 0.3, {"style": "slash", "phase": 0.5, "crit": true})
	t.assert_eq(rig.get_active_flipbook_style(), "", "Absent sheet deactivates flipbook during attack")
	t.assert_null(rig.get_active_flipbook_sheet(), "Absent sheet returns null sheet")
	var snap: Dictionary = rig.get_pose_snapshot()
	t.assert_eq(String(snap.get("state", "")), "attack", "Procedural state still active when sheet absent")
	t.assert_gt(float((snap.get("weapon_trail_points", []) as Array).size()), 2.0, "Procedural trail points still computed on fallback")
	for facing_left: bool in [true, false]:
		rig.set_facing(facing_left)
		rig.notification(CanvasItem.NOTIFICATION_DRAW)

	# Cast fallback path with no sheet also draws procedural body cleanly.
	rig.set_state("cast", 0.3, {"style": "cast", "phase": 0.4})
	t.assert_eq(rig.get_active_flipbook_style(), "", "Absent cast sheet deactivates flipbook")
	rig.notification(CanvasItem.NOTIFICATION_DRAW)

	# Non-strike states never activate flipbook even if sheet is unavailable.
	for state_name: String in ["idle", "windup", "dodge", "hit", "guard", "ko", "victory"]:
		rig.set_state(state_name, 0.2, {"style": "slash"})
		t.assert_eq(rig.get_active_flipbook_style(), "", "State '%s' never selects flipbook" % state_name)
		rig.notification(CanvasItem.NOTIFICATION_DRAW)

	_unmount_control(rig)
	CombatantRig.clear_combat_anim_cache()


func _test_frames_and_clamping(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	for style: String in EXPECTED_STYLES:
		_make_style_loadable(style)

	# Static frame mapping covers 0..7 monotonically and clamps out-of-range phases.
	t.assert_eq(CombatantRig.frame_index_for_phase(-2.0), 0, "Negative phase clamps to frame 0")
	t.assert_eq(CombatantRig.frame_index_for_phase(0.0), 0, "Phase 0 -> frame 0")
	t.assert_eq(CombatantRig.frame_index_for_phase(1.0), 7, "Phase 1 -> frame 7")
	t.assert_eq(CombatantRig.frame_index_for_phase(5.0), 7, "Phase >1 clamps to frame 7")
	var prev_frame: int = -1
	for step: int in range(41):
		var phase: float = float(step) / 40.0
		var frame: int = CombatantRig.frame_index_for_phase(phase)
		t.assert_true(frame >= 0 and frame < CombatantRig.COMBAT_ANIM_FRAMES, "Frame in range at phase %.3f" % phase)
		t.assert_true(frame >= prev_frame, "Frame monotonic at phase %.3f" % phase)
		prev_frame = frame
	t.assert_eq(prev_frame, 7, "Monotonic sweep ends at frame 7")

	var rig: CombatantRig = CombatantRig.new()
	for style: String in EXPECTED_STYLES:
		rig.set_state("attack", 0.8, {"style": style})
		var last_frame: int = -1
		var saw_first: bool = false
		var saw_last: bool = false
		for step: int in range(81):
			var phase: float = float(step) / 80.0
			rig._phase = phase
			t.assert_eq(rig.get_active_flipbook_style(), style, "Active style '%s' over phase sweep" % style)
			var frame: int = rig.get_active_flipbook_frame()
			if step == 0:
				t.assert_eq(frame, 0, "Frame 0 at phase 0 for '%s'" % style)
				saw_first = frame == 0
			if step == 80:
				t.assert_eq(frame, 7, "Frame 7 at phase 1 for '%s'" % style)
				saw_last = frame == 7
			t.assert_true(frame >= last_frame, "Frame index monotonic for '%s' at phase %.3f" % [style, phase])
			last_frame = frame
		t.assert_true(saw_first and saw_last, "Sweep covered first and last frame for '%s'" % style)

	# set_state phase option clamps to 0..1 and advances monotonically to idle at end.
	rig.set_state("attack", 0.4, {"style": "heavy", "phase": 2.5})
	t.assert_true(absf(rig._phase - 1.0) < 0.0001, "set_state phase >1 clamps to 1.0")
	t.assert_eq(rig.get_active_flipbook_frame(), 7, "Clamped phase 1 yields frame 7")
	rig.set_state("attack", 0.4, {"style": "heavy", "phase": -3.0})
	t.assert_true(absf(rig._phase - 0.0) < 0.0001, "set_state phase <0 clamps to 0.0")
	t.assert_eq(rig.get_active_flipbook_frame(), 0, "Clamped phase 0 yields frame 0")

	rig.set_state("attack", 0.4, {"style": "heavy"})
	var prev_advance_frame: int = rig.get_active_flipbook_frame()
	for i: int in range(10):
		rig.advance(0.025)
		if rig.get_state() == "attack":
			var f: int = rig.get_active_flipbook_frame()
			t.assert_true(f >= prev_advance_frame, "advance frame monotonic")
			prev_advance_frame = f
	t.assert_eq(rig.get_state(), "attack", "Still in attack before duration")
	t.assert_true(rig.get_active_flipbook_frame() >= prev_advance_frame, "Advanced frame not regressed")
	rig.advance(0.2)
	t.assert_eq(rig.get_state(), "idle", "Attack finishes to idle after duration")
	t.assert_eq(rig.get_active_flipbook_style(), "", "Flipbook clears after duration expiry")

	rig.free()
	CombatantRig.clear_combat_anim_cache()


func _test_state_transitions(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	_make_style_loadable("slash")
	_make_style_loadable("heavy")
	_make_style_loadable("cast")

	var rig: CombatantRig = CombatantRig.new()
	rig.set_state("attack", 0.2, {"style": "slash", "phase": 0.9})
	t.assert_eq(rig.get_active_flipbook_style(), "slash", "Attack starts flipbook active")
	rig.advance(0.15)
	t.assert_eq(rig.get_state(), "idle", "Attack expires to idle")
	t.assert_eq(rig.get_active_flipbook_style(), "", "Expiry to idle clears flipbook selection")
	t.assert_true(rig._opts.is_empty(), "Expiry clears style opts")

	rig.set_state("attack", 0.3, {"style": "heavy"})
	t.assert_eq(rig.get_active_flipbook_style(), "heavy", "Attack heavy active")
	rig.set_state("idle", 0.1)
	t.assert_eq(rig.get_active_flipbook_style(), "", "Explicit idle clears flipbook selection")

	rig.set_state("cast", 0.3, {"style": "cast"})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "Cast active")
	rig.set_state("idle", 0.1)
	t.assert_eq(rig.get_active_flipbook_style(), "", "Cast -> idle clears flipbook selection")

	rig.set_state("attack", 0.3, {"style": "slash"})
	rig.reset_pose()
	t.assert_eq(rig.get_active_flipbook_style(), "", "reset_pose clears flipbook selection")
	t.assert_true(rig._opts.is_empty(), "reset_pose clears opts")

	# Non-strike transitional states never select a sheet even when opts carry a style.
	for state_name: String in ["windup", "dodge", "hit", "guard", "ko", "victory"]:
		rig.set_state(state_name, 0.2, {"style": "slash"})
		t.assert_eq(rig.get_active_flipbook_style(), "", "State '%s' has no active flipbook" % state_name)
		t.assert_null(rig.get_active_flipbook_sheet(), "State '%s' has no sheet" % state_name)

	rig.free()
	CombatantRig.clear_combat_anim_cache()


func _test_facing_draw_and_copy(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	_make_style_loadable("thrust")
	# Deterministic crit fallback: crit_thrust absent even if real crit strips import later.
	_force_style_miss("crit_thrust")

	var left_rig: CombatantRig = CombatantRig.new()
	_mount_control(left_rig, t)
	left_rig.set_facing(true)
	left_rig.set_state("attack", 0.3, {"style": "thrust", "phase": 0.5, "crit": true})
	left_rig.trigger_flash(0.1, Color(1.0, 0.7, 0.5))
	left_rig.set_visual_tint(Color(1.2, 1.0, 0.9, 1.0))
	t.assert_eq(left_rig.get_active_flipbook_style(), "thrust", "Left rig flipbook active")
	t.assert_true(left_rig.facing_sign > 0.0, "Left rig faces right")
	t.assert_ne(left_rig.modulate, Color.WHITE, "Flash/tint still drives Control.modulate for flipbook")
	left_rig.notification(CanvasItem.NOTIFICATION_DRAW)
	var snap_after_draw: Dictionary = left_rig.get_pose_snapshot()
	t.assert_eq(String(snap_after_draw.get("state", "")), "attack", "Flipbook draw does not mutate state")
	t.assert_eq(left_rig.get_state(), "attack", "Draw keeps rig state")

	var right_rig: CombatantRig = CombatantRig.new()
	_mount_control(right_rig, t)
	right_rig.set_facing(false)
	right_rig.set_state("attack", 0.3, {"style": "thrust", "phase": 0.5})
	t.assert_true(right_rig.facing_sign < 0.0, "Right rig mirrors to face left")
	t.assert_eq(right_rig.get_active_flipbook_style(), "thrust", "Right rig flipbook active")
	right_rig.notification(CanvasItem.NOTIFICATION_DRAW)
	t.assert_eq(right_rig.get_state(), "attack", "Mirrored draw keeps rig state")

	# Afterimage/ghost copy carries state/phase/opts and therefore active flipbook style.
	var ghost: CombatantRig = CombatantRig.new()
	ghost.copy_appearance_from(left_rig)
	t.assert_eq(ghost._state, left_rig._state, "Ghost copies state")
	t.assert_eq(ghost._phase, left_rig._phase, "Ghost copies phase")
	t.assert_eq(String(ghost._opts.get("style", "")), "thrust", "Ghost copies style opts")
	t.assert_eq(ghost.facing_sign, left_rig.facing_sign, "Ghost copies facing")
	t.assert_eq(ghost.get_active_flipbook_style(), "thrust", "Ghost resolves same active flipbook style")
	t.assert_eq(ghost.get_active_flipbook_frame(), left_rig.get_active_flipbook_frame(), "Ghost matches frame")
	t.assert_not_null(ghost.modulate, "Ghost modulate valid")
	_mount_control(ghost, t)
	ghost.notification(CanvasItem.NOTIFICATION_DRAW)
	t.assert_eq(ghost.get_state(), "attack", "Ghost draw safe with flipbook")

	# Missing sheet still draws mirrored without error.
	CombatantRig.clear_combat_anim_cache()
	_force_style_miss("thrust")
	_force_style_miss("crit_thrust")
	t.assert_eq(left_rig.get_active_flipbook_style(), "", "Cleared/missed cache falls back to procedural")
	left_rig.notification(CanvasItem.NOTIFICATION_DRAW)
	right_rig.notification(CanvasItem.NOTIFICATION_DRAW)
	t.assert_eq(left_rig.get_state(), "attack", "Fallback mirrored draw keeps state")

	_unmount_control(ghost)
	_unmount_control(left_rig)
	_unmount_control(right_rig)
	CombatantRig.clear_combat_anim_cache()


func _test_screen_opts_and_readonly(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	_make_style_loadable("slash")
	_make_style_loadable("cast")

	# Attack style resolution maps all six flipbook styles from weapon inputs.
	t.assert_eq(CombatAnimationScreen._resolve_attack_style("iron_sword", null, false, false), "slash", "Sword resolves slash")
	t.assert_eq(CombatAnimationScreen._resolve_attack_style("iron_lance", null, false, false), "thrust", "Lance resolves thrust")
	t.assert_eq(CombatAnimationScreen._resolve_attack_style("iron_axe", null, false, false), "heavy", "Axe resolves heavy")
	t.assert_eq(CombatAnimationScreen._resolve_attack_style("iron_bow", null, false, false), "bow_release", "Bow resolves bow_release")
	t.assert_eq(CombatAnimationScreen._resolve_attack_style("fire_tome", null, true, true), "cast", "Magic resolves cast")
	t.assert_eq(CombatAnimationScreen._resolve_attack_style("claw", null, false, false), "claw", "Claw resolves claw")

	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 exists on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 exists on demo_skirmish")
	if p1 == null or e1 == null:
		CombatantRig.clear_combat_anim_cache()
		return
	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var events: Array[Dictionary] = _make_duel_events("player_1", "enemy_1", p1.hp, e1.hp)

	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_mount_control(screen, t)
	screen._reset_combat_state()
	t.assert_true(screen._prepare_duel_stage(events, state), "Duel stage prepares read-only")
	t.assert_not_null(screen._left_rig, "Left rig exists")
	t.assert_not_null(screen._right_rig, "Right rig exists")
	if screen._left_rig != null:
		# Screen helper forwards style opts into rig set_state for strike states.
		screen._set_rig_state(screen._left_rig, "attack", 0.3, {"style": "slash", "crit": false})
		t.assert_eq(screen._left_rig.get_active_flipbook_style(), "slash", "Screen _set_rig_state forwards slash style opt")
		screen._set_rig_state(screen._left_rig, "cast", 0.3, {"style": "cast"})
		t.assert_eq(screen._left_rig.get_active_flipbook_style(), "cast", "Screen _set_rig_state forwards cast style opt")
		screen._set_rig_state(screen._left_rig, "idle", 0.1)
		t.assert_eq(screen._left_rig.get_active_flipbook_style(), "", "Screen idle clears flipbook selection")

		# Dodge afterimage ghost copies strike rig opts/style and cleans up on reset.
		screen._set_rig_state(screen._left_rig, "attack", 0.3, {"style": "slash"})
		screen._spawn_dodge_afterimage(true, Vector2(12.0, 0.0))
		t.assert_eq(screen._dodge_afterimages.size(), 1, "Rig afterimage spawned")
		if screen._dodge_afterimages.size() > 0:
			var ghost_rig: CombatantRig = screen._dodge_afterimages[0].get("rig", null) as CombatantRig
			t.assert_not_null(ghost_rig, "Afterimage rig valid")
			if ghost_rig != null:
				t.assert_eq(ghost_rig.get_active_flipbook_style(), "slash", "Afterimage carries active flipbook style")
		screen._reset_combat_state()
		t.assert_eq(screen._dodge_afterimages.size(), 0, "Reset cleans afterimage ghosts")
		t.assert_eq(screen._left_rig.get_active_flipbook_style(), "", "Reset clears strike flipbook selection")

	# Verify actual strike choreography forwards style opts for melee attack and cast/ranged.
	var original_left_rig: CombatantRig = screen._left_rig
	var scene_tree: SceneTree = Engine.get_main_loop() as SceneTree
	if scene_tree != null and scene_tree.root != null and screen.get_parent() == scene_tree.root:
		scene_tree.root.remove_child(screen)

	var rec_melee: RecordingRig = RecordingRig.new()
	rec_melee.configure(p1, reg, true)
	screen._left_rig = rec_melee
	screen._animate_melee_strike(true, false, 1.0, true, false, false, 8, e1.hp, maxi(0, e1.hp - 8), null, "heavy")
	t.assert_true(rec_melee.has_recorded_state("windup", "heavy"), "Melee windup set_state carries style opts")
	t.assert_true(rec_melee.has_recorded_state("attack", "heavy"), "Melee attack set_state carries style opts")

	var rec_cast: RecordingRig = RecordingRig.new()
	rec_cast.configure(p1, reg, true)
	screen._left_rig = rec_cast
	screen._animate_ranged_strike(
		true, false, 1.0, "fire_tome", "tome", true, true, false, false,
		8, e1.hp, maxi(0, e1.hp - 8), null, "cast"
	)
	t.assert_true(rec_cast.has_recorded_state("cast", "cast"), "Cast windup set_state carries cast style opt")
	t.assert_true(rec_cast.has_recorded_state("attack", "cast"), "Magical release attack set_state carries cast style opt")

	var rec_bow: RecordingRig = RecordingRig.new()
	rec_bow.configure(p1, reg, true)
	screen._left_rig = rec_bow
	screen._animate_ranged_strike(
		true, false, 1.0, "iron_bow", "bow", false, true, false, false,
		8, e1.hp, maxi(0, e1.hp - 8), null, "bow_release"
	)
	t.assert_true(rec_bow.has_recorded_state("windup", "bow_release"), "Bow windup set_state carries bow_release opt")
	t.assert_true(rec_bow.has_recorded_state("attack", "bow_release"), "Bow release set_state carries bow_release opt")

	screen._left_rig = original_left_rig
	rec_melee.free()
	rec_cast.free()
	rec_bow.free()

	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		before_snapshot,
		"CombatantRig flipbook + CombatAnimationScreen must never mutate BattleState"
	)
	screen._reset_combat_state()
	_unmount_control(screen)
	CombatantRig.clear_combat_anim_cache()


func _test_cleanup(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	_make_style_loadable("slash")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	for style: String in EXPECTED_STYLES:
		_make_style_loadable(style)
		var rig: CombatantRig = CombatantRig.new()
		_mount_control(rig, t)
		rig.set_state("attack", 0.2, {"style": style, "phase": 0.6})
		rig.notification(CanvasItem.NOTIFICATION_DRAW)
		rig.advance(0.25)
		t.assert_eq(rig.get_state(), "idle", "Rig '%s' returns idle" % style)
		t.assert_eq(rig.get_active_flipbook_style(), "", "Rig '%s' flipbook clears on idle" % style)
		_unmount_control(rig)
		t.assert_false(is_instance_valid(rig), "Rig '%s' frees cleanly" % style)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Flipbook rig create/draw/free leaves zero orphan nodes")

	CombatantRig.clear_combat_anim_cache()
	t.assert_true(CombatantRig._combat_anim_cache.is_empty(), "Cache empty after cleanup")
	t.assert_eq(CombatantRig.load_combat_anim_sheet("slash") != null, ResourceLoader.exists(CombatantRig.combat_anim_path("slash")), "Post-cleanup load reflects actual asset presence")
	CombatantRig.clear_combat_anim_cache()


func _test_crit_aliases_paths_and_cache(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	# Base list stays the six normal styles; crit strips are additive specialized styles.
	t.assert_eq(CombatantRig.COMBAT_ANIM_STYLES.size(), 6, "COMBAT_ANIM_STYLES remains six base styles")
	for base: String in EXPECTED_STYLES:
		var crit_style: String = "crit_%s" % base
		t.assert_false(CombatantRig.COMBAT_ANIM_STYLES.has(crit_style), "Base styles exclude '%s'" % crit_style)
		t.assert_eq(CombatantRig.crit_style_for(base), crit_style, "crit_style_for('%s')" % base)
		t.assert_eq(CombatantRig.crit_base_style_for(crit_style), base, "crit_base_style_for('%s')" % crit_style)
		t.assert_eq(
			CombatantRig.combat_anim_path(crit_style),
			"res://assets/animations/combat/%s.png" % crit_style,
			"Crit sheet path for '%s'" % crit_style
		)

	var crit_aliases: Dictionary = {
		"crit_slash": "crit_slash",
		"crit_sword": "crit_slash",
		"crit slash": "crit_slash",
		" CRIT_BLADE ": "crit_slash",
		"crit_thrust": "crit_thrust",
		"crit_lance": "crit_thrust",
		"crit_spear": "crit_thrust",
		"crit_heavy": "crit_heavy",
		"crit_axe": "crit_heavy",
		"crit_hammer": "crit_heavy",
		"crit_claw": "crit_claw",
		"crit_claws": "crit_claw",
		"crit_bite": "crit_claw",
		"crit_bow_release": "crit_bow_release",
		"crit_bow": "crit_bow_release",
		"crit_arrow": "crit_bow_release",
		"crit_cast": "crit_cast",
		"crit_magic": "crit_cast",
		"crit_spell": "crit_cast",
		"crit_tome": "crit_cast",
		"crit_unknown": "",
		"crit_": "",
		"crit": "",
		"crit_dodge": "",
	}
	for raw: String in crit_aliases.keys():
		t.assert_eq(
			CombatantRig.normalize_combat_anim_style(raw),
			String(crit_aliases[raw]),
			"Crit style alias '%s' normalization" % raw
		)
	t.assert_eq(CombatantRig.crit_style_for("sword"), "crit_slash", "crit_style_for normal alias")
	t.assert_eq(CombatantRig.crit_style_for("crit_bow"), "crit_bow_release", "crit_style_for accepts crit alias")
	t.assert_eq(CombatantRig.crit_style_for("unknown_style"), "", "crit_style_for unknown is empty")
	t.assert_eq(CombatantRig.crit_base_style_for("magic"), "cast", "crit_base_style_for normal alias")
	t.assert_eq(CombatantRig.crit_base_style_for("crit_magic"), "cast", "crit_base_style_for crit alias")
	t.assert_eq(CombatantRig.crit_base_style_for("unknown_style"), "", "crit_base_style_for unknown is empty")
	t.assert_eq(CombatantRig.combat_anim_path("crit_unknown"), "", "Unknown crit style has no sheet path")

	# Crit sheet cache hit/miss contract mirrors base strips.
	var crit_path: String = CombatantRig.combat_anim_path("crit_slash")
	t.assert_false(CombatantRig._combat_anim_cache.has(crit_path), "Crit cache clean before load")
	var loaded: Texture2D = CombatantRig.load_combat_anim_sheet("crit_slash")
	t.assert_true(CombatantRig._combat_anim_cache.has(crit_path), "Crit load caches result (including null miss)")
	var loaded_again: Texture2D = CombatantRig.load_combat_anim_sheet("crit_sword")
	if loaded != null:
		t.assert_not_null(loaded_again, "Cached crit hit returns texture via alias")
		t.assert_eq(loaded_again, loaded, "Cached crit hit returns same texture instance")
	else:
		t.assert_null(loaded_again, "Cached crit null miss stays null via alias")

	_force_style_miss("crit_slash")
	t.assert_null(CombatantRig.load_combat_anim_sheet("crit_slash"), "Forced crit miss returns null")
	t.assert_false(CombatantRig.has_combat_anim_style("crit_slash"), "Forced crit miss reports absent")
	t.assert_true(CombatantRig._combat_anim_cache.has(crit_path), "Forced crit null miss is cached")

	var fake: Texture2D = _make_test_sheet()
	CombatantRig._combat_anim_cache[crit_path] = fake
	t.assert_eq(CombatantRig.load_combat_anim_sheet("crit_slash"), fake, "Injected crit cache hit returns texture")
	t.assert_eq(CombatantRig.load_combat_anim_sheet("crit sword"), fake, "Injected crit cache hit via alias")
	t.assert_true(CombatantRig.has_combat_anim_style("crit slash"), "Injected crit cache hit reports present")

	var crit_asset_expected: bool = ResourceLoader.exists(crit_path)
	CombatantRig.clear_combat_anim_cache()
	t.assert_true(CombatantRig._combat_anim_cache.is_empty(), "Crit cache emptied by clear")
	var reloaded: Texture2D = CombatantRig.load_combat_anim_sheet("crit_slash")
	if crit_asset_expected:
		t.assert_not_null(reloaded, "Imported crit strip loads after clear")
	else:
		t.assert_null(reloaded, "Missing/unimported crit strip loads null after clear")
	t.assert_eq(reloaded != null, crit_asset_expected, "Post-clear crit load reflects actual asset presence")
	CombatantRig.clear_combat_anim_cache()


func _test_crit_activation_and_fallback(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	var base_sheets: Dictionary = {}
	var crit_sheets: Dictionary = {}
	for base: String in EXPECTED_STYLES:
		base_sheets[base] = _inject_style_sheet(base)
		crit_sheets[base] = _inject_style_sheet(CombatantRig.crit_style_for(base))

	var rig: CombatantRig = CombatantRig.new()

	# Non-crit attacks never select crit strips even when both sets exist.
	for base: String in EXPECTED_STYLES:
		rig.set_state("attack", 0.4, {"style": base})
		t.assert_eq(rig.get_active_flipbook_style(), base, "Non-crit attack keeps base style '%s'" % base)
		t.assert_eq(rig.get_active_flipbook_sheet(), base_sheets[base], "Non-crit sheet is base sheet '%s'" % base)
		rig.set_state("attack", 0.4, {"style": base, "crit": false})
		t.assert_eq(rig.get_active_flipbook_style(), base, "Explicit crit:false keeps base style '%s'" % base)

	# opts.crit true selects crit_<base> for every explicit base style during strikes.
	for base: String in EXPECTED_STYLES:
		rig.set_state("attack", 0.4, {"style": base, "crit": true})
		t.assert_eq(rig.get_active_flipbook_style(), CombatantRig.crit_style_for(base), "Crit attack selects crit_%s" % base)
		t.assert_eq(rig.get_active_flipbook_sheet(), crit_sheets[base], "Crit attack uses crit_%s sheet" % base)

	# Cast state defaults to cast and honors crit opt.
	rig.set_state("cast", 0.4, {"crit": true})
	t.assert_eq(rig.get_active_flipbook_style(), "crit_cast", "Crit cast default activates crit_cast")
	t.assert_eq(rig.get_active_flipbook_sheet(), crit_sheets["cast"], "Crit cast uses crit_cast sheet")
	rig.set_state("cast", 0.4, {"style": "cast", "crit": false})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "Non-crit cast stays cast")

	# Weapon-derived default styles also map to crit variants when crit is set.
	var weapon_crit_defaults: Dictionary = {
		"sword": "crit_slash",
		"lance": "crit_thrust",
		"axe": "crit_heavy",
		"recurve_bow": "crit_bow_release",
		"arcane_staff": "crit_cast",
		"claw": "crit_claw",
	}
	for visual: String in weapon_crit_defaults.keys():
		rig.weapon_visual = visual
		rig.set_state("attack", 0.3, {"crit": true})
		t.assert_eq(
			rig.get_active_flipbook_style(),
			String(weapon_crit_defaults[visual]),
			"Crit default style for weapon visual '%s'" % visual
		)
		rig.set_state("attack", 0.3, {})
		t.assert_eq(
			rig.get_active_flipbook_style(),
			CombatantRig.crit_base_style_for(String(weapon_crit_defaults[visual])),
			"Non-crit default style for weapon visual '%s'" % visual
		)

	# Missing/unimported crit strip falls back to the normal base strip.
	rig.weapon_visual = "sword"
	for base: String in EXPECTED_STYLES:
		_force_style_miss(CombatantRig.crit_style_for(base))
		rig.set_state("attack", 0.4, {"style": base, "crit": true})
		t.assert_eq(rig.get_active_flipbook_style(), base, "Missing crit '%s' falls back to base" % base)
		t.assert_eq(rig.get_active_flipbook_sheet(), base_sheets[base], "Missing crit '%s' uses base sheet" % base)
	rig.set_state("cast", 0.4, {"crit": true})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "Missing crit_cast falls back to cast")

	# Explicit opts.style crit_* is treated as crit selection even without opts.crit.
	rig.set_state("attack", 0.4, {"style": "crit_sword"})
	t.assert_eq(rig.get_active_flipbook_style(), "slash", "Explicit crit_sword falls back to slash when crit missing")
	rig.set_state("cast", 0.4, {"style": "crit_magic", "crit": false})
	t.assert_eq(rig.get_active_flipbook_style(), "cast", "Explicit crit_magic falls back to cast when crit missing")

	# Both crit and base missing -> procedural fallback.
	_force_style_miss("slash")
	rig.set_state("attack", 0.4, {"style": "crit_slash", "crit": true})
	t.assert_eq(rig.get_active_flipbook_style(), "", "Missing crit + base deactivates flipbook")
	t.assert_null(rig.get_active_flipbook_sheet(), "Missing crit + base returns null sheet")

	# Non-crit never borrows an available crit strip when the base strip is missing.
	CombatantRig.clear_combat_anim_cache()
	for base: String in EXPECTED_STYLES:
		_force_style_miss(base)
		_inject_style_sheet(CombatantRig.crit_style_for(base))
	for base: String in EXPECTED_STYLES:
		rig.set_state("attack", 0.4, {"style": base})
		t.assert_eq(rig.get_active_flipbook_style(), "", "Non-crit missing base '%s' never uses crit strip" % base)
		rig.set_state("attack", 0.4, {"style": base, "crit": true})
		t.assert_eq(rig.get_active_flipbook_style(), CombatantRig.crit_style_for(base), "Crit still uses crit strip for '%s'" % base)

	rig.free()
	CombatantRig.clear_combat_anim_cache()


func _test_crit_explicit_style_frames_and_state_gating(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	var crit_sheets: Dictionary = {}
	for base: String in EXPECTED_STYLES:
		_inject_style_sheet(base)
		crit_sheets[base] = _inject_style_sheet(CombatantRig.crit_style_for(base))

	var rig: CombatantRig = CombatantRig.new()
	_mount_control(rig, t)

	var explicit_crit_aliases: Dictionary = {
		"crit_slash": "crit_slash",
		"crit_sword": "crit_slash",
		"crit slash": "crit_slash",
		"crit_lance": "crit_thrust",
		"crit_bow": "crit_bow_release",
		"crit_magic": "crit_cast",
		"crit_spell": "crit_cast",
		"crit_tome": "crit_cast",
		"crit_axe": "crit_heavy",
		"crit_claws": "crit_claw",
	}
	for raw: String in explicit_crit_aliases.keys():
		var expected: String = String(explicit_crit_aliases[raw])
		var base: String = CombatantRig.crit_base_style_for(expected)
		rig.set_state("attack", 0.5, {"style": raw, "phase": 0.0})
		t.assert_eq(rig.get_active_flipbook_style(), expected, "Explicit crit style '%s' -> %s" % [raw, expected])
		t.assert_eq(rig.get_active_flipbook_sheet(), crit_sheets[base], "Explicit crit style '%s' sheet" % raw)
		t.assert_eq(rig.get_active_flipbook_frame(), 0, "Explicit crit style '%s' phase 0 frame 0" % raw)
		rig.notification(CanvasItem.NOTIFICATION_DRAW)

	# Frame mapping sweeps the crit sheet identically across phases and supports both facings.
	for base: String in EXPECTED_STYLES:
		var crit_style: String = CombatantRig.crit_style_for(base)
		rig.set_state("attack", 0.8, {"style": crit_style, "crit": true})
		var last_frame: int = -1
		for step: int in range(81):
			var phase: float = float(step) / 80.0
			rig._phase = phase
			t.assert_eq(rig.get_active_flipbook_style(), crit_style, "Crit style '%s' active over sweep" % crit_style)
			t.assert_eq(rig.get_active_flipbook_sheet(), crit_sheets[base], "Crit style '%s' uses crit sheet over sweep" % crit_style)
			var frame: int = rig.get_active_flipbook_frame()
			if step == 0:
				t.assert_eq(frame, 0, "Crit frame 0 at phase 0 for '%s'" % crit_style)
			if step == 80:
				t.assert_eq(frame, 7, "Crit frame 7 at phase 1 for '%s'" % crit_style)
			t.assert_true(frame >= last_frame, "Crit frame index monotonic for '%s' at phase %.3f" % [crit_style, phase])
			last_frame = frame
		for facing_left: bool in [true, false]:
			rig.set_facing(facing_left)
			rig.notification(CanvasItem.NOTIFICATION_DRAW)
		t.assert_eq(rig.get_state(), "attack", "Crit flipbook draw keeps state for '%s'" % crit_style)

	# Phase clamping with explicit crit style.
	rig.set_state("attack", 0.4, {"style": "crit_heavy", "phase": 2.5})
	t.assert_true(absf(rig._phase - 1.0) < 0.0001, "Crit set_state phase >1 clamps to 1.0")
	t.assert_eq(rig.get_active_flipbook_frame(), 7, "Crit clamped phase 1 yields frame 7")
	rig.set_state("attack", 0.4, {"style": "crit_heavy", "phase": -3.0})
	t.assert_true(absf(rig._phase - 0.0) < 0.0001, "Crit set_state phase <0 clamps to 0.0")
	t.assert_eq(rig.get_active_flipbook_frame(), 0, "Crit clamped phase 0 yields frame 0")

	# Crit attack expiry returns to idle and clears crit selection.
	rig.set_state("attack", 0.2, {"style": "crit_slash", "crit": true})
	t.assert_eq(rig.get_active_flipbook_style(), "crit_slash", "Crit attack active before expiry")
	rig.advance(0.25)
	t.assert_eq(rig.get_state(), "idle", "Crit attack expires to idle")
	t.assert_eq(rig.get_active_flipbook_style(), "", "Crit flipbook clears after expiry")
	t.assert_true(rig._opts.is_empty(), "Crit opts cleared on expiry")

	# Non-strike states never activate crit strips even with explicit crit opt/style.
	for state_name: String in ["idle", "windup", "dodge", "hit", "guard", "ko", "victory"]:
		rig.set_state(state_name, 0.2, {"style": "crit_slash", "crit": true})
		t.assert_eq(rig.get_active_flipbook_style(), "", "State '%s' never selects crit flipbook" % state_name)
		t.assert_null(rig.get_active_flipbook_sheet(), "State '%s' has no crit sheet" % state_name)
		rig.notification(CanvasItem.NOTIFICATION_DRAW)

	# Afterimage/ghost copy carries crit opts and crit style selection.
	rig.weapon_visual = "recurve_bow"
	rig.set_state("attack", 0.5, {"style": "crit_bow", "crit": true, "phase": 0.5})
	t.assert_eq(rig.get_active_flipbook_style(), "crit_bow_release", "Crit source rig active")
	var ghost: CombatantRig = CombatantRig.new()
	ghost.copy_appearance_from(rig)
	t.assert_true(bool(ghost._opts.get("crit", false)), "Ghost copies crit opt")
	t.assert_eq(String(ghost._opts.get("style", "")), "crit_bow", "Ghost copies explicit crit style opt")
	t.assert_eq(ghost.get_active_flipbook_style(), "crit_bow_release", "Ghost resolves same crit style")
	t.assert_eq(ghost.get_active_flipbook_sheet(), crit_sheets["bow_release"], "Ghost resolves same crit sheet")
	t.assert_eq(ghost.get_active_flipbook_frame(), rig.get_active_flipbook_frame(), "Ghost matches crit frame")
	_mount_control(ghost, t)
	ghost.notification(CanvasItem.NOTIFICATION_DRAW)
	t.assert_eq(ghost.get_state(), "attack", "Ghost crit draw safe")

	_unmount_control(ghost)
	_unmount_control(rig)
	CombatantRig.clear_combat_anim_cache()


func _test_crit_screen_choreography(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	for base: String in EXPECTED_STYLES:
		_inject_style_sheet(base)
		_inject_style_sheet(CombatantRig.crit_style_for(base))

	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		CombatantRig.clear_combat_anim_cache()
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 exists on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 exists on demo_skirmish")
	if p1 == null or e1 == null:
		CombatantRig.clear_combat_anim_cache()
		return
	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var events: Array[Dictionary] = _make_duel_events("player_1", "enemy_1", p1.hp, e1.hp)

	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_mount_control(screen, t)
	screen._reset_combat_state()
	t.assert_true(screen._prepare_duel_stage(events, state), "Duel stage prepares read-only for crit choreography")
	var original_left_rig: CombatantRig = screen._left_rig
	var scene_tree: SceneTree = Engine.get_main_loop() as SceneTree
	if scene_tree != null and scene_tree.root != null and screen.get_parent() == scene_tree.root:
		scene_tree.root.remove_child(screen)

	# Melee critical strike forwards crit:true on windup + attack.
	var rec_melee: RecordingRig = RecordingRig.new()
	rec_melee.configure(p1, reg, true)
	screen._left_rig = rec_melee
	screen._animate_melee_strike(true, false, 1.0, true, true, false, 8, e1.hp, maxi(0, e1.hp - 8), null, "heavy")
	t.assert_true(rec_melee.has_recorded_crit_state("windup", "heavy", true), "Crit melee windup records crit:true opts")
	t.assert_true(rec_melee.has_recorded_crit_state("attack", "heavy", true), "Crit melee attack records crit:true opts")
	rec_melee.set_state("attack", 0.3, {"style": "heavy", "crit": true})
	t.assert_eq(rec_melee.get_active_flipbook_style(), "crit_heavy", "Crit melee opts resolve crit_heavy sheet")

	# Non-critical melee keeps crit:false and normal style.
	var rec_melee_norm: RecordingRig = RecordingRig.new()
	rec_melee_norm.configure(p1, reg, true)
	screen._left_rig = rec_melee_norm
	screen._animate_melee_strike(true, false, 1.0, true, false, false, 8, e1.hp, maxi(0, e1.hp - 8), null, "slash")
	t.assert_true(rec_melee_norm.has_recorded_crit_state("attack", "slash", false), "Non-crit melee records crit:false opts")
	rec_melee_norm.set_state("attack", 0.3, {"style": "slash", "crit": false})
	t.assert_eq(rec_melee_norm.get_active_flipbook_style(), "slash", "Non-crit melee opts resolve normal slash sheet")

	# Magical cast critical strike forwards crit:true on cast + release attack.
	var rec_cast: RecordingRig = RecordingRig.new()
	rec_cast.configure(p1, reg, true)
	screen._left_rig = rec_cast
	screen._animate_ranged_strike(
		true, false, 1.0, "fire_tome", "tome", true, true, true, false,
		8, e1.hp, maxi(0, e1.hp - 8), null, "cast"
	)
	t.assert_true(rec_cast.has_recorded_crit_state("cast", "cast", true), "Crit cast charge records crit:true opts")
	t.assert_true(rec_cast.has_recorded_crit_state("attack", "cast", true), "Crit magical release records crit:true opts")
	rec_cast.set_state("cast", 0.3, {"style": "cast", "crit": true})
	t.assert_eq(rec_cast.get_active_flipbook_style(), "crit_cast", "Crit cast opts resolve crit_cast sheet")

	# Ranged bow critical strike forwards crit:true on windup + release attack.
	var rec_bow: RecordingRig = RecordingRig.new()
	rec_bow.configure(p1, reg, true)
	screen._left_rig = rec_bow
	screen._animate_ranged_strike(
		true, false, 1.0, "iron_bow", "bow", false, true, true, false,
		8, e1.hp, maxi(0, e1.hp - 8), null, "bow_release"
	)
	t.assert_true(rec_bow.has_recorded_crit_state("windup", "bow_release", true), "Crit bow windup records crit:true opts")
	t.assert_true(rec_bow.has_recorded_crit_state("attack", "bow_release", true), "Crit bow release records crit:true opts")
	rec_bow.set_state("attack", 0.3, {"style": "bow_release", "crit": true})
	t.assert_eq(rec_bow.get_active_flipbook_style(), "crit_bow_release", "Crit bow opts resolve crit_bow_release sheet")

	screen._left_rig = original_left_rig
	rec_melee.free()
	rec_melee_norm.free()
	rec_cast.free()
	rec_bow.free()

	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		before_snapshot,
		"Crit flipbook choreography must never mutate BattleState"
	)
	screen._reset_combat_state()
	_unmount_control(screen)
	CombatantRig.clear_combat_anim_cache()


func _test_crit_cleanup_and_cache(t: TestContext) -> void:
	CombatantRig.clear_combat_anim_cache()
	for base: String in EXPECTED_STYLES:
		_inject_style_sheet(base)
		_inject_style_sheet(CombatantRig.crit_style_for(base))
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	for base: String in EXPECTED_STYLES:
		var crit_style: String = CombatantRig.crit_style_for(base)
		var rig: CombatantRig = CombatantRig.new()
		_mount_control(rig, t)
		rig.set_state("attack", 0.2, {"style": base, "crit": true, "phase": 0.6})
		t.assert_eq(rig.get_active_flipbook_style(), crit_style, "Crit rig '%s' active" % crit_style)
		rig.notification(CanvasItem.NOTIFICATION_DRAW)
		rig.advance(0.25)
		t.assert_eq(rig.get_state(), "idle", "Crit rig '%s' returns idle" % crit_style)
		t.assert_eq(rig.get_active_flipbook_style(), "", "Crit rig '%s' flipbook clears on idle" % crit_style)
		_unmount_control(rig)
		t.assert_false(is_instance_valid(rig), "Crit rig '%s' frees cleanly" % crit_style)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Crit flipbook rig create/draw/free leaves zero orphan nodes")

	CombatantRig.clear_combat_anim_cache()
	t.assert_true(CombatantRig._combat_anim_cache.is_empty(), "Crit cache empty after cleanup")
	for base: String in EXPECTED_STYLES:
		var crit_style: String = CombatantRig.crit_style_for(base)
		var path: String = CombatantRig.combat_anim_path(crit_style)
		t.assert_eq(
			CombatantRig.load_combat_anim_sheet(crit_style) != null,
			ResourceLoader.exists(path),
			"Post-cleanup crit load reflects actual asset presence for '%s'" % crit_style
		)
	CombatantRig.clear_combat_anim_cache()
