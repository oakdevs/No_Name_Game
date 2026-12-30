class_name TitleScreen
extends UiScreen
## Title screen: logo, menu and the briefing for the chosen map, over a painting. The active
## UI skin decides where they stand (see "Layouts"). Fills the map list from DataRegistry.

signal continue_save_requested()
signal start_game_requested(map_id: String)
signal controls_requested()
signal quit_requested()
signal difficulty_cycle_requested()
signal campaign_convoy_requested()
signal mod_manager_requested()

const DEFAULT_MAP_ID: String = "demo_skirmish"
const DIFFICULTY_IDS: PackedStringArray = ["story", "normal", "trial"]
const DIFFICULTY_DISPLAY_NAMES: Dictionary = {
	"story": "Story",
	"normal": "Normal",
	"trial": "Trial",
}
const TEX_BACKDROP_TITLE: String = "res://assets/backdrops/backdrop_title.png"
const GAME_TITLE: String = "Noname Tactics"
const LOGO_TOP: float = 16.0
const BRIEFING_PANEL_WIDTH: float = 344.0
## Free-standing panels keep a wider margin than the HUD when the logo is above them.
const PAGE_MARGIN: int = 32
## Smallest content width of the menu in a column or strip, beside a logo, and as a chest.
const COLUMN_WIDTH: float = 290.0
const FLANK_WIDTH: float = 252.0
const CHEST_WIDTH: float = 340.0
const CONSOLE_COMMAND_WIDTH: float = 148.0
const CONSOLE_GAP: float = 4.0
const CONSOLE_SELECTOR_SHARE: float = 0.36
## Steps by which the menu gets tighter until it fits the window: height of a row, space
## between rows with a frame, size of the logo, and whether the caption and ornament show.
const FIT_STEPS: Array[Dictionary] = [
	{ "row": 44, "gap": 8, "logo": 1.0, "ornament": true },
	{ "row": 40, "gap": 8, "logo": 1.0, "ornament": true },
	{ "row": 38, "gap": 6, "logo": 1.0, "ornament": true },
	{ "row": 36, "gap": 4, "logo": 1.0, "ornament": true },
	{ "row": 36, "gap": 4, "logo": 0.9, "ornament": true },
	{ "row": 36, "gap": 4, "logo": 0.8, "ornament": true },
	{ "row": 34, "gap": 4, "logo": 0.8, "ornament": false },
	{ "row": 32, "gap": 2, "logo": 0.7, "ornament": false },
	{ "row": 30, "gap": 2, "logo": 0.7, "ornament": false },
	{ "row": 32, "gap": 2, "logo": 0.6, "ornament": false },
	{ "row": 32, "gap": 2, "logo": 0.5, "ornament": false },
]
const BRIEFING_MAX_OBJECTIVE_CHARS: int = 110
const BRIEFING_MAX_COMMANDER_CHARS: int = 64
const BRIEFING_MAX_REINFORCEMENTS_CHARS: int = 120
const BRIEFING_MAX_WAVES_LISTED: int = 4

var _ui_built: bool = false
var _refocus_index: int = -1
var _title_backdrop_texture: Texture2D = null
var _registry: DataRegistry = null
var _progress: ProgressManager = null
var _map_ids: Array[String] = []
var _map_names: PackedStringArray = PackedStringArray()
var _selected_map_id: String = DEFAULT_MAP_ID
var _has_suspend_save: bool = false
var _suspend_subtitle: String = ""
var _difficulty_id: String = "normal"

var _backdrop: Control = null
var _logo_box: VBoxContainer = null
## Holds the commands, and outside the console also the map selector.
var _menu_panel: PanelContainer = null
var _menu_column: VBoxContainer = null
var _command_box: BoxContainer = null
var _menu_caption: Control = null
var _menu_ornament: Control = null
## Only in the console: the map selector's own panel.
var _selector_panel: PanelContainer = null
## Only where the key hints stand outside the menu.
var _hints_panel: PanelContainer = null
var _is_arranging: bool = false
var _is_arrange_queued: bool = false
var _map_selector: OptionButton = null

# Briefing for the selected map. The labels after _briefing_facts are its value cells.
var _briefing_panel: PanelContainer = null
var _briefing_header_label: Label = null
var _briefing_objective_label: Label = null
var _briefing_facts: Container = null
var _briefing_forces_label: Label = null
var _briefing_allies_label: Label = null
var _briefing_threat_label: Label = null
var _briefing_commander_label: Label = null
var _briefing_reinforcements_label: Label = null
var _briefing_fog_label: Label = null
var _briefing_size_label: Label = null
var _briefing_status_label: Label = null
var _briefing_campaign_label: Label = null
var _difficulty_btn: Button = null
var _continue_section: VBoxContainer = null
var _continue_button: Button = null
var _continue_subtitle_label: Label = null
var _start_button: Button = null
var _controls_button: Button = null
var _hint_bar: TacticalUiTheme.HintBar = null
var _hint_config: InputConfig = null
var _hint_device: String = InputRouter.DEVICE_KEYBOARD
var _campaign_button: Button = null
var _mod_manager_button: Button = null
var _quit_button: Button = null
var _campaign_summary_enabled: bool = false
var _campaign_summary_gold: int = 0
var _campaign_summary_mode: String = "skirmish"
var _campaign_summary_set: bool = false

var _focus_ring: Array[Control] = []
var _active_ctrl: Control = null
## The command to return to from the console's map selector.
var _console_command: Control = null


class _TitleBackdrop extends Control:
	var _hero_texture: Texture2D = null

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func set_hero_texture(tex: Texture2D) -> void:
		_hero_texture = tex
		queue_redraw()

	func get_hero_texture() -> Texture2D:
		return _hero_texture

	func has_hero_texture() -> bool:
		return _hero_texture != null

	static func compute_cover_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
		if view_size.x <= 1.0 or view_size.y <= 1.0 or tex_size.x <= 1.0 or tex_size.y <= 1.0:
			return Rect2(Vector2.ZERO, view_size)
		var scale_factor: float = maxf(view_size.x / tex_size.x, view_size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * scale_factor
		var pos: Vector2 = (view_size - draw_size) * 0.5
		return Rect2(pos, draw_size)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), TacticalUiTheme.INK, true)
		if _hero_texture != null:
			draw_texture_rect(_hero_texture, compute_cover_rect(size, _hero_texture.get_size()), false)


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	resized.connect(_arrange)
	if _registry != null:
		_refresh_from_registry()
	_apply_suspend_save_visibility()
	_focus_default_button()


func configure(registry: DataRegistry, progress: ProgressManager = null) -> void:
	_registry = registry
	_progress = progress
	_ensure_ui_built()
	if _registry != null:
		_refresh_from_registry()
	else:
		var fallback_idx: int = _map_ids.find(_selected_map_id)
		if fallback_idx < 0:
			fallback_idx = 0
		_update_map_info(fallback_idx)


func set_suspend_save_info(has_save: bool, subtitle: String = "") -> void:
	_has_suspend_save = has_save
	_suspend_subtitle = subtitle.strip_edges()
	_ensure_ui_built()
	_apply_suspend_save_visibility()
	_focus_default_button()


func set_difficulty_display(difficulty_id: String) -> void:
	_difficulty_id = _normalize_difficulty(difficulty_id)
	_ensure_ui_built()
	_difficulty_btn.text = "Difficulty: %s" % _difficulty_display_name(_difficulty_id)


