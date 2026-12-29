class_name CombatForecastPanel
extends UiScreen
## Classic Fire Emblem side-by-side combat forecast preview card styled with TacticalUiTheme.
## Read-only observer of CombatForecast / UnitInstance / DataRegistry; emits intent signals only.

signal attack_confirmed(target_id: String)
signal weapon_swap_requested(bag_index: int)
signal cancelled()

const PANEL_MIN_WIDTH: float = 680.0
const COLOR_ADV_GREEN: Color = Color("#58c983")
const COLOR_DIS_CRIMSON: Color = Color("#e85c5c")
const COLOR_LETHAL_GOLD: Color = Color("#ffcf56")
const COLOR_WARN_AMBER: Color = Color("#f0b44c")
const COLOR_HIGH_GROUND_GOLD: Color = Color("#ffcf56")
const COLOR_SUPPORT_BOND: Color = Color("#ff8fb8")
const HIGH_GROUND_THRESHOLD: float = 0.5
const COLOR_HP_HIGH: Color = Color("#2ecc71")
const COLOR_HP_MID: Color = Color("#f59e0b")
const COLOR_HP_LOW: Color = Color("#ef4444")
const COLOR_HP_BG: Color = Color("#111622")
const COLOR_HP_BORDER: Color = Color("#475569")

var _ui_built: bool = false
var _attacker_id: String = ""
var _defender_id: String = ""
var _can_attack: bool = false
var _swappable_bag_indices: Array[int] = []
var _swap_cursor: int = -1
var _enter_tween: Tween = null
var _atk_hp_tween: Tween = null
var _def_hp_tween: Tween = null
var _atk_hp_start: float = 0.0
var _def_hp_start: float = 0.0
var _atk_hp_final: float = 0.0
var _def_hp_final: float = 0.0
var _last_nav_focus: Control = null

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _range_badge_label: Label = null

# Attacker side controls
var _atk_header_panel: PanelContainer = null
var _atk_name_label: Label = null
var _atk_class_label: Label = null
var _atk_weapon_icon: TextureRect = null
var _atk_weapon_label: Label = null
var _atk_weapon_uses_label: Label = null
var _atk_badges_hbox: HBoxContainer = null
var _atk_high_ground_panel: PanelContainer = null
var _atk_high_ground_label: Label = null
var _atk_support_panel: PanelContainer = null
var _atk_support_label: Label = null
var _atk_prev_weapon_btn: Button = null
var _atk_next_weapon_btn: Button = null
var _atk_swap_bar: PanelContainer = null
var _atk_swap_chips_hbox: HBoxContainer = null
var _atk_hp_label: Label = null
var _atk_hp_bar: ProgressBar = null
var _atk_dmg_label: Label = null
var _atk_hit_label: Label = null
var _atk_crit_label: Label = null
var _atk_as_label: Label = null

# Defender side controls
var _def_header_panel: PanelContainer = null
var _def_name_label: Label = null
var _def_class_label: Label = null
var _def_counter_tag_label: Label = null
var _def_weapon_icon: TextureRect = null
var _def_weapon_label: Label = null
var _def_weapon_uses_label: Label = null
var _def_badges_hbox: HBoxContainer = null
var _def_high_ground_panel: PanelContainer = null
var _def_high_ground_label: Label = null
var _def_support_panel: PanelContainer = null
var _def_support_label: Label = null
var _def_hp_label: Label = null
var _def_hp_bar: ProgressBar = null
var _def_dmg_label: Label = null
var _def_hit_label: Label = null
var _def_crit_label: Label = null
var _def_as_label: Label = null

# Skills & footer
var _skills_section: VBoxContainer = null
var _atk_skills_flow: HFlowContainer = null
var _def_skills_flow: HFlowContainer = null
var _confirm_btn: Button = null
var _cancel_btn: Button = null
var _footer_hint_label: Label = null
var _input_config: InputConfig = InputConfig.new()
var _input_device: String = InputRouter.DEVICE_KEYBOARD


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	UiScreen.bind_center_pivot(_panel)
	_focus_default_button()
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


func on_pushed() -> void:
	_ensure_ui_built()
	UiScreen.bind_center_pivot(_panel)
	_focus_default_button()
	_play_open_animation()


func on_revealed() -> void:
	_focus_default_button()


