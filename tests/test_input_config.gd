extends RefCounted
## Headless unit tests for InputConfig default bindings, formatting, persistence, and InputMap sync.

const TEST_CONTROLS_PATH: String = "user://test_controls.json"
const TEST_ROUTER_CONTROLS_PATH: String = "user://test_router_controls.json"
const MISSING_CONTROLS_PATH: String = "user://nonexistent_test_controls_missing.json"

const EXPECTED_ACTIONS: PackedStringArray = [
	"confirm",
	"cancel",
	"move_up",
	"move_down",
	"move_left",
	"move_right",
	"camera_rot_left",
	"camera_rot_right",
	"camera_zoom_in",
	"camera_zoom_out",
	"danger_zone",
	"inspect",
	"rollback",
	"end_turn",
	"pause",
]


func run_tests(t: TestContext) -> void:
	t.run_case("default_bindings_cover_all_15_actions", func() -> void:
		_test_default_bindings_cover_all_15_actions(t)
	)
	t.run_case("format_binding_and_action_hint", func() -> void:
		_test_format_binding_and_action_hint(t)
	)
	t.run_case("remap_save_reload_persistence", func() -> void:
		_test_remap_save_reload_persistence(t)
	)
	t.run_case("load_missing_file_falls_back_to_defaults", func() -> void:
		_test_load_missing_file_falls_back_to_defaults(t)
	)
	t.run_case("apply_to_input_map_registers_actions", func() -> void:
		_test_apply_to_input_map_registers_actions(t)
	)
	t.run_case("conflicting_bindings_rejected_and_primaries_unique", func() -> void:
		_test_conflicting_bindings_rejected(t)
	)
	t.run_case("input_router_capture_cancel_and_conflict_rejection", func() -> void:
		_test_router_capture_cancel_and_conflict(t)
	)
	t.run_case("pause_menu_capture_cancel_conflict_and_success", func() -> void:
		_test_pause_menu_capture_flow(t)
	)
	t.run_case("rebind_preserves_other_device_bindings_and_dedupes", func() -> void:
		_test_rebind_preserves_device_bindings(t)
	)
	t.run_case("left_mouse_button_rejected_during_rebind_capture", func() -> void:
		_test_router_rejects_left_mouse_capture(t)
	)
	t.run_case("pause_menu_displays_multi_device_bindings", func() -> void:
		_test_pause_menu_shows_full_bindings(t)
	)
	t.run_case("gamepad_triggers_emit_zoom_and_right_stick_pans", func() -> void:
		_test_gamepad_trigger_zoom_and_right_stick_pan(t)
	)


func _test_default_bindings_cover_all_15_actions(t: TestContext) -> void:
	var config: InputConfig = InputConfig.new()
	t.assert_eq(InputConfig.ALL_ACTIONS.size(), 15, "ALL_ACTIONS should contain exactly 15 semantic actions")

	for action: String in EXPECTED_ACTIONS:
		t.assert_true(InputConfig.ALL_ACTIONS.has(action), "ALL_ACTIONS should include '%s'" % action)
		var bindings: Array[Dictionary] = config.get_bindings(action)
		t.assert_gt(float(bindings.size()), 0.0, "Action '%s' should have default bindings" % action)
		for b: Dictionary in bindings:
			t.assert_true(b.has("type"), "Binding for '%s' must have 'type'" % action)
			t.assert_true(b.has("code"), "Binding for '%s' must have 'code'" % action)
			t.assert_eq(typeof(b["code"]), TYPE_INT, "Binding code for '%s' must be int" % action)

	# Spot-check key multi-device defaults
	t.assert_true(_has_binding(config.get_bindings("confirm"), "key", int(KEY_ENTER)), "confirm has Enter")
	t.assert_true(_has_binding(config.get_bindings("confirm"), "key", int(KEY_SPACE)), "confirm has Space")
	t.assert_true(_has_binding(config.get_bindings("confirm"), "key", int(KEY_Z)), "confirm has Z")
	t.assert_true(_has_binding(config.get_bindings("confirm"), "joy_button", int(JOY_BUTTON_A)), "confirm has Joypad A")

	t.assert_true(_has_binding(config.get_bindings("cancel"), "key", int(KEY_ESCAPE)), "cancel has Escape")
	t.assert_true(_has_binding(config.get_bindings("cancel"), "mouse_button", int(MOUSE_BUTTON_RIGHT)), "cancel has RMB")
	t.assert_true(_has_binding(config.get_bindings("cancel"), "joy_button", int(JOY_BUTTON_B)), "cancel has Joypad B")

	t.assert_true(_has_binding(config.get_bindings("camera_rot_left"), "key", int(KEY_Q)), "camera_rot_left has Q")
	t.assert_true(_has_binding(config.get_bindings("camera_rot_left"), "joy_button", int(JOY_BUTTON_LEFT_SHOULDER)), "camera_rot_left has LB")
	t.assert_true(_has_binding(config.get_bindings("camera_rot_right"), "key", int(KEY_E)), "camera_rot_right has E")
	t.assert_true(_has_binding(config.get_bindings("camera_rot_right"), "joy_button", int(JOY_BUTTON_RIGHT_SHOULDER)), "camera_rot_right has RB")

	t.assert_true(_has_binding(config.get_bindings("camera_zoom_in"), "mouse_button", int(MOUSE_BUTTON_WHEEL_UP)), "camera_zoom_in has Wheel Up")
	t.assert_true(_has_binding(config.get_bindings("camera_zoom_out"), "mouse_button", int(MOUSE_BUTTON_WHEEL_DOWN)), "camera_zoom_out has Wheel Down")


