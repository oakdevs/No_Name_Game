extends RefCounted
## The UI skins: their files (colours, pictures, fonts, contrast), the box code that draws
## them, switching while screens are open, and what happens when parts are missing.
## The lists below repeat the skin contract on purpose instead of reading UiSkinRules.

## For focus, layout, inherited themes and waiting a frame; read by test_runner.gd.
const NEEDS_TREE: bool = true
const UiSkinRules := preload("res://src/data/ui_skin_rules.gd")
const SKIN_DIR: String = "res://data/base/ui_skins"
const PALETTE_KEYS: PackedStringArray = [
	"ink", "scrim", "panel", "raised", "edge", "text", "text_dim", "text_faint", "text_heading",
	"on_focus", "on_button", "accent", "blue", "red", "green", "blue_field", "red_field",
	"green_field", "on_field", "health_high", "health_mid", "health_low", "xp",
]
const FONT_ROLES: PackedStringArray = ["display", "heading", "regular", "medium", "bold"]
const SLOTS: PackedStringArray = [
	"dialog", "title_menu", "title_briefing", "card", "slim", "popup",
	"band_player", "band_enemy", "band_ally", "well", "tooltip",
	"button", "button_hover", "button_pressed", "button_disabled", "button_focus",
	"row", "row_hover", "row_focus", "row_disabled",
	"selector", "key", "gauge", "gauge_fill", "portrait", "minimap", "scroll", "scroll_grabber",
]

## Contrast (WCAG). LIMIT_* hold for the middle of the surface; the worst places of a
## pattern (3% of the surface) may fall to PATTERN_SHARE of the limit.
const LIMIT_TEXT: float = 4.5
const LIMIT_FAINT: float = 3.0
const PATTERN_SHARE: float = 0.75
## Least distance between two faction colours (0 to 1.7, red-green-blue).
const FACTION_DISTANCE: float = 0.2

## Slot -> [box size, height of the text area (0: all of the content), palette keys on it].
const TEXT_ON_SLOTS: Dictionary = {
	"dialog": [Vector2(480, 340), 0, ["text", "text_dim", "text_heading", "accent", "blue", "red", "green"]],
	"title_menu": [Vector2(420, 560), 0, ["text", "text_dim", "text_heading", "accent"]],
	"title_briefing": [Vector2(364, 360), 0, ["text", "text_dim", "text_heading", "accent"]],
	"card": [Vector2(300, 130), 0, ["text", "text_dim", "text_heading", "accent", "blue", "red", "green"]],
	"popup": [Vector2(240, 200), 0, ["text", "text_dim"]],
	"slim": [Vector2(320, 34), 18, ["text", "text_dim", "accent"]],
	"well": [Vector2(300, 120), 0, ["text", "text_dim"]],
	"tooltip": [Vector2(240, 44), 18, ["text"]],
	"key": [Vector2(28, 24), 12, ["text"]],
	"button": [Vector2(180, 40), 18, ["on_button"]],
	"button_hover": [Vector2(180, 40), 18, ["on_button"]],
	"button_pressed": [Vector2(180, 40), 18, ["on_button"]],
	"selector": [Vector2(240, 44), 18, ["on_button"]],
	"button_focus": [Vector2(180, 40), 18, ["on_focus"]],
	"row_focus": [Vector2(240, 44), 18, ["on_focus"]],
	"row": [Vector2(240, 44), 18, ["text", "text_dim"]],
	"row_hover": [Vector2(240, 44), 18, ["text", "text_dim"]],
	"button_disabled": [Vector2(180, 40), 18, ["text_faint"]],
	"row_disabled": [Vector2(240, 44), 18, ["text_faint"]],
	"band_player": [Vector2(300, 40), 20, ["on_field"]],
	"band_enemy": [Vector2(300, 40), 20, ["on_field"]],
	"band_ally": [Vector2(300, 40), 20, ["on_field"]],
}

var _registry: DataRegistry = DataRegistry.new()
var _load_errors: Array[String] = []
var _images: Dictionary = {}


