class_name CombatantRig
extends Control
## Procedural articulated 2D side-view fighter rig for CombatAnimationScreen.
## Strictly read-only visual observer: configure(unit, registry, is_left) only caches
## appearance data and never mutates simulation state. All shapes are drawn in _draw().

const RIG_WIDTH: float = 240.0
const RIG_HEIGHT: float = 250.0
const ORIGIN_X: float = 120.0
const ORIGIN_Y: float = 238.0
const OUTLINE_COLOR: Color = Color(0.035, 0.045, 0.065, 0.96)

# Optional Baku-rendered 3D combat flipbook strips (horizontal 8x 320x320 cells).
const COMBAT_ANIM_DIR: String = "res://assets/animations/combat/"
## The strips show one generic fighter per weapon type, not the unit that is attacking, so drawing
## them makes every attacker turn into someone else mid-swing. Off: the unit's own body attacks.
const DRAW_COMBAT_ANIM_STRIPS: bool = false
## How far cloth and cape move from the class colours towards the side's colour.
const FACTION_CLOTH_TINT: float = 0.80
const FACTION_CAPE_TINT: float = 0.80
const COMBAT_ANIM_STYLES: PackedStringArray = [
	"slash", "thrust", "heavy", "claw", "bow_release", "cast",
]
const COMBAT_ANIM_FRAMES: int = 8
const COMBAT_ANIM_CELL_SIZE: Vector2 = Vector2(320.0, 320.0)
# Cell-space feet/ground anchor (cell pixel that maps onto the rig origin).
const COMBAT_ANIM_CELL_FEET_ANCHOR: Vector2 = Vector2(160.0, 288.0)
# Rig-space tuning for mapping the cell onto the procedural rig local coordinates.
const COMBAT_ANIM_DRAW_SCALE: float = 1.0
const COMBAT_ANIM_DRAW_OFFSET: Vector2 = Vector2.ZERO

const VALID_STATES: PackedStringArray = [
	"idle", "windup", "attack", "cast", "dodge", "hit", "guard", "ko", "victory",
]

# Cache of style path -> Texture2D (or null for a confirmed load miss).
static var _combat_anim_cache: Dictionary = {}

const KNOWN_CLASSES: PackedStringArray = [
	"vanguard", "cavalier", "archer", "mage", "brigand", "knight",
	"paladin", "berserker", "dark_mage", "goblin_shaman", "skeleton_warrior",
	"wyvern_rider", "ironbreaker", "frost_warden", "frost_monarch",
	"night_ranger", "lantern_warden", "veil_queen", "cleric", "dancer",
]

# Cached appearance/identity data (public read-only surface for tests/HUD)
var unit_id: String = ""
var character_id: String = ""
var display_name: String = ""
var faction: String = ""
var class_id: String = ""
var class_key: String = ""
var is_left: bool = true
var facing_sign: float = 1.0
var weapon_category: String = "sword"
var weapon_visual: String = "sword"
var movement_type: String = "infantry"
var mount_type: String = "none"
var armor_style: String = "plate"
var body_style: String = "human"
var headgear_style: String = "none"
var shield_style: String = "none"
var cape_style: String = "none"
var offhand_style: String = "none"
var aura_style: String = "none"
var config: Dictionary = {}

var primary_color: Color = Color("#3c6fa8")
var secondary_color: Color = Color("#c9a24b")
var trim_color: Color = Color("#e5c158")
var cape_color: Color = Color("#1f3350")
var metal_color: Color = Color("#b8c4d6")
var skin_color: Color = Color("#e0b28e")
var hair_color: Color = Color("#4a3022")
var leather_color: Color = Color("#6b4a2e")
var magic_color: Color = Color("#7dd3fc")
var eye_color: Color = Color("#fef3c7")
var token_color: Color = Color("#f59e0b")
var class_color: Color = Color("#e5c158")

# Pose state
var _state: String = "idle"
var _duration: float = 0.3
var _elapsed: float = 0.0
var _phase: float = 0.0
var _opts: Dictionary = {}
var _time: float = 0.0
var _idle_seed: float = 0.0
var _flash_remaining: float = 0.0
var _flash_duration: float = 0.16
var _flash_tint: Color = Color(1.0, 0.65, 0.5)
var _visual_tint: Color = Color.WHITE
var _alpha: float = 1.0
var _pose: Dictionary = {}
var _overall_scale: float = 1.0
var _leg_len: float = 58.0
var _torso_len: float = 60.0
var _head_r: float = 14.0
var _shoulder_w: float = 40.0
var _hip_w: float = 30.0
var _upper_arm: float = 20.0
var _lower_arm: float = 22.0
var _weapon_len: float = 58.0
var _quiver: bool = false
var _beard: bool = false
var _wings: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(RIG_WIDTH, RIG_HEIGHT)
	size = Vector2(RIG_WIDTH, RIG_HEIGHT)
	visible = true
	_recompute_pose()


func _ready() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	advance(delta)


# ---------------------------------------------------------------------------
# Public Contract Surface
# ---------------------------------------------------------------------------

func configure(unit: UnitInstance, registry: DataRegistry, p_is_left: bool) -> void:
	unit_id = unit.unit_id if unit != null else ""
	character_id = unit.character_id if unit != null else ""
	display_name = unit.display_name if (unit != null and unit.display_name != "") else unit_id
	faction = unit.faction if unit != null else ""
	is_left = p_is_left
	facing_sign = 1.0 if is_left else -1.0

	var active_class: String = unit.active_class_id if unit != null else ""
	class_id = active_class
	var class_def: ClassDef = null
	if registry != null and active_class != "":
		class_def = registry.get_class_def(active_class)
		movement_type = class_def.movement_type if class_def != null else "infantry"
	else:
		movement_type = "infantry"

	var equipped_weapon: ItemInstance = unit.get_equipped_weapon() if unit != null else null
	var weapon_def: ItemDef = null
	if registry != null and equipped_weapon != null:
		weapon_def = registry.get_item_def(equipped_weapon.item_id)
	var equipped_category: String = weapon_def.weapon_category if weapon_def != null else ""
	var is_magical: bool = weapon_def != null and (
		weapon_def.damage_type == "magical" or weapon_def.weapon_category == "tome"
	)

	var spec: Dictionary = _get_class_spec(class_id, movement_type, class_def, equipped_category)
	class_key = String(spec.get("class_key", class_id))
	weapon_category = equipped_category
	if weapon_category == "" and class_def != null and not class_def.weapon_categories.is_empty():
		weapon_category = class_def.weapon_categories[0]
	if weapon_category == "":
		weapon_category = String(spec.get("weapon_category", "sword"))

	mount_type = String(spec.get("mount", "none"))
	armor_style = String(spec.get("armor", "plate"))
	body_style = String(spec.get("body", "human"))
	headgear_style = String(spec.get("headgear", "none"))
	shield_style = String(spec.get("shield", "none"))
	cape_style = String(spec.get("cape", "none"))
	offhand_style = String(spec.get("offhand", "none"))
	aura_style = String(spec.get("aura", "none"))
	_quiver = bool(spec.get("quiver", false))
	_beard = bool(spec.get("beard", false))
	_wings = mount_type == "wyvern"
	weapon_visual = _resolve_weapon_visual(class_key, spec, weapon_category, is_magical)
	_overall_scale = float(spec.get("scale", 1.0))

	# Per-character palette variation: character/unit id hash tints class colors,
	# adds a unique token accent and hair/emblem variation without losing class read.
	var id_key: String = character_id if character_id != "" else unit_id
	if id_key == "":
		id_key = display_name
	var id_hash: int = absi(hash(id_key + ":" + class_key))
	_idle_seed = float(id_hash % 628) / 100.0
	var hue_shift: float = (float(id_hash % 360) / 360.0 - 0.5) * 0.08
	var val_shift: float = (float((id_hash / 360) % 100) / 100.0 - 0.5) * 0.10
	var token_hue: float = float((id_hash / 7) % 360) / 360.0
	token_color = Color.from_hsv(token_hue, 0.52, 0.92)

	primary_color = _vary_color(spec.get("primary", Color("#3c6fa8")) as Color, hue_shift, val_shift)
	secondary_color = _vary_color(spec.get("secondary", Color("#c9a24b")) as Color, -hue_shift * 0.6, val_shift * 0.6)
	var base_trim: Color = spec.get("trim", Color("#e5c158")) as Color
	trim_color = base_trim.lerp(token_color, 0.30)
	cape_color = _vary_color(spec.get("cape_color", primary_color.darkened(0.30)) as Color, hue_shift * 0.6, val_shift * 0.5)
	metal_color = spec.get("metal", Color("#b8c4d6")) as Color
	magic_color = spec.get("magic", Color("#7dd3fc")) as Color
	leather_color = spec.get("leather", Color("#6b4a2e")) as Color
	skin_color = _vary_color(spec.get("skin", Color("#e0b28e")) as Color, hue_shift * 0.25, val_shift * 0.35)
	var spec_hair: Variant = spec.get("hair", null)
	if spec_hair is Color:
		hair_color = _vary_color(spec_hair as Color, hue_shift * 0.5, val_shift * 0.5)
	else:
		hair_color = _pick_character_hair(id_hash, body_style)
	eye_color = spec.get("eye", Color("#fef3c7")) as Color
	class_color = base_trim.lerp(primary_color, 0.35)
	_tint_cloth_by_faction()

	_configure_metrics()

	config = {
		"class_id": class_id,
		"class_key": class_key,
		"character_key": id_key,
		"character_id": character_id,
		"unit_id": unit_id,
		"faction": faction,
		"weapon_category": weapon_category,
		"weapon_visual": weapon_visual,
		"movement_type": movement_type,
		"mount": mount_type,
		"armor": armor_style,
		"body": body_style,
		"headgear": headgear_style,
		"shield": shield_style,
		"cape": cape_style,
		"offhand": offhand_style,
		"aura": aura_style,
		"primary": primary_color,
		"secondary": secondary_color,
		"trim": trim_color,
		"cape_color": cape_color,
		"metal": metal_color,
		"magic": magic_color,
		"token_color": token_color,
		"class_color": class_color,
		"scale": _overall_scale,
		"is_mounted": mount_type != "none",
		"is_flier": mount_type == "wyvern",
	}

	reset_pose()


func _tint_cloth_by_faction() -> void:
	var side_color: Color
	match faction:
		"player":
			side_color = TacticalUiTheme.COLOR_PLAYER_BLUE
		"enemy":
			side_color = TacticalUiTheme.COLOR_ENEMY_CRIMSON
		"ally":
			side_color = TacticalUiTheme.COLOR_ALLY_GREEN
		_:
			return
	cape_color = cape_color.lerp(side_color.darkened(0.30), FACTION_CAPE_TINT)
	# A skeleton's primary colour is its bones, not cloth.
	if body_style != "skeleton":
		primary_color = primary_color.lerp(side_color.darkened(0.15), FACTION_CLOTH_TINT)


func copy_appearance_from(other: CombatantRig) -> void:
	# Lightweight visual snapshot helper for afterimages/ghosts; never touches simulation state.
	if other == null:
		return
	unit_id = other.unit_id
	character_id = other.character_id
	display_name = other.display_name
	faction = other.faction
	class_id = other.class_id
	class_key = other.class_key
	is_left = other.is_left
	facing_sign = other.facing_sign
	weapon_category = other.weapon_category
	weapon_visual = other.weapon_visual
	movement_type = other.movement_type
	mount_type = other.mount_type
	armor_style = other.armor_style
	body_style = other.body_style
	headgear_style = other.headgear_style
	shield_style = other.shield_style
	cape_style = other.cape_style
	offhand_style = other.offhand_style
	aura_style = other.aura_style
	config = other.config.duplicate(true)
	primary_color = other.primary_color
	secondary_color = other.secondary_color
	trim_color = other.trim_color
	cape_color = other.cape_color
	metal_color = other.metal_color
	skin_color = other.skin_color
	hair_color = other.hair_color
	leather_color = other.leather_color
	magic_color = other.magic_color
	eye_color = other.eye_color
	token_color = other.token_color
	class_color = other.class_color
	_overall_scale = other._overall_scale
	_leg_len = other._leg_len
	_torso_len = other._torso_len
	_head_r = other._head_r
	_shoulder_w = other._shoulder_w
	_hip_w = other._hip_w
	_upper_arm = other._upper_arm
	_lower_arm = other._lower_arm
	_weapon_len = other._weapon_len
	_quiver = other._quiver
	_beard = other._beard
	_wings = other._wings
	_state = other._state
	_duration = other._duration
	_elapsed = other._elapsed
	_phase = other._phase
	_opts = other._opts.duplicate(true)
	_time = other._time
	_idle_seed = other._idle_seed
	_flash_remaining = 0.0
	_flash_duration = other._flash_duration
	_flash_tint = other._flash_tint
	_alpha = float(other._pose.get("alpha", 1.0))
	_visual_tint = Color.WHITE
	size = other.size
	_recompute_pose()
	_apply_modulate()
	queue_redraw()


func set_state(state: String, duration: float = 0.3, opts: Dictionary = {}) -> void:
	var clean_state: String = state.strip_edges().to_lower()
	if not VALID_STATES.has(clean_state):
		clean_state = "idle"
	_state = clean_state
	_duration = maxf(0.01, duration)
	_opts = opts.duplicate(true)
	_elapsed = 0.0
	_phase = 0.0
	if clean_state == "idle":
		_elapsed = 0.0
	elif _opts.has("phase"):
		_phase = clampf(float(_opts.get("phase", 0.0)), 0.0, 1.0)
		_elapsed = _phase * _duration
	_recompute_pose()
	_apply_modulate()
	queue_redraw()


func advance(delta: float) -> void:
	if delta > 0.0:
		_time += delta
		if _flash_remaining > 0.0:
			_flash_remaining = maxf(0.0, _flash_remaining - delta)
		if _state == "idle":
			_elapsed = 0.0
			_phase = 0.0
		elif _state == "ko" or _state == "victory":
			_elapsed += delta
			_phase = clampf(_elapsed / maxf(0.001, _duration), 0.0, 1.0)
		else:
			_elapsed += delta
			if _elapsed >= _duration:
				_state = "idle"
				_elapsed = 0.0
				_phase = 0.0
				_opts.clear()
			else:
				_phase = clampf(_elapsed / _duration, 0.0, 1.0)
	_recompute_pose()
	_apply_modulate()
	queue_redraw()


func get_state() -> String:
	return _state


# ---------------------------------------------------------------------------
# Optional Baku Combat Flipbooks (read-only, graceful fallback)
# ---------------------------------------------------------------------------

static func clear_combat_anim_cache() -> void:
	_combat_anim_cache.clear()


static func normalize_combat_anim_style(style: String) -> String:
	var key: String = style.strip_edges().to_lower()
	var is_crit: bool = false
	if key.begins_with("crit_") or key.begins_with("crit ") or key.begins_with("crit-"):
		is_crit = true
		key = key.substr(5).strip_edges().replace(" ", "_").replace("-", "_")
	var base: String = _normalize_combat_anim_base_style(key)
	if base == "":
		return ""
	if is_crit:
		return "crit_" + base
	return base


static func _normalize_combat_anim_base_style(key: String) -> String:
	match key:
		"slash", "sword", "blade":
			return "slash"
		"thrust", "lance", "spear", "pierce", "stab":
			return "thrust"
		"heavy", "axe", "hammer", "smash", "cleave":
			return "heavy"
		"claw", "claws", "bite", "fang", "fangs":
			return "claw"
		"bow_release", "bow", "arrow", "shoot", "shot", "ranged":
			return "bow_release"
		"cast", "magic", "spell", "tome", "staff":
			return "cast"
		_:
			return ""


static func crit_style_for(style: String) -> String:
	var normalized: String = normalize_combat_anim_style(style)
	if normalized == "":
		return ""
	if normalized.begins_with("crit_"):
		return normalized
	return "crit_" + normalized


static func crit_base_style_for(style: String) -> String:
	var normalized: String = normalize_combat_anim_style(style)
	if normalized == "":
		return ""
	if normalized.begins_with("crit_"):
		return normalized.substr(5)
	return normalized


static func combat_anim_path(style: String) -> String:
	var normalized: String = normalize_combat_anim_style(style)
	if normalized == "":
		return ""
	return "%s%s.png" % [COMBAT_ANIM_DIR, normalized]


static func load_combat_anim_sheet(style: String) -> Texture2D:
	var normalized: String = normalize_combat_anim_style(style)
	if normalized == "":
		return null
	var path: String = "%s%s.png" % [COMBAT_ANIM_DIR, normalized]
	if _combat_anim_cache.has(path):
		var cached: Variant = _combat_anim_cache[path]
		if cached is Texture2D:
			return cached as Texture2D
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	# Cache misses (including absent/unimported files) so repeated draws stay cheap.
	_combat_anim_cache[path] = tex
	return tex


static func has_combat_anim_style(style: String) -> bool:
	return load_combat_anim_sheet(style) != null


static func frame_index_for_phase(phase: float) -> int:
	var t: float = clampf(phase, 0.0, 1.0)
	var frame: int = int(floor(t * float(COMBAT_ANIM_FRAMES)))
	return clampi(frame, 0, COMBAT_ANIM_FRAMES - 1)


static func flipbook_source_rect(frame: int) -> Rect2:
	var f: int = clampi(frame, 0, COMBAT_ANIM_FRAMES - 1)
	return Rect2(Vector2(float(f) * COMBAT_ANIM_CELL_SIZE.x, 0.0), COMBAT_ANIM_CELL_SIZE)


static func flipbook_draw_rect() -> Rect2:
	var cell: Vector2 = COMBAT_ANIM_CELL_SIZE * COMBAT_ANIM_DRAW_SCALE
	var anchor: Vector2 = COMBAT_ANIM_CELL_FEET_ANCHOR * COMBAT_ANIM_DRAW_SCALE
	return Rect2(COMBAT_ANIM_DRAW_OFFSET - anchor, cell)


func get_active_flipbook_style() -> String:
	if _state != "attack" and _state != "cast":
		return ""
	var opts_style: String = normalize_combat_anim_style(String(_opts.get("style", "")))
	var explicit_crit: bool = opts_style.begins_with("crit_")
	var base_style: String = ""
	if explicit_crit:
		base_style = crit_base_style_for(opts_style)
	elif opts_style != "":
		base_style = opts_style
	if base_style == "":
		base_style = normalize_combat_anim_style(_default_style_for_state(_state))
	if base_style == "":
		return ""
	# Specialized crit strips are opt-in via opts.crit (or explicit crit_* style)
	# and only during strike states; missing/unimported crit strips silently fall
	# back to the normal base strip, then procedural rendering.
	var wants_crit: bool = explicit_crit or bool(_opts.get("crit", false))
	if wants_crit:
		var crit_style: String = crit_style_for(base_style)
		if crit_style != "" and load_combat_anim_sheet(crit_style) != null:
			return crit_style
	if load_combat_anim_sheet(base_style) == null:
		return ""
	return base_style


func get_active_flipbook_sheet() -> Texture2D:
	var style: String = get_active_flipbook_style()
	if style == "":
		return null
	return load_combat_anim_sheet(style)


func get_active_flipbook_frame() -> int:
	return frame_index_for_phase(_phase)


func accent_signature() -> String:
	return "%s|%s|%s|%s" % [
		trim_color.to_html(),
		token_color.to_html(),
		cape_color.to_html(),
		hair_color.to_html(),
	]


func get_pose_snapshot() -> Dictionary:
	var snap: Dictionary = _pose.duplicate(true)
	snap["state"] = _state
	snap["elapsed"] = _elapsed
	snap["duration"] = _duration
	snap["phase"] = _phase
	snap["class_id"] = class_id
	snap["class_key"] = class_key
	snap["weapon_category"] = weapon_category
	snap["weapon_visual"] = weapon_visual
	snap["flash"] = clampf(_flash_remaining / maxf(0.001, _flash_duration), 0.0, 1.0)
	snap["alpha"] = float(_pose.get("alpha", 1.0))
	return snap


