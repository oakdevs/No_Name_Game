class_name UnitView
extends Node3D
## Read-only 2.5D visual representation of a tactical UnitInstance.
## Renders a faction pedestal disc, selection/hover rings, billboarded sprite
## with static texture caching and procedural fallback, floating billboarded HP
## bar, floating combat popups, and awaitable movement/combat animations.
## Never mutates UnitInstance or BattleState.

const PEDESTAL_HEIGHT: float = 0.04
const PEDESTAL_TOP_RADIUS: float = 0.34
const PEDESTAL_BOTTOM_RADIUS: float = 0.36
const TARGET_SPRITE_HEIGHT: float = 1.02
const UNIT_MODEL_DIR: String = "res://assets/models/units"
const MINI_CLASS_FALLBACKS: Dictionary = {
	"berserker": "brigand",
	"ironbreaker": "knight",
	"orc_chieftain": "brigand",
	"goblin_shaman": "dark_mage",
	"frost_warden": "knight",
}
const SPRITE_GROUND_OFFSET: float = -0.03
const HP_BAR_HEIGHT_OFFSET: float = 1.22
const POPUP_HEIGHT_OFFSET: float = 1.44

const HP_BAR_TEX_WIDTH: int = 104
const HP_BAR_TEX_HEIGHT: int = 14
const HP_BAR_PIXEL_SIZE: float = 0.0068
const HP_BAR_EDGE: int = 2
## The fill takes this long to its new length. What was lost stays pale a little longer, then
## goes as well.
const HP_RUN_TIME: float = 0.25
const HP_REST_HOLD: float = 0.2
const HP_REST_TIME: float = 0.2

## Legacy vertical idle-bob amplitude. Kept at 0.0 so unit feet stay planted;
## idle life now comes from a tiny scale-only breathing sway.
const IDLE_BOB_AMPLITUDE: float = 0.0
const IDLE_BOB_SPEED: float = 3.2
const IDLE_BREATH_SCALE_AMPLITUDE: float = 0.0055
## Legacy hop height preserved for API compatibility; grounded movement never hops.
const MOVE_HOP_HEIGHT: float = 0.0
const LUNGE_MAX_DISTANCE: float = 0.46

# Grounded tactical movement tuning.
const MOVE_BASE_STEP_TIME: float = 0.19
const MOVE_STEP_SPEEDUP: float = 0.010
const MOVE_MIN_STEP_TIME: float = 0.14
const MOVE_ELEVATION_PENALTY: float = 0.20
const MOVE_ELEVATION_REF_DELTA: float = 0.45
const MOVE_ACCEL_FRACTION: float = 0.15
const MOVE_DECEL_FRACTION: float = 0.15
const MOVE_BOB_AMPLITUDE: float = 0.016
const MOVE_LEAN_MAX: float = 0.075
const MOVE_SQUASH_MAX: float = 0.028
const MOVE_LANDING_SETTLE_TIME: float = 0.08
const MOVE_LANDING_SQUASH_Y: float = 0.94

# Contact shadow grounding decal.
const CONTACT_SHADOW_WIDTH: float = 0.68
const CONTACT_SHADOW_DEPTH: float = 0.50
const CONTACT_SHADOW_Y: float = 0.042
const CONTACT_SHADOW_ALPHA: float = 0.58

const SPAWN_DROP_HEIGHT: float = 0.48
const SPAWN_DROP_TIME: float = 0.14
const SPAWN_SETTLE_TIME: float = 0.16
const SPAWN_TOTAL_TIME: float = SPAWN_DROP_TIME + SPAWN_SETTLE_TIME
const DUST_COLOR: Color = Color(0.82, 0.76, 0.66)
const DUST_FADE_TIME: float = 0.22

# Grounded attack lunge phases (seconds).
const LUNGE_ANTICIPATION_TIME: float = 0.055
const LUNGE_DASH_TIME: float = 0.075
const LUNGE_HOLD_TIME: float = 0.045
const LUNGE_RECOVERY_TIME: float = 0.115
const LUNGE_TOTAL_TIME: float = LUNGE_ANTICIPATION_TIME + LUNGE_DASH_TIME + LUNGE_HOLD_TIME + LUNGE_RECOVERY_TIME

const SPAWN_FADE_TIME: float = 0.16

# Grounded side-step dodge phases (seconds).
const DODGE_OUT_TIME: float = 0.075
const DODGE_SETTLE_TIME: float = 0.055
const DODGE_RETURN_TIME: float = 0.11
const DODGE_TOTAL_TIME: float = DODGE_OUT_TIME + DODGE_SETTLE_TIME + DODGE_RETURN_TIME
const DODGE_SLIDE_DISTANCE: float = 0.24
const DODGE_SETTLE_DISTANCE: float = 0.20

const COLOR_FACTION_PLAYER: Color = Color("#3b82f6")
const COLOR_FACTION_ENEMY: Color = Color("#ef4444")
const COLOR_FACTION_ALLY: Color = Color("#22c55e")
const COLOR_FACTION_NEUTRAL: Color = Color("#94a3b8")

const COLOR_SELECTION_RING: Color = Color("#facc15")
const COLOR_HOVER_RING: Color = Color("#e0f2fe")
const COLOR_ACTED_MODULATE: Color = Color(0.50, 0.52, 0.56, 1.0)
const COLOR_ACTIVE_MODULATE: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_HOVER_MODULATE: Color = Color(1.12, 1.12, 1.12, 1.0)

const COLOR_HP_PLAYER: Color = Color("#2f7dff")
const COLOR_HP_ENEMY: Color = Color("#ee2f2f")
const COLOR_HP_ALLY: Color = Color("#2fc060")
const COLOR_HP_BORDER: Color = Color("#090c14")
const COLOR_HP_REST: Color = Color("#f6ead0")
const COLOR_HP_TROUGH: Color = Color("#151923")
const COLOR_HP_TROUGH_SHADOW: Color = Color("#0e1118")
const COLOR_HP_NOTCH_DARK: Color = Color(0.03, 0.04, 0.08, 1.0)


const COLOR_POPUP_DAMAGE: Color = Color("#f87171")
const COLOR_POPUP_CRIT: Color = Color("#fbbf24")
const COLOR_POPUP_MISS: Color = Color("#cbd5e1")
const COLOR_POPUP_HEAL: Color = Color("#4ade80")
const COLOR_POPUP_SKILL_GOLD: Color = Color("#fde047")
const COLOR_POPUP_SKILL_CYAN: Color = Color("#38bdf8")

const COLOR_SHOCKWAVE_CRIT: Color = Color(1.0, 0.80, 0.30, 0.92)
const COLOR_SHOCKWAVE_CRIT_CORE: Color = Color(1.0, 0.96, 0.84, 0.78)
const COLOR_SHOCKWAVE_HIT: Color = Color(1.0, 0.52, 0.42, 0.68)
const COLOR_SPAWN_RING: Color = Color(0.68, 0.89, 1.0, 0.92)
const COLOR_HEAL_AURA: Color = Color(0.42, 0.94, 0.58, 0.85)
const COLOR_SLASH_ARC: Color = Color(1.0, 0.93, 0.66, 0.92)
const COLOR_BOND_ROSE: Color = Color("#ff8fb8")
const BOND_SPARKLE_PULSE_DURATION: float = 0.34

# Class emblem / class-family visual identity tuning.
const CLASS_EMBLEM_POSITION: Vector3 = Vector3(0.43, HP_BAR_HEIGHT_OFFSET, 0.02)
const CLASS_EMBLEM_BACKING_HEIGHT: float = 0.20
const CLASS_EMBLEM_ICON_HEIGHT: float = 0.155
const CLASS_EMBLEM_RIGHT_RADIUS: float = 0.34
const GLINT_RIGHT_RADIUS: float = 0.24
const GLINT_HEIGHT_OFFSET: float = PEDESTAL_HEIGHT + TARGET_SPRITE_HEIGHT - 0.14
const BOSS_MARKER_Y_OFFSET: float = 0.16
const BOSS_MARKER_HEIGHT: float = 0.26
const DEFAULT_CAMERA_RIGHT: Vector3 = Vector3(0.707, 0.0, -0.707)
const CLASS_TRIM_RING_Y: float = 0.036
const GLINT_PERIOD: float = 4.6
const GLINT_WINDOW: float = 0.32
const FLIER_IDLE_HOVER_AMPLITUDE: float = 0.018

const COLOR_EMBLEM_SWORD: Color = Color("#f6c453")
const COLOR_EMBLEM_LANCE: Color = Color("#63b3ed")
const COLOR_EMBLEM_AXE: Color = Color("#fb923c")
const COLOR_EMBLEM_BOW: Color = Color("#4ade80")
const COLOR_EMBLEM_TOME: Color = Color("#a78bfa")
const COLOR_EMBLEM_SHIELD: Color = Color("#cbd5e1")
const COLOR_EMBLEM_BOOT: Color = Color("#2dd4bf")
const COLOR_EMBLEM_CLAW: Color = Color("#e879f9")
const COLOR_EMBLEM_BLADE: Color = Color("#fde68a")

# Status effect indicator badge tuning (mirrors the class emblem on the HP bar left).
const STATUS_BADGE_SIDE_OFFSET: float = CLASS_EMBLEM_RIGHT_RADIUS
const STATUS_BADGE_HEIGHT: float = 0.16
const STATUS_BADGE_CANVAS_SIZE: int = 24

const COLOR_STATUS_POISON: Color = Color("#a855f7")
const COLOR_STATUS_REGEN: Color = Color("#22c55e")
const COLOR_STATUS_GUARD_UP: Color = Color("#38bdf8")
const COLOR_STATUS_POWER_UP: Color = Color("#f59e0b")
const COLOR_STATUS_SLOW: Color = Color("#94a3b8")
const COLOR_STATUS_TORCH: Color = Color("#ffbe42")
const COLOR_STATUS_FALLBACK: Color = Color("#fbbf24")

const ATTACK_STYLE_SWORD: String = "sword"
const ATTACK_STYLE_AXE: String = "axe"
const ATTACK_STYLE_LANCE: String = "lance"
const ATTACK_STYLE_BOW: String = "bow"
const ATTACK_STYLE_TOME: String = "tome"
const ATTACK_STYLE_CLAW: String = "claw"

const PROCEDURAL_SIZE: int = 64

## 5x7 pixel-art uppercase bitmap glyphs used for procedural fallback emblems.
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

signal move_motion_finished(token: int)

## Static cache mapping resolved texture keys -> Texture2D.
static var _texture_cache: Dictionary = {}
static var _mini_scene_cache: Dictionary = {}
static var _acted_overlay_mat: StandardMaterial3D = null
static var _slash_arc_mesh: ArrayMesh = null
static var _contact_shadow_texture: ImageTexture = null
static var _dust_texture: ImageTexture = null
static var _emblem_backing_texture: ImageTexture = null
static var _glint_texture: ImageTexture = null
static var _boss_marker_texture: ImageTexture = null
static var _emblem_fallback_textures: Dictionary = {}
static var _status_badge_textures: Dictionary = {}

var unit_id: String = ""

var _built: bool = false
var _visual_root: Node3D = null
var _pedestal_mesh: MeshInstance3D = null
var _pedestal_mat: StandardMaterial3D = null
var _selection_ring: MeshInstance3D = null
var _selection_ring_mat: StandardMaterial3D = null
var _hover_ring: MeshInstance3D = null
var _contact_shadow: MeshInstance3D = null
var _contact_shadow_mat: StandardMaterial3D = null
var _class_trim_ring: MeshInstance3D = null
var _class_trim_mat: StandardMaterial3D = null
var _class_emblem_backing: Sprite3D = null
var _class_emblem_sprite: Sprite3D = null
var _glint_sprite: Sprite3D = null
var _boss_marker_sprite: Sprite3D = null
var _status_badge_sprite: Sprite3D = null
var _status_badge_id: String = ""
var _sprite_holder: Node3D = null
var _sprite: Sprite3D = null
var _model_node: Node3D = null
var _resolved_mini_key: String = ""
## How much higher or lower than usual everything above the head is, because the figure is tall or short.
var _overhead: float = 0.0
var _mini_retired_nodes: Array[Node] = []
var _mini_facing_tween: Tween = null
var _hp_bar_sprite: Sprite3D = null
var _hp_bar_image: Image = null
var _hp_bar_texture: ImageTexture = null

var tile_pos: Vector2i = Vector2i(-1, -1)
var _faction: String = "player"
var _is_alive: bool = true
## Drives the spent look. True only while the unit's own faction is moving (see _acted_display).
var _has_acted: bool = false
var _unit_has_acted: bool = false
var _acted_display: bool = true
var _selected: bool = false
var _hovered: bool = false
var _is_animating: bool = false
var _fog_hidden: bool = false
var _is_boss: bool = false
var _facing_world_dir: Vector3 = Vector3.ZERO
var _last_facing_camera_right: Vector3 = DEFAULT_CAMERA_RIGHT

var _bob_time: float = 0.0
var _bob_phase: float = 0.0
var _base_idle_speed: float = IDLE_BOB_SPEED
var _base_idle_sway: float = 0.010
var _idle_speed: float = IDLE_BOB_SPEED
var _idle_amplitude: float = IDLE_BOB_AMPLITUDE
var _idle_sway: float = 0.010
var _idle_breath_amplitude: float = IDLE_BREATH_SCALE_AMPLITUDE
var _idle_hover_amplitude: float = 0.0
var _glint_phase: float = 0.0
var _holder_settled: bool = false
var _active_popup_count: int = 0
var _anim_tweens: Array[Tween] = []

# Resolved appearance & class identity.
var _resolved_sprite_id: String = ""
var _resolved_character_id: String = ""
var _resolved_starting_class_id: String = ""
var _resolved_class_id: String = ""
var _resolved_class_family: String = ""
var _class_emblem_id: String = ""
var _class_emblem_accent: Color = COLOR_EMBLEM_SWORD
var _class_movement_type: String = "infantry"

# Animation speed scale (1.0 = authored durations, higher = faster).
var _animation_speed_scale: float = 1.0
var animation_speed_scale: float:
	get:
		return _animation_speed_scale
	set(value):
		_animation_speed_scale = clampf(value, 0.25, 4.0)
var _lunge_duration: float = LUNGE_TOTAL_TIME
var _dodge_duration: float = DODGE_TOTAL_TIME
var _attack_style_geometry: Dictionary = {}
var _attack_origin: Vector3 = Vector3.ZERO
var _attack_active: bool = false
var _last_attack_style: String = ""
var _attack_style_duration: float = 0.0
var _active_attack_vfx: Array[Node3D] = []
var _bond_aura: Node3D = null
var _bond_aura_mat: StandardMaterial3D = null
var _bond_glint_mat: StandardMaterial3D = null
var _bond_pulse_tween: Tween = null

# Grounded movement animation state.
var _move_token: int = 0
var _move_active: bool = false
var _move_points: Array[Vector3] = []
var _move_timing: Dictionary = {}
var _move_duration: float = 0.0
var _move_settle_duration: float = 0.0
var _move_total_duration: float = 0.0
var _move_cam_right: Vector3 = Vector3.RIGHT
var _move_puffs_emitted: int = 0
var _move_last_segment: int = -1
var _move_landed: bool = false

# Lunge / dodge / spawn animation state (driven by deterministic pose samplers).
var _lunge_origin: Vector3 = Vector3.ZERO
var _lunge_target_local: Vector3 = Vector3.ZERO
var _lunge_cam_right: Vector3 = Vector3.RIGHT
var _dodge_side: float = 1.0
var _dust_puff_serial: int = 0

var _cached_sprite_key: String = ""
var _last_hp: int = -1
var _last_max_hp: int = -1
var _last_hp_faction: String = ""
## What the bar shows now, as shares of the whole bar: the fill and the end of the pale rest.
## Both end at _last_hp / _last_max_hp.
var _hp_fill: float = 0.0
var _hp_rest: float = 0.0
var _hp_run_from: float = 0.0
var _hp_run_elapsed: float = 0.0
var _hp_rest_from: float = 0.0
var _hp_bar_running: bool = false


func _ready() -> void:
	_ensure_built()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_cleanup_bond_pulse()
		_cleanup_mini_nodes()


static func get_mini_glb_path(key: String) -> String:
	return "%s/mini_%s.glb" % [UNIT_MODEL_DIR, key.strip_edges().to_lower()]


static func clear_mini_cache() -> void:
	_mini_scene_cache.clear()


static func has_mini_glb(key: String) -> bool:
	var normalized: String = key.strip_edges().to_lower()
	if _mini_scene_cache.has(normalized):
		return _mini_scene_cache[normalized] is PackedScene
	var path: String = get_mini_glb_path(normalized)
	# Probe via ResourceLoader.exists first so missing/unimported .glb files never
	# emit load errors; misses are cached as null to avoid repeated disk probes.
	if not ResourceLoader.exists(path):
		_mini_scene_cache[normalized] = null
		return false
	var res: Resource = ResourceLoader.load(path)
	if res is PackedScene:
		_mini_scene_cache[normalized] = res as PackedScene
		return true
	_mini_scene_cache[normalized] = null
	return false


static func _get_mini_scene(key: String) -> PackedScene:
	var normalized: String = key.strip_edges().to_lower()
	if _mini_scene_cache.has(normalized):
		return _mini_scene_cache[normalized] as PackedScene
	if has_mini_glb(normalized):
		return _mini_scene_cache[normalized] as PackedScene
	return null


func get_has_3d_mini() -> bool:
	return _model_node != null and is_instance_valid(_model_node) and _model_node.visible


func get_resolved_mini_key() -> String:
	return _resolved_mini_key


func _process(delta: float) -> void:
	if not _built or not is_visible_in_tree():
		return

	if _hp_bar_running:
		_advance_hp_bar(delta)

	_update_camera_locked_offsets()
	_update_facing_for_camera_change()
	_bob_time += delta

	# Planted-foot idle: grounded classes keep holder y at zero; fliers get only
	# a tiny 0.018 wing-hover. Breathing is scale/sway only, never floaty.
	if _sprite_holder != null:
		if _is_alive and not _has_acted and not _is_animating:
			_holder_settled = false
			var phase: float = _bob_time * _idle_speed + _bob_phase
			var hover_y: float = 0.0
			if _idle_hover_amplitude > 0.0001:
				hover_y = sin(phase * 0.9) * _idle_hover_amplitude
			_sprite_holder.position = Vector3(0.0, hover_y, 0.0)
			_sprite_holder.rotation = Vector3(
				sin(phase * 0.42 + 0.2) * 0.006,
				0.0,
				sin(phase * 0.62 + 0.7) * _idle_sway
			)
			var breath: float = sin(phase * 1.18) * _idle_breath_amplitude
			_sprite_holder.scale = Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0 - breath * 0.5)
		elif _is_animating:
			_holder_settled = false
		elif not _holder_settled:
			var settle: float = minf(1.0, delta * 12.0)
			_sprite_holder.position = _sprite_holder.position.lerp(Vector3.ZERO, settle)
			_sprite_holder.rotation = _sprite_holder.rotation.lerp(Vector3.ZERO, settle)
			_sprite_holder.scale = _sprite_holder.scale.lerp(Vector3.ONE, settle)
			if (
				_sprite_holder.position.length_squared() < 0.000001
				and _sprite_holder.rotation.length_squared() < 0.000001
				and _sprite_holder.scale.distance_squared_to(Vector3.ONE) < 0.000001
			):
				_sprite_holder.position = Vector3.ZERO
				_sprite_holder.rotation = Vector3.ZERO
				_sprite_holder.scale = Vector3.ONE
				_holder_settled = true

	# Subtle golden pulse on the selection ring while selected.
	if _selection_ring != null and _selection_ring.visible:
		var pulse: float = 0.5 + 0.5 * sin(_bob_time * 5.0)
		var ring_scale: float = 1.0 + pulse * 0.06
		_selection_ring.scale = Vector3(ring_scale, 0.32, ring_scale)
		if _selection_ring_mat != null:
			_selection_ring_mat.emission_energy_multiplier = 1.35 + pulse * 0.65

	_update_idle_glint()


func setup(unit: UnitInstance, registry: DataRegistry, world_pos: Vector3) -> void:
	_ensure_built()
	_selected = false
	_hovered = false
	_is_animating = false
	_fog_hidden = false
	_cached_sprite_key = ""
	_last_hp = -1
	_last_max_hp = -1
	_last_hp_faction = ""
	reset_visual_state()

	if unit != null:
		_bob_phase = float(unit.unit_id.hash() & 0xFFFF) / 65535.0 * TAU
		var variant_seed: int = int(unit.unit_id.hash() & 0xFFFF)
		_base_idle_speed = IDLE_BOB_SPEED * (0.86 + float(variant_seed % 31) / 100.0)
		_base_idle_sway = 0.007 + float((variant_seed >> 11) % 20) / 2500.0
		_glint_phase = float((variant_seed >> 5) % 1000) / 1000.0 * GLINT_PERIOD
	else:
		_bob_phase = 0.0
		_base_idle_speed = IDLE_BOB_SPEED
		_base_idle_sway = 0.010
		_glint_phase = 0.0
	_idle_speed = _base_idle_speed
	_idle_amplitude = IDLE_BOB_AMPLITUDE
	_idle_sway = _base_idle_sway
	_idle_breath_amplitude = IDLE_BREATH_SCALE_AMPLITUDE
	_idle_hover_amplitude = 0.0

	sync_from_unit(unit, registry, world_pos, true)
	_update_ring_visibility()
	_update_camera_locked_offsets()


