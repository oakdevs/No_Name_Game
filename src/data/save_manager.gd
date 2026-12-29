class_name SaveManager
extends RefCounted
## Persistence helper for mid-battle Suspend Saves and deterministic Replay logs.
## Pure RefCounted data-layer service with zero scene-tree dependencies.

const SCHEMA_VERSION: int = 1
const DEFAULT_SUSPEND_PATH: String = "user://saves/suspend_save.json"
const DEFAULT_REPLAY_DIR: String = "user://saves/replays"


static func save_suspend(
	snapshot: Dictionary,
	meta: Dictionary = {},
	path: String = DEFAULT_SUSPEND_PATH
) -> Error:
	if path.strip_edges() == "" or snapshot.is_empty():
		return ERR_INVALID_PARAMETER

	var envelope: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"meta": meta.duplicate(true),
		"snapshot": snapshot.duplicate(true),
	}
	return _write_json_file(path, envelope)


static func has_suspend_save(path: String = DEFAULT_SUSPEND_PATH) -> bool:
	if path.strip_edges() == "":
		return false
	return FileAccess.file_exists(path)


static func peek_suspend_meta(path: String = DEFAULT_SUSPEND_PATH) -> Dictionary:
	var read_res: Dictionary = _read_json_dict(path)
	if not bool(read_res.get("ok", false)):
		return {
			"ok": false,
			"error": String(read_res.get("error", "Failed to read suspend save.")),
			"meta": {},
			"saved_at_unix": 0,
		}

	var root: Dictionary = read_res["data"] as Dictionary
	var ver_err: String = _validate_schema_version(root)
	if ver_err != "":
		return {
			"ok": false,
			"error": ver_err,
			"meta": {},
			"saved_at_unix": 0,
		}

	var raw_snap: Variant = root.get("snapshot", null)
	if not (raw_snap is Dictionary) or (raw_snap as Dictionary).is_empty():
		return {
			"ok": false,
			"error": "Suspend save is missing a valid non-empty snapshot.",
			"meta": {},
			"saved_at_unix": 0,
		}

	var raw_meta: Variant = root.get("meta", {})
	if not (raw_meta is Dictionary):
		return {
			"ok": false,
			"error": "Suspend save 'meta' field must be a JSON object.",
			"meta": {},
			"saved_at_unix": 0,
		}

	var raw_time: Variant = root.get("saved_at_unix", 0)
	var saved_at_unix: int = int(raw_time) if (raw_time is int or raw_time is float) else 0

	return {
		"ok": true,
		"error": "",
		"meta": (raw_meta as Dictionary).duplicate(true),
		"saved_at_unix": saved_at_unix,
	}


static func load_suspend(path: String = DEFAULT_SUSPEND_PATH) -> Dictionary:
	var read_res: Dictionary = _read_json_dict(path)
	if not bool(read_res.get("ok", false)):
		return {
			"ok": false,
			"error": String(read_res.get("error", "Failed to load suspend save.")),
			"meta": {},
			"snapshot": {},
		}

	var root: Dictionary = read_res["data"] as Dictionary
	var ver_err: String = _validate_schema_version(root)
	if ver_err != "":
		return {
			"ok": false,
			"error": ver_err,
			"meta": {},
			"snapshot": {},
		}

	var raw_snap: Variant = root.get("snapshot", null)
	if not (raw_snap is Dictionary) or (raw_snap as Dictionary).is_empty():
		return {
			"ok": false,
			"error": "Suspend save is missing a valid non-empty snapshot.",
			"meta": {},
			"snapshot": {},
		}
	var snap_err: String = _validate_snapshot_structure(raw_snap as Dictionary)
	if snap_err != "":
		return {
			"ok": false,
			"error": snap_err,
			"meta": {},
			"snapshot": {},
		}

	var raw_meta: Variant = root.get("meta", {})
	if not (raw_meta is Dictionary):
		return {
			"ok": false,
			"error": "Suspend save 'meta' field must be a JSON object.",
			"meta": {},
			"snapshot": {},
		}

	return {
		"ok": true,
		"error": "",
		"meta": (raw_meta as Dictionary).duplicate(true),
		"snapshot": (raw_snap as Dictionary).duplicate(true),
	}


static func delete_suspend_save(path: String = DEFAULT_SUSPEND_PATH) -> Error:
	if path.strip_edges() == "":
		return ERR_INVALID_PARAMETER
	if not FileAccess.file_exists(path):
		return OK
	var abs_path: String = ProjectSettings.globalize_path(path)
	return DirAccess.remove_absolute(abs_path)