func _test_format_binding_and_action_hint(t: TestContext) -> void:
	var config: InputConfig = InputConfig.new()
	t.assert_eq(config.format_binding({ "type": "key", "code": int(KEY_Q) }), "Q", "KEY_Q label")
	t.assert_eq(config.format_binding({ "type": "key", "code": int(KEY_ENTER) }), "Enter", "KEY_ENTER label")
	t.assert_eq(config.format_binding({ "type": "joy_button", "code": int(JOY_BUTTON_RIGHT_SHOULDER) }), "RB", "RB label")
	t.assert_eq(config.format_binding({ "type": "mouse_button", "code": int(MOUSE_BUTTON_RIGHT) }), "RMB", "RMB label")
	t.assert_eq(config.format_binding({ "type": "mouse_button", "code": int(MOUSE_BUTTON_WHEEL_UP) }), "Wheel Up", "Wheel Up label")

	t.assert_eq(config.format_action_hint("camera_rot_left"), "Q", "Default primary hint for camera_rot_left")
	t.assert_eq(config.format_action_hint("camera_rot_left", "gamepad"), "LB", "Gamepad hint for camera_rot_left")
	t.assert_eq(config.format_action_hint("cancel", "mouse"), "RMB", "Mouse hint for cancel")


func _test_remap_save_reload_persistence(t: TestContext) -> void:
	_cleanup_file(TEST_CONTROLS_PATH)

	var config: InputConfig = InputConfig.new()
	var custom_binding: Dictionary = { "type": "key", "code": int(KEY_BRACKETLEFT) }
	config.set_primary_binding("camera_rot_left", custom_binding)

	# Verify add_binding appends unique bindings and ignores duplicates
	var extra_binding: Dictionary = { "type": "key", "code": int(KEY_COMMA) }
	config.add_binding("camera_rot_left", extra_binding)
	config.add_binding("camera_rot_left", extra_binding)
	var before_save: Array[Dictionary] = config.get_bindings("camera_rot_left")
	t.assert_eq(before_save.size(), 3, "Primary + Joypad LB + deduplicated extra binding")
	t.assert_eq(before_save[0]["type"], "key", "Primary binding type updated")
	t.assert_eq(before_save[0]["code"], int(KEY_BRACKETLEFT), "Primary binding code updated")

	var save_err: Error = config.save_to_file(TEST_CONTROLS_PATH)
	t.assert_eq(save_err, OK, "save_to_file should succeed")
	t.assert_true(FileAccess.file_exists(TEST_CONTROLS_PATH), "Saved controls file should exist")

	var reloaded: InputConfig = InputConfig.new()
	var load_err: Error = reloaded.load_from_file(TEST_CONTROLS_PATH)
	t.assert_eq(load_err, OK, "load_from_file should succeed")

	var after_reload: Array[Dictionary] = reloaded.get_bindings("camera_rot_left")
	t.assert_eq(after_reload.size(), 3, "Reloaded camera_rot_left binding count should match")
	t.assert_eq(after_reload[0]["type"], "key", "Reloaded primary type should match")
	t.assert_eq(after_reload[0]["code"], int(KEY_BRACKETLEFT), "Reloaded primary code should match")
	t.assert_eq(typeof(after_reload[0]["code"]), TYPE_INT, "Reloaded JSON code must be normalized to int")
	t.assert_true(_has_binding(after_reload, "joy_button", int(JOY_BUTTON_LEFT_SHOULDER)), "Secondary gamepad binding preserved")
	t.assert_true(_has_binding(after_reload, "key", int(KEY_COMMA)), "Added extra binding preserved")

	# Confirm unrelated actions survived intact
	t.assert_true(_has_binding(reloaded.get_bindings("camera_rot_right"), "key", int(KEY_E)), "Unmodified action remains intact")

	_cleanup_file(TEST_CONTROLS_PATH)
	t.assert_false(FileAccess.file_exists(TEST_CONTROLS_PATH), "Temp controls file should be cleaned up")


