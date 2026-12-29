class_name BattleHud
extends Control
## Non-blocking tactical battle HUD overlay styled with TacticalUiTheme.
## Strictly read-only observer of UnitInstance/TerrainDef/InputConfig; emits intent signals only.

signal end_turn_clicked()
signal rollback_clicked()
signal danger_zone_clicked()
signal pause_clicked()
signal return_to_title_clicked()
signal restart_battle_clicked()
signal minimap_tile_clicked(tile: Vector2i)
signal quick_rollback_requested()

const MINIMAP_MAX_SIZE: Vector2 = Vector2(184.0, 138.0)
const HINTS_MAX_WIDTH: float = 560.0
const UNIT_CARD_MAX_WIDTH: float = 348.0
const UNIT_PORTRAIT_SIZE: float = 48.0
const COMBAT_LOG_MAX_ENTRIES: int = 30
const COMBAT_LOG_PANEL_WIDTH: float = 264.0
const COMBAT_LOG_PANEL_HEIGHT: float = 196.0
const DEFAULT_REPLAY_BANNER_TEXT: String = "REPLAY MODE • Esc: Exit"

static var _portrait_texture_cache: Dictionary = {}

const COLOR_HP_HIGH: Color = Color("#2ecc71")
const COLOR_HP_MID: Color = Color("#f59e0b")
const COLOR_HP_LOW: Color = Color("#ef4444")
const COLOR_HP_BG: Color = Color("#111622")
const COLOR_HP_BORDER: Color = Color("#475569")
const COLOR_XP_GOLD: Color = Color("#f5c542")
const COLOR_BURN_ORANGE: Color = Color("#ff6b35")

var _ui_built: bool = false

# Top-left Turn & Phase Banner
var _turn_panel: PanelContainer = null
var _faction_badge_panel: PanelContainer = null
var _faction_badge_label: Label = null
var _turn_number_label: Label = null
var _unit_counts_label: Label = null
var _end_turn_btn: Button = null
var _rollback_btn: Button = null
var _danger_zone_btn: Button = null
var _combat_log_btn: Button = null
var _pause_btn: Button = null

# Right-edge Toggleable Combat Log Drawer (hidden by default)
var _combat_log_panel: PanelContainer = null
var _combat_log_scroll: ScrollContainer = null
var _combat_log_list: VBoxContainer = null
var _combat_log_entries: PackedStringArray = PackedStringArray()
var _combat_log_open: bool = false

# Top-right Tactical Minimap
var _minimap_panel: PanelContainer = null
var _minimap_title_label: Label = null
var _minimap_toggle_btn: Button = null
var _minimap_frame: PanelContainer = null
var _minimap_canvas: _MinimapCanvas = null
var _minimap_collapsed: bool = false

# Bottom-left Hovered Unit Card
var _unit_card_panel: PanelContainer = null
var _unit_faction_bar: ColorRect = null
var _unit_body_row: HBoxContainer = null
var _unit_portrait_frame: PanelContainer = null
var _unit_portrait_rect: TextureRect = null
var _unit_portrait: TextureRect = null
var _unit_info_vbox: VBoxContainer = null
var _unit_name_label: Label = null
var _unit_level_panel: PanelContainer = null
var _unit_level_label: Label = null
var _unit_class_label: Label = null
var _unit_status_label: Label = null
var _unit_hp_bar: ProgressBar = null
var _unit_hp_value_label: Label = null
var _unit_xp_row: HBoxContainer = null
var _unit_xp_bar: ProgressBar = null
var _unit_xp_value_label: Label = null
var _unit_loadout_label: Label = null
var _unit_status_pills_flow: HFlowContainer = null
var _unit_inspect_hint_label: Label = null
var _last_unit_movement_type: String = ""

# Bottom-right Hovered Terrain Card
var _terrain_card_panel: PanelContainer = null
var _terrain_color_bar: ColorRect = null
var _terrain_name_label: Label = null
var _terrain_pos_label: Label = null
var _terrain_bonus_label: Label = null
var _terrain_elev_label: Label = null
var _terrain_cost_label: Label = null
var _terrain_heal_label: Label = null
var _terrain_hp_box: VBoxContainer = null
var _terrain_hp_label: Label = null
var _terrain_hp_dest_label: Label = null
var _terrain_hp_bar: ProgressBar = null
var _terrain_preview_panel: PanelContainer = null
var _terrain_preview_label: Label = null

# Bottom-center Control Hints Bar
var _hints_panel: PanelContainer = null
var _hints_label: Label = null

# Upper-center Status Toast
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null

# Post-combat XP Gain Banner
var _xp_banner_panel: PanelContainer = null
var _xp_banner_name_label: Label = null
var _xp_banner_gain_label: Label = null
var _xp_banner_bar: ProgressBar = null
var _xp_banner_value_label: Label = null
var _xp_banner_tween: Tween = null

# Post-combat Level-Up Banner
var _level_up_panel: PanelContainer = null
var _level_up_title_label: Label = null
var _level_up_chips_flow: HFlowContainer = null
var _level_up_tween: Tween = null

# Center-screen Animated Phase Banner
var _phase_banner_panel: PanelContainer = null
var _phase_banner_accent_top: ColorRect = null
var _phase_banner_accent_bot: ColorRect = null
var _phase_banner_title: Label = null
var _phase_banner_subtitle: Label = null
var _phase_tween: Tween = null

# Compact Objective Panel (top-left below turn panel)
var _objective_panel: PanelContainer = null
var _objective_style: StyleBoxFlat = null
var _objective_accent_bar: ColorRect = null
var _objective_header_label: Label = null
var _objective_fog_label: Label = null
var _objective_state_label: Label = null
var _objective_label: Label = null
var _objective_progress_label: Label = null
var _objective_telegraph_label: Label = null
var _reinforcement_telegraph_text: String = ""

# Replay Mode Banner
var _replay_banner_panel: PanelContainer = null
var _replay_banner_label: Label = null
var _replay_banner_active: bool = false
var _replay_banner_text: String = ""

# Center-upper Reinforcements Alert Banner
var _reinforcements_panel: PanelContainer = null
var _reinforcements_style: StyleBoxFlat = null
var _reinforcements_label: Label = null
var _reinforcements_tween: Tween = null

# Center-screen Victory / Defeat Result Overlay
var _result_overlay: ColorRect = null
var _result_title_label: Label = null
var _result_summary_label: Label = null
var _result_detail_label: Label = null
var _result_rank_panel: PanelContainer = null
var _result_rank_style: StyleBoxFlat = null
var _result_rank_label: Label = null
var _result_badges_panel: PanelContainer = null
var _result_badges_label: Label = null
var _result_badges: Array[String] = []
var _result_rollback_btn: Button = null
var _result_restart_btn: Button = null
var _result_title_btn: Button = null
var _result_can_rollback: bool = false
var _result_focus_index: int = 0

# Cached battle state/counts used to keep the turn banner ready count in sync.
var _last_state: BattleState = null
var _last_turn_faction: String = "player"
var _last_player_alive: int = 0
var _last_ally_alive: int = 0
var _last_enemy_alive: int = 0
var _last_can_rollback: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_ensure_ui_built()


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
	_ensure_ui_built()

	var faction_col: Color = _get_faction_color(faction)
	var faction_title: String = _get_faction_display_name(faction)

	_turn_number_label.text = "TURN %d" % maxi(1, turn_number)
	_faction_badge_label.text = "%s PHASE" % faction_title.to_upper()
	_faction_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)

	var badge_style: StyleBoxFlat = StyleBoxFlat.new()
	badge_style.bg_color = Color(faction_col.r * 0.45, faction_col.g * 0.45, faction_col.b * 0.45, 0.95)
	badge_style.border_color = faction_col
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(3)
	badge_style.content_margin_left = 8.0
	badge_style.content_margin_right = 8.0
	badge_style.content_margin_top = 2.0
	badge_style.content_margin_bottom = 2.0
	_faction_badge_panel.add_theme_stylebox_override("panel", badge_style)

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
	_update_unit_counts_label(maxi(0, resolved_ready))

	_last_can_rollback = can_rollback
	var is_player_phase: bool = _last_turn_faction == "player"
	_rollback_btn.disabled = (not can_rollback) or _replay_banner_active or not is_player_phase
	_end_turn_btn.disabled = not is_player_phase
	_pause_btn.disabled = not is_player_phase and not _replay_banner_active
	if _replay_banner_active:
		_rollback_btn.visible = false
		_end_turn_btn.visible = false
	_danger_zone_btn.text = "Danger: ON" if danger_on else "Danger Zone"
	if danger_on:
		_danger_zone_btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
	else:
		_danger_zone_btn.remove_theme_color_override("font_color")


func _update_unit_counts_label(ready_player: int) -> void:
	if _unit_counts_label == null:
		return
	var player_text: String = "Player: %d" % _last_player_alive
	if _last_turn_faction == "player":
		player_text += " (%d Ready)" % clampi(ready_player, 0, _last_player_alive)
	if _last_ally_alive > 0:
		_unit_counts_label.text = "%s  •  Ally: %d  •  Enemy: %d" % [
			player_text,
			_last_ally_alive,
			_last_enemy_alive,
		]
	else:
		_unit_counts_label.text = "%s  •  Enemy: %d" % [player_text, _last_enemy_alive]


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
	if state == null or state.grid == null or state.grid.width <= 0 or state.grid.height <= 0:
		_minimap_panel.visible = false
		return

	var grid: TacticalGrid = state.grid
	_minimap_panel.visible = true
	_minimap_title_label.text = "MAP %d×%d" % [grid.width, grid.height]

	var fit_scale: float = minf(
		MINIMAP_MAX_SIZE.x / float(grid.width),
		MINIMAP_MAX_SIZE.y / float(grid.height)
	)
	var target_size: Vector2 = Vector2(
		maxf(16.0, roundf(float(grid.width) * fit_scale)),
		maxf(16.0, roundf(float(grid.height) * fit_scale))
	)
	if not _minimap_canvas.custom_minimum_size.is_equal_approx(target_size):
		_minimap_canvas.custom_minimum_size = target_size
		_reset_minimap_panel_bounds()

	_minimap_canvas.update_snapshot(
		state,
		cursor_tile,
		fog_visible_tiles,
		fog_explored_tiles,
		fog_enabled
	)
	_last_state = state
	if _last_turn_faction == "player" and _unit_counts_label != null:
		_update_unit_counts_label(_count_ready_players(state))


static func _label_text_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")
	).x


