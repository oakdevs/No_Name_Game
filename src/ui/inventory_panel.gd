class_name InventoryPanel
extends UiScreen
## Tactical Equipment Slots, Inventory Bag, and Adjacent Ally Trade panel styled with TacticalUiTheme.
## Strictly read-only observer of UnitInstance / DataRegistry; emits intent signals only.

signal equip_weapon_requested(bag_index: int)
signal equip_gear_requested(slot_id: String, bag_index: int)
signal unequip_gear_requested(slot_id: String)
signal use_item_requested(bag_index: int)
signal trade_requested(partner_id: String, give_index: int, take_index: int)
signal closed()

const PANEL_MIN_WIDTH: float = 720.0
const PANEL_MAX_HEIGHT: float = 620.0
const COLOR_WARN_AMBER: Color = Color("#f5b841")
const COLOR_WARN_BG: Color = Color("#3a2b12")
const COLOR_FREE_BLUE: Color = Color("#7ec4ff")
const COLOR_HEAL_GREEN: Color = Color("#58c983")

var _ui_built: bool = false
var _unit: UnitInstance = null
var _registry: DataRegistry = null
var _adjacent_allies: Array[UnitInstance] = []
var _last_unit_id: String = ""
var _enter_tween: Tween = null
var _status_tween: Tween = null
var _view_tween: Tween = null
var _last_trade_status_text: String = ""
var _last_tab_mode: String = ""
var _last_show_trade: bool = false
var _default_focus_control: Control = null

# View mode state ("inventory" | "trade")
var _active_mode: String = "inventory"
var _selected_partner_id: String = ""
var _selected_give_index: int = -1
var _selected_take_index: int = -1

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _faction_bar: ColorRect = null
var _unit_name_label: Label = null
var _unit_meta_label: Label = null
var _load_pill: PanelContainer = null
var _unit_load_label: Label = null
var _unit_load_warn_label: Label = null
var _unit_hp_label: Label = null

var _mode_tabs_hbox: HBoxContainer = null
var _inventory_tab_btn: Button = null
var _trade_tab_btn: Button = null

# Inventory view controls
var _inventory_view: VBoxContainer = null
var _equip_vbox: VBoxContainer = null
var _bag_header_label: Label = null
var _bag_vbox: VBoxContainer = null

# Trade view controls
var _trade_view: VBoxContainer = null
var _trade_partners_hbox: HBoxContainer = null
var _trade_left_title: Label = null
var _trade_right_title: Label = null
var _trade_left_vbox: VBoxContainer = null
var _trade_right_vbox: VBoxContainer = null
var _trade_swap_btn: Button = null
var _trade_status_label: Label = null

# Footer controls
var _footer_hint_label: Label = null
var _input_config: InputConfig = null
var _input_device: String = InputRouter.DEVICE_KEYBOARD
var _close_btn: Button = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	_focus_default_control()
	_play_open_animation()


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_input_config = config
	_input_device = active_device if active_device != "" else InputRouter.DEVICE_KEYBOARD
	_ensure_ui_built()
	_refresh_control_hints()


func _refresh_control_hints() -> void:
	if _input_config == null:
		_input_config = InputConfig.new()
	var parts: PackedStringArray = PackedStringArray()
	if _input_device == InputRouter.DEVICE_MOUSE:
		parts.append("LMB Select")
		parts.append("RMB Close")
	else:
		if not _adjacent_allies.is_empty():
			parts.append("[%s/%s] Switch Tab" % [
				_input_config.format_action_hint("camera_rot_left", _input_device),
				_input_config.format_action_hint("camera_rot_right", _input_device),
			])
		parts.append("[%s] Confirm" % _input_config.format_action_hint("confirm", _input_device))
		parts.append("[%s] Close" % _input_config.format_action_hint("cancel", _input_device))
	_footer_hint_label.text = "  •  ".join(parts)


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


func on_pushed() -> void:
	_ensure_ui_built()
	UiScreen.bind_center_pivot(_panel)
	_focus_default_control()
	_play_open_animation()


func on_revealed() -> void:
	_focus_default_control()


func configure(
	unit: UnitInstance,
	registry: DataRegistry,
	adjacent_allies: Array[UnitInstance] = []
) -> void:
	_ensure_ui_built()

	var same_unit: bool = (unit != null and unit.unit_id == _last_unit_id and _last_unit_id != "")
	_unit = unit
	_registry = registry
	_last_unit_id = unit.unit_id if unit != null else ""

	_adjacent_allies.clear()
	for ally: UnitInstance in adjacent_allies:
		if ally != null and ally.alive and (unit == null or ally.unit_id != unit.unit_id):
			_adjacent_allies.append(ally)

	_selected_give_index = -1
	_selected_take_index = -1

	if _adjacent_allies.is_empty():
		_active_mode = "inventory"
		_selected_partner_id = ""
	else:
		if not same_unit:
			_active_mode = "inventory"
		if _find_partner_by_id(_selected_partner_id) == null:
			_selected_partner_id = _adjacent_allies[0].unit_id

	_refresh_all()
	_focus_default_control()


func configure_trade(
	unit: UnitInstance,
	partner: UnitInstance,
	registry: DataRegistry,
	all_allies: Array[UnitInstance] = []
) -> void:
	_ensure_ui_built()

	_unit = unit
	_registry = registry
	_last_unit_id = unit.unit_id if unit != null else ""

	_adjacent_allies.clear()
	if not all_allies.is_empty():
		for ally: UnitInstance in all_allies:
			if ally != null and ally.alive and (unit == null or ally.unit_id != unit.unit_id):
				_adjacent_allies.append(ally)
	if partner != null and partner.alive and (unit == null or partner.unit_id != unit.unit_id):
		if _find_partner_by_id(partner.unit_id) == null:
			_adjacent_allies.append(partner)
		_selected_partner_id = partner.unit_id
		_active_mode = "trade"
	elif not _adjacent_allies.is_empty():
		_selected_partner_id = _adjacent_allies[0].unit_id
		_active_mode = "trade"
	else:
		_selected_partner_id = ""
		_active_mode = "inventory"

	_selected_give_index = -1
	_selected_take_index = -1

	_refresh_all()
	_focus_default_control()


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"cancel":
			closed.emit()
			return true
		"camera_rot_left", "camera_rot_right":
			if not _adjacent_allies.is_empty():
				_active_mode = "trade" if _active_mode == "inventory" else "inventory"
				_selected_give_index = -1
				_selected_take_index = -1
				_refresh_all()
				_focus_default_control()
			return true
		"move_up", "move_left":
			_cycle_focusable_button(-1)
			return true
		"move_down", "move_right":
			_cycle_focusable_button(1)
			return true
		"confirm":
			var owner_ctrl: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
			if owner_ctrl is Button and not (owner_ctrl as Button).disabled and is_ancestor_of(owner_ctrl):
				(owner_ctrl as Button).pressed.emit()
				return true
			return false
		_:
			return false


