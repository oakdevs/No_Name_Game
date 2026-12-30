class_name StoryCutsceneScreen
extends UiScreen
## Cinematic story cutscene modal screen for MapDef intro/outro cutscene beats.
## Strictly presentational: emits finished(skipped) only and never mutates BattleState.
## Resolves backdrop/portrait art from res://assets/ with procedural fallbacks.

signal finished(skipped: bool)

const CHARS_PER_SECOND: float = 40.0
const LETTERBOX_BAR_HEIGHT: float = 56.0
const LETTERBOX_ALPHA: float = 0.94
const SKIP_GRACE_SECONDS: float = 0.15
## Width of the one column that all boxes, the location and the hints share.
const DIALOGUE_ROW_MAX_WIDTH: float = 960.0
const DIALOGUE_ROW_SIDE_MARGIN: float = 72.0
## Distance of the text boxes to the bottom of the screen: just above the letterbox bar.
const BOX_BOTTOM: float = LETTERBOX_BAR_HEIGHT + TacticalUiTheme.SPACE_L
const PORTRAIT_SIZE: float = 384.0
## Room in the shared column that a portrait takes from the text box. The rest of the picture
## stands outside the column and above the box. It laps over the box's edge, not its ornament.
const PORTRAIT_SLOT: float = 236.0
const PORTRAIT_OVERLAP: float = 4.0
## Lowest height of the boxes, so that a short text does not make a flat strip.
const BOX_MIN_HEIGHT: float = 224.0
const PORTRAIT_FADE_SPEED: float = 5.0
## The box is always tall enough for this many lines, so it keeps its size from beat to beat.
const TEXT_LINES: int = 3
const NARRATION_MEASURE: float = 720.0
const INDICATOR_SLOT_WIDTH: float = 16.0
const BACKDROP_TEXTURE_DIR: String = "res://assets/backdrops/"
const PORTRAIT_TEXTURE_DIR: String = "res://assets/portraits/"
const SPRITE_TEXTURE_DIR: String = "res://assets/sprites/"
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
## Transparent means none was given.
var _opts_accent_color: Color = Color.TRANSPARENT
var _opts_sfx: SfxBank = null
## Speaker name -> "player", "enemy" or "ally", for the colour of the name band.
var _opts_speaker_factions: Dictionary = {}

# Built UI controls
var _backdrop_clip: Control = null
var _backdrop_motion: Control = null
var _backdrop_fallback: _CinematicBackdropFallback = null
var _backdrop_texture: TextureRect = null
var _vignette: _CutsceneScrim = null
var _letterbox_top: ColorRect = null
var _letterbox_bottom: ColorRect = null
var _location_panel: PanelContainer = null
var _location_label: Label = null
## Rows that span the shared column.
var _column_rows: Array[HBoxContainer] = []

var _dialogue_root: Control = null
var _dialogue_row: HBoxContainer = null
var _portrait_slot: Control = null
## Portrait id -> its picture at the size shown here, in the look of the skin.
var _pictures: Dictionary[String, Texture2D] = {}
## Portrait id -> the thread that makes its picture.
var _picture_jobs: Dictionary[String, _PictureJob] = {}
## Two frames: the picture of this beat, and the one before it that stays until this one is there.
var _portraits: Array[_Portrait] = []
var _shown_portrait: _Portrait = null
# The parts of the shown one.
var _portrait_frame: PanelContainer = null
var _portrait_texture: TextureRect = null
var _portrait_fallback: PanelContainer = null
var _portrait_monogram_label: Label = null
var _dialogue_panel: PanelContainer = null
var _nameplate_panel: PanelContainer = null
var _accent_tick: ColorRect = null
var _speaker_label: Label = null
var _text_label: Label = null
var _beat_counter_label: Label = null

var _narration_root: Control = null
## The box of the last beat, while it makes room for one of another kind.
var _leaving_root: Control = null
var _narration_row: HBoxContainer = null
var _narration_panel: PanelContainer = null
var _narration_label: Label = null
var _narration_beat_counter_label: Label = null

