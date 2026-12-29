class_name UnitInspectPanel
extends UiScreen
## Everything about one unit: who it is and how healthy, then three columns with its combat
## numbers and attributes, what it carries, and its skills.
## Strictly read-only observer of UnitInstance and DataRegistry; emits intent signals only.

signal closed()
signal class_change_requested(unit_id: String, new_class_id: String)

const COLUMN_WIDTH: float = 360.0
## Below this height the columns no longer shrink to fit the screen.
const MIN_BODY_HEIGHT: float = 160.0
const PORTRAIT_SIZE: float = 96.0
const ITEM_ICON_SIZE: float = 24.0
const SMALL_ICON_SIZE: float = 16.0
const SPRITE_DIR: String = "res://assets/sprites"
const PORTRAIT_DIR: String = "res://assets/portraits"
const RESTRICTED_CLASS_IDS: PackedStringArray = [
	"frost_monarch",
	"veil_queen",
	"knight_boss",
	"orc_chieftain",
	"goblin_shaman",
	"skeleton_warrior",
]
const RESTRICTED_CLASS_KEYWORDS: PackedStringArray = [
	"boss",
	"monarch",
	"queen",
	"chieftain",
	"goblin",
	"skeleton",
	"orc",
]
const DERIVED_STAT_KEYS: PackedStringArray = ["ATK", "HIT", "AVO", "CRIT", "AS", "RNG"]
const CLASS_DELTA_STAT_PAIRS: Array[Array] = [
	["hp", "HP"],
	["str", "STR"],
	["mag", "MAG"],
	["spd", "SPD"],
	["def", "DEF"],
	["res", "RES"],
	["mov", "MOV"],
]
## What the short keys are called on the screen.
const DERIVED_STAT_NAMES: Dictionary = {
	"ATK": "Attack",
	"HIT": "Hit",
	"AVO": "Avoid",
	"CRIT": "Critical",
	"AS": "Speed",
	"RNG": "Range",
}
const STAT_DISPLAY_PAIRS: Array[Array] = [
	["hp", "lck"],
	["str", "def"],
	["mag", "res"],
	["dex", "mov"],
	["spd", "con"],
]

var _ui_built: bool = false
var _unit: UnitInstance = null
var _registry: DataRegistry = null
var _allow_class_change: bool = false
var _allowed_class_ids: Array[String] = []
var _class_ids: Array[String] = []
var _enter_tween: Tween = null
var _class_reveal_tween: Tween = null
var _sprite_hover_tween: Tween = null
var _last_class_id_shown: String = ""
var _last_class_preview_text: String = ""
var _support_bonds: Array[Dictionary] = []
var _input_config: InputConfig = InputConfig.new()
var _input_device: String = InputRouter.DEVICE_KEYBOARD
var _fit_pending: bool = false

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _body: HBoxContainer = null
## The padded content of each scrolling column.
var _scroll_contents: Array[MarginContainer] = []

# Header
var _sprite_frame: PanelContainer = null
var _sprite_rect: TextureRect = null
var _sprite_fallback_label: Label = null
var _name_label: Label = null
var _level_badge_label: Label = null
var _class_badge_label: Label = null
var _mark_holder: HBoxContainer = null
var _faction_badge_label: Label = null
var _move_type_label: Label = null
var _status_badge_label: Label = null
var _weapons_hbox: HBoxContainer = null
var _tags_hbox: HBoxContainer = null
var _status_effects_flow: HFlowContainer = null
var _bonds_row: HBoxContainer = null
var _bonds_flow: HFlowContainer = null
var _hp_bar: ProgressBar = null
var _hp_value_label: Label = null
var _xp_bar: ProgressBar = null
var _xp_value_label: Label = null
var _mastery_bar: ProgressBar = null
var _mastery_value_label: Label = null
var _mastered_label: Label = null

# Combat numbers and attributes
var _derived_stats_row: GridContainer = null
var _derived_stat_labels: Dictionary = {}
var _stats_legend_label: Label = null
var _stats_grid: GridContainer = null
var _sight_row: HBoxContainer = null
var _sight_badge_label: Label = null
var _sight_detail_label: Label = null
var _load_summary_label: Label = null

# Items
var _items_content: MarginContainer = null
var _equip_vbox: VBoxContainer = null
var _bag_header_label: Label = null
var _bag_vbox: VBoxContainer = null

# Skills and class change
var _skills_header_label: Label = null
var _skills_vbox: VBoxContainer = null
var _class_change_panel: VBoxContainer = null
var _class_option: OptionButton = null
var _switch_class_btn: Button = null
var _class_preview_label: Label = null

var _hint_label: Label = null
var _close_btn: Button = null

var _focus_ring: Array[Control] = []
var _last_focused: Control = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	if _unit != null:
		_refresh_all()
	resized.connect(_queue_fit)
	_fit_body()
	_focus_default()
	_play_open_animation()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			closed.emit()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and _panel != null:
			var panel_rect: Rect2 = _panel.get_global_rect()
			if not panel_rect.has_point(mb.global_position):
				accept_event()
				closed.emit()


func configure(
	unit: UnitInstance,
	registry: DataRegistry,
	allow_class_change: bool = false,
	allowed_class_ids: Array[String] = []
) -> void:
	_unit = unit
	_registry = registry
	_allow_class_change = allow_class_change
	_support_bonds.clear()
	_allowed_class_ids.clear()
	for raw_cid: String in allowed_class_ids:
		var cid: String = raw_cid.strip_edges()
		if cid != "" and not _allowed_class_ids.has(cid):
			_allowed_class_ids.append(cid)
	_ensure_ui_built()
	_refresh_all()
	_focus_default()


func get_selected_class_id() -> String:
	if _class_option != null and _class_option.item_count > 0:
		var idx: int = _class_option.selected
		if idx >= 0 and idx < _class_ids.size():
			return _class_ids[idx]
	return ""


func on_pushed() -> void:
	_ensure_ui_built()
	UiScreen.bind_center_pivot(_panel)
	_focus_default()
	_play_open_animation()


func on_revealed() -> void:
	_focus_default()


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_input_config = config
	_input_device = active_device
	_ensure_ui_built()
	_refresh_control_hints()


func _refresh_control_hints() -> void:
	if _input_device == InputRouter.DEVICE_MOUSE:
		_hint_label.text = "%s: Close" % _input_config.format_action_hint("cancel", _input_device)
		return
	_hint_label.text = "%s / %s: Close  •  %s/%s: Navigate  •  %s: Confirm" % [
		_input_config.format_action_hint("cancel", _input_device),
		_input_config.format_action_hint("inspect", _input_device),
		_input_config.format_action_hint("move_up", _input_device),
		_input_config.format_action_hint("move_down", _input_device),
		_input_config.format_action_hint("confirm", _input_device),
	]


## The shared theme has another look now: build the same content again with its colours.
func on_skin_changed() -> void:
	if not _ui_built:
		return
	var focus_place: int = _focus_ring.find(_last_focused)
	var selected_class: int = _class_option.selected
	var scrolled: Array[int] = []
	for content: MarginContainer in _scroll_contents:
		scrolled.append((content.get_parent() as ScrollContainer).scroll_vertical)
	_stop_motion()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_ui_built = false
	_ensure_ui_built()
	_refresh_all()
	if selected_class >= 0 and selected_class < _class_ids.size():
		_class_option.select(selected_class)
		_update_class_change_controls()
	_stop_motion()
	_last_focused = _focus_ring[focus_place] if focus_place >= 0 and focus_place < _focus_ring.size() else _close_btn
	_fit_body()
	for i: int in range(scrolled.size()):
		_scroll_contents[i].get_parent().set_deferred("scroll_vertical", scrolled[i])


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"cancel", "inspect":
			closed.emit()
			return true
		"move_up":
			_shift_focus(-1)
			return true
		"move_down":
			_shift_focus(1)
			return true
		"move_left":
			if _class_option != null and _get_current_focus() == _class_option:
				_cycle_class_option(-1)
				return true
			_shift_focus(-1)
			return true
		"move_right":
			if _class_option != null and _get_current_focus() == _class_option:
				_cycle_class_option(1)
				return true
			_shift_focus(1)
			return true
		"confirm":
			_activate_focused()
			return true
		_:
			return false


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	theme = TacticalUiTheme.build_theme()

	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = TacticalUiTheme.SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)
	UiScreen.bind_center_pivot(_panel)

	var root: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	# Three equal columns, their gaps and the two lines between them.
	root.custom_minimum_size.x = (
		3.0 * COLUMN_WIDTH + 4.0 * TacticalUiTheme.SPACE_M + 2.0 * theme.get_constant("separation", "VSeparator")
	)
	_panel.add_child(root)

	_build_header(root)
	root.add_child(TacticalUiTheme.rule())

	_scroll_contents.clear()
	_body = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	root.add_child(_body)
	_build_numbers_column(_body)
	_body.add_child(VSeparator.new())
	_build_items_column(_body)
	_body.add_child(VSeparator.new())
	_build_skills_column(_body)

	root.add_child(TacticalUiTheme.rule())

	# --- Footer ---
	var footer: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	root.add_child(footer)
	_hint_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_hint_label)
	_refresh_control_hints()
	_close_btn = TacticalUiTheme.button("Close", TacticalUiTheme.BUTTON_SECONDARY)
	_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	# As wide as the column above it.
	_close_btn.custom_minimum_size.x = COLUMN_WIDTH
	_close_btn.pressed.connect(_on_close_pressed)
	_close_btn.focus_entered.connect(_on_control_focused.bind(_close_btn))
	footer.add_child(_close_btn)
	UiScreen.wire_press_feedback(_close_btn)

	_panel.minimum_size_changed.connect(_queue_fit)
	for content: MarginContainer in _scroll_contents:
		content.minimum_size_changed.connect(_queue_fit)
	_class_change_panel.minimum_size_changed.connect(_queue_fit)
	_rebuild_focus_ring()


