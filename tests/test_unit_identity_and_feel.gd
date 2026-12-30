extends RefCounted
## Headless tests for UnitView class-aware appearance resolution, class emblem
## identity, weapon-style on-map attacks, animation_speed_scale, and presenter speed_scale.

const SAMPLE_DT: float = 0.01


class RecordingBondView extends UnitView:
	var bond_sparkle_labels: Array[String] = []

	func play_bond_sparkle(label_text: String = "BOND+") -> void:
		bond_sparkle_labels.append(label_text)


func run_tests(t: TestContext) -> void:
	t.run_case("unit_view_class_aware_appearance_resolution", func() -> void:
		_test_appearance_resolution(t)
	)
	t.run_case("every_item_has_its_own_picture", func() -> void: _test_item_pictures(t))
	t.run_case("unit_view_class_emblem_identity_and_visibility", func() -> void:
		_test_class_emblem_identity(t)
	)
	t.run_case("unit_view_attack_styles_grounded_and_speed_scaled", func() -> void:
		_test_attack_styles(t)
	)
	t.run_case("unit_view_boss_marker_and_camera_locked_overhead_layout", func() -> void:
		_test_boss_marker_and_overhead_layout(t)
	)
	t.run_case("unit_view_refresh_facing_for_camera_headless_and_rotated", func() -> void:
		_test_refresh_facing_for_camera(t)
	)
	t.run_case("presenter_speed_scale_timings_and_events_read_only", func() -> void:
		_test_presenter_speed_scale(t)
	)
	t.run_case("unit_view_status_badge_show_hide_fog_and_cache", func() -> void:
		_test_status_badge(t)
	)
	t.run_case("presenter_heal_and_status_events_read_only_and_fast_mode", func() -> void:
		_test_presenter_heal_and_status_events(t)
	)
	t.run_case("presenter_unit_assisted_events_shove_reposition_rally_dance", func() -> void:
		_test_presenter_unit_assisted_events(t)
	)
	t.run_case("unit_view_torch_status_badge_color_glyph_fog_and_visibility", func() -> void:
		_test_torch_status_badge(t)
	)
	t.run_case("presenter_status_cured_and_torch_events_fast_and_nonfast", func() -> void:
		_test_presenter_status_cured_and_torch(t)
	)
	t.run_case("unit_view_bond_sparkle_in_tree_out_of_tree_and_cleanup", func() -> void:
		_test_bond_sparkle(t)
	)
	t.run_case("presenter_bond_gained_events_fast_and_nonfast_read_only", func() -> void:
		_test_presenter_bond_gained(t)
	)
	t.run_case("unit_view_3d_mini_loader_class_swap_fog_and_fallback", func() -> void:
		_test_unit_view_3d_mini_loader(t)
	)
	t.run_case("board_figures_have_their_size_and_bars_sit_above_them", func() -> void: _test_board_sizes(t))
	t.run_case("every_face_exists_and_every_speaker_has_their_own", func() -> void:
		_test_portraits(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must succeed with 0 errors")
	return reg


func _get_tree(t: TestContext) -> SceneTree:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null:
		return null
	t.assert_not_null(tree.root, "SceneTree.root must be available")
	return tree


func _sprite_asset_exists(reg: DataRegistry, sprite_id: String) -> bool:
	if sprite_id == "":
		return false
	if ResourceLoader.exists("res://assets/sprites/%s.png" % sprite_id):
		return true
	if reg != null:
		for manifest: ManifestDef in reg.get_manifests():
			var mod_path: String = "%s/assets/sprites/%s.png" % [manifest.pack_dir, sprite_id]
			if FileAccess.file_exists(mod_path):
				return true
	return false


func _test_appearance_resolution(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 (Rowan) should exist")
	if rowan == null:
		return
	var original_class: String = rowan.active_class_id
	var original_sprite: String = rowan.sprite_id

	var uv: UnitView = UnitView.new()
	uv.setup(rowan, reg, Vector3(1.0, 0.5, 1.0))
	t.assert_eq(rowan.active_class_id, "vanguard", "Rowan should start as vanguard")
	t.assert_eq(
		uv.get_resolved_sprite_id(),
		"unit_rowan",
		"Starting class should use the character's unique unit sprite"
	)
	t.assert_eq(uv.get_resolved_character_id(), "rowan")
	t.assert_eq(uv.get_resolved_starting_class_id(), "vanguard")
	t.assert_eq(uv.get_resolved_class_id(), "vanguard")
	t.assert_eq(uv.get_class_family_id(), "sword", "Vanguard family should be sword")
	var base_tex: Texture2D = uv._sprite.texture
	t.assert_not_null(base_tex, "Resolved unit sprite texture must be applied")

	# Class change -> active class sprite (class_cavalier), live update on sync.
	rowan.active_class_id = "cavalier"
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(
		uv.get_resolved_sprite_id(),
		"class_cavalier",
		"Class change should switch to the active class sprite"
	)
	t.assert_eq(uv.get_resolved_class_id(), "cavalier")
	t.assert_eq(uv.get_resolved_starting_class_id(), "vanguard")
	t.assert_eq(uv.get_class_family_id(), "lance", "Cavalier family should be lance")
	t.assert_ne(uv._sprite.texture, base_tex, "Class change should update the sprite texture immediately")

	# Reset class -> unique character sprite returns.
	rowan.active_class_id = original_class
	rowan.sprite_id = original_sprite
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_resolved_sprite_id(), "unit_rowan", "Resetting class should restore unit_rowan")
	t.assert_eq(uv.get_class_family_id(), "sword", "Reset class should restore sword family")

	# Synthetic unit with no unit sprite falls back to class sprite.
	var synthetic: UnitInstance = UnitInstance.new()
	synthetic.unit_id = "synthetic_mage"
	synthetic.character_id = ""
	synthetic.faction = "player"
	synthetic.active_class_id = "mage"
	synthetic.sprite_id = ""
	synthetic.alive = true
	synthetic.hp = 12
	var uv_syn: UnitView = UnitView.new()
	uv_syn.setup(synthetic, reg, Vector3.ZERO)
	t.assert_eq(
		uv_syn.get_resolved_sprite_id(),
		"class_mage",
		"Missing unit sprite should fall back to active class sprite"
	)
	uv_syn.free()

	# Synthetic unit with unknown class and no sprites falls back to procedural monogram.
	var unknown: UnitInstance = UnitInstance.new()
	unknown.unit_id = "synthetic_unknown"
	unknown.character_id = ""
	unknown.faction = "enemy"
	unknown.active_class_id = "mystery_class"
	unknown.sprite_id = ""
	unknown.alive = true
	unknown.hp = 10
	var uv_unknown: UnitView = UnitView.new()
	uv_unknown.setup(unknown, reg, Vector3.ZERO)
	t.assert_true(
		uv_unknown.get_resolved_sprite_id().begins_with("__proc_"),
		"Unknown class/sprite should fall back to procedural monogram (got '%s')" % uv_unknown.get_resolved_sprite_id()
	)
	t.assert_not_null(uv_unknown._sprite.texture, "Procedural monogram texture should still be applied")
	uv_unknown.free()

	# Unique character ids resolve their unique sprites when present (dynamic for vector-asset wave).
	for char_id: String in ["rowan", "lyra", "maren", "eira", "wren", "cedric", "faye", "seren", "draven", "veil_queen"]:
		var char_def: CharacterDef = reg.get_character_def(char_id)
		if char_def == null:
			continue
		var spawn: Dictionary = {
			"unit_id": "identity_%s" % char_id,
			"character_id": char_id,
			"faction": "player",
			"x": 0,
			"y": 0,
		}
		var unit: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
		var uv_char: UnitView = UnitView.new()
		uv_char.setup(unit, reg, Vector3.ZERO)
		var expected_sprite: String = char_def.sprite_id
		var class_def: ClassDef = reg.get_class_def(char_def.starting_class_id)
		var class_sprite_id: String = class_def.sprite_id if class_def != null else "class_%s" % char_def.starting_class_id
		if not _sprite_asset_exists(reg, expected_sprite):
			expected_sprite = class_sprite_id if _sprite_asset_exists(reg, class_sprite_id) else ""
		if expected_sprite != "":
			t.assert_eq(
				uv_char.get_resolved_sprite_id(),
				expected_sprite,
				"Character '%s' should resolve its unique sprite (or class fallback)" % char_id
			)
		else:
			t.assert_true(uv_char.get_resolved_sprite_id().begins_with("__proc_"))
		uv_char.free()
	uv.free()


## Every item of every pack has a picture of its own, and the weapon signs for small places have no plate.
func _test_item_pictures(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	reg.load_all()
	var seen: int = 0
	for item_id: String in reg.list_ids("items"):
		seen += 1
		t.assert_not_null(IconLibrary.get_icon_by_id(item_id), "Item '%s' needs assets/icons/icon_%s.png" % [item_id, item_id])
	t.assert_true(seen > 70, "Items of all packs are checked, got %d" % seen)
	for category: String in ["sword", "lance", "axe", "bow", "tome"]:
		var small: Texture2D = IconLibrary.get_category_sign(category)
		t.assert_not_null(small, "Weapon sign for " + category)
		t.assert_ne(small, IconLibrary.get_category_icon(category), "The small sign of %s is not the one on the plate" % category)
	t.assert_eq(IconLibrary.get_category_sign("accessory"), IconLibrary.get_category_icon("accessory"),
		"A category without a small sign shows its icon")


func _test_class_emblem_identity(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return
	var original_class: String = rowan.active_class_id

	var container: Node3D = Node3D.new()
	container.name = "IdentityTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, Vector3(1.0, 0.5, 1.0))

	t.assert_not_null(uv._class_emblem_sprite, "UnitView must create a class emblem Sprite3D")
	t.assert_not_null(uv._class_emblem_backing, "UnitView must create an emblem backing badge")
	t.assert_not_null(uv._class_trim_ring, "UnitView must create a class-family pedestal trim ring")
	t.assert_true(uv._class_emblem_sprite.visible, "Living unfogged emblem should be visible")
	t.assert_true(uv._class_trim_ring.visible, "Living unfogged trim ring should be visible")
	var sword_emblem: String = uv.get_class_emblem_id()
	t.assert_true(sword_emblem != "", "Class emblem id must be non-empty")
	t.assert_true(sword_emblem.contains("sword"), "Vanguard emblem id should include sword family")
	t.assert_eq(uv.get_class_family_id(), "sword")
	var sword_tex: Texture2D = uv._class_emblem_sprite.texture
	t.assert_not_null(sword_tex, "Emblem sprite should resolve to a texture")
	var old_trim_scale: Vector3 = uv._class_trim_ring.scale

	# Class change -> emblem id/family/texture/trim change immediately.
	rowan.active_class_id = "knight"
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_class_family_id(), "shield", "Armored knight should use shield family")
	t.assert_ne(uv.get_class_emblem_id(), sword_emblem, "Emblem id must change per class")
	t.assert_true(uv.get_class_emblem_id().contains("shield"))
	t.assert_ne(uv._class_emblem_sprite.texture, sword_tex, "Emblem icon texture should change with family")
	t.assert_ne(uv._class_trim_ring.scale, old_trim_scale, "Armored trim ring profile should differ")

	rowan.active_class_id = "berserker"
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_class_family_id(), "axe")
	t.assert_true(uv.get_class_emblem_id().contains("axe"))

	rowan.active_class_id = "wyvern_rider"
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_class_family_id(), "boot", "Flier should use boot/movement family")
	t.assert_gt(uv._idle_hover_amplitude, 0.0, "Flier gets tiny hover while grounded classes stay planted")
	t.assert_lte(uv._idle_hover_amplitude, 0.02, "Flier hover amplitude should stay <= 0.02")

	rowan.active_class_id = original_class
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_class_family_id(), "sword")
	t.assert_eq(uv._idle_hover_amplitude, 0.0, "Grounded vanguard must have zero idle hover")

	# Emblem hides under fog and death, restores on reveal/revive sync.
	uv.set_fog_hidden(true)
	t.assert_false(uv._class_emblem_sprite.visible, "Fog-hidden unit must hide class emblem")
	t.assert_false(uv._class_emblem_backing.visible, "Fog-hidden unit must hide emblem backing")
	t.assert_false(uv._class_trim_ring.visible, "Fog-hidden unit must hide class trim ring")
	uv.set_fog_hidden(false)
	t.assert_true(uv._class_emblem_sprite.visible, "Fog reveal should restore class emblem")
	t.assert_true(uv._class_trim_ring.visible, "Fog reveal should restore class trim ring")

	uv.play_defeat()
	t.assert_false(uv._class_emblem_sprite.visible, "Defeated unit must hide class emblem")
	t.assert_false(uv._class_trim_ring.visible, "Defeated unit must hide class trim ring")
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_true(uv._class_emblem_sprite.visible, "Revive sync should restore class emblem")
	t.assert_true(uv._class_trim_ring.visible, "Revive sync should restore class trim ring")

	# Idle rhythm differences remain planted and subtle for grounded classes.
	var max_y: float = 0.0
	var max_breath: float = 0.0
	for _i: int in range(240):
		uv._process(0.016)
		max_y = maxf(max_y, absf(uv._sprite_holder.position.y))
		max_breath = maxf(max_breath, absf(uv._sprite_holder.scale.y - 1.0))
	t.assert_lte(max_y, 0.0001, "Grounded grounded idle holder y must remain zero")
	t.assert_lte(max_breath, 0.008, "Breath scale must stay subtle (<= 0.008)")

	var parent: Node = uv.get_parent()
	if parent != null:
		parent.remove_child(uv)
	uv.free()
	var c_parent: Node = container.get_parent()
	if c_parent != null:
		c_parent.remove_child(container)
	container.free()


