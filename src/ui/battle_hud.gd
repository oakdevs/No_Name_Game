class_name BattleHud
extends Control
## Battle HUD, built from TacticalUiTheme components.
## Read-only observer of UnitInstance/TerrainDef/InputConfig; emits intent signals only.
##
## Left column: turn and commands, objective, unit card. Right column: map, combat log,
## terrain card. Bottom centre: key hints. Top centre: messages that come and go.
## Only controls catch the mouse, so clicks on plain information reach the board.

signal end_turn_clicked()
## Pressed on the same button as End turn, while another faction is moving.
signal skip_phase_clicked()
signal rollback_clicked()
signal danger_zone_clicked()
signal pause_clicked()
signal rotate_left_clicked()
signal rotate_right_clicked()
signal inspect_clicked()
signal return_to_title_clicked()
signal restart_battle_clicked()
signal minimap_tile_clicked(tile: Vector2i)
signal quick_rollback_requested()

const GROUP: StringName = &"battle_hud"
## Smallest widths of the columns. A skin with larger text gets wider ones, see _size_columns().
const LEFT_COLUMN_WIDTH: float = 336.0
const RIGHT_COLUMN_WIDTH: float = 216.0
const MINIMAP_MAX_SIZE: Vector2 = Vector2(200.0, 120.0)
const MINIMAP_MIN_HEIGHT: float = 80.0
const MINIMAP_PANEL_HEIGHT: float = 176.0
const UNIT_PORTRAIT_SIZE: float = 60.0
const UNIT_MARK_GAP: int = 6
const MESSAGE_WIDTH: float = 336.0
const VIEW_ARROW_WIDTH: float = 28.0
const COMBAT_LOG_MAX_ENTRIES: int = 30
const COMBAT_LOG_PANEL_HEIGHT: float = 200.0
const COMBAT_LOG_MIN_HEIGHT: float = 104.0
const RESULT_WIDTH: float = 560.0
const RESULT_FACT_NAME_WIDTH: float = 96.0
## Confirm presses left over from skipping the ending must not press a result button.
const RESULT_INPUT_DELAY_MSEC: int = 500
const PHASE_BANNER_FADE_IN: float = 0.22
const PHASE_BANNER_HOLD: float = 1.15
const PHASE_BANNER_FADE_OUT: float = 0.32
## While others move, messages are kept short: nobody has to choose anything yet.
const PHASE_BANNER_BRIEF_HOLD: float = 0.45
const XP_BRIEF_FILL: float = 0.34
const XP_BRIEF_HOLD: float = 0.5
const MESSAGE_CLEAR_TIME: float = 0.12
## The same times as the bars on the board (UnitView.HP_RUN_TIME and so on).
const CARD_HEALTH_RUN: float = 0.25
const CARD_HEALTH_REST_HOLD: float = 0.2
const CARD_HEALTH_REST_TIME: float = 0.2
const CARD_HEALTH_REST_COLOR: Color = Color("#f6ead0")
const DEFAULT_REPLAY_BANNER_TEXT: String = "REPLAY MODE • Esc: Exit"

static var _portrait_texture_cache: Dictionary = {}


var _ui_built: bool = false
var _left_width: float = LEFT_COLUMN_WIDTH
var _right_width: float = RIGHT_COLUMN_WIDTH
## The last update of each kind, by method name, to show the same after a rebuild.
var _shown: Dictionary = {}

# Turn, unit counts and commands
var _turn_panel: PanelContainer = null
var _faction_badge_panel: PanelContainer = null
var _faction_badge_label: Label = null
var _turn_number_label: Label = null
var _ready_count_label: Label = null
var _player_count_label: Label = null
var _ally_count_label: Label = null
var _enemy_count_label: Label = null
var _end_turn_btn: Button = null
var _rollback_btn: Button = null
var _danger_zone_btn: Button = null
var _combat_log_btn: Button = null
var _pause_btn: Button = null

# Combat log, hidden until opened
var _combat_log_panel: PanelContainer = null
var _combat_log_scroll: ScrollContainer = null
var _combat_log_list: VBoxContainer = null
var _combat_log_entries: PackedStringArray = PackedStringArray()
var _combat_log_open: bool = false

# Minimap and view buttons
var _minimap_panel: PanelContainer = null
var _minimap_toggle_btn: Button = null
var _minimap_frame: PanelContainer = null
var _minimap_canvas: _MinimapCanvas = null
var _minimap_collapsed: bool = false
var _rotate_left_btn: Button = null
var _rotate_right_btn: Button = null
var _inspect_btn: Button = null

# Unit card
var _unit_card_panel: PanelContainer = null
var _unit_portrait_frame: PanelContainer = null
var _unit_portrait_rect: TextureRect = null
var _unit_mark_slot: HBoxContainer = null
var _unit_name_label: Label = null
var _unit_level_label: Label = null
var _unit_class_label: Label = null
var _unit_status_label: Label = null
var _unit_hp_bar: ProgressBar = null
var _unit_hp_value_label: Label = null
var _unit_xp_row: HBoxContainer = null
var _unit_xp_bar: ProgressBar = null
var _unit_xp_value_label: Label = null
var _unit_gear_flow: HFlowContainer = null
var _unit_loadout_label: Label = null
var _unit_uses_label: Label = null
var _unit_move_label: Label = null
var _unit_weight_label: Label = null
var _unit_weight_name: Label = null
var _unit_status_pills_flow: HFlowContainer = null
var _last_unit_movement_type: String = ""
var _card_unit_id: String = ""
## Health the card shows or is running to, and the pale rest behind the fill while it runs.
var _card_health: int = 0
var _card_health_rest: float = 0.0
var _card_health_tween: Tween = null

# Terrain card. The *_label members of the facts are their value cells.
var _terrain_card_panel: PanelContainer = null
var _terrain_color_mark: ColorRect = null
var _terrain_name_label: Label = null
var _terrain_pos_label: Label = null
var _terrain_avoid_label: Label = null
var _terrain_def_label: Label = null
var _terrain_res_label: Label = null
var _terrain_elev_label: Label = null
var _terrain_cost_label: Label = null
var _terrain_heal_label: Label = null
var _terrain_hp_box: VBoxContainer = null
var _terrain_hp_label: Label = null
var _terrain_hp_dest_label: Label = null
var _terrain_hp_bar: ProgressBar = null
var _terrain_preview_panel: PanelContainer = null
var _terrain_preview_label: Label = null

# Key hints
var _hints_panel: PanelContainer = null
var _hints_flow: HFlowContainer = null

# Messages at the top centre. Each is placed below the ones already showing.
var _top_messages: Array[Control] = []
## Those of them that are fading out early. New ones may take their place at once.
var _leaving_messages: Array[Control] = []
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null

var _xp_banner_panel: PanelContainer = null
var _xp_banner_name_label: Label = null
var _xp_banner_gain_label: Label = null
var _xp_banner_bar: ProgressBar = null
var _xp_banner_value_label: Label = null
var _xp_banner_tween: Tween = null

var _level_up_panel: PanelContainer = null
var _level_up_title_label: Label = null
var _level_up_chips_flow: GridContainer = null
var _level_up_tween: Tween = null

var _phase_banner_panel: PanelContainer = null
var _phase_banner_title: Label = null
var _phase_banner_subtitle: Label = null
var _phase_tween: Tween = null
var _phase_banner_time: float = 0.0
var _phase_banner_speed: float = 1.0

# Objective
var _objective_panel: PanelContainer = null
var _objective_line: BoxContainer = null
var _objective_mark: ColorRect = null
var _objective_notes: HBoxContainer = null
var _objective_fog_label: Label = null
var _objective_state_label: Label = null
var _objective_label: Label = null
var _objective_progress_row: HBoxContainer = null
var _objective_progress_name: Label = null
var _objective_progress_label: Label = null
var _objective_telegraph_label: Label = null
var _reinforcement_telegraph_text: String = ""

var _replay_banner_panel: PanelContainer = null
var _replay_banner_label: Label = null
var _replay_hint_label: Label = null
var _replay_banner_active: bool = false
var _replay_banner_text: String = ""

var _reinforcements_panel: PanelContainer = null
var _reinforcements_label: Label = null
var _reinforcements_tween: Tween = null

# Victory / defeat
var _result_overlay: ColorRect = null
var _result_band: PanelContainer = null
var _result_title_label: Label = null
var _result_summary_label: Label = null
var _result_facts: GridContainer = null
var _result_rank_panel: HBoxContainer = null
var _result_rank_label: Label = null
var _result_badges: Array[String] = []
var _result_badge_names: Array[String] = []
var _result_detail: String = ""
var _result_rollback_btn: Button = null
var _result_restart_btn: Button = null
var _result_title_btn: Button = null
var _result_can_rollback: bool = false
var _result_focus_index: int = 0
var _result_shown_msec: int = 0

# Last known battle values, reused when only part of the HUD is refreshed.
var _last_state: BattleState = null
var _last_turn_number: int = 1
var _last_turn_faction: String = "player"
var _last_player_alive: int = 0
var _last_ally_alive: int = 0
var _last_enemy_alive: int = 0
var _last_can_rollback: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(GROUP)
	UiScreen.follow_skin(self, _rebuild_for_skin)


func _ready() -> void:
	_ensure_ui_built()


## Builds the HUD again in the new look and shows the same battle values. Passing messages
## such as the phase banner are dropped; they would be gone in a second anyway.
func _rebuild_for_skin() -> void:
	if not _ui_built:
		return
	for tween: Tween in [
		_toast_tween, _xp_banner_tween, _level_up_tween, _phase_tween, _reinforcements_tween, _card_health_tween,
	] as Array[Tween]:
		UiScreen.kill_tween(tween)
	_leaving_messages.clear()
	_card_unit_id = ""
	var result_focus: int = _result_focus_index
	var result_shown_msec: int = _result_shown_msec
	UiScreen.remove_children(self)
	_top_messages.clear()
	_ui_built = false
	_ensure_ui_built()
	# The unit card comes before the terrain card, whose movement cost depends on it.
	for method: StringName in [
		&"update_turn_info", &"update_minimap", &"update_unit_card", &"update_terrain_card",
		&"update_control_hints", &"update_objective", &"update_reinforcement_telegraph",
		&"set_replay_banner", &"show_battle_result", &"set_result_can_rollback", &"set_result_badges",
	] as Array[StringName]:
		if _shown.has(method):
			callv(method, _shown[method] as Array)
	_result_focus_index = result_focus
	_result_shown_msec = result_shown_msec


func update_turn_info(
	turn_number: int,
	faction: String,
	player_alive: int,
	enemy_alive: int,
	can_rollback: bool,
	danger_on: bool,
	ally_alive: int = 0,
	ready_player: int = -1
) -> void:
	_shown[&"update_turn_info"] = [
		turn_number, faction, player_alive, enemy_alive, can_rollback, danger_on, ally_alive, ready_player,
	]
	_ensure_ui_built()

	_last_turn_number = maxi(1, turn_number)
	_turn_number_label.text = "Turn %d" % _last_turn_number
	_faction_badge_label.text = "%s phase" % _get_faction_display_name(faction)
	_faction_badge_panel.add_theme_stylebox_override("panel", _make_band_style(faction))

	_last_turn_faction = faction.strip_edges().to_lower()
	_last_player_alive = maxi(0, player_alive)
	_last_ally_alive = maxi(0, ally_alive)
	_last_enemy_alive = maxi(0, enemy_alive)
	var resolved_ready: int = ready_player
	if _last_turn_faction == "player":
		if resolved_ready < 0 and _last_state != null:
			resolved_ready = _count_ready_players(_last_state)
		if resolved_ready < 0:
			resolved_ready = _last_player_alive
	_update_unit_counts(maxi(0, resolved_ready))

	_last_can_rollback = can_rollback
	_refresh_turn_buttons()
	_danger_zone_btn.theme_type_variation = (
		TacticalUiTheme.BUTTON_DANGER_ON if danger_on else TacticalUiTheme.BUTTON_SMALL
	)


## End turn becomes Skip while another faction moves. A replay has neither.
func _refresh_turn_buttons() -> void:
	var is_player_phase: bool = _last_turn_faction == "player"
	_end_turn_btn.text = "End turn" if is_player_phase else "Skip"
	_end_turn_btn.visible = not _replay_banner_active
	_end_turn_btn.disabled = _replay_banner_active
	_rollback_btn.visible = not _replay_banner_active
	_rollback_btn.disabled = _replay_banner_active or not _last_can_rollback or not is_player_phase
	_pause_btn.disabled = not is_player_phase and not _replay_banner_active


func _update_unit_counts(ready_player: int) -> void:
	if _enemy_count_label == null:
		return
	var is_player_phase: bool = _last_turn_faction == "player"
	(_ready_count_label.get_parent() as Control).visible = is_player_phase
	(_player_count_label.get_parent() as Control).visible = not is_player_phase
	(_ally_count_label.get_parent() as Control).visible = _last_ally_alive > 0
	_ready_count_label.text = "%d/%d" % [clampi(ready_player, 0, _last_player_alive), _last_player_alive]
	_player_count_label.text = str(_last_player_alive)
	_ally_count_label.text = str(_last_ally_alive)
	_enemy_count_label.text = str(_last_enemy_alive)
	_refresh_objective_progress()


func _count_ready_players(state: BattleState) -> int:
	if state == null:
		return 0
	var count: int = 0
	for unit: UnitInstance in state.get_faction_units("player", true):
		if unit != null and unit.alive and not unit.has_acted:
			count += 1
	return count


func update_minimap(
	state: BattleState,
	cursor_tile: Vector2i,
	fog_visible_tiles: Array[Vector2i] = [],
	fog_explored_tiles: Array[Vector2i] = [],
	fog_enabled: bool = false
) -> void:
	_ensure_ui_built()
	_shown[&"update_minimap"] = [state, cursor_tile, fog_visible_tiles, fog_explored_tiles, fog_enabled]
	if state == null or state.grid == null or state.grid.width <= 0 or state.grid.height <= 0:
		_minimap_panel.visible = false
		return

	var grid: TacticalGrid = state.grid
	_minimap_panel.visible = true

	var inside: Vector4 = TacticalUiTheme.box_padding("card") + TacticalUiTheme.box_padding("minimap")
	var fit_scale: float = minf(
		minf(MINIMAP_MAX_SIZE.x, _right_width - inside.x - inside.z) / float(grid.width),
		_minimap_max_height() / float(grid.height)
	)
	var target_size: Vector2 = Vector2(
		maxf(16.0, _even(floorf(float(grid.width) * fit_scale) - 1.0)),
		maxf(16.0, _even(floorf(float(grid.height) * fit_scale) - 1.0))
	)
	if not _minimap_canvas.custom_minimum_size.is_equal_approx(target_size):
		_minimap_canvas.custom_minimum_size = target_size

	_minimap_canvas.update_snapshot(
		state,
		cursor_tile,
		fog_visible_tiles,
		fog_explored_tiles,
		fog_enabled
	)
	_last_state = state
	if _last_turn_faction == "player":
		_update_unit_counts(_count_ready_players(state))


## Skins with a heavy frame get a smaller map, so that its panel covers no more of the board.
func _minimap_max_height() -> float:
	var around: Vector4 = TacticalUiTheme.box_padding("card") + TacticalUiTheme.box_padding("minimap")
	var buttons: float = float(TacticalUiTheme.button_height(TacticalUiTheme.BUTTON_SMALL) + TacticalUiTheme.SPACE_S)
	return clampf(MINIMAP_PANEL_HEIGHT - around.y - around.w - buttons, MINIMAP_MIN_HEIGHT, MINIMAP_MAX_SIZE.y)