## Portrait and who this is at the left; health and progress above the third column.
func _build_header(parent: VBoxContainer) -> void:
	var header: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	parent.add_child(header)

	var picture: Control = Control.new()
	picture.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprite_rect = TextureRect.new()
	_sprite_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(_sprite_rect)
	_sprite_fallback_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_HEADING)
	_sprite_fallback_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprite_fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sprite_fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sprite_fallback_label.visible = false
	picture.add_child(_sprite_fallback_label)
	_sprite_frame = TacticalUiTheme.framed(picture, TacticalUiTheme.FRAME_PORTRAIT)
	_sprite_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sprite_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	_sprite_frame.mouse_entered.connect(_on_sprite_frame_hover.bind(true))
	_sprite_frame.mouse_exited.connect(_on_sprite_frame_hover.bind(false))
	UiScreen.bind_center_pivot(_sprite_frame)
	header.add_child(_sprite_frame)

	var identity: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(identity)

	var name_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	identity.add_child(name_row)
	_name_label = TacticalUiTheme.label("Unit", TacticalUiTheme.TEXT_TITLE)
	name_row.add_child(_name_label)
	_level_badge_label = TacticalUiTheme.label("Lv 1", TacticalUiTheme.TEXT_LEAD)
	_level_badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_level_badge_label)

	var role_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	identity.add_child(role_row)
	_class_badge_label = TacticalUiTheme.label("Class", TacticalUiTheme.TEXT_STRONG)
	role_row.add_child(_class_badge_label)
	_move_type_label = TacticalUiTheme.label("Infantry", TacticalUiTheme.TEXT_BODY)
	role_row.add_child(_move_type_label)
	var faction_pair: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	role_row.add_child(faction_pair)
	_mark_holder = TacticalUiTheme.row(0)
	faction_pair.add_child(_mark_holder)
	_faction_badge_label = TacticalUiTheme.label("Player", TacticalUiTheme.TEXT_BODY)
	faction_pair.add_child(_faction_badge_label)
	_status_badge_label = TacticalUiTheme.label("Ready", TacticalUiTheme.TEXT_BODY)
	role_row.add_child(_status_badge_label)

	var traits_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	identity.add_child(traits_row)
	_weapons_hbox = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	traits_row.add_child(_weapons_hbox)
	_tags_hbox = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	traits_row.add_child(_tags_hbox)

	_status_effects_flow = _make_flow()
	_status_effects_flow.name = "StatusEffectsFlow"
	_status_effects_flow.visible = false
	identity.add_child(_status_effects_flow)

	_bonds_row = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	_bonds_row.name = "SupportBondsRow"
	_bonds_row.visible = false
	identity.add_child(_bonds_row)
	var bonds_caption: Label = TacticalUiTheme.label("Bonds", TacticalUiTheme.TEXT_CAPTION)
	bonds_caption.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_bonds_row.add_child(bonds_caption)
	_bonds_flow = _make_flow()
	_bonds_flow.name = "SupportBondsFlow"
	_bonds_row.add_child(_bonds_flow)

	_build_gauges(header)


## Health, experience and class mastery: name, bar and numbers in shared columns.
func _build_gauges(header: HBoxContainer) -> void:
	var block: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	block.custom_minimum_size.x = COLUMN_WIDTH
	block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(block)
	var grid: GridContainer = TacticalUiTheme.facts()
	grid.columns = 3
	block.add_child(grid)
	_hp_bar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_M, TacticalUiTheme.HEALTH_HIGH)
	_hp_value_label = _add_gauge_row(grid, "HP", _hp_bar)
	_hp_value_label.theme_type_variation = TacticalUiTheme.TEXT_NUMERIC_STRONG
	_xp_bar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S, TacticalUiTheme.XP)
	_xp_value_label = _add_gauge_row(grid, "XP", _xp_bar)
	_mastery_bar = TacticalUiTheme.gauge(TacticalUiTheme.SPACE_S, TacticalUiTheme.XP)
	_mastery_value_label = _add_gauge_row(grid, "Mastery", _mastery_bar)
	_mastered_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	_mastered_label.custom_minimum_size.x = COLUMN_WIDTH
	block.add_child(_mastered_label)


func _add_gauge_row(grid: GridContainer, caption: String, bar: ProgressBar) -> Label:
	grid.add_child(TacticalUiTheme.label(caption, TacticalUiTheme.TEXT_FACT_NAME))
	grid.add_child(bar)
	var value: Label = TacticalUiTheme.label("0 / 0", TacticalUiTheme.TEXT_NUMERIC)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(value)
	return value


## What the unit does in a fight, large; the attributes behind it.
func _build_numbers_column(parent: HBoxContainer) -> void:
	var column: VBoxContainer = _add_scroll_column(parent, TacticalUiTheme.SPACE_L)

	var combat: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	column.add_child(combat)
	var heading: HBoxContainer = _add_section_heading(combat, "In battle")
	_sight_row = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	_sight_row.name = "SightRow"
	_sight_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_sight_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(_sight_row)
	_sight_badge_label = _make_remark("Sight --")
	_sight_row.add_child(_sight_badge_label)
	_sight_detail_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	_sight_row.add_child(_sight_detail_label)
	_derived_stats_row = GridContainer.new()
	_derived_stats_row.name = "DerivedStatsRow"
	_derived_stats_row.columns = 3
	_derived_stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_derived_stats_row.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_S)
	_derived_stats_row.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_S)
	combat.add_child(_derived_stats_row)
	_derived_stat_labels.clear()
	for stat_key: String in DERIVED_STAT_KEYS:
		var cell: VBoxContainer = TacticalUiTheme.column(0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = "Derived combat stat: %s" % stat_key
		_derived_stats_row.add_child(cell)
		cell.add_child(TacticalUiTheme.label(String(DERIVED_STAT_NAMES[stat_key]), TacticalUiTheme.TEXT_CAPTION))
		var value_label: Label = TacticalUiTheme.label("--", TacticalUiTheme.TEXT_LEAD)
		cell.add_child(value_label)
		_derived_stat_labels[stat_key] = value_label

	column.add_child(TacticalUiTheme.rule())

	var attributes: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	column.add_child(attributes)
	_stats_legend_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	_stats_legend_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_add_section_heading(attributes, "Attributes").add_child(_stats_legend_label)
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_grid.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_L)
	_stats_grid.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_XS)
	attributes.add_child(_stats_grid)


func _build_items_column(parent: HBoxContainer) -> void:
	var column: VBoxContainer = _add_scroll_column(parent, TacticalUiTheme.SPACE_M)
	_items_content = column.get_parent() as MarginContainer
	var equipment: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	column.add_child(equipment)
	equipment.add_child(TacticalUiTheme.label("Equipment", TacticalUiTheme.TEXT_SUBHEADING))
	_equip_vbox = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	equipment.add_child(_equip_vbox)

	column.add_child(TacticalUiTheme.rule())

	var bag: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	column.add_child(bag)
	_bag_header_label = TacticalUiTheme.label("Bag  (0 / 6)", TacticalUiTheme.TEXT_SUBHEADING)
	bag.add_child(_bag_header_label)
	_load_summary_label = TacticalUiTheme.paragraph("Load -- / --", TacticalUiTheme.TEXT_CAPTION)
	_load_summary_label.mouse_filter = Control.MOUSE_FILTER_PASS
	bag.add_child(_load_summary_label)
	_bag_vbox = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	bag.add_child(_bag_vbox)


