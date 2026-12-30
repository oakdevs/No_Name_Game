class_name DuelBeastClips
extends RefCounted
## Blocking in sixtieths. ride is displacement of the centre of the back.
## neck is the sweep from chest to skull, poll is the absolute look relative to heading.
const AIM := Vector3(0.12, 0.59, 2.155)

## Times are inclusive. Lift describes the swing arriving at this print.
class Footprint:
	var first: float
	var last: float
	var lift: float
	var offset: float
	var mark: Vector3
	var heading: float

	func _init(begin: float, end: float, height: float, ahead: float) -> void:
		first = begin
		last = end
		lift = height
		offset = ahead


class Motion extends DuelClip:
	var prints: Dictionary = {}
	var aim: Vector3
	var lock_frame: float = -100.0

	## Hold until the hips have swung under, then shear across the ribs.
	func grip(f: float) -> Vector3:
		var dive := smoothstep(3.8, 8.0, f) if lock_frame > 70.0 else 0.0
		return aim + Vector3(-0.02, -0.083, -0.01) * dive + Vector3(-0.096, -0.182 if lock_frame > 70.0 else -0.145, -0.082) * smoothstep(8.4, 15.8, f)

	func pose(f: float, pos: Vector3, rot: Vector3, curl: float, ease: int = SMOOTH) -> void:
		key(f / 60.0, {&"ride": pos, &"ride_rot": rot, &"loin": curl}, ease)

	func look(f: float, down: float, nod: float, turn: float, tilt: float, pin: float) -> void:
		key(f / 60.0, {&"neck": Vector3(down, turn * 0.63, tilt * 0.4), &"poll": Vector3(nod, turn, tilt), &"ears": pin})

	func mouth(f: float, angle: float, ease: int = SMOOTH) -> void:
		key(f / 60.0, {&"jaw": angle}, ease)

	func flag(f: float, lift: float, swing: float) -> void:
		key(f / 60.0, {&"tail": Vector3(lift, swing, 0)})

	## Each entry is a stance interval. Resolve the footprint once, at mid support.
	func stand(leg: String, first: float, last: float, height: float = 0.085, offset: float = 0.0) -> void:
		if not prints.has(leg):
			prints[leg] = []
		prints[leg].append(Footprint.new(first, last, height, offset))

	func finish(f: int) -> Motion:
		key(f / 60.0, {&"ride": null, &"ride_rot": null, &"loin": null, &"neck": null,
			&"poll": null, &"jaw": null, &"ears": null, &"tail": null})
		face(&"normal", (f - 6) / 60.0)
		var p := DuelRidePose.new()
		var home := DuelRidePose.new()
		for leg: String in prints:
			var steps: Array = prints[leg]
			for s: Footprint in steps:
				var mid: float = (s.first + s.last) * 0.5
				sample(mid / 60.0, home, home, p)
				var yaw := deg_to_rad(p.ride_rot.y)
				var foot := Vector3.ZERO
				foot.z = float(s.offset)
				var mark := p.ride + foot.rotated(Vector3.UP, yaw)
				mark.y = 0.0
				if s.first == 0 or s.last >= f - 1:
					mark = Vector3.ZERO
					yaw = 0.0
				s.mark = mark
				s.heading = yaw
		return self


static func guard(t: float, p: DuelRidePose) -> void:
	var breath := sin(3.97 * t + 0.36 * sin(1.7 * t))
	var shift := sin(1.53 * t + 0.64 * sin(0.69 * t))
	var listen := pow(0.5 + 0.5 * sin(t * 1.84), 8.0)
	var glance := pow(0.5 + 0.5 * cos(1.27 * (t - 1.92) + 0.21 * sin(0.74 * t)), 20.0)
	var sniff := pow(0.5 + 0.5 * cos(2.24 * t), 5.0) * sin(15.0 * t)
	var settle := sin(1.53 * (t - 0.33) + 0.64 * sin(0.69 * (t - 0.33)))
	p.ride = Vector3(0.039 * shift + 0.03 * glance, -0.047 + 0.011 * breath - 0.017 * settle, -0.008 + 0.033 * sin(t * 2.17))
	p.ride_rot = Vector3(6.0 - 3.4 * breath + 5.0 * (shift - settle), 8.0 * shift + 9.0 * glance, -9.0 * shift - 4.0 * glance)
	p.loin = 11.0 + 6.0 * breath + 5.0 * settle
	p.neck = Vector3(27.0 + 3.0 * shift + sniff - 21.0 * glance, 12.0 * listen + 31.0 * glance, 5.0 * glance)
	p.poll = Vector3(8.0 + 2.0 * breath + 2.0 * sniff - 6.0 * listen - 25.0 * glance, 19.0 * listen - 4.0 * shift + 56.0 * glance, 7.0 * listen - 2.0 * shift + 14.0 * glance)
	p.jaw = 8.0 + 3.0 * sin(7.0 * t) + breath
	p.ears = 0.21 + 0.09 * sin(3.1 * t) - 0.12 * listen
	p.tail = Vector3(21.0 + 5.0 * breath, 16.0 * sin(3.3 * t) + 12.0 * shift, 0)


static func attack(critical: bool = false, target: Vector3 = Vector3.INF, form: Vector2 = Vector2.ZERO) -> Motion:
	if target == Vector3.INF:
		target = Vector3(0.15, 0.65, 2.146) if critical else AIM
	return _hunt(critical, false, target, form)


static func miss(target: Vector3 = AIM, form: Vector2 = Vector2.ZERO) -> Motion:
	return _hunt(false, true, target, form)