func _cycle_focusable_button(step: int) -> void:
	var buttons: Array[Button] = []
	_collect_focusable_buttons(self, buttons)
	if buttons.is_empty():
		return
	var vp: Viewport = get_viewport()
	var current: Control = vp.gui_get_focus_owner() if vp != null else null
	var idx: int = buttons.find(current as Button) if current is Button else -1
	if idx < 0:
		buttons[0].grab_focus()
		return
	var next_idx: int = posmod(idx + step, buttons.size())
	buttons[next_idx].grab_focus()


func _collect_focusable_buttons(node: Node, out_list: Array[Button]) -> void:
	if node == null:
		return
	if node is Control and not (node as Control).visible:
		return
	if node is Button:
		var btn: Button = node as Button
		if not btn.disabled and btn.focus_mode != Control.FOCUS_NONE:
			out_list.append(btn)
	for child: Node in node.get_children():
		_collect_focusable_buttons(child, out_list)


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	theme = TacticalUiTheme.build_theme()

	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.03, 0.04, 0.07, 0.48)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_MIN_WIDTH, 440.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	center.add_child(_panel)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_top", 8)
	root_margin.add_theme_constant_override("margin_bottom", 8)
	_panel.add_child(root_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	root_margin.add_child(root_vbox)

	# --- Unit Header ---
	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header_hbox)

	_faction_bar = ColorRect.new()
	_faction_bar.custom_minimum_size = Vector2(5.0, 44.0)
	_faction_bar.color = TacticalUiTheme.COLOR_PLAYER_BLUE
	header_hbox.add_child(_faction_bar)

	var header_info_vbox: VBoxContainer = VBoxContainer.new()
	header_info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_info_vbox.add_theme_constant_override("separation", 2)
	header_hbox.add_child(header_info_vbox)

	_unit_name_label = Label.new()
	_unit_name_label.text = "INVENTORY"
	_unit_name_label.add_theme_font_size_override("font_size", 19)
	_unit_name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	header_info_vbox.add_child(_unit_name_label)

	_unit_meta_label = Label.new()
	_unit_meta_label.text = ""
	_unit_meta_label.add_theme_font_size_override("font_size", 12)
	_unit_meta_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	header_info_vbox.add_child(_unit_meta_label)

	# Carry Load Pill right beside HP Pill
	_load_pill = PanelContainer.new()
	_load_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_load_pill.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_BORDER_BRONZE))
	header_hbox.add_child(_load_pill)

	var load_vbox: VBoxContainer = VBoxContainer.new()
	load_vbox.add_theme_constant_override("separation", 1)
	_load_pill.add_child(load_vbox)

	_unit_load_label = Label.new()
	_unit_load_label.text = "Load 0 / 0"
	_unit_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unit_load_label.add_theme_font_size_override("font_size", 13)
	_unit_load_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	load_vbox.add_child(_unit_load_label)

	_unit_load_warn_label = Label.new()
	_unit_load_warn_label.text = ""
	_unit_load_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unit_load_warn_label.visible = false
	_unit_load_warn_label.add_theme_font_size_override("font_size", 10)
	_unit_load_warn_label.add_theme_color_override("font_color", COLOR_WARN_AMBER)
	load_vbox.add_child(_unit_load_warn_label)

	var hp_pill: PanelContainer = PanelContainer.new()
	hp_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_pill.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_BORDER_GOLD))
	header_hbox.add_child(hp_pill)

	var hp_hbox: HBoxContainer = HBoxContainer.new()
	hp_hbox.add_theme_constant_override("separation", 6)
	hp_pill.add_child(hp_hbox)

	var heart_icon: TextureRect = _create_icon_rect(18.0)
	heart_icon.texture = IconLibrary.get_badge_icon("hp_heart")
	hp_hbox.add_child(heart_icon)

	_unit_hp_label = Label.new()
	_unit_hp_label.text = "HP 0/0"
	_unit_hp_label.add_theme_font_size_override("font_size", 14)
	_unit_hp_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	hp_hbox.add_child(_unit_hp_label)

	# --- Optional Mode Tabs (Inventory vs Trade) ---
	_mode_tabs_hbox = HBoxContainer.new()
	_mode_tabs_hbox.add_theme_constant_override("separation", 8)
	_mode_tabs_hbox.visible = false
	root_vbox.add_child(_mode_tabs_hbox)

	_inventory_tab_btn = Button.new()
	_inventory_tab_btn.text = "Equipment & Bag"
	_inventory_tab_btn.custom_minimum_size = Vector2(180.0, 34.0)
	_inventory_tab_btn.add_theme_font_size_override("font_size", 14)
	_inventory_tab_btn.pressed.connect(_on_inventory_tab_pressed)
	_mode_tabs_hbox.add_child(_inventory_tab_btn)

	_trade_tab_btn = Button.new()
	_trade_tab_btn.text = "Trade with Ally"
	_trade_tab_btn.custom_minimum_size = Vector2(180.0, 34.0)
	_trade_tab_btn.add_theme_font_size_override("font_size", 14)
	_trade_tab_btn.pressed.connect(_on_trade_tab_pressed)
	_mode_tabs_hbox.add_child(_trade_tab_btn)

	root_vbox.add_child(HSeparator.new())

	# --- INVENTORY VIEW (Equipment Slots + Bag) ---
	_inventory_view = VBoxContainer.new()
	_inventory_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inventory_view.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_inventory_view)

	# Section 1: Equipment Slots
	var equip_hdr_row: HBoxContainer = HBoxContainer.new()
	equip_hdr_row.add_theme_constant_override("separation", 8)
	_inventory_view.add_child(equip_hdr_row)

	var equip_title: Label = Label.new()
	equip_title.text = "EQUIPMENT SLOTS"
	equip_title.add_theme_font_size_override("font_size", 14)
	equip_title.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	equip_hdr_row.add_child(equip_title)

	var equip_rule_lbl: Label = Label.new()
	equip_rule_lbl.text = "Weapon swap: Free  •  Unequip gear: Ends turn"
	equip_rule_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_rule_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	equip_rule_lbl.add_theme_font_size_override("font_size", 11)
	equip_rule_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	equip_hdr_row.add_child(equip_rule_lbl)

	_equip_vbox = VBoxContainer.new()
	_equip_vbox.add_theme_constant_override("separation", 6)
	_inventory_view.add_child(_equip_vbox)

	_inventory_view.add_child(HSeparator.new())

	# Section 2: Inventory Bag
	var bag_hdr_row: HBoxContainer = HBoxContainer.new()
	bag_hdr_row.add_theme_constant_override("separation", 8)
	_inventory_view.add_child(bag_hdr_row)

	_bag_header_label = Label.new()
	_bag_header_label.text = "INVENTORY BAG  (0 / 6)"
	_bag_header_label.add_theme_font_size_override("font_size", 14)
	_bag_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	bag_hdr_row.add_child(_bag_header_label)

	var bag_rule_lbl: Label = Label.new()
	bag_rule_lbl.text = "Backup gear, consumables & tradeables"
	bag_rule_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_rule_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bag_rule_lbl.add_theme_font_size_override("font_size", 11)
	bag_rule_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	bag_hdr_row.add_child(bag_rule_lbl)

	var bag_scroll: ScrollContainer = ScrollContainer.new()
	bag_scroll.custom_minimum_size = Vector2(0.0, 210.0)
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag_scroll.follow_focus = true
	_inventory_view.add_child(bag_scroll)

	_bag_vbox = VBoxContainer.new()
	_bag_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_vbox.add_theme_constant_override("separation", 6)
	bag_scroll.add_child(_bag_vbox)

	# --- TRADE VIEW ---
	_trade_view = VBoxContainer.new()
	_trade_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_trade_view.add_theme_constant_override("separation", 8)
	_trade_view.visible = false
	root_vbox.add_child(_trade_view)

	_trade_partners_hbox = HBoxContainer.new()
	_trade_partners_hbox.add_theme_constant_override("separation", 6)
	_trade_view.add_child(_trade_partners_hbox)

	var trade_note: Label = Label.new()
	trade_note.text = "Bag-to-bag transfer with adjacent ally."
	trade_note.add_theme_font_size_override("font_size", 12)
	trade_note.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_trade_view.add_child(trade_note)

	var trade_cols: HBoxContainer = HBoxContainer.new()
	trade_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trade_cols.add_theme_constant_override("separation", 10)
	_trade_view.add_child(trade_cols)

	# Left Bag (Active Unit)
	var left_col: PanelContainer = PanelContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_PLAYER_BLUE))
	trade_cols.add_child(left_col)

	var left_col_vbox: VBoxContainer = VBoxContainer.new()
	left_col_vbox.add_theme_constant_override("separation", 6)
	left_col.add_child(left_col_vbox)

	_trade_left_title = Label.new()
	_trade_left_title.text = "Unit Bag"
	_trade_left_title.add_theme_font_size_override("font_size", 14)
	_trade_left_title.add_theme_color_override("font_color", TacticalUiTheme.COLOR_PLAYER_BLUE)
	left_col_vbox.add_child(_trade_left_title)

	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(0.0, 230.0)
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.follow_focus = true
	left_col_vbox.add_child(left_scroll)

	_trade_left_vbox = VBoxContainer.new()
	_trade_left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_left_vbox.add_theme_constant_override("separation", 5)
	left_scroll.add_child(_trade_left_vbox)

	# Right Bag (Partner)
	var right_col: PanelContainer = PanelContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_ALLY_GREEN))
	trade_cols.add_child(right_col)

	var right_col_vbox: VBoxContainer = VBoxContainer.new()
	right_col_vbox.add_theme_constant_override("separation", 6)
	right_col.add_child(right_col_vbox)

	_trade_right_title = Label.new()
	_trade_right_title.text = "Partner Bag"
	_trade_right_title.add_theme_font_size_override("font_size", 14)
	_trade_right_title.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ALLY_GREEN)
	right_col_vbox.add_child(_trade_right_title)

	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.custom_minimum_size = Vector2(0.0, 230.0)
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.follow_focus = true
	right_col_vbox.add_child(right_scroll)

	_trade_right_vbox = VBoxContainer.new()
	_trade_right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_right_vbox.add_theme_constant_override("separation", 5)
	right_scroll.add_child(_trade_right_vbox)

	var swap_bar: HBoxContainer = HBoxContainer.new()
	swap_bar.add_theme_constant_override("separation", 10)
	_trade_view.add_child(swap_bar)

	_trade_status_label = Label.new()
	_trade_status_label.text = "Give / Take, or Mark one each to Swap."
	_trade_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_status_label.add_theme_font_size_override("font_size", 12)
	_trade_status_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	swap_bar.add_child(_trade_status_label)

	_trade_swap_btn = Button.new()
	_trade_swap_btn.text = "Swap Selected"
	_trade_swap_btn.custom_minimum_size = Vector2(150.0, 34.0)
	_trade_swap_btn.disabled = true
	_trade_swap_btn.add_theme_font_size_override("font_size", 13)
	_trade_swap_btn.pressed.connect(_on_trade_swap_pressed)
	swap_bar.add_child(_trade_swap_btn)

	root_vbox.add_child(HSeparator.new())

	# --- Footer ---
	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(footer_hbox)

	_footer_hint_label = Label.new()
	_refresh_control_hints()
	_footer_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_hint_label.add_theme_font_size_override("font_size", 12)
	_footer_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	footer_hbox.add_child(_footer_hint_label)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.custom_minimum_size = Vector2(120.0, 36.0)
	_close_btn.add_theme_font_size_override("font_size", 15)
	_close_btn.pressed.connect(_on_close_pressed)
	footer_hbox.add_child(_close_btn)
	UiScreen.wire_press_feedback(_close_btn)
	UiScreen.wire_press_feedback(_trade_swap_btn)
	UiScreen.wire_press_feedback(_inventory_tab_btn)
	UiScreen.wire_press_feedback(_trade_tab_btn)