## before holds values from before the fight that is being shown, which has already changed the
## unit: "hp", "xp" and "level"; "hp_gain" is the maximum health a level-up in that fight added.
## run_card_health() then lets the health follow the fight.
func update_unit_card(unit: UnitInstance, registry: DataRegistry, before: Dictionary = {}) -> void:
	_ensure_ui_built()
	_shown[&"update_unit_card"] = [unit, registry, before]
	_inspect_btn.disabled = unit == null
	if unit == null:
		_unit_card_panel.visible = false
		_card_unit_id = ""
		_last_unit_movement_type = ""
		_update_unit_status_pills(null)
		return

	_unit_card_panel.visible = true
	_clear_children(_unit_mark_slot)
	_unit_mark_slot.add_child(TacticalUiTheme.faction_mark(unit.faction))
	_last_unit_movement_type = unit.get_movement_type(registry)
	_update_unit_portrait(unit, registry)

	_unit_name_label.text = unit.display_name if unit.display_name != "" else unit.unit_id
	_fit_unit_name()
	_unit_level_label.text = "Lv %d" % maxi(1, int(before.get("level", unit.level)))

	var class_name_text: String = unit.active_class_id
	if registry != null:
		var cdef: ClassDef = registry.get_class_def(unit.active_class_id)
		if cdef != null and cdef.name != "":
			class_name_text = cdef.name
	_unit_class_label.text = class_name_text

	# has_acted is only reset when a faction's own phase starts, so it says nothing about
	# the factions that are waiting.
	var is_moving_faction: bool = unit.faction.strip_edges().to_lower() == _last_turn_faction
	var is_fallen: bool = not unit.alive and int(before.get("hp", 0)) <= 0
	_unit_status_label.visible = is_moving_faction or is_fallen
	if is_fallen:
		_unit_status_label.text = "Defeated"
	else:
		_unit_status_label.text = "Acted" if unit.has_acted else "Ready"

	var max_hp: int = maxi(1, unit.get_max_hp(registry) - int(before.get("hp_gain", 0)))
	var cur_hp: int = clampi(int(before.get("hp", unit.hp)), 0, max_hp)
	var is_running_there: bool = (
		_card_unit_id == unit.unit_id and _card_health == cur_hp and _unit_hp_bar.max_value == float(max_hp)
		and _card_health_tween != null and _card_health_tween.is_valid()
	)
	_card_unit_id = unit.unit_id
	if not is_running_there:
		UiScreen.kill_tween(_card_health_tween)
		_unit_hp_bar.max_value = float(max_hp)
		_card_health = cur_hp
		_set_card_health_rest(0.0)
		_show_card_health(float(cur_hp))

	_unit_xp_row.visible = unit.faction.strip_edges().to_lower() == "player"
	var cur_xp: int = clampi(int(before.get("xp", unit.xp)), 0, 100)
	_unit_xp_bar.value = float(cur_xp)
	_unit_xp_value_label.text = "%d/100" % cur_xp

	var weapon: ItemInstance = unit.get_equipped_weapon()
	_unit_loadout_label.text = "Unarmed"
	_unit_uses_label.text = ""
	if weapon != null:
		var w_def: ItemDef = registry.get_item_def(weapon.item_id) if registry != null else null
		_unit_loadout_label.text = w_def.name if (w_def != null and w_def.name != "") else weapon.item_id
		if weapon.is_infinite():
			_unit_uses_label.text = "∞"
		else:
			var max_uses: int = w_def.max_uses if (w_def != null and w_def.max_uses > 0) else weapon.uses
			_unit_uses_label.text = "%d/%d" % [weapon.uses, max_uses]

	_unit_move_label.text = str(unit.get_effective_mov(registry))
	_unit_weight_label.text = str(unit.get_equipped_weight(registry))
	var too_heavy: bool = unit.is_encumbered(registry)
	_unit_weight_name.text = "Heavy" if too_heavy else "Weight"
	_fit_gear_line()
	_unit_weight_label.add_theme_color_override(
		"font_color", TacticalUiTheme.HEALTH_MID if too_heavy else TacticalUiTheme.BONE
	)

	_update_unit_status_pills(unit)


## Unit on the card, or "" while there is none.
func get_card_unit_id() -> String:
	return _card_unit_id


## Lets the health on the card run to a new value, together with the bar on the board.
func run_card_health(hp: int, speed: float = 1.0) -> void:
	if _card_unit_id == "" or not _unit_card_panel.visible:
		return
	var goal: int = clampi(hp, 0, int(_unit_hp_bar.max_value))
	if goal == _card_health:
		return
	_card_health = goal
	UiScreen.kill_tween(_card_health_tween)
	if not UiScreen.can_animate(self):
		_set_card_health_rest(0.0)
		_show_card_health(float(goal))
		return
	_set_card_health_rest(maxf(_card_health_rest, _unit_hp_bar.value))
	_card_health_tween = create_tween()
	_card_health_tween.set_speed_scale(maxf(speed, 0.01))
	_card_health_tween.tween_method(_show_card_health, _unit_hp_bar.value, float(goal), CARD_HEALTH_RUN) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_card_health_tween.tween_interval(CARD_HEALTH_REST_HOLD)
	_card_health_tween.tween_method(_set_card_health_rest, _card_health_rest, float(goal), CARD_HEALTH_REST_TIME)


func _show_card_health(hp: float) -> void:
	_unit_hp_bar.value = hp
	_unit_hp_value_label.text = "%d/%d" % [roundi(hp), int(_unit_hp_bar.max_value)]
	TacticalUiTheme.set_gauge_color(_unit_hp_bar, TacticalUiTheme.health_color(hp / _unit_hp_bar.max_value))
	if hp <= 0.0:
		_unit_status_label.text = "Defeated"
		_unit_status_label.visible = true


func _set_card_health_rest(hp: float) -> void:
	_card_health_rest = hp
	_unit_hp_bar.queue_redraw()


## Drawn over the gauge: the health just lost, between the fill and where it was before.
func _draw_card_health_rest() -> void:
	if _card_health_rest <= _unit_hp_bar.value:
		return
	var frame: Vector4 = TacticalUiTheme.box_padding("gauge")
	var width: float = _unit_hp_bar.size.x - frame.x - frame.z
	var from: float = width * _unit_hp_bar.value / _unit_hp_bar.max_value
	var to: float = width * _card_health_rest / _unit_hp_bar.max_value
	_unit_hp_bar.draw_rect(
		Rect2(frame.x + from, frame.y, to - from, _unit_hp_bar.size.y - frame.y - frame.w), CARD_HEALTH_REST_COLOR
	)


func _update_unit_portrait(unit: UnitInstance, registry: DataRegistry) -> void:
	if _unit_portrait_rect == null or _unit_portrait_frame == null:
		return
	var portrait_id: String = unit.portrait_id.strip_edges()
	var sprite_id: String = unit.sprite_id.strip_edges()
	if registry != null and unit.character_id != "":
		var char_def: CharacterDef = registry.get_character_def(unit.character_id)
		if char_def != null:
			if portrait_id == "":
				portrait_id = char_def.portrait_id.strip_edges()
			if sprite_id == "":
				sprite_id = char_def.sprite_id.strip_edges()
	var tex: Texture2D = _resolve_unit_portrait_texture(portrait_id, sprite_id)
	TacticalUiTheme.show_portrait(_unit_portrait_rect, tex, _portrait_size())
	var has_tex: bool = tex != null
	_unit_portrait_rect.visible = has_tex
	_unit_portrait_frame.visible = has_tex


static func _resolve_unit_portrait_texture(portrait_id: String, sprite_id: String = "") -> Texture2D:
	var candidates: Array[String] = []
	var pid: String = portrait_id.strip_edges()
	var sid: String = sprite_id.strip_edges()
	if pid != "":
		candidates.append("res://assets/portraits/%s.png" % pid)
		if not pid.begins_with("portrait_"):
			candidates.append("res://assets/portraits/portrait_%s.png" % pid)
	if sid != "":
		candidates.append("res://assets/sprites/%s.png" % sid)
		if not sid.begins_with("unit_"):
			candidates.append("res://assets/sprites/unit_%s.png" % sid)
	for path: String in candidates:
		if _portrait_texture_cache.has(path):
			var cached: Variant = _portrait_texture_cache[path]
			if cached is Texture2D:
				return cached as Texture2D
			continue
		if not ResourceLoader.exists(path):
			continue
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			var tex: Texture2D = loaded as Texture2D
			_portrait_texture_cache[path] = tex
			return tex
	return null


func get_unit_portrait_texture() -> Texture2D:
	if _unit_portrait_rect == null:
		return null
	return _unit_portrait_rect.texture


func update_terrain_card(
	terrain: TerrainDef,
	elevation: float,
	tile_pos: Vector2i,
	tile_hp: int = 0,
	tile_max_hp: int = 0,
	attack_preview: Dictionary = {},
	movement_type: String = ""
) -> void:
	_ensure_ui_built()
	_shown[&"update_terrain_card"] = [
		terrain, elevation, tile_pos, tile_hp, tile_max_hp, attack_preview, movement_type,
	]
	if terrain == null:
		_terrain_card_panel.visible = false
		return

	_terrain_card_panel.visible = true
	_terrain_color_mark.color = terrain.get_color()
	_terrain_name_label.text = terrain.name if terrain.name != "" else terrain.id
	_terrain_pos_label.text = "%d, %d" % [tile_pos.x, tile_pos.y]
	_fit_terrain_name()
	_terrain_avoid_label.text = "%+d" % terrain.avoid
	_terrain_def_label.text = "%+d" % terrain.def
	_terrain_res_label.text = "%+d" % terrain.res
	_terrain_elev_label.text = "%.1f" % elevation

	# Movement cost for the hovered/selected unit's movement type (or infantry default)
	var resolved_movement: String = movement_type.strip_edges()
	if resolved_movement == "":
		resolved_movement = _last_unit_movement_type.strip_edges()
	if resolved_movement == "":
		resolved_movement = "infantry"
	var move_cost: int = terrain.get_move_cost(resolved_movement)
	_terrain_cost_label.text = "Blocked" if move_cost < 0 else str(move_cost)
	TacticalUiTheme.fact_name_of(_terrain_cost_label).text = "Cost" if move_cost >= 0 else ""

	TacticalUiTheme.show_fact(_terrain_heal_label, terrain.heal_pct != 0)
	TacticalUiTheme.fact_name_of(_terrain_heal_label).text = "Heals" if terrain.heal_pct > 0 else "Burns"
	_terrain_heal_label.text = "%d%%" % absi(terrain.heal_pct)

	_terrain_hp_box.visible = tile_max_hp > 0
	if tile_max_hp > 0:
		var clamped_hp: int = clampi(tile_hp, 0, tile_max_hp)
		_terrain_hp_label.text = "%d/%d" % [clamped_hp, tile_max_hp]
		TacticalUiTheme.show_fact(_terrain_hp_dest_label, terrain.destroyed_terrain != "")
		_terrain_hp_dest_label.text = _format_terrain_id_name(terrain.destroyed_terrain)
		_terrain_hp_bar.max_value = float(tile_max_hp)
		_terrain_hp_bar.value = float(clamped_hp)
		TacticalUiTheme.set_gauge_color(
			_terrain_hp_bar, TacticalUiTheme.health_color(float(clamped_hp) / float(tile_max_hp))
		)

	# Terrain strike / transition preview banner
	if not attack_preview.is_empty():
		_terrain_preview_panel.visible = true
		_terrain_preview_label.text = _format_terrain_preview(attack_preview, terrain, tile_hp, tile_max_hp)
	else:
		_terrain_preview_panel.visible = false


func update_control_hints(config: InputConfig, active_device: String) -> void:
	_ensure_ui_built()
	_shown[&"update_control_hints"] = [config, active_device]
	var cfg: InputConfig = config if config != null else InputConfig.new()
	var dev: String = active_device if active_device != "" else InputRouter.DEVICE_KEYBOARD

	var key_dev: String = InputRouter.DEVICE_KEYBOARD if dev == InputRouter.DEVICE_MOUSE else dev
	var hints: Array[PackedStringArray] = []
	if dev == InputRouter.DEVICE_MOUSE:
		hints.append(PackedStringArray(["LMB", "Select"]))
		hints.append(PackedStringArray([cfg.format_action_hint("cancel", dev), "Cancel"]))
	else:
		hints.append(PackedStringArray([cfg.format_action_hint("confirm", dev), "Select"]))
		hints.append(PackedStringArray([cfg.format_action_hint("cancel", dev), "Cancel"]))
	hints.append(PackedStringArray([cfg.format_action_hint("inspect", key_dev), "Inspect"]))
	for pair: Array in [
		[_rotate_left_btn, "Rotate the view left", "camera_rot_left"],
		[_rotate_right_btn, "Rotate the view right", "camera_rot_right"],
		[_pause_btn, "Pause, settings and saving", "pause"],
	]:
		(pair[0] as Button).tooltip_text = "%s (%s)" % [pair[1], cfg.format_action_hint(pair[2] as String, key_dev)]

	_clear_children(_hints_flow)
	for hint: PackedStringArray in hints:
		_hints_flow.add_child(TacticalUiTheme.key_hint(hint[0], hint[1]))
	_fit_hints_panel()


## One line, as wide as its text and centred between the columns. When not everything fits,
## the last hints go first; those actions also have buttons on the HUD.
func _fit_hints_panel() -> void:
	var pad: Vector4 = TacticalUiTheme.box_padding("slim")
	var free: float = _center_width() - pad.x - pad.z
	var content: float = -float(TacticalUiTheme.SPACE_L)
	for child: Node in _hints_flow.get_children():
		var hint: Control = child as Control
		var wide: float = hint.get_combined_minimum_size().x + TacticalUiTheme.SPACE_L
		hint.visible = content + wide <= free
		if hint.visible:
			content += wide
		else:
			free = 0.0
	var half: float = ceilf((content + pad.x + pad.z) * 0.5)
	var middle: float = roundf((_left_width - _right_width) * 0.5)
	if TacticalUiTheme.is_pixel_skin():
		half = _even(half)
		middle = _even(middle) + _center_shift(size.x)
	_hints_panel.offset_left = middle - half
	_hints_panel.offset_right = middle + half


func append_combat_log(line: String) -> void:
	_ensure_ui_built()
	var clean_line: String = line.strip_edges()
	if clean_line == "":
		return
	_combat_log_entries.append(clean_line)
	while _combat_log_entries.size() > COMBAT_LOG_MAX_ENTRIES:
		_combat_log_entries.remove_at(0)
	_rebuild_combat_log_entries()


func clear_combat_log() -> void:
	_ensure_ui_built()
	_combat_log_entries = PackedStringArray()
	_rebuild_combat_log_entries()


func toggle_combat_log() -> void:
	set_combat_log_visible(not _combat_log_open)


func set_combat_log_visible(show: bool) -> void:
	_ensure_ui_built()
	_combat_log_open = show
	if _combat_log_panel != null:
		_combat_log_panel.visible = show
	if show:
		_scroll_log_to_newest()


func is_combat_log_open() -> bool:
	return _combat_log_open


