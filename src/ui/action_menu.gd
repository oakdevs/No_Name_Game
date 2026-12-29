class_name ActionMenu
extends UiScreen
## The selected unit's commands. The active UI skin shows them as a popup next to the unit, in
## the HUD's left column, or as a bar at the bottom (layout "action_menu").
## Emits high-level intent signals only; never mutates BattleState or UnitInstance.

signal action_selected(action_id: String)
signal cancelled()

const MENU_MIN_WIDTH: float = 224.0
const OPTION_HEIGHT: float = 36.0
const ICON_WIDTH: int = 24
const PLACE_STEPS: int = 8
const PANEL_GAP: float = 4.0
const VIEWPORT_MARGIN: float = 16.0
const ANCHOR_OFFSET: Vector2 = Vector2(28.0, -24.0)
## Room for the unit itself when the menu opens to its left; the anchor is right of it.
const UNIT_WIDTH: float = 72.0

var _ui_built: bool = false
var _options: Array[Dictionary] = []
var _screen_anchor: Vector2 = Vector2(-1.0, -1.0)

var _motion_root: Control = null
var _panel: PanelContainer = null
var _panel_target_pos: Vector2 = Vector2.ZERO
var _options_box: GridContainer = null
var _hint_label: Label = null
var _footer_hint_label: TacticalUiTheme.HintBar = null
var _can_undo_move: bool = false
var _unit_points: PackedVector2Array = PackedVector2Array()
var _hud_panels: Array[Rect2] = []
var _cancel_hint: String = "Esc / Right click"
var _marker: TextureRect = null

var _buttons: Array[Button] = []
var _button_action_ids: Dictionary = {}
var _button_hints: Dictionary = {}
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


## Where the other units stand on the screen; the menu opens where it covers the fewest.
func set_unit_points(points: PackedVector2Array, panels: Array[Rect2] = []) -> void:
	_unit_points = points
	_hud_panels = panels
	_schedule_reposition()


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
	return "%s %s" % [_cancel_hint, "Undo move" if _can_undo_move else "Cancel"]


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
		"move_up", "move_down":
			var step: int = -1 if action == "move_up" else 1
			if _is_bar() and _options_box.columns < _buttons.size():
				_shift_line(step)
			else:
				_shift_focus(step)
			return true
		"move_left", "move_right":
			if not _is_bar():
				return false
			_shift_focus(-1 if action == "move_left" else 1)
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

	_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_POPUP)
	_motion_root.add_child(_panel)
	var content: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_panel.add_child(content)

	_options_box = GridContainer.new()
	_options_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Rows with a frame of their own need air between them.
	var has_framed_rows: bool = TacticalUiTheme.box("row").frame is StyleBoxTexture
	_options_box.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_XS if has_framed_rows else 0)
	_options_box.add_theme_constant_override("h_separation", 0)
	content.add_child(_options_box)

	_hint_label = TacticalUiTheme.paragraph("Choose an action", TacticalUiTheme.TEXT_CAPTION)
	_footer_hint_label = TacticalUiTheme.hint_bar()
	_refresh_footer_hint()
	if _is_bar():
		var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XL)
		content.add_child(line)
		line.add_child(_hint_label)
		line.add_child(_footer_hint_label)
	else:
		var lines: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
		content.add_child(lines)
		lines.add_child(_hint_label)
		lines.add_child(_footer_hint_label)

	_marker = TextureRect.new()
	_marker.texture = TacticalUiTheme.picture("cursor") if _has_cursor() else null
	_marker.size = _marker.texture.get_size() if _marker.texture != null else Vector2.ZERO
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	_motion_root.add_child(_marker)


func on_skin_changed() -> void:
	if not _ui_built:
		return
	var active: int = _buttons.find(_active_button)
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	UiScreen.remove_children(self)
	_ui_built = false
	_ensure_ui_built()
	_rebuild_options()
	if active >= 0 and active < _buttons.size():
		_on_button_highlighted(_buttons[active])
	_schedule_reposition()


## Commands side by side at the bottom instead of below each other.
static func _is_bar() -> bool:
	return TacticalUiTheme.layout("action_menu") == "bar"


static func _has_icons() -> bool:
	return TacticalUiTheme.has_ornament("icon_attack")


