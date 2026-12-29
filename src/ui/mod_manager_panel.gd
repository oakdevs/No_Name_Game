class_name ModManagerPanel
extends UiScreen
## Title Screen data pack / codex / progress / replay browser modal.
## Read-only observer of DataRegistry and ProgressManager; emits intent signals only.

signal closed()
signal replay_requested(replay_path: String)
signal delete_replay_requested(replay_path: String)

const PANEL_MIN_SIZE: Vector2 = Vector2(1120.0, 680.0)
const CLOSE_BUTTON_WIDTH: float = 160.0
const REPLAY_DIR_DISPLAY: String = "user://saves/replays/"
const REPLAY_EMPTY_TEXT: String = "No saved replays yet — complete a battle to record one."
const COUNT_CATEGORIES: Array[Array] = [
	["maps", "Maps"],
	["classes", "Classes"],
	["characters", "Characters"],
	["items", "Items"],
	["skills", "Skills"],
	["terrains", "Terrains"],
]

var _ui_built: bool = false
var _hint_label: Label = null
var _registry: DataRegistry = null
var _progress: ProgressManager = null
var _enter_tween: Tween = null

var _listed_pack_ids: Array[String] = []
var _replays: Array[Dictionary] = []
var _listed_replay_paths: Array[String] = []
var _count_labels: Dictionary = {}

# Structural controls
var _scrim: ColorRect = null
var _panel: PanelContainer = null
var _title_label: Label = null
var _progress_label: Label = null
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _empty_label: Label = null
var _replay_empty_label: Label = null
var _replay_list_vbox: VBoxContainer = null
var _close_btn: Button = null

var _row_buttons_by_id: Dictionary = {}
var _replay_watch_buttons: Array[Button] = []
var _replay_delete_buttons: Array[Button] = []
var _focus_ring: Array[Control] = []
var _focused_control: Control = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	if _registry != null:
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
	_hint_label.text = "[%s/%s] Scroll Packs  •  [%s] Confirm  •  [%s] Close" % [
		cfg.format_action_hint("move_up", dev),
		cfg.format_action_hint("move_down", dev),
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


func on_skin_changed() -> void:
	if not _ui_built:
		return
	var hint_text: String = _hint_label.text
	var place: Dictionary = _get_focus_place()
	var offset: Vector3 = _get_scroll_state(_scroll)
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = null
	_focused_control = null
	_build_ui()
	_hint_label.text = hint_text
	_rebuild_all()
	_focused_control = _find_focus_place(place)
	_set_scroll_state(_scroll, offset)
	_show_focused_row_soon()


## Scrolls to the focused row in the next frame. New rows are focused before their layout, so
## until then the lists must not follow the focus, or they would lose their place.
func _show_focused_row_soon() -> void:
	if not is_inside_tree():
		return
	_scroll.follow_focus = false
	if not get_tree().process_frame.is_connected(_show_focused_row):
		get_tree().process_frame.connect(_show_focused_row, CONNECT_ONE_SHOT)


func _show_focused_row() -> void:
	_scroll.follow_focus = true
	if _focused_control == null or not _scroll.is_ancestor_of(_focused_control):
		return
	if _focused_control == _focus_ring[0]:
		# With the heading above it.
		_scroll.scroll_vertical = 0
		return
	var row: Control = _focused_control
	while not row.get_parent() in [_list_vbox, _replay_list_vbox]:
		row = row.get_parent() as Control
	_scroll.ensure_control_visible(row)


func configure(registry: DataRegistry, progress: ProgressManager = null) -> void:
	_registry = registry
	_progress = progress
	_focused_control = null
	_ensure_ui_built()
	_rebuild_all()
	_focus_default()


## Shows the changed packs and progress. The focus and the list stay where they are.
func refresh() -> void:
	_ensure_ui_built()
	var place: Dictionary = _get_focus_place()
	_rebuild_all()
	_focused_control = _find_focus_place(place)
	_focus_default()


func get_listed_pack_ids() -> Array[String]:
	var copy: Array[String] = []
	copy.assign(_listed_pack_ids)
	return copy


func set_replays(replays: Array[Dictionary]) -> void:
	_ensure_ui_built()
	var place: Dictionary = _get_focus_place()
	_replays.clear()
	for entry: Dictionary in replays:
		_replays.append(entry.duplicate(true))
	_rebuild_replays()
	_rebuild_focus_ring()
	if _focused_control == null and not place.is_empty():
		_focused_control = _find_focus_place(place)
		_focus_default()


func get_listed_replay_paths() -> Array[String]:
	var copy: Array[String] = []
	copy.assign(_listed_replay_paths)
	return copy


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"move_up":
			_shift_focus(-1)
			return true
		"move_down":
			_shift_focus(1)
			return true
		"cancel":
			closed.emit()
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
	_title_label = TacticalUiTheme.label("Data packs, codex & progress", TacticalUiTheme.TEXT_TITLE)
	root_column.add_child(_title_label)
	root_column.add_child(_build_summary_panel())

	var list_well: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	list_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_column.add_child(list_well)
	_scroll = _make_scroll()
	list_well.add_child(_scroll)
	var sections: VBoxContainer = _add_scroll_column(_scroll, TacticalUiTheme.SPACE_L)

	var packs_section: VBoxContainer = _add_section(sections, "Loaded packs", "In load order")
	_empty_label = TacticalUiTheme.paragraph("No data packs loaded.", TacticalUiTheme.TEXT_CAPTION)
	_empty_label.visible = false
	packs_section.add_child(_empty_label)
	_list_vbox = TacticalUiTheme.column(0)
	packs_section.add_child(_list_vbox)

	var replays_section: VBoxContainer = _add_section(sections, "Saved replays", REPLAY_DIR_DISPLAY)
	_replay_empty_label = TacticalUiTheme.paragraph(REPLAY_EMPTY_TEXT, TacticalUiTheme.TEXT_CAPTION)
	replays_section.add_child(_replay_empty_label)
	_replay_list_vbox = TacticalUiTheme.column(0)
	replays_section.add_child(_replay_list_vbox)

	_build_footer(root_column)


func _build_footer(parent: VBoxContainer) -> void:
	var footer: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_L)
	parent.add_child(footer)

	_hint_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_CAPTION)
	_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_hint_label)
	update_control_hints(null, "")

	_close_btn = _make_button("Close", _on_close_pressed, TacticalUiTheme.BUTTON_SECONDARY, CLOSE_BUTTON_WIDTH)
	footer.add_child(_close_btn)