func _refresh_all() -> void:
	if not _ui_built:
		return

	if _unit == null:
		_unit_name_label.text = "No Unit Selected"
		_unit_meta_label.text = ""
		_unit_load_label.text = "Load -- / --"
		_unit_load_warn_label.visible = false
		_unit_hp_label.text = "HP --/--"
		_mode_tabs_hbox.visible = false
		_inventory_view.visible = true
		_trade_view.visible = false
		_inventory_view.modulate = Color.WHITE
		_trade_view.modulate = Color.WHITE
		_last_tab_mode = ""
		_last_show_trade = false
		_clear_children(_equip_vbox)
		_clear_children(_bag_vbox)
		return

	var ruleset: RulesetDef = _get_ruleset()
	var class_def: ClassDef = _registry.get_class_def(_unit.active_class_id) if _registry != null else null
	var class_name_str: String = class_def.name if class_def != null else _unit.active_class_id.capitalize()
	var max_hp: int = _unit.get_max_hp(_registry) if _registry != null else maxi(1, _unit.hp)

	_faction_bar.color = _get_faction_color(_unit.faction)
	_unit_name_label.text = _unit.display_name if _unit.display_name != "" else _unit.unit_id

	var wield_list: String = _format_allowed_weapons(class_def)
	_unit_meta_label.text = "%s  •  Wields: %s" % [class_name_str, wield_list]
	_unit_hp_label.text = "HP %d / %d" % [_unit.hp, max_hp]
	_refresh_load_pill()

	# Mode tabs visibility
	var has_trade_partners: bool = not _adjacent_allies.is_empty()
	_mode_tabs_hbox.visible = has_trade_partners
	var mode_changed: bool = has_trade_partners and _active_mode != _last_tab_mode
	if has_trade_partners:
		var ally_word: String = "Ally" if _adjacent_allies.size() == 1 else "Allies"
		_trade_tab_btn.text = "Trade (%d %s)" % [_adjacent_allies.size(), ally_word]
		_apply_tab_highlight(_inventory_tab_btn, _active_mode == "inventory", mode_changed and _active_mode == "inventory")
		_apply_tab_highlight(_trade_tab_btn, _active_mode == "trade", mode_changed and _active_mode == "trade")
		_last_tab_mode = _active_mode
	else:
		_last_tab_mode = ""

	var show_trade: bool = has_trade_partners and _active_mode == "trade"
	var view_changed: bool = show_trade != _last_show_trade
	_inventory_view.visible = not show_trade
	_trade_view.visible = show_trade
	_last_show_trade = show_trade
	if view_changed:
		_animate_view_switch(_trade_view if show_trade else _inventory_view)

	_rebuild_equipment_slots(ruleset)
	_rebuild_bag_rows(ruleset, class_def)
	if show_trade:
		_rebuild_trade_view(ruleset)

	_refresh_control_hints()


