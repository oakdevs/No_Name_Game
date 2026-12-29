class_name ModExtensionLoader
extends RefCounted
## Opt-in loader for external GDScript mod hooks declared in manifest.script_hooks.
## Disabled by default for safety; validates paths and base types before loading.

const ALLOWED_CATEGORIES: PackedStringArray = [
	"turn_schedulers",
	"combat_presenters",
	"ai_profiles",
]

var enabled: bool = false
var _last_error: String = ""


func set_enabled(value: bool) -> void:
	enabled = value


func is_enabled() -> bool:
	return enabled


func get_last_error() -> String:
	return _last_error


func collect_hook_paths(manifests: Array[ManifestDef], category: String) -> Dictionary:
	var resolved: Dictionary = {}
	if not ALLOWED_CATEGORIES.has(category):
		return resolved

	for manifest: ManifestDef in manifests:
		var cat_hooks: Variant = manifest.script_hooks.get(category, {})
		if cat_hooks is Dictionary:
			for hook_key: Variant in (cat_hooks as Dictionary).keys():
				var hook_id: String = String(hook_key)
				var raw_path: String = String((cat_hooks as Dictionary)[hook_key])
				if hook_id != "" and raw_path != "":
					var safe_path: String = _resolve_script_path(manifest.pack_dir, raw_path)
					if safe_path != "":
						resolved[hook_id] = safe_path
					else:
						resolved.erase(hook_id)
	return resolved


func load_hook_script(
	manifests: Array[ManifestDef],
	category: String,
	hook_id: String,
	expected_base: String = "RefCounted"
) -> Dictionary:
	if not enabled:
		return {
			"ok": false,
			"script": null,
			"error": "External script hooks are disabled (opt-in required).",
		}

	if not ALLOWED_CATEGORIES.has(category):
		return {
			"ok": false,
			"script": null,
			"error": "Unsupported script hook category '%s'." % category,
		}

	var found_hook: bool = false
	var matched_pack_dir: String = ""
	var matched_raw_path: String = ""
	for manifest: ManifestDef in manifests:
		var cat_hooks: Variant = manifest.script_hooks.get(category, {})
		if cat_hooks is Dictionary and (cat_hooks as Dictionary).has(hook_id):
			var raw_path: String = String((cat_hooks as Dictionary)[hook_id])
			if raw_path != "":
				found_hook = true
				matched_pack_dir = manifest.pack_dir
				matched_raw_path = raw_path

	if not found_hook:
		return {
			"ok": false,
			"script": null,
			"error": "Hook '%s' not found in category '%s'." % [hook_id, category],
		}

	var script_path: String = _resolve_script_path(matched_pack_dir, matched_raw_path)
	if script_path == "":
		var err_msg: String = _last_error if _last_error != "" else (
			"Rejected unsafe script path '%s' for hook '%s'." % [matched_raw_path, hook_id]
		)
		return {
			"ok": false,
			"script": null,
			"error": err_msg,
		}
	return load_script_from_path(script_path, expected_base)


func load_script_from_path(script_path: String, expected_base: String = "RefCounted") -> Dictionary:
	if not enabled:
		return {
			"ok": false,
			"script": null,
			"error": "External script hooks are disabled (opt-in required).",
		}

	var normalized: String = script_path.strip_edges().replace("\\", "/")
	if normalized == "":
		return {
			"ok": false,
			"script": null,
			"error": "Mod hook script path cannot be empty.",
		}

	if _has_traversal_segment(normalized):
		return {
			"ok": false,
			"script": null,
			"error": "Rejected mod hook script '%s': parent directory traversal ('..') is not allowed." % script_path,
		}

	if not normalized.begins_with("res://") and not normalized.begins_with("user://"):
		return {
			"ok": false,
			"script": null,
			"error": "Rejected mod hook script '%s': absolute OS filesystem paths and external schemes are not allowed." % script_path,
		}

	if not normalized.ends_with(".gd"):
		return {
			"ok": false,
			"script": null,
			"error": "Mod hook script '%s' must be a .gd file." % script_path,
		}

	if not FileAccess.file_exists(normalized):
		return {
			"ok": false,
			"script": null,
			"error": "Mod hook script does not exist: '%s'." % script_path,
		}

	var res: Resource = ResourceLoader.load(normalized)
	if res == null or not (res is GDScript):
		return {
			"ok": false,
			"script": null,
			"error": "Failed to load GDScript from '%s'." % script_path,
		}

	var gd_script: GDScript = res as GDScript
	if expected_base != "" and not _script_inherits(gd_script, expected_base):
		return {
			"ok": false,
			"script": null,
			"error": "Mod hook script '%s' does not extend expected base '%s'." % [
				script_path, expected_base
			],
		}

	return {
		"ok": true,
		"script": gd_script,
		"error": "",
	}


