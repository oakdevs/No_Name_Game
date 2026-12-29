class_name CampaignConvoyPanel
extends UiScreen
## Title Screen campaign management modal: Campaign Mode, defeat mode, Armory shop,
## shared convoy storage, and carried-over roster summary.
## Read-only observer of the campaign service; emits high-level intent signals only.

signal campaign_toggled(enabled: bool)
signal defeat_mode_toggled(mode: String)
signal buy_item_requested(item_id: String)
signal sell_convoy_requested(convoy_index: int)
signal withdraw_convoy_requested(character_id: String, convoy_index: int)
signal deposit_bag_requested(character_id: String, bag_index: int)
signal equip_roster_item_requested(character_id: String, bag_index: int)
signal reset_campaign_requested()
signal closed()

const PANEL_MIN_SIZE: Vector2 = Vector2(1180.0, 640.0)
const COLOR_ROW_BG: Color = Color(0.08, 0.11, 0.17, 0.88)
const COLOR_ROW_BORDER: Color = Color(0.79, 0.64, 0.29, 0.28)
const COLOR_ROW_HOVER: Color = Color(0.12, 0.16, 0.25, 0.94)
const COLOR_ROW_PRESSED: Color = Color(0.09, 0.12, 0.19, 0.96)
const COLOR_FALLEN_BG: Color = Color(0.32, 0.09, 0.09, 0.95)
const COLOR_FALLEN_BORDER: Color = Color("#e85c5c")
const COLOR_FALLEN_TEXT: Color = Color("#ffb4b4")
const DEFAULT_DEFEAT_MODE: String = "casual"
const MISSING_ITEM_REASON: String = "This item's data pack is not installed. It is kept until the pack is back."
const COLOR_SUPPORT_BOND: Color = Color("#ff8fb8")

var _ui_built: bool = false
var _hint_label: Label = null
var _campaign: Variant = null
var _registry: DataRegistry = null
var _enter_tween: Tween = null

var _displayed_gold: int = 0
var _displayed_campaign_enabled: bool = false
var _displayed_defeat_mode: String = DEFAULT_DEFEAT_MODE

var _shop_item_ids: Array[String] = []
var _shop_prices: Dictionary = {}
var _convoy_entries: Array = []
var _roster_entries: Array = []
var _selected_character_id: String = ""
var _selected_bag_entries: Array = []

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _title_label: Label = null
var _gold_label: Label = null
var _campaign_btn: Button = null
var _defeat_btn: Button = null
var _reset_btn: Button = null
var _shop_scroll: ScrollContainer = null
var _shop_list: VBoxContainer = null
var _shop_empty_label: Label = null
var _convoy_scroll: ScrollContainer = null
var _convoy_list: VBoxContainer = null
var _convoy_empty_label: Label = null
var _roster_list: VBoxContainer = null
var _roster_empty_label: Label = null
var _loadout_section_label: Label = null
var _loadout_unit_label: Label = null
var _loadout_bonds_label: Label = null
var _loadout_equipped_label: Label = null
var _loadout_bag_header_label: Label = null
var _loadout_bag_empty_label: Label = null
var _loadout_bag_list: VBoxContainer = null
var _close_btn: Button = null

var _buy_buttons_by_id: Dictionary = {}
var _sell_buttons: Array[Button] = []
var _give_buttons: Array[Button] = []
var _roster_buttons: Array[Button] = []
var _roster_buttons_by_id: Dictionary = {}
var _loadout_equip_buttons: Array[Button] = []
var _loadout_store_buttons: Array[Button] = []
var _header_controls: Array[Control] = []
var _shop_focus_controls: Array[Control] = []
var _convoy_focus_controls: Array[Control] = []
var _focus_ring: Array[Control] = []
var _focused_control: Control = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	if _campaign != null or _registry != null:
		_rebuild_all()
	_focus_default()
	_play_open_animation()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		UiScreen.kill_tween(_enter_tween)
		_enter_tween = null


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_ensure_ui_built()
	if active_device == InputRouter.DEVICE_MOUSE:
		_hint_label.text = "LMB Select  •  RMB Close"
		return
	var cfg: InputConfig = config if config != null else InputConfig.new()
	var dev: String = active_device if active_device != "" else InputRouter.DEVICE_KEYBOARD
	_hint_label.text = "[%s/%s] Navigate  •  [%s/%s] Switch Column  •  [%s] Confirm  •  [%s] Close" % [
		cfg.format_action_hint("move_up", dev),
		cfg.format_action_hint("move_down", dev),
		cfg.format_action_hint("move_left", dev),
		cfg.format_action_hint("move_right", dev),
		cfg.format_action_hint("confirm", dev),
		cfg.format_action_hint("cancel", dev),
	]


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
	_focus_default()
	_play_open_animation()


func on_popped() -> void:
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null


func on_revealed() -> void:
	_focus_default()


func configure(campaign: Variant, registry: DataRegistry) -> void:
	_campaign = campaign
	_registry = registry
	_focused_control = null
	_ensure_ui_built()
	_rebuild_all()
	_focus_default()


func refresh() -> void:
	_ensure_ui_built()
	_rebuild_all()
	_focus_default()


func get_displayed_gold() -> int:
	return _displayed_gold


func get_shop_item_ids() -> Array[String]:
	var copy: Array[String] = []
	copy.assign(_shop_item_ids)
	return copy


func get_convoy_count() -> int:
	return _convoy_entries.size()


func get_selected_character_id() -> String:
	return _selected_character_id


func get_selected_character_bonds_text() -> String:
	return _format_character_bonds_text(_read_character_bonds(_selected_character_id))


func select_character(character_id: String) -> void:
	_ensure_ui_built()
	var target: String = character_id.strip_edges()
	if target == "":
		return
	var found: bool = false
	for entry: Variant in _roster_entries:
		if _extract_roster_character_id(entry) == target:
			found = true
			break
	if not found and _registry != null:
		var char_def: CharacterDef = _registry.get_character_def(target)
		if char_def != null and char_def.faction.strip_edges().to_lower() == "player":
			found = true
	if not found:
		return
	_selected_character_id = target
	if _roster_buttons.is_empty():
		_rebuild_right_column()
		return
	_selected_bag_entries = _get_selected_unit_bag_entries()
	_refresh_roster_highlight()
	_refresh_give_button_states()
	_rebuild_loadout_section()
	_rebuild_focus_ring()


func _refresh_roster_highlight() -> void:
	for entry: Variant in _roster_entries:
		var char_id: String = _extract_roster_character_id(entry)
		if char_id == "":
			continue
		var row_btn: Button = _roster_buttons_by_id.get(char_id) as Button
		if row_btn == null or not is_instance_valid(row_btn):
			continue
		_apply_roster_row_style(row_btn, char_id == _selected_character_id)


func _refresh_give_button_states() -> void:
	var can_give: bool = _can_give_convoy_to_selected()
	var reason: String = _give_disabled_reason()
	for give_btn: Button in _give_buttons:
		if give_btn == null or not is_instance_valid(give_btn) or give_btn.get_meta("missing_item", false):
			continue
		give_btn.disabled = not can_give
		give_btn.tooltip_text = "Move this item into the selected unit's bag" if can_give else reason


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"move_up":
			_shift_focus(-1)
			return true
		"move_down":
			_shift_focus(1)
			return true
		"move_left":
			_move_horizontal(-1)
			return true
		"move_right":
			_move_horizontal(1)
			return true
		"confirm":
			_activate_focused()
			return true
		"cancel":
			closed.emit()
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
	_scrim.color = Color(0.03, 0.05, 0.09, 0.76)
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

	var accent_strip: ColorRect = ColorRect.new()
	accent_strip.custom_minimum_size = Vector2(0.0, 4.0)
	accent_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accent_strip.color = TacticalUiTheme.COLOR_ACCENT_GOLD
	root_vbox.add_child(accent_strip)

	_build_header(root_vbox)
	root_vbox.add_child(HSeparator.new())
	_build_columns(root_vbox)
	root_vbox.add_child(HSeparator.new())
	_build_footer(root_vbox)

	_rebuild_focus_ring()


