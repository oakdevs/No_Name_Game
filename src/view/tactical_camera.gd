class_name TacticalCamera
extends Node3D
## Rotatable 2.5D tactical diorama camera with 90-degree snap yaw,
## bounds-clamped smooth pan/zoom, screen-space input remapping,
## ray-to-tile picking, and damped combat impact shake.

signal yaw_quarter_changed(quarter: int)
signal zoom_changed(distance: float)
## The opening pan ran to its end or was cut short.
signal opening_pan_finished

const INVALID_TILE: Vector2i = Vector2i(-1, -1)
const QUARTER_COUNT: int = 4
const HALF_PI: float = PI * 0.5
const RAY_EPSILON: float = 0.0001
const MIN_PITCH_SIN: float = 0.35
const OPENING_PAN_HOLD: float = 0.9
const OPENING_PAN_TRAVEL: float = 1.4

@export_group("Diorama Framing")
@export var base_yaw_degrees: float = 45.0
@export var pitch_degrees: float = 46.0
@export var fov_degrees: float = 40.0
@export var near_clip: float = 0.1
@export var far_clip: float = 150.0
## Tile center offset in tile units: (0.5, 0.5) places tile (0, 0) center at (0.5, 0.5) * tile_size.
@export var tile_origin_offset: Vector2 = Vector2(0.5, 0.5)

@export_group("Pan & Zoom")
@export var default_zoom_distance: float = 13.5
@export var min_zoom_distance: float = 6.5
@export var max_zoom_distance: float = 24.0
@export var zoom_step: float = 2.0
@export var pan_sensitivity: float = 1.0

@export_group("Smoothing")
@export var focus_smooth_speed: float = 12.0
@export var yaw_smooth_speed: float = 14.0
@export var zoom_smooth_speed: float = 12.0
@export var shake_frequency: float = 52.0

var _yaw_pivot: Node3D = null
var _pitch_pivot: Node3D = null
var _camera: Camera3D = null

var _board_width: int = 0
var _board_height: int = 0
var _tile_size: float = 1.0
var _has_bounds: bool = false
var _bounds_min_xz: Vector2 = Vector2.ZERO
var _bounds_max_xz: Vector2 = Vector2.ZERO

var _has_explicit_focus: bool = false
var _current_focus: Vector3 = Vector3.ZERO
var _target_focus: Vector3 = Vector3.ZERO

## Pixels covered by the HUD on each side: x = left, y = top, z = right, w = bottom.
var _view_insets: Vector4 = Vector4.ZERO

var _opening_pan_active: bool = false
var _opening_pan_elapsed: float = 0.0
var _opening_pan_from: Vector3 = Vector3.ZERO
var _opening_pan_to: Vector3 = Vector3.ZERO

var _yaw_steps: int = 0
var _yaw_quarter: int = 0
var _current_yaw: float = 0.0
var _target_yaw: float = 0.0

var _current_distance: float = 13.5
var _target_distance: float = 13.5

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_time_remaining: float = 0.0
var _shake_elapsed: float = 0.0
var _shake_phase_x: float = 0.0
var _shake_phase_y: float = 1.7
var _shake_offset: Vector3 = Vector3.ZERO
var _shake_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_shake_rng.randomize()
	_current_yaw = deg_to_rad(base_yaw_degrees)
	_target_yaw = _current_yaw
	_current_distance = clampf(default_zoom_distance, min_zoom_distance, max_zoom_distance)
	_target_distance = _current_distance


func _ready() -> void:
	_ensure_rig()
	_target_yaw = _compute_yaw_for_steps(_yaw_steps)
	_current_yaw = _target_yaw
	_target_distance = clampf(_target_distance, min_zoom_distance, max_zoom_distance)
	_current_distance = _target_distance
	if _has_bounds:
		_target_focus = _clamp_focus(_target_focus)
	_current_focus = _target_focus
	_apply_camera_settings()
	_apply_rig_transforms()


func _process(delta: float) -> void:
	if _yaw_pivot == null or _pitch_pivot == null or _camera == null:
		return

	var dt: float = maxf(delta, 0.0)
	var focus_weight: float = 1.0 - exp(-focus_smooth_speed * dt)
	var yaw_weight: float = 1.0 - exp(-yaw_smooth_speed * dt)
	var zoom_weight: float = 1.0 - exp(-zoom_smooth_speed * dt)

	if _opening_pan_active:
		_advance_opening_pan(dt)
	_current_focus = _current_focus.lerp(_target_focus, focus_weight)
	if _current_focus.distance_squared_to(_target_focus) < 0.000001:
		_current_focus = _target_focus

	_current_yaw = lerpf(_current_yaw, _target_yaw, yaw_weight)
	if absf(_current_yaw - _target_yaw) < 0.0001:
		_current_yaw = _target_yaw

	_current_distance = lerpf(_current_distance, _target_distance, zoom_weight)
	if absf(_current_distance - _target_distance) < 0.0001:
		_current_distance = _target_distance

	_update_shake(dt)
	_apply_rig_transforms()


