class_name CombatAnimationScreen
extends UiScreen
## Classic Fire Emblem-style side-view 2D Combat Animation Theatre modal.
## Strictly read-only observer of BattleState / UnitInstance / DataRegistry / BattleEvents.
## Never mutates simulation state.

const PANEL_WIDTH: float = 800.0
const PANEL_HEIGHT: float = 460.0
## Height of the invisible panel around the unit cards and the XP strip in the 3D duel, in a picture of 720.
const THEATRE_PANEL_HEIGHT: float = 730.0
const STAGE_WIDTH: float = 768.0
const STAGE_HEIGHT: float = 276.0
const SPRITE_SIZE: float = 184.0
const HORIZON_Y: float = 176.0
const GROUND_Y: float = 238.0
const LEFT_HOME_X: float = 212.0
const RIGHT_HOME_X: float = 556.0
const MELEE_ENGAGE_GAP: float = 104.0

const SKIP_CONFIRM_GRACE_MSEC: int = 240
const SKIP_CANCEL_GRACE_MSEC: int = 80
const BACKDROP_TEXTURE_DIR: String = "res://assets/backdrops/"
const VERSUS_LEFT_HOME: Vector2 = Vector2(24.0, 98.0)
const VERSUS_RIGHT_HOME: Vector2 = Vector2(468.0, 98.0)
const VERSUS_PLATE_SIZE: Vector2 = Vector2(276.0, 80.0)
const VERSUS_VS_HOME: Vector2 = Vector2(324.0, 108.0)
const VERSUS_INTRO_SLIDE_SEC: float = 0.22
const VERSUS_INTRO_HOLD_SEC: float = 0.08
const OUTRO_BEAT_SEC: float = 0.30
const OUTRO_HOLD_SEC: float = 0.16
const RIG_ORIGIN_OFFSET: Vector2 = Vector2(-120.0, -238.0)

const COLOR_HP_EMERALD: Color = Color("#22c55e")
const COLOR_HP_AMBER: Color = Color("#f59e0b")
const COLOR_HP_CRIMSON: Color = Color("#ef4444")
const COLOR_XP_GOLD: Color = Color("#eab308")
const COLOR_XP_BRIGHT: Color = Color("#fde047")
const COLOR_SKILL_GOLD: Color = Color("#fde047")
const COLOR_SKILL_CYAN: Color = Color("#38bdf8")
const COLOR_TERRAIN_EMBER: Color = Color("#fb923c")
const COLOR_POPUP_DAMAGE: Color = Color("#ffede8")
const COLOR_POPUP_CRIT: Color = Color("#fde047")
const COLOR_POPUP_MISS: Color = Color("#cbd5e1")
const COLOR_POPUP_HEAL: Color = Color("#4ade80")
const COLOR_POPUP_WARN: Color = Color("#fbbf24")

const FALLBACK_MONOGRAM_SIZE: int = 128

const GLYPHS_5X7: Dictionary = {
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
	"C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
	"D": ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
	"G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
	"H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
	"I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
	"J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
	"K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
	"N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
	"V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
	"W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
	"X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
	"Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
	"?": ["01110", "10001", "00010", "00100", "00100", "00000", "00100"],
}

static var _sprite_cache: Dictionary = {}
static var _backdrop_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}

var _ui_built: bool = false
var _skip_requested: bool = false
var _speed_scale: float = 1.0
var _sequence_start_msec: int = 0
var _idle_time: float = 0.0
var _is_playing: bool = false
var _backdrop_key: String = ""
var _last_dodge_ghost_bucket: int = -1
var _dodge_afterimages: Array[Dictionary] = []
var _panel_punch_time: float = 0.0
var _panel_punch_duration: float = 0.0
var _panel_punch_strength: float = 0.0

# Active duel participants (strictly read-only references / cached display values)
var _left_unit_id: String = ""
var _right_unit_id: String = ""
var _left_max_hp: int = 1
var _right_max_hp: int = 1
var _left_hp_display: float = 1.0
var _right_hp_display: float = 1.0
var _left_alive_visual: bool = true
var _right_alive_visual: bool = true
var _left_busy: bool = false
var _right_busy: bool = false
var _left_base_offset: Vector2 = Vector2.ZERO
var _right_base_offset: Vector2 = Vector2.ZERO
var _left_using_real_sprite: bool = false
var _right_using_real_sprite: bool = false
var _combat_distance: int = 1
var _last_striker_is_left: bool = true
var _pending_opening_skills: Dictionary = {}
var _left_faction: String = "player"
var _right_faction: String = "enemy"
var _left_is_player_side: bool = true
var _left_display_name: String = "Fighter"
var _right_display_name: String = "Fighter"
var _left_weapon_display: String = "Unarmed"
var _right_weapon_display: String = "Unarmed"

# Stage shake state
var _shake_time_remaining: float = 0.0
var _shake_duration: float = 0.0
var _shake_intensity: float = 0.0
var _shake_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Root & frame controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _left_terrain_pill: Label = null
var _header_title_label: Label = null
var _right_terrain_pill: Label = null

# Full-screen cinematic backdrop (optional painterly map art)
var _cinematic_backdrop: _CinematicBackdrop = null

# 3D duel (src/ui/duel). While _theatre_on, the 2D stage is hidden and only its banners and cards remain.
var _theatre: DuelTheatre = null
var _theatre_on: bool = false
var _center: CenterContainer = null
var _header_row: HBoxContainer = null
var _stage_frame: PanelContainer = null
var _hp_slide: Tween = null

# Arena stage controls
var _stage_clip: Control = null
var _stage_root: Control = null
var _stage_backdrop_tex: TextureRect = null
var _arena_backdrop: _ArenaBackdrop = null
var _left_fighter_pivot: Control = null
var _right_fighter_pivot: Control = null
var _left_sprite: TextureRect = null
var _right_sprite: TextureRect = null
var _left_rig: CombatantRig = null
var _right_rig: CombatantRig = null
var _vfx_layer: _StageVfxLayer = null
var _stage_vignette: _StageVignette = null
var _popup_layer: Control = null
var _crit_banner: PanelContainer = null
var _crit_banner_label: Label = null
var _skill_banner: PanelContainer = null
var _skill_banner_label: Label = null
var _terrain_banner: PanelContainer = null
var _terrain_banner_label: Label = null

# Versus intro overlay
var _versus_layer: Control = null
var _versus_band: ColorRect = null
var _versus_left_panel: PanelContainer = null
var _versus_left_style: StyleBoxFlat = null
var _versus_left_name_label: Label = null
var _versus_left_weapon_label: Label = null
var _versus_right_panel: PanelContainer = null
var _versus_right_style: StyleBoxFlat = null
var _versus_right_name_label: Label = null
var _versus_right_weapon_label: Label = null
var _versus_vs_label: Label = null

# Finishing beat / outro overlay
var _outro_layer: Control = null
var _outro_dim: ColorRect = null
var _outro_label: Label = null

# Bottom Duel HUD controls (Left)
var _left_card: PanelContainer = null
var _left_faction_bar: ColorRect = null
var _left_portrait_medallion: PanelContainer = null
var _left_portrait_texture: TextureRect = null
var _left_portrait_fallback: Label = null
var _left_portrait_style: StyleBoxFlat = null
var _left_class_swatch: ColorRect = null
var _left_name_label: Label = null
var _left_class_label: Label = null
var _left_weapon_icon: TextureRect = null
var _left_weapon_label: Label = null
var _left_badge_label: Label = null
var _left_hp_bar: ProgressBar = null
var _left_hp_fill: StyleBoxFlat = null
var _left_hp_value_label: Label = null
var _left_stats_label: Label = null

# Bottom Duel HUD controls (Right)
var _right_card: PanelContainer = null
var _right_faction_bar: ColorRect = null
var _right_portrait_medallion: PanelContainer = null
var _right_portrait_texture: TextureRect = null
var _right_portrait_fallback: Label = null
var _right_portrait_style: StyleBoxFlat = null
var _right_class_swatch: ColorRect = null
var _right_name_label: Label = null
var _right_class_label: Label = null
var _right_weapon_icon: TextureRect = null
var _right_weapon_label: Label = null
var _right_badge_label: Label = null
var _right_hp_bar: ProgressBar = null
var _right_hp_fill: StyleBoxFlat = null
var _right_hp_value_label: Label = null
var _right_stats_label: Label = null

# Post-duel XP & Level-Up strip
var _xp_panel: PanelContainer = null
var _xp_header_label: Label = null
var _xp_bar: ProgressBar = null
var _xp_value_label: Label = null
var _level_up_row: VBoxContainer = null
var _level_up_badge_label: Label = null
var _level_up_chips_flow: HFlowContainer = null

# Footer hint
var _footer_hint_label: Label = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true
	_shake_rng.randomize()


func _ready() -> void:
	_ensure_ui_built()


func _process(delta: float) -> void:
	if not _ui_built or not visible:
		return

	_idle_time += delta
	if _theatre_on:
		_center.position.y = size.y - 12.0 - _panel.position.y - _panel.size.y
		return

	_update_dodge_afterimages(delta)

	# Pivots stay grounded: rigs handle chest/shoulder breathing internally (no whole-body hopping).
	if _left_fighter_pivot != null:
		_left_fighter_pivot.position = Vector2(
			LEFT_HOME_X + _left_base_offset.x,
			GROUND_Y + _left_base_offset.y
		)
		_left_fighter_pivot.scale = Vector2.ONE
	if _right_fighter_pivot != null:
		_right_fighter_pivot.position = Vector2(
			RIGHT_HOME_X + _right_base_offset.x,
			GROUND_Y + _right_base_offset.y
		)
		_right_fighter_pivot.scale = Vector2.ONE

	# Keep backdrop shadows & animated ember/water ambiance synced
	if _arena_backdrop != null:
		var left_x: float = LEFT_HOME_X + _left_base_offset.x
		var right_x: float = RIGHT_HOME_X + _right_base_offset.x
		_arena_backdrop.step_ambient(
			delta,
			left_x,
			right_x,
			0.0,
			0.0,
			_left_alive_visual,
			_right_alive_visual
		)

	# Full-screen cinematic backdrop parallax drift
	if _cinematic_backdrop != null and _cinematic_backdrop.visible:
		_cinematic_backdrop.step(delta)

	# Stage backdrop texture subtle drift
	if _stage_backdrop_tex != null and _stage_backdrop_tex.visible:
		_stage_backdrop_tex.pivot_offset = Vector2(STAGE_WIDTH * 0.5, STAGE_HEIGHT * 0.5)
		var stage_zoom: float = 1.07 + 0.018 * sin(_idle_time * 0.42)
		_stage_backdrop_tex.scale = Vector2(stage_zoom, stage_zoom)
		_stage_backdrop_tex.position = Vector2(
			sin(_idle_time * 0.30) * 5.0,
			cos(_idle_time * 0.24) * 3.0
		)

	# Panel camera zoom punch (crit / big impacts)
	_update_panel_punch(delta)

	# Stage screen shake
	if _stage_root != null:
		if _shake_time_remaining > 0.0:
			_shake_time_remaining = maxf(0.0, _shake_time_remaining - delta)
			var ratio: float = _shake_time_remaining / maxf(0.001, _shake_duration)
			var mag: float = _shake_intensity * ratio
			_stage_root.position = Vector2(
				_shake_rng.randf_range(-mag, mag),
				_shake_rng.randf_range(-mag * 0.72, mag * 0.72)
			)
		elif _stage_root.position != Vector2.ZERO:
			_stage_root.position = Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		var elapsed_msec: int = Time.get_ticks_msec() - _sequence_start_msec
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			if elapsed_msec >= SKIP_CANCEL_GRACE_MSEC or not _is_playing:
				request_skip()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and _panel != null:
			var panel_rect: Rect2 = _panel.get_global_rect()
			if _theatre_on or not panel_rect.has_point(mb.global_position):
				accept_event()
				if elapsed_msec >= SKIP_CANCEL_GRACE_MSEC or not _is_playing:
					request_skip()


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_ensure_ui_built()
	_footer_hint_label.text = "%s: Skip Animation" % config.format_action_hint("cancel", active_device)


func handle_semantic_action(action: String) -> bool:
	var elapsed_msec: int = Time.get_ticks_msec() - _sequence_start_msec
	if action == "cancel":
		if elapsed_msec >= SKIP_CANCEL_GRACE_MSEC or not _is_playing:
			request_skip()
		return true
	if action == "confirm":
		if elapsed_msec >= SKIP_CONFIRM_GRACE_MSEC:
			request_skip()
		return true
	return false


func request_skip() -> void:
	_skip_requested = true
	if _theatre != null:
		_theatre.skip()


func was_skipped() -> bool:
	return _skip_requested


func _reset_combat_state() -> void:
	_ensure_ui_built()
	_skip_requested = false
	_is_playing = false
	_shake_time_remaining = 0.0
	_shake_duration = 0.0
	_shake_intensity = 0.0
	_panel_punch_time = 0.0
	_panel_punch_duration = 0.0
	_panel_punch_strength = 0.0
	_last_dodge_ghost_bucket = -1
	_clear_dodge_afterimages()
	_left_busy = false
	_right_busy = false
	_left_base_offset = Vector2.ZERO
	_right_base_offset = Vector2.ZERO
	_pending_opening_skills.clear()
	_hide_all_banners()
	_hide_versus_overlay()
	_hide_outro_overlay()
	_clear_popups()
	if _xp_panel != null:
		_xp_panel.visible = false
	if _level_up_row != null:
		_level_up_row.visible = false
	if _vfx_layer != null:
		_vfx_layer.clear_vfx()
	if _panel != null:
		_panel.scale = Vector2.ONE
		_panel.modulate = Color.WHITE
		_panel.pivot_offset = _panel.size * 0.5
	if _stage_root != null:
		_stage_root.position = Vector2.ZERO
	if _cinematic_backdrop != null:
		_cinematic_backdrop.reset_time()
	_reset_fighter_poses()


func play_combat_sequence(
	events: Array[Dictionary],
	state: BattleState,
	sfx: SfxBank = null,
	speed_scale: float = 1.0
) -> void:
	if not is_inside_tree() or events.is_empty() or state == null:
		return

	_ensure_ui_built()
	_reset_combat_state()
	_speed_scale = clampf(speed_scale, 0.25, 4.0)
	_sequence_start_msec = Time.get_ticks_msec()
	_is_playing = true

	var setup_ok: bool = _prepare_duel_stage(events, state)
	if not setup_ok:
		_is_playing = false
		return
	_theatre.play_sound = func(names: Array) -> void:
		var ids: Array[String] = []
		ids.assign(names)
		_play_sfx_fallback(sfx, ids, 0.04)

	# Subtle theatre entrance
	if not _skip_requested and _panel != null and not _theatre_on:
		_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		await _animate_duration(0.16, func(t: float) -> void:
			if is_instance_valid(_panel):
				_panel.modulate = Color(1.0, 1.0, 1.0, _ease_out_cubic(t))
		)
	if is_instance_valid(_panel):
		_panel.modulate = Color.WHITE

	await _wait_seconds(0.0 if _theatre_on else 0.10)

	# Opening VS nameplate / weapon intro (scaled by speed_scale, instantly skipped)
	await _play_versus_intro(state)

	# Collect post-duel player progression events to animate cleanly in the inline XP strip
	var xp_events: Array[Dictionary] = []
	var level_up_events: Array[Dictionary] = []

	for ev: Dictionary in events:
		if not is_inside_tree():
			_is_playing = false
			return

		var ev_type: String = String(ev.get("type", ""))
		match ev_type:
			"combat_strike":
				await _play_combat_strike(ev, state, sfx)
			"skill_triggered":
				await _play_skill_triggered(ev, state, sfx)
			"terrain_changed":
				await _play_terrain_changed(ev, state, sfx)
			"weapon_broken":
				await _play_weapon_broken(ev, state, sfx)
			"unit_defeated":
				await _play_unit_defeated(ev, state, sfx)
			"job_xp_gained":
				if bool(ev.get("newly_mastered", false)):
					await _play_class_mastered(ev, state, sfx)
			"xp_gained":
				xp_events.append(ev)
			"unit_leveled_up":
				level_up_events.append(ev)
			_:
				pass

	# Play inline post-duel XP & Level-Up strip for player unit(s)
	var played_xp_strip: bool = await _play_post_duel_progression(xp_events, level_up_events, state, sfx)

	if not played_xp_strip:
		await _wait_seconds(0.24)

	# Finishing beat (who fell, winner pose) before returning
	await _play_finishing_beat(events, state, sfx)
	if _theatre_on:
		await _theatre.outro(_panel)

	_is_playing = false


# ---------------------------------------------------------------------------
# Cinematic Backdrop, Versus Intro & Finishing Beat
# ---------------------------------------------------------------------------

static func _resolve_map_backdrop_id(state: BattleState) -> String:
	if state == null:
		return ""
	var map_id: String = state.map_id
	if map_id == "" and state.grid != null:
		map_id = state.grid.map_id
	var reg: DataRegistry = state.registry
	if reg != null and map_id != "":
		var mdef: MapDef = reg.get_map_def(map_id)
		if mdef != null:
			var bid: String = ""
			for prop: Dictionary in mdef.get_property_list():
				if String(prop.get("name", "")) == "backdrop_id":
					bid = String(mdef.get("backdrop_id"))
					break
			if bid != "":
				return bid
	return map_id


static func _load_backdrop_texture(backdrop_key: String) -> Texture2D:
	var key: String = backdrop_key.strip_edges()
	if key.begins_with("backdrop_"):
		key = key.substr(9)
	if key == "":
		return null
	var path: String = "%sbackdrop_%s.png" % [BACKDROP_TEXTURE_DIR, key]
	if _backdrop_cache.has(path):
		var cached: Variant = _backdrop_cache[path]
		if cached is Texture2D:
			return cached as Texture2D
		return null
	var tex: Texture2D = TacticalUiTheme.load_ui_texture(path)
	if tex != null:
		_backdrop_cache[path] = tex
	return tex


static func _resolve_weapon_display_name(weapon_id: String, registry: DataRegistry) -> String:
	if weapon_id == "":
		return "Unarmed"
	if registry != null:
		var wdef: ItemDef = registry.get_item_def(weapon_id)
		if wdef != null and wdef.name != "":
			return wdef.name
	return weapon_id.replace("_", " ").capitalize()


func _configure_cinematic_backdrop(state: BattleState) -> void:
	_backdrop_key = _resolve_map_backdrop_id(state)
	var tex: Texture2D = _load_backdrop_texture(_backdrop_key)
	if _cinematic_backdrop != null:
		_cinematic_backdrop.set_backdrop_texture(tex)
		_cinematic_backdrop.visible = tex != null
	if _stage_backdrop_tex != null:
		_stage_backdrop_tex.texture = tex
		_stage_backdrop_tex.visible = tex != null
		_stage_backdrop_tex.pivot_offset = Vector2(STAGE_WIDTH * 0.5, STAGE_HEIGHT * 0.5)
		_stage_backdrop_tex.scale = Vector2(1.07, 1.07)
		_stage_backdrop_tex.position = Vector2.ZERO
	if _arena_backdrop != null:
		_arena_backdrop.modulate = Color(1.0, 1.0, 1.0, 0.46) if tex != null else Color.WHITE
	if _stage_vignette != null:
		_stage_vignette.visible = tex != null
	if _scrim != null:
		_scrim.color = Color(0.02, 0.03, 0.06, 0.72)


func _set_rig_state(rig: CombatantRig, state: String, duration: float = 0.3, opts: Dictionary = {}) -> void:
	if rig == null:
		return
	rig.set_state(state, duration / maxf(0.25, _speed_scale), opts)


func _reset_fighter_poses() -> void:
	_clear_dodge_afterimages()
	_left_base_offset = Vector2.ZERO
	_right_base_offset = Vector2.ZERO
	if _left_fighter_pivot != null:
		_left_fighter_pivot.position = Vector2(LEFT_HOME_X, GROUND_Y)
		_left_fighter_pivot.scale = Vector2.ONE
		_left_fighter_pivot.rotation = 0.0
		_left_fighter_pivot.visible = true
		_left_fighter_pivot.modulate = Color.WHITE
	if _right_fighter_pivot != null:
		_right_fighter_pivot.position = Vector2(RIGHT_HOME_X, GROUND_Y)
		_right_fighter_pivot.scale = Vector2.ONE
		_right_fighter_pivot.rotation = 0.0
		_right_fighter_pivot.visible = true
		_right_fighter_pivot.modulate = Color.WHITE
	_reset_combatant_visuals()
	if _left_rig != null:
		_left_rig.visible = true
		_left_rig.set_facing(true)
		_left_rig.reset_pose()
	if _right_rig != null:
		_right_rig.visible = true
		_right_rig.set_facing(false)
		_right_rig.reset_pose()


func _reset_combatant_visuals() -> void:
	if _left_sprite != null:
		_left_sprite.rotation = 0.0
		_left_sprite.modulate = Color.WHITE
	if _right_sprite != null:
		_right_sprite.rotation = 0.0
		_right_sprite.modulate = Color.WHITE
	if _left_rig != null:
		_left_rig.clear_visual_tint()
		_left_rig.modulate = Color.WHITE
	if _right_rig != null:
		_right_rig.clear_visual_tint()
		_right_rig.modulate = Color.WHITE


func _clear_dodge_afterimages() -> void:
	for entry: Dictionary in _dodge_afterimages:
		var ghost: CombatantRig = entry.get("rig", null) as CombatantRig
		if ghost != null and is_instance_valid(ghost):
			ghost.visible = false
			var parent: Node = ghost.get_parent()
			if parent != null:
				parent.remove_child(ghost)
			ghost.queue_free()
	_dodge_afterimages.clear()


func _update_dodge_afterimages(delta: float) -> void:
	if _dodge_afterimages.is_empty():
		return
	var write_idx: int = 0
	for i: int in range(_dodge_afterimages.size()):
		var entry: Dictionary = _dodge_afterimages[i]
		var ghost: CombatantRig = entry.get("rig", null) as CombatantRig
		if ghost == null or not is_instance_valid(ghost):
			continue
		var life: float = float(entry.get("life", 0.0)) - delta
		if life > 0.0 and not _skip_requested:
			entry["life"] = life
			var max_life: float = maxf(0.001, float(entry.get("max_life", 0.001)))
			var ratio: float = clampf(life / max_life, 0.0, 1.0)
			var tint: Color = entry.get("tint", Color(0.72, 0.90, 1.0, 0.55)) as Color
			ghost.modulate = Color(tint.r, tint.g, tint.b, tint.a * ratio)
			_dodge_afterimages[write_idx] = entry
			write_idx += 1
		else:
			ghost.visible = false
			var parent: Node = ghost.get_parent()
			if parent != null:
				parent.remove_child(ghost)
			ghost.queue_free()
	_dodge_afterimages.resize(write_idx)


func _rig_for_side(is_left: bool) -> CombatantRig:
	return _left_rig if is_left else _right_rig


func _pivot_for_side(is_left: bool) -> Control:
	return _left_fighter_pivot if is_left else _right_fighter_pivot


func _rig_point_to_stage(is_left: bool, local_point: Vector2) -> Vector2:
	var rig: CombatantRig = _rig_for_side(is_left)
	var pivot: Control = _pivot_for_side(is_left)
	if rig == null or pivot == null:
		return Vector2.ZERO
	return pivot.position + rig.transform_rig_point_to_stage(local_point, Vector2.ZERO)


func _rig_equipped_weapon_category(unit: UnitInstance, registry: DataRegistry) -> String:
	if unit == null or registry == null:
		return ""
	var eq: ItemInstance = unit.get_equipped_weapon()
	if eq == null:
		return ""
	var wdef: ItemDef = registry.get_item_def(eq.item_id)
	return wdef.weapon_category if wdef != null else ""


static func _infer_weapon_category(weapon_id: String, weapon_def: ItemDef) -> String:
	if weapon_def != null and weapon_def.weapon_category != "":
		return weapon_def.weapon_category.to_lower()
	if weapon_id == "":
		return "claw"
	var lower: String = weapon_id.to_lower()
	if lower.contains("bow") or lower.contains("arrow"):
		return "bow"
	if lower.contains("tome") or lower.contains("fire") or lower.contains("dark") or lower.contains("flux") or lower.contains("staff") or lower.contains("magic"):
		return "tome"
	if lower.contains("axe") or lower.contains("hammer") or lower.contains("maul"):
		return "axe"
	if lower.contains("lance") or lower.contains("spear") or lower.contains("javelin") or lower.contains("pike"):
		return "lance"
	if lower.contains("sword") or lower.contains("blade") or lower.contains("saber") or lower.contains("katana"):
		return "sword"
	if lower.contains("claw") or lower.contains("fang"):
		return "claw"
	return "sword"


static func _resolve_attack_style(weapon_id: String, weapon_def: ItemDef, is_magical: bool, is_ranged: bool) -> String:
	if is_magical:
		return "cast"
	var category: String = _infer_weapon_category(weapon_id, weapon_def)
	match category:
		"axe":
			return "heavy"
		"lance", "spear":
			return "thrust"
		"bow":
			return "bow_release"
		"tome", "staff":
			return "cast"
		"claw":
			return "claw"
		"sword":
			return "slash"
		_:
			return "bow_release" if is_ranged else "slash"


func _ground_contact_position(target_is_left: bool, attack_dir_sign: float) -> Vector2:
	var home_x: float = LEFT_HOME_X if target_is_left else RIGHT_HOME_X
	return Vector2(home_x - attack_dir_sign * 26.0, GROUND_Y - 6.0)


func _trail_color_for_style(attack_style: String) -> Color:
	match attack_style:
		"heavy":
			return Color("#ffd28a")
		"thrust":
			return Color("#dbeafe")
		"cast":
			return Color("#c4b5fd")
		"claw":
			return Color("#fde68a")
		"bow_release":
			return Color("#fff1c2")
		_:
			return Color("#e0f2fe")


