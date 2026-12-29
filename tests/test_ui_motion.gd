extends RefCounted
## Headless tests for UI motion/feedback polish across UiStack, ActionMenu,
## CombatForecastPanel, InventoryPanel, and UnitInspectPanel.
## Ensures motion is headless-safe (no hanging tweens), final transforms/layout
## stay sane, signals still emit, and BattleState remains strictly read-only.

const MAIN_OPTIONS_ANCHOR: Vector2 = Vector2(160.0, 140.0)


class MotionDummyScreen extends UiScreen:
	var events: Array[String] = []
	var tag: String = ""

	func on_pushed() -> void:
		events.append(tag + ":pushed")

	func on_popped() -> void:
		events.append(tag + ":popped")

	func on_revealed() -> void:
		events.append(tag + ":revealed")

	func on_covered() -> void:
		events.append(tag + ":covered")


func run_tests(t: TestContext) -> void:
	t.run_case("ui_stack_depth_children_lifecycle_and_headless_transitions", func() -> void:
		_test_ui_stack_semantics(t)
	)
	t.run_case("action_menu_motion_marker_focus_and_signals", func() -> void:
		_test_action_menu_motion(t)
	)
	t.run_case("combat_forecast_motion_bars_badges_and_readonly", func() -> void:
		_test_combat_forecast_motion(t)
	)
	t.run_case("inventory_panel_motion_refresh_signals_and_readonly", func() -> void:
		_test_inventory_panel_motion(t)
	)
	t.run_case("unit_inspect_panel_motion_class_reveal_signals_and_readonly", func() -> void:
		_test_unit_inspect_motion(t)
	)
	t.run_case("pause_menu_row_navigation_semantics", func() -> void:
		_test_pause_menu_row_navigation(t)
	)
	t.run_case("combat_forecast_high_ground_badges_flat_uphill_and_high_ground", func() -> void:
		_test_combat_forecast_high_ground_badges(t)
	)
	t.run_case("status_effect_pills_hud_and_inspect_display_safety", func() -> void:
		_test_status_effect_pills_display(t)
	)
	t.run_case("combat_forecast_support_bond_pills_hidden_zero_and_nonzero_display", func() -> void:
		_test_combat_forecast_support_bond_pills(t)
	)
	t.run_case("combat_forecast_says_who_comes_out_ahead", func() -> void:
		_test_forecast_verdict(t)
	)
	t.run_case("battle_panels_keep_content_and_choices_when_the_skin_changes", func() -> void:
		_test_panels_follow_skin(t)
	)


func _mount(node: Node, t: TestContext) -> Window:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return null
	tree.root.add_child(node)
	if not node.is_node_ready() and node.has_method("_ready"):
		node.call("_ready")
	return tree.root