func reset_pose() -> void:
	_state = "idle"
	_duration = 0.3
	_elapsed = 0.0
	_phase = 0.0
	_opts.clear()
	_flash_remaining = 0.0
	_alpha = 1.0
	_visual_tint = Color.WHITE
	_recompute_pose()
	_apply_modulate()
	queue_redraw()


func trigger_flash(duration: float = 0.16, tint: Color = Color(1.0, 0.62, 0.5)) -> void:
	_flash_duration = maxf(0.03, duration)
	_flash_remaining = _flash_duration
	_flash_tint = tint
	_apply_modulate()
	queue_redraw()


func set_visual_tint(tint: Color) -> void:
	_visual_tint = tint
	_apply_modulate()
	queue_redraw()


func clear_visual_tint() -> void:
	set_visual_tint(Color.WHITE)


func set_facing(p_is_left: bool) -> void:
	is_left = p_is_left
	facing_sign = 1.0 if is_left else -1.0
	_recompute_pose()
	queue_redraw()


func transform_rig_point_to_stage(point: Vector2, pivot_pos: Vector2) -> Vector2:
	return pivot_pos + Vector2(point.x * facing_sign * _overall_scale, point.y * _overall_scale)


func get_weapon_tip_stage_position() -> Vector2:
	# Global-ish stage position helper using current control transform (headless safe).
	var local_tip: Variant = _pose.get("weapon_tip", Vector2(0.0, -90.0))
	var tip: Vector2 = local_tip as Vector2
	var facing_tip: Vector2 = Vector2((ORIGIN_X + tip.x * facing_sign) * scale.x, ORIGIN_Y + tip.y * scale.y)
	if get_parent() is Control:
		var parent_ctrl: Control = get_parent() as Control
		return parent_ctrl.position + position + facing_tip
	return position + facing_tip


# ---------------------------------------------------------------------------
# Appearance Resolution & Class Specs (all 19 classes + fallbacks)
# ---------------------------------------------------------------------------

func _resolve_weapon_visual(p_class_key: String, spec: Dictionary, category: String, is_magical: bool) -> String:
	var default_visual: String = String(spec.get("weapon_visual", spec.get("weapon", "sword")))
	var default_category: String = String(spec.get("weapon_category", "sword"))
	# Keep each class's signature weapon look for its default category (or unarmed/unspecified),
	# but honor equipped weapon swaps (including mid-duel break auto-equips) via the category match.
	if category == default_category or category == "":
		return default_visual
	# Dual-kit iconic classes keep their signature blade/hammer for their native starting kits
	# (e.g. Boneguard skeleton carrying a lance still reads as the rusty-bladed Skeleton Warrior).
	if p_class_key == "skeleton_warrior" and (category == "sword" or category == "lance"):
		return default_visual
	if p_class_key == "ironbreaker" and (category == "axe" or category == "lance"):
		return default_visual
	match category:
		"staff":
			return "sun_staff"
		"tome":
			match p_class_key:
				"cleric":
					return "sun_staff"
				"dark_mage":
					return "dusk_staff"
				"goblin_shaman":
					return "bone_staff"
				"veil_queen":
					return "moon_staff"
				"frost_monarch":
					return "frozen_greatsword"
				"lantern_warden":
					return "lantern_spear"
				_:
					return "arcane_staff"
		"bow":
			return "recurve_bow"
		"axe":
			match p_class_key:
				"berserker":
					return "huge_axe"
				"ironbreaker":
					return "war_hammer"
				_:
					return "axe"
		"lance", "spear":
			match p_class_key:
				"frost_warden":
					return "ice_spear"
				"lantern_warden":
					return "lantern_spear"
				"paladin":
					return "ornate_lance"
				_:
					return "lance"
		"sword":
			match p_class_key:
				"frost_monarch":
					return "frozen_greatsword"
				"skeleton_warrior":
					return "rusty_blade"
				_:
					return "sword"
	if is_magical:
		return "arcane_staff"
	return default_visual


func _get_class_spec(id: String, movement: String, class_def: ClassDef, equipped_category: String) -> Dictionary:
	var key: String = id.strip_edges().to_lower()
	var spec: Dictionary = {}
	match key:
		"vanguard":
			spec = {
				"class_key": "vanguard", "weapon_visual": "sword", "weapon_category": "sword",
				"shield": "kite", "armor": "plate", "body": "human", "headgear": "helm_open",
				"cape": "short", "mount": "none", "offhand": "none", "aura": "none",
				"primary": Color("#2f5f91"), "secondary": Color("#c9a24b"), "trim": Color("#e5c158"),
				"cape_color": Color("#1d3a5c"), "metal": Color("#b8c4d6"), "magic": Color("#ffd67a"),
			}
		"cavalier":
			spec = {
				"class_key": "cavalier", "weapon_visual": "lance", "weapon_category": "lance",
				"shield": "none", "armor": "plate", "body": "human", "headgear": "helm_open",
				"cape": "short", "mount": "horse", "offhand": "none", "aura": "none",
				"primary": Color("#3b6ea5"), "secondary": Color("#d9b45a"), "trim": Color("#e8c66b"),
				"cape_color": Color("#24466e"), "metal": Color("#c0cad8"), "magic": Color("#ffd67a"),
			}
		"archer":
			spec = {
				"class_key": "archer", "weapon_visual": "recurve_bow", "weapon_category": "bow",
				"shield": "none", "armor": "leather", "body": "human", "headgear": "hood",
				"cape": "short", "mount": "none", "offhand": "none", "aura": "none",
				"quiver": true,
				"primary": Color("#3f6b45"), "secondary": Color("#8a5a32"), "trim": Color("#d8b25c"),
				"cape_color": Color("#2b4a33"), "metal": Color("#9aa7b0"), "magic": Color("#d7f29c"),
				"leather": Color("#7a5230"),
			}
		"mage":
			spec = {
				"class_key": "mage", "weapon_visual": "arcane_staff", "weapon_category": "tome",
				"shield": "none", "armor": "robe", "body": "human", "headgear": "circlet",
				"cape": "long", "mount": "none", "offhand": "orb", "aura": "arcane",
				"primary": Color("#5546a3"), "secondary": Color("#d8c7ff"), "trim": Color("#f0d27a"),
				"cape_color": Color("#3b2f75"), "metal": Color("#c8cfe0"), "magic": Color("#7dd3fc"),
			}
		"brigand":
			spec = {
				"class_key": "brigand", "weapon_visual": "axe", "weapon_category": "axe",
				"shield": "none", "armor": "fur", "body": "brute_light", "headgear": "bandana",
				"cape": "none", "mount": "none", "offhand": "none", "aura": "none",
				"beard": true,
				"primary": Color("#5b4a32"), "secondary": Color("#8a6b45"), "trim": Color("#b48a4a"),
				"cape_color": Color("#3a2f22"), "metal": Color("#8f9aa5"), "magic": Color("#f59e0b"),
				"skin": Color("#c99872"), "leather": Color("#6e4b2d"),
			}
		"knight":
			spec = {
				"class_key": "knight", "weapon_visual": "lance", "weapon_category": "lance",
				"shield": "tower", "armor": "plate", "body": "human", "headgear": "helm_full",
				"cape": "none", "mount": "none", "offhand": "none", "aura": "none",
				"primary": Color("#5c6b82"), "secondary": Color("#3e4a5c"), "trim": Color("#caa64e"),
				"cape_color": Color("#3b2f2f"), "metal": Color("#d3dbe6"), "magic": Color("#fde68a"),
			}
		"paladin":
			spec = {
				"class_key": "paladin", "weapon_visual": "ornate_lance", "weapon_category": "lance",
				"shield": "kite", "armor": "plate", "body": "human", "headgear": "great_helm_plume",
				"cape": "royal", "mount": "horse", "offhand": "none", "aura": "holy",
				"primary": Color("#c9ccd8"), "secondary": Color("#3b5fa8"), "trim": Color("#f1cf6a"),
				"cape_color": Color("#274889"), "metal": Color("#e8edf5"), "magic": Color("#ffe89a"),
				"scale": 1.03,
			}
		"berserker":
			spec = {
				"class_key": "berserker", "weapon_visual": "huge_axe", "weapon_category": "axe",
				"shield": "none", "armor": "fur", "body": "brute", "headgear": "horns",
				"cape": "none", "mount": "none", "offhand": "none", "aura": "none",
				"beard": true,
				"primary": Color("#7a3b2a"), "secondary": Color("#5a4636"), "trim": Color("#d8c9a5"),
				"cape_color": Color("#3f2e24"), "metal": Color("#a7adb5"), "magic": Color("#fb923c"),
				"skin": Color("#748c58"), "leather": Color("#4a3626"), "scale": 1.05,
			}
		"dark_mage":
			spec = {
				"class_key": "dark_mage", "weapon_visual": "dusk_staff", "weapon_category": "tome",
				"shield": "none", "armor": "robe", "body": "human", "headgear": "hood",
				"cape": "long", "mount": "none", "offhand": "dusk_tome", "aura": "dark",
				"primary": Color("#2e1f45"), "secondary": Color("#6b3fa0"), "trim": Color("#b794f6"),
				"cape_color": Color("#1e1433"), "metal": Color("#8d8aa8"), "magic": Color("#c084fc"),
			}
		"goblin_shaman":
			spec = {
				"class_key": "goblin_shaman", "weapon_visual": "bone_staff", "weapon_category": "tome",
				"shield": "none", "armor": "robe", "body": "goblin", "headgear": "mask_feather",
				"cape": "tattered", "mount": "none", "offhand": "none", "aura": "tribal",
				"primary": Color("#4f6b3a"), "secondary": Color("#7a5a3a"), "trim": Color("#e0d4ad"),
				"cape_color": Color("#3a3224"), "metal": Color("#9aa58f"), "magic": Color("#a3e635"),
				"skin": Color("#7ba35a"), "leather": Color("#5f4229"), "scale": 0.94,
			}
		"skeleton_warrior":
			spec = {
				"class_key": "skeleton_warrior", "weapon_visual": "rusty_blade", "weapon_category": "sword",
				"shield": "none", "armor": "bone", "body": "skeleton", "headgear": "skull",
				"cape": "tattered", "mount": "none", "offhand": "none", "aura": "none",
				"primary": Color("#e6e0c8"), "secondary": Color("#6b4a32"), "trim": Color("#9aa0a8"),
				"cape_color": Color("#3b3142"), "metal": Color("#a8a090"), "magic": Color("#c7f9ff"),
				"skin": Color("#e6e0c8"), "eye": Color("#7dd3fc"),
			}
		"wyvern_rider":
			spec = {
				"class_key": "wyvern_rider", "weapon_visual": "lance", "weapon_category": "lance",
				"shield": "none", "armor": "leather", "body": "human", "headgear": "helm_horned",
				"cape": "short", "mount": "wyvern", "offhand": "none", "aura": "none",
				"primary": Color("#2f5a4a"), "secondary": Color("#6b4a2e"), "trim": Color("#c9964a"),
				"cape_color": Color("#233f35"), "metal": Color("#96a3a8"), "magic": Color("#9fe870"),
				"leather": Color("#5c4028"), "scale": 1.04,
			}
		"ironbreaker":
			spec = {
				"class_key": "ironbreaker", "weapon_visual": "war_hammer", "weapon_category": "axe",
				"shield": "tower", "armor": "plate", "body": "stout", "headgear": "helm_horned",
				"cape": "short", "mount": "none", "offhand": "none", "aura": "none",
				"beard": true,
				"primary": Color("#6e5a3f"), "secondary": Color("#3c3a3a"), "trim": Color("#e0b154"),
				"cape_color": Color("#4a2a20"), "metal": Color("#b9b3a8"), "magic": Color("#ffb454"),
				"hair": Color("#d97a3a"), "skin": Color("#d6a37d"), "scale": 1.0,
			}
		"frost_warden":
			spec = {
				"class_key": "frost_warden", "weapon_visual": "ice_spear", "weapon_category": "lance",
				"shield": "none", "armor": "plate", "body": "human", "headgear": "fur_helm",
				"cape": "long", "mount": "none", "offhand": "none", "aura": "frost",
				"primary": Color("#6fa8d6"), "secondary": Color("#e8f1fa"), "trim": Color("#cfe6ff"),
				"cape_color": Color("#355c85"), "metal": Color("#d7e3f0"), "magic": Color("#a5e8ff"),
				"scale": 1.02,
			}
		"frost_monarch":
			spec = {
				"class_key": "frost_monarch", "weapon_visual": "frozen_greatsword", "weapon_category": "sword",
				"shield": "none", "armor": "royal", "body": "undead", "headgear": "icicle_crown",
				"cape": "royal_tattered", "mount": "none", "offhand": "none", "aura": "frost_mist",
				"primary": Color("#9fc6e8"), "secondary": Color("#223a5e"), "trim": Color("#e0f4ff"),
				"cape_color": Color("#1c2b4a"), "metal": Color("#cfe2f2"), "magic": Color("#bfefff"),
				"skin": Color("#a9c8dd"), "hair": Color("#e6f4ff"), "eye": Color("#bff6ff"), "scale": 1.06,
			}
		"night_ranger":
			spec = {
				"class_key": "night_ranger", "weapon_visual": "recurve_bow", "weapon_category": "bow",
				"shield": "none", "armor": "leather", "body": "human", "headgear": "moon_hood",
				"cape": "long", "mount": "none", "offhand": "sword_hip", "aura": "moon",
				"quiver": true,
				"primary": Color("#274d47"), "secondary": Color("#1f2f4f"), "trim": Color("#d8d2a8"),
				"cape_color": Color("#182b3d"), "metal": Color("#9aa8b5"), "magic": Color("#dbeafe"),
				"leather": Color("#3f3a2e"),
			}
		"lantern_warden":
			spec = {
				"class_key": "lantern_warden", "weapon_visual": "lantern_spear", "weapon_category": "lance",
				"shield": "none", "armor": "plate", "body": "human", "headgear": "hood_helm",
				"cape": "long", "mount": "none", "offhand": "tome", "aura": "lantern",
				"primary": Color("#263f78"), "secondary": Color("#d8ad4c"), "trim": Color("#f1d27a"),
				"cape_color": Color("#1b2c56"), "metal": Color("#cfd6e3"), "magic": Color("#ffd67a"),
			}
		"veil_queen":
			spec = {
				"class_key": "veil_queen", "weapon_visual": "moon_staff", "weapon_category": "tome",
				"shield": "none", "armor": "robe", "body": "royal", "headgear": "crescent_crown",
				"cape": "royal", "mount": "none", "offhand": "dusk_tome", "aura": "moon",
				"primary": Color("#5a2d82"), "secondary": Color("#d8c0f5"), "trim": Color("#e7d8ff"),
				"cape_color": Color("#3a1d5c"), "metal": Color("#d9c9ff"), "magic": Color("#d8b4fe"),
				"skin": Color("#d8b8d8"), "hair": Color("#e9d5ff"), "eye": Color("#f0abfc"), "scale": 1.04,
			}
		"cleric":
			spec = {
				"class_key": "cleric", "weapon_visual": "sun_staff", "weapon_category": "staff",
				"shield": "none", "armor": "robe", "body": "human", "headgear": "circlet",
				"cape": "long", "mount": "none", "offhand": "none", "aura": "radiant",
				"primary": Color("#f4ecd8"), "secondary": Color("#f7e7b0"), "trim": Color("#f2c94c"),
				"cape_color": Color("#e6d5a8"), "metal": Color("#e8d9a8"), "magic": Color("#ffe08a"),
				"leather": Color("#b79b6b"), "hair": Color("#e8d8b8"), "eye": Color("#fff7d6"),
				"skin": Color("#e8c4a0"),
			}
		"dancer":
			spec = {
				"class_key": "dancer", "weapon_visual": "curved_blade", "weapon_category": "sword",
				"shield": "none", "armor": "robe", "body": "human", "headgear": "circlet",
				"cape": "long", "mount": "none", "offhand": "none", "aura": "radiant",
				"primary": Color("#9f1239"), "secondary": Color("#fbbf24"), "trim": Color("#facc15"),
				"cape_color": Color("#6b1430"), "metal": Color("#e7c65a"), "magic": Color("#fb7185"),
				"leather": Color("#7a2a3a"), "hair": Color("#3b1726"), "eye": Color("#fde68a"),
				"skin": Color("#e8bea4"),
			}
		_:
			spec = _fallback_spec(key, movement, equipped_category)
	return spec


func _fallback_spec(raw_id: String, movement: String, equipped_category: String) -> Dictionary:
	var fallback_key: String = raw_id if raw_id != "" else "unknown"
	var category: String = equipped_category.to_lower()
	var spec: Dictionary = {
		"class_key": fallback_key, "weapon_visual": "sword", "weapon_category": "sword",
		"shield": "kite", "armor": "plate", "body": "human", "headgear": "helm_open",
		"cape": "short", "mount": "none", "offhand": "none", "aura": "none",
		"primary": Color("#4a6b8f"), "secondary": Color("#c9a24b"), "trim": Color("#e5c158"),
		"cape_color": Color("#243a55"), "metal": Color("#b8c4d6"), "magic": Color("#7dd3fc"),
	}
	if movement == "cavalry":
		spec["mount"] = "horse"
		spec["weapon_visual"] = "lance"
		spec["weapon_category"] = "lance"
		spec["shield"] = "none"
		spec["cape"] = "short"
	elif movement == "flier":
		spec["mount"] = "wyvern"
		spec["weapon_visual"] = "lance"
		spec["weapon_category"] = "lance"
		spec["shield"] = "none"
		spec["primary"] = Color("#31594c")
		spec["cape_color"] = Color("#223f36")
	elif movement == "armored":
		spec["armor"] = "plate"
		spec["shield"] = "tower"
		spec["headgear"] = "helm_full"
		spec["weapon_visual"] = "war_hammer" if category == "axe" else "lance"
		spec["weapon_category"] = "axe" if category == "axe" else "lance"
		spec["primary"] = Color("#5b6478")
		spec["metal"] = Color("#ccd5e0")
		spec["cape"] = "none"
	match category:
		"bow":
			spec["weapon_visual"] = "recurve_bow"
			spec["weapon_category"] = "bow"
			spec["armor"] = "leather"
			spec["headgear"] = "hood"
			spec["shield"] = "none"
			spec["quiver"] = true
			spec["primary"] = Color("#3f6b45")
			spec["cape_color"] = Color("#2b4a33")
		"tome", "staff":
			spec["weapon_visual"] = "sun_staff" if category == "staff" else "arcane_staff"
			spec["weapon_category"] = "staff" if category == "staff" else "tome"
			spec["armor"] = "robe"
			spec["headgear"] = "circlet" if category == "staff" else "hood"
			spec["shield"] = "none"
			spec["aura"] = "radiant" if category == "staff" else "arcane"
			spec["primary"] = Color("#e8d8b0") if category == "staff" else Color("#4b3f8f")
			spec["cape_color"] = Color("#c9b37a") if category == "staff" else Color("#30275e")
			spec["magic"] = Color("#ffe08a") if category == "staff" else Color("#a78bfa")
		"axe":
			if movement != "armored":
				spec["weapon_visual"] = "axe"
				spec["weapon_category"] = "axe"
				spec["armor"] = "fur"
				spec["body"] = "brute_light"
				spec["headgear"] = "bandana"
				spec["shield"] = "none"
				spec["cape"] = "none"
				spec["primary"] = Color("#5b4a32")
				spec["metal"] = Color("#8f9aa5")
		"lance", "spear":
			if movement != "cavalry" and movement != "flier":
				spec["weapon_visual"] = "lance"
				spec["weapon_category"] = "lance"
				spec["shield"] = "kite" if movement != "armored" else "tower"
		"sword":
			if movement != "cavalry":
				spec["weapon_visual"] = "sword"
				spec["weapon_category"] = "sword"
	return spec