static func _hunt(big: bool, empty: bool, target: Vector3, form: Vector2) -> Motion:
	var c := Motion.new()
	# The run starts at t, the jaw shuts at b.
	var t := 25 if big else 15
	var b := t + (61 if big else 45)
	if form == Vector2.ZERO:
		form = DuelBeast.dimensions()
	var z := target.z - form.x * 0.92
	var grounded := not empty and target.y < form.y * 1.5
	var lane := -0.24 if big else 0.0
	var d := (z - (1.69 * form.x if big else 0.55)) * 0.5
	var rise := target.y - form.y
	c.pose(5, Vector3(0.01, -0.018, -0.034), Vector3(-3, 4, 5), 3)
	c.look(6, 14, -4, 4, -4, 0.03)
	c.mouth(6, 1)
	if big:
		c.pose(15, Vector3(-0.095, -0.055, -0.075), Vector3(1, -27, 11), 18)
		c.look(15, 32, 1, 31, 13, 0.65)
		c.flag(15, 44, 35)
	if big:
		c.pose(18, Vector3(-0.137, -0.088, -0.069), Vector3(16, -11, 5), 27)
	c.pose(t - 4, Vector3(lane * 0.58, -0.091 if big else -0.083, -0.061), Vector3(15, -9 if big else 0, 4), 24)
	c.look(t - 3, 40, 9, 10 if big else 0, 3, 0.91)
	c.flag(t - 3, 27, -25)
	c.pose(t, Vector3(lane * 0.68, -0.04, 0), Vector3(-6, -6 if big else 0, -3), 4, DuelClip.IN)
	c.look(t + 2, 27, 1, 3, -3, 0.7)
	c.face(&"effort", (t - 4) / 60.0)
	c.mouth(t + 6, 15)
	_lope(c, t, 0, d, lane, 0.0)
	c.pose(t + 31, Vector3(lane, -0.066, d * 2 + 0.033), Vector3(4, 8 if big else 0, 3), 23)
	c.look(t + 30, 33, 7, 0, 7, 0.95)
	c.flag(t + 30, 39, 9)
	c.mouth(t + 31, 6)
	if big:
		# Send the hind feet back through toe-off. The crest belongs to
		# the spine, with the chin already tucked toward the arm.
		c.pose(b - 29, Vector3(lane, -0.022, z - 1.63 * form.x), Vector3(-7, 9, 0), 9, DuelClip.LINEAR)
		c.pose(b - 24, Vector3(-0.22, form.y * 0.39, z - 1.35 * form.x), Vector3(-16, 12, -7), -12, DuelClip.LINEAR)
		c.pose(b - 18, Vector3(-0.15, form.y * 0.80, z - form.x), Vector3(-9, 14, -16), -9, DuelClip.LINEAR)
		c.pose(b - 14, Vector3(-0.061, form.y * 0.94, z - 0.78 * form.x), Vector3(6, 14, -22), 5, DuelClip.LINEAR)
		c.pose(b - 10, Vector3(target.x * 0.29, form.y * 0.87, z - 0.56 * form.x), Vector3(14, 13, -19), 9, DuelClip.LINEAR)
		c.pose(b - 5, Vector3(target.x * 0.66, form.y * 0.59, z - 0.28 * form.x), Vector3(19, 6, -14), 2, DuelClip.LINEAR)
		c.look(b - 24, 24, -6, 5, -8, 1)
		c.look(b - 14, 48, 27, -11, -19, 0.86)
		c.look(b - 5, 23, 22, -4, -15, 1)
		c.flag(b - 19, 19, -39)
	else:
		var apex := rise + 0.038
		c.pose(b - 10, Vector3(0, apex * 0.35, z - 0.39), Vector3(-25, 0, -9), -16, DuelClip.LINEAR)
		c.pose(b - 4, Vector3(0, apex, z - 0.136), Vector3(-9, 0, -5), -10, DuelClip.LINEAR)
		c.look(b - 7, 7, -22, 0, -12, 0.98)
	c.flag(b - 6, 65, -18)
	c.mouth(b - 4, 46, DuelClip.OUT)
	c.mouth(b - 2, 43)
	c.mouth(b, 0, DuelClip.IN)
	c.pose(b, Vector3(target.x, rise, z), Vector3(10 if big else -7, 0, -15 if big else 0), -4, DuelClip.LINEAR)
	c.look(b, 12, 10 if big else -6, 0, -20 if big else -3, 0.94)
	c.at(&"push", (t + 31) / 60.0).at(&"swing", (b - 7) / 60.0).at(&"contact", b / 60.0)
	var land := b + (31 if big else 27)
	if empty:
		c.aim = target
		land = b + 10
		c.pose(b + 5, Vector3(0, 0.09, z + 0.29), Vector3(16, -4, 6), 1, DuelClip.LINEAR)
		c.look(b + 6, 26, 20, 0, 5, 0.75)
		c.mouth(b + 5, 4)
	else:
		c.lock_frame = b
		c.aim = target
		var low := 1.0 - smoothstep(form.y * 0.84, form.y * 1.14, target.y)
		# Pitch the brisket up on contact, then pull into the spread hocks.
		c.pose(b + 6, Vector3(target.x, rise - 0.11, z - 0.04), Vector3((-19 if big else -22) + 16 * low, 1, 3), 8, DuelClip.OUT)
		c.look(b + 6, (-4 if big else -8) + 27 * low, -12 + 18 * low, 0, 4, 0.87)
		c.mouth(b + 15, 0)
		c.pose(b + 11, Vector3(target.x, rise - 0.14, z - 0.08), Vector3((-17 if big else -21) + 16 * low, 5, 9), 6)
		c.look(b + 11, (-5 if big else -10) + 25 * low, -6, -14, 34 if big else 21, 1)
		c.pose(b + 16, Vector3(target.x, rise - 0.18, z - 0.15), Vector3(-6 + 12 * low, -3, -9), 12)
		c.look(b + 16, 9 + 21 * low, 8 + 13 * low, 6, -22 if big else -12, 0.85)
		c.flag(b + 12, 31, 36)
		c.mouth(b + 20, 44)
		c.look(b + 21, 15 + 12 * low, 2 + 13 * low, -9, -6, 0.61)
		c.look(land - 2, 16, 6, -5, 4, 0.45)
		c.at(&"release", (b + 17) / 60.0)
		c.pose(b + 21, Vector3(target.x * 0.68, -0.062, z - form.x * 0.52), Vector3(-6, -4, 3), 3, DuelClip.LINEAR)
		c.pose(land - 3, Vector3(0, -0.034, z - form.x * 0.65), Vector3(3, -9, -4), 3, DuelClip.LINEAR)

	var stop := z + (form.x * 0.72 if empty else -form.x * 0.72)
	c.pose(land, Vector3(-0.074, -0.018, stop), Vector3(9, -9, 1), 4, DuelClip.LINEAR)
	c.pose(land + 3, Vector3(-0.093, -0.134 if big else (-0.094 if empty else -0.078), stop + (0.088 if empty else -0.039)), Vector3(12 if big else 14, -16, 8), 18, DuelClip.LINEAR if empty else DuelClip.OUT)
	c.look(land + 3, 38 if big else 32, 23 if big else 17, -11, 7, 0.7)
	c.flag(land + 3, 63, 16)
	c.mouth(land + 4, 12)
	c.at(&"land", land / 60.0)
	var wheel := land + (12 if big else 9)
	if empty:
		wheel = land + 16
		stop += 0.165
		c.pose(land + 8, Vector3(-0.105, -0.083, stop), Vector3(7, -44, 18), 22)
		c.look(land + 9, 21, 8, -24, 19, 0.82)
		c.pose(wheel, Vector3(-0.13, -0.059, stop), Vector3(6, -65, 16), 12)
		c.look(wheel, 5, -8, 17, 11, 0.08)
		c.mouth(wheel, 2)
	else:
		stop -= 0.066
		c.pose(wheel, Vector3(-0.129, -0.075, stop), Vector3(6, -23, 8), 22)
		c.look(wheel, 33, 14, -19, 10, 0.83)
	var back := wheel + 35
	c.pose(wheel + 8, Vector3(-0.208, -0.066, stop - 0.012), Vector3(4, -86 if empty else -61, 24), 17, DuelClip.LINEAR)
	c.pose(wheel + 21, Vector3(-0.265, -0.084, stop - 0.086), Vector3(-4, -130 if empty else -117, 19), 10, DuelClip.LINEAR)
	c.look(wheel + 13, 21, 4, -32, 6, 0.52)
	c.flag(wheel + 9, 42, 53)
	c.pose(back, Vector3(-0.15, -0.049, stop - 0.234), Vector3(8, -180, 4), 15)
	c.look(back, 32, 8, 0, 0, 0.45)
	var count := 3 if empty else 2
	var settle := 44
	var stride := (stop - 0.38) / count
	_lope(c, back, stop - 0.234, -stride, -0.15, -180.0, count)
	var turn := back + 15 * count
	# A short braking step before loading the right wrist.
	c.pose(turn + 1, Vector3(-0.283, -0.079, 0.132), Vector3(10, -163, -11), 18)
	c.pose(turn + 8, Vector3(-0.318, -0.114, 0.048), Vector3(13, -143, -21), 25)
	c.look(turn + 5, 31, 9, 24, -6, 0.43)
	turn += 10
	c.pose(turn + 2, Vector3(-0.325, -0.097, 0.019), Vector3(9, -132, -21), 20)
	c.look(turn + 2, 21, 7, 38, -9, 0.49)
	c.pose(turn + 10, Vector3(-0.346, -0.09, -0.068), Vector3(7, -94, -23), 11)
	c.look(turn + 10, 9, -5, 67, -4, 0.2)
	c.flag(turn + 12, 48, -57)
	c.pose(turn + 18, Vector3(-0.242, -0.053, -0.11), Vector3(3, -49, -10), 9)
	c.look(turn + 19, 17, 2, 44, 4, 0.25)
	c.pose(turn + (32 if empty else 28), Vector3(-0.026, -0.066, -0.021), Vector3(9, 6, 5), 13)
	c.look(turn + 31, 31, 13, -6, 5, 0.38)
	c.flag(turn + 36, 23, 34)
	c.mouth(turn + 27, 19)
	c.at(&"free", (turn + 30) / 60.0)
	for leg: String in DuelMount.LEGS:
		var h := leg[0] == "h"
		var r := leg[1] == "r"
		var delay := 2 if r else 0
		if big:
			c.stand(leg, 0, 4 + delay + (3 if h else 0))
			c.stand(leg, 13 + delay, t + 2 if h else t - 4, 0.058)
		else:
			c.stand(leg, 0, t + 2 - delay if h else t - 5 + delay)
		_tracks(c, leg, t)
		if h and grounded:
			c.stand(leg, b + 5 + delay, b + 19 + delay, 0.061, form.x * (-0.24 if r else -0.073))
		var touch := land + (6 if h else 0) + (4 if empty and r else delay)
		if empty:
			c.stand(leg, touch, land + 5 + (6 if h else 0) + delay, 0.078, (0.116 if not r else -0.064) if not h else 0.0)
			c.stand(leg, land + 11 + delay + (3 if h else 0), wheel + 3 + delay, 0.047)
		else:
			c.stand(leg, touch, wheel + (2 if h else (3 if r else 1)) + delay, 0.073)
		var plant := wheel + int({"fl": 10, "fr": 15, "hl": 11, "hr": 16}[leg])
		c.stand(leg, plant, plant + (10 if leg == "fl" else 7), 0.054, -0.012 if r else 0.017)
		if not h:
			c.stand(leg, wheel + 27 + delay, wheel + 33 + delay, 0.058)
		if h:
			c.stand(leg, wheel + 24 + delay, wheel + 28 + delay, 0.044)
			c.stand(leg, back, back + 3, 0.066)
		_tracks(c, leg, back, count)
		# A staggered walk around the loaded outside wrist.
		var start := int({"fl": 1, "fr": 3, "hl": 6, "hr": 8}[leg])
		c.stand(leg, turn - 10 + start, turn - 6 + start, 0.046)
		c.stand(leg, turn + start, turn + start + (8 if leg == "fr" else 5), 0.057)
		var late := 2 if empty else (-1 if big else 0)
		var second := int({"fl": 12, "fr": 18, "hl": 17, "hr": 20}[leg]) + late
		c.stand(leg, turn + second, turn + second + 5, 0.061, 0.031 if leg == "fl" else -0.02)
		c.stand(leg, turn + 26 + start + late, turn + settle, 0.045)
	c.finish(turn + settle)
	if grounded:
		# Resolve at the arm, independent of the twisting shoulder keys.
		for leg: String in ["hl", "hr"]:
			for step: Footprint in c.prints[leg]:
				if step.first >= b and step.first < b + 9:
					step.heading = 0.0
					step.mark = Vector3(target.x + form.y * (-0.19 if leg == "hr" else 0.09), 0, z + step.offset)
	return c


