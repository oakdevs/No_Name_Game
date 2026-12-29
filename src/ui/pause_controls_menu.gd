class_name PauseControlsMenu
extends UiScreen
## Stack-managed Pause & Controls Remapping screen styled with TacticalUiTheme.
## Emits high-level intent signals only; interacts with InputRouter for control remapping.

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

const PANEL_MIN_SIZE: Vector2 = Vector2(780.0, 600.0)
const LIST_MIN_HEIGHT: float = 240.0
const SETTINGS_BUTTON_MIN_WIDTH: float = 200.0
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
const AV_SETTINGS_BUTTONS_PER_ROW: int = 4
const SETTINGS_BUTTONS_PER_ROW: int = 3
const DEFAULT_DIFFICULTY_ID: String = "normal"
const COLOR_TOGGLE_ON_BG: Color = Color("#122b20")
const COLOR_TOGGLE_ON_BORDER: Color = Color("#2ecc71")
const COLOR_TOGGLE_ON_TEXT: Color = Color("#6ee7b7")
const COLOR_TOGGLE_OFF_BG: Color = Color("#161c28")
const COLOR_TOGGLE_OFF_BORDER: Color = Color("#475569")
const COLOR_TOGGLE_OFF_TEXT: Color = Color("#94a3b8")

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

