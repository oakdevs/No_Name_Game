class_name FormationPrepPanel
extends UiScreen
## Turn-1 Formation Prep & Squad Overview modal.
## Strictly read-only observer of BattleState / DataRegistry; emits intent signals only.

signal swap_requested(unit_a_id: String, unit_b_id: String)
signal inspect_requested(unit_id: String)
signal closed()

## The height follows from the content.
const PANEL_MIN_SIZE: Vector2 = Vector2(1120.0, 0.0)
const ROW_HEIGHT: float = 56.0
const PORTRAIT_SIZE: float = 48.0
const MAX_VISIBLE_ROWS: int = 6
const SELECTED_MARK: String = "►"
const PORTRAIT_DIR: String = "res://assets/portraits"
const SPRITE_DIR: String = "res://assets/sprites"
const COLUMN_TITLES: Array[String] = ["Unit", "Class", "Weapon", "Lv", "HP", "Tile", "Status"]
const COLUMN_VARIATIONS: Array[StringName] = [
	TacticalUiTheme.TEXT_STRONG, TacticalUiTheme.TEXT_BODY, TacticalUiTheme.TEXT_BODY,
	TacticalUiTheme.TEXT_NUMERIC, TacticalUiTheme.TEXT_NUMERIC, TacticalUiTheme.TEXT_NUMERIC,
	TacticalUiTheme.TEXT_STRONG,
]
## These share the free width of the row in proportion to their longest texts.
const WIDE_COLUMNS: Array[int] = [0, 1, 2]
const RIGHT_ALIGNED_COLUMNS: Array[int] = [3, 4, 5, 6]
const STATUS_COLUMN: int = 6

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
var _header_pad: MarginContainer = null
var _empty_label: Label = null
var _inspect_btn: Button = null
var _close_btn: Button = null

var _row_buttons_by_id: Dictionary = {}
var _marks_by_id: Dictionary = {}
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


func on_skin_changed() -> void:
	if not _ui_built:
		return
	var hint_text: String = _hint_label.text
	var focus_index: int = _focus_ring.find(_focused_control)
	var offset: Vector3 = _get_scroll_state(_scroll)
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	_focused_control = null
	_build_ui()
	_hint_label.text = hint_text
	_rebuild_list()
	if focus_index >= 0 and focus_index < _focus_ring.size():
		_focused_control = _focus_ring[focus_index]
	_refresh_selection_ui()
	_set_scroll_state(_scroll, offset)
	_show_focused_row_soon()


## Scrolls to the focused row in the next frame. New rows are focused before their layout, so
## until then the lists must not follow the focus, or they would lose their place.
func _show_focused_row_soon() -> void:
	if not is_inside_tree():
		return
	_scroll.follow_focus = false
	if not get_tree().process_frame.is_connected(_show_focused_row):
		get_tree().process_frame.connect(_show_focused_row, CONNECT_ONE_SHOT)


func _show_focused_row() -> void:
	_scroll.follow_focus = true
	if _focused_control != null and _scroll.is_ancestor_of(_focused_control):
		_scroll.ensure_control_visible(_focused_control)


## Called again with the same battle after a swap, it keeps the focus on the same unit.
func configure(state: BattleState, registry: DataRegistry) -> void:
	var kept_unit_id: String = _focused_unit_id if state == _state else ""
	var kept_index: int = maxi(0, _listed_unit_ids.find(kept_unit_id))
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
	if _listed_unit_ids.has(kept_unit_id):
		_focused_unit_id = kept_unit_id
	elif not _listed_unit_ids.is_empty():
		_focused_unit_id = _listed_unit_ids[mini(kept_index, _listed_unit_ids.size() - 1)]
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
	_build_ui()
	_rebuild_focus_ring()