func _test_boss_marker_and_overhead_layout(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return

	var container: Node3D = Node3D.new()
	container.name = "BossMarkerTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, Vector3(1.0, 0.5, 1.0))

	t.assert_not_null(uv._boss_marker_sprite, "UnitView must create a boss crown marker Sprite3D")
	if uv._boss_marker_sprite == null:
		_free_test_node(container)
		return
	t.assert_false(uv.is_boss_marker_visible(), "Boss marker should start hidden")
	t.assert_false(uv._boss_marker_sprite.visible, "Boss sprite should start hidden")
	t.assert_true(
		absf(uv._boss_marker_sprite.position.y - (UnitView.HP_BAR_HEIGHT_OFFSET + 0.16)) < 0.0001,
		"Boss marker should sit centered above the HP bar"
	)
	t.assert_true(
		absf(uv._boss_marker_sprite.position.x) < 0.0001 and absf(uv._boss_marker_sprite.position.z) < 0.0001,
		"Boss marker should be horizontally centered over the unit"
	)
	var boss_tex: Texture2D = uv._boss_marker_sprite.texture
	t.assert_not_null(boss_tex, "Boss marker should use a procedural texture")

	# Default headless camera-right fallback locks emblem/glint at the HP bar right edge.
	var fallback_right: Vector3 = Vector3(0.707, 0.0, -0.707)
	var expected_emblem: Vector3 = fallback_right * 0.34 + Vector3(0.0, UnitView.HP_BAR_HEIGHT_OFFSET, 0.0)
	t.assert_true(
		uv._class_emblem_sprite.position.distance_to(expected_emblem) < 0.0001,
		"Class emblem should lock to the fallback camera-right edge of the HP bar"
	)
	t.assert_true(
		uv._class_emblem_backing.position.distance_to(expected_emblem) < 0.0001,
		"Class emblem backing should follow the emblem anchor"
	)
	var expected_glint: Vector3 = fallback_right * 0.24 + Vector3(0.0, UnitView.GLINT_HEIGHT_OFFSET, 0.0)
	t.assert_true(
		uv._glint_sprite.position.distance_to(expected_glint) < 0.0001,
		"Idle glint should lock to camera-right instead of fixed world +X/+Z"
	)

	# Emblem anchor tracks 90-degree camera yaw rotations without orbiting.
	for quarter: int in range(4):
		var cam: Camera3D = Camera3D.new()
		cam.rotation.y = deg_to_rad(45.0 + 90.0 * float(quarter))
		var raw_right: Vector3 = cam.basis.x
		var flat_right: Vector3 = Vector3(raw_right.x, 0.0, raw_right.z).normalized()
		uv._update_camera_locked_offsets(cam)
		var expected: Vector3 = flat_right * 0.34 + Vector3(0.0, UnitView.HP_BAR_HEIGHT_OFFSET, 0.0)
		t.assert_true(
			uv._class_emblem_sprite.position.distance_to(expected) < 0.0001,
			"Class emblem should follow camera right at quarter %d" % quarter
		)
		t.assert_true(
			uv._class_emblem_backing.position.distance_to(expected) < 0.0001,
			"Emblem backing should follow camera right at quarter %d" % quarter
		)
		cam.free()
	uv._update_camera_locked_offsets()

	# Toggle on, hide under fog, reveal, hide on death, restore on revive sync.
	uv.set_boss_marker(true)
	t.assert_true(uv.is_boss_marker_visible(), "set_boss_marker(true) must show the boss badge")
	t.assert_true(uv._boss_marker_sprite.visible, "Boss sprite should become visible")
	t.assert_eq(uv._boss_marker_sprite.texture, boss_tex, "Boss marker keeps its procedural texture")
	uv.set_fog_hidden(true)
	t.assert_false(uv.is_boss_marker_visible(), "Fog-hidden unit must hide boss marker")
	t.assert_false(uv._boss_marker_sprite.visible, "Fog-hidden boss sprite should be hidden")
	uv.set_fog_hidden(false)
	t.assert_true(uv.is_boss_marker_visible(), "Fog reveal should restore boss marker")
	uv.play_defeat()
	t.assert_false(uv._is_alive, "Defeat should mark the boss view dead")
	t.assert_false(uv.is_boss_marker_visible(), "Dead unit must hide boss marker")
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_true(uv.is_boss_marker_visible(), "Revive sync should restore boss marker")
	uv.set_fog_hidden(true)
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_false(uv.is_boss_marker_visible(), "Sync while fog-hidden must keep boss marker hidden")
	uv.set_fog_hidden(false)
	t.assert_true(uv.is_boss_marker_visible(), "Revealed fog-hidden sync should restore boss marker")
	uv.set_boss_marker(false)
	t.assert_false(uv.is_boss_marker_visible(), "set_boss_marker(false) must hide boss badge")
	t.assert_false(uv._boss_marker_sprite.visible, "Boss sprite should hide when cleared")
	_free_test_node(container)


func _test_refresh_facing_for_camera(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return
	var container: Node3D = Node3D.new()
	container.name = "FacingRefreshTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, Vector3.ZERO)

	# Headless refresh without a camera must be safe and preserve default 45-degree projection.
	uv.face_toward_world_pos(Vector3(1.0, 0.0, 0.0), null)
	t.assert_false(uv._sprite.flip_h, "Facing +X should face right at default 45-degree yaw")
	uv.refresh_facing_for_camera(null)
	t.assert_false(uv._sprite.flip_h, "Headless refresh_facing_for_camera() must be safe")

	# Rotating the camera through all four quarters re-projects the stored facing onto cam right.
	var cam: Camera3D = Camera3D.new()
	for quarter: int in range(4):
		cam.rotation.y = deg_to_rad(45.0 + 90.0 * float(quarter))
		uv.refresh_facing_for_camera(cam)
		var raw_right: Vector3 = cam.basis.x
		var right_flat: Vector3 = Vector3(raw_right.x, 0.0, raw_right.z).normalized()
		var expected_flip: bool = Vector3(1.0, 0.0, 0.0).dot(right_flat) < -0.01
		t.assert_eq(
			uv._sprite.flip_h,
			expected_flip,
			"refresh_facing_for_camera should update flip_h at quarter %d" % quarter
		)
	cam.free()

	# Facing -X should toggle through the opposite quarters and stay safe headless.
	uv.face_toward_world_pos(Vector3(-1.0, 0.0, 0.0), null)
	t.assert_true(uv._sprite.flip_h, "Facing -X should flip at default 45-degree yaw")
	uv.refresh_facing_for_camera(null)
	t.assert_true(uv._sprite.flip_h, "Headless refresh should preserve -X facing")
	_free_test_node(container)


func _free_test_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _test_attack_styles(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var origin: Vector3 = Vector3(1.0, 0.6, 1.0)
	var target: Vector3 = Vector3(2.0, 0.95, 1.0)

	var uv: UnitView = UnitView.new()
	uv.setup(null, reg, origin)

	for style: String in ["sword", "axe", "lance", "bow", "tome", "claw"]:
		var geom: Dictionary = UnitView.compute_attack_style_geometry(origin, target, style, Vector3.RIGHT, 1.0)
		t.assert_eq(String(geom.get("style", "")), style, "Style should normalize to sequence '%s'" % style)
		var duration: float = float(geom.get("duration", 0.0))
		t.assert_gt(duration, 0.1, "Style '%s' should have a positive duration" % style)
		var max_root_y_dev: float = 0.0
		var max_holder_y: float = 0.0
		var t_elapsed: float = 0.0
		var guard: int = 0
		while t_elapsed <= duration + 0.0001 and guard < 2000:
			guard += 1
			var sample: Dictionary = UnitView.sample_attack_style_pose(geom, minf(t_elapsed, duration))
			var p: Vector3 = sample.get("position", Vector3.ZERO) as Vector3
			max_root_y_dev = maxf(max_root_y_dev, absf(p.y - origin.y))
			var hp: Vector3 = sample.get("holder_position", Vector3.ZERO) as Vector3
			max_holder_y = maxf(max_holder_y, absf(hp.y))
			t_elapsed += SAMPLE_DT
		t.assert_lte(max_root_y_dev, 0.031, "Style '%s' root must stay grounded (no big hop)" % style)
		t.assert_lte(max_holder_y, 0.03, "Style '%s' holder must stay grounded" % style)
		var end_sample: Dictionary = UnitView.sample_attack_style_pose(geom, duration)
		t.assert_true(bool(end_sample.get("finished", false)), "Style '%s' sampler should finish" % style)
		t.assert_eq(end_sample.get("position", Vector3.ZERO), origin, "Style '%s' must restore exact origin" % style)
		t.assert_eq(end_sample.get("holder_position", Vector3.ONE), Vector3.ZERO)
		t.assert_eq(end_sample.get("holder_rotation", Vector3.ONE), Vector3.ZERO)
		t.assert_eq(end_sample.get("holder_scale", Vector3.ZERO), Vector3.ONE)
		t.assert_eq(end_sample.get("shadow_scale", Vector3.ZERO), Vector3.ONE)

		# Detached play call records style and restores clean transforms.
		uv.position = origin
		uv.play_attack_style(target, style, null)
		t.assert_eq(uv.get_last_attack_style(), style, "play_attack_style should record normalized style")
		t.assert_true(absf(uv.get_attack_style_duration() - duration) < 0.0001)
		t.assert_eq(uv.position, origin, "Detached style call must not drift position")
		t.assert_eq(uv._sprite_holder.position, Vector3.ZERO)
		t.assert_eq(uv._visual_root.scale, Vector3.ONE)

		# VFX graph is built per style and can be tracked/cleaned without leaking children.
		var vfx_root: Node3D = uv._build_attack_style_vfx_root(style, geom)
		t.assert_not_null(vfx_root, "Style '%s' should build a VFX root" % style)
		if vfx_root != null:
			t.assert_gt(float(vfx_root.get_child_count()), 0.0, "Style '%s' should build VFX meshes" % style)
			uv.add_child(vfx_root)
			uv._active_attack_vfx.append(vfx_root)
			uv._clear_attack_vfx()
			t.assert_empty(uv._active_attack_vfx, "Attack VFX tracking should clear after cleanup")
			t.assert_eq(vfx_root.get_parent(), null, "Cleaned VFX root should be detached from UnitView")

	# animation_speed_scale shortens attack style duration while preserving base sampler grounding.
	uv.animation_speed_scale = 1.0
	uv.play_attack_style(target, "axe", null)
	var duration_normal: float = uv.get_attack_style_duration()
	uv.animation_speed_scale = 2.0
	uv.play_attack_style(target, "axe", null)
	var duration_fast: float = uv.get_attack_style_duration()
	t.assert_lt(duration_fast, duration_normal * 0.75, "animation_speed_scale 2.0 should shorten attack duration")
	uv.animation_speed_scale = 0.01
	t.assert_eq(uv.animation_speed_scale, 0.25, "animation_speed_scale must clamp low end")
	uv.animation_speed_scale = 99.0
	t.assert_eq(uv.animation_speed_scale, 4.0, "animation_speed_scale must clamp high end")
	uv.animation_speed_scale = 1.0

	# Existing 1-arg play_attack_lunge remains compatible and resets cleanly.
	uv.position = origin
	uv.play_attack_lunge(target)
	t.assert_eq(uv.position, origin, "Legacy play_attack_lunge should restore origin")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO)
	t.assert_eq(uv._contact_shadow.scale, Vector3.ONE)
	uv.free()


func _test_status_badge(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return

	var container: Node3D = Node3D.new()
	container.name = "StatusBadgeTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, Vector3(1.0, 0.5, 1.0))

	t.assert_not_null(uv._status_badge_sprite, "UnitView must create a status badge Sprite3D")
	if uv._status_badge_sprite == null:
		_free_test_node(container)
		return
	t.assert_false(uv.is_status_badge_visible(), "Status badge should start hidden for no statuses")
	t.assert_eq(uv.get_status_badge_id(), "", "Status badge id should start empty")
	t.assert_false(uv._status_badge_sprite.visible)

	# Mirrors the class emblem on the HP bar left side using camera-right.
	var fallback_right: Vector3 = Vector3(0.707, 0.0, -0.707)
	var expected_anchor: Vector3 = (
		-fallback_right * UnitView.CLASS_EMBLEM_RIGHT_RADIUS
		+ Vector3(0.0, UnitView.HP_BAR_HEIGHT_OFFSET, 0.0)
	)
	t.assert_true(
		uv._status_badge_sprite.position.distance_to(expected_anchor) < 0.0001,
		"Status badge should mirror the class emblem on the HP bar left edge"
	)

	# Status effect from UnitInstance drives the primary badge and caches texture by id.
	rowan.add_status("poison", 3)
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_status_badge_id(), "poison", "Primary status id should resolve to poison")
	t.assert_true(uv.is_status_badge_visible(), "Unit with status effect should show badge")
	t.assert_true(uv._status_badge_sprite.visible)
	var poison_tex: Texture2D = uv._status_badge_sprite.texture
	t.assert_not_null(poison_tex, "Status badge should build/cache a procedural texture")
	var cache_size_after_poison: int = UnitView._status_badge_textures.size()
	for _i: int in range(4):
		uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv._status_badge_sprite.texture, poison_tex, "Repeated sync must reuse cached badge texture")
	t.assert_eq(
		UnitView._status_badge_textures.size(),
		cache_size_after_poison,
		"Repeated sync must not allocate new badge textures"
	)

	# Status color palette contract.
	t.assert_eq(UnitView.get_status_color("poison"), Color("#a855f7"), "Poison badge color")
	t.assert_eq(UnitView.get_status_color("regen"), Color("#22c55e"), "Regen badge color")
	t.assert_eq(UnitView.get_status_color("guard_up"), Color("#38bdf8"), "Guard Up badge color")
	t.assert_eq(UnitView.get_status_color("power_up"), Color("#f59e0b"), "Power Up badge color")
	t.assert_eq(UnitView.get_status_color("slow"), Color("#94a3b8"), "Slow badge color")
	t.assert_eq(UnitView.get_status_color("unknown"), Color("#fbbf24"), "Fallback badge color")

	# Direct set/get API and cache reuse across known statuses.
	uv.set_status_badge("regen")
	t.assert_eq(uv.get_status_badge_id(), "regen")
	t.assert_true(uv.is_status_badge_visible())
	var regen_tex: Texture2D = uv._status_badge_sprite.texture
	t.assert_not_null(regen_tex)
	t.assert_ne(regen_tex, poison_tex, "Different status ids should produce distinct badge textures")
	uv.set_status_badge("")
	t.assert_eq(uv.get_status_badge_id(), "")
	t.assert_false(uv.is_status_badge_visible(), "Clearing status badge hides it")

	# Malformed/empty status entries are safely ignored; first valid id wins.
	rowan.status_effects.clear()
	rowan.status_effects.append({"turns": 2})
	rowan.status_effects.append({"id": ""})
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_false(uv.is_status_badge_visible(), "Malformed/empty status entries must hide badge")
	t.assert_eq(uv.get_status_badge_id(), "")
	rowan.status_effects.clear()
	rowan.add_status("slow", 2)
	rowan.add_status("regen", 2)
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_status_badge_id(), "slow", "Primary badge tracks the first active status")

	# Fog hides the badge while preserving status id; reveal/death/revive sync restore cleanly.
	uv.set_fog_hidden(true)
	t.assert_false(uv.is_status_badge_visible(), "Fog-hidden unit must hide status badge")
	t.assert_false(uv._status_badge_sprite.visible)
	t.assert_eq(uv.get_status_badge_id(), "slow", "Fog hide preserves badge status id")
	uv.set_fog_hidden(false)
	t.assert_true(uv.is_status_badge_visible(), "Fog reveal restores status badge")
	uv.set_fog_hidden(true)
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_false(uv.is_status_badge_visible(), "Sync while fog-hidden keeps status badge hidden")
	uv.set_fog_hidden(false)
	t.assert_true(uv.is_status_badge_visible(), "Revealed sync restores status badge")
	uv.play_defeat()
	t.assert_false(uv.is_status_badge_visible(), "Dead unit must hide status badge")
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_true(uv.is_status_badge_visible(), "Revive/reset sync restores status badge")
	rowan.clear_statuses()
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_false(uv.is_status_badge_visible(), "Clearing statuses hides the badge on sync")

	_free_test_node(container)