## Skills scroll; the class change below them always stays in view.
func _build_skills_column(parent: HBoxContainer) -> void:
	var side: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	side.custom_minimum_size.x = COLUMN_WIDTH
	parent.add_child(side)
	var column: VBoxContainer = _add_scroll_column(side, TacticalUiTheme.SPACE_S)
	_skills_header_label = TacticalUiTheme.label("Active skills", TacticalUiTheme.TEXT_SUBHEADING)
	column.add_child(_skills_header_label)
	_skills_vbox = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	column.add_child(_skills_vbox)

	_class_change_panel = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_class_change_panel.visible = false
	side.add_child(_class_change_panel)
	_class_change_panel.add_child(TacticalUiTheme.rule())
	_class_change_panel.add_child(TacticalUiTheme.label("Class change", TacticalUiTheme.TEXT_SUBHEADING))
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	_class_change_panel.add_child(line)
	_class_option = TacticalUiTheme.option_button()
	_class_option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_class_option.focus_mode = Control.FOCUS_NONE
	_class_option.item_selected.connect(_on_class_option_selected)
	_class_option.focus_entered.connect(_on_control_focused.bind(_class_option))
	line.add_child(_class_option)
	_switch_class_btn = TacticalUiTheme.button("Switch Class", TacticalUiTheme.BUTTON_SECONDARY)
	_switch_class_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_switch_class_btn.focus_mode = Control.FOCUS_NONE
	_switch_class_btn.pressed.connect(_on_switch_class_pressed)
	_switch_class_btn.focus_entered.connect(_on_control_focused.bind(_switch_class_btn))
	line.add_child(_switch_class_btn)
	UiScreen.wire_press_feedback(_switch_class_btn)
	_class_preview_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	_class_preview_label.custom_minimum_size.x = COLUMN_WIDTH
	_class_change_panel.add_child(_class_preview_label)


## A column that scrolls by itself when it is longer than the screen allows.
func _add_scroll_column(parent: Container, separation: int) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size.x = COLUMN_WIDTH
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(scroll)
	var content: MarginContainer = TacticalUiTheme.padding(0, 0, 0, 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	_scroll_contents.append(content)
	var column: VBoxContainer = TacticalUiTheme.column(separation)
	content.add_child(column)
	return column


## Returns the line of the title, for a remark at its right end.
func _add_section_heading(parent: VBoxContainer, text: String) -> HBoxContainer:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	parent.add_child(line)
	var title: Label = TacticalUiTheme.label(text, TacticalUiTheme.TEXT_SUBHEADING)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	return line


func _make_flow() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_L)
	flow.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_XS)
	return flow


## A label that takes the free width of its row and ends in "…" when that is too little.
func _trimmed(lbl: Label) -> Label:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl


func _tint(lbl: Label, color: Color) -> void:
	lbl.add_theme_color_override("font_color", color)


func _make_icon(icon: Texture2D, icon_px: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = icon
	rect.custom_minimum_size = Vector2(icon_px, icon_px)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _queue_fit() -> void:
	if _fit_pending or not is_inside_tree():
		return
	_fit_pending = true
	_fit_body.call_deferred()


## The columns are as high as the longest one, or as the screen allows; then they scroll.
func _fit_body() -> void:
	_fit_pending = false
	if not _ui_built or not is_inside_tree():
		return
	var below_skills: float = 0.0
	if _class_change_panel.visible:
		below_skills = _class_change_panel.get_combined_minimum_size().y + TacticalUiTheme.SPACE_M
	var rest: float = _panel.get_combined_minimum_size().y - _body.get_combined_minimum_size().y
	var room: float = maxf(MIN_BODY_HEIGHT, size.y - 2.0 * TacticalUiTheme.SCREEN_MARGIN - rest)
	_fit_bag_details(room)
	var longest: float = 0.0
	for i: int in range(_scroll_contents.size()):
		var below: float = below_skills if i == _scroll_contents.size() - 1 else 0.0
		var content: float = _scroll_contents[i].get_combined_minimum_size().y + below
		# While a column scrolls, the bar keeps some distance from the numbers.
		_scroll_contents[i].add_theme_constant_override("margin_right", TacticalUiTheme.SPACE_S if content > room else 0)
		longest = maxf(longest, content)
	var wanted: float = minf(longest, room)
	if not is_equal_approx(_body.custom_minimum_size.y, wanted):
		_body.custom_minimum_size.y = wanted


## A full bag shows only names and uses when the numbers would make the column scroll, which
## keys cannot do. The numbers stay in the tooltips.
func _fit_bag_details(room: float) -> void:
	var width: float = COLUMN_WIDTH - ITEM_ICON_SIZE - TacticalUiTheme.SPACE_S
	var needed: float = _items_content.get_combined_minimum_size().y
	var details: Array[Label] = []
	for item_row: Node in _bag_vbox.get_children():
		if item_row.has_meta("details"):
			var detail_label: Label = item_row.get_meta("details") as Label
			details.append(detail_label)
			# A label that has not been laid out yet does not know its own height.
			needed += _wrapped_height(detail_label, detail_label.text, width)
			if detail_label.visible:
				needed -= detail_label.get_combined_minimum_size().y
	for detail_label: Label in details:
		detail_label.visible = needed <= room


## Height of a text in the style of a label when it wraps at a width.
func _wrapped_height(lbl: Label, text: String, width: float) -> float:
	var shown_font: Font = lbl.get_theme_font("font")
	var font_size: int = lbl.get_theme_font_size("font_size")
	var line_height: float = shown_font.get_height(font_size)
	var wrapped: float = shown_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	var lines: int = maxi(1, roundi(wrapped / line_height))
	return ceilf(lines * line_height + (lines - 1) * lbl.get_theme_constant("line_spacing"))


func _refresh_all() -> void:
	if not _ui_built:
		return
	if _unit == null:
		_refresh_empty()
		return

	_refresh_header()
	_refresh_support_bonds()
	_refresh_stats_grid()
	_refresh_equipment_and_bag()
	_refresh_progression_and_skills()
	_refresh_class_change_section()
	_rebuild_focus_ring()


func _refresh_empty() -> void:
	_name_label.text = "No Unit Selected"
	_level_badge_label.text = "Lv --"
	_clear_children(_mark_holder)
	for lbl: Label in [_faction_badge_label, _class_badge_label, _move_type_label, _status_badge_label]:
		lbl.text = "—"
	_tint(_status_badge_label, TacticalUiTheme.BONE_DIM)
	_hp_value_label.text = "0 / 0"
	_xp_value_label.text = "0 / 100"
	_mastery_value_label.text = "0 / 100"
	for bar: ProgressBar in [_hp_bar, _xp_bar, _mastery_bar]:
		bar.max_value = 1.0
		bar.value = 0.0
	_mastered_label.visible = false
	_load_summary_label.text = "Load -- / --"
	_sprite_rect.texture = null
	_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_fallback_label.text = "?"
	_sprite_fallback_label.visible = true
	for derived_key: String in DERIVED_STAT_KEYS:
		var derived_lbl: Label = _derived_stat_labels.get(derived_key) as Label
		if derived_lbl != null:
			derived_lbl.text = "--"
	_status_effects_flow.visible = false
	_bonds_row.visible = false
	_sight_row.visible = false
	_sight_badge_label.text = "Sight --"
	_sight_detail_label.text = ""
	_stats_legend_label.text = ""
	for list: Control in [
		_tags_hbox, _weapons_hbox, _status_effects_flow, _bonds_flow, _stats_grid, _equip_vbox, _bag_vbox, _skills_vbox,
	]:
		_clear_children(list)
	_bag_header_label.text = "Bag"
	_skills_header_label.text = "Active skills"
	_hide_class_change()
	_last_class_id_shown = ""
	_rebuild_focus_ring()


func _hide_class_change() -> void:
	UiScreen.kill_tween(_class_reveal_tween)
	_class_reveal_tween = null
	_class_change_panel.scale = Vector2.ONE
	_class_change_panel.modulate = Color.WHITE
	_class_change_panel.visible = false
	_class_ids.clear()
	_class_option.clear()
	_class_option.focus_mode = Control.FOCUS_NONE
	_switch_class_btn.focus_mode = Control.FOCUS_NONE
	_class_preview_label.modulate = Color.WHITE
	_last_class_preview_text = ""


func _refresh_header() -> void:
	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var shown_name: String = _unit.display_name if not _unit.display_name.is_empty() else _unit.unit_id

	# Portrait art if there is some, else the unit's sprite from the board, else its initials.
	var portrait_tex: Texture2D = _resolve_unit_portrait_texture()
	if portrait_tex != null:
		_sprite_rect.texture = TacticalUiTheme.portrait_picture(portrait_tex, PORTRAIT_SIZE)
		_sprite_rect.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST if TacticalUiTheme.is_pixel_skin() else CanvasItem.TEXTURE_FILTER_LINEAR
		)
	else:
		_sprite_rect.texture = _resolve_unit_sprite_texture(class_def)
		_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_fallback_label.visible = _sprite_rect.texture == null
	_sprite_fallback_label.text = shown_name.substr(0, 2) if not shown_name.is_empty() else "?"

	_name_label.text = shown_name
	_level_badge_label.text = "Lv %d" % maxi(1, _unit.level)
	var class_name_text: String = class_def.name if class_def != null and not class_def.name.is_empty() else _unit.active_class_id.capitalize()
	_class_badge_label.text = class_name_text if not class_name_text.is_empty() else "Unclassed"
	_move_type_label.text = _unit.get_movement_type(_registry).capitalize()
	_clear_children(_mark_holder)
	_mark_holder.add_child(TacticalUiTheme.faction_mark(_unit.faction))
	_faction_badge_label.text = _unit.faction.capitalize() if not _unit.faction.is_empty() else "Neutral"

	if not _unit.alive:
		_status_badge_label.text = "Defeated"
		_tint(_status_badge_label, TacticalUiTheme.RED)
	elif _unit.has_acted:
		_status_badge_label.text = "Acted"
		_tint(_status_badge_label, TacticalUiTheme.BONE_DIM)
	else:
		_status_badge_label.text = "Ready"
		_tint(_status_badge_label, TacticalUiTheme.GREEN)

	_clear_children(_weapons_hbox)
	var arms: PackedStringArray = PackedStringArray(class_def.weapon_categories) if class_def != null else PackedStringArray()
	_weapons_hbox.visible = not arms.is_empty()
	_weapons_hbox.add_child(TacticalUiTheme.label("Arms", TacticalUiTheme.TEXT_CAPTION))
	for category_id: String in arms:
		_weapons_hbox.add_child(_make_weapon_category(category_id))

	_clear_children(_tags_hbox)
	var tags: PackedStringArray = PackedStringArray()
	for tag: String in _unit.get_tags(_registry):
		tags.append(tag.capitalize())
	_tags_hbox.visible = not tags.is_empty()
	_tags_hbox.add_child(TacticalUiTheme.label("Tags", TacticalUiTheme.TEXT_CAPTION))
	_tags_hbox.add_child(_make_remark(", ".join(tags)))

	_refresh_status_effects()

	var max_hp: int = _unit.get_max_hp(_registry)
	var cur_hp: int = clampi(_unit.hp, 0, max_hp)
	_hp_bar.max_value = float(maxi(1, max_hp))
	_hp_bar.value = float(cur_hp)
	_hp_value_label.text = "%d / %d" % [cur_hp, max_hp]
	TacticalUiTheme.set_gauge_color(_hp_bar, TacticalUiTheme.health_color(float(cur_hp) / float(maxi(1, max_hp))))

	var active_class: String = _unit.active_class_id
	if _last_class_id_shown != "" and _last_class_id_shown != active_class and UiScreen.can_animate(_sprite_frame):
		UiScreen.pulse_control(_sprite_frame, 1.05, 0.18)
		UiScreen.pulse_control(_class_badge_label, 1.12, 0.16)
	_last_class_id_shown = active_class


