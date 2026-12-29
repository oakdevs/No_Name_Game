class_name IconLibrary
extends RefCounted
## Cached loader for the painted item, category and badge icons.
## Resolves textures from res://assets/icons/ via ResourceLoader when imported,
## with a seamless ImageTexture fallback for headless/unimported runs.

const ICON_DIR: String = "res://assets/icons"
const ICON_PREFIX: String = "icon_"
const ICON_EXT: String = ".png"

## Small signs that must stay readable at 13 to 20 units, drawn here instead of painted.
const DRAWN_ICONS: Dictionary = {
	"tri_up": (
		"<svg xmlns='http://www.w3.org/2000/svg' width='256' height='256' viewBox='0 0 32 32'>"
		+ "<path d='M16 3 29 17H21.5V29H10.5V17H3Z' fill='#4fbf4a'/>"
		+ "<path d='M16 3 29 17H21.5V29H16Z' fill='#2f9a3a'/></svg>"
	),
	"tri_down": (
		"<svg xmlns='http://www.w3.org/2000/svg' width='256' height='256' viewBox='0 0 32 32'>"
		+ "<path d='M16 29 29 15H21.5V3H10.5V15H3Z' fill='#ee5a48'/>"
		+ "<path d='M16 29 29 15H21.5V3H16Z' fill='#c9352c'/></svg>"
	),
	"formation": (
		"<svg xmlns='http://www.w3.org/2000/svg' width='256' height='256' viewBox='0 0 32 32'>"
		+ "<path d='M22 3A5 5 0 0 1 25 12L29 25H15L19 12A5 5 0 0 1 22 3Z' fill='#aab6cc'/>"
		+ "<path d='M10 7A5 5 0 0 1 13 16L17 29H3L7 16A5 5 0 0 1 10 7Z' fill='#16100c'"
		+ " stroke='#16100c' stroke-width='3'/>"
		+ "<path d='M10 7A5 5 0 0 1 13 16L17 29H3L7 16A5 5 0 0 1 10 7Z' fill='#f0b94a'/></svg>"
	),
	"coin": (
		"<svg xmlns='http://www.w3.org/2000/svg' width='256' height='256' viewBox='0 0 32 32'>"
		+ "<circle cx='16' cy='16' r='14' fill='#e0a02e'/>"
		+ "<circle cx='16' cy='16' r='14' fill='none' stroke='#ffd974' stroke-width='2.5'/>"
		+ "<circle cx='16' cy='16' r='9' fill='#f3bf4c' stroke='#a86d14' stroke-width='1.6'/>"
		+ "<path d='M16 10.5 21.5 16 16 21.5 10.5 16Z' fill='#a86d14'/></svg>"
	),
}
## Pixels per unit of a shown icon: enough for a 4K window, where a unit has three pixels.
const SHOWN_DENSITY: float = 4.0
## Width of the dark line around a shown icon, in units; it shrinks with small icons.
const OUTLINE_WIDTH: float = 1.2
const OUTLINE_STEPS: int = 16
## Free space around the drawing of a shown icon, as a share of its size.
const SHOWN_MARGIN: float = 0.02

static var _shown_cache: Dictionary = {}

## Cache mapping res_path (String) -> Texture2D (or null when probed and missing).
static var _texture_cache: Dictionary = {}


## Resolves the best Texture2D for an ItemDef:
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


## The sign of a weapon category without the round plate, for places where it is shown very small.
static func get_category_sign(category_id: String) -> Texture2D:
	var clean_cat: String = _normalize_id(category_id).trim_prefix("cat_")
	if clean_cat.is_empty():
		return null
	var sign_tex: Texture2D = _load_icon_path(_icon_path("sign_" + clean_cat))
	return sign_tex if sign_tex != null else get_category_icon(clean_cat)


## Loads a combat HUD badge or named icon from res://assets/icons/icon_<badge_id>.png.
## Examples: "tri_up", "tri_down", "effective", "hp_heart", "shield", "boot".
static func get_badge_icon(badge_id: String) -> Texture2D:
	var clean_id: String = _normalize_id(badge_id)
	if clean_id.is_empty():
		return null
	if DRAWN_ICONS.has(clean_id):
		return _load_drawn_icon(clean_id)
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
	_shown_cache.clear()


## The icon as an interface shows it at a size in units: cut to its drawing, with a dark line
## around it that lifts it off any panel, and with mipmaps; coarse pixels in pixel skins.
static func get_shown_icon(icon: Texture2D, shown_size: float) -> Texture2D:
	if icon == null or shown_size <= 0.0:
		return icon
	var is_pixel: bool = TacticalUiTheme.is_pixel_skin()
	var key: String = "%d:%d:%s" % [icon.get_instance_id(), roundi(shown_size), is_pixel]
	if _shown_cache.has(key):
		return _shown_cache[key] as Texture2D
	var source: Image = icon.get_image()
	if source == null or source.is_empty():
		return icon
	source = source.duplicate() as Image
	if source.is_compressed():
		source.decompress()
	source.clear_mipmaps()
	source.convert(Image.FORMAT_RGBA8)
	var used: Rect2i = source.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return icon

	var side: int = maxi(1, roundi(shown_size * (0.5 if is_pixel else SHOWN_DENSITY)))
	var line: float = 1.0 if is_pixel else (
		minf(OUTLINE_WIDTH, shown_size * 0.05) * SHOWN_DENSITY
	)
	var room: float = side * (1.0 - 2.0 * SHOWN_MARGIN) - 2.0 * line
	var ratio: float = room / float(maxi(used.size.x, used.size.y))
	var drawn: Image = source.get_region(used)
	drawn.resize(
		maxi(1, roundi(used.size.x * ratio)), maxi(1, roundi(used.size.y * ratio)), Image.INTERPOLATE_LANCZOS
	)
	if is_pixel:
		_harden_edges(drawn)
	var silhouette: Image = drawn.duplicate() as Image
	silhouette.adjust_bcs(0.0, 1.0, 0.0)
	var made: Image = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var corner: Vector2 = (Vector2(side, side) - Vector2(drawn.get_size())) * 0.5
	var whole: Rect2i = Rect2i(Vector2i.ZERO, drawn.get_size())
	var steps: int = 4 if is_pixel else OUTLINE_STEPS
	for i: int in range(steps):
		var offset: Vector2 = Vector2.from_angle(TAU * float(i) / float(steps)) * line
		made.blend_rect(silhouette, whole, Vector2i((corner + offset).round()))
	made.blend_rect(drawn, whole, Vector2i(corner.round()))
	if not is_pixel:
		made.generate_mipmaps()
	var shown: ImageTexture = ImageTexture.create_from_image(made)
	_shown_cache[key] = shown
	return shown


## Coarse pixels are there or not; half-clear ones would look blurred.
static func _harden_edges(image: Image) -> void:
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var color: Color = image.get_pixel(x, y)
			color.a = 1.0 if color.a >= 0.45 else 0.0
			image.set_pixel(x, y, color)


static func _load_drawn_icon(icon_id: String) -> Texture2D:
	var key: String = "drawn:" + icon_id
	if not _texture_cache.has(key):
		var image: Image = Image.new()
		var made: Texture2D = null
		if image.load_svg_from_string(String(DRAWN_ICONS[icon_id])) == OK:
			made = ImageTexture.create_from_image(image)
		_texture_cache[key] = made
	return _texture_cache[key] as Texture2D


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
