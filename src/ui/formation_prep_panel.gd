class_name FormationPrepPanel
extends UiScreen
## Turn-1 Formation Prep & Squad Overview modal.
## Strictly read-only observer of BattleState / DataRegistry; emits intent signals only.

signal swap_requested(unit_a_id: String, unit_b_id: String)
signal inspect_requested(unit_id: String)
signal closed()

const PANEL_MIN_SIZE: Vector2 = Vector2(940.0, 580.0)
const PORTRAIT_DIR: String = "res://assets/portraits"
const SPRITE_DIR: String = "res://assets/sprites"
const COLOR_ROW_BG: Color = Color(0.08, 0.11, 0.17, 0.88)
const COLOR_ROW_BORDER: Color = Color(0.79, 0.64, 0.29, 0.28)
const COLOR_SELECTED_BG: Color = Color(0.24, 0.19, 0.08, 0.96)
const COLOR_SELECTED_HOVER_BG: Color = Color(0.31, 0.24, 0.10, 0.98)
const COLOR_STATUS_MOVED_TEXT: Color = Color("#b4ab97")
const COLOR_STATUS_MOVED_BORDER: Color = Color(0.5, 0.48, 0.44, 0.65)

var _ui_built: bool = false
var _hint_label: Label = null
var _state: BattleState = null
var _registry: DataRegistry = null
var _listed_unit_ids: Array[String] = []
var _selected_unit_id: String = ""
var _focused_unit_id: String = ""
var _focused_control: Control = null

var _enter_tween: Tween = null

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _prompt_label: Label = null
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _empty_label: Label = null
var _inspect_btn: Button = null
var _close_btn: Button = null

var _row_buttons_by_id: Dictionary = {}
var _button_to_unit_id: Dictionary = {}
var _focus_ring: Array[Control] = []


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	if _listed_unit_ids.is_empty() and _state != null:
		_rebuild_list()
	_focus_default()
	_play_open_animation()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		UiScreen.kill_tween(_enter_tween)
		_enter_tween = null


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_ensure_ui_built()
	if active_device == InputRouter.DEVICE_MOUSE:
		_hint_label.text = "LMB Select / Confirm  •  RMB Clear / Close"
		return
	var cfg: InputConfig = config if config != null else InputConfig.new()
	var dev: String = active_device if active_device != "" else InputRouter.DEVICE_KEYBOARD
	_hint_label.text = "[%s/%s] Navigate  •  [%s] Select / Confirm  •  [%s] Clear / Close" % [
		cfg.format_action_hint("move_up", dev),
		cfg.format_action_hint("move_down", dev),
		cfg.format_action_hint("confirm", dev),
		cfg.format_action_hint("cancel", dev),
	]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			_handle_cancel_request()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and _panel != null:
			var panel_rect: Rect2 = _panel.get_global_rect()
			if not panel_rect.has_point(mb.global_position):
				accept_event()
				_handle_cancel_request()


func on_pushed() -> void:
	_ensure_ui_built()
	UiScreen.bind_center_pivot(_panel)
	_focus_default()
	_play_open_animation()


func on_popped() -> void:
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null


func on_revealed() -> void:
	_focus_default()


func configure(state: BattleState, registry: DataRegistry) -> void:
	_state = state
	_registry = registry
	_selected_unit_id = ""
	_focused_unit_id = ""
	_focused_control = null
	_listed_unit_ids.clear()

	if _state != null:
		for unit: UnitInstance in _state.get_faction_units("player", true):
			if unit == null or not unit.alive:
				continue
			if unit.unit_id == "" or _listed_unit_ids.has(unit.unit_id):
				continue
			_listed_unit_ids.append(unit.unit_id)

	_ensure_ui_built()
	_rebuild_list()
	if not _listed_unit_ids.is_empty():
		_focused_unit_id = _listed_unit_ids[0]
	_focus_default()
	_refresh_selection_ui()


func get_selected_unit_id() -> String:
	return _selected_unit_id


