class_name InventoryPanel
extends UiScreen
## Equipment slots, bag and trade with adjacent allies. Every row reads icon, item, action, and
## all actions share one column with the Close button.
## Strictly read-only observer of UnitInstance / DataRegistry; emits intent signals only.

signal equip_weapon_requested(bag_index: int)
signal equip_gear_requested(slot_id: String, bag_index: int)
signal unequip_gear_requested(slot_id: String)
signal use_item_requested(bag_index: int)
signal trade_requested(partner_id: String, give_index: int, take_index: int)
signal closed()

const CONTENT_WIDTH: float = 872.0
## The item area has its height after this many frames at the latest.
const OPENING_FRAMES: int = 10
## Below this height the item area no longer shrinks to fit the screen.
const MIN_BODY_HEIGHT: float = 160.0
const ICON_SIZE: float = 32.0
const TRADE_ICON_SIZE: float = 32.0
const EMPTY_ICON_ALPHA: float = 0.3
const ENDS_TURN: String = "ends turn"
const COMPARED: Dictionary = { "atk": "Attack", "hit": "Hit", "crit": "Critical", "as": "Speed" }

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
var _fit_pending: bool = false

# View mode state ("inventory" | "trade")
var _active_mode: String = "inventory"
var _selected_partner_id: String = ""
var _selected_give_index: int = -1
var _selected_take_index: int = -1

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _mark_holder: HBoxContainer = null
var _unit_name_label: Label = null
var _unit_meta_label: Label = null
var _unit_load_label: Label = null
var _unit_load_warn_label: Label = null
var _unit_hp_label: Label = null

var _mode_tabs_hbox: HBoxContainer = null
var _inventory_tab_btn: Button = null
var _trade_tab_btn: Button = null

var _body_scroll: ScrollContainer = null
var _body_holder: MarginContainer = null
var _body: VBoxContainer = null

# Inventory view controls
var _inventory_view: VBoxContainer = null
var _equip_vbox: VBoxContainer = null
var _bag_count_label: Label = null
var _bag_vbox: VBoxContainer = null

# Trade view controls
var _trade_view: VBoxContainer = null
var _trade_partners_hbox: HBoxContainer = null
var _trade_left_title: Label = null
var _trade_right_title: Label = null
var _trade_left_count: Label = null
var _trade_right_count: Label = null
var _trade_left_vbox: VBoxContainer = null
var _trade_right_vbox: VBoxContainer = null
var _trade_swap_bar: HBoxContainer = null
var _trade_swap_btn: Button = null
var _trade_status_label: Label = null

# Footer controls
var _footer_hint_label: TacticalUiTheme.HintBar = null
var _input_config: InputConfig = null
var _input_device: String = InputRouter.DEVICE_KEYBOARD
var _close_btn: Button = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	resized.connect(_queue_fit)
	_align_actions()
	_fit_body()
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
	var entries: Array[PackedStringArray] = []
	if _input_device != InputRouter.DEVICE_MOUSE and not _adjacent_allies.is_empty():
		entries.append(PackedStringArray(["camera_rot_left camera_rot_right", "Switch tab"]))
	entries.append(PackedStringArray(["confirm", "Select"]))
	entries.append(PackedStringArray(["cancel", "Close"]))
	_footer_hint_label.set_actions(_input_config, _input_device, entries)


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
	_focus_default_control()
	_play_open_animation()
	_start_at_the_top()


func on_revealed() -> void:
	_focus_default_control()


