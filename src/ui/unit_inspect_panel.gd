class_name UnitInspectPanel
extends UiScreen
## Fire Emblem-style Unit Inspect & Status Sheet styled with TacticalUiTheme & IconLibrary.
## Strictly read-only observer of UnitInstance and DataRegistry; emits intent signals only.

signal closed()
signal class_change_requested(unit_id: String, new_class_id: String)

const PANEL_MIN_SIZE: Vector2 = Vector2(960.0, 610.0)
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
const COLOR_HP_HIGH: Color = Color("#2ecc71")
const COLOR_HP_MID: Color = Color("#f59e0b")
const COLOR_HP_LOW: Color = Color("#ef4444")
const COLOR_HP_BG: Color = Color("#111622")
const COLOR_HP_BORDER: Color = Color("#475569")
const COLOR_XP_GOLD: Color = Color("#f5c542")
const COLOR_MASTERY_VIOLET: Color = Color("#7c6df0")
const COLOR_LEVEL_GAIN: Color = Color("#4ade80")
const COLOR_TORCH_STATUS: Color = Color("#ffbe42")
const COLOR_SUPPORT_BOND: Color = Color("#ff8fb8")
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
var _scrim: ColorRect = null

# Structural UI references
var _panel: PanelContainer = null
var _faction_strip: ColorRect = null
var _sprite_frame: PanelContainer = null
var _sprite_rect: TextureRect = null
var _sprite_fallback_label: Label = null

var _name_label: Label = null
var _level_badge_panel: PanelContainer = null
var _level_badge_label: Label = null
var _faction_badge_panel: PanelContainer = null
var _faction_badge_label: Label = null
var _class_badge_label: Label = null
var _move_type_icon: TextureRect = null
var _move_type_label: Label = null
var _status_badge_panel: PanelContainer = null
var _status_badge_label: Label = null

var _tags_hbox: HBoxContainer = null
var _weapons_hbox: HBoxContainer = null
var _status_effects_flow: HFlowContainer = null
var _bonds_row: HBoxContainer = null
var _bonds_flow: HFlowContainer = null

var _hp_bar: ProgressBar = null
var _hp_bar_label: Label = null

var _stats_grid: GridContainer = null
var _derived_stats_row: HBoxContainer = null
var _derived_stat_labels: Dictionary = {}
var _sight_row: HBoxContainer = null
var _sight_badge_panel: PanelContainer = null
var _sight_badge_label: Label = null
var _sight_detail_label: Label = null
var _load_panel: PanelContainer = null
var _load_summary_label: Label = null
var _equip_vbox: VBoxContainer = null
var _bag_header_label: Label = null
var _bag_vbox: VBoxContainer = null

var _unit_xp_value_label: Label = null
var _unit_xp_bar: ProgressBar = null
var _unit_xp_bar_label: Label = null

var _job_xp_value_label: Label = null
var _mastered_badge: PanelContainer = null
var _job_xp_bar: ProgressBar = null
var _job_xp_bar_label: Label = null
var _mastered_flow: HFlowContainer = null

var _skills_header_label: Label = null
var _skills_vbox: VBoxContainer = null