func _configure_metrics() -> void:
	match body_style:
		"stout":
			_leg_len = 42.0
			_torso_len = 54.0
			_head_r = 15.0
			_shoulder_w = 50.0
			_hip_w = 34.0
			_upper_arm = 18.0
			_lower_arm = 18.0
		"brute":
			_leg_len = 60.0
			_torso_len = 66.0
			_head_r = 14.0
			_shoulder_w = 56.0
			_hip_w = 34.0
			_upper_arm = 23.0
			_lower_arm = 21.0
		"brute_light":
			_leg_len = 58.0
			_torso_len = 62.0
			_head_r = 14.0
			_shoulder_w = 46.0
			_hip_w = 32.0
			_upper_arm = 21.0
			_lower_arm = 20.0
		"goblin":
			_leg_len = 34.0
			_torso_len = 34.0
			_head_r = 16.0
			_shoulder_w = 28.0
			_hip_w = 22.0
			_upper_arm = 14.0
			_lower_arm = 14.0
		"skeleton":
			_leg_len = 58.0
			_torso_len = 56.0
			_head_r = 13.0
			_shoulder_w = 32.0
			_hip_w = 22.0
			_upper_arm = 17.0
			_lower_arm = 17.0
		"royal":
			_leg_len = 54.0
			_torso_len = 58.0
			_head_r = 14.0
			_shoulder_w = 36.0
			_hip_w = 28.0
			_upper_arm = 18.0
			_lower_arm = 19.0
		"undead":
			_leg_len = 58.0
			_torso_len = 58.0
			_head_r = 14.0
			_shoulder_w = 42.0
			_hip_w = 30.0
			_upper_arm = 19.0
			_lower_arm = 20.0
		_:
			_leg_len = 58.0
			_torso_len = 60.0
			_head_r = 14.0
			_shoulder_w = 40.0
			_hip_w = 30.0
			_upper_arm = 20.0
			_lower_arm = 22.0

	match weapon_visual:
		"huge_axe":
			_weapon_len = 86.0
		"frozen_greatsword":
			_weapon_len = 78.0
		"greatsword":
			_weapon_len = 74.0
		"war_hammer":
			_weapon_len = 66.0
		"axe":
			_weapon_len = 68.0
		"lance", "ornate_lance", "ice_spear", "lantern_spear", "spear":
			_weapon_len = 98.0
		"arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff":
			_weapon_len = 82.0
		"recurve_bow":
			_weapon_len = 62.0
		"rusty_blade":
			_weapon_len = 56.0
		"curved_blade":
			_weapon_len = 60.0
		"sword":
			_weapon_len = 58.0
		_:
			_weapon_len = 54.0


static func _vary_color(base: Color, hue_shift: float, val_shift: float) -> Color:
	var h: float = fposmod(base.h + hue_shift, 1.0)
	var s: float = clampf(base.s + absf(hue_shift) * 0.35, 0.0, 1.0)
	var v: float = clampf(base.v + val_shift, 0.08, 0.98)
	return Color.from_hsv(h, s, v, base.a)


static func _pick_character_hair(id_hash: int, body: String) -> Color:
	if body == "skeleton" or body == "undead":
		return Color("#e9e4d2")
	var palette: Array[Color] = [
		Color("#3a2418"), Color("#5a3a24"), Color("#8a6a3a"), Color("#c7a25a"),
		Color("#b5522e"), Color("#2e2a2e"), Color("#d8d2c8"), Color("#6a4a6a"),
	]
	return palette[id_hash % palette.size()]


# ---------------------------------------------------------------------------
# Pose Engine
# ---------------------------------------------------------------------------

func _base_weapon_angle() -> float:
	match weapon_visual:
		"recurve_bow":
			return -0.04
		"arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff":
			return -1.32
		"lance", "ornate_lance", "ice_spear", "lantern_spear", "spear":
			return -0.08
		"axe", "huge_axe":
			return -0.72
		"war_hammer":
			return -0.65
		"rusty_blade", "sword", "curved_blade", "frozen_greatsword":
			return -0.55
		_:
			return -0.45


func _base_front_arm_angle() -> float:
	match weapon_visual:
		"recurve_bow":
			return -0.06
		"arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff":
			return 0.42
		"lance", "ornate_lance", "ice_spear", "lantern_spear", "spear":
			return 0.34
		_:
			return 0.68


func _base_back_arm_angle() -> float:
	match weapon_visual:
		"recurve_bow":
			return 0.50
		"arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff":
			return 0.92
		"lance", "ornate_lance", "ice_spear", "lantern_spear", "spear":
			return 0.82
		_:
			return 1.02


func _recompute_pose() -> void:
	var state: String = _state
	var t: float = clampf(_phase, 0.0, 1.0)
	var style: String = String(_opts.get("style", _default_style_for_state(state)))
	var crit: bool = bool(_opts.get("crit", false))
	var crit_boost: float = 1.16 if crit else 1.0

	var breath: float = sin(_time * 2.1 + _idle_seed)
	var breath2: float = sin(_time * 2.7 + _idle_seed * 1.3)
	var sway: float = sin(_time * 1.65 + _idle_seed * 0.7)
	var blink_cycle: float = fmod(_time + _idle_seed * 3.0, 3.4)
	var blink: float = 0.0
	if blink_cycle > 3.24:
		blink = clampf(1.0 - absf(blink_cycle - 3.32) / 0.08, 0.0, 1.0)

	var weapon_angle: float = _base_weapon_angle()
	var front_arm_angle: float = _base_front_arm_angle()
	var back_arm_angle: float = _base_back_arm_angle()
	var front_forearm_bend: float = 0.30
	var back_forearm_bend: float = 0.25
	var lean: float = 0.0
	var crouch: float = 0.0
	var head_tilt: float = 0.0
	var cape: float = 0.16 + breath2 * 0.10
	var step: float = 0.0
	var front_foot_x: float = 12.0
	var back_foot_x: float = -14.0
	var ko_rotation: float = 0.0
	var alpha: float = 1.0
	var bow_draw: float = 0.0
	var cast_glow: float = 0.0
	var shield_raise: float = 0.0
	var mount_phase: float = fmod(_time * 1.1 + _idle_seed, TAU)
	var wing_phase: float = sin(_time * 5.2 + _idle_seed)
	var weapon_offset: Vector2 = Vector2.ZERO
	var body_bob: float = 0.0
	var run_k: float = 0.0
	var trail_points: Array[Vector2] = []

	# Ambient idle posture (chest/shoulder breathing, weapon ready sway, gear flutter).
	weapon_angle += breath * 0.035
	front_arm_angle += breath * 0.035
	back_arm_angle -= breath2 * 0.03
	lean += sway * 0.018
	head_tilt += sway * 0.025
	crouch += 0.6 + (breath * 0.45 if state == "idle" else 0.0)
	mount_phase = _time * (4.4 if style != "idle" and state in ["attack", "dodge"] else 1.1) + _idle_seed

	match state:
		"idle":
			front_foot_x = 12.0 + sway * 1.2
			back_foot_x = -14.0 + sway * 0.6
			# Ambient class aura / floating gear motion
			cast_glow = 0.16 + 0.10 * sin(_time * 2.2 + _idle_seed)
		"windup":
			var e: float = _ease_in_out_quad(t)
			match style:
				"heavy":
					weapon_angle = lerp(weapon_angle, -2.62, e)
					front_arm_angle = lerp(front_arm_angle, -2.05, e)
					back_arm_angle = lerp(back_arm_angle, -1.65, e)
					lean -= 0.22 * e * crit_boost
					crouch += 7.0 * e
					step = -11.0 * e
					cape = 0.16 - 0.25 * e
				"thrust":
					weapon_angle = lerp(weapon_angle, -0.04, e)
					front_arm_angle = lerp(front_arm_angle, 0.55, e)
					back_arm_angle = lerp(back_arm_angle, 0.35, e)
					weapon_offset = Vector2(-14.0 * e, 2.0 * e)
					lean -= 0.14 * e
					crouch += 5.0 * e
					step = -11.0 * e
					cape = 0.16 + 0.22 * e
				"bow_release":
					weapon_angle = lerp(weapon_angle, -0.03, e)
					front_arm_angle = lerp(front_arm_angle, -0.05, e)
					back_arm_angle = lerp(back_arm_angle, -0.95, e)
					bow_draw = 0.85 * e
					lean -= 0.05 * e
					crouch += 2.5 * e
					step = -3.0 * e
					cape = 0.16 + 0.12 * e
				"cast":
					weapon_angle = lerp(weapon_angle, -1.85, e)
					front_arm_angle = lerp(front_arm_angle, -1.25, e)
					back_arm_angle = lerp(back_arm_angle, -0.45, e)
					cast_glow = 0.25 + 0.65 * e
					lean -= 0.06 * e
					crouch += 1.5 * e
					cape = 0.16 + 0.30 * e
				"claw":
					weapon_angle = lerp(weapon_angle, -1.35, e)
					front_arm_angle = lerp(front_arm_angle, -2.0, e)
					back_arm_angle = lerp(back_arm_angle, -1.75, e)
					lean -= 0.18 * e
					crouch += 6.0 * e
					step = -9.0 * e
					cape = 0.16 - 0.18 * e
				_:
					# slash / sword
					weapon_angle = lerp(weapon_angle, -2.18, e)
					front_arm_angle = lerp(front_arm_angle, -2.05, e)
					back_arm_angle = lerp(back_arm_angle, -0.65, e)
					lean -= 0.16 * e * crit_boost
					crouch += 4.0 * e
					step = -9.0 * e
					cape = 0.16 - 0.20 * e
		"attack":
			var strike_e: float = _ease_out_cubic(t)
			match style:
				"heavy":
					weapon_angle = lerp(-2.62, 1.28, strike_e)
					front_arm_angle = lerp(-2.05, 0.78, strike_e)
					back_arm_angle = lerp(-1.65, 0.55, strike_e)
					lean = lerp(-0.22, 0.28 * crit_boost, strike_e)
					crouch = lerp(7.0, 2.0, strike_e) + 2.0 * sin(t * PI)
					step = lerp(-11.0, 21.0, strike_e)
					cape = 0.1 + sin(t * PI) * 0.62
					weapon_offset = Vector2(lerp(-4.0, 15.0, strike_e), 4.0 * strike_e)
					cast_glow = 0.1
				"thrust":
					var thrust_e: float = _ease_out_cubic(clampf(t * 1.55, 0.0, 1.0))
					weapon_angle = lerp(-0.04, -0.02, thrust_e)
					front_arm_angle = lerp(0.55, -0.06, thrust_e)
					back_arm_angle = lerp(0.35, -0.12, thrust_e)
					weapon_offset = Vector2(lerp(-14.0, 34.0 * crit_boost, thrust_e), 0.0)
					lean = lerp(-0.12, 0.19 * crit_boost, thrust_e)
					crouch = lerp(5.0, 2.0, thrust_e)
					step = lerp(-11.0, 20.0, thrust_e)
					cape = 0.12 + sin(t * PI) * 0.45
				"bow_release":
					front_arm_angle = -0.05 + sin(t * PI) * 0.02
					back_arm_angle = lerp(-1.0, 0.08, _ease_out_cubic(clampf((t - 0.38) / 0.24, 0.0, 1.0)))
					if t < 0.42:
						bow_draw = t / 0.42
					else:
						bow_draw = clampf(1.0 - (t - 0.42) / 0.16, 0.0, 0.75)
					weapon_angle = -0.03
					lean = lerp(-0.05, 0.04, t)
					crouch = 2.0 + 1.0 * sin(t * PI)
					step = lerp(-3.0, 2.0, t)
					cape = 0.16 + sin(t * PI) * 0.24
				"cast":
					var cast_e: float = _ease_in_out_quad(t)
					weapon_angle = lerp(-1.1, -1.95, cast_e)
					front_arm_angle = lerp(0.15, -1.42, cast_e)
					back_arm_angle = lerp(0.75, -0.62, cast_e)
					cast_glow = 0.35 + 0.65 * sin(t * PI)
					lean = -0.08 * sin(t * PI)
					crouch = 1.5
					cape = 0.18 + sin(t * PI) * 0.48
				"claw":
					weapon_angle = lerp(-1.35, 0.82, strike_e)
					front_arm_angle = lerp(-2.0, 0.72, strike_e)
					back_arm_angle = lerp(-1.75, 0.48, strike_e)
					lean = lerp(-0.18, 0.30 * crit_boost, strike_e)
					crouch = lerp(6.0, 2.0, strike_e)
					step = lerp(-9.0, 20.0, strike_e)
					cape = 0.12 + sin(t * PI) * 0.52
				_:
					# slash / sword
					weapon_angle = lerp(-2.18, 0.88, strike_e)
					front_arm_angle = lerp(-2.05, 0.60, strike_e)
					back_arm_angle = lerp(-0.65, 0.82, strike_e)
					lean = lerp(-0.16, 0.22 * crit_boost, strike_e)
					crouch = lerp(4.0, 1.5, strike_e)
					step = lerp(-9.0, 20.0, strike_e)
					cape = 0.12 + sin(t * PI) * 0.55
					weapon_offset = Vector2(lerp(-4.0, 12.0, strike_e), 0.0)
					cast_glow = 0.12
		"cast":
			var cast_e2: float = _ease_in_out_quad(t)
			weapon_angle = lerp(-1.15, -1.95, cast_e2)
			front_arm_angle = lerp(0.15, -1.45, cast_e2)
			back_arm_angle = lerp(0.78, -0.65, cast_e2)
			cast_glow = 0.35 + 0.65 * sin(t * PI)
			lean = -0.08 * sin(t * PI)
			crouch = 1.5
			head_tilt = -0.08 * cast_e2
			cape = 0.18 + sin(t * PI) * 0.50
		"dodge":
			var dodge_k: float = sin(t * PI)
			lean = -0.24 * dodge_k
			crouch = 6.0 * dodge_k + 1.0
			step = -14.0 * dodge_k
			head_tilt = -0.10 * dodge_k
			front_arm_angle += 0.35 * dodge_k
			back_arm_angle -= 0.30 * dodge_k
			weapon_angle += -0.20 * dodge_k
			cape = 0.15 + 0.62 * dodge_k
			front_foot_x = 12.0 + 8.0 * dodge_k
			back_foot_x = -14.0 - 10.0 * dodge_k
			run_k = dodge_k
		"hit":
			var hit_k: float = sin(minf(1.0, t * 1.25) * PI)
			var decay: float = 1.0 - t
			lean = -0.34 * hit_k
			crouch = 4.0 * hit_k + 1.0
			head_tilt = -0.30 * hit_k
			step = -11.0 * hit_k
			front_arm_angle += 0.55 * decay
			back_arm_angle -= 0.42 * decay
			weapon_angle += 0.48 * hit_k
			cape = 0.16 + 0.36 * hit_k
			alpha = 1.0
		"guard":
			var guard_k: float = _ease_out_cubic(minf(1.0, t * 2.2))
			crouch = 5.0 * guard_k + 1.0
			lean = -0.06 * guard_k
			shield_raise = 0.85 * guard_k
			weapon_angle = lerp(_base_weapon_angle(), -0.12, guard_k)
			front_arm_angle = lerp(_base_front_arm_angle(), 0.12, guard_k)
			back_arm_angle = lerp(_base_back_arm_angle(), 0.08, guard_k)
			step = 2.0 * guard_k
			cape = 0.16 + 0.10 * guard_k
		"ko":
			var kneel_k: float = _ease_in_out_quad(clampf(t / 0.38, 0.0, 1.0))
			var collapse_k: float = _ease_in_out_quad(clampf((t - 0.32) / 0.46, 0.0, 1.0))
			var settle_k: float = clampf((t - 0.78) / 0.22, 0.0, 1.0)
			crouch = 22.0 * kneel_k - 4.0 * collapse_k
			lean = 0.26 * kneel_k
			head_tilt = 0.22 * kneel_k
			ko_rotation = 1.30 * collapse_k + 0.03 * sin(settle_k * PI)
			weapon_angle = lerp(weapon_angle, 1.18, kneel_k)
			front_arm_angle = lerp(front_arm_angle, 1.15, kneel_k)
			back_arm_angle = lerp(back_arm_angle, 1.05, kneel_k)
			front_foot_x = 14.0 + 6.0 * collapse_k
			back_foot_x = -14.0 - 8.0 * collapse_k
			weapon_offset = Vector2(4.0 * kneel_k, 5.0 * kneel_k)
			cape = 0.16 + 0.28 * kneel_k - 0.28 * collapse_k
			alpha = lerpf(1.0, 0.58, collapse_k)
		"victory":
			var vic_k: float = _ease_out_cubic(clampf(t / 0.45, 0.0, 1.0))
			var vic_hold: float = sin(_time * 2.4 + _idle_seed) * 0.02
			weapon_angle = lerp(_base_weapon_angle(), -1.95, vic_k) + vic_hold
			front_arm_angle = lerp(_base_front_arm_angle(), -1.38, vic_k)
			back_arm_angle = lerp(_base_back_arm_angle(), -0.28, vic_k)
			lean = -0.05 * vic_k + vic_hold
			crouch = 0.6
			head_tilt = -0.08 * vic_k
			step = 0.0
			cape = 0.16 + 0.40 * vic_k + 0.12 * sin(_time * 2.8 + _idle_seed)
			cast_glow = 0.15 + 0.1 * sin(_time * 2.0)
			front_foot_x = 14.0
			back_foot_x = -12.0
		_:
			pass

	# Mounted riders sit above the horse/wyvern silhouette.
	var base_hip_y: float = -_leg_len
	if mount_type == "horse":
		base_hip_y = -100.0
	elif mount_type == "wyvern":
		base_hip_y = -110.0 + sin(_time * 5.2 + _idle_seed) * 2.0

	var hip: Vector2 = Vector2(lean * 12.0 * (0.3 if mount_type != "none" else 1.0), base_hip_y + crouch * (0.25 if mount_type != "none" else 1.0) + body_bob)
	var shoulder_axis: Vector2 = Vector2(sin(lean), -cos(lean))
	var shoulder: Vector2 = hip + shoulder_axis * _torso_len
	var shoulder_front: Vector2 = shoulder + Vector2(7.0, 4.0)
	var shoulder_back: Vector2 = shoulder + Vector2(-7.0, 4.0)

	# Feet and knees
	var front_foot: Vector2 = Vector2(front_foot_x + step * 0.55, 0.0)
	var back_foot: Vector2 = Vector2(back_foot_x + step * 0.25, 0.0)
	var knee_bend: float = 7.0 + crouch * 0.28
	var front_knee: Vector2 = (hip + Vector2(4.0, 0.0) + front_foot) * 0.5 + Vector2(knee_bend, -2.0)
	var back_knee: Vector2 = (hip + Vector2(-4.0, 0.0) + back_foot) * 0.5 + Vector2(knee_bend * 0.55, -1.0)

	# Arms (two articulated segments each)
	var front_dir: Vector2 = Vector2(cos(front_arm_angle), sin(front_arm_angle))
	var front_elbow: Vector2 = shoulder_front + front_dir * _upper_arm
	var front_fore_dir: Vector2 = Vector2(cos(front_arm_angle + front_forearm_bend), sin(front_arm_angle + front_forearm_bend))
	var front_hand: Vector2 = front_elbow + front_fore_dir * _lower_arm

	var back_dir: Vector2 = Vector2(cos(back_arm_angle), sin(back_arm_angle))
	var back_elbow: Vector2 = shoulder_back + back_dir * _upper_arm
	var back_fore_dir: Vector2 = Vector2(cos(back_arm_angle + back_forearm_bend), sin(back_arm_angle + back_forearm_bend))
	var back_hand: Vector2 = back_elbow + back_fore_dir * _lower_arm

	# Weapon geometry
	var weapon_base: Vector2 = front_hand + weapon_offset
	var weapon_dir: Vector2 = Vector2(cos(weapon_angle), sin(weapon_angle))
	var tip_len: float = _weapon_len
	if weapon_visual == "recurve_bow":
		tip_len = 28.0
	elif weapon_visual in ["arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff"]:
		tip_len = _weapon_len
	var weapon_tip: Vector2 = weapon_base + weapon_dir * tip_len
	if weapon_visual == "recurve_bow":
		weapon_tip = weapon_base + Vector2(4.0 + 12.0 * bow_draw, -2.0)

	# Trail points computed for VFX + snapshot
	if weapon_visual == "recurve_bow":
		var nock: Vector2 = weapon_base + Vector2(-10.0 - 18.0 * bow_draw, 0.0)
		trail_points.append(weapon_base + Vector2(0.0, -28.0))
		trail_points.append(nock)
		trail_points.append(weapon_tip + Vector2(34.0, 0.0))
	else:
		trail_points.append(weapon_base)
		trail_points.append(weapon_base.lerp(weapon_tip, 0.5))
		trail_points.append(weapon_tip)
	if state == "attack" and style in ["slash", "heavy", "claw"]:
		var arc_radius: float = _weapon_len * 0.92
		var arc_center: Vector2 = shoulder_front + Vector2(0.0, 6.0)
		var start_angle: float = -2.18 if style == "slash" else (-2.62 if style == "heavy" else -1.35)
		var sweep_steps: int = 5
		for i: int in range(sweep_steps):
			var k: float = float(i) / float(maxi(1, sweep_steps - 1))
			var sample_angle: float = lerp(start_angle, weapon_angle, k)
			trail_points.append(arc_center + Vector2(cos(sample_angle), sin(sample_angle)) * arc_radius)
	elif state == "attack" and style == "thrust":
		for i: int in range(3):
			var tk: float = float(i) / 2.0
			trail_points.append(weapon_base.lerp(weapon_tip, tk) + Vector2(-18.0 * (1.0 - tk), 0.0))

	var head_angle: float = lean + head_tilt
	var head_center: Vector2 = shoulder + Vector2(sin(head_angle) * (16.0 + _head_r * 0.55), -cos(head_angle) * (16.0 + _head_r * 0.55))

	var shield_pos: Vector2 = shoulder + Vector2(18.0 + 10.0 * shield_raise, 22.0 - 18.0 * shield_raise)
	if shield_style == "tower":
		shield_pos = shoulder + Vector2(24.0 + 10.0 * shield_raise, 34.0 - 20.0 * shield_raise)
	elif shield_style == "round":
		shield_pos = shoulder + Vector2(22.0 + 9.0 * shield_raise, 26.0 - 16.0 * shield_raise)

	_pose = {
		"state": state,
		"style": style,
		"crit": crit,
		"elapsed": _elapsed,
		"duration": _duration,
		"phase": t,
		"weapon_angle": weapon_angle,
		"front_arm_angle": front_arm_angle,
		"back_arm_angle": back_arm_angle,
		"arm_angles": [front_arm_angle, back_arm_angle],
		"lean": lean,
		"crouch": crouch,
		"head_tilt": head_tilt,
		"cape": cape,
		"step": step,
		"front_foot_x": front_foot_x,
		"back_foot_x": back_foot_x,
		"ko_rotation": ko_rotation,
		"alpha": alpha,
		"bow_draw": bow_draw,
		"cast_glow": cast_glow,
		"shield_raise": shield_raise,
		"mount_phase": mount_phase,
		"wing_phase": wing_phase,
		"blink": blink,
		"hip": hip,
		"shoulder": shoulder,
		"head": head_center,
		"front_foot": front_foot,
		"back_foot": back_foot,
		"front_knee": front_knee,
		"back_knee": back_knee,
		"front_elbow": front_elbow,
		"front_hand": front_hand,
		"back_elbow": back_elbow,
		"back_hand": back_hand,
		"weapon_base": weapon_base,
		"weapon_tip": weapon_tip,
		"weapon_trail_points": trail_points,
		"shield_pos": shield_pos,
		"run_k": run_k,
		"flash": clampf(_flash_remaining / maxf(0.001, _flash_duration), 0.0, 1.0),
	}


