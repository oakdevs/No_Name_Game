class_name ProgressManager
extends RefCounted
## Pure RefCounted persistence for per-map clear records (user://progress.json).

const SafeFile := preload("res://src/data/safe_file.gd")
const DEFAULT_PROGRESS_PATH: String = "user://progress.json"
const SCHEMA_VERSION: int = 1
const RANK_ORDER: PackedStringArray = ["S", "A", "B", "C"]
const VALID_DIFFICULTIES: PackedStringArray = ["story", "normal", "trial"]

var maps: Dictionary = {}
var _seen_cutscenes: Array[String] = []
var _unreadable_path: String = ""


func load_from_disk(path: String = DEFAULT_PROGRESS_PATH) -> bool:
	var trimmed: String = path.strip_edges()
	SafeFile.recover(trimmed)
	_unreadable_path = ""
	if trimmed == "" or not FileAccess.file_exists(trimmed):
		reset()
		return false

	_unreadable_path = trimmed
	var file: FileAccess = FileAccess.open(trimmed, FileAccess.READ)
	if file == null:
		reset()
		return false
	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		reset()
		return false

	var root: Dictionary = json.data as Dictionary
	if not _is_valid_envelope(root):
		reset()
		return false

	_unreadable_path = ""
	_merge_maps_from_root(root)
	_apply_seen_cutscenes_from_root(root)
	return true


func save_to_disk(path: String = DEFAULT_PROGRESS_PATH) -> bool:
	var trimmed: String = path.strip_edges()
	if trimmed == "":
		return false

	var parent_dir: String = trimmed.get_base_dir()
	if parent_dir != "" and parent_dir != "user://" and parent_dir != "res://":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))

	# Keep a file the last load could not read before anything replaces it.
	if _unreadable_path == trimmed:
		if SafeFile.backup(trimmed) != OK:
			return false
		_unreadable_path = ""
	return SafeFile.write_text(trimmed, JSON.stringify(serialize(), "  ")) == OK


func record_result(
	map_id: String,
	victory: bool,
	turns: int,
	rank: String,
	difficulty: String,
	badges: Array = []
) -> Dictionary:
	var safe_id: String = map_id.strip_edges()
	if safe_id == "":
		return {}

	var safe_turns: int = maxi(0, turns)
	var safe_rank: String = _normalize_rank(rank)
	var safe_difficulty: String = _normalize_difficulty(difficulty)

	var record: Dictionary = _empty_record()
	if maps.has(safe_id) and maps[safe_id] is Dictionary:
		record = _normalize_record(maps[safe_id] as Dictionary)

	if victory:
		record["cleared"] = true
		record["clears"] = int(record.get("clears", 0)) + 1
		record["victories"] = int(record.get("victories", 0)) + 1

		var best_turns: int = int(record.get("best_turns", 0))
		if best_turns == 0 or safe_turns < best_turns:
			record["best_turns"] = safe_turns

		var current_rank: String = String(record.get("best_rank", ""))
		if current_rank == "" or _rank_index(safe_rank) < _rank_index(current_rank):
			record["best_rank"] = safe_rank

		var current_difficulty: String = String(record.get("best_difficulty", ""))
		if (
			current_difficulty == ""
			or _difficulty_tier(safe_difficulty) >= _difficulty_tier(current_difficulty)
		):
			record["best_difficulty"] = safe_difficulty

		# Per-difficulty ladder update.
		var raw_by_diff: Variant = record.get("by_difficulty", null)
		var by_diff: Dictionary = _empty_by_difficulty()
		if raw_by_diff is Dictionary:
			by_diff = raw_by_diff as Dictionary
		var raw_diff_rec: Variant = by_diff.get(safe_difficulty, {})
		var diff_rec: Dictionary = _normalize_difficulty_record(
			raw_diff_rec if raw_diff_rec is Dictionary else {}
		)
		diff_rec["cleared"] = true
		diff_rec["clears"] = int(diff_rec.get("clears", 0)) + 1
		var diff_best_turns: int = int(diff_rec.get("best_turns", 0))
		if diff_best_turns == 0 or safe_turns < diff_best_turns:
			diff_rec["best_turns"] = safe_turns
		var diff_best_rank: String = String(diff_rec.get("best_rank", ""))
		if diff_best_rank == "" or _rank_index(safe_rank) < _rank_index(diff_best_rank):
			diff_rec["best_rank"] = safe_rank
		by_diff[safe_difficulty] = diff_rec
		record["by_difficulty"] = by_diff

		# Sorted unique union of earned challenge badges across victories.
		var existing_badges: Variant = record.get("badges", [])
		var merged_badges: Array = []
		if existing_badges is Array:
			for badge: Variant in (existing_badges as Array):
				merged_badges.append(badge)
		for raw_badge: Variant in badges:
			if raw_badge is String:
				merged_badges.append(raw_badge)
		record["badges"] = _normalize_badges(merged_badges)

	record["last_played_turns"] = safe_turns
	record["last_rank"] = safe_rank
	maps[safe_id] = record
	return record.duplicate(true)


