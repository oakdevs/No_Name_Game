class_name CombatForecastPanel
extends UiScreen
## Side-by-side combat forecast: who comes out ahead first, then the same facts for both
## fighters in the same places, then what causes them.
## Read-only observer of CombatForecast / UnitInstance / DataRegistry; emits intent signals only.

signal attack_confirmed(target_id: String)
signal weapon_swap_requested(bag_index: int)
signal cancelled()

const TITLE_TEXT: String = "Combat forecast"
const CONTENT_WIDTH: float = 760.0
## Below this height the fighters' area no longer shrinks to fit the screen.
const MIN_BODY_HEIGHT: float = 160.0
const HIGH_GROUND_THRESHOLD: float = 0.5
const ICON_SIZE: float = 32.0
const TAG_ICON_SIZE: float = 16.0
const ARROW_ICON_SIZE: float = 14.0
## Stands for a number that does not exist, for example the hit chance without an attack.
const NO_VALUE: String = "–"
const OUT_OF_RANGE: String = "Out of range"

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
var _fit_pending: bool = false

# What configure() was given, to build the panel again for another UI skin.
var _forecast: Variant = null
var _attacker: UnitInstance = null
var _defender: UnitInstance = null
var _registry: DataRegistry = null

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _title_label: Label = null
var _range_badge_label: Label = null
var _verdict_label: Label = null
var _body_scroll: ScrollContainer = null
var _body_holder: MarginContainer = null
var _body: HBoxContainer = null

# Attacker side controls
var _atk_mark_holder: HBoxContainer = null
var _atk_name_label: Label = null
var _atk_class_label: Label = null
var _atk_role_label: Label = null
var _atk_weapon_icon: TextureRect = null
var _atk_weapon_label: Label = null
var _atk_weapon_uses_label: Label = null
var _atk_badges_hbox: HFlowContainer = null
var _atk_high_ground_panel: Control = null
var _atk_high_ground_label: Label = null
var _atk_support_panel: Control = null
var _atk_support_label: Label = null
var _atk_prev_weapon_btn: Button = null
var _atk_next_weapon_btn: Button = null
var _atk_swap_bar: Control = null
var _atk_swap_chips_hbox: HFlowContainer = null
var _atk_hp_label: Label = null
var _atk_hp_bar: ProgressBar = null
var _atk_dmg_label: Label = null
var _atk_hit_label: Label = null
var _atk_crit_label: Label = null
var _atk_as_label: Label = null

# Defender side controls
var _def_mark_holder: HBoxContainer = null
var _def_name_label: Label = null
var _def_class_label: Label = null
var _def_counter_tag_label: Label = null
var _def_weapon_icon: TextureRect = null
var _def_weapon_label: Label = null
var _def_weapon_uses_label: Label = null
var _def_badges_hbox: HFlowContainer = null
var _def_high_ground_panel: Control = null
var _def_high_ground_label: Label = null
var _def_support_panel: Control = null
var _def_support_label: Label = null
var _def_hp_label: Label = null
var _def_hp_bar: ProgressBar = null
var _def_dmg_label: Label = null
var _def_hit_label: Label = null
var _def_crit_label: Label = null
var _def_as_label: Label = null

# Skills & footer
var _atk_skills_flow: HFlowContainer = null
var _def_skills_flow: HFlowContainer = null
var _confirm_btn: Button = null
var _cancel_btn: Button = null
var _footer_hint_label: TacticalUiTheme.HintBar = null
var _input_config: InputConfig = InputConfig.new()
var _input_device: String = InputRouter.DEVICE_KEYBOARD


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	resized.connect(_queue_fit)
	_fit_body()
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
	_forecast = forecast
	_attacker = attacker
	_defender = defender
	_registry = registry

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
	_populate()
	_focus_default_button()
	_pulse_odds_labels()


## The shared theme has another look now: build the same content again with its colours.
func on_skin_changed() -> void:
	if not _ui_built:
		return
	var nav_place: int = _get_focus_navigation_controls().find(_last_nav_focus)
	_reset_motion_state()
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_ui_built = false
	_ensure_ui_built()
	if _forecast == null:
		_populate_empty_state()
	else:
		_populate()
	_reset_motion_state()
	var controls: Array[Control] = _get_focus_navigation_controls()
	_last_nav_focus = controls[nav_place] if nav_place >= 0 and nav_place < controls.size() else null
	_fit_body()