var _class_change_panel: PanelContainer = null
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
	_ensure_ui_built()
	if active_device == InputRouter.DEVICE_MOUSE:
		_hint_label.text = "%s: Close" % config.format_action_hint("cancel", active_device)
		return
	_hint_label.text = "%s / %s: Close  •  %s/%s: Navigate  •  %s: Confirm" % [
		config.format_action_hint("cancel", active_device),
		config.format_action_hint("inspect", active_device),
		config.format_action_hint("move_up", active_device),
		config.format_action_hint("move_down", active_device),
		config.format_action_hint("confirm", active_device),
	]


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

	# Translucent backdrop scrim
	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.03, 0.05, 0.09, 0.74)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = PANEL_MIN_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	center.add_child(_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(root_vbox)

	# Faction accent strip across top
	_faction_strip = ColorRect.new()
	_faction_strip.custom_minimum_size = Vector2(0.0, 4.0)
	_faction_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_strip.color = TacticalUiTheme.COLOR_PLAYER_BLUE
	root_vbox.add_child(_faction_strip)

	# Header section
	_build_header(root_vbox)

	root_vbox.add_child(HSeparator.new())

	# Two-column body
	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(body_hbox)

	_build_left_column(body_hbox)
	body_hbox.add_child(VSeparator.new())
	_build_right_column(body_hbox)

	root_vbox.add_child(HSeparator.new())

	# Footer bar
	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(footer_hbox)

	_hint_label = Label.new()
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	footer_hbox.add_child(_hint_label)
	update_control_hints(InputConfig.new(), InputRouter.DEVICE_KEYBOARD)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.custom_minimum_size = Vector2(130.0, 34.0)
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.add_theme_font_size_override("font_size", 14)
	_close_btn.pressed.connect(_on_close_pressed)
	_close_btn.focus_entered.connect(_on_control_focused.bind(_close_btn))
	footer_hbox.add_child(_close_btn)

	_sprite_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_sprite_frame.mouse_entered.connect(_on_sprite_frame_hover.bind(true))
	_sprite_frame.mouse_exited.connect(_on_sprite_frame_hover.bind(false))
	UiScreen.wire_press_feedback(_close_btn)
	UiScreen.wire_press_feedback(_switch_class_btn)
	UiScreen.bind_center_pivot(_sprite_frame)

	_rebuild_focus_ring()


func _build_header(parent: VBoxContainer) -> void:
	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_theme_constant_override("separation", 14)
	parent.add_child(header_hbox)

	# Unit sprite preview frame
	_sprite_frame = PanelContainer.new()
	_sprite_frame.custom_minimum_size = Vector2(88.0, 88.0)
	_sprite_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sprite_frame.add_theme_stylebox_override("panel", _make_inset_box(Color(0.06, 0.08, 0.13, 0.96), TacticalUiTheme.COLOR_BORDER_GOLD, 2, 4, 4.0))
	header_hbox.add_child(_sprite_frame)

	var sprite_stack: Control = Control.new()
	sprite_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sprite_frame.add_child(sprite_stack)

	_sprite_rect = TextureRect.new()
	_sprite_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_stack.add_child(_sprite_rect)

	_sprite_fallback_label = Label.new()
	_sprite_fallback_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprite_fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sprite_fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sprite_fallback_label.add_theme_font_size_override("font_size", 24)
	_sprite_fallback_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_sprite_fallback_label.visible = false
	sprite_stack.add_child(_sprite_fallback_label)

	# Identity & HP column
	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.add_theme_constant_override("separation", 6)
	header_hbox.add_child(info_vbox)

	# Row 1: Name + Faction Badge + Active Class + Movement Type + Status
	var top_line: HBoxContainer = HBoxContainer.new()
	top_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_theme_constant_override("separation", 8)
	info_vbox.add_child(top_line)

	_name_label = Label.new()
	_name_label.text = "Unit"
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	top_line.add_child(_name_label)

	_level_badge_panel = PanelContainer.new()
	_level_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_level_badge_panel.add_theme_stylebox_override("panel", _make_inset_box(Color("#2b210b"), COLOR_XP_GOLD, 1, 3, 7.0, 2.0))
	_level_badge_label = Label.new()
	_level_badge_label.text = "Lv 1"
	_level_badge_label.add_theme_font_size_override("font_size", 14)
	_level_badge_label.add_theme_color_override("font_color", COLOR_XP_GOLD)
	_level_badge_panel.add_child(_level_badge_label)
	top_line.add_child(_level_badge_panel)

	_faction_badge_panel = PanelContainer.new()
	_faction_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_faction_badge_label = Label.new()
	_faction_badge_label.text = "PLAYER"
	_faction_badge_label.add_theme_font_size_override("font_size", 11)
	_faction_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_faction_badge_panel.add_child(_faction_badge_label)
	top_line.add_child(_faction_badge_panel)

	var class_pill: PanelContainer = PanelContainer.new()
	class_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	class_pill.add_theme_stylebox_override("panel", _make_inset_box(Color(0.16, 0.14, 0.08, 0.92), TacticalUiTheme.COLOR_BORDER_GOLD, 1, 3, 6.0, 2.0))
	_class_badge_label = Label.new()
	_class_badge_label.text = "Class"
	_class_badge_label.add_theme_font_size_override("font_size", 13)
	_class_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	class_pill.add_child(_class_badge_label)
	top_line.add_child(class_pill)

	var move_pill: PanelContainer = PanelContainer.new()
	move_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	move_pill.add_theme_stylebox_override("panel", _make_inset_box(Color(0.09, 0.13, 0.2, 0.9), Color(0.42, 0.52, 0.68, 0.65), 1, 3, 6.0, 2.0))
	var move_hbox: HBoxContainer = HBoxContainer.new()
	move_hbox.add_theme_constant_override("separation", 4)
	move_pill.add_child(move_hbox)

	_move_type_icon = TextureRect.new()
	_move_type_icon.custom_minimum_size = Vector2(16.0, 16.0)
	_move_type_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_move_type_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_move_type_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var boot_tex: Texture2D = IconLibrary.get_badge_icon("boot")
	_move_type_icon.texture = boot_tex
	_move_type_icon.visible = (boot_tex != null)
	move_hbox.add_child(_move_type_icon)

	_move_type_label = Label.new()
	_move_type_label.text = "Infantry"
	_move_type_label.add_theme_font_size_override("font_size", 12)
	_move_type_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	move_hbox.add_child(_move_type_label)
	top_line.add_child(move_pill)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(spacer)

	_status_badge_panel = PanelContainer.new()
	_status_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_badge_label = Label.new()
	_status_badge_label.text = "READY"
	_status_badge_label.add_theme_font_size_override("font_size", 11)
	_status_badge_panel.add_child(_status_badge_label)
	top_line.add_child(_status_badge_panel)

	# Row 2: Tags & Weapon Proficiencies
	var meta_line: HBoxContainer = HBoxContainer.new()
	meta_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_line.add_theme_constant_override("separation", 12)
	info_vbox.add_child(meta_line)

	_tags_hbox = HBoxContainer.new()
	_tags_hbox.add_theme_constant_override("separation", 6)
	meta_line.add_child(_tags_hbox)

	var meta_spacer: Control = Control.new()
	meta_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_line.add_child(meta_spacer)

	_weapons_hbox = HBoxContainer.new()
	_weapons_hbox.add_theme_constant_override("separation", 6)
	meta_line.add_child(_weapons_hbox)

	# Active status effect badges (hidden when unit has no active status effects)
	_status_effects_flow = HFlowContainer.new()
	_status_effects_flow.name = "StatusEffectsFlow"
	_status_effects_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_effects_flow.add_theme_constant_override("h_separation", 6)
	_status_effects_flow.add_theme_constant_override("v_separation", 4)
	_status_effects_flow.visible = false
	info_vbox.add_child(_status_effects_flow)

	# Support Bonds row (hidden until set_support_bonds is populated)
	_bonds_row = HBoxContainer.new()
	_bonds_row.name = "SupportBondsRow"
	_bonds_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bonds_row.add_theme_constant_override("separation", 6)
	_bonds_row.visible = false
	info_vbox.add_child(_bonds_row)

	var bonds_prefix: Label = Label.new()
	bonds_prefix.text = "Bonds:"
	bonds_prefix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bonds_prefix.add_theme_font_size_override("font_size", 11)
	bonds_prefix.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_bonds_row.add_child(bonds_prefix)

	_bonds_flow = HFlowContainer.new()
	_bonds_flow.name = "SupportBondsFlow"
	_bonds_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bonds_flow.add_theme_constant_override("h_separation", 6)
	_bonds_flow.add_theme_constant_override("v_separation", 4)
	_bonds_row.add_child(_bonds_flow)

	# Row 3: HP Bar
	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_theme_constant_override("separation", 8)
	info_vbox.add_child(hp_row)

	var heart_tex: Texture2D = IconLibrary.get_badge_icon("hp_heart")
	if heart_tex != null:
		var heart_icon: TextureRect = TextureRect.new()
		heart_icon.texture = heart_tex
		heart_icon.custom_minimum_size = Vector2(20.0, 20.0)
		heart_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hp_row.add_child(heart_icon)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(0.0, 22.0)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.show_percentage = false
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(1.0))
	hp_row.add_child(_hp_bar)

	_hp_bar_label = Label.new()
	_hp_bar_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_bar_label.add_theme_font_size_override("font_size", 13)
	_hp_bar_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_hp_bar.add_child(_hp_bar_label)