var _panel: PanelContainer = null
var _title_label: Label = null
var _status_label: Label = null
var _battle_actions_row: HBoxContainer = null
var _system_actions_row: HBoxContainer = null
var _settings_panel: PanelContainer = null
var _settings_flow: HFlowContainer = null
var _av_settings_flow: HFlowContainer = null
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
## action -> Button triggering capture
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

	# Translucent backdrop scrim
	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.05, 0.09, 0.74)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = PANEL_MIN_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	center.add_child(_panel)

	var outer_margin: MarginContainer = MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 14)
	outer_margin.add_theme_constant_override("margin_right", 14)
	outer_margin.add_theme_constant_override("margin_top", 10)
	outer_margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(outer_margin)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 10)
	outer_margin.add_child(main_vbox)

	# Header
	_title_label = Label.new()
	_title_label.text = "PAUSE & CONTROLS"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	main_vbox.add_child(_title_label)

	# Top action buttons (Battle Actions row + System Actions row)
	var actions_vbox: VBoxContainer = VBoxContainer.new()
	actions_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_vbox.add_theme_constant_override("separation", 8)
	main_vbox.add_child(actions_vbox)

	_battle_actions_row = HBoxContainer.new()
	_battle_actions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_battle_actions_row.add_theme_constant_override("separation", 10)
	actions_vbox.add_child(_battle_actions_row)

	_system_actions_row = HBoxContainer.new()
	_system_actions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_system_actions_row.add_theme_constant_override("separation", 10)
	actions_vbox.add_child(_system_actions_row)

	_resume_btn = _make_top_button(_battle_actions_row, "Resume", _on_resume_pressed)
	_end_turn_btn = _make_top_button(_battle_actions_row, "End Turn", _on_end_phase_pressed)
	_rollback_btn = _make_top_button(_battle_actions_row, "Rollback / Undo", _on_rollback_pressed)
	_suspend_save_btn = _make_top_button(_battle_actions_row, "Save & Suspend", _on_suspend_save_pressed)
	_suspend_save_btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_suspend_save_btn.add_theme_color_override("font_hover_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_suspend_save_btn.add_theme_color_override("font_focus_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)

	_reset_controls_btn = _make_top_button(_system_actions_row, "Reset Controls to Defaults", _on_reset_controls_pressed)
	_return_title_btn = _make_top_button(_system_actions_row, "Return to Title", _on_return_to_title_pressed)
	_quit_btn = _make_top_button(_system_actions_row, "Quit", _on_quit_pressed)

	# Gameplay Settings strip (visible in both Title Screen and Pause Menu)
	_settings_panel = PanelContainer.new()
	_settings_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var settings_style: StyleBoxFlat = StyleBoxFlat.new()
	settings_style.bg_color = Color(0.08, 0.11, 0.17, 0.90)
	settings_style.border_color = Color(0.79, 0.64, 0.29, 0.40)
	settings_style.set_border_width_all(1)
	settings_style.set_corner_radius_all(4)
	settings_style.content_margin_left = 12.0
	settings_style.content_margin_right = 12.0
	settings_style.content_margin_top = 7.0
	settings_style.content_margin_bottom = 7.0
	_settings_panel.add_theme_stylebox_override("panel", settings_style)
	main_vbox.add_child(_settings_panel)

	var settings_vbox: VBoxContainer = VBoxContainer.new()
	settings_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_vbox.add_theme_constant_override("separation", 6)
	_settings_panel.add_child(settings_vbox)

	var settings_heading_row: HBoxContainer = HBoxContainer.new()
	settings_heading_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_vbox.add_child(settings_heading_row)

	var settings_heading: Label = Label.new()
	settings_heading.text = "GAMEPLAY SETTINGS"
	settings_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	settings_heading.add_theme_font_size_override("font_size", 13)
	settings_heading.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	settings_heading_row.add_child(settings_heading)

	var settings_auto_label: Label = Label.new()
	settings_auto_label.text = "Auto-saved"
	settings_auto_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	settings_auto_label.add_theme_font_size_override("font_size", 11)
	settings_auto_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	settings_heading_row.add_child(settings_auto_label)

	_settings_flow = HFlowContainer.new()
	_settings_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_flow.add_theme_constant_override("h_separation", 8)
	_settings_flow.add_theme_constant_override("v_separation", 6)
	settings_vbox.add_child(_settings_flow)

	_combat_anim_btn = _make_toggle_button("Combat Animations: ON", _on_combat_anim_pressed)
	_sfx_mute_btn = _make_toggle_button("Sound FX: ON", _on_sfx_mute_pressed)
	_difficulty_btn = _make_toggle_button("Difficulty: Normal", _on_difficulty_pressed)
	_cutscenes_btn = _make_toggle_button("Cutscenes: ON", _on_cutscenes_pressed)
	_music_btn = _make_toggle_button("Music: ON", _on_music_pressed)
	_anim_speed_btn = _make_toggle_button("Animation Speed: 1.0x", _on_animation_speed_pressed)
	_skip_seen_btn = _make_compact_setting_button("Skip Seen: OFF", _on_skip_seen_cutscenes_pressed)
	_skip_seen_btn.custom_minimum_size = Vector2(150.0, 34.0)
	_cutscenes_row = HBoxContainer.new()
	_cutscenes_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cutscenes_row.add_theme_constant_override("separation", 8)
	_cutscenes_row.add_child(_cutscenes_btn)
	_cutscenes_row.add_child(_skip_seen_btn)
	for settings_btn: Button in [
		_combat_anim_btn,
		_sfx_mute_btn,
		_difficulty_btn,
	]:
		_settings_flow.add_child(settings_btn)
	_settings_flow.add_child(_cutscenes_row)
	for settings_btn: Button in [
		_music_btn,
		_anim_speed_btn,
	]:
		_settings_flow.add_child(settings_btn)

	# Compact Audio & Display strip (kept in its own flow so existing layout stays intact)
	_av_settings_flow = HFlowContainer.new()
	_av_settings_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_av_settings_flow.add_theme_constant_override("h_separation", 8)
	_av_settings_flow.add_theme_constant_override("v_separation", 6)
	settings_vbox.add_child(_av_settings_flow)

	_master_vol_btn = _make_compact_setting_button("Master: 100%", _on_master_volume_pressed)
	_music_vol_btn = _make_compact_setting_button("Music Vol: 100%", _on_music_volume_pressed)
	_sfx_vol_btn = _make_compact_setting_button("SFX Vol: 100%", _on_sfx_volume_pressed)
	_fullscreen_btn = _make_compact_setting_button("Display: Windowed", _on_fullscreen_pressed)
	for av_btn: Button in [_master_vol_btn, _music_vol_btn, _sfx_vol_btn, _fullscreen_btn]:
		_av_settings_flow.add_child(av_btn)

	main_vbox.add_child(HSeparator.new())

	# Controls remapping section header
	var controls_header_row: HBoxContainer = HBoxContainer.new()
	controls_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(controls_header_row)

	var controls_heading: Label = Label.new()
	controls_heading.text = "CONTROLS REMAPPING"
	controls_heading.add_theme_font_size_override("font_size", 14)
	controls_heading.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	controls_header_row.add_child(controls_heading)

	var header_spacer: Control = Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_header_row.add_child(header_spacer)

	var controls_sub: Label = Label.new()
	controls_sub.text = "Keyboard  •  Mouse  •  Gamepad  (Auto-saved)"
	controls_sub.add_theme_font_size_override("font_size", 12)
	controls_sub.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	controls_header_row.add_child(controls_sub)

	# Status prompt bar
	_status_label = Label.new()
	_status_label.text = "Select an action or click [Rebind] to customize controls."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	main_vbox.add_child(_status_label)

	# Scrollable bindings list
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0.0, LIST_MIN_HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	main_vbox.add_child(_scroll)

	_bindings_vbox = VBoxContainer.new()
	_bindings_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bindings_vbox.add_theme_constant_override("separation", 5)
	_scroll.add_child(_bindings_vbox)

	_build_binding_rows()
	_refresh_settings_buttons()


