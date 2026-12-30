extends RefCounted
## Headless tests for FormationPrepPanel (Turn-1 Formation Prep & Squad Overview).
## Verifies read-only listing, swap intent signaling, cancel layering, inspect intent,
## and zero orphan leaks on mount/unmount.

const FORMATION_PREP_SCRIPT: GDScript = preload("res://src/ui/formation_prep_panel.gd")
const EXPECTED_TITLE: String = "Formation & squad prep — turn 1"
const EXPECTED_SUBTITLE: String = "Select two unmoved units to swap starting tiles, or inspect loadouts."


func run_tests(t: TestContext) -> void:
	t.run_case("formation_prep_configure_lists_living_player_units_cleanly", func() -> void:
		_test_configure_lists_player_units(t)
	)
	t.run_case("formation_prep_select_two_units_emits_swap_without_mutating_state", func() -> void:
		_test_select_two_emits_swap(t)
	)
	t.run_case("formation_prep_cancel_clears_selection_before_closing", func() -> void:
		_test_cancel_clears_before_closed(t)
	)
	t.run_case("formation_prep_inspect_requested_emits_for_selected_unit", func() -> void:
		_test_inspect_requested(t)
	)
	t.run_case("formation_prep_rebuilds_for_a_new_skin", func() -> void:
		_test_rebuild_for_new_skin(t)
	)
	t.run_case("formation_prep_mount_unmount_zero_orphan_leaks", func() -> void:
		_test_mount_unmount_cleanup(t)
	)


func _setup_battle(t: TestContext) -> Dictionary:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return {}
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	t.assert_not_null(state.get_unit("player_1"), "demo_skirmish should contain player_1")
	return {
		"registry": registry,
		"state": state,
	}