func update_unit_card(unit: UnitInstance, registry: DataRegistry) -> void:
	_ensure_ui_built()
	if unit == null:
		_unit_card_panel.visible = false
		_last_unit_movement_type = ""
		_update_unit_status_pills(null)
		return

	_unit_card_panel.visible = true

	var faction_col: Color = _get_faction_color(unit.faction)
	_unit_faction_bar.color = faction_col
	_last_unit_movement_type = unit.get_movement_type(registry)

	_update_unit_portrait(unit, registry)

	_unit_name_label.text = unit.display_name if unit.display_name != "" else unit.unit_id
	_unit_level_label.text = "Lv %d" % maxi(1, unit.level)

	var class_name_text: String = unit.active_class_id
	if registry != null:
		var cdef: ClassDef = registry.get_class_def(unit.active_class_id)
		if cdef != null and cdef.name != "":
			class_name_text = cdef.name
	_unit_class_label.text = class_name_text
	# Split the row by text width so a long class name is not cut off next to a short unit name.
	_unit_name_label.size_flags_stretch_ratio = maxf(1.0, _label_text_width(_unit_name_label))
	_unit_class_label.size_flags_stretch_ratio = maxf(1.0, _label_text_width(_unit_class_label))

	if not unit.alive:
		_unit_status_label.text = "DEFEATED"
		_unit_status_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
	elif unit.has_acted:
		_unit_status_label.text = "ACTED"
		_unit_status_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	else:
		_unit_status_label.text = "READY"
		_unit_status_label.add_theme_color_override("font_color", COLOR_HP_HIGH)

	# Semantic health-colored HP bar (never faction blue)
	var max_hp: int = unit.get_max_hp(registry)
	var cur_hp: int = clampi(unit.hp, 0, max_hp)
	_unit_hp_bar.min_value = 0.0
	_unit_hp_bar.max_value = float(maxi(1, max_hp))
	_unit_hp_bar.value = float(cur_hp)
	_unit_hp_value_label.text = "%d / %d" % [cur_hp, max_hp]

	var hp_ratio: float = float(cur_hp) / float(maxi(1, max_hp))
	_unit_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(hp_ratio))

	# Compact gold Unit XP progress bar (player units only; hidden for enemies)
	var show_xp: bool = unit.faction.strip_edges().to_lower() == "player"
	if _unit_xp_row != null:
		_unit_xp_row.visible = show_xp
	var cur_xp: int = clampi(unit.xp, 0, 100)
	_unit_xp_bar.min_value = 0.0
	_unit_xp_bar.max_value = 100.0
	_unit_xp_bar.value = float(cur_xp)
	_unit_xp_value_label.text = "XP %d/100" % cur_xp

	# Compact single weapon + weight + effective MOV line
	var weapon: ItemInstance = unit.get_equipped_weapon()
	var weapon_str: String = "Unarmed"
	if weapon != null:
		var w_def: ItemDef = registry.get_item_def(weapon.item_id) if registry != null else null
		var w_name: String = w_def.name if (w_def != null and w_def.name != "") else weapon.item_id
		var dur_text: String = "∞"
		if not weapon.is_infinite():
			var max_u: int = w_def.max_uses if (w_def != null and w_def.max_uses > 0) else weapon.uses
			dur_text = "%d/%d" % [weapon.uses, max_u]
		weapon_str = "%s (%s)" % [w_name, dur_text]

	var equipped_wt: int = unit.get_equipped_weight(registry)
	var eff_mov: int = unit.get_effective_mov(registry)
	var encumbered: bool = unit.is_encumbered(registry)

	if encumbered:
		_unit_loadout_label.text = "%s  •  Wt %d  •  MOV %d  •  ENC!" % [weapon_str, equipped_wt, eff_mov]
		_unit_loadout_label.add_theme_color_override("font_color", COLOR_HP_MID)
	else:
		_unit_loadout_label.text = "%s  •  Wt %d  •  MOV %d" % [weapon_str, equipped_wt, eff_mov]
		_unit_loadout_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)

	_update_unit_status_pills(unit)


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
	_unit_portrait_rect.texture = tex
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
	if terrain == null:
		_terrain_card_panel.visible = false
		return

	_terrain_card_panel.visible = true
	_terrain_color_bar.color = terrain.get_color()
	_terrain_name_label.text = terrain.name if terrain.name != "" else terrain.id
	_terrain_pos_label.text = "(%d, %d)" % [tile_pos.x, tile_pos.y]

	_terrain_bonus_label.text = "AVO %s%d   DEF %s%d   RES %s%d" % [
		"+" if terrain.avoid >= 0 else "",
		terrain.avoid,
		"+" if terrain.def >= 0 else "",
		terrain.def,
		"+" if terrain.res >= 0 else "",
		terrain.res,
	]

	_terrain_elev_label.text = "Elev %.1f" % elevation

	# Movement cost for the hovered/selected unit's movement type (or infantry default)
	var resolved_movement: String = movement_type.strip_edges()
	if resolved_movement == "":
		resolved_movement = _last_unit_movement_type.strip_edges()
	if resolved_movement == "":
		resolved_movement = "infantry"
	if _terrain_cost_label != null:
		var move_cost: int = terrain.get_move_cost(resolved_movement)
		if move_cost < 0:
			_terrain_cost_label.text = "Impassable"
			_terrain_cost_label.add_theme_color_override("font_color", COLOR_HP_LOW)
		else:
			_terrain_cost_label.text = "Cost %d" % move_cost
			_terrain_cost_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)

	if terrain.heal_pct > 0:
		_terrain_heal_label.visible = true
		_terrain_heal_label.text = "HEAL +%d%%" % terrain.heal_pct
		_terrain_heal_label.add_theme_color_override("font_color", COLOR_HP_HIGH)
	elif terrain.heal_pct < 0:
		_terrain_heal_label.visible = true
		_terrain_heal_label.text = "BURN %d%%" % terrain.heal_pct
		_terrain_heal_label.add_theme_color_override("font_color", COLOR_BURN_ORANGE)
	else:
		_terrain_heal_label.visible = false

	# Destructible terrain Structure HP bar
	if tile_max_hp > 0:
		_terrain_hp_box.visible = true
		var safe_max: int = maxi(1, tile_max_hp)
		var clamped_hp: int = clampi(tile_hp, 0, safe_max)
		_terrain_hp_label.text = "Structure HP: %d / %d" % [clamped_hp, safe_max]
		if terrain.destroyed_terrain != "":
			_terrain_hp_dest_label.visible = true
			_terrain_hp_dest_label.text = "→ %s" % _format_terrain_id_name(terrain.destroyed_terrain)
		else:
			_terrain_hp_dest_label.visible = false
		_terrain_hp_bar.min_value = 0.0
		_terrain_hp_bar.max_value = float(safe_max)
		_terrain_hp_bar.value = float(clamped_hp)
		_terrain_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(float(clamped_hp) / float(safe_max)))
	else:
		_terrain_hp_box.visible = false

	# Terrain strike / transition preview banner
	if not attack_preview.is_empty():
		_terrain_preview_panel.visible = true
		_terrain_preview_label.text = _format_terrain_preview(attack_preview, terrain, tile_hp, tile_max_hp)
	else:
		_terrain_preview_panel.visible = false


func update_control_hints(config: InputConfig, active_device: String) -> void:
	_ensure_ui_built()
	var cfg: InputConfig = config if config != null else InputConfig.new()
	var dev: String = active_device if active_device != "" else InputRouter.DEVICE_KEYBOARD

	var parts: PackedStringArray = PackedStringArray()
	if dev == InputRouter.DEVICE_MOUSE:
		parts.append("LMB Select")
		parts.append("RMB Cancel/Pan")
		parts.append("%s/%s Rotate" % [
			cfg.format_action_hint("camera_rot_left", InputRouter.DEVICE_KEYBOARD),
			cfg.format_action_hint("camera_rot_right", InputRouter.DEVICE_KEYBOARD),
		])
		parts.append("%s Inspect" % cfg.format_action_hint("inspect", InputRouter.DEVICE_KEYBOARD))
		parts.append("%s Undo" % cfg.format_action_hint("rollback", InputRouter.DEVICE_KEYBOARD))
		parts.append("%s Menu" % cfg.format_action_hint("pause", InputRouter.DEVICE_KEYBOARD))
	else:
		parts.append("[%s] Select" % cfg.format_action_hint("confirm", dev))
		parts.append("[%s] Cancel" % cfg.format_action_hint("cancel", dev))
		parts.append("[%s/%s] Rotate" % [
			cfg.format_action_hint("camera_rot_left", dev),
			cfg.format_action_hint("camera_rot_right", dev),
		])
		parts.append("[%s] Inspect" % cfg.format_action_hint("inspect", dev))
		parts.append("[%s] Undo" % cfg.format_action_hint("rollback", dev))
		parts.append("[%s] Menu" % cfg.format_action_hint("pause", dev))

	_hints_label.text = "  •  ".join(parts)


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


func is_combat_log_open() -> bool:
	return _combat_log_open


func get_combat_log_entries() -> PackedStringArray:
	return _combat_log_entries.duplicate()


func _rebuild_combat_log_entries() -> void:
	if _combat_log_list == null:
		return
	_clear_children(_combat_log_list)
	for entry: String in _combat_log_entries:
		var line_label: Label = Label.new()
		line_label.text = entry
		line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line_label.add_theme_font_size_override("font_size", 11)
		line_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_combat_log_list.add_child(line_label)
	if _combat_log_scroll != null and is_inside_tree():
		_combat_log_scroll.set_deferred("scroll_vertical", 999999)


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
			return { "short": "PSN", "full": "Poison", "color": Color("#a3e635") }
		"regen", "regeneration", "reg", "healing":
			return { "short": "REG", "full": "Regen", "color": Color("#2ecc71") }
		"guard_up", "guard+", "guard", "grd+", "defense_up", "def_up", "guarded":
			return { "short": "GRD+", "full": "Guard+", "color": Color("#60a5fa") }
		"power_up", "power+", "power", "pwr+", "strength_up", "attack_up", "atk_up", "empowered":
			return { "short": "PWR+", "full": "Power+", "color": Color("#f59e0b") }
		"slow", "slowed", "slw", "heavy":
			return { "short": "SLW", "full": "Slow", "color": Color("#94a3b8") }
		"torch", "torchlight", "lit_torch", "tor":
			return { "short": "TOR", "full": "Torch", "color": Color("#ffbe42") }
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
	if entries.is_empty():
		return
	for entry: Dictionary in entries:
		_unit_status_pills_flow.add_child(_make_unit_status_pill(entry))