func sync_from_unit(
	unit: UnitInstance,
	registry: DataRegistry,
	world_pos: Vector3,
	snap_position: bool = true
) -> void:
	if unit == null:
		return
	_ensure_built()

	unit_id = unit.unit_id
	if unit_id != "":
		name = "UnitView_%s" % unit_id

	_faction = unit.faction
	_is_alive = unit.alive
	_unit_has_acted = unit.has_acted
	_has_acted = _unit_has_acted and _acted_display
	tile_pos = unit.pos

	# Resolve appearance & class identity; starting class is part of the key so
	# class changes (and rollbacks) live-update the sprite, emblem and family trim.
	var char_def: CharacterDef = registry.get_character_def(unit.character_id) if registry != null else null
	var starting_class_id: String = char_def.starting_class_id if char_def != null else ""
	var class_def: ClassDef = registry.get_class_def(unit.active_class_id) if registry != null else null
	var class_sprite_id: String = class_def.sprite_id if class_def != null else ""
	var desired_key: String = "%s|%s|%s|%s|%s|%s" % [
		unit.character_id,
		unit.sprite_id,
		unit.active_class_id,
		starting_class_id,
		class_sprite_id,
		unit.faction,
	]
	if desired_key != _cached_sprite_key:
		_cached_sprite_key = desired_key
		var appearance: Dictionary = _resolve_appearance(unit, registry)
		_resolved_sprite_id = String(appearance.get("sprite_id", ""))
		_resolved_character_id = unit.character_id
		_resolved_starting_class_id = starting_class_id
		_resolved_class_id = unit.active_class_id
		_resolved_class_family = _resolve_class_family(class_def, unit.active_class_id)
		_class_emblem_id = "cat_%s_%s" % [
			_resolved_class_family,
			unit.active_class_id if unit.active_class_id != "" else "unclassed",
		]
		_class_emblem_accent = _get_class_family_accent(_resolved_class_family)
		_class_movement_type = class_def.movement_type if class_def != null else "infantry"
		_apply_class_movement_profile(_resolved_class_family, _class_movement_type)
		var appearance_tex: Texture2D = appearance.get("texture") as Texture2D
		_apply_sprite_texture(appearance_tex)
		_apply_class_identity(_resolved_class_family, _class_emblem_accent)
		_update_class_identity_visibility()

	# Mount or swap optional 3D tabletop miniature while preserving the 2D sprite
	# texture resolution above for compatibility and seamless fallback.
	_sync_3d_mini(unit, registry)

	# Update floating HP bar from read-only unit queries.
	var max_hp: int = unit.get_max_hp(registry)
	_update_hp_bar(unit.hp, max_hp, unit.faction)
	_sync_status_badge_from_unit(unit)

	# A hard sync (rollback / undo / fast forward) always cancels any in-flight motion
	# so transforms and contact shadow return to a pristine idle state.
	if snap_position and (_is_animating or _move_active):
		_cancel_active_animation()

	# Restore full visual transform when alive (supports rollback/undo cleanly).
	if snap_position and _model_node != null and is_instance_valid(_model_node):
		_reset_mini_facing_immediate()
	_apply_fog_visibility()
	_reset_contact_shadow_style()
	if _is_alive:
		if not _is_animating:
			_reset_unit_transforms()
			_holder_settled = false
			if _sprite != null:
				_sprite.modulate = _get_base_sprite_modulate()
		if _hp_bar_sprite != null:
			_hp_bar_sprite.modulate = Color.WHITE
	else:
		_reset_unit_transforms()
		_holder_settled = false
		if _sprite != null:
			_sprite.modulate = _get_base_sprite_modulate()
		if _hp_bar_sprite != null:
			_hp_bar_sprite.modulate = Color.WHITE

	_apply_faction_and_acted_style()
	_update_ring_visibility()
	_update_camera_locked_offsets()

	if snap_position:
		position = world_pos


func reset_visual_state() -> void:
	_ensure_built()
	_cancel_active_animation()
	_is_animating = false
	_holder_settled = false
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _model_node != null and is_instance_valid(_model_node):
		_reset_mini_facing_immediate()
	_refresh_3d_mini_state()
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	if _hp_bar_sprite != null:
		_hp_bar_sprite.modulate = Color.WHITE
	_apply_fog_visibility()


func _reset_unit_transforms() -> void:
	if _visual_root != null:
		_visual_root.position = Vector3.ZERO
		_visual_root.rotation = Vector3.ZERO
		_visual_root.scale = Vector3.ONE
	if _sprite_holder != null:
		_sprite_holder.position = Vector3.ZERO
		_sprite_holder.rotation = Vector3.ZERO
		_sprite_holder.scale = Vector3.ONE


func _reset_contact_shadow_style() -> void:
	if _contact_shadow != null:
		_contact_shadow.scale = Vector3.ONE
	if _contact_shadow_mat != null:
		var col: Color = _contact_shadow_mat.albedo_color
		col.a = CONTACT_SHADOW_ALPHA
		_contact_shadow_mat.albedo_color = col


func _update_contact_shadow_visibility() -> void:
	if _contact_shadow != null:
		_contact_shadow.visible = _is_alive and not _fog_hidden


func set_fog_hidden(hidden: bool) -> void:
	_ensure_built()
	if _fog_hidden == hidden:
		return
	_fog_hidden = hidden
	_apply_fog_visibility()


func is_fog_hidden() -> bool:
	return _fog_hidden


func set_boss_marker(is_boss: bool) -> void:
	_ensure_built()
	_is_boss = is_boss
	_update_boss_marker_visibility()


func is_boss_marker_visible() -> bool:
	_ensure_built()
	return _boss_marker_sprite != null and _boss_marker_sprite.visible


func set_status_badge(status_id: String) -> void:
	_ensure_built()
	var normalized_id: String = status_id.strip_edges().to_lower()
	_status_badge_id = normalized_id
	if _status_badge_sprite != null:
		if normalized_id != "":
			_status_badge_sprite.texture = _get_status_badge_texture(normalized_id)
		_status_badge_sprite.visible = normalized_id != "" and _is_alive and not _fog_hidden


func get_status_badge_id() -> String:
	return _status_badge_id


func is_status_badge_visible() -> bool:
	_ensure_built()
	return _status_badge_sprite != null and _status_badge_sprite.visible


func _sync_status_badge_from_unit(unit: UnitInstance) -> void:
	var primary_status_id: String = ""
	if unit != null:
		var raw_statuses: Variant = unit.get("status_effects")
		if raw_statuses is Array:
			for entry: Variant in (raw_statuses as Array):
				if entry is Dictionary:
					var status_id: String = String((entry as Dictionary).get("id", ""))
					if status_id != "":
						primary_status_id = status_id
						break
				elif entry is String:
					var string_id: String = String(entry)
					if string_id != "":
						primary_status_id = string_id
						break
	set_status_badge(primary_status_id)


func _update_status_badge_visibility() -> void:
	if _status_badge_sprite != null:
		_status_badge_sprite.visible = _status_badge_id != "" and _is_alive and not _fog_hidden


func get_tile_pos() -> Vector2i:
	return tile_pos


func is_hostile_to_player() -> bool:
	return _faction != "player" and _faction != "ally" and _faction != ""


func get_resolved_sprite_id() -> String:
	return _resolved_sprite_id


func get_resolved_character_id() -> String:
	return _resolved_character_id


func get_resolved_starting_class_id() -> String:
	return _resolved_starting_class_id


func get_resolved_class_id() -> String:
	return _resolved_class_id


func get_class_family_id() -> String:
	return _resolved_class_family


func get_class_emblem_id() -> String:
	return _class_emblem_id


func get_class_movement_type() -> String:
	return _class_movement_type


func get_last_attack_style() -> String:
	return _last_attack_style


func get_attack_style_duration() -> float:
	return _attack_style_duration


func _apply_fog_visibility() -> void:
	visible = _is_alive and not _fog_hidden
	if _selection_ring != null or _hover_ring != null:
		_update_ring_visibility()
	if _hp_bar_sprite != null:
		_hp_bar_sprite.visible = not _fog_hidden
	_update_contact_shadow_visibility()
	_update_3d_mini_visibility()
	_update_class_identity_visibility()
	if not _is_alive or _fog_hidden:
		if _glint_sprite != null:
			_glint_sprite.visible = false


static func _resolve_class_family(class_def: ClassDef, active_class_id: String) -> String:
	var movement: String = class_def.movement_type if class_def != null else "infantry"
	if movement == "armored":
		return "shield"
	if movement == "flier":
		return "boot"
	if class_def != null:
		for category: String in class_def.weapon_categories:
			match category:
				"sword", "lance", "axe", "bow", "tome":
					return category
				_:
					pass
		for tag: String in class_def.tags:
			if tag == "monster" or tag == "beast" or tag == "claw":
				return "claw"
	var lower_id: String = active_class_id.to_lower()
	for keyword: String in ["goblin", "skeleton", "wyvern", "beast", "monster", "claw"]:
		if lower_id.contains(keyword):
			return "claw"
	if class_def == null:
		return "sword"
	return "shield"


static func _get_class_family_accent(family: String) -> Color:
	match family:
		"sword":
			return COLOR_EMBLEM_SWORD
		"lance":
			return COLOR_EMBLEM_LANCE
		"axe":
			return COLOR_EMBLEM_AXE
		"bow":
			return COLOR_EMBLEM_BOW
		"tome":
			return COLOR_EMBLEM_TOME
		"shield":
			return COLOR_EMBLEM_SHIELD
		"boot":
			return COLOR_EMBLEM_BOOT
		"claw":
			return COLOR_EMBLEM_CLAW
		_:
			return COLOR_EMBLEM_BLADE


func _apply_class_movement_profile(family: String, movement: String) -> void:
	_class_movement_type = movement
	_idle_hover_amplitude = FLIER_IDLE_HOVER_AMPLITUDE if movement == "flier" else 0.0
	var speed_mult: float = 1.0
	var breath_mult: float = 1.0
	var sway_mult: float = 1.0
	match movement:
		"armored":
			speed_mult = 0.82
			breath_mult = 1.05
			sway_mult = 0.85
		"cavalry":
			speed_mult = 1.12
			breath_mult = 1.12
			sway_mult = 1.0
		"flier":
			speed_mult = 1.22
			breath_mult = 1.0
			sway_mult = 1.15
		_:
			pass
	if family == "tome":
		speed_mult *= 0.95
		breath_mult *= 1.08
	_idle_speed = _base_idle_speed * speed_mult
	_idle_sway = clampf(_base_idle_sway * sway_mult, 0.004, 0.016)
	_idle_breath_amplitude = IDLE_BREATH_SCALE_AMPLITUDE * breath_mult


func _apply_class_identity(family: String, accent: Color) -> void:
	var icon_tex: Texture2D = _get_class_emblem_icon_texture(family, accent)
	if _class_emblem_sprite != null:
		_class_emblem_sprite.texture = icon_tex
		if icon_tex != null:
			_class_emblem_sprite.pixel_size = CLASS_EMBLEM_ICON_HEIGHT / float(maxi(1, icon_tex.get_height()))
		_class_emblem_sprite.modulate = Color.WHITE
	if _class_emblem_backing != null:
		var backing_tex: Texture2D = _get_emblem_backing_texture()
		_class_emblem_backing.texture = backing_tex
		if backing_tex != null:
			_class_emblem_backing.pixel_size = CLASS_EMBLEM_BACKING_HEIGHT / float(maxi(1, backing_tex.get_height()))
		_class_emblem_backing.modulate = Color(accent.r, accent.g, accent.b, 0.96)
	if _glint_sprite != null:
		var glint_tex: Texture2D = _get_glint_texture()
		_glint_sprite.texture = glint_tex
		if glint_tex != null:
			_glint_sprite.pixel_size = 0.22 / float(maxi(1, glint_tex.get_height()))
	_apply_class_trim_ring(family, accent)


func _apply_class_trim_ring(family: String, accent: Color) -> void:
	if _class_trim_ring == null:
		return
	var torus: TorusMesh = _class_trim_ring.mesh as TorusMesh
	if torus != null:
		var inner_r: float = 0.392
		var outer_r: float = 0.414
		var y_off: float = CLASS_TRIM_RING_Y
		var ring_scale: Vector3 = Vector3(1.0, 0.22, 1.0)
		match family:
			"shield":
				inner_r = 0.385
				outer_r = 0.438
				y_off = 0.034
				ring_scale = Vector3(1.0, 0.30, 1.0)
			"lance":
				inner_r = 0.392
				outer_r = 0.424
				y_off = 0.035
				ring_scale = Vector3(1.0, 0.24, 1.14)
			"axe":
				inner_r = 0.386
				outer_r = 0.425
				y_off = 0.033
				ring_scale = Vector3(1.0, 0.28, 1.0)
			"bow":
				inner_r = 0.396
				outer_r = 0.418
				y_off = 0.037
				ring_scale = Vector3(1.0, 0.20, 1.0)
			"boot":
				inner_r = 0.374
				outer_r = 0.398
				y_off = 0.044
				ring_scale = Vector3(0.92, 0.18, 1.12)
			_:
				inner_r = 0.392
				outer_r = 0.416
				y_off = 0.036
				ring_scale = Vector3(1.0, 0.22, 1.0)
		torus.inner_radius = inner_r
		torus.outer_radius = outer_r
		_class_trim_ring.position = Vector3(0.0, y_off, 0.0)
		_class_trim_ring.scale = ring_scale
	if _class_trim_mat != null:
		_class_trim_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.62)
		_class_trim_mat.emission = accent
		_class_trim_mat.emission_energy_multiplier = 0.85


func _update_class_identity_visibility() -> void:
	var show_identity: bool = _is_alive and not _fog_hidden
	if _class_emblem_backing != null:
		_class_emblem_backing.visible = show_identity
	if _class_emblem_sprite != null:
		_class_emblem_sprite.visible = show_identity
	if _class_trim_ring != null:
		_class_trim_ring.visible = show_identity
	if _glint_sprite != null and not show_identity:
		_glint_sprite.visible = false
	_update_3d_mini_visibility()
	_update_boss_marker_visibility()
	_update_status_badge_visibility()


func _update_boss_marker_visibility() -> void:
	if _boss_marker_sprite != null:
		_boss_marker_sprite.visible = _is_boss and _is_alive and not _fog_hidden


func _update_idle_glint() -> void:
	if _glint_sprite == null:
		return
	if not _is_alive or _fog_hidden or _is_animating or _has_acted:
		if _glint_sprite.visible:
			_glint_sprite.visible = false
		return
	var cycle: float = fposmod(_bob_time + _glint_phase, GLINT_PERIOD)
	if cycle < GLINT_WINDOW:
		var u: float = cycle / GLINT_WINDOW
		var alpha: float = sin(u * PI)
		var accent: Color = _class_emblem_accent
		_glint_sprite.visible = true
		_glint_sprite.modulate = Color(
			minf(1.0, accent.r * 1.15 + 0.10),
			minf(1.0, accent.g * 1.15 + 0.10),
			minf(1.0, accent.b * 1.15 + 0.10),
			alpha * 0.86
		)
		_glint_sprite.scale = Vector3.ONE * (0.55 + 0.45 * alpha)
	elif _glint_sprite.visible:
		_glint_sprite.visible = false


func _get_class_emblem_icon_texture(family: String, accent: Color) -> Texture2D:
	var icon_name: String = ""
	match family:
		"sword":
			icon_name = "icon_sign_sword"
		"lance":
			icon_name = "icon_sign_lance"
		"axe":
			icon_name = "icon_sign_axe"
		"bow":
			icon_name = "icon_sign_bow"
		"tome":
			icon_name = "icon_sign_tome"
		"shield":
			icon_name = "icon_shield"
		"boot":
			icon_name = "icon_boot"
		_:
			icon_name = ""
	if icon_name != "":
		var tex: Texture2D = _get_or_load_cached_path("res://assets/icons/%s.png" % icon_name)
		if tex != null:
			return tex
	var cache_key: String = "__emblem_family:%s:%s" % [family, accent.to_html(false)]
	if _emblem_fallback_textures.has(cache_key):
		return _emblem_fallback_textures[cache_key] as Texture2D
	var fallback: ImageTexture = _build_class_emblem_texture(family, accent)
	_emblem_fallback_textures[cache_key] = fallback
	return fallback


static func _build_class_emblem_texture(family: String, accent: Color) -> ImageTexture:
	var size: int = 48
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center: float = float(size - 1) * 0.5
	var dark: Color = Color(0.08, 0.09, 0.14, 1.0)
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = float(x) - center
			var dy: float = float(y) - center
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= 20.5:
				if dist > 17.5:
					img.set_pixel(x, y, dark)
				elif dist > 15.5:
					img.set_pixel(x, y, accent)
				else:
					img.set_pixel(x, y, accent.darkened(0.52))
	var initial: String = family.substr(0, 1).to_upper()
	var glyph_rows: Array = GLYPHS_5X7.get(initial, GLYPHS_5X7["?"]) as Array
	var scale_px: int = 2
	var glyph_w: int = 5 * scale_px
	var glyph_h: int = 7 * scale_px
	var start_x: int = (size - glyph_w) / 2
	var start_y: int = (size - glyph_h) / 2
	for gy: int in range(7):
		var row_str: String = String(glyph_rows[gy])
		for gx: int in range(5):
			if row_str.substr(gx, 1) == "1":
				for sy: int in range(scale_px):
					for sx: int in range(scale_px):
						var px: int = start_x + gx * scale_px + sx
						var py: int = start_y + gy * scale_px + sy
						if px >= 0 and px < size and py >= 0 and py < size:
							img.set_pixel(px, py, Color(0.98, 0.99, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


static func get_status_color(status_id: String) -> Color:
	match status_id.strip_edges().to_lower():
		"poison":
			return COLOR_STATUS_POISON
		"regen":
			return COLOR_STATUS_REGEN
		"guard_up":
			return COLOR_STATUS_GUARD_UP
		"power_up":
			return COLOR_STATUS_POWER_UP
		"slow":
			return COLOR_STATUS_SLOW
		"torch":
			return COLOR_STATUS_TORCH
		_:
			return COLOR_STATUS_FALLBACK


static func _status_badge_glyph(status_id: String) -> String:
	match status_id:
		"poison":
			return "P"
		"regen":
			return "R"
		"guard_up":
			return "G"
		"power_up":
			return "B"
		"slow":
			return "S"
		"torch":
			return "T"
		_:
			var upper: String = status_id.substr(0, 1).to_upper()
			return upper if GLYPHS_5X7.has(upper) else "?"


static func _get_status_badge_texture(status_id: String) -> Texture2D:
	var cache_key: String = status_id.strip_edges().to_lower()
	if cache_key == "":
		cache_key = "unknown"
	var cached: Variant = _status_badge_textures.get(cache_key)
	if cached is Texture2D:
		return cached as Texture2D
	var tex: ImageTexture = _build_status_badge_texture(cache_key, get_status_color(cache_key))
	_status_badge_textures[cache_key] = tex
	return tex


static func _build_status_badge_texture(status_id: String, accent: Color) -> ImageTexture:
	var size: int = STATUS_BADGE_CANVAS_SIZE
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center: float = float(size - 1) * 0.5
	var dark_outline: Color = Color(0.05, 0.06, 0.10, 1.0)
	var accent_hi: Color = accent.lightened(0.18)
	var accent_dark: Color = accent.darkened(0.16)
	var interior: Color = accent.darkened(0.62)
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = float(x) - center
			var dy: float = float(y) - center
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= 11.2:
				if dist > 10.1:
					img.set_pixel(x, y, dark_outline)
				elif dist > 9.0:
					img.set_pixel(x, y, accent_hi if dy < -2.0 else accent)
				elif dist > 8.1:
					img.set_pixel(x, y, accent_dark)
				else:
					img.set_pixel(x, y, interior)
	var glyph_rows: Array = GLYPHS_5X7.get(_status_badge_glyph(status_id), GLYPHS_5X7["?"]) as Array
	var scale_px: int = 2
	var glyph_w: int = 5 * scale_px
	var glyph_h: int = 7 * scale_px
	var start_x: int = (size - glyph_w) / 2
	var start_y: int = (size - glyph_h) / 2
	var glyph_col: Color = Color(0.98, 0.99, 1.0, 1.0)
	for gy: int in range(7):
		var row_str: String = String(glyph_rows[gy])
		for gx: int in range(5):
			if row_str.substr(gx, 1) == "1":
				for sy: int in range(scale_px):
					for sx: int in range(scale_px):
						var px: int = start_x + gx * scale_px + sx
						var py: int = start_y + gy * scale_px + sy
						if px >= 0 and px < size and py >= 0 and py < size:
							var gdx: float = float(px) - center
							var gdy: float = float(py) - center
							if sqrt(gdx * gdx + gdy * gdy) <= 8.4:
								img.set_pixel(px, py, glyph_col)
	return ImageTexture.create_from_image(img)


static func _get_emblem_backing_texture() -> ImageTexture:
	if _emblem_backing_texture != null:
		return _emblem_backing_texture
	var size: int = 64
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	var center: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = float(x) - center
			var dy: float = float(y) - center
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= 30.0:
				if dist > 27.0:
					img.set_pixel(x, y, Color(0.28, 0.28, 0.28, 0.95))
				elif dist > 25.2:
					img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.98))
				else:
					img.set_pixel(x, y, Color(0.86, 0.86, 0.86, 0.90))
	_emblem_backing_texture = ImageTexture.create_from_image(img)
	return _emblem_backing_texture