static func save_replay(
	map_id: String,
	rng_seed: int,
	command_log: Array[Dictionary],
	path: String,
	meta: Dictionary = {}
) -> Error:
	if map_id.strip_edges() == "" or path.strip_edges() == "":
		return ERR_INVALID_PARAMETER

	var copied_commands: Array[Dictionary] = []
	for entry: Dictionary in command_log:
		copied_commands.append(entry.duplicate(true))

	var envelope: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"map_id": map_id,
		"rng_seed": rng_seed,
		"rng_seed_str": str(rng_seed),
		"commands": copied_commands,
		"meta": meta.duplicate(true),
	}
	return _write_json_file(path, envelope)


static func load_replay(path: String) -> Dictionary:
	var read_res: Dictionary = _read_json_dict(path)
	if not bool(read_res.get("ok", false)):
		return _replay_error(String(read_res.get("error", "Failed to load replay.")))

	var root: Dictionary = read_res["data"] as Dictionary
	var ver_err: String = _validate_schema_version(root)
	if ver_err != "":
		return _replay_error(ver_err)

	var raw_map_id: Variant = root.get("map_id", "")
	if not (raw_map_id is String) or String(raw_map_id).strip_edges() == "":
		return _replay_error("Replay is missing required non-empty 'map_id'.")
	var map_id: String = String(raw_map_id)

	var rng_seed: int = 0
	var has_valid_seed: bool = false
	if root.has("rng_seed_str"):
		var seed_str_val: Variant = root["rng_seed_str"]
		if seed_str_val is String and String(seed_str_val).is_valid_int():
			rng_seed = String(seed_str_val).to_int()
			has_valid_seed = true
	if not has_valid_seed and root.has("rng_seed"):
		var raw_seed: Variant = root["rng_seed"]
		if raw_seed is int or raw_seed is float:
			rng_seed = int(raw_seed)
			has_valid_seed = true
	if not has_valid_seed:
		return _replay_error("Replay is missing valid 'rng_seed'.")

	var raw_commands: Variant = root.get("commands", null)
	if not (raw_commands is Array):
		return _replay_error("Replay is missing required 'commands' array.")

	var commands: Array[Dictionary] = []
	var src_commands: Array = raw_commands as Array
	for i: int in range(src_commands.size()):
		var entry: Variant = src_commands[i]
		if not (entry is Dictionary):
			return _replay_error("Replay command at index %d is not a JSON object." % i)
		commands.append((entry as Dictionary).duplicate(true))

	var replay_meta: Dictionary = {}
	var raw_meta: Variant = root.get("meta", {})
	if raw_meta is Dictionary:
		replay_meta = (raw_meta as Dictionary).duplicate(true)

	var saved_at_unix: int = 0
	var raw_saved_at: Variant = root.get("saved_at_unix", 0)
	if raw_saved_at is int or raw_saved_at is float:
		saved_at_unix = int(raw_saved_at)
	elif raw_saved_at is String and (raw_saved_at as String).strip_edges().is_valid_int():
		saved_at_unix = (raw_saved_at as String).strip_edges().to_int()

	return {
		"ok": true,
		"error": "",
		"map_id": map_id,
		"rng_seed": rng_seed,
		"commands": commands,
		"meta": replay_meta,
		"saved_at_unix": saved_at_unix,
	}


static func build_replay_path(
	map_id: String,
	timestamp_unix: int = -1,
	dir_path: String = DEFAULT_REPLAY_DIR
) -> String:
	var lowered: String = map_id.to_lower()
	var safe_map: String = ""
	for i: int in range(lowered.length()):
		var ch: String = lowered.substr(i, 1)
		if ch == "_" or ch == "-" or (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			safe_map += ch
	if safe_map == "":
		safe_map = "battle"

	var ts: int = timestamp_unix
	if ts < 0:
		ts = int(Time.get_unix_time_from_system())

	var dir_trimmed: String = dir_path.strip_edges()
	while dir_trimmed.length() > 1 and dir_trimmed.ends_with("/") and not dir_trimmed.ends_with("://"):
		dir_trimmed = dir_trimmed.substr(0, dir_trimmed.length() - 1)
	if dir_trimmed == "":
		dir_trimmed = DEFAULT_REPLAY_DIR
	return "%s/replay_%s_%d.json" % [dir_trimmed, safe_map, ts]


static func list_replays(dir_path: String = DEFAULT_REPLAY_DIR) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return entries

	var base_dir: String = dir_path.strip_edges()
	while base_dir.length() > 1 and base_dir.ends_with("/") and not base_dir.ends_with("://"):
		base_dir = base_dir.substr(0, base_dir.length() - 1)

	var filenames: Array[String] = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			filenames.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	filenames.sort()

	for file_name: String in filenames:
		var full_path: String = base_dir + ("/" if not base_dir.ends_with("/") else "") + file_name
		var loaded: Dictionary = load_replay(full_path)
		if not bool(loaded.get("ok", false)):
			continue
		var loaded_commands: Array = loaded.get("commands", []) as Array
		var loaded_meta: Dictionary = {}
		var raw_loaded_meta: Variant = loaded.get("meta", {})
		if raw_loaded_meta is Dictionary:
			loaded_meta = (raw_loaded_meta as Dictionary).duplicate(true)
		entries.append({
			"path": full_path,
			"filename": file_name,
			"map_id": String(loaded.get("map_id", "")),
			"rng_seed": int(loaded.get("rng_seed", 0)),
			"command_count": loaded_commands.size(),
			"saved_at_unix": int(loaded.get("saved_at_unix", 0)),
			"meta": loaded_meta,
		})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_time: int = int(a.get("saved_at_unix", 0))
		var b_time: int = int(b.get("saved_at_unix", 0))
		if a_time != b_time:
			return a_time > b_time
		return String(a.get("filename", "")) < String(b.get("filename", ""))
	)
	return entries