func _make_unit_status_pill(entry: Dictionary) -> PanelContainer:
	var accent: Color = entry.get("color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.2, 0.94)
	box.border_color = accent
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 4.0
	box.content_margin_right = 4.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	pill.add_theme_stylebox_override("panel", box)

	var lbl: Label = Label.new()
	lbl.text = format_status_short(entry)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", accent)
	pill.add_child(lbl)
	return pill


func show_xp_gain_banner(
	unit_name: String,
	level: int,
	xp_before: int,
	xp_after: int,
	gained: int
) -> void:
	_ensure_ui_built()
	if _xp_banner_tween != null and _xp_banner_tween.is_valid():
		_xp_banner_tween.kill()

	var clean_name: String = unit_name if unit_name != "" else "Unit"
	var clamped_before: int = clampi(xp_before, 0, 100)
	var clamped_after: int = clampi(xp_after, 0, 100)

	_xp_banner_name_label.text = "%s   Lv %d" % [clean_name, maxi(1, level)]
	_xp_banner_gain_label.text = "+%d XP" % maxi(0, gained)
	_xp_banner_bar.min_value = 0.0
	_xp_banner_bar.max_value = 100.0
	_xp_banner_value_label.text = "%d / 100" % clamped_after

	_xp_banner_panel.visible = true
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
		_xp_banner_tween.tween_property(_xp_banner_bar, "value", float(clamped_after), 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_xp_banner_tween.tween_interval(0.82)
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
	_level_up_title_label.text = "★ LEVEL UP! ★   %s   Lv %d → Lv %d" % [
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
				_level_up_chips_flow.add_child(_make_stat_gain_chip(stat_key, gain))
				added_any = true
			seen_keys[stat_key] = true

	for raw_key: Variant in stat_gains.keys():
		var k: String = String(raw_key)
		if seen_keys.has(k):
			continue
		var extra_gain: int = int(stat_gains[raw_key])
		if extra_gain > 0:
			_level_up_chips_flow.add_child(_make_stat_gain_chip(k, extra_gain))
			added_any = true

	if not added_any:
		var none_lbl: Label = Label.new()
		none_lbl.text = "Level increased!"
		none_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_level_up_chips_flow.add_child(none_lbl)

	_level_up_panel.visible = true
	if not is_inside_tree():
		_level_up_panel.modulate.a = 1.0
		return

	_level_up_panel.modulate.a = 0.0
	_level_up_tween = create_tween()
	_level_up_tween.tween_property(_level_up_panel, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_level_up_tween.tween_interval(2.25)
	_level_up_tween.tween_property(_level_up_panel, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_level_up_tween.tween_callback(_hide_level_up_banner)


func show_phase_banner(faction: String, turn_number: int) -> void:
	_ensure_ui_built()
	if _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()

	var faction_col: Color = _get_faction_color(faction)
	var faction_title: String = _get_faction_display_name(faction)

	_phase_banner_title.text = "%s PHASE" % faction_title.to_upper()
	_phase_banner_title.add_theme_color_override("font_color", faction_col)
	_phase_banner_subtitle.text = "TURN %d" % maxi(1, turn_number)
	_phase_banner_accent_top.color = faction_col
	_phase_banner_accent_bot.color = faction_col

	_phase_banner_panel.visible = true
	if not is_inside_tree():
		_phase_banner_panel.modulate.a = 1.0
		return

	_phase_banner_panel.modulate.a = 0.0
	_phase_tween = create_tween()
	_phase_tween.tween_property(_phase_banner_panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_phase_tween.tween_interval(1.15)
	_phase_tween.tween_property(_phase_banner_panel, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_phase_tween.tween_callback(_hide_phase_banner)


func update_objective(summary: Dictionary, fog_enabled: bool = false) -> void:
	_ensure_ui_built()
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
	_objective_progress_label.text = progress_text
	_objective_progress_label.visible = progress_text != ""
	# Keep the progress text intact for callers/tests, but visually suppress an exact
	# duplicate of the primary objective label (e.g. "Defeat Captain Vael").
	var progress_is_duplicate: bool = (
		progress_text != ""
		and progress_text.to_lower() == label_text.strip_edges().to_lower()
	)
	_objective_progress_label.modulate.a = 0.0 if progress_is_duplicate else 1.0
	_objective_state_label.visible = completed
	_objective_state_label.text = "✓ COMPLETE" if completed else ""
	if _objective_fog_label != null:
		_objective_fog_label.visible = show_fog
		_objective_fog_label.text = "FOG OF WAR"

	var accent: Color = COLOR_HP_HIGH if completed else TacticalUiTheme.COLOR_ACCENT_GOLD
	if _objective_accent_bar != null:
		_objective_accent_bar.color = accent
	if _objective_style != null:
		_objective_style.border_color = accent
		_objective_style.bg_color = Color("#10241c") if completed else Color(0.06, 0.08, 0.13, 0.92)
	if _objective_header_label != null:
		_objective_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	if _objective_state_label != null:
		_objective_state_label.add_theme_color_override("font_color", Color("#6ee7b7") if completed else COLOR_HP_HIGH)
	if _objective_progress_label != null:
		_objective_progress_label.add_theme_color_override(
			"font_color",
			Color("#86efac") if completed else TacticalUiTheme.COLOR_TEXT_IVORY
		)
	if _objective_label != null:
		_objective_label.add_theme_color_override(
			"font_color",
			Color("#d1fae5") if completed else TacticalUiTheme.COLOR_TEXT_BRIGHT
		)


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
	if upcoming.is_empty():
		_reinforcement_telegraph_text = ""
		if _objective_telegraph_label != null:
			_objective_telegraph_label.text = ""
			_objective_telegraph_label.visible = false
		return

	var soonest_idx: int = 0
	var soonest_turn: int = _read_reinforcement_int(upcoming[0], ["turn", "turn_number"], 0)
	for i: int in range(1, upcoming.size()):
		var candidate_turn: int = _read_reinforcement_int(upcoming[i], ["turn", "turn_number"], 0)
		if candidate_turn < soonest_turn:
			soonest_turn = candidate_turn
			soonest_idx = i

	var wave: Dictionary = upcoming[soonest_idx]
	var turn: int = maxi(0, _read_reinforcement_int(wave, ["turn", "turn_number"], soonest_turn))
	var phase_text: String = _format_reinforcement_phase(wave)
	var count: int = _read_reinforcement_count(wave)
	var text: String = "Next Wave: Turn %d %s (%d)" % [turn, phase_text, count]
	if upcoming.size() > 1:
		text += " +%d more" % (upcoming.size() - 1)

	_reinforcement_telegraph_text = text
	if _objective_telegraph_label != null:
		_objective_telegraph_label.text = text
		_objective_telegraph_label.visible = true


func get_reinforcement_telegraph_text() -> String:
	return _reinforcement_telegraph_text


func _format_reinforcement_phase(wave: Dictionary) -> String:
	var phase: String = String(wave.get("phase", "")).strip_edges()
	var faction: String = String(wave.get("faction", "")).strip_edges()
	var display: String = phase if phase != "" else faction
	if display == "":
		display = "Any"
	return display.capitalize()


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
	_replay_banner_active = active
	if active:
		var clean_text: String = text.strip_edges()
		if clean_text == "":
			clean_text = DEFAULT_REPLAY_BANNER_TEXT
		_replay_banner_text = clean_text
		if _replay_banner_label != null:
			_replay_banner_label.text = clean_text
		if _replay_banner_panel != null:
			_replay_banner_panel.visible = true
	elif _replay_banner_panel != null:
		_replay_banner_panel.visible = false

	if _end_turn_btn != null:
		_end_turn_btn.visible = not active
		_end_turn_btn.disabled = active
	if _rollback_btn != null:
		_rollback_btn.visible = not active
		_rollback_btn.disabled = active or (not _last_can_rollback)


func is_replay_banner_visible() -> bool:
	_ensure_ui_built()
	return _replay_banner_active and _replay_banner_panel != null and _replay_banner_panel.visible


func get_replay_banner_text() -> String:
	_ensure_ui_built()
	return _replay_banner_text


func show_reinforcements_banner(text: String = "REINFORCEMENTS ARRIVED!") -> void:
	_ensure_ui_built()
	if _reinforcements_tween != null and _reinforcements_tween.is_valid():
		_reinforcements_tween.kill()

	var clean_text: String = text.strip_edges()
	if clean_text == "":
		clean_text = "REINFORCEMENTS ARRIVED!"
	_reinforcements_label.text = clean_text
	_reinforcements_panel.visible = true

	if not is_inside_tree():
		_reinforcements_panel.modulate.a = 1.0
		return

	_reinforcements_panel.modulate.a = 0.0
	_reinforcements_tween = create_tween()
	_reinforcements_tween.tween_property(_reinforcements_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reinforcements_tween.tween_interval(1.65)
	_reinforcements_tween.tween_property(_reinforcements_panel, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_reinforcements_tween.tween_callback(_hide_reinforcements_banner)


static func get_rank_color(rank: String) -> Color:
	match rank.strip_edges().to_upper():
		"S":
			return Color("#fde047")
		"A":
			return Color("#2ecc71")
		"B":
			return Color("#60a5fa")
		"C":
			return Color("#f59e0b")
		_:
			return TacticalUiTheme.COLOR_ACCENT_GOLD


func show_battle_result(
	victory: bool,
	summary: String,
	rank: String = "",
	detail: String = "",
	can_rollback: bool = false,
	badges: Array = []
) -> void:
	_ensure_ui_built()
	set_result_can_rollback(can_rollback)
	_result_title_label.text = "VICTORY" if victory else "DEFEAT"
	var title_col: Color = TacticalUiTheme.COLOR_ACCENT_GOLD if victory else TacticalUiTheme.COLOR_ENEMY_CRIMSON
	_result_title_label.add_theme_color_override("font_color", title_col)
	_result_summary_label.text = summary if summary != "" else (
		"All enemy forces have been routed." if victory else "Your forces have fallen on the field."
	)

	var clean_rank: String = rank.strip_edges().to_upper()
	if _result_rank_panel != null and _result_rank_label != null:
		_result_rank_panel.visible = clean_rank != ""
		_result_rank_label.text = clean_rank
		var rank_col: Color = get_rank_color(clean_rank)
		_result_rank_label.add_theme_color_override("font_color", rank_col)
		if _result_rank_style != null:
			_result_rank_style.border_color = rank_col
			_result_rank_style.bg_color = Color(rank_col.r * 0.16 + 0.03, rank_col.g * 0.16 + 0.03, rank_col.b * 0.16 + 0.04, 0.96)
	if _result_detail_label != null:
		var clean_detail: String = detail.strip_edges()
		_result_detail_label.text = clean_detail
		_result_detail_label.visible = clean_detail != ""

	var typed_badges: Array[String] = []
	for entry: Variant in badges:
		if entry is String or entry is StringName:
			typed_badges.append(String(entry))
	set_result_badges(typed_badges)

	_result_overlay.visible = true
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var nav_buttons: Array[Button] = get_result_nav_buttons()
	var restart_idx: int = nav_buttons.find(_result_restart_btn)
	_result_focus_index = maxi(0, restart_idx)
	if is_inside_tree():
		UiScreen.focus_deferred(_result_restart_btn)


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
			return "No Deaths"
		"speed_clear", "speed":
			return "Speed"
		"trial_clear", "trial":
			return "Trial"
		_:
			return key.replace("_", " ").capitalize()


func set_result_badges(badges: Array[String]) -> void:
	_ensure_ui_built()
	var cleaned: Array[String] = []
	var display: Array[String] = []
	for raw_entry: String in badges:
		var label_text: String = format_result_badge(raw_entry)
		if label_text != "" and not display.has(label_text):
			display.append(label_text)
			cleaned.append(raw_entry.strip_edges())
	_result_badges = cleaned
	if _result_badges_panel == null or _result_badges_label == null:
		return
	if display.is_empty():
		_result_badges_panel.visible = false
		_result_badges_label.text = ""
		return
	_result_badges_label.text = "★ " + " · ".join(display)
	_result_badges_panel.visible = true


func get_result_badges() -> Array[String]:
	return _result_badges.duplicate()


func hide_battle_result() -> void:
	if not _ui_built or _result_overlay == null:
		return
	_result_overlay.visible = false
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_result_can_rollback(can: bool) -> void:
	_ensure_ui_built()
	_result_can_rollback = can
	if _result_rollback_btn != null:
		_result_rollback_btn.visible = can
		_result_rollback_btn.disabled = not can
		_result_rollback_btn.focus_mode = Control.FOCUS_ALL if can else Control.FOCUS_NONE
	_refresh_result_focus_neighbors()
	var nav_buttons: Array[Button] = get_result_nav_buttons()
	if _result_focus_index < 0 or _result_focus_index >= nav_buttons.size():
		var restart_idx: int = nav_buttons.find(_result_restart_btn)
		_result_focus_index = maxi(0, restart_idx)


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


func _on_result_rollback_pressed() -> void:
	quick_rollback_requested.emit()
	rollback_clicked.emit()


func show_status_toast(text: String) -> void:
	_ensure_ui_built()
	if text == "":
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = text
	_toast_panel.visible = true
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

	_build_turn_banner()
	_build_minimap()
	_build_combat_log_drawer()
	_build_unit_card()
	_build_terrain_card()
	_build_control_hints_bar()
	_build_status_toast()
	_build_xp_gain_banner()
	_build_level_up_banner()
	_build_phase_banner()
	_build_objective_panel()
	_build_replay_banner()
	_build_reinforcements_banner()
	_build_battle_result_overlay()

	update_turn_info(1, "player", 0, 0, false, false, 0)
	update_control_hints(InputConfig.new(), InputRouter.DEVICE_KEYBOARD)


func _build_turn_banner() -> void:
	_turn_panel = PanelContainer.new()
	_turn_panel.anchor_left = 0.0
	_turn_panel.anchor_top = 0.0
	_turn_panel.anchor_right = 0.0
	_turn_panel.anchor_bottom = 0.0
	_turn_panel.offset_left = 14.0
	_turn_panel.offset_top = 12.0
	_turn_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_turn_panel.add_theme_stylebox_override("panel", _make_compact_slate_style())
	add_child(_turn_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_turn_panel.add_child(vbox)

	# Row 1: Faction badge, Turn #, unit counts
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	_faction_badge_panel = PanelContainer.new()
	top_row.add_child(_faction_badge_panel)

	_faction_badge_label = Label.new()
	_faction_badge_label.text = "PLAYER PHASE"
	_faction_badge_label.add_theme_font_size_override("font_size", 13)
	_faction_badge_panel.add_child(_faction_badge_label)

	_turn_number_label = Label.new()
	_turn_number_label.text = "TURN 1"
	_turn_number_label.add_theme_font_size_override("font_size", 14)
	_turn_number_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	top_row.add_child(_turn_number_label)

	_unit_counts_label = Label.new()
	_unit_counts_label.text = "Player: 0  •  Enemy: 0"
	_unit_counts_label.add_theme_font_size_override("font_size", 13)
	_unit_counts_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	top_row.add_child(_unit_counts_label)

	# Row 2: Quick clickable mouse actions
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_row)

	_end_turn_btn = _make_hud_button("End Turn", _on_end_turn_pressed)
	_rollback_btn = _make_hud_button("Undo", _on_rollback_pressed)
	_danger_zone_btn = _make_hud_button("Danger Zone", _on_danger_zone_pressed)
	_combat_log_btn = _make_hud_button("Log", _on_combat_log_pressed)
	_combat_log_btn.custom_minimum_size = Vector2(48.0, 28.0)
	_pause_btn = _make_hud_button("Menu", _on_pause_pressed)

	btn_row.add_child(_end_turn_btn)
	btn_row.add_child(_rollback_btn)
	btn_row.add_child(_danger_zone_btn)
	btn_row.add_child(_combat_log_btn)
	btn_row.add_child(_pause_btn)


func _make_hud_button(label_text: String, handler: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(72.0, 28.0)
	btn.add_theme_font_size_override("font_size", 12)
	btn.pressed.connect(handler)
	return btn


func _build_minimap() -> void:
	_minimap_panel = PanelContainer.new()
	_minimap_panel.anchor_left = 1.0
	_minimap_panel.anchor_right = 1.0
	_minimap_panel.anchor_top = 0.0
	_minimap_panel.anchor_bottom = 0.0
	_minimap_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_minimap_panel.grow_vertical = Control.GROW_DIRECTION_END
	_minimap_panel.offset_left = -14.0
	_minimap_panel.offset_right = -14.0
	_minimap_panel.offset_top = 12.0
	_minimap_panel.offset_bottom = 12.0
	_minimap_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_minimap_panel.visible = false
	_minimap_panel.add_theme_stylebox_override("panel", _make_compact_slate_style())
	add_child(_minimap_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_minimap_panel.add_child(vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	_minimap_title_label = Label.new()
	_minimap_title_label.text = "MAP"
	_minimap_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimap_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_minimap_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_title_label.add_theme_font_size_override("font_size", 11)
	_minimap_title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	header_row.add_child(_minimap_title_label)

	_minimap_toggle_btn = Button.new()
	_minimap_toggle_btn.text = "–"
	_minimap_toggle_btn.focus_mode = Control.FOCUS_NONE
	_minimap_toggle_btn.custom_minimum_size = Vector2(20.0, 18.0)
	_minimap_toggle_btn.add_theme_font_size_override("font_size", 11)
	_minimap_toggle_btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	var toggle_normal: StyleBoxFlat = StyleBoxFlat.new()
	toggle_normal.bg_color = Color(0.11, 0.15, 0.23, 0.9)
	toggle_normal.border_color = Color(0.79, 0.64, 0.29, 0.5)
	toggle_normal.set_border_width_all(1)
	toggle_normal.set_corner_radius_all(3)
	toggle_normal.content_margin_left = 4.0
	toggle_normal.content_margin_right = 4.0
	toggle_normal.content_margin_top = 0.0
	toggle_normal.content_margin_bottom = 0.0
	var toggle_hover: StyleBoxFlat = toggle_normal.duplicate() as StyleBoxFlat
	toggle_hover.bg_color = Color(0.18, 0.24, 0.35, 0.95)
	toggle_hover.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	var toggle_pressed: StyleBoxFlat = toggle_normal.duplicate() as StyleBoxFlat
	toggle_pressed.bg_color = Color(0.08, 0.11, 0.17, 0.95)
	_minimap_toggle_btn.add_theme_stylebox_override("normal", toggle_normal)
	_minimap_toggle_btn.add_theme_stylebox_override("hover", toggle_hover)
	_minimap_toggle_btn.add_theme_stylebox_override("pressed", toggle_pressed)
	_minimap_toggle_btn.pressed.connect(_on_minimap_toggle_pressed)
	header_row.add_child(_minimap_toggle_btn)

	_minimap_frame = PanelContainer.new()
	_minimap_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_minimap_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame_style: StyleBoxFlat = StyleBoxFlat.new()
	frame_style.bg_color = Color("#0b0f17")
	frame_style.border_color = Color(0.79, 0.64, 0.29, 0.55)
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(2)
	frame_style.content_margin_left = 1.0
	frame_style.content_margin_right = 1.0
	frame_style.content_margin_top = 1.0
	frame_style.content_margin_bottom = 1.0
	_minimap_frame.add_theme_stylebox_override("panel", frame_style)
	vbox.add_child(_minimap_frame)

	_minimap_canvas = _MinimapCanvas.new()
	_minimap_canvas.custom_minimum_size = MINIMAP_MAX_SIZE
	_minimap_canvas.tile_clicked.connect(_on_minimap_tile_clicked)
	_minimap_frame.add_child(_minimap_canvas)


func _reset_minimap_panel_bounds() -> void:
	if _minimap_panel == null:
		return
	_minimap_panel.offset_left = -14.0
	_minimap_panel.offset_right = -14.0
	_minimap_panel.offset_top = 12.0
	_minimap_panel.offset_bottom = 12.0


func _build_combat_log_drawer() -> void:
	_combat_log_panel = PanelContainer.new()
	_combat_log_panel.name = "CombatLogPanel"
	_combat_log_panel.anchor_left = 1.0
	_combat_log_panel.anchor_right = 1.0
	_combat_log_panel.anchor_top = 0.0
	_combat_log_panel.anchor_bottom = 0.0
	_combat_log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_combat_log_panel.grow_vertical = Control.GROW_DIRECTION_END
	_combat_log_panel.offset_left = -14.0
	_combat_log_panel.offset_right = -14.0
	_combat_log_panel.offset_top = 212.0
	_combat_log_panel.offset_bottom = 212.0
	_combat_log_panel.custom_minimum_size = Vector2(COMBAT_LOG_PANEL_WIDTH, COMBAT_LOG_PANEL_HEIGHT)
	# STOP blocks board clicks behind the docked drawer; child labels stay IGNORE.
	_combat_log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_combat_log_panel.visible = _combat_log_open
	_combat_log_panel.add_theme_stylebox_override("panel", _make_compact_slate_style())
	add_child(_combat_log_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_combat_log_panel.add_child(vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 6)
	vbox.add_child(header_row)

	var title_label: Label = Label.new()
	title_label.text = "COMBAT LOG"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", 11)
	title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	header_row.add_child(title_label)

	var close_btn: Button = Button.new()
	close_btn.text = "×"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(20.0, 18.0)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	close_btn.pressed.connect(func() -> void: set_combat_log_visible(false))
	header_row.add_child(close_btn)

	_combat_log_scroll = ScrollContainer.new()
	_combat_log_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_log_scroll.custom_minimum_size = Vector2(0.0, COMBAT_LOG_PANEL_HEIGHT - 44.0)
	_combat_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_combat_log_scroll.follow_focus = false
	vbox.add_child(_combat_log_scroll)

	_combat_log_list = VBoxContainer.new()
	_combat_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_log_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_log_list.add_theme_constant_override("separation", 3)
	_combat_log_scroll.add_child(_combat_log_list)
	_rebuild_combat_log_entries()


func _build_unit_card() -> void:
	_unit_card_panel = PanelContainer.new()
	_unit_card_panel.anchor_left = 0.0
	_unit_card_panel.anchor_right = 0.0
	_unit_card_panel.anchor_top = 1.0
	_unit_card_panel.anchor_bottom = 1.0
	_unit_card_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_unit_card_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_unit_card_panel.offset_left = 14.0
	_unit_card_panel.offset_bottom = -14.0
	_unit_card_panel.custom_minimum_size = Vector2(304.0, 0.0)
	# STOP blocks board clicks behind the docked card; child labels/containers stay IGNORE.
	_unit_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_unit_card_panel.visible = false
	_unit_card_panel.add_theme_stylebox_override("panel", _make_compact_slate_style())
	add_child(_unit_card_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 5)
	_unit_card_panel.add_child(vbox)

	# Thin faction color accent bar (blue/green/red — identifies faction without coloring HP bar)
	_unit_faction_bar = ColorRect.new()
	_unit_faction_bar.custom_minimum_size = Vector2(0.0, 4.0)
	_unit_faction_bar.color = TacticalUiTheme.COLOR_PLAYER_BLUE
	_unit_faction_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_unit_faction_bar)

	# Body: portrait thumbnail on the left, compact stat rows on the right.
	_unit_body_row = HBoxContainer.new()
	_unit_body_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_body_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_unit_body_row)

	_unit_portrait_frame = PanelContainer.new()
	_unit_portrait_frame.custom_minimum_size = Vector2(UNIT_PORTRAIT_SIZE, UNIT_PORTRAIT_SIZE)
	_unit_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_unit_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_portrait_frame.visible = false
	var portrait_style: StyleBoxFlat = StyleBoxFlat.new()
	portrait_style.bg_color = Color("#0b0f17")
	portrait_style.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	portrait_style.set_border_width_all(1)
	portrait_style.set_corner_radius_all(3)
	portrait_style.content_margin_left = 1.0
	portrait_style.content_margin_right = 1.0
	portrait_style.content_margin_top = 1.0
	portrait_style.content_margin_bottom = 1.0
	_unit_portrait_frame.add_theme_stylebox_override("panel", portrait_style)
	_unit_body_row.add_child(_unit_portrait_frame)

	_unit_portrait_rect = TextureRect.new()
	_unit_portrait_rect.name = "UnitPortrait"
	_unit_portrait_rect.custom_minimum_size = Vector2(UNIT_PORTRAIT_SIZE, UNIT_PORTRAIT_SIZE)
	_unit_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_unit_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_unit_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_portrait_rect.visible = false
	_unit_portrait_rect.clip_contents = true
	_unit_portrait_frame.add_child(_unit_portrait_rect)
	_unit_portrait = _unit_portrait_rect

	_unit_info_vbox = VBoxContainer.new()
	_unit_info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_info_vbox.add_theme_constant_override("separation", 5)
	_unit_body_row.add_child(_unit_info_vbox)

	# Row 1: Name + Gold Lv badge + Class + Status tag
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 7)
	_unit_info_vbox.add_child(header_row)

	_unit_name_label = Label.new()
	_unit_name_label.text = "Unit"
	_unit_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_name_label.clip_text = true
	_unit_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_unit_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_name_label.add_theme_font_size_override("font_size", 15)
	_unit_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	header_row.add_child(_unit_name_label)

	_unit_level_panel = PanelContainer.new()
	_unit_level_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_level_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lvl_style: StyleBoxFlat = StyleBoxFlat.new()
	lvl_style.bg_color = Color("#2b210b")
	lvl_style.border_color = COLOR_XP_GOLD
	lvl_style.set_border_width_all(1)
	lvl_style.set_corner_radius_all(3)
	lvl_style.content_margin_left = 5.0
	lvl_style.content_margin_right = 5.0
	lvl_style.content_margin_top = 1.0
	lvl_style.content_margin_bottom = 1.0
	_unit_level_panel.add_theme_stylebox_override("panel", lvl_style)
	header_row.add_child(_unit_level_panel)

	_unit_level_label = Label.new()
	_unit_level_label.text = "Lv 1"
	_unit_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_level_label.add_theme_font_size_override("font_size", 11)
	_unit_level_label.add_theme_color_override("font_color", COLOR_XP_GOLD)
	_unit_level_panel.add_child(_unit_level_label)

	_unit_class_label = Label.new()
	_unit_class_label.text = "Class"
	_unit_class_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_class_label.clip_text = true
	_unit_class_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_unit_class_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_class_label.add_theme_font_size_override("font_size", 13)
	_unit_class_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	header_row.add_child(_unit_class_label)

	_unit_status_label = Label.new()
	_unit_status_label.text = "READY"
	_unit_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_status_label.add_theme_font_size_override("font_size", 11)
	header_row.add_child(_unit_status_label)

	# Row 2: Crisp health-colored HP bar + numeric readout
	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	_unit_info_vbox.add_child(hp_row)

	var hp_tag: Label = Label.new()
	hp_tag.text = "HP"
	hp_tag.custom_minimum_size = Vector2(22.0, 0.0)
	hp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_tag.add_theme_font_size_override("font_size", 12)
	hp_tag.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	hp_row.add_child(hp_tag)

	_unit_hp_bar = ProgressBar.new()
	_unit_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_hp_bar.custom_minimum_size = Vector2(140.0, 13.0)
	_unit_hp_bar.show_percentage = false
	_unit_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_hp_bar.add_theme_stylebox_override("background", _make_hp_bar_bg_style())
	_unit_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(1.0))
	hp_row.add_child(_unit_hp_bar)

	_unit_hp_value_label = Label.new()
	_unit_hp_value_label.text = "20 / 20"
	_unit_hp_value_label.custom_minimum_size = Vector2(62.0, 0.0)
	_unit_hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_unit_hp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_hp_value_label.add_theme_font_size_override("font_size", 13)
	_unit_hp_value_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	hp_row.add_child(_unit_hp_value_label)

	# Row 3: Slim gold XP progress bar + compact XP readout
	var xp_row: HBoxContainer = HBoxContainer.new()
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_theme_constant_override("separation", 8)
	_unit_xp_row = xp_row
	_unit_info_vbox.add_child(xp_row)

	var xp_tag: Label = Label.new()
	xp_tag.text = "XP"
	xp_tag.custom_minimum_size = Vector2(22.0, 0.0)
	xp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_tag.add_theme_font_size_override("font_size", 10)
	xp_tag.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	xp_row.add_child(xp_tag)

	_unit_xp_bar = ProgressBar.new()
	_unit_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_xp_bar.custom_minimum_size = Vector2(140.0, 6.0)
	_unit_xp_bar.show_percentage = false
	_unit_xp_bar.min_value = 0.0
	_unit_xp_bar.max_value = 100.0
	_unit_xp_bar.value = 0.0
	_unit_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_xp_bar.add_theme_stylebox_override("background", _make_hp_bar_bg_style())
	_unit_xp_bar.add_theme_stylebox_override("fill", _make_solid_bar_fill(COLOR_XP_GOLD))
	xp_row.add_child(_unit_xp_bar)

	_unit_xp_value_label = Label.new()
	_unit_xp_value_label.text = "XP 0/100"
	_unit_xp_value_label.custom_minimum_size = Vector2(62.0, 0.0)
	_unit_xp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_unit_xp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_xp_value_label.add_theme_font_size_override("font_size", 11)
	_unit_xp_value_label.add_theme_color_override("font_color", COLOR_XP_GOLD)
	xp_row.add_child(_unit_xp_value_label)

	# Row 4: Single concise Weapon + Weight + MOV (+ ENC!) line.
	# Clipped so long weapon names + ENC! never widen the card into the hints bar.
	_unit_loadout_label = Label.new()
	_unit_loadout_label.text = "Unarmed  •  Wt 0  •  MOV 5"
	_unit_loadout_label.custom_minimum_size = Vector2(0.0, 0.0)
	_unit_loadout_label.clip_text = true
	_unit_loadout_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_unit_loadout_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_loadout_label.add_theme_font_size_override("font_size", 11)
	_unit_loadout_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_unit_info_vbox.add_child(_unit_loadout_label)

	# Compact status effect pills row (hidden when unit has no active status effects)
	_unit_status_pills_flow = HFlowContainer.new()
	_unit_status_pills_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_status_pills_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_status_pills_flow.add_theme_constant_override("h_separation", 4)
	_unit_status_pills_flow.add_theme_constant_override("v_separation", 3)
	_unit_status_pills_flow.visible = false
	_unit_info_vbox.add_child(_unit_status_pills_flow)

	# Row 5: Subtle muted Inspect hint
	_unit_inspect_hint_label = Label.new()
	_unit_inspect_hint_label.text = "Press [I] to Inspect"
	_unit_inspect_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_inspect_hint_label.add_theme_font_size_override("font_size", 11)
	_unit_inspect_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_unit_info_vbox.add_child(_unit_inspect_hint_label)


func _build_terrain_card() -> void:
	_terrain_card_panel = PanelContainer.new()
	_terrain_card_panel.anchor_left = 1.0
	_terrain_card_panel.anchor_right = 1.0
	_terrain_card_panel.anchor_top = 1.0
	_terrain_card_panel.anchor_bottom = 1.0
	_terrain_card_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_terrain_card_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_terrain_card_panel.offset_right = -14.0
	_terrain_card_panel.offset_bottom = -14.0
	_terrain_card_panel.custom_minimum_size = Vector2(236.0, 0.0)
	# STOP blocks board clicks behind the docked card; child labels/containers stay IGNORE.
	_terrain_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_terrain_card_panel.visible = false
	_terrain_card_panel.add_theme_stylebox_override("panel", _make_compact_slate_style())
	add_child(_terrain_card_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_terrain_card_panel.add_child(vbox)

	_terrain_color_bar = ColorRect.new()
	_terrain_color_bar.custom_minimum_size = Vector2(0.0, 4.0)
	_terrain_color_bar.color = Color("#6b8e4e")
	_terrain_color_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_terrain_color_bar)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	_terrain_name_label = Label.new()
	_terrain_name_label.text = "Plain"
	_terrain_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_terrain_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_name_label.add_theme_font_size_override("font_size", 15)
	_terrain_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	header_row.add_child(_terrain_name_label)

	_terrain_pos_label = Label.new()
	_terrain_pos_label.text = "(0, 0)"
	_terrain_pos_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_pos_label.add_theme_font_size_override("font_size", 12)
	_terrain_pos_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	header_row.add_child(_terrain_pos_label)

	# Single concise bonus row
	_terrain_bonus_label = Label.new()
	_terrain_bonus_label.text = "AVO +0   DEF +0   RES +0"
	_terrain_bonus_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_bonus_label.add_theme_font_size_override("font_size", 12)
	_terrain_bonus_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	vbox.add_child(_terrain_bonus_label)

	# Elevation + conditional Heal/Burn row
	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_theme_constant_override("separation", 8)
	vbox.add_child(meta_row)

	_terrain_elev_label = Label.new()
	_terrain_elev_label.text = "Elev 0.0"
	_terrain_elev_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_terrain_elev_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_elev_label.add_theme_font_size_override("font_size", 12)
	_terrain_elev_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	meta_row.add_child(_terrain_elev_label)

	_terrain_cost_label = Label.new()
	_terrain_cost_label.name = "TerrainCostLabel"
	_terrain_cost_label.text = "Cost 1"
	_terrain_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_cost_label.add_theme_font_size_override("font_size", 12)
	_terrain_cost_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	meta_row.add_child(_terrain_cost_label)

	_terrain_heal_label = Label.new()
	_terrain_heal_label.text = ""
	_terrain_heal_label.visible = false
	_terrain_heal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_heal_label.add_theme_font_size_override("font_size", 12)
	meta_row.add_child(_terrain_heal_label)

	# Conditional Structure HP section
	_terrain_hp_box = VBoxContainer.new()
	_terrain_hp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_hp_box.add_theme_constant_override("separation", 3)
	_terrain_hp_box.visible = false
	vbox.add_child(_terrain_hp_box)

	var hp_hdr_row: HBoxContainer = HBoxContainer.new()
	hp_hdr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_hdr_row.add_theme_constant_override("separation", 6)
	_terrain_hp_box.add_child(hp_hdr_row)

	_terrain_hp_label = Label.new()
	_terrain_hp_label.text = "Structure HP: 15 / 15"
	_terrain_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_terrain_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_hp_label.add_theme_font_size_override("font_size", 11)
	_terrain_hp_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	hp_hdr_row.add_child(_terrain_hp_label)

	_terrain_hp_dest_label = Label.new()
	_terrain_hp_dest_label.text = "→ Rubble"
	_terrain_hp_dest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_hp_dest_label.add_theme_font_size_override("font_size", 11)
	_terrain_hp_dest_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	hp_hdr_row.add_child(_terrain_hp_dest_label)

	_terrain_hp_bar = ProgressBar.new()
	_terrain_hp_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_terrain_hp_bar.show_percentage = false
	_terrain_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_hp_bar.add_theme_stylebox_override("background", _make_hp_bar_bg_style())
	_terrain_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(1.0))
	_terrain_hp_box.add_child(_terrain_hp_bar)

	# Conditional amber strike / transition preview banner
	_terrain_preview_panel = PanelContainer.new()
	_terrain_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_preview_panel.visible = false
	var prev_style: StyleBoxFlat = StyleBoxFlat.new()
	prev_style.bg_color = Color("#2f1f0c")
	prev_style.border_color = COLOR_HP_MID
	prev_style.set_border_width_all(1)
	prev_style.set_corner_radius_all(3)
	prev_style.content_margin_left = 8.0
	prev_style.content_margin_right = 8.0
	prev_style.content_margin_top = 3.0
	prev_style.content_margin_bottom = 3.0
	_terrain_preview_panel.add_theme_stylebox_override("panel", prev_style)
	vbox.add_child(_terrain_preview_panel)

	_terrain_preview_label = Label.new()
	_terrain_preview_label.text = ""
	_terrain_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_terrain_preview_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_preview_label.add_theme_font_size_override("font_size", 12)
	_terrain_preview_label.add_theme_color_override("font_color", Color("#fcd34d"))
	_terrain_preview_panel.add_child(_terrain_preview_label)


func _build_control_hints_bar() -> void:
	_hints_panel = PanelContainer.new()
	_hints_panel.anchor_left = 0.5
	_hints_panel.anchor_right = 0.5
	_hints_panel.anchor_top = 1.0
	_hints_panel.anchor_bottom = 1.0
	_hints_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Fixed max width centered between the bottom-left unit card (~304px) and
	# bottom-right terrain card (~236px) at 1280x720; long rebound key names wrap.
	_hints_panel.offset_left = -HINTS_MAX_WIDTH * 0.5
	_hints_panel.offset_right = HINTS_MAX_WIDTH * 0.5
	_hints_panel.offset_top = -56.0
	_hints_panel.offset_bottom = -12.0
	_hints_panel.clip_contents = false
	# STOP blocks board clicks behind the docked hints bar; inner label stays IGNORE.
	_hints_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var bar_style: StyleBoxFlat = StyleBoxFlat.new()
	bar_style.bg_color = Color(0.06, 0.08, 0.13, 0.84)
	bar_style.border_color = Color(0.79, 0.64, 0.29, 0.45)
	bar_style.set_border_width_all(1)
	bar_style.set_corner_radius_all(3)
	bar_style.content_margin_left = 12.0
	bar_style.content_margin_right = 12.0
	bar_style.content_margin_top = 5.0
	bar_style.content_margin_bottom = 5.0
	_hints_panel.add_theme_stylebox_override("panel", bar_style)
	add_child(_hints_panel)

	_hints_label = Label.new()
	_hints_label.text = ""
	_hints_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hints_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hints_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hints_label.clip_text = false
	_hints_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_label.add_theme_font_size_override("font_size", 12)
	_hints_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_hints_panel.add_child(_hints_label)


func _build_status_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.offset_top = 18.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false

	var toast_style: StyleBoxFlat = StyleBoxFlat.new()
	toast_style.bg_color = Color(0.08, 0.11, 0.18, 0.92)
	toast_style.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	toast_style.set_border_width_all(1)
	toast_style.set_corner_radius_all(4)
	toast_style.content_margin_left = 16.0
	toast_style.content_margin_right = 16.0
	toast_style.content_margin_top = 7.0
	toast_style.content_margin_bottom = 7.0
	_toast_panel.add_theme_stylebox_override("panel", toast_style)
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.text = ""
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_toast_panel.add_child(_toast_label)


func _build_xp_gain_banner() -> void:
	_xp_banner_panel = PanelContainer.new()
	_xp_banner_panel.anchor_left = 0.5
	_xp_banner_panel.anchor_right = 0.5
	_xp_banner_panel.anchor_top = 0.0
	_xp_banner_panel.anchor_bottom = 0.0
	_xp_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_xp_banner_panel.offset_top = 58.0
	_xp_banner_panel.custom_minimum_size = Vector2(320.0, 0.0)
	_xp_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_banner_panel.visible = false

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.10, 0.16, 0.95)
	style.border_color = COLOR_XP_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_xp_banner_panel.add_theme_stylebox_override("panel", style)
	add_child(_xp_banner_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 5)
	_xp_banner_panel.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	_xp_banner_name_label = Label.new()
	_xp_banner_name_label.text = "Unit   Lv 1"
	_xp_banner_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_banner_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_banner_name_label.add_theme_font_size_override("font_size", 14)
	_xp_banner_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	top_row.add_child(_xp_banner_name_label)

	_xp_banner_gain_label = Label.new()
	_xp_banner_gain_label.text = "+25 XP"
	_xp_banner_gain_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_banner_gain_label.add_theme_font_size_override("font_size", 14)
	_xp_banner_gain_label.add_theme_color_override("font_color", COLOR_XP_GOLD)
	top_row.add_child(_xp_banner_gain_label)

	var bar_row: HBoxContainer = HBoxContainer.new()
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bar_row)

	_xp_banner_bar = ProgressBar.new()
	_xp_banner_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_banner_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_banner_bar.custom_minimum_size = Vector2(210.0, 10.0)
	_xp_banner_bar.show_percentage = false
	_xp_banner_bar.min_value = 0.0
	_xp_banner_bar.max_value = 100.0
	_xp_banner_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_banner_bar.add_theme_stylebox_override("background", _make_hp_bar_bg_style())
	_xp_banner_bar.add_theme_stylebox_override("fill", _make_solid_bar_fill(COLOR_XP_GOLD))
	bar_row.add_child(_xp_banner_bar)

	_xp_banner_value_label = Label.new()
	_xp_banner_value_label.text = "25 / 100"
	_xp_banner_value_label.custom_minimum_size = Vector2(56.0, 0.0)
	_xp_banner_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_xp_banner_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_banner_value_label.add_theme_font_size_override("font_size", 12)
	_xp_banner_value_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	bar_row.add_child(_xp_banner_value_label)


func _build_level_up_banner() -> void:
	_level_up_panel = PanelContainer.new()
	_level_up_panel.anchor_left = 0.5
	_level_up_panel.anchor_right = 0.5
	_level_up_panel.anchor_top = 0.0
	_level_up_panel.anchor_bottom = 0.0
	_level_up_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_level_up_panel.offset_top = 126.0
	_level_up_panel.custom_minimum_size = Vector2(390.0, 0.0)
	_level_up_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_up_panel.visible = false

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.16, 0.96)
	style.border_color = COLOR_XP_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_level_up_panel.add_theme_stylebox_override("panel", style)
	add_child(_level_up_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	_level_up_panel.add_child(vbox)

	var accent: ColorRect = ColorRect.new()
	accent.custom_minimum_size = Vector2(0.0, 3.0)
	accent.color = COLOR_XP_GOLD
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(accent)

	_level_up_title_label = Label.new()
	_level_up_title_label.text = "★ LEVEL UP! ★"
	_level_up_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_up_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_up_title_label.add_theme_font_size_override("font_size", 17)
	_level_up_title_label.add_theme_color_override("font_color", Color("#ffd866"))
	vbox.add_child(_level_up_title_label)

	_level_up_chips_flow = HFlowContainer.new()
	_level_up_chips_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_level_up_chips_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_up_chips_flow.add_theme_constant_override("h_separation", 6)
	_level_up_chips_flow.add_theme_constant_override("v_separation", 5)
	vbox.add_child(_level_up_chips_flow)


func _build_phase_banner() -> void:
	_phase_banner_panel = PanelContainer.new()
	_phase_banner_panel.anchor_left = 0.0
	_phase_banner_panel.anchor_right = 1.0
	_phase_banner_panel.anchor_top = 0.5
	_phase_banner_panel.anchor_bottom = 0.5
	_phase_banner_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_phase_banner_panel.offset_top = -54.0
	_phase_banner_panel.offset_bottom = 54.0
	_phase_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_banner_panel.visible = false

	var ribbon_style: StyleBoxFlat = StyleBoxFlat.new()
	ribbon_style.bg_color = Color(0.05, 0.07, 0.12, 0.88)
	ribbon_style.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	ribbon_style.border_width_top = 2
	ribbon_style.border_width_bottom = 2
	ribbon_style.content_margin_left = 0.0
	ribbon_style.content_margin_right = 0.0
	ribbon_style.content_margin_top = 0.0
	ribbon_style.content_margin_bottom = 0.0
	_phase_banner_panel.add_theme_stylebox_override("panel", ribbon_style)
	add_child(_phase_banner_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_phase_banner_panel.add_child(vbox)

	_phase_banner_accent_top = ColorRect.new()
	_phase_banner_accent_top.custom_minimum_size = Vector2(0.0, 3.0)
	_phase_banner_accent_top.color = TacticalUiTheme.COLOR_PLAYER_BLUE
	_phase_banner_accent_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_phase_banner_accent_top)

	_phase_banner_title = Label.new()
	_phase_banner_title.text = "PLAYER PHASE"
	_phase_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_banner_title.add_theme_font_size_override("font_size", 34)
	_phase_banner_title.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_phase_banner_title)

	_phase_banner_subtitle = Label.new()
	_phase_banner_subtitle.text = "TURN 1"
	_phase_banner_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_banner_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_banner_subtitle.add_theme_font_size_override("font_size", 14)
	_phase_banner_subtitle.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	vbox.add_child(_phase_banner_subtitle)

	_phase_banner_accent_bot = ColorRect.new()
	_phase_banner_accent_bot.custom_minimum_size = Vector2(0.0, 3.0)
	_phase_banner_accent_bot.color = TacticalUiTheme.COLOR_PLAYER_BLUE
	_phase_banner_accent_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_phase_banner_accent_bot)


func _build_objective_panel() -> void:
	_objective_panel = PanelContainer.new()
	_objective_panel.name = "ObjectivePanel"
	_objective_panel.anchor_left = 0.0
	_objective_panel.anchor_right = 0.0
	_objective_panel.anchor_top = 0.0
	_objective_panel.anchor_bottom = 0.0
	_objective_panel.offset_left = 14.0
	_objective_panel.offset_top = 108.0
	_objective_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_objective_panel.grow_vertical = Control.GROW_DIRECTION_END
	_objective_panel.custom_minimum_size = Vector2(286.0, 0.0)
	# STOP blocks accidental board clicks behind the compact objective panel.
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_objective_panel.visible = false

	_objective_style = StyleBoxFlat.new()
	_objective_style.bg_color = Color(0.06, 0.08, 0.13, 0.92)
	_objective_style.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_objective_style.border_width_left = 3
	_objective_style.border_width_top = 1
	_objective_style.border_width_right = 1
	_objective_style.border_width_bottom = 1
	_objective_style.set_corner_radius_all(4)
	_objective_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	_objective_style.shadow_size = 5
	_objective_style.content_margin_left = 0.0
	_objective_style.content_margin_right = 0.0
	_objective_style.content_margin_top = 0.0
	_objective_style.content_margin_bottom = 0.0
	_objective_panel.add_theme_stylebox_override("panel", _objective_style)
	add_child(_objective_panel)

	var outer_hbox: HBoxContainer = HBoxContainer.new()
	outer_hbox.add_theme_constant_override("separation", 0)
	outer_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.add_child(outer_hbox)

	_objective_accent_bar = ColorRect.new()
	_objective_accent_bar.custom_minimum_size = Vector2(4.0, 0.0)
	_objective_accent_bar.color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_objective_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_hbox.add_child(_objective_accent_bar)

	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 7)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_hbox.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header_row)

	_objective_header_label = Label.new()
	_objective_header_label.name = "ObjectiveHeaderLabel"
	_objective_header_label.text = "OBJECTIVE"
	_objective_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective_header_label.add_theme_font_size_override("font_size", 11)
	_objective_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_objective_header_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_objective_header_label.add_theme_constant_override("outline_size", 2)
	_objective_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(_objective_header_label)

	_objective_fog_label = Label.new()
	_objective_fog_label.name = "ObjectiveFogLabel"
	_objective_fog_label.text = "FOG OF WAR"
	_objective_fog_label.visible = false
	_objective_fog_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_objective_fog_label.add_theme_font_size_override("font_size", 10)
	_objective_fog_label.add_theme_color_override("font_color", Color("#7dd3fc"))
	_objective_fog_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_objective_fog_label.add_theme_constant_override("outline_size", 2)
	_objective_fog_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(_objective_fog_label)

	_objective_state_label = Label.new()
	_objective_state_label.name = "ObjectiveStateLabel"
	_objective_state_label.text = ""
	_objective_state_label.visible = false
	_objective_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective_state_label.add_theme_font_size_override("font_size", 11)
	_objective_state_label.add_theme_color_override("font_color", Color("#6ee7b7"))
	_objective_state_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_objective_state_label.add_theme_constant_override("outline_size", 2)
	_objective_state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(_objective_state_label)

	_objective_label = Label.new()
	_objective_label.name = "ObjectiveLabel"
	_objective_label.text = ""
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.custom_minimum_size = Vector2(258.0, 0.0)
	_objective_label.add_theme_font_size_override("font_size", 13)
	_objective_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_objective_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_objective_label.add_theme_constant_override("outline_size", 2)
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_objective_label)

	_objective_progress_label = Label.new()
	_objective_progress_label.name = "ObjectiveProgressLabel"
	_objective_progress_label.text = ""
	_objective_progress_label.add_theme_font_size_override("font_size", 12)
	_objective_progress_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_objective_progress_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_objective_progress_label.add_theme_constant_override("outline_size", 2)
	_objective_progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_objective_progress_label)

	_objective_telegraph_label = Label.new()
	_objective_telegraph_label.name = "ReinforcementTelegraphLabel"
	_objective_telegraph_label.text = ""
	_objective_telegraph_label.visible = false
	_objective_telegraph_label.add_theme_font_size_override("font_size", 11)
	_objective_telegraph_label.add_theme_color_override("font_color", Color("#fbbf24"))
	_objective_telegraph_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_objective_telegraph_label.add_theme_constant_override("outline_size", 2)
	_objective_telegraph_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_objective_telegraph_label)


