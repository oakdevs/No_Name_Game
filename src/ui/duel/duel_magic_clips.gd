class_name DuelMagicClips
extends RefCounted
## Performances of those who cast. DuelClips hands over to these for every style that DuelStyles calls magic.
##
## Nobody runs into the enemy: the feet take one short step and come back, which also keeps a long robe out of the legs.
## TOME casts with the right hand, whether a light floats over it or not, and has a book or nothing in the left one.
## GRIMOIRE has the book on the right palm and casts with the left hand. STAFF holds a shaft in both hands, ROD in one,
## because the other one is full. Hands are given in the directions of the stage, as in DuelPoleClips.
##
## An open hand looks along the +Y of what it holds, and its fingers along +Z: see _palm().
## Moments besides the usual ones: "charge" (light begins to gather), "release" and "contact", which is `flight` seconds
## later, when the spell arrives. `aim` is the slope to the target, to the left and up.

const TOME: String = DuelStyles.TOME
const GRIMOIRE: String = DuelStyles.GRIMOIRE
const STAFF: String = DuelStyles.STAFF
const ROD: String = DuelStyles.ROD
const HANDS: Array[StringName] = [&"hand_r", &"hand_l", &"weapon", &"shield", &"slide", &"two_hand", &"apart"]


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


## A hand seen from its shoulder in arm lengths, in the directions of the stage, for a chest turned `yaw` degrees.
static func _at(yaw: float, x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).rotated(Vector3.UP, -deg_to_rad(yaw))


## The palm looks towards the first three, the fingers point along the last three.
static func _palm(x: float, y: float, z: float, fx: float, fy: float, fz: float) -> Quaternion:
	return DuelPose.aim(_v(x, y, z), _v(fx, fy, fz))


## A shaft with its head towards x, y, z.
static func _shaft(x: float, y: float, z: float) -> Quaternion:
	return DuelPose.aim(_v(x, y, z), _v(0.0, -z, y) if absf(z) < absf(y) else _v(0.0, -1.0, 0.0))


## A book in the left hand whose cover looks towards x, y, z.
static func _book(x: float, y: float, z: float) -> Quaternion:
	return DuelPose.face(_v(x, y, z))


static func has_shaft(style: String) -> bool:
	return style == STAFF or style == ROD


# ---------------------------------------------------------------------------
# Guard stances
# ---------------------------------------------------------------------------

static func guard(style: String, time: float, p: DuelPose) -> void:
	var breath: float = sin(time * 2.3)
	var late: float = sin(time * 2.3 - 0.8)
	var sway: float = sin(time * 1.05 + 0.6)
	p.gaze = 0.6
	p.stretch = 1.0 + 0.008 * breath
	p.slide = 0.0
	p.two_hand = 0.0
	p.apart = -0.20
	p.draw = 0.0
	p.shield = Quaternion.IDENTITY
	p.foot_l = _v(0.01, 0.0, 0.075)
	p.foot_r = _v(-0.03, 0.0, -0.085)
	p.foot_l_rot = _v(0.0, 6.0, 0.0)
	p.foot_r_rot = _v(0.0, -42.0, 0.0)
	p.hips = _v(0.010 * sway, -0.016 + 0.005 * breath, 0.006 * sway)
	match style:
		STAFF, ROD:
			# Tall behind the staff, which stands upright before the shoulder and leans a little with every breath.
			p.hips_rot = _v(0.0, -24.0, 1.0 * sway)
			p.chest = _v(-1.0 + 1.6 * breath, -12.0, -1.0 * sway)
			p.head = _v(1.0 - 1.0 * late, -8.0, 0.0)
			p.two_hand = 1.0 if style == STAFF else 0.0
			p.apart = -0.14
			p.slide = -0.05
			p.hand_r = _at(-36.0, -0.04, -0.06 + 0.03 * late, 0.94)
			p.weapon = _shaft(-0.09 + 0.012 * sway, 1.0, 0.52 + 0.03 * late)
			p.hand_l = _at(-36.0, 0.10, -0.50 + 0.03 * late, 0.76)
		GRIMOIRE:
			# The book lies open on the near palm, the free hand hangs over the page.
			p.hips_rot = _v(1.0, -14.0, 1.0 * sway)
			p.chest = _v(3.0 + 1.6 * breath, -8.0, -1.0 * sway)
			p.head = _v(5.0 - 1.0 * late, -14.0, 0.0)
			p.hand_r = _at(-22.0, -0.49, -0.42 + 0.035 * late, 0.99)
			p.slide = -0.023
			p.weapon = _palm(0.04, 0.94, -0.34 + 0.03 * late, 0.30, 0.32, 0.90)
			p.hand_l = _at(-22.0, 0.10, -0.40 + 0.05 * breath, 0.78)
		_:
			# The book up before her, the other palm open at the waist with the light above it.
			p.hips_rot = _v(0.0, -24.0, 1.2 * sway)
			p.chest = _v(-2.0 + 1.6 * breath, -10.0, -1.2 * sway)
			p.head = _v(2.0 - 1.0 * late, -8.0, 0.0)
			p.hand_r = _at(-34.0, -0.26, -0.50 + 0.045 * late, 0.60)
			p.weapon = _palm(-0.10, 0.99, 0.06 + 0.04 * late, 0.35, -0.05, 0.94)
			p.hand_l = _at(-34.0, 0.16, -0.24 + 0.03 * breath, 0.76)
			p.shield = _book(0.30, -0.26 + 0.03 * late, 1.0)


# ---------------------------------------------------------------------------
# Spells
# ---------------------------------------------------------------------------

static func attack(style: String, crit: bool, flight: float, aim: Vector2, other: bool) -> DuelClip:
	if crit:
		return _great(style, flight, aim)
	match style:
		STAFF, ROD:
			return _swing_up(style, flight, aim) if other else _thrust(style, flight, aim)
		GRIMOIRE:
			return _left_sweep(flight, aim) if other else _left_push(flight, aim)
	return _sweep(flight, aim) if other else _push(flight, aim)