func get_difficulty_display() -> String:
	return _difficulty_id


func set_campaign_summary(enabled: bool, gold: int, mode: String) -> void:
	_campaign_summary_enabled = enabled
	_campaign_summary_gold = maxi(0, gold)
	_campaign_summary_mode = mode.strip_edges()
	_campaign_summary_set = true
	_ensure_ui_built()
	_refresh_campaign_summary()


func _refresh_campaign_summary() -> void:
	if _briefing_campaign_label == null:
		return
	_show_briefing_fact(_briefing_campaign_label, _campaign_summary_set)
	if not _campaign_summary_set:
		_briefing_campaign_label.text = ""
		return
	var mode_text: String = _campaign_summary_mode
	if mode_text == "":
		mode_text = "casual" if _campaign_summary_enabled else "skirmish"
	var display_mode: String = mode_text.capitalize()
	if _campaign_summary_enabled:
		_briefing_campaign_label.text = "%s, %d gold" % [display_mode, _campaign_summary_gold]
	else:
		_briefing_campaign_label.text = "Off, %s rules" % display_mode.to_lower()


static func _normalize_difficulty(raw: String) -> String:
	var clean: String = raw.strip_edges().to_lower()
	if DIFFICULTY_IDS.has(clean):
		return clean
	return "normal"


static func _difficulty_display_name(id: String) -> String:
	if DIFFICULTY_DISPLAY_NAMES.has(id):
		return String(DIFFICULTY_DISPLAY_NAMES[id])
	return "Normal"


func get_selected_map_id() -> String:
	if _map_selector != null and _map_selector.item_count > 0:
		var idx: int = _map_selector.selected
		if idx >= 0 and idx < _map_ids.size():
			return _map_ids[idx]
	return _selected_map_id


## Shows this map as the chosen one. An unknown map changes nothing.
func select_map(map_id: String) -> void:
	_ensure_ui_built()
	var index: int = _map_ids.find(map_id)
	if index < 0:
		return
	_map_selector.select(index)
	_update_map_info(index)


static func compute_backdrop_cover_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
	return _TitleBackdrop.compute_cover_rect(view_size, tex_size)


func on_pushed() -> void:
	_ensure_ui_built()
	_focus_default_button()


## Back from a screen above: the command that opened it is still the chosen one.
func on_revealed() -> void:
	if _active_ctrl != null and _active_ctrl.visible:
		UiScreen.focus_deferred(_active_ctrl)
	else:
		_focus_default_button()


func handle_semantic_action(action: String) -> bool:
	_ensure_ui_built()
	match action:
		"move_up", "move_down":
			if _is_console():
				_switch_console_row()
			else:
				_shift_focus(-1 if action == "move_up" else 1)
			return true
		"move_left", "move_right":
			var step: int = -1 if action == "move_left" else 1
			if _is_console() and _get_current_target_control() != _map_selector:
				_shift_focus(step)
			else:
				_cycle_map(step)
			return true
		"confirm":
			_activate_focused_control()
			return true
		"cancel":
			return true
		_:
			return false


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	theme = TacticalUiTheme.build_theme()
	_title_backdrop_texture = TacticalUiTheme.load_ui_texture(TEX_BACKDROP_TITLE)
	_build()
	# One placeholder map until configure(registry) runs.
	_populate_fallback_map()


func on_skin_changed() -> void:
	if not _ui_built:
		return
	var active: int = _focusable_controls().find(_get_current_target_control())
	var had_focus: bool = active >= 0 and _focusable_controls()[active].has_focus()
	if _refocus_index >= 0:
		# After another change in this frame, focus is still on its way to the chosen control.
		active = _refocus_index
		had_focus = true
	var map_index: int = _map_ids.find(_selected_map_id)
	UiScreen.remove_children(self)
	_build()
	_fill_map_selector(map_index)
	_update_map_info(map_index)
	if active >= 0:
		_active_ctrl = _focusable_controls()[active]
		if had_focus:
			_refocus_index = active
			UiScreen.focus_deferred(_active_ctrl)
			set.call_deferred(&"_refocus_index", -1)


# ---------------------------------------------------------------------------
# Layouts, chosen by the skin
#   flank    logo on top, menu at the left, briefing at the right
#   strip    logo on top, menu at the left, briefing along the bottom
#   column   a menu as high as the window, with the logo inside
#   console  logo on top, everything else in bars along the bottom
# ---------------------------------------------------------------------------

static func _is_console() -> bool:
	return TacticalUiTheme.layout("title") == "console"


static func _is_column() -> bool:
	return TacticalUiTheme.layout("title") == "column"


## A chest or column menu has room for the key hints; a banner ends in a point.
static func _has_hints_in_menu() -> bool:
	return TacticalUiTheme.layout("logo") == "left" \
		or (_is_column() and TacticalUiTheme.layout("briefing") != "top_right")


static func _is_menu_centered() -> bool:
	return TacticalUiTheme.layout("menu_align") == "center"


## Along the bottom of the window, instead of a card at the right.
static func _is_briefing_a_bar() -> bool:
	return TacticalUiTheme.layout("briefing") in ["bottom", "console"]


func _build() -> void:
	_selector_panel = null
	_hints_panel = null
	_menu_caption = null
	_menu_ornament = null
	_console_command = null

	var backdrop: _TitleBackdrop = _TitleBackdrop.new()
	var skin_art: Texture2D = TacticalUiTheme.picture("backdrop")
	backdrop.set_hero_texture(skin_art if skin_art != null else _title_backdrop_texture)
	_backdrop = backdrop
	add_child(_backdrop)

	_logo_box = _make_logo()
	if _is_console():
		_build_console()
	else:
		_build_menu()
	_build_mission_briefing_panel()
	if not _has_hints_in_menu():
		_hints_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_SLIM)
		_hints_panel.name = "TitleHints"
		_hints_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hints_panel.add_child(_make_hints())
		add_child(_hints_panel)
	if _logo_box.get_parent() == null:
		add_child(_logo_box)
	TacticalUiTheme.add_screen_border(self)

	for ctrl: Control in _focusable_controls():
		ctrl.focus_entered.connect(_on_control_highlighted.bind(ctrl))
		ctrl.mouse_entered.connect(_on_control_mouse_entered.bind(ctrl))
	for part: Control in [_menu_panel, _briefing_panel, _selector_panel, _hints_panel]:
		if part != null:
			part.minimum_size_changed.connect(_queue_arrange)
	_apply_suspend_save_visibility()
	_arrange()


func _focusable_controls() -> Array[Control]:
	return [
		_map_selector, _continue_button, _start_button, _campaign_button,
		_mod_manager_button, _controls_button, _quit_button,
	]


## Emblem over wordmark. Without a picture of the wordmark the title is written.
func _make_logo() -> VBoxContainer:
	var box: VBoxContainer = TacticalUiTheme.column(0)
	box.name = "GameTitle"
	for key: String in ["emblem", "logo"]:
		var shown: Texture2D = TacticalUiTheme.picture(key)
		if shown != null:
			var rect: TextureRect = TacticalUiTheme.picture_rect(shown)
			rect.name = key.capitalize()
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			rect.custom_minimum_size = shown.get_size()
			box.add_child(rect)
		elif key == "logo":
			var written: Label = TacticalUiTheme.label(GAME_TITLE, TacticalUiTheme.TEXT_DISPLAY)
			written.name = "Logo"
			written.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if TacticalUiTheme.layout("logo") == "in_menu":
				written.text = GAME_TITLE.replace(" ", "\n")
			box.add_child(written)
	return box


