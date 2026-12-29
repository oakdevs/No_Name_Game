extends RefCounted
## Shape of a UI skin file (<pack>/ui_skins/<id>.json): required keys, checks and file paths.
## Pure data: turning a skin into fonts and boxes is the job of TacticalUiTheme.

const REQUIRED_PALETTE: PackedStringArray = [
	"ink", "scrim", "panel", "raised", "edge", "text", "text_dim", "text_faint", "text_heading",
	"on_focus", "on_button", "accent", "blue", "red", "green", "blue_field", "red_field",
	"green_field", "on_field", "health_high", "health_mid", "health_low", "xp",
]
const REQUIRED_FONTS: PackedStringArray = ["display", "heading", "regular", "medium", "bold"]
const REQUIRED_STYLES: PackedStringArray = [
	"dialog", "title_menu", "title_briefing", "card", "slim", "popup",
	"band_player", "band_enemy", "band_ally", "well", "tooltip",
	"button", "button_hover", "button_pressed", "button_disabled", "button_focus",
	"row", "row_hover", "row_focus", "row_disabled",
	"selector", "key", "gauge", "gauge_fill", "portrait", "minimap", "scroll", "scroll_grabber",
]
## Boxes with text in them: with a border they need "content", or the text touches it.
const TEXT_STYLES: PackedStringArray = [
	"dialog", "title_menu", "title_briefing", "card", "slim", "objective", "popup",
	"band_player", "band_enemy", "band_ally", "tooltip",
	"button", "button_hover", "button_pressed", "button_disabled", "button_focus",
	"row", "row_hover", "row_focus", "row_disabled", "selector", "key",
]
## Groups that a mod may override entry by entry instead of as a whole.
const MERGED_GROUPS: PackedStringArray = ["palette", "fonts", "styles", "textures", "layout"]
const SHIPPED_TEXTURE_DIR: String = "res://assets/ui/skins"


## Adds incoming on top of base: single palette colours, boxes and so on can be overridden.
static func merge(base: Dictionary, incoming: Dictionary) -> void:
	for key: Variant in incoming.keys():
		var group: String = String(key)
		if MERGED_GROUPS.has(group) and base.get(group) is Dictionary and incoming[key] is Dictionary:
			(base[group] as Dictionary).merge(incoming[key] as Dictionary, true)
		else:
			base[group] = incoming[key]


## Replaces plain file names by full paths. A pack keeps its pictures and fonts in
## <pack>/ui_skins/<id>/; the shipped skins keep theirs in assets/ui/skins/<id>/.
static func resolve_paths(skin: Dictionary, pack_dir: String) -> void:
	var id: String = String(skin.get("id", ""))
	var styles: Dictionary = _dict(skin.get("styles"))
	for slot: Variant in styles.keys():
		_resolve_box(_dict(styles[slot]), id, pack_dir)
	var textures: Dictionary = _dict(skin.get("textures"))
	for key: Variant in textures.keys():
		if textures[key] is String:
			textures[key] = _full_path(textures[key] as String, id, pack_dir)
		else:
			_resolve_box(_dict(textures[key]), id, pack_dir)
	_resolve_box(_dict(_dict(skin.get("layout")).get("screen_border")), id, pack_dir)
	var fonts: Dictionary = _dict(skin.get("fonts"))
	for role: Variant in fonts.keys():
		var face: Dictionary = _dict(fonts[role])
		if face.get("path") is String:
			face["path"] = _full_path(face["path"] as String, id, pack_dir)


## Everything that would make parts of the skin fall back to plain boxes, colours or fonts.
static func problems(skin: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var id: String = String(skin.get("id", ""))
	var palette: Dictionary = _dict(skin.get("palette"))
	for key: String in REQUIRED_PALETTE:
		if not palette.has(key):
			found.append("UI skin '%s' has no palette colour '%s'." % [id, key])
	for key: Variant in palette.keys():
		if not (palette[key] is String) or not Color.html_is_valid(palette[key] as String):
			found.append("UI skin '%s': palette colour '%s' is not a hex colour." % [id, str(key)])
	var fonts: Dictionary = _dict(skin.get("fonts"))
	for role: String in REQUIRED_FONTS:
		if String(_dict(fonts.get(role)).get("path", "")) == "":
			found.append("UI skin '%s' has no '%s' font." % [id, role])
	for role: Variant in fonts.keys():
		_check_file(found, id, "font '%s'" % str(role), _dict(fonts[role]).get("path"))
	var styles: Dictionary = _dict(skin.get("styles"))
	for slot: String in REQUIRED_STYLES:
		var box: Dictionary = _dict(styles.get(slot))
		if not box.has("texture") and not box.has("color"):
			found.append("UI skin '%s' has no box for '%s'." % [id, slot])
		for key: String in ["margins", "expand", "fill_inset", "content"]:
			if box.has(key) and not (box[key] is Array and (box[key] as Array).size() == 4):
				found.append("UI skin '%s': '%s' of '%s' must be [left, top, right, bottom]." % [id, key, slot])
	for slot: String in TEXT_STYLES:
		var box: Dictionary = _dict(styles.get(slot))
		if (box.has("texture") or box.has("border")) and not box.has("content"):
			found.append("UI skin '%s': '%s' has a border but no 'content', so text touches it." % [id, slot])
	for slot: Variant in styles.keys():
		_check_box_files(found, id, "box '%s'" % str(slot), _dict(styles[slot]))
	var textures: Dictionary = _dict(skin.get("textures"))
	for key: Variant in textures.keys():
		if textures[key] is Dictionary:
			_check_box_files(found, id, "texture '%s'" % str(key), textures[key] as Dictionary)
		else:
			_check_file(found, id, "texture '%s'" % str(key), textures[key])
	_check_box_files(found, id, "'screen_border'", _dict(_dict(skin.get("layout")).get("screen_border")))
	return found


## Also true in an exported game, which holds the imported file and its .import instead.
static func has_file(path: String) -> bool:
	return path != "" and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".import"))


static func _check_box_files(found: Array[String], id: String, part: String, box: Dictionary) -> void:
	_check_file(found, id, part, box.get("texture"))
	_check_file(found, id, part, _dict(box.get("fill")).get("texture"))


static func _check_file(found: Array[String], id: String, part: String, path: Variant) -> void:
	if path is String and String(path) != "" and not has_file(String(path)):
		found.append("UI skin '%s': the file of %s is missing: %s" % [id, part, path])


static func _resolve_box(box: Dictionary, id: String, pack_dir: String) -> void:
	if box.get("texture") is String:
		box["texture"] = _full_path(box["texture"] as String, id, pack_dir)
	var fill: Dictionary = _dict(box.get("fill"))
	if fill.get("texture") is String:
		fill["texture"] = _full_path(fill["texture"] as String, id, pack_dir)


static func _full_path(file: String, id: String, pack_dir: String) -> String:
	if file == "" or file.contains("://"):
		return file
	var in_pack: String = "%s/ui_skins/%s/%s" % [pack_dir, id, file]
	if has_file(in_pack):
		return in_pack
	return "%s/%s/%s" % [SHIPPED_TEXTURE_DIR, id, file]


static func _dict(value: Variant) -> Dictionary:
	return value as Dictionary if value is Dictionary else {}
