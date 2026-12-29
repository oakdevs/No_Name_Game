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

const PANEL_MIN_SIZE: Vector2 = Vector2(1240.0, 680.0)
## Width of the shop compared to the column beside it, whose rows have two buttons.
const SHOP_WIDTH_SHARE: float = 0.75
const CLOSE_BUTTON_WIDTH: float = 160.0
const ITEM_ICON_SIZE: float = 32.0
const MAX_NAME_WIDTH: float = 160.0
const DEFAULT_DEFEAT_MODE: String = "casual"
const MISSING_ITEM_REASON: String = "This item's data pack is not installed. It is kept until the pack is back."
const SELECTED_MARK: String = "►"

var _ui_built: bool = false
var _hint_label: TacticalUiTheme.HintBar = null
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
var _roster_marks_by_id: Dictionary = {}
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
	_hint_label.set_actions(config, active_device, [
		PackedStringArray(["move_up move_down move_left move_right", "Move"]),
		PackedStringArray(["confirm", "Select"]),
		PackedStringArray(["cancel", "Close"]),
	] as Array[PackedStringArray])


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


func on_skin_changed() -> void:
	if not _ui_built:
		return
	var hints: Array[PackedStringArray] = _hint_label.get_hints()
	var place: Dictionary = _get_focus_place()
	var shop_offset: Vector3 = _get_scroll_state(_shop_scroll)
	var convoy_offset: Vector3 = _get_scroll_state(_convoy_scroll)
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	_focused_control = null
	_build_ui()
	_hint_label.set_hints(hints)
	if _campaign != null or _registry != null:
		_refresh_header()
		_rebuild_shop()
		_rebuild_right_column()
	_focused_control = _find_focus_place(place)
	_rebuild_focus_ring()
	_set_scroll_state(_shop_scroll, shop_offset)
	_set_scroll_state(_convoy_scroll, convoy_offset)
	_show_focused_row_soon()


## Scrolls to the focused row in the next frame. New rows are focused before their layout, so
## until then the lists must not follow the focus, or they would lose their place.
func _show_focused_row_soon() -> void:
	if not is_inside_tree():
		return
	_shop_scroll.follow_focus = false
	_convoy_scroll.follow_focus = false
	if not get_tree().process_frame.is_connected(_show_focused_row):
		get_tree().process_frame.connect(_show_focused_row, CONNECT_ONE_SHOT)


func _show_focused_row() -> void:
	_shop_scroll.follow_focus = true
	_convoy_scroll.follow_focus = true
	if _focused_control == null:
		return
	_show_row_of(_focused_control, _shop_scroll, _shop_focus_controls)
	_show_row_of(_focused_control, _convoy_scroll, _convoy_focus_controls)


## The whole row, not only its focused button; for the first control also the heading above,
## if there is room for both.
func _show_row_of(ctrl: Control, scroll: ScrollContainer, controls: Array[Control]) -> void:
	if not scroll.is_ancestor_of(ctrl):
		return
	var row: Control = _get_row_of(ctrl)
	var height_above: float = row.global_position.y - (scroll.get_child(0) as Control).global_position.y
	if ctrl == controls[0] and height_above + row.size.y <= scroll.size.y:
		scroll.scroll_vertical = 0
	else:
		scroll.ensure_control_visible(row)


func configure(campaign: Variant, registry: DataRegistry) -> void:
	_campaign = campaign
	_registry = registry
	_focused_control = null
	_ensure_ui_built()
	_rebuild_all()
	_focus_default()


## Shows the changed campaign. The focus and the lists stay where they are.
func refresh() -> void:
	_ensure_ui_built()
	var place: Dictionary = _get_focus_place()
	_rebuild_all()
	_focused_control = _find_focus_place(place)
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
	var place: Dictionary = _get_focus_place()
	_selected_character_id = target
	if _roster_buttons.is_empty():
		_rebuild_right_column()
		return
	_selected_bag_entries = _get_selected_unit_bag_entries()
	_refresh_roster_highlight()
	_refresh_give_button_states()
	_rebuild_loadout_section()
	_rebuild_focus_ring()
	if _focused_control == null and not place.is_empty():
		_focused_control = _find_focus_place(place)
		_focus_default()