## The shared theme has another look now: build the same content again with its colours.
func on_skin_changed() -> void:
	if not _ui_built:
		return
	var scrolled: int = _body_scroll.scroll_vertical
	for tween: Tween in [_enter_tween, _status_tween, _view_tween]:
		UiScreen.kill_tween(tween)
	_enter_tween = null
	_status_tween = null
	_view_tween = null
	_reset_motion_state()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_default_focus_control = null
	_ui_built = false
	_ensure_ui_built()
	_refresh_all()
	_reset_motion_state()
	_fit_body()
	_body_scroll.set_deferred("scroll_vertical", scrolled)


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
	root.custom_minimum_size.x = CONTENT_WIDTH
	_panel.add_child(root)

	_build_header(root)

	# --- Tabs, only with an ally next to the unit ---
	_mode_tabs_hbox = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	_mode_tabs_hbox.visible = false
	root.add_child(_mode_tabs_hbox)
	_inventory_tab_btn = _add_tab(_mode_tabs_hbox, "Equipment and bag", _on_inventory_tab_pressed)
	_trade_tab_btn = _add_tab(_mode_tabs_hbox, "Trade with ally", _on_trade_tab_pressed)
	root.add_child(TacticalUiTheme.rule())

	# --- Items ---
	_body_scroll = ScrollContainer.new()
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_scroll.follow_focus = true
	root.add_child(_body_scroll)
	_body = TacticalUiTheme.column(0)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_holder = TacticalUiTheme.padding(0, 0, 0, 0)
	_body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(_body_holder)
	_body_holder.add_child(_body)
	_build_inventory_view(_body)
	_build_trade_view(_body)

	_trade_swap_bar = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	_trade_swap_bar.visible = false
	root.add_child(_trade_swap_bar)
	_trade_status_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_BODY)
	_trade_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trade_swap_bar.add_child(_trade_status_label)
	_trade_swap_btn = _make_action("Swap marked", TacticalUiTheme.BUTTON_SECONDARY)
	_trade_swap_btn.disabled = true
	_trade_swap_btn.pressed.connect(_on_trade_swap_pressed)
	_trade_swap_bar.add_child(_trade_swap_btn)

	root.add_child(TacticalUiTheme.rule())

	# --- Footer ---
	var footer: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	root.add_child(footer)
	_footer_hint_label = TacticalUiTheme.hint_bar()
	footer.add_child(_footer_hint_label)
	_refresh_control_hints()
	_close_btn = _make_action("Close", TacticalUiTheme.BUTTON_SECONDARY)
	_close_btn.pressed.connect(_on_close_pressed)
	footer.add_child(_close_btn)

	_panel.minimum_size_changed.connect(_queue_fit)
	_body_holder.minimum_size_changed.connect(_queue_fit)


