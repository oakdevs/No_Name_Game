extends SceneTree
## HUD, title screen and action menu in every UI skin: they fit the window, nothing covers
## anything else, the HUD leaves the board free, and the menus work in each layout.
## Started by test_hud_title_skins.gd in its own process, because panels only get their sizes in a
## running scene tree and the test runner finishes before that starts.
## Prints one "PROBE|case|failed assertions|assertions" line per case; failures are printed before it.

const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1706, 720)]
## Share of the window that the HUD may cover at 1280x720, where it is tightest.
const MAX_HUD_COVERAGE: float = 0.22

var _registry: DataRegistry = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_registry = DataRegistry.new()
	_registry.load_all()
	_run_case("hud_fits_every_skin_and_window", _test_hud_fits)
	_run_case("unit_names_fit_the_unit_card_in_every_skin", _test_unit_names)
	_run_case("terrain_names_fit_the_terrain_card_in_every_skin", _test_terrain_names)
	_run_case("title_fits_every_skin_and_window", _test_title_fits)
	_run_case("title_navigation_follows_the_layout", _test_title_navigation)
	_run_case("title_keeps_map_and_command_when_the_skin_changes", _test_title_switch)
	_run_case("action_menu_follows_the_layout", _test_action_menu)
	await _run_focus_cases()
	quit()


## These need frames to pass, so they look first and check afterwards.
func _run_focus_cases() -> void:
	_use_skin("royal_gilt")
	var view: SubViewport = _open_window(WINDOWS[0])
	var title: TitleScreen = _make_title(view)
	# The screen gives its default command focus at the end of its first frame.
	await process_frame
	title._controls_button.grab_focus()
	_use_skin("sun_legion")
	_use_skin("lily_court")
	await process_frame
	await process_frame
	var has_title_focus: bool = title._controls_button.has_focus()
	_run_case("two_skin_changes_in_a_frame_keep_the_focus", func(t: TestContext) -> void:
		t.assert_true(has_title_focus, "The chosen command should have focus again")
	)
	title.free()

	var toggle: Button = TacticalUiTheme.button("On")
	toggle.theme = TacticalUiTheme.build_theme()
	toggle.toggle_mode = true
	view.add_child(toggle)
	toggle.grab_focus()
	toggle.button_pressed = true
	# The headless window draws nothing by itself.
	toggle.draw.emit()
	var pressed_text: Color = toggle.get_theme_color("font_pressed_color")
	toggle.disabled = true
	toggle.draw.emit()
	var disabled_text: Color = toggle.get_theme_color("font_disabled_color")
	toggle.release_focus()
	toggle.draw.emit()
	var has_override: bool = toggle.has_theme_color_override("font_disabled_color")
	_run_case("text_on_the_focus_plate_is_readable", func(t: TestContext) -> void:
		t.assert_eq(pressed_text, TacticalUiTheme.ON_BONE, "A pressed button uses the plate's text colour")
		t.assert_eq(Color(disabled_text, 1.0), TacticalUiTheme.ON_BONE, "So does a disabled one, slightly faded")
		t.assert_false(has_override, "Without focus the button has its own colours again")
	)
	view.free()


func _run_case(case_name: String, test: Callable) -> void:
	var t: TestContext = TestContext.new()
	t.suite_name = "hud_title_skins"
	t.run_case(case_name, func() -> void: test.call(t))
	print("PROBE|%s|%d|%d" % [case_name, t.failed_assertions, t.passed_assertions + t.failed_assertions])


func _use_skin(id: String) -> void:
	TacticalUiTheme.apply_skin(_registry.get_ui_skin(id))


## A window of its own size inside the test's tree.
func _open_window(window: Vector2i) -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = window
	root.add_child(view)
	return view


## Containers sort their children at the end of a frame; a test has none.
func _lay_out(node: Node) -> void:
	for i: int in range(5):
		_sort(node)


func _sort(node: Node) -> void:
	if node is PanelContainer and not (node.get_parent() is Container):
		var panel: Control = node as Control
		var needed: Vector2 = panel.get_combined_minimum_size()
		var is_fixed: bool = panel.custom_minimum_size.x > 0.0
		panel.size = Vector2(needed.x if is_fixed else maxf(needed.x, panel.size.x), needed.y)
	if node is Label:
		# Wraps the text at its new width, which a label otherwise does when it is drawn.
		(node as Label).get_minimum_size()
	if node is Container:
		node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child: Node in node.get_children():
		_sort(child)


