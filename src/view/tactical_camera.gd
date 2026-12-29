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
## Distance in tiles from which on a glide has its longest time, and both ends of that time.
const GLIDE_LONG_WAY: float = 9.0
const GLIDE_MIN_TIME: float = 0.26
const GLIDE_MAX_TIME: float = 0.52
## Air that something shown keeps to the edges of the free part of the screen, in viewport
## pixels: left, top, right, bottom. Messages pass by at the top.
const VIEW_MARGIN: Vector4 = Vector4(36.0, 92.0, 36.0, 28.0)
## A camera that has to move goes this much further, so that the next move is not needed at once.
const VIEW_MARGIN_AFTER_MOVE: float = 44.0
## From a unit's feet to the upper edge of its health bar, and the air it needs on the screen.
const FRAMING_UNIT_HEIGHT: float = 1.35
const FRAMING_MARGIN: float = 20.0
## The unit's base reaches this far below the middle of its tile, in units of the interface.
const FRAMING_BASE_DEPTH: float = 20.0
## The opening view may go this many steps further away than usual.
const FRAMING_ZOOM_STEPS: int = 5
const FRAMING_ZOOM_STEP: float = 0.06
## One of the player's own units counts more than any number of others.
const FRAMING_WANTED_WEIGHT: float = 100.0
const FRAMING_STEP_COST: float = 0.7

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

var _glide_active: bool = false
var _glide_elapsed: float = 0.0
var _glide_duration: float = 0.0
var _glide_from: Vector3 = Vector3.ZERO
## Focus movement per second when the glide began, so that a new goal causes no jerk.
var _glide_start_velocity: Vector3 = Vector3.ZERO
var _focus_velocity: Vector3 = Vector3.ZERO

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

	var focus_before: Vector3 = _current_focus
	if _opening_pan_active:
		_advance_opening_pan(dt)
	if _glide_active:
		_advance_glide(dt)
	else:
		_current_focus = _current_focus.lerp(_target_focus, focus_weight)
	if _current_focus.distance_squared_to(_target_focus) < 0.000001:
		_current_focus = _target_focus
	if dt > 0.0:
		_focus_velocity = (_current_focus - focus_before) / dt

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
	_glide_active = false
	_has_explicit_focus = true
	_target_focus = _clamp_focus(world_pos)
	if immediate:
		_current_focus = _target_focus
		_focus_velocity = Vector3.ZERO
		_apply_rig_transforms()


func get_target_focus() -> Vector3:
	return _target_focus


## Moves the focus to world_pos in one move of the given length that starts and ends softly.
## Any other focus or pan call takes over from it.
func glide_to(world_pos: Vector3, duration: float) -> void:
	focus_world_pos(world_pos, false)
	var way: float = _current_focus.distance_to(_target_focus)
	if way < 0.001 or duration <= 0.0:
		_current_focus = _target_focus
		_apply_rig_transforms()
		return
	_glide_from = _current_focus
	_glide_elapsed = 0.0
	_glide_duration = duration
	# More than this would overshoot the goal.
	_glide_start_velocity = _focus_velocity.limit_length(3.0 * way / duration)
	_glide_active = true


## Seconds until the camera stands still again after glide_to() or show_points().
func get_glide_time_left() -> float:
	return maxf(0.0, _glide_duration - _glide_elapsed) if _glide_active else 0.0


## How long a glide of this length should take.
static func glide_time_for(way: float) -> float:
	return lerpf(GLIDE_MIN_TIME, GLIDE_MAX_TIME, clampf(way / GLIDE_LONG_WAY, 0.0, 1.0))


## True when every point will be comfortably inside the part of the screen the HUD leaves free,
## once the camera stands still.
func are_points_in_view(points: Array[Vector3]) -> bool:
	return _get_view_correction(points, _target_focus, 0.0) == Vector2.ZERO


