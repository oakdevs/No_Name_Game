extends RefCounted
## A spindle bends into the edge of a blade or winds round the eye of the storm.
## Use the plume slot so the duel counts, clears and freezes the whole batch with the sparks.

## The four instance channels carry the surface (blade, veil, thread,
## cloud, leaf, funnel, mist), its bend, its thickness or heat, and its turn.
const AIR: Shader = preload("duel_magic_air.gdshader")


static func setup(m: DuelMagic) -> void:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 9 if m.spell["form"] == "whirl" else 6
	mesh.rings = 8 if m.spell["form"] == "whirl" else 11
	if m.spell["form"] == "whirl":
		var stone: StandardMaterial3D = StandardMaterial3D.new()
		stone.vertex_color_use_as_albedo = true
		stone.roughness = 0.30
		m._solid_mm = m._many(_gravel(), stone, m.MAX_SOLIDS)
	m._plume_mm = m._many(mesh, m._material(AIR, m.spell, 4 if m.spell["form"] == "blades" else 1), DuelMagic.MAX_PLUMES)


static func _piece(m: DuelMagic, at: Vector3, axes: Basis, data: Color, strength: float) -> void:
	if strength < 0.01 or m._plumes >= DuelMagic.MAX_PLUMES:
		return
	var i: int = m._plumes
	m._plume_mm.set_instance_transform(i, Transform3D(axes, at))
	m._plume_mm.set_instance_custom_data(i, data)
	m._plume_mm.set_instance_color(i, Color(1.0, 1.0, 1.0, strength))
	m._plumes += 1


## A chipped wedge of turf with two broad faces, split along a crooked ridge.
static func _gravel() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0.4, 0.3, 0.86), Vector3(-0.8, 0.2, 0.64),
		Vector3(-1, -0.1, -0.15), Vector3(-0.4, -0.2, -0.83), Vector3(0.7, 0.1, -0.72)]
	for i: int in range(rim.size()):
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		for face: Array in [[a, b, Vector3(-0.32, 0.76, 0.34)], [b, a, Vector3(0.41, -0.84, -0.24)]]:
			st.set_normal(((face[2] as Vector3) - face[0]).cross((face[1] as Vector3) - face[0]).normalized())
			for point: Vector3 in face:
				st.add_vertex(point)
	return st.commit()


static func _blade(m: DuelMagic, at: Vector3, frame: Basis, span: float, width: float, bow: float, fade: float, torn: bool = false) -> void:
	var time: float = m.clock * 4.0
	for i: int in range(2 if torn else 3):
		var thick: float = width * [1.0, 0.49, 1.42][i]
		var axes: Basis = frame.scaled_local(Vector3(thick, span, thick * 0.74))
		_piece(m, at, axes, Color(1.0 if i == 2 else 0.0, bow / thick, 1.0 if i == 1 else 0.0, time), fade * [0.93, 1.0, 0.32][i])


static func _leaf(m: DuelMagic, at: Vector3, angle: float, size: float) -> void:
	var turn: Basis = Basis(Vector3.BACK, angle) * Basis(Vector3.UP, angle * 1.6)
	if size > 0.001:
		_piece(m, at, turn.scaled_local(Vector3(size * 0.46, size, size * 0.14)), Color(4, 0, 0, m.clock), 1.0)


## The planned miss clears the head with its centre. Raise the lower edge
## in the last part of the flight so a broad sickle clears the hat as well.
static func _path(m: DuelMagic) -> Vector3:
	if m._state != DuelMagic.GATHERING and m._plan.outcome == "miss":
		var rise: float = 0.22 if m.spell["form"] == "whirl" else 0.105
		if m.spell.get("count", 0) == 3:
			rise = 0.149
		return m.place() + Vector3.UP * rise * smoothstep(0.23, 0.78, m._progress())
	return m.place()