static func _lope(c: Motion, t: int, start: float, stride: float, x: float, yaw: float, count: int = 2) -> void:
	for i: int in count:
		var f := t + i * 15
		var z := start + stride * i
		var curve := 0.0 if stride > 0 else float(i) / count
		var lane := x - curve * 0.153
		var heading := yaw + 22 * curve * curve
		c.pose(f + 4, Vector3(lane, -0.026 if stride > 0 else -0.039, z + stride * 4 / 15), Vector3(-6, heading, -5), -18, DuelClip.LINEAR)
		c.pose(f + 9, Vector3(lane, -0.087 if stride > 0 else -0.076, z + stride * 0.6), Vector3(8, heading, 9), 4, DuelClip.LINEAR)
		c.pose(f + 13, Vector3(lane, -0.046, z + stride * 13 / 15), Vector3(-3, heading, 2), 43, DuelClip.LINEAR)
		c.look(f + 4, 48, 8, 3, -4, 0.68)
		c.look(f + 9, 11, 8, -4, 5, 0.54)
		c.look(f + 13, 34, 8, 3, 3, 0.6)
		c.flag(f + 4, 58, -14)
		c.flag(f + 12, 38, 12)


static func _tracks(c: Motion, leg: String, t: int, count: int = 2) -> void:
	for i: int in count:
		var f: int = t + 15 * i + int({"fl": 4, "fr": 9, "hl": 11, "hr": 14}[leg])
		var offset := 0.047 if leg[0] == "h" else 0.038
		if leg == "fl":
			offset = -0.04
		var support := 1 if i == count - 1 and leg[0] == "h" else 3
		c.stand(leg, f, f + support, 0.059 if leg[0] == "f" else 0.066, offset)