func _refresh_stats_grid() -> void:
	_clear_children(_stats_grid)
	var effective_stats: Dictionary = _unit.get_effective_stats(_registry)
	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var char_def: CharacterDef = _registry.get_character_def(_unit.character_id) if _registry != null else null
	var encumbered: bool = _unit.is_encumbered(_registry)

	_stats_legend_label.text = ""
	for pair: Array in STAT_DISPLAY_PAIRS:
		for key_var: Variant in pair:
			var key: String = String(key_var)
			var base_val: int = class_def.get_base_stat(key) if class_def != null else 0
			var personal_val: int = char_def.get_stat_mod(key) if char_def != null else 0
			var level_val: int = int(_unit.level_bonus_stats.get(key, 0))
			var gear_val: int = _compute_gear_stat_bonus(key)
			var eff_val: int = int(effective_stats.get(key, base_val + personal_val + level_val + gear_val))
			if key == "hp":
				eff_val = maxi(1, eff_val)
			elif key == "mov":
				eff_val = _unit.get_effective_mov(_registry)

			if level_val + gear_val != 0:
				_stats_legend_label.text = "+ from levels and gear"
			_stats_grid.add_child(
				_make_stat_row(key, eff_val, base_val, personal_val, level_val, gear_val, key == "mov" and encumbered)
			)

	_refresh_derived_stats()
	_refresh_sight_badge()
	_refresh_load_summary()


func _refresh_sight_badge() -> void:
	if _sight_row == null or _sight_badge_label == null:
		return
	if _unit == null:
		_sight_row.visible = false
		return
	_sight_row.visible = true

	var base_sight: int = 5
	if _registry != null:
		var ruleset: RulesetDef = _registry.get_ruleset()
		if ruleset != null:
			base_sight = maxi(1, ruleset.fog_sight_default)
	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var class_bonus: int = class_def.sight_bonus if class_def != null else 0
	var torch_bonus: int = _get_torch_sight_bonus()
	var total_bonus: int = class_bonus + torch_bonus
	var total_sight: int = maxi(1, base_sight + total_bonus)

	if total_bonus > 0:
		_sight_badge_label.text = "Sight +%d" % total_bonus
		_sight_detail_label.text = "(Total %d tiles)" % total_sight
	elif total_bonus < 0:
		_sight_badge_label.text = "Sight %d" % total_bonus
		_sight_detail_label.text = "(Total %d tiles)" % total_sight
	else:
		_sight_badge_label.text = "Sight %d" % total_sight
		_sight_detail_label.text = ""

	_tint(_sight_badge_label, TacticalUiTheme.GREEN if total_bonus > 0 else TacticalUiTheme.BONE)
	_sight_row.tooltip_text = "Fog sight: %d tiles  (Base %d, Class %s, Torch %s)" % [
		total_sight,
		base_sight,
		_format_signed(class_bonus),
		_format_signed(torch_bonus),
	]


func get_sight_badge_text() -> String:
	return _sight_badge_label.text if _sight_badge_label != null else ""


func set_support_bonds(bonds: Array[Dictionary]) -> void:
	_ensure_ui_built()
	_support_bonds.clear()
	for raw_entry: Dictionary in bonds:
		var partner_id: String = String(raw_entry.get("partner_id", raw_entry.get("id", ""))).strip_edges()
		var partner_name: String = String(raw_entry.get("partner_name", raw_entry.get("name", ""))).strip_edges()
		if partner_name == "" and partner_id != "" and _registry != null:
			var char_def: CharacterDef = _registry.get_character_def(partner_id)
			if char_def != null and not char_def.name.is_empty():
				partner_name = char_def.name
		if partner_name == "" and partner_id != "":
			partner_name = partner_id.capitalize()
		if partner_name == "":
			continue
		var points: int = 0
		var raw_points: Variant = raw_entry.get("points", 0)
		if raw_points is int:
			points = int(raw_points)
		elif raw_points is float:
			points = int(raw_points)
		elif raw_points is bool:
			points = 1 if (raw_points as bool) else 0
		elif raw_points is String:
			var points_text: String = (raw_points as String).strip_edges()
			if points_text.is_valid_int():
				points = points_text.to_int()
		var rank: String = String(raw_entry.get("rank", "")).strip_edges().to_upper()
		_support_bonds.append({
			"partner_id": partner_id,
			"partner_name": partner_name,
			"points": maxi(0, points),
			"rank": rank,
		})
	_refresh_support_bonds()


func get_displayed_bonds_text() -> String:
	if _support_bonds.is_empty():
		return ""
	var chips: Array[String] = []
	for entry: Dictionary in _support_bonds:
		chips.append(_format_bond_chip_text(entry))
	if chips.is_empty():
		return ""
	return "Bonds: %s" % " • ".join(chips)


