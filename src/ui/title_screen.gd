class_name TitleScreen
extends UiScreen
## Atmospheric code-built placeholder Title Screen for Noname Tactical RPG.
## Populates skirmish maps and pack counts dynamically from DataRegistry.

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
const TEX_TITLE_SILHOUETTE: String = "res://assets/ui/title_silhouette.png"
const BRIEFING_PANEL_WIDTH: float = 380.0
const BRIEFING_TEXT_WIDTH: float = 352.0
const BRIEFING_MAX_OBJECTIVE_CHARS: int = 110
const BRIEFING_MAX_COMMANDER_CHARS: int = 64
const BRIEFING_MAX_REINFORCEMENTS_CHARS: int = 120
const BRIEFING_MAX_WAVES_LISTED: int = 4

var _ui_built: bool = false
var _title_backdrop_texture: Texture2D = null
var _title_silhouette_texture: Texture2D = null
var _registry: DataRegistry = null
var _progress: ProgressManager = null
var _map_ids: Array[String] = []
var _selected_map_id: String = DEFAULT_MAP_ID
var _has_suspend_save: bool = false
var _suspend_subtitle: String = ""
var _difficulty_id: String = "normal"

var _backdrop: Control = null
var _engine_tag_label: Label = null
var _packs_label: Label = null
var _map_selector: OptionButton = null
var _map_info_label: Label = null

# Mission Briefing panel (compact pre-battle telegraphing for selected MapDef)
var _briefing_panel: PanelContainer = null
var _briefing_header_label: Label = null
var _briefing_type_tag_panel: PanelContainer = null
var _briefing_type_tag_style: StyleBoxFlat = null
var _briefing_type_tag_label: Label = null
var _briefing_objective_label: Label = null
var _briefing_forces_label: Label = null
var _briefing_threat_label: Label = null
var _briefing_commander_label: Label = null
var _briefing_reinforcements_label: Label = null
var _briefing_cutscene_label: Label = null
var _briefing_status_label: Label = null
var _briefing_fog_label: Label = null
var _briefing_campaign_panel: PanelContainer = null
var _briefing_campaign_label: Label = null
var _difficulty_btn: Button = null
var _difficulty_button: Button = null
var _continue_section: VBoxContainer = null
var _continue_button: Button = null
var _continue_subtitle_label: Label = null
var _start_button: Button = null
var _controls_button: Button = null
var _campaign_button: Button = null
var _mod_manager_button: Button = null
var _quit_button: Button = null
var _campaign_summary_enabled: bool = false
var _campaign_summary_gold: int = 0
var _campaign_summary_mode: String = "skirmish"
var _campaign_summary_set: bool = false

var _focus_ring: Array[Control] = []
var _pointer_map: Dictionary = {}
var _pointer_anim_time: float = 0.0
var _active_pointer_ctrl: Control = null