static func _get_glint_texture() -> ImageTexture:
	if _glint_texture != null:
		return _glint_texture
	var size: int = 40
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	var center: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var nx: float = (float(x) - center) / center
			var ny: float = (float(y) - center) / center
			var radial: float = clampf(1.0 - sqrt(nx * nx + ny * ny) * 1.9, 0.0, 1.0)
			var core: float = radial * radial
			var ray_h: float = clampf(1.0 - absf(ny) * 13.0, 0.0, 1.0) * clampf(1.0 - absf(nx), 0.0, 1.0)
			var ray_v: float = clampf(1.0 - absf(nx) * 13.0, 0.0, 1.0) * clampf(1.0 - absf(ny), 0.0, 1.0)
			var a: float = clampf(maxf(core, maxf(ray_h, ray_v)), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_glint_texture = ImageTexture.create_from_image(img)
	return _glint_texture


static func _get_boss_marker_texture() -> ImageTexture:
	if _boss_marker_texture != null:
		return _boss_marker_texture
	var size: int = 64
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center: Vector2 = Vector2(float(size - 1) * 0.5, float(size - 1) * 0.5)
	var col_outline: Color = Color(0.16, 0.04, 0.05, 1.0)
	var col_crimson: Color = Color("#b91c1c")
	var col_crimson_hi: Color = Color("#ef4444")
	var col_crimson_dark: Color = Color("#7f1d1d")
	var col_gold: Color = Color("#fbbf24")
	var col_gold_hi: Color = Color("#fde68a")
	var col_gold_dark: Color = Color("#b45309")
	var crown_outer: Array[Vector2] = [
		Vector2(13.0, 47.0), Vector2(9.0, 22.0), Vector2(23.0, 33.0),
		Vector2(31.5, 13.0), Vector2(40.0, 33.0), Vector2(54.0, 22.0),
		Vector2(50.0, 47.0),
	]
	var crown_inner: Array[Vector2] = [
		Vector2(16.0, 44.0), Vector2(13.0, 26.5), Vector2(24.0, 35.5),
		Vector2(31.5, 18.0), Vector2(39.0, 35.5), Vector2(50.0, 26.5),
		Vector2(47.0, 44.0),
	]
	var gem_centers: Array[Vector2] = [
		Vector2(11.5, 24.5), Vector2(31.5, 16.0), Vector2(51.5, 24.5),
	]
	for y: int in range(size):
		for x: int in range(size):
			var p: Vector2 = Vector2(float(x), float(y))
			var d: float = p.distance_to(center)
			if d <= 30.0:
				if d > 27.2:
					img.set_pixel(x, y, col_outline)
				elif d > 23.4:
					img.set_pixel(x, y, col_gold_hi if p.y < center.y - 9.0 else col_gold)
				elif d > 21.2:
					img.set_pixel(x, y, col_gold_dark)
				else:
					var shade: float = clampf(d / 22.0, 0.0, 1.0)
					img.set_pixel(x, y, col_crimson_hi.lerp(col_crimson, shade * 0.85))
			if _point_in_polygon(p, crown_outer):
				img.set_pixel(x, y, col_outline)
			if _point_in_polygon(p, crown_inner):
				var highlight: bool = (p.x < center.x - 2.0 and p.y < 38.0)
				var crown_col: Color = col_gold_hi if highlight else col_gold
				img.set_pixel(x, y, crown_col)
	for gem: Vector2 in gem_centers:
		for y: int in range(size):
			for x: int in range(size):
				var gp: Vector2 = Vector2(float(x), float(y))
				var gd: float = gp.distance_to(gem)
				if gd <= 2.8:
					if gd > 2.0:
						img.set_pixel(x, y, col_outline)
					elif gd > 1.2:
						img.set_pixel(x, y, col_crimson_hi if gp.x < gem.x else col_crimson)
					else:
						img.set_pixel(x, y, col_crimson_dark)
	_boss_marker_texture = ImageTexture.create_from_image(img)
	return _boss_marker_texture


static func _point_in_polygon(point: Vector2, polygon: Array[Vector2]) -> bool:
	var n: int = polygon.size()
	if n < 3:
		return false
	var inside: bool = false
	var j: int = n - 1
	for i: int in range(n):
		var pi: Vector2 = polygon[i]
		var pj: Vector2 = polygon[j]
		if (
			((pi.y > point.y) != (pj.y > point.y))
			and point.x < (pj.x - pi.x) * (point.y - pi.y) / (pj.y - pi.y) + pi.x
		):
			inside = not inside
		j = i
	return inside


static func _compute_sprite_candidates(unit: UnitInstance, registry: DataRegistry) -> Dictionary:
	var char_def: CharacterDef = registry.get_character_def(unit.character_id) if registry != null else null
	var starting_class_id: String = char_def.starting_class_id if char_def != null else ""
	var class_def: ClassDef = registry.get_class_def(unit.active_class_id) if registry != null else null
	var active_class_sprite: String = ""
	if class_def != null and class_def.sprite_id != "":
		active_class_sprite = class_def.sprite_id
	var convention_sprite: String = "class_%s" % unit.active_class_id if unit.active_class_id != "" else ""
	var class_changed: bool = (
		starting_class_id != ""
		and unit.active_class_id != ""
		and unit.active_class_id != starting_class_id
	)
	var candidates: Array[String] = []
	if class_changed:
		if active_class_sprite != "":
			candidates.append(active_class_sprite)
		if convention_sprite != "" and not candidates.has(convention_sprite):
			candidates.append(convention_sprite)
	else:
		if unit.sprite_id != "":
			candidates.append(unit.sprite_id)
		var fallback_class_sprite: String = active_class_sprite if active_class_sprite != "" else convention_sprite
		if fallback_class_sprite != "" and not candidates.has(fallback_class_sprite):
			candidates.append(fallback_class_sprite)
		if convention_sprite != "" and not candidates.has(convention_sprite):
			candidates.append(convention_sprite)
	return {
		"candidates": candidates,
		"starting_class_id": starting_class_id,
		"active_class_sprite": active_class_sprite if active_class_sprite != "" else convention_sprite,
		"class_changed": class_changed,
	}


static func _resolve_appearance(unit: UnitInstance, registry: DataRegistry) -> Dictionary:
	var choice: Dictionary = _compute_sprite_candidates(unit, registry)
	var candidates: Array = choice.get("candidates", []) as Array
	var mod_dirs: Array[String] = _collect_mod_pack_dirs(registry)
	for raw_cid: Variant in candidates:
		var cid: String = String(raw_cid)
		if cid == "":
			continue
		var res_tex: Texture2D = _get_or_load_cached_path("res://assets/sprites/%s.png" % cid)
		if res_tex != null:
			return {
				"sprite_id": cid,
				"texture": res_tex,
				"starting_class_id": String(choice.get("starting_class_id", "")),
			}
		for mod_dir: String in mod_dirs:
			var mod_tex: Texture2D = _get_or_load_cached_path("%s/assets/sprites/%s.png" % [mod_dir, cid])
			if mod_tex != null:
				return {
					"sprite_id": cid,
					"texture": mod_tex,
					"starting_class_id": String(choice.get("starting_class_id", "")),
				}
	# Procedural monogram fallback.
	var initial_source: String = unit.active_class_id
	if initial_source == "":
		initial_source = unit.display_name
	var initial: String = initial_source.substr(0, 1).to_upper() if initial_source != "" else "?"
	if not GLYPHS_5X7.has(initial):
		initial = "?"
	var proc_key: String = "__proc:%s:%s" % [unit.faction, initial]
	var proc_tex: Texture2D = _texture_cache.get(proc_key) as Texture2D
	if proc_tex == null:
		proc_tex = _build_procedural_emblem(unit.faction, initial)
		_texture_cache[proc_key] = proc_tex
	return {
		"sprite_id": "__proc_%s_%s" % [unit.faction, initial],
		"texture": proc_tex,
		"starting_class_id": String(choice.get("starting_class_id", "")),
	}


func _resolve_mini_key(unit: UnitInstance, registry: DataRegistry) -> String:
	if unit == null:
		return ""
	var active_cls: String = unit.active_class_id.strip_edges().to_lower()
	var char_def: CharacterDef = registry.get_character_def(unit.character_id) if registry != null else null
	var own_key: String = unit.get_model_key(char_def)
	var starting_class_id: String = char_def.starting_class_id if char_def != null else ""
	var is_class_changed: bool = (
		starting_class_id != ""
		and unit.active_class_id != ""
		and unit.active_class_id != starting_class_id
	)
	if not is_class_changed and own_key != "" and has_mini_glb(own_key):
		return own_key
	if active_cls != "" and has_mini_glb(active_cls):
		return active_cls
	var fallback_key: String = String(MINI_CLASS_FALLBACKS.get(active_cls, ""))
	if fallback_key != "" and has_mini_glb(fallback_key):
		return fallback_key
	return ""


func _sync_3d_mini(unit: UnitInstance, registry: DataRegistry) -> void:
	var resolved_key: String = _resolve_mini_key(unit, registry)
	if resolved_key != _resolved_mini_key or (resolved_key != "" and _model_node == null):
		_dispose_model_node()
		_resolved_mini_key = resolved_key
		if resolved_key != "":
			var scene: PackedScene = _get_mini_scene(resolved_key)
			if scene != null:
				var inst: Node = scene.instantiate()
				var node: Node3D = inst as Node3D
				if node == null:
					if inst != null:
						inst.free()
				elif _sprite_holder != null:
					node.name = "MiniModel"
					node.position = Vector3(0.0, PEDESTAL_HEIGHT, 0.0)
					node.rotation = Vector3.ZERO
					node.scale = Vector3.ONE * FigureSizes.board(resolved_key)
					_enable_mini_mesh_shadows(node)
					_sprite_holder.add_child(node)
					_model_node = node
				else:
					node.free()
		_lift_what_is_overhead()
	_refresh_3d_mini_state()


func _lift_what_is_overhead() -> void:
	_overhead = (FigureSizes.board(_resolved_mini_key) - 1.0) * TARGET_SPRITE_HEIGHT if _model_node != null else 0.0
	if _hp_bar_sprite != null:
		_hp_bar_sprite.position.y = HP_BAR_HEIGHT_OFFSET + _overhead
	if _boss_marker_sprite != null:
		_boss_marker_sprite.position.y = HP_BAR_HEIGHT_OFFSET + BOSS_MARKER_Y_OFFSET + _overhead
	_update_camera_locked_offsets()


func _refresh_3d_mini_state() -> void:
	if _sprite != null:
		_sprite.visible = _model_node == null
	if _model_node != null and is_instance_valid(_model_node):
		_model_node.visible = _is_alive and not _fog_hidden
		_apply_mini_acted_overlay()


## Turns the spent look on or off. The board turns it on only for the faction that is moving,
## because a unit's acted flag is not cleared until its own next phase.
func set_acted_display(enabled: bool) -> void:
	_acted_display = enabled
	var shown: bool = _unit_has_acted and enabled
	if shown == _has_acted:
		return
	_has_acted = shown
	_apply_faction_and_acted_style()


func _update_3d_mini_visibility() -> void:
	if _model_node != null and is_instance_valid(_model_node):
		_model_node.visible = _is_alive and not _fog_hidden


func _apply_mini_acted_overlay() -> void:
	if _model_node == null or not is_instance_valid(_model_node):
		return
	var overlay: Material = _get_acted_overlay_material() if _has_acted else null
	_apply_mini_overlay_recursive(_model_node, overlay)


func _apply_mini_overlay_recursive(node: Node, overlay: Material) -> void:
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null:
		mesh_inst.material_overlay = overlay
	for child: Node in node.get_children():
		_apply_mini_overlay_recursive(child, overlay)


static func _get_acted_overlay_material() -> StandardMaterial3D:
	if _acted_overlay_mat == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.18, 0.24, 0.34)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_acted_overlay_mat = mat
	return _acted_overlay_mat


func _enable_mini_mesh_shadows(node: Node) -> void:
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child: Node in node.get_children():
		_enable_mini_mesh_shadows(child)


func _compute_mini_yaw_toward(target_world_pos: Vector3) -> float:
	if _model_node == null or not is_instance_valid(_model_node):
		return 0.0
	var self_pos: Vector3 = global_position if is_inside_tree() else position
	var delta: Vector3 = target_world_pos - self_pos
	return _compute_mini_yaw_for_flat_dir(Vector3(delta.x, 0.0, delta.z))


func _compute_mini_yaw_for_flat_dir(flat_world_dir: Vector3) -> float:
	var flat: Vector3 = Vector3(flat_world_dir.x, 0.0, flat_world_dir.z)
	if flat.length_squared() < 0.000001:
		return 0.0
	flat = flat.normalized()
	if is_inside_tree():
		flat = global_transform.basis.inverse() * flat
		flat.y = 0.0
		if flat.length_squared() < 0.000001:
			return 0.0
		flat = flat.normalized()
	return atan2(flat.x, flat.z)


func _turn_mini_toward_yaw(target_yaw: float, duration: float = 0.12) -> void:
	if _model_node == null or not is_instance_valid(_model_node):
		return
	_kill_mini_facing_tween()
	var end_rotation: Vector3 = Vector3(0.0, target_yaw, 0.0)
	if not is_inside_tree() or duration <= 0.0001:
		_model_node.rotation = end_rotation
		return
	var turn_time: float = duration / clampf(animation_speed_scale, 0.25, 4.0)
	var tw: Tween = _model_node.create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_model_node, "rotation", end_rotation, turn_time)
	_mini_facing_tween = tw


func _reset_mini_facing_immediate() -> void:
	_kill_mini_facing_tween()
	if _model_node != null and is_instance_valid(_model_node):
		_model_node.rotation = Vector3.ZERO


func _kill_mini_facing_tween() -> void:
	if _mini_facing_tween != null and _mini_facing_tween.is_valid():
		_mini_facing_tween.kill()
	_mini_facing_tween = null


func _dispose_model_node() -> void:
	_kill_mini_facing_tween()
	if _model_node != null and is_instance_valid(_model_node):
		var parent_node: Node = _model_node.get_parent()
		if parent_node != null:
			parent_node.remove_child(_model_node)
		_model_node.queue_free()
		_mini_retired_nodes.append(_model_node)
	_model_node = null


func _cleanup_mini_nodes() -> void:
	_kill_mini_facing_tween()
	if _model_node != null and is_instance_valid(_model_node):
		var parent_node: Node = _model_node.get_parent()
		if parent_node != null:
			parent_node.remove_child(_model_node)
		_model_node.free()
	_model_node = null
	for retired: Node in _mini_retired_nodes:
		if retired != null and is_instance_valid(retired):
			retired.free()
	_mini_retired_nodes.clear()


func _track_tween(tw: Tween) -> Tween:
	if tw == null:
		return null
	var live_tweens: Array[Tween] = []
	for existing: Tween in _anim_tweens:
		if existing != null and existing.is_valid():
			live_tweens.append(existing)
	_anim_tweens = live_tweens
	_anim_tweens.append(tw)
	return tw


func _kill_animation_tweens() -> void:
	for tw: Tween in _anim_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_anim_tweens.clear()


## Kills all in-flight tweens and resumes any awaiting animate_move_path()
## coroutine immediately (skip/reset/rollback safe).
func _cancel_active_animation() -> void:
	var had_move: bool = _move_active
	var old_token: int = _move_token
	var had_attack: bool = _attack_active
	var had_lunge: bool = (_lunge_duration > 0.0 and not _move_active and not _attack_active)
	_kill_animation_tweens()
	_cleanup_bond_pulse()
	_clear_attack_vfx()
	if _model_node != null and is_instance_valid(_model_node):
		_reset_mini_facing_immediate()
	_move_active = false
	_is_animating = false
	if had_attack:
		position = _attack_origin
		_attack_active = false
		_reset_unit_transforms()
		_reset_contact_shadow_style()
	elif had_lunge:
		position = _lunge_origin
		_reset_unit_transforms()
		_reset_contact_shadow_style()
		_lunge_duration = 0.0
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	if had_move:
		_move_token += 1
		move_motion_finished.emit(old_token)


func set_selected(selected: bool) -> void:
	_ensure_built()
	_selected = selected
	_update_ring_visibility()
	_apply_faction_and_acted_style()


func set_hovered(hovered: bool) -> void:
	_ensure_built()
	_hovered = hovered
	_update_ring_visibility()
	_apply_faction_and_acted_style()


func set_display_hp(current_hp: int, max_hp: int) -> void:
	_ensure_built()
	_update_hp_bar(current_hp, max_hp, _faction)


func face_toward_world_pos(target_world_pos: Vector3, camera: Camera3D = null) -> void:
	_ensure_built()
	if _sprite == null:
		return

	var self_pos: Vector3 = global_position if is_inside_tree() else position
	var delta: Vector3 = target_world_pos - self_pos
	var flat_delta: Vector3 = Vector3(delta.x, 0.0, delta.z)
	if flat_delta.length_squared() < 0.000001:
		return

	_facing_world_dir = flat_delta.normalized()
	var right_flat: Vector3 = _get_active_camera_right(camera)
	_last_facing_camera_right = right_flat
	_apply_facing_right_dot(flat_delta.dot(right_flat))
	if _model_node != null and is_instance_valid(_model_node):
		_kill_mini_facing_tween()
		_model_node.rotation.y = _compute_mini_yaw_for_flat_dir(_facing_world_dir)


func refresh_facing_for_camera(cam: Camera3D = null) -> void:
	_ensure_built()
	if _sprite == null or _facing_world_dir.length_squared() < 0.000001:
		return
	var right_flat: Vector3 = _get_active_camera_right(cam)
	_last_facing_camera_right = right_flat
	_apply_facing_right_dot(_facing_world_dir.dot(right_flat))


func _update_facing_for_camera_change() -> void:
	if _facing_world_dir.length_squared() < 0.000001:
		return
	var right_flat: Vector3 = _get_active_camera_right()
	if right_flat.distance_squared_to(_last_facing_camera_right) > 0.000001:
		refresh_facing_for_camera()


func _get_active_camera_right(camera: Camera3D = null) -> Vector3:
	var active_cam: Camera3D = camera
	if active_cam == null and is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			active_cam = vp.get_camera_3d()
	if active_cam != null and is_instance_valid(active_cam):
		var cam_right: Vector3 = active_cam.global_transform.basis.x if active_cam.is_inside_tree() else active_cam.basis.x
		var right_flat: Vector3 = Vector3(cam_right.x, 0.0, cam_right.z)
		if right_flat.length_squared() > 0.000001:
			return right_flat.normalized()
	return DEFAULT_CAMERA_RIGHT


func _update_camera_locked_offsets(camera: Camera3D = null) -> void:
	if not _built:
		return
	var right_flat: Vector3 = _get_active_camera_right(camera)
	var emblem_anchor: Vector3 = right_flat * CLASS_EMBLEM_RIGHT_RADIUS + Vector3(0.0, HP_BAR_HEIGHT_OFFSET + _overhead, 0.0)
	if _class_emblem_backing != null:
		_class_emblem_backing.position = emblem_anchor
	if _class_emblem_sprite != null:
		_class_emblem_sprite.position = emblem_anchor
	if _glint_sprite != null:
		_glint_sprite.position = right_flat * GLINT_RIGHT_RADIUS + Vector3(0.0, GLINT_HEIGHT_OFFSET + _overhead, 0.0)
	if _status_badge_sprite != null:
		_status_badge_sprite.position = (
			-right_flat * STATUS_BADGE_SIDE_OFFSET
			+ Vector3(0.0, HP_BAR_HEIGHT_OFFSET + _overhead, 0.0)
		)


func _apply_facing_right_dot(right_dot: float) -> void:
	if _sprite == null:
		return
	if right_dot < -0.01:
		_sprite.flip_h = true
	elif right_dot > 0.01:
		_sprite.flip_h = false


## Shared movement timing model used by UnitView movement and by the presenter's
## footstep SFX scheduler. All times are in seconds from movement start.
static func compute_move_timing(world_points: Array[Vector3], speed_scale: float = 1.0) -> Dictionary:
	var step_count: int = maxi(0, world_points.size() - 1)
	var weights: Array[float] = []
	var starts: Array[float] = []
	var durations: Array[float] = []
	var footfalls: Array[float] = []
	var result: Dictionary = {
		"step_count": step_count,
		"base_step_time": 0.0,
		"move_duration": 0.0,
		"settle_duration": 0.0,
		"duration": 0.0,
		"segment_weights": weights,
		"segment_starts": starts,
		"segment_durations": durations,
		"footfall_times": footfalls,
	}
	if step_count <= 0:
		starts.append(0.0)
		return result

	var base_step: float = clampf(
		MOVE_BASE_STEP_TIME - MOVE_STEP_SPEEDUP * float(step_count - 1),
		MOVE_MIN_STEP_TIME,
		MOVE_BASE_STEP_TIME
	)
	var total_weight: float = 0.0
	starts.append(0.0)
	for i: int in range(step_count):
		var dy: float = absf(world_points[i + 1].y - world_points[i].y)
		var weight: float = 1.0 + clampf(dy / MOVE_ELEVATION_REF_DELTA, 0.0, 1.0) * MOVE_ELEVATION_PENALTY
		weights.append(weight)
		durations.append(base_step * weight)
		total_weight += weight
		starts.append(total_weight)
	var move_duration: float = base_step * total_weight
	for i: int in range(starts.size()):
		starts[i] = starts[i] / maxf(total_weight, 0.000001)
	for i: int in range(step_count):
		var e_mid: float = (starts[i] + starts[i + 1]) * 0.5
		var u_mid: float = invert_move_progress(e_mid)
		footfalls.append(u_mid * move_duration)
	var settle: float = MOVE_LANDING_SETTLE_TIME
	var inv_scale: float = 1.0 / clampf(speed_scale, 0.25, 4.0)
	if not is_equal_approx(inv_scale, 1.0):
		base_step *= inv_scale
		move_duration *= inv_scale
		settle *= inv_scale
		for i: int in range(durations.size()):
			durations[i] *= inv_scale
		for i: int in range(footfalls.size()):
			footfalls[i] *= inv_scale
	result["base_step_time"] = base_step
	result["move_duration"] = move_duration
	result["settle_duration"] = settle
	result["duration"] = move_duration + settle
	return result