func _apply_modulate() -> void:
	var f: float = clampf(_flash_remaining / maxf(0.001, _flash_duration), 0.0, 1.0)
	var a: float = float(_pose.get("alpha", 1.0))
	var base: Color
	if f > 0.001:
		base = Color(
			lerpf(1.0, 1.0 + _flash_tint.r * 1.25, f),
			lerpf(1.0, 1.0 + _flash_tint.g * 1.25, f),
			lerpf(1.0, 1.0 + _flash_tint.b * 1.25, f),
			a
		)
	else:
		base = Color(1.0, 1.0, 1.0, a)
	modulate = Color(
		base.r * _visual_tint.r,
		base.g * _visual_tint.g,
		base.b * _visual_tint.b,
		base.a * _visual_tint.a
	)


func _default_style_for_state(state: String) -> String:
	if state == "cast":
		return "cast"
	match weapon_visual:
		"recurve_bow":
			return "bow_release"
		"axe", "huge_axe", "war_hammer":
			return "heavy"
		"lance", "ornate_lance", "ice_spear", "lantern_spear", "spear":
			return "thrust"
		"arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff":
			return "cast"
		"claw":
			return "claw"
		_:
			return "slash"


static func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv


static func _ease_in_out_quad(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	if c < 0.5:
		return 2.0 * c * c
	var m: float = -2.0 * c + 2.0
	return 1.0 - (m * m) * 0.5


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var origin: Vector2 = Vector2(ORIGIN_X, ORIGIN_Y)
	var pose: Dictionary = _pose
	var ko_rot: float = float(pose.get("ko_rotation", 0.0))
	var alpha_val: float = clampf(float(pose.get("alpha", 1.0)), 0.0, 1.0)

	# Ground contact shadow (drawn fixed to ground, independent of body rotation)
	var shadow_rx: float = 42.0
	if body_style == "stout":
		shadow_rx = 46.0
	elif body_style == "brute" or body_style == "brute_light":
		shadow_rx = 48.0
	elif body_style == "goblin":
		shadow_rx = 30.0
	elif mount_type == "horse":
		shadow_rx = 60.0
	elif mount_type == "wyvern":
		shadow_rx = 56.0
	if ko_rot > 0.4:
		shadow_rx *= 1.18
	draw_set_transform(origin, 0.0, Vector2(facing_sign * _overall_scale, _overall_scale))
	var shadow_pts: PackedVector2Array = _ellipse_points(Vector2(0.0, 4.0), shadow_rx, 9.0, 22)
	draw_colored_polygon(shadow_pts, Color(0.02, 0.03, 0.05, 0.36))

	# Body transform including facing, collapse rotation and overall scale.
	draw_set_transform(origin, ko_rot, Vector2(facing_sign * _overall_scale, _overall_scale))

	# Optional Baku-rendered flipbook replaces the procedural body during strike states.
	var flipbook_style: String = get_active_flipbook_style()
	if DRAW_COMBAT_ANIM_STRIPS and flipbook_style != "":
		var sheet: Texture2D = load_combat_anim_sheet(flipbook_style)
		if sheet != null:
			_draw_flipbook_frame(sheet)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return

	_draw_aura_back(pose, alpha_val)
	if mount_type == "wyvern":
		_draw_wyvern_mount(pose, alpha_val)
	elif mount_type == "horse":
		_draw_horse_mount(pose, alpha_val)
	_draw_cape(pose, alpha_val)
	if _quiver:
		_draw_quiver(pose, alpha_val)
	if mount_type == "none":
		_draw_legs(pose, alpha_val)
	else:
		_draw_rider_leg(pose, alpha_val)
	_draw_back_arm(pose, alpha_val)
	_draw_torso(pose, alpha_val)
	_draw_head(pose, alpha_val)
	_draw_front_arm(pose, alpha_val)
	if shield_style != "none":
		_draw_shield(pose, alpha_val)
	if offhand_style != "none":
		_draw_offhand(pose, alpha_val)
	_draw_weapon(pose, alpha_val)
	if _state == "attack":
		_draw_weapon_trail(pose, alpha_val)
	_draw_aura_front(pose, alpha_val)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_flipbook_frame(sheet: Texture2D) -> void:
	# Current transform maps local (0, 0) onto the rig origin with facing mirror and overall scale.
	# flipbook_draw_rect() places the cell so its feet anchor (160, 288) lands on local (0, 0).
	var src: Rect2 = flipbook_source_rect(frame_index_for_phase(_phase))
	draw_texture_rect_region(sheet, flipbook_draw_rect(), src, Color.WHITE)


# --- Primitive helpers -----------------------------------------------------

func _col(base: Color, alpha: float, darken: float = 0.0, lighten: float = 0.0) -> Color:
	var c: Color = base
	if darken > 0.001:
		c = c.darkened(darken)
	if lighten > 0.001:
		c = c.lightened(lighten)
	return Color(c.r, c.g, c.b, c.a * alpha)


func _ellipse_points(center: Vector2, rx: float, ry: float, segments: int = 18) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var count: int = maxi(6, segments)
	for i: int in range(count):
		var ang: float = (float(i) / float(count)) * TAU
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts


func _poly(pts: PackedVector2Array, fill: Color, alpha: float, outline_width: float = 2.0) -> void:
	if pts.size() < 3:
		return
	draw_colored_polygon(pts, _col(fill, alpha))
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, _col(OUTLINE_COLOR, alpha), outline_width, true)


func _limb(a: Vector2, b: Vector2, width: float, fill: Color, alpha: float, outline_width: float = 2.0) -> void:
	draw_line(a, b, _col(OUTLINE_COLOR, alpha), width + outline_width * 2.0, true)
	draw_line(a, b, _col(fill, alpha), width, true)
	var r: float = width * 0.5
	draw_circle(a, r, _col(fill, alpha))
	draw_circle(b, r, _col(fill, alpha))


func _circle(center: Vector2, radius: float, fill: Color, alpha: float, outline_width: float = 2.0) -> void:
	if radius <= 0.0:
		return
	if outline_width > 0.0:
		draw_circle(center, radius + outline_width, _col(OUTLINE_COLOR, alpha))
	draw_circle(center, radius, _col(fill, alpha))


func _line_colored(a: Vector2, b: Vector2, color: Color, width: float, alpha: float) -> void:
	draw_line(a, b, _col(color, alpha), width, true)


func _rotate_points(points: PackedVector2Array, pivot: Vector2, angle: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var c: float = cos(angle)
	var s: float = sin(angle)
	for p: Vector2 in points:
		var rel: Vector2 = p - pivot
		out.append(pivot + Vector2(rel.x * c - rel.y * s, rel.x * s + rel.y * c))
	return out


# --- Core body drawing -----------------------------------------------------

func _draw_cape(pose: Dictionary, alpha: float) -> void:
	if cape_style == "none":
		return
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var hip: Vector2 = pose["hip"] as Vector2
	var cape_k: float = float(pose.get("cape", 0.15))
	var flutter: float = sin(_time * 3.6 + _idle_seed) * 4.0 + cape_k * 20.0
	var front_shift: float = float(pose.get("lean", 0.0)) * 15.0
	var length: float = 62.0
	var width: float = 22.0
	if cape_style == "short":
		length = 38.0
		width = 18.0
	elif cape_style == "long":
		length = 88.0
		width = 24.0
	elif cape_style == "royal":
		length = 96.0
		width = 28.0
	elif cape_style == "royal_tattered":
		length = 94.0
		width = 26.0
	elif cape_style == "tattered":
		length = 70.0
		width = 20.0
	var top_back: Vector2 = shoulder + Vector2(-_shoulder_w * 0.30, 4.0)
	var top_front: Vector2 = shoulder + Vector2(-_shoulder_w * 0.08, 8.0)
	var bottom_back: Vector2 = Vector2(top_back.x - 18.0 - flutter * 0.7 + front_shift * 0.2, hip.y + length * 0.55)
	var bottom_front: Vector2 = Vector2(top_front.x - 4.0 - flutter * 0.4 + front_shift * 0.2, hip.y + length * 0.48)
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(top_front)
	pts.append(top_back)
	if cape_style == "tattered" or cape_style == "royal_tattered":
		var steps: int = 4
		for i: int in range(steps + 1):
			var k: float = float(i) / float(steps)
			var p: Vector2 = bottom_back.lerp(bottom_front, k)
			var notch: float = 9.0 if i % 2 == 1 else 0.0
			pts.append(p + Vector2(0.0, notch))
	else:
		pts.append(bottom_back)
		pts.append(bottom_back.lerp(bottom_front, 0.5) + Vector2(flutter * 0.25, 6.0))
		pts.append(bottom_front)
	var fill: Color = cape_color
	_poly(pts, fill, alpha, 2.0)
	if cape_style == "royal" or cape_style == "royal_tattered":
		# Royal gold border stripe
		_line_colored(pts[pts.size() - 1], pts[pts.size() - 2], trim_color, 3.0, alpha)
		_line_colored(top_back + Vector2(2.0, 2.0), bottom_back + Vector2(2.0, -2.0), trim_color, 2.0, alpha)
	elif cape_style == "long" and armor_style == "plate":
		# Fur trim mantle near shoulders
		draw_circle(top_back, 9.0, _col(secondary_color, alpha))
		draw_circle(top_front + Vector2(-2.0, 2.0), 8.0, _col(secondary_color, alpha))
	else:
		_line_colored(top_back, bottom_back, _col(fill, alpha, 0.25), 2.0, alpha)


func _draw_legs(pose: Dictionary, alpha: float) -> void:
	var hip: Vector2 = pose["hip"] as Vector2
	var front_foot: Vector2 = pose["front_foot"] as Vector2
	var back_foot: Vector2 = pose["back_foot"] as Vector2
	var front_knee: Vector2 = pose["front_knee"] as Vector2
	var back_knee: Vector2 = pose["back_knee"] as Vector2

	if armor_style == "robe":
		_draw_robe_skirt(pose, alpha)
		_draw_boot(back_foot, true, alpha)
		_draw_boot(front_foot, false, alpha)
		return

	var leg_w: float = 12.0
	if body_style == "skeleton":
		leg_w = 6.0
	elif body_style == "stout":
		leg_w = 14.0
	elif body_style == "goblin":
		leg_w = 8.0

	# Back leg
	if body_style == "skeleton":
		_limb(hip + Vector2(-4.0, 0.0), back_knee, leg_w, secondary_color, alpha * 0.9, 1.5)
		_limb(back_knee, back_foot, leg_w * 0.85, secondary_color, alpha * 0.9, 1.5)
		draw_circle(back_knee, 4.5, _col(primary_color, alpha * 0.9))
	else:
		var back_pants: Color = primary_color.darkened(0.20)
		_limb(hip + Vector2(-4.0, 0.0), back_knee, leg_w, back_pants, alpha * 0.92)
		_limb(back_knee, back_foot + Vector2(0.0, -8.0), leg_w * 0.88, metal_color.darkened(0.25) if armor_style == "plate" else leather_color.darkened(0.20), alpha * 0.92)
		draw_circle(back_knee, leg_w * 0.55, _col(OUTLINE_COLOR, alpha))
		draw_circle(back_knee, leg_w * 0.42, _col(metal_color.darkened(0.15) if armor_style == "plate" else secondary_color, alpha))
	_draw_boot(back_foot, true, alpha)

	# Front leg
	if body_style == "skeleton":
		_limb(hip + Vector2(4.0, 0.0), front_knee, leg_w, secondary_color, alpha, 1.5)
		_limb(front_knee, front_foot, leg_w * 0.85, secondary_color, alpha, 1.5)
		draw_circle(front_knee, 4.5, _col(primary_color, alpha))
	else:
		var front_pants: Color = primary_color
		_limb(hip + Vector2(4.0, 0.0), front_knee, leg_w, front_pants, alpha)
		_limb(front_knee, front_foot + Vector2(0.0, -8.0), leg_w * 0.88, metal_color if armor_style == "plate" else leather_color.lightened(0.08), alpha)
		if armor_style == "plate":
			# Greave trim highlight
			_line_colored(front_knee + Vector2(-2.0, 3.0), front_knee + Vector2(2.0, 14.0), trim_color, 2.0, alpha)
		draw_circle(front_knee, leg_w * 0.55, _col(OUTLINE_COLOR, alpha))
		draw_circle(front_knee, leg_w * 0.42, _col(metal_color if armor_style == "plate" else secondary_color, alpha))
	_draw_boot(front_foot, false, alpha)


func _draw_boot(foot: Vector2, is_back: bool, alpha: float) -> void:
	var a: float = alpha * (0.90 if is_back else 1.0)
	var boot_col: Color = leather_color.darkened(0.18 if is_back else 0.0)
	if armor_style == "plate":
		boot_col = metal_color.darkened(0.20 if is_back else 0.05)
	elif body_style == "skeleton":
		boot_col = Color("#4a4038")
	elif armor_style == "robe":
		boot_col = leather_color.darkened(0.10)
	var pts: PackedVector2Array = PackedVector2Array([
		foot + Vector2(-11.0, -12.0),
		foot + Vector2(6.0, -12.0),
		foot + Vector2(15.0, -3.0),
		foot + Vector2(13.0, 2.5),
		foot + Vector2(-12.0, 2.5),
	])
	_poly(pts, boot_col, a, 1.8)
	_line_colored(foot + Vector2(-8.0, -8.0), foot + Vector2(7.0, -8.0), trim_color, 1.6, a)


func _draw_robe_skirt(pose: Dictionary, alpha: float) -> void:
	var hip: Vector2 = pose["hip"] as Vector2
	var front_foot: Vector2 = pose["front_foot"] as Vector2
	var back_foot: Vector2 = pose["back_foot"] as Vector2
	var billow: float = float(pose.get("cape", 0.15)) * 16.0 + float(pose.get("cast_glow", 0.0)) * 8.0
	var hem_y: float = -4.0
	var pts: PackedVector2Array = PackedVector2Array([
		hip + Vector2(-_hip_w * 0.52, -4.0),
		hip + Vector2(_hip_w * 0.52, -4.0),
		Vector2(front_foot.x + 17.0 + billow * 0.3, hem_y),
		Vector2(front_foot.x + 4.0, hem_y + 4.0),
		Vector2((front_foot.x + back_foot.x) * 0.5, hem_y + 1.0),
		Vector2(back_foot.x - 7.0, hem_y + 4.0),
		Vector2(back_foot.x - 18.0 - billow * 0.5, hem_y),
	])
	_poly(pts, primary_color, alpha, 2.0)
	# Inner robe panel & trim
	var inner: PackedVector2Array = PackedVector2Array([
		hip + Vector2(-_hip_w * 0.22, 0.0),
		hip + Vector2(_hip_w * 0.28, 0.0),
		Vector2(front_foot.x + 4.0, hem_y - 2.0),
		Vector2(back_foot.x - 2.0, hem_y - 2.0),
	])
	_poly(inner, secondary_color, alpha * 0.85, 1.2)
	_line_colored(pts[2], pts[6], trim_color, 2.6, alpha)
	_line_colored(hip + Vector2(-_hip_w * 0.10, 4.0), hip + Vector2(-_hip_w * 0.18, 40.0), _col(trim_color, alpha, 0.1), 1.6, alpha)
	_line_colored(hip + Vector2(_hip_w * 0.16, 4.0), hip + Vector2(_hip_w * 0.28, 40.0), _col(trim_color, alpha, 0.1), 1.6, alpha)


func _draw_rider_leg(pose: Dictionary, alpha: float) -> void:
	var hip: Vector2 = pose["hip"] as Vector2
	var knee: Vector2 = hip + Vector2(18.0, 22.0)
	var foot: Vector2 = hip + Vector2(14.0, 44.0)
	var pants: Color = primary_color.darkened(0.15)
	_limb(hip + Vector2(2.0, 0.0), knee, 12.0, pants, alpha)
	_limb(knee, foot, 10.0, metal_color.darkened(0.1) if armor_style == "plate" else leather_color, alpha)
	draw_circle(knee, 7.0, _col(metal_color, alpha))
	draw_circle(knee, 4.8, _col(trim_color, alpha))
	_draw_boot(foot + Vector2(0.0, 2.0), false, alpha)


func _draw_torso(pose: Dictionary, alpha: float) -> void:
	var hip: Vector2 = pose["hip"] as Vector2
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var torso_vec: Vector2 = shoulder - hip
	var perp: Vector2 = Vector2(-torso_vec.y, torso_vec.x).normalized()
	if perp.x < 0.0:
		perp = -perp
	var hip_l: Vector2 = hip - perp * (_hip_w * 0.5)
	var hip_r: Vector2 = hip + perp * (_hip_w * 0.5)
	var sh_l: Vector2 = shoulder - perp * (_shoulder_w * 0.5)
	var sh_r: Vector2 = shoulder + perp * (_shoulder_w * 0.5)

	var body_col: Color = armor_style_to_color()
	if body_style == "skeleton":
		# Ribcage & spine in place of a torso plate
		_line_colored(hip, shoulder, primary_color, 6.0, alpha)
		for i: int in range(4):
			var k: float = 0.22 + float(i) * 0.16
			var rib_c: Vector2 = hip.lerp(shoulder, k)
			var half: float = lerp(_hip_w * 0.42, _shoulder_w * 0.48, k)
			draw_arc(rib_c + Vector2(0.0, 3.0), half, -PI * 0.92, -PI * 0.08, 10, _col(OUTLINE_COLOR, alpha), 5.0)
			draw_arc(rib_c + Vector2(0.0, 3.0), half, -PI * 0.92, -PI * 0.08, 10, _col(primary_color, alpha), 2.6)
		# Shoulder collar / tattered scarf
		_poly(PackedVector2Array([sh_l, sh_r, shoulder + Vector2(9.0, 15.0), shoulder + Vector2(-10.0, 13.0)]), cape_color, alpha, 1.8)
		_draw_pauldrons(shoulder, perp, alpha)
		return

	# Main torso shape (flared/tapered by body type)
	var torso_pts: PackedVector2Array = PackedVector2Array([hip_l, sh_l, sh_r, hip_r])
	_poly(torso_pts, body_col, alpha, 2.2)

	# Chest plate / robe / fur details
	if armor_style == "plate" or armor_style == "royal":
		# Breastplate highlight panel
		var plate_pts: PackedVector2Array = PackedVector2Array([
			hip.lerp(shoulder, 0.18) - perp * (_hip_w * 0.28),
			hip.lerp(shoulder, 0.78) - perp * (_shoulder_w * 0.36),
			hip.lerp(shoulder, 0.92) + perp * (_shoulder_w * 0.15),
			hip.lerp(shoulder, 0.35) + perp * (_hip_w * 0.30),
		])
		_poly(plate_pts, metal_color, alpha * 0.92, 1.4)
		# Emblem / class crest at chest
		var crest: Vector2 = hip.lerp(shoulder, 0.58) + perp * 2.0
		_draw_crest(crest, 7.0, alpha)
		if armor_style == "royal":
			# Decorative sash + gem
			var sash_a: Vector2 = sh_l + torso_vec.normalized() * 6.0
			var sash_b: Vector2 = hip_r - torso_vec.normalized() * 8.0
			_line_colored(sash_a, sash_b, trim_color, 5.0, alpha)
			draw_circle(crest + Vector2(0.0, 10.0), 4.0, _col(magic_color, alpha))
	else:
		# Robe/leather/fur breast details
		var stripe_top: Vector2 = hip.lerp(shoulder, 0.95)
		var stripe_bot: Vector2 = hip.lerp(shoulder, 0.12)
		_line_colored(stripe_top, stripe_bot, secondary_color, 7.0, alpha)
		_line_colored(stripe_top + perp * 3.0, stripe_bot + perp * 3.0, trim_color, 2.0, alpha)
		var crest2: Vector2 = hip.lerp(shoulder, 0.62)
		_draw_crest(crest2, 6.0, alpha)

	if armor_style == "fur":
		# Fur mantle across shoulders
		for i: int in range(6):
			var k2: float = float(i) / 5.0
			var fp: Vector2 = sh_l.lerp(sh_r, k2) + Vector2(0.0, 6.0 + sin(float(i) * 1.7 + _time * 2.0) * 1.5)
			draw_circle(fp, 10.0, _col(OUTLINE_COLOR, alpha))
		for i: int in range(6):
			var k3: float = float(i) / 5.0
			var fp2: Vector2 = sh_l.lerp(sh_r, k3) + Vector2(0.0, 6.0 + sin(float(i) * 1.7 + _time * 2.0) * 1.5)
			draw_circle(fp2, 7.5, _col(secondary_color, alpha))

	# Belt & buckle
	var belt_a: Vector2 = hip.lerp(shoulder, 0.22) - perp * (_hip_w * 0.48)
	var belt_b: Vector2 = hip.lerp(shoulder, 0.22) + perp * (_hip_w * 0.48)
	_line_colored(belt_a, belt_b, OUTLINE_COLOR, 6.0, alpha)
	_line_colored(belt_a, belt_b, leather_color, 4.0, alpha)
	var buckle: Vector2 = hip.lerp(shoulder, 0.22) + perp * 3.0
	draw_circle(buckle, 4.2, _col(OUTLINE_COLOR, alpha))
	draw_circle(buckle, 3.0, _col(trim_color, alpha))

	if _beard:
		_draw_beard(pose, alpha)
	_draw_pauldrons(shoulder, perp, alpha)


func armor_style_to_color() -> Color:
	match armor_style:
		"plate", "royal":
			return primary_color.lerp(metal_color, 0.38)
		"leather":
			return leather_color.lerp(primary_color, 0.45)
		"robe":
			return primary_color
		"fur":
			return leather_color.lerp(primary_color, 0.35)
		"bone":
			return primary_color
		_:
			return primary_color


func _draw_crest(center: Vector2, radius: float, alpha: float) -> void:
	var c: Color = trim_color.lerp(token_color, 0.35)
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius * 0.78, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius * 0.78, 0.0),
	])
	_poly(pts, c, alpha, 1.2)
	draw_circle(center, radius * 0.34, _col(OUTLINE_COLOR, alpha))


