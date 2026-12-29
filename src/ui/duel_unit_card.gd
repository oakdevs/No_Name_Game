class_name DuelUnitCard
extends PanelContainer
## One fighter's card under the duel: who it is, health, weapon, and what its blows can do.
## Low on purpose: the camera of the 3D duel frames the fight above the card's upper edge.

## Where a card would be higher, its lines move together, which have room to spare above and below
## their letters, and then its padding gives way by the few units that every frame can spare.
const WANTED_HEIGHT: float = 112.0
const SPARE_LINE_ROOM: float = 5.0
const SPARE_PADDING: float = 4.0
const PORTRAIT_SIZE: float = 68.0
const ICON_SIZE: float = 32.0
const TAG_ICON_SIZE: float = 16.0
const ARROW_ICON_SIZE: float = 14.0
const NO_VALUE: String = "–"

var portrait_frame: PanelContainer = null
var portrait_rect: TextureRect = null
## The name's first letter, for a unit without a portrait.
var monogram: Label = null
var name_label: Label = null
var hp_bar: ProgressBar = null
var hp_label: Label = null
var weapon_icon: TextureRect = null
var weapon_label: Label = null
var badges: HBoxContainer = null
var odds: HBoxContainer = null
var damage_label: Label = null
var hit_label: Label = null
var critical_label: Label = null
var no_counter_label: Label = null

## Four lines in two columns, one inside the other: three gaps.
var _columns: Array[VBoxContainer] = []
var _mark_slot: HBoxContainer = null
var _health_color: Color = Color.TRANSPARENT