func _build_replay_banner() -> void:
	_replay_banner_panel = PanelContainer.new()
	_replay_banner_panel.name = "ReplayModeBanner"
	_replay_banner_panel.anchor_left = 0.5
	_replay_banner_panel.anchor_right = 0.5
	_replay_banner_panel.anchor_top = 0.0
	_replay_banner_panel.anchor_bottom = 0.0
	_replay_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_replay_banner_panel.grow_vertical = Control.GROW_DIRECTION_END
	_replay_banner_panel.offset_top = 60.0
	_replay_banner_panel.custom_minimum_size = Vector2(340.0, 0.0)
	_replay_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replay_banner_panel.visible = false

	var banner_style: StyleBoxFlat = StyleBoxFlat.new()
	banner_style.bg_color = Color(0.06, 0.09, 0.15, 0.95)
	banner_style.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	banner_style.set_border_width_all(1)
	banner_style.border_width_left = 3
	banner_style.border_width_right = 3
	banner_style.set_corner_radius_all(4)
	banner_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	banner_style.shadow_size = 5
	banner_style.content_margin_left = 16.0
	banner_style.content_margin_right = 16.0
	banner_style.content_margin_top = 7.0
	banner_style.content_margin_bottom = 7.0
	_replay_banner_panel.add_theme_stylebox_override("panel", banner_style)
	add_child(_replay_banner_panel)

	_replay_banner_label = Label.new()
	_replay_banner_label.name = "ReplayModeBannerLabel"
	_replay_banner_label.text = DEFAULT_REPLAY_BANNER_TEXT
	_replay_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_replay_banner_label.add_theme_font_size_override("font_size", 15)
	_replay_banner_label.add_theme_color_override("font_color", Color("#fde68a"))
	_replay_banner_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_replay_banner_label.add_theme_constant_override("outline_size", 3)
	_replay_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replay_banner_panel.add_child(_replay_banner_label)