func get_listed_unit_ids() -> Array[String]:
	var copy: Array[String] = []
	copy.assign(_listed_unit_ids)
	return copy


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
			_activate_focused()
			return true
		"cancel":
			_handle_cancel_request()
			return true
		"inspect":
			_emit_inspect_request()
			return true
		_:
			return false


func _handle_cancel_request() -> void:
	if _selected_unit_id != "":
		_selected_unit_id = ""
		_refresh_selection_ui()
		return
	closed.emit()


func _emit_inspect_request() -> void:
	var target_id: String = _get_inspect_target_id()
	if target_id == "":
		return
	inspect_requested.emit(target_id)


func _get_inspect_target_id() -> String:
	if _selected_unit_id != "" and _listed_unit_ids.has(_selected_unit_id):
		return _selected_unit_id
	if _focused_unit_id != "" and _listed_unit_ids.has(_focused_unit_id):
		return _focused_unit_id
	return ""


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	theme = TacticalUiTheme.build_theme()

	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.03, 0.05, 0.09, 0.76)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = PANEL_MIN_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	center.add_child(_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(root_vbox)

	var accent_strip: ColorRect = ColorRect.new()
	accent_strip.custom_minimum_size = Vector2(0.0, 4.0)
	accent_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accent_strip.color = TacticalUiTheme.COLOR_ACCENT_GOLD
	root_vbox.add_child(accent_strip)

	# Header
	_title_label = Label.new()
	_title_label.text = "FORMATION & SQUAD PREP — TURN 1"
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	root_vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "Select two unmoved units to swap starting tiles, or inspect loadouts."
	_subtitle_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	root_vbox.add_child(_subtitle_label)

	root_vbox.add_child(HSeparator.new())

	# Selection prompt strip
	var prompt_panel: PanelContainer = PanelContainer.new()
	prompt_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_panel.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.07, 0.10, 0.16, 0.92), Color(0.79, 0.64, 0.29, 0.35), 1, 3, 10.0, 5.0)
	)
	root_vbox.add_child(prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.text = "Select a unit to swap starting tiles, or inspect loadouts."
	_prompt_label.add_theme_font_size_override("font_size", 13)
	_prompt_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	prompt_panel.add_child(_prompt_label)

	# Column header strip
	root_vbox.add_child(_build_column_headers())

	# Scrollable list
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	root_vbox.add_child(_scroll)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 6)
	_scroll.add_child(content_vbox)

	_empty_label = Label.new()
	_empty_label.text = "No living player units available for formation prep."
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_size_override("font_size", 14)
	_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_empty_label.custom_minimum_size = Vector2(0.0, 80.0)
	_empty_label.visible = false
	content_vbox.add_child(_empty_label)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 6)
	content_vbox.add_child(_list_vbox)

	root_vbox.add_child(HSeparator.new())

	# Footer
	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(footer_hbox)

	_hint_label = Label.new()
	update_control_hints(null, "")
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	footer_hbox.add_child(_hint_label)

	_inspect_btn = Button.new()
	_inspect_btn.text = "Inspect Selected"
	_inspect_btn.custom_minimum_size = Vector2(160.0, 36.0)
	_inspect_btn.focus_mode = Control.FOCUS_ALL
	_inspect_btn.add_theme_font_size_override("font_size", 14)
	_inspect_btn.pressed.connect(_on_inspect_pressed)
	_inspect_btn.focus_entered.connect(_on_control_focused.bind(_inspect_btn))
	footer_hbox.add_child(_inspect_btn)

	_close_btn = Button.new()
	_close_btn.text = "Begin Battle / Close"
	_close_btn.custom_minimum_size = Vector2(190.0, 36.0)
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.add_theme_font_size_override("font_size", 14)
	_close_btn.pressed.connect(_on_close_pressed)
	_close_btn.focus_entered.connect(_on_control_focused.bind(_close_btn))
	footer_hbox.add_child(_close_btn)

	UiScreen.wire_press_feedback(_inspect_btn)
	UiScreen.wire_press_feedback(_close_btn)
	_rebuild_focus_ring()