## Fills every control from the forecast; does not touch the focus.
func _populate() -> void:
	var forecast: Variant = _forecast
	_range_badge_label.text = "Range %d" % maxi(1, forecast.distance)

	# --- Identity ---
	var atk_name: String = _attacker.display_name if _attacker != null and _attacker.display_name != "" else forecast.attacker_id
	_atk_name_label.text = atk_name
	_atk_class_label.text = _resolve_class_name(_attacker, _registry)
	_set_side_mark(_atk_mark_holder, _attacker, "player")
	var def_name: String = _defender.display_name if _defender != null and _defender.display_name != "" else forecast.defender_id
	_def_name_label.text = def_name
	_def_class_label.text = _resolve_class_name(_defender, _registry)
	_set_side_mark(_def_mark_holder, _defender, "enemy")
	# Without an attack nobody strikes: no counter either, and no change of health.
	_atk_role_label.text = "Attacks" if _can_attack else OUT_OF_RANGE
	_def_counter_tag_label.text = "Counter" if forecast.defender_can_counter else "No counter"
	_def_counter_tag_label.visible = _can_attack

	# --- Weapons and their badges ---
	var atk_weapon_inst: ItemInstance = _attacker.get_equipped_weapon() if _attacker != null else null
	_populate_weapon_box(
		_atk_weapon_icon,
		_atk_weapon_label,
		_atk_weapon_uses_label,
		_atk_badges_hbox,
		_resolve_weapon_def(forecast.attacker_weapon_id, atk_weapon_inst, _registry),
		atk_weapon_inst,
		forecast.attacker_triangle,
		forecast.attacker_effective,
		forecast.attacker_strikes if forecast.attacker_can_attack else 0
	)
	var def_weapon_inst: ItemInstance = _defender.get_equipped_weapon() if _defender != null else null
	_populate_weapon_box(
		_def_weapon_icon,
		_def_weapon_label,
		_def_weapon_uses_label,
		_def_badges_hbox,
		_resolve_weapon_def(forecast.defender_weapon_id, def_weapon_inst, _registry),
		def_weapon_inst,
		forecast.defender_triangle,
		forecast.defender_effective
	)
	_rebuild_weapon_switcher(_attacker, forecast.distance, _registry)

	# --- Projected HP ---
	var atk_max_hp: int = _attacker.get_max_hp(_registry) if _attacker != null and _registry != null else maxi(1, forecast.attacker_hp_before)
	var def_max_hp: int = _defender.get_max_hp(_registry) if _defender != null and _registry != null else maxi(1, forecast.defender_hp_before)
	var projected: Vector2i = (
		forecast.projected_hp() if _can_attack else Vector2i(forecast.attacker_hp_before, forecast.defender_hp_before)
	)
	_update_hp_display(
		_atk_hp_label, _atk_hp_bar, forecast.attacker_hp_before, projected.x, atk_max_hp
	)
	_update_hp_display(
		_def_hp_label, _def_hp_bar, forecast.defender_hp_before, projected.y, def_max_hp
	)

	# --- Combat numbers ---
	_set_odds(
		[_atk_dmg_label, _atk_hit_label, _atk_crit_label, _atk_as_label],
		_can_attack, NO_VALUE,
		forecast.attacker_damage, forecast.attacker_strikes, forecast.attacker_hit, forecast.attacker_crit, forecast.attacker_as
	)
	_set_odds(
		[_def_dmg_label, _def_hit_label, _def_crit_label, _def_as_label],
		_can_attack and forecast.defender_can_counter, NO_VALUE,
		forecast.defender_damage, forecast.defender_strikes, forecast.defender_hit, forecast.defender_crit, forecast.defender_as
	)
	if not _can_attack:
		# No fight takes place, so there is no speed to compare.
		for speed_label: Label in [_atk_as_label, _def_as_label] as Array[Label]:
			speed_label.text = NO_VALUE
			_tint(speed_label, TacticalUiTheme.BONE_DIM)

	_show_verdict(atk_name, def_name)
	_update_high_ground_badges(_read_elevation_diff(forecast))
	_update_support_bond_badges(forecast)
	_populate_skills(_atk_skills_flow, forecast.attacker_triggered_skills, _registry)
	_populate_skills(_def_skills_flow, forecast.defender_triggered_skills, _registry)

	_confirm_btn.disabled = not _can_attack or _defender_id == ""
	_confirm_btn.tooltip_text = "" if not _confirm_btn.disabled else "Equipped weapon cannot attack at this range."
	_refresh_control_hints()