func _build_header(parent: VBoxContainer) -> void:
	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_theme_constant_override("separation", 8)
	parent.add_child(header_hbox)

	_title_label = Label.new()
	_title_label.text = "CAMPAIGN, ARMORY & CONVOY"
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header_hbox.add_child(_title_label)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(spacer)

	var gold_pill: PanelContainer = PanelContainer.new()
	gold_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_pill.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.16, 0.13, 0.05, 0.95), TacticalUiTheme.COLOR_ACCENT_GOLD, 1, 12, 10.0, 3.0)
	)
	header_hbox.add_child(gold_pill)

	_gold_label = Label.new()
	_gold_label.text = "0 G"
	_gold_label.add_theme_font_size_override("font_size", 14)
	_gold_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	gold_pill.add_child(_gold_label)

	_campaign_btn = _make_header_button("Campaign Mode: OFF", 174.0)
	_campaign_btn.pressed.connect(_on_campaign_toggle_pressed)
	header_hbox.add_child(_campaign_btn)

	_defeat_btn = _make_header_button("Defeat Mode: Casual", 188.0)
	_defeat_btn.pressed.connect(_on_defeat_toggle_pressed)
	header_hbox.add_child(_defeat_btn)

	_reset_btn = _make_header_button("Reset Campaign", 148.0)
	_reset_btn.pressed.connect(_on_reset_pressed)
	header_hbox.add_child(_reset_btn)


func _make_header_button(text: String, min_width: float) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(min_width, 34.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	UiScreen.wire_press_feedback(btn)
	return btn


func _build_columns(parent: VBoxContainer) -> void:
	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 12)
	parent.add_child(body_hbox)

	# Left column: Armory shop
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.0
	left_panel.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.055, 0.075, 0.12, 0.86), Color(0.79, 0.64, 0.29, 0.35), 1, 4, 10.0, 8.0)
	)
	body_hbox.add_child(left_panel)

	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_vbox)

	var shop_header: Label = Label.new()
	shop_header.text = "ARMORY SHOP"
	shop_header.add_theme_font_size_override("font_size", 14)
	shop_header.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	left_vbox.add_child(shop_header)

	var shop_sub: Label = Label.new()
	shop_sub.text = "Weapons, healing staffs & consumables"
	shop_sub.add_theme_font_size_override("font_size", 11)
	shop_sub.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	left_vbox.add_child(shop_sub)

	_shop_scroll = ScrollContainer.new()
	_shop_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_scroll.follow_focus = true
	left_vbox.add_child(_shop_scroll)

	var shop_content: VBoxContainer = VBoxContainer.new()
	shop_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_content.add_theme_constant_override("separation", 6)
	_shop_scroll.add_child(shop_content)

	_shop_empty_label = Label.new()
	_shop_empty_label.text = "No armory stock available."
	_shop_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_empty_label.add_theme_font_size_override("font_size", 13)
	_shop_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_shop_empty_label.custom_minimum_size = Vector2(0.0, 60.0)
	_shop_empty_label.visible = false
	shop_content.add_child(_shop_empty_label)

	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_list.add_theme_constant_override("separation", 6)
	shop_content.add_child(_shop_list)

	body_hbox.add_child(VSeparator.new())

	# Right column: Shared convoy & roster summary
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.05
	right_panel.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.055, 0.075, 0.12, 0.86), Color(0.79, 0.64, 0.29, 0.35), 1, 4, 10.0, 8.0)
	)
	body_hbox.add_child(right_panel)

	var right_vbox: VBoxContainer = VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 6)
	right_panel.add_child(right_vbox)

	var convoy_header: Label = Label.new()
	convoy_header.text = "SHARED CONVOY & ROSTER SUMMARY"
	convoy_header.add_theme_font_size_override("font_size", 14)
	convoy_header.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	right_vbox.add_child(convoy_header)

	_convoy_scroll = ScrollContainer.new()
	_convoy_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_convoy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_convoy_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_convoy_scroll.follow_focus = true
	right_vbox.add_child(_convoy_scroll)

	var convoy_content: VBoxContainer = VBoxContainer.new()
	convoy_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	convoy_content.add_theme_constant_override("separation", 6)
	_convoy_scroll.add_child(convoy_content)

	var convoy_section: Label = Label.new()
	convoy_section.text = "SHARED CONVOY"
	convoy_section.add_theme_font_size_override("font_size", 12)
	convoy_section.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	convoy_content.add_child(convoy_section)

	_convoy_empty_label = Label.new()
	_convoy_empty_label.text = "Convoy is empty."
	_convoy_empty_label.add_theme_font_size_override("font_size", 13)
	_convoy_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_convoy_empty_label.custom_minimum_size = Vector2(0.0, 32.0)
	_convoy_empty_label.visible = false
	convoy_content.add_child(_convoy_empty_label)

	_convoy_list = VBoxContainer.new()
	_convoy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_convoy_list.add_theme_constant_override("separation", 6)
	convoy_content.add_child(_convoy_list)

	convoy_content.add_child(HSeparator.new())

	var roster_section: Label = Label.new()
	roster_section.text = "ROSTER SUMMARY"
	roster_section.add_theme_font_size_override("font_size", 12)
	roster_section.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	convoy_content.add_child(roster_section)

	_roster_empty_label = Label.new()
	_roster_empty_label.text = "No carried-over roster units yet."
	_roster_empty_label.add_theme_font_size_override("font_size", 13)
	_roster_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_roster_empty_label.custom_minimum_size = Vector2(0.0, 32.0)
	_roster_empty_label.visible = false
	convoy_content.add_child(_roster_empty_label)

	_roster_list = VBoxContainer.new()
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_list.add_theme_constant_override("separation", 6)
	convoy_content.add_child(_roster_list)

	convoy_content.add_child(HSeparator.new())

	_loadout_section_label = Label.new()
	_loadout_section_label.text = "SELECTED UNIT LOADOUT"
	_loadout_section_label.add_theme_font_size_override("font_size", 12)
	_loadout_section_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	convoy_content.add_child(_loadout_section_label)

	_loadout_unit_label = Label.new()
	_loadout_unit_label.text = "No unit selected."
	_loadout_unit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loadout_unit_label.add_theme_font_size_override("font_size", 13)
	_loadout_unit_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	convoy_content.add_child(_loadout_unit_label)

	_loadout_bonds_label = Label.new()
	_loadout_bonds_label.name = "LoadoutBondsLabel"
	_loadout_bonds_label.text = ""
	_loadout_bonds_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loadout_bonds_label.add_theme_font_size_override("font_size", 12)
	_loadout_bonds_label.add_theme_color_override("font_color", COLOR_SUPPORT_BOND)
	_loadout_bonds_label.visible = false
	convoy_content.add_child(_loadout_bonds_label)

	_loadout_equipped_label = Label.new()
	_loadout_equipped_label.text = "Weapon: —  •  Accessory: —"
	_loadout_equipped_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loadout_equipped_label.add_theme_font_size_override("font_size", 12)
	_loadout_equipped_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	convoy_content.add_child(_loadout_equipped_label)

	_loadout_bag_header_label = Label.new()
	_loadout_bag_header_label.text = "BAG (0 / 6)"
	_loadout_bag_header_label.add_theme_font_size_override("font_size", 12)
	_loadout_bag_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	convoy_content.add_child(_loadout_bag_header_label)

	_loadout_bag_empty_label = Label.new()
	_loadout_bag_empty_label.text = "Bag is empty."
	_loadout_bag_empty_label.add_theme_font_size_override("font_size", 12)
	_loadout_bag_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_loadout_bag_empty_label.visible = false
	convoy_content.add_child(_loadout_bag_empty_label)

	_loadout_bag_list = VBoxContainer.new()
	_loadout_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout_bag_list.add_theme_constant_override("separation", 6)
	convoy_content.add_child(_loadout_bag_list)


func _build_footer(parent: VBoxContainer) -> void:
	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hbox.add_theme_constant_override("separation", 10)
	parent.add_child(footer_hbox)

	_hint_label = Label.new()
	update_control_hints(null, "")
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	footer_hbox.add_child(_hint_label)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.custom_minimum_size = Vector2(130.0, 34.0)
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.add_theme_font_size_override("font_size", 14)
	_close_btn.pressed.connect(_on_close_pressed)
	_close_btn.focus_entered.connect(_on_control_focused.bind(_close_btn))
	footer_hbox.add_child(_close_btn)
	UiScreen.wire_press_feedback(_close_btn)


func _rebuild_all() -> void:
	if not _ui_built:
		return
	_displayed_gold = _read_campaign_gold()
	_displayed_campaign_enabled = _read_campaign_enabled()
	_displayed_defeat_mode = _normalize_defeat_mode(_read_campaign_defeat_mode())
	_refresh_header()
	_rebuild_shop()
	_rebuild_right_column()
	_rebuild_focus_ring()


func _refresh_header() -> void:
	if _gold_label != null:
		_gold_label.text = "%d G" % _displayed_gold
	if _campaign_btn != null:
		_campaign_btn.text = "Campaign Mode: %s" % ("ON" if _displayed_campaign_enabled else "OFF")
	if _defeat_btn != null:
		_defeat_btn.text = "Defeat Mode: %s" % (
			"Permadeath" if _displayed_defeat_mode == "permadeath" else "Casual"
		)


