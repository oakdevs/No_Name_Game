class_name PauseControlsMenu
extends UiScreen
## Pause menu during a battle and settings screen on the title: actions, settings, key bindings.
## Emits high-level intent signals only; interacts with InputRouter for control remapping.
## The UI theme is the one setting shown at once here; saving it is up to the listener.

signal resume_requested()
signal end_phase_requested()
signal rollback_requested()
signal suspend_save_requested()
signal return_to_title_requested()
signal quit_requested()
signal combat_animations_toggled(enabled: bool)
signal sfx_muted_toggled(muted: bool)
signal difficulty_changed(difficulty_id: String)
signal cutscene_enabled_toggled(enabled: bool)
signal skip_seen_cutscenes_toggled(enabled: bool)
signal music_enabled_toggled(enabled: bool)
signal animation_speed_changed(speed: float)
signal master_volume_changed(volume: float)
signal music_volume_changed(volume: float)
signal sfx_volume_changed(volume: float)
signal fullscreen_toggled(enabled: bool)
signal ui_skin_changed(skin_id: String)

const PANEL_SIZE: Vector2 = Vector2(1180.0, 672.0)
## Panel edge to content, the same in every skin, so that the theme picker stays under the
## mouse while it changes the skin. At least the largest frame of the shipped skins.
const INSET_X: int = 60
const INSET_TOP: int = 48
const INSET_BOTTOM: int = 36
## Strip at the right of the settings for the scroll bar, outside the content.
const SCROLL_GUTTER: int = 20
const CONTENT_WIDTH: float = PANEL_SIZE.x - 2.0 * INSET_X
## Everything stands in two halves; the actions split them once more.
const COLUMN_GAP: int = TacticalUiTheme.SPACE_M
const HALF_WIDTH: float = (CONTENT_WIDTH - COLUMN_GAP) * 0.5
const TITLE_HEIGHT: float = 40.0
const STATUS_HEIGHT: float = 24.0
const SECTION_HEIGHT: float = 32.0
## Right column of every row: the value, or what the row does.
const VALUE_WIDTH: float = 112.0
const GAUGE_WIDTH: float = 104.0
const ARROW_WIDTH: float = 40.0
const DIFFICULTY_IDS: PackedStringArray = ["story", "normal", "trial"]
const DIFFICULTY_DISPLAY_NAMES: Dictionary = {
	"story": "Story",
	"normal": "Normal",
	"trial": "Trial",
}
# Kept at four steps (2.0x wraps to 0.5x) to stay compatible with existing
# cutscene/UI settings tests that assert this exact cycle.
const ANIMATION_SPEED_STEPS: Array[float] = [0.5, 1.0, 1.5, 2.0]
const VOLUME_STEPS: Array[float] = [1.0, 0.8, 0.6, 0.4, 0.2, 0.0]
const DEFAULT_DIFFICULTY_ID: String = "normal"

var _ui_built: bool = false
var _input_router: InputRouter = null
var _in_battle: bool = true
var _capturing_action: String = ""
var _combat_animations_enabled: bool = true
var _sfx_muted: bool = false
var _difficulty_id: String = DEFAULT_DIFFICULTY_ID
var _cutscenes_enabled: bool = true
var _skip_seen_cutscenes: bool = false
var _music_enabled: bool = true
var _animation_speed: float = 1.0
var _master_volume: float = 1.0
var _music_volume: float = 1.0
var _sfx_volume: float = 1.0
var _fullscreen_enabled: bool = false
var _registry: DataRegistry = null
var _skin_ids: PackedStringArray = PackedStringArray()
var _skin_index: int = 0
var _status_text: String = ""
var _status_highlight: bool = false

var _panel: PanelContainer = null
var _title_label: Label = null
var _status_label: Label = null
var _battle_actions_row: HBoxContainer = null
var _system_actions_row: HBoxContainer = null
var _settings_rows: VBoxContainer = null
var _skin_box: VBoxContainer = null
var _skin_btn: Button = null
var _skin_prev_btn: Button = null
var _skin_next_btn: Button = null
var _skin_name_label: Label = null
var _skin_count_label: Label = null
var _skin_description_label: Label = null
var _combat_anim_btn: Button = null
var _sfx_mute_btn: Button = null
var _difficulty_btn: Button = null
var _cutscenes_btn: Button = null
var _cutscenes_row: HBoxContainer = null
var _skip_seen_btn: Button = null
var _music_btn: Button = null
var _anim_speed_btn: Button = null
var _master_vol_btn: Button = null
var _music_vol_btn: Button = null
var _sfx_vol_btn: Button = null
var _fullscreen_btn: Button = null

var _resume_btn: Button = null
var _end_turn_btn: Button = null
var _rollback_btn: Button = null
var _suspend_save_btn: Button = null
var _reset_controls_btn: Button = null
var _return_title_btn: Button = null
var _quit_btn: Button = null

var _scroll: ScrollContainer = null
var _bindings_vbox: VBoxContainer = null

## action -> Label displaying formatted bindings
var _binding_labels: Dictionary = {}
## action -> Label at the right end of its row
var _rebind_labels: Dictionary = {}
## settings row -> Label with its value
var _value_labels: Dictionary = {}
## volume row -> ProgressBar
var _volume_gauges: Dictionary = {}
## action -> row that starts the capture
var _rebind_buttons: Dictionary = {}
## Ordered focusable controls for keyboard/gamepad navigation
var _focus_ring: Array[Control] = []
var _last_focused: Control = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	_apply_mode_visibility()
	_refresh_all_bindings()
	_focus_default()


