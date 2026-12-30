extends RefCounted
## Four kinds of night. A closed mesh can swell into a cloud, bend into a claw or curl all the way
## round into a hoop. All share the plume batch, so the usual draw clears them even on a miss.

enum { HEART, INK, VEIL, STREAM, HOOK, MIST, PEARL, LAMP, FLAME, HOOP, EYE, POOL, FLAKE }
const UP: Vector3 = Vector3.UP
const FRONT: Vector3 = Vector3.BACK
const X: Vector3 = Vector3.RIGHT
const LIMIT: int = 20
const SKIN: Shader = preload("duel_magic_skin.gdshader")


static func setup(m: DuelMagic) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12 if m.spell["form"] == "orb" else 9
	ball.rings = 5
	m._plume_mm = m._many(ball, DuelMagicSprites._material(SKIN, m.spell, 1), LIMIT)


static func _skin(m: DuelMagic, kind: int, at: Vector3, size: Vector3, phase: float = 0.0, turn: Basis = Basis.IDENTITY, strength: float = 1.0, bend: float = 1.0) -> void:
	if size[size.min_axis_index()] < 0.0003 or strength < 0.005 or m._plumes >= LIMIT:
		return
	var i: int = m._plumes
	m._plume_mm.set_instance_transform(i, Transform3D(turn.scaled_local(size), at))
	m._plume_mm.set_instance_custom_data(i, Color(kind, m.clock, phase, bend))
	m._plume_mm.set_instance_color(i, Color(1, 1, 1, strength))
	m._plumes += 1


static func _curl(m: DuelMagic, kind: int, root: Vector3, tip: Vector3, width: float, phase: float, bend: float, strength: float = 1.0) -> void:
	var axis: Vector3 = tip - root
	if axis.length_squared() < 0.00001:
		return
	_skin(m, kind, (root + tip) * 0.5, Vector3(width, axis.length() * 0.5, width), phase, Basis(DuelPose.aim(axis.normalized(), FRONT)), strength, bend)


static func _ring(m: DuelMagic, at: Vector3, r: float, tilt: float, thickness: float) -> void:
	_skin(m, HOOP, at, Vector3.ONE * r, tilt, Basis(X, tilt) * Basis(UP, m.clock * 3.0), 1.0, thickness)


static func _pin(m: DuelMagic, p: Vector3, r: float) -> void:
	_skin(m, HEART, p, Vector3.ONE * r)
	m.glow(p, r * 3.2, 0.76)


static func _eclipse(m: DuelMagic, p: Vector3, r: float) -> void:
	_pin(m, p, 0.35 * r)
	_skin(m, INK, p, Vector3.ONE * r, 0.0, Basis(UP, m.clock * 4.0))
	_skin(m, VEIL, p, Vector3.ONE * r * 1.16, 2.8, Basis(X, -m.clock * 3.0))
	_ring(m, p, r * 1.15, 0.91 + 0.21 * sin(m.clock * 5.0), 0.074)


## Lead the last stretch away from the book, or above the duck. Passing continues from the
## planned endpoint, so apply the same lift on both sides of contact without accumulating it.
static func _bolt(m: DuelMagic) -> Vector3:
	var t: float = smoothstep(0.49, 0.95, m._progress())
	if m._plan.outcome == "miss":
		var past: float = m._since if m._state == DuelMagic.PASSING else 0.0
		var lift: float = 0.033 - 0.23 * smoothstep(0.0, 0.14, past)
		if m.spell["form"] == "wisps":
			lift = 0.083 - 0.22 * smoothstep(0.025, 0.21, past)
		return m.place() + (FRONT * 0.19 + UP * lift) * t
	return m.place() + (FRONT * 0.23 - m.actor.facing() * 0.14) * t


static func orb(m: DuelMagic, delta: float, grown: float) -> void:
	if _gather_or_guard(m):
		return
	var r: float = m._size * grown
	if m._plan.outcome == "miss":
		r *= 1.0 - 0.42 * smoothstep(0.67, 0.96, m._progress())
	var p: Vector3 = _bolt(m)
	if m._state == DuelMagic.FLYING:
		m._at = p
	r *= 1.0 - 0.36 * smoothstep(0.78, 1.0, m._progress())
	var flight: float = smoothstep(0.0, 0.28, m._progress())
	for i: int in range(5):
		var a: float = m.clock * 5.4 + TAU * i / 5.0
		var side: Vector3 = Vector3(cos(a) * (1.0 - flight), sin(a), cos(a) * 0.78)
		var tip: Vector3 = p + (side * (1.86 + flight * 0.24) - m._way() * flight * (5.1 + sin(i * 4.0))) * r
		_curl(m, STREAM, p + side * r * 0.5, tip, r * 0.33, a, 1.26)
	_eclipse(m, p, r)
	if m._plan.crit:
		_ring(m, p, r * 1.55, -0.65, 0.06)
	for i: int in range(6):
		var t: float = fmod(m.clock * 2.1 + i * 0.381, 1.0)
		var a: float = i * 2.4 + t
		var off: Vector3 = Vector3(cos(a), sin(a), sin(a * 2.1)) * r * (3.1 - t * 2.2)
		_skin(m, FLAKE, p + off, Vector3(0.08, 0.19, 0.047) * r * sin(t * PI), a, Basis(FRONT, a + t * 6.0))
	for i: int in range(m._count(21.0 * flight, delta)):
		m.puff(m.SPARK, p + m.anywhere() * r, m._way() * 0.87, 0.009, 0.16, {"long": 3.5})