func _rebuild_shop() -> void:
	if _shop_list == null:
		return
	_clear_container(_shop_list)
	_buy_buttons_by_id.clear()
	_shop_item_ids.clear()
	_shop_prices.clear()

	_read_shop_catalog()

	for item_id: String in _shop_item_ids:
		var def: ItemDef = _registry.get_item_def(item_id) if _registry != null else null
		var price: int = _get_item_price(item_id, def)
		var row: PanelContainer = _make_shop_row(item_id, def, price)
		_shop_list.add_child(row)

	if _shop_empty_label != null:
		_shop_empty_label.visible = _shop_item_ids.is_empty()


func _make_shop_row(item_id: String, def: ItemDef, price: int) -> PanelContainer:
	var row: PanelContainer = PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override(
		"panel",
		_make_inset_box(COLOR_ROW_BG, COLOR_ROW_BORDER, 1, 4, 8.0, 5.0)
	)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)

	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.add_theme_constant_override("separation", 1)
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info_vbox)

	var display_name: String = def.name if def != null and def.name != "" else item_id.capitalize()
	var name_label: Label = Label.new()
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(name_label)

	var detail_label: Label = Label.new()
	detail_label.text = _format_item_detail(def)
	detail_label.add_theme_font_size_override("font_size", 11)
	detail_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(detail_label)

	var buy_btn: Button = Button.new()
	buy_btn.text = "Buy %dG" % price
	buy_btn.custom_minimum_size = Vector2(108.0, 30.0)
	buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_btn.focus_mode = Control.FOCUS_ALL
	buy_btn.add_theme_font_size_override("font_size", 13)
	buy_btn.disabled = _displayed_gold < price
	buy_btn.pressed.connect(_on_buy_pressed.bind(item_id))
	buy_btn.focus_entered.connect(_on_control_focused.bind(buy_btn))
	UiScreen.wire_press_feedback(buy_btn)
	hbox.add_child(buy_btn)

	_buy_buttons_by_id[item_id] = buy_btn
	return row


func _rebuild_right_column() -> void:
	if _convoy_list == null or _roster_list == null:
		return
	_clear_container(_convoy_list)
	_clear_container(_roster_list)
	if _loadout_bag_list != null:
		_clear_container(_loadout_bag_list)
	_sell_buttons.clear()
	_give_buttons.clear()
	_roster_buttons.clear()
	_roster_buttons_by_id.clear()
	_loadout_equip_buttons.clear()
	_loadout_store_buttons.clear()
	_convoy_entries = _read_convoy_entries()
	_roster_entries = _read_merged_roster_entries()
	_resolve_selected_character_id()
	_selected_bag_entries = _get_selected_unit_bag_entries()

	for i: int in range(_convoy_entries.size()):
		var row: PanelContainer = _make_convoy_row(_convoy_entries[i], i)
		_convoy_list.add_child(row)

	if _convoy_empty_label != null:
		_convoy_empty_label.visible = _convoy_entries.is_empty()

	for entry: Variant in _roster_entries:
		var roster_row: Control = _make_roster_row(entry)
		_roster_list.add_child(roster_row)

	if _roster_empty_label != null:
		_roster_empty_label.visible = _roster_entries.is_empty()

	_rebuild_loadout_section()
	_rebuild_focus_ring()


func _make_convoy_row(entry: Variant, convoy_index: int) -> PanelContainer:
	var item_id: String = _extract_convoy_item_id(entry)
	var def: ItemDef = _registry.get_item_def(item_id) if _registry != null and item_id != "" else null
	var display_name: String = def.name if def != null and def.name != "" else item_id.capitalize()
	if display_name == "":
		display_name = "Unknown Item"
	var buy_price: int = _get_item_price(item_id, def)
	var sell_price: int = maxi(1, int(floor(float(buy_price) * 0.5)))

	var row: PanelContainer = PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override(
		"panel",
		_make_inset_box(COLOR_ROW_BG, COLOR_ROW_BORDER, 1, 4, 8.0, 5.0)
	)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)

	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.add_theme_constant_override("separation", 1)
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info_vbox)

	var name_label: Label = Label.new()
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(name_label)

	var value_label: Label = Label.new()
	var is_missing: bool = _registry != null and def == null
	value_label.text = (
		"Its data pack is not installed"
		if is_missing
		else "Uses: %s  •  Sell value: +%dG" % [_format_entry_uses(entry, def), sell_price]
	)
	value_label.add_theme_font_size_override("font_size", 11)
	value_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(value_label)

	var give_btn: Button = Button.new()
	give_btn.text = "Give"
	give_btn.custom_minimum_size = Vector2(66.0, 30.0)
	give_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	give_btn.focus_mode = Control.FOCUS_ALL
	give_btn.add_theme_font_size_override("font_size", 12)
	give_btn.tooltip_text = "Move this item into the selected unit's bag"
	give_btn.set_meta("missing_item", is_missing)
	give_btn.disabled = is_missing or not _can_give_convoy_to_selected()
	if give_btn.disabled:
		give_btn.tooltip_text = MISSING_ITEM_REASON if is_missing else _give_disabled_reason()
	give_btn.pressed.connect(_on_give_pressed.bind(convoy_index))
	give_btn.focus_entered.connect(_on_control_focused.bind(give_btn))
	UiScreen.wire_press_feedback(give_btn)
	hbox.add_child(give_btn)
	_give_buttons.append(give_btn)

	var sell_btn: Button = Button.new()
	sell_btn.text = "Sell (+50%)"
	sell_btn.custom_minimum_size = Vector2(118.0, 30.0)
	sell_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sell_btn.focus_mode = Control.FOCUS_ALL
	sell_btn.add_theme_font_size_override("font_size", 12)
	sell_btn.tooltip_text = "Sell for +%dG (50%% of buy price)" % sell_price
	sell_btn.disabled = is_missing
	if is_missing:
		sell_btn.tooltip_text = MISSING_ITEM_REASON
	sell_btn.pressed.connect(_on_sell_pressed.bind(convoy_index))
	sell_btn.focus_entered.connect(_on_control_focused.bind(sell_btn))
	UiScreen.wire_press_feedback(sell_btn)
	hbox.add_child(sell_btn)
	_sell_buttons.append(sell_btn)

	return row


func _make_roster_row(entry: Variant) -> Control:
	var char_id: String = _extract_roster_character_id(entry)
	var is_selected: bool = char_id != "" and char_id == _selected_character_id
	var row_btn: Button = Button.new()
	row_btn.text = ""
	row_btn.focus_mode = Control.FOCUS_ALL
	row_btn.custom_minimum_size = Vector2(0.0, 34.0)
	row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	row_btn.tooltip_text = "Select %s" % _resolve_roster_name(entry)
	row_btn.pressed.connect(_on_roster_row_pressed.bind(char_id))
	row_btn.focus_entered.connect(_on_control_focused.bind(row_btn))
	_apply_roster_row_style(row_btn, is_selected)
	UiScreen.wire_press_feedback(row_btn)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	row_btn.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	var name_label: Label = Label.new()
	name_label.text = _resolve_roster_name(entry)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override(
		"font_color",
		TacticalUiTheme.COLOR_ACCENT_GOLD if is_selected else TacticalUiTheme.COLOR_TEXT_BRIGHT
	)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(name_label)

	var level: int = maxi(1, _read_entry_int(entry, ["level", "lv"], 1))
	var level_label: Label = Label.new()
	level_label.text = "Lv %d" % level
	level_label.add_theme_font_size_override("font_size", 13)
	level_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(level_label)

	var class_label: Label = Label.new()
	class_label.text = _resolve_roster_class(entry)
	class_label.add_theme_font_size_override("font_size", 13)
	class_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	class_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(class_label)

	var is_fallen: bool = _read_entry_bool(entry, ["fallen", "dead", "is_fallen", "is_dead"], false)
	if _displayed_defeat_mode == "permadeath" and is_fallen:
		var fallen_badge: PanelContainer = PanelContainer.new()
		fallen_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fallen_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallen_badge.add_theme_stylebox_override(
			"panel",
			_make_inset_box(COLOR_FALLEN_BG, COLOR_FALLEN_BORDER, 1, 3, 6.0, 2.0)
		)
		var fallen_label: Label = Label.new()
		fallen_label.text = "FALLEN"
		fallen_label.add_theme_font_size_override("font_size", 11)
		fallen_label.add_theme_color_override("font_color", COLOR_FALLEN_TEXT)
		fallen_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallen_badge.add_child(fallen_label)
		hbox.add_child(fallen_badge)

	if char_id != "":
		_roster_buttons_by_id[char_id] = row_btn
	_roster_buttons.append(row_btn)

	return row_btn