## Icons already lead the eye to each row, so centred menus with icons do without a pointer.
static func _has_cursor() -> bool:
	return _is_bar() or TacticalUiTheme.layout("menu_align") != "center" or not _has_icons()


## A badge as large as the skin's own command pictures.
static func _badge_icon(badge_id: String) -> Texture2D:
	var width: int = mini(ICON_WIDTH, TacticalUiTheme.picture("icon_attack").get_width())
	var icon: Texture2D = IconLibrary.get_shown_icon(IconLibrary.get_badge_icon(badge_id), width)
	if icon == null or not TacticalUiTheme.is_pixel_skin():
		return icon
	# Buttons do not enlarge pictures.
	var image: Image = icon.get_image()
	image.resize(width, width, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


## The skin's picture for a command, or null. Only skins with action icons show any.
static func _action_icon(action_id: String) -> Texture2D:
	if not _has_icons():
		return null
	match action_id:
		"attack", "attack_terrain":
			return TacticalUiTheme.picture("icon_attack")
		"inventory":
			return TacticalUiTheme.picture("icon_items")
		"trade":
			return TacticalUiTheme.picture("icon_swap")
		"formation":
			return _badge_icon("formation")
		"wait":
			return TacticalUiTheme.picture("icon_wait")
		"heal":
			return _badge_icon("hp_heart")
	return null


func _make_option(action_id: String, text: String) -> Button:
	var btn: Button = TacticalUiTheme.button(text, TacticalUiTheme.BUTTON_LIST_ROW)
	btn.custom_minimum_size.y = OPTION_HEIGHT
	btn.icon = _action_icon(action_id)
	btn.add_theme_constant_override("icon_max_width", ICON_WIDTH)
	var is_centered: bool = _is_bar() or (TacticalUiTheme.layout("menu_align") == "center" and not _has_icons())
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER if is_centered else HORIZONTAL_ALIGNMENT_LEFT
	var left: float = _row_padding().x
	var right: float = _row_padding().z
	if _marker.texture != null and not _is_bar():
		left += _marker.size.x + TacticalUiTheme.SPACE_S
		if is_centered:
			right = left
	if _has_icons() and btn.icon == null and not _is_bar():
		# Keeps the text in line with the rows that have an icon.
		left += ICON_WIDTH + btn.get_theme_constant("h_separation", TacticalUiTheme.BUTTON_LIST_ROW)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var made: StyleBox = theme.get_stylebox(state, TacticalUiTheme.BUTTON_LIST_ROW).duplicate() as StyleBox
		made.content_margin_left = left
		made.content_margin_right = right
		btn.add_theme_stylebox_override(state, made)
	return btn


static func _row_padding() -> Vector4:
	return TacticalUiTheme.box_padding("row")


func _rebuild_options() -> void:
	if not _ui_built or _options_box == null:
		return
	UiScreen.remove_children(_options_box)
	_buttons.clear()
	_button_action_ids.clear()
	_button_hints.clear()
	_active_button = null
	_last_active_button = null
	_marker_initialized = false
	UiScreen.kill_tween(_marker_tween)
	_marker_tween = null
	_marker.visible = false

	for opt: Dictionary in _options:
		var action_id: String = String(opt.get("id", ""))
		var is_enabled: bool = bool(opt.get("enabled", true))
		var btn: Button = _make_option(action_id, String(opt.get("label", action_id.capitalize())))
		btn.disabled = not is_enabled
		btn.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE
		btn.pressed.connect(_on_option_pressed.bind(action_id))
		btn.focus_entered.connect(_on_button_highlighted.bind(btn))
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))
		btn.button_down.connect(_on_option_button_down.bind(btn))
		UiScreen.wire_press_feedback(btn, 0.97, 0.08)
		_options_box.add_child(btn)
		_buttons.append(btn)
		_button_action_ids[btn] = action_id
		_button_hints[btn] = String(opt.get("hint", ""))

	_link_focus_neighbors()
	_set_columns()
	_reserve_hint_lines()
	var enabled: Array[Button] = _get_enabled_buttons()
	if enabled.is_empty():
		_hint_label.text = "No actions available"
	else:
		_active_button = enabled[0]
		_update_hint_for_button(_active_button)
	_update_marker(true)