func configure(
	forecast: Variant,
	attacker: UnitInstance,
	defender: UnitInstance,
	registry: DataRegistry
) -> void:
	_ensure_ui_built()

	var prev_pair_key: String = "%s|%s" % [_attacker_id, _defender_id]

	_attacker_id = ""
	_defender_id = ""
	_can_attack = false
	_swappable_bag_indices.clear()

	if attacker != null:
		_attacker_id = attacker.unit_id
	elif forecast != null:
		_attacker_id = forecast.attacker_id

	if defender != null:
		_defender_id = defender.unit_id
	elif forecast != null:
		_defender_id = forecast.defender_id

	var new_pair_key: String = "%s|%s" % [_attacker_id, _defender_id]
	if new_pair_key != prev_pair_key:
		_swap_cursor = -1

	if forecast == null:
		_populate_empty_state()
		return

	_can_attack = forecast.attacker_can_attack
	_range_badge_label.text = "RNG %d" % maxi(1, forecast.distance)

	# --- Attacker Identity ---
	var atk_name: String = attacker.display_name if attacker != null and attacker.display_name != "" else forecast.attacker_id
	var atk_class_name: String = _resolve_class_name(attacker, registry)
	_atk_name_label.text = atk_name
	_atk_class_label.text = "%s  •  Initiating" % atk_class_name

	# --- Defender Identity ---
	var def_name: String = defender.display_name if defender != null and defender.display_name != "" else forecast.defender_id
	var def_class_name: String = _resolve_class_name(defender, registry)
	_def_name_label.text = def_name
	_def_class_label.text = def_class_name
	if forecast.defender_can_counter:
		_def_counter_tag_label.text = "COUNTER"
		_def_counter_tag_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
	else:
		_def_counter_tag_label.text = "NO COUNTER"
		_def_counter_tag_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)

	# --- Equipped Weapons & Triangle / Effectiveness Badges ---
	var atk_weapon_inst: ItemInstance = attacker.get_equipped_weapon() if attacker != null else null
	var atk_weapon_def: ItemDef = _resolve_weapon_def(forecast.attacker_weapon_id, atk_weapon_inst, registry)
	_populate_weapon_box(
		_atk_weapon_icon,
		_atk_weapon_label,
		_atk_weapon_uses_label,
		_atk_badges_hbox,
		atk_weapon_def,
		atk_weapon_inst,
		forecast.attacker_triangle,
		forecast.attacker_effective,
		forecast.attacker_strikes if forecast.attacker_can_attack else 0
	)

	var def_weapon_inst: ItemInstance = defender.get_equipped_weapon() if defender != null else null
	var def_weapon_def: ItemDef = _resolve_weapon_def(forecast.defender_weapon_id, def_weapon_inst, registry)
	_populate_weapon_box(
		_def_weapon_icon,
		_def_weapon_label,
		_def_weapon_uses_label,
		_def_badges_hbox,
		def_weapon_def,
		def_weapon_inst,
		forecast.defender_triangle,
		forecast.defender_effective
	)

	# --- Alternative Usable Weapons in Attacker Bag ---
	_rebuild_weapon_switcher(attacker, forecast.distance, registry)

	# --- Projected HP ---
	var atk_max_hp: int = attacker.get_max_hp(registry) if attacker != null and registry != null else maxi(1, forecast.attacker_hp_before)
	var def_max_hp: int = defender.get_max_hp(registry) if defender != null and registry != null else maxi(1, forecast.defender_hp_before)
	var atk_hp_before: int = forecast.attacker_hp_before
	var def_hp_before: int = forecast.defender_hp_before

	var def_total_dmg: int = forecast.attacker_damage * forecast.attacker_strikes if forecast.attacker_can_attack else 0
	var atk_total_dmg: int = forecast.defender_damage * forecast.defender_strikes if forecast.defender_can_counter else 0
	var def_hp_after: int = maxi(0, def_hp_before - def_total_dmg)
	var atk_hp_after: int = maxi(0, atk_hp_before - atk_total_dmg)

	_update_hp_display(_atk_hp_label, _atk_hp_bar, atk_hp_before, atk_hp_after, atk_max_hp)
	_update_hp_display(_def_hp_label, _def_hp_bar, def_hp_before, def_hp_after, def_max_hp)

	# --- Combat Numbers (DMG, HIT, CRIT, AS) ---
	if forecast.attacker_can_attack:
		if forecast.attacker_strikes >= 2:
			_atk_dmg_label.text = "%d ×%d" % [forecast.attacker_damage, forecast.attacker_strikes]
			_atk_dmg_label.add_theme_color_override("font_color", COLOR_LETHAL_GOLD)
		else:
			_atk_dmg_label.text = "%d" % forecast.attacker_damage
			_atk_dmg_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
		_atk_hit_label.text = "%d%%" % forecast.attacker_hit
		_atk_hit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_atk_crit_label.text = "%d%%" % forecast.attacker_crit
		_atk_crit_label.add_theme_color_override(
			"font_color",
			TacticalUiTheme.COLOR_ACCENT_GOLD if forecast.attacker_crit > 0 else TacticalUiTheme.COLOR_TEXT_MUTED
		)
	else:
		_atk_dmg_label.text = "OUT OF RNG"
		_atk_dmg_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_atk_hit_label.text = "--"
		_atk_hit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_atk_crit_label.text = "--"
		_atk_crit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)

	if forecast.defender_can_counter:
		if forecast.defender_strikes >= 2:
			_def_dmg_label.text = "%d ×%d" % [forecast.defender_damage, forecast.defender_strikes]
			_def_dmg_label.add_theme_color_override("font_color", COLOR_LETHAL_GOLD)
		else:
			_def_dmg_label.text = "%d" % forecast.defender_damage
			_def_dmg_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
		_def_hit_label.text = "%d%%" % forecast.defender_hit
		_def_hit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_def_crit_label.text = "%d%%" % forecast.defender_crit
		_def_crit_label.add_theme_color_override(
			"font_color",
			TacticalUiTheme.COLOR_ACCENT_GOLD if forecast.defender_crit > 0 else TacticalUiTheme.COLOR_TEXT_MUTED
		)
	else:
		_def_dmg_label.text = "No Counter"
		_def_dmg_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_def_hit_label.text = "--"
		_def_hit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_def_crit_label.text = "--"
		_def_crit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)

	_atk_as_label.text = "%d" % forecast.attacker_as
	_atk_as_label.add_theme_color_override(
		"font_color",
		COLOR_ADV_GREEN if (forecast.attacker_can_attack and forecast.attacker_strikes >= 2) else TacticalUiTheme.COLOR_TEXT_IVORY
	)
	_def_as_label.text = "%d" % forecast.defender_as
	_def_as_label.add_theme_color_override(
		"font_color",
		COLOR_WARN_AMBER if (forecast.defender_can_counter and forecast.defender_strikes >= 2) else TacticalUiTheme.COLOR_TEXT_IVORY
	)

	# --- High-Ground Forecast Callout Badges ---
	_update_high_ground_badges(_read_elevation_diff(forecast))

	# --- Support Bond Bonus Callout Pills ---
	_update_support_bond_badges(forecast)

	# --- Triggered Declarative Skills ---
	_populate_skills_strip(
		forecast.attacker_triggered_skills,
		forecast.defender_triggered_skills,
		registry
	)

	# --- Footer & Confirm Button ---
	_confirm_btn.disabled = not _can_attack or _defender_id == ""
	_confirm_btn.tooltip_text = "" if not _confirm_btn.disabled else "Equipped weapon cannot attack at this range."

	_refresh_control_hints()

	_focus_default_button()
	_pulse_odds_labels()


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_input_config = config
	_input_device = active_device
	_ensure_ui_built()
	_refresh_control_hints()


func _refresh_control_hints() -> void:
	var parts: PackedStringArray = PackedStringArray()
	var cancel_hint: String = _input_config.format_action_hint("cancel", _input_device)
	if _input_device == InputRouter.DEVICE_MOUSE:
		parts.append("LMB: Select")
	else:
		parts.append("%s: Attack" % _input_config.format_action_hint("confirm", _input_device))
		parts.append("↑/↓: Select")
		if _swappable_bag_indices.is_empty():
			parts.append("←/→: Confirm / Cancel")
		else:
			parts.append("←/→ or %s/%s: Swap Weapon (Free)" % [
				_input_config.format_action_hint("camera_rot_left", _input_device),
				_input_config.format_action_hint("camera_rot_right", _input_device),
			])
	parts.append("%s: Back" % cancel_hint)
	_footer_hint_label.text = "   •   ".join(parts)


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"confirm":
			var focused: Control = _get_current_focus_control()
			if focused == _cancel_btn:
				cancelled.emit()
			elif focused != null and focused != _confirm_btn and focused is Button:
				var focused_btn: Button = focused as Button
				if not focused_btn.disabled:
					focused_btn.pressed.emit()
			elif _can_attack and _defender_id != "":
				attack_confirmed.emit(_defender_id)
			return true
		"cancel":
			cancelled.emit()
			return true
		"move_up":
			_cycle_focus_controls(-1)
			return true
		"move_down":
			_cycle_focus_controls(1)
			return true
		"move_left", "camera_rot_left":
			if not _swappable_bag_indices.is_empty():
				_cycle_bag_weapon(-1)
			else:
				_switch_confirm_cancel_focus(-1)
			return true
		"move_right", "camera_rot_right":
			if not _swappable_bag_indices.is_empty():
				_cycle_bag_weapon(1)
			else:
				_switch_confirm_cancel_focus(1)
			return true
		_:
			return false


func _get_focus_navigation_controls() -> Array[Control]:
	var controls: Array[Control] = []
	if (
		_confirm_btn != null
		and _confirm_btn.visible
		and not _confirm_btn.disabled
		and _confirm_btn.focus_mode != Control.FOCUS_NONE
	):
		controls.append(_confirm_btn)
	if (
		_cancel_btn != null
		and _cancel_btn.visible
		and not _cancel_btn.disabled
		and _cancel_btn.focus_mode != Control.FOCUS_NONE
	):
		controls.append(_cancel_btn)
	if _atk_swap_bar != null and _atk_swap_bar.visible and _atk_swap_chips_hbox != null:
		for child: Node in _atk_swap_chips_hbox.get_children():
			if child is Button:
				var chip: Button = child as Button
				if chip.visible and not chip.disabled and chip.focus_mode != Control.FOCUS_NONE:
					controls.append(chip)
	return controls


func _get_current_focus_control() -> Control:
	var vp: Viewport = get_viewport()
	if vp != null:
		var owner_ctrl: Control = vp.gui_get_focus_owner()
		if owner_ctrl != null:
			if owner_ctrl == _confirm_btn or owner_ctrl == _cancel_btn:
				return owner_ctrl
			if _atk_swap_chips_hbox != null and is_instance_valid(_atk_swap_chips_hbox) and _atk_swap_chips_hbox.is_ancestor_of(owner_ctrl):
				return owner_ctrl
	if _last_nav_focus != null and is_instance_valid(_last_nav_focus):
		return _last_nav_focus
	return null