func instantiate_hook(
	manifests: Array[ManifestDef],
	category: String,
	hook_id: String,
	expected_base: String = "RefCounted"
) -> Dictionary:
	var loaded: Dictionary = load_hook_script(manifests, category, hook_id, expected_base)
	if not bool(loaded.get("ok", false)):
		return {
			"ok": false,
			"instance": null,
			"error": String(loaded.get("error", "Unknown error.")),
		}

	var gd_script: GDScript = loaded["script"] as GDScript
	var instance: Variant = gd_script.new()
	if instance == null:
		return {
			"ok": false,
			"instance": null,
			"error": "Failed to instantiate hook '%s'." % hook_id,
		}

	return {
		"ok": true,
		"instance": instance,
		"error": "",
	}


func _resolve_script_path(pack_dir: String, raw_path: String) -> String:
	_last_error = ""

	var base_raw: String = pack_dir.strip_edges().replace("\\", "/")
	if base_raw == "" or _has_traversal_segment(base_raw):
		_last_error = "Rejected mod hook script '%s': invalid pack directory '%s'." % [raw_path, pack_dir]
		return ""
	if not base_raw.begins_with("res://") and not base_raw.begins_with("user://"):
		_last_error = "Rejected mod hook script '%s': pack directory '%s' must use res:// or user://." % [raw_path, pack_dir]
		return ""
	var base: String = _normalize_virtual_path(base_raw)
	if base == "res://" or base == "user://":
		_last_error = "Rejected mod hook script '%s': pack directory '%s' cannot be a virtual root." % [raw_path, pack_dir]
		return ""

	var trimmed: String = raw_path.strip_edges().replace("\\", "/")
	if trimmed == "":
		_last_error = "Rejected mod hook script: path cannot be empty."
		return ""

	if _has_traversal_segment(trimmed):
		_last_error = "Rejected mod hook script '%s': parent directory traversal ('..') is not allowed." % raw_path
		return ""

	if trimmed.begins_with("/"):
		_last_error = "Rejected mod hook script '%s': absolute OS filesystem paths are not allowed." % raw_path
		return ""

	if trimmed.begins_with("res://") or trimmed.begins_with("user://"):
		var normalized_virtual: String = _normalize_virtual_path(trimmed)
		if not normalized_virtual.begins_with(base + "/"):
			_last_error = "Rejected mod hook script '%s': path escapes pack directory '%s'." % [raw_path, base]
			return ""
		return normalized_virtual

	if trimmed.contains("://") or _is_windows_absolute_path(trimmed):
		_last_error = "Rejected mod hook script '%s': absolute OS filesystem paths and external schemes are not allowed." % raw_path
		return ""

	var rel_segments: PackedStringArray = []
	for seg: String in trimmed.split("/"):
		if seg == "" or seg == ".":
			continue
		rel_segments.append(seg)
	if rel_segments.is_empty():
		_last_error = "Rejected mod hook script '%s': empty relative path." % raw_path
		return ""

	var resolved: String = base + "/" + "/".join(rel_segments)
	if not resolved.begins_with(base + "/"):
		_last_error = "Rejected mod hook script '%s': path escapes pack directory '%s'." % [raw_path, base]
		return ""
	return resolved


func _has_traversal_segment(path: String) -> bool:
	var normalized: String = path.replace("\\", "/")
	var body: String = normalized
	if normalized.begins_with("res://"):
		body = normalized.substr(6)
	elif normalized.begins_with("user://"):
		body = normalized.substr(7)
	for seg: String in body.split("/"):
		if seg == "..":
			return true
	return false


func _normalize_virtual_path(path: String) -> String:
	var normalized: String = path.strip_edges().replace("\\", "/")
	var scheme: String = ""
	if normalized.begins_with("res://"):
		scheme = "res://"
	elif normalized.begins_with("user://"):
		scheme = "user://"
	else:
		return normalized

	var rest: String = normalized.substr(scheme.length())
	var clean_segments: PackedStringArray = []
	for seg: String in rest.split("/"):
		if seg == "" or seg == ".":
			continue
		clean_segments.append(seg)
	return scheme + "/".join(clean_segments)


func _is_windows_absolute_path(path: String) -> bool:
	return path.length() >= 2 and path[1] == ":"


func _script_inherits(script: GDScript, expected_base: String) -> bool:
	var inst_base: String = script.get_instance_base_type()
	if inst_base == expected_base or ClassDB.is_parent_class(inst_base, expected_base):
		return true

	var cursor: Script = script
	while cursor != null:
		if String(cursor.get_global_name()) == expected_base:
			return true
		cursor = cursor.get_base_script()
	return false