## The shield or tick in front of a fighter's name.
func _set_side_mark(holder: HBoxContainer, unit: UnitInstance, fallback_faction: String) -> void:
	_clear_children(holder)
	var faction: String = unit.faction if unit != null and unit.faction != "" else fallback_faction
	holder.add_child(TacticalUiTheme.faction_mark(faction))


## Damage, hit, critical and speed of one side. Only a critical chance gets the accent.
func _set_odds(
	labels: Array[Label], strikes_back: bool, no_attack_text: String,
	damage: int, strikes: int, hit: int, crit: int, speed: int
) -> void:
	labels[0].text = ("%d ×%d" % [damage, strikes] if strikes >= 2 else "%d" % damage) if strikes_back else no_attack_text
	labels[0].theme_type_variation = TacticalUiTheme.TEXT_LEAD if strikes_back else TacticalUiTheme.TEXT_BODY
	labels[1].text = "%d%%" % hit if strikes_back else NO_VALUE
	labels[2].text = "%d%%" % crit if strikes_back else NO_VALUE
	labels[3].text = "%d" % speed
	for i: int in range(3):
		_tint(labels[i], TacticalUiTheme.BONE if strikes_back else TacticalUiTheme.BONE_DIM)
	if strikes_back and crit > 0:
		_tint(labels[2], TacticalUiTheme.GOLD)
	_tint(labels[3], TacticalUiTheme.GREEN if strikes_back and strikes >= 2 else TacticalUiTheme.BONE)


## One sentence that says who the exchange favours, in the colour of that side.
func _show_verdict(atk_name: String, def_name: String) -> void:
	var atk_faction: String = _attacker.faction if _attacker != null else "player"
	var def_faction: String = _defender.faction if _defender != null else "enemy"
	var atk_loss: float = _atk_hp_start - _atk_hp_final
	var def_loss: float = _def_hp_start - _def_hp_final
	var text: String = "An even exchange"
	var color: Color = TacticalUiTheme.BONE
	_title_label.text = TITLE_TEXT + ", if every hit lands" if _can_attack else TITLE_TEXT
	if not _can_attack:
		text = "%s is out of range" % def_name
	elif _def_hp_final <= 0.0:
		text = "%s defeats %s" % [atk_name, def_name]
		color = TacticalUiTheme.faction_color(atk_faction)
	elif _atk_hp_final <= 0.0:
		text = "%s defeats %s" % [def_name, atk_name]
		color = TacticalUiTheme.faction_color(def_faction)
	elif atk_loss <= 0.0 and def_loss <= 0.0:
		text = "Neither side takes damage"
	elif def_loss > atk_loss:
		text = "%s comes out ahead" % atk_name
		color = TacticalUiTheme.faction_color(atk_faction)
	elif atk_loss > def_loss:
		text = "%s comes out ahead" % def_name
		color = TacticalUiTheme.faction_color(def_faction)
	_verdict_label.text = text
	_tint(_verdict_label, color)


func _tint(lbl: Label, color: Color) -> void:
	lbl.add_theme_color_override("font_color", color)


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_input_config = config
	_input_device = active_device
	_ensure_ui_built()
	_refresh_control_hints()