func _test_load_missing_file_falls_back_to_defaults(t: TestContext) -> void:
	_cleanup_file(MISSING_CONTROLS_PATH)

	var config: InputConfig = InputConfig.new()
	config.set_primary_binding("camera_rot_left", { "type": "key", "code": int(KEY_L) })
	var err: Error = config.load_from_file(MISSING_CONTROLS_PATH)
	t.assert_eq(err, ERR_FILE_NOT_FOUND, "Missing file returns ERR_FILE_NOT_FOUND")
	t.assert_eq(config.get_bindings("camera_rot_left")[0]["code"], int(KEY_Q), "Missing file falls back cleanly to defaults")


func _test_apply_to_input_map_registers_actions(t: TestContext) -> void:
	var config: InputConfig = InputConfig.new()
	config.apply_to_input_map()

	for action: String in InputConfig.ALL_ACTIONS:
		t.assert_true(InputMap.has_action(action), "InputMap should have action '%s'" % action)
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		t.assert_eq(events.size(), config.get_bindings(action).size(), "InputMap event count for '%s' matches config" % action)

	var ev_q: InputEventKey = InputEventKey.new()
	ev_q.keycode = KEY_Q
	ev_q.pressed = true
	t.assert_true(InputMap.event_is_action(ev_q, "camera_rot_left"), "KEY_Q should match camera_rot_left in InputMap")

	# Verify re-applying after remap updates InputMap cleanly without stale events
	config.set_primary_binding("camera_rot_left", { "type": "key", "code": int(KEY_L) })
	config.apply_to_input_map()

	var ev_l: InputEventKey = InputEventKey.new()
	ev_l.keycode = KEY_L
	ev_l.pressed = true
	t.assert_true(InputMap.event_is_action(ev_l, "camera_rot_left"), "KEY_L should match remapped camera_rot_left")
	t.assert_false(InputMap.event_is_action(ev_q, "camera_rot_left"), "Old KEY_Q binding should be cleared after remap")

	# Restore defaults in InputMap
	config.reset_defaults()
	config.apply_to_input_map()


func _test_conflicting_bindings_rejected(t: TestContext) -> void:
	var config: InputConfig = InputConfig.new()
	t.assert_eq(
		config.find_binding_owner({ "type": "key", "code": int(KEY_ESCAPE) }),
		"cancel",
		"Escape should be owned by cancel"
	)
	t.assert_eq(
		config.find_binding_owner({ "type": "mouse_button", "code": int(MOUSE_BUTTON_RIGHT) }),
		"cancel",
		"RMB should be owned by cancel"
	)
	t.assert_eq(
		config.find_binding_owner({ "type": "joy_button", "code": int(JOY_BUTTON_B) }),
		"cancel",
		"Joypad B should be owned by cancel"
	)
	t.assert_eq(
		config.find_binding_owner({ "type": "key", "code": int(KEY_ESCAPE) }, "cancel"),
		"",
		"Excluding owning action should report no conflict"
	)
	t.assert_true(
		config.is_binding_available_for("confirm", { "type": "key", "code": int(KEY_K) }),
		"Unused KEY_K should be available for confirm"
	)
	t.assert_false(
		config.is_binding_available_for("confirm", { "type": "key", "code": int(KEY_ESCAPE) }),
		"Escape should not be available for confirm"
	)

	# Direct set_primary_binding / add_binding reject conflicts without mutating anything.
	config.set_primary_binding("confirm", { "type": "key", "code": int(KEY_ESCAPE) })
	t.assert_eq(
		config.get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm must not steal cancel's Escape primary"
	)
	t.assert_eq(
		config.get_bindings("cancel")[0]["code"],
		int(KEY_ESCAPE),
		"cancel must keep Escape primary"
	)
	config.set_primary_binding("confirm", { "type": "mouse_button", "code": int(MOUSE_BUTTON_RIGHT) })
	t.assert_eq(
		config.get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm must not steal cancel's RMB"
	)
	config.add_binding("confirm", { "type": "key", "code": int(KEY_ESCAPE) })
	t.assert_false(
		_has_binding(config.get_bindings("confirm"), "key", int(KEY_ESCAPE)),
		"add_binding must also reject bindings owned by another action"
	)

	# Free key rebound succeeds, dedupes within action, and blocks other actions stealing it.
	config.set_primary_binding("confirm", { "type": "key", "code": int(KEY_K) })
	t.assert_eq(
		config.get_bindings("confirm")[0]["code"],
		int(KEY_K),
		"Free key should become new primary binding"
	)
	config.add_binding("confirm", { "type": "key", "code": int(KEY_K) })
	var k_count: int = 0
	for b: Dictionary in config.get_bindings("confirm"):
		if String(b.get("type", "")) == "key" and int(b.get("code", -1)) == int(KEY_K):
			k_count += 1
	t.assert_eq(k_count, 1, "Duplicate binding within same action should be deduped")
	config.set_primary_binding("inspect", { "type": "key", "code": int(KEY_K) })
	t.assert_eq(
		config.get_bindings("inspect")[0]["code"],
		int(KEY_I),
		"Other action must not steal KEY_K from confirm"
	)
	t.assert_false(
		config.has_conflicting_primary_bindings(),
		"Primary bindings must remain unique and deterministic"
	)
	t.assert_true(
		_all_action_bindings_disjoint(config),
		"All bindings across actions should remain disjoint"
	)