func _gui_input(event: InputEvent) -> void:
	if _is_capturing():
		if event is InputEventMouseButton:
			var cap_mb: InputEventMouseButton = event as InputEventMouseButton
			if cap_mb.pressed and cap_mb.button_index == MOUSE_BUTTON_RIGHT:
				accept_event()
				_cancel_active_capture()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			resume_requested.emit()


func configure(input_router: InputRouter, in_battle: bool = true) -> void:
	if _input_router != null and _input_router.is_capturing():
		_input_router.cancel_capture()
	_capturing_action = ""
	_input_router = input_router
	_connect_router_capture_signals()
	_in_battle = in_battle
	_ensure_ui_built()
	_apply_mode_visibility()
	_refresh_settings_buttons()
	_refresh_all_bindings()
	_set_status_text("Select an action or click [Rebind] to customize controls.", false)
	_focus_default()


## Fills the UI theme picker with the skins of all loaded packs. An id without a skin shows
## the default one; the saved choice stays as it is until the player picks another.
func set_ui_skins(registry: DataRegistry, current_id: String) -> void:
	_registry = registry
	_skin_ids = registry.get_ui_skin_ids() if registry != null else PackedStringArray()
	_skin_index = _skin_ids.find(current_id)
	if _skin_index < 0:
		_skin_index = maxi(0, _skin_ids.find(GameSettings.DEFAULT_UI_SKIN_ID))
	if _ui_built:
		_refresh_skin_picker()
		_rebuild_focus_ring()


func get_ui_skin_id() -> String:
	return _skin_ids[_skin_index] if _skin_index < _skin_ids.size() else ""


func _connect_router_capture_signals() -> void:
	if _input_router == null:
		return
	if not _input_router.binding_capture_cancelled.is_connected(_on_binding_capture_cancelled):
		_input_router.binding_capture_cancelled.connect(_on_binding_capture_cancelled)
	if not _input_router.binding_capture_rejected.is_connected(_on_binding_capture_rejected):
		_input_router.binding_capture_rejected.connect(_on_binding_capture_rejected)


func set_combat_animations_enabled(enabled: bool) -> void:
	_combat_animations_enabled = enabled
	if _ui_built:
		_refresh_settings_buttons()


func set_sfx_muted(muted: bool) -> void:
	_sfx_muted = muted
	if _ui_built:
		_refresh_settings_buttons()


func set_difficulty_id(id: String) -> void:
	var normalized: String = id.strip_edges().to_lower()
	if not DIFFICULTY_IDS.has(normalized):
		normalized = DEFAULT_DIFFICULTY_ID
	_difficulty_id = normalized
	if _ui_built:
		_refresh_settings_buttons()


func set_cutscenes_enabled(enabled: bool) -> void:
	_cutscenes_enabled = enabled
	if _ui_built:
		_refresh_settings_buttons()


func set_skip_seen_cutscenes(enabled: bool) -> void:
	_skip_seen_cutscenes = enabled
	if _ui_built:
		_refresh_settings_buttons()


func set_music_enabled(enabled: bool) -> void:
	_music_enabled = enabled
	if _ui_built:
		_refresh_settings_buttons()


func set_animation_speed(speed: float) -> void:
	_animation_speed = _nearest_animation_speed(speed)
	if _ui_built:
		_refresh_settings_buttons()


func set_master_volume(vol: float) -> void:
	_master_volume = _nearest_volume_step(vol)
	if _ui_built:
		_refresh_settings_buttons()


func set_music_volume(vol: float) -> void:
	_music_volume = _nearest_volume_step(vol)
	if _ui_built:
		_refresh_settings_buttons()


func set_sfx_volume(vol: float) -> void:
	_sfx_volume = _nearest_volume_step(vol)
	if _ui_built:
		_refresh_settings_buttons()


func set_fullscreen_enabled(enabled: bool) -> void:
	_fullscreen_enabled = enabled
	if _ui_built:
		_refresh_settings_buttons()


func get_master_volume() -> float:
	return _master_volume


func get_music_volume() -> float:
	return _music_volume


func get_sfx_volume() -> float:
	return _sfx_volume


func is_fullscreen_enabled() -> bool:
	return _fullscreen_enabled


static func _nearest_volume_step(vol: float) -> float:
	if is_nan(vol) or is_inf(vol):
		return 1.0
	var clamped: float = clampf(vol, 0.0, 1.0)
	var best_step: float = float(VOLUME_STEPS[0])
	var best_dist: float = absf(clamped - best_step)
	for i: int in range(1, VOLUME_STEPS.size()):
		var candidate: float = float(VOLUME_STEPS[i])
		var dist: float = absf(clamped - candidate)
		if dist < best_dist - 0.00001:
			best_dist = dist
			best_step = candidate
	return best_step


static func _format_volume_percent(vol: float) -> String:
	return "%d%%" % int(roundf(_nearest_volume_step(vol) * 100.0))


func get_difficulty_id() -> String:
	return _difficulty_id


func is_cutscenes_enabled() -> bool:
	return _cutscenes_enabled


func is_skip_seen_cutscenes_enabled() -> bool:
	return _skip_seen_cutscenes


func is_music_enabled() -> bool:
	return _music_enabled


func get_animation_speed() -> float:
	return _animation_speed


static func _nearest_animation_speed(speed: float) -> float:
	if is_nan(speed) or is_inf(speed):
		return 1.0
	var best_speed: float = float(ANIMATION_SPEED_STEPS[0])
	var best_dist: float = absf(speed - best_speed)
	for i: int in range(1, ANIMATION_SPEED_STEPS.size()):
		var candidate: float = float(ANIMATION_SPEED_STEPS[i])
		var dist: float = absf(speed - candidate)
		if dist < best_dist - 0.00001:
			best_dist = dist
			best_speed = candidate
	return best_speed


