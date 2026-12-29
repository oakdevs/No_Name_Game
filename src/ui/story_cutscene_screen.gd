class_name StoryCutsceneScreen
extends UiScreen
## Cinematic story cutscene modal screen for MapDef intro/outro cutscene beats.
## Strictly presentational: emits finished(skipped) only and never mutates BattleState.
## Resolves backdrop/portrait art from res://assets/ with procedural fallbacks.

signal finished(skipped: bool)

const CHARS_PER_SECOND: float = 40.0
const LETTERBOX_BAR_HEIGHT: float = 56.0
const SKIP_GRACE_SECONDS: float = 0.15
const DIALOGUE_ROW_MAX_WIDTH: float = 1120.0
const DIALOGUE_ROW_SIDE_MARGIN: float = 72.0
const BACKDROP_TEXTURE_DIR: String = "res://assets/backdrops/"
const PORTRAIT_TEXTURE_DIR: String = "res://assets/portraits/"
const SPRITE_TEXTURE_DIR: String = "res://assets/sprites/"
const HINT_TEXT: String = "Enter/Space advance • Esc skip"
const DEFAULT_SPEAKER: String = "Narrator"
const DEFAULT_TITLE: String = "Chapter"

static var _texture_cache: Dictionary = {}

var _ui_built: bool = false
var _beats: Array[Dictionary] = []
var _current_index: int = 0
var _playing: bool = false
var _finished_emitted: bool = false
var _was_skipped: bool = false
var _beat_time: float = 0.0
var _ui_time: float = 0.0
var _letterbox_progress: float = 1.0
var _backdrop_seed: int = 0
var _skip_grace_remaining: float = 0.0

# Typewriter state
var _reveal_active: bool = false
var _reveal_complete: bool = true
var _typewriter_chars: float = 0.0
var _current_text_length: int = 0
var _current_kind: String = "dialogue"
var _active_text_label: Label = null
var _current_text: String = ""

# Options
var _opts_map_name: String = ""
var _opts_map_id: String = ""
var _opts_backdrop_id: String = ""
var _opts_title: String = ""
var _opts_accent_color: Color = TacticalUiTheme.COLOR_ACCENT_GOLD
var _opts_sfx: SfxBank = null

# Built UI controls
var _backdrop_clip: Control = null
var _backdrop_motion: Control = null
var _backdrop_fallback: _CinematicBackdropFallback = null
var _backdrop_texture: TextureRect = null
var _vignette: _CutsceneScrim = null
var _letterbox_top: ColorRect = null
var _letterbox_bottom: ColorRect = null
var _location_label: Label = null

var _dialogue_root: Control = null
var _dialogue_row: HBoxContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_texture: TextureRect = null
var _portrait_fallback: PanelContainer = null
var _portrait_fallback_style: StyleBoxFlat = null
var _portrait_monogram_label: Label = null
var _dialogue_panel: PanelContainer = null
var _nameplate_panel: PanelContainer = null
var _speaker_label: Label = null
var _text_label: Label = null
var _beat_counter_label: Label = null

var _narration_root: Control = null
var _narration_panel: PanelContainer = null
var _narration_label: Label = null
var _narration_beat_counter_label: Label = null

var _title_card_root: Control = null
var _title_ornament_top: ColorRect = null
var _title_heading_label: Label = null
var _title_divider: ColorRect = null
var _title_subtitle_label: Label = null

var _hint_label: Label = null
var _next_indicator: Label = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true
	visible = true


func _ready() -> void:
	_ensure_ui_built()
	_update_dialogue_row_layout()


# ---------------------------------------------------------------------------
# Public Contract Surface
# ---------------------------------------------------------------------------

func configure(beats: Array[Dictionary], opts: Dictionary = {}) -> void:
	_ensure_ui_built()
	_beats.clear()
	for raw_beat: Dictionary in beats:
		if raw_beat != null:
			_beats.append(raw_beat.duplicate(true))
	_finished_emitted = false
	_was_skipped = false
	_playing = false
	_current_index = 0
	_beat_time = 0.0
	_ui_time = 0.0
	_letterbox_progress = 1.0
	_skip_grace_remaining = 0.0
	_parse_options(opts)
	_refresh_static_chrome()
	_set_letterbox_height(LETTERBOX_BAR_HEIGHT)
	if _hint_label != null:
		_hint_label.text = HINT_TEXT
		_hint_label.visible = false
	if _next_indicator != null:
		_next_indicator.visible = false
	_update_dialogue_row_layout()
	if _beats.is_empty():
		_hide_all_beat_roots()
		_update_beat_counter()
	else:
		_apply_beat(0, false)


func play() -> void:
	_ensure_ui_built()
	_finished_emitted = false
	_was_skipped = false
	_playing = true
	_beat_time = 0.0
	_ui_time = 0.0
	_letterbox_progress = 1.0
	_skip_grace_remaining = SKIP_GRACE_SECONDS
	_current_index = 0
	_update_dialogue_row_layout()
	_set_letterbox_height(LETTERBOX_BAR_HEIGHT)
	if _hint_label != null:
		_hint_label.text = HINT_TEXT
		_hint_label.visible = true
		_hint_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if _next_indicator != null:
		_next_indicator.visible = false
	if _beats.is_empty():
		_playing = false
		_finish(false)
		return
	_apply_beat(0, true)


func advance() -> void:
	if not _playing:
		return
	if _reveal_active and not _reveal_complete:
		_complete_typewriter()
		return
	var next_idx: int = _current_index + 1
	if next_idx < _beats.size():
		_current_index = next_idx
		_beat_time = 0.0
		_apply_beat(_current_index, true)
	else:
		_playing = false
		_finish(false)


func request_skip() -> void:
	if _finished_emitted:
		return
	_playing = false
	_finish(true)


func skip() -> void:
	request_skip()


func get_skip_grace_remaining() -> float:
	return _skip_grace_remaining


func is_skip_grace_active() -> bool:
	return _skip_grace_remaining > 0.0


func was_skipped() -> bool:
	return _was_skipped