func _focus_nav_control(ctrl: Control) -> void:
	if ctrl == null:
		return
	_last_nav_focus = ctrl
	if ctrl.is_inside_tree() and ctrl.focus_mode != Control.FOCUS_NONE:
		ctrl.grab_focus()


func _cycle_focus_controls(step: int) -> void:
	var controls: Array[Control] = _get_focus_navigation_controls()
	if controls.is_empty():
		return
	var current: Control = _get_current_focus_control()
	var idx: int = controls.find(current)
	var next_idx: int = 0
	if idx < 0:
		next_idx = 0 if step >= 0 else controls.size() - 1
	else:
		next_idx = posmod(idx + step, controls.size())
	_focus_nav_control(controls[next_idx])


func _switch_confirm_cancel_focus(direction: int) -> bool:
	var controls: Array[Control] = []
	if _confirm_btn != null and not _confirm_btn.disabled and _confirm_btn.focus_mode != Control.FOCUS_NONE:
		controls.append(_confirm_btn)
	if _cancel_btn != null and not _cancel_btn.disabled and _cancel_btn.focus_mode != Control.FOCUS_NONE:
		controls.append(_cancel_btn)
	if controls.is_empty():
		return false
	if controls.size() == 1:
		_focus_nav_control(controls[0])
		return true
	var current: Control = _get_current_focus_control()
	var idx: int = controls.find(current)
	var next_idx: int = 0
	if idx < 0:
		next_idx = 0 if direction >= 0 else controls.size() - 1
	else:
		next_idx = posmod(idx + direction, controls.size())
	_focus_nav_control(controls[next_idx])
	return true