static func _format_animation_speed(speed: float) -> String:
	var clean_speed: float = _nearest_animation_speed(speed)
	if is_equal_approx(clean_speed, roundf(clean_speed)):
		return "%.1fx" % clean_speed
	return "%.1fx" % clean_speed


func _difficulty_display_name(id: String) -> String:
	if DIFFICULTY_DISPLAY_NAMES.has(id):
		return String(DIFFICULTY_DISPLAY_NAMES[id])
	return "Normal"


func on_pushed() -> void:
	_connect_router_capture_signals()
	_ensure_ui_built()
	_apply_mode_visibility()
	_refresh_all_bindings()
	_focus_default()


func on_revealed() -> void:
	_connect_router_capture_signals()
	_refresh_all_bindings()
	_focus_default()


func on_popped() -> void:
	if _input_router != null and _input_router.is_capturing():
		_input_router.cancel_capture()
	_capturing_action = ""


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	if _is_capturing():
		if action == "cancel":
			_cancel_active_capture()
		return true

	match action:
		"cancel", "pause":
			resume_requested.emit()
			return true
		"move_up":
			_move_focus_vertical(-1)
			return true
		"move_down":
			_move_focus_vertical(1)
			return true
		"move_left":
			_move_focus_horizontal(-1)
			return true
		"move_right":
			_move_focus_horizontal(1)
			return true
		"confirm":
			_activate_focused()
			return true
		_:
			return false


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	theme = TacticalUiTheme.build_theme()
	_build_ui()


## Everything the menu shows is held in variables, so it can be built again at any time.
func on_skin_changed() -> void:
	if not _ui_built:
		return
	var place: int = _focus_ring.find(_last_focused)
	var old_bar: VScrollBar = _scroll.get_v_scroll_bar()
	_build_ui()
	_apply_mode_visibility()
	_refresh_all_bindings()
	_set_status_text(_status_text, _status_highlight)
	if place >= 0 and place < _focus_ring.size():
		_last_focused = _focus_ring[place]
	# The new list has no height before its first layout, and would drop the position.
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	bar.max_value = old_bar.max_value
	bar.page = old_bar.page
	bar.value = old_bar.value
	# Rows of another skin may stand a few pixels lower.
	if is_inside_tree() and not get_tree().process_frame.is_connected(_keep_focus_in_view):
		get_tree().process_frame.connect(_keep_focus_in_view, CONNECT_ONE_SHOT)


func _keep_focus_in_view() -> void:
	var focused: Control = _get_current_focus()
	if focused != null and focused.has_focus() and _scroll.is_ancestor_of(focused):
		_scroll.ensure_control_visible(focused)


func _build_ui() -> void:
	UiScreen.remove_children(self)
	_value_labels.clear()
	_volume_gauges.clear()

	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = TacticalUiTheme.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_panel.custom_minimum_size = PANEL_SIZE
	center.add_child(_panel)

	var frame: Vector4 = TacticalUiTheme.box_padding("dialog")
	var inset: MarginContainer = TacticalUiTheme.padding(
		maxi(0, INSET_X - int(frame.x)),
		maxi(0, INSET_TOP - int(frame.y)),
		maxi(0, INSET_X - SCROLL_GUTTER - int(frame.z)),
		maxi(0, INSET_BOTTOM - int(frame.w))
	)
	_panel.add_child(inset)
	var content: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	inset.add_child(content)

	var head_inset: MarginContainer = TacticalUiTheme.padding(0, 0, SCROLL_GUTTER, 0)
	content.add_child(head_inset)
	var head: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	head_inset.add_child(head)
	_title_label = TacticalUiTheme.label("Pause & controls", TacticalUiTheme.TEXT_TITLE)
	_title_label.custom_minimum_size.y = TITLE_HEIGHT
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title_label)
	_build_actions(head)
	head.add_child(TacticalUiTheme.rule())

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_scroll.follow_focus = true
	content.add_child(_scroll)
	var bar_width: int = int(_scroll.get_v_scroll_bar().get_combined_minimum_size().x)
	var scroll_inset: MarginContainer = TacticalUiTheme.padding(0, 0, maxi(0, SCROLL_GUTTER - bar_width), 0)
	scroll_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(scroll_inset)
	var sections: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	scroll_inset.add_child(sections)
	_build_settings(sections)
	_build_binding_rows(sections)

	_status_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_FACT_NAME)
	_status_label.custom_minimum_size.y = STATUS_HEIGHT
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(_status_label)

	_refresh_settings_buttons()
	_refresh_skin_picker()


func _build_actions(parent: Container) -> void:
	_battle_actions_row = _halves()
	parent.add_child(_battle_actions_row)
	var turn_half: HBoxContainer = _half(_battle_actions_row)
	var battle_half: HBoxContainer = _half(_battle_actions_row)
	_resume_btn = _make_action_button(turn_half, "Resume", _on_resume_pressed)
	_end_turn_btn = _make_action_button(turn_half, "End turn", _on_end_phase_pressed)
	_rollback_btn = _make_action_button(battle_half, "Rollback / undo", _on_rollback_pressed)
	_suspend_save_btn = _make_action_button(battle_half, "Save & suspend", _on_suspend_save_pressed)

	_system_actions_row = _halves()
	parent.add_child(_system_actions_row)
	var controls_half: HBoxContainer = _half(_system_actions_row)
	var leave_half: HBoxContainer = _half(_system_actions_row)
	_reset_controls_btn = _make_action_button(controls_half, "Reset controls to defaults", _on_reset_controls_pressed)
	_return_title_btn = _make_action_button(leave_half, "Return to title", _on_return_to_title_pressed)
	_quit_btn = _make_action_button(leave_half, "Quit", _on_quit_pressed)