func _test_router_capture_cancel_and_conflict(t: TestContext) -> void:
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	var router: InputRouter = InputRouter.new()
	router.config_path = TEST_ROUTER_CONTROLS_PATH

	var captured: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	var cancelled_count: Array[int] = [0]
	var callback_calls: Array[int] = [0]
	router.binding_captured.connect(func(action: String, binding: Dictionary) -> void:
		captured.append({ "action": action, "binding": binding })
	)
	router.binding_capture_cancelled.connect(func() -> void:
		cancelled_count[0] += 1
	)
	router.binding_capture_rejected.connect(func(action: String, binding: Dictionary, conflict_action: String) -> void:
		rejected.append({ "action": action, "binding": binding, "conflict": conflict_action })
	)
	var cb: Callable = func(_action: String, _binding: Dictionary) -> void:
		callback_calls[0] += 1

	# 1. Escape cancels capture without assigning or invoking success callback.
	router.capture_next_binding_for("confirm", cb)
	t.assert_true(router.is_capturing(), "Router should enter capture mode")
	var esc_ev: InputEventKey = InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	router._input(esc_ev)
	t.assert_false(router.is_capturing(), "Escape must cancel active capture")
	t.assert_eq(cancelled_count[0], 1, "Cancel signal should fire once on Escape")
	t.assert_eq(captured.size(), 0, "Escape cancel must not emit binding_captured")
	t.assert_eq(callback_calls[0], 0, "Escape cancel must not invoke capture callback")
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm binding must stay unchanged after Escape cancel"
	)

	# 2. Right mouse button cancels capture without assigning.
	router.capture_next_binding_for("confirm", cb)
	var rmb_ev: InputEventMouseButton = InputEventMouseButton.new()
	rmb_ev.button_index = MOUSE_BUTTON_RIGHT
	rmb_ev.pressed = true
	router._input(rmb_ev)
	t.assert_false(router.is_capturing(), "RMB must cancel active capture")
	t.assert_eq(cancelled_count[0], 2, "Cancel signal should fire once on RMB")
	t.assert_eq(captured.size(), 0, "RMB cancel must not emit binding_captured")
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm binding must stay unchanged after RMB cancel"
	)

	# 3. Conflict rejection for key + gamepad bindings owned by another action.
	var key_x: InputEventKey = InputEventKey.new()
	key_x.keycode = KEY_X
	key_x.pressed = true
	router.capture_next_binding_for("confirm", cb)
	router._input(key_x)
	t.assert_false(router.is_capturing(), "Conflicting key capture should end immediately")
	var joy_b: InputEventJoypadButton = InputEventJoypadButton.new()
	joy_b.button_index = JOY_BUTTON_B
	joy_b.pressed = true
	router.capture_next_binding_for("confirm", cb)
	router._input(joy_b)
	t.assert_false(router.is_capturing(), "Conflicting gamepad capture should end immediately")
	t.assert_eq(rejected.size(), 2, "Both conflicting captures should emit rejection")
	t.assert_eq(captured.size(), 0, "Rejected captures must not emit binding_captured")
	t.assert_eq(callback_calls[0], 0, "Rejected captures must not invoke capture callback")
	if rejected.size() >= 1:
		t.assert_eq(String(rejected[0].get("action", "")), "confirm", "Rejection should report target action")
		t.assert_eq(String(rejected[0].get("conflict", "")), "cancel", "KEY_X conflict should point to cancel")
	if rejected.size() >= 2:
		t.assert_eq(String(rejected[1].get("conflict", "")), "cancel", "JOY_B conflict should point to cancel")
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm primary kept after conflict rejections"
	)
	t.assert_eq(
		router.get_config().get_bindings("cancel")[0]["code"],
		int(KEY_ESCAPE),
		"cancel primary kept after conflict rejections"
	)
	t.assert_false(
		_has_binding(router.get_config().get_bindings("confirm"), "key", int(KEY_X)),
		"Rejected KEY_X must not be added to confirm"
	)
	t.assert_false(
		_has_binding(router.get_config().get_bindings("confirm"), "joy_button", int(JOY_BUTTON_B)),
		"Rejected Joy B must not be added to confirm"
	)

	# 4. Free key capture succeeds, saves, emits once and invokes callback with (action, binding).
	router.capture_next_binding_for("confirm", cb)
	var key_k: InputEventKey = InputEventKey.new()
	key_k.keycode = KEY_K
	key_k.pressed = true
	router._input(key_k)
	t.assert_false(router.is_capturing(), "Successful capture should finish capture mode")
	t.assert_eq(captured.size(), 1, "Successful capture should emit binding_captured once")
	t.assert_eq(callback_calls[0], 1, "Successful capture callback should run once")
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_K),
		"confirm primary should update to KEY_K"
	)
	t.assert_true(
		FileAccess.file_exists(TEST_ROUTER_CONTROLS_PATH),
		"Successful capture should persist controls file"
	)
	t.assert_false(
		router.get_config().has_conflicting_primary_bindings(),
		"Captured bindings must not introduce duplicate primaries"
	)

	router.get_config().reset_defaults()
	router.get_config().apply_to_input_map()
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	t.assert_false(FileAccess.file_exists(TEST_ROUTER_CONTROLS_PATH), "Temp router controls file cleaned up")
	router.free()


