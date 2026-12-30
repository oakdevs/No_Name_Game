class_name SceneFade
extends TextureRect
## Carries the last picture over a change of scene and lets it fade into the new one, so that
## nothing half-built shows between title, story and battle. Lies over everything, takes no input.

const FADE_TIME: float = 0.28
## Building a battle can take long. That time must not eat up the fade.
const LONGEST_STEP: float = 1.0 / 30.0

var _left: float = 0.0


func _init() -> void:
	name = "SceneFade"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	visible = false
	set_process(false)


## Call right before the scene changes. Does nothing before the first picture has been drawn.
func carry_over() -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless" or Engine.get_frames_drawn() == 0:
		return
	var picture: Image = get_viewport().get_texture().get_image()
	if picture != null and not picture.is_empty():
		start(ImageTexture.create_from_image(picture))


func start(picture: Texture2D) -> void:
	texture = picture
	_left = FADE_TIME
	modulate.a = 1.0
	visible = true
	set_process(true)


func is_fading() -> bool:
	return visible


func _process(delta: float) -> void:
	_left -= minf(delta, LONGEST_STEP)
	modulate.a = smoothstep(0.0, 1.0, clampf(_left / FADE_TIME, 0.0, 1.0))
	if _left <= 0.0:
		visible = false
		texture = null
		set_process(false)