func _make_button(text: String, on_pressed: Callable, variation: StringName, width: float) -> Button:
	var btn: Button = TacticalUiTheme.button(text, variation)
	btn.size_flags_horizontal = Control.SIZE_FILL
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size.x = width
	btn.pressed.connect(on_pressed)
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	UiScreen.wire_press_feedback(btn)
	return btn


## A heading with a note at the right end of its line, a rule, and room for a list.
func _add_section(parent: Container, heading: String, note: String) -> VBoxContainer:
	var section: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	parent.add_child(section)
	section.add_child(_make_text_line(
		heading, TacticalUiTheme.TEXT_HEADING, note, TacticalUiTheme.TEXT_CAPTION
	))
	section.add_child(TacticalUiTheme.rule())
	return section


## Text at the left, a number or note right-aligned at the end of the line.
static func _make_text_line(
	text: String, variation: StringName, amount: String, amount_variation: StringName
) -> HBoxContainer:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	line.add_child(_make_clipped_label(text, variation))
	if amount != "":
		var amount_label: Label = TacticalUiTheme.label(amount, amount_variation)
		amount_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(amount_label)
	return line


## Takes the free width of its row and ends in "..." when that is too narrow.
static func _make_clipped_label(text: String, variation: StringName) -> Label:
	var lbl: Label = TacticalUiTheme.label(text, variation)
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl


func _build_summary_panel() -> Control:
	var well: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	var lines: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	well.add_child(lines)

	var head: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	lines.add_child(head)
	head.add_child(_make_clipped_label("Content codex", TacticalUiTheme.TEXT_STRONG))
	_progress_label = TacticalUiTheme.label("Cleared 0 / 0 maps", TacticalUiTheme.TEXT_NUMERIC_STRONG)
	head.add_child(_progress_label)

	var counts: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	lines.add_child(counts)
	for pair: Array in COUNT_CATEGORIES:
		var count_label: Label = _make_clipped_label("%s: 0" % String(pair[1]), TacticalUiTheme.TEXT_NUMERIC)
		counts.add_child(count_label)
		_count_labels[String(pair[0])] = count_label
	return well


