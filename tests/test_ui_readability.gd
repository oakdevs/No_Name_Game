extends RefCounted
## Lists show whole rows only, a forecast out of range promises nothing, and a battle opens
## with all of the player's units clear of the panels.

## Read by test_runner.gd: layout needs the screens inside the tree.
const NEEDS_TREE: bool = true
const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const MainScript := preload("res://src/main.gd")
const VIEW_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1720, 720), Vector2i(1280, 800)]
## Feet and head of a unit above its tile.
const UNIT_HEIGHTS: Array[float] = [0.0, 1.0]

var _registry: DataRegistry = DataRegistry.new()


func run_tests(t: TestContext) -> void:
	_registry.load_all()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root_size: Vector2i = tree.root.size
	tree.root.size = VIEW_SIZES[0]
	for skin_id: String in _registry.get_ui_skin_ids():
		TacticalUiTheme.apply_skin(_registry.get_ui_skin(skin_id))
		await _check_key_list(t, tree, skin_id)
		await _check_packs(t, tree, skin_id)
		await _check_campaign(t, tree, skin_id)
	TacticalUiTheme.apply_skin({})
	t.run_case("a_weapon_that_cannot_reach_promises_nothing", func() -> void: _test_out_of_range(t))
	t.run_case("weapon_comparison_leaves_the_unit_alone", func() -> void: _test_comparison(t))
	t.run_case("a_staff_promises_no_attack", func() -> void: _test_staff_numbers(t))
	t.run_case("packs_know_what_they_add", func() -> void: _test_pack_content(t))
	t.run_case("a_new_speaker_fades_in_over_the_old_one", func() -> void: _test_speaker_change(t))
	t.run_case("no_bare_backdrop_between_two_beats", func() -> void: _test_no_bare_beat(t))
	t.run_case("action_menu_keeps_off_the_panels", func() -> void: _test_menu_place(t))
	for view_size: Vector2i in VIEW_SIZES:
		tree.root.size = view_size
		await _check_openings(t, tree, view_size)
	tree.root.size = root_size


## Wherever there is room beside the unit, the action menu covers no panel of the HUD.
func _test_menu_place(t: TestContext) -> void:
	var view: Vector2 = Vector2(1280.0, 720.0)
	var menu_size: Vector2 = Vector2(260.0, 300.0)
	var panels: Array[Rect2] = [
		Rect2(16.0, 16.0, 336.0, 127.0), Rect2(16.0, 566.0, 336.0, 138.0),
		Rect2(1048.0, 16.0, 216.0, 176.0), Rect2(1048.0, 579.0, 216.0, 125.0),
	]
	var is_free: Callable = func(place: Vector2) -> bool:
		return not panels.any(func(panel: Rect2) -> bool: return panel.intersects(Rect2(place, menu_size)))
	var menu: ActionMenu = ActionMenu.new()
	menu.set_unit_points(PackedVector2Array(), panels)
	var covering: Array[String] = []
	for x: int in range(40, 1260, 40):
		for y: int in range(80, 700, 20):
			var anchor: Vector2 = Vector2(x, y)
			var has_room: bool = false
			for side: float in [ActionMenu.ANCHOR_OFFSET.x, -menu_size.x - ActionMenu.ANCHOR_OFFSET.x - ActionMenu.UNIT_WIDTH]:
				var left: float = anchor.x + side
				if left < ActionMenu.VIEWPORT_MARGIN or left + menu_size.x > view.x - ActionMenu.VIEWPORT_MARGIN:
					continue
				for top: int in range(y - int(menu_size.y) + 28, y - 24, 4):
					var place: Vector2 = Vector2(left, top)
					var is_inside: bool = place == ActionMenu._keep_in_view(place, view, menu_size)
					# With the gap that the menu keeps from a panel.
					has_room = has_room or (is_inside and is_free.call(place) and is_free.call(place - Vector2(0.0, 4.0)) and is_free.call(place + Vector2(0.0, 4.0)))
			menu._screen_anchor = anchor
			if has_room and not is_free.call(menu._find_popup_place(view, menu_size)):
				covering.append(str(anchor))
	t.assert_eq(covering.size(), 0, "The menu covers a panel although there is room, unit at " + ", ".join(covering.slice(0, 6)))
	menu.free()


