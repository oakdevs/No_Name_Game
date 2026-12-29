extends RefCounted
## The "UI theme" setting of the pause and settings menu: order, wrap-around, one signal per
## step, focus and position kept while the menu redraws itself, unknown ids and mod skins.

## Read by test_runner.gd: focus and layout need the menu inside the tree.
const NEEDS_TREE: bool = true
const PACK_DIR: String = "user://test_ui_theme_pack"

var _registry: DataRegistry = DataRegistry.new()
var _menu: PauseControlsMenu = null
var _chosen: Array[String] = []


func run_tests(t: TestContext) -> void:
	_registry.load_all()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1280, 720)

	_open("royal_gilt")
	await tree.process_frame
	t.run_case("steps_through_all_skins_in_order_and_wraps", func() -> void: _test_order(t))
	_close()

	_open("royal_gilt")
	await tree.process_frame
	t.run_case("other_ways_to_step", func() -> void: _test_ways_to_step(t))
	t.run_case("up_and_down_leave_the_picker", func() -> void: _test_no_focus_trap(t))
	_close()

	for in_battle: bool in [true, false]:
		_open("royal_gilt", in_battle)
		await tree.process_frame
		await _check_place(t, tree, "in battle" if in_battle else "from the title")
		_close()

	_open("royal_gilt")
	await tree.process_frame
	await _check_state_survives(t, tree)
	_close()

	t.run_case("unknown_id_shows_the_default", func() -> void: _test_unknown_id(t))
	t.run_case("mod_skin_appears", func() -> void: _test_mod_skin(t))
	t.run_case("no_skins_no_picker", func() -> void: _test_without_registry(t))
	tree.root.size = root_size


func _open(skin_id: String, in_battle: bool = true, registry: DataRegistry = _registry) -> void:
	TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_id) if registry != null else {})
	_chosen.clear()
	_menu = PauseControlsMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_menu)
	_menu.configure(null, in_battle)
	_menu.set_ui_skins(registry, skin_id)
	_menu.ui_skin_changed.connect(func(id: String) -> void: _chosen.append(id))


func _close() -> void:
	_menu.free()
	_menu = null
	TacticalUiTheme.apply_skin({})


func _shown_name() -> String:
	return _menu._skin_name_label.text


func _skin_name(id: String) -> String:
	return String(_registry.get_ui_skin(id)["name"])


func _test_order(t: TestContext) -> void:
	var ids: PackedStringArray = _registry.get_ui_skin_ids()
	t.assert_gte(ids.size(), 8, "The base pack brings eight skins")
	_menu._focus_control(_menu._skin_btn)
	t.assert_eq(_menu._skin_count_label.text, "1 of %d" % ids.size(), "Count of the first skin")
	for i: int in range(1, ids.size() + 1):
		_menu.handle_semantic_action("move_right")
		var id: String = ids[i % ids.size()]
		t.assert_eq(_chosen.size(), i, "One signal per step")
		t.assert_eq(_chosen[-1], id, "Step %d emits the next id" % i)
		t.assert_eq(TacticalUiTheme.skin_id(), id, "%s is on the interface at once" % id)
		t.assert_eq(_shown_name(), _skin_name(id), "Name of %s" % id)
		t.assert_eq(_menu._skin_description_label.text, String(_registry.get_ui_skin(id)["description"]), "Description of %s" % id)
		t.assert_eq(_menu._skin_count_label.text, "%d of %d" % [i % ids.size() + 1, ids.size()], "Count of %s" % id)
		t.assert_true(_menu._skin_btn.has_focus(), "%s: the picker keeps the focus" % id)
	_menu.handle_semantic_action("move_left")
	t.assert_eq(_chosen[-1], ids[-1], "Left from the first skin goes to the last")
	_menu.handle_semantic_action("move_left")
	t.assert_eq(_chosen[-1], ids[-2], "Left goes back by one")
	t.assert_eq(_menu.get_ui_skin_id(), ids[-2], "The menu knows the shown skin")


