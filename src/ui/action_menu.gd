class_name ActionMenu
extends UiScreen
## Floating tactical unit action command menu styled with TacticalUiTheme.
## Emits high-level intent signals only; never mutates BattleState or UnitInstance.

signal action_selected(action_id: String)
signal cancelled()

const MENU_MIN_WIDTH: float = 236.0
const VIEWPORT_MARGIN: float = 16.0
const ANCHOR_OFFSET: Vector2 = Vector2(28.0, -24.0)

var _ui_built: bool = false
var _options: Array[Dictionary] = []
var _screen_anchor: Vector2 = Vector2(-1.0, -1.0)

var _motion_root: Control = null
var _panel: PanelContainer = null
var _panel_target_pos: Vector2 = Vector2.ZERO
var _options_vbox: VBoxContainer = null
var _hint_label: Label = null
var _footer_hint_label: Label = null
var _can_undo_move: bool = false
var _cancel_hint: String = "Esc / RMB"
var _marker: TextureRect = null

var _buttons: Array[Button] = []
var _button_action_ids: Dictionary = {}
var _button_hints: Dictionary = {}
var _marker_row_holders: Dictionary = {}
var _active_button: Button = null
var _last_active_button: Button = null
var _marker_initialized: bool = false
var _marker_target_pos: Vector2 = Vector2.ZERO
var _marker_tween: Tween = null
var _enter_tween: Tween = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_rebuild_options()
	_schedule_reposition()
	_focus_first_enabled()
	_play_open_animation()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			cancelled.emit()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and _panel != null:
			var panel_rect: Rect2 = _panel.get_global_rect()
			if not panel_rect.has_point(mb.global_position):
				accept_event()
				cancelled.emit()


func configure(
	options: Array[Dictionary],
	screen_anchor: Vector2 = Vector2(-1.0, -1.0),
	can_undo_move: bool = false
) -> void:
	_options.clear()
	for entry: Dictionary in options:
		_options.append(entry.duplicate(true))
	_screen_anchor = screen_anchor
	_can_undo_move = can_undo_move
	_ensure_ui_built()
	_refresh_footer_hint()
	_rebuild_options()
	_schedule_reposition()
	_focus_first_enabled()


func set_undo_move_hint(can_undo: bool) -> void:
	_can_undo_move = can_undo
	_ensure_ui_built()
	_refresh_footer_hint()


func get_undo_move_hint_text() -> String:
	return "%s: %s" % [_cancel_hint, "Undo Move" if _can_undo_move else "Cancel"]


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_cancel_hint = config.format_action_hint("cancel", active_device)
	_ensure_ui_built()
	_refresh_footer_hint()


func on_pushed() -> void:
	_ensure_ui_built()
	_schedule_reposition()
	_focus_first_enabled()
	_play_open_animation()