## Everything the engine reports while it is installed, not only script errors.
class ErrorLog extends Logger:
	var lines: PackedStringArray = PackedStringArray()
	var _mutex: Mutex = Mutex.new()

	func _log_error(
		function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		lines.append("%s:%d %s: %s %s" % [file, line, function, code, rationale])
		_mutex.unlock()


class CountedDialog extends ConfirmDialog:
	var calls: int = 0

	func on_skin_changed() -> void:
		calls += 1
		super.on_skin_changed()


class CountedTitle extends TitleScreen:
	var calls: int = 0

	func on_skin_changed() -> void:
		calls += 1
		super.on_skin_changed()


class CountedHud extends BattleHud:
	var calls: int = 0

	func _rebuild_for_skin() -> void:
		calls += 1
		super._rebuild_for_skin()


## A screen of the simplest kind, which rebuilds all of its controls.
class PlainScreen extends UiScreen:
	var calls: int = 0
	var color_seen: Color = Color.TRANSPARENT
	var buttons: Array[Button] = []

	func _init() -> void:
		super._init()
		theme = TacticalUiTheme.build_theme()
		_build()

	func on_skin_changed() -> void:
		calls += 1
		_build()
		# Of a new control: those from before the change get their new theme values next frame.
		color_seen = buttons[0].get_theme_color("font_color")

	func _build() -> void:
		UiScreen.remove_children(self)
		buttons.clear()
		var column: VBoxContainer = TacticalUiTheme.column()
		add_child(column)
		column.add_child(TacticalUiTheme.label("Heading", TacticalUiTheme.TEXT_HEADING))
		for i: int in range(3):
			buttons.append(TacticalUiTheme.button("Choice %d" % i))
			column.add_child(buttons[i])


func run_tests(t: TestContext) -> void:
	_load_errors = _registry.load_all()
	t.run_case("skins_have_all_slots_colours_and_fonts", _test_required_entries.bind(t))
	t.run_case("skin_pictures_exist_and_margins_fit", _test_pictures_and_margins.bind(t))
	t.run_case("skin_fonts_load_and_have_their_licence", _test_fonts.bind(t))
	t.run_case("skin_texts_have_contrast", _test_contrast.bind(t))
	t.run_case("skin_faction_colours_differ", _test_faction_colours.bind(t))
	t.run_case("box_content_is_centred_and_minimum_is_the_padding", _test_box_layout.bind(t))
	t.run_case("text_keeps_off_the_border_of_its_box", _test_text_padding.bind(t))
	t.run_case("box_draws_when_smaller_than_its_corners", _test_small_boxes_draw.bind(t))
	t.run_case("tiled_boxes_have_no_mipmaps", _test_mipmaps.bind(t))
	t.run_case("switch_tells_each_open_screen_once", _test_switch_notifies_once.bind(t))
	t.run_case("switch_keeps_focus_at_its_place", _test_switch_keeps_focus.bind(t))
	# The title screen is laid out differently in some skins, so it finds the control itself and
	# focuses it at the end of the frame.
	_use_skin("royal_gilt")
	var title: CountedTitle = CountedTitle.new()
	title.configure(_registry)
	_root().add_child(title)
	title._map_selector.grab_focus()
	var focus_kept: Dictionary = {}
	for id: String in ["sun_legion", "pixel_kingdom", "heraldic_banners"] as Array[String]:
		_use_skin(id)
		await (Engine.get_main_loop() as SceneTree).process_frame
		focus_kept[id] = title._map_selector.has_focus()
	t.run_case("title_screen_has_its_focus_back", _test_title_focus.bind(t, title, focus_kept))
	title.free()
	t.run_case("missing_or_broken_parts_fall_back", _test_missing_parts.bind(t))
	t.run_case("colour_named_after_itself_is_the_plain_one", _test_circular_colour.bind(t))
	t.run_case("divider_may_be_a_plain_colour", _test_plain_divider.bind(t))
	t.run_case("unknown_skin_id_falls_back_to_the_default", _test_unknown_id.bind(t))
	t.run_case("mods_override_replace_and_add_skins", _test_mod_skins.bind(t))
	# Suites that run after this one expect the plain look.
	TacticalUiTheme.apply_skin({})


# ---------------------------------------------------------------------------
# Skin files
# ---------------------------------------------------------------------------

func _test_required_entries(t: TestContext) -> void:
	for message: String in _load_errors:
		t.assert_false(message.contains("UI skin"), message)
	var ids: PackedStringArray = _registry.get_ui_skin_ids()
	for file: String in DirAccess.get_files_at(SKIN_DIR):
		if file.ends_with(".json"):
			t.assert_true(ids.has(file.get_basename()), "%s is offered under the name of its file" % file)
	t.assert_gte(ids.size(), 8, "All skins are there")
	t.assert_true(ids.has(GameSettings.DEFAULT_UI_SKIN_ID), "The default skin exists")
	for id: String in ids:
		var skin: Dictionary = _registry.get_ui_skin(id)
		t.assert_ne(String(skin.get("name", "")), "", "%s has a name for the settings menu" % id)
		t.assert_true(String(skin.get("filter", "linear")) in ["linear", "nearest"], "%s: filter" % id)
		var palette: Dictionary = _dict(skin.get("palette"))
		for key: String in PALETTE_KEYS:
			t.assert_true(
				palette.get(key) is String and Color.html_is_valid(palette[key] as String),
				"%s: palette colour '%s' is a hex colour" % [id, key]
			)
		for role: String in FONT_ROLES:
			t.assert_true(_dict(_dict(skin.get("fonts")).get(role)).get("path") is String, "%s: font '%s'" % [id, role])
		var styles: Dictionary = _dict(skin.get("styles"))
		for slot: String in SLOTS:
			var spec: Dictionary = _dict(styles.get(slot))
			t.assert_true(spec.has("texture") or spec.has("color"), "%s: box '%s'" % [id, slot])
		for slot: Variant in styles.keys():
			t.assert_true(SLOTS.has(String(slot)) or slot == "objective", "%s: '%s' is a known box" % [id, slot])


func _test_pictures_and_margins(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		var skin: Dictionary = _use_skin(id)
		var density: float = float(skin.get("texture_scale", 1))
		var boxes: Dictionary = _box_specs(skin)
		for name: String in boxes:
			var spec: Dictionary = boxes[name]
			var where: String = "%s: %s" % [id, name]
			var fill: Dictionary = _dict(spec.get("fill"))
			if fill.has("texture"):
				_check_picture(t, String(fill["texture"]), "%s, fill" % where)
			for key: String in ["fill_inset", "content", "expand", "margins"]:
				var sides: Vector4 = _sides(spec.get(key))
				t.assert_gte(minf(minf(sides.x, sides.y), minf(sides.z, sides.w)), 0.0, "%s: %s is not negative" % [where, key])
			if not spec.has("texture"):
				continue
			var size: Vector2 = Vector2(_check_picture(t, String(spec["texture"]), where)) / density
			var margins: Vector4 = _sides(spec.get("margins"))
			var middle: Vector2 = size - Vector2(margins.x + margins.z, margins.y + margins.w)
			t.assert_gt(minf(middle.x, middle.y), 0.0, "%s: margins %s leave a middle in %s" % [where, margins, size])
			var expand: Vector4 = _sides(spec.get("expand"))
			# Margins count from the texture's edge, so they include what lies outside the box.
			# A picture without margins is stretched as a whole.
			if margins != Vector4.ZERO:
				for side: int in range(4):
					t.assert_gte(margins[side], expand[side], "%s: margin %d includes expand" % [where, side])
		var textures: Dictionary = _dict(skin.get("textures"))
		for key: Variant in textures.keys():
			if textures[key] is String:
				_check_picture(t, textures[key] as String, "%s: %s" % [id, key])


## Pixels of the picture, or none if it cannot be read.
func _check_picture(t: TestContext, path: String, where: String) -> Vector2i:
	var made: Texture2D = TacticalUiTheme._skin_texture(path)
	t.assert_not_null(made, "%s: picture %s" % [where, path])
	return made.get_image().get_size() if made != null else Vector2i.ZERO


func _test_fonts(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		var skin: Dictionary = _use_skin(id)
		for role: String in FONT_ROLES:
			var where: String = "%s: font '%s'" % [id, role]
			var path: String = String(_dict(_dict(skin["fonts"]).get(role)).get("path", ""))
			t.assert_true(FileAccess.file_exists(path), "%s: %s exists" % [where, path])
			var base: Font = TacticalUiTheme._load_font(path)
			t.assert_ne(base, ThemeDB.fallback_font, "%s can be read" % where)
			var lacking: String = ""
			for letter: String in "ABCXYZabcxyzäéñ0123456789.,:;!?'()/+-%–’…":
				if not base.has_char(letter.unicode_at(0)):
					lacking += letter
			t.assert_eq(lacking, "", "%s has all letters" % where)
			var licence: String = _licence_file(path)
			t.assert_true(FileAccess.file_exists(licence), "%s: licence %s" % [where, licence])
			t.assert_true(
				FileAccess.get_file_as_string(licence).to_upper().contains("SIL OPEN FONT LICENSE"),
				"%s: %s is the text of the licence" % [where, licence]
			)


## AlegreyaSans-Bold.ttf and KingdomPixelBold.ttf -> AlegreyaSans-OFL.txt, KingdomPixel-OFL.txt.
func _licence_file(font_path: String) -> String:
	var family: String = font_path.get_file().get_basename().get_slice("-", 0).trim_suffix("Bold")
	return "%s/%s-OFL.txt" % [font_path.get_base_dir(), family]


# ---------------------------------------------------------------------------
# Contrast
# ---------------------------------------------------------------------------

func _test_contrast(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		for slot: String in TEXT_ON_SLOTS:
			var plan: Array = TEXT_ON_SLOTS[slot]
			var surface: PackedFloat32Array = _surface(slot, plan[0] as Vector2, float(plan[1]))
			for key: String in plan[2]:
				var limit: float = LIMIT_FAINT if key == "text_faint" else LIMIT_TEXT
				var text: float = _luminance(TacticalUiTheme._skin_color(key))
				var ratios: PackedFloat32Array = PackedFloat32Array()
				for under: float in surface:
					ratios.append((maxf(text, under) + 0.05) / (minf(text, under) + 0.05))
				ratios.sort()
				var middle: float = ratios[ratios.size() / 2]
				var worst: float = ratios[ratios.size() * 3 / 100]
				t.assert_gte(snappedf(middle, 0.01), limit, "%s: %s on %s" % [id, key, slot])
				t.assert_gte(snappedf(worst, 0.01), limit * PATTERN_SHARE, "%s: %s on the pattern of %s" % [id, key, slot])


func _test_faction_colours(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		for group: PackedStringArray in [
			PackedStringArray(["blue", "red", "green"]), PackedStringArray(["blue_field", "red_field", "green_field"]),
		] as Array[PackedStringArray]:
			for i: int in range(3):
				var one: Color = TacticalUiTheme._skin_color(group[i])
				var other: Color = TacticalUiTheme._skin_color(group[(i + 1) % 3])
				var apart: float = Vector3(one.r - other.r, one.g - other.g, one.b - other.b).length()
				t.assert_gte(apart, FACTION_DISTANCE, "%s: %s and %s differ" % [id, group[i], group[(i + 1) % 3]])


## Luminances of what lies behind the text of a box: samples of its content area, with the
## card behind boxes that are not solid.
func _surface(slot: String, size: Vector2, text_height: float) -> PackedFloat32Array:
	var made: TacticalUiTheme.SkinBox = TacticalUiTheme.box(slot)
	var behind: TacticalUiTheme.SkinBox = TacticalUiTheme.box("card")
	var pad: Vector4 = TacticalUiTheme.box_padding(slot)
	var area: Rect2 = Rect2(pad.x, pad.y, size.x - pad.x - pad.z, size.y - pad.y - pad.w)
	if text_height > 0.0:
		area = Rect2(area.position.x, area.get_center().y - text_height * 0.5, area.size.x, text_height)
	var found: PackedFloat32Array = PackedFloat32Array()
	for column: int in range(17):
		for line: int in range(13):
			var at: Vector2 = area.position + area.size * Vector2((column + 0.5) / 17.0, (line + 0.5) / 13.0)
			var color: Color = _box_color(made, size, at)
			if color.a < 0.99:
				color = _box_color(behind, Vector2(300, 300), at + Vector2(30, 60)).blend(color)
			found.append(_luminance(color))
	return found


## The colour a SkinBox of this size shows at a point: its fill and the frame over it.
func _box_color(made: TacticalUiTheme.SkinBox, size: Vector2, at: Vector2) -> Color:
	var color: Color = Color.TRANSPARENT
	var inner: Rect2 = TacticalUiTheme.SkinBox.shrink(Rect2(Vector2.ZERO, size), made.fill_inset)
	if inner.has_point(at):
		color = made.fill_top.lerp(made.fill_bottom, (at.y - inner.position.y) / inner.size.y)
		if made.fill_texture != null:
			color = color.blend(_pixel(made.fill_texture, (at - inner.position).posmodv(made.fill_texture.get_size())))
	var flat: StyleBoxFlat = made.frame as StyleBoxFlat
	if flat != null:
		return color.blend(flat.bg_color)
	var frame: StyleBoxTexture = made.frame as StyleBoxTexture
	if frame == null:
		return color
	var source: Vector2 = frame.texture.get_size()
	return color.blend(_pixel(frame.texture, Vector2(
		_nine_slice(
			at.x + frame.expand_margin_left, size.x + frame.expand_margin_left + frame.expand_margin_right,
			source.x, frame.texture_margin_left, frame.texture_margin_right, frame.axis_stretch_horizontal
		),
		_nine_slice(
			at.y + frame.expand_margin_top, size.y + frame.expand_margin_top + frame.expand_margin_bottom,
			source.y, frame.texture_margin_top, frame.texture_margin_bottom, frame.axis_stretch_vertical
		)
	)))


## Place in the texture that a nine-slice shows at a place along one side of the box.
func _nine_slice(
	at: float, shown: float, source: float, first: float, last: float, mode: StyleBoxTexture.AxisStretchMode
) -> float:
	if at < first:
		return at
	if at >= shown - last:
		return source - (shown - at)
	var middle: float = source - first - last
	var share: float = (at - first) / (shown - first - last)
	match mode:
		StyleBoxTexture.AXIS_STRETCH_MODE_TILE:
			return first + fposmod(at - first, middle)
		StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT:
			return first + fposmod(share * maxf(1.0, roundf((shown - first - last) / middle)), 1.0) * middle
	return first + share * middle


func _pixel(texture: Texture2D, at: Vector2) -> Color:
	var image: Image = _image_of(texture)
	var place: Vector2i = Vector2i(at * Vector2(image.get_size()) / texture.get_size())
	return image.get_pixelv(place.clamp(Vector2i.ZERO, image.get_size() - Vector2i.ONE))


func _image_of(texture: Texture2D) -> Image:
	if not _images.has(texture):
		_images[texture] = texture.get_image()
	return _images[texture] as Image


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


# ---------------------------------------------------------------------------
# Boxes
# ---------------------------------------------------------------------------

func _test_box_layout(t: TestContext) -> void:
	var holder: PanelContainer = PanelContainer.new()
	var content: Control = Control.new()
	holder.add_child(content)
	_root().add_child(holder)
	for id: String in _registry.get_ui_skin_ids():
		var skin: Dictionary = _use_skin(id)
		for slot: String in _slots_of(skin):
			var where: String = "%s: %s" % [id, slot]
			var made: TacticalUiTheme.SkinBox = TacticalUiTheme.box(slot)
			var pad: Vector4 = _sides(
				_dict(_dict(skin["styles"]).get(slot)).get("content"),
				_sides(_dict(_dict(skin["styles"]).get(slot)).get("margins"))
			)
			t.assert_eq(TacticalUiTheme.box_padding(slot), pad, "%s: padding is that of the file" % where)
			var least: Vector2 = Vector2(pad.x + pad.z, pad.y + pad.w)
			t.assert_eq(made.get_minimum_size(), least, "%s: the smallest size is the padding" % where)
			holder.add_theme_stylebox_override("panel", made)
			t.assert_eq(holder.get_combined_minimum_size(), least, "%s: an empty panel is as small as the padding" % where)

			# Off-centre content is right only as far as the frame itself is off-centre, like
			# a banner with hanging tails.
			var frame_shift: Vector2 = Vector2.ZERO
			var frame: StyleBoxTexture = made.frame as StyleBoxTexture
			if frame != null:
				frame_shift = Vector2(
					(frame.texture_margin_left - frame.expand_margin_left) - (frame.texture_margin_right - frame.expand_margin_right),
					(frame.texture_margin_top - frame.expand_margin_top) - (frame.texture_margin_bottom - frame.expand_margin_bottom)
				) * 0.5
			for size: Vector2 in [Vector2(120, 60), Vector2(301, 97), Vector2(640, 480)] as Array[Vector2]:
				holder.size = size.max(least)
				holder.notification(Container.NOTIFICATION_SORT_CHILDREN)
				t.assert_eq(content.get_rect(), Rect2(pad.x, pad.y, holder.size.x - least.x, holder.size.y - least.y),
					"%s at %s: content lies inside the padding" % [where, holder.size])
				var shift: Vector2 = content.get_rect().get_center() - holder.size * 0.5
				for axis: int in range(2):
					var low: float = minf(0.0, frame_shift[axis]) - 1.0
					var high: float = maxf(0.0, frame_shift[axis]) + 1.0
					t.assert_true(shift[axis] >= low and shift[axis] <= high,
						"%s at %s: content is centred, not %s off" % [where, holder.size, shift])
	_root().remove_child(holder)
	holder.free()


## A box with a border or picture that holds text needs padding wider than its line: at the
## sides always, above and below too if it holds more than one line.
func _test_text_padding(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		var styles: Dictionary = _dict(_registry.get_ui_skin(id).get("styles"))
		for slot: String in TEXT_ON_SLOTS:
			var spec: Dictionary = _dict(styles.get(slot))
			if not spec.has("border") and not spec.has("texture"):
				continue
			var line: float = float(spec.get("border_width", 1)) if spec.has("border") else 1.0
			var pad: Vector4 = _sides(spec.get("content"))
			t.assert_gt(minf(pad.x, pad.z), line, "%s: '%s' keeps text off its sides" % [id, slot])
			if float((TEXT_ON_SLOTS[slot] as Array)[1]) == 0.0:
				t.assert_gt(minf(pad.y, pad.w), line, "%s: '%s' keeps text off its top and bottom" % [id, slot])


## The headless renderer paints nothing, but knows the rectangle of what it was given.
func _test_small_boxes_draw(t: TestContext) -> void:
	var item: RID = RenderingServer.canvas_item_create()
	for id: String in _registry.get_ui_skin_ids():
		var skin: Dictionary = _use_skin(id)
		for slot: String in _slots_of(skin):
			var made: TacticalUiTheme.SkinBox = TacticalUiTheme.box(slot)
			var frame: StyleBoxTexture = made.frame as StyleBoxTexture
			if frame == null:
				continue
			# The frame alone, so that the fill cannot stand in for it.
			made.fill_texture = null
			made.fill_top = Color.TRANSPARENT
			made.fill_bottom = Color.TRANSPARENT
			var corners: Vector2 = Vector2(
				frame.texture_margin_left + frame.texture_margin_right, frame.texture_margin_top + frame.texture_margin_bottom
			)
			var outside: Vector2 = Vector2(
				frame.expand_margin_left + frame.expand_margin_right, frame.expand_margin_top + frame.expand_margin_bottom
			)
			for size: Vector2 in [Vector2(300, 60), Vector2(200, 28), Vector2(12, 12), Vector2(500, 400)] as Array[Vector2]:
				var where: String = "%s: %s at %s" % [id, slot, size]
				var box_rect: Rect2 = Rect2(Vector2(40, 30), size)
				var wanted: Rect2 = box_rect.grow_individual(
					frame.expand_margin_left, frame.expand_margin_top, frame.expand_margin_right, frame.expand_margin_bottom
				)
				var shown: Rect2 = _drawn_rect(item, made, box_rect, Transform2D.IDENTITY)
				if size.x + outside.x >= corners.x and size.y + outside.y >= corners.y:
					t.assert_true(_same_rect(shown, wanted), "%s: frame covers %s, not %s" % [where, wanted, shown])
					continue
				# Corners shrink with the frame, which then keeps inside the place of the full one.
				t.assert_true(shown.has_area(), "%s: a box smaller than its corners is still drawn" % where)
				t.assert_true(wanted.grow(12.0).encloses(shown), "%s: frame %s stays at its box %s" % [where, shown, wanted])
				# A frame drawn at a smaller scale sets its own transform and so leaves this one.
				var moved: Rect2 = _drawn_rect(item, made, box_rect, Transform2D(0.0, Vector2(5000, 0)))
				t.assert_true(_same_rect(moved, shown), "%s: corners larger than the box are drawn smaller" % where)
	RenderingServer.free_rid(item)


func _drawn_rect(item: RID, made: StyleBox, box_rect: Rect2, before: Transform2D) -> Rect2:
	RenderingServer.canvas_item_clear(item)
	RenderingServer.canvas_item_add_set_transform(item, before)
	made.draw(item, box_rect)
	return RenderingServer.debug_canvas_item_get_rect(item)


func _same_rect(one: Rect2, other: Rect2) -> bool:
	return one.position.distance_to(other.position) < 0.1 and one.end.distance_to(other.end) < 0.1


func _test_mipmaps(t: TestContext) -> void:
	for id: String in _registry.get_ui_skin_ids():
		var skin: Dictionary = _use_skin(id)
		var boxes: Dictionary = _box_specs(skin)
		var linear: bool = String(skin.get("filter", "linear")) == "linear"
		for name: String in boxes:
			var spec: Dictionary = boxes[name]
			var made: TacticalUiTheme.SkinBox = TacticalUiTheme._make_box(spec)
			if made.fill_texture != null:
				t.assert_false(made.fill_texture.get_image().has_mipmaps(), "%s: fill of %s has no mipmaps" % [id, name])
			var frame: StyleBoxTexture = made.frame as StyleBoxTexture
			if frame == null:
				continue
			var tiled: bool = String(spec.get("edges", "stretch")) != "stretch"
			t.assert_eq(frame.axis_stretch_horizontal != StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH, tiled, "%s: %s tiles" % [id, name])
			t.assert_eq(frame.texture.get_image().has_mipmaps(), linear and not tiled,
				"%s: %s has mipmaps only if smooth and not tiled" % [id, name])


# ---------------------------------------------------------------------------
# Switching while screens are open
# ---------------------------------------------------------------------------

func _test_switch_notifies_once(t: TestContext) -> void:
	var log: ErrorLog = ErrorLog.new()
	OS.add_logger(log)
	_use_skin("royal_gilt")
	var stack: UiStack = UiStack.new()
	_root().add_child(stack)
	var hud: CountedHud = CountedHud.new()
	_root().add_child(hud)
	var title: CountedTitle = CountedTitle.new()
	title.configure(_registry)
	var plain: PlainScreen = PlainScreen.new()
	var dialog: CountedDialog = _make_dialog()
	# A screen that is built but not shown at the moment must not come back in the old look.
	var closed: PlainScreen = PlainScreen.new()
	for screen: UiScreen in [title, plain, dialog] as Array[UiScreen]:
		stack.push_screen(screen)

	var switches: int = 0
	for id: String in _registry.get_ui_skin_ids():
		_use_skin(id)
		switches += 1
		for screen: Control in [hud, title, plain, dialog, closed] as Array[Control]:
			t.assert_eq(int(screen.get("calls")), switches, "%s hears of '%s' once" % [screen.get_script().get_global_name(), id])
		t.assert_eq(plain.color_seen, TacticalUiTheme.ON_BUTTON, "%s: the shared theme has the new colours when screens rebuild" % id)
		t.assert_eq(plain.texture_filter, TacticalUiTheme.texture_filter(), "%s: screens take on its texture filter" % id)
		t.assert_eq(_theme_picture(TacticalUiTheme.PANEL_DIALOG), String(_dict(_dict(_registry.get_ui_skin(id)["styles"])["dialog"]).get("texture", "")),
			"%s: panels have its frame" % id)
		t.assert_eq(plain.buttons[0].focus_mode, Control.FOCUS_NONE, "%s: rebuilt controls of covered screens stay locked" % id)

	# One closes and is freed, one waits for the end of the frame; the others go on.
	dialog = stack.pop_screen() as CountedDialog
	dialog.free()
	t.assert_ne(plain.buttons[0].focus_mode, Control.FOCUS_NONE, "The screen below can be used again")
	closed.queue_free()
	_use_skin("war_chest")
	_use_skin("manuscript")
	switches += 2
	t.assert_eq(plain.calls, switches, "A screen still open hears of later changes")
	t.assert_eq(closed.calls, switches - 2, "A screen being deleted hears nothing")
	stack.clear_screens(false)
	var listeners: int = TacticalUiTheme.skin_events().changed.get_connections().size()
	for node: Node in [title, plain, hud, stack] as Array[Node]:
		node.free()
	t.assert_eq(TacticalUiTheme.skin_events().changed.get_connections().size(), listeners - 3, "Freed screens no longer listen")
	_use_skin("royal_gilt")
	OS.remove_logger(log)
	t.assert_eq("\n".join(log.lines), "", "No errors are logged")


func _test_switch_keeps_focus(t: TestContext) -> void:
	var log: ErrorLog = ErrorLog.new()
	OS.add_logger(log)
	_use_skin("royal_gilt")
	var stack: UiStack = UiStack.new()
	_root().add_child(stack)
	var plain: PlainScreen = PlainScreen.new()
	var dialog: CountedDialog = _make_dialog()
	for screen: UiScreen in [plain, dialog] as Array[UiScreen]:
		stack.push_screen(screen)
	dialog._buttons[1].grab_focus()
	for id: String in ["pixel_kingdom", "sun_legion", "royal_gilt"] as Array[String]:
		var before: Button = dialog._buttons[1]
		_use_skin(id)
		t.assert_ne(dialog._buttons[1], before, "%s: the dialog was built again" % id)
		t.assert_true(dialog._buttons[1].has_focus(), "%s: the second answer still has focus" % id)
	stack.pop_screen(true)
	plain.buttons[2].grab_focus()
	_use_skin("lily_court")
	t.assert_true(plain.buttons[2].has_focus(), "Focus stays at the third button of the next screen")
	plain.buttons[2].release_focus()
	_use_skin("royal_gilt")
	t.assert_null(_root().gui_get_focus_owner(), "A change gives focus to nothing that did not have it")
	stack.clear_screens(true)
	stack.free()
	OS.remove_logger(log)
	t.assert_eq("\n".join(log.lines), "", "No errors are logged")


func _test_title_focus(t: TestContext, title: CountedTitle, focus_kept: Dictionary) -> void:
	t.assert_eq(title.calls, focus_kept.size(), "The title screen followed each change")
	for id: String in focus_kept:
		t.assert_true(bool(focus_kept[id]), "%s: the map choice has focus again" % id)


func _make_dialog() -> CountedDialog:
	var dialog: CountedDialog = CountedDialog.new()
	dialog.configure("End the turn?", "Two units can still act.", [
		{ "id": "cancel", "label": "Keep playing" }, { "id": "end", "label": "End turn" }, { "id": "wait", "label": "Wait" },
	] as Array[Dictionary])
	return dialog


## The file a panel variation of the shared theme takes its frame from, found by comparing.
func _theme_picture(variation: StringName) -> String:
	var made: TacticalUiTheme.SkinBox = TacticalUiTheme.build_theme().get_stylebox("panel", variation) as TacticalUiTheme.SkinBox
	var frame: StyleBoxTexture = made.frame as StyleBoxTexture
	if frame == null:
		return ""
	for key: Variant in TacticalUiTheme._textures.keys():
		if TacticalUiTheme._textures[key] == frame.texture:
			return String(key).trim_suffix("#flat")
	return "a picture of another skin"


# ---------------------------------------------------------------------------
# Fallbacks
# ---------------------------------------------------------------------------

func _test_missing_parts(t: TestContext) -> void:
	var log: ErrorLog = ErrorLog.new()
	OS.add_logger(log)
	var skin: Dictionary = _registry.get_ui_skin("royal_gilt")
	var styles: Dictionary = skin["styles"]
	styles.erase("card")
	_dict(styles["button"])["texture"] = "res://assets/ui/skins/royal_gilt/not_there.png"
	_dict(_dict(styles["dialog"])["fill"])["texture"] = "res://assets/ui/skins/royal_gilt/not_there.png"
	styles["popup"] = "not a box"
	_dict(skin["palette"]).erase("text")
	_dict(skin["palette"])["accent"] = "not a colour"
	_dict(_dict(skin["fonts"])["regular"])["path"] = "res://assets/fonts/not_there.ttf"
	_dict(skin["fonts"]).erase("heading")
	_dict(skin["textures"])["logo"] = "res://assets/ui/skins/royal_gilt/not_there.png"
	TacticalUiTheme.apply_skin(skin)
	TacticalUiTheme.build_theme()
	OS.remove_logger(log)
	t.assert_eq("\n".join(log.lines), "", "No errors are logged")

	for slot: String in ["card", "button", "popup"] as Array[String]:
		var made: TacticalUiTheme.SkinBox = TacticalUiTheme.box(slot)
		t.assert_true(made.frame is StyleBoxFlat, "'%s' becomes a plain box" % slot)
		t.assert_gt(made.get_minimum_size().x, 0.0, "The plain '%s' has padding" % slot)
	t.assert_eq((TacticalUiTheme.box("card").frame as StyleBoxFlat).bg_color, TacticalUiTheme.PANEL, "Plain boxes have the skin's colours")
	t.assert_true(TacticalUiTheme.box("dialog").frame is StyleBoxTexture, "A frame stays without its fill")
	t.assert_true(TacticalUiTheme.box("button_hover").frame is StyleBoxTexture, "Other boxes keep their picture")
	t.assert_eq(TacticalUiTheme.BONE, _plain_color("text"), "A missing colour is the plain one")
	t.assert_eq(TacticalUiTheme.GOLD, _plain_color("accent"), "A broken colour is the plain one")
	t.assert_eq(TacticalUiTheme.RED, Color(String(_dict(skin["palette"])["red"])), "Other colours stay")
	t.assert_null(TacticalUiTheme.picture("logo"), "A missing logo is no picture")
	for role: String in [TacticalUiTheme.FONT_REGULAR, TacticalUiTheme.FONT_HEADING] as Array[String]:
		var base: Font = (TacticalUiTheme.font(role) as FontVariation).base_font
		t.assert_ne(base, ThemeDB.fallback_font, "A missing font is replaced by the plain skin's")
	var problems: String = "\n".join(UiSkinRules.problems(skin))
	for part: String in ["'text'", "'accent'", "'heading'", "'card'", "'popup'"] as Array[String]:
		t.assert_true(problems.contains(part), "The check of the files names %s" % part)
	for part: String in ["font 'regular'", "texture 'logo'", "box 'button'", "box 'dialog'"] as Array[String]:
		t.assert_true(problems.contains("the file of %s is missing" % part), "It reports the missing file of %s" % part)
	_dict(styles["tooltip"]).erase("content")
	t.assert_true("\n".join(UiSkinRules.problems(skin)).contains("'tooltip' has a border but no 'content'"), "It reports a border without padding")

	# The optional box of the objective line follows the slim panel.
	var without: Dictionary = _registry.get_ui_skin("heraldic_banners")
	_dict(without["styles"]).erase("objective")
	TacticalUiTheme.apply_skin(without)
	t.assert_eq(TacticalUiTheme.box_padding("objective"), TacticalUiTheme.box_padding("slim"), "'objective' falls back to 'slim'")
	TacticalUiTheme.apply_skin({})
	t.assert_eq(TacticalUiTheme.PANEL, _plain_color("panel"), "Without a skin everything is plain")


## Boxes may name palette entries, so mods will write the same into the palette.
func _test_circular_colour(t: TestContext) -> void:
	var skin: Dictionary = _registry.get_ui_skin("royal_gilt")
	_dict(skin["palette"])["blue"] = "blue"
	TacticalUiTheme.apply_skin(skin)
	t.assert_eq(TacticalUiTheme.BLUE, _plain_color("blue"), "'blue': 'blue' is the plain blue")
	t.assert_true(_skin_applied(), "The rest of the skin is applied")


func _test_plain_divider(t: TestContext) -> void:
	var skin: Dictionary = _registry.get_ui_skin("royal_gilt")
	_dict(skin["textures"])["rule"] = { "color": "edge", "content": [0, 1, 0, 1] }
	TacticalUiTheme.apply_skin(skin)
	t.assert_not_null(TacticalUiTheme.build_theme().get_stylebox("separator", &"OrnamentRule"), "The divider has a box")
	t.assert_true(_skin_applied(), "The rest of the skin is applied")


## The entries filled in last have this skin's look too: no script error cut it short.
func _skin_applied() -> bool:
	var fresh: Theme = Theme.new()
	TacticalUiTheme._fill_theme(fresh)
	var shared: Theme = TacticalUiTheme.build_theme()
	return (
		fresh.has_stylebox("separator", &"TitleOrnament")
		and shared.get_color("font_color", "PopupMenu") == TacticalUiTheme.BONE
		and shared.get_constant("separation", &"TitleOrnament") == fresh.get_constant("separation", &"TitleOrnament")
	)


func _test_unknown_id(t: TestContext) -> void:
	t.assert_true(_registry.get_ui_skin("no_such_skin").is_empty(), "An unknown id has no skin")
	var settings: GameSettings = GameSettings.new()
	settings.deserialize({ "ui_skin_id": "no_such_skin" })
	t.assert_eq(settings.ui_skin_id, "no_such_skin", "The settings keep the skin of a mod that is switched off")
	var main: Node = (load("res://src/main.gd") as GDScript).new() as Node
	main.set("_registry", _registry)
	main.set("_settings", settings)
	main.call("_apply_ui_skin")
	t.assert_eq(TacticalUiTheme.skin_id(), GameSettings.DEFAULT_UI_SKIN_ID, "The game then shows the default skin")
	settings.ui_skin_id = "war_chest"
	main.call("_apply_ui_skin")
	t.assert_eq(TacticalUiTheme.skin_id(), "war_chest", "A known skin is shown")
	main.free()
	for raw: Variant in [7, "", null, [], "  "] as Array[Variant]:
		settings.deserialize({ "ui_skin_id": raw })
		t.assert_eq(settings.ui_skin_id, GameSettings.DEFAULT_UI_SKIN_ID, "%s in the settings file is the default" % str(raw))
	# Changing a copy must not change the skin itself.
	_registry.get_ui_skin("war_chest").clear()
	_dict(_registry.get_ui_skin("war_chest")["palette"]).clear()
	t.assert_true(_dict(_registry.get_ui_skin("war_chest")["palette"]).has("text"), "Each caller gets a copy")


func _test_mod_skins(t: TestContext) -> void:
	var pack: String = "user://test_skin_pack"
	var pictures: String = pack + "/ui_skins/test_added"
	DirAccess.make_dir_recursive_absolute(pictures)
	var picture: Image = Image.create(20, 20, false, Image.FORMAT_RGBA8)
	picture.fill(Color.DARK_GREEN)
	picture.save_png(pictures + "/frame.png")
	_write_json(pack + "/manifest.json", {
		"id": "test_skin_pack", "name": "Test skins", "version": "1.0.0", "load_order": 900, "dependencies": ["base"],
	})
	# Changes one colour and one box of a shipped skin.
	_write_json(pack + "/ui_skins/war_chest.json", {
		"id": "war_chest", "palette": { "accent": "#123456" },
		"styles": { "well": { "color": "#010203", "content": [1, 2, 3, 4] }, "key": { "texture": "row.png", "margins": [4, 4, 4, 4], "content": [4, 4, 4, 4] } },
	})
	_write_json(pack + "/ui_skins/pixel_kingdom.json", { "id": "pixel_kingdom", "_replace": true, "name": "New", "palette": { "text": "#abcdef" } })
	var added: Dictionary = {
		"id": "test_added", "name": "Added", "palette": {}, "fonts": {}, "styles": {},
	}
	var shipped: Dictionary = _registry.get_ui_skin("royal_gilt")
	for group: String in ["palette", "fonts", "styles"] as Array[String]:
		added[group] = shipped[group]
	_dict(added["styles"])["card"] = { "texture": "frame.png", "margins": [6, 6, 6, 6], "content": [8, 8, 8, 8] }
	_write_json(pack + "/ui_skins/test_added.json", added)

	var modded: DataRegistry = DataRegistry.new()
	var errors: Array[String] = modded.load_all([pack] as Array[String])
	var about_added: Array = errors.filter(func(message: String) -> bool: return message.contains("test_added") or message.contains("war_chest"))
	t.assert_empty(about_added, "The skins of the pack are complete")

	var base: Dictionary = _registry.get_ui_skin("war_chest")
	var changed: Dictionary = modded.get_ui_skin("war_chest")
	t.assert_eq(_dict(changed["palette"])["accent"], "#123456", "The mod's colour wins")
	t.assert_eq(_dict(changed["palette"])["text"], _dict(base["palette"])["text"], "Its other colours stay")
	t.assert_eq(changed["name"], base["name"], "The name stays")
	t.assert_eq(_dict(changed["styles"]).size(), _dict(base["styles"]).size(), "All boxes are still there")
	TacticalUiTheme.apply_skin(changed)
	t.assert_eq(TacticalUiTheme.GOLD, Color("#123456"), "The changed colour is shown")
	t.assert_eq(TacticalUiTheme.box_padding("well"), Vector4(1, 2, 3, 4), "The changed box is shown")
	t.assert_true(TacticalUiTheme.box("card").frame is StyleBoxTexture, "The other boxes find their pictures")
	t.assert_true(TacticalUiTheme.box("key").frame is StyleBoxTexture, "A mod's box may use a shipped picture of that skin")

	var replaced: Dictionary = modded.get_ui_skin("pixel_kingdom")
	t.assert_eq(_dict(replaced["palette"]).size(), 1, "_replace drops everything of the shipped skin")
	t.assert_false(replaced.has("_replace"), "_replace itself is not part of the skin")

	t.assert_eq(modded.get_ui_skin_ids()[-1], "test_added", "A new skin without an order comes last")
	TacticalUiTheme.apply_skin(modded.get_ui_skin("test_added"))
	var frame: StyleBoxTexture = TacticalUiTheme.box("card").frame as StyleBoxTexture
	t.assert_true(frame != null and frame.texture.get_image().get_pixel(3, 3).is_equal_approx(Color.DARK_GREEN), "Its picture comes from the pack")
	t.assert_false(_registry.get_ui_skin_ids().has("test_added"), "The other registry does not know it")

	for file: String in [
		pictures + "/frame.png", pictures, pack + "/ui_skins/war_chest.json", pack + "/ui_skins/pixel_kingdom.json",
		pack + "/ui_skins/test_added.json", pack + "/ui_skins", pack + "/manifest.json", pack,
	] as Array[String]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Shows a shipped skin and returns its data.
func _use_skin(id: String) -> Dictionary:
	var skin: Dictionary = _registry.get_ui_skin(id)
	TacticalUiTheme.apply_skin(skin)
	return skin


func _slots_of(skin: Dictionary) -> PackedStringArray:
	var slots: PackedStringArray = SLOTS.duplicate()
	if _dict(skin["styles"]).has("objective"):
		slots.append("objective")
	return slots


## Every box of a skin by name: its slots, tiled dividers and the border of the screen.
func _box_specs(skin: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	for group: String in ["styles", "textures", "layout"] as Array[String]:
		var entries: Dictionary = _dict(skin.get(group))
		for key: Variant in entries.keys():
			if entries[key] is Dictionary:
				found[String(key)] = entries[key]
	return found


func _plain_color(key: String) -> Color:
	return Color(String((TacticalUiTheme.PLAIN_SKIN["palette"] as Dictionary)[key]))


func _write_json(path: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


static func _dict(value: Variant) -> Dictionary:
	return value as Dictionary if value is Dictionary else {}


static func _sides(value: Variant, fallback: Vector4 = Vector4.ZERO) -> Vector4:
	if not (value is Array) or (value as Array).size() != 4:
		return fallback
	var sides: Array = value
	return Vector4(float(sides[0]), float(sides[1]), float(sides[2]), float(sides[3]))