func _test_presenter_heal_and_status_events(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 4242)
	var rowan: UnitInstance = state.get_unit("player_1")
	var lyra: UnitInstance = state.get_unit("player_2")
	var enemy: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(rowan, "player_1 should exist")
	t.assert_not_null(lyra, "player_2 should exist")
	t.assert_not_null(enemy, "enemy_1 should exist")
	if rowan == null or lyra == null or enemy == null:
		return

	rowan.hp = 8
	var board: BoardView = BoardView.new()
	board.build_from_state(state)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	var target_view: UnitView = board.get_unit_view("player_1")
	var caster_view: UnitView = board.get_unit_view("player_2")
	var enemy_view: UnitView = board.get_unit_view("enemy_1")
	t.assert_not_null(target_view, "Target UnitView should exist")
	t.assert_not_null(caster_view, "Caster UnitView should exist")
	t.assert_not_null(enemy_view, "Enemy UnitView should exist")
	if target_view == null or caster_view == null or enemy_view == null:
		board.free()
		presenter.free()
		return

	var events: Array[Dictionary] = [
		{
			"type": "unit_healed",
			"unit_id": "player_2",
			"target_id": "player_1",
			"amount": 6,
			"item_id": "heal_staff",
			"hp_after": 14,
		},
		{
			"type": "status_applied",
			"unit_id": "player_1",
			"status_id": "poison",
			"turns": 3,
		},
		{
			"type": "status_tick",
			"unit_id": "player_1",
			"status_id": "poison",
			"delta": -4,
			"expired": false,
			"hp_after": 10,
		},
	]

	# Fast mode remains instant/read-only and skips visual-only presentations.
	presenter.fast_mode = true
	var snapshot_fast: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_fast,
		"Fast mode heal/status events must stay read-only"
	)
	t.assert_eq(target_view._last_hp, 8, "Fast mode must not apply event-only visual HP changes")
	t.assert_eq(caster_view.get_last_attack_style(), "", "Fast mode must skip staff cast animation")

	# Non-fast detached dispatch completes synchronously and remains read-only.
	presenter.fast_mode = false
	var snapshot_slow: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_slow,
		"Non-fast heal/status events must never mutate BattleState"
	)

	# Direct handler checks: staff cast style, heal popup/effect path, visual HP bar updates,
	# status badge and popup text/color mappings.
	var max_hp: int = rowan.get_max_hp(reg)
	target_view.set_display_hp(8, max_hp)
	presenter._handle_unit_healed(
		{
			"type": "unit_healed",
			"unit_id": "player_2",
			"target_id": "player_1",
			"amount": 6,
			"item_id": "heal_staff",
			"hp_after": 14,
		},
		state,
		board,
		null
	)
	t.assert_eq(caster_view.get_last_attack_style(), "tome", "Staff heal caster should play tome/staff cast style")
	t.assert_eq(target_view._last_hp, 14, "unit_healed should update target visual HP bar")

	presenter._handle_status_applied(
		{"type": "status_applied", "unit_id": "player_1", "status_id": "poison", "turns": 3},
		state,
		board,
		null
	)
	t.assert_eq(target_view.get_status_badge_id(), "poison", "status_applied should update status badge")
	t.assert_true(target_view.is_status_badge_visible(), "status_applied should show status badge")

	presenter._handle_status_tick(
		{
			"type": "status_tick",
			"unit_id": "player_1",
			"status_id": "poison",
			"delta": -4,
			"expired": false,
			"hp_after": 10,
		},
		state,
		board,
		null
	)
	t.assert_eq(target_view._last_hp, 10, "Negative status_tick should update visual HP bar")
	presenter._handle_status_tick(
		{
			"type": "status_tick",
			"unit_id": "player_1",
			"status_id": "regen",
			"delta": 5,
			"expired": false,
			"hp_after": 15,
		},
		state,
		board,
		null
	)
	t.assert_eq(target_view._last_hp, 15, "Positive status_tick should update visual HP bar")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_slow,
		"Presenter heal/status handlers must remain strictly read-only"
	)

	t.assert_eq(OnMapCombatPresenter._status_applied_popup_text("poison"), "POISON!")
	t.assert_eq(OnMapCombatPresenter._status_applied_popup_text("slow"), "SLOW!")
	t.assert_eq(OnMapCombatPresenter._status_applied_popup_text("guard_up"), "GUARD+!")
	t.assert_eq(OnMapCombatPresenter._status_applied_popup_text("power_up"), "POWER+!")
	t.assert_eq(OnMapCombatPresenter._status_applied_popup_text("regen"), "REGEN!")
	t.assert_eq(OnMapCombatPresenter._status_accent_color("poison"), Color("#a855f7"))
	t.assert_eq(OnMapCombatPresenter._status_accent_color("guard_up"), Color("#38bdf8"))
	t.assert_eq(OnMapCombatPresenter._status_accent_color("unknown"), OnMapCombatPresenter.COLOR_GOLD_POPUP)

	board.free()
	presenter.free()