func _cycle_bag_weapon(direction: int) -> void:
	if _swappable_bag_indices.is_empty():
		return

	var count: int = _swappable_bag_indices.size()
	var chosen_pos: int = 0
	if count == 1:
		chosen_pos = 0
		_swap_cursor = 0
	elif direction >= 0:
		chosen_pos = (_swap_cursor + 1) % count
		_swap_cursor = chosen_pos
	else:
		if _swap_cursor < 0:
			chosen_pos = count - 1
		else:
			chosen_pos = _swap_cursor % count
		_swap_cursor = (chosen_pos - 1 + count) % count

	var bag_index: int = _swappable_bag_indices[chosen_pos]
	weapon_swap_requested.emit(bag_index)


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	theme = TacticalUiTheme.build_theme()

	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.03, 0.04, 0.07, 0.44)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_MIN_WIDTH, 0.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	center.add_child(_panel)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_top", 8)
	root_margin.add_theme_constant_override("margin_bottom", 8)
	_panel.add_child(root_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	root_margin.add_child(root_vbox)

	# --- Title Bar ---
	var title_hbox: HBoxContainer = HBoxContainer.new()
	title_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(title_hbox)

	var title_spacer_left: Control = Control.new()
	title_spacer_left.custom_minimum_size = Vector2(72.0, 0.0)
	title_hbox.add_child(title_spacer_left)

	var title_label: Label = Label.new()
	title_label.text = "COMBAT FORECAST"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	title_hbox.add_child(title_label)

	var range_badge_panel: PanelContainer = PanelContainer.new()
	range_badge_panel.custom_minimum_size = Vector2(72.0, 0.0)
	range_badge_panel.add_theme_stylebox_override("panel", _make_pill_style(TacticalUiTheme.COLOR_BORDER_GOLD, Color(0.11, 0.14, 0.21, 0.92)))
	title_hbox.add_child(range_badge_panel)

	_range_badge_label = Label.new()
	_range_badge_label.text = "RNG 1"
	_range_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_range_badge_label.add_theme_font_size_override("font_size", 12)
	_range_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	range_badge_panel.add_child(_range_badge_label)

	root_vbox.add_child(HSeparator.new())

	# --- Combatant Headers (Royal Blue Attacker vs Crimson Defender) ---
	var headers_hbox: HBoxContainer = HBoxContainer.new()
	headers_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(headers_hbox)

	_atk_header_panel = PanelContainer.new()
	_atk_header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atk_header_panel.add_theme_stylebox_override("panel", _make_side_header_style(TacticalUiTheme.COLOR_PLAYER_BLUE))
	headers_hbox.add_child(_atk_header_panel)

	var atk_hdr_vbox: VBoxContainer = VBoxContainer.new()
	atk_hdr_vbox.add_theme_constant_override("separation", 2)
	_atk_header_panel.add_child(atk_hdr_vbox)

	_atk_name_label = Label.new()
	_atk_name_label.text = "Attacker"
	_atk_name_label.add_theme_font_size_override("font_size", 18)
	_atk_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	atk_hdr_vbox.add_child(_atk_name_label)

	_atk_class_label = Label.new()
	_atk_class_label.text = "Class"
	_atk_class_label.add_theme_font_size_override("font_size", 13)
	_atk_class_label.add_theme_color_override("font_color", Color("#b9d8ff"))
	atk_hdr_vbox.add_child(_atk_class_label)

	var atk_high_ground_build: Array = _create_high_ground_pill()
	_atk_high_ground_panel = atk_high_ground_build[0] as PanelContainer
	_atk_high_ground_label = atk_high_ground_build[1] as Label
	atk_hdr_vbox.add_child(_atk_high_ground_panel)

	var atk_support_build: Array = _create_support_bond_pill()
	_atk_support_panel = atk_support_build[0] as PanelContainer
	_atk_support_label = atk_support_build[1] as Label
	atk_hdr_vbox.add_child(_atk_support_panel)

	var vs_label: Label = Label.new()
	vs_label.text = "VS"
	vs_label.custom_minimum_size = Vector2(44.0, 0.0)
	vs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_label.add_theme_font_size_override("font_size", 18)
	vs_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	headers_hbox.add_child(vs_label)

	_def_header_panel = PanelContainer.new()
	_def_header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_def_header_panel.add_theme_stylebox_override("panel", _make_side_header_style(TacticalUiTheme.COLOR_ENEMY_CRIMSON))
	headers_hbox.add_child(_def_header_panel)

	var def_hdr_vbox: VBoxContainer = VBoxContainer.new()
	def_hdr_vbox.add_theme_constant_override("separation", 2)
	_def_header_panel.add_child(def_hdr_vbox)

	var def_top_row: HBoxContainer = HBoxContainer.new()
	def_top_row.add_theme_constant_override("separation", 6)
	def_hdr_vbox.add_child(def_top_row)

	_def_counter_tag_label = Label.new()
	_def_counter_tag_label.text = "COUNTER"
	_def_counter_tag_label.add_theme_font_size_override("font_size", 11)
	_def_counter_tag_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
	def_top_row.add_child(_def_counter_tag_label)

	_def_name_label = Label.new()
	_def_name_label.text = "Defender"
	_def_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_def_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_def_name_label.add_theme_font_size_override("font_size", 18)
	_def_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	def_top_row.add_child(_def_name_label)

	_def_class_label = Label.new()
	_def_class_label.text = "Class"
	_def_class_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_def_class_label.add_theme_font_size_override("font_size", 13)
	_def_class_label.add_theme_color_override("font_color", Color("#f7baba"))
	def_hdr_vbox.add_child(_def_class_label)

	var def_high_ground_row: HBoxContainer = HBoxContainer.new()
	def_high_ground_row.alignment = BoxContainer.ALIGNMENT_END
	def_high_ground_row.add_theme_constant_override("separation", 0)
	def_hdr_vbox.add_child(def_high_ground_row)

	var def_high_ground_build: Array = _create_high_ground_pill()
	_def_high_ground_panel = def_high_ground_build[0] as PanelContainer
	_def_high_ground_label = def_high_ground_build[1] as Label
	def_high_ground_row.add_child(_def_high_ground_panel)

	var def_support_row: HBoxContainer = HBoxContainer.new()
	def_support_row.alignment = BoxContainer.ALIGNMENT_END
	def_support_row.add_theme_constant_override("separation", 0)
	def_hdr_vbox.add_child(def_support_row)

	var def_support_build: Array = _create_support_bond_pill()
	_def_support_panel = def_support_build[0] as PanelContainer
	_def_support_label = def_support_build[1] as Label
	def_support_row.add_child(_def_support_panel)

	# --- Equipped Weapons Row ---
	var weapons_hbox: HBoxContainer = HBoxContainer.new()
	weapons_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(weapons_hbox)

	# Attacker weapon card
	var atk_w_panel: PanelContainer = PanelContainer.new()
	atk_w_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atk_w_panel.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_PLAYER_BLUE))
	weapons_hbox.add_child(atk_w_panel)

	var atk_w_vbox: VBoxContainer = VBoxContainer.new()
	atk_w_vbox.add_theme_constant_override("separation", 4)
	atk_w_panel.add_child(atk_w_vbox)

	var atk_w_row: HBoxContainer = HBoxContainer.new()
	atk_w_row.add_theme_constant_override("separation", 6)
	atk_w_vbox.add_child(atk_w_row)

	_atk_prev_weapon_btn = Button.new()
	_atk_prev_weapon_btn.text = "◀"
	_atk_prev_weapon_btn.custom_minimum_size = Vector2(30.0, 28.0)
	_atk_prev_weapon_btn.tooltip_text = "Previous Weapon (Q / Left)"
	_atk_prev_weapon_btn.add_theme_font_size_override("font_size", 12)
	_atk_prev_weapon_btn.pressed.connect(_on_prev_weapon_pressed)
	atk_w_row.add_child(_atk_prev_weapon_btn)

	_atk_weapon_icon = _create_icon_rect(28.0)
	atk_w_row.add_child(_atk_weapon_icon)

	var atk_w_text_vbox: VBoxContainer = VBoxContainer.new()
	atk_w_text_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atk_w_text_vbox.add_theme_constant_override("separation", 0)
	atk_w_row.add_child(atk_w_text_vbox)

	_atk_weapon_label = Label.new()
	_atk_weapon_label.text = "Unarmed"
	_atk_weapon_label.add_theme_font_size_override("font_size", 15)
	atk_w_text_vbox.add_child(_atk_weapon_label)

	_atk_weapon_uses_label = Label.new()
	_atk_weapon_uses_label.text = ""
	_atk_weapon_uses_label.add_theme_font_size_override("font_size", 11)
	_atk_weapon_uses_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	atk_w_text_vbox.add_child(_atk_weapon_uses_label)

	_atk_next_weapon_btn = Button.new()
	_atk_next_weapon_btn.text = "▶"
	_atk_next_weapon_btn.custom_minimum_size = Vector2(30.0, 28.0)
	_atk_next_weapon_btn.tooltip_text = "Next Weapon (E / Right)"
	_atk_next_weapon_btn.add_theme_font_size_override("font_size", 12)
	_atk_next_weapon_btn.pressed.connect(_on_next_weapon_pressed)
	atk_w_row.add_child(_atk_next_weapon_btn)

	_atk_badges_hbox = HBoxContainer.new()
	_atk_badges_hbox.add_theme_constant_override("separation", 6)
	atk_w_vbox.add_child(_atk_badges_hbox)

	var weapon_mid_spacer: Control = Control.new()
	weapon_mid_spacer.custom_minimum_size = Vector2(44.0, 0.0)
	weapons_hbox.add_child(weapon_mid_spacer)

	# Defender weapon card
	var def_w_panel: PanelContainer = PanelContainer.new()
	def_w_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	def_w_panel.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_ENEMY_CRIMSON))
	weapons_hbox.add_child(def_w_panel)

	var def_w_vbox: VBoxContainer = VBoxContainer.new()
	def_w_vbox.add_theme_constant_override("separation", 4)
	def_w_panel.add_child(def_w_vbox)

	var def_w_row: HBoxContainer = HBoxContainer.new()
	def_w_row.add_theme_constant_override("separation", 6)
	def_w_vbox.add_child(def_w_row)

	var def_w_text_vbox: VBoxContainer = VBoxContainer.new()
	def_w_text_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	def_w_text_vbox.add_theme_constant_override("separation", 0)
	def_w_row.add_child(def_w_text_vbox)

	_def_weapon_label = Label.new()
	_def_weapon_label.text = "Unarmed"
	_def_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_def_weapon_label.add_theme_font_size_override("font_size", 15)
	def_w_text_vbox.add_child(_def_weapon_label)

	_def_weapon_uses_label = Label.new()
	_def_weapon_uses_label.text = ""
	_def_weapon_uses_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_def_weapon_uses_label.add_theme_font_size_override("font_size", 11)
	_def_weapon_uses_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	def_w_text_vbox.add_child(_def_weapon_uses_label)

	_def_weapon_icon = _create_icon_rect(28.0)
	def_w_row.add_child(_def_weapon_icon)

	_def_badges_hbox = HBoxContainer.new()
	_def_badges_hbox.alignment = BoxContainer.ALIGNMENT_END
	_def_badges_hbox.add_theme_constant_override("separation", 6)
	def_w_vbox.add_child(_def_badges_hbox)

	# --- Quick Bag Weapon Swap Strip (shown only when attacker has usable backup weapons) ---
	_atk_swap_bar = PanelContainer.new()
	_atk_swap_bar.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_BORDER_GOLD))
	_atk_swap_bar.visible = false
	root_vbox.add_child(_atk_swap_bar)

	var swap_row: HBoxContainer = HBoxContainer.new()
	swap_row.add_theme_constant_override("separation", 8)
	_atk_swap_bar.add_child(swap_row)

	var swap_caption: Label = Label.new()
	swap_caption.text = "Swap Weapon (Free):"
	swap_caption.add_theme_font_size_override("font_size", 12)
	swap_caption.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	swap_row.add_child(swap_caption)

	_atk_swap_chips_hbox = HBoxContainer.new()
	_atk_swap_chips_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atk_swap_chips_hbox.add_theme_constant_override("separation", 6)
	swap_row.add_child(_atk_swap_chips_hbox)

	# --- Combat Stat Comparison Table ---
	var stats_panel: PanelContainer = PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_BORDER_BRONZE))
	root_vbox.add_child(stats_panel)

	var stats_vbox: VBoxContainer = VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 8)
	stats_panel.add_child(stats_vbox)

	# HP Row
	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	stats_vbox.add_child(hp_row)

	var atk_hp_vbox: VBoxContainer = VBoxContainer.new()
	atk_hp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atk_hp_vbox.add_theme_constant_override("separation", 3)
	hp_row.add_child(atk_hp_vbox)

	var atk_hp_top: HBoxContainer = HBoxContainer.new()
	atk_hp_top.add_theme_constant_override("separation", 6)
	atk_hp_vbox.add_child(atk_hp_top)

	var atk_heart: TextureRect = _create_icon_rect(18.0)
	atk_heart.texture = IconLibrary.get_badge_icon("hp_heart")
	atk_hp_top.add_child(atk_heart)

	_atk_hp_label = Label.new()
	_atk_hp_label.text = "20 → 20"
	_atk_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atk_hp_label.add_theme_font_size_override("font_size", 16)
	atk_hp_top.add_child(_atk_hp_label)

	_atk_hp_bar = _create_hp_bar()
	atk_hp_vbox.add_child(_atk_hp_bar)

	hp_row.add_child(_create_center_stat_label("HP"))

	var def_hp_vbox: VBoxContainer = VBoxContainer.new()
	def_hp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	def_hp_vbox.add_theme_constant_override("separation", 3)
	hp_row.add_child(def_hp_vbox)

	var def_hp_top: HBoxContainer = HBoxContainer.new()
	def_hp_top.add_theme_constant_override("separation", 6)
	def_hp_vbox.add_child(def_hp_top)

	_def_hp_label = Label.new()
	_def_hp_label.text = "20 → 20"
	_def_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_def_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_def_hp_label.add_theme_font_size_override("font_size", 16)
	def_hp_top.add_child(_def_hp_label)

	var def_heart: TextureRect = _create_icon_rect(18.0)
	def_heart.texture = IconLibrary.get_badge_icon("hp_heart")
	def_hp_top.add_child(def_heart)

	_def_hp_bar = _create_hp_bar()
	def_hp_vbox.add_child(_def_hp_bar)

	stats_vbox.add_child(HSeparator.new())

	# DMG / HIT / CRIT / AS Rows
	var dmg_labels: Array[Label] = _add_stat_row(stats_vbox, "DMG", 20)
	_atk_dmg_label = dmg_labels[0]
	_def_dmg_label = dmg_labels[1]

	var hit_labels: Array[Label] = _add_stat_row(stats_vbox, "HIT", 16)
	_atk_hit_label = hit_labels[0]
	_def_hit_label = hit_labels[1]

	var crit_labels: Array[Label] = _add_stat_row(stats_vbox, "CRIT", 15)
	_atk_crit_label = crit_labels[0]
	_def_crit_label = crit_labels[1]

	var as_labels: Array[Label] = _add_stat_row(stats_vbox, "AS", 14)
	_atk_as_label = as_labels[0]
	_def_as_label = as_labels[1]
	_atk_as_label.tooltip_text = "Attack Speed (SPD minus weight penalty). +4 AS over foe doubles!"
	_def_as_label.tooltip_text = "Attack Speed (SPD minus weight penalty). +4 AS over foe doubles!"

	# --- Triggered Declarative Skills Strip ---
	_skills_section = VBoxContainer.new()
	_skills_section.add_theme_constant_override("separation", 4)
	_skills_section.visible = false
	root_vbox.add_child(_skills_section)

	var skills_title: Label = Label.new()
	skills_title.text = "ACTIVE SKILLS"
	skills_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skills_title.add_theme_font_size_override("font_size", 12)
	skills_title.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_skills_section.add_child(skills_title)

	var skills_cols: HBoxContainer = HBoxContainer.new()
	skills_cols.add_theme_constant_override("separation", 10)
	_skills_section.add_child(skills_cols)

	_atk_skills_flow = HFlowContainer.new()
	_atk_skills_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atk_skills_flow.add_theme_constant_override("h_separation", 6)
	_atk_skills_flow.add_theme_constant_override("v_separation", 4)
	skills_cols.add_child(_atk_skills_flow)

	var skills_vsep: VSeparator = VSeparator.new()
	skills_cols.add_child(skills_vsep)

	_def_skills_flow = HFlowContainer.new()
	_def_skills_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_def_skills_flow.add_theme_constant_override("h_separation", 6)
	_def_skills_flow.add_theme_constant_override("v_separation", 4)
	skills_cols.add_child(_def_skills_flow)

	root_vbox.add_child(HSeparator.new())

	# --- Action Buttons ---
	var btn_hbox: HBoxContainer = HBoxContainer.new()
	btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hbox.add_theme_constant_override("separation", 16)
	root_vbox.add_child(btn_hbox)

	_confirm_btn = Button.new()
	_confirm_btn.text = "Confirm Attack"
	_confirm_btn.custom_minimum_size = Vector2(200.0, 40.0)
	_confirm_btn.add_theme_font_size_override("font_size", 16)
	_confirm_btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	btn_hbox.add_child(_confirm_btn)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(140.0, 40.0)
	_cancel_btn.add_theme_font_size_override("font_size", 16)
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	btn_hbox.add_child(_cancel_btn)
	UiScreen.wire_press_feedback(_confirm_btn)
	UiScreen.wire_press_feedback(_cancel_btn)
	UiScreen.wire_press_feedback(_atk_prev_weapon_btn)
	UiScreen.wire_press_feedback(_atk_next_weapon_btn)

	_footer_hint_label = Label.new()
	_footer_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_hint_label.add_theme_font_size_override("font_size", 12)
	_footer_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	root_vbox.add_child(_footer_hint_label)
	_refresh_control_hints()