func _halves() -> HBoxContainer:
	return TacticalUiTheme.row(COLUMN_GAP)


func _half(parent: Container) -> HBoxContainer:
	var half: HBoxContainer = TacticalUiTheme.row(COLUMN_GAP)
	half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(half)
	return half


func _make_action_button(parent: Container, label_text: String, handler: Callable) -> Button:
	var btn: Button = TacticalUiTheme.button(label_text)
	# Equal columns whatever the texts; a text that does not fit ends in an ellipsis.
	btn.clip_text = true
	btn.pressed.connect(handler)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	parent.add_child(btn)
	return btn


## Heading on the left edge of the row texts, with an optional note at the right one.
func _add_section(parent: Container, heading: String, note: String = "") -> VBoxContainer:
	var section: VBoxContainer = TacticalUiTheme.column(0)
	parent.add_child(section)
	var pad: Vector4 = TacticalUiTheme.box_padding("row")
	var head_inset: MarginContainer = TacticalUiTheme.padding(int(pad.x), 0, int(pad.z), 0)
	head_inset.custom_minimum_size.y = SECTION_HEIGHT
	section.add_child(head_inset)
	var head: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	head_inset.add_child(head)
	var title: Label = TacticalUiTheme.label(heading, TacticalUiTheme.TEXT_SUBHEADING)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(TacticalUiTheme.label(note, TacticalUiTheme.TEXT_CAPTION))
	section.add_child(TacticalUiTheme.rule())
	return section


func _build_settings(parent: Container) -> void:
	_settings_rows = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	parent.add_child(_settings_rows)

	var display: VBoxContainer = _add_section(_settings_rows, "Display and sound", "Saved automatically")
	_build_skin_picker(display)
	var display_row: HBoxContainer = _add_pair(display)
	_fullscreen_btn = _make_setting_row(display_row, "Display", _on_fullscreen_pressed)
	_master_vol_btn = _make_setting_row(display_row, "Master volume", _on_master_volume_pressed, true)
	var music_row: HBoxContainer = _add_pair(display)
	_music_btn = _make_setting_row(music_row, "Music", _on_music_pressed)
	_music_vol_btn = _make_setting_row(music_row, "Music volume", _on_music_volume_pressed, true)
	var sfx_row: HBoxContainer = _add_pair(display)
	_sfx_mute_btn = _make_setting_row(sfx_row, "Sound FX", _on_sfx_mute_pressed)
	_sfx_vol_btn = _make_setting_row(sfx_row, "Sound FX volume", _on_sfx_volume_pressed, true)

	var gameplay: VBoxContainer = _add_section(_settings_rows, "Gameplay")
	var difficulty_row: HBoxContainer = _add_pair(gameplay)
	_difficulty_btn = _make_setting_row(difficulty_row, "Difficulty", _on_difficulty_pressed)
	var pad: Vector4 = TacticalUiTheme.box_padding("row")
	var note_inset: MarginContainer = TacticalUiTheme.padding(int(pad.x), 0, int(pad.z), 0)
	note_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	difficulty_row.add_child(note_inset)
	note_inset.add_child(TacticalUiTheme.label("Applies to new battles", TacticalUiTheme.TEXT_CAPTION))
	var combat_row: HBoxContainer = _add_pair(gameplay)
	_combat_anim_btn = _make_setting_row(combat_row, "Combat animations", _on_combat_anim_pressed)
	_anim_speed_btn = _make_setting_row(combat_row, "Animation speed", _on_animation_speed_pressed)
	_cutscenes_row = _add_pair(gameplay)
	_cutscenes_btn = _make_setting_row(_cutscenes_row, "Cutscenes", _on_cutscenes_pressed)
	_skip_seen_btn = _make_setting_row(_cutscenes_row, "Skip seen cutscenes", _on_skip_seen_cutscenes_pressed)


func _add_pair(parent: Container) -> HBoxContainer:
	var pair: HBoxContainer = _halves()
	parent.add_child(pair)
	return pair


## A setting: name, for volumes a gauge, and the value in the right column.
func _make_setting_row(
	parent: Container, setting_name: String, handler: Callable, with_gauge: bool = false
) -> Button:
	var setting: TacticalUiTheme.ListRow = _make_row(parent, handler)
	setting.add_cell(setting_name)
	var value: Label = setting.add_cell("", VALUE_WIDTH, TacticalUiTheme.TEXT_NUMERIC_STRONG, HORIZONTAL_ALIGNMENT_RIGHT)
	_value_labels[setting] = value
	if with_gauge:
		var gauge: ProgressBar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S, TacticalUiTheme.XP)
		gauge.custom_minimum_size.x = GAUGE_WIDTH
		gauge.size_flags_horizontal = Control.SIZE_FILL
		gauge.max_value = 1.0
		gauge.step = 0.0
		value.get_parent().add_child(gauge)
		value.get_parent().move_child(gauge, value.get_index())
		_volume_gauges[setting] = gauge
	return setting


func _make_row(parent: Container, handler: Callable) -> TacticalUiTheme.ListRow:
	var made: TacticalUiTheme.ListRow = TacticalUiTheme.list_row()
	made.pressed.connect(handler)
	made.focus_entered.connect(_on_control_focused.bind(made))
	parent.add_child(made)
	return made