func _rebuild_equipment_slots(ruleset: RulesetDef) -> void:
	_clear_children(_equip_vbox)

	var slot_ids: Array[String] = _get_ordered_slots(ruleset)
	var bag_cap: int = ruleset.bag_capacity
	var bag_full: bool = _unit.bag.size() >= bag_cap

	for slot_id: String in slot_ids:
		var item_inst: ItemInstance = _unit.get_equipped(slot_id)
		var item_def: ItemDef = _registry.get_item_def(item_inst.item_id) if (item_inst != null and _registry != null) else null
		var slot_rule: Dictionary = ruleset.get_slot_rule(slot_id)
		var unequip_ends_turn: bool = bool(slot_rule.get("unequip_ends_turn", false))

		var border_col: Color = TacticalUiTheme.COLOR_PLAYER_BLUE if slot_id == "weapon" else TacticalUiTheme.COLOR_BORDER_GOLD
		var row_card: PanelContainer = PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", _make_subcard_style(border_col))
		_equip_vbox.add_child(row_card)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row_card.add_child(hbox)

		# Slot Badge
		var slot_badge: PanelContainer = PanelContainer.new()
		slot_badge.custom_minimum_size = Vector2(96.0, 26.0)
		slot_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var badge_bg: Color = Color(border_col.r * 0.25, border_col.g * 0.25, border_col.b * 0.25, 0.92)
		slot_badge.add_theme_stylebox_override("panel", _make_pill_style(border_col, badge_bg))
		hbox.add_child(slot_badge)

		var slot_lbl: Label = Label.new()
		slot_lbl.text = slot_id.to_upper()
		slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_lbl.add_theme_font_size_override("font_size", 11)
		slot_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
		slot_badge.add_child(slot_lbl)

		# Item Icon
		var icon_rect: TextureRect = _create_icon_rect(30.0)
		if item_def != null:
			icon_rect.texture = IconLibrary.get_item_icon(item_def)
			icon_rect.modulate = Color.WHITE
		else:
			icon_rect.texture = IconLibrary.get_category_icon("accessory" if slot_id == "accessory" else "sword")
			icon_rect.modulate = Color(1.0, 1.0, 1.0, 0.28)
		hbox.add_child(icon_rect)

		# Item Info
		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(info_vbox)

		var name_lbl: Label = Label.new()
		name_lbl.add_theme_font_size_override("font_size", 15)
		info_vbox.add_child(name_lbl)

		var detail_lbl: Label = Label.new()
		detail_lbl.add_theme_font_size_override("font_size", 12)
		detail_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		info_vbox.add_child(detail_lbl)

		if item_inst == null or item_def == null:
			name_lbl.text = "— Empty —"
			name_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
			detail_lbl.text = "No %s equipped" % slot_id
		else:
			name_lbl.text = item_def.name
			name_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
			detail_lbl.text = _format_item_summary(item_inst, item_def)

		# Action Control on Right
		if item_inst != null and item_def != null:
			if slot_id == "weapon" and not unequip_ends_turn:
				var note_lbl: Label = Label.new()
				note_lbl.text = "Active Weapon"
				note_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				note_lbl.add_theme_font_size_override("font_size", 12)
				note_lbl.add_theme_color_override("font_color", COLOR_FREE_BLUE)
				note_lbl.tooltip_text = "Swap with any usable weapon in your Bag for free. Auto-replaces on break."
				hbox.add_child(note_lbl)
			else:
				var unequip_btn: Button = Button.new()
				unequip_btn.custom_minimum_size = Vector2(215.0, 32.0)
				unequip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				unequip_btn.add_theme_font_size_override("font_size", 13)
				if unequip_ends_turn:
					unequip_btn.text = "Unequip → Bag (Ends Turn)"
					_apply_warning_button_style(unequip_btn)
				else:
					unequip_btn.text = "Unequip → Bag"

				if bag_full:
					unequip_btn.disabled = true
					unequip_btn.tooltip_text = "Inventory bag is full (%d/%d)." % [_unit.bag.size(), bag_cap]
				elif unequip_ends_turn:
					unequip_btn.tooltip_text = "Moves %s into tradeable Bag and immediately ends %s's turn." % [
						item_def.name, _unit.display_name
					]
				else:
					unequip_btn.tooltip_text = "Moves %s into your Inventory Bag." % item_def.name

				unequip_btn.pressed.connect(_on_unequip_gear_pressed.bind(slot_id))
				hbox.add_child(unequip_btn)
				UiScreen.wire_press_feedback(unequip_btn)


func _rebuild_bag_rows(ruleset: RulesetDef, class_def: ClassDef) -> void:
	_clear_children(_bag_vbox)

	var bag_cap: int = ruleset.bag_capacity
	var bag_count: int = _unit.bag.size()
	_bag_header_label.text = "INVENTORY BAG  (%d / %d)" % [bag_count, bag_cap]
	if bag_count >= bag_cap:
		_bag_header_label.add_theme_color_override("font_color", COLOR_WARN_AMBER)
	else:
		_bag_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)

	if bag_count == 0:
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Inventory bag is empty."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_bag_vbox.add_child(empty_lbl)
		return

	var max_hp: int = _unit.get_max_hp(_registry) if _registry != null else maxi(1, _unit.hp)

	for bag_idx: int in range(bag_count):
		var item_inst: ItemInstance = _unit.bag[bag_idx]
		if item_inst == null:
			continue
		var item_def: ItemDef = _registry.get_item_def(item_inst.item_id) if _registry != null else null

		var row_card: PanelContainer = PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_BORDER_BRONZE))
		_bag_vbox.add_child(row_card)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row_card.add_child(hbox)

		var icon_rect: TextureRect = _create_icon_rect(28.0)
		icon_rect.texture = IconLibrary.get_item_icon(item_def) if item_def != null else null
		hbox.add_child(icon_rect)

		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 1)
		hbox.add_child(info_vbox)

		var name_lbl: Label = Label.new()
		name_lbl.text = item_def.name if item_def != null else item_inst.item_id
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override(
			"font_color",
			TacticalUiTheme.COLOR_TEXT_MUTED if item_inst.is_broken() else TacticalUiTheme.COLOR_TEXT_BRIGHT
		)
		info_vbox.add_child(name_lbl)

		var detail_lbl: Label = Label.new()
		detail_lbl.text = _format_item_summary(item_inst, item_def) if item_def != null else ""
		detail_lbl.add_theme_font_size_override("font_size", 12)
		detail_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		info_vbox.add_child(detail_lbl)

		if item_def == null:
			continue

		if item_def.is_weapon():
			_add_bag_weapon_controls(hbox, bag_idx, item_inst, item_def, ruleset, class_def)
		elif item_def.is_consumable():
			_add_bag_consumable_controls(hbox, bag_idx, item_inst, item_def, max_hp)
		else:
			_add_bag_gear_controls(hbox, bag_idx, item_inst, item_def, ruleset)