## Trapezoidal ease-in (first 15%) / constant sprint / ease-out (last 15%).
static func ease_move_progress(u: float) -> float:
	var uc: float = clampf(u, 0.0, 1.0)
	var a: float = maxf(MOVE_ACCEL_FRACTION, 0.000001)
	var d: float = maxf(MOVE_DECEL_FRACTION, 0.000001)
	var vmax: float = 1.0 / maxf(1.0 - (a + d) * 0.5, 0.000001)
	if uc < a:
		return vmax * uc * uc / (2.0 * a)
	if uc <= 1.0 - d:
		return vmax * (uc - a * 0.5)
	var r: float = 1.0 - uc
	return 1.0 - vmax * r * r / (2.0 * d)


static func invert_move_progress(e: float) -> float:
	var ec: float = clampf(e, 0.0, 1.0)
	var a: float = maxf(MOVE_ACCEL_FRACTION, 0.000001)
	var d: float = maxf(MOVE_DECEL_FRACTION, 0.000001)
	var vmax: float = 1.0 / maxf(1.0 - (a + d) * 0.5, 0.000001)
	var e1: float = vmax * a * 0.5
	var e2: float = 1.0 - vmax * d * 0.5
	if ec <= e1:
		return sqrt(maxf(0.0, 2.0 * a * ec / vmax))
	if ec <= e2:
		return ec / vmax + a * 0.5
	var r: float = sqrt(maxf(0.0, 2.0 * d * (1.0 - ec) / vmax))
	return 1.0 - r


static func move_speed_factor(u: float) -> float:
	var uc: float = clampf(u, 0.0, 1.0)
	var a: float = maxf(MOVE_ACCEL_FRACTION, 0.000001)
	var d: float = maxf(MOVE_DECEL_FRACTION, 0.000001)
	if uc < a:
		return uc / a
	if uc <= 1.0 - d:
		return 1.0
	return (1.0 - uc) / d


func animate_move_path(world_points: Array[Vector3]) -> void:
	_ensure_built()
	if world_points.is_empty():
		return
	var final_point: Vector3 = world_points[world_points.size() - 1]
	if world_points.size() == 1 or not is_inside_tree():
		_cancel_active_animation()
		_is_animating = false
		_holder_settled = false
		_reset_unit_transforms()
		_reset_contact_shadow_style()
		position = final_point
		return

	var my_token: int = _setup_move_motion(world_points)
	if _move_total_duration <= 0.0 or _move_duration <= 0.0:
		_finish_move_motion(my_token)
		return
	var tween: Tween = _track_tween(create_tween())
	if tween == null:
		_finish_move_motion(my_token)
		return
	tween.tween_method(_apply_move_elapsed, 0.0, _move_total_duration, _move_total_duration)
	tween.tween_callback(_on_move_tween_finished.bind(my_token))
	await move_motion_finished


## Initializes grounded movement state and applies the t=0 pose. Returns the move token.
## Kept separate from tween creation so the exact runtime state machine can be driven
## deterministically (tests / headless tooling) without needing scene frames.
func _setup_move_motion(world_points: Array[Vector3]) -> int:
	_cancel_active_animation()
	_move_token += 1
	var my_token: int = _move_token
	_move_timing = compute_move_timing(world_points, animation_speed_scale)
	_move_points = []
	_move_points.assign(world_points)
	_move_duration = float(_move_timing.get("move_duration", 0.0))
	_move_settle_duration = float(_move_timing.get("settle_duration", 0.0))
	_move_total_duration = float(_move_timing.get("duration", 0.0))
	_move_cam_right = _get_active_camera_right(null)
	_last_facing_camera_right = _move_cam_right
	_move_puffs_emitted = 0
	_move_last_segment = -1
	_move_landed = false
	_move_active = true
	_is_animating = true
	_holder_settled = false
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	position = _move_points[0]
	_apply_move_elapsed(0.0)
	return my_token


func _on_move_tween_finished(token: int) -> void:
	if token != _move_token or not _move_active:
		return
	_finish_move_motion(token)


func _finish_move_motion(token: int) -> void:
	if not _move_active or token != _move_token:
		return
	if not _move_points.is_empty():
		position = _move_points[_move_points.size() - 1]
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	_move_active = false
	_is_animating = false
	_holder_settled = false
	move_motion_finished.emit(token)


## Pure deterministic pose sampler for grounded movement. y is strictly interpolated
## between tile surface heights; the whole unit never receives a vertical hop arc.
static func sample_move_pose(
	world_points: Array[Vector3],
	timing: Dictionary,
	elapsed: float,
	cam_right: Vector3 = Vector3.RIGHT
) -> Dictionary:
	var n: int = world_points.size() - 1
	var result: Dictionary = {
		"position": world_points[world_points.size() - 1] if not world_points.is_empty() else Vector3.ZERO,
		"holder_position": Vector3.ZERO,
		"holder_rotation": Vector3.ZERO,
		"holder_scale": Vector3.ONE,
		"shadow_scale": Vector3.ONE,
		"segment_index": maxi(0, n - 1),
		"footfall_ordinal": maxi(0, n),
		"landed": true,
		"facing_dot": 0.0,
		"finished": true,
	}
	if n <= 0:
		return result
	var starts: Array = timing.get("segment_starts", []) as Array
	var move_duration: float = float(timing.get("move_duration", 0.0))
	var settle_duration: float = float(timing.get("settle_duration", 0.0))
	var total_duration: float = float(timing.get("duration", move_duration + settle_duration))
	var t: float = clampf(elapsed, 0.0, maxf(total_duration, 0.0))
	if t < move_duration and move_duration > 0.0 and starts.size() >= n + 1:
		var u: float = clampf(t / move_duration, 0.0, 1.0)
		var e: float = ease_move_progress(u)
		var k: int = n - 1
		for i: int in range(n):
			if e <= float(starts[i + 1]):
				k = i
				break
		var s0: float = float(starts[k])
		var s1: float = float(starts[k + 1])
		var tau: float = 0.0 if s1 <= s0 + 0.0000001 else clampf((e - s0) / (s1 - s0), 0.0, 1.0)
		var p0: Vector3 = world_points[k]
		var p1: Vector3 = world_points[k + 1]
		var seg_delta: Vector3 = p1 - p0
		var seg_flat: Vector3 = Vector3(seg_delta.x, 0.0, seg_delta.z)
		var seg_dir: Vector3 = seg_flat.normalized() if seg_flat.length_squared() > 0.000001 else Vector3.ZERO
		var speed_factor: float = move_speed_factor(u)
		var bob01: float = absf(sin(PI * (float(k) + tau)))
		var squash: float = bob01 * MOVE_SQUASH_MAX
		var side_norm: float = clampf(seg_dir.dot(cam_right), -1.0, 1.0)
		var lean_z: float = -side_norm * MOVE_LEAN_MAX * speed_factor
		result["position"] = p0.lerp(p1, tau)
		result["holder_position"] = Vector3(0.0, bob01 * MOVE_BOB_AMPLITUDE, 0.0)
		result["holder_rotation"] = Vector3(-0.012 * speed_factor, 0.0, lean_z)
		result["holder_scale"] = Vector3(1.0 + squash * 0.45, 1.0 - squash, 1.0 + squash * 0.45)
		result["shadow_scale"] = Vector3.ONE * (1.0 + bob01 * 0.035)
		result["segment_index"] = k
		result["footfall_ordinal"] = k + (1 if tau >= 0.5 else 0)
		result["landed"] = false
		result["facing_dot"] = seg_dir.dot(cam_right)
		result["finished"] = false
		return result
	# Destination landing settle (squash 0.94 -> 1.0 over MOVE_LANDING_SETTLE_TIME).
	var landing_dir: Vector3 = Vector3.ZERO
	var ld: Vector3 = world_points[n] - world_points[n - 1]
	var lf: Vector3 = Vector3(ld.x, 0.0, ld.z)
	if lf.length_squared() > 0.000001:
		landing_dir = lf.normalized()
	var sf: float = clampf((t - move_duration) / maxf(settle_duration, 0.000001), 0.0, 1.0)
	var se: float = 1.0 - (1.0 - sf) * (1.0 - sf)
	result["position"] = world_points[n]
	result["holder_position"] = Vector3.ZERO
	result["holder_rotation"] = Vector3.ZERO
	result["facing_dot"] = landing_dir.dot(cam_right)
	result["landed"] = true
	var finished: bool = t >= total_duration - 0.0001 or settle_duration <= 0.0
	result["finished"] = finished
	if finished:
		result["holder_scale"] = Vector3.ONE
		result["shadow_scale"] = Vector3.ONE
	else:
		result["holder_scale"] = Vector3(
			lerpf(1.03, 1.0, se),
			lerpf(MOVE_LANDING_SQUASH_Y, 1.0, se),
			lerpf(1.03, 1.0, se)
		)
		var sh: float = lerpf(1.10, 1.0, se)
		result["shadow_scale"] = Vector3(sh, 1.0, sh)
	return result


func _apply_move_elapsed(elapsed: float) -> void:
	if not _move_active:
		return
	var sample: Dictionary = sample_move_pose(_move_points, _move_timing, elapsed, _move_cam_right)
	position = sample.get("position", position) as Vector3
	var k: int = int(sample.get("segment_index", 0))
	var facing_dot: float = float(sample.get("facing_dot", 0.0))
	var seg_dir: Vector3 = Vector3.ZERO
	if k >= 0 and k < _move_points.size() - 1:
		var sd: Vector3 = _move_points[k + 1] - _move_points[k]
		var sf: Vector3 = Vector3(sd.x, 0.0, sd.z)
		if sf.length_squared() > 0.000001:
			seg_dir = sf.normalized()
	if seg_dir.length_squared() > 0.000001:
		_facing_world_dir = seg_dir
		if _model_node != null and is_instance_valid(_model_node):
			_kill_mini_facing_tween()
			_model_node.rotation.y = _compute_mini_yaw_for_flat_dir(seg_dir)
	if k != _move_last_segment or _move_last_segment < 0:
		_move_last_segment = k
		_apply_facing_right_dot(facing_dot)
	if _sprite_holder != null:
		_sprite_holder.position = sample.get("holder_position", Vector3.ZERO) as Vector3
		_sprite_holder.rotation = sample.get("holder_rotation", Vector3.ZERO) as Vector3
		_sprite_holder.scale = sample.get("holder_scale", Vector3.ONE) as Vector3
	if _contact_shadow != null:
		_contact_shadow.scale = sample.get("shadow_scale", Vector3.ONE) as Vector3
	var footfall_ordinal: int = int(sample.get("footfall_ordinal", 0))
	if footfall_ordinal > _move_puffs_emitted:
		var missed: int = mini(footfall_ordinal - _move_puffs_emitted, 2)
		_move_puffs_emitted = footfall_ordinal
		for _i: int in range(missed):
			_spawn_footfall_dust(position, seg_dir, 1.0)
	var landed: bool = bool(sample.get("landed", false))
	if landed and not _move_landed:
		_move_landed = true
		_spawn_footfall_dust(position, seg_dir, 1.45)


func _spawn_footfall_dust(_unit_pos: Vector3, flat_dir: Vector3, strength: float) -> void:
	if not is_inside_tree():
		return
	var parent_node: Node = get_parent()
	if not (parent_node is Node3D):
		return
	var p3d: Node3D = parent_node as Node3D
	if not p3d.is_inside_tree():
		return
	var back: Vector3 = Vector3(-flat_dir.x, 0.0, -flat_dir.z)
	if back.length_squared() > 0.000001:
		back = back.normalized()
	var world_spawn: Vector3 = global_position + Vector3(0.0, 0.055, 0.0) + back * 0.08
	var local_spawn: Vector3 = p3d.to_local(world_spawn)
	var drift_world: Vector3 = back * 0.13 + Vector3(0.0, 0.025, 0.0)
	var end_local: Vector3 = local_spawn + (p3d.global_basis.inverse() * drift_world)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.22, 0.18)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _get_dust_texture()
	mat.albedo_color = Color(DUST_COLOR.r, DUST_COLOR.g, DUST_COLOR.b, clampf(0.34 * strength, 0.0, 0.5))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.render_priority = 2

	var puff: MeshInstance3D = MeshInstance3D.new()
	puff.name = "MoveDustPuff_%d" % _dust_puff_serial
	_dust_puff_serial += 1
	puff.mesh = quad
	puff.material_override = mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var start_scale: float = 0.55 * strength
	puff.position = local_spawn
	puff.scale = Vector3(start_scale, start_scale, start_scale)
	p3d.add_child(puff)

	var fade_col: Color = Color(DUST_COLOR.r, DUST_COLOR.g, DUST_COLOR.b, 0.0)
	var tw: Tween = puff.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector3(start_scale, start_scale, start_scale) * 1.7, DUST_FADE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(puff, "position", end_local, DUST_FADE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", fade_col, DUST_FADE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(puff):
			puff.queue_free()
	)


static func _get_dust_texture() -> ImageTexture:
	if _dust_texture != null:
		return _dust_texture
	var size: int = 32
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var center: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = (float(x) - center) / center
			var dy: float = (float(y) - center) / center
			var r: float = clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var a: float = r * r * (3.0 - 2.0 * r)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_dust_texture = ImageTexture.create_from_image(img)
	return _dust_texture


static func _get_contact_shadow_texture() -> ImageTexture:
	if _contact_shadow_texture != null:
		return _contact_shadow_texture
	var size: int = 64
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	var center: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = (float(x) - center) / center
			var dy: float = (float(y) - center) / center
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_contact_shadow_texture = ImageTexture.create_from_image(img)
	return _contact_shadow_texture


static func _ease_out_quad(f: float) -> float:
	var c: float = clampf(f, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c)


static func _ease_out_cubic(f: float) -> float:
	var c: float = clampf(f, 0.0, 1.0)
	var r: float = 1.0 - c
	return 1.0 - r * r * r


static func _ease_in_out_quad(f: float) -> float:
	var c: float = clampf(f, 0.0, 1.0)
	if c < 0.5:
		return 2.0 * c * c
	var r: float = -2.0 * c + 2.0
	return 1.0 - (r * r) * 0.5


## Pure lunge geometry: horizontal dash along the ground with at most +/-0.03 y trim
## for target elevation difference (never a hover lift).
static func compute_lunge_geometry(
	origin: Vector3,
	target_local: Vector3,
	cam_right: Vector3 = Vector3.RIGHT
) -> Dictionary:
	var delta_vec: Vector3 = target_local - origin
	var flat_delta: Vector3 = Vector3(delta_vec.x, 0.0, delta_vec.z)
	var flat_len: float = flat_delta.length()
	var flat_dir: Vector3 = flat_delta / flat_len if flat_len > 0.001 else Vector3.ZERO
	var lunge_pos: Vector3 = origin
	if flat_len > 0.001:
		var lunge_dist: float = minf(flat_len * 0.42, LUNGE_MAX_DISTANCE)
		var y_trim: float = clampf(delta_vec.y * 0.10, -0.03, 0.03)
		lunge_pos = origin + flat_dir * lunge_dist + Vector3(0.0, y_trim, 0.0)
	var side_dot: float = flat_dir.dot(cam_right) if flat_len > 0.001 else 0.0
	var lean_z: float = -clampf(side_dot, -1.0, 1.0) * 0.10
	return {
		"origin": origin,
		"lunge_pos": lunge_pos,
		"flat_delta": flat_delta,
		"flat_dir": flat_dir,
		"lean_z": lean_z,
		"recoil": -flat_dir * 0.045,
		"duration": LUNGE_TOTAL_TIME,
	}


## Deterministic grounded lunge pose: anticipation crouch, explosive dash, impact
## hold, snap recovery. Never lifts the whole unit beyond the tiny y trim.
static func sample_lunge_pose(geometry: Dictionary, elapsed: float) -> Dictionary:
	var origin: Vector3 = geometry.get("origin", Vector3.ZERO) as Vector3
	var lunge_pos: Vector3 = geometry.get("lunge_pos", origin) as Vector3
	var lean_z: float = float(geometry.get("lean_z", 0.0))
	var recoil: Vector3 = geometry.get("recoil", Vector3.ZERO) as Vector3
	var crouch_scale: Vector3 = Vector3(1.04, 0.94, 1.04)
	var dash_scale: Vector3 = Vector3(0.97, 1.03, 0.97)
	var shadow_anticipate: Vector3 = Vector3(0.95, 1.0, 0.95)
	var shadow_dash: Vector3 = Vector3(1.04, 1.0, 1.04)
	var t: float = clampf(elapsed, 0.0, LUNGE_TOTAL_TIME)
	var result: Dictionary = {
		"position": origin,
		"holder_position": Vector3.ZERO,
		"holder_rotation": Vector3.ZERO,
		"holder_scale": Vector3.ONE,
		"shadow_scale": Vector3.ONE,
		"finished": true,
	}
	var t_dash_end: float = LUNGE_ANTICIPATION_TIME + LUNGE_DASH_TIME
	var t_hold_end: float = t_dash_end + LUNGE_HOLD_TIME
	if t < LUNGE_ANTICIPATION_TIME:
		var e: float = _ease_out_quad(t / LUNGE_ANTICIPATION_TIME)
		result["holder_position"] = recoil * e
		result["holder_rotation"] = Vector3(0.0, 0.0, -lean_z * 0.35 * e)
		result["holder_scale"] = Vector3.ONE.lerp(crouch_scale, e)
		result["shadow_scale"] = Vector3.ONE.lerp(shadow_anticipate, e)
		result["finished"] = false
	elif t < t_dash_end:
		var e: float = _ease_out_cubic((t - LUNGE_ANTICIPATION_TIME) / LUNGE_DASH_TIME)
		result["position"] = origin.lerp(lunge_pos, e)
		result["holder_position"] = recoil.lerp(Vector3.ZERO, e)
		result["holder_rotation"] = Vector3(0.0, 0.0, lerpf(-lean_z * 0.35, lean_z, e))
		result["holder_scale"] = crouch_scale.lerp(dash_scale, e)
		result["shadow_scale"] = shadow_anticipate.lerp(shadow_dash, e)
		result["finished"] = false
	elif t < t_hold_end:
		result["position"] = lunge_pos
		result["holder_position"] = Vector3.ZERO
		result["holder_rotation"] = Vector3(0.0, 0.0, lean_z)
		result["holder_scale"] = dash_scale
		result["shadow_scale"] = shadow_dash
		result["finished"] = false
	elif t < LUNGE_TOTAL_TIME:
		var e: float = _ease_in_out_quad((t - t_hold_end) / LUNGE_RECOVERY_TIME)
		result["position"] = lunge_pos.lerp(origin, e)
		result["holder_position"] = Vector3.ZERO
		result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * (1.0 - e))
		result["holder_scale"] = dash_scale.lerp(Vector3.ONE, e)
		result["shadow_scale"] = shadow_dash.lerp(Vector3.ONE, e)
		result["finished"] = false
	return result


