class_name PauseControlsMenu
extends UiScreen
## Pause menu during a battle, a short column of commands, and the settings: four pages of
## rows and the key bindings. From the title only the settings open.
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

const PANEL_SIZE: Vector2 = Vector2(920.0, 584.0)
const PAUSE_WIDTH: float = 296.0
## Panel edge to content, the same in every skin, so that the theme picker stays under the
## mouse while it changes the skin. At least the largest frame of the shipped skins.
const INSET_X: int = 60
const INSET_TOP: int = 48
const INSET_BOTTOM: int = 40
## Strip at the right of the settings for the scroll bar, outside the content.
const SCROLL_GUTTER: int = 20
const CONTENT_WIDTH: float = PANEL_SIZE.x - 2.0 * INSET_X
const TITLE_HEIGHT: float = 40.0
const STATUS_HEIGHT: float = 40.0
const TAB_HEIGHT: float = 40.0
## Every value stands in this column between its two arrows.
const VALUE_WIDTH: float = 232.0
const ARROW_WIDTH: float = 40.0
const VOLUME_BAR_WIDTH: float = 160.0
const REBIND_WIDTH: float = 96.0
const BINDING_NAME_WIDTH: float = 240.0
const FOOTER_BUTTON_WIDTH: float = 160.0
## Height of a line of the note about a UI theme, in the skin with the largest caption.
const SKIN_NOTE_LINE: float = 20.0
const PAGE_DISPLAY: int = 0
const PAGE_SOUND: int = 1
const PAGE_GAMEPLAY: int = 2
const PAGE_CONTROLS: int = 3
const PAGE_NAMES: PackedStringArray = ["Display", "Sound", "Gameplay", "Controls"]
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

## The settings are open, either from the title or over the pause menu.
var _in_settings: bool = false
var _page: int = PAGE_DISPLAY

## The panel shown now: the pause column or the settings.
var _panel: PanelContainer = null
var _pause_panel: PanelContainer = null
var _settings_panel: PanelContainer = null
var _title_label: Label = null
var _status_label: Label = null
var _tab_buttons: Array[Button] = []
var _tab_keys: Array[HBoxContainer] = []
var _hint_config: InputConfig = null
var _hint_device: String = InputRouter.DEVICE_KEYBOARD
var _pages: Array[VBoxContainer] = []
var _settings_rows: VBoxContainer = null
var _skin_box: VBoxContainer = null
var _skin_btn: Button = null
var _skin_prev_btn: Button = null
var _skin_next_btn: Button = null
var _skin_name_label: Label = null
var _skin_description_label: Label = null
var _combat_anim_btn: Button = null
var _sfx_mute_btn: Button = null
var _difficulty_btn: Button = null
var _cutscenes_btn: Button = null
var _cutscenes_row: VBoxContainer = null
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
var _settings_btn: Button = null
var _back_btn: Button = null
var _reset_controls_btn: Button = null
var _return_title_btn: Button = null
var _quit_btn: Button = null

var _scroll: RowScroll = null
var _bindings_vbox: VBoxContainer = null

## action -> Label displaying formatted bindings
var _binding_labels: Dictionary = {}
## action -> Label at the right end of its row
var _rebind_labels: Dictionary = {}
## settings row -> Label with its value
var _value_labels: Dictionary = {}
## volume row -> ProgressBar
var _volume_gauges: Dictionary = {}
## volume row -> _VolumeKnob
var _volume_knobs: Dictionary = {}
## settings row -> Callable(step: int) for its arrows
var _steppers: Dictionary = {}
## settings row -> what it does, for the line below the page
var _help_texts: Dictionary = {}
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
			_go_back()


func configure(input_router: InputRouter, in_battle: bool = true) -> void:
	if _input_router != null and _input_router.is_capturing():
		_input_router.cancel_capture()
	_capturing_action = ""
	_input_router = input_router
	_connect_router_capture_signals()
	_in_battle = in_battle
	_in_settings = not in_battle
	_page = PAGE_DISPLAY
	_ensure_ui_built()
	_apply_mode_visibility()
	_refresh_settings_buttons()
	_refresh_all_bindings()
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
		"cancel":
			_go_back()
			return true
		"pause":
			resume_requested.emit()
			return true
		"camera_rot_left", "camera_rot_right":
			if _in_settings:
				_open_page(posmod(_page + (-1 if action == "camera_rot_left" else 1), PAGE_NAMES.size()))
				_focus_control(_tab_buttons[_page])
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
		_scroll.show_row_of(focused)