func get_map_record(map_id: String) -> Dictionary:
	var key: String = map_id.strip_edges()
	if key == "" or not maps.has(key):
		return {}
	var raw_record: Variant = maps[key]
	if not (raw_record is Dictionary):
		return {}
	return (raw_record as Dictionary).duplicate(true)


func has_cleared(map_id: String) -> bool:
	var key: String = map_id.strip_edges()
	if key == "" or not maps.has(key):
		return false
	var raw_record: Variant = maps[key]
	if not (raw_record is Dictionary):
		return false
	return bool((raw_record as Dictionary).get("cleared", false))


func list_cleared_maps() -> PackedStringArray:
	var cleared: PackedStringArray = PackedStringArray()
	for key: Variant in maps.keys():
		var map_id: String = String(key)
		if map_id == "":
			continue
		var raw_record: Variant = maps[key]
		if raw_record is Dictionary and bool((raw_record as Dictionary).get("cleared", false)):
			cleared.append(map_id)
	cleared.sort()
	return cleared


func get_difficulty_record(map_id: String, difficulty: String) -> Dictionary:
	var key: String = map_id.strip_edges()
	if key == "" or not maps.has(key):
		return {}
	var raw_record: Variant = maps[key]
	if not (raw_record is Dictionary):
		return {}
	var record: Dictionary = _normalize_record(raw_record as Dictionary)
	var safe_difficulty: String = _normalize_difficulty(difficulty)
	var raw_by_diff: Variant = record.get("by_difficulty", null)
	if not (raw_by_diff is Dictionary):
		return {}
	var by_diff: Dictionary = raw_by_diff as Dictionary
	if not by_diff.has(safe_difficulty):
		return {}
	var raw_diff_record: Variant = by_diff[safe_difficulty]
	if not (raw_diff_record is Dictionary):
		return {}
	return (raw_diff_record as Dictionary).duplicate(true)


func get_map_badges(map_id: String) -> Array[String]:
	var badges: Array[String] = []
	var key: String = map_id.strip_edges()
	if key == "" or not maps.has(key):
		return badges
	var raw_record: Variant = maps[key]
	if not (raw_record is Dictionary):
		return badges
	var record: Dictionary = _normalize_record(raw_record as Dictionary)
	var raw_badges: Variant = record.get("badges", [])
	if raw_badges is Array:
		for badge: Variant in (raw_badges as Array):
			if badge is String:
				badges.append(badge as String)
	badges.sort()
	return badges


func mark_cutscene_seen(cutscene_key: String) -> void:
	var key: String = cutscene_key.strip_edges()
	if key == "":
		return
	if not _seen_cutscenes.has(key):
		_seen_cutscenes.append(key)
		_seen_cutscenes.sort()


func has_seen_cutscene(cutscene_key: String) -> bool:
	var key: String = cutscene_key.strip_edges()
	if key == "":
		return false
	return _seen_cutscenes.has(key)


func list_seen_cutscenes() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for key: String in _seen_cutscenes:
		result.append(key)
	result.sort()
	return result


func reset() -> void:
	maps.clear()
	_seen_cutscenes.clear()


func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"maps": maps.duplicate(true),
		"seen_cutscenes": _seen_cutscenes.duplicate(),
	}


