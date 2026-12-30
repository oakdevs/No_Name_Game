extends RefCounted
## The two cold bolts. A fighter uses just one cut of glass, either long and pointed or bent into hoops.
## Keep the same two batches as fire so the theatre empties both on the very next picture.

const Brush = DuelMagicSprites.Shape
## A white needle, blue facets and patches of frozen light on the outside.
const PRISM: Shader = preload("duel_magic_prism.gdshader")
## The hoop has a round section. On breaking, the two halves peel apart and taper at the cut.
const HOOP: Shader = preload("duel_magic_hoop.gdshader")
const PEARL: Shader = preload("duel_magic_pearl.gdshader")


## Six sides, two unequal shoulders. Shared vertices keep the facets together as they move.
static func _prism() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(4):
		for i: int in range(6):
			var turn: float = TAU * i / 6.0
			var radius: float = [0.0, 0.72, 1.0, 0.0][row]
			var y: float = [-1.0, -0.55, 0.23 + 0.15 * sin(turn * 2.0), 1.0][row]
			st.add_vertex(Vector3(radius * cos(turn), y, radius * sin(turn)))
	_join(st, 3, 6)
	return st.commit()


static func _hoop() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(33):
		for j: int in range(5):
			var angle: float = TAU * i / 32.0
			st.set_uv(Vector2(float(i) / 32.0, TAU * j / 5.0))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(cos(angle), sin(angle), 0.0))
	_join(st, 32, 5)
	return st.commit()


static func _join(st: SurfaceTool, rows: int, sides: int) -> void:
	for row: int in range(rows):
		for i: int in range(sides):
			var a: int = row * sides + i
			var b: int = row * sides + (i + 1) % sides
			for index: int in [a, b, a + sides, b, b + sides, a + sides]:
				st.add_index(index)


static func setup(m: DuelMagic) -> void:
	var ice: bool = m.spell["form"] == "shards"
	m._pearl_halo = not ice
	m._solid_mm = m._many(_prism() if ice else _hoop(), m._material(PRISM if ice else HOOP, m.spell, 1), m.MAX_SOLIDS)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8 if ice else 10
	ball.rings = 4 if ice else 5
	m._plume_mm = m._many(ball, m._material(PEARL, m.spell, 1), m.MAX_PLUMES)


static func _glass(m: DuelMagic, pose: Transform3D, data: Color) -> void:
	if m._solids.size() < m.MAX_SOLIDS:
		m._solid_mm.set_instance_custom_data(m._solids.size(), data)
		m.solid(pose, Color.WHITE)


static func _round(m: DuelMagic, at: Vector3, size: Vector3, layer: int, turn: float, strength: float) -> void:
	if m._plumes >= m.MAX_PLUMES or size.x < 0.001:
		return
	var basis: Basis = Basis(Vector3(0.6, 0.8, 0.0), turn).scaled(size)
	m._plume_mm.set_instance_transform(m._plumes, Transform3D(basis, at))
	m._plume_mm.set_instance_custom_data(m._plumes, Color(m.clock * 6.0 + turn, layer, strength, 0.0))
	m._plumes += 1


static func _spear(m: DuelMagic, root: Vector3, tip: Vector3, width: float, spin: float, fade: float = 1.0, broken: bool = false) -> void:
	var axis: Vector3 = tip - root
	if width < 0.001 or axis.length() < 0.003:
		return
	var along: Basis = Basis(DuelPose.aim(axis.normalized(), Vector3.BACK)) * Basis(Vector3.UP, spin)
	# Keep the facets but shed the two extra layers when the ice splits.
	for layer: int in range(1 if broken else 0, 2 if broken else 3):
		var r: float = width * [0.27, 1.0, 1.09][layer]
		var pose: Transform3D = Transform3D(along.scaled_local(Vector3(r, axis.length() * 0.5, r)), (root + tip) * 0.5)
		_glass(m, pose, Color(m.clock * 5.0 + spin, layer, fade, 0.0))


