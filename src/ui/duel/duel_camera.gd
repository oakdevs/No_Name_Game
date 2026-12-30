class_name DuelCamera
extends Camera3D
## Camera of the duel. It always looks from the same side of the fight, so left stays left. Shots are
## orbits around a point; the camera glides between them on springs, or cuts for a critical.
##
## A shot says how close the camera would like to be. The points given with it (bodies and weapons, now and
## in the moments to come) decide how close it may be: they all fit inside a free border and above the unit
## cards, for any size of fighter or weapon.

## Free border at the top and the sides, as a share of the picture. The second one is never given up.
const BORDER: float = 0.055
const LAST_BORDER: float = 0.05
## Free space above the unit cards, as a share of the picture height.
const CARD_GAP: float = 0.028
const USUAL_FLOOR: float = 0.78

## Where the unit cards begin, from the top of the picture (0 to 1).
var floor_line: float = USUAL_FLOOR

var _shot: Dictionary = {"azimuth": 0.0, "elevation": 8.0, "distance": 4.3, "target": Vector3(0, 0.5, 0), "fov": 28.0}
## Angles and lens now, on their way to the shot's.
var _now: Dictionary = {}
var _vel: Dictionary = {}
var _eye: Vector3 = Vector3.ZERO
var _eye_vel: Vector3 = Vector3.ZERO
## Room the shot's points leave: see _widen.
var _room: PackedFloat32Array = PackedFloat32Array()
var _tightness: float = 9.0
# Critical show: reserve the strip only in the live fit. Never accumulate it in the next shot.
var strip: float = 0.0
var punch: Vector2 = Vector2.ZERO
var punch_limit: float = 0.0
## Share of the way to the closest live fit to travel this frame, and the wound to aim at.
var rush: float = 0.0
var aim: Vector3 = Vector3.ZERO
var _kicked_eye: Vector3 = Vector3.ZERO
var _shake: float = 0.0
var _shake_time: float = 0.0
var _clock: float = 0.0


func cut_to(shot: Dictionary, points: PackedVector3Array = PackedVector3Array()) -> void:
	glide_to(shot, points)
	_now = {"azimuth": _shot["azimuth"], "elevation": _shot["elevation"], "fov": _shot["fov"]}
	_vel.clear()
	_eye_vel = Vector3.ZERO
	_eye = _fitted_eye()
	_place()


## Where the camera would stand for a shot. Only for planning: cut_to() has to follow.
func eye_of(shot: Dictionary, points: PackedVector3Array) -> Vector3:
	cut_to(shot, points)
	return _eye


## tightness: higher arrives sooner (about 3 / tightness seconds). `points` have to stay in the picture.
func glide_to(shot: Dictionary, points: PackedVector3Array = PackedVector3Array(), tightness: float = 9.0) -> void:
	_shot.merge(shot, true)
	_tightness = tightness
	_room = _empty_room()
	include(points)


## More points this shot has to show.
func include(points: PackedVector3Array) -> void:
	_widen(_room, points, _shot, BORDER)


## Critical show: lose the velocity of the approach at contact. Let the live fit
## follow the recoil before the spring carries the frame back to the wide shot.
func settle(live: PackedVector3Array) -> void:
	_eye_vel = Vector3.ZERO
	_vel.clear()
	var shot: Dictionary = _now.duplicate()
	var distance: float = _eye.z / maxf(0.5, basis.z.z)
	shot["distance"] = distance
	shot["target"] = _eye - basis.z * distance + Vector3.UP * 0.028 * distance
	glide_to(shot, live, 3.8)


## Losing a cut or skipping a blow must also release the displaced camera.
func rest() -> void:
	_shake = 0.0
	punch_limit = 0.0
	_kicked_eye = Vector3.ZERO
	_place()


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)
	_shake_time = 0.0