func _build_menu() -> void:
	_menu_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_TITLE_MENU)
	_menu_panel.name = "TitleMenu"
	add_child(_menu_panel)
	_menu_column = TacticalUiTheme.column(0)
	_menu_panel.add_child(_menu_column)
	_menu_column.custom_minimum_size.x = COLUMN_WIDTH
	if TacticalUiTheme.layout("logo") == "left":
		_menu_column.custom_minimum_size.x = CHEST_WIDTH
	elif TacticalUiTheme.layout("title") == "flank":
		_menu_column.custom_minimum_size.x = FLANK_WIDTH

	if TacticalUiTheme.layout("logo") == "in_menu":
		_menu_column.add_child(_logo_box)
		_menu_column.add_child(_make_gap(TacticalUiTheme.SPACE_S))
	var caption: Label = TacticalUiTheme.label("Battlefield", TacticalUiTheme.TEXT_CAPTION)
	if _is_menu_centered():
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_caption = TacticalUiTheme.column(0)
	_menu_caption.add_child(caption)
	_menu_caption.add_child(_make_gap(TacticalUiTheme.SPACE_XS))
	_menu_column.add_child(_menu_caption)
	_menu_column.add_child(_make_map_selector())
	if TacticalUiTheme.has_ornament("title_ornament"):
		_menu_ornament = TacticalUiTheme.column(0)
		_menu_ornament.add_child(_make_gap(TacticalUiTheme.SPACE_S))
		_menu_ornament.add_child(TacticalUiTheme.ornament("title_ornament"))
		_menu_column.add_child(_menu_ornament)
	_menu_column.add_child(_make_gap(TacticalUiTheme.SPACE_S))

	_command_box = TacticalUiTheme.column(0)
	_menu_column.add_child(_command_box)
	_build_commands()

	if _has_hints_in_menu():
		var free_space: Control = _make_gap(TacticalUiTheme.SPACE_S)
		free_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_menu_column.add_child(free_space)
		_menu_column.add_child(_make_hints())


## Two bars: map selector and briefing, and below them the commands side by side.
func _build_console() -> void:
	_menu_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_TITLE_MENU)
	_menu_panel.name = "TitleMenu"
	add_child(_menu_panel)
	_menu_column = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	_menu_panel.add_child(_menu_column)
	_command_box = TacticalUiTheme.row(0)
	_menu_column.add_child(_command_box)
	_build_commands()

	_selector_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_TITLE_MENU)
	_selector_panel.name = "TitleMap"
	add_child(_selector_panel)
	var choice: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	choice.alignment = BoxContainer.ALIGNMENT_CENTER
	_selector_panel.add_child(choice)
	var caption: Label = TacticalUiTheme.label("Battlefield", TacticalUiTheme.TEXT_CAPTION)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice.add_child(caption)
	choice.add_child(_make_map_selector())


func _build_commands() -> void:
	var is_console: bool = _is_console()
	_continue_section = TacticalUiTheme.column(0)
	_continue_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_section.visible = false
	_command_box.add_child(_continue_section)
	_continue_button = _make_command("Continue" if is_console else "Continue saved battle", _on_continue_pressed)
	_continue_section.add_child(_continue_button)
	_continue_subtitle_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	_continue_subtitle_label.clip_text = true
	_continue_subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _is_menu_centered():
		_continue_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var inset: Vector4 = _command_padding()
	var subtitle_box: MarginContainer = TacticalUiTheme.padding(
		roundi(inset.x), 0, roundi(inset.z), TacticalUiTheme.SPACE_XS
	)
	subtitle_box.add_child(_continue_subtitle_label)
	# Side by side, the line would not fit below its own button.
	(_menu_column if is_console else _continue_section).add_child(subtitle_box)

	_start_button = _make_command("Start skirmish", _on_start_pressed)
	_controls_button = _make_command("Settings" if is_console else "Settings and controls", _on_controls_pressed)
	_campaign_button = _make_command("Campaign" if is_console else "Campaign and convoy", _on_campaign_convoy_pressed)
	_campaign_button.name = "CampaignButton"
	_mod_manager_button = _make_command("Packs" if is_console else "Packs and replays", _on_mod_manager_pressed)
	_mod_manager_button.name = "ModManagerButton"
	_quit_button = _make_command("Quit", _on_quit_pressed)
	for btn: Button in [_start_button, _campaign_button, _mod_manager_button, _controls_button, _quit_button]:
		_command_box.add_child(btn)


## Commands have a frame each where they stand free, and are plain rows in a column.
static func _command_variation() -> StringName:
	if _is_column() or TacticalUiTheme.layout("title") == "strip":
		return TacticalUiTheme.BUTTON_MENU_ROW
	return TacticalUiTheme.BUTTON_TITLE


func _make_command(text: String, handler: Callable) -> Button:
	var btn: Button = TacticalUiTheme.button(text, _command_variation())
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER if _is_menu_centered() else HORIZONTAL_ALIGNMENT_LEFT
	var pad: Vector4 = _command_padding()
	_set_side_padding(btn, pad.x, pad.z)
	if _is_console():
		btn.custom_minimum_size.x = CONSOLE_COMMAND_WIDTH
	btn.pressed.connect(handler)
	btn.draw.connect(_draw_cursor.bind(btn))
	return btn


func _set_side_padding(btn: Button, left: float, right: float) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var made: StyleBox = theme.get_stylebox(state, btn.theme_type_variation).duplicate() as StyleBox
		made.content_margin_left = left
		made.content_margin_right = right
		btn.add_theme_stylebox_override(state, made)


## Left, top, right and bottom padding of a command, with room for the skin's cursor.
static func _command_padding() -> Vector4:
	var is_row: bool = _command_variation() == TacticalUiTheme.BUTTON_MENU_ROW
	var pad: Vector4 = TacticalUiTheme.box_padding("row" if is_row else "button")
	var cursor: Texture2D = TacticalUiTheme.picture("cursor")
	if cursor != null and not _is_console():
		pad.x += cursor.get_width() + TacticalUiTheme.SPACE_S
		if _is_menu_centered():
			pad.z = pad.x
	return pad


## The skin's pointer at the command with focus: in front of the text, on both sides of
## centred text, and on the lower edge of a console button.
func _draw_cursor(btn: Button) -> void:
	var cursor: Texture2D = TacticalUiTheme.picture("cursor")
	if cursor == null or not btn.has_focus(true):
		return
	var shown: Vector2 = cursor.get_size()
	if _is_console():
		btn.draw_texture(cursor, Vector2(roundf((btn.size.x - shown.x) * 0.5), btn.size.y - roundf(shown.y * 0.5)))
		return
	var from_edge: float = _command_padding().x - TacticalUiTheme.SPACE_S - shown.x
	var top: float = roundf((btn.size.y - shown.y) * 0.5)
	btn.draw_texture(cursor, Vector2(from_edge, top))
	if _is_menu_centered():
		# A negative width mirrors the picture in its place.
		var mirrored: Rect2 = Rect2(btn.size.x - from_edge - shown.x, top, -shown.x, shown.y)
		btn.draw_texture_rect(cursor, mirrored, false)