## The engine's own focus keys go around the enabled commands, like _shift_focus().
func _link_focus_neighbors() -> void:
	var enabled: Array[Button] = _get_enabled_buttons()
	var count: int = enabled.size()
	for i: int in range(count):
		var btn: Button = enabled[i]
		var before: NodePath = btn.get_path_to(enabled[(i - 1 + count) % count])
		var after: NodePath = btn.get_path_to(enabled[(i + 1) % count])
		if _is_bar():
			btn.focus_neighbor_left = before
			btn.focus_neighbor_right = after
		else:
			btn.focus_neighbor_top = before
			btn.focus_neighbor_bottom = after


## One column, or in a bar as few lines as the free width allows.
func _set_columns() -> void:
	_options_box.columns = 1
	if not _is_bar() or _buttons.is_empty():
		return
	var padding: Vector4 = TacticalUiTheme.box_padding("popup")
	var room: float = _dock_rect().size.x - padding.x - padding.z
	for lines: int in range(1, _buttons.size() + 1):
		_options_box.columns = ceili(_buttons.size() / float(lines))
		if _options_width() <= room:
			return


## Width of the options in the current number of columns.
func _options_width() -> float:
	var widths: PackedFloat32Array = PackedFloat32Array()
	widths.resize(_options_box.columns)
	for i: int in range(_buttons.size()):
		var place: int = i % _options_box.columns
		widths[place] = maxf(widths[place], _buttons[i].get_combined_minimum_size().x)
	var total: float = 0.0
	for width: float in widths:
		total += width
	return total


## Room for the longest hint, so that the menu keeps its size from command to command.
func _reserve_hint_lines() -> void:
	var padding: Vector4 = TacticalUiTheme.box_padding("popup")
	var width: float = maxf(MENU_MIN_WIDTH - padding.x - padding.z, _options_width())
	if _is_bar():
		width -= _footer_hint_label.get_combined_minimum_size().x + TacticalUiTheme.SPACE_XL
	var face: Font = theme.get_font("font", TacticalUiTheme.TEXT_CAPTION)
	var face_size: int = theme.get_font_size("font_size", TacticalUiTheme.TEXT_CAPTION)
	var line_height: float = face.get_height(face_size)
	var needed: float = line_height
	for hint: String in _button_hints.values():
		needed = maxf(needed, face.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, width, face_size).y)
	# The label puts its line spacing between two lines, which the font does not count.
	var spacing: int = theme.get_constant("line_spacing", "Label")
	_hint_label.custom_minimum_size = Vector2(width, needed + (roundi(needed / line_height) - 1) * spacing)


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
	_focus_button(enabled[next_idx])


## In a bar with more than one line: to the command above or below, if it can be chosen.
func _shift_line(step: int) -> void:
	var index: int = _buttons.find(_get_focused_or_active_button()) + step * _options_box.columns
	if index >= 0 and index < _buttons.size() and not _buttons[index].disabled:
		_focus_button(_buttons[index])


func _focus_button(target: Button) -> void:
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


## Free area of the HUD for a docked menu; empty for a popup or without a HUD.
func _dock_rect() -> Rect2:
	var place: String = TacticalUiTheme.layout("action_menu")
	if place in ["dock_left", "bar"]:
		var hud: BattleHud = null
		if is_inside_tree():
			hud = get_tree().get_first_node_in_group(BattleHud.GROUP) as BattleHud
		if hud != null and hud.is_visible_in_tree():
			return hud.get_action_menu_dock(place == "bar")
		var view: Vector2 = _view_size()
		var margin: float = float(TacticalUiTheme.screen_margin())
		return Rect2(margin, margin, view.x - 2.0 * margin, view.y - 2.0 * margin)
	return Rect2()


func _view_size() -> Vector2:
	if size.x > 1.0 and size.y > 1.0:
		return size
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)