func get_current_beat_index() -> int:
	return _current_index


func get_beat_count() -> int:
	return _beats.size()


func get_current_beat() -> Dictionary:
	if _current_index < 0 or _current_index >= _beats.size():
		return {}
	return _beats[_current_index]


func is_playing() -> bool:
	return _playing


func is_text_fully_revealed() -> bool:
	return _reveal_complete


func handle_semantic_action(action: String) -> bool:
	match action:
		"confirm":
			advance()
			return true
		"cancel":
			if _is_skip_grace_blocking_input():
				return true
			request_skip()
			return true
		_:
			return false


func _is_skip_input_currently_held() -> bool:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		return true
	for action_name: String in ["cancel", "ui_cancel"]:
		if InputMap.has_action(action_name) and Input.is_action_pressed(action_name):
			return true
	return false


func _is_skip_grace_blocking_input() -> bool:
	if _skip_grace_remaining <= 0.0:
		return false
	return _is_skip_input_currently_held()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			advance()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			if _is_skip_grace_blocking_input():
				return
			request_skip()


func _process(delta: float) -> void:
	if not _ui_built or not _playing or not visible:
		return
	if _skip_grace_remaining > 0.0:
		_skip_grace_remaining = maxf(0.0, _skip_grace_remaining - delta)
	_beat_time += delta
	_ui_time += delta
	_update_letterbox(delta)
	_update_backdrop_motion()
	_update_fades(delta)
	_update_typewriter(delta)
	_update_next_indicator()


func _update_dialogue_row_layout() -> void:
	if _dialogue_row == null:
		return
	var view_w: float = size.x
	if view_w <= 1.0:
		var vp: Viewport = get_viewport()
		if vp != null:
			view_w = vp.get_visible_rect().size.x
	if view_w <= 1.0:
		view_w = 1280.0
	var available_w: float = maxf(320.0, view_w - DIALOGUE_ROW_SIDE_MARGIN * 2.0)
	var row_w: float = minf(DIALOGUE_ROW_MAX_WIDTH, available_w)
	_dialogue_row.anchor_left = 0.5
	_dialogue_row.anchor_right = 0.5
	_dialogue_row.offset_left = -row_w * 0.5
	_dialogue_row.offset_right = row_w * 0.5


# ---------------------------------------------------------------------------
# Options & Beat Application
# ---------------------------------------------------------------------------

func _parse_options(opts: Dictionary) -> void:
	_opts_map_name = String(opts.get("map_name", "")).strip_edges()
	_opts_map_id = String(opts.get("map_id", "")).strip_edges()
	_opts_backdrop_id = String(opts.get("backdrop_id", "")).strip_edges()
	_opts_title = String(opts.get("title", "")).strip_edges()
	_opts_accent_color = _parse_color(opts.get("accent_color", TacticalUiTheme.COLOR_ACCENT_GOLD), TacticalUiTheme.COLOR_ACCENT_GOLD)
	var raw_sfx: Variant = opts.get("sfx", null)
	_opts_sfx = raw_sfx as SfxBank if raw_sfx is SfxBank else null


func _refresh_static_chrome() -> void:
	if _location_label == null:
		return
	var loc: String = _opts_title
	if loc == "":
		loc = _opts_map_name
	if loc == "" and _opts_map_id != "":
		loc = _opts_map_id.replace("_", " ").capitalize()
	_location_label.text = loc.to_upper()
	_location_label.visible = loc != ""
	_apply_accent(_opts_accent_color)


func _apply_accent(accent: Color) -> void:
	if _speaker_label != null:
		_speaker_label.add_theme_color_override("font_color", accent)
	if _nameplate_panel != null:
		var np_style: StyleBoxFlat = _nameplate_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if np_style != null:
			np_style.border_color = accent
	if _title_heading_label != null:
		_title_heading_label.add_theme_color_override("font_color", accent)
	if _title_ornament_top != null:
		_title_ornament_top.color = accent
	if _title_divider != null:
		_title_divider.color = accent
	if _hint_label != null:
		_hint_label.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.86).lerp(TacticalUiTheme.COLOR_TEXT_MUTED, 0.35))
	if _next_indicator != null:
		_next_indicator.add_theme_color_override("font_color", accent)
	var counter_color: Color = Color(accent.r, accent.g, accent.b, 0.60).lerp(TacticalUiTheme.COLOR_TEXT_MUTED, 0.35)
	if _beat_counter_label != null:
		_beat_counter_label.add_theme_color_override("font_color", counter_color)
	if _narration_beat_counter_label != null:
		_narration_beat_counter_label.add_theme_color_override("font_color", counter_color)


func _apply_beat(index: int, announce_sfx: bool) -> void:
	if index < 0 or index >= _beats.size() or not _ui_built:
		return
	_current_index = index
	var beat: Dictionary = _beats[index]
	_current_kind = _normalize_kind(String(beat.get("kind", "dialogue")))

	var bg_key: String = String(beat.get("background", "")).strip_edges()
	if bg_key == "":
		bg_key = _default_backdrop_key()
	_apply_backdrop(bg_key)

	var beat_accent: Color = _parse_color(beat.get("accent_color", _opts_accent_color), _opts_accent_color)
	_apply_accent(beat_accent)

	_hide_all_beat_roots()
	_reset_beat_modulate()
	_update_beat_counter()

	if _current_kind == "title_card":
		_apply_title_card_beat(beat, announce_sfx)
	elif _current_kind == "narration":
		_apply_narration_beat(beat, announce_sfx)
	else:
		_apply_dialogue_beat(beat, announce_sfx)


func _normalize_kind(raw_kind: String) -> String:
	var k: String = raw_kind.strip_edges().to_lower()
	if k == "narration" or k == "title_card":
		return k
	return "dialogue"


func _default_backdrop_key() -> String:
	if _opts_backdrop_id != "":
		return _opts_backdrop_id
	if _opts_map_id != "":
		return _opts_map_id
	return "title"


func _hide_all_beat_roots() -> void:
	if _dialogue_root != null:
		_dialogue_root.visible = false
	if _narration_root != null:
		_narration_root.visible = false
	if _title_card_root != null:
		_title_card_root.visible = false