func _apply_roster_row_style(btn: Button, selected: bool) -> void:
	var bg: Color = Color(0.16, 0.14, 0.06, 0.96) if selected else COLOR_ROW_BG
	var border: Color = TacticalUiTheme.COLOR_ACCENT_GOLD if selected else COLOR_ROW_BORDER
	var border_width: int = 2 if selected else 1
	btn.add_theme_stylebox_override(
		"normal",
		_make_inset_box(bg, border, border_width, 4, 0.0, 0.0)
	)
	btn.add_theme_stylebox_override(
		"hover",
		_make_inset_box(COLOR_ROW_HOVER, Color(0.79, 0.64, 0.29, 0.65), 2, 4, 0.0, 0.0)
	)
	btn.add_theme_stylebox_override(
		"pressed",
		_make_inset_box(COLOR_ROW_PRESSED, TacticalUiTheme.COLOR_ACCENT_GOLD, 2, 4, 0.0, 0.0)
	)
	var focus_box: StyleBoxFlat = _make_inset_box(
		Color(0.0, 0.0, 0.0, 0.0), TacticalUiTheme.COLOR_ACCENT_GOLD, 2, 4, 0.0, 0.0
	)
	focus_box.draw_center = false
	btn.add_theme_stylebox_override("focus", focus_box)


func _rebuild_loadout_section() -> void:
	if _loadout_bag_list == null:
		return
	_clear_container(_loadout_bag_list)
	_loadout_equip_buttons.clear()
	_loadout_store_buttons.clear()

	var has_selection: bool = _selected_character_id != ""
	var entry: Variant = _find_roster_entry(_selected_character_id) if has_selection else null
	var fallen: bool = has_selection and _is_selected_character_fallen()
	var bag_capacity: int = _get_bag_capacity()

	if not has_selection:
		if _loadout_unit_label != null:
			_loadout_unit_label.text = "No unit selected."
		if _loadout_bonds_label != null:
			_loadout_bonds_label.text = ""
			_loadout_bonds_label.visible = false
		if _loadout_equipped_label != null:
			_loadout_equipped_label.text = "Weapon: —  •  Accessory: —"
		if _loadout_bag_header_label != null:
			_loadout_bag_header_label.text = "BAG (0 / %d)" % bag_capacity
		if _loadout_bag_empty_label != null:
			_loadout_bag_empty_label.text = "Bag is empty."
			_loadout_bag_empty_label.visible = true
		return

	var unit_name: String = _resolve_roster_name(entry) if entry != null else _selected_character_id.capitalize()
	var display_entry: Variant = entry
	if display_entry == null:
		display_entry = {
			"character_id": _selected_character_id,
			"display_name": unit_name,
			"level": 1,
		}
	var level: int = maxi(1, _read_entry_int(display_entry, ["level", "lv"], 1))
	var class_text: String = _resolve_roster_class(display_entry)
	if _loadout_unit_label != null:
		_loadout_unit_label.text = "Unit: %s  •  Lv %d  •  %s%s" % [
			unit_name,
			level,
			class_text,
			"  •  FALLEN" if fallen else "",
		]

	_refresh_loadout_bonds_label()

	var equipment: Dictionary = _get_selected_unit_equipment()
	var weapon_id: String = _extract_convoy_item_id(equipment.get("weapon", null))
	var accessory_id: String = _extract_convoy_item_id(equipment.get("accessory", null))
	if _loadout_equipped_label != null:
		_loadout_equipped_label.text = "Weapon: %s  •  Accessory: %s" % [
			_format_equipped_item(weapon_id, equipment.get("weapon", null)),
			_format_equipped_item(accessory_id, equipment.get("accessory", null)),
		]
		var missing_names: PackedStringArray = _get_missing_item_names(entry)
		if not missing_names.is_empty():
			_loadout_equipped_label.text += "\nKept until their data pack is back: %s" % ", ".join(missing_names)

	if _loadout_bag_header_label != null:
		_loadout_bag_header_label.text = "BAG (%d / %d)" % [
			_selected_bag_entries.size(),
			bag_capacity,
		]
	if _loadout_bag_empty_label != null:
		_loadout_bag_empty_label.visible = _selected_bag_entries.is_empty()

	for i: int in range(_selected_bag_entries.size()):
		_loadout_bag_list.add_child(_make_loadout_bag_row(_selected_bag_entries[i], i, fallen))


func _make_loadout_bag_row(raw_entry: Variant, bag_index: int, fallen: bool) -> PanelContainer:
	var item_id: String = _extract_convoy_item_id(raw_entry)
	var item_def: ItemDef = (
		_registry.get_item_def(item_id) if _registry != null and item_id != "" else null
	)
	var row: PanelContainer = PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override(
		"panel",
		_make_inset_box(COLOR_ROW_BG, COLOR_ROW_BORDER, 1, 4, 8.0, 5.0)
	)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)

	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.add_theme_constant_override("separation", 1)
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info_vbox)

	var name_label: Label = Label.new()
	name_label.text = _resolve_item_display_name(item_id)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(name_label)

	var detail_label: Label = Label.new()
	detail_label.text = _format_item_detail(item_def, _format_entry_uses(raw_entry, item_def))
	detail_label.add_theme_font_size_override("font_size", 10)
	detail_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(detail_label)

	if item_def != null and (item_def.is_weapon() or item_def.is_accessory()):
		var equip_btn: Button = Button.new()
		equip_btn.text = "Equip"
		equip_btn.custom_minimum_size = Vector2(64.0, 28.0)
		equip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		equip_btn.focus_mode = Control.FOCUS_ALL
		equip_btn.add_theme_font_size_override("font_size", 12)
		var blocked_reason: String = _equip_blocked_reason(raw_entry, item_def, fallen)
		equip_btn.disabled = blocked_reason != ""
		equip_btn.tooltip_text = blocked_reason
		equip_btn.pressed.connect(_on_bag_equip_pressed.bind(bag_index))
		equip_btn.focus_entered.connect(_on_control_focused.bind(equip_btn))
		UiScreen.wire_press_feedback(equip_btn)
		hbox.add_child(equip_btn)
		_loadout_equip_buttons.append(equip_btn)

	var store_btn: Button = Button.new()
	store_btn.text = "Store"
	store_btn.custom_minimum_size = Vector2(64.0, 28.0)
	store_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	store_btn.focus_mode = Control.FOCUS_ALL
	store_btn.add_theme_font_size_override("font_size", 12)
	store_btn.disabled = fallen
	store_btn.pressed.connect(_on_bag_store_pressed.bind(bag_index))
	store_btn.focus_entered.connect(_on_control_focused.bind(store_btn))
	UiScreen.wire_press_feedback(store_btn)
	hbox.add_child(store_btn)
	_loadout_store_buttons.append(store_btn)

	return row


func _format_item_detail(def: ItemDef, uses_text: String = "") -> String:
	if def == null:
		return "Item"
	if uses_text == "":
		uses_text = _format_uses(def)
	if def.is_consumable():
		return "Consumable  •  Uses: %s" % uses_text
	if def.is_staff():
		var heal: int = int(def.effect.get("base_heal", def.might))
		return "Healing Staff  •  Heal %d  •  Uses: %s" % [heal, uses_text]
	if def.is_weapon():
		var category: String = def.weapon_category.capitalize() if def.weapon_category != "" else "Weapon"
		return "%s  •  Mt %d  •  Hit %d  •  Uses: %s" % [
			category, def.might, def.hit, uses_text
		]
	return def.item_type.capitalize() if def.item_type != "" else "Item"


func _format_uses(def: ItemDef) -> String:
	if def == null:
		return "0"
	if def.is_infinite_uses():
		return "Infinite"
	return str(maxi(0, def.max_uses))


## Remaining uses of one owned copy, e.g. "4/25".
func _format_entry_uses(entry: Variant, def: ItemDef) -> String:
	if def == null or def.is_infinite_uses() or not (entry is Dictionary and (entry as Dictionary).has("uses")):
		return _format_uses(def)
	var uses: int = _variant_to_int((entry as Dictionary)["uses"], def.max_uses)
	if uses < 0:
		return "Infinite"
	return "%d/%d%s" % [uses, def.max_uses, " (broken)" if uses == 0 else ""]


func _format_equipped_item(item_id: String, entry: Variant) -> String:
	var def: ItemDef = _registry.get_item_def(item_id) if _registry != null and item_id != "" else null
	if def == null or def.is_infinite_uses():
		return _resolve_item_display_name(item_id)
	return "%s (%s)" % [_resolve_item_display_name(item_id), _format_entry_uses(entry, def)]