func _refresh_roster_highlight() -> void:
	for char_id: String in _roster_buttons_by_id:
		var row_btn: Button = _roster_buttons_by_id[char_id] as Button
		if row_btn == null or not is_instance_valid(row_btn):
			continue
		var selected: bool = char_id == _selected_character_id
		row_btn.set_pressed_no_signal(selected)
		(_roster_marks_by_id[char_id] as Label).text = SELECTED_MARK if selected else ""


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
	_build_ui()
	_rebuild_focus_ring()


## Builds the screen without its rows, replacing an earlier build.
func _build_ui() -> void:
	_clear_container(self)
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
	_panel.custom_minimum_size = PANEL_MIN_SIZE
	center.add_child(_panel)

	var root_column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	_panel.add_child(root_column)
	_build_header(root_column)
	_build_columns(root_column)
	_build_footer(root_column)


func _build_header(parent: VBoxContainer) -> void:
	var title_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	parent.add_child(title_row)

	_title_label = TacticalUiTheme.label("Campaign, armory & convoy", TacticalUiTheme.TEXT_TITLE)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title_label)

	var gold: HBoxContainer = TacticalUiTheme.gold_amount("0")
	gold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(gold)
	_gold_label = gold.get_node("Amount") as Label

	var settings_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	parent.add_child(settings_row)
	_campaign_btn = _make_button("Campaign mode: Off", _on_campaign_toggle_pressed)
	settings_row.add_child(_campaign_btn)
	_defeat_btn = _make_button("Defeat mode: Casual", _on_defeat_toggle_pressed)
	settings_row.add_child(_defeat_btn)
	for btn: Button in [_campaign_btn, _defeat_btn] as Array[Button]:
		btn.custom_minimum_size.x = _button_width(
			["Campaign mode: Off", "Defeat mode: Permadeath"], btn.theme_type_variation
		)


## width 0 lets the button share the free space of its row.
func _make_button(
	text: String,
	on_pressed: Callable,
	variation: StringName = TacticalUiTheme.BUTTON_SECONDARY,
	width: float = 0.0
) -> Button:
	var btn: Button = TacticalUiTheme.button(text, variation)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if width > 0.0:
		btn.size_flags_horizontal = Control.SIZE_FILL
		btn.custom_minimum_size.x = width
	btn.pressed.connect(on_pressed)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	btn.draw.connect(_sync_disabled_text.bind(btn))
	UiScreen.wire_press_feedback(btn)
	return btn


## Keeps the text of a disabled button readable while it still has the focus plate.
static func _sync_disabled_text(btn: Button) -> void:
	var on_plate: bool = btn.disabled and btn.has_focus(true)
	if on_plate == btn.has_theme_color_override("font_disabled_color"):
		return
	if on_plate:
		btn.add_theme_color_override("font_disabled_color", Color(TacticalUiTheme.ON_BONE, 0.7))
	else:
		btn.remove_theme_color_override("font_disabled_color")
	# A redraw asked for while drawing is dropped.
	btn.queue_redraw.call_deferred()