func get_combat_log_entries() -> PackedStringArray:
	return _combat_log_entries.duplicate()


func _rebuild_combat_log_entries() -> void:
	if _combat_log_list == null:
		return
	_clear_children(_combat_log_list)
	for entry: String in _combat_log_entries:
		var line_label: Label = TacticalUiTheme.paragraph(entry, TacticalUiTheme.TEXT_CAPTION)
		line_label.add_theme_color_override("font_color", TacticalUiTheme.BONE)
		_combat_log_list.add_child(line_label)


## Wrapped lines get their height a frame late, and none while the log is hidden, so this
## also runs whenever the scroll range changes.
func _scroll_log_to_newest() -> void:
	_combat_log_scroll.set_deferred("scroll_vertical", int(_combat_log_scroll.get_v_scroll_bar().max_value))


static func get_unit_status_effects(unit: UnitInstance) -> Variant:
	if unit == null:
		return null
	var raw: Variant = unit.get("status_effects")
	if raw == null and unit.has_meta("status_effects"):
		raw = unit.get_meta("status_effects")
	return raw


static func parse_status_effects(raw: Variant) -> Array[Dictionary]:
	var parsed: Array[Dictionary] = []
	if raw == null:
		return parsed
	var items: Array = []
	if raw is Array:
		items = raw as Array
	elif raw is Dictionary:
		var raw_map: Dictionary = raw as Dictionary
		for key: Variant in raw_map.keys():
			items.append({
				"id": String(key),
				"turns": int(raw_map[key]),
			})
	else:
		return parsed

	for raw_entry: Variant in items:
		var status_id: String = ""
		var turns: int = 0
		if raw_entry is Dictionary:
			var entry_dict: Dictionary = raw_entry as Dictionary
			status_id = _first_status_string(entry_dict, ["id", "status_id", "type", "effect", "name", "status"])
			turns = _first_status_int(
				entry_dict,
				["turns", "remaining", "duration", "turns_left", "remaining_turns", "turns_remaining"]
			)
		elif raw_entry is String or raw_entry is StringName:
			var entry_text: String = String(raw_entry).strip_edges()
			if entry_text.contains(":"):
				var parts: PackedStringArray = entry_text.split(":")
				status_id = parts[0].strip_edges()
				if parts.size() > 1 and parts[1].strip_edges().is_valid_int():
					turns = int(parts[1].strip_edges())
			else:
				status_id = entry_text
		elif raw_entry is Object:
			var entry_obj: Object = raw_entry as Object
			for id_key: String in ["id", "status_id", "type", "effect", "name"]:
				var id_val: Variant = entry_obj.get(id_key)
				if id_val != null and String(id_val).strip_edges() != "":
					status_id = String(id_val).strip_edges()
					break
			for turns_key: String in ["turns", "remaining", "duration", "turns_left", "remaining_turns"]:
				var turns_val: Variant = entry_obj.get(turns_key)
				if turns_val != null:
					turns = int(turns_val)
					if turns != 0:
						break

		status_id = status_id.strip_edges()
		if status_id == "":
			continue
		var info: Dictionary = _status_display_info(status_id)
		parsed.append({
			"id": status_id.to_lower(),
			"short": String(info.get("short", "STAT")),
			"full": String(info.get("full", status_id.capitalize())),
			"color": info.get("color", TacticalUiTheme.COLOR_ACCENT_GOLD),
			"turns": maxi(0, turns),
		})
	return parsed


static func _first_status_string(entry_dict: Dictionary, keys: Array[String]) -> String:
	for key: String in keys:
		if entry_dict.has(key):
			var value: Variant = entry_dict[key]
			if value != null:
				var text: String = String(value).strip_edges()
				if text != "":
					return text
	return ""


static func _first_status_int(entry_dict: Dictionary, keys: Array[String]) -> int:
	for key: String in keys:
		if entry_dict.has(key):
			var value: Variant = entry_dict[key]
			if value is int or value is float:
				return int(value)
			if value is String and (value as String).strip_edges().is_valid_int():
				return int((value as String).strip_edges())
	return 0


static func _status_display_info(raw_id: String) -> Dictionary:
	var key: String = raw_id.strip_edges().to_lower().replace(" ", "_")
	match key:
		"poison", "poisoned", "psn", "toxic":
			return { "short": "PSN", "full": "Poison", "color": TacticalUiTheme.HEALTH_HIGH }
		"regen", "regeneration", "reg", "healing":
			return { "short": "REG", "full": "Regen", "color": TacticalUiTheme.GREEN }
		"guard_up", "guard+", "guard", "grd+", "defense_up", "def_up", "guarded":
			return { "short": "GRD+", "full": "Guard+", "color": TacticalUiTheme.BLUE }
		"power_up", "power+", "power", "pwr+", "strength_up", "attack_up", "atk_up", "empowered":
			return { "short": "PWR+", "full": "Power+", "color": TacticalUiTheme.HEALTH_MID }
		"slow", "slowed", "slw", "heavy":
			return { "short": "SLW", "full": "Slow", "color": TacticalUiTheme.BONE_DIM }
		"torch", "torchlight", "lit_torch", "tor":
			return { "short": "TOR", "full": "Torch", "color": TacticalUiTheme.TORCHLIGHT }
		_:
			var short_code: String = key.replace("_", " ").to_upper()
			if short_code.length() > 4:
				short_code = short_code.substr(0, 4)
			if short_code == "":
				short_code = "STAT"
			var full_name: String = raw_id.strip_edges().replace("_", " ").capitalize()
			if full_name == "":
				full_name = "Status"
			return { "short": short_code, "full": full_name, "color": TacticalUiTheme.COLOR_ACCENT_GOLD }


static func format_status_short(entry: Dictionary) -> String:
	var text: String = String(entry.get("short", "STAT"))
	var status_id: String = String(entry.get("id", "")).strip_edges().to_lower()
	if status_id == "torch" or status_id == "torchlight" or text.strip_edges().to_lower() == "torch":
		text = "TOR"
	var turns: int = int(entry.get("turns", 0))
	if turns > 0:
		text += " %d" % turns
	return text


static func format_status_full(entry: Dictionary) -> String:
	var text: String = String(entry.get("full", "Status"))
	var status_id: String = String(entry.get("id", "")).strip_edges().to_lower()
	if status_id == "torch" or status_id == "torchlight" or text.strip_edges().to_lower() == "torch":
		text = "Torch"
	var turns: int = int(entry.get("turns", 0))
	if turns > 0:
		text += " (%dt)" % turns
	return text


func _update_unit_status_pills(unit: UnitInstance) -> void:
	if _unit_status_pills_flow == null:
		return
	_clear_children(_unit_status_pills_flow)
	var entries: Array[Dictionary] = parse_status_effects(get_unit_status_effects(unit))
	_unit_status_pills_flow.visible = not entries.is_empty()
	for entry: Dictionary in entries:
		_unit_status_pills_flow.add_child(
			TacticalUiTheme.label(format_status_short(entry), TacticalUiTheme.TEXT_NUMERIC_STRONG)
		)