func _format_bond_chip_text(entry: Dictionary) -> String:
	var partner_name: String = String(entry.get("partner_name", ""))
	var rank: String = String(entry.get("rank", ""))
	var points: int = int(entry.get("points", 0))
	if rank != "":
		return "%s [%s]" % [partner_name, rank]
	if points > 0:
		return "%s (%d)" % [partner_name, points]
	return partner_name


func _refresh_support_bonds() -> void:
	if _bonds_row == null or _bonds_flow == null:
		return
	_clear_children(_bonds_flow)
	var has_bonds: bool = not _support_bonds.is_empty()
	_bonds_row.visible = has_bonds
	if not has_bonds:
		return
	for entry: Dictionary in _support_bonds:
		_bonds_flow.add_child(_make_remark(_format_bond_chip_text(entry)))


func _make_remark(text: String) -> Label:
	var lbl: Label = TacticalUiTheme.label(text, TacticalUiTheme.TEXT_CAPTION)
	_tint(lbl, TacticalUiTheme.BONE)
	return lbl


func _get_torch_sight_bonus() -> int:
	if _unit == null or not _unit.has_status("torch"):
		return 0
	for entry: Dictionary in _unit.status_effects:
		if String(entry.get("id", "")).strip_edges().to_lower() == "torch":
			var potency: int = int(entry.get("potency", 0))
			return potency if potency > 0 else 3
	return 3


func _refresh_derived_stats() -> void:
	if _derived_stat_labels.is_empty():
		return
	if _unit == null or _registry == null:
		for key: String in DERIVED_STAT_KEYS:
			var empty_lbl: Label = _derived_stat_labels.get(key) as Label
			if empty_lbl != null:
				empty_lbl.text = "--"
		return

	var stats: Dictionary = _unit.get_effective_stats(_registry)
	var weapon_def: ItemDef = null
	var weapon_inst: ItemInstance = _unit.get_equipped_weapon()
	if weapon_inst != null and not weapon_inst.is_broken():
		var candidate_def: ItemDef = _registry.get_item_def(weapon_inst.item_id)
		if (
			candidate_def != null
			and candidate_def.is_weapon()
			and _unit.can_equip_item(candidate_def, "weapon", _registry)
		):
			weapon_def = candidate_def

	var str_val: int = int(stats.get("str", 0))
	var mag_val: int = int(stats.get("mag", 0))
	var spd_val: int = int(stats.get("spd", 0))
	var dex_val: int = int(stats.get("dex", 0))
	var lck_val: int = int(stats.get("lck", 0))
	var weapon_might: int = weapon_def.might if weapon_def != null else 0
	var weapon_hit: int = weapon_def.hit if weapon_def != null else 0
	var weapon_crit: int = weapon_def.crit if weapon_def != null else 0
	var is_magical: bool = weapon_def != null and weapon_def.damage_type == "magical"
	var atk_val: int = maxi(0, (mag_val if is_magical else str_val) + weapon_might)
	var hit_val: int = maxi(0, weapon_hit + dex_val * 2 + int(floorf(float(lck_val) / 2.0)))
	var as_val: int = maxi(0, spd_val - _unit.get_weight_speed_penalty(_registry))
	var avo_val: int = maxi(0, as_val * 2 + lck_val)
	var crit_val: int = maxi(0, weapon_crit + int(floorf(float(dex_val) / 2.0)))
	var rng_str: String = "--"
	if weapon_def != null:
		if weapon_def.min_range == weapon_def.max_range:
			rng_str = "%d" % weapon_def.min_range
		else:
			rng_str = "%d-%d" % [weapon_def.min_range, weapon_def.max_range]

	var values: Dictionary = {
		"ATK": str(atk_val),
		"HIT": str(hit_val),
		"AVO": str(avo_val),
		"CRIT": str(crit_val),
		"AS": str(as_val),
		"RNG": rng_str,
	}
	for key: String in DERIVED_STAT_KEYS:
		var value_lbl: Label = _derived_stat_labels.get(key) as Label
		if value_lbl != null:
			value_lbl.text = String(values.get(key, "--"))


func _refresh_load_summary() -> void:
	if _unit == null or _load_summary_label == null:
		return
	var eff_load: float = _unit.get_effective_load(_registry)
	var cap: int = _unit.get_carry_capacity(_registry)
	var equip_wt: int = _unit.get_equipped_weight(_registry)
	var bag_wt: int = _unit.get_bag_weight(_registry)
	var con_val: int = _unit.get_stat("con", _registry)
	var as_pen: int = _unit.get_weight_speed_penalty(_registry)
	var encumbered: bool = _unit.is_encumbered(_registry)

	var load_str: String = "%d" % int(roundf(eff_load)) if is_equal_approx(eff_load, roundf(eff_load)) else "%.1f" % eff_load
	var as_str: String = "-%d" % as_pen if as_pen > 0 else "0"
	var text: String = "Load %s / %d  •  Equip Wt %d / CON %d  •  AS Penalty %s" % [
		load_str,
		cap,
		equip_wt,
		con_val,
		as_str,
	]
	if encumbered:
		text += "  •  Encumbered (-1 MOV)"

	_load_summary_label.text = text
	_load_summary_label.tooltip_text = "Equipped Wt %d (CON %d) + Bag Wt %d (×0.5) = %s / %d Capacity" % [
		equip_wt,
		con_val,
		bag_wt,
		load_str,
		cap,
	]
	_tint(_load_summary_label, TacticalUiTheme.RED if encumbered or as_pen > 0 else TacticalUiTheme.BONE_DIM)


func _compute_gear_stat_bonus(stat_key: String) -> int:
	if _unit == null or _registry == null:
		return 0
	var total: int = 0
	for slot_key: Variant in _unit.equipment.keys():
		var item_val: Variant = _unit.equipment[slot_key]
		if item_val is ItemInstance:
			var item_inst: ItemInstance = item_val as ItemInstance
			if item_inst.is_broken():
				continue
			var item_def: ItemDef = _registry.get_item_def(item_inst.item_id)
			if item_def != null:
				total += item_def.get_stat_bonus(stat_key)
	return total


## Attribute, value and how much of it comes from levels and gear, in shared columns.
func _make_stat_row(
	stat_key: String,
	eff_val: int,
	base_val: int,
	personal_val: int,
	level_val: int,
	gear_val: int,
	is_mov_encumbered: bool = false
) -> HBoxContainer:
	var cell: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.tooltip_text = "%s: %d  (Class %d, Personal %s, Level %s, Gear %s%s)" % [
		stat_key.to_upper(),
		eff_val,
		base_val,
		_format_signed(personal_val),
		_format_signed(level_val),
		_format_signed(gear_val),
		", Encumbered -1" if is_mov_encumbered else "",
	]
	var name_label: Label = TacticalUiTheme.label(stat_key.to_upper(), TacticalUiTheme.TEXT_FACT_NAME)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(name_label)
	var value_label: Label = TacticalUiTheme.label(str(eff_val), TacticalUiTheme.TEXT_NUMERIC_STRONG)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.add_child(value_label)

	var gained: int = level_val + gear_val - (1 if is_mov_encumbered else 0)
	var gain_label: Label = TacticalUiTheme.label(
		_format_signed(gained) if gained != 0 else "", TacticalUiTheme.TEXT_NUMERIC_SMALL
	)
	gain_label.custom_minimum_size.x = TacticalUiTheme.text_width("+00", TacticalUiTheme.TEXT_NUMERIC_SMALL)
	gain_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tint(gain_label, TacticalUiTheme.GREEN if gained > 0 else TacticalUiTheme.RED)
	cell.add_child(gain_label)
	return cell


func _format_signed(value: int) -> String:
	if value > 0:
		return "+%d" % value
	return str(value)


func _refresh_equipment_and_bag() -> void:
	_clear_children(_equip_vbox)
	_clear_children(_bag_vbox)

	var ordered_slots: Array[String] = _get_ordered_equipment_slots()
	if ordered_slots.is_empty():
		_equip_vbox.add_child(TacticalUiTheme.label("No equipment slots.", TacticalUiTheme.TEXT_CAPTION))
	else:
		for slot_id: String in ordered_slots:
			var item_inst: ItemInstance = _unit.get_equipped(slot_id)
			_equip_vbox.add_child(_make_item_row(slot_id, item_inst))

	var ruleset: RulesetDef = _registry.get_ruleset() if _registry != null else null
	var bag_cap: int = ruleset.bag_capacity if ruleset != null else 6
	_bag_header_label.text = "Bag  (%d / %d)" % [_unit.bag.size(), bag_cap]

	if _unit.bag.is_empty():
		_bag_vbox.add_child(TacticalUiTheme.label("The bag is empty.", TacticalUiTheme.TEXT_CAPTION))
	else:
		for i: int in range(_unit.bag.size()):
			var bag_item: ItemInstance = _unit.bag[i]
			_bag_vbox.add_child(_make_item_row("item", bag_item))