## Who carries this, then the two numbers that matter here: health and load.
func _build_header(root: VBoxContainer) -> void:
	var header: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	root.add_child(header)
	var identity: VBoxContainer = TacticalUiTheme.column(0)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(identity)
	var name_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	identity.add_child(name_row)
	_mark_holder = TacticalUiTheme.row(0)
	name_row.add_child(_mark_holder)
	_unit_name_label = _trimmed(TacticalUiTheme.label("Inventory", TacticalUiTheme.TEXT_HEADING))
	name_row.add_child(_unit_name_label)
	_unit_meta_label = _trimmed(TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION))
	identity.add_child(_unit_meta_label)

	var numbers: VBoxContainer = TacticalUiTheme.column(0)
	numbers.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(numbers)
	_unit_hp_label = TacticalUiTheme.label("HP 0 / 0", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	_unit_load_label = TacticalUiTheme.label("Load 0 / 0", TacticalUiTheme.TEXT_NUMERIC)
	_unit_load_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_unit_load_warn_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	_unit_load_warn_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_unit_load_warn_label.visible = false
	_tint(_unit_load_warn_label, TacticalUiTheme.RED)
	for number: Label in [_unit_hp_label, _unit_load_label, _unit_load_warn_label]:
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		numbers.add_child(number)


func _add_tab(parent: HBoxContainer, text: String, handler: Callable) -> Button:
	var tab: Button = TacticalUiTheme.button(text, TacticalUiTheme.BUTTON_SECONDARY)
	# Both halves are equally wide, whatever is written on them.
	tab.custom_minimum_size.x = (CONTENT_WIDTH - TacticalUiTheme.SPACE_S) * 0.5
	tab.toggle_mode = true
	tab.pressed.connect(handler)
	parent.add_child(tab)
	UiScreen.wire_press_feedback(tab)
	return tab


func _build_inventory_view(parent: VBoxContainer) -> void:
	_inventory_view = TacticalUiTheme.column(TacticalUiTheme.SPACE_L)
	parent.add_child(_inventory_view)

	var equipment: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_inventory_view.add_child(equipment)
	_add_section_heading(equipment, "Equipment", "Swapping the weapon is free, taking off gear ends the turn")
	_equip_vbox = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	equipment.add_child(_equip_vbox)

	_inventory_view.add_child(TacticalUiTheme.rule())

	var bag: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_inventory_view.add_child(bag)
	_bag_count_label = _add_section_heading(bag, "Bag", "Other weapons, gear and supplies")
	_bag_vbox = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	bag.add_child(_bag_vbox)


## Title, number and note. Returns the label of the number.
func _add_section_heading(parent: VBoxContainer, text: String, note: String) -> Label:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	parent.add_child(line)
	var title: Label = TacticalUiTheme.label(text, TacticalUiTheme.TEXT_SUBHEADING)
	line.add_child(title)
	# In the text face: the display face has no figures that can be told from letters.
	var count: Label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(count)
	var note_label: Label = _trimmed(TacticalUiTheme.label(note, TacticalUiTheme.TEXT_CAPTION))
	note_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(note_label)
	return count


func _build_trade_view(parent: VBoxContainer) -> void:
	_trade_view = TacticalUiTheme.column(TacticalUiTheme.SPACE_L)
	_trade_view.visible = false
	parent.add_child(_trade_view)

	var partners: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	_trade_view.add_child(partners)
	partners.add_child(TacticalUiTheme.label("Trade with an adjacent ally", TacticalUiTheme.TEXT_CAPTION))
	_trade_partners_hbox = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	partners.add_child(_trade_partners_hbox)

	var bags: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	_trade_view.add_child(bags)
	var left: VBoxContainer = _add_trade_side(bags)
	bags.add_child(VSeparator.new())
	var right: VBoxContainer = _add_trade_side(bags)
	_trade_left_title = left.get_child(0).get_child(0) as Label
	_trade_left_count = left.get_child(0).get_child(1) as Label
	_trade_left_vbox = left.get_child(1) as VBoxContainer
	_trade_right_title = right.get_child(0).get_child(0) as Label
	_trade_right_count = right.get_child(0).get_child(1) as Label
	_trade_right_vbox = right.get_child(1) as VBoxContainer


## One bag of a trade: owner and count over the item rows.
func _add_trade_side(parent: HBoxContainer) -> VBoxContainer:
	var side: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(side)
	var top: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)
	side.add_child(top)
	top.add_child(_trimmed(TacticalUiTheme.label("", TacticalUiTheme.TEXT_SUBHEADING)))
	var count: Label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_NUMERIC)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(count)
	side.add_child(TacticalUiTheme.column(TacticalUiTheme.SPACE_S))
	return side


## A label that takes the free width of its row and ends in "…" when that is too little.
func _trimmed(lbl: Label) -> Label:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl


func _tint(lbl: Label, color: Color) -> void:
	lbl.add_theme_color_override("font_color", color)


## A button of the action column at the right edge; _align_actions() makes them equally wide.
func _make_action(text: String, variation: StringName = TacticalUiTheme.BUTTON_SMALL) -> Button:
	var btn: Button = TacticalUiTheme.button(text, variation)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiScreen.wire_press_feedback(btn)
	return btn


func _align_actions() -> void:
	var column: Array[Control] = [_trade_swap_btn, _close_btn]
	for list: VBoxContainer in [_equip_vbox, _bag_vbox]:
		for item_row: Node in list.get_children():
			if item_row.has_meta("action"):
				column.append(item_row.get_meta("action") as Control)
	_match_widths(column)
	var marks: Array[Control] = []
	var transfers: Array[Control] = []
	for list: VBoxContainer in [_trade_left_vbox, _trade_right_vbox]:
		for item_row: Node in list.get_children():
			if item_row.has_meta("action"):
				marks.append(item_row.get_node("MarkButton") as Control)
				transfers.append(item_row.get_meta("action") as Control)
	_match_widths(marks, TacticalUiTheme.SPACE_L)
	_match_widths(transfers, TacticalUiTheme.SPACE_L)


