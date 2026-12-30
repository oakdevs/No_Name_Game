extends SceneTree
## Plays the real main scene through Input.parse_input_event, so events pass the viewport, the
## focused control and the router as they do for a player. Started by test_input_regressions.gd in
## its own process, because the test runner finishes before the scene tree starts.
## Prints one "PROBE|case|ok or FAIL|detail" line per check.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const TIME_LIMIT_SEC: float = 180.0

var _main: Node = null
var _router: InputRouter = null
var _case: String = ""
var _steps: int = 0


func _initialize() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(_main)
	create_timer(TIME_LIMIT_SEC).timeout.connect(quit.bind(1))
	_run.call_deferred()


func _run() -> void:
	await _wait(0.3)
	_router = _main._input_router
	# Held directions repeat after a delay. A slow PC would reach it between two events, so that
	# clock stands still here and only _pass_time() moves it.
	_router.set_process(false)
	_router.direction_pressed.connect(func(_dir: Vector2i) -> void: _steps += 1)
	for case_name: String in [
		"menu_button_fires_once",
		"title_map_selector",
		"dropdown_by_keyboard_and_gamepad",
		"stick_moves_one_entry",
		"forecast_arrows_swap_weapon",
		"second_gamepad_and_keypad_enter_on_board",
		"stick_noise",
		"disconnected_pad_lets_go",
		"right_click_inside_panels",
		"rebind_cancel_back_to_default",
		"hints_follow_device",
		"confirm_dialog_all_devices",
		"direction_picks_target_on_screen",
	]:
		_case = case_name
		await call("_case_" + case_name)
		print("PROBE|%s|done|" % case_name)
	quit(0)


func _check(ok: bool, detail: String) -> void:
	print("PROBE|%s|%s|%s" % [_case, "ok" if ok else "FAIL", detail])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _pass_time(seconds: float) -> void:
	for i: int in range(roundi(seconds / 0.05)):
		_router._process(0.05)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _key(code: Key) -> void:
	for is_down: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = code + 32 if code >= KEY_A and code <= KEY_Z and is_down else 0
		ev.pressed = is_down
		await _send(ev)


func _pad_event(button: JoyButton, is_down: bool, device: int = 0) -> void:
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = is_down
	ev.device = device
	await _send(ev)


func _pad(button: JoyButton, device: int = 0) -> void:
	await _pad_event(button, true, device)
	await _pad_event(button, false, device)


func _axis(axis: JoyAxis, value: float) -> void:
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	await _send(ev)


func _flick(axis: JoyAxis) -> void:
	for value: float in [0.3, 0.47, 0.7, 1.0, 0.5, 0.2, 0.0]:
		await _axis(axis, value)


func _click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var screen_pos: Vector2 = root.get_final_transform() * pos
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = screen_pos
	move.global_position = screen_pos
	move.relative = Vector2(8.0, 0.0)
	await _send(move)
	for is_down: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.position = screen_pos
		ev.global_position = screen_pos
		ev.button_index = button
		ev.pressed = is_down
		await _send(ev)


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _center(ctrl: Control) -> Vector2:
	return ctrl.get_global_rect().get_center()


func _top() -> UiScreen:
	return (_main._ui_stack as UiStack).top_screen()


## Starts a fresh battle with the first player unit next to one enemy, and the cursor on it.
func _battle() -> UnitInstance:
	_main._start_battle("demo_skirmish")
	await _wait(0.2)
	var unit: UnitInstance = _main._state.get_faction_units("player", true)[0]
	var enemy: UnitInstance = _main._state.get_faction_units("enemy", true)[0]
	enemy.pos = unit.pos + Vector2i(0, -1)
	_main._board.sync_units(_main._state, true)
	_main._set_cursor_tile(unit.pos, true)
	return unit


func _open_action_menu() -> UnitInstance:
	var unit: UnitInstance = await _battle()
	_main._select_unit(unit.unit_id)
	_main._open_action_menu(unit.unit_id)
	await _wait(0.2)
	return unit


func _open_forecast() -> UnitInstance:
	var unit: UnitInstance = await _open_action_menu()
	_main._on_action_menu_selected("attack")
	await _wait(0.2)
	return unit


func _open_pause() -> PauseControlsMenu:
	_main._open_title_screen()
	_main._open_pause_menu(false)
	await _wait(0.2)
	return _main._active_pause_menu