func deserialize(data: Dictionary) -> void:
	reset()
	if not _is_valid_envelope(data):
		return
	_merge_maps_from_root(data)
	_apply_seen_cutscenes_from_root(data)


static func compute_rank(turns: int, friendly_deaths: int) -> String:
	if friendly_deaths == 0 and turns <= 7:
		return "S"
	if friendly_deaths == 0 or turns <= 10:
		return "A"
	if friendly_deaths <= 1 or turns <= 15:
		return "B"
	return "C"


static func compute_challenge_badges(
	victory: bool,
	turns: int,
	friendly_deaths: int,
	used_rollback: bool,
	difficulty: String
) -> Array[String]:
	var badges: Array[String] = []
	if not victory:
		return badges
	if not used_rollback:
		badges.append("no_rollback")
	if friendly_deaths == 0:
		badges.append("no_casualties")
	if turns <= 7:
		badges.append("speed_clear")
	if difficulty.strip_edges().to_lower() == "trial":
		badges.append("trial_clear")
	return badges


static func _is_valid_envelope(root: Dictionary) -> bool:
	var raw_version: Variant = root.get("schema_version", null)
	if raw_version is int:
		if int(raw_version) != SCHEMA_VERSION:
			return false
	elif raw_version is float:
		if not is_equal_approx(float(raw_version), float(SCHEMA_VERSION)):
			return false
	else:
		return false
	var raw_maps: Variant = root.get("maps", null)
	return raw_maps is Dictionary


func _merge_maps_from_root(root: Dictionary) -> void:
	var raw_maps: Variant = root.get("maps", null)
	if not (raw_maps is Dictionary):
		return
	var maps_dict: Dictionary = raw_maps as Dictionary
	for key: Variant in maps_dict.keys():
		var map_id: String = String(key).strip_edges()
		if map_id == "":
			continue
		var raw_record: Variant = maps_dict[key]
		if not (raw_record is Dictionary):
			continue
		var record_dict: Dictionary = raw_record as Dictionary
		if record_dict.is_empty():
			continue
		maps[map_id] = _normalize_record(record_dict)


func _apply_seen_cutscenes_from_root(root: Dictionary) -> void:
	_seen_cutscenes.clear()
	var raw_seen: Variant = root.get("seen_cutscenes", [])
	var collected: Array[String] = []
	if raw_seen is Array:
		for entry: Variant in (raw_seen as Array):
			if entry is String:
				var key: String = (entry as String).strip_edges()
				if key != "" and not collected.has(key):
					collected.append(key)
	elif raw_seen is PackedStringArray:
		for entry: String in (raw_seen as PackedStringArray):
			var key: String = entry.strip_edges()
			if key != "" and not collected.has(key):
				collected.append(key)
	collected.sort()
	_seen_cutscenes = collected


static func _empty_record() -> Dictionary:
	var badges: Array[String] = []
	return {
		"cleared": false,
		"clears": 0,
		"victories": 0,
		"best_turns": 0,
		"best_rank": "",
		"best_difficulty": "",
		"last_played_turns": 0,
		"last_rank": "",
		"by_difficulty": _empty_by_difficulty(),
		"badges": badges,
	}


static func _empty_difficulty_record() -> Dictionary:
	return {
		"cleared": false,
		"clears": 0,
		"best_turns": 0,
		"best_rank": "",
	}


static func _empty_by_difficulty() -> Dictionary:
	var by_diff: Dictionary = {}
	for i: int in range(VALID_DIFFICULTIES.size()):
		var diff_key: String = VALID_DIFFICULTIES[i]
		by_diff[diff_key] = _empty_difficulty_record()
	return by_diff


static func _normalize_difficulty_record(raw: Dictionary) -> Dictionary:
	var clears: int = _safe_nonneg_int(raw.get("clears", 0), 0)
	var cleared_default: bool = clears > 0
	var cleared: bool = _parse_bool(raw.get("cleared", cleared_default), cleared_default)
	var best_turns: int = _safe_nonneg_int(raw.get("best_turns", 0), 0)
	var best_rank: String = _normalize_rank_optional(raw.get("best_rank", ""))
	return {
		"cleared": cleared,
		"clears": clears,
		"best_turns": best_turns,
		"best_rank": best_rank,
	}