func show_xp_gain_banner(
	unit_name: String,
	level: int,
	xp_before: int,
	xp_after: int,
	gained: int,
	brief: bool = false
) -> void:
	_ensure_ui_built()
	if _xp_banner_tween != null and _xp_banner_tween.is_valid():
		_xp_banner_tween.kill()

	var clean_name: String = unit_name if unit_name != "" else "Unit"
	var clamped_before: int = clampi(xp_before, 0, 100)
	var clamped_after: int = clampi(xp_after, 0, 100)

	_xp_banner_name_label.text = "%s, Lv %d" % [clean_name, maxi(1, level)]
	_xp_banner_gain_label.text = "+%d XP" % maxi(0, gained)
	_xp_banner_value_label.text = "%d/100" % clamped_after

	_show_top_message(_xp_banner_panel)
	if not is_inside_tree():
		_xp_banner_bar.value = float(clamped_after)
		_xp_banner_panel.modulate.a = 1.0
		return

	_xp_banner_bar.value = float(clamped_before)
	_xp_banner_panel.modulate.a = 0.0
	_xp_banner_tween = create_tween()
	_xp_banner_tween.tween_property(_xp_banner_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if clamped_after < clamped_before or (clamped_before + maxi(0, gained) >= 100 and clamped_after < 100):
		_xp_banner_tween.tween_property(_xp_banner_bar, "value", 100.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_xp_banner_tween.tween_callback(func() -> void:
			if _xp_banner_bar != null:
				_xp_banner_bar.value = 0.0
		)
		_xp_banner_tween.tween_property(_xp_banner_bar, "value", float(clamped_after), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_xp_banner_tween.tween_property(_xp_banner_bar, "value", float(clamped_after), XP_BRIEF_FILL if brief else 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_xp_banner_tween.tween_interval(XP_BRIEF_HOLD if brief else 0.82)
	_xp_banner_tween.tween_property(_xp_banner_panel, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_xp_banner_tween.tween_callback(_hide_xp_gain_banner)


func show_level_up_banner(
	unit_name: String,
	old_level: int,
	new_level: int,
	stat_gains: Dictionary
) -> void:
	_ensure_ui_built()
	if _level_up_tween != null and _level_up_tween.is_valid():
		_level_up_tween.kill()

	var clean_name: String = unit_name if unit_name != "" else "Unit"
	_level_up_title_label.text = "%s   Lv %d → Lv %d" % [
		clean_name,
		maxi(1, old_level),
		maxi(1, new_level),
	]

	_clear_children(_level_up_chips_flow)
	var added_any: bool = false
	var seen_keys: Dictionary = {}

	for stat_key: String in UnitInstance.STAT_KEYS:
		if stat_gains.has(stat_key):
			var gain: int = int(stat_gains[stat_key])
			if gain > 0:
				_add_stat_gain(stat_key, gain)
				added_any = true
			seen_keys[stat_key] = true

	for raw_key: Variant in stat_gains.keys():
		var k: String = String(raw_key)
		if seen_keys.has(k):
			continue
		var extra_gain: int = int(stat_gains[raw_key])
		if extra_gain > 0:
			_add_stat_gain(k, extra_gain)
			added_any = true

	if not added_any:
		_level_up_chips_flow.add_child(TacticalUiTheme.label("No stats improved", TacticalUiTheme.TEXT_CAPTION))

	_show_top_message(_level_up_panel)
	if not is_inside_tree():
		_level_up_panel.modulate.a = 1.0
		return

	_level_up_panel.modulate.a = 0.0
	_level_up_tween = create_tween()
	_level_up_tween.tween_property(_level_up_panel, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_level_up_tween.tween_interval(2.25)
	_level_up_tween.tween_property(_level_up_panel, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_level_up_tween.tween_callback(_hide_level_up_banner)


## Takes away what the last fight gained, so that it does not hang over the next one.
func clear_fight_messages() -> void:
	if not _ui_built:
		return
	for panel: Control in [_xp_banner_panel, _level_up_panel] as Array[Control]:
		if not panel.visible or _leaving_messages.has(panel):
			continue
		UiScreen.kill_tween(_xp_banner_tween if panel == _xp_banner_panel else _level_up_tween)
		if not UiScreen.can_animate(panel):
			panel.visible = false
			continue
		_leaving_messages.append(panel)
		var tween: Tween = create_tween()
		tween.tween_property(panel, "modulate:a", 0.0, MESSAGE_CLEAR_TIME)
		if panel == _xp_banner_panel:
			tween.tween_callback(_hide_xp_gain_banner)
			_xp_banner_tween = tween
		else:
			tween.tween_callback(_hide_level_up_banner)
			_level_up_tween = tween


func is_level_up_showing() -> bool:
	return _level_up_panel != null and _level_up_panel.visible and not _leaving_messages.has(_level_up_panel)


## Seconds until the phase banner is gone.
func get_phase_banner_time_left() -> float:
	if _phase_banner_panel == null or not _phase_banner_panel.visible or _phase_tween == null or not _phase_tween.is_valid():
		return 0.0
	return maxf(0.0, _phase_banner_time - _phase_tween.get_total_elapsed_time()) / _phase_banner_speed


func show_phase_banner(faction: String, turn_number: int, brief: bool = false, speed: float = 1.0) -> void:
	_ensure_ui_built()
	clear_fight_messages()
	if _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()
	var hold: float = PHASE_BANNER_BRIEF_HOLD if brief else PHASE_BANNER_HOLD
	_phase_banner_time = PHASE_BANNER_FADE_IN + hold + PHASE_BANNER_FADE_OUT
	_phase_banner_speed = maxf(speed, 0.01)

	_phase_banner_title.text = "%s phase" % _get_faction_display_name(faction)
	_phase_banner_subtitle.text = "Turn %d" % maxi(1, turn_number)
	_phase_banner_panel.add_theme_stylebox_override("panel", _make_band_style(faction))

	_show_top_message(_phase_banner_panel)
	if not is_inside_tree():
		_phase_banner_panel.modulate.a = 1.0
		return

	_phase_banner_panel.modulate.a = 0.0
	_phase_tween = create_tween()
	_phase_tween.set_speed_scale(_phase_banner_speed)
	_phase_tween.tween_property(_phase_banner_panel, "modulate:a", 1.0, PHASE_BANNER_FADE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_phase_tween.tween_interval(hold)
	_phase_tween.tween_property(_phase_banner_panel, "modulate:a", 0.0, PHASE_BANNER_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_phase_tween.tween_callback(_hide_phase_banner)


func update_objective(summary: Dictionary, fog_enabled: bool = false) -> void:
	_ensure_ui_built()
	_shown[&"update_objective"] = [summary, fog_enabled]
	if summary == null or summary.is_empty():
		if _objective_panel != null:
			_objective_panel.visible = false
		if _objective_fog_label != null:
			_objective_fog_label.visible = false
		return

	var obj_type: String = String(summary.get("type", "rout")).strip_edges().to_lower()
	var label_text: String = String(summary.get("label", "")).strip_edges()
	if label_text == "":
		label_text = _default_objective_label(obj_type)
	var progress_text: String = String(summary.get("progress", "")).strip_edges()
	var completed: bool = bool(summary.get("completed", false))
	var show_fog: bool = fog_enabled or bool(summary.get("fog_of_war", false))

	_objective_panel.visible = true
	_objective_label.text = label_text
	# "Enemies remaining: 4" reads as a label and a value.
	var cut: int = progress_text.find(":")
	_objective_progress_name.text = progress_text.substr(0, cut) if cut > 0 else ""
	_objective_progress_name.visible = cut > 0
	_objective_progress_row.move_child(_objective_progress_name, 0)
	_objective_progress_label.text = progress_text.substr(cut + 1).strip_edges()
	_refresh_objective_progress()
	_objective_state_label.visible = completed
	_objective_fog_label.visible = show_fog
	_objective_mark.color = TacticalUiTheme.HEALTH_HIGH if completed else TacticalUiTheme.GOLD
	_fit_objective_line()


## Progress that only repeats the objective, or the number of enemies above it, stays away.
func _refresh_objective_progress() -> void:
	if not _shown.has(&"update_objective"):
		return
	var summary: Dictionary = (_shown[&"update_objective"] as Array)[0] as Dictionary
	var progress_text: String = String(summary.get("progress", "")).strip_edges()
	var is_enemy_count: bool = (
		_shown.has(&"update_turn_info") and progress_text == "Enemies remaining: %d" % _last_enemy_alive
	)
	var is_shown: bool = (
		progress_text != ""
		and progress_text.to_lower() != _objective_label.text.to_lower()
		and not is_enemy_count
	)
	if _objective_progress_row.visible != is_shown:
		_objective_progress_row.visible = is_shown
		_fit_objective_line()


func _default_objective_label(obj_type: String) -> String:
	match obj_type:
		"defeat_boss":
			return "Defeat the enemy commander"
		"survive_turns":
			return "Survive the enemy assault"
		"seize":
			return "Seize the target tile"
		"rout":
			return "Rout all enemy forces"
		_:
			return "Complete the battle objective"


func update_reinforcement_telegraph(upcoming: Array[Dictionary]) -> void:
	_ensure_ui_built()
	_shown[&"update_reinforcement_telegraph"] = [upcoming]
	_reinforcement_telegraph_text = _describe_next_wave(upcoming)
	_objective_telegraph_label.text = _reinforcement_telegraph_text
	_objective_telegraph_label.visible = _reinforcement_telegraph_text != ""


## "4 enemies arrive after this turn, more after turn 5."
func _describe_next_wave(upcoming: Array[Dictionary]) -> String:
	if upcoming.is_empty():
		return ""
	var soonest: Dictionary = upcoming[0]
	for wave: Dictionary in upcoming:
		if _wave_turn(wave) < _wave_turn(soonest):
			soonest = wave
	var later: Dictionary = {}
	for wave: Dictionary in upcoming:
		if _wave_when(wave) == _wave_when(soonest):
			continue
		if later.is_empty() or _wave_turn(wave) < _wave_turn(later):
			later = wave

	var count: int = _read_reinforcement_count(soonest)
	var many: bool = count != 1
	var who: String = "reinforcements" if many else "reinforcement"
	match String(soonest.get("faction", soonest.get("phase", ""))).strip_edges().to_lower():
		"enemy":
			who = "enemies" if many else "enemy"
		"ally":
			who = "allies" if many else "ally"
	var text: String = "%d %s %s %s" % [count, who, "arrive" if many else "arrives", _wave_when(soonest)]
	if not later.is_empty():
		text += ", more %s" % _wave_when(later)
	return text + "."


## "REINFORCEMENTS — ENEMY (2)" becomes "2 enemies have arrived".
func _describe_arrival(text: String) -> String:
	var pattern: RegEx = RegEx.create_from_string("^REINFORCEMENTS — (ENEMY|ALLY)(?: [(]([0-9]+)[)])?$")
	var found: RegExMatch = pattern.search(text)
	if found == null:
		return TacticalUiTheme.sentence_case(text)
	var side: String = found.get_string(1).to_lower()
	var count: int = int(found.get_string(2))
	if count <= 0:
		return "%s reinforcements have arrived" % side.capitalize()
	if count == 1:
		return "1 %s has arrived" % side
	return "%d %s have arrived" % [count, "enemies" if side == "enemy" else "allies"]


func _wave_turn(wave: Dictionary) -> int:
	return maxi(0, _read_reinforcement_int(wave, ["turn", "turn_number"], 0))


## A wave appears when its phase starts. Other factions move after the player each turn.
func _wave_when(wave: Dictionary) -> String:
	var turn: int = _wave_turn(wave)
	var phase: String = String(wave.get("phase", "")).strip_edges().to_lower()
	if phase == "":
		phase = String(wave.get("faction", "")).strip_edges().to_lower()
	if phase == "player":
		return "at the start of turn %d" % turn
	return "after this turn" if turn <= _last_turn_number else "after turn %d" % turn


func get_reinforcement_telegraph_text() -> String:
	return _reinforcement_telegraph_text


func _read_reinforcement_count(wave: Dictionary) -> int:
	for key: String in ["count", "unit_count", "spawn_count", "reinforcement_count"]:
		if wave.has(key):
			return maxi(0, _read_reinforcement_int(wave, [key], 0))
	for list_key: String in ["spawns", "unit_ids"]:
		var raw: Variant = wave.get(list_key, null)
		if raw is Array:
			return maxi(0, (raw as Array).size())
	return 0


func _read_reinforcement_int(wave: Dictionary, keys: Array[String], fallback: int) -> int:
	for key: String in keys:
		if not wave.has(key):
			continue
		var value: Variant = wave[key]
		if value is int:
			return int(value)
		if value is float:
			return int(value)
		if value is String:
			var text: String = (value as String).strip_edges()
			if text.is_valid_int():
				return text.to_int()
	return fallback


func set_replay_banner(active: bool, text: String = "") -> void:
	_ensure_ui_built()
	_shown[&"set_replay_banner"] = [active, text]
	_replay_banner_active = active
	if active:
		var clean_text: String = text.strip_edges()
		if clean_text == "":
			clean_text = DEFAULT_REPLAY_BANNER_TEXT
		_replay_banner_text = clean_text
		# "REPLAY — Step 3/40  •  Esc: Exit": what is playing, then the way out.
		var parts: PackedStringArray = clean_text.split("•", false, 1)
		_replay_banner_label.text = parts[0].strip_edges().replace("REPLAY MODE", "Replay").replace("REPLAY", "Replay")
		_replay_hint_label.text = parts[1].strip_edges() if parts.size() > 1 else ""
		_replay_hint_label.visible = _replay_hint_label.text != ""
		if not _replay_banner_panel.visible:
			_show_top_message(_replay_banner_panel)
	else:
		_replay_banner_panel.visible = false
	_refresh_turn_buttons()


func is_replay_banner_visible() -> bool:
	_ensure_ui_built()
	return _replay_banner_active and _replay_banner_panel != null and _replay_banner_panel.visible


func get_replay_banner_text() -> String:
	_ensure_ui_built()
	return _replay_banner_text


func show_reinforcements_banner(text: String = "Reinforcements have arrived") -> void:
	_ensure_ui_built()
	if _reinforcements_tween != null and _reinforcements_tween.is_valid():
		_reinforcements_tween.kill()

	var clean_text: String = text.strip_edges()
	if clean_text == "":
		clean_text = "Reinforcements have arrived"
	clean_text = _describe_arrival(clean_text)
	_reinforcements_label.text = clean_text
	var is_ally: bool = clean_text.to_lower().contains("ally") or clean_text.contains("allies")
	_reinforcements_panel.add_theme_stylebox_override("panel", _make_band_style("ally" if is_ally else "enemy"))
	_show_top_message(_reinforcements_panel)

	if not is_inside_tree():
		_reinforcements_panel.modulate.a = 1.0
		return

	_reinforcements_panel.modulate.a = 0.0
	_reinforcements_tween = create_tween()
	_reinforcements_tween.tween_property(_reinforcements_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reinforcements_tween.tween_interval(1.65)
	_reinforcements_tween.tween_property(_reinforcements_panel, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_reinforcements_tween.tween_callback(_hide_reinforcements_banner)


func show_battle_result(
	victory: bool,
	summary: String,
	rank: String = "",
	detail: String = "",
	can_rollback: bool = false,
	badges: Array = []
) -> void:
	_ensure_ui_built()
	_shown[&"show_battle_result"] = [victory, summary, rank, detail, can_rollback, badges]
	set_result_can_rollback(can_rollback)
	_result_title_label.text = "Victory" if victory else "Defeat"
	_result_band.add_theme_stylebox_override("panel", TacticalUiTheme.band_style(
		TacticalUiTheme.BLUE_FIELD if victory else TacticalUiTheme.RED_FIELD,
		TacticalUiTheme.SPACE_L,
		TacticalUiTheme.SPACE_XS
	))
	_result_summary_label.text = summary if summary != "" else (
		"All enemy forces have been routed." if victory else "Your forces have fallen on the field."
	)

	var clean_rank: String = rank.strip_edges().to_upper()
	_result_rank_panel.visible = clean_rank != ""
	_result_rank_label.text = clean_rank
	_result_detail = detail.strip_edges()

	var typed_badges: Array[String] = []
	for entry: Variant in badges:
		if entry is String or entry is StringName:
			typed_badges.append(String(entry))
	set_result_badges(typed_badges)

	_result_overlay.visible = true
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_shown_msec = Time.get_ticks_msec()
	# After a win the next thing to do is leave; after a loss it is to try again.
	var first_btn: Button = _result_title_btn if victory else _result_restart_btn
	_result_focus_index = maxi(0, get_result_nav_buttons().find(first_btn))
	if is_inside_tree():
		UiScreen.focus_deferred(first_btn)


## Label/value rows of the result, in display order.
func get_result_facts() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = TacticalUiTheme.parse_facts(_result_detail)
	if not _result_badge_names.is_empty():
		rows.append(PackedStringArray(["Honours", ", ".join(_result_badge_names)]))
	return rows


func _rebuild_result_facts() -> void:
	_clear_children(_result_facts)
	var rows: Array[PackedStringArray] = get_result_facts()
	_result_facts.visible = not rows.is_empty()
	for fact: PackedStringArray in rows:
		var value: Label = TacticalUiTheme.add_fact(_result_facts, fact[0], fact[1], false)
		TacticalUiTheme.fact_name_of(value).custom_minimum_size.x = RESULT_FACT_NAME_WIDTH


static func format_result_badge(raw: String) -> String:
	var key: String = raw.strip_edges()
	if key.begins_with("★"):
		key = key.substr(1).strip_edges()
	if key == "":
		return ""
	match key.to_lower():
		"no_rollback", "ironman":
			return "Ironman"
		"no_casualties", "no_deaths":
			return "No deaths"
		"speed_clear", "speed":
			return "Speed"
		"trial_clear", "trial":
			return "Trial"
		_:
			return key.replace("_", " ").capitalize()


func set_result_badges(badges: Array[String]) -> void:
	_ensure_ui_built()
	_shown[&"set_result_badges"] = [badges]
	var cleaned: Array[String] = []
	var display: Array[String] = []
	for raw_entry: String in badges:
		var label_text: String = format_result_badge(raw_entry)
		if label_text != "" and not display.has(label_text):
			display.append(label_text)
			cleaned.append(raw_entry.strip_edges())
	_result_badges = cleaned
	_result_badge_names = display
	_rebuild_result_facts()


func get_result_badges() -> Array[String]:
	return _result_badges.duplicate()


func hide_battle_result() -> void:
	_shown.erase(&"show_battle_result")
	if not _ui_built or _result_overlay == null:
		return
	_result_overlay.visible = false
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_result_can_rollback(can: bool) -> void:
	_ensure_ui_built()
	_shown[&"set_result_can_rollback"] = [can]
	_result_can_rollback = can
	if _result_rollback_btn != null:
		_result_rollback_btn.visible = can
		_result_rollback_btn.disabled = not can
		_result_rollback_btn.focus_mode = Control.FOCUS_ALL if can else Control.FOCUS_NONE
	_refresh_result_focus_neighbors()
	var nav_buttons: Array[Button] = get_result_nav_buttons()
	if _result_focus_index < 0 or _result_focus_index >= nav_buttons.size():
		_result_focus_index = maxi(0, nav_buttons.find(_result_restart_btn))


func get_result_nav_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	if _result_rollback_btn != null and _result_rollback_btn.visible and not _result_rollback_btn.disabled:
		buttons.append(_result_rollback_btn)
	if _result_restart_btn != null:
		buttons.append(_result_restart_btn)
	if _result_title_btn != null:
		buttons.append(_result_title_btn)
	return buttons


func get_focused_result_button() -> Button:
	var nav_buttons: Array[Button] = get_result_nav_buttons()
	if nav_buttons.is_empty():
		return null
	var idx: int = clampi(_result_focus_index, 0, nav_buttons.size() - 1)
	return nav_buttons[idx]


func navigate_result_buttons(step: int) -> void:
	_ensure_ui_built()
	var nav_buttons: Array[Button] = get_result_nav_buttons()
	if nav_buttons.is_empty():
		return
	var count: int = nav_buttons.size()
	var current: int = clampi(_result_focus_index, 0, count - 1)
	var next_idx: int = posmod(current + step, count)
	_result_focus_index = next_idx
	var target: Button = nav_buttons[next_idx]
	if is_inside_tree() and target.visible and not target.disabled and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


func _refresh_result_focus_neighbors() -> void:
	var nav_buttons: Array[Button] = get_result_nav_buttons()
	var count: int = nav_buttons.size()
	if count <= 0:
		return
	for i: int in range(count):
		var btn: Button = nav_buttons[i]
		var prev_btn: Button = nav_buttons[(i - 1 + count) % count]
		var next_btn: Button = nav_buttons[(i + 1) % count]
		btn.focus_neighbor_left = btn.get_path_to(prev_btn)
		btn.focus_neighbor_right = btn.get_path_to(next_btn)
		btn.focus_neighbor_top = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)


func _is_result_input_early() -> bool:
	return Time.get_ticks_msec() - _result_shown_msec < RESULT_INPUT_DELAY_MSEC


func _on_result_rollback_pressed() -> void:
	if _is_result_input_early():
		return
	quick_rollback_requested.emit()
	rollback_clicked.emit()


func show_status_toast(text: String) -> void:
	_ensure_ui_built()
	if text == "":
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = text
	_show_top_message(_toast_panel)
	if not is_inside_tree():
		_toast_panel.modulate.a = 1.0
		return

	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_interval(1.75)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.30)
	_toast_tween.tween_callback(_hide_status_toast)


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	theme = TacticalUiTheme.build_theme()
	_size_columns()

	_build_turn_panel()
	# After the turn card: the straps of some objective frames lie over its lower edge.
	_build_objective_panel()
	_build_unit_card()
	_build_minimap()
	_build_combat_log_drawer()
	_build_terrain_card()
	_build_control_hints_bar()
	_build_phase_banner()
	_build_replay_banner()
	_build_reinforcements_banner()
	_build_status_toast()
	_build_xp_gain_banner()
	_build_level_up_banner()
	_build_battle_result_overlay()

	TacticalUiTheme.add_screen_border(self)

	if not _shown.has(&"update_turn_info"):
		update_turn_info(1, "player", 0, 0, false, false, 0)
	if not _shown.has(&"update_control_hints"):
		update_control_hints(InputConfig.new(), InputRouter.DEVICE_KEYBOARD)
	_dock_below(_objective_panel, _turn_panel)
	_turn_panel.minimum_size_changed.connect(_dock_below.bind(_objective_panel, _turn_panel))
	_fit_combat_log()
	_minimap_panel.minimum_size_changed.connect(_fit_combat_log)
	_terrain_card_panel.minimum_size_changed.connect(_fit_combat_log)
	_terrain_card_panel.visibility_changed.connect(_fit_combat_log)
	if not resized.is_connected(_fit_to_window):
		resized.connect(_fit_to_window)


# ---------------------------------------------------------------------------
# Placement
# ---------------------------------------------------------------------------

## The columns are as wide as their button rows need in this skin.
func _size_columns() -> void:
	var gaps: float = 4.0 * TacticalUiTheme.SPACE_XS
	var pad: Vector4 = TacticalUiTheme.box_padding("card")
	var commands: float = -float(TacticalUiTheme.SPACE_XS)
	for text: String in ["Undo", "Danger", "Log", "Menu"]:
		commands += _button_width(text)
	_left_width = _even(maxf(LEFT_COLUMN_WIDTH, maxf(commands + gaps, _status_width()) + pad.x + pad.z))
	var view: float = -float(TacticalUiTheme.SPACE_XS) + 2.0 * VIEW_ARROW_WIDTH + _button_width("Inspect") + _button_width("Hide")
	_right_width = _even(maxf(
		maxf(RIGHT_COLUMN_WIDTH, view + gaps + pad.x + pad.z), _terrain_facts_width("Def")
	))


## Free width between the columns. right_edge is their distance from the screen's right side.
func _center_width() -> float:
	var used: float = _left_width + _right_width + 2.0 * (TacticalUiTheme.screen_margin() + TacticalUiTheme.PANEL_GAP)
	return maxf(size.x, 1280.0) - used


## Width of the widest message that stays clear of both columns when centred on the screen.
func _message_max_width() -> float:
	return 1280.0 - 2.0 * (_left_width + TacticalUiTheme.screen_margin() + TacticalUiTheme.PANEL_GAP)


## A single character needs no air at its sides, only its place in the middle.
static func _center_glyph(btn: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var made: StyleBox = (
			TacticalUiTheme.build_theme().get_stylebox(state, btn.theme_type_variation).duplicate() as StyleBox
		)
		for side: Side in [SIDE_LEFT, SIDE_RIGHT] as Array[Side]:
			made.set_content_margin(side, minf(made.get_margin(side), TacticalUiTheme.SPACE_XS))
		btn.add_theme_stylebox_override(state, made)


## Two sides with two-digit numbers and the button beside them stay on one line.
static func _status_width() -> float:
	var width: float = maxf(_button_width("End turn"), _button_width("Skip"))
	for text: String in ["Ready", "Enemies"]:
		width += TacticalUiTheme.FACTION_MARK_HEIGHT + TacticalUiTheme.text_width(text, TacticalUiTheme.TEXT_CAPTION)
		width += 2.0 * TacticalUiTheme.SPACE_XS
	return width + TacticalUiTheme.SPACE_M + TacticalUiTheme.SPACE_XS + TacticalUiTheme.text_width("5/513", TacticalUiTheme.TEXT_NUMERIC_SMALL)


static func _button_width(text: String) -> float:
	var box: StyleBox = TacticalUiTheme.build_theme().get_stylebox("normal", TacticalUiTheme.BUTTON_SMALL)
	return TacticalUiTheme.text_width(text, TacticalUiTheme.BUTTON_SMALL) + box.get_minimum_size().x


static func _even(value: float) -> float:
	return ceilf(value * 0.5) * 2.0


## Anchors a panel into a screen corner. It grows inwards from there.
func _dock_corner(panel: Control, right: bool, bottom: bool, width: float) -> void:
	var margin: float = float(TacticalUiTheme.screen_margin())
	panel.anchor_left = 1.0 if right else 0.0
	panel.anchor_right = panel.anchor_left
	panel.anchor_top = 1.0 if bottom else 0.0
	panel.anchor_bottom = panel.anchor_top
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	panel.offset_left = -margin if right else margin
	panel.offset_right = panel.offset_left
	panel.offset_top = -margin if bottom else margin
	panel.offset_bottom = panel.offset_top
	panel.custom_minimum_size = Vector2(width, 0.0)
	add_child(panel)


func _dock_below(panel: Control, above: Control) -> void:
	var top: float = above.offset_top + above.get_combined_minimum_size().y + TacticalUiTheme.PANEL_GAP
	panel.offset_top = top
	panel.offset_bottom = top


## The log sits between the map and the terrain card and gives up height when the card grows.
func _fit_combat_log() -> void:
	_dock_below(_combat_log_panel, _minimap_panel)
	var bottom: float = size.y - float(TacticalUiTheme.screen_margin())
	if _terrain_card_panel.visible:
		bottom -= _terrain_card_panel.get_combined_minimum_size().y + TacticalUiTheme.PANEL_GAP
	_combat_log_panel.custom_minimum_size.y = clampf(
		bottom - _combat_log_panel.offset_top, COMBAT_LOG_MIN_HEIGHT, COMBAT_LOG_PANEL_HEIGHT
	)


func _fit_to_window() -> void:
	_fit_combat_log()
	_fit_hints_panel()
	for panel: Control in _top_messages:
		panel.offset_left = _center_shift(size.x)
		panel.offset_right = panel.offset_left


## Moves centred panels of pixel skins onto even units, where the art stays crisp.
static func _center_shift(length: float) -> float:
	return fposmod(roundf(length * 0.5), 2.0) if TacticalUiTheme.is_pixel_skin() else 0.0


func _add_top_message(panel: Control, width: float = 0.0) -> void:
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.offset_left = _center_shift(size.x)
	panel.offset_right = panel.offset_left
	panel.custom_minimum_size = Vector2(width, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	add_child(panel)
	_top_messages.append(panel)


## Shows a top-centre message in the first free space from the top, so messages never
## cover each other and ones already on screen stay put.
func _show_top_message(panel: Control) -> void:
	_leaving_messages.erase(panel)
	var gap: float = TacticalUiTheme.PANEL_GAP
	var height: float = panel.get_combined_minimum_size().y
	var top: float = float(TacticalUiTheme.screen_margin())
	var moved: bool = true
	while moved:
		moved = false
		for other: Control in _top_messages:
			if other == panel or not other.visible or _leaving_messages.has(other):
				continue
			var other_end: float = other.offset_top + other.get_combined_minimum_size().y
			if top < other_end + gap and other.offset_top < top + height + gap:
				top = other_end + gap
				moved = true
	panel.offset_top = top
	panel.offset_bottom = top
	panel.visible = true


## The part of the board that HUD panels leave free, in viewport coordinates. Passing
## messages at the top centre are not counted. Correct from the first frame on, because it
## does not wait for the containers to be laid out.
func get_visible_board_rect() -> Rect2:
	_ensure_ui_built()
	var view: Vector2 = get_viewport_rect().size if is_inside_tree() else size
	if not visible:
		return Rect2(Vector2.ZERO, view)
	var margin: float = float(TacticalUiTheme.screen_margin())
	var left: float = margin + _left_width
	var right: float = view.x
	if _minimap_panel.visible or _combat_log_panel.visible or _terrain_card_panel.visible:
		right -= margin + _right_width
	var top: float = 0.0
	if _replay_banner_panel.visible:
		top = _replay_banner_panel.offset_top + _replay_banner_panel.get_combined_minimum_size().y
	var bottom: float = view.y - margin - _hints_panel.get_combined_minimum_size().y
	return Rect2(left, top, maxf(0.0, right - left), maxf(0.0, bottom - top))


## Containers place their children at the end of a frame. Before that, lines that wrap have no
## height or a far too large one; a second pass uses the heights that the first one found.
static func _lay_out_now(node: Node) -> void:
	if node is Container and (node as Container).visible:
		node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	elif node is Label:
		(node as Label).update_minimum_size()
	for child: Node in node.get_children():
		_lay_out_now(child)


## The places of the panels that lie on the board now, in viewport coordinates. Correct from
## the first frame on, like get_visible_board_rect(), and without passing messages.
func get_covered_rects() -> Array[Rect2]:
	_ensure_ui_built()
	var rects: Array[Rect2] = []
	if not visible:
		return rects
	var view: Vector2 = get_viewport_rect().size if is_inside_tree() else size
	for panel: Control in [
		_turn_panel, _objective_panel, _unit_card_panel, _minimap_panel, _combat_log_panel,
		_terrain_card_panel, _hints_panel, _replay_banner_panel,
	] as Array[Control]:
		if not panel.visible:
			continue
		for step: int in range(2):
			_lay_out_now(panel)
		var needed: Vector2 = panel.get_combined_minimum_size()
		var from: Vector2 = view * Vector2(panel.anchor_left, panel.anchor_top) + Vector2(
			panel.offset_left, panel.offset_top
		)
		var to: Vector2 = view * Vector2(panel.anchor_right, panel.anchor_bottom) + Vector2(
			panel.offset_right, panel.offset_bottom
		)
		var missing: Vector2 = (needed - (to - from)).maxf(0.0)
		match panel.grow_horizontal:
			Control.GROW_DIRECTION_BEGIN:
				from.x -= missing.x
			Control.GROW_DIRECTION_BOTH:
				from.x -= missing.x * 0.5
				to.x += missing.x * 0.5
			_:
				to.x += missing.x
		if panel.grow_vertical == Control.GROW_DIRECTION_BEGIN:
			from.y -= missing.y
		else:
			to.y += missing.y
		rects.append(Rect2(from, to - from))
	return rects


## Where a skin docks the action menu instead of opening it beside the unit: above the unit
## card, or as a bar above the key hints. The free space, in viewport coordinates.
func get_action_menu_dock(as_bar: bool) -> Rect2:
	_ensure_ui_built()
	var board: Rect2 = get_visible_board_rect()
	var gap: float = TacticalUiTheme.PANEL_GAP
	if as_bar:
		return Rect2(board.position.x + gap, board.position.y, board.size.x - 2.0 * gap, board.size.y - gap)
	var top: float = _turn_panel.offset_top + _turn_panel.get_combined_minimum_size().y + gap
	if _objective_panel.visible:
		top = _objective_panel.offset_top + _objective_panel.get_combined_minimum_size().y + gap
	var bottom: float = board.end.y
	if _unit_card_panel.visible:
		bottom = size.y + _unit_card_panel.offset_bottom - _unit_card_panel.get_combined_minimum_size().y - gap
	return Rect2(float(TacticalUiTheme.screen_margin()), top, _left_width, maxf(0.0, bottom - top))


# ---------------------------------------------------------------------------
# Left column
# ---------------------------------------------------------------------------

func _build_turn_panel() -> void:
	_turn_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_turn_panel.name = "TurnPanel"
	_turn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_corner(_turn_panel, false, false, _left_width)

	var rows: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_turn_panel.add_child(rows)

	_faction_badge_panel = PanelContainer.new()
	_faction_badge_panel.name = "PhaseBand"
	_faction_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(_faction_badge_panel)
	var band_row: HBoxContainer = TacticalUiTheme.row()
	_faction_badge_panel.add_child(band_row)
	_faction_badge_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND)
	_faction_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band_row.add_child(_faction_badge_label)
	_turn_number_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND_VALUE)
	band_row.add_child(_turn_number_label)

	var status: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	rows.add_child(status)
	# With three sides on the map they may need a second line.
	var counts: HFlowContainer = HFlowContainer.new()
	counts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counts.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_M)
	counts.add_theme_constant_override("v_separation", 0)
	status.add_child(counts)
	_ready_count_label = TacticalUiTheme.add_faction_stat(counts, "Ready", "", "player")
	_player_count_label = TacticalUiTheme.add_faction_stat(counts, "Players", "", "player")
	_ally_count_label = TacticalUiTheme.add_faction_stat(counts, "Allies", "", "ally")
	_enemy_count_label = TacticalUiTheme.add_faction_stat(counts, "Enemies", "", "enemy")
	for pair: Node in counts.get_children():
		(pair as HBoxContainer).add_theme_constant_override("separation", TacticalUiTheme.SPACE_XS)

	# Apart from the others: it is the one that cannot be undone.
	_end_turn_btn = _add_hud_button(status, "End turn", _on_end_turn_pressed)
	# Fixed, so the row does not shift when the button reads Skip.
	_end_turn_btn.size_flags_horizontal = Control.SIZE_FILL
	_end_turn_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_end_turn_btn.custom_minimum_size.x = maxf(_button_width("End turn"), _button_width("Skip"))
	var commands: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	# The gaps between buttons catch near misses, which would otherwise move a unit.
	commands.mouse_filter = Control.MOUSE_FILTER_STOP
	rows.add_child(commands)
	_rollback_btn = _add_hud_button(commands, "Undo", _on_rollback_pressed)
	_danger_zone_btn = _add_hud_button(commands, "Danger", _on_danger_zone_pressed)
	_danger_zone_btn.tooltip_text = "Show every tile the enemy can attack"
	_combat_log_btn = _add_hud_button(commands, "Log", _on_combat_log_pressed)
	_pause_btn = _add_hud_button(commands, "Menu", _on_pause_pressed)


func _add_hud_button(parent: Container, text: String, handler: Callable) -> Button:
	var btn: Button = TacticalUiTheme.button(text, TacticalUiTheme.BUTTON_SMALL)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(handler)
	parent.add_child(btn)
	return btn


## One line while objective and progress fit beside each other, else two.
func _build_objective_panel() -> void:
	_objective_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_OBJECTIVE)
	_objective_panel.name = "ObjectivePanel"
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.visible = false
	_dock_corner(_objective_panel, false, false, _left_width)

	var marked: HBoxContainer = TacticalUiTheme.row()
	_objective_panel.add_child(marked)
	_objective_mark = TacticalUiTheme.tick_mark(TacticalUiTheme.GOLD)
	_objective_mark.name = "ObjectiveMark"
	_objective_mark.size_flags_vertical = Control.SIZE_FILL
	marked.add_child(_objective_mark)

	var column: VBoxContainer = TacticalUiTheme.column(0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marked.add_child(column)
	_objective_line = BoxContainer.new()
	_objective_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_line.add_theme_constant_override("separation", 0)
	column.add_child(_objective_line)
	_objective_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_STRONG)
	_objective_label.name = "ObjectiveLabel"
	_objective_line.add_child(_objective_label)

	_objective_notes = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	_objective_line.add_child(_objective_notes)
	_objective_progress_row = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	_objective_notes.add_child(_objective_progress_row)
	_objective_progress_name = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	_objective_progress_row.add_child(_objective_progress_name)
	_objective_progress_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_SMALL)
	_objective_progress_label.name = "ObjectiveProgressLabel"
	_objective_progress_row.add_child(_objective_progress_label)
	_objective_state_label = TacticalUiTheme.label("Complete", TacticalUiTheme.TEXT_NUMERIC_SMALL)
	_objective_state_label.name = "ObjectiveStateLabel"
	_objective_state_label.visible = false
	_objective_notes.add_child(_objective_state_label)
	_objective_fog_label = TacticalUiTheme.label("Fog", TacticalUiTheme.TEXT_CAPTION)
	_objective_fog_label.name = "ObjectiveFogLabel"
	_objective_fog_label.visible = false
	_objective_notes.add_child(_objective_fog_label)

	_objective_telegraph_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	_objective_telegraph_label.name = "ReinforcementTelegraphLabel"
	_objective_telegraph_label.visible = false
	column.add_child(_objective_telegraph_label)


func _fit_objective_line() -> void:
	var pad: Vector4 = TacticalUiTheme.box_padding("objective")
	var free: float = _left_width - pad.x - pad.z - TacticalUiTheme.STRIPE_WIDTH - TacticalUiTheme.SPACE_S
	var notes: float = _objective_notes.get_combined_minimum_size().x
	var text: float = TacticalUiTheme.text_width(_objective_label.text, TacticalUiTheme.TEXT_STRONG)
	if text + TacticalUiTheme.SPACE_M + notes > free and _objective_progress_name.text == "Enemies remaining":
		# "8 left" says the same in half the width.
		_objective_progress_name.text = "left"
		_objective_progress_row.move_child(_objective_progress_name, 1)
		notes = _objective_notes.get_combined_minimum_size().x
	_objective_notes.visible = notes > 0.0
	_objective_line.vertical = notes > 0.0 and text + TacticalUiTheme.SPACE_M + notes > free
	_objective_notes.size_flags_horizontal = Control.SIZE_FILL


func _build_unit_card() -> void:
	_unit_card_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_unit_card_panel.name = "UnitCard"
	_unit_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_card_panel.visible = false
	_dock_corner(_unit_card_panel, false, true, _left_width)

	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_unit_card_panel.add_child(column)
	var top: HBoxContainer = TacticalUiTheme.row(_portrait_gap())
	column.add_child(top)

	_unit_portrait_rect = TextureRect.new()
	_unit_portrait_rect.name = "UnitPortrait"
	_unit_portrait_rect.custom_minimum_size = Vector2(_portrait_size(), _portrait_size())
	_unit_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_unit_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_portrait_rect.visible = false
	_unit_portrait_frame = TacticalUiTheme.framed(_unit_portrait_rect, TacticalUiTheme.FRAME_PORTRAIT)
	_unit_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_portrait_frame.visible = false
	top.add_child(_unit_portrait_frame)

	var info: VBoxContainer = TacticalUiTheme.column(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(info)

	var name_row: HBoxContainer = TacticalUiTheme.row(UNIT_MARK_GAP)
	info.add_child(name_row)
	_unit_mark_slot = TacticalUiTheme.row(0)
	name_row.add_child(_unit_mark_slot)
	_unit_name_label = _make_trimmed_label(TacticalUiTheme.TEXT_SUBHEADING)
	name_row.add_child(_unit_name_label)

	var class_row: HBoxContainer = TacticalUiTheme.row()
	info.add_child(class_row)
	_unit_class_label = _make_trimmed_label(TacticalUiTheme.TEXT_CAPTION)
	class_row.add_child(_unit_class_label)
	_unit_status_label = TacticalUiTheme.label("Ready", TacticalUiTheme.TEXT_CAPTION)
	class_row.add_child(_unit_status_label)
	_unit_level_label = TacticalUiTheme.label("Lv 1", TacticalUiTheme.TEXT_NUMERIC_SMALL)
	class_row.add_child(_unit_level_label)

	var hp_row: HBoxContainer = _make_gauge_row("HP")
	info.add_child(hp_row)
	_unit_hp_bar = hp_row.get_child(1) as ProgressBar
	_unit_hp_bar.draw.connect(_draw_card_health_rest)
	_unit_hp_value_label = hp_row.get_child(2) as Label
	_unit_xp_row = _make_gauge_row("XP")
	info.add_child(_unit_xp_row)
	_unit_xp_bar = _unit_xp_row.get_child(1) as ProgressBar
	_unit_xp_value_label = _unit_xp_row.get_child(2) as Label
	TacticalUiTheme.set_gauge_color(_unit_xp_bar, TacticalUiTheme.XP)

	# Move and Weight go to a line of their own when the weapon's name needs the width.
	var gear: HFlowContainer = HFlowContainer.new()
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_S)
	gear.add_theme_constant_override("v_separation", 0)
	column.add_child(gear)
	_unit_gear_flow = gear
	var weapon_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	weapon_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear.add_child(weapon_row)
	_unit_loadout_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_STRONG)
	weapon_row.add_child(_unit_loadout_label)
	_unit_uses_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC)
	weapon_row.add_child(_unit_uses_label)
	var burden: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	gear.add_child(burden)
	_unit_move_label = TacticalUiTheme.add_stat(burden, "Move", "5")
	_unit_weight_label = TacticalUiTheme.add_stat(burden, "Weight", "0")
	_unit_weight_name = _unit_weight_label.get_parent().get_child(0) as Label

	_unit_status_pills_flow = HFlowContainer.new()
	_unit_status_pills_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_status_pills_flow.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_L)
	_unit_status_pills_flow.add_theme_constant_override("v_separation", 0)
	_unit_status_pills_flow.visible = false
	column.add_child(_unit_status_pills_flow)


## The wide pixel font needs some of the portrait's room for the longest names.
static func _portrait_size() -> float:
	return UNIT_PORTRAIT_SIZE - 8.0 if TacticalUiTheme.is_pixel_skin() else UNIT_PORTRAIT_SIZE


static func _portrait_gap() -> int:
	return TacticalUiTheme.SPACE_S if TacticalUiTheme.is_pixel_skin() else TacticalUiTheme.SPACE_M


## "Wt", as in the item lists, saves the second line where "Weight" is just too long for the first.
func _fit_gear_line() -> void:
	var pad: Vector4 = TacticalUiTheme.box_padding("card")
	var free: float = _left_width - pad.x - pad.z - TacticalUiTheme.SPACE_S
	for part: Node in _unit_gear_flow.get_children():
		free -= (part as Control).get_combined_minimum_size().x
	if free >= 0.0 or _unit_weight_name.text != "Weight":
		return
	var saved: float = TacticalUiTheme.text_width("Weight", TacticalUiTheme.TEXT_CAPTION) \
		- TacticalUiTheme.text_width("Wt", TacticalUiTheme.TEXT_CAPTION)
	if free + saved >= 0.0:
		_unit_weight_name.text = "Wt"


## Long names use the text font, and at last the place of the faction mark as well.
func _fit_unit_name() -> void:
	var frame: Vector4 = TacticalUiTheme.box_padding("portrait")
	var pad: Vector4 = TacticalUiTheme.box_padding("card")
	var free: float = _left_width - pad.x - pad.z
	if _unit_portrait_frame.visible:
		free -= _portrait_size() + frame.x + frame.z + _portrait_gap()
	var mark: float = _unit_mark_slot.get_child(0).get_combined_minimum_size().x + UNIT_MARK_GAP
	_unit_mark_slot.visible = true
	_unit_name_label.theme_type_variation = TacticalUiTheme.TEXT_SUBHEADING
	if TacticalUiTheme.text_width(_unit_name_label.text, TacticalUiTheme.TEXT_SUBHEADING) + mark <= free:
		return
	_unit_name_label.theme_type_variation = TacticalUiTheme.TEXT_STRONG
	_unit_mark_slot.visible = (
		TacticalUiTheme.text_width(_unit_name_label.text, TacticalUiTheme.TEXT_STRONG) + mark <= free
	)


## Like a long unit name, a long terrain name uses the text font, and at last the place of the
## colour mark as well.
func _fit_terrain_name() -> void:
	_terrain_color_mark.visible = true
	for variation: StringName in [
		TacticalUiTheme.TEXT_SUBHEADING, TacticalUiTheme.TEXT_STRONG, TacticalUiTheme.TEXT_BODY,
	] as Array[StringName]:
		_terrain_name_label.theme_type_variation = variation
		if TacticalUiTheme.text_width(_terrain_name_label.text, variation) <= _terrain_name_width():
			return
	_terrain_color_mark.visible = false


## Width left for the name between the colour mark and the position.
func _terrain_name_width() -> float:
	var pad: Vector4 = TacticalUiTheme.box_padding("card")
	var free: float = (
		_right_width - pad.x - pad.z - TacticalUiTheme.SPACE_S
		- TacticalUiTheme.text_width(_terrain_pos_label.text, TacticalUiTheme.TEXT_CAPTION)
	)
	if _terrain_color_mark.visible:
		free -= _terrain_color_mark.get_combined_minimum_size().x + TacticalUiTheme.SPACE_S
	return free


## Takes the free width of its row and ends in an ellipsis when the text is longer.
func _make_trimmed_label(variation: StringName) -> Label:
	var lbl: Label = TacticalUiTheme.label("", variation)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl


## Name, gauge and value in columns shared by every gauge on the card.
func _make_gauge_row(gauge_name: String) -> HBoxContainer:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	var name_label: Label = TacticalUiTheme.label(gauge_name, TacticalUiTheme.TEXT_CAPTION)
	name_label.custom_minimum_size.x = maxf(
		TacticalUiTheme.text_width("HP", TacticalUiTheme.TEXT_CAPTION),
		TacticalUiTheme.text_width("XP", TacticalUiTheme.TEXT_CAPTION)
	)
	line.add_child(name_label)
	line.add_child(TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S))
	var value_label: Label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_SMALL)
	value_label.custom_minimum_size.x = TacticalUiTheme.text_width("100/100", TacticalUiTheme.TEXT_NUMERIC_SMALL)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value_label)
	return line