static func _ring(m: DuelMagic, at: Vector3, pose: Basis, radius: float, width: float, cut: float = 0.0, bright: float = 0.0) -> void:
	if width < 0.001 or radius < 0.005:
		return
	_glass(m, Transform3D(pose.scaled(Vector3.ONE * radius), at), Color(m.clock * 7.0, width / radius, cut, bright))


static func _pearl(m: DuelMagic, at: Vector3, radius: float) -> void:
	for i: int in range(3):
		_round(m, at, Vector3.ONE * radius * [0.61, 1.0, 1.17][i], i, m.clock * 3.2 + i, 1.0)


static func _guard(m: DuelMagic) -> void:
	if m._state != DuelMagic.FLYING or m._plan.outcome != "block":
		return
	for act: Dictionary in m._acts:
		if act["name"] == "rebound":
			return
	var at: Vector3 = m._plan.struck + Vector3.BACK * 0.14
	var blow: Dictionary = {"at": at, "who": null, "way": m._way()}
	if DuelStyles.is_magic(m._plan.target.style):
		var tracks: Dictionary = m._plan.brace.tracks
		for hand: StringName in [&"hand_r", &"hand_l"]:
			for key: Array in tracks.get(hand, []):
				if key[0] > DuelClips.BLOCK_LEAD and key[1] is Vector3:
					key[1] += Vector3(0.0, 0.055, -0.20)
	m._act("rebound", blow, m._plan.contact - m._plan.time() + 0.31)


static func rebound(m: DuelMagic, b: Dictionary, _u: float, delta: float) -> void:
	if m._state != DuelMagic.IDLE:
		return
	# Replace the shared flat ripple with the reflected pieces.
	if not b.has("since") and not m._puffs.is_empty() and m._puffs.back()["shape"] == Brush.RING:
		m._puffs.pop_back()
	var u: float = (float(b.get("since", 0.0)) + delta) / 0.28
	b["since"] = u * 0.28
	if u >= 1.0:
		return
	var at: Vector3 = b["at"]
	var back: Vector3 = -b["way"]
	if m.spell["form"] == "rings":
		# The pearl pancakes against the convex side before the hoops spring back.
		var press: float = 1.0 - smoothstep(0.16, 0.59, u)
		var face: Vector3 = at + back * 0.109
		if press > 0.01:
			for j: int in range(3):
				_round(m, face, Vector3(0.094, 0.18, 0.19) * [0.66, 1.0, 1.19][j], j, m.clock + j, press)
			m.glow(face, 0.34, press)
		for i: int in range(3):
			var angle: float = [-0.88, 0.28, 1.09][i]
			var speed: float = [0.71, 1.02, 0.48][i]
			var p: Vector3 = face + back.rotated(Vector3.BACK, angle) * speed * u
			var pose: Basis = Basis(Vector3.UP, 0.61 - u * (1.6 + i)) * Basis(Vector3.BACK, angle + (1.57 if back.x < 0.0 else -1.57) + u * (3.0 - 3.7 * i))
			_ring(m, p, pose, 0.23 - 0.061 * i, 0.026 * (1.0 - u), -0.53 - 0.59 * u, 0.77)
		return
	for i: int in range(5):
		var out: Vector3 = back.rotated(Vector3.BACK, (i - 2) * 0.61)
		var p: Vector3 = at + out * (0.125 + u * (0.54 + 0.12 * sin(i * 4.0)))
		var half: Vector3 = out.rotated(Vector3.BACK, u * 2.8) * 0.13 * (1.0 - u)
		_spear(m, p - half, p + half, 0.046 * (1.0 - u), i + u * 4.0)