## Deterministic grounded side-step dodge pose: whole visual root slides along the
## ground (shadow follows), with crouched lean and zero vertical lift.
static func sample_dodge_pose(side: float, elapsed: float) -> Dictionary:
	var s: float = 1.0 if side >= 0.0 else -1.0
	var slide_scale: Vector3 = Vector3(1.05, 0.94, 1.05)
	var settle_scale: Vector3 = Vector3(0.98, 1.02, 0.98)
	var shadow_slide: Vector3 = Vector3(1.05, 1.0, 1.05)
	var t: float = clampf(elapsed, 0.0, DODGE_TOTAL_TIME)
	var result: Dictionary = {
		"visual_offset": Vector3.ZERO,
		"holder_position": Vector3.ZERO,
		"holder_rotation": Vector3.ZERO,
		"holder_scale": Vector3.ONE,
		"shadow_scale": Vector3.ONE,
		"finished": true,
	}
	var t_settle_end: float = DODGE_OUT_TIME + DODGE_SETTLE_TIME
	if t < DODGE_OUT_TIME:
		var e: float = _ease_out_quad(t / DODGE_OUT_TIME)
		result["visual_offset"] = Vector3(s * DODGE_SLIDE_DISTANCE * e, 0.0, 0.0)
		result["holder_rotation"] = Vector3(0.0, 0.0, s * -0.11 * e)
		result["holder_scale"] = Vector3.ONE.lerp(slide_scale, e)
		result["shadow_scale"] = Vector3.ONE.lerp(shadow_slide, e)
		result["finished"] = false
	elif t < t_settle_end:
		var f: float = (t - DODGE_OUT_TIME) / DODGE_SETTLE_TIME
		var e: float = f * f * (3.0 - 2.0 * f)
		result["visual_offset"] = Vector3(s * lerpf(DODGE_SLIDE_DISTANCE, DODGE_SETTLE_DISTANCE, e), 0.0, 0.0)
		result["holder_rotation"] = Vector3(0.0, 0.0, s * lerpf(-0.11, 0.045, e))
		result["holder_scale"] = slide_scale.lerp(settle_scale, e)
		result["shadow_scale"] = shadow_slide
		result["finished"] = false
	elif t < DODGE_TOTAL_TIME:
		var e: float = _ease_in_out_quad((t - t_settle_end) / DODGE_RETURN_TIME)
		result["visual_offset"] = Vector3(s * DODGE_SETTLE_DISTANCE * (1.0 - e), 0.0, 0.0)
		result["holder_rotation"] = Vector3(0.0, 0.0, s * 0.045 * (1.0 - e))
		result["holder_scale"] = settle_scale.lerp(Vector3.ONE, e)
		result["shadow_scale"] = shadow_slide.lerp(Vector3.ONE, e)
		result["finished"] = false
	return result


## Deterministic grounded spawn drop onto the planted contact shadow.
static func sample_spawn_pose(elapsed: float) -> Dictionary:
	var t: float = clampf(elapsed, 0.0, SPAWN_TOTAL_TIME)
	var result: Dictionary = {
		"visual_offset": Vector3.ZERO,
		"holder_position": Vector3(0.0, SPAWN_DROP_HEIGHT, 0.0),
		"holder_rotation": Vector3.ZERO,
		"holder_scale": Vector3(0.80, 0.80, 0.80),
		"shadow_scale": Vector3(0.72, 1.0, 0.72),
		"tint_strength": 1.0,
		"finished": false,
	}
	if t < SPAWN_DROP_TIME:
		var f: float = t / SPAWN_DROP_TIME
		result["holder_position"] = Vector3(0.0, SPAWN_DROP_HEIGHT * (1.0 - f * f), 0.0)
		result["holder_scale"] = Vector3(0.80, 0.80, 0.80).lerp(Vector3(1.06, 0.92, 1.06), f)
		result["shadow_scale"] = Vector3(0.72, 1.0, 0.72).lerp(Vector3(1.18, 1.0, 1.18), _ease_out_quad(f))
		result["tint_strength"] = 1.0 - clampf(t / SPAWN_FADE_TIME, 0.0, 1.0)
		return result
	var settle_f: float = clampf((t - SPAWN_DROP_TIME) / SPAWN_SETTLE_TIME, 0.0, 1.0)
	var e: float = _ease_out_quad(settle_f)
	result["holder_position"] = Vector3.ZERO
	result["holder_scale"] = Vector3(1.06, 0.92, 1.06).lerp(Vector3.ONE, e)
	result["shadow_scale"] = Vector3(1.18, 1.0, 1.18).lerp(Vector3.ONE, e)
	result["tint_strength"] = 0.0
	var finished: bool = t >= SPAWN_TOTAL_TIME - 0.0001
	result["finished"] = finished
	if finished:
		result["holder_scale"] = Vector3.ONE
		result["shadow_scale"] = Vector3.ONE
	return result


func play_attack_lunge(target_world_pos: Vector3, style: String = "", camera: Camera3D = null) -> void:
	if style != "":
		await play_attack_style(target_world_pos, style, camera)
		return
	_ensure_built()
	if not is_inside_tree():
		_reset_unit_transforms()
		_reset_contact_shadow_style()
		if _model_node != null and is_instance_valid(_model_node):
			_reset_mini_facing_immediate()
		return

	_cancel_active_animation()
	_is_animating = true
	_holder_settled = false
	var origin: Vector3 = position
	var parent_3d: Node3D = get_parent() as Node3D
	var target_local: Vector3 = parent_3d.to_local(target_world_pos) if parent_3d != null else target_world_pos
	_lunge_origin = origin
	_lunge_target_local = target_local
	_lunge_cam_right = _get_active_camera_right(camera)
	_lunge_duration = maxf(0.05, LUNGE_TOTAL_TIME / clampf(animation_speed_scale, 0.25, 4.0))
	var geometry: Dictionary = compute_lunge_geometry(_lunge_origin, _lunge_target_local, _lunge_cam_right)
	_spawn_slash_arc(geometry.get("flat_delta", Vector3.ZERO) as Vector3)
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _model_node != null and is_instance_valid(_model_node):
		_turn_mini_toward_yaw(_compute_mini_yaw_toward(target_world_pos), minf(0.09, _lunge_duration * 0.35))
	_apply_lunge_elapsed(0.0)

	var tween: Tween = _track_tween(create_tween())
	if tween == null:
		_is_animating = false
		return
	tween.tween_method(_apply_lunge_elapsed, 0.0, _lunge_duration, _lunge_duration)
	await tween.finished

	position = origin
	_lunge_duration = 0.0
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _model_node != null and is_instance_valid(_model_node):
		_turn_mini_toward_yaw(0.0, 0.12)
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_is_animating = false
	_holder_settled = false


func _apply_lunge_elapsed(elapsed: float) -> void:
	var geometry: Dictionary = compute_lunge_geometry(_lunge_origin, _lunge_target_local, _lunge_cam_right)
	var base_elapsed: float = elapsed
	if _lunge_duration > 0.0001:
		base_elapsed = elapsed * (LUNGE_TOTAL_TIME / _lunge_duration)
	var sample: Dictionary = sample_lunge_pose(geometry, base_elapsed)
	position = sample.get("position", position) as Vector3
	if _sprite_holder != null:
		_sprite_holder.position = sample.get("holder_position", Vector3.ZERO) as Vector3
		_sprite_holder.rotation = sample.get("holder_rotation", Vector3.ZERO) as Vector3
		_sprite_holder.scale = sample.get("holder_scale", Vector3.ONE) as Vector3
	if _contact_shadow != null:
		_contact_shadow.scale = sample.get("shadow_scale", Vector3.ONE) as Vector3


static func normalize_attack_style(style: String) -> String:
	var lower: String = style.strip_edges().to_lower()
	match lower:
		"", "default", "melee", "sword", "blade", "saber", "katana":
			return ATTACK_STYLE_SWORD
		"axe", "hammer", "maul", "cleave", "heavy":
			return ATTACK_STYLE_AXE
		"lance", "spear", "thrust", "javelin", "halberd":
			return ATTACK_STYLE_LANCE
		"bow", "arrow", "ranged", "longbow":
			return ATTACK_STYLE_BOW
		"tome", "magic", "spell", "cast", "staff", "magical":
			return ATTACK_STYLE_TOME
		"claw", "monster", "beast", "fist", "bite", "unarmed":
			return ATTACK_STYLE_CLAW
		_:
			return ATTACK_STYLE_CLAW


static func attack_style_base_duration(style: String) -> float:
	match normalize_attack_style(style):
		ATTACK_STYLE_SWORD:
			return 0.28
		ATTACK_STYLE_AXE:
			return 0.40
		ATTACK_STYLE_LANCE:
			return 0.32
		ATTACK_STYLE_BOW:
			return 0.26
		ATTACK_STYLE_TOME:
			return 0.36
		_:
			return 0.30


static func compute_attack_style_geometry(
	origin: Vector3,
	target_local: Vector3,
	style: String = "",
	cam_right: Vector3 = Vector3.RIGHT,
	speed_scale: float = 1.0
) -> Dictionary:
	var resolved_style: String = normalize_attack_style(style)
	var delta_vec: Vector3 = target_local - origin
	var flat_delta: Vector3 = Vector3(delta_vec.x, 0.0, delta_vec.z)
	var flat_len: float = flat_delta.length()
	var flat_dir: Vector3 = flat_delta / flat_len if flat_len > 0.001 else Vector3.ZERO
	var dash_dist: float = 0.0
	var recoil_dist: float = 0.0
	var y_trim: float = 0.0
	match resolved_style:
		ATTACK_STYLE_SWORD:
			dash_dist = minf(maxf(flat_len * 0.36, 0.18), 0.34) if flat_len > 0.001 else 0.0
			y_trim = clampf(delta_vec.y * 0.10, -0.03, 0.03)
		ATTACK_STYLE_AXE:
			dash_dist = minf(maxf(flat_len * 0.32, 0.16), 0.28) if flat_len > 0.001 else 0.0
			recoil_dist = 0.05 if flat_len > 0.001 else 0.0
			y_trim = clampf(delta_vec.y * 0.10, -0.03, 0.03)
		ATTACK_STYLE_LANCE:
			dash_dist = minf(maxf(flat_len * 0.46, 0.22), 0.44) if flat_len > 0.001 else 0.0
			y_trim = clampf(delta_vec.y * 0.10, -0.03, 0.03)
		ATTACK_STYLE_BOW:
			recoil_dist = 0.055 if flat_len > 0.001 else 0.0
			dash_dist = 0.025 if flat_len > 0.001 else 0.0
		ATTACK_STYLE_TOME:
			recoil_dist = 0.045 if flat_len > 0.001 else 0.0
			dash_dist = 0.045 if flat_len > 0.001 else 0.0
		_:
			dash_dist = minf(maxf(flat_len * 0.34, 0.18), 0.32) if flat_len > 0.001 else 0.0
			y_trim = clampf(delta_vec.y * 0.10, -0.03, 0.03)
	var lunge_pos: Vector3 = origin + flat_dir * dash_dist + Vector3(0.0, y_trim, 0.0)
	var recoil_pos: Vector3 = origin - flat_dir * recoil_dist
	var side_dot: float = flat_dir.dot(cam_right) if flat_len > 0.001 else 0.0
	var base_duration: float = attack_style_base_duration(resolved_style)
	var duration: float = base_duration / clampf(speed_scale, 0.25, 4.0)
	return {
		"style": resolved_style,
		"origin": origin,
		"lunge_pos": lunge_pos,
		"recoil_pos": recoil_pos,
		"flat_delta": flat_delta,
		"flat_dir": flat_dir,
		"flat_len": flat_len,
		"side_dot": side_dot,
		"lean_z": -clampf(side_dot, -1.0, 1.0) * 0.11,
		"dash_dist": dash_dist,
		"recoil_dist": recoil_dist,
		"y_trim": y_trim,
		"base_duration": base_duration,
		"duration": duration,
		"speed_scale": clampf(speed_scale, 0.25, 4.0),
		"cam_right": cam_right,
	}


static func sample_attack_style_pose(geometry: Dictionary, elapsed: float) -> Dictionary:
	var origin: Vector3 = geometry.get("origin", Vector3.ZERO) as Vector3
	var lunge_pos: Vector3 = geometry.get("lunge_pos", origin) as Vector3
	var recoil_pos: Vector3 = geometry.get("recoil_pos", origin) as Vector3
	var flat_dir: Vector3 = geometry.get("flat_dir", Vector3.ZERO) as Vector3
	var lean_z: float = float(geometry.get("lean_z", 0.0))
	var style: String = String(geometry.get("style", ATTACK_STYLE_SWORD))
	var duration: float = maxf(0.0001, float(geometry.get("duration", 0.3)))
	var dash_pos: Vector3 = origin + flat_dir * float(geometry.get("dash_dist", 0.0))
	dash_pos.y = lunge_pos.y
	var result: Dictionary = {
		"position": origin,
		"holder_position": Vector3.ZERO,
		"holder_rotation": Vector3.ZERO,
		"holder_scale": Vector3.ONE,
		"shadow_scale": Vector3.ONE,
		"finished": true,
	}
	var t: float = clampf(elapsed, 0.0, duration)
	if t >= duration - 0.0001:
		return result
	var u: float = t / duration
	var crouch_scale: Vector3 = Vector3(1.04, 0.93, 1.04)
	var dash_scale: Vector3 = Vector3(0.97, 1.03, 0.97)
	var shadow_crouch: Vector3 = Vector3(0.95, 1.0, 0.95)
	var shadow_dash: Vector3 = Vector3(1.05, 1.0, 1.05)
	result["finished"] = false

	match style:
		ATTACK_STYLE_SWORD:
			if u < 0.16:
				var e: float = _ease_out_quad(u / 0.16)
				result["holder_position"] = -flat_dir * 0.035 * e
				result["holder_rotation"] = Vector3(0.0, 0.0, -lean_z * 0.4 * e)
				result["holder_scale"] = Vector3.ONE.lerp(crouch_scale, e)
				result["shadow_scale"] = Vector3.ONE.lerp(shadow_crouch, e)
			elif u < 0.40:
				var e: float = _ease_out_cubic((u - 0.16) / 0.24)
				result["position"] = origin.lerp(lunge_pos, e)
				result["holder_position"] = (-flat_dir * 0.035).lerp(Vector3.ZERO, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lerpf(-lean_z * 0.4, lean_z * 1.15, e))
				result["holder_scale"] = crouch_scale.lerp(dash_scale, e)
				result["shadow_scale"] = shadow_crouch.lerp(shadow_dash, e)
			elif u < 0.52:
				result["position"] = lunge_pos
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 1.15)
				result["holder_scale"] = dash_scale
				result["shadow_scale"] = shadow_dash
			else:
				var e: float = _ease_in_out_quad((u - 0.52) / 0.48)
				result["position"] = lunge_pos.lerp(origin, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 1.15 * (1.0 - e))
				result["holder_scale"] = dash_scale.lerp(Vector3.ONE, e)
				result["shadow_scale"] = shadow_dash.lerp(Vector3.ONE, e)
		ATTACK_STYLE_AXE:
			if u < 0.30:
				var e: float = _ease_out_quad(u / 0.30)
				result["holder_position"] = (recoil_pos - origin) * e
				result["holder_rotation"] = Vector3(-0.12 * e, 0.0, -lean_z * 0.55 * e)
				result["holder_scale"] = Vector3.ONE.lerp(Vector3(1.03, 0.92, 1.03), e)
				result["shadow_scale"] = Vector3.ONE.lerp(shadow_crouch, e)
			elif u < 0.52:
				var e: float = _ease_out_cubic((u - 0.30) / 0.22)
				result["position"] = origin.lerp(lunge_pos, e)
				result["holder_position"] = (recoil_pos - origin).lerp(Vector3.ZERO, e)
				result["holder_rotation"] = Vector3(lerpf(-0.12, 0.10, e), 0.0, lerpf(-lean_z * 0.55, lean_z * 1.35, e))
				result["holder_scale"] = Vector3(1.03, 0.92, 1.03).lerp(Vector3(1.07, 0.94, 1.07), e)
				result["shadow_scale"] = shadow_crouch.lerp(Vector3(1.08, 1.0, 1.08), e)
			elif u < 0.64:
				result["position"] = lunge_pos
				result["holder_rotation"] = Vector3(0.10, 0.0, lean_z * 1.35)
				result["holder_scale"] = Vector3(1.07, 0.94, 1.07)
				result["shadow_scale"] = Vector3(1.08, 1.0, 1.08)
			else:
				var e: float = _ease_in_out_quad((u - 0.64) / 0.36)
				result["position"] = lunge_pos.lerp(origin, e)
				result["holder_rotation"] = Vector3(0.10 * (1.0 - e), 0.0, lean_z * 1.35 * (1.0 - e))
				result["holder_scale"] = Vector3(1.07, 0.94, 1.07).lerp(Vector3.ONE, e)
				result["shadow_scale"] = Vector3(1.08, 1.0, 1.08).lerp(Vector3.ONE, e)
		ATTACK_STYLE_LANCE:
			if u < 0.14:
				var e: float = _ease_out_quad(u / 0.14)
				result["holder_position"] = -flat_dir * 0.03 * e
				result["holder_rotation"] = Vector3(0.0, 0.0, -lean_z * 0.3 * e)
				result["holder_scale"] = Vector3.ONE.lerp(Vector3(1.03, 0.95, 1.03), e)
				result["shadow_scale"] = Vector3.ONE.lerp(shadow_crouch, e)
			elif u < 0.32:
				var e: float = _ease_out_cubic((u - 0.14) / 0.18)
				result["position"] = origin.lerp(lunge_pos, e)
				result["holder_position"] = (-flat_dir * 0.03).lerp(Vector3.ZERO, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lerpf(-lean_z * 0.3, lean_z * 1.05, e))
				result["holder_scale"] = Vector3(1.03, 0.95, 1.03).lerp(dash_scale, e)
				result["shadow_scale"] = shadow_crouch.lerp(shadow_dash, e)
			elif u < 0.44:
				result["position"] = lunge_pos
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 1.05)
				result["holder_scale"] = dash_scale
				result["shadow_scale"] = shadow_dash
			else:
				var e: float = _ease_in_out_quad((u - 0.44) / 0.56)
				result["position"] = lunge_pos.lerp(origin, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 1.05 * (1.0 - e))
				result["holder_scale"] = dash_scale.lerp(Vector3.ONE, e)
				result["shadow_scale"] = shadow_dash.lerp(Vector3.ONE, e)
		ATTACK_STYLE_BOW:
			var snap_pos: Vector3 = origin + flat_dir * float(geometry.get("dash_dist", 0.025))
			if u < 0.42:
				var e: float = _ease_out_quad(u / 0.42)
				result["position"] = origin.lerp(recoil_pos, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, -lean_z * 0.25 * e)
				result["holder_scale"] = Vector3.ONE.lerp(Vector3(0.97, 1.02, 0.97), e)
				result["shadow_scale"] = Vector3.ONE.lerp(Vector3(0.97, 1.0, 0.97), e)
			elif u < 0.58:
				var e: float = _ease_out_cubic((u - 0.42) / 0.16)
				result["position"] = recoil_pos.lerp(snap_pos, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lerpf(-lean_z * 0.25, lean_z * 0.55, e))
				result["holder_scale"] = Vector3(0.97, 1.02, 0.97).lerp(Vector3(1.02, 0.97, 1.02), e)
				result["shadow_scale"] = Vector3(0.97, 1.0, 0.97).lerp(Vector3(1.03, 1.0, 1.03), e)
			else:
				var e: float = _ease_in_out_quad((u - 0.58) / 0.42)
				result["position"] = snap_pos.lerp(origin, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 0.55 * (1.0 - e))
				result["holder_scale"] = Vector3(1.02, 0.97, 1.02).lerp(Vector3.ONE, e)
				result["shadow_scale"] = Vector3(1.03, 1.0, 1.03).lerp(Vector3.ONE, e)
		ATTACK_STYLE_TOME:
			var cast_pos: Vector3 = origin + flat_dir * float(geometry.get("dash_dist", 0.045))
			if u < 0.36:
				var e: float = _ease_out_quad(u / 0.36)
				result["position"] = origin.lerp(recoil_pos, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, -lean_z * 0.18 * e)
				result["holder_scale"] = Vector3.ONE.lerp(Vector3(1.02, 1.05, 1.02), e)
				result["shadow_scale"] = Vector3.ONE.lerp(Vector3(1.04, 1.0, 1.04), e)
			elif u < 0.56:
				var e: float = _ease_out_cubic((u - 0.36) / 0.20)
				result["position"] = recoil_pos.lerp(cast_pos, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lerpf(-lean_z * 0.18, lean_z * 0.65, e))
				result["holder_scale"] = Vector3(1.02, 1.05, 1.02).lerp(Vector3(1.06, 0.96, 1.06), e)
				result["shadow_scale"] = Vector3(1.04, 1.0, 1.04).lerp(Vector3(1.08, 1.0, 1.08), e)
			else:
				var e: float = _ease_in_out_quad((u - 0.56) / 0.44)
				result["position"] = cast_pos.lerp(origin, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 0.65 * (1.0 - e))
				result["holder_scale"] = Vector3(1.06, 0.96, 1.06).lerp(Vector3.ONE, e)
				result["shadow_scale"] = Vector3(1.08, 1.0, 1.08).lerp(Vector3.ONE, e)
		_:
			if u < 0.18:
				var e: float = _ease_out_quad(u / 0.18)
				result["holder_position"] = -flat_dir * 0.045 * e
				result["holder_rotation"] = Vector3(0.0, 0.0, -lean_z * 0.5 * e)
				result["holder_scale"] = Vector3.ONE.lerp(Vector3(1.05, 0.91, 1.05), e)
				result["shadow_scale"] = Vector3.ONE.lerp(shadow_crouch, e)
			elif u < 0.40:
				var e: float = _ease_out_cubic((u - 0.18) / 0.22)
				result["position"] = origin.lerp(lunge_pos, e)
				result["holder_position"] = (-flat_dir * 0.045).lerp(Vector3.ZERO, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lerpf(-lean_z * 0.5, lean_z * 1.25, e))
				result["holder_scale"] = Vector3(1.05, 0.91, 1.05).lerp(Vector3(0.96, 1.04, 0.96), e)
				result["shadow_scale"] = shadow_crouch.lerp(shadow_dash, e)
			elif u < 0.52:
				result["position"] = lunge_pos
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 1.25)
				result["holder_scale"] = Vector3(0.96, 1.04, 0.96)
				result["shadow_scale"] = shadow_dash
			else:
				var e: float = _ease_in_out_quad((u - 0.52) / 0.48)
				result["position"] = lunge_pos.lerp(origin, e)
				result["holder_rotation"] = Vector3(0.0, 0.0, lean_z * 1.25 * (1.0 - e))
				result["holder_scale"] = Vector3(0.96, 1.04, 0.96).lerp(Vector3.ONE, e)
				result["shadow_scale"] = shadow_dash.lerp(Vector3.ONE, e)
	return result