static func blades(m: DuelMagic, delta: float, grown: float) -> void:
	_guard(m, delta)
	var at: Vector3 = _path(m)
	var gale: bool = m.spell["count"] == 3
	var way: Vector3 = m._way()
	var open: float = smoothstep(0.0, 0.36, m._progress())
	var size: float = m._size * grown
	var roll: float = m.clock * 9.0
	if gale and m.actor.style == DuelStyles.GRIMOIRE:
		at += m.actor.facing() * size * (1.28 - open * 1.28)
	# Bank the fan into depth as the defender ducks.
	var bank: float = 0.0
	if m._state != DuelMagic.GATHERING and m._plan.outcome == "miss":
		bank = smoothstep(0.18, 0.73, m._progress()) * 1.19 if gale else smoothstep(0.42, 0.94, m._progress()) * 0.54
	var row: Vector3 = Vector3.UP.rotated(way, bank)
	for i: int in range(int(m.spell["count"])):
		var side: float = float(i - 1) if gale else 0.0
		var angle: float = lerp_angle(roll + side * TAU / 3.0, -0.23 if gale else -0.31, open)
		var edge: Vector3 = way.rotated(Vector3.BACK, angle)
		var up: Vector3 = Vector3.BACK.cross(edge).rotated(edge, lerpf(0.47 * sin(roll + side) + 0.32, 1.22, bank * 0.76))
		var frame: Basis = Basis(edge, up, edge.cross(up))
		var center: Vector3 = at + edge * size * (1.14 if gale else 0.78) * (1.0 - open)
		center += (row * side * 1.48 - way * (0.42 + absf(side) * 0.48)) * size * open
		var span: float = size * lerpf(0.95, 0.82 if gale else 1.37, open)
		var width: float = size * 0.43
		var bow: float = size * (1.22 + open * 0.65)
		if gale:
			center += Vector3.RIGHT * signf(way.x) * side * bank * 0.175
		if m._state == DuelMagic.FLYING and m._plan.outcome == "hit":
			# Roll the very same ridge onto the chest before the stop.
			var left: float = m._plan.contact - m._plan.time()
			var turn: float = smoothstep(0.0, 0.095, 0.095 - left - _lag(side))
			var cut: Basis = _edge(signf(way.x), gale, side, 0.0)
			frame = frame.orthonormalized().slerp(cut, turn)
			center = center.lerp(at + _offset(side, gale), turn)
			span = lerpf(span, 0.42 if gale else 0.46, turn)
			width = lerpf(width, (0.057 if side == 0.0 else 0.044) if gale else 0.074, turn)
			bow = lerpf(bow, 0.15 if gale else 0.055, turn)
		_blade(m, center, frame, span, width, bow, grown)
	if not gale:
		_leaf(m, at + Vector3.BACK * size * 0.5 - way * open * size, roll, size * 0.30)
	if open > 0.0:
		for i: int in range(m._count(50.0, delta)):
			m.puff(m.SPARK, at + m.anywhere() * size, way * 2.0, 0.009, 0.19, {"long": 11.0})
		# A few leaves ride the wake. Their stems turn with the air.
		for i: int in range((1 if m._plan.outcome == "block" else 2) if gale else 4):
			var turn: float = roll + 2.4 * i
			var p: Vector3 = at - way * size * (1.2 + i * 0.87)
			p += Vector3(0.0, sin(turn), cos(turn)) * size * 0.84
			_leaf(m, p, turn, 0.043 * open * grown)


static func strike(m: DuelMagic, b: Dictionary, kind: String) -> void:
	# The cutting edge supplies its own flash.
	if not m._puffs.is_empty() and m._puffs.back()["shape"] == m.STAR:
		m._puffs.pop_back()
	# Keep the lamp on the cut instead of bleaching the hood and pages.
	if not m._flashes.is_empty():
		var lamp: Dictionary = m._flashes.back()
		lamp["at"] = (b["hit"] as Vector3) - Vector3.UP * (0.24 if kind == "twister" else 0.0)
		lamp["size"] = float(lamp["size"]) * 0.78
	b["critical"] = m._plan.crit
	m._act(kind, b, 0.85 if m._plan.crit else 0.69)
	m._sparks(b, 18 if m._plan.crit else 10)
	if kind == "cuts":
		# Short sprays break away from both lips of the cut.
		for i: int in range(12):
			var a: float = i * 2.4 + m.rng.randf_range(-0.18, 0.18)
			var ray: Vector3 = Vector3(cos(a), sin(a), sin(2.0 * a) * 0.5)
			var p: Vector3 = (b["hit"] as Vector3) + ray * 0.14 + Vector3.BACK * 0.09
			m.puff(m.SPARK, p, ray * 2.3, m.rng.randf_range(0.012, 0.024), 0.17, {"long": 6.4, "drag": 2.8})