func _populate_empty_state() -> void:
	_range_badge_label.text = "RNG --"
	_atk_name_label.text = "—"
	_atk_class_label.text = ""
	_def_name_label.text = "—"
	_def_class_label.text = ""
	_def_counter_tag_label.text = "NO COUNTER"
	_atk_weapon_icon.texture = null
	_atk_weapon_label.text = "Unarmed"
	_atk_weapon_uses_label.text = ""
	_def_weapon_icon.texture = null
	_def_weapon_label.text = "Unarmed"
	_def_weapon_uses_label.text = ""
	_clear_children(_atk_badges_hbox)
	_clear_children(_def_badges_hbox)
	_atk_prev_weapon_btn.visible = false
	_atk_next_weapon_btn.visible = false
	_atk_swap_bar.visible = false
	UiScreen.kill_tween(_atk_hp_tween)
	_atk_hp_tween = null
	UiScreen.kill_tween(_def_hp_tween)
	_def_hp_tween = null
	_atk_hp_start = 0.0
	_def_hp_start = 0.0
	_atk_hp_final = 0.0
	_def_hp_final = 0.0
	if _atk_hp_bar != null:
		_atk_hp_bar.value = 0.0
	if _def_hp_bar != null:
		_def_hp_bar.value = 0.0
	_atk_hp_label.text = "0 → 0"
	_def_hp_label.text = "0 → 0"
	_atk_dmg_label.text = "--"
	_atk_hit_label.text = "--"
	_atk_crit_label.text = "--"
	_atk_as_label.text = "--"
	_def_dmg_label.text = "No Counter"
	_def_hit_label.text = "--"
	_def_crit_label.text = "--"
	_def_as_label.text = "--"
	_skills_section.visible = false
	_confirm_btn.disabled = true
	_update_high_ground_badges(0.0)
	_update_support_bond_badges(null)