func _get_ordered_equipment_slots() -> Array[String]:
	var ordered: Array[String] = []
	var ruleset: RulesetDef = _registry.get_ruleset() if _registry != null else null
	if ruleset != null:
		for slot_id: String in ruleset.equipment_slots:
			if not ordered.has(slot_id):
				ordered.append(slot_id)
	if _unit != null:
		var extras: Array[String] = []
		for slot_key: Variant in _unit.equipment.keys():
			var slot_id: String = String(slot_key)
			if not ordered.has(slot_id):
				extras.append(slot_id)
		extras.sort()
		for slot_id: String in extras:
			ordered.append(slot_id)
	return ordered


## Icon, the item's name over its numbers, and the uses it has left.
func _make_item_row(slot_id: String, item_inst: ItemInstance) -> HBoxContainer:
	var item_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	var item_def: ItemDef = _registry.get_item_def(item_inst.item_id) if item_inst != null and _registry != null else null
	item_row.add_child(_make_icon(IconLibrary.get_item_icon(item_def) if item_def != null else null, ITEM_ICON_SIZE))
	var texts: VBoxContainer = TacticalUiTheme.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_row.add_child(texts)
	if item_inst == null:
		var empty_label: Label = TacticalUiTheme.label("No %s equipped" % slot_id, TacticalUiTheme.TEXT_FACT_NAME)
		empty_label.custom_minimum_size.y = ITEM_ICON_SIZE
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texts.add_child(empty_label)
		return item_row

	var top: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	texts.add_child(top)
	var item_name: String = item_def.name if item_def != null and not item_def.name.is_empty() else item_inst.item_id
	top.add_child(_trimmed(TacticalUiTheme.label(item_name, TacticalUiTheme.TEXT_STRONG)))
	var uses_label: Label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC)
	top.add_child(uses_label)
	if item_inst.is_broken():
		uses_label.text = "Broken"
		_tint(uses_label, TacticalUiTheme.RED)
	elif item_inst.is_infinite():
		uses_label.text = "∞"
	elif item_def != null and item_def.max_uses > 0:
		uses_label.text = "%d / %d" % [item_inst.uses, item_def.max_uses]
		if item_def.max_uses > 1 and item_inst.uses <= maxi(1, ceili(float(item_def.max_uses) * 0.25)):
			_tint(uses_label, TacticalUiTheme.RED)
	else:
		uses_label.text = "%d uses" % item_inst.uses

	var brief: String = _format_item_brief(item_def)
	if not brief.is_empty():
		var detail_label: Label = TacticalUiTheme.paragraph(brief, TacticalUiTheme.TEXT_CAPTION)
		texts.add_child(detail_label)
		item_row.set_meta("details", detail_label)
		item_row.mouse_filter = Control.MOUSE_FILTER_PASS
		item_row.tooltip_text = "%s: %s" % [item_name, brief]
	return item_row


func _format_item_brief(item_def: ItemDef) -> String:
	if item_def == null:
		return ""
	if item_def.is_weapon():
		var rng_str: String = str(item_def.min_range) if item_def.min_range == item_def.max_range else "%d-%d" % [item_def.min_range, item_def.max_range]
		var parts: PackedStringArray = PackedStringArray([
			"Mt %d" % item_def.might,
			"Hit %d" % item_def.hit,
			"Wt %d" % item_def.weight,
			"Rng %s" % rng_str,
		])
		if item_def.crit > 0:
			parts.append("Crit %d" % item_def.crit)
		return " • ".join(parts)

	var bonus_parts: PackedStringArray = PackedStringArray()
	for stat_key: String in UnitInstance.STAT_KEYS:
		var bonus: int = item_def.get_stat_bonus(stat_key)
		if bonus != 0:
			bonus_parts.append("%s %s" % [_format_signed(bonus), stat_key.to_upper()])
	if not bonus_parts.is_empty():
		return "%s • Wt %d" % [", ".join(bonus_parts), item_def.weight]

	if item_def.is_consumable():
		var eff_type: String = String(item_def.effect.get("type", ""))
		if eff_type == "heal_hp" or item_def.effect.has("heal"):
			var heal_amt: int = int(item_def.effect.get("amount", item_def.effect.get("heal", 0)))
			if heal_amt > 0:
				return "Heal +%d HP • Wt %d" % [heal_amt, item_def.weight]
	return "%s • Wt %d" % [item_def.item_type.capitalize(), item_def.weight]


func _refresh_progression_and_skills() -> void:
	var cur_unit_xp: int = clampi(_unit.xp, 0, 100)
	_xp_value_label.text = "%d / 100" % cur_unit_xp
	_xp_bar.max_value = 100.0
	_xp_bar.value = float(cur_unit_xp)

	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var cur_xp: int = int(_unit.job_xp.get(_unit.active_class_id, 0))
	var mastery_xp: int = class_def.mastery_xp if class_def != null else 100
	var is_mastered: bool = _unit.mastered_classes.has(_unit.active_class_id) or (mastery_xp > 0 and cur_xp >= mastery_xp)
	var safe_max: int = maxi(1, mastery_xp)
	_mastery_value_label.text = "Mastered" if is_mastered else "%d / %d" % [cur_xp, mastery_xp]
	_mastery_bar.max_value = float(safe_max)
	_mastery_bar.value = float(safe_max if is_mastered else clampi(cur_xp, 0, safe_max))

	var mastered: PackedStringArray = PackedStringArray()
	for cid: String in _unit.mastered_classes:
		var mdef: ClassDef = _registry.get_class_def(cid) if _registry != null else null
		mastered.append(mdef.name if mdef != null and not mdef.name.is_empty() else cid.capitalize())
	_mastered_label.visible = not mastered.is_empty()
	_mastered_label.text = "Classes mastered: %s" % ", ".join(mastered)

	_clear_children(_skills_vbox)
	var skill_ids: Array[String] = _unit.get_active_skill_ids(_registry)
	_skills_header_label.text = "Active skills (%d)" % skill_ids.size()
	if skill_ids.is_empty():
		_skills_vbox.add_child(TacticalUiTheme.label("No skills unlocked yet.", TacticalUiTheme.TEXT_CAPTION))
	for sid: String in skill_ids:
		var sdef: SkillDef = _registry.get_skill_def(sid) if _registry != null else null
		_skills_vbox.add_child(_make_skill_entry(sid, sdef))


## The skill's name and when it works, over what it does.
func _make_skill_entry(skill_id: String, skill_def: SkillDef) -> VBoxContainer:
	var entry: VBoxContainer = TacticalUiTheme.column(0)
	var top: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	entry.add_child(top)
	var skill_name: String = skill_def.name if skill_def != null and not skill_def.name.is_empty() else skill_id.capitalize()
	top.add_child(_trimmed(TacticalUiTheme.label(skill_name, TacticalUiTheme.TEXT_STRONG)))
	var trigger: String = skill_def.trigger if skill_def != null and not skill_def.trigger.is_empty() else "passive"
	var trigger_label: Label = _make_remark(_format_trigger_label(trigger))
	trigger_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(trigger_label)
	var description: String = skill_def.description if skill_def != null else ""
	entry.add_child(TacticalUiTheme.paragraph(
		description if not description.is_empty() else "No description available.", TacticalUiTheme.TEXT_CAPTION
	))
	return entry


func _format_trigger_label(trigger_id: String) -> String:
	match trigger_id.strip_edges().to_lower():
		"on_forecast":
			return "Combat"
		"on_attack":
			return "Attack"
		"on_defend":
			return "Defend"
		"on_hit":
			return "On Hit"
		"on_kill":
			return "On Kill"
		"on_turn_start":
			return "Turn Start"
		"on_turn_end":
			return "Turn End"
		"on_damaged":
			return "On Damaged"
		"passive":
			return "Passive"
		_:
			var clean: String = trigger_id.strip_edges()
			if clean.begins_with("on_"):
				clean = clean.substr(3)
			if clean.is_empty():
				return "Passive"
			return clean.replace("_", " ").capitalize()