func _match_widths(controls: Array[Control], extra: float = 0.0) -> void:
	var widest: float = 0.0
	for ctrl: Control in controls:
		ctrl.custom_minimum_size.x = 0.0
		widest = maxf(widest, ceilf(ctrl.get_combined_minimum_size().x))
	for ctrl: Control in controls:
		ctrl.custom_minimum_size.x = widest + extra


func _queue_fit() -> void:
	if _fit_pending or not is_inside_tree():
		return
	_fit_pending = true
	_fit_body.call_deferred()


## The first focus falls while the item area has no height yet, and scrolls it down for nothing.
func _start_at_the_top() -> void:
	for i: int in range(OPENING_FRAMES):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		var height: float = _body_scroll.custom_minimum_size.y
		if height > 0.0 and not _fit_pending and _body_scroll.size.y >= height - 0.5:
			break
	if not is_inside_tree():
		return
	_body_scroll.scroll_vertical = 0
	var focus: Control = _default_focus_control
	if focus != null and is_instance_valid(focus) and _body_holder.is_ancestor_of(focus):
		_body_scroll.ensure_control_visible(focus)


## The item area is as high as its content, or scrolls if the screen has less room.
func _fit_body() -> void:
	_fit_pending = false
	if not _ui_built or not is_inside_tree():
		return
	var rest: float = _panel.get_combined_minimum_size().y - _body_scroll.custom_minimum_size.y
	var room: float = maxf(MIN_BODY_HEIGHT, size.y - 2.0 * TacticalUiTheme.SCREEN_MARGIN - rest)
	var content: float = _body_holder.get_combined_minimum_size().y
	# While it scrolls, the bar keeps some distance from the numbers.
	_body_holder.add_theme_constant_override("margin_right", TacticalUiTheme.SPACE_S if content > room else 0)
	var wanted: float = minf(content, room)
	if not is_equal_approx(_body_scroll.custom_minimum_size.y, wanted):
		_body_scroll.custom_minimum_size.y = wanted


func _refresh_all() -> void:
	if not _ui_built:
		return

	if _unit == null:
		_unit_name_label.text = "No unit selected"
		_unit_meta_label.text = ""
		_unit_load_label.text = "Load -- / --"
		_unit_load_warn_label.visible = false
		_unit_hp_label.text = "HP --/--"
		_mode_tabs_hbox.visible = false
		_trade_swap_bar.visible = false
		_clear_children(_mark_holder)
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

	_clear_children(_mark_holder)
	_mark_holder.add_child(TacticalUiTheme.faction_mark(_unit.faction))
	_unit_name_label.text = _unit.display_name if _unit.display_name != "" else _unit.unit_id

	var wield_list: String = _format_allowed_weapons(class_def)
	_unit_meta_label.text = "%s  •  Wields %s" % [class_name_str, wield_list]
	_unit_hp_label.text = "HP %d / %d" % [_unit.hp, max_hp]
	_refresh_load()

	# Mode tabs visibility
	var has_trade_partners: bool = not _adjacent_allies.is_empty()
	_mode_tabs_hbox.visible = has_trade_partners
	var mode_changed: bool = has_trade_partners and _active_mode != _last_tab_mode
	if has_trade_partners:
		var ally_word: String = "ally" if _adjacent_allies.size() == 1 else "allies"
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
	_trade_swap_bar.visible = show_trade
	_last_show_trade = show_trade
	if view_changed:
		_animate_view_switch(_trade_view if show_trade else _inventory_view)

	_rebuild_equipment_slots(ruleset)
	_rebuild_bag_rows(ruleset, class_def)
	if show_trade:
		_rebuild_trade_view(ruleset)

	_align_actions()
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

		var is_filled: bool = item_inst != null and item_def != null
		var icon: Texture2D = (
			IconLibrary.get_item_icon(item_def) if is_filled
			else IconLibrary.get_category_icon("accessory" if slot_id == "accessory" else "sword")
		)
		var item_row: HBoxContainer = _add_item_row(
			_equip_vbox,
			icon,
			item_def.name if is_filled else "Empty",
			_format_item_summary(item_inst, item_def) if is_filled else "No %s equipped" % slot_id,
			is_filled
		)
		if not is_filled:
			continue
		if slot_id == "weapon" and not unequip_ends_turn:
			var note: Label = TacticalUiTheme.label("Active weapon", TacticalUiTheme.TEXT_CAPTION)
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			note.mouse_filter = Control.MOUSE_FILTER_PASS
			note.tooltip_text = "Swap with any usable weapon in your Bag for free. Auto-replaces on break."
			_set_row_action(item_row, note)
			continue

		var unequip_btn: Button = _make_action(
			"Unequip"
		)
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
		_set_row_action(item_row, unequip_btn, ENDS_TURN if unequip_ends_turn else "")