var _title_card_root: Control = null
var _title_panel: PanelContainer = null
var _title_heading_label: Label = null
var _title_rule: HSeparator = null
var _title_subtitle_label: Label = null

var _hint_panel: PanelContainer = null
var _hint_label: TacticalUiTheme.HintBar = null
var _hints: Array[PackedStringArray] = [
	PackedStringArray(["Enter / Space", "Next"]), PackedStringArray(["Esc", "Skip"]),
]
var _next_indicator: Control = null


func _init() -> void:
	super._init()
	blocks_board_input = true
	blocks_underlying_focus = true
	visible = true


func _ready() -> void:
	_ensure_ui_built()
	_update_layout()


## Rebuilds the screen in the new skin and carries on with the same beat at the same letter.
func on_skin_changed() -> void:
	if not _ui_built:
		return
	var typed: float = _typewriter_chars
	var active: bool = _reveal_active
	var complete: bool = _reveal_complete
	_build_ui()
	_refresh_static_chrome()
	if _beats.is_empty():
		_update_beat_counter()
		return
	_apply_beat(_current_index, false)
	_typewriter_chars = typed
	_reveal_active = active
	_reveal_complete = complete
	if _active_text_label != null:
		_active_text_label.visible_characters = int(floor(typed))
	for beat_root: Control in [_dialogue_root, _narration_root, _title_card_root]:
		beat_root.modulate.a = 1.0
	_end_portrait_fade()
	_update_next_indicator()


# ---------------------------------------------------------------------------
# Public Contract Surface
# ---------------------------------------------------------------------------

func configure(beats: Array[Dictionary], opts: Dictionary = {}) -> void:
	_ensure_ui_built()
	_beats.clear()
	for raw_beat: Dictionary in beats:
		if raw_beat != null:
			_beats.append(raw_beat.duplicate(true))
			_prepare_picture(String(raw_beat.get("portrait_id", "")).strip_edges())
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
	_hint_label.set_hints(_hints)
	_show_hints(false)
	if _next_indicator != null:
		_next_indicator.visible = false
	_update_layout()
	if _beats.is_empty():
		_hide_all_beat_roots()
		_update_beat_counter()
	else:
		_apply_beat(0, false)


## Shows the bound buttons of the device in use. Call again when the device changes.
func update_control_hints(config: InputConfig, active_device: String) -> void:
	_hints = [
		PackedStringArray([
			"LMB" if active_device == InputRouter.DEVICE_MOUSE
			else config.format_action_hints("confirm", active_device, 2).replace("/", " / "),
			"Next",
		]),
		PackedStringArray([config.format_action_hint("cancel", active_device), "Skip"]),
	]
	if _hint_label != null:
		_hint_label.set_hints(_hints)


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
	_update_layout()
	_set_letterbox_height(LETTERBOX_BAR_HEIGHT)
	_hint_label.set_hints(_hints)
	_show_hints(true)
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
		_beat_time = 0.0
		_apply_beat(next_idx, true)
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
	_collect_pictures()
	_update_fades(delta)
	_update_typewriter(delta)
	_update_next_indicator()