func _test_pause_menu_capture_flow(t: TestContext) -> void:
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	var router: InputRouter = InputRouter.new()
	router.config_path = TEST_ROUTER_CONTROLS_PATH
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	menu.configure(router, true)

	# Escape cancels active rebind and clears menu Listening state.
	menu._on_rebind_pressed("confirm")
	t.assert_true(menu._is_capturing(), "Menu should report capturing after Rebind pressed")
	t.assert_true(router.is_capturing(), "Router should be capturing after Rebind pressed")
	t.assert_eq(menu._capturing_action, "confirm", "Menu should remember target action")
	var esc_ev: InputEventKey = InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	router._input(esc_ev)
	t.assert_false(router.is_capturing(), "Router capture should be cancelled by Escape")
	t.assert_false(menu._is_capturing(), "Menu capture flag should clear on router cancel")
	t.assert_eq(menu._capturing_action, "", "Menu target action should clear on cancel")
	t.assert_true(
		menu._status_label.text.to_lower().contains("cancel"),
		"Menu status should mention cancellation (got: '%s')" % menu._status_label.text
	)
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm binding must stay unchanged after menu cancel"
	)

	# Conflicting key rebind (KEY_Q owned by camera_rot_left) is rejected with status.
	menu._on_rebind_pressed("confirm")
	var q_ev: InputEventKey = InputEventKey.new()
	q_ev.keycode = KEY_Q
	q_ev.pressed = true
	router._input(q_ev)
	t.assert_false(menu._is_capturing(), "Menu capture should end after conflict rejection")
	t.assert_eq(menu._capturing_action, "", "Menu target action should clear on rejection")
	t.assert_true(
		menu._status_label.text.to_lower().contains("already"),
		"Menu status should explain binding conflict (got: '%s')" % menu._status_label.text
	)
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_ENTER),
		"confirm binding must stay unchanged after conflict rejection"
	)
	t.assert_eq(
		router.get_config().get_bindings("camera_rot_left")[0]["code"],
		int(KEY_Q),
		"camera_rot_left must keep its KEY_Q binding"
	)

	# Free key via menu succeeds and updates status.
	menu._on_rebind_pressed("confirm")
	var k_ev: InputEventKey = InputEventKey.new()
	k_ev.keycode = KEY_K
	k_ev.pressed = true
	router._input(k_ev)
	t.assert_false(menu._is_capturing(), "Menu capture should end after successful rebind")
	t.assert_eq(menu._capturing_action, "", "Menu target action should clear after success")
	t.assert_true(
		menu._status_label.text.contains("Updated"),
		"Menu status should confirm update (got: '%s')" % menu._status_label.text
	)
	t.assert_eq(
		router.get_config().get_bindings("confirm")[0]["code"],
		int(KEY_K),
		"confirm binding should update to KEY_K after successful menu capture"
	)

	# Semantic cancel while capturing also cancels without assigning.
	menu._on_rebind_pressed("inspect")
	t.assert_true(router.is_capturing(), "Router should be capturing for inspect rebind")
	t.assert_true(menu.handle_semantic_action("cancel"), "Menu should consume cancel while capturing")
	t.assert_false(router.is_capturing(), "Semantic cancel should end router capture")
	t.assert_eq(menu._capturing_action, "", "Menu target action should clear after semantic cancel")
	t.assert_eq(
		router.get_config().get_bindings("inspect")[0]["code"],
		int(KEY_I),
		"inspect binding must stay unchanged after semantic cancel"
	)

	router.get_config().reset_defaults()
	router.get_config().apply_to_input_map()
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	menu.free()
	router.free()