static func _eye(m: DuelMagic, p: Vector3, r: float, opened: float, squash: float = 1.0) -> void:
	var size: Vector3 = Vector3(1.34 * squash, 0.82 * opened, 0.72) * r
	_skin(m, INK, p, size)
	_skin(m, VEIL, p, size * 1.1, 4.7)
	_skin(m, HEART, p + FRONT * r * 0.55, size * 0.51)
	_skin(m, EYE, p + FRONT * r * 0.53, size * 0.76, 0.0, Basis(UP, 0.19 * sin(m.clock * 7.0)))


static func _pool(m: DuelMagic, p: Vector3, length: float, r: float) -> void:
	_skin(m, POOL, p + UP * 0.028, Vector3(length, 0.035, r), 2.8)
	_skin(m, POOL, p + UP * 0.032, Vector3(length * 0.93, 0.028, r * 0.77), 1.1)


## Bring the light round the outside of the casting sleeve. Keep the hand as the root.
static func _offer(m: DuelMagic, grown: float) -> Vector3:
	var hand: Vector3 = m.actor.focus()
	var chest: Vector3 = m.actor.bone("chest")
	var way: Vector3 = m.actor.facing()
	var far: float = (hand - chest).dot(way)
	var p: Vector3 = hand + way * maxf(0.0, 0.34 - far) + FRONT * maxf(0.0, 0.22 - hand.z)
	p.y = maxf(p.y, chest.y - 0.08)
	p = hand.lerp(p, smoothstep(0.0, 0.33, grown))
	_curl(m, STREAM if m.spell["form"] == "creeping" else FLAME, hand, p, 0.035 * grown, 0.2, 1.7)
	_pin(m, hand, 0.038 * grown)
	m.glow(p, m._size * 2.8, 0.61 * grown)
	return p


static func _skim(m: DuelMagic, t: float) -> Vector3:
	var ground: Vector3 = m._plan.flight[0].origin.lerp(m._plan.flight[1].origin, t)
	var low: float = m._size * (1.12 + 0.065 * sin(m.clock * 16.0))
	var dive: float = smoothstep(0.0, 0.32, t)
	return ground + UP * lerpf(0.69, low, dive) + FRONT * 0.19 * (1.0 - dive)


static func creeping(m: DuelMagic, _delta: float, grown: float) -> void:
	if _gather_or_guard(m):
		return
	var r: float = m._size * grown
	var way: Vector3 = m.actor.facing()
	var foot: Vector3 = m._plan.flight[0].origin
	if m._state == DuelMagic.GATHERING:
		var hand: Vector3 = _offer(m, grown)
		var lean: float = smoothstep(0.75, 1.0, m._since / m._gathers)
		var light: Vector3 = hand.lerp(_skim(m, 0.0), lean)
		_curl(m, STREAM, hand, light, r * 0.22, 1.2, 1.21)
		_pool(m, foot, r * 2.5, r * 1.8)
		_curl(m, STREAM, foot, light, r * 0.33, 0.3, 2.3)
		for i: int in range(4):
			var side: float = 1.0 if i % 2 else -1.0
			var tip: Vector3 = light + (X * side + UP * (1.0 if i < 2 else -1.0)) * r * 1.6
			_curl(m, HOOK, light, tip, r * 0.41, float(i), side * 1.4)
		_eye(m, light, r, smoothstep(0.12, 0.8, grown))
		return
	var t: float = m._progress()
	var ground: Vector3 = m.place()
	var p: Vector3 = _skim(m, t)
	var span: float = ground.distance_to(foot)
	_pool(m, ground.lerp(foot, 0.5), span * 0.5 + r, r * 1.4)
	var fold: float = 0.0
	if m._plan.outcome == "hit":
		var catch: float = smoothstep(0.68, 1.0, t)
		_jaws(m, ground, m._plan.crit, catch, 0.56 * catch)
		p = p.lerp(ground - way * 0.15 + UP * 0.62 + FRONT * 0.24, catch)
	elif m._plan.outcome == "miss":
		fold = smoothstep(0.76, 1.04, t)
		p.y = lerpf(p.y, 0.045, fold)
	m._at = p
	for i: int in range(4):
		var lag: float = maxf(0.0, t - (0.24 + 0.065 * i))
		var tip: Vector3 = _skim(m, lag) + Vector3(0, sin(i * 3.8), cos(i * 2.0)) * r * smoothstep(0.0, 0.22, t)
		_curl(m, STREAM, p, tip, r * 0.37 * (1.0 - fold), float(i), 1.4)
	_eye(m, p, r, 1.0 - fold, 1.0 - 0.56 * fold)


static func _mist(m: DuelMagic, p: Vector3, r: float, seed: float, strength: float) -> void:
	_skin(m, MIST, p, Vector3(1.29, 0.91, 1.0) * r, seed, Basis(UP, seed + m.clock * 2.1), strength)


