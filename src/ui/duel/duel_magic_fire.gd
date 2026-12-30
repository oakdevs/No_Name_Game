extends RefCounted
## Fire runs through the same hands and clock as every spell. All lengths here are in metres.

const Brush = DuelMagicSprites.Shape


## Only a ward catches the stone in midair. A direct hit finishes at the
## forward boot, where the exchange pauses and the rim starts rising.
static func destination(m: DuelMagic) -> Vector3:
	var plan: DuelExchange = m._plan
	var ahead: Vector3 = m.actor.facing()
	if m.spell["path"] == DuelSpells.SKY:
		var radius: float = m._size * 1.55
		if plan.outcome == "block":
			return plan.struck - ahead * radius + Vector3.UP * radius * 0.39
		return landing(m) + Vector3.UP * radius * 0.86
	if m.spell["path"] == DuelSpells.GROUND:
		return plan.struck - Vector3.UP * 0.37 - ahead * 0.025
	return plan.struck - ahead * m._size * 1.13


static func landing(m: DuelMagic) -> Vector3:
	var at: Vector3 = m._plan.flight[1].origin
	var miss: bool = m._plan.outcome == "miss"
	if m.spell["path"] == DuelSpells.SKY:
		at = m._plan.target.position - m.actor.facing() * (0.53 if miss else 0.21)
	elif m._plan.outcome == "block":
		at = destination(m)
	elif m.spell["path"] == DuelSpells.GROUND:
		at = m._plan.target.position - m.actor.facing() * (0.29 if miss else 0.015)
	return Vector3(at.x, 0.0, at.z)


static func flight(m: DuelMagic, planned: Vector3) -> Vector3:
	var t: float = m._progress()
	var plan: DuelExchange = m._plan
	if m.spell["path"] == DuelSpells.SKY:
		var start: Vector3 = plan.flight[0].origin + Vector3.UP * 0.06
		if plan.outcome == "miss":
			start -= m.actor.facing() * 0.25
		var at: Vector3 = start.lerp(destination(m), t * (0.18 + 0.82 * t))
		if plan.outcome == "hit":
			at -= m.actor.facing() * sin(t * PI) * (0.18 if plan.crit else 0.12)
		return at
	if m.spell["path"] == DuelSpells.GROUND:
		var front: float = t + 0.91 * t * (1.0 - t) if plan.outcome == "miss" else t
		return plan.flight[0].origin.lerp(landing(m), front)
	if plan.outcome == "miss":
		return planned + Vector3.UP * 0.18 * smoothstep(0.1, 0.91, t)
	if plan.outcome == "block":
		return plan.flight[0].origin.lerp(destination(m), t)
	return planned


static func yield_distance(time: float) -> float:
	return 0.087 * smoothstep(-0.015, 0.07, time) * (1.0 - smoothstep(0.07, 0.28, time))


