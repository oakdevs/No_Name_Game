extends RefCounted
## A single batch of closed meshes. Each uses the same latitudes, bent into a cloud,
## a point of light, or half a hollow crown. DuelMagic.draw empties it after each picture.

const Brush = DuelMagicSprites.Shape
enum { HEART, BODY, VEIL, CLOUD, ARC, THREAD, STAR, GOLD, CROWN, FEATHER, CHANNEL, CORONA, STATIC_ARC }

## Instance channels: kind, seconds, phase, opacity. The mesh's axis is local Y.
const LIGHT: Shader = preload("duel_magic_light.gdshader")


static func setup(m: DuelMagic) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 6 if m.spell["form"] == "thundercloud" else 8
	ball.rings = 5 if m.spell["form"] == "thundercloud" else 3
	m.sky = DuelMagicSprites._material(LIGHT, m.spell, 4)
	m._plume_mm = m._many(ball, m.sky, 48)


static func _piece(m: DuelMagic, kind: int, at: Vector3, axes: Basis, size: Vector3, alpha: float = 1.0, phase: float = 0.0) -> void:
	if alpha < 0.01 or size[size.min_axis_index()] < 0.0004:
		return
	var i: int = m._plumes
	if i >= m._plume_mm.instance_count:
		return
	m._plume_mm.set_instance_transform(i, Transform3D(axes.scaled_local(size), at))
	m._plume_mm.set_instance_custom_data(i, Color(kind, m.clock, phase, alpha))
	m._plumes += 1


static func _line(m: DuelMagic, kind: int, start: Vector3, end: Vector3, width: float, alpha: float = 1.0) -> void:
	var axis: Vector3 = end - start
	if axis.length_squared() < 0.000001:
		return
	var spin: Basis = Basis(DuelPose.aim(axis.normalized(), Vector3.BACK)) * Basis(Vector3.UP, m.clock * 5.0)
	_piece(m, kind, (start + end) * 0.5, spin, Vector3(width, axis.length() * 0.5 + width * 0.54, width), alpha, -1.0)


static func _heart(m: DuelMagic, at: Vector3, r: float, high: float = 0.0) -> void:
	var axes: Basis = Basis(Vector3.UP, m.clock * 5.0)
	var size: Vector3 = Vector3(r, high if high > 0.0 else r, r)
	var phase: float = -2.0 if high > 0.0 else 1.0
	_piece(m, HEART, at, axes, size * Vector3(0.57, 0.90, 0.57), 1.0, phase)
	_piece(m, BODY, at, axes, size, 1.0, phase)
	_piece(m, VEIL, at, axes, size * Vector3(1.32, 1.07, 1.32), 0.52, phase)


## Leave the centre clear for the solid seed. The common gather has just queued its glint.
static func _seed(m: DuelMagic) -> void:
	if m._state != DuelMagic.GATHERING:
		return
	_receive(m._plan)
	if not m._shown.is_empty() and m._shown.back()["shape"] == Brush.STAR:
		m._shown.pop_back()


## Each exchange owns fresh clips. Fit the reaction before the brace starts.
## Mounted and lethal hits keep their own choreography.
static func _receive(plan: DuelExchange) -> void:
	if plan.brace == null or plan.brace.has_meta(&"light"):
		return
	plan.brace.set_meta(&"light", true)
	if plan.crit and plan.outcome == "hit" and not plan.lethal and plan.target.rig.mount == null:
		if plan.spell["form"] == "thundercloud":
			_jolt(plan.reaction)
		elif plan.spell["form"] == "ray":
			_kneel(plan.reaction)
	if plan.outcome == "block" and plan.spell["form"] == "ray" and DuelStyles.is_magic(plan.target.style):
		var brace: DuelClip = plan.brace
		brace.tracks[&"hips"][1][1] = Vector3(0, -0.18, -0.03)
		brace.tracks[&"chest"][1][1] = Vector3(16, 5, 0)
		var arm: Array = brace.tracks[&"hand_l" if plan.target.style == DuelStyles.GRIMOIRE else &"hand_r"]
		arm[1][1] = Vector3(-0.14, -0.22, 0.86)
		arm.insert(2, [DuelClips.BLOCK_LEAD + 0.18, Vector3(-0.12, 0.16, 0.97), DuelClip.OUT])
	if plan.target.style != DuelStyles.GRIMOIRE:
		return
	if plan.outcome == "hit" and not plan.lethal:
		plan.brace.tracks[&"hand_r"][0][1] = Vector3(-0.67, -0.69, -0.18)
		plan.reaction.tracks[&"hand_r"][0][1] = Vector3(-0.65, -0.58, -0.50)
		plan.reaction.tracks[&"weapon"][0][1] = DuelMagicClips._palm(-0.74, 0.46, -0.42, 0.1, 0.2, 0.9)
	var kneeling: bool = plan.outcome == "hit" and plan.crit and not plan.lethal and plan.target.rig.mount == null
	if plan.spell["form"] != "ray" or (plan.outcome != "miss" and not kneeling):
		return
	# Bring the hips over the supporting foot before the toe swings through.
	# The robe follows the hips. Both feet finish under it with a low step.
	var clip: DuelClip = plan.brace if plan.outcome == "miss" else plan.reaction
	var front: Array = clip.tracks[&"foot_l"]
	var rear: Array = clip.tracks[&"foot_r"]
	var hips: Array = clip.tracks[&"hips"]
	front[-2][0] = float(rear[-2][0]) - 0.045
	front[-1][0] = float(rear[-1][0]) - 0.042
	hips[-1][0] = float(front[-1][0]) + 0.012
	hips[-2][1] = Vector3(0.0, -0.026, -0.55 if plan.outcome == "miss" else -0.045)
	front[1][1] = Vector3(0.035, 0.0, -0.53 if plan.outcome == "miss" else 0.20)
	if plan.outcome == "miss":
		# The dodge covers more ground. Push off with the
		# rear foot before the extended leg pulls the pelvis down.
		rear[-2][0] = float(front[-2][0]) + 0.006
		rear[-1][0] = float(front[-1][0]) + 0.009
		hips[-2][0] = float(front[-2][0]) + 0.032
		hips[-1][0] = float(front[-1][0]) - 0.014
		hips.insert(hips.size() - 1, [0.637, Vector3(0.0, 0.040, -0.049), DuelClip.SMOOTH])
	var guard: DuelPose = DuelPose.new()
	DuelMagicClips.guard(plan.target.style, 0.0, guard)
	_return_step(front, guard.foot_l)
	_return_step(rear, guard.foot_r)


