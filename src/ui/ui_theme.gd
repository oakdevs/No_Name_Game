class_name TacticalUiTheme
extends RefCounted
## Shared medieval-tactical UI theme builder and palette constants.
## Uses 9-slice StyleBoxTextures from res://assets/ui/ with graceful StyleBoxFlat fallbacks.

const COLOR_TEXT_IVORY: Color = Color("#f2ead7")
const COLOR_TEXT_BRIGHT: Color = Color("#fff8e6")
const COLOR_TEXT_MUTED: Color = Color("#b4ab97")
const COLOR_TEXT_DARK: Color = Color("#241a10")
const COLOR_ACCENT_GOLD: Color = Color("#e5c158")
const COLOR_BORDER_GOLD: Color = Color("#c9a24b")
const COLOR_BORDER_BRONZE: Color = Color("#6b4f2d")
const COLOR_PLAYER_BLUE: Color = Color("#4ca6ff")
const COLOR_ENEMY_CRIMSON: Color = Color("#e85c5c")
const COLOR_ALLY_GREEN: Color = Color("#58c983")
const COLOR_PANEL_SLATE: Color = Color("#171d29")
const COLOR_PANEL_PARCHMENT: Color = Color("#e6d8b8")
const COLOR_OUTLINE_DARK: Color = Color(0.05, 0.07, 0.11, 0.88)

const TEX_PANEL_SLATE: String = "res://assets/ui/panel_slate.png"
const TEX_PANEL_PARCHMENT: String = "res://assets/ui/panel_parchment.png"
const TEX_BUTTON_NORMAL: String = "res://assets/ui/button_normal.png"
const TEX_BUTTON_HOVER: String = "res://assets/ui/button_hover.png"
const TEX_BUTTON_PRESSED: String = "res://assets/ui/button_pressed.png"
const TEX_TITLE_EMBLEM: String = "res://assets/ui/title_emblem.png"
const TEX_CURSOR_POINTER: String = "res://assets/ui/cursor_pointer.png"


## Draws a smooth translucent gradient over rect. Alphas are evenly spaced samples along the
## vertical (top to bottom) or horizontal (left to right) axis. Neighbouring strips share their
## exact edge, so unlike overlapping rects they leave no dark seams.
static func draw_alpha_gradient(
	canvas: CanvasItem,
	rect: Rect2,
	color: Color,
	alphas: PackedFloat32Array,
	vertical: bool
) -> void:
	var strips: int = alphas.size() - 1
	if strips < 1 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var span: Vector2 = Vector2(0.0, rect.size.y) if vertical else Vector2(rect.size.x, 0.0)
	var side: Vector2 = Vector2(rect.size.x, 0.0) if vertical else Vector2(0.0, rect.size.y)
	for i: int in range(strips):
		var a0: float = alphas[i]
		var a1: float = alphas[i + 1]
		if a0 <= 0.0 and a1 <= 0.0:
			continue
		var p0: Vector2 = rect.position + span * (float(i) / float(strips))
		var p1: Vector2 = rect.position + span * (float(i + 1) / float(strips))
		var c0: Color = Color(color.r, color.g, color.b, a0)
		var c1: Color = Color(color.r, color.g, color.b, a1)
		canvas.draw_polygon(
			PackedVector2Array([p0, p0 + side, p1 + side, p1]),
			PackedColorArray([c0, c0, c1, c1])
		)


## Darkens the left/right and top/bottom edges of rect, fading quadratically to clear.
static func draw_edge_vignette(
	canvas: CanvasItem,
	rect: Rect2,
	color: Color,
	peak_alpha: float,
	edge: Vector2
) -> void:
	var fade_in: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(9):
		var f: float = 1.0 - float(i) / 8.0
		fade_in.append(f * f * peak_alpha)
	var fade_out: PackedFloat32Array = fade_in.duplicate()
	fade_out.reverse()
	if edge.x > 0.0:
		draw_alpha_gradient(canvas, Rect2(rect.position, Vector2(edge.x, rect.size.y)), color, fade_in, false)
		draw_alpha_gradient(canvas, Rect2(rect.end.x - edge.x, rect.position.y, edge.x, rect.size.y), color, fade_out, false)
	if edge.y > 0.0:
		draw_alpha_gradient(canvas, Rect2(rect.position, Vector2(rect.size.x, edge.y)), color, fade_in, true)
		draw_alpha_gradient(canvas, Rect2(rect.position.x, rect.end.y - edge.y, rect.size.x, edge.y), color, fade_out, true)