func _add_bag_weapon_controls(
	row: HBoxContainer,
	bag_idx: int,
	item_inst: ItemInstance,
	item_def: ItemDef,
	ruleset: RulesetDef,
	class_def: ClassDef
) -> void:
	var can_wield: bool = (not item_inst.is_broken()) and _unit.can_equip_item(item_def, "weapon", _registry)
	var weapon_rule: Dictionary = ruleset.get_slot_rule("weapon")
	var equip_ends_turn: bool = bool(weapon_rule.get("equip_ends_turn", false))

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(180.0, 32.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 13)

	if item_inst.is_broken():
		btn.text = "Broken"
		btn.disabled = true
		btn.tooltip_text = "Weapon has 0 uses remaining."
	elif not can_wield:
		var cat_name: String = item_def.weapon_category.capitalize() if item_def.weapon_category != "" else "Weapon"
		btn.text = "Class Cannot Wield"
		btn.disabled = true
		var allowed: String = _format_allowed_weapons(class_def)
		btn.tooltip_text = "%s cannot wield %s weapons (Allowed: %s)." % [
			class_def.name if class_def != null else _unit.active_class_id,
			cat_name,
			allowed
		]
	else:
		if equip_ends_turn:
			btn.text = "Equip (Ends Turn)"
			_apply_warning_button_style(btn)
		else:
			btn.text = "Equip (Free)"
			btn.add_theme_color_override("font_color", COLOR_FREE_BLUE)
		btn.tooltip_text = "Swap %s into Weapon slot." % item_def.name
		btn.pressed.connect(_on_equip_weapon_pressed.bind(bag_idx))

	row.add_child(btn)
	UiScreen.wire_press_feedback(btn)


func _add_bag_gear_controls(
	row: HBoxContainer,
	bag_idx: int,
	item_inst: ItemInstance,
	item_def: ItemDef,
	ruleset: RulesetDef
) -> void:
	var target_slot: String = _find_compatible_gear_slot(item_def, ruleset)
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(180.0, 32.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 13)

	if item_inst.is_broken():
		btn.text = "Broken"
		btn.disabled = true
	elif target_slot == "":
		btn.text = "Cannot Equip"
		btn.disabled = true
		btn.tooltip_text = "No compatible equipment slot for item type '%s'." % item_def.item_type
	else:
		var slot_rule: Dictionary = ruleset.get_slot_rule(target_slot)
		var equip_ends_turn: bool = bool(slot_rule.get("equip_ends_turn", false))
		if equip_ends_turn:
			btn.text = "Equip (Ends Turn)"
			_apply_warning_button_style(btn)
		else:
			btn.text = "Equip"
			btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
		btn.tooltip_text = "Equip %s into %s slot." % [item_def.name, target_slot.capitalize()]
		btn.pressed.connect(_on_equip_gear_pressed.bind(target_slot, bag_idx))

	row.add_child(btn)
	UiScreen.wire_press_feedback(btn)


func _add_bag_consumable_controls(
	row: HBoxContainer,
	bag_idx: int,
	item_inst: ItemInstance,
	item_def: ItemDef,
	max_hp: int
) -> void:
	var effect_type: String = String(item_def.effect.get("type", ""))
	var heal_amount: int = int(item_def.effect.get("amount", 0))
	var is_heal: bool = (effect_type == "heal_hp")
	var effect_text: String = _describe_consumable_effect(item_def)
	var at_full_hp: bool = is_heal and (_unit.hp >= max_hp)

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(180.0, 32.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 13)

	if item_inst.is_broken():
		btn.text = "Empty"
		btn.disabled = true
	elif is_heal and at_full_hp:
		btn.text = "Use (Full HP)"
		btn.disabled = true
		btn.tooltip_text = "%s is already at full HP (%d/%d)." % [_unit.display_name, _unit.hp, max_hp]
	elif effect_type == "cure_status" and not _has_curable_status(item_def):
		btn.text = "Use (No Ailment)"
		btn.disabled = true
		btn.tooltip_text = "%s has nothing this item can cure." % _unit.display_name
	elif not _is_usable_effect(item_def, heal_amount):
		btn.text = "Cannot Use"
		btn.disabled = true
		btn.tooltip_text = "This item has no usable effect."
	else:
		btn.text = "Use (Ends Turn)"
		_apply_warning_button_style(btn)
		btn.tooltip_text = "%s. Ends %s's turn." % [effect_text, _unit.display_name]
		btn.pressed.connect(_on_use_item_pressed.bind(bag_idx))

	row.add_child(btn)
	UiScreen.wire_press_feedback(btn)


## Mirrors the effect rules in BattleState._validate_use_item().
func _is_usable_effect(item_def: ItemDef, heal_amount: int) -> bool:
	match String(item_def.effect.get("type", "")):
		"heal_hp":
			return heal_amount > 0
		"cure_status":
			return true
		"apply_status":
			var status: Dictionary = _get_effect_status(item_def)
			return String(status.get("id", "")) != "" and int(status.get("turns", 0)) > 0
	return false


func _get_effect_status(item_def: ItemDef) -> Dictionary:
	var raw_status: Variant = item_def.effect.get("status", {})
	return raw_status as Dictionary if raw_status is Dictionary else {}


func _get_curable_statuses(item_def: ItemDef) -> Array[String]:
	var curable: Array[String] = []
	var raw_statuses: Variant = item_def.effect.get("statuses", [])
	if raw_statuses is Array or raw_statuses is PackedStringArray:
		for raw_status: Variant in raw_statuses:
			var status_id: String = String(raw_status).strip_edges()
			if status_id != "" and not curable.has(status_id):
				curable.append(status_id)
	if curable.is_empty():
		curable.append("poison")
		curable.append("slow")
	return curable


func _has_curable_status(item_def: ItemDef) -> bool:
	for status_id: String in _get_curable_statuses(item_def):
		if _unit.has_status(status_id):
			return true
	return false


func _describe_consumable_effect(item_def: ItemDef) -> String:
	match String(item_def.effect.get("type", "")):
		"heal_hp":
			return "Heal +%d HP" % int(item_def.effect.get("amount", 0))
		"cure_status":
			var names: PackedStringArray = PackedStringArray()
			for status_id: String in _get_curable_statuses(item_def):
				names.append(status_id.capitalize())
			return "Cures %s" % ", ".join(names)
		"apply_status":
			var status: Dictionary = _get_effect_status(item_def)
			var status_id: String = String(status.get("id", ""))
			var turns: int = int(status.get("turns", 0))
			var potency: int = int(status.get("potency", 0))
			var turn_text: String = "for %d turn%s" % [turns, "" if turns == 1 else "s"]
			match status_id:
				"guard_up":
					return "DEF/RES +%d %s" % [potency if potency > 0 else 3, turn_text]
				"power_up":
					return "STR/MAG +%d %s" % [potency if potency > 0 else 3, turn_text]
				"torch":
					return "Sight +%d %s" % [potency if potency > 0 else 3, turn_text]
				"regen":
					return "Regain %d HP per turn %s" % [potency if potency > 0 else 5, turn_text]
				"":
					return "Consumable"
			return "%s %s" % [status_id.capitalize(), turn_text]
	return "Consumable"