## Keep the shared glint small enough to see the tip of the staff and the three pieces around it.
static func _focus(m: DuelMagic, delta: float) -> void:
	_guard(m)
	# The exchange clears a point over the head. Allow for the low blade or outer orbit too.
	# Passing integrates the previous position, starting afresh at the planned endpoint.
	if m._plan.outcome == "miss" and (m._state == DuelMagic.FLYING or (m._state == DuelMagic.PASSING and m._since <= delta)):
		var lift: float = m._size * (0.98 if m.spell["form"] == "shards" else 1.15) * smoothstep(0.0, 0.78, m._progress())
		# A high release can already skim the top of the picture. Only spend
		# the headroom we have until the bolt has passed the defender.
		if m._stage_clock != null and m._state == DuelMagic.FLYING:
			var camera: DuelCamera = m._stage_clock._camera
			var room: float = camera.picture_position(m._at).y
			var rise: float = room - camera.picture_position(m._at + Vector3.UP * lift).y
			lift *= clampf((room - 0.052) / maxf(rise, 0.0001), 0.0, 1.0)
		m._at.y += lift
	if m._state == DuelMagic.PASSING:
		# Level out beyond the hood. Keep the lower edge up while the orbit shrinks.
		m._at.y -= delta * (m._speed.y + 1.52) * smoothstep(0.0, 0.08, m._since)
		var stage: DuelTheatre = m._stage_clock
		# The theatre creates the number in land's frame, just before advance.
		if stage != null and stage._exchange == m._plan and not stage._shown.is_empty():
			var number: Dictionary = stage._shown.back()
			var box: Control = number["box"]
			if m._since <= delta and is_equal_approx(number["since"], stage._real_clock):
				box.hide()
			elif not box.visible and m._since >= 0.167:
				number["since"] = stage._real_clock
				box.show()
	if m._state == DuelMagic.GATHERING and not m._shown.is_empty():
		var glint: Dictionary = m._shown.back()
		if glint["shape"] == Brush.STAR:
			glint["wide"] *= 0.21
			glint["along"] *= 0.26


static func _contact(m: DuelMagic) -> void:
	if not m._puffs.is_empty():
		var glint: Dictionary = m._puffs.back()
		if glint["shape"] == Brush.STAR:
			glint["size"] *= 0.075 if m.spell["form"] == "rings" else (0.13 if m._plan.crit else 0.26)