## Builds the screen without its rows, replacing an earlier build.
func _build_ui() -> void:
	_clear_container(self)
	theme = TacticalUiTheme.build_theme()

	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = TacticalUiTheme.SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_panel.custom_minimum_size = PANEL_MIN_SIZE
	center.add_child(_panel)

	var root_column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	_panel.add_child(root_column)
	var head: VBoxContainer = TacticalUiTheme.column(0)
	root_column.add_child(head)
	_title_label = TacticalUiTheme.label("Formation & squad prep — turn 1", TacticalUiTheme.TEXT_TITLE)
	head.add_child(_title_label)
	_subtitle_label = TacticalUiTheme.paragraph(
		"Select two unmoved units to swap starting tiles, or inspect loadouts.", TacticalUiTheme.TEXT_CAPTION
	)
	head.add_child(_subtitle_label)

	var prompt_well: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	root_column.add_child(prompt_well)
	_prompt_label = TacticalUiTheme.paragraph(
		"Select a unit to swap starting tiles, or inspect loadouts.", TacticalUiTheme.TEXT_STRONG
	)
	prompt_well.add_child(_prompt_label)

	var table_well: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	root_column.add_child(table_well)
	var table: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	table_well.add_child(table)
	_header_pad = TacticalUiTheme.padding(0, 0, 0, 0)
	table.add_child(_header_pad)
	table.add_child(TacticalUiTheme.rule())

	_scroll = _make_scroll()
	_scroll.get_v_scroll_bar().visibility_changed.connect(_fit_header_to_rows)
	table.add_child(_scroll)
	var content: VBoxContainer = _add_scroll_column(_scroll, 0)
	_empty_label = TacticalUiTheme.paragraph(
		"No living player units available for formation prep.", TacticalUiTheme.TEXT_CAPTION
	)
	_empty_label.visible = false
	content.add_child(_empty_label)
	_list_vbox = TacticalUiTheme.column(0)
	content.add_child(_list_vbox)

	_build_footer(root_column)


func _build_footer(parent: VBoxContainer) -> void:
	var footer: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	parent.add_child(footer)

	_hint_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_hint_label)
	update_control_hints(null, "")

	_inspect_btn = _make_footer_button("Inspect Selected", TacticalUiTheme.BUTTON_SECONDARY, _on_inspect_pressed)
	footer.add_child(_inspect_btn)
	_close_btn = _make_footer_button("Begin Battle / Close", TacticalUiTheme.BUTTON_PRIMARY, _on_close_pressed)
	footer.add_child(_close_btn)


func _make_footer_button(text: String, variation: StringName, on_pressed: Callable) -> Button:
	var btn: Button = TacticalUiTheme.button(text, variation)
	btn.size_flags_horizontal = Control.SIZE_FILL
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size.x = _button_width(
		["Inspect Selected", "Begin Battle / Close"], TacticalUiTheme.BUTTON_PRIMARY
	)
	btn.pressed.connect(on_pressed)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	UiScreen.wire_press_feedback(btn)
	return btn


## The column titles get the insets of a row, and leave out the scroll bar beside the rows.
func _fit_header_to_rows() -> void:
	var row_box: StyleBox = TacticalUiTheme.build_theme().get_stylebox("normal", TacticalUiTheme.BUTTON_LIST_ROW)
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var bar_width: float = bar.get_combined_minimum_size().x + TacticalUiTheme.SPACE_S if bar.visible else 0.0
	_header_pad.add_theme_constant_override("margin_left", int(row_box.get_margin(SIDE_LEFT)))
	_header_pad.add_theme_constant_override("margin_right", int(row_box.get_margin(SIDE_RIGHT) + bar_width))


func _build_column_headers(mark_width: float, widths: Array[float]) -> Control:
	var titles: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	for width: float in [mark_width, PORTRAIT_SIZE] as Array[float]:
		var gap: Control = Control.new()
		gap.custom_minimum_size.x = width
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		titles.add_child(gap)
	for column: int in range(COLUMN_TITLES.size()):
		var title: Label = TacticalUiTheme.label(COLUMN_TITLES[column], TacticalUiTheme.TEXT_CAPTION)
		title.horizontal_alignment = _column_alignment(column)
		title.clip_text = true
		if WIDE_COLUMNS.has(column):
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.size_flags_stretch_ratio = widths[column]
		else:
			title.custom_minimum_size.x = widths[column]
		titles.add_child(title)
	return titles


