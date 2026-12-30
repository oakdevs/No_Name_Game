class_name InputRouter
extends Node
## Unified Mouse + Keyboard + Gamepad input router.
## Owns an InputConfig, applies bindings to InputMap, tracks active input device,
## emits semantic gameplay/UI signals, and supports interactive binding capture.

signal device_changed(device: String)
signal action_triggered(action: String)
signal direction_pressed(dir: Vector2i)
signal pointer_moved(screen_pos: Vector2)
signal pointer_clicked(screen_pos: Vector2, button_index: int)
signal camera_pan_drag(delta: Vector2)
signal binding_captured(action: String, binding: Dictionary)
signal binding_capture_cancelled()
signal binding_capture_rejected(action: String, binding: Dictionary, conflict_action: String)

const DEVICE_MOUSE: String = "mouse"
const DEVICE_KEYBOARD: String = "keyboard"
const DEVICE_GAMEPAD: String = "gamepad"

const REPEAT_INITIAL_DELAY: float = 0.28
const REPEAT_INTERVAL: float = 0.11
const GROUP: StringName = &"input_router"
const STICK_DEADZONE: float = 0.45
## A held direction ends only below this, so a stick resting near the dead zone does not flicker.
const STICK_RELEASE: float = 0.35
## The other axis must be this much larger before a held diagonal changes direction.
const STICK_AXIS_BIAS: float = 1.25
const RIGHT_STICK_DEADZONE: float = 0.35
const CAMERA_PAN_SPEED: float = 620.0
const TRIGGER_PRESS_THRESHOLD: float = 0.55
const TRIGGER_RELEASE_THRESHOLD: float = 0.35
const RIGHT_DRAG_THRESHOLD_PX: float = 6.0
const MOUSE_MOVE_SWITCH_SQ: float = 4.0

const _DIRECTION_ACTIONS: Dictionary = {
	"move_up": Vector2i(0, -1),
	"move_down": Vector2i(0, 1),
	"move_left": Vector2i(-1, 0),
	"move_right": Vector2i(1, 0),
}

const _DISCRETE_ACTIONS: PackedStringArray = [
	"confirm",
	"cancel",
	"camera_rot_left",
	"camera_rot_right",
	"camera_zoom_in",
	"camera_zoom_out",
	"danger_zone",
	"inspect",
	"rollback",
	"pause",
	"end_turn",
]

@export var config_path: String = InputConfig.DEFAULT_PATH

var active_device: String = DEVICE_KEYBOARD

var _config: InputConfig = InputConfig.new()

var _capturing: bool = false
var _capture_action: String = ""
var _capture_callback: Callable = Callable()

var _held_dir: Vector2i = Vector2i.ZERO
var _repeat_timer: float = 0.0
var _stick_vec: Vector2 = Vector2.ZERO
var _stick_dir: Vector2i = Vector2i.ZERO
var _right_stick_vec: Vector2 = Vector2.ZERO
var _trigger_left_down: bool = false
var _trigger_right_down: bool = false

var _is_middle_button_down: bool = false
var _is_right_button_down: bool = false
var _right_press_pos: Vector2 = Vector2.ZERO
var _right_dragged: bool = false


func _enter_tree() -> void:
	add_to_group(GROUP)
	get_tree().node_added.connect(_on_tree_node_added)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_tree_node_added)
	Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _ready() -> void:
	if _config == null:
		_config = InputConfig.new()
	_config.load_from_file(config_path)
	_config.apply_to_input_map()


func get_config() -> InputConfig:
	return _config


func get_active_device() -> String:
	return active_device


func reload_bindings() -> Error:
	var err: Error = _config.load_from_file(config_path)
	_config.apply_to_input_map()
	return err


func save_bindings() -> Error:
	return _config.save_to_file(config_path)


func reset_bindings_to_defaults(save: bool = true) -> void:
	_config.reset_defaults()
	_config.apply_to_input_map()
	if save:
		_config.save_to_file(config_path)


func capture_next_binding_for(action: String, callback: Callable) -> void:
	_capture_action = action
	_capture_callback = callback
	_capturing = true
	_held_dir = Vector2i.ZERO
	_repeat_timer = 0.0
	_right_stick_vec = Vector2.ZERO


func cancel_capture() -> void:
	_capturing = false
	_capture_action = ""
	_capture_callback = Callable()


func is_capturing() -> bool:
	return _capturing