func _build_reinforcements_banner() -> void:
	_reinforcements_panel = PanelContainer.new()
	_reinforcements_panel.name = "ReinforcementsBanner"
	_reinforcements_panel.anchor_left = 0.5
	_reinforcements_panel.anchor_right = 0.5
	_reinforcements_panel.anchor_top = 0.35
	_reinforcements_panel.anchor_bottom = 0.35
	_reinforcements_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_reinforcements_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_reinforcements_panel.offset_left = -20.0
	_reinforcements_panel.offset_right = 20.0
	_reinforcements_panel.offset_top = -22.0
	_reinforcements_panel.offset_bottom = 22.0
	_reinforcements_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reinforcements_panel.visible = false

	_reinforcements_style = StyleBoxFlat.new()
	_reinforcements_style.bg_color = Color(0.18, 0.07, 0.04, 0.94)
	_reinforcements_style.border_color = Color("#f59e0b")
	_reinforcements_style.set_border_width_all(2)
	_reinforcements_style.border_width_top = 3
	_reinforcements_style.border_width_bottom = 3
	_reinforcements_style.set_corner_radius_all(4)
	_reinforcements_style.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
	_reinforcements_style.shadow_size = 8
	_reinforcements_style.content_margin_left = 22.0
	_reinforcements_style.content_margin_right = 22.0
	_reinforcements_style.content_margin_top = 7.0
	_reinforcements_style.content_margin_bottom = 7.0
	_reinforcements_panel.add_theme_stylebox_override("panel", _reinforcements_style)
	add_child(_reinforcements_panel)

	_reinforcements_label = Label.new()
	_reinforcements_label.name = "ReinforcementsLabel"
	_reinforcements_label.text = "REINFORCEMENTS ARRIVED!"
	_reinforcements_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reinforcements_label.add_theme_font_size_override("font_size", 19)
	_reinforcements_label.add_theme_color_override("font_color", Color("#fde68a"))
	_reinforcements_label.add_theme_color_override("font_outline_color", Color(0.16, 0.04, 0.02, 0.96))
	_reinforcements_label.add_theme_constant_override("outline_size", 4)
	_reinforcements_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reinforcements_panel.add_child(_reinforcements_label)