func _update_layout() -> void:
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
	# Whole even units keep the edges of all boxes on the same pixel.
	var half_w: float = floorf(minf(DIALOGUE_ROW_MAX_WIDTH, available_w) * 0.5)
	for box: HBoxContainer in _column_rows:
		box.offset_left = -half_w
		box.offset_right = half_w
	_title_panel.custom_minimum_size.x = half_w * 2.0
	# Dialogue and narration share one box height; only text beyond TEXT_LINES makes it grow.
	var text_font: Font = _text_label.get_theme_font("font")
	var line_h: float = text_font.get_height(_text_label.get_theme_font_size("font_size"))
	var text_h: float = line_h * TEXT_LINES + float(TacticalUiTheme.SPACE_XS * (TEXT_LINES - 1))
	var frame_h: float = _dialogue_panel.get_theme_stylebox("panel").get_minimum_size().y
	var band_h: float = _nameplate_panel.get_combined_minimum_size().y
	var box_h: float = maxf(BOX_MIN_HEIGHT, frame_h + band_h + TacticalUiTheme.SPACE_M + text_h)
	_dialogue_row.custom_minimum_size.y = ceilf(box_h * 0.25) * 4.0
	_narration_row.custom_minimum_size.y = _dialogue_row.custom_minimum_size.y
	for portrait: _Portrait in _portraits:
		_place_portrait(portrait, half_w)


## The picture stands on the lower edge of the text box, at the speaker's side of it.
func _place_portrait(portrait: _Portrait, half_width: float) -> void:
	var inner: float = half_width - PORTRAIT_SLOT - PORTRAIT_OVERLAP
	portrait.frame.offset_left = inner if portrait.is_right else -inner - PORTRAIT_SIZE
	portrait.frame.offset_right = portrait.frame.offset_left + PORTRAIT_SIZE
	portrait.frame.offset_top = -BOX_BOTTOM - PORTRAIT_SIZE
	portrait.frame.offset_bottom = -BOX_BOTTOM


# ---------------------------------------------------------------------------
# Options & Beat Application
# ---------------------------------------------------------------------------

func _parse_options(opts: Dictionary) -> void:
	_opts_map_name = String(opts.get("map_name", "")).strip_edges()
	_opts_map_id = String(opts.get("map_id", "")).strip_edges()
	_opts_backdrop_id = String(opts.get("backdrop_id", "")).strip_edges()
	_opts_title = String(opts.get("title", "")).strip_edges()
	_opts_accent_color = _parse_color(opts.get("accent_color"), Color.TRANSPARENT)
	var raw_factions: Variant = opts.get("speaker_factions", null)
	_opts_speaker_factions = raw_factions as Dictionary if raw_factions is Dictionary else {}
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
	_location_label.text = loc
	_location_panel.visible = loc != ""
	_apply_accent(_opts_accent_color)


## An accent colour named by the story marks the speaker.
func _apply_accent(accent: Color) -> void:
	if _accent_tick == null:
		return
	_accent_tick.color = accent
	_accent_tick.visible = accent.a > 0.0


func _apply_beat(index: int, announce_sfx: bool) -> void:
	if index < 0 or index >= _beats.size() or not _ui_built:
		return
	# From one beat to the next something always stays on the picture: the same box, or the old
	# one until the new one has come in over it.
	var old_root: Control = _beat_root() if index == _current_index + 1 else null
	if old_root != null and not old_root.visible:
		old_root = null
	var shown_alpha: float = old_root.modulate.a if old_root != null else 0.0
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
		_apply_title_card_beat(beat)
	elif _current_kind == "narration":
		_apply_narration_beat(beat)
	else:
		_apply_dialogue_beat(beat)
		if old_root != _dialogue_root:
			_end_portrait_fade()
	var new_root: Control = _beat_root()
	_leaving_root = old_root if old_root != new_root else null
	if old_root == new_root:
		new_root.modulate.a = shown_alpha
	elif old_root != null:
		old_root.visible = true
		old_root.modulate.a = shown_alpha
		move_child(new_root, maxi(new_root.get_index(), old_root.get_index()))
	if announce_sfx:
		_play_beat_sfx(beat)


## What the kind of beat on the screen is shown in.
func _beat_root() -> Control:
	match _current_kind:
		"title_card":
			return _title_card_root
		"narration":
			return _narration_root
	return _dialogue_root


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