func _build_ui() -> void:
	UiScreen.remove_children(self)
	_value_labels.clear()
	_volume_gauges.clear()
	_volume_knobs.clear()
	_steppers.clear()
	_help_texts.clear()
	_tab_buttons.clear()
	_pages.clear()

	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = TacticalUiTheme.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_build_pause_panel(center)
	_build_settings_panel(center)

	_refresh_settings_buttons()
	_refresh_skin_picker()


## The commands of a battle, most used first; what ends the session stands apart at the end.
func _build_pause_panel(parent: Container) -> void:
	_pause_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	parent.add_child(_pause_panel)
	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	column.custom_minimum_size.x = PAUSE_WIDTH
	_pause_panel.add_child(column)
	var heading: Label = TacticalUiTheme.label("Pause", TacticalUiTheme.TEXT_TITLE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	column.add_child(TacticalUiTheme.rule())
	_resume_btn = _make_action_button(column, "Resume", _on_resume_pressed)
	_end_turn_btn = _make_action_button(column, "End turn", _on_end_phase_pressed)
	_rollback_btn = _make_action_button(column, "Undo", _on_rollback_pressed)
	column.add_child(TacticalUiTheme.rule())
	_suspend_save_btn = _make_action_button(column, "Save & suspend", _on_suspend_save_pressed)
	_settings_btn = _make_action_button(column, "Settings", _on_settings_pressed)
	column.add_child(TacticalUiTheme.rule())
	_return_title_btn = _make_action_button(column, "Return to title", _on_return_to_title_pressed)
	_quit_btn = _make_action_button(column, "Quit", _on_quit_pressed)


func _build_settings_panel(parent: Container) -> void:
	_settings_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_settings_panel.custom_minimum_size = PANEL_SIZE
	parent.add_child(_settings_panel)
	var frame: Vector4 = TacticalUiTheme.dialog_padding()
	var inset: MarginContainer = TacticalUiTheme.padding(
		maxi(0, INSET_X - int(frame.x)),
		maxi(0, INSET_TOP - int(frame.y)),
		maxi(0, INSET_X - SCROLL_GUTTER - int(frame.z)),
		maxi(0, INSET_BOTTOM - int(frame.w))
	)
	_settings_panel.add_child(inset)
	var content: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	inset.add_child(content)

	var head: VBoxContainer = _add_inset_column(content)
	_title_label = TacticalUiTheme.label("Settings", TacticalUiTheme.TEXT_TITLE)
	_title_label.custom_minimum_size.y = TITLE_HEIGHT
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title_label)
	_build_tabs(head)

	_scroll = RowScroll.new()
	_scroll.follow_focus = true
	content.add_child(_scroll)
	# The rows keep their width whether the bar shows or not.
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var scroll_inset: MarginContainer = TacticalUiTheme.padding(0, 0, SCROLL_GUTTER, 0)
	scroll_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(scroll_inset)
	bar.visibility_changed.connect(_keep_row_width.bind(bar, scroll_inset))
	_settings_rows = TacticalUiTheme.column(0)
	scroll_inset.add_child(_settings_rows)
	_build_pages()

	var foot: VBoxContainer = _add_inset_column(content)
	foot.add_child(TacticalUiTheme.rule())
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	foot.add_child(line)
	_status_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_FACT_NAME)
	_status_label.custom_minimum_size.y = STATUS_HEIGHT
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.max_lines_visible = 2
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(_status_label)
	_reset_controls_btn = _make_action_button(line, "Reset controls", _on_reset_controls_pressed)
	_help_texts[_reset_controls_btn] = "Gives every action its original keys and buttons back."
	_back_btn = _make_action_button(line, "Back", _go_back)
	for btn: Button in [_reset_controls_btn, _back_btn] as Array[Button]:
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size.x = FOOTER_BUTTON_WIDTH


## Everything outside the list ends where its rows end, left of the scroll bar.
func _add_inset_column(parent: Container) -> VBoxContainer:
	var inset: MarginContainer = TacticalUiTheme.padding(0, 0, SCROLL_GUTTER, 0)
	parent.add_child(inset)
	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	inset.add_child(column)
	return column