static func _bubble(m: DuelMagic, p: Vector3, r: float) -> void:
	_skin(m, HEART, p, Vector3.ONE * r * 0.76)
	_skin(m, PEARL, p, Vector3.ONE * r, 1.1, Basis(UP, m.clock * 3.0))


## The pores roll inside the bank. After each breaks a small vortex folds over it.
static func _bank(m: DuelMagic, p: Vector3, r: float, flight: float, rise: float, guard: bool) -> void:
	var way: Vector3 = m.actor.facing()
	var count: int = 5 if guard else 10
	for i: int in range(count):
		var t: float = float(i) / float(count - 1)
		var a: float = i * 2.4 + m.clock * 6.4
		var off: Vector3 = Vector3(cos(a), 0.56 * sin(a), sin(a * 1.2)) * 0.75
		var center: Vector3 = p + (off - way * t * flight * 5.1) * r
		center.y += rise * (1.0 - t)
		_mist(m, center, r * (1.47 - t * 0.73), i * 3.7, (1.0 - t * 0.34) * (0.52 + 0.46 * flight))
	for i: int in range(2 if guard else 3):
		var a: float = i * 2.4 + m.clock * 6.1
		var bubble: Vector3 = p + Vector3(cos(a) * 0.55, sin(a) * 0.53, 0.58) * r - way * flight * r * i
		bubble.y = maxf(bubble.y + rise * (1.0 - 0.31 * i), 0.09)
		var age: float = fmod(0.31 * i + m.clock * 1.84, 1.0)
		var grow: float = smoothstep(0.0, 0.48, age) * (1.0 - smoothstep(0.67, 0.78, age))
		_bubble(m, bubble, r * (0.28 - 0.04 * i) * grow)
		_mist(m, bubble + FRONT * r * 0.53, r * (0.56 + age * 0.36), a, 0.36 + 0.58 * smoothstep(0.63, 0.92, age))
	var fold: Vector3 = p + FRONT * r * 0.92 + UP * rise * 0.63
	_skin(m, MIST, fold, Vector3(1.29, 0.93, 0.72) * r, 3.6, Basis(FRONT, m.clock * 5.4), 0.94, 2.0)


static func fog(m: DuelMagic, _delta: float, grown: float) -> void:
	if _gather_or_guard(m):
		return
	var r: float = m._size * grown
	var t: float = m._progress()
	var p: Vector3 = m.place()
	if m._state != DuelMagic.GATHERING:
		p.y = lerpf(0.85, r * 1.16, smoothstep(0.0, 0.29, t))
	else:
		r *= 0.73
	var rush: float = smoothstep(0.77, 1.0, t) if m._plan.outcome == "hit" else 0.0
	m._at = p + UP * rush * 0.1
	_bank(m, p, r, smoothstep(0.0, 0.43, t), rush * 0.21, false)


static func _lantern(m: DuelMagic, p: Vector3, r: float, seed: float, yaw: float = 0.0) -> void:
	var tilt: Basis = Basis(UP, yaw) * Basis(FRONT, 0.24 * sin(seed + m.clock * 8.0)) * Basis(UP, 0.23 * cos(seed + m.clock * 4.0))
	if yaw == 0.0:
		_pin(m, p, r * 0.73)
	_skin(m, LAMP, p, Vector3(0.9, 1.08, 0.94) * r, seed, tilt)
	_skin(m, VEIL, p, Vector3.ONE * r * 1.19, seed, tilt, 0.53)


static func wisps(m: DuelMagic, delta: float, grown: float) -> void:
	if _gather_or_guard(m):
		return
	var r: float = m._size * grown * 0.58
	var fly: float = smoothstep(0.0, 0.26, m._progress())
	var way: Vector3 = m._way()
	var center: Vector3 = _offer(m, grown) if m._state == DuelMagic.GATHERING else _bolt(m)
	var meet: float = smoothstep(0.59, 1.0, m._progress()) if m._plan.outcome == "hit" else 0.0
	if meet > 0.0:
		center += (_ribs(m._plan.target, m.actor.facing()) - m._plan.struck + m.actor.facing() * 0.14 - FRONT * 0.23) * meet
		r *= 1.0 - 0.54 * meet
	if m._state == DuelMagic.FLYING:
		m._at = center
		var hand: Vector3 = m._plan.flight[0].origin
		center += FRONT * maxf(0.0, 0.22 - hand.z) * (1.0 - smoothstep(0.0, 0.27, m._progress()))
	var span: float = 1.0 - smoothstep(0.72, 1.0, m._progress()) * 0.62
	if m._plan.outcome == "miss":
		span *= 1.0 - smoothstep(0.58, 0.92, m._progress()) * 0.78
	for i: int in range(3):
		var a: float = TAU * i / 3.0 + m.clock * 6.2
		var p: Vector3 = center + Vector3(cos(a) * (1.0 - fly) * 2.0, sin(a) * (2.0 + fly * 1.35), cos(a) * 1.3) * r * span - way * i * fly * r * 1.9
		p = p.lerp(center + UP * (i - 1) * 0.045, meet)
		var tail: Vector3 = p + (UP * (2.7 - fly * 2.2) - way * 8.5 * fly) * r
		if m._state == DuelMagic.PASSING:
			tail.y += smoothstep(0.0, 0.13, m._since) * 0.14 * grown
		_curl(m, FLAME, p, tail, r * 0.8, i * 2.1, 1.19)
		_curl(m, FLAME, p, tail.lerp(p, 0.24) + FRONT * r, r * 0.51, i * 2.1 + PI, 1.7)
		_lantern(m, p, r, a)
		for j: int in range(m._count(22.0 * fly, delta)):
			m.puff(m.SPARK, p, m.anywhere() * 0.6, 0.012, 0.31, {"long": 2.4, "rise": 1.1})