static func delete_replay(path: String) -> Error:
	if path.strip_edges() == "":
		return ERR_INVALID_PARAMETER
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _replay_error(msg: String) -> Dictionary:
	var empty_commands: Array[Dictionary] = []
	return {
		"ok": false,
		"error": msg,
		"map_id": "",
		"rng_seed": 0,
		"commands": empty_commands,
		"meta": {},
		"saved_at_unix": 0,
	}


static func _ensure_parent_dir(path: String) -> Error:
	var base_dir: String = path.get_base_dir()
	if base_dir == "":
		return OK
	var abs_dir: String = ProjectSettings.globalize_path(base_dir)
	var err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	if err == ERR_ALREADY_EXISTS:
		return OK
	return err


static func _write_json_file(path: String, data: Dictionary) -> Error:
	var dir_err: Error = _ensure_parent_dir(path)
	if dir_err != OK:
		return dir_err

	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	var text: String = JSON.stringify(data, "  ")
	var wrote: bool = file.store_string(text)
	file.close()
	if not wrote:
		return ERR_FILE_CANT_WRITE
	return OK


static func _read_json_dict(path: String) -> Dictionary:
	if path.strip_edges() == "":
		return { "ok": false, "error": "Save path is empty.", "data": {} }
	if not FileAccess.file_exists(path):
		return { "ok": false, "error": "Save file not found: %s" % path, "data": {} }

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {
			"ok": false,
			"error": "Failed to open save file '%s' (error %d)." % [path, FileAccess.get_open_error()],
			"data": {},
		}
	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(text)
	if parse_err != OK:
		return {
			"ok": false,
			"error": "JSON parse error in '%s' at line %d: %s" % [
				path, json.get_error_line(), json.get_error_message()
			],
			"data": {},
		}

	if not (json.data is Dictionary):
		return {
			"ok": false,
			"error": "Save file '%s' root must be a JSON object." % path,
			"data": {},
		}

	return { "ok": true, "error": "", "data": json.data as Dictionary }


static func is_valid_snapshot(snap: Dictionary) -> bool:
	return _validate_snapshot_structure(snap) == ""


static func _validate_snapshot_structure(snap: Dictionary) -> String:
	var map_id: String = String(snap.get("map_id", "")).strip_edges()
	if map_id == "":
		return "Suspend save snapshot is missing a valid 'map_id'."
	if not (snap.get("units", null) is Dictionary):
		return "Suspend save snapshot is missing 'units' dictionary."
	if not (snap.get("scheduler", null) is Dictionary):
		return "Suspend save snapshot is missing 'scheduler' dictionary."
	if not (snap.get("rng", null) is Dictionary):
		return "Suspend save snapshot is missing 'rng' dictionary."
	return ""


static func _validate_schema_version(root: Dictionary) -> String:
	if not root.has("schema_version"):
		return "Missing required 'schema_version'."
	var raw_ver: Variant = root["schema_version"]
	if raw_ver is float:
		var fv: float = raw_ver as float
		if fv != floor(fv):
			return "Invalid non-integer 'schema_version' (%s)." % str(raw_ver)
	elif not (raw_ver is int):
		return "Invalid 'schema_version' type."
	var version: int = int(raw_ver)
	if version != SCHEMA_VERSION:
		return "Unsupported schema_version %d (expected %d)." % [version, SCHEMA_VERSION]
	return ""