func _reset_beat_modulate() -> void:
	if _dialogue_root != null:
		_dialogue_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _narration_root != null:
		_narration_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _title_card_root != null:
		_title_card_root.modulate = Color(1.0, 1.0, 1.0, 0.0)


func _update_beat_counter() -> void:
	var text: String = ""
	if _beats.size() > 0:
		text = "%d / %d" % [_current_index + 1, _beats.size()]
	if _beat_counter_label != null:
		_beat_counter_label.text = text
		_beat_counter_label.visible = text != ""
	if _narration_beat_counter_label != null:
		_narration_beat_counter_label.text = text
		_narration_beat_counter_label.visible = text != ""


func _apply_dialogue_beat(beat: Dictionary, _announce_sfx: bool) -> void:
	_dialogue_root.visible = true
	var speaker: String = String(beat.get("speaker", "")).strip_edges()
	if speaker == "":
		speaker = DEFAULT_SPEAKER
	_speaker_label.text = speaker
	_apply_portrait(String(beat.get("portrait_id", "")).strip_edges(), speaker)

	var side: String = String(beat.get("side", "left")).strip_edges().to_lower()
	var portrait_index: int = 1 if side == "right" else 0
	if _dialogue_row.get_child_count() >= 2 and _portrait_frame.get_index() != portrait_index:
		_dialogue_row.move_child(_portrait_frame, portrait_index)

	var body: String = String(beat.get("text", ""))
	_start_typewriter(_text_label, body)
	_dialogue_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_play_beat_sfx(beat)


func _apply_narration_beat(beat: Dictionary, _announce_sfx: bool) -> void:
	_narration_root.visible = true
	var body: String = String(beat.get("text", ""))
	_start_typewriter(_narration_label, body)
	_narration_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_play_beat_sfx(beat)


func _apply_title_card_beat(beat: Dictionary, _announce_sfx: bool) -> void:
	_title_card_root.visible = true
	var title_text: String = String(beat.get("title", "")).strip_edges()
	if title_text == "":
		title_text = _opts_title
	if title_text == "":
		title_text = _opts_map_name
	if title_text == "":
		title_text = DEFAULT_TITLE
	_title_heading_label.text = title_text
	_title_subtitle_label.text = String(beat.get("subtitle", "")).strip_edges()
	_title_subtitle_label.visible = _title_subtitle_label.text != ""
	_title_card_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_active_text_label = null
	_current_text = ""
	_current_text_length = 0
	_reveal_active = false
	_reveal_complete = true
	_typewriter_chars = 0.0
	_play_beat_sfx(beat)


func _play_beat_sfx(beat: Dictionary) -> void:
	if _opts_sfx == null:
		return
	var sfx_id: String = String(beat.get("sfx", "")).strip_edges()
	if sfx_id != "" and _opts_sfx.has_sfx(sfx_id):
		_opts_sfx.play(sfx_id, 0.02)


# ---------------------------------------------------------------------------
# Backdrop & Portrait Resolution
# ---------------------------------------------------------------------------

func _apply_backdrop(raw_key: String) -> void:
	var clean_key: String = raw_key.strip_edges()
	if clean_key.begins_with("backdrop_"):
		clean_key = clean_key.substr(9)
	if clean_key == "":
		clean_key = "title"
	var tex: Texture2D = _load_backdrop_texture(clean_key)
	_backdrop_texture.texture = tex
	_backdrop_texture.visible = tex != null
	_backdrop_fallback.visible = tex == null
	if tex == null:
		_backdrop_fallback.configure_for_key(clean_key, _opts_accent_color)
	_backdrop_seed = absi(hash(clean_key)) % 1000
	_update_backdrop_motion()


static func _load_backdrop_texture(key: String) -> Texture2D:
	var path: String = "%sbackdrop_%s.png" % [BACKDROP_TEXTURE_DIR, key]
	return _load_cached_texture(path)


static func _load_cached_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		var cached: Variant = _texture_cache[path]
		if cached is Texture2D:
			return cached as Texture2D
		return null
	var tex: Texture2D = TacticalUiTheme.load_ui_texture(path)
	if tex != null:
		_texture_cache[path] = tex
	return tex


static func resolve_portrait_texture(portrait_id: String) -> Texture2D:
	var pid: String = portrait_id.strip_edges()
	if pid == "":
		return null
	var candidates: Array[String] = []
	candidates.append("%s%s.png" % [PORTRAIT_TEXTURE_DIR, pid])
	if not pid.begins_with("portrait_"):
		candidates.append("%sportrait_%s.png" % [PORTRAIT_TEXTURE_DIR, pid])
	candidates.append("%s%s.png" % [SPRITE_TEXTURE_DIR, pid])
	if not pid.begins_with("portrait_") and not pid.begins_with("unit_"):
		candidates.append("%sunit_%s.png" % [SPRITE_TEXTURE_DIR, pid])
	for path: String in candidates:
		var tex: Texture2D = _load_cached_texture(path)
		if tex != null:
			return tex
	return null


func _apply_portrait(portrait_id: String, speaker: String) -> void:
	var tex: Texture2D = resolve_portrait_texture(portrait_id)
	if tex != null:
		_portrait_texture.texture = tex
		_portrait_texture.visible = true
		_portrait_fallback.visible = false
		return

	_portrait_texture.texture = null
	_portrait_texture.visible = false
	_portrait_fallback.visible = true

	var monogram_source: String = speaker
	var clean_pid: String = portrait_id
	if clean_pid.begins_with("portrait_"):
		clean_pid = clean_pid.substr(9)
	if clean_pid.begins_with("unit_"):
		clean_pid = clean_pid.substr(5)
	if monogram_source.strip_edges() == "":
		monogram_source = clean_pid.replace("_", " ")
	var initial: String = monogram_source.strip_edges().substr(0, 1).to_upper()
	if initial == "":
		initial = "?"
	_portrait_monogram_label.text = initial

	var tint_hash: int = absi(hash(portrait_id if portrait_id != "" else speaker)) % 360
	var base: Color = Color.from_hsv(float(tint_hash) / 360.0, 0.34, 0.28)
	if _portrait_fallback_style != null:
		_portrait_fallback_style.bg_color = base
		_portrait_fallback_style.border_color = Color(_opts_accent_color.r, _opts_accent_color.g, _opts_accent_color.b, 0.65)