static func form_shards(m: DuelMagic, delta: float, grown: float) -> void:
	_focus(m, delta)
	var gather: bool = m._state == DuelMagic.GATHERING
	var way: Vector3 = m.actor.facing() if gather else m._way()
	var across: Vector3 = Vector3.BACK.cross(way).normalized()
	var size: float = m._size * grown
	var close: float = smoothstep(0.0, 0.87, m._progress())
	for i: int in range(3):
		var side: float = float(i - 1)
		var spin: float = m.clock * 5.5 + i * 2.2
		var tilt: float = 0.57 if gather else 0.17 * (1.0 - close)
		var axis: Vector3 = way.rotated(Vector3.BACK, side * tilt)
		var offset: Vector3 = across * side * (0.85 if gather else 1.13 - 0.55 * close) + Vector3.BACK * 0.30 * sin(spin)
		var middle: Vector3 = m.place() + (offset + way * (1.51 if gather else -absf(side) * 0.97)) * size
		var half: Vector3 = axis * size * ((1.55 - 0.43 * absf(side)) if gather else 1.79 - 0.55 * absf(side))
		if gather:
			_spear(m, middle - half, middle + half, size * 0.32, spin)
			continue
		var start: Vector3 = m._plan.flight[0].origin
		var tip: Vector3 = middle + half
		# The fan is already a spear long when it leaves the gem.
		tip += way * size * (1.17 + absf(side) * 1.12) * (1.0 - smoothstep(0.0, 0.52, m._progress()))
		if m._plan.crit and m._plan.outcome == "hit" and i != 1:
			# The two outside blades outrun the centre, diving to opposite sides.
			var v: float = minf(1.0, m._progress() / 0.88)
			var foot: Vector3 = _anchor(m._plan.target.position, signf(way.x), side)
			var arc: Vector3 = Vector3(0.0, 0.23 + 0.058 * side, -0.37 * side)
			var from: Vector3 = start + (way * 2.6 + across * side) * size
			tip = from.lerp(foot, v) + arc * sin(PI * v)
			var tangent: Vector3 = (foot - from + arc * PI * cos(PI * v)).normalized()
			var end: Vector3 = tip - tangent * size * 2.65
			_spear(m, end, tip, size * 0.44, spin)
			_spear(m, end - tangent * minf(0.76, v * 2.0), end.lerp(tip, 0.5), size * 0.12, spin, 1.0 - smoothstep(0.8, 1.0, v))
			if v >= 1.0:
				var rise: float = smoothstep(0.88, 1.0, m._progress())
				m.mark(Brush.FROST, foot, 0.33, 0.0, 1.0)
				for j: int in range(3):
					var branch: Vector3 = Vector3(way.x * side * (0.33 - j * 0.27 - rise * 0.23), 0.36 + 0.22 * j, -0.09)
					_spear(m, foot, foot + branch * rise, 0.083 * rise, spin + j)
			continue
		var crush: float = 0.0
		if m._plan.outcome != "miss":
			var stop: Vector3 = m._plan.struck
			if m._plan.outcome == "hit":
				stop -= way * 0.072
				stop.z += 0.12
			var left: float = (stop - m.place()).dot(way)
			crush = 1.0 - smoothstep(-0.08, size * 1.9, left)
			tip -= way * maxf(0.0, (tip - stop).dot(way))
			tip = tip.lerp(stop, crush)
			if not m._plan.crit and i == 1 and crush > 0.35 and m._plan.outcome == "hit":
				for j: int in range(4):
					var chip: Vector3 = -way.rotated(Vector3.BACK, (j - 1.5) * 0.95)
					_spear(m, stop, stop + chip * 0.21 * crush, 0.021, spin + j)
		var travel: float = maxf(0.0, (tip - start).dot(way))
		var shaft: float = minf(travel, half.length() * 2.0 * (1.0 - 0.73 * crush))
		var tail: Vector3 = tip - axis * shaft
		_spear(m, tail, tip, size * 0.40, spin)
		var length: float = minf(size * 6.7, maxf(0.0, travel - shaft)) * (1.0 - crush)
		if m._state == DuelMagic.PASSING:
			length *= 1.0 - 0.82 * smoothstep(0.008, 0.085, m._since)
		if length > 0.01:
			_spear(m, tail - way * length + across * side * length * 0.07, tail.lerp(tip, 0.5), size * 0.10, spin, 0.82)
	if not gather:
		for i: int in range(m._count(64.0, delta)):
			m.puff(Brush.SPARK, m.place() + m.anywhere() * size, way + m.anywhere() * 0.52, 0.012, 0.26, {"long": 3.6, "rise": -2.0})


static func blow_crystals(m: DuelMagic, b: Dictionary) -> void:
	_contact(m)
	b["critical"] = m._plan.crit
	m._act("crystals", b, 0.88 if m._plan.crit else 0.73)
	m._act("rime", b, 1.0)
	m._sparks(b, 23, 1.24)
	m._flash((b["at"] as Vector3) + Vector3(0.0, 0.19, 0.12), 0.73, 0.39)


## Split at the shoulder. The stump stays put while the head spins out and falls.
static func _fracture(m: DuelMagic, root: Vector3, blade: Vector3, width: float, spin: float, age: float, outward: float = 0.0) -> void:
	if age < 0.0:
		_spear(m, root, root + blade, width, spin)
		return
	var fade: float = 1.0 - smoothstep(0.07, 0.23, age)
	if fade <= 0.0:
		return
	var joint: Vector3 = root + blade * 0.55
	_spear(m, root, joint, width * 0.86, spin, fade, true)
	var drift: Vector3 = Vector3(sin(spin * 4.1) * 0.84, 0.38 - age * 26.0, cos(spin) * 0.56)
	if outward != 0.0:
		drift.x = outward * (1.65 + 0.45 * sin(spin))
		drift.z = -0.63
	var center: Vector3 = joint + blade * 0.225 + drift * age
	var half: Vector3 = blade.rotated(Vector3.BACK, age * 13.0 * cos(spin)) * 0.225
	_spear(m, center - half, center + half, width * 0.70, spin + age * 5.0, fade, true)


