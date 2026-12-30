class_name GameSettings
extends RefCounted
## Pure RefCounted persistent user settings container with JSON disk save/load.

const SafeFile := preload("res://src/data/safe_file.gd")
const DEFAULT_SETTINGS_PATH: String = "user://settings.json"
const MIN_ANIMATION_SPEED: float = 0.5
const MAX_ANIMATION_SPEED: float = 3.0
const DEFAULT_UI_SKIN_ID: String = "royal_gilt"
const VALID_DIFFICULTIES: PackedStringArray = ["story", "normal", "trial"]

var combat_animations_enabled: bool = true
var animation_speed: float = 1.0
var sfx_muted: bool = false
var difficulty_id: String = "normal"
var cutscenes_enabled: bool = true
var music_enabled: bool = true
var master_volume: float = 1.0
var music_volume: float = 1.0
var sfx_volume: float = 1.0
var fullscreen: bool = false
var skip_seen_cutscenes: bool = false
## Chosen UI theme. Kept as saved even when no loaded pack has it: the mod that brings it may
## only be switched off. Whoever applies it falls back to DEFAULT_UI_SKIN_ID.
var ui_skin_id: String = DEFAULT_UI_SKIN_ID


func serialize() -> Dictionary:
	return {
		"combat_animations_enabled": combat_animations_enabled,
		"animation_speed": clampf(animation_speed, MIN_ANIMATION_SPEED, MAX_ANIMATION_SPEED),
		"sfx_muted": sfx_muted,
		"difficulty_id": _normalize_difficulty(difficulty_id),
		"cutscenes_enabled": cutscenes_enabled,
		"music_enabled": music_enabled,
		"master_volume": _clamp_volume(master_volume),
		"music_volume": _clamp_volume(music_volume),
		"sfx_volume": _clamp_volume(sfx_volume),
		"fullscreen": fullscreen,
		"skip_seen_cutscenes": skip_seen_cutscenes,
		"ui_skin_id": ui_skin_id,
	}


func deserialize(data: Dictionary) -> void:
	combat_animations_enabled = _parse_bool(data.get("combat_animations_enabled", true), true)

	var raw_speed: Variant = data.get("animation_speed", 1.0)
	if raw_speed is float or raw_speed is int:
		animation_speed = clampf(float(raw_speed), MIN_ANIMATION_SPEED, MAX_ANIMATION_SPEED)
	else:
		animation_speed = 1.0

	sfx_muted = _parse_bool(data.get("sfx_muted", false), false)
	var raw_difficulty: Variant = data.get("difficulty_id", "normal")
	if raw_difficulty is String:
		difficulty_id = _normalize_difficulty(raw_difficulty as String)
	else:
		difficulty_id = "normal"
	cutscenes_enabled = _parse_bool(data.get("cutscenes_enabled", true), true)
	music_enabled = _parse_bool(data.get("music_enabled", true), true)
	master_volume = _parse_volume(data.get("master_volume", 1.0), 1.0)
	music_volume = _parse_volume(data.get("music_volume", 1.0), 1.0)
	sfx_volume = _parse_volume(data.get("sfx_volume", 1.0), 1.0)
	fullscreen = _parse_bool(data.get("fullscreen", false), false)
	skip_seen_cutscenes = _parse_bool(data.get("skip_seen_cutscenes", false), false)
	var raw_skin: Variant = data.get("ui_skin_id", DEFAULT_UI_SKIN_ID)
	ui_skin_id = (raw_skin as String).strip_edges() if raw_skin is String else ""
	if ui_skin_id == "":
		ui_skin_id = DEFAULT_UI_SKIN_ID


func save_to_disk(path: String = DEFAULT_SETTINGS_PATH) -> bool:
	var trimmed: String = path.strip_edges()
	if trimmed == "":
		return false

	var parent_dir: String = trimmed.get_base_dir()
	if parent_dir != "" and parent_dir != "user://" and parent_dir != "res://":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))

	return SafeFile.write_text(trimmed, JSON.stringify(serialize(), "  ")) == OK


func load_from_disk(path: String = DEFAULT_SETTINGS_PATH) -> bool:
	var trimmed: String = path.strip_edges()
	SafeFile.recover(trimmed)
	if trimmed == "" or not FileAccess.file_exists(trimmed):
		return false

	var file: FileAccess = FileAccess.open(trimmed, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return false
	if not (json.data is Dictionary):
		return false

	deserialize(json.data as Dictionary)
	return true


static func volume_to_db(linear: float) -> float:
	if is_nan(linear) or linear <= 0.001:
		return -80.0
	return linear_to_db(clampf(linear, 0.001, 1.0))


static func _clamp_volume(value: float) -> float:
	if is_nan(value):
		return 1.0
	return clampf(value, 0.0, 1.0)


static func _parse_volume(raw: Variant, fallback: float) -> float:
	if raw is int or raw is float:
		var value: float = float(raw)
		if not is_nan(value):
			return clampf(value, 0.0, 1.0)
	return clampf(fallback, 0.0, 1.0)


static func _normalize_difficulty(raw: String) -> String:
	var normalized: String = raw.strip_edges().to_lower()
	if VALID_DIFFICULTIES.has(normalized):
		return normalized
	return "normal"


static func _parse_bool(raw: Variant, fallback: bool) -> bool:
	if raw is bool:
		return raw as bool
	if raw is int:
		return int(raw) != 0
	if raw is float:
		return not is_zero_approx(float(raw))
	if raw is String:
		var text: String = (raw as String).strip_edges().to_lower()
		if text == "true" or text == "1":
			return true
		if text == "false" or text == "0":
			return false
	return fallback