func _build_left_column(parent: HBoxContainer) -> void:
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(445.0, 0.0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	parent.add_child(left_col)

	# 10-Stat Breakdown Header
	var stats_hdr_row: HBoxContainer = HBoxContainer.new()
	stats_hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_child(stats_hdr_row)

	var stats_hdr: Label = Label.new()
	stats_hdr.text = "ATTRIBUTES"
	stats_hdr.add_theme_font_size_override("font_size", 13)
	stats_hdr.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	stats_hdr_row.add_child(stats_hdr)

	var stats_hdr_spacer: Control = Control.new()
	stats_hdr_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_hdr_row.add_child(stats_hdr_spacer)

	var stats_legend: Label = Label.new()
	stats_legend.text = "(+N) Level Gains  •  Hover for breakdown"
	stats_legend.add_theme_font_size_override("font_size", 11)
	stats_legend.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	stats_hdr_row.add_child(stats_legend)

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_grid.add_theme_constant_override("h_separation", 8)
	_stats_grid.add_theme_constant_override("v_separation", 5)
	left_col.add_child(_stats_grid)

	# Compact derived combat stats (ATK / HIT / AVO / CRIT / AS / RNG)
	_derived_stats_row = HBoxContainer.new()
	_derived_stats_row.name = "DerivedStatsRow"
	_derived_stats_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_derived_stats_row.add_theme_constant_override("separation", 5)
	_derived_stats_row.tooltip_text = "Derived combat stats from effective attributes and equipped weapon."
	left_col.add_child(_derived_stats_row)
	_derived_stat_labels.clear()
	for stat_key: String in DERIVED_STAT_KEYS:
		var cell: PanelContainer = PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.tooltip_text = "Derived combat stat: %s" % stat_key
		cell.add_theme_stylebox_override(
			"panel",
			_make_inset_box(Color(0.07, 0.10, 0.16, 0.92), Color(0.79, 0.64, 0.29, 0.34), 1, 3, 4.0, 2.0)
		)
		var cell_hbox: HBoxContainer = HBoxContainer.new()
		cell_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		cell_hbox.add_theme_constant_override("separation", 4)
		cell.add_child(cell_hbox)

		var key_lbl: Label = Label.new()
		key_lbl.text = stat_key
		key_lbl.add_theme_font_size_override("font_size", 10)
		key_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
		cell_hbox.add_child(key_lbl)

		var value_lbl: Label = Label.new()
		value_lbl.text = "--"
		value_lbl.add_theme_font_size_override("font_size", 12)
		value_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
		cell_hbox.add_child(value_lbl)
		_derived_stat_labels[stat_key] = value_lbl
		_derived_stats_row.add_child(cell)

	# Compact fog-sight chip (base ruleset sight + class bonus + torch status)
	_sight_row = HBoxContainer.new()
	_sight_row.name = "SightRow"
	_sight_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sight_row.add_theme_constant_override("separation", 6)
	left_col.add_child(_sight_row)

	_sight_badge_panel = PanelContainer.new()
	_sight_badge_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_sight_badge_panel.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.07, 0.10, 0.16, 0.92), Color(0.79, 0.64, 0.29, 0.42), 1, 3, 7.0, 2.0)
	)
	_sight_row.add_child(_sight_badge_panel)

	_sight_badge_label = Label.new()
	_sight_badge_label.text = "SIGHT 5"
	_sight_badge_label.add_theme_font_size_override("font_size", 11)
	_sight_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_sight_badge_panel.add_child(_sight_badge_label)

	_sight_detail_label = Label.new()
	_sight_detail_label.text = ""
	_sight_detail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sight_detail_label.add_theme_font_size_override("font_size", 11)
	_sight_detail_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_sight_row.add_child(_sight_detail_label)

	# Compact Carry Load & Equipment Weight strip
	_load_panel = PanelContainer.new()
	_load_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.07, 0.10, 0.16, 0.92), Color(0.79, 0.64, 0.29, 0.35), 1, 3, 9.0, 5.0))
	left_col.add_child(_load_panel)

	_load_summary_label = Label.new()
	_load_summary_label.text = "Load 0 / 0  •  Equip Wt 0 / CON 0  •  AS Penalty 0"
	_load_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_summary_label.add_theme_font_size_override("font_size", 12)
	_load_summary_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_load_panel.add_child(_load_summary_label)

	left_col.add_child(HSeparator.new())

	# Equipment & Bag Scrollable Section
	var gear_scroll: ScrollContainer = ScrollContainer.new()
	gear_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gear_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(gear_scroll)

	var gear_vbox: VBoxContainer = VBoxContainer.new()
	gear_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_vbox.add_theme_constant_override("separation", 6)
	gear_scroll.add_child(gear_vbox)

	var equip_hdr: Label = Label.new()
	equip_hdr.text = "EQUIPMENT SLOTS"
	equip_hdr.add_theme_font_size_override("font_size", 13)
	equip_hdr.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	gear_vbox.add_child(equip_hdr)

	_equip_vbox = VBoxContainer.new()
	_equip_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_vbox.add_theme_constant_override("separation", 4)
	gear_vbox.add_child(_equip_vbox)

	_bag_header_label = Label.new()
	_bag_header_label.text = "INVENTORY BAG (0 / 6)"
	_bag_header_label.add_theme_font_size_override("font_size", 13)
	_bag_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	gear_vbox.add_child(_bag_header_label)

	_bag_vbox = VBoxContainer.new()
	_bag_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_vbox.add_theme_constant_override("separation", 4)
	gear_vbox.add_child(_bag_vbox)