func _refresh_control_hints() -> void:
	var hints: Array[PackedStringArray] = []
	var is_mouse: bool = _input_device == InputRouter.DEVICE_MOUSE
	if _can_attack:
		hints.append(PackedStringArray([
			"LMB" if is_mouse else _input_config.format_action_hint("confirm", _input_device),
			"Select" if is_mouse else "Attack",
		]))
	if not is_mouse and not _swappable_bag_indices.is_empty():
		hints.append(PackedStringArray(["%s / %s" % [
			_input_config.format_action_hint("camera_rot_left", _input_device),
			_input_config.format_action_hint("camera_rot_right", _input_device),
		], "Swap weapon"]))
	hints.append(PackedStringArray([_input_config.format_action_hint("cancel", _input_device), "Back"]))
	_footer_hint_label.set_hints(hints)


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

	# The board stays visible: this panel is about two units standing on it.
	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(TacticalUiTheme.SCRIM, TacticalUiTheme.SCRIM.a * 0.6)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)
	UiScreen.bind_center_pivot(_panel)

	var root: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	root.custom_minimum_size.x = CONTENT_WIDTH
	_panel.add_child(root)

	_build_heading(root)
	root.add_child(TacticalUiTheme.rule())

	_body_scroll = ScrollContainer.new()
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_body_scroll)
	_body = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_holder = TacticalUiTheme.padding(0, 0, 0, 0)
	_body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(_body_holder)
	_body_holder.add_child(_body)
	_build_attacker_side(_body)
	_body.add_child(VSeparator.new())
	_build_defender_side(_body)

	_build_swap_bar(root)
	root.add_child(TacticalUiTheme.rule())

	# --- Actions ---
	var actions: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	root.add_child(actions)
	_confirm_btn = TacticalUiTheme.button("Confirm attack", TacticalUiTheme.BUTTON_PRIMARY)
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	_cancel_btn = TacticalUiTheme.button("Cancel", TacticalUiTheme.BUTTON_SECONDARY)
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	for btn: Button in [_confirm_btn, _cancel_btn]:
		btn.custom_minimum_size.x = (CONTENT_WIDTH - TacticalUiTheme.SPACE_M) * 0.5
		actions.add_child(btn)
		UiScreen.wire_press_feedback(btn)

	_footer_hint_label = TacticalUiTheme.hint_bar()
	_footer_hint_label.alignment = FlowContainer.ALIGNMENT_CENTER
	root.add_child(_footer_hint_label)
	_refresh_control_hints()

	_panel.minimum_size_changed.connect(_queue_fit)
	_body_holder.minimum_size_changed.connect(_queue_fit)


func _build_heading(root: VBoxContainer) -> void:
	var heading: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	root.add_child(heading)
	var title_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	heading.add_child(title_row)
	_title_label = _trimmed(TacticalUiTheme.label(TITLE_TEXT, TacticalUiTheme.TEXT_CAPTION))
	title_row.add_child(_title_label)
	_range_badge_label = TacticalUiTheme.label("Range 1", TacticalUiTheme.TEXT_CAPTION)
	title_row.add_child(_range_badge_label)
	_verdict_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_HEADING)
	heading.add_child(_verdict_label)


func _build_attacker_side(parent: HBoxContainer) -> void:
	var side: VBoxContainer = _add_side(parent)
	var names: Array[Label] = _add_identity(side, "Attacker")
	_atk_name_label = names[0]
	_atk_class_label = names[1]
	_atk_role_label = names[2]
	_atk_role_label.text = "Attacks"
	_atk_mark_holder = _atk_name_label.get_parent().get_child(0) as HBoxContainer
	_atk_hp_label = _add_hp_row(side)
	_atk_hp_bar = _add_hp_gauge(side)
	var odds: Array[Label] = _add_odds(side)
	_atk_dmg_label = odds[0]
	_atk_hit_label = odds[1]
	_atk_crit_label = odds[2]
	_atk_as_label = odds[3]
	side.add_child(TacticalUiTheme.rule())

	var weapon_row: HBoxContainer = _add_weapon_row(side)
	_atk_weapon_icon = weapon_row.get_child(0) as TextureRect
	_atk_weapon_label = weapon_row.get_child(1).get_child(0) as Label
	_atk_weapon_uses_label = weapon_row.get_child(1).get_child(1) as Label
	var arrows: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	arrows.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weapon_row.add_child(arrows)
	_atk_prev_weapon_btn = _add_arrow_button(arrows, "←", "Previous weapon", _on_prev_weapon_pressed)
	_atk_next_weapon_btn = _add_arrow_button(arrows, "→", "Next weapon", _on_next_weapon_pressed)

	var notes: VBoxContainer = _add_notes(side)
	_atk_badges_hbox = notes.get_child(0) as HFlowContainer
	_atk_high_ground_label = notes.get_child(1).get_child(0) as Label
	_atk_high_ground_panel = _atk_high_ground_label
	_atk_support_label = notes.get_child(1).get_child(1) as Label
	_atk_support_panel = _atk_support_label
	_atk_skills_flow = notes.get_child(2) as HFlowContainer


