extends RefCounted
## Headless regression tests for grounded tactical locomotion feel:
## UnitView grounded move path, contact shadow grounding, planted idle,
## ground-hugging lunge/dodge/spawn, and presenter unit_moved handling.
##
## Note: tests/test_runner.gd executes suites from SceneTree._initialize(), before
## SceneTree.root enters the tree, so nodes mounted on root report is_inside_tree()==false.
## Runtime tween setup requires an in-tree node, so these tests drive the exact same
## deterministic pose samplers / motion state machine that the tweens call every frame,
## plus the guarded snap/rollback/fog API surfaces.

const SAMPLE_DT: float = 0.01


func run_tests(t: TestContext) -> void:
	t.run_case("unit_view_grounded_move_path_no_hop_and_exact_finish", func() -> void:
		_test_unit_view_grounded_move_path(t)
	)
	t.run_case("unit_view_move_snap_skip_and_rollback_sync", func() -> void:
		_test_unit_view_move_snap_and_skip(t)
	)
	t.run_case("unit_view_contact_shadow_grounding_and_fog_death_toggles", func() -> void:
		_test_contact_shadow_grounding(t)
	)
	t.run_case("unit_view_idle_stays_planted_without_vertical_drift", func() -> void:
		_test_idle_planted(t)
	)
	t.run_case("unit_view_lunge_and_dodge_stay_grounded_and_restore_exactly", func() -> void:
		_test_lunge_and_dodge_grounded(t)
	)
	t.run_case("presenter_unit_moved_fast_and_nonfast_preserve_state", func() -> void:
		_test_presenter_unit_moved(t)
	)
	t.run_case("presenter_fog_hidden_move_and_reinforcements_do_not_leak", func() -> void:
		_test_presenter_fog_hidden_move_and_reinforcements(t)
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


func _make_container(tree: SceneTree, node_name: String) -> Node3D:
	var container: Node3D = Node3D.new()
	container.name = node_name
	tree.root.add_child(container)
	return container


func _free_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _expected_ground_y(point: Vector3, world_points: Array[Vector3]) -> float:
	var best_dist: float = INF
	var best_y: float = world_points[0].y
	for i: int in range(world_points.size() - 1):
		var a: Vector3 = world_points[i]
		var b: Vector3 = world_points[i + 1]
		var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var rel: Vector2 = Vector2(point.x - a.x, point.z - a.z)
		var len2: float = seg.length_squared()
		var tau: float = 0.0
		if len2 > 0.000001:
			tau = clampf(rel.dot(seg) / len2, 0.0, 1.0)
		var closest: Vector2 = seg * tau
		var dist: float = rel.distance_to(closest)
		if dist < best_dist:
			best_dist = dist
			best_y = lerpf(a.y, b.y, tau)
	return best_y


func _make_unit_view(tree: SceneTree, reg: DataRegistry, container: Node3D, world_pos: Vector3) -> Dictionary:
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var unit: UnitInstance = state.get_unit("player_1")
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(unit, reg, world_pos)
	return { "uv": uv, "unit": unit, "state": state }


func _test_unit_view_grounded_move_path(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return

	# 1. Timing model: 4-5 tile tactical stride stays in the weighty 0.55-0.95s band,
	#    elevation steps cost slightly more, and footfall times are monotonic.
	var flat4: Array[Vector3] = [
		Vector3(0.0, 0.60, 0.0),
		Vector3(1.0, 0.60, 0.0),
		Vector3(2.0, 0.60, 0.0),
		Vector3(3.0, 0.60, 0.0),
		Vector3(4.0, 0.60, 0.0),
	]
	var flat5: Array[Vector3] = flat4.duplicate()
	flat5.append(Vector3(5.0, 0.60, 0.0))
	var timing4: Dictionary = UnitView.compute_move_timing(flat4)
	var timing5: Dictionary = UnitView.compute_move_timing(flat5)
	var dur4: float = float(timing4.get("duration", 0.0))
	var dur5: float = float(timing5.get("duration", 0.0))
	t.assert_gte(dur4, 0.55, "4-tile move should feel weighty (>= 0.55s), got %.3f" % dur4)
	t.assert_lte(dur4, 0.95, "4-tile move should stay snappy (<= 0.95s), got %.3f" % dur4)
	t.assert_gte(dur5, 0.55, "5-tile move should feel weighty (>= 0.55s), got %.3f" % dur5)
	t.assert_lte(dur5, 0.95, "5-tile move should stay snappy (<= 0.95s), got %.3f" % dur5)
	var footfalls4: Array = timing4.get("footfall_times", []) as Array
	t.assert_eq(footfalls4.size(), 4, "4-tile move should expose 4 footfall timings")
	if footfalls4.size() == 4:
		for i: int in range(1, footfalls4.size()):
			t.assert_gt(float(footfalls4[i]), float(footfalls4[i - 1]), "Footfall times must be strictly increasing")
		t.assert_lt(float(footfalls4[3]), float(timing4.get("move_duration", 0.0)), "All footfalls occur during traversal")

	var elevated: Array[Vector3] = [
		Vector3(0.0, 0.60, 0.0),
		Vector3(1.0, 0.60, 0.0),
		Vector3(2.0, 1.05, 0.0),
		Vector3(3.0, 0.75, 0.0),
		Vector3(4.0, 0.75, 0.0),
	]
	var timing_elev: Dictionary = UnitView.compute_move_timing(elevated)
	t.assert_gt(
		float(timing_elev.get("move_duration", 0.0)),
		float(timing4.get("move_duration", 0.0)),
		"Elevation steps should be slightly slower than flat steps"
	)

	# 2. Ease profile sanity: starts/ends at rest, monotonic, footfalls align with mid-steps.
	t.assert_true(absf(UnitView.ease_move_progress(0.0)) < 0.0001, "Ease must start at 0")
	t.assert_true(absf(UnitView.ease_move_progress(1.0) - 1.0) < 0.0001, "Ease must end at 1")
	t.assert_true(UnitView.move_speed_factor(0.0) < 0.01, "Move should start from rest (accelerate)")
	t.assert_true(UnitView.move_speed_factor(0.5) > 0.99, "Move should hit full stride speed")
	t.assert_true(UnitView.move_speed_factor(1.0) < 0.01, "Move should ease out to rest")
	var prev_e: float = 0.0
	for i: int in range(1, 41):
		var cur_e: float = UnitView.ease_move_progress(float(i) / 40.0)
		t.assert_gte(cur_e, prev_e - 0.000001, "Ease profile must be monotonic")
		prev_e = cur_e
	for i: int in range(footfalls4.size()):
		var ft: float = float(footfalls4[i])
		var u_ft: float = ft / maxf(float(timing4.get("move_duration", 1.0)), 0.000001)
		t.assert_true(
			absf(UnitView.invert_move_progress(UnitView.ease_move_progress(u_ft)) - u_ft) < 0.001,
			"Footfall timing inversion must be consistent with eased progress"
		)

	# 3. Pure pose sampler over elevated path: ground locked, no hop, clean at completion.
	var pose_max_ground_dev: float = 0.0
	var pose_max_holder_y: float = 0.0
	var pose_max_scale_dev: float = 0.0
	var pose_total: float = float(timing_elev.get("duration", 0.0))
	var pose_t: float = 0.0
	var saw_landing_squash: bool = false
	while pose_t <= pose_total + 0.0001:
		var s: Dictionary = UnitView.sample_move_pose(elevated, timing_elev, pose_t, Vector3.RIGHT)
		var s_pos: Vector3 = s.get("position", Vector3.ZERO) as Vector3
		var expected_y: float = _expected_ground_y(s_pos, elevated)
		pose_max_ground_dev = maxf(pose_max_ground_dev, maxf(0.0, s_pos.y - expected_y))
		t.assert_lte(absf(s_pos.y - expected_y), 0.0001, "sample_move_pose y must match interpolated ground exactly")
		var h_pos: Vector3 = s.get("holder_position", Vector3.ZERO) as Vector3
		pose_max_holder_y = maxf(pose_max_holder_y, absf(h_pos.y))
		var h_scale: Vector3 = s.get("holder_scale", Vector3.ONE) as Vector3
		pose_max_scale_dev = maxf(pose_max_scale_dev, absf(h_scale.y - 1.0))
		if h_scale.y < 0.96:
			saw_landing_squash = true
		pose_t += SAMPLE_DT
	t.assert_lte(pose_max_ground_dev, 0.03, "Whole unit must never hop above ground (got %.4f)" % pose_max_ground_dev)
	t.assert_lte(pose_max_holder_y, 0.03, "Sprite holder vertical bob must stay <= 0.03 (got %.4f)" % pose_max_holder_y)
	t.assert_lte(pose_max_holder_y, 0.021, "Sprite holder footfall bob should stay <= ~0.02 (got %.4f)" % pose_max_holder_y)
	t.assert_lte(pose_max_scale_dev, 0.07, "Footfall + landing squash should stay subtle")
	t.assert_true(saw_landing_squash, "Landing settle squash (0.94) should occur near destination")
	var end_sample: Dictionary = UnitView.sample_move_pose(elevated, timing_elev, pose_total, Vector3.RIGHT)
	t.assert_true(bool(end_sample.get("finished", false)), "Move pose sampler should report finished at duration")
	t.assert_eq(end_sample.get("position", Vector3.ZERO), elevated[elevated.size() - 1], "Final pose position must be exact")
	t.assert_eq(end_sample.get("holder_position", Vector3.ONE), Vector3.ZERO, "Final holder offset must be zero")
	t.assert_eq(end_sample.get("holder_scale", Vector3.ZERO), Vector3.ONE, "Final holder scale must be one")

	# 4. Live runtime motion state machine (same functions the tween invokes each frame).
	var container: Node3D = _make_container(tree, "MoveFeelGrounded")
	var bundle: Dictionary = _make_unit_view(tree, reg, container, elevated[0])
	var uv: UnitView = bundle["uv"] as UnitView
	var unit: UnitInstance = bundle["unit"] as UnitInstance
	var state: BattleState = bundle["state"] as BattleState
	var state_before: String = JSON.stringify(state.serialize_snapshot())
	var unit_before: String = JSON.stringify(unit.serialize())

	uv._sprite.flip_h = true
	var token: int = uv._setup_move_motion(elevated)
	t.assert_true(uv._is_animating, "UnitView should be animating while traversing")
	t.assert_true(uv._move_active, "Move state should be active while traversing")
	t.assert_false(uv._sprite.flip_h, "Starting a rightward (+x) stride should face right immediately")
	var max_ground_dev: float = 0.0
	var max_holder_y: float = 0.0
	var max_ground_height_err: float = 0.0
	var elapsed: float = 0.0
	var loop_guard: int = 0
	while elapsed <= uv._move_total_duration + 0.0001 and loop_guard < 1000:
		loop_guard += 1
		uv._apply_move_elapsed(minf(elapsed, uv._move_total_duration))
		var expected_y: float = _expected_ground_y(uv.position, elevated)
		max_ground_height_err = maxf(max_ground_height_err, absf(uv.position.y - expected_y))
		max_ground_dev = maxf(max_ground_dev, maxf(0.0, uv.position.y - expected_y))
		if uv._sprite_holder != null:
			max_holder_y = maxf(max_holder_y, absf(uv._sprite_holder.position.y))
		elapsed += SAMPLE_DT
	t.assert_lte(max_ground_dev, 0.03, "Whole unit must never hop above ground (got %.4f)" % max_ground_dev)
	t.assert_lte(max_ground_height_err, 0.0001, "Position.y must equal interpolated ground height at every sample")
	t.assert_lte(max_holder_y, 0.03, "Sprite holder vertical bob must stay <= 0.03 (got %.4f)" % max_holder_y)
	t.assert_lte(max_holder_y, 0.021, "Sprite holder footfall bob should stay <= ~0.02 (got %.4f)" % max_holder_y)
	t.assert_eq(uv._move_puffs_emitted, 4, "All four tile footfalls should trigger dust ticks")
	t.assert_true(uv._move_landed, "Destination landing settle should trigger once")
	uv._finish_move_motion(token)
	t.assert_false(uv._is_animating, "_is_animating must clear after move completes")
	t.assert_false(uv._move_active, "Move state must clear after move completes")
	t.assert_eq(uv.position, elevated[elevated.size() - 1], "Final position must snap exactly to last path point")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Sprite holder position must reset cleanly")
	t.assert_eq(uv._sprite_holder.rotation, Vector3.ZERO, "Sprite holder rotation must reset cleanly")
	t.assert_eq(uv._sprite_holder.scale, Vector3.ONE, "Sprite holder scale must reset cleanly")
	t.assert_eq(uv._visual_root.position, Vector3.ZERO, "VisualRoot position must stay clean")
	t.assert_eq(uv._visual_root.rotation, Vector3.ZERO, "VisualRoot rotation must stay clean")
	t.assert_eq(uv._visual_root.scale, Vector3.ONE, "VisualRoot scale must stay clean")
	t.assert_eq(uv._contact_shadow.scale, Vector3.ONE, "Contact shadow scale must reset cleanly")

	# Leftward follow-up updates facing mid-stride.
	var left_points: Array[Vector3] = [elevated[4], elevated[2]]
	var left_token: int = uv._setup_move_motion(left_points)
	uv._apply_move_elapsed(uv._move_duration * 0.25)
	t.assert_true(uv._sprite.flip_h, "Moving left should flip the sprite to face travel direction")
	uv._apply_move_elapsed(uv._move_total_duration)
	uv._finish_move_motion(left_token)
	t.assert_eq(uv.position, left_points[left_points.size() - 1], "Leftward move must finish exact")
	t.assert_false(uv._is_animating, "Leftward move must clear _is_animating")

	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		state_before,
		"Movement animation must not mutate BattleState"
	)
	t.assert_eq(JSON.stringify(unit.serialize()), unit_before, "Movement animation must not mutate UnitInstance")
	# Dust material/texture helper is available for runtime puffs without leaking nodes.
	t.assert_not_null(UnitView._get_dust_texture(), "Procedural dust puff texture should exist")
	_free_node(container)


func _test_unit_view_move_snap_and_skip(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	var points: Array[Vector3] = [
		Vector3(0.0, 0.6, 0.0),
		Vector3(1.0, 0.6, 0.0),
		Vector3(2.0, 0.9, 0.0),
		Vector3(3.0, 0.9, 0.0),
	]

	# 1. Detached (not in tree) instant snap path.
	var detached: UnitView = UnitView.new()
	detached.setup(unit, reg, Vector3.ZERO)
	detached._sprite_holder.position = Vector3(0.05, 0.04, 0.0)
	detached._sprite_holder.scale = Vector3(1.1, 0.9, 1.1)
	detached._visual_root.position = Vector3(0.2, 0.1, 0.0)
	detached._contact_shadow.scale = Vector3(1.2, 1.0, 1.2)
	detached.animate_move_path(points)
	t.assert_eq(detached.position, points[points.size() - 1], "Detached animate_move_path must snap to final point")
	t.assert_false(detached._is_animating, "Detached snap must not leave _is_animating")
	t.assert_eq(detached._sprite_holder.position, Vector3.ZERO, "Detached snap must clean holder position")
	t.assert_eq(detached._sprite_holder.scale, Vector3.ONE, "Detached snap must clean holder scale")
	t.assert_eq(detached._visual_root.position, Vector3.ZERO, "Detached snap must clean VisualRoot position")
	t.assert_eq(detached._contact_shadow.scale, Vector3.ONE, "Detached snap must clean contact shadow scale")
	detached.free()

	var container: Node3D = _make_container(tree, "MoveFeelSnap")
	var uv: UnitView = UnitView.new()
	container.add_child(uv)
	uv.setup(unit, reg, Vector3(0.0, 0.6, 0.0))

	# 2. Single-point path snaps exactly and leaves clean state.
	var single: Array[Vector3] = [Vector3(5.0, 0.75, 2.0)]
	uv.animate_move_path(single)
	t.assert_eq(uv.position, single[0], "Single-point path must snap exactly")
	t.assert_false(uv._is_animating, "Single-point snap must clear _is_animating")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Single-point snap must clean holder")

	# 3. Empty path is a safe no-op.
	uv.animate_move_path([])
	t.assert_eq(uv.position, single[0], "Empty path must not move the unit")

	# 4. Skip/reset mid-move cleans state and stops animation.
	var token_a: int = uv._setup_move_motion(points)
	uv._apply_move_elapsed(uv._move_duration * 0.3)
	t.assert_true(uv._is_animating, "Unit should still be mid-move before reset")
	uv.reset_visual_state()
	t.assert_false(uv._is_animating, "reset_visual_state mid-move must clear _is_animating")
	t.assert_false(uv._move_active, "reset_visual_state mid-move must clear move state")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Reset mid-move must clean sprite holder")
	t.assert_eq(uv._sprite_holder.rotation, Vector3.ZERO, "Reset mid-move must clean sprite holder rotation")
	t.assert_eq(uv._sprite_holder.scale, Vector3.ONE, "Reset mid-move must clean sprite holder scale")
	t.assert_eq(uv._visual_root.position, Vector3.ZERO, "Reset mid-move must clean VisualRoot")
	uv._finish_move_motion(token_a)
	t.assert_false(uv._is_animating, "Stale finish token after reset must be ignored")

	# 5. Starting a new move while another is active: new target wins, old token can't clobber.
	var points_b: Array[Vector3] = [
		Vector3(0.0, 0.6, 0.0),
		Vector3(0.0, 0.6, 1.0),
		Vector3(0.0, 0.6, 2.0),
	]
	uv.position = Vector3.ZERO
	var token_old: int = uv._setup_move_motion(points)
	var token_b: int = uv._setup_move_motion(points_b)
	uv._apply_move_elapsed(uv._move_total_duration)
	uv._finish_move_motion(token_old)
	t.assert_eq(uv.position, points_b[points_b.size() - 1], "Old token finish must not overwrite new move")
	t.assert_true(uv._is_animating, "Unit should still be animating until new token finishes")
	uv._finish_move_motion(token_b)
	t.assert_eq(uv.position, points_b[points_b.size() - 1], "New move must finish at its own final point")
	t.assert_false(uv._is_animating, "New move must end clean")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "New move must clean holder")

	# 6. Rollback-style hard sync mid-move cancels animation and restores clean transforms.
	uv._setup_move_motion(points)
	uv._apply_move_elapsed(uv._move_duration * 0.25)
	t.assert_true(uv._is_animating, "Unit should be animating before rollback sync")
	var sync_pos: Vector3 = Vector3(9.0, 0.65, 9.0)
	uv.sync_from_unit(unit, reg, sync_pos, true)
	t.assert_eq(uv.position, sync_pos, "Rollback sync mid-move must snap to authoritative position")
	t.assert_false(uv._is_animating, "Rollback sync mid-move must clear _is_animating")
	t.assert_false(uv._move_active, "Rollback sync mid-move must clear move state")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Rollback sync must clean holder position")
	t.assert_eq(uv._sprite_holder.rotation, Vector3.ZERO, "Rollback sync must clean holder rotation")
	t.assert_eq(uv._sprite_holder.scale, Vector3.ONE, "Rollback sync must clean holder scale")
	t.assert_eq(uv._contact_shadow.scale, Vector3.ONE, "Rollback sync must clean contact shadow scale")
	_free_node(container)


func _test_contact_shadow_grounding(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var container: Node3D = _make_container(tree, "MoveFeelShadow")
	var bundle: Dictionary = _make_unit_view(tree, reg, container, Vector3(1.5, 0.6, 1.5))
	var uv: UnitView = bundle["uv"] as UnitView
	var unit: UnitInstance = bundle["unit"] as UnitInstance

	var shadow: MeshInstance3D = uv._visual_root.get_node_or_null("ContactShadow") as MeshInstance3D
	t.assert_not_null(shadow, "VisualRoot must contain a ContactShadow node")
	if shadow == null:
		_free_node(container)
		return
	t.assert_true(shadow.visible, "Contact shadow should be visible on a living, unfogged unit")
	t.assert_gte(shadow.position.y, 0.041, "Contact shadow must sit above pedestal top (0.04) to avoid z-fighting")
	t.assert_lte(shadow.position.y, 0.06, "Contact shadow must stay tucked to the ground")
	var shadow_mesh: QuadMesh = shadow.mesh as QuadMesh
	t.assert_not_null(shadow_mesh, "Contact shadow should use a flattened QuadMesh decal")
	if shadow_mesh != null:
		t.assert_gte(shadow_mesh.size.x, 0.55, "Contact shadow width should be ~0.55-0.7 tiles")
		t.assert_lte(shadow_mesh.size.x, 0.72, "Contact shadow width should stay <= ~0.7 tiles")
		t.assert_gt(shadow_mesh.size.y, 0.1, "Contact shadow should be an elliptical footprint")
	var mat: StandardMaterial3D = shadow.material_override as StandardMaterial3D
	t.assert_not_null(mat, "Contact shadow should have a dedicated StandardMaterial3D")
	if mat != null:
		t.assert_eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "Contact shadow must be translucent")
		t.assert_eq(mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "Contact shadow must be unshaded")
		t.assert_eq(mat.cull_mode, BaseMaterial3D.CULL_DISABLED, "Contact shadow must be double-sided/cull-disabled")
		t.assert_eq(mat.depth_draw_mode, BaseMaterial3D.DEPTH_DRAW_DISABLED, "Contact shadow must not write depth")
		t.assert_lt(float(mat.render_priority), 0.0, "Contact shadow render priority should be low (under sprites/rings)")
		t.assert_gt(mat.albedo_color.a, 0.0, "Contact shadow must have visible alpha")
		t.assert_not_null(mat.albedo_texture, "Contact shadow must use a radial alpha-gradient texture")
	t.assert_eq(shadow.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Contact shadow must not cast shadows")
	t.assert_not_null(uv._visual_root.get_node_or_null("Pedestal"), "Pedestal node must remain present")
	t.assert_not_null(uv._visual_root.get_node_or_null("SelectionRing"), "Selection ring node must remain present")
	t.assert_not_null(uv._visual_root.get_node_or_null("HoverRing"), "Hover ring node must remain present")

	# Fog hide/reveal toggles explicit contact shadow visibility.
	uv.set_fog_hidden(true)
	t.assert_false(uv.visible, "Fog hidden must hide UnitView")
	t.assert_false(shadow.visible, "Fog hidden must hide contact shadow")
	uv.set_fog_hidden(false)
	t.assert_true(uv.visible, "Fog reveal must restore UnitView")
	t.assert_true(shadow.visible, "Fog reveal must restore contact shadow")

	# Defeat hides the shadow; revive/sync restores it and resets its style.
	uv.play_defeat()
	t.assert_false(shadow.visible, "Play_defeat must hide contact shadow immediately")
	t.assert_false(uv._is_alive, "Play_defeat must mark view dead")
	t.assert_false(uv.visible, "Detached defeat guard must hide UnitView")
	uv.sync_from_unit(unit, reg, Vector3(1.5, 0.6, 1.5), true)
	t.assert_true(uv.visible, "Revive sync should restore visibility")
	t.assert_true(shadow.visible, "Revive sync should restore contact shadow visibility")
	t.assert_eq(shadow.scale, Vector3.ONE, "Revive sync should reset contact shadow scale")
	if mat != null:
		t.assert_true(
			absf(mat.albedo_color.a - UnitView.CONTACT_SHADOW_ALPHA) < 0.001,
			"Revive sync should restore contact shadow base alpha"
		)

	# Reset restores base shadow style/visibility too.
	shadow.scale = Vector3(1.3, 1.0, 1.3)
	uv.reset_visual_state()
	t.assert_eq(shadow.scale, Vector3.ONE, "reset_visual_state must restore contact shadow scale")
	t.assert_true(shadow.visible, "reset_visual_state must keep living contact shadow visible")
	_free_node(container)


func _test_idle_planted(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var container: Node3D = _make_container(tree, "MoveFeelIdle")
	var bundle: Dictionary = _make_unit_view(tree, reg, container, Vector3(2.0, 0.6, 2.0))
	var uv: UnitView = bundle["uv"] as UnitView
	var origin: Vector3 = uv.position
	var max_pos_drift: float = 0.0
	var max_holder_y: float = 0.0
	var max_scale_y_dev: float = 0.0
	var max_sway: float = 0.0
	for _i: int in range(360):
		uv._process(0.016)
		max_pos_drift = maxf(max_pos_drift, absf(uv.position.y - origin.y))
		max_holder_y = maxf(max_holder_y, absf(uv._sprite_holder.position.y))
		max_scale_y_dev = maxf(max_scale_y_dev, absf(uv._sprite_holder.scale.y - 1.0))
		max_sway = maxf(max_sway, absf(uv._sprite_holder.rotation.z))
	t.assert_lte(max_pos_drift, 0.0001, "Idle processing must not drift unit position")
	t.assert_lte(max_holder_y, 0.008, "Idle must not vertically bob the sprite holder (got %.4f)" % max_holder_y)
	t.assert_lte(max_scale_y_dev, 0.008, "Idle breathing scale must stay <= ~0.006 (got %.4f)" % max_scale_y_dev)
	t.assert_gt(max_scale_y_dev, 0.0005, "Idle should still show subtle scale-only breathing")
	t.assert_lte(max_sway, 0.02, "Idle sway rotation must stay subtle")
	_free_node(container)


func _test_lunge_and_dodge_grounded(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var container: Node3D = _make_container(tree, "MoveFeelActions")
	var origin: Vector3 = Vector3(1.0, 0.6, 1.0)
	var bundle: Dictionary = _make_unit_view(tree, reg, container, origin)
	var uv: UnitView = bundle["uv"] as UnitView

	# 1. Elevated-target lunge: stays within +/-0.03 y trim, dashes horizontally, restores exactly.
	var target_local: Vector3 = Vector3(2.0, 1.45, 1.0)
	uv._lunge_origin = origin
	uv._lunge_target_local = target_local
	uv._lunge_cam_right = Vector3.RIGHT
	var geometry: Dictionary = UnitView.compute_lunge_geometry(origin, target_local, Vector3.RIGHT)
	var max_y_dev: float = 0.0
	var max_holder_y: float = 0.0
	var max_x_travel: float = 0.0
	var max_scale_dev: float = 0.0
	var lunge_t: float = 0.0
	while lunge_t <= UnitView.LUNGE_TOTAL_TIME + 0.0001:
		uv._apply_lunge_elapsed(minf(lunge_t, UnitView.LUNGE_TOTAL_TIME))
		max_y_dev = maxf(max_y_dev, absf(uv.position.y - origin.y))
		max_x_travel = maxf(max_x_travel, uv.position.x - origin.x)
		max_holder_y = maxf(max_holder_y, absf(uv._sprite_holder.position.y))
		max_scale_dev = maxf(max_scale_dev, absf(uv._sprite_holder.scale.y - 1.0))
		lunge_t += SAMPLE_DT
	t.assert_lte(max_y_dev, 0.06, "Lunge must stay near ground (max y dev %.4f)" % max_y_dev)
	t.assert_lte(max_y_dev, 0.031, "Elevated lunge y trim must stay <= 0.03 (got %.4f)" % max_y_dev)
	t.assert_lte(max_holder_y, 0.03, "Lunge must not lift the sprite holder")
	t.assert_lte(max_scale_dev, 0.07, "Lunge crouch/dash squash should stay subtle")
	t.assert_gt(max_x_travel, 0.2, "Lunge should still visibly dash toward target")
	uv._apply_lunge_elapsed(UnitView.LUNGE_TOTAL_TIME)
	t.assert_eq(uv.position, origin, "Lunge final sample must return to exact origin")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Lunge final sample must clean holder position")
	t.assert_eq(uv._sprite_holder.rotation, Vector3.ZERO, "Lunge final sample must clean holder rotation")
	t.assert_eq(uv._sprite_holder.scale, Vector3.ONE, "Lunge final sample must clean holder scale")
	t.assert_eq(uv._contact_shadow.scale, Vector3.ONE, "Lunge final sample must clean contact shadow scale")
	var end_lunge: Dictionary = UnitView.sample_lunge_pose(geometry, UnitView.LUNGE_TOTAL_TIME)
	t.assert_true(bool(end_lunge.get("finished", false)), "Lunge sampler should report finished at duration")

	# 1b. Same-elevation lunge uses zero vertical lift.
	var flat_geom: Dictionary = UnitView.compute_lunge_geometry(origin, Vector3(0.0, origin.y, 1.0), Vector3.RIGHT)
	var flat_end: Dictionary = UnitView.sample_lunge_pose(flat_geom, UnitView.LUNGE_TOTAL_TIME * 0.5)
	t.assert_true(absf((flat_end.get("position", Vector3.ZERO) as Vector3).y - origin.y) < 0.0001, "Flat lunge must keep y locked")

	# 2. Dodge: grounded side slide, zero vertical hop, exact restore.
	for side: float in [1.0, -1.0]:
		uv._dodge_side = side
		var max_dodge_y: float = 0.0
		var max_dodge_holder_y: float = 0.0
		var max_slide_x: float = 0.0
		var dodge_t: float = 0.0
		while dodge_t <= UnitView.DODGE_TOTAL_TIME + 0.0001:
			uv._apply_dodge_elapsed(minf(dodge_t, UnitView.DODGE_TOTAL_TIME))
			max_dodge_y = maxf(max_dodge_y, absf(uv._visual_root.position.y))
			max_dodge_holder_y = maxf(max_dodge_holder_y, absf(uv._sprite_holder.position.y))
			max_slide_x = maxf(max_slide_x, absf(uv._visual_root.position.x))
			dodge_t += SAMPLE_DT
		t.assert_lte(max_dodge_y, 0.03, "Dodge must not hop vertically (got %.4f)" % max_dodge_y)
		t.assert_lte(max_dodge_holder_y, 0.03, "Dodge must keep sprite holder grounded (got %.4f)" % max_dodge_holder_y)
		t.assert_gt(max_slide_x, 0.05, "Dodge should visibly slide sideways along the ground")
		uv._apply_dodge_elapsed(UnitView.DODGE_TOTAL_TIME)
		t.assert_eq(uv.position, origin, "Dodge must not change unit position")
		t.assert_eq(uv._visual_root.position, Vector3.ZERO, "Dodge final pose must restore VisualRoot position")
		t.assert_eq(uv._visual_root.rotation, Vector3.ZERO, "Dodge final pose must restore VisualRoot rotation")
		t.assert_eq(uv._visual_root.scale, Vector3.ONE, "Dodge final pose must restore VisualRoot scale")
		t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Dodge final pose must clean holder position")
		t.assert_eq(uv._sprite_holder.rotation, Vector3.ZERO, "Dodge final pose must clean holder rotation")
		t.assert_eq(uv._sprite_holder.scale, Vector3.ONE, "Dodge final pose must clean holder scale")
		t.assert_eq(uv._contact_shadow.scale, Vector3.ONE, "Dodge final pose must clean contact shadow scale")
		var end_dodge: Dictionary = UnitView.sample_dodge_pose(side, UnitView.DODGE_TOTAL_TIME)
		t.assert_true(bool(end_dodge.get("finished", false)), "Dodge sampler should report finished at duration")

	# 3. Spawn-in: grounded drop onto planted shadow, no VisualRoot lift, exact landing.
	var spawn_t: float = 0.0
	var max_spawn_root_y: float = 0.0
	var max_spawn_holder_y: float = 0.0
	while spawn_t <= UnitView.SPAWN_TOTAL_TIME + 0.0001:
		uv._apply_spawn_elapsed(minf(spawn_t, UnitView.SPAWN_TOTAL_TIME))
		max_spawn_root_y = maxf(max_spawn_root_y, absf(uv._visual_root.position.y))
		max_spawn_holder_y = maxf(max_spawn_holder_y, absf(uv._sprite_holder.position.y))
		spawn_t += SAMPLE_DT
	t.assert_lte(max_spawn_root_y, 0.0001, "Spawn-in must not lift VisualRoot off the ground")
	t.assert_lte(max_spawn_holder_y, UnitView.SPAWN_DROP_HEIGHT + 0.001, "Spawn drop height should stay short/grounded")
	uv._apply_spawn_elapsed(UnitView.SPAWN_TOTAL_TIME)
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Spawn-in must land exactly on ground")
	t.assert_eq(uv._sprite_holder.scale, Vector3.ONE, "Spawn-in must reset holder scale")
	t.assert_eq(uv._visual_root.scale, Vector3.ONE, "Spawn-in must not shrink VisualRoot")
	t.assert_eq(uv._contact_shadow.scale, Vector3.ONE, "Spawn-in must reset contact shadow scale")
	var end_spawn: Dictionary = UnitView.sample_spawn_pose(UnitView.SPAWN_TOTAL_TIME)
	t.assert_true(bool(end_spawn.get("finished", false)), "Spawn sampler should report finished at duration")
	t.assert_lte(UnitView.SPAWN_TOTAL_TIME, 0.35, "Spawn-in should be short and snappy (<= 0.35s)")
	_free_node(container)


func _test_presenter_fog_hidden_move_and_reinforcements(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "dusk_marsh", 909)
	t.assert_true(state.is_fog_enabled(), "dusk_marsh should enable fog of war")
	var boss: UnitInstance = state.get_unit("marsh_boss")
	t.assert_not_null(boss, "marsh_boss should exist on dusk_marsh")
	if boss == null:
		return
	var start_tile: Vector2i = boss.pos
	t.assert_false(state.is_unit_visible_to_player("marsh_boss"), "marsh_boss should start hidden in fog")

	var dest_tile: Vector2i = start_tile
	var found_dest: bool = false
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var candidate: Vector2i = start_tile + dir
		if state.grid.is_in_bounds(candidate) and not state.is_tile_visible(candidate, "player"):
			dest_tile = candidate
			found_dest = true
			break
	t.assert_true(found_dest, "Should find a fog-hidden adjacent tile for hidden enemy movement")
	if not found_dest:
		return

	var board: BoardView = BoardView.new()
	tree.root.add_child(board)
	board.build_from_state(state)
	board.set_fog_visibility(
		state.get_visible_tiles("player"),
		state.get_explored_tiles(),
		true
	)
	var uv: UnitView = board.get_unit_view("marsh_boss")
	t.assert_not_null(uv, "Board should create a view for marsh_boss")
	if uv == null:
		_free_node(board)
		return
	t.assert_true(uv.is_fog_hidden(), "Hidden enemy view should start fog-hidden")
	t.assert_false(uv.visible, "Hidden enemy view should start invisible")
	var cam: TacticalCamera = board.get_camera()
	t.assert_not_null(cam, "Board camera should be available")
	var focus_before_move: Vector3 = cam.get_target_focus() if cam != null else Vector3.ZERO

	boss.pos = dest_tile
	var hidden_path: Array[Vector2i] = [start_tile, dest_tile]
	var event: Dictionary = {
		"type": "unit_moved",
		"unit_id": "marsh_boss",
		"path": hidden_path,
	}
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	presenter.fast_mode = false
	var snap_before_move: String = JSON.stringify(state.serialize_snapshot())
	presenter._handle_unit_moved(event, board, null)
	t.assert_eq(
		uv.position,
		board.get_tile_surface_world_pos(dest_tile),
		"Hidden enemy movement must silently update its world position"
	)
	t.assert_true(uv.is_fog_hidden(), "Hidden enemy movement must keep the view fog-hidden")
	t.assert_false(uv.visible, "Hidden enemy movement must not reveal its UnitView")
	t.assert_false(uv._is_animating, "Hidden enemy movement must not animate")
	t.assert_eq(uv._active_popup_count, 0, "Hidden enemy movement must not spawn popups")
	if cam != null:
		t.assert_eq(
			cam.get_target_focus(),
			focus_before_move,
			"Hidden enemy movement must not pan/focus the camera"
		)
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snap_before_move,
		"Hidden enemy movement presentation must remain read-only"
	)

	# Hidden reinforcements: no focus leak, no spawn popup/banner, view stays fog-hidden.
	var reinf_tile: Vector2i = dest_tile
	var found_hidden: bool = false
	for y: int in range(state.grid.height):
		for x: int in range(state.grid.width):
			var tile: Vector2i = Vector2i(x, y)
			if tile != boss.pos and not state.is_tile_visible(tile, "player"):
				reinf_tile = tile
				found_hidden = true
				break
		if found_hidden:
			break
	t.assert_true(found_hidden, "Should find a fog-hidden tile for hidden reinforcement spawn")
	var reinf_id: String = "fog_hidden_reinforcement"
	var spawn: Dictionary = {
		"unit_id": reinf_id,
		"character_id": "brigand_1",
		"faction": "enemy",
		"x": reinf_tile.x,
		"y": reinf_tile.y,
	}
	var reinf_unit: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
	t.assert_not_null(reinf_unit, "Synthetic hidden reinforcement should instantiate")
	if reinf_unit == null:
		presenter.free()
		_free_node(board)
		return
	state.units[reinf_id] = reinf_unit
	state.unit_order.append(reinf_id)
	t.assert_false(
		state.is_unit_visible_to_player(reinf_id),
		"Reinforcement placed in fog should be hidden from player"
	)
	t.assert_null(board.get_unit_view(reinf_id), "Reinforcement view should not exist before arrival")
	var focus_before_reinf: Vector3 = cam.get_target_focus() if cam != null else Vector3.ZERO
	var reinf_event: Dictionary = {
		"type": "reinforcements_arrived",
		"turn": 1,
		"faction": "enemy",
		"unit_ids": [reinf_id],
	}
	presenter._handle_reinforcements_arrived(reinf_event, state, board, null)
	var reinf_view: UnitView = board.get_unit_view(reinf_id)
	t.assert_not_null(reinf_view, "Board sync should create the reinforcement view")
	if reinf_view != null:
		t.assert_true(
			reinf_view.is_fog_hidden(),
			"Hidden reinforcement view must be marked fog-hidden"
		)
		t.assert_false(
			reinf_view.visible,
			"Hidden reinforcement view must never leak visibility"
		)
		t.assert_eq(
			reinf_view._active_popup_count,
			0,
			"Hidden reinforcement must not spawn a REINFORCEMENTS popup"
		)
	if cam != null:
		t.assert_eq(
			cam.get_target_focus(),
			focus_before_reinf,
			"Hidden reinforcement must not pan/focus the camera"
		)
	presenter.free()
	_free_node(board)


func _pick_far_reachable_destination(state: BattleState, unit_id: String) -> Vector2i:
	var unit: UnitInstance = state.get_unit(unit_id)
	var origin: Vector2i = unit.pos if unit != null else Vector2i.ZERO
	var reachable: Dictionary = state.get_reachable_tiles(unit_id)
	var best_tile: Vector2i = origin
	var best_dist: int = -1
	for key: Variant in reachable.keys():
		var tile: Vector2i = key as Vector2i
		if tile == origin:
			continue
		var path: Array[Vector2i] = state.find_move_path(unit_id, tile)
		if path.size() < 2:
			continue
		var dist: int = absi(tile.x - origin.x) + absi(tile.y - origin.y)
		if dist > best_dist:
			best_dist = dist
			best_tile = tile
	return best_tile


func _find_unit_moved_event(events: Array, unit_id: String) -> Dictionary:
	for entry: Variant in events:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		if String(d.get("type", "")) == "unit_moved" and String(d.get("unit_id", "")) == unit_id:
			return d
	return {}


func _test_presenter_unit_moved(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return

	# --- Non-fast presenter path (detached board -> guarded sync completion in headless runner) ---
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 4242)
	var unit_id: String = "player_1"
	var unit: UnitInstance = state.get_unit(unit_id)
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return
	var board: BoardView = BoardView.new()
	board.build_from_state(state)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	presenter.fast_mode = false

	var start_tile: Vector2i = unit.pos
	var dest_tile: Vector2i = _pick_far_reachable_destination(state, unit_id)
	t.assert_ne(dest_tile, start_tile, "demo_skirmish player_1 should have a reachable move destination")
	var path: Array[Vector2i] = state.find_move_path(unit_id, dest_tile)
	t.assert_gte(float(path.size()), 2.0, "find_move_path should return a multi-tile path")
	var move_res: Dictionary = state.execute(BattleCommand.move(unit_id, path))
	t.assert_true(bool(move_res.get("ok", false)), "Move command should succeed: %s" % str(move_res.get("error", "")))
	var moved_event: Dictionary = _find_unit_moved_event(move_res.get("events", []) as Array, unit_id)
	if moved_event.is_empty():
		moved_event = { "type": "unit_moved", "unit_id": unit_id, "path": path }

	var uv: UnitView = board.get_unit_view(unit_id)
	t.assert_not_null(uv, "BoardView should have a UnitView for player_1")
	if uv == null:
		presenter.free()
		board.free()
		return
	var expected_final_world: Vector3 = board.get_tile_surface_world_pos(dest_tile)
	var snapshot_before: String = JSON.stringify(state.serialize_snapshot())
	presenter._handle_unit_moved(moved_event, board, null)
	t.assert_eq(uv.position, expected_final_world, "Non-fast _handle_unit_moved must land exactly on destination tile surface")
	t.assert_false(uv._is_animating, "Non-fast _handle_unit_moved must leave UnitView idle/complete")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "Presenter movement must leave holder clean")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Non-fast _handle_unit_moved must remain read-only"
	)

	# --- Fast mode via play_events syncs board view instantly and remains read-only ---
	presenter.fast_mode = true
	presenter.play_events([moved_event], state, board, null)
	t.assert_eq(uv.position, board.get_tile_surface_world_pos(dest_tile), "Fast presenter should snap view to state destination")
	t.assert_false(uv._is_animating, "Fast presenter path must not animate")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before,
		"Fast _handle_unit_moved must remain read-only"
	)

	# --- Non-fast play_events on an in-tree-root board (still pre-tree in runner) stays read-only ---
	var state2: BattleState = BattleState.new()
	state2.setup(reg, "demo_skirmish", 4243)
	var unit2: UnitInstance = state2.get_unit(unit_id)
	var dest2: Vector2i = _pick_far_reachable_destination(state2, unit_id)
	var path2: Array[Vector2i] = state2.find_move_path(unit_id, dest2)
	var res2: Dictionary = state2.execute(BattleCommand.move(unit_id, path2))
	t.assert_true(bool(res2.get("ok", false)), "Second move command should succeed")
	var event2: Dictionary = _find_unit_moved_event(res2.get("events", []) as Array, unit_id)
	if event2.is_empty():
		event2 = { "type": "unit_moved", "unit_id": unit_id, "path": path2 }
	t.assert_true(unit2 != null, "Second state should expose player_1")
	var board2: BoardView = BoardView.new()
	tree.root.add_child(board2)
	board2.build_from_state(state2)
	var presenter2: OnMapCombatPresenter = OnMapCombatPresenter.new()
	tree.root.add_child(presenter2)
	presenter2.bind_context(state2, board2, null)
	presenter2.fast_mode = false
	var snap2: String = JSON.stringify(state2.serialize_snapshot())
	presenter2.play_events([event2], state2, board2, null)
	var uv2: UnitView = board2.get_unit_view(unit_id)
	t.assert_not_null(uv2, "BoardView2 should expose player_1 view")
	if uv2 != null:
		t.assert_eq(
			uv2.position,
			board2.get_tile_surface_world_pos(path2[path2.size() - 1]),
			"Non-fast play_events must move UnitView to final tile surface"
		)
		t.assert_false(uv2._is_animating, "Non-fast play_events must complete with idle UnitView")
	t.assert_eq(
		JSON.stringify(state2.serialize_snapshot()),
		snap2,
		"Non-fast play_events must not mutate BattleState"
	)

	_free_node(presenter)
	_free_node(board)
	_free_node(presenter2)
	_free_node(board2)
