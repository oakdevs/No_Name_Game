class_name TacticalUiTheme
extends RefCounted
## Shared look of every menu and HUD: palette, type scale, spacing, theme variations and
## small component builders. Screens use only these; they never hard-code colours or sizes.
##
## The look itself is data: apply_skin() takes one of the UI skins from DataRegistry and
## refills the shared theme. Whatever a skin leaves out comes from PLAIN_SKIN, flat boxes on
## warm black.

const UiSkinRules := preload("res://src/data/ui_skin_rules.gd")

# ---------------------------------------------------------------------------
# Palette of the active skin. Read these when drawing or building, never into a const:
# they change when the player picks another skin.
# ---------------------------------------------------------------------------

## Deepest tone, only as a background: it is light in light skins.
static var INK: Color
## Dims the board or screen behind a dialog.
static var SCRIM: Color
## Flat stand-in for the panel background.
static var PANEL: Color
## Buttons and rows that sit on a panel.
static var RAISED: Color
## The one quiet border and rule colour.
static var EDGE: Color
## Main text on a panel.
static var BONE: Color
## Secondary text.
static var BONE_DIM: Color
## Disabled text.
static var BONE_FAINT: Color
## Text on the focus plate.
static var ON_BONE: Color
## Text on a button.
static var ON_BUTTON: Color
## Names and headings on a panel.
static var HEADING: Color
## Reserved: the current objective, and critical hits. Never decoration.
static var GOLD: Color

## Faction colours for text, ticks and card stripes.
static var BLUE: Color
static var RED: Color
static var GREEN: Color
## Faction colours as solid fields behind ON_FIELD text.
static var BLUE_FIELD: Color
static var RED_FIELD: Color
static var GREEN_FIELD: Color
static var ON_FIELD: Color

## Gauge fills by remaining health. Ownership is shown by the faction mark, not the gauge.
static var HEALTH_HIGH: Color
static var HEALTH_MID: Color
static var HEALTH_LOW: Color
static var XP: Color

## Torch status; the lantern marker on the board uses the same tone, so no skin changes it.
const TORCHLIGHT: Color = Color("#ffbe42")
## Text and its outline directly on the board or a painting, where no panel is behind it.
const OVER_BOARD_TEXT: Color = Color("#fff6e6")
const OVER_BOARD_OUTLINE: Color = Color(0.05, 0.04, 0.06, 0.9)

# Names used by screens from before this palette.
static var COLOR_TEXT_IVORY: Color
static var COLOR_TEXT_BRIGHT: Color
static var COLOR_TEXT_MUTED: Color
static var COLOR_TEXT_DARK: Color
static var COLOR_ACCENT_GOLD: Color
static var COLOR_BORDER_GOLD: Color
static var COLOR_BORDER_BRONZE: Color
static var COLOR_PLAYER_BLUE: Color
static var COLOR_ENEMY_CRIMSON: Color
static var COLOR_ALLY_GREEN: Color
static var COLOR_PANEL_SLATE: Color
static var COLOR_PANEL_PARCHMENT: Color
const COLOR_OUTLINE_DARK: Color = OVER_BOARD_OUTLINE

# ---------------------------------------------------------------------------
# Type scale (at 1280x720) and spacing
# ---------------------------------------------------------------------------

# Requested sizes. A skin's font may scale or round them; text_size() gives the real one.
const SIZE_CAPTION: int = 15
const SIZE_BODY: int = 17
const SIZE_LEAD: int = 20
const SIZE_HEADING: int = 24
const SIZE_TITLE: int = 32
## Display sizes: phase banner and result, then the game title.
const SIZE_DISPLAY: int = 72
const SIZE_HERO: int = 104

const SPACE_XS: int = 4
const SPACE_S: int = 8
const SPACE_M: int = 12
const SPACE_L: int = 16
const SPACE_XL: int = 24

## Smallest distance of a panel to the screen edge; screen_margin() is the skin's own.
const SCREEN_MARGIN: int = 16
const PANEL_GAP: int = 12
const PANEL_PADDING: int = 16
const CARD_PADDING: int = 12
## Above and below the content of HUD cards; the board needs the height more.
const CARD_PADDING_Y: int = 8
const STRIPE_WIDTH: int = 4

const BUTTON_HEIGHT: int = 40
const BUTTON_HEIGHT_SMALL: int = 28
const MENU_ROW_HEIGHT: int = 44
## Shields of skins are at most this high, so that they do not make a line of text taller.
const FACTION_MARK_HEIGHT: float = 20.0
const SMALL_BUTTON_PADDING: float = 8.0
## How much of a dialog's corner picture is ornament, and the most room it may ask for.
const CORNER_SHARE: float = 0.65
const MAX_CORNER: float = 44.0
const COIN_SIZE: float = 20.0
## The names in the bindings list are short; a hint has room for words.
const MOUSE_KEY_NAMES: Dictionary = {
	"LMB": "Left click",
	"RMB": "Right click",
	"MMB": "Middle click",
}

# ---------------------------------------------------------------------------
# Theme variations: set on theme_type_variation, or pass to the builders below
# ---------------------------------------------------------------------------

const TEXT_BODY: StringName = &"Body"
const TEXT_STRONG: StringName = &"BodyStrong"
const TEXT_CAPTION: StringName = &"Caption"
## The name in a facts() row.
const TEXT_FACT_NAME: StringName = &"FactName"
const TEXT_LEAD: StringName = &"Lead"
const TEXT_HEADING: StringName = &"Heading"
## A name or heading one step smaller, for HUD cards.
const TEXT_SUBHEADING: StringName = &"Subheading"
const TEXT_TITLE: StringName = &"Title"
const TEXT_NUMERIC: StringName = &"Numeric"
const TEXT_NUMERIC_STRONG: StringName = &"NumericStrong"
const TEXT_NUMERIC_SMALL: StringName = &"NumericSmall"
const TEXT_DISPLAY: StringName = &"Display"
const TEXT_HERO: StringName = &"Hero"
const TEXT_OBJECTIVE: StringName = &"Objective"
## On a faction band.
const TEXT_BAND: StringName = &"BandHeading"
const TEXT_BAND_VALUE: StringName = &"BandValue"
const TEXT_BAND_DISPLAY: StringName = &"BandDisplay"
const TEXT_KEY: StringName = &"KeyCapText"
const TEXT_OVER_BOARD: StringName = &"OverBoard"

const PANEL_DIALOG: StringName = &"DialogPanel"
const PANEL_TITLE_MENU: StringName = &"TitleMenuPanel"
const PANEL_TITLE_BRIEFING: StringName = &"TitleBriefingPanel"
const PANEL_CARD: StringName = &"HudCard"
## A card for colour bands. Skins with a frame give it the padding of a card.
const PANEL_CARD_FLUSH: StringName = &"HudCardFlush"
const PANEL_SLIM: StringName = &"SlimPanel"
## The line that states the current objective.
const PANEL_OBJECTIVE: StringName = &"ObjectivePanel"
const PANEL_POPUP: StringName = &"PopupPanelBox"
const PANEL_WELL: StringName = &"Well"
const PANEL_KEY: StringName = &"KeyCap"

const FRAME_PORTRAIT: StringName = &"PortraitFrame"
const FRAME_MINIMAP: StringName = &"MinimapFrame"

const BUTTON_PRIMARY: StringName = &"PrimaryButton"
const BUTTON_SECONDARY: StringName = &"SecondaryButton"
const BUTTON_SMALL: StringName = &"SmallButton"
const BUTTON_DANGER_ON: StringName = &"DangerOnButton"
const BUTTON_MENU_ROW: StringName = &"MenuRow"
## A menu command with a frame of its own, for the title screen.
const BUTTON_TITLE: StringName = &"TitleButton"
const BUTTON_LIST_ROW: StringName = &"ListRowButton"
## A button that is only its icon, such as an arrow beside a value.
const BUTTON_BARE: StringName = &"BareButton"
const OPTION_MENU_ROW: StringName = &"MenuRowOption"
const OPTION_SECONDARY: StringName = &"SecondaryOption"

## Decorated dividers: key in the skin's textures -> variation.
const ORNAMENTS: Dictionary = { "rule": &"OrnamentRule", "title_ornament": &"TitleOrnament" }