# ---------------------------------------------------------------------------
# Right column
# ---------------------------------------------------------------------------

func _build_minimap() -> void:
	_minimap_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_minimap_panel.name = "MinimapPanel"
	_minimap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_panel.visible = false
	_dock_corner(_minimap_panel, true, false, _right_width)

	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_minimap_panel.add_child(column)
	var view_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	view_row.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(view_row)
	_rotate_left_btn = _add_hud_button(view_row, "←", rotate_left_clicked.emit)
	_rotate_right_btn = _add_hud_button(view_row, "→", rotate_right_clicked.emit)
	for arrow: Button in [_rotate_left_btn, _rotate_right_btn] as Array[Button]:
		arrow.size_flags_horizontal = Control.SIZE_FILL
		arrow.custom_minimum_size.x = VIEW_ARROW_WIDTH
		_center_glyph(arrow)
	_inspect_btn = _add_hud_button(view_row, "Inspect", inspect_clicked.emit)
	_inspect_btn.tooltip_text = "Show everything about the unit in the unit card"
	_inspect_btn.disabled = true
	_minimap_toggle_btn = _add_hud_button(view_row, "", _on_minimap_toggle_pressed)
	_minimap_toggle_btn.tooltip_text = "Show or hide the map"
	_minimap_toggle_btn.size_flags_horizontal = Control.SIZE_FILL
	_minimap_toggle_btn.custom_minimum_size.x = maxf(_button_width("Hide"), _button_width("Map"))

	_minimap_canvas = _MinimapCanvas.new()
	_minimap_canvas.custom_minimum_size = MINIMAP_MAX_SIZE
	_minimap_canvas.tile_clicked.connect(_on_minimap_tile_clicked)
	_minimap_frame = TacticalUiTheme.framed(_minimap_canvas, TacticalUiTheme.FRAME_MINIMAP)
	_minimap_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_minimap_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_minimap_frame)
	_show_minimap_state()