## Plant the forward boot, slide the other back and take the weight low.
static func _kneel(c: DuelClip) -> void:
	c.without([&"hips", &"hips_rot", &"chest", &"head", &"stretch", &"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot"])
	c.key(0.045, {&"hips": Vector3(0, -0.14, -0.03), &"hips_rot": Vector3(9, 4, 0), &"chest": Vector3(16, -8, 4), &"head": Vector3(21, 0, 0)}, DuelClip.OUT)
	c.step(&"foot_l", 0.0, 0.08, Vector3(0.04, 0, 0.20), 0.026)
	c.step(&"foot_r", 0.08, 0.21, Vector3(-0.07, 0, -0.31), 0.048)
	c.key(0.20, {&"hips": Vector3(0, -0.413, -0.056), &"hips_rot": Vector3(14, 8, 3), &"chest": Vector3(27, -17, 6), &"head": Vector3(13, 6, 0), &"stretch": 0.90}, DuelClip.IN)
	c.key(0.44, {&"hips": Vector3(0, -0.37, -0.06), &"chest": Vector3(14, -10, 4), &"head": Vector3(-6, 0, 0)})
	c.key(0.68, {&"hips": Vector3(0, -0.083, -0.05), &"hips_rot": null, &"stretch": null})
	c.step(&"foot_l", 0.66, 0.84, null, 0.05)
	c.step(&"foot_r", 0.74, 0.94, null, 0.05)
	c.key(0.93, {&"hips": null, &"chest": null, &"head": null})


## One shoulder takes the first stroke. The return stroke twists the other
## shoulder as the knees give. The soles keep their guard marks throughout.
static func _jolt(c: DuelClip) -> void:
	c.without([&"hips", &"hips_rot", &"chest", &"head", &"stretch", &"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot"])
	c.key(0.034, {&"hips": Vector3(0, -0.04, -0.04), &"hips_rot": Vector3(-5, -8, 4), &"chest": Vector3(-19, -24, 22), &"head": Vector3(-14, 22, -15)}, DuelClip.OUT)
	c.key(0.113, {&"hips": Vector3(0, -0.078, -0.03), &"chest": Vector3(11, 3, 3), &"head": Vector3(14, 0, 4)})
	c.key(0.155, {&"hips": Vector3(0, -0.04, -0.07), &"hips_rot": Vector3(-7, 7, -6), &"chest": Vector3(-12, 25, -20), &"head": Vector3(-16, -21, 14)}, DuelClip.OUT)
	c.key(0.29, {&"hips": Vector3(0, -0.17, -0.03), &"hips_rot": Vector3(12, 0, -5), &"chest": Vector3(24, 6, -8), &"head": Vector3(17, 0, 0)})
	c.key(0.69, {&"hips": null, &"hips_rot": null, &"chest": null, &"head": null})


## Lift vertically before swinging through under the robe. Set the toe down
## over its final mark so even a short fighter clears the ground in transit.
static func _return_step(keys: Array, home: Vector3) -> void:
	var land: Array = keys.pop_back()
	var start: float = keys.back()[0]
	var end: float = land[0]
	var raised: Vector3 = Vector3.UP * 0.039
	keys.append([start + 0.026, (keys[1][1] as Vector3) + raised, DuelClip.OUT])
	keys.append([end - 0.026, home + raised, DuelClip.SMOOTH, 0.014])
	keys.append([end, null, DuelClip.IN])


static func _dip(m: DuelMagic, t: float) -> float:
	if m.spell["form"] != "ray" or not DuelStyles.is_magic(m._plan.target.style):
		return 0.0
	return dip(t)


static func dip(t: float) -> float:
	return 0.19 * smoothstep(0.0, 0.067, t) * (1.0 - smoothstep(0.072, 0.186, t))