static func _keep_row_width(bar: VScrollBar, inset: MarginContainer) -> void:
	var taken: int = int(bar.get_combined_minimum_size().x) if bar.visible else 0
	inset.add_theme_constant_override("margin_right", maxi(0, SCROLL_GUTTER - taken))


## The names of the pages over a line; the open one is gold and underlined.
func _build_tabs(parent: Container) -> void:
	var block: VBoxContainer = TacticalUiTheme.column(0)
	parent.add_child(block)
	var tabs: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	block.add_child(tabs)
	_tab_keys = [TacticalUiTheme.row(0), TacticalUiTheme.row(0)]
	tabs.add_child(_tab_keys[0])
	for i: int in range(PAGE_NAMES.size()):
		var tab: Button = TacticalUiTheme.button(PAGE_NAMES[i], TacticalUiTheme.BUTTON_LIST_ROW)
		tab.custom_minimum_size = Vector2(1.0, TAB_HEIGHT)
		tab.pressed.connect(_on_tab_pressed.bind(i))
		tab.focus_entered.connect(_on_control_focused.bind(tab))
		var underline: ColorRect = ColorRect.new()
		underline.name = "Underline"
		underline.color = TacticalUiTheme.GOLD
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		underline.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		underline.offset_top = -float(TacticalUiTheme.STRIPE_WIDTH)
		tab.add_child(underline)
		tabs.add_child(tab)
		_tab_buttons.append(tab)
		_help_texts[tab] = "Changes are saved at once."
	tabs.add_child(_tab_keys[1])
	_refresh_tab_keys()
	block.add_child(TacticalUiTheme.rule())


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_hint_config = config
	_hint_device = active_device
	_ensure_ui_built()
	_refresh_tab_keys()


## The keys that turn the page stand at the ends of the tabs; a mouse needs none.
func _refresh_tab_keys() -> void:
	var actions: Array[String] = ["camera_rot_left", "camera_rot_right"]
	for i: int in range(2):
		UiScreen.remove_children(_tab_keys[i])
		_tab_keys[i].visible = _hint_config != null and _hint_device != InputRouter.DEVICE_MOUSE
		if _tab_keys[i].visible:
			_tab_keys[i].add_child(
				TacticalUiTheme.key_hint(_hint_config.format_action_hint(actions[i], _hint_device), "")
			)


func _make_action_button(parent: Container, label_text: String, handler: Callable) -> Button:
	var btn: Button = TacticalUiTheme.button(label_text)
	# Equal columns whatever the texts; a text that does not fit ends in an ellipsis.
	btn.clip_text = true
	btn.pressed.connect(handler)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	parent.add_child(btn)
	return btn


func _build_pages() -> void:
	for i: int in range(PAGE_NAMES.size()):
		var page: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
		RowScroll.mark_rows(page)
		_settings_rows.add_child(page)
		_pages.append(page)

	_build_skin_picker(_pages[PAGE_DISPLAY])
	_fullscreen_btn = _make_setting_row(
		_pages[PAGE_DISPLAY], "Display", "Fills the screen or stays in a window.", _on_fullscreen_pressed
	)

	var sound: VBoxContainer = _pages[PAGE_SOUND]
	_master_vol_btn = _make_volume_row(
		sound, "Master volume", "The loudness of everything.", _on_master_volume_pressed
	)
	_music_btn = _make_setting_row(sound, "Music", "Turns the music on or off.", _on_music_pressed)
	_music_vol_btn = _make_volume_row(
		sound, "Music volume", "The loudness of the music alone.", _on_music_volume_pressed
	)
	_sfx_mute_btn = _make_setting_row(
		sound, "Sound FX", "Turns blows, steps and menu sounds on or off.", _on_sfx_mute_pressed
	)
	_sfx_vol_btn = _make_volume_row(
		sound, "Sound FX volume", "The loudness of the sound effects alone.", _on_sfx_volume_pressed
	)

	var gameplay: VBoxContainer = _pages[PAGE_GAMEPLAY]
	_difficulty_btn = _make_setting_row(
		gameplay, "Difficulty", "How strong the enemy is. Applies to new battles.",
		_on_difficulty_pressed, _on_difficulty_pressed
	)
	_combat_anim_btn = _make_setting_row(
		gameplay, "Combat animations", "Off shows the result of a fight at once on the map.", _on_combat_anim_pressed
	)
	_anim_speed_btn = _make_setting_row(
		gameplay, "Animation speed", "How fast units move and fight.",
		_on_animation_speed_pressed, _on_animation_speed_pressed
	)
	_cutscenes_row = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	RowScroll.mark_rows(_cutscenes_row)
	gameplay.add_child(_cutscenes_row)
	_cutscenes_btn = _make_setting_row(
		_cutscenes_row, "Cutscenes", "Story scenes before and after a battle.", _on_cutscenes_pressed
	)
	_skip_seen_btn = _make_setting_row(
		_cutscenes_row, "Skip seen cutscenes", "Leaves out the scenes you have already watched.",
		_on_skip_seen_cutscenes_pressed
	)
	_build_binding_rows(_pages[PAGE_CONTROLS])