func _assert_apart(t: TestContext, parts: Array[Control], window: Vector2i, where: String) -> void:
	var inside: Rect2 = Rect2(Vector2.ZERO, Vector2(window))
	for i: int in range(parts.size()):
		var rect: Rect2 = parts[i].get_global_rect()
		t.assert_true(inside.encloses(rect), "%s: %s %s should be inside the window" % [where, parts[i].name, rect])
		for j: int in range(i):
			var other: Rect2 = parts[j].get_global_rect()
			t.assert_false(
				rect.grow(-0.5).intersects(other.grow(-0.5)),
				"%s: %s %s should not touch %s %s" % [where, parts[i].name, rect, parts[j].name, other]
			)


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _make_hud(view: SubViewport, state: BattleState) -> BattleHud:
	var hud: BattleHud = BattleHud.new()
	view.add_child(hud)
	var unit: UnitInstance = state.get_faction_units("player", true)[0]
	hud.update_turn_info(1, "player", 5, 8, true, false, 0, 5)
	hud.update_minimap(state, unit.pos)
	hud.update_objective(state.get_objective_summary())
	hud.update_unit_card(unit, _registry)
	hud.update_terrain_card(_registry.get_terrain("road"), 0.0, unit.pos, 0, 0, {}, "infantry")
	return hud


func _make_wide_terrain() -> TerrainDef:
	return TerrainDef.from_dict({
		"id": "wide", "name": "Burning Enchanted Forest", "move_cost": { "infantry": -1 },
		"heal_pct": -10, "avoid": 20, "def": -10, "destroyed_terrain": "scorched_crystal_rubble",
	})


func _test_hud_fits(t: TestContext) -> void:
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		for window: Vector2i in WINDOWS:
			var view: SubViewport = _open_window(window)
			var hud: BattleHud = _make_hud(view, state)
			_lay_out(hud)
			hud._dock_below(hud._objective_panel, hud._turn_panel)
			var parts: Array[Control] = [
				hud._turn_panel, hud._objective_panel, hud._unit_card_panel,
				hud._minimap_panel, hud._terrain_card_panel, hud._hints_panel,
			]
			var where: String = "%s %s" % [id, window]
			_assert_apart(t, parts, window, where)
			var covered: float = 0.0
			for part: Control in parts:
				covered += part.size.x * part.size.y
			covered /= float(window.x * window.y)
			t.assert_lte(covered, MAX_HUD_COVERAGE, "%s: the HUD covers %.1f%%" % [where, covered * 100.0])
			for part: Control in [hud._turn_panel, hud._objective_panel, hud._unit_card_panel] as Array[Control]:
				t.assert_eq(part.size.x, hud._left_width, "%s: %s should fill its column" % [where, part.name])
			for part: Control in [hud._minimap_panel, hud._terrain_card_panel] as Array[Control]:
				t.assert_eq(part.size.x, hud._right_width, "%s: %s should fill its column" % [where, part.name])
			hud.update_terrain_card(_make_wide_terrain(), 2.5, Vector2i(23, 17), 20, 40, {}, "infantry")
			hud.update_turn_info(12, "player", 12, 14, true, true, 6, 11)
			_lay_out(hud)
			t.assert_eq(hud._terrain_card_panel.size.x, hud._right_width, "%s: wide terrain keeps to the column" % where)
			t.assert_eq(hud._turn_panel.size.x, hud._left_width, "%s: three sides keep to the column" % where)
			view.free()


func _test_unit_names(t: TestContext) -> void:
	var names: Dictionary = {}
	for map_id: String in _registry.list_ids("maps"):
		var map: MapDef = _registry.get_map_def(map_id)
		var spawns: Array = map.spawns.duplicate()
		for wave: Dictionary in map.reinforcements:
			spawns.append_array(wave.get("spawns", []) as Array)
		for spawn: Dictionary in spawns:
			names[String(spawn.get("display_name", ""))] = true
	for character_id: String in _registry.list_ids("characters"):
		names[_registry.get_character_def(character_id).name] = true
	names.erase("")
	t.assert_gte(float(names.size()), 100.0, "The packs should bring their unit names")

	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	var unit: UnitInstance = state.get_faction_units("player", true)[0]
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		var view: SubViewport = _open_window(WINDOWS[0])
		var hud: BattleHud = _make_hud(view, state)
		for unit_name: String in names:
			unit.display_name = unit_name
			hud.update_unit_card(unit, _registry)
			var portrait: float = hud._unit_portrait_frame.get_combined_minimum_size().x + BattleHud._portrait_gap()
			var pad: Vector4 = TacticalUiTheme.box_padding("card")
			var mark: float = 0.0
			if hud._unit_mark_slot.visible:
				mark = hud._unit_mark_slot.get_combined_minimum_size().x + BattleHud.UNIT_MARK_GAP
			var needed: float = TacticalUiTheme.text_width(unit_name, hud._unit_name_label.theme_type_variation)
			var free: float = hud._left_width - pad.x - pad.z - portrait - mark
			if needed > free:
				t.assert_lte(needed, free, "%s: '%s' should fit the unit card" % [id, unit_name])
		t.assert_true(hud._unit_portrait_frame.visible, "%s: measured with a portrait" % id)
		view.free()


