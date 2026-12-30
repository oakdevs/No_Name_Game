class_name DuelWingClips
extends RefCounted
## The movements of a lancer on a wyvern, animal and rider in one clip. See DuelWingPose for the channels.
##
## The guard is hover(). It attacks with a stroke up, a dive with folded wings, wings open right after the contact, past the
## target on the near side, a turn in the air and home; a critical comes from much higher up. All else happens on the spot.
## A flight is a line through a few points. Whenever the animal is low its wings are up, so that they stay off the ground.

const YAW: float = 14.0
## In guard: height above standing, how much of it the strokes make, and seconds of one beat.
const HOVER: float = 0.25
const BOB: float = 0.042
const BEAT: float = 1.05
## Strength of the strokes in guard.
const CALM: float = 0.68
const CAUGHT_LEAD: float = 0.20
## Part of the beat with the wings lowest, and the part in which the trunk is highest: it goes on rising after the stroke.
const DOWN: float = 0.38
const HIGHEST: float = 0.50
## Where the paws hang in guard, from where they are drawn up to in flight.
const HANG: Vector3 = Vector3(0.0, 0.0, 0.02)
## Seconds between two points of a flight line in a clip.
const STEP: float = 0.02


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _aim(x: float, y: float, z: float) -> Quaternion:
	return DuelPose.aim(Vector3(x, y, z), Vector3(0.0, -z, y + 0.001))


## Height of the trunk at a point of the beat, -1 to 1: it is lowest when the stroke begins and rises through all of it.
static func _carried(beat: float) -> float:
	var t: float = fposmod(beat, 1.0)
	return -cos(PI * t / HIGHEST) if t < HIGHEST else cos(PI * (t - HIGHEST) / (1.0 - HIGHEST))


static func guard(style: String, time: float, p: DuelPose) -> void:
	hover(style, time, p)


## An ordinary pose gets what it has channels for: the rider without the wyvern.
static func _as_wings(p: DuelPose) -> DuelWingPose:
	return p as DuelWingPose if p is DuelWingPose else DuelWingPose.new()


## In the air on the spot: every stroke down carries the trunk up, neck, paws and tail come later, the rider gives way.
static func hover(_style: String, time: float, p: DuelPose) -> void:
	var r: DuelWingPose = _as_wings(p)
	# The stroke down is quicker than the way up.
	var share: float = fposmod(time / BEAT, 1.0)
	var beat: float = share + 0.055 * sin(TAU * share)
	var slow: float = sin(time * TAU / 5.7 + 0.8)
	var breath: float = sin(time * TAU / 2.6)
	var high: float = _carried(beat)
	var late: float = _carried(beat - 0.14)
	var later: float = _carried(beat - 0.27)
	r.seat = 1.0
	r.flap = CALM
	r.beat = DuelWingPose.phase(beat)
	# Swept back a little, so that they never pass in front of the rider's face.
	r.wing_arm = _v(14.0, 28.0, 0.0)
	r.wing_fore = _v(16.0, 20.0, 0.0)
	r.wing_hand = _v(-4.0, 10.0, 0.0)
	r.fan = 74.0
	r.curl = 0.0
	r.billow = 0.0
	r.lean = 0.0
	r.air = 1.0
	r.tip = 20.0 - 14.0 * later
	r.ride = _v(0.010 * slow, HOVER + BOB * high, 0.012 * late)
	r.ride_rot = _v(-9.0 + 2.2 * late, YAW, 1.2 * slow)
	r.loin = 2.0 - 2.5 * high
	# The head stays where it is while the trunk goes up and down.
	r.neck = _v(5.0 + 7.0 * high, -YAW * 0.5 + 3.0 * slow, 0.0)
	r.poll = _v(3.0 - 2.0 * late, 0.0, 0.0)
	r.jaw = 5.0 + 2.5 * breath
	r.tail = _v(12.0 - 6.0 * late, 5.0 * slow, 0.0)
	r.hoof_hl = HANG + _v(0.0, -0.020 * later, 0.020 * late)
	r.hoof_hr = HANG + _v(0.0, -0.020 * late, -0.016 * late)
	r.wrist_l = Vector3.ZERO
	r.wrist_r = Vector3.ZERO
	r.hips = _v(0.0, 0.004 - 0.010 * late, 0.0)
	r.hips_rot = _v(4.0 + 1.5 * late, -YAW * 0.35, 0.0)
	r.chest = _v(3.0 - 2.5 * late, -YAW * 0.35, 0.0)
	r.head = _v(1.5 * late, -4.0 + 2.0 * slow, 0.0)
	r.hand_r = _v(-0.64, -0.50 + 0.02 * later, 0.52)
	r.weapon = _aim(-0.36, 0.90 - 0.02 * later, 0.42 + 0.03 * late)
	r.hand_l = _v(0.10, -0.46 + 0.02 * late, 0.57)
	_calm_rider(r)
	if r != p:
		p.copy_from(r)


## On the ground: paws and wrists carry and keep their places, the trunk breathes and shifts its weight between them.
static func stand(_style: String, time: float, p: DuelPose) -> void:
	var r: DuelWingPose = _as_wings(p)
	var breath: float = sin(time * TAU / 2.6)
	var late: float = sin(time * TAU / 2.6 - 0.9)
	var slow: float = sin(time * TAU / 5.7 + 0.8)
	r.fold()
	r.seat = 1.0
	r.flap = 0.0
	r.beat = DuelWingPose.phase(0.0)
	r.air = 0.0
	r.tip = 24.0 + 8.0 * slow
	r.ride = _v(0.014 * slow, -0.004 + 0.007 * breath, 0.006 * slow)
	r.ride_rot = _v(-7.0 - 0.8 * breath, YAW, 1.0 * slow)
	r.loin = 1.5 * breath
	r.neck = _v(5.0 + 2.5 * late, -YAW * 0.5 + 6.0 * slow, 0.0)
	r.poll = _v(2.0 - 1.5 * late, 3.0 * slow, 0.0)
	r.jaw = 5.0 + 3.0 * breath
	r.tail = _v(15.0 + 2.0 * late, 9.0 * slow, 0.0)
	var stance: Dictionary = DuelWyvern.stance(YAW)
	for channel: StringName in stance:
		r.set(channel, stance[channel])
	r.hips = _v(0.0, 0.002 * breath, 0.0)
	r.hips_rot = _v(3.0, -YAW * 0.35, 0.0)
	r.chest = _v(3.0 - 1.2 * breath, -YAW * 0.35, 0.0)
	r.head = _v(0.8 * late, -4.0 + 2.0 * slow, 0.0)
	r.hand_r = _v(-0.64, -0.50 + 0.006 * breath, 0.52)
	r.weapon = _aim(-0.36, 0.90, 0.42 + 0.01 * late)
	r.hand_l = _v(0.10, -0.46 + 0.004 * breath, 0.57)
	_calm_rider(r)
	if r != p:
		p.copy_from(r)


## What is the same in both.
static func _calm_rider(r: DuelWingPose) -> void:
	r.gait = 0.0
	r.run = 0.0
	r.ears = 0.0
	r.hoof_fl = Vector3.ZERO
	r.hoof_fr = Vector3.ZERO
	r.gaze = 0.7
	r.shield = DuelPose.face(_v(0.80, 0.0, 0.60))
	r.slide = 0.0
	r.two_hand = 0.0
	r.apart = -0.15
	r.stretch = 1.0
	r.plant = 0.0
	r.limp = 0.0
	r.foot_l = Vector3.ZERO
	r.foot_r = Vector3.ZERO
	r.foot_l_rot = _v(-4.0, 10.0, 0.0)
	r.foot_r_rot = _v(-4.0, -10.0, 0.0)


## The lance upright, its butt in front of the beating wing, for an animal turned to `yaw`: it is aimed on the stage and does not
## turn by itself.
static func _held(yaw: float) -> Quaternion:
	var way: Vector3 = _v(-0.30, 0.95, 0.06).rotated(Vector3.UP, deg_to_rad(yaw - YAW))
	return _aim(way.x, way.y, way.z)


# ---------------------------------------------------------------------------
# Lines through the air
# ---------------------------------------------------------------------------

## Keys a channel along a smooth line through these points: [time, value]. Speed never jumps on the way; it begins and ends at
## rest. The way to the first point is eased from wherever the channel is.
static func _line(c: DuelClip, channel: StringName, points: Array) -> void:
	c.key(points[0][0], {channel: points[0][1]}, DuelClip.SMOOTH)
	var n: int = points.size()
	var speeds: Array = []
	for i: int in range(n):
		if i == 0 or i == n - 1:
			speeds.append(points[i][1] * 0.0)
			continue
		var before: float = points[i][0] - points[i - 1][0]
		var after: float = points[i + 1][0] - points[i][0]
		var come: Variant = (points[i][1] - points[i - 1][1]) / before
		var go: Variant = (points[i + 1][1] - points[i][1]) / after
		speeds.append((come * after + go * before) / (before + after))
	for i: int in range(n - 1):
		var span: float = points[i + 1][0] - points[i][0]
		var count: int = maxi(1, ceili(span / STEP))
		for k: int in range(1, count + 1):
			var u: float = float(k) / float(count)
			var u2: float = u * u
			var u3: float = u2 * u
			c.key(points[i][0] + span * u, {channel: points[i][1] * (2.0 * u3 - 3.0 * u2 + 1.0) + speeds[i] * (span * (u3 - 2.0 * u2 + u)) + points[i + 1][1] * (3.0 * u2 - 2.0 * u3) + speeds[i + 1] * (span * (u3 - u2))}, DuelClip.LINEAR)