static func _column_alignment(column: int) -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_RIGHT if RIGHT_ALIGNED_COLUMNS.has(column) else HORIZONTAL_ALIGNMENT_LEFT


## The text of a unit in every column of the table.
func _get_row_texts(unit: UnitInstance) -> Array[String]:
	var max_hp: int = unit.get_max_hp(_registry) if _registry != null else maxi(1, unit.hp)
	return [
		_get_unit_display_name(unit),
		_get_unit_class_name(unit),
		_get_primary_weapon_name(unit),
		"Lv %d" % maxi(1, unit.level),
		"%d/%d" % [clampi(unit.hp, 0, max_hp), max_hp],
		"(%d, %d)" % [unit.pos.x, unit.pos.y],
		"Moved/acted" if unit.has_moved or unit.has_acted else "Ready",
	]


func _rebuild_list() -> void:
	if not _ui_built or _list_vbox == null:
		return
	_clear_container(_list_vbox)
	_clear_container(_header_pad)
	_row_buttons_by_id.clear()
	_marks_by_id.clear()
	_button_to_unit_id.clear()

	var units: Array[UnitInstance] = []
	if _state != null:
		for unit_id: String in _listed_unit_ids:
			var unit: UnitInstance = _state.get_unit(unit_id)
			if unit != null and unit.alive:
				units.append(unit)

	var mark_width: float = _widest([SELECTED_MARK], TacticalUiTheme.TEXT_LEAD)
	var widths: Array[float] = []
	for column: int in range(COLUMN_TITLES.size()):
		var texts: Array[String] = []
		for unit: UnitInstance in units:
			texts.append(_get_row_texts(unit)[column])
		if column == STATUS_COLUMN:
			texts.append("Moved/acted")
		widths.append(maxf(
			_widest(texts, COLUMN_VARIATIONS[column]),
			_widest([COLUMN_TITLES[column]], TacticalUiTheme.TEXT_CAPTION)
		) + TacticalUiTheme.SPACE_S)

	for unit: UnitInstance in units:
		var row_btn: Button = _make_unit_row(unit, mark_width, widths)
		_list_vbox.add_child(row_btn)
		_row_buttons_by_id[unit.unit_id] = row_btn
		_button_to_unit_id[row_btn] = unit.unit_id

	_header_pad.add_child(_build_column_headers(mark_width, widths))
	_header_pad.visible = not units.is_empty()
	_fit_header_to_rows()
	_empty_label.visible = units.is_empty()
	_scroll.custom_minimum_size.y = ROW_HEIGHT * clampi(units.size(), 1, MAX_VISIBLE_ROWS)
	_rebuild_focus_ring()