func _test_ways_to_step(t: TestContext) -> void:
	var ids: PackedStringArray = _registry.get_ui_skin_ids()
	_menu._skin_next_btn.pressed.emit()
	t.assert_eq(_chosen, [ids[1]] as Array[String], "The right arrow steps once")
	t.assert_true(_menu._skin_btn.has_focus(), "A click on an arrow gives the picker the focus")
	_menu._skin_prev_btn.pressed.emit()
	t.assert_eq(_chosen, [ids[1], ids[0]] as Array[String], "The left arrow steps back")
	_menu.handle_semantic_action("confirm")
	t.assert_eq(_chosen[-1], ids[1], "Confirm steps forward")
	t.assert_eq(_chosen.size(), 3, "Confirm steps once")
	t.assert_true(_menu._status_label.text.contains(_skin_name(ids[1])), "The status line names the skin")
	_menu.set_ui_skins(_registry, ids[4])
	t.assert_eq(_chosen.size(), 3, "Setting the shown skin emits nothing")


func _test_no_focus_trap(t: TestContext) -> void:
	_menu._focus_control(_menu._skin_btn)
	_menu.handle_semantic_action("move_down")
	t.assert_true(_menu._fullscreen_btn.has_focus(), "Down goes to the first setting below")
	_menu.handle_semantic_action("move_up")
	t.assert_true(_menu._skin_btn.has_focus(), "Up comes back")
	_menu.handle_semantic_action("move_up")
	t.assert_true(_menu._reset_controls_btn.has_focus(), "Up again goes to the actions")


## A mouse on an arrow must still be on it after every switch.
func _check_place(t: TestContext, tree: SceneTree, where: String) -> void:
	var next_spot: Vector2 = _menu._skin_next_btn.get_global_rect().get_center()
	var prev_spot: Vector2 = _menu._skin_prev_btn.get_global_rect().get_center()
	for id: String in _registry.get_ui_skin_ids():
		_menu._skin_next_btn.pressed.emit()
		await tree.process_frame
		await tree.process_frame
		t.run_case("arrows_stay_under_the_mouse_%s_%s" % [where.replace(" ", "_"), TacticalUiTheme.skin_id()], func() -> void:
			t.assert_true(_menu._skin_next_btn.get_global_rect().has_point(next_spot), "Right arrow, %s" % where)
			t.assert_true(_menu._skin_prev_btn.get_global_rect().has_point(prev_spot), "Left arrow, %s" % where)
			_check_columns(t)
		)


## Labels, values and buttons share their edges.
func _check_columns(t: TestContext) -> void:
	var left_value: float = _right_of(_menu._value_labels[_menu._music_btn])
	var right_value: float = _right_of(_menu._skin_count_label)
	for pair: Array in _menu._setting_pairs():
		t.assert_true(absf(_right_of(_menu._value_labels[pair[0]]) - left_value) <= 1.0, "Left values end on one line")
		if pair.size() > 1:
			t.assert_true(absf(_right_of(_menu._value_labels[pair[1]]) - right_value) <= 1.0, "Right values end on one line")
			t.assert_true(absf((pair[0] as Control).size.x - (pair[1] as Control).size.x) <= 1.0, "Both columns are equally wide")
	var keys_left: float = (_menu._binding_labels["confirm"] as Control).global_position.x
	for action: String in InputConfig.ALL_ACTIONS:
		t.assert_true(absf((_menu._binding_labels[action] as Control).global_position.x - keys_left) <= 1.0, "Keys start on one line")
		t.assert_true(absf(_right_of(_menu._rebind_labels[action]) - right_value) <= 1.0, "Rebind ends with the values")
	t.assert_true(absf(_right_of(_menu._quit_btn) - _right_of(_menu._skin_btn)) <= 1.0, "Actions and settings end on one line")
	t.assert_true(absf(_menu._resume_btn.global_position.x - _menu._skin_btn.global_position.x) <= 1.0, "Actions and settings start on one line")


func _right_of(ctrl: Control) -> float:
	return ctrl.get_global_rect().end.x