func play_attack_style(target_world_pos: Vector3, style: String = "", camera: Camera3D = null) -> void:
	_ensure_built()
	_cancel_active_animation()
	var resolved_style: String = normalize_attack_style(style)
	_last_attack_style = resolved_style
	var origin: Vector3 = position
	_attack_origin = origin
	var parent_3d: Node3D = get_parent() as Node3D
	var target_local: Vector3 = (
		parent_3d.to_local(target_world_pos)
		if parent_3d != null and parent_3d.is_inside_tree() and is_inside_tree()
		else target_world_pos
	)
	var cam_right: Vector3 = _get_active_camera_right(camera)
	_attack_style_geometry = compute_attack_style_geometry(
		origin,
		target_local,
		resolved_style,
		cam_right,
		animation_speed_scale
	)
	_attack_style_duration = float(_attack_style_geometry.get("duration", 0.3))
	if not is_inside_tree():
		_reset_unit_transforms()
		_reset_contact_shadow_style()
		if _model_node != null and is_instance_valid(_model_node):
			_reset_mini_facing_immediate()
		if _sprite != null:
			_sprite.modulate = _get_base_sprite_modulate()
		return

	_attack_origin = origin
	_attack_active = true
	_is_animating = true
	_holder_settled = false
	_spawn_attack_style_vfx(resolved_style, _attack_style_geometry)
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _model_node != null and is_instance_valid(_model_node):
		_turn_mini_toward_yaw(
			_compute_mini_yaw_toward(target_world_pos),
			minf(0.12, _attack_style_duration * 0.35)
		)
	_apply_attack_style_elapsed(0.0)

	var tween: Tween = _track_tween(create_tween())
	if tween == null:
		_clear_attack_vfx()
		_is_animating = false
		return
	tween.tween_method(_apply_attack_style_elapsed, 0.0, _attack_style_duration, _attack_style_duration)
	await tween.finished

	_clear_attack_vfx()
	position = _attack_origin
	_attack_active = false
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _model_node != null and is_instance_valid(_model_node):
		_turn_mini_toward_yaw(0.0, 0.12)
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_is_animating = false
	_holder_settled = false


func play_attack_toward(
	target_world_pos: Vector3,
	style: String = "",
	camera: Camera3D = null
) -> void:
	await play_attack_style(target_world_pos, style, camera)


func _apply_attack_style_elapsed(elapsed: float) -> void:
	var sample: Dictionary = sample_attack_style_pose(_attack_style_geometry, elapsed)
	position = sample.get("position", position) as Vector3
	if _sprite_holder != null:
		_sprite_holder.position = sample.get("holder_position", Vector3.ZERO) as Vector3
		_sprite_holder.rotation = sample.get("holder_rotation", Vector3.ZERO) as Vector3
		_sprite_holder.scale = sample.get("holder_scale", Vector3.ONE) as Vector3
	if _contact_shadow != null:
		_contact_shadow.scale = sample.get("shadow_scale", Vector3.ONE) as Vector3


func _clear_attack_vfx() -> void:
	for node: Node3D in _active_attack_vfx:
		if node != null and is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_active_attack_vfx.clear()


func _make_vfx_material(color: Color, emission_energy: float = 1.6, billboard: bool = false) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b, 1.0)
	mat.emission_energy_multiplier = emission_energy
	mat.render_priority = 7
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	return mat


func _make_vfx_mesh_node(node_name: String, mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.scale = scl
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


func _build_attack_style_vfx_root(style: String, geometry: Dictionary) -> Node3D:
	var resolved_style: String = normalize_attack_style(style)
	var root: Node3D = Node3D.new()
	root.name = "AttackVfx_%s" % resolved_style
	var flat_dir: Vector3 = geometry.get("flat_dir", Vector3.ZERO) as Vector3
	var dir_flat: Vector3 = Vector3(flat_dir.x, 0.0, flat_dir.z)
	var dir: Vector3 = dir_flat.normalized() if dir_flat.length_squared() > 0.0001 else Vector3.ZERO
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) if dir.length_squared() > 0.0001 else Vector3.RIGHT
	var yaw: float = atan2(dir.x, dir.z) if dir.length_squared() > 0.0001 else 0.0

	match resolved_style:
		ATTACK_STYLE_SWORD:
			var arc_mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.95, 0.78, 0.95), 1.8, true)
			var arc: MeshInstance3D = _make_vfx_mesh_node(
				"SlashArc",
				_get_slash_arc_mesh(),
				arc_mat,
				dir * 0.24 + Vector3(0.0, 0.56, 0.0),
				Vector3(0.68, 0.68, 0.68)
			)
			arc.rotation = Vector3(0.0, 0.0, -0.45 if dir.x < 0.0 else 0.45)
			root.add_child(arc)
			var glint_mat: StandardMaterial3D = _make_vfx_material(Color(0.68, 0.88, 1.0, 0.62), 1.4, true)
			var glint_arc: MeshInstance3D = _make_vfx_mesh_node(
				"SlashArcGlint",
				_get_slash_arc_mesh(),
				glint_mat,
				dir * 0.30 + side * 0.06 + Vector3(0.0, 0.50, 0.0),
				Vector3(0.42, 0.42, 0.42)
			)
			glint_arc.rotation = Vector3(0.0, 0.0, 0.55 if dir.x < 0.0 else -0.55)
			root.add_child(glint_arc)
		ATTACK_STYLE_AXE:
			var cleave_mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.64, 0.28, 0.94), 2.0, true)
			var cleave: MeshInstance3D = _make_vfx_mesh_node(
				"CleaveArc",
				_get_slash_arc_mesh(),
				cleave_mat,
				dir * 0.24 + Vector3(0.0, 0.58, 0.0),
				Vector3(1.15, 1.25, 1.15)
			)
			cleave.rotation = Vector3(0.0, 0.0, -0.25 if dir.x < 0.0 else 0.25)
			root.add_child(cleave)
			var shock_mesh: TorusMesh = TorusMesh.new()
			shock_mesh.inner_radius = 0.16
			shock_mesh.outer_radius = 0.31
			shock_mesh.rings = 18
			shock_mesh.ring_segments = 6
			var shock_mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.72, 0.34, 0.82), 1.7, false)
			var shock: MeshInstance3D = _make_vfx_mesh_node(
				"GroundShockwave",
				shock_mesh,
				shock_mat,
				Vector3(0.0, 0.05, 0.0),
				Vector3(0.72, 0.25, 0.72)
			)
			root.add_child(shock)
			var dust_mesh: QuadMesh = QuadMesh.new()
			dust_mesh.size = Vector2(0.34, 0.24)
			var dust_mat: StandardMaterial3D = _make_vfx_material(Color(DUST_COLOR.r, DUST_COLOR.g, DUST_COLOR.b, 0.42), 0.0, true)
			dust_mat.albedo_texture = _get_dust_texture()
			var dust: MeshInstance3D = _make_vfx_mesh_node(
				"ImpactDust",
				dust_mesh,
				dust_mat,
				dir * 0.26 + Vector3(0.0, 0.13, 0.0),
				Vector3(0.9, 0.9, 0.9)
			)
			root.add_child(dust)
		ATTACK_STYLE_LANCE:
			var line_mat: StandardMaterial3D = _make_vfx_material(Color(0.78, 0.92, 1.0, 0.80), 1.7, false)
			var line_box: BoxMesh = BoxMesh.new()
			line_box.size = Vector3(0.024, 0.024, 0.46)
			for i: int in range(3):
				var lane: float = (float(i) - 1.0) * 0.10
				var line: MeshInstance3D = _make_vfx_mesh_node(
					"SpeedLine_%d" % i,
					line_box,
					line_mat,
					dir * 0.26 + side * lane + Vector3(0.0, 0.48 + float(i % 2) * 0.10, 0.0),
					Vector3(1.0, 1.0, 1.0 + float(i % 2) * 0.25)
				)
				line.rotation.y = yaw
				root.add_child(line)
			var tip_mesh: BoxMesh = BoxMesh.new()
			tip_mesh.size = Vector3(0.05, 0.05, 0.16)
			var tip_mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.96, 0.78, 0.92), 2.0, false)
			var tip: MeshInstance3D = _make_vfx_mesh_node(
				"ThrustFlash",
				tip_mesh,
				tip_mat,
				dir * 0.36 + Vector3(0.0, 0.55, 0.0),
				Vector3.ONE
			)
			tip.rotation.y = yaw
			root.add_child(tip)
		ATTACK_STYLE_BOW:
			var streak_box: BoxMesh = BoxMesh.new()
			streak_box.size = Vector3(0.022, 0.022, 0.34)
			var streak_mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.90, 0.60, 0.82), 1.6, false)
			var streak: MeshInstance3D = _make_vfx_mesh_node(
				"BowReleaseStreak",
				streak_box,
				streak_mat,
				dir * 0.24 + Vector3(0.0, 0.58, 0.0),
				Vector3.ONE
			)
			streak.rotation.y = yaw
			root.add_child(streak)
			var glint_quad: QuadMesh = QuadMesh.new()
			glint_quad.size = Vector2(0.20, 0.20)
			var glint_mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.95, 0.72, 0.78), 1.5, true)
			glint_mat.albedo_texture = _get_glint_texture()
			var bow_glint: MeshInstance3D = _make_vfx_mesh_node(
				"BowReleaseGlint",
				glint_quad,
				glint_mat,
				dir * 0.16 + Vector3(0.0, 0.58, 0.0),
				Vector3(0.8, 0.8, 0.8)
			)
			root.add_child(bow_glint)
		ATTACK_STYLE_TOME:
			var ring_mesh: TorusMesh = TorusMesh.new()
			ring_mesh.inner_radius = 0.22
			ring_mesh.outer_radius = 0.30
			ring_mesh.rings = 24
			ring_mesh.ring_segments = 8
			var ring_mat: StandardMaterial3D = _make_vfx_material(Color(0.68, 0.50, 1.0, 0.86), 1.8, false)
			var cast_circle: MeshInstance3D = _make_vfx_mesh_node(
				"CastCircle",
				ring_mesh,
				ring_mat,
				Vector3(0.0, 0.065, 0.0),
				Vector3(0.8, 0.22, 0.8)
			)
			root.add_child(cast_circle)
			var inner_mesh: TorusMesh = TorusMesh.new()
			inner_mesh.inner_radius = 0.12
			inner_mesh.outer_radius = 0.16
			inner_mesh.rings = 18
			inner_mesh.ring_segments = 6
			var inner_mat: StandardMaterial3D = _make_vfx_material(Color(0.92, 0.82, 1.0, 0.72), 1.7, false)
			var inner_circle: MeshInstance3D = _make_vfx_mesh_node(
				"CastCircleInner",
				inner_mesh,
				inner_mat,
				Vector3(0.0, 0.075, 0.0),
				Vector3(0.8, 0.22, 0.8)
			)
			root.add_child(inner_circle)
			var glow_mesh: SphereMesh = SphereMesh.new()
			glow_mesh.radius = 0.085
			glow_mesh.height = 0.17
			glow_mesh.radial_segments = 12
			glow_mesh.rings = 6
			var glow_mat: StandardMaterial3D = _make_vfx_material(Color(0.86, 0.72, 1.0, 0.78), 2.2, false)
			var cast_glow: MeshInstance3D = _make_vfx_mesh_node(
				"CastGlow",
				glow_mesh,
				glow_mat,
				dir * 0.08 + Vector3(0.0, 0.56, 0.0),
				Vector3(0.85, 0.85, 0.85)
			)
			root.add_child(cast_glow)
		_:
			var claw_mat_a: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.46, 0.72, 0.92), 1.8, true)
			var claw_a: MeshInstance3D = _make_vfx_mesh_node(
				"ClawArc_0",
				_get_slash_arc_mesh(),
				claw_mat_a,
				dir * 0.22 + Vector3(0.0, 0.55, 0.0),
				Vector3(0.95, 0.80, 0.95)
			)
			claw_a.rotation = Vector3(0.0, 0.0, 0.62 if dir.x < 0.0 else -0.62)
			root.add_child(claw_a)
			var claw_mat_b: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.78, 0.86, 0.82), 1.6, true)
			var claw_b: MeshInstance3D = _make_vfx_mesh_node(
				"ClawArc_1",
				_get_slash_arc_mesh(),
				claw_mat_b,
				dir * 0.26 - side * 0.06 + Vector3(0.0, 0.48, 0.0),
				Vector3(0.78, 0.66, 0.78)
			)
			claw_b.rotation = Vector3(0.0, 0.0, -0.35 if dir.x < 0.0 else 0.35)
			root.add_child(claw_b)
	return root