## A setting: its name, and "< value >" in the column that all settings share. on_step gets
## -1 or 1 from the arrows; without it both do what pressing the row does.
func _make_setting_row(
	parent: Container, setting_name: String, help: String, handler: Callable, on_step: Callable = Callable()
) -> Button:
	var setting: TacticalUiTheme.ListRow = _make_row(parent, handler)
	_help_texts[setting] = help
	_steppers[setting] = on_step if on_step.is_valid() else func(_step: int) -> void: handler.call()
	setting.add_cell(setting_name)
	var cells: Node = setting.get_child(0)
	var arrows: Array[Button] = [_make_arrow(setting, -1), _make_arrow(setting, 1)]
	setting.draw.connect(_paint_arrows.bind(setting, arrows))
	cells.add_child(arrows[0])
	var value: Label = setting.add_cell(
		"", VALUE_WIDTH, TacticalUiTheme.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER
	)
	_value_labels[setting] = value
	cells.add_child(arrows[1])
	(cells as HBoxContainer).add_theme_constant_override("separation", 0)
	return setting


## The same with a bar in front of the number, which the mouse can click and pull.
func _make_volume_row(parent: Container, setting_name: String, help: String, handler: Callable) -> Button:
	var setting: Button = _make_setting_row(parent, setting_name, help, handler)
	_steppers[setting] = _step_volume.bind(setting)
	var value: Label = _value_labels[setting] as Label
	value.theme_type_variation = TacticalUiTheme.TEXT_NUMERIC_STRONG
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = VALUE_WIDTH - VOLUME_BAR_WIDTH - 2.0 * TacticalUiTheme.SPACE_S
	var knob: _VolumeKnob = _VolumeKnob.new()
	knob.custom_minimum_size.x = VOLUME_BAR_WIDTH + 2.0 * TacticalUiTheme.SPACE_S
	knob.picked.connect(func(volume: float) -> void:
		_focus_control(setting)
		_change_volume(setting, volume)
	)
	var cells: Node = value.get_parent()
	cells.add_child(knob)
	cells.move_child(knob, value.get_index())
	_volume_gauges[setting] = knob.gauge
	_volume_knobs[setting] = knob
	return setting


func _make_row(parent: Container, handler: Callable) -> TacticalUiTheme.ListRow:
	var made: TacticalUiTheme.ListRow = TacticalUiTheme.list_row()
	made.pressed.connect(handler)
	made.focus_entered.connect(_on_control_focused.bind(made))
	parent.add_child(made)
	return made


## The theme's row, and under it a line about the theme. The row takes the focus, the arrows
## only the mouse.
func _build_skin_picker(parent: Container) -> void:
	_skin_box = TacticalUiTheme.column(0)
	parent.add_child(_skin_box)
	_skin_btn = _make_setting_row(
		_skin_box, "UI theme", "The look of every panel. It changes at once.",
		_step_ui_skin.bind(1), _step_ui_skin
	)
	_skin_name_label = _value_labels[_skin_btn] as Label
	var arrows: Array[Node] = _skin_btn.find_children("*", "Button", true, false)
	_skin_prev_btn = arrows[0] as Button
	_skin_next_btn = arrows[1] as Button

	var pad: Vector4 = TacticalUiTheme.box_padding("row")
	var note_inset: MarginContainer = TacticalUiTheme.padding(
		int(pad.x), TacticalUiTheme.SPACE_XS, int(pad.z), TacticalUiTheme.SPACE_S
	)
	_skin_box.add_child(note_inset)
	_skin_description_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	# Two lines for every theme, so that the rows below stay where they are.
	_skin_description_label.custom_minimum_size.y = 2.0 * SKIN_NOTE_LINE
	note_inset.add_child(_skin_description_label)