# ------------------------------------------------------------------------------
# Lists
# ------------------------------------------------------------------------------

func _check_key_list(t: TestContext, tree: SceneTree, skin_id: String) -> void:
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	tree.root.add_child(menu)
	menu.configure(null, true)
	menu.set_ui_skins(_registry, skin_id)
	var stops: Array[Control] = []
	for action: String in InputConfig.ALL_ACTIONS:
		stops.append(menu._rebind_buttons[action] as Control)
	menu._focus_control(stops[0])
	await _check_list(t, tree, "keys_%s" % skin_id, menu._scroll, stops)
	t.run_case("key_columns_%s" % skin_id, func() -> void:
		var keys_left: float = (menu._binding_labels["confirm"] as Control).global_position.x
		var words_right: float = (menu._rebind_labels["confirm"] as Control).get_global_rect().end.x
		for action: String in InputConfig.ALL_ACTIONS:
			var keys: Control = menu._binding_labels[action] as Control
			var word: Control = menu._rebind_labels[action] as Control
			t.assert_true(absf(keys.global_position.x - keys_left) <= 1.0, "Keys start on one line: %s" % action)
			t.assert_true(absf(word.get_global_rect().end.x - words_right) <= 1.0, "Rebind ends on one line: %s" % action)
	)
	menu.free()


func _check_packs(t: TestContext, tree: SceneTree, skin_id: String) -> void:
	var panel: ModManagerPanel = ModManagerPanel.new()
	tree.root.add_child(panel)
	panel.configure(_registry, null)
	var stops: Array[Control] = []
	for pack_id: String in panel.get_listed_pack_ids():
		stops.append(panel._row_buttons_by_id[pack_id] as Control)
	await _check_list(t, tree, "packs_%s" % skin_id, panel._scroll as RowScroll, stops)
	panel.free()


func _check_campaign(t: TestContext, tree: SceneTree, skin_id: String) -> void:
	var panel: CampaignConvoyPanel = CampaignConvoyPanel.new()
	tree.root.add_child(panel)
	panel.configure({ "enabled": true, "gold": 100000, "convoy": ["iron_sword", "vulnerary"] }, _registry)
	await _check_list(t, tree, "shop_%s" % skin_id, panel._shop_scroll as RowScroll, panel._shop_focus_controls.duplicate())
	await _check_list(t, tree, "convoy_%s" % skin_id, panel._convoy_scroll as RowScroll, panel._convoy_focus_controls.duplicate())
	panel.free()


## Walks through the list with the focus, then scrolls it to places between two rows.
func _check_list(t: TestContext, tree: SceneTree, title: String, list: RowScroll, stops: Array[Control]) -> void:
	var problems: PackedStringArray = PackedStringArray()
	for frame: int in range(4):
		await tree.process_frame
	for stop: Control in stops:
		stop.grab_focus()
		for frame: int in range(3):
			await tree.process_frame
		problems.append_array(_find_cut_rows(list, "focus on %s" % stop.get_index()))
		for row: Control in list.get_rows():
			if (row == stop or row.is_ancestor_of(stop)) and not list.is_row_shown(row):
				problems.append("the focused row %d is hidden" % row.get_index())
	for offset: int in range(0, 90, 13):
		list.scroll_vertical = offset
		await tree.process_frame
		problems.append_array(_find_cut_rows(list, "offset %d" % offset))
	t.run_case("whole_rows_%s" % title, func() -> void:
		t.assert_gt(stops.size(), 2, "The list has rows")
		t.assert_empty(problems, "Rows must be whole and the focused one visible: %s" % ", ".join(problems.slice(0, 4)))
	)


func _find_cut_rows(list: RowScroll, where: String) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var area: Rect2 = list.get_global_rect().grow(1.0)
	for row: Control in list.get_rows():
		var place: Rect2 = row.get_global_rect()
		var is_cut: bool = place.position.y < area.position.y or place.end.y > area.end.y
		if is_cut and list.is_row_shown(row) and place.size.y <= area.size.y:
			problems.append("%s: row at %s is cut" % [where, place.position.y])
	return problems


# ------------------------------------------------------------------------------
# Forecast, inventory and packs
# ------------------------------------------------------------------------------