func _get_missing_item_names(entry: Variant) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if not (entry is Dictionary) or not ((entry as Dictionary).get("missing_content", null) is Dictionary):
		return names
	var missing: Dictionary = (entry as Dictionary)["missing_content"] as Dictionary
	var items: Array = []
	if missing.get("equipment", null) is Dictionary:
		items.append_array((missing["equipment"] as Dictionary).values())
	if missing.get("bag", null) is Array:
		items.append_array(missing["bag"] as Array)
	for item: Variant in items:
		names.append(_resolve_item_display_name(_extract_convoy_item_id(item)))
	return names


## Why the selected unit cannot equip this bag item, or "" when it can.
func _equip_blocked_reason(entry: Variant, def: ItemDef, fallen: bool) -> String:
	if fallen:
		return "Fallen units cannot change equipment"
	if not def.is_infinite_uses() and entry is Dictionary and _variant_to_int((entry as Dictionary).get("uses", -1), -1) == 0:
		return "This item is broken"
	if not def.is_weapon() or _registry == null:
		return ""
	var unit_entry: Variant = _find_roster_entry(_selected_character_id)
	var class_id: String = _read_entry_string(unit_entry, ["active_class_id", "class_id"], "")
	var class_def: ClassDef = _registry.get_class_def(class_id) if class_id != "" else null
	if class_def == null or class_def.can_use_weapon(def.weapon_category):
		return ""
	return "%s cannot wield %s weapons" % [class_def.name, def.weapon_category.capitalize()]


func _fallback_item_price(def: ItemDef) -> int:
	if def == null:
		return 100
	if def.has_method("get_shop_price"):
		var shop_price: Variant = def.call("get_shop_price")
		if (shop_price is int or shop_price is float) and int(shop_price) >= 0:
			return int(shop_price)
	if def.is_consumable():
		return 200 + maxi(1, def.max_uses) * 50
	if def.is_staff():
		return 400 + maxi(0, def.might) * 10 + maxi(0, def.max_uses) * 5
	if def.is_weapon():
		var price: int = 300 + maxi(0, def.might) * 10
		if def.is_infinite_uses():
			price += 150
		return price
	var bonus_total: int = 0
	for stat_key: Variant in def.stat_bonuses.keys():
		bonus_total += absi(int(def.stat_bonuses[stat_key]))
	return 400 + bonus_total * 50


func _read_shop_catalog() -> void:
	var raw_lookup: Dictionary = _lookup_campaign(
		["shop_item_ids", "shop_items", "shop", "buyable_items", "armory"],
		["get_shop_item_ids", "get_shop_items", "list_shop_items", "get_shop_catalog"]
	)
	if not bool(raw_lookup.get("found", false)):
		_derive_shop_from_registry()
		return

	var raw: Variant = raw_lookup.get("value", null)
	if raw is Dictionary:
		var catalog: Dictionary = raw as Dictionary
		for key: Variant in catalog.keys():
			var item_id: String = String(key)
			if item_id == "" or _shop_item_ids.has(item_id):
				continue
			var entry_val: Variant = catalog[key]
			_shop_item_ids.append(item_id)
			if entry_val is Dictionary:
				_capture_shop_entry_price(item_id, entry_val as Dictionary)
			elif entry_val is int or entry_val is float:
				_shop_prices[item_id] = maxi(0, int(entry_val))
	elif raw is Array:
		for entry: Variant in (raw as Array):
			_append_shop_entry(entry)
	elif raw is PackedStringArray:
		for item_var: Variant in (raw as PackedStringArray):
			_append_shop_entry(String(item_var))
	elif raw is String:
		_append_shop_entry(String(raw))

	if _shop_item_ids.is_empty():
		_derive_shop_from_registry()


func _append_shop_entry(entry: Variant) -> void:
	if entry is String or entry is StringName:
		var item_id: String = String(entry).strip_edges()
		if item_id != "" and not _shop_item_ids.has(item_id):
			_shop_item_ids.append(item_id)
		return
	if entry is Dictionary:
		var entry_dict: Dictionary = entry as Dictionary
		var item_id: String = String(entry_dict.get("item_id", entry_dict.get("id", ""))).strip_edges()
		if item_id == "" or _shop_item_ids.has(item_id):
			return
		_shop_item_ids.append(item_id)
		_capture_shop_entry_price(item_id, entry_dict)
		return
	if entry is Object:
		var item_id: String = _read_object_string(entry as Object, ["item_id", "id"], "")
		if item_id != "" and not _shop_item_ids.has(item_id):
			_shop_item_ids.append(item_id)


func _capture_shop_entry_price(item_id: String, entry: Dictionary) -> void:
	for price_key: String in ["price", "buy_price", "cost", "gold"]:
		if entry.has(price_key):
			var raw_price: Variant = entry[price_key]
			if raw_price is int or raw_price is float:
				_shop_prices[item_id] = maxi(0, int(raw_price))
				return


func _derive_shop_from_registry() -> void:
	if _registry == null:
		return
	for item_var: Variant in _registry.list_ids("items"):
		var item_id: String = String(item_var)
		var def: ItemDef = _registry.get_item_def(item_id)
		if def == null:
			continue
		if def.is_weapon() or def.is_staff() or def.is_consumable():
			if not _shop_item_ids.has(item_id):
				_shop_item_ids.append(item_id)


func _get_item_price(item_id: String, def: ItemDef) -> int:
	if _shop_prices.has(item_id):
		return maxi(0, int(_shop_prices[item_id]))
	if _campaign != null and not (_campaign is Dictionary):
		for method_name: String in [
			"get_item_price",
			"get_buy_price",
			"get_shop_price",
			"get_price",
		]:
			var call_res: Dictionary = _call_campaign_one_arg(method_name, item_id)
			if bool(call_res.get("ok", false)):
				var value: Variant = call_res.get("value", null)
				if (value is int or value is float) and int(value) >= 0:
					return int(value)
	var prices_lookup: Dictionary = _lookup_campaign(
		["prices", "item_prices", "shop_prices", "buy_prices"],
		[]
	)
	if bool(prices_lookup.get("found", false)):
		var raw_prices: Variant = prices_lookup.get("value", null)
		if raw_prices is Dictionary:
			var price_map: Dictionary = raw_prices as Dictionary
			if price_map.has(item_id):
				var raw_price: Variant = price_map[item_id]
				if raw_price is int or raw_price is float:
					return maxi(0, int(raw_price))
	return _fallback_item_price(def)


func _read_campaign_gold() -> int:
	var lookup: Dictionary = _lookup_campaign(
		["gold", "funds", "campaign_gold", "display_gold", "current_gold"],
		["get_gold", "get_displayed_gold", "get_campaign_gold", "get_funds"]
	)
	if not bool(lookup.get("found", false)):
		return 0
	return maxi(0, _variant_to_int(lookup.get("value", 0), 0))


func _read_campaign_enabled() -> bool:
	var lookup: Dictionary = _lookup_campaign(
		["campaign_enabled", "campaign_mode_enabled", "campaign_mode", "is_campaign_mode", "enabled"],
		["is_campaign_enabled", "is_campaign_mode", "get_campaign_enabled", "get_campaign_mode", "is_campaign_active"]
	)
	if not bool(lookup.get("found", false)):
		return false
	return _variant_to_bool(lookup.get("value", false), false)


func _read_campaign_defeat_mode() -> String:
	var lookup: Dictionary = _lookup_campaign(
		["defeat_mode", "death_mode", "mode"],
		["get_defeat_mode", "get_death_mode"]
	)
	if not bool(lookup.get("found", false)):
		return DEFAULT_DEFEAT_MODE
	return _normalize_defeat_mode(String(lookup.get("value", DEFAULT_DEFEAT_MODE)))


func _read_convoy_entries() -> Array:
	var lookup: Dictionary = _lookup_campaign(
		["convoy", "convoy_items", "stored_items", "storage", "supply_convoy"],
		["get_convoy", "get_convoy_items", "list_convoy", "get_storage_items"]
	)
	if not bool(lookup.get("found", false)):
		return []
	return _normalize_convoy_collection(lookup.get("value", null))


func _normalize_convoy_collection(raw: Variant) -> Array:
	var entries: Array = []
	if raw is Array:
		for entry: Variant in (raw as Array):
			entries.append(entry)
	elif raw is PackedStringArray:
		for entry_var: Variant in (raw as PackedStringArray):
			entries.append(String(entry_var))
	elif raw is Dictionary:
		var dict: Dictionary = raw as Dictionary
		for key: Variant in dict.keys():
			var key_id: String = String(key)
			var val: Variant = dict[key]
			if val is int or val is float:
				var count: int = maxi(0, int(val))
				for _i: int in range(count):
					entries.append(key_id)
			elif val is Dictionary:
				var entry_dict: Dictionary = (val as Dictionary).duplicate(true)
				if not entry_dict.has("item_id") and not entry_dict.has("id"):
					entry_dict["item_id"] = key_id
				var count: int = maxi(1, _variant_to_int(entry_dict.get("count", 1), 1))
				for _i: int in range(count):
					entries.append(entry_dict)
			elif val is String:
				entries.append(String(val))
			elif key_id != "":
				entries.append(key_id)
	elif raw is String:
		var trimmed: String = (raw as String).strip_edges()
		if trimmed != "":
			entries.append(trimmed)
	return entries