# The faces of the plain skin. Passed to font() they mean the role, not this file.
const FONT_DISPLAY: String = "res://assets/fonts/GrenzeGotisch-wght.ttf"
const FONT_REGULAR: String = "res://assets/fonts/AlegreyaSans-Regular.ttf"
const FONT_MEDIUM: String = "res://assets/fonts/AlegreyaSans-Medium.ttf"
const FONT_BOLD: String = "res://assets/fonts/AlegreyaSans-Bold.ttf"
const FONT_HEADING: String = "heading"
const FONT_SYMBOLS: String = "res://assets/fonts/NotoSansSymbols2-Subset.ttf"
const FONT_ROLES: Dictionary = {
	FONT_DISPLAY: "display",
	FONT_HEADING: "heading",
	FONT_REGULAR: "regular",
	FONT_MEDIUM: "medium",
	FONT_BOLD: "bold",
}

const TEX_PANEL_SLATE: String = "res://assets/ui/panel_slate.png"
const TEX_PANEL_PARCHMENT: String = "res://assets/ui/panel_parchment.png"
const TEX_BUTTON_NORMAL: String = "res://assets/ui/button_normal.png"
const TEX_BUTTON_HOVER: String = "res://assets/ui/button_hover.png"
const TEX_BUTTON_PRESSED: String = "res://assets/ui/button_pressed.png"
const TEX_TITLE_EMBLEM: String = "res://assets/ui/title_emblem.png"
const TEX_CURSOR_POINTER: String = "res://assets/ui/cursor_pointer.png"

## Used for everything the active skin does not define, and before any skin is applied.
const PLAIN_SKIN: Dictionary = {
	"id": "",
	"filter": "linear",
	"texture_scale": 1,
	"palette": {
		"ink": "#110e0b", "scrim": "#110e0bc7", "panel": "#1d1915", "raised": "#2e2821",
		"edge": "#4a4136", "text": "#ece2cd", "text_dim": "#b9ae98", "text_faint": "#837868",
		"text_heading": "#ece2cd", "on_focus": "#1a1510", "on_button": "#ece2cd",
		"accent": "#dba53a", "blue": "#6da0dc", "red": "#de6a55", "green": "#6fb27c",
		"blue_field": "#28507f", "red_field": "#852a21", "green_field": "#2b5e3d",
		"on_field": "#ece2cd", "health_high": "#8aa953", "health_mid": "#d08a34",
		"health_low": "#cf4a38", "xp": "#b9ae98",
	},
	"fonts": {
		"display": { "path": FONT_DISPLAY, "wght": 500, "baseline": -0.045 },
		"heading": { "path": FONT_BOLD },
		"regular": { "path": FONT_REGULAR },
		"medium": { "path": FONT_MEDIUM },
		"bold": { "path": FONT_BOLD },
	},
	"styles": {
		"dialog": { "color": "panel", "border": "edge", "border_width": 1, "content": [16, 16, 16, 16] },
		"title_menu": { "color": "panel", "content": [40, 24, 40, 24] },
		"title_briefing": { "color": "panel", "border": "edge", "border_width": 1, "content": [16, 16, 16, 16] },
		"card": { "color": "panel", "content": [12, 8, 12, 8] },
		"slim": { "color": "panel", "content": [12, 4, 12, 4] },
		"popup": { "color": "panel", "border": "edge", "border_width": 1, "content": [8, 8, 8, 8] },
		"band_player": { "color": "blue_field", "content": [12, 2, 12, 2] },
		"band_enemy": { "color": "red_field", "content": [12, 2, 12, 2] },
		"band_ally": { "color": "green_field", "content": [12, 2, 12, 2] },
		"well": { "color": "ink", "content": [12, 8, 12, 8] },
		"tooltip": { "color": "ink", "content": [8, 4, 8, 4] },
		"button": { "color": "raised", "content": [14, 0, 14, 0] },
		"button_hover": { "color": "edge", "content": [14, 0, 14, 0] },
		"button_pressed": { "color": "ink", "content": [14, 0, 14, 0] },
		"button_disabled": { "color": "panel", "content": [14, 0, 14, 0] },
		"button_focus": { "color": "text", "content": [14, 0, 14, 0] },
		"row": { "color": "#00000000", "content": [12, 0, 12, 0] },
		"row_hover": { "color": "raised", "content": [12, 0, 12, 0] },
		"row_focus": { "color": "text", "content": [12, 0, 12, 0] },
		"row_disabled": { "color": "#00000000", "content": [12, 0, 12, 0] },
		"selector": { "color": "raised", "content": [12, 0, 12, 0] },
		"key": { "color": "#00000000", "content": [0, 0, 0, 0] },
		"gauge": { "color": "ink", "content": [0, 0, 0, 0] },
		"gauge_fill": { "color": "#ffffff", "content": [0, 0, 0, 0] },
		"portrait": { "color": "#00000000", "border": "edge", "border_width": 1, "content": [1, 1, 1, 1] },
		"minimap": { "color": "#00000000", "border": "edge", "border_width": 1, "content": [1, 1, 1, 1] },
		"scroll": { "color": "ink", "content": [3, 3, 3, 3] },
		"scroll_grabber": { "color": "edge", "content": [0, 0, 0, 0] },
	},
	"textures": {},
	"layout": {
		"title": "column", "logo": "in_menu", "briefing": "bottom_right",
		"action_menu": "popup", "menu_align": "left", "margin": 16,
	},
}

static var _skin: Dictionary = {}
static var _events: SkinEvents = SkinEvents.new()
static var _fonts: Dictionary = {}
static var _textures: Dictionary = {}
static var _theme: Theme = null


static func _static_init() -> void:
	_read_palette()


# ---------------------------------------------------------------------------
# The active skin
# ---------------------------------------------------------------------------

## Tells everything that draws itself with palette colours or skin pictures to rebuild.
class SkinEvents extends RefCounted:
	## The shared theme already has the new look.
	signal changed()
	## Every screen has rebuilt itself.
	signal settled()


## Switches the look of the whole interface. skin comes from DataRegistry.get_ui_skin(); an
## empty one gives the plain look. Safe at any time, also in the middle of a battle.
static func apply_skin(skin: Dictionary) -> void:
	_skin = skin
	_fonts.clear()
	_textures.clear()
	_read_palette()
	if _theme != null:
		var fresh: Theme = Theme.new()
		_fill_theme(fresh)
		# One change notice for the controls instead of one for each entry.
		_theme.merge_with(fresh)
		_theme.default_font = fresh.default_font
		_theme.default_font_size = fresh.default_font_size
	_events.changed.emit()
	_events.settled.emit()


static func skin_events() -> SkinEvents:
	return _events


static func skin_id() -> String:
	return String(_skin.get("id", ""))


## A layout switch of the skin: title, logo, briefing, action_menu or menu_align.
static func layout(key: String) -> String:
	return String(_layout_value(key, ""))


## Distance of panels to the screen edge.
static func screen_margin() -> int:
	return int(_layout_value("margin", SCREEN_MARGIN))


static func _layout_value(key: String, fallback: Variant) -> Variant:
	var plain: Dictionary = PLAIN_SKIN["layout"]
	return _group("layout").get(key, plain.get(key, fallback))


## True for skins drawn as pixel art: no smoothing, everything on even units.
static func is_pixel_skin() -> bool:
	return String(_skin.get("filter", "linear")) == "nearest"


## The filter for screens and their pictures.
static func texture_filter() -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_NEAREST if is_pixel_skin() else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func _group(group: String) -> Dictionary:
	var found: Variant = _skin.get(group)
	return found as Dictionary if found is Dictionary else {}


## A palette key ("panel") or a hex colour, as skins write them.
static func _skin_color(value: Variant, fallback: Color = Color.TRANSPARENT) -> Color:
	var text: String = value as String if value is String else ""
	var plain: Dictionary = PLAIN_SKIN["palette"]
	if plain.has(text):
		# An entry that names another one could end in a circle, so only hex colours count.
		var own: Variant = _group("palette").get(text)
		var is_hex: bool = own is String and Color.html_is_valid(String(own))
		text = String(own) if is_hex else String(plain[text])
	return Color(text) if Color.html_is_valid(text) else fallback


static func _read_palette() -> void:
	INK = _skin_color("ink")
	SCRIM = _skin_color("scrim")
	PANEL = _skin_color("panel")
	RAISED = _skin_color("raised")
	EDGE = _skin_color("edge")
	BONE = _skin_color("text")
	BONE_DIM = _skin_color("text_dim")
	BONE_FAINT = _skin_color("text_faint")
	ON_BONE = _skin_color("on_focus")
	ON_BUTTON = _skin_color("on_button")
	HEADING = _skin_color("text_heading")
	GOLD = _skin_color("accent")
	BLUE = _skin_color("blue")
	RED = _skin_color("red")
	GREEN = _skin_color("green")
	BLUE_FIELD = _skin_color("blue_field")
	RED_FIELD = _skin_color("red_field")
	GREEN_FIELD = _skin_color("green_field")
	ON_FIELD = _skin_color("on_field")
	HEALTH_HIGH = _skin_color("health_high")
	HEALTH_MID = _skin_color("health_mid")
	HEALTH_LOW = _skin_color("health_low")
	XP = _skin_color("xp")
	COLOR_TEXT_IVORY = BONE
	COLOR_TEXT_BRIGHT = BONE
	COLOR_TEXT_MUTED = BONE_DIM
	COLOR_TEXT_DARK = BONE
	COLOR_ACCENT_GOLD = HEADING
	COLOR_BORDER_GOLD = EDGE
	COLOR_BORDER_BRONZE = EDGE
	COLOR_PLAYER_BLUE = BLUE
	COLOR_ENEMY_CRIMSON = RED
	COLOR_ALLY_GREEN = GREEN
	COLOR_PANEL_SLATE = PANEL
	COLOR_PANEL_PARCHMENT = PANEL