func _populate_weapon_box(
	icon_rect: TextureRect,
	name_label: Label,
	uses_label: Label,
	badges_box: HBoxContainer,
	weapon_def: ItemDef,
	weapon_inst: ItemInstance,
	triangle_val: int,
	is_effective: bool,
	expected_strikes: int = 0
) -> void:
	_clear_children(badges_box)

	if weapon_def != null:
		icon_rect.texture = IconLibrary.get_item_icon(weapon_def)
		name_label.text = weapon_def.name
		var rng_str: String = "%d" % weapon_def.min_range if weapon_def.min_range == weapon_def.max_range else "%d-%d" % [weapon_def.min_range, weapon_def.max_range]
		var uses_str: String = "∞"
		if weapon_inst != null and not weapon_inst.is_infinite():
			uses_str = "%d/%d" % [weapon_inst.uses, weapon_def.max_uses]
		elif weapon_def.max_uses >= 0:
			uses_str = "%d/%d" % [weapon_def.max_uses, weapon_def.max_uses]
		uses_label.text = "Mt %d • Wt %d • Rng %s • %s" % [weapon_def.might, weapon_def.weight, rng_str, uses_str]
	else:
		icon_rect.texture = null
		name_label.text = "Unarmed"
		uses_label.text = "No usable weapon"

	if triangle_val > 0:
		var adv_pill: PanelContainer = _create_badge_pill(IconLibrary.get_badge_icon("tri_up"), "Triangle Adv", COLOR_ADV_GREEN)
		badges_box.add_child(adv_pill)
		_animate_badge_pill(adv_pill)
	elif triangle_val < 0:
		var dis_pill: PanelContainer = _create_badge_pill(IconLibrary.get_badge_icon("tri_down"), "Triangle Dis", COLOR_DIS_CRIMSON)
		badges_box.add_child(dis_pill)
		_animate_badge_pill(dis_pill)

	if is_effective:
		var eff_pill: PanelContainer = _create_badge_pill(IconLibrary.get_badge_icon("effective"), "Effective!", COLOR_LETHAL_GOLD)
		badges_box.add_child(eff_pill)
		_animate_badge_pill(eff_pill)

	if (
		weapon_def != null
		and weapon_inst != null
		and not weapon_inst.is_infinite()
		and weapon_inst.uses > 0
		and expected_strikes > 0
		and weapon_inst.uses <= expected_strikes
	):
		var break_pill: PanelContainer = _create_badge_pill(null, "BREAKS!", COLOR_WARN_AMBER)
		badges_box.add_child(break_pill)
		_animate_badge_pill(break_pill)


func _rebuild_weapon_switcher(attacker: UnitInstance, distance: int, registry: DataRegistry) -> void:
	_clear_children(_atk_swap_chips_hbox)
	_swappable_bag_indices.clear()

	if attacker != null and registry != null:
		for bag_idx: int in range(attacker.bag.size()):
			var bag_inst: ItemInstance = attacker.bag[bag_idx]
			if bag_inst == null or bag_inst.is_broken():
				continue
			var bag_def: ItemDef = registry.get_item_def(bag_inst.item_id)
			if bag_def == null or not bag_def.is_weapon():
				continue
			if not attacker.can_equip_item(bag_def, "weapon", registry):
				continue
			if distance > 0 and (distance < bag_def.min_range or distance > bag_def.max_range):
				continue
			_swappable_bag_indices.append(bag_idx)

			var chip_btn: Button = Button.new()
			chip_btn.text = bag_def.name
			chip_btn.icon = IconLibrary.get_item_icon(bag_def)
			chip_btn.expand_icon = true
			chip_btn.custom_minimum_size = Vector2(0.0, 28.0)
			chip_btn.add_theme_font_size_override("font_size", 12)
			chip_btn.tooltip_text = "Equip %s (Free) — Mt %d, Hit %d, Crit %d, Wt %d" % [
				bag_def.name, bag_def.might, bag_def.hit, bag_def.crit, bag_def.weight
			]
			chip_btn.pressed.connect(_on_weapon_chip_pressed.bind(bag_idx))
			_atk_swap_chips_hbox.add_child(chip_btn)
			UiScreen.wire_press_feedback(chip_btn)

	var has_swaps: bool = not _swappable_bag_indices.is_empty()
	_atk_prev_weapon_btn.visible = has_swaps
	_atk_next_weapon_btn.visible = has_swaps
	_atk_swap_bar.visible = has_swaps


func _populate_skills_strip(
	atk_skill_ids: Array[String],
	def_skill_ids: Array[String],
	registry: DataRegistry
) -> void:
	_clear_children(_atk_skills_flow)
	_clear_children(_def_skills_flow)

	var any_skills: bool = not atk_skill_ids.is_empty() or not def_skill_ids.is_empty()
	_skills_section.visible = any_skills
	if not any_skills:
		return

	if atk_skill_ids.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "No triggered skills"
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_atk_skills_flow.add_child(none_lbl)
	else:
		for sid: String in atk_skill_ids:
			_atk_skills_flow.add_child(_create_skill_pill(sid, registry, TacticalUiTheme.COLOR_PLAYER_BLUE))

	if def_skill_ids.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "No triggered skills"
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_def_skills_flow.add_child(none_lbl)
	else:
		for sid: String in def_skill_ids:
			_def_skills_flow.add_child(_create_skill_pill(sid, registry, TacticalUiTheme.COLOR_ENEMY_CRIMSON))


func _update_hp_display(
	lbl: Label,
	bar: ProgressBar,
	hp_before: int,
	hp_after: int,
	max_hp: int
) -> void:
	var safe_max: int = maxi(1, max_hp)
	var clamped_after: int = clampi(hp_after, 0, safe_max)
	var start_value: float = float(clampi(hp_before, 0, safe_max))
	var target_value: float = float(clamped_after)
	bar.max_value = float(safe_max)
	bar.value = start_value
	if bar == _atk_hp_bar:
		_atk_hp_start = start_value
		_atk_hp_final = target_value
		_atk_hp_tween = _start_hp_tween(bar, start_value, target_value, _atk_hp_tween, UiScreen.MOTION_BAR)
	elif bar == _def_hp_bar:
		_def_hp_start = start_value
		_def_hp_final = target_value
		_def_hp_tween = _start_hp_tween(bar, start_value, target_value, _def_hp_tween, UiScreen.MOTION_BAR)
	else:
		bar.value = target_value

	if hp_after <= 0 and hp_before > 0:
		lbl.text = "%d → 0  (KO!)" % hp_before
		lbl.add_theme_color_override("font_color", COLOR_LETHAL_GOLD)
	elif hp_after < hp_before:
		lbl.text = "%d → %d" % [hp_before, hp_after]
		lbl.add_theme_color_override("font_color", COLOR_WARN_AMBER)
	else:
		lbl.text = "%d → %d" % [hp_before, hp_after]
		lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)

	var ratio: float = float(clamped_after) / float(safe_max)
	bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(ratio))


func _resolve_class_name(unit: UnitInstance, registry: DataRegistry) -> String:
	if unit == null:
		return ""
	if registry != null and unit.active_class_id != "":
		var class_def: ClassDef = registry.get_class_def(unit.active_class_id)
		if class_def != null:
			return class_def.name
	return unit.active_class_id.capitalize()


func _resolve_weapon_def(weapon_id: String, weapon_inst: ItemInstance, registry: DataRegistry) -> ItemDef:
	if registry == null:
		return null
	if weapon_id != "":
		return registry.get_item_def(weapon_id)
	if weapon_inst != null and not weapon_inst.is_broken():
		return registry.get_item_def(weapon_inst.item_id)
	return null


func _add_stat_row(parent: VBoxContainer, caption: String, value_font_size: int) -> Array[Label]:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var left_lbl: Label = Label.new()
	left_lbl.text = "--"
	left_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	left_lbl.add_theme_font_size_override("font_size", value_font_size)
	row.add_child(left_lbl)

	row.add_child(_create_center_stat_label(caption))

	var right_lbl: Label = Label.new()
	right_lbl.text = "--"
	right_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right_lbl.add_theme_font_size_override("font_size", value_font_size)
	row.add_child(right_lbl)

	var pair: Array[Label] = [left_lbl, right_lbl]
	return pair