## True when all points fit into the free part of the screen together.
func can_show_together(points: Array[Vector3]) -> bool:
	var free_area: Rect2 = _get_comfort_rect(0.0)
	var shown: Rect2 = _get_screen_bounds(points, _target_focus)
	return shown.size.x <= free_area.size.x and shown.size.y <= free_area.size.y


## Brings all points comfortably into view with one glide, no further than needed. Returns the
## seconds it takes: 0 if they are in view already and the camera stays where it is.
func show_points(points: Array[Vector3], speed_scale: float = 1.0) -> float:
	if points.is_empty() or are_points_in_view(points):
		return get_glide_time_left()
	var goal: Vector3 = _target_focus
	# Points further back shift less on the screen than near ones, hence several rounds.
	for _round: int in range(6):
		var correction: Vector2 = _get_view_correction(points, goal, VIEW_MARGIN_AFTER_MOVE)
		if correction.length_squared() < 0.25:
			break
		goal = _clamp_focus(goal + _screen_to_board_shift(correction, _target_distance))
	var way: float = _current_focus.distance_to(goal)
	if way < 0.02:
		return get_glide_time_left()
	var duration: float = glide_time_for(way / _tile_size) / maxf(speed_scale, 0.01)
	glide_to(goal, duration)
	return duration


## Tells the camera how many viewport pixels the HUD covers on each side. The focus point is then
## shown in the middle of the uncovered area. Focus, picking and pan limits stay the same.
func set_view_insets(left: float, top: float, right: float, bottom: float) -> void:
	_view_insets = Vector4(maxf(left, 0.0), maxf(top, 0.0), maxf(right, 0.0), maxf(bottom, 0.0))
	_apply_rig_transforms()


func get_view_insets() -> Vector4:
	return _view_insets


## Looks for the view that shows as many units as possible beside
## the HUD. wanted holds the feet of the units that matter most, others those of the rest; a
## unit counts from its feet to its health bar. covered are the HUD's panels in viewport units.
## Goes further away than now only for the sake of more units. Returns the focus in xyz and the
## distance in w.
func find_framing(
	wanted: Array[Vector3], others: Array[Vector3], covered: Array[Rect2], view_size: Vector2
) -> Vector4:
	var nearest: float = _target_distance
	var best: Vector4 = Vector4(_target_focus.x, _target_focus.y, _target_focus.z, nearest)
	if not _has_bounds or wanted.is_empty() or view_size.x <= 0.0 or view_size.y <= 0.0:
		return best
	var to_view: Basis = (
		Basis(Vector3.UP, _target_yaw) * Basis(Vector3.RIGHT, deg_to_rad(-pitch_degrees))
	).inverse()
	var points: PackedVector3Array = PackedVector3Array()
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for foot: Vector3 in wanted + others:
		points.append(to_view * foot)
		low = low.min(Vector2(foot.x, foot.z))
		high = high.max(Vector2(foot.x, foot.z))
	var head: Vector3 = to_view * (Vector3.UP * FRAMING_UNIT_HEIGHT)
	var middle: Vector3 = Vector3.ZERO
	for i: int in range(wanted.size()):
		middle += points[i] / float(wanted.size())
	low = low.max(_bounds_min_xz)
	high = high.min(_bounds_max_xz)

	var free: Rect2 = Rect2(
		Vector2(_view_insets.x, _view_insets.y),
		view_size - Vector2(_view_insets.x + _view_insets.z, _view_insets.y + _view_insets.w)
	)
	var best_score: float = -INF
	for step: int in range(FRAMING_ZOOM_STEPS + 1):
		var distance: float = minf(
			nearest * (1.0 + FRAMING_ZOOM_STEP * float(step)), maxf(nearest, max_zoom_distance)
		)
		var x: float = low.x
		while x <= high.x + 0.01:
			var z: float = low.y
			while z <= high.y + 0.01:
				var focus: Vector3 = Vector3(x, _target_focus.y, z)
				var score: float = _score_framing(
					to_view * focus, distance, points, wanted.size(), head, covered, view_size
				)
				score -= FRAMING_STEP_COST * float(step)
				# Between equal views: the squad in the middle of the free area.
				var squad: Vector2 = _project_view_point(middle - to_view * focus, distance, view_size)
				score -= clampf(squad.distance_to(free.get_center()) / view_size.y, 0.0, 0.9)
				if score > best_score:
					best_score = score
					best = Vector4(focus.x, focus.y, focus.z, distance)
				z += _tile_size
			x += _tile_size
	return best