## Icon, then the item's name over its details. The action joins with _set_row_action().
func _add_item_row(
	list: VBoxContainer, icon: Texture2D, item_name: String, details: String, is_usable: bool
) -> HBoxContainer:
	var item_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	list.add_child(item_row)
	var icon_rect: TextureRect = TacticalUiTheme.icon_rect(icon, ICON_SIZE)
	icon_rect.modulate.a = 1.0 if is_usable else EMPTY_ICON_ALPHA
	item_row.add_child(icon_rect)
	var texts: VBoxContainer = TacticalUiTheme.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_row.add_child(texts)
	var name_label: Label = _trimmed(TacticalUiTheme.label(item_name, TacticalUiTheme.TEXT_STRONG))
	if not is_usable:
		_tint(name_label, TacticalUiTheme.BONE_DIM)
	texts.add_child(name_label)
	var detail_label: Label = TacticalUiTheme.paragraph(details, TacticalUiTheme.TEXT_CAPTION)
	texts.add_child(detail_label)
	return item_row


## The note in front of the action says what it costs.
func _set_row_action(item_row: HBoxContainer, action: Control, note: String = "") -> void:
	if not note.is_empty():
		var note_label: Label = TacticalUiTheme.label(note, TacticalUiTheme.TEXT_CAPTION)
		note_label.name = "ActionNote"
		note_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item_row.add_child(note_label)
	item_row.add_child(action)
	item_row.set_meta("action", action)


func _rebuild_bag_rows(ruleset: RulesetDef, class_def: ClassDef) -> void:
	_clear_children(_bag_vbox)

	var bag_cap: int = ruleset.bag_capacity
	var bag_count: int = _unit.bag.size()
	_bag_count_label.text = "%d / %d" % [bag_count, bag_cap]

	if bag_count == 0:
		_bag_vbox.add_child(TacticalUiTheme.label("The bag is empty.", TacticalUiTheme.TEXT_CAPTION))
		return

	var max_hp: int = _unit.get_max_hp(_registry) if _registry != null else maxi(1, _unit.hp)

	for bag_idx: int in range(bag_count):
		var item_inst: ItemInstance = _unit.bag[bag_idx]
		if item_inst == null:
			continue
		var item_def: ItemDef = _registry.get_item_def(item_inst.item_id) if _registry != null else null

		var item_row: HBoxContainer = _add_item_row(
			_bag_vbox,
			IconLibrary.get_item_icon(item_def) if item_def != null else null,
			item_def.name if item_def != null else item_inst.item_id,
			_format_item_summary(item_inst, item_def) if item_def != null else "",
			not item_inst.is_broken()
		)
		if item_def == null:
			continue

		if item_def.is_weapon():
			_add_bag_weapon_controls(item_row, bag_idx, item_inst, item_def, ruleset, class_def)
		elif item_def.is_consumable():
			_add_bag_consumable_controls(item_row, bag_idx, item_inst, item_def, max_hp)
		else:
			_add_bag_gear_controls(item_row, bag_idx, item_inst, item_def, ruleset)