## Each exchange owns fresh clips. Shape the first recoil key before the
## solver samples it so feet, hands and cape all follow the same motion.
static func prepare(plan: DuelExchange) -> void:
	# Use the existing low windup for the ground wave and the high one
	# for falling stone. Preserve the solved release and every foot key.
	if not plan.crit and DuelMagicClips.has_shaft(plan.attacker.style) and plan.spell["path"] != DuelSpells.BOLT:
		var low: bool = plan.spell["path"] == DuelSpells.GROUND
		if low != plan.attacker.other_way:
			var source: DuelClip = DuelMagicClips.attack(plan.attacker.style, false, plan.contact - plan.release, Vector2.ZERO, low)
			for channel: StringName in [&"weapon", &"hand_r"]:
				var keys: Array = plan.attack.tracks[channel]
				var windup: Array = []
				for key: Array in source.tracks[channel]:
					if key[0] < source.time_of(&"release") - 0.07:
						windup.append(key.duplicate())
				for key: Array in keys:
					if key[0] >= plan.release - 0.04:
						windup.append(key)
				keys.assign(windup)
	if plan.target.rig.mount != null or plan.lethal:
		return
	if plan.outcome == "block":
		for key: Array in plan.brace.tracks.get(&"hips", []):
			if key[1] is Vector3 and absf(key[0] - DuelClips.BLOCK_LEAD - 0.06) < 0.05:
				key[1] += Vector3(0.0, -0.032, -0.047)
		return
	if plan.spell["path"] == DuelSpells.BOLT:
		return
	if plan.outcome == "miss":
		return
	var sky: bool = plan.spell["path"] == DuelSpells.SKY
	if sky and DuelStyles.is_magic(plan.target.style):
		# Yield under the passing shell before the ground impulse takes over.
		for channel: StringName in [&"hips", &"hand_l", &"hand_r"]:
			for key: Array in plan.brace.tracks.get(channel, []):
				if key[1] is Vector3 and absf(key[0] - 0.16) < 0.01:
					key[1] += Vector3(0.0, -0.065, -0.032) if channel == &"hips" else Vector3(0.0, -0.18, -0.15)
	for channel: StringName in [&"hips", &"chest", &"head"]:
		var keys: Array = plan.reaction.tracks.get(channel, [])
		if keys.is_empty() or not keys[0][1] is Vector3 or keys[0][0] <= 0.022:
			continue
		var value: Vector3 = keys[0][1]
		if channel == &"hips":
			value.y = -0.114 if sky else -0.085
		else:
			value.x = -6.0 if sky else 7.0
		keys.insert(0, [0.022, value, DuelClip.OUT])
	if DuelStyles.is_magic(plan.target.style):
		for hand: StringName in [&"hand_l", &"hand_r"]:
			var keys: Array = plan.reaction.tracks.get(hand, [])
			if not keys.is_empty() and keys[0][1] is Vector3 and keys[0][0] > 0.035:
				var low: Vector3 = keys[0][1]
				low.y = -0.56
				low.z = 0.23
				keys.insert(0, [0.028, low, DuelClip.OUT])


static func gather(m: DuelMagic, size: float) -> void:
	var spin: float = m.clock * 6.0
	if m.spell["path"] == DuelSpells.GROUND:
		var reach: float = m.place().y * smoothstep(0.0, m._size, size)
		for i: int in range(3):
			var axis: Vector3 = (Vector3.DOWN + m.actor.facing() * (0.19 + 0.08 * sin(spin + i))).normalized()
			m.volume.tongue(m.place(), axis, reach * (0.92 + 0.08 * sin(spin + i)), size * 0.61, size * 0.75, spin + 2.1 * i)
		var foot: Vector3 = m.place() - Vector3.UP * m.place().y + m.actor.facing() * reach * 0.19
		m.volume.lamp(foot, size * 4.6)
		m.volume.burn(m.place(), size * 0.69, spin)
		return
	var stone: bool = m.spell["form"] == "rock"
	if stone:
		size *= 0.83
		for i: int in range(7):
			var a: float = i * 2.4 + spin
			var offset: Vector3 = Vector3(cos(a), sin(i * 4.1) * 0.68, sin(a))
			m.volume.rock(m.place() + offset * size * 1.23, Vector3(0.66, 0.52, 0.41) * size, a, 0.55, -offset.normalized())
	m.volume.burn(m.place(), size, spin, 1.0, Vector3.UP)
	for i: int in range(3):
		m.volume.tongue(m.place(), Vector3.UP, size * 1.74, size * 0.35, size, spin + TAU * i / 3.0)