func _build_combat_log_drawer() -> void:
	_combat_log_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_combat_log_panel.name = "CombatLogPanel"
	# The log scrolls, so it is a control and keeps the mouse.
	_combat_log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_combat_log_panel.visible = _combat_log_open
	_dock_corner(_combat_log_panel, true, false, _right_width)
	_combat_log_panel.custom_minimum_size.y = COMBAT_LOG_PANEL_HEIGHT

	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_combat_log_panel.add_child(column)
	var header: HBoxContainer = TacticalUiTheme.row()
	column.add_child(header)
	var title_label: Label = TacticalUiTheme.label("Combat log", TacticalUiTheme.TEXT_CAPTION)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_btn: Button = _add_hud_button(header, "Hide", set_combat_log_visible.bind(false))
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END

	_combat_log_scroll = ScrollContainer.new()
	_combat_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_combat_log_scroll.get_v_scroll_bar().changed.connect(_scroll_log_to_newest)
	column.add_child(_combat_log_scroll)
	_combat_log_list = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_combat_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_log_scroll.add_child(_combat_log_list)
	_rebuild_combat_log_entries()


func _make_tight_facts() -> GridContainer:
	var grid: GridContainer = TacticalUiTheme.facts()
	grid.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_S)
	grid.add_theme_constant_override("v_separation", 0)
	return grid


## Width the terrain card needs for its widest values, with this name for the defence bonus.
func _terrain_facts_width(defence: String) -> float:
	var pad: Vector4 = TacticalUiTheme.box_padding("card")
	var names: float = 0.0
	var values: float = 0.0
	for fact: PackedStringArray in [["Height", "10.0"], ["Heals", "10%"], ["Burns", "10%"]]:
		names = maxf(names, TacticalUiTheme.text_width(fact[0], TacticalUiTheme.TEXT_FACT_NAME))
		values = maxf(values, TacticalUiTheme.text_width(fact[1], TacticalUiTheme.TEXT_NUMERIC))
	var ground: float = names + values
	return pad.x + pad.z + ground + 2.0 * TacticalUiTheme.SPACE_S + TacticalUiTheme.SPACE_M \
		+ maxf(
			TacticalUiTheme.text_width("Avoid", TacticalUiTheme.TEXT_FACT_NAME),
			TacticalUiTheme.text_width(defence, TacticalUiTheme.TEXT_FACT_NAME)
		) \
		+ TacticalUiTheme.text_width("+20", TacticalUiTheme.TEXT_NUMERIC)


func _build_terrain_card() -> void:
	_terrain_card_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_terrain_card_panel.name = "TerrainCard"
	_terrain_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_card_panel.visible = false
	_dock_corner(_terrain_card_panel, true, true, _right_width)

	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_terrain_card_panel.add_child(column)
	var header: HBoxContainer = TacticalUiTheme.row()
	column.add_child(header)
	# Same colour as this terrain on the minimap.
	_terrain_color_mark = TacticalUiTheme.tick_mark(TacticalUiTheme.BONE_DIM)
	_terrain_color_mark.custom_minimum_size.x = TacticalUiTheme.SPACE_M
	_terrain_color_mark.custom_minimum_size.y = TacticalUiTheme.SPACE_M
	header.add_child(_terrain_color_mark)
	_terrain_name_label = _make_trimmed_label(TacticalUiTheme.TEXT_SUBHEADING)
	header.add_child(_terrain_name_label)
	_terrain_pos_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	header.add_child(_terrain_pos_label)

	var facts: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	column.add_child(facts)
	var bonuses: GridContainer = _make_tight_facts()
	facts.add_child(bonuses)
	_terrain_avoid_label = TacticalUiTheme.add_fact(bonuses, "Avoid", "+0")
	var is_narrow: bool = _terrain_facts_width("Defence") > _right_width
	_terrain_def_label = TacticalUiTheme.add_fact(bonuses, "Def" if is_narrow else "Defence", "+0")
	_terrain_res_label = TacticalUiTheme.add_fact(bonuses, "Res" if is_narrow else "Resist", "+0")
	var ground_column: VBoxContainer = TacticalUiTheme.column(0)
	ground_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_child(ground_column)
	# In a table of its own: "Blocked" is wide and must not push the other values out.
	var cost: GridContainer = _make_tight_facts()
	ground_column.add_child(cost)
	_terrain_cost_label = TacticalUiTheme.add_fact(cost, "Cost", "1")
	_terrain_cost_label.name = "TerrainCostLabel"
	var ground: GridContainer = _make_tight_facts()
	ground_column.add_child(ground)
	_terrain_elev_label = TacticalUiTheme.add_fact(ground, "Height", "0.0")
	_terrain_heal_label = TacticalUiTheme.add_fact(ground, "Heals", "")
	TacticalUiTheme.show_fact(_terrain_heal_label, false)

	_terrain_hp_box = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_terrain_hp_box.visible = false
	column.add_child(_terrain_hp_box)
	_terrain_hp_box.add_child(TacticalUiTheme.rule())
	var structure: GridContainer = _make_tight_facts()
	_terrain_hp_box.add_child(structure)
	_terrain_hp_label = TacticalUiTheme.add_fact(structure, "Structure", "")
	_terrain_hp_dest_label = TacticalUiTheme.add_fact(structure, "Breaks into", "")
	_terrain_hp_dest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_terrain_hp_bar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S)
	_terrain_hp_box.add_child(_terrain_hp_bar)

	_terrain_preview_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	_terrain_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_preview_panel.visible = false
	column.add_child(_terrain_preview_panel)
	_terrain_preview_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_STRONG)
	_terrain_preview_panel.add_child(_terrain_preview_label)


# ---------------------------------------------------------------------------
# Bottom centre
# ---------------------------------------------------------------------------