# ---------------------------------------------------------------------------
# Boxes and pictures of the active skin
# ---------------------------------------------------------------------------

## Draws a skin's box: a tiled or shaded fill, and over it the nine-slice frame.
class SkinBox extends StyleBox:
	## StyleBoxTexture or StyleBoxFlat.
	@export var frame: StyleBox = null
	@export var fill_texture: Texture2D = null
	@export var fill_top: Color = Color.TRANSPARENT
	@export var fill_bottom: Color = Color.TRANSPARENT
	## Left, top, right, bottom, like every Vector4 here.
	@export var fill_inset: Vector4 = Vector4.ZERO
	## Shrinks the whole box, or grows it when negative.
	@export var inset: Vector4 = Vector4.ZERO
	## Colour bar at the left of the content, for example a unit's faction.
	@export var stripe: Color = Color.TRANSPARENT
	@export var nearest: bool = false

	func _draw(item: RID, rect: Rect2) -> void:
		# The item may belong to a screen, popup or tooltip with another filter.
		RenderingServer.canvas_item_set_default_texture_filter(
			item,
			RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST if nearest
			else RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		)
		var outer: Rect2 = shrink(rect, inset)
		var inner: Rect2 = shrink(outer, fill_inset)
		if inner.size.x > 0.0 and inner.size.y > 0.0:
			if fill_top.a > 0.0 or fill_bottom.a > 0.0:
				RenderingServer.canvas_item_add_polygon(
					item,
					PackedVector2Array([
						inner.position, Vector2(inner.end.x, inner.position.y),
						inner.end, Vector2(inner.position.x, inner.end.y),
					]),
					PackedColorArray([fill_top, fill_top, fill_bottom, fill_bottom])
				)
			if fill_texture != null:
				fill_texture.draw_rect(item, inner, true)
		if frame != null:
			_draw_frame(item, outer)
		if stripe.a > 0.0:
			var top: float = rect.position.y + content_margin_top
			RenderingServer.canvas_item_add_rect(item, Rect2(
				rect.position.x + content_margin_left - STRIPE_WIDTH - SPACE_S, top,
				STRIPE_WIDTH, maxf(0.0, rect.end.y - content_margin_bottom - top)
			), stripe)

	func _get_draw_rect(rect: Rect2) -> Rect2:
		var outer: Rect2 = shrink(rect, inset)
		var framed: StyleBoxTexture = frame as StyleBoxTexture
		if framed != null:
			outer = outer.grow_individual(
				framed.expand_margin_left, framed.expand_margin_top,
				framed.expand_margin_right, framed.expand_margin_bottom
			)
		return outer.merge(rect)

	## Corners larger than the box would overlap, so there the whole frame is drawn smaller.
	## (Not solved with a minimum size: containers take that as the padding of the content.)
	func _draw_frame(item: RID, outer: Rect2) -> void:
		var framed: StyleBoxTexture = frame as StyleBoxTexture
		var fit: float = 1.0
		if framed != null:
			var shown: Vector2 = outer.size + Vector2(
				framed.expand_margin_left + framed.expand_margin_right,
				framed.expand_margin_top + framed.expand_margin_bottom
			)
			var corners: Vector2 = Vector2(
				framed.texture_margin_left + framed.texture_margin_right,
				framed.texture_margin_top + framed.texture_margin_bottom
			)
			fit = minf(shown.x / maxf(1.0, corners.x), shown.y / maxf(1.0, corners.y))
		if fit >= 1.0:
			frame.draw(item, outer)
		elif fit > 0.0:
			RenderingServer.canvas_item_add_set_transform(item, Transform2D(0.0, Vector2(fit, fit), 0.0, Vector2.ZERO))
			frame.draw(item, Rect2(outer.position / fit, outer.size / fit))
			RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)

	static func shrink(rect: Rect2, by: Vector4) -> Rect2:
		return rect.grow_individual(-by.x, -by.y, -by.z, -by.w)


## An ornament centred in the box, for a divider that is one picture.
class OrnamentBox extends StyleBox:
	@export var ornament: Texture2D = null

	func _draw(item: RID, rect: Rect2) -> void:
		var shown: Vector2 = ornament.get_size()
		shown *= minf(1.0, rect.size.x / maxf(1.0, shown.x))
		ornament.draw_rect(item, Rect2((rect.get_center() - shown * 0.5).round(), shown), false)

	func _get_minimum_size() -> Vector2:
		return Vector2(0.0, ornament.get_height())


## The skin's box for a slot of the skin file ("card", "button_hover"). A new copy each time,
## so callers may change its content margins.
static func box(slot: String) -> SkinBox:
	var spec: Variant = _group("styles").get(slot)
	if slot == "objective" and spec == null:
		return box("slim")
	if not (spec is Dictionary) or not _is_box_usable(spec as Dictionary):
		spec = (PLAIN_SKIN["styles"] as Dictionary).get(slot, {})
	return _make_box(spec as Dictionary)


## Space between the edge of a slot's box and its content: left, top, right, bottom.
static func box_padding(slot: String) -> Vector4:
	return _padding_of(box(slot))


static func dialog_padding() -> Vector4:
	return _padding_of(dialog_box())


## An optional picture of the skin (logo, emblem, cursor, icon_attack ...), or null.
static func picture(key: String) -> Texture2D:
	var file: Variant = _group("textures").get(key)
	return _skin_texture(file as String) if file is String else null


## The box drawn around the whole screen, or null for most skins.
static func screen_border() -> SkinBox:
	var spec: Variant = _group("layout").get("screen_border")
	if spec is Dictionary and _is_box_usable(spec as Dictionary):
		return _make_box(spec as Dictionary)
	return null


static func _is_box_usable(spec: Dictionary) -> bool:
	if spec.has("texture"):
		return _skin_texture(String(spec["texture"]), not _is_tiled(spec)) != null
	return spec.has("color")


static func _is_tiled(spec: Dictionary) -> bool:
	return String(spec.get("edges", "stretch")) != "stretch"


static func _make_box(spec: Dictionary) -> SkinBox:
	var made: SkinBox = SkinBox.new()
	made.nearest = is_pixel_skin()
	var margins: Vector4 = _sides(spec.get("margins"))
	if spec.has("texture"):
		var frame: StyleBoxTexture = StyleBoxTexture.new()
		frame.texture = _skin_texture(String(spec["texture"]), not _is_tiled(spec))
		var expand: Vector4 = _sides(spec.get("expand"))
		for side: int in range(4):
			frame.set_texture_margin(side as Side, margins[side])
			frame.set_expand_margin(side as Side, expand[side])
		var mode: StyleBoxTexture.AxisStretchMode = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		match String(spec.get("edges", "stretch")):
			"tile":
				mode = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			"tile_fit":
				mode = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		frame.axis_stretch_horizontal = mode
		frame.axis_stretch_vertical = mode
		made.frame = frame
	elif spec.has("color"):
		var plain: StyleBoxFlat = flat_style(_skin_color(spec["color"]))
		if spec.has("border"):
			plain.border_color = _skin_color(spec["border"])
			plain.set_border_width_all(int(spec.get("border_width", 1)))
		made.frame = plain
	if spec.get("fill") is Dictionary:
		var fill: Dictionary = spec["fill"]
		made.fill_inset = _sides(spec.get("fill_inset"))
		made.fill_top = _skin_color(fill.get("top", fill.get("color")))
		made.fill_bottom = _skin_color(fill.get("bottom", fill.get("color")), made.fill_top)
		if fill.has("texture"):
			made.fill_texture = _skin_texture(String(fill["texture"]), false)
	_set_padding(made, _sides(spec.get("content"), margins))
	return made


static func _padding_of(made: StyleBox) -> Vector4:
	return Vector4(
		made.content_margin_left, made.content_margin_top,
		made.content_margin_right, made.content_margin_bottom
	)