func _rig_trail_stage_points(is_left: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var rig: CombatantRig = _rig_for_side(is_left)
	var pivot: Control = _pivot_for_side(is_left)
	if rig == null or pivot == null:
		return out
	var snap: Dictionary = rig.get_pose_snapshot()
	var raw: Variant = snap.get("weapon_trail_points", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Vector2:
				var local_pt: Vector2 = item as Vector2
				out.append(pivot.position + rig.transform_rig_point_to_stage(local_pt, Vector2.ZERO))
	return out


func _trigger_panel_punch(strength: float, duration: float) -> void:
	if _panel == null or _skip_requested:
		return
	_panel_punch_strength = maxf(_panel_punch_strength, strength)
	_panel_punch_duration = maxf(0.05, duration / maxf(0.25, _speed_scale))
	_panel_punch_time = _panel_punch_duration
	_panel.pivot_offset = _panel.size * 0.5


func _update_panel_punch(delta: float) -> void:
	if _panel == null:
		return
	if _panel_punch_time > 0.0 and not _skip_requested:
		_panel_punch_time = maxf(0.0, _panel_punch_time - delta)
		var ratio: float = _panel_punch_time / maxf(0.001, _panel_punch_duration)
		var smooth: float = ratio * ratio * (3.0 - 2.0 * ratio)
		_panel.pivot_offset = _panel.size * 0.5
		_panel.scale = Vector2.ONE * (1.0 + _panel_punch_strength * smooth)
		if _panel_punch_time <= 0.0:
			_panel_punch_strength = 0.0
			_panel.scale = Vector2.ONE
	elif _panel_punch_time > 0.0 and _skip_requested:
		_panel_punch_time = 0.0
		_panel_punch_strength = 0.0
		_panel.scale = Vector2.ONE


func _spawn_rig_dodge_afterimage(rig: CombatantRig, target_is_left: bool, dodge_offset: Vector2) -> void:
	if rig == null or _stage_root == null:
		return
	var ghost: CombatantRig = CombatantRig.new()
	ghost.name = "DodgeAfterimage"
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.copy_appearance_from(rig)
	ghost.set_process(false)
	var tint: Color = Color(0.72, 0.90, 1.0, 0.55)
	ghost.modulate = tint
	var home_x: float = LEFT_HOME_X if target_is_left else RIGHT_HOME_X
	var pivot_pos: Vector2 = Vector2(home_x + dodge_offset.x, GROUND_Y + dodge_offset.y)
	ghost.position = pivot_pos + RIG_ORIGIN_OFFSET
	_stage_root.add_child(ghost)
	if _left_fighter_pivot != null and _left_fighter_pivot.get_parent() == _stage_root:
		var insert_idx: int = _left_fighter_pivot.get_index()
		if insert_idx >= 0 and insert_idx < _stage_root.get_child_count():
			_stage_root.move_child(ghost, insert_idx)
	var ghost_life: float = maxf(0.08, 0.26 / maxf(0.5, _speed_scale))
	_dodge_afterimages.append({
		"rig": ghost,
		"life": ghost_life,
		"max_life": ghost_life,
		"tint": tint,
	})


func _spawn_dodge_afterimage(target_is_left: bool, dodge_offset: Vector2) -> void:
	var rig: CombatantRig = _rig_for_side(target_is_left)
	if rig != null and rig.visible and _stage_root != null:
		_spawn_rig_dodge_afterimage(rig, target_is_left, dodge_offset)
		return
	# Safe fallback for legacy sprite-only setups.
	if _vfx_layer == null:
		return
	var sprite: TextureRect = _left_sprite if target_is_left else _right_sprite
	if sprite == null or sprite.texture == null:
		return
	var home_x: float = LEFT_HOME_X if target_is_left else RIGHT_HOME_X
	var pivot_pos: Vector2 = Vector2(home_x + dodge_offset.x, GROUND_Y + dodge_offset.y)
	var ghost_life: float = maxf(0.08, 0.26 / maxf(0.5, _speed_scale))
	_vfx_layer.spawn_afterimage(
		sprite.texture,
		pivot_pos,
		sprite.flip_h,
		Color(0.72, 0.90, 1.0, 0.55),
		ghost_life
	)


func _play_versus_intro(_state: BattleState) -> void:
	if _skip_requested:
		_hide_versus_overlay()
		return
	if _theatre_on:
		await _theatre.intro()
		return
	_populate_versus_overlay()
	if _versus_layer == null or _versus_left_panel == null or _versus_right_panel == null:
		return
	_versus_layer.visible = true
	_versus_layer.modulate = Color.WHITE
	var slide_dist: float = VERSUS_PLATE_SIZE.x + 40.0
	_versus_left_panel.position = VERSUS_LEFT_HOME + Vector2(-slide_dist, 0.0)
	_versus_right_panel.position = VERSUS_RIGHT_HOME + Vector2(slide_dist, 0.0)
	if _versus_vs_label != null:
		_versus_vs_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_versus_vs_label.scale = Vector2(0.55, 0.55)
	await _animate_duration(VERSUS_INTRO_SLIDE_SEC, func(t: float) -> void:
		var k: float = _ease_out_cubic(t)
		if _versus_left_panel != null:
			_versus_left_panel.position = VERSUS_LEFT_HOME + Vector2(-slide_dist * (1.0 - k), 0.0)
		if _versus_right_panel != null:
			_versus_right_panel.position = VERSUS_RIGHT_HOME + Vector2(slide_dist * (1.0 - k), 0.0)
		if _versus_vs_label != null:
			var vs_k: float = clampf((t - 0.30) / 0.70, 0.0, 1.0)
			var vs_e: float = _ease_out_cubic(vs_k)
			_versus_vs_label.modulate = Color(1.0, 1.0, 1.0, vs_e)
			_versus_vs_label.scale = Vector2.ONE * (0.55 + 0.45 * vs_e)
	)
	if _skip_requested:
		_hide_versus_overlay()
		return
	await _wait_seconds(VERSUS_INTRO_HOLD_SEC)
	_hide_versus_overlay()


func _hide_versus_overlay() -> void:
	if _versus_layer != null:
		_versus_layer.visible = false
	if _versus_left_panel != null:
		_versus_left_panel.position = VERSUS_LEFT_HOME
	if _versus_right_panel != null:
		_versus_right_panel.position = VERSUS_RIGHT_HOME
	if _versus_vs_label != null:
		_versus_vs_label.modulate = Color.WHITE
		_versus_vs_label.scale = Vector2.ONE


func _play_finishing_beat(events: Array[Dictionary], _state: BattleState, sfx: SfxBank) -> void:
	if _skip_requested:
		_hide_outro_overlay()
		return
	if _outro_layer == null or _outro_label == null:
		return

	var left_dead: bool = not _left_alive_visual
	var right_dead: bool = not _right_alive_visual
	if not left_dead and not right_dead:
		for ev: Dictionary in events:
			if String(ev.get("type", "")) == "unit_defeated":
				var uid: String = String(ev.get("unit_id", ""))
				if uid == _left_unit_id and uid != "":
					left_dead = true
				elif uid == _right_unit_id and uid != "":
					right_dead = true
	if not left_dead and not right_dead:
		_hide_outro_overlay()
		return

	var victory: bool = false
	var winner_is_left: bool = true
	if left_dead and not right_dead:
		winner_is_left = false
		victory = not (_left_faction == "player" or _left_faction == "ally")
	elif right_dead and not left_dead:
		winner_is_left = true
		victory = not (_right_faction == "player" or _right_faction == "ally")
	else:
		winner_is_left = _left_is_player_side
		victory = false

	var loser_faction: String = _right_faction if winner_is_left else _left_faction
	var loser_name: String = _right_display_name if winner_is_left else _left_display_name

	# VICTORY and DEFEAT are reserved for the battle result; this is only one unit falling.
	var is_friendly_loss: bool = loser_faction == "player" or loser_faction == "ally"
	_outro_label.text = ("%s has fallen" if is_friendly_loss else "%s defeated") % loser_name
	_outro_label.add_theme_color_override("font_color", COLOR_XP_BRIGHT if victory else COLOR_HP_CRIMSON)
	_outro_layer.visible = true
	_outro_layer.modulate = Color.WHITE
	_outro_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_outro_label.scale = Vector2(0.78, 0.78)

	if victory:
		_play_sfx_fallback(sfx, ["victory_stinger", "level_up"], 0.03)
	else:
		_play_sfx_fallback(sfx, ["defeat_stinger", "miss"], 0.03)
	if _theatre_on:
		_outro_label.modulate = Color.WHITE
		_outro_label.scale = Vector2.ONE
		if not victory:
			# Crimson text drowns in a bright landscape.
			_outro_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.58))
		await _theatre.finish(not winner_is_left)
		return
	_vfx_layer.trigger_screen_flash(
		Color(1.0, 0.90, 0.42, 0.34) if victory else Color(0.82, 0.12, 0.12, 0.34),
		0.26,
		1.15
	)
	_trigger_stage_shake(7.0 if victory else 4.0, 0.20)
	if victory:
		_trigger_panel_punch(0.020, 0.22)

	# Winner plays a heroic victory pose; defeated combatant stays collapsed in KO pose.
	var winner_rig: CombatantRig = _rig_for_side(winner_is_left)
	var loser_rig: CombatantRig = _rig_for_side(not winner_is_left)
	if winner_rig != null:
		_set_rig_state(winner_rig, "victory", maxf(OUTRO_BEAT_SEC, 0.34), {})
		winner_rig.trigger_flash(0.16, Color(1.0, 0.88, 0.5) if victory else Color(0.72, 0.76, 0.95))
	if loser_rig != null and loser_rig.get_state() != "ko":
		_set_rig_state(loser_rig, "ko", 0.5, {"phase": 1.0})

	await _animate_duration(OUTRO_BEAT_SEC, func(t: float) -> void:
		var k: float = _ease_out_cubic(minf(1.0, t * 2.0))
		if _outro_label != null:
			_outro_label.modulate = Color(1.0, 1.0, 1.0, k)
			_outro_label.scale = Vector2.ONE * (0.78 + 0.22 * k)
	)
	if _skip_requested:
		_hide_outro_overlay()
		_reset_fighter_poses()
		return
	await _wait_seconds(OUTRO_HOLD_SEC)
	if _skip_requested:
		_hide_outro_overlay()
		_reset_fighter_poses()


func _hide_outro_overlay() -> void:
	if _outro_layer != null:
		_outro_layer.visible = false
	if _outro_label != null:
		_outro_label.modulate = Color.WHITE
		_outro_label.scale = Vector2.ONE


func _populate_versus_overlay() -> void:
	if _versus_layer == null:
		return
	if _versus_left_name_label != null:
		_versus_left_name_label.text = _left_display_name
	if _versus_right_name_label != null:
		_versus_right_name_label.text = _right_display_name
	if _versus_left_weapon_label != null:
		_versus_left_weapon_label.text = _left_weapon_display
	if _versus_right_weapon_label != null:
		_versus_right_weapon_label.text = _right_weapon_display
	_style_versus_plate(_versus_left_style, _left_faction)
	_style_versus_plate(_versus_right_style, _right_faction)


func _style_versus_plate(style: StyleBoxFlat, faction: String) -> void:
	if style == null:
		return
	var accent: Color = _get_faction_accent_color(faction)
	style.border_color = accent.lerp(TacticalUiTheme.COLOR_ACCENT_GOLD, 0.45)
	style.bg_color = Color(accent.r * 0.16 + 0.03, accent.g * 0.16 + 0.04, accent.b * 0.16 + 0.06, 0.94)


# ---------------------------------------------------------------------------
# Duel Setup & Read-Only State Inspection
# ---------------------------------------------------------------------------

func _prepare_duel_stage(events: Array[Dictionary], state: BattleState) -> bool:
	_ensure_ui_built()
	var combat_start: Dictionary = {}
	var first_strike: Dictionary = {}
	for ev: Dictionary in events:
		var ev_type: String = String(ev.get("type", ""))
		if ev_type == "combat_started" and combat_start.is_empty():
			combat_start = ev
		elif ev_type == "combat_strike" and first_strike.is_empty():
			first_strike = ev

	var init_atk_id: String = String(combat_start.get("attacker_id", first_strike.get("attacker_id", "")))
	var init_def_id: String = String(combat_start.get("defender_id", first_strike.get("defender_id", "")))
	if init_atk_id == "" or init_def_id == "":
		return false

	var init_atk: UnitInstance = state.get_unit(init_atk_id)
	var init_def: UnitInstance = state.get_unit(init_def_id)
	if init_atk == null or init_def == null:
		return false

	_combat_distance = maxi(1, int(combat_start.get("distance", TacticalGrid.manhattan(init_atk.pos, init_def.pos))))

	# Classic Fire Emblem side convention:
	# Player / Ally ALWAYS on the left when facing Enemy; otherwise Attacker left, Defender right.
	var atk_is_player_side: bool = (init_atk.faction == "player" or init_atk.faction == "ally")
	var def_is_player_side: bool = (init_def.faction == "player" or init_def.faction == "ally")
	var atk_on_left: bool = true
	if not atk_is_player_side and def_is_player_side:
		atk_on_left = false

	var left_unit: UnitInstance = init_atk if atk_on_left else init_def
	var right_unit: UnitInstance = init_def if atk_on_left else init_atk
	_left_unit_id = left_unit.unit_id
	_right_unit_id = right_unit.unit_id
	_last_striker_is_left = atk_on_left
	_left_faction = left_unit.faction
	_right_faction = right_unit.faction
	_left_is_player_side = atk_is_player_side if atk_on_left else def_is_player_side
	_left_display_name = left_unit.display_name if left_unit.display_name != "" else left_unit.unit_id
	_right_display_name = right_unit.display_name if right_unit.display_name != "" else right_unit.unit_id

	# Reset transient stage visuals so repeated/manual stage preparations are deterministic
	_hide_versus_overlay()
	_hide_outro_overlay()
	_panel_punch_time = 0.0
	_panel_punch_strength = 0.0
	_last_dodge_ghost_bucket = -1
	if _vfx_layer != null:
		_vfx_layer.clear_vfx()
	if _arena_backdrop != null:
		_arena_backdrop.set_platform_pulse(false, false, Color.WHITE, 0.0)
	_reset_fighter_poses()
	if _panel != null:
		_panel.scale = Vector2.ONE

	var reg: DataRegistry = state.registry
	var left_post_max_hp: int = left_unit.get_max_hp(reg) if reg != null else maxi(1, left_unit.hp)
	var right_post_max_hp: int = right_unit.get_max_hp(reg) if reg != null else maxi(1, right_unit.hp)
	var left_lvl_hp_gain: int = _find_level_up_hp_gain(_left_unit_id, events)
	var right_lvl_hp_gain: int = _find_level_up_hp_gain(_right_unit_id, events)
	_left_max_hp = maxi(1, left_post_max_hp - left_lvl_hp_gain)
	_right_max_hp = maxi(1, right_post_max_hp - right_lvl_hp_gain)

	# Determine pre-combat HP strictly from event records so post-combat state does not spoil HP bars
	var atk_hp_before: int = int(combat_start.get("attacker_hp_before", _infer_unit_hp_before(init_atk_id, init_atk.hp, events)))
	var def_hp_before: int = int(combat_start.get("defender_hp_before", _infer_unit_hp_before(init_def_id, init_def.hp, events)))
	var left_hp_before: int = atk_hp_before if atk_on_left else def_hp_before
	var right_hp_before: int = def_hp_before if atk_on_left else atk_hp_before

	_left_hp_display = float(clampi(left_hp_before, 0, _left_max_hp))
	_right_hp_display = float(clampi(right_hp_before, 0, _right_max_hp))
	_left_alive_visual = left_hp_before > 0
	_right_alive_visual = right_hp_before > 0

	# Determine pre-combat terrain IDs (respecting any terrain_changed event that already mutated grid)
	var left_terrain_id: String = _resolve_initial_terrain_id(left_unit.pos, state, events)
	var right_terrain_id: String = _resolve_initial_terrain_id(right_unit.pos, state, events)
	_arena_backdrop.configure_terrains(left_terrain_id, right_terrain_id, reg)
	_configure_cinematic_backdrop(state)

	# Header terrain pills & range badge
	_left_terrain_pill.text = _format_terrain_pill(left_terrain_id, reg)
	_right_terrain_pill.text = _format_terrain_pill(right_terrain_id, reg)
	_header_title_label.text = "COMBAT DUEL  •  RNG %d" % _combat_distance

	# Resolve & configure fighter sprites (left faces right -> flip_h = true; right faces left -> flip_h = false)
	var left_tex_info: Dictionary = _resolve_unit_sprite(left_unit, reg)
	var right_tex_info: Dictionary = _resolve_unit_sprite(right_unit, reg)
	_left_using_real_sprite = bool(left_tex_info.get("is_real", false))
	_right_using_real_sprite = bool(right_tex_info.get("is_real", false))

	_left_sprite.texture = left_tex_info.get("texture", null) as Texture2D
	_left_sprite.flip_h = _left_using_real_sprite
	_left_sprite.modulate = Color.WHITE
	_left_sprite.rotation = 0.0
	_left_sprite.visible = false
	_left_fighter_pivot.visible = true
	_left_fighter_pivot.modulate = Color.WHITE
	_left_fighter_pivot.position = Vector2(LEFT_HOME_X, GROUND_Y)
	_left_fighter_pivot.scale = Vector2.ONE

	_right_sprite.texture = right_tex_info.get("texture", null) as Texture2D
	_right_sprite.flip_h = false
	_right_sprite.modulate = Color.WHITE
	_right_sprite.rotation = 0.0
	_right_sprite.visible = false
	_right_fighter_pivot.visible = true
	_right_fighter_pivot.modulate = Color.WHITE
	_right_fighter_pivot.position = Vector2(RIGHT_HOME_X, GROUND_Y)
	_right_fighter_pivot.scale = Vector2.ONE

	# Initial weapons, badges, and compact HIT/DMG/CRIT numbers
	var atk_weapon_id: String = String(combat_start.get("attacker_weapon_id", _infer_unit_weapon_id(init_atk, events)))
	var def_weapon_id: String = String(combat_start.get("defender_weapon_id", _infer_unit_weapon_id(init_def, events)))
	var left_weapon_id: String = atk_weapon_id if atk_on_left else def_weapon_id
	var right_weapon_id: String = def_weapon_id if atk_on_left else atk_weapon_id
	_left_weapon_display = _resolve_weapon_display_name(left_weapon_id, reg)
	_right_weapon_display = _resolve_weapon_display_name(right_weapon_id, reg)

	# Configure procedural articulated combatant rigs (class-distinct + per-character accents).
	if _left_rig != null:
		_left_rig.configure(left_unit, reg, true)
		_left_rig.visible = true
		_left_rig.modulate = Color.WHITE
	if _right_rig != null:
		_right_rig.configure(right_unit, reg, false)
		_right_rig.visible = true
		_right_rig.modulate = Color.WHITE

	_populate_versus_overlay()

	var atk_tri: int = int(combat_start.get("attacker_triangle", 0))
	var def_tri: int = int(combat_start.get("defender_triangle", 0))
	var atk_eff: bool = bool(combat_start.get("attacker_effective", false))
	var def_eff: bool = bool(combat_start.get("defender_effective", false))

	var left_tri: int = atk_tri if atk_on_left else def_tri
	var right_tri: int = def_tri if atk_on_left else atk_tri
	var left_eff: bool = atk_eff if atk_on_left else def_eff
	var right_eff: bool = def_eff if atk_on_left else atk_eff

	var left_nums: Dictionary = _infer_side_combat_numbers(left_unit, right_unit, left_weapon_id, state, events)
	var right_nums: Dictionary = _infer_side_combat_numbers(right_unit, left_unit, right_weapon_id, state, events)

	_populate_unit_card(true, left_unit, left_weapon_id, left_tri, left_eff, left_nums, reg)
	_populate_unit_card(false, right_unit, right_weapon_id, right_tri, right_eff, right_nums, reg)
	_apply_hp_visual(true, _left_hp_display)
	_apply_hp_visual(false, _right_hp_display)

	# Cache any opening forecast skills (e.g. Duelist Focus) to announce cleanly on first strike
	var atk_skills: Variant = combat_start.get("attacker_triggered_skills", [])
	if atk_skills is Array and not (atk_skills as Array).is_empty():
		var list_a: Array[String] = []
		for sid: Variant in (atk_skills as Array):
			list_a.append(String(sid))
		_pending_opening_skills[init_atk_id] = list_a

	var def_skills: Variant = combat_start.get("defender_triggered_skills", [])
	if def_skills is Array and not (def_skills as Array).is_empty():
		var list_d: Array[String] = []
		for sid: Variant in (def_skills as Array):
			list_d.append(String(sid))
		_pending_opening_skills[init_def_id] = list_d

	_theatre_on = _prepare_theatre(left_unit, right_unit, left_weapon_id, right_weapon_id, left_terrain_id, right_terrain_id, reg)
	_show_theatre_layout(_theatre_on)
	if _theatre_on:
		_reserve_progress_strip(events, state)
	return true


## Sets up the 3D duel. False when it cannot show this pair (or nothing can be drawn), and the 2D stage plays.
func _prepare_theatre(
	left_unit: UnitInstance,
	right_unit: UnitInstance,
	left_weapon_id: String,
	right_weapon_id: String,
	left_terrain_id: String,
	right_terrain_id: String,
	reg: DataRegistry
) -> bool:
	if _combat_distance > 1:
		return false
	var left_def: ItemDef = reg.get_item_def(left_weapon_id) if (reg != null and left_weapon_id != "") else null
	var right_def: ItemDef = reg.get_item_def(right_weapon_id) if (reg != null and right_weapon_id != "") else null
	var fighters: Array[Dictionary] = [
		DuelCasting.fighter(left_unit, reg, _infer_weapon_category(left_weapon_id, left_def), left_terrain_id),
		DuelCasting.fighter(right_unit, reg, _infer_weapon_category(right_weapon_id, right_def), right_terrain_id),
	]
	if fighters[0].is_empty() or fighters[1].is_empty():
		return false
	return _theatre.prepare(fighters, DuelCasting.mood_of(get_viewport()), _speed_scale)


## The 3D duel fills the screen; the panel keeps only the banners, the unit cards and the XP strip.
func _show_theatre_layout(on: bool) -> void:
	if not on:
		_theatre.close()
	_scrim.visible = not on
	_cinematic_backdrop.visible = _cinematic_backdrop.visible and not on
	_header_row.visible = not on
	_stage_root.visible = not on
	_stage_vignette.visible = _stage_vignette.visible and not on
	_outro_dim.visible = not on
	_stage_clip.clip_contents = not on
	_stage_clip.custom_minimum_size.y = 520.0 if on else STAGE_HEIGHT
	_panel.self_modulate.a = 0.0 if on else 1.0
	_stage_frame.self_modulate.a = 0.0 if on else 1.0
	if not on:
		_center.position.y = 0.0


## Gives the XP strip its place under the unit cards from the first picture on, so that the cards never move
## during a duel and the camera knows how much room there is.
func _reserve_progress_strip(events: Array[Dictionary], state: BattleState) -> void:
	var gains_xp: bool = false
	for ev: Dictionary in events:
		var unit: UnitInstance = state.get_unit(String(ev.get("unit_id", "")))
		if unit == null or unit.faction != "player":
			continue
		match String(ev.get("type", "")):
			"xp_gained":
				gains_xp = true
			"unit_leveled_up":
				gains_xp = true
				_populate_level_up_row(1, 2, ev)
				_level_up_row.visible = true
	if not gains_xp:
		return
	_xp_panel.visible = true
	_xp_panel.modulate.a = 0.0
	_level_up_row.modulate.a = 0.0
	# The panel itself is invisible here; its lower edge may go a little past the picture's.
	var others: float = _panel.get_combined_minimum_size().y - _stage_clip.custom_minimum_size.y
	_stage_clip.custom_minimum_size.y = THEATRE_PANEL_HEIGHT - others