static func load_ui_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path) and _is_imported_texture_usable(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)

	return null


static func _is_imported_texture_usable(res_path: String) -> bool:
	# Guards against stale/invalid .import files (e.g., assets generated mid-import):
	# if the import metadata is invalid or its .ctex artifact is absent, fall back to
	# decoding the source image directly instead of triggering engine load errors.
	var import_path: String = res_path + ".import"
	if not FileAccess.file_exists(ProjectSettings.globalize_path(import_path)):
		return false
	var import_file: FileAccess = FileAccess.open(import_path, FileAccess.READ)
	if import_file == null:
		return false
	var text: String = import_file.get_as_text()
	import_file.close()
	if text.contains("valid=false"):
		return false
	var marker: String = "path=\"res://"
	var marker_idx: int = text.find(marker)
	if marker_idx < 0:
		return false
	var start_idx: int = marker_idx + 6
	var end_idx: int = text.find("\"", start_idx)
	if end_idx < 0:
		return false
	var ctex_path: String = text.substr(start_idx, end_idx - start_idx)
	if ctex_path == "":
		return false
	return FileAccess.file_exists(ProjectSettings.globalize_path(ctex_path))


static func make_panel_style(parchment: bool = false) -> StyleBox:
	var tex_path: String = TEX_PANEL_PARCHMENT if parchment else TEX_PANEL_SLATE
	var tex: Texture2D = load_ui_texture(tex_path)
	if tex != null:
		var box: StyleBoxTexture = StyleBoxTexture.new()
		box.texture = tex
		box.texture_margin_left = 12.0
		box.texture_margin_top = 12.0
		box.texture_margin_right = 12.0
		box.texture_margin_bottom = 12.0
		box.content_margin_left = 16.0
		box.content_margin_top = 12.0
		box.content_margin_right = 16.0
		box.content_margin_bottom = 12.0
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		return box

	var fallback: StyleBoxFlat = StyleBoxFlat.new()
	if parchment:
		fallback.bg_color = Color(COLOR_PANEL_PARCHMENT.r, COLOR_PANEL_PARCHMENT.g, COLOR_PANEL_PARCHMENT.b, 0.97)
		fallback.border_color = COLOR_BORDER_BRONZE
	else:
		fallback.bg_color = Color(COLOR_PANEL_SLATE.r, COLOR_PANEL_SLATE.g, COLOR_PANEL_SLATE.b, 0.94)
		fallback.border_color = COLOR_BORDER_GOLD
	fallback.set_border_width_all(2)
	fallback.set_corner_radius_all(4)
	fallback.content_margin_left = 16.0
	fallback.content_margin_top = 12.0
	fallback.content_margin_right = 16.0
	fallback.content_margin_bottom = 12.0
	return fallback