## Beats the wings: [time, beat], beats counted on. The first point is reached the short way round.
static func _strokes(c: DuelClip, points: Array) -> void:
	c.key(points[0][0], {&"beat": DuelWingPose.phase(points[0][1])}, DuelClip.SMOOTH)
	for i: int in range(points.size() - 1):
		var span: float = points[i + 1][0] - points[i][0]
		var count: int = maxi(1, ceili(span / STEP))
		for k: int in range(1, count + 1):
			var u: float = float(k) / float(count)
			c.key(points[i][0] + span * u, {&"beat": DuelWingPose.phase(lerpf(points[i][1], points[i + 1][1], u))}, DuelClip.LINEAR)


## Wings swept back along the flanks for a dive.
static func _dive_wings() -> Dictionary:
	return {&"wing_arm": _v(28, 60, 0), &"wing_fore": _v(2, 62, 0), &"wing_hand": _v(-4, 80, 0), &"fan": 20.0}


## Wings wide open and high, to catch the air; `back` degrees further back, so that the near one leaves the rider free when the
## animal turns its breast to the far side.
static func _open_wings(back: float = 0.0) -> Dictionary:
	return {&"wing_arm": _v(38, 16 + back, 0), &"wing_fore": _v(52, 6 + back, 0), &"wing_hand": _v(18, -4 + back, 0), &"fan": 82.0}


## All that a flight gives back at its end.
static func _give_back(c: DuelClip, t: float, channels: Array[StringName]) -> void:
	for channel: StringName in channels:
		c.key(t, {channel: null}, DuelClip.SMOOTH)


# ---------------------------------------------------------------------------
# Attack
# ---------------------------------------------------------------------------

## Vexis holds the lance aloft before dropping almost vertically. The lighter animal
## banks away, sights down the shaft and comes back low across the ground.
## Both meet the same fitted point so that a parry can take over on that frame.
static func _stoop(a: float, rise: float, royal: bool, taller: float = 0.0) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	var hit: float = 1.26 if royal else 1.225
	var push: float = hit - (0.29 if royal else 0.26)
	var high: float = 1.26 if royal else 1.00
	var low: float = lerpf(-0.02, 0.12, smoothstep(1.7, 2.3, a))
	# Keep room below the saddle for a descending point, even over a small shield.
	if royal:
		low += maxf(0.42 - 1.35 * taller * (1.0 - smoothstep(1.70, 2.10, a)), 0.0)
	var slope: float = (-0.72 if royal else -0.16) + rise
	# At saddle distance the other rider slips to the far side.
	var saddle: float = smoothstep(1.70, 2.10, a)
	var across: float = 0.27 + 0.11 * saddle
	# Feed the shaft forward on a long pass so the two mounts never meet.
	c.key(0.62, {&"slide": -0.04 if royal else 0.20})
	c.key(hit - (0.29 if royal else 0.18), {&"slide": &"stay"})
	c.key(hit - (0.11 if royal else 0.035), {&"slide": (-0.07 if royal else -0.12) + 0.16 * saddle})
	c.key(hit, {&"slide": 0.14 + 0.13 * saddle if royal else 0.23 * saddle}, DuelClip.LINEAR)
	c.face(&"effort").face(&"normal", hit + 0.42)
	c.at(&"gather", 0.0).at(&"whirl", 0.18).at(&"push", push).at(&"swing", hit - 0.19).at(&"contact", hit)
	# Drop under the first stroke. The claws trail on the way up, then reach for prey.
	var crown: Vector3 = _v(0, high, -0.20) if royal else _v(0.35, high, -0.34)
	var poised: Vector3 = _v(-14, 0, 0) if royal else _v(5, -14, -19)
	_line(c, &"ride", [
		[0.16, _v(0, 0.13, -0.13)], [0.35, _v(0, 0.68, -0.22)],
		[0.61, crown], [push - 0.08, crown + _v(0, 0.02, 0.03)],
		[push, crown + _v(-0.02, -0.02, 0.08)],
		[hit - 0.11, _v(-0.04 if royal else 0.16, low + (0.49 if royal else 0.25), a * (0.42 if royal else 0.22))],
		[hit - 0.04, _v(-0.04, low + (0.12 if royal else 0.04), a * (0.78 if royal else 0.66))], [hit, _v(-0.04, low, a)]])
	_line(c, &"ride_rot", [
		[0.16, _v(1, 8, 0)], [0.38, _v(-33, 4, 0)], [0.63, poised],
		[push - 0.05, poised + _v(3, 0, 0)], [hit - 0.13, _v(27 if royal else 22, -4, 1 if royal else -23)],
		[hit - 0.04, _v(24 if royal else 17, -3, 0 if royal else -28)], [hit, _v(20 if royal else 11, -3, 0 if royal else -32)]])
	_strokes(c, [[0.15, 0.97], [0.37, 1.0 + DOWN], [0.62, 1.92]])
	c.key(0.15, _open_wings(42))
	c.key(0.15, {&"flap": 0.80})
	c.key(0.37, {&"flap": 0.94})
	c.key(0.63, {&"flap": 0.0})
	c.key(0.63, _open_wings(42) if royal else _spread())
	c.key(push - 0.04, _open_wings(42) if royal else _spread())
	c.key(hit - 0.12, _dive_wings())
	c.key(hit, _dive_wings() if royal else _banked())
	_line(c, &"neck", [[0.16, _v(20, 0, 0)], [0.39, _v(-8, 2, 0)], [0.66, _v(32 if royal else 12, 5, 0)], [push, _v(28, 3, 0)], [hit - 0.11, _v(-8, 20, 0)], [hit, _v(-10, 42, 0)]])
	_line(c, &"poll", [[0.35, _v(12, 0, 0)], [push, _v(6, 0, 0)], [hit, _v(-4, 0, 0)]])
	_line(c, &"jaw", [[0.16, 2.0], [0.45, 29.0], [0.70, 3.0], [push, 2.0], [hit, 30.0]])
	_line(c, &"tail", [[0.17, _v(0, 0, 0)], [0.44, _v(-10, 0, 0)], [push, _v(12, 0 if royal else 26, 0)], [hit, _v(-4, 0, 0)]])
	_line(c, &"tip", [[0.17, 40.0], [push, 26.0], [hit, 10.0]])
	_paws(c, 0.15, 0.04)
	_paws(c, 0.37, -0.03, -0.06)
	_paws(c, 0.65, 0.02, 0.19)
	_paws(c, push, 0.01, 0.22)
	_paws(c, hit - 0.14, 0.075)
	if royal:
		_paws(c, hit - 0.03, 0.08, 0.30)
	else:
		# The near foot hooks forward while the other leg trails the turn.
		c.key(hit, {&"hoof_hr": _v(-0.055, -0.115, 0.62), &"hoof_hl": _v(0, 0.15, 0.12)})
	c.key(0.16, {&"hips_rot": _v(12, -4, 0), &"chest": _v(18, -4, 0), &"head": _v(-6, 0, 0), &"hand_l": _v(-0.06, -0.62, 0.52), &"hand_r": _v(-0.68, -0.44, 0.58), &"weapon": _held(8)})
	c.key(0.39, {&"hips_rot": _v(17, -4, 0), &"chest": _v(10, -8, 0), &"head": _v(5, 0, 0), &"hand_r": _v(-0.54, -0.12, 0.80), &"weapon": _aim(-0.24, 1, 0.16)})
	var cocked: Vector3 = _v(-0.36, 0.97, 0.37) if royal else _v(-0.62, 0.06, 0.80)
	c.key(0.64, {&"hand_r": cocked, &"weapon": _aim(-0.08, 0.42, 1) if royal else _aim(-0.10, -0.32, 1), &"hips_rot": _v(9, -8, 0), &"chest": _v(0, 6, 0) if royal else _v(23, 8, 10), &"head": _v(22 if royal else 12, 2, 0)})
	c.key(push, {&"hand_r": cocked + _v(0, 0, -0.03), &"weapon": _aim(-0.03, 0.50 if royal else -0.30, 1), &"chest": &"stay", &"hips_rot": &"stay"})
	c.key(hit - 0.10, {&"hips": _v(0, 0.026, 0.03), &"hips_rot": _v(12, -2, 0), &"chest": _v(18, 0, 0), &"head": _v(-10, -4, 0), &"hand_l": _v(-0.02, -0.52, 0.66), &"weapon": _aim(0.04, slope + (0.40 if royal else -0.14), 1), &"hand_r": _v(-0.61, 0.24, 0.57) if royal else _v(-0.74, -0.10, 0.32)}, DuelClip.IN if royal else DuelClip.SMOOTH)
	c.key(hit, {&"weapon": _aim(across, slope, 1), &"hand_r": _v(-0.34 if royal else -0.39, -0.42, 0.64), &"chest": _v(20, 20, 0), &"hips_rot": _v(16, 4, 0), &"head": _v(-14, -18, 0), &"hips": _v(0, 0.030, 0.045)}, DuelClip.LINEAR if royal else DuelClip.IN)
	_brake(c, hit, a, low, false)
	return c


## The leading edges stay swept until the shaft is clear.
static func _banked() -> Dictionary:
	return {&"wing_arm": _v(13, 65, 0), &"wing_fore": _v(5, 58, 0), &"wing_hand": _v(-10, 36, 0), &"fan": 62.0}


static func _spread() -> Dictionary:
	return {&"wing_arm": _v(14, 66, 0), &"wing_fore": _v(6, 52, 0), &"wing_hand": _v(-14, 16, 0), &"fan": 78.0}