func _read_roster_entries() -> Array:
	var lookup: Dictionary = _lookup_campaign(
		["roster", "roster_units", "carried_units", "carried_roster", "party", "units", "roster_summary"],
		["get_roster", "get_roster_units", "get_carried_roster", "get_roster_summary", "get_party"]
	)
	if not bool(lookup.get("found", false)):
		return []
	var raw: Variant = lookup.get("value", null)
	var entries: Array = []
	if raw is Array:
		for entry: Variant in (raw as Array):
			entries.append(entry)
	elif raw is Dictionary:
		var dict: Dictionary = raw as Dictionary
		for key: Variant in dict.keys():
			var key_id: String = String(key)
			var val: Variant = dict[key]
			if val is Dictionary:
				var entry_dict: Dictionary = (val as Dictionary).duplicate(true)
				if not entry_dict.has("character_id") and not entry_dict.has("unit_id") and not entry_dict.has("id"):
					entry_dict["character_id"] = key_id
				entries.append(entry_dict)
			elif val is String:
				entries.append({"character_id": String(val)})
			elif val is Object:
				entries.append(val)
			elif key_id != "":
				entries.append(key_id)
	elif raw is String:
		if (raw as String).strip_edges() != "":
			entries.append(raw)
	return entries


func _resolve_roster_name(entry: Variant) -> String:
	var raw_name: String = _read_entry_string(entry, ["display_name", "name"], "")
	if raw_name != "":
		return raw_name
	var char_id: String = _read_entry_string(entry, ["character_id", "char_id", "unit_id", "id"], "")
	if char_id != "":
		if _registry != null:
			var char_def: CharacterDef = _registry.get_character_def(char_id)
			if char_def != null and char_def.name != "":
				return char_def.name
		return char_id.capitalize()
	if entry is String and (entry as String) != "":
		var fallback_id: String = entry as String
		if _registry != null:
			var fallback_def: CharacterDef = _registry.get_character_def(fallback_id)
			if fallback_def != null and fallback_def.name != "":
				return fallback_def.name
		return fallback_id.capitalize()
	return "Unknown Unit"


func _resolve_roster_class(entry: Variant) -> String:
	var raw_class_name: String = _read_entry_string(entry, ["class_name"], "")
	if raw_class_name != "":
		return raw_class_name
	var class_id: String = _read_entry_string(entry, ["class_id", "active_class_id", "class"], "")
	if class_id == "":
		var char_id: String = _read_entry_string(entry, ["character_id", "char_id", "unit_id", "id"], "")
		if char_id != "" and _registry != null:
			var char_def: CharacterDef = _registry.get_character_def(char_id)
			if char_def != null:
				class_id = char_def.starting_class_id
	if class_id != "":
		if _registry != null:
			var class_def: ClassDef = _registry.get_class_def(class_id)
			if class_def != null and class_def.name != "":
				return class_def.name
		return class_id.capitalize()
	return "Unknown Class"


func _extract_convoy_item_id(entry: Variant) -> String:
	if entry is String or entry is StringName:
		return String(entry).strip_edges()
	if entry is Dictionary:
		var entry_dict: Dictionary = entry as Dictionary
		for key: String in ["item_id", "id", "item"]:
			if entry_dict.has(key) and entry_dict[key] != null:
				var text: String = String(entry_dict[key]).strip_edges()
				if text != "":
					return text
		return ""
	if entry is Object:
		return _read_object_string(entry as Object, ["item_id", "id"], "")
	return ""


func _extract_roster_character_id(entry: Variant) -> String:
	if entry is String or entry is StringName:
		return String(entry).strip_edges()
	if entry == null:
		return ""
	return _read_entry_string(entry, ["character_id", "char_id", "unit_id", "id"], "")


func _read_merged_roster_entries() -> Array:
	var merged: Array = []
	var seen: Dictionary = {}
	for entry: Variant in _read_roster_entries():
		var char_id: String = _extract_roster_character_id(entry)
		if char_id != "":
			if seen.has(char_id):
				continue
			seen[char_id] = true
		merged.append(entry)

	if _registry != null:
		for raw_id: Variant in _registry.list_ids("characters"):
			var char_id: String = String(raw_id).strip_edges()
			if char_id == "" or seen.has(char_id):
				continue
			var char_def: CharacterDef = _registry.get_character_def(char_id)
			if char_def == null:
				continue
			if char_def.faction.strip_edges().to_lower() != "player":
				continue
			seen[char_id] = true
			merged.append({
				"character_id": char_id,
				"display_name": char_def.name,
				"level": 1,
				"class_id": char_def.starting_class_id,
				"active_class_id": char_def.starting_class_id,
				"fallen": false,
			})
	return merged


func _find_roster_entry(character_id: String) -> Variant:
	if character_id == "":
		return null
	for entry: Variant in _roster_entries:
		if _extract_roster_character_id(entry) == character_id:
			return entry
	return null


func _resolve_selected_character_id() -> void:
	var ids: Array[String] = []
	var first_living: String = ""
	var first_any: String = ""
	for entry: Variant in _roster_entries:
		var char_id: String = _extract_roster_character_id(entry)
		if char_id == "":
			continue
		ids.append(char_id)
		if first_any == "":
			first_any = char_id
		if first_living == "" and not _is_entry_fallen(entry):
			first_living = char_id
	if _selected_character_id != "" and ids.has(_selected_character_id):
		return
	_selected_character_id = first_living if first_living != "" else first_any


func _is_entry_fallen(entry: Variant) -> bool:
	var fallen: bool = _read_entry_bool(entry, ["fallen", "dead", "is_fallen", "is_dead"], false)
	return _displayed_defeat_mode == "permadeath" and fallen


func _is_selected_character_fallen() -> bool:
	var entry: Variant = _find_roster_entry(_selected_character_id)
	if entry == null:
		return false
	return _is_entry_fallen(entry)


func _get_bag_capacity() -> int:
	if _registry != null:
		var ruleset: RulesetDef = _registry.get_ruleset()
		if ruleset != null:
			return maxi(1, ruleset.bag_capacity)
	return 6


func _refresh_loadout_bonds_label() -> void:
	if _loadout_bonds_label == null:
		return
	var bonds_text: String = get_selected_character_bonds_text()
	_loadout_bonds_label.text = bonds_text
	_loadout_bonds_label.visible = bonds_text != ""


func _read_character_bonds(character_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var target: String = character_id.strip_edges()
	if target == "" or _campaign == null:
		return result
	if _campaign is Object:
		var obj: Object = _campaign as Object
		var read_method_list: bool = false
		if obj.has_method("get_character_bonds"):
			var raw_bonds_list: Variant = obj.call("get_character_bonds", target)
			if raw_bonds_list is Array:
				read_method_list = true
				for raw_entry: Variant in (raw_bonds_list as Array):
					_append_bond_entry_from_variant(raw_entry, result)
		if not read_method_list and _object_has_property(obj, "bonds"):
			var raw_bonds: Variant = obj.get("bonds")
			_append_bonds_from_dict(raw_bonds, target, result)
	elif _campaign is Dictionary:
		var campaign_dict: Dictionary = _campaign as Dictionary
		if campaign_dict.has("bonds"):
			_append_bonds_from_dict(campaign_dict.get("bonds", null), target, result)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_points: int = int(a.get("points", 0))
		var b_points: int = int(b.get("points", 0))
		if a_points != b_points:
			return a_points > b_points
		return String(a.get("partner_id", "")) < String(b.get("partner_id", ""))
	)
	return result


func _append_bond_entry_from_variant(raw: Variant, out: Array[Dictionary]) -> void:
	if not (raw is Dictionary):
		return
	var entry: Dictionary = raw as Dictionary
	var partner_id: String = String(
		entry.get("partner_id", entry.get("character_id", entry.get("id", "")))
	).strip_edges()
	var partner_name: String = String(entry.get("partner_name", entry.get("name", ""))).strip_edges()
	if partner_id == "" and partner_name == "":
		return
	var points: int = maxi(0, _variant_to_int(entry.get("points", entry.get("value", 0)), 0))
	var rank: String = String(entry.get("rank", "")).strip_edges()
	if rank == "" and points > 0:
		rank = CampaignManager.rank_for_points(points)
	out.append({
		"partner_id": partner_id,
		"partner_name": partner_name,
		"points": points,
		"rank": rank,
	})