func _add_bag_weapon_controls(
	item_row: HBoxContainer,
	bag_idx: int,
	item_inst: ItemInstance,
	item_def: ItemDef,
	ruleset: RulesetDef,
	class_def: ClassDef
) -> void:
	var can_wield: bool = (not item_inst.is_broken()) and _unit.can_equip_item(item_def, "weapon", _registry)
	var weapon_rule: Dictionary = ruleset.get_slot_rule("weapon")
	var equip_ends_turn: bool = bool(weapon_rule.get("equip_ends_turn", false))
	var note: String = ""

	var btn: Button = _make_action("")

	if item_inst.is_broken():
		btn.text = "Broken"
		btn.disabled = true
		btn.tooltip_text = "Weapon has 0 uses remaining."
	elif not can_wield:
		var cat_name: String = item_def.weapon_category.capitalize() if item_def.weapon_category != "" else "Weapon"
		btn.text = "Cannot wield"
		btn.disabled = true
		var allowed: String = _format_allowed_weapons(class_def)
		btn.tooltip_text = "%s cannot wield %s weapons (Allowed: %s)." % [
			class_def.name if class_def != null else _unit.active_class_id,
			cat_name,
			allowed
		]
	else:
		note = ENDS_TURN if equip_ends_turn else ""
		btn.text = "Equip"
		_add_weapon_comparison(item_row, bag_idx)
		btn.tooltip_text = "Swap %s into Weapon slot." % item_def.name
		btn.pressed.connect(_on_equip_weapon_pressed.bind(bag_idx))

	_set_row_action(item_row, btn, note)


## What the unit would bring to a fight with this weapon: "Attack 13 → 16", better in green,
## worse in red. Numbers that stay the same are left out.
func _add_weapon_comparison(item_row: HBoxContainer, bag_idx: int) -> void:
	if _registry == null:
		return
	var now: Dictionary = UnitNumbers.in_battle(_unit, _registry)
	var then: Dictionary = UnitNumbers.with_bag_weapon(_unit, bag_idx, _registry)
	var changes: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	changes.name = "Comparison"
	changes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for key: String in COMPARED:
		var before: int = int(now[key])
		var after: int = int(then[key])
		if before == after:
			continue
		var value: Label = TacticalUiTheme.add_stat(changes, String(COMPARED[key]), "%d → %d" % [before, after])
		_tint(value, TacticalUiTheme.GREEN if after > before else TacticalUiTheme.RED)
	if changes.get_child_count() == 0:
		changes.free()
		return
	item_row.add_child(changes)


func _add_bag_gear_controls(
	item_row: HBoxContainer,
	bag_idx: int,
	item_inst: ItemInstance,
	item_def: ItemDef,
	ruleset: RulesetDef
) -> void:
	var target_slot: String = _find_compatible_gear_slot(item_def, ruleset)
	var note: String = ""
	var btn: Button = _make_action("")

	if item_inst.is_broken():
		btn.text = "Broken"
		btn.disabled = true
	elif target_slot == "":
		btn.text = "Cannot equip"
		btn.disabled = true
		btn.tooltip_text = "No compatible equipment slot for item type '%s'." % item_def.item_type
	else:
		var slot_rule: Dictionary = ruleset.get_slot_rule(target_slot)
		var equip_ends_turn: bool = bool(slot_rule.get("equip_ends_turn", false))
		note = ENDS_TURN if equip_ends_turn else ""
		btn.text = "Equip"
		btn.tooltip_text = "Equip %s into %s slot." % [item_def.name, target_slot.capitalize()]
		btn.pressed.connect(_on_equip_gear_pressed.bind(target_slot, bag_idx))

	_set_row_action(item_row, btn, note)