func _refresh_class_change_section() -> void:
	var show_section: bool = _allow_class_change and _unit != null and _registry != null
	var was_visible: bool = _class_change_panel.visible
	if not show_section:
		_hide_class_change()
		return

	_class_change_panel.visible = true
	if not was_visible:
		_animate_class_change_panel()
	_class_ids.clear()
	_class_option.clear()

	_class_option.focus_mode = Control.FOCUS_ALL
	_switch_class_btn.focus_mode = Control.FOCUS_ALL

	var candidate_ids: Array[String] = []
	if not _allowed_class_ids.is_empty():
		for raw_cid: String in _allowed_class_ids:
			var cid: String = raw_cid.strip_edges()
			if cid == "" or candidate_ids.has(cid):
				continue
			if _registry.get_class_def(cid) == null:
				continue
			candidate_ids.append(cid)
	else:
		var ids: PackedStringArray = _registry.list_ids("classes")
		for raw_cid: String in ids:
			var cid: String = raw_cid
			if _is_restricted_class_id(cid) and cid != _unit.active_class_id:
				continue
			candidate_ids.append(cid)

	var selected_idx: int = 0
	for i: int in range(candidate_ids.size()):
		var cid: String = candidate_ids[i]
		_class_ids.append(cid)
		var cdef: ClassDef = _registry.get_class_def(cid)
		var label_text: String = cdef.name if cdef != null and not cdef.name.is_empty() else cid
		if cid == _unit.active_class_id:
			label_text = "%s (Current)" % label_text
			selected_idx = i
		_class_option.add_item(label_text, i)

	_reserve_preview_height()
	if not _class_ids.is_empty():
		_class_option.select(selected_idx)
	_update_class_change_controls()


func _is_restricted_class_id(class_id: String) -> bool:
	var raw: String = class_id.strip_edges()
	if RESTRICTED_CLASS_IDS.has(raw):
		return true
	var lower_id: String = raw.to_lower()
	for keyword: String in RESTRICTED_CLASS_KEYWORDS:
		if lower_id.contains(keyword):
			return true
	return false


func _format_class_stat_deltas(current_def: ClassDef, target_def: ClassDef) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for pair: Array in CLASS_DELTA_STAT_PAIRS:
		var stat_key: String = String(pair[0])
		var stat_label: String = String(pair[1])
		var current_val: int = current_def.get_base_stat(stat_key) if current_def != null else 0
		var target_val: int = target_def.get_base_stat(stat_key) if target_def != null else 0
		var diff: int = target_val - current_val
		if diff != 0:
			parts.append("%s %s" % [stat_label, _format_signed(diff)])
	return ", ".join(parts)


func _update_class_change_controls() -> void:
	var chosen_id: String = get_selected_class_id()
	if _unit == null or chosen_id.is_empty():
		_switch_class_btn.disabled = true
		_set_class_preview_text("")
		return

	var is_current: bool = (chosen_id == _unit.active_class_id)
	_switch_class_btn.disabled = is_current

	_set_class_preview_text(_describe_class_change(chosen_id))


func _describe_class_change(class_id: String) -> String:
	var cdef: ClassDef = _registry.get_class_def(class_id) if _registry != null else null
	if cdef == null:
		return ""
	var weapons_str: String = ", ".join(cdef.weapon_categories).capitalize() if not cdef.weapon_categories.is_empty() else "None"
	var preview_text: String = "Move: %s  •  Arms: %s  •  MOV %d" % [
		cdef.movement_type.capitalize(),
		weapons_str,
		cdef.get_base_stat("mov"),
	]
	var delta_str: String = _format_class_stat_deltas(_registry.get_class_def(_unit.active_class_id), cdef)
	if delta_str != "":
		preview_text += "  •  Changes: %s" % delta_str
	if class_id == _unit.active_class_id:
		preview_text += "  (Active class)"
	return preview_text


## Room for the longest description, so nothing moves while going through the classes.
func _reserve_preview_height() -> void:
	var highest: float = 0.0
	for class_id: String in _class_ids:
		highest = maxf(highest, _wrapped_height(_class_preview_label, _describe_class_change(class_id), COLUMN_WIDTH))
	_class_preview_label.custom_minimum_size.y = highest


func _set_class_preview_text(new_text: String) -> void:
	if _class_preview_label == null:
		return
	var changed: bool = new_text != _last_class_preview_text
	_class_preview_label.text = new_text
	_last_class_preview_text = new_text
	if not changed:
		return
	UiScreen.flash_modulate(_class_preview_label, Color(1.25, 1.2, 1.0, 0.5), 0.12)


func _animate_class_change_panel() -> void:
	if _class_change_panel == null:
		return
	UiScreen.kill_tween(_class_reveal_tween)
	_class_reveal_tween = null
	UiScreen.bind_center_pivot(_class_change_panel)
	if not UiScreen.can_animate(_class_change_panel):
		_class_change_panel.scale = Vector2.ONE
		_class_change_panel.modulate = Color.WHITE
		return
	_class_change_panel.scale = Vector2(0.97, 0.97)
	_class_change_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tween: Tween = _class_change_panel.create_tween()
	_class_reveal_tween = tween
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_class_change_panel, "scale", Vector2.ONE, UiScreen.MOTION_PANEL)
	tween.tween_property(_class_change_panel, "modulate", Color.WHITE, UiScreen.MOTION_PANEL)
	tween.finished.connect(_on_class_reveal_finished.bind(tween))


func _on_class_reveal_finished(tween: Tween) -> void:
	if tween == _class_reveal_tween:
		_class_reveal_tween = null
	if _class_change_panel != null and is_instance_valid(_class_change_panel):
		_class_change_panel.scale = Vector2.ONE
		_class_change_panel.modulate = Color.WHITE


func _on_sprite_frame_hover(hovered: bool) -> void:
	if _sprite_frame == null or not is_instance_valid(_sprite_frame):
		return
	UiScreen.cancel_control_motion(_sprite_frame)
	UiScreen.kill_tween(_sprite_hover_tween)
	_sprite_hover_tween = null
	UiScreen.bind_center_pivot(_sprite_frame)
	if not UiScreen.can_animate(_sprite_frame):
		_sprite_frame.scale = Vector2.ONE
		_sprite_frame.modulate = Color.WHITE
		return
	var target_scale: Vector2 = Vector2(1.035, 1.035) if hovered else Vector2.ONE
	var target_col: Color = Color(1.08, 1.06, 0.98, 1.0) if hovered else Color.WHITE
	var tween: Tween = _sprite_frame.create_tween()
	_sprite_hover_tween = tween
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_sprite_frame, "scale", target_scale, UiScreen.MOTION_PANEL)
	tween.tween_property(_sprite_frame, "modulate", target_col, UiScreen.MOTION_PANEL)
	tween.finished.connect(_on_sprite_hover_finished.bind(tween, target_scale, target_col))


func _on_sprite_hover_finished(tween: Tween, target_scale: Vector2, target_col: Color) -> void:
	if tween == _sprite_hover_tween:
		_sprite_hover_tween = null
	if _sprite_frame != null and is_instance_valid(_sprite_frame):
		_sprite_frame.scale = target_scale
		_sprite_frame.modulate = target_col


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.965, 0.965), UiScreen.MOTION_PANEL)


func _reset_motion_state() -> void:
	UiScreen.finish_popup(_panel, _scrim)
	if _class_change_panel != null and is_instance_valid(_class_change_panel):
		_class_change_panel.scale = Vector2.ONE
		_class_change_panel.modulate = Color.WHITE
	if _sprite_frame != null and is_instance_valid(_sprite_frame):
		_sprite_frame.scale = Vector2.ONE
		_sprite_frame.modulate = Color.WHITE
	if _class_preview_label != null and is_instance_valid(_class_preview_label):
		_class_preview_label.modulate = Color.WHITE
	for ctrl: Control in [_class_badge_label, _close_btn, _switch_class_btn]:
		UiScreen.cancel_control_motion(ctrl)


func _exit_tree() -> void:
	_stop_motion()


func _stop_motion() -> void:
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	UiScreen.kill_tween(_class_reveal_tween)
	_class_reveal_tween = null
	UiScreen.kill_tween(_sprite_hover_tween)
	_sprite_hover_tween = null
	_reset_motion_state()


func _refresh_status_effects() -> void:
	if _status_effects_flow == null:
		return
	_clear_children(_status_effects_flow)
	var entries: Array[Dictionary] = BattleHud.parse_status_effects(BattleHud.get_unit_status_effects(_unit))
	_status_effects_flow.visible = not entries.is_empty()
	if entries.is_empty():
		return
	for entry: Dictionary in entries:
		_status_effects_flow.add_child(_make_status_effect(entry))