func _draw_pauldrons(shoulder: Vector2, perp: Vector2, alpha: float) -> void:
	var p_l: Vector2 = shoulder - perp * (_shoulder_w * 0.50) + Vector2(0.0, 4.0)
	var p_r: Vector2 = shoulder + perp * (_shoulder_w * 0.50) + Vector2(0.0, 4.0)
	match armor_style:
		"fur":
			_circle(p_l, 12.0, secondary_color.darkened(0.15), alpha)
			_circle(p_r, 12.0, secondary_color, alpha)
			draw_circle(p_l + Vector2(-3.0, -5.0), 6.0, _col(OUTLINE_COLOR, alpha))
			draw_circle(p_r + Vector2(3.0, -5.0), 6.0, _col(OUTLINE_COLOR, alpha))
		"robe":
			_circle(p_l, 10.0, secondary_color, alpha, 1.6)
			_circle(p_r, 10.0, primary_color.lightened(0.08), alpha, 1.6)
			_line_colored(p_l + Vector2(-7.0, 4.0), p_r + Vector2(7.0, 4.0), trim_color, 2.0, alpha)
		"leather":
			_circle(p_l, 9.5, leather_color.darkened(0.12), alpha)
			_circle(p_r, 10.0, leather_color, alpha)
			draw_circle(p_r, 4.0, _col(trim_color, alpha))
		_:
			# Layered steel pauldrons (back + front)
			_circle(p_l, 11.0, metal_color.darkened(0.24), alpha)
			_circle(p_r, 12.5, metal_color, alpha)
			draw_arc(p_r, 9.0, PI * 0.9, PI * 2.1, 12, _col(OUTLINE_COLOR, alpha), 2.0)
			draw_arc(p_r, 7.0, PI * 0.95, PI * 2.05, 10, _col(trim_color, alpha), 2.2)
			draw_circle(p_r + Vector2(0.0, -1.0), 3.2, _col(trim_color, alpha))


func _draw_beard(pose: Dictionary, alpha: float) -> void:
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var head: Vector2 = pose["head"] as Vector2
	var beard_col: Color = hair_color
	var drop: float = 24.0 if body_style == "stout" else 19.0
	var sway: float = float(pose.get("lean", 0.0)) * 8.0
	var pts: PackedVector2Array = PackedVector2Array([
		head + Vector2(-8.0, 4.0),
		head + Vector2(9.0, 5.0),
		head + Vector2(6.0 + sway * 0.3, 10.0 + drop * 0.6),
		head + Vector2(1.0 + sway * 0.5, 12.0 + drop),
		head + Vector2(-5.0 + sway * 0.4, 10.0 + drop * 0.65),
		head + Vector2(-11.0, 9.0),
	])
	_poly(pts, beard_col, alpha, 1.8)
	if body_style == "stout":
		# Braided beard rings
		_line_colored(head + Vector2(-3.0, 14.0), head + Vector2(-2.0, 10.0 + drop), trim_color, 2.0, alpha)


func _draw_hair_cap(head: Vector2, r: float, alpha: float) -> void:
	# Upper cranial hair cap stays cleanly above the brow/eye line (never below -r * 0.25).
	var cap_pts: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 0.98, -r * 0.27),
		head + Vector2(-r * 0.84, -r * 0.82),
		head + Vector2(-r * 0.36, -r * 1.18),
		head + Vector2(r * 0.20, -r * 1.24),
		head + Vector2(r * 0.78, -r * 0.94),
		head + Vector2(r * 0.98, -r * 0.30),
		head + Vector2(r * 0.62, -r * 0.46),
		head + Vector2(r * 0.10, -r * 0.50),
		head + Vector2(-r * 0.48, -r * 0.42),
		head + Vector2(-r * 0.76, -r * 0.26),
	])
	_poly(cap_pts, hair_color, alpha, 1.6)


func _draw_head(pose: Dictionary, alpha: float) -> void:
	var head: Vector2 = pose["head"] as Vector2
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var head_angle: float = float(pose.get("lean", 0.0)) + float(pose.get("head_tilt", 0.0))
	var r: float = _head_r
	var blink: float = float(pose.get("blink", 0.0))

	# Neck
	var neck_col: Color = skin_color if body_style != "skeleton" else primary_color
	_limb(shoulder + Vector2(0.0, -4.0), head + Vector2(0.0, r * 0.7), 9.0 if body_style != "skeleton" else 5.0, neck_col, alpha, 1.5)

	# Head/base shape
	var face_col: Color = skin_color
	if body_style == "skeleton":
		face_col = primary_color
	elif body_style == "undead":
		face_col = skin_color
	_circle(head, r, face_col, alpha, 1.8)

	# Ears for goblin / human
	if body_style == "goblin":
		var ear_l: PackedVector2Array = PackedVector2Array([
			head + Vector2(-r * 0.85, -2.0),
			head + Vector2(-r * 2.05, -r * 0.65),
			head + Vector2(-r * 0.75, r * 0.45),
		])
		_poly(ear_l, skin_color.darkened(0.08), alpha, 1.5)

	var is_hooded: bool = headgear_style in ["hood", "moon_hood", "hood_helm"]
	var is_helmed: bool = headgear_style in ["helm_open", "helm_full", "great_helm_plume", "helm_horned", "fur_helm"]
	var is_skull_face: bool = headgear_style == "skull" or body_style == "skeleton"

	# Hair behind face for unhelmeted characters
	if not is_hooded and not is_helmed and not is_skull_face:
		var hair_pts: PackedVector2Array = PackedVector2Array([
			head + Vector2(-r * 1.05, -r * 0.20),
			head + Vector2(-r * 0.75, -r * 1.18),
			head + Vector2(r * 0.25, -r * 1.28),
			head + Vector2(r * 0.95, -r * 0.62),
			head + Vector2(r * 0.62, -r * 0.30),
			head + Vector2(-r * 0.25, -r * 0.55),
			head + Vector2(-r * 0.70, r * 0.35),
			head + Vector2(-r * 1.15, r * 0.98),
		])
		_poly(hair_pts, hair_color, alpha, 1.8)

	# Eyes (side-view front eye + hint of far eye)
	var eye_y: float = -r * 0.08
	var eye_x: float = r * 0.38
	var glow_eye: bool = is_hooded or is_skull_face or body_style == "undead" or headgear_style in ["mask_feather", "crescent_crown", "icicle_crown"]
	if is_skull_face:
		draw_circle(head + Vector2(eye_x, eye_y), r * 0.24, _col(Color("#10131a"), alpha))
		draw_circle(head + Vector2(eye_x + 1.0, eye_y + 1.0), r * 0.09, _col(eye_color, alpha))
		draw_circle(head + Vector2(-eye_x * 0.6, eye_y), r * 0.17, _col(Color("#10131a"), alpha))
		# Teeth / jaw lines
		_line_colored(head + Vector2(r * 0.08, r * 0.55), head + Vector2(r * 0.72, r * 0.52), _col(OUTLINE_COLOR, alpha, 0.2), 1.6, alpha)
		for t_i: int in range(4):
			var tx: float = r * (0.18 + float(t_i) * 0.14)
			_line_colored(head + Vector2(tx, r * 0.45), head + Vector2(tx, r * 0.64), _col(OUTLINE_COLOR, alpha, 0.2), 1.2, alpha)
	elif is_hooded:
		# Shadowed face inside hood with glowing eyes
		draw_circle(head + Vector2(r * 0.10, r * 0.05), r * 0.78, _col(Color(0.04, 0.04, 0.07), alpha, 0.0))
		draw_circle(head + Vector2(eye_x, eye_y), r * 0.16, _col(eye_color, alpha))
		draw_circle(head + Vector2(-eye_x * 0.55, eye_y), r * 0.10, _col(eye_color, alpha * 0.8))
	else:
		var eye_h: float = maxf(1.2, r * 0.26 * (1.0 - blink * 0.85))
		draw_circle(head + Vector2(eye_x, eye_y), r * 0.20, _col(Color("#fffdf5"), alpha))
		if glow_eye:
			draw_circle(head + Vector2(eye_x + 1.0, eye_y), r * 0.13, _col(eye_color, alpha))
		else:
			draw_circle(head + Vector2(eye_x + 1.8, eye_y + 0.3), r * 0.11, _col(Color("#1b202b"), alpha))
		if blink < 0.8:
			draw_line(head + Vector2(eye_x - r * 0.22, eye_y - eye_h * 0.45), head + Vector2(eye_x + r * 0.22, eye_y - eye_h * 0.45), _col(OUTLINE_COLOR, alpha), 1.6, true)
		# Brow / nose hint
		_line_colored(head + Vector2(r * 0.05, -r * 0.38), head + Vector2(r * 0.68, -r * 0.30), _col(hair_color if not is_helmed else metal_color.darkened(0.2), alpha), 2.0, alpha)
		_line_colored(head + Vector2(r * 0.50, 0.0), head + Vector2(r * 0.86, r * 0.22), _col(skin_color.darkened(0.20), alpha), 1.6, alpha)

	# Headgear
	match headgear_style:
		"none", "bandana":
			if headgear_style == "bandana":
				# Rough cloth band
				_poly(PackedVector2Array([
					head + Vector2(-r * 1.0, -r * 0.48),
					head + Vector2(r * 0.98, -r * 0.60),
					head + Vector2(r * 0.88, -r * 0.20),
					head + Vector2(-r * 1.02, -r * 0.10),
				]), primary_color.darkened(0.1), alpha, 1.8)
				_line_colored(head + Vector2(-r * 0.95, -r * 0.2), head + Vector2(-r * 1.65, r * 0.35), secondary_color, 4.0, alpha)
		"helm_open":
			_draw_helm(head, r, alpha, false, false)
		"helm_full":
			_draw_helm(head, r, alpha, true, false)
		"great_helm_plume":
			_draw_helm(head, r, alpha, true, true)
		"helm_horned":
			_draw_helm(head, r, alpha, false, false)
			_draw_horns(head, r, alpha)
		"fur_helm":
			_draw_helm(head, r, alpha, false, false)
			# Fur-lined rim around helm
			for i: int in range(6):
				var ang: float = PI * 0.9 + float(i) * PI * 0.24
				var fp: Vector2 = head + Vector2(cos(ang), sin(ang)) * (r * 1.02)
				draw_circle(fp, 6.0, _col(OUTLINE_COLOR, alpha))
				draw_circle(fp, 4.2, _col(secondary_color, alpha))
		"hood":
			_draw_hood(head, r, alpha, false)
		"moon_hood":
			_draw_hood(head, r, alpha, true)
		"hood_helm":
			_draw_hood(head, r, alpha, false)
			_draw_helm_brow(head, r, alpha)
		"circlet":
			_draw_hair_cap(head, r, alpha)
			var band_pts: PackedVector2Array = PackedVector2Array([
				head + Vector2(-r * 0.95, -r * 0.58),
				head + Vector2(r * 0.96, -r * 0.56),
				head + Vector2(r * 0.90, -r * 0.36),
				head + Vector2(-r * 1.0, -r * 0.36),
			])
			_poly(band_pts, trim_color, alpha, 1.4)
			draw_circle(head + Vector2(r * 0.55, -r * 0.48), 3.2, _col(magic_color, alpha))
		"crown":
			_draw_crown(head, r, alpha)
		"crescent_crown":
			_draw_hair_cap(head, r, alpha)
			_draw_crown(head, r, alpha)
			_draw_crescent(head + Vector2(-r * 1.35, -r * 0.6), 9.0, alpha, trim_color)
		"icicle_crown":
			_draw_icicle_crown(head, r, alpha)
		"horns":
			_draw_hair_cap(head, r, alpha)
			_draw_horns(head, r, alpha)
			# War paint stripe
			_line_colored(head + Vector2(-r * 0.5, r * 0.25), head + Vector2(r * 0.6, r * 0.1), primary_color.lightened(0.25), 3.0, alpha)
		"mask_feather":
			_draw_goblin_mask(head, r, alpha)
		"skull":
			# Skull top crack + dark cloth scraps
			_line_colored(head + Vector2(-r * 0.2, -r * 0.8), head + Vector2(r * 0.25, -r * 0.35), _col(OUTLINE_COLOR, alpha, 0.2), 1.5, alpha)
			_line_colored(head + Vector2(-r * 0.2, -r * 0.8), head + Vector2(-r * 0.55, -r * 0.45), _col(OUTLINE_COLOR, alpha, 0.2), 1.3, alpha)
		_:
			pass


func _draw_helm(head: Vector2, r: float, alpha: float, full_face: bool, plume: bool) -> void:
	var dome_pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 12
	for i: int in range(steps + 1):
		var ang: float = PI + float(i) / float(steps) * PI
		dome_pts.append(head + Vector2(cos(ang) * r * 1.12, sin(ang) * r * 1.14))
	dome_pts.append(head + Vector2(r * 1.08, r * 0.62 if full_face else r * 0.18))
	dome_pts.append(head + Vector2(r * 0.86, r * 0.55 if full_face else -r * 0.05))
	dome_pts.append(head + Vector2(r * 0.10, r * 0.32 if full_face else -r * 0.20))
	dome_pts.append(head + Vector2(-r * 1.05, r * 0.55 if full_face else -r * 0.10))
	_poly(dome_pts, metal_color, alpha, 2.2)
	# Nose guard / visor slit
	_line_colored(head + Vector2(r * 0.15, -r * 0.95), head + Vector2(r * 0.15, r * 0.25), _col(trim_color, alpha), 2.4, alpha)
	if full_face:
		# Visor slit & breathing holes
		_line_colored(head + Vector2(r * 0.25, -r * 0.10), head + Vector2(r * 0.98, -r * 0.05), _col(OUTLINE_COLOR, alpha), 4.0, alpha)
		draw_circle(head + Vector2(r * 0.62, -r * 0.08), r * 0.10, _col(eye_color, alpha))
		for i: int in range(3):
			var hx: float = r * (0.42 + float(i) * 0.19)
			_line_colored(head + Vector2(hx, r * 0.30), head + Vector2(hx + 2.0, r * 0.48), _col(OUTLINE_COLOR, alpha), 2.0, alpha)
	else:
		# Cheek guards
		_poly(PackedVector2Array([
			head + Vector2(-r * 0.35, -r * 0.20),
			head + Vector2(r * 0.15, -r * 0.20),
			head + Vector2(r * 0.10, r * 0.72),
			head + Vector2(-r * 0.45, r * 0.62),
		]), metal_color.darkened(0.12), alpha, 1.5)
	# Brow trim
	_line_colored(head + Vector2(-r * 1.05, -r * 0.12), head + Vector2(r * 1.10, -r * 0.08), trim_color, 2.6, alpha)
	if plume:
		# Paladin flowing plume
		var plume_pts: PackedVector2Array = PackedVector2Array([
			head + Vector2(-r * 0.4, -r * 1.1),
			head + Vector2(r * 0.1, -r * 1.85),
			head + Vector2(-r * 0.35, -r * 2.0),
			head + Vector2(-r * 1.25, -r * 1.55),
			head + Vector2(-r * 1.9, -r * 0.55 + sin(_time * 4.0 + _idle_seed) * 3.0),
			head + Vector2(-r * 1.25, -r * 0.85),
		])
		_poly(plume_pts, trim_color.lerp(Color("#e85c5c"), 0.35), alpha, 1.8)