func _build_right_column(parent: HBoxContainer) -> void:
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(435.0, 0.0)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	parent.add_child(right_col)

	# Unit Level XP + Class Mastery Progression Section
	var unit_xp_hdr_row: HBoxContainer = HBoxContainer.new()
	unit_xp_hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_xp_hdr_row.add_theme_constant_override("separation", 8)
	right_col.add_child(unit_xp_hdr_row)

	var unit_xp_hdr: Label = Label.new()
	unit_xp_hdr.text = "UNIT LEVEL XP"
	unit_xp_hdr.add_theme_font_size_override("font_size", 12)
	unit_xp_hdr.add_theme_color_override("font_color", COLOR_XP_GOLD)
	unit_xp_hdr_row.add_child(unit_xp_hdr)

	var unit_xp_spacer: Control = Control.new()
	unit_xp_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_xp_hdr_row.add_child(unit_xp_spacer)

	_unit_xp_value_label = Label.new()
	_unit_xp_value_label.text = "Lv 1  •  0 / 100"
	_unit_xp_value_label.add_theme_font_size_override("font_size", 12)
	_unit_xp_value_label.add_theme_color_override("font_color", COLOR_XP_GOLD)
	unit_xp_hdr_row.add_child(_unit_xp_value_label)

	_unit_xp_bar = ProgressBar.new()
	_unit_xp_bar.custom_minimum_size = Vector2(0.0, 16.0)
	_unit_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_xp_bar.show_percentage = false
	_unit_xp_bar.min_value = 0.0
	_unit_xp_bar.max_value = 100.0
	_unit_xp_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_unit_xp_bar.add_theme_stylebox_override("fill", _make_solid_bar_fill(COLOR_XP_GOLD))
	right_col.add_child(_unit_xp_bar)

	_unit_xp_bar_label = Label.new()
	_unit_xp_bar_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_unit_xp_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unit_xp_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_unit_xp_bar_label.add_theme_font_size_override("font_size", 11)
	_unit_xp_bar_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_unit_xp_bar.add_child(_unit_xp_bar_label)

	var prog_hdr_row: HBoxContainer = HBoxContainer.new()
	prog_hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_hdr_row.add_theme_constant_override("separation", 8)
	right_col.add_child(prog_hdr_row)

	var prog_hdr: Label = Label.new()
	prog_hdr.text = "CLASS MASTERY"
	prog_hdr.add_theme_font_size_override("font_size", 12)
	prog_hdr.add_theme_color_override("font_color", Color("#a5b4fc"))
	prog_hdr_row.add_child(prog_hdr)

	var prog_spacer: Control = Control.new()
	prog_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_hdr_row.add_child(prog_spacer)

	_job_xp_value_label = Label.new()
	_job_xp_value_label.text = "0 / 100"
	_job_xp_value_label.add_theme_font_size_override("font_size", 12)
	_job_xp_value_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	prog_hdr_row.add_child(_job_xp_value_label)

	_mastered_badge = PanelContainer.new()
	_mastered_badge.add_theme_stylebox_override("panel", _make_inset_box(Color(0.32, 0.24, 0.06, 0.95), TacticalUiTheme.COLOR_ACCENT_GOLD, 1, 3, 6.0, 1.0))
	var mastered_lbl: Label = Label.new()
	mastered_lbl.text = "MASTERED"
	mastered_lbl.add_theme_font_size_override("font_size", 10)
	mastered_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_mastered_badge.add_child(mastered_lbl)
	_mastered_badge.visible = false
	prog_hdr_row.add_child(_mastered_badge)

	_job_xp_bar = ProgressBar.new()
	_job_xp_bar.custom_minimum_size = Vector2(0.0, 16.0)
	_job_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_job_xp_bar.show_percentage = false
	_job_xp_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_job_xp_bar.add_theme_stylebox_override("fill", _make_solid_bar_fill(COLOR_MASTERY_VIOLET))
	right_col.add_child(_job_xp_bar)

	_job_xp_bar_label = Label.new()
	_job_xp_bar_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_job_xp_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_job_xp_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_job_xp_bar_label.add_theme_font_size_override("font_size", 11)
	_job_xp_bar_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_job_xp_bar.add_child(_job_xp_bar_label)

	# Mastered Classes list
	var mastered_row: HBoxContainer = HBoxContainer.new()
	mastered_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mastered_row.add_theme_constant_override("separation", 6)
	right_col.add_child(mastered_row)

	var mastered_prefix: Label = Label.new()
	mastered_prefix.text = "Mastered:"
	mastered_prefix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mastered_prefix.add_theme_font_size_override("font_size", 12)
	mastered_prefix.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	mastered_row.add_child(mastered_prefix)

	_mastered_flow = HFlowContainer.new()
	_mastered_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mastered_flow.add_theme_constant_override("h_separation", 6)
	_mastered_flow.add_theme_constant_override("v_separation", 4)
	mastered_row.add_child(_mastered_flow)

	right_col.add_child(HSeparator.new())

	# Active Skills section
	_skills_header_label = Label.new()
	_skills_header_label.text = "ACTIVE SKILLS"
	_skills_header_label.add_theme_font_size_override("font_size", 13)
	_skills_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	right_col.add_child(_skills_header_label)

	var skills_scroll: ScrollContainer = ScrollContainer.new()
	skills_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skills_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skills_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(skills_scroll)

	_skills_vbox = VBoxContainer.new()
	_skills_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_vbox.add_theme_constant_override("separation", 6)
	skills_scroll.add_child(_skills_vbox)

	# Class Change section (shown only when allow_class_change == true)
	_class_change_panel = PanelContainer.new()
	_class_change_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_change_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.08, 0.11, 0.18, 0.94), TacticalUiTheme.COLOR_BORDER_GOLD, 1, 4, 10.0, 8.0))
	_class_change_panel.visible = false
	right_col.add_child(_class_change_panel)

	var cc_vbox: VBoxContainer = VBoxContainer.new()
	cc_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc_vbox.add_theme_constant_override("separation", 6)
	_class_change_panel.add_child(cc_vbox)

	var cc_hdr: Label = Label.new()
	cc_hdr.text = "CLASS CHANGE"
	cc_hdr.add_theme_font_size_override("font_size", 12)
	cc_hdr.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	cc_vbox.add_child(cc_hdr)

	var cc_row: HBoxContainer = HBoxContainer.new()
	cc_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc_row.add_theme_constant_override("separation", 8)
	cc_vbox.add_child(cc_row)

	_class_option = OptionButton.new()
	_class_option.custom_minimum_size = Vector2(210.0, 34.0)
	_class_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_option.focus_mode = Control.FOCUS_NONE
	_class_option.add_theme_font_size_override("font_size", 13)
	_class_option.item_selected.connect(_on_class_option_selected)
	_class_option.focus_entered.connect(_on_control_focused.bind(_class_option))
	cc_row.add_child(_class_option)

	_switch_class_btn = Button.new()
	_switch_class_btn.text = "Switch Class"
	_switch_class_btn.custom_minimum_size = Vector2(128.0, 34.0)
	_switch_class_btn.focus_mode = Control.FOCUS_NONE
	_switch_class_btn.add_theme_font_size_override("font_size", 13)
	_switch_class_btn.pressed.connect(_on_switch_class_pressed)
	_switch_class_btn.focus_entered.connect(_on_control_focused.bind(_switch_class_btn))
	cc_row.add_child(_switch_class_btn)

	_class_preview_label = Label.new()
	_class_preview_label.text = ""
	_class_preview_label.add_theme_font_size_override("font_size", 11)
	_class_preview_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	cc_vbox.add_child(_class_preview_label)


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
	_faction_badge_label.text = "—"
	_class_badge_label.text = "—"
	_move_type_label.text = "—"
	_status_badge_label.text = "—"
	_hp_bar.max_value = 1.0
	_hp_bar.value = 0.0
	_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(0.0))
	_hp_bar_label.text = "HP  0 / 0"
	_load_summary_label.text = "Load -- / --"
	_unit_xp_bar.value = 0.0
	_unit_xp_bar_label.text = "UNIT XP  0 / 100"
	_unit_xp_value_label.text = "Lv --  •  0 / 100"
	_sprite_rect.texture = null
	_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_fallback_label.text = "?"
	_sprite_fallback_label.visible = true
	for derived_key: String in DERIVED_STAT_KEYS:
		var derived_lbl: Label = _derived_stat_labels.get(derived_key) as Label
		if derived_lbl != null:
			derived_lbl.text = "--"
	_clear_children(_tags_hbox)
	_clear_children(_weapons_hbox)
	_clear_children(_status_effects_flow)
	_status_effects_flow.visible = false
	if _bonds_row != null:
		_bonds_row.visible = false
	_clear_children(_bonds_flow)
	if _sight_row != null:
		_sight_row.visible = false
	if _sight_badge_label != null:
		_sight_badge_label.text = "SIGHT --"
	if _sight_detail_label != null:
		_sight_detail_label.text = ""
	_clear_children(_stats_grid)
	_clear_children(_equip_vbox)
	_clear_children(_bag_vbox)
	_clear_children(_mastered_flow)
	_clear_children(_skills_vbox)
	UiScreen.kill_tween(_class_reveal_tween)
	_class_reveal_tween = null
	_class_change_panel.scale = Vector2.ONE
	_class_change_panel.modulate = Color.WHITE
	_class_change_panel.visible = false
	_class_preview_label.modulate = Color.WHITE
	_last_class_id_shown = ""
	_last_class_preview_text = ""
	_class_option.focus_mode = Control.FOCUS_NONE
	_switch_class_btn.focus_mode = Control.FOCUS_NONE
	_rebuild_focus_ring()