func _play_theatre_strike(
	striker_is_left: bool,
	target_is_left: bool,
	did_hit: bool,
	did_crit: bool,
	damage: int,
	target_hp_after: int
) -> void:
	var outcome: String = "miss" if not did_hit else ("block" if damage <= 0 else "hit")
	await _theatre.strike(striker_is_left, outcome, did_crit, target_hp_after <= 0, damage, func() -> void:
		_hp_slide = create_tween()
		_hp_slide.tween_method(
			func(hp: float) -> void: _apply_hp_visual(target_is_left, hp),
			_left_hp_display if target_is_left else _right_hp_display, float(target_hp_after), 0.24 / _speed_scale
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	if _hp_slide != null:
		_hp_slide.kill()
	_apply_hp_visual(target_is_left, float(target_hp_after))


func _infer_unit_hp_before(unit_id: String, fallback_hp: int, events: Array[Dictionary]) -> int:
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "combat_strike" and String(ev.get("defender_id", "")) == unit_id:
			if ev.has("target_hp_before"):
				return int(ev.get("target_hp_before", fallback_hp))
	return fallback_hp


func _infer_unit_weapon_id(unit: UnitInstance, events: Array[Dictionary]) -> String:
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "combat_strike" and String(ev.get("attacker_id", "")) == unit.unit_id:
			var wid: String = String(ev.get("weapon_id", ""))
			if wid != "":
				return wid
	var eq: ItemInstance = unit.get_equipped_weapon()
	return eq.item_id if eq != null else ""


func _resolve_initial_terrain_id(tile_pos: Vector2i, state: BattleState, events: Array[Dictionary]) -> String:
	# If a terrain_changed event already mutated state.grid for this tile, start with the pre-change terrain!
	for ev: Dictionary in events:
		if String(ev.get("type", "")) != "terrain_changed":
			continue
		var ev_pos: Vector2i = _extract_event_tile_pos(ev)
		if ev_pos == tile_pos:
			var old_tid: String = String(ev.get("old_terrain", ev.get("from_terrain", ev.get("previous_terrain", ev.get("old_terrain_id", "")))))
			if old_tid != "":
				return old_tid
	if state != null and state.grid != null:
		return state.grid.get_terrain_id(tile_pos)
	return "plains"


func _find_level_up_hp_gain(unit_id: String, events: Array[Dictionary]) -> int:
	var total_hp_gain: int = 0
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "unit_leveled_up" and String(ev.get("unit_id", "")) == unit_id:
			var gains: Variant = ev.get("stat_gains", {})
			if gains is Dictionary:
				total_hp_gain += int((gains as Dictionary).get("hp", 0))
	return total_hp_gain


func _infer_side_combat_numbers(
	unit: UnitInstance,
	opponent: UnitInstance,
	weapon_id: String,
	state: BattleState,
	events: Array[Dictionary]
) -> Dictionary:
	var reg: DataRegistry = state.registry
	var ruleset: RulesetDef = reg.get_ruleset() if reg != null else null
	var crit_mult: float = ruleset.crit_multiplier if ruleset != null and ruleset.crit_multiplier > 0.0 else 3.0

	# Prefer exact pre-combat forecast numbers recorded in combat_started event
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "combat_started":
			if String(ev.get("attacker_id", "")) == unit.unit_id and ev.has("attacker_damage"):
				return {
					"has_stats": true,
					"hit": int(ev.get("attacker_hit", 0)),
					"dmg": int(ev.get("attacker_damage", 0)),
					"crit": int(ev.get("attacker_crit", 0)),
				}
			if String(ev.get("defender_id", "")) == unit.unit_id and ev.has("defender_damage"):
				if not bool(ev.get("defender_can_counter", false)):
					return { "has_stats": false, "hit": -1, "dmg": -1, "crit": -1 }
				return {
					"has_stats": true,
					"hit": int(ev.get("defender_hit", 0)),
					"dmg": int(ev.get("defender_damage", 0)),
					"crit": int(ev.get("defender_crit", 0)),
				}
			break

	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "combat_strike" and String(ev.get("attacker_id", "")) == unit.unit_id:
			var hit_val: int = int(ev.get("hit_chance", -1))
			var crit_val: int = int(ev.get("crit_chance", -1))
			var dmg_val: int = -1
			if ev.has("base_damage"):
				dmg_val = int(ev.get("base_damage", 0))
			elif bool(ev.get("hit", false)):
				var raw_dmg: int = int(ev.get("damage", 0))
				dmg_val = roundi(float(raw_dmg) / crit_mult) if bool(ev.get("crit", false)) else raw_dmg
			elif reg != null and weapon_id != "" and unit.alive and opponent.alive:
				var fc: CombatForecast = CombatResolver.forecast(unit, opponent, state.grid, reg, state.get_all_units(true))
				if fc.attacker_can_attack:
					dmg_val = fc.attacker_damage
			return {
				"has_stats": true,
				"hit": hit_val,
				"dmg": dmg_val,
				"crit": crit_val,
			}

	# If this side never swung (e.g., defeated before counter or out of range), check weapon range
	var w_def: ItemDef = reg.get_item_def(weapon_id) if (reg != null and weapon_id != "") else null
	if w_def == null or _combat_distance < w_def.min_range or _combat_distance > w_def.max_range:
		return { "has_stats": false, "hit": -1, "dmg": -1, "crit": -1 }

	if reg != null and unit.alive and opponent.alive:
		var fc2: CombatForecast = CombatResolver.forecast(unit, opponent, state.grid, reg, state.get_all_units(true))
		if fc2.attacker_can_attack:
			return {
				"has_stats": true,
				"hit": fc2.attacker_hit,
				"dmg": fc2.attacker_damage,
				"crit": fc2.attacker_crit,
			}

	return { "has_stats": false, "hit": -1, "dmg": -1, "crit": -1 }


# ---------------------------------------------------------------------------
# Combat Event Choreography
# ---------------------------------------------------------------------------

func _play_combat_strike(event: Dictionary, state: BattleState, sfx: SfxBank) -> void:
	var striker_id: String = String(event.get("attacker_id", ""))
	var target_id: String = String(event.get("defender_id", ""))
	var weapon_id: String = String(event.get("weapon_id", ""))
	var did_hit: bool = bool(event.get("hit", false))
	var did_crit: bool = bool(event.get("crit", false)) and did_hit
	var damage: int = int(event.get("damage", 0))
	var target_hp_before: int = int(event.get("target_hp_before", 0))
	var target_hp_after: int = int(event.get("target_hp_after", target_hp_before))
	var is_miss: bool = not did_hit

	var striker_is_left: bool = (striker_id == _left_unit_id)
	var target_is_left: bool = (target_id == _left_unit_id)
	_last_striker_is_left = striker_is_left

	var reg: DataRegistry = state.registry
	var weapon_def: ItemDef = reg.get_item_def(weapon_id) if (reg != null and weapon_id != "") else null

	# Update HUD stats live for this strike (handles auto-equipped replacement weapons cleanly)
	_refresh_side_strike_stats(striker_is_left, event, weapon_def, reg)

	# Announce any pending opening skill (e.g. Duelist Focus) on first strike
	if _pending_opening_skills.has(striker_id):
		var skill_list: Array = _pending_opening_skills[striker_id] as Array
		_pending_opening_skills.erase(striker_id)
		if not skill_list.is_empty():
			var first_sid: String = String(skill_list[0])
			var sname: String = _resolve_skill_name(first_sid, reg)
			await _flash_skill_banner("★ %s!" % sname, false, 0.28)

	# Fast path if skipped
	if _skip_requested:
		_apply_hp_visual(target_is_left, float(target_hp_after))
		return
	if _theatre_on:
		await _play_theatre_strike(striker_is_left, target_is_left, did_hit, did_crit, damage, target_hp_after)
		return

	var is_magical: bool = _is_magical_weapon(weapon_def)
	var is_ranged: bool = _is_ranged_strike(weapon_def, is_magical)
	var proj_style: String = _resolve_projectile_style(weapon_id, weapon_def, is_magical)
	var attack_style: String = _resolve_attack_style(weapon_id, weapon_def, is_magical, is_ranged)
	var dir_sign: float = 1.0 if striker_is_left else -1.0
	var striker_rig: CombatantRig = _rig_for_side(striker_is_left)

	# Critical hit dramatic cut-in slash + freeze-frame + gold banner before impact!
	if did_crit:
		_show_crit_banner("★  CRITICAL!  ★")
		_trigger_panel_punch(0.036, 0.24)
		_trigger_stage_shake(4.5, 0.14)
		_vfx_layer.trigger_screen_flash(Color(1.0, 0.86, 0.30, 0.34), 0.24, 1.15)
		_vfx_layer.start_crit_cutin(dir_sign)
		_spawn_popup("CRITICAL!", Vector2(STAGE_WIDTH * 0.5, STAGE_HEIGHT * 0.36), COLOR_POPUP_CRIT, 26)
		var striker_sprite: TextureRect = _left_sprite if striker_is_left else _right_sprite
		if striker_sprite != null:
			striker_sprite.modulate = Color(1.45, 1.32, 0.78, 1.0)
		if striker_rig != null:
			striker_rig.set_visual_tint(Color(1.45, 1.32, 0.78, 1.0))
			_set_rig_state(striker_rig, "windup", 0.22, {"style": attack_style, "crit": true})
		await _animate_duration(0.20, func(t: float) -> void:
			_vfx_layer.update_crit_cutin(t)
		)
		_vfx_layer.clear_crit_cutin()
		if striker_sprite != null:
			striker_sprite.modulate = Color.WHITE
		if striker_rig != null:
			striker_rig.clear_visual_tint()
			striker_rig.modulate = Color.WHITE

	if is_ranged:
		await _animate_ranged_strike(
			striker_is_left,
			target_is_left,
			dir_sign,
			weapon_id,
			proj_style,
			is_magical,
			did_hit,
			did_crit,
			is_miss,
			damage,
			target_hp_before,
			target_hp_after,
			sfx,
			attack_style
		)
	else:
		await _animate_melee_strike(
			striker_is_left,
			target_is_left,
			dir_sign,
			did_hit,
			did_crit,
			is_miss,
			damage,
			target_hp_before,
			target_hp_after,
			sfx,
			attack_style
		)

	_hide_crit_banner()
	await _wait_seconds(0.06)


func _animate_melee_strike(
	striker_is_left: bool,
	target_is_left: bool,
	dir_sign: float,
	did_hit: bool,
	did_crit: bool,
	is_miss: bool,
	damage: int,
	target_hp_before: int,
	target_hp_after: int,
	sfx: SfxBank,
	attack_style: String = "slash"
) -> void:
	_set_side_busy(striker_is_left, true)
	var rig: CombatantRig = _rig_for_side(striker_is_left)
	var striker_sprite: TextureRect = _left_sprite if striker_is_left else _right_sprite

	var engage_gap: float = MELEE_ENGAGE_GAP
	var windup_dur: float = 0.07
	var dash_dur: float = 0.11
	var recovery_dur: float = 0.11
	var back_dist: float = 10.0
	match attack_style:
		"heavy":
			engage_gap = 116.0
			windup_dur = 0.10
			dash_dur = 0.13
			recovery_dur = 0.13
			back_dist = 14.0
		"thrust":
			engage_gap = 78.0
			windup_dur = 0.08
			dash_dur = 0.11
			recovery_dur = 0.11
			back_dist = 13.0
		"claw":
			engage_gap = 98.0
			windup_dur = 0.07
			dash_dur = 0.10
			recovery_dur = 0.11
			back_dist = 10.0
		_:
			pass
	var lunge_dist: float = (RIGHT_HOME_X - LEFT_HOME_X) - engage_gap

	# 1. Snappy grounded anticipation (weapon-arm backswing, torso coil via rig)
	if rig != null:
		_set_rig_state(rig, "windup", windup_dur + 0.02, {"style": attack_style, "crit": did_crit})
	await _animate_duration(windup_dur, func(t: float) -> void:
		var k: float = _ease_out_cubic(t)
		_set_side_offset(striker_is_left, Vector2(-dir_sign * back_dist * k, 0.0))
		if striker_sprite != null:
			striker_sprite.rotation = 0.0
	)

	# 2. Fast grounded dash/step with rig attack pose + weapon trail + category SFX
	if rig != null:
		_set_rig_state(rig, "attack", dash_dur + 0.14, {"style": attack_style, "crit": did_crit})
	match attack_style:
		"heavy":
			_play_sfx_fallback(sfx, ["swing_heavy", "attack_melee"], 0.05)
		"thrust":
			_play_sfx_fallback(sfx, ["thrust_lance", "attack_melee"], 0.05)
		_:
			_play_sfx_fallback(sfx, ["swing_light", "attack_melee"], 0.05)
	var trail_col: Color = _trail_color_for_style(attack_style)
	if _vfx_layer != null:
		_vfx_layer.start_weapon_trail(_rig_trail_stage_points(striker_is_left), trail_col, maxf(0.06, 0.20 / _speed_scale))
		if attack_style == "heavy":
			var start_x: float = LEFT_HOME_X if striker_is_left else RIGHT_HOME_X
			_vfx_layer.start_ground_dust(Vector2(start_x, GROUND_Y - 2.0), Color("#d9c7a3"), dir_sign, maxf(0.10, 0.28 / _speed_scale))
	await _animate_duration(dash_dur, func(t: float) -> void:
		var k: float = _ease_out_cubic(t)
		var x_pos: float = lerpf(-dir_sign * back_dist, dir_sign * lunge_dist, k)
		_set_side_offset(striker_is_left, Vector2(x_pos, 0.0))
		if striker_sprite != null:
			striker_sprite.rotation = 0.0
		if rig != null and _vfx_layer != null:
			_vfx_layer.update_weapon_trail(_rig_trail_stage_points(striker_is_left))
	)

	# 3. Grounded impact resolution (weapon-style VFX, hit-stop, rig hit/dodge, HP tween)
	var target_home_x: float = LEFT_HOME_X if target_is_left else RIGHT_HOME_X
	var impact_pos: Vector2 = Vector2(target_home_x - dir_sign * 12.0, GROUND_Y - 98.0)
	if attack_style == "heavy" and _vfx_layer != null:
		_vfx_layer.start_ground_dust(Vector2(target_home_x - dir_sign * 22.0, GROUND_Y - 2.0), Color("#e4d2ad"), dir_sign, maxf(0.10, 0.30 / _speed_scale))
	await _resolve_strike_impact(
		target_is_left,
		dir_sign,
		impact_pos,
		true,
		attack_style,
		did_hit,
		did_crit,
		is_miss,
		damage,
		target_hp_before,
		target_hp_after,
		sfx
	)

	# 4. Grounded step-back recovery (no floating hop)
	if rig != null:
		_set_rig_state(rig, "idle", 0.1)
	await _animate_duration(recovery_dur, func(t: float) -> void:
		var k: float = _ease_out_cubic(t)
		var x_pos: float = lerpf(dir_sign * lunge_dist, 0.0, k)
		_set_side_offset(striker_is_left, Vector2(x_pos, 0.0))
		if striker_sprite != null:
			striker_sprite.rotation = 0.0
	)
	_set_side_offset(striker_is_left, Vector2.ZERO)
	_set_side_busy(striker_is_left, false)


func _animate_ranged_strike(
	striker_is_left: bool,
	target_is_left: bool,
	dir_sign: float,
	weapon_id: String,
	proj_style: String,
	is_magical: bool,
	did_hit: bool,
	did_crit: bool,
	is_miss: bool,
	damage: int,
	target_hp_before: int,
	target_hp_after: int,
	sfx: SfxBank,
	attack_style: String = "bow_release"
) -> void:
	_set_side_busy(striker_is_left, true)
	var rig: CombatantRig = _rig_for_side(striker_is_left)
	var striker_sprite: TextureRect = _left_sprite if striker_is_left else _right_sprite
	var striker_x: float = LEFT_HOME_X if striker_is_left else RIGHT_HOME_X
	var target_x: float = LEFT_HOME_X if target_is_left else RIGHT_HOME_X
	var start_pos: Vector2 = Vector2(striker_x + dir_sign * 54.0, GROUND_Y - 112.0)
	var end_pos: Vector2 = Vector2(target_x - dir_sign * 14.0, GROUND_Y - 96.0)
	if rig != null:
		var rig_snap: Dictionary = rig.get_pose_snapshot()
		var tip_local_raw: Variant = rig_snap.get("weapon_tip", Vector2(44.0, -110.0))
		var tip_local: Vector2 = tip_local_raw as Vector2
		var tip_stage: Vector2 = _rig_point_to_stage(striker_is_left, tip_local)
		if tip_stage.x > 0.0 or tip_stage.y > 0.0:
			start_pos = tip_stage

	# 1. Cast charge / bow draw / throw wind-up (grounded)
	var windup_dur: float = 0.09
	if is_magical:
		windup_dur = 0.16
		var cast_color: Color = _get_magic_color(weapon_id)
		if rig != null:
			_set_rig_state(rig, "cast", windup_dur + 0.04, {"style": "cast", "crit": did_crit})
		_vfx_layer.start_cast_aura(start_pos, cast_color)
		_vfx_layer.trigger_screen_flash(Color(cast_color.r, cast_color.g, cast_color.b, 0.10), 0.18, 1.0)
		_play_sfx_fallback(sfx, ["magic_charge"], 0.05)
	elif attack_style == "bow_release":
		windup_dur = 0.10
		if rig != null:
			_set_rig_state(rig, "windup", windup_dur + 0.02, {"style": "bow_release", "crit": did_crit})
	else:
		windup_dur = 0.08
		if rig != null:
			_set_rig_state(rig, "windup", windup_dur + 0.02, {"style": attack_style, "crit": did_crit})
	await _animate_duration(windup_dur, func(t: float) -> void:
		var k: float = _ease_out_cubic(t)
		_set_side_offset(striker_is_left, Vector2(-dir_sign * (8.0 if is_magical else 5.0) * k, 0.0))
		if striker_sprite != null:
			striker_sprite.rotation = 0.0
		if is_magical:
			_vfx_layer.update_cast_aura(t)
	)
	if is_magical:
		_vfx_layer.clear_cast_aura()

	# 2. Release SFX + rig release pose + projectile / arrow trail
	var release_dur: float = 0.17 if (is_magical or proj_style == "tome") else 0.16
	if rig != null:
		_set_rig_state(rig, "attack", release_dur + 0.10, {"style": "cast" if is_magical else attack_style, "crit": did_crit})
	if is_magical:
		_play_sfx_fallback(sfx, ["spell_cast", "attack_magic", "attack_ranged"], 0.04)
	elif attack_style == "bow_release" or proj_style == "bow":
		_play_sfx_fallback(sfx, ["bow_release", "attack_ranged"], 0.05)
	elif attack_style == "thrust":
		_play_sfx_fallback(sfx, ["thrust_lance", "attack_ranged"], 0.05)
	elif attack_style == "heavy":
		_play_sfx_fallback(sfx, ["swing_heavy", "attack_ranged"], 0.05)
	else:
		_play_sfx_fallback(sfx, ["attack_ranged"], 0.05)

	if not is_magical and proj_style != "bow" and _vfx_layer != null:
		_vfx_layer.start_weapon_trail(_rig_trail_stage_points(striker_is_left), _trail_color_for_style(attack_style), maxf(0.06, 0.18 / _speed_scale))

	var arc_height: float = 12.0 if (proj_style == "tome" or proj_style == "lance") else 20.0
	var flight_time: float = 0.16 if (proj_style == "tome" or proj_style == "bow") else 0.17
	_vfx_layer.start_projectile(proj_style, weapon_id, start_pos, end_pos, dir_sign)

	await _animate_duration(flight_time, func(t: float) -> void:
		var cur_pos: Vector2 = start_pos.lerp(end_pos, t)
		cur_pos.y -= sin(t * PI) * arc_height
		_vfx_layer.update_projectile(cur_pos, t)
		# Grounded caster/shooter recoil snap
		var recoil_k: float = maxf(0.0, 1.0 - t * 2.8)
		_set_side_offset(striker_is_left, Vector2(-dir_sign * 9.0 * recoil_k, 0.0))
		if striker_sprite != null:
			striker_sprite.rotation = 0.0
		if rig != null and _vfx_layer != null and not is_magical and proj_style != "bow":
			_vfx_layer.update_weapon_trail(_rig_trail_stage_points(striker_is_left))
	)
	_vfx_layer.clear_projectile()
	_set_side_offset(striker_is_left, Vector2.ZERO)
	if striker_sprite != null:
		striker_sprite.rotation = 0.0

	# 3. Impact resolution
	await _resolve_strike_impact(
		target_is_left,
		dir_sign,
		end_pos,
		false,
		weapon_id if is_magical else proj_style,
		did_hit,
		did_crit,
		is_miss,
		damage,
		target_hp_before,
		target_hp_after,
		sfx,
		"cast" if is_magical else attack_style
	)

	if rig != null:
		_set_rig_state(rig, "idle", 0.1)
	_set_side_busy(striker_is_left, false)


func _resolve_strike_impact(
	target_is_left: bool,
	attack_dir_sign: float,
	impact_pos: Vector2,
	is_melee: bool,
	vfx_hint: String,
	did_hit: bool,
	did_crit: bool,
	is_miss: bool,
	damage: int,
	target_hp_before: int,
	target_hp_after: int,
	sfx: SfxBank,
	attack_style: String = "slash"
) -> void:
	_set_side_busy(target_is_left, true)
	var target_rig: CombatantRig = _rig_for_side(target_is_left)
	var target_sprite: TextureRect = _left_sprite if target_is_left else _right_sprite
	var popup_origin: Vector2 = Vector2(
		LEFT_HOME_X if target_is_left else RIGHT_HOME_X,
		GROUND_Y - SPRITE_SIZE * 0.78
	)

	if is_miss or not did_hit:
		_play_sfx_fallback(sfx, ["dodge_whoosh", "miss"], 0.05)
		_spawn_popup("MISS", popup_origin, COLOR_POPUP_MISS, 22)
		if target_rig != null:
			_set_rig_state(target_rig, "dodge", 0.24, {"style": "dodge"})
		var dodge_dist: float = 42.0
		_last_dodge_ghost_bucket = -1
		await _animate_duration(0.24, func(t: float) -> void:
			var arc_k: float = sin(t * PI)
			# Grounded sidestep (no vertical hop); rig handles lean/crouch/footwork.
			var dodge_offset: Vector2 = Vector2(attack_dir_sign * dodge_dist * arc_k, 0.0)
			_set_side_offset(target_is_left, dodge_offset)
			if target_sprite != null:
				target_sprite.rotation = 0.0
			var bucket: int = int(t * 6.0)
			if bucket != _last_dodge_ghost_bucket and arc_k > 0.10 and t < 0.88:
				_last_dodge_ghost_bucket = bucket
				_spawn_dodge_afterimage(target_is_left, dodge_offset)
		)
		_set_side_offset(target_is_left, Vector2.ZERO)
		if target_sprite != null:
			target_sprite.rotation = 0.0
		if target_rig != null:
			_set_rig_state(target_rig, "idle", 0.1)
		_clear_dodge_afterimages()
		_set_side_busy(target_is_left, false)
		return

	# Hit / Crit SFX & screen feel (crits get stronger flash + hit-stop + panel zoom punch)
	var is_guard_block: bool = false
	if did_crit:
		_play_sfx_fallback(sfx, ["crit_impact", "crit"], 0.03)
		_trigger_stage_shake(14.0, 0.30)
		_trigger_panel_punch(0.044, 0.26)
		_vfx_layer.trigger_screen_flash(Color(1.0, 0.94, 0.62, 0.48), 0.24, 1.3)
	elif attack_style == "cast" or vfx_hint == "tome":
		_play_sfx_fallback(sfx, ["spell_impact", "hit"], 0.05)
		_trigger_stage_shake(5.0, 0.14)
		_trigger_panel_punch(0.012, 0.14)
	elif damage <= 0:
		is_guard_block = true
		_play_sfx_fallback(sfx, ["guard_block", "hit"], 0.05)
		_trigger_stage_shake(3.5, 0.12)
	else:
		_play_sfx_fallback(sfx, ["armor_clang", "hit"], 0.05)
		if damage > 0:
			_trigger_stage_shake(6.0, 0.14)
			_trigger_panel_punch(0.015, 0.14)

	if target_rig != null:
		if is_guard_block:
			_set_rig_state(target_rig, "guard", 0.28, {"style": attack_style})
			target_rig.trigger_flash(0.12, Color(0.78, 0.90, 1.0))
		else:
			_set_rig_state(target_rig, "hit", (0.36 if did_crit else 0.26) + 0.04, {"style": attack_style, "crit": did_crit})
			target_rig.trigger_flash(0.16 if did_crit else 0.12, Color(1.0, 0.80, 0.55) if did_crit else Color(1.0, 0.55, 0.45))

	# Trigger weapon-style slash/cleave/thrust/claw arc (melee) or burst (ranged/magic)
	if is_melee:
		_vfx_layer.start_slash(impact_pos, attack_dir_sign, did_crit, attack_style)
	else:
		var burst_col: Color = _get_impact_burst_color(vfx_hint, did_crit)
		_vfx_layer.start_impact_burst(impact_pos, burst_col, did_crit)
		if attack_style == "heavy":
			_vfx_layer.start_ground_dust(Vector2(
				(LEFT_HOME_X if target_is_left else RIGHT_HOME_X) - attack_dir_sign * 10.0,
				GROUND_Y - 2.0
			), Color("#d9c7a3"), attack_dir_sign, maxf(0.10, 0.26 / _speed_scale))

	# Spawn floating damage number popup
	if did_crit:
		_spawn_popup("CRIT -%d!" % damage, popup_origin + Vector2(0.0, -8.0), COLOR_POPUP_CRIT, 30)
	elif damage <= 0:
		_spawn_popup("0", popup_origin, COLOR_POPUP_MISS, 22)
	else:
		_spawn_popup("-%d" % damage, popup_origin, COLOR_POPUP_DAMAGE, 25)

	# Animate grounded recoil knockback + rig hit stagger + smooth HP bar drain.
	var recoil_dist: float = 36.0 if did_crit else 22.0
	var impact_duration: float = 0.36 if did_crit else 0.26
	var hp_from: float = float(target_hp_before)
	var hp_to: float = float(target_hp_after)

	# Crit hit-stop: brief dramatic freeze-frame before recoil
	if did_crit:
		await _wait_seconds(0.05)

	await _animate_duration(impact_duration, func(t: float) -> void:
		_vfx_layer.update_impact(t)

		# Grounded knockback curve (fast kick, smooth recovery; no hop)
		var kick: float = sin(minf(1.0, t * 1.45) * PI)
		_set_side_offset(target_is_left, Vector2(attack_dir_sign * recoil_dist * kick, 0.0))
		if target_sprite != null:
			target_sprite.rotation = attack_dir_sign * (0.14 if did_crit else 0.09) * kick
			if t < 0.20:
				target_sprite.modulate = Color(2.5, 2.3, 2.3, 1.0)
			elif t < 0.55:
				var f: float = (t - 0.20) / 0.35
				var flash_red: Color = Color(1.9, 0.42, 0.42, 1.0)
				target_sprite.modulate = flash_red.lerp(Color.WHITE, f)
			else:
				target_sprite.modulate = Color.WHITE

		# Smooth HP bar & numeric countdown
		var hp_cur: float = lerpf(hp_from, hp_to, _ease_out_cubic(t))
		_apply_hp_visual(target_is_left, hp_cur)
	)

	_vfx_layer.clear_impact()
	_set_side_offset(target_is_left, Vector2.ZERO)
	if target_sprite != null:
		target_sprite.rotation = 0.0
		target_sprite.modulate = Color.WHITE
	if target_rig != null and target_hp_after > 0.0:
		_set_rig_state(target_rig, "idle", 0.1)
	_apply_hp_visual(target_is_left, hp_to)
	_set_side_busy(target_is_left, false)


func _play_skill_triggered(event: Dictionary, state: BattleState, sfx: SfxBank) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var skill_id: String = String(event.get("skill_id", ""))
	var effect_stat: String = String(event.get("effect_stat", ""))
	var amount: int = int(event.get("amount", 0))
	var skill_name: String = _resolve_skill_name(skill_id, state.registry)

	var is_left: bool = (unit_id == _left_unit_id)
	var is_heal: bool = (effect_stat == "heal_hp" or effect_stat == "heal_pct")
	var banner_text: String = "★ %s!" % skill_name
	if is_heal and amount > 0:
		banner_text = "★ %s +%d HP" % [skill_name, amount]
	elif effect_stat == "damage_out" and amount > 0:
		banner_text = "★ %s -%d" % [skill_name, amount]
	elif (effect_stat == "job_xp" or effect_stat == "xp") and amount > 0:
		banner_text = "★ %s +%d XP" % [skill_name, amount]

	if _skip_requested:
		_reset_combatant_visuals()
		if is_heal and event.has("hp_after"):
			_apply_hp_visual(is_left, float(int(event.get("hp_after", 0))))
		elif effect_stat == "damage_out":
			var tgt_id: String = String(event.get("target_id", ""))
			var victim_is_left: bool = (tgt_id == _left_unit_id) if tgt_id != "" else is_left
			if event.has("target_hp_after"):
				_apply_hp_visual(victim_is_left, float(int(event.get("target_hp_after", 0))))
			elif event.has("hp_after"):
				_apply_hp_visual(victim_is_left, float(int(event.get("hp_after", 0))))
		return

	if is_heal:
		_play_sfx(sfx, "heal", 0.03)
		var popup_pos: Vector2 = Vector2(
			LEFT_HOME_X if is_left else RIGHT_HOME_X,
			GROUND_Y - SPRITE_SIZE * 0.78
		)
		if amount > 0:
			_spawn_popup("+%d HP" % amount, popup_pos, COLOR_POPUP_HEAL, 24)

		var target_sprite: TextureRect = _left_sprite if is_left else _right_sprite
		var target_rig: CombatantRig = _rig_for_side(is_left)
		var hp_from: float = _left_hp_display if is_left else _right_hp_display
		var hp_to: float = float(int(event.get("hp_after", roundi(hp_from + float(amount)))))
		_show_skill_banner(banner_text, true)
		await _animate_duration(0.34, func(t: float) -> void:
			var hp_cur: float = lerpf(hp_from, hp_to, _ease_out_cubic(t))
			_apply_hp_visual(is_left, hp_cur)
			var glow: float = sin(t * PI)
			var heal_col: Color = Color(1.0 - 0.12 * glow, 1.0 + 0.55 * glow, 1.0 + 0.15 * glow, 1.0)
			if target_sprite != null:
				target_sprite.modulate = heal_col
			if target_rig != null:
				target_rig.set_visual_tint(heal_col)
		)
		if target_sprite != null:
			target_sprite.modulate = Color.WHITE
		if target_rig != null:
			target_rig.clear_visual_tint()
			target_rig.modulate = Color.WHITE
		_apply_hp_visual(is_left, hp_to)
		_hide_skill_banner()
		return

	if effect_stat == "damage_out":
		var target_id: String = String(event.get("target_id", ""))
		var victim_is_left: bool = (target_id == _left_unit_id) if target_id != "" else is_left
		var hp_from: float = _left_hp_display if victim_is_left else _right_hp_display
		var hp_to: float = hp_from
		if event.has("target_hp_after"):
			hp_to = float(int(event.get("target_hp_after", roundi(hp_from))))
		elif event.has("hp_after"):
			hp_to = float(int(event.get("hp_after", roundi(hp_from))))

		if amount > 0:
			_play_sfx(sfx, "hit", 0.06)
			var vpos: Vector2 = Vector2(
				LEFT_HOME_X if victim_is_left else RIGHT_HOME_X,
				GROUND_Y - SPRITE_SIZE * 0.75
			)
			_spawn_popup("-%d" % amount, vpos, COLOR_POPUP_WARN, 23)

		var victim_sprite: TextureRect = _left_sprite if victim_is_left else _right_sprite
		var victim_rig: CombatantRig = _rig_for_side(victim_is_left)
		_show_skill_banner(banner_text, false)
		await _animate_duration(0.30, func(t: float) -> void:
			_apply_hp_visual(victim_is_left, lerpf(hp_from, hp_to, _ease_out_cubic(t)))
			var g: float = sin(t * PI)
			var damage_col: Color = Color(1.0 + 0.8 * g, 1.0 - 0.35 * g, 1.0 - 0.35 * g, 1.0)
			if victim_sprite != null:
				victim_sprite.modulate = damage_col
			if victim_rig != null:
				victim_rig.set_visual_tint(damage_col)
		)
		if victim_sprite != null:
			victim_sprite.modulate = Color.WHITE
		if victim_rig != null:
			victim_rig.clear_visual_tint()
			victim_rig.modulate = Color.WHITE
		_apply_hp_visual(victim_is_left, hp_to)
		_hide_skill_banner()
		return

	await _flash_skill_banner(banner_text, false, 0.34)


func _play_terrain_changed(event: Dictionary, state: BattleState, sfx: SfxBank) -> void:
	var new_tid: String = String(event.get("new_terrain", event.get("to_terrain", event.get("terrain_id", event.get("new_terrain_id", "")))))
	var old_tid: String = String(event.get("old_terrain", event.get("from_terrain", event.get("previous_terrain", ""))))
	if new_tid == "":
		return

	var ev_pos: Vector2i = _extract_event_tile_pos(event)
	var left_unit: UnitInstance = state.get_unit(_left_unit_id)
	var right_unit: UnitInstance = state.get_unit(_right_unit_id)

	var affects_left: bool = (left_unit != null and ev_pos == left_unit.pos)
	var affects_right: bool = (right_unit != null and ev_pos == right_unit.pos)
	if not affects_left and not affects_right:
		# Default to defender side of the most recent strike
		affects_left = not _last_striker_is_left
		affects_right = _last_striker_is_left

	var reg: DataRegistry = state.registry
	if affects_left:
		_arena_backdrop.set_side_terrain(true, new_tid, reg)
		_left_terrain_pill.text = _format_terrain_pill(new_tid, reg)
	if affects_right:
		_arena_backdrop.set_side_terrain(false, new_tid, reg)
		_right_terrain_pill.text = _format_terrain_pill(new_tid, reg)

	if _skip_requested:
		return

	var is_fire: bool = (
		new_tid == "burning_forest"
		or new_tid == "scorched_earth"
		or new_tid.contains("burning")
		or new_tid.contains("scorch")
		or String(event.get("reason", "")).to_lower().contains("ignit")
	)

	if is_fire:
		if sfx != null and sfx.has_sfx("terrain_ignite"):
			sfx.play("terrain_ignite", 0.04)
	else:
		if sfx != null and sfx.has_sfx("terrain_break"):
			sfx.play("terrain_break", 0.04)
		elif sfx != null and sfx.has_sfx("terrain_hit"):
			sfx.play("terrain_hit", 0.05)

	var banner_text: String = _format_terrain_change_banner(old_tid, new_tid, reg)
	_show_terrain_banner(banner_text, is_fire)
	_trigger_stage_shake(5.0, 0.20)

	var pulse_col: Color = Color("#f97316") if is_fire else Color("#e5c158")
	await _animate_duration(0.42, func(t: float) -> void:
		var pulse_alpha: float = sin(t * PI) * 0.52
		_arena_backdrop.set_platform_pulse(affects_left, affects_right, pulse_col, pulse_alpha)
	)
	_arena_backdrop.set_platform_pulse(false, false, pulse_col, 0.0)
	_hide_terrain_banner()


func _play_weapon_broken(event: Dictionary, state: BattleState, sfx: SfxBank) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var auto_eq_id: String = String(event.get("auto_equipped_id", ""))
	var is_left: bool = (unit_id == _left_unit_id)

	# Update HUD weapon slot to newly auto-equipped weapon (or Unarmed)
	_update_side_weapon_hud(is_left, auto_eq_id, 0, false, state.registry)

	if _skip_requested:
		return

	_play_sfx(sfx, "break_weapon", 0.04)
	var popup_pos: Vector2 = Vector2(
		LEFT_HOME_X if is_left else RIGHT_HOME_X,
		GROUND_Y - SPRITE_SIZE * 0.86
	)
	_spawn_popup("WEAPON BROKEN!", popup_pos, COLOR_POPUP_WARN, 20)
	await _wait_seconds(0.36)


func _play_unit_defeated(event: Dictionary, _state: BattleState, sfx: SfxBank = null) -> void:
	var unit_id: String = String(event.get("unit_id", ""))
	var is_left: bool = (unit_id == _left_unit_id)

	_apply_hp_visual(is_left, 0.0)
	if is_left:
		_left_alive_visual = false
	else:
		_right_alive_visual = false

	var pivot: Control = _left_fighter_pivot if is_left else _right_fighter_pivot
	var rig: CombatantRig = _rig_for_side(is_left)

	if _skip_requested:
		if pivot != null:
			pivot.modulate = Color(1.0, 1.0, 1.0, 0.0)
			pivot.visible = false
		return
	if _theatre_on:
		await _theatre.collapse(is_left)
		return

	_set_side_busy(is_left, true)
	_trigger_stage_shake(8.0, 0.22)
	_vfx_layer.trigger_screen_flash(Color(0.86, 0.14, 0.14, 0.26), 0.26)
	_play_sfx_fallback(sfx, ["unit_fall"], 0.04)

	# Procedural KO: kneel then collapse/fall to ground with fade (rig stays collapsed).
	if rig != null:
		_set_rig_state(rig, "ko", 0.50, {})
		rig.trigger_flash(0.14, Color(1.0, 0.4, 0.35))
	await _animate_duration(0.46, func(t: float) -> void:
		# Subtle grounded stagger shake only; no whole-body slide or teleport.
		var jitter_x: float = sin(t * 42.0) * (1.0 - t) * 4.0
		_set_side_offset(is_left, Vector2(jitter_x, 0.0))
	)
	_set_side_offset(is_left, Vector2.ZERO)
	_set_side_busy(is_left, false)
	await _wait_seconds(0.06)


func _play_class_mastered(event: Dictionary, _state: BattleState, sfx: SfxBank) -> void:
	if _skip_requested:
		return
	var unit_id: String = String(event.get("unit_id", ""))
	var is_left: bool = (unit_id == _left_unit_id)
	_play_sfx(sfx, "level_up", 0.03)
	var popup_pos: Vector2 = Vector2(
		LEFT_HOME_X if is_left else RIGHT_HOME_X,
		GROUND_Y - SPRITE_SIZE * 0.88
	)
	_spawn_popup("CLASS MASTERED!", popup_pos, COLOR_XP_BRIGHT, 21)
	await _wait_seconds(0.36)


# ---------------------------------------------------------------------------
# Inline Post-Duel XP & Level-Up Strip
# ---------------------------------------------------------------------------

func _play_post_duel_progression(
	xp_events: Array[Dictionary],
	level_up_events: Array[Dictionary],
	state: BattleState,
	sfx: SfxBank
) -> bool:
	# Filter to player faction unit(s)
	var target_xp_ev: Dictionary = {}
	for ev: Dictionary in xp_events:
		var uid: String = String(ev.get("unit_id", ""))
		var u: UnitInstance = state.get_unit(uid)
		if u != null and u.faction == "player":
			target_xp_ev = ev
			break

	var target_lvl_ev: Dictionary = {}
	for lev: Dictionary in level_up_events:
		var uid: String = String(lev.get("unit_id", ""))
		var u: UnitInstance = state.get_unit(uid)
		if u != null and u.faction == "player":
			if target_xp_ev.is_empty() or uid == String(target_xp_ev.get("unit_id", "")):
				target_lvl_ev = lev
				break

	if target_xp_ev.is_empty() and target_lvl_ev.is_empty():
		return false

	var unit_id: String = String(target_xp_ev.get("unit_id", target_lvl_ev.get("unit_id", "")))
	var unit: UnitInstance = state.get_unit(unit_id)
	var unit_name: String = unit.display_name if (unit != null and unit.display_name != "") else unit_id

	var xp_max: int = maxi(1, int(target_xp_ev.get("xp_to_next", target_xp_ev.get("max_xp", 100))))
	var gained: int = int(target_xp_ev.get("gained", target_xp_ev.get("amount", target_xp_ev.get("xp_gained", 0))))
	var did_level_up: bool = not target_lvl_ev.is_empty()
	var raw_xp_after: int = int(target_xp_ev.get("xp_after", target_xp_ev.get("new_xp", target_xp_ev.get("xp", 0))))
	var xp_after: int = clampi(raw_xp_after % xp_max if (did_level_up and raw_xp_after >= xp_max) else raw_xp_after, 0, xp_max)

	var old_level: int = int(target_lvl_ev.get(
		"old_level",
		target_lvl_ev.get("level_before", target_xp_ev.get("level_before", target_xp_ev.get("level", 1)))
	))
	var new_level: int = int(target_lvl_ev.get(
		"new_level",
		target_lvl_ev.get("level_after", target_lvl_ev.get("level", old_level + (1 if did_level_up else 0)))
	))
	if did_level_up and old_level >= new_level:
		old_level = maxi(1, new_level - 1)

	var xp_before: int = 0
	if target_xp_ev.has("xp_before"):
		xp_before = clampi(int(target_xp_ev.get("xp_before", 0)), 0, xp_max)
	elif target_xp_ev.has("old_xp"):
		xp_before = clampi(int(target_xp_ev.get("old_xp", 0)), 0, xp_max)
	else:
		var raw_before: int = (xp_after + (xp_max if did_level_up else 0)) - gained
		xp_before = clampi(raw_before, 0, xp_max)

	_xp_panel.visible = true
	_xp_panel.modulate = Color.WHITE
	# In the 3D duel its place has been kept free from the start.
	_level_up_row.visible = _theatre_on and did_level_up
	_level_up_row.modulate.a = 0.0
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = float(xp_max)
	_xp_bar.value = float(xp_before)
	_xp_header_label.text = "%s  •  Lv %d  •  +%d XP" % [unit_name, old_level, gained]
	_xp_value_label.text = "%d / %d" % [xp_before, xp_max]

	if _skip_requested:
		_xp_bar.value = float(xp_after)
		_xp_header_label.text = "%s  •  Lv %d  •  +%d XP" % [unit_name, new_level if did_level_up else old_level, gained]
		_xp_value_label.text = "%d / %d" % [xp_after, xp_max]
		if did_level_up:
			_populate_level_up_row(old_level, new_level, target_lvl_ev)
			_level_up_row.visible = true
			_level_up_row.modulate = Color.WHITE
		return true

	var someone_fell: bool = _theatre_on and not (_left_alive_visual and _right_alive_visual)
	# Smooth XP fill animation (~0.65s total)
	if did_level_up:
		var total_span: float = maxf(1.0, float((xp_max - xp_before) + xp_after))
		var seg1_dur: float = clampf(0.65 * (float(xp_max - xp_before) / total_span), 0.22, 0.50)
		var seg2_dur: float = clampf(0.65 - seg1_dur, 0.15, 0.35)

		var last_tick_step: int = -1
		await _animate_duration(seg1_dur, func(t: float) -> void:
			var cur: float = lerpf(float(xp_before), float(xp_max), _ease_out_cubic(t))
			_xp_bar.value = cur
			_xp_value_label.text = "%d / %d" % [roundi(cur), xp_max]
			var step_bucket: int = int(cur / 6.0)
			if step_bucket != last_tick_step:
				last_tick_step = step_bucket
				_play_sfx(sfx, "xp_tick", 0.04)
		)

		# Level-up burst!
		var hp_gain: int = int((target_lvl_ev.get("stat_gains", {}) as Dictionary).get("hp", 0))
		if hp_gain > 0:
			if unit_id == _left_unit_id:
				_left_max_hp += hp_gain
				_left_hp_display = minf(float(_left_max_hp), _left_hp_display + float(hp_gain))
				_apply_hp_visual(true, _left_hp_display)
			elif unit_id == _right_unit_id:
				_right_max_hp += hp_gain
				_right_hp_display = minf(float(_right_max_hp), _right_hp_display + float(hp_gain))
				_apply_hp_visual(false, _right_hp_display)
		_play_sfx(sfx, "level_up", 0.02)
		_vfx_layer.trigger_screen_flash(Color(1.0, 0.88, 0.32, 0.32), 0.32)
		_xp_header_label.text = "%s  •  Lv %d  •  +%d XP" % [unit_name, new_level, gained]
		_populate_level_up_row(old_level, new_level, target_lvl_ev)
		_level_up_row.visible = true
		_level_up_row.modulate = Color(1.0, 1.0, 1.0, 0.0)

		await _animate_duration(seg2_dur, func(t: float) -> void:
			var cur: float = lerpf(0.0, float(xp_after), _ease_out_cubic(t))
			_xp_bar.value = cur
			_xp_value_label.text = "%d / %d" % [roundi(cur), xp_max]
			_level_up_row.modulate = Color(1.0, 1.0, 1.0, minf(1.0, t * 1.8))
		)
		_xp_bar.value = float(xp_after)
		_xp_value_label.text = "%d / %d" % [xp_after, xp_max]
		_level_up_row.modulate = Color.WHITE
		await _wait_seconds(0.70 if someone_fell else 1.05)
	else:
		var last_tick_step: int = -1
		var fill: Callable = func(t: float) -> void:
			var cur: float = lerpf(float(xp_before), float(xp_after), _ease_out_cubic(t))
			_xp_bar.value = cur
			_xp_value_label.text = "%d / %d" % [roundi(cur), xp_max]
			var step_bucket: int = int(cur / 5.0)
			if step_bucket != last_tick_step:
				last_tick_step = step_bucket
				_play_sfx(sfx, "xp_tick", 0.04)
		if someone_fell:
			# The bar slows down towards its end: the winner's salute starts while the last points come in.
			_animate_duration(0.62, fill)
			await _wait_seconds(0.44)
		else:
			await _animate_duration(0.62, fill)
			_xp_bar.value = float(xp_after)
			_xp_value_label.text = "%d / %d" % [xp_after, xp_max]
			await _wait_seconds(0.16)

	return true


func _populate_level_up_row(old_level: int, new_level: int, level_ev: Dictionary) -> void:
	_level_up_badge_label.text = "★  LEVEL UP!   Lv %d → Lv %d  ★" % [old_level, new_level]
	for child: Node in _level_up_chips_flow.get_children():
		child.queue_free()

	var raw_gains: Variant = level_ev.get("gains", level_ev.get("stat_gains", level_ev.get("stats", {})))
	var stat_order: PackedStringArray = ["hp", "str", "mag", "dex", "spd", "lck", "def", "res", "mov", "con"]
	var added_any: bool = false

	if raw_gains is Dictionary:
		var gains_dict: Dictionary = raw_gains as Dictionary
		for key: String in stat_order:
			if gains_dict.has(key):
				var val: int = int(gains_dict[key])
				if val > 0:
					_level_up_chips_flow.add_child(_make_stat_gain_chip(key.to_upper(), val))
					added_any = true
		for extra_k: Variant in gains_dict.keys():
			var ks: String = String(extra_k)
			if not stat_order.has(ks):
				var val2: int = int(gains_dict[extra_k])
				if val2 > 0:
					_level_up_chips_flow.add_child(_make_stat_gain_chip(ks.to_upper(), val2))
					added_any = true

	if not added_any:
		var empty_chip: Label = Label.new()
		empty_chip.text = "Combat Readiness Improved!"
		empty_chip.add_theme_font_size_override("font_size", 12)
		empty_chip.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_level_up_chips_flow.add_child(empty_chip)


func _make_stat_gain_chip(stat_label: String, gain: int) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#24331f")
	sb.border_color = COLOR_XP_GOLD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override("panel", sb)

	var lbl: Label = Label.new()
	lbl.text = "+%d %s" % [gain, stat_label]
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
	chip.add_child(lbl)
	return chip


# ---------------------------------------------------------------------------
# HUD Population & HP Bar Coloring (Strictly Emerald / Amber / Crimson)
# ---------------------------------------------------------------------------

func _populate_unit_card(
	is_left: bool,
	unit: UnitInstance,
	weapon_id: String,
	triangle_val: int,
	is_effective: bool,
	nums: Dictionary,
	registry: DataRegistry
) -> void:
	var faction_bar: ColorRect = _left_faction_bar if is_left else _right_faction_bar
	var name_lbl: Label = _left_name_label if is_left else _right_name_label
	var class_lbl: Label = _left_class_label if is_left else _right_class_label
	var stats_lbl: Label = _left_stats_label if is_left else _right_stats_label

	faction_bar.color = _get_faction_accent_color(unit.faction)
	name_lbl.text = unit.display_name if unit.display_name != "" else unit.unit_id

	var class_name_str: String = unit.active_class_id
	if registry != null:
		var cdef: ClassDef = registry.get_class_def(unit.active_class_id)
		if cdef != null and cdef.name != "":
			class_name_str = cdef.name
	class_lbl.text = class_name_str

	# Class color trim from the combatant rig palette (+ portrait medallion identity).
	var rig: CombatantRig = _rig_for_side(is_left)
	var class_col: Color = TacticalUiTheme.COLOR_ACCENT_GOLD
	if rig != null and rig.config.size() > 0:
		class_col = rig.class_color
	elif registry != null:
		var cdef_color: ClassDef = registry.get_class_def(unit.active_class_id)
		if cdef_color != null:
			class_col = rig_class_color_from_class(unit.active_class_id, cdef_color)
	class_lbl.add_theme_color_override("font_color", class_col.lightened(0.15))
	if is_left and _left_class_swatch != null:
		_left_class_swatch.color = class_col
	elif not is_left and _right_class_swatch != null:
		_right_class_swatch.color = class_col
	_populate_portrait_medallion(is_left, unit, class_col)

	_update_side_weapon_hud(is_left, weapon_id, triangle_val, is_effective, registry)

	if bool(nums.get("has_stats", false)):
		var hit_s: String = "%d%%" % int(nums.get("hit", 0)) if int(nums.get("hit", -1)) >= 0 else "--"
		var dmg_s: String = "%d" % int(nums.get("dmg", 0)) if int(nums.get("dmg", -1)) >= 0 else "--"
		var crit_s: String = "%d%%" % int(nums.get("crit", 0)) if int(nums.get("crit", -1)) >= 0 else "--"
		stats_lbl.text = "HIT %s   •   DMG %s   •   CRIT %s" % [hit_s, dmg_s, crit_s]
		stats_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	else:
		stats_lbl.text = "HIT --   •   DMG --   •   CRIT --"
		stats_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)


static func rig_class_color_from_class(class_id: String, _class_def: ClassDef) -> Color:
	# Lightweight palette fallback for class trim before a rig is configured.
	match class_id.to_lower():
		"vanguard":
			return Color("#e5c158")
		"cavalier":
			return Color("#e8c66b")
		"archer":
			return Color("#6fae72")
		"mage":
			return Color("#9b8cff")
		"brigand":
			return Color("#b48a4a")
		"knight":
			return Color("#caa64e")
		"paladin":
			return Color("#f1cf6a")
		"berserker":
			return Color("#d8c9a5")
		"dark_mage":
			return Color("#b794f6")
		"goblin_shaman":
			return Color("#a3e635")
		"skeleton_warrior":
			return Color("#c7f9ff")
		"wyvern_rider":
			return Color("#c9964a")
		"ironbreaker":
			return Color("#e0b154")
		"frost_warden":
			return Color("#a5e8ff")
		"frost_monarch":
			return Color("#bfefff")
		"night_ranger":
			return Color("#d8d2a8")
		"lantern_warden":
			return Color("#f1d27a")
		"veil_queen":
			return Color("#d8b4fe")
		_:
			return TacticalUiTheme.COLOR_ACCENT_GOLD


static func _resolve_portrait_texture(portrait_id: String) -> Texture2D:
	var pid: String = portrait_id.strip_edges()
	if pid == "":
		return null
	var candidates: Array[String] = []
	candidates.append("res://assets/portraits/%s.png" % pid)
	if not pid.begins_with("portrait_"):
		candidates.append("res://assets/portraits/portrait_%s.png" % pid)
	candidates.append("res://assets/sprites/%s.png" % pid)
	if not pid.begins_with("portrait_") and not pid.begins_with("unit_"):
		candidates.append("res://assets/sprites/unit_%s.png" % pid)
	for path: String in candidates:
		if _portrait_cache.has(path):
			var cached: Variant = _portrait_cache[path]
			if cached is Texture2D:
				return cached as Texture2D
			continue
		var tex: Texture2D = _load_cached_sprite(path)
		if tex != null:
			_portrait_cache[path] = tex
			return tex
	return null


func _populate_portrait_medallion(is_left: bool, unit: UnitInstance, class_col: Color) -> void:
	var medallion: PanelContainer = _left_portrait_medallion if is_left else _right_portrait_medallion
	var tex_rect: TextureRect = _left_portrait_texture if is_left else _right_portrait_texture
	var fallback_lbl: Label = _left_portrait_fallback if is_left else _right_portrait_fallback
	var style: StyleBoxFlat = _left_portrait_style if is_left else _right_portrait_style
	if medallion == null or tex_rect == null or fallback_lbl == null:
		return
	if style != null:
		style.border_color = class_col.lightened(0.10)
		style.bg_color = Color(class_col.r * 0.22 + 0.04, class_col.g * 0.22 + 0.05, class_col.b * 0.22 + 0.07, 0.96)
	var portrait_tex: Texture2D = _resolve_portrait_texture(unit.portrait_id if unit != null else "")
	if portrait_tex != null:
		tex_rect.texture = portrait_tex
		tex_rect.visible = true
		fallback_lbl.visible = false
		medallion.visible = true
		return
	tex_rect.texture = null
	tex_rect.visible = false
	fallback_lbl.visible = true
	var src: String = ""
	if unit != null:
		src = unit.display_name if unit.display_name != "" else unit.unit_id
	var initial: String = src.strip_edges().substr(0, 1).to_upper() if src.strip_edges() != "" else "?"
	fallback_lbl.text = initial
	fallback_lbl.add_theme_color_override("font_color", class_col.lightened(0.22))
	medallion.visible = true


func _update_side_weapon_hud(
	is_left: bool,
	weapon_id: String,
	triangle_val: int,
	is_effective: bool,
	registry: DataRegistry
) -> void:
	var icon_rect: TextureRect = _left_weapon_icon if is_left else _right_weapon_icon
	var w_lbl: Label = _left_weapon_label if is_left else _right_weapon_label
	var badge_lbl: Label = _left_badge_label if is_left else _right_badge_label

	var w_def: ItemDef = registry.get_item_def(weapon_id) if (registry != null and weapon_id != "") else null
	if w_def != null:
		icon_rect.texture = IconLibrary.get_item_icon(w_def)
		icon_rect.visible = icon_rect.texture != null
		w_lbl.text = w_def.name if w_def.name != "" else weapon_id
		w_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	elif weapon_id != "":
		icon_rect.texture = null
		icon_rect.visible = false
		w_lbl.text = weapon_id
		w_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	else:
		icon_rect.texture = null
		icon_rect.visible = false
		w_lbl.text = "Unarmed"
		w_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)

	var badge_parts: PackedStringArray = PackedStringArray()
	if triangle_val > 0:
		badge_parts.append("▲ ADV")
	elif triangle_val < 0:
		badge_parts.append("▼ DIS")
	if is_effective:
		badge_parts.append("★ EFF")

	if badge_parts.is_empty():
		badge_lbl.visible = false
		badge_lbl.text = ""
	else:
		badge_lbl.visible = true
		badge_lbl.text = " ".join(badge_parts)
		if is_effective:
			badge_lbl.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
		elif triangle_val > 0:
			badge_lbl.add_theme_color_override("font_color", COLOR_HP_EMERALD)
		else:
			badge_lbl.add_theme_color_override("font_color", COLOR_HP_CRIMSON)