static func _set_padding(made: StyleBox, content: Vector4) -> void:
	made.content_margin_left = content.x
	made.content_margin_top = content.y
	made.content_margin_right = content.z
	made.content_margin_bottom = content.w


static func _sides(value: Variant, fallback: Vector4 = Vector4.ZERO) -> Vector4:
	if not (value is Array) or (value as Array).size() != 4:
		return fallback
	var sides: Array = value
	return Vector4(float(sides[0]), float(sides[1]), float(sides[2]), float(sides[3]))


## A skin picture that measures as many units as it was drawn for, whatever its resolution.
## Tiled pictures go without mipmaps, which would draw a line at every joint.
static func _skin_texture(path: String, mipmaps: bool = true) -> Texture2D:
	var key: String = path + ("" if mipmaps else "#flat")
	if _textures.has(key):
		return _textures[key] as Texture2D
	var made: ImageTexture = null
	var source: Texture2D = load_ui_texture(path)
	var image: Image = source.get_image() if source != null else null
	if image != null and not image.is_empty():
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		if mipmaps and not is_pixel_skin():
			image.generate_mipmaps()
		made = ImageTexture.create_from_image(image)
		var density: float = maxf(1.0, float(_skin.get("texture_scale", 1)))
		made.set_size_override(Vector2i((Vector2(image.get_size()) / density).round()))
	_textures[key] = made
	return made


## A focusable row with aligned columns whose text changes colour while the focus plate is
## behind it. Build it with list_row(); add columns with add_cell().
class ListRow extends Button:
	var _cells: HBoxContainer = null
	var _cell_colors: Dictionary = {}
	var _shown_on_plate: bool = false

	func _init() -> void:
		theme_type_variation = BUTTON_LIST_ROW
		custom_minimum_size = Vector2(0.0, BUTTON_HEIGHT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cells = HBoxContainer.new()
		_cells.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cells.add_theme_constant_override("separation", SPACE_M)
		add_child(_cells)
		_place_cells()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED and _cells != null:
			_place_cells()

	## width 0 lets the column take the free space (with an ellipsis if too long).
	func add_cell(
		cell_text: String,
		width: float = 0.0,
		variation: StringName = TEXT_BODY,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		color: Color = Color.TRANSPARENT
	) -> Label:
		var cell: Label = TacticalUiTheme.label(cell_text, variation)
		cell.horizontal_alignment = align
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.clip_text = true
		cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if width > 0.0:
			cell.custom_minimum_size.x = width
		else:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cells.add_child(cell)
		_cell_colors[cell] = color
		_paint(cell)
		return cell

	func _draw() -> void:
		var on_plate: bool = has_focus(true)
		if on_plate == _shown_on_plate:
			return
		_shown_on_plate = on_plate
		for cell: Label in _cell_colors:
			_paint(cell)

	func _place_cells() -> void:
		var pad: Vector4 = TacticalUiTheme.box_padding("row")
		_cells.offset_left = pad.x
		_cells.offset_right = -pad.z

	func _paint(cell: Label) -> void:
		var color: Color = _cell_colors[cell]
		if _shown_on_plate:
			cell.add_theme_color_override("font_color", TacticalUiTheme.ON_BONE)
		elif color.a > 0.0:
			cell.add_theme_color_override("font_color", color)
		else:
			cell.remove_theme_color_override("font_color")


# ---------------------------------------------------------------------------
# Component builders
# ---------------------------------------------------------------------------

static func label(text: String, variation: StringName = TEXT_BODY) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.theme_type_variation = variation
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


## Width of a text in a TEXT_* or BUTTON_* variation of the active skin.
static func text_width(text: String, variation: StringName = TEXT_BODY) -> float:
	var shared: Theme = build_theme()
	return ceilf(shared.get_font("font", variation).get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, shared.get_font_size("font_size", variation)
	).x)


## A label that fills its column and wraps.
static func paragraph(text: String, variation: StringName = TEXT_BODY) -> Label:
	var lbl: Label = label(text, variation)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl


static func button(text: String, variation: StringName = BUTTON_SECONDARY) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_button(btn, variation)
	return btn


## Gives any Button or OptionButton the look and height of a BUTTON_* or OPTION_* variation.
static func style_button(btn: Button, variation: StringName) -> void:
	btn.theme_type_variation = variation
	btn.custom_minimum_size.y = float(button_height(variation))
	if not btn.draw.is_connected(_sync_plate_text):
		btn.draw.connect(_sync_plate_text.bind(btn))


const DISABLED_PLATE_ALPHA: float = 0.8


## The focus plate is painted over the hover and pressed boxes, but Button then still uses
## the hover, pressed and disabled text colours. While the plate shows, they all become ON_BONE,
## slightly faded for a disabled button.
static func _sync_plate_text(btn: Button) -> void:
	var on_plate: bool = btn.has_focus(true)
	var shown: Color = btn.get_meta(&"plate_text", Color.TRANSPARENT)
	var wanted: Color = ON_BONE if on_plate else Color.TRANSPARENT
	if shown == wanted:
		return
	for state: String in ["hover", "pressed", "hover_pressed", "disabled"]:
		var color_name: String = "font_%s_color" % state
		if on_plate:
			var fade: float = DISABLED_PLATE_ALPHA if state == "disabled" else 1.0
			btn.add_theme_color_override(color_name, Color(ON_BONE, ON_BONE.a * fade))
		else:
			btn.remove_theme_color_override(color_name)
	btn.set_meta(&"plate_text", wanted)
	# Godot drops a redraw that is asked for while drawing.
	btn.queue_redraw.call_deferred()


## An OptionButton whose list looks like the rest of the interface.
static func option_button(variation: StringName = OPTION_SECONDARY) -> OptionButton:
	var btn: OptionButton = OptionButton.new()
	btn.fit_to_longest_item = false
	btn.clip_text = true
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_button(btn, variation)
	# The list is a window of its own; its frame has see-through corners.
	btn.get_popup().transparent_bg = true
	return btn


static func button_height(variation: StringName) -> int:
	match variation:
		BUTTON_SMALL, BUTTON_DANGER_ON, BUTTON_BARE:
			return BUTTON_HEIGHT_SMALL
		BUTTON_MENU_ROW, OPTION_MENU_ROW, BUTTON_TITLE:
			return MENU_ROW_HEIGHT
		_:
			return BUTTON_HEIGHT


static func list_row() -> ListRow:
	return ListRow.new()


static func panel(variation: StringName = PANEL_DIALOG) -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.theme_type_variation = variation
	return box


static func column(separation: int = SPACE_S) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", separation)
	return box


static func row(separation: int = SPACE_S) -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", separation)
	return box