## Switching from elsewhere, for example while a key row far down is waiting for a key.
func _check_state_survives(t: TestContext, tree: SceneTree) -> void:
	_menu.set_music_volume(0.4)
	_menu._focus_control(_menu._rebind_buttons["pause"])
	_menu._set_status_text("Kept", true)
	await tree.process_frame
	await tree.process_frame
	var scrolled: int = _menu._scroll.scroll_vertical
	TacticalUiTheme.apply_skin(_registry.get_ui_skin("sun_legion"))
	await tree.process_frame
	await tree.process_frame
	t.run_case("a_switch_keeps_focus_scroll_values_and_status", func() -> void:
		t.assert_gt(scrolled, 0, "The last key row is scrolled into view")
		t.assert_true((_menu._rebind_buttons["pause"] as Control).has_focus(), "Focus stays on the same row")
		t.assert_eq(_menu._get_current_focus(), _menu._rebind_buttons["pause"], "The menu knows the new row")
		t.assert_true(
			_menu._scroll.get_global_rect().grow(1.0).encloses((_menu._rebind_buttons["pause"] as Control).get_global_rect()),
			"The focused row is still in view"
		)
		t.assert_eq((_menu._value_labels[_menu._music_vol_btn] as Label).text, "40%", "Values are kept")
		t.assert_eq(_menu._status_label.text, "Kept", "The status line is kept")
		t.assert_empty(_chosen, "Only the picker emits ui_skin_changed")
	)


func _test_unknown_id(t: TestContext) -> void:
	_open("no_such_skin")
	t.assert_eq(_menu.get_ui_skin_id(), GameSettings.DEFAULT_UI_SKIN_ID, "An unknown id shows the default skin")
	t.assert_eq(_shown_name(), _skin_name(GameSettings.DEFAULT_UI_SKIN_ID), "With its name")
	t.assert_empty(_chosen, "The saved id is left alone until the player picks")
	_menu._step_ui_skin(1)
	t.assert_eq(_chosen, [_registry.get_ui_skin_ids()[1]] as Array[String], "Steps go on from the default")
	_close()


func _test_mod_skin(t: TestContext) -> void:
	var skin: Dictionary = _registry.get_ui_skin("war_chest")
	skin["id"] = "mod_skin"
	skin["name"] = "Mod Skin"
	skin["order"] = 900
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PACK_DIR + "/ui_skins"))
	_write_json(PACK_DIR + "/manifest.json", { "id": "test_ui_theme_pack", "name": "Test", "version": "1.0.0", "priority": 50 })
	_write_json(PACK_DIR + "/ui_skins/mod_skin.json", skin)
	var modded: DataRegistry = DataRegistry.new()
	var pack_dirs: Array[String] = [PACK_DIR]
	modded.load_all(pack_dirs)
	for path: String in ["/ui_skins/mod_skin.json", "/ui_skins", "/manifest.json", ""]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PACK_DIR + path))

	var count: int = _registry.get_ui_skin_ids().size() + 1
	_open("royal_gilt", true, modded)
	_menu._step_ui_skin(-1)
	t.assert_eq(_chosen, ["mod_skin"] as Array[String], "The mod's skin comes last")
	t.assert_eq(_shown_name(), "Mod Skin", "With its own name")
	t.assert_eq(_menu._skin_count_label.text, "%d of %d" % [count, count], "And is counted")
	_menu._step_ui_skin(1)
	t.assert_eq(_chosen[-1], "royal_gilt", "Then the first one again")
	_close()


func _test_without_registry(t: TestContext) -> void:
	_open("royal_gilt", true, null)
	t.assert_false(_menu._skin_box.visible, "No skins: no picker")
	t.assert_false(_menu._focus_ring.has(_menu._skin_btn), "And no stop for the focus")
	_menu._focus_control(_menu._reset_controls_btn)
	_menu.handle_semantic_action("move_down")
	t.assert_eq(_menu._get_current_focus(), _menu._fullscreen_btn, "Down skips it")
	_close()


func _write_json(path: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
