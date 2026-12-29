class_name UiScreen
extends Control
## Base class for stack-managed UI screens routed through UiStack.
## Subclasses emit high-level intent signals and never mutate BattleState directly.
## Also hosts lightweight, headless-safe motion utilities shared by UI screens.

const MOTION_FAST: float = 0.10
const MOTION_PANEL: float = 0.12
const MOTION_BAR: float = 0.18
const MOTION_STACK_FADE: float = 0.11
const MOTION_MARKER_SLIDE: float = 0.09
const MOTION_PULSE: float = 0.16

var blocks_board_input: bool = true
var blocks_underlying_focus: bool = true
## True for screens with a picture of their own from edge to edge. They do not fade in, because
## what lies behind them would show through.
var fills_screen: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	follow_skin(self, on_skin_changed)


## Called after the shared theme has taken on another UI skin. A screen that uses palette
## colours, style overrides or skin pictures rebuilds itself here from the data it holds.
func on_skin_changed() -> void:
	pass


## Keeps a control in step with the active skin: sets its texture filter now and at each
## change, calls rebuild, and puts keyboard focus back on the control at the same place.
## Calling it again for the same control does nothing. The control owns the follower, so the
## connection ends with the control; one outside the tree does not miss a change.
static func follow_skin(ctrl: Control, rebuild: Callable) -> void:
	if not ctrl.has_meta(&"skin_follower"):
		ctrl.set_meta(&"skin_follower", SkinFollower.new(ctrl, rebuild))


## One object per control: static functions bound to different controls count as the same
## callable, so a signal would only ever keep the first of them.
class SkinFollower extends RefCounted:
	var _ctrl_id: int = 0
	var _rebuild: Callable

	func _init(ctrl: Control, rebuild: Callable) -> void:
		_ctrl_id = ctrl.get_instance_id()
		_rebuild = rebuild
		ctrl.texture_filter = TacticalUiTheme.texture_filter()
		TacticalUiTheme.skin_events().changed.connect(_on_skin_changed)

	func _on_skin_changed() -> void:
		var ctrl: Control = instance_from_id(_ctrl_id) as Control
		if ctrl == null or ctrl.is_queued_for_deletion():
			return
		ctrl.texture_filter = TacticalUiTheme.texture_filter()
		var place: PackedInt32Array = UiScreen._focus_place(ctrl)
		_rebuild.call()
		if place.is_empty():
			return
		var found: Node = ctrl
		for index: int in place:
			if index >= found.get_child_count():
				return
			found = found.get_child(index)
		if found is Control and (found as Control).focus_mode != Control.FOCUS_NONE:
			(found as Control).grab_focus()


## Child indices from ctrl down to the control that has focus; empty if none in ctrl has it.
static func _focus_place(ctrl: Control) -> PackedInt32Array:
	var place: PackedInt32Array = PackedInt32Array()
	if not ctrl.is_inside_tree():
		return place
	var node: Node = ctrl.get_viewport().gui_get_focus_owner()
	if node == null or not ctrl.is_ancestor_of(node):
		return place
	while node != ctrl:
		place.insert(0, node.get_index())
		node = node.get_parent()
	return place


## Takes a control's children out at once and frees them at the end of the frame, for a
## rebuild that may have been started by one of them.
static func remove_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func on_pushed() -> void:
	pass


func on_popped() -> void:
	pass


func on_revealed() -> void:
	pass


func on_covered() -> void:
	pass


func handle_semantic_action(_action: String) -> bool:
	return false


## Focuses a control at the end of the frame, unless its screen has closed by then.
static func focus_deferred(ctrl: Control) -> void:
	if ctrl != null:
		_focus_if_open.call_deferred(ctrl.get_instance_id())


static func _focus_if_open(ctrl_id: int) -> void:
	var ctrl: Control = instance_from_id(ctrl_id) as Control
	if ctrl != null and ctrl.is_inside_tree() and ctrl.focus_mode != Control.FOCUS_NONE:
		ctrl.grab_focus()


static func can_animate(node: CanvasItem) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if not node.is_inside_tree():
		return false
	return Engine.get_main_loop() is SceneTree


static func kill_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