## The shared block skips the blow. Keep the last flight alive only at the guard.
static func _watch(m: DuelMagic) -> void:
	if m._plan.outcome != "block" or m._state != DuelMagic.FLYING:
		return
	for act: Dictionary in m._acts:
		if act["name"] == "light_guard":
			return
	var hit: Vector3 = m._plan.struck + Vector3.BACK * 0.14
	m._act("light_guard", {"hit": hit, "at": hit, "sky": _sky(m), "who": null, "way": m.actor.facing(), "wait": m._plan.contact - m._plan.time()}, m._plan.contact - m._plan.time() + 0.36)


static func guard(m: DuelMagic, b: Dictionary, _u: float, delta: float) -> void:
	var t: float = float(b["age"]) - delta - float(b["wait"])
	if m._state == DuelMagic.FLYING or t < -0.001:
		return
	var hit: Vector3 = b["hit"]
	var lift: float = 1.0 - smoothstep(0.04, 0.21, t)
	var form: String = m.spell["form"]
	var over: Vector3 = b["sky"]
	if form == "thundercloud":
		_cloud(m, over, 1.0, lift, 7)
		_fork(m, over, hit, 0.048 * lift, int(t * 32.0))
		_heart(m, hit, 0.095 * lift)
		m.glow(hit, 0.46, lift)
		for side: float in [-1.0, 1.0]:
			var toward: Vector3 = -(b["way"] as Vector3)
			var edge: Vector3 = hit + toward * (0.10 + side * 0.17) + Vector3(0, -0.13 - side * 0.08, 0.34 * side)
			var low: Vector3 = hit + toward * 0.39 + Vector3(0, -0.28, 0.16 * side)
			_fork(m, hit, edge, 0.018 * lift, 2)
			_fork(m, edge, low, 0.014 * lift, 3)
			_fork(m, low, Vector3(low.x + side * 0.19 + toward.x * 0.11, 0.03, low.z), 0.016 * lift, int(t * 41.0), true)
		return
	elif form == "ray":
		if lift < 0.01:
			return
		var base: Vector3 = Vector3(over.x, hit.y - _dip(m, t), over.z)
		_halo(m, over, 0.47 * lift, 0.24, lift)
		_heart(m, base.lerp(over, 0.5), 0.081 * lift, (over.y - base.y) * 0.50)
		_piece(m, BODY, over, Basis.IDENTITY, Vector3.ONE * 0.12 * lift)
		for i: int in range(4):
			var ray: Vector3 = Vector3.UP.rotated(Vector3.BACK, i * PI / 2.0 + m.clock * 2.2)
			_line(m, GOLD, over + ray * 0.08 * lift, over + ray * 0.24 * lift, 0.022 * lift)
		for i: int in range(5):
			var along: float = (0.06 + t * 5.6) * (1.0 - 0.095 * i)
			var out: Vector3 = -(b["way"] as Vector3).rotated(Vector3.UP, (i - 2) * 0.62)
			out.y = -0.39 - 0.27 * along
			var tip: Vector3 = base + out * along + Vector3.UP * (0.035 + 0.036 * i)
			tip.x += (0.10 if i % 2 else -0.33) * (1.0 - smoothstep(0.0, 0.14, t))
			var root: Vector3 = tip - out * 0.24 * lift + Vector3.UP * 0.41 * (1.0 - smoothstep(0.0, 0.08, t))
			_line(m, GOLD, root, tip, 0.036 * lift)
		m.glow(base, 0.32 * lift, lift)
		return
	for i: int in range(5):
		var out: Vector3 = -(b["way"] as Vector3).rotated(Vector3.BACK, (i - 2) * 0.76)
		var tip: Vector3 = hit + out * (0.34 + t * 1.64)
		_line(m, GOLD, hit.lerp(tip, t * 4.0), tip, 0.026 * lift)
		_star(m, tip, 0.074 * lift, t + i)


## Give a mounted fighter room under the cloud or sun.
static func _sky(m: DuelMagic) -> Vector3:
	var over: Vector3 = m._plan.flight[0].origin
	if m._plan.target.rig.mount != null:
		over += Vector3.UP * 0.23 - m.actor.facing() * 0.17
	if m.spell["form"] == "ray":
		if m._plan.outcome == "miss":
			over -= m.actor.facing() * 0.17
		elif m._plan.outcome == "block":
			over.x = m._plan.struck.x
			over.z = m._plan.struck.z
	return over