func _test_torch_status_badge(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return

	t.assert_eq(UnitView.get_status_color("torch"), Color("#ffbe42"), "Torch badge color must be warm gold/amber")
	t.assert_eq(UnitView._status_badge_glyph("torch"), "T", "Torch status glyph must map to T")

	var container: Node3D = Node3D.new()
	container.name = "TorchStatusBadgeTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, Vector3(1.0, 0.5, 1.0))

	rowan.status_effects.clear()
	rowan.add_status("torch", 3)
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv.get_status_badge_id(), "torch", "Torch status should drive the primary badge")
	t.assert_true(uv.is_status_badge_visible(), "Living unfogged torch unit should show badge")
	t.assert_not_null(uv._status_badge_sprite.texture, "Torch badge should build/cache a procedural texture")
	var torch_tex: Texture2D = uv._status_badge_sprite.texture
	var cache_size: int = UnitView._status_badge_textures.size()
	for _i: int in range(3):
		uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_eq(uv._status_badge_sprite.texture, torch_tex, "Repeated sync must reuse cached torch badge texture")
	t.assert_eq(UnitView._status_badge_textures.size(), cache_size, "Repeated sync must not allocate duplicate torch textures")

	uv.set_fog_hidden(true)
	t.assert_false(uv.is_status_badge_visible(), "Fog-hidden unit must hide torch badge")
	t.assert_eq(uv.get_status_badge_id(), "torch", "Fog hide preserves torch status id")
	uv.set_fog_hidden(false)
	t.assert_true(uv.is_status_badge_visible(), "Fog reveal restores torch badge")
	uv.play_defeat()
	t.assert_false(uv.is_status_badge_visible(), "Dead unit must hide torch badge")
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_true(uv.is_status_badge_visible(), "Revive sync restores torch badge from state")
	rowan.clear_statuses()
	uv.sync_from_unit(rowan, reg, Vector3(1.0, 0.5, 1.0), true)
	t.assert_false(uv.is_status_badge_visible(), "Clearing torch status hides badge on sync")
	rowan.status_effects.clear()
	_free_test_node(container)