static func _normalize_badges(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	var seen: Dictionary = {}
	if raw is Array:
		for entry: Variant in (raw as Array):
			if entry is String:
				var badge: String = (entry as String).strip_edges()
				if badge != "" and not seen.has(badge):
					seen[badge] = true
					result.append(badge)
	elif raw is PackedStringArray:
		for entry: String in (raw as PackedStringArray):
			var badge: String = entry.strip_edges()
			if badge != "" and not seen.has(badge):
				seen[badge] = true
				result.append(badge)
	result.sort()
	return result


static func _normalize_record(raw: Dictionary) -> Dictionary:
	var clears: int = _safe_nonneg_int(raw.get("clears", 0), 0)
	var victories: int = _safe_nonneg_int(raw.get("victories", 0), 0)
	var cleared_default: bool = clears > 0 or victories > 0
	var cleared: bool = _parse_bool(raw.get("cleared", cleared_default), cleared_default)
	var best_turns: int = _safe_nonneg_int(raw.get("best_turns", 0), 0)
	var best_rank: String = _normalize_rank_optional(raw.get("best_rank", ""))
	var best_difficulty: String = ""
	var raw_best_diff: Variant = raw.get("best_difficulty", "")
	if raw_best_diff is String:
		best_difficulty = (raw_best_diff as String).strip_edges().to_lower()
	var last_played_turns: int = _safe_nonneg_int(raw.get("last_played_turns", 0), 0)
	var last_rank: String = _normalize_rank_optional(raw.get("last_rank", ""))

	var by_diff: Dictionary = _empty_by_difficulty()
	var has_valid_by_diff: bool = false
	var raw_by_diff: Variant = raw.get("by_difficulty", null)
	if raw_by_diff is Dictionary:
		var raw_by_diff_dict: Dictionary = raw_by_diff as Dictionary
		for i: int in range(VALID_DIFFICULTIES.size()):
			var diff_key: String = VALID_DIFFICULTIES[i]
			if raw_by_diff_dict.has(diff_key) and raw_by_diff_dict[diff_key] is Dictionary:
				by_diff[diff_key] = _normalize_difficulty_record(
					raw_by_diff_dict[diff_key] as Dictionary
				)
				has_valid_by_diff = true
	if not has_valid_by_diff and cleared and VALID_DIFFICULTIES.has(best_difficulty):
		var legacy_diff: Dictionary = _empty_difficulty_record()
		legacy_diff["cleared"] = true
		legacy_diff["clears"] = maxi(1, clears)
		legacy_diff["best_turns"] = best_turns
		legacy_diff["best_rank"] = best_rank
		by_diff[best_difficulty] = legacy_diff

	var badges: Array[String] = _normalize_badges(raw.get("badges", []))
	return {
		"cleared": cleared,
		"clears": clears,
		"victories": victories,
		"best_turns": best_turns,
		"best_rank": best_rank,
		"best_difficulty": best_difficulty,
		"last_played_turns": last_played_turns,
		"last_rank": last_rank,
		"by_difficulty": by_diff,
		"badges": badges,
	}


static func _safe_nonneg_int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		return maxi(0, int(value))
	return fallback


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


static func _normalize_rank(rank: String) -> String:
	var normalized: String = rank.strip_edges().to_upper()
	if RANK_ORDER.has(normalized):
		return normalized
	return "C"


static func _normalize_rank_optional(value: Variant) -> String:
	if value is String:
		var normalized: String = (value as String).strip_edges().to_upper()
		if RANK_ORDER.has(normalized):
			return normalized
	return ""


static func _rank_index(rank: String) -> int:
	return RANK_ORDER.find(rank.strip_edges().to_upper())


static func _normalize_difficulty(difficulty: String) -> String:
	var normalized: String = difficulty.strip_edges().to_lower()
	if VALID_DIFFICULTIES.has(normalized):
		return normalized
	return "normal"


static func _difficulty_tier(difficulty: String) -> int:
	match difficulty.strip_edges().to_lower():
		"story":
			return 0
		"normal":
			return 1
		"trial":
			return 2
		_:
			return -1