static func comet(m: DuelMagic, delta: float, grown: float, stone: bool) -> void:
	var size: float = m._size * grown * (1.55 if stone else 1.09)
	if m._state == DuelMagic.GATHERING:
		gather(m, size * (0.63 if stone else 0.85))
		return
	var at: Vector3 = m.place()
	var back: Vector3 = -m._way()
	if stone:
		var t: float = m._progress()
		var signal_at: Vector3 = m.actor.focus()
		var signal_heat: float = 1.0 - smoothstep(0.1, 0.38, t)
		for j: int in range(3):
			m.volume.tongue(signal_at + Vector3.UP * t * 2.6, (Vector3.UP + m.actor.facing() * 0.32).normalized(), 0.83, 0.063, 0.035, j * 2.1, signal_heat)
		m.glow(at - Vector3.UP * 0.16, 0.76, signal_heat * 0.84)
		size *= 0.67 + 0.33 * smoothstep(0.0, 0.68, t)
		if size < 0.01:
			return
		back = (m._plan.flight[0].origin + Vector3.UP * 0.06 - destination(m)).normalized()
	var length: float = size * (4.9 if stone else 6.3) * smoothstep(0.0, 0.26, m._progress())
	var spin: float = m.clock * (4.1 if stone else 8.0)
	if stone:
		m.volume.rock(at, Vector3(1.04, 1.14, 0.96) * size, spin, 1.0, -back, true)
	m.volume.burn(at, size, spin, 1.0, back, stone, 1.0 if stone else 0.925)
	for i: int in range(9):
		var a: float = spin * (0.69 + 0.33 * sin(i)) + i * 2.4
		var reach: float = length * (0.57 + 0.27 * sin(i * 4.9 + spin) + 0.18 * cos(i))
		if stone:
			m.volume.tongue(at, back, reach, size * (0.38 + 0.11 * cos(i * 3.5)), size * 0.77, a)
		else:
			var root: Vector3 = at - back * size * (0.46 + 0.26 * sin(i))
			m.volume.streamer(root, back, reach + size, size * (0.32 + 0.092 * sin(i)), size * (0.65 + 0.24 * cos(i)), a, 0.91)
			if i % 2 == 0:
				var age: float = fposmod(m.clock * 4.3 + i * 0.37, 1.0)
				var tip: Vector3 = at + back * length * (0.35 + 0.53 * age) + DuelMagicVolume.frame(back, a).x * size * (0.48 + age * 0.56)
				m.volume.streamer(tip, back, reach * 0.41, size * 0.24 * sin(age * PI), size * 0.23, a, 1.0 - age * age)
	for i: int in range(m._count(86.0 if stone else 71.0, delta)):
		var point: Vector3 = at + back * (size * 1.72 + 0.095 * i) + m.anywhere() * size * 0.79
		m.volume.trail(point, size * m.rng.randf_range(0.73, 1.31), m.anywhere() * (0.19 if stone else 0.38), m.rng.randf() * TAU)
		m.puff(Brush.SPARK, at + m.anywhere() * size, -back * 1.6 + m.anywhere(), 0.014, 0.27, {"long": 4.0})


static func deflected(m: DuelMagic, b: Dictionary, u: float) -> void:
	var way: Vector3 = b["way"]
	var at: Vector3 = b["hit"] + way * yield_distance(b["age"])
	var hot: float = 1.0 - smoothstep(0.04, 0.56, u)
	if m.spell["path"] == DuelSpells.GROUND:
		var base: Vector3 = Vector3(at.x, 0.0, at.z)
		row(m, base, u * 2.71)
		m.volume.billow(base + Vector3.UP * 0.11, Vector3(0.17, 0.21, 0.15) * hot, u * 6.0, hot, 0.66)
		var rim: Vector3 = m._plan.struck + way * yield_distance(b["age"])
		var normal: Vector3 = (-way + Vector3.BACK * 0.48).normalized()
		for i: int in range(7):
			var t: float = clampf(u * 2.4 - i * 0.072, 0.0, 1.0)
			var y: float = lerpf(-0.86, 0.47, t)
			var p: Vector3 = rim + Vector3.UP * y * DuelMagic.WARD - normal * (0.46 * DuelMagic.WARD * y * y - 0.046)
			var axis: Vector3 = (Vector3.UP - normal * y * 0.92).normalized()
			var heat: float = (1.0 - smoothstep(0.2, 0.88, t)) * hot
			m.volume.streamer(p - Vector3.UP * 0.065, axis, 0.41 * heat, 0.095 * heat, 0.045, i * 2.4 + t * 3.0, heat)
			if t < 0.93 and u < 0.49 and i == 1:
				m.puff(Brush.SPARK, p, axis * 1.55 - way * 0.43 + m.anywhere() * 0.39, 0.014, 0.18, {"long": 3.7})
		return
	if m.spell["path"] == DuelSpells.SKY:
		shatter(m, b, way, u)
		return
	var flat: float = smoothstep(0.0, 0.24, u)
	var width: float = 0.15 - 0.035 * flat
	var p: Vector3 = at + way * (0.14 - width) + Vector3.UP * u * 0.36
	m.volume.billow(p, Vector3(width, 0.17 + flat * 0.14, 0.16 + flat * 0.12), u * 4.5, hot, 0.67)
	for i: int in range(6):
		var curl: Vector3 = -way * (0.12 + 0.47 * u) + Vector3.UP * (0.29 * sin(i * 2.4) + u * 0.45)
		m.volume.smoke(p + curl, 0.12 + u * 0.11, i + u * 4.0, (1.0 - hot) * (1.0 - u), hot)