func _clear_container(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		container.remove_child(child)
		# A clicked row is still emitting its signal, so freeing it now can crash the game.
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


func _make_unit_row(unit: UnitInstance, mark_width: float, widths: Array[float]) -> Button:
	var btn: TacticalUiTheme.ListRow = TacticalUiTheme.list_row()
	btn.custom_minimum_size.y = ROW_HEIGHT
	btn.toggle_mode = true
	btn.tooltip_text = "%s — %s" % [_get_unit_display_name(unit), _get_unit_class_name(unit)]
	btn.pressed.connect(_on_unit_row_activated.bind(unit.unit_id))
	btn.focus_entered.connect(_on_row_focus_entered.bind(unit.unit_id, btn))
	UiScreen.wire_press_feedback(btn)

	_marks_by_id[unit.unit_id] = btn.add_cell("", mark_width, TacticalUiTheme.TEXT_LEAD)
	_add_portrait(btn, unit)
	var texts: Array[String] = _get_row_texts(unit)
	for column: int in range(texts.size()):
		var color: Color = Color.TRANSPARENT
		if column == STATUS_COLUMN:
			color = TacticalUiTheme.GREEN if _is_unit_unmoved(unit) else TacticalUiTheme.BONE_DIM
		var is_wide: bool = WIDE_COLUMNS.has(column)
		var cell: Label = btn.add_cell(
			texts[column], 0.0 if is_wide else widths[column],
			COLUMN_VARIATIONS[column], _column_alignment(column), color
		)
		if is_wide:
			cell.size_flags_stretch_ratio = widths[column]
	return btn


## Takes a column of the row; without a picture it shows the first letters of the name.
func _add_portrait(btn: TacticalUiTheme.ListRow, unit: UnitInstance) -> void:
	var picture: Texture2D = _resolve_unit_portrait_texture(unit)
	var cell: Label = btn.add_cell(
		_get_unit_display_name(unit).substr(0, 2) if picture == null else "",
		PORTRAIT_SIZE, TacticalUiTheme.TEXT_LEAD, HORIZONTAL_ALIGNMENT_CENTER
	)
	cell.custom_minimum_size.y = PORTRAIT_SIZE
	cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if picture == null:
		return
	var is_portrait: bool = unit.portrait_id.strip_edges() != ""
	if is_portrait:
		var pad: Vector4 = TacticalUiTheme.box_padding("portrait")
		picture = TacticalUiTheme.portrait_picture(picture, PORTRAIT_SIZE - pad.x - pad.z)
	var rect: TextureRect = TextureRect.new()
	rect.texture = picture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not is_portrait:
		# A map sprite, used when there is no portrait, is pixel art in every skin.
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frame: PanelContainer = TacticalUiTheme.framed(rect, TacticalUiTheme.FRAME_PORTRAIT)
	cell.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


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
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()
	_refresh_selection_ui()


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
	_show_focused_row_soon()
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
	else:
		if _prompt_label != null:
			_prompt_label.text = "Select a unit to swap starting tiles, or inspect loadouts."
	if _inspect_btn != null:
		_inspect_btn.disabled = _get_inspect_target_id() == ""
	_update_row_styles()


## The chosen unit keeps the pressed look of its row and a mark in front of its portrait.
func _update_row_styles() -> void:
	for unit_id: String in _row_buttons_by_id:
		var btn: Button = _row_buttons_by_id[unit_id] as Button
		if btn == null:
			continue
		var selected: bool = unit_id == _selected_unit_id
		btn.set_pressed_no_signal(selected)
		(_marks_by_id[unit_id] as Label).text = SELECTED_MARK if selected else ""


## Width of the widest text, for a column whose cells sit in separate rows.
static func _widest(texts: Array[String], variation: StringName) -> float:
	var width: float = 0.0
	for text: String in texts:
		width = maxf(width, TacticalUiTheme.text_width(text, variation))
	return ceilf(width * 0.5) * 2.0


## Width that fits every one of these button texts, so that a column of buttons is even.
static func _button_width(texts: Array[String], variation: StringName) -> float:
	var shared: Theme = TacticalUiTheme.build_theme()
	var frame: float = 0.0
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		frame = maxf(frame, shared.get_stylebox(state, variation).get_minimum_size().x)
	return _widest(texts, variation) + ceilf(frame)


## A scroll area for the rest of its column, with a gap between the rows and the scroll bar.
static func _make_scroll() -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var pad: MarginContainer = TacticalUiTheme.padding(0, 0, 0, 0)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	scroll.get_v_scroll_bar().visibility_changed.connect(_keep_off_scroll_bar.bind(scroll, pad))
	return scroll


static func _keep_off_scroll_bar(scroll: ScrollContainer, pad: MarginContainer) -> void:
	var gap: int = TacticalUiTheme.SPACE_S if scroll.get_v_scroll_bar().visible else 0
	pad.add_theme_constant_override("margin_right", gap)


## The column inside a scroll area made by _make_scroll().
static func _add_scroll_column(scroll: ScrollContainer, separation: int) -> VBoxContainer:
	var content: VBoxContainer = TacticalUiTheme.column(separation)
	scroll.get_child(0).add_child(content)
	return content


## Range, page and position of a list, to give its replacement the same place.
static func _get_scroll_state(scroll: ScrollContainer) -> Vector3:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	return Vector3(bar.max_value, bar.page, bar.value)


## Works before the new list has its first layout.
static func _set_scroll_state(scroll: ScrollContainer, state: Vector3) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.max_value = state.x
	bar.page = state.y
	bar.value = state.z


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
