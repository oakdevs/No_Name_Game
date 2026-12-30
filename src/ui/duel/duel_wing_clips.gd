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
	r.hand_l = _v(-0.10, -0.66 + 0.02 * late, 0.52)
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
	r.hand_l = _v(-0.10, -0.66 + 0.004 * breath, 0.52)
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

static func attack(_style: String, crit: bool, a: float, rise: float = 0.0) -> DuelClip:
	return _dive(a, rise, crit)


## One stroke up, or two and a roar at the top for a critical, then down along a slope with folded wings: the lance arrives
## with the weight of the whole fall.
static func _dive(a: float, rise: float, crit: bool) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	c.face(&"effort")
	var top: float = 1.02 if crit else 0.50
	var high: float = HOVER + (0.82 if crit else 0.40)
	var tc: float = top + (0.30 if crit else 0.24) + 0.055 * maxf(a, 0.5)
	# Someone in a saddle is met higher up.
	var low: float = lerpf(-0.02, 0.12, smoothstep(1.7, 2.3, a))
	# Gathers low with the wings high, is thrown up by the stroke, tips over at the top and falls.
	var way: Array = [[0.15, _v(0.0, HOVER - 0.09, -0.07)], [0.33, _v(0.0, HOVER + 0.19, -0.02)]]
	var turn: Array = [[0.15, _v(-6, 7, 0)], [0.33, _v(-27, 3, 0)]]
	if crit:
		way.append_array([[0.50, _v(0.0, HOVER + 0.36, -0.10)], [0.70, _v(-0.01, HOVER + 0.68, -0.12)]])
		turn.append_array([[0.50, _v(-20, 2, 0)], [0.72, _v(-36, 0, 0)]])
	way.append_array([[top, _v(-0.03, high, 0.17 + 0.05 * a)], [lerpf(top, tc, 0.45), _v(-0.04, lerpf(high, low, 0.36), 0.17 + (0.21 if crit else 0.27) * a)], [tc, _v(-0.04, low, a)]])
	turn.append_array([[top, _v(-4, 0, 3)], [lerpf(top, tc, 0.42), _v(38 if crit else 29, -2, 3)], [tc - 0.03, _v(15, -3, 0)], [tc, _v(11, -3, 0)]])
	_line(c, &"ride", way)
	_line(c, &"ride_rot", turn)
	c.at(&"push", 0.17)
	if crit:
		_strokes(c, [[0.15, 0.96], [0.33, 1.0 + DOWN], [0.50, 2.0], [0.70, 2.0 + DOWN], [top, 2.95]])
		c.at(&"whirl", 0.54)
	else:
		_strokes(c, [[0.15, 0.96], [0.33, 1.0 + DOWN], [top, 1.92]])
	c.key(0.15, {&"flap": 0.80}, DuelClip.SMOOTH)
	c.key(0.36, {&"flap": 0.80}, DuelClip.LINEAR)
	c.key(top - 0.10, {&"flap": 1.0}, DuelClip.LINEAR)
	c.key(top + 0.06, {&"flap": 0.0}, DuelClip.SMOOTH)
	c.key(top - 0.12, {&"wing_arm": &"stay", &"wing_fore": &"stay", &"wing_hand": &"stay", &"fan": &"stay"}, DuelClip.HOLD)
	c.key(top + 0.08, _dive_wings(), DuelClip.SMOOTH)
	c.key(tc - 0.02, _dive_wings(), DuelClip.LINEAR)
	# The neck draws back like a spring and shoots out in the dive.
	_line(c, &"neck", [[0.17, _v(-14, -2, 0)], [top - 0.14, _v(-10, 0, 0)], [top + 0.04, _v(16, 0, 0)], [tc - 0.05, _v(15, 8, 0)], [tc, _v(9, 12, 0)]])
	_line(c, &"poll", [[0.17, _v(12, 0, 0)], [top - 0.14, _v(-6 if crit else 4, 0, 0)], [top + 0.04, _v(4, 0, 0)], [tc, _v(-4, 0, 0)]])
	if crit:
		_line(c, &"jaw", [[0.17, 2.0], [0.48, 4.0], [0.66, 30.0], [0.86, 26.0], [top + 0.04, 6.0], [tc, 25.0]])
	else:
		_line(c, &"jaw", [[0.17, 2.0], [0.40, 4.0], [tc - 0.12, 12.0], [tc, 25.0]])
	_line(c, &"tail", [[0.17, _v(2, 0, 0)], [top - 0.14, _v(-8, 0, 0)], [top + 0.06, _v(-8, 0, 0)], [tc, _v(-4, 0, 0)]])
	_line(c, &"tip", [[0.17, 40.0], [top - 0.10, 14.0], [tc, 10.0]])
	_paws(c, 0.17, 0.02)
	_paws(c, 0.34, -0.05)
	_paws(c, top + 0.05, 0.03)
	_paws(c, tc - 0.06, 0.075)
	# The rider rises with the stroke, brings the lance down at the top and lies along the neck in the dive.
	c.key(0.16, {&"hips": _v(0, -0.004, -0.01), &"hips_rot": _v(8, -4, 0), &"chest": _v(12, -4, 0), &"head": _v(-4, 0, 0), &"hand_l": _v(-0.06, -0.62, 0.52)}, DuelClip.SMOOTH)
	c.key(0.34, {&"hips": _v(0, 0.012, 0.0), &"hips_rot": _v(16, -4, 0), &"chest": _v(8, -8, 0), &"head": _v(2, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.20, {&"hand_r": _v(-0.64, -0.46, 0.62), &"weapon": _held(7.0)}, DuelClip.SMOOTH)
	c.key(0.38, {&"hand_r": _v(-0.64, -0.32, 0.62), &"weapon": _aim(-0.28, 0.92, 0.22)}, DuelClip.SMOOTH)
	if crit:
		c.key(0.70, {&"hand_r": _v(-0.62, 0.44, 0.16), &"weapon": _aim(-0.10, 0.80, 0.60), &"chest": _v(2, -12, 0), &"head": _v(-4, 0, 0)}, DuelClip.SMOOTH)
		c.key(0.88, {&"hand_r": _v(-0.62, 0.46, 0.10), &"weapon": _aim(-0.08, 0.70, 0.70)}, DuelClip.SMOOTH)
	var slope: float = -0.16 + rise
	c.key(top + 0.10, {&"weapon": _aim(0.02, slope - 0.06, 1.0), &"hand_r": _v(-0.46, -0.46, 0.10)}, DuelClip.SMOOTH)
	c.key(top + 0.08, {&"hips": _v(0, 0.026, 0.03), &"hips_rot": _v(12, -2, 0), &"chest": _v(20, 4, 0), &"head": _v(-10, -4, 0), &"hand_l": _v(-0.02, -0.52, 0.66)}, DuelClip.SMOOTH)
	c.key(tc - 0.08, {&"weapon": _aim(0.16, slope, 1.0), &"hand_r": _v(-0.46, -0.48, -0.28), &"chest": _v(18, -2, 0), &"hips_rot": _v(14, 0, 0)}, DuelClip.SMOOTH)
	c.key(tc, {&"weapon": _aim(0.21, slope, 1.0), &"hand_r": _v(-0.34, -0.42, 0.64), &"chest": _v(20, 20, 0), &"hips_rot": _v(16, 4, 0), &"head": _v(-14, -18, 0), &"hips": _v(0, 0.030, 0.045)}, DuelClip.IN_HARD)
	c.at(&"swing", tc - 0.16).at(&"contact", tc)
	_past(c, tc, a, crit)
	return c


## Moves both paws together: `up` metres above where they hang in guard.
static func _paws(c: DuelClip, t: float, up: float, ahead: float = 0.0) -> void:
	c.key(t + 0.03, {&"hoof_hl": HANG + _v(0, up, ahead), &"hoof_hr": HANG + _v(0, up * 0.85, ahead)}, DuelClip.SMOOTH)


## After the contact: the wings snap open, it is carried past the target on the near side, turns there and flies home.
static func _past(c: DuelClip, tc: float, a: float, crit: bool) -> void:
	var low: float = c.tracks[&"ride"].back()[1].y
	var home: float = tc + 0.70 + 0.10 * a
	var there: float = home + 0.30
	c.face(&"normal", tc + 0.22)
	# The flight goes on from the speed of the dive, so the line begins a little before the contact.
	var from: float = c.tracks[&"ride"].back()[0]
	assert(absf(from - tc) < 0.001)
	# Start back before the downstroke. At the near edge of the turn even a wing well in front of
	# the other fighter can sweep across the face in the picture.
	var back: float = 0.0 if crit else minf(0.90, a * 0.48)
	_join(c, &"ride", tc, _v(-0.60, 0.3, 3.2), [
		[tc + 0.12, _v(-0.32, 0.24 + low, a + 0.14)], [tc + 0.27, _v(-0.84, 0.62 + low, a + 0.06 - 0.36 * back)],
		[tc + 0.42, _v(-1.02, 0.70 + low * 0.5, a - 0.12 - back)], [tc + 0.58, _v(-0.86, 0.58, a * 0.72 - 0.16 - 0.64 * back)],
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
	c.key(tc + 0.14, {&"hips_rot": _v(6, -6, 0), &"chest": _v(2, -6, 0), &"head": _v(-4, 0, 0), &"hand_l": _v(-0.06, -0.52, 0.52)}, DuelClip.SMOOTH)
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
static func rebound(_style: String, a: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.34)
	var low: float = lerpf(-0.02, 0.12, smoothstep(1.7, 2.3, a))
	var home: float = 0.62 + 0.10 * a
	c.key(0.0, {&"ride": &"stay", &"ride_rot": &"stay"}, DuelClip.HOLD)
	_line(c, &"ride", [[0.0, _v(-0.04, low, a)], [0.10, _v(-0.07, low + 0.07, a - 0.02)], [0.28, _v(-0.09, HOVER + 0.24, a - 0.30)], [lerpf(0.28, home, 0.5), _v(-0.05, HOVER + 0.26, a * 0.42 - 0.10)], [home, _v(0.0, HOVER + 0.03, -0.03)]])
	_line(c, &"ride_rot", [[0.0, _v(11, -3, 0)], [0.13, _v(-26, 0, -4)], [0.30, _v(-32, 6, 3)], [home, _v(-14, YAW, 0)]])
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
	c.key(CAUGHT_LEAD, {&"hips": _v(0, 0, 0.03), &"hips_rot": _v(2, -14, 0), &"chest": _v(-4, -12, 0), &"head": _v(-2, -4, 0), &"hand_r": _v(-0.70, -0.40, 0.64), &"weapon": _aim(-0.34, 0.94, -0.04), &"hand_l": _v(0.40, -0.70, 0.30), &"shield": DuelPose.face(_v(0.95, 0.0, 0.25))}, DuelClip.OUT)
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
	c.key(0.38, {&"hips": Vector3.ZERO, &"hips_rot": _v(22, -12, 0), &"chest": _v(18, -8, 0), &"head": _v(10, 4, 0), &"hand_l": _v(0.06, -0.52, 0.66), &"hand_r": _v(-0.66, -0.42, 0.62), &"weapon": _held(14.0)}, DuelClip.SMOOTH)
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
	c.key(lead, {&"hips": _v(0, 0.01, 0.01), &"hips_rot": _v(16, -14, 0), &"chest": _v(4, -16, 4), &"head": _v(0, -2, 0), &"hand_r": _v(-0.64, -0.40, 0.62), &"weapon": _held(30.0), &"hand_l": _v(0.10, -0.56, 0.60), &"shield": DuelPose.face(_v(0.62, 0.0, 0.78))}, DuelClip.OUT)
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
	c.key(0.70, {&"hand_r": _v(-0.98, 0.16, -0.40), &"hand_l": _v(0.98, 0.05, -0.40), &"shield": DuelPose.face(_v(0.15, 1.0, 0.05), Vector3.FORWARD), &"weapon": _aim(-0.94, 0.05, -0.34), &"limp": 1.0}, DuelClip.IN)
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


## The same with the other side of the animal: mirrored about the line it stands on in guard. Its head goes down under the level
## cut of a rider with a sword. `until`: later keys stay as they are.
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