static func hit() -> Motion:
	var c := Motion.new()
	c.face(&"hurt", 0.025)
	c.at(&"stagger", 21.0 / 60.0)
	c.pose(5, Vector3(-0.11, -0.097, -0.105), Vector3(14, 12, 13), 20, DuelClip.LINEAR)
	c.look(6, 39, 18, 27, 13, 1)
	c.mouth(5, 11)
	c.flag(6, 5, 49)
	c.pose(10, Vector3(-0.26, -0.055, -0.24), Vector3(6, 3, 19), 8, DuelClip.LINEAR)
	c.look(11, 28, 6, 17, 18, 1)
	c.pose(16, Vector3(-0.386, -0.017, -0.262), Vector3(5, -23, 22), 16, DuelClip.LINEAR)
	c.look(18, 29, 17, -23, 19, 0.97)
	c.mouth(19, 4)
	c.flag(18, 43, -39)
	c.pose(21, Vector3(-0.428, -0.089, -0.295), Vector3(9, -29, -7), 25, DuelClip.OUT)
	c.look(23, 39, 29, 16, 12, 1)
	c.pose(30, Vector3(-0.488, -0.062, -0.318), Vector3(1, -12, -7), 10)
	c.look(30, 23, 1, 34, -18, 0.91)
	c.pose(41, Vector3(-0.445, -0.113, -0.297), Vector3(13, 5, -14), 14)
	c.look(38, 31, 13, 14, -10, 0.78)
	c.mouth(34, 21)
	c.flag(37, 9, -14)
	c.face(&"normal", 0.68)
	c.pose(50, Vector3(-0.29, -0.04, -0.265), Vector3(3, 24, -5), 6)
	c.look(50, 16, -6, -27, 5, 0.42)
	c.pose(57, Vector3(-0.152, -0.069, -0.141), Vector3(-4, 19, 6), 1)
	c.pose(66, Vector3(0, -0.065, 0), Vector3(10, 2, 3), 16)
	c.look(67, 32, 12, -4, 5, 0.36)
	c.mouth(61, 9)
	for leg: String in DuelMount.LEGS:
		var k := int({"hr": 0, "hl": 3, "fr": 2, "fl": 5}[leg])
		c.stand(leg, 0, k * 0.13)
		# Spare the near wrist through the first collapse.
		if leg != "fr":
			c.stand(leg, 14 + k, 22 + k, 0.084, 0.033 if leg[0] == "h" else -0.023)
		c.stand(leg, 29 if leg == "fr" else 33 + k, 41 + k, 0.129 if leg == "fr" else 0.057)
		c.stand(leg, 46 + 2 * k, 54 + 2 * k, 0.036)
		c.stand(leg, 62 + 2 * k, 84, 0.034)
	return c.finish(84)