func _test_out_of_range(t: TestContext) -> void:
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	var attacker: UnitInstance = state.get_faction_units("player", true)[0]
	var defender: UnitInstance = state.get_faction_units("enemy", true)[0]
	var forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, attacker.pos)
	t.assert_false(forecast.attacker_can_attack, "The two stand far apart")
	var panel: CombatForecastPanel = CombatForecastPanel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(panel)
	panel.configure(forecast, attacker, defender, _registry)
	t.assert_true(panel._confirm_btn.disabled, "Nothing to confirm")
	for side: Array in [
		[panel._atk_hp_label, panel._atk_hp_bar, attacker], [panel._def_hp_label, panel._def_hp_bar, defender],
	]:
		var unit: UnitInstance = side[2] as UnitInstance
		t.assert_false((side[0] as Label).text.contains("→"), "HP does not change: %s" % (side[0] as Label).text)
		t.assert_eq(int((side[1] as Range).value), unit.hp, "The bar shows today's HP")
	for odds: Label in [panel._atk_dmg_label, panel._atk_hit_label, panel._atk_crit_label, panel._atk_as_label]:
		t.assert_eq(odds.text, CombatForecastPanel.NO_VALUE, "No odds without an attack")
	t.assert_false(panel._footer_hint_label.text.contains("Attack"), "No hint to attack: %s" % panel._footer_hint_label.text)
	t.assert_eq(panel._atk_role_label.text, CombatForecastPanel.OUT_OF_RANGE, "The attacker's side says why")
	panel.free()


func _test_comparison(t: TestContext) -> void:
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	var unit: UnitInstance = state.get_faction_units("player", true)[0]
	unit.bag.clear()
	unit.bag.append(ItemInstance.from_def(_registry.get_item_def("steel_sword")))
	var before: Dictionary = unit.serialize()
	var now: Dictionary = UnitNumbers.in_battle(unit, _registry)
	var then: Dictionary = UnitNumbers.with_bag_weapon(unit, 0, _registry)
	t.assert_eq(unit.serialize(), before, "Looking at a weapon changes nothing")
	t.assert_true(bool(unit.swap_weapon_from_bag(0, _registry).get("ok", false)), "The sword can be taken")
	t.assert_eq(UnitNumbers.in_battle(unit, _registry), then, "The shown numbers are those after the swap")
	t.assert_ne(int(now["atk"]), int(then["atk"]), "Steel hits harder than iron")


func _test_staff_numbers(t: TestContext) -> void:
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	var healer: UnitInstance = null
	for unit: UnitInstance in state.get_faction_units("player", true):
		if unit.character_id == "maren":
			healer = unit
	t.assert_true(healer != null, "Maren is on the map")
	if healer == null:
		return
	healer.bag.clear()
	healer.bag.append(ItemInstance.from_def(_registry.get_item_def("heal_staff")))
	var now: Dictionary = UnitNumbers.in_battle(healer, _registry)
	var then: Dictionary = UnitNumbers.with_bag_weapon(healer, 0, _registry)
	t.assert_true(now["weapon"] != null, "She attacks with her tome")
	t.assert_true(then["weapon"] == null, "The staff is no weapon to attack with")
	t.assert_lt(float(then["atk"]), float(now["atk"]), "So the comparison shows no gain in attack")


func _test_pack_content(t: TestContext) -> void:
	for category: String in ["maps", "classes", "characters", "items", "skills", "terrains"]:
		var sum: int = 0
		for manifest: ManifestDef in _registry.get_manifests():
			sum += int(_registry.get_pack_content(manifest.id)[category])
		t.assert_eq(sum, _registry.list_ids(category).size(), "The packs together bring all %s" % category)