func on_revealed() -> void:
	_schedule_reposition()
	_focus_first_enabled()


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"move_up":
			_shift_focus(-1)
			return true
		"move_down":
			_shift_focus(1)
			return true
		"confirm":
			_activate_current_button()
			return true
		"cancel":
			cancelled.emit()
			return true
		_:
			return false


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	theme = TacticalUiTheme.build_theme()

	_motion_root = Control.new()
	_motion_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_motion_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_motion_root)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(MENU_MIN_WIDTH, 0.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	_motion_root.add_child(_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	_panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var header_label: Label = Label.new()
	header_label.text = "ACTION"
	header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_label.add_theme_font_size_override("font_size", 13)
	header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	vbox.add_child(header_label)

	var top_sep: HSeparator = HSeparator.new()
	vbox.add_child(top_sep)

	_options_vbox = VBoxContainer.new()
	_options_vbox.add_theme_constant_override("separation", 6)
	vbox.add_child(_options_vbox)

	var bot_sep: HSeparator = HSeparator.new()
	vbox.add_child(bot_sep)

	_hint_label = Label.new()
	_hint_label.text = "Choose an action"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(MENU_MIN_WIDTH - 24.0, 0.0)
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	vbox.add_child(_hint_label)

	_footer_hint_label = Label.new()
	_footer_hint_label.text = get_undo_move_hint_text()
	_footer_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_hint_label.custom_minimum_size = Vector2(MENU_MIN_WIDTH - 24.0, 0.0)
	_footer_hint_label.add_theme_font_size_override("font_size", 11)
	_footer_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	vbox.add_child(_footer_hint_label)

	_marker = TextureRect.new()
	_marker.texture = TacticalUiTheme.load_ui_texture(TacticalUiTheme.TEX_CURSOR_POINTER)
	if _marker.texture == null:
		_marker.texture = _make_fallback_marker_texture()
	_marker.custom_minimum_size = Vector2(18.0, 18.0)
	_marker.size = Vector2(18.0, 18.0)
	_marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.modulate.a = 0.0
	_marker.visible = false
	_marker.z_index = 4
	_motion_root.add_child(_marker)


func _make_fallback_marker_texture() -> Texture2D:
	var img: Image = Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold: Color = TacticalUiTheme.COLOR_ACCENT_GOLD
	var center: int = 6
	for y: int in range(12):
		for x: int in range(12):
			if absi(x - center) + absi(y - center) <= 5:
				img.set_pixel(x, y, gold)
	return ImageTexture.create_from_image(img)


func _rebuild_options() -> void:
	if not _ui_built or _options_vbox == null:
		return

	for child: Node in _options_vbox.get_children():
		_options_vbox.remove_child(child)
		child.queue_free()

	_buttons.clear()
	_button_action_ids.clear()
	_button_hints.clear()
	_marker_row_holders.clear()
	_active_button = null
	_last_active_button = null
	_marker_initialized = false
	UiScreen.kill_tween(_marker_tween)
	_marker_tween = null
	if _marker != null:
		_marker.visible = false
		_marker.modulate.a = 0.0

	var enabled_buttons: Array[Button] = []

	for opt: Dictionary in _options:
		var action_id: String = String(opt.get("id", ""))
		var label_text: String = String(opt.get("label", action_id.capitalize()))
		var is_enabled: bool = bool(opt.get("enabled", true))
		var hint_text: String = String(opt.get("hint", ""))

		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		_options_vbox.add_child(row)

		var ptr_holder: Control = Control.new()
		ptr_holder.custom_minimum_size = Vector2(20.0, 20.0)
		ptr_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ptr_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ptr_holder)

		var btn: Button = Button.new()
		btn.text = label_text
		btn.disabled = not is_enabled
		btn.custom_minimum_size = Vector2(176.0, 36.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(_on_option_pressed.bind(action_id))
		btn.focus_entered.connect(_on_button_highlighted.bind(btn))
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))
		btn.button_down.connect(_on_option_button_down.bind(btn))
		UiScreen.wire_press_feedback(btn, 0.97, 0.08)
		row.add_child(btn)

		_buttons.append(btn)
		_button_action_ids[btn] = action_id
		_button_hints[btn] = hint_text
		_marker_row_holders[btn] = ptr_holder
		if is_enabled:
			enabled_buttons.append(btn)

	# Wire circular focus neighbors across enabled buttons
	var enabled_count: int = enabled_buttons.size()
	for i: int in range(enabled_count):
		var cur_btn: Button = enabled_buttons[i]
		var prev_btn: Button = enabled_buttons[(i - 1 + enabled_count) % enabled_count]
		var next_btn: Button = enabled_buttons[(i + 1) % enabled_count]
		cur_btn.focus_neighbor_top = cur_btn.get_path_to(prev_btn)
		cur_btn.focus_neighbor_bottom = cur_btn.get_path_to(next_btn)

	if enabled_buttons.is_empty():
		_update_hint_text("No actions available")
		_update_marker(true)
	else:
		_active_button = enabled_buttons[0]
		_update_hint_for_button(_active_button)
		_update_marker(true)


func _focus_first_enabled() -> void:
	for btn: Button in _buttons:
		if not btn.disabled:
			_active_button = btn
			_update_hint_for_button(btn)
			_update_marker(true)
			if btn.is_inside_tree() and btn.focus_mode != Control.FOCUS_NONE:
				UiScreen.focus_deferred(btn)
			return
	_active_button = null
	_update_marker(true)


func _get_enabled_buttons() -> Array[Button]:
	var enabled: Array[Button] = []
	for btn: Button in _buttons:
		if not btn.disabled:
			enabled.append(btn)
	return enabled


func _get_focused_or_active_button() -> Button:
	for btn: Button in _buttons:
		if not btn.disabled and btn.is_inside_tree() and btn.has_focus():
			return btn
	if _active_button != null and not _active_button.disabled:
		return _active_button
	return null