## The middle hook reaches the chest first. Use the same delay on
## either side of the transition from the travelling form to the blow.
static func _lag(side: float) -> float:
	return 0.0 if side == 0.0 else (0.026 if side > 0.0 else 0.054)


static func _offset(side: float, gale: bool) -> Vector3:
	return Vector3(0.0, side * 0.187 - (0.074 if gale else 0.019), 0.065)


static func _edge(direction: float, gale: bool, side: float, sweep: float) -> Basis:
	var slope: float = -0.19 + side * 0.17 + sweep * 0.24 if gale else 0.46
	var axis: Vector3 = Vector3(direction, slope, (-0.26 if gale else -0.58) - sweep * 0.44).normalized()
	var edge: Vector3 = axis.cross(Vector3.BACK).normalized()
	if (gale and edge.y < 0.0) or (not gale and edge.y > 0.0):
		edge = -edge
	edge = edge.rotated(axis, direction * signf(edge.y) * (0.87 if gale else 0.19))
	return Basis(edge, axis, edge.cross(axis))


static func cuts(m: DuelMagic, b: Dictionary, u: float) -> void:
	var gale: bool = m.spell["count"] == 3
	var sign_x: float = signf((b["way"] as Vector3).x)
	var hit: Vector3 = b["hit"]
	var age: float = b["age"]
	var wheel: bool = gale and b["critical"]
	for i: int in range(int(m.spell["count"])):
		var side: float = float(i - 1) if gale else 0.0
		var t: float = age - _lag(side)
		var sweep: float = smoothstep(-0.024, 0.145, t)
		var frame: Basis = _edge(sign_x, gale, side, sweep)
		# The last hook still has its nose turned into the body at the stop.
		if gale and t < 0.0:
			frame = frame.rotated(Vector3.BACK, -sign_x * t * 15.0)
		var axis: Vector3 = frame.y
		var center: Vector3 = hit + _offset(side, gale) + axis * ((0.61 if gale else 0.22) * sweep + minf(0.0, t) * 4.4)
		if gale:
			center.y -= sweep * (0.16 + side * 0.07)
			center.z += 0.085 * sin(sweep * PI)
		var bow: float = 0.15 + 0.13 * sweep if gale else 0.055
		var span: float = 0.19 + 0.32 * smoothstep(-0.05, 0.04, t) if gale else 0.46
		var fade: float = 1.0 - smoothstep(0.041, 0.162 if gale else 0.118, t)
		var width: float = 0.074
		if gale:
			width = (0.057 if side == 0.0 else 0.044) * (1.0 - sweep * 0.48)
		if wheel:
			var turn: float = smoothstep(0.0, 0.11, age)
			var burst: float = smoothstep(0.12, 0.24, age)
			axis = Vector3(sign_x, -0.26, -0.12).normalized().rotated(Vector3.BACK, side * turn * TAU / 3.0 + age * 10.0)
			var rim: Vector3 = axis.cross(Vector3.BACK).normalized()
			center = center.lerp(_wheel_center(b, hit) + rim * (0.30 + 0.32 * burst), turn)
			frame = frame.slerp(Basis(rim, axis, rim.cross(axis)), turn)
			bow = lerpf(bow, 0.46, turn)
			span = lerpf(span, 0.43, turn)
			fade = 1.0 - burst
			width = lerpf(width, 0.051, turn)
		_blade(m, center, frame, span, width, bow, fade)
	if gale:
		_eddies(m, b["at"], age, sign_x)
		return
	if b["critical"] and age < 0.155:
		var cross: float = smoothstep(0.018, 0.078, age)
		var axis: Vector3 = Vector3.UP.rotated(Vector3.BACK, sign_x * 0.96)
		var edge: Vector3 = axis.cross(Vector3.BACK)
		var p: Vector3 = hit + Vector3.BACK * 0.14 + edge * (0.31 * cross - 0.18)
		_blade(m, p, Basis(edge, axis, Vector3.BACK), 0.34 + cross * 0.30, 0.073, 0.13, smoothstep(0.022, 0.05, age) * (1.0 - smoothstep(0.078, 0.15, age)))
	for i: int in range(6):
		var a: float = i * 2.4 + float(b["seed"])
		var p: Vector3 = hit + Vector3(cos(a), sin(a) + 0.56, sin(3.0 * a) * 0.5) * 0.63 * (1.0 - exp(-u * 6.0))
		p += Vector3(0.08 * sin(a + 12.0 * u), -1.06 * u * u, 0.0)
		p.y = maxf(0.04, p.y)
		_leaf(m, p, a + sin(u * 15.0 + a), (0.056 + 0.018 * cos(a)) * (1.0 - smoothstep(0.68, 1.0, u)))