static func dodge() -> Motion:
	var c := Motion.new()
	var reach := DuelBeast.dimensions().x
	c.pose(6, Vector3(0.04, -0.088, -0.027), Vector3(9, 7, -12), 17)
	c.look(5, 30, 2, -9, -9, 0.74)
	c.pose(14, Vector3(-0.18, 0.012, -reach * 0.41), Vector3(-5, -23, 19), -7, DuelClip.OUT)
	c.look(14, 15, -5, 9, -14, 0.92)
	c.flag(14, 56, -38)
	c.pose(22, Vector3(-0.3, -0.067, -reach * 0.77), Vector3(12, -44, 17), 18, DuelClip.IN)
	c.look(23, 25, 12, 16, 9, 0.56)
	c.pose(30, Vector3(-0.32, -0.094, -reach * 0.90), Vector3(7, -53, 21), 19)
	c.pose(42, Vector3(-0.31, -0.055, -reach * 0.76), Vector3(4, -42, 2), 7)
	c.look(39, 18, -4, 41, -12, 0.25)
	c.pose(55, Vector3(-0.19, -0.075, -reach * 0.42), Vector3(10, -21, -9), 13)
	c.flag(50, 39, 39)
	c.pose(71, Vector3(0, -0.051, 0.011), Vector3(8, -4, -6), 12)
	c.look(66, 33, 13, 4, -4, 0.39)
	for leg: String in DuelMount.LEGS:
		var k := (2 if leg[0] == "h" else 0) + (2 if leg[1] == "l" else 0)
		c.stand(leg, 0, 5 + k)
		c.stand(leg, 21 + k, 33 + (4 - k) * 3)
		c.stand(leg, 45 + (4 - k) * 3, 53 + (4 - k) * 3, 0.035)
		c.stand(leg, 66 + (4 - k) * 3, 88, 0.032)
	return c.finish(88)


static func fall(side: float = 0.0, along: float = 0.0) -> Motion:
	var c := Motion.new()
	# Clear the falling weapon on the first recoil. Stay by the boots
	# until the shoulders touch down, then circle toward the cheek.
	c.look(8, 29, 5, 42, 12, 0.7)
	c.mouth(9, 1)
	c.pose(6, Vector3(-0.095, -0.094, 0.11), Vector3(12, 4, 7), 19)
	c.pose(15, Vector3(-0.25, -0.041, 0.43), Vector3(-3, 21, 16), 5, DuelClip.LINEAR)
	c.flag(22, 4, 16)
	c.pose(24, Vector3(-0.286, -0.074, 0.66), Vector3(11, 56, -7), 17)
	c.look(24, 12, -9, 55, 11, 0.28)
	c.pose(34, Vector3(-0.285, -0.063, 0.69), Vector3(4, 86, -6), 10)
	c.look(36, 14, -3, 45, -12, 1)
	c.pose(42, Vector3(-0.31, -0.089, 0.64), Vector3(11, 107, -12), 16)
	c.face(&"blink", 0.64)
	c.face(&"hurt", 0.75)
	c.pose(51, Vector3(-0.346, -0.048, 0.36), Vector3(5, 151, -6), 9, DuelClip.LINEAR)
	c.look(51, 26, 14, 19, 9, 0.91)
	c.pose(61, Vector3(-0.293, -0.035, 0.04 + along * 0.32), Vector3(3, 170, 7), 7, DuelClip.LINEAR)
	c.pose(74, Vector3(-0.16 + side * 0.65, -0.053, -0.42 + along * 0.75), Vector3(9, 176, -4), 11, DuelClip.LINEAR)
	c.pose(86, Vector3(-0.054 + side, -0.055, -0.635 + along), Vector3(6, 181, 3), 8)
	c.look(84, 5, 4, -9, -12, 0.65)
	c.flag(85, 17, 17)
	for f: int in [98, 129]:
		c.pose(f, Vector3((0.015 if f == 98 else 0.042) + side, -0.127, (-0.71 if f == 98 else -0.675) + along), Vector3(16, 183, -3), 14)
		c.look(f, -32, -6, -31 if f == 98 else -37, 5, 0.99)
		c.mouth(f, 1)
		c.pose(f + 8, Vector3(-0.025 + side, -0.064 if f == 98 else -0.111, -0.66 + along), Vector3(4, 181, 3), 9)
		c.look(f + 9, -36, -34 if f == 98 else -13, -21 if f == 98 else -35, -14, 0.97)
		c.mouth(f + 8, 15 if f == 98 else 5)
		if f == 98:
			c.pose(121, Vector3(-0.02 + side, -0.077, -0.649 + along), Vector3(6, 180, 2), 10)
			c.look(121, -34, -27, -23, -11, 0.57)
			c.flag(121, 5, -9)
		c.face(&"blink", f / 60.0)
		c.face(&"hurt", (f + 6) / 60.0)
	c.mouth(149, 1)
	c.pose(149, Vector3(0.043 + side, -0.143, -0.605 + along), Vector3(15, 183, -2), 15)
	c.look(150, -13, 4, -39, 2, 1)
	c.pose(161, Vector3(-0.08 + side, -0.085, -0.625 + along), Vector3(6, 162, 8), 9)
	c.look(162, 10, 2, 41, -5, 1)
	c.pose(175, Vector3(-0.205 + side, -0.071, -0.562 + along), Vector3(4, 75, -6), 8)
	c.look(175, 14, 6, 78, 7, 1)
	c.pose(187, Vector3(-0.19 + side * 0.7, -0.07, -0.38 + along * 0.72), Vector3(4, 9, -6), 8)
	c.look(188, 19, 5, 73, -5, 0.98)
	c.pose(200, Vector3(-0.094, -0.058, -0.173 + along * 0.35), Vector3(2, 19, 8), 5, DuelClip.LINEAR)
	c.look(203, 23, 11, 54, 8, 1)
	c.pose(212, Vector3(0, -0.063, 0), Vector3(9, 0, -3), 15)
	c.look(218, 34, 21, 26, 9, 0.92)
	for leg: String in DuelMount.LEGS:
		var k := int({"fl": 0, "fr": 3, "hl": 6, "hr": 9}[leg])
		c.stand(leg, 0, 1 + k * 0.5)
		for f: int in [9, 20, 31, 43, 55, 68]:
			c.stand(leg, f + k, f + k + 4, 0.046)
		c.stand(leg, 84 + k, 153 + k, 0.033, 0.034 if k < 6 else 0.0)
		for f: int in [160, 172, 182, 194, 206]:
			c.stand(leg, f + k, f + k + 4, 0.042)
		c.stand(leg, 218 + k, 238, 0.034)
	return c.finish(238)