func _apply_dialogue_beat(beat: Dictionary) -> void:
	_dialogue_root.visible = true
	var speaker: String = String(beat.get("speaker", "")).strip_edges()
	if speaker == "":
		speaker = DEFAULT_SPEAKER
	_speaker_label.text = speaker
	_show_speaker_side(speaker)
	var is_right: bool = String(beat.get("side", "left")).strip_edges().to_lower() == "right"
	_apply_portrait(String(beat.get("portrait_id", "")).strip_edges(), speaker, is_right)
	_dialogue_row.move_child(_portrait_slot, 1 if is_right else 0)

	var body: String = String(beat.get("text", ""))
	_start_typewriter(_text_label, body)
	_dialogue_root.modulate = Color(1.0, 1.0, 1.0, 0.0)


## Name band in the colour of the speaker's side; the player's for someone not on the map.
func _show_speaker_side(speaker: String) -> void:
	var faction: String = String(_opts_speaker_factions.get(speaker, "player"))
	if faction not in ["player", "enemy", "ally"]:
		faction = "player"
	_nameplate_panel.add_theme_stylebox_override(
		"panel", TacticalUiTheme.band_style(TacticalUiTheme.faction_field(faction))
	)


func _apply_narration_beat(beat: Dictionary) -> void:
	_narration_root.visible = true
	var body: String = String(beat.get("text", ""))
	_start_typewriter(_narration_label, body)
	_balance_lines(_narration_label, NARRATION_MEASURE)
	_narration_root.modulate = Color(1.0, 1.0, 1.0, 0.0)


func _apply_title_card_beat(beat: Dictionary) -> void:
	_title_card_root.visible = true
	var title_text: String = String(beat.get("title", "")).strip_edges()
	if title_text == "":
		title_text = _opts_title
	if title_text == "":
		title_text = _opts_map_name
	if title_text == "":
		title_text = DEFAULT_TITLE
	_title_heading_label.text = title_text
	var title_frame: StyleBox = _title_panel.get_theme_stylebox("panel")
	_balance_lines(_title_heading_label, _title_panel.custom_minimum_size.x - title_frame.get_minimum_size().x)
	_title_subtitle_label.text = String(beat.get("subtitle", "")).strip_edges()
	_title_subtitle_label.visible = _title_subtitle_label.text != ""
	_title_rule.visible = _title_subtitle_label.visible
	_title_card_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_active_text_label = null
	_current_text = ""
	_current_text_length = 0
	_reveal_active = false
	_reveal_complete = true
	_typewriter_chars = 0.0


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


## Puts the picture into the frame that is free, and fades from the other one to it.
func _apply_portrait(portrait_id: String, speaker: String, is_right: bool) -> void:
	var key: String = "%s|%s|%s" % [portrait_id, speaker, is_right]
	if _shown_portrait.key == key:
		return
	_end_portrait_fade()
	var next: _Portrait = _portraits[1] if _shown_portrait == _portraits[0] else _portraits[0]
	next.key = key
	next.is_right = is_right
	_place_portrait(next, _dialogue_row.offset_right)
	next.frame.modulate.a = 0.0
	next.frame.visible = true
	# In front of the old one, which it covers bit by bit.
	_dialogue_root.move_child(next.frame, -1)
	_use_portrait(next)

	var tex: Texture2D = resolve_portrait_texture(portrait_id)
	_portrait_texture.visible = tex != null
	_portrait_fallback.visible = tex == null
	if tex != null:
		_prepare_picture(portrait_id)
		_portrait_texture.texture = _pictures.get(portrait_id, tex) as Texture2D
		_portrait_texture.texture_filter = TacticalUiTheme.texture_filter()
		return
	_portrait_texture.texture = null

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


## Starts to make the picture in the size it has on the screen, unless that has been done.
func _prepare_picture(portrait_id: String) -> void:
	if _pictures.has(portrait_id) or _picture_jobs.has(portrait_id):
		return
	var tex: Texture2D = resolve_portrait_texture(portrait_id)
	var image: Image = tex.get_image() if tex != null else null
	if image == null or image.is_empty():
		return
	var job: _PictureJob = _PictureJob.new()
	job.image = image
	job.wanted = TacticalUiTheme.portrait_pixels(PORTRAIT_SIZE)
	job.task_id = WorkerThreadPool.add_task(job.run)
	_picture_jobs[portrait_id] = job