static func _wheel_center(b: Dictionary, hit: Vector3) -> Vector3:
	var who: DuelActor = b["who"]
	if who == null:
		return hit
	var hub: Vector3 = who.bone("hips") + Vector3.UP * 0.04
	hub.z = hit.z + 0.16
	return hub


## The ends of the cuts dive one after another and shed grass.
static func _eddies(m: DuelMagic, foot: Vector3, age: float, sign_x: float) -> void:
	for i: int in range(3):
		var u: float = (age - 0.082 - 0.044 * i) / (0.42 + i * 0.03)
		if u <= 0.0 or u >= 1.0:
			continue
		var spin: float = u * 5.3 + i * 2.3
		var fade: float = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.32, 1.0, u))
		var p: Vector3 = foot + Vector3(sign_x * (0.68 * u - 0.31 * i), 0.07 + 0.46 * pow(1.0 - u, 6), 0.18 + 0.08 * sin(spin))
		var axis: Vector3 = Vector3(sign_x * 0.34, 1.0, 0.25 * sin(spin)).normalized()
		_coil(m, p, Basis(Quaternion(Vector3.UP, axis)), 0.19 + 0.09 * u, 0.10, 0.28, 0.165 * (1.0 - u), spin, fade * 0.92)
	for i: int in range(6):
		var u: float = (age - 0.143 - 0.035 * (i % 3)) / 0.46
		if u <= 0.0 or u >= 1.0:
			continue
		var a: float = u * 6.7 + i * 2.4
		var p: Vector3 = foot + Vector3(sign_x * (u * 0.82 - 0.31 * (i % 3)) + 0.14 * cos(a), 0.07 + sin(u * PI) * (0.23 + 0.09 * sin(a)), 0.23 + 0.16 * sin(a))
		_leaf(m, p, a, 0.063 * sin(u * PI))


static func _coil(m: DuelMagic, at: Vector3, frame: Basis, wide: float, high: float, flare: float, thick: float, angle: float, fade: float) -> void:
	_piece(m, at, frame.scaled_local(Vector3(wide, high, wide)), Color(2.0, flare, thick, angle), fade)


## Three nested surfaces share the eye. The last is thin enough to tear
## open where the darker cloud crosses it.
static func _eye(m: DuelMagic, at: Vector3, frame: Basis, wide: float, high: float, spin: float, fade: float) -> void:
	for i: int in range(3):
		var radius: float = wide * [0.65, 1.0, 1.18][i]
		var axes: Basis = frame.scaled_local(Vector3(radius, high, radius))
		var data: Color = Color(6.0 if i == 2 else 5.0, 0.0, 0.20 if i == 0 else -0.14, spin * [1.33, 1.0, 0.57][i])
		_piece(m, at, axes, data, fade * [0.96, 0.93, 0.48][i])


## Each shell carries a winding highlight. Lobes overlap the funnel’s
## shoulders and turn through the surface instead of capping either end.
static func _storm(m: DuelMagic, at: Vector3, axis: Vector3, wide: float, high: float, fade: float, lobes: int, phase: float = 0.0) -> void:
	var frame: Basis = Basis(Quaternion(Vector3.UP, axis))
	var spin: float = -m.clock * 10.0 + phase
	for i: int in range(lobes):
		var a: float = i * 2.4 + spin * 0.63
		var level: float = 0.71 - i * 0.135 + 0.08 * cos(a)
		var r: float = wide * (0.54 + 0.16 * sin(i * 7.5) + 0.16 * level)
		var p: Vector3 = at + frame * Vector3(cos(a) * r * 0.81, high * level, sin(a) * r * 0.81)
		_piece(m, p, frame.scaled_local(Vector3(r, high * 0.34, r)), Color(3, 0, 0, m.clock * 2.0 + i), fade * 0.51)
	_eye(m, at, frame, wide, high, spin, fade)