static func strike(m: DuelMagic, b: Dictionary) -> void:
	# Replace the flat contact glint queued by land with a spray of solid points.
	if not m._puffs.is_empty() and m._puffs.back()["shape"] == Brush.STAR and m._puffs.back()["at"] == b["hit"]:
		m._puffs.pop_back()
	var crit: bool = m._plan.crit and b["who"] != null
	b["crit"] = crit
	b["sky"] = _sky(m)
	# Land has already placed a flash here. Keep a single pool of light so
	# the eyes and the sunward side of the costume retain their colour.
	if not m._flashes.is_empty() and float(m._flashes.back()["age"]) == 0.0 and m._flashes.back()["life"] in [0.10, 0.12]:
		m._flashes.pop_back()
	if m.spell["form"] == "ray" and b["who"] == null:
		b["at"] = (b["at"] as Vector3) - m.actor.facing() * 0.22
		b["hit"] = (b["hit"] as Vector3) - m.actor.facing() * 0.22
	for i: int in range(10):
		var dir: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 10.0 + 0.2)
		dir.z = m.rng.randf_range(-0.55, 0.65)
		m.puff(Brush.SPARK, (b["hit"] as Vector3) + dir * 0.16, dir * 1.95, 0.028, 0.19, {"long": 6.2, "drag": 6.0})
	m._sparks(b, 30 if crit else 18, 1.25)
	m._flash(b["hit"], 0.51 if crit else 0.43, 0.19)
	if m._stage_clock != null and b["who"] != null and m.spell["form"] != "stars":
		m.hold = _pulse.bind(m._stage_clock, m.sky, m._stage_clock._real_clock)
	match m.spell["form"]:
		"thundercloud":
			m._act("stroke", b, 0.48)
			m._act("arcs", b, 0.78)
		"ray":
			m._act("column", b, 0.82)
		"stars":
			b["size"] = m._size
			b["reach"] = _reach(m._plan.flight[0].origin.distance_to(m._plan.flight[1].origin))
			m._act("glitter", b, 0.78)


## Only the sky shader follows the theatre's second clock through
## impact. No particles, acts, poses or flight positions advance in the stop.
static func _pulse(stage: DuelTheatre, ink: ShaderMaterial, start: float) -> void:
	if stage._freeze <= 0.0 or not stage._active:
		ink.set_shader_parameter("held", 0.0)
		return
	ink.set_shader_parameter("held", stage._real_clock - start)


## A broken leader with a hot centre. All shells take the same bends.
static func _fork(m: DuelMagic, start: Vector3, end: Vector3, r: float, seed: int, violet: bool = false) -> void:
	var axis: Vector3 = end - start
	if r < 0.0005 or axis.length_squared() < 0.00001:
		return
	var axes: Basis = Basis(DuelPose.aim(axis.normalized(), Vector3.BACK)) * Basis(Vector3.UP, 0.22 * sin(m.clock * 8.0))
	var at: Vector3 = (start + end) * 0.5
	var h: float = axis.length() * 0.5
	var phase: float = seed * 2.13
	if r > 0.019:
		_piece(m, CHANNEL, at, axes, Vector3(r * 0.48, h, r * 0.48), 1.0, phase)
	_piece(m, STATIC_ARC if violet else ARC, at, axes, Vector3(r, h, r), 1.0, phase)
	if r > 0.019:
		_piece(m, CORONA, at, axes, Vector3(r * 1.48, h, r * 1.48), 0.36, phase)


static func _cloud(m: DuelMagic, at: Vector3, size: float, alpha: float, count: int = 10) -> void:
	if alpha < 0.01 or size < 0.01:
		return
	var heart: Vector3 = Vector3(0.16 * sin(m.clock * 21.0 + at.x), -0.18, 0.03)
	for i: int in range(count):
		var a: float = i * 2.4 + at.x * 0.72 + m.clock * (2.9 if i % 2 else -1.64)
		var d: float = sqrt(float(i) / count)
		var off: Vector3 = Vector3(cos(a) * 0.45 * d, 0.048 - 0.09 * d + 0.058 * sin(a * 2.0), sin(a) * 0.24 * d)
		var r: float = (0.29 - d * 0.11 + 0.052 * cos(i * 5.0)) * size
		_piece(m, CLOUD, at + off * size, Basis(Vector3.UP, a), Vector3(1.49, 0.68, 1.0) * r, alpha, float(i) + at.x)
		var light: Vector3 = (heart - off) * size + Vector3.ONE * 0.5
		m._plume_mm.set_instance_color(m._plumes - 1, Color(light.x, light.y, light.z))


static func _bank(over: Vector3, side: float, split: float) -> Vector3:
	return over + Vector3(side * split, side * 0.094 - 0.05, -side * 0.21)


static func _banks(m: DuelMagic, over: Vector3, open: float, split: float, alpha: float) -> void:
	_cloud(m, _bank(over, -1.0, split), 1.05 * open, alpha, 7)
	_cloud(m, _bank(over, 1.0, split), 0.74 * open, alpha, 6)