## The map's name between two arrows. A click on the name opens the list.
func _make_map_selector() -> OptionButton:
	_map_selector = TacticalUiTheme.option_button(TacticalUiTheme.OPTION_MENU_ROW)
	_map_selector.name = "MapSelector"
	_map_selector.item_selected.connect(_on_map_selected)
	var back: Texture2D = TacticalUiTheme.picture("arrow_left")
	var forward: Texture2D = TacticalUiTheme.picture("arrow_right")
	if back == null or forward == null:
		return _map_selector
	var pad: float = TacticalUiTheme.box_padding("selector").x
	var beside: float = pad + back.get_width() + TacticalUiTheme.SPACE_S
	_set_side_padding(_map_selector, beside, beside)
	_map_selector.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_selector.add_theme_icon_override("arrow", ImageTexture.new())
	_map_selector.add_theme_constant_override("arrow_margin", 0)
	for step: int in [-1, 1]:
		var arrow: Button = Button.new()
		arrow.theme_type_variation = TacticalUiTheme.BUTTON_BARE
		arrow.icon = back if step < 0 else forward
		arrow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.tooltip_text = "Previous map" if step < 0 else "Next map"
		arrow.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		arrow.set_anchors_preset(Control.PRESET_LEFT_WIDE if step < 0 else Control.PRESET_RIGHT_WIDE)
		var reach: float = back.get_width() + 2.0 * pad
		arrow.offset_left = 0.0 if step < 0 else -reach
		arrow.offset_right = reach if step < 0 else 0.0
		arrow.pressed.connect(_cycle_map.bind(step))
		_map_selector.add_child(arrow)
	return _map_selector


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_hint_config = config
	_hint_device = active_device
	if _hint_bar != null and is_instance_valid(_hint_bar):
		_show_hints()


func _show_hints() -> void:
	var is_console: bool = _is_console()
	_hint_bar.set_actions(_hint_config, _hint_device, [
		PackedStringArray(["move_left move_right" if is_console else "move_up move_down", "Move"]),
		PackedStringArray(["move_up move_down" if is_console else "move_left move_right", "Change map"]),
		PackedStringArray(["confirm", "Select"]),
	] as Array[PackedStringArray])


func _make_hints() -> TacticalUiTheme.HintBar:
	_hint_bar = TacticalUiTheme.hint_bar()
	_hint_bar.is_one_line = true
	_hint_bar.alignment = FlowContainer.ALIGNMENT_CENTER
	_show_hints()
	return _hint_bar


static func _make_gap(height: int) -> Control:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


# ---------------------------------------------------------------------------
# Placement
# ---------------------------------------------------------------------------

func _queue_arrange() -> void:
	if _is_arrange_queued or _is_arranging:
		return
	_is_arrange_queued = true
	_arrange_queued.call_deferred()


func _arrange_queued() -> void:
	_is_arrange_queued = false
	_arrange()


## Places everything for the window's size, with the roomiest step of FIT_STEPS that fits.
func _arrange() -> void:
	if not _ui_built or _menu_panel == null or _is_arranging:
		return
	_is_arranging = true
	var view: Vector2 = size
	if view.x <= 1.0 or view.y <= 1.0:
		view = Vector2(1280.0, 720.0)
	var margin: float = _page_margin()
	var briefing: Vector2 = _briefing_panel.get_combined_minimum_size()
	var bottom: float = view.y - _space_below_menu(margin, briefing.y)
	for step: Dictionary in FIT_STEPS:
		_apply_fit_step(step)
		var needed: float = _menu_height(briefing.y)
		if TacticalUiTheme.layout("title") == "flank" and TacticalUiTheme.layout("logo") == "center":
			# The briefing reaches below the logo as well.
			needed = maxf(needed, briefing.y)
		if _menu_top(margin) + needed <= bottom:
			break
	var menu: Vector2 = _menu_panel.get_combined_minimum_size()

	if _logo_box.get_parent() == self:
		var logo: Vector2 = _logo_box.get_combined_minimum_size()
		var logo_x: float = margin if TacticalUiTheme.layout("logo") == "left" else (view.x - logo.x) * 0.5
		_put(_logo_box, Rect2(logo_x, LOGO_TOP, logo.x, logo.y))
	if _is_console():
		var width: float = view.x - 2.0 * margin
		_put(_menu_panel, Rect2(margin, bottom - menu.y, width, menu.y))
		var bar: float = _menu_height(briefing.y) - menu.y - CONSOLE_GAP
		var bar_top: float = bottom - menu.y - CONSOLE_GAP - bar
		var share: float = roundf(width * CONSOLE_SELECTOR_SHARE)
		_put(_selector_panel, Rect2(margin, bar_top, share, bar))
		share += CONSOLE_GAP
		_put(_briefing_panel, Rect2(margin + share, bar_top, width - share, bar))
	else:
		# A menu with its hints inside, or in a column, reaches down to the margin.
		var is_tall: bool = _is_column() or _has_hints_in_menu()
		var top: float = _menu_top(margin)
		if not is_tall:
			top = maxf(top, bottom - menu.y)
		_put(_menu_panel, Rect2(margin, top, menu.x, bottom - top))
		_place_briefing(view, margin, briefing)
	if _hints_panel != null:
		var hints: Vector2 = _hints_panel.get_combined_minimum_size()
		var from_x: float = _menu_panel.get_rect().end.x if _is_column() else 0.0
		_put(_hints_panel, Rect2(
			from_x + (view.x - from_x - hints.x) * 0.5, view.y - TacticalUiTheme.screen_margin() - hints.y,
			hints.x, hints.y
		))
	_is_arranging = false


func _place_briefing(view: Vector2, margin: float, needed: Vector2) -> void:
	var left: float = view.x - margin - needed.x
	var menu: Rect2 = _menu_panel.get_rect()
	match TacticalUiTheme.layout("briefing"):
		"bottom":
			_put(_briefing_panel, Rect2(margin, menu.end.y + TacticalUiTheme.SPACE_S, view.x - 2.0 * margin, needed.y))
		"top_right":
			_put(_briefing_panel, Rect2(left, margin, needed.x, needed.y))
		"right":
			var height: float = maxf(menu.size.y, needed.y)
			_put(_briefing_panel, Rect2(left, menu.end.y - height, needed.x, height))
		_:
			_put(_briefing_panel, Rect2(left, view.y - margin - needed.y, needed.x, needed.y))


## Whole units, and even ones in pixel skins, so that no edge is blurred.
static func _put(ctrl: Control, rect: Rect2) -> void:
	var unit: float = 2.0 if TacticalUiTheme.is_pixel_skin() else 1.0
	ctrl.position = rect.position.snapped(Vector2(unit, unit))
	ctrl.size = rect.size.snapped(Vector2(unit, unit))


static func _page_margin() -> float:
	var is_wide: bool = TacticalUiTheme.layout("title") == "flank" and TacticalUiTheme.layout("logo") == "center"
	return float(PAGE_MARGIN if is_wide else TacticalUiTheme.screen_margin())


## The menu begins below the logo, whatever that measures.
func _menu_top(margin: float) -> float:
	if _logo_box.get_parent() != self:
		return margin
	return LOGO_TOP + _logo_box.get_combined_minimum_size().y + TacticalUiTheme.SPACE_XS