static func victory() -> Motion:
	var c := Motion.new()
	c.pose(14, Vector3(0, -0.081, 0.034), Vector3(14, 0, 3), 18)
	c.look(14, 36, 14, -9, 6, 0.57)
	c.mouth(14, 1)
	c.pose(27, Vector3(-0.021, -0.034, -0.176), Vector3(-18, -9, -4), -7, DuelClip.OUT)
	c.look(29, -12, -52, -23, -7, 0.27)
	c.flag(29, 54, 29)
	c.face(&"blink", 0.42)
	c.pose(43, Vector3(-0.028, -0.053, -0.205), Vector3(-8, -13, -3), 4)
	c.pose(63, Vector3(-0.043, -0.044, -0.218), Vector3(-12, -15, -5), -3)
	for f: int in [29, 38, 45, 59]:
		c.mouth(f, 41 if f == 29 else (23 if f == 45 else 33))
		c.mouth(f + 4, 7)
		c.look(f + 1, -12, -51 if f < 40 else -42, -19, -7, 0.36)
		c.look(f + 5, -3, -37 if f < 40 else -33, -17, 2, 0.18)
	c.face(&"effort", 0.96)
	c.pose(76, Vector3(-0.045, -0.016, -0.226), Vector3(-22, -13, 2), -16)
	# Step back to call, leaving the near sleeve clear.
	for leg: String in DuelMount.LEGS:
		var delay := int({"hr": 0, "fl": 4, "hl": 8, "fr": 12}[leg])
		c.stand(leg, 0, 7 + delay)
		c.stand(leg, 21 + delay, 82 + delay, 0.062)
		c.stand(leg, 98 + delay, 131, 0.053)
	c.look(76, -27, -66, -18, 1, 0.38)
	c.mouth(75, 37)
	c.flag(76, 61, -33)
	c.look(95, -13, -54, -11, 5, 0.32)
	c.mouth(96, 17)
	c.pose(109, Vector3(0, -0.056, 0.009), Vector3(12, 7, -4), 11)
	c.look(110, 34, 16, -11, -4, 0.44)
	c.flag(110, 29, 29)
	c.face(&"normal", 1.65)
	return c.finish(131)