func _rebuild_all() -> void:
	if not _ui_built:
		return
	_clear_container(_list_vbox)
	_row_buttons_by_id.clear()
	_listed_pack_ids.clear()

	var manifests: Array[ManifestDef] = []
	if _registry != null:
		for manifest: ManifestDef in _registry.get_manifests():
			if manifest != null:
				manifests.append(manifest)
	var id_texts: Array[String] = []
	var version_texts: Array[String] = []
	for manifest: ManifestDef in manifests:
		id_texts.append_array(["ID: %s" % manifest.id, "Author: %s" % _read_manifest_author(manifest)])
		version_texts.append_array(["Version: %s" % manifest.version, "Load Order: %d" % manifest.load_order])
	var id_width: float = _widest(id_texts, TacticalUiTheme.TEXT_CAPTION)
	var version_width: float = _widest(version_texts, TacticalUiTheme.TEXT_CAPTION)
	for manifest: ManifestDef in manifests:
		_listed_pack_ids.append(manifest.id)
		var row_btn: Button = _make_pack_row(manifest, id_width, version_width)
		_list_vbox.add_child(row_btn)
		_row_buttons_by_id[manifest.id] = row_btn

	if _empty_label != null:
		_empty_label.visible = _listed_pack_ids.is_empty()

	_refresh_summary()
	_rebuild_replays()
	_rebuild_focus_ring()


## Two lines in three columns: name and dependencies, id and author, version and load order.
func _make_pack_row(manifest: ManifestDef, id_width: float, version_width: float) -> Button:
	var btn: TacticalUiTheme.ListRow = TacticalUiTheme.list_row()
	btn.tooltip_text = "%s — %s" % [manifest.id, manifest.name]
	btn.pressed.connect(_on_pack_row_pressed.bind(manifest.id))
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	UiScreen.wire_press_feedback(btn)

	var deps_text: String = "None" if manifest.dependencies.is_empty() else ", ".join(manifest.dependencies)
	var row_box: StyleBox = TacticalUiTheme.build_theme().get_stylebox("normal", TacticalUiTheme.BUTTON_LIST_ROW)
	var pad: MarginContainer = TacticalUiTheme.padding(
		int(row_box.get_margin(SIDE_LEFT)), 0, int(row_box.get_margin(SIDE_RIGHT)), 0
	)
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	var lines: VBoxContainer = TacticalUiTheme.column(0)
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pad.add_child(lines)
	var line_height: float = 0.0
	for texts: Array in [
		[
			manifest.name if manifest.name != "" else manifest.id, TacticalUiTheme.TEXT_STRONG,
			"ID: %s" % manifest.id, "Version: %s" % manifest.version,
		],
		[
			"Dependencies: %s" % deps_text, TacticalUiTheme.TEXT_CAPTION,
			"Author: %s" % _read_manifest_author(manifest), "Load Order: %d" % manifest.load_order,
		],
	]:
		var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XL)
		lines.add_child(line)
		# The row recolours its cells on the focus plate; only their place changes.
		for cell: Label in [
			btn.add_cell(texts[0] as String, 0.0, texts[1] as StringName),
			btn.add_cell(texts[2] as String, id_width, TacticalUiTheme.TEXT_CAPTION),
			btn.add_cell(
				texts[3] as String, version_width, TacticalUiTheme.TEXT_CAPTION, HORIZONTAL_ALIGNMENT_RIGHT
			),
		] as Array[Label]:
			cell.get_parent().remove_child(cell)
			line.add_child(cell)
		line_height += _line_height(texts[1] as StringName)
	btn.add_child(pad)
	btn.custom_minimum_size.y = line_height + 2.0 * TacticalUiTheme.SPACE_S
	return btn


static func _line_height(variation: StringName) -> float:
	var shared: Theme = TacticalUiTheme.build_theme()
	return ceilf(shared.get_font("font", variation).get_height(shared.get_font_size("font_size", variation)))


func _read_manifest_author(manifest: ManifestDef) -> String:
	if manifest == null:
		return "Unknown"
	var obj: Object = manifest as Object
	for property_name: String in ["author", "pack_author", "creator"]:
		if _object_has_property(obj, property_name):
			var val: Variant = obj.get(property_name)
			if val != null:
				var text: String = String(val).strip_edges()
				if text != "":
					return text
	for method_name: String in ["get_author"]:
		if obj.has_method(method_name):
			var result: Variant = obj.call(method_name)
			if result != null and String(result).strip_edges() != "":
				return String(result).strip_edges()
	if obj.has_meta("author"):
		return String(obj.get_meta("author")).strip_edges()
	return "Unknown"


func _object_has_property(obj: Object, property_name: String) -> bool:
	if obj == null:
		return false
	for prop_info: Dictionary in obj.get_property_list():
		if String(prop_info.get("name", "")) == property_name:
			return true
	return false