func _test_presenter_status_cured_and_torch(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 7373)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return

	t.assert_eq(
		OnMapCombatPresenter._status_applied_popup_text("torch"),
		"TORCH +SIGHT!",
		"Torch status_applied popup label"
	)
	t.assert_eq(
		OnMapCombatPresenter._status_accent_color("torch"),
		UnitView.get_status_color("torch"),
		"Torch status popup accent must match UnitView torch color"
	)
	t.assert_eq(
		OnMapCombatPresenter.COLOR_STATUS_CURED_POPUP,
		Color("#6cf0b8"),
		"Status cured popup color should be mint green"
	)

	rowan.status_effects.clear()
	rowan.add_status("torch", 3)
	var board: BoardView = BoardView.new()
	board.build_from_state(state)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	var target_view: UnitView = board.get_unit_view("player_1")
	t.assert_not_null(target_view, "player_1 view should exist")
	if target_view == null:
		board.free()
		presenter.free()
		return
	t.assert_eq(target_view.get_status_badge_id(), "torch", "Board sync should show torch status badge from state")
	t.assert_true(target_view.is_status_badge_visible())

	var torch_events: Array[Dictionary] = [
		{
			"type": "status_applied",
			"unit_id": "player_1",
			"source_id": "torch_item",
			"status_id": "torch",
			"turns": 3,
			"potency": 0,
		},
	]

	# Fast mode status_applied torch remains instant, read-only, and synced.
	presenter.fast_mode = true
	var snapshot_fast: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(torch_events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_fast,
		"Fast mode status_applied torch must stay read-only"
	)
	t.assert_eq(target_view.get_status_badge_id(), "torch", "Fast mode sync should keep torch badge")
	t.assert_true(target_view.is_status_badge_visible())

	# Non-fast status_applied torch plays presentation without mutating state.
	presenter.fast_mode = false
	var snapshot_slow: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(torch_events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_slow,
		"Non-fast status_applied torch must stay read-only"
	)
	t.assert_eq(target_view.get_status_badge_id(), "torch", "Non-fast status_applied should keep torch badge")
	t.assert_true(target_view.is_status_badge_visible())

	# Cure event: state fixture has torch removed; view must resync from state.
	rowan.remove_status("torch")
	var cured_event: Dictionary = {
		"type": "status_cured",
		"unit_id": "player_1",
		"target_id": "player_1",
		"item_id": "antidote",
		"cured_statuses": ["torch"],
	}
	var cured_events: Array[Dictionary] = [cured_event]
	var snapshot_cured_fast: String = JSON.stringify(state.serialize_snapshot())

	presenter.fast_mode = true
	presenter.play_events(cured_events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_cured_fast,
		"Fast mode status_cured must stay read-only"
	)
	t.assert_eq(target_view.get_status_badge_id(), "", "Fast mode status_cured must sync badge from state")
	t.assert_false(target_view.is_status_badge_visible(), "Cured status badge must hide")

	# Direct fast handler also syncs stale view from state without waiting.
	target_view.set_status_badge("torch")
	presenter._handle_status_cured(cured_event, state, board, null)
	t.assert_eq(target_view.get_status_badge_id(), "", "Direct fast status_cured handler must sync badge from state")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_cured_fast,
		"Direct fast status_cured handler must stay read-only"
	)

	# Direct non-fast handler on detached presenter/board completes synchronously and stays read-only.
	presenter.fast_mode = false
	target_view.set_status_badge("torch")
	presenter._handle_status_cured(cured_event, state, board, null)
	t.assert_eq(target_view.get_status_badge_id(), "", "Non-fast status_cured handler must sync badge from state")
	t.assert_false(target_view.is_status_badge_visible(), "Non-fast status_cured handler must hide cleared badge")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_cured_fast,
		"Non-fast status_cured handler must stay read-only"
	)

	# Multi-status cure resyncs to the next active status from state.
	rowan.add_status("poison", 2)
	rowan.add_status("torch", 2)
	board.sync_units(state, true)
	t.assert_eq(target_view.get_status_badge_id(), "poison", "Fixture should show first active status")
	rowan.remove_status("poison")
	var snapshot_multi_cure: String = JSON.stringify(state.serialize_snapshot())
	presenter._handle_status_cured(cured_event, state, board, null)
	t.assert_eq(
		target_view.get_status_badge_id(),
		"torch",
		"Status cure should resync view badge to next remaining status from state"
	)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_multi_cure,
		"Multi-status cure handler must remain read-only after fixture mutation"
	)

	board.free()
	presenter.free()


func _test_presenter_unit_assisted_events(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 8888)
	var rowan: UnitInstance = state.get_unit("player_1")
	var lyra: UnitInstance = state.get_unit("player_2")
	var enemy: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(rowan, "player_1 should exist")
	t.assert_not_null(lyra, "player_2 should exist")
	t.assert_not_null(enemy, "enemy_1 should exist")
	if rowan == null or lyra == null or enemy == null:
		return

	var board: BoardView = BoardView.new()
	board.build_from_state(state)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	var rowan_view: UnitView = board.get_unit_view("player_1")
	var lyra_view: UnitView = board.get_unit_view("player_2")
	var enemy_view: UnitView = board.get_unit_view("enemy_1")
	t.assert_not_null(rowan_view, "player_1 view should exist")
	t.assert_not_null(lyra_view, "player_2 view should exist")
	t.assert_not_null(enemy_view, "enemy_1 view should exist")
	if rowan_view == null or lyra_view == null or enemy_view == null:
		board.free()
		presenter.free()
		return

	# Popup text/color helpers cover all assist kinds.
	t.assert_eq(OnMapCombatPresenter._assist_popup_text("shove"), "SHOVE!")
	t.assert_eq(OnMapCombatPresenter._assist_popup_text("reposition"), "REPOSITION!")
	t.assert_eq(OnMapCombatPresenter._assist_popup_text("rally"), "RALLY!")
	t.assert_eq(OnMapCombatPresenter._assist_popup_text("dance"), "REFRESH!")
	t.assert_eq(
		OnMapCombatPresenter._assist_popup_color("rally"),
		OnMapCombatPresenter.COLOR_ASSIST_RALLY_POPUP
	)
	t.assert_ne(
		OnMapCombatPresenter._assist_popup_color("dance"),
		OnMapCombatPresenter._assist_popup_color("rally")
	)

	# Fast mode assist events remain instant/read-only and never animate or reveal.
	var assist_events: Array[Dictionary] = [
		{
			"type": "unit_assisted",
			"assist_id": "shove",
			"unit_id": "player_1",
			"target_id": "enemy_1",
			"from_pos": enemy.pos,
			"to_pos": enemy.pos + Vector2i(1, 0),
			"affected_ids": [],
		},
		{
			"type": "unit_assisted",
			"assist_id": "rally",
			"unit_id": "player_2",
			"target_id": "player_1",
			"affected_ids": ["player_1"],
		},
		{
			"type": "unit_assisted",
			"assist_id": "dance",
			"unit_id": "player_2",
			"target_id": "player_1",
		},
	]
	var snapshot_before: String = JSON.stringify(state.serialize_snapshot())
	var enemy_pos_before: Vector3 = enemy_view.position
	presenter.fast_mode = true
	presenter.play_events(assist_events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Fast mode unit_assisted events must stay read-only"
	)
	t.assert_eq(enemy_view.position, enemy_pos_before, "Fast mode shove must not slide the view")
	t.assert_eq(lyra_view.get_last_attack_style(), "", "Fast mode assist must skip cast animations")

	# Direct shove handler slides target view to to_pos without mutating state.
	presenter.fast_mode = false
	var shove_to: Vector2i = enemy.pos + Vector2i(1, 0)
	var shove_world: Vector3 = board.get_tile_surface_world_pos(shove_to)
	presenter._handle_unit_assisted(
		{
			"type": "unit_assisted",
			"assist_id": "shove",
			"unit_id": "player_1",
			"target_id": "enemy_1",
			"from_pos": enemy.pos,
			"to_pos": shove_to,
		},
		state,
		board,
		null
	)
	t.assert_eq(enemy_view.tile_pos, shove_to, "Shove should update target view tile_pos to to_pos")
	t.assert_eq(
		enemy_view.position,
		shove_world,
		"Shove should slide target view to board.get_tile_surface_world_pos(to_pos)"
	)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Shove presentation must remain strictly read-only"
	)

	# Reposition slides a friendly target and remains read-only.
	var reposition_to: Vector2i = rowan.pos + Vector2i(0, 1)
	var reposition_world: Vector3 = board.get_tile_surface_world_pos(reposition_to)
	presenter._handle_unit_assisted(
		{
			"type": "unit_assisted",
			"assist_id": "reposition",
			"unit_id": "player_2",
			"target_id": "player_1",
			"from_pos": rowan.pos,
			"to_pos": reposition_to,
		},
		state,
		board,
		null
	)
	t.assert_eq(rowan_view.tile_pos, reposition_to, "Reposition should update target view tile_pos")
	t.assert_eq(
		rowan_view.position,
		reposition_world,
		"Reposition should slide target view to to_pos world position"
	)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Reposition presentation must remain strictly read-only"
	)

	# Rally pulses the actor and shows ally buffs while staying read-only.
	presenter._handle_unit_assisted(
		{
			"type": "unit_assisted",
			"assist_id": "rally",
			"unit_id": "player_2",
			"target_id": "player_1",
			"affected_ids": ["player_1"],
		},
		state,
		board,
		null
	)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Rally presentation must remain strictly read-only"
	)

	# Dance refreshes target acted dimming from state via sync_units, read-only.
	rowan_view._has_acted = true
	rowan_view._apply_faction_and_acted_style()
	var acted_modulate: Color = rowan_view._sprite.modulate
	t.assert_true(rowan.has_acted == false, "Dance target should be ready in state fixture")
	presenter._handle_unit_assisted(
		{
			"type": "unit_assisted",
			"assist_id": "dance",
			"unit_id": "player_2",
			"target_id": "player_1",
		},
		state,
		board,
		null
	)
	t.assert_false(rowan_view._has_acted, "Dance should refresh target acted dimming to ready")
	t.assert_ne(rowan_view._sprite.modulate, acted_modulate, "Dance refresh should restore active sprite modulation")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Dance presentation must remain strictly read-only"
	)

	board.free()
	presenter.free()