# ---------------------------------------------------------------------------
# Typewriter & Per-Frame Updates
# ---------------------------------------------------------------------------

func _start_typewriter(label: Label, body: String) -> void:
	_active_text_label = label
	_current_text = body
	_current_text_length = body.length()
	_typewriter_chars = 0.0
	_reveal_complete = false
	_reveal_active = false
	if label == null:
		_reveal_complete = true
		return
	label.text = body
	if _current_text_length <= 0:
		label.visible_characters = 0
		_reveal_complete = true
	else:
		label.visible_characters = 0
		_reveal_active = true


func _update_typewriter(delta: float) -> void:
	if not _reveal_active or _reveal_complete:
		return
	_typewriter_chars = minf(float(_current_text_length), _typewriter_chars + delta * CHARS_PER_SECOND)
	var shown: int = int(floor(_typewriter_chars))
	if _active_text_label != null:
		_active_text_label.visible_characters = shown
	if shown >= _current_text_length:
		_complete_typewriter()


func _complete_typewriter() -> void:
	if _reveal_complete:
		return
	_typewriter_chars = float(_current_text_length)
	if _active_text_label != null:
		_active_text_label.visible_characters = _current_text_length
	_reveal_active = false
	_reveal_complete = true
	_update_next_indicator()


func _update_letterbox(delta: float) -> void:
	if _letterbox_progress >= 1.0:
		return
	_letterbox_progress = minf(1.0, _letterbox_progress + delta * 3.4)
	var eased: float = 1.0 - pow(1.0 - _letterbox_progress, 3.0)
	_set_letterbox_height(LETTERBOX_BAR_HEIGHT * eased)


func _set_letterbox_height(height: float) -> void:
	if _letterbox_top != null:
		_letterbox_top.offset_top = 0.0
		_letterbox_top.offset_bottom = height
	if _letterbox_bottom != null:
		_letterbox_bottom.offset_top = -height
		_letterbox_bottom.offset_bottom = 0.0


func _update_backdrop_motion() -> void:
	if _backdrop_clip == null or _backdrop_motion == null:
		return
	var clip_size: Vector2 = _backdrop_clip.size
	if clip_size.x <= 1.0 or clip_size.y <= 1.0:
		return
	var phase: float = float(_backdrop_seed) * 0.017
	_backdrop_motion.pivot_offset = clip_size * 0.5
	var zoom: float = 1.13 + 0.045 * sin(_ui_time * 0.34 + phase)
	var drift: Vector2 = Vector2(
		sin(_ui_time * 0.24 + phase) * 14.0,
		cos(_ui_time * 0.19 + phase * 1.7) * 9.0
	)
	_backdrop_motion.scale = Vector2(zoom, zoom)
	_backdrop_motion.position = drift


func _update_fades(delta: float) -> void:
	var step: float = delta * 7.0
	if _dialogue_root != null and _dialogue_root.visible:
		_dialogue_root.modulate.a = minf(1.0, _dialogue_root.modulate.a + step)
	if _narration_root != null and _narration_root.visible:
		_narration_root.modulate.a = minf(1.0, _narration_root.modulate.a + step)
	if _title_card_root != null and _title_card_root.visible:
		_title_card_root.modulate.a = minf(1.0, _title_card_root.modulate.a + step)


func _update_next_indicator() -> void:
	if _next_indicator == null:
		return
	if not _playing or not _reveal_complete:
		_next_indicator.visible = false
		return
	_next_indicator.visible = true
	var blink: float = 0.55 + 0.45 * absf(sin(_ui_time * 3.6))
	_next_indicator.modulate.a = blink


func _finish(skipped: bool) -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	_was_skipped = skipped
	_playing = false
	_reveal_active = false
	if _next_indicator != null:
		_next_indicator.visible = false
	if _hint_label != null:
		_hint_label.visible = false
	finished.emit(skipped)


# ---------------------------------------------------------------------------
# UI Construction (code-first, no .tscn)
# ---------------------------------------------------------------------------