func _score_framing(
	focus: Vector3, distance: float, points: PackedVector3Array, wanted_count: int,
	head: Vector3, covered: Array[Rect2], view_size: Vector2
) -> float:
	var score: float = 0.0
	var inside: Rect2 = Rect2(Vector2.ZERO, view_size).grow(-FRAMING_MARGIN)
	for i: int in range(points.size()):
		var feet: Vector2 = _project_view_point(points[i] - focus, distance, view_size)
		var top: Vector2 = _project_view_point(points[i] + head - focus, distance, view_size)
		if not inside.has_point(feet) or not inside.has_point(top):
			continue
		var body: Rect2 = Rect2(top, Vector2.ZERO).expand(feet).grow_individual(
			FRAMING_MARGIN, 0.0, FRAMING_MARGIN, FRAMING_BASE_DEPTH
		)
		var is_free: bool = true
		for panel: Rect2 in covered:
			if panel.intersects(body, true):
				is_free = false
				break
		if is_free:
			score += FRAMING_WANTED_WEIGHT if i < wanted_count else 1.0
	return score


## Where a point is drawn whose place is given from the focus, in the camera's directions.
func _project_view_point(offset: Vector3, distance: float, view_size: Vector2) -> Vector2:
	var scale_at_focus: float = view_size.y * 0.5 / tan(deg_to_rad(fov_degrees) * 0.5)
	var half_unit: float = distance / scale_at_focus * 0.5
	var from_camera: Vector3 = offset - Vector3(
		(_view_insets.z - _view_insets.x) * half_unit, (_view_insets.y - _view_insets.w) * half_unit, distance
	)
	var depth: float = maxf(-from_camera.z, near_clip)
	return view_size * 0.5 + Vector2(from_camera.x, -from_camera.y) * (scale_at_focus / depth)


## Moves to a view from find_framing().
func apply_framing(framing: Vector4, immediate: bool = false) -> void:
	set_zoom_distance(framing.w)
	if immediate:
		_current_distance = _target_distance
	focus_world_pos(Vector3(framing.x, framing.y, framing.z), immediate)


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
	_glide_active = false

	var move_world: Vector3 = _screen_to_board_shift(-delta * pan_sensitivity, _current_distance)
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


## World units covered by one viewport pixel at the focus point, seen from this distance or, if
## none is given, from the present one.
func _get_world_per_pixel(distance: float = 0.0) -> float:
	var half_fov_rad: float = deg_to_rad(fov_degrees) * 0.5
	return (2.0 * (distance if distance > 0.0 else _current_distance) * tan(half_fov_rad)) / maxf(_get_view_size().y, 1.0)


## Movement of the focus on the board that moves the view by this many viewport pixels.
func _screen_to_board_shift(pixels: Vector2, distance: float) -> Vector3:
	var world_per_pixel: float = _get_world_per_pixel(distance)
	var pitch_sin: float = maxf(sin(deg_to_rad(pitch_degrees)), MIN_PITCH_SIN)
	var cos_y: float = cos(_current_yaw)
	var sin_y: float = sin(_current_yaw)
	var right_xz: Vector3 = Vector3(cos_y, 0.0, -sin_y)
	var forward_xz: Vector3 = Vector3(-sin_y, 0.0, -cos_y)
	return (
		right_xz * (pixels.x * world_per_pixel)
		- forward_xz * ((pixels.y * world_per_pixel) / pitch_sin)
	)