func _position_panel() -> void:
	if _panel == null:
		return
	var view: Vector2 = _view_size()
	var dock: Rect2 = _dock_rect()
	if _is_bar():
		_set_columns()
	var panel_size: Vector2 = _panel.get_combined_minimum_size()
	var target_pos: Vector2 = Vector2.ZERO
	if _is_bar():
		target_pos = Vector2(dock.get_center().x - panel_size.x * 0.5, dock.end.y - panel_size.y)
	elif dock.has_area():
		target_pos = Vector2(dock.position.x, dock.end.y - panel_size.y)
	elif _screen_anchor.x < 0.0 or _screen_anchor.y < 0.0:
		target_pos = (view - panel_size) * 0.5
	else:
		target_pos = _find_popup_place(view, panel_size)

	target_pos = _keep_in_view(target_pos, view, panel_size)
	var unit: float = 2.0 if TacticalUiTheme.is_pixel_skin() else 1.0
	_panel_target_pos = target_pos.snapped(Vector2(unit, unit))
	_panel.position = _panel_target_pos
	_panel.size = panel_size.snapped(Vector2(unit, unit))
	UiScreen.center_pivot(_panel)
	_motion_root.pivot_offset = _panel_target_pos + panel_size * 0.5
	_update_marker(true)


## Beside the unit: right or left, level with it, higher or lower, wherever the menu hides
## the fewest units, and then the least of the HUD; half a menu over a panel counts like two of
## the three points of a unit. The first place wins a tie.
func _find_popup_place(view: Vector2, panel_size: Vector2) -> Vector2:
	var right: float = _screen_anchor.x + ANCHOR_OFFSET.x
	var left: float = _screen_anchor.x - panel_size.x - ANCHOR_OFFSET.x - UNIT_WIDTH
	var best: Vector2 = Vector2(right, _screen_anchor.y + ANCHOR_OFFSET.y)
	var fewest: float = -1.0
	# From below the unit's middle to wholly above it, and between these right above or below a panel.
	var lowest: float = _screen_anchor.y + ANCHOR_OFFSET.y
	var highest: float = _screen_anchor.y - panel_size.y - ANCHOR_OFFSET.y
	var heights: PackedFloat32Array = PackedFloat32Array()
	for step: int in range(PLACE_STEPS + 1):
		heights.append(lerpf(lowest, highest, float(step) / PLACE_STEPS))
	for hud_panel: Rect2 in _hud_panels:
		for y: float in [hud_panel.position.y - panel_size.y - PANEL_GAP, hud_panel.end.y + PANEL_GAP]:
			if y > highest and y < lowest:
				heights.append(y)
	for x: float in [right, left]:
		if x < VIEWPORT_MARGIN or x + panel_size.x > view.x - VIEWPORT_MARGIN:
			continue
		for y: float in heights:
			var place: Vector2 = _keep_in_view(Vector2(x, y), view, panel_size)
			var covered: Rect2 = Rect2(place, panel_size)
			var hidden: float = 0.0
			for point: Vector2 in _unit_points:
				hidden += 1.0 if covered.has_point(point) else 0.0
			for hud_panel: Rect2 in _hud_panels:
				if covered.intersects(hud_panel):
					hidden += 0.01 + 4.0 * covered.intersection(hud_panel).get_area() / covered.get_area()
			if fewest < 0.0 or hidden < fewest - 0.001:
				fewest = hidden
				best = place
	return best


static func _keep_in_view(place: Vector2, view: Vector2, panel_size: Vector2) -> Vector2:
	return Vector2(
		clampf(place.x, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, view.x - panel_size.x - VIEWPORT_MARGIN)),
		clampf(place.y, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, view.y - panel_size.y - VIEWPORT_MARGIN))
	)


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


## In front of the command's text, or on the lower edge of a command in a bar.
func _get_marker_target(btn: Button) -> Vector2:
	var row: Rect2 = Rect2(_panel.position, Vector2(MENU_MIN_WIDTH, OPTION_HEIGHT))
	if is_inside_tree() and btn.is_inside_tree():
		var from_btn: Transform2D = _motion_root.get_global_transform().affine_inverse() * btn.get_global_transform()
		row = Rect2(from_btn * Vector2.ZERO, btn.size)
	if _is_bar():
		return Vector2(row.get_center().x - _marker.size.x * 0.5, row.end.y - _marker.size.y * 0.5).round()
	return Vector2(row.position.x + _row_padding().x, row.get_center().y - _marker.size.y * 0.5).round()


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
	_hint_label.text = hint


func _refresh_footer_hint() -> void:
	if _footer_hint_label == null:
		return
	_footer_hint_label.set_hints(
		[PackedStringArray([_cancel_hint, "Undo move" if _can_undo_move else "Cancel"])] as Array[PackedStringArray]
	)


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