func _spawn_attack_style_vfx(style: String, geometry: Dictionary) -> void:
	if not is_inside_tree():
		return
	var vfx_root: Node3D = _build_attack_style_vfx_root(style, geometry)
	if vfx_root == null or vfx_root.get_child_count() == 0:
		if vfx_root != null:
			vfx_root.free()
		return
	add_child(vfx_root)
	_active_attack_vfx.append(vfx_root)
	var duration: float = clampf(float(geometry.get("duration", 0.30)) * 0.95, 0.16, 0.42)
	var tw: Tween = vfx_root.create_tween()
	tw.set_parallel(true)
	for child: Node in vfx_root.get_children():
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi == null:
			continue
		var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
		if mat != null:
			var c: Color = mat.albedo_color
			tw.tween_property(mat, "albedo_color", Color(c.r, c.g, c.b, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(mat, "emission_energy_multiplier", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mi, "scale", mi.scale * 1.26, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		_active_attack_vfx.erase(vfx_root)
		if is_instance_valid(vfx_root):
			if vfx_root.get_parent() != null:
				vfx_root.get_parent().remove_child(vfx_root)
			vfx_root.queue_free()
	)


func play_dodge(show_popup: bool = true) -> void:
	_ensure_built()
	_dodge_duration = maxf(0.04, DODGE_TOTAL_TIME / clampf(animation_speed_scale, 0.25, 4.0))
	if show_popup:
		_spawn_popup("MISS", COLOR_POPUP_MISS, 40)
	if not is_inside_tree():
		reset_visual_state()
		return

	_cancel_active_animation()
	_is_animating = true
	_holder_settled = false
	await _run_dodge_motion()

	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_is_animating = false
	_holder_settled = false


func _run_dodge_motion() -> void:
	if _sprite_holder == null or _visual_root == null:
		return
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	_dodge_side = 1.0 if sin(_bob_phase * 1.7 + 0.3) >= 0.0 else -1.0
	_dodge_duration = maxf(0.04, DODGE_TOTAL_TIME / clampf(animation_speed_scale, 0.25, 4.0))
	_apply_dodge_elapsed(0.0)
	var dodge_tween: Tween = _track_tween(create_tween())
	if dodge_tween == null:
		return
	dodge_tween.tween_method(_apply_dodge_elapsed, 0.0, _dodge_duration, _dodge_duration)
	await dodge_tween.finished


func _apply_dodge_elapsed(elapsed: float) -> void:
	var base_elapsed: float = elapsed
	if _dodge_duration > 0.0001:
		base_elapsed = elapsed * (DODGE_TOTAL_TIME / _dodge_duration)
	var sample: Dictionary = sample_dodge_pose(_dodge_side, base_elapsed)
	if _visual_root != null:
		_visual_root.position = sample.get("visual_offset", Vector3.ZERO) as Vector3
	if _sprite_holder != null:
		_sprite_holder.position = sample.get("holder_position", Vector3.ZERO) as Vector3
		_sprite_holder.rotation = sample.get("holder_rotation", Vector3.ZERO) as Vector3
		_sprite_holder.scale = sample.get("holder_scale", Vector3.ONE) as Vector3
	if _contact_shadow != null:
		_contact_shadow.scale = sample.get("shadow_scale", Vector3.ONE) as Vector3


func play_spawn_in() -> void:
	_ensure_built()
	if not is_inside_tree():
		_is_animating = false
		_reset_unit_transforms()
		_reset_contact_shadow_style()
		if _sprite != null:
			_sprite.modulate = _get_base_sprite_modulate()
		_apply_fog_visibility()
		return

	_cancel_active_animation()
	_is_animating = true
	_holder_settled = false
	_apply_fog_visibility()
	_reset_unit_transforms()
	_reset_contact_shadow_style()
	_spawn_spawn_ring_burst()
	_apply_spawn_elapsed(0.0)

	var tw: Tween = _track_tween(create_tween())
	if tw == null:
		_is_animating = false
		return
	tw.tween_method(_apply_spawn_elapsed, 0.0, SPAWN_TOTAL_TIME, SPAWN_TOTAL_TIME)
	await tw.finished

	_reset_unit_transforms()
	_reset_contact_shadow_style()
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_is_animating = false
	_holder_settled = false


func _apply_spawn_elapsed(elapsed: float) -> void:
	var sample: Dictionary = sample_spawn_pose(elapsed)
	if _visual_root != null:
		_visual_root.position = sample.get("visual_offset", Vector3.ZERO) as Vector3
	if _sprite_holder != null:
		_sprite_holder.position = sample.get("holder_position", Vector3.ZERO) as Vector3
		_sprite_holder.rotation = sample.get("holder_rotation", Vector3.ZERO) as Vector3
		_sprite_holder.scale = sample.get("holder_scale", Vector3.ONE) as Vector3
	if _contact_shadow != null:
		_contact_shadow.scale = sample.get("shadow_scale", Vector3.ONE) as Vector3
	if _sprite != null:
		var tint: float = float(sample.get("tint_strength", 0.0))
		_sprite.modulate = _get_base_sprite_modulate().lerp(Color(1.6, 1.85, 2.2, 1.0), tint)


func play_hit_reaction(damage: int, is_crit: bool, is_miss: bool, show_popup: bool = true) -> void:
	_ensure_built()

	if show_popup:
		if is_miss:
			_spawn_popup("MISS", COLOR_POPUP_MISS, 40)
		elif is_crit:
			_spawn_popup("CRIT -%d!" % damage, COLOR_POPUP_CRIT, 50)
		else:
			_spawn_popup("-%d" % damage, COLOR_POPUP_DAMAGE, 44)

	if not is_inside_tree():
		if is_miss:
			reset_visual_state()
		return

	_is_animating = true
	var base_modulate: Color = _get_base_sprite_modulate()
	var holder_origin: Vector3 = Vector3.ZERO
	if _sprite_holder != null:
		_sprite_holder.rotation = Vector3.ZERO
		_sprite_holder.scale = Vector3.ONE

	if is_miss:
		await _run_dodge_motion()
	else:
		var shake_amp: float = 0.15 if is_crit else 0.09
		var flash_color: Color = Color(2.8, 1.72, 0.50, 1.0) if is_crit else Color(2.2, 0.65, 0.65, 1.0)

		_sprite.modulate = flash_color
		if is_crit:
			_spawn_ground_shockwave(COLOR_SHOCKWAVE_CRIT, 0.35, 2.45, 0.36)
			_spawn_ground_shockwave(COLOR_SHOCKWAVE_CRIT_CORE, 0.18, 1.55, 0.26)
		else:
			_spawn_ground_shockwave(COLOR_SHOCKWAVE_HIT, 0.24, 1.22, 0.22)

		var hit_tween: Tween = _track_tween(create_tween())
		hit_tween.tween_property(_sprite_holder, "position", Vector3(shake_amp, 0.02, 0.0), 0.045)
		hit_tween.tween_property(_sprite_holder, "position", Vector3(-shake_amp, 0.0, 0.0), 0.05)
		hit_tween.tween_property(_sprite_holder, "position", Vector3(shake_amp * 0.6, 0.01, 0.0), 0.045)
		hit_tween.tween_property(_sprite_holder, "position", Vector3(-shake_amp * 0.35, 0.0, 0.0), 0.045)
		hit_tween.tween_property(_sprite_holder, "position", holder_origin, 0.055)
		hit_tween.parallel().tween_property(_sprite, "modulate", base_modulate, 0.18)

		var punch_scale: Vector3 = Vector3(1.20, 0.86, 1.0) if is_crit else Vector3(1.10, 0.93, 1.0)
		var punch_tween: Tween = _track_tween(_sprite_holder.create_tween())
		punch_tween.tween_property(_sprite_holder, "scale", punch_scale, 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		punch_tween.tween_property(_sprite_holder, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await hit_tween.finished

	if _visual_root != null:
		_visual_root.position = Vector3.ZERO
		_visual_root.rotation = Vector3.ZERO
		_visual_root.scale = Vector3.ONE
	if _sprite_holder != null:
		_sprite_holder.position = holder_origin
		_sprite_holder.rotation = Vector3.ZERO
		_sprite_holder.scale = Vector3.ONE
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_reset_contact_shadow_style()
	_is_animating = false
	_holder_settled = false


func play_heal_effect(amount: int) -> void:
	_ensure_built()
	if amount > 0:
		_spawn_popup("+%d" % amount, COLOR_POPUP_HEAL, 44)
	await play_heal_reaction(amount, false)


func play_heal_reaction(amount: int, show_popup: bool = true) -> void:
	_ensure_built()
	if show_popup:
		_spawn_popup("+%d HP" % amount, COLOR_POPUP_HEAL, 44)

	if not is_inside_tree():
		return

	_is_animating = true
	var base_modulate: Color = _get_base_sprite_modulate()
	var heal_tint: Color = Color(0.75, 1.75, 0.95, 1.0)
	_spawn_heal_aura()

	var tween: Tween = _track_tween(create_tween())
	tween.set_parallel(true)
	tween.tween_property(_sprite, "modulate", heal_tint, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sprite_holder, "position", Vector3(0.0, 0.09, 0.0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sprite_holder, "scale", Vector3(1.06, 1.08, 1.06), 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tween.chain().set_parallel(true)
	tween.tween_property(_sprite, "modulate", base_modulate, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite_holder, "position", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite_holder, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

	if _sprite_holder != null:
		_sprite_holder.position = Vector3.ZERO
		_sprite_holder.rotation = Vector3.ZERO
		_sprite_holder.scale = Vector3.ONE
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_is_animating = false


func play_popup_text(text: String, color: Color) -> void:
	_ensure_built()
	_spawn_popup(text, color, 42)


## Warm rose-gold support-bond sparkle: floating label plus a gentle non-blocking
## scale/aura pulse. Safe out-of-tree, when dead, or when fog-hidden.
func play_bond_sparkle(label_text: String = "BOND+") -> void:
	_ensure_built()
	if not is_inside_tree() or not _is_alive or _fog_hidden or not visible:
		return
	var trimmed: String = label_text.strip_edges()
	if trimmed == "":
		trimmed = "BOND+"
	_spawn_popup(trimmed, COLOR_BOND_ROSE, 42)
	_play_bond_aura_pulse()


func _play_bond_aura_pulse() -> void:
	_cleanup_bond_pulse()
	if not is_inside_tree() or not _is_alive or _fog_hidden or not visible:
		return

	var aura_root: Node3D = _build_bond_aura_node()
	add_child(aura_root)
	_bond_aura = aura_root
	var ring: MeshInstance3D = aura_root.get_node_or_null("BondSparkleRing") as MeshInstance3D
	var glint: MeshInstance3D = aura_root.get_node_or_null("BondSparkleGlint") as MeshInstance3D
	var ring_mat: StandardMaterial3D = ring.material_override as StandardMaterial3D if ring != null else null
	var glint_mat: StandardMaterial3D = glint.material_override as StandardMaterial3D if glint != null else null
	_bond_aura_mat = ring_mat
	_bond_glint_mat = glint_mat

	var rose_gold: Color = COLOR_BOND_ROSE.lerp(Color("#ffd7a3"), 0.32)
	var duration: float = BOND_SPARKLE_PULSE_DURATION
	var fade_ring: Color = Color(rose_gold.r, rose_gold.g, rose_gold.b, 0.0)
	var fade_glint: Color = Color(COLOR_BOND_ROSE.r, COLOR_BOND_ROSE.g, COLOR_BOND_ROSE.b, 0.0)
	var pulse: Tween = create_tween()
	_bond_pulse_tween = pulse
	pulse.set_parallel(true)
	pulse.tween_property(aura_root, "scale", Vector3(1.16, 1.16, 1.16), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if ring != null and ring_mat != null:
		pulse.tween_property(ring, "scale", Vector3(0.90, 0.16, 0.90), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pulse.tween_property(ring_mat, "albedo_color", fade_ring, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pulse.tween_property(ring_mat, "emission_energy_multiplier", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if glint != null and glint_mat != null:
		pulse.tween_property(glint, "position", Vector3(0.0, POPUP_HEIGHT_OFFSET + _overhead + 0.34, 0.0), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		pulse.tween_property(glint, "scale", Vector3(1.12, 1.12, 1.12), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pulse.tween_property(glint_mat, "albedo_color", fade_glint, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pulse.tween_property(glint_mat, "emission_energy_multiplier", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pulse.chain().tween_callback(_on_bond_pulse_finished.bind(pulse))


func _build_bond_aura_node() -> Node3D:
	var aura_root: Node3D = Node3D.new()
	aura_root.name = "BondSparkleAura"
	aura_root.position = Vector3.ZERO
	aura_root.scale = Vector3(0.84, 0.84, 0.84)

	var rose_gold: Color = COLOR_BOND_ROSE.lerp(Color("#ffd7a3"), 0.32)
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.27
	ring_mesh.outer_radius = 0.39
	ring_mesh.rings = 22
	ring_mesh.ring_segments = 8

	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(rose_gold.r, rose_gold.g, rose_gold.b, 0.80)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(rose_gold.r, rose_gold.g, rose_gold.b, 1.0)
	ring_mat.emission_energy_multiplier = 1.7
	ring_mat.render_priority = 6

	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "BondSparkleRing"
	ring.mesh = ring_mesh
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0.0, 0.07, 0.0)
	ring.scale = Vector3(0.72, 0.20, 0.72)
	aura_root.add_child(ring)

	var glint_quad: QuadMesh = QuadMesh.new()
	glint_quad.size = Vector2(0.32, 0.32)
	var glint_mat: StandardMaterial3D = _make_vfx_material(
		Color(COLOR_BOND_ROSE.r, COLOR_BOND_ROSE.g, COLOR_BOND_ROSE.b, 0.86),
		1.8,
		true
	)
	glint_mat.albedo_texture = _get_glint_texture()
	var glint: MeshInstance3D = MeshInstance3D.new()
	glint.name = "BondSparkleGlint"
	glint.mesh = glint_quad
	glint.material_override = glint_mat
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.position = Vector3(0.0, POPUP_HEIGHT_OFFSET + _overhead + 0.10, 0.0)
	glint.scale = Vector3(0.72, 0.72, 0.72)
	aura_root.add_child(glint)
	return aura_root


func _on_bond_pulse_finished(tw: Tween) -> void:
	if tw != _bond_pulse_tween:
		return
	_bond_pulse_tween = null
	_cleanup_bond_aura_nodes()


func _cleanup_bond_pulse() -> void:
	if _bond_pulse_tween != null and _bond_pulse_tween.is_valid():
		_bond_pulse_tween.kill()
	_bond_pulse_tween = null
	_cleanup_bond_aura_nodes()


func _cleanup_bond_aura_nodes() -> void:
	if _bond_aura != null and is_instance_valid(_bond_aura):
		var parent_node: Node = _bond_aura.get_parent()
		if parent_node != null:
			parent_node.remove_child(_bond_aura)
		_bond_aura.free()
	_bond_aura = null
	_bond_aura_mat = null
	_bond_glint_mat = null


func play_skill_banner(skill_name: String, is_heal: bool = false) -> void:
	_ensure_built()
	var trimmed: String = skill_name.strip_edges()
	if trimmed == "":
		return

	var display_text: String = trimmed
	if not display_text.begins_with("★"):
		display_text = "★ %s" % display_text
	if (
		not is_heal
		and not display_text.ends_with("!")
		and not display_text.contains("+")
		and not display_text.contains("-")
	):
		display_text = "%s!" % display_text

	var text_col: Color = COLOR_POPUP_SKILL_CYAN if is_heal else COLOR_POPUP_SKILL_GOLD
	var outline_col: Color = Color(0.03, 0.12, 0.20, 1.0) if is_heal else Color(0.16, 0.09, 0.02, 1.0)
	_spawn_popup(display_text, text_col, 44, outline_col, 0.52, 0.36)


func play_impact_flash(flash_color: Color = Color(2.1, 0.72, 0.55, 1.0)) -> void:
	_ensure_built()
	if not is_inside_tree() or _sprite == null or _sprite_holder == null:
		return

	_is_animating = true
	var base_modulate: Color = _get_base_sprite_modulate()
	var holder_origin: Vector3 = Vector3.ZERO
	_sprite.modulate = flash_color
	_spawn_ground_shockwave(Color(flash_color.r, flash_color.g, flash_color.b, 0.55), 0.24, 1.35, 0.24)

	var flash_tween: Tween = _track_tween(create_tween())
	flash_tween.tween_property(_sprite_holder, "position", Vector3(0.07, 0.01, 0.0), 0.04)
	flash_tween.tween_property(_sprite_holder, "position", Vector3(-0.05, 0.0, 0.0), 0.045)
	flash_tween.tween_property(_sprite_holder, "position", holder_origin, 0.05)
	flash_tween.parallel().tween_property(_sprite, "modulate", base_modulate, 0.14)
	await flash_tween.finished

	if _sprite_holder != null:
		_sprite_holder.position = holder_origin
		_sprite_holder.rotation = Vector3.ZERO
		_sprite_holder.scale = Vector3.ONE
	if _sprite != null:
		_sprite.modulate = _get_base_sprite_modulate()
	_is_animating = false


func play_defeat() -> void:
	_ensure_built()
	_is_alive = false
	_selected = false
	_hovered = false
	_kill_mini_facing_tween()
	_update_ring_visibility()
	_update_contact_shadow_visibility()
	_update_class_identity_visibility()
	if _glint_sprite != null:
		_glint_sprite.visible = false

	if not is_inside_tree():
		visible = false
		return

	_is_animating = true
	_holder_settled = false
	var fade_sprite_color: Color = Color(0.95, 0.35, 0.35, 0.0)
	var fade_bar_color: Color = Color(1.0, 1.0, 1.0, 0.0)

	var tween: Tween = _track_tween(create_tween())
	tween.set_parallel(true)
	tween.tween_property(_visual_root, "scale", Vector3(0.05, 0.05, 0.05), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite, "modulate", fade_sprite_color, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_hp_bar_sprite, "modulate", fade_bar_color, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished

	visible = false
	_update_contact_shadow_visibility()
	_is_animating = false


func _spawn_ground_shockwave(color: Color, start_scale: float, end_scale: float, duration: float) -> void:
	if not is_inside_tree():
		return
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.22
	ring_mesh.outer_radius = 0.34
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 8

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b, 1.0)
	mat.emission_energy_multiplier = 1.8
	mat.render_priority = 6

	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "ImpactShockwave"
	ring.mesh = ring_mesh
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0.0, 0.055, 0.0)
	ring.scale = Vector3(start_scale, 0.25, start_scale)
	add_child(ring)

	var fade_col: Color = Color(color.r, color.g, color.b, 0.0)
	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(end_scale, 0.16, end_scale), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", fade_col, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "emission_energy_multiplier", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(ring):
			if ring.get_parent() != null:
				ring.get_parent().remove_child(ring)
			ring.queue_free()
	)


func _spawn_spawn_ring_burst() -> void:
	if not is_inside_tree():
		return
	var faction_col: Color = _get_faction_color(_faction).lightened(0.35)
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.26
	ring_mesh.outer_radius = 0.40
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 8

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(COLOR_SPAWN_RING.r, COLOR_SPAWN_RING.g, COLOR_SPAWN_RING.b, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.emission_enabled = true
	mat.emission = faction_col
	mat.emission_energy_multiplier = 2.0
	mat.render_priority = 6

	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "SpawnRingBurst"
	ring.mesh = ring_mesh
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.scale = Vector3(0.18, 0.26, 0.18)
	add_child(ring)

	var fade_col: Color = Color(faction_col.r, faction_col.g, faction_col.b, 0.0)
	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.8, 0.22, 1.8), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", fade_col, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "emission_energy_multiplier", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(ring):
			if ring.get_parent() != null:
				ring.get_parent().remove_child(ring)
			ring.queue_free()
	)


func _spawn_heal_aura() -> void:
	if not is_inside_tree():
		return
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.26
	ring_mesh.outer_radius = 0.38
	ring_mesh.rings = 22
	ring_mesh.ring_segments = 8

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = COLOR_HEAL_AURA
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(COLOR_HEAL_AURA.r, COLOR_HEAL_AURA.g, COLOR_HEAL_AURA.b, 1.0)
	mat.emission_energy_multiplier = 1.7
	mat.render_priority = 6

	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "HealAuraRing"
	ring.mesh = ring_mesh
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0.0, 0.07, 0.0)
	ring.scale = Vector3(0.72, 0.24, 0.72)
	add_child(ring)

	var fade_col: Color = Color(COLOR_HEAL_AURA.r, COLOR_HEAL_AURA.g, COLOR_HEAL_AURA.b, 0.0)
	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.3, 0.20, 1.3), 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "position", Vector3(0.0, 0.28, 0.0), 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", fade_col, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "emission_energy_multiplier", 0.0, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(ring):
			if ring.get_parent() != null:
				ring.get_parent().remove_child(ring)
			ring.queue_free()
	)

	# Soft vertical heal glow column rising from the pedestal.
	var col_mesh: CylinderMesh = CylinderMesh.new()
	col_mesh.top_radius = 0.20
	col_mesh.bottom_radius = 0.30
	col_mesh.height = 0.62
	col_mesh.radial_segments = 12
	col_mesh.rings = 1
	var col_mat: StandardMaterial3D = StandardMaterial3D.new()
	col_mat.albedo_color = Color(COLOR_HEAL_AURA.r, COLOR_HEAL_AURA.g, COLOR_HEAL_AURA.b, 0.24)
	col_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	col_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	col_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	col_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	col_mat.emission_enabled = true
	col_mat.emission = Color(COLOR_HEAL_AURA.r, COLOR_HEAL_AURA.g, COLOR_HEAL_AURA.b, 1.0)
	col_mat.emission_energy_multiplier = 1.1
	col_mat.render_priority = 5
	var glow_col: MeshInstance3D = MeshInstance3D.new()
	glow_col.name = "HealAuraColumn"
	glow_col.mesh = col_mesh
	glow_col.material_override = col_mat
	glow_col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow_col.position = Vector3(0.0, 0.36, 0.0)
	glow_col.scale = Vector3(0.7, 0.7, 0.7)
	add_child(glow_col)

	var col_fade: Color = Color(COLOR_HEAL_AURA.r, COLOR_HEAL_AURA.g, COLOR_HEAL_AURA.b, 0.0)
	var tw2: Tween = glow_col.create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(glow_col, "scale", Vector3(1.05, 1.15, 1.05), 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw2.tween_property(glow_col, "position", Vector3(0.0, 0.62, 0.0), 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw2.tween_property(col_mat, "albedo_color", col_fade, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.chain().tween_callback(func() -> void:
		if is_instance_valid(glow_col):
			if glow_col.get_parent() != null:
				glow_col.get_parent().remove_child(glow_col)
			glow_col.queue_free()
	)


func _spawn_slash_arc(flat_direction: Vector3) -> void:
	if not is_inside_tree():
		return
	var slash: MeshInstance3D = MeshInstance3D.new()
	slash.name = "WeaponSlashArc"
	slash.mesh = _get_slash_arc_mesh()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = COLOR_SLASH_ARC
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.86, 0.48, 1.0)
	mat.emission_energy_multiplier = 1.5
	mat.render_priority = 7
	slash.material_override = mat
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var dir_flat: Vector3 = Vector3(flat_direction.x, 0.0, flat_direction.z)
	if dir_flat.length_squared() > 0.0001:
		var local_dir: Vector3 = dir_flat.normalized()
		slash.position = Vector3(local_dir.x * 0.24, 0.56, local_dir.z * 0.24)
	else:
		slash.position = Vector3(0.0, 0.56, 0.0)
	slash.rotation = Vector3(0.0, 0.0, -0.5 if flat_direction.x < 0.0 else 0.5)
	slash.scale = Vector3(0.55, 0.55, 0.55)
	add_child(slash)

	var fade_col: Color = Color(COLOR_SLASH_ARC.r, COLOR_SLASH_ARC.g, COLOR_SLASH_ARC.b, 0.0)
	var tw: Tween = slash.create_tween()
	tw.set_parallel(true)
	tw.tween_property(slash, "scale", Vector3(1.22, 1.22, 1.22), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(slash, "rotation", Vector3(0.0, 0.0, 0.35 if flat_direction.x < 0.0 else -0.35), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", fade_col, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "emission_energy_multiplier", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(slash):
			if slash.get_parent() != null:
				slash.get_parent().remove_child(slash)
			slash.queue_free()
	)


static func _get_slash_arc_mesh() -> ArrayMesh:
	if _slash_arc_mesh != null:
		return _slash_arc_mesh
	var segs: int = 10
	var ang_start: float = deg_to_rad(-74.0)
	var ang_end: float = deg_to_rad(74.0)
	var outer_r: float = 0.38
	var max_thickness: float = 0.17
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(ang_start, ang_end, t0)
		var a1: float = lerpf(ang_start, ang_end, t1)
		var th0: float = 0.012 + max_thickness * sin(PI * t0)
		var th1: float = 0.012 + max_thickness * sin(PI * t1)
		var r_in0: float = outer_r - th0
		var r_in1: float = outer_r - th1
		var o0: Vector3 = Vector3(cos(a0) * outer_r, sin(a0) * outer_r, 0.0)
		var o1: Vector3 = Vector3(cos(a1) * outer_r, sin(a1) * outer_r, 0.0)
		var n0: Vector3 = Vector3(cos(a0) * r_in0, sin(a0) * r_in0, 0.0)
		var n1: Vector3 = Vector3(cos(a1) * r_in1, sin(a1) * r_in1, 0.0)
		# Flat +Z facing quad strip with double-sided material.
		var normal: Vector3 = Vector3(0.0, 0.0, 1.0)
		st.set_normal(normal)
		st.add_vertex(n0)
		st.set_normal(normal)
		st.add_vertex(o0)
		st.set_normal(normal)
		st.add_vertex(o1)
		st.set_normal(normal)
		st.add_vertex(n0)
		st.set_normal(normal)
		st.add_vertex(o1)
		st.set_normal(normal)
		st.add_vertex(n1)
	_slash_arc_mesh = st.commit()
	return _slash_arc_mesh


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# 1. 3D faction base pedestal disc.
	_pedestal_mesh = MeshInstance3D.new()
	_pedestal_mesh.name = "Pedestal"
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.height = PEDESTAL_HEIGHT
	cyl.top_radius = PEDESTAL_TOP_RADIUS
	cyl.bottom_radius = PEDESTAL_BOTTOM_RADIUS
	cyl.radial_segments = 24
	_pedestal_mesh.mesh = cyl
	_pedestal_mesh.position = Vector3(0.0, PEDESTAL_HEIGHT * 0.5, 0.0)
	_pedestal_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_pedestal_mat = StandardMaterial3D.new()
	_pedestal_mat.albedo_color = COLOR_FACTION_PLAYER
	_pedestal_mat.roughness = 0.42
	_pedestal_mat.metallic = 0.25
	_pedestal_mat.emission_enabled = true
	_pedestal_mat.emission = COLOR_FACTION_PLAYER
	_pedestal_mat.emission_energy_multiplier = 0.22
	_pedestal_mesh.material_override = _pedestal_mat
	_visual_root.add_child(_pedestal_mesh)

	# 2. Golden animated selection ring around the pedestal.
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "SelectionRing"
	var sel_torus: TorusMesh = TorusMesh.new()
	sel_torus.inner_radius = 0.36
	sel_torus.outer_radius = 0.44
	sel_torus.rings = 28
	sel_torus.ring_segments = 12
	_selection_ring.mesh = sel_torus
	_selection_ring.position = Vector3(0.0, 0.025, 0.0)
	_selection_ring.scale = Vector3(1.0, 0.32, 1.0)
	_selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selection_ring.visible = false

	_selection_ring_mat = StandardMaterial3D.new()
	_selection_ring_mat.albedo_color = COLOR_SELECTION_RING
	_selection_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection_ring_mat.emission_enabled = true
	_selection_ring_mat.emission = COLOR_SELECTION_RING
	_selection_ring_mat.emission_energy_multiplier = 1.5
	_selection_ring.material_override = _selection_ring_mat
	_visual_root.add_child(_selection_ring)

	# 3. Subtle hover highlight ring around the pedestal.
	_hover_ring = MeshInstance3D.new()
	_hover_ring.name = "HoverRing"
	var hover_torus: TorusMesh = TorusMesh.new()
	hover_torus.inner_radius = 0.37
	hover_torus.outer_radius = 0.415
	hover_torus.rings = 24
	hover_torus.ring_segments = 10
	_hover_ring.mesh = hover_torus
	_hover_ring.position = Vector3(0.0, 0.022, 0.0)
	_hover_ring.scale = Vector3(1.0, 0.25, 1.0)
	_hover_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_ring.visible = false

	var hover_mat: StandardMaterial3D = StandardMaterial3D.new()
	hover_mat.albedo_color = Color(COLOR_HOVER_RING.r, COLOR_HOVER_RING.g, COLOR_HOVER_RING.b, 0.85)
	hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_ring.material_override = hover_mat
	_visual_root.add_child(_hover_ring)

	# 3.5 Soft elliptical contact shadow grounding decal just above pedestal top (0.04).
	# Tactical path/overlay materials use higher render_priority (5+) so previews draw
	# over the shadow even when their world-Y offset is lower; no z-fighting with rings.
	_contact_shadow = MeshInstance3D.new()
	_contact_shadow.name = "ContactShadow"
	var shadow_quad: QuadMesh = QuadMesh.new()
	shadow_quad.size = Vector2(CONTACT_SHADOW_WIDTH, CONTACT_SHADOW_DEPTH)
	_contact_shadow.mesh = shadow_quad
	_contact_shadow.position = Vector3(0.0, CONTACT_SHADOW_Y, 0.0)
	_contact_shadow.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_contact_shadow_mat = StandardMaterial3D.new()
	_contact_shadow_mat.albedo_texture = _get_contact_shadow_texture()
	_contact_shadow_mat.albedo_color = Color(0.04, 0.055, 0.10, CONTACT_SHADOW_ALPHA)
	_contact_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_contact_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_contact_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_contact_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contact_shadow_mat.disable_receive_shadows = true
	_contact_shadow_mat.render_priority = -1
	_contact_shadow.material_override = _contact_shadow_mat
	_visual_root.add_child(_contact_shadow)
	_update_contact_shadow_visibility()

	# 3.6 Class-family pedestal trim ring (subtly differentiates armored/cavalry/flier/etc.).
	_class_trim_ring = MeshInstance3D.new()
	_class_trim_ring.name = "ClassTrimRing"
	var trim_torus: TorusMesh = TorusMesh.new()
	trim_torus.inner_radius = 0.392
	trim_torus.outer_radius = 0.416
	trim_torus.rings = 28
	trim_torus.ring_segments = 8
	_class_trim_ring.mesh = trim_torus
	_class_trim_ring.position = Vector3(0.0, CLASS_TRIM_RING_Y, 0.0)
	_class_trim_ring.scale = Vector3(1.0, 0.22, 1.0)
	_class_trim_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_class_trim_mat = StandardMaterial3D.new()
	_class_trim_mat.albedo_color = Color(COLOR_EMBLEM_SWORD.r, COLOR_EMBLEM_SWORD.g, COLOR_EMBLEM_SWORD.b, 0.62)
	_class_trim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_class_trim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_class_trim_mat.emission_enabled = true
	_class_trim_mat.emission = COLOR_EMBLEM_SWORD
	_class_trim_mat.emission_energy_multiplier = 0.85
	_class_trim_mat.render_priority = 1
	_class_trim_ring.material_override = _class_trim_mat
	_visual_root.add_child(_class_trim_ring)

	# 4. Sprite holder pivot & billboarded Sprite3D.
	_sprite_holder = Node3D.new()
	_sprite_holder.name = "SpriteHolder"
	_visual_root.add_child(_sprite_holder)

	_sprite = Sprite3D.new()
	_sprite.name = "UnitSprite"
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.transparent = true
	_sprite.centered = true
	_sprite.shaded = false
	_sprite.render_priority = 1
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.position = Vector3(0.0, PEDESTAL_HEIGHT + TARGET_SPRITE_HEIGHT * 0.5 + SPRITE_GROUND_OFFSET, 0.0)
	_sprite_holder.add_child(_sprite)

	# 5. Floating billboarded HP bar Sprite3D.
	_hp_bar_image = Image.create_empty(HP_BAR_TEX_WIDTH, HP_BAR_TEX_HEIGHT, false, Image.FORMAT_RGBA8)
	_hp_bar_texture = ImageTexture.create_from_image(_hp_bar_image)

	_hp_bar_sprite = Sprite3D.new()
	_hp_bar_sprite.name = "HpBar"
	_hp_bar_sprite.texture = _hp_bar_texture
	_hp_bar_sprite.pixel_size = HP_BAR_PIXEL_SIZE
	_hp_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_hp_bar_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_hp_bar_sprite.transparent = true
	_hp_bar_sprite.shaded = false
	_hp_bar_sprite.render_priority = 5
	_hp_bar_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_sprite.position = Vector3(0.0, HP_BAR_HEIGHT_OFFSET, 0.0)
	_visual_root.add_child(_hp_bar_sprite)

	# 6. Compact class emblem badge attached near the HP bar bottom-right.
	_class_emblem_backing = Sprite3D.new()
	_class_emblem_backing.name = "ClassEmblemBacking"
	_class_emblem_backing.texture = _get_emblem_backing_texture()
	_class_emblem_backing.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_class_emblem_backing.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_class_emblem_backing.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_class_emblem_backing.transparent = true
	_class_emblem_backing.shaded = false
	# In front of the bar, or the bar would cut the badge in half.
	_class_emblem_backing.render_priority = 6
	_class_emblem_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_class_emblem_backing.pixel_size = CLASS_EMBLEM_BACKING_HEIGHT / 64.0
	_class_emblem_backing.position = CLASS_EMBLEM_POSITION
	_visual_root.add_child(_class_emblem_backing)

	_class_emblem_sprite = Sprite3D.new()
	_class_emblem_sprite.name = "ClassEmblem"
	_class_emblem_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_class_emblem_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_class_emblem_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_class_emblem_sprite.transparent = true
	_class_emblem_sprite.shaded = false
	_class_emblem_sprite.render_priority = 7
	_class_emblem_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_class_emblem_sprite.pixel_size = CLASS_EMBLEM_ICON_HEIGHT / 48.0
	_class_emblem_sprite.position = CLASS_EMBLEM_POSITION + Vector3(0.0, 0.0, 0.01)
	_visual_root.add_child(_class_emblem_sprite)

	# 6.5 Compact status effect indicator pip mirrored on the HP bar left side.
	_status_badge_sprite = Sprite3D.new()
	_status_badge_sprite.name = "StatusBadge"
	_status_badge_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_badge_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_status_badge_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_status_badge_sprite.transparent = true
	_status_badge_sprite.shaded = false
	_status_badge_sprite.render_priority = 6
	_status_badge_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_status_badge_sprite.pixel_size = STATUS_BADGE_HEIGHT / float(STATUS_BADGE_CANVAS_SIZE)
	_status_badge_sprite.position = Vector3(
		-STATUS_BADGE_SIDE_OFFSET,
		HP_BAR_HEIGHT_OFFSET,
		0.01
	)
	_status_badge_sprite.visible = false
	_visual_root.add_child(_status_badge_sprite)

	# 7. Occasional weapon/armor glint sparkle (no per-frame node allocation).
	_glint_sprite = Sprite3D.new()
	_glint_sprite.name = "WeaponGlint"
	_glint_sprite.texture = _get_glint_texture()
	_glint_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glint_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glint_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_glint_sprite.transparent = true
	_glint_sprite.shaded = false
	_glint_sprite.render_priority = 6
	_glint_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint_sprite.pixel_size = 0.22 / 40.0
	_glint_sprite.position = Vector3(0.24, PEDESTAL_HEIGHT + TARGET_SPRITE_HEIGHT - 0.14, 0.05)
	_glint_sprite.visible = false
	_visual_root.add_child(_glint_sprite)

	# 8. Boss crown marker (procedural golden-crimson badge above the HP bar).
	_boss_marker_sprite = Sprite3D.new()
	_boss_marker_sprite.name = "BossCrownMarker"
	_boss_marker_sprite.texture = _get_boss_marker_texture()
	_boss_marker_sprite.pixel_size = BOSS_MARKER_HEIGHT / 64.0
	_boss_marker_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_boss_marker_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_boss_marker_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_boss_marker_sprite.transparent = true
	_boss_marker_sprite.shaded = false
	_boss_marker_sprite.render_priority = 8
	_boss_marker_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boss_marker_sprite.position = Vector3(0.0, HP_BAR_HEIGHT_OFFSET + BOSS_MARKER_Y_OFFSET, 0.0)
	_boss_marker_sprite.visible = false
	_visual_root.add_child(_boss_marker_sprite)

	_update_camera_locked_offsets()
	_update_class_identity_visibility()
	_update_boss_marker_visibility()


func _apply_sprite_texture(tex: Texture2D) -> void:
	if _sprite == null or tex == null:
		return
	_sprite.texture = tex
	if tex.get_width() >= 128 or tex.get_height() >= 128:
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tex_height: int = maxi(1, tex.get_height())
	_sprite.pixel_size = TARGET_SPRITE_HEIGHT / float(tex_height)
	_sprite.position = Vector3(0.0, PEDESTAL_HEIGHT + TARGET_SPRITE_HEIGHT * 0.5 + SPRITE_GROUND_OFFSET, 0.0)


func _apply_faction_and_acted_style() -> void:
	var faction_color: Color = _get_faction_color(_faction)

	if _pedestal_mat != null:
		if _has_acted:
			var dim_color: Color = faction_color.darkened(0.45)
			dim_color.s *= 0.45
			_pedestal_mat.albedo_color = dim_color
			_pedestal_mat.emission = dim_color
			_pedestal_mat.emission_energy_multiplier = 0.08
		else:
			_pedestal_mat.albedo_color = faction_color
			_pedestal_mat.emission = faction_color
			_pedestal_mat.emission_energy_multiplier = 0.45 if (_selected or _hovered) else 0.22

	if _sprite != null and not _is_animating:
		_sprite.modulate = _get_base_sprite_modulate()
	_apply_mini_acted_overlay()


func _get_base_sprite_modulate() -> Color:
	if _has_acted:
		return COLOR_ACTED_MODULATE
	if _hovered or _selected:
		return COLOR_HOVER_MODULATE
	return COLOR_ACTIVE_MODULATE


func _update_ring_visibility() -> void:
	if _selection_ring != null:
		_selection_ring.visible = _is_alive and _selected and not _fog_hidden
	if _hover_ring != null:
		_hover_ring.visible = _is_alive and _hovered and not _selected and not _fog_hidden


func _update_hp_bar(current_hp: int, max_hp: int, faction: String = "") -> void:
	var safe_max: int = maxi(1, max_hp)
	var safe_hp: int = clampi(current_hp, 0, safe_max)
	if safe_hp == _last_hp and safe_max == _last_max_hp and faction == _last_hp_faction:
		return

	var was_shown: bool = _last_hp >= 0 and faction == _last_hp_faction
	_last_hp = safe_hp
	_last_max_hp = safe_max
	_last_hp_faction = faction
	if was_shown and is_inside_tree() and is_visible_in_tree() and not _fog_hidden:
		_hp_run_from = _hp_fill
		_hp_run_elapsed = 0.0
		_hp_rest = maxf(_hp_rest, _hp_fill)
		_hp_rest_from = _hp_rest
		_hp_bar_running = true
	else:
		_hp_fill = _get_hp_share()
		_hp_rest = _hp_fill
		_hp_bar_running = false
	_paint_hp_bar()


## HP the bar stands for, or is running to.
func get_display_hp() -> int:
	return _last_hp


func _get_hp_share() -> float:
	return clampf(float(_last_hp) / float(maxi(1, _last_max_hp)), 0.0, 1.0)


func _advance_hp_bar(delta: float) -> void:
	_hp_run_elapsed += maxf(delta, 0.0) * _animation_speed_scale
	var goal: float = _get_hp_share()
	var run: float = clampf(_hp_run_elapsed / HP_RUN_TIME, 0.0, 1.0)
	_hp_fill = lerpf(_hp_run_from, goal, _ease_out_quad(run))
	var fading: float = clampf((_hp_run_elapsed - HP_RUN_TIME - HP_REST_HOLD) / HP_REST_TIME, 0.0, 1.0)
	_hp_rest = lerpf(_hp_rest_from, goal, fading)
	if fading >= 1.0:
		_hp_fill = goal
		_hp_rest = goal
		_hp_bar_running = false
	_paint_hp_bar()


func _paint_hp_bar() -> void:
	# The colour names the side; the length of the fill shows how much HP is left.
	var fill_base: Color = _get_hp_faction_color(_last_hp_faction)
	var fill_gloss: Color = fill_base.lightened(0.25)
	var fill_shade: Color = fill_base.darkened(0.25)

	# A dark edge all round, so that the bar stands off from any ground.
	_hp_bar_image.fill(COLOR_HP_BORDER)
	var gauge_start_x: int = HP_BAR_EDGE
	var gauge_end_x: int = HP_BAR_TEX_WIDTH - HP_BAR_EDGE
	var gauge_start_y: int = HP_BAR_EDGE
	var gauge_end_y: int = HP_BAR_TEX_HEIGHT - HP_BAR_EDGE
	var gauge_width: int = gauge_end_x - gauge_start_x
	var gauge_height: int = gauge_end_y - gauge_start_y

	var filled_px: int = int(round(_hp_fill * float(gauge_width)))
	if _hp_fill > 0.0 and filled_px == 0:
		filled_px = 1
	# Lost health behind the fill, or health on its way back in front of it.
	var rest_px: int = int(round(maxf(_hp_rest, _get_hp_share()) * float(gauge_width)))

	# Precompute vertical HP segment notch x-offsets (every 5 HP if max <= 35, else every 10 HP).
	var notch_offsets: Dictionary = {}
	var hp_step: int = 5 if _last_max_hp <= 35 else 10
	var mark_hp: int = hp_step
	while mark_hp < _last_max_hp:
		var notch_rel_x: int = int(round((float(mark_hp) / float(_last_max_hp)) * float(gauge_width)))
		if notch_rel_x > 0 and notch_rel_x < gauge_width:
			notch_offsets[notch_rel_x] = true
		mark_hp += hp_step

	for y: int in range(gauge_start_y, gauge_end_y):
		var rel_y: int = y - gauge_start_y
		var row_fill_col: Color = _sample_hp_row_color(rel_y, gauge_height, fill_gloss, fill_base, fill_shade)
		var row_notch_col: Color = row_fill_col.lerp(COLOR_HP_NOTCH_DARK, 0.30)
		var row_empty_col: Color = COLOR_HP_TROUGH_SHADOW if rel_y == 0 else COLOR_HP_TROUGH

		for x: int in range(gauge_start_x, gauge_end_x):
			var rel_x: int = x - gauge_start_x
			if rel_x < filled_px:
				if notch_offsets.has(rel_x):
					_hp_bar_image.set_pixel(x, y, row_notch_col)
				else:
					_hp_bar_image.set_pixel(x, y, row_fill_col)
			elif rel_x < rest_px:
				_hp_bar_image.set_pixel(x, y, COLOR_HP_REST)
			else:
				_hp_bar_image.set_pixel(x, y, row_empty_col)

	_hp_bar_texture.update(_hp_bar_image)


static func _sample_hp_row_color(
	rel_y: int,
	gauge_height: int,
	gloss: Color,
	base: Color,
	shade: Color
) -> Color:
	if rel_y <= 0:
		return gloss
	if rel_y == 1:
		return gloss.lerp(base, 0.48)
	var shade_start: int = maxi(2, gauge_height - 4)
	if rel_y >= shade_start:
		var shade_t: float = clampf(float(rel_y - shade_start + 1) / float(maxi(1, gauge_height - shade_start)), 0.0, 1.0)
		return base.lerp(shade, shade_t)
	return base


func _spawn_popup(
	text: String,
	color: Color,
	font_size: int = 42,
	outline_color: Color = Color(0.05, 0.07, 0.12, 1.0),
	drift_height: float = 0.45,
	hold_duration: float = 0.24
) -> void:
	if text == "" or not is_inside_tree():
		return

	var label: Label3D = Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.outline_modulate = outline_color
	label.outline_size = 10
	label.font_size = font_size
	label.pixel_size = 0.0052
	label.no_depth_test = true
	label.render_priority = 10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var stagger_idx: int = _active_popup_count
	_active_popup_count += 1
	var start_pos: Vector3 = Vector3(
		float((stagger_idx % 3) - 1) * 0.08,
		POPUP_HEIGHT_OFFSET + _overhead + float(stagger_idx) * 0.16,
		0.0
	)
	label.position = start_pos
	label.scale = Vector3(0.75, 0.75, 0.75)
	add_child(label)

	var end_pos: Vector3 = start_pos + Vector3(0.0, drift_height, 0.0)
	var fade_text: Color = Color(color.r, color.g, color.b, 0.0)
	var fade_outline: Color = Color(outline_color.r, outline_color.g, outline_color.b, 0.0)

	var tween: Tween = label.create_tween()
	tween.tween_property(label, "scale", Vector3(1.12, 1.12, 1.12), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "position", start_pos + Vector3(0.0, 0.16, 0.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector3.ONE, 0.08)
	tween.tween_interval(hold_duration)
	tween.tween_property(label, "position", end_pos, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate", fade_text, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(label, "outline_modulate", fade_outline, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_active_popup_count = maxi(0, _active_popup_count - 1)
		if is_instance_valid(label):
			label.queue_free()
	)


static func _get_faction_color(faction: String) -> Color:
	match faction:
		"player":
			return COLOR_FACTION_PLAYER
		"enemy":
			return COLOR_FACTION_ENEMY
		"ally":
			return COLOR_FACTION_ALLY
		_:
			return COLOR_FACTION_NEUTRAL


## The same colours in every UI theme, and stronger than the board: a pale skin colour is hard
## to tell apart on grass and snow.
static func _get_hp_faction_color(faction: String) -> Color:
	match faction:
		"player":
			return COLOR_HP_PLAYER
		"enemy":
			return COLOR_HP_ENEMY
		"ally":
			return COLOR_HP_ALLY
		_:
			return COLOR_FACTION_NEUTRAL


static func _resolve_unit_texture(
	unit: UnitInstance,
	registry: DataRegistry,
	_class_sprite_id_unused: String
) -> Texture2D:
	var appearance: Dictionary = _resolve_appearance(unit, registry)
	return appearance.get("texture") as Texture2D


static func _get_or_load_cached_path(path: String) -> Texture2D:
	if _texture_cache.has(path):
		var cached: Variant = _texture_cache[path]
		if cached is Texture2D:
			return cached as Texture2D
		return null

	var loaded: Texture2D = _load_png_texture(path)
	if loaded != null:
		_texture_cache[path] = loaded
	return loaded


static func _load_png_texture(path: String) -> Texture2D:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D

	if FileAccess.file_exists(path):
		var abs_path: String = ProjectSettings.globalize_path(path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)

	return null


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


static func _build_procedural_emblem(faction: String, initial: String) -> ImageTexture:
	var img: Image = Image.create_empty(PROCEDURAL_SIZE, PROCEDURAL_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var base_col: Color = _get_faction_color(faction)
	var light_col: Color = base_col.lightened(0.32)
	var dark_col: Color = base_col.darkened(0.38)
	var outline_col: Color = Color(0.07, 0.09, 0.14, 1.0)
	var rim_col: Color = Color(0.92, 0.94, 0.98, 1.0)

	# Draw a crisp 64x64 tactical unit crest (knightly heraldic shield + head crown).
	for y: int in range(PROCEDURAL_SIZE):
		for x: int in range(PROCEDURAL_SIZE):
			var dist_shield: float = _emblem_signed_distance(float(x) + 0.5, float(y) + 0.5)
			if dist_shield <= 0.0:
				var grad_t: float = clampf((float(y) - 8.0) / 48.0, 0.0, 1.0)
				if dist_shield > -2.2:
					img.set_pixel(x, y, outline_col)
				elif dist_shield > -4.0:
					img.set_pixel(x, y, rim_col)
				else:
					var fill_c: Color = light_col.lerp(dark_col, grad_t)
					# Subtle diagonal heraldic sheen.
					if (x + y) > 48 and (x + y) < 60:
						fill_c = fill_c.lightened(0.14)
					img.set_pixel(x, y, fill_c)

	# Stamp crisp 2x-scaled 5x7 uppercase class initial centered on the emblem.
	var glyph_rows: Array = GLYPHS_5X7.get(initial, GLYPHS_5X7["?"]) as Array
	var scale_px: int = 3
	var glyph_w: int = 5 * scale_px
	var glyph_h: int = 7 * scale_px
	var start_x: int = (PROCEDURAL_SIZE - glyph_w) / 2
	var start_y: int = 24

	# Drop shadow first.
	for gy: int in range(7):
		var row_str: String = String(glyph_rows[gy])
		for gx: int in range(5):
			if row_str.substr(gx, 1) == "1":
				for sy: int in range(scale_px):
					for sx: int in range(scale_px):
						var px: int = start_x + gx * scale_px + sx + 1
						var py: int = start_y + gy * scale_px + sy + 2
						if px >= 0 and px < PROCEDURAL_SIZE and py >= 0 and py < PROCEDURAL_SIZE:
							img.set_pixel(px, py, outline_col)

	# Foreground bright glyph.
	for gy: int in range(7):
		var row_str: String = String(glyph_rows[gy])
		for gx: int in range(5):
			if row_str.substr(gx, 1) == "1":
				for sy: int in range(scale_px):
					for sx: int in range(scale_px):
						var px: int = start_x + gx * scale_px + sx
						var py: int = start_y + gy * scale_px + sy
						if px >= 0 and px < PROCEDURAL_SIZE and py >= 0 and py < PROCEDURAL_SIZE:
							img.set_pixel(px, py, Color(0.98, 0.99, 1.0, 1.0))

	return ImageTexture.create_from_image(img)


static func _emblem_signed_distance(px: float, py: float) -> float:
	# Union of a circular crest top (head) and tapered heraldic shield body.
	var head_dist: float = Vector2(px - 32.0, py - 14.0).length() - 9.5

	var dx: float = absf(px - 32.0)
	var shield_dist: float = 100.0
	if py >= 16.0 and py <= 58.0:
		var t: float = clampf((py - 16.0) / 42.0, 0.0, 1.0)
		var half_w: float = 20.0 * (1.0 - 0.55 * t * t)
		if py > 46.0:
			var tip_t: float = (py - 46.0) / 12.0
			half_w = lerpf(half_w, 2.0, tip_t)
		var edge_x: float = dx - half_w
		var edge_top: float = 16.0 - py
		var edge_bot: float = py - 58.0
		shield_dist = maxf(edge_x, maxf(edge_top, edge_bot))

	return minf(head_dist, shield_dist)