func _build_defender_side(parent: HBoxContainer) -> void:
	var side: VBoxContainer = _add_side(parent)
	var names: Array[Label] = _add_identity(side, "Defender")
	_def_name_label = names[0]
	_def_class_label = names[1]
	_def_counter_tag_label = names[2]
	_def_mark_holder = _def_name_label.get_parent().get_child(0) as HBoxContainer
	_def_hp_label = _add_hp_row(side)
	_def_hp_bar = _add_hp_gauge(side)
	var odds: Array[Label] = _add_odds(side)
	_def_dmg_label = odds[0]
	_def_hit_label = odds[1]
	_def_crit_label = odds[2]
	_def_as_label = odds[3]
	side.add_child(TacticalUiTheme.rule())

	var weapon_row: HBoxContainer = _add_weapon_row(side)
	_def_weapon_icon = weapon_row.get_child(0) as TextureRect
	_def_weapon_label = weapon_row.get_child(1).get_child(0) as Label
	_def_weapon_uses_label = weapon_row.get_child(1).get_child(1) as Label

	var notes: VBoxContainer = _add_notes(side)
	_def_badges_hbox = notes.get_child(0) as HFlowContainer
	_def_high_ground_label = notes.get_child(1).get_child(0) as Label
	_def_high_ground_panel = _def_high_ground_label
	_def_support_label = notes.get_child(1).get_child(1) as Label
	_def_support_panel = _def_support_label
	_def_skills_flow = notes.get_child(2) as HFlowContainer


func _add_side(parent: HBoxContainer) -> VBoxContainer:
	var side: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Equal halves, whatever the names in them.
	side.custom_minimum_size.x = 1.0
	parent.add_child(side)
	return side


## Name, class and what the fighter does. Returns those three labels.
func _add_identity(side: VBoxContainer, fallback_name: String) -> Array[Label]:
	var block: VBoxContainer = TacticalUiTheme.column(0)
	side.add_child(block)
	var top: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	block.add_child(top)
	top.add_child(TacticalUiTheme.row(0))
	var name_label: Label = _trimmed(TacticalUiTheme.label(fallback_name, TacticalUiTheme.TEXT_LEAD))
	top.add_child(name_label)
	var bottom: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	block.add_child(bottom)
	var class_label: Label = _trimmed(TacticalUiTheme.label("Class", TacticalUiTheme.TEXT_CAPTION))
	bottom.add_child(class_label)
	var role_label: Label = TacticalUiTheme.label("Counter", TacticalUiTheme.TEXT_CAPTION)
	bottom.add_child(role_label)
	return [name_label, class_label, role_label]


func _add_hp_row(side: VBoxContainer) -> Label:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	side.add_child(line)
	var caption: Label = TacticalUiTheme.label("HP", TacticalUiTheme.TEXT_CAPTION)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(caption)
	var value: Label = TacticalUiTheme.label("20 → 20", TacticalUiTheme.TEXT_LEAD)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	return value


func _add_hp_gauge(side: VBoxContainer) -> ProgressBar:
	var bar: ProgressBar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_M)
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	side.add_child(bar)
	return bar


## The four numbers that decide the exchange, in the same rows on both sides.
func _add_odds(side: VBoxContainer) -> Array[Label]:
	var grid: GridContainer = TacticalUiTheme.facts()
	side.add_child(grid)
	var labels: Array[Label] = []
	for caption: String in ["Damage", "Hit", "Critical", "Speed"]:
		labels.append(TacticalUiTheme.add_fact(grid, caption, "--"))
	labels[0].theme_type_variation = TacticalUiTheme.TEXT_LEAD
	TacticalUiTheme.fact_name_of(labels[0]).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var speed_tip: String = "Attack Speed (SPD minus weight penalty). +4 AS over foe doubles!"
	labels[3].mouse_filter = Control.MOUSE_FILTER_PASS
	labels[3].tooltip_text = speed_tip
	return labels


## Icon, then name over a line of details.
func _add_weapon_row(side: VBoxContainer) -> HBoxContainer:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	side.add_child(line)
	line.add_child(TacticalUiTheme.icon_rect(null, ICON_SIZE))
	var texts: VBoxContainer = TacticalUiTheme.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(texts)
	texts.add_child(_trimmed(TacticalUiTheme.label("Unarmed", TacticalUiTheme.TEXT_STRONG)))
	texts.add_child(_trimmed(TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)))
	return line