static func _ribs(who: DuelActor, way: Vector3) -> Vector3:
	return who.bone("chest").lerp(who.bone("hips"), 0.22) - way * 0.064 + FRONT * 0.19


static func strike(m: DuelMagic, b: Dictionary) -> void:
	var form: String = m.spell["form"]
	if form == "wisps":
		b["hit"] = _ribs(b["who"], m.actor.facing())
	elif form == "fog":
		b["hit"] = (b["at"] as Vector3) + UP * 0.145 - m.actor.facing() * 0.11 + FRONT * 0.13
	elif form == "orb":
		b["hit"] = (b["hit"] as Vector3) - m.actor.facing() * 0.14 + FRONT * 0.23
	elif form == "creeping" and b["who"] != null:
		b["hit"] = (b["at"] as Vector3) - m.actor.facing() * 0.15 + UP * 0.62 + FRONT * 0.24
	if not m._flashes.is_empty():
		m._flashes.back()["at"] = b["hit"]
		if form == "wisps":
			m._flashes.back()["size"] *= 0.77
	if not m._puffs.is_empty() and m._puffs.back()["shape"] == m.STAR:
		m._puffs.back()["at"] = b["hit"]
		m._puffs.back()["size"] *= 0.05 if form == "fog" else 0.22
	var crit: bool = m._plan.crit and b["who"] != null
	b["crit"] = crit
	b["start"] = m._plan.flight[0].origin
	m._act(m.spell["blow"], b, 0.84 if crit else 0.67)
	if m.spell["blow"] == "collapse":
		for i: int in range(22):
			var off: Vector3 = m.anywhere().normalized() * m.rng.randf_range(0.32, 0.59)
			m.puff(m.SPARK, (b["hit"] as Vector3) + off, -off * 6.5, 0.015, 0.15, {"long": 5.0})
	else:
		m._sparks(b, 23 if crit else 13)


## The far rays go behind the shoulder. Broken crescents fold back into the same pin.
static func collapse(m: DuelMagic, b: Dictionary, u: float, _delta: float) -> void:
	var p: Vector3 = b["hit"]
	var way: Vector3 = b["way"]
	var crit: bool = b["crit"]
	if crit:
		_implode(m, b, p, u)
		return
	var r: float = 0.107
	var left: float = 1.0 - smoothstep(0.0, 0.14, u)
	var pull: float = 1.0 - smoothstep(0.048, 0.34, u)
	if pull <= 0.0:
		return
	for i: int in range(7):
		var a: float = i * TAU / 7.0 + u * 3.5
		var out: Vector3 = -way * cos(a) + UP * sin(a)
		var depth: float = maxf(-cos(a), 0.0)
		var tip: Vector3 = p + (out - FRONT * depth * 1.9) * (0.38 + 0.12 * sin(i * 8.1)) * pull
		_curl(m, STREAM, p - FRONT * depth * 0.46, tip, r * 0.26 * pull, a, 1.45)
	_skin(m, INK, p, Vector3.ONE * r * left)
	_skin(m, VEIL, p, Vector3.ONE * r * left * 1.18, 2.8)
	_pin(m, p + FRONT * r * left, r * 0.46 * pull)
	if u > 0.10 and not b.has("burst"):
		b["burst"] = true
		m._flash(p, 0.53, 0.13)
	for i: int in range(6):
		var a: float = i * 2.4 + u * 2.6
		var off: Vector3 = Vector3(cos(a), sin(a), 0.5 * sin(i * 4.3)) * (0.51 + 0.22 * sin(i * 8.2)) * pull
		_skin(m, FLAKE, p + off, Vector3(0.009, 0.03 + 0.017 * sin(a), 0.006) * pull, a, Basis(FRONT, a + 1.57))