func _build_control_hints_bar() -> void:
	_hints_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_SLIM)
	_hints_panel.name = "HintsPanel"
	_hints_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_panel.anchor_left = 0.5
	_hints_panel.anchor_right = 0.5
	_hints_panel.anchor_top = 1.0
	_hints_panel.anchor_bottom = 1.0
	_hints_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints_panel.offset_top = -float(TacticalUiTheme.screen_margin())
	_hints_panel.offset_bottom = -float(TacticalUiTheme.screen_margin())
	add_child(_hints_panel)

	_hints_flow = HFlowContainer.new()
	_hints_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_hints_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_flow.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_L)
	_hints_flow.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_XS)
	_hints_panel.add_child(_hints_flow)


# ---------------------------------------------------------------------------
# Messages at the top centre
# ---------------------------------------------------------------------------

func _build_phase_banner() -> void:
	_phase_banner_panel = PanelContainer.new()
	_phase_banner_panel.name = "PhaseBanner"
	_add_top_message(_phase_banner_panel, _message_max_width())
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XL)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_phase_banner_panel.add_child(line)
	_phase_banner_title = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND_DISPLAY)
	line.add_child(_phase_banner_title)
	_phase_banner_subtitle = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND)
	line.add_child(_phase_banner_subtitle)


func _build_replay_banner() -> void:
	_replay_banner_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_SLIM)
	_replay_banner_panel.name = "ReplayModeBanner"
	_add_top_message(_replay_banner_panel)
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XL)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_replay_banner_panel.add_child(line)
	_replay_banner_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	_replay_banner_label.name = "ReplayModeBannerLabel"
	line.add_child(_replay_banner_label)
	_replay_hint_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	line.add_child(_replay_hint_label)


func _build_reinforcements_banner() -> void:
	_reinforcements_panel = PanelContainer.new()
	_reinforcements_panel.name = "ReinforcementsBanner"
	_add_top_message(_reinforcements_panel, MESSAGE_WIDTH)
	_reinforcements_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND)
	_reinforcements_label.name = "ReinforcementsLabel"
	_reinforcements_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reinforcements_panel.add_child(_reinforcements_label)


func _build_status_toast() -> void:
	_toast_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_SLIM)
	_toast_panel.name = "Toast"
	_add_top_message(_toast_panel)
	_toast_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BODY)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)


func _build_xp_gain_banner() -> void:
	_xp_banner_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_xp_banner_panel.name = "XpBanner"
	_add_top_message(_xp_banner_panel, MESSAGE_WIDTH)
	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_xp_banner_panel.add_child(column)
	var top: HBoxContainer = TacticalUiTheme.row()
	column.add_child(top)
	_xp_banner_name_label = _make_trimmed_label(TacticalUiTheme.TEXT_STRONG)
	top.add_child(_xp_banner_name_label)
	_xp_banner_gain_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	top.add_child(_xp_banner_gain_label)
	var gauge_row: HBoxContainer = _make_gauge_row("XP")
	column.add_child(gauge_row)
	_xp_banner_bar = gauge_row.get_child(1) as ProgressBar
	_xp_banner_value_label = gauge_row.get_child(2) as Label
	TacticalUiTheme.set_gauge_color(_xp_banner_bar, TacticalUiTheme.XP)


func _build_level_up_banner() -> void:
	_level_up_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_CARD)
	_level_up_panel.name = "LevelUpBanner"
	_add_top_message(_level_up_panel, MESSAGE_WIDTH)
	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_level_up_panel.add_child(column)
	column.add_child(TacticalUiTheme.label("Level up", TacticalUiTheme.TEXT_HEADING))
	_level_up_title_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	column.add_child(_level_up_title_label)
	_level_up_chips_flow = GridContainer.new()
	_level_up_chips_flow.columns = 3
	_level_up_chips_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_up_chips_flow.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_XL)
	_level_up_chips_flow.add_theme_constant_override("v_separation", 0)
	column.add_child(_level_up_chips_flow)


## Keeps the centred card on even units in pixel skins.
func _place_result_card(center: CenterContainer, card: Control) -> void:
	var shift: Vector2 = Vector2(
		_center_shift(_result_overlay.size.x - card.size.x), _center_shift(_result_overlay.size.y - card.size.y)
	)
	center.offset_left = shift.x
	center.offset_right = shift.x
	center.offset_top = shift.y
	center.offset_bottom = shift.y


func _add_stat_gain(stat_key: String, gain: int) -> void:
	var stat_name: String = stat_key.to_upper() if stat_key.length() <= 2 else stat_key.capitalize()
	TacticalUiTheme.add_stat(_level_up_chips_flow, stat_name, "+%d" % gain)


# ---------------------------------------------------------------------------
# Victory / defeat
# ---------------------------------------------------------------------------

func _build_battle_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.name = "ResultOverlay"
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = TacticalUiTheme.SCRIM
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.visible = false
	add_child(_result_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.add_child(center)
	var card: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	card.name = "ResultCard"
	card.custom_minimum_size = Vector2(RESULT_WIDTH, 0.0)
	center.add_child(card)
	card.resized.connect(_place_result_card.bind(center, card))
	var rows: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_L)
	card.add_child(rows)

	_result_band = PanelContainer.new()
	rows.add_child(_result_band)
	var band_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	_result_band.add_child(band_row)
	_result_title_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND_DISPLAY)
	_result_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band_row.add_child(_result_title_label)
	_result_rank_panel = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	_result_rank_panel.name = "ResultRank"
	band_row.add_child(_result_rank_panel)
	_result_rank_panel.add_child(TacticalUiTheme.label("Rank", TacticalUiTheme.TEXT_BAND))
	_result_rank_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND_DISPLAY)
	_result_rank_label.name = "ResultRankLabel"
	_result_rank_panel.add_child(_result_rank_label)

	_result_summary_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_BODY)
	rows.add_child(_result_summary_label)
	_result_facts = TacticalUiTheme.facts()
	_result_facts.name = "ResultFacts"
	_result_facts.visible = false
	rows.add_child(_result_facts)

	# Same order as get_result_nav_buttons(), so left and right move the way they look.
	var buttons: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	rows.add_child(buttons)
	_result_rollback_btn = TacticalUiTheme.button("Rollback")
	_result_rollback_btn.focus_mode = Control.FOCUS_NONE
	_result_rollback_btn.visible = false
	_result_rollback_btn.disabled = true
	_result_rollback_btn.pressed.connect(_on_result_rollback_pressed)
	buttons.add_child(_result_rollback_btn)
	_result_restart_btn = TacticalUiTheme.button("Restart battle")
	_result_restart_btn.pressed.connect(_on_restart_battle_pressed)
	buttons.add_child(_result_restart_btn)
	_result_title_btn = TacticalUiTheme.button("Return to title")
	_result_title_btn.pressed.connect(_on_return_to_title_pressed)
	buttons.add_child(_result_title_btn)
	_refresh_result_focus_neighbors()


func _format_terrain_preview(
	preview: Dictionary,
	terrain: TerrainDef,
	tile_hp: int,
	tile_max_hp: int
) -> String:
	for key: String in ["summary", "text", "label"]:
		var custom: String = String(preview.get(key, "")).strip_edges()
		if custom != "":
			return custom

	var raw_target: String = String(preview.get(
		"to_terrain_id",
		preview.get(
			"target_terrain",
			preview.get("result_terrain", terrain.destroyed_terrain if terrain != null else "")
		)
	))
	var target_name: String = String(preview.get("target_terrain_name", "")).strip_edges()
	if target_name == "" and raw_target != "":
		target_name = _format_terrain_id_name(raw_target)

	var is_instant: bool = bool(preview.get("instant_trigger", preview.get("instant", false)))
	if is_instant and target_name != "":
		var lower_target: String = raw_target.to_lower() + " " + target_name.to_lower()
		var verb: String = "Ignites" if (lower_target.contains("burn") or lower_target.contains("fire") or lower_target.contains("scorch")) else "Transforms"
		return "%s → %s" % [verb, target_name]

	var dmg: int = int(preview.get("damage", 0))
	var destroys: bool = bool(preview.get(
		"will_transform",
		preview.get(
			"will_destroy",
			preview.get("destroys", tile_max_hp > 0 and tile_hp > 0 and dmg >= tile_hp)
		)
	))
	if destroys and target_name != "":
		if dmg > 0:
			return "%d damage → %s" % [dmg, target_name]
		return "Destroys → %s" % target_name
	if dmg > 0:
		if tile_max_hp > 0:
			return "%d damage, %d/%d left" % [dmg, maxi(0, tile_hp - dmg), tile_max_hp]
		return "%d damage" % dmg
	if target_name != "":
		return "Becomes → %s" % target_name
	return "Can be struck"


func _format_terrain_id_name(terrain_id: String) -> String:
	if terrain_id == "":
		return ""
	var words: PackedStringArray = terrain_id.replace("_", " ").split(" ", false)
	var formatted: PackedStringArray = PackedStringArray()
	for w: String in words:
		formatted.append(w.capitalize())
	return " ".join(formatted)


func _make_band_style(faction: String) -> StyleBox:
	return TacticalUiTheme.band_style(TacticalUiTheme.faction_field(faction))


func _get_faction_display_name(faction: String) -> String:
	if faction == "":
		return "Neutral"
	return faction.capitalize()


func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		container.remove_child(child)
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


func _hide_phase_banner() -> void:
	if _phase_banner_panel != null:
		_phase_banner_panel.visible = false


func _hide_status_toast() -> void:
	if _toast_panel != null:
		_toast_panel.visible = false


func _hide_xp_gain_banner() -> void:
	if _xp_banner_panel != null:
		_xp_banner_panel.visible = false
		_leaving_messages.erase(_xp_banner_panel)


func _hide_level_up_banner() -> void:
	if _level_up_panel != null:
		_level_up_panel.visible = false
		_leaving_messages.erase(_level_up_panel)


func _hide_reinforcements_banner() -> void:
	if _reinforcements_panel != null:
		_reinforcements_panel.visible = false


func _on_end_turn_pressed() -> void:
	if _replay_banner_active:
		return
	if _last_turn_faction == "player":
		end_turn_clicked.emit()
	else:
		skip_phase_clicked.emit()


func _on_rollback_pressed() -> void:
	rollback_clicked.emit()


func _on_danger_zone_pressed() -> void:
	danger_zone_clicked.emit()


func _on_combat_log_pressed() -> void:
	toggle_combat_log()


func _on_pause_pressed() -> void:
	pause_clicked.emit()


func _on_restart_battle_pressed() -> void:
	if _is_result_input_early():
		return
	restart_battle_clicked.emit()


func _on_return_to_title_pressed() -> void:
	if _is_result_input_early():
		return
	return_to_title_clicked.emit()


func _on_minimap_toggle_pressed() -> void:
	_minimap_collapsed = not _minimap_collapsed
	_show_minimap_state()


func _show_minimap_state() -> void:
	_minimap_frame.visible = not _minimap_collapsed
	_minimap_toggle_btn.text = "Map" if _minimap_collapsed else "Hide"


func _on_minimap_tile_clicked(tile: Vector2i) -> void:
	minimap_tile_clicked.emit(tile)