class _TitleBackdrop extends Control:
	var _hero_texture: Texture2D = null
	var _silhouette_texture: Texture2D = null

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

	func set_silhouette_texture(tex: Texture2D) -> void:
		_silhouette_texture = tex
		queue_redraw()

	func has_silhouette_texture() -> bool:
		return _silhouette_texture != null

	func _draw_silhouette_strip(rect: Rect2) -> void:
		if _silhouette_texture == null:
			return
		var tex_size: Vector2 = _silhouette_texture.get_size()
		if tex_size.x <= 1.0 or tex_size.y <= 1.0:
			return
		var draw_w: float = rect.size.x
		var draw_h: float = draw_w * (tex_size.y / tex_size.x)
		var pos: Vector2 = Vector2(rect.position.x, rect.position.y + rect.size.y - draw_h)
		draw_texture_rect(_silhouette_texture, Rect2(pos, Vector2(draw_w, draw_h)), false)

	static func compute_cover_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
		if view_size.x <= 1.0 or view_size.y <= 1.0 or tex_size.x <= 1.0 or tex_size.y <= 1.0:
			return Rect2(Vector2.ZERO, view_size)
		var scale_factor: float = maxf(view_size.x / tex_size.x, view_size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * scale_factor
		var pos: Vector2 = (view_size - draw_size) * 0.5
		return Rect2(pos, draw_size)

	func _draw() -> void:
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			return

		if _hero_texture != null:
			_draw_hero_backdrop(rect)
			_draw_silhouette_strip(rect)
			return

		# 1. Deep midnight-slate vertical gradient backdrop
		var bands: int = 36
		var top_col: Color = Color("#0b101c")
		var mid_col: Color = Color("#162136")
		var bot_col: Color = Color("#080b12")
		for i: int in range(bands):
			var t0: float = float(i) / float(bands)
			var t1: float = float(i + 1) / float(bands)
			var tm: float = (t0 + t1) * 0.5
			var band_col: Color = top_col.lerp(mid_col, tm / 0.42) if tm < 0.42 else mid_col.lerp(bot_col, (tm - 0.42) / 0.58)
			var y0: float = floor(t0 * size.y)
			var y1: float = ceil(t1 * size.y)
			draw_rect(Rect2(0.0, y0, size.x, maxf(1.0, y1 - y0)), band_col, true)

		# 2. Subtle atmospheric radial glows behind emblem & menu
		var center_x: float = size.x * 0.5
		var emblem_center: Vector2 = Vector2(center_x, size.y * 0.22)
		var max_glow_r: float = minf(size.x, size.y) * 0.46
		for ring: int in range(10, 0, -1):
			var frac: float = float(ring) / 10.0
			var r: float = max_glow_r * frac
			var alpha: float = (1.0 - frac) * 0.032
			draw_circle(emblem_center, r, Color(0.88, 0.72, 0.32, alpha))

		var menu_center: Vector2 = Vector2(center_x, size.y * 0.58)
		for ring: int in range(8, 0, -1):
			var frac: float = float(ring) / 8.0
			var r: float = max_glow_r * 1.15 * frac
			var alpha: float = (1.0 - frac) * 0.025
			draw_circle(menu_center, r, Color(0.24, 0.44, 0.78, alpha))

		# 3. Perspective tactical grid motif across lower half
		var horizon_y: float = size.y * 0.54
		var grid_col: Color = Color(0.76, 0.65, 0.38, 0.065)
		var horiz_lines: int = 10
		for i: int in range(horiz_lines):
			var t: float = float(i) / float(horiz_lines - 1)
			var y: float = horizon_y + pow(t, 1.65) * (size.y - horizon_y)
			var line_col: Color = Color(grid_col.r, grid_col.g, grid_col.b, grid_col.a * (0.35 + 0.65 * t))
			draw_line(Vector2(0.0, y), Vector2(size.x, y), line_col, 1.0)

		var rays: int = 14
		for i: int in range(-rays, rays + 1):
			var spread_top: float = float(i) * (size.x * 0.042)
			var spread_bot: float = float(i) * (size.x * 0.14)
			var p0: Vector2 = Vector2(center_x + spread_top, horizon_y)
			var p1: Vector2 = Vector2(center_x + spread_bot, size.y)
			draw_line(p0, p1, grid_col, 1.0)

		# 4. Subtle dark edge vignette
		var vig_steps: int = 8
		var edge_w: float = size.x * 0.14
		var edge_h: float = size.y * 0.12
		for i: int in range(vig_steps):
			var f: float = 1.0 - (float(i) / float(vig_steps))
			var alpha: float = f * f * 0.12
			var vcol: Color = Color(0.02, 0.03, 0.06, alpha)
			var w_step: float = edge_w / float(vig_steps)
			var h_step: float = edge_h / float(vig_steps)
			draw_rect(Rect2(float(i) * w_step, 0.0, w_step + 1.0, size.y), vcol, true)
			draw_rect(Rect2(size.x - float(i + 1) * w_step, 0.0, w_step + 1.0, size.y), vcol, true)
			draw_rect(Rect2(0.0, float(i) * h_step, size.x, h_step + 1.0), vcol, true)
			draw_rect(Rect2(0.0, size.y - float(i + 1) * h_step, size.x, h_step + 1.0), vcol, true)

		# 5. Thin ornate antique-gold frame inset
		var inset: float = 14.0
		var frame_rect: Rect2 = Rect2(inset, inset, size.x - inset * 2.0, size.y - inset * 2.0)
		draw_rect(frame_rect, Color(0.79, 0.64, 0.29, 0.34), false, 1.0)
		var inner_rect: Rect2 = frame_rect.grow(-4.0)
		draw_rect(inner_rect, Color(0.79, 0.64, 0.29, 0.16), false, 1.0)
		_draw_silhouette_strip(rect)

	func _draw_hero_backdrop(rect: Rect2) -> void:
		if _hero_texture == null:
			return
		var cover: Rect2 = compute_cover_rect(size, _hero_texture.get_size())
		draw_texture_rect(_hero_texture, cover, false)

		# Dark cinematic vertical scrim so existing title/menu panels remain readable.
		var scrim_bands: int = 30
		for i: int in range(scrim_bands):
			var t0: float = float(i) / float(scrim_bands)
			var t1: float = float(i + 1) / float(scrim_bands)
			var tm: float = (t0 + t1) * 0.5
			var alpha: float = 0.22
			if tm < 0.30:
				alpha = lerpf(0.58, 0.30, tm / 0.30)
			elif tm < 0.62:
				alpha = lerpf(0.30, 0.24, (tm - 0.30) / 0.32)
			else:
				alpha = lerpf(0.24, 0.72, (tm - 0.62) / 0.38)
			draw_rect(
				Rect2(0.0, floorf(t0 * size.y), size.x, ceilf((t1 - t0) * size.y) + 1.0),
				Color(0.025, 0.035, 0.06, alpha),
				true
			)

		# Warm amber corner tint for a painterly storybook glow.
		var amber: Color = Color(0.92, 0.66, 0.28)
		var corner_r: float = minf(size.x, size.y) * 0.52
		for ring: int in range(7, 0, -1):
			var frac: float = float(ring) / 7.0
			var a: float = (1.0 - frac) * 0.035
			var r: float = corner_r * frac
			draw_circle(Vector2(size.x * 0.06, size.y * 0.05), r, Color(amber.r, amber.g, amber.b, a))
			draw_circle(Vector2(size.x * 0.94, size.y * 0.08), r * 0.9, Color(amber.r, amber.g, amber.b, a * 0.85))
			draw_circle(Vector2(size.x * 0.90, size.y * 0.94), r * 0.8, Color(amber.r, amber.g, amber.b, a * 0.55))

		# Edge vignette to frame the hero illustration.
		var vig_steps: int = 8
		var edge_w: float = size.x * 0.16
		var edge_h: float = size.y * 0.14
		for i: int in range(vig_steps):
			var f: float = 1.0 - (float(i) / float(vig_steps))
			var valpha: float = f * f * 0.16
			var vcol: Color = Color(0.015, 0.02, 0.04, valpha)
			var w_step: float = edge_w / float(vig_steps)
			var h_step: float = edge_h / float(vig_steps)
			draw_rect(Rect2(float(i) * w_step, 0.0, w_step + 1.0, size.y), vcol, true)
			draw_rect(Rect2(size.x - float(i + 1) * w_step, 0.0, w_step + 1.0, size.y), vcol, true)
			draw_rect(Rect2(0.0, float(i) * h_step, size.x, h_step + 1.0), vcol, true)
			draw_rect(Rect2(0.0, size.y - float(i + 1) * h_step, size.x, h_step + 1.0), vcol, true)

		# Subtle antique-gold frame inset preserved over the hero art.
		var inset: float = 14.0
		var frame_rect: Rect2 = Rect2(inset, inset, size.x - inset * 2.0, size.y - inset * 2.0)
		draw_rect(frame_rect, Color(0.79, 0.64, 0.29, 0.38), false, 1.0)
		var inner_rect: Rect2 = frame_rect.grow(-4.0)
		draw_rect(inner_rect, Color(0.79, 0.64, 0.29, 0.18), false, 1.0)


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true


func _ready() -> void:
	_ensure_ui_built()
	if _registry != null:
		_refresh_from_registry()
	_apply_suspend_save_visibility()
	_focus_default_button()


func _process(delta: float) -> void:
	if not visible:
		return
	_pointer_anim_time += delta * 5.0
	var bob_x: float = sin(_pointer_anim_time) * 3.0
	for ctrl_var: Variant in _pointer_map.keys():
		var ptr_icon: TextureRect = _pointer_map[ctrl_var] as TextureRect
		if ptr_icon == null:
			continue
		var is_active: bool = (ctrl_var == _active_pointer_ctrl)
		ptr_icon.modulate.a = 1.0 if is_active else 0.0
		if is_active:
			ptr_icon.position.x = bob_x
		else:
			ptr_icon.position.x = 0.0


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
	if _difficulty_btn != null:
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
	if _briefing_campaign_panel == null or _briefing_campaign_label == null:
		return
	if not _campaign_summary_set:
		_briefing_campaign_panel.visible = false
		_briefing_campaign_label.text = ""
		return
	var mode_text: String = _campaign_summary_mode
	if mode_text == "":
		mode_text = "casual" if _campaign_summary_enabled else "skirmish"
	var display_mode: String = mode_text.capitalize()
	if _campaign_summary_enabled:
		_briefing_campaign_label.text = "Campaign: %s • %dg" % [
			display_mode,
			_campaign_summary_gold,
		]
		_briefing_campaign_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	else:
		_briefing_campaign_label.text = "Mode: %s" % display_mode
		_briefing_campaign_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_briefing_campaign_panel.visible = true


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


static func compute_backdrop_cover_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
	return _TitleBackdrop.compute_cover_rect(view_size, tex_size)


func on_pushed() -> void:
	_ensure_ui_built()
	_focus_default_button()


func on_revealed() -> void:
	_focus_default_button()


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
			if _map_selector != null and _get_current_target_control() == _map_selector:
				_cycle_map(-1)
				return true
			return false
		"move_right":
			if _map_selector != null and _get_current_target_control() == _map_selector:
				_cycle_map(1)
				return true
			return false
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

	# Backdrop (optional painterly hero illustration with procedural fallback)
	_title_backdrop_texture = TacticalUiTheme.load_ui_texture(TEX_BACKDROP_TITLE)
	_title_silhouette_texture = TacticalUiTheme.load_ui_texture(TEX_TITLE_SILHOUETTE)
	_backdrop = _TitleBackdrop.new()
	if _title_backdrop_texture != null:
		(_backdrop as _TitleBackdrop).set_hero_texture(_title_backdrop_texture)
	if _title_silhouette_texture != null:
		(_backdrop as _TitleBackdrop).set_silhouette_texture(_title_silhouette_texture)
	add_child(_backdrop)

	# Root layout margins (tightened so every element fits 1280x720 with Continue visible)
	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 36)
	root_margin.add_theme_constant_override("margin_right", 36)
	root_margin.add_theme_constant_override("margin_top", 12)
	root_margin.add_theme_constant_override("margin_bottom", 12)
	add_child(root_margin)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(outer_vbox)

	# Top bar: clean subtitle badge on left, data pack status on right
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.add_child(top_bar)

	_engine_tag_label = Label.new()
	_engine_tag_label.text = "TACTICAL RPG  •  2.5D DIORAMA"
	_engine_tag_label.add_theme_font_size_override("font_size", 12)
	_engine_tag_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	top_bar.add_child(_engine_tag_label)

	var top_spacer: Control = Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)

	_packs_label = Label.new()
	_packs_label.text = "Data Packs: 1 Loaded (Base)"
	_packs_label.add_theme_font_size_override("font_size", 13)
	_packs_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	top_bar.add_child(_packs_label)

	# Center stage (emblem + title + menu card)
	var center_box: CenterContainer = CenterContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_child(center_box)

	var stage_vbox: VBoxContainer = VBoxContainer.new()
	stage_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_vbox.add_theme_constant_override("separation", 3)
	center_box.add_child(stage_vbox)

	# Heraldic Emblem (compact height so menu + briefing + Continue Suspend fit 720p)
	var emblem_tex: Texture2D = TacticalUiTheme.load_ui_texture(TacticalUiTheme.TEX_TITLE_EMBLEM)
	if emblem_tex != null:
		var emblem_rect: TextureRect = TextureRect.new()
		emblem_rect.texture = emblem_tex
		emblem_rect.custom_minimum_size = Vector2(200.0, 64.0)
		emblem_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		emblem_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stage_vbox.add_child(emblem_rect)

	# Game Title & Subtitle
	var title_label: Label = Label.new()
	title_label.text = "NONAME TACTICS"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 42)
	title_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	title_label.add_theme_color_override("font_outline_color", Color("#070a10"))
	title_label.add_theme_constant_override("outline_size", 6)
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 3)
	stage_vbox.add_child(title_label)

	var subtitle_label: Label = Label.new()
	subtitle_label.text = "2.5D MODDABLE SRPG FOUNDATION"
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_font_size_override("font_size", 13)
	subtitle_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	stage_vbox.add_child(subtitle_label)

	var title_gap: Control = Control.new()
	title_gap.custom_minimum_size = Vector2(0.0, 0.0)
	stage_vbox.add_child(title_gap)

	# Center columns: existing menu panel on left + Mission Briefing panel on right.
	# Side-by-side keeps total vertical height unchanged at 1280x720 even with the
	# Continue Suspend section visible.
	var stage_columns: HBoxContainer = HBoxContainer.new()
	stage_columns.name = "TitleColumns"
	stage_columns.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_columns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage_columns.add_theme_constant_override("separation", 14)
	stage_vbox.add_child(stage_columns)

	# Central Ornate Menu Panel
	var menu_panel: PanelContainer = PanelContainer.new()
	menu_panel.custom_minimum_size = Vector2(460.0, 0.0)
	menu_panel.size_flags_horizontal = Control.SIZE_FILL
	menu_panel.size_flags_vertical = Control.SIZE_FILL
	menu_panel.add_theme_stylebox_override("panel", TacticalUiTheme.make_panel_style(false))
	stage_columns.add_child(menu_panel)

	_build_mission_briefing_panel(stage_columns)

	var panel_margin: MarginContainer = MarginContainer.new()
	panel_margin.add_theme_constant_override("margin_left", 14)
	panel_margin.add_theme_constant_override("margin_right", 14)
	panel_margin.add_theme_constant_override("margin_top", 8)
	panel_margin.add_theme_constant_override("margin_bottom", 8)
	menu_panel.add_child(panel_margin)

	var menu_vbox: VBoxContainer = VBoxContainer.new()
	menu_vbox.add_theme_constant_override("separation", 4)
	panel_margin.add_child(menu_vbox)

	# Battlefield Map Selector section
	var map_header: Label = Label.new()
	map_header.text = "SKIRMISH BATTLEFIELD"
	map_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_header.add_theme_font_size_override("font_size", 12)
	map_header.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	menu_vbox.add_child(map_header)

	_map_selector = OptionButton.new()
	_map_selector.custom_minimum_size = Vector2(360.0, 36.0)
	_map_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_selector.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_selector.item_selected.connect(_on_map_selected)
	menu_vbox.add_child(_wrap_with_pointer(_map_selector))

	_map_info_label = Label.new()
	_map_info_label.text = "Select a skirmish map to deploy."
	_map_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_info_label.add_theme_font_size_override("font_size", 12)
	_map_info_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_MUTED)
	menu_vbox.add_child(_map_info_label)

	var sep: HSeparator = HSeparator.new()
	menu_vbox.add_child(sep)

	# Primary Command Buttons
	_continue_section = VBoxContainer.new()
	_continue_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_section.add_theme_constant_override("separation", 4)
	_continue_section.visible = false
	menu_vbox.add_child(_continue_section)

	_continue_button = Button.new()
	_continue_button.text = "Continue Suspend Save"
	_continue_button.custom_minimum_size = Vector2(360.0, 44.0)
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_button.add_theme_font_size_override("font_size", 18)
	_continue_button.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_continue_button.add_theme_color_override("font_hover_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_continue_button.add_theme_color_override("font_focus_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	_continue_button.pressed.connect(_on_continue_pressed)
	_continue_section.add_child(_wrap_with_pointer(_continue_button))

	_continue_subtitle_label = Label.new()
	_continue_subtitle_label.text = ""
	_continue_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_subtitle_label.add_theme_font_size_override("font_size", 12)
	_continue_subtitle_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_continue_subtitle_label.visible = false
	_continue_section.add_child(_continue_subtitle_label)

	_start_button = Button.new()
	_start_button.text = "Start Skirmish"
	_start_button.custom_minimum_size = Vector2(360.0, 42.0)
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.add_theme_font_size_override("font_size", 18)
	_start_button.pressed.connect(_on_start_pressed)
	menu_vbox.add_child(_wrap_with_pointer(_start_button))

	_controls_button = Button.new()
	_controls_button.text = "Settings & Controls"
	_controls_button.custom_minimum_size = Vector2(360.0, 38.0)
	_controls_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_button.add_theme_font_size_override("font_size", 16)
	_controls_button.pressed.connect(_on_controls_pressed)
	menu_vbox.add_child(_wrap_with_pointer(_controls_button))

	# Compact secondary row: Campaign & Convoy + Packs & Replays.
	var secondary_row: HBoxContainer = HBoxContainer.new()
	secondary_row.name = "TitleSecondaryButtons"
	secondary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	secondary_row.add_theme_constant_override("separation", 6)
	menu_vbox.add_child(secondary_row)

	_campaign_button = Button.new()
	_campaign_button.name = "CampaignButton"
	_campaign_button.text = "Campaign & Convoy"
	_campaign_button.custom_minimum_size = Vector2(177.0, 30.0)
	_campaign_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campaign_button.add_theme_font_size_override("font_size", 13)
	_campaign_button.pressed.connect(_on_campaign_convoy_pressed)
	secondary_row.add_child(_campaign_button)

	_mod_manager_button = Button.new()
	_mod_manager_button.name = "ModManagerButton"
	_mod_manager_button.text = "Packs & Replays"
	_mod_manager_button.custom_minimum_size = Vector2(177.0, 30.0)
	_mod_manager_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mod_manager_button.add_theme_font_size_override("font_size", 13)
	_mod_manager_button.pressed.connect(_on_mod_manager_pressed)
	secondary_row.add_child(_mod_manager_button)

	_quit_button = Button.new()
	_quit_button.text = "Quit"
	_quit_button.custom_minimum_size = Vector2(360.0, 36.0)
	_quit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quit_button.add_theme_font_size_override("font_size", 15)
	_quit_button.pressed.connect(_on_quit_pressed)
	menu_vbox.add_child(_wrap_with_pointer(_quit_button))

	# Wire highlight signals once on all interactive controls
	var all_controls: Array[Control] = [
		_map_selector,
		_continue_button,
		_start_button,
		_controls_button,
		_campaign_button,
		_mod_manager_button,
		_quit_button,
	]
	for ctrl: Control in all_controls:
		ctrl.focus_entered.connect(_on_control_highlighted.bind(ctrl))
		ctrl.mouse_entered.connect(_on_control_mouse_entered.bind(ctrl))

	_apply_suspend_save_visibility()

	# Populate default placeholder map option until configure(registry) runs
	_populate_fallback_map()

	# Footer Controls Hint Bar
	var footer_panel: PanelContainer = PanelContainer.new()
	footer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var footer_style: StyleBoxFlat = StyleBoxFlat.new()
	footer_style.bg_color = Color(0.06, 0.08, 0.13, 0.84)
	footer_style.border_color = Color(0.79, 0.64, 0.29, 0.4)
	footer_style.border_width_top = 1
	footer_style.border_width_bottom = 1
	footer_style.border_width_left = 1
	footer_style.border_width_right = 1
	footer_style.set_corner_radius_all(3)
	footer_style.content_margin_left = 16.0
	footer_style.content_margin_right = 16.0
	footer_style.content_margin_top = 5.0
	footer_style.content_margin_bottom = 5.0
	footer_panel.add_theme_stylebox_override("panel", footer_style)
	outer_vbox.add_child(footer_panel)

	var footer_label: Label = Label.new()
	footer_label.text = "Keyboard: WASD / Arrows Navigate  •  Enter / Z Confirm    |    Gamepad: D-Pad / Stick  •  A Confirm    |    Mouse: Click to Select"
	footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_label.add_theme_font_size_override("font_size", 13)
	footer_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	footer_panel.add_child(footer_label)


func _wrap_with_pointer(ctrl: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)

	var ptr_holder: Control = Control.new()
	ptr_holder.custom_minimum_size = Vector2(26.0, 26.0)
	ptr_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ptr_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ptr_holder)

	var ptr_tex: Texture2D = TacticalUiTheme.load_ui_texture(TacticalUiTheme.TEX_CURSOR_POINTER)
	var ptr_icon: TextureRect = TextureRect.new()
	ptr_icon.texture = ptr_tex
	ptr_icon.custom_minimum_size = Vector2(24.0, 24.0)
	ptr_icon.size = Vector2(24.0, 24.0)
	ptr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ptr_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ptr_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ptr_icon.modulate.a = 0.0
	ptr_holder.add_child(ptr_icon)
	_pointer_map[ctrl] = ptr_icon

	row.add_child(ctrl)

	# Symmetrical right spacer so the button stays visually centered
	var right_spacer: Control = Control.new()
	right_spacer.custom_minimum_size = Vector2(26.0, 1.0)
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right_spacer)

	return row