func _create_center_stat_label(text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.custom_minimum_size = Vector2(64.0, 0.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	return lbl


func _create_icon_rect(icon_px: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.custom_minimum_size = Vector2(icon_px, icon_px)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _create_hp_bar() -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0.0, 10.0)
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.add_theme_stylebox_override("background", _make_hp_bar_bg_style())
	bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(1.0))
	return bar


func _make_hp_bar_bg_style() -> StyleBoxFlat:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = COLOR_HP_BG
	bg.border_color = COLOR_HP_BORDER
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	return bg


func _get_hp_fill_color(ratio: float) -> Color:
	if ratio > 0.60:
		return COLOR_HP_HIGH
	if ratio > 0.30:
		return COLOR_HP_MID
	return COLOR_HP_LOW


func _make_hp_bar_fill_style(ratio: float) -> StyleBoxFlat:
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = _get_hp_fill_color(ratio)
	fill.set_corner_radius_all(2)
	return fill


func _read_elevation_diff(forecast: Variant) -> float:
	if forecast == null:
		return 0.0
	var raw_diff: Variant = forecast.get("attacker_elevation_diff")
	if raw_diff == null:
		raw_diff = forecast.get("elevation_diff")
	if raw_diff == null and forecast.has_meta("attacker_elevation_diff"):
		raw_diff = forecast.get_meta("attacker_elevation_diff")
	if raw_diff is float:
		return float(raw_diff)
	if raw_diff is int:
		return float(int(raw_diff))
	return 0.0


func get_attacker_support_text() -> String:
	if _atk_support_panel == null or _atk_support_label == null or not _atk_support_panel.visible:
		return ""
	return _atk_support_label.text


func get_defender_support_text() -> String:
	if _def_support_panel == null or _def_support_label == null or not _def_support_panel.visible:
		return ""
	return _def_support_label.text


func _read_forecast_raw(source: Variant, key: String) -> Variant:
	if source == null:
		return null
	if source is Dictionary:
		return (source as Dictionary).get(key, null)
	if source is Object:
		var obj: Object = source as Object
		for prop: Dictionary in obj.get_property_list():
			if String(prop.get("name", "")) == key:
				return obj.get(key)
		if obj.has_meta(key):
			return obj.get_meta(key)
	return null


func _read_forecast_int(source: Variant, key: String) -> int:
	var raw: Variant = _read_forecast_raw(source, key)
	if raw is int:
		return int(raw)
	if raw is float:
		return int(raw)
	if raw is bool:
		return 1 if (raw as bool) else 0
	if raw is String or raw is StringName:
		var text: String = String(raw).strip_edges()
		if text.is_valid_int():
			return text.to_int()
		if text.is_valid_float():
			return int(text.to_float())
	return 0


func _read_forecast_string(source: Variant, key: String) -> String:
	var raw: Variant = _read_forecast_raw(source, key)
	if raw == null:
		return ""
	return String(raw).strip_edges()


func _format_support_stat(value: int, stat_label: String) -> String:
	if value > 0:
		return "+%d %s" % [value, stat_label]
	return "%d %s" % [value, stat_label]


func _format_support_bond_text(rank: String, hit: int, avoid: int, crit: int) -> String:
	if not (hit > 0 or avoid > 0 or crit > 0):
		return ""
	var parts: Array[String] = []
	if rank != "":
		parts.append("BOND %s" % rank)
	else:
		parts.append("BOND")
	if hit != 0:
		parts.append(_format_support_stat(hit, "HIT"))
	if avoid != 0:
		parts.append(_format_support_stat(avoid, "AVO"))
	if crit != 0:
		parts.append(_format_support_stat(crit, "CRIT"))
	return "  ".join(parts)


func _create_support_bond_pill() -> Array:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.visible = false
	pill.add_theme_stylebox_override(
		"panel",
		_make_pill_style(COLOR_SUPPORT_BOND, Color(COLOR_SUPPORT_BOND.r * 0.2, COLOR_SUPPORT_BOND.g * 0.2, COLOR_SUPPORT_BOND.b * 0.2, 0.94))
	)

	var lbl: Label = Label.new()
	lbl.text = ""
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COLOR_SUPPORT_BOND)
	pill.add_child(lbl)
	return [pill, lbl]


func _set_support_bond_pill(pill: PanelContainer, lbl: Label, text: String) -> void:
	if pill == null or lbl == null:
		return
	if text.strip_edges() == "":
		lbl.text = ""
		pill.tooltip_text = ""
		pill.visible = false
		return
	lbl.text = text
	lbl.add_theme_color_override("font_color", COLOR_SUPPORT_BOND)
	pill.tooltip_text = "Support Bond bonus"
	pill.visible = true


func _update_support_bond_badges(forecast: Variant) -> void:
	if _atk_support_panel == null or _def_support_panel == null:
		return
	var atk_rank: String = _read_forecast_string(forecast, "attacker_support_rank").to_upper()
	var atk_hit: int = _read_forecast_int(forecast, "attacker_support_hit")
	var atk_avoid: int = _read_forecast_int(forecast, "attacker_support_avoid")
	var atk_crit: int = _read_forecast_int(forecast, "attacker_support_crit")
	var atk_text: String = _format_support_bond_text(atk_rank, atk_hit, atk_avoid, atk_crit)
	_set_support_bond_pill(_atk_support_panel, _atk_support_label, atk_text)

	var def_rank: String = _read_forecast_string(forecast, "defender_support_rank").to_upper()
	var def_hit: int = _read_forecast_int(forecast, "defender_support_hit")
	var def_avoid: int = _read_forecast_int(forecast, "defender_support_avoid")
	var def_crit: int = _read_forecast_int(forecast, "defender_support_crit")
	var def_text: String = _format_support_bond_text(def_rank, def_hit, def_avoid, def_crit)
	_set_support_bond_pill(_def_support_panel, _def_support_label, def_text)


func _create_high_ground_pill() -> Array:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.visible = false
	pill.add_theme_stylebox_override(
		"panel",
		_make_pill_style(COLOR_HIGH_GROUND_GOLD, Color(COLOR_HIGH_GROUND_GOLD.r * 0.2, COLOR_HIGH_GROUND_GOLD.g * 0.2, COLOR_HIGH_GROUND_GOLD.b * 0.2, 0.94))
	)

	var lbl: Label = Label.new()
	lbl.text = ""
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COLOR_HIGH_GROUND_GOLD)
	pill.add_child(lbl)
	return [pill, lbl]


func _update_high_ground_badges(elev_diff: float) -> void:
	if _atk_high_ground_panel == null or _def_high_ground_panel == null:
		return
	if elev_diff >= HIGH_GROUND_THRESHOLD:
		_set_high_ground_pill(
			_atk_high_ground_panel,
			_atk_high_ground_label,
			"HIGH GROUND ▲",
			COLOR_HIGH_GROUND_GOLD,
			"+Hit / +Dmg high ground advantage"
		)
		_atk_high_ground_panel.visible = true
		_def_high_ground_panel.visible = false
	elif elev_diff <= -HIGH_GROUND_THRESHOLD:
		_set_high_ground_pill(
			_atk_high_ground_panel,
			_atk_high_ground_label,
			"UPHILL ▼",
			COLOR_WARN_AMBER,
			"-Hit attacking uphill"
		)
		_atk_high_ground_panel.visible = true
		_set_high_ground_pill(
			_def_high_ground_panel,
			_def_high_ground_label,
			"HIGH GROUND ▲",
			COLOR_HIGH_GROUND_GOLD,
			"+Hit / +Dmg defender on high ground"
		)
		_def_high_ground_panel.visible = true
	else:
		_atk_high_ground_panel.visible = false
		_def_high_ground_panel.visible = false