## Release from the shield plane. Solve the first landing time for each
## shard so its shadow, bounce and dust agree even at a coarse frame rate.
static func shatter(m: DuelMagic, b: Dictionary, way: Vector3, u: float) -> void:
	var t: float = b["age"]
	var at: Vector3 = b["hit"]
	var heat: float = 1.0 - smoothstep(0.0, 0.21, t)
	var spin: float = b["spin"]
	var center: Vector3 = at - way * t * 0.68 - Vector3.UP * t * t * 6.0
	m.volume.rock(center, Vector3(1.04, 1.14, 0.96) * m._size * 1.55 * heat, spin + t * 4.1, heat, way, true)
	m.volume.burn(at + way * 0.14, 0.21 * heat, spin, heat)
	for j: int in range(4):
		var axis: Vector3 = (Vector3.UP - way * 0.91).normalized()
		m.volume.tongue(center, axis, heat * heat * 0.85, 0.091 * heat, 0.18, spin + j * 1.57)
	for i: int in range(11):
		var a: float = i * 2.4
		var r: float = 0.079 + 0.037 * cos(i * 4.8)
		var p: Vector3 = at + Vector3.UP * sin(a) * 0.18 + Vector3.BACK * cos(a) * 0.12 + way * (0.09 + 0.052 * cos(i))
		var speed: float = 1.84 * sin(i * 4.85) - 0.07
		var fall: float = (speed + sqrt(speed * speed + 36.0 * maxf(0.0, p.y - r))) / 18.0
		var after: float = maxf(0.0, t - fall)
		var air: float = minf(t, fall)
		var hop: float = minf(after, 0.116 + 0.042 * cos(a))
		p += (Vector3.BACK * sin(i * 5.1) * 1.29 - way * (2.05 + 1.57 * sin(i * 1.72 + 0.6))) * (air + hop * 0.51)
		p.y += air * (speed - 9.0 * air) + hop * 9.0 * (0.116 + 0.042 * cos(a) - hop)
		var left: float = 1.0 - smoothstep(0.73 + 0.08 * sin(a), 1.0, u)
		var base: Vector3 = Vector3(p.x, 0.024, p.z)
		m.paint(Brush.SCORCH, base, Vector3.BACK * r * 1.37, r * 1.8, 0.0, a, left / (1.0 + p.y * 4.0))
		if after > 0.0:
			m.volume.smoke(base + Vector3.UP * after * 0.54, r + after * 0.55, a + t, left * (1.0 - smoothstep(0.0, 0.31, after)), 0.18, true)
		p.y -= r * 2.0 * (1.0 - left)
		m.volume.rock(p, Vector3(1.25, 0.85, 1.0) * r, a + (air + hop) * (7.0 + 4.0 * cos(a)), heat, way)