## Play these on the same clock as the hunt. The brigand turns his axe
## shoulder back, then loses his balance as the jaws pull down.
static func defend(big: bool, evade: bool = false, fitted: bool = false) -> DuelClip:
	var c := DuelClip.new()
	var b := (86.0 if big else 60.0) / 60.0
	var axe := DuelPose.aim(Vector3(-0.1, 0.93, -0.42), Vector3.BACK)
	c.key(b - (1.04 if big else 0.46), {&"hand_l": &"stay", &"shield": &"stay", &"chest": &"stay", &"hand_r": &"stay", &"weapon": &"stay", &"head": &"stay"})
	if fitted or evade:
		c.key(b - 0.32, {&"hand_l": Vector3(0.08, 0.24, 0.75), &"shield": DuelPose.face(Vector3(0.24, 0.2, 1)),
			&"chest": Vector3(11, -17, 0), &"hand_r": Vector3(-0.54, -0.46, 0.23), &"head": Vector3(12, 3, 0), &"weapon": axe})
		c.key(b - 0.15, {&"hand_l": Vector3(0.77, 0.37, -0.36), &"shield": DuelPose.face(Vector3(0.97, 0.16, 0.03))})
		c.key(b, {&"shield": DuelPose.face(Vector3(0.95, 0.14, -0.26))})
	else:
		c.key(b - (0.73 if big else 0.15), {&"hand_l": Vector3(-0.33, -0.24, -0.94), &"shield": DuelPose.face(Vector3(0.28, 0, -0.96)), &"chest": Vector3(17, -36, 2), &"hand_r": Vector3(-0.35, -0.51, -0.78),
			&"weapon": axe, &"head": Vector3(-6 if big else 21, -14, 3)})
	if evade:
		c.key(b - 0.12, {&"hips": &"stay", &"chest": &"stay", &"hand_r": &"stay"})
		c.step(&"foot_l", b - 0.16, b + 0.16, Vector3(0.32, 0, -1.04), 0.11)
		c.step(&"foot_r", b - 0.10, b + 0.21, Vector3(0.39, 0, -0.96), 0.13)
		c.key(b, {&"hips": Vector3(0.12, 0.028, -0.23), &"chest": Vector3(-12, 18, -12),
			&"hand_l": Vector3(0.79, 0.29, -0.56), &"hand_r": Vector3(-0.27, 0.33, -0.69), &"head": Vector3(15, -22, 8)}, DuelClip.IN)
		c.key(b + 0.165, {&"hips": Vector3(0.36, 0.036, -0.96), &"chest": Vector3(-19, -13, -21)}, DuelClip.OUT)
		c.key(b + 0.225, {&"hips": Vector3(0.37, -0.09, -1.02), &"chest": Vector3(19, -8, 7)})
		c.key(b + 1.0, {&"hips": &"stay", &"head": Vector3(18, -48, 9)})
		c.step(&"foot_r", b + 1.01, b + 1.32, null)
		c.step(&"foot_l", b + 1.24, b + 1.57, null)
	elif fitted:
		# Turn under the raised shield. The bite folds the sword shoulder.
		c.key(b - 0.072, {&"hips": Vector3(-0.045, -0.012, 0.02),
			&"chest": Vector3(5, 12, 2), &"hand_r": Vector3(-0.39, -0.78, -0.37)})
		c.key(b, {&"hips": Vector3(-0.066, -0.052, 0.06), &"chest": Vector3(12, 29, 23),
			&"head": Vector3(-21, -24, -18), &"hand_r": Vector3(-0.22, -0.86, -0.26),
			&"hand_l": Vector3(0.75, -0.28, -0.53)})
		c.face(&"hurt", b - 0.001)
		c.key(b + 0.10, {&"hips": Vector3(-0.05, -0.115, 0.145), &"chest": Vector3(21, 35, 30),
			&"head": Vector3(-14, -26, -22)}, DuelClip.OUT)
		c.key(b + 0.175, {&"hips": Vector3(-0.043, -0.124, 0.159), &"chest": Vector3(17, 24, 22)})
		c.key(b + 0.25, {&"hips": Vector3(-0.126, -0.244, 0.238), &"chest": Vector3(17, 39, 36),
			&"head": Vector3(-19, -38, 10), &"hand_r": Vector3(-0.23, -0.69, 0.31)})
		c.step(&"foot_r", b + 0.063, b + 0.225, Vector3(-0.094, 0, 0.32), 0.084)
		c.key(b + 0.47, {&"hips": Vector3(-0.036, -0.16, -0.025), &"chest": Vector3(6, 9, 17),
			&"head": Vector3(-21, 14, -15), &"hand_r": Vector3(-0.67, -0.4, -0.58)})
		c.step(&"foot_r", b + 0.65, b + 1.04, null)
		c.face(&"normal", b + 0.84)
	else:
		c.key(b - (1.04 if big else 0.46), {&"hips": &"stay"})
		c.key(b - (0.73 if big else 0.15), {&"hips": Vector3(-0.122, -0.021, 0.045)})
		c.key(b, {&"hips": &"stay", &"chest": &"stay", &"hand_r": &"stay", &"head": &"stay"})
		c.face(&"hurt", b - 0.001)
		c.key(b + 0.09, {&"head": Vector3(-24, 19, -17), &"hand_r": Vector3(-0.62, -0.26, -0.72)}, DuelClip.OUT)
		c.key(b + (0.035 if big else 0.14), {&"hips": &"stay", &"chest": &"stay"})
		if big:
			c.key(b + 0.14, {&"hips": Vector3(-0.14, -0.119, 0.048), &"chest": Vector3(20, -34, 3)})
		c.key(b + 0.267, {&"hips": Vector3(-0.23, -0.205 if big else -0.105, 0.115), &"chest": Vector3(29, -19, 14),
			&"head": Vector3(29, -29, 19), &"hand_r": Vector3(-0.49, -0.64, -0.57)})
		var back := 0.32 if big else 0.18
		c.step(&"foot_r", b + (0.052 if big else 0.27), b + (0.26 if big else 0.46), Vector3(0, 0, -back), 0.13)
		c.step(&"foot_l", b + 0.33, b + 0.55, Vector3(0, 0, -back * 0.82), 0.065)
		c.key(b + 0.46, {&"hips": Vector3(0, -0.107 if big else 0.01, -back), &"chest": Vector3(-8 if big else -32, -46 if big else -8, -21),
			&"head": Vector3(-32, 18, -18), &"hand_r": Vector3(-0.8, 0.41, 0.2),
			&"hand_l": Vector3(0.86, 0.18, 0.22)}, DuelClip.OUT)
		c.key(b + 0.56, {&"hips": Vector3(0, -0.106, -back), &"chest": Vector3(19, -12, 9)})
		c.step(&"foot_l", b + 0.76, b + 1.08, null)
		c.step(&"foot_r", b + 1.02, b + 1.35, null)
		c.face(&"normal", b + 0.84)
	c.key(b + (1.6 if evade else 1.4), {&"hips": null, &"chest": null, &"hand_l": null,
		&"hand_r": null, &"weapon": null, &"shield": null, &"head": null})
	return c