static func _anchor(at: Vector3, push: float, side: float) -> Vector3:
	return Vector3(at.x + push * (0.105 + side * 0.578), 0.01, -0.12)


## Opposing jaws. Leave the front of the stride open as the feet come down.
static func _snap(m: DuelMagic, b: Dictionary, push: float, age: float) -> void:
	var who: DuelActor = b["who"]
	var lock: float = smoothstep(0.0, 0.06, age)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = _anchor(who.position, push, side)
		for j: int in range(7):
			var f: float = float(j) / 6.0
			var spin: float = side * (j + 0.6) + age * 0.8
			var root: Vector3 = foot + Vector3(push * side * f * 0.12, -0.058, 0.19 * cos(j * 2.7) - 0.13)
			var lean: float = -0.49 + f * 1.19 - 0.12 * lock
			var blade: Vector3 = Vector3(push * side * lean, 1.0, 0.08 * sin(spin))
			blade *= (1.22 - 0.91 * f + 0.18 * sin(4.1 * j)) * (0.94 + 0.06 * lock)
			_fracture(m, root, blade, 0.103 - 0.041 * f, spin, age - 0.105 - f * 0.19, push * side)


static func act_crystals(m: DuelMagic, b: Dictionary, u: float, delta: float) -> void:
	var ground: Vector3 = b["at"]
	var hit: Vector3 = b["hit"]
	var crit: bool = b["critical"]
	var up: float = 0.69 + 0.31 * smoothstep(0.0, 0.14, u)
	var age: float = b["age"]
	var push: float = signf((b["way"] as Vector3).x)
	if crit:
		_snap(m, b, push, age)
	else:
		for i: int in range(7):
			var side: float = float(i - 3)
			var lean: Vector3 = Vector3.UP.rotated(Vector3.BACK, side * 0.36)
			var length: float = (1.16 - 0.125 * absf(side) + 0.12 * cos(i * 7.9)) * up
			var base: Vector3 = ground + Vector3(-side * 0.058, -0.05, -0.22 + sin(i * 4.1) * 0.11)
			_fracture(m, base, lean * length, 0.113, i + u * 0.42, age - 0.21 - 0.025 * ((i * 3) % 7))
		for i: int in range(5):
			var ray: Vector3 = Vector3.UP.rotated(Vector3.BACK, 1.57 + (i - 2) * 0.54)
			ray.x *= push
			var reach: float = (0.41 + 0.095 * sin(i * 4.0)) * (1.0 - smoothstep(0.08, 0.36, u))
			_spear(m, hit, hit + ray * reach, reach * 0.107, i + u * 3.0)
	for i: int in range(12):
		var phase: float = fmod(float(b["seed"]), TAU) + i * 2.4
		var size: float = (0.18 + 0.065 * sin(phase * 3.7)) * up
		var p: Vector3 = ground + Vector3(cos(phase) * (0.16 + 0.66 * u), 0.09 + sin(u * PI) * 0.10, 0.16 + sin(phase) * 0.21)
		if crit:
			p.z -= 0.49
			p.x += 0.39 * signf(cos(phase))
			size *= 0.75
		_round(m, p, Vector3(1.42, 0.89, 1.0) * size, 3, phase + 2.6 * u, 1.0 - u)
	for i: int in range(m._count(68.0 * (1.0 - u), delta)):
		var p: Vector3 = ground + Vector3(m.rng.randf_range(-0.67, 0.67), m.rng.randf_range(0.3, 0.88), 0.24)
		m.puff(Brush.STAR, p, m.anywhere() * 0.38, 0.023, 0.37, {"rise": -5.6, "up": Vector3.UP})