func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	theme = TacticalUiTheme.build_theme()

	# 1. Backdrop clip & Ken Burns motion container
	_backdrop_clip = Control.new()
	_backdrop_clip.name = "BackdropClip"
	_backdrop_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_clip.clip_contents = true
	_backdrop_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop_clip)

	_backdrop_motion = Control.new()
	_backdrop_motion.name = "BackdropMotion"
	_backdrop_motion.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_motion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_clip.add_child(_backdrop_motion)

	_backdrop_fallback = _CinematicBackdropFallback.new()
	_backdrop_fallback.name = "ProceduralBackdrop"
	_backdrop_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_motion.add_child(_backdrop_fallback)

	_backdrop_texture = TextureRect.new()
	_backdrop_texture.name = "BackdropTexture"
	_backdrop_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_backdrop_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_texture.visible = false
	_backdrop_motion.add_child(_backdrop_texture)

	# 2. Dark readability vignette scrim
	_vignette = _CutsceneScrim.new()
	_vignette.name = "CinematicScrim"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	# 3. Cinematic letterbox bars
	_letterbox_top = ColorRect.new()
	_letterbox_top.name = "LetterboxTop"
	_letterbox_top.anchor_left = 0.0
	_letterbox_top.anchor_right = 1.0
	_letterbox_top.anchor_top = 0.0
	_letterbox_top.anchor_bottom = 0.0
	_letterbox_top.offset_left = 0.0
	_letterbox_top.offset_right = 0.0
	_letterbox_top.offset_top = 0.0
	_letterbox_top.offset_bottom = 0.0
	_letterbox_top.color = Color(0.01, 0.012, 0.02, 0.94)
	_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_top)

	_letterbox_bottom = ColorRect.new()
	_letterbox_bottom.name = "LetterboxBottom"
	_letterbox_bottom.anchor_left = 0.0
	_letterbox_bottom.anchor_right = 1.0
	_letterbox_bottom.anchor_top = 1.0
	_letterbox_bottom.anchor_bottom = 1.0
	_letterbox_bottom.offset_left = 0.0
	_letterbox_bottom.offset_right = 0.0
	_letterbox_bottom.offset_top = 0.0
	_letterbox_bottom.offset_bottom = 0.0
	_letterbox_bottom.color = Color(0.01, 0.012, 0.02, 0.94)
	_letterbox_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_bottom)

	# 4. Location / chapter chrome label (top-left)
	_location_label = Label.new()
	_location_label.name = "LocationLabel"
	_location_label.anchor_left = 0.0
	_location_label.anchor_right = 0.0
	_location_label.anchor_top = 0.0
	_location_label.anchor_bottom = 0.0
	_location_label.offset_left = 34.0
	_location_label.offset_top = 8.0
	_location_label.offset_right = 640.0
	_location_label.offset_bottom = 48.0
	_location_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_location_label.text = ""
	_location_label.add_theme_font_size_override("font_size", 14)
	_location_label.add_theme_color_override("font_color", Color("#d8c9a3"))
	_location_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
	_location_label.add_theme_constant_override("outline_size", 3)
	_location_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_location_label)

	# 5. Dialogue beat layout
	_build_dialogue_root()

	# 6. Narration beat layout
	_build_narration_root()

	# 7. Title card beat layout
	_build_title_card_root()

	# 8. Footer hint + next indicator
	_next_indicator = Label.new()
	_next_indicator.name = "NextIndicator"
	_next_indicator.anchor_left = 1.0
	_next_indicator.anchor_right = 1.0
	_next_indicator.anchor_top = 1.0
	_next_indicator.anchor_bottom = 1.0
	_next_indicator.offset_left = -360.0
	_next_indicator.offset_right = -334.0
	_next_indicator.offset_top = -45.0
	_next_indicator.offset_bottom = -17.0
	_next_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next_indicator.text = "▼"
	_next_indicator.add_theme_font_size_override("font_size", 16)
	_next_indicator.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_next_indicator.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	_next_indicator.add_theme_constant_override("outline_size", 3)
	_next_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_indicator.visible = false
	add_child(_next_indicator)

	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.anchor_left = 1.0
	_hint_label.anchor_right = 1.0
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = -326.0
	_hint_label.offset_right = -28.0
	_hint_label.offset_top = -45.0
	_hint_label.offset_bottom = -17.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.text = HINT_TEXT
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color("#d8c9a3"))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.visible = false
	add_child(_hint_label)

	_disable_mouse_on_descendants(self)
	_hide_all_beat_roots()
	if not resized.is_connected(_update_dialogue_row_layout):
		resized.connect(_update_dialogue_row_layout)
	_update_dialogue_row_layout()