static func blaze(m: DuelMagic, at: Vector3, scale: float, u: float, crit: bool) -> void:
	var way: Vector3 = m.actor.facing()
	var swell: float = smoothstep(0.012, 0.153, u)
	var squash: float = smoothstep(0.0, 0.044, u) * (1.0 - swell)
	var radius: float = scale * (0.16 + 0.215 * swell)
	var center: Vector3 = at + Vector3.UP * u * 0.63 - way * (0.09 + 0.17 * swell + u * 0.29)
	var hot: float = 1.0 - smoothstep(0.14, 0.54, u)
	var radii: Vector3 = Vector3(1.0 - squash * 0.42, 1.04 + squash * 0.63, 1.0 + squash * 0.23)
	var spin: float = u * 5.4 * way.x
	if crit:
		# A second rolling crest overtakes the blast from behind.
		var crest: Vector3 = center - way * radius * 0.59 + Vector3.UP * swell * 0.31 + Vector3.FORWARD * 0.16
		m.volume.billow(crest, Vector3(0.86, 1.09, 0.93) * radius * swell, spin + 2.1, hot, 0.91)
		m.volume.smoke(crest, radius * 1.15, spin, (1.0 - hot) * (1.0 - u), hot)
	m.volume.billow(center, radii * radius, spin, hot, 0.76)
	var roll: Vector3 = center + Vector3(-way.x * cos(spin), sin(u * 6.0) - 0.83, 0.91) * radius * 0.66
	m.volume.billow(roll, Vector3(0.79, 0.69, 0.71) * radius * swell, spin + 1.86, hot * 0.94, 0.68)
	m.volume.smoke(center, radius * 1.14, spin, (1.0 - hot) * (1.0 - smoothstep(0.52, 0.92, u)), hot * 0.53)
	for i: int in range(12):
		var a: float = i * 2.4 + spin * 0.31
		var offset: Vector3 = Vector3(cos(a), sin(a), sin(i * 5.2)).normalized()
		var p: Vector3 = center + offset * radius * (0.77 + u * 0.53)
		var dark: float = smoothstep(0.076, 0.41, u + 0.115 * cos(a))
		m.volume.smoke(p + Vector3.UP * u * 0.28, radius * (0.46 + u * 0.34 + 0.13 * sin(a)), a, dark * (1.0 - smoothstep(0.34, 0.93, u)), hot * 0.72)


## Leave each jet where the advancing fire first touched the ground.
static func march(m: DuelMagic, delta: float, grown: float) -> void:
	if m._state == DuelMagic.GATHERING:
		gather(m, m._size * grown)
		return
	row(m, m.place(), 0.0)
	if m._plan.outcome != "block":
		# Run ahead along the dirt, then turn upward in the space the
		# forward boot leaves. Keep the rear flame clear of the landing.
		var miss: bool = m._plan.outcome == "miss"
		var rise: float = smoothstep(0.68, 0.975, m._progress()) if miss else smoothstep(0.82, 1.0, m._progress())
		var reach: float = 0.32 if miss else 0.12
		if rise > 0.01:
			jet(m, m.place() + Vector3.FORWARD * 0.21 + m.actor.facing() * reach, rise * (1.31 if m._plan.crit else 0.96), rise * 0.18, 0.0)
	for i: int in range(m._count(48.0, delta)):
		m.puff(Brush.SPARK, m.place(), Vector3.UP * 2.0 + m.anywhere(), 0.016, 0.31, {"long": 4.2})