static func make_button_style(state: String) -> StyleBox:
	if state == "focus":
		var focus_box: StyleBoxFlat = StyleBoxFlat.new()
		focus_box.draw_center = false
		focus_box.border_color = COLOR_ACCENT_GOLD
		focus_box.set_border_width_all(2)
		focus_box.set_corner_radius_all(4)
		focus_box.expand_margin_left = 2.0
		focus_box.expand_margin_top = 2.0
		focus_box.expand_margin_right = 2.0
		focus_box.expand_margin_bottom = 2.0
		return focus_box

	var tex_path: String = TEX_BUTTON_NORMAL
	var modulate_col: Color = Color.WHITE
	var fallback_bg: Color = Color("#1d2638")
	var fallback_border: Color = Color("#a89d7c")

	match state:
		"hover":
			tex_path = TEX_BUTTON_HOVER
			fallback_bg = Color("#2a3d61")
			fallback_border = COLOR_ACCENT_GOLD
		"pressed":
			tex_path = TEX_BUTTON_PRESSED
			fallback_bg = Color("#121826")
			fallback_border = Color("#d99838")
		"disabled":
			tex_path = TEX_BUTTON_NORMAL
			modulate_col = Color(0.58, 0.58, 0.62, 0.72)
			fallback_bg = Color(0.11, 0.14, 0.2, 0.7)
			fallback_border = Color(0.45, 0.42, 0.36, 0.6)
		_:
			tex_path = TEX_BUTTON_NORMAL

	var tex: Texture2D = load_ui_texture(tex_path)
	if tex != null:
		var box: StyleBoxTexture = StyleBoxTexture.new()
		box.texture = tex
		box.modulate_color = modulate_col
		box.texture_margin_left = 8.0
		box.texture_margin_top = 8.0
		box.texture_margin_right = 8.0
		box.texture_margin_bottom = 8.0
		box.content_margin_left = 18.0
		box.content_margin_top = 9.0
		box.content_margin_right = 18.0
		box.content_margin_bottom = 9.0
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		return box

	var fallback: StyleBoxFlat = StyleBoxFlat.new()
	fallback.bg_color = fallback_bg
	fallback.border_color = fallback_border
	fallback.set_border_width_all(2)
	fallback.set_corner_radius_all(3)
	fallback.content_margin_left = 18.0
	fallback.content_margin_top = 9.0
	fallback.content_margin_right = 18.0
	fallback.content_margin_bottom = 9.0
	return fallback