func _refresh_side_strike_stats(
	is_left: bool,
	strike_event: Dictionary,
	weapon_def: ItemDef,
	registry: DataRegistry
) -> void:
	var stats_lbl: Label = _left_stats_label if is_left else _right_stats_label
	var hit_v: int = int(strike_event.get("hit_chance", -1))
	var crit_v: int = int(strike_event.get("crit_chance", -1))
	var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null
	var crit_mult: float = ruleset.crit_multiplier if ruleset != null and ruleset.crit_multiplier > 0.0 else 3.0

	var dmg_v: int = -1
	if strike_event.has("base_damage"):
		dmg_v = int(strike_event.get("base_damage", 0))
	elif bool(strike_event.get("hit", false)):
		var raw_d: int = int(strike_event.get("damage", 0))
		dmg_v = roundi(float(raw_d) / crit_mult) if bool(strike_event.get("crit", false)) else raw_d

	if hit_v >= 0:
		var hit_s: String = "%d%%" % hit_v
		var crit_s: String = "%d%%" % crit_v if crit_v >= 0 else "--"
		var dmg_s: String = "%d" % dmg_v if dmg_v >= 0 else "--"
		# Preserve prior DMG text if this strike missed and base_damage wasn't provided
		if dmg_v < 0 and stats_lbl.text.contains("DMG "):
			var parts: PackedStringArray = stats_lbl.text.split("•")
			if parts.size() >= 2:
				dmg_s = parts[1].strip_edges().trim_prefix("DMG ").strip_edges()
		stats_lbl.text = "HIT %s   •   DMG %s   •   CRIT %s" % [hit_s, dmg_s, crit_s]
		stats_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)

	if weapon_def != null:
		var w_lbl: Label = _left_weapon_label if is_left else _right_weapon_label
		var icon_rect: TextureRect = _left_weapon_icon if is_left else _right_weapon_icon
		w_lbl.text = weapon_def.name if weapon_def.name != "" else weapon_def.id
		icon_rect.texture = IconLibrary.get_item_icon(weapon_def)
		icon_rect.visible = icon_rect.texture != null