static func storm(m: DuelMagic, _delta: float, grown: float) -> void:
	_seed(m)
	var at: Vector3 = m.place()
	var seed: int = int(m.clock * 17.0)
	if m._state == DuelMagic.GATHERING:
		var clear: float = smoothstep(0.08, 0.41, (at.x - m.actor.bone("chest").x) * m.actor.facing().x)
		clear *= smoothstep(-0.19, 0.06, at.y - m.actor.bone("chest").y)
		if clear < 0.03:
			_fork(m, at, at + Vector3(0.068, 0.082, 0.0), 0.009 * grown, seed)
			return
		grown *= clear
		var high: Vector3 = at + (m.actor.facing() * 0.13 + Vector3.UP * 0.36) * grown
		_cloud(m, high, grown * 0.48, grown)
		_fork(m, at, high, 0.028 * grown, seed)
		_fork(m, at, high - Vector3.RIGHT * 0.16 * grown, 0.015 * grown, seed + 2)
		_heart(m, at, m._size * grown * 0.38)
		return
	_watch(m)
	var u: float = m._progress()
	var over: Vector3 = _sky(m)
	var open: float = smoothstep(0.0, 0.53, u)
	var split: float = 0.54 * smoothstep(0.19, 0.76, u)
	if m._plan.crit:
		_banks(m, over, open, split, open)
	else:
		_cloud(m, over, open, open, 7 if m._plan.outcome == "block" else 11)
	if u < 0.48:
		var from: Vector3 = m.actor.focus()
		_fork(m, from.lerp(over, smoothstep(0.21, 0.48, u)), from.lerp(over, smoothstep(0.0, 0.25, u)), 0.027, seed)
	var tip: Vector3 = over.lerp(m._plan.flight[1].origin, 0.19 + 0.81 * smoothstep(0.74, 1.0, u))
	m._at = tip
	if m._plan.crit:
		for side: float in [-1.0, 1.0]:
			var root: Vector3 = _bank(over, side, split)
			_fork(m, root, tip + Vector3.RIGHT * side * split * (1.0 - smoothstep(0.73, 1.0, u)), open * 0.041, seed + int(side))
			_fork(m, root, root + Vector3(side * 0.25, -0.29, 0.11) * open, open * 0.013, seed, true)
		return
	_fork(m, over, tip, open * 0.034, seed)
	for side: float in [-1.0, 1.0]:
		_fork(m, over, over + Vector3(0.34 * side, -0.33, 0.11) * open, open * 0.012, seed + 1)


static func stroke(m: DuelMagic, b: Dictionary, u: float, _delta: float) -> void:
	var hit: Vector3 = b["hit"]
	var over: Vector3 = b["sky"]
	var crit: bool = b["crit"]
	var flash: float = 1.0 - smoothstep(0.18, 0.41, u)
	var mist: float = 1.0 - smoothstep(0.19, 0.93, u)
	var high: Vector3 = over + Vector3.UP * u * 0.15
	if crit:
		_banks(m, high, 1.0 + u * 0.28, 0.54 + u * 0.27, mist)
	else:
		_cloud(m, high, 1.0 + u * 0.30, mist, 11)
	if flash <= 0.0:
		return
	var pulse: int = int(u * 12.0)
	if not crit:
		_fork(m, over, hit, 0.049 * flash, 3 + pulse)
	for side: float in [-1.0, 1.0]:
		var root: Vector3 = _bank(high, side, 0.54 + u * 0.27) if crit else over
		if crit:
			_fork(m, root, hit, 0.046 * flash, int(side * 2) + pulse)
		var elbow: Vector3 = root.lerp(hit, 0.34)
		_fork(m, elbow, hit + Vector3(side * 0.49, -0.12, 0.02), 0.014 * flash, int(side * 7) + pulse, true)
		_fork(m, elbow, root + Vector3(side * 0.42, -0.49, 0.12), 0.009 * flash, int(side * 11) + pulse, true)
	_heart(m, hit, 0.065 * flash)



static func arcs(m: DuelMagic, b: Dictionary, u: float, _delta: float) -> void:
	var foot: Vector3 = (b["at"] as Vector3) + Vector3(0, 0.044, 0.12)
	for i: int in range(3):
		var mark: Vector3 = foot + Vector3(0.22 * (i - 1), 0, 0.10 * sin(4.1 * i))
		m.mark(Brush.SCORCH, mark, 0.35, u, 0.77)
	if b["crit"] and u >= 0.15 and u < 0.26:
		_fork(m, b["hit"], foot, 0.018, int(u * 51.0))
		m.glow(foot, 0.46, 0.90)
		_fork(m, foot, foot + Vector3(-0.46, 0.24, 0.09), 0.023, int(u * 36.0))
		_fork(m, foot, foot + Vector3(0.46, 0.19, 0.06), 0.023, int(u * 39.0))
	if u < 0.15:
		_fork(m, b["hit"], foot, 0.021, 7)
	for i: int in range(1 if u < 0.19 else 3):
		var a: float = i * 2.25 + u * 1.4
		var reach: float = (0.82 if b["crit"] else 0.53) + 0.16 * sin(i + u * 13.0)
		_fork(m, foot, foot + Vector3(cos(a), 0.06, sin(a)) * reach, 0.013 * (1.0 - u * u), i + int(u * 12.0), true)


static func _halo(m: DuelMagic, at: Vector3, r: float, tilt: float, alpha: float = 1.0) -> void:
	var axes: Basis = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, m.clock * 2.2)
	for side: float in [0.0, PI]:
		_piece(m, CROWN, at, axes * Basis(Vector3.UP, side), Vector3.ONE * r, alpha)


static func _sun(m: DuelMagic, at: Vector3, r: float) -> void:
	_heart(m, at, r)
	for i: int in range(8):
		var ray: Vector3 = Vector3.UP.rotated(Vector3.BACK, i * PI / 4.0 + m.clock * 2.2)
		_line(m, GOLD, at + ray * r * 0.83, at + ray * r * (2.15 if i % 2 else 1.52), r * 0.14)