## In the console with the bar above the commands.
func _menu_height(briefing_height: float) -> float:
	var height: float = _menu_panel.get_combined_minimum_size().y
	if _is_console():
		height += CONSOLE_GAP + maxf(briefing_height, _selector_panel.get_combined_minimum_size().y)
	return height


## Space between the menu and the lower edge of the window.
func _space_below_menu(margin: float, briefing_height: float) -> float:
	var space: float = margin
	if TacticalUiTheme.layout("title") in ["strip", "console"] and _hints_panel != null:
		space += _hints_panel.get_combined_minimum_size().y + TacticalUiTheme.SPACE_S
	if TacticalUiTheme.layout("briefing") == "bottom":
		space += briefing_height + TacticalUiTheme.SPACE_S
	return space


func _apply_fit_step(step: Dictionary) -> void:
	for ctrl: Control in _focusable_controls():
		ctrl.custom_minimum_size.y = float(step["row"])
	if _command_variation() == TacticalUiTheme.BUTTON_TITLE and not _is_console():
		_command_box.add_theme_constant_override("separation", int(step["gap"]))
	for extra: Control in [_menu_caption, _menu_ornament]:
		if extra != null:
			extra.visible = bool(step["ornament"])
	var logo_scale: float = float(step["logo"])
	for child: Node in _logo_box.get_children():
		var rect: TextureRect = child as TextureRect
		if rect == null:
			continue
		if TacticalUiTheme.is_pixel_skin():
			# Pixel art cannot shrink a little; at last it gives up the emblem instead.
			rect.visible = logo_scale >= 0.7 or rect.name == &"Logo"
		else:
			rect.custom_minimum_size = (rect.texture.get_size() * logo_scale).round()


func _populate_fallback_map() -> void:
	_map_ids = [DEFAULT_MAP_ID]
	_map_names = PackedStringArray(["Demo Skirmish"])
	_selected_map_id = DEFAULT_MAP_ID
	_fill_map_selector(0)
	_apply_briefing_data(_compute_briefing_data(null, DEFAULT_MAP_ID))


func _refresh_from_registry() -> void:
	if _registry == null or not _ui_built:
		return
	var ids: PackedStringArray = _registry.list_ids("maps")
	if ids.is_empty():
		_populate_fallback_map()
		return
	_map_ids.clear()
	_map_names.clear()
	for mid: String in ids:
		var mdef: MapDef = _registry.get_map_def(mid)
		_map_ids.append(mid)
		_map_names.append(mdef.name if mdef != null and mdef.name != "" else mid)
	var chosen_idx: int = _map_ids.find(_selected_map_id)
	if chosen_idx < 0:
		chosen_idx = maxi(0, _map_ids.find(DEFAULT_MAP_ID))
	_fill_map_selector(chosen_idx)
	_update_map_info(chosen_idx)


func _fill_map_selector(selected: int) -> void:
	_map_selector.clear()
	for i: int in range(_map_names.size()):
		_map_selector.add_item(_map_names[i], i)
	_map_selector.select(clampi(selected, 0, _map_names.size() - 1))


func _update_map_info(index: int) -> void:
	if index < 0 or index >= _map_ids.size():
		return
	var mid: String = _map_ids[index]
	_selected_map_id = mid
	var mdef: MapDef = _registry.get_map_def(mid) if _registry != null else null
	_apply_briefing_data(_compute_briefing_data(mdef, mid))


# ---------------------------------------------------------------------------
# Briefing for the selected map
# ---------------------------------------------------------------------------

func _build_mission_briefing_panel() -> void:
	_briefing_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_TITLE_BRIEFING)
	_briefing_panel.name = "MissionBriefingPanel"
	add_child(_briefing_panel)
	_briefing_header_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_HEADING)
	_briefing_header_label.name = "BriefingHeaderLabel"
	_briefing_objective_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_OBJECTIVE)
	_briefing_objective_label.name = "BriefingObjectiveLabel"
	_difficulty_btn = TacticalUiTheme.button("", TacticalUiTheme.BUTTON_SECONDARY)
	_difficulty_btn.name = "TitleDifficultyButton"
	_difficulty_btn.text = "Difficulty: %s" % _difficulty_display_name(_difficulty_id)
	_difficulty_btn.focus_mode = Control.FOCUS_NONE
	_difficulty_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_difficulty_btn.pressed.connect(_on_difficulty_pressed)

	if _is_briefing_a_bar():
		_build_briefing_bar()
	else:
		_build_briefing_card()

	_briefing_forces_label = _add_briefing_fact("Your units", "BriefingForcesLabel")
	_briefing_allies_label = _add_briefing_fact("Allies", "BriefingAlliesLabel")
	_briefing_threat_label = _add_briefing_fact("Enemies", "BriefingThreatLabel")
	_briefing_commander_label = _add_briefing_fact("Commander", "BriefingCommanderLabel")
	_briefing_reinforcements_label = _add_briefing_fact("More arrive", "BriefingReinforcementsLabel")
	_briefing_fog_label = _add_briefing_fact("Fog of war", "BriefingFogLabel")
	_briefing_size_label = _add_briefing_fact("Map size", "BriefingSizeLabel")
	_briefing_status_label = _add_briefing_fact("Record", "BriefingStatusLabel")
	_briefing_campaign_label = _add_briefing_fact("Campaign", "BriefingCampaignLabel")
	_refresh_campaign_summary()


func _build_briefing_card() -> void:
	_briefing_panel.custom_minimum_size.x = BRIEFING_PANEL_WIDTH
	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	column.name = "BriefingVBox"
	_briefing_panel.add_child(column)
	var heading: VBoxContainer = TacticalUiTheme.column(0)
	column.add_child(heading)
	heading.add_child(_briefing_header_label)
	heading.add_child(_briefing_objective_label)
	if _is_menu_centered():
		_briefing_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_briefing_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(TacticalUiTheme.ornament())
	_briefing_facts = TacticalUiTheme.facts()
	column.add_child(_briefing_facts)
	# Takes up the slack where the card is as high as the menu.
	_difficulty_btn.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	column.add_child(_difficulty_btn)


func _build_briefing_bar() -> void:
	var line: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_XL)
	line.name = "BriefingVBox"
	_briefing_panel.add_child(line)
	var words: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(words)
	# The selector next to the bar already shows the map's name.
	_briefing_header_label.visible = false
	words.add_child(_briefing_header_label)
	words.add_child(_briefing_objective_label)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", TacticalUiTheme.SPACE_XL)
	flow.add_theme_constant_override("v_separation", TacticalUiTheme.SPACE_XS)
	_briefing_facts = flow
	words.add_child(flow)
	_difficulty_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_difficulty_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_difficulty_btn)


func _add_briefing_fact(fact_name: String, node_name: String) -> Label:
	var value: Label = null
	if _briefing_facts is GridContainer:
		value = TacticalUiTheme.add_fact(_briefing_facts as GridContainer, fact_name, "", false)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		value = TacticalUiTheme.add_stat(_briefing_facts, fact_name, "")
	value.name = node_name
	return value


## In a bar each name and value are a pair of their own, which has to go with them.
func _show_briefing_fact(value_label: Label, shown: bool) -> void:
	if _briefing_facts is GridContainer:
		TacticalUiTheme.show_fact(value_label, shown)
	else:
		(value_label.get_parent() as Control).visible = shown