## Once the final fit is known, replace only the part after the hit.
static func finish(c: DuelClip) -> void:
	var hit: float = c.time_of(&"contact")
	for channel: StringName in c.tracks:
		var keys: Array = c.tracks[channel]
		while not keys.is_empty() and float(keys.back()[0]) > hit + 0.0001:
			keys.pop_back()
	_brake(c, hit, c.approach, c.tracks[&"ride"].back()[1].y, true)


## The wings take the weight. Pull the point straight back before raising it.
## On a kill the downstroke carries it up into a rear. Keep that shape until victory takes over.
static func _brake(c: DuelClip, t: float, a: float, low: float, kills: bool) -> void:
	# Clear the opposing mount's brow as its rider falls away.
	var strike: Quaternion = c.tracks[&"weapon"].back()[1]
	var clear: Quaternion = Quaternion(Vector3.RIGHT, -0.34 * smoothstep(1.70, 2.10, a)) * strike
	var bank: bool = c.tracks[&"ride_rot"].back()[1].z < -5.0
	var side: float = -0.34 if bank else 0.0
	var hold: float = t + 0.14
	var back: float = t + (0.395 if kills else 0.49)
	var home: float = t + 0.70
	var perch: Vector3 = _v(0, 0.48, 0.04)
	var rear: Vector3 = _v(-9 if bank else -14, 13, -12 if bank else 7)
	# End both splines at rest before looking down.
	var flight: Array = [
		[t + 0.06, _v(-0.05 + side * 0.26, low + (0.06 if bank else -0.12), a + 0.045)],
		[hold, _v(-0.06 + side * 0.6, low + (0.17 if bank else -0.18), a - 0.06)],
		[t + 0.29, _v(side, 0.44, a * (0.32 if kills else 0.73))],
		[back, perch if kills else _v(side, 0.42, a * 0.43)]]
	var turn: Array = [
		[t + 0.07, _v(-5, -8 if bank else 0, -36 if bank else 0)],
		[hold, _v(-12, -12 if bank else 3, -30 if bank else 0)],
		[back, rear if kills else _v(-19, 8, 0)]]
	if not kills:
		flight.append([home, _v(0, HOVER, 0)])
		turn.append([home, _v(-9, YAW, 0)])
	_join(c, &"ride", t, _v(side * 4, 0, 2.2), flight)
	_join(c, &"ride_rot", t, _v(-80, 0, 0), turn)
	if kills:
		c.key(home, {&"ride": perch, &"ride_rot": rear}, DuelClip.HOLD)
	c.key(t + 0.075, _spread() if bank else _open_wings(43), DuelClip.OUT)
	c.key(hold, _open_wings(48) if not bank else _banked())
	var mantle: Dictionary = {&"wing_arm": _v(60, 48, 0), &"wing_fore": _v(69, 37, 0), &"wing_hand": _v(49, 24, 0), &"fan": 86.0}
	c.key(back, mantle if kills else _open_wings(38))
	c.key(t + 0.07, {&"neck": _v(-4, 36, 0), &"poll": _v(3, 0, 0), &"jaw": 24.0, &"tail": _v(-12, 0, 0), &"tip": 30.0})
	c.key(hold, {&"neck": _v(19, 18, 0), &"jaw": 4.0})
	c.key(back, {&"neck": _v(29 if kills else 12, -6, 0), &"jaw": 32.0 if kills else 7.0, &"tail": _v(-6, 0, 0)})
	if bank:
		c.key(t + 0.09, {&"hoof_hr": _v(-0.055, -0.11, 0.675), &"hoof_hl": _v(0, 0.08, 0.26)})
	else:
		_paws(c, t + 0.07, 0.05, 0.36)
	_paws(c, back, 0.02, 0.18 if kills else 0.05)
	c.key(t + 0.055, {&"hand_r": _v(-0.75, -0.24, 0.34), &"weapon": clear, &"chest": _v(12, 6, 0)}, DuelClip.OUT)
	c.key(hold, {&"hand_r": _v(-0.61, -0.06, 0.81), &"weapon": _aim(-0.04, 0.02, 1), &"chest": _v(7, -4, 0)})
	c.key(hold + 0.10, {&"hand_r": _v(-0.57, 0.09, 0.79), &"weapon": _aim(-0.22, 0.36, 1), &"hips": Vector3.ZERO, &"hips_rot": _v(10, -4, 0), &"chest": _v(6, -6, 0), &"head": _v(-2, 0, 0)})
	c.key(t + 0.10, {&"slide": 0.09})
	c.key(back, {&"slide": 0.17 if kills else 0.04})
	c.key(home, {&"slide": 0.15 if kills else null})
	c.at(&"wake", t - 0.085).at(&"buffet", t + 0.085).at(&"free", home)
	if kills:
		c.key(back, {&"hand_r": _v(-0.32, 0.60, 0.89), &"weapon": _aim(-0.16, 1, 0.81 if bank else 0.40), &"hips_rot": _v(18, -4, 0), &"head": _v(14, -5, 0)})
		c.key(home, {&"hand_r": &"stay", &"weapon": &"stay", &"hips_rot": &"stay", &"head": _v(26, -6, 0), &"jaw": 8.0, &"neck": _v(36, -6, 0)})
		c.key(home, mantle)
		_strokes(c, [[hold, 0.0], [t + 0.28, DOWN], [back, 0.99]])
		c.key(hold, {&"flap": 0.46 if bank else 0.66})
		c.key(back, {&"flap": 0.0})
		c.key(home + 0.145, {&"hand_r": _v(-0.49, 0.04, 0.91), &"weapon": _held(12)})
		c.key(home + 0.21, {&"slide": 0.20})
		c.key(home + 0.25, {&"slide": null})
		_give_back(c, home + 0.25, FLIGHT + RIDER)
	else:
		c.key(t + 0.40, {&"hand_r": _v(-0.52, 0.12, 0.84), &"weapon": _aim(-0.25, 0.83, 0.55)}, DuelClip.LINEAR)
		c.key(back + 0.03, {&"hand_r": _v(-0.66, -0.12, 0.79), &"weapon": _held(8)})
		_recover(c, hold, home + 0.17, 0.0, 0.46 if bank else 0.78)


## Keep the weapon-specific arm work. The point catches the chest first. On the
## slanting pass it takes one shoulder with it and the far boot has to follow.
static func struck(c: DuelClip, style: String, lethal: bool, bank: bool) -> void:
	if style not in [DuelStyles.SWORD, DuelStyles.AXE, DuelStyles.GREATAXE]:
		return
	var twist: float = 1.0 if bank else 0.0
	if lethal:
		c.without([&"hips", &"hips_rot", &"chest", &"head", &"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot", &"gaze"])
	else:
		for channel: StringName in [&"hips", &"hips_rot", &"chest", &"head"]:
			var first: Array = c.tracks[channel][0]
			first[0] = 0.059
			first[2] = DuelClip.LINEAR
		c.tracks[&"chest"][0][1] = _v(-27, 68, -31) if bank else _v(14, 12, -8)
		c.tracks[&"hips"][0][1] = _v(-0.14, 0.09, -0.19) if bank else _v(0, -0.19, -0.13)
		if not bank:
			# Drive the knees down first. The rear boot catches the shove.
			c.tracks[&"hips_rot"][0][1] = _v(6, -12, 0)
			c.tracks[&"head"][0][1] = _v(23, -7, 0)
			c.without([&"foot_r", &"foot_l", &"foot_l_rot", &"foot_r_rot"])
			c.key(0.14, {&"foot_l_rot": &"stay", &"foot_r_rot": _v(14, -40, 0)})
			c.key(0.21, {&"foot_l_rot": _v(-15, 0, 0), &"foot_r_rot": _v(0, -42, 0)})
			c.key(0.29, {&"foot_l_rot": _v(0, 6, 0)})
			c.key(0.66, {&"foot_l_rot": &"stay", &"foot_r_rot": &"stay"})
			c.key(0.92, {&"foot_l_rot": null, &"foot_r_rot": null})
			c.step(&"foot_r", 0.035, 0.21, _v(-0.06, 0, -0.52), 0.075, DuelClip.OUT)
			c.step(&"foot_l", 0.14, 0.29, _v(0.05, 0, -0.26), 0.05)
			c.step(&"foot_l", 0.66, 0.84, null, 0.05)
			c.step(&"foot_r", 0.74, 0.94, null, 0.05)
		for channel: StringName in [&"hips", &"foot_l", &"foot_r"]:
			for k: Array in c.tracks[channel]:
				if k[1] is Vector3 and k[0] > 0.20:
					k[1] += _v(-0.29 * twist, 0, -0.17)
	var jolt: Dictionary = {&"hips": _v(0, 0.01, -0.035), &"hips_rot": _v(-6, 3, 0), &"chest": _v(-19, 10 + twist * 12, -7), &"head": _v(-21, -10, -5)}
	if not bank:
		jolt[&"hips"] = _v(0, -0.049, -0.03)
		jolt[&"chest"] = _v(-5, 8, -6)
	for channel: StringName in jolt:
		if not c.tracks.has(channel):
			c.tracks[channel] = []
		(c.tracks[channel] as Array).push_front([DuelExchange.HELD, jolt[channel], DuelClip.OUT])
	if not lethal:
		return
	# Roll onto the back in mid-air. The heels are still up when the shoulders land.
	c.key(0.070, {&"hips": _v(-0.09 * twist, 0.13, -0.37), &"hips_rot": _v(-30, 8 * twist, 0), &"chest": _v(-32, 14 + 26 * twist, -9), &"head": _v(-12, -15, -5)}, DuelClip.LINEAR)
	c.key(0.13, {&"hips": _v(-0.14 * twist, 0.17, -0.66), &"hips_rot": _v(-62, 6 * twist, 5), &"chest": _v(-15, 15, -6), &"head": _v(6, -7, 0)}, DuelClip.LINEAR)
	c.key(0.225, {&"hips": _v(-0.05, -0.035, -0.96), &"hips_rot": _v(-84, -5, 0), &"chest": _v(-1, 6, 0), &"head": _v(10, 2, 0), &"gaze": 0.0}, DuelClip.LINEAR)
	c.key(0.315, {&"hips": _v(-0.02, -0.47, -1.13), &"hips_rot": _v(-86, -6, 0), &"chest": _v(-4, 2, 0), &"head": _v(-10, 8, 0)}, DuelClip.LINEAR)
	c.key(0.36, {&"hips": _v(-0.02, -0.39, -1.16), &"chest": _v(5, 2, 0), &"head": _v(10, 12, 0)}, DuelClip.OUT)
	c.key(0.45, {&"hips": _v(-0.02, -0.50, -1.17), &"chest": _v(-2, 2, 0), &"head": _v(4, 14, 0)}, DuelClip.IN)
	c.key(0.85, {&"head": _v(2, 26, 0)})
	c.key(30.0, {&"head": &"stay"})
	c.key(0.024, {&"foot_l": &"stay", &"foot_r": &"stay"}, DuelClip.HOLD)
	c.key(0.16, {&"foot_l": _v(0.06, 0.37, -0.18), &"foot_r": _v(-0.09, 0.21, -0.36), &"foot_l_rot": _v(-35, 10, 0), &"foot_r_rot": _v(-12, -22, 0)})
	c.key(0.30, {&"foot_l": _v(0.09, 0.53, -0.52), &"foot_r": _v(-0.08, 0.32, -0.68)})
	c.key(0.415, {&"foot_r": _v(-0.08, 0, -0.77), &"foot_r_rot": _v(-10, -30, 0)}, DuelClip.IN)
	c.key(0.49, {&"foot_l": _v(0.09, 0, -0.55), &"foot_l_rot": _v(-58, 20, 0)}, DuelClip.IN)
	c.at(&"seat", 0.31).at(&"fall", 0.315).at(&"still", 0.85)