## `live` is what must not leave the picture right now, however fast it moves.
func advance(delta: float, live: PackedVector3Array = PackedVector3Array()) -> void:
	if _now.is_empty():
		cut_to({})
	_clock += delta
	for k: String in _now:
		# Critically damped spring, stable at any frame time.
		var gap: float = float(_now[k]) - float(_shot[k])
		var vel: float = float(_vel.get(k, 0.0))
		var tmp: float = (vel + gap * _tightness) * delta
		_vel[k] = (vel - tmp * _tightness) * exp(-_tightness * delta)
		_now[k] = float(_shot[k]) + (gap + tmp) * exp(-_tightness * delta)
	var goal: Vector3 = _fitted_eye()
	var off: Vector3 = _eye - goal
	var step: Vector3 = (_eye_vel + off * _tightness) * delta
	_eye_vel = (_eye_vel - step * _tightness) * exp(-_tightness * delta)
	_eye = goal + (off + step) * exp(-_tightness * delta)
	if not live.is_empty():
		var room: PackedFloat32Array = _empty_room()
		_widen(room, live, _now, LAST_BORDER)
		if rush > 0.0:
			# The weapons may move a long way across the stage during a wind-up. From the
			# last step on, fit their present reach alone, keeping the wound near centre.
			var close: Vector3 = _step_back(aim + _axes(_now).z * 1.5, room, _now, LAST_BORDER)
			_eye = _eye.lerp(close, rush)
			_eye_vel *= 1.0 - rush
		_eye = _step_back(_eye, room, _now, LAST_BORDER)
		if punch != Vector2.ZERO:
			# Allow the kick to take a small step back too. The frame stays locked to
			# the held pose, with only this one displacement winding down to zero.
			var axes: Basis = _axes(_now)
			var shift: Vector3 = axes.x * punch.x + axes.y * punch.y + axes.z * punch.length() * 1.6
			_kicked_eye = _step_back(_eye + shift, room, _now, LAST_BORDER)
			# A thrust must stay pinned to the armour even when the rider fills the shot.
			if punch_limit > 0.0:
				var held: Vector2 = picture_from({"shot": _now, "eye": _eye}, aim)
				var kicked: Vector2 = picture_from({"shot": _now, "eye": _kicked_eye}, aim)
				var travel: float = held.distance_to(kicked)
				if travel > punch_limit:
					_kicked_eye = _eye.lerp(_kicked_eye, punch_limit / travel)
	_shake_time += delta
	_shake = _shake * exp(-9.0 * delta)
	_place()


## Where a point is in the picture: 0,0 is the top left corner and 1,1 the bottom right one.
## `settled`: when the camera has come to the end of its present way.
func picture_position(point: Vector3, settled: bool = false) -> Vector2:
	if settled:
		return picture_from(view(true), point)
	return picture_from({"shot": _now, "eye": _kicked_eye if punch != Vector2.ZERO else _eye}, point)


## The view of this moment, or the one at the end of the present way.
func view(settled: bool = false) -> Dictionary:
	return {"shot": _shot, "eye": _fitted_eye()} if settled else {"shot": _now.duplicate(), "eye": _kicked_eye if punch != Vector2.ZERO else _eye}


## Everything that moves the camera, to try out what is coming and then go back with recall().
func remember() -> Dictionary:
	return {
		"shot": _shot.duplicate(), "now": _now.duplicate(), "vel": _vel.duplicate(), "eye": _eye, "eye_vel": _eye_vel, "room": _room.duplicate(),
		"tightness": _tightness, "clock": _clock, "shake": _shake, "shake_time": _shake_time,
	}


func recall(state: Dictionary) -> void:
	_shot = state["shot"]
	_now = state["now"]
	_vel = state["vel"]
	_eye = state["eye"]
	_eye_vel = state["eye_vel"]
	_room = state["room"]
	_tightness = state["tightness"]
	_clock = state["clock"]
	_shake = state["shake"]
	_shake_time = state["shake_time"]
	_place()


## Where a point is in the picture of a view: {"shot", "eye"}.
func picture_from(from: Dictionary, point: Vector3) -> Vector2:
	var view: Dictionary = from["shot"]
	var axes: Basis = _axes(view)
	var d: Vector3 = point - (from["eye"] as Vector3)
	var slope: Vector2 = _slopes(view)
	var depth: float = maxf(-d.dot(axes.z), 0.01)
	return Vector2(0.5 + 0.5 * d.dot(axes.x) / (depth * slope.x), 0.5 - 0.5 * d.dot(axes.y) / (depth * slope.y))


## The same for many points at once, in a picture of `size`.
func all_from(from: Dictionary, points: PackedVector3Array, size: Vector2) -> PackedVector2Array:
	var view: Dictionary = from["shot"]
	var axes: Basis = _axes(view)
	var eye: Vector3 = from["eye"]
	var slope: Vector2 = _slopes(view)
	var out: PackedVector2Array = PackedVector2Array()
	for q: Vector3 in points:
		var d: Vector3 = q - eye
		var depth: float = maxf(-d.dot(axes.z), 0.01)
		out.append(Vector2(0.5 + 0.5 * d.dot(axes.x) / (depth * slope.x), 0.5 - 0.5 * d.dot(axes.y) / (depth * slope.y)) * size)
	return out


# ---------------------------------------------------------------------------
# Fitting. In the camera's own axes a point (x right, y up, d ahead) is inside the picture of an eye at
# (X, Y, D) when |x - X| <= slope * (d - D), and likewise for y. Those are linear, so for any number of
# points four extremes are enough to know the closest eye that still sees all of them.
# ---------------------------------------------------------------------------