## The front foot goes out just before the spell leaves at `go`, the rear heel comes up behind it.
static func _lunge(c: DuelClip, go: float, far: float, turned: float) -> void:
	c.step(&"foot_l", go - 0.14, go - 0.02, _v(0.03, 0.0, far), 0.055, DuelClip.SMOOTH)
	c.key(go - 0.14, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(go - 0.06, {&"foot_l_rot": _v(-14, 2, 0)}, DuelClip.OUT)
	c.key(go - 0.005, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(go - 0.10, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(go + 0.02, {&"foot_r_rot": _v(24, turned, 0)}, DuelClip.OUT)


static func _timed(c: DuelClip, charge: float, go: float, flight: float) -> DuelClip:
	return c.at(&"charge", charge).at(&"release", go).at(&"contact", go + flight).at(&"free", go + flight + 0.54)


## The second way with a staff: its head sinks to the ground beside the rear foot and is swept up at the enemy in a wide
## arc, like water out of a bucket.
static func _swing_up(style: String, flight: float, aim: Vector2) -> DuelClip:
	var both: float = 1.0 if style == STAFF else 0.0
	var c: DuelClip = DuelClip.new()
	var go: float = 0.62
	c.face(&"effort").face(&"normal", go + flight + 0.16)
	c.key(0.17, {&"hips": _v(0.0, -0.010, 0.010), &"hips_rot": _v(-2, -30, 0), &"stretch": 1.03}, DuelClip.OUT)
	c.key(0.19, {&"chest": _v(-6, -14, 0), &"head": _v(2, 10, 0)}, DuelClip.OUT)
	c.key(0.20, {&"hand_r": _at(-46.0, -0.16, 0.20, 0.94), &"weapon": _shaft(-0.20, 0.90, 0.48), &"two_hand": both, &"slide": -0.11}, DuelClip.OUT)
	c.key(0.34, {&"hand_r": _at(-62.0, -0.46, 0.02, 0.50), &"weapon": _shaft(-0.62, 0.42, -0.66)}, DuelClip.LINEAR)
	c.key(0.43, {&"hips": _v(-0.01, -0.095, -0.070), &"hips_rot": _v(8, -58, 0), &"stretch": 0.96}, DuelClip.SMOOTH)
	c.key(0.45, {&"chest": _v(12, -24, 4), &"head": _v(-6, 38, 0)}, DuelClip.SMOOTH)
	c.key(0.47, {&"hand_r": _at(-80.0, -0.34, -0.30, 0.30), &"weapon": _shaft(-0.52, -0.16, -0.84)}, DuelClip.OUT)
	c.key(0.52, {&"hand_r": _at(-82.0, -0.34, -0.34, 0.28), &"weapon": _shaft(-0.50, -0.22, -0.84), &"hips": _v(-0.01, -0.105, -0.078)}, DuelClip.SMOOTH)
	_lunge(c, go, 0.235, -38.0)
	c.key(0.57, {&"hand_r": _at(-50.0, -0.34, -0.38, 0.52), &"weapon": _shaft(-0.66, -0.34, 0.66)}, DuelClip.LINEAR)
	c.key(0.61, {&"hips": _v(0.0, -0.080, 0.080), &"hips_rot": _v(8, -8, 0), &"stretch": 1.03}, DuelClip.IN)
	c.key(go, {&"chest": _v(2, 6, -4), &"head": _v(-2, -8, 0)}, DuelClip.IN)
	c.key(go, {&"hand_r": _at(-2.0, -0.10, -0.14, 0.96), &"weapon": _shaft(aim.x, aim.y + 0.08, 1.0)}, DuelClip.LINEAR)
	# It carries on upwards.
	c.key(go + 0.06, {&"hand_r": _at(0.0, -0.04, -0.02, 0.98), &"weapon": _shaft(aim.x + 0.06, aim.y + 0.34, 0.95)}, DuelClip.LINEAR)
	c.key(go + 0.18, {&"hand_r": _at(6.0, 0.06, 0.30, 0.72), &"weapon": _shaft(0.18, 0.62, 0.78), &"chest": _v(-6, 10, 0), &"hips": _v(0, -0.050, 0.070), &"stretch": 1.04}, DuelClip.OUT)
	var back: float = go + maxf(flight + 0.16, 0.38)
	c.key(back, {&"hand_r": _at(-4.0, 0.0, 0.16, 0.76), &"weapon": _shaft(0.18, 0.72, 0.74), &"chest": _v(0, 4, 0), &"hips": _v(0, -0.060, 0.060)}, DuelClip.SMOOTH)
	_home(c, back)
	return _timed(c, 0.12, go, flight)


## The second way from an open hand: it crosses over to the far shoulder and is flung out from there with its back first.
static func _sweep(flight: float, aim: Vector2) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var go: float = 0.60
	c.face(&"effort").face(&"normal", go + flight + 0.16)
	c.key(0.17, {&"hips": _v(-0.01, -0.020, -0.020), &"hips_rot": _v(-2, -40, 0), &"stretch": 1.02}, DuelClip.OUT)
	c.key(0.19, {&"chest": _v(-4, -18, 0), &"head": _v(2, 18, 0)}, DuelClip.OUT)
	c.key(0.20, {&"hand_r": _at(-58.0, -0.60, -0.02, 0.50), &"weapon": _palm(-0.30, 0.90, 0.20, 0.1, 0.0, 1.0)}, DuelClip.SMOOTH)
	c.key(0.24, {&"hand_l": _at(-20.0, 0.46, -0.30, 0.46), &"shield": _book(0.55, -0.05, 0.8)}, DuelClip.SMOOTH)
	c.key(0.41, {&"hips": _v(0.01, -0.085, -0.070), &"hips_rot": _v(6, -2, 0), &"stretch": 0.97}, DuelClip.SMOOTH)
	c.key(0.43, {&"chest": _v(8, 26, -4), &"head": _v(-4, -20, 0)}, DuelClip.SMOOTH)
	c.key(0.45, {&"hand_r": _at(24.0, 0.42, 0.18, 0.52), &"weapon": _palm(0.40, 0.80, -0.30, 0.8, -0.2, 0.4)}, DuelClip.SMOOTH)
	c.key(0.50, {&"hand_r": _at(26.0, 0.46, 0.20, 0.48), &"hips": _v(0.01, -0.095, -0.080)}, DuelClip.SMOOTH)
	_lunge(c, go, 0.225, -42.0)
	c.key(0.585, {&"hips": _v(0.0, -0.080, 0.080), &"hips_rot": _v(8, -30, 0), &"stretch": 1.03}, DuelClip.IN)
	c.key(0.60, {&"chest": _v(6, -8, 3), &"head": _v(-4, 14, 0)}, DuelClip.IN)
	c.key(go, {&"hand_r": _at(-36.0, 0.06, 0.08 + 0.8 * aim.y, 1.02), &"weapon": _palm(aim.x - 0.40, 0.50, 0.76, 0.2, 0.6, 0.76)}, DuelClip.IN)
	c.key(go + 0.02, {&"hand_l": _at(-36.0, 0.62, -0.42, 0.10), &"shield": _book(0.85, -0.05, 0.5)}, DuelClip.SMOOTH)
	c.key(go + 0.06, {&"hand_r": _at(-40.0, -0.26, 0.10 + 0.8 * aim.y, 1.02), &"weapon": _palm(-0.50, 0.46, 0.70, -0.1, 0.6, 0.8)}, DuelClip.LINEAR)
	c.key(go + 0.17, {&"hand_r": _at(-48.0, -0.86, 0.12, 0.42), &"weapon": _palm(-0.66, 0.56, 0.40, -0.5, 0.2, 0.8), &"chest": _v(0, -16, 2), &"hips": _v(0, -0.065, 0.070)}, DuelClip.OUT)
	var back: float = go + maxf(flight + 0.16, 0.38)
	c.key(back, {&"hand_r": _at(-46.0, -0.74, -0.06, 0.50), &"weapon": _palm(-0.40, 0.86, 0.30, -0.2, 0.0, 1.0), &"chest": _v(3, -14, 0)}, DuelClip.SMOOTH)
	_home(c, back)
	return _timed(c, 0.12, go, flight)


## The second way with the book on the near palm: the far hand scoops up from the knee.
static func _left_sweep(flight: float, aim: Vector2) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var go: float = 0.60
	c.face(&"effort").face(&"normal", go + flight + 0.16)
	c.key(0.18, {&"hips": _v(0.0, -0.010, -0.010), &"hips_rot": _v(-2, -4, 0), &"stretch": 1.03}, DuelClip.OUT)
	c.key(0.20, {&"chest": _v(-6, 4, 0), &"head": _v(4, -8, 0)}, DuelClip.OUT)
	c.key(0.21, {&"hand_l": _at(0.0, 0.34, 0.50, 0.70), &"hand_r": _at(0.0, -0.49, -0.36, 0.96), &"weapon": _palm(0.0, 0.92, -0.38, 0.2, 0.36, 0.9)}, DuelClip.SMOOTH)
	c.key(0.34, {&"hand_l": _at(20.0, 0.84, 0.10, 0.30)}, DuelClip.LINEAR)
	c.key(0.43, {&"hips": _v(0.01, -0.095, -0.060), &"hips_rot": _v(10, 16, 0), &"stretch": 0.96}, DuelClip.SMOOTH)
	c.key(0.45, {&"chest": _v(12, 18, -4), &"head": _v(-6, -30, 0)}, DuelClip.SMOOTH)
	c.key(0.46, {&"hand_l": _at(34.0, 0.64, -0.54, 0.50), &"hand_r": _at(34.0, -0.42, -0.36, 0.84)}, DuelClip.OUT)
	c.key(0.51, {&"hand_l": _at(34.0, 0.64, -0.58, 0.46), &"hips": _v(0.01, -0.105, -0.068)}, DuelClip.SMOOTH)
	_lunge(c, go, 0.225, -40.0)
	c.key(0.56, {&"hand_l": _at(0.0, 0.40, -0.66, 0.46)}, DuelClip.LINEAR)
	c.key(0.585, {&"hips": _v(0.0, -0.075, 0.080), &"hips_rot": _v(6, -30, 0), &"stretch": 1.04}, DuelClip.IN)
	c.key(0.60, {&"chest": _v(2, -18, 3), &"head": _v(-2, 16, 0)}, DuelClip.IN)
	c.key(go, {&"hand_l": _at(-48.0, 0.06, 0.02 + 0.8 * aim.y, 1.06)}, DuelClip.LINEAR)
	c.key(go + 0.02, {&"hand_r": _at(-48.0, -0.84, -0.42, 0.47), &"weapon": _palm(-0.20, 0.94, -0.10, 0.2, 0.1, 0.95)}, DuelClip.SMOOTH)
	c.key(go + 0.06, {&"hand_l": _at(-50.0, 0.02, 0.30 + 0.8 * aim.y, 1.02)}, DuelClip.LINEAR)
	c.key(go + 0.18, {&"hand_l": _at(-48.0, 0.10, 0.74, 0.66), &"chest": _v(-6, -16, 0), &"hips": _v(0, -0.045, 0.065)}, DuelClip.OUT)
	var back: float = go + maxf(flight + 0.16, 0.38)
	c.key(back, {&"hand_l": _at(-46.0, 0.12, 0.46, 0.76), &"chest": _v(0, -14, 0), &"hand_r": _at(-46.0, -0.78, -0.52, 0.49)}, DuelClip.SMOOTH)
	_home(c, back)
	return _timed(c, 0.12, go, flight)


## The critical: the light is scooped up from the ground and held high overhead, where it swells while the circle
## burns below and everything loose rises; a breath of stillness, then the whole body throws it.
static func _great(style: String, flight: float, aim: Vector2) -> DuelClip:
	var both: float = 1.0 if style == STAFF else 0.0
	var shaft: bool = has_shaft(style)
	var book: bool = style == GRIMOIRE
	var c: DuelClip = DuelClip.new()
	var go: float = 1.10
	c.face(&"effort").face(&"normal", go + flight + 0.24)
	# Down.
	c.key(0.20, {&"hips": _v(0.0, -0.095, 0.010), &"hips_rot": _v(12, -34, 0), &"stretch": 0.95}, DuelClip.OUT)
	c.key(0.22, {&"chest": _v(16, -14, 0), &"head": _v(2, 14, 0)}, DuelClip.OUT)
	# Up, and there it stays: only a tremble, and a little higher.
	c.key(0.50, {&"hips": _v(0.0, 0.004, -0.020), &"hips_rot": _v(-6, -30, 0), &"stretch": 1.05}, DuelClip.SMOOTH)
	c.key(0.54, {&"chest": _v(-13, -10, 0), &"head": _v(-8, 12, 0)}, DuelClip.SMOOTH)
	c.key(0.84, {&"hips": _v(0.0, 0.010, -0.034), &"chest": _v(-16, -14, 0), &"stretch": 1.065}, DuelClip.SMOOTH)
	# Coil and throw.
	c.key(0.98, {&"hips": _v(-0.01, -0.070, -0.095), &"hips_rot": _v(-4, -48, 0), &"chest": _v(-14, -24, 4), &"head": _v(4, 32, 0), &"stretch": 1.0}, DuelClip.SMOOTH)
	_lunge(c, go, 0.265, -36.0)
	c.key(1.09, {&"hips": _v(0.0, -0.110, 0.095), &"hips_rot": _v(12, -12 if not book else -32, 0), &"stretch": 1.02}, DuelClip.IN)
	c.key(go, {&"chest": _v(14, 6 if not book else -22, -3), &"head": _v(-10, -4 if not book else 20, 0)}, DuelClip.IN)
	c.key(go + 0.07, {&"hips": _v(0.0, -0.118, 0.108), &"chest": _v(18, 8 if not book else -24, -3)}, DuelClip.OUT)
	c.key(go + 0.24, {&"hips": _v(0.0, -0.080, 0.070), &"chest": _v(0, 0 if not book else -18, 0), &"head": _v(-2, -2 if not book else 16, 0)}, DuelClip.OUT)
	var yaw: float = -6.0 if not book else -54.0
	if shaft:
		c.key(0.24, {&"hand_r": _at(-48.0, -0.30, -0.34, 0.56), &"weapon": _shaft(-0.52, -0.30, 0.80), &"two_hand": both, &"slide": 0.0}, DuelClip.OUT)
		c.key(0.38, {&"hand_r": _at(-46.0, -0.20, 0.10, 0.80), &"weapon": _shaft(-0.30, 0.52, 0.80)}, DuelClip.LINEAR)
		c.key(0.54, {&"hand_r": _at(-40.0, -0.04, 0.66, 0.42), &"weapon": _shaft(-0.04, 0.96, -0.24)}, DuelClip.OUT)
		c.key(0.84, {&"hand_r": _at(-44.0, -0.04, 0.74, 0.36), &"weapon": _shaft(-0.04, 0.95, -0.30)}, DuelClip.SMOOTH)
		c.key(0.99, {&"hand_r": _at(-72.0, -0.26, 0.42, 0.10), &"weapon": _shaft(-0.06, 0.92, -0.38)}, DuelClip.SMOOTH)
		c.key(go - 0.05, {&"hand_r": _at(-36.0, -0.16, 0.30, 0.66), &"weapon": _shaft(0.0, 0.82, 0.56)}, DuelClip.IN)
		c.key(go, {&"hand_r": _at(yaw, -0.06, -0.06, 0.96), &"weapon": _shaft(aim.x, aim.y + 0.12, 1.0), &"slide": 0.06}, DuelClip.LINEAR)
		c.key(go + 0.07, {&"hand_r": _at(yaw, -0.05, -0.14, 1.02), &"weapon": _shaft(aim.x, aim.y - 0.10, 1.0)}, DuelClip.OUT)
		c.key(go + 0.24, {&"hand_r": _at(yaw, -0.10, 0.02, 0.76), &"weapon": _shaft(aim.x, aim.y + 0.52, 0.86)}, DuelClip.OUT)
	elif book:
		c.key(0.24, {&"hand_l": _at(-44.0, 0.20, -0.72, 0.50), &"hand_r": _at(-44.0, -0.20, -0.34, 0.66), &"weapon": _palm(0.0, 0.92, -0.38, 0.2, 0.36, 0.9)}, DuelClip.OUT)
		c.key(0.54, {&"hand_l": _at(-36.0, 0.22, 0.98, 0.22), &"hand_r": _at(-36.0, -0.62, -0.24, 0.52), &"weapon": _palm(-0.10, 0.98, -0.10, 0.1, 0.1, 1.0)}, DuelClip.SMOOTH)
		c.key(0.84, {&"hand_l": _at(-40.0, 0.22, 1.04, 0.14)}, DuelClip.SMOOTH)
		c.key(0.99, {&"hand_l": _at(-60.0, 0.40, 0.70, -0.30)}, DuelClip.SMOOTH)
		c.key(go - 0.045, {&"hand_l": _at(-50.0, 0.20, 0.80, 0.50)}, DuelClip.IN)
		c.key(go, {&"hand_l": _at(yaw, 0.02, 0.10 + 0.8 * aim.y, 1.06)}, DuelClip.LINEAR)
		c.key(go + 0.07, {&"hand_l": _at(yaw, 0.0, -0.14 + 0.8 * aim.y, 1.06)}, DuelClip.OUT)
		c.key(go + 0.24, {&"hand_l": _at(yaw, 0.06, 0.10, 0.86), &"hand_r": _at(yaw, -0.52, -0.38, 0.26)}, DuelClip.OUT)
	else:
		c.key(0.24, {&"hand_r": _at(-48.0, -0.24, -0.76, 0.46), &"weapon": _palm(0.0, 0.90, 0.42, 0.1, -0.4, 0.9), &"hand_l": _at(-48.0, 0.26, -0.40, 0.70), &"shield": _book(0.25, -0.2, 1.0)}, DuelClip.OUT)
		c.key(0.54, {&"hand_r": _at(-40.0, -0.14, 0.98, 0.20), &"weapon": _palm(0.0, 1.0, 0.0, 0.0, 0.0, 1.0), &"hand_l": _at(-40.0, 0.66, -0.12, 0.44), &"shield": _book(0.6, 0.1, 0.8)}, DuelClip.SMOOTH)
		c.key(0.84, {&"hand_r": _at(-44.0, -0.14, 1.04, 0.12)}, DuelClip.SMOOTH)
		c.key(0.99, {&"hand_r": _at(-72.0, -0.46, 0.68, -0.32), &"weapon": _palm(0.0, 0.86, 0.50, 0.0, 0.5, -0.86)}, DuelClip.SMOOTH)
		c.key(go - 0.045, {&"hand_r": _at(-34.0, -0.20, 0.80, 0.50), &"weapon": _palm(0.0, 0.30, 0.95, 0.0, 0.95, -0.30)}, DuelClip.IN)
		c.key(go, {&"hand_r": _at(yaw, -0.02, 0.08 + 0.8 * aim.y, 1.06), &"weapon": _palm(aim.x, aim.y, 1.0, 0.0, 1.0, -aim.y)}, DuelClip.LINEAR)
		c.key(go + 0.02, {&"hand_l": _at(yaw, 0.66, -0.40, 0.18), &"shield": _book(0.85, -0.10, 0.5)}, DuelClip.SMOOTH)
		c.key(go + 0.07, {&"hand_r": _at(yaw, 0.0, -0.10 + 0.8 * aim.y, 1.08), &"weapon": _palm(aim.x, aim.y - 0.30, 0.95, 0.0, 0.95, 0.30)}, DuelClip.OUT)
		c.key(go + 0.24, {&"hand_r": _at(yaw, -0.12, 0.06, 0.84), &"weapon": _palm(aim.x, 0.24, 0.97, 0.0, 0.97, -0.24)}, DuelClip.OUT)
	var back: float = go + maxf(flight + 0.20, 0.48)
	c.key(back, {&"hips": _v(0.0, -0.080, 0.066)}, DuelClip.SMOOTH)
	_home(c, back)
	return _timed(c, 0.20, go, flight)


## The staff is drawn back to the brow, dips while the fire gathers in its head, and is thrust out with the whole body;
## the spell kicks it up as it leaves.
static func _thrust(style: String, flight: float, aim: Vector2) -> DuelClip:
	var both: float = 1.0 if style == STAFF else 0.0
	var c: DuelClip = DuelClip.new()
	var go: float = 0.60
	c.face(&"effort").face(&"normal", go + flight + 0.16)
	# Back and up.
	c.key(0.17, {&"hips": _v(-0.01, -0.02, -0.050), &"hips_rot": _v(-5, -36, 0), &"stretch": 1.025}, DuelClip.OUT)
	c.key(0.20, {&"chest": _v(-9, -20, 3), &"head": _v(6, 14, 0)}, DuelClip.OUT)
	c.key(0.22, {&"hand_r": _at(-54.0, -0.22, 0.06, 0.91), &"weapon": _shaft(-0.24, 0.86, 0.50), &"two_hand": both, &"slide": -0.08}, DuelClip.OUT)
	# Down into the rear knee, the head of the staff comes over towards the enemy.
	c.key(0.42, {&"hips": _v(-0.01, -0.105, -0.075), &"hips_rot": _v(9, -46, 0), &"stretch": 0.95}, DuelClip.SMOOTH)
	c.key(0.44, {&"chest": _v(10, -22, 2), &"head": _v(-6, 26, 0)}, DuelClip.SMOOTH)
	c.key(0.46, {&"hand_r": _at(-66.0, -0.33, -0.16, 0.86), &"weapon": _shaft(-0.18, 0.52, 0.84)}, DuelClip.SMOOTH)
	c.key(0.51, {&"hips": _v(-0.01, -0.115, -0.085), &"hand_r": _at(-68.0, -0.33, -0.20, 0.86), &"weapon": _shaft(-0.18, 0.48, 0.88)}, DuelClip.SMOOTH)
	# Out: hips, then shoulders, then the staff.
	c.step(&"foot_l", 0.47, 0.585, _v(0.03, 0.0, 0.245), 0.055, DuelClip.SMOOTH)
	c.key(0.47, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.545, {&"foot_l_rot": _v(-14, 2, 0)}, DuelClip.OUT)
	c.key(0.60, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(0.50, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.62, {&"foot_r_rot": _v(24, -38, 0)}, DuelClip.OUT)
	c.key(0.59, {&"hips": _v(0.0, -0.095, 0.085), &"hips_rot": _v(12, -20, 0), &"stretch": 1.02}, DuelClip.IN)
	c.key(0.60, {&"chest": _v(10, -2, -4), &"head": _v(-6, -4, 0)}, DuelClip.IN)
	c.key(go, {&"hand_r": _at(-22.0, -0.06, -0.12, 0.98), &"weapon": _shaft(aim.x, aim.y + 0.16, 1.0), &"slide": -0.08}, DuelClip.IN)
	# The kick.
	c.key(go + 0.06, {&"hand_r": _at(-22.0, -0.05, -0.15, 1.02), &"weapon": _shaft(aim.x, aim.y - 0.04, 1.0), &"chest": _v(13, -1, -4), &"hips": _v(0, -0.100, 0.095)}, DuelClip.OUT)
	c.key(go + 0.16, {&"hand_r": _at(-28.0, -0.12, -0.04, 0.74), &"weapon": _shaft(aim.x, aim.y + 0.46, 0.88), &"chest": _v(-2, -10, 0), &"hips": _v(0, -0.075, 0.055)}, DuelClip.OUT)
	c.key(go + 0.32, {&"hand_r": _at(-24.0, -0.10, -0.16, 0.86), &"weapon": _shaft(aim.x, 0.20, 0.98), &"chest": _v(6, -6, -2), &"hips": _v(0, -0.090, 0.070), &"head": _v(-2, -2, 0)}, DuelClip.SMOOTH)
	var back: float = go + maxf(flight + 0.16, 0.38)
	c.key(back, {&"hand_r": _at(-24.0, -0.10, -0.18, 0.84), &"weapon": _shaft(aim.x, 0.22, 0.98), &"slide": -0.08}, DuelClip.SMOOTH)
	_home(c, back)
	c.at(&"charge", 0.10).at(&"release", go).at(&"contact", go + flight).at(&"free", go + flight + 0.54)
	return c


## The open hand sinks, circles back past the hip up to the ear and gathers fire on the way; then the whole side pushes
## it out behind a flat palm, and the arm springs back.
static func _push(flight: float, aim: Vector2) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var go: float = 0.60
	c.face(&"effort").face(&"normal", go + flight + 0.16)
	c.key(0.16, {&"hips": _v(-0.01, -0.050, 0.020), &"hips_rot": _v(8, -32, 0), &"stretch": 0.97}, DuelClip.OUT)
	c.key(0.18, {&"chest": _v(10, -14, 2), &"head": _v(-4, 10, 0)}, DuelClip.OUT)
	c.key(0.19, {&"hand_r": _at(-46.0, -0.42, -0.78, 0.22), &"weapon": _palm(-0.25, 0.80, 0.55, 0.2, -0.6, 0.8)}, DuelClip.SMOOTH)
	c.key(0.22, {&"hand_l": _at(-46.0, 0.20, -0.12, 0.90), &"shield": _book(0.16, -0.12, 1.0)}, DuelClip.SMOOTH)
	# Round and up behind the shoulder, the weight goes back.
	c.key(0.32, {&"hand_r": _at(-62.0, -0.72, -0.34, -0.42), &"weapon": _palm(-0.30, 0.90, 0.30, 0.0, -0.3, 0.9)}, DuelClip.LINEAR)
	c.key(0.42, {&"hips": _v(-0.01, -0.060, -0.080), &"hips_rot": _v(-6, -50, 0), &"stretch": 1.01}, DuelClip.SMOOTH)
	c.key(0.45, {&"chest": _v(-10, -26, 5), &"head": _v(8, 34, 0)}, DuelClip.SMOOTH)
	c.key(0.45, {&"hand_r": _at(-76.0, -0.56, 0.26, -0.30), &"weapon": _palm(-0.10, 0.72, 0.68, 0.0, 0.70, -0.70)}, DuelClip.OUT)
	c.key(0.46, {&"hand_l": _at(-76.0, 0.04, 0.06, 0.98), &"shield": _book(0.05, 0.0, 1.0)}, DuelClip.SMOOTH)
	c.key(0.51, {&"hips": _v(-0.01, -0.070, -0.090), &"hand_r": _at(-78.0, -0.56, 0.26, -0.38), &"chest": _v(-12, -28, 5)}, DuelClip.SMOOTH)
	# Out.
	c.step(&"foot_l", 0.46, 0.575, _v(0.03, 0.0, 0.225), 0.055, DuelClip.SMOOTH)
	c.key(0.46, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.535, {&"foot_l_rot": _v(-14, 2, 0)}, DuelClip.OUT)
	c.key(0.59, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(0.50, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.62, {&"foot_r_rot": _v(26, -36, 0)}, DuelClip.OUT)
	c.key(0.585, {&"hips": _v(0.0, -0.080, 0.085), &"hips_rot": _v(10, -4, 0), &"stretch": 1.03}, DuelClip.IN)
	c.key(0.60, {&"chest": _v(10, 18, -4), &"head": _v(-6, -16, 0)}, DuelClip.IN)
	c.key(0.56, {&"hand_r": _at(-30.0, -0.38, 0.22, 0.34), &"weapon": _palm(aim.x, aim.y + 0.20, 0.95, 0.0, 0.96, -0.20)}, DuelClip.IN)
	c.key(go, {&"hand_r": _at(14.0, -0.02, 0.06 + 0.8 * aim.y, 1.06), &"weapon": _palm(aim.x, aim.y, 1.0, 0.0, 1.0, -aim.y)}, DuelClip.LINEAR)
	# The book flies back as the hand goes out.
	c.key(go + 0.02, {&"hand_l": _at(14.0, 0.66, -0.40, 0.18), &"shield": _book(0.85, -0.10, 0.5)}, DuelClip.SMOOTH)
	c.key(go + 0.06, {&"hand_r": _at(16.0, 0.0, 0.05 + 0.8 * aim.y, 1.10), &"weapon": _palm(aim.x, aim.y - 0.06, 1.0, 0.0, 1.0, -aim.y), &"chest": _v(13, 20, -4), &"hips": _v(0, -0.085, 0.095)}, DuelClip.OUT)
	c.key(go + 0.16, {&"hand_r": _at(6.0, -0.14, 0.18 + 0.8 * aim.y, 0.80), &"weapon": _palm(aim.x, aim.y + 0.34, 0.92, 0.0, 0.92, -0.36), &"chest": _v(-4, 10, 0), &"hips": _v(0, -0.060, 0.055)}, DuelClip.OUT)
	c.key(go + 0.32, {&"hand_r": _at(8.0, -0.08, 0.02, 0.92), &"weapon": _palm(aim.x, 0.10, 0.99, 0.0, 0.99, -0.10), &"chest": _v(4, 12, -2), &"hips": _v(0, -0.075, 0.070), &"head": _v(0, -10, 0)}, DuelClip.SMOOTH)
	var back: float = go + maxf(flight + 0.16, 0.38)
	c.key(back, {&"hand_r": _at(8.0, -0.10, -0.02, 0.90), &"weapon": _palm(0.0, 0.16, 0.98, 0.0, 0.98, -0.16), &"hand_l": _at(8.0, 0.56, -0.44, 0.30)}, DuelClip.SMOOTH)
	_home(c, back)
	c.at(&"charge", 0.12).at(&"release", go).at(&"contact", go + flight).at(&"free", go + flight + 0.54)
	return c


## The book stays on the near palm and is lifted out of the way; the far hand strokes over the page, draws back to the
## shoulder and is thrown forward with it.
static func _left_push(flight: float, aim: Vector2) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var go: float = 0.58
	c.face(&"effort").face(&"normal", go + flight + 0.16)
	c.key(0.18, {&"hips": _v(0.0, -0.045, 0.0), &"hips_rot": _v(8, -8, 0), &"stretch": 0.97}, DuelClip.OUT)
	c.key(0.19, {&"chest": _v(12, -2, 0), &"head": _v(8, -10, 0)}, DuelClip.OUT)
	c.key(0.20, {&"hand_l": _at(-10.0, -0.24, -0.18, 0.90)}, DuelClip.SMOOTH)
	c.key(0.22, {&"hand_r": _at(-10.0, -0.52, -0.42, 0.96), &"weapon": _palm(0.05, 0.86, -0.50, 0.25, 0.46, 0.85)}, DuelClip.SMOOTH)
	c.key(0.41, {&"hips": _v(0.01, -0.060, -0.075), &"hips_rot": _v(-4, 10, 0), &"stretch": 1.01}, DuelClip.SMOOTH)
	c.key(0.43, {&"chest": _v(-8, 18, -4), &"head": _v(6, -26, 0)}, DuelClip.SMOOTH)
	c.key(0.43, {&"hand_l": _at(28.0, 0.68, 0.16, 0.56)}, DuelClip.SMOOTH)
	c.key(0.44, {&"hand_r": _at(28.0, -0.52, -0.36, 0.92), &"weapon": _palm(0.0, 0.90, -0.42, 0.2, 0.4, 0.9)}, DuelClip.SMOOTH)
	c.key(0.49, {&"hips": _v(0.01, -0.070, -0.085), &"chest": _v(-10, 20, -4), &"hand_l": _at(30.0, 0.68, 0.18, 0.52)}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.44, 0.555, _v(0.03, 0.0, 0.225), 0.055, DuelClip.SMOOTH)
	c.key(0.44, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.515, {&"foot_l_rot": _v(-14, 2, 0)}, DuelClip.OUT)
	c.key(0.57, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(0.48, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.60, {&"foot_r_rot": _v(24, -40, 0)}, DuelClip.OUT)
	c.key(0.565, {&"hips": _v(0.0, -0.080, 0.085), &"hips_rot": _v(10, -34, 0), &"stretch": 1.03}, DuelClip.IN)
	c.key(0.58, {&"chest": _v(8, -22, 4), &"head": _v(-4, 20, 0)}, DuelClip.IN)
	c.key(go, {&"hand_l": _at(-56.0, 0.02, 0.06 + 0.8 * aim.y, 1.08)}, DuelClip.IN)
	c.key(go + 0.02, {&"hand_r": _at(-56.0, -0.84, -0.42, 0.47), &"weapon": _palm(-0.20, 0.94, -0.10, 0.2, 0.1, 0.95)}, DuelClip.SMOOTH)
	c.key(go + 0.06, {&"hand_l": _at(-58.0, 0.0, 0.05 + 0.8 * aim.y, 1.10), &"chest": _v(11, -24, 4), &"hips": _v(0, -0.085, 0.095)}, DuelClip.OUT)
	c.key(go + 0.16, {&"hand_l": _at(-48.0, 0.08, 0.20 + 0.8 * aim.y, 0.80), &"chest": _v(-4, -14, 0), &"hips": _v(0, -0.060, 0.055)}, DuelClip.OUT)
	c.key(go + 0.32, {&"hand_l": _at(-50.0, 0.04, 0.02, 0.94), &"chest": _v(4, -18, 2), &"hips": _v(0, -0.075, 0.070), &"head": _v(0, 14, 0)}, DuelClip.SMOOTH)
	var back: float = go + maxf(flight + 0.16, 0.38)
	c.key(back, {&"hand_l": _at(-50.0, 0.06, -0.04, 0.92), &"hand_r": _at(-50.0, -0.78, -0.52, 0.49)}, DuelClip.SMOOTH)
	_home(c, back)
	c.at(&"charge", 0.12).at(&"release", go).at(&"contact", go + flight).at(&"free", go + flight + 0.54)
	return c


## One quiet step back while the arms sink into the guard; the body is there before the hands are.
static func _home(c: DuelClip, t: float) -> void:
	c.key(t + 0.10, {&"foot_r_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.05, {&"hips": _v(0, -0.055, 0.030)}, DuelClip.SMOOTH)
	c.step(&"foot_l", t + 0.05, t + 0.23, null, 0.05)
	c.key(t + 0.05, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.20, {&"foot_l_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.26, {&"hips": _v(0, -0.040, -0.012), &"hips_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.32, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"slide": null, &"two_hand": null}, DuelClip.SMOOTH)
	c.key(t + 0.36, {&"chest": null, &"head": null}, DuelClip.SMOOTH)
	c.key(t + 0.42, {&"hips": null, &"stretch": null}, DuelClip.SMOOTH)


# ---------------------------------------------------------------------------
# On the receiving end
# ---------------------------------------------------------------------------

## The hands of someone who is struck: thrown open, but whatever they hold stays in them.
static func _thrown(c: DuelClip, style: String, time: float, far: float) -> void:
	match style:
		STAFF, ROD:
			# In one hand it may be a whole spear: that goes out to the side and not up.
			c.key(time, {&"hand_r": _v(-0.86, -0.34, -0.10 - far), &"weapon": _shaft(-0.62, 0.74, -0.26) if style == STAFF else _shaft(-0.86, 0.30, -0.40), &"hand_l": _v(0.72, -0.40, 0.10 - far), &"two_hand": 0.0, &"slide": 0.0}, DuelClip.OUT)
		GRIMOIRE:
			c.key(time, {&"hand_r": _v(-0.80, -0.30, 0.06 - far), &"weapon": _palm(-0.55, 0.80, 0.10, 0.2, 0.0, 1.0), &"hand_l": _v(0.72, -0.46, 0.02 - far)}, DuelClip.OUT)
		_:
			c.key(time, {&"hand_r": _v(-0.82, -0.40, -0.06 - far), &"weapon": _palm(-0.50, 0.72, 0.40, 0.2, 0.3, 0.9), &"hand_l": _v(0.66, -0.52, 0.06 - far), &"shield": _book(0.85, 0.10, 0.45)}, DuelClip.OUT)


## On the way back to the guard: the hands come in front of the body again.
static func _collected(c: DuelClip, style: String, time: float) -> void:
	match style:
		STAFF, ROD:
			c.key(time, {&"hand_r": _v(-0.46, -0.44, 0.50), &"weapon": _shaft(-0.26, 0.94, 0.18), &"hand_l": _v(0.26, -0.56, 0.56)}, DuelClip.SMOOTH)
		GRIMOIRE:
			c.key(time, {&"hand_r": _v(-0.40, -0.48, 0.56), &"weapon": _palm(-0.15, 0.96, -0.20, 0.3, 0.2, 0.9), &"hand_l": _v(0.26, -0.56, 0.56)}, DuelClip.SMOOTH)
		_:
			c.key(time, {&"hand_r": _v(-0.48, -0.56, 0.44), &"weapon": _palm(-0.25, 0.94, 0.20, 0.3, -0.1, 0.94), &"hand_l": _v(0.30, -0.46, 0.60), &"shield": _book(0.45, -0.10, 0.9)}, DuelClip.SMOOTH)


static func _hands_home(c: DuelClip, time: float) -> void:
	for channel: StringName in HANDS:
		c.key(time, {channel: null}, DuelClip.SMOOTH)


## Too late: the arms only begin to come up.
static func caught(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.caught(DuelStyles.SWORD).without(HANDS)
	match style:
		STAFF, ROD:
			c.key(0.16, {&"hand_r": _at(-4.0, -0.62, -0.30, 0.34), &"weapon": _shaft(-0.42, 0.90, 0.04), &"hand_l": _at(-4.0, 0.52, -0.50, 0.28), &"two_hand": 0.0}, DuelClip.SMOOTH)
		GRIMOIRE:
			c.key(0.16, {&"hand_r": _at(-4.0, -0.66, -0.44, 0.22), &"weapon": _palm(-0.30, 0.94, 0.0, 0.2, 0.0, 1.0), &"hand_l": _at(-4.0, 0.50, -0.42, 0.36)}, DuelClip.SMOOTH)
		_:
			c.key(0.16, {&"hand_r": _at(-4.0, -0.64, -0.52, 0.18), &"weapon": _palm(-0.30, 0.90, 0.30, 0.2, -0.2, 0.9), &"hand_l": _at(-4.0, 0.60, -0.44, 0.24), &"shield": _book(0.80, -0.05, 0.5)}, DuelClip.SMOOTH)
	return DuelClips.stand_still(c, DuelClips.caught_lead(DuelStyles.SWORD) + 0.05)


static func flinch(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.flinch(DuelStyles.SWORD).without(HANDS)
	_thrown(c, style, 0.09, 0.22)
	_collected(c, style, 0.27)
	_hands_home(c, 0.54)
	return c


static func heavy_hit(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.heavy_hit(DuelStyles.SWORD).without(HANDS).without([&"hips"])
	# On short legs the hips must not leave before the feet do.
	c.key(0.06, {&"hips": _v(0.0, 0.03, -0.12)}, DuelClip.OUT)
	c.key(0.26, {&"hips": _v(0, -0.12, -0.42)}, DuelClip.LINEAR)
	c.key(0.68, {&"hips": _v(0, -0.105, -0.39)}, DuelClip.SMOOTH)
	c.key(0.93, {&"hips": null}, DuelClip.SMOOTH)
	_thrown(c, style, 0.10, 0.0)
	_collected(c, style, 0.38)
	_hands_home(c, 0.92)
	return c


static func block(style: String) -> DuelClip:
	var hit: float = DuelClips.BLOCK_LEAD
	var c: DuelClip = DuelClips.block(false, DuelStyles.SWORD).without(HANDS)
	match style:
		STAFF, ROD:
			c.key(hit - 0.02, {&"hand_r": _at(-4.0, 0.10, -0.12, 0.92), &"weapon": _shaft(0.34, 0.93, 0.10), &"two_hand": 1.0 if style == STAFF else 0.0}, DuelClip.OUT)
			c.key(hit + 0.05, {&"hand_r": _at(-4.0, 0.10, -0.10, 0.68)}, DuelClip.OUT)
		GRIMOIRE:
			c.key(hit - 0.02, {&"hand_l": _at(-4.0, -0.20, 0.0, 1.02), &"hand_r": _at(-4.0, -0.62, -0.40, 0.20), &"weapon": _palm(-0.2, 0.95, 0.0, 0.2, 0.0, 1.0)}, DuelClip.OUT)
			c.key(hit + 0.05, {&"hand_l": _at(-4.0, -0.16, 0.02, 0.76)}, DuelClip.OUT)
		_:
			c.key(hit - 0.02, {&"hand_r": _at(-4.0, 0.10, 0.0, 1.02), &"weapon": _palm(0.0, 0.0, 1.0, 0.0, 1.0, 0.0), &"hand_l": _at(-4.0, 0.60, -0.40, 0.24), &"shield": _book(0.8, -0.05, 0.5)}, DuelClip.OUT)
			c.key(hit + 0.05, {&"hand_r": _at(-4.0, 0.08, 0.02, 0.76)}, DuelClip.OUT)
	_hands_home(c, hit + 0.46)
	return c


## Whatever is held is pulled close to the body, for a leap or a duck.
static func _drawn_in(c: DuelClip, style: String, time: float) -> void:
	match style:
		STAFF, ROD:
			c.key(time, {&"hand_r": _at(-58.0, -0.40, -0.30, 0.20), &"weapon": _shaft(-0.16, 0.96, -0.24), &"hand_l": _at(-58.0, 0.30, -0.40, 0.20), &"two_hand": 0.0}, DuelClip.OUT)
		GRIMOIRE:
			c.key(time, {&"hand_r": _at(-58.0, -0.46, -0.40, 0.16), &"weapon": _palm(-0.1, 0.98, -0.1, 0.2, 0.1, 1.0), &"hand_l": _at(-58.0, 0.34, -0.34, 0.24)}, DuelClip.OUT)
		_:
			c.key(time, {&"hand_r": _at(-58.0, -0.54, -0.50, 0.06), &"weapon": _palm(-0.2, 0.96, 0.0, 0.2, 0.0, 1.0), &"hand_l": _at(-58.0, 0.30, -0.36, 0.22), &"shield": _book(0.5, 0.0, 0.8)}, DuelClip.OUT)


static func dodge(style: String, more: float) -> DuelClip:
	var c: DuelClip = DuelClips.dodge(more, DuelStyles.SWORD).without(HANDS)
	_drawn_in(c, style, 0.16)
	_collected(c, style, 0.46)
	_hands_home(c, 0.76)
	return c


## Under a spell. The front foot is drawn in before the hips come up: on short legs it would be dragged along.
static func duck(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.duck(DuelStyles.SWORD).without(HANDS)
	c.without([&"hips"])
	c.key(0.17, {&"hips": _v(0.0, -0.27, -0.05)}, DuelClip.OUT)
	c.key(0.53, {&"hips": _v(0.0, -0.265, -0.05)}, DuelClip.SMOOTH)
	c.key(0.70, {&"hips": null}, DuelClip.SMOOTH)
	_drawn_in(c, style, 0.16)
	_collected(c, style, 0.46)
	_hands_home(c, 0.76)
	return c


static func death(hard: bool, style: String) -> DuelClip:
	var c: DuelClip = DuelClips.death(hard, DuelStyles.SWORD)
	# With a wide robe keep the knees bent so the hem does not prop up the back. With a staff the
	# legs stretch out together, or the rear shin pushes the shoulders back up as the foot comes down.
	var far: float = DuelClips.DEATH_FAR.y if hard else DuelClips.DEATH_FAR.x
	var front: float = -0.23 if style == GRIMOIRE else (0.14 if style == STAFF else 0.02)
	c.without([&"foot_l"])
	c.step(&"foot_l", 0.03, 0.20, _v(0.04, 0.0, -0.06 - far), 0.26, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.205, 0.68, _v(0.09, 0.0, front - far), 0.10, DuelClip.SMOOTH)
	if style in [GRIMOIRE, STAFF]:
		c.without([&"foot_r"])
		c.step(&"foot_r", 0.02, 0.22, _v(-0.06, 0.0, -0.42 - far), 0.24, DuelClip.SMOOTH)
		c.step(&"foot_r", 0.44, 0.66, _v(-0.08, 0.0, (-0.30 if style == GRIMOIRE else -0.08) - far), 0.08, DuelClip.SMOOTH)
	if not has_shaft(style):
		# The arm with the light or the book falls past the head and not across the body, and is the last to lie still.
		c.without([&"weapon", &"hand_r"])
		c.key(0.13, {&"hand_r": _v(-0.24, 1.12, -0.32), &"weapon": _palm(-0.30, 0.94, 0.10, 0.0, 0.1, -1.0)}, DuelClip.OUT)
		c.key(0.44, {&"hand_r": _v(-0.62, 1.0, -0.50), &"weapon": _palm(-0.25, 0.96, 0.05, -0.2, 0.1, -1.0)}, DuelClip.SMOOTH)
		c.key(0.66, {&"hand_r": _v(-0.60, 1.02, -0.50), &"weapon": _palm(-0.10, 1.0, 0.0, -0.5, 0.0, -0.85)}, DuelClip.IN)
	if style == TOME:
		# What the other hand holds lies on the ground and not in it.
		c.without([&"hand_l", &"shield"])
		c.key(0.12, {&"hand_l": _v(0.88, -0.45, -0.10), &"shield": DuelPose.face(_v(0.95, 0.20, 0.0))}, DuelClip.OUT)
		c.key(0.54, {&"shield": DuelPose.face(_v(0.15, 1.0, 0.05), Vector3.FORWARD)}, DuelClip.SMOOTH)
		c.key(0.26, {&"hand_l": _v(0.82, -0.35, 0.10)}, DuelClip.SMOOTH)
		c.key(0.53, {&"hand_l": _v(0.90, 0.10, 0.15)}, DuelClip.SMOOTH)
		c.key(0.64, {&"hand_l": _v(0.98, 0.10, -0.34)}, DuelClip.IN)
	if style == GRIMOIRE:
		# An open hand is longer than a fist and would reach into the ground.
		c.without([&"hand_l", &"hand_r"])
		# A broad book lies past the head and not on it.
		c.key(0.13, {&"hand_r": _v(-0.44, 1.02, 0.02)}, DuelClip.OUT)
		c.key(0.40, {&"hand_r": _v(-0.36, 1.10, 0.04)}, DuelClip.SMOOTH)
		c.key(0.71, {&"hand_r": _v(-0.36, 1.08, -0.34)}, DuelClip.IN)
		c.without([&"weapon"])
		c.key(0.13, {&"weapon": _palm(-0.30, 0.94, 0.10, 0.0, 0.1, -1.0)}, DuelClip.OUT)
		c.key(0.40, {&"weapon": _palm(-0.20, 0.55, -0.80, -0.2, -0.8, -0.5)}, DuelClip.SMOOTH)
		# It tips over once the arm lies.
		c.key(0.60, {&"weapon": _palm(-0.13, 0.80, -0.60, -0.3, -0.6, -0.75)}, DuelClip.SMOOTH)
		c.key(0.68, {&"weapon": _palm(-0.10, 0.60, -0.80, -0.3, -0.8, -0.55)}, DuelClip.IN)
		c.key(0.12, {&"hand_l": _v(0.88, -0.45, -0.10)}, DuelClip.OUT)
		c.key(0.40, {&"hand_l": _v(0.84, 0.0, 0.30)}, DuelClip.SMOOTH)
		c.key(0.56, {&"hand_l": _v(0.86, 0.10, 0.36)}, DuelClip.SMOOTH)
		c.key(0.68, {&"hand_l": _v(0.96, 0.05, -0.20)}, DuelClip.IN)
	return c


## Turned to those who watch, with whatever is held set down or held aside and the other hand up. `side`: 1 for the
## fighter on the left.
static func victory(style: String, side: float = 1.0) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var turn: float = -44.0 * side
	c.key(0.15, {&"hips": _v(0, -0.055, 0), &"chest": _v(9, -12, 0), &"stretch": 0.97}, DuelClip.OUT)
	c.step(&"foot_r", 0.10, 0.32, _v(-0.055, 0.0, -0.065), 0.09)
	c.key(0.15, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.29, {&"foot_r_rot": _v(0, -58 if side > 0.0 else 8, 0)}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.28, 0.50, _v(0.055, 0.0, 0.045), 0.09)
	c.key(0.33, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.47, {&"foot_l_rot": _v(0, -26 if side > 0.0 else 40, 0)}, DuelClip.SMOOTH)
	c.key(0.38, {&"hips": _v(0, 0.0, 0.0), &"hips_rot": _v(-2, turn, 0), &"chest": _v(-6, turn * 0.25, 0), &"head": _v(-4, turn * 0.12, 0), &"stretch": 1.03}, DuelClip.OVERSHOOT)
	match style:
		STAFF, ROD:
			# The staff has to stay out in front while the shoulders turn under it.
			c.key(0.14, {&"hand_r": _at(-36.0, -0.20, -0.06, 1.04), &"weapon": _shaft(-0.14, 1.0, 0.50)}, DuelClip.OUT)
			c.key(0.40, {&"hand_r": _v(-0.62, -0.28, 0.50), &"weapon": _shaft(0.0, 1.0, 0.04), &"two_hand": 0.0, &"slide": 0.0, &"hand_l": _v(0.52, 0.82, 0.22)}, DuelClip.OVERSHOOT)
		GRIMOIRE:
			c.key(0.16, {&"hand_r": _at(-30.0, -0.56, -0.16, 0.98)}, DuelClip.OUT)
			c.key(0.40, {&"hand_r": _v(-0.46, -0.44, 0.56), &"weapon": _palm(-0.10, 0.96, -0.2, 0.2, 0.2, 0.95), &"hand_l": _v(0.52, 0.82, 0.22)}, DuelClip.OVERSHOOT)
		_:
			c.key(0.40, {&"hand_r": _v(-0.52, 0.78, 0.26), &"weapon": _palm(0.0, 1.0, 0.0, 0.0, 0.0, 1.0), &"hand_l": _v(0.42, -0.44, 0.50), &"shield": _book(0.3, 0.0, 0.95)}, DuelClip.OVERSHOOT)
	c.key(30.0, {&"stretch": 1.03}, DuelClip.LINEAR)
	return c