## Until its picture is ready, a speaker is shown with the original, which is less sharp.
func _collect_pictures() -> void:
	for portrait_id: String in _picture_jobs.keys():
		var job: _PictureJob = _picture_jobs[portrait_id]
		if not WorkerThreadPool.is_task_completed(job.task_id):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task_id)
		_picture_jobs.erase(portrait_id)
		_pictures[portrait_id] = ImageTexture.create_from_image(job.image)
		if _shown_portrait.key.begins_with(portrait_id + "|"):
			_portrait_texture.texture = _pictures[portrait_id]


func _drop_pictures() -> void:
	for job: _PictureJob in _picture_jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task_id)
	_picture_jobs.clear()
	_pictures.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_pictures()


func _use_portrait(portrait: _Portrait) -> void:
	_shown_portrait = portrait
	_portrait_frame = portrait.frame
	_portrait_texture = portrait.picture
	_portrait_fallback = portrait.fallback
	_portrait_monogram_label = portrait.monogram


func _update_portrait_fade(delta: float) -> void:
	if _shown_portrait.frame.modulate.a >= 1.0:
		return
	_shown_portrait.frame.modulate.a = minf(1.0, _shown_portrait.frame.modulate.a + delta * PORTRAIT_FADE_SPEED)
	for portrait: _Portrait in _portraits:
		# On the same side the old picture stays whole below the new one.
		if portrait != _shown_portrait and portrait.is_right != _shown_portrait.is_right:
			portrait.frame.modulate.a = 1.0 - _shown_portrait.frame.modulate.a
	if _shown_portrait.frame.modulate.a >= 1.0:
		_end_portrait_fade()


func _end_portrait_fade() -> void:
	for portrait: _Portrait in _portraits:
		portrait.frame.visible = portrait == _shown_portrait and portrait.key != ""
		portrait.frame.modulate.a = 1.0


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
	var root: Control = _beat_root()
	if root == null or not root.visible:
		return
	root.modulate.a = minf(1.0, root.modulate.a + delta * 7.0)
	if root == _dialogue_root:
		_update_portrait_fade(delta)
	if _leaving_root != null:
		# Goes only when the new one is half there, so the backdrop never shows through both.
		_leaving_root.modulate.a = minf(_leaving_root.modulate.a, 2.0 * (1.0 - root.modulate.a))
		if root.modulate.a >= 1.0:
			_leaving_root.visible = false
			_leaving_root = null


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
		_show_hints(false)
	finished.emit(skipped)


# ---------------------------------------------------------------------------
# UI Construction (code-first, no .tscn)
# ---------------------------------------------------------------------------

func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	resized.connect(_update_layout)
	_build_ui()


## Builds the whole screen from scratch. Also used when the skin changes, so nothing here may
## emit a signal or touch playback state.
func _build_ui() -> void:
	remove_children(self)
	_column_rows.clear()
	theme = TacticalUiTheme.build_theme()

	# 1. Backdrop clip & Ken Burns motion container
	_backdrop_clip = _full_rect(Control.new(), "BackdropClip", self)
	_backdrop_clip.clip_contents = true
	_backdrop_motion = _full_rect(Control.new(), "BackdropMotion", _backdrop_clip)
	_backdrop_fallback = _CinematicBackdropFallback.new()
	_full_rect(_backdrop_fallback, "ProceduralBackdrop", _backdrop_motion)
	_backdrop_texture = TextureRect.new()
	_backdrop_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_backdrop_texture.visible = false
	_full_rect(_backdrop_texture, "BackdropTexture", _backdrop_motion)

	# 2. Dark readability vignette scrim
	_vignette = _CutsceneScrim.new()
	_full_rect(_vignette, "CinematicScrim", self)

	# 3. Cinematic letterbox bars
	_letterbox_top = _build_letterbox("LetterboxTop", 0.0)
	_letterbox_bottom = _build_letterbox("LetterboxBottom", 1.0)

	# 4. One beat layout per kind
	_build_dialogue_root()
	_build_narration_root()
	_build_title_card_root()

	# 5. Location in the top bar, control hints in the bottom bar
	_build_header()
	_build_footer()

	TacticalUiTheme.add_screen_border(self)
	_disable_mouse_on_descendants(self)
	_hide_all_beat_roots()
	_set_letterbox_height(LETTERBOX_BAR_HEIGHT)
	_update_layout()