static func _shaft(m: DuelMagic, over: Vector3, fall: float, width: float, crit: bool) -> void:
	_halo(m, over, 0.47 * sqrt(width), 0.24)
	if fall >= 0.035:
		_heart(m, over + Vector3.DOWN * fall * 0.5, width * 0.108, fall * 0.54)
	_sun(m, over + Vector3.BACK * 0.105, 0.128 * width)
	m.glow(over, 0.43 * width, 0.75)
	if fall < 0.035:
		return
	for side: float in [-1.0, 1.0]:
		var spacing: float = 0.235 if m._plan.outcome != "hit" else 0.33
		var start: Vector3 = over + Vector3(side * spacing, 0, 0.045) * width
		if m._plan.outcome == "block":
			start -= m.actor.facing() * width * 0.14
		var tip: Vector3 = start + Vector3.DOWN * fall * 0.97
		_line(m, GOLD, start, tip, 0.036 * width)
		_line(m, GOLD, tip + Vector3.UP * minf(0.27, fall * 0.56), tip + Vector3.DOWN * 0.04, 0.052 * width)
		if crit:
			_line(m, GOLD, over + Vector3.RIGHT * side * 0.64 * width, tip + Vector3.RIGHT * side * 0.26 * width, 0.028 * width)


static func sun(m: DuelMagic, _delta: float, grown: float) -> void:
	_seed(m)
	if m._state == DuelMagic.GATHERING:
		_sun(m, m.place(), m._size * grown * 0.86)
		_halo(m, m.place(), m._size * grown * 1.38, 0.94 + 0.48 * sin(m.clock * 4.0))
		return
	_watch(m)
	var u: float = m._progress()
	var over: Vector3 = _sky(m)
	var open: float = smoothstep(0.04, 0.57, u)
	# Let the lamp rise with the sun, then ride the foot of the descending column.
	var fall: float = (over.y - m._plan.struck.y) * smoothstep(0.47, 1.0, u)
	if m._plan.outcome == "block":
		fall = (over.y - m._plan.struck.y) * smoothstep(0.57, 1.0, u) * 0.93
	if u < 0.43:
		m._at = m.actor.focus().lerp(over, smoothstep(0.0, 0.43, u)) + Vector3.UP * sin(u * 7.3) * 0.26
		_sun(m, m.place(), 0.095 * (1.0 + 0.35 * smoothstep(0.30, 0.43, u)))
		_halo(m, over, 0.47 * sqrt(open), 0.24, 0.74)
		return
	m._at = over + Vector3.DOWN * fall
	_shaft(m, over, fall, open, m._plan.crit)


static func column(m: DuelMagic, b: Dictionary, u: float, delta: float) -> void:
	var foot: Vector3 = b["at"]
	var over: Vector3 = b["sky"]
	var crit: bool = b["crit"]
	if crit:
		foot = DuelMagic._ground_of(b)
		over.z -= 0.18 * smoothstep(0.0, 0.18, u)
	var w: float = 1.0 - smoothstep(0.025, 0.171, u)
	var spill: float = 1.0 - smoothstep(0.19, 0.42, u)
	if spill > 0.01:
		if w > 0.01:
			_shaft(m, over, over.y, w, crit)
		var radius: float = lerpf(0.12, 0.36 if b["who"] == null else 0.71, smoothstep(0.0, 0.24, u))
		_halo(m, foot + Vector3.UP * 0.046, radius, 0.0, spill)
		m.glow(foot, radius * 1.6, spill)
		if w <= 0.01:
			for i: int in range(7):
				var a: float = i * 2.4
				var drop: float = clampf((u - 0.145) * 5.5 - 0.056 * (i % 3), 0.0, 1.0)
				var tip: Vector3 = over + Vector3(cos(a) * 0.21, -over.y * drop, sin(a) * 0.22)
				_line(m, GOLD, tip, tip + Vector3.UP * minf(over.y * drop, 0.48 + 0.25 * sin(a)), 0.026 * spill)
		for i: int in range(m._count(54.0 * w, delta)):
			var off: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, m.rng.randf() * TAU) * 0.22
			m.puff(Brush.SPARK, over + off, Vector3.DOWN * 3.6, 0.011, 0.32, {"long": 8.0})
	if crit:
		var turn: float = 1.0 - pow(1.0 - clampf(u / 0.33, 0.0, 1.0), 2.0)
		var rim: Vector3 = foot + Vector3.UP * lerpf(0.56, 0.06, turn)
		_halo(m, rim, 0.51 + 0.13 * turn, 0.11 * (1.0 - turn), 1.0 - smoothstep(0.22, 0.42, u))
		var rise: float = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.20, 0.39, u))
		for i: int in range(8):
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
			_line(m, GOLD, foot + out * 0.34, foot + out * (0.34 + 0.32 * rise) + Vector3.UP * rise * (0.67 if i % 2 else 0.38), 0.041 * sqrt(rise))
	for i: int in range(10):
		var a: float = i * 2.4
		var t: float = clampf(u * 1.31 - 0.025 * i, 0.0, 1.0)
		var drift: Vector3 = Vector3(cos(a) * (0.22 + t * 0.52) + sin(a + t * 8.0) * 0.14, (1.24 + 0.22 * sin(i * 7.1)) * (1.0 - t), 0.16 + 0.38 * sin(a))
		var axes: Basis = Basis(Vector3.BACK, a + sin(t * 7.0)) * Basis(Vector3.UP, a + t * 6.0)
		_piece(m, FEATHER, foot + drift, axes, Vector3(0.034, 0.103, 0.027) * sin(t * PI))