static func _axes(shot: Dictionary) -> Basis:
	var az: float = deg_to_rad(float(shot["azimuth"]))
	var el: float = deg_to_rad(float(shot["elevation"]))
	var back: Vector3 = Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
	var right: Vector3 = Vector3(cos(az), 0.0, -sin(az))
	return Basis(right, back.cross(right), back)


## Tangent of half the picture's width and height.
func _slopes(shot: Dictionary) -> Vector2:
	var view: Vector2 = Vector2(16.0, 9.0)
	if is_inside_tree():
		view = Vector2(get_viewport().size)
	var up: float = tan(deg_to_rad(float(shot["fov"]) * 0.5))
	return Vector2(up * view.x / maxf(view.y, 1.0), up)


## Slopes of the usable part: sideways, above and below the middle.
func _usable(shot: Dictionary, border: float) -> Vector3:
	var slope: Vector2 = _slopes(shot)
	return Vector3(slope.x * (1.0 - 2.0 * border), slope.y * (1.0 - 2.0 * (maxf(strip, border) if border == LAST_BORDER else border)), slope.y * (2.0 * (floor_line - CARD_GAP * (border / BORDER)) - 1.0))


static func _empty_room() -> PackedFloat32Array:
	return PackedFloat32Array([INF, -INF, INF, -INF])


func _widen(room: PackedFloat32Array, points: PackedVector3Array, shot: Dictionary, border: float) -> void:
	var axes: Basis = _axes(shot)
	var use: Vector3 = _usable(shot, border)
	# Sheared so that every bound is a plain coordinate.
	var ahead: Vector3 = -axes.z
	var right: Vector3 = axes.x + ahead * use.x
	var left: Vector3 = axes.x - ahead * use.x
	var low: Vector3 = axes.y + ahead * use.z
	var high: Vector3 = axes.y - ahead * use.y
	# Thousands of points come through here in one frame. Plain local numbers take half the time.
	var least_x: float = room[0]
	var most_x: float = room[1]
	var least_y: float = room[2]
	var most_y: float = room[3]
	for q: Vector3 in points:
		var at: float = q.dot(right)
		if at < least_x:
			least_x = at
		at = q.dot(left)
		if at > most_x:
			most_x = at
		at = q.dot(low)
		if at < least_y:
			least_y = at
		at = q.dot(high)
		if at > most_y:
			most_y = at
	room[0] = least_x
	room[1] = most_x
	room[2] = least_y
	room[3] = most_y


## Moves an eye back and sideways just far enough to see everything in `room`.
func _step_back(eye: Vector3, room: PackedFloat32Array, shot: Dictionary, border: float) -> Vector3:
	if room[0] == INF:
		return eye
	var axes: Basis = _axes(shot)
	var use: Vector3 = _usable(shot, border)
	var x: float = eye.dot(axes.x)
	var y: float = eye.dot(axes.y)
	var d: float = -eye.dot(axes.z)
	d = minf(d, minf((room[0] - room[1]) / (2.0 * use.x), (room[2] - room[3]) / (use.y + use.z)))
	x = clampf(x, room[1] + use.x * d, room[0] - use.x * d)
	y = clampf(y, room[3] + use.y * d, room[2] - use.z * d)
	return axes.x * x + axes.y * y - axes.z * d


func _fitted_eye() -> Vector3:
	var axes: Basis = _axes(_shot)
	var distance: float = float(_shot["distance"])
	# Everyone stands a little above the middle; the unit cards cover the bottom of the picture.
	var target: Vector3 = _shot["target"] + Vector3.DOWN * 0.028 * distance
	return _step_back(target + axes.z * distance, _room, _shot, BORDER)


func _place() -> void:
	basis = _axes(_now)
	# A handheld drift too small to notice, so the frame is never dead still.
	position = _eye + Vector3(sin(_clock * 0.7), sin(_clock * 0.9 + 1.0), 0.0) * 0.006
	position.y = maxf(position.y, 0.12)
	fov = float(_now["fov"])
	# Critical show: one impulse in camera space, independent of the cards.
	if DuelCritShow.calm:
		h_offset = 0.0
		v_offset = 0.0
	elif punch != Vector2.ZERO:
		position = _kicked_eye
		h_offset = 0.0
		v_offset = 0.0
	elif _shake > 0.0005:
		h_offset = sin(_shake_time * 62.0) * _shake * 0.6
		v_offset = cos(_shake_time * 71.0) * _shake
	else:
		h_offset = 0.0
		v_offset = 0.0