func _compute_briefing_data(mdef: MapDef, map_id: String) -> Dictionary:
	var progress_info: Dictionary = _compute_progress_info(map_id)
	if mdef == null:
		return {
			"type_tag": "—",
			"objective_label": "Mission data unavailable",
			"forces_text": "Player: 0  •  Allied: 0  •  Enemy: 0",
			"threat_text": "Enemy threat: 0 total",
			"commander_text": "",
			"show_commander": false,
			"reinforcements_text": "No reinforcements reported",
			"has_reinforcements": false,
			"cutscene_text": "No briefing cutscene",
			"progress_cleared": bool(progress_info.get("cleared", false)),
			"progress_text": String(progress_info.get("text", "Not yet cleared")),
			"fog_enabled": false,
			"fog_text": "",
			"player_count": 0,
			"ally_count": 0,
			"enemy_count": 0,
			"enemy_reinforcement_count": 0,
			"enemy_threat_total": 0,
			"reinforcement_wave_count": 0,
			"intro_beat_count": 0,
			"objective_type": "rout",
			"map_id": map_id,
			"map_name": map_id.replace("_", " ").capitalize(),
			"size_text": "",
			"waves_text": "",
			"record_text": String(progress_info.get("record_text", "Not cleared yet")),
		}

	var objective: Dictionary = {}
	if mdef.objective is Dictionary:
		objective = mdef.objective as Dictionary
	var obj_type: String = String(objective.get("type", "rout")).strip_edges().to_lower()
	if obj_type == "":
		obj_type = "rout"
	var turns: int = maxi(0, int(objective.get("turns", 0)))
	var boss_id: String = String(objective.get("boss_id", "")).strip_edges()

	var type_tag: String = _format_objective_type_tag(obj_type, turns)
	var objective_label: String = String(objective.get("label", "")).strip_edges()
	if objective_label == "":
		objective_label = _auto_objective_label(obj_type, turns)
	objective_label = _truncate_briefing_text(objective_label, BRIEFING_MAX_OBJECTIVE_CHARS)

	var player_count: int = 0
	var ally_count: int = 0
	var enemy_count: int = 0
	for spawn: Dictionary in mdef.spawns:
		var fac: String = String(spawn.get("faction", "")).strip_edges().to_lower()
		match fac:
			"player":
				player_count += 1
			"ally":
				ally_count += 1
			"enemy":
				enemy_count += 1
			_:
				pass

	var wave_count: int = mdef.reinforcements.size()
	var enemy_reinforcement_count: int = 0
	var wave_descriptions: Array[String] = []
	for i: int in range(wave_count):
		var wave: Dictionary = mdef.reinforcements[i]
		var wave_faction: String = String(wave.get("faction", "")).strip_edges()
		var phase: String = String(wave.get("phase", "")).strip_edges()
		var phase_display: String = phase
		if phase_display == "":
			phase_display = wave_faction
		if phase_display == "":
			phase_display = "any"
		if i < BRIEFING_MAX_WAVES_LISTED:
			wave_descriptions.append("Turn %d (%s)" % [maxi(0, int(wave.get("turn", 0))), phase_display.to_lower()])
		var raw_spawns: Variant = wave.get("spawns", [])
		if raw_spawns is Array:
			for raw_spawn: Variant in (raw_spawns as Array):
				if raw_spawn is Dictionary:
					var spawn_dict: Dictionary = raw_spawn as Dictionary
					var spawn_faction: String = String(spawn_dict.get("faction", "")).strip_edges().to_lower()
					if spawn_faction == "":
						spawn_faction = wave_faction.to_lower()
					if spawn_faction == "enemy":
						enemy_reinforcement_count += 1

	var reinforcements_text: String = "No reinforcements reported"
	if wave_count > 0:
		reinforcements_text = "Reinforcements: " + ", ".join(wave_descriptions)
		if wave_count > BRIEFING_MAX_WAVES_LISTED:
			reinforcements_text += " (+%d more)" % (wave_count - BRIEFING_MAX_WAVES_LISTED)
		reinforcements_text = _truncate_briefing_text(reinforcements_text, BRIEFING_MAX_REINFORCEMENTS_CHARS)

	var enemy_total: int = enemy_count + enemy_reinforcement_count
	var threat_text: String = "Enemy threat: %d total" % enemy_total
	if enemy_reinforcement_count > 0:
		threat_text = "Enemy threat: %d total (%d initial + %d reinforcements)" % [
			enemy_total, enemy_count, enemy_reinforcement_count
		]

	var boss_name: String = ""
	var show_commander: bool = false
	var commander_text: String = ""
	if obj_type == "defeat_boss" and boss_id != "":
		show_commander = true
		boss_name = _resolve_boss_display_name(boss_id, mdef.spawns)
		commander_text = "Commander: %s" % _truncate_briefing_text(boss_name, BRIEFING_MAX_COMMANDER_CHARS)

	var intro_count: int = mdef.intro_cutscene.size()
	var cutscene_text: String = "No briefing cutscene"
	if intro_count > 0:
		var beat_word: String = "beat" if intro_count == 1 else "beats"
		cutscene_text = "Briefing: %d cutscene %s" % [intro_count, beat_word]

	var fog_on: bool = _is_map_fog_enabled(mdef)
	var fog_text: String = "FOG OF WAR — hidden enemies until scouted" if fog_on else ""

	return {
		"type_tag": type_tag,
		"objective_label": objective_label,
		"forces_text": "Player: %d  •  Allied: %d  •  Enemy: %d" % [player_count, ally_count, enemy_count],
		"threat_text": threat_text,
		"commander_text": commander_text,
		"show_commander": show_commander,
		"boss_name": boss_name,
		"reinforcements_text": reinforcements_text,
		"has_reinforcements": wave_count > 0,
		"cutscene_text": cutscene_text,
		"progress_cleared": bool(progress_info.get("cleared", false)),
		"progress_text": String(progress_info.get("text", "Not yet cleared")),
		"fog_enabled": fog_on,
		"fog_text": fog_text,
		"player_count": player_count,
		"ally_count": ally_count,
		"enemy_count": enemy_count,
		"enemy_reinforcement_count": enemy_reinforcement_count,
		"enemy_threat_total": enemy_total,
		"reinforcement_wave_count": wave_count,
		"intro_beat_count": intro_count,
		"objective_type": obj_type,
		"map_id": map_id,
		"map_name": mdef.name if mdef.name != "" else map_id,
		"size_text": "%d × %d" % [mdef.width, mdef.height],
		"waves_text": _format_waves_text(mdef.reinforcements),
		"record_text": String(progress_info.get("record_text", "Not cleared yet")),
	}