func _test_rebind_preserves_device_bindings(t: TestContext) -> void:
	var config: InputConfig = InputConfig.new()

	# Rebinding a keyboard+gamepad action with a gamepad button preserves keyboard Q.
	config.set_primary_binding("camera_rot_left", { "type": "joy_button", "code": int(JOY_BUTTON_LEFT_STICK) })
	var after_gamepad: Array[Dictionary] = config.get_bindings("camera_rot_left")
	t.assert_eq(after_gamepad.size(), 2, "Gamepad rebind replaces only same-type binding")
	t.assert_eq(String(after_gamepad[0]["type"]), "joy_button", "New gamepad binding is primary")
	t.assert_eq(int(after_gamepad[0]["code"]), int(JOY_BUTTON_LEFT_STICK), "New gamepad primary code matches")
	t.assert_true(_has_binding(after_gamepad, "key", int(KEY_Q)), "Keyboard Q binding preserved after gamepad rebind")
	t.assert_false(
		_has_binding(after_gamepad, "joy_button", int(JOY_BUTTON_LEFT_SHOULDER)),
		"Old same-type gamepad binding replaced"
	)

	# Rebinding the same action with a keyboard key preserves the gamepad binding.
	config.set_primary_binding("camera_rot_left", { "type": "key", "code": int(KEY_K) })
	var after_key: Array[Dictionary] = config.get_bindings("camera_rot_left")
	t.assert_eq(after_key.size(), 2, "Keyboard rebind replaces only same-type binding")
	t.assert_eq(String(after_key[0]["type"]), "key", "New keyboard binding is primary")
	t.assert_eq(int(after_key[0]["code"]), int(KEY_K), "New keyboard primary code matches")
	t.assert_true(
		_has_binding(after_key, "joy_button", int(JOY_BUTTON_LEFT_STICK)),
		"Gamepad binding preserved after keyboard rebind"
	)
	t.assert_false(_has_binding(after_key, "key", int(KEY_Q)), "Old keyboard binding replaced")

	# Multi-key action + gamepad: gamepad rebind preserves all existing keyboard keys.
	config.set_primary_binding("confirm", { "type": "joy_button", "code": int(JOY_BUTTON_GUIDE) })
	var confirm_list: Array[Dictionary] = config.get_bindings("confirm")
	t.assert_eq(String(confirm_list[0]["type"]), "joy_button", "Confirm primary switched to gamepad")
	t.assert_eq(int(confirm_list[0]["code"]), int(JOY_BUTTON_GUIDE), "Confirm gamepad primary updated")
	t.assert_true(_has_binding(confirm_list, "key", int(KEY_ENTER)), "Confirm Enter preserved")
	t.assert_true(_has_binding(confirm_list, "key", int(KEY_SPACE)), "Confirm Space preserved")
	t.assert_true(_has_binding(confirm_list, "key", int(KEY_Z)), "Confirm Z preserved")
	t.assert_false(_has_binding(confirm_list, "joy_button", int(JOY_BUTTON_A)), "Old joypad A replaced")

	# Re-selecting an already-present key/button never leaves duplicate entries.
	config.set_primary_binding("confirm", { "type": "key", "code": int(KEY_Z) })
	config.set_primary_binding("confirm", { "type": "key", "code": int(KEY_Z) })
	var confirm_after: Array[Dictionary] = config.get_bindings("confirm")
	var z_count: int = 0
	for b: Dictionary in confirm_after:
		if String(b.get("type", "")) == "key" and int(b.get("code", -1)) == int(KEY_Z):
			z_count += 1
	t.assert_eq(z_count, 1, "Same binding deduped within action")
	t.assert_true(_has_binding(confirm_after, "joy_button", int(JOY_BUTTON_GUIDE)), "Other device binding still preserved")
	t.assert_false(config.has_conflicting_primary_bindings(), "Primary bindings stay unique after device-safe rebinds")
	t.assert_true(_all_action_bindings_disjoint(config), "All action bindings stay disjoint after device-safe rebinds")