func _build_dialogue_root() -> void:
	_dialogue_root = Control.new()
	_dialogue_root.name = "DialogueRoot"
	_dialogue_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_root.visible = false
	add_child(_dialogue_root)

	_dialogue_row = HBoxContainer.new()
	_dialogue_row.name = "DialogueRow"
	_dialogue_row.anchor_left = 0.5
	_dialogue_row.anchor_right = 0.5
	_dialogue_row.anchor_top = 1.0
	_dialogue_row.anchor_bottom = 1.0
	_dialogue_row.offset_left = -DIALOGUE_ROW_MAX_WIDTH * 0.5
	_dialogue_row.offset_right = DIALOGUE_ROW_MAX_WIDTH * 0.5
	_dialogue_row.offset_top = -346.0
	_dialogue_row.offset_bottom = -80.0
	_dialogue_row.add_theme_constant_override("separation", 16)
	_dialogue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_root.add_child(_dialogue_row)

	# Portrait frame (left by default; repositioned to the right for side == "right")
	_portrait_frame = PanelContainer.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.custom_minimum_size = Vector2(206.0, 250.0)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait_style: StyleBoxFlat = StyleBoxFlat.new()
	portrait_style.bg_color = Color(0.055, 0.07, 0.11, 0.96)
	portrait_style.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	portrait_style.set_border_width_all(3)
	portrait_style.set_corner_radius_all(6)
	portrait_style.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	portrait_style.shadow_size = 12
	portrait_style.shadow_offset = Vector2(0.0, 4.0)
	portrait_style.content_margin_left = 5.0
	portrait_style.content_margin_right = 5.0
	portrait_style.content_margin_top = 5.0
	portrait_style.content_margin_bottom = 5.0
	_portrait_frame.add_theme_stylebox_override("panel", portrait_style)
	_dialogue_row.add_child(_portrait_frame)

	var portrait_holder: Control = Control.new()
	portrait_holder.name = "PortraitHolder"
	portrait_holder.custom_minimum_size = Vector2(196.0, 240.0)
	portrait_holder.clip_contents = true
	portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(portrait_holder)

	_portrait_texture = TextureRect.new()
	_portrait_texture.name = "PortraitTexture"
	_portrait_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_texture.visible = false
	portrait_holder.add_child(_portrait_texture)

	_portrait_fallback = PanelContainer.new()
	_portrait_fallback.name = "PortraitMonogram"
	_portrait_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_fallback_style = StyleBoxFlat.new()
	_portrait_fallback_style.bg_color = Color("#1c2333")
	_portrait_fallback_style.border_color = Color(TacticalUiTheme.COLOR_ACCENT_GOLD.r, TacticalUiTheme.COLOR_ACCENT_GOLD.g, TacticalUiTheme.COLOR_ACCENT_GOLD.b, 0.5)
	_portrait_fallback_style.set_border_width_all(1)
	_portrait_fallback_style.set_corner_radius_all(3)
	_portrait_fallback.add_theme_stylebox_override("panel", _portrait_fallback_style)
	portrait_holder.add_child(_portrait_fallback)

	_portrait_monogram_label = Label.new()
	_portrait_monogram_label.name = "MonogramLabel"
	_portrait_monogram_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_monogram_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait_monogram_label.add_theme_font_size_override("font_size", 88)
	_portrait_monogram_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_portrait_monogram_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 0.95))
	_portrait_monogram_label.add_theme_constant_override("outline_size", 8)
	_portrait_monogram_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_monogram_label.text = "?"
	_portrait_fallback.add_child(_portrait_monogram_label)

	# Dialogue text panel
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.048, 0.078, 0.93)
	panel_style.border_color = TacticalUiTheme.COLOR_BORDER_GOLD
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(6)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	panel_style.shadow_size = 14
	panel_style.shadow_offset = Vector2(0.0, 5.0)
	panel_style.content_margin_left = 26.0
	panel_style.content_margin_right = 26.0
	panel_style.content_margin_top = 20.0
	panel_style.content_margin_bottom = 20.0
	_dialogue_panel.add_theme_stylebox_override("panel", panel_style)
	_dialogue_row.add_child(_dialogue_panel)

	var text_vbox: VBoxContainer = VBoxContainer.new()
	text_vbox.name = "DialogueVBox"
	text_vbox.add_theme_constant_override("separation", 12)
	text_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_child(text_vbox)

	var nameplate_row: HBoxContainer = HBoxContainer.new()
	nameplate_row.name = "NameplateRow"
	nameplate_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	nameplate_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_vbox.add_child(nameplate_row)

	_nameplate_panel = PanelContainer.new()
	_nameplate_panel.name = "Nameplate"
	_nameplate_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_nameplate_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nameplate_style: StyleBoxFlat = StyleBoxFlat.new()
	nameplate_style.bg_color = Color(0.10, 0.08, 0.045, 0.96)
	nameplate_style.border_color = TacticalUiTheme.COLOR_ACCENT_GOLD
	nameplate_style.border_width_left = 4
	nameplate_style.border_width_top = 1
	nameplate_style.border_width_right = 1
	nameplate_style.border_width_bottom = 1
	nameplate_style.set_corner_radius_all(3)
	nameplate_style.content_margin_left = 14.0
	nameplate_style.content_margin_right = 14.0
	nameplate_style.content_margin_top = 5.0
	nameplate_style.content_margin_bottom = 5.0
	_nameplate_panel.add_theme_stylebox_override("panel", nameplate_style)
	nameplate_row.add_child(_nameplate_panel)

	_speaker_label = Label.new()
	_speaker_label.name = "SpeakerLabel"
	_speaker_label.text = DEFAULT_SPEAKER
	_speaker_label.add_theme_font_size_override("font_size", 20)
	_speaker_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_speaker_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.01, 0.95))
	_speaker_label.add_theme_constant_override("outline_size", 3)
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate_panel.add_child(_speaker_label)

	var nameplate_spacer: Control = Control.new()
	nameplate_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nameplate_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nameplate_row.add_child(nameplate_spacer)

	_beat_counter_label = Label.new()
	_beat_counter_label.name = "BeatCounter"
	_beat_counter_label.text = ""
	_beat_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_beat_counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_beat_counter_label.add_theme_font_size_override("font_size", 12)
	_beat_counter_label.add_theme_color_override("font_color", Color(0.85, 0.80, 0.68, 0.62))
	_beat_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nameplate_row.add_child(_beat_counter_label)

	_text_label = Label.new()
	_text_label.name = "DialogueText"
	_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text_label.add_theme_font_size_override("font_size", 21)
	_text_label.add_theme_constant_override("line_spacing", 8)
	_text_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_text_label.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.04, 0.9))
	_text_label.add_theme_constant_override("outline_size", 3)
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.text = ""
	text_vbox.add_child(_text_label)


func _build_narration_root() -> void:
	_narration_root = Control.new()
	_narration_root.name = "NarrationRoot"
	_narration_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_narration_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_root.visible = false
	add_child(_narration_root)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 130)
	margin.add_theme_constant_override("margin_right", 130)
	margin.add_theme_constant_override("margin_top", 130)
	margin.add_theme_constant_override("margin_bottom", 150)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_root.add_child(margin)

	var center: CenterContainer = CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	_narration_panel = PanelContainer.new()
	_narration_panel.name = "NarrationPanel"
	_narration_panel.custom_minimum_size = Vector2(820.0, 0.0)
	_narration_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var narration_style: StyleBoxFlat = StyleBoxFlat.new()
	narration_style.bg_color = Color(0.02, 0.028, 0.05, 0.72)
	narration_style.border_color = Color(TacticalUiTheme.COLOR_BORDER_GOLD.r, TacticalUiTheme.COLOR_BORDER_GOLD.g, TacticalUiTheme.COLOR_BORDER_GOLD.b, 0.55)
	narration_style.border_width_top = 1
	narration_style.border_width_bottom = 1
	narration_style.set_corner_radius_all(4)
	narration_style.content_margin_left = 34.0
	narration_style.content_margin_right = 34.0
	narration_style.content_margin_top = 22.0
	narration_style.content_margin_bottom = 22.0
	narration_style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	narration_style.shadow_size = 10
	_narration_panel.add_theme_stylebox_override("panel", narration_style)
	center.add_child(_narration_panel)

	var narration_vbox: VBoxContainer = VBoxContainer.new()
	narration_vbox.name = "NarrationVBox"
	narration_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narration_vbox.add_theme_constant_override("separation", 8)
	narration_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_panel.add_child(narration_vbox)

	var narration_counter_row: HBoxContainer = HBoxContainer.new()
	narration_counter_row.alignment = BoxContainer.ALIGNMENT_END
	narration_counter_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	narration_vbox.add_child(narration_counter_row)

	_narration_beat_counter_label = Label.new()
	_narration_beat_counter_label.name = "NarrationBeatCounter"
	_narration_beat_counter_label.text = ""
	_narration_beat_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_narration_beat_counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration_beat_counter_label.add_theme_font_size_override("font_size", 12)
	_narration_beat_counter_label.add_theme_color_override("font_color", Color(0.85, 0.80, 0.68, 0.62))
	_narration_beat_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	narration_counter_row.add_child(_narration_beat_counter_label)

	_narration_label = Label.new()
	_narration_label.name = "NarrationText"
	_narration_label.custom_minimum_size = Vector2(750.0, 0.0)
	_narration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration_label.add_theme_font_size_override("font_size", 23)
	_narration_label.add_theme_constant_override("line_spacing", 11)
	_narration_label.add_theme_color_override("font_color", Color("#f4ecd8"))
	_narration_label.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.04, 0.94))
	_narration_label.add_theme_constant_override("outline_size", 4)
	_narration_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_label.text = ""
	narration_vbox.add_child(_narration_label)