func _build_battle_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.03, 0.04, 0.08, 0.76)
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.visible = false
	add_child(_result_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(460.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	center.add_child(card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_result_title_label = Label.new()
	_result_title_label.text = "VICTORY"
	_result_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title_label.add_theme_font_size_override("font_size", 36)
	_result_title_label.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_result_title_label)

	# Optional rank badge (S / A / B / C) centered beneath the verdict title
	_result_rank_panel = PanelContainer.new()
	_result_rank_panel.name = "ResultRankBadge"
	_result_rank_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_rank_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_rank_panel.visible = false
	_result_rank_style = StyleBoxFlat.new()
	_result_rank_style.bg_color = Color(0.17, 0.13, 0.04, 0.96)
	_result_rank_style.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_result_rank_style.set_border_width_all(2)
	_result_rank_style.set_corner_radius_all(6)
	_result_rank_style.content_margin_left = 14.0
	_result_rank_style.content_margin_right = 14.0
	_result_rank_style.content_margin_top = 4.0
	_result_rank_style.content_margin_bottom = 4.0
	_result_rank_panel.add_theme_stylebox_override("panel", _result_rank_style)
	vbox.add_child(_result_rank_panel)

	var rank_row: HBoxContainer = HBoxContainer.new()
	rank_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rank_row.add_theme_constant_override("separation", 8)
	rank_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_rank_panel.add_child(rank_row)

	var rank_caption: Label = Label.new()
	rank_caption.text = "RANK"
	rank_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_caption.add_theme_font_size_override("font_size", 11)
	rank_caption.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	rank_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_row.add_child(rank_caption)

	_result_rank_label = Label.new()
	_result_rank_label.name = "ResultRankLabel"
	_result_rank_label.text = "S"
	_result_rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result_rank_label.add_theme_font_size_override("font_size", 26)
	_result_rank_label.add_theme_color_override("font_color", Color("#fde047"))
	_result_rank_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.01, 0.96))
	_result_rank_label.add_theme_constant_override("outline_size", 4)
	_result_rank_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_row.add_child(_result_rank_label)

	vbox.add_child(HSeparator.new())

	_result_summary_label = Label.new()
	_result_summary_label.text = ""
	_result_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_summary_label.custom_minimum_size = Vector2(390.0, 0.0)
	_result_summary_label.add_theme_font_size_override("font_size", 15)
	_result_summary_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	vbox.add_child(_result_summary_label)

	_result_detail_label = Label.new()
	_result_detail_label.name = "ResultDetailLabel"
	_result_detail_label.text = ""
	_result_detail_label.visible = false
	_result_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_detail_label.custom_minimum_size = Vector2(390.0, 0.0)
	_result_detail_label.add_theme_font_size_override("font_size", 13)
	_result_detail_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_result_detail_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_result_detail_label.add_theme_constant_override("outline_size", 2)
	_result_detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_result_detail_label)

	_result_badges_panel = PanelContainer.new()
	_result_badges_panel.name = "ResultBadgesPanel"
	_result_badges_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_badges_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_badges_panel.visible = false
	var badges_style: StyleBoxFlat = StyleBoxFlat.new()
	badges_style.bg_color = Color(0.11, 0.09, 0.04, 0.94)
	badges_style.border_color = Color(0.79, 0.64, 0.29, 0.72)
	badges_style.set_border_width_all(1)
	badges_style.set_corner_radius_all(4)
	badges_style.content_margin_left = 10.0
	badges_style.content_margin_right = 10.0
	badges_style.content_margin_top = 3.0
	badges_style.content_margin_bottom = 3.0
	_result_badges_panel.add_theme_stylebox_override("panel", badges_style)
	vbox.add_child(_result_badges_panel)

	_result_badges_label = Label.new()
	_result_badges_label.name = "ResultBadgesLabel"
	_result_badges_label.text = ""
	_result_badges_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_badges_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_badges_label.add_theme_font_size_override("font_size", 12)
	_result_badges_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_result_badges_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_result_badges_label.add_theme_constant_override("outline_size", 2)
	_result_badges_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_badges_panel.add_child(_result_badges_label)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_result_restart_btn = Button.new()
	_result_restart_btn.text = "Restart Battle"
	_result_restart_btn.custom_minimum_size = Vector2(156.0, 42.0)
	_result_restart_btn.focus_mode = Control.FOCUS_ALL
	_result_restart_btn.pressed.connect(_on_restart_battle_pressed)
	btn_row.add_child(_result_restart_btn)

	_result_rollback_btn = Button.new()
	_result_rollback_btn.text = "Rollback / Undo"
	_result_rollback_btn.custom_minimum_size = Vector2(156.0, 42.0)
	_result_rollback_btn.focus_mode = Control.FOCUS_NONE
	_result_rollback_btn.visible = false
	_result_rollback_btn.disabled = true
	_result_rollback_btn.pressed.connect(_on_result_rollback_pressed)
	btn_row.add_child(_result_rollback_btn)

	_result_title_btn = Button.new()
	_result_title_btn.text = "Return to Title"
	_result_title_btn.custom_minimum_size = Vector2(156.0, 42.0)
	_result_title_btn.focus_mode = Control.FOCUS_ALL
	_result_title_btn.pressed.connect(_on_return_to_title_pressed)
	btn_row.add_child(_result_title_btn)

	_refresh_result_focus_neighbors()