static func form_rings(m: DuelMagic, delta: float, grown: float) -> void:
	_focus(m, delta)
	var size: float = m._size * grown
	m._pearl_halo = true
	var at: Vector3 = m.place()
	if m._state == DuelMagic.FLYING and m._plan.outcome != "miss":
		var offset: float = 1.01 if m._plan.outcome == "block" else 0.78
		at -= m._way() * size * offset * smoothstep(0.46, 0.99, m._progress())
	if m._plan.outcome == "miss":
		size *= 1.0 - 0.29 * smoothstep(0.54, 0.90, m._progress())
	_pearl(m, at, size * 0.82)
	for i: int in range(3):
		var tilt: float = 0.99 + 0.40 * sin(m.clock * 5.1 + i * 2.1)
		var pose: Basis = Basis(Vector3.BACK, m.clock * 2.7 + i * PI / 3.0) * Basis(Vector3.RIGHT, tilt)
		_ring(m, at, pose, size * (1.19 + 0.23 * i), size * 0.102)
	if m._state != DuelMagic.GATHERING:
		var way: Vector3 = m._way()
		var length: float = minf(size * 7.2, at.distance_to(m._plan.flight[0].origin) * 0.91)
		# Leave room for the ward. Its face catches the two outer streams first.
		var guarded: bool = m._plan.outcome == "block" and m._plan.contact - m._plan.time() < 0.18
		for i: int in range(1 if guarded else 3):
			var side: Vector3 = Vector3.UP.rotated(way, m.clock * 5.8 + i * TAU / 3.0)
			var end: Vector3 = at - way * length * (0.65 + i * 0.18) + side * size * 0.96
			var start: Vector3 = at + way * size * 0.32 + side * size * 0.12
			var axis: Vector3 = start - end
			if axis.length() > 0.05:
				var basis: Basis = Basis(DuelPose.aim(axis.normalized(), Vector3.BACK))
				var scale: Vector3 = Vector3(size * 0.34, axis.length() * 0.5, size * 0.34)
				m._plume_mm.set_instance_transform(m._plumes, Transform3D(basis.scaled_local(scale), (start + end) * 0.5))
				m._plume_mm.set_instance_custom_data(m._plumes, Color(m.clock * 6.0 + i, 4.0, 0.94, 0.0))
				m._plumes += 1
		for i: int in range(m._count(35.0, delta)):
			m.puff(Brush.SPARK, at + m.anywhere() * size, way * 1.4, 0.011, 0.19, {"long": 5.0})


static func blow_wave(m: DuelMagic, b: Dictionary) -> void:
	_contact(m)
	b["critical"] = m._plan.crit
	# Draw the flash behind the compressed shells so their deep side stays blue.
	m._pearl_halo = false
	# These tracks belong to this exchange alone. Throw the book clear of the pulse.
	if m._plan.target.style in [DuelStyles.TOME, DuelStyles.GRIMOIRE] and not m._plan.lethal:
		var tracks: Dictionary = m._plan.reaction.tracks
		for hand: StringName in [&"hand_l", &"hand_r"]:
			if tracks.has(hand):
				var key: Array = tracks[hand][0]
				key[0] = 0.039
				key[1] = Vector3(0.56 if hand == &"hand_l" else -0.65, -0.36, -0.72)
	m._sparks(b, 20)
	m._act("wave", b, 0.66 if m._plan.crit else 0.48)


## The theatre holds the actor clock still. Its second clock times the sweep during that hold.
static func _wrap(m: DuelMagic, b: Dictionary, sweep: float, close: float, frozen: bool) -> void:
	var who: DuelActor = b["who"]
	var hand: Vector3 = b["entry"]
	var chest: Vector3 = who.bone("chest")
	var sign_x: float = signf((b["way"] as Vector3).x)
	for i: int in range(2):
		var v: float = clampf(sweep * 1.22 - i * 0.22, 0.0, 1.0)
		var center: Vector3 = hand.lerp(chest, v) + Vector3.UP * (0.12 - i * 0.23) * v
		var roll: float = sign_x * (0.68 - i * 0.98 - v * 0.91 + close * 1.32)
		var pose: Basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, 0.76 + v * 0.56 - i * 0.26)
		var radius: float = lerpf(0.24 + v * 0.10 + sin(v * PI) * 0.14, 0.091, close)
		if frozen:
			m._solid_mm.set_instance_transform(i, Transform3D(pose.scaled(Vector3.ONE * radius), center))
			m._solid_mm.set_instance_custom_data(i, Color(m.clock * 7.0 + sweep, 0.022 / radius, 0.0, 0.0))
		else:
			_ring(m, center, pose, radius, 0.022, 0.0, close)