class _MinimapCanvas extends Control:
	signal tile_clicked(tile: Vector2i)

	# Fixed: the map shows terrain colours in every skin, so its marks do not follow the panels.
	const COLOR_MAP_SHADE: Color = Color("#110e0b")
	const COLOR_PLAYER: Color = Color("#6da0dc")
	const COLOR_ALLY: Color = Color("#6fb27c")
	const COLOR_ENEMY: Color = Color("#de6a55")
	const COLOR_NEUTRAL: Color = Color("#b9ae98")
	const COLOR_RIM: Color = Color("#110e0b")
	const COLOR_CURSOR: Color = Color("#ece2cd")
	const COLOR_OBJECTIVE: Color = Color("#dba53a")
	const FOG_EXPLORED_ALPHA: float = 0.48
	const FOG_UNEXPLORED_ALPHA: float = 0.86

	var _grid_width: int = 0
	var _grid_height: int = 0
	var _cached_map_id: String = ""
	var _cached_terrain_ids: PackedStringArray = PackedStringArray()
	var _terrain_color_cache: Dictionary = {}
	var _terrain_image: Image = null
	var _terrain_texture: ImageTexture = null
	var _units_snapshot: Array[Dictionary] = []
	var _objective_type: String = ""
	var _boss_unit_id: String = ""
	var _wave_tiles: Array[Vector2i] = []
	var _seize_tile: Vector2i = Vector2i(-1, -1)
	var _cursor_tile: Vector2i = Vector2i(-1, -1)
	var _is_dragging: bool = false
	var _last_emitted_tile: Vector2i = Vector2i(-1, -1)
	# Fog-of-war minimap overlay state (cached; idempotent across repeated snapshots)
	var _fog_enabled: bool = false
	var _fog_codes: PackedByteArray = PackedByteArray()
	var _fog_image: Image = null
	var _fog_texture: ImageTexture = null
	var _fog_visible_tiles: Array[Vector2i] = []
	var _fog_explored_tiles: Array[Vector2i] = []
	var _fog_rebuild_count: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
			_is_dragging = false

	func update_snapshot(
		state: BattleState,
		cursor_tile: Vector2i,
		fog_visible_tiles: Array[Vector2i] = [],
		fog_explored_tiles: Array[Vector2i] = [],
		fog_enabled: bool = false
	) -> void:
		if state == null or state.grid == null:
			return
		var grid: TacticalGrid = state.grid
		var w: int = grid.width
		var h: int = grid.height
		if w <= 0 or h <= 0:
			return

		var tile_count: int = w * h
		var full_rebuild: bool = (
			w != _grid_width
			or h != _grid_height
			or grid.map_id != _cached_map_id
			or _terrain_image == null
			or _cached_terrain_ids.size() != tile_count
		)
		if full_rebuild:
			_grid_width = w
			_grid_height = h
			_cached_map_id = grid.map_id
			_cached_terrain_ids = PackedStringArray()
			_cached_terrain_ids.resize(tile_count)
			_terrain_color_cache.clear()
			_terrain_image = Image.create(w, h, false, Image.FORMAT_RGBA8)
			_fog_codes = PackedByteArray()
			_fog_image = null
			_fog_texture = null
			_fog_rebuild_count = 0

		var image_dirty: bool = full_rebuild
		var idx: int = 0
		for y: int in range(h):
			for x: int in range(w):
				var pos: Vector2i = Vector2i(x, y)
				var tid: String = grid.get_terrain_id(pos)
				if full_rebuild or _cached_terrain_ids[idx] != tid:
					_cached_terrain_ids[idx] = tid
					var col: Color = _resolve_terrain_color(tid, grid, pos)
					_terrain_image.set_pixel(x, y, col)
					image_dirty = true
				idx += 1

		if image_dirty:
			if _terrain_texture == null or _terrain_texture.get_width() != w or _terrain_texture.get_height() != h:
				_terrain_texture = ImageTexture.create_from_image(_terrain_image)
			else:
				_terrain_texture.update(_terrain_image)

		var visible_set: Dictionary = {}
		if fog_enabled:
			for tile: Vector2i in fog_visible_tiles:
				visible_set[tile] = true

		_objective_type = ""
		_boss_unit_id = ""
		_seize_tile = Vector2i(-1, -1)
		if state.registry != null and state.map_id != "":
			var map_def: MapDef = state.registry.get_map_def(state.map_id)
			if map_def != null and map_def.objective is Dictionary:
				var objective: Dictionary = map_def.objective as Dictionary
				_objective_type = String(objective.get("type", "rout")).strip_edges().to_lower()
				_boss_unit_id = String(objective.get("boss_id", "")).strip_edges()
		if _objective_type == "seize" and state.has_method("get_objective_target_tile"):
			var tile_var: Variant = state.call("get_objective_target_tile")
			if tile_var is Vector2i:
				_seize_tile = tile_var
			if not grid.is_in_bounds(_seize_tile):
				_seize_tile = Vector2i(-1, -1)

		_wave_tiles = BoardView.get_incoming_wave_tiles(state)
		_units_snapshot.clear()
		var living_units: Array[UnitInstance] = state.get_all_units(true)
		for unit: UnitInstance in living_units:
			if unit == null or not unit.alive:
				continue
			var faction_lower: String = unit.faction.to_lower()
			if fog_enabled and faction_lower != "player" and faction_lower != "ally":
				if not visible_set.has(unit.pos):
					continue
			var is_boss: bool = (
				_objective_type == "defeat_boss"
				and _boss_unit_id != ""
				and unit.unit_id == _boss_unit_id
			)
			_units_snapshot.append({
				"pos": unit.pos,
				"faction": faction_lower,
				"unit_id": unit.unit_id,
				# Leftover from their last phase for everyone but the faction now moving.
				"acted": unit.has_acted and faction_lower == state.get_current_faction(),
				"is_boss": is_boss,
			})

		_update_fog_overlay(fog_visible_tiles, fog_explored_tiles, fog_enabled)

		_cursor_tile = cursor_tile
		queue_redraw()

	func _update_fog_overlay(
		fog_visible_tiles: Array[Vector2i],
		fog_explored_tiles: Array[Vector2i],
		fog_enabled: bool
	) -> void:
		if not fog_enabled:
			var had_fog: bool = _fog_enabled or _fog_texture != null or not _fog_codes.is_empty()
			_fog_enabled = false
			_fog_visible_tiles.clear()
			_fog_explored_tiles.clear()
			if had_fog:
				_fog_codes = PackedByteArray()
				_fog_image = null
				_fog_texture = null
			return

		var w: int = _grid_width
		var h: int = _grid_height
		var tile_count: int = w * h
		if w <= 0 or h <= 0 or tile_count <= 0:
			return

		var visible_set: Dictionary = {}
		for tile: Vector2i in fog_visible_tiles:
			visible_set[tile] = true
		var explored_set: Dictionary = {}
		for tile: Vector2i in fog_explored_tiles:
			explored_set[tile] = true

		var new_codes: PackedByteArray = PackedByteArray()
		new_codes.resize(tile_count)
		var idx: int = 0
		for y: int in range(h):
			for x: int in range(w):
				var pos: Vector2i = Vector2i(x, y)
				if visible_set.has(pos):
					new_codes[idx] = 0
				elif explored_set.has(pos):
					new_codes[idx] = 1
				else:
					new_codes[idx] = 2
				idx += 1

		var same_cached: bool = (
			_fog_enabled
			and _fog_image != null
			and _fog_texture != null
			and _fog_codes == new_codes
		)
		if same_cached:
			if _fog_visible_tiles != fog_visible_tiles:
				_fog_visible_tiles = fog_visible_tiles.duplicate()
			if _fog_explored_tiles != fog_explored_tiles:
				_fog_explored_tiles = fog_explored_tiles.duplicate()
			return

		_fog_enabled = true
		_fog_codes = new_codes
		_fog_visible_tiles = fog_visible_tiles.duplicate()
		_fog_explored_tiles = fog_explored_tiles.duplicate()
		_fog_image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		idx = 0
		for y: int in range(h):
			for x: int in range(w):
				var code: int = int(new_codes[idx])
				var pixel: Color = Color(0.0, 0.0, 0.0, 0.0)
				if code == 1:
					# Explored but not currently visible: lighter dim overlay
					pixel = Color(COLOR_RIM, FOG_EXPLORED_ALPHA)
				elif code == 2:
					# Unexplored: dark overlay hides terrain details completely
					pixel = Color(COLOR_RIM, FOG_UNEXPLORED_ALPHA)
				_fog_image.set_pixel(x, y, pixel)
				idx += 1
		if _fog_texture == null or _fog_texture.get_width() != w or _fog_texture.get_height() != h:
			_fog_texture = ImageTexture.create_from_image(_fog_image)
		else:
			_fog_texture.update(_fog_image)
		_fog_rebuild_count += 1

	func is_fog_enabled() -> bool:
		return _fog_enabled

	func get_fog_tile_state(pos: Vector2i) -> int:
		if not _fog_enabled or pos.x < 0 or pos.y < 0 or pos.x >= _grid_width or pos.y >= _grid_height:
			return -1
		var idx: int = pos.y * _grid_width + pos.x
		if idx < 0 or idx >= _fog_codes.size():
			return -1
		return int(_fog_codes[idx])

	func get_fog_pixel_color(pos: Vector2i) -> Color:
		if _fog_image == null or pos.x < 0 or pos.y < 0 or pos.x >= _fog_image.get_width() or pos.y >= _fog_image.get_height():
			return Color(0.0, 0.0, 0.0, 0.0)
		return _fog_image.get_pixel(pos.x, pos.y)

	func get_visible_unit_markers() -> Array[Dictionary]:
		return _units_snapshot.duplicate(true)

	func get_seize_marker_tile() -> Vector2i:
		return _seize_tile

	func has_objective_overlay_marker() -> bool:
		if _seize_tile.x >= 0 and _seize_tile.y >= 0:
			return true
		for entry: Dictionary in _units_snapshot:
			if bool(entry.get("is_boss", false)):
				return true
		return false

	func _gui_input(event: InputEvent) -> void:
		if _grid_width <= 0 or _grid_height <= 0:
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_is_dragging = true
					_emit_tile_for_local_pos(mb.position, false)
				else:
					_is_dragging = false
				accept_event()
		elif event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if _is_dragging:
				if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
					_emit_tile_for_local_pos(mm.position, true)
					accept_event()
				else:
					_is_dragging = false

	func _emit_tile_for_local_pos(local_pos: Vector2, dedupe_drag: bool) -> void:
		if _grid_width <= 0 or _grid_height <= 0 or size.x <= 0.0 or size.y <= 0.0:
			return
		var tx: int = clampi(int(floorf((local_pos.x / size.x) * float(_grid_width))), 0, _grid_width - 1)
		var ty: int = clampi(int(floorf((local_pos.y / size.y) * float(_grid_height))), 0, _grid_height - 1)
		var tile: Vector2i = Vector2i(tx, ty)
		if dedupe_drag and tile == _last_emitted_tile:
			return
		_last_emitted_tile = tile
		tile_clicked.emit(tile)

	func _draw() -> void:
		if _grid_width <= 0 or _grid_height <= 0 or size.x <= 0.0 or size.y <= 0.0:
			return

		var canvas_rect: Rect2 = Rect2(Vector2.ZERO, size)
		if _terrain_texture != null:
			draw_texture_rect(_terrain_texture, canvas_rect, false)
		else:
			draw_rect(canvas_rect, COLOR_MAP_SHADE, true)
		# Fog overlay dims explored tiles and darkens unexplored tiles above terrain.
		if _fog_enabled and _fog_texture != null:
			draw_texture_rect(_fog_texture, canvas_rect, false)

		var tile_w: float = size.x / float(_grid_width)
		var tile_h: float = size.y / float(_grid_height)
		var min_tile: float = minf(tile_w, tile_h)

		var inner_sz: float = roundf(clampf(min_tile * 0.72, 3.0, 9.0))
		var outer_sz: float = inner_sz + 2.0
		var half_inner: float = floorf(inner_sz * 0.5)
		var half_outer: float = half_inner + 1.0

		# Seize objective tile marker (diamond in a frame)
		if _seize_tile.x >= 0 and _seize_tile.x < _grid_width and _seize_tile.y >= 0 and _seize_tile.y < _grid_height:
			_draw_seize_marker(_seize_tile, tile_w, tile_h)

		for wave_tile: Vector2i in _wave_tiles:
			var wave_rect: Rect2 = Rect2(float(wave_tile.x) * tile_w, float(wave_tile.y) * tile_h, tile_w, tile_h).grow(1.0)
			draw_rect(wave_rect, Color("#111722"), true)
			draw_rect(wave_rect, Color(BoardView.COLOR_WAVE_OVERLAY, 1.0), false, 2.0)

		for entry: Dictionary in _units_snapshot:
			var pos: Vector2i = entry["pos"] as Vector2i
			if pos.x < 0 or pos.x >= _grid_width or pos.y < 0 or pos.y >= _grid_height:
				continue
			var faction: String = String(entry["faction"])
			var fill_col: Color = COLOR_NEUTRAL
			var rim_col: Color = COLOR_RIM
			match faction:
				"player":
					fill_col = COLOR_PLAYER
				"ally":
					fill_col = COLOR_ALLY
				"enemy":
					fill_col = COLOR_ENEMY

			var cx: float = floorf((float(pos.x) + 0.5) * tile_w)
			var cy: float = floorf((float(pos.y) + 0.5) * tile_h)
			var acted: bool = bool(entry.get("acted", false))
			_draw_unit_marker(Vector2(cx, cy), half_outer, half_inner, faction, fill_col, rim_col, acted)
			if bool(entry.get("is_boss", false)):
				_draw_boss_marker(Vector2(cx, cy), half_outer + 2.5)

		if (
			_cursor_tile.x >= 0
			and _cursor_tile.x < _grid_width
			and _cursor_tile.y >= 0
			and _cursor_tile.y < _grid_height
		):
			var box_w: float = maxf(6.0, ceilf(tile_w))
			var box_h: float = maxf(6.0, ceilf(tile_h))
			var tile_cx: float = (float(_cursor_tile.x) + 0.5) * tile_w
			var tile_cy: float = (float(_cursor_tile.y) + 0.5) * tile_h
			var bx: float = clampf(floorf(tile_cx - box_w * 0.5), 0.0, maxf(0.0, size.x - box_w))
			var by: float = clampf(floorf(tile_cy - box_h * 0.5), 0.0, maxf(0.0, size.y - box_h))
			var cursor_rect: Rect2 = Rect2(bx, by, box_w, box_h)
			var shadow_rect: Rect2 = Rect2(bx - 1.0, by - 1.0, box_w + 2.0, box_h + 2.0)
			draw_rect(shadow_rect, COLOR_RIM, false, 1.0)
			draw_rect(cursor_rect, COLOR_CURSOR, false, 1.5)

	func _draw_unit_marker(
		center: Vector2,
		half_outer: float,
		half_inner: float,
		faction: String,
		fill_col: Color,
		rim_col: Color,
		acted: bool
	) -> void:
		# Colorblind-safe silhouettes: Player=circle, Ally=diamond, Enemy=square.
		if acted:
			var hollow_rim: Color = fill_col.lerp(COLOR_RIM, 0.45)
			match faction:
				"player":
					draw_arc(center, half_outer, 0.0, TAU, 14, hollow_rim, 1.4, true)
				"ally":
					draw_polyline(_diamond_points(center, half_outer), hollow_rim, 1.4, true)
				_:
					var hollow_rect: Rect2 = Rect2(
						center.x - half_outer,
						center.y - half_outer,
						half_outer * 2.0,
						half_outer * 2.0
					)
					draw_rect(hollow_rect, hollow_rim, false, 1.4)
			return

		match faction:
			"player":
				draw_circle(center, half_outer + 0.5, rim_col)
				draw_circle(center, maxf(1.0, half_inner), fill_col)
			"ally":
				draw_colored_polygon(_diamond_points(center, half_outer + 1.0), rim_col)
				draw_colored_polygon(_diamond_points(center, maxf(1.0, half_inner)), fill_col)
			_:
				var outer_rect: Rect2 = Rect2(
					center.x - half_outer,
					center.y - half_outer,
					half_outer * 2.0,
					half_outer * 2.0
				)
				var inner_rect: Rect2 = Rect2(
					center.x - half_inner,
					center.y - half_inner,
					half_inner * 2.0,
					half_inner * 2.0
				)
				draw_rect(outer_rect, rim_col, true)
				draw_rect(inner_rect, fill_col, true)

	func _diamond_points(center: Vector2, radius: float) -> PackedVector2Array:
		var pts: PackedVector2Array = PackedVector2Array()
		pts.append(Vector2(center.x, center.y - radius))
		pts.append(Vector2(center.x + radius, center.y))
		pts.append(Vector2(center.x, center.y + radius))
		pts.append(Vector2(center.x - radius, center.y))
		return pts

	func _draw_boss_marker(center: Vector2, radius: float) -> void:
		# The boss is the objective, so it gets the objective colour.
		draw_arc(center, radius, 0.0, TAU, 16, COLOR_RIM, 4.0, true)
		draw_arc(center, radius, 0.0, TAU, 16, COLOR_OBJECTIVE, 2.0, true)

	func _draw_seize_marker(tile_pos: Vector2i, tile_w: float, tile_h: float) -> void:
		var tile_cx: float = (float(tile_pos.x) + 0.5) * tile_w
		var tile_cy: float = (float(tile_pos.y) + 0.5) * tile_h
		var frame_w: float = maxf(8.0, ceilf(tile_w) + 2.0)
		var frame_h: float = maxf(8.0, ceilf(tile_h) + 2.0)
		var bx: float = clampf(floorf(tile_cx - frame_w * 0.5), 0.0, maxf(0.0, size.x - frame_w))
		var by: float = clampf(floorf(tile_cy - frame_h * 0.5), 0.0, maxf(0.0, size.y - frame_h))
		var frame_rect: Rect2 = Rect2(bx, by, frame_w, frame_h)
		draw_rect(frame_rect, COLOR_RIM, true)
		draw_rect(frame_rect, COLOR_OBJECTIVE, false, 1.6)
		var diamond_r: float = maxf(4.0, minf(frame_w, frame_h) * 0.46)
		var diamond: PackedVector2Array = _diamond_points(Vector2(bx + frame_w * 0.5, by + frame_h * 0.5), diamond_r)
		diamond.append(diamond[0])
		draw_polyline(diamond, COLOR_OBJECTIVE, 1.7, true)

	func _resolve_terrain_color(terrain_id: String, grid: TacticalGrid, pos: Vector2i) -> Color:
		if _terrain_color_cache.has(terrain_id):
			return _terrain_color_cache[terrain_id] as Color
		var tdef: TerrainDef = grid.get_terrain(pos)
		var base: Color = tdef.get_color() if tdef != null else Color("#536846")
		var final_col: Color = _style_terrain_color(terrain_id, base)
		_terrain_color_cache[terrain_id] = final_col
		return final_col

	func _style_terrain_color(terrain_id: String, base: Color) -> Color:
		match terrain_id:
			"fort":
				return base.lightened(0.28).lerp(Color("#e8d8b0"), 0.35)
			"bridge":
				return base.lightened(0.24).lerp(Color("#e5b574"), 0.35)
			"burning_forest":
				return base.lightened(0.20).lerp(Color("#ff7b29"), 0.45)
			"cracked_wall":
				return base.lightened(0.32).lerp(Color("#d8d3c5"), 0.35)
			_:
				return base.lerp(COLOR_MAP_SHADE, 0.18)