func _draw_helm_brow(head: Vector2, r: float, alpha: float) -> void:
	var brow_pts: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 1.05, -r * 0.78),
		head + Vector2(r * 0.98, -r * 0.82),
		head + Vector2(r * 0.92, -r * 0.46),
		head + Vector2(-r * 1.05, -r * 0.42),
	])
	_poly(brow_pts, metal_color, alpha, 1.8)
	_line_colored(head + Vector2(-r * 0.95, -r * 0.55), head + Vector2(r * 0.9, -r * 0.55), trim_color, 2.0, alpha)
	draw_circle(head + Vector2(r * 0.48, -r * 0.60), 3.4, _col(magic_color, alpha))


func _draw_hood(head: Vector2, r: float, alpha: float, moon_pin: bool) -> void:
	var hood_col: Color = primary_color.darkened(0.10)
	var hood_pts: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 1.35, r * 0.75),
		head + Vector2(-r * 1.22, -r * 0.35),
		head + Vector2(-r * 0.65, -r * 1.30),
		head + Vector2(r * 0.28, -r * 1.50),
		head + Vector2(r * 1.02, -r * 0.92),
		head + Vector2(r * 1.12, -r * 0.12),
		head + Vector2(r * 0.88, r * 0.36),
		head + Vector2(r * 0.55, -r * 0.12),
		head + Vector2(-r * 0.35, -r * 0.22),
		head + Vector2(-r * 0.98, r * 0.30),
	])
	_poly(hood_pts, hood_col, alpha, 2.2)
	# Hood trim edge & clasp
	_line_colored(head + Vector2(r * 0.88, r * 0.30), head + Vector2(r * 0.52, -r * 0.16), trim_color, 2.4, alpha)
	draw_circle(head + Vector2(r * 0.28, r * 0.40), r * 0.16, _col(trim_color, alpha))
	if moon_pin:
		_draw_crescent(head + Vector2(r * 0.18, -r * 1.18), 6.0, alpha, Color("#f3d98b"))


func _draw_crown(head: Vector2, r: float, alpha: float) -> void:
	var base_y: float = -r * 0.88
	var pts: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 0.92, base_y + r * 0.26),
		head + Vector2(-r * 0.95, base_y - r * 0.46),
		head + Vector2(-r * 0.42, base_y - r * 0.02),
		head + Vector2(-r * 0.12, base_y - r * 0.72),
		head + Vector2(r * 0.22, base_y - r * 0.06),
		head + Vector2(r * 0.78, base_y - r * 0.56),
		head + Vector2(r * 0.94, base_y + r * 0.24),
	])
	_poly(pts, trim_color, alpha, 2.0)
	draw_circle(head + Vector2(-r * 0.12, base_y - r * 0.28), 3.0, _col(magic_color, alpha))
	draw_circle(head + Vector2(r * 0.55, base_y - r * 0.08), 2.4, _col(magic_color, alpha))


func _draw_crescent(center: Vector2, radius: float, alpha: float, col: Color) -> void:
	# Thick arc crescent (non-self-intersecting, robust under rotation/scale)
	draw_arc(
		center,
		radius * 0.72,
		PI * 0.30,
		PI * 1.70,
		18,
		_col(col, alpha),
		maxf(1.8, radius * 0.42),
		true
	)


func _draw_icicle_crown(head: Vector2, r: float, alpha: float) -> void:
	var crown_col: Color = Color("#d9f4ff")
	var band: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 1.0, -r * 0.72),
		head + Vector2(r * 0.95, -r * 0.78),
		head + Vector2(r * 0.88, -r * 0.46),
		head + Vector2(-r * 1.02, -r * 0.42),
	])
	_poly(band, trim_color, alpha, 1.8)
	var spike_heights: Array[float] = [0.55, 0.95, 0.70, 1.15, 0.72, 0.92, 0.52]
	for i: int in range(spike_heights.size()):
		var k: float = float(i) / float(spike_heights.size() - 1)
		var sx: float = lerpf(-r * 0.95, r * 0.92, k)
		var tip_y: float = -r * (0.62 + spike_heights[i] * 0.9)
		var spike: PackedVector2Array = PackedVector2Array([
			head + Vector2(sx - r * 0.13, -r * 0.62),
			head + Vector2(sx, tip_y),
			head + Vector2(sx + r * 0.13, -r * 0.62),
		])
		_poly(spike, crown_col, alpha, 1.5)
	# Long pale hair / frost veil
	_line_colored(head + Vector2(-r * 0.75, -r * 0.15), head + Vector2(-r * 1.25, r * 1.5), _col(hair_color, alpha), 6.0, alpha)
	_line_colored(head + Vector2(-r * 0.35, -r * 0.1), head + Vector2(-r * 0.65, r * 1.35), _col(hair_color, alpha, 0.08), 4.5, alpha)


func _draw_horns(head: Vector2, r: float, alpha: float) -> void:
	var horn_col: Color = Color("#e6dcc3")
	var left_horn: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 0.55, -r * 0.78),
		head + Vector2(-r * 1.62, -r * 1.45),
		head + Vector2(-r * 1.94, -r * 2.18),
		head + Vector2(-r * 1.36, -r * 1.72),
		head + Vector2(-r * 0.30, -r * 1.02),
	])
	_poly(left_horn, horn_col, alpha, 1.8)
	var right_horn: PackedVector2Array = PackedVector2Array([
		head + Vector2(r * 0.28, -r * 0.96),
		head + Vector2(r * 1.02, -r * 1.62),
		head + Vector2(r * 1.36, -r * 2.28),
		head + Vector2(r * 0.78, -r * 1.82),
		head + Vector2(r * 0.04, -r * 1.18),
	])
	_poly(right_horn, horn_col.darkened(0.08), alpha, 1.8)


func _draw_goblin_mask(head: Vector2, r: float, alpha: float) -> void:
	# Wooden tribal mask with tusks, glowing eyes, and feathers
	_circle(head + Vector2(-r * 0.15, -r * 0.55), r * 0.98, hair_color, alpha, 1.6)
	var mask_pts: PackedVector2Array = PackedVector2Array([
		head + Vector2(-r * 1.05, -r * 0.55),
		head + Vector2(r * 0.95, -r * 0.62),
		head + Vector2(r * 1.12, r * 0.12),
		head + Vector2(r * 0.62, r * 0.86),
		head + Vector2(0.0, r * 1.15),
		head + Vector2(-r * 0.72, r * 0.72),
	])
	_poly(mask_pts, secondary_color.lightened(0.12), alpha, 2.0)
	# Painted stripes + tusks
	_line_colored(head + Vector2(-r * 0.7, r * 0.05), head + Vector2(r * 0.8, -r * 0.08), primary_color, 4.0, alpha)
	_poly(PackedVector2Array([
		head + Vector2(r * 0.38, r * 0.62),
		head + Vector2(r * 0.58, r * 1.22),
		head + Vector2(r * 0.78, r * 0.58),
	]), primary_color, alpha, 1.4)
	draw_circle(head + Vector2(r * 0.45, -r * 0.10), r * 0.15, _col(eye_color, alpha))
	draw_circle(head + Vector2(-r * 0.35, -r * 0.12), r * 0.13, _col(eye_color, alpha))
	# Feathers behind mask
	var feathers: Array[Color] = [magic_color, Color("#fb923c"), trim_color]
	for i: int in range(3):
		var base_f: Vector2 = head + Vector2(-r * 0.35 - float(i) * r * 0.22, -r * 0.86)
		var tip_f: Vector2 = base_f + Vector2(-r * (0.85 + float(i) * 0.30), -r * (1.55 - float(i) * 0.22))
		var perp_f: Vector2 = Vector2(-(tip_f - base_f).y, (tip_f - base_f).x).normalized() * r * 0.26
		_poly(PackedVector2Array([base_f - perp_f, tip_f, base_f + perp_f, base_f + Vector2(0.0, 4.0)]), feathers[i], alpha, 1.4)


func _draw_back_arm(pose: Dictionary, alpha: float) -> void:
	var shoulder_back: Vector2 = pose["shoulder"] as Vector2 + Vector2(-7.0, 4.0)
	var back_dir: float = float(pose.get("back_arm_angle", 1.0)) + 0.25
	var elbow: Vector2 = shoulder_back + Vector2(cos(back_dir), sin(back_dir)) * (_upper_arm * 0.92)
	var fore_dir: float = back_dir + 0.25
	var hand: Vector2 = elbow + Vector2(cos(fore_dir), sin(fore_dir)) * (_lower_arm * 0.92)
	_draw_arm_chain(shoulder_back, elbow, hand, true, alpha)


func _draw_front_arm(pose: Dictionary, alpha: float) -> void:
	var shoulder_front: Vector2 = pose["shoulder"] as Vector2 + Vector2(7.0, 4.0)
	var elbow: Vector2 = pose["front_elbow"] as Vector2
	var hand: Vector2 = pose["front_hand"] as Vector2
	_draw_arm_chain(shoulder_front, elbow, hand, false, alpha)


func _draw_arm_chain(shoulder: Vector2, elbow: Vector2, hand: Vector2, is_back: bool, alpha: float) -> void:
	var a: float = alpha * (0.90 if is_back else 1.0)
	var arm_w: float = 11.0
	if body_style == "brute" or body_style == "brute_light":
		arm_w = 15.0 if not is_back else 13.5
	elif body_style == "goblin":
		arm_w = 7.0
	elif body_style == "skeleton":
		arm_w = 5.5
	var upper_col: Color = armor_style_to_color()
	if body_style == "skeleton":
		upper_col = primary_color
	elif armor_style == "fur" and body_style in ["brute", "brute_light"]:
		# Bare muscular arm
		upper_col = skin_color
	elif armor_style == "robe":
		upper_col = primary_color
	elif armor_style == "leather":
		upper_col = leather_color.lerp(primary_color, 0.25)
	var fore_col: Color = upper_col
	if armor_style == "plate" and body_style != "skeleton":
		fore_col = metal_color.darkened(0.05 if not is_back else 0.18)
	_limb(shoulder, elbow, arm_w, upper_col, a, 2.0)
	_limb(elbow, hand, arm_w * 0.86, fore_col, a, 2.0)
	if body_style == "skeleton" and not is_back:
		draw_circle(elbow, 4.0, _col(primary_color, a))
	# Bracer / cuff
	if armor_style == "plate" or armor_style == "leather":
		var cuff_a: Vector2 = elbow.lerp(hand, 0.62)
		var cuff_b: Vector2 = elbow.lerp(hand, 0.92)
		_line_colored(cuff_a, cuff_b, trim_color if armor_style == "plate" else secondary_color, arm_w * 0.92, a)
	# Hand
	var hand_col: Color = skin_color if (body_style != "skeleton" and armor_style != "plate") else (metal_color if armor_style == "plate" else primary_color)
	_circle(hand, 5.4 if body_style != "goblin" else 4.2, hand_col, a, 1.6)


func _draw_shield(pose: Dictionary, alpha: float) -> void:
	var center: Vector2 = pose["shield_pos"] as Vector2
	var raise_k: float = float(pose.get("shield_raise", 0.0))
	var idle_sway: float = sin(_time * 2.4 + _idle_seed) * 1.5
	center.y += idle_sway
	var main_col: Color = primary_color.lerp(metal_color, 0.45)
	var rim_col: Color = trim_color
	var emblem_col: Color = secondary_color
	match shield_style:
		"round":
			_circle(center, 20.0, rim_col, alpha, 2.2)
			_circle(center, 16.0, main_col, alpha, 1.0)
			draw_arc(center, 11.0, 0.0, TAU, 20, _col(OUTLINE_COLOR, alpha), 2.0)
			draw_circle(center, 5.0, _col(emblem_col, alpha))
			draw_circle(center, 2.4, _col(trim_color, alpha))
		"kite":
			var kite_pts: PackedVector2Array = PackedVector2Array([
				center + Vector2(0.0, -27.0),
				center + Vector2(19.0, -14.0),
				center + Vector2(18.0, 8.0),
				center + Vector2(0.0, 30.0),
				center + Vector2(-18.0, 8.0),
				center + Vector2(-19.0, -14.0),
			])
			_poly(kite_pts, main_col, alpha, 2.2)
			_poly(PackedVector2Array([
				center + Vector2(0.0, -25.0),
				center + Vector2(16.0, -14.0),
				center + Vector2(15.0, 7.0),
				center + Vector2(0.0, 26.0),
				center + Vector2(-15.0, 7.0),
				center + Vector2(-16.0, -14.0),
			]), main_col, alpha, 0.0)
			draw_polyline(PackedVector2Array([
				center + Vector2(0.0, -25.0),
				center + Vector2(16.0, -14.0),
				center + Vector2(15.0, 7.0),
				center + Vector2(0.0, 26.0),
				center + Vector2(-15.0, 7.0),
				center + Vector2(-16.0, -14.0),
				center + Vector2(0.0, -25.0),
			]), _col(rim_col, alpha), 2.4, true)
			draw_line(center + Vector2(0.0, -20.0), center + Vector2(0.0, 22.0), _col(rim_col, alpha * 0.8), 2.0, true)
			draw_circle(center, 6.0, _col(emblem_col, alpha))
			draw_circle(center, 2.8, _col(trim_color, alpha))
		"tower":
			# Tall heavy tower shield, raised higher when guarding
			var tower: PackedVector2Array = PackedVector2Array([
				center + Vector2(-17.0, -32.0),
				center + Vector2(17.0, -32.0),
				center + Vector2(19.0, 18.0),
				center + Vector2(0.0, 35.0),
				center + Vector2(-19.0, 18.0),
			])
			_poly(tower, main_col.darkened(0.12), alpha, 2.4)
			draw_polyline(PackedVector2Array([
				center + Vector2(-14.0, -28.0),
				center + Vector2(14.0, -28.0),
				center + Vector2(15.5, 16.0),
				center + Vector2(0.0, 30.0),
				center + Vector2(-15.5, 16.0),
				center + Vector2(-14.0, -28.0),
			]), _col(rim_col, alpha), 2.6, true)
			_line_colored(center + Vector2(-15.0, -12.0), center + Vector2(15.0, -12.0), rim_col, 2.2, alpha)
			_line_colored(center + Vector2(-16.0, 10.0), center + Vector2(16.0, 10.0), rim_col, 2.2, alpha)
			draw_circle(center, 8.0, _col(emblem_col, alpha))
			draw_circle(center, 4.0, _col(trim_color, alpha))
			# Shield boss rivets
			for rivet: Vector2 in [Vector2(-11.0, -24.0), Vector2(11.0, -24.0), Vector2(-12.0, 14.0), Vector2(12.0, 14.0)]:
				draw_circle(center + rivet, 1.8, _col(metal_color.lightened(0.25), alpha))
	if raise_k > 0.2:
		# Guard brace shine arc
		draw_arc(center, 27.0 + 3.0 * sin(_time * 7.0), -PI * 0.8, -PI * 0.2, 10, _col(trim_color, alpha * 0.55 * raise_k), 2.4)


func _draw_weapon(pose: Dictionary, alpha: float) -> void:
	var base: Vector2 = pose["weapon_base"] as Vector2
	var tip: Vector2 = pose["weapon_tip"] as Vector2
	var angle: float = float(pose.get("weapon_angle", 0.0))
	var dir: Vector2 = Vector2(cos(angle), sin(angle))
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var glow: float = float(pose.get("cast_glow", 0.0))
	var bow_draw: float = float(pose.get("bow_draw", 0.0))
	match weapon_visual:
		"recurve_bow":
			_draw_bow(base, angle, bow_draw, alpha)
		"rusty_blade", "sword", "frozen_greatsword":
			_draw_sword(base, dir, perp, alpha)
		"axe", "huge_axe":
			_draw_axe(base, dir, perp, alpha)
		"war_hammer":
			_draw_hammer(base, dir, perp, alpha)
		"lance", "ornate_lance", "ice_spear", "lantern_spear", "spear":
			_draw_lance(base, dir, perp, alpha)
		"arcane_staff", "dusk_staff", "bone_staff", "moon_staff", "sun_staff", "staff":
			_draw_staff(base, dir, perp, glow, alpha)
		"claw":
			_draw_claws(base, dir, perp, alpha)
		_:
			_draw_sword(base, dir, perp, alpha)


func _draw_sword(base: Vector2, dir: Vector2, perp: Vector2, alpha: float) -> void:
	var length: float = 58.0
	var blade_w: float = 4.5
	var blade_col: Color = metal_color
	var edge_col: Color = metal_color.lightened(0.45)
	var guard_col: Color = trim_color
	if weapon_visual == "rusty_blade":
		length = 55.0
		blade_w = 4.8
		blade_col = Color("#9aa0a8").lerp(Color("#8a5a3a"), 0.35)
		edge_col = Color("#d6d0c0")
		guard_col = Color("#6b5a42")
	elif weapon_visual == "frozen_greatsword":
		length = 78.0
		blade_w = 7.5
		blade_col = Color("#bfe8ff")
		edge_col = Color("#f2fdff")
		guard_col = Color("#d7e8f5")
	# Grip
	_limb(base - dir * 13.0, base + dir * 6.0, 4.4, leather_color.darkened(0.15), alpha, 1.2)
	# Cross guard
	_limb(base + dir * 4.0 - perp * 11.0, base + dir * 4.0 + perp * 11.0, 4.2, guard_col, alpha, 1.4)
	# Blade tapered polygon
	var pts: PackedVector2Array = PackedVector2Array([
		base + dir * 5.0 + perp * blade_w,
		base + dir * (length - 12.0) + perp * blade_w * 0.8,
		base + dir * length,
		base + dir * (length - 12.0) - perp * blade_w * 0.8,
		base + dir * 5.0 - perp * blade_w,
	])
	_poly(pts, blade_col, alpha, 2.0)
	_line_colored(base + dir * 8.0, base + dir * (length - 8.0), edge_col, 1.6, alpha)
	if weapon_visual == "frozen_greatsword":
		# Icicle notches + frost glow
		for i: int in range(3):
			var k: float = 0.30 + float(i) * 0.20
			var c: Vector2 = base + dir * (length * k)
			draw_line(c + perp * blade_w * 0.9, c + perp * (blade_w + 4.5) + dir * 4.0, _col(edge_col, alpha), 2.0, true)
			draw_line(c - perp * blade_w * 0.9, c - perp * (blade_w + 4.5) + dir * 4.0, _col(edge_col, alpha), 2.0, true)
		draw_circle(base + dir * (length * 0.5), 15.0, _col(magic_color, alpha * 0.12))
	# Pommel
	draw_circle(base - dir * 14.0, 3.6, _col(trim_color, alpha))


func _draw_axe(base: Vector2, dir: Vector2, perp: Vector2, alpha: float) -> void:
	var huge: bool = weapon_visual == "huge_axe"
	var length: float = 86.0 if huge else 68.0
	var head_size: float = 19.0 if huge else 15.0
	# Shaft
	_limb(base - dir * 12.0, base + dir * (length - 4.0), 5.0, Color("#6e4a28"), alpha, 1.6)
	# Axe head crescent on both sides (single-bitted for brigand, double-heavy for berserker)
	var head_base: Vector2 = base + dir * (length - 12.0)
	var outer: float = head_size + (12.0 if huge else 8.0)
	var blade: PackedVector2Array = PackedVector2Array([
		head_base - dir * (head_size * 0.42),
		head_base + perp * (outer * 0.78) + dir * (head_size * 0.10),
		head_base + perp * outer - dir * (head_size * 0.18),
		head_base + perp * (outer * 0.88) - dir * (head_size * 0.62),
		head_base - dir * (head_size * 0.72) + perp * (head_size * 0.25),
		head_base - dir * (head_size * 0.52),
	])
	_poly(blade, metal_color, alpha, 2.2)
	_line_colored(head_base + perp * (outer * 0.82), head_base + perp * (outer * 0.80) - dir * (head_size * 0.5), metal_color.lightened(0.5), 2.0, alpha)
	if huge:
		var blade_back: PackedVector2Array = PackedVector2Array([
			head_base - dir * (head_size * 0.42),
			head_base - perp * (outer * 0.78) + dir * (head_size * 0.10),
			head_base - perp * outer - dir * (head_size * 0.18),
			head_base - perp * (outer * 0.88) - dir * (head_size * 0.62),
			head_base - dir * (head_size * 0.72) - perp * (head_size * 0.25),
			head_base - dir * (head_size * 0.52),
		])
		_poly(blade_back, metal_color.darkened(0.12), alpha, 2.2)
		_line_colored(head_base - perp * (outer * 0.82), head_base - perp * (outer * 0.80) - dir * (head_size * 0.5), metal_color.lightened(0.35), 2.0, alpha)
	# Binding rings
	_line_colored(head_base - dir * (head_size * 0.5) - perp * 4.0, head_base - dir * (head_size * 0.5) + perp * 4.0, trim_color, 2.2, alpha)