func _case_menu_button_fires_once() -> void:
	var menu: PauseControlsMenu = await _open_pause()
	var presses: Array[int] = [0]
	menu.music_enabled_toggled.connect(func(_on: bool) -> void: presses[0] += 1)
	for code: Key in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER, KEY_Z]:
		menu._focus_control(menu._music_btn)
		presses[0] = 0
		await _key(code)
		_check(presses[0] == 1, "%s presses a button %d time(s)" % [OS.get_keycode_string(code), presses[0]])
	presses[0] = 0
	await _pad(JOY_BUTTON_A)
	_check(presses[0] == 1, "Gamepad A presses a button %d time(s)" % presses[0])
	await _click(_center(menu._music_btn))
	_check(presses[0] == 2, "A mouse click still presses once")


func _case_title_map_selector() -> void:
	_main._open_title_screen()
	await _wait(0.2)
	var selector: OptionButton = _main._active_title_screen._map_selector
	selector.select(1)
	selector.grab_focus()
	await _key(KEY_RIGHT)
	_check(selector.selected == 2 and _focus() == selector, "Right arrow picks the next map")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(selector.selected == 1 and _focus() == selector, "D-pad left picks the previous map")


func _case_dropdown_by_keyboard_and_gamepad() -> void:
	_main._open_title_screen()
	await _wait(0.2)
	var selector: OptionButton = _main._active_title_screen._map_selector
	var popup: PopupMenu = selector.get_popup()
	selector.select(0)
	await _click(_center(selector))
	_check(popup.visible, "A click opens the list")
	await _key(KEY_DOWN)
	var row: int = popup.get_focused_item()
	await _key(KEY_S)
	_check(row >= 0 and popup.get_focused_item() == row + 1, "S moves one row")
	await _key(KEY_ENTER)
	_check(not popup.visible and selector.selected == row + 1, "Enter picks the row")
	selector.select(0)
	await _click(_center(selector))
	await _pad(JOY_BUTTON_DPAD_DOWN)
	row = popup.get_focused_item()
	await _flick(JOY_AXIS_LEFT_Y)
	_check(row >= 0 and popup.get_focused_item() == row + 1, "The stick moves one row")
	await _pad(JOY_BUTTON_A)
	_check(not popup.visible and selector.selected == row + 1, "Gamepad A picks the row")
	for by_pad: bool in [false, true]:
		await _click(_center(selector))
		var was_open: bool = popup.visible
		if by_pad:
			await _pad(JOY_BUTTON_B)
		else:
			await _key(KEY_ESCAPE)
		_check(was_open and not popup.visible, "%s closes the list" % ("Gamepad B" if by_pad else "Esc"))
	_check(InputMap.action_get_events("ui_accept").is_empty(), "Closing the list ends its own key handling")
	_check(_top() == _main._active_title_screen, "Using the list does not leak into the title screen")


func _case_stick_moves_one_entry() -> void:
	await _open_action_menu()
	var menu: ActionMenu = _main._active_action_menu
	var enabled: Array[Button] = menu._get_enabled_buttons()
	await _flick(JOY_AXIS_LEFT_Y)
	_check(_focus() == enabled[1], "One stick flick moves one entry")


func _case_forecast_arrows_swap_weapon() -> void:
	var unit: UnitInstance = await _open_forecast()
	var panel: CombatForecastPanel = _main._active_forecast_panel
	for by_pad: bool in [false, true]:
		var before: String = unit.get_equipped_weapon().item_id
		if by_pad:
			await _pad(JOY_BUTTON_DPAD_RIGHT)
		else:
			await _key(KEY_RIGHT)
		var device: String = "D-pad" if by_pad else "Arrow"
		_check(unit.get_equipped_weapon().item_id != before, "%s right swaps the weapon" % device)
		_check(_focus() == panel._confirm_btn, "%s right keeps focus on Confirm Attack" % device)


func _case_second_gamepad_and_keypad_enter_on_board() -> void:
	var unit: UnitInstance = await _battle()
	await _pad(JOY_BUTTON_A, 1)
	_check(_main._selected_unit_id == unit.unit_id, "A on the second gamepad selects a unit")
	await _pad(JOY_BUTTON_B, 1)
	_check(_main._selected_unit_id == "", "B on the second gamepad cancels")
	await _key(KEY_KP_ENTER)
	_check(_main._selected_unit_id == unit.unit_id, "Keypad Enter selects a unit")