func _refresh_header() -> void:
	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var faction_color: Color = _get_faction_color(_unit.faction)
	_faction_strip.color = faction_color
	_sprite_frame.add_theme_stylebox_override("panel", _make_inset_box(Color(0.06, 0.08, 0.13, 0.96), faction_color, 2, 4, 4.0))

	# Portrait preview: prefer crisp portrait art, fall back to the board sprite.
	var portrait_tex: Texture2D = _resolve_unit_portrait_texture()
	if portrait_tex != null:
		_sprite_rect.texture = portrait_tex
		_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite_fallback_label.visible = false
	else:
		var sprite_tex: Texture2D = _resolve_unit_sprite_texture(class_def)
		_sprite_rect.texture = sprite_tex
		_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if sprite_tex != null:
			_sprite_fallback_label.visible = false
		else:
			var fallback_name: String = _unit.display_name if not _unit.display_name.is_empty() else _unit.unit_id
			_sprite_fallback_label.text = fallback_name.substr(0, 2).to_upper() if not fallback_name.is_empty() else "?"
			_sprite_fallback_label.visible = true

	# Display name & gold Level badge
	_name_label.text = _unit.display_name if not _unit.display_name.is_empty() else _unit.unit_id
	_level_badge_label.text = "Lv %d" % maxi(1, _unit.level)

	# Faction badge
	var faction_text: String = _unit.faction.to_upper() if not _unit.faction.is_empty() else "NEUTRAL"
	_faction_badge_label.text = faction_text
	var faction_bg: Color = Color(faction_color.r * 0.34, faction_color.g * 0.34, faction_color.b * 0.34, 0.95)
	_faction_badge_panel.add_theme_stylebox_override("panel", _make_inset_box(faction_bg, faction_color, 1, 3, 7.0, 2.0))

	# Active Class Name & Movement Type
	var class_name_text: String = class_def.name if class_def != null and not class_def.name.is_empty() else _unit.active_class_id.capitalize()
	if class_name_text.is_empty():
		class_name_text = "Unclassed"
	_class_badge_label.text = class_name_text

	var move_type: String = _unit.get_movement_type(_registry)
	_move_type_label.text = move_type.capitalize()

	# Unit readiness badge
	if not _unit.alive:
		_status_badge_label.text = "DEFEATED"
		_status_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
		_status_badge_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.24, 0.08, 0.09, 0.9), TacticalUiTheme.COLOR_ENEMY_CRIMSON, 1, 3, 6.0, 2.0))
	elif _unit.has_acted:
		_status_badge_label.text = "ACTED"
		_status_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_status_badge_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.11, 0.13, 0.18, 0.9), Color(0.45, 0.45, 0.5, 0.6), 1, 3, 6.0, 2.0))
	else:
		_status_badge_label.text = "READY"
		_status_badge_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ALLY_GREEN)
		_status_badge_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.08, 0.22, 0.14, 0.9), TacticalUiTheme.COLOR_ALLY_GREEN, 1, 3, 6.0, 2.0))

	# Tags pills
	_clear_children(_tags_hbox)
	var tags: PackedStringArray = _unit.get_tags(_registry)
	var tag_prefix: Label = Label.new()
	tag_prefix.text = "Tags:"
	tag_prefix.add_theme_font_size_override("font_size", 11)
	tag_prefix.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_tags_hbox.add_child(tag_prefix)

	if tags.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "None"
		none_lbl.add_theme_font_size_override("font_size", 11)
		none_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_tags_hbox.add_child(none_lbl)
	else:
		for tag: String in tags:
			_tags_hbox.add_child(_make_tag_pill(tag))

	# Weapon proficiencies from active class
	_clear_children(_weapons_hbox)
	if class_def != null and not class_def.weapon_categories.is_empty():
		var w_prefix: Label = Label.new()
		w_prefix.text = "Arms:"
		w_prefix.add_theme_font_size_override("font_size", 11)
		w_prefix.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_weapons_hbox.add_child(w_prefix)
		for cat: String in class_def.weapon_categories:
			_weapons_hbox.add_child(_make_weapon_category_chip(cat))

	# Active status effects
	_refresh_status_effects()

	# Universal health-colored HP bar (never faction blue)
	var max_hp: int = _unit.get_max_hp(_registry)
	var cur_hp: int = clampi(_unit.hp, 0, max_hp)
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = float(maxi(1, max_hp))
	_hp_bar.value = float(cur_hp)
	_hp_bar_label.text = "HP   %d / %d" % [cur_hp, max_hp]

	var hp_ratio: float = float(cur_hp) / float(maxi(1, max_hp))
	_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill_style(hp_ratio))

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

			_stats_grid.add_child(
				_make_stat_card(key, eff_val, base_val, personal_val, level_val, gear_val, key == "mov" and encumbered)
			)

	_refresh_derived_stats()
	_refresh_sight_badge()
	_refresh_load_summary()