## One strip of scorched earth under the whole moving front.
static func row(m: DuelMagic, tip: Vector3, decay: float) -> void:
	var start: Vector3 = m._plan.flight[0].origin
	var distance: float = start.distance_to(tip)
	var length: float = minf(1.86, distance)
	var mid: Vector3 = tip - m.actor.facing() * length * 0.5
	if decay < 1.0:
		m.paint(Brush.SCORCH, mid + Vector3.UP * 0.026, Vector3.BACK * 0.29, length * 0.68, decay, 0.0, 0.77)
		m.volume.tongue(tip + Vector3.UP * 0.018, -m.actor.facing(), length * (1.0 - decay), 0.129 * (1.0 - decay), 0.01, m.clock * 3.0)
	for i: int in range(int(distance / 0.34) + 1):
		var age: float = (distance - i * 0.34) / 1.86 + decay
		if age >= 1.0:
			continue
		var at: Vector3 = start + m.actor.facing() * i * 0.34
		var h: float = (0.25 + (0.71 + 0.29 * sin(i * 4.0)) * sin(pow(age, 0.7 + 0.31 * cos(i)) * PI)) * (1.0 - age * age)
		jet(m, at, h, 0.16 * (1.0 - age * age), age)


static func jet(m: DuelMagic, at: Vector3, height: float, width: float, age: float) -> void:
	var spin: float = m.clock * 9.0 + at.x * 11.0
	var up: Vector3 = Vector3(sin(spin) * 0.39, 1.0, 0.29 * cos(spin)).normalized()
	m.volume.lamp(at, width * 4.2)
	m.volume.tongue(at - Vector3.UP * width * 0.25, up, height * 0.91, width * 1.12, 0.0, spin)
	for i: int in range(3):
		var a: float = spin + TAU * i / 3.0
		m.volume.tongue(at, up, height * (0.89 + 0.21 * cos(a)), width * 0.79, width * 0.75, a)
		var p: Vector3 = at + up * height * (0.51 + i * 0.105) + Vector3(cos(a), 0.0, sin(a)) * width
		m.volume.smoke(p, width * (0.88 + 0.27 * sin(a)), a, 0.40, 0.81 - i * 0.19)
	m.glow(at + up * height * 0.29, width * 2.25, 0.69 * (1.0 - age))


static func pillar(m: DuelMagic, at: Vector3, scale: float, u: float, crit: bool) -> void:
	var way: Vector3 = m.actor.facing()
	var lift: float = 1.0 - smoothstep(0.061, 0.59 if scale < 1.0 else 0.34, u)
	var surge: float = smoothstep(-0.018, 0.051, u)
	var high: float = (1.35 + 0.79 * surge if crit else 0.98 + 0.56 * surge) * lift * minf(1.0, scale)
	var rear: Vector3 = at + Vector3.FORWARD * 0.28 + way * (0.32 if scale < 1.0 else 0.15)
	jet(m, rear, high, 0.21 * scale * lift, u)
	jet(m, at - way * 0.22 + Vector3.FORWARD * 0.12, high * 0.65, 0.16 * scale * lift, u)
	if crit:
		jet(m, rear + way * 0.34, high * 0.82, 0.19 * lift, u)
		jet(m, rear - way * 0.47, high * 0.79, 0.16 * lift, u)
	var low: float = 1.0 - smoothstep(0.04, 0.55, u)
	for i: int in range(4):
		var a: float = i * 2.4 + u * 1.4
		var p: Vector3 = at + Vector3(cos(a), 0.0, sin(a)) * 0.24
		m.volume.tongue(p, Vector3.UP, scale * low * (0.29 + cos(a) * 0.12), low * 0.115, 0.04, a)
		m.volume.smoke(p - way * u * 0.45 + Vector3.UP * u * 1.02, 0.12 + u * 0.17, a, u * (1.0 - u) * 1.94, lift * 0.6)


static func burst(m: DuelMagic, b: Dictionary, kind: String) -> void:
	var ground: Vector3 = b["at"]
	var hit: Vector3 = b["hit"]
	var critical: bool = m._plan.crit and b["who"] != null
	b["critical"] = critical
	b["kind"] = kind
	b["spin"] = m.clock * 4.1
	if kind == "pillar" and b["who"] == null:
		m._act("embers", b, 0.32)
	else:
		m._act("embers", b, 0.96 if critical else 0.76)
	m._sparks(b, 32 if critical else 18, 1.25)
	if kind == "crash":
		m._act("scar", b, 1.28)
	for i: int in range(15):
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 15.0)
		var speed: Vector3 = side * m.rng.randf_range(1.2, 2.8) + Vector3.UP * m.rng.randf_range(0.26, 0.85)
		var at: Vector3 = ground if kind == "pillar" else hit
		m.puff(Brush.SPARK, at, speed + Vector3.UP * 1.8, 0.016, 0.62, {"rise": -7.0, "long": 3.7})