func _test_router_rejects_left_mouse_capture(t: TestContext) -> void:
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	var router: InputRouter = InputRouter.new()
	router.config_path = TEST_ROUTER_CONTROLS_PATH

	var captured: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	router.binding_captured.connect(func(action: String, binding: Dictionary) -> void:
		captured.append({ "action": action, "binding": binding })
	)
	router.binding_capture_rejected.connect(func(action: String, binding: Dictionary, conflict_action: String) -> void:
		rejected.append({ "action": action, "binding": binding, "conflict": conflict_action })
	)

	router.capture_next_binding_for("confirm", Callable())
	t.assert_true(router.is_capturing(), "Router enters capture mode before LMB press")
	var lmb_ev: InputEventMouseButton = InputEventMouseButton.new()
	lmb_ev.button_index = MOUSE_BUTTON_LEFT
	lmb_ev.pressed = true
	router._input(lmb_ev)

	t.assert_false(router.is_capturing(), "LMB press should end capture mode")
	t.assert_eq(captured.size(), 0, "LMB must not emit binding_captured")
	t.assert_eq(rejected.size(), 1, "LMB capture should emit rejection notice")
	if rejected.size() >= 1:
		t.assert_eq(String(rejected[0].get("action", "")), "confirm", "LMB rejection targets active action")
		t.assert_eq(String(rejected[0].get("conflict", "x")), "", "LMB rejection is reserved-input notice (no conflict action)")
		var rejected_binding: Dictionary = rejected[0].get("binding", {}) as Dictionary
		t.assert_eq(String(rejected_binding.get("type", "")), "mouse_button", "LMB rejection identifies mouse_button type")
		t.assert_eq(int(rejected_binding.get("code", -1)), int(MOUSE_BUTTON_LEFT), "LMB rejection identifies left button")
	var confirm_bindings: Array[Dictionary] = router.get_config().get_bindings("confirm")
	t.assert_false(
		_has_binding(confirm_bindings, "mouse_button", int(MOUSE_BUTTON_LEFT)),
		"Left mouse button must never be assigned to an action"
	)
	t.assert_eq(int(confirm_bindings[0]["code"]), int(KEY_ENTER), "Confirm primary binding unchanged after LMB rejection")
	t.assert_false(
		FileAccess.file_exists(TEST_ROUTER_CONTROLS_PATH),
		"Rejected LMB capture must not persist controls file"
	)

	router.get_config().reset_defaults()
	router.get_config().apply_to_input_map()
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	router.free()


func _test_pause_menu_shows_full_bindings(t: TestContext) -> void:
	var router: InputRouter = InputRouter.new()
	router.config_path = TEST_ROUTER_CONTROLS_PATH
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	menu.configure(router, true)

	var confirm_text: String = menu._format_action_bindings(router.get_config(), "confirm")
	t.assert_true(confirm_text.contains("A"), "Confirm bindings display includes Joypad A (got: '%s')" % confirm_text)
	var cancel_text: String = menu._format_action_bindings(router.get_config(), "cancel")
	t.assert_true(cancel_text.contains("RMB"), "Cancel bindings display includes RMB (got: '%s')" % cancel_text)
	t.assert_true(cancel_text.contains("B"), "Cancel bindings display includes Joypad B (got: '%s')" % cancel_text)

	# LMB rejection also surfaces as a menu notice and resets listening state.
	menu._on_rebind_pressed("confirm")
	t.assert_true(menu._is_capturing(), "Menu enters listening state")
	var lmb_ev: InputEventMouseButton = InputEventMouseButton.new()
	lmb_ev.button_index = MOUSE_BUTTON_LEFT
	lmb_ev.pressed = true
	router._input(lmb_ev)
	t.assert_false(menu._is_capturing(), "Menu stops listening after LMB rejection")
	t.assert_eq(menu._capturing_action, "", "Menu clears target action after LMB rejection")
	t.assert_true(
		menu._status_label.text.to_lower().contains("reserved"),
		"Menu status explains reserved left mouse input (got: '%s')" % menu._status_label.text
	)
	t.assert_eq(
		int(router.get_config().get_bindings("confirm")[0]["code"]),
		int(KEY_ENTER),
		"Confirm binding stays unchanged after LMB rejection"
	)

	router.get_config().reset_defaults()
	router.get_config().apply_to_input_map()
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	menu.free()
	router.free()