func _build_column_headers() -> Control:
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 10)
	margin.add_child(hbox)

	var portrait_spacer: Control = Control.new()
	portrait_spacer.custom_minimum_size = Vector2(48.0, 0.0)
	hbox.add_child(portrait_spacer)

	hbox.add_child(_make_header_label("UNIT", 120.0, false))
	hbox.add_child(_make_header_label("CLASS", 110.0, false))
	hbox.add_child(_make_header_label("LV", 42.0, false))
	hbox.add_child(_make_header_label("HP", 72.0, false))
	hbox.add_child(_make_header_label("WEAPON", 120.0, true))
	hbox.add_child(_make_header_label("TILE", 64.0, false))
	hbox.add_child(_make_header_label("STATUS", 102.0, false))
	return margin


func _make_header_label(text: String, min_width: float, expand: bool) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.custom_minimum_size = Vector2(min_width, 0.0)
	if expand:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(TacticalUiTheme.COLOR_ACCENT_GOLD.r, TacticalUiTheme.COLOR_ACCENT_GOLD.g, TacticalUiTheme.COLOR_ACCENT_GOLD.b, 0.85))
	return lbl


func _rebuild_list() -> void:
	if not _ui_built or _list_vbox == null:
		return
	_clear_list_rows()
	_row_buttons_by_id.clear()
	_button_to_unit_id.clear()

	var any_row: bool = false
	if _state != null:
		for unit_id: String in _listed_unit_ids:
			var unit: UnitInstance = _state.get_unit(unit_id)
			if unit == null or not unit.alive:
				continue
			var row_btn: Button = _make_unit_row(unit)
			_list_vbox.add_child(row_btn)
			_row_buttons_by_id[unit.unit_id] = row_btn
			_button_to_unit_id[row_btn] = unit.unit_id
			any_row = true

	if _empty_label != null:
		_empty_label.visible = not any_row
	_rebuild_focus_ring()


func _clear_list_rows() -> void:
	if _list_vbox == null:
		return
	for child: Node in _list_vbox.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		_list_vbox.remove_child(child)
		# A clicked row is still emitting its signal, so freeing it now can crash the game.
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


func _make_unit_row(unit: UnitInstance) -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(0.0, 64.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.tooltip_text = "%s — %s" % [_get_unit_display_name(unit), _get_unit_class_name(unit)]
	btn.pressed.connect(_on_unit_row_activated.bind(unit.unit_id))
	btn.focus_entered.connect(_on_row_focus_entered.bind(unit.unit_id, btn))
	UiScreen.wire_press_feedback(btn)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	btn.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	# Portrait thumbnail with initials fallback
	var portrait_frame: PanelContainer = PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(48.0, 48.0)
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.06, 0.08, 0.13, 0.96), Color(0.79, 0.64, 0.29, 0.5), 1, 3, 2.0)
	)
	hbox.add_child(portrait_frame)

	var portrait_stack: Control = Control.new()
	portrait_stack.custom_minimum_size = Vector2(44.0, 44.0)
	portrait_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(portrait_stack)

	var portrait_tex: Texture2D = _resolve_unit_portrait_texture(unit)
	var portrait_rect: TextureRect = TextureRect.new()
	portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.texture_filter = (
		CanvasItem.TEXTURE_FILTER_LINEAR if unit.portrait_id.strip_edges() != "" else CanvasItem.TEXTURE_FILTER_NEAREST
	)
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_rect.texture = portrait_tex
	portrait_rect.visible = portrait_tex != null
	portrait_stack.add_child(portrait_rect)

	if portrait_tex == null:
		var initials_label: Label = Label.new()
		initials_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		initials_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initials_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fallback_name: String = _get_unit_display_name(unit)
		initials_label.text = fallback_name.substr(0, 2).to_upper() if fallback_name != "" else "?"
		initials_label.add_theme_font_size_override("font_size", 16)
		initials_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
		portrait_stack.add_child(initials_label)

	# Unit name
	var name_text: String = _get_unit_display_name(unit)
	hbox.add_child(_make_row_label(name_text, 120.0, TacticalUiTheme.COLOR_TEXT_BRIGHT, 15, false, false, name_text))
	# Class
	hbox.add_child(_make_row_label(_get_unit_class_name(unit), 110.0, TacticalUiTheme.COLOR_TEXT_IVORY, 13, false, false))
	# Level
	hbox.add_child(_make_row_label("Lv %d" % maxi(1, unit.level), 42.0, TacticalUiTheme.COLOR_ACCENT_GOLD, 13, false, false))
	# HP
	var max_hp: int = unit.get_max_hp(_registry) if _registry != null else maxi(1, unit.hp)
	var cur_hp: int = clampi(unit.hp, 0, max_hp)
	hbox.add_child(_make_row_label("%d/%d" % [cur_hp, max_hp], 72.0, TacticalUiTheme.COLOR_TEXT_IVORY, 13, false, false))
	# Primary weapon
	var weapon_name: String = _get_primary_weapon_name(unit)
	hbox.add_child(_make_row_label(weapon_name, 120.0, TacticalUiTheme.COLOR_TEXT_IVORY, 13, true, true, weapon_name))
	# Current tile
	hbox.add_child(_make_row_label("(%d, %d)" % [unit.pos.x, unit.pos.y], 64.0, TacticalUiTheme.COLOR_TEXT_MUTED, 13, false, false))
	# Status badge
	hbox.add_child(_make_status_badge(unit))

	return btn