func _make_arrow(setting: Button, step: int) -> Button:
	var arrow: Button = Button.new()
	TacticalUiTheme.style_button(arrow, TacticalUiTheme.BUTTON_BARE)
	arrow.name = "Previous" if step < 0 else "Next"
	arrow.custom_minimum_size = Vector2(ARROW_WIDTH, TacticalUiTheme.BUTTON_HEIGHT)
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.icon = TacticalUiTheme.picture("arrow_left" if step < 0 else "arrow_right")
	arrow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if arrow.icon == null:
		arrow.text = "◀" if step < 0 else "▶"
	# White, because _paint_arrows() tints the whole button like the texts beside it.
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		arrow.add_theme_color_override(state, Color.WHITE)
	arrow.pressed.connect(_step_setting.bind(setting, step))
	return arrow


static func _paint_arrows(setting: Button, arrows: Array[Button]) -> void:
	var tint: Color = TacticalUiTheme.ON_BONE if setting.has_focus(true) else TacticalUiTheme.BONE_DIM
	for arrow: Button in arrows:
		if arrow.modulate != tint:
			arrow.modulate = tint


func _step_setting(setting: Button, step: int) -> void:
	_focus_control(setting)
	(_steppers[setting] as Callable).call(step)


func _refresh_skin_picker() -> void:
	_skin_box.visible = not _skin_ids.is_empty()
	if _skin_ids.is_empty():
		return
	var skin: Dictionary = _registry.get_ui_skin(get_ui_skin_id())
	_skin_name_label.text = String(skin.get("name", get_ui_skin_id()))
	_skin_description_label.text = String(skin.get("description", ""))


## Shows the next or previous skin at once on the whole interface, this menu included.
func _step_ui_skin(step: int) -> void:
	if _skin_ids.is_empty():
		return
	_focus_control(_skin_btn)
	_skin_index = posmod(_skin_index + step, _skin_ids.size())
	var skin: Dictionary = _registry.get_ui_skin(get_ui_skin_id())
	_status_text = "UI theme set to %s, %d of %d." % [
		String(skin.get("name", get_ui_skin_id())), _skin_index + 1, _skin_ids.size(),
	]
	_status_highlight = true
	TacticalUiTheme.apply_skin(skin)
	ui_skin_changed.emit(get_ui_skin_id())


func _refresh_settings_buttons() -> void:
	_show_value(_combat_anim_btn, "On" if _combat_animations_enabled else "Off")
	_show_value(_sfx_mute_btn, "Off" if _sfx_muted else "On")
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
	(_volume_knobs[setting] as _VolumeKnob).queue_redraw()


## Name, keys and "Rebind" in columns of their own.
func _build_binding_rows(parent: Container) -> void:
	_binding_labels.clear()
	_rebind_labels.clear()
	_rebind_buttons.clear()
	_bindings_vbox = parent as VBoxContainer
	for action: String in InputConfig.ALL_ACTIONS:
		var binding_row: TacticalUiTheme.ListRow = _make_row(parent, _on_rebind_pressed.bind(action))
		_help_texts[binding_row] = "Press to give this action another key or button."
		binding_row.add_cell(_get_action_display_label(action), BINDING_NAME_WIDTH)
		_binding_labels[action] = binding_row.add_cell("", 0.0, TacticalUiTheme.TEXT_STRONG)
		_rebind_labels[action] = binding_row.add_cell(
			"Rebind", REBIND_WIDTH, TacticalUiTheme.TEXT_CAPTION, HORIZONTAL_ALIGNMENT_RIGHT
		)
		_rebind_buttons[action] = binding_row


## Shows the pause column or the settings with their open page.
func _apply_mode_visibility() -> void:
	if not _ui_built:
		return
	_pause_panel.visible = not _in_settings
	_settings_panel.visible = _in_settings
	_panel = _settings_panel if _in_settings else _pause_panel
	for i: int in range(_pages.size()):
		_pages[i].visible = i == _page
		(_tab_buttons[i].get_node("Underline") as Control).visible = i == _page
		var tint: Color = TacticalUiTheme.GOLD if i == _page else TacticalUiTheme.BONE_DIM
		_tab_buttons[i].add_theme_color_override("font_color", tint)
		_tab_buttons[i].add_theme_color_override("font_hover_color", tint)
	_reset_controls_btn.visible = _page == PAGE_CONTROLS
	_rebuild_focus_ring()