static func padding(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var box: MarginContainer = MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_left", left)
	box.add_theme_constant_override("margin_top", top)
	box.add_theme_constant_override("margin_right", right)
	box.add_theme_constant_override("margin_bottom", bottom)
	return box


static func hint_bar() -> HintBar:
	return HintBar.new()


## A quiet line between parts of a panel.
static func rule() -> HSeparator:
	return HSeparator.new()


## The skin's decorated divider for title and dialogs; HUD cards use the quiet rule().
static func ornament(key: String = "rule") -> HSeparator:
	var line: HSeparator = rule()
	line.theme_type_variation = ORNAMENTS[key] as StringName
	return line


## False if ornament(key) would only be a line.
static func has_ornament(key: String) -> bool:
	return _group("textures").has(key)


## Table of label/value rows. Put two in a row(SPACE_XL) for two columns of facts.
static func facts() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", SPACE_M)
	grid.add_theme_constant_override("v_separation", SPACE_XS)
	return grid


## Adds a row to facts() and returns its value label. Numbers are right-aligned with tabular
## figures; words (numeric = false) start on a shared left edge and wrap.
static func add_fact(
	grid: GridContainer, fact_name: String, value: String = "", numeric: bool = true
) -> Label:
	var name_label: Label = label(fact_name, TEXT_FACT_NAME)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(name_label)
	var value_label: Label = null
	if numeric:
		value_label = label(value, TEXT_NUMERIC)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		value_label = paragraph(value, TEXT_BODY)
	value_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(value_label)
	value_label.set_meta("fact_name", name_label)
	return value_label


## Shows or hides a whole row, given the value label returned by add_fact() or add_stat().
static func show_fact(value_label: Label, shown: bool) -> void:
	value_label.visible = shown
	var name_label: Control = value_label.get_meta("fact_name", null) as Control
	if name_label != null:
		name_label.visible = shown


## The caption belonging to a value label, to reword it.
static func fact_name_of(value_label: Label) -> Label:
	return value_label.get_meta("fact_name", null) as Label


## Compact "name value" pair for a row of a few numbers. tick draws a small colour mark first.
## Returns the value label; its parent is the whole pair.
static func add_stat(
	parent: Container, stat_name: String, value: String, tick: Color = Color.TRANSPARENT
) -> Label:
	var pair: HBoxContainer = row(SPACE_S)
	if tick.a > 0.0:
		pair.add_child(tick_mark(tick))
	var name_label: Label = label(stat_name, TEXT_CAPTION)
	pair.add_child(name_label)
	var value_label: Label = label(value, TEXT_NUMERIC_STRONG)
	pair.add_child(value_label)
	parent.add_child(pair)
	return value_label


## The same with the faction's shield in front, or its tick.
static func add_faction_stat(parent: Container, stat_name: String, value: String, faction: String) -> Label:
	var value_label: Label = add_stat(parent, stat_name, value)
	var pair: Node = value_label.get_parent()
	pair.add_child(faction_mark(faction))
	pair.move_child(pair.get_child(-1), 0)
	return value_label


## Small upright colour mark, for example a faction in front of its count.
static func tick_mark(color: Color) -> ColorRect:
	var mark: ColorRect = ColorRect.new()
	mark.color = color
	mark.custom_minimum_size = Vector2(STRIPE_WIDTH, SPACE_L)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


## The skin's shield for a faction, or a tick in its colour. Show it wherever a faction
## matters; in some skins the text colours alone are too close.
static func faction_mark(faction: String) -> Control:
	var clean: String = faction.strip_edges().to_lower()
	var shield: Texture2D = picture("icon_" + clean) if clean in ["player", "enemy"] else null
	if shield == null:
		return tick_mark(faction_color(clean))
	var mark: TextureRect = picture_rect(shield)
	var shown: Vector2 = shield.get_size()
	if shown.y > FACTION_MARK_HEIGHT and not is_pixel_skin():
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size = (shown * (FACTION_MARK_HEIGHT / shown.y)).ceil()
	return mark


## Shows a skin picture at its own size.
static func picture_rect(shown: Texture2D) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = shown
	rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A portrait for showing at a given size in units: scaled to the screen's pixels in good
## quality, or to coarse pixels in pixel skins. Rects need texture_filter() to show it well.
static func portrait_picture(portrait: Texture2D, shown_size: float) -> Texture2D:
	if portrait == null:
		return null
	var wanted: int = portrait_pixels(shown_size)
	var key: String = "portrait:%d:%d" % [portrait.get_instance_id(), wanted]
	if not _textures.has(key):
		var image: Image = portrait.get_image()
		if image == null or image.is_empty():
			return portrait
		scale_portrait(image, wanted)
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key] as Texture2D


## Width in pixels of the picture for a portrait shown at a size in units.
static func portrait_pixels(shown_size: float) -> int:
	return maxi(1, roundi(shown_size * 0.5 if is_pixel_skin() else shown_size * _pixels_per_unit()))


## Takes 30 to 150 ms for a large picture, and may run in a thread.
static func scale_portrait(image: Image, wanted: int) -> void:
	if image.is_compressed():
		image.decompress()
	image.resize(
		wanted, maxi(1, roundi(wanted * image.get_height() / float(image.get_width()))), Image.INTERPOLATE_LANCZOS
	)
	# For a window that is made smaller later.
	image.generate_mipmaps()


## Shows a portrait in a rect of the given size in units.
static func show_portrait(rect: TextureRect, portrait: Texture2D, shown_size: float) -> void:
	rect.texture = portrait_picture(portrait, shown_size)
	rect.texture_filter = texture_filter()


## Screen pixels for one unit of the interface: 1 at 1280x720, 3 at 4K.
static func _pixels_per_unit() -> float:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 1.0
	return clampf(tree.root.get_final_transform().get_scale().x, 1.0, 4.0)