func _populate_fallback_map() -> void:
	_map_ids = [DEFAULT_MAP_ID]
	_selected_map_id = DEFAULT_MAP_ID
	_map_selector.clear()
	_map_selector.add_item("Demo Skirmish (%s)" % DEFAULT_MAP_ID, 0)
	_map_selector.select(0)
	_map_info_label.text = "Base skirmish map ready."
	_apply_briefing_data(_compute_briefing_data(null, DEFAULT_MAP_ID))


func _refresh_from_registry() -> void:
	if _registry == null or not _ui_built:
		return

	# Update loaded packs badge
	var manifests: Array[ManifestDef] = _registry.get_manifests()
	var total_packs: int = manifests.size()
	var mod_count: int = maxi(0, total_packs - 1)
	if total_packs <= 0:
		_packs_label.text = "Data Packs: 0 Loaded"
	elif mod_count == 0:
		_packs_label.text = "Data Packs: 1 Loaded (Base)"
	else:
		var mod_word: String = "Mod" if mod_count == 1 else "Mods"
		_packs_label.text = "Data Packs: %d Loaded (Base + %d %s)" % [total_packs, mod_count, mod_word]

	# Populate maps from registry
	var ids: PackedStringArray = _registry.list_ids("maps")
	_map_ids.clear()
	_map_selector.clear()

	if ids.is_empty():
		_populate_fallback_map()
		return

	var default_idx: int = 0
	for i: int in range(ids.size()):
		var mid: String = ids[i]
		_map_ids.append(mid)
		var mdef: MapDef = _registry.get_map_def(mid)
		var label_text: String = mid
		if mdef != null:
			var display_name: String = mdef.name if mdef.name != "" else mdef.id
			label_text = "%s (%dx%d)" % [display_name, mdef.width, mdef.height]
		_map_selector.add_item(label_text, i)
		if mid == DEFAULT_MAP_ID:
			default_idx = i

	_map_selector.select(default_idx)
	_selected_map_id = _map_ids[default_idx]
	_update_map_info(default_idx)