func _open_page(page: int) -> void:
	if page == _page:
		return
	if _is_capturing():
		_cancel_active_capture()
	_page = page
	_scroll.scroll_vertical = 0
	_apply_mode_visibility()


func _open_settings(shown: bool) -> void:
	if _is_capturing():
		_cancel_active_capture()
	_in_settings = shown
	_apply_mode_visibility()


## From the settings back to the pause column, or out of the menu.
func _go_back() -> void:
	if _in_settings and _in_battle:
		_open_settings(false)
		_focus_control(_settings_btn)
	else:
		resume_requested.emit()


func _on_settings_pressed() -> void:
	_open_settings(true)
	_focus_control(_tab_buttons[_page])


func _on_tab_pressed(page: int) -> void:
	if page != _page:
		_open_page(page)
		_focus_control(_tab_buttons[page])
	else:
		_focus_first_row()


func _focus_first_row() -> void:
	var rows: Array = _build_navigation_rows()
	if rows.size() > 1:
		_focus_control(rows[1][0] as Control)


## All stops of the focus: the pause column, then the settings page by page.
func _rebuild_focus_ring() -> void:
	_focus_ring.clear()
	for btn: Button in _pause_buttons() + _tab_buttons:
		_focus_ring.append(btn)
	for page: int in range(PAGE_NAMES.size()):
		for row: Button in _page_rows(page):
			_focus_ring.append(row)
	_focus_ring.append(_reset_controls_btn)
	_focus_ring.append(_back_btn)


func _pause_buttons() -> Array[Button]:
	return [
		_resume_btn, _end_turn_btn, _rollback_btn, _suspend_save_btn, _settings_btn, _return_title_btn, _quit_btn,
	]


## The rows of a page from top to bottom.
func _page_rows(page: int) -> Array[Button]:
	var rows: Array[Button] = []
	match page:
		PAGE_DISPLAY:
			if not _skin_ids.is_empty():
				rows.append(_skin_btn)
			rows.append(_fullscreen_btn)
		PAGE_SOUND:
			rows = [_master_vol_btn, _music_btn, _music_vol_btn, _sfx_mute_btn, _sfx_vol_btn]
		PAGE_GAMEPLAY:
			rows = [_difficulty_btn, _combat_anim_btn, _anim_speed_btn, _cutscenes_btn, _skip_seen_btn]
		PAGE_CONTROLS:
			for action: String in InputConfig.ALL_ACTIONS:
				rows.append(_rebind_buttons[action] as Button)
	return rows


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
			lbl.text = "Press a key or button…"
			state_lbl.text = "Listening…"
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
	var target: Button = _tab_buttons[_page] if _in_settings else _resume_btn
	_last_focused = target
	_set_status_text(String(_help_texts.get(target, "")), false)
	if target.is_inside_tree():
		UiScreen.focus_deferred(target)


func _get_current_focus() -> Control:
	for ctrl: Control in _focus_ring:
		if ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	if _last_focused != null and _focus_ring.has(_last_focused):
		return _last_focused
	return _tab_buttons[_page] if _in_settings else _resume_btn


## What can be reached now, as lines from top to bottom.
func _build_navigation_rows() -> Array:
	var rows: Array = []
	if not _in_settings:
		for btn: Button in _pause_buttons():
			rows.append([btn])
		return rows
	rows.append(_tab_buttons.duplicate())
	for row: Button in _page_rows(_page):
		rows.append([row])
	rows.append([_reset_controls_btn, _back_btn] if _page == PAGE_CONTROLS else [_back_btn])
	return rows


func _find_control_in_rows(rows: Array, ctrl: Control) -> Vector2i:
	for row_idx: int in range(rows.size()):
		var row: Array = rows[row_idx]
		for col_idx: int in range(row.size()):
			if row[col_idx] as Control == ctrl:
				return Vector2i(col_idx, row_idx)
	return Vector2i(-1, -1)