## The portrait is at the outer edge: left for the left fighter, right for the right one.
func _init(on_left: bool = true) -> void:
	theme_type_variation = TacticalUiTheme.PANEL_CARD
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	add_child(line)
	var info: VBoxContainer = TacticalUiTheme.column(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(info)
	_build_portrait()
	line.add_child(portrait_frame)
	if on_left:
		line.move_child(portrait_frame, 0)

	var name_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	info.add_child(name_row)
	_mark_slot = TacticalUiTheme.row(0)
	name_row.add_child(_mark_slot)
	name_label = _trimmed(TacticalUiTheme.TEXT_SUBHEADING)
	name_row.add_child(name_label)

	var hp_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	info.add_child(hp_row)
	hp_row.add_child(TacticalUiTheme.label("HP", TacticalUiTheme.TEXT_CAPTION))
	hp_bar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S)
	hp_row.add_child(hp_bar)
	hp_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(hp_label)

	var arms: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	info.add_child(arms)
	weapon_icon = TacticalUiTheme.icon_rect(null, ICON_SIZE)
	arms.add_child(weapon_icon)
	var lines: VBoxContainer = TacticalUiTheme.column(0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arms.add_child(lines)
	_columns = [info, lines]
	var weapon_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	lines.add_child(weapon_row)
	weapon_label = _trimmed(TacticalUiTheme.TEXT_BODY)
	weapon_row.add_child(weapon_label)
	badges = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	weapon_row.add_child(badges)
	weapon_row.resized.connect(_fit_badges)

	odds = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	lines.add_child(odds)
	damage_label = TacticalUiTheme.add_stat(odds, "Damage", NO_VALUE)
	hit_label = TacticalUiTheme.add_stat(odds, "Hit", NO_VALUE)
	critical_label = TacticalUiTheme.add_stat(odds, "Critical", NO_VALUE)
	for pair: Node in odds.get_children():
		(pair as HBoxContainer).add_theme_constant_override("separation", TacticalUiTheme.SPACE_XS)
	no_counter_label = TacticalUiTheme.label("No counter", TacticalUiTheme.TEXT_CAPTION)
	no_counter_label.visible = false
	lines.add_child(no_counter_label)


func _ready() -> void:
	var excess: float = get_combined_minimum_size().y - WANTED_HEIGHT
	if excess <= 0.0:
		return
	var step: float = 2.0 if TacticalUiTheme.is_pixel_skin() else 1.0
	var overlap: float = floorf(minf(ceilf(excess / 3.0), SPARE_LINE_ROOM) / step) * step
	for column: VBoxContainer in _columns:
		column.add_theme_constant_override("separation", -int(overlap))
	excess -= 3.0 * overlap
	if excess <= 0.0:
		return
	var frame: StyleBox = TacticalUiTheme.card_style()
	for side: Side in [SIDE_TOP, SIDE_BOTTOM] as Array[Side]:
		frame.set_content_margin(side, frame.get_margin(side) - minf(ceilf(0.5 * excess), SPARE_PADDING))
	add_theme_stylebox_override("panel", frame)


func show_unit(unit_name: String, faction: String, portrait: Texture2D) -> void:
	UiScreen.remove_children(_mark_slot)
	_mark_slot.add_child(TacticalUiTheme.faction_mark(faction))
	name_label.text = unit_name
	TacticalUiTheme.show_portrait(portrait_rect, portrait, PORTRAIT_SIZE)
	portrait_rect.visible = portrait != null
	monogram.visible = portrait == null
	var clean: String = unit_name.strip_edges()
	monogram.text = "?" if clean.is_empty() else clean.left(1).to_upper()


func show_health(hp: float, max_hp: int) -> void:
	var top: int = maxi(1, max_hp)
	hp_bar.max_value = float(top)
	hp_bar.value = hp
	var color: Color = TacticalUiTheme.health_color(hp / float(top))
	if color != _health_color:
		_health_color = color
		TacticalUiTheme.set_gauge_color(hp_bar, color)
	# As wide as it can get, so that the bar keeps its length while the health runs down.
	hp_label.custom_minimum_size.x = TacticalUiTheme.text_width("%d/%d" % [top, top], TacticalUiTheme.TEXT_NUMERIC_STRONG)
	hp_label.text = "%d/%d" % [clampi(roundi(hp), 0, top), top]


func show_weapon(weapon: ItemDef, fallback_name: String) -> void:
	weapon_label.text = weapon.name if weapon != null and weapon.name != "" else fallback_name
	weapon_icon.texture = (
		IconLibrary.get_shown_icon(IconLibrary.get_item_icon(weapon), ICON_SIZE) if weapon != null else null
	)
	weapon_icon.visible = weapon_icon.texture != null
	_fit_badges()


func show_badges(triangle: int, is_effective: bool) -> void:
	UiScreen.remove_children(badges)
	if triangle > 0:
		_add_badge("tri_up", "Advantage", TacticalUiTheme.GREEN)
	elif triangle < 0:
		_add_badge("tri_down", "Disadvantage", TacticalUiTheme.RED)
	if is_effective:
		_add_badge("effective", "Effective", TacticalUiTheme.GREEN)
	_fit_badges()


## With two badges beside a long weapon name, the arrow says enough without its word.
func _fit_badges() -> void:
	if badges.get_child_count() < 2:
		return
	var word: Label = badges.get_child(0).get_child(1) as Label
	word.visible = true
	var wanted: float = (
		TacticalUiTheme.text_width(weapon_label.text)
		+ TacticalUiTheme.SPACE_M
		+ badges.get_combined_minimum_size().x
	)
	word.visible = wanted <= (weapon_label.get_parent() as Control).size.x


## A value below zero is not known.
func show_odds(damage: int, hit: int, critical: int) -> void:
	odds.visible = true
	no_counter_label.visible = false
	damage_label.text = "%d" % damage if damage >= 0 else NO_VALUE
	hit_label.text = "%d%%" % hit if hit >= 0 else NO_VALUE
	critical_label.text = "%d%%" % critical if critical >= 0 else NO_VALUE


func show_no_counter() -> void:
	odds.visible = false
	no_counter_label.visible = true


func _add_badge(icon_id: String, text: String, color: Color) -> void:
	var badge: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	var icon_size: float = ARROW_ICON_SIZE if icon_id.begins_with("tri_") else TAG_ICON_SIZE
	badge.add_child(TacticalUiTheme.icon_rect(IconLibrary.get_badge_icon(icon_id), icon_size))
	var word: Label = TacticalUiTheme.label(text, TacticalUiTheme.TEXT_CAPTION)
	word.add_theme_color_override("font_color", color)
	badge.add_child(word)
	badges.add_child(badge)


func _build_portrait() -> void:
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ground: ColorRect = ColorRect.new()
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	ground.color = TacticalUiTheme.INK
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ground)
	portrait_rect = TextureRect.new()
	portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(portrait_rect)
	monogram = TacticalUiTheme.label("?", TacticalUiTheme.TEXT_TITLE)
	monogram.set_anchors_preset(Control.PRESET_FULL_RECT)
	monogram.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	monogram.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(monogram)
	portrait_frame = TacticalUiTheme.framed(holder, TacticalUiTheme.FRAME_PORTRAIT)
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Takes the free width of its row and ends in "…" when that is too little.
static func _trimmed(variation: StringName) -> Label:
	var made: Label = TacticalUiTheme.label("", variation)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.clip_text = true
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return made
