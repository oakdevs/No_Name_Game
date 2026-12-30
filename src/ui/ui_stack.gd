class_name UiStack
extends Control
## Stack-based UI screen router matching docs/ARCHITECTURE.md §3.6.
## Manages UiScreen lifecycle hooks, underlying focus locks, and semantic action routing.

signal stack_changed(depth: int)

var _screens: Array[UiScreen] = []
## Maps screen instance_id -> Dictionary[Control, Control.FocusMode] for covered screens.
var _locked_focus_modes: Dictionary = {}
## Maps screen instance_id -> active entrance Tween (non-blocking fade-in).
var _screen_fade_tweens: Dictionary = {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	TacticalUiTheme.skin_events().settled.connect(_on_skin_settled)


func _ready() -> void:
	var router: InputRouter = _get_input_router()
	if router != null:
		router.device_changed.connect(_on_input_device_changed)


## Cancels with the mouse here because panels and buttons stop clicks before the screen sees them.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not is_blocking_board_input():
		return
	var top: UiScreen = top_screen()
	if top.has_method("is_capturing_input") and bool(top.call("is_capturing_input")):
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		dispatch_action("cancel")


func _get_input_router() -> InputRouter:
	return get_tree().get_first_node_in_group(InputRouter.GROUP) as InputRouter if is_inside_tree() else null


func _on_input_device_changed(_device: String) -> void:
	for screen: UiScreen in _screens:
		_update_screen_hints(screen)


## Screens that show button names implement update_control_hints(config, active_device).
func _update_screen_hints(screen: UiScreen) -> void:
	var router: InputRouter = _get_input_router()
	if router != null and screen.has_method("update_control_hints"):
		screen.call("update_control_hints", router.get_config(), router.get_active_device())


func push_screen(screen: UiScreen) -> void:
	if screen == null:
		return

	var existing_idx: int = _screens.find(screen)
	if existing_idx == _screens.size() - 1 and existing_idx >= 0:
		return
	if existing_idx >= 0:
		_screens.remove_at(existing_idx)

	var prev_top: UiScreen = top_screen()
	if prev_top != null:
		prev_top.on_covered()

	if screen.get_parent() == null:
		add_child(screen)
	elif screen.get_parent() != self:
		screen.reparent(self, false)
	else:
		move_child(screen, get_child_count() - 1)

	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.visible = true
	_screens.append(screen)
	_sync_focus_locks()
	_update_screen_hints(screen)
	screen.on_pushed()
	_play_screen_entrance(screen)
	stack_changed.emit(_screens.size())


func pop_screen(free_popped: bool = false) -> UiScreen:
	if _screens.is_empty():
		return null

	var popped: UiScreen = _screens.pop_back()
	_cleanup_screen_tween(popped)
	_unlock_screen_focus(popped)
	popped.on_popped()
	if popped.get_parent() == self:
		remove_child(popped)
	if free_popped and is_instance_valid(popped):
		popped.queue_free()

	_sync_focus_locks()
	var revealed: UiScreen = top_screen()
	if revealed != null:
		_update_screen_hints(revealed)
		revealed.on_revealed()

	stack_changed.emit(_screens.size())
	return null if free_popped else popped


func replace_screen(screen: UiScreen, free_old: bool = true) -> void:
	if screen == null:
		return

	if not _screens.is_empty():
		if _screens.back() == screen:
			return
		var old_top: UiScreen = _screens.pop_back()
		_cleanup_screen_tween(old_top)
		_unlock_screen_focus(old_top)
		old_top.on_popped()
		if old_top.get_parent() == self:
			remove_child(old_top)
		if free_old and is_instance_valid(old_top):
			old_top.queue_free()

	var existing_idx: int = _screens.find(screen)
	if existing_idx >= 0:
		_screens.remove_at(existing_idx)

	if screen.get_parent() == null:
		add_child(screen)
	elif screen.get_parent() != self:
		screen.reparent(self, false)
	else:
		move_child(screen, get_child_count() - 1)

	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.visible = true
	_screens.append(screen)
	_sync_focus_locks()
	_update_screen_hints(screen)
	screen.on_pushed()
	_play_screen_entrance(screen)
	stack_changed.emit(_screens.size())


func clear_screens(free_screens: bool = true) -> void:
	if _screens.is_empty():
		return

	while not _screens.is_empty():
		var screen: UiScreen = _screens.pop_back()
		_cleanup_screen_tween(screen)
		_unlock_screen_focus(screen)
		screen.on_popped()
		if screen.get_parent() == self:
			remove_child(screen)
		if free_screens and is_instance_valid(screen):
			screen.queue_free()

	_locked_focus_modes.clear()
	stack_changed.emit(0)


func top_screen() -> UiScreen:
	if _screens.is_empty():
		return null
	return _screens[_screens.size() - 1]


func depth() -> int:
	return _screens.size()


func is_blocking_board_input() -> bool:
	for i: int in range(_screens.size() - 1, -1, -1):
		if _screens[i].blocks_board_input:
			return true
	return false


func dispatch_action(action: String) -> bool:
	for i: int in range(_screens.size() - 1, -1, -1):
		var screen: UiScreen = _screens[i]
		if screen.handle_semantic_action(action):
			return true
		if screen.blocks_underlying_focus or screen.blocks_board_input:
			break
	return false


func _sync_focus_locks() -> void:
	var blocked_by_above: bool = false
	for i: int in range(_screens.size() - 1, -1, -1):
		var screen: UiScreen = _screens[i]
		if blocked_by_above:
			_lock_screen_focus(screen)
		else:
			_unlock_screen_focus(screen)
		if screen.blocks_underlying_focus:
			blocked_by_above = true


func _lock_screen_focus(screen: UiScreen) -> void:
	var key: int = screen.get_instance_id()
	if _locked_focus_modes.has(key):
		return
	var saved: Dictionary = {}
	_collect_and_disable_focus(screen, saved)
	_locked_focus_modes[key] = saved


func _unlock_screen_focus(screen: UiScreen) -> void:
	var key: int = screen.get_instance_id()
	if not _locked_focus_modes.has(key):
		return
	var saved: Dictionary = _locked_focus_modes[key] as Dictionary
	for ctrl_var: Variant in saved.keys():
		if is_instance_valid(ctrl_var) and ctrl_var is Control:
			var ctrl: Control = ctrl_var as Control
			ctrl.focus_mode = int(saved[ctrl_var]) as Control.FocusMode
	_locked_focus_modes.erase(key)


## Screens rebuild for a new skin. The controls of covered ones must be locked again, and all
## need their key names back.
func _on_skin_settled() -> void:
	for screen: UiScreen in _screens:
		var key: int = screen.get_instance_id()
		if _locked_focus_modes.has(key):
			_collect_and_disable_focus(screen, _locked_focus_modes[key] as Dictionary)
		_update_screen_hints(screen)


func _collect_and_disable_focus(node: Node, saved: Dictionary) -> void:
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.focus_mode != Control.FOCUS_NONE:
			saved[ctrl] = ctrl.focus_mode
			if ctrl.has_focus():
				ctrl.release_focus()
			ctrl.focus_mode = Control.FOCUS_NONE
	for child: Node in node.get_children():
		_collect_and_disable_focus(child, saved)


func _play_screen_entrance(screen: UiScreen) -> void:
	if screen == null or not is_instance_valid(screen):
		return
	_cleanup_screen_tween(screen)
	if screen.fills_screen or not is_inside_tree() or not screen.is_inside_tree():
		return
	var col: Color = screen.modulate
	col.a = 0.0
	screen.modulate = col
	var tween: Tween = screen.create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(screen, "modulate:a", 1.0, UiScreen.MOTION_STACK_FADE)
	var key: int = screen.get_instance_id()
	_screen_fade_tweens[key] = tween
	tween.finished.connect(_on_screen_fade_finished.bind(screen, key, tween))


func _on_screen_fade_finished(screen: UiScreen, key: int, tween: Tween) -> void:
	if _screen_fade_tweens.get(key, null) == tween:
		_screen_fade_tweens.erase(key)
	if screen != null and is_instance_valid(screen):
		var col: Color = screen.modulate
		col.a = 1.0
		screen.modulate = col


func _cleanup_screen_tween(screen: UiScreen) -> void:
	if screen == null or not is_instance_valid(screen):
		return
	var key: int = screen.get_instance_id()
	if _screen_fade_tweens.has(key):
		var tw_var: Variant = _screen_fade_tweens[key]
		if tw_var is Tween:
			UiScreen.kill_tween(tw_var as Tween)
		_screen_fade_tweens.erase(key)
	var col: Color = screen.modulate
	col.a = 1.0
	screen.modulate = col


func _exit_tree() -> void:
	for key_var: Variant in _screen_fade_tweens.keys():
		var tw_var: Variant = _screen_fade_tweens[key_var]
		if tw_var is Tween:
			UiScreen.kill_tween(tw_var as Tween)
	_screen_fade_tweens.clear()
	for screen: UiScreen in _screens:
		if screen != null and is_instance_valid(screen):
			var col: Color = screen.modulate
			col.a = 1.0
			screen.modulate = col