func _mount(node: Node, t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return
	tree.root.add_child(node)
	if not node.is_node_ready() and node.has_method("_ready"):
		node.call("_ready")


func _unmount(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node == null:
		return
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_label_texts(child, out)


func _count_label_with_text(node: Node, text: String) -> int:
	var labels: Array[String] = []
	_collect_label_texts(node, labels)
	var count: int = 0
	for lbl: String in labels:
		if lbl == text:
			count += 1
	return count


func _test_configure_lists_player_units(t: TestContext) -> void:
	var setup: Dictionary = _setup_battle(t)
	if setup.is_empty():
		return
	var registry: DataRegistry = setup["registry"] as DataRegistry
	var state: BattleState = setup["state"] as BattleState

	var expected_ids: Array[String] = []
	for unit: UnitInstance in state.get_faction_units("player", true):
		expected_ids.append(unit.unit_id)

	var snapshot_before: String = JSON.stringify(state.serialize_snapshot())
	var panel: Variant = FORMATION_PREP_SCRIPT.new()
	t.assert_true(panel.blocks_board_input, "FormationPrepPanel should block board input")
	panel.configure(state, registry)

	t.assert_eq(panel._title_label.text, EXPECTED_TITLE, "Header title text")
	t.assert_eq(panel._subtitle_label.text, EXPECTED_SUBTITLE, "Header subtitle text")
	t.assert_true(panel._scroll.follow_focus, "Unit list ScrollContainer should follow focus")
	t.assert_lte(panel._panel.custom_minimum_size.x, 1280.0, "Modal width should fit inside 1280")
	t.assert_lte(panel._panel.custom_minimum_size.y, 720.0, "Modal height should fit inside 720")

	var listed: Array[String] = panel.get_listed_unit_ids()
	t.assert_eq(listed, expected_ids, "Should list every living player unit in state order")
	t.assert_eq(listed.size(), 5, "demo_skirmish should list 5 player units")
	for uid: String in listed:
		t.assert_false(uid.begins_with("enemy"), "Enemy units must not be listed: %s" % uid)
		t.assert_true(panel._row_buttons_by_id.has(uid), "Row button should exist for %s" % uid)
	t.assert_eq(panel._list_vbox.get_child_count(), expected_ids.size(), "List container should hold one row per player unit")

	var label_texts: Array[String] = []
	_collect_label_texts(panel, label_texts)
	for uid: String in expected_ids:
		var unit: UnitInstance = state.get_unit(uid)
		var display_name: String = unit.display_name if unit.display_name != "" else unit.unit_id
		t.assert_true(label_texts.has(display_name), "Row should show unit name %s" % display_name)
		t.assert_true(label_texts.has("Lv %d" % maxi(1, unit.level)), "Row should show level for %s" % uid)
		var hp_text: String = "%d/%d" % [unit.hp, unit.get_max_hp(registry)]
		t.assert_true(label_texts.has(hp_text), "Row should show HP %s for %s" % [hp_text, uid])
		var tile_text: String = "(%d, %d)" % [unit.pos.x, unit.pos.y]
		t.assert_true(label_texts.has(tile_text), "Row should show tile %s for %s" % [tile_text, uid])
		var class_def: ClassDef = registry.get_class_def(unit.active_class_id)
		var class_text: String = class_def.name if class_def != null else unit.active_class_id
		t.assert_true(label_texts.has(class_text), "Row should show class %s for %s" % [class_text, uid])
	t.assert_eq(_count_label_with_text(panel, "Ready"), expected_ids.size(), "All fresh units should show Ready")

	var snapshot_after: String = JSON.stringify(state.serialize_snapshot())
	t.assert_eq(snapshot_after, snapshot_before, "Configure/list must not mutate BattleState")
	panel.free()


func _test_select_two_emits_swap(t: TestContext) -> void:
	var setup: Dictionary = _setup_battle(t)
	if setup.is_empty():
		return
	var registry: DataRegistry = setup["registry"] as DataRegistry
	var state: BattleState = setup["state"] as BattleState
	var panel: Variant = FORMATION_PREP_SCRIPT.new()
	_mount(panel, t)
	panel.configure(state, registry)

	var swaps: Array = []
	panel.swap_requested.connect(func(a_id: String, b_id: String) -> void:
		swaps.append([a_id, b_id])
	)
	var snapshot_before: String = JSON.stringify(state.serialize_snapshot())

	# Default focus sits on the first row; confirm selects it.
	t.assert_true(panel.handle_semantic_action("confirm"), "confirm should be handled")
	t.assert_eq(panel.get_selected_unit_id(), "player_1", "First confirm selects player_1")
	var p1: UnitInstance = state.get_unit("player_1")
	t.assert_eq(
		panel._prompt_label.text,
		"Select a second unit to swap with %s..." % p1.display_name,
		"Prompt should name the pending swap partner"
	)

	# Move to next row and confirm: emits swap_requested and clears selection.
	t.assert_true(panel.handle_semantic_action("move_down"), "move_down should be handled")
	t.assert_true(panel.handle_semantic_action("confirm"), "second confirm should be handled")
	t.assert_eq(swaps.size(), 1, "Selecting two distinct unmoved units should emit swap_requested once")
	if swaps.size() == 1:
		t.assert_eq(swaps[0], ["player_1", "player_2"], "swap_requested should carry first and second unit ids")
	t.assert_eq(panel.get_selected_unit_id(), "", "Selection should clear after swap_requested emits")

	var snapshot_after: String = JSON.stringify(state.serialize_snapshot())
	t.assert_eq(snapshot_after, snapshot_before, "Swap selection must not mutate BattleState")

	# Clicking the same unit twice selects then deselects without emitting.
	var p3_btn: Button = panel._row_buttons_by_id.get("player_3") as Button
	t.assert_not_null(p3_btn, "player_3 row button should exist")
	if p3_btn != null:
		p3_btn.pressed.emit()
		t.assert_eq(panel.get_selected_unit_id(), "player_3", "Clicking a row selects that unit")
		p3_btn.pressed.emit()
		t.assert_eq(panel.get_selected_unit_id(), "", "Clicking the same row again deselects it")
	t.assert_eq(swaps.size(), 1, "Deselecting should not emit swap_requested")

	# Moved units cannot enter swap selection.
	var p3: UnitInstance = state.get_unit("player_3")
	p3.has_moved = true
	if p3_btn != null:
		p3_btn.pressed.emit()
	t.assert_eq(panel.get_selected_unit_id(), "", "Moved units should not become swap selection")
	p3.has_moved = false

	# Selecting two units via direct signal-style clicks emits swap.
	var p4_btn: Button = panel._row_buttons_by_id.get("player_4") as Button
	var p5_btn: Button = panel._row_buttons_by_id.get("player_5") as Button
	if p4_btn != null and p5_btn != null:
		p4_btn.pressed.emit()
		p5_btn.pressed.emit()
	t.assert_eq(swaps.size(), 2, "Direct row clicks should emit swap_requested")
	if swaps.size() == 2:
		t.assert_eq(swaps[1], ["player_4", "player_5"], "Click swap should carry clicked unit ids")

	_unmount(panel)


func _test_cancel_clears_before_closed(t: TestContext) -> void:
	var setup: Dictionary = _setup_battle(t)
	if setup.is_empty():
		return
	var registry: DataRegistry = setup["registry"] as DataRegistry
	var state: BattleState = setup["state"] as BattleState
	var panel: Variant = FORMATION_PREP_SCRIPT.new()
	_mount(panel, t)
	panel.configure(state, registry)

	var closed_events: Array = []
	panel.closed.connect(func() -> void:
		closed_events.append(true)
	)

	panel.handle_semantic_action("confirm")
	t.assert_eq(panel.get_selected_unit_id(), "player_1", "player_1 should be pending swap selection")

	t.assert_true(panel.handle_semantic_action("cancel"), "cancel should be handled")
	t.assert_eq(panel.get_selected_unit_id(), "", "First cancel should clear pending swap selection")
	t.assert_eq(closed_events.size(), 0, "First cancel must not emit closed while clearing selection")

	t.assert_true(panel.handle_semantic_action("cancel"), "second cancel should be handled")
	t.assert_eq(closed_events.size(), 1, "Second cancel should emit closed")
	t.assert_eq(panel.get_selected_unit_id(), "", "Selection remains cleared after closing")
	_unmount(panel)


func _test_inspect_requested(t: TestContext) -> void:
	var setup: Dictionary = _setup_battle(t)
	if setup.is_empty():
		return
	var registry: DataRegistry = setup["registry"] as DataRegistry
	var state: BattleState = setup["state"] as BattleState
	var panel: Variant = FORMATION_PREP_SCRIPT.new()
	_mount(panel, t)
	panel.configure(state, registry)

	var inspected: Array[String] = []
	panel.inspect_requested.connect(func(unit_id: String) -> void:
		inspected.append(unit_id)
	)

	var p2_btn: Button = panel._row_buttons_by_id.get("player_2") as Button
	t.assert_not_null(p2_btn, "player_2 row button should exist")
	if p2_btn != null:
		p2_btn.pressed.emit()
	t.assert_eq(panel.get_selected_unit_id(), "player_2", "player_2 should be selected")

	t.assert_true(panel.handle_semantic_action("inspect"), "inspect semantic action should be handled")
	t.assert_eq(inspected.size(), 1, "inspect semantic action should emit inspect_requested")
	if inspected.size() >= 1:
		t.assert_eq(inspected[0], "player_2", "inspect_requested should target selected unit")

	t.assert_false(panel._inspect_btn.disabled, "Inspect Selected button should be enabled with selection")
	panel._inspect_btn.pressed.emit()
	t.assert_eq(inspected.size(), 2, "Inspect Selected button should emit inspect_requested")
	if inspected.size() >= 2:
		t.assert_eq(inspected[1], "player_2", "Inspect Selected button should target selected unit")

	# Deselecting falls back to focused row for inspection.
	if p2_btn != null:
		p2_btn.pressed.emit()
	t.assert_eq(panel.get_selected_unit_id(), "", "Second click deselects player_2")
	t.assert_true(panel.handle_semantic_action("inspect"), "inspect should still resolve focused unit")
	t.assert_eq(inspected.size(), 3, "inspect should emit using focused unit when none selected")
	if inspected.size() >= 3:
		t.assert_eq(inspected[2], "player_2", "Focused row unit id should be inspected")

	t.assert_false(panel.handle_semantic_action("unhandled_action"), "Unknown semantic action returns false")
	_unmount(panel)


func _test_rebuild_for_new_skin(t: TestContext) -> void:
	var setup: Dictionary = _setup_battle(t)
	if setup.is_empty():
		return
	var registry: DataRegistry = setup["registry"] as DataRegistry
	var skin_before: String = TacticalUiTheme.skin_id()
	var panel: FormationPrepPanel = FORMATION_PREP_SCRIPT.new()
	panel.configure(setup["state"] as BattleState, registry)
	panel.handle_semantic_action("confirm")
	panel.handle_semantic_action("move_down")
	var labels_before: Array[String] = []
	_collect_label_texts(panel, labels_before)
	var old_row_id: int = (panel._row_buttons_by_id["player_1"] as Button).get_instance_id()
	TacticalUiTheme.apply_skin(registry.get_ui_skin("manuscript"))
	var labels_after: Array[String] = []
	_collect_label_texts(panel, labels_after)
	t.assert_ne((panel._row_buttons_by_id["player_1"] as Button).get_instance_id(), old_row_id, "A new skin should rebuild the rows")
	t.assert_eq(labels_after, labels_before, "The rebuilt screen should show the same texts")
	t.assert_eq(panel.get_selected_unit_id(), "player_1", "A rebuild should keep the chosen unit")
	t.assert_true((panel._row_buttons_by_id["player_1"] as Button).button_pressed, "The chosen row should stay highlighted")
	t.assert_eq(panel._focused_control, panel._row_buttons_by_id["player_2"], "A rebuild should keep the focus")
	panel.free()
	TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_before))


func _test_mount_unmount_cleanup(t: TestContext) -> void:
	var setup: Dictionary = _setup_battle(t)
	if setup.is_empty():
		return
	var registry: DataRegistry = setup["registry"] as DataRegistry
	var state: BattleState = setup["state"] as BattleState

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "SceneTree should exist")
	if tree == null or tree.root == null:
		return
	var root_children_before: int = tree.root.get_child_count()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var panel: Variant = FORMATION_PREP_SCRIPT.new()
	_mount(panel, t)
	panel.configure(state, registry)
	panel.configure(state, registry)
	t.assert_eq(panel._list_vbox.get_child_count(), 5, "Reconfigure should keep one row per player unit")
	t.assert_eq(panel.get_listed_unit_ids().size(), 5, "Reconfigure should keep player unit list intact")

	panel.handle_semantic_action("confirm")
	panel.handle_semantic_action("move_down")
	panel.handle_semantic_action("inspect")
	panel.handle_semantic_action("cancel")

	_unmount(panel)
	t.assert_false(is_instance_valid(panel), "Panel should be freed after unmount")
	t.assert_eq(tree.root.get_child_count(), root_children_before, "Root should have no lingering panel children")

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Mount/unmount should leave zero orphan node leaks")