func _make_stat_gain_chip(stat_key: String, gain: int) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color("#0f2e1f")
	box.border_color = COLOR_HP_HIGH
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	box.content_margin_top = 3.0
	box.content_margin_bottom = 3.0
	chip.add_theme_stylebox_override("panel", box)

	var lbl: Label = Label.new()
	lbl.text = "+%d %s" % [gain, stat_key.to_upper()]
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#6ee7b7"))
	chip.add_child(lbl)
	return chip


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
			return "Strike: -%d dmg → %s" % [dmg, target_name]
		return "Destroys → %s" % target_name
	if dmg > 0:
		if tile_max_hp > 0:
			return "Strike: -%d dmg (%d/%d HP)" % [dmg, maxi(0, tile_hp - dmg), tile_max_hp]
		return "Strike: -%d dmg" % dmg
	if target_name != "":
		return "Strike → %s" % target_name
	return "Targetable Terrain"


func _format_terrain_id_name(terrain_id: String) -> String:
	if terrain_id == "":
		return ""
	var words: PackedStringArray = terrain_id.replace("_", " ").split(" ", false)
	var formatted: PackedStringArray = PackedStringArray()
	for w: String in words:
		formatted.append(w.capitalize())
	return " ".join(formatted)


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
	return _make_solid_bar_fill(_get_hp_fill_color(ratio))


