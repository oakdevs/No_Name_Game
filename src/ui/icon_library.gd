class_name IconLibrary
extends RefCounted
## Cached loader for 32x32 tactical RPG pixel-art item, category, and HUD badge icons.
## Resolves textures from res://assets/icons/ via ResourceLoader when imported,
## with a seamless ImageTexture fallback for headless/unimported runs.

const ICON_DIR: String = "res://assets/icons"
const ICON_PREFIX: String = "icon_"
const ICON_EXT: String = ".png"

## Cache mapping res_path (String) -> Texture2D (or null when probed and missing).
static var _texture_cache: Dictionary = {}


## Resolves the best 32x32 Texture2D for an ItemDef:
## 1) res://assets/icons/icon_<item_def.id>.png
## 2) res://assets/icons/icon_cat_<item_def.weapon_category>.png (for weapons)
## 3) res://assets/icons/icon_cat_<item_def.item_type>.png (e.g. accessory / consumable)
static func get_item_icon(item_def: ItemDef) -> Texture2D:
	if item_def == null:
		return null

	var item_id: String = _normalize_id(item_def.id)
	if not item_id.is_empty():
		var direct: Texture2D = _load_icon_path(_icon_path(item_id))
		if direct != null:
			return direct

	var weapon_cat: String = _normalize_id(item_def.weapon_category)
	if not weapon_cat.is_empty():
		var cat_tex: Texture2D = get_category_icon(weapon_cat)
		if cat_tex != null:
			return cat_tex

	var item_type: String = _normalize_id(item_def.item_type)
	if not item_type.is_empty():
		var type_tex: Texture2D = get_category_icon(item_type)
		if type_tex != null:
			return type_tex

	return null


## Loads a category fallback icon from res://assets/icons/icon_cat_<category_id>.png.
## Accepts values such as "sword", "lance", "axe", "bow", "tome", "accessory", "consumable".
static func get_category_icon(category_id: String) -> Texture2D:
	var clean_cat: String = _normalize_id(category_id)
	if clean_cat.is_empty():
		return null
	if clean_cat.begins_with("cat_"):
		clean_cat = clean_cat.trim_prefix("cat_")
	return _load_icon_path(_icon_path("cat_" + clean_cat))


## Loads a combat HUD badge or named icon from res://assets/icons/icon_<badge_id>.png.
## Examples: "tri_up", "tri_down", "effective", "hp_heart", "shield", "boot".
static func get_badge_icon(badge_id: String) -> Texture2D:
	var clean_id: String = _normalize_id(badge_id)
	if clean_id.is_empty():
		return null
	return _load_icon_path(_icon_path(clean_id))


## Loads any icon directly by its normalized icon ID (e.g. "iron_sword", "cat_axe", "tri_up").
static func get_icon_by_id(icon_id: String) -> Texture2D:
	var clean_id: String = _normalize_id(icon_id)
	if clean_id.is_empty():
		return null
	return _load_icon_path(_icon_path(clean_id))


## Returns a sorted list of all available icon IDs inside res://assets/icons/
## (stripped of the "icon_" prefix and ".png" extension so every entry works with
## get_badge_icon() / get_icon_by_id()).
static func list_available_icons() -> PackedStringArray:
	var seen: Dictionary = {}
	var dir: DirAccess = DirAccess.open(ICON_DIR)
	if dir == null:
		dir = DirAccess.open(ProjectSettings.globalize_path(ICON_DIR))
	if dir == null:
		return PackedStringArray()

	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir():
			var png_name: String = ""
			if file_name.ends_with(ICON_EXT):
				png_name = file_name
			elif file_name.ends_with(ICON_EXT + ".import"):
				png_name = file_name.trim_suffix(".import")
			if not png_name.is_empty():
				var id_str: String = _normalize_id(png_name)
				if not id_str.is_empty():
					seen[id_str] = true
		file_name = dir.get_next()
	dir.list_dir_end()

	var keys: Array[String] = []
	for k: Variant in seen.keys():
		keys.append(String(k))
	keys.sort()

	var result: PackedStringArray = PackedStringArray()
	for k: String in keys:
		result.append(k)
	return result


## Clears the static texture cache (useful in tests or after hot-reloading icon assets).
static func clear_cache() -> void:
	_texture_cache.clear()


static func _normalize_id(raw_id: String) -> String:
	var cleaned: String = raw_id.strip_edges().to_lower()
	if cleaned.ends_with(ICON_EXT):
		cleaned = cleaned.trim_suffix(ICON_EXT)
	if cleaned.begins_with(ICON_PREFIX):
		cleaned = cleaned.trim_prefix(ICON_PREFIX)
	return cleaned


static func _icon_path(normalized_id: String) -> String:
	return "%s/%s%s%s" % [ICON_DIR, ICON_PREFIX, normalized_id, ICON_EXT]


static func _load_icon_path(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		var cached: Variant = _texture_cache[res_path]
		if cached is Texture2D:
			return cached as Texture2D
		return null

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)

	_texture_cache[res_path] = tex
	return tex