func _unmount(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _make_dummy(events: Array[String], tag: String) -> MotionDummyScreen:
	var screen: MotionDummyScreen = MotionDummyScreen.new()
	screen.events = events
	screen.tag = tag
	return screen


func _assert_screen_motion_sane(screen: Control, label: String, t: TestContext) -> void:
	t.assert_eq(screen.modulate.a, 1.0, "%s modulate alpha should settle at 1.0 headless" % label)
	t.assert_eq(screen.scale, Vector2.ONE, "%s scale should settle at Vector2.ONE headless" % label)


func _assert_popup_sane(panel: Control, scrim: CanvasItem, label: String, t: TestContext) -> void:
	t.assert_eq(panel.scale, Vector2.ONE, "%s panel scale should reset to ONE" % label)
	t.assert_eq(panel.modulate.a, 1.0, "%s panel modulate alpha should be 1.0" % label)
	if scrim != null:
		t.assert_eq(scrim.modulate.a, 1.0, "%s scrim modulate alpha should be 1.0" % label)


func _test_ui_stack_semantics(t: TestContext) -> void:
	var stack: UiStack = UiStack.new()
	var changes: Array[int] = []
	stack.stack_changed.connect(func(depth: int) -> void:
		changes.append(depth)
	)
	_mount(stack, t)
	t.assert_eq(stack.depth(), 0, "Fresh UiStack should have depth 0")
	t.assert_eq(stack.get_child_count(), 0, "Fresh UiStack should have 0 children")

	var events: Array[String] = []
	var s1: MotionDummyScreen = _make_dummy(events, "s1")
	var s2: MotionDummyScreen = _make_dummy(events, "s2")
	var s3: MotionDummyScreen = _make_dummy(events, "s3")

	stack.push_screen(s1)
	t.assert_eq(stack.depth(), 1, "push s1 depth immediate == 1")
	t.assert_eq(stack.get_child_count(), 1, "push s1 child count immediate == 1")
	t.assert_eq(stack.top_screen(), s1, "top_screen() should be s1")
	_assert_screen_motion_sane(s1, "s1", t)
	t.assert_eq(events, ["s1:pushed"] as Array[String], "push_screen lifecycle order preserved")

	stack.push_screen(s2)
	t.assert_eq(stack.depth(), 2, "push s2 depth immediate == 2")
	t.assert_eq(stack.get_child_count(), 2, "push s2 child count immediate == 2")
	t.assert_eq(stack.top_screen(), s2, "top_screen() should be s2")
	_assert_screen_motion_sane(s2, "s2", t)
	t.assert_eq(
		events,
		["s1:pushed", "s1:covered", "s2:pushed"] as Array[String],
		"push_screen should cover previous top then push new screen"
	)
	t.assert_true(stack.is_blocking_board_input(), "default UiScreen should block board input")

	# Pushing current top again is a no-op.
	stack.push_screen(s2)
	t.assert_eq(stack.depth(), 2, "Re-pushing top screen should not change depth")
	t.assert_eq(stack.get_child_count(), 2, "Re-pushing top screen should not change child count")
	t.assert_eq(events.size(), 3, "No-op push should not emit lifecycle callbacks")

	# Popping returns the screen synchronously and removes it from children.
	var popped: UiScreen = stack.pop_screen(false)
	t.assert_eq(popped, s2, "pop_screen(false) should return popped screen")
	t.assert_eq(stack.depth(), 1, "pop depth immediate == 1")
	t.assert_eq(stack.get_child_count(), 1, "pop child count immediate == 1")
	t.assert_eq(s2.get_parent(), null, "popped screen parent should be null")
	_assert_screen_motion_sane(s2, "popped s2", t)
	t.assert_eq(
		events,
		["s1:pushed", "s1:covered", "s2:pushed", "s2:popped", "s1:revealed"] as Array[String],
		"pop_screen should call on_popped then reveal previous top"
	)
	s2.free()

	# replace_screen pops old top and pushes replacement immediately.
	stack.replace_screen(s3, false)
	t.assert_eq(stack.depth(), 1, "replace depth immediate == 1")
	t.assert_eq(stack.get_child_count(), 1, "replace child count immediate == 1")
	t.assert_eq(stack.top_screen(), s3, "top_screen() should be s3 after replace")
	_assert_screen_motion_sane(s3, "s3", t)
	t.assert_eq(
		events,
		["s1:pushed", "s1:covered", "s2:pushed", "s2:popped", "s1:revealed", "s1:popped", "s3:pushed"] as Array[String],
		"replace_screen should pop old top then push replacement"
	)
	s1.free()

	# push new screen appends; pushing existing lower screen moves it to top without duplication.
	var s4: MotionDummyScreen = _make_dummy(events, "s4")
	stack.push_screen(s4)
	t.assert_eq(stack.depth(), 2, "push new screen appends depth 2")
	t.assert_eq(stack.get_child_count(), 2, "push new screen child count 2")
	stack.push_screen(s3)
	t.assert_eq(stack.depth(), 2, "pushing existing lower screen keeps depth 2")
	t.assert_eq(stack.get_child_count(), 2, "pushing existing lower screen keeps child count 2")
	t.assert_eq(stack.top_screen(), s3, "existing lower screen moved to top")
	t.assert_eq(s3.get_index(), 1, "existing screen moved to last child index")
	t.assert_eq(
		events,
		[
			"s1:pushed", "s1:covered", "s2:pushed", "s2:popped", "s1:revealed", "s1:popped", "s3:pushed",
			"s3:covered", "s4:pushed", "s4:covered", "s3:pushed",
		] as Array[String],
		"re-pushing existing screen covers previous top and calls on_pushed"
	)
	var popped_existing: UiScreen = stack.pop_screen(false)
	t.assert_eq(popped_existing, s3, "popped existing screen returns cleanly")
	s3.free()
	var popped_s4: UiScreen = stack.pop_screen(false)
	t.assert_eq(popped_s4, s4, "popped s4 returns cleanly")
	s4.free()
	t.assert_eq(stack.depth(), 0, "stack1 depth returns to 0")
	t.assert_eq(stack.get_child_count(), 0, "stack1 child count returns to 0")

	# clear_screens(false) returns children detached synchronously for manual free.
	var stack2: UiStack = UiStack.new()
	_mount(stack2, t)
	var events2: Array[String] = []
	var a: MotionDummyScreen = _make_dummy(events2, "a")
	var b: MotionDummyScreen = _make_dummy(events2, "b")
	stack2.push_screen(a)
	stack2.push_screen(b)
	t.assert_eq(stack2.depth(), 2, "stack2 depth 2")
	t.assert_eq(stack2.get_child_count(), 2, "stack2 child count 2")
	stack2.clear_screens(false)
	t.assert_eq(stack2.depth(), 0, "clear_screens(false) depth immediate 0")
	t.assert_eq(stack2.get_child_count(), 0, "clear_screens(false) child count immediate 0")
	t.assert_eq(stack2.top_screen(), null, "clear_screens top_screen() null")
	t.assert_eq(a.get_parent(), null, "cleared screen a detached")
	t.assert_eq(b.get_parent(), null, "cleared screen b detached")
	_assert_screen_motion_sane(a, "cleared a", t)
	_assert_screen_motion_sane(b, "cleared b", t)
	a.free()
	b.free()
	_unmount(stack2)

	# clear_screens(true) frees cleanly: zero lingering children and no orphan refs.
	var stack3: UiStack = UiStack.new()
	_mount(stack3, t)
	var events3: Array[String] = []
	var c: MotionDummyScreen = _make_dummy(events3, "c")
	var d: MotionDummyScreen = _make_dummy(events3, "d")
	stack3.push_screen(c)
	stack3.push_screen(d)
	stack3.clear_screens(true)
	t.assert_eq(stack3.depth(), 0, "clear_screens(true) depth immediate 0")
	t.assert_eq(stack3.get_child_count(), 0, "clear_screens(true) leaves 0 children")
	t.assert_true(c.is_queued_for_deletion(), "clear_screens(true) queues popped screen for deletion")
	t.assert_true(d.is_queued_for_deletion(), "clear_screens(true) queues top screen for deletion")
	_unmount(stack3)

	# Repeated push/pop/replace cycles must not accumulate children.
	var stack4: UiStack = UiStack.new()
	_mount(stack4, t)
	for cycle: int in range(8):
		var cyc_events: Array[String] = []
		var base_screen: MotionDummyScreen = _make_dummy(cyc_events, "base%d" % cycle)
		stack4.push_screen(base_screen)
		var top_screen: MotionDummyScreen = _make_dummy(cyc_events, "top%d" % cycle)
		stack4.push_screen(top_screen)
		t.assert_eq(stack4.depth(), 2, "Cycle %d: depth == 2" % cycle)
		t.assert_eq(stack4.get_child_count(), 2, "Cycle %d: child count == 2" % cycle)
		var replaced_screen: MotionDummyScreen = _make_dummy(cyc_events, "repl%d" % cycle)
		stack4.replace_screen(replaced_screen, false)
		t.assert_eq(stack4.depth(), 2, "Cycle %d: replace depth == 2" % cycle)
		t.assert_eq(stack4.get_child_count(), 2, "Cycle %d: replace child count == 2" % cycle)
		top_screen.free() # detached by replace_screen(free_old=false)
		var popped_top: UiScreen = stack4.pop_screen(false)
		t.assert_eq(popped_top, replaced_screen, "Cycle %d: top replaced screen popped" % cycle)
		replaced_screen.free()
		var popped_base: UiScreen = stack4.pop_screen(false)
		t.assert_eq(popped_base, base_screen, "Cycle %d: base screen popped" % cycle)
		base_screen.free()
		t.assert_eq(stack4.depth(), 0, "Cycle %d: depth returns to 0" % cycle)
		t.assert_eq(stack4.get_child_count(), 0, "Cycle %d: child count returns to 0" % cycle)
	_unmount(stack4)

	_unmount(stack)
	# stack1 changes: push s1(1), push s2(2), pop(1), replace(1), push s4(2), re-push s3(2), pop s3(1), pop s4(0)
	t.assert_eq(changes, [1, 2, 1, 1, 2, 2, 1, 0] as Array[int], "stack_changed depth sequence should match operations")


func _test_action_menu_motion(t: TestContext) -> void:
	var menu: ActionMenu = ActionMenu.new()
	var options: Array[Dictionary] = [
		{ "id": "attack", "label": "Attack", "enabled": true, "hint": "Strike a foe" },
		{ "id": "inventory", "label": "Inventory", "enabled": true, "hint": "Equip items" },
		{ "id": "disabled_opt", "label": "Locked", "enabled": false, "hint": "Unavailable" },
		{ "id": "wait", "label": "Wait", "enabled": true, "hint": "End action" },
	]
	menu.configure(options, MAIN_OPTIONS_ANCHOR)
	t.assert_eq(menu._buttons.size(), 4, "ActionMenu should build one button per option")
	t.assert_eq(menu._footer_hint_label.text, "Esc / RMB: Cancel", "Default footer hint cancels")
	menu.configure(options, MAIN_OPTIONS_ANCHOR, true)
	t.assert_eq(menu._footer_hint_label.text, "Esc / RMB: Undo Move", "can_undo_move footer hint mentions undo move")
	menu.set_undo_move_hint(false)
	t.assert_eq(menu._footer_hint_label.text, "Esc / RMB: Cancel", "set_undo_move_hint(false) restores cancel footer")
	menu.set_undo_move_hint(true)
	t.assert_eq(menu._footer_hint_label.text, "Esc / RMB: Undo Move", "set_undo_move_hint(true) restores undo move footer")
	menu.configure(options, MAIN_OPTIONS_ANCHOR)
	t.assert_eq(menu._options_box.get_child_count(), 4, "ActionMenu option rows count matches options")
	t.assert_not_null(menu._marker, "ActionMenu should build selection marker")
	t.assert_true(menu._marker.visible, "Selection marker should be visible for active option")
	t.assert_eq(menu._marker.scale, Vector2.ONE, "Selection marker scale sane headless")
	t.assert_eq(menu._marker.modulate.a, 1.0, "Selection marker alpha sane headless")
	t.assert_true(menu._active_button == menu._buttons[0], "First enabled option should be active")
	t.assert_true(is_finite(menu._marker.position.x) and is_finite(menu._marker.position.y), "Marker position finite")
	var panel_right: float = menu._panel.position.x + maxf(menu._panel.size.x, ActionMenu.MENU_MIN_WIDTH)
	t.assert_gte(menu._marker.position.x, menu._panel.position.x - 1.0, "Marker should sit inside panel x bounds")
	t.assert_lte(menu._marker.position.x, panel_right, "Marker should not drift beyond panel right")
	_assert_popup_sane(menu._panel, null, "ActionMenu", t)
	t.assert_eq(menu._motion_root.position, Vector2.ZERO, "Menu motion root offset resets to zero")
	t.assert_eq(menu._motion_root.scale, Vector2.ONE, "Menu motion root scale resets to ONE")
	t.assert_eq(menu._motion_root.modulate.a, 1.0, "Menu motion root alpha resets to 1.0")

	# Focus navigation skips disabled option and wraps.
	menu._shift_focus(1)
	t.assert_true(menu._active_button == menu._buttons[1], "Focus down selects Inventory")
	menu._shift_focus(1)
	t.assert_true(menu._active_button == menu._buttons[3], "Focus down should skip disabled option")
	menu._shift_focus(1)
	t.assert_true(menu._active_button == menu._buttons[0], "Focus down should wrap to first enabled option")
	t.assert_eq(menu._marker.scale, Vector2.ONE, "Marker scale sane after focus shifts headless")

	# Hover state updates active button and marker position smoothly/safely.
	menu._on_button_mouse_entered(menu._buttons[1])
	t.assert_true(menu._active_button == menu._buttons[1], "Mouse hover should activate hovered option")
	menu._on_button_mouse_entered(menu._buttons[2])
	t.assert_true(menu._active_button == menu._buttons[1], "Hovering disabled option must not activate it")
	t.assert_eq(menu._marker.scale, Vector2.ONE, "Marker scale sane after hover headless")

	# Signals remain intact via semantic actions and button presses.
	var selected_actions: Array[String] = []
	var cancel_count: Array[int] = [0]
	menu.action_selected.connect(func(action_id: String) -> void:
		selected_actions.append(action_id)
	)
	menu.cancelled.connect(func() -> void:
		cancel_count[0] += 1
	)
	menu._buttons[1].pressed.emit()
	t.assert_eq(selected_actions, ["inventory"] as Array[String], "Option button press emits action_selected")
	menu.handle_semantic_action("move_up")
	t.assert_true(menu._active_button == menu._buttons[0], "move_up wraps to Wait->Attack")
	menu.handle_semantic_action("confirm")
	t.assert_eq(selected_actions, ["inventory", "attack"] as Array[String], "confirm emits active option action")
	t.assert_true(menu.handle_semantic_action("cancel"), "cancel semantic action handled")
	t.assert_eq(cancel_count[0], 1, "cancelled signal emitted once")

	# Mount into a UiStack, open/close repeatedly; no child/tween accumulation.
	var stack: UiStack = UiStack.new()
	_mount(stack, t)
	for cycle: int in range(5):
		menu.configure(options, MAIN_OPTIONS_ANCHOR)
		menu._rebuild_options()
		t.assert_eq(menu._options_box.get_child_count(), 4, "Cycle %d: option rows stable" % cycle)
		t.assert_eq(menu.get_child_count(), 1, "Cycle %d: single motion root direct child" % cycle)
		t.assert_eq(menu._motion_root.get_child_count(), 2, "Cycle %d: motion root keeps panel+marker only" % cycle)
		_assert_popup_sane(menu._panel, null, "ActionMenu cycle %d" % cycle, t)
		if menu.get_parent() == null:
			stack.push_screen(menu)
		else:
			menu.on_pushed()
		t.assert_eq(stack.depth(), 1, "Cycle %d: ActionMenu pushed depth 1" % cycle)
		t.assert_eq(stack.get_child_count(), 1, "Cycle %d: ActionMenu child count 1" % cycle)
		menu._on_resized()
		menu.on_revealed()
		menu.handle_semantic_action("cancel")
		t.assert_eq(cancel_count[0], 2 + cycle, "Cycle %d: cancel signal emitted again" % cycle)
		var popped: UiScreen = stack.pop_screen(false)
		t.assert_eq(popped, menu, "Cycle %d: menu popped cleanly" % cycle)
		t.assert_eq(stack.depth(), 0, "Cycle %d: stack depth 0" % cycle)
		t.assert_eq(stack.get_child_count(), 0, "Cycle %d: stack child count 0" % cycle)
		_assert_popup_sane(menu._panel, null, "ActionMenu post-pop cycle %d" % cycle, t)
	_unmount(stack)
	_unmount(menu)


func _test_pause_menu_row_navigation(t: TestContext) -> void:
	var router: InputRouter = InputRouter.new()
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	menu.configure(router, true)
	t.assert_eq(menu._get_current_focus(), menu._resume_btn, "Pause menu defaults focus to Resume")

	# horizontal navigation stays within the battle action row
	menu.handle_semantic_action("move_right")
	t.assert_eq(menu._get_current_focus(), menu._end_turn_btn, "move_right moves Resume -> End Turn within row")
	menu.handle_semantic_action("move_left")
	t.assert_eq(menu._get_current_focus(), menu._resume_btn, "move_left moves End Turn -> Resume within row")

	# vertical navigation jumps by row and preserves column, not sideways along ring
	menu.handle_semantic_action("move_down")
	t.assert_eq(menu._get_current_focus(), menu._reset_controls_btn, "move_down from Resume lands on first button of next row")
	menu.handle_semantic_action("move_up")
	t.assert_eq(menu._get_current_focus(), menu._resume_btn, "move_up returns to same column of previous row")

	# single-button binding rows do not jump horizontally into adjacent rows
	menu._focus_control(menu._rebind_buttons["confirm"] as Button)
	var confirm_btn: Button = menu._rebind_buttons["confirm"] as Button
	menu.handle_semantic_action("move_right")
	t.assert_eq(menu._get_current_focus(), confirm_btn, "move_right on single-button row stays put")
	menu.handle_semantic_action("move_down")
	t.assert_eq(menu._get_current_focus(), menu._rebind_buttons["cancel"] as Button, "move_down on binding rows moves one row")

	router.free()
	menu.free()


func _test_combat_forecast_high_ground_badges(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var pair: Dictionary = _find_attackable_pair(state, registry)
	t.assert_false(pair.is_empty(), "Expected an attackable player->enemy pair on demo_skirmish")
	if pair.is_empty():
		return

	var attacker: UnitInstance = pair["attacker"] as UnitInstance
	var defender: UnitInstance = pair["defender"] as UnitInstance
	var override_pos: Vector2i = pair["override_pos"] as Vector2i
	var panel: CombatForecastPanel = CombatForecastPanel.new()

	# Flat ground (missing/zero elevation diff): badges hidden.
	var flat_forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
	t.assert_not_null(flat_forecast, "Flat forecast should resolve")
	if flat_forecast == null:
		panel.free()
		return
	panel.configure(flat_forecast, attacker, defender, registry)
	t.assert_false(panel._atk_high_ground_panel.visible, "Flat ground hides attacker high-ground badge")
	t.assert_false(panel._def_high_ground_panel.visible, "Flat ground hides defender high-ground badge")

	# Attacker on high ground: High ground note on attacker side only.
	var high_forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
	_apply_forecast_elevation(high_forecast, 1.0)
	panel.configure(high_forecast, attacker, defender, registry)
	t.assert_true(panel._atk_high_ground_panel.visible, "elev_diff >= 0.5 shows attacker high-ground badge")
	t.assert_eq(panel._atk_high_ground_label.text, "High ground ▲", "Attacker high-ground badge text")
	t.assert_false(panel._def_high_ground_panel.visible, "Attacker high ground hides defender badge")
	t.assert_true(
		panel._atk_high_ground_label.get_theme_color("font_color") == TacticalUiTheme.GREEN,
		"High-ground badge should use golden accent"
	)

	# Attacker attacking uphill: Uphill on attacker + High ground on defender.
	var uphill_forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
	_apply_forecast_elevation(uphill_forecast, -1.0)
	panel.configure(uphill_forecast, attacker, defender, registry)
	t.assert_true(panel._atk_high_ground_panel.visible, "elev_diff <= -0.5 shows attacker uphill badge")
	t.assert_eq(panel._atk_high_ground_label.text, "Uphill ▼", "Attacker uphill badge text")
	t.assert_true(panel._def_high_ground_panel.visible, "Uphill attack shows defender high-ground badge")
	t.assert_eq(panel._def_high_ground_label.text, "High ground ▲", "Defender high-ground badge text")

	# Sub-threshold elevation (0.4) stays flat/hidden.
	var subthreshold_forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
	_apply_forecast_elevation(subthreshold_forecast, 0.4)
	panel.configure(subthreshold_forecast, attacker, defender, registry)
	t.assert_false(panel._atk_high_ground_panel.visible, "Sub-threshold elevation hides attacker badge")
	t.assert_false(panel._def_high_ground_panel.visible, "Sub-threshold elevation hides defender badge")

	# Empty state clears and hides both badges safely.
	panel.configure(null, null, null, registry)
	t.assert_false(panel._atk_high_ground_panel.visible, "Empty forecast hides attacker badge")
	t.assert_false(panel._def_high_ground_panel.visible, "Empty forecast hides defender badge")
	panel.free()


func _apply_forecast_elevation(forecast: CombatForecast, diff: float) -> void:
	for prop: Dictionary in forecast.get_property_list():
		if String(prop.get("name", "")) == "attacker_elevation_diff":
			forecast.set("attacker_elevation_diff", diff)
			return
	forecast.set_meta("attacker_elevation_diff", diff)


func _apply_unit_statuses(unit: UnitInstance, statuses: Array) -> void:
	if unit.has_method("clear_statuses"):
		unit.call("clear_statuses")
	if unit.has_method("add_status"):
		for entry: Dictionary in statuses:
			unit.call("add_status", String(entry.get("id", "")), int(entry.get("turns", 0)))
	else:
		unit.set_meta("status_effects", statuses)


func _clear_unit_statuses(unit: UnitInstance) -> void:
	if unit.has_method("clear_statuses"):
		unit.call("clear_statuses")
	if unit.has_meta("status_effects"):
		unit.remove_meta("status_effects")


func _test_status_effect_pills_display(t: TestContext) -> void:
	var raw_statuses: Array = [
		{ "id": "poison", "turns": 3 },
		{ "id": "regen", "turns": 2 },
		{ "id": "guard_up", "turns": 3 },
		{ "id": "power_up", "turns": 2 },
		{ "id": "slow", "turns": 2 },
	]
	var parsed: Array[Dictionary] = BattleHud.parse_status_effects(raw_statuses)
	t.assert_eq(parsed.size(), 5, "Parser should accept all 5 status effect entries")
	var short_labels: Array[String] = []
	var full_labels: Array[String] = []
	for entry: Dictionary in parsed:
		short_labels.append(BattleHud.format_status_short(entry))
		full_labels.append(BattleHud.format_status_full(entry))
	t.assert_eq(
		short_labels,
		["PSN 3", "REG 2", "GRD+ 3", "PWR+ 2", "SLW 2"] as Array[String],
		"HUD status pills should use compact colored tags with turns"
	)
	t.assert_eq(
		full_labels,
		["Poison (3t)", "Regen (2t)", "Guard+ (3t)", "Power+ (2t)", "Slow (2t)"] as Array[String],
		"Inspect status badges should use full names with turns"
	)

	# Malformed / empty status payloads never throw and skip blank entries.
	t.assert_eq(BattleHud.parse_status_effects(null).size(), 0, "Null status payload yields no entries")
	t.assert_eq(BattleHud.parse_status_effects("poison").size(), 0, "Non-array status payload yields no entries")
	t.assert_eq(BattleHud.parse_status_effects([{}, 42, "   "]).size(), 0, "Malformed status entries are ignored")
	var string_statuses: Array[Dictionary] = BattleHud.parse_status_effects(["poison:4", { "status": "regen", "remaining": 1 }])
	t.assert_eq(string_statuses.size(), 2, "String and alternate-key status entries should parse")
	if string_statuses.size() == 2:
		t.assert_eq(BattleHud.format_status_short(string_statuses[0]), "PSN 4", "String status parse preserves turns")

	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	_apply_unit_statuses(unit, raw_statuses)
	var hud: BattleHud = BattleHud.new()
	_mount(hud, t)
	hud.update_unit_card(unit, registry)
	t.assert_true(hud._unit_status_pills_flow.visible, "HUD status pills flow should show for a unit with status effects")
	t.assert_eq(hud._unit_status_pills_flow.get_child_count(), 5, "HUD unit card should render 5 status pills")
	var hud_pill_texts: Array[String] = []
	_collect_label_texts(hud._unit_status_pills_flow, hud_pill_texts)
	for expected_short: String in short_labels:
		t.assert_true(hud_pill_texts.has(expected_short), "HUD unit card should show status pill '%s'" % expected_short)
	t.assert_lte(
		hud._unit_card_panel.get_combined_minimum_size().x,
		hud._left_width + 0.01,
		"HUD status pills must not widen the unit card"
	)

	var inspect: UnitInspectPanel = UnitInspectPanel.new()
	inspect.configure(unit, registry, false)
	t.assert_true(inspect._status_effects_flow.visible, "Inspect status badges flow should show when status effects are active")
	t.assert_eq(inspect._status_effects_flow.get_child_count(), 5, "Inspect panel should render 5 status badges")
	var inspect_badge_texts: Array[String] = []
	_collect_label_texts(inspect._status_effects_flow, inspect_badge_texts)
	for expected_full: String in full_labels:
		t.assert_true(inspect_badge_texts.has(expected_full), "Unit inspect should show status badge '%s'" % expected_full)

	# Removing statuses hides both pill rows cleanly without accumulation.
	_clear_unit_statuses(unit)
	hud.update_unit_card(unit, registry)
	t.assert_false(hud._unit_status_pills_flow.visible, "HUD status pills hide when status effects clear")
	t.assert_eq(hud._unit_status_pills_flow.get_child_count(), 0, "HUD status pills clear children when empty")
	inspect.configure(unit, registry, false)
	t.assert_false(inspect._status_effects_flow.visible, "Inspect status badges hide when status effects clear")
	t.assert_eq(inspect._status_effects_flow.get_child_count(), 0, "Inspect status badges clear children when empty")
	inspect.configure(null, registry, false)
	t.assert_false(inspect._status_effects_flow.visible, "Inspect empty state hides status badges safely")

	_unmount(hud)
	_unmount(inspect)


func _find_attackable_pair(state: BattleState, registry: DataRegistry) -> Dictionary:
	var players: Array[UnitInstance] = state.get_faction_units("player", true)
	var enemies: Array[UnitInstance] = state.get_faction_units("enemy", true)
	for player_unit: UnitInstance in players:
		for enemy_unit: UnitInstance in enemies:
			var override_pos: Vector2i = enemy_unit.pos + Vector2i(1, 0)
			var forecast: CombatForecast = state.get_combat_forecast(player_unit.unit_id, enemy_unit.unit_id, override_pos)
			if forecast != null and forecast.attacker_can_attack:
				return {
					"attacker": player_unit,
					"defender": enemy_unit,
					"forecast": forecast,
					"override_pos": override_pos,
				}
	return {}


func _expected_hp_after(forecast: CombatForecast, hp_before: int, incoming_damage: int, incoming_strikes: int, can_be_hit: bool) -> int:
	if not can_be_hit:
		return hp_before
	return maxi(0, hp_before - incoming_damage * incoming_strikes)


func _test_combat_forecast_motion(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var pair: Dictionary = _find_attackable_pair(state, registry)
	t.assert_false(pair.is_empty(), "Expected an attackable player->enemy pair on demo_skirmish")
	if pair.is_empty():
		return

	var attacker: UnitInstance = pair["attacker"] as UnitInstance
	var defender: UnitInstance = pair["defender"] as UnitInstance
	var override_pos: Vector2i = pair["override_pos"] as Vector2i
	var forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
	t.assert_not_null(forecast, "Forecast should resolve for chosen pair")
	if forecast == null:
		return

	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var panel: CombatForecastPanel = CombatForecastPanel.new()
	var confirmed_targets: Array[String] = []
	var cancelled_count: Array[int] = [0]
	var swap_requests: Array[int] = []
	panel.attack_confirmed.connect(func(target_id: String) -> void:
		confirmed_targets.append(target_id)
	)
	panel.cancelled.connect(func() -> void:
		cancelled_count[0] += 1
	)
	panel.weapon_swap_requested.connect(func(bag_index: int) -> void:
		swap_requests.append(bag_index)
	)
	panel.configure(forecast, attacker, defender, registry)

	var def_hp_after: int = _expected_hp_after(
		forecast,
		forecast.defender_hp_before,
		forecast.attacker_damage,
		forecast.attacker_strikes,
		forecast.attacker_can_attack
	)
	var atk_hp_after: int = _expected_hp_after(
		forecast,
		forecast.attacker_hp_before,
		forecast.defender_damage,
		forecast.defender_strikes,
		forecast.defender_can_counter
	)
	var def_max_hp: int = defender.get_max_hp(registry)
	var atk_max_hp: int = attacker.get_max_hp(registry)
	t.assert_eq(panel._def_hp_bar.value, float(def_hp_after), "Defender HP bar reaches projected value synchronously headless")
	t.assert_eq(panel._def_hp_bar.max_value, float(maxi(1, def_max_hp)), "Defender HP max matches unit max HP")
	t.assert_eq(panel._atk_hp_bar.value, float(atk_hp_after), "Attacker HP bar reaches projected value synchronously headless")
	t.assert_eq(panel._atk_hp_bar.max_value, float(maxi(1, atk_max_hp)), "Attacker HP max matches unit max HP")
	_assert_popup_sane(panel._panel, panel._scrim, "CombatForecast", t)
	t.assert_eq(panel._atk_hit_label.scale, Vector2.ONE, "Odds label scale sane headless")
	t.assert_eq(panel._confirm_btn.scale, Vector2.ONE, "Confirm button scale sane headless")
	if not panel._confirm_btn.disabled:
		panel._confirm_btn.pressed.emit()
		t.assert_eq(confirmed_targets, [defender.unit_id] as Array[String], "Confirm emits attack_confirmed target")
	panel._cancel_btn.pressed.emit()
	t.assert_eq(cancelled_count[0], 1, "Cancel button emits cancelled")
	t.assert_true(panel.handle_semantic_action("confirm") or confirmed_targets.size() >= 1, "Confirm semantic action works")
	if not panel._swappable_bag_indices.is_empty():
		panel._cycle_bag_weapon(1)
		t.assert_eq(swap_requests.size(), 1, "Weapon cycle emits weapon_swap_requested when backups exist")

	# Mount via UiStack, reconfigure repeatedly (simulating weapon swaps/refreshes).
	var stack: UiStack = UiStack.new()
	_mount(stack, t)
	stack.push_screen(panel)
	t.assert_eq(stack.depth(), 1, "Forecast panel pushed depth 1")
	t.assert_eq(stack.get_child_count(), 1, "Forecast panel child count 1")
	_assert_screen_motion_sane(panel, "CombatForecast screen", t)
	_assert_popup_sane(panel._panel, panel._scrim, "CombatForecast pushed", t)

	# Cancel button must be reachable via keyboard/gamepad semantic focus navigation.
	var cancelled_before_nav: int = cancelled_count[0]
	var confirmed_before_nav: int = confirmed_targets.size()
	panel._focus_nav_control(panel._confirm_btn)
	t.assert_true(panel.handle_semantic_action("move_down"), "CombatForecast move_down semantic action is handled")
	t.assert_true(
		panel._get_current_focus_control() == panel._cancel_btn,
		"move_down should move focus from Confirm to Cancel"
	)
	t.assert_true(panel.handle_semantic_action("confirm"), "Confirm semantic action handled while Cancel focused")
	t.assert_eq(cancelled_count[0], cancelled_before_nav + 1, "Confirm while Cancel focused should emit cancelled")
	t.assert_eq(confirmed_targets.size(), confirmed_before_nav, "Confirm while Cancel focused must not emit attack_confirmed")
	panel.handle_semantic_action("move_up")
	t.assert_true(
		panel._get_current_focus_control() == panel._confirm_btn,
		"move_up should move focus from Cancel back to Confirm"
	)
	# With no swappable backup weapons, left/right switches Confirm/Cancel focus.
	var saved_swappable_indices: Array[int] = []
	for saved_idx: int in panel._swappable_bag_indices:
		saved_swappable_indices.append(saved_idx)
	panel._swappable_bag_indices.clear()
	panel._focus_nav_control(panel._confirm_btn)
	panel.handle_semantic_action("move_right")
	t.assert_true(
		panel._get_current_focus_control() == panel._cancel_btn,
		"move_right with a single weapon switches focus to Cancel"
	)
	panel.handle_semantic_action("move_left")
	t.assert_true(
		panel._get_current_focus_control() == panel._confirm_btn,
		"move_left with a single weapon switches focus back to Confirm"
	)
	panel._swappable_bag_indices.clear()
	for restored_idx: int in saved_swappable_indices:
		panel._swappable_bag_indices.append(restored_idx)

	var baseline_badges: int = panel._atk_badges_hbox.get_child_count() + panel._def_badges_hbox.get_child_count()
	var baseline_chips: int = panel._atk_swap_chips_hbox.get_child_count()
	var baseline_children: int = panel.get_child_count()
	for cycle: int in range(8):
		var cycle_forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
		panel.configure(cycle_forecast, attacker, defender, registry)
		t.assert_eq(
			panel._atk_badges_hbox.get_child_count() + panel._def_badges_hbox.get_child_count(),
			baseline_badges,
			"Cycle %d: no badge pill accumulation" % cycle
		)
		t.assert_eq(panel._atk_swap_chips_hbox.get_child_count(), baseline_chips, "Cycle %d: no swap chip accumulation" % cycle)
		t.assert_eq(panel.get_child_count(), baseline_children, "Cycle %d: panel direct child count stable" % cycle)
		t.assert_eq(panel._def_hp_bar.value, float(def_hp_after), "Cycle %d: defender HP bar final value stable" % cycle)
		t.assert_eq(panel._atk_hp_bar.value, float(atk_hp_after), "Cycle %d: attacker HP bar final value stable" % cycle)
		_assert_popup_sane(panel._panel, panel._scrim, "CombatForecast cycle %d" % cycle, t)
	# Low-durability attacker weapon shows a Breaks! warning.
	var atk_equipped: ItemInstance = attacker.get_equipped_weapon()
	if atk_equipped != null:
		var atk_weapon_def: ItemDef = registry.get_item_def(atk_equipped.item_id)
		if atk_weapon_def != null:
			var low_durability_weapon: ItemInstance = atk_equipped.duplicate_instance()
			low_durability_weapon.uses = 1
			panel._populate_weapon_box(
				panel._atk_weapon_icon,
				panel._atk_weapon_label,
				panel._atk_weapon_uses_label,
				panel._atk_badges_hbox,
				atk_weapon_def,
				low_durability_weapon,
				0,
				false,
				2
			)
			var break_badge_texts: Array[String] = []
			_collect_label_texts(panel._atk_badges_hbox, break_badge_texts)
			t.assert_true(
				break_badge_texts.has("Breaks!"),
				"Low-durability attacker weapon should show a Breaks! warning"
			)

	panel.on_revealed()
	var popped: UiScreen = stack.pop_screen(false)
	t.assert_eq(popped, panel, "Forecast panel popped")
	t.assert_eq(stack.depth(), 0, "Stack depth 0 after forecast pop")
	t.assert_eq(stack.get_child_count(), 0, "Stack child count 0 after forecast pop")
	_assert_screen_motion_sane(panel, "CombatForecast popped", t)
	_assert_popup_sane(panel._panel, panel._scrim, "CombatForecast popped", t)

	# Empty-state configuration remains safe.
	panel.configure(null, null, null, registry)
	t.assert_true(panel._confirm_btn.disabled, "Empty forecast disables confirm")
	t.assert_eq(panel._atk_badges_hbox.get_child_count(), 0, "Empty forecast clears attacker badges")
	t.assert_eq(panel._def_badges_hbox.get_child_count(), 0, "Empty forecast clears defender badges")
	_assert_popup_sane(panel._panel, panel._scrim, "CombatForecast empty", t)

	var after_snapshot: String = JSON.stringify(state.serialize_snapshot())
	t.assert_eq(after_snapshot, before_snapshot, "CombatForecastPanel must not mutate BattleState")

	_unmount(stack)
	_unmount(panel)


func _collect_buttons(node: Node, out_buttons: Array[Button]) -> void:
	if node is Button:
		out_buttons.append(node as Button)
	for child: Node in node.get_children():
		_collect_buttons(child, out_buttons)


func _collect_label_texts(node: Node, out_texts: Array[String]) -> void:
	if node is Label:
		out_texts.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_label_texts(child, out_texts)


func _collect_scroll_containers(node: Node, out_scrolls: Array[ScrollContainer]) -> void:
	if node is ScrollContainer:
		out_scrolls.append(node as ScrollContainer)
	for child: Node in node.get_children():
		_collect_scroll_containers(child, out_scrolls)


func _test_inventory_panel_motion(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	var partner: UnitInstance = null
	for candidate: UnitInstance in state.get_faction_units("player", true):
		if candidate != null and candidate.unit_id != unit.unit_id and not candidate.bag.is_empty():
			partner = candidate
			break
	if partner == null:
		for candidate2: UnitInstance in state.get_faction_units("player", true):
			if candidate2 != null and candidate2.unit_id != unit.unit_id:
				partner = candidate2
				break

	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var panel: InventoryPanel = InventoryPanel.new()
	var closed_count: Array[int] = [0]
	var equip_weapon_requests: Array[int] = []
	var trade_requests: Array[Dictionary] = []
	panel.closed.connect(func() -> void:
		closed_count[0] += 1
	)
	panel.equip_weapon_requested.connect(func(bag_index: int) -> void:
		equip_weapon_requests.append(bag_index)
	)
	panel.trade_requested.connect(func(partner_id: String, give_index: int, take_index: int) -> void:
		trade_requests.append({ "partner": partner_id, "give": give_index, "take": take_index })
	)

	panel.configure(unit, registry, [] as Array[UnitInstance])
	t.assert_not_null(panel._panel, "Inventory panel built")
	var inventory_scrolls: Array[ScrollContainer] = []
	_collect_scroll_containers(panel, inventory_scrolls)
	t.assert_gt(float(inventory_scrolls.size()), 0.0, "InventoryPanel should contain ScrollContainers")
	for scroll: ScrollContainer in inventory_scrolls:
		t.assert_true(scroll.follow_focus, "InventoryPanel ScrollContainer should enable follow_focus")
	var default_focus: Control = panel._get_default_focus_control()
	t.assert_not_null(default_focus, "InventoryPanel should resolve a default focus control")
	t.assert_true(
		default_focus != panel._close_btn,
		"InventoryPanel must not default-focus Close when interactive item buttons exist"
	)
	t.assert_true(
		default_focus is Button and not (default_focus as Button).disabled,
		"InventoryPanel default focus should be an enabled action button"
	)
	_assert_popup_sane(panel._panel, panel._scrim, "Inventory initial", t)
	t.assert_eq(panel._inventory_view.modulate, Color.WHITE, "Inventory view modulate white headless")
	t.assert_true(panel._inventory_tab_btn.scale == Vector2.ONE, "Tab button scale sane headless")
	t.assert_true(panel._close_btn.scale == Vector2.ONE, "Close button scale sane headless")
	var slot_count: int = panel._equip_vbox.get_child_count()
	var bag_count: int = panel._bag_vbox.get_child_count()
	t.assert_gt(float(slot_count), 0.0, "Inventory should build equipment slot rows")
	t.assert_gt(float(bag_count), 0.0, "Inventory should build bag rows for player_1")
	var panel_direct_children: int = panel.get_child_count()

	# Press a usable Equip bag button if present to verify equip_weapon_requested signal.
	var bag_buttons: Array[Button] = []
	_collect_buttons(panel._bag_vbox, bag_buttons)
	for bag_btn: Button in bag_buttons:
		if not bag_btn.disabled and bag_btn.text.begins_with("Equip") and bag_btn.text != "Equip (Ends Turn)":
			bag_btn.pressed.emit()
			break
	t.assert_eq(equip_weapon_requests.size(), 1, "Bag equip button should emit equip_weapon_requested")
	panel._close_btn.pressed.emit()
	t.assert_eq(closed_count[0], 1, "Close button should emit closed")

	# Repeated configure/refresh must not accumulate children or leave skew.
	for cycle: int in range(8):
		panel.configure(unit, registry, [] as Array[UnitInstance])
		t.assert_eq(panel._equip_vbox.get_child_count(), slot_count, "Cycle %d: equipment slot rows stable" % cycle)
		t.assert_eq(panel._bag_vbox.get_child_count(), bag_count, "Cycle %d: bag rows stable" % cycle)
		t.assert_eq(panel.get_child_count(), panel_direct_children, "Cycle %d: panel children stable" % cycle)
		_assert_popup_sane(panel._panel, panel._scrim, "Inventory cycle %d" % cycle, t)
		t.assert_eq(panel._inventory_view.modulate, Color.WHITE, "Cycle %d: inventory view modulate sane" % cycle)
		t.assert_eq(panel._close_btn.scale, Vector2.ONE, "Cycle %d: close button scale sane" % cycle)

	# Trade mode: reveal view, mark items, swap button signal, status modulate sane.
	if partner != null:
		panel.configure_trade(unit, partner, registry, [unit, partner] as Array[UnitInstance])
		t.assert_eq(panel._active_mode, "trade", "configure_trade switches to trade mode")
		t.assert_true(panel._trade_view.visible, "Trade view visible in trade mode")
		t.assert_true(panel._inventory_view.visible == false, "Inventory view hidden in trade mode")
		_assert_popup_sane(panel._panel, panel._scrim, "Inventory trade", t)
		t.assert_eq(panel._trade_status_label.modulate, Color.WHITE, "Trade status modulate sane headless")
		t.assert_eq(panel._trade_view.modulate, Color.WHITE, "Trade view modulate sane headless")
		t.assert_eq(panel._trade_tab_btn.scale, Vector2.ONE, "Trade tab scale sane headless")
		var give_idx: int = 0 if not unit.bag.is_empty() else -1
		var take_idx: int = 0 if not partner.bag.is_empty() else -1
		if give_idx >= 0:
			panel._on_mark_give_pressed(give_idx)
			t.assert_eq(panel._selected_give_index, give_idx, "Mark give selects bag index")
			_assert_popup_sane(panel._panel, panel._scrim, "Inventory marked give", t)
		if take_idx >= 0:
			panel._on_mark_take_pressed(take_idx)
			t.assert_eq(panel._selected_take_index, take_idx, "Mark take selects partner bag index")
			_assert_popup_sane(panel._panel, panel._scrim, "Inventory marked take", t)
		if give_idx >= 0 and take_idx >= 0:
			t.assert_true(not panel._trade_swap_btn.disabled, "Swap button enabled when both marked")
			panel._trade_swap_btn.pressed.emit()
			t.assert_eq(trade_requests.size(), 1, "Swap button emits trade_requested")
			if not trade_requests.is_empty():
				t.assert_eq(String(trade_requests[0]["partner"]), partner.unit_id, "trade_requested partner id matches")
		# Toggle back to inventory via semantic action.
		t.assert_true(panel.handle_semantic_action("camera_rot_right"), "Tab semantic action handled")
		t.assert_eq(panel._active_mode, "inventory", "Semantic tab toggle returns to inventory mode")
		_assert_popup_sane(panel._panel, panel._scrim, "Inventory toggled back", t)
		t.assert_eq(panel._inventory_view.modulate, Color.WHITE, "Inventory view modulate sane after toggle")
	else:
		t.assert_eq(panel._active_mode, "inventory", "No adjacent ally keeps inventory mode")

	# Push/pop through UiStack with entrance/exit sanity.
	var stack: UiStack = UiStack.new()
	_mount(stack, t)
	stack.push_screen(panel)
	t.assert_eq(stack.depth(), 1, "InventoryPanel pushed depth 1")
	t.assert_eq(stack.get_child_count(), 1, "InventoryPanel child count 1")
	_assert_screen_motion_sane(panel, "Inventory screen", t)
	_assert_popup_sane(panel._panel, panel._scrim, "Inventory pushed", t)
	panel.on_revealed()
	var popped: UiScreen = stack.pop_screen(false)
	t.assert_eq(popped, panel, "InventoryPanel popped")
	t.assert_eq(stack.depth(), 0, "Stack depth 0 after inventory pop")
	t.assert_eq(stack.get_child_count(), 0, "Stack child count 0 after inventory pop")
	_assert_screen_motion_sane(panel, "Inventory popped", t)
	_assert_popup_sane(panel._panel, panel._scrim, "Inventory popped", t)

	var after_snapshot: String = JSON.stringify(state.serialize_snapshot())
	t.assert_eq(after_snapshot, before_snapshot, "InventoryPanel must not mutate BattleState")

	panel.configure(null, registry, [] as Array[UnitInstance])
	t.assert_true(
		panel._get_default_focus_control() == panel._close_btn,
		"InventoryPanel falls back to Close focus only when nothing else is focusable"
	)

	_unmount(stack)
	_unmount(panel)


func _test_unit_inspect_motion(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var panel: UnitInspectPanel = UnitInspectPanel.new()
	var closed_count: Array[int] = [0]
	var class_requests: Array[Dictionary] = []
	panel.closed.connect(func() -> void:
		closed_count[0] += 1
	)
	panel.class_change_requested.connect(func(unit_id: String, new_class_id: String) -> void:
		class_requests.append({ "unit_id": unit_id, "class_id": new_class_id })
	)

	panel.configure(unit, registry, true)
	t.assert_not_null(panel._panel, "Inspect panel built")
	t.assert_true(panel._class_change_panel.visible, "Class change panel visible for actionable unit")
	t.assert_not_null(panel._sprite_rect.texture, "Inspect portrait should resolve a texture for player_1")
	t.assert_eq(
		panel._sprite_rect.texture_filter,
		CanvasItem.TEXTURE_FILTER_LINEAR,
		"Inspect should render crisp linear-filtered portrait art rather than nearest sprite pixels"
	)
	t.assert_not_null(panel._derived_stats_row, "Inspect should build a derived combat stats row")
	t.assert_eq(
		panel._derived_stats_row.get_child_count(),
		UnitInspectPanel.DERIVED_STAT_KEYS.size(),
		"Derived combat stats row should hold ATK/HIT/AVO/CRIT/AS/RNG cells"
	)
	for derived_key: String in UnitInspectPanel.DERIVED_STAT_KEYS:
		var derived_label: Label = panel._derived_stat_labels.get(derived_key) as Label
		t.assert_not_null(derived_label, "Derived stat label '%s' should exist" % derived_key)
		if derived_label != null:
			t.assert_true(
				derived_label.text != "--" and derived_label.text != "",
				"Derived stat '%s' should show a computed value" % derived_key
			)
	t.assert_false(panel._class_ids.has("frost_monarch"), "Class change should exclude frost_monarch boss class")
	t.assert_false(panel._class_ids.has("veil_queen"), "Class change should exclude veil_queen boss class")
	t.assert_true(
		panel._class_ids.has(unit.active_class_id),
		"Class change should keep the unit's active class selectable"
	)
	_assert_popup_sane(panel._panel, panel._scrim, "Inspect initial", t)
	t.assert_eq(panel._class_change_panel.scale, Vector2.ONE, "Class change panel scale sane headless")
	t.assert_eq(panel._class_change_panel.modulate.a, 1.0, "Class change panel alpha sane headless")
	t.assert_eq(panel._sprite_frame.scale, Vector2.ONE, "Sprite frame scale sane headless")
	t.assert_eq(panel._sprite_frame.modulate, Color.WHITE, "Sprite frame modulate sane headless")
	t.assert_eq(panel._class_preview_label.modulate, Color.WHITE, "Class preview label modulate sane headless")
	t.assert_eq(panel._close_btn.scale, Vector2.ONE, "Close button scale sane headless")
	t.assert_eq(panel._stats_grid.get_child_count(), 10, "Inspect grid should build 10 stat cards")
	var equip_rows: int = panel._equip_vbox.get_child_count()
	var bag_rows: int = panel._bag_vbox.get_child_count()
	var direct_children: int = panel.get_child_count()

	# Hover avatar transitions safely headless and returns to rest.
	panel._on_sprite_frame_hover(true)
	t.assert_eq(panel._sprite_frame.scale, Vector2.ONE, "Hover enter keeps scale sane headless")
	panel._on_sprite_frame_hover(false)
	t.assert_eq(panel._sprite_frame.scale, Vector2.ONE, "Hover exit resets scale")
	t.assert_eq(panel._sprite_frame.modulate, Color.WHITE, "Hover exit resets modulate")

	# Explicit allowed_class_ids restricts the class list to exactly those classes.
	panel.configure(unit, registry, true, ["vanguard", "mage"] as Array[String])
	t.assert_eq(panel._class_ids, ["vanguard", "mage"] as Array[String], "allowed_class_ids should restrict class change options")
	panel.configure(unit, registry, true)

	# Skill trigger badges should show human-readable labels instead of raw snake_case triggers.
	var skill_unit: UnitInstance = UnitInstance.create_from_spawn(
		{ "unit_id": "inspect_skills_test", "character_id": "rowan", "x": 0, "y": 0 },
		registry
	)
	skill_unit.job_xp["vanguard"] = 100
	panel.configure(skill_unit, registry, true)
	var skill_label_texts: Array[String] = []
	_collect_label_texts(panel._skills_vbox, skill_label_texts)
	t.assert_true(skill_label_texts.has("Combat"), "on_forecast trigger should be shown as Combat")
	t.assert_true(skill_label_texts.has("Attack"), "on_attack trigger should be shown as Attack")
	t.assert_true(skill_label_texts.has("Defend"), "on_defend trigger should be shown as Defend")
	var has_raw_trigger_text: bool = false
	for lbl_text: String in skill_label_texts:
		if lbl_text.contains("on_forecast") or lbl_text.contains("on_attack") or lbl_text.contains("on_defend"):
			has_raw_trigger_text = true
	t.assert_false(has_raw_trigger_text, "Skill badges must not display raw snake_case trigger IDs")
	panel.configure(unit, registry, true)

	# Class change option targeting emits class_change_requested and flashes preview label.
	var chosen_idx: int = -1
	var chosen_class_id: String = ""
	for i: int in range(panel._class_ids.size()):
		if panel._class_ids[i] != unit.active_class_id:
			chosen_idx = i
			chosen_class_id = panel._class_ids[i]
			break
	t.assert_true(chosen_idx >= 0, "Registry should expose at least one alternate class for player_1")
	if chosen_idx >= 0:
		panel._class_option.select(chosen_idx)
		panel._on_class_option_selected(chosen_idx)
		t.assert_eq(panel.get_selected_class_id(), chosen_class_id, "Selected class id updates")
		t.assert_eq(panel._class_preview_label.modulate, Color.WHITE, "Class preview label flash settles headless")
		t.assert_true(
			panel._class_preview_label.text.contains("Changes:"),
			"Class change preview should include stat deltas versus the current class"
		)
		t.assert_false(panel._switch_class_btn.disabled, "Switch class button enabled for alternate class")
		panel._switch_class_btn.pressed.emit()
		t.assert_eq(class_requests.size(), 1, "Switch Class emits class_change_requested once")
		if not class_requests.is_empty():
			t.assert_eq(String(class_requests[0]["unit_id"]), unit.unit_id, "class_change_requested unit id matches")
			t.assert_eq(String(class_requests[0]["class_id"]), chosen_class_id, "class_change_requested class id matches")
	panel._close_btn.pressed.emit()
	t.assert_eq(closed_count[0], 1, "Close button emits closed")

	# Repeated configure/refresh must not accumulate nodes or leave transforms skewed.
	for cycle: int in range(6):
		panel.configure(unit, registry, true)
		t.assert_eq(panel._stats_grid.get_child_count(), 10, "Cycle %d: stat cards stable" % cycle)
		t.assert_eq(panel._equip_vbox.get_child_count(), equip_rows, "Cycle %d: equip rows stable" % cycle)
		t.assert_eq(panel._bag_vbox.get_child_count(), bag_rows, "Cycle %d: bag rows stable" % cycle)
		t.assert_eq(panel.get_child_count(), direct_children, "Cycle %d: panel direct children stable" % cycle)
		_assert_popup_sane(panel._panel, panel._scrim, "Inspect cycle %d" % cycle, t)
		t.assert_eq(panel._class_change_panel.scale, Vector2.ONE, "Cycle %d: class panel scale sane" % cycle)
		t.assert_eq(panel._sprite_frame.scale, Vector2.ONE, "Cycle %d: sprite scale sane" % cycle)
		t.assert_eq(panel._class_preview_label.modulate, Color.WHITE, "Cycle %d: preview modulate sane" % cycle)

	# Disabling class change hides section cleanly, then re-enabling can reveal it again.
	panel.configure(unit, registry, false)
	t.assert_false(panel._class_change_panel.visible, "Class change panel hidden when not allowed")
	t.assert_eq(panel._class_change_panel.scale, Vector2.ONE, "Hidden class panel scale sane")
	panel.configure(unit, registry, true)
	t.assert_true(panel._class_change_panel.visible, "Class change panel visible again when allowed")
	t.assert_eq(panel._class_change_panel.modulate.a, 1.0, "Revealed class panel alpha sane headless")

	# Empty unit configure remains safe and keeps transforms sane.
	panel.configure(null, registry, true)
	t.assert_eq(panel._name_label.text, "No Unit Selected", "Empty configure updates title")
	t.assert_false(panel._class_change_panel.visible, "Empty configure hides class change panel")
	_assert_popup_sane(panel._panel, panel._scrim, "Inspect empty", t)

	# Restore unit, push/pop through UiStack for screen transition sanity.
	panel.configure(unit, registry, true)
	var stack: UiStack = UiStack.new()
	_mount(stack, t)
	stack.push_screen(panel)
	t.assert_eq(stack.depth(), 1, "UnitInspectPanel pushed depth 1")
	t.assert_eq(stack.get_child_count(), 1, "UnitInspectPanel child count 1")
	_assert_screen_motion_sane(panel, "Inspect screen", t)
	_assert_popup_sane(panel._panel, panel._scrim, "Inspect pushed", t)
	panel.on_revealed()
	var popped: UiScreen = stack.pop_screen(false)
	t.assert_eq(popped, panel, "UnitInspectPanel popped")
	t.assert_eq(stack.depth(), 0, "Stack depth 0 after inspect pop")
	t.assert_eq(stack.get_child_count(), 0, "Stack child count 0 after inspect pop")
	_assert_screen_motion_sane(panel, "Inspect popped", t)
	_assert_popup_sane(panel._panel, panel._scrim, "Inspect popped", t)

	var after_snapshot: String = JSON.stringify(state.serialize_snapshot())
	t.assert_eq(after_snapshot, before_snapshot, "UnitInspectPanel must not mutate BattleState")

	_unmount(stack)
	_unmount(panel)

func _copy_forecast_to_support(base: CombatForecast) -> CombatForecast:
	var copy: CombatForecast = CombatForecast.new()
	for key: String in [
		"attacker_id",
		"defender_id",
		"attacker_weapon_id",
		"defender_weapon_id",
		"distance",
		"attacker_can_attack",
		"defender_can_counter",
		"attacker_damage",
		"attacker_hit",
		"attacker_crit",
		"attacker_strikes",
		"defender_damage",
		"defender_hit",
		"defender_crit",
		"defender_strikes",
		"attacker_triangle",
		"defender_triangle",
		"attacker_effective",
		"defender_effective",
		"attacker_triggered_skills",
		"defender_triggered_skills",
		"attacker_hp_before",
		"defender_hp_before",
		"attacker_as",
		"defender_as",
		"attacker_elevation_diff",
		"defender_elevation_diff",
	]:
		copy.set(key, base.get(key))
	return copy


func _test_combat_forecast_support_bond_pills(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var pair: Dictionary = _find_attackable_pair(state, registry)
	t.assert_false(pair.is_empty(), "Expected an attackable player->enemy pair on demo_skirmish")
	if pair.is_empty():
		return

	var attacker: UnitInstance = pair["attacker"] as UnitInstance
	var defender: UnitInstance = pair["defender"] as UnitInstance
	var override_pos: Vector2i = pair["override_pos"] as Vector2i
	var base_forecast: CombatForecast = state.get_combat_forecast(attacker.unit_id, defender.unit_id, override_pos)
	t.assert_not_null(base_forecast, "Forecast should resolve for support bond test")
	if base_forecast == null:
		return

	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var panel: CombatForecastPanel = CombatForecastPanel.new()

	# Zero / missing support fields keep both pills hidden with empty helper text.
	panel.configure(base_forecast, attacker, defender, registry)
	t.assert_false(panel._atk_support_panel.visible, "Zero attacker support hides attacker bond pill")
	t.assert_false(panel._def_support_panel.visible, "Zero defender support hides defender bond pill")
	t.assert_eq(panel.get_attacker_support_text(), "", "Zero attacker support helper returns empty")
	t.assert_eq(panel.get_defender_support_text(), "", "Zero defender support helper returns empty")

	# Rank alone with all zero bonuses still stays hidden.
	var rank_only: CombatForecast = _copy_forecast_to_support(base_forecast)
	rank_only.attacker_support_rank = "A"
	rank_only.defender_support_rank = "C"
	panel.configure(rank_only, attacker, defender, registry)
	t.assert_false(panel._atk_support_panel.visible, "Rank-only attacker support hides pill")
	t.assert_false(panel._def_support_panel.visible, "Rank-only defender support hides pill")
	t.assert_eq(panel.get_attacker_support_text(), "", "Rank-only attacker helper returns empty")
	t.assert_eq(panel.get_defender_support_text(), "", "Rank-only defender helper returns empty")

	# Attacker B-rank support displays rank + non-zero stats; zero crit omitted on C-like partials.
	var support_forecast: CombatForecast = _copy_forecast_to_support(base_forecast)
	support_forecast.attacker_support_hit = 10
	support_forecast.attacker_support_avoid = 10
	support_forecast.attacker_support_crit = 5
	support_forecast.attacker_support_rank = "B"
	support_forecast.defender_support_hit = 5
	support_forecast.defender_support_avoid = 0
	support_forecast.defender_support_crit = 0
	support_forecast.defender_support_rank = ""
	panel.configure(support_forecast, attacker, defender, registry)
	t.assert_true(panel._atk_support_panel.visible, "Attacker bond pill visible when bonuses > 0")
	t.assert_eq(
		panel.get_attacker_support_text(),
		"Bond B  +10 Hit  +10 Avo  +5 Crit",
		"Attacker bond pill shows rank and non-zero stats"
	)
	t.assert_eq(
		panel._atk_support_label.get_theme_color("font_color"),
		TacticalUiTheme.GREEN,
		"Attacker bond pill uses rose-gold accent"
	)
	t.assert_true(panel._def_support_panel.visible, "Defender bond pill visible when hit > 0")
	t.assert_eq(
		panel.get_defender_support_text(),
		"Bond  +5 Hit",
		"Defender bond pill omits empty rank and zero stats"
	)
	t.assert_false(panel.get_defender_support_text().contains("Avo"), "Zero avoid stat is omitted")
	t.assert_false(panel.get_defender_support_text().contains("Crit"), "Zero crit stat is omitted")
	t.assert_eq(
		panel._def_support_label.get_theme_color("font_color"),
		TacticalUiTheme.GREEN,
		"Defender bond pill uses rose-gold accent"
	)

	# Panel must read without mutating forecast or units/battle state.
	t.assert_eq(support_forecast.attacker_support_hit, 10, "Forecast attacker support hit unchanged")
	t.assert_eq(support_forecast.defender_support_rank, "", "Forecast defender support rank unchanged")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		before_snapshot,
		"CombatForecastPanel support bond rendering must not mutate BattleState"
	)

	# Empty state hides both support pills cleanly.
	panel.configure(null, null, null, registry)
	t.assert_false(panel._atk_support_panel.visible, "Empty forecast hides attacker bond pill")
	t.assert_false(panel._def_support_panel.visible, "Empty forecast hides defender bond pill")
	t.assert_eq(panel.get_attacker_support_text(), "", "Empty forecast attacker bond text empty")
	t.assert_eq(panel.get_defender_support_text(), "", "Empty forecast defender bond text empty")
	panel.free()


func _test_forecast_verdict(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	t.assert_empty(registry.load_all(), "Data packs should load")
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var attacker: UnitInstance = state.get_unit("player_1")
	var defender: UnitInstance = state.get_unit("enemy_1")
	var panel: CombatForecastPanel = CombatForecastPanel.new()
	_mount(panel, t)
	# Attacker damage, defender damage, counter, in range -> what the headline says, in whose colour.
	var cases: Array[Array] = [
		[6, 2, true, true, "%s comes out ahead" % attacker.display_name, TacticalUiTheme.BLUE],
		[2, 6, true, true, "%s comes out ahead" % defender.display_name, TacticalUiTheme.RED],
		[4, 4, true, true, "An even exchange", TacticalUiTheme.BONE],
		[99, 2, true, true, "%s defeats %s" % [attacker.display_name, defender.display_name], TacticalUiTheme.BLUE],
		[2, 99, true, true, "%s defeats %s" % [defender.display_name, attacker.display_name], TacticalUiTheme.RED],
		[0, 0, true, true, "Neither side takes damage", TacticalUiTheme.BONE],
		[6, 9, false, true, "%s comes out ahead" % attacker.display_name, TacticalUiTheme.BLUE],
		[6, 2, true, false, "%s is out of range" % defender.display_name, TacticalUiTheme.BONE],
	]
	for row: Array in cases:
		var forecast: CombatForecast = CombatForecast.new()
		forecast.attacker_id = attacker.unit_id
		forecast.defender_id = defender.unit_id
		forecast.attacker_hp_before = attacker.hp
		forecast.defender_hp_before = defender.hp
		forecast.attacker_damage = row[0]
		forecast.defender_damage = row[1]
		forecast.attacker_strikes = 1
		forecast.defender_strikes = 1
		forecast.defender_can_counter = row[2]
		forecast.attacker_can_attack = row[3]
		panel.configure(forecast, attacker, defender, registry)
		t.assert_eq(panel._verdict_label.text, String(row[4]), "Headline for %s" % str(row.slice(0, 4)))
		t.assert_eq(panel._verdict_label.get_theme_color("font_color"), row[5] as Color, "Colour of '%s'" % row[4])
	_unmount(panel)


func _test_panels_follow_skin(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	t.assert_empty(registry.load_all(), "Data packs should load")
	var skin_before: String = TacticalUiTheme.skin_id()
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_unit("player_1")
	var foe: UnitInstance = state.get_unit("enemy_1")
	var ally: UnitInstance = state.get_unit("player_2")
	unit.bag.append(ItemInstance.from_def(registry.get_item_def("steel_sword")))
	ally.bag.append(ItemInstance.from_def(registry.get_item_def("vulnerary")))
	var sent: Array[String] = []

	var forecast_panel: CombatForecastPanel = CombatForecastPanel.new()
	_mount(forecast_panel, t)
	forecast_panel.configure(state.get_combat_forecast(unit.unit_id, foe.unit_id, foe.pos + Vector2i(1, 0)), unit, foe, registry)
	forecast_panel.cancelled.connect(func() -> void: sent.append("cancelled"))
	forecast_panel.weapon_swap_requested.connect(func(_bag_index: int) -> void: sent.append("swap"))
	forecast_panel._focus_nav_control(forecast_panel._cancel_btn)

	var trade_panel: InventoryPanel = InventoryPanel.new()
	_mount(trade_panel, t)
	trade_panel.configure_trade(unit, ally, registry, [ally] as Array[UnitInstance])
	trade_panel._on_mark_give_pressed(0)
	trade_panel._on_mark_take_pressed(0)
	trade_panel.closed.connect(func() -> void: sent.append("closed"))
	trade_panel.trade_requested.connect(func(_id: String, _give: int, _take: int) -> void: sent.append("trade"))

	var inspect_panel: UnitInspectPanel = UnitInspectPanel.new()
	_mount(inspect_panel, t)
	inspect_panel.configure(unit, registry, true)
	inspect_panel.set_support_bonds([{ "partner_id": "lyra", "points": 50, "rank": "B" }] as Array[Dictionary])
	var mage: int = inspect_panel._class_ids.find("mage")
	inspect_panel._class_option.select(mage)
	inspect_panel._on_class_option_selected(mage)
	inspect_panel.closed.connect(func() -> void: sent.append("closed"))
	inspect_panel.class_change_requested.connect(func(_id: String, _class: String) -> void: sent.append("class"))

	var panels: Array[UiScreen] = [forecast_panel, trade_panel, inspect_panel]
	var texts_before: Array = panels.map(_visible_texts)
	for skin_id: String in ["manuscript", "pixel_kingdom", "sun_legion", "royal_gilt"]:
		TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_id))
		for i: int in range(panels.size()):
			t.assert_eq(_visible_texts(panels[i]), texts_before[i], "Panel %d should read the same in %s" % [i, skin_id])
			t.assert_eq(panels[i].get_child_count(), 2, "Panel %d should not keep its old controls in %s" % [i, skin_id])
		t.assert_eq(
			forecast_panel._get_current_focus_control(), forecast_panel._cancel_btn, "Cancel should stay chosen in %s" % skin_id
		)
		t.assert_false(trade_panel._trade_swap_btn.disabled, "Marked items should stay marked in %s" % skin_id)
		t.assert_eq(inspect_panel.get_selected_class_id(), "mage", "The chosen class should stay chosen in %s" % skin_id)
		t.assert_eq(
			forecast_panel._verdict_label.get_theme_color("font_color"),
			TacticalUiTheme.BLUE if forecast_panel._verdict_label.text.begins_with(unit.display_name) else TacticalUiTheme.RED,
			"The headline should take the colours of %s" % skin_id
		)
		t.assert_eq(
			trade_panel._close_btn.custom_minimum_size.x, trade_panel._trade_swap_btn.custom_minimum_size.x,
			"Close and Swap should be equally wide in %s" % skin_id
		)
	t.assert_empty(sent, "Changing the skin should send no signals")

	for panel: UiScreen in panels:
		_unmount(panel)
	TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_before) if skin_before != "" else {})


## Every text on a screen that is shown, in order.
func _visible_texts(root: Node) -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for node: Node in root.find_children("*", "Control", true, false):
		if (node as Control).visible and (node is Label or node is Button):
			texts.append(String(node.get("text")))
	return texts