func _refresh_sight_badge() -> void:
	if _sight_row == null or _sight_badge_label == null or _sight_badge_panel == null:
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
		_sight_badge_label.text = "SIGHT +%d" % total_bonus
		_sight_detail_label.text = "(Total %d tiles)" % total_sight
	elif total_bonus < 0:
		_sight_badge_label.text = "SIGHT %d" % total_bonus
		_sight_detail_label.text = "(Total %d tiles)" % total_sight
	else:
		_sight_badge_label.text = "SIGHT %d" % total_sight
		_sight_detail_label.text = ""

	var accent: Color = TacticalUiTheme.COLOR_ACCENT_GOLD
	if torch_bonus > 0:
		accent = COLOR_TORCH_STATUS
	elif total_bonus != 0:
		accent = Color("#7dd3fc")
	_sight_badge_label.add_theme_color_override("font_color", accent)
	_sight_badge_panel.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(accent.r * 0.16, accent.g * 0.16, accent.b * 0.16, 0.92), accent, 1, 3, 7.0, 2.0)
	)
	_sight_badge_panel.tooltip_text = (
		"Fog sight: %d tiles  (Base %d, Class %s, Torch %s)" % [
			total_sight,
			base_sight,
			_format_signed(class_bonus),
			_format_signed(torch_bonus),
		]
	)
	_sight_row.tooltip_text = _sight_badge_panel.tooltip_text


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
		_bonds_flow.add_child(_make_bond_chip(entry))


func _make_bond_chip(entry: Dictionary) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var bg: Color = Color(COLOR_SUPPORT_BOND.r * 0.18, COLOR_SUPPORT_BOND.g * 0.18, COLOR_SUPPORT_BOND.b * 0.18, 0.92)
	chip.add_theme_stylebox_override("panel", _make_inset_box(bg, COLOR_SUPPORT_BOND, 1, 3, 7.0, 1.0))
	var lbl: Label = Label.new()
	lbl.text = _format_bond_chip_text(entry)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COLOR_SUPPORT_BOND)
	chip.add_child(lbl)
	return chip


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
		text += "  •  ENC (-1 MOV)"

	_load_summary_label.text = text
	_load_panel.tooltip_text = "Equipped Wt %d (CON %d) + Bag Wt %d (×0.5) = %s / %d Capacity" % [
		equip_wt,
		con_val,
		bag_wt,
		load_str,
		cap,
	]
	if encumbered or as_pen > 0:
		_load_summary_label.add_theme_color_override("font_color", COLOR_HP_MID)
		_load_panel.add_theme_stylebox_override("panel", _make_inset_box(Color("#2d210f"), COLOR_HP_MID, 1, 3, 9.0, 5.0))
	else:
		_load_summary_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_load_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.07, 0.10, 0.16, 0.92), Color(0.79, 0.64, 0.29, 0.35), 1, 3, 9.0, 5.0))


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


func _make_stat_card(
	stat_key: String,
	eff_val: int,
	base_val: int,
	personal_val: int,
	level_val: int,
	gear_val: int,
	is_mov_encumbered: bool = false
) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var total_bonus: int = personal_val + level_val + gear_val
	var border_col: Color = Color(0.79, 0.64, 0.29, 0.26)
	if is_mov_encumbered:
		border_col = Color(0.96, 0.62, 0.04, 0.72)
	elif level_val > 0:
		border_col = Color(0.29, 0.87, 0.50, 0.55)
	elif total_bonus < 0:
		border_col = Color(0.91, 0.36, 0.36, 0.55)
	card.add_theme_stylebox_override("panel", _make_inset_box(Color(0.08, 0.11, 0.17, 0.88), border_col, 1, 3, 8.0, 4.0))

	var enc_tip: String = ", Encumbered -1" if is_mov_encumbered else ""
	card.tooltip_text = "%s: %d  (Class %d, Personal %s, Level %s, Gear %s%s)" % [
		stat_key.to_upper(),
		eff_val,
		base_val,
		_format_signed(personal_val),
		_format_signed(level_val),
		_format_signed(gear_val),
		enc_tip,
	]

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var name_lbl: Label = Label.new()
	name_lbl.text = stat_key.to_upper()
	name_lbl.custom_minimum_size = Vector2(38.0, 0.0)
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	row.add_child(name_lbl)

	var val_lbl: Label = Label.new()
	val_lbl.text = str(eff_val)
	val_lbl.custom_minimum_size = Vector2(26.0, 0.0)
	val_lbl.add_theme_font_size_override("font_size", 15)
	if is_mov_encumbered:
		val_lbl.add_theme_color_override("font_color", COLOR_HP_MID)
	elif level_val > 0 or gear_val > 0:
		val_lbl.add_theme_color_override("font_color", COLOR_LEVEL_GAIN)
	elif total_bonus < 0:
		val_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
	else:
		val_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	row.add_child(val_lbl)

	if level_val > 0:
		var lvl_lbl: Label = Label.new()
		lvl_lbl.text = "(+%d)" % level_val
		lvl_lbl.add_theme_font_size_override("font_size", 12)
		lvl_lbl.add_theme_color_override("font_color", COLOR_LEVEL_GAIN)
		row.add_child(lvl_lbl)

	var tag_lbl: Label = Label.new()
	tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag_lbl.add_theme_font_size_override("font_size", 11)
	if is_mov_encumbered:
		tag_lbl.text = "ENC -1"
		tag_lbl.add_theme_color_override("font_color", COLOR_HP_MID)
	elif gear_val != 0:
		tag_lbl.text = "Gear %s" % _format_signed(gear_val)
		tag_lbl.add_theme_color_override("font_color", Color("#9ec4e8") if gear_val > 0 else Color("#e69a9a"))
	else:
		tag_lbl.text = ""
	row.add_child(tag_lbl)

	return card


func _format_signed(value: int) -> String:
	if value > 0:
		return "+%d" % value
	return str(value)