func _make_row_label(
	text: String,
	min_width: float,
	color: Color,
	font_size: int,
	expand: bool,
	clip: bool,
	tooltip: String = ""
) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.custom_minimum_size = Vector2(min_width, 0.0)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if expand:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if clip:
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if tooltip != "":
		lbl.tooltip_text = tooltip
	return lbl


func _make_status_badge(unit: UnitInstance) -> PanelContainer:
	var moved_or_acted: bool = unit.has_moved or unit.has_acted
	var badge: PanelContainer = PanelContainer.new()
	badge.custom_minimum_size = Vector2(102.0, 24.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if moved_or_acted:
		badge.add_theme_stylebox_override(
			"panel",
			_make_inset_box(Color(0.11, 0.13, 0.18, 0.92), COLOR_STATUS_MOVED_BORDER, 1, 3, 6.0, 2.0)
		)
	else:
		badge.add_theme_stylebox_override(
			"panel",
			_make_inset_box(Color(0.08, 0.22, 0.14, 0.92), TacticalUiTheme.COLOR_ALLY_GREEN, 1, 3, 6.0, 2.0)
		)

	var lbl: Label = Label.new()
	lbl.text = "MOVED/ACTED" if moved_or_acted else "READY"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override(
		"font_color",
		COLOR_STATUS_MOVED_TEXT if moved_or_acted else TacticalUiTheme.COLOR_ALLY_GREEN
	)
	badge.add_child(lbl)
	return badge


func _get_unit_display_name(unit: UnitInstance) -> String:
	if unit == null:
		return ""
	if not unit.display_name.is_empty():
		return unit.display_name
	if unit.unit_id != "":
		return unit.unit_id
	return "Unknown"


func _get_unit_class_name(unit: UnitInstance) -> String:
	if unit == null:
		return "—"
	var class_def: ClassDef = _registry.get_class_def(unit.active_class_id) if _registry != null else null
	if class_def != null and not class_def.name.is_empty():
		return class_def.name
	if unit.active_class_id != "":
		return unit.active_class_id.capitalize()
	return "Unclassed"


func _get_primary_weapon_name(unit: UnitInstance) -> String:
	if unit == null:
		return "—"
	var weapon_inst: ItemInstance = unit.get_equipped_weapon()
	if weapon_inst == null:
		return "—"
	var item_def: ItemDef = _registry.get_item_def(weapon_inst.item_id) if _registry != null else null
	if item_def != null and not item_def.name.is_empty():
		return item_def.name
	if weapon_inst.item_id != "":
		return weapon_inst.item_id
	return "—"


func _resolve_unit_portrait_texture(unit: UnitInstance) -> Texture2D:
	if unit == null:
		return null
	var candidates: Array[String] = []
	var portrait_id: String = unit.portrait_id.strip_edges()
	var sprite_id: String = unit.sprite_id.strip_edges()
	if portrait_id != "":
		candidates.append("%s/%s.png" % [PORTRAIT_DIR, portrait_id])
		if not portrait_id.begins_with("portrait_"):
			candidates.append("%s/portrait_%s.png" % [PORTRAIT_DIR, portrait_id])
	if sprite_id != "":
		candidates.append("%s/%s.png" % [SPRITE_DIR, sprite_id])
		if not sprite_id.begins_with("unit_"):
			candidates.append("%s/unit_%s.png" % [SPRITE_DIR, sprite_id])
	for path: String in candidates:
		if not ResourceLoader.exists(path) and not FileAccess.file_exists(ProjectSettings.globalize_path(path)):
			continue
		var tex: Texture2D = TacticalUiTheme.load_ui_texture(path)
		if tex != null:
			return tex
	return null


func _rebuild_focus_ring() -> void:
	_focus_ring.clear()
	for unit_id: String in _listed_unit_ids:
		var row_btn: Button = _row_buttons_by_id.get(unit_id) as Button
		if row_btn != null:
			_focus_ring.append(row_btn)
	if _inspect_btn != null:
		_focus_ring.append(_inspect_btn)
	if _close_btn != null:
		_focus_ring.append(_close_btn)

	if _focused_control != null and not _focus_ring.has(_focused_control):
		_focused_control = null


func _focus_default() -> void:
	if not _ui_built:
		return
	if _focus_ring.is_empty():
		return
	var target: Control = _focus_ring[0]
	if _focused_unit_id != "" and _row_buttons_by_id.has(_focused_unit_id):
		var row_btn: Button = _row_buttons_by_id[_focused_unit_id] as Button
		if row_btn != null:
			target = row_btn
	_focused_control = target
	if _button_to_unit_id.has(target):
		_focused_unit_id = String(_button_to_unit_id[target])
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(target)


func _get_current_focus() -> Control:
	for ctrl: Control in _focus_ring:
		if ctrl != null and is_instance_valid(ctrl) and ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	if _focused_control != null and is_instance_valid(_focused_control) and _focus_ring.has(_focused_control):
		return _focused_control
	if not _focus_ring.is_empty():
		return _focus_ring[0]
	return null


func _shift_focus(step: int) -> void:
	if _focus_ring.is_empty():
		return
	var current: Control = _get_current_focus()
	var idx: int = _focus_ring.find(current)
	var next_idx: int = 0
	if idx >= 0:
		next_idx = (idx + step + _focus_ring.size()) % _focus_ring.size()
	else:
		next_idx = 0 if step >= 0 else _focus_ring.size() - 1
	var target: Control = _focus_ring[next_idx]
	_focused_control = target
	if target is Button and _button_to_unit_id.has(target):
		_focused_unit_id = String(_button_to_unit_id[target])
		_last_scroll_to_row(target)
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()
	_refresh_selection_ui()


func _last_scroll_to_row(row: Control) -> void:
	if _scroll != null and is_instance_valid(_scroll) and row != null and is_instance_valid(row):
		_scroll.ensure_control_visible(row)


func _activate_focused() -> void:
	var target: Control = _get_current_focus()
	if target == null:
		return
	if target == _inspect_btn:
		_emit_inspect_request()
	elif target == _close_btn:
		closed.emit()
	elif _button_to_unit_id.has(target):
		_on_unit_row_activated(String(_button_to_unit_id[target]))


func _on_row_focus_entered(unit_id: String, btn: Button) -> void:
	_focused_unit_id = unit_id
	_focused_control = btn
	_last_scroll_to_row(btn)
	_refresh_selection_ui()


func _on_control_focused(ctrl: Control) -> void:
	_focused_control = ctrl
	_refresh_selection_ui()


func _on_unit_row_activated(unit_id: String) -> void:
	if _state == null:
		return
	var unit: UnitInstance = _state.get_unit(unit_id)
	if unit == null or not unit.alive:
		return
	var row_btn: Button = _row_buttons_by_id.get(unit_id) as Button
	_focused_unit_id = unit_id
	if row_btn != null:
		_focused_control = row_btn

	if _selected_unit_id == "":
		if _is_unit_unmoved(unit):
			_selected_unit_id = unit_id
	elif _selected_unit_id == unit_id:
		_selected_unit_id = ""
	else:
		var first_unit: UnitInstance = _state.get_unit(_selected_unit_id)
		if first_unit == null or not first_unit.alive or not _is_unit_unmoved(first_unit):
			_selected_unit_id = unit_id if _is_unit_unmoved(unit) else ""
		elif _is_unit_unmoved(unit):
			var first_id: String = _selected_unit_id
			_selected_unit_id = ""
			_refresh_selection_ui()
			swap_requested.emit(first_id, unit_id)
			return

	if row_btn != null and row_btn.is_inside_tree() and row_btn.focus_mode != Control.FOCUS_NONE:
		row_btn.grab_focus()
	_refresh_selection_ui()


func _is_unit_unmoved(unit: UnitInstance) -> bool:
	if unit == null or not unit.alive:
		return false
	return not unit.has_moved and not unit.has_acted


func _refresh_selection_ui() -> void:
	if not _ui_built:
		return
	if _selected_unit_id != "":
		var unit: UnitInstance = _state.get_unit(_selected_unit_id) if _state != null else null
		var display_name: String = _get_unit_display_name(unit) if unit != null else _selected_unit_id
		if _prompt_label != null:
			_prompt_label.text = "Select a second unit to swap with %s..." % display_name
			_prompt_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	else:
		if _prompt_label != null:
			_prompt_label.text = "Select a unit to swap starting tiles, or inspect loadouts."
			_prompt_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	if _inspect_btn != null:
		_inspect_btn.disabled = _get_inspect_target_id() == ""
	_update_row_styles()


func _update_row_styles() -> void:
	var current_focus: Control = _get_current_focus()
	for uid_var: Variant in _row_buttons_by_id.keys():
		var uid: String = String(uid_var)
		var btn: Button = _row_buttons_by_id[uid] as Button
		if btn == null:
			continue
		var selected: bool = uid == _selected_unit_id
		var focused: bool = btn == current_focus
		btn.add_theme_stylebox_override(
			"normal",
			_make_row_style(selected, focused, Color(COLOR_SELECTED_BG.r, COLOR_SELECTED_BG.g, COLOR_SELECTED_BG.b, COLOR_SELECTED_BG.a) if selected else COLOR_ROW_BG, TacticalUiTheme.COLOR_ACCENT_GOLD if selected else COLOR_ROW_BORDER, 2 if selected or focused else 1)
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_row_style(selected, focused, COLOR_SELECTED_HOVER_BG if selected else Color(0.12, 0.16, 0.25, 0.94), TacticalUiTheme.COLOR_ACCENT_GOLD if selected else Color(0.79, 0.64, 0.29, 0.65), 2)
		)
		btn.add_theme_stylebox_override(
			"pressed",
			_make_row_style(selected, focused, Color(0.09, 0.12, 0.19, 0.96), TacticalUiTheme.COLOR_ACCENT_GOLD, 2)
		)
		btn.add_theme_stylebox_override("focus", _make_focus_style())


func _make_row_style(selected: bool, focused: bool, bg_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(4)
	box.content_margin_left = 0.0
	box.content_margin_right = 0.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	if selected:
		box.shadow_color = Color(0.90, 0.76, 0.35, 0.18)
		box.shadow_size = 4
	elif focused:
		box.border_color = border_color
	return box


func _make_focus_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.expand_margin_left = 1.0
	box.expand_margin_top = 1.0
	box.expand_margin_right = 1.0
	box.expand_margin_bottom = 1.0
	return box


func _make_inset_box(
	bg_color: Color,
	border_color: Color,
	border_width: int = 1,
	corner_radius: int = 3,
	pad_x: float = 6.0,
	pad_y: float = -1.0
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(corner_radius)
	var py: float = pad_x if pad_y < 0.0 else pad_y
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = py
	box.content_margin_bottom = py
	return box


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.97, 0.97), UiScreen.MOTION_FAST)


func _on_inspect_pressed() -> void:
	_emit_inspect_request()


func _on_close_pressed() -> void:
	closed.emit()