func _update_map_info(index: int) -> void:
	if index < 0 or index >= _map_ids.size():
		return
	var mid: String = _map_ids[index]
	_selected_map_id = mid
	if _registry == null:
		_map_info_label.text = "Map ID: %s" % mid
		_apply_briefing_data(_compute_briefing_data(null, mid))
		return
	var mdef: MapDef = _registry.get_map_def(mid)
	if mdef == null:
		_map_info_label.text = "Map ID: %s" % mid
		_apply_briefing_data(_compute_briefing_data(null, mid))
		return
	var unit_count: int = mdef.spawns.size()
	var faction_list: String = ", ".join(mdef.factions).capitalize() if not mdef.factions.is_empty() else "Player, Enemy"
	_map_info_label.text = "%dx%d Grid  •  %d Units  •  Factions: %s" % [
		mdef.width, mdef.height, unit_count, faction_list
	]
	_apply_briefing_data(_compute_briefing_data(mdef, mid))


# ---------------------------------------------------------------------------
# Mission Briefing Panel (compact readable pre-battle telegraphing)
# ---------------------------------------------------------------------------

func _build_mission_briefing_panel(parent: HBoxContainer) -> void:
	_briefing_panel = PanelContainer.new()
	_briefing_panel.name = "MissionBriefingPanel"
	_briefing_panel.custom_minimum_size = Vector2(BRIEFING_PANEL_WIDTH, 0.0)
	_briefing_panel.size_flags_horizontal = Control.SIZE_FILL
	_briefing_panel.size_flags_vertical = Control.SIZE_FILL
	_briefing_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style: StyleBox = TacticalUiTheme.make_panel_style(false)
	panel_style.content_margin_left = 14.0
	panel_style.content_margin_right = 14.0
	panel_style.content_margin_top = 10.0
	panel_style.content_margin_bottom = 10.0
	_briefing_panel.add_theme_stylebox_override("panel", panel_style)
	parent.add_child(_briefing_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "BriefingVBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	_briefing_panel.add_child(vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.name = "BriefingHeaderRow"
	header_row.add_theme_constant_override("separation", 6)
	vbox.add_child(header_row)

	_briefing_header_label = Label.new()
	_briefing_header_label.name = "BriefingHeaderLabel"
	_briefing_header_label.text = "MISSION BRIEFING"
	_briefing_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_briefing_header_label.add_theme_font_size_override("font_size", 13)
	_briefing_header_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_briefing_header_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_briefing_header_label.add_theme_constant_override("outline_size", 2)
	_briefing_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(_briefing_header_label)

	_difficulty_btn = Button.new()
	_difficulty_btn.name = "TitleDifficultyButton"
	_difficulty_btn.text = "Difficulty: %s" % _difficulty_display_name(_difficulty_id)
	_difficulty_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_difficulty_btn.focus_mode = Control.FOCUS_NONE
	_difficulty_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_difficulty_btn.add_theme_font_size_override("font_size", 10)
	_difficulty_btn.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_difficulty_btn.add_theme_color_override("font_hover_color", TacticalUiTheme.COLOR_TEXT_BRIGHT)
	var diff_normal: StyleBoxFlat = StyleBoxFlat.new()
	diff_normal.bg_color = Color(0.11, 0.15, 0.23, 0.92)
	diff_normal.border_color = Color(0.79, 0.64, 0.29, 0.55)
	diff_normal.set_border_width_all(1)
	diff_normal.set_corner_radius_all(3)
	diff_normal.content_margin_left = 6.0
	diff_normal.content_margin_right = 6.0
	diff_normal.content_margin_top = 2.0
	diff_normal.content_margin_bottom = 2.0
	var diff_hover: StyleBoxFlat = diff_normal.duplicate() as StyleBoxFlat
	diff_hover.bg_color = Color(0.18, 0.24, 0.35, 0.96)
	diff_hover.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_difficulty_btn.add_theme_stylebox_override("normal", diff_normal)
	_difficulty_btn.add_theme_stylebox_override("hover", diff_hover)
	_difficulty_btn.add_theme_stylebox_override("pressed", diff_hover)
	_difficulty_btn.pressed.connect(_on_difficulty_pressed)
	header_row.add_child(_difficulty_btn)
	_difficulty_button = _difficulty_btn

	_briefing_type_tag_panel = PanelContainer.new()
	_briefing_type_tag_panel.name = "BriefingTypeTagPanel"
	_briefing_type_tag_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_briefing_type_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_briefing_type_tag_style = StyleBoxFlat.new()
	_briefing_type_tag_style.bg_color = Color("#2b210b")
	_briefing_type_tag_style.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_briefing_type_tag_style.set_border_width_all(1)
	_briefing_type_tag_style.set_corner_radius_all(3)
	_briefing_type_tag_style.content_margin_left = 7.0
	_briefing_type_tag_style.content_margin_right = 7.0
	_briefing_type_tag_style.content_margin_top = 2.0
	_briefing_type_tag_style.content_margin_bottom = 2.0
	_briefing_type_tag_panel.add_theme_stylebox_override("panel", _briefing_type_tag_style)
	header_row.add_child(_briefing_type_tag_panel)

	_briefing_type_tag_label = Label.new()
	_briefing_type_tag_label.name = "BriefingTypeTagLabel"
	_briefing_type_tag_label.text = "ROUT"
	_briefing_type_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_briefing_type_tag_label.add_theme_font_size_override("font_size", 11)
	_briefing_type_tag_label.add_theme_color_override("font_color", Color("#fde047"))
	_briefing_type_tag_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.01, 0.95))
	_briefing_type_tag_label.add_theme_constant_override("outline_size", 2)
	_briefing_type_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_briefing_type_tag_panel.add_child(_briefing_type_tag_label)

	_briefing_objective_label = _make_briefing_label(
		"Rout all enemy forces",
		16,
		TacticalUiTheme.COLOR_TEXT_BRIGHT
	)
	_briefing_objective_label.name = "BriefingObjectiveLabel"
	vbox.add_child(_briefing_objective_label)

	var separator: HSeparator = HSeparator.new()
	separator.name = "BriefingSeparator"
	vbox.add_child(separator)

	_briefing_forces_label = _make_briefing_label(
		"Player: 0  •  Allied: 0  •  Enemy: 0",
		13,
		TacticalUiTheme.COLOR_TEXT_IVORY
	)
	_briefing_forces_label.name = "BriefingForcesLabel"
	vbox.add_child(_briefing_forces_label)

	_briefing_threat_label = _make_briefing_label(
		"Enemy threat: 0 total",
		13,
		Color("#fcd34d")
	)
	_briefing_threat_label.name = "BriefingThreatLabel"
	vbox.add_child(_briefing_threat_label)

	_briefing_commander_label = _make_briefing_label(
		"",
		13,
		Color("#fca5a5")
	)
	_briefing_commander_label.name = "BriefingCommanderLabel"
	_briefing_commander_label.visible = false
	vbox.add_child(_briefing_commander_label)

	_briefing_reinforcements_label = _make_briefing_label(
		"No reinforcements reported",
		12,
		TacticalUiTheme.COLOR_TEXT_MUTED
	)
	_briefing_reinforcements_label.name = "BriefingReinforcementsLabel"
	vbox.add_child(_briefing_reinforcements_label)

	_briefing_cutscene_label = _make_briefing_label(
		"No briefing cutscene",
		12,
		TacticalUiTheme.COLOR_TEXT_MUTED
	)
	_briefing_cutscene_label.name = "BriefingCutsceneLabel"
	vbox.add_child(_briefing_cutscene_label)

	_briefing_status_label = _make_briefing_label(
		"Not yet cleared",
		12,
		TacticalUiTheme.COLOR_TEXT_MUTED
	)
	_briefing_status_label.name = "BriefingStatusLabel"
	vbox.add_child(_briefing_status_label)

	_briefing_fog_label = _make_briefing_label(
		"",
		12,
		Color("#7dd3fc")
	)
	_briefing_fog_label.name = "BriefingFogLabel"
	_briefing_fog_label.visible = false
	vbox.add_child(_briefing_fog_label)

	_briefing_campaign_panel = PanelContainer.new()
	_briefing_campaign_panel.name = "BriefingCampaignPanel"
	_briefing_campaign_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_campaign_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_briefing_campaign_panel.visible = false
	var campaign_style: StyleBoxFlat = StyleBoxFlat.new()
	campaign_style.bg_color = Color(0.09, 0.12, 0.20, 0.92)
	campaign_style.border_color = Color(0.79, 0.64, 0.29, 0.68)
	campaign_style.set_border_width_all(1)
	campaign_style.set_corner_radius_all(3)
	campaign_style.content_margin_left = 8.0
	campaign_style.content_margin_right = 8.0
	campaign_style.content_margin_top = 3.0
	campaign_style.content_margin_bottom = 3.0
	_briefing_campaign_panel.add_theme_stylebox_override("panel", campaign_style)
	vbox.add_child(_briefing_campaign_panel)

	_briefing_campaign_label = Label.new()
	_briefing_campaign_label.name = "BriefingCampaignLabel"
	_briefing_campaign_label.text = ""
	_briefing_campaign_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_briefing_campaign_label.custom_minimum_size = Vector2(BRIEFING_TEXT_WIDTH - 16.0, 0.0)
	_briefing_campaign_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_campaign_label.add_theme_font_size_override("font_size", 12)
	_briefing_campaign_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_briefing_campaign_label.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	_briefing_campaign_label.add_theme_constant_override("outline_size", 2)
	_briefing_campaign_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_briefing_campaign_panel.add_child(_briefing_campaign_label)
	_refresh_campaign_summary()