## Loose obsidian spirals into the pin. A thin plane of light throws it back out.
static func _implode(m: DuelMagic, b: Dictionary, p: Vector3, u: float) -> void:
	if u >= 0.34:
		return
	var phase: Vector2 = _implosion_phase(u)
	var draw: float = phase.x
	var split: float = phase.y
	var fade: float = 1.0 - smoothstep(0.215, 0.34, u)
	var r: float = 0.166 - 0.138 * draw
	if u < 0.145:
		_eclipse(m, p, r)
		for side: float in [-1.0, 1.0]:
			_ring(m, p, r * (2.13 + side * 0.26), 0.78 * side + draw * 1.3, 0.054)
	else:
		if not b.has("burst"):
			b["burst"] = true
			m._flash(p, 0.87, 0.11)
			m._sparks(b, 22, 1.28)
		_skin(m, HEART, p, Vector3(0.042, 0.68, 0.053) * fade, 0.0, Basis(FRONT, -0.33))
		for side: float in [-1.0, 1.0]:
			var tip: Vector3 = p + (X * side + UP * 0.26) * (0.17 + 0.74 * split)
			_curl(m, STREAM, tip, p.lerp(tip, split), 0.06 * fade, side, 1.83)
	for i: int in range(13):
		var a: float = i * 2.4 + draw * 1.41 + split * 0.25
		var size: Vector3 = Vector3(0.025, 0.092 + 0.04 * sin(i * 4.2), 0.024) * fade * (0.34 + 0.66 * (1.0 - draw + split))
		_skin(m, FLAKE if i % 3 else INK, p + _fragment(i, a, draw, split), size, a, Basis(FRONT, a + split * 1.57))


static func _implosion_phase(u: float) -> Vector2:
	return Vector2(smoothstep(0.0, 0.135, u), smoothstep(0.135, 0.275, u))


static func _fragment(i: int, a: float, draw: float, split: float) -> Vector3:
	var v: Vector3 = Vector3(cos(a), sin(a), sin(a * 2.1) * 0.46)
	var off: float = (0.67 + 0.21 * sin(i * 4.0)) * (1.0 - draw + split * 1.38)
	return v * off


static func _jaws(m: DuelMagic, ground: Vector3, crit: bool, rise: float, close: float, peel: float = 0.0) -> void:
	for i: int in range(5):
		var a: float = i * TAU / 5.0 + 0.28
		var out: Vector3 = Vector3(cos(a), 0, sin(a))
		var high: float = (0.43 if out.z > 0.0 else 0.84) + 0.07 * sin(i * 4.0)
		var tip: Vector3 = ground + (out * (0.46 - 0.38 * close + peel * 0.44) + UP * high) * rise
		_curl(m, HOOK, ground + out * 0.21, tip, 0.093 * rise, a, signf(out.x) * 1.68)
	if crit:
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = ground + X * side * 0.27 - FRONT * 0.18
			var elbow: Vector3 = ground + (X * side * (0.39 + peel * 0.41) + UP * 0.69 - FRONT * 0.24) * rise
			var crown: Vector3 = ground + (X * side * (0.35 - 0.43 * close + peel * 0.82) + UP * 1.12 - FRONT * 0.22) * rise
			_curl(m, HOOK, foot, elbow + UP * rise * 0.16, 0.111 * rise, side, side * 1.42)
			_curl(m, HOOK, elbow - UP * rise * 0.09, crown, 0.094 * rise, side, side * 1.35)


static func tendrils(m: DuelMagic, b: Dictionary, u: float, _delta: float) -> void:
	var ground: Vector3 = b["at"]
	var start: Vector3 = b["start"]
	var crit: bool = b["crit"]
	var s: float = 1.12 if crit else (0.55 if b["who"] == null else 1.0)
	var retreat: float = smoothstep(0.49, 1.0, u)
	var end: Vector3 = ground.lerp(start, retreat)
	_pool(m, start.lerp(end, 0.5), start.distance_to(end) * 0.5 + 0.21, 0.22 * (1.0 - retreat))
	_pool(m, end, 0.62 * s * (1.0 - retreat), 0.44 * s * (1.0 - retreat))
	var miss: bool = b["who"] == null
	var close: float = smoothstep(0.15, 0.46, u) if miss else 0.56 + 0.44 * smoothstep(0.0, 0.16, u)
	var rise: float = (0.48 + 0.52 * smoothstep(0.0, 0.18, u)) * s if miss else 1.0
	rise *= 1.0 - smoothstep(0.31, 0.68, u)
	if crit:
		var peel: float = smoothstep(0.11, 0.35, u)
		close = (0.56 + 0.44 * smoothstep(0.0, 0.073, u)) * (1.0 - peel)
		rise = 1.0 - smoothstep(0.15, 0.42, u)
		_jaws(m, ground, true, rise, close, peel)
		var blink_at: Vector3 = ground + UP * 0.61 + FRONT * 0.25
		var aperture: float = 1.0 - smoothstep(0.0, 0.072, u) + smoothstep(0.12, 0.20, u)
		_eye(m, blink_at, 0.21 * rise * (1.0 - smoothstep(0.21, 0.32, u)), aperture, 1.0 + peel)
		if u > 0.14 and not b.has("open"):
			b["open"] = true
			m._flash(blink_at, 0.65, 0.12)
		return
	_jaws(m, ground, false, rise, close)
	if miss:
		return
	var blink: float = smoothstep(0.02, 0.24, u)
	_eye(m, ground - (b["way"] as Vector3) * 0.15 + UP * rise * 0.62 + FRONT * 0.25, 0.164 * s * rise * (1.0 - blink * 0.91), 1.0 + blink * 1.7)