static func whirl(m: DuelMagic, delta: float, grown: float) -> void:
	_guard(m, delta)
	var t: float = m._progress()
	var open: float = smoothstep(0.0, 0.38, t)
	var hit: bool = m._plan != null and m._plan.outcome == "hit"
	var miss: bool = m._plan != null and m._plan.outcome == "miss"
	var rise: float = smoothstep(0.53, 1.0, t) if hit else 0.0
	var axis: Vector3 = Vector3.UP.slerp((m._way() * 0.52 + Vector3.UP * 1.0 + Vector3.FORWARD * 0.09).normalized(), open * (1.0 - rise * 0.84))
	var size: float = m._size * grown
	var at: Vector3 = _path(m) + axis * size * (0.82 * (1.0 - open))
	at -= m._way() * size * open * (1.0 - rise)
	if miss:
		at.y -= size * 0.94 * open
	var raised: float = smoothstep(1.25, 1.66, at.y) * (1.0 - open)
	at += (m.actor.facing() * 0.69 - Vector3.UP * 0.92) * raised * size
	var high: float = size * (1.0 + 1.46 * open - 0.31 * raised)
	if miss:
		high *= 1.0 - 0.39 * open
	var wide: float = size * (1.42 - open * (0.42 if miss else 0.26))
	if rise > 0.0:
		var base: Vector3 = m._plan.target.position + Vector3(0.0, 0.54, -0.43)
		at = at.lerp(base, rise * rise)
		wide = lerpf(wide, 0.48, rise)
		high = lerpf(high, 0.57, rise)
	if rise > 0.82 and m._plan.crit:
		var split: float = smoothstep(0.82, 1.0, rise)
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = at + Vector3.RIGHT * side * 0.23 * split
			_storm(m, p, axis, lerpf(wide, 0.34, split), high, grown * (0.62 + 0.38 * split), 0, 2.7 if side > 0 else 0.0)
	else:
		_storm(m, at, axis, wide, high, grown, 4)


static func twister(m: DuelMagic, b: Dictionary, u: float) -> void:
	var foot: Vector3 = m._ground_of(b)
	var age: float = b["age"]
	var lift: float = smoothstep(0.0, 0.21, age)
	var high: float = 0.57 + lift * (0.19 if b["critical"] else 0.055)
	var fade: float = 1.0 - smoothstep(0.26, 0.61, age)
	var axis: Vector3 = Vector3(0.13 * sin(m.clock * 9.0), 1.0, -0.18).normalized()
	if b["critical"]:
		var spread: float = smoothstep(-0.04, 0.16, age)
		for side: float in [-1.0, 1.0]:
			var lean: Vector3 = Vector3(side * 0.13 * spread, 1.0, -0.12).normalized()
			var p: Vector3 = foot + Vector3(side * (0.21 + 0.22 * spread), high, -0.41)
			var late: bool = side > 0.0
			var phase: float = 2.7 + minf(age, 0.086) * 10.0 - age * 3.6 if late else 0.0
			p.z += 0.26 * spread if late else -0.10 * spread
			_storm(m, p, lean, 0.34 - (0.118 if late else 0.012) * lift, high * (1.0 - 0.22 * lift if late else 1.0), fade, 1, phase)
		var arc: float = age * 12.0
		var wisp: Vector3 = foot + Vector3(0.42 * cos(arc), 0.13 + lift * 0.28, 0.41 * sin(arc))
		_piece(m, wisp, Basis.IDENTITY.scaled(Vector3(0.34, 0.112, 0.19)), Color(3, 0, 0, arc), fade * 0.59)
	else:
		_storm(m, foot + Vector3(0.0, high + 0.28 * u * u, -0.43), axis, 0.48 + 0.045 * lift, high, fade, 4)
	m.mark(m.Shape.DUST, foot, 0.82, u)
	for i: int in range(2 if b["critical"] else 3):
		var a: float = u * 7.0 + 2.1 * i
		var p: Vector3 = foot + Vector3(cos(a) * 0.34, 0.08 + u * 0.23, sin(a) * 0.38)
		var axes: Basis = Basis(Vector3.UP, -a).scaled_local(Vector3(0.26, 0.14 + u * 0.24, 0.47))
		_piece(m, p, axes, Color(3, 1, 0, a), fade * 0.43)
	for i: int in range(15):
		var a: float = float(b["seed"]) + 2.4 * i - u * 8.0
		var p: Vector3 = foot + Vector3(cos(a), 0.0, sin(a)) * (0.29 + 0.35 * u)
		p.y = maxf(0.025, (0.51 + 0.35 * sin(i * 3.8)) * sin(minf(1.0, u * 1.44) * PI))
		if b["critical"] and i < 5:
			p += Vector3(0.26 * cos(age * 12.0 + i * 0.38), sin(minf(1.0, u * 1.44) * PI) * 0.065, 0.42)
		var size: float = (0.017 + 0.010 * cos(i * 4.5)) * (1.0 - smoothstep(0.54, 0.82, u))
		var rock: Basis = Basis(Vector3(0.6, 0.0, 0.8), a * 1.7).scaled_local(Vector3(size, size * (0.53 + 0.22 * sin(a + u * 8.0)), size * 1.24))
		m.solid(Transform3D(rock, p), m.spell["solid"])