func get_camera() -> Camera3D:
	_ensure_rig()
	return _camera


func configure_bounds(width: int, height: int, tile_size: float = 1.0) -> void:
	_board_width = maxi(0, width)
	_board_height = maxi(0, height)
	_tile_size = maxf(0.01, tile_size)

	var max_dim: float = maxf(float(_board_width), float(_board_height))
	max_zoom_distance = clampf(max_dim * 1.18, 26.0, 56.0)
	far_clip = maxf(180.0, max_zoom_distance * 5.5)
	if _camera != null:
		_camera.far = far_clip

	if _board_width > 0 and _board_height > 0:
		var initial_zoom: float = clampf(12.0 + max_dim * 0.125, default_zoom_distance, 18.0)
		_target_distance = clampf(initial_zoom, min_zoom_distance, max_zoom_distance)
		_current_distance = _target_distance
	else:
		_target_distance = clampf(_target_distance, min_zoom_distance, max_zoom_distance)
		_current_distance = clampf(_current_distance, min_zoom_distance, max_zoom_distance)

	if _board_width > 0 and _board_height > 0:
		_has_bounds = true
		_bounds_min_xz = Vector2(
			(tile_origin_offset.x - 0.5) * _tile_size,
			(tile_origin_offset.y - 0.5) * _tile_size
		)
		_bounds_max_xz = Vector2(
			(float(_board_width) + tile_origin_offset.x - 0.5) * _tile_size,
			(float(_board_height) + tile_origin_offset.y - 0.5) * _tile_size
		)
		if not _has_explicit_focus:
			var center_xz: Vector2 = (_bounds_min_xz + _bounds_max_xz) * 0.5
			_target_focus = Vector3(center_xz.x, _target_focus.y, center_xz.y)
			_current_focus = _target_focus
		else:
			_target_focus = _clamp_focus(_target_focus)
			_current_focus = _clamp_focus(_current_focus)
	else:
		_has_bounds = false
		_bounds_min_xz = Vector2.ZERO
		_bounds_max_xz = Vector2.ZERO

	_apply_rig_transforms()


func rotate_left() -> void:
	_yaw_steps -= 1
	_yaw_quarter = posmod(_yaw_steps, QUARTER_COUNT)
	_target_yaw = _compute_yaw_for_steps(_yaw_steps)
	yaw_quarter_changed.emit(_yaw_quarter)


func rotate_right() -> void:
	_yaw_steps += 1
	_yaw_quarter = posmod(_yaw_steps, QUARTER_COUNT)
	_target_yaw = _compute_yaw_for_steps(_yaw_steps)
	yaw_quarter_changed.emit(_yaw_quarter)


func set_yaw_quarter(quarter: int, immediate: bool = false) -> void:
	var target_q: int = posmod(quarter, QUARTER_COUNT)
	var delta_q: int = target_q - _yaw_quarter
	if delta_q > 2:
		delta_q -= QUARTER_COUNT
	elif delta_q < -2:
		delta_q += QUARTER_COUNT

	_yaw_steps += delta_q
	_yaw_quarter = target_q
	_target_yaw = _compute_yaw_for_steps(_yaw_steps)
	if immediate:
		_current_yaw = _target_yaw
		_apply_rig_transforms()
	yaw_quarter_changed.emit(_yaw_quarter)


func get_yaw_quarter() -> int:
	return _yaw_quarter


func transform_input_dir(dir: Vector2i) -> Vector2i:
	if dir == Vector2i.ZERO:
		return Vector2i.ZERO
	match _yaw_quarter:
		0:
			return Vector2i(dir.x, dir.y)
		1:
			return Vector2i(dir.y, -dir.x)
		2:
			return Vector2i(-dir.x, -dir.y)
		3:
			return Vector2i(-dir.y, dir.x)
		_:
			return Vector2i(dir.x, dir.y)


func focus_tile(tile: Vector2i, immediate: bool = false) -> void:
	var world_pos: Vector3 = tile_to_world(tile, _target_focus.y)
	focus_world_pos(world_pos, immediate)


func focus_world_pos(world_pos: Vector3, immediate: bool = false) -> void:
	_end_opening_pan()
	_has_explicit_focus = true
	_target_focus = _clamp_focus(world_pos)
	if immediate:
		_current_focus = _target_focus
		_apply_rig_transforms()