## One row over both halves: name | left arrow, skin, right arrow | "3 of 8". The row itself
## takes focus, the arrows only the mouse.
func _build_skin_picker(parent: Container) -> void:
	_skin_box = TacticalUiTheme.column(0)
	parent.add_child(_skin_box)
	var picker: TacticalUiTheme.ListRow = _make_row(_skin_box, _step_ui_skin.bind(1))
	_skin_btn = picker
	var name_cell: Label = picker.add_cell("UI theme", HALF_WIDTH)
	var cells: Node = name_cell.get_parent()
	_skin_prev_btn = _make_arrow("arrow_left", "◀", -1)
	cells.add_child(_skin_prev_btn)
	_skin_name_label = picker.add_cell("", 0.0, TacticalUiTheme.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER)
	_skin_next_btn = _make_arrow("arrow_right", "▶", 1)
	cells.add_child(_skin_next_btn)
	_skin_count_label = picker.add_cell(
		"", VALUE_WIDTH - ARROW_WIDTH, TacticalUiTheme.TEXT_NUMERIC, HORIZONTAL_ALIGNMENT_RIGHT
	)
	picker.draw.connect(_paint_skin_arrows)

	var pad: Vector4 = TacticalUiTheme.box_padding("row")
	var note_inset: MarginContainer = TacticalUiTheme.padding(
		int(pad.x), TacticalUiTheme.SPACE_XS, int(pad.z), TacticalUiTheme.SPACE_XS
	)
	_skin_box.add_child(note_inset)
	_skin_description_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	note_inset.add_child(_skin_description_label)


func _make_arrow(picture_key: String, glyph: String, step: int) -> Button:
	var arrow: Button = Button.new()
	TacticalUiTheme.style_button(arrow, TacticalUiTheme.BUTTON_BARE)
	arrow.custom_minimum_size = Vector2(ARROW_WIDTH, TacticalUiTheme.BUTTON_HEIGHT)
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.icon = TacticalUiTheme.picture(picture_key)
	arrow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if arrow.icon == null:
		arrow.text = glyph
	# White, because _paint_skin_arrows() tints the whole button like the texts beside it.
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		arrow.add_theme_color_override(state, Color.WHITE)
	arrow.pressed.connect(_step_ui_skin.bind(step))
	return arrow


func _paint_skin_arrows() -> void:
	var tint: Color = TacticalUiTheme.ON_BONE if _skin_btn.has_focus(true) else TacticalUiTheme.BONE
	for arrow: Button in [_skin_prev_btn, _skin_next_btn] as Array[Button]:
		if arrow.modulate != tint:
			arrow.modulate = tint


func _refresh_skin_picker() -> void:
	_skin_box.visible = not _skin_ids.is_empty()
	if _skin_ids.is_empty():
		return
	var skin: Dictionary = _registry.get_ui_skin(get_ui_skin_id())
	_skin_name_label.text = String(skin.get("name", get_ui_skin_id()))
	_skin_count_label.text = "%d of %d" % [_skin_index + 1, _skin_ids.size()]
	_skin_description_label.text = String(skin.get("description", ""))


## Shows the next or previous skin at once on the whole interface, this menu included.
func _step_ui_skin(step: int) -> void:
	if _skin_ids.is_empty():
		return
	_focus_control(_skin_btn)
	_skin_index = posmod(_skin_index + step, _skin_ids.size())
	var skin: Dictionary = _registry.get_ui_skin(get_ui_skin_id())
	_status_text = "UI theme set to %s." % String(skin.get("name", get_ui_skin_id()))
	_status_highlight = true
	TacticalUiTheme.apply_skin(skin)
	ui_skin_changed.emit(get_ui_skin_id())


func _refresh_settings_buttons() -> void:
	_show_value(_combat_anim_btn, "On" if _combat_animations_enabled else "Off")
	_show_value(_sfx_mute_btn, "Muted" if _sfx_muted else "On")
	_show_value(_difficulty_btn, _difficulty_display_name(_difficulty_id))
	_show_value(_cutscenes_btn, "On" if _cutscenes_enabled else "Off")
	_show_value(_skip_seen_btn, "On" if _skip_seen_cutscenes else "Off")
	_show_value(_music_btn, "On" if _music_enabled else "Off")
	_show_value(_anim_speed_btn, _format_animation_speed(_animation_speed))
	_show_volume(_master_vol_btn, _master_volume)
	_show_volume(_music_vol_btn, _music_volume)
	_show_volume(_sfx_vol_btn, _sfx_volume)
	_show_value(_fullscreen_btn, "Fullscreen" if _fullscreen_enabled else "Windowed")


func _show_value(setting: Button, value: String) -> void:
	(_value_labels[setting] as Label).text = value


func _show_volume(setting: Button, volume: float) -> void:
	_show_value(setting, _format_volume_percent(volume))
	(_volume_gauges[setting] as ProgressBar).value = volume


## Name in the left half, keys from the start of the right one, "Rebind" in the value column.
func _build_binding_rows(parent: Container) -> void:
	_binding_labels.clear()
	_rebind_labels.clear()
	_rebind_buttons.clear()
	_bindings_vbox = _add_section(parent, "Controls", "Keyboard, mouse and gamepad")
	for action: String in InputConfig.ALL_ACTIONS:
		var binding_row: TacticalUiTheme.ListRow = _make_row(_bindings_vbox, _on_rebind_pressed.bind(action))
		binding_row.add_cell(_get_action_display_label(action), HALF_WIDTH)
		_binding_labels[action] = binding_row.add_cell("")
		_rebind_labels[action] = binding_row.add_cell(
			"Rebind", VALUE_WIDTH, TacticalUiTheme.TEXT_CAPTION, HORIZONTAL_ALIGNMENT_RIGHT
		)
		_rebind_buttons[action] = binding_row