## Each exchange owns its clips. Shape only the coming keys, leaving the
## release pose (and thus the planned origin), contact and recovery times alone.
static func _prepare(m: DuelMagic) -> void:
	var plan: DuelExchange = m._plan
	var gale: bool = m.spell.get("count", 0) == 3
	var storm: bool = m.spell["form"] == "whirl"
	if gale and m.actor.style == DuelStyles.GRIMOIRE:
		for key: Array in plan.attack.tracks[&"hand_l"]:
			var time: float = key[0]
			if time >= plan.release or time < 0.32:
				continue
			if plan.crit:
				key[1] = DuelMagicClips._at(-45.0, 0.08, 0.58 if time < 0.9 else 0.35, 0.89)
			elif m.actor.other_way:
				key[1] = DuelMagicClips._at(-8.0, 0.12, -0.22, 1.05) if time < 0.54 else Vector3(0.16, -0.18, 1.07)
			else:
				key[1] = DuelMagicClips._at(-10.0, 0.12, 0.41, 1.04)
		for key: Array in plan.attack.tracks[&"hand_r"]:
			if key[1] is Vector3 and float(key[0]) < plan.release:
				key[1] = Vector3(-0.52, -0.67, 0.28)
	var style: String = plan.target.style
	if not DuelStyles.is_magic(style):
		return
	if plan.outcome == "block":
		# The palm gives under the dome, then drives the broken edges out.
		var hand: StringName = &"hand_l" if style == DuelStyles.GRIMOIRE else &"hand_r"
		var keys: Array = plan.brace.tracks[hand]
		var reach: Vector3 = keys[0][1]
		keys[1][1] = reach - Vector3.BACK * 0.36
		keys.insert(2, [DuelClips.BLOCK_LEAD + 0.135, reach, DuelClip.SMOOTH])
		# Brace with the chin tucked back from the near rim.
		plan.brace.tracks[&"chest"][0][1] = Vector3(-22, 6, 0)
		plan.brace.tracks[&"head"][0][1] = Vector3(6, 0, 0)
		if style == DuelStyles.STAFF:
			plan.brace.tracks[&"hips"][0][1] = Vector3(0, -0.065, -0.09)
			plan.brace.tracks[&"weapon"][0][1] = DuelMagicClips._shaft(0.12, 0.88, 0.52)
		elif style == DuelStyles.GRIMOIRE:
			plan.brace.tracks[&"hand_r"][0][1] = Vector3(-0.46, -0.79, -0.06)
		return
	if plan.outcome == "miss":
		# Drop over the front foot. The rear foot can now slide back alone.
		plan.brace.without([&"foot_l"])
		if gale and style == DuelStyles.STAFF:
			plan.brace.tracks[&"weapon"][0][1] = DuelMagicClips._shaft(-0.68, 0.34, -0.64)
		return
	if plan.outcome != "hit" or plan.lethal:
		return
	var recoil: DuelClip = plan.reaction
	if style == DuelStyles.GRIMOIRE:
		plan.brace.tracks[&"hand_r"][0][1] = Vector3(-0.38, -0.85, -0.11)
		recoil.tracks[&"hand_r"][0][1] = Vector3(-0.51, -0.84, -0.28)
		recoil.tracks[&"weapon"][0][1] = DuelMagicClips._palm(-0.14, 0.98, 0.08, 0.0, -0.08, 1.0)
	if plan.crit and not storm and not gale:
		recoil.tracks[&"hips"][0] = [0.04, Vector3(0, -0.055, -0.06), DuelClip.OUT]
		recoil.tracks[&"foot_r"][0][0] = 0.045
		recoil.tracks[&"foot_l"][0][0] = 0.065
		_lift(recoil, 0.135)
	if plan.crit and (storm or gale):
		_lift(recoil, 0.23 if storm else 0.13)