static func _star(m: DuelMagic, at: Vector3, r: float, angle: float) -> void:
	var axes: Basis = Basis(Vector3.BACK, angle) * Basis(Vector3.RIGHT, 1.57 + 0.34 * sin(m.clock * 6.0 + angle))
	_piece(m, STAR, at, axes, Vector3(r, r, r * 1.32))
	if r > m._size * 1.01:
		_heart(m, at, r * 0.26)
	else:
		_piece(m, HEART, at, axes, Vector3.ONE * r * 0.23)


## A curved strand from one star to the next. Both ends taper into their settings.
static func _silk(m: DuelMagic, start: Vector3, end: Vector3, r: float, bend: float) -> void:
	var axis: Vector3 = end - start
	if axis.length_squared() < 0.00001:
		return
	var axes: Basis = Basis(DuelPose.aim(axis.normalized(), Vector3.BACK))
	_piece(m, THREAD, start.lerp(end, 0.5), axes, Vector3(r, axis.length() * 0.5, r), 1.0, bend)


static func _reach(travelled: float) -> float:
	return clampf(travelled, 0.0, 1.34)


static func stars(m: DuelMagic, delta: float, grown: float) -> void:
	_seed(m)
	_watch(m)
	var u: float = m._progress()
	var r: float = m._size * grown
	var at: Vector3 = m.place()
	if m._state == DuelMagic.GATHERING:
		var last: Vector3 = at
		for i: int in range(6):
			var a: float = m.clock * 4.6 - i * 1.12
			var p: Vector3 = at + Vector3(cos(a), 0.83 * sin(a), 0.62 * cos(a + 0.8)) * r * i * 0.35
			_silk(m, last, p, r * 0.12, 0.32)
			_star(m, p, r * (0.86 if i == 0 else 0.45), sin(a) * 0.23)
			last = p
		return
	# The thread opens in two at release. On a miss keep the train above the duck.
	var swing: float = sin(PI * u)
	var miss: bool = m._plan.outcome == "miss"
	at.y += (0.085 if miss else 0.21) * swing
	if m._plan.outcome == "hit":
		at += Vector3.BACK * 0.18 * smoothstep(0.61, 1.0, u)
	m._at = at
	var distance: float = m._plan.flight[0].origin.distance_to(m._plan.flight[1].origin)
	var travelled: float = u * distance if m._state == DuelMagic.FLYING else distance + m._since * m._speed.length()
	var reach: float = _reach(travelled) * grown
	var spread: float = smoothstep(0.0, 0.75, reach) * grown
	var side: float = m.actor.facing().x
	if m._plan.crit and m._plan.outcome == "hit" and u > 0.38:
		var center: Vector3 = m._plan.target.bone("hips")
		center.y = m._plan.struck.y
		_constellation(m, center, at, side, smoothstep(0.38, 0.97, u), 1.0, false)
		_star(m, at, r, 0.22)
		return
	for strand: float in [-1.0, 1.0]:
		var last: Vector3 = at
		for i: int in range(1, 4):
			var t: float = float(i) / 3.0
			var a: float = t * 3.8 + u * 2.2
			var p: Vector3 = at - m._way() * reach * t
			if m._state == DuelMagic.FLYING:
				var past: float = maxf(0.0, u - reach * t / maxf(distance, 0.001))
				var follow: float = 1.0 - smoothstep(0.28, 0.64, u)
				p.y += (sin(past * PI) - swing) * (0.085 if miss else 0.21) * follow
			p.y += spread * (strand * sin(a) * (0.052 if miss else 0.19) + (0.073 * t if miss else -t * 0.14))
			p.z += strand * cos(a) * spread * 0.29
			_silk(m, last, p, r * (0.24 - t * 0.15), strand * side * (0.23 if miss else 0.38) * sin(a - 0.7))
			if (i % 2 == 0) == (strand > 0.0) or i == 3:
				_star(m, p, r * (0.78 - t * 0.34), 0.25 * sin(a + u))
			last = p
	_star(m, at, r * (0.88 if miss else 1.11), 0.23 * sin(u * TAU))
	m.glow(at, 0.31 * grown, 0.65)
	for i: int in range(m._count(78.0, delta)):
		m.puff(Brush.SPARK, at + m.anywhere() * 0.16, m.anywhere() * 0.32, 0.014, 0.35, {"rise": -1.7})


## The leader bites first. The stars still in flight sweep round the far
## side in order, leaving the face open between the two upper points.
const POINTS: Array[Vector2] = [
	Vector2(-0.38, 0.24), Vector2(0.44, -0.21), Vector2(-0.30, -0.31)
]