func _draw_hammer(base: Vector2, dir: Vector2, perp: Vector2, alpha: float) -> void:
	var length: float = 66.0
	_limb(base - dir * 12.0, base + dir * (length - 8.0), 5.2, Color("#6b4a2c"), alpha, 1.6)
	var head_c: Vector2 = base + dir * (length - 14.0)
	var head_pts: PackedVector2Array = PackedVector2Array([
		head_c - dir * 10.0 - perp * 16.0,
		head_c + dir * 12.0 - perp * 16.0,
		head_c + dir * 16.0 - perp * 0.0,
		head_c + dir * 12.0 + perp * 16.0,
		head_c - dir * 10.0 + perp * 16.0,
		head_c - dir * 15.0 - perp * 0.0,
	])
	_poly(head_pts, metal_color.darkened(0.12), alpha, 2.4)
	_line_colored(head_c + perp * 14.0 + dir * 10.0, head_c + perp * 14.0 - dir * 10.0, trim_color, 3.0, alpha)
	draw_circle(head_c, 5.0, _col(trim_color, alpha))


func _draw_lance(base: Vector2, dir: Vector2, perp: Vector2, alpha: float) -> void:
	var shaft_col: Color = Color("#8a6a42") if weapon_visual in ["lance", "spear"] else metal_color
	var length: float = 98.0
	var tip_col: Color = metal_color.lightened(0.25)
	if weapon_visual == "ornate_lance":
		shaft_col = metal_color.lightened(0.15)
		tip_col = trim_color
	elif weapon_visual == "ice_spear":
		shaft_col = Color("#7fa9c9")
		tip_col = Color("#d6f5ff")
	elif weapon_visual == "lantern_spear":
		shaft_col = Color("#b8974a")
		tip_col = trim_color
	_limb(base - dir * 16.0, base + dir * (length - 14.0), 4.6, shaft_col, alpha, 1.6)
	# Spear head
	var head_base: Vector2 = base + dir * (length - 16.0)
	var head_pts: PackedVector2Array = PackedVector2Array([
		head_base + perp * 6.5,
		base + dir * (length + 12.0),
		head_base - perp * 6.5,
	])
	_poly(head_pts, tip_col, alpha, 2.0)
	# Ornamental collar / pennant
	if weapon_visual == "ornate_lance":
		_poly(PackedVector2Array([
			head_base - dir * 2.0 - perp * 2.0,
			head_base - dir * 26.0 - perp * 18.0,
			head_base - dir * 18.0 + perp * 2.0,
		]), trim_color.lerp(Color("#e85c5c"), 0.3), alpha, 1.5)
		draw_circle(head_base - dir * 2.0, 3.8, _col(trim_color, alpha))
	elif weapon_visual == "ice_spear":
		# Ice crystal shards along head
		for i: int in range(2):
			var c: Vector2 = base + dir * (length - 30.0 - float(i) * 10.0)
			_poly(PackedVector2Array([c + perp * 3.0, c + perp * 11.0 + dir * 3.0, c + dir * 8.0]), Color("#d6f5ff"), alpha, 1.2)
		draw_circle(base + dir * (length - 22.0), 16.0, _col(magic_color, alpha * 0.10))
	elif weapon_visual == "lantern_spear":
		# Hanging lantern near the head
		var hang: Vector2 = base + dir * (length - 34.0) + perp * 14.0
		_line_colored(base + dir * (length - 26.0), hang, trim_color, 2.0, alpha)
		_draw_lantern(hang + Vector2(0.0, 9.0), alpha, float(_pose.get("cast_glow", 0.2)))


func _draw_lantern(center: Vector2, alpha: float, glow: float) -> void:
	var pulse: float = 0.75 + 0.25 * sin(_time * 4.0 + _idle_seed)
	draw_circle(center, 26.0, _col(magic_color, alpha * 0.12 * pulse))
	draw_circle(center, 16.0, _col(magic_color, alpha * 0.20 * pulse))
	var body: PackedVector2Array = PackedVector2Array([
		center + Vector2(-6.0, -8.0), center + Vector2(6.0, -8.0),
		center + Vector2(7.0, 8.0), center + Vector2(-7.0, 8.0),
	])
	_poly(body, Color("#f7d67a"), alpha, 1.8)
	_line_colored(center + Vector2(-6.0, -8.0), center + Vector2(0.0, -13.0), trim_color, 2.0, alpha)
	_line_colored(center + Vector2(6.0, -8.0), center + Vector2(0.0, -13.0), trim_color, 2.0, alpha)
	draw_circle(center, 4.0, _col(Color("#fff7d6"), alpha * (0.7 + 0.3 * glow)))


func _draw_staff(base: Vector2, dir: Vector2, perp: Vector2, glow: float, alpha: float) -> void:
	var shaft_col: Color = Color("#7a5a36")
	if weapon_visual == "dusk_staff":
		shaft_col = Color("#3a2a4d")
	elif weapon_visual == "bone_staff":
		shaft_col = Color("#d8cfb6")
	elif weapon_visual == "moon_staff":
		shaft_col = Color("#d8d2c8")
	elif weapon_visual == "arcane_staff":
		shaft_col = Color("#6b4a72")
	elif weapon_visual == "sun_staff":
		shaft_col = Color("#c9a24b")
	var length: float = _weapon_len if _weapon_len > 0.0 else 82.0
	_limb(base - dir * 16.0, base + dir * (length - 6.0), 4.4, shaft_col, alpha, 1.6)
	var tip: Vector2 = base + dir * length
	var pulse: float = 0.70 + 0.30 * sin(_time * 3.2 + _idle_seed)
	var glow_a: float = alpha * (0.35 + 0.65 * clampf(glow, 0.0, 1.0)) * pulse
	match weapon_visual:
		"arcane_staff":
			# Floating crystal orb inside golden prongs
			draw_arc(tip, 14.0, -PI * 0.9, PI * 0.1, 12, _col(metal_color, alpha), 3.0)
			draw_arc(tip, 14.0, PI * 0.1, PI * 1.1, 12, _col(metal_color, alpha), 3.0)
			draw_circle(tip, 20.0, _col(magic_color, glow_a * 0.20))
			draw_circle(tip, 10.0, _col(magic_color, alpha * 0.90))
			draw_circle(tip + Vector2(-2.0, -2.0), 4.0, _col(Color("#f0fdff"), alpha * 0.85))
			# Small orbiting rune dot
			var orb_ang: float = _time * 2.2
			draw_circle(tip + Vector2(cos(orb_ang), sin(orb_ang)) * 17.0, 2.6, _col(magic_color.lightened(0.25), alpha))
		"dusk_staff":
			# Crescent + violet orb + tiny skull
			_draw_crescent(tip + Vector2(0.0, -2.0), 13.0, alpha, trim_color.darkened(0.1))
			draw_circle(tip + Vector2(5.0, 0.0), 19.0, _col(magic_color, glow_a * 0.22))
			draw_circle(tip + Vector2(5.0, 0.0), 9.0, _col(magic_color, alpha * 0.92))
			draw_circle(tip + Vector2(3.0, -2.0), 3.5, _col(Color("#f5d0fe"), alpha))
			# Dusk motes
			for i: int in range(3):
				var p: Vector2 = tip + Vector2(sin(_time * 1.8 + float(i) * 2.2) * 14.0, -12.0 - float(i) * 8.0 + cos(_time * 2.4 + float(i)) * 4.0)
				draw_circle(p, 2.0, _col(magic_color, alpha * 0.7))
		"bone_staff":
			# Bone skull ornament + feathers
			_circle(tip + Vector2(0.0, -2.0), 10.0, Color("#e6dfc8"), alpha, 1.8)
			draw_circle(tip + Vector2(-3.5, -4.0), 2.4, _col(Color("#22262e"), alpha))
			draw_circle(tip + Vector2(3.5, -4.0), 2.4, _col(Color("#22262e"), alpha))
			draw_circle(tip + Vector2(-3.5, -4.0), 1.0, _col(magic_color, alpha))
			draw_circle(tip + Vector2(3.5, -4.0), 1.0, _col(magic_color, alpha))
			_line_colored(tip + Vector2(-5.0, 5.0), tip + Vector2(5.0, 5.0), _col(OUTLINE_COLOR, alpha), 1.6, alpha)
			draw_circle(tip + Vector2(0.0, 8.0), 10.0, _col(magic_color, glow_a * 0.25))
			draw_circle(tip + Vector2(0.0, 8.0), 4.0, _col(magic_color, alpha * 0.9))
		"moon_staff":
			# Silver crescent moon cradling a floating dusk orb
			_draw_crescent(tip + Vector2(-2.0, 0.0), 17.0, alpha, Color("#ece8ff"))
			draw_circle(tip + Vector2(6.0, 0.0), 22.0, _col(magic_color, glow_a * 0.20))
			draw_circle(tip + Vector2(6.0, 0.0), 9.0, _col(magic_color, alpha * 0.92))
			draw_circle(tip + Vector2(4.0, -2.0), 3.6, _col(Color("#f5e8ff"), alpha))
			for i: int in range(3):
				var sp: Vector2 = tip + Vector2(cos(_time * 1.4 + float(i) * 2.1) * 18.0, sin(_time * 1.8 + float(i) * 2.1) * 10.0 - 4.0)
				draw_circle(sp, 1.8, _col(Color("#f1e4ff"), alpha * 0.8))
		"sun_staff":
			# Golden winged sunburst staff head with a warm radiant orb.
			var sun_gold: Color = Color("#f2c94c")
			var sun_hi: Color = Color("#fff1b8")
			var sun_amber: Color = Color("#f59e0b")
			var pulse_sun: float = 0.78 + 0.22 * sin(_time * 3.4 + _idle_seed)
			draw_circle(tip, 28.0, _col(sun_amber, alpha * (0.10 + 0.12 * glow_a) * pulse_sun))
			draw_circle(tip, 19.0, _col(Color("#ffe08a"), alpha * 0.22 * pulse_sun))
			# Sunburst rays fan behind the orb.
			for ray_i: int in range(12):
				var ray_ang: float = _time * 0.35 + float(ray_i) * TAU / 12.0
				var ray_dir: Vector2 = Vector2(cos(ray_ang), sin(ray_ang))
				var ray_in: Vector2 = tip + ray_dir * 12.0
				var ray_out: Vector2 = tip + ray_dir * (21.0 if ray_i % 2 == 0 else 16.5)
				_line_colored(ray_in, ray_out, sun_gold, 2.6 if ray_i % 2 == 0 else 1.8, alpha)
			# Golden feathered wings spreading to both sides perpendicular to the shaft.
			var wing_root: Vector2 = tip - dir * 2.0
			for wing_side: float in [1.0, -1.0]:
				var wing_pts: PackedVector2Array = PackedVector2Array([
					wing_root + perp * 4.5 * wing_side - dir * 1.0,
					wing_root + perp * 20.0 * wing_side + dir * 4.0,
					wing_root + perp * 35.0 * wing_side - dir * 4.0,
					wing_root + perp * 27.0 * wing_side - dir * 12.0,
					wing_root + perp * 16.0 * wing_side - dir * 7.0,
				])
				_poly(wing_pts, sun_gold, alpha, 1.7)
				_line_colored(
					wing_root + perp * 8.0 * wing_side + dir * 1.0,
					wing_root + perp * 30.0 * wing_side - dir * 4.0,
					sun_hi,
					1.4,
					alpha
				)
			# Warm radiant orb core.
			draw_circle(tip, 12.0, _col(sun_gold, alpha))
			draw_circle(tip, 9.5, _col(Color("#fff3c4"), alpha * 0.95))
			draw_circle(tip, 5.5, _col(Color("#fffbe8"), alpha))
			draw_circle(tip + Vector2(-2.2, -2.2), 2.6, _col(Color.WHITE, alpha * 0.95))
		_:
			draw_circle(tip, 18.0, _col(magic_color, glow_a * 0.20))
			draw_circle(tip, 8.5, _col(magic_color, alpha * 0.9))
			draw_circle(tip + Vector2(-2.0, -2.0), 3.2, _col(Color.WHITE, alpha * 0.85))


func _draw_bow(base: Vector2, angle: float, bow_draw: float, alpha: float) -> void:
	var tilt: Vector2 = Vector2(cos(angle), sin(angle))
	var up: Vector2 = Vector2(-tilt.y, tilt.x)
	# Recurve bow limbs: grip at base, curving forward to tips
	var top_tip: Vector2 = base + up * 34.0 + tilt * 5.0
	var bottom_tip: Vector2 = base - up * 34.0 + tilt * 5.0
	var grip_top: Vector2 = base + up * 12.0
	var grip_bot: Vector2 = base - up * 12.0
	var curve_upper: PackedVector2Array = PackedVector2Array([
		base, base + up * 10.0 - tilt * 6.0, grip_top + up * 12.0 - tilt * 10.0, top_tip - up * 6.0 + tilt * 3.0, top_tip,
	])
	var curve_lower: PackedVector2Array = PackedVector2Array([
		base, base - up * 10.0 - tilt * 6.0, grip_bot - up * 12.0 - tilt * 10.0, bottom_tip + up * 6.0 + tilt * 3.0, bottom_tip,
	])
	draw_polyline(curve_upper, _col(OUTLINE_COLOR, alpha), 6.0, true)
	draw_polyline(curve_lower, _col(OUTLINE_COLOR, alpha), 6.0, true)
	draw_polyline(curve_upper, _col(Color("#8a5a32"), alpha), 3.4, true)
	draw_polyline(curve_lower, _col(Color("#8a5a32"), alpha), 3.4, true)
	# Grip wrap & metal tips
	_line_colored(grip_bot, grip_top, secondary_color, 6.0, alpha)
	draw_circle(top_tip, 2.6, _col(trim_color, alpha))
	draw_circle(bottom_tip, 2.6, _col(trim_color, alpha))
	# Bowstring pulled toward back hand
	var nock: Vector2 = base + Vector2(-11.0 - 20.0 * bow_draw, 0.0)
	_line_colored(top_tip, nock, Color("#f0ead8"), 1.6, alpha)
	_line_colored(nock, bottom_tip, Color("#f0ead8"), 1.6, alpha)
	if bow_draw > 0.05:
		# Nocked arrow on string
		var tail: Vector2 = nock
		var tip: Vector2 = base + Vector2(34.0, 0.0)
		_line_colored(tail, tip, Color("#c9a06a"), 2.4, alpha)
		_poly(PackedVector2Array([
			tip + Vector2(9.0, 0.0),
			tip + Vector2(-2.0, -4.2),
			tip + Vector2(-2.0, 4.2),
		]), Color("#eef2f7"), alpha, 1.4)


func _draw_claws(base: Vector2, dir: Vector2, perp: Vector2, alpha: float) -> void:
	for i: int in range(3):
		var off: float = (float(i) - 1.0) * 4.5
		var end_p: Vector2 = base + dir * 15.0 + perp * off
		draw_line(base + perp * off, end_p, _col(Color("#f3ead8"), alpha), 2.4, true)


func _draw_quiver(pose: Dictionary, alpha: float) -> void:
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var top: Vector2 = shoulder + Vector2(-18.0, -18.0 + sin(_time * 2.2 + _idle_seed) * 1.0)
	var bottom: Vector2 = shoulder + Vector2(-8.0, 24.0)
	_limb(bottom, top, 11.0, leather_color.darkened(0.1), alpha, 1.8)
	_line_colored(top + Vector2(-4.0, -2.0), top + Vector2(-6.0, 5.0), trim_color, 2.0, alpha)
	# Arrow fletchings
	for i: int in range(3):
		var fx: float = (float(i) - 1.0) * 4.0
		_line_colored(top + Vector2(fx, 0.0), top + Vector2(fx - 2.0, -13.0), Color("#d8c7a0"), 2.2, alpha)
		_poly(PackedVector2Array([
			top + Vector2(fx - 2.0, -13.0),
			top + Vector2(fx - 7.0, -10.0),
			top + Vector2(fx - 3.0, -8.0),
		]), trim_color, alpha, 1.0)


func _draw_offhand(pose: Dictionary, alpha: float) -> void:
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var hip: Vector2 = pose["hip"] as Vector2
	match offhand_style:
		"sword_hip":
			# Sheathed sword angled at the hip
			var hilt: Vector2 = hip + Vector2(-12.0, -4.0)
			var scabbard_end: Vector2 = hip + Vector2(-62.0, 30.0)
			_limb(hilt, scabbard_end, 6.0, Color("#333b4a"), alpha, 1.8)
			_limb(hilt + Vector2(0.0, 0.0), hilt + Vector2(12.0, -15.0), 4.4, trim_color, alpha, 1.4)
			_line_colored(hilt + Vector2(6.0, -9.0) + Vector2(-6.0, 4.0), hilt + Vector2(6.0, -9.0) + Vector2(6.0, -4.0), metal_color, 3.0, alpha)
		"orb":
			# Floating arcane orb near back shoulder
			var bob: float = sin(_time * 2.8 + _idle_seed) * 4.0
			var orb_pos: Vector2 = shoulder + Vector2(-28.0, 2.0 + bob)
			var glow: float = 0.55 + 0.30 * sin(_time * 3.5 + _idle_seed)
			draw_circle(orb_pos, 15.0, _col(magic_color, alpha * 0.16 * glow))
			draw_circle(orb_pos, 7.5, _col(magic_color, alpha * 0.85))
			draw_circle(orb_pos + Vector2(-2.0, -2.0), 2.8, _col(Color.WHITE, alpha * 0.85))
		"tome", "dusk_tome", "frost_tome":
			var bob2: float = sin(_time * 2.3 + _idle_seed + 1.0) * 4.0
			var book_c: Vector2 = shoulder + Vector2(-30.0, 8.0 + bob2)
			var cover_col: Color = primary_color.darkened(0.15)
			if offhand_style == "dusk_tome":
				cover_col = Color("#3a2460")
			elif offhand_style == "tome":
				cover_col = secondary_color.darkened(0.15)
			# Open floating tome (two pages + spine + rune glint)
			var left_pts: PackedVector2Array = PackedVector2Array([
				book_c + Vector2(-18.0, -10.0), book_c + Vector2(0.0, -6.0),
				book_c + Vector2(0.0, 12.0), book_c + Vector2(-18.0, 8.0),
			])
			var right_pts: PackedVector2Array = PackedVector2Array([
				book_c + Vector2(0.0, -6.0), book_c + Vector2(18.0, -10.0),
				book_c + Vector2(18.0, 8.0), book_c + Vector2(0.0, 12.0),
			])
			_poly(left_pts, Color("#efe6cf"), alpha, 1.5)
			_poly(right_pts, Color("#f7f0de"), alpha, 1.5)
			_line_colored(book_c + Vector2(-16.0, -8.0), book_c + Vector2(0.0, -5.0), cover_col, 2.4, alpha)
			_line_colored(book_c + Vector2(0.0, -5.0), book_c + Vector2(16.0, -8.0), cover_col, 2.4, alpha)
			draw_circle(book_c + Vector2(0.0, 2.0), 4.0, _col(magic_color, alpha * (0.55 + 0.3 * sin(_time * 4.0))))
			# Small orbiting rune specks
			for i: int in range(2):
				var p: Vector2 = book_c + Vector2(sin(_time * 2.0 + float(i) * 3.0) * 16.0, -16.0 - float(i) * 4.0 + cos(_time * 2.6 + float(i)) * 3.0)
				draw_circle(p, 2.0, _col(magic_color, alpha * 0.75))
		_:
			pass