func _process(delta: float) -> void:
	if _capturing:
		_right_stick_vec = Vector2.ZERO
		return
	_process_right_stick_pan(delta)
	if _held_dir == Vector2i.ZERO:
		return
	if not _is_direction_still_held(_held_dir):
		_held_dir = _compute_current_held_dir()
		if _held_dir == Vector2i.ZERO:
			_repeat_timer = 0.0
			return
		_repeat_timer = REPEAT_INITIAL_DELAY
		return

	_repeat_timer -= delta
	if _repeat_timer <= 0.0:
		_repeat_timer = REPEAT_INTERVAL
		direction_pressed.emit(_held_dir)


func _input(event: InputEvent) -> void:
	if _capturing:
		_handle_capture_event(event)
		return
	# Menus swallow mouse events, so notice the device before they do.
	if event is InputEventMouseButton and event.is_pressed():
		_set_active_device(DEVICE_MOUSE)
	elif event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length_squared() >= MOUSE_MOVE_SWITCH_SQ:
			_set_active_device(DEVICE_MOUSE)


func _unhandled_input(event: InputEvent) -> void:
	if _capturing:
		return

	if event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
		return

	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
		return

	if event is InputEventJoypadMotion:
		_handle_joypad_motion(event as InputEventJoypadMotion)
		return

	if event is InputEventKey:
		var ev_key: InputEventKey = event as InputEventKey
		if ev_key.echo:
			return
		if ev_key.pressed:
			_set_active_device(DEVICE_KEYBOARD)
		_handle_button_event(ev_key)
		return

	if event is InputEventJoypadButton:
		var ev_joy: InputEventJoypadButton = event as InputEventJoypadButton
		if ev_joy.pressed:
			_set_active_device(DEVICE_GAMEPAD)
		_handle_button_event(ev_joy)
		return


func _is_capture_cancel_event(event: InputEvent) -> bool:
	# These two are the default Cancel inputs, so rebinding Cancel must be able to pick them.
	if _capture_action == "cancel":
		return false
	if event is InputEventKey:
		var ev_key: InputEventKey = event as InputEventKey
		var key_code: int = int(ev_key.keycode)
		if key_code == KEY_NONE:
			key_code = int(ev_key.physical_keycode)
		return key_code == int(KEY_ESCAPE)
	if event is InputEventMouseButton:
		var ev_mouse: InputEventMouseButton = event as InputEventMouseButton
		return ev_mouse.button_index == MOUSE_BUTTON_RIGHT
	return false


func _handle_capture_event(event: InputEvent) -> void:
	if not _capturing:
		return
	if event is InputEventMouseMotion or event is InputEventJoypadMotion:
		return
	if event.is_echo():
		return
	if not event.is_pressed():
		return

	# Esc / Right-Click cancels rebinding without assigning anything, except for Cancel itself.
	if _is_capture_cancel_event(event):
		cancel_capture()
		if is_inside_tree():
			var cancel_vp: Viewport = get_viewport()
			if cancel_vp != null:
				cancel_vp.set_input_as_handled()
		binding_capture_cancelled.emit()
		return

	# Left mouse button is reserved for pointer selection/UI clicks; reject it so
	# rebinding a gameplay action can never make left-click unusable.
	if event is InputEventMouseButton:
		var ev_mb: InputEventMouseButton = event as InputEventMouseButton
		if ev_mb.button_index == MOUSE_BUTTON_LEFT:
			var lmb_action: String = _capture_action
			var lmb_binding: Dictionary = InputConfig.normalize_binding(InputConfig.input_event_to_binding(event))
			cancel_capture()
			if is_inside_tree():
				var lmb_vp: Viewport = get_viewport()
				if lmb_vp != null:
					lmb_vp.set_input_as_handled()
			binding_capture_rejected.emit(lmb_action, lmb_binding, "")
			return

	var binding: Dictionary = InputConfig.input_event_to_binding(event)
	if binding.is_empty():
		return

	var action: String = _capture_action
	var cb: Callable = _capture_callback
	var normalized: Dictionary = InputConfig.normalize_binding(binding)
	if normalized.is_empty():
		return

	# Reject bindings already assigned to another action (keeps routing unambiguous).
	var conflict_action: String = _config.find_binding_owner(normalized, action)
	if conflict_action != "":
		cancel_capture()
		if is_inside_tree():
			var reject_vp: Viewport = get_viewport()
			if reject_vp != null:
				reject_vp.set_input_as_handled()
		binding_capture_rejected.emit(action, normalized, conflict_action)
		return

	_config.set_primary_binding(action, normalized)
	_config.apply_to_input_map()
	_config.save_to_file(config_path)

	cancel_capture()

	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()

	binding_captured.emit(action, normalized)

	if cb.is_valid():
		var arg_count: int = cb.get_argument_count()
		if arg_count == 0:
			cb.call()
		elif arg_count == 1:
			cb.call(normalized)
		else:
			cb.call(action, normalized)