func _apply_mode_visibility() -> void:
	if not _ui_built:
		return

	_title_label.text = "Pause & controls" if _in_battle else "Settings & controls"
	_resume_btn.text = "Resume" if _in_battle else "Back"

	_end_turn_btn.visible = _in_battle
	# Without them, Back takes the whole row.
	(_rollback_btn.get_parent() as Control).visible = _in_battle
	_rollback_btn.visible = _in_battle
	_suspend_save_btn.visible = _in_battle
	_return_title_btn.visible = _in_battle

	_end_turn_btn.focus_mode = Control.FOCUS_ALL if _in_battle else Control.FOCUS_NONE
	_rollback_btn.focus_mode = Control.FOCUS_ALL if _in_battle else Control.FOCUS_NONE
	_suspend_save_btn.focus_mode = Control.FOCUS_ALL if _in_battle else Control.FOCUS_NONE
	_return_title_btn.focus_mode = Control.FOCUS_ALL if _in_battle else Control.FOCUS_NONE

	_rebuild_focus_ring()


func _rebuild_focus_ring() -> void:
	_focus_ring.clear()
	var candidates: Array[Button] = [
		_resume_btn,
		_end_turn_btn,
		_rollback_btn,
		_suspend_save_btn,
		_reset_controls_btn,
		_return_title_btn,
		_quit_btn,
	]
	if not _skin_ids.is_empty():
		candidates.append(_skin_btn)
	for pair: Array in _setting_pairs():
		for setting: Button in pair:
			candidates.append(setting)
	for btn: Button in candidates:
		if btn != null and btn.visible:
			_focus_ring.append(btn)

	for action: String in InputConfig.ALL_ACTIONS:
		if _rebind_buttons.has(action):
			var rbtn: Button = _rebind_buttons[action] as Button
			if rbtn != null and rbtn.visible:
				_focus_ring.append(rbtn)

	var count: int = _focus_ring.size()
	for i: int in range(count):
		var ctrl: Control = _focus_ring[i]
		var prev_ctrl: Control = _focus_ring[(i - 1 + count) % count]
		var next_ctrl: Control = _focus_ring[(i + 1) % count]
		ctrl.focus_neighbor_top = ctrl.get_path_to(prev_ctrl)
		ctrl.focus_neighbor_bottom = ctrl.get_path_to(next_ctrl)


## The settings as they stand below the UI theme, for moving the focus.
func _setting_pairs() -> Array[Array]:
	return [
		[_fullscreen_btn, _master_vol_btn],
		[_music_btn, _music_vol_btn],
		[_sfx_mute_btn, _sfx_vol_btn],
		[_difficulty_btn],
		[_combat_anim_btn, _anim_speed_btn],
		[_cutscenes_btn, _skip_seen_btn],
	]


func _refresh_all_bindings() -> void:
	if not _ui_built:
		return
	var config: InputConfig = _get_config()
	for action: String in InputConfig.ALL_ACTIONS:
		var lbl: Label = _binding_labels.get(action, null) as Label
		var state_lbl: Label = _rebind_labels.get(action, null) as Label
		if lbl == null or state_lbl == null:
			continue
		if _capturing_action == action:
			lbl.text = "Press any key / button..."
			state_lbl.text = "Listening..."
		else:
			lbl.text = _format_action_bindings(config, action)
			state_lbl.text = "Rebind"


func _format_action_bindings(config: InputConfig, action: String) -> String:
	if config == null:
		return "Unbound"
	var list: Array[Dictionary] = config.get_bindings(action)
	if list.is_empty():
		return "Unbound"
	var parts: PackedStringArray = PackedStringArray()
	for binding: Dictionary in list:
		var formatted: String = config.format_binding(binding)
		if not parts.has(formatted):
			parts.append(formatted)
	return "  /  ".join(parts)


func _get_config() -> InputConfig:
	if _input_router != null:
		return _input_router.get_config()
	return InputConfig.new()


func _get_action_display_label(action: String) -> String:
	var config: InputConfig = _get_config()
	if config != null:
		return config.get_action_label(action)
	return action.capitalize()


func _is_capturing() -> bool:
	if _capturing_action != "":
		return true
	if _input_router != null and _input_router.is_capturing():
		return true
	return false


## While true, the next input is the new binding, so UiStack must not act on it.
func is_capturing_input() -> bool:
	return _is_capturing()


func _set_status_text(text: String, highlight: bool) -> void:
	_status_text = text
	_status_highlight = highlight
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.theme_type_variation = (
		TacticalUiTheme.TEXT_BODY if highlight else TacticalUiTheme.TEXT_FACT_NAME
	)


func _focus_default() -> void:
	if _resume_btn == null:
		return
	_last_focused = _resume_btn
	if _resume_btn.is_inside_tree() and _resume_btn.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(_resume_btn)


func _get_current_focus() -> Control:
	for ctrl: Control in _focus_ring:
		if ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	if _last_focused != null and _focus_ring.has(_last_focused):
		return _last_focused
	return _resume_btn


func _is_nav_focusable(ctrl: Control) -> bool:
	if ctrl == null or not ctrl.visible:
		return false
	return ctrl.focus_mode != Control.FOCUS_NONE