## The two strands fan out before the stop. Cross the six points in
## front of the chest on the damage frame and carry them with the hips.
const SKY: Array[Vector2] = [
	Vector2(-0.65, 0.06), Vector2(-0.28, 0.33), Vector2(0.39, 0.32),
	Vector2(0.61, -0.13), Vector2(0.17, -0.51), Vector2(-0.49, -0.44)
]


static func _constellation(m: DuelMagic, center: Vector3, at: Vector3, side: float, spread: float, fade: float, closed: bool) -> void:
	var tips: Array[Vector3] = []
	for i: int in range(6):
		var out: Vector3 = Vector3((SKY[i].x * 0.88 - 0.078) * side, SKY[i].y * 0.84 - 0.035, 0.32 + 0.08 * sin(i * 2.1))
		var start: Vector3 = at + Vector3(-side * (0.22 + 0.17 * i), 0.17 * sin(i * 2.8), 0.23 * cos(i * 3.1))
		var tip: Vector3 = start.lerp(center + out, spread)
		tip.y += sin(spread * PI) * (0.07 if i < 3 else -0.17)
		tips.append(tip)
		_star(m, tip, (0.058 + 0.042 * spread) * fade, sin(i * 1.6) * 0.3)
		if not closed:
			_silk(m, at, tip, 0.021 * (1.0 - spread * 0.62), side * (0.46 if i < 3 else -0.46))
	if closed:
		for i: int in range(6):
			_silk(m, tips[i], tips[(i + 1) % 6], 0.010 * fade, 0.09 * side)
			_line(m, GOLD, tips[i], tips[(i + 2) % 6], 0.016 * fade)


static func glitter(m: DuelMagic, b: Dictionary, u: float, delta: float) -> void:
	var hit: Vector3 = b["hit"]
	var crit: bool = b["crit"]
	var side: float = (b["way"] as Vector3).x
	var fade: float = 1.0 - smoothstep(0.07, 0.31, u)
	var center: Vector3 = DuelMagic._ground_of(b)
	center.y = hit.y
	if crit:
		_constellation(m, center, hit, side, 1.0, 1.0 - smoothstep(0.28, 0.52, u), true)
		_star(m, hit, 0.095 * fade, 0.22)
	else:
		_braid(m, b, hit, center, side, u, fade)
	for i: int in range(m._count(138.0 * (1.0 - u), delta)):
		var off: Vector3 = m.anywhere() * 0.57
		m.puff(Brush.STAR, hit + off, Vector3.DOWN * 0.67, 0.034, 0.41, {"rise": -2.5})
		m.puff(Brush.SPARK, hit + off, Vector3.DOWN * 0.82, 0.011, 0.46, {"rise": -2.8, "long": 2.3})


static func _braid(m: DuelMagic, b: Dictionary, hit: Vector3, center: Vector3, side: float, u: float, fade: float) -> void:
	var tips: Array[Vector3] = []
	var size: float = b["size"]
	_star(m, hit, size * fade, 0.22)
	_line(m, GOLD, hit + Vector3(-side * 0.48, -0.17, 0.0), hit + Vector3(side * 0.12, 0.055, 0.0), 0.03 * fade)
	for i: int in range(3):
		var t: float = minf(1.0, float(i + 1) / 3.0)
		var strand: float = -1.0 if i % 2 == 0 else 1.0
		var a: float = t * 3.8 + 2.2
		var start: Vector3 = hit - (b["way"] as Vector3) * t * float(b["reach"])
		start += Vector3(0, strand * sin(a) * 0.19 - t * 0.14, strand * cos(a) * 0.29)
		var delay: float = i * 0.022
		var curl: float = smoothstep(delay, delay + 0.17, u)
		var out: Vector3 = Vector3(side * POINTS[i].x, POINTS[i].y, -0.24)
		var tip: Vector3 = start.lerp(center + out, curl)
		tip.y += strand * sin(curl * PI) * 0.16
		tip.z -= sin(curl * PI) * 0.38
		var lit: float = (1.0 - smoothstep(0.36, 0.66, u))
		tips.append(tip)
		_star(m, tip, (0.096 + 0.009 * cos(a)) * lit, 0.25 * sin(a + u * 9.0))
		var blade: float = smoothstep(0.37, 0.97, curl) * lit
		_line(m, GOLD, tip, center - out * 0.57 + Vector3.FORWARD * 0.38, 0.022 * blade)
	# Hold the braid through contact. The two strands peel away separately.
	for strand: float in [-1.0, 1.0]:
		var last: Vector3 = hit
		for j: int in range(3):
			var frac: float = float(j + 1) / 3.0
			var a: float = frac * 3.8 + 2.2
			var point: Vector3 = hit - (b["way"] as Vector3) * frac * float(b["reach"])
			point += Vector3(0, strand * sin(a) * 0.19 - frac * 0.14, strand * cos(a) * 0.29)
			var open: float = smoothstep(j * 0.022, j * 0.022 + 0.17, u)
			if (j == 1) == (strand > 0.0):
				point = tips[j]
			else:
				point = point.lerp(tips[j], open)
			_silk(m, last, point, size * (0.24 - frac * 0.15) * (1.0 - open), strand * side * 0.38 * sin(a - 0.7))
			last = point