func _shift_focus(step: int) -> void:
	var enabled: Array[Button] = _get_enabled_buttons()
	if enabled.is_empty():
		return
	var current: Button = _get_focused_or_active_button()
	var idx: int = enabled.find(current)
	if idx < 0:
		idx = 0
	var next_idx: int = (idx + step + enabled.size()) % enabled.size()
	var target: Button = enabled[next_idx]
	_active_button = target
	_update_hint_for_button(target)
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()
	_update_marker(false, true)


func _activate_current_button() -> void:
	var target: Button = _get_focused_or_active_button()
	if target == null or target.disabled:
		return
	var action_id: String = String(_button_action_ids.get(target, ""))
	if action_id != "":
		action_selected.emit(action_id)


func _schedule_reposition() -> void:
	if is_inside_tree():
		call_deferred("_position_panel")
	else:
		_position_panel()


func _position_panel() -> void:
	if _panel == null:
		return
	var vp_size: Vector2 = size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = get_viewport_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)

	var panel_size: Vector2 = _panel.get_combined_minimum_size()
	panel_size.x = maxf(panel_size.x, MENU_MIN_WIDTH)
	_panel.size = panel_size

	var target_pos: Vector2
	if _screen_anchor.x < 0.0 or _screen_anchor.y < 0.0:
		target_pos = (vp_size - panel_size) * 0.5
	else:
		target_pos = _screen_anchor + ANCHOR_OFFSET
		if target_pos.x + panel_size.x > vp_size.x - VIEWPORT_MARGIN:
			target_pos.x = _screen_anchor.x - panel_size.x - ANCHOR_OFFSET.x

	var max_x: float = maxf(VIEWPORT_MARGIN, vp_size.x - panel_size.x - VIEWPORT_MARGIN)
	var max_y: float = maxf(VIEWPORT_MARGIN, vp_size.y - panel_size.y - VIEWPORT_MARGIN)
	target_pos.x = clampf(target_pos.x, VIEWPORT_MARGIN, max_x)
	target_pos.y = clampf(target_pos.y, VIEWPORT_MARGIN, max_y)
	_panel_target_pos = target_pos
	_panel.position = target_pos
	UiScreen.center_pivot(_panel)
	if _motion_root != null:
		_motion_root.pivot_offset = target_pos + panel_size * 0.5
	_update_marker(true)


func _update_marker(instant: bool, pulse: bool = false) -> void:
	if _marker == null:
		return
	var btn: Button = _active_button
	if btn == null or not is_instance_valid(btn) or btn.disabled:
		UiScreen.kill_tween(_marker_tween)
		_marker_tween = null
		_last_active_button = null
		_marker_initialized = false
		_marker.visible = false
		_marker.modulate.a = 0.0
		return

	var target: Vector2 = _get_marker_target(btn)
	var changed: bool = btn != _last_active_button
	if not instant and _marker_initialized and not changed and _marker_tween != null and _marker_tween.is_valid():
		return
	_last_active_button = btn
	_marker_target_pos = target
	_marker.visible = true
	_marker.modulate.a = 1.0
	_marker.pivot_offset = _marker.size * 0.5

	if instant or not UiScreen.can_animate(_marker):
		UiScreen.kill_tween(_marker_tween)
		_marker_tween = null
		_marker.position = target
		_marker.scale = Vector2.ONE
		_marker_initialized = true
		return

	UiScreen.kill_tween(_marker_tween)
	_marker_tween = null
	_marker.scale = Vector2.ONE
	if not _marker_initialized or not changed:
		_marker.position = target
		_marker_initialized = true
		return
	_marker_initialized = true
	_marker_tween = _marker.create_tween()
	_marker_tween.set_parallel(true)
	_marker_tween.set_trans(Tween.TRANS_QUAD)
	_marker_tween.set_ease(Tween.EASE_OUT)
	_marker_tween.tween_property(_marker, "position", target, UiScreen.MOTION_MARKER_SLIDE)
	if pulse:
		_marker.scale = Vector2(0.84, 0.84)
		_marker_tween.tween_property(_marker, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_marker_tween.finished.connect(_on_marker_motion_finished.bind(_marker_tween))


func _on_marker_motion_finished(tween: Tween) -> void:
	if tween != _marker_tween:
		return
	_marker_tween = null
	if _marker != null and is_instance_valid(_marker):
		_marker.position = _marker_target_pos
		_marker.scale = Vector2.ONE


func _get_marker_target(btn: Button) -> Vector2:
	var holder: Control = _marker_row_holders.get(btn, null) as Control
	var marker_size: Vector2 = _marker.size if _marker != null else Vector2(18.0, 18.0)
	if holder != null and is_inside_tree() and holder.is_inside_tree() and _motion_root != null and _motion_root.is_inside_tree():
		var holder_center_global: Vector2 = holder.get_global_transform() * (holder.size * 0.5)
		var local_center: Vector2 = _motion_root.get_global_transform().affine_inverse() * holder_center_global
		return local_center - marker_size * 0.5
	# Headless / not-in-tree fallback: keep marker inside the panel bounds.
	var index: float = float(maxi(0, _buttons.find(btn)))
	var row_step: float = 42.0
	var fallback_center: Vector2 = _panel.position + Vector2(16.0, 46.0 + index * row_step + 18.0)
	return fallback_center - marker_size * 0.5


func _play_open_animation() -> void:
	if not _ui_built or _panel == null or _motion_root == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	_position_panel()
	if not UiScreen.can_animate(_motion_root):
		_reset_motion_state()
		return

	var panel_size: Vector2 = _panel.size
	_motion_root.pivot_offset = _panel_target_pos + panel_size * 0.5
	var from_pos: Vector2 = Vector2(0.0, 10.0)
	if _screen_anchor.x >= 0.0 and _screen_anchor.y >= 0.0:
		var panel_center: Vector2 = _panel_target_pos + panel_size * 0.5
		var dir: Vector2 = panel_center - _screen_anchor
		if dir.length() > 0.5:
			from_pos = dir.normalized() * 10.0
	_motion_root.position = from_pos
	_motion_root.scale = Vector2(0.94, 0.94)
	_motion_root.modulate.a = 0.0

	var tween: Tween = _motion_root.create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_motion_root, "position", Vector2.ZERO, UiScreen.MOTION_PANEL)
	tween.tween_property(_motion_root, "scale", Vector2.ONE, UiScreen.MOTION_PANEL)
	tween.tween_property(_motion_root, "modulate:a", 1.0, UiScreen.MOTION_PANEL)
	tween.finished.connect(_on_open_motion_finished.bind(tween))
	_enter_tween = tween