func _case_stick_noise() -> void:
	await _battle()
	_steps = 0
	for i: int in range(10):
		await _axis(JOY_AXIS_LEFT_X, 0.46 if i % 2 == 0 else 0.44)
	_check(_steps == 1, "Resting at the dead zone edge moves once, got %d" % _steps)
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	_steps = 0
	await _axis(JOY_AXIS_LEFT_X, 0.70)
	for i: int in range(6):
		await _axis(JOY_AXIS_LEFT_Y, 0.71 if i % 2 == 0 else 0.69)
	_check(_steps == 1, "A shaky diagonal moves once, got %d" % _steps)
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	_steps = 0
	await _axis(JOY_AXIS_LEFT_X, -0.8)
	_check(_steps == 1, "Reversing the stick moves at once, got %d" % _steps)
	_pass_time(0.5)
	_check(_steps > 1, "Holding the stick keeps moving, got %d" % _steps)
	await _axis(JOY_AXIS_LEFT_X, 0.0)


func _case_disconnected_pad_lets_go() -> void:
	await _battle()
	for with_stick: bool in [true, false]:
		if with_stick:
			await _axis(JOY_AXIS_LEFT_X, 1.0)
		else:
			await _pad_event(JOY_BUTTON_DPAD_RIGHT, true)
		Input.joy_connection_changed.emit(0, false)
		_steps = 0
		_pass_time(0.6)
		_check(_steps == 0, "%s held while unplugged stops, got %d more step(s)" % ["Stick" if with_stick else "D-pad", _steps])
		await _axis(JOY_AXIS_LEFT_X, 0.0)
		await _pad_event(JOY_BUTTON_DPAD_RIGHT, false)


func _case_right_click_inside_panels() -> void:
	await _open_action_menu()
	await _click(_center(_focus()), MOUSE_BUTTON_RIGHT)
	_check(_main._active_action_menu == null, "Action menu")
	await _open_forecast()
	await _click(_center(_main._active_forecast_panel._panel), MOUSE_BUTTON_RIGHT)
	_check(_main._active_forecast_panel == null, "Combat forecast")
	_check(_main._active_action_menu != null, "One right-click closes one screen")
	_main._on_action_menu_selected("inventory")
	await _wait(0.2)
	await _click(_center(_main._active_inventory_panel._panel), MOUSE_BUTTON_RIGHT)
	_check(_main._active_inventory_panel == null, "Inventory")
	var unit: UnitInstance = await _battle()
	_main._open_inspect_panel(unit.unit_id)
	await _wait(0.2)
	await _click(_center(_main._active_inspect_panel._panel), MOUSE_BUTTON_RIGHT)
	_check(_main._active_inspect_panel == null, "Unit details")
	var menu: PauseControlsMenu = await _open_pause()
	await _click(_center(menu._panel), MOUSE_BUTTON_RIGHT)
	_check(_main._active_pause_menu == null, "Settings")
	_check(_top() == _main._active_title_screen, "The title screen stays open")


func _case_rebind_cancel_back_to_default() -> void:
	var menu: PauseControlsMenu = await _open_pause()
	var config: InputConfig = _router.get_config()
	menu._on_rebind_pressed("cancel")
	await _key(KEY_C)
	menu._on_rebind_pressed("cancel")
	await _key(KEY_ESCAPE)
	_check(config.format_action_hint("cancel", "keyboard") == "Esc", "Esc can be bound to Cancel again")
	menu._on_rebind_pressed("cancel")
	await _click(_center(menu), MOUSE_BUTTON_XBUTTON1)
	menu._on_rebind_pressed("cancel")
	await _click(_center(menu), MOUSE_BUTTON_RIGHT)
	_check(config.format_action_hint("cancel", "mouse") == "RMB", "Right-click can be bound to Cancel again")
	for by_mouse: bool in [false, true]:
		menu._on_rebind_pressed("inspect")
		if by_mouse:
			await _click(_center(menu), MOUSE_BUTTON_RIGHT)
		else:
			await _key(KEY_ESCAPE)
		var device: String = "Right-click" if by_mouse else "Esc"
		_check(not _router.is_capturing() and not menu._is_capturing(), "%s backs out of rebinding another action" % device)
		_check(_main._active_pause_menu == menu, "%s while rebinding leaves the menu open" % device)
	_router.reset_bindings_to_defaults(true)