func _make_toggle_button(label_text: String, handler: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(SETTINGS_BUTTON_MIN_WIDTH, 34.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	btn.pressed.connect(handler)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	return btn


func _make_compact_setting_button(label_text: String, handler: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(166.0, 30.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 12)
	btn.pressed.connect(handler)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	return btn


func _refresh_settings_buttons() -> void:
	if _combat_anim_btn != null:
		_combat_anim_btn.text = "Combat Animations: ON" if _combat_animations_enabled else "Combat Animations: OFF"
		_apply_toggle_button_style(_combat_anim_btn, _combat_animations_enabled)
	if _sfx_mute_btn != null:
		var sfx_on: bool = not _sfx_muted
		_sfx_mute_btn.text = "Sound FX: ON" if sfx_on else "Sound FX: MUTED"
		_apply_toggle_button_style(_sfx_mute_btn, sfx_on)
	if _difficulty_btn != null:
		_difficulty_btn.text = "Difficulty: %s" % _difficulty_display_name(_difficulty_id)
		_apply_choice_button_style(_difficulty_btn)
	if _cutscenes_btn != null:
		_cutscenes_btn.text = "Cutscenes: ON" if _cutscenes_enabled else "Cutscenes: OFF"
		_apply_toggle_button_style(_cutscenes_btn, _cutscenes_enabled)
	if _skip_seen_btn != null:
		_skip_seen_btn.text = "Skip Seen: ON" if _skip_seen_cutscenes else "Skip Seen: OFF"
		_apply_toggle_button_style(_skip_seen_btn, _skip_seen_cutscenes)
	if _music_btn != null:
		_music_btn.text = "Music: ON" if _music_enabled else "Music: OFF"
		_apply_toggle_button_style(_music_btn, _music_enabled)
	if _anim_speed_btn != null:
		_anim_speed_btn.text = "Animation Speed: %s" % _format_animation_speed(_animation_speed)
		_apply_choice_button_style(_anim_speed_btn)
	if _master_vol_btn != null:
		_master_vol_btn.text = "Master: %s" % _format_volume_percent(_master_volume)
		_apply_choice_button_style(_master_vol_btn)
	if _music_vol_btn != null:
		_music_vol_btn.text = "Music Vol: %s" % _format_volume_percent(_music_volume)
		_apply_choice_button_style(_music_vol_btn)
	if _sfx_vol_btn != null:
		_sfx_vol_btn.text = "SFX Vol: %s" % _format_volume_percent(_sfx_volume)
		_apply_choice_button_style(_sfx_vol_btn)
	if _fullscreen_btn != null:
		_fullscreen_btn.text = "Display: Fullscreen" if _fullscreen_enabled else "Display: Windowed"
		_apply_toggle_button_style(_fullscreen_btn, _fullscreen_enabled)


func _apply_choice_button_style(btn: Button) -> void:
	var normal_box: StyleBoxFlat = StyleBoxFlat.new()
	normal_box.bg_color = Color("#162033")
	normal_box.border_color = TacticalUiTheme.COLOR_BORDER_BRONZE
	normal_box.set_border_width_all(1)
	normal_box.set_corner_radius_all(3)
	normal_box.content_margin_left = 12.0
	normal_box.content_margin_right = 12.0
	normal_box.content_margin_top = 5.0
	normal_box.content_margin_bottom = 5.0

	var hover_box: StyleBoxFlat = normal_box.duplicate() as StyleBoxFlat
	hover_box.bg_color = Color("#223150")
	hover_box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD

	var pressed_box: StyleBoxFlat = normal_box.duplicate() as StyleBoxFlat
	pressed_box.bg_color = Color("#101827")
	pressed_box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", hover_box)
	btn.add_theme_stylebox_override("pressed", pressed_box)
	btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	btn.add_theme_color_override("font_hover_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	btn.add_theme_color_override("font_focus_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", TacticalUiTheme.COLOR_ACCENT_GOLD)


func _apply_toggle_button_style(btn: Button, is_on: bool) -> void:
	var bg_col: Color = COLOR_TOGGLE_ON_BG if is_on else COLOR_TOGGLE_OFF_BG
	var border_col: Color = COLOR_TOGGLE_ON_BORDER if is_on else COLOR_TOGGLE_OFF_BORDER
	var text_col: Color = COLOR_TOGGLE_ON_TEXT if is_on else COLOR_TOGGLE_OFF_TEXT

	var normal_box: StyleBoxFlat = StyleBoxFlat.new()
	normal_box.bg_color = bg_col
	normal_box.border_color = border_col
	normal_box.set_border_width_all(1)
	normal_box.set_corner_radius_all(3)
	normal_box.content_margin_left = 12.0
	normal_box.content_margin_right = 12.0
	normal_box.content_margin_top = 5.0
	normal_box.content_margin_bottom = 5.0

	var hover_box: StyleBoxFlat = normal_box.duplicate() as StyleBoxFlat
	hover_box.bg_color = bg_col.lightened(0.10)
	hover_box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD

	var pressed_box: StyleBoxFlat = normal_box.duplicate() as StyleBoxFlat
	pressed_box.bg_color = bg_col.darkened(0.12)
	pressed_box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", hover_box)
	btn.add_theme_stylebox_override("pressed", pressed_box)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	btn.add_theme_color_override("font_focus_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)


func _make_top_button(row: HBoxContainer, label_text: String, handler: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(150.0, 38.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 14)
	btn.pressed.connect(handler)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	row.add_child(btn)
	return btn


func _build_binding_rows() -> void:
	_binding_labels.clear()
	_rebind_buttons.clear()

	for idx: int in range(InputConfig.ALL_ACTIONS.size()):
		var action: String = InputConfig.ALL_ACTIONS[idx]

		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_style: StyleBoxFlat = StyleBoxFlat.new()
		row_style.bg_color = Color(0.11, 0.14, 0.21, 0.82) if (idx % 2 == 0) else Color(0.08, 0.11, 0.17, 0.72)
		row_style.border_color = Color(0.79, 0.64, 0.29, 0.22)
		row_style.set_border_width_all(1)
		row_style.set_corner_radius_all(3)
		row_style.content_margin_left = 12.0
		row_style.content_margin_right = 10.0
		row_style.content_margin_top = 5.0
		row_style.content_margin_bottom = 5.0
		row_panel.add_theme_stylebox_override("panel", row_style)
		_bindings_vbox.add_child(row_panel)

		var row_hbox: HBoxContainer = HBoxContainer.new()
		row_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_hbox.add_theme_constant_override("separation", 10)
		row_panel.add_child(row_hbox)

		var action_label: Label = Label.new()
		action_label.text = _get_action_display_label(action)
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		action_label.add_theme_font_size_override("font_size", 14)
		action_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		row_hbox.add_child(action_label)

		# Current binding badge
		var badge_panel: PanelContainer = PanelContainer.new()
		badge_panel.custom_minimum_size = Vector2(270.0, 28.0)
		badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var badge_style: StyleBoxFlat = StyleBoxFlat.new()
		badge_style.bg_color = Color(0.05, 0.07, 0.12, 0.92)
		badge_style.border_color = Color(0.79, 0.64, 0.29, 0.5)
		badge_style.set_border_width_all(1)
		badge_style.set_corner_radius_all(3)
		badge_style.content_margin_left = 10.0
		badge_style.content_margin_right = 10.0
		badge_style.content_margin_top = 3.0
		badge_style.content_margin_bottom = 3.0
		badge_panel.add_theme_stylebox_override("panel", badge_style)
		row_hbox.add_child(badge_panel)

		var binding_label: Label = Label.new()
		binding_label.text = "..."
		binding_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		binding_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		binding_label.clip_text = true
		binding_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		binding_label.add_theme_font_size_override("font_size", 13)
		binding_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
		badge_panel.add_child(binding_label)

		var rebind_btn: Button = Button.new()
		rebind_btn.text = "Rebind"
		rebind_btn.custom_minimum_size = Vector2(106.0, 30.0)
		rebind_btn.focus_mode = Control.FOCUS_ALL
		rebind_btn.add_theme_font_size_override("font_size", 13)
		rebind_btn.pressed.connect(_on_rebind_pressed.bind(action))
		rebind_btn.focus_entered.connect(_on_control_focused.bind(rebind_btn))
		row_hbox.add_child(rebind_btn)

		_binding_labels[action] = binding_label
		_rebind_buttons[action] = rebind_btn


func _apply_mode_visibility() -> void:
	if not _ui_built:
		return

	_title_label.text = "PAUSE & CONTROLS" if _in_battle else "CONTROLS & BINDINGS"
	_resume_btn.text = "Resume" if _in_battle else "Back"

	_end_turn_btn.visible = _in_battle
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
	var top_candidates: Array[Button] = [
		_resume_btn,
		_end_turn_btn,
		_rollback_btn,
		_suspend_save_btn,
		_reset_controls_btn,
		_return_title_btn,
		_quit_btn,
		_combat_anim_btn,
		_sfx_mute_btn,
		_difficulty_btn,
		_cutscenes_btn,
		_skip_seen_btn,
		_music_btn,
		_anim_speed_btn,
		_master_vol_btn,
		_music_vol_btn,
		_sfx_vol_btn,
		_fullscreen_btn,
	]
	for btn: Button in top_candidates:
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


func _refresh_all_bindings() -> void:
	if not _ui_built:
		return
	var config: InputConfig = _get_config()
	for action: String in InputConfig.ALL_ACTIONS:
		var lbl: Label = _binding_labels.get(action, null) as Label
		var rbtn: Button = _rebind_buttons.get(action, null) as Button
		if lbl == null or rbtn == null:
			continue

		if _capturing_action == action:
			lbl.text = "Press any key / button..."
			lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
			rbtn.text = "Listening..."
		else:
			lbl.text = _format_action_bindings(config, action)
			lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
			rbtn.text = "Rebind"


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
	if _status_label == null:
		return
	_status_label.text = text
	var col: Color = TacticalUiTheme.COLOR_ACCENT_GOLD if highlight else TacticalUiTheme.COLOR_TEXT_MUTED
	_status_label.add_theme_color_override("font_color", col)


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

	var settings_row_defs: Array = [
		[_combat_anim_btn, _sfx_mute_btn, _difficulty_btn],
		[_cutscenes_btn, _music_btn, _anim_speed_btn, _skip_seen_btn],
	]
	for row_def: Array in settings_row_defs:
		var settings_row: Array = []
		for btn_var: Variant in row_def:
			if btn_var is Button and _is_nav_focusable(btn_var as Button):
				settings_row.append(btn_var)
		if not settings_row.is_empty():
			rows.append(settings_row)

	var av_buttons: Array[Button] = [
		_master_vol_btn,
		_music_vol_btn,
		_sfx_vol_btn,
		_fullscreen_btn,
	]
	var av_row: Array = []
	for btn: Button in av_buttons:
		if _is_nav_focusable(btn):
			av_row.append(btn)
			if av_row.size() >= AV_SETTINGS_BUTTONS_PER_ROW:
				rows.append(av_row)
				av_row = []
	if not av_row.is_empty():
		rows.append(av_row)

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