func _add_bag_consumable_controls(
	item_row: HBoxContainer,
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

	var note: String = ""
	var btn: Button = _make_action("")

	if item_inst.is_broken():
		btn.text = "Empty"
		btn.disabled = true
	elif is_heal and at_full_hp:
		btn.text = "Use (full HP)"
		btn.disabled = true
		btn.tooltip_text = "%s is already at full HP (%d/%d)." % [_unit.display_name, _unit.hp, max_hp]
	elif effect_type == "cure_status" and not _has_curable_status(item_def):
		btn.text = "Use (no ailment)"
		btn.disabled = true
		btn.tooltip_text = "%s has nothing this item can cure." % _unit.display_name
	elif not _is_usable_effect(item_def, heal_amount):
		btn.text = "Cannot use"
		btn.disabled = true
		btn.tooltip_text = "This item has no usable effect."
	else:
		note = ENDS_TURN
		btn.text = "Use"
		btn.tooltip_text = "%s. Ends %s's turn." % [effect_text, _unit.display_name]
		btn.pressed.connect(_on_use_item_pressed.bind(bag_idx))

	_set_row_action(item_row, btn, note)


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

	for ally: UnitInstance in _adjacent_allies:
		var partner_btn: Button = TacticalUiTheme.button(
			ally.display_name if ally.display_name != "" else ally.unit_id, TacticalUiTheme.BUTTON_SMALL
		)
		partner_btn.toggle_mode = true
		partner_btn.clip_text = true
		partner_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_apply_tab_highlight(partner_btn, partner != null and ally.unit_id == partner.unit_id)
		partner_btn.pressed.connect(_on_trade_partner_selected.bind(ally.unit_id))
		_trade_partners_hbox.add_child(partner_btn)
		UiScreen.wire_press_feedback(partner_btn)

	if partner == null:
		_trade_left_title.text = "Unit's bag"
		_trade_right_title.text = "No adjacent ally"
		_trade_left_count.text = ""
		_trade_right_count.text = ""
		_trade_swap_btn.disabled = true
		return

	var cap: int = ruleset.bag_capacity
	_trade_left_title.text = "%s's bag" % _unit.display_name
	_trade_left_count.text = "%d / %d" % [_unit.bag.size(), cap]
	_trade_right_title.text = "%s's bag" % partner.display_name
	_trade_right_count.text = "%d / %d" % [partner.bag.size(), cap]

	_fill_trade_side(_trade_left_vbox, _unit, true, _selected_give_index, partner.bag.size() < cap, partner.unit_id)
	_fill_trade_side(_trade_right_vbox, partner, false, _selected_take_index, _unit.bag.size() < cap, partner.unit_id)

	var can_swap: bool = (
		_selected_give_index >= 0
		and _selected_give_index < _unit.bag.size()
		and _selected_take_index >= 0
		and _selected_take_index < partner.bag.size()
	)
	_trade_swap_btn.disabled = not can_swap
	if can_swap:
		_set_trade_status("Ready to swap marked items.", TacticalUiTheme.BONE)
	else:
		_set_trade_status("Give or take an item, or mark one on each side to swap.", TacticalUiTheme.BONE_DIM)


func _fill_trade_side(
	list: VBoxContainer, bag_owner: UnitInstance, is_actor_side: bool, marked_index: int,
	can_transfer_one_way: bool, partner_id: String
) -> void:
	if bag_owner.bag.is_empty():
		list.add_child(TacticalUiTheme.label("The bag is empty.", TacticalUiTheme.TEXT_CAPTION))
		return
	for i: int in range(bag_owner.bag.size()):
		var inst: ItemInstance = bag_owner.bag[i]
		if inst == null:
			continue
		var item_def: ItemDef = _registry.get_item_def(inst.item_id) if _registry != null else null
		var item_row: HBoxContainer = _create_trade_item_row(
			inst, item_def, is_actor_side, i == marked_index, can_transfer_one_way, partner_id, i
		)
		list.add_child(item_row)
		if i == marked_index:
			_animate_marked_row(item_row)


func _create_trade_item_row(
	item_inst: ItemInstance,
	item_def: ItemDef,
	is_actor_side: bool,
	is_marked: bool,
	can_transfer_one_way: bool,
	partner_id: String,
	bag_index: int
) -> HBoxContainer:
	var item_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_S)

	item_row.add_child(TacticalUiTheme.icon_rect(IconLibrary.get_item_icon(item_def), TRADE_ICON_SIZE))

	var name_lbl: Label = _trimmed(TacticalUiTheme.label(
		item_def.name if item_def != null else item_inst.item_id,
		TacticalUiTheme.TEXT_STRONG if is_marked else TacticalUiTheme.TEXT_BODY
	))
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item_row.add_child(name_lbl)
	var uses_lbl: Label = TacticalUiTheme.label(_format_short_uses(item_inst, item_def), TacticalUiTheme.TEXT_CAPTION)
	uses_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item_row.add_child(uses_lbl)

	var mark_btn: Button = _make_action("✓" if is_marked else "Mark")
	mark_btn.name = "MarkButton"
	mark_btn.toggle_mode = true
	mark_btn.set_pressed_no_signal(is_marked)
	mark_btn.tooltip_text = "Mark for a one-for-one swap"
	if is_actor_side:
		mark_btn.pressed.connect(_on_mark_give_pressed.bind(bag_index))
	else:
		mark_btn.pressed.connect(_on_mark_take_pressed.bind(bag_index))
	item_row.add_child(mark_btn)

	var xfer_btn: Button = _make_action("Give →" if is_actor_side else "← Take")
	xfer_btn.disabled = not can_transfer_one_way
	if not can_transfer_one_way:
		xfer_btn.tooltip_text = "Destination bag is full (use Mark + Swap instead)."
	if is_actor_side:
		xfer_btn.pressed.connect(_on_trade_give_pressed.bind(partner_id, bag_index))
	else:
		xfer_btn.pressed.connect(_on_trade_take_pressed.bind(partner_id, bag_index))
	_set_row_action(item_row, xfer_btn)
	return item_row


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