func _test_bond_sparkle(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 should exist")
	if rowan == null:
		return

	t.assert_eq(
		UnitView.COLOR_BOND_ROSE,
		Color("#ff8fb8"),
		"Bond sparkle popup color must be warm rose-gold"
	)

	# Out-of-tree calls are safe and leave no pulse tween or aura nodes behind.
	var uv_detached: UnitView = UnitView.new()
	uv_detached.setup(rowan, reg, Vector3.ZERO)
	uv_detached.play_bond_sparkle()
	uv_detached.play_bond_sparkle("BOND RANK A!")
	t.assert_true(uv_detached._bond_pulse_tween == null, "Out-of-tree bond sparkle must not create a tween")
	t.assert_true(uv_detached._bond_aura == null, "Out-of-tree bond sparkle must not create an aura node")
	uv_detached.free()

	# Root-attached (in-tree convention) calls are equally safe and leak-free.
	var container: Node3D = Node3D.new()
	container.name = "BondSparkleTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, Vector3(1.0, 0.5, 1.0))
	uv.play_bond_sparkle()
	uv.play_bond_sparkle("BOND RANK B!")
	t.assert_true(uv._bond_pulse_tween == null, "Bond sparkle must clean up any pulse tween safely")
	var leftover_auras: int = 0
	for child: Node in uv.get_children():
		if child is Node3D and (child as Node3D).name == "BondSparkleAura":
			leftover_auras += 1
	t.assert_eq(leftover_auras, 0, "Bond sparkle must not leak orphan aura nodes")

	# Aura visual graph: rose-gold torus ring plus billboard glint, cleanup-safe.
	var aura: Node3D = uv._build_bond_aura_node()
	t.assert_not_null(aura, "Bond aura builder should return a root node")
	if aura != null:
		t.assert_eq(aura.get_child_count(), 2, "Bond aura should contain ring and glint visuals")
		var ring: MeshInstance3D = aura.get_node_or_null("BondSparkleRing") as MeshInstance3D
		var glint: MeshInstance3D = aura.get_node_or_null("BondSparkleGlint") as MeshInstance3D
		t.assert_not_null(ring, "Bond aura should include a ground ring")
		t.assert_not_null(glint, "Bond aura should include a sparkle glint")
		if ring != null:
			var ring_mat: StandardMaterial3D = ring.material_override as StandardMaterial3D
			t.assert_not_null(ring_mat, "Bond ring should use an emissive material")
			if ring_mat != null:
				t.assert_true(ring_mat.emission_enabled, "Bond ring material should be emissive")
				t.assert_gt(ring_mat.albedo_color.r, ring_mat.albedo_color.b - 0.1, "Bond ring should be warm rose-gold")
		uv.add_child(aura)
		uv._bond_aura = aura
		uv._cancel_active_animation()
		t.assert_true(uv._bond_aura == null, "Cancel must clear the bond aura reference")
		t.assert_true(uv.get_node_or_null("BondSparkleAura") == null, "Cancel must remove the bond aura node")

	# Predelete cleanup with a live aura child must free cleanly without orphans.
	var aura_predelete: Node3D = uv._build_bond_aura_node()
	uv.add_child(aura_predelete)
	uv._bond_aura = aura_predelete
	_free_test_node(container)


func _test_presenter_bond_gained(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 4242)
	var rowan: UnitInstance = state.get_unit("player_1")
	var lyra: UnitInstance = state.get_unit("player_2")
	t.assert_not_null(rowan, "player_1 should exist")
	t.assert_not_null(lyra, "player_2 should exist")
	if rowan == null or lyra == null:
		return

	var board: BoardView = BoardView.new()
	board.name = "BondPresenterTestBoard"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()
	board.build_from_state(state)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	var old_view_a: UnitView = board.get_unit_view("player_1")
	var old_view_b: UnitView = board.get_unit_view("player_2")
	t.assert_not_null(old_view_a, "player_1 view should exist")
	t.assert_not_null(old_view_b, "player_2 view should exist")
	if old_view_a == null or old_view_b == null:
		presenter.free()
		_free_test_node(board)
		return
	var view_a: RecordingBondView = RecordingBondView.new()
	var view_b: RecordingBondView = RecordingBondView.new()
	board._units_root.add_child(view_a)
	board._units_root.add_child(view_b)
	view_a.setup(rowan, reg, board.get_tile_surface_world_pos(rowan.pos))
	view_b.setup(lyra, reg, board.get_tile_surface_world_pos(lyra.pos))
	board._unit_views["player_1"] = view_a
	board._unit_views["player_2"] = view_b

	var regular_event: Dictionary = {
		"type": "bond_gained",
		"char_a": "rowan",
		"char_b": "lyra",
		"unit_a": "player_1",
		"unit_b": "player_2",
		"points": 5,
		"rank": "C",
		"ranked_up": false,
	}
	var ranked_event: Dictionary = {
		"type": "bond_gained",
		"char_a": "rowan",
		"char_b": "lyra",
		"unit_a": "player_1",
		"unit_b": "player_2",
		"points": 12,
		"rank": "B",
		"ranked_up": true,
	}
	var both_events: Array[Dictionary] = [regular_event, ranked_event]

	# Fast mode: skip immediately without mutating state or triggering sparkle FX.
	presenter.fast_mode = true
	var snapshot_fast: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(both_events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_fast,
		"Fast mode bond_gained events must stay read-only"
	)
	t.assert_empty(view_a.bond_sparkle_labels, "Fast mode must not trigger unit_a bond sparkle")
	t.assert_empty(view_b.bond_sparkle_labels, "Fast mode must not trigger unit_b bond sparkle")

	# Non-fast regular gain: only unit_a gets a 'BOND+' sparkle; state is untouched.
	presenter.fast_mode = false
	var snapshot_slow: String = JSON.stringify(state.serialize_snapshot())
	presenter._handle_bond_gained(regular_event, state, board, null)
	t.assert_eq(
		view_a.bond_sparkle_labels,
		["BOND+"] as Array[String],
		"Regular bond gain should sparkle unit_a with BOND+"
	)
	t.assert_empty(view_b.bond_sparkle_labels, "Regular bond gain should not sparkle unit_b")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_slow,
		"Regular bond_gained presentation must remain read-only"
	)

	# Non-fast rank-up: mirrors the ranked label on both visible participants.
	view_a.bond_sparkle_labels.clear()
	view_b.bond_sparkle_labels.clear()
	presenter.play_events([ranked_event], state, board, null)
	t.assert_eq(
		view_a.bond_sparkle_labels,
		["BOND RANK B!"] as Array[String],
		"Rank-up should sparkle unit_a with 'BOND RANK B!'"
	)
	t.assert_eq(
		view_b.bond_sparkle_labels,
		["BOND RANK B!"] as Array[String],
		"Rank-up should sparkle unit_b with 'BOND RANK B!'"
	)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_slow,
		"Rank-up bond_gained presentation must remain read-only"
	)

	# Missing/null views and fog-hidden views are guarded safely.
	view_a.bond_sparkle_labels.clear()
	view_b.bond_sparkle_labels.clear()
	presenter.play_events(
		[{
			"type": "bond_gained",
			"char_a": "rowan",
			"char_b": "ghost",
			"unit_a": "missing_unit",
			"unit_b": "",
			"points": 3,
			"rank": "C",
			"ranked_up": true,
		}],
		state,
		board,
		null
	)
	t.assert_empty(view_a.bond_sparkle_labels, "Missing unit_a must not trigger unit views")
	t.assert_empty(view_b.bond_sparkle_labels, "Missing unit_b must not trigger unit views")
	view_a.set_fog_hidden(true)
	presenter._handle_bond_gained(ranked_event, state, board, null)
	t.assert_empty(view_a.bond_sparkle_labels, "Fog-hidden unit_a must not sparkle")
	t.assert_eq(
		view_b.bond_sparkle_labels,
		["BOND RANK B!"] as Array[String],
		"Visible unit_b should still sparkle while unit_a is fog-hidden"
	)
	view_a.set_fog_hidden(false)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_slow,
		"Guarded bond_gained events must remain strictly read-only"
	)

	presenter.free()
	_free_test_node(board)


func _make_synthetic_mini_scene() -> PackedScene:
	var root: Node3D = Node3D.new()
	root.name = "SyntheticMini"
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "BodyMesh"
	body.mesh = BoxMesh.new()
	root.add_child(body)
	body.owner = root
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(root)
	root.free()
	if err != OK:
		return null
	return packed