func _full_rect(ctrl: Control, node_name: String, parent: Node) -> Control:
	ctrl.name = node_name
	ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(ctrl)
	return ctrl


func _build_letterbox(node_name: String, edge: float) -> ColorRect:
	var bar: ColorRect = ColorRect.new()
	bar.name = node_name
	bar.anchor_right = 1.0
	bar.anchor_top = edge
	bar.anchor_bottom = edge
	bar.color = Color(TacticalUiTheme.SCRIM, LETTERBOX_ALPHA)
	add_child(bar)
	return bar


## A row spanning the shared column (see _update_layout). edge 0 = top of the screen, 1 = bottom.
func _column_row(node_name: String, parent: Node, edge: float, near: float, height: float) -> HBoxContainer:
	var box: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.PANEL_GAP)
	box.name = node_name
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = edge
	box.anchor_bottom = edge
	if edge > 0.0:
		box.offset_top = -near - height
		box.offset_bottom = -near
		box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	else:
		box.offset_top = near
		box.offset_bottom = near + height
	parent.add_child(box)
	_column_rows.append(box)
	return box


func _build_header() -> void:
	var header: HBoxContainer = _column_row("HeaderRow", self, 0.0, 0.0, LETTERBOX_BAR_HEIGHT)
	_location_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_SLIM)
	_location_panel.name = "LocationPanel"
	_location_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_location_panel)
	_location_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_STRONG)
	_location_label.name = "LocationLabel"
	_location_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_location_panel.add_child(_location_label)


func _build_footer() -> void:
	var footer: HBoxContainer = _column_row("FooterRow", self, 1.0, 0.0, LETTERBOX_BAR_HEIGHT)
	footer.alignment = BoxContainer.ALIGNMENT_END
	# The arrow blinks beside the bar, so the hints stay where they are.
	var slot: CenterContainer = CenterContainer.new()
	footer.add_child(slot)
	var arrow: Texture2D = TacticalUiTheme.picture("arrow_down")
	slot.custom_minimum_size = Vector2(INDICATOR_SLOT_WIDTH, 0.0) if arrow == null else arrow.get_size()
	_next_indicator = (
		TacticalUiTheme.picture_rect(arrow) if arrow != null
		else TacticalUiTheme.label("▼", TacticalUiTheme.TEXT_CAPTION)
	)
	_next_indicator.name = "NextIndicator"
	_next_indicator.visible = false
	slot.add_child(_next_indicator)
	_hint_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_SLIM)
	_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hint_panel.name = "HintPanel"
	_hint_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_hint_panel)
	# As wide as its words, or the bar would keep room for other keys.
	_hint_label = TacticalUiTheme.hint_bar()
	_hint_label.is_one_line = true
	_hint_label.name = "HintLabel"
	_hint_panel.add_child(_hint_label)
	_hint_label.set_hints(_hints)
	_show_hints(_playing)


func _show_hints(shown: bool) -> void:
	_hint_label.visible = shown
	_hint_panel.visible = shown