func _test_terrain_names(t: TestContext) -> void:
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		var view: SubViewport = _open_window(WINDOWS[0])
		var hud: BattleHud = _make_hud(view, state)
		for terrain_id: String in _registry.list_ids("terrains"):
			var terrain: TerrainDef = _registry.get_terrain(terrain_id)
			hud.update_terrain_card(terrain, 0.0, Vector2i(20, 14), 0, 0, {}, "infantry")
			var needed: float = TacticalUiTheme.text_width(terrain.name, hud._terrain_name_label.theme_type_variation)
			t.assert_lte(needed, hud._terrain_name_width(), "%s: '%s' should fit the terrain card" % [id, terrain.name])
		view.free()


# ---------------------------------------------------------------------------
# Title screen
# ---------------------------------------------------------------------------

func _make_title(view: SubViewport, has_save: bool = false) -> TitleScreen:
	var title: TitleScreen = TitleScreen.new()
	view.add_child(title)
	title.configure(_registry)
	title.set_campaign_summary(false, 0, "casual")
	title.set_suspend_save_info(has_save, "Border Crossing — Turn 12" if has_save else "")
	return title


func _test_title_fits(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		for window: Vector2i in WINDOWS:
			for has_save: bool in [false, true]:
				var view: SubViewport = _open_window(window)
				var title: TitleScreen = _make_title(view, has_save)
				for map_id: String in ["demo_skirmish", "shadow_citadel"]:
					var index: int = title._map_ids.find(map_id)
					title._map_selector.select(index)
					title._on_map_selected(index)
					for i: int in range(3):
						_lay_out(title)
						title._arrange()
					var parts: Array[Control] = []
					for part: Control in [
						title._logo_box, title._menu_panel, title._selector_panel, title._briefing_panel, title._hints_panel,
					] as Array[Control]:
						if part != null and part.get_parent() == title:
							parts.append(part)
							var needed: Vector2 = part.get_combined_minimum_size()
							t.assert_true(
								part.size.x >= needed.x - 1.0 and part.size.y >= needed.y - 1.0,
								"%s: %s is %s but needs %s" % [id, part.name, part.size, needed]
							)
					_assert_apart(t, parts, window, "%s %s save=%s %s" % [id, window, has_save, map_id])
				view.free()


func _test_title_navigation(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		var view: SubViewport = _open_window(WINDOWS[0])
		var title: TitleScreen = _make_title(view)
		title._focus_control(title._start_button)
		var is_console: bool = TacticalUiTheme.layout("title") == "console"
		title.handle_semantic_action("move_right" if is_console else "move_down")
		t.assert_eq(title._get_current_target_control(), title._campaign_button, "%s: on to the next command" % id)
		title.handle_semantic_action("move_left" if is_console else "move_up")
		t.assert_eq(title._get_current_target_control(), title._start_button, "%s: and back" % id)
		title.handle_semantic_action("move_up")
		t.assert_eq(title._get_current_target_control(), title._map_selector, "%s: the map selector is above" % id)
		var before: String = title.get_selected_map_id()
		title.handle_semantic_action("move_right")
		t.assert_ne(title.get_selected_map_id(), before, "%s: right chooses the next map" % id)
		title.handle_semantic_action("move_left")
		t.assert_eq(title.get_selected_map_id(), before, "%s: left chooses the map before" % id)
		title.handle_semantic_action("move_down")
		t.assert_eq(title._get_current_target_control(), title._start_button, "%s: down returns to the commands" % id)
		view.free()


func _test_title_switch(t: TestContext) -> void:
	_use_skin("royal_gilt")
	var view: SubViewport = _open_window(WINDOWS[0])
	var title: TitleScreen = _make_title(view, true)
	var index: int = title._map_ids.find("shadow_citadel")
	title._map_selector.select(index)
	title._on_map_selected(index)
	title._focus_control(title._campaign_button)
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		t.assert_eq(title.get_selected_map_id(), "shadow_citadel", "%s: the chosen map stays" % id)
		t.assert_true(title._map_selector.item_count > 1, "%s: the map list stays" % id)
		t.assert_eq(title._active_ctrl, title._campaign_button, "%s: the chosen command stays" % id)
		t.assert_true(title._continue_button.visible, "%s: the saved battle stays" % id)
		t.assert_true(title._briefing_fog_label.visible, "%s: the briefing stays" % id)
	view.free()


# ---------------------------------------------------------------------------
# Action menu
# ---------------------------------------------------------------------------

func _test_action_menu(t: TestContext) -> void:
	var options: Array[Dictionary] = [
		{ "id": "attack", "label": "Attack", "enabled": false, "hint": "No enemy in weapon range" },
		{ "id": "inventory", "label": "Items & Gear", "enabled": true, "hint": "Swap weapons" },
		{ "id": "trade", "label": "Trade", "enabled": true, "hint": "Exchange bag items with adjacent ally" },
		{ "id": "formation", "label": "Swap Formation", "enabled": true, "hint": "Swap starting positions" },
		{ "id": "wait", "label": "Wait", "enabled": true, "hint": "End this unit's turn here" },
	]
	var many: Array[Dictionary] = options.duplicate(true)
	for extra: String in ["Heal", "Strike Terrain", "Shove", "Rally", "Draw Back"]:
		many.append({ "id": extra.to_lower(), "label": extra, "enabled": true, "hint": "" })
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		var view: SubViewport = _open_window(WINDOWS[0])
		var hud: BattleHud = _make_hud(view, state)
		var menu: ActionMenu = ActionMenu.new()
		view.add_child(menu)
		menu.configure(options, Vector2(640.0, 300.0))
		_lay_out(hud)
		menu._position_panel()
		var rect: Rect2 = menu._panel.get_rect()
		var place: String = TacticalUiTheme.layout("action_menu")
		match place:
			"dock_left":
				t.assert_eq(rect.position.x, hud._unit_card_panel.position.x, "%s: docked in the left column" % id)
				t.assert_lte(rect.end.y, hud._unit_card_panel.position.y, "%s: above the unit card" % id)
			"bar":
				t.assert_eq(menu._options_box.columns, options.size(), "%s: the commands are side by side" % id)
				t.assert_lte(rect.end.y, hud._hints_panel.position.y, "%s: above the key hints" % id)
			_:
				t.assert_gt(rect.position.x, 640.0, "%s: beside the unit" % id)
		var next: String = "move_right" if place == "bar" else "move_down"
		t.assert_eq(menu._active_button, menu._buttons[1], "%s: starts at the first command that works" % id)
		menu.handle_semantic_action(next)
		t.assert_eq(menu._active_button, menu._buttons[2], "%s: goes to the next command" % id)

		menu.configure(many, Vector2(640.0, 300.0))
		menu._position_panel()
		rect = menu._panel.get_rect()
		t.assert_true(
			Rect2(Vector2.ZERO, Vector2(WINDOWS[0])).encloses(rect), "%s: ten commands stay in the window %s" % [id, rect]
		)
		if place == "bar":
			t.assert_false(rect.intersects(hud._unit_card_panel.get_rect()), "%s: the bar keeps clear of the unit card" % id)
			t.assert_false(rect.intersects(hud._terrain_card_panel.get_rect()), "%s: and of the terrain card" % id)
			menu.handle_semantic_action("move_down")
			t.assert_eq(
				menu._active_button, menu._buttons[1 + menu._options_box.columns], "%s: down goes to the next line" % id
			)
		view.free()

	# A change of skin with the menu open keeps the chosen command.
	var open_view: SubViewport = _open_window(WINDOWS[0])
	var open_menu: ActionMenu = ActionMenu.new()
	open_view.add_child(open_menu)
	open_menu.configure(options)
	open_menu._shift_focus(2)
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		t.assert_eq(open_menu._active_button, open_menu._buttons[3], "%s: the chosen command stays" % id)
	open_view.free()