func _refresh_equipment_and_bag() -> void:
	_clear_children(_equip_vbox)
	_clear_children(_bag_vbox)

	var ordered_slots: Array[String] = _get_ordered_equipment_slots()
	if ordered_slots.is_empty():
		var empty_eq: Label = Label.new()
		empty_eq.text = "No equipment slots configured."
		empty_eq.add_theme_font_size_override("font_size", 12)
		empty_eq.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_equip_vbox.add_child(empty_eq)
	else:
		for slot_id: String in ordered_slots:
			var item_inst: ItemInstance = _unit.get_equipped(slot_id)
			_equip_vbox.add_child(_make_item_row(slot_id.to_upper(), item_inst))

	var ruleset: RulesetDef = _registry.get_ruleset() if _registry != null else null
	var bag_cap: int = ruleset.bag_capacity if ruleset != null else 6
	_bag_header_label.text = "INVENTORY BAG (%d / %d)" % [_unit.bag.size(), bag_cap]

	if _unit.bag.is_empty():
		var empty_bag: Label = Label.new()
		empty_bag.text = "Bag is empty."
		empty_bag.add_theme_font_size_override("font_size", 12)
		empty_bag.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_bag_vbox.add_child(empty_bag)
	else:
		for i: int in range(_unit.bag.size()):
			var bag_item: ItemInstance = _unit.bag[i]
			_bag_vbox.add_child(_make_item_row("#%d" % (i + 1), bag_item))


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


func _make_item_row(slot_tag: String, item_inst: ItemInstance) -> PanelContainer:
	var row_panel: PanelContainer = PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_panel.add_theme_stylebox_override("panel", _make_inset_box(Color(0.08, 0.11, 0.17, 0.85), Color(0.79, 0.64, 0.29, 0.22), 1, 3, 8.0, 4.0))

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	row_panel.add_child(row)

	var slot_lbl: Label = Label.new()
	slot_lbl.text = slot_tag
	slot_lbl.custom_minimum_size = Vector2(74.0, 0.0)
	slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_lbl.add_theme_font_size_override("font_size", 11)
	slot_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	row.add_child(slot_lbl)

	if item_inst == null:
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "— Empty —"
		empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		row.add_child(empty_lbl)
		return row_panel

	var item_def: ItemDef = _registry.get_item_def(item_inst.item_id) if _registry != null else null
	var icon_tex: Texture2D = IconLibrary.get_item_icon(item_def)
	if icon_tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(22.0, 22.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon_rect)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 1)
	row.add_child(text_col)

	var item_name_lbl: Label = Label.new()
	item_name_lbl.text = item_def.name if item_def != null and not item_def.name.is_empty() else item_inst.item_id
	item_name_lbl.add_theme_font_size_override("font_size", 13)
	item_name_lbl.add_theme_color_override(
		"font_color",
		TacticalUiTheme.COLOR_ENEMY_CRIMSON if item_inst.is_broken() else TacticalUiTheme.COLOR_TEXT_IVORY
	)
	text_col.add_child(item_name_lbl)

	var detail_text: String = _format_item_brief(item_def)
	if not detail_text.is_empty():
		var detail_lbl: Label = Label.new()
		detail_lbl.text = detail_text
		detail_lbl.add_theme_font_size_override("font_size", 11)
		detail_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		text_col.add_child(detail_lbl)

	var dur_lbl: Label = Label.new()
	dur_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dur_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dur_lbl.custom_minimum_size = Vector2(58.0, 0.0)
	dur_lbl.add_theme_font_size_override("font_size", 12)
	if item_inst.is_broken():
		dur_lbl.text = "BROKEN"
		dur_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ENEMY_CRIMSON)
	elif item_inst.is_infinite():
		dur_lbl.text = "∞"
		dur_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	elif item_def != null and item_def.max_uses > 0:
		dur_lbl.text = "%d / %d" % [item_inst.uses, item_def.max_uses]
		var low_uses: bool = item_inst.uses <= maxi(1, int(ceil(float(item_def.max_uses) * 0.25)))
		dur_lbl.add_theme_color_override("font_color", Color("#f5b841") if low_uses else TacticalUiTheme.COLOR_TEXT_IVORY)
	else:
		dur_lbl.text = "%d uses" % item_inst.uses
		dur_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	row.add_child(dur_lbl)

	return row_panel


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
	# Unit Level XP bar (gold)
	var cur_unit_xp: int = clampi(_unit.xp, 0, 100)
	_unit_xp_value_label.text = "Lv %d  •  %d / 100" % [maxi(1, _unit.level), cur_unit_xp]
	_unit_xp_bar.min_value = 0.0
	_unit_xp_bar.max_value = 100.0
	_unit_xp_bar.value = float(cur_unit_xp)
	_unit_xp_bar_label.text = "UNIT XP  %d / 100" % cur_unit_xp

	# Class Mastery XP bar (violet)
	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var cur_xp: int = int(_unit.job_xp.get(_unit.active_class_id, 0))
	var mastery_xp: int = class_def.mastery_xp if class_def != null else 100
	var is_mastered: bool = _unit.mastered_classes.has(_unit.active_class_id) or (mastery_xp > 0 and cur_xp >= mastery_xp)

	_job_xp_value_label.text = "%d / %d" % [cur_xp, mastery_xp]
	_mastered_badge.visible = is_mastered

	var safe_max: int = maxi(1, mastery_xp)
	_job_xp_bar.min_value = 0.0
	_job_xp_bar.max_value = float(safe_max)
	_job_xp_bar.value = float(clampi(cur_xp, 0, safe_max))
	_job_xp_bar_label.text = "CLASS MASTERY  %d / %d" % [cur_xp, mastery_xp]

	# Mastered classes list
	_clear_children(_mastered_flow)
	if _unit.mastered_classes.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "None yet"
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_mastered_flow.add_child(none_lbl)
	else:
		for cid: String in _unit.mastered_classes:
			var mdef: ClassDef = _registry.get_class_def(cid) if _registry != null else null
			var mname: String = mdef.name if mdef != null and not mdef.name.is_empty() else cid.capitalize()
			var pill: PanelContainer = PanelContainer.new()
			pill.add_theme_stylebox_override("panel", _make_inset_box(Color(0.24, 0.19, 0.07, 0.9), TacticalUiTheme.COLOR_ACCENT_GOLD, 1, 3, 7.0, 2.0))
			var lbl: Label = Label.new()
			lbl.text = mname
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
			pill.add_child(lbl)
			_mastered_flow.add_child(pill)

	# Active skills list
	_clear_children(_skills_vbox)
	var skill_ids: Array[String] = _unit.get_active_skill_ids(_registry)
	_skills_header_label.text = "ACTIVE SKILLS (%d)" % skill_ids.size()

	if skill_ids.is_empty():
		var no_skills: Label = Label.new()
		no_skills.text = "No active skills unlocked."
		no_skills.add_theme_font_size_override("font_size", 12)
		no_skills.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_skills_vbox.add_child(no_skills)
	else:
		for sid: String in skill_ids:
			var sdef: SkillDef = _registry.get_skill_def(sid) if _registry != null else null
			_skills_vbox.add_child(_make_skill_card(sid, sdef))


