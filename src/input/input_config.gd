class_name InputConfig
extends RefCounted
## Pure RefCounted semantic action binding configuration for Mouse, Keyboard, and Gamepad.
## Serializable to/from JSON (default: user://controls.json) and applicable to Godot's InputMap.

const SafeFile := preload("res://src/data/safe_file.gd")
const DEFAULT_PATH: String = "user://controls.json"
const SCHEMA_VERSION: int = 2

## Bound gamepad buttons work on every pad, not only the first one connected.
const ALL_DEVICES: int = -1

## Godot's built-in menu actions and the game action that does the same job.
const _MENU_ACTIONS: Dictionary = {
	"ui_accept": "confirm",
	"ui_cancel": "cancel",
	"ui_up": "move_up",
	"ui_down": "move_down",
	"ui_left": "move_left",
	"ui_right": "move_right",
}

const TYPE_KEY: String = "key"
const TYPE_JOY_BUTTON: String = "joy_button"
const TYPE_MOUSE_BUTTON: String = "mouse_button"

const ALL_ACTIONS: PackedStringArray = [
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

const ACTION_LABELS: Dictionary = {
	"confirm": "Confirm",
	"cancel": "Cancel / Back",
	"move_up": "Move Up",
	"move_down": "Move Down",
	"move_left": "Move Left",
	"move_right": "Move Right",
	"camera_rot_left": "Rotate Camera Left",
	"camera_rot_right": "Rotate Camera Right",
	"camera_zoom_in": "Zoom In",
	"camera_zoom_out": "Zoom Out",
	"danger_zone": "Toggle Danger Zone",
	"inspect": "Inspect Unit / Tile",
	"rollback": "Undo / Rollback",
	"end_turn": "End Turn",
	"pause": "Pause / Controls",
}

var _bindings: Dictionary = {}


func _init() -> void:
	reset_defaults()


func reset_defaults() -> void:
	_bindings.clear()
	_bindings["confirm"] = _make_binding_array([
		_key(KEY_ENTER),
		_key(KEY_SPACE),
		_key(KEY_Z),
		_key(KEY_KP_ENTER),
		_joy(JOY_BUTTON_A),
	])
	_bindings["cancel"] = _make_binding_array([
		_key(KEY_ESCAPE),
		_key(KEY_BACKSPACE),
		_key(KEY_X),
		_mouse(MOUSE_BUTTON_RIGHT),
		_joy(JOY_BUTTON_B),
	])
	_bindings["move_up"] = _make_binding_array([
		_key(KEY_W),
		_key(KEY_UP),
		_joy(JOY_BUTTON_DPAD_UP),
	])
	_bindings["move_down"] = _make_binding_array([
		_key(KEY_S),
		_key(KEY_DOWN),
		_joy(JOY_BUTTON_DPAD_DOWN),
	])
	_bindings["move_left"] = _make_binding_array([
		_key(KEY_A),
		_key(KEY_LEFT),
		_joy(JOY_BUTTON_DPAD_LEFT),
	])
	_bindings["move_right"] = _make_binding_array([
		_key(KEY_D),
		_key(KEY_RIGHT),
		_joy(JOY_BUTTON_DPAD_RIGHT),
	])
	_bindings["camera_rot_left"] = _make_binding_array([
		_key(KEY_Q),
		_joy(JOY_BUTTON_LEFT_SHOULDER),
	])
	_bindings["camera_rot_right"] = _make_binding_array([
		_key(KEY_E),
		_joy(JOY_BUTTON_RIGHT_SHOULDER),
	])
	_bindings["camera_zoom_in"] = _make_binding_array([
		_key(KEY_EQUAL),
		_key(KEY_PAGEUP),
		_mouse(MOUSE_BUTTON_WHEEL_UP),
	])
	_bindings["camera_zoom_out"] = _make_binding_array([
		_key(KEY_MINUS),
		_key(KEY_PAGEDOWN),
		_mouse(MOUSE_BUTTON_WHEEL_DOWN),
	])
	_bindings["danger_zone"] = _make_binding_array([
		_key(KEY_TAB),
		_joy(JOY_BUTTON_Y),
	])
	_bindings["inspect"] = _make_binding_array([
		_key(KEY_I),
		_joy(JOY_BUTTON_X),
	])
	_bindings["rollback"] = _make_binding_array([
		_key(KEY_U),
		_key(KEY_R),
		_joy(JOY_BUTTON_BACK),
	])
	_bindings["end_turn"] = _make_binding_array([
		_key(KEY_T),
		_joy(JOY_BUTTON_RIGHT_STICK),
	])
	_bindings["pause"] = _make_binding_array([
		_key(KEY_F1),
		_key(KEY_P),
		_joy(JOY_BUTTON_START),
	])


func get_bindings(action: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _bindings.has(action):
		return result
	var stored: Array = _bindings[action] as Array
	for item: Variant in stored:
		if item is Dictionary:
			result.append((item as Dictionary).duplicate(true))
	return result


func set_primary_binding(action: String, binding: Dictionary) -> void:
	var normalized: Dictionary = normalize_binding(binding)
	if normalized.is_empty() or action == "":
		return
	# Preserve deterministic, conflict-free primary bindings: reject any key/button
	# already owned by another action (e.g., binding confirm to Escape would break cancel).
	if not find_binding_owner(normalized, action).is_empty():
		return
	var current: Array[Dictionary] = get_bindings(action)
	var target_type: String = String(normalized["type"])
	# Replace only the previous binding of the SAME device/input type so other device
	# bindings (e.g. keyboard Q alongside gamepad LB) survive remapping. The new binding
	# stays at index 0 as the deterministic primary while preserving ordering.
	var replaced_same_type: bool = false
	var updated: Array[Dictionary] = [normalized]
	for existing: Dictionary in current:
		if _bindings_equal(existing, normalized):
			if not replaced_same_type and String(existing.get("type", "")) == target_type:
				replaced_same_type = true
			continue
		if not replaced_same_type and String(existing.get("type", "")) == target_type:
			replaced_same_type = true
			continue
		var duplicate_found: bool = false
		for kept: Dictionary in updated:
			if _bindings_equal(kept, existing):
				duplicate_found = true
				break
		if not duplicate_found:
			updated.append(existing)
	_bindings[action] = updated


func add_binding(action: String, binding: Dictionary) -> void:
	var normalized: Dictionary = normalize_binding(binding)
	if normalized.is_empty() or action == "":
		return
	if not find_binding_owner(normalized, action).is_empty():
		return
	var current: Array[Dictionary] = get_bindings(action)
	for existing: Dictionary in current:
		if _bindings_equal(existing, normalized):
			return
	current.append(normalized)
	_bindings[action] = current


func find_binding_owner(binding: Dictionary, exclude_action: String = "") -> String:
	# Returns the action currently owning this normalized key/button, or "".
	# Iteration order is deterministic: canonical ALL_ACTIONS order, then sorted extras.
	var normalized: Dictionary = normalize_binding(binding)
	if normalized.is_empty():
		return ""
	var ordered_actions: Array[String] = []
	for action_name: String in ALL_ACTIONS:
		ordered_actions.append(action_name)
	var extras: Array[String] = []
	for action_key: Variant in _bindings.keys():
		var key_name: String = String(action_key)
		if not ALL_ACTIONS.has(key_name):
			extras.append(key_name)
	extras.sort()
	ordered_actions.append_array(extras)
	for action_name: String in ordered_actions:
		if action_name == exclude_action or not _bindings.has(action_name):
			continue
		var raw_list: Variant = _bindings[action_name]
		if raw_list is Array:
			for item: Variant in (raw_list as Array):
				if item is Dictionary and _bindings_equal(item as Dictionary, normalized):
					return action_name
	return ""


func is_binding_available_for(action: String, binding: Dictionary) -> bool:
	var normalized: Dictionary = normalize_binding(binding)
	if normalized.is_empty() or action == "":
		return false
	return find_binding_owner(normalized, action).is_empty()


func has_conflicting_primary_bindings() -> bool:
	# Diagnostic helper for tests/settings validation.
	var seen: Dictionary = {}
	for action_name: String in ALL_ACTIONS:
		var list: Array[Dictionary] = get_bindings(action_name)
		if list.is_empty():
			continue
		var primary: Dictionary = list[0]
		var sig: String = "%s:%d" % [String(primary["type"]), int(primary["code"])]
		if seen.has(sig):
			return true
		seen[sig] = action_name
	return false


func format_binding(binding: Dictionary) -> String:
	var normalized: Dictionary = normalize_binding(binding)
	if normalized.is_empty():
		return "Unbound"

	var btype: String = String(normalized["type"])
	var code: int = int(normalized["code"])

	match btype:
		TYPE_KEY:
			return _format_key(code)
		TYPE_JOY_BUTTON:
			return _format_joy_button(code)
		TYPE_MOUSE_BUTTON:
			return _format_mouse_button(code)
		_:
			return "Unbound"


func format_action_hint(action: String, preferred_device: String = "") -> String:
	var list: Array[Dictionary] = get_bindings(action)
	if list.is_empty():
		return "Unbound"

	if preferred_device == "gamepad":
		for b: Dictionary in list:
			if String(b["type"]) == TYPE_JOY_BUTTON:
				return format_binding(b)
	elif preferred_device == "mouse":
		for b: Dictionary in list:
			if String(b["type"]) == TYPE_MOUSE_BUTTON:
				return format_binding(b)
		for b: Dictionary in list:
			if String(b["type"]) == TYPE_KEY:
				return format_binding(b)
	elif preferred_device == "keyboard":
		for b: Dictionary in list:
			if String(b["type"]) == TYPE_KEY:
				return format_binding(b)

	return format_binding(list[0])


## Up to max_count distinct names bound on this device, e.g. "Enter/Space".
func format_action_hints(action: String, device: String, max_count: int) -> String:
	var wanted_type: String = TYPE_KEY
	if device == "gamepad":
		wanted_type = TYPE_JOY_BUTTON
	elif device == "mouse":
		wanted_type = TYPE_MOUSE_BUTTON
	var names: PackedStringArray = PackedStringArray()
	for binding: Dictionary in get_bindings(action):
		var label: String = format_binding(binding)
		if String(binding["type"]) == wanted_type and not names.has(label) and names.size() < max_count:
			names.append(label)
	return "/".join(names) if not names.is_empty() else format_action_hint(action, device)


func get_action_label(action: String) -> String:
	if ACTION_LABELS.has(action):
		return String(ACTION_LABELS[action])
	return action.capitalize()


func apply_to_input_map() -> void:
	for action_variant: Variant in _bindings.keys():
		var action: String = String(action_variant)
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		else:
			InputMap.action_erase_events(action)

		var list: Array[Dictionary] = get_bindings(action)
		for binding: Dictionary in list:
			var ev: InputEvent = binding_to_input_event(binding)
			if ev != null:
				InputMap.action_add_event(action, ev)
	set_dropdown_navigation(false)


## Every screen does its own navigation from the game actions. Godot's built-in menu actions
## would press and move a second time, so they only have bindings while a dropdown list is open:
## that is a separate window which the game actions do not reach.
func set_dropdown_navigation(enabled: bool) -> void:
	for ui_action_variant: Variant in _MENU_ACTIONS.keys():
		var ui_action: String = String(ui_action_variant)
		if not InputMap.has_action(ui_action) or (ui_action == "ui_cancel" and not enabled):
			continue
		InputMap.action_erase_events(ui_action)
		if not enabled:
			continue
		for binding: Dictionary in get_bindings(String(_MENU_ACTIONS[ui_action])):
			InputMap.action_add_event(ui_action, binding_to_input_event(binding))
	if enabled:
		_add_stick_event("ui_up", JOY_AXIS_LEFT_Y, -1.0)
		_add_stick_event("ui_down", JOY_AXIS_LEFT_Y, 1.0)


static func _add_stick_event(ui_action: String, axis: JoyAxis, value: float) -> void:
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = ALL_DEVICES
	InputMap.action_add_event(ui_action, ev)


func save_to_file(path: String = DEFAULT_PATH) -> Error:
	var base_dir: String = path.get_base_dir()
	if base_dir != "" and base_dir != "user://" and base_dir != "user:":
		var abs_dir: String = ProjectSettings.globalize_path(base_dir)
		var dir_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			return dir_err

	return SafeFile.write_text(path, JSON.stringify(serialize(), "\t"))


func load_from_file(path: String = DEFAULT_PATH) -> Error:
	SafeFile.recover(path)
	if not FileAccess.file_exists(path):
		reset_defaults()
		return ERR_FILE_NOT_FOUND

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		reset_defaults()
		return FileAccess.get_open_error()

	var text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		reset_defaults()
		return ERR_PARSE_ERROR

	deserialize(parsed as Dictionary)
	return OK


func serialize() -> Dictionary:
	var out_bindings: Dictionary = {}
	for action: String in ALL_ACTIONS:
		out_bindings[action] = _serialize_action_list(get_bindings(action))
	for extra_variant: Variant in _bindings.keys():
		var extra_action: String = String(extra_variant)
		if not out_bindings.has(extra_action):
			out_bindings[extra_action] = _serialize_action_list(get_bindings(extra_action))

	return {
		"version": SCHEMA_VERSION,
		"bindings": out_bindings,
	}


func deserialize(data: Dictionary) -> void:
	reset_defaults()
	var source: Dictionary = data
	if data.has("bindings") and data["bindings"] is Dictionary:
		source = data["bindings"] as Dictionary

	for action_variant: Variant in source.keys():
		var action: String = String(action_variant)
		var raw_list: Variant = source[action_variant]
		if not (raw_list is Array):
			continue
		var normalized_list: Array[Dictionary] = []
		for item: Variant in (raw_list as Array):
			if item is Dictionary:
				var normalized: Dictionary = normalize_binding(item as Dictionary)
				if not normalized.is_empty():
					var duplicate_found: bool = false
					for existing: Dictionary in normalized_list:
						if _bindings_equal(existing, normalized):
							duplicate_found = true
							break
					if not duplicate_found:
						normalized_list.append(normalized)
		if not normalized_list.is_empty():
			_bindings[action] = normalized_list

	# Files saved before version 2 predate keypad Enter as a confirm key.
	if int(data.get("version", 1)) < 2:
		add_binding("confirm", _key(KEY_KP_ENTER))


static func normalize_binding(binding: Dictionary) -> Dictionary:
	if not binding.has("type") or not binding.has("code"):
		return {}
	var btype: String = String(binding["type"])
	if btype != TYPE_KEY and btype != TYPE_JOY_BUTTON and btype != TYPE_MOUSE_BUTTON:
		return {}
	var raw_code: Variant = binding["code"]
	if not (raw_code is int or raw_code is float):
		return {}
	var code: int = int(raw_code)
	if code <= 0 and btype != TYPE_JOY_BUTTON:
		return {}
	if code < 0:
		return {}
	return {
		"type": btype,
		"code": code,
	}


static func binding_to_input_event(binding: Dictionary) -> InputEvent:
	var normalized: Dictionary = normalize_binding(binding)
	if normalized.is_empty():
		return null

	var btype: String = String(normalized["type"])
	var code: int = int(normalized["code"])

	match btype:
		TYPE_KEY:
			var ev_key: InputEventKey = InputEventKey.new()
			ev_key.keycode = code as Key
			return ev_key
		TYPE_JOY_BUTTON:
			var ev_joy: InputEventJoypadButton = InputEventJoypadButton.new()
			ev_joy.button_index = code as JoyButton
			ev_joy.device = ALL_DEVICES
			return ev_joy
		TYPE_MOUSE_BUTTON:
			var ev_mouse: InputEventMouseButton = InputEventMouseButton.new()
			ev_mouse.button_index = code as MouseButton
			return ev_mouse
		_:
			return null


static func input_event_to_binding(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var ev_key: InputEventKey = event as InputEventKey
		var key_code: int = int(ev_key.keycode)
		if key_code == KEY_NONE:
			key_code = int(ev_key.physical_keycode)
		if key_code == KEY_NONE:
			return {}
		return {
			"type": TYPE_KEY,
			"code": key_code,
		}
	if event is InputEventJoypadButton:
		var ev_joy: InputEventJoypadButton = event as InputEventJoypadButton
		return {
			"type": TYPE_JOY_BUTTON,
			"code": int(ev_joy.button_index),
		}
	if event is InputEventMouseButton:
		var ev_mouse: InputEventMouseButton = event as InputEventMouseButton
		return {
			"type": TYPE_MOUSE_BUTTON,
			"code": int(ev_mouse.button_index),
		}
	return {}


static func _key(code: Key) -> Dictionary:
	return {
		"type": TYPE_KEY,
		"code": int(code),
	}


static func _joy(code: JoyButton) -> Dictionary:
	return {
		"type": TYPE_JOY_BUTTON,
		"code": int(code),
	}


static func _mouse(code: MouseButton) -> Dictionary:
	return {
		"type": TYPE_MOUSE_BUTTON,
		"code": int(code),
	}


static func _make_binding_array(items: Array) -> Array[Dictionary]:
	var typed: Array[Dictionary] = []
	for item: Variant in items:
		if item is Dictionary:
			typed.append(item as Dictionary)
	return typed


static func _bindings_equal(a: Dictionary, b: Dictionary) -> bool:
	return String(a.get("type", "")) == String(b.get("type", "")) and int(a.get("code", -1)) == int(b.get("code", -2))


static func _serialize_action_list(list: Array[Dictionary]) -> Array:
	var out: Array = []
	for b: Dictionary in list:
		out.append({
			"type": String(b["type"]),
			"code": int(b["code"]),
		})
	return out


static func _format_key(code: int) -> String:
	match code:
		KEY_ENTER, KEY_KP_ENTER:
			return "Enter"
		KEY_SPACE:
			return "Space"
		KEY_ESCAPE:
			return "Esc"
		KEY_BACKSPACE:
			return "Backspace"
		KEY_TAB:
			return "Tab"
		KEY_UP:
			return "Up"
		KEY_DOWN:
			return "Down"
		KEY_LEFT:
			return "Left"
		KEY_RIGHT:
			return "Right"
		KEY_PAGEUP:
			return "PgUp"
		KEY_PAGEDOWN:
			return "PgDn"
		KEY_EQUAL:
			return "="
		KEY_MINUS:
			return "-"
		KEY_SHIFT:
			return "Shift"
		KEY_CTRL:
			return "Ctrl"
		KEY_ALT:
			return "Alt"
		_:
			var label: String = OS.get_keycode_string(code as Key)
			if label != "":
				return label
			return "Key %d" % code


static func _format_joy_button(code: int) -> String:
	match code:
		JOY_BUTTON_A:
			return "A"
		JOY_BUTTON_B:
			return "B"
		JOY_BUTTON_X:
			return "X"
		JOY_BUTTON_Y:
			return "Y"
		JOY_BUTTON_BACK:
			return "Back"
		JOY_BUTTON_GUIDE:
			return "Guide"
		JOY_BUTTON_START:
			return "Start"
		JOY_BUTTON_LEFT_STICK:
			return "L3"
		JOY_BUTTON_RIGHT_STICK:
			return "R3"
		JOY_BUTTON_LEFT_SHOULDER:
			return "LB"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "RB"
		JOY_BUTTON_DPAD_UP:
			return "D-Up"
		JOY_BUTTON_DPAD_DOWN:
			return "D-Down"
		JOY_BUTTON_DPAD_LEFT:
			return "D-Left"
		JOY_BUTTON_DPAD_RIGHT:
			return "D-Right"
		_:
			return "Pad %d" % code


static func _format_mouse_button(code: int) -> String:
	match code:
		MOUSE_BUTTON_LEFT:
			return "LMB"
		MOUSE_BUTTON_RIGHT:
			return "RMB"
		MOUSE_BUTTON_MIDDLE:
			return "MMB"
		MOUSE_BUTTON_WHEEL_UP:
			return "Wheel Up"
		MOUSE_BUTTON_WHEEL_DOWN:
			return "Wheel Down"
		MOUSE_BUTTON_WHEEL_LEFT:
			return "Wheel Left"
		MOUSE_BUTTON_WHEEL_RIGHT:
			return "Wheel Right"
		MOUSE_BUTTON_XBUTTON1:
			return "Mouse 4"
		MOUSE_BUTTON_XBUTTON2:
			return "Mouse 5"
		_:
			return "Mouse %d" % code