## The effect's colour as a mark, its name and turns as text.
func _make_status_effect(entry: Dictionary) -> HBoxContainer:
	var pair: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	pair.add_child(TacticalUiTheme.tick_mark(entry.get("color", TacticalUiTheme.BONE_DIM)))
	pair.add_child(_make_remark(BattleHud.format_status_full(entry)))
	return pair


func _make_weapon_category(category_id: String) -> HBoxContainer:
	var pair: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XS)
	var icon: Texture2D = IconLibrary.get_category_icon(category_id)
	if icon != null:
		pair.add_child(_make_icon(icon, SMALL_ICON_SIZE))
	pair.add_child(_make_remark(category_id.capitalize()))
	return pair


func _resolve_unit_portrait_texture() -> Texture2D:
	if _unit == null:
		return null
	var candidate_ids: Array[String] = []
	if not _unit.portrait_id.is_empty():
		candidate_ids.append(_unit.portrait_id)
	if _registry != null and not _unit.character_id.is_empty():
		var char_def: CharacterDef = _registry.get_character_def(_unit.character_id)
		if char_def != null and not char_def.portrait_id.is_empty() and not candidate_ids.has(char_def.portrait_id):
			candidate_ids.append(char_def.portrait_id)
	if not _unit.character_id.is_empty():
		var derived_id: String = "portrait_%s" % _unit.character_id
		if not candidate_ids.has(derived_id):
			candidate_ids.append(derived_id)
		if not candidate_ids.has(_unit.character_id):
			candidate_ids.append(_unit.character_id)
	for raw_id: String in candidate_ids:
		var tex: Texture2D = _load_unit_portrait(raw_id)
		if tex != null:
			return tex
	return null


func _load_unit_portrait(raw_portrait_id: String) -> Texture2D:
	var clean_id: String = raw_portrait_id.strip_edges()
	if clean_id.is_empty():
		return null
	if clean_id.begins_with("res://") or clean_id.begins_with("user://"):
		return TacticalUiTheme.load_ui_texture(clean_id)
	if clean_id.ends_with(".png"):
		clean_id = clean_id.trim_suffix(".png")

	var file_names: Array[String] = []
	if clean_id.begins_with("portrait_"):
		file_names.append("%s.png" % clean_id)
	else:
		file_names.append("%s.png" % clean_id)
		file_names.append("portrait_%s.png" % clean_id)

	for file_name: String in file_names:
		var base_path: String = "%s/%s" % [PORTRAIT_DIR, file_name]
		var base_tex: Texture2D = TacticalUiTheme.load_ui_texture(base_path)
		if base_tex != null:
			return base_tex

	for mod_dir: String in _collect_mod_pack_dirs():
		for file_name: String in file_names:
			var mod_path: String = "%s/assets/portraits/%s" % [mod_dir, file_name]
			var mod_tex: Texture2D = TacticalUiTheme.load_ui_texture(mod_path)
			if mod_tex != null:
				return mod_tex
	return null


func _resolve_unit_sprite_texture(class_def: ClassDef) -> Texture2D:
	if _unit == null:
		return null
	var candidate_ids: Array[String] = []
	if not _unit.sprite_id.is_empty():
		candidate_ids.append(_unit.sprite_id)
	if not _unit.active_class_id.is_empty() and not candidate_ids.has(_unit.active_class_id):
		candidate_ids.append(_unit.active_class_id)
	if class_def != null and not class_def.sprite_id.is_empty() and not candidate_ids.has(class_def.sprite_id):
		candidate_ids.append(class_def.sprite_id)

	for cid: String in candidate_ids:
		var tex: Texture2D = _load_unit_sprite(cid)
		if tex != null:
			return tex
	return null


func _load_unit_sprite(raw_sprite_id: String) -> Texture2D:
	var clean_id: String = raw_sprite_id.strip_edges()
	if clean_id.is_empty():
		return null
	if clean_id.begins_with("res://") or clean_id.begins_with("user://"):
		return TacticalUiTheme.load_ui_texture(clean_id)
	if clean_id.ends_with(".png"):
		clean_id = clean_id.trim_suffix(".png")

	# 1. Check base res://assets/sprites/<id>.png
	var sprite_path: String = "%s/%s.png" % [SPRITE_DIR, clean_id]
	var base_tex: Texture2D = TacticalUiTheme.load_ui_texture(sprite_path)
	if base_tex != null:
		return base_tex

	# 2. Check loaded mod pack dirs & user://mods/* (matching UnitView._resolve_unit_texture)
	for mod_dir: String in _collect_mod_pack_dirs():
		var mod_path: String = "%s/assets/sprites/%s.png" % [mod_dir, clean_id]
		var mod_tex: Texture2D = TacticalUiTheme.load_ui_texture(mod_path)
		if mod_tex != null:
			return mod_tex

	return null


func _collect_mod_pack_dirs() -> Array[String]:
	var dirs: Array[String] = []
	if _registry != null:
		var manifests: Array[ManifestDef] = _registry.get_manifests()
		for i: int in range(manifests.size() - 1, -1, -1):
			var pdir: String = manifests[i].pack_dir
			if pdir != "" and pdir != DataRegistry.BASE_PACK_DIR and not dirs.has(pdir):
				dirs.append(pdir)

	if DirAccess.dir_exists_absolute(DataRegistry.USER_MODS_DIR):
		var dir: DirAccess = DirAccess.open(DataRegistry.USER_MODS_DIR)
		if dir != null:
			var subdirs: Array[String] = []
			dir.list_dir_begin()
			var entry: String = dir.get_next()
			while entry != "":
				if dir.current_is_dir() and not entry.begins_with("."):
					subdirs.append(DataRegistry.USER_MODS_DIR + "/" + entry)
				entry = dir.get_next()
			dir.list_dir_end()
			subdirs.sort()
			for sub: String in subdirs:
				if not dirs.has(sub):
					dirs.append(sub)
	return dirs


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		container.remove_child(child)
		child.queue_free()


func _rebuild_focus_ring() -> void:
	_focus_ring.clear()
	if _class_change_panel != null and _class_change_panel.visible:
		if _class_option != null:
			_focus_ring.append(_class_option)
		if _switch_class_btn != null:
			_focus_ring.append(_switch_class_btn)
	if _close_btn != null:
		_focus_ring.append(_close_btn)

	var count: int = _focus_ring.size()
	for i: int in range(count):
		var ctrl: Control = _focus_ring[i]
		var prev_ctrl: Control = _focus_ring[(i - 1 + count) % count]
		var next_ctrl: Control = _focus_ring[(i + 1) % count]
		ctrl.focus_neighbor_top = ctrl.get_path_to(prev_ctrl)
		ctrl.focus_neighbor_bottom = ctrl.get_path_to(next_ctrl)


func _focus_default() -> void:
	if _close_btn == null:
		return
	_last_focused = _close_btn
	if _close_btn.is_inside_tree() and _close_btn.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(_close_btn)


func _get_current_focus() -> Control:
	for ctrl: Control in _focus_ring:
		if ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	if _last_focused != null and _focus_ring.has(_last_focused):
		return _last_focused
	return _close_btn


func _shift_focus(step: int) -> void:
	if _focus_ring.is_empty():
		return
	var current: Control = _get_current_focus()
	var idx: int = _focus_ring.find(current)
	if idx < 0:
		idx = 0
	var next_idx: int = (idx + step + _focus_ring.size()) % _focus_ring.size()
	var target: Control = _focus_ring[next_idx]
	_last_focused = target
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


func _cycle_class_option(step: int) -> void:
	if _class_option == null or _class_option.item_count <= 1:
		return
	var next_idx: int = (_class_option.selected + step + _class_option.item_count) % _class_option.item_count
	_class_option.select(next_idx)
	_on_class_option_selected(next_idx)


func _activate_focused() -> void:
	var target: Control = _get_current_focus()
	if target == _class_option:
		_cycle_class_option(1)
	elif target is Button:
		var btn: Button = target as Button
		if not btn.disabled:
			btn.pressed.emit()


func _on_control_focused(ctrl: Control) -> void:
	_last_focused = ctrl


func _on_class_option_selected(_index: int) -> void:
	_update_class_change_controls()


func _on_switch_class_pressed() -> void:
	if _unit == null:
		return
	var chosen_id: String = get_selected_class_id()
	if chosen_id.is_empty() or chosen_id == _unit.active_class_id:
		return
	class_change_requested.emit(_unit.unit_id, chosen_id)


func _on_close_pressed() -> void:
	closed.emit()