func _make_skill_card(skill_id: String, skill_def: SkillDef) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_inset_box(Color(0.08, 0.11, 0.18, 0.88), Color(0.79, 0.64, 0.29, 0.28), 1, 3, 10.0, 6.0))

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	var title_lbl: Label = Label.new()
	title_lbl.text = skill_def.name if skill_def != null and not skill_def.name.is_empty() else skill_id.capitalize()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	top_row.add_child(title_lbl)

	var trigger_str: String = skill_def.trigger if skill_def != null and not skill_def.trigger.is_empty() else "passive"
	top_row.add_child(_make_trigger_badge(trigger_str))

	var desc_lbl: Label = Label.new()
	desc_lbl.text = skill_def.description if skill_def != null and not skill_def.description.is_empty() else "No description available."
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	vbox.add_child(desc_lbl)

	return card


func _make_trigger_badge(trigger_id: String) -> PanelContainer:
	var badge: PanelContainer = PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var accent: Color = TacticalUiTheme.COLOR_ACCENT_GOLD
	match trigger_id.to_lower():
		"on_attack", "on_hit":
			accent = TacticalUiTheme.COLOR_ENEMY_CRIMSON
		"on_defend", "on_damaged":
			accent = TacticalUiTheme.COLOR_PLAYER_BLUE
		"on_forecast":
			accent = TacticalUiTheme.COLOR_ACCENT_GOLD
		"on_turn_start", "on_turn_end":
			accent = TacticalUiTheme.COLOR_ALLY_GREEN
		_:
			accent = Color("#b89be6")

	var bg: Color = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.92)
	badge.add_theme_stylebox_override("panel", _make_inset_box(bg, accent, 1, 3, 6.0, 1.0))

	var lbl: Label = Label.new()
	lbl.text = _format_trigger_label(trigger_id)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	badge.add_child(lbl)
	return badge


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

	var cdef: ClassDef = _registry.get_class_def(chosen_id) if _registry != null else null
	if cdef != null:
		var weapons_str: String = ", ".join(cdef.weapon_categories).capitalize() if not cdef.weapon_categories.is_empty() else "None"
		var current_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
		var preview_text: String = "Move: %s  •  Arms: %s  •  MOV %d" % [
			cdef.movement_type.capitalize(),
			weapons_str,
			cdef.get_base_stat("mov"),
		]
		var delta_str: String = _format_class_stat_deltas(current_def, cdef)
		if delta_str != "":
			preview_text += "  •  Changes: %s" % delta_str
		if is_current:
			preview_text += "  (Active class)"
		_set_class_preview_text(preview_text)
	else:
		_set_class_preview_text("")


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
		_status_effects_flow.add_child(_make_status_effect_badge(entry))


func _make_status_effect_badge(entry: Dictionary) -> PanelContainer:
	var status_id: String = String(entry.get("id", "")).strip_edges().to_lower()
	var accent: Color = (
		COLOR_TORCH_STATUS if status_id == "torch" else entry.get("color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	)
	var badge: PanelContainer = PanelContainer.new()
	var bg: Color = Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.22, 0.94)
	badge.add_theme_stylebox_override("panel", _make_inset_box(bg, accent, 1, 3, 7.0, 2.0))

	var lbl: Label = Label.new()
	lbl.text = BattleHud.format_status_full(entry)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	badge.add_child(lbl)
	return badge


func _make_tag_pill(tag_text: String) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _make_inset_box(Color(0.11, 0.14, 0.21, 0.9), Color(0.62, 0.56, 0.42, 0.55), 1, 3, 6.0, 1.0))
	var lbl: Label = Label.new()
	lbl.text = tag_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	pill.add_child(lbl)
	return pill


func _make_weapon_category_chip(category_id: String) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _make_inset_box(Color(0.1, 0.13, 0.19, 0.9), Color(0.79, 0.64, 0.29, 0.4), 1, 3, 5.0, 1.0))
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	chip.add_child(hbox)

	var icon_tex: Texture2D = IconLibrary.get_category_icon(category_id)
	if icon_tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(14.0, 14.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hbox.add_child(icon_rect)

	var lbl: Label = Label.new()
	lbl.text = category_id.capitalize()
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	hbox.add_child(lbl)
	return chip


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


func _make_bar_bg_style() -> StyleBoxFlat:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = COLOR_HP_BG
	bg.border_color = COLOR_HP_BORDER
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	return bg


func _get_hp_fill_color(ratio: float) -> Color:
	if ratio > 0.60:
		return COLOR_HP_HIGH
	if ratio > 0.30:
		return COLOR_HP_MID
	return COLOR_HP_LOW


func _make_hp_bar_fill_style(ratio: float) -> StyleBoxFlat:
	return _make_solid_bar_fill(_get_hp_fill_color(ratio))


func _make_solid_bar_fill(fill_color: Color) -> StyleBoxFlat:
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	return fill


func _get_faction_color(faction: String) -> Color:
	match faction.to_lower():
		"player":
			return TacticalUiTheme.COLOR_PLAYER_BLUE
		"ally":
			return TacticalUiTheme.COLOR_ALLY_GREEN
		"enemy":
			return TacticalUiTheme.COLOR_ENEMY_CRIMSON
		_:
			return TacticalUiTheme.COLOR_BORDER_GOLD


func _make_inset_box(
	bg_color: Color,
	border_color: Color,
	border_width: int = 1,
	corner_radius: int = 3,
	pad_x: float = 8.0,
	pad_y: float = -1.0
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(corner_radius)
	var py: float = pad_x if pad_y < 0.0 else pad_y
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = py
	box.content_margin_bottom = py
	return box


func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		container.remove_child(child)
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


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