static func attack(_style: String, crit: bool, a: float, rise: float = 0.0, fighter: String = "") -> DuelClip:
	if crit:
		return _stoop(a, rise, fighter == "vexis", (FigureSizes.beast(DuelMount.beast_of(fighter)) - 1.0) * DuelWyvern.RISES)
	return _dive(a, rise)


## An ordinary pass continues past the opponent.
static func _dive(a: float, rise: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	c.face(&"effort")
	var top: float = 0.50
	var high: float = HOVER + 0.40
	var tc: float = top + 0.24 + 0.055 * maxf(a, 0.5)
	# Someone in a saddle is met higher up.
	var low: float = lerpf(-0.02, 0.12, smoothstep(1.7, 2.3, a))
	# Gathers low with the wings high, is thrown up by the stroke, tips over at the top and falls.
	var way: Array = [[0.15, _v(0.0, HOVER - 0.09, -0.07)], [0.33, _v(0.0, HOVER + 0.19, -0.02)]]
	var turn: Array = [[0.15, _v(-6, 7, 0)], [0.33, _v(-27, 3, 0)]]
	way.append_array([[top, _v(-0.03, high, 0.17 + 0.05 * a)], [lerpf(top, tc, 0.45), _v(-0.04, lerpf(high, low, 0.36), 0.17 + 0.27 * a)], [tc, _v(-0.04, low, a)]])
	turn.append_array([[top, _v(-4, 0, 3)], [lerpf(top, tc, 0.42), _v(29, -2, 3)], [tc - 0.03, _v(15, -3, 0)], [tc, _v(11, -3, 0)]])
	_line(c, &"ride", way)
	_line(c, &"ride_rot", turn)
	c.at(&"push", 0.17)
	_strokes(c, [[0.15, 0.96], [0.33, 1.0 + DOWN], [top, 1.92]])
	c.key(0.15, {&"flap": 0.80}, DuelClip.SMOOTH)
	c.key(0.36, {&"flap": 0.80}, DuelClip.LINEAR)
	c.key(top - 0.10, {&"flap": 1.0}, DuelClip.LINEAR)
	c.key(top + 0.06, {&"flap": 0.0}, DuelClip.SMOOTH)
	c.key(top - 0.12, {&"wing_arm": &"stay", &"wing_fore": &"stay", &"wing_hand": &"stay", &"fan": &"stay"}, DuelClip.HOLD)
	c.key(top + 0.08, _dive_wings(), DuelClip.SMOOTH)
	c.key(tc - 0.02, _dive_wings(), DuelClip.LINEAR)
	# The neck draws back like a spring and shoots out in the dive.
	_line(c, &"neck", [[0.17, _v(-14, -2, 0)], [top - 0.14, _v(-10, 0, 0)], [top + 0.04, _v(10, 8, 0)], [tc - 0.05, _v(-14, 34, 0)], [tc, _v(-20, 40, 0)]])
	_line(c, &"poll", [[0.17, _v(12, 0, 0)], [top - 0.14, _v(4, 0, 0)], [top + 0.04, _v(4, 0, 0)], [tc, _v(10, -22, 0)]])
	_line(c, &"jaw", [[0.17, 2.0], [0.40, 4.0], [tc - 0.12, 12.0], [tc, 25.0]])
	_line(c, &"tail", [[0.17, _v(2, 0, 0)], [top - 0.14, _v(-8, 0, 0)], [top + 0.06, _v(-8, 0, 0)], [tc, _v(-4, 0, 0)]])
	_line(c, &"tip", [[0.17, 40.0], [top - 0.10, 14.0], [tc, 10.0]])
	_paws(c, 0.17, 0.02)
	_paws(c, 0.34, -0.05)
	_paws(c, top + 0.05, 0.03)
	_paws(c, tc - 0.06, 0.075)
	# The rider rises with the stroke, brings the lance down at the top and lies along the neck in the dive.
	c.key(0.16, {&"hips": _v(0, -0.004, -0.01), &"hips_rot": _v(8, -4, 0), &"chest": _v(12, -4, 0), &"head": _v(-4, 0, 0), &"hand_l": _v(0.28, -0.40, 0.52)}, DuelClip.SMOOTH)
	c.key(0.34, {&"hips": _v(0, 0.012, 0.0), &"hips_rot": _v(16, -4, 0), &"chest": _v(8, -8, 0), &"head": _v(2, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.20, {&"hand_r": _v(-0.64, -0.46, 0.62), &"weapon": _held(7.0)}, DuelClip.SMOOTH)
	c.key(0.38, {&"hand_r": _v(-0.64, -0.32, 0.62), &"weapon": _aim(-0.28, 0.92, 0.22)}, DuelClip.SMOOTH)
	var slope: float = -0.16 + rise
	c.key(top + 0.10, {&"weapon": _aim(0.02, slope - 0.06, 1.0), &"hand_r": _v(-0.46, -0.46, 0.10)}, DuelClip.SMOOTH)
	c.key(top + 0.08, {&"hips": _v(0, 0.026, 0.03), &"hips_rot": _v(12, -2, 0), &"chest": _v(20, 4, 0), &"head": _v(-10, -4, 0), &"hand_l": _v(0.30, -0.40, 0.56)}, DuelClip.SMOOTH)
	c.key(tc - 0.08, {&"weapon": _aim(0.16, slope, 1.0), &"hand_r": _v(-0.46, -0.48, -0.46), &"chest": _v(18, -2, 0), &"hips_rot": _v(14, 0, 0)}, DuelClip.SMOOTH)
	c.key(tc, {&"weapon": _aim(0.21, slope, 1.0), &"hand_r": _v(-0.34, -0.42, 0.64), &"chest": _v(20, 20, 0), &"hips_rot": _v(16, 4, 0), &"head": _v(-14, -18, 0), &"hips": _v(0, 0.030, 0.045)}, DuelClip.IN_HARD)
	c.at(&"swing", tc - 0.16).at(&"contact", tc)
	_past(c, tc, a)
	return c


## Moves both paws together: `up` metres above where they hang in guard.
static func _paws(c: DuelClip, t: float, up: float, ahead: float = 0.0) -> void:
	c.key(t + 0.03, {&"hoof_hl": HANG + _v(0, up, ahead), &"hoof_hr": HANG + _v(0, up * 0.85, ahead)}, DuelClip.SMOOTH)


## After the contact: the wings snap open, it is carried past the target on the near side, turns there and flies home.
static func _past(c: DuelClip, tc: float, a: float) -> void:
	var low: float = c.tracks[&"ride"].back()[1].y
	var home: float = tc + 0.70 + 0.10 * a
	var there: float = home + 0.30
	c.face(&"normal", tc + 0.22)
	# The flight goes on from the speed of the dive, so the line begins a little before the contact.
	var from: float = c.tracks[&"ride"].back()[0]
	assert(absf(from - tc) < 0.001)
	# Start back before the downstroke. At the near edge of the turn even a wing well in front of
	# the other fighter can sweep across the face in the picture.
	var back: float = minf(0.90, a * 0.48)
	_join(c, &"ride", tc, _v(-0.60, 0.3, 3.2), [
		[tc + 0.12, _v(-0.32, 0.24 + low, a + 0.14)], [tc + 0.27, _v(-0.84, 0.62 + low, a + 0.06 - 0.36 * back)],
		[tc + 0.42, _v(-1.02, 0.70 + low * 0.5, a - 0.17 - back)], [tc + 0.58, _v(-0.86, 0.58, a * 0.72 - 0.16 - 0.64 * back)],
		[home, _v(-0.16, HOVER + 0.10, 0.02)], [there, _v(0.0, HOVER, 0.0)],
	])
	_join(c, &"ride_rot", tc, _v(-60, -30, 0), [
		[tc + 0.11, _v(-22, -26, 8)], [tc + 0.27, _v(-16, -98, 18)], [tc + 0.42, _v(-6, -160, 12)], [tc + 0.58, _v(4, -186, 4)],
		[home - 0.10, _v(-18, -176, -4)], [lerpf(home, there, 0.30), _v(-26, -96, 10)], [there, _v(-10, YAW, 0)],
	])
	c.key(tc + 0.04, _dive_wings(), DuelClip.LINEAR)
	c.key(tc + 0.17, _open_wings(), DuelClip.OUT)
	c.key(tc + 0.14, {&"flap": 1.0}, DuelClip.SMOOTH)
	c.key(home - 0.10, {&"flap": 0.68}, DuelClip.LINEAR)
	_strokes(c, [[tc + 0.10, -0.04], [tc + 0.24, 0.06], [tc + 0.44, DOWN], [tc + 0.62, 1.0], [home - 0.04, 1.0 + DOWN], [home + 0.20, 2.0]])
	_join(c, &"neck", tc, Vector3.ZERO, [[tc + 0.14, _v(-14, 12, 0)], [tc + 0.34, _v(-6, -14, 0)], [tc + 0.55, _v(4, -6, 0)], [home, _v(-10, 14, 0)], [there, _v(4, -7, 0)]])
	_join(c, &"poll", tc, Vector3.ZERO, [[tc + 0.14, _v(6, -4, 0)], [tc + 0.40, _v(4, -8, 0)], [there, _v(3, 0, 0)]])
	_join(c, &"jaw", tc, 0.0, [[tc + 0.16, 20.0], [tc + 0.34, 4.0], [there, 5.0]])
	_join(c, &"tail", tc, Vector3.ZERO, [[tc + 0.20, _v(-10, 16, 0)], [tc + 0.45, _v(4, 10, 0)], [home, _v(-14, -14, 0)], [there + 0.05, _v(-9, 0, 0)]])
	c.key(there, {&"tip": 58.0}, DuelClip.SMOOTH)
	_paws(c, tc + 0.05, 0.07, 0.03)
	_paws(c, tc + 0.18, 0.0, 0.03)
	_paws(c, tc + 0.40, 0.03)
	_paws(c, home, -0.04, 0.06)
	# The arm takes the lance back, then it goes up. It is aimed on the stage, so it has to turn along with the animal.
	c.key(tc + 0.03, {&"hand_r": _v(-0.36, -0.36, 0.94), &"weapon": &"stay", &"chest": _v(22, 24, 0)}, DuelClip.LINEAR)
	c.key(tc + 0.10, {&"hand_r": _v(-0.60, -0.46, 0.0), &"weapon": _aim(-0.36, -0.02, 0.93), &"hips": _v(0, 0.01, 0.0)}, DuelClip.OUT)
	c.key(tc + 0.17, {&"hand_r": _v(-0.74, -0.40, 0.06), &"weapon": _aim(-0.88, 0.34, 0.35)}, DuelClip.LINEAR)
	c.key(tc + 0.30, {&"hand_r": _v(-0.66, -0.40, 0.60), &"weapon": _held(-108.0)}, DuelClip.SMOOTH)
	c.key(tc + 0.14, {&"hips_rot": _v(6, -6, 0), &"chest": _v(2, -6, 0), &"head": _v(-4, 0, 0), &"hand_l": _v(0.28, -0.40, 0.52)}, DuelClip.SMOOTH)
	c.key(tc + 0.40, {&"hips_rot": _v(8, -8, 0), &"chest": _v(10, -12, -6), &"head": _v(0, -10, 0), &"weapon": _held(-155.0), &"hand_r": _v(-0.64, -0.46, 0.62)}, DuelClip.SMOOTH)
	c.key(home, {&"hips_rot": _v(12, 6, 0), &"chest": _v(8, 10, 4), &"head": _v(-2, 8, 0), &"weapon": _held(-150.0), &"hand_r": _v(-0.64, -0.46, 0.62)}, DuelClip.SMOOTH)
	c.key(lerpf(home, there, 0.30), {&"weapon": _held(-96.0)}, DuelClip.LINEAR)
	c.key(lerpf(home, there, 0.65), {&"weapon": _held(-30.0)}, DuelClip.LINEAR)
	var end: float = there + 0.20
	_give_back(c, end, [&"ride", &"ride_rot", &"neck", &"poll", &"jaw", &"tail", &"tip", &"flap", &"beat", &"wing_arm", &"wing_fore", &"wing_hand", &"fan", &"hoof_hl", &"hoof_hr"])
	_give_back(c, there + 0.10, [&"hips", &"hips_rot", &"chest", &"head", &"hand_r", &"hand_l", &"weapon"])
	c.at(&"free", there - 0.04)


## Goes on with a line that already has speed `speed` at `t`, where its last key is.
static func _join(c: DuelClip, channel: StringName, t: float, speed: Variant, points: Array) -> void:
	var last: Variant = c.tracks[channel].back()[1]
	var span: float = points[0][0] - t
	var next: Variant = (points[1][1] - last) / (points[1][0] - t) if points.size() > 1 else last * 0.0
	var count: int = maxi(1, ceili(span / STEP))
	for k: int in range(1, count + 1):
		var u: float = float(k) / float(count)
		var u2: float = u * u
		var u3: float = u2 * u
		c.key(t + span * u, {channel: last * (2.0 * u3 - 3.0 * u2 + 1.0) + speed * (span * (u3 - 2.0 * u2 + u)) + points[0][1] * (3.0 * u2 - 2.0 * u3) + next * (span * (u3 - u2))}, DuelClip.LINEAR)
	var rest: DuelClip = DuelClip.new()
	_line_from(rest, channel, points, next)
	# The last sample above already gave the first point of the rest.
	(rest.tracks[channel] as Array).pop_front()
	(c.tracks[channel] as Array).append_array(rest.tracks[channel])
	c.length = maxf(c.length, rest.length)


## Like _line, but it is already moving at the first point, which is not keyed again.
static func _line_from(c: DuelClip, channel: StringName, points: Array, speed: Variant) -> void:
	_line(c, channel, points)
	if points.size() < 2:
		return
	var keys: Array = c.tracks[channel]
	var span: float = points[1][0] - points[0][0]
	var t0: float = points[0][0]
	for k: Array in keys:
		if k[0] > t0 and k[0] <= points[1][0] + 0.0001:
			var u: float = (float(k[0]) - t0) / span
			k[1] = k[1] + speed * (span * (u * u * u - 2.0 * u * u + u))


# ---------------------------------------------------------------------------
# On the spot
# ---------------------------------------------------------------------------

## How far it moves to its left, away from who comes by on its right.
const ASIDE: float = 0.19
## Degrees the neck bends away for an animal of twice the size.
const NECK_AWAY: float = 56.0

const FLIGHT: Array[StringName] = [&"ride", &"ride_rot", &"loin", &"neck", &"poll", &"jaw", &"tail", &"tip", &"flap", &"beat", &"wing_arm", &"wing_fore", &"wing_hand", &"fan", &"hoof_hl", &"hoof_hr"]
const RIDER: Array[StringName] = [&"hips", &"hips_rot", &"chest", &"head", &"hand_r", &"hand_l", &"weapon", &"shield"]


## Beats on from `beat` at `t` in full strokes until `end`, when animal and rider are back in the hover.
static func _recover(c: DuelClip, t: float, end: float, beat: float, hard: float = 1.0) -> void:
	var beats: float = maxf(1.0, roundf((end - 0.16 - t) / 0.52))
	_strokes(c, [[t, beat], [end - 0.16, beat + beats]])
	c.key(t, {&"flap": hard}, DuelClip.SMOOTH)
	c.key(lerpf(t, end - 0.16, 0.5), {&"flap": minf(hard, 0.8)}, DuelClip.LINEAR)
	c.key(end - 0.16, {&"flap": 0.7}, DuelClip.LINEAR)
	_give_back(c, end, FLIGHT.filter(func(channel: StringName) -> bool: return c.tracks.has(channel)))
	_give_back(c, end - 0.10, RIDER.filter(func(channel: StringName) -> bool: return c.tracks.has(channel)))


## The lance is stopped: wings open against the air, it is thrown up and back and flies home backwards, eyes on the opponent.
static func rebound(_style: String, a: float, strike: DuelWingPose = null) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.34)
	var low: float = lerpf(-0.02, 0.12, smoothstep(1.7, 2.3, a))
	var home: float = 0.62 + 0.10 * a
	# Start where the shield stopped the point, even on a high or banked pass.
	var start: Vector3 = strike.ride if strike != null else _v(-0.04, low, a)
	var angle: Vector3 = strike.ride_rot if strike != null else _v(11, -3, 0)
	_line(c, &"ride", [[0.0, start], [0.10, _v(-0.07, start.y + 0.07, a - 0.02)], [0.28, _v(-0.09, HOVER + 0.24, a - 0.30)], [lerpf(0.28, home, 0.5), _v(-0.05, HOVER + 0.26, a * 0.42 - 0.10)], [home, _v(0.0, HOVER + 0.03, -0.03)]])
	_line(c, &"ride_rot", [[0.0, angle], [0.13, _v(-26, 0, -4)], [0.30, _v(-32, 6, 3)], [home, _v(-14, YAW, 0)]])
	c.key(0.16, _open_wings(), DuelClip.OUT)
	c.key(0.10, {&"neck": _v(-16, 6, 0), &"poll": _v(-10, 0, 0), &"jaw": 24.0}, DuelClip.OUT)
	c.key(0.36, {&"neck": _v(4, 0, 0), &"poll": _v(8, 0, 0), &"jaw": 6.0}, DuelClip.SMOOTH)
	c.key(0.20, {&"tail": _v(-8, 0, 0), &"tip": 34.0}, DuelClip.SMOOTH)
	_paws(c, 0.05, 0.075, 0.06)
	_paws(c, 0.18, 0.02, 0.08)
	_paws(c, 0.44, -0.02, 0.04)
	c.key(0.09, {&"hand_r": _v(-0.60, -0.16, 0.40), &"weapon": _aim(-0.30, 0.42, 0.86), &"hips": _v(0, 0, -0.03), &"hips_rot": _v(-4, -6, 0), &"chest": _v(-10, -16, -3), &"head": _v(-6, 8, 0)}, DuelClip.OUT)
	c.key(0.30, {&"hand_r": _v(-0.64, -0.40, 0.62), &"weapon": _held(4.0), &"hips": Vector3.ZERO, &"hips_rot": _v(14, 0, 0), &"chest": _v(10, 0, 0), &"head": Vector3.ZERO}, DuelClip.SMOOTH)
	_recover(c, 0.16, home + 0.24, 0.0)
	c.at(&"free", home + 0.10)
	return c


## Too late: it comes down with the wings up and turns its breast away, which opens the rider's near side.
static func caught(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	_sink(c, CAUGHT_LEAD, 9.0, 0.0)
	c.key(CAUGHT_LEAD, {&"hips": _v(0, 0, 0.045), &"hips_rot": _v(2, -14, 0), &"chest": _v(5, -12, 0), &"head": _v(-2, -4, 0), &"hand_r": _v(-0.70, -0.40, 0.64), &"weapon": _aim(-0.34, 0.94, -0.04), &"hand_l": _v(0.40, -0.70, 0.30), &"shield": DuelPose.face(_v(0.95, 0.0, 0.25))}, DuelClip.OUT)
	return c


## Down to where someone on foot reaches the rider.
static func _sink(c: DuelClip, t: float, yaw: float, back: float) -> void:
	c.key(t, {&"ride": _v(ASIDE, LOW, -0.04 - back), &"ride_rot": _v(-10, yaw, -1), &"neck": _v(-10, 14.0 + yaw, 0), &"poll": _v(-2, 0, 0), &"jaw": 10.0, &"beat": DuelWingPose.phase(0.92), &"flap": 0.8}, DuelClip.OUT)
	_paws(c, t - 0.10, 0.085, -0.05)
	c.key(t, {&"wing_arm": _v(40, 76, 0), &"wing_fore": _v(30, 64, 0), &"wing_hand": _v(0, 34, 0)}, DuelClip.OUT)


const LOW: float = 0.06


## Rocked: rider and animal jerk back, it loses height and catches itself with one hard stroke.
static func flinch(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"normal", 0.42)
	c.key(0.09, {&"hips": _v(0, 0.0, -0.01), &"hips_rot": _v(-10, -14, 0), &"chest": _v(-20, -18, -4), &"head": _v(-18, -8, -4), &"hand_r": _v(-0.76, -0.26, 0.58), &"weapon": _aim(-0.42, 0.88, -0.16), &"hand_l": _v(0.34, -0.52, 0.42), &"shield": DuelPose.face(_v(0.94, 0.1, 0.2))}, DuelClip.OUT)
	c.key(0.24, {&"hand_r": _v(-0.64, -0.42, 0.62), &"weapon": _held(16.0), &"hips": _v(0, 0.0, -0.01), &"hips_rot": _v(6, -10, 0), &"chest": _v(8, -8, 0), &"head": _v(8, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.16, {&"ride": _v(ASIDE + 0.03, LOW, -0.18), &"ride_rot": _v(-20, 13, 5), &"neck": _v(-18, 28, 0), &"poll": _v(-12, 0, 0), &"jaw": 24.0, &"tail": _v(-6, 10, 0)}, DuelClip.OUT)
	_line(c, &"ride", [[0.161, _v(ASIDE + 0.03, LOW, -0.18)], [0.36, _v(ASIDE, HOVER + 0.10, -0.14)], [0.56, _v(0.02, HOVER + 0.05, -0.03)]])
	c.key(0.34, {&"ride_rot": _v(-10, 17, -2), &"neck": _v(6, 0, 0), &"poll": _v(6, 0, 0), &"jaw": 8.0}, DuelClip.SMOOTH)
	_paws(c, 0.09, 0.09, 0.02)
	_paws(c, 0.30, 0.0, 0.03)
	c.key(0.12, _open_wings(26.0), DuelClip.OUT)
	_recover(c, 0.13, 0.80, 0.0)
	return c


## Thrown back and over to one side: two hard strokes until it carries again.
static func heavy_hit(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"effort", 0.52).face(&"normal", 0.84)
	c.key(0.10, {&"hips": _v(0, 0.01, -0.02), &"hips_rot": _v(-10, -16, 2), &"chest": _v(-26, -22, -8), &"head": _v(-24, -10, -6), &"hand_r": _v(-0.74, -0.06, 0.70), &"weapon": _aim(-0.30, 0.94, 0.0), &"hand_l": _v(0.60, -0.30, 0.40), &"shield": DuelPose.face(_v(0.9, 0.3, 0.2))}, DuelClip.OUT)
	c.key(0.38, {&"hips": Vector3.ZERO, &"hips_rot": _v(22, -12, 0), &"chest": _v(18, -8, 0), &"head": _v(10, 4, 0), &"hand_l": _v(0.44, -0.36, 0.54), &"hand_r": _v(-0.66, -0.42, 0.62), &"weapon": _held(14.0)}, DuelClip.SMOOTH)
	c.key(0.19, {&"ride": _v(ASIDE + 0.18, LOW + 0.13, -0.42), &"ride_rot": _v(-33, 11, 10), &"neck": _v(-20, 28, 0), &"poll": _v(-20, 0, 0), &"jaw": 32.0, &"tail": _v(-4, 14, 0)}, DuelClip.OUT)
	_line(c, &"ride", [[0.191, _v(ASIDE + 0.18, LOW + 0.13, -0.42)], [0.36, _v(ASIDE + 0.17, LOW + 0.08, -0.56)], [0.62, _v(ASIDE + 0.06, HOVER + 0.16, -0.42)], [0.98, _v(0.01, HOVER + 0.05, -0.06)]])
	c.key(0.38, {&"ride_rot": _v(-24, 20, -6), &"neck": _v(-6, 6, 0), &"poll": _v(-4, 0, 0), &"jaw": 16.0}, DuelClip.SMOOTH)
	c.key(0.70, {&"ride_rot": _v(-12, 20, 3), &"neck": _v(8, -4, 0), &"poll": _v(6, 0, 0), &"jaw": 6.0}, DuelClip.SMOOTH)
	_paws(c, 0.05, 0.085, -0.04)
	_paws(c, 0.50, -0.01, 0.03)
	c.key(0.12, _open_wings(26.0), DuelClip.OUT)
	_strokes(c, [[0.14, 0.90], [0.36, 1.0]])
	_recover(c, 0.361, 1.22, 1.0)
	return c


## Shield (or shaft) across the front, wings up behind it; the blow drives them back a hand's breadth.
static func block(with_shield: bool, _style: String, up: float = 0.0, across: float = 0.0) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.42)
	var lead: float = DuelClips.BLOCK_LEAD
	_sink(c, lead, 20.0, 0.0)
	c.key(lead, {&"hips": _v(0, 0.01, 0.02), &"hips_rot": _v(8, -18, 0), &"chest": _v(6, -26, 0), &"head": _v(2, 6, 0)}, DuelClip.OUT)
	if with_shield:
		c.key(lead, {&"hand_l": _v(-0.42 - 0.4 * across, -0.20 + up, 0.86), &"shield": DuelPose.face(_v(-0.06, 0.04, 1.0)), &"hand_r": _v(-0.74, -0.50, 0.0), &"weapon": _aim(-0.36, 0.90, -0.05)}, DuelClip.OUT)
	else:
		c.key(lead, {&"hand_r": _v(-0.10, -0.06 + up, 0.84), &"weapon": _aim(0.60, 0.78, 0.10), &"slide": -0.05}, DuelClip.OUT)
	c.key(lead + 0.10, {&"ride": _v(ASIDE, LOW + 0.03, -0.20), &"ride_rot": _v(-20, 22, 2), &"neck": _v(-14, 12, 0), &"jaw": 18.0}, DuelClip.OUT)
	c.key(lead + 0.10, {&"hips": _v(0, 0, -0.02), &"chest": _v(-4, -20, 0), &"head": _v(4, 4, 0)}, DuelClip.OUT)
	if with_shield:
		c.key(lead + 0.10, {&"hand_l": _v(-0.36 - 0.4 * across, -0.24 + up, 0.66)}, DuelClip.OUT)
	_line(c, &"ride", [[lead + 0.12, _v(ASIDE, LOW + 0.03, -0.20)], [lead + 0.36, _v(ASIDE * 0.6, HOVER + 0.09, -0.12)], [lead + 0.56, _v(0.01, HOVER + 0.04, -0.02)]])
	c.key(lead + 0.36, {&"ride_rot": _v(-10, 22, 0), &"neck": _v(4, 0, 0), &"poll": _v(4, 0, 0), &"jaw": 6.0}, DuelClip.SMOOTH)
	_paws(c, lead + 0.10, 0.10, 0.02)
	_paws(c, lead + 0.34, 0.0, 0.0)
	_recover(c, lead + 0.12, lead + 0.78, 0.0, 0.92)
	if not with_shield:
		c.key(lead + 0.68, {&"slide": null}, DuelClip.SMOOTH)
	return c


## One hard stroke carries it up and backwards, out of reach; `more` metres further than usual.
static func dodge(_style: String, more: float = 0.0) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var lead: float = DuelClips.DODGE_LEAD
	var back: Vector3 = _v(0.10, HOVER + 0.24, -0.46 - more)
	c.face(&"effort").face(&"normal", lead + 0.24)
	c.key(lead, {&"ride": back, &"ride_rot": _v(-34, 30, 4), &"neck": _v(-16, 6, 0), &"poll": _v(2, 0, 0), &"jaw": 14.0, &"tail": _v(-4, 0, 0)}, DuelClip.OUT)
	_line(c, &"ride", [[lead + 0.02, back], [lead + 0.20, back + _v(0, 0.05, -0.03)], [lead + 0.62, _v(0.02, HOVER + 0.06, -0.06)]])
	c.key(lead + 0.20, {&"ride_rot": _v(-22, 28, 0), &"neck": _v(-4, 0, 0)}, DuelClip.SMOOTH)
	c.key(lead + 0.46, {&"ride_rot": _v(-4, 20, 0), &"neck": _v(8, -4, 0), &"jaw": 5.0}, DuelClip.SMOOTH)
	c.key(0.10, _open_wings(14.0), DuelClip.SMOOTH)
	c.key(0.06, {&"beat": DuelWingPose.phase(0.05), &"flap": 0.72}, DuelClip.SMOOTH)
	_strokes(c, [[0.061, 0.05], [lead + 0.06, DOWN]])
	_paws(c, lead - 0.03, 0.01, 0.10)
	_paws(c, lead + 0.30, 0.0, 0.0)
	c.key(lead, {&"hips": _v(0, 0.01, 0.01), &"hips_rot": _v(16, -14, 0), &"chest": _v(4, -16, 4), &"head": _v(0, -2, 0), &"hand_r": _v(-0.64, -0.40, 0.62), &"weapon": _held(30.0), &"hand_l": _v(0.62, -0.36, 0.46), &"shield": DuelPose.face(_v(0.62, 0.0, 0.78))}, DuelClip.OUT)
	c.key(lead + 0.20, {&"chest": _v(8, -14, 0)}, DuelClip.SMOOTH)
	_recover(c, lead + 0.061, lead + 0.86, DOWN, 0.72)
	return c


## Under an arrow: the animal drops with folded wings, the rider lies down on its neck.
static func duck(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.50)
	c.key(0.17, {&"ride": _v(0.0, LOW, -0.04), &"ride_rot": _v(-2, YAW, 0), &"neck": _v(26, -4, 0), &"poll": _v(-4, 0, 0), &"flap": 0.0, &"tail": _v(0, 0, 0)}, DuelClip.OUT)
	c.key(0.17, _dive_wings(), DuelClip.OUT)
	c.key(0.17, {&"hips": _v(0, 0.0, 0.02), &"hips_rot": _v(34, -8, 0), &"chest": _v(34, -8, 0), &"head": _v(-8, 0, 0), &"hand_r": _v(-0.70, -0.50, 0.10), &"weapon": _aim(-0.30, 0.10, 1.0), &"hand_l": _v(-0.02, -0.52, 0.60)}, DuelClip.OUT)
	for channel: StringName in [&"ride", &"ride_rot", &"neck", &"poll", &"wing_arm", &"wing_fore", &"wing_hand", &"fan", &"flap", &"hips", &"hips_rot", &"chest", &"head", &"hand_r", &"weapon", &"hand_l"]:
		c.key(0.36, {channel: &"stay"}, DuelClip.LINEAR)
	c.key(0.17, {&"beat": DuelWingPose.phase(0.92)}, DuelClip.SMOOTH)
	_line(c, &"ride", [[0.361, _v(0.0, LOW, -0.04)], [0.62, _v(0.0, HOVER + 0.07, -0.02)], [0.82, _v(0.0, HOVER + 0.04, 0.0)]])
	c.key(0.44, _open_wings(), DuelClip.SMOOTH)
	c.key(0.62, {&"weapon": _aim(-0.30, 0.80, 0.60)}, DuelClip.SMOOTH)
	_recover(c, 0.44, 1.02, 1.0)
	return c


## The rider slides off over the near side and lies on his back. The animal comes down beside him, folds its wings and
## lowers its head to him.
static func death(hard: bool, _style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"closed", 0.70)
	var x: float = -0.72
	var z: float = -0.30 - (0.10 if hard else 0.0)
	# Out of the saddle: hips and feet are the rider's own from here on.
	c.key(0.10, {&"seat": 1.0}, DuelClip.LINEAR)
	c.key(0.30, {&"seat": 0.0}, DuelClip.SMOOTH)
	c.key(0.09, {&"hips": _v(-0.02, 0.0, -0.02), &"hips_rot": _v(-14, -14, 8), &"chest": _v(-26, -14, -4), &"head": _v(-22, -10, -4), &"gaze": 0.4}, DuelClip.OUT)
	c.key(0.12, {&"hand_r": _v(-0.92, -0.12, -0.10), &"weapon": _aim(-0.30, 0.90, -0.30), &"hand_l": _v(0.70, -0.10, 0.36), &"shield": DuelPose.face(_v(0.9, 0.35, 0.2))}, DuelClip.OUT)
	c.key(0.30, {&"hips": _v(-0.36, 0.34, -0.16), &"hips_rot": _v(-40, -10, 26), &"chest": _v(-14, -6, 6), &"head": _v(6, 0, 0)}, DuelClip.LINEAR)
	c.key(0.54, {&"hips": _v(x, -0.36, z), &"hips_rot": _v(-62, -6, 6), &"chest": _v(4, 2, 0), &"head": _v(18, 0, 0), &"gaze": 0.0}, DuelClip.IN)
	c.key(0.70, {&"hips": _v(x, -0.47, z - 0.02), &"hips_rot": _v(-84, -6, 0), &"chest": _v(-4, 2, 0)}, DuelClip.IN)
	c.key(0.72, {&"head": _v(-12, 8, 0)}, DuelClip.IN)
	c.key(0.84, {&"hips": _v(x, -0.50, z - 0.02), &"hips_rot": _v(-86, -6, 0), &"chest": _v(-2, 2, 0), &"head": _v(4, 14, 0)}, DuelClip.OUT)
	# The far leg follows over the croup.
	c.key(0.12, {&"foot_l": Vector3.ZERO, &"foot_r": Vector3.ZERO}, DuelClip.LINEAR)
	c.key(0.30, {&"foot_l": _v(-0.10, 0.90, 0.10), &"foot_r": _v(-0.44, 0.48, 0.16)}, DuelClip.LINEAR)
	c.key(0.46, {&"foot_l": _v(x + 0.18, 0.62, 0.20), &"foot_r": _v(x - 0.06, 0.16, 0.12)}, DuelClip.LINEAR)
	c.key(0.62, {&"foot_l": _v(x + 0.09, 0.10, 0.24), &"foot_r": _v(x - 0.08, 0.0, 0.10)}, DuelClip.IN)
	c.key(0.72, {&"foot_l": _v(x + 0.09, 0.0, 0.22)}, DuelClip.IN)
	c.key(0.46, {&"foot_l_rot": _v(-30, 10, 0), &"foot_r_rot": _v(-20, -20, 0)}, DuelClip.SMOOTH)
	c.key(0.70, {&"foot_l_rot": _v(-58, 20, 0), &"foot_r_rot": _v(-10, -30, 0)}, DuelClip.IN)
	c.key(0.30, {&"weapon": _aim(-0.62, 0.60, -0.50), &"hand_r": _v(-0.95, -0.14, 0.02)}, DuelClip.SMOOTH)
	c.key(0.46, {&"hand_r": _v(-0.92, -0.30, 0.0), &"hand_l": _v(0.80, 0.10, 0.20), &"weapon": _aim(-0.90, 0.08, -0.42), &"limp": 0.2}, DuelClip.SMOOTH)
	c.key(0.70, {&"hand_r": _v(-0.98, 0.16, -0.04), &"hand_l": _v(0.98, 0.05, -0.40), &"shield": DuelPose.face(_v(0.15, 1.0, 0.05), Vector3.FORWARD), &"weapon": _aim(-0.94, 0.05, -0.34), &"limp": 1.0}, DuelClip.IN)
	# The animal: a start with the wings up, a stroke to the far side, then down on paws and wrists.
	var clear: Vector3 = _v(0.26, 0.0, -0.06)
	var land: float = 1.05
	c.key(0.14, {&"ride": _v(ASIDE + 0.04, LOW + 0.06, -0.14), &"ride_rot": _v(-20, 24, 6), &"neck": _v(-16, 8, 0), &"poll": _v(-12, 0, 0), &"jaw": 22.0, &"tail": _v(-4, 8, 0), &"flap": 1.0}, DuelClip.OUT)
	_line(c, &"ride", [[0.15, _v(ASIDE + 0.04, LOW + 0.06, -0.14)], [0.44, clear * 0.8 + _v(0, HOVER, 0)], [0.76, clear + _v(0, 0.20, 0)], [land, clear + _v(0, -0.02, 0)], [land + 0.24, clear + _v(0, -0.004, 0)]])
	_line(c, &"ride_rot", [[0.15, _v(-20, 24, 6)], [0.50, _v(-14, 20, 2)], [land, _v(-10, YAW + 2, 0)], [land + 0.24, _v(-7, YAW, 0)]])
	c.key(0.16, _open_wings(), DuelClip.OUT)
	_strokes(c, [[0.16, 0.0], [0.44, 0.15], [0.72, 0.0], [0.90, 0.0]])
	c.key(0.70, {&"flap": 1.0, &"wing_arm": &"stay", &"wing_fore": &"stay", &"wing_hand": &"stay", &"fan": &"stay", &"air": 1.0, &"lean": 0.0}, DuelClip.LINEAR)
	var folded: DuelWingPose = DuelWingPose.new().fold()
	c.key(land + 0.12, {&"flap": 0.0, &"wing_arm": folded.wing_arm, &"wing_fore": folded.wing_fore, &"wing_hand": folded.wing_hand, &"fan": folded.fan, &"lean": 1.0}, DuelClip.SMOOTH)
	c.key(land - 0.13, {&"air": 0.0}, DuelClip.SMOOTH)
	var stance: Dictionary = DuelWyvern.stance(YAW, clear)
	_paws(c, 0.10, 0.08)
	_paws(c, 0.62, 0.13)
	c.key(0.66, {&"hoof_hl": &"stay", &"hoof_hr": &"stay"}, DuelClip.HOLD)
	c.key(land - 0.13, {&"hoof_hl": stance[&"hoof_hl"], &"hoof_hr": stance[&"hoof_hr"]}, DuelClip.SMOOTH)
	c.key(0.60, {&"wrist_l": stance[&"wrist_l"], &"wrist_r": stance[&"wrist_r"]}, DuelClip.SMOOTH)
	c.key(land, {&"neck": _v(0, -6, 0), &"poll": _v(4, 0, 0), &"jaw": 4.0, &"tail": _v(12, -6, 0), &"tip": 20.0}, DuelClip.SMOOTH)
	# It looks round for him.
	c.key(1.90, {&"neck": _v(74, -50, 0), &"poll": _v(18, -10, 0), &"jaw": 0.0, &"tail": _v(16, 0, 0)}, DuelClip.SMOOTH)
	c.key(2.30, {&"neck": _v(69, -48, 0)}, DuelClip.SMOOTH)
	c.key(2.70, {&"neck": _v(74, -50, 0)}, DuelClip.SMOOTH)
	c.key(30.0, {&"head": _v(4, 14, 0), &"neck": _v(73, -49, 0)}, DuelClip.LINEAR)
	c.at(&"seat", 0.56).at(&"fall", 0.70).at(&"still", land + 0.14)
	return c


## Up on a full stroke, wings wide, a roar, the lance high.
static func victory(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"normal")
	c.key(0.14, {&"ride": _v(0, HOVER - 0.07, -0.03), &"ride_rot": _v(-6, YAW, 0), &"neck": _v(6, -6, 0), &"poll": _v(10, 0, 0), &"jaw": 2.0}, DuelClip.SMOOTH)
	_line(c, &"ride", [[0.15, _v(0, HOVER - 0.07, -0.03)], [0.42, _v(0, HOVER + 0.26, -0.06)], [0.86, _v(0, HOVER + 0.32, -0.05)], [1.24, _v(0, HOVER + 0.05, 0.0)]])
	_line(c, &"ride_rot", [[0.15, _v(-6, YAW, 0)], [0.42, _v(-34, YAW, 0)], [0.88, _v(-30, YAW, 0)], [1.24, _v(-12, YAW, 0)]])
	c.key(0.44, {&"neck": _v(-14, -6, 0), &"poll": _v(-12, 0, 0), &"jaw": 32.0, &"tail": _v(-4, 0, 0)}, DuelClip.OUT)
	c.key(0.86, {&"neck": _v(-10, -8, 0), &"poll": _v(-8, 0, 0), &"jaw": 28.0}, DuelClip.SMOOTH)
	c.key(1.10, {&"neck": _v(6, -6, 0), &"poll": _v(6, 0, 0), &"jaw": 5.0}, DuelClip.SMOOTH)
	c.key(0.30, _open_wings(), DuelClip.SMOOTH)
	c.key(0.15, {&"flap": 1.0}, DuelClip.SMOOTH)
	_strokes(c, [[0.15, 0.0], [0.38, DOWN], [0.64, 1.0]])
	c.key(0.42, {&"hips_rot": _v(18, -4, 0), &"chest": _v(4, -8, 0), &"head": _v(-6, -2, 0), &"hand_r": _v(-0.46, 0.72, 0.30), &"weapon": _aim(-0.10, 0.96, 0.20), &"hand_l": _v(0.02, -0.60, 0.56)}, DuelClip.OUT)
	c.key(1.00, {&"hand_r": _v(-0.46, 0.74, 0.28), &"weapon": &"stay", &"hips_rot": _v(15, -4, 0), &"chest": &"stay", &"head": &"stay", &"hand_l": &"stay"}, DuelClip.SMOOTH)
	_recover(c, 0.641, 1.50, 1.0)
	return c


## A horse cutting over its own neck passes on the near side. Keep the wyvern off
## that line through the turn, then let it settle over the landing marks.
static func clear_pass(c: DuelClip, size: float) -> void:
	if c.moments.has(&"fall"):
		# Pull the elbow back as the other horse passes beneath the falling lance.
		c.tracks[&"hand_r"][0][1].z -= 0.35
		for key: Array in c.tracks[&"weapon"]:
			if key[0] <= 0.30:
				key[1] = Quaternion(Vector3.UP, 0.30) * key[1]
	for k: Array in c.tracks[&"ride"]:
		if k[1] is Vector3:
			k[1].x += (0.12 + 0.20 * (size - 1.0)) * (1.0 - smoothstep(0.34, 0.70, k[0]))


## The same with the other side of the animal: mirrored about the line it stands on in guard. Its head goes down under the level
## cut of a rider with a sword. `until`: later keys stay as they are.
## The long neck of a big one bends away from who comes by, `side` 1 to its left, and `down` degrees under a head as long as its own.
static func bend_away(c: DuelClip, size: float, side: float, down: float = 0.0) -> void:
	for k: Array in c.tracks.get(&"neck", []):
		if k[1] is Vector3:
			k[1] += _v(down, side * NECK_AWAY, 0.0) * (size - 1.0) * (1.0 - smoothstep(0.40, 0.75, float(k[0])))


static func other_side(c: DuelClip, until: float = INF) -> void:
	var across: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(YAW))
	# The lance is aimed on the stage: it turns by as much as the animal under it.
	for k: Array in c.tracks.get(&"weapon", []):
		if not k[1] is Quaternion or float(k[0]) > until:
			continue
		for turn: Array in c.tracks.get(&"ride_rot", []):
			if turn[1] is Vector3 and float(turn[0]) >= float(k[0]) - 0.001:
				k[1] = Quaternion(Vector3.UP, deg_to_rad(2.0 * (YAW - (turn[1] as Vector3).y))) * (k[1] as Quaternion)
				break
	for channel: StringName in [&"ride", &"ride_rot", &"neck", &"poll", &"tail"]:
		for k: Array in c.tracks.get(channel, []):
			if not k[1] is Vector3 or float(k[0]) > until:
				continue
			var v: Vector3 = k[1]
			if channel == &"ride":
				k[1] = v.bounce(across)
			else:
				k[1] = _v(v.x + (36.0 if channel == &"neck" else 0.0), (2.0 * YAW if channel == &"ride_rot" else 0.0) - v.y, -v.z)


## Air rolls out along the ground and lifts both capes. The same clock as the
## wings keeps it still in hit-stop and lets it die away before the next blow.
static func downwash(plan: DuelExchange) -> void:
	var t: float = plan.time()
	var lift: float = smoothstep(0.14, 0.32, t) * (1.0 - smoothstep(0.32, 0.64, t))
	var gust: float = t - plan.attack.time_of(&"buffet")
	var force: float = smoothstep(-0.24, -0.085, gust) * (1.0 - smoothstep(0.0, 0.32, gust))
	plan.attacker.rig.updraft = maxf(lift, force * 0.7)
	plan.target.rig.updraft = force * 1.8
	var rush: float = smoothstep(-0.41, -0.19, gust) * (1.0 - smoothstep(-0.06, 0.08, gust))
	plan.attacker.rig.wing_wind = rush * 96.0
	# Once launched backwards, the falling fighter outruns the gust.
	var trail: float = smoothstep(-0.083, -0.025, gust) * (1.0 - smoothstep(0.16, 0.23, gust)) if plan.lethal else 0.0
	plan.target.rig.wing_wind = force * 85.0 - trail * 350.0


## A shallow line of grit under the belly, before the wings open.
static func wake(fx: DuelFx, actor: DuelActor, ground: Color) -> void:
	var at: Vector3 = actor.bone("hips") * Vector3(1, 0, 1)
	for i: int in range(-2, 7):
		fx.dust(at + actor.facing() * i * 0.15, actor.facing() * i * 0.56, 6, 0.043, ground.darkened(0.40))