static func center_pivot(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.pivot_offset = ctrl.size * 0.5


static func _on_pivot_resized(ctrl: Control) -> void:
	if ctrl != null and is_instance_valid(ctrl):
		ctrl.pivot_offset = ctrl.size * 0.5


static func bind_center_pivot(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if ctrl.has_meta("ui_motion_pivot_bound"):
		center_pivot(ctrl)
		return
	ctrl.set_meta("ui_motion_pivot_bound", true)
	center_pivot(ctrl)
	ctrl.resized.connect(_on_pivot_resized.bind(ctrl))


static func animate_popup_open(
	panel: Control,
	scrim: CanvasItem,
	from_scale: Vector2 = Vector2(0.965, 0.965),
	duration: float = MOTION_PANEL
) -> Tween:
	if panel == null or not is_instance_valid(panel):
		return null
	bind_center_pivot(panel)
	if not can_animate(panel):
		finish_popup(panel, scrim)
		return null

	panel.scale = from_scale
	var panel_col: Color = panel.modulate
	panel_col.a = 0.0
	panel.modulate = panel_col
	if scrim != null and is_instance_valid(scrim):
		var scrim_col: Color = scrim.modulate
		scrim_col.a = 0.0
		scrim.modulate = scrim_col

	var tween: Tween = panel.create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, duration)
	tween.tween_property(panel, "modulate:a", 1.0, duration)
	if scrim != null and is_instance_valid(scrim):
		tween.tween_property(scrim, "modulate:a", 1.0, duration)
	tween.finished.connect(finish_popup.bind(panel, scrim))
	return tween


static func finish_popup(panel: Control, scrim: CanvasItem) -> void:
	if panel != null and is_instance_valid(panel):
		panel.scale = Vector2.ONE
		var panel_col: Color = panel.modulate
		panel_col.a = 1.0
		panel.modulate = panel_col
		center_pivot(panel)
	if scrim != null and is_instance_valid(scrim):
		var scrim_col: Color = scrim.modulate
		scrim_col.a = 1.0
		scrim.modulate = scrim_col


static func pulse_control(ctrl: Control, peak: float = 1.08, duration: float = MOTION_PULSE) -> Tween:
	if ctrl == null or not is_instance_valid(ctrl):
		return null
	if ctrl.has_meta("ui_motion_pulse"):
		var prev_var: Variant = ctrl.get_meta("ui_motion_pulse")
		if prev_var is Tween:
			kill_tween(prev_var as Tween)
	ctrl.scale = Vector2.ONE
	bind_center_pivot(ctrl)
	if not can_animate(ctrl):
		return null

	var tween: Tween = ctrl.create_tween()
	ctrl.set_meta("ui_motion_pulse", tween)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(ctrl, "scale", Vector2(peak, peak), duration * 0.38)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(ctrl, "scale", Vector2.ONE, duration * 0.62)
	tween.finished.connect(_on_pulse_finished.bind(ctrl, tween))
	return tween


static func _on_pulse_finished(ctrl: Control, tween: Tween) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.scale = Vector2.ONE
	if ctrl.has_meta("ui_motion_pulse") and ctrl.get_meta("ui_motion_pulse") == tween:
		ctrl.remove_meta("ui_motion_pulse")


static func flash_modulate(ctrl: CanvasItem, from_color: Color, duration: float = 0.14) -> Tween:
	if ctrl == null or not is_instance_valid(ctrl):
		return null
	if ctrl.has_meta("ui_motion_flash"):
		var prev_var: Variant = ctrl.get_meta("ui_motion_flash")
		if prev_var is Tween:
			kill_tween(prev_var as Tween)
	if not can_animate(ctrl):
		ctrl.modulate = Color.WHITE
		return null

	ctrl.modulate = from_color
	var tween: Tween = ctrl.create_tween()
	ctrl.set_meta("ui_motion_flash", tween)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(ctrl, "modulate", Color.WHITE, duration)
	tween.finished.connect(_on_flash_finished.bind(ctrl, tween))
	return tween


static func _on_flash_finished(ctrl: CanvasItem, tween: Tween) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.modulate = Color.WHITE
	if ctrl.has_meta("ui_motion_flash") and ctrl.get_meta("ui_motion_flash") == tween:
		ctrl.remove_meta("ui_motion_flash")


static func wire_press_feedback(btn: BaseButton, pressed_scale: float = 0.965, duration: float = 0.08) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	if btn.has_meta("ui_motion_press_wired"):
		return
	btn.set_meta("ui_motion_press_wired", true)
	bind_center_pivot(btn)
	btn.button_down.connect(_on_button_down_motion.bind(btn, pressed_scale, duration))
	btn.button_up.connect(_on_button_up_motion.bind(btn, duration))


static func _on_button_down_motion(btn: BaseButton, pressed_scale: float, duration: float) -> void:
	_tween_button_press_scale(btn, pressed_scale, duration * 0.6)


static func _on_button_up_motion(btn: BaseButton, duration: float) -> void:
	_tween_button_press_scale(btn, 1.0, duration)


static func _tween_button_press_scale(btn: BaseButton, target_scale: float, duration: float) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	if btn.has_meta("ui_motion_press"):
		var prev_var: Variant = btn.get_meta("ui_motion_press")
		if prev_var is Tween:
			kill_tween(prev_var as Tween)
	if not can_animate(btn):
		btn.scale = Vector2.ONE
		return
	var tween: Tween = btn.create_tween()
	btn.set_meta("ui_motion_press", tween)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "scale", Vector2(target_scale, target_scale), maxf(0.01, duration))
	tween.finished.connect(_on_button_press_finished.bind(btn, target_scale, tween))


static func _on_button_press_finished(btn: BaseButton, target_scale: float, tween: Tween) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	if absf(target_scale - 1.0) < 0.001:
		btn.scale = Vector2.ONE
	if btn.has_meta("ui_motion_press") and btn.get_meta("ui_motion_press") == tween:
		btn.remove_meta("ui_motion_press")


static func cancel_control_motion(ctrl: CanvasItem) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	for meta_key: String in ["ui_motion_pulse", "ui_motion_flash", "ui_motion_press"]:
		if ctrl.has_meta(meta_key):
			var tw_var: Variant = ctrl.get_meta(meta_key)
			if tw_var is Tween:
				kill_tween(tw_var as Tween)
			ctrl.remove_meta(meta_key)
	if ctrl is Control:
		(ctrl as Control).scale = Vector2.ONE