## Two low banks wind into a spout. The top outruns the base, then the column tears open.
static func _spout(m: DuelMagic, ground: Vector3, u: float, way: Vector3) -> void:
	var rush: float = smoothstep(-0.059, 0.12, u)
	var split: float = smoothstep(0.14, 0.45, u)
	for i: int in range(14):
		var t: float = float(i >> 1) / 6.0
		var a: float = PI * (i % 2) + t * 3.7 - u * 11.0
		var out: Vector3 = Vector3(cos(a), 0, sin(a))
		var span: float = (0.48 - 0.34 * rush) * (1.0 - t * 0.62) + split * (0.21 + 0.19 * sin(i * 4.1))
		var lift: float = 0.11 + t * (0.34 + 0.79 * rush) + split * 0.26
		var at: Vector3 = ground + out * span + UP * lift - FRONT * t * 0.23 - way * 0.11
		_mist(m, at, 0.253 - 0.067 * t, i * 3.5, 1.0 - smoothstep(0.19 + t * 0.12, 0.54 + sin(a) * 0.09, u))
	for i: int in range(3):
		var a: float = TAU * i / 3.0 + u * 8.0
		var root: Vector3 = ground + Vector3(cos(a), 0.08, sin(a)) * (0.42 - rush * 0.32)
		var tip: Vector3 = ground + UP * (0.41 + rush * 0.79) - way * 0.14
		_curl(m, FLAME, root.lerp(tip, split), tip, 0.085 * (1.0 - split), a, 1.84, 0.43 * (1.0 - split))


static func swamp(m: DuelMagic, b: Dictionary, u: float, _delta: float) -> void:
	var ground: Vector3 = b["at"]
	var crit: bool = b["crit"]
	var miss: bool = b["who"] == null and not crit
	var s: float = 0.57 if miss else 1.0
	var lift: float = 0.37 + 0.45 * smoothstep(0.0, 0.27, u) + u * 0.21
	var fade: float = 1.0 - smoothstep(0.27, 0.55 if miss else 0.68, u)
	var cap: Vector3 = ground + UP * lift * s - FRONT * 0.28 - (b["way"] as Vector3) * 0.09
	if crit:
		_spout(m, ground, u, b["way"])
	else:
		for i: int in range(4):
			var a: float = u * 6.5 + i * 2.4
			var stem: Vector3 = Vector3(cos(a) * 0.082, 0.14 + i * lift * 0.19, sin(a) * 0.11)
			_mist(m, ground + stem * s, (0.245 - i * 0.023) * s, i * 4.2, fade)
		for i: int in range(8):
			var a: float = i * 2.4 + u * 2.4
			var off: Vector3 = Vector3(cos(a) * (0.14 + u * 0.48), 0.11 * sin(i * 4.0), sin(a) * 0.22)
			_mist(m, cap + off * s, (0.33 + sin(a) * 0.054) * s, i * 3.1, fade * (0.76 - 0.18 * sin(a)))
		if u < 0.48:
			for i: int in range(4):
				var a: float = i * 2.4 + u * 6.2
				var pore: Vector3 = cap + Vector3(cos(a) * 0.33, -0.12 + 0.11 * sin(i * 5.1 + 6.0 * u), 0.12 + sin(a) * 0.31) * s
				_bubble(m, pore, (0.045 + 0.018 * sin(a)) * s * fade * (1.0 - smoothstep(0.34, 0.48, u)))
	if crit and u > 0.052 and not b.has("boil"):
		b["boil"] = true
		m._flash(cap, 0.58, 0.16)
		for i: int in range(18):
			var out: Vector3 = Vector3(cos(i * 2.4), 0, sin(i * 2.4))
			var velocity: Vector3 = out * m.rng.randf_range(0.33, 1.46) + UP * m.rng.randf_range(1.8, 4.6)
			m.puff(m.SPARK, cap + out * 0.12, velocity, 0.015, 0.36, {"long": 5.3, "rise": -11.0})
	if not miss and not crit and u > 0.48:
		for i: int in range(4):
			var pop: float = clampf((u - 0.48) / (0.24 + 0.09 * i), 0.0, 1.0)
			var p: Vector3 = ground + Vector3(cos(i * 2.4) * 0.52, 0.074, sin(i * 2.4) * 0.38)
			if pop > 0.90 and not b.has(i):
				b[i] = true
				for j: int in range(4):
					m.puff(m.SPARK, p, UP * 0.89 + m.anywhere() * 0.82, 0.009, 0.15, {"rise": -6.5, "long": 2.1})
			_bubble(m, p, 0.062 * smoothstep(0.0, 0.56, pop) * (1.0 - smoothstep(0.87, 1.0, pop)))