func _rebuild_trade_view(ruleset: RulesetDef) -> void:
	_clear_children(_trade_partners_hbox)
	_clear_children(_trade_left_vbox)
	_clear_children(_trade_right_vbox)

	var partner: UnitInstance = _find_partner_by_id(_selected_partner_id)
	if partner == null and not _adjacent_allies.is_empty():
		partner = _adjacent_allies[0]
		_selected_partner_id = partner.unit_id

	# Partner selector buttons
	var partner_lbl: Label = Label.new()
	partner_lbl.text = "Partner:"
	partner_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	partner_lbl.add_theme_font_size_override("font_size", 13)
	partner_lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_trade_partners_hbox.add_child(partner_lbl)

	for ally: UnitInstance in _adjacent_allies:
		var pbtn: Button = Button.new()
		pbtn.text = ally.display_name if ally.display_name != "" else ally.unit_id
		pbtn.custom_minimum_size = Vector2(110.0, 30.0)
		pbtn.add_theme_font_size_override("font_size", 13)
		_apply_tab_highlight(pbtn, partner != null and ally.unit_id == partner.unit_id)
		pbtn.pressed.connect(_on_trade_partner_selected.bind(ally.unit_id))
		_trade_partners_hbox.add_child(pbtn)
		UiScreen.wire_press_feedback(pbtn)

	if partner == null:
		_trade_left_title.text = "Unit Bag"
		_trade_right_title.text = "No Adjacent Ally"
		_trade_swap_btn.disabled = true
		return

	var cap: int = ruleset.bag_capacity
	_trade_left_title.text = "%s's Bag  (%d / %d)" % [_unit.display_name, _unit.bag.size(), cap]
	_trade_right_title.text = "%s's Bag  (%d / %d)" % [partner.display_name, partner.bag.size(), cap]

	var partner_bag_full: bool = partner.bag.size() >= cap
	var unit_bag_full: bool = _unit.bag.size() >= cap

	# Active unit's bag rows (left)
	if _unit.bag.is_empty():
		var empty_l: Label = Label.new()
		empty_l.text = "Empty bag"
		empty_l.add_theme_font_size_override("font_size", 12)
		empty_l.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_trade_left_vbox.add_child(empty_l)
	else:
		for i: int in range(_unit.bag.size()):
			var inst: ItemInstance = _unit.bag[i]
			if inst == null:
				continue
			var def: ItemDef = _registry.get_item_def(inst.item_id) if _registry != null else null
			var row: HBoxContainer = _create_trade_item_row(
				inst,
				def,
				true,
				i == _selected_give_index,
				not partner_bag_full,
				partner.unit_id,
				i
			)
			_trade_left_vbox.add_child(row)
			if i == _selected_give_index:
				_animate_marked_row(row)

	# Partner's bag rows (right)
	if partner.bag.is_empty():
		var empty_r: Label = Label.new()
		empty_r.text = "Empty bag"
		empty_r.add_theme_font_size_override("font_size", 12)
		empty_r.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
		_trade_right_vbox.add_child(empty_r)
	else:
		for j: int in range(partner.bag.size()):
			var p_inst: ItemInstance = partner.bag[j]
			if p_inst == null:
				continue
			var p_def: ItemDef = _registry.get_item_def(p_inst.item_id) if _registry != null else null
			var p_row: HBoxContainer = _create_trade_item_row(
				p_inst,
				p_def,
				false,
				j == _selected_take_index,
				not unit_bag_full,
				partner.unit_id,
				j
			)
			_trade_right_vbox.add_child(p_row)
			if j == _selected_take_index:
				_animate_marked_row(p_row)

	var can_swap: bool = (
		_selected_give_index >= 0
		and _selected_give_index < _unit.bag.size()
		and _selected_take_index >= 0
		and _selected_take_index < partner.bag.size()
	)
	_trade_swap_btn.disabled = not can_swap
	if can_swap:
		_set_trade_status("Ready to swap marked items.", TacticalUiTheme.COLOR_ACCENT_GOLD)
	else:
		_set_trade_status("Give / Take, or Mark one each to Swap.", TacticalUiTheme.COLOR_TEXT_MUTED)


func _create_trade_item_row(
	item_inst: ItemInstance,
	item_def: ItemDef,
	is_actor_side: bool,
	is_marked: bool,
	can_transfer_one_way: bool,
	partner_id: String,
	bag_index: int
) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var icon_rect: TextureRect = _create_icon_rect(22.0)
	icon_rect.texture = IconLibrary.get_item_icon(item_def) if item_def != null else null
	row.add_child(icon_rect)

	var name_lbl: Label = Label.new()
	var uses_txt: String = _format_short_uses(item_inst, item_def)
	var base_name: String = item_def.name if item_def != null else item_inst.item_id
	name_lbl.text = "%s %s" % [base_name, uses_txt] if uses_txt != "" else base_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override(
		"font_color",
		TacticalUiTheme.COLOR_ACCENT_GOLD if is_marked else TacticalUiTheme.COLOR_TEXT_IVORY
	)
	row.add_child(name_lbl)

	var mark_btn: Button = Button.new()
	mark_btn.name = "MarkButton"
	mark_btn.text = "✓" if is_marked else "Mark"
	mark_btn.custom_minimum_size = Vector2(54.0, 26.0)
	mark_btn.add_theme_font_size_override("font_size", 11)
	mark_btn.tooltip_text = "Mark for 1-for-1 Swap"
	if is_actor_side:
		mark_btn.pressed.connect(_on_mark_give_pressed.bind(bag_index))
	else:
		mark_btn.pressed.connect(_on_mark_take_pressed.bind(bag_index))
	row.add_child(mark_btn)
	UiScreen.wire_press_feedback(mark_btn)

	var xfer_btn: Button = Button.new()
	xfer_btn.text = "Give →" if is_actor_side else "← Take"
	xfer_btn.custom_minimum_size = Vector2(72.0, 26.0)
	xfer_btn.disabled = not can_transfer_one_way
	xfer_btn.add_theme_font_size_override("font_size", 11)
	if not can_transfer_one_way:
		xfer_btn.tooltip_text = "Destination bag is full (use Mark + Swap instead)."
	if is_actor_side:
		xfer_btn.pressed.connect(_on_trade_give_pressed.bind(partner_id, bag_index))
	else:
		xfer_btn.pressed.connect(_on_trade_take_pressed.bind(partner_id, bag_index))
	row.add_child(xfer_btn)
	UiScreen.wire_press_feedback(xfer_btn)

	return row


func _get_ruleset() -> RulesetDef:
	if _registry != null and _registry.get_ruleset() != null:
		return _registry.get_ruleset()
	var fallback: RulesetDef = RulesetDef.new()
	fallback.equipment_slots = ["weapon", "accessory"]
	return fallback