static func build_theme() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = 16

	var slate_panel: StyleBox = make_panel_style(false)
	var parchment_panel: StyleBox = make_panel_style(true)
	var btn_normal: StyleBox = make_button_style("normal")
	var btn_hover: StyleBox = make_button_style("hover")
	var btn_pressed: StyleBox = make_button_style("pressed")
	var btn_disabled: StyleBox = make_button_style("disabled")
	var btn_focus: StyleBox = make_button_style("focus")

	# Panels
	theme.set_stylebox("panel", "Panel", slate_panel)
	theme.set_stylebox("panel", "PanelContainer", slate_panel)

	theme.set_type_variation("ParchmentPanel", "PanelContainer")
	theme.set_stylebox("panel", "ParchmentPanel", parchment_panel)

	# Buttons & OptionButtons
	for btn_type: String in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", btn_type, btn_normal)
		theme.set_stylebox("hover", btn_type, btn_hover)
		theme.set_stylebox("pressed", btn_type, btn_pressed)
		theme.set_stylebox("disabled", btn_type, btn_disabled)
		theme.set_stylebox("focus", btn_type, btn_focus)
		theme.set_stylebox("hover_pressed", btn_type, btn_pressed)

		theme.set_color("font_color", btn_type, COLOR_TEXT_IVORY)
		theme.set_color("font_hover_color", btn_type, COLOR_TEXT_BRIGHT)
		theme.set_color("font_focus_color", btn_type, COLOR_TEXT_BRIGHT)
		theme.set_color("font_pressed_color", btn_type, COLOR_ACCENT_GOLD)
		theme.set_color("font_hover_pressed_color", btn_type, COLOR_ACCENT_GOLD)
		theme.set_color("font_disabled_color", btn_type, Color(0.66, 0.62, 0.55, 0.55))
		theme.set_color("font_outline_color", btn_type, COLOR_OUTLINE_DARK)
		theme.set_constant("outline_size", btn_type, 2)
		theme.set_font_size("font_size", btn_type, 16)

	# PopupMenu (used by OptionButton dropdowns)
	var popup_hover: StyleBoxFlat = StyleBoxFlat.new()
	popup_hover.bg_color = Color("#2b3e63")
	popup_hover.border_color = COLOR_ACCENT_GOLD
	popup_hover.border_width_left = 3
	popup_hover.border_width_top = 1
	popup_hover.border_width_right = 1
	popup_hover.border_width_bottom = 1
	popup_hover.set_corner_radius_all(2)
	popup_hover.content_margin_left = 10.0
	popup_hover.content_margin_top = 5.0
	popup_hover.content_margin_right = 10.0
	popup_hover.content_margin_bottom = 5.0

	theme.set_stylebox("panel", "PopupMenu", slate_panel)
	theme.set_stylebox("hover", "PopupMenu", popup_hover)
	theme.set_color("font_color", "PopupMenu", COLOR_TEXT_IVORY)
	theme.set_color("font_hover_color", "PopupMenu", COLOR_ACCENT_GOLD)
	theme.set_color("font_disabled_color", "PopupMenu", COLOR_TEXT_MUTED)
	theme.set_color("font_outline_color", "PopupMenu", COLOR_OUTLINE_DARK)
	theme.set_constant("outline_size", "PopupMenu", 2)
	theme.set_constant("v_separation", "PopupMenu", 6)
	theme.set_constant("h_separation", "PopupMenu", 8)
	theme.set_font_size("font_size", "PopupMenu", 15)

	# Labels & RichTextLabel
	theme.set_color("font_color", "Label", COLOR_TEXT_IVORY)
	theme.set_color("font_outline_color", "Label", COLOR_OUTLINE_DARK)
	theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.45))
	theme.set_constant("outline_size", "Label", 2)
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_font_size("font_size", "Label", 16)

	theme.set_type_variation("GoldLabel", "Label")
	theme.set_color("font_color", "GoldLabel", COLOR_ACCENT_GOLD)

	theme.set_type_variation("ParchmentLabel", "Label")
	theme.set_color("font_color", "ParchmentLabel", COLOR_TEXT_DARK)
	theme.set_constant("outline_size", "ParchmentLabel", 0)
	theme.set_color("font_shadow_color", "ParchmentLabel", Color(0, 0, 0, 0))

	theme.set_color("default_color", "RichTextLabel", COLOR_TEXT_IVORY)
	theme.set_color("font_outline_color", "RichTextLabel", COLOR_OUTLINE_DARK)
	theme.set_constant("outline_size", "RichTextLabel", 2)
	theme.set_font_size("normal_font_size", "RichTextLabel", 15)

	# Separators
	var hsep: StyleBoxLine = StyleBoxLine.new()
	hsep.color = Color(COLOR_BORDER_GOLD.r, COLOR_BORDER_GOLD.g, COLOR_BORDER_GOLD.b, 0.55)
	hsep.thickness = 1
	hsep.grow_begin = -4.0
	hsep.grow_end = -4.0
	theme.set_stylebox("separator", "HSeparator", hsep)

	var vsep: StyleBoxLine = StyleBoxLine.new()
	vsep.vertical = true
	vsep.color = Color(COLOR_BORDER_GOLD.r, COLOR_BORDER_GOLD.g, COLOR_BORDER_GOLD.b, 0.55)
	vsep.thickness = 1
	theme.set_stylebox("separator", "VSeparator", vsep)

	# ProgressBar (HP / XP gauges)
	var bar_bg: StyleBoxFlat = StyleBoxFlat.new()
	bar_bg.bg_color = Color("#0c1018")
	bar_bg.border_color = Color("#5a4a2a")
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(2)

	var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
	bar_fill.bg_color = Color("#2ecc71")
	bar_fill.set_corner_radius_all(2)

	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)
	theme.set_color("font_color", "ProgressBar", COLOR_TEXT_BRIGHT)
	theme.set_color("font_outline_color", "ProgressBar", COLOR_OUTLINE_DARK)
	theme.set_constant("outline_size", "ProgressBar", 2)

	# Scrollbars
	var scroll_bg: StyleBoxFlat = StyleBoxFlat.new()
	scroll_bg.bg_color = Color(0.08, 0.11, 0.16, 0.85)
	scroll_bg.set_corner_radius_all(3)

	var grabber: StyleBoxFlat = StyleBoxFlat.new()
	grabber.bg_color = Color("#4a5875")
	grabber.border_color = COLOR_BORDER_GOLD
	grabber.set_border_width_all(1)
	grabber.set_corner_radius_all(3)

	var grabber_hi: StyleBoxFlat = StyleBoxFlat.new()
	grabber_hi.bg_color = COLOR_ACCENT_GOLD
	grabber_hi.set_corner_radius_all(3)

	for scroll_type: String in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", scroll_type, scroll_bg)
		theme.set_stylebox("grabber", scroll_type, grabber)
		theme.set_stylebox("grabber_highlight", scroll_type, grabber_hi)
		theme.set_stylebox("grabber_pressed", scroll_type, grabber_hi)

	return theme