## What helps or hurts this side: weapon badges, height, support bond, skills.
func _add_notes(side: VBoxContainer) -> VBoxContainer:
	var notes: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	side.add_child(notes)
	notes.add_child(_make_flow())
	var terrain_and_bond: HFlowContainer = _make_flow()
	terrain_and_bond.visible = true
	notes.add_child(terrain_and_bond)
	for i: int in range(2):
		var note: Label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
		note.mouse_filter = Control.MOUSE_FILTER_PASS
		note.visible = false
		terrain_and_bond.add_child(note)
	notes.add_child(_make_flow())
	return notes


func _make_flow() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.visible = false
	flow.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_M)
	flow.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_XS)
	return flow


func _add_arrow_button(parent: HBoxContainer, arrow: String, tooltip: String, handler: Callable) -> Button:
	var btn: Button = TacticalUiTheme.button(arrow, TacticalUiTheme.BUTTON_SMALL)
	btn.custom_minimum_size.x = TacticalUiTheme.BUTTON_HEIGHT_SMALL
	btn.tooltip_text = tooltip
	btn.pressed.connect(handler)
	parent.add_child(btn)
	UiScreen.wire_press_feedback(btn)
	return btn


## Usable weapons in the attacker's bag; hidden when there is nothing to swap to.
func _build_swap_bar(root: VBoxContainer) -> void:
	var bar: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	bar.visible = false
	_atk_swap_bar = bar
	root.add_child(bar)
	bar.add_child(TacticalUiTheme.rule())
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	bar.add_child(line)
	var caption: Label = TacticalUiTheme.label("Swap weapon (free)", TacticalUiTheme.TEXT_CAPTION)
	caption.custom_minimum_size.y = TacticalUiTheme.BUTTON_HEIGHT_SMALL
	caption.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(caption)
	_atk_swap_chips_hbox = _make_flow()
	_atk_swap_chips_hbox.visible = true
	_atk_swap_chips_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atk_swap_chips_hbox.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_S)
	line.add_child(_atk_swap_chips_hbox)


## A label that takes the free width of its row and ends in "…" when that is too little.
func _trimmed(lbl: Label) -> Label:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl


func _queue_fit() -> void:
	if _fit_pending or not is_inside_tree():
		return
	_fit_pending = true
	_fit_body.call_deferred()


## The fighters' area is as high as its content, or scrolls if the screen has less room.
func _fit_body() -> void:
	_fit_pending = false
	if not _ui_built or not is_inside_tree():
		return
	var rest: float = _panel.get_combined_minimum_size().y - _body_scroll.custom_minimum_size.y
	var room: float = maxf(MIN_BODY_HEIGHT, size.y - 2.0 * TacticalUiTheme.SCREEN_MARGIN - rest)
	var content: float = _body_holder.get_combined_minimum_size().y
	# While it scrolls, the bar keeps some distance from the numbers.
	_body_holder.add_theme_constant_override("margin_right", TacticalUiTheme.SPACE_S if content > room else 0)
	var wanted: float = minf(content, room)
	if not is_equal_approx(_body_scroll.custom_minimum_size.y, wanted):
		_body_scroll.custom_minimum_size.y = wanted


func _populate_empty_state() -> void:
	_range_badge_label.text = "Range --"
	_verdict_label.text = "No target"
	_tint(_verdict_label, TacticalUiTheme.BONE_DIM)
	_title_label.text = TITLE_TEXT
	_atk_name_label.text = "—"
	_atk_class_label.text = ""
	_def_name_label.text = "—"
	_def_class_label.text = ""
	_def_counter_tag_label.text = "No counter"
	_atk_weapon_icon.texture = null
	_atk_weapon_label.text = "Unarmed"
	_atk_weapon_uses_label.text = ""
	_def_weapon_icon.texture = null
	_def_weapon_label.text = "Unarmed"
	_def_weapon_uses_label.text = ""
	for flow: HFlowContainer in [_atk_badges_hbox, _def_badges_hbox, _atk_skills_flow, _def_skills_flow]:
		_clear_children(flow)
		flow.visible = false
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
	_atk_hp_bar.value = 0.0
	_def_hp_bar.value = 0.0
	for lbl: Label in [_atk_hp_label, _def_hp_label]:
		lbl.text = NO_VALUE
		_tint(lbl, TacticalUiTheme.BONE_DIM)
	_set_odds([_atk_dmg_label, _atk_hit_label, _atk_crit_label, _atk_as_label], false, NO_VALUE, 0, 0, 0, 0, 0)
	_set_odds([_def_dmg_label, _def_hit_label, _def_crit_label, _def_as_label], false, NO_VALUE, 0, 0, 0, 0, 0)
	_atk_as_label.text = NO_VALUE
	_def_as_label.text = NO_VALUE
	_confirm_btn.disabled = true
	_update_high_ground_badges(0.0)
	_update_support_bond_badges(null)