func _apply_hp_visual(is_left: bool, hp_value: float) -> void:
	var max_hp: int = _left_max_hp if is_left else _right_max_hp
	var clamped_hp: float = clampf(hp_value, 0.0, float(max_hp))
	if is_left:
		_left_hp_display = clamped_hp
	else:
		_right_hp_display = clamped_hp

	var bar: ProgressBar = _left_hp_bar if is_left else _right_hp_bar
	var fill: StyleBoxFlat = _left_hp_fill if is_left else _right_hp_fill
	var lbl: Label = _left_hp_value_label if is_left else _right_hp_value_label

	bar.min_value = 0.0
	bar.max_value = float(maxi(1, max_hp))
	bar.value = clamped_hp

	var ratio: float = clamped_hp / float(maxi(1, max_hp))
	var col: Color = _get_hp_bar_color(ratio)
	fill.bg_color = col

	var disp_int: int = clampi(roundi(clamped_hp), 0, max_hp)
	lbl.text = "%d / %d" % [disp_int, max_hp]
	if ratio <= 0.30:
		lbl.add_theme_color_override("font_color", Color("#fca5a5"))
	elif ratio <= 0.60:
		lbl.add_theme_color_override("font_color", Color("#fde68a"))
	else:
		lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)


static func _get_hp_bar_color(ratio: float) -> Color:
	if ratio > 0.60:
		return COLOR_HP_EMERALD
	if ratio > 0.30:
		return COLOR_HP_AMBER
	return COLOR_HP_CRIMSON


# ---------------------------------------------------------------------------
# UI Construction
# ---------------------------------------------------------------------------

func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	# Dimmed translucent backdrop scrim
	_scrim = ColorRect.new()
	_scrim.name = "Scrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.02, 0.03, 0.06, 0.72)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	# Full-screen painterly backdrop (only visible when map backdrop art resolves)
	_cinematic_backdrop = _CinematicBackdrop.new()
	_cinematic_backdrop.name = "CinematicBackdrop"
	_cinematic_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_backdrop.visible = false
	add_child(_cinematic_backdrop)

	_theatre = DuelTheatre.new()
	_theatre.name = "DuelTheatre"
	add_child(_theatre)

	var center: CenterContainer = CenterContainer.new()
	_center = center
	center.name = "TheatreCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	# Framed medieval-gold theatre panel (~800x460)
	_panel = PanelContainer.new()
	_panel.name = "CombatTheatrePanel"
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS

	var frame_box: StyleBoxFlat = StyleBoxFlat.new()
	frame_box.bg_color = Color("#111724")
	frame_box.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	frame_box.set_border_width_all(3)
	frame_box.set_corner_radius_all(6)
	frame_box.shadow_color = Color(0.0, 0.0, 0.0, 0.68)
	frame_box.shadow_size = 18
	frame_box.shadow_offset = Vector2(0.0, 6.0)
	frame_box.content_margin_left = 14.0
	frame_box.content_margin_right = 14.0
	frame_box.content_margin_top = 10.0
	frame_box.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", frame_box)
	center.add_child(_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 7)
	_panel.add_child(root_vbox)

	# 1. Top Theatre Header Bar
	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header_hbox)
	_header_row = header_hbox

	_left_terrain_pill = Label.new()
	_left_terrain_pill.text = "PLAINS"
	_left_terrain_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_terrain_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_left_terrain_pill.add_theme_font_size_override("font_size", 12)
	_left_terrain_pill.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	header_hbox.add_child(_left_terrain_pill)

	_header_title_label = Label.new()
	_header_title_label.text = "COMBAT DUEL  •  RNG 1"
	_header_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_title_label.add_theme_font_size_override("font_size", 13)
	_header_title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	header_hbox.add_child(_header_title_label)

	_right_terrain_pill = Label.new()
	_right_terrain_pill.text = "PLAINS"
	_right_terrain_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_terrain_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_right_terrain_pill.add_theme_font_size_override("font_size", 12)
	_right_terrain_pill.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	header_hbox.add_child(_right_terrain_pill)

	# 2. Dynamic Terrain Arena Stage (768x276)
	var stage_frame: PanelContainer = PanelContainer.new()
	var stage_border: StyleBoxFlat = StyleBoxFlat.new()
	stage_border.bg_color = Color("#0b0f17")
	stage_border.border_color = TacticalUiTheme.COLOR_BORDER_BRONZE
	stage_border.set_border_width_all(2)
	stage_border.set_corner_radius_all(3)
	stage_border.content_margin_left = 0.0
	stage_border.content_margin_right = 0.0
	stage_border.content_margin_top = 0.0
	stage_border.content_margin_bottom = 0.0
	stage_frame.add_theme_stylebox_override("panel", stage_border)
	root_vbox.add_child(stage_frame)
	_stage_frame = stage_frame

	_stage_clip = Control.new()
	_stage_clip.name = "ArenaStageClip"
	_stage_clip.custom_minimum_size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_stage_clip.clip_contents = true
	_stage_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_frame.add_child(_stage_clip)

	_stage_root = Control.new()
	_stage_root.name = "ArenaStageRoot"
	_stage_root.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_clip.add_child(_stage_root)

	# Blended map backdrop image inside stage (falls back to procedural _ArenaBackdrop)
	_stage_backdrop_tex = TextureRect.new()
	_stage_backdrop_tex.name = "StageBackdropTexture"
	_stage_backdrop_tex.position = Vector2.ZERO
	_stage_backdrop_tex.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_stage_backdrop_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_backdrop_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_stage_backdrop_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_stage_backdrop_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_backdrop_tex.visible = false
	_stage_root.add_child(_stage_backdrop_tex)

	_arena_backdrop = _ArenaBackdrop.new()
	_arena_backdrop.name = "ArenaBackdrop"
	_arena_backdrop.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_arena_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_arena_backdrop)

	# Fighter Pivots (anchored at bottom-center of sprite so idle breath & lunge feel grounded)
	_left_fighter_pivot = Control.new()
	_left_fighter_pivot.name = "LeftFighterPivot"
	_left_fighter_pivot.position = Vector2(LEFT_HOME_X, GROUND_Y)
	_left_fighter_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_left_fighter_pivot)

	_left_sprite = _create_fighter_sprite("LeftFighterSprite")
	_left_sprite.visible = false
	_left_fighter_pivot.add_child(_left_sprite)

	_left_rig = CombatantRig.new()
	_left_rig.name = "LeftCombatantRig"
	_left_rig.position = RIG_ORIGIN_OFFSET
	_left_rig.visible = false
	_left_fighter_pivot.add_child(_left_rig)

	_right_fighter_pivot = Control.new()
	_right_fighter_pivot.name = "RightFighterPivot"
	_right_fighter_pivot.position = Vector2(RIGHT_HOME_X, GROUND_Y)
	_right_fighter_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_right_fighter_pivot)

	_right_sprite = _create_fighter_sprite("RightFighterSprite")
	_right_sprite.visible = false
	_right_fighter_pivot.add_child(_right_sprite)

	_right_rig = CombatantRig.new()
	_right_rig.name = "RightCombatantRig"
	_right_rig.position = RIG_ORIGIN_OFFSET
	_right_rig.visible = false
	_right_fighter_pivot.add_child(_right_rig)

	# Custom-drawn VFX layer (slashes, arrows, axes, magic orbs, sparks, flashes)
	_vfx_layer = _StageVfxLayer.new()
	_vfx_layer.name = "StageVfxLayer"
	_vfx_layer.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_vfx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_vfx_layer)

	# Subtle cinematic vignette over stage (only shown when map backdrop art exists)
	_stage_vignette = _StageVignette.new()
	_stage_vignette.name = "StageVignette"
	_stage_vignette.position = Vector2.ZERO
	_stage_vignette.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_stage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_vignette.visible = false
	_stage_clip.add_child(_stage_vignette)

	# Floating damage/miss/heal/broken popups layer
	_popup_layer = Control.new()
	_popup_layer.name = "PopupLayer"
	_popup_layer.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_clip.add_child(_popup_layer)

	# Top-of-arena banners (Crit, Skill, Terrain)
	_build_stage_banners()

	# Opening versus nameplate intro & finishing beat overlays
	_build_versus_overlay()
	_build_outro_overlay()

	# 3. Bottom Duel HUD Strip (Left Unit Card | Divider | Right Unit Card)
	var hud_hbox: HBoxContainer = HBoxContainer.new()
	hud_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(hud_hbox)

	_left_card = _build_unit_hud_card(true)
	_theatre.cards = _left_card
	hud_hbox.add_child(_left_card)

	var vsep: VSeparator = VSeparator.new()
	hud_hbox.add_child(vsep)

	_right_card = _build_unit_hud_card(false)
	hud_hbox.add_child(_right_card)

	# 4. Inline Post-Duel XP & Level-Up Strip (hidden unless player unit gains XP)
	_build_xp_strip(root_vbox)

	# 5. Footer Hint
	_footer_hint_label = Label.new()
	_footer_hint_label.text = "Esc: Skip Animation"
	_footer_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_hint_label.add_theme_font_size_override("font_size", 11)
	_footer_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	root_vbox.add_child(_footer_hint_label)


func _create_fighter_sprite(node_name: String) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = node_name
	rect.position = Vector2(-SPRITE_SIZE * 0.5, -SPRITE_SIZE)
	rect.size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	rect.pivot_offset = Vector2(SPRITE_SIZE * 0.5, SPRITE_SIZE * 0.85)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _build_stage_banners() -> void:
	# Critical Hit Banner (dramatic gold ribbon across top of stage)
	_crit_banner = PanelContainer.new()
	_crit_banner.visible = false
	_crit_banner.position = Vector2(164.0, 14.0)
	_crit_banner.size = Vector2(440.0, 38.0)
	_crit_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crit_sb: StyleBoxFlat = StyleBoxFlat.new()
	crit_sb.bg_color = Color(0.18, 0.11, 0.02, 0.92)
	crit_sb.border_color = COLOR_XP_BRIGHT
	crit_sb.set_border_width_all(2)
	crit_sb.set_corner_radius_all(4)
	crit_sb.content_margin_left = 14.0
	crit_sb.content_margin_right = 14.0
	crit_sb.content_margin_top = 4.0
	crit_sb.content_margin_bottom = 4.0
	_crit_banner.add_theme_stylebox_override("panel", crit_sb)

	_crit_banner_label = Label.new()
	_crit_banner_label.text = "★  CRITICAL!  ★"
	_crit_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crit_banner_label.add_theme_font_size_override("font_size", 21)
	_crit_banner_label.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
	_crit_banner_label.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.0, 0.95))
	_crit_banner_label.add_theme_constant_override("outline_size", 4)
	_crit_banner.add_child(_crit_banner_label)
	_stage_clip.add_child(_crit_banner)

	# Skill Callout Ribbon
	_skill_banner = PanelContainer.new()
	_skill_banner.visible = false
	_skill_banner.position = Vector2(214.0, 18.0)
	_skill_banner.size = Vector2(340.0, 32.0)
	_skill_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skill_sb: StyleBoxFlat = StyleBoxFlat.new()
	skill_sb.bg_color = Color(0.08, 0.12, 0.20, 0.92)
	skill_sb.border_color = COLOR_SKILL_GOLD
	skill_sb.set_border_width_all(2)
	skill_sb.set_corner_radius_all(4)
	skill_sb.content_margin_left = 12.0
	skill_sb.content_margin_right = 12.0
	skill_sb.content_margin_top = 3.0
	skill_sb.content_margin_bottom = 3.0
	_skill_banner.add_theme_stylebox_override("panel", skill_sb)

	_skill_banner_label = Label.new()
	_skill_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_banner_label.add_theme_font_size_override("font_size", 15)
	_skill_banner_label.add_theme_color_override("font_color", COLOR_SKILL_GOLD)
	_skill_banner.add_child(_skill_banner_label)
	_stage_clip.add_child(_skill_banner)

	# Collateral Terrain Change Banner
	_terrain_banner = PanelContainer.new()
	_terrain_banner.visible = false
	_terrain_banner.position = Vector2(204.0, 56.0)
	_terrain_banner.size = Vector2(360.0, 30.0)
	_terrain_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var terr_sb: StyleBoxFlat = StyleBoxFlat.new()
	terr_sb.bg_color = Color(0.22, 0.09, 0.04, 0.92)
	terr_sb.border_color = COLOR_TERRAIN_EMBER
	terr_sb.set_border_width_all(2)
	terr_sb.set_corner_radius_all(4)
	terr_sb.content_margin_left = 12.0
	terr_sb.content_margin_right = 12.0
	terr_sb.content_margin_top = 2.0
	terr_sb.content_margin_bottom = 2.0
	_terrain_banner.add_theme_stylebox_override("panel", terr_sb)

	_terrain_banner_label = Label.new()
	_terrain_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_terrain_banner_label.add_theme_font_size_override("font_size", 14)
	_terrain_banner_label.add_theme_color_override("font_color", Color("#fed7aa"))
	_terrain_banner.add_child(_terrain_banner_label)
	_stage_clip.add_child(_terrain_banner)


func _create_versus_plate(is_left: bool) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = VERSUS_PLATE_SIZE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.09, 0.16, 0.93) if is_left else Color(0.16, 0.05, 0.05, 0.93)
	style.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0.0, 3.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "VBox"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if is_left else HORIZONTAL_ALIGNMENT_RIGHT

	var name_lbl: Label = Label.new()
	name_lbl.name = "NameLabel"
	name_lbl.text = "Fighter"
	name_lbl.horizontal_alignment = align
	name_lbl.add_theme_font_size_override("font_size", 21)
	name_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.96))
	name_lbl.add_theme_constant_override("outline_size", 4)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)

	var weapon_lbl: Label = Label.new()
	weapon_lbl.name = "WeaponLabel"
	weapon_lbl.text = "Unarmed"
	weapon_lbl.horizontal_alignment = align
	weapon_lbl.add_theme_font_size_override("font_size", 13)
	weapon_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	weapon_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.96))
	weapon_lbl.add_theme_constant_override("outline_size", 3)
	weapon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(weapon_lbl)

	return {
		"panel": panel,
		"style": style,
		"name_label": name_lbl,
		"weapon_label": weapon_lbl,
	}


func _build_versus_overlay() -> void:
	_versus_layer = Control.new()
	_versus_layer.name = "VersusIntroLayer"
	_versus_layer.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_versus_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_versus_layer.visible = false
	_stage_clip.add_child(_versus_layer)

	_versus_band = ColorRect.new()
	_versus_band.name = "VersusBand"
	_versus_band.position = Vector2(0.0, 88.0)
	_versus_band.size = Vector2(STAGE_WIDTH, 100.0)
	_versus_band.color = Color(0.02, 0.028, 0.05, 0.62)
	_versus_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_versus_layer.add_child(_versus_band)

	var left_info: Dictionary = _create_versus_plate(true)
	_versus_left_panel = left_info["panel"] as PanelContainer
	_versus_left_panel.name = "VersusLeftPlate"
	_versus_left_panel.position = VERSUS_LEFT_HOME
	_versus_left_panel.size = VERSUS_PLATE_SIZE
	_versus_layer.add_child(_versus_left_panel)
	_versus_left_style = left_info["style"] as StyleBoxFlat
	_versus_left_name_label = left_info["name_label"] as Label
	_versus_left_weapon_label = left_info["weapon_label"] as Label

	var right_info: Dictionary = _create_versus_plate(false)
	_versus_right_panel = right_info["panel"] as PanelContainer
	_versus_right_panel.name = "VersusRightPlate"
	_versus_right_panel.position = VERSUS_RIGHT_HOME
	_versus_right_panel.size = VERSUS_PLATE_SIZE
	_versus_layer.add_child(_versus_right_panel)
	_versus_right_style = right_info["style"] as StyleBoxFlat
	_versus_right_name_label = right_info["name_label"] as Label
	_versus_right_weapon_label = right_info["weapon_label"] as Label

	_versus_vs_label = Label.new()
	_versus_vs_label.name = "VersusLabel"
	_versus_vs_label.text = "VS"
	_versus_vs_label.position = VERSUS_VS_HOME
	_versus_vs_label.size = Vector2(120.0, 64.0)
	_versus_vs_label.pivot_offset = Vector2(60.0, 32.0)
	_versus_vs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_versus_vs_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_versus_vs_label.add_theme_font_size_override("font_size", 44)
	_versus_vs_label.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
	_versus_vs_label.add_theme_color_override("font_outline_color", Color(0.07, 0.03, 0.01, 0.98))
	_versus_vs_label.add_theme_constant_override("outline_size", 9)
	_versus_vs_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_versus_layer.add_child(_versus_vs_label)


func _build_outro_overlay() -> void:
	_outro_layer = Control.new()
	_outro_layer.name = "FinishingBeatLayer"
	_outro_layer.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_outro_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outro_layer.visible = false
	_stage_clip.add_child(_outro_layer)

	_outro_dim = ColorRect.new()
	_outro_dim.name = "OutroDim"
	_outro_dim.position = Vector2.ZERO
	_outro_dim.size = Vector2(STAGE_WIDTH, STAGE_HEIGHT)
	_outro_dim.color = Color(0.02, 0.025, 0.04, 0.50)
	_outro_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outro_layer.add_child(_outro_dim)

	_outro_label = Label.new()
	_outro_label.name = "OutroLabel"
	_outro_label.text = ""
	_outro_label.position = Vector2(0.0, 78.0)
	_outro_label.size = Vector2(STAGE_WIDTH, 76.0)
	_outro_label.pivot_offset = Vector2(STAGE_WIDTH * 0.5, 38.0)
	_outro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outro_label.add_theme_font_size_override("font_size", 36)
	_outro_label.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
	_outro_label.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.01, 0.98))
	_outro_label.add_theme_constant_override("outline_size", 9)
	_outro_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outro_layer.add_child(_outro_label)


func _build_unit_hud_card(is_left: bool) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = Color("#161d2b")
	card_sb.border_color = Color("#4a3f28")
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(4)
	card_sb.content_margin_left = 10.0
	card_sb.content_margin_right = 10.0
	card_sb.content_margin_top = 7.0
	card_sb.content_margin_bottom = 7.0
	card.add_theme_stylebox_override("panel", card_sb)

	var outer_hbox: HBoxContainer = HBoxContainer.new()
	outer_hbox.add_theme_constant_override("separation", 8)
	card.add_child(outer_hbox)

	var faction_bar: ColorRect = ColorRect.new()
	faction_bar.custom_minimum_size = Vector2(4.0, 0.0)
	faction_bar.color = TacticalUiTheme.COLOR_PLAYER_BLUE if is_left else TacticalUiTheme.COLOR_ENEMY_CRIMSON

	var body_vbox: VBoxContainer = VBoxContainer.new()
	body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vbox.add_theme_constant_override("separation", 4)

	# Portrait medallion (portrait art with class-tinted monogram fallback)
	var portrait_medallion: PanelContainer = PanelContainer.new()
	portrait_medallion.name = "LeftPortraitMedallion" if is_left else "RightPortraitMedallion"
	portrait_medallion.custom_minimum_size = Vector2(44.0, 44.0)
	portrait_medallion.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait_medallion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var medallion_style: StyleBoxFlat = StyleBoxFlat.new()
	medallion_style.bg_color = Color("#1d2638")
	medallion_style.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	medallion_style.set_border_width_all(2)
	medallion_style.set_corner_radius_all(22)
	medallion_style.content_margin_left = 2.0
	medallion_style.content_margin_right = 2.0
	medallion_style.content_margin_top = 2.0
	medallion_style.content_margin_bottom = 2.0
	portrait_medallion.add_theme_stylebox_override("panel", medallion_style)

	var portrait_holder: Control = Control.new()
	portrait_holder.custom_minimum_size = Vector2(40.0, 40.0)
	portrait_holder.clip_contents = true
	portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_medallion.add_child(portrait_holder)

	var portrait_tex_rect: TextureRect = TextureRect.new()
	portrait_tex_rect.name = "PortraitTexture"
	portrait_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_tex_rect.visible = false
	portrait_holder.add_child(portrait_tex_rect)

	var portrait_fallback_lbl: Label = Label.new()
	portrait_fallback_lbl.name = "PortraitMonogram"
	portrait_fallback_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_fallback_lbl.add_theme_font_size_override("font_size", 19)
	portrait_fallback_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	portrait_fallback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_fallback_lbl.text = "?"
	portrait_holder.add_child(portrait_fallback_lbl)

	if is_left:
		_left_portrait_medallion = portrait_medallion
		_left_portrait_texture = portrait_tex_rect
		_left_portrait_fallback = portrait_fallback_lbl
		_left_portrait_style = medallion_style
	else:
		_right_portrait_medallion = portrait_medallion
		_right_portrait_texture = portrait_tex_rect
		_right_portrait_fallback = portrait_fallback_lbl
		_right_portrait_style = medallion_style

	if is_left:
		outer_hbox.add_child(faction_bar)
		outer_hbox.add_child(portrait_medallion)
		outer_hbox.add_child(body_vbox)
	else:
		outer_hbox.add_child(body_vbox)
		outer_hbox.add_child(portrait_medallion)
		outer_hbox.add_child(faction_bar)

	# Row 1: Name + Class color trim swatch + Class
	var identity_row: HBoxContainer = HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 6)
	body_vbox.add_child(identity_row)

	var name_lbl: Label = Label.new()
	name_lbl.text = "Fighter"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	identity_row.add_child(name_lbl)

	var class_swatch: ColorRect = ColorRect.new()
	class_swatch.custom_minimum_size = Vector2(6.0, 12.0)
	class_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	class_swatch.color = TacticalUiTheme.COLOR_BORDER_GOLD
	class_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_row.add_child(class_swatch)

	var class_lbl: Label = Label.new()
	class_lbl.text = "Class"
	class_lbl.add_theme_font_size_override("font_size", 12)
	class_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	identity_row.add_child(class_lbl)

	# Row 2: Weapon Icon + Weapon Name + Triangle/Effective badge
	var weapon_row: HBoxContainer = HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 6)
	body_vbox.add_child(weapon_row)

	var weapon_icon: TextureRect = TextureRect.new()
	weapon_icon.custom_minimum_size = Vector2(22.0, 22.0)
	weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	weapon_row.add_child(weapon_icon)

	var weapon_lbl: Label = Label.new()
	weapon_lbl.text = "Iron Sword"
	weapon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_lbl.add_theme_font_size_override("font_size", 13)
	weapon_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	weapon_row.add_child(weapon_lbl)

	var badge_lbl: Label = Label.new()
	badge_lbl.visible = false
	badge_lbl.add_theme_font_size_override("font_size", 11)
	weapon_row.add_child(badge_lbl)

	# Row 3: HP Bar (Strictly Emerald/Amber/Crimson — NEVER Blue!) + Large Numeric HP
	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	body_vbox.add_child(hp_row)

	var hp_tag: Label = Label.new()
	hp_tag.text = "HP"
	hp_tag.add_theme_font_size_override("font_size", 12)
	hp_tag.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	hp_row.add_child(hp_tag)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bar.custom_minimum_size = Vector2(0.0, 14.0)
	hp_bar.show_percentage = false

	var hp_bg: StyleBoxFlat = StyleBoxFlat.new()
	hp_bg.bg_color = Color("#0a0e16")
	hp_bg.border_color = Color("#4d4129")
	hp_bg.set_border_width_all(1)
	hp_bg.set_corner_radius_all(3)
	hp_bar.add_theme_stylebox_override("background", hp_bg)

	var hp_fill: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill.bg_color = COLOR_HP_EMERALD
	hp_fill.set_corner_radius_all(2)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	hp_row.add_child(hp_bar)

	var hp_val_lbl: Label = Label.new()
	hp_val_lbl.text = "20 / 20"
	hp_val_lbl.custom_minimum_size = Vector2(72.0, 0.0)
	hp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_val_lbl.add_theme_font_size_override("font_size", 17)
	hp_val_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	hp_row.add_child(hp_val_lbl)

	# Row 4: Compact HIT / DMG / CRIT strip
	var stats_lbl: Label = Label.new()
	stats_lbl.text = "HIT --   •   DMG --   •   CRIT --"
	stats_lbl.add_theme_font_size_override("font_size", 12)
	stats_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	body_vbox.add_child(stats_lbl)

	if is_left:
		_left_faction_bar = faction_bar
		_left_class_swatch = class_swatch
		_left_name_label = name_lbl
		_left_class_label = class_lbl
		_left_weapon_icon = weapon_icon
		_left_weapon_label = weapon_lbl
		_left_badge_label = badge_lbl
		_left_hp_bar = hp_bar
		_left_hp_fill = hp_fill
		_left_hp_value_label = hp_val_lbl
		_left_stats_label = stats_lbl
	else:
		_right_faction_bar = faction_bar
		_right_class_swatch = class_swatch
		_right_name_label = name_lbl
		_right_class_label = class_lbl
		_right_weapon_icon = weapon_icon
		_right_weapon_label = weapon_lbl
		_right_badge_label = badge_lbl
		_right_hp_bar = hp_bar
		_right_hp_fill = hp_fill
		_right_hp_value_label = hp_val_lbl
		_right_stats_label = stats_lbl

	return card