## The mark stays put when the fighter recoils. Only the last embers rise away.
static func embers(m: DuelMagic, b: Dictionary, u: float, delta: float) -> void:
	var ground: Vector3 = b["at"]
	var hit: Vector3 = b["hit"]
	var crit: bool = b["critical"]
	var kind: String = b["kind"]
	var scale: float = 1.2 if crit else (0.68 if b["who"] == null else 1.0)
	var radius: float = scale * (0.63 if kind == "blaze" else 0.94)
	if kind == "pillar" and b["age"] < 0.14:
		row(m, ground, b["age"] * 7.2)
	if kind == "crash":
		var intact: float = 1.0 - smoothstep(0.015, 0.16, u)
		var center: Vector3 = ground + Vector3.UP * (0.21 - 0.14 * u) * scale
		var spin: float = b["spin"] + u * 4.3
		m.volume.rock(center, Vector3(0.26, 0.27, 0.24) * scale * intact, spin, intact, Vector3.DOWN, true)
		for j: int in range(4):
			var back: Vector3 = (Vector3.UP - m.actor.facing() * 0.41).normalized()
			m.volume.tongue(center, back, intact * scale * 1.22, scale * intact * 0.11, 0.16, spin + j * 1.57)
	else:
		m.paint(Brush.SCORCH, ground + Vector3.UP * 0.031, Vector3.BACK * radius, radius, u)
	var dust: float = radius * (0.36 + 1.3 * smoothstep(0.0, 0.55, u))
	m.paint(Brush.DUST, ground + Vector3.UP * 0.039, Vector3.BACK * dust, dust, u * 1.65)
	for i: int in range(m._count(54.0 * (1.0 - u * 0.72), delta)):
		m.puff(Brush.SPARK, ground + Vector3.UP * 0.045 + Vector3(m.rng.randf_range(-0.65, 0.65) * radius, 0.0, m.rng.randf_range(0.0, 0.29)), Vector3.UP * 0.97 + m.anywhere() * 0.53, 0.017, 0.44, {"long": 2.7, "drag": 1.2})
	# Smaller coals stay at the feet when the camera pulls away.
	if u > 0.66 and kind != "crash":
		for i: int in range(6):
			var a: float = float(i) * 2.4
			var at: Vector3 = ground + Vector3(cos(a), 0.0, sin(a)) * radius * 0.62
			at.y = 0.036
			var ember: float = 0.029 * (1.0 + 0.26 * sin(m.clock * 24.0 + a))
			m.volume.rock(at, Vector3(1.5, 0.7, 1.0) * ember * (1.0 - u) * 2.8, a, 1.0, Vector3.UP)
			m.glow(at, 0.16, 0.70 * (1.0 - u))
	if kind == "blaze":
		blaze(m, hit, scale, u, crit)
	elif kind == "pillar":
		pillar(m, ground, scale, u, crit)
	elif kind == "crash":
		crash(m, ground, scale, u, crit)