func _populate_weapon_box(
	icon_rect: TextureRect,
	name_label: Label,
	uses_label: Label,
	badges_box: HFlowContainer,
	weapon_def: ItemDef,
	weapon_inst: ItemInstance,
	triangle_val: int,
	is_effective: bool,
	expected_strikes: int = 0
) -> void:
	_clear_children(badges_box)

	if weapon_def != null:
		icon_rect.texture = IconLibrary.get_shown_icon(IconLibrary.get_item_icon(weapon_def), ICON_SIZE)
		name_label.text = weapon_def.name
		var rng_str: String = "%d" % weapon_def.min_range if weapon_def.min_range == weapon_def.max_range else "%d-%d" % [weapon_def.min_range, weapon_def.max_range]
		var uses_str: String = ""
		if weapon_inst != null and not weapon_inst.is_infinite():
			uses_str = "%d/%d" % [weapon_inst.uses, weapon_def.max_uses]
		elif weapon_def.max_uses >= 0:
			uses_str = "%d/%d" % [weapon_def.max_uses, weapon_def.max_uses]
		uses_label.text = "Mt %d • Wt %d • Rng %s" % [weapon_def.might, weapon_def.weight, rng_str]
		if not uses_str.is_empty():
			uses_label.text += " • " + uses_str
	else:
		icon_rect.texture = null
		name_label.text = "Unarmed"
		uses_label.text = "No usable weapon"

	if triangle_val > 0:
		_add_badge(badges_box, "tri_up", "Advantage", TacticalUiTheme.GREEN)
	elif triangle_val < 0:
		_add_badge(badges_box, "tri_down", "Disadvantage", TacticalUiTheme.RED)
	if is_effective:
		_add_badge(badges_box, "effective", "Effective", TacticalUiTheme.GREEN)
	if (
		weapon_def != null
		and weapon_inst != null
		and not weapon_inst.is_infinite()
		and weapon_inst.uses > 0
		and expected_strikes > 0
		and weapon_inst.uses <= expected_strikes
	):
		_add_badge(badges_box, "", "Breaks", TacticalUiTheme.RED)
	badges_box.visible = badges_box.get_child_count() > 0


## A short coloured remark with an optional icon.
func _add_badge(badges_box: HFlowContainer, icon_id: String, text: String, color: Color) -> void:
	var badge: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	if icon_id != "":
		var icon_size: float = ARROW_ICON_SIZE if icon_id.begins_with("tri_") else TAG_ICON_SIZE
		badge.add_child(TacticalUiTheme.icon_rect(IconLibrary.get_badge_icon(icon_id), icon_size))
	var lbl: Label = TacticalUiTheme.label(text, TacticalUiTheme.TEXT_CAPTION)
	_tint(lbl, color)
	badge.add_child(lbl)
	badges_box.add_child(badge)
	_animate_badge_pill(badge)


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

			var chip_btn: Button = TacticalUiTheme.button(bag_def.name, TacticalUiTheme.BUTTON_SMALL)
			chip_btn.icon = IconLibrary.get_shown_icon(IconLibrary.get_item_icon(bag_def), TAG_ICON_SIZE)
			chip_btn.add_theme_constant_override("icon_max_width", int(TAG_ICON_SIZE))
			chip_btn.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_XS)
			chip_btn.size_flags_horizontal = Control.SIZE_FILL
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