func _build_navigation_rows() -> Array:
	var rows: Array = []
	var battle_row: Array = []
	for btn: Button in [_resume_btn, _end_turn_btn, _rollback_btn, _suspend_save_btn]:
		if _is_nav_focusable(btn):
			battle_row.append(btn)
	if not battle_row.is_empty():
		rows.append(battle_row)

	var system_row: Array = []
	for btn: Button in [_reset_controls_btn, _return_title_btn, _quit_btn]:
		if _is_nav_focusable(btn):
			system_row.append(btn)
	if not system_row.is_empty():
		rows.append(system_row)

	if not _skin_ids.is_empty() and _is_nav_focusable(_skin_btn):
		rows.append([_skin_btn])
	for pair: Array in _setting_pairs():
		var settings_row: Array = pair.filter(_is_nav_focusable)
		if not settings_row.is_empty():
			rows.append(settings_row)

	for action: String in InputConfig.ALL_ACTIONS:
		if _rebind_buttons.has(action):
			var rbtn: Button = _rebind_buttons[action] as Button
			if _is_nav_focusable(rbtn):
				rows.append([rbtn])

	return rows


func _find_control_in_rows(rows: Array, ctrl: Control) -> Vector2i:
	for row_idx: int in range(rows.size()):
		var row: Array = rows[row_idx]
		for col_idx: int in range(row.size()):
			if row[col_idx] as Control == ctrl:
				return Vector2i(col_idx, row_idx)
	return Vector2i(-1, -1)


func _move_focus_horizontal(step: int) -> void:
	var rows: Array = _build_navigation_rows()
	if rows.is_empty():
		return
	var current: Control = _get_current_focus()
	if current == _skin_btn:
		_step_ui_skin(step)
		return
	var loc: Vector2i = _find_control_in_rows(rows, current)
	if loc.y < 0:
		_focus_control(rows[0][0] as Control)
		return
	var row: Array = rows[loc.y]
	if row.size() <= 1:
		return
	var target_col: int = (loc.x + step + row.size()) % row.size()
	_focus_control(row[target_col] as Control)


func _move_focus_vertical(step: int) -> void:
	var rows: Array = _build_navigation_rows()
	if rows.is_empty():
		return
	var current: Control = _get_current_focus()
	var loc: Vector2i = _find_control_in_rows(rows, current)
	if loc.y < 0:
		_focus_control(rows[0][0] as Control)
		return
	var target_row_idx: int = (loc.y + step + rows.size()) % rows.size()
	var target_row: Array = rows[target_row_idx]
	var target_col: int = clampi(loc.x, 0, target_row.size() - 1)
	_focus_control(target_row[target_col] as Control)


func _focus_control(target: Control) -> void:
	if target == null:
		return
	_last_focused = target
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


func _shift_focus(step: int) -> void:
	if _focus_ring.is_empty():
		return
	var current: Control = _get_current_focus()
	var idx: int = _focus_ring.find(current)
	if idx < 0:
		idx = 0
	var next_idx: int = (idx + step + _focus_ring.size()) % _focus_ring.size()
	_focus_control(_focus_ring[next_idx])


func _activate_focused() -> void:
	var target: Control = _get_current_focus()
	if target is Button:
		var btn: Button = target as Button
		if not btn.disabled:
			btn.pressed.emit()


func _on_control_focused(ctrl: Control) -> void:
	_last_focused = ctrl


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_end_phase_pressed() -> void:
	end_phase_requested.emit()


func _on_rollback_pressed() -> void:
	rollback_requested.emit()


func _on_suspend_save_pressed() -> void:
	suspend_save_requested.emit()


func _on_reset_controls_pressed() -> void:
	if _input_router != null:
		if _input_router.is_capturing():
			_input_router.cancel_capture()
		_capturing_action = ""
		_input_router.reset_bindings_to_defaults(true)
	else:
		_capturing_action = ""
	_refresh_all_bindings()
	_set_status_text("All control bindings reset to defaults.", true)


func _on_return_to_title_pressed() -> void:
	return_to_title_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_combat_anim_pressed() -> void:
	_combat_animations_enabled = not _combat_animations_enabled
	_refresh_settings_buttons()
	combat_animations_toggled.emit(_combat_animations_enabled)
	_set_status_text(
		"Combat animations enabled." if _combat_animations_enabled else "Combat animations disabled (instant combat).",
		true
	)


func _on_sfx_mute_pressed() -> void:
	_sfx_muted = not _sfx_muted
	_refresh_settings_buttons()
	sfx_muted_toggled.emit(_sfx_muted)
	_set_status_text("Sound FX muted." if _sfx_muted else "Sound FX enabled.", true)


func _on_difficulty_pressed() -> void:
	var idx: int = DIFFICULTY_IDS.find(_difficulty_id)
	var next_idx: int = (idx + 1) % DIFFICULTY_IDS.size() if idx >= 0 else 1
	_difficulty_id = String(DIFFICULTY_IDS[next_idx])
	_refresh_settings_buttons()
	difficulty_changed.emit(_difficulty_id)
	_set_status_text("Difficulty set to %s." % _difficulty_display_name(_difficulty_id), true)


func _on_cutscenes_pressed() -> void:
	_cutscenes_enabled = not _cutscenes_enabled
	_refresh_settings_buttons()
	cutscene_enabled_toggled.emit(_cutscenes_enabled)
	_set_status_text("Cutscenes %s." % ("enabled" if _cutscenes_enabled else "disabled"), true)