func _build_xp_strip(parent_vbox: VBoxContainer) -> void:
	_xp_panel = PanelContainer.new()
	_xp_panel.visible = false
	var xp_sb: StyleBoxFlat = StyleBoxFlat.new()
	xp_sb.bg_color = Color("#181e2c")
	xp_sb.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	xp_sb.set_border_width_all(1)
	xp_sb.set_corner_radius_all(4)
	xp_sb.content_margin_left = 12.0
	xp_sb.content_margin_right = 12.0
	xp_sb.content_margin_top = 6.0
	xp_sb.content_margin_bottom = 6.0
	_xp_panel.add_theme_stylebox_override("panel", xp_sb)
	parent_vbox.add_child(_xp_panel)

	var xp_vbox: VBoxContainer = VBoxContainer.new()
	xp_vbox.add_theme_constant_override("separation", 5)
	_xp_panel.add_child(xp_vbox)

	var xp_row: HBoxContainer = HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 10)
	xp_vbox.add_child(xp_row)

	_xp_header_label = Label.new()
	_xp_header_label.text = "Lv 1  •  +35 XP"
	_xp_header_label.add_theme_font_size_override("font_size", 13)
	_xp_header_label.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
	xp_row.add_child(_xp_header_label)

	_xp_bar = ProgressBar.new()
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_xp_bar.show_percentage = false

	var xp_bg: StyleBoxFlat = StyleBoxFlat.new()
	xp_bg.bg_color = Color("#0b0f18")
	xp_bg.border_color = Color("#6e5723")
	xp_bg.set_border_width_all(1)
	xp_bg.set_corner_radius_all(3)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)

	var xp_fill: StyleBoxFlat = StyleBoxFlat.new()
	xp_fill.bg_color = COLOR_XP_GOLD
	xp_fill.set_corner_radius_all(2)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xp_row.add_child(_xp_bar)

	_xp_value_label = Label.new()
	_xp_value_label.text = "0 / 100"
	_xp_value_label.custom_minimum_size = Vector2(64.0, 0.0)
	_xp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_xp_value_label.add_theme_font_size_override("font_size", 13)
	_xp_value_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	xp_row.add_child(_xp_value_label)

	_level_up_row = VBoxContainer.new()
	_level_up_row.visible = false
	_level_up_row.add_theme_constant_override("separation", 4)
	xp_vbox.add_child(_level_up_row)

	_level_up_badge_label = Label.new()
	_level_up_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_up_badge_label.add_theme_font_size_override("font_size", 14)
	_level_up_badge_label.add_theme_color_override("font_color", COLOR_XP_BRIGHT)
	_level_up_row.add_child(_level_up_badge_label)

	_level_up_chips_flow = HFlowContainer.new()
	_level_up_chips_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_level_up_chips_flow.add_theme_constant_override("h_separation", 6)
	_level_up_chips_flow.add_theme_constant_override("v_separation", 4)
	_level_up_row.add_child(_level_up_chips_flow)


# ---------------------------------------------------------------------------
# Popups, Banners & Async Timing Helpers
# ---------------------------------------------------------------------------

func _spawn_popup(text: String, origin: Vector2, color: Color, font_size: int = 24) -> void:
	if _popup_layer == null or not is_inside_tree():
		return
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(200.0, 32.0)
	lbl.position = Vector2(origin.x - 100.0, origin.y - 16.0)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10, 0.96))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.add_child(lbl)

	var rise_dur: float = 0.68 / _speed_scale
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 44.0, rise_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, rise_dur * 0.45).set_delay(rise_dur * 0.55)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _clear_popups() -> void:
	if _popup_layer == null:
		return
	for child: Node in _popup_layer.get_children():
		child.queue_free()


func _show_crit_banner(text: String) -> void:
	if _crit_banner == null or _crit_banner_label == null:
		return
	_crit_banner_label.text = text
	_crit_banner.visible = true


func _hide_crit_banner() -> void:
	if _crit_banner != null:
		_crit_banner.visible = false


func _show_skill_banner(text: String, is_cyan: bool) -> void:
	if _skill_banner == null or _skill_banner_label == null:
		return
	var col: Color = COLOR_SKILL_CYAN if is_cyan else COLOR_SKILL_GOLD
	_skill_banner_label.text = text
	_skill_banner_label.add_theme_color_override("font_color", col)
	var sb: StyleBoxFlat = _skill_banner.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = col
	_skill_banner.visible = true


func _hide_skill_banner() -> void:
	if _skill_banner != null:
		_skill_banner.visible = false


func _flash_skill_banner(text: String, is_cyan: bool, duration: float) -> void:
	if _skip_requested:
		return
	_show_skill_banner(text, is_cyan)
	await _wait_seconds(duration)
	_hide_skill_banner()


func _show_terrain_banner(text: String, is_fire: bool) -> void:
	if _terrain_banner == null or _terrain_banner_label == null:
		return
	_terrain_banner_label.text = text
	_terrain_banner_label.add_theme_color_override("font_color", Color("#fed7aa") if is_fire else Color("#fde68a"))
	var sb: StyleBoxFlat = _terrain_banner.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = COLOR_TERRAIN_EMBER if is_fire else TacticalUiTheme.COLOR_ACCENT_GOLD
	_terrain_banner.visible = true


func _hide_terrain_banner() -> void:
	if _terrain_banner != null:
		_terrain_banner.visible = false


func _hide_all_banners() -> void:
	_hide_crit_banner()
	_hide_skill_banner()
	_hide_terrain_banner()


func _trigger_stage_shake(intensity: float, duration: float) -> void:
	if _skip_requested:
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(0.05, duration / _speed_scale)
	_shake_time_remaining = _shake_duration


func _wait_seconds(seconds: float) -> void:
	if _skip_requested or seconds <= 0.0 or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var target: float = seconds / _speed_scale
	var elapsed: float = 0.0
	while elapsed < target and not _skip_requested and is_inside_tree():
		await tree.process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()


func _animate_duration(seconds: float, step_fn: Callable) -> void:
	if not is_inside_tree():
		return
	if _skip_requested or seconds <= 0.0:
		step_fn.call(1.0)
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		step_fn.call(1.0)
		return

	var target: float = seconds / _speed_scale
	var elapsed: float = 0.0
	while elapsed < target and not _skip_requested and is_inside_tree():
		var t: float = clampf(elapsed / target, 0.0, 1.0)
		step_fn.call(t)
		await tree.process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()

	if is_inside_tree():
		step_fn.call(1.0)


func _set_side_busy(is_left: bool, busy: bool) -> void:
	if is_left:
		_left_busy = busy
	else:
		_right_busy = busy


func _set_side_offset(is_left: bool, offset: Vector2) -> void:
	if is_left:
		_left_base_offset = offset
		if _left_fighter_pivot != null:
			_left_fighter_pivot.position = Vector2(LEFT_HOME_X + offset.x, GROUND_Y + offset.y)
	else:
		_right_base_offset = offset
		if _right_fighter_pivot != null:
			_right_fighter_pivot.position = Vector2(RIGHT_HOME_X + offset.x, GROUND_Y + offset.y)


# ---------------------------------------------------------------------------
# Sprite Lookup (Mirrors UnitView convention without importing src/view/)
# ---------------------------------------------------------------------------

static func _resolve_unit_sprite(unit: UnitInstance, registry: DataRegistry) -> Dictionary:
	# Appearance contract: class-change aware resolution.
	# If active class differs from character's starting class, prefer active class sprite;
	# otherwise prefer the character's unique unit sprite, then active class sprite, then monogram.
	var ordered_candidates: Array[String] = []
	var class_candidates: Array[String] = []
	if registry != null and unit.active_class_id != "":
		var cdef: ClassDef = registry.get_class_def(unit.active_class_id)
		if cdef != null and cdef.sprite_id != "":
			class_candidates.append(cdef.sprite_id)
		var class_alias: String = "class_%s" % unit.active_class_id
		if not class_candidates.has(class_alias):
			class_candidates.append(class_alias)

	var char_starting_class: String = ""
	if registry != null and unit.character_id != "":
		var chardef: CharacterDef = registry.get_character_def(unit.character_id)
		if chardef != null:
			char_starting_class = chardef.starting_class_id
	var class_changed: bool = (
		unit.active_class_id != ""
		and char_starting_class != ""
		and unit.active_class_id != char_starting_class
	)

	if class_changed:
		for cid: String in class_candidates:
			if not ordered_candidates.has(cid):
				ordered_candidates.append(cid)
		if unit.sprite_id != "" and not ordered_candidates.has(unit.sprite_id):
			ordered_candidates.append(unit.sprite_id)
	else:
		if unit.sprite_id != "":
			ordered_candidates.append(unit.sprite_id)
		for cid2: String in class_candidates:
			if not ordered_candidates.has(cid2):
				ordered_candidates.append(cid2)
	if unit.active_class_id != "" and not ordered_candidates.has(unit.active_class_id):
		ordered_candidates.append(unit.active_class_id)

	var mod_dirs: Array[String] = _collect_mod_pack_dirs(registry)

	for cid3: String in ordered_candidates:
		var res_path: String = "res://assets/sprites/%s.png" % cid3
		var res_tex: Texture2D = _load_cached_sprite(res_path)
		if res_tex != null:
			return { "texture": res_tex, "is_real": true, "sprite_id": cid3, "class_changed": class_changed }

		for mod_dir: String in mod_dirs:
			var mod_path: String = "%s/assets/sprites/%s.png" % [mod_dir, cid3]
			var mod_tex: Texture2D = _load_cached_sprite(mod_path)
			if mod_tex != null:
				return { "texture": mod_tex, "is_real": true, "sprite_id": cid3, "class_changed": class_changed }

	# Fallback monogram emblem (never horizontally flipped)
	var src: String = unit.display_name if unit.display_name != "" else unit.active_class_id
	var initial: String = src.substr(0, 1).to_upper() if src != "" else "?"
	if not GLYPHS_5X7.has(initial):
		initial = "?"
	var key: String = "__mono:%s:%s" % [unit.faction, initial]
	if _sprite_cache.has(key):
		return { "texture": _sprite_cache[key] as Texture2D, "is_real": false, "sprite_id": "", "class_changed": class_changed }
	var mono_tex: ImageTexture = _build_fallback_monogram(unit.faction, initial)
	_sprite_cache[key] = mono_tex
	return { "texture": mono_tex, "is_real": false, "sprite_id": "", "class_changed": class_changed }


static func _load_cached_sprite(path: String) -> Texture2D:
	if _sprite_cache.has(path):
		var cached: Variant = _sprite_cache[path]
		if cached is Texture2D:
			return cached as Texture2D
		return null

	var tex: Texture2D = null
	if path.begins_with("res://"):
		tex = TacticalUiTheme.load_ui_texture(path)
	elif FileAccess.file_exists(path):
		var abs_path: String = ProjectSettings.globalize_path(path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)

	if tex != null:
		_sprite_cache[path] = tex
	return tex


static func _collect_mod_pack_dirs(registry: DataRegistry) -> Array[String]:
	var dirs: Array[String] = []
	if registry != null:
		var manifests: Array[ManifestDef] = registry.get_manifests()
		for i: int in range(manifests.size() - 1, -1, -1):
			var pdir: String = manifests[i].pack_dir
			if pdir != "" and pdir != DataRegistry.BASE_PACK_DIR and not dirs.has(pdir):
				dirs.append(pdir)

	if DirAccess.dir_exists_absolute(DataRegistry.USER_MODS_DIR):
		var dir: DirAccess = DirAccess.open(DataRegistry.USER_MODS_DIR)
		if dir != null:
			var subdirs: Array[String] = []
			dir.list_dir_begin()
			var entry: String = dir.get_next()
			while entry != "":
				if dir.current_is_dir() and not entry.begins_with("."):
					subdirs.append(DataRegistry.USER_MODS_DIR + "/" + entry)
				entry = dir.get_next()
			dir.list_dir_end()
			subdirs.sort()
			for sub: String in subdirs:
				if not dirs.has(sub):
					dirs.append(sub)
	return dirs


static func _build_fallback_monogram(faction: String, initial: String) -> ImageTexture:
	var sz: int = FALLBACK_MONOGRAM_SIZE
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var base_col: Color = _get_faction_accent_color(faction)
	var dark_col: Color = base_col.darkened(0.45)
	var rim_col: Color = TacticalUiTheme.COLOR_BORDER_GOLD
	var center: Vector2 = Vector2(float(sz) * 0.5, float(sz) * 0.54)
	var outer_r: float = float(sz) * 0.38
	var inner_r: float = float(sz) * 0.33

	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(float(x), float(y)).distance_to(center)
			if d <= inner_r:
				var grad: float = clampf(float(y) / float(sz), 0.0, 1.0)
				img.set_pixel(x, y, base_col.lerp(dark_col, grad))
			elif d <= outer_r:
				img.set_pixel(x, y, rim_col)

	var glyph: Array = GLYPHS_5X7.get(initial, GLYPHS_5X7["?"]) as Array
	var scale_px: int = 8
	var gw: int = 5 * scale_px
	var gh: int = 7 * scale_px
	var gx0: int = int(center.x) - gw / 2
	var gy0: int = int(center.y) - gh / 2
	for row_idx: int in range(glyph.size()):
		var row_str: String = String(glyph[row_idx])
		for col_idx: int in range(row_str.length()):
			if row_str.substr(col_idx, 1) == "1":
				for dy: int in range(scale_px):
					for dx: int in range(scale_px):
						var px: int = gx0 + col_idx * scale_px + dx
						var py: int = gy0 + row_idx * scale_px + dy
						if px >= 0 and px < sz and py >= 0 and py < sz:
							img.set_pixel(px, py, TacticalUiTheme.COLOR_TEXT_BRIGHT)

	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# Pure Utility Helpers
# ---------------------------------------------------------------------------

static func _get_faction_accent_color(faction: String) -> Color:
	match faction:
		"player":
			return TacticalUiTheme.COLOR_PLAYER_BLUE
		"enemy":
			return TacticalUiTheme.COLOR_ENEMY_CRIMSON
		"ally":
			return TacticalUiTheme.COLOR_ALLY_GREEN
		_:
			return Color("#94a3b8")


static func _play_sfx(sfx: SfxBank, sfx_id: String, jitter: float = 0.04) -> void:
	if sfx != null and sfx.has_sfx(sfx_id):
		sfx.play(sfx_id, jitter)


static func _play_sfx_fallback(sfx: SfxBank, sfx_ids: Array[String], jitter: float = 0.04) -> void:
	if sfx == null:
		return
	for sfx_id: String in sfx_ids:
		if sfx.has_sfx(sfx_id):
			sfx.play(sfx_id, jitter)
			return


static func _is_magical_weapon(weapon_def: ItemDef) -> bool:
	if weapon_def == null:
		return false
	return weapon_def.damage_type == "magical" or weapon_def.weapon_category == "tome"


func _is_ranged_strike(weapon_def: ItemDef, is_magical: bool) -> bool:
	if _combat_distance >= 2 or is_magical:
		return true
	if weapon_def != null:
		if weapon_def.weapon_category == "bow" or weapon_def.min_range > 1:
			return true
	return false


static func _resolve_projectile_style(weapon_id: String, weapon_def: ItemDef, is_magical: bool) -> String:
	if is_magical:
		return "tome"
	if weapon_def != null:
		if weapon_def.weapon_category == "axe":
			return "axe"
		if weapon_def.weapon_category == "lance":
			return "lance"
		if weapon_def.weapon_category == "bow":
			return "bow"
	var lower: String = weapon_id.to_lower()
	if lower.contains("tome") or lower.contains("fire") or lower.contains("dark"):
		return "tome"
	if lower.contains("axe"):
		return "axe"
	if lower.contains("javelin") or lower.contains("lance") or lower.contains("spear"):
		return "lance"
	return "bow"


static func _get_magic_color(weapon_id: String) -> Color:
	var lower: String = weapon_id.to_lower()
	if lower.contains("dark") or lower.contains("shadow") or lower.contains("flux"):
		return Color("#c084fc")
	if lower.contains("ice") or lower.contains("wind") or lower.contains("frost") or lower.contains("light"):
		return Color("#38bdf8")
	return Color("#fb923c")


static func _get_impact_burst_color(vfx_hint: String, did_crit: bool) -> Color:
	if did_crit:
		return COLOR_XP_BRIGHT
	var lower: String = vfx_hint.to_lower()
	if lower.contains("dark") or lower.contains("shadow") or lower.contains("flux"):
		return Color("#c084fc")
	if lower.contains("fire") or lower.contains("tome"):
		return Color("#fb923c")
	return Color("#f8fafc")


static func _resolve_skill_name(skill_id: String, registry: DataRegistry) -> String:
	if registry != null and skill_id != "":
		var sdef: SkillDef = registry.get_skill_def(skill_id)
		if sdef != null and sdef.name != "":
			return sdef.name
	if skill_id != "":
		return skill_id.replace("_", " ").capitalize()
	return "Skill"


static func _format_terrain_pill(terrain_id: String, registry: DataRegistry) -> String:
	if registry != null and terrain_id != "":
		var tdef: TerrainDef = registry.get_terrain(terrain_id)
		if tdef != null and tdef.name != "":
			var bonus: String = ""
			if tdef.def > 0 or tdef.avoid > 0:
				bonus = " (DEF+%d AVO+%d)" % [tdef.def, tdef.avoid]
			return "%s%s" % [tdef.name.to_upper(), bonus]
	if terrain_id != "":
		return terrain_id.replace("_", " ").to_upper()
	return "PLAINS"


static func _format_terrain_change_banner(old_tid: String, new_tid: String, registry: DataRegistry) -> String:
	if new_tid == "burning_forest":
		return "FOREST IGNITED!"
	if new_tid == "scorched_earth":
		return "GROUND SCORCHED!"
	if new_tid == "rubble":
		if old_tid == "fort":
			return "FORT CRUMBLED TO RUBBLE!"
		return "TERRAIN SHATTERED!"
	var new_name: String = new_tid.replace("_", " ").to_upper()
	if registry != null:
		var tdef: TerrainDef = registry.get_terrain(new_tid)
		if tdef != null and tdef.name != "":
			new_name = tdef.name.to_upper()
	return "TERRAIN SHIFTED: %s!" % new_name


static func _extract_event_tile_pos(event: Dictionary) -> Vector2i:
	var raw_pos: Variant = event.get("pos", event.get("tile", null))
	if raw_pos is Vector2i:
		return raw_pos as Vector2i
	if raw_pos is Array and (raw_pos as Array).size() >= 2:
		var arr: Array = raw_pos as Array
		return Vector2i(int(arr[0]), int(arr[1]))
	if raw_pos is Dictionary:
		var d: Dictionary = raw_pos as Dictionary
		return Vector2i(int(d.get("x", -1)), int(d.get("y", -1)))
	if event.has("x") and event.has("y"):
		return Vector2i(int(event.get("x", -1)), int(event.get("y", -1)))
	return Vector2i(-999, -999)


static func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv


static func _ease_in_out_quad(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	if c < 0.5:
		return 2.0 * c * c
	var m: float = -2.0 * c + 2.0
	return 1.0 - (m * m) * 0.5


# ===========================================================================
# Inner Class: Layered 2D Side-View Terrain Arena Backdrop
# ===========================================================================

class _ArenaBackdrop extends Control:
	var left_terrain_id: String = "plains"
	var right_terrain_id: String = "plains"
	var left_fallback_color: Color = Color("#5f8a42")
	var right_fallback_color: Color = Color("#5f8a42")

	var _time: float = 0.0
	var _left_shadow_x: float = LEFT_HOME_X
	var _right_shadow_x: float = RIGHT_HOME_X
	var _left_shadow_lift: float = 0.0
	var _right_shadow_lift: float = 0.0
	var _left_alive: bool = true
	var _right_alive: bool = true

	var _pulse_left: bool = false
	var _pulse_right: bool = false
	var _pulse_color: Color = Color("#f97316")
	var _pulse_alpha: float = 0.0


	func configure_terrains(l_tid: String, r_tid: String, registry: DataRegistry) -> void:
		left_terrain_id = l_tid if l_tid != "" else "plains"
		right_terrain_id = r_tid if r_tid != "" else "plains"
		left_fallback_color = _lookup_terrain_color(left_terrain_id, registry)
		right_fallback_color = _lookup_terrain_color(right_terrain_id, registry)
		queue_redraw()


	func set_side_terrain(is_left: bool, tid: String, registry: DataRegistry) -> void:
		var clean_tid: String = tid if tid != "" else "plains"
		if is_left:
			left_terrain_id = clean_tid
			left_fallback_color = _lookup_terrain_color(clean_tid, registry)
		else:
			right_terrain_id = clean_tid
			right_fallback_color = _lookup_terrain_color(clean_tid, registry)
		queue_redraw()


	func set_platform_pulse(l_on: bool, r_on: bool, col: Color, alpha: float) -> void:
		_pulse_left = l_on
		_pulse_right = r_on
		_pulse_color = col
		_pulse_alpha = clampf(alpha, 0.0, 1.0)
		queue_redraw()


	func step_ambient(
		delta: float,
		left_x: float,
		right_x: float,
		left_lift: float,
		right_lift: float,
		left_alive: bool,
		right_alive: bool
	) -> void:
		_time += delta
		_left_shadow_x = left_x
		_right_shadow_x = right_x
		_left_shadow_lift = left_lift
		_right_shadow_lift = right_lift
		_left_alive = left_alive
		_right_alive = right_alive
		queue_redraw()


	func _lookup_terrain_color(tid: String, registry: DataRegistry) -> Color:
		if registry != null:
			var tdef: TerrainDef = registry.get_terrain(tid)
			if tdef != null:
				return tdef.get_color()
		return Color("#5f8a42")


	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return

		var has_fire: bool = (
			left_terrain_id == "burning_forest"
			or right_terrain_id == "burning_forest"
			or left_terrain_id == "scorched_earth"
			or right_terrain_id == "scorched_earth"
		)
		var has_desert: bool = (left_terrain_id == "desert" or right_terrain_id == "desert")
		var has_fort: bool = (
			left_terrain_id == "fort"
			or right_terrain_id == "fort"
			or left_terrain_id == "cracked_wall"
			or right_terrain_id == "cracked_wall"
		)
		var has_mountain: bool = (left_terrain_id == "mountain" or right_terrain_id == "mountain")

		# 1. Layered Sky Gradient
		var sky_top: Color = Color("#183254")
		var sky_mid: Color = Color("#3f6f9c")
		var sky_low: Color = Color("#9dc3db")
		if has_fire:
			sky_top = Color("#240e0e")
			sky_mid = Color("#6e2614")
			sky_low = Color("#c85c22")
		elif has_desert:
			sky_top = Color("#284f7d")
			sky_mid = Color("#7ea8c4")
			sky_low = Color("#e8c88d")
		elif has_fort:
			sky_top = Color("#18243b")
			sky_mid = Color("#3a5275")
			sky_low = Color("#879eb8")
		elif has_mountain:
			sky_top = Color("#182d4c")
			sky_mid = Color("#4a729c")
			sky_low = Color("#a8c7e0")

		_draw_vertical_gradient(Rect2(0.0, 0.0, w, HORIZON_Y * 0.56), sky_top, sky_mid)
		_draw_vertical_gradient(Rect2(0.0, HORIZON_Y * 0.56, w, HORIZON_Y * 0.48), sky_mid, sky_low)

		# Subtle sun / glow orb near horizon
		var sun_col: Color = Color(1.0, 0.58, 0.22, 0.28) if has_fire else Color(1.0, 0.94, 0.78, 0.22)
		draw_circle(Vector2(w * 0.50, HORIZON_Y - 38.0), 54.0, sun_col)
		draw_circle(Vector2(w * 0.50, HORIZON_Y - 38.0), 28.0, Color(sun_col.r, sun_col.g, sun_col.b, sun_col.a * 1.4))

		# 2. Distant Horizon Silhouettes (mountains, hills, citadel towers)
		_draw_distant_horizon(w, has_fire, has_desert, has_fort, has_mountain)

		# 3. Left & Right Midground Scenic Props (trees, battlements, crags, embers)
		_draw_side_backdrop_props(true, left_terrain_id, w)
		_draw_side_backdrop_props(false, right_terrain_id, w)

		# 4. Left & Right Ground Platforms (split cleanly at center with atmospheric seam)
		var half_w: float = w * 0.5
		_draw_ground_platform(Rect2(0.0, HORIZON_Y, half_w + 4.0, h - HORIZON_Y), left_terrain_id, left_fallback_color, true)
		_draw_ground_platform(Rect2(half_w - 4.0, HORIZON_Y, half_w + 4.0, h - HORIZON_Y), right_terrain_id, right_fallback_color, false)

		# Soft center blend seam so differing terrains transition naturally
		if left_terrain_id != right_terrain_id:
			var seam_col: Color = Color(0.08, 0.09, 0.12, 0.24)
			draw_rect(Rect2(half_w - 14.0, HORIZON_Y, 28.0, h - HORIZON_Y), Color(seam_col.r, seam_col.g, seam_col.b, 0.12))
			draw_rect(Rect2(half_w - 5.0, HORIZON_Y, 10.0, h - HORIZON_Y), seam_col)

		# Horizon atmospheric mist strip
		_draw_vertical_gradient(
			Rect2(0.0, HORIZON_Y - 12.0, w, 24.0),
			Color(sky_low.r, sky_low.g, sky_low.b, 0.0),
			Color(sky_low.r, sky_low.g, sky_low.b, 0.24)
		)

		# 5. Collateral Terrain Change Glow Pulse
		if _pulse_alpha > 0.005:
			var pcol: Color = Color(_pulse_color.r, _pulse_color.g, _pulse_color.b, _pulse_alpha)
			if _pulse_left:
				draw_rect(Rect2(0.0, HORIZON_Y - 24.0, half_w, h - HORIZON_Y + 24.0), pcol)
			if _pulse_right:
				draw_rect(Rect2(half_w, HORIZON_Y - 24.0, half_w, h - HORIZON_Y + 24.0), pcol)

		# 6. Drifting ambient embers when fire terrain is present
		if has_fire:
			_draw_ambient_embers(w, h)

		# 7. Ground Fighter Shadows
		if _left_alive:
			_draw_floor_shadow(_left_shadow_x, GROUND_Y + 2.0, _left_shadow_lift)
		if _right_alive:
			_draw_floor_shadow(_right_shadow_x, GROUND_Y + 2.0, _right_shadow_lift)


	## One quad with per-vertex colours: overlapping bands showed as dark lines when translucent.
	func _draw_vertical_gradient(rect: Rect2, top_col: Color, bot_col: Color) -> void:
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			return
		var right: Vector2 = Vector2(rect.size.x, 0.0)
		var down: Vector2 = Vector2(0.0, rect.size.y)
		draw_polygon(
			PackedVector2Array([rect.position, rect.position + right, rect.end, rect.position + down]),
			PackedColorArray([top_col, top_col, bot_col, bot_col])
		)


	func _draw_distant_horizon(w: float, has_fire: bool, has_desert: bool, has_fort: bool, has_mountain: bool) -> void:
		var far_col: Color = Color("#2f4c6e", 0.58)
		var near_col: Color = Color("#243e54", 0.72)
		if has_fire:
			far_col = Color("#4a1b14", 0.72)
			near_col = Color("#2f110d", 0.85)
		elif has_desert:
			far_col = Color("#b28b59", 0.55)
			near_col = Color("#8f6c42", 0.68)
		elif has_fort:
			far_col = Color("#2c3c54", 0.65)
			near_col = Color("#1e2a3d", 0.80)

		# Far mountain / hill ridge
		var ridge_pts: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, HORIZON_Y + 6.0),
			Vector2(0.0, HORIZON_Y - (56.0 if has_mountain else 26.0)),
			Vector2(w * 0.14, HORIZON_Y - (86.0 if has_mountain else 48.0)),
			Vector2(w * 0.28, HORIZON_Y - (42.0 if has_mountain else 28.0)),
			Vector2(w * 0.44, HORIZON_Y - (94.0 if has_mountain else 54.0)),
			Vector2(w * 0.58, HORIZON_Y - (52.0 if has_mountain else 32.0)),
			Vector2(w * 0.76, HORIZON_Y - (88.0 if has_mountain else 46.0)),
			Vector2(w * 0.90, HORIZON_Y - (62.0 if has_mountain else 34.0)),
			Vector2(w, HORIZON_Y - (48.0 if has_mountain else 24.0)),
			Vector2(w, HORIZON_Y + 6.0),
		])
		draw_colored_polygon(ridge_pts, far_col)

		# Subtle distant citadel tower silhouette on horizon
		var tower_x: float = w * 0.50
		var tower_col: Color = Color(near_col.r, near_col.g, near_col.b, 0.78)
		if not has_desert:
			draw_rect(Rect2(tower_x - 32.0, HORIZON_Y - 56.0, 22.0, 58.0), tower_col)
			draw_rect(Rect2(tower_x - 10.0, HORIZON_Y - 38.0, 34.0, 40.0), tower_col)
			draw_rect(Rect2(tower_x + 24.0, HORIZON_Y - 64.0, 20.0, 66.0), tower_col)
			# Battlement notches
			for b: int in range(3):
				draw_rect(Rect2(tower_x - 32.0 + float(b) * 8.0, HORIZON_Y - 62.0, 5.0, 6.0), tower_col)
				draw_rect(Rect2(tower_x + 24.0 + float(b) * 7.0, HORIZON_Y - 70.0, 5.0, 6.0), tower_col)
		else:
			# Distant desert mesa / pyramid silhouette
			var pyr: PackedVector2Array = PackedVector2Array([
				Vector2(tower_x - 52.0, HORIZON_Y + 2.0),
				Vector2(tower_x - 8.0, HORIZON_Y - 46.0),
				Vector2(tower_x + 36.0, HORIZON_Y + 2.0),
			])
			draw_colored_polygon(pyr, tower_col)

		# Closer soft rolling hills
		var hills: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, HORIZON_Y + 4.0),
			Vector2(0.0, HORIZON_Y - 18.0),
			Vector2(w * 0.20, HORIZON_Y - 30.0),
			Vector2(w * 0.38, HORIZON_Y - 14.0),
			Vector2(w * 0.62, HORIZON_Y - 26.0),
			Vector2(w * 0.84, HORIZON_Y - 16.0),
			Vector2(w, HORIZON_Y - 24.0),
			Vector2(w, HORIZON_Y + 4.0),
		])
		draw_colored_polygon(hills, near_col)


	func _draw_side_backdrop_props(is_left: bool, tid: String, w: float) -> void:
		var x0: float = 0.0 if is_left else w * 0.5
		var span: float = w * 0.5

		match tid:
			"forest":
				var trunk_col: Color = Color("#2f2318")
				var foliage_dark: Color = Color("#1e4420")
				var foliage_mid: Color = Color("#2c5d2c")
				var tree_offsets: Array[float] = [0.10, 0.28, 0.50, 0.72, 0.88]
				for i: int in range(tree_offsets.size()):
					var tx: float = x0 + span * tree_offsets[i]
					var th: float = 68.0 + float(i % 3) * 18.0
					draw_rect(Rect2(tx - 6.0, HORIZON_Y - th * 0.55, 12.0, th * 0.60), trunk_col)
					draw_circle(Vector2(tx, HORIZON_Y - th * 0.72), 28.0, foliage_dark)
					draw_circle(Vector2(tx - 14.0, HORIZON_Y - th * 0.54), 22.0, foliage_dark)
					draw_circle(Vector2(tx + 14.0, HORIZON_Y - th * 0.56), 22.0, foliage_mid)
					draw_circle(Vector2(tx, HORIZON_Y - th * 0.82), 20.0, foliage_mid)

			"burning_forest":
				var charred: Color = Color("#201412")
				var flame_out: Color = Color("#ea580c", 0.85)
				var flame_in: Color = Color("#facc15", 0.88)
				var b_offsets: Array[float] = [0.12, 0.34, 0.60, 0.84]
				for i: int in range(b_offsets.size()):
					var tx: float = x0 + span * b_offsets[i]
					var th: float = 64.0 + float(i % 2) * 20.0
					draw_rect(Rect2(tx - 5.0, HORIZON_Y - th, 10.0, th + 6.0), charred)
					draw_line(Vector2(tx, HORIZON_Y - th * 0.65), Vector2(tx - 18.0, HORIZON_Y - th * 0.90), charred, 4.0)
					draw_line(Vector2(tx, HORIZON_Y - th * 0.52), Vector2(tx + 16.0, HORIZON_Y - th * 0.78), charred, 3.5)
					var flicker: float = sin(_time * 8.5 + float(i) * 1.9) * 6.0
					var f_pts: PackedVector2Array = PackedVector2Array([
						Vector2(tx - 14.0, HORIZON_Y + 2.0),
						Vector2(tx - 6.0, HORIZON_Y - 26.0 - flicker),
						Vector2(tx + 2.0, HORIZON_Y - 40.0 + flicker * 0.5),
						Vector2(tx + 14.0, HORIZON_Y + 2.0),
					])
					draw_colored_polygon(f_pts, flame_out)
					var f_core: PackedVector2Array = PackedVector2Array([
						Vector2(tx - 7.0, HORIZON_Y + 2.0),
						Vector2(tx, HORIZON_Y - 22.0 - flicker * 0.7),
						Vector2(tx + 7.0, HORIZON_Y + 2.0),
					])
					draw_colored_polygon(f_core, flame_in)

			"fort", "cracked_wall":
				var stone_col: Color = Color("#5b564e")
				var stone_hi: Color = Color("#746e63")
				var wall_y: float = HORIZON_Y - 44.0
				draw_rect(Rect2(x0 + 8.0, wall_y, span - 16.0, 48.0), stone_col)
				draw_rect(Rect2(x0 + 8.0, wall_y, span - 16.0, 5.0), stone_hi)
				# Crenellations / merlons
				var merlon_count: int = 7
				var step_x: float = (span - 24.0) / float(merlon_count)
				for m: int in range(merlon_count):
					var mx: float = x0 + 12.0 + float(m) * step_x
					draw_rect(Rect2(mx, wall_y - 16.0, step_x * 0.56, 16.0), stone_hi)
				# Warm torch brazier glow
				var torch_x: float = x0 + span * 0.5
				var glow: float = 0.22 + 0.06 * sin(_time * 7.0)
				draw_circle(Vector2(torch_x, wall_y + 12.0), 22.0, Color(1.0, 0.62, 0.20, glow))
				draw_circle(Vector2(torch_x, wall_y + 12.0), 6.0, Color("#fde047"))

			"mountain":
				var rock_dark: Color = Color("#4a3f37")
				var rock_hi: Color = Color("#6a5b4e")
				var crag1: PackedVector2Array = PackedVector2Array([
					Vector2(x0 + 6.0, HORIZON_Y + 4.0),
					Vector2(x0 + span * 0.22, HORIZON_Y - 64.0),
					Vector2(x0 + span * 0.44, HORIZON_Y + 4.0),
				])
				var crag2: PackedVector2Array = PackedVector2Array([
					Vector2(x0 + span * 0.52, HORIZON_Y + 4.0),
					Vector2(x0 + span * 0.78, HORIZON_Y - 52.0),
					Vector2(x0 + span - 6.0, HORIZON_Y + 4.0),
				])
				draw_colored_polygon(crag1, rock_dark)
				draw_colored_polygon(crag2, rock_hi)

			"bridge":
				var post_col: Color = Color("#5e3e22")
				var rail_col: Color = Color("#7a5330")
				draw_rect(Rect2(x0 + 8.0, HORIZON_Y - 24.0, span - 16.0, 6.0), rail_col)
				draw_rect(Rect2(x0 + 8.0, HORIZON_Y - 10.0, span - 16.0, 5.0), post_col)
				for p: int in range(5):
					var px: float = x0 + 22.0 + float(p) * ((span - 44.0) / 4.0)
					draw_rect(Rect2(px - 4.0, HORIZON_Y - 30.0, 8.0, 34.0), post_col)

			"rubble", "scorched_earth":
				var rubble_col: Color = Color("#47423d") if tid == "rubble" else Color("#332a27")
				# Broken column / stone debris silhouette
				draw_rect(Rect2(x0 + span * 0.16, HORIZON_Y - 34.0, 26.0, 38.0), rubble_col)
				draw_rect(Rect2(x0 + span * 0.72, HORIZON_Y - 22.0, 34.0, 26.0), rubble_col)

			"barricade":
				var stake_col: Color = Color("#6b4728")
				for s: int in range(7):
					var sx: float = x0 + 18.0 + float(s) * ((span - 36.0) / 6.0)
					var pts: PackedVector2Array = PackedVector2Array([
						Vector2(sx - 5.0, HORIZON_Y + 4.0),
						Vector2(sx, HORIZON_Y - 32.0),
						Vector2(sx + 5.0, HORIZON_Y + 4.0),
					])
					draw_colored_polygon(pts, stake_col)
				draw_rect(Rect2(x0 + 12.0, HORIZON_Y - 14.0, span - 24.0, 6.0), Color("#4f331c"))
			_:
				pass


	func _draw_ground_platform(rect: Rect2, tid: String, fallback_col: Color, is_left: bool) -> void:
		var top_col: Color = fallback_col.lightened(0.08)
		var bot_col: Color = fallback_col.darkened(0.28)

		match tid:
			"plains":
				top_col = Color("#5d9442")
				bot_col = Color("#345c27")
			"forest":
				top_col = Color("#386631")
				bot_col = Color("#203d1d")
			"fort", "cracked_wall":
				top_col = Color("#8e8679")
				bot_col = Color("#59534b")
			"mountain":
				top_col = Color("#766859")
				bot_col = Color("#4a4037")
			"desert":
				top_col = Color("#d8b06a")
				bot_col = Color("#a87d40")
			"bridge":
				# Timber bridge deck over shimmering deep-blue water
				var deck_h: float = rect.size.y * 0.64
				_draw_vertical_gradient(Rect2(rect.position.x, rect.position.y, rect.size.x, deck_h), Color("#a27446"), Color("#6d4928"))
				# Plank seams
				var plank_step: float = 30.0
				var px: float = rect.position.x + 12.0
				while px < rect.position.x + rect.size.x:
					draw_line(Vector2(px, rect.position.y), Vector2(px, rect.position.y + deck_h), Color(0.18, 0.11, 0.06, 0.45), 2.0)
					px += plank_step
				# Deck beam lip
				draw_rect(Rect2(rect.position.x, rect.position.y + deck_h - 4.0, rect.size.x, 6.0), Color("#472e18"))
				# Flowing blue water beneath bridge
				var water_rect: Rect2 = Rect2(rect.position.x, rect.position.y + deck_h + 2.0, rect.size.x, rect.size.y - deck_h)
				_draw_vertical_gradient(water_rect, Color("#1f5e99"), Color("#123963"))
				for r_idx: int in range(6):
					var rx: float = rect.position.x + fmod(float(r_idx) * 68.0 + _time * 24.0, rect.size.x - 24.0)
					var ry: float = water_rect.position.y + 8.0 + float(r_idx % 3) * 9.0
					draw_line(Vector2(rx, ry), Vector2(rx + 26.0, ry), Color(0.68, 0.88, 1.0, 0.42), 2.0)
				return
			"water":
				_draw_vertical_gradient(rect, Color("#2c74b8"), Color("#153d69"))
				for w_idx: int in range(9):
					var wx: float = rect.position.x + fmod(float(w_idx) * 52.0 + _time * 18.0, rect.size.x - 30.0)
					var wy: float = rect.position.y + 14.0 + float(w_idx % 4) * 20.0
					draw_line(Vector2(wx, wy), Vector2(wx + 32.0, wy), Color(0.75, 0.92, 1.0, 0.42), 2.0)
				return
			"burning_forest":
				top_col = Color("#4a291d")
				bot_col = Color("#24130f")
			"rubble":
				top_col = Color("#6f6860")
				bot_col = Color("#423d38")
			"scorched_earth":
				top_col = Color("#423833")
				bot_col = Color("#241e1b")
			"road":
				top_col = Color("#b8a684")
				bot_col = Color("#7d6f55")
			"barricade":
				top_col = Color("#7a5a3a")
				bot_col = Color("#4a3622")
			_:
				pass

		_draw_vertical_gradient(rect, top_col, bot_col)

		# Stylized terrain surface details
		match tid:
			"plains", "forest":
				var tuft_col: Color = top_col.lightened(0.22)
				for i: int in range(8):
					var gx: float = rect.position.x + 22.0 + float(i) * (rect.size.x / 8.5)
					var gy: float = rect.position.y + 20.0 + float((i * 19) % 58)
					draw_line(Vector2(gx, gy), Vector2(gx - 4.0, gy - 8.0), tuft_col, 1.8)
					draw_line(Vector2(gx, gy), Vector2(gx + 3.0, gy - 9.0), tuft_col, 1.8)
			"fort", "cracked_wall":
				# Carved masonry floor grid lines
				for row: int in range(1, 4):
					var ly: float = rect.position.y + float(row) * 24.0
					draw_line(Vector2(rect.position.x, ly), Vector2(rect.position.x + rect.size.x, ly), Color(0.18, 0.17, 0.15, 0.35), 1.5)
				for col_i: int in range(6):
					var lx: float = rect.position.x + 28.0 + float(col_i) * 62.0
					draw_line(Vector2(lx, rect.position.y), Vector2(lx - (12.0 if is_left else -12.0), rect.position.y + rect.size.y), Color(0.18, 0.17, 0.15, 0.28), 1.5)
			"mountain", "rubble":
				var stone_c: Color = top_col.darkened(0.24)
				for i: int in range(6):
					var rx: float = rect.position.x + 26.0 + float(i) * 58.0
					var ry: float = rect.position.y + 22.0 + float((i * 23) % 52)
					draw_rect(Rect2(rx, ry, 18.0, 9.0), stone_c)
					draw_rect(Rect2(rx + 2.0, ry, 14.0, 3.0), top_col.lightened(0.18))
			"desert":
				var dune_hi: Color = Color("#ebd094", 0.55)
				for d: int in range(4):
					var dy: float = rect.position.y + 18.0 + float(d) * 22.0
					draw_line(Vector2(rect.position.x + 12.0, dy), Vector2(rect.position.x + rect.size.x - 12.0, dy + 6.0), dune_hi, 2.0)
			"burning_forest", "scorched_earth":
				# Glowing ember cracks on the ground
				var glow_a: float = 0.55 + 0.25 * sin(_time * 6.0)
				var crack_col: Color = Color(0.98, 0.45, 0.12, glow_a)
				for c: int in range(5):
					var cx: float = rect.position.x + 34.0 + float(c) * 66.0
					var cy: float = rect.position.y + 26.0 + float((c * 29) % 48)
					draw_line(Vector2(cx, cy), Vector2(cx + 18.0, cy + 5.0), crack_col, 2.0)
					draw_line(Vector2(cx + 18.0, cy + 5.0), Vector2(cx + 28.0, cy - 2.0), Color(1.0, 0.80, 0.25, glow_a), 1.5)
			_:
				pass


	func _draw_ambient_embers(w: float, h: float) -> void:
		for i: int in range(16):
			var seed_f: float = float(i) * 73.17
			var ex: float = fmod(seed_f * 9.3 + sin(_time * 1.4 + float(i)) * 18.0, w)
			var ey: float = h - fmod(_time * (28.0 + float(i % 4) * 10.0) + seed_f, h)
			var alpha: float = clampf((ey / h) * 0.85, 0.15, 0.85)
			var ecol: Color = Color(1.0, 0.65, 0.18, alpha) if i % 2 == 0 else Color(1.0, 0.88, 0.38, alpha)
			draw_circle(Vector2(ex, ey), 2.2 if i % 3 == 0 else 1.5, ecol)


	func _draw_floor_shadow(cx: float, cy: float, lift: float) -> void:
		var scale_k: float = clampf(1.0 - lift * 0.012, 0.55, 1.0)
		var rx: float = 52.0 * scale_k
		var ry: float = 11.0 * scale_k
		var pts: PackedVector2Array = PackedVector2Array()
		var segs: int = 20
		for i: int in range(segs):
			var ang: float = (float(i) / float(segs)) * TAU
			pts.append(Vector2(cx + cos(ang) * rx, cy + sin(ang) * ry))
		draw_colored_polygon(pts, Color(0.03, 0.04, 0.07, 0.44 * scale_k))


# ===========================================================================
# Inner Class: Combat Strike VFX Layer (Slashes, Projectiles, Bursts, Flashes)
# ===========================================================================