## Changes the value of a setting, or moves to the tab or button beside this one.
func _move_focus_horizontal(step: int) -> void:
	var current: Control = _get_current_focus()
	if _steppers.has(current):
		(_steppers[current] as Callable).call(step)
		return
	var tab: int = _tab_buttons.find(current as Button)
	if tab >= 0:
		_open_page(posmod(tab + step, _tab_buttons.size()))
		_focus_control(_tab_buttons[_page])
		return
	var rows: Array = _build_navigation_rows()
	var loc: Vector2i = _find_control_in_rows(rows, current)
	if loc.y < 0:
		_focus_control(rows[0][0] as Control)
		return
	var row: Array = rows[loc.y]
	_focus_control(row[posmod(loc.x + step, row.size())] as Control)


func _move_focus_vertical(step: int) -> void:
	var rows: Array = _build_navigation_rows()
	var loc: Vector2i = _find_control_in_rows(rows, _get_current_focus())
	if loc.y < 0:
		_focus_control(rows[0][0] as Control)
		return
	var target_row: Array = rows[posmod(loc.y + step, rows.size())]
	# To the tabs always means to the open one; from the list to Back, not to Reset.
	var target: Control = target_row[-1] as Control
	if target_row.size() == _tab_buttons.size():
		target = _tab_buttons[_page]
	_focus_control(target)


## Opens the settings, the pause column or the page that holds the control.
func _show_place_of(target: Control) -> void:
	var is_setting: bool = _settings_panel.is_ancestor_of(target)
	if is_setting != _in_settings:
		_open_settings(is_setting)
	for page: int in range(_pages.size()):
		if _pages[page].is_ancestor_of(target):
			_open_page(page)
	if target == _reset_controls_btn:
		_open_page(PAGE_CONTROLS)


## Opens the page of the control first if it is on another one.
func _focus_control(target: Control) -> void:
	if target == null:
		return
	_show_place_of(target)
	_on_control_focused(target)
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


func _activate_focused() -> void:
	var target: Control = _get_current_focus()
	if target is Button:
		var btn: Button = target as Button
		if not btn.disabled:
			btn.pressed.emit()


## Another row: the line below the page says what it does. The same row again, after the menu
## was built anew for another skin, leaves the line as it is.
func _on_control_focused(ctrl: Control) -> void:
	if ctrl == _last_focused:
		return
	_last_focused = ctrl
	if not _is_capturing():
		_set_status_text(String(_help_texts.get(ctrl, "")), false)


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
	_set_status_text("All controls are back to their defaults.", true)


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


func _on_difficulty_pressed(step: int = 1) -> void:
	var idx: int = DIFFICULTY_IDS.find(_difficulty_id)
	var next_idx: int = posmod(idx + step, DIFFICULTY_IDS.size()) if idx >= 0 else 1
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


func _on_animation_speed_pressed(step: int = 1) -> void:
	var idx: int = 0
	var best_dist: float = INF
	for i: int in range(ANIMATION_SPEED_STEPS.size()):
		var d: float = absf(float(ANIMATION_SPEED_STEPS[i]) - _animation_speed)
		if d < best_dist - 0.00001:
			best_dist = d
			idx = i
	var next_idx: int = posmod(idx + step, ANIMATION_SPEED_STEPS.size())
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


## Pressing a volume row goes round the steps; its arrows and its bar set the volume.
func _on_master_volume_pressed() -> void:
	_change_volume(_master_vol_btn, _cycle_volume_step(_master_volume))


func _on_music_volume_pressed() -> void:
	_change_volume(_music_vol_btn, _cycle_volume_step(_music_volume))


func _on_sfx_volume_pressed() -> void:
	_change_volume(_sfx_vol_btn, _cycle_volume_step(_sfx_volume))


func _step_volume(step: int, setting: Button) -> void:
	var current: float = (_volume_gauges[setting] as ProgressBar).value
	# The steps go from loud to quiet.
	var idx: int = VOLUME_STEPS.find(_nearest_volume_step(current))
	_change_volume(setting, float(VOLUME_STEPS[clampi(idx - step, 0, VOLUME_STEPS.size() - 1)]))


func _change_volume(setting: Button, volume: float) -> void:
	var chosen: float = _nearest_volume_step(volume)
	if is_equal_approx(chosen, (_volume_gauges[setting] as ProgressBar).value):
		return
	var setting_name: String = "Master volume"
	if setting == _master_vol_btn:
		_master_volume = chosen
	elif setting == _music_vol_btn:
		_music_volume = chosen
		setting_name = "Music volume"
	else:
		_sfx_volume = chosen
		setting_name = "Sound FX volume"
	_refresh_settings_buttons()
	if setting == _master_vol_btn:
		master_volume_changed.emit(chosen)
	elif setting == _music_vol_btn:
		music_volume_changed.emit(chosen)
	else:
		sfx_volume_changed.emit(chosen)
	_set_status_text("%s set to %s." % [setting_name, _format_volume_percent(chosen)], true)