func _set_high_ground_pill(
	pill: PanelContainer,
	lbl: Label,
	text: String,
	accent: Color,
	tooltip: String
) -> void:
	if pill == null or lbl == null:
		return
	lbl.text = text
	lbl.add_theme_color_override("font_color", accent)
	pill.tooltip_text = tooltip
	pill.add_theme_stylebox_override(
		"panel",
		_make_pill_style(accent, Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.2, 0.94))
	)


func _create_badge_pill(icon_tex: Texture2D, text: String, accent: Color) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	var bg: Color = Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.22, 0.92)
	pill.add_theme_stylebox_override("panel", _make_pill_style(accent, bg))

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	pill.add_child(hbox)

	if icon_tex != null:
		var icon_rect: TextureRect = _create_icon_rect(16.0)
		icon_rect.texture = icon_tex
		hbox.add_child(icon_rect)

	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	hbox.add_child(lbl)

	return pill


func _create_skill_pill(skill_id: String, registry: DataRegistry, accent: Color) -> PanelContainer:
	var skill_def: SkillDef = registry.get_skill_def(skill_id) if registry != null else null
	var display_name: String = skill_def.name if skill_def != null else skill_id.capitalize()
	var desc: String = skill_def.description if skill_def != null else ""

	var pill: PanelContainer = PanelContainer.new()
	var bg: Color = Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.2, 0.9)
	pill.add_theme_stylebox_override("panel", _make_pill_style(accent, bg))
	pill.tooltip_text = desc

	var lbl: Label = Label.new()
	lbl.text = "✦ %s" % display_name
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	lbl.tooltip_text = desc
	pill.add_child(lbl)

	return pill


func _make_side_header_style(accent: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.94)
	box.border_color = accent
	box.border_width_left = 3
	box.border_width_right = 3
	box.border_width_top = 2
	box.border_width_bottom = 2
	box.set_corner_radius_all(4)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 7.0
	box.content_margin_bottom = 7.0
	return box


func _make_subcard_style(border_col: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.11, 0.17, 0.92)
	box.border_color = Color(border_col.r, border_col.g, border_col.b, 0.72)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


func _make_pill_style(border_col: Color, bg_col: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_col
	box.border_color = border_col
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	return box


func _focus_default_button() -> void:
	var target: Button = null
	if _confirm_btn != null and not _confirm_btn.disabled:
		target = _confirm_btn
	elif _cancel_btn != null:
		target = _cancel_btn
	_last_nav_focus = target
	if target != null and target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(target)


func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		container.remove_child(child)
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


func _start_hp_tween(
	bar: ProgressBar,
	from_value: float,
	target_value: float,
	existing: Tween,
	duration: float
) -> Tween:
	UiScreen.kill_tween(existing)
	if bar == null or not is_instance_valid(bar):
		return null
	if not UiScreen.can_animate(bar):
		bar.value = target_value
		return null
	bar.value = from_value
	if absf(from_value - target_value) < 0.001:
		bar.value = target_value
		return null
	var tween: Tween = bar.create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(bar, "value", target_value, duration)
	tween.finished.connect(_on_hp_bar_tween_finished.bind(bar, target_value, tween))
	return tween


func _on_hp_bar_tween_finished(bar: ProgressBar, target_value: float, _tween: Tween) -> void:
	if bar != null and is_instance_valid(bar):
		bar.value = target_value


func _animate_badge_pill(pill: Control) -> void:
	if pill == null or not is_instance_valid(pill):
		return
	UiScreen.bind_center_pivot(pill)
	if not UiScreen.can_animate(pill):
		pill.scale = Vector2.ONE
		return
	if pill.has_meta("ui_motion_pulse"):
		var prev_var: Variant = pill.get_meta("ui_motion_pulse")
		if prev_var is Tween:
			UiScreen.kill_tween(prev_var as Tween)
	pill.scale = Vector2(0.82, 0.82)
	var tween: Tween = pill.create_tween()
	pill.set_meta("ui_motion_pulse", tween)
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(pill, "scale", Vector2.ONE, 0.18)
	tween.finished.connect(UiScreen._on_pulse_finished.bind(pill, tween))


func _pulse_existing_badges() -> void:
	if _atk_badges_hbox != null:
		for child: Node in _atk_badges_hbox.get_children():
			if child is Control:
				_animate_badge_pill(child as Control)
	if _def_badges_hbox != null:
		for child: Node in _def_badges_hbox.get_children():
			if child is Control:
				_animate_badge_pill(child as Control)


func _pulse_odds_labels() -> void:
	if not UiScreen.can_animate(_panel):
		return
	UiScreen.pulse_control(_atk_dmg_label, 1.05, 0.15)
	UiScreen.pulse_control(_atk_hit_label, 1.08, 0.16)
	UiScreen.pulse_control(_atk_crit_label, 1.08, 0.16)
	UiScreen.pulse_control(_def_dmg_label, 1.05, 0.15)
	UiScreen.pulse_control(_def_hit_label, 1.08, 0.16)
	UiScreen.pulse_control(_def_crit_label, 1.08, 0.16)


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.965, 0.965), UiScreen.MOTION_PANEL)
	if _enter_tween != null:
		_atk_hp_tween = _start_hp_tween(_atk_hp_bar, _atk_hp_start, _atk_hp_final, _atk_hp_tween, UiScreen.MOTION_BAR)
		_def_hp_tween = _start_hp_tween(_def_hp_bar, _def_hp_start, _def_hp_final, _def_hp_tween, UiScreen.MOTION_BAR)
		_pulse_odds_labels()
		_pulse_existing_badges()
	else:
		_atk_hp_bar.value = _atk_hp_final
		_def_hp_bar.value = _def_hp_final


func _reset_motion_state() -> void:
	UiScreen.finish_popup(_panel, _scrim)
	if _atk_hp_bar != null and is_instance_valid(_atk_hp_bar):
		_atk_hp_bar.value = _atk_hp_final
	if _def_hp_bar != null and is_instance_valid(_def_hp_bar):
		_def_hp_bar.value = _def_hp_final
	for ctrl: Control in [
		_atk_dmg_label,
		_atk_hit_label,
		_atk_crit_label,
		_def_dmg_label,
		_def_hit_label,
		_def_crit_label,
		_confirm_btn,
		_cancel_btn,
		_atk_prev_weapon_btn,
		_atk_next_weapon_btn,
	]:
		UiScreen.cancel_control_motion(ctrl)
	for badges_box: HBoxContainer in [_atk_badges_hbox, _def_badges_hbox]:
		if badges_box == null:
			continue
		for child: Node in badges_box.get_children():
			if child is CanvasItem:
				UiScreen.cancel_control_motion(child as CanvasItem)


func _exit_tree() -> void:
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	UiScreen.kill_tween(_atk_hp_tween)
	_atk_hp_tween = null
	UiScreen.kill_tween(_def_hp_tween)
	_def_hp_tween = null
	_reset_motion_state()


func _on_confirm_pressed() -> void:
	if _can_attack and _defender_id != "":
		attack_confirmed.emit(_defender_id)


func _on_cancel_pressed() -> void:
	cancelled.emit()


func _on_prev_weapon_pressed() -> void:
	_cycle_bag_weapon(-1)


func _on_next_weapon_pressed() -> void:
	_cycle_bag_weapon(1)


func _on_weapon_chip_pressed(bag_index: int) -> void:
	var pos_in_list: int = _swappable_bag_indices.find(bag_index)
	if pos_in_list >= 0:
		_swap_cursor = pos_in_list
	weapon_swap_requested.emit(bag_index)