func _handle_mouse_motion(motion: InputEventMouseMotion) -> void:
	if motion.relative.length_squared() >= MOUSE_MOVE_SWITCH_SQ:
		_set_active_device(DEVICE_MOUSE)

	var mmb_held: bool = (motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0
	if _is_middle_button_down and not mmb_held:
		_is_middle_button_down = false

	var rmb_held: bool = (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0
	if _is_right_button_down and not rmb_held:
		_is_right_button_down = false
		_right_dragged = false

	if _is_middle_button_down:
		camera_pan_drag.emit(motion.relative)
		return

	if _is_right_button_down:
		if not _right_dragged and motion.position.distance_to(_right_press_pos) >= RIGHT_DRAG_THRESHOLD_PX:
			_right_dragged = true
		if _right_dragged:
			camera_pan_drag.emit(motion.relative)
			return

	pointer_moved.emit(motion.position)


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.pressed:
		_set_active_device(DEVICE_MOUSE)

	match mb.button_index:
		MOUSE_BUTTON_MIDDLE:
			_is_middle_button_down = mb.pressed
			if mb.pressed:
				_try_emit_discrete_action(mb)
		MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_is_right_button_down = true
				_right_press_pos = mb.position
				_right_dragged = false
			else:
				var was_down: bool = _is_right_button_down
				var was_dragged: bool = _right_dragged
				_is_right_button_down = false
				_right_dragged = false
				if was_down and not was_dragged:
					pointer_clicked.emit(mb.position, int(MOUSE_BUTTON_RIGHT))
					_try_emit_matching_action_for_release(mb)
		MOUSE_BUTTON_LEFT:
			if mb.pressed:
				pointer_clicked.emit(mb.position, int(MOUSE_BUTTON_LEFT))
				_try_emit_discrete_action(mb)
		_:
			if mb.pressed:
				if not _handle_directional_event(mb):
					_try_emit_discrete_action(mb)
			else:
				_handle_directional_event(mb)


func _handle_joypad_motion(jm: InputEventJoypadMotion) -> void:
	if _capturing:
		return
	if jm.axis == JOY_AXIS_TRIGGER_LEFT:
		_handle_zoom_trigger(jm.axis_value, true)
		return
	if jm.axis == JOY_AXIS_TRIGGER_RIGHT:
		_handle_zoom_trigger(jm.axis_value, false)
		return
	if jm.axis == JOY_AXIS_RIGHT_X:
		_right_stick_vec.x = jm.axis_value
		return
	if jm.axis == JOY_AXIS_RIGHT_Y:
		_right_stick_vec.y = jm.axis_value
		return

	if jm.axis == JOY_AXIS_LEFT_X:
		_stick_vec.x = jm.axis_value
	elif jm.axis == JOY_AXIS_LEFT_Y:
		_stick_vec.y = jm.axis_value
	else:
		return

	var prev_dir: Vector2i = _stick_dir
	var next_dir: Vector2i = _resolve_stick_dir()
	_stick_dir = next_dir
	if next_dir != prev_dir:
		if next_dir != Vector2i.ZERO:
			_set_active_device(DEVICE_GAMEPAD)
			_held_dir = next_dir
			_repeat_timer = REPEAT_INITIAL_DELAY
			direction_pressed.emit(next_dir)
		else:
			_held_dir = _compute_current_held_dir()
			_repeat_timer = REPEAT_INITIAL_DELAY if _held_dir != Vector2i.ZERO else 0.0


func _resolve_stick_dir() -> Vector2i:
	var abs_x: float = absf(_stick_vec.x)
	var abs_y: float = absf(_stick_vec.y)
	var horizontal: bool = abs_x >= abs_y
	if _stick_dir.x != 0:
		horizontal = abs_x * STICK_AXIS_BIAS >= abs_y
	elif _stick_dir.y != 0:
		horizontal = abs_x > abs_y * STICK_AXIS_BIAS
	var dir: Vector2i = (
		Vector2i(1 if _stick_vec.x > 0.0 else -1, 0) if horizontal
		else Vector2i(0, 1 if _stick_vec.y > 0.0 else -1)
	)
	var threshold: float = STICK_RELEASE if dir == _stick_dir else STICK_DEADZONE
	return dir if (abs_x if horizontal else abs_y) >= threshold else Vector2i.ZERO


## A pad that disconnects sends no release events, so let go of everything it held.
func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected:
		return
	_stick_vec = Vector2.ZERO
	_stick_dir = Vector2i.ZERO
	_right_stick_vec = Vector2.ZERO
	_trigger_left_down = false
	_trigger_right_down = false
	_held_dir = Vector2i.ZERO
	_repeat_timer = 0.0
	for action_variant: Variant in _DIRECTION_ACTIONS.keys():
		Input.action_release(String(action_variant))


func _on_tree_node_added(node: Node) -> void:
	var dropdown: PopupMenu = node as PopupMenu
	if dropdown == null or dropdown.about_to_popup.is_connected(_on_dropdown_opened):
		return
	# Letters are menu keys here, so they must not also jump to a matching row.
	dropdown.allow_search = false
	dropdown.about_to_popup.connect(_on_dropdown_opened)
	dropdown.popup_hide.connect(_on_dropdown_closed)
	dropdown.tree_exiting.connect(_on_dropdown_closed)


func _on_dropdown_opened() -> void:
	_held_dir = Vector2i.ZERO
	_config.set_dropdown_navigation(true)


func _on_dropdown_closed() -> void:
	_config.set_dropdown_navigation(false)


func _handle_zoom_trigger(axis_value: float, is_left: bool) -> void:
	var was_down: bool = _trigger_left_down if is_left else _trigger_right_down
	var is_down: bool = was_down
	if not was_down and axis_value > TRIGGER_PRESS_THRESHOLD:
		is_down = true
	elif was_down and axis_value < TRIGGER_RELEASE_THRESHOLD:
		is_down = false
	if is_left:
		_trigger_left_down = is_down
	else:
		_trigger_right_down = is_down
	if is_down and not was_down:
		_set_active_device(DEVICE_GAMEPAD)
		action_triggered.emit("camera_zoom_out" if is_left else "camera_zoom_in")


func _process_right_stick_pan(delta: float) -> void:
	if _right_stick_vec == Vector2.ZERO:
		return
	var pan_vec: Vector2 = Vector2(
		_stick_axis_deadzone(_right_stick_vec.x, RIGHT_STICK_DEADZONE),
		_stick_axis_deadzone(_right_stick_vec.y, RIGHT_STICK_DEADZONE)
	)
	if pan_vec == Vector2.ZERO:
		return
	_set_active_device(DEVICE_GAMEPAD)
	camera_pan_drag.emit(pan_vec * CAMERA_PAN_SPEED * delta)


func _stick_axis_deadzone(value: float, deadzone: float) -> float:
	var magnitude: float = absf(value)
	if magnitude <= deadzone:
		return 0.0
	var scaled: float = (magnitude - deadzone) / (1.0 - deadzone)
	return clampf(scaled, 0.0, 1.0) * (1.0 if value > 0.0 else -1.0)


func _handle_button_event(event: InputEvent) -> void:
	if _handle_directional_event(event):
		return
	if event.is_pressed():
		_try_emit_discrete_action(event)


func _handle_directional_event(event: InputEvent) -> bool:
	for action_variant: Variant in _DIRECTION_ACTIONS.keys():
		var action: String = String(action_variant)
		if InputMap.has_action(action) and InputMap.event_is_action(event, action):
			var dir: Vector2i = _DIRECTION_ACTIONS[action] as Vector2i
			if event.is_pressed():
				_held_dir = dir
				_repeat_timer = REPEAT_INITIAL_DELAY
				direction_pressed.emit(dir)
			else:
				_held_dir = _compute_current_held_dir()
				_repeat_timer = REPEAT_INITIAL_DELAY if _held_dir != Vector2i.ZERO else 0.0
			return true
	return false


func _try_emit_discrete_action(event: InputEvent) -> bool:
	for action: String in _DISCRETE_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action, false):
			action_triggered.emit(action)
			return true
	return false


func _try_emit_matching_action_for_release(event: InputEvent) -> bool:
	for action: String in _DISCRETE_ACTIONS:
		if InputMap.has_action(action) and InputMap.event_is_action(event, action):
			action_triggered.emit(action)
			return true
	return false


func _compute_current_held_dir() -> Vector2i:
	if _stick_dir != Vector2i.ZERO:
		return _stick_dir
	for action_variant: Variant in _DIRECTION_ACTIONS.keys():
		var action: String = String(action_variant)
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return _DIRECTION_ACTIONS[action] as Vector2i
	return Vector2i.ZERO


func _is_direction_still_held(dir: Vector2i) -> bool:
	if dir == Vector2i.ZERO:
		return false
	if _stick_dir == dir:
		return true
	for action_variant: Variant in _DIRECTION_ACTIONS.keys():
		var action: String = String(action_variant)
		if (_DIRECTION_ACTIONS[action] as Vector2i) == dir:
			if InputMap.has_action(action) and Input.is_action_pressed(action):
				return true
	return false


func _set_active_device(device: String) -> void:
	if active_device == device:
		return
	active_device = device
	device_changed.emit(device)