func _test_speaker_change(t: TestContext) -> void:
	var beats: Array[Dictionary] = [
		{ "kind": "dialogue", "speaker": "Rowan", "portrait_id": "portrait_rowan", "side": "left", "text": "One" },
		{ "kind": "dialogue", "speaker": "Maren", "portrait_id": "portrait_maren", "side": "right", "text": "Two" },
		{ "kind": "dialogue", "speaker": "Lyra", "portrait_id": "portrait_lyra", "side": "right", "text": "Three" },
	]
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.configure(beats)
	screen.play()
	screen._process(2.0)
	for index: int in [1, 2]:
		var old: Control = screen._portrait_frame
		screen.advance()
		t.assert_eq(screen._dialogue_root.modulate.a, 1.0, "The box stays at the change to beat %d" % index)
		t.assert_true(old.visible and old.modulate.a == 1.0, "The old picture is still there")
		t.assert_ne(screen._portrait_frame, old, "The new one gets a frame of its own")
		screen._process(0.05)
		t.assert_true(old.visible, "Both show while one fades into the other")
		screen._process(1.0)
		t.assert_false(old.visible, "Then the old one is gone")
		t.assert_eq(screen._portrait_frame.modulate.a, 1.0, "And the new one is whole")
	screen.free()


## Played as the player plays it: at no moment between two beats is the backdrop almost bare.
func _test_no_bare_beat(t: TestContext) -> void:
	var beats: Array[Dictionary] = [
		{ "kind": "title_card", "title": "Border Crossing" },
		{ "kind": "narration", "text": "Dusk" },
		{ "kind": "dialogue", "speaker": "Rowan", "portrait_id": "portrait_rowan", "side": "left", "text": "One" },
		{ "kind": "dialogue", "speaker": "Lyra", "portrait_id": "portrait_lyra", "side": "right", "text": "Two" },
		{ "kind": "narration", "text": "Night" },
		{ "kind": "narration", "text": "Dawn" },
	]
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.configure(beats)
	screen.play()
	screen._process(2.0)
	var roots: Array[Control] = [screen._dialogue_root, screen._narration_root, screen._title_card_root]
	for index: int in range(1, beats.size()):
		screen.advance()
		t.assert_eq(screen._current_index, index, "One step at a time")
		var barest: float = 0.0
		for frame: int in range(20):
			var bare: float = 1.0
			for root: Control in roots:
				if root.visible:
					bare *= 1.0 - root.modulate.a
			barest = maxf(barest, bare)
			screen._process(1.0 / 60.0)
		t.assert_true(barest < 0.2, "Beat %d comes in over the last one, bare share %.2f" % [index, barest])
		var shown: int = roots.filter(func(root: Control) -> bool: return root.visible).size()
		t.assert_eq(shown, 1, "Then only the new one is left")
		screen._process(2.0)
	screen.free()


# ------------------------------------------------------------------------------
# Opening view
# ------------------------------------------------------------------------------

func _check_openings(t: TestContext, tree: SceneTree, view_size: Vector2i) -> void:
	var main: MainScript = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainScript
	tree.root.add_child(main)
	main._presenter.fast_mode = true
	await tree.process_frame
	for map_id: String in _registry.list_ids("maps"):
		main._start_battle(map_id, true)
		var first: Array[Rect2] = main._hud.get_covered_rects()
		await tree.process_frame
		await tree.process_frame
		var hidden: PackedStringArray = PackedStringArray()
		var view: Rect2 = main.get_viewport().get_visible_rect()
		var covered: Array[Rect2] = main._hud.get_covered_rects()
		# The first map has room for both sides; elsewhere at least the own units are there.
		var wanted: Array[UnitInstance] = main._state.get_faction_units("player", true)
		if map_id == "demo_skirmish":
			wanted.append_array(main._state.get_faction_units("enemy", true))
		for unit: UnitInstance in wanted:
			for height: float in UNIT_HEIGHTS:
				var spot: Vector2 = main._board.tile_to_screen_pos(unit.pos, height)
				if not view.has_point(spot) or covered.any(func(rect: Rect2) -> bool: return rect.has_point(spot)):
					hidden.append("%s at %s" % [unit.unit_id, spot.round()])
		t.run_case("opening_shows_units_%s_%dx%d" % [map_id, view_size.x, view_size.y], func() -> void:
			t.assert_eq(first.size(), covered.size(), "The view is chosen with all panels known")
			for i: int in range(mini(first.size(), covered.size())):
				t.assert_true(
					absf(first[i].size.y - covered[i].size.y) <= 1.0,
					"Panel %d counts with its real height: %s, later %s" % [i, first[i], covered[i]]
				)
			t.assert_empty(hidden, "Hidden behind panels or off the screen: %s" % ", ".join(hidden))
		)
	main.free()