static func held(m: DuelMagic, b: Dictionary, start: float, duration: float) -> void:
	if not is_instance_valid(m) or m._stage_clock == null:
		return
	var stage: DuelTheatre = m._stage_clock
	var t: float = clampf((stage._real_clock - start) / duration, 0.0, 1.0)
	if b["critical"]:
		_wrap(m, b, t, 0.0, true)
	# Carry all three shells through the open hand together.
	var center: Vector3 = (b["entry"] as Vector3).lerp(b["pressed"], smoothstep(0.0, 1.0, t))
	for i: int in range(3):
		var basis: Basis = b["shells"][i]
		m._plume_mm.set_instance_transform(i, Transform3D(basis, center))


static func act_wave(m: DuelMagic, b: Dictionary, _u: float, _delta: float) -> void:
	var hit: Vector3 = b["hit"]
	var crit: bool = b["critical"]
	var sign_x: float = signf((b["way"] as Vector3).x)
	var age: float = b["age"]
	var ground: Vector3 = b["at"]
	var delay: float = 0.045
	var who: DuelActor = b["who"]
	var chest: Vector3 = who.bone("chest")
	var inside: Vector3 = chest + Vector3(-sign_x * 0.036, 0.008, 0.18)
	var stage: DuelTheatre = m._stage_clock
	var first: bool = not b.has("entry")
	if first:
		b["shells"] = []
		b["entry"] = hit + Vector3(-sign_x * 0.085, 0.0, 0.045)
		b["pressed"] = inside + Vector3(-sign_x * 0.07, 0.01, 0.022)
		if stage != null and stage._freeze > 0.0:
			m.hold = held.bind(m, b, stage._real_clock, stage._freeze)
	hit = b["entry"] if first else (b["pressed"] as Vector3).lerp(inside, smoothstep(0.012, 0.053, age))
	if crit:
		delay = 0.082
		var close: float = smoothstep(0.015, delay, age)
		if age < delay:
			_wrap(m, b, 0.0 if first else 1.0, close, false)
		elif not b.has("snap"):
			b["snap"] = hit
			m._flash(hit, 0.83, 0.123)
			m.puff(Brush.STAR, hit, Vector3.ZERO, 0.31, 0.12, {"up": Vector3.UP})
	elif age >= delay and not b.has("snap"):
		b["snap"] = hit
		m._flash(hit, 0.65, 0.085)
	if b.has("snap"):
		hit = b["snap"]
	var t: float = clampf((age - delay) / 0.225, 0.0, 1.0)
	var pulse: float = 1.0 - smoothstep(0.0, 0.58, t)
	# Flatten along the attack, then collapse into the robe ahead of the escaping wave.
	var radius_at_hit: float = pulse * (0.156 if crit else 0.128)
	for i: int in range(3):
		var extent: Vector3 = Vector3(0.81, 1.06, 1.0) * radius_at_hit * [0.55, 1.0, 1.12][i]
		var turn: float = m.clock * 3.2 + i
		if first:
			b["shells"].append(Basis(Vector3(0.6, 0.8, 0.0), turn).scaled(extent))
		_round(m, hit, extent, i, turn, 0.44 if i == 2 else 1.0)
	if age >= delay and t < 1.0:
		var radius: float = 0.17 + (0.48 if crit else 0.32) * (1.0 - pow(1.0 - t, 3.0))
		var pose: Basis = Basis(Vector3.UP, sign_x * 0.47) * Basis(Vector3.BACK, 0.87 + t * 1.83)
		var center: Vector3 = hit + Vector3(sign_x * t * 0.36, -0.09 * t, -0.64 if crit else -0.31)
		_ring(m, center, pose, radius, (0.061 if crit else 0.038) * (1.0 - t), 0.34 + 0.82 * t, 1.0)
		m.mark(Brush.FROST, ground, 0.26 + 0.85 * sqrt(t), t, 1.0 - t)
