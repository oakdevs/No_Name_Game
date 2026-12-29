class_name ModManagerPanel
extends UiScreen
## Title Screen data pack / codex / progress / replay browser modal.
## Read-only observer of DataRegistry and ProgressManager; emits intent signals only.

signal closed()
signal replay_requested(replay_path: String)
signal delete_replay_requested(replay_path: String)

const PANEL_MIN_SIZE: Vector2 = Vector2(1040.0, 620.0)
const COLOR_ROW_BG: Color = Color(0.08, 0.11, 0.17, 0.88)
const COLOR_ROW_BORDER: Color = Color(0.79, 0.64, 0.29, 0.28)
const COLOR_ROW_HOVER: Color = Color(0.12, 0.16, 0.25, 0.94)
const COLOR_ROW_PRESSED: Color = Color(0.09, 0.12, 0.19, 0.96)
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
var _counts_flow: HFlowContainer = null
var _progress_label: Label = null
var _replay_label: Label = null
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


func configure(registry: DataRegistry, progress: ProgressManager = null) -> void:
	_registry = registry
	_progress = progress
	_focused_control = null
	_ensure_ui_built()
	_rebuild_all()
	_focus_default()


func refresh() -> void:
	_ensure_ui_built()
	_rebuild_all()
	_focus_default()


func get_listed_pack_ids() -> Array[String]:
	var copy: Array[String] = []
	copy.assign(_listed_pack_ids)
	return copy


func set_replays(replays: Array[Dictionary]) -> void:
	_ensure_ui_built()
	_replays.clear()
	for entry: Dictionary in replays:
		_replays.append(entry.duplicate(true))
	_rebuild_replays()
	_rebuild_focus_ring()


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

	_title_label = Label.new()
	_title_label.text = "DATA PACKS, CODEX & PROGRESS"
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	root_vbox.add_child(_title_label)

	root_vbox.add_child(_build_summary_panel())
	root_vbox.add_child(HSeparator.new())

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	root_vbox.add_child(_scroll)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 6)
	_scroll.add_child(content_vbox)

	_empty_label = Label.new()
	_empty_label.text = "No data packs loaded."
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_size_override("font_size", 14)
	_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_empty_label.custom_minimum_size = Vector2(0.0, 80.0)
	_empty_label.visible = false
	content_vbox.add_child(_empty_label)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 6)
	content_vbox.add_child(_list_vbox)

	content_vbox.add_child(HSeparator.new())

	var replays_header: Label = Label.new()
	replays_header.text = "SAVED REPLAYS"
	replays_header.add_theme_font_size_override("font_size", 13)
	replays_header.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	content_vbox.add_child(replays_header)

	_replay_empty_label = Label.new()
	_replay_empty_label.text = REPLAY_EMPTY_TEXT
	_replay_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_replay_empty_label.add_theme_font_size_override("font_size", 12)
	_replay_empty_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	_replay_empty_label.custom_minimum_size = Vector2(0.0, 32.0)
	_replay_empty_label.visible = true
	content_vbox.add_child(_replay_empty_label)

	_replay_list_vbox = VBoxContainer.new()
	_replay_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_list_vbox.add_theme_constant_override("separation", 6)
	content_vbox.add_child(_replay_list_vbox)

	root_vbox.add_child(HSeparator.new())

	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(footer_hbox)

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

	_rebuild_focus_ring()