## Three streams meet at the star. The fire rises behind the shoulders and tears into wisps.
static func haunting(m: DuelMagic, b: Dictionary, u: float, delta: float) -> void:
	var p: Vector3 = b["hit"]
	var way: Vector3 = b["way"]
	var crit: bool = b["crit"]
	if b["who"] != null:
		p = _ribs(b["who"], Vector3(signf(way.x), 0, 0))
		for part: Dictionary in m._puffs:
			if part["shape"] == m.STAR:
				part["at"] = p
		for flash: Dictionary in m._flashes:
			flash["at"] = p
	var lift: float = smoothstep(0.0, 0.16, u)
	if u < 0.17:
		_pin(m, p, 0.077 * (1.0 - lift))
		if crit:
			var wrap: float = smoothstep(0.0, 0.14, u)
			for side: float in [-1.0, 1.0]:
				var around: Vector3 = p + way * (0.025 - 0.33 * cos(PI * wrap)) + UP * side * (0.12 + 0.11 * sin(PI * wrap))
				around.z += side * 0.31 * sin(PI * wrap) - 0.068
				_curl(m, FLAME, around, p, 0.073, side, 1.42)
				_pin(m, around, 0.061 * (1.0 - lift * 0.5))
			if u > 0.095 and not b.has("ignite"):
				b["ignite"] = true
				m._flash(p, 0.81, 0.13)
				m._sparks({"hit":p, "way":way}, 16)
	var crown: Vector3 = p - FRONT * 0.49 + UP * (lift * 0.16 - 0.17) - way * 0.073
	var r: float = (0.398 if crit else 0.32) * (1.0 - smoothstep(0.24, 0.53, u))
	if crit and u < 0.39:
		# Twin tongues sweep up the outside of the crown and part above its points.
		for side: float in [-1.0, 1.0]:
			var open: float = smoothstep(0.04, 0.39, u)
			var base: Vector3 = crown + X * side * (0.12 + open * 0.39) - UP * (0.22 * (1.0 - open))
			var high: Vector3 = crown + X * side * (0.49 + open * 0.12) + UP * (lift * 0.51)
			_curl(m, FLAME, base, high, 0.077 * (1.0 - open), side, 1.75)
	if u < 0.53:
		for side: float in [-1.0, 1.0]:
			var base: Vector3 = crown - UP * 0.06 - X * r * side * 0.22
			var edge: Vector3 = crown + X * side * r * 1.24 + UP * r * 0.28
			_curl(m, FLAME, base, edge, r * 0.28 * lift, side, 0.53)
		for i: int in range(7):
			var a: float = i * TAU / 7.0 + u * 2.6
			var out: Vector3 = Vector3(cos(a), 0, sin(a))
			var root: Vector3 = crown + out * r * (0.33 + 0.42 * lift)
			var tip: Vector3 = root + (out * 0.48 + UP * (0.86 + sin(i * 8.0) * 0.34)) * r * lift
			_curl(m, FLAME, root, tip, r * 0.243 * lift, a, 0.82)
	for i: int in range(3):
		var a: float = (i - 1) * (1.14 if crit else 0.81)
		var out: Vector3 = -way * cos(a) + UP * sin(a) - FRONT * 0.23
		var fold: float = 1.0 - smoothstep(0.0, 0.15, u)
		_curl(m, FLAME, p, p + out * fold * (0.52 if crit else 0.35), 0.048 * fold, a, 1.23)
		var fly: float = smoothstep(0.21 + i * 0.035, 0.92, u)
		var at: Vector3 = crown + out * (0.24 + fly * 0.57) + UP * (0.14 + sin(u * 9.1 + i) * 0.11) + FRONT * fly * 0.43
		var wide: float = 0.073 * smoothstep(0.17, 0.36, u) * (1.0 - smoothstep(0.54, 0.93, u))
		_curl(m, FLAME, at, at - out * wide * 5.3 + UP * wide, wide * 0.79, a, 1.3)
		_lantern(m, at, wide, a, signf(out.x) * (0.48 + fly * 1.7))
		for j: int in range(m._count(31.0 * (1.0 - u), delta)):
			m.puff(m.SPARK, at, m.anywhere() * 0.68 + UP, 0.012, 0.23, {"long": 2.3})


## In the last handspan the spell bunches up against the guard. The shared ward has its own
## flash at contact. Keep just a few pieces for the rebound, on the caster's side of the glass.
static func _gather_or_guard(m: DuelMagic) -> bool:
	if m._state == DuelMagic.GATHERING:
		# The common four-point glint should fit inside the spell.
		if not m._shown.is_empty() and m._shown.back()["shape"] == m.STAR:
			var glint: Dictionary = m._shown.back()
			glint["wide"] *= 0.23
			glint["along"] *= 0.17
		return false
	if m._state != DuelMagic.FLYING or m._plan.outcome != "block":
		return false
	var left: float = maxf(m._plan.contact - m._plan.time(), 0.0)
	if left > 0.18:
		return false
	var at: Vector3 = m._plan.struck + FRONT * 0.14
	var way: Vector3 = m.actor.facing()
	var p: Vector3 = m.place()
	var reach: float = 1.0 - smoothstep(0.0, 0.18, left)
	var press: float = 1.0 - smoothstep(0.0, 0.075, left)
	if m.spell["path"] == DuelSpells.GROUND:
		p.y = lerpf(m._size * 1.13, at.y, reach)
		p.z = at.z * reach
		m._at = p
	var r: float = m._size * (1.0 - 0.27 * reach)
	match m.spell["form"]:
		"orb":
			for side: float in [-1.0, 1.0]:
				var tip: Vector3 = p + (UP * side - way * 4.0) * r * (1.0 - reach)
				_curl(m, STREAM, p, tip, r * 0.33, side, 1.26)
			_eclipse(m, p, r)
		"creeping":
			var foot: Vector3 = Vector3(p.x, 0, 0)
			var start: Vector3 = m._plan.flight[0].origin
			_pool(m, foot.lerp(start, 0.5), foot.distance_to(start) * 0.5 + r, m._size)
			p = p.lerp(at - way * 0.076, press)
			m._at = p
			_lid(m, p, way, press, 1.0)
		"fog":
			_bank(m, p - UP * 0.11 * reach, r, 1.0, 0.13 * reach, true)
		"wisps":
			_ricochet(m, at, way, -left, {})
	if not m._acts.any(func(act: Dictionary) -> bool: return act["name"] == "disperse"):
		m._act("disperse", {"at": at, "who": null, "way": way, "start": m._plan.flight[0].origin}, 0.31)
	return true