func get_target_focus() -> Vector3:
	return _target_focus


## Tells the camera how many viewport pixels the HUD covers on each side. The focus point is then
## shown in the middle of the uncovered area. Focus, picking and pan limits stay the same.
func set_view_insets(left: float, top: float, right: float, bottom: float) -> void:
	_view_insets = Vector4(maxf(left, 0.0), maxf(top, 0.0), maxf(right, 0.0), maxf(bottom, 0.0))
	_apply_rig_transforms()


func get_view_insets() -> Vector4:
	return _view_insets


## Shows from_world for a moment, then glides to to_world. Any other focus or pan call ends it.
## Returns false, and goes straight to to_world, when there is no screen or nowhere to pan from.
func start_opening_pan(from_world: Vector3, to_world: Vector3) -> bool:
	if (
		DisplayServer.get_name() == "headless"
		or _clamp_focus(from_world).distance_to(_clamp_focus(to_world)) < _tile_size
	):
		focus_world_pos(to_world, true)
		return false
	_begin_opening_pan(from_world, to_world)
	return true


## Ends the opening pan early and heads for its end point. Returns true if one was running.
func skip_opening_pan() -> bool:
	if not _opening_pan_active:
		return false
	focus_world_pos(_opening_pan_to, false)
	return true


func is_opening_pan_active() -> bool:
	return _opening_pan_active


func pan_by_screen_delta(delta: Vector2) -> void:
	if delta == Vector2.ZERO:
		return
	_end_opening_pan()

	var world_per_pixel: float = _get_world_per_pixel() * pan_sensitivity

	var pitch_sin: float = maxf(sin(deg_to_rad(pitch_degrees)), MIN_PITCH_SIN)
	var cos_y: float = cos(_current_yaw)
	var sin_y: float = sin(_current_yaw)

	var right_xz: Vector3 = Vector3(cos_y, 0.0, -sin_y)
	var forward_xz: Vector3 = Vector3(-sin_y, 0.0, -cos_y)

	var move_world: Vector3 = (
		-right_xz * (delta.x * world_per_pixel)
		+ forward_xz * ((delta.y * world_per_pixel) / pitch_sin)
	)
	_has_explicit_focus = true
	_target_focus = _clamp_focus(_target_focus + move_world)


func zoom_in() -> void:
	var step: float = clampf(_target_distance * 0.16, zoom_step, 6.0)
	set_zoom_distance(_target_distance - step)


func zoom_out() -> void:
	var step: float = clampf(_target_distance * 0.16, zoom_step, 6.0)
	set_zoom_distance(_target_distance + step)


func set_zoom_distance(dist: float) -> void:
	var clamped: float = clampf(dist, min_zoom_distance, max_zoom_distance)
	if not is_equal_approx(_target_distance, clamped):
		_target_distance = clamped
		zoom_changed.emit(_target_distance)


func get_zoom_distance() -> float:
	return _target_distance


func screen_to_tile(screen_pos: Vector2, plane_y: float = 0.5) -> Vector2i:
	if _camera == null or not _camera.is_inside_tree():
		return INVALID_TILE
	if _camera.get_viewport() == null:
		return INVALID_TILE
	if not _has_bounds or _tile_size <= 0.0:
		return INVALID_TILE

	var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
	if absf(ray_dir.y) < RAY_EPSILON:
		return INVALID_TILE

	var t: float = (plane_y - ray_origin.y) / ray_dir.y
	if t < 0.0:
		return INVALID_TILE

	var hit_pos: Vector3 = ray_origin + ray_dir * t
	var tile: Vector2i = world_to_tile(hit_pos)
	if not is_tile_in_bounds(tile):
		return INVALID_TILE
	return tile


func tile_to_world(tile: Vector2i, y: float = 0.0) -> Vector3:
	return Vector3(
		(float(tile.x) + tile_origin_offset.x) * _tile_size,
		y,
		(float(tile.y) + tile_origin_offset.y) * _tile_size
	)


func world_to_tile(world_pos: Vector3) -> Vector2i:
	if _tile_size <= 0.0:
		return INVALID_TILE
	var gx: float = (world_pos.x / _tile_size) - tile_origin_offset.x + 0.5
	var gz: float = (world_pos.z / _tile_size) - tile_origin_offset.y + 0.5
	return Vector2i(floori(gx), floori(gz))


func is_tile_in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.x < _board_width and tile.y >= 0 and tile.y < _board_height