func _refresh_summary() -> void:
	for pair: Array in COUNT_CATEGORIES:
		var key: String = String(pair[0])
		var display_name: String = String(pair[1])
		var count: int = 0
		if _registry != null:
			count = _registry.list_ids(key).size()
		var count_label: Label = _count_labels.get(key) as Label
		if count_label != null:
			count_label.text = "%s: %d" % [display_name, count]

	var total_maps: int = 0
	var cleared_maps: int = 0
	if _registry != null:
		var map_ids: PackedStringArray = _registry.list_ids("maps")
		total_maps = map_ids.size()
		if _progress != null:
			for map_id: String in map_ids:
				if _progress.has_cleared(map_id):
					cleared_maps += 1
	if _progress_label != null:
		_progress_label.text = "Cleared %d / %d maps" % [cleared_maps, total_maps]


func _rebuild_replays() -> void:
	if _replay_list_vbox == null:
		return
	_clear_container(_replay_list_vbox)
	_listed_replay_paths.clear()
	_replay_watch_buttons.clear()
	_replay_delete_buttons.clear()

	for entry: Dictionary in _replays:
		var path: String = String(entry.get("path", "")).strip_edges()
		_listed_replay_paths.append(path)
		_replay_list_vbox.add_child(_make_replay_row(entry))

	if _replay_empty_label != null:
		_replay_empty_label.visible = _replays.is_empty()
		_replay_empty_label.text = REPLAY_EMPTY_TEXT


func _make_replay_row(entry: Dictionary) -> VBoxContainer:
	var path: String = String(entry.get("path", "")).strip_edges()
	var meta: Dictionary = {}
	var raw_meta: Variant = entry.get("meta", {})
	if raw_meta is Dictionary:
		meta = raw_meta as Dictionary

	var map_id: String = String(entry.get("map_id", "")).strip_edges()
	var map_name: String = String(meta.get("map_name", "")).strip_edges()
	if map_name == "":
		map_name = String(meta.get("name", "")).strip_edges()
	if map_name == "":
		map_name = map_id
	if map_name == "":
		var filename: String = String(entry.get("filename", "")).strip_edges()
		map_name = filename if filename != "" else "Unknown Map"

	# Lines up with the text of the pack rows.
	var row_box: StyleBox = TacticalUiTheme.build_theme().get_stylebox("normal", TacticalUiTheme.BUTTON_LIST_ROW)
	var item_row: VBoxContainer = TacticalUiTheme.column(0)
	var pad: MarginContainer = TacticalUiTheme.padding(
		int(row_box.get_margin(SIDE_LEFT)), TacticalUiTheme.SPACE_XS,
		int(row_box.get_margin(SIDE_RIGHT)), TacticalUiTheme.SPACE_XS
	)
	item_row.add_child(pad)
	item_row.add_child(TacticalUiTheme.rule())
	var columns: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	pad.add_child(columns)

	var text_lines: VBoxContainer = TacticalUiTheme.column(0)
	text_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(text_lines)
	var turns_text: String = ""
	if meta.has("turns"):
		turns_text = "Turns: %d" % maxi(0, _coerce_int(meta.get("turns", 0), 0))
	var command_count: int = maxi(0, _coerce_int(entry.get("command_count", 0), 0))
	text_lines.add_child(_make_text_line(
		map_name, TacticalUiTheme.TEXT_STRONG, turns_text, TacticalUiTheme.TEXT_NUMERIC
	))
	text_lines.add_child(_make_text_line(
		_format_replay_summary(meta), TacticalUiTheme.TEXT_CAPTION,
		"%d command%s" % [command_count, "" if command_count == 1 else "s"], TacticalUiTheme.TEXT_CAPTION
	))

	var button_width: float = _button_width(["Watch", "Delete"], TacticalUiTheme.BUTTON_SMALL)
	var watch_btn: Button = _make_button(
		"Watch", _on_replay_watch_pressed.bind(path), TacticalUiTheme.BUTTON_SMALL, button_width
	)
	watch_btn.disabled = path == ""
	columns.add_child(watch_btn)
	_replay_watch_buttons.append(watch_btn)
	var delete_btn: Button = _make_button(
		"Delete", _on_replay_delete_pressed.bind(path), TacticalUiTheme.BUTTON_SMALL, button_width
	)
	delete_btn.disabled = path == ""
	columns.add_child(delete_btn)
	_replay_delete_buttons.append(delete_btn)
	return item_row