## A low lip, a wave of dust and a second, shorter hop after the stones strike.
static func crash(m: DuelMagic, ground: Vector3, scale: float, u: float, crit: bool) -> void:
	var left: float = 1.0 - smoothstep(0.59, 1.0, u)
	var hot: float = 1.0 - smoothstep(0.085, 0.45, u)
	var spread: float = smoothstep(-0.034, 0.085, u)
	var center: Vector3 = ground + Vector3.UP * (0.15 + 0.35 * u)
	m.volume.billow(center, Vector3(1.13, 0.81, 1.0) * (0.24 + spread * 0.23) * scale * hot, u * 6.0, hot, 0.57)
	for i: int in range(20):
		var a: float = TAU * i / 20.0
		var side: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var rough: float = sin(14.3 * i)
		var wave: Vector3 = ground + side * scale * (0.31 + 1.08 * sqrt(u) + rough * 0.13)
		m.volume.smoke(wave + Vector3.UP * u * 0.31, (0.11 + u * 0.23 + rough * 0.056) * scale, a + u * 3.0, left * 0.76, hot, true)
		if i >= 12:
			continue
		var duration: float = 0.345 + rough * 0.108
		var t: float = u / duration
		var height: float = maxf(0.0, t * (1.0 - t))
		if t > 1.0:
			height = maxf(0.0, (t - 1.0) * (1.39 - t))
		var p: Vector3 = ground + side.rotated(Vector3.UP, i * 2.72 + 0.27 * rough) * scale * (0.12 + (1.51 + 0.56 * cos(a * 7.0)) * minf(0.72, u))
		p.y = (0.072 + height * 16.0 * duration * duration) * scale
		m.volume.rock(p, Vector3(1.44, 0.89, 0.72) * (0.058 + 0.03 * sin(a * 7.0)) * scale * left, a + minf(t, 1.39) * 4.2, left, Vector3.DOWN)
		if i % 2 == 0:
			var up: Vector3 = (Vector3.UP + side * 0.82 - m.actor.facing() * 0.58).normalized()
			m.volume.tongue(center, up, scale * hot * (0.78 + rough * 0.33), scale * 0.19 * hot, 0.18, a + 6.0 * u)
			var drift: Vector3 = up * u * (0.69 + rough * 0.36) - m.actor.facing() * u * 0.49
			var thin: float = 1.0 - smoothstep(0.21, 0.59 + rough * 0.12, u)
			m.volume.smoke(center + drift, scale * (0.14 + u * 0.21), a + u, left * spread * thin * 0.54, hot)
	if crit:
		for i: int in range(4):
			var fall: float = clampf(u * 3.5 - i * 0.32 - 0.36, 0.0, 1.0)
			var at: Vector3 = ground - m.actor.facing() * (0.17 + 0.21 * i) + Vector3.BACK * sin(i * 4.1) * 0.44
			if fall < 1.0:
				at.y = 2.35 * (1.0 - fall * fall)
				m.volume.rock(at, Vector3.ONE * 0.135, fall * 4.0, 1.0, Vector3.DOWN)
				for j: int in range(3):
					m.volume.tongue(at, Vector3.UP, 0.62, 0.082, 0.096, j * 2.1 + fall * 6.0)
			else:
				m.volume.tongue(at, Vector3.UP, 0.54 * left, 0.19 * left, 0.054, u * 9.0 + i, left)


static func scar(m: DuelMagic, b: Dictionary, u: float) -> void:
	var ground: Vector3 = b["at"]
	var reach: float = smoothstep(-0.04, 0.075, u)
	var radius: float = (0.86 if b["critical"] else 0.68) * reach
	var left: float = 1.0 - smoothstep(0.53, 1.0, u)
	for i: int in range(17):
		var a: float = TAU * i / 17.0
		var rough: float = sin(14.3 * i)
		var rim: Vector3 = ground + Vector3(cos(a), 0.0, sin(a)) * radius * (0.69 + rough * 0.09)
		var size: float = radius * (0.194 + rough * 0.064)
		rim.y -= smoothstep(0.47 + rough * 0.17, 0.98, u) * size * 1.26
		m.volume.rock(rim, Vector3(1.1, 0.79, 1.0) * size, a * 3.1, 0.75 * left * (1.0 - smoothstep(0.05, 0.51, u)))
	m.paint(Brush.SCORCH, ground + Vector3.UP * 0.026, Vector3.BACK * radius, radius, u * u)
	m.paint(Brush.CRACK, ground + Vector3.UP * 0.032, Vector3.BACK * radius, radius * 1.11, minf(1.0, u * 1.5), 0.84)