func _get_ordered_slots(ruleset: RulesetDef) -> Array[String]:
	var slots: Array[String] = []
	for s: String in ruleset.equipment_slots:
		if s != "" and not slots.has(s):
			slots.append(s)
	if slots.is_empty():
		slots.append("weapon")
		slots.append("accessory")
	if _unit != null:
		for raw_key: Variant in _unit.equipment.keys():
			var extra_slot: String = String(raw_key)
			if extra_slot != "" and not slots.has(extra_slot):
				slots.append(extra_slot)
	return slots


func _find_compatible_gear_slot(item_def: ItemDef, ruleset: RulesetDef) -> String:
	if _unit == null or _registry == null or item_def == null:
		return ""
	if item_def.is_accessory() and _unit.can_equip_item(item_def, "accessory", _registry):
		return "accessory"
	for slot_id: String in _get_ordered_slots(ruleset):
		if slot_id == "weapon":
			continue
		if _unit.can_equip_item(item_def, slot_id, _registry):
			return slot_id
	return ""


func _find_partner_by_id(partner_id: String) -> UnitInstance:
	if partner_id == "":
		return null
	for ally: UnitInstance in _adjacent_allies:
		if ally.unit_id == partner_id:
			return ally
	return null


func _format_allowed_weapons(class_def: ClassDef) -> String:
	if class_def == null or class_def.weapon_categories.is_empty():
		return "None"
	var names: PackedStringArray = PackedStringArray()
	for cat: String in class_def.weapon_categories:
		names.append(cat.capitalize())
	return ", ".join(names)


func _refresh_load_pill() -> void:
	if _unit == null or _load_pill == null:
		return
	var eff_load: float = _unit.get_effective_load(_registry)
	var cap: int = _unit.get_carry_capacity(_registry)
	var equip_wt: int = _unit.get_equipped_weight(_registry)
	var bag_wt: int = _unit.get_bag_weight(_registry)
	var con_val: int = _unit.get_stat("con", _registry)
	var encumbered: bool = _unit.is_encumbered(_registry)
	var as_pen: int = _unit.get_weight_speed_penalty(_registry)

	_unit_load_label.text = "Load %s / %d" % [_format_load_value(eff_load), cap]
	var tip: String = "Equipped Wt %d (CON %d) • Bag Wt %d (×0.5)" % [equip_wt, con_val, bag_wt]
	_load_pill.tooltip_text = tip
	_unit_load_label.tooltip_text = tip

	var warn_parts: PackedStringArray = PackedStringArray()
	if encumbered:
		warn_parts.append("ENCUMBERED (-1 MOV)")
	if as_pen > 0:
		warn_parts.append("AS -%d" % as_pen)

	if not warn_parts.is_empty():
		_unit_load_warn_label.visible = true
		_unit_load_warn_label.text = " • ".join(warn_parts)
		_unit_load_warn_label.tooltip_text = tip
		_unit_load_label.add_theme_color_override("font_color", COLOR_WARN_AMBER)
		var warn_style: StyleBoxFlat = _make_subcard_style(COLOR_WARN_AMBER)
		warn_style.bg_color = COLOR_WARN_BG
		_load_pill.add_theme_stylebox_override("panel", warn_style)
	else:
		_unit_load_warn_label.visible = false
		_unit_load_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
		_load_pill.add_theme_stylebox_override("panel", _make_subcard_style(TacticalUiTheme.COLOR_BORDER_BRONZE))


func _format_load_value(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return "%d" % int(roundf(val))
	return "%.1f" % val


func _format_item_summary(item_inst: ItemInstance, item_def: ItemDef) -> String:
	if item_def == null:
		return ""

	if item_def.is_weapon():
		var rng_str: String = "%d" % item_def.min_range if item_def.min_range == item_def.max_range else "%d-%d" % [item_def.min_range, item_def.max_range]
		var uses_str: String = "∞" if item_inst.is_infinite() else "%d/%d" % [item_inst.uses, item_def.max_uses]
		var parts: PackedStringArray = PackedStringArray([
			item_def.weapon_category.capitalize(),
			"Mt %d" % item_def.might,
			"Hit %d" % item_def.hit,
			"Wt %d" % item_def.weight,
			"Rng %s" % rng_str,
			uses_str,
		])
		if item_def.crit > 0:
			parts.append("Crit %d" % item_def.crit)
		if not item_def.effective_against.is_empty():
			var eff_tags: PackedStringArray = PackedStringArray()
			for t: String in item_def.effective_against:
				eff_tags.append(t.capitalize())
			parts.append("Eff: %s" % ", ".join(eff_tags))
		return " • ".join(parts)

	if item_def.is_consumable():
		var parts: PackedStringArray = PackedStringArray()
		parts.append(_describe_consumable_effect(item_def))
		parts.append("Wt %d" % item_def.weight)
		var uses_str: String = "∞" if item_inst.is_infinite() else "%d/%d" % [item_inst.uses, item_def.max_uses]
		parts.append(uses_str)
		return " • ".join(parts)

	# Accessory / other gear
	var gear_parts: PackedStringArray = PackedStringArray([item_def.item_type.capitalize()])
	var bonus_strs: PackedStringArray = PackedStringArray()
	for stat_key: Variant in item_def.stat_bonuses.keys():
		var val: int = int(item_def.stat_bonuses[stat_key])
		if val != 0:
			var sign_str: String = "+" if val > 0 else ""
			bonus_strs.append("%s %s%d" % [String(stat_key).to_upper(), sign_str, val])
	if not bonus_strs.is_empty():
		gear_parts.append(", ".join(bonus_strs))
	gear_parts.append("Wt %d" % item_def.weight)

	if not item_def.granted_skills.is_empty():
		var skill_names: PackedStringArray = PackedStringArray()
		for sid: String in item_def.granted_skills:
			var sdef: SkillDef = _registry.get_skill_def(sid) if _registry != null else null
			skill_names.append(sdef.name if sdef != null else sid.capitalize())
		gear_parts.append("Skill: %s" % ", ".join(skill_names))

	return " • ".join(gear_parts)


func _format_short_uses(item_inst: ItemInstance, item_def: ItemDef) -> String:
	if item_inst == null or item_inst.is_infinite():
		return ""
	if item_def != null and item_def.max_uses > 0:
		return "(%d/%d)" % [item_inst.uses, item_def.max_uses]
	return "(%d)" % item_inst.uses


func _get_faction_color(faction: String) -> Color:
	match faction.to_lower():
		"player":
			return TacticalUiTheme.COLOR_PLAYER_BLUE
		"enemy":
			return TacticalUiTheme.COLOR_ENEMY_CRIMSON
		"ally":
			return TacticalUiTheme.COLOR_ALLY_GREEN
		_:
			return TacticalUiTheme.COLOR_ACCENT_GOLD


func _apply_warning_button_style(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COLOR_WARN_AMBER)
	btn.add_theme_color_override("font_hover_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	btn.add_theme_color_override("font_focus_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)

	var normal_box: StyleBoxFlat = StyleBoxFlat.new()
	normal_box.bg_color = COLOR_WARN_BG
	normal_box.border_color = COLOR_WARN_AMBER
	normal_box.set_border_width_all(1)
	normal_box.set_corner_radius_all(3)
	normal_box.content_margin_left = 10.0
	normal_box.content_margin_right = 10.0
	normal_box.content_margin_top = 5.0
	normal_box.content_margin_bottom = 5.0

	var hover_box: StyleBoxFlat = normal_box.duplicate() as StyleBoxFlat
	hover_box.bg_color = Color("#543d17")
	hover_box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", hover_box)


func _apply_tab_highlight(btn: Button, is_active: bool, pulse: bool = false) -> void:
	if is_active:
		btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	else:
		btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	if is_active and pulse:
		UiScreen.pulse_control(btn, 1.05, 0.14)


func _create_icon_rect(icon_px: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.custom_minimum_size = Vector2(icon_px, icon_px)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _make_subcard_style(border_col: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.11, 0.17, 0.92)
	box.border_color = Color(border_col.r, border_col.g, border_col.b, 0.72)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box


func _make_pill_style(border_col: Color, bg_col: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_col
	box.border_color = border_col
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	return box


func _get_default_focus_control() -> Control:
	# In the inventory view, prefer the bag over the equipment slots: "Unequip" ends the
	# unit's turn, so a repeated confirm press must not land on it.
	var candidates: Array[Button] = []
	if _inventory_view != null and _inventory_view.visible:
		_collect_focusable_buttons(_bag_vbox, candidates)
		return candidates[0] if not candidates.is_empty() else _close_btn
	if candidates.is_empty() and _trade_view != null and _trade_view.visible:
		_collect_focusable_buttons(_trade_view, candidates)
	if candidates.is_empty() and _mode_tabs_hbox != null and _mode_tabs_hbox.visible:
		_collect_focusable_buttons(_mode_tabs_hbox, candidates)
	if not candidates.is_empty():
		return candidates[0]
	return _close_btn


func _focus_default_control() -> void:
	var target: Control = _get_default_focus_control()
	_default_focus_control = target
	if target == null:
		return
	if target is BaseButton and (target as BaseButton).disabled:
		return
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(target)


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


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.97, 0.97), UiScreen.MOTION_FAST)


func _animate_view_switch(view: Control) -> void:
	if view == null or not is_instance_valid(view):
		return
	UiScreen.kill_tween(_view_tween)
	_view_tween = null
	if not UiScreen.can_animate(view):
		view.modulate = Color.WHITE
		return
	view.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tween: Tween = view.create_tween()
	_view_tween = tween
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "modulate", Color.WHITE, UiScreen.MOTION_FAST + 0.02)
	tween.finished.connect(_on_view_tween_finished.bind(view, tween))