func _case_hints_follow_device() -> void:
	await _open_action_menu()
	var menu: ActionMenu = _main._active_action_menu
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(menu._footer_hint_label.text == "B Cancel", "Gamepad: %s" % menu._footer_hint_label.text)
	await _key(KEY_DOWN)
	_check(menu._footer_hint_label.text == "Esc Cancel", "Keyboard: %s" % menu._footer_hint_label.text)
	await _click(_center(menu._hint_label), MOUSE_BUTTON_MIDDLE)
	_check(menu._footer_hint_label.text == "Right click Cancel", "Mouse over a menu: %s" % menu._footer_hint_label.text)
	_router.get_config().set_primary_binding("cancel", {"type": "key", "code": KEY_C})
	await _key(KEY_DOWN)
	_check(menu._footer_hint_label.text == "C Cancel", "Rebound key: %s" % menu._footer_hint_label.text)
	_router.reset_bindings_to_defaults(true)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var cutscene: StoryCutsceneScreen = StoryCutsceneScreen.new()
	(_main._ui_stack as UiStack).push_screen(cutscene)
	_check(cutscene._hint_label.text == "A Next • B Skip", "Cutscene opened by gamepad: %s" % cutscene._hint_label.text)
	(_main._ui_stack as UiStack).pop_screen(true)


func _case_confirm_dialog_all_devices() -> void:
	if not _main.has_method("_open_confirm_dialog"):
		_check(false, "Main has no confirm dialog")
		return
	_main._open_title_screen()
	var answers: Array[String] = []
	for how: String in ["Enter", "Gamepad A", "Click", "Esc", "Gamepad B", "Right-click"]:
		var choices: Array[Dictionary] = [{"id": "first", "label": "First"}, {"id": "second", "label": "Second"}]
		_main._open_confirm_dialog("Title", "Body", choices, func(id: String) -> void: answers.append(id))
		await _wait(0.2)
		answers.clear()
		var dialog: Node = _main._active_confirm_dialog
		var expected: String = "second"
		match how:
			"Enter":
				await _key(KEY_DOWN)
				await _key(KEY_ENTER)
			"Gamepad A":
				await _flick(JOY_AXIS_LEFT_Y)
				await _pad(JOY_BUTTON_A)
			"Click":
				await _click(_center(dialog._buttons[1]))
			"Esc":
				expected = "cancel"
				await _key(KEY_ESCAPE)
			"Gamepad B":
				expected = "cancel"
				await _pad(JOY_BUTTON_B)
			"Right-click":
				expected = "cancel"
				await _click(_center(dialog._buttons[0]), MOUSE_BUTTON_RIGHT)
		_check(answers == [expected], "%s answers %s once, got %s" % [how, expected, answers])
		_check(_main._active_confirm_dialog == null, "%s closes the question" % how)


func _case_direction_picks_target_on_screen() -> void:
	var unit: UnitInstance = await _battle()
	var enemies: Array[UnitInstance] = _main._state.get_faction_units("enemy", true)
	var sides: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var ids: Array[String] = []
	for i: int in range(sides.size()):
		enemies[i].pos = unit.pos + sides[i]
		ids.append(enemies[i].unit_id)
	_main._board.sync_units(_main._state, true)
	_main._selected_unit_id = unit.unit_id
	_main._mode = _main.Mode.TARGET_SELECT
	_main._attackable_targets = ids
	var buttons: Dictionary = {
		Vector2.LEFT: [KEY_LEFT, JOY_BUTTON_DPAD_LEFT], Vector2.RIGHT: [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
		Vector2.UP: [KEY_UP, JOY_BUTTON_DPAD_UP], Vector2.DOWN: [KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	}
	for turn: int in range(4):
		await _wait(0.6)
		for way: Vector2 in buttons:
			for start: int in range(4):
				var expected: int = _target_on_screen(enemies, start, way)
				_main._target_index = start
				await _key(buttons[way][0])
				_check(_main._target_index == expected, "Rotation %d, target %d, arrow %s" % [turn, start, way])
				_main._target_index = start
				await _pad(buttons[way][1])
				_check(_main._target_index == expected, "Rotation %d, target %d, D-pad %s" % [turn, start, way])
		await _key(KEY_E)


## The one of the four targets seen in that direction from the start target, or the start if none is.
func _target_on_screen(units: Array[UnitInstance], start: int, way: Vector2) -> int:
	var view: Camera3D = root.get_camera_3d()
	var camera: TacticalCamera = _main._board.get_camera()
	var from: Vector2 = view.unproject_position(camera.tile_to_world(units[start].pos))
	for i: int in range(4):
		var offset: Vector2 = view.unproject_position(camera.tile_to_world(units[i].pos)) - from
		if i != start and offset.normalized().dot(way) > 0.9:
			return i
	return start