## An item, category or badge icon at a size in units: outlined, and scaled down smoothly or
## to coarse pixels, as the skin wants it.
static func icon_rect(icon: Texture2D, shown_size: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.custom_minimum_size = Vector2(shown_size, shown_size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = texture_filter()
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = IconLibrary.get_shown_icon(icon, shown_size)
	return rect


## An amount of gold: a coin and the number.
static func gold_amount(amount: String, variation: StringName = TEXT_NUMERIC_STRONG) -> HBoxContainer:
	var pair: HBoxContainer = row(SPACE_XS)
	var number: Label = label(amount, variation)
	number.name = "Amount"
	pair.add_child(icon_rect(IconLibrary.get_badge_icon("coin"), COIN_SIZE))
	pair.add_child(number)
	return pair


## Draws the skin's frame around the whole screen, if it has one. The mouse goes through it.
static func add_screen_border(screen: Control) -> void:
	var border: SkinBox = screen_border()
	if border == null:
		return
	var frame: Panel = Panel.new()
	frame.name = "ScreenBorder"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", border)
	screen.add_child(frame)


## Puts a FRAME_* of the skin over a picture. The frame overlaps the picture's edge.
static func framed(content: Control, frame: StringName) -> PanelContainer:
	var holder: PanelContainer = panel(frame)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(content)
	var over: Panel = Panel.new()
	over.theme_type_variation = String(frame) + "Over"
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(over)
	return holder


## Bar without text; height is that of the colour inside the frame. Set min/max/value on it, and the colour with set_gauge_color().
static func gauge(height: int = SPACE_S, color: Color = HEALTH_HIGH) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	var frame: Vector4 = box_padding("gauge")
	bar.custom_minimum_size = Vector2(0.0, height + frame.y + frame.w)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_gauge_color(bar, color)
	return bar


static func set_gauge_color(bar: ProgressBar, color: Color) -> void:
	bar.add_theme_stylebox_override("fill", _gauge_fill(color))


## The colour a gauge() shows now.
static func gauge_color(bar: ProgressBar) -> Color:
	var fill: SkinBox = bar.get_theme_stylebox("fill") as SkinBox
	if fill != null and fill.frame is StyleBoxTexture:
		return (fill.frame as StyleBoxTexture).modulate_color
	if fill != null and fill.frame is StyleBoxFlat:
		return (fill.frame as StyleBoxFlat).bg_color
	return Color.TRANSPARENT


## The fill lies inside the frame of the empty bar.
static func _gauge_fill(color: Color) -> SkinBox:
	var fill: SkinBox = box("gauge_fill")
	fill.inset = box_padding("gauge")
	if fill.frame is StyleBoxTexture:
		(fill.frame as StyleBoxTexture).modulate_color = color
	elif fill.frame is StyleBoxFlat:
		(fill.frame as StyleBoxFlat).bg_color = color
	return fill


static func health_color(ratio: float) -> Color:
	if ratio > 0.60:
		return HEALTH_HIGH
	if ratio > 0.30:
		return HEALTH_MID
	return HEALTH_LOW


## What the keys do on a screen: a key cap and a word each, in one row that wraps when it has to.
class HintBar extends HFlowContainer:
	## The same as plain text, "Enter Select • Esc Close".
	var text: String = "":
		get:
			var parts: PackedStringArray = PackedStringArray()
			for hint: PackedStringArray in _hints:
				var keys: PackedStringArray = PackedStringArray()
				for key_name: String in hint[0].split(" / ", false):
					keys.append(MOUSE_KEY_NAMES.get(key_name, key_name))
				parts.append("%s %s" % [" / ".join(keys), hint[1]])
			return " • ".join(parts)
	const ARROW_KEYS: Dictionary[String, String] = { "Up": "↑", "Down": "↓", "Left": "←", "Right": "→" }
	## Never wraps, and is as wide as its hints.
	var is_one_line: bool = false
	var _hints: Array[PackedStringArray] = []

	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN or not is_one_line:
			return
		var width: float = -SPACE_L
		for hint: Node in get_children():
			width += SPACE_L + (hint as Control).get_combined_minimum_size().x
		custom_minimum_size.x = maxf(0.0, ceilf(width))

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_theme_constant_override("h_separation", SPACE_L)
		add_theme_constant_override("v_separation", SPACE_XS)

	## Pairs of key and word; see key_hint() for the way to write several keys.
	func set_hints(hints: Array[PackedStringArray]) -> void:
		if hints == _hints and get_child_count() == hints.size():
			return
		_hints = hints.duplicate()
		for old: Node in get_children():
			remove_child(old)
			old.queue_free()
		for hint: PackedStringArray in _hints:
			add_child(TacticalUiTheme.key_hint(hint[0], hint[1]))

	## Names the keys of the device in use. An entry is [actions apart by spaces, word]. A mouse
	## points at things instead of moving a focus, so it gets no entry for moving.
	func set_actions(config: InputConfig, device: String, entries: Array[PackedStringArray]) -> void:
		var known: InputConfig = config if config != null else InputConfig.new()
		var used: String = device if device != "" else InputRouter.DEVICE_KEYBOARD
		var hints: Array[PackedStringArray] = []
		for entry: PackedStringArray in entries:
			if used == InputRouter.DEVICE_MOUSE and entry[0].begins_with("move_"):
				continue
			var keys: PackedStringArray = PackedStringArray()
			for action: String in entry[0].split(" ", false):
				keys.append(_key_for(known, action, used))
			hints.append(PackedStringArray([" / ".join(keys), entry[1]]))
		set_hints(hints)

	## Arrow keys, where they are bound, say more than letters. Clicking has no binding.
	static func _key_for(config: InputConfig, action: String, device: String) -> String:
		if device == InputRouter.DEVICE_MOUSE and action == "confirm":
			return "LMB"
		if device == InputRouter.DEVICE_KEYBOARD and action.begins_with("move_"):
			for key_name: String in config.format_action_hints(action, device, 9).split("/", false):
				if ARROW_KEYS.has(key_name):
					return ARROW_KEYS[key_name]
		return config.format_action_hint(action, device)

	func get_hints() -> Array[PackedStringArray]:
		return _hints


## "Enter Select": the key as a key cap, what it does in secondary text. Single characters
## apart by spaces ("↑ ↓") and names apart by " / " get a cap each.
static func key_hint(key: String, action: String, action_style: StringName = TEXT_CAPTION) -> HBoxContainer:
	var hint: HBoxContainer = row(SPACE_XS + 2)
	var names: PackedStringArray = key.split(" / ", false)
	if names.size() == 1 and key.length() == 3 and key[1] == " ":
		names = key.split(" ", false)
	var caps: HBoxContainer = row(SPACE_XS)
	var pad: Vector4 = box_padding("key")
	var shared: Theme = build_theme()
	var cap_height: float = ceilf(pad.y + pad.w + shared.get_font("font", TEXT_KEY).get_height(
		shared.get_font_size("font_size", TEXT_KEY)
	))
	for short_name: String in names:
		var key_name: String = String(MOUSE_KEY_NAMES.get(short_name, short_name))
		var cap: PanelContainer = panel(PANEL_KEY)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var key_label: Label = label(key_name, TEXT_KEY)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_child(key_label)
		# A single letter gets a square key, a word some air at its ends.
		cap.custom_minimum_size.x = maxf(cap_height, text_width(key_name, TEXT_KEY) + SPACE_S)
		caps.add_child(cap)
	hint.add_child(caps)
	if not action.is_empty():
		hint.add_child(label(action, action_style))
	return hint


static func faction_color(faction: String) -> Color:
	match faction.strip_edges().to_lower():
		"player":
			return BLUE
		"enemy":
			return RED
		"ally":
			return GREEN
		_:
			return BONE_DIM


static func faction_field(faction: String) -> Color:
	match faction.strip_edges().to_lower():
		"player":
			return BLUE_FIELD
		"enemy":
			return RED_FIELD
		"ally":
			return GREEN_FIELD
		_:
			return RAISED


## HUD card. flush leaves out the padding, for cards that start with a colour band; a skin
## whose cards have a frame keeps it, so nothing touches the frame.
static func card_style(flush: bool = false) -> StyleBox:
	var card: SkinBox = box("card")
	if flush and card.frame is StyleBoxFlat:
		_set_padding(card, Vector4.ZERO)
	return card


## Colour band: the phase header, passing banners, the head of the result screen. color is
## one of the *_FIELD colours; pad_x and pad_y are the least padding.
static func band_style(color: Color, pad_x: int = CARD_PADDING, pad_y: int = 2) -> StyleBox:
	var band: SkinBox = null
	if color == BLUE_FIELD:
		band = box("band_player")
	elif color == RED_FIELD:
		band = box("band_enemy")
	elif color == GREEN_FIELD:
		band = box("band_ally")
	else:
		band = _make_box({ "color": "#" + color.to_html(), "content": [0, 0, 0, 0] })
	var pad: Vector4 = _padding_of(band)
	_set_padding(band, Vector4(maxf(pad.x, pad_x), maxf(pad.y, pad_y), maxf(pad.z, pad_x), maxf(pad.w, pad_y)))
	return band


## Card with a colour stripe at the left of its content: a unit's faction, or GOLD for the
## objective.
static func striped_card_style(stripe: Color) -> StyleBox:
	var card: SkinBox = box("card")
	card.stripe = stripe
	card.content_margin_left += STRIPE_WIDTH + SPACE_S
	return card


## Plain filled rectangle, square corners, no border.
static func flat_style(color: Color, pad_x: int = 0, pad_y: int = 0) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.anti_aliasing = false
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box


## Splits "Turns 6  •  Difficulty: Normal" into [name, value] pairs. A part with no value
## keeps an empty name.
static func parse_facts(text: String) -> Array[PackedStringArray]:
	var pairs: Array[PackedStringArray] = []
	for part: String in text.replace("·", "•").split("•", false):
		var clean: String = part.strip_edges()
		if clean == "":
			continue
		var cut: int = clean.find(":")
		if cut > 0:
			pairs.append(PackedStringArray([clean.substr(0, cut).strip_edges(), clean.substr(cut + 1).strip_edges()]))
			continue
		cut = clean.rfind(" ")
		if cut > 0 and clean.substr(cut + 1, 1).is_valid_int():
			pairs.append(PackedStringArray([clean.substr(0, cut).strip_edges(), clean.substr(cut + 1)]))
		else:
			pairs.append(PackedStringArray(["", clean]))
	return pairs


## "REINFORCEMENTS — ENEMY (2)" becomes "Reinforcements — enemy (2)". Mixed case is kept.
static func sentence_case(text: String) -> String:
	if text != text.to_upper():
		return text
	return text.substr(0, 1) + text.substr(1).to_lower()


# ---------------------------------------------------------------------------
# Fonts
# ---------------------------------------------------------------------------

## A FONT_* role or a font file, with lining figures. tabular gives all digits the same width.
static func font(path: String = FONT_REGULAR, tabular: bool = false) -> Font:
	var key: String = path + ("#tab" if tabular else "")
	if _fonts.has(key):
		return _fonts[key] as Font
	var spec: Dictionary = _font_spec(path)
	var face: FontVariation = FontVariation.new()
	face.base_font = _load_font(String(spec["path"]), bool(spec.get("pixel", false)))
	var ts: TextServer = TextServerManager.get_primary_interface()
	var features: Dictionary = { ts.name_to_tag("lnum"): 1 }
	if tabular:
		features[ts.name_to_tag("tnum")] = 1
	face.opentype_features = features
	if spec.has("wght"):
		face.variation_opentype = { ts.name_to_tag("wght"): int(spec["wght"]) }
	# Moves faces that sit low or high in their line box, so that text centres by eye.
	face.baseline_offset = float(spec.get("baseline", 0.0))
	var fallbacks: Array[Font] = [_load_font(FONT_SYMBOLS), _load_font(FONT_BOLD)]
	face.fallbacks = fallbacks
	_fonts[key] = face
	return face


## The size at which a face shows a SIZE_*: skins correct the apparent size of their fonts,
## and pixel fonts only exist in multiples of their step.
static func text_size(size: int, path: String = FONT_REGULAR) -> int:
	var spec: Dictionary = _font_spec(path)
	var scaled: float = size * float(spec.get("scale", 1.0))
	var step: int = int(spec.get("size_step", 0))
	return maxi(1, roundi(scaled / step)) * step if step > 0 else roundi(scaled)


static func _font_spec(path: String) -> Dictionary:
	if not FONT_ROLES.has(path):
		return { "path": path }
	var role: String = FONT_ROLES[path]
	var spec: Variant = _group("fonts").get(role)
	if spec is Dictionary and UiSkinRules.has_file(String((spec as Dictionary).get("path", ""))):
		return spec as Dictionary
	return (PLAIN_SKIN["fonts"] as Dictionary)[role] as Dictionary


static func _load_font(path: String, pixel: bool = false) -> Font:
	if _fonts.has("file:" + path):
		return _fonts["file:" + path] as Font
	var loaded: Font = null
	if ResourceLoader.exists(path) and _is_import_usable(path):
		loaded = ResourceLoader.load(path) as Font
	if loaded == null:
		# Not imported yet (fresh checkout run headless): read the file itself.
		var file: FontFile = FontFile.new()
		if file.load_dynamic_font(ProjectSettings.globalize_path(path)) == OK:
			loaded = file
		else:
			loaded = ThemeDB.fallback_font
	if loaded is FontFile and loaded != ThemeDB.fallback_font:
		var face: FontFile = loaded as FontFile
		# Even letter spacing at 1.5x window scale; hard pixels for pixel fonts.
		face.antialiasing = TextServer.FONT_ANTIALIASING_NONE if pixel else TextServer.FONT_ANTIALIASING_GRAY
		face.hinting = TextServer.HINTING_NONE
		face.subpixel_positioning = (
			TextServer.SUBPIXEL_POSITIONING_DISABLED if pixel else TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
		)
	_fonts["file:" + path] = loaded
	return loaded


# ---------------------------------------------------------------------------
# Drawing and texture helpers
# ---------------------------------------------------------------------------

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
	if ResourceLoader.exists(res_path) and _is_import_usable(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)

	return null


static func _is_import_usable(res_path: String) -> bool:
	# Guards against stale/invalid .import files (e.g., assets generated mid-import):
	# if the import metadata is invalid or its imported file is absent, fall back to
	# reading the source file directly instead of triggering engine load errors.
	var import_path: String = res_path + ".import"
	if not FileAccess.file_exists(import_path):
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
	return FileAccess.file_exists(ctex_path)


# ---------------------------------------------------------------------------
# Theme
# ---------------------------------------------------------------------------

## Panel background. A new copy each call, so callers may change its margins.
static func make_panel_style(_parchment: bool = false) -> StyleBox:
	return box("card")


## States of a plain Button that names no variation.
static func make_button_style(state: String) -> StyleBox:
	return box("button" if state == "normal" else "button_" + state)


## The shared theme. Set it once on a screen's root control; do not modify it.
static func build_theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_fill_theme(_theme)
	return _theme


## Sets the same entries for every skin, so that refilling leaves nothing of the old one.
static func _fill_theme(theme: Theme) -> void:
	theme.default_font = font(FONT_REGULAR)
	theme.default_font_size = text_size(SIZE_BODY)
	_add_text_styles(theme)
	_add_panel_styles(theme)
	_add_button_styles(theme)
	_add_widget_styles(theme)


static func _add_text_styles(theme: Theme) -> void:
	theme.set_color("font_color", "Label", BONE)
	theme.set_color("font_outline_color", "Label", OVER_BOARD_OUTLINE)
	theme.set_color("font_shadow_color", "Label", Color.TRANSPARENT)
	theme.set_constant("outline_size", "Label", 0)
	theme.set_constant("line_spacing", "Label", 2 if is_pixel_skin() else 1)
	theme.set_font("font", "Label", font(FONT_REGULAR))
	theme.set_font_size("font_size", "Label", text_size(SIZE_BODY))

	_text_style(theme, TEXT_BODY, FONT_REGULAR, SIZE_BODY, BONE)
	_text_style(theme, TEXT_STRONG, FONT_BOLD, SIZE_BODY, BONE)
	_text_style(theme, TEXT_CAPTION, FONT_MEDIUM, SIZE_CAPTION, BONE_DIM)
	_text_style(theme, TEXT_FACT_NAME, FONT_REGULAR, SIZE_BODY, BONE_DIM)
	_text_style(theme, TEXT_LEAD, FONT_BOLD, SIZE_LEAD, BONE)
	_text_style(theme, TEXT_NUMERIC, FONT_MEDIUM, SIZE_BODY, BONE, true)
	_text_style(theme, TEXT_NUMERIC_STRONG, FONT_BOLD, SIZE_BODY, BONE, true)
	_text_style(theme, TEXT_NUMERIC_SMALL, FONT_BOLD, SIZE_CAPTION, BONE, true)
	_text_style(theme, TEXT_OBJECTIVE, FONT_BOLD, SIZE_BODY, GOLD)
	_text_style(theme, TEXT_KEY, FONT_BOLD, SIZE_CAPTION, BONE)
	_heading_style(theme, TEXT_SUBHEADING, FONT_HEADING, SIZE_LEAD, HEADING)
	_heading_style(theme, TEXT_HEADING, FONT_HEADING, SIZE_HEADING, HEADING)
	_heading_style(theme, TEXT_TITLE, FONT_HEADING, SIZE_TITLE, HEADING)
	_heading_style(theme, TEXT_DISPLAY, FONT_DISPLAY, SIZE_DISPLAY, HEADING)
	_heading_style(theme, TEXT_HERO, FONT_DISPLAY, SIZE_HERO, HEADING)
	_heading_style(theme, TEXT_BAND, FONT_HEADING, SIZE_LEAD, ON_FIELD)
	_heading_style(theme, TEXT_BAND_DISPLAY, FONT_DISPLAY, SIZE_DISPLAY, ON_FIELD)
	_text_style(theme, TEXT_BAND_VALUE, FONT_BOLD, SIZE_BODY, ON_FIELD, true)
	_text_style(theme, TEXT_OVER_BOARD, FONT_BOLD, SIZE_BODY, OVER_BOARD_TEXT)
	theme.set_constant("outline_size", TEXT_OVER_BOARD, 5)

	theme.set_type_variation("GoldLabel", "Label")
	theme.set_color("font_color", "GoldLabel", HEADING)
	theme.set_type_variation("ParchmentLabel", "Label")
	theme.set_color("font_color", "ParchmentLabel", BONE)

	theme.set_color("default_color", "RichTextLabel", BONE)
	theme.set_constant("outline_size", "RichTextLabel", 0)
	theme.set_font("normal_font", "RichTextLabel", font(FONT_REGULAR))
	theme.set_font("bold_font", "RichTextLabel", font(FONT_BOLD))
	theme.set_font_size("normal_font_size", "RichTextLabel", text_size(SIZE_BODY))
	theme.set_font_size("bold_font_size", "RichTextLabel", text_size(SIZE_BODY, FONT_BOLD))

	theme.set_stylebox("panel", "TooltipPanel", box("tooltip"))
	theme.set_color("font_color", "TooltipLabel", BONE)
	theme.set_font("font", "TooltipLabel", font(FONT_REGULAR))
	theme.set_font_size("font_size", "TooltipLabel", text_size(SIZE_CAPTION))


static func _text_style(
	theme: Theme, variation: StringName, face: String, size: int, color: Color, tabular: bool = false
) -> void:
	theme.set_type_variation(variation, "Label")
	theme.set_font("font", variation, font(face, tabular))
	theme.set_font_size("font_size", variation, text_size(size, face))
	theme.set_color("font_color", variation, color)


## Text style with the skin's optional shadow, one art pixel wide.
static func _heading_style(theme: Theme, variation: StringName, face: String, size: int, color: Color) -> void:
	_text_style(theme, variation, face, size, color)
	theme.set_color("font_shadow_color", variation, _skin_color(_group("palette").get("text_shadow")))
	theme.set_constant("shadow_offset_x", variation, 2 if is_pixel_skin() else 0)
	theme.set_constant("shadow_offset_y", variation, 2 if is_pixel_skin() else 1)
	theme.set_constant("shadow_outline_size", variation, 0)


static func _add_panel_styles(theme: Theme) -> void:
	theme.set_stylebox("panel", "Panel", make_panel_style())
	theme.set_stylebox("panel", "PanelContainer", make_panel_style())
	_panel_style(theme, "ParchmentPanel", make_panel_style())
	_panel_style(theme, PANEL_DIALOG, dialog_box())
	_panel_style(theme, PANEL_TITLE_MENU, box("title_menu"))
	_panel_style(theme, PANEL_TITLE_BRIEFING, box("title_briefing"))
	_panel_style(theme, PANEL_CARD, card_style())
	_panel_style(theme, PANEL_CARD_FLUSH, card_style(true))
	_panel_style(theme, PANEL_SLIM, box("slim"))
	_panel_style(theme, PANEL_OBJECTIVE, box("objective"))
	_panel_style(theme, PANEL_POPUP, box("popup"))
	_panel_style(theme, PANEL_WELL, box("well"))
	_panel_style(theme, PANEL_KEY, box("key"))
	_frame_style(theme, FRAME_PORTRAIT, "portrait")
	_frame_style(theme, FRAME_MINIMAP, "minimap")


## The frame of a dialog. Large corner ornaments reach over the skin's own padding; the content
## keeps clear of them at the sides.
static func dialog_box() -> SkinBox:
	var made: SkinBox = box("dialog")
	var picture_frame: StyleBoxTexture = made.frame as StyleBoxTexture
	if picture_frame == null:
		return made
	for side: Side in [SIDE_LEFT, SIDE_RIGHT] as Array[Side]:
		var corner: float = snappedf(picture_frame.get_texture_margin(side) * CORNER_SHARE, 4.0)
		made.set_content_margin(side, maxf(made.get_margin(side), minf(corner, MAX_CORNER)))
	return made


static func _panel_style(theme: Theme, variation: StringName, made: StyleBox) -> void:
	theme.set_type_variation(variation, "PanelContainer")
	theme.set_stylebox("panel", variation, made)


## Padding below the picture, and the frame itself on a second panel over the picture.
static func _frame_style(theme: Theme, variation: StringName, slot: String) -> void:
	var pad: Vector4 = box_padding(slot)
	var under: StyleBoxEmpty = StyleBoxEmpty.new()
	_set_padding(under, pad)
	_panel_style(theme, variation, under)
	var over: SkinBox = box(slot)
	over.inset = -pad
	theme.set_type_variation(String(variation) + "Over", "Panel")
	theme.set_stylebox("panel", String(variation) + "Over", over)


static func _add_button_styles(theme: Theme) -> void:
	for type: StringName in [&"Button", &"OptionButton"]:
		_button_boxes(theme, type, "button")
		_button_text(theme, type, FONT_MEDIUM, SIZE_BODY, ON_BUTTON)
		theme.set_constant("outline_size", type, 0)
		theme.set_constant("align_to_largest_stylebox", type, 1)
	theme.set_constant("modulate_arrow", "OptionButton", 1)
	theme.set_constant("arrow_margin", "OptionButton", SPACE_M)
	var arrow: Texture2D = picture("arrow_down")
	if arrow == null:
		arrow = ThemeDB.get_default_theme().get_icon("arrow", "OptionButton")
	theme.set_icon("arrow", "OptionButton", arrow)

	_button_style(theme, BUTTON_PRIMARY, &"Button", "button", FONT_BOLD, SIZE_BODY, ON_BUTTON)
	_button_style(theme, BUTTON_SECONDARY, &"Button", "button", FONT_MEDIUM, SIZE_BODY, ON_BUTTON)
	_button_style(theme, BUTTON_SMALL, &"Button", "button", FONT_MEDIUM, SIZE_CAPTION, ON_BUTTON, true)
	_button_style(theme, BUTTON_DANGER_ON, &"Button", "button", FONT_MEDIUM, SIZE_CAPTION, ON_FIELD, true)
	_button_style(theme, BUTTON_MENU_ROW, &"Button", "row", FONT_MEDIUM, SIZE_LEAD, BONE)
	_button_style(theme, BUTTON_TITLE, &"Button", "button", FONT_MEDIUM, SIZE_LEAD, ON_BUTTON)
	_button_style(theme, BUTTON_LIST_ROW, &"Button", "row", FONT_MEDIUM, SIZE_BODY, BONE)
	_button_style(theme, OPTION_MENU_ROW, &"OptionButton", "button", FONT_MEDIUM, SIZE_LEAD, ON_BUTTON)
	_button_style(theme, OPTION_SECONDARY, &"OptionButton", "button", FONT_MEDIUM, SIZE_BODY, ON_BUTTON)
	for option: StringName in [OPTION_MENU_ROW, OPTION_SECONDARY]:
		theme.set_stylebox("normal", option, box("selector"))
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var alarm: SkinBox = box("band_enemy")
		_set_padding(alarm, _padding_of(theme.get_stylebox(state, BUTTON_SMALL)))
		theme.set_stylebox(state, BUTTON_DANGER_ON, alarm)
	theme.set_type_variation(BUTTON_BARE, "Button")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		theme.set_stylebox(state, BUTTON_BARE, StyleBoxEmpty.new())


## small keeps the skin's box but pulls the text closer to its ends.
static func _button_style(
	theme: Theme, variation: StringName, base: StringName, slot: String,
	face: String, size: int, color: Color, small: bool = false
) -> void:
	theme.set_type_variation(variation, base)
	_button_boxes(theme, variation, slot, small)
	_button_text(theme, variation, face, size, color)
	theme.set_constant("align_to_largest_stylebox", variation, 1)
	theme.set_constant("h_separation", variation, SPACE_S)


static func _button_boxes(theme: Theme, type: StringName, slot: String, small: bool = false) -> void:
	var slots: Dictionary = {
		"normal": slot, "hover": slot + "_hover", "disabled": slot + "_disabled", "focus": slot + "_focus",
		# Rows have no pressed box of their own.
		"pressed": "button_pressed" if slot == "button" else slot + "_hover",
	}
	slots["hover_pressed"] = slots["pressed"]
	for state: String in slots:
		var made: SkinBox = box(String(slots[state]))
		if small:
			var pad: Vector4 = _padding_of(made)
			_set_padding(made, Vector4(
				maxf(SMALL_BUTTON_PADDING, roundf(pad.x * 0.5)), minf(pad.y, 2.0),
				maxf(SMALL_BUTTON_PADDING, roundf(pad.z * 0.5)), minf(pad.w, 2.0)
			))
		theme.set_stylebox(state, type, made)


static func _button_text(theme: Theme, type: StringName, face: String, size: int, color: Color) -> void:
	for role: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(role, type, color)
	theme.set_color("font_focus_color", type, ON_BONE)
	theme.set_color("font_disabled_color", type, BONE_FAINT)
	theme.set_font("font", type, font(face))
	theme.set_font_size("font_size", type, text_size(size, face))


static func _add_widget_styles(theme: Theme) -> void:
	theme.set_stylebox("panel", "PopupMenu", box("popup"))
	theme.set_stylebox("hover", "PopupMenu", box("row_focus"))
	theme.set_color("font_color", "PopupMenu", BONE)
	theme.set_color("font_hover_color", "PopupMenu", ON_BONE)
	theme.set_color("font_disabled_color", "PopupMenu", BONE_FAINT)
	theme.set_constant("outline_size", "PopupMenu", 0)
	theme.set_constant("v_separation", "PopupMenu", SPACE_M)
	theme.set_constant("h_separation", "PopupMenu", SPACE_S)
	theme.set_constant("item_start_padding", "PopupMenu", SPACE_S)
	theme.set_constant("item_end_padding", "PopupMenu", SPACE_S)
	theme.set_font("font", "PopupMenu", font(FONT_REGULAR))
	theme.set_font_size("font_size", "PopupMenu", text_size(SIZE_BODY))

	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = EDGE
	line.thickness = 2 if is_pixel_skin() else 1
	line.grow_begin = 0.0
	line.grow_end = 0.0
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", line.thickness)
	var upright: StyleBoxLine = line.duplicate() as StyleBoxLine
	upright.vertical = true
	theme.set_stylebox("separator", "VSeparator", upright)
	theme.set_constant("separation", "VSeparator", line.thickness)
	for key: String in ORNAMENTS:
		_ornament_style(theme, ORNAMENTS[key] as StringName, key, line)

	theme.set_stylebox("background", "ProgressBar", box("gauge"))
	theme.set_stylebox("fill", "ProgressBar", _gauge_fill(HEALTH_HIGH))
	theme.set_color("font_color", "ProgressBar", BONE)
	theme.set_constant("outline_size", "ProgressBar", 0)
	theme.set_font_size("font_size", "ProgressBar", text_size(SIZE_CAPTION))

	for bar: String in ["VScrollBar", "HScrollBar"]:
		var track: SkinBox = box("scroll")
		# The padding across the bar is what gives it its thickness.
		var across: float = SPACE_XS
		_set_padding(track, Vector4(across, 0.0, across, 0.0) if bar == "VScrollBar" else Vector4(0.0, across, 0.0, across))
		theme.set_stylebox("scroll", bar, track)
		for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var grabber: SkinBox = box("scroll_grabber")
			if grabber.frame is StyleBoxFlat and state != "grabber":
				(grabber.frame as StyleBoxFlat).bg_color = BONE_DIM
			theme.set_stylebox(state, bar, grabber)


## A decorated divider: a picture of the skin, or its plain line.
static func _ornament_style(theme: Theme, variation: StringName, key: String, line: StyleBoxLine) -> void:
	theme.set_type_variation(variation, "HSeparator")
	var spec: Variant = _group("textures").get(key)
	var made: StyleBox = line
	if spec is Dictionary and _is_box_usable(spec as Dictionary):
		var strip: SkinBox = _make_box(spec as Dictionary)
		if strip.frame is StyleBoxTexture:
			_set_padding(strip, Vector4(0.0, (strip.frame as StyleBoxTexture).texture.get_height(), 0.0, 0.0))
		made = strip
	elif spec is String and picture(key) != null:
		var ornament: OrnamentBox = OrnamentBox.new()
		ornament.ornament = picture(key)
		made = ornament
	theme.set_stylebox("separator", variation, made)
	theme.set_constant("separation", variation, roundi(maxf(line.thickness, made.get_minimum_size().y)))