func _on_fullscreen_pressed() -> void:
	_fullscreen_enabled = not _fullscreen_enabled
	_refresh_settings_buttons()
	fullscreen_toggled.emit(_fullscreen_enabled)
	_set_status_text(
		"Display set to fullscreen." if _fullscreen_enabled else "Display set to windowed.",
		true
	)


func _cancel_active_capture() -> void:
	if _input_router != null and _input_router.is_capturing():
		_input_router.cancel_capture()
	_capturing_action = ""
	_refresh_all_bindings()
	_set_status_text("Rebind cancelled, nothing changed.", false)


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
	# Esc and the right button can be chosen for Cancel itself, so there they do not back out.
	var back_out: String = "" if action == "cancel" else " (Esc or right click cancels)"
	_set_status_text("Rebinding %s: press a key or button%s." % [label, back_out], true)
	_input_router.capture_next_binding_for(action, _on_binding_captured)


func _on_binding_capture_cancelled() -> void:
	_capturing_action = ""
	_refresh_all_bindings()
	_set_status_text("Rebind cancelled, nothing changed.", false)


func _on_binding_capture_rejected(action: String, binding: Dictionary, conflict_action: String) -> void:
	_capturing_action = ""
	_refresh_all_bindings()
	var config: InputConfig = _get_config()
	var binding_text: String = config.format_binding(binding) if config != null else "?"
	var action_label: String = _get_action_display_label(action)
	if conflict_action == "":
		_set_status_text(
			"%s cannot be on %s: that button is reserved for the pointer." % [action_label, binding_text],
			false
		)
		_focus_rebind_button(action)
		return
	var conflict_label: String = _get_action_display_label(conflict_action)
	_set_status_text(
		"%s cannot be on %s: already used for %s." % [action_label, binding_text, conflict_label],
		false
	)
	_focus_rebind_button(action)


func _on_binding_captured(action: String, binding: Dictionary) -> void:
	_capturing_action = ""
	_refresh_all_bindings()

	var config: InputConfig = _get_config()
	var label: String = _get_action_display_label(action)
	var formatted: String = config.format_binding(binding) if config != null else "?"
	_set_status_text("Updated: %s is now on %s." % [label, formatted], true)
	_focus_rebind_button(action)


## A volume as a bar with a grip on it. A click or a pull says which volume was picked.
class _VolumeKnob extends MarginContainer:
	signal picked(volume: float)

	const GRIP: Vector2 = Vector2(10.0, 16.0)
	var gauge: ProgressBar = null
	var _grip: Control = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_theme_constant_override("margin_left", TacticalUiTheme.SPACE_S)
		add_theme_constant_override("margin_right", TacticalUiTheme.SPACE_S)
		gauge = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S, TacticalUiTheme.XP)
		gauge.max_value = 1.0
		gauge.step = 0.0
		add_child(gauge)
		_grip = Control.new()
		_grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grip.draw.connect(_draw_grip)
		add_child(_grip)
		draw.connect(_grip.queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		var button: InputEventMouseButton = event as InputEventMouseButton
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var is_click: bool = button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed
		var is_pull: bool = motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT != 0
		if is_click or is_pull:
			accept_event()
			var spot: float = button.position.x if is_click else motion.position.x
			picked.emit(clampf((spot - gauge.position.x) / maxf(1.0, gauge.size.x), 0.0, 1.0))

	func _draw_grip() -> void:
		var unit: float = 2.0 if TacticalUiTheme.is_pixel_skin() else 1.0
		var place: Vector2 = Vector2(
			gauge.position.x - _grip.position.x + gauge.size.x * gauge.value - GRIP.x * 0.5,
			(_grip.size.y - GRIP.y) * 0.5
		).snapped(Vector2(unit, unit))
		var shape: Rect2 = Rect2(place, GRIP)
		_grip.draw_rect(shape.grow(unit), Color(0.05, 0.04, 0.06))
		_grip.draw_rect(shape, TacticalUiTheme.GOLD)
		_grip.draw_rect(shape.grow(-2.0 * unit), TacticalUiTheme.GOLD.lightened(0.35))