func _on_view_tween_finished(view: Control, tween: Tween) -> void:
	if tween == _view_tween:
		_view_tween = null
	if view != null and is_instance_valid(view):
		view.modulate = Color.WHITE


func _set_trade_status(text: String, color: Color) -> void:
	if _trade_status_label == null:
		return
	var changed: bool = text != _last_trade_status_text
	_trade_status_label.text = text
	_trade_status_label.add_theme_color_override("font_color", color)
	_last_trade_status_text = text
	UiScreen.kill_tween(_status_tween)
	_status_tween = null
	if not changed or not UiScreen.can_animate(_trade_status_label):
		_trade_status_label.modulate = Color.WHITE
		return
	_trade_status_label.modulate = Color(1.25, 1.2, 1.0, 0.45)
	var tween: Tween = _trade_status_label.create_tween()
	_status_tween = tween
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_trade_status_label, "modulate", Color.WHITE, 0.14)
	tween.finished.connect(_on_status_tween_finished.bind(tween))


func _on_status_tween_finished(tween: Tween) -> void:
	if tween == _status_tween:
		_status_tween = null
	if _trade_status_label != null and is_instance_valid(_trade_status_label):
		_trade_status_label.modulate = Color.WHITE


func _animate_marked_row(row: Control) -> void:
	if row == null or not is_instance_valid(row):
		return
	UiScreen.flash_modulate(row, Color(1.25, 1.15, 0.85, 0.45), 0.12)
	var mark_btn: Button = row.get_node_or_null("MarkButton") as Button
	if mark_btn != null:
		UiScreen.pulse_control(mark_btn, 1.08, 0.14)


func _reset_motion_state() -> void:
	UiScreen.finish_popup(_panel, _scrim)
	if _inventory_view != null and is_instance_valid(_inventory_view):
		_inventory_view.modulate = Color.WHITE
	if _trade_view != null and is_instance_valid(_trade_view):
		_trade_view.modulate = Color.WHITE
	if _trade_status_label != null and is_instance_valid(_trade_status_label):
		_trade_status_label.modulate = Color.WHITE
	for btn: Control in [_close_btn, _trade_swap_btn, _inventory_tab_btn, _trade_tab_btn]:
		UiScreen.cancel_control_motion(btn)


func _exit_tree() -> void:
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	UiScreen.kill_tween(_status_tween)
	_status_tween = null
	UiScreen.kill_tween(_view_tween)
	_view_tween = null
	_reset_motion_state()


func _on_equip_weapon_pressed(bag_index: int) -> void:
	equip_weapon_requested.emit(bag_index)


func _on_equip_gear_pressed(slot_id: String, bag_index: int) -> void:
	equip_gear_requested.emit(slot_id, bag_index)


func _on_unequip_gear_pressed(slot_id: String) -> void:
	unequip_gear_requested.emit(slot_id)


func _on_use_item_pressed(bag_index: int) -> void:
	use_item_requested.emit(bag_index)


func _on_inventory_tab_pressed() -> void:
	_active_mode = "inventory"
	_selected_give_index = -1
	_selected_take_index = -1
	_refresh_all()


func _on_trade_tab_pressed() -> void:
	_active_mode = "trade"
	_selected_give_index = -1
	_selected_take_index = -1
	_refresh_all()


func _on_trade_partner_selected(partner_id: String) -> void:
	_selected_partner_id = partner_id
	_selected_give_index = -1
	_selected_take_index = -1
	_refresh_all()


func _on_mark_give_pressed(bag_index: int) -> void:
	_selected_give_index = -1 if _selected_give_index == bag_index else bag_index
	_rebuild_trade_view(_get_ruleset())


func _on_mark_take_pressed(bag_index: int) -> void:
	_selected_take_index = -1 if _selected_take_index == bag_index else bag_index
	_rebuild_trade_view(_get_ruleset())


func _on_trade_give_pressed(partner_id: String, give_index: int) -> void:
	trade_requested.emit(partner_id, give_index, -1)


func _on_trade_take_pressed(partner_id: String, take_index: int) -> void:
	trade_requested.emit(partner_id, -1, take_index)


func _on_trade_swap_pressed() -> void:
	if _selected_partner_id == "" or _selected_give_index < 0 or _selected_take_index < 0:
		return
	trade_requested.emit(_selected_partner_id, _selected_give_index, _selected_take_index)


func _on_close_pressed() -> void:
	closed.emit()