func _build_title_card_root() -> void:
	_title_card_root = Control.new()
	_title_card_root.name = "TitleCardRoot"
	_title_card_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card_root.visible = false
	add_child(_title_card_root)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card_root.add_child(center)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "TitleCardVBox"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	_title_ornament_top = ColorRect.new()
	_title_ornament_top.custom_minimum_size = Vector2(160.0, 3.0)
	_title_ornament_top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title_ornament_top.color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_title_ornament_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title_ornament_top)

	_title_heading_label = Label.new()
	_title_heading_label.name = "TitleHeading"
	_title_heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_heading_label.add_theme_font_size_override("font_size", 58)
	_title_heading_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_ACCENT_GOLD)
	_title_heading_label.add_theme_color_override("font_outline_color", Color(0.03, 0.035, 0.06, 0.96))
	_title_heading_label.add_theme_constant_override("outline_size", 10)
	_title_heading_label.add_theme_constant_override("shadow_offset_x", 3)
	_title_heading_label.add_theme_constant_override("shadow_offset_y", 4)
	_title_heading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_heading_label.text = DEFAULT_TITLE
	vbox.add_child(_title_heading_label)

	_title_divider = ColorRect.new()
	_title_divider.custom_minimum_size = Vector2(300.0, 2.0)
	_title_divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title_divider.color = TacticalUiTheme.COLOR_ACCENT_GOLD
	_title_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title_divider)

	_title_subtitle_label = Label.new()
	_title_subtitle_label.name = "TitleSubtitle"
	_title_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_subtitle_label.custom_minimum_size = Vector2(720.0, 0.0)
	_title_subtitle_label.add_theme_font_size_override("font_size", 23)
	_title_subtitle_label.add_theme_constant_override("line_spacing", 6)
	_title_subtitle_label.add_theme_color_override("font_color", TacticalUiTheme.COLOR_TEXT_IVORY)
	_title_subtitle_label.add_theme_color_override("font_outline_color", Color(0.03, 0.035, 0.06, 0.95))
	_title_subtitle_label.add_theme_constant_override("outline_size", 4)
	_title_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_subtitle_label.text = ""
	vbox.add_child(_title_subtitle_label)