func _refresh_load() -> void:
	if _unit == null:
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
	_unit_load_label.tooltip_text = tip

	var warn_parts: PackedStringArray = PackedStringArray()
	if encumbered:
		warn_parts.append("Encumbered, -1 move")
	if as_pen > 0:
		warn_parts.append("Speed -%d" % as_pen)
	_unit_load_warn_label.text = "  •  ".join(warn_parts)
	_unit_load_warn_label.tooltip_text = tip
	_unit_load_warn_label.visible = not warn_parts.is_empty()
	_tint(_unit_load_label, TacticalUiTheme.BONE if warn_parts.is_empty() else TacticalUiTheme.RED)


func _format_load_value(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return "%d" % int(roundf(val))
	return "%.1f" % val


func _format_item_summary(item_inst: ItemInstance, item_def: ItemDef) -> String:
	if item_def == null:
		return ""

	if item_def.is_weapon():
		var rng_str: String = "%d" % item_def.min_range if item_def.min_range == item_def.max_range else "%d-%d" % [item_def.min_range, item_def.max_range]
		var uses_str: String = "" if item_inst.is_infinite() else "%d/%d" % [item_inst.uses, item_def.max_uses]
		var parts: PackedStringArray = PackedStringArray([
			item_def.weapon_category.capitalize(),
			"Mt %d" % item_def.might,
			"Hit %d" % item_def.hit,
			"Wt %d" % item_def.weight,
			"Rng %s" % rng_str,
		])
		if not uses_str.is_empty():
			parts.append(uses_str)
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
		var uses_str: String = "" if item_inst.is_infinite() else "%d/%d" % [item_inst.uses, item_def.max_uses]
		if not uses_str.is_empty():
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
		return "%d/%d" % [item_inst.uses, item_def.max_uses]
	return "%d" % item_inst.uses


func _apply_tab_highlight(btn: Button, is_active: bool, pulse: bool = false) -> void:
	btn.set_pressed_no_signal(is_active)
	if is_active and pulse:
		UiScreen.pulse_control(btn, 1.05, 0.14)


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
		child.queue_free()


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
	_tint(_trade_status_label, color)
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
	_keep_focus(_refresh_all)


## Marking or choosing a partner builds the rows again; focus stays on the button just used.
func _keep_focus(rebuild: Callable) -> void:
	var place: PackedInt32Array = PackedInt32Array()
	var node: Node = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if node != null and is_ancestor_of(node):
		while node != self:
			place.insert(0, node.get_index())
			node = node.get_parent()
	rebuild.call()
	if place.is_empty():
		return
	node = self
	for index: int in place:
		if index >= node.get_child_count():
			return
		node = node.get_child(index)
	if node is Button and not (node as Button).disabled:
		(node as Button).grab_focus()


func _refresh_marks() -> void:
	_rebuild_trade_view(_get_ruleset())
	_align_actions()


func _on_mark_give_pressed(bag_index: int) -> void:
	_selected_give_index = -1 if _selected_give_index == bag_index else bag_index
	_keep_focus(_refresh_marks)


func _on_mark_take_pressed(bag_index: int) -> void:
	_selected_take_index = -1 if _selected_take_index == bag_index else bag_index
	_keep_focus(_refresh_marks)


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