static func _lift(clip: DuelClip, height: float) -> void:
	clip.tracks[&"hips"].insert(1, [0.13, Vector3(0.0, height, -0.24), DuelClip.OUT])
	clip.tracks[&"hips"][2][2] = DuelClip.IN
	for foot: StringName in [&"foot_r", &"foot_l"]:
		clip.tracks[foot][1][3] = height + 0.07
		clip.tracks[foot][1][2] = DuelClip.SMOOTH


## A block never calls the blow. Book the return on the way out and start it
## on the first picture after the ward has stopped the bolt.
static func _guard(m: DuelMagic, delta: float) -> void:
	if m._plan != null and m._state == DuelMagic.GATHERING and m._since <= delta:
		_prepare(m)
	# Leave the light at the palm but clear the common four-point charge.
	if m._state == DuelMagic.GATHERING and not m._shown.is_empty() and m._shown.back()["shape"] == m.STAR:
		m._shown.pop_back()
	if m._state != DuelMagic.FLYING or m._plan.outcome != "block":
		return
	for act: Dictionary in m._acts:
		if act["name"] == "wind_return":
			return
	var hit: Vector3 = m._plan.struck - m._way() * 0.05 + Vector3.BACK * 0.13
	var block: Dictionary = {"at": hit, "who": null, "way": m._way()}
	if m._stage_clock != null:
		for guard: DuelMagic in m._stage_clock._magic:
			if guard != null and guard.actor == m._plan.target:
				block["guard"] = guard
	m._act("wind_return", block, m._plan.contact - m._plan.time() + 0.30)


static func _push(age: float) -> float:
	return smoothstep(-0.017, 0.045, age) * (1.0 - smoothstep(0.045, 0.14, age))


static func rebound(m: DuelMagic, b: Dictionary, delta: float) -> void:
	if m._state == DuelMagic.FLYING:
		return
	if not b.has("elapsed") and not m._puffs.is_empty() and m._puffs.back()["shape"] == m.RING:
		m._puffs.pop_back()
	var age: float = float(b.get("elapsed", 0.0)) + delta
	b["elapsed"] = age
	var way: Vector3 = b["way"]
	var hit: Vector3 = b["at"]
	var fade: float = 1.0 - smoothstep(0.04, 0.25, age)
	if b.has("guard"):
		var guard: DuelMagic = b["guard"]
		var rest: Vector3 = b.get("rest", guard._ward_at)
		b["rest"] = rest
		var push: float = _push(age)
		guard._ward_at = rest + Vector3.RIGHT * signf(way.x) * push * 0.115
		hit += guard._ward_at - rest
		m.glow(hit, 0.45, fade)
	var lift: float = 0.18 + 1.7 * age
	if m.spell["form"] == "whirl":
		for side: float in [-1.0, 1.0]:
			var axis: Vector3 = (Vector3.UP * side - way * (0.3 + age)).normalized()
			_eye(m, hit + axis * lift, Basis(Quaternion(Vector3.UP, axis)), 0.20, 0.29, m.clock * 14.0, fade)
			_coil(m, hit + axis * lift, Basis(Quaternion(Vector3.UP, axis)), 0.24, 0.26, 0.27, 0.085, m.clock * 14.0, fade)
		return
	var gale: bool = m.spell["count"] == 3
	var count: int = 3 if gale else 2
	var run: float = 1.0 - pow(1.0 - minf(age / 0.22, 1.0), 2)
	var face: Vector3 = hit + way * (0.018 if gale else 0.108) + Vector3.BACK * 0.09
	m.glow(face, 0.38, 1.65 * fade)
	for i: int in range(count):
		var side: float = 2.0 * i / (count - 1) - 1.0
		var edge: Vector3 = (way - Vector3.UP * side * (0.27 + 1.4 * run)).normalized()
		var along: Vector3 = Vector3.BACK.cross(edge).normalized()
		var p: Vector3 = face + Vector3.UP * side * (0.19 + 0.34 * run)
		p -= way * (0.05 + run * (0.12 + 0.31 * (1.0 - absf(side))))
		_blade(m, p, Basis(edge, along, edge.cross(along)), 0.27 - run * 0.11, 0.049, 0.065 + run * 0.12, fade, true)
		_leaf(m, p - way * (0.29 + run * 0.13), m.clock * 13.0 + i, 0.048 * fade)