func _disable_mouse_on_descendants(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control:
			var ctrl: Control = child as Control
			ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_disable_mouse_on_descendants(child)


static func _parse_color(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw as Color
	if raw is String:
		var s: String = String(raw).strip_edges()
		if s != "" and Color.html_is_valid(s):
			return Color.html(s)
	return fallback


# ===========================================================================
# Inner Classes: Procedural Backdrop & Cinematic Scrim
# ===========================================================================

class _CinematicBackdropFallback extends Control:
	var _sky_top: Color = Color("#0b1226")
	var _sky_mid: Color = Color("#263a63")
	var _sky_low: Color = Color("#b46a58")
	var _ground_top: Color = Color("#1b2032")
	var _ground_bottom: Color = Color("#070a12")
	var _sun_color: Color = Color("#ffd9a0")
	var _seed: int = 1

	func configure_for_key(key: String, accent: Color) -> void:
		var lower: String = key.to_lower()
		_seed = absi(hash(key)) + 7
		if lower.contains("ember") or lower.contains("fire") or lower.contains("burn") or lower.contains("scorch"):
			_sky_top = Color("#17090f")
			_sky_mid = Color("#6d1d18")
			_sky_low = Color("#d0682a")
			_ground_top = Color("#2c1612")
			_ground_bottom = Color("#0a0505")
			_sun_color = Color("#ffb454")
		elif lower.contains("frost") or lower.contains("glacier") or lower.contains("ice") or lower.contains("snow") or lower.contains("winter"):
			_sky_top = Color("#071426")
			_sky_mid = Color("#2a557d")
			_sky_low = Color("#a7d1ea")
			_ground_top = Color("#20374d")
			_ground_bottom = Color("#07111c")
			_sun_color = Color("#e0f2fe")
		elif lower.contains("desert") or lower.contains("canyon") or lower.contains("dune") or lower.contains("sand"):
			_sky_top = Color("#181f36")
			_sky_mid = Color("#7b4638")
			_sky_low = Color("#e8a45f")
			_ground_top = Color("#4d2c20")
			_ground_bottom = Color("#140b08")
			_sun_color = Color("#ffd27a")
		elif lower.contains("fortress") or lower.contains("citadel") or lower.contains("fort") or lower.contains("castle") or lower.contains("highland"):
			_sky_top = Color("#0c111d")
			_sky_mid = Color("#33405d")
			_sky_low = Color("#8c98b6")
			_ground_top = Color("#1c2130")
			_ground_bottom = Color("#080a11")
			_sun_color = Color("#f5d08a")
		else:
			_sky_top = Color("#0b1226")
			_sky_mid = Color("#263a63")
			_sky_low = Color("#b46a58")
			_ground_top = Color("#1b2032")
			_ground_bottom = Color("#070a12")
			_sun_color = Color("#ffd9a0")
		# Let custom accent tint the horizon glow subtly.
		_sun_color = _sun_color.lerp(accent, 0.22)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var horizon: float = h * 0.64
		var bands: int = 28
		for i: int in range(bands):
			var t0: float = float(i) / float(bands)
			var t1: float = float(i + 1) / float(bands)
			var tm: float = (t0 + t1) * 0.5
			var col: Color = _sky_top.lerp(_sky_mid, tm / 0.52) if tm < 0.52 else _sky_mid.lerp(_sky_low, (tm - 0.52) / 0.48)
			draw_rect(Rect2(0.0, floorf(t0 * horizon), w, ceilf((t1 - t0) * horizon) + 1.0), col, true)

		# Atmospheric sun / moon glow
		var sun_x: float = w * (0.28 + 0.08 * float((_seed / 7) % 5))
		var sun_y: float = horizon * (0.50 + 0.06 * float((_seed / 3) % 4))
		var max_r: float = minf(w, h) * 0.26
		for ring: int in range(9, 0, -1):
			var frac: float = float(ring) / 9.0
			draw_circle(Vector2(sun_x, sun_y), max_r * frac, Color(_sun_color.r, _sun_color.g, _sun_color.b, (1.0 - frac) * 0.07 + 0.012))
		draw_circle(Vector2(sun_x, sun_y), minf(w, h) * 0.052, Color(_sun_color.r, _sun_color.g, _sun_color.b, 0.72))

		# Distant mountain ridge silhouette
		var ridge_peak: float = h * 0.18
		var ridge: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, horizon + 4.0),
			Vector2(0.0, horizon - ridge_peak * 0.55),
			Vector2(w * 0.12, horizon - ridge_peak * 0.95),
			Vector2(w * 0.26, horizon - ridge_peak * 0.42),
			Vector2(w * 0.42, horizon - ridge_peak * 1.08),
			Vector2(w * 0.58, horizon - ridge_peak * 0.52),
			Vector2(w * 0.74, horizon - ridge_peak * 0.88),
			Vector2(w * 0.89, horizon - ridge_peak * 0.36),
			Vector2(w, horizon - ridge_peak * 0.62),
			Vector2(w, horizon + 4.0),
		])
		draw_colored_polygon(ridge, Color(_sky_top.r * 0.65, _sky_top.g * 0.68, _sky_top.b * 0.78, 0.72))

		# Nearer hills
		var hills: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, horizon + 4.0),
			Vector2(0.0, horizon - h * 0.045),
			Vector2(w * 0.20, horizon - h * 0.075),
			Vector2(w * 0.40, horizon - h * 0.032),
			Vector2(w * 0.64, horizon - h * 0.068),
			Vector2(w * 0.86, horizon - h * 0.028),
			Vector2(w, horizon - h * 0.055),
			Vector2(w, horizon + 4.0),
		])
		draw_colored_polygon(hills, Color(_sky_top.r * 0.55, _sky_top.g * 0.58, _sky_top.b * 0.68, 0.82))

		# Ground plane gradient
		var ground_bands: int = 18
		var ground_h: float = h - horizon
		for i: int in range(ground_bands):
			var g0: float = float(i) / float(ground_bands)
			var g1: float = float(i + 1) / float(ground_bands)
			var gcol: Color = _ground_top.lerp(_ground_bottom, g0)
			draw_rect(Rect2(0.0, horizon + floorf(g0 * ground_h), w, ceilf((g1 - g0) * ground_h) + 1.0), gcol, true)

		# Soft horizon mist strip
		for i: int in range(5):
			var f: float = float(i) / 5.0
			var alpha: float = (1.0 - f) * 0.12
			draw_rect(Rect2(0.0, horizon - 18.0 + f * 12.0, w, 14.0), Color(_sky_low.r, _sky_low.g, _sky_low.b, alpha), true)

		# Sparse drifting atmospheric motes (static seed-based positions)
		for i: int in range(18):
			var sx: float = fmod(float((_seed + i * 97) % 997) / 997.0, 1.0) * w
			var sy: float = h * (0.12 + 0.62 * (float((_seed + i * 53) % 991) / 991.0))
			var r: float = 1.4 + float(i % 3) * 0.7
			draw_circle(Vector2(sx, sy), r, Color(_sun_color.r, _sun_color.g, _sun_color.b, 0.22))


class _CutsceneScrim extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		# Vertical darkening gradient (darker at top & bottom)
		var bands: int = 20
		for i: int in range(bands):
			var t0: float = float(i) / float(bands)
			var t1: float = float(i + 1) / float(bands)
			var tm: float = (t0 + t1) * 0.5
			var a_top: float = 0.44 * pow(maxf(0.0, 1.0 - tm * 1.8), 2.0)
			var a_bot: float = 0.66 * pow(maxf(0.0, (tm - 0.42) / 0.58), 2.2)
			var alpha: float = clampf(maxf(a_top, a_bot) + 0.05, 0.0, 0.82)
			draw_rect(Rect2(0.0, floorf(t0 * h), w, ceilf((t1 - t0) * h) + 1.0), Color(0.015, 0.02, 0.035, alpha), true)

		# Side vignette columns
		var cols: int = 14
		var side_w: float = w * 0.17
		for i: int in range(cols):
			var f: float = float(i) / float(cols)
			var alpha_side: float = (1.0 - f) * (1.0 - f) * 0.46
			var cw: float = side_w / float(cols)
			var col: Color = Color(0.01, 0.015, 0.03, alpha_side)
			draw_rect(Rect2(float(i) * cw, 0.0, cw + 1.0, h), col, true)
			draw_rect(Rect2(w - float(i + 1) * cw, 0.0, cw + 1.0, h), col, true)

		# Subtle top & bottom corner darkening for cinematic framing
		for ring: int in range(6):
			var f2: float = float(ring) / 6.0
			var bw: float = w * 0.25 * (1.0 - f2)
			var bh: float = h * 0.20 * (1.0 - f2)
			var corner_col: Color = Color(0.0, 0.0, 0.01, 0.05)
			draw_rect(Rect2(0.0, 0.0, bw, bh), corner_col, true)
			draw_rect(Rect2(w - bw, 0.0, bw, bh), corner_col, true)
			draw_rect(Rect2(0.0, h - bh, bw, bh), corner_col, true)
			draw_rect(Rect2(w - bw, h - bh, bw, bh), corner_col, true)