static func _lid(m: DuelMagic, p: Vector3, way: Vector3, press: float, left: float) -> void:
	for side: float in [-1.0, 1.0]:
		var tip: Vector3 = p - way * 0.83 * left + UP * (side * 0.1 - 0.31 * press)
		_curl(m, STREAM, p, tip, 0.059 * left, side, side * 1.32)
	_eye(m, p, m._size * left, 1.0 + 0.29 * press, 1.0 - 0.71 * press)


## One time line across the stop. The second and third lanterns are still approaching
## while the first flattens. Offset the rim contacts by the sag of the ward mesh.
static func _ricochet(m: DuelMagic, at: Vector3, way: Vector3, seconds: float, b: Dictionary) -> void:
	for i: int in range(3):
		var side: float = 0.0 if i == 0 else (1.0 if i == 1 else -1.0)
		var time: float = seconds - i * 0.052
		var edge: Vector3 = at + UP * side * 0.31 + way * (0.087 * absf(side) - 0.048)
		var gap: float = maxf(-time, 0.0) * float(m.spell["speed"])
		var roll: float = smoothstep(0.0, 0.21, -time)
		var pop: float = smoothstep(0.0, 0.15, time)
		var squeeze: float = smoothstep(-0.036, 0.0, time)
		var lamp: Vector3 = edge - way * gap + UP * (0.21 * sin(m.clock * 6.2 + i * 2.1) - side * 0.31) * roll
		if seconds < 0.0:
			var a: float = TAU * i / 3.0 + m.clock * 6.2
			var incoming: Vector3 = m.place() + Vector3(0, sin(a) * 3.35, cos(a) * 1.3) * m._size * 0.58 - m._way() * i * m._size * 1.102
			lamp = incoming.lerp(lamp, smoothstep(-0.18, -0.053, seconds))
		var r: float = m._size * 0.54 * (1.0 - smoothstep(0.0, 0.067, time))
		_skin(m, LAMP, lamp, Vector3(1.0 - 0.85 * squeeze, 1.0 + squeeze * 0.31, 0.87) * r)
		m.glow(lamp, 0.21 * (1.0 - pop), 0.78)
		for sign_at: float in [-1.0, 1.0]:
			var out: Vector3 = -way + UP * (side + sign_at * 0.66)
			var end: Vector3 = lamp - way * (0.59 - 0.12 * sign_at) * (1.0 - squeeze) + out * (0.62 * pop + 0.17 * squeeze)
			_curl(m, FLAME, lamp.lerp(end, pop), end, 0.053 * (1.0 - pop), sign_at, 1.24)
		if seconds > 0.0 and time >= 0.0 and not b.has(i):
			b[i] = true
			m._flash(edge, 0.35, 0.085)
			m._sparks({"hit":edge, "way":way}, 6)


static func disperse(m: DuelMagic, b: Dictionary, u: float) -> void:
	if m._state == DuelMagic.FLYING:
		b["age"] = 0.0
		return
	var way: Vector3 = b["way"]
	var p: Vector3 = b["at"]
	if m.spell["form"] == "creeping":
		var start: Vector3 = b["start"]
		var foot: Vector3 = Vector3(p.x, 0, 0).lerp(start, smoothstep(0.08, 1.0, u))
		_pool(m, start.lerp(foot, 0.5), start.distance_to(foot) * 0.5, m._size * (1.0 - u))
		var left: float = 1.0 - smoothstep(0.0, 0.48, u)
		_lid(m, p - way * (0.076 + u * 0.38) - UP * u * u, way, 1.0, left)
	elif m.spell["form"] == "wisps":
		_ricochet(m, p, way, u * float(b["life"]), b)
		return
	for i: int in range(5):
		var a: float = -1.35 + 0.64 * i
		var out: Vector3 = -way * cos(a) + UP * sin(a) + FRONT * 0.22
		var end: Vector3 = p + out * (0.11 + u * (0.58 + 0.19 * cos(i * 5.1))) - UP * u * u * 0.25
		var r: float = (1.0 - u) * 0.069
		if m.spell["form"] == "fog":
			_mist(m, end, r * 2.4, i * 4.3, 1.0 - u)
		else:
			_curl(m, HOOK if m.spell["form"] == "creeping" else STREAM, end, end - out * r * 4.6, r, a, 1.0)