func _on_skip_seen_cutscenes_pressed() -> void:
	_skip_seen_cutscenes = not _skip_seen_cutscenes
	_refresh_settings_buttons()
	skip_seen_cutscenes_toggled.emit(_skip_seen_cutscenes)
	_set_status_text(
		"Skip seen cutscenes %s." % ("enabled" if _skip_seen_cutscenes else "disabled"),
		true
	)


func _on_music_pressed() -> void:
	_music_enabled = not _music_enabled
	_refresh_settings_buttons()
	music_enabled_toggled.emit(_music_enabled)
	_set_status_text("Music %s." % ("enabled" if _music_enabled else "disabled"), true)


func _on_animation_speed_pressed() -> void:
	var idx: int = 0
	var best_dist: float = INF
	for i: int in range(ANIMATION_SPEED_STEPS.size()):
		var d: float = absf(float(ANIMATION_SPEED_STEPS[i]) - _animation_speed)
		if d < best_dist - 0.00001:
			best_dist = d
			idx = i
	var next_idx: int = (idx + 1) % ANIMATION_SPEED_STEPS.size()
	_animation_speed = float(ANIMATION_SPEED_STEPS[next_idx])
	_refresh_settings_buttons()
	animation_speed_changed.emit(_animation_speed)
	_set_status_text("Animation speed set to %s." % _format_animation_speed(_animation_speed), true)


func _cycle_volume_step(current: float) -> float:
	var current_step: float = _nearest_volume_step(current)
	var idx: int = 0
	var best_dist: float = INF
	for i: int in range(VOLUME_STEPS.size()):
		var d: float = absf(float(VOLUME_STEPS[i]) - current_step)
		if d < best_dist - 0.00001:
			best_dist = d
			idx = i
	var next_idx: int = (idx + 1) % VOLUME_STEPS.size()
	return float(VOLUME_STEPS[next_idx])


func _on_master_volume_pressed() -> void:
	_master_volume = _cycle_volume_step(_master_volume)
	_refresh_settings_buttons()
	master_volume_changed.emit(_master_volume)
	_set_status_text("Master volume set to %s." % _format_volume_percent(_master_volume), true)


func _on_music_volume_pressed() -> void:
	_music_volume = _cycle_volume_step(_music_volume)
	_refresh_settings_buttons()
	music_volume_changed.emit(_music_volume)
	_set_status_text("Music volume set to %s." % _format_volume_percent(_music_volume), true)


func _on_sfx_volume_pressed() -> void:
	_sfx_volume = _cycle_volume_step(_sfx_volume)
	_refresh_settings_buttons()
	sfx_volume_changed.emit(_sfx_volume)
	_set_status_text("SFX volume set to %s." % _format_volume_percent(_sfx_volume), true)


func _on_fullscreen_pressed() -> void:
	_fullscreen_enabled = not _fullscreen_enabled
	_refresh_settings_buttons()
	fullscreen_toggled.emit(_fullscreen_enabled)
	_set_status_text(
		"Display mode set to Fullscreen." if _fullscreen_enabled else "Display mode set to Windowed.",
		true
	)


func _cancel_active_capture() -> void:
	if _input_router != null and _input_router.is_capturing():
		_input_router.cancel_capture()
	_capturing_action = ""
	_refresh_all_bindings()
	_set_status_text("Rebind cancelled — binding unchanged.", false)


func _focus_rebind_button(action: String) -> void:
	if _rebind_buttons.has(action):
		var rbtn: Button = _rebind_buttons[action] as Button
		if rbtn != null and rbtn.is_inside_tree() and rbtn.focus_mode != Control.FOCUS_NONE:
			_last_focused = rbtn
			UiScreen.focus_deferred(rbtn)


func _on_rebind_pressed(action: String) -> void:
	if _input_router == null:
		_set_status_text("InputRouter unavailable; cannot rebind right now.", false)
		return
	if _input_router.is_capturing():
		_input_router.cancel_capture()
	_connect_router_capture_signals()

	_capturing_action = action
	_refresh_all_bindings()
	var label: String = _get_action_display_label(action)
	# Esc and RMB can be chosen for Cancel itself, so there they do not back out.
	var back_out: String = "" if action == "cancel" else " (Esc or RMB cancels)"
	_set_status_text("Rebinding '%s': Press any key / button%s..." % [label, back_out], true)
	_input_router.capture_next_binding_for(action, _on_binding_captured)


func _on_binding_capture_cancelled() -> void:
	_capturing_action = ""
	_refresh_all_bindings()
	_set_status_text("Rebind cancelled — binding unchanged.", false)


func _on_binding_capture_rejected(action: String, binding: Dictionary, conflict_action: String) -> void:
	_capturing_action = ""
	_refresh_all_bindings()
	var config: InputConfig = _get_config()
	var binding_text: String = config.format_binding(binding) if config != null else "?"
	var action_label: String = _get_action_display_label(action)
	if conflict_action == "":
		_set_status_text(
			"Cannot bind '%s' to %s — that input is reserved for pointer controls." % [action_label, binding_text],
			false
		)
		_focus_rebind_button(action)
		return
	var conflict_label: String = _get_action_display_label(conflict_action)
	_set_status_text(
		"Cannot bind '%s' to %s — already assigned to '%s'." % [action_label, binding_text, conflict_label],
		false
	)
	_focus_rebind_button(action)


func _on_binding_captured(action: String, binding: Dictionary) -> void:
	_capturing_action = ""
	_refresh_all_bindings()

	var config: InputConfig = _get_config()
	var label: String = _get_action_display_label(action)
	var formatted: String = config.format_binding(binding) if config != null else "?"
	_set_status_text("Updated '%s' -> %s (saved)." % [label, formatted], true)
	_focus_rebind_button(action)