func _test_unit_view_3d_mini_loader(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return

	# Path + class fallback contract.
	t.assert_eq(UnitView.UNIT_MODEL_DIR, "res://assets/models/units", "UNIT_MODEL_DIR contract")
	t.assert_eq(
		UnitView.get_mini_glb_path("  Rowan "),
		"res://assets/models/units/mini_rowan.glb",
		"get_mini_glb_path must normalize whitespace and case"
	)
	t.assert_eq(
		UnitView.get_mini_glb_path("BERSERKER"),
		"res://assets/models/units/mini_berserker.glb",
		"get_mini_glb_path must lowercase keys"
	)
	t.assert_eq(String(UnitView.MINI_CLASS_FALLBACKS.get("berserker", "")), "brigand")
	t.assert_eq(String(UnitView.MINI_CLASS_FALLBACKS.get("ironbreaker", "")), "knight")
	t.assert_eq(String(UnitView.MINI_CLASS_FALLBACKS.get("orc_chieftain", "")), "brigand")
	t.assert_eq(String(UnitView.MINI_CLASS_FALLBACKS.get("goblin_shaman", "")), "dark_mage")
	t.assert_eq(String(UnitView.MINI_CLASS_FALLBACKS.get("frost_warden", "")), "knight")

	# Missing GLB probe caches null misses and clear_mini_cache resets the cache.
	UnitView.clear_mini_cache()
	t.assert_true(UnitView._mini_scene_cache.is_empty(), "clear_mini_cache must empty the scene cache")
	var missing_key: String = "definitely_missing_mini_test_key"
	t.assert_false(UnitView.has_mini_glb(missing_key), "Missing mini GLB must report false")
	t.assert_true(
		UnitView._mini_scene_cache.has(missing_key),
		"Missing mini probe must be cached as a miss"
	)
	t.assert_null(
		UnitView._mini_scene_cache.get(missing_key),
		"Missing mini cache entry must be null"
	)
	var cache_size_after_miss: int = UnitView._mini_scene_cache.size()
	t.assert_false(UnitView.has_mini_glb(missing_key), "Repeated missing probe must stay false")
	t.assert_eq(
		UnitView._mini_scene_cache.size(),
		cache_size_after_miss,
		"Repeated missing mini probe must reuse cached null entry"
	)
	UnitView.clear_mini_cache()
	t.assert_true(UnitView._mini_scene_cache.is_empty(), "clear_mini_cache must clear misses")

	# Inject synthetic PackedScenes so the 3D mounting path is exercisable even
	# when no miniature .glb assets are imported.
	var mini_scene: PackedScene = _make_synthetic_mini_scene()
	t.assert_not_null(mini_scene, "Synthetic mini PackedScene should build")
	if mini_scene == null:
		return
	UnitView._mini_scene_cache["rowan"] = mini_scene
	UnitView._mini_scene_cache["cavalier"] = mini_scene
	UnitView._mini_scene_cache["brigand"] = mini_scene
	# Pin fallback/unknown keys as misses so the test stays deterministic even
	# when optional miniature .glb assets are added to the project later.
	UnitView._mini_scene_cache["berserker"] = null
	UnitView._mini_scene_cache["mystery_unknown_class"] = null
	t.assert_true(UnitView.has_mini_glb("rowan"), "Injected cached scene should count as available")

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan, "player_1 (Rowan) should exist")
	if rowan == null:
		UnitView.clear_mini_cache()
		return
	var original_class: String = rowan.active_class_id
	rowan.has_acted = false
	var world_pos: Vector3 = Vector3(1.0, 0.5, 1.0)
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var container: Node3D = Node3D.new()
	container.name = "MiniLoaderTestContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(rowan, reg, world_pos)

	t.assert_eq(uv.get_resolved_mini_key(), "rowan", "Unclassed Rowan should resolve char mini key")
	t.assert_true(uv.get_has_3d_mini(), "Rowan should mount the 3D mini")
	t.assert_not_null(uv._model_node, "MiniModel node must be created")
	if uv._model_node != null:
		t.assert_eq(String(uv._model_node.name), "MiniModel", "Mini node must be named MiniModel")
		t.assert_eq(uv._model_node.get_parent(), uv._sprite_holder, "Mini must mount inside _sprite_holder")
		t.assert_true(
			uv._model_node.position.distance_to(Vector3(0.0, UnitView.PEDESTAL_HEIGHT, 0.0)) < 0.0001,
			"Mini must sit at PEDESTAL_HEIGHT atop the pedestal"
		)
		var mesh: MeshInstance3D = uv._model_node.get_node_or_null("BodyMesh") as MeshInstance3D
		t.assert_not_null(mesh, "Mini child mesh should exist")
		if mesh != null:
			t.assert_eq(
				mesh.cast_shadow,
				GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
				"Mini meshes must cast shadows"
			)
	# 2D sprite resolution remains fully intact while the 3D mini is active.
	t.assert_eq(uv.get_resolved_sprite_id(), "unit_rowan", "2D sprite id contract preserved")
	t.assert_not_null(uv._sprite.texture, "2D sprite texture must still resolve under 3D mini")
	t.assert_false(uv._sprite.visible, "2D billboard must hide while 3D mini is visible")

	# Same mini key must not re-instantiate the model on repeated sync.
	var model_before: Node3D = uv._model_node
	uv.sync_from_unit(rowan, reg, world_pos, true)
	t.assert_eq(uv._model_node, model_before, "Repeated sync must reuse existing MiniModel")

	# Acted state applies shared translucent overlay and clears when ready again.
	rowan.has_acted = true
	uv.sync_from_unit(rowan, reg, world_pos, true)
	var body_mesh: MeshInstance3D = uv._model_node.get_node_or_null("BodyMesh") as MeshInstance3D
	t.assert_not_null(body_mesh, "Mini mesh should remain after acted sync")
	if body_mesh != null:
		t.assert_not_null(body_mesh.material_overlay, "Acted mini should receive overlay material")
		t.assert_eq(
			body_mesh.material_overlay,
			UnitView._acted_overlay_mat,
			"Acted mini should use cached shared overlay material"
		)
	var overlay: StandardMaterial3D = UnitView._acted_overlay_mat
	t.assert_not_null(overlay, "Static acted overlay material should be cached")
	if overlay != null:
		t.assert_eq(
			overlay.albedo_color,
			Color(0.14, 0.18, 0.24, 0.34),
			"Acted overlay must use spec dark translucent tint"
		)
		t.assert_eq(
			overlay.transparency,
			BaseMaterial3D.TRANSPARENCY_ALPHA,
			"Acted overlay must be alpha transparent"
		)
		t.assert_eq(
			overlay.shading_mode,
			BaseMaterial3D.SHADING_MODE_UNSHADED,
			"Acted overlay must be unshaded"
		)
	rowan.has_acted = false
	uv.sync_from_unit(rowan, reg, world_pos, true)
	if body_mesh != null:
		t.assert_null(body_mesh.material_overlay, "Ready mini must clear material_overlay")

	# Fog and defeat hide the 3D mini; reveal/revive restore it cleanly.
	uv.set_fog_hidden(true)
	t.assert_false(uv.get_has_3d_mini(), "Fog-hidden unit must report no visible 3D mini")
	if uv._model_node != null:
		t.assert_false(uv._model_node.visible, "Fog-hidden unit must hide MiniModel")
	uv.set_fog_hidden(false)
	t.assert_true(uv.get_has_3d_mini(), "Fog reveal must restore MiniModel visibility")
	uv.play_defeat()
	t.assert_false(uv.get_has_3d_mini(), "Defeated unit must hide MiniModel")
	uv.sync_from_unit(rowan, reg, world_pos, true)
	t.assert_true(uv.get_has_3d_mini(), "Revive sync must restore MiniModel visibility")

	# Class change resolves active class GLB and swaps model while sprite updates too.
	var old_sprite_tex: Texture2D = uv._sprite.texture
	rowan.active_class_id = "cavalier"
	uv.sync_from_unit(rowan, reg, world_pos, true)
	t.assert_eq(uv.get_resolved_mini_key(), "cavalier", "Class-changed unit should resolve class mini key")
	t.assert_true(uv.get_has_3d_mini(), "Class change should mount new 3D mini")
	t.assert_ne(uv._model_node, model_before, "Class change must swap MiniModel instance")
	t.assert_eq(uv.get_resolved_sprite_id(), "class_cavalier", "Class change sprite resolution preserved")
	t.assert_not_null(uv._sprite.texture, "Class change 2D texture must still resolve")
	t.assert_ne(uv._sprite.texture, old_sprite_tex, "Class change 2D texture must update under 3D mini")

	# Fallback class table resolves when active class GLB is absent.
	rowan.active_class_id = "berserker"
	uv.sync_from_unit(rowan, reg, world_pos, true)
	t.assert_eq(uv.get_resolved_mini_key(), "brigand", "Berserker should fall back to brigand mini")
	t.assert_true(uv.get_has_3d_mini(), "Fallback mini should be visible")
	rowan.active_class_id = "mystery_unknown_class"
	uv.sync_from_unit(rowan, reg, world_pos, true)
	t.assert_eq(uv.get_resolved_mini_key(), "", "Unknown class without matching mini should resolve empty")
	t.assert_false(uv.get_has_3d_mini(), "Unknown class mini must fall back to 2D sprite")
	t.assert_null(uv._model_node, "Fallback should release MiniModel")
	t.assert_true(uv._sprite.visible, "Fallback must restore 2D billboard visibility")

	# Unknown synthetic class with no sprites or minis falls back gracefully.
	var unknown: UnitInstance = UnitInstance.new()
	unknown.unit_id = "synthetic_mini_unknown"
	unknown.character_id = ""
	unknown.faction = "enemy"
	unknown.active_class_id = "mystery_unknown_class"
	unknown.sprite_id = ""
	unknown.alive = true
	unknown.hp = 10
	var uv_unknown: UnitView = UnitView.new()
	container.add_child(uv_unknown)
	uv_unknown.setup(unknown, reg, Vector3.ZERO)
	t.assert_eq(uv_unknown.get_resolved_mini_key(), "")
	t.assert_false(uv_unknown.get_has_3d_mini())
	t.assert_null(uv_unknown._model_node)
	t.assert_true(uv_unknown._sprite.visible, "Unknown fallback sprite must be visible")
	t.assert_true(
		uv_unknown.get_resolved_sprite_id().begins_with("__proc_"),
		"Unknown fallback must use procedural monogram sprite"
	)
	t.assert_not_null(uv_unknown._sprite.texture, "Procedural fallback texture must exist")

	rowan.active_class_id = original_class
	_free_test_node(uv)
	_free_test_node(container)
	UnitView.clear_mini_cache()
	t.assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		orphan_before,
		"3D mini mounting/class swaps/frees must leave zero orphan node leaks"
	)