func _append_bonds_from_dict(raw_bonds: Variant, target: String, out: Array[Dictionary]) -> void:
	if not (raw_bonds is Dictionary):
		return
	var bonds_dict: Dictionary = raw_bonds as Dictionary
	for raw_key: Variant in bonds_dict.keys():
		var key_text: String = String(raw_key).strip_edges()
		var parts: PackedStringArray = key_text.split("|")
		if parts.size() != 2:
			continue
		var first: String = parts[0].strip_edges()
		var second: String = parts[1].strip_edges()
		var partner: String = ""
		if first == target:
			partner = second
		elif second == target:
			partner = first
		else:
			continue
		if partner == "":
			continue
		var val: Variant = bonds_dict[raw_key]
		var points: int = 0
		var rank: String = ""
		if val is Dictionary:
			var val_dict: Dictionary = val as Dictionary
			points = maxi(0, _variant_to_int(val_dict.get("points", val_dict.get("value", 0)), 0))
			rank = String(val_dict.get("rank", "")).strip_edges()
		else:
			points = maxi(0, _variant_to_int(val, 0))
		if points <= 0 and rank == "":
			continue
		if rank == "" and points > 0:
			rank = CampaignManager.rank_for_points(points)
		out.append({
			"partner_id": partner,
			"partner_name": "",
			"points": points,
			"rank": rank,
		})


func _format_character_bonds_text(entries: Array[Dictionary]) -> String:
	if entries.is_empty():
		return ""
	var chips: Array[String] = []
	for entry: Dictionary in entries:
		chips.append(_format_character_bond_chip(entry))
	if chips.is_empty():
		return ""
	return "Bonds: %s" % " • ".join(chips)


func _format_character_bond_chip(entry: Dictionary) -> String:
	var partner_id: String = String(entry.get("partner_id", "")).strip_edges()
	var partner_name: String = String(entry.get("partner_name", "")).strip_edges()
	if partner_name == "" and partner_id != "" and _registry != null:
		var char_def: CharacterDef = _registry.get_character_def(partner_id)
		if char_def != null and not char_def.name.is_empty():
			partner_name = char_def.name
	if partner_name == "" and partner_id != "":
		partner_name = partner_id.capitalize()
	if partner_name == "":
		partner_name = "Unknown"
	var points: int = int(entry.get("points", 0))
	var rank: String = String(entry.get("rank", "")).strip_edges()
	if rank != "":
		return "%s (%s)" % [partner_name, rank]
	if points > 0:
		return "%s (%d)" % [partner_name, points]
	return partner_name


func _get_selected_unit_equipment() -> Dictionary:
	var result: Dictionary = {}
	var entry: Variant = _find_roster_entry(_selected_character_id)
	var has_entry_equipment: bool = false
	if entry is Dictionary:
		var entry_dict: Dictionary = entry as Dictionary
		var raw_equipment: Variant = entry_dict.get("equipment", null)
		if raw_equipment is Dictionary:
			has_entry_equipment = true
			var equipment_dict: Dictionary = raw_equipment as Dictionary
			for slot_key: Variant in equipment_dict.keys():
				result[String(slot_key)] = equipment_dict[slot_key]
	if not has_entry_equipment and _registry != null and _selected_character_id != "":
		var char_def: CharacterDef = _registry.get_character_def(_selected_character_id)
		if char_def != null:
			for slot_key: Variant in char_def.starting_equipment.keys():
				result[String(slot_key)] = String(char_def.starting_equipment[slot_key])
	return result


func _get_selected_unit_bag_entries() -> Array:
	var entries: Array = []
	var entry: Variant = _find_roster_entry(_selected_character_id)
	var has_entry_bag: bool = false
	if entry is Dictionary:
		var entry_dict: Dictionary = entry as Dictionary
		var raw_bag: Variant = entry_dict.get("bag", null)
		if raw_bag is Array:
			has_entry_bag = true
			for raw_entry: Variant in (raw_bag as Array):
				entries.append(raw_entry)
	if not has_entry_bag and _registry != null and _selected_character_id != "":
		var char_def: CharacterDef = _registry.get_character_def(_selected_character_id)
		if char_def != null:
			for bag_item_id: String in char_def.starting_bag:
				if bag_item_id.strip_edges() != "":
					var bag_item_def: ItemDef = _registry.get_item_def(bag_item_id)
					entries.append({
						"item_id": bag_item_id,
						"uses": bag_item_def.max_uses if bag_item_def != null else -1,
					})
	return entries


func _can_give_convoy_to_selected() -> bool:
	if _selected_character_id == "":
		return false
	if _is_selected_character_fallen():
		return false
	return _selected_bag_entries.size() < _get_bag_capacity()


func _give_disabled_reason() -> String:
	if _selected_character_id == "":
		return "Select a roster unit first"
	if _is_selected_character_fallen():
		return "Fallen units cannot receive items"
	return "Selected unit's bag is full"


func _resolve_item_display_name(item_id: String) -> String:
	var clean_id: String = item_id.strip_edges()
	if clean_id == "":
		return "—"
	if _registry != null:
		var def: ItemDef = _registry.get_item_def(clean_id)
		if def != null and def.name != "":
			return def.name
	return clean_id.capitalize()


func _focus_default() -> void:
	if not _ui_built:
		return
	_rebuild_focus_ring()
	if _focus_ring.is_empty():
		return
	var target: Control = _focus_ring[0]
	if _focused_control != null and is_instance_valid(_focused_control) and _focus_ring.has(_focused_control):
		target = _focused_control
	_focused_control = target
	if target.is_inside_tree() and target.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(target)


func _rebuild_focus_ring() -> void:
	if not _ui_built:
		return
	_focus_ring.clear()
	_header_controls.clear()
	_shop_focus_controls.clear()
	_convoy_focus_controls.clear()

	for ctrl: Control in [_campaign_btn, _defeat_btn, _reset_btn]:
		if ctrl != null and is_instance_valid(ctrl):
			_header_controls.append(ctrl)
			_focus_ring.append(ctrl)

	for item_id: String in _shop_item_ids:
		var buy_btn: Button = _buy_buttons_by_id.get(item_id) as Button
		if buy_btn != null and is_instance_valid(buy_btn) and not buy_btn.disabled:
			_shop_focus_controls.append(buy_btn)
			_focus_ring.append(buy_btn)

	for give_btn: Button in _give_buttons:
		if give_btn != null and is_instance_valid(give_btn) and not give_btn.disabled:
			_convoy_focus_controls.append(give_btn)
			_focus_ring.append(give_btn)

	for sell_btn: Button in _sell_buttons:
		if sell_btn != null and is_instance_valid(sell_btn) and not sell_btn.disabled:
			_convoy_focus_controls.append(sell_btn)
			_focus_ring.append(sell_btn)

	for roster_btn: Button in _roster_buttons:
		if roster_btn != null and is_instance_valid(roster_btn) and not roster_btn.disabled:
			_convoy_focus_controls.append(roster_btn)
			_focus_ring.append(roster_btn)

	for equip_btn: Button in _loadout_equip_buttons:
		if equip_btn != null and is_instance_valid(equip_btn) and not equip_btn.disabled:
			_convoy_focus_controls.append(equip_btn)
			_focus_ring.append(equip_btn)

	for store_btn: Button in _loadout_store_buttons:
		if store_btn != null and is_instance_valid(store_btn) and not store_btn.disabled:
			_convoy_focus_controls.append(store_btn)
			_focus_ring.append(store_btn)

	if _close_btn != null and is_instance_valid(_close_btn):
		_focus_ring.append(_close_btn)

	if _focused_control != null and not _focus_ring.has(_focused_control):
		_focused_control = null


func _get_current_focus() -> Control:
	for ctrl: Control in _focus_ring:
		if ctrl != null and is_instance_valid(ctrl) and ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	if _focused_control != null and is_instance_valid(_focused_control) and _focus_ring.has(_focused_control):
		return _focused_control
	if not _focus_ring.is_empty():
		return _focus_ring[0]
	return null


func _set_focus_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	_focused_control = ctrl
	if _shop_focus_controls.has(ctrl) and _shop_scroll != null and ctrl.is_inside_tree():
		_shop_scroll.ensure_control_visible(ctrl)
	elif _convoy_focus_controls.has(ctrl) and _convoy_scroll != null and ctrl.is_inside_tree():
		_convoy_scroll.ensure_control_visible(ctrl)
	if ctrl.is_inside_tree() and ctrl.focus_mode != Control.FOCUS_NONE:
		ctrl.grab_focus()