func _build_dialogue_root() -> void:
	_dialogue_root = _full_rect(Control.new(), "DialogueRoot", self)
	_dialogue_row = _column_row("DialogueRow", _dialogue_root, 1.0, BOX_BOTTOM, 0.0)

	_portrait_slot = Control.new()
	_portrait_slot.custom_minimum_size.x = PORTRAIT_SLOT - TacticalUiTheme.PANEL_GAP
	_dialogue_row.add_child(_portrait_slot)
	_drop_pictures()
	_portraits = [_Portrait.new(), _Portrait.new()]
	for portrait: _Portrait in _portraits:
		_dialogue_root.add_child(portrait.frame)
	_use_portrait(_portraits[0])

	# Dialogue text panel
	_dialogue_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_row.add_child(_dialogue_panel)
	var text_vbox: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	text_vbox.name = "DialogueVBox"
	_dialogue_panel.add_child(text_vbox)

	_nameplate_panel = PanelContainer.new()
	_nameplate_panel.name = "Nameplate"
	_show_speaker_side(DEFAULT_SPEAKER)
	text_vbox.add_child(_nameplate_panel)
	var nameplate_row: HBoxContainer = TacticalUiTheme.row(TacticalUiTheme.SPACE_M)
	nameplate_row.name = "NameplateRow"
	_nameplate_panel.add_child(nameplate_row)
	_accent_tick = TacticalUiTheme.tick_mark(Color.TRANSPARENT)
	nameplate_row.add_child(_accent_tick)
	_speaker_label = TacticalUiTheme.label(DEFAULT_SPEAKER, TacticalUiTheme.TEXT_BAND)
	_speaker_label.name = "SpeakerLabel"
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_label.clip_text = true
	_speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nameplate_row.add_child(_speaker_label)
	_beat_counter_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_BAND_VALUE)
	_beat_counter_label.name = "BeatCounter"
	_beat_counter_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nameplate_row.add_child(_beat_counter_label)

	_text_label = _story_text("DialogueText")
	_text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_vbox.add_child(_text_label)


func _build_narration_root() -> void:
	_narration_root = _full_rect(Control.new(), "NarrationRoot", self)
	_narration_row = _column_row("NarrationRow", _narration_root, 1.0, BOX_BOTTOM, 0.0)
	_narration_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_narration_panel.name = "NarrationPanel"
	_narration_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_narration_row.add_child(_narration_panel)

	# Same box as the dialogue; the text keeps to a narrower measure so lines stay readable.
	var narration_vbox: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	narration_vbox.name = "NarrationVBox"
	narration_vbox.custom_minimum_size.x = NARRATION_MEASURE
	narration_vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_narration_panel.add_child(narration_vbox)
	_narration_label = _story_text("NarrationText")
	_narration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	narration_vbox.add_child(_narration_label)
	narration_vbox.add_child(TacticalUiTheme.ornament())
	_narration_beat_counter_label = TacticalUiTheme.label("", TacticalUiTheme.TEXT_CAPTION)
	_narration_beat_counter_label.name = "NarrationBeatCounter"
	_narration_beat_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	narration_vbox.add_child(_narration_beat_counter_label)


func _build_title_card_root() -> void:
	_title_card_root = _full_rect(Control.new(), "TitleCardRoot", self)
	var center: CenterContainer = CenterContainer.new()
	_full_rect(center, "TitleCardCenter", _title_card_root)
	_title_panel = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	_title_panel.name = "TitleCardPanel"
	center.add_child(_title_panel)
	var vbox: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_L)
	vbox.name = "TitleCardVBox"
	_title_panel.add_child(vbox)

	_title_heading_label = TacticalUiTheme.paragraph(DEFAULT_TITLE, TacticalUiTheme.TEXT_DISPLAY)
	_title_heading_label.name = "TitleHeading"
	_title_heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_heading_label)
	_title_rule = TacticalUiTheme.ornament()
	vbox.add_child(_title_rule)
	_title_subtitle_label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_LEAD)
	_title_subtitle_label.name = "TitleSubtitle"
	_title_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_subtitle_label)