static func command(cheer: bool, step_back: float = 0.0) -> DuelClip:
	var c := DuelClip.new()
	if step_back > 0.0:
		# Give the spring room. Keep the axe high behind the pointing arm.
		var back := Vector3.FORWARD * step_back * 0.48
		c.step(&"foot_r", 0.065, 0.43, back + Vector3(-0.05, 0, -0.034), 0.17)
		c.step(&"foot_l", 0.265, 0.66, back + Vector3(0.03, 0, 0.034), 0.16)
		c.key(0.065, {&"hips": &"stay"})
		c.key(0.345, {&"hips": back * 0.49 + Vector3(0.04, -0.055, 0)})
		c.key(0.635, {&"hips": back})
		c.key(0.55, {&"hand_r": Vector3(-0.43, -0.39, -0.51),
			&"weapon": DuelPose.aim(Vector3(-0.3, 0.91, -0.24), Vector3.BACK)})
		c.key(2.14, {&"hips": &"stay", &"hand_r": &"stay", &"weapon": &"stay"})
		c.step(&"foot_l", 2.15, 2.43, null, 0.076)
		c.step(&"foot_r", 2.39, 2.68, null, 0.081)
		c.key(2.41, {&"hips": back * 0.52 + Vector3(0.015, -0.035, 0)})
		c.key(2.70, {&"hips": null, &"hand_r": null, &"weapon": null})
	c.key(0.12, {&"head": Vector3(14, -22, 5), &"chest": Vector3(3, 8, 2), &"two_hand": 0.0})
	c.key(0.52 if cheer else 0.16, {&"hand_l": Vector3(0.14, 0.95, 0.23) if cheer else Vector3(-0.36, 0.38, 0.85),
		&"head": Vector3(-14 if cheer else 2, 13, -6), &"chest": Vector3(-12 if cheer else -8, -14 if cheer else -37, 7)}, DuelClip.OUT)
	if not cheer:
		c.key(0.38, {&"head": &"stay", &"chest": &"stay", &"hand_l": &"stay"})
		c.key(0.52, {&"hand_l": Vector3(-0.12, -0.24, 0.97)}, DuelClip.OUT)
	c.key(1.18, {&"head": Vector3(14, 10, 4), &"chest": Vector3(6, -8, 2)})
	c.key(1.72, {&"head": null, &"chest": null, &"hand_l": null, &"two_hand": null})
	return c

## Fold the weapon arm back beyond the head to leave the near cheek clear.
static func collapse(style: String) -> DuelClip:
	var c := DuelClips.death(false, style)
	c.key(0.89, {&"hand_r": Vector3(-0.21, 0.98, -0.15),
		&"weapon": DuelPose.aim(Vector3(-0.56, 0, -0.83), Vector3.UP)})
	return c


## The theatre starts the reaction at contact. Preserve the pull up to
## release, then join the seated half of the appropriate fall.
static func pulled(brace: DuelClip, at: float, style: String, lethal: bool) -> DuelClip:
	var out := DuelClip.new()
	out.face(&"hurt")
	out.key(DuelTheatre.INTO_IMPACT, {&"chest": &"stay", &"hips": &"stay", &"hand_r": &"stay", &"head": &"stay"})
	for channel: StringName in brace.tracks:
		for key: Array in brace.tracks[channel]:
			var t := float(key[0]) - at
			if t <= 0 or (lethal and t > 0.27):
				continue
			_copy_key(out, channel, key, t + DuelTheatre.INTO_IMPACT)
	if lethal:
		var down := DuelClips.death(false, style)
		# Keep the seated fall over the buckling knee. Move the final
		# foot targets with the pelvis to preserve the prone leg lengths.
		if style == DuelClips.SWORD:
			var seat: Vector3 = down.tracks[&"hips"].back()[1]
			var shift := Vector3.FORWARD * seat.z * 0.74
			for part: StringName in [&"hips", &"foot_l", &"foot_r"]:
				for k: Array in down.tracks[part]:
					if k[1] is Vector3:
						k[1] += shift
		for channel: StringName in down.tracks:
			if channel == &"foot_r":
				# The pulled boot starts ahead of the hips. Lift it again
				# before joining the slide into the seated pose.
				var boot: Array = down.tracks[channel].back()
				out.step(channel, 0.28, 0.56, boot[1], 0.15)
				continue
			for key: Array in down.tracks[channel]:
				if float(key[0]) > 0.27:
					_copy_key(out, channel, key, float(key[0]) + 0.12)
		if style == DuelClips.SWORD:
			# Pulled down sideways he would sink behind his own blade: it goes out beyond the shoulder.
			for key: Array in out.tracks[&"hand_r"]:
				if is_equal_approx(float(key[0]), 0.52):
					key[1] = Vector3(-0.96, -0.30, -0.40)
			for key: Array in out.tracks[&"weapon"]:
				if is_equal_approx(float(key[0]), 0.52):
					key[1] = DuelPose.aim(Vector3(-0.90, -0.50, -0.20), Vector3.UP)
		for event: StringName in down.moments:
			out.at(event, down.time_of(event) + 0.12)
		out.face(&"closed", 0.74)
	else:
		out.face(&"normal", 0.86)
	return out


static func _copy_key(out: DuelClip, channel: StringName, key: Array, t: float) -> void:
	out.key(t, {channel: key[1]}, key[2])
	if key.size() > 3:
		out.tracks[channel].back().append(key[3])


## Carry the blade up and away from the animal on recoil.
static func clear_axe(c: DuelClip, lethal: bool) -> void:
	var hands: Array = c.tracks[&"hand_r"]
	var blade: Array = c.tracks[&"weapon"]
	hands[0][1] = Vector3(-0.82, -0.16, -0.33) if lethal else Vector3(-0.43, -0.24, 0.55)
	blade[0][1] = DuelPose.aim(Vector3(-0.53, 0.38, -0.76) if lethal else Vector3(-0.42, 0.62, 0.68), Vector3.BACK)
	if lethal:
		hands[1][1] = Vector3(-0.92, -0.26, -0.19)
		blade[1][1] = DuelPose.aim(Vector3(-0.58, 0.12, -0.81), Vector3.UP)