class _StageVfxLayer extends Control:
	var _slash_active: bool = false
	var _slash_pos: Vector2 = Vector2.ZERO
	var _slash_dir: float = 1.0
	var _slash_crit: bool = false
	var _slash_style: String = "slash"
	var _impact_t: float = 0.0

	var _trail_active: bool = false
	var _trail_points: PackedVector2Array = PackedVector2Array()
	var _trail_color: Color = Color("#dbeafe")
	var _trail_life: float = 0.0
	var _trail_max_life: float = 0.16

	var _dust_active: bool = false
	var _dust_pos: Vector2 = Vector2.ZERO
	var _dust_color: Color = Color("#d9c7a3")
	var _dust_dir: float = 1.0
	var _dust_t: float = 0.0
	var _dust_duration: float = 0.28

	var _burst_active: bool = false
	var _burst_pos: Vector2 = Vector2.ZERO
	var _burst_color: Color = Color.WHITE
	var _burst_crit: bool = false

	var _proj_active: bool = false
	var _proj_style: String = "bow"
	var _proj_weapon_id: String = ""
	var _proj_start: Vector2 = Vector2.ZERO
	var _proj_end: Vector2 = Vector2.ZERO
	var _proj_pos: Vector2 = Vector2.ZERO
	var _proj_dir: float = 1.0
	var _proj_t: float = 0.0

	var _cast_active: bool = false
	var _cast_pos: Vector2 = Vector2.ZERO
	var _cast_color: Color = Color("#fb923c")
	var _cast_t: float = 0.0

	var _flash_color: Color = Color(1.0, 1.0, 1.0, 0.0)
	var _flash_remaining: float = 0.0
	var _flash_duration: float = 0.0

	var _cutin_active: bool = false
	var _cutin_t: float = 0.0
	var _cutin_dir: float = 1.0

	var _ghosts: Array[Dictionary] = []
	var _time: float = 0.0


	func _process(delta: float) -> void:
		_time += delta
		var dirty: bool = false
		if _flash_remaining > 0.0:
			_flash_remaining = maxf(0.0, _flash_remaining - delta)
			dirty = true
		if not _ghosts.is_empty():
			var write_idx: int = 0
			var count: int = _ghosts.size()
			for i: int in range(count):
				var g: Dictionary = _ghosts[i]
				var life_left: float = float(g.get("life", 0.0)) - delta
				if life_left > 0.0:
					g["life"] = life_left
					_ghosts[write_idx] = g
					write_idx += 1
			_ghosts.resize(write_idx)
			dirty = true
		if _trail_active:
			_trail_life = maxf(0.0, _trail_life - delta)
			if _trail_life <= 0.0:
				_trail_active = false
			dirty = true
		if _dust_active:
			_dust_t += delta
			if _dust_t >= _dust_duration:
				_dust_active = false
			dirty = true
		if _cast_active or _proj_active:
			dirty = true
		if dirty:
			queue_redraw()


	func clear_vfx() -> void:
		_slash_active = false
		_burst_active = false
		_proj_active = false
		_cast_active = false
		_flash_remaining = 0.0
		_cutin_active = false
		_cutin_t = 0.0
		_trail_active = false
		_trail_points = PackedVector2Array()
		_trail_life = 0.0
		_dust_active = false
		_dust_t = 0.0
		_ghosts.clear()
		queue_redraw()


	func clear_afterimages() -> void:
		_ghosts.clear()
		queue_redraw()


	func has_active_vfx() -> bool:
		return (
			_slash_active
			or _burst_active
			or _proj_active
			or _cast_active
			or _cutin_active
			or _trail_active
			or _dust_active
			or _flash_remaining > 0.0
			or not _ghosts.is_empty()
		)


	func start_weapon_trail(points: Array[Vector2], color: Color, duration: float = 0.16) -> void:
		_trail_points = PackedVector2Array()
		for p: Vector2 in points:
			_trail_points.append(p)
		_trail_color = color
		_trail_max_life = maxf(0.04, duration)
		_trail_life = _trail_max_life
		_trail_active = _trail_points.size() >= 2
		queue_redraw()


	func update_weapon_trail(points: Array[Vector2]) -> void:
		if points.size() < 2:
			return
		_trail_points = PackedVector2Array()
		for p2: Vector2 in points:
			_trail_points.append(p2)
		_trail_active = true
		queue_redraw()


	func start_ground_dust(pos: Vector2, color: Color, dir_sign: float, duration: float = 0.28) -> void:
		_dust_active = true
		_dust_pos = pos
		_dust_color = color
		_dust_dir = 1.0 if dir_sign >= 0.0 else -1.0
		_dust_t = 0.0
		_dust_duration = maxf(0.05, duration)
		queue_redraw()


	func trigger_screen_flash(col: Color, duration: float, intensity: float = 1.0) -> void:
		_flash_color = Color(col.r, col.g, col.b, clampf(col.a * maxf(0.1, intensity), 0.0, 1.0))
		_flash_duration = maxf(0.05, duration)
		_flash_remaining = _flash_duration
		queue_redraw()


	func spawn_afterimage(tex: Texture2D, pivot_pos: Vector2, flip_h: bool, tint: Color, life: float) -> void:
		if tex == null:
			return
		var ts: Vector2 = tex.get_size()
		if ts.x <= 0.0 or ts.y <= 0.0:
			return
		var fit_scale: float = minf(SPRITE_SIZE / ts.x, SPRITE_SIZE / ts.y)
		var draw_size: Vector2 = ts * fit_scale
		var base_pos: Vector2 = pivot_pos + Vector2(-SPRITE_SIZE * 0.5, -SPRITE_SIZE)
		var centered_offset: Vector2 = (Vector2(SPRITE_SIZE, SPRITE_SIZE) - draw_size) * 0.5
		var safe_life: float = maxf(0.05, life)
		_ghosts.append({
			"texture": tex,
			"rect": Rect2(base_pos + centered_offset, draw_size),
			"flip_h": flip_h,
			"tint": tint,
			"life": safe_life,
			"max_life": safe_life,
		})
		queue_redraw()


	func start_crit_cutin(dir_sign: float) -> void:
		_cutin_active = true
		_cutin_dir = 1.0 if dir_sign >= 0.0 else -1.0
		_cutin_t = 0.0
		queue_redraw()


	func update_crit_cutin(t: float) -> void:
		_cutin_t = clampf(t, 0.0, 1.0)
		queue_redraw()


	func clear_crit_cutin() -> void:
		_cutin_active = false
		_cutin_t = 0.0
		queue_redraw()


	func start_cast_aura(pos: Vector2, col: Color) -> void:
		_cast_active = true
		_cast_pos = pos
		_cast_color = col
		_cast_t = 0.0
		queue_redraw()


	func update_cast_aura(t: float) -> void:
		_cast_t = clampf(t, 0.0, 1.0)
		queue_redraw()


	func clear_cast_aura() -> void:
		_cast_active = false
		queue_redraw()


	func start_projectile(style: String, weapon_id: String, start_p: Vector2, end_p: Vector2, dir_sign: float) -> void:
		_proj_active = true
		_proj_style = style
		_proj_weapon_id = weapon_id
		_proj_start = start_p
		_proj_end = end_p
		_proj_pos = start_p
		_proj_dir = dir_sign
		_proj_t = 0.0
		queue_redraw()


	func update_projectile(cur_p: Vector2, t: float) -> void:
		_proj_pos = cur_p
		_proj_t = clampf(t, 0.0, 1.0)
		queue_redraw()


	func clear_projectile() -> void:
		_proj_active = false
		queue_redraw()


	func start_slash(pos: Vector2, dir_sign: float, is_crit: bool, style: String = "slash") -> void:
		_slash_active = true
		_burst_active = false
		_slash_pos = pos
		_slash_dir = dir_sign
		_slash_crit = is_crit
		_slash_style = style if style != "" else "slash"
		_impact_t = 0.0
		queue_redraw()


	func start_impact_burst(pos: Vector2, col: Color, is_crit: bool) -> void:
		_burst_active = true
		_slash_active = false
		_burst_pos = pos
		_burst_color = col
		_burst_crit = is_crit
		_impact_t = 0.0
		queue_redraw()


	func update_impact(t: float) -> void:
		_impact_t = clampf(t, 0.0, 1.0)
		queue_redraw()


	func clear_impact() -> void:
		_slash_active = false
		_burst_active = false
		queue_redraw()


	func _draw() -> void:
		# 1. Screen flash overlay
		if _flash_remaining > 0.0 and _flash_duration > 0.0:
			var f_ratio: float = _flash_remaining / _flash_duration
			var c: Color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_color.a * f_ratio)
			draw_rect(Rect2(Vector2.ZERO, size), c)

		# 1b. Dodge afterimage trail ghosts
		if not _ghosts.is_empty():
			_draw_afterimages()

		# 2. Magic casting sigil / rune aura
		if _cast_active:
			_draw_cast_sigil()

		# 3. Ranged / Magic Projectile
		if _proj_active:
			_draw_projectile()

		# 3b. Rig-following weapon trail + ground dust
		if _trail_active:
			_draw_weapon_trail()
		if _dust_active:
			_draw_ground_dust()

		# 4. Melee Slash Arc VFX
		if _slash_active:
			_draw_slash_vfx()

		# 5. Ranged / Magic Impact Burst VFX
		if _burst_active:
			_draw_impact_burst_vfx()

		# 6. Critical hit cut-in diagonal slash band
		if _cutin_active:
			_draw_crit_cutin()


	func _draw_weapon_trail() -> void:
		if _trail_points.size() < 2:
			return
		var fade: float = clampf(_trail_life / maxf(0.001, _trail_max_life), 0.0, 1.0)
		if fade <= 0.01:
			return
		var glow_col: Color = Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.28 * fade)
		var core_col: Color = Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.86 * fade)
		draw_polyline(_trail_points, glow_col, 12.0, true)
		draw_polyline(_trail_points, core_col, 4.0, true)
		draw_circle(_trail_points[_trail_points.size() - 1], 4.0 * fade, core_col)


	func _draw_ground_dust() -> void:
		var k: float = clampf(_dust_t / maxf(0.001, _dust_duration), 0.0, 1.0)
		if k >= 1.0:
			return
		var fade: float = 1.0 - k
		for i: int in range(5):
			var spread: float = (-24.0 + float(i) * 12.0) * _dust_dir
			var lift: float = -6.0 - sin(k * PI) * (8.0 + float(i % 2) * 6.0)
			var c: Vector2 = _dust_pos + Vector2(spread * (0.4 + k * 1.1), lift * k)
			var r: float = (5.0 + float(i % 3) * 2.5) * (0.6 + k * 0.8)
			draw_circle(c, r, Color(_dust_color.r, _dust_color.g, _dust_color.b, 0.34 * fade))
		return


	func _draw_afterimages() -> void:
		for g: Dictionary in _ghosts:
			var tex: Texture2D = g.get("texture", null) as Texture2D
			if tex == null:
				continue
			var rect: Rect2 = g.get("rect", Rect2())
			var tint: Color = g.get("tint", Color.WHITE)
			var life: float = maxf(0.0, float(g.get("life", 0.0)))
			var max_life: float = maxf(0.001, float(g.get("max_life", 0.001)))
			var ratio: float = clampf(life / max_life, 0.0, 1.0)
			var draw_col: Color = Color(tint.r, tint.g, tint.b, tint.a * ratio)
			var flip: bool = bool(g.get("flip_h", false))
			if flip:
				draw_set_transform(Vector2(rect.position.x + rect.size.x, rect.position.y), 0.0, Vector2(-1.0, 1.0))
				draw_texture_rect(tex, Rect2(Vector2.ZERO, rect.size), false, draw_col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_texture_rect(tex, rect, false, draw_col)


	func _draw_cast_sigil() -> void:
		var a: float = sin(_cast_t * PI) * 0.9
		if a <= 0.01:
			return
		var r_outer: float = lerpf(54.0, 28.0, _cast_t)
		var col_main: Color = Color(_cast_color.r, _cast_color.g, _cast_color.b, a * 0.8)
		var col_soft: Color = Color(_cast_color.r, _cast_color.g, _cast_color.b, a * 0.4)
		# Outer glow disc
		draw_circle(_cast_pos, r_outer * 1.05, Color(_cast_color.r, _cast_color.g, _cast_color.b, a * 0.14))
		# Main rune circle + rotating inner arc
		draw_arc(_cast_pos, r_outer, 0.0, TAU, 36, col_main, 2.8)
		draw_arc(_cast_pos, r_outer * 0.72, _time * 2.2, _time * 2.2 + PI * 1.35, 20, col_main, 2.0)
		draw_arc(_cast_pos, r_outer * 0.42, -_time * 2.8, -_time * 2.8 + PI * 1.6, 16, col_soft, 1.8)
		# Radial rune spokes and nodes
		for k: int in range(6):
			var ang: float = _time * 1.5 + float(k) * (TAU / 6.0) + _cast_t * 1.2
			var dir_v: Vector2 = Vector2(cos(ang), sin(ang))
			draw_line(_cast_pos + dir_v * r_outer * 0.46, _cast_pos + dir_v * r_outer, col_soft, 1.8)
			draw_circle(_cast_pos + dir_v * r_outer, 2.4, Color(1.0, 1.0, 1.0, a * 0.85))
			draw_circle(_cast_pos + dir_v * r_outer * 0.72, 1.6, col_main)
		# Inner gathering energy core
		draw_circle(_cast_pos, lerpf(5.0, 15.0, _cast_t), col_soft)
		draw_circle(_cast_pos, lerpf(2.5, 7.0, _cast_t), Color(1.0, 1.0, 1.0, a * 0.72))


	func _draw_crit_cutin() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var alpha: float = clampf(sin(_cutin_t * PI) * 1.55, 0.0, 1.0)
		if alpha <= 0.01:
			return
		var sweep: float = lerpf(-0.18, 1.18, _cutin_t)
		var cx: float = w * sweep
		var slant: float = _cutin_dir * h * 0.58
		var half_band: float = 78.0
		var band_pts: PackedVector2Array = PackedVector2Array([
			Vector2(cx - slant - half_band, -8.0),
			Vector2(cx - slant + half_band, -8.0),
			Vector2(cx + slant + half_band, h + 8.0),
			Vector2(cx + slant - half_band, h + 8.0),
		])
		draw_colored_polygon(band_pts, Color(0.10, 0.035, 0.02, 0.72 * alpha))
		# Parallel golden speed streaks
		for k: int in range(4):
			var off: float = (float(k) - 1.5) * 20.0
			var streak_col: Color = Color(1.0, 0.84, 0.32, alpha * (0.72 - 0.1 * float(k)))
			draw_line(
				Vector2(cx - slant + off, 0.0),
				Vector2(cx + slant + off, h),
				streak_col,
				maxf(2.0, 5.5 - float(k))
			)
		# Hot white core slash
		draw_line(
			Vector2(cx - slant, 0.0),
			Vector2(cx + slant, h),
			Color(1.0, 0.98, 0.9, alpha),
			3.2
		)
		# Impact glint sparks around band center
		var center: Vector2 = Vector2(cx, h * 0.5)
		for s: int in range(8):
			var ang: float = float(s) * (TAU / 8.0) + _cutin_t * 2.0
			var d: Vector2 = Vector2(cos(ang), sin(ang))
			var r0: float = 18.0 + _cutin_t * 40.0
			var r1: float = r0 + 22.0 * alpha
			draw_line(center + d * r0, center + d * r1, Color(1.0, 0.92, 0.55, alpha * 0.85), 2.2)


	func _draw_projectile() -> void:
		var trail_start: Vector2 = _proj_pos - Vector2(_proj_dir * 46.0, 0.0)
		match _proj_style:
			"tome":
				var is_dark: bool = (
					_proj_weapon_id.to_lower().contains("dark")
					or _proj_weapon_id.to_lower().contains("shadow")
					or _proj_weapon_id.to_lower().contains("flux")
				)
				var outer_c: Color = Color("#9333ea", 0.55) if is_dark else Color("#ef4444", 0.55)
				var mid_c: Color = Color("#c084fc", 0.92) if is_dark else Color("#fb923c", 0.94)
				var core_c: Color = Color("#f5d0fe") if is_dark else Color("#fef08a")

				# Glowing energy tail
				for k: int in range(1, 6):
					var tp: Vector2 = _proj_pos - Vector2(_proj_dir * float(k) * 11.0, sin(_proj_t * 10.0 + float(k)) * 3.0)
					var tr: float = maxf(2.5, 13.0 - float(k) * 2.1)
					draw_circle(tp, tr, Color(mid_c.r, mid_c.g, mid_c.b, 0.46 - float(k) * 0.07))

				draw_circle(_proj_pos, 22.0, outer_c)
				draw_circle(_proj_pos, 14.0, mid_c)
				draw_circle(_proj_pos, 7.5, core_c)

			"axe":
				# Spinning thrown hand axe + metallic motion ring
				var angle: float = _proj_t * TAU * 3.2 * _proj_dir
				draw_arc(_proj_pos, 22.0, angle - 1.4, angle + 0.6, 16, Color(0.88, 0.93, 1.0, 0.45), 4.0)
				var dir_v: Vector2 = Vector2(cos(angle), sin(angle))
				var perp_v: Vector2 = Vector2(-dir_v.y, dir_v.x)
				# Wooden haft
				draw_line(_proj_pos - dir_v * 16.0, _proj_pos + dir_v * 18.0, Color("#8c562b"), 4.5)
				# Crescent steel blade
				var blade_pts: PackedVector2Array = PackedVector2Array([
					_proj_pos + dir_v * 6.0,
					_proj_pos + dir_v * 16.0 + perp_v * 14.0,
					_proj_pos + dir_v * 20.0 + perp_v * 4.0,
					_proj_pos + dir_v * 14.0 - perp_v * 6.0,
				])
				draw_colored_polygon(blade_pts, Color("#e2e8f0"))

			"lance":
				# Thrown javelin bolt with wind-shear trail
				draw_line(trail_start, _proj_pos, Color(0.82, 0.91, 1.0, 0.35), 4.0)
				var tail: Vector2 = _proj_pos - Vector2(_proj_dir * 42.0, 0.0)
				var tip: Vector2 = _proj_pos + Vector2(_proj_dir * 20.0, 0.0)
				draw_line(tail, _proj_pos + Vector2(_proj_dir * 6.0, 0.0), Color("#9c6633"), 4.0)
				var head: PackedVector2Array = PackedVector2Array([
					tip,
					_proj_pos + Vector2(_proj_dir * 2.0, -7.0),
					_proj_pos + Vector2(_proj_dir * 2.0, 7.0),
				])
				draw_colored_polygon(head, Color("#f1f5f9"))

			_:
				# Golden-fletched bow arrow with bright streak
				draw_line(trail_start, _proj_pos, Color(1.0, 0.90, 0.55, 0.42), 3.0)
				var tail_a: Vector2 = _proj_pos - Vector2(_proj_dir * 32.0, 0.0)
				var tip_a: Vector2 = _proj_pos + Vector2(_proj_dir * 14.0, 0.0)
				draw_line(tail_a, _proj_pos + Vector2(_proj_dir * 4.0, 0.0), Color("#b07b42"), 3.0)
				# Fletching feathers
				draw_line(tail_a, tail_a + Vector2(-_proj_dir * 8.0, -6.0), Color("#fef08a"), 2.5)
				draw_line(tail_a, tail_a + Vector2(-_proj_dir * 8.0, 6.0), Color("#fef08a"), 2.5)
				# Steel arrowhead
				var arrow_head: PackedVector2Array = PackedVector2Array([
					tip_a,
					_proj_pos + Vector2(_proj_dir * 1.0, -5.5),
					_proj_pos + Vector2(_proj_dir * 1.0, 5.5),
				])
				draw_colored_polygon(arrow_head, Color("#f8fafc"))


	func _draw_slash_vfx() -> void:
		var fade: float = clampf(1.0 - _impact_t * 1.15, 0.0, 1.0)
		if fade <= 0.01:
			return

		var glow_col: Color = Color(1.0, 0.78, 0.18, fade * 0.85) if _slash_crit else Color(0.55, 0.85, 1.0, fade * 0.75)
		var core_col: Color = Color(1.0, 0.98, 0.85, fade)
		var span: float = 82.0 if _slash_crit else 64.0
		var sweep: float = minf(1.0, _impact_t * 3.8)

		match _slash_style:
			"heavy":
				# Wide brutal crescent cleave + ground shockwave ring + debris
				var heavy_glow: Color = Color(1.0, 0.72, 0.30, fade * 0.90) if not _slash_crit else Color(1.0, 0.86, 0.35, fade)
				var arc_start: Vector2 = _slash_pos + Vector2(-_slash_dir * 78.0, -104.0)
				var arc_mid: Vector2 = _slash_pos + Vector2(_slash_dir * 30.0, -12.0)
				var arc_end: Vector2 = _slash_pos + Vector2(_slash_dir * 86.0, 96.0)
				var prev_p: Vector2 = arc_start
				var steps: int = 10
				for i: int in range(1, steps + 1):
					var tk: float = float(i) / float(steps) * sweep
					var q0: Vector2 = arc_start.lerp(arc_mid, tk)
					var q1: Vector2 = arc_mid.lerp(arc_end, tk)
					var cur_p: Vector2 = q0.lerp(q1, tk)
					draw_line(prev_p, cur_p, Color(1.0, 0.45, 0.18, fade * 0.45), 22.0 * fade, true)
					draw_line(prev_p, cur_p, heavy_glow, 9.0 * fade, true)
					draw_line(prev_p, cur_p, core_col, 3.2 * fade, true)
					prev_p = cur_p
				draw_arc(_slash_pos + Vector2(0.0, 4.0), 24.0 + _impact_t * 86.0, 0.0, TAU, 30, Color(1.0, 0.84, 0.42, fade * 0.55), 3.0)
				for s: int in range(9):
					var ang_h: float = float(s) * (TAU / 9.0) + 0.2
					var dir_h: Vector2 = Vector2(cos(ang_h), sin(ang_h))
					var r_h: float = 16.0 + _impact_t * 48.0
					var debris_c: Vector2 = _slash_pos + Vector2(dir_h.x * r_h, absf(dir_h.y) * r_h * 0.55)
					draw_circle(debris_c, maxf(1.5, 4.5 * fade), Color(0.80, 0.72, 0.58, fade * 0.75))
				return
			"thrust":
				# Long piercing thrust streak + shock rings
				var len_p: float = 150.0 if _slash_crit else 124.0
				var tip_p: Vector2 = _slash_pos + Vector2(_slash_dir * len_p, 4.0)
				var tail_p: Vector2 = _slash_pos - Vector2(_slash_dir * 42.0 * (1.0 - _impact_t), 0.0)
				var perp_p: Vector2 = Vector2(0.0, 1.0)
				draw_line(tail_p, tip_p, Color(0.85, 0.93, 1.0, fade * 0.32), 18.0 * fade, true)
				draw_line(tail_p, tip_p, Color(0.64, 0.84, 1.0, fade * 0.86), 7.0 * fade, true)
				draw_line(tail_p, tip_p, core_col, 2.8 * fade, true)
				for ring_i: int in range(2):
					var ring_x: float = _slash_pos.x + _slash_dir * (18.0 + float(ring_i) * 34.0 + _impact_t * 28.0)
					draw_arc(Vector2(ring_x, _slash_pos.y), 18.0 + float(ring_i) * 8.0, -PI * 0.5, PI * 0.5, 12, Color(0.85, 0.94, 1.0, fade * 0.65), 2.4)
				for s2: int in range(5):
					var y_off: float = (float(s2) - 2.0) * 13.0
					var spark_end: Vector2 = _slash_pos + Vector2(_slash_dir * (60.0 + float(s2 % 2) * 22.0), y_off)
					draw_line(_slash_pos + Vector2(_slash_dir * 12.0, y_off * 0.4), spark_end, core_col, 2.0 * fade, true)
				return
			"claw":
				# Triple parallel rake claw marks
				for claw_i: int in range(3):
					var off: float = (float(claw_i) - 1.0) * 17.0
					var c0: Vector2 = _slash_pos + Vector2(-_slash_dir * (52.0 + off), -66.0 + off * 0.5)
					var c1: Vector2 = _slash_pos + Vector2(_slash_dir * (62.0 + off), 58.0 + off * 0.5)
					var c_end: Vector2 = c0.lerp(c1, sweep)
					draw_line(c0, c1, Color(1.0, 0.58, 0.26, fade * 0.38), 14.0 * fade, true)
					draw_line(c0, c_end, Color(1.0, 0.86, 0.55, fade * 0.85), 5.5 * fade, true)
					draw_line(c0, c_end, core_col, 2.2 * fade, true)
				draw_arc(_slash_pos, 18.0 + _impact_t * 52.0, 0.0, TAU, 24, Color(1.0, 0.78, 0.42, fade * 0.65), 2.6)
				return
			_:
				pass

		# Primary diagonal glowing slash arc (fast sword slash)
		var p0: Vector2 = _slash_pos + Vector2(-_slash_dir * span * 0.72, -span * 0.68)
		var p1: Vector2 = _slash_pos + Vector2(_slash_dir * span * 0.78, span * 0.64)
		var cur_end: Vector2 = p0.lerp(p1, sweep)
		var mid: Vector2 = (p0 + cur_end) * 0.5 + Vector2(_slash_dir * 18.0, -16.0)
		draw_line(p0, mid, glow_col, 14.0 * fade)
		draw_line(mid, cur_end, glow_col, 10.0 * fade)
		draw_line(p0, mid, core_col, 5.0 * fade)
		draw_line(mid, cur_end, core_col, 3.5 * fade)

		# Secondary crossed X-slash + shockwave ring for Critical Hits!
		if _slash_crit:
			var q0: Vector2 = _slash_pos + Vector2(_slash_dir * span * 0.68, -span * 0.65)
			var q1: Vector2 = _slash_pos + Vector2(-_slash_dir * span * 0.72, span * 0.65)
			var q_end: Vector2 = q0.lerp(q1, sweep)
			draw_line(q0, q_end, Color(1.0, 0.38, 0.18, fade * 0.80), 11.0 * fade)
			draw_line(q0, q_end, core_col, 4.0 * fade)
			draw_arc(_slash_pos, 20.0 + _impact_t * 68.0, 0.0, TAU, 28, Color(1.0, 0.86, 0.30, fade * 0.75), 3.5)

		# Radial impact sparks
		for s: int in range(6):
			var ang: float = float(s) * (TAU / 6.0) + 0.35
			var r0: float = 12.0 + _impact_t * 34.0
			var r1: float = r0 + (26.0 if _slash_crit else 18.0) * fade
			var d: Vector2 = Vector2(cos(ang), sin(ang))
			draw_line(_slash_pos + d * r0, _slash_pos + d * r1, core_col, 2.5)


	func _draw_impact_burst_vfx() -> void:
		var fade: float = clampf(1.0 - _impact_t * 1.10, 0.0, 1.0)
		if fade <= 0.01:
			return
		var max_r: float = 68.0 if _burst_crit else 48.0
		var ring_r: float = 10.0 + _impact_t * max_r
		draw_circle(_burst_pos, maxf(4.0, (28.0 if _burst_crit else 20.0) * fade), Color(1.0, 0.98, 0.90, fade * 0.80))
		draw_arc(_burst_pos, ring_r, 0.0, TAU, 28, Color(_burst_color.r, _burst_color.g, _burst_color.b, fade * 0.85), 4.5 if _burst_crit else 3.0)
		for i: int in range(8):
			var ang: float = float(i) * (TAU / 8.0) + _impact_t * 0.4
			var dir_v: Vector2 = Vector2(cos(ang), sin(ang))
			var inner: float = 8.0 + _impact_t * 24.0
			var outer: float = inner + (30.0 if _burst_crit else 20.0) * fade
			draw_line(_burst_pos + dir_v * inner, _burst_pos + dir_v * outer, Color(_burst_color.r, _burst_color.g, _burst_color.b, fade), 2.8)


# ===========================================================================
# Inner Class: Full-Screen Cinematic Backdrop (Painterly Map Art + Vignette)
# ===========================================================================

class _CinematicBackdrop extends Control:
	var _texture: Texture2D = null
	var _t: float = 0.0


	func set_backdrop_texture(tex: Texture2D) -> void:
		_texture = tex
		_t = 0.0
		queue_redraw()


	func has_texture() -> bool:
		return _texture != null


	func reset_time() -> void:
		_t = 0.0
		queue_redraw()


	func step(delta: float) -> void:
		if _texture == null:
			return
		_t += delta
		queue_redraw()


	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if _texture == null or w <= 1.0 or h <= 1.0:
			return
		var ts: Vector2 = _texture.get_size()
		if ts.x <= 0.0 or ts.y <= 0.0:
			return

		# Slight zoom + slow parallax drift for a living battle painting
		var cover_scale: float = maxf(w / ts.x, h / ts.y) * 1.10
		var draw_size: Vector2 = ts * cover_scale
		var center: Vector2 = Vector2(w * 0.5, h * 0.5)
		var drift: Vector2 = Vector2(sin(_t * 0.17) * 16.0, cos(_t * 0.13) * 9.0)
		var pos: Vector2 = center - draw_size * 0.5 + drift
		draw_texture_rect(_texture, Rect2(pos, draw_size), false)

		# Dark cinematic tint over the art so the framed theatre panel pops
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.02, 0.03, 0.06, 0.44), true)

		# Top/bottom readability gradient
		var alphas: PackedFloat32Array = PackedFloat32Array()
		for i: int in range(15):
			var t: float = float(i) / 14.0
			alphas.append(maxf((1.0 - t) * (1.0 - t) * 0.46, t * t * 0.52))
		TacticalUiTheme.draw_alpha_gradient(self, Rect2(0.0, 0.0, w, h), Color(0.01, 0.015, 0.03), alphas, true)

		# Pillar fade at left/right edges
		TacticalUiTheme.draw_edge_vignette(
			self, Rect2(0.0, 0.0, w, h), Color(0.01, 0.015, 0.028), 0.44, Vector2(w * 0.15, 0.0)
		)

		# Slim cinematic letterbox bars
		var bar_h: float = clampf(h * 0.055, 18.0, 40.0)
		draw_rect(Rect2(0.0, 0.0, w, bar_h), Color(0.006, 0.009, 0.016, 0.9), true)
		draw_rect(Rect2(0.0, h - bar_h, w, bar_h), Color(0.006, 0.009, 0.016, 0.9), true)


# ===========================================================================
# Inner Class: Stage Edge Vignette (Overlaid when map backdrop art is present)
# ===========================================================================

class _StageVignette extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		TacticalUiTheme.draw_edge_vignette(
			self, Rect2(0.0, 0.0, w, h), Color(0.01, 0.015, 0.03), 0.24, Vector2(w * 0.16, h * 0.20)
		)