func trigger_shake(intensity: float = 0.14, duration: float = 0.22) -> void:
	var safe_intensity: float = maxf(intensity, 0.0)
	var safe_duration: float = maxf(duration, 0.0)
	if safe_intensity <= 0.0 or safe_duration <= 0.0:
		return

	_shake_intensity = maxf(_shake_intensity, safe_intensity)
	_shake_duration = maxf(_shake_duration, safe_duration)
	_shake_time_remaining = maxf(_shake_time_remaining, safe_duration)
	_shake_phase_x = _shake_rng.randf_range(0.0, TAU)
	_shake_phase_y = _shake_rng.randf_range(0.0, TAU)


func _ensure_rig() -> void:
	if _yaw_pivot == null:
		_yaw_pivot = Node3D.new()
		_yaw_pivot.name = "YawPivot"
		add_child(_yaw_pivot)

	if _pitch_pivot == null:
		_pitch_pivot = Node3D.new()
		_pitch_pivot.name = "PitchPivot"
		_yaw_pivot.add_child(_pitch_pivot)

	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.current = true
		_pitch_pivot.add_child(_camera)
		_apply_camera_settings()


func _apply_camera_settings() -> void:
	if _camera == null:
		return
	_camera.fov = fov_degrees
	_camera.near = near_clip
	_camera.far = far_clip


## World units covered by one viewport pixel at the focus point.
func _get_world_per_pixel() -> float:
	var viewport_height: float = 720.0
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var visible_rect: Rect2 = vp.get_visible_rect()
			if visible_rect.size.y > 0.0:
				viewport_height = visible_rect.size.y
	var half_fov_rad: float = deg_to_rad(fov_degrees) * 0.5
	return (2.0 * _current_distance * tan(half_fov_rad)) / maxf(viewport_height, 1.0)


func _begin_opening_pan(from_world: Vector3, to_world: Vector3) -> void:
	focus_world_pos(from_world, true)
	_opening_pan_from = _target_focus
	_opening_pan_to = _clamp_focus(to_world)
	_opening_pan_elapsed = 0.0
	_opening_pan_active = true


func _advance_opening_pan(delta: float) -> void:
	_opening_pan_elapsed += delta
	var progress: float = clampf((_opening_pan_elapsed - OPENING_PAN_HOLD) / OPENING_PAN_TRAVEL, 0.0, 1.0)
	_target_focus = _opening_pan_from.lerp(_opening_pan_to, smoothstep(0.0, 1.0, progress))
	_current_focus = _target_focus
	if progress >= 1.0:
		_end_opening_pan()


func _end_opening_pan() -> void:
	if _opening_pan_active:
		_opening_pan_active = false
		opening_pan_finished.emit()


func _apply_rig_transforms() -> void:
	position = _current_focus
	if _yaw_pivot != null:
		_yaw_pivot.rotation = Vector3(0.0, _current_yaw, 0.0)
	if _pitch_pivot != null:
		_pitch_pivot.rotation = Vector3(deg_to_rad(-pitch_degrees), 0.0, 0.0)
	if _camera != null:
		var half_pixel: float = _get_world_per_pixel() * 0.5
		_camera.position = Vector3(
			_shake_offset.x + (_view_insets.z - _view_insets.x) * half_pixel,
			_shake_offset.y + (_view_insets.y - _view_insets.w) * half_pixel,
			_current_distance
		)


func _compute_yaw_for_steps(steps: int) -> float:
	return deg_to_rad(base_yaw_degrees) + float(steps) * HALF_PI


func _clamp_focus(world_pos: Vector3) -> Vector3:
	if not _has_bounds:
		return world_pos
	return Vector3(
		clampf(world_pos.x, _bounds_min_xz.x, _bounds_max_xz.x),
		world_pos.y,
		clampf(world_pos.z, _bounds_min_xz.y, _bounds_max_xz.y)
	)


func _update_shake(delta: float) -> void:
	if _shake_time_remaining <= 0.0:
		_shake_offset = Vector3.ZERO
		_shake_intensity = 0.0
		_shake_duration = 0.0
		_shake_elapsed = 0.0
		return

	_shake_time_remaining = maxf(_shake_time_remaining - delta, 0.0)
	_shake_elapsed += delta
	if _shake_time_remaining <= 0.0 or _shake_duration <= 0.0:
		_shake_offset = Vector3.ZERO
		_shake_intensity = 0.0
		_shake_duration = 0.0
		_shake_elapsed = 0.0
		return

	var progress_left: float = clampf(_shake_time_remaining / _shake_duration, 0.0, 1.0)
	var envelope: float = progress_left * progress_left
	var amplitude: float = _shake_intensity * envelope
	var ox: float = sin(_shake_elapsed * shake_frequency + _shake_phase_x) * amplitude
	var oy: float = cos(_shake_elapsed * shake_frequency * 1.17 + _shake_phase_y) * amplitude * 0.8
	_shake_offset = Vector3(ox, oy, 0.0)