func _on_open_motion_finished(tween: Tween) -> void:
	if tween != _enter_tween:
		return
	_enter_tween = null
	_reset_motion_state()


func _reset_motion_state() -> void:
	if _motion_root != null and is_instance_valid(_motion_root):
		_motion_root.position = Vector2.ZERO
		_motion_root.scale = Vector2.ONE
		_motion_root.modulate.a = 1.0
		_motion_root.pivot_offset = Vector2.ZERO
	if _panel != null and is_instance_valid(_panel):
		_panel.position = _panel_target_pos
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
	if _marker != null and is_instance_valid(_marker):
		_marker.scale = Vector2.ONE
		_marker.position = _marker_target_pos


func _exit_tree() -> void:
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	UiScreen.kill_tween(_marker_tween)
	_marker_tween = null
	_reset_motion_state()


func _update_hint_for_button(btn: Button) -> void:
	var hint: String = String(_button_hints.get(btn, ""))
	if hint == "":
		hint = "Unavailable" if btn.disabled else "Confirm to execute"
	_update_hint_text(hint, btn.disabled)


func _refresh_footer_hint() -> void:
	if _footer_hint_label == null:
		return
	_footer_hint_label.text = get_undo_move_hint_text()


func _update_hint_text(text: String, muted: bool = false) -> void:
	if _hint_label == null:
		return
	_hint_label.text = text
	var col: Color = TacticalUiTheme.COLOR_TEXT_MUTED if muted else TacticalUiTheme.COLOR_TEXT_IVORY
	_hint_label.add_theme_color_override("font_color", col)


func _on_resized() -> void:
	_position_panel()


func _on_option_pressed(action_id: String) -> void:
	action_selected.emit(action_id)


func _on_button_highlighted(btn: Button) -> void:
	_active_button = btn
	_update_hint_for_button(btn)
	_update_marker(false, true)


func _on_button_mouse_entered(btn: Button) -> void:
	_update_hint_for_button(btn)
	if not btn.disabled:
		_active_button = btn
		_update_marker(false, true)
		if btn.is_inside_tree() and btn.focus_mode != Control.FOCUS_NONE and not btn.has_focus():
			btn.grab_focus()


func _on_option_button_down(btn: Button) -> void:
	if btn != null and not btn.disabled:
		_active_button = btn
		_update_marker(false, false)