func _build_summary_panel() -> Control:
	var summary_panel: PanelContainer = PanelContainer.new()
	summary_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_panel.add_theme_stylebox_override(
		"panel",
		_make_inset_box(Color(0.07, 0.10, 0.16, 0.92), Color(0.79, 0.64, 0.29, 0.35), 1, 4, 10.0, 7.0)
	)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	summary_panel.add_child(vbox)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(top_hbox)

	var codex_label: Label = Label.new()
	codex_label.text = "CONTENT CODEX"
	codex_label.add_theme_font_size_override("font_size", 12)
	codex_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	top_hbox.add_child(codex_label)

	_counts_flow = HFlowContainer.new()
	_counts_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counts_flow.add_theme_constant_override("h_separation", 12)
	_counts_flow.add_theme_constant_override("v_separation", 4)
	top_hbox.add_child(_counts_flow)

	for pair: Array in COUNT_CATEGORIES:
		var key: String = String(pair[0])
		var display_name: String = String(pair[1])
		var count_label: Label = Label.new()
		count_label.text = "%s: 0" % display_name
		count_label.add_theme_font_size_override("font_size", 12)
		count_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
		_counts_flow.add_child(count_label)
		_count_labels[key] = count_label

	var bottom_hbox: HBoxContainer = HBoxContainer.new()
	bottom_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(bottom_hbox)

	_progress_label = Label.new()
	_progress_label.text = "Cleared 0 / 0 maps"
	_progress_label.add_theme_font_size_override("font_size", 13)
	_progress_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	bottom_hbox.add_child(_progress_label)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_hbox.add_child(spacer)

	var replay_caption: Label = Label.new()
	replay_caption.text = "Replay Storage:"
	replay_caption.add_theme_font_size_override("font_size", 12)
	replay_caption.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	bottom_hbox.add_child(replay_caption)

	_replay_label = Label.new()
	_replay_label.text = REPLAY_DIR_DISPLAY
	_replay_label.add_theme_font_size_override("font_size", 12)
	_replay_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	bottom_hbox.add_child(_replay_label)

	return summary_panel


func _rebuild_all() -> void:
	if not _ui_built:
		return
	_clear_list_rows()
	_row_buttons_by_id.clear()
	_listed_pack_ids.clear()

	if _registry != null:
		var manifests: Array[ManifestDef] = _registry.get_manifests()
		for manifest: ManifestDef in manifests:
			if manifest == null:
				continue
			_listed_pack_ids.append(manifest.id)
			var row_btn: Button = _make_pack_row(manifest)
			_list_vbox.add_child(row_btn)
			_row_buttons_by_id[manifest.id] = row_btn

	if _empty_label != null:
		_empty_label.visible = _listed_pack_ids.is_empty()

	_refresh_summary()
	_rebuild_replays()
	_rebuild_focus_ring()


func _make_pack_row(manifest: ManifestDef) -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(0.0, 70.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.tooltip_text = "%s — %s" % [manifest.id, manifest.name]
	btn.pressed.connect(_on_pack_row_pressed.bind(manifest.id))
	btn.focus_entered.connect(_on_control_focused.bind(btn))
	_apply_row_styles(btn)
	UiScreen.wire_press_feedback(btn)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	btn.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_theme_constant_override("separation", 12)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_hbox)

	var name_label: Label = Label.new()
	name_label.text = manifest.name if manifest.name != "" else manifest.id
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(name_label)

	top_hbox.add_child(_make_meta_label("ID: %s" % manifest.id))
	top_hbox.add_child(_make_meta_label("Version: %s" % manifest.version))
	top_hbox.add_child(_make_meta_label("Author: %s" % _read_manifest_author(manifest)))
	top_hbox.add_child(_make_meta_label("Load Order: %d" % manifest.load_order))

	var deps_text: String = "None"
	if not manifest.dependencies.is_empty():
		var dep_list: PackedStringArray = PackedStringArray()
		for dep: String in manifest.dependencies:
			dep_list.append(dep)
		deps_text = ", ".join(dep_list)
	var deps_label: Label = Label.new()
	deps_label.text = "Dependencies: %s" % deps_text
	deps_label.add_theme_font_size_override("font_size", 12)
	deps_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	deps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(deps_label)

	return btn