func _draw_weapon_trail(pose: Dictionary, alpha: float) -> void:
	var trail: Array[Vector2] = _get_trail_points(pose)
	if trail.size() < 3:
		return
	var style: String = String(pose.get("style", "slash"))
	var base_col: Color = trim_color
	if style == "cast":
		base_col = magic_color
	elif style == "heavy":
		base_col = secondary_color.lightened(0.25)
	elif style == "thrust":
		base_col = metal_color.lightened(0.35)
	for i: int in range(trail.size() - 1):
		var k: float = float(i) / float(maxi(1, trail.size() - 1))
		var col: Color = base_col
		col.a = alpha * (0.42 * k + 0.10)
		draw_line(trail[i], trail[i + 1], _col(col, 1.0), lerpf(6.0, 2.0, k), true)


func _get_trail_points(pose: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var raw: Variant = pose.get("weapon_trail_points", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Vector2:
				out.append(item as Vector2)
	return out


func _draw_aura_back(pose: Dictionary, alpha: float) -> void:
	var glow: float = clampf(float(pose.get("cast_glow", 0.0)), 0.0, 1.5)
	var head: Vector2 = pose["head"] as Vector2
	var shoulder: Vector2 = pose["shoulder"] as Vector2
	var hip: Vector2 = pose["hip"] as Vector2
	match aura_style:
		"arcane", "tribal":
			var pulse: float = 0.5 + 0.5 * sin(_time * 2.6 + _idle_seed)
			# Floating rune circle behind staff/caster
			var rune_c: Vector2 = shoulder + Vector2(28.0, -18.0)
			var rune_r: float = 22.0 + glow * 8.0
			draw_arc(rune_c, rune_r, _time * 0.8, _time * 0.8 + PI * 1.4, 20, _col(magic_color, alpha * (0.22 + 0.42 * glow)), 2.2)
			draw_arc(rune_c, rune_r * 0.62, -_time * 1.1, -_time * 1.1 + PI * 1.6, 16, _col(magic_color.lightened(0.2), alpha * (0.22 + 0.32 * glow)), 1.6)
			for i: int in range(3):
				var ang: float = _time * 1.3 + float(i) * TAU / 3.0
				draw_circle(rune_c + Vector2(cos(ang), sin(ang)) * rune_r, 2.0, _col(magic_color, alpha * (0.45 + 0.45 * pulse)))
		"dark":
			var dark_c: Vector2 = Vector2(0.0, hip.y * 0.5)
			draw_circle(dark_c, 46.0 + glow * 10.0, _col(magic_color, alpha * 0.08))
			for i: int in range(5):
				var ang2: float = _time * 0.9 + float(i) * 1.26
				var p: Vector2 = dark_c + Vector2(cos(ang2) * 30.0, sin(ang2) * 16.0 - 10.0)
				draw_circle(p, 3.2 + glow * 2.0, _col(magic_color, alpha * (0.25 + 0.35 * glow)))
		"frost", "frost_mist":
			var mist_c: Vector2 = Vector2(0.0, -2.0)
			draw_colored_polygon(_ellipse_points(mist_c, 48.0, 12.0, 18), _col(magic_color, alpha * 0.14))
			draw_colored_polygon(_ellipse_points(mist_c + Vector2(10.0, -5.0), 32.0, 8.0, 16), _col(Color("#e6f8ff"), alpha * 0.13))
			for i: int in range(4):
				var sx: float = sin(_time * 1.1 + float(i) * 1.9 + _idle_seed) * 34.0
				var sy: float = -24.0 - float(i) * 22.0 + cos(_time * 1.6 + float(i)) * 6.0
				draw_line(Vector2(sx, sy), Vector2(sx + 3.0, sy + 8.0), _col(magic_color, alpha * 0.55), 2.0, true)
				draw_line(Vector2(sx, sy), Vector2(sx - 3.0, sy + 8.0), _col(magic_color, alpha * 0.55), 2.0, true)
		"moon":
			var moon_c: Vector2 = head + Vector2(-26.0, -18.0 + sin(_time * 1.9 + _idle_seed) * 3.0)
			draw_circle(moon_c, 18.0, _col(magic_color, alpha * 0.12))
			_draw_crescent(moon_c, 9.0, alpha * 0.80, Color("#ece8ff"))
			for i: int in range(3):
				var sp: Vector2 = Vector2(sin(_time * 1.4 + float(i) * 2.0) * 46.0, -40.0 - float(i) * 26.0 + cos(_time * 1.7 + float(i)) * 5.0)
				draw_circle(sp, 1.8, _col(Color("#efe6ff"), alpha * 0.65))
		"holy":
			var halo_c: Vector2 = head + Vector2(0.0, -34.0)
			draw_arc(halo_c, 15.0, 0.0, TAU, 24, _col(trim_color, alpha * 0.65), 3.0)
			for i: int in range(4):
				var ang3: float = _time * 0.7 + float(i) * PI * 0.5
				_line_colored(halo_c + Vector2(cos(ang3), sin(ang3)) * 18.0, halo_c + Vector2(cos(ang3), sin(ang3)) * 26.0, trim_color, 2.0, alpha * 0.55)
		"radiant":
			var rad_halo: Vector2 = head + Vector2(0.0, -33.0)
			var rad_pulse: float = 0.65 + 0.35 * sin(_time * 2.6 + _idle_seed)
			draw_circle(shoulder + Vector2(0.0, -24.0), 46.0 + glow * 10.0, _col(magic_color, alpha * 0.10 * rad_pulse))
			draw_arc(rad_halo, 16.0, 0.0, TAU, 24, _col(trim_color, alpha * 0.78), 3.0)
			for i: int in range(8):
				var rad_ang: float = _time * 0.45 + float(i) * TAU / 8.0
				var rdir2: Vector2 = Vector2(cos(rad_ang), sin(rad_ang))
				_line_colored(
					rad_halo + rdir2 * 19.0,
					rad_halo + rdir2 * (25.0 if i % 2 == 0 else 22.0),
					magic_color,
					1.8,
					alpha * 0.62
				)
			for i: int in range(4):
				var mote: Vector2 = Vector2(
					sin(_time * 1.3 + float(i) * 2.0 + _idle_seed) * 40.0,
					-28.0 - float(i) * 22.0 + cos(_time * 1.8 + float(i)) * 5.0
				)
				draw_circle(mote, 2.2, _col(magic_color.lightened(0.25), alpha * 0.68))
		"lantern":
			for i: int in range(4):
				var p2: Vector2 = Vector2(sin(_time * 1.1 + float(i) * 2.1 + _idle_seed) * 42.0, -24.0 - float(i) * 20.0 + cos(_time * 1.7 + float(i)) * 6.0)
				draw_circle(p2, 2.4, _col(magic_color, alpha * 0.45))
		_:
			pass


func _draw_aura_front(pose: Dictionary, alpha: float) -> void:
	var glow: float = clampf(float(pose.get("cast_glow", 0.0)), 0.0, 1.5)
	if aura_style in ["arcane", "tribal", "dark", "frost", "frost_mist", "moon", "lantern", "radiant"] and glow > 0.1:
		var tip: Vector2 = pose["weapon_tip"] as Vector2
		var tip_glow: float = alpha * minf(1.0, glow) * 0.20
		draw_circle(tip, 26.0, _col(magic_color, tip_glow * 0.7))
		draw_circle(tip, 11.0, _col(magic_color, tip_glow * 1.2))


# --- Mounts -----------------------------------------------------------------

func _draw_horse_mount(pose: Dictionary, alpha: float) -> void:
	var run_k: float = float(pose.get("run_k", 0.0))
	var phase_m: float = float(pose.get("mount_phase", 0.0))
	var is_plate: bool = armor_style == "plate"
	var horse_col: Color = Color("#6b4a34") if not is_plate else Color("#c8c9d4")
	var horse_dark: Color = horse_col.darkened(0.25)
	var state: String = _state
	var moving: bool = state in ["attack", "dodge"] or absf(float(pose.get("step", 0.0))) > 3.0
	var swing_amp: float = 0.55 if moving else 0.08
	var body_c: Vector2 = Vector2(0.0, -58.0)

	# Far legs (behind body)
	for leg_i: int in range(2):
		var lx: float = -32.0 if leg_i == 0 else 34.0
		var sw: float = sin(phase_m + float(leg_i) * PI) * swing_amp
		_draw_horse_leg(Vector2(lx - 4.0, -48.0), sw, horse_dark, alpha * 0.85)
	# Tail
	var tail_flutter: float = sin(_time * 3.0 + _idle_seed) * 8.0 + run_k * 12.0
	var tail_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-44.0, -70.0), Vector2(-60.0, -64.0), Vector2(-74.0 - tail_flutter, -40.0),
		Vector2(-62.0 - tail_flutter * 0.5, -48.0), Vector2(-52.0, -58.0),
	])
	_poly(tail_pts, cape_color.darkened(0.25), alpha, 1.8)
	# Body
	_poly(_ellipse_points(body_c, 48.0, 24.0, 20), horse_col, alpha, 2.4)
	# Barding cloth / caparison
	var caparison: PackedVector2Array = PackedVector2Array([
		Vector2(-36.0, -72.0), Vector2(28.0, -68.0), Vector2(36.0, -30.0),
		Vector2(18.0, -22.0), Vector2(0.0, -30.0), Vector2(-20.0, -22.0), Vector2(-40.0, -32.0),
	])
	_poly(caparison, primary_color, alpha, 2.0)
	_line_colored(Vector2(-34.0, -34.0), Vector2(30.0, -36.0), trim_color, 2.6, alpha)
	_draw_crest(Vector2(-4.0, -52.0), 9.0, alpha)
	# Saddle
	_poly(PackedVector2Array([
		Vector2(-20.0, -84.0), Vector2(16.0, -84.0), Vector2(20.0, -72.0), Vector2(-18.0, -72.0),
	]), leather_color.darkened(0.1), alpha, 1.6)
	# Neck & head
	var neck_pts: PackedVector2Array = PackedVector2Array([
		Vector2(28.0, -64.0), Vector2(48.0, -88.0), Vector2(60.0, -104.0),
		Vector2(72.0, -98.0), Vector2(64.0, -78.0), Vector2(44.0, -56.0),
	])
	_poly(neck_pts, horse_col, alpha, 2.2)
	var head_pts: PackedVector2Array = PackedVector2Array([
		Vector2(54.0, -108.0), Vector2(76.0, -108.0), Vector2(88.0, -94.0),
		Vector2(84.0, -82.0), Vector2(66.0, -78.0), Vector2(54.0, -88.0),
	])
	_poly(head_pts, horse_col, alpha, 2.2)
	# Ear, eye, nostril, mane
	_poly(PackedVector2Array([Vector2(58.0, -108.0), Vector2(62.0, -120.0), Vector2(68.0, -107.0)]), horse_col, alpha, 1.6)
	draw_circle(Vector2(72.0, -96.0), 2.6, _col(Color("#151a22"), alpha))
	draw_circle(Vector2(73.0, -96.0), 1.0, _col(Color.WHITE, alpha))
	draw_circle(Vector2(84.0, -88.0), 1.6, _col(OUTLINE_COLOR, alpha))
	for i: int in range(4):
		var mk: float = float(i) / 3.0
		var mane_c: Vector2 = Vector2(lerpf(40.0, 58.0, mk), lerpf(-74.0, -108.0, mk) - 4.0)
		draw_circle(mane_c, 6.0, _col(horse_dark, alpha))
	# Bridle / chamfron
	_line_colored(Vector2(58.0, -102.0), Vector2(82.0, -92.0), trim_color, 2.2, alpha)
	if is_plate:
		_poly(PackedVector2Array([
			Vector2(58.0, -110.0), Vector2(78.0, -108.0), Vector2(88.0, -96.0), Vector2(76.0, -100.0), Vector2(58.0, -100.0),
		]), metal_color, alpha, 1.6)
	# Near legs (in front of body)
	for leg_i2: int in range(2):
		var lx2: float = -42.0 if leg_i2 == 0 else 42.0
		var sw2: float = sin(phase_m + float(leg_i2) * PI + 0.6) * swing_amp
		_draw_horse_leg(Vector2(lx2, -46.0), sw2, horse_col, alpha)


func _draw_horse_leg(hip: Vector2, swing: float, col: Color, alpha: float) -> void:
	var knee: Vector2 = hip + Vector2(swing * 10.0, 24.0)
	var hoof: Vector2 = knee + Vector2(-swing * 14.0, 24.0)
	_limb(hip, knee, 8.0, col, alpha, 1.8)
	_limb(knee, hoof, 6.4, col.darkened(0.08), alpha, 1.8)
	draw_circle(hoof, 4.4, _col(Color("#2b2622"), alpha))


func _draw_wyvern_mount(pose: Dictionary, alpha: float) -> void:
	var flap: float = float(pose.get("wing_phase", 0.0))
	var state: String = _state
	var flap_boost: float = 0.28 if state in ["attack", "dodge"] else 0.0
	var scale_col: Color = Color("#3f6b52").lerp(primary_color, 0.35)
	var belly_col: Color = Color("#9aa67c")
	var membrane_col: Color = Color("#4c7a5e").lerp(magic_color, 0.10)
	var body_c: Vector2 = Vector2(0.0, -82.0)
	var root: Vector2 = Vector2(-8.0, -96.0)

	# Far wing (behind body)
	_draw_wyvern_wing(root + Vector2(10.0, -4.0), flap * 0.9 - 0.15, -1.0, membrane_col.darkened(0.25), scale_col.darkened(0.2), alpha * 0.88)

	# Tail curl behind
	var tail_pts: PackedVector2Array = PackedVector2Array([
		body_c + Vector2(-42.0, 4.0), body_c + Vector2(-68.0, 14.0),
		body_c + Vector2(-88.0, 2.0 + sin(_time * 3.0 + _idle_seed) * 6.0),
		body_c + Vector2(-98.0, 16.0 + sin(_time * 3.2 + _idle_seed) * 8.0),
		body_c + Vector2(-84.0, 16.0), body_c + Vector2(-66.0, 24.0), body_c + Vector2(-40.0, 18.0),
	])
	_poly(tail_pts, scale_col.darkened(0.12), alpha, 2.0)
	_poly(PackedVector2Array([
		body_c + Vector2(-98.0, 16.0), body_c + Vector2(-112.0, 4.0), body_c + Vector2(-96.0, 0.0),
		body_c + Vector2(-84.0, 16.0),
	]), membrane_col, alpha, 1.6)

	# Tucked legs with claws
	for i: int in range(2):
		var leg_root: Vector2 = body_c + Vector2(-18.0 + float(i) * 30.0, 18.0)
		var knee: Vector2 = leg_root + Vector2(8.0, 16.0)
		var claw: Vector2 = knee + Vector2(10.0, 12.0)
		_limb(leg_root, knee, 9.0, scale_col.darkened(0.1), alpha, 1.8)
		_limb(knee, claw, 7.0, scale_col, alpha, 1.8)
		for c: int in range(3):
			draw_line(claw, claw + Vector2(6.0 + float(c) * 2.0, 4.0 - float(c) * 3.0), _col(Color("#e9e3c8"), alpha), 2.0, true)

	# Body & belly
	_poly(_ellipse_points(body_c, 46.0, 22.0, 20), scale_col, alpha, 2.4)
	_poly(_ellipse_points(body_c + Vector2(0.0, 7.0), 34.0, 12.0, 18), belly_col, alpha * 0.92, 1.5)
	# Back spines
	for i: int in range(5):
		var sp_k: float = float(i) / 4.0
		var sp_base: Vector2 = body_c + Vector2(lerpf(-34.0, 20.0, sp_k), -17.0)
		_poly(PackedVector2Array([
			sp_base + Vector2(-5.0, 2.0), sp_base + Vector2(-1.0, -13.0), sp_base + Vector2(6.0, 2.0),
		]), trim_color.darkened(0.1), alpha, 1.4)

	# Neck & head (facing right)
	var neck_pts: PackedVector2Array = PackedVector2Array([
		body_c + Vector2(28.0, -10.0), body_c + Vector2(44.0, -28.0),
		body_c + Vector2(60.0, -32.0), body_c + Vector2(66.0, -18.0),
		body_c + Vector2(46.0, -4.0), body_c + Vector2(28.0, 8.0),
	])
	_poly(neck_pts, scale_col, alpha, 2.2)
	var head_c: Vector2 = body_c + Vector2(64.0, -24.0)
	_poly(PackedVector2Array([
		head_c + Vector2(-10.0, -10.0), head_c + Vector2(22.0, -8.0),
		head_c + Vector2(38.0, 0.0), head_c + Vector2(30.0, 10.0),
		head_c + Vector2(8.0, 12.0), head_c + Vector2(-8.0, 6.0),
	]), scale_col, alpha, 2.2)
	# Jaw & teeth
	_poly(PackedVector2Array([
		head_c + Vector2(4.0, 8.0), head_c + Vector2(26.0, 6.0), head_c + Vector2(24.0, 15.0), head_c + Vector2(6.0, 14.0),
	]), scale_col.darkened(0.18), alpha, 1.6)
	for i: int in range(4):
		var tx: float = 10.0 + float(i) * 4.5
		_poly(PackedVector2Array([
			head_c + Vector2(tx, 7.0), head_c + Vector2(tx + 2.0, 12.0), head_c + Vector2(tx + 4.0, 7.0),
		]), Color("#f3ead4"), alpha, 0.9)
	# Horn & glowing eye
	_poly(PackedVector2Array([
		head_c + Vector2(-2.0, -10.0), head_c + Vector2(-18.0, -24.0), head_c + Vector2(4.0, -16.0),
	]), trim_color.darkened(0.1), alpha, 1.6)
	draw_circle(head_c + Vector2(15.0, -2.0), 3.0, _col(Color("#0e1318"), alpha))
	draw_circle(head_c + Vector2(15.5, -2.0), 1.4, _col(eye_color, alpha))
	# Nostril
	draw_circle(head_c + Vector2(33.0, 1.0), 1.5, _col(OUTLINE_COLOR, alpha))

	# Near wing (large, flapping)
	_draw_wyvern_wing(root, flap + flap_boost, 1.0, membrane_col, scale_col, alpha)


func _draw_wyvern_wing(root: Vector2, flap: float, side_sign: float, membrane: Color, bone_col: Color, alpha: float) -> void:
	# Wing sweeps backward/up from shoulder; flap rotates the spar angle.
	var base_angle: float = -2.35 + flap * 0.55
	var spar_len: float = 62.0
	var spar1: Vector2 = root + Vector2(cos(base_angle), sin(base_angle)) * spar_len
	var base_angle2: float = -2.75 + flap * 0.45
	var spar2: Vector2 = root + Vector2(cos(base_angle2), sin(base_angle2)) * (spar_len * 1.15)
	var base_angle3: float = -1.95 + flap * 0.65
	var spar3: Vector2 = root + Vector2(cos(base_angle3), sin(base_angle3)) * (spar_len * 0.92)
	# Membrane built from safe non-self-intersecting triangles
	_poly(PackedVector2Array([root, spar1, spar2]), membrane, alpha, 2.0)
	_poly(PackedVector2Array([root, spar2, spar3]), membrane.darkened(0.06), alpha, 2.0)
	_poly(PackedVector2Array([root, spar3, root + Vector2(24.0, 14.0)]), membrane.darkened(0.12), alpha, 1.6)
	# Wing bones / struts
	_line_colored(root, spar1, bone_col, 4.0, alpha)
	_line_colored(root, spar2, bone_col, 4.4, alpha)
	_line_colored(root, spar3, bone_col, 3.4, alpha)
	draw_circle(spar2, 3.2, _col(bone_col.darkened(0.1), alpha))
	# Wing edge highlight
	_line_colored(spar1, spar2, _col(trim_color, alpha * 0.6), 1.6, alpha)
	_line_colored(spar2, spar3, _col(trim_color, alpha * 0.5), 1.4, alpha)