func _format_replay_summary(meta: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var result_text: String = String(meta.get("result", "")).strip_edges()
	if result_text == "" and meta.has("victory"):
		var raw_victory: Variant = meta.get("victory", false)
		var is_victory: bool = bool(raw_victory) if raw_victory is bool else String(raw_victory).strip_edges().to_lower() == "true"
		result_text = "Victory" if is_victory else "Defeat"
	if result_text != "":
		parts.append(result_text)
	var difficulty: String = String(meta.get("difficulty", "")).strip_edges()
	if difficulty != "":
		parts.append(difficulty.capitalize())
	return "  •  ".join(parts)


func _coerce_int(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(value)
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_int():
			return text.to_int()
	return fallback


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
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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


func _rebuild_focus_ring() -> void:
	if not _ui_built:
		return
	_focus_ring.clear()
	for pack_id: String in _listed_pack_ids:
		var row_btn: Button = _row_buttons_by_id.get(pack_id) as Button
		if row_btn != null and is_instance_valid(row_btn):
			_focus_ring.append(row_btn)
	for watch_btn: Button in _replay_watch_buttons:
		if watch_btn != null and is_instance_valid(watch_btn) and not watch_btn.disabled:
			_focus_ring.append(watch_btn)
	for delete_btn: Button in _replay_delete_buttons:
		if delete_btn != null and is_instance_valid(delete_btn) and not delete_btn.disabled:
			_focus_ring.append(delete_btn)
	if _close_btn != null and is_instance_valid(_close_btn):
		_focus_ring.append(_close_btn)
	if _focused_control != null and not _focus_ring.has(_focused_control):
		_focused_control = null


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


## The place of the focus, described so that it can be found after the rows are recreated.
func _get_focus_place() -> Dictionary:
	if _focused_control == null or not is_instance_valid(_focused_control):
		return {}
	if _focused_control == _close_btn:
		return { "close": true }
	for pack_id: String in _row_buttons_by_id:
		if _row_buttons_by_id[pack_id] == _focused_control:
			return { "pack": pack_id }
	for buttons: Array[Button] in [_replay_watch_buttons, _replay_delete_buttons] as Array[Array]:
		var index: int = buttons.find(_focused_control)
		if index >= 0:
			return { "replay": _listed_replay_paths[index], "index": index, "delete": buttons == _replay_delete_buttons }
	return {}


## The same button of the same pack or replay. If that replay is gone, the one now in its
## place, else the nearest one above, which is the last pack when no replays are left.
func _find_focus_place(place: Dictionary) -> Control:
	if place.has("close"):
		return _close_btn
	if place.has("pack"):
		return _row_buttons_by_id.get(place["pack"]) as Control
	if not place.has("replay"):
		return null
	var index: int = _listed_replay_paths.find(place["replay"])
	if index < 0:
		index = mini(int(place["index"]), _listed_replay_paths.size() - 1)
	var buttons: Array[Button] = _replay_delete_buttons if bool(place["delete"]) else _replay_watch_buttons
	for row: int in range(index, -1, -1) + range(index + 1, buttons.size()):
		if not buttons[row].disabled:
			return buttons[row]
	return _row_buttons_by_id.get(_listed_pack_ids[-1]) as Control if not _listed_pack_ids.is_empty() else null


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


func _activate_focused() -> void:
	var target: Control = _get_current_focus()
	if target == _close_btn:
		closed.emit()
	elif target is Button:
		var btn: Button = target as Button
		if not btn.disabled:
			btn.pressed.emit()


func _on_control_focused(ctrl: Control) -> void:
	_focused_control = ctrl
	_show_focused_row_soon()


func _on_pack_row_pressed(_pack_id: String) -> void:
	pass


func _on_replay_watch_pressed(replay_path: String) -> void:
	if replay_path.strip_edges() == "":
		return
	replay_requested.emit(replay_path)


func _on_replay_delete_pressed(replay_path: String) -> void:
	if replay_path.strip_edges() == "":
		return
	delete_replay_requested.emit(replay_path)


func _on_close_pressed() -> void:
	closed.emit()


func _play_open_animation() -> void:
	if not _ui_built or _panel == null:
		return
	if _enter_tween != null and _enter_tween.is_valid():
		return
	UiScreen.kill_tween(_enter_tween)
	_enter_tween = UiScreen.animate_popup_open(_panel, _scrim, Vector2(0.97, 0.97), UiScreen.MOTION_FAST)