## "Turn 3, turn 5 and 2 more". Allied waves are named; enemy ones are the default.
static func _format_waves_text(waves: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(mini(waves.size(), BRIEFING_MAX_WAVES_LISTED)):
		var wave: Dictionary = waves[i]
		var part: String = "turn %d" % maxi(0, int(wave.get("turn", 0)))
		var side: String = String(wave.get("faction", "")).strip_edges().to_lower()
		if side != "" and side != "enemy":
			part += " (%s)" % side
		if not parts.has(part):
			parts.append(part)
	var text: String = ", ".join(parts)
	if waves.size() > BRIEFING_MAX_WAVES_LISTED:
		text += " and %d more" % (waves.size() - BRIEFING_MAX_WAVES_LISTED)
	return text.substr(0, 1).to_upper() + text.substr(1)


func _is_map_fog_enabled(mdef: MapDef) -> bool:
	if mdef == null:
		return false
	for prop: Dictionary in mdef.get_property_list():
		if String(prop.get("name", "")) == "fog_of_war":
			return bool(mdef.get("fog_of_war"))
	return false


func _fetch_progress_record(map_id: String) -> Dictionary:
	if _progress == null or map_id == "":
		return {}
	if _progress.has_method("get_map_record"):
		var raw: Variant = _progress.call("get_map_record", map_id)
		if raw is Dictionary:
			return raw as Dictionary
	return {}


func _fetch_map_badges(map_id: String) -> Array[String]:
	var badges: Array[String] = []
	if _progress == null or map_id == "" or not _progress.has_method("get_map_badges"):
		return badges
	var raw: Variant = _progress.call("get_map_badges", map_id)
	var entries: Array = []
	if raw is Array:
		entries = raw as Array
	elif raw is PackedStringArray:
		for entry: String in (raw as PackedStringArray):
			entries.append(entry)
	elif raw is Dictionary:
		var raw_dict: Dictionary = raw as Dictionary
		if raw_dict.has("badges") and (raw_dict["badges"] is Array or raw_dict["badges"] is PackedStringArray):
			var nested: Variant = raw_dict["badges"]
			if nested is Array:
				entries = nested as Array
			else:
				for entry: String in (nested as PackedStringArray):
					entries.append(entry)
		else:
			for key: Variant in raw_dict.keys():
				if bool(raw_dict[key]):
					entries.append(key)
	elif raw is String:
		var single: String = (raw as String).strip_edges()
		if single != "":
			entries.append(single)
	for entry: Variant in entries:
		var label: String = ""
		if entry is String or entry is StringName:
			label = _format_badge_label(String(entry))
		elif entry is Dictionary:
			var d: Dictionary = entry as Dictionary
			for key: String in ["label", "name", "id", "badge_id"]:
				var val: String = String(d.get(key, "")).strip_edges()
				if val != "":
					label = _format_badge_label(val)
					break
		if label != "" and not badges.has(label):
			badges.append(label)
	if badges.size() > 1:
		badges.sort_custom(func(a: String, b: String) -> bool:
			return _badge_priority(a) < _badge_priority(b)
		)
	return badges


static func _badge_priority(label: String) -> int:
	match label:
		"Ironman":
			return 0
		"No Deaths":
			return 1
		"Speed":
			return 2
		"Trial":
			return 3
		_:
			return 10


static func _format_badge_label(raw: String) -> String:
	var key: String = raw.strip_edges()
	if key.begins_with("★"):
		key = key.substr(1).strip_edges()
	if key == "":
		return ""
	match key.to_lower():
		"no_rollback", "ironman":
			return "Ironman"
		"no_casualties", "no_deaths":
			return "No Deaths"
		"speed_clear", "speed":
			return "Speed"
		"trial_clear", "trial":
			return "Trial"
		_:
			return key.replace("_", " ").capitalize()


static func _format_badges_text(badges: Array[String]) -> String:
	if badges.is_empty():
		return ""
	return "★ " + " · ".join(badges)


func _compute_progress_info(map_id: String) -> Dictionary:
	var record: Dictionary = _fetch_progress_record(map_id)
	var badges: Array[String] = _fetch_map_badges(map_id)
	var badges_text: String = _format_badges_text(badges)
	var cleared: bool = bool(record.get("cleared", false))
	if not cleared and _progress != null and _progress.has_method("has_cleared"):
		cleared = bool(_progress.call("has_cleared", map_id))
	if not cleared:
		var uncleared_text: String = "Not yet cleared"
		if badges_text != "":
			uncleared_text += " — " + badges_text
		var uncleared_parts: Array[String] = ["Not cleared yet"]
		uncleared_parts.append_array(badges)
		return {
			"cleared": false,
			"text": uncleared_text,
			"record_text": ", ".join(uncleared_parts),
			"record": record,
			"badges": badges,
			"badges_text": badges_text,
		}

	var details: Array[String] = []
	var best_rank: String = String(record.get("best_rank", "")).strip_edges().to_upper()
	var best_turns: int = int(record.get("best_turns", 0))
	var clears: int = int(record.get("clears", record.get("victories", 1)))
	if best_rank != "":
		details.append("Best Rank %s" % best_rank)
	if best_turns > 0:
		details.append("Best %d turns" % best_turns)
	if clears > 0:
		details.append("%d %s" % [clears, "clear" if clears == 1 else "clears"])
	var status_text: String = "Cleared ✓"
	if not details.is_empty():
		status_text += " — " + " · ".join(details)
	if badges_text != "":
		status_text += " — " + badges_text
	var record_parts: Array[String] = []
	if best_rank != "":
		record_parts.append("Rank %s" % best_rank)
	if best_turns > 0:
		record_parts.append("%d turns" % best_turns)
	if clears > 0:
		record_parts.append("%d %s" % [clears, "clear" if clears == 1 else "clears"])
	if record_parts.is_empty():
		record_parts.append("Cleared")
	record_parts.append_array(badges)
	return {
		"cleared": true,
		"text": status_text,
		"record_text": ", ".join(record_parts),
		"record": record,
		"badges": badges,
		"badges_text": badges_text,
	}


func _format_objective_type_tag(obj_type: String, turns: int) -> String:
	match obj_type:
		"rout":
			return "ROUT"
		"defeat_boss":
			return "DEFEAT BOSS"
		"survive_turns":
			return "SURVIVE %d TURNS" % turns if turns > 0 else "SURVIVE TURNS"
		"seize":
			return "SEIZE"
		_:
			if obj_type == "":
				return "OBJECTIVE"
			return obj_type.replace("_", " ").to_upper()


func _auto_objective_label(obj_type: String, turns: int) -> String:
	match obj_type:
		"rout":
			return "Rout all enemy forces"
		"defeat_boss":
			return "Defeat the enemy commander"
		"survive_turns":
			return "Survive %d turns" % turns if turns > 0 else "Survive the enemy assault"
		"seize":
			return "Seize the objective"
		_:
			return "Complete the mission objective"


func _resolve_boss_display_name(boss_id: String, spawns: Array[Dictionary]) -> String:
	for spawn: Dictionary in spawns:
		if String(spawn.get("unit_id", "")).strip_edges() == boss_id:
			var display_name: String = String(spawn.get("display_name", "")).strip_edges()
			if display_name != "":
				return display_name
			var char_id: String = String(spawn.get("character_id", "")).strip_edges()
			if _registry != null and char_id != "":
				var cdef: CharacterDef = _registry.get_character_def(char_id)
				if cdef != null and cdef.name.strip_edges() != "":
					return cdef.name
			break
	if _registry != null:
		var direct: CharacterDef = _registry.get_character_def(boss_id)
		if direct != null and direct.name.strip_edges() != "":
			return direct.name
	return boss_id


static func _truncate_briefing_text(text: String, max_chars: int) -> String:
	var clean: String = text.strip_edges()
	if max_chars <= 0 or clean.length() <= max_chars:
		return clean
	if max_chars <= 1:
		return "…"
	return clean.substr(0, max_chars - 1).strip_edges() + "…"


func _apply_briefing_data(data: Dictionary) -> void:
	if _briefing_panel == null:
		return
	_briefing_header_label.text = String(data.get("map_name", ""))
	_briefing_objective_label.text = String(data.get("objective_label", "Mission data unavailable"))
	_briefing_forces_label.text = str(int(data.get("player_count", 0)))
	_set_optional_fact(_briefing_allies_label, _count_text(int(data.get("ally_count", 0))))
	var arriving: int = int(data.get("enemy_reinforcement_count", 0))
	_briefing_threat_label.text = str(int(data.get("enemy_count", 0)))
	if arriving > 0:
		_briefing_threat_label.text += ", then %d more" % arriving
	_set_optional_fact(
		_briefing_commander_label,
		String(data.get("boss_name", "")) if bool(data.get("show_commander", false)) else ""
	)
	_set_optional_fact(_briefing_reinforcements_label, String(data.get("waves_text", "")))
	_set_optional_fact(
		_briefing_fog_label,
		_fog_text() if bool(data.get("fog_enabled", false)) else ""
	)
	_set_optional_fact(_briefing_size_label, String(data.get("size_text", "")))
	_briefing_status_label.text = String(data.get("record_text", "Not cleared yet"))


## A row with nothing to say is left out instead of reading "none".
func _set_optional_fact(value_label: Label, text: String) -> void:
	value_label.text = text
	_show_briefing_fact(value_label, text != "")


static func _fog_text() -> String:
	return "Enemies hidden" if _is_briefing_a_bar() else "Enemies stay hidden until scouted"


static func _count_text(count: int) -> String:
	return str(count) if count > 0 else ""


func _apply_suspend_save_visibility() -> void:
	if not _ui_built:
		return
	if _continue_section != null:
		_continue_section.visible = _has_suspend_save
	if _continue_button != null:
		_continue_button.visible = _has_suspend_save
		_continue_button.focus_mode = Control.FOCUS_ALL if _has_suspend_save else Control.FOCUS_NONE
	if _continue_subtitle_label != null:
		_continue_subtitle_label.text = _suspend_subtitle.replace(" — ", ", ")
		if _is_console():
			_continue_subtitle_label.text = "Saved battle: " + _continue_subtitle_label.text
		_continue_subtitle_label.visible = _has_suspend_save and not _suspend_subtitle.is_empty()
		(_continue_subtitle_label.get_parent() as Control).visible = _continue_subtitle_label.visible
	_rebuild_focus_ring()


func _rebuild_focus_ring() -> void:
	_focus_ring.clear()
	for ctrl: Control in _focusable_controls():
		if ctrl == null or (ctrl == _continue_button and not _has_suspend_save):
			continue
		ctrl.focus_mode = Control.FOCUS_ALL
		# In the console the selector is a row of its own above the commands.
		if ctrl != _map_selector or not _is_console():
			_focus_ring.append(ctrl)
	var count: int = _focus_ring.size()
	for i: int in range(count):
		var ctrl: Control = _focus_ring[i]
		var before: NodePath = ctrl.get_path_to(_focus_ring[(i - 1 + count) % count])
		var after: NodePath = ctrl.get_path_to(_focus_ring[(i + 1) % count])
		if _is_console():
			ctrl.focus_neighbor_left = before
			ctrl.focus_neighbor_right = after
			ctrl.focus_neighbor_top = ctrl.get_path_to(_map_selector)
			ctrl.focus_neighbor_bottom = ctrl.focus_neighbor_top
		else:
			ctrl.focus_neighbor_top = before
			ctrl.focus_neighbor_bottom = after
	if _is_console():
		_map_selector.focus_neighbor_top = _map_selector.get_path_to(_start_button)
		_map_selector.focus_neighbor_bottom = _map_selector.focus_neighbor_top


func _focus_default_button() -> void:
	var default_btn: Button = _continue_button if (_has_suspend_save and _continue_button != null and _continue_button.visible) else _start_button
	if default_btn == null:
		return
	_active_ctrl = default_btn
	if default_btn.is_inside_tree() and default_btn.focus_mode != Control.FOCUS_NONE:
		UiScreen.focus_deferred(default_btn)


func _focus_control(ctrl: Control) -> void:
	if ctrl == null:
		return
	_active_ctrl = ctrl
	if ctrl.is_inside_tree() and ctrl.focus_mode != Control.FOCUS_NONE:
		ctrl.grab_focus()


func _get_current_target_control() -> Control:
	for ctrl: Control in _focusable_controls():
		if ctrl != null and ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	return _active_ctrl


## Console: from the commands up to the map selector, and back to the command left before.
func _switch_console_row() -> void:
	var current: Control = _get_current_target_control()
	if current == _map_selector:
		_focus_control(_console_command if _focus_ring.has(_console_command) else _start_button)
	else:
		_console_command = current
		_focus_control(_map_selector)


func _shift_focus(step: int) -> void:
	if _focus_ring.is_empty():
		return
	var current: Control = _get_current_target_control()
	var cur_idx: int = _focus_ring.find(current)
	if cur_idx < 0:
		cur_idx = 1 if _focus_ring.size() > 1 else 0
	var next_idx: int = (cur_idx + step + _focus_ring.size()) % _focus_ring.size()
	_focus_control(_focus_ring[next_idx])


func _cycle_map(step: int) -> void:
	if _map_selector == null or _map_selector.item_count <= 1:
		return
	var next_idx: int = (_map_selector.selected + step + _map_selector.item_count) % _map_selector.item_count
	_map_selector.select(next_idx)
	_on_map_selected(next_idx)


func _activate_focused_control() -> void:
	var target: Control = _get_current_target_control()
	if target == _continue_button and _has_suspend_save:
		_on_continue_pressed()
	elif target == _start_button:
		_on_start_pressed()
	elif target == _controls_button:
		_on_controls_pressed()
	elif target == _campaign_button:
		_on_campaign_convoy_pressed()
	elif target == _mod_manager_button:
		_on_mod_manager_pressed()
	elif target == _quit_button:
		_on_quit_pressed()
	elif target == _map_selector:
		if _map_selector.item_count > 1:
			_cycle_map(1)
		else:
			_focus_default_button()
	elif _has_suspend_save and _continue_button != null and _continue_button.visible:
		_focus_control(_continue_button)
	elif _start_button != null:
		_focus_control(_start_button)


func _on_control_highlighted(ctrl: Control) -> void:
	_active_ctrl = ctrl


func _on_control_mouse_entered(ctrl: Control) -> void:
	_active_ctrl = ctrl
	if ctrl.focus_mode != Control.FOCUS_NONE and is_inside_tree():
		ctrl.grab_focus()


func _on_map_selected(index: int) -> void:
	_update_map_info(index)


func _on_continue_pressed() -> void:
	if _has_suspend_save:
		continue_save_requested.emit()


func _on_start_pressed() -> void:
	start_game_requested.emit(get_selected_map_id())


func _on_controls_pressed() -> void:
	controls_requested.emit()


func _on_campaign_convoy_pressed() -> void:
	campaign_convoy_requested.emit()


func _on_mod_manager_pressed() -> void:
	mod_manager_requested.emit()


func _on_difficulty_pressed() -> void:
	var idx: int = DIFFICULTY_IDS.find(_difficulty_id)
	var next_idx: int = (idx + 1) % DIFFICULTY_IDS.size() if idx >= 0 else 1
	set_difficulty_display(String(DIFFICULTY_IDS[next_idx]))
	difficulty_cycle_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()