func _populate_skills(flow: HFlowContainer, skill_ids: Array[String], registry: DataRegistry) -> void:
	_clear_children(flow)
	flow.visible = not skill_ids.is_empty()
	for skill_id: String in skill_ids:
		var skill_def: SkillDef = registry.get_skill_def(skill_id) if registry != null else null
		var skill_name: String = skill_def.name if skill_def != null else skill_id.capitalize()
		var lbl: Label = TacticalUiTheme.label("✦ %s" % skill_name, TacticalUiTheme.TEXT_CAPTION)
		_tint(lbl, TacticalUiTheme.BONE)
		lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		lbl.tooltip_text = skill_def.description if skill_def != null else ""
		flow.add_child(lbl)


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

	if not _can_attack:
		lbl.text = "%d / %d" % [hp_before, safe_max]
		_tint(lbl, TacticalUiTheme.BONE)
	elif hp_after <= 0 and hp_before > 0:
		lbl.text = "%d → 0  (KO!)" % hp_before
		_tint(lbl, TacticalUiTheme.RED)
	else:
		lbl.text = "%d → %d" % [hp_before, hp_after]
		_tint(lbl, TacticalUiTheme.BONE)
	TacticalUiTheme.set_gauge_color(bar, TacticalUiTheme.health_color(float(clamped_after) / float(safe_max)))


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
		parts.append("Bond %s" % rank)
	else:
		parts.append("Bond")
	if hit != 0:
		parts.append(_format_support_stat(hit, "Hit"))
	if avoid != 0:
		parts.append(_format_support_stat(avoid, "Avo"))
	if crit != 0:
		parts.append(_format_support_stat(crit, "Crit"))
	return "  ".join(parts)


func _set_support_bond_note(note: Control, lbl: Label, text: String) -> void:
	lbl.text = text.strip_edges()
	note.tooltip_text = "Support Bond bonus" if lbl.text != "" else ""
	note.visible = lbl.text != ""
	_tint(lbl, TacticalUiTheme.GREEN)


func _update_support_bond_badges(forecast: Variant) -> void:
	if _atk_support_panel == null or _def_support_panel == null:
		return
	var atk_rank: String = _read_forecast_string(forecast, "attacker_support_rank").to_upper()
	var atk_hit: int = _read_forecast_int(forecast, "attacker_support_hit")
	var atk_avoid: int = _read_forecast_int(forecast, "attacker_support_avoid")
	var atk_crit: int = _read_forecast_int(forecast, "attacker_support_crit")
	var atk_text: String = _format_support_bond_text(atk_rank, atk_hit, atk_avoid, atk_crit)
	_set_support_bond_note(_atk_support_panel, _atk_support_label, atk_text)

	var def_rank: String = _read_forecast_string(forecast, "defender_support_rank").to_upper()
	var def_hit: int = _read_forecast_int(forecast, "defender_support_hit")
	var def_avoid: int = _read_forecast_int(forecast, "defender_support_avoid")
	var def_crit: int = _read_forecast_int(forecast, "defender_support_crit")
	var def_text: String = _format_support_bond_text(def_rank, def_hit, def_avoid, def_crit)
	_set_support_bond_note(_def_support_panel, _def_support_label, def_text)


func _update_high_ground_badges(elev_diff: float) -> void:
	_atk_high_ground_panel.visible = absf(elev_diff) >= HIGH_GROUND_THRESHOLD
	_def_high_ground_panel.visible = elev_diff <= -HIGH_GROUND_THRESHOLD
	if elev_diff >= HIGH_GROUND_THRESHOLD:
		_set_high_ground_note(_atk_high_ground_label, true, "+Hit / +Dmg high ground advantage")
	elif elev_diff <= -HIGH_GROUND_THRESHOLD:
		_set_high_ground_note(_atk_high_ground_label, false, "-Hit attacking uphill")
		_set_high_ground_note(_def_high_ground_label, true, "+Hit / +Dmg defender on high ground")


func _set_high_ground_note(lbl: Label, is_advantage: bool, tooltip: String) -> void:
	lbl.text = "High ground ▲" if is_advantage else "Uphill ▼"
	lbl.tooltip_text = tooltip
	_tint(lbl, TacticalUiTheme.GREEN if is_advantage else TacticalUiTheme.RED)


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
		child.queue_free()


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
	for badges_box: HFlowContainer in [_atk_badges_hbox, _def_badges_hbox]:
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