func _build_columns(parent: VBoxContainer) -> void:
	var body: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.PANEL_GAP)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(body)

	_shop_scroll = _make_scroll()
	_add_well(body, "Armory shop", "Weapons, healing staffs & consumables", SHOP_WIDTH_SHARE).add_child(_shop_scroll)
	var shop_section: VBoxContainer = _add_scroll_column(_shop_scroll, 0)
	_shop_empty_label = _add_note(shop_section, "No armory stock available.")
	_shop_list = _add_list(shop_section)

	_convoy_scroll = _make_scroll()
	_add_well(body, "Shared convoy & roster summary", "Items and units kept between battles", 1.0).add_child(_convoy_scroll)
	var sections: VBoxContainer = _add_scroll_column(_convoy_scroll, TacticalUiTheme.SPACE_L)
	var convoy_section: VBoxContainer = _add_section(sections, "Shared convoy")
	_convoy_empty_label = _add_note(convoy_section, "Convoy is empty.")
	_convoy_list = _add_list(convoy_section)

	var roster_section: VBoxContainer = _add_section(sections, "Roster summary")
	_roster_empty_label = _add_note(roster_section, "No carried-over roster units yet.")
	_roster_list = _add_list(roster_section)

	var loadout_section: VBoxContainer = _add_section(sections, "Selected unit loadout")
	_loadout_unit_label = TacticalUiTheme.paragraph("No unit selected.", TacticalUiTheme.TEXT_STRONG)
	loadout_section.add_child(_loadout_unit_label)
	_loadout_bonds_label = TacticalUiTheme.paragraph("")
	_loadout_bonds_label.name = "LoadoutBondsLabel"
	_loadout_bonds_label.visible = false
	loadout_section.add_child(_loadout_bonds_label)
	_loadout_equipped_label = TacticalUiTheme.paragraph("Weapon: —  •  Accessory: —")
	loadout_section.add_child(_loadout_equipped_label)

	var bag_section: VBoxContainer = _add_section(sections)
	_loadout_bag_header_label = TacticalUiTheme.label("Bag (0 / 6)", TacticalUiTheme.TEXT_STRONG)
	bag_section.add_child(_loadout_bag_header_label)
	_loadout_bag_empty_label = _add_note(bag_section, "Bag is empty.")
	_loadout_bag_list = _add_list(bag_section)


## One of the panels side by side. Returns the column below its heading.
func _add_well(parent: Container, heading: String, caption: String, share: float) -> VBoxContainer:
	var well: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	well.size_flags_stretch_ratio = share
	parent.add_child(well)

	var content: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	well.add_child(content)
	var head: VBoxContainer = TacticalUiTheme.column(0)
	content.add_child(head)
	head.add_child(_make_clipped_label(heading, TacticalUiTheme.TEXT_HEADING))
	head.add_child(_make_clipped_label(caption, TacticalUiTheme.TEXT_CAPTION))
	content.add_child(TacticalUiTheme.rule())
	return content


func _add_section(parent: Container, heading: String = "") -> VBoxContainer:
	var section: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	RowScroll.mark_rows(section)
	parent.add_child(section)
	if heading != "":
		section.add_child(TacticalUiTheme.label(heading, TacticalUiTheme.TEXT_LEAD))
	return section


## Shown while the list below it is empty.
func _add_note(parent: Container, text: String) -> Label:
	var note: Label = TacticalUiTheme.paragraph(text, TacticalUiTheme.TEXT_CAPTION)
	note.visible = false
	parent.add_child(note)
	return note


func _add_list(parent: Container) -> VBoxContainer:
	var list: VBoxContainer = TacticalUiTheme.column(0)
	RowScroll.mark_rows(list)
	parent.add_child(list)
	return list


## Takes the free width of its row and ends in "..." when that is too narrow.
static func _make_clipped_label(text: String, variation: StringName) -> Label:
	var lbl: Label = TacticalUiTheme.label(text, variation)
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl


func _build_footer(parent: VBoxContainer) -> void:
	var footer: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	parent.add_child(footer)

	# Down here, away from the switches: it cannot be taken back.
	_reset_btn = _make_button(
		"Reset campaign", _on_reset_pressed, TacticalUiTheme.BUTTON_SECONDARY, CLOSE_BUTTON_WIDTH
	)
	footer.add_child(_reset_btn)

	_hint_label = TacticalUiTheme.hint_bar()
	footer.add_child(_hint_label)
	update_control_hints(null, "")

	_close_btn = _make_button(
		"Close", _on_close_pressed, TacticalUiTheme.BUTTON_SECONDARY, CLOSE_BUTTON_WIDTH
	)
	footer.add_child(_close_btn)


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
		_gold_label.text = str(_displayed_gold)
	if _campaign_btn != null:
		_campaign_btn.text = "Campaign mode: %s" % ("On" if _displayed_campaign_enabled else "Off")
	if _defeat_btn != null:
		_defeat_btn.text = "Defeat mode: %s" % (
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

	var prices: Array[int] = []
	var buy_texts: Array[String] = []
	for item_id: String in _shop_item_ids:
		var price: int = _get_item_price(item_id, _get_item_def(item_id))
		prices.append(price)
		buy_texts.append("Buy %d G" % price)
	var buy_width: float = _button_width(buy_texts, TacticalUiTheme.BUTTON_SMALL)
	for i: int in range(_shop_item_ids.size()):
		_shop_list.add_child(_make_shop_row(_shop_item_ids[i], prices[i], buy_width))

	if _shop_empty_label != null:
		_shop_empty_label.visible = _shop_item_ids.is_empty()


func _make_shop_row(item_id: String, price: int, buy_width: float) -> VBoxContainer:
	var def: ItemDef = _get_item_def(item_id)
	var buy_btn: Button = _make_button(
		"Buy %d G" % price, _on_buy_pressed.bind(item_id), TacticalUiTheme.BUTTON_SMALL, buy_width
	)
	# The prices of the column end at the same place, like every other number.
	buy_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	buy_btn.disabled = _displayed_gold < price
	_buy_buttons_by_id[item_id] = buy_btn
	return _make_item_row(
		def.name if def != null and def.name != "" else item_id.capitalize(),
		_format_item_detail(def),
		_uses_text(_format_uses(def)),
		"",
		[buy_btn],
		IconLibrary.get_item_icon(def)
	)


## One item: name and details at the left, amounts right-aligned beside them, then the
## buttons. Every row of a list is given buttons of the same widths, so its columns line up.
func _make_item_row(
	item_name: String, detail: String, uses_text: String, value_text: String, buttons: Array[Control],
	icon: Texture2D = null
) -> VBoxContainer:
	var item_row: VBoxContainer = TacticalUiTheme.column(0)
	# The text starts where the text of the roster rows starts.
	var row_box: StyleBox = TacticalUiTheme.build_theme().get_stylebox("normal", TacticalUiTheme.BUTTON_LIST_ROW)
	var pad: MarginContainer = TacticalUiTheme.padding(
		int(row_box.get_margin(SIDE_LEFT)), TacticalUiTheme.SPACE_XS,
		int(row_box.get_margin(SIDE_RIGHT)), TacticalUiTheme.SPACE_XS
	)
	item_row.add_child(pad)
	item_row.add_child(TacticalUiTheme.rule())

	var columns: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	pad.add_child(columns)
	columns.add_child(TacticalUiTheme.icon_rect(icon, ITEM_ICON_SIZE))
	var text_lines: VBoxContainer = TacticalUiTheme.column(0)
	text_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(text_lines)
	text_lines.add_child(_make_text_line(
		item_name, TacticalUiTheme.TEXT_STRONG, uses_text, TacticalUiTheme.TEXT_NUMERIC
	))
	text_lines.add_child(_make_text_line(
		detail, TacticalUiTheme.TEXT_CAPTION, value_text, TacticalUiTheme.TEXT_CAPTION
	))
	for button: Control in buttons:
		columns.add_child(button)
	return item_row


static func _make_text_line(
	text: String, variation: StringName, amount: String, amount_variation: StringName
) -> HBoxContainer:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	line.add_child(_make_clipped_label(text, variation))
	if amount != "":
		line.add_child(TacticalUiTheme.label(amount, amount_variation))
	return line


func _get_item_def(item_id: String) -> ItemDef:
	return _registry.get_item_def(item_id) if _registry != null and item_id != "" else null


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
	_roster_marks_by_id.clear()
	_loadout_equip_buttons.clear()
	_loadout_store_buttons.clear()
	_convoy_entries = _read_convoy_entries()
	_roster_entries = _read_merged_roster_entries()
	_resolve_selected_character_id()
	_selected_bag_entries = _get_selected_unit_bag_entries()

	for i: int in range(_convoy_entries.size()):
		_convoy_list.add_child(_make_convoy_row(_convoy_entries[i], i))

	if _convoy_empty_label != null:
		_convoy_empty_label.visible = _convoy_entries.is_empty()

	_add_roster_rows()

	if _roster_empty_label != null:
		_roster_empty_label.visible = _roster_entries.is_empty()

	_rebuild_loadout_section()
	_rebuild_focus_ring()


func _make_convoy_row(entry: Variant, convoy_index: int) -> VBoxContainer:
	var item_id: String = _extract_convoy_item_id(entry)
	var def: ItemDef = _get_item_def(item_id)
	var display_name: String = def.name if def != null and def.name != "" else item_id.capitalize()
	if display_name == "":
		display_name = "Unknown Item"
	var buy_price: int = _get_item_price(item_id, def)
	var sell_price: int = maxi(1, int(floor(float(buy_price) * 0.5)))
	var is_missing: bool = _registry != null and def == null

	var give_btn: Button = _make_button(
		"Give", _on_give_pressed.bind(convoy_index), TacticalUiTheme.BUTTON_SMALL, _first_button_width()
	)
	give_btn.set_meta("missing_item", is_missing)
	give_btn.disabled = is_missing or not _can_give_convoy_to_selected()
	give_btn.tooltip_text = "Move this item into the selected unit's bag"
	if give_btn.disabled:
		give_btn.tooltip_text = MISSING_ITEM_REASON if is_missing else _give_disabled_reason()
	_give_buttons.append(give_btn)

	var sell_btn: Button = _make_button(
		"Sell", _on_sell_pressed.bind(convoy_index), TacticalUiTheme.BUTTON_SMALL, _second_button_width()
	)
	sell_btn.tooltip_text = "Sells for %d G, half its price" % sell_price
	sell_btn.disabled = is_missing
	if is_missing:
		sell_btn.tooltip_text = MISSING_ITEM_REASON
		sell_btn.set_meta("missing_item", true)
	_sell_buttons.append(sell_btn)

	if is_missing:
		return _make_item_row(display_name, "Its data pack is not installed", "", "", [give_btn, sell_btn])
	return _make_item_row(
		display_name,
		_format_item_detail(def),
		_uses_text(_format_entry_uses(entry, def)),
		"Sells for %d G" % sell_price,
		[give_btn, sell_btn],
		IconLibrary.get_item_icon(def)
	)


## The convoy and the bag share two button columns, so their widths fit the texts of both.
func _first_button_width() -> float:
	return _button_width(["Give", "Equip"], TacticalUiTheme.BUTTON_SMALL)


func _second_button_width() -> float:
	return _button_width(["Sell", "Store"], TacticalUiTheme.BUTTON_SMALL)


func _add_roster_rows() -> void:
	var unit_names: Array[String] = []
	var class_names: Array[String] = []
	var levels: Array[String] = []
	var any_fallen: bool = false
	for entry: Variant in _roster_entries:
		unit_names.append(_resolve_roster_name(entry))
		class_names.append(_resolve_roster_class(entry))
		levels.append("Lv %d" % maxi(1, _read_entry_int(entry, ["level", "lv"], 1)))
		any_fallen = any_fallen or _is_entry_fallen(entry)
	var mark_width: float = _widest([SELECTED_MARK], TacticalUiTheme.TEXT_LEAD)
	var name_width: float = minf(_widest(unit_names, TacticalUiTheme.TEXT_STRONG), MAX_NAME_WIDTH)
	var fallen_width: float = _widest(["Fallen"], TacticalUiTheme.TEXT_STRONG)
	var level_width: float = _widest(levels, TacticalUiTheme.TEXT_NUMERIC)

	for i: int in range(_roster_entries.size()):
		var entry: Variant = _roster_entries[i]
		var char_id: String = _extract_roster_character_id(entry)
		var row_btn: TacticalUiTheme.ListRow = TacticalUiTheme.list_row()
		row_btn.toggle_mode = char_id != ""
		row_btn.tooltip_text = "Select %s" % _resolve_roster_name(entry)
		row_btn.pressed.connect(_on_roster_row_pressed.bind(char_id))
		row_btn.focus_entered.connect(_on_control_focused.bind(row_btn))
		UiScreen.wire_press_feedback(row_btn)

		var mark: Label = row_btn.add_cell("", mark_width, TacticalUiTheme.TEXT_LEAD)
		row_btn.add_cell(unit_names[i], name_width, TacticalUiTheme.TEXT_STRONG)
		row_btn.add_cell(class_names[i], 0.0)
		if any_fallen:
			row_btn.add_cell(
				"Fallen" if _is_entry_fallen(entry) else "", fallen_width,
				TacticalUiTheme.TEXT_STRONG, HORIZONTAL_ALIGNMENT_LEFT, TacticalUiTheme.RED
			)
		row_btn.add_cell(levels[i], level_width, TacticalUiTheme.TEXT_NUMERIC, HORIZONTAL_ALIGNMENT_RIGHT)

		_roster_list.add_child(row_btn)
		_roster_buttons.append(row_btn)
		if char_id != "":
			_roster_buttons_by_id[char_id] = row_btn
			_roster_marks_by_id[char_id] = mark
	_refresh_roster_highlight()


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
			_loadout_bag_header_label.text = "Bag (0 / %d)" % bag_capacity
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
			"  •  Fallen" if fallen else "",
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
		_loadout_bag_header_label.text = "Bag (%d / %d)" % [
			_selected_bag_entries.size(),
			bag_capacity,
		]
	if _loadout_bag_empty_label != null:
		_loadout_bag_empty_label.visible = _selected_bag_entries.is_empty()

	for i: int in range(_selected_bag_entries.size()):
		_loadout_bag_list.add_child(_make_loadout_bag_row(_selected_bag_entries[i], i, fallen))


func _make_loadout_bag_row(raw_entry: Variant, bag_index: int, fallen: bool) -> VBoxContainer:
	var item_id: String = _extract_convoy_item_id(raw_entry)
	var item_def: ItemDef = _get_item_def(item_id)
	var buttons: Array[Control] = []

	if item_def != null and (item_def.is_weapon() or item_def.is_accessory()):
		var equip_btn: Button = _make_button(
			"Equip", _on_bag_equip_pressed.bind(bag_index), TacticalUiTheme.BUTTON_SMALL, _first_button_width()
		)
		var blocked_reason: String = _equip_blocked_reason(raw_entry, item_def, fallen)
		equip_btn.disabled = blocked_reason != ""
		equip_btn.tooltip_text = blocked_reason
		buttons.append(equip_btn)
		_loadout_equip_buttons.append(equip_btn)
	else:
		# Keeps the place of the missing button.
		var gap: Control = Control.new()
		gap.custom_minimum_size.x = _first_button_width()
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		buttons.append(gap)

	var store_btn: Button = _make_button(
		"Store", _on_bag_store_pressed.bind(bag_index), TacticalUiTheme.BUTTON_SMALL, _second_button_width()
	)
	store_btn.disabled = fallen
	buttons.append(store_btn)
	_loadout_store_buttons.append(store_btn)

	return _make_item_row(
		_resolve_item_display_name(item_id),
		_format_item_detail(item_def),
		_uses_text(_format_entry_uses(raw_entry, item_def)) if item_def != null else "",
		"",
		buttons,
		IconLibrary.get_item_icon(item_def)
	)


func _format_item_detail(def: ItemDef) -> String:
	if def == null:
		return "Item"
	if def.is_consumable():
		return "Consumable"
	if def.is_staff():
		return "Healing staff  •  Heal %d" % int(def.effect.get("base_heal", def.might))
	if def.is_weapon():
		var category: String = def.weapon_category.capitalize() if def.weapon_category != "" else "Weapon"
		return "%s  •  Mt %d  •  Hit %d" % [category, def.might, def.hit]
	return def.item_type.capitalize() if def.item_type != "" else "Item"


## Nothing for an item that never wears out.
static func _uses_text(uses: String) -> String:
	return "" if uses == "Infinite" else "Uses: %s" % uses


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

	for ctrl: Control in [_campaign_btn, _defeat_btn]:
		if ctrl != null and is_instance_valid(ctrl):
			_header_controls.append(ctrl)
			_focus_ring.append(ctrl)

	for item_id: String in _shop_item_ids:
		var buy_btn: Button = _buy_buttons_by_id.get(item_id) as Button
		if _can_hold_focus(buy_btn):
			_shop_focus_controls.append(buy_btn)
			_focus_ring.append(buy_btn)

	for give_btn: Button in _give_buttons:
		if _can_hold_focus(give_btn):
			_convoy_focus_controls.append(give_btn)
			_focus_ring.append(give_btn)

	for sell_btn: Button in _sell_buttons:
		if _can_hold_focus(sell_btn):
			_convoy_focus_controls.append(sell_btn)
			_focus_ring.append(sell_btn)

	for roster_btn: Button in _roster_buttons:
		if _can_hold_focus(roster_btn):
			_convoy_focus_controls.append(roster_btn)
			_focus_ring.append(roster_btn)

	for equip_btn: Button in _loadout_equip_buttons:
		if _can_hold_focus(equip_btn):
			_convoy_focus_controls.append(equip_btn)
			_focus_ring.append(equip_btn)

	for store_btn: Button in _loadout_store_buttons:
		if _can_hold_focus(store_btn):
			_convoy_focus_controls.append(store_btn)
			_focus_ring.append(store_btn)

	if _close_btn != null and is_instance_valid(_close_btn):
		_focus_ring.append(_close_btn)

	if _focused_control != null and not _focus_ring.has(_focused_control):
		_focused_control = null


## A button that its own action has disabled keeps the focus, so that pressing again does
## nothing instead of using the item next to it.
func _can_hold_focus(btn: Button) -> bool:
	return btn != null and is_instance_valid(btn) and (not btn.disabled or btn == _focused_control)


## The lists with buttons, from top to bottom; the shop is a column of its own.
func _get_lists() -> Array[VBoxContainer]:
	return [_shop_list, _convoy_list, _roster_list, _loadout_bag_list]


## What each row of a list shows, to find it again in a new list.
func _get_row_keys(list: VBoxContainer) -> Array:
	if list == _shop_list:
		return _shop_item_ids
	if list == _convoy_list:
		return _convoy_entries
	if list == _loadout_bag_list:
		return _selected_bag_entries
	return _roster_entries.map(_extract_roster_character_id)


## The row of a list that a button belongs to, or null.
func _get_row_of(ctrl: Control) -> Control:
	for list: VBoxContainer in _get_lists():
		if list.is_ancestor_of(ctrl):
			var row: Node = ctrl
			while row.get_parent() != list:
				row = row.get_parent()
			return row as Control
	return null


## The button in a column of a row, else another button of that row. Null for the rows of
## missing data packs, whose buttons never work.
static func _get_row_button(row: Control, column: int) -> Button:
	if row is Button:
		return row as Button
	var columns: Array[Node] = row.get_child(0).get_child(0).get_children()
	if column < columns.size():
		columns.push_front(columns[column])
	for cell: Node in columns:
		if cell is Button and not cell.get_meta("missing_item", false):
			return cell as Button
	return null


## The place of the focus, described so that it can be found after the rows are recreated.
func _get_focus_place() -> Dictionary:
	if _focused_control == null or not is_instance_valid(_focused_control):
		return {}
	var fixed_index: int = _get_fixed_controls().find(_focused_control)
	if fixed_index >= 0:
		return { "fixed": fixed_index }
	var row: Control = _get_row_of(_focused_control)
	if row == null:
		return {}
	var list: VBoxContainer = row.get_parent() as VBoxContainer
	var keys: Array = _get_row_keys(list)
	var index: int = row.get_index()
	return {
		"list": _get_lists().find(list),
		"index": index,
		"column": _focused_control.get_index(),
		"key": keys[index],
		"copies": keys.count(keys[index]),
		"copies_before": keys.slice(0, index).count(keys[index]),
	}


func _get_fixed_controls() -> Array[Control]:
	return [_campaign_btn, _defeat_btn, _reset_btn, _close_btn]


## The same button of the same item. If that item is gone, the row now in its place, else the
## nearest one above. An empty list passes the focus on to the lists above and below it.
func _find_focus_place(place: Dictionary) -> Control:
	if place.is_empty():
		return null
	if place.has("fixed"):
		return _get_fixed_controls()[int(place["fixed"])]
	var lists: Array[VBoxContainer] = _get_lists()
	var list_index: int = int(place["list"])
	var column: int = int(place["column"])
	var keys: Array = _get_row_keys(lists[list_index])
	var index: int = int(place["index"])
	# With fewer copies than before, the focused one is the one that went away.
	if keys.count(place["key"]) >= int(place["copies"]):
		index = keys.find(place["key"])
		for _copy: int in range(int(place["copies_before"])):
			index = keys.find(place["key"], index + 1)

	var rows: Array[Node] = _nearest_first(lists[list_index].get_children(), index)
	if list_index > 0:
		for above: int in range(list_index - 1, 0, -1):
			rows.append_array(_nearest_first(lists[above].get_children(), lists[above].get_child_count() - 1))
		for below: int in range(list_index + 1, lists.size()):
			rows.append_array(lists[below].get_children())
	for row: Node in rows:
		var btn: Button = _get_row_button(row as Control, column)
		if btn != null:
			return btn
	return null


## The row at index, or the last one, then those above it upwards, then those below it.
static func _nearest_first(rows: Array[Node], index: int) -> Array[Node]:
	var upwards: Array[Node] = rows.slice(0, index + 1)
	upwards.reverse()
	return upwards + rows.slice(index + 1)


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
	_show_focused_row_soon()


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


## Width of the widest text, for a column whose cells sit in separate rows.
static func _widest(texts: Array[String], variation: StringName) -> float:
	var width: float = 0.0
	for text: String in texts:
		width = maxf(width, TacticalUiTheme.text_width(text, variation))
	return ceilf(width * 0.5) * 2.0


## Width that fits every one of these button texts, so that a column of buttons is even.
static func _button_width(texts: Array[String], variation: StringName) -> float:
	var shared: Theme = TacticalUiTheme.build_theme()
	var frame: float = 0.0
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		frame = maxf(frame, shared.get_stylebox(state, variation).get_minimum_size().x)
	return _widest(texts, variation) + ceilf(frame)


## A scroll area for the rest of its column, with a gap between the rows and the scroll bar.
static func _make_scroll() -> ScrollContainer:
	var scroll: RowScroll = RowScroll.new()
	scroll.follow_focus = true
	var pad: MarginContainer = TacticalUiTheme.padding(0, 0, 0, 0)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	scroll.get_v_scroll_bar().visibility_changed.connect(_keep_off_scroll_bar.bind(scroll, pad))
	return scroll


static func _keep_off_scroll_bar(scroll: ScrollContainer, pad: MarginContainer) -> void:
	var gap: int = TacticalUiTheme.SPACE_S if scroll.get_v_scroll_bar().visible else 0
	pad.add_theme_constant_override("margin_right", gap)


## The column inside a scroll area made by _make_scroll().
static func _add_scroll_column(scroll: ScrollContainer, separation: int) -> VBoxContainer:
	var content: VBoxContainer = TacticalUiTheme.column(separation)
	scroll.get_child(0).add_child(content)
	return content


## Range, page and position of a list, to give its replacement the same place.
static func _get_scroll_state(scroll: ScrollContainer) -> Vector3:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	return Vector3(bar.max_value, bar.page, bar.value)


## Works before the new list has its first layout.
static func _set_scroll_state(scroll: ScrollContainer, state: Vector3) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.max_value = state.x
	bar.page = state.y
	bar.value = state.z


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.97, 0.97), UiScreen.MOTION_FAST)