func _get_view_size() -> Vector2:
	if is_inside_tree() and get_viewport() != null:
		var view: Vector2 = get_viewport().get_visible_rect().size
		if view.x > 0.0 and view.y > 0.0:
			return view
	return Vector2(1280.0, 720.0)


## The free part of the screen without its margins.
func _get_comfort_rect(extra_margin: float) -> Rect2:
	var view: Vector2 = _get_view_size()
	var from: Vector2 = Vector2(_view_insets.x + VIEW_MARGIN.x, _view_insets.y + VIEW_MARGIN.y)
	var to: Vector2 = view - Vector2(_view_insets.z + VIEW_MARGIN.z, _view_insets.w + VIEW_MARGIN.w)
	var free_area: Rect2 = Rect2(from, (to - from).maxf(1.0))
	var shrink: Vector2 = Vector2.ONE * extra_margin
	shrink = shrink.min(free_area.size * 0.25)
	return Rect2(free_area.position + shrink, free_area.size - shrink * 2.0)


## Where the points are on the screen when the camera stands still over this focus.
func _get_screen_bounds(points: Array[Vector3], focus: Vector3) -> Rect2:
	var view: Vector2 = _get_view_size()
	var to_view: Basis = (
		Basis(Vector3.UP, _target_yaw) * Basis(Vector3.RIGHT, deg_to_rad(-pitch_degrees))
	).inverse()
	var half_pixel: float = _get_world_per_pixel(_target_distance) * 0.5
	var eye: Vector3 = Vector3(
		(_view_insets.z - _view_insets.x) * half_pixel,
		(_view_insets.y - _view_insets.w) * half_pixel,
		_target_distance
	)
	var pixels_per_unit: float = view.y * 0.5 / tan(deg_to_rad(fov_degrees) * 0.5)
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for point: Vector3 in points:
		var seen: Vector3 = to_view * (point - focus) - eye
		var spot: Vector2 = (
			view * 0.5 + Vector2(seen.x, -seen.y) * pixels_per_unit / maxf(-seen.z, near_clip)
		)
		low = low.min(spot)
		high = high.max(spot)
	return Rect2(low, high - low)


## Pixels by which the view has to move until all points are inside the free part, or until they
## are in its middle where there is not enough room for them.
func _get_view_correction(points: Array[Vector3], focus: Vector3, extra_margin: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var free_area: Rect2 = _get_comfort_rect(extra_margin)
	var shown: Rect2 = _get_screen_bounds(points, focus)
	var correction: Vector2 = Vector2.ZERO
	for axis: int in [Vector2.AXIS_X, Vector2.AXIS_Y] as Array[int]:
		if shown.size[axis] > free_area.size[axis]:
			correction[axis] = shown.get_center()[axis] - free_area.get_center()[axis]
		elif shown.position[axis] < free_area.position[axis]:
			correction[axis] = shown.position[axis] - free_area.position[axis]
		elif shown.end[axis] > free_area.end[axis]:
			correction[axis] = shown.end[axis] - free_area.end[axis]
	return correction


## Follows a curve that keeps the speed the focus had and comes to rest at the goal.
func _advance_glide(delta: float) -> void:
	_glide_elapsed += delta
	var t: float = clampf(_glide_elapsed / _glide_duration, 0.0, 1.0)
	var t2: float = t * t
	var t3: float = t2 * t
	_current_focus = (
		_glide_from * (2.0 * t3 - 3.0 * t2 + 1.0)
		+ _glide_start_velocity * _glide_duration * (t3 - 2.0 * t2 + t)
		+ _target_focus * (3.0 * t2 - 2.0 * t3)
	)
	if t >= 1.0:
		_glide_active = false
		_current_focus = _target_focus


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