## Text that types out: heading size in the book face, with open lines. All of it is laid out
## from the start and only then revealed, so words never change line or slide while typing.
func _story_text(node_name: String) -> Label:
	var lbl: Label = TacticalUiTheme.paragraph("", TacticalUiTheme.TEXT_HEADING)
	lbl.name = node_name
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	lbl.add_theme_font_override("font", TacticalUiTheme.font(TacticalUiTheme.FONT_MEDIUM))
	lbl.add_theme_color_override("font_color", TacticalUiTheme.BONE)
	lbl.add_theme_constant_override("line_spacing", TacticalUiTheme.SPACE_XS)
	return lbl


## Centred text looks ragged when one word is left on the last line: narrows the label as far
## as it goes without another line.
func _balance_lines(lbl: Label, widest: float) -> void:
	var face: Font = lbl.get_theme_font("font")
	var face_size: int = lbl.get_theme_font_size("font_size")
	var height_at: Callable = func(width: float) -> float:
		return face.get_multiline_string_size(lbl.text, HORIZONTAL_ALIGNMENT_CENTER, width, face_size).y
	var full_height: float = height_at.call(widest)
	var low: float = widest * 0.5
	var high: float = widest
	while high - low > 4.0:
		var middle: float = (low + high) * 0.5
		if height_at.call(middle) > full_height:
			low = middle
		else:
			high = middle
	lbl.custom_minimum_size.x = ceilf(high * 0.5) * 2.0
	lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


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
# Inner Classes: Key Hints, Procedural Backdrop & Cinematic Scrim
# ===========================================================================

## Scales one portrait outside the main thread.
class _PictureJob extends RefCounted:
	var image: Image = null
	var wanted: int = 0
	var task_id: int = 0

	func run() -> void:
		TacticalUiTheme.scale_portrait(image, wanted)


## A framed picture of a speaker, or the first letter of the name where there is none.
class _Portrait extends RefCounted:
	var frame: PanelContainer = null
	var picture: TextureRect = TextureRect.new()
	var fallback: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_WELL)
	var monogram: Label = TacticalUiTheme.label("?", TacticalUiTheme.TEXT_DISPLAY)
	var is_right: bool = false
	## Picture, speaker and side; empty before the first use.
	var key: String = ""

	func _init() -> void:
		var holder: Control = Control.new()
		holder.name = "PortraitHolder"
		holder.clip_contents = true
		frame = TacticalUiTheme.framed(holder, TacticalUiTheme.FRAME_PORTRAIT)
		frame.name = "PortraitFrame"
		frame.anchor_left = 0.5
		frame.anchor_right = 0.5
		frame.anchor_top = 1.0
		frame.anchor_bottom = 1.0
		frame.visible = false
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.visible = false
		monogram.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		monogram.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback.add_child(monogram)
		for part: Control in [picture, fallback] as Array[Control]:
			part.set_anchors_preset(Control.PRESET_FULL_RECT)
			holder.add_child(part)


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
		if accent.a > 0.0:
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
		var alphas: PackedFloat32Array = PackedFloat32Array()
		for i: int in range(21):
			var t: float = float(i) / 20.0
			var a_top: float = 0.44 * pow(maxf(0.0, 1.0 - t * 1.8), 2.0)
			var a_bot: float = 0.66 * pow(maxf(0.0, (t - 0.42) / 0.58), 2.2)
			alphas.append(clampf(maxf(a_top, a_bot) + 0.05, 0.0, 0.82))
		TacticalUiTheme.draw_alpha_gradient(self, Rect2(0.0, 0.0, w, h), Color(TacticalUiTheme.SCRIM, 1.0), alphas, true)
		TacticalUiTheme.draw_edge_vignette(
			self, Rect2(0.0, 0.0, w, h), Color(TacticalUiTheme.SCRIM, 1.0), 0.46, Vector2(w * 0.17, 0.0)
		)