func _test_gamepad_trigger_zoom_and_right_stick_pan(t: TestContext) -> void:
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	var router: InputRouter = InputRouter.new()
	router.config_path = TEST_ROUTER_CONTROLS_PATH
	router.get_config().apply_to_input_map()

	var triggered: Array[String] = []
	var pans: Array[Vector2] = []
	router.action_triggered.connect(func(action: String) -> void:
		triggered.append(action)
	)
	router.camera_pan_drag.connect(func(delta: Vector2) -> void:
		pans.append(delta)
	)

	# L2 analog trigger emits camera_zoom_out once per pull with hysteresis.
	var l2_press: InputEventJoypadMotion = InputEventJoypadMotion.new()
	l2_press.axis = JOY_AXIS_TRIGGER_LEFT
	l2_press.axis_value = 0.9
	router._unhandled_input(l2_press)
	t.assert_eq(triggered, ["camera_zoom_out"] as Array[String], "L2 trigger should emit camera_zoom_out")
	t.assert_eq(router.get_active_device(), InputRouter.DEVICE_GAMEPAD, "Trigger input should switch active device to gamepad")
	l2_press.axis_value = 0.6
	router._unhandled_input(l2_press)
	t.assert_eq(triggered.size(), 1, "Held L2 above threshold must not repeat zoom")
	l2_press.axis_value = 0.2
	router._unhandled_input(l2_press)
	l2_press.axis_value = 0.8
	router._unhandled_input(l2_press)
	t.assert_eq(triggered.size(), 2, "L2 should re-arm after release below threshold")
	t.assert_eq(triggered[1], "camera_zoom_out", "Second L2 pull emits camera_zoom_out again")

	# R2 analog trigger emits camera_zoom_in.
	var r2_press: InputEventJoypadMotion = InputEventJoypadMotion.new()
	r2_press.axis = JOY_AXIS_TRIGGER_RIGHT
	r2_press.axis_value = 0.8
	router._unhandled_input(r2_press)
	t.assert_eq(triggered.size(), 3, "R2 trigger should emit camera_zoom_in once")
	t.assert_eq(triggered[2], "camera_zoom_in", "R2 trigger action is camera_zoom_in")

	# Right stick pans smoothly through _process while held.
	var right_x: InputEventJoypadMotion = InputEventJoypadMotion.new()
	right_x.axis = JOY_AXIS_RIGHT_X
	right_x.axis_value = 0.9
	router._unhandled_input(right_x)
	router._process(1.0 / 60.0)
	t.assert_eq(pans.size(), 1, "Right stick held should emit camera_pan_drag during _process")
	if pans.size() >= 1:
		t.assert_gt(pans[0].length(), 0.0, "Right stick pan delta should be non-zero")
	# Rebind capture suppresses right stick panning.
	router.capture_next_binding_for("confirm", Callable())
	var pan_count_before: int = pans.size()
	right_x.axis_value = 1.0
	router._unhandled_input(right_x)
	router._process(1.0 / 60.0)
	t.assert_eq(pans.size(), pan_count_before, "Rebind capture must suppress camera pan")
	router.cancel_capture()

	router.get_config().reset_defaults()
	router.get_config().apply_to_input_map()
	_cleanup_file(TEST_ROUTER_CONTROLS_PATH)
	router.free()


func _all_action_bindings_disjoint(config: InputConfig) -> bool:
	var seen: Dictionary = {}
	for action_name: String in InputConfig.ALL_ACTIONS:
		for b: Dictionary in config.get_bindings(action_name):
			var sig: String = "%s:%d" % [String(b.get("type", "")), int(b.get("code", -1))]
			if seen.has(sig):
				return false
			seen[sig] = action_name
	return true


func _has_binding(list: Array[Dictionary], btype: String, code: int) -> bool:
	for b: Dictionary in list:
		if String(b.get("type", "")) == btype and int(b.get("code", -1)) == code:
			return true
	return false


func _cleanup_file(path: String) -> void:
	if FileAccess.file_exists(path):
		var abs_path: String = ProjectSettings.globalize_path(path)
		DirAccess.remove_absolute(abs_path)