func _make_briefing_label(initial_text: String, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = initial_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(BRIEFING_TEXT_WIDTH, 0.0)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_constant_override("line_spacing", 2)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", TacticalUiTheme.COLOR_OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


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
	}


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
		return {
			"cleared": false,
			"text": uncleared_text,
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
	return {
		"cleared": true,
		"text": status_text,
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
	if _briefing_header_label != null:
		_briefing_header_label.text = "MISSION BRIEFING"
	if _briefing_type_tag_label != null:
		_briefing_type_tag_label.text = String(data.get("type_tag", "—"))
	if _briefing_objective_label != null:
		_briefing_objective_label.text = String(data.get("objective_label", "Mission data unavailable"))
	if _briefing_forces_label != null:
		_briefing_forces_label.text = String(data.get("forces_text", "Player: 0  •  Allied: 0  •  Enemy: 0"))
	if _briefing_threat_label != null:
		_briefing_threat_label.text = String(data.get("threat_text", "Enemy threat: 0 total"))
	var show_commander: bool = bool(data.get("show_commander", false))
	if _briefing_commander_label != null:
		_briefing_commander_label.visible = show_commander
		_briefing_commander_label.text = String(data.get("commander_text", ""))
	if _briefing_reinforcements_label != null:
		var has_reinforcements: bool = bool(data.get("has_reinforcements", false))
		_briefing_reinforcements_label.text = String(data.get("reinforcements_text", "No reinforcements reported"))
		_briefing_reinforcements_label.add_theme_color_override(
			"font_color",
			Color("#fcd34d") if has_reinforcements else TacticalUiTheme.COLOR_TEXT_MUTED
		)
	if _briefing_cutscene_label != null:
		_briefing_cutscene_label.text = String(data.get("cutscene_text", "No briefing cutscene"))
	if _briefing_status_label != null:
		var cleared: bool = bool(data.get("progress_cleared", false))
		_briefing_status_label.text = String(data.get("progress_text", "Not yet cleared"))
		_briefing_status_label.add_theme_color_override(
			"font_color",
			Color("#6ee7b7") if cleared else TacticalUiTheme.COLOR_TEXT_MUTED
		)
	if _briefing_fog_label != null:
		var fog_on: bool = bool(data.get("fog_enabled", false))
		_briefing_fog_label.visible = fog_on
		_briefing_fog_label.text = String(data.get("fog_text", "")) if fog_on else ""


func _apply_suspend_save_visibility() -> void:
	if not _ui_built:
		return
	if _continue_section != null:
		_continue_section.visible = _has_suspend_save
	if _continue_button != null:
		_continue_button.visible = _has_suspend_save
		_continue_button.focus_mode = Control.FOCUS_ALL if _has_suspend_save else Control.FOCUS_NONE
	if _continue_subtitle_label != null:
		_continue_subtitle_label.text = _suspend_subtitle
		_continue_subtitle_label.visible = _has_suspend_save and not _suspend_subtitle.is_empty()
	_rebuild_focus_ring()


func _rebuild_focus_ring() -> void:
	_focus_ring.clear()
	if _map_selector != null:
		_map_selector.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_map_selector)
	if _has_suspend_save and _continue_button != null and _continue_button.visible:
		_continue_button.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_continue_button)
	if _start_button != null:
		_start_button.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_start_button)
	if _controls_button != null:
		_controls_button.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_controls_button)
	if _campaign_button != null:
		_campaign_button.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_campaign_button)
	if _mod_manager_button != null:
		_mod_manager_button.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_mod_manager_button)
	if _quit_button != null:
		_quit_button.focus_mode = Control.FOCUS_ALL
		_focus_ring.append(_quit_button)

	var count: int = _focus_ring.size()
	for i: int in range(count):
		var ctrl: Control = _focus_ring[i]
		var prev_ctrl: Control = _focus_ring[(i - 1 + count) % count]
		var next_ctrl: Control = _focus_ring[(i + 1) % count]
		ctrl.focus_neighbor_top = ctrl.get_path_to(prev_ctrl)
		ctrl.focus_neighbor_bottom = ctrl.get_path_to(next_ctrl)


func _focus_default_button() -> void:
	var default_btn: Button = _continue_button if (_has_suspend_save and _continue_button != null and _continue_button.visible) else _start_button
	if default_btn == null:
		return
	_active_pointer_ctrl = default_btn
	if default_btn.is_inside_tree() and default_btn.focus_mode != Control.FOCUS_NONE:
		default_btn.call_deferred("grab_focus")


func _focus_control(ctrl: Control) -> void:
	if ctrl == null:
		return
	_active_pointer_ctrl = ctrl
	if ctrl.is_inside_tree() and ctrl.focus_mode != Control.FOCUS_NONE:
		ctrl.grab_focus()


func _get_current_target_control() -> Control:
	for ctrl: Control in _focus_ring:
		if ctrl.is_inside_tree() and ctrl.has_focus():
			return ctrl
	return _active_pointer_ctrl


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
	_active_pointer_ctrl = ctrl


func _on_control_mouse_entered(ctrl: Control) -> void:
	_active_pointer_ctrl = ctrl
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