func _make_solid_bar_fill(fill_color: Color) -> StyleBoxFlat:
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	return fill


func _make_compact_slate_style() -> StyleBox:
	var box: StyleBox = TacticalUiTheme.make_panel_style(false)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


func _get_faction_color(faction: String) -> Color:
	match faction.to_lower():
		"player":
			return TacticalUiTheme.COLOR_PLAYER_BLUE
		"enemy":
			return TacticalUiTheme.COLOR_ENEMY_CRIMSON
		"ally":
			return TacticalUiTheme.COLOR_ALLY_GREEN
		_:
			return TacticalUiTheme.COLOR_ACCENT_GOLD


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


func _hide_level_up_banner() -> void:
	if _level_up_panel != null:
		_level_up_panel.visible = false


func _hide_reinforcements_banner() -> void:
	if _reinforcements_panel != null:
		_reinforcements_panel.visible = false


func _on_end_turn_pressed() -> void:
	end_turn_clicked.emit()


func _on_rollback_pressed() -> void:
	rollback_clicked.emit()


func _on_danger_zone_pressed() -> void:
	danger_zone_clicked.emit()


func _on_combat_log_pressed() -> void:
	toggle_combat_log()


func _on_pause_pressed() -> void:
	pause_clicked.emit()


func _on_restart_battle_pressed() -> void:
	restart_battle_clicked.emit()


func _on_return_to_title_pressed() -> void:
	return_to_title_clicked.emit()


func _on_minimap_toggle_pressed() -> void:
	_minimap_collapsed = not _minimap_collapsed
	if _minimap_frame != null:
		_minimap_frame.visible = not _minimap_collapsed
	if _minimap_toggle_btn != null:
		_minimap_toggle_btn.text = "+" if _minimap_collapsed else "–"
	_reset_minimap_panel_bounds()


func _on_minimap_tile_clicked(tile: Vector2i) -> void:
	minimap_tile_clicked.emit(tile)


class _MinimapCanvas extends Control:
	signal tile_clicked(tile: Vector2i)

	const COLOR_SLATE_MUTE: Color = Color("#141b26")
	const COLOR_PLAYER: Color = Color("#3b82f6")
	const COLOR_PLAYER_RIM: Color = Color("#e0f7ff")
	const COLOR_ALLY: Color = Color("#22c55e")
	const COLOR_ALLY_RIM: Color = Color("#dcfce7")
	const COLOR_ENEMY: Color = Color("#ef4444")
	const COLOR_ENEMY_RIM: Color = Color("#450a0a")
	const COLOR_NEUTRAL: Color = Color("#f5c542")
	const COLOR_NEUTRAL_RIM: Color = Color("#2b210b")
	const COLOR_CURSOR_GOLD: Color = Color("#ffd84d")
	const COLOR_CURSOR_SHADOW: Color = Color(0.04, 0.06, 0.10, 0.88)
	const COLOR_BOSS_GOLD: Color = Color("#ffd84d")
	const COLOR_BOSS_CRIMSON: Color = Color("#ff3b3b")
	const COLOR_SEIZE_GOLD: Color = Color("#ffd84d")
	const COLOR_SEIZE_DARK: Color = Color(0.18, 0.11, 0.02, 0.92)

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
					pixel = Color(0.02, 0.035, 0.07, 0.48)
				elif code == 2:
					# Unexplored: dark overlay hides terrain details completely
					pixel = Color(0.008, 0.012, 0.025, 0.86)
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
			draw_rect(canvas_rect, Color("#111722"), true)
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

		# Seize objective tile marker (bright gold diamond/frame)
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
			var rim_col: Color = COLOR_NEUTRAL_RIM
			match faction:
				"player":
					fill_col = COLOR_PLAYER
					rim_col = COLOR_PLAYER_RIM
				"ally":
					fill_col = COLOR_ALLY
					rim_col = COLOR_ALLY_RIM
				"enemy":
					fill_col = COLOR_ENEMY
					rim_col = COLOR_ENEMY_RIM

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
			draw_rect(shadow_rect, COLOR_CURSOR_SHADOW, false, 1.0)
			draw_rect(cursor_rect, COLOR_CURSOR_GOLD, false, 1.5)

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
			var hollow_rim: Color = Color(rim_col.r, rim_col.g, rim_col.b, 0.55)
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
		# Bright gold ring + crimson core star/cross so bosses read instantly.
		draw_arc(center, radius, 0.0, TAU, 16, COLOR_BOSS_CRIMSON, 2.4, true)
		draw_arc(center, radius, 0.0, TAU, 16, COLOR_BOSS_GOLD, 1.2, true)
		var star_r: float = maxf(2.5, radius * 0.9)
		for i: int in range(4):
			var angle: float = float(i) * PI * 0.25
			var dir: Vector2 = Vector2(cos(angle), sin(angle))
			draw_line(center - dir * star_r * 0.35, center + dir * star_r, COLOR_BOSS_GOLD, 1.3, true)

	func _draw_seize_marker(tile_pos: Vector2i, tile_w: float, tile_h: float) -> void:
		var tile_cx: float = (float(tile_pos.x) + 0.5) * tile_w
		var tile_cy: float = (float(tile_pos.y) + 0.5) * tile_h
		var frame_w: float = maxf(8.0, ceilf(tile_w) + 2.0)
		var frame_h: float = maxf(8.0, ceilf(tile_h) + 2.0)
		var bx: float = clampf(floorf(tile_cx - frame_w * 0.5), 0.0, maxf(0.0, size.x - frame_w))
		var by: float = clampf(floorf(tile_cy - frame_h * 0.5), 0.0, maxf(0.0, size.y - frame_h))
		var frame_rect: Rect2 = Rect2(bx, by, frame_w, frame_h)
		draw_rect(frame_rect, COLOR_SEIZE_DARK, true)
		draw_rect(frame_rect, COLOR_SEIZE_GOLD, false, 1.6)
		var diamond_r: float = maxf(4.0, minf(frame_w, frame_h) * 0.46)
		var diamond: PackedVector2Array = _diamond_points(Vector2(bx + frame_w * 0.5, by + frame_h * 0.5), diamond_r)
		diamond.append(diamond[0])
		draw_polyline(diamond, COLOR_SEIZE_GOLD, 1.7, true)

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
				return base.lerp(COLOR_SLATE_MUTE, 0.18)