func _test_presenter_speed_scale(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.speed_scale = 0.0
	t.assert_eq(presenter.speed_scale, 0.25, "speed_scale low clamp")
	presenter.speed_scale = 99.0
	t.assert_eq(presenter.speed_scale, 4.0, "speed_scale high clamp")
	presenter.speed_scale = 2.0
	t.assert_eq(presenter.speed_scale, 2.0)
	t.assert_true(absf(presenter._scaled(0.4) - 0.2) < 0.0001, "speed_scale 2x should halve waits")
	presenter.speed_scale = 0.5
	t.assert_true(absf(presenter._scaled(0.4) - 0.8) < 0.0001, "speed_scale 0.5x should double waits")
	presenter.speed_scale = 1.0

	# Movement timing helper scales consistently with presenter and UnitView.
	var points: Array[Vector3] = [
		Vector3(0.0, 0.6, 0.0),
		Vector3(1.0, 0.6, 0.0),
		Vector3(2.0, 0.6, 0.0),
		Vector3(3.0, 0.6, 0.0),
	]
	var base_timing: Dictionary = UnitView.compute_move_timing(points, 1.0)
	var fast_timing: Dictionary = UnitView.compute_move_timing(points, 2.0)
	t.assert_true(
		absf(float(fast_timing.get("duration", 0.0)) - float(base_timing.get("duration", 0.0)) * 0.5) < 0.001,
		"compute_move_timing should scale durations by speed_scale"
	)

	# Weapon category -> attack style mapping and style SFX ids.
	var sword_def: ItemDef = reg.get_item_def("iron_sword")
	var axe_def: ItemDef = reg.get_item_def("iron_axe")
	var bow_def: ItemDef = reg.get_item_def("iron_bow")
	var lance_def: ItemDef = reg.get_item_def("iron_lance")
	var tome_def: ItemDef = reg.get_item_def("fire_tome")
	t.assert_eq(OnMapCombatPresenter.resolve_attack_style("iron_sword", sword_def), "sword")
	t.assert_eq(OnMapCombatPresenter.resolve_attack_style("iron_axe", axe_def), "axe")
	t.assert_eq(OnMapCombatPresenter.resolve_attack_style("iron_bow", bow_def), "bow")
	t.assert_eq(OnMapCombatPresenter.resolve_attack_style("iron_lance", lance_def), "lance")
	t.assert_eq(OnMapCombatPresenter.resolve_attack_style("fire_tome", tome_def), "tome")
	t.assert_eq(OnMapCombatPresenter._attack_style_sfx("sword"), "swing_light")
	t.assert_eq(OnMapCombatPresenter._attack_style_sfx("axe"), "swing_heavy")
	t.assert_eq(OnMapCombatPresenter._attack_style_sfx("lance"), "thrust_lance")
	t.assert_eq(OnMapCombatPresenter._attack_style_sfx("bow"), "bow_release")
	t.assert_eq(OnMapCombatPresenter._attack_style_sfx("tome"), "magic_charge")

	# Non-fast detached presentation remains synchronous/read-only and wires style into UnitView.
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 777)
	var player_unit: UnitInstance = state.get_unit("player_1")
	var enemy_unit: UnitInstance = state.get_unit("enemy_1")
	if player_unit != null and enemy_unit != null:
		enemy_unit.pos = player_unit.pos + Vector2i(1, 0)
	var board: BoardView = BoardView.new()
	board.build_from_state(state)
	presenter.bind_context(state, board, null)
	presenter.fast_mode = false
	presenter.speed_scale = 1.5
	var snapshot_before: String = JSON.stringify(state.serialize_snapshot())
	var events: Array[Dictionary] = [
		{
			"type": "combat_started",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"distance": 1,
			"attacker_hp_before": 20,
			"defender_hp_before": 20,
			"attacker_weapon_id": "iron_axe",
			"defender_weapon_id": "iron_sword",
		},
		{
			"type": "combat_strike",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"weapon_id": "iron_axe",
			"hit": true,
			"crit": false,
			"damage": 1,
			"target_hp_before": 20,
			"target_hp_after": 19,
		},
	]
	presenter.play_events(events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Presenter speed_scale/attack style events must remain read-only"
	)
	var atk_view: UnitView = board.get_unit_view("player_1")
	t.assert_not_null(atk_view, "Presenter must keep player view")
	if atk_view != null:
		t.assert_eq(atk_view.get_last_attack_style(), "axe", "Presenter should drive axe attack style from weapon category")
		t.assert_eq(atk_view.animation_speed_scale, 1.5, "Presenter should propagate speed_scale to UnitView")
	board.sync_units(state, true)
	t.assert_eq(atk_view.position, board.get_tile_surface_world_pos(state.get_unit("player_1").pos))

	# Fast mode stays instant and read-only.
	presenter.speed_scale = 2.0
	presenter.fast_mode = true
	var snapshot_before_fast: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(events, state, board, null)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before_fast,
		"Fast presenter with speed_scale must remain read-only"
	)
	board.free()
	presenter.free()


## Every portrait named in the data exists, and no two people in the story scenes share a face.
func _test_portraits(t: TestContext) -> void:
	var speaker_of: Dictionary = {}
	var packs: Array[String] = ["res://data/base"]
	for pack: String in DirAccess.get_directories_at("res://mods"):
		packs.append("res://mods/" + pack)
	for pack: String in packs:
		var characters: Variant = JSON.parse_string(FileAccess.get_file_as_string(pack + "/characters.json"))
		for character_id: String in (characters as Dictionary if characters is Dictionary else {}):
			_check_portrait(t, String(characters[character_id].get("portrait_id", "")), character_id)
		for file_name: String in DirAccess.get_files_at(pack + "/maps"):
			var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/maps/%s" % [pack, file_name]))
			for spawn: Dictionary in map.get("spawns", []):
				_check_portrait(t, String(spawn.get("portrait_id", "")), file_name)
			for key: String in map:
				if not map[key] is Array:
					continue
				for beat: Variant in map[key]:
					if not beat is Dictionary or String(beat.get("portrait_id", "")) == "" or not beat.has("speaker"):
						continue
					var face: String = beat["portrait_id"]
					_check_portrait(t, face, file_name)
					var speaker: String = speaker_of.get_or_add(face, beat["speaker"])
					t.assert_eq(beat["speaker"], speaker, "%s: %s has a face of their own" % [file_name, beat["speaker"]])
	t.assert_gt(float(speaker_of.size()), 20.0, "The story scenes were read")


func _check_portrait(t: TestContext, portrait_id: String, owner: String) -> void:
	if portrait_id != "":
		t.assert_true(ResourceLoader.exists("res://assets/portraits/%s.png" % portrait_id), "%s: %s exists" % [owner, portrait_id])


## A goblin is short and an orc tall on the board as well, and the life bar follows the head.
func _test_board_sizes(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var unit: UnitInstance = state.get_unit("player_1")
	var mini: PackedScene = _make_synthetic_mini_scene()
	UnitView.clear_mini_cache()
	for key: String in ["goblin_raider", "rowan", "ice_king"]:
		UnitView._mini_scene_cache[key] = mini
	var bars: Array[float] = []
	var view: UnitView = UnitView.new()
	tree.root.add_child(view)
	for key: String in ["goblin_raider", "rowan", "ice_king"]:
		unit.model_id = key
		view.setup(unit, reg, Vector3.ZERO)
		view.sync_from_unit(unit, reg, Vector3.ZERO, true)
		t.assert_eq(view.get_resolved_mini_key(), key)
		if view._model_node != null:
			t.assert_true(is_equal_approx(view._model_node.scale.x, FigureSizes.board(key)), "%s has its size" % key)
		bars.append(view._hp_bar_sprite.position.y)
		t.assert_true(is_equal_approx(view._class_emblem_sprite.position.y, bars[-1]), "the badge stays beside the bar")
	t.assert_lt(bars[0], bars[1], "lower above a goblin")
	t.assert_true(is_equal_approx(bars[1], UnitView.HP_BAR_HEIGHT_OFFSET), "as ever above a human")
	t.assert_gt(bars[2], bars[1], "higher above the Ice King")
	view.free()
	UnitView.clear_mini_cache()