func _shift_focus(step: int) -> void:
	if _focus_ring.is_empty():
		return
	var current: Control = _get_current_focus()
	var idx: int = _focus_ring.find(current)
	var next_idx: int = 0
	if idx >= 0:
		next_idx = (idx + step + _focus_ring.size()) % _focus_ring.size()
	else:
		next_idx = 0 if step >= 0 else _focus_ring.size() - 1
	_set_focus_control(_focus_ring[next_idx])


func _move_horizontal(direction: int) -> void:
	if _focus_ring.is_empty():
		return
	var current: Control = _get_current_focus()
	if current == null:
		_shift_focus(direction)
		return
	if _shop_focus_controls.has(current) and direction > 0:
		if not _convoy_focus_controls.is_empty():
			var shop_idx: int = _shop_focus_controls.find(current)
			_set_focus_control(_convoy_focus_controls[clampi(shop_idx, 0, _convoy_focus_controls.size() - 1)])
		return
	if _convoy_focus_controls.has(current) and direction < 0:
		if not _shop_focus_controls.is_empty():
			var convoy_idx: int = _convoy_focus_controls.find(current)
			_set_focus_control(_shop_focus_controls[clampi(convoy_idx, 0, _shop_focus_controls.size() - 1)])
		return
	if _header_controls.has(current):
		var header_idx: int = _header_controls.find(current)
		var next_idx: int = clampi(header_idx + direction, 0, _header_controls.size() - 1)
		_set_focus_control(_header_controls[next_idx])
		return
	_shift_focus(direction)


func _activate_focused() -> void:
	var target: Control = _get_current_focus()
	if target is Button:
		var btn: Button = target as Button
		if not btn.disabled:
			btn.pressed.emit()


func _on_control_focused(ctrl: Control) -> void:
	_focused_control = ctrl
	if _shop_focus_controls.has(ctrl) and _shop_scroll != null and ctrl.is_inside_tree():
		_shop_scroll.ensure_control_visible(ctrl)
	elif _convoy_focus_controls.has(ctrl) and _convoy_scroll != null and ctrl.is_inside_tree():
		_convoy_scroll.ensure_control_visible(ctrl)


func _on_campaign_toggle_pressed() -> void:
	_displayed_campaign_enabled = not _displayed_campaign_enabled
	_refresh_header()
	campaign_toggled.emit(_displayed_campaign_enabled)


func _on_defeat_toggle_pressed() -> void:
	_displayed_defeat_mode = (
		"permadeath" if _displayed_defeat_mode == "casual" else "casual"
	)
	_refresh_header()
	_rebuild_right_column()
	defeat_mode_toggled.emit(_displayed_defeat_mode)


func _on_buy_pressed(item_id: String) -> void:
	if item_id == "":
		return
	buy_item_requested.emit(item_id)


func _on_sell_pressed(convoy_index: int) -> void:
	if convoy_index < 0 or convoy_index >= _convoy_entries.size():
		return
	sell_convoy_requested.emit(convoy_index)


func _on_roster_row_pressed(character_id: String) -> void:
	select_character(character_id)


func _on_give_pressed(convoy_index: int) -> void:
	if _selected_character_id == "" or _is_selected_character_fallen():
		return
	if _selected_bag_entries.size() >= _get_bag_capacity():
		return
	if convoy_index < 0 or convoy_index >= _convoy_entries.size():
		return
	withdraw_convoy_requested.emit(_selected_character_id, convoy_index)


func _on_bag_equip_pressed(bag_index: int) -> void:
	if _selected_character_id == "" or _is_selected_character_fallen():
		return
	if bag_index < 0 or bag_index >= _selected_bag_entries.size():
		return
	equip_roster_item_requested.emit(_selected_character_id, bag_index)


func _on_bag_store_pressed(bag_index: int) -> void:
	if _selected_character_id == "" or _is_selected_character_fallen():
		return
	if bag_index < 0 or bag_index >= _selected_bag_entries.size():
		return
	deposit_bag_requested.emit(_selected_character_id, bag_index)


func _on_reset_pressed() -> void:
	reset_campaign_requested.emit()


func _on_close_pressed() -> void:
	closed.emit()


func _lookup_campaign(keys: Array[String], methods: Array[String]) -> Dictionary:
	if _campaign == null:
		return {"found": false, "value": null}
	if _campaign is Dictionary:
		var dict: Dictionary = _campaign as Dictionary
		for key: String in keys:
			if dict.has(key):
				return {"found": true, "value": dict[key]}
		return {"found": false, "value": null}
	if _campaign is Object:
		var obj: Object = _campaign as Object
		for method_name: String in methods:
			if obj.has_method(method_name):
				return {"found": true, "value": obj.call(method_name)}
		for key: String in keys:
			if _object_has_property(obj, key):
				return {"found": true, "value": obj.get(key)}
	return {"found": false, "value": null}


func _call_campaign_one_arg(method_name: String, arg: Variant) -> Dictionary:
	if _campaign == null or _campaign is Dictionary:
		return {"ok": false, "value": null}
	if not (_campaign is Object):
		return {"ok": false, "value": null}
	var obj: Object = _campaign as Object
	if not obj.has_method(method_name):
		return {"ok": false, "value": null}
	for method_info: Dictionary in obj.get_method_list():
		if String(method_info.get("name", "")) != method_name:
			continue
		var args_val: Variant = method_info.get("args", [])
		if args_val is Array and (args_val as Array).size() == 1:
			return {"ok": true, "value": obj.call(method_name, arg)}
		return {"ok": false, "value": null}
	return {"ok": false, "value": null}


func _object_has_property(obj: Object, property_name: String) -> bool:
	if obj == null:
		return false
	for prop_info: Dictionary in obj.get_property_list():
		if String(prop_info.get("name", "")) == property_name:
			return true
	return false


func _read_object_string(obj: Object, keys: Array[String], fallback: String) -> String:
	if obj == null:
		return fallback
	for key: String in keys:
		if _object_has_property(obj, key):
			var val: Variant = obj.get(key)
			if val != null:
				var text: String = String(val).strip_edges()
				if text != "":
					return text
	return fallback


func _read_entry_value(entry: Variant, keys: Array[String]) -> Dictionary:
	if entry == null:
		return {"found": false, "value": null}
	if entry is Dictionary:
		var dict: Dictionary = entry as Dictionary
		for key: String in keys:
			if dict.has(key):
				return {"found": true, "value": dict[key]}
		return {"found": false, "value": null}
	if entry is Object:
		var obj: Object = entry as Object
		for method_name: String in ["get_display_name", "get_name"]:
			if keys.has("display_name") or keys.has("name"):
				if obj.has_method(method_name):
					return {"found": true, "value": obj.call(method_name)}
		for key: String in keys:
			if _object_has_property(obj, key):
				return {"found": true, "value": obj.get(key)}
	return {"found": false, "value": null}


func _read_entry_string(entry: Variant, keys: Array[String], fallback: String) -> String:
	var lookup: Dictionary = _read_entry_value(entry, keys)
	if not bool(lookup.get("found", false)):
		return fallback
	var val: Variant = lookup.get("value", null)
	if val == null:
		return fallback
	var text: String = String(val).strip_edges()
	return text if text != "" else fallback


func _read_entry_int(entry: Variant, keys: Array[String], fallback: int) -> int:
	var lookup: Dictionary = _read_entry_value(entry, keys)
	if not bool(lookup.get("found", false)):
		return fallback
	return _variant_to_int(lookup.get("value", fallback), fallback)


func _read_entry_bool(entry: Variant, keys: Array[String], fallback: bool) -> bool:
	var lookup: Dictionary = _read_entry_value(entry, keys)
	if not bool(lookup.get("found", false)):
		return fallback
	return _variant_to_bool(lookup.get("value", fallback), fallback)


func _normalize_defeat_mode(raw: String) -> String:
	var normalized: String = raw.strip_edges().to_lower()
	if normalized == "permadeath" or normalized == "classic" or normalized == "hardcore":
		return "permadeath"
	return DEFAULT_DEFEAT_MODE


func _variant_to_int(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(value)
	if value is bool:
		return 1 if (value as bool) else 0
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_int():
			return text.to_int()
		if text.is_valid_float():
			return int(text.to_float())
	return fallback


func _variant_to_bool(value: Variant, fallback: bool) -> bool:
	if value is bool:
		return value as bool
	if value is int:
		return int(value) != 0
	if value is float:
		return not is_zero_approx(float(value))
	if value is String:
		var text: String = (value as String).strip_edges().to_lower()
		if text == "true" or text == "1" or text == "on" or text == "yes":
			return true
		if text == "false" or text == "0" or text == "off" or text == "no":
			return false
	return fallback


func _clear_container(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		container.remove_child(child)
		# A clicked row is still emitting its signal, so freeing it now can crash the game.
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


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


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.97, 0.97), UiScreen.MOTION_FAST)