func _make_meta_label(text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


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
	if _replay_label != null:
		_replay_label.text = REPLAY_DIR_DISPLAY


func _rebuild_replays() -> void:
	if _replay_list_vbox == null:
		return
	_clear_replay_rows()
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


func _make_replay_row(entry: Dictionary) -> PanelContainer:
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
	name_label.text = map_name
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(name_label)

	var summary_label: Label = Label.new()
	summary_label.text = _format_replay_summary(entry, meta)
	summary_label.add_theme_font_size_override("font_size", 11)
	summary_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(summary_label)

	var watch_btn: Button = Button.new()
	watch_btn.text = "Watch"
	watch_btn.custom_minimum_size = Vector2(76.0, 30.0)
	watch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	watch_btn.focus_mode = Control.FOCUS_ALL
	watch_btn.add_theme_font_size_override("font_size", 12)
	watch_btn.disabled = path == ""
	watch_btn.pressed.connect(_on_replay_watch_pressed.bind(path))
	watch_btn.focus_entered.connect(_on_control_focused.bind(watch_btn))
	UiScreen.wire_press_feedback(watch_btn)
	hbox.add_child(watch_btn)
	_replay_watch_buttons.append(watch_btn)

	var delete_btn: Button = Button.new()
	delete_btn.text = "Delete"
	delete_btn.custom_minimum_size = Vector2(76.0, 30.0)
	delete_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	delete_btn.focus_mode = Control.FOCUS_ALL
	delete_btn.add_theme_font_size_override("font_size", 12)
	delete_btn.disabled = path == ""
	delete_btn.pressed.connect(_on_replay_delete_pressed.bind(path))
	delete_btn.focus_entered.connect(_on_control_focused.bind(delete_btn))
	UiScreen.wire_press_feedback(delete_btn)
	hbox.add_child(delete_btn)
	_replay_delete_buttons.append(delete_btn)

	return row


func _format_replay_summary(entry: Dictionary, meta: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if meta.has("turns"):
		parts.append("Turns: %d" % maxi(0, _coerce_int(meta.get("turns", 0), 0)))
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
	var command_count: int = maxi(0, _coerce_int(entry.get("command_count", 0), 0))
	parts.append("%d command%s" % [command_count, "" if command_count == 1 else "s"])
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


func _clear_replay_rows() -> void:
	if _replay_list_vbox == null:
		return
	for child: Node in _replay_list_vbox.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		_replay_list_vbox.remove_child(child)
		# A clicked row is still emitting its signal, so freeing it now can crash the game.
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


func _apply_row_styles(btn: Button) -> void:
	btn.add_theme_stylebox_override(
		"normal",
		_make_row_style(COLOR_ROW_BG, COLOR_ROW_BORDER, 1)
	)
	btn.add_theme_stylebox_override(
		"hover",
		_make_row_style(COLOR_ROW_HOVER, Color(0.79, 0.64, 0.29, 0.65), 2)
	)
	btn.add_theme_stylebox_override(
		"pressed",
		_make_row_style(COLOR_ROW_PRESSED, TacticalUiTheme.COLOR_ACCENT_GOLD, 2)
	)
	btn.add_theme_stylebox_override("focus", _make_focus_style())


func _make_row_style(bg_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(4)
	box.content_margin_left = 0.0
	box.content_margin_right = 0.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	return box


func _make_focus_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.expand_margin_left = 1.0
	box.expand_margin_top = 1.0
	box.expand_margin_right = 1.0
	box.expand_margin_bottom = 1.0
	return box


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


func _clear_list_rows() -> void:
	if _list_vbox == null:
		return
	for child: Node in _list_vbox.get_children():
		if child is CanvasItem:
			UiScreen.cancel_control_motion(child as CanvasItem)
		_list_vbox.remove_child(child)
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
	if _scroll != null and ctrl.is_inside_tree():
		_scroll.ensure_control_visible(ctrl)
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
	if _scroll != null and ctrl.is_inside_tree():
		_scroll.ensure_control_visible(ctrl)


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
