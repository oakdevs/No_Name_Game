class_name DuelBowClips
extends RefCounted
## Performances with a bow. DuelClips hands over to these for every style that DuelStyles calls a bow.
##
## The bow is in the left hand, away from the camera; the right one draws, so the chest opens towards the picture.
## Hands are given in the directions of the stage, as in DuelPoleClips. `draw` pulls the string back and `two_hand` puts
## the right hand on it. Moments besides the usual ones: "take" (an arrow comes out of the quiver), "release" and
## "contact", which is `flight` seconds later, when the arrow arrives.
##
## `aim` is the slope of the shot to the left and up; DuelExchange works it out, so that the arrow leaves straight for its
## mark.

const BOW: String = DuelStyles.BOW
const SHORTBOW: String = DuelStyles.SHORTBOW
const REACH: float = 0.09
const FULL: float = DuelRig.FULL_DRAW
const HANDS: Array[StringName] = [&"hand_r", &"hand_l", &"weapon", &"shield", &"slide", &"two_hand", &"apart", &"draw"]


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _at(yaw: float, x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).rotated(Vector3.UP, -deg_to_rad(yaw))


## The bow with its upper end towards x, y, z and its belly towards the last three.
static func _aim(x: float, y: float, z: float, ex: float, ey: float, ez: float) -> Quaternion:
	return DuelPose.aim(_v(x, y, z), _v(ex, ey, ez))


## Ready to shoot at a slope of `aim`, tipped `cant` to the near side (0 upright, 1 halfway to lying flat).
static func _sight(aim: Vector2, cant: float) -> Quaternion:
	var way: Vector3 = _v(aim.x, aim.y, 1).normalized()
	return DuelPose.aim(_v(-cant, 1, -aim.y), way)


static func carries_arrow(style: String) -> bool:
	return style == SHORTBOW


# ---------------------------------------------------------------------------
# Guard stances
# ---------------------------------------------------------------------------

static func guard(style: String, time: float, p: DuelPose) -> void:
	var breath: float = sin(time * 2.6)
	var late: float = sin(time * 2.6 - 0.7)
	var sway: float = sin(time * 1.15 + 0.6)
	p.gaze = 0.6
	p.stretch = 1.0 + 0.008 * breath
	p.slide = 0.0
	p.apart = 0.0
	p.shield = Quaternion.IDENTITY
	p.foot_l_rot = _v(0.0, 6.0, 0.0)
	if style == SHORTBOW:
		# Low and wide, the arrow on the string, half drawn already.
		p.foot_l = _v(0.03, 0.0, 0.16)
		p.foot_r = _v(-0.05, 0.0, -0.16)
		p.foot_r_rot = _v(0.0, -46.0, 0.0)
		p.hips = _v(0.008 * sway, -0.085 + 0.006 * breath, 0.010 + 0.010 * sway)
		p.hips_rot = _v(10.0, -36.0, 0.8 * sway)
		p.chest = _v(12.0 + 1.6 * breath, -16.0, -0.8 * sway)
		p.head = _v(-4.0 - 1.0 * late, 20.0, 0.0)
		p.hand_l = _at(-52.0, -0.22, -0.32 + 0.03 * late, 1.00)
		p.weapon = _aim(-0.52, 0.86, 0.14 + 0.03 * late, 0.10, -0.10, 0.95)
		p.hand_r = _at(-52.0, -0.40, -0.70, 0.30)
		p.two_hand = 1.0
		p.draw = 0.05 + 0.008 * late
	else:
		# Tall and at ease, the bow low beside the left hip, the right hand free.
		p.foot_l = _v(0.02, 0.0, 0.09)
		p.foot_r = _v(-0.04, 0.0, -0.10)
		p.foot_r_rot = _v(0.0, -48.0, 0.0)
		p.hips = _v(0.010 * sway, -0.020 + 0.005 * breath, -0.012 + 0.006 * sway)
		p.hips_rot = _v(1.0, -30.0, 1.0 * sway)
		p.chest = _v(-3.0 + 1.6 * breath, -12.0, -0.8 * sway)
		p.head = _v(2.0 - 1.0 * late, 10.0, 0.0)
		p.hand_l = _at(-42.0, 0.44, -0.78 + 0.02 * late, 0.46)
		p.weapon = _aim(0.10, 0.56, 0.82 + 0.03 * late, 0.0, -0.82, 0.56)
		p.hand_r = _at(-42.0, -0.34, -0.88 + 0.02 * late, -0.06)
		p.two_hand = 0.0
		p.draw = 0.0


# ---------------------------------------------------------------------------
# Shots
# ---------------------------------------------------------------------------

## Preview and ordinary shots. The exchange also knows the fighter and the outcome.
static func attack(style: String, crit: bool, flight: float, aim: Vector2, other: bool, _near: bool) -> DuelClip:
	if crit:
		return critical(style, flight, aim, "", false)
	if style == SHORTBOW:
		return _snap(flight, aim, other)
	return _shot(flight, aim, other)


## The right hand goes over the shoulder to the quiver and back down to the string, around the head.
static func _reach_back(c: DuelClip, t: float, yaw: float, nocked: float) -> void:
	c.key(t - REACH, {&"hand_r": _at(yaw, -0.72, 0.30, -0.30)}, DuelClip.IN)
	c.key(t, {&"hand_r": _at(yaw, -0.24, 0.42, -0.48)}, DuelClip.OUT)
	c.key(t + 0.03, {&"hand_r": _at(yaw, -0.44, 0.58, -0.50), &"two_hand": 0.0}, DuelClip.SMOOTH)
	c.key((t + nocked) * 0.5 + 0.03, {&"hand_r": _at(yaw, -0.80, 0.36, 0.16), &"two_hand": 0.12}, DuelClip.IN)
	c.key(nocked, {&"hand_r": _at(yaw, -0.40, -0.05, 0.60), &"two_hand": 1.0}, DuelClip.OUT)
	c.at(&"take", t)


## Still until the fingers open; then the string snaps forward and trembles, and the hand slips back behind the ear.
static func _let_go(c: DuelClip, t: float, yaw: float) -> void:
	c.key(t, {&"two_hand": 1.0}, DuelClip.LINEAR)
	c.key(t, {&"draw": &"stay", &"weapon": &"stay", &"hand_l": &"stay", &"chest": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.001, {&"two_hand": 0.0, &"hand_r": _at(yaw, -0.30, 0.16, -0.10)}, DuelClip.HOLD)
	c.key(t + 0.02, {&"draw": -0.022}, DuelClip.LINEAR)
	c.key(t + 0.05, {&"draw": 0.016}, DuelClip.SMOOTH)
	c.key(t + 0.08, {&"draw": -0.009}, DuelClip.SMOOTH)
	c.key(t + 0.11, {&"draw": 0.0}, DuelClip.SMOOTH)
	c.key(t + 0.07, {&"hand_r": _at(yaw, -0.34, 0.34, -0.78)}, DuelClip.OUT_HARD)
	c.at(&"release", t)


## An arrow out of the quiver, up with the bow, back to the cheek, a breath of stillness, and gone.
static func _shot(flight: float, aim: Vector2, other: bool) -> DuelClip:
	# The second one is aimed from below, the bow tipped to the side.
	var cant: float = 0.75 if other else 0.10
	var low: float = -0.10 if other else 0.0
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.86)
	c.key(0.16, {&"hips": _v(0, -0.03, -0.05), &"hips_rot": _v(-2, -40, 0), &"chest": _v(-6, -18, 5), &"head": _v(2, 20, 0)}, DuelClip.SMOOTH)
	_reach_back(c, 0.15, -58.0, 0.35)
	c.key(0.20, {&"hand_l": _at(-60.0, 0.28, -0.50, 0.74), &"weapon": _aim(-0.10, 0.84, 0.50, 0, -0.5, 0.84)}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.20, 0.36, _v(0.04, 0.0, 0.25), 0.05)
	c.key(0.20, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.36, {&"foot_l_rot": _v(0, -4, 0)}, DuelClip.SMOOTH)
	c.key(0.35, {&"hips": _v(0, -0.045 + low, 0.0), &"hips_rot": _v(2, -54, 0), &"chest": _v(2 - 60.0 * low, -24, 0), &"head": _v(0, 38, 0)}, DuelClip.SMOOTH)
	# Carry the nock past the outside of the chest as the bow comes up.
	c.key(0.27, {&"hand_l": _at(-70.0, -0.12, -0.12, 1.06), &"weapon": _sight(aim * 0.4, cant)}, DuelClip.SMOOTH)
	c.key(0.35, {&"hand_l": _at(-78.0, -0.60, -0.12, 0.98), &"weapon": _sight(aim * 0.5 + Vector2(0.0, -0.12), cant), &"draw": 0.04}, DuelClip.SMOOTH)
	# Both arms part: the bow goes forward while the string comes back.
	c.key(0.50, {&"hips": _v(0, -0.060 + low, 0.045), &"hips_rot": _v(2, -58, 0), &"chest": _v(-2 - 60.0 * low, -28, -2), &"head": _v(2, 44, 0)}, DuelClip.SMOOTH)
	c.key(0.50, {&"hand_l": _at(-86.0, -0.57, 0.10, 0.98), &"weapon": _sight(aim, cant), &"draw": FULL * 0.93}, DuelClip.OUT)
	c.key(0.61, {&"draw": FULL, &"chest": _v(-3 - 60.0 * low, -30, -2)}, DuelClip.SMOOTH)
	_let_go(c, 0.62, -88.0)
	_after_the_shot(c, 0.62, aim, cant, low)
	var back: float = 0.62 + maxf(flight, 0.10) + 0.14
	c.key(back, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(back, {&"hand_l": _at(-68.0, 0.52, -0.30, 0.76)}, DuelClip.SMOOTH)
	_home(c, back)
	c.at(&"contact", 0.62 + flight).at(&"free", 0.62 + flight + 0.50)
	return c


## Looks after the arrow: the bow arm stays up for a moment, the weight comes forward, then the bow drops.
static func _after_the_shot(c: DuelClip, t: float, aim: Vector2, cant: float, low: float) -> void:
	c.key(t + 0.05, {&"hips": _v(0, -0.055 + low, 0.06), &"chest": _v(2 - 60.0 * low, -34, -4), &"weapon": _sight(aim + Vector2(0.0, 0.02), cant), &"hand_l": _at(-90.0, -0.30, 0.12, 1.0)}, DuelClip.OUT_HARD)
	c.key(t + 0.20, {&"hand_l": _at(-84.0, 0.12, 0.04, 1.01), &"weapon": _aim(-cant, 0.99, 0.06, 0, -0.50, 0.86), &"hips": _v(0, -0.05 + low, 0.065), &"head": _v(2, 40, 0)}, DuelClip.SMOOTH)


static func _home(c: DuelClip, t: float) -> void:
	c.step(&"foot_l", t, t + 0.18, null, 0.05)
	c.key(t + 0.18, {&"foot_l_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.26, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"head": null}, DuelClip.SMOOTH)
	c.key(t + 0.32, {&"hips": null, &"hips_rot": null, &"chest": null, &"stretch": null}, DuelClip.SMOOTH)


## With the bow on its side even a small sideways correction tilts the limbs along the arrow.
## Keep the limb axis perpendicular to the shaft as the fitter closes in on the mark.
static func _full_draw(aim: Vector2, cant: float) -> Quaternion:
	return DuelPose.aim(_v(-cant, 1, cant * aim.x - aim.y), _v(aim.x, aim.y, 1))


## A longbow comes down onto the mark. A hunter draws across the knees and sights under the upper limb.
## Keep the choice on the fighter: the aim solver may ask for the same performance five times.
static func critical(style: String, flight: float, aim: Vector2, model: String, lethal: bool) -> DuelClip:
	var ready: bool = carries_arrow(style)
	var low: bool = ready or model in ["faye", "goblin_raider", "goblin_archer"]
	var t: float = 0.72 if ready else 0.84
	var hit: float = t + flight
	var cant: float = 1.85 if low else 0.08
	var c: DuelClip = DuelClip.new()
	c.at(&"gather", 0.0).at(&"land", t - 0.35).at(&"contact", hit)
	c.face(&"effort").face(&"normal", hit + 0.25)
	if not ready:
		c.key(0.065, {&"hand_r": _v(-0.76, -0.28, 0.24)})
		c.key(0.165, {&"hand_r": _v(-0.88, 0.43, 0.29), &"two_hand": 0.0})
		c.at(&"take", 0.165)
		c.key(0.28, {&"hand_r": _v(-0.48, 0.34, 0.95), &"two_hand": 0.18})
		c.key(0.45, {&"hand_r": _v(0.12, 0.22, 0.86), &"two_hand": 1.0})
	c.key(0.15, {&"hips": _v(0, -0.085, -0.068), &"hips_rot": _v(4, -40, 0), &"chest": _v(-6, -18, 5), &"head": _v(0, 22, 0)})
	c.key(0.17, {&"hand_l": _at(-58, -0.27, -0.46, 0.77), &"weapon": _sight(Vector2(0, -0.52), 0.8), &"draw": 0.04})
	c.step(&"foot_l", t - 0.55, t - 0.35, _v(0.04, 0, 0.31 if low else 0.25), 0.095)
	if low:
		c.key(t - 0.36, {&"hips": _v(0, -0.215, 0.063), &"hips_rot": _v(11, -56, 0), &"chest": _v(15, -22, -6), &"head": _v(-11, 38, 0)})
		c.key(t - 0.36, {&"hand_l": _at(-78, -0.41, -0.29, 0.83), &"weapon": _sight(aim * 0.5 + Vector2(0, -0.2), 2.6), &"draw": 0.10})
	else:
		c.key(0.35, {&"hips": _v(0, -0.02, -0.04), &"hips_rot": _v(-3, -51, 0), &"chest": _v(-12, -22, 6), &"head": _v(8, 34, 0)})
		c.key(0.36, {&"hand_l": _at(-73, -0.47, 0.35, 0.86), &"weapon": _sight(aim * 0.5 + Vector2(0, 0.46), 0.24), &"draw": 0.07})
	# Settle on the front heel. Leave the last inch to the back and elbow.
	var depth: float = -0.185 if low else -0.065
	c.key(t - 0.25, {&"hips": _v(0, depth, 0.05), &"hips_rot": _v(3, -58, 0), &"chest": _v(7 if low else -3, -28, -3), &"head": _v(-3 if low else 3, 44, 0)}, DuelClip.OUT)
	c.key(t - 0.24, {&"hand_l": _at(-86, -0.46, 0.09, 0.91), &"weapon": _full_draw(aim, cant), &"draw": FULL * 0.90}, DuelClip.OUT)
	c.key(t - 0.13, {&"draw": &"stay", &"chest": &"stay"}, DuelClip.HOLD)
	c.key(t - 0.035, {&"hips": _v(0, depth - 0.012, 0.033), &"chest": _v(5 if low else -5, -32, -3), &"draw": FULL * 1.04})
	c.at(&"release", t)
	c.key(t, {&"two_hand": 1.0, &"draw": &"stay", &"hand_l": &"stay", &"weapon": &"stay", &"chest": &"stay", &"hand_r": _v(0.30, 0.06 if low else 0.24, 0.52)})
	c.key(t + 0.001, {&"two_hand": 0.0}, DuelClip.HOLD)
	c.key(t + 0.022, {&"draw": -0.022}, DuelClip.LINEAR)
	c.key(t + 0.05, {&"draw": 0.016})
	c.key(t + 0.08, {&"draw": -0.009})
	c.key(t + 0.11, {&"draw": 0.0})
	c.key(t + 0.136, {&"hand_r": _v(-0.72, 0.25, 0.51)})
	c.key(t + 0.065, {&"hips": _v(0, depth, 0.077), &"hand_l": _at(-92, -0.47, 0.16, 0.94), &"chest": _v(10 if low else 1, -35, -5), &"weapon": _full_draw(aim + Vector2(0, 0.06), cant)}, DuelClip.OUT)
	c.key(hit + 0.20, {&"hand_r": _v(-0.87, 0.21, 0.38), &"hand_l": &"stay", &"weapon": &"stay", &"hips": &"stay", &"chest": &"stay", &"head": &"stay", &"hips_rot": &"stay"})
	# On a kill stand up into the split, string hand trailing. Otherwise fold the bow under the next arrow.
	var back: float = minf(hit + 0.54, 1.58 if ready else 1.62) if lethal else hit + 0.46
	if lethal:
		c.key(back, {&"hips": _v(0, -0.045, 0.015), &"chest": _v(-9, -25, 4), &"head": _v(8, 36, 0), &"hand_r": _v(-0.96, 0.16, -0.16), &"hand_l": _at(-83, -0.44, 0.31, 0.91), &"weapon": _sight(Vector2(0, 0.32), 0.24)})
		c.key(back + 0.34, {&"hand_r": &"stay", &"hand_l": &"stay", &"weapon": &"stay", &"chest": &"stay", &"head": &"stay"}, DuelClip.HOLD)
		back += 0.30
	else:
		# Keep both arms apart until the view has room for the bow again.
		c.key(back, {&"hand_r": &"stay", &"hips": &"stay"}, DuelClip.HOLD)
		c.key(back + 0.08, {&"hand_l": &"stay", &"weapon": &"stay", &"chest": &"stay", &"head": &"stay"}, DuelClip.HOLD)
	if ready:
		c.step(&"foot_l", back, back + 0.18, null)
		c.key(back + 0.12, {&"hand_r": _v(-0.88, 0.43, 0.29), &"two_hand": 0.0})
		c.at(&"take", back + 0.12)
		c.key(back + 0.23, {&"hand_r": _v(-0.52, 0.01, 0.78), &"two_hand": 0.1})
		c.key(back + 0.30, {&"hand_l": _at(-64, -0.26, -0.33, 0.86), &"weapon": _sight(Vector2(0, -0.26), 1.1)})
		c.key(back + 0.40, {&"two_hand": 1.0, &"draw": null, &"hand_r": null, &"hand_l": null, &"weapon": null, &"hips": null, &"hips_rot": null, &"chest": null, &"head": null})
	elif lethal:
		c.step(&"foot_l", back, back + 0.20, null)
		c.key(back + 0.08, {&"hand_r": &"stay"}, DuelClip.HOLD)
		c.key(back + 0.38, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"head": null, &"hips": null, &"hips_rot": null, &"chest": null})
	else:
		_home(c, back)
	return c.at(&"free", back + 0.08 if lethal else back + (0.42 if ready else 0.32))


## Up from the knees and gone, before anybody has seen it; then the next arrow.
static func _snap(flight: float, aim: Vector2, other: bool) -> DuelClip:
	# On the second shot the bow tips the other way, clear of the forward knee.
	var cant: float = -0.45 if other else 0.22
	var step: float = -0.06 if other else 0.10
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.60)
	c.key(0.09, {&"hips": _v(0, -0.125, -0.05), &"hips_rot": _v(8, -48, 0), &"chest": _v(12, -20, 0), &"stretch": 0.95}, DuelClip.OUT)
	c.key(0.10, {&"hand_l": _at(-68.0, -0.46, -0.04, 1.05), &"draw": 0.06, &"weapon": _aim(-0.30 - cant * 0.4, 0.90, -0.12, 0, 0.12, 1)}, DuelClip.SMOOTH)
	c.key(0.20, {&"hips": _v(0, -0.080, 0.02), &"hips_rot": _v(4, -58, 0), &"chest": _v(4, -28, 0), &"head": _v(0, 44, 0), &"stretch": 1.03}, DuelClip.SMOOTH)
	c.key(0.24, {&"hand_l": _at(-86.0, -0.61, 0.08, 0.98), &"weapon": _sight(aim, cant), &"draw": FULL * 0.92}, DuelClip.OUT)
	c.step(&"foot_l", 0.10, 0.23, _v(0.04, 0.0, 0.16 + step), 0.05)
	c.key(0.31, {&"draw": FULL * 0.96, &"chest": _v(3, -30, -2)}, DuelClip.SMOOTH)
	_let_go(c, 0.32, -88.0)
	c.key(0.37, {&"hips": _v(0, -0.100, 0.060), &"hips_rot": _v(12, -50, 0), &"chest": _v(12, -30, -4), &"weapon": _sight(aim + Vector2(0.0, 0.02), cant), &"hand_l": _at(-84.0, -0.46, 0.10, 1.0), &"stretch": 1.0}, DuelClip.OUT_HARD)
	# The rear boot is pulled along by the shot and lands on its toes.
	c.step(&"foot_r", 0.33, 0.46, _v(-0.05, 0.0, -0.09), 0.05)
	c.key(0.34, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.44, {&"foot_r_rot": _v(26, -38, 0)}, DuelClip.SMOOTH)
	c.key(0.50, {&"hand_l": _at(-76.0, 0.18, -0.04, 0.99), &"weapon": _aim(-0.35, 0.92, 0.08, 0, -0.08, 0.92), &"hips": _v(0, -0.100, 0.055)}, DuelClip.SMOOTH)
	var back: float = 0.32 + maxf(flight, 0.12) + 0.12
	c.step(&"foot_r", back, back + 0.15, null, 0.06)
	c.key(back + 0.02, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(back + 0.13, {&"foot_r_rot": null}, DuelClip.SMOOTH)
	c.step(&"foot_l", back + 0.11, back + 0.25, null, 0.05)
	_next_arrow(c, back + 0.14, back + 0.42)
	c.at(&"contact", 0.32 + flight).at(&"free", 0.32 + flight + 0.50)
	return c


## The next arrow goes on the string while the body sinks back into the guard.
static func _next_arrow(c: DuelClip, t: float, end: float) -> void:
	_reach_back(c, t, -60.0, end - 0.06)
	c.key(end, {&"hand_l": null, &"weapon": null, &"draw": null}, DuelClip.SMOOTH)
	c.key(end + 0.04, {&"hand_r": null, &"hips": null, &"hips_rot": null, &"chest": null, &"head": null, &"stretch": null}, DuelClip.SMOOTH)


## Let the free hand settle before the salute instead of reaching for another arrow.
static func last_shot(c: DuelClip) -> void:
	var reach: float = c.time_of(&"take") - REACH
	c.moments.erase(&"take")
	for channel: StringName in [&"hand_r", &"two_hand", &"draw"]:
		var keys: Array = c.tracks[channel]
		while not keys.is_empty() and float(keys.back()[0]) >= reach - 0.0001:
			keys.pop_back()
	c.key(c.length, {&"hand_r": _v(-0.62, -0.60, 0.10)}, DuelClip.SMOOTH)


# ---------------------------------------------------------------------------
# On the receiving end. The bow is on the far side, so it is taken out of the way behind the body.
# ---------------------------------------------------------------------------

static func caught(_style: String) -> DuelClip:
	var c: DuelClip = DuelClips.caught(DuelStyles.SWORD).without(HANDS)
	c.key(0.16, {&"hand_l": _at(-4.0, 0.72, -0.44, 0.40), &"weapon": _aim(0.34, 0.86, 0.10, 0.2, -0.1, 1), &"hand_r": _at(-4.0, -0.86, -0.34, 0.32), &"two_hand": 0.0, &"draw": 0.0}, DuelClip.SMOOTH)
	return DuelClips.stand_still(c, DuelClips.caught_lead(DuelStyles.SWORD) + 0.05)


static func flinch(_style: String) -> DuelClip:
	var c: DuelClip = DuelClips.flinch(DuelStyles.SWORD).without(HANDS)
	c.key(0.09, {&"hand_l": _v(0.86, -0.36, -0.20), &"weapon": _aim(0.40, 0.80, -0.40, 0.4, 0.2, 0.9), &"hand_r": _v(-0.70, -0.50, -0.42), &"two_hand": 0.0, &"draw": 0.0}, DuelClip.OUT)
	c.key(0.26, {&"hand_l": _v(0.42, -0.56, 0.56), &"weapon": _aim(0.16, 0.80, 0.50, 0.0, -0.5, 0.8), &"hand_r": _v(-0.96, -0.38, 0.16)}, DuelClip.SMOOTH)
	c.key(0.52, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"two_hand": null, &"draw": null}, DuelClip.SMOOTH)
	return c


static func heavy_hit(_style: String) -> DuelClip:
	var c: DuelClip = DuelClips.heavy_hit(DuelStyles.SWORD).without(HANDS)
	c.key(0.10, {&"hand_l": _v(0.92, -0.10, -0.10), &"weapon": _aim(0.50, 0.66, -0.50, 0.5, 0.2, 0.8), &"hand_r": _v(-0.90, -0.24, -0.20), &"two_hand": 0.0, &"draw": 0.0}, DuelClip.OUT)
	c.key(0.36, {&"hand_l": _v(0.60, -0.50, 0.46), &"weapon": _aim(0.24, 0.90, 0.24, 0.0, -0.2, 1), &"hand_r": _v(-0.50, -0.70, 0.40)}, DuelClip.SMOOTH)
	c.key(0.92, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"two_hand": null, &"draw": null}, DuelClip.SMOOTH)
	return c


## The bow is held upright across the way with a stiff arm, and the limb above the fist takes the blow.
static func block(_style: String) -> DuelClip:
	var hit: float = DuelClips.BLOCK_LEAD
	var c: DuelClip = DuelClips.block(false, DuelStyles.SWORD).without(HANDS)
	c.key(hit - 0.02, {&"hand_l": _at(-4.0, -0.30, -0.30, 0.98), &"weapon": _aim(-0.14, 0.94, 0.30, 0.0, -0.3, 1), &"hand_r": _at(-4.0, -0.86, -0.30, 0.12), &"two_hand": 0.0, &"draw": 0.0}, DuelClip.OUT)
	c.key(hit + 0.05, {&"hand_l": _at(-4.0, -0.24, -0.26, 0.86), &"weapon": _aim(-0.20, 0.96, 0.08, 0.0, -0.08, 1)}, DuelClip.OUT)
	c.key(hit + 0.24, {&"hand_l": _v(0.20, -0.44, 0.70), &"weapon": _aim(0.0, 0.88, 0.40, 0.0, -0.4, 0.9)}, DuelClip.SMOOTH)
	c.key(hit + 0.46, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"two_hand": null, &"draw": null}, DuelClip.SMOOTH)
	return c


static func dodge(_style: String, more: float) -> DuelClip:
	var c: DuelClip = DuelClips.dodge(more, DuelStyles.SWORD).without(HANDS)
	c.key(0.15, {&"hand_l": _at(-58.0, 0.84, -0.34, 0.38), &"weapon": _aim(0.22, 0.88, 0.10, 0.2, -0.1, 0.9), &"hand_r": _at(-34.0, -0.94, -0.20, 0.06), &"two_hand": 0.0, &"draw": 0.0}, DuelClip.OUT)
	c.key(0.46, {&"hand_l": _at(-46.0, 0.80, -0.28, 0.60), &"weapon": _aim(0.06, 0.92, 0.20, 0.0, -0.2, 1), &"hand_r": _at(-34.0, -0.90, -0.40, 0.12)}, DuelClip.SMOOTH)
	c.key(0.74, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"two_hand": null, &"draw": null}, DuelClip.SMOOTH)
	return c


## The bow arm falls to the far side and back, and the bow lies flat beyond the head.
static func death(hard: bool, _style: String) -> DuelClip:
	var c: DuelClip = DuelClips.death(hard, DuelStyles.SWORD).without(HANDS)
	c.key(0.10, {&"hand_l": _v(0.94, -0.10, 0.0), &"weapon": _aim(0.08, 0.90, -0.30, 0.6, -0.2, 0.8), &"hand_r": _v(-0.90, 0.0, -0.10), &"two_hand": 0.0, &"draw": 0.0}, DuelClip.OUT)
	c.key(0.30, {&"hand_l": _v(0.96, -0.24, 0.10), &"weapon": _aim(0.08, 0.66, -0.66, 0.8, -0.2, 0.5), &"hand_r": _v(-0.88, -0.30, 0.10)}, DuelClip.SMOOTH)
	c.key(0.50, {&"hand_l": _v(1.0, -0.06, 0.0), &"weapon": _aim(0.34, 0.20, -0.92, 0.92, 0.05, 0.34), &"hand_r": _v(-0.94, -0.06, 0.0)}, DuelClip.SMOOTH)
	c.key(0.61, {&"hand_l": _v(0.90, 0.05, -0.58), &"weapon": _aim(0.30, 0.0, -0.95, 0.95, 0.0, 0.30), &"hand_r": _v(-0.98, 0.08, -0.30)}, DuelClip.IN)
	c.key(0.65, {&"weapon": _aim(0.29, 0.05, -0.95, 0.95, 0.08, 0.29)}, DuelClip.OUT)
	c.key(0.70, {&"weapon": _aim(0.29, 0.0, -0.95, 0.95, 0.0, 0.29)}, DuelClip.IN)
	return c


static func victory(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.victory(DuelStyles.SWORD).without(HANDS)
	if style == SHORTBOW:
		# The bow thrown up in one hand.
		c.key(0.10, {&"two_hand": 0.0, &"draw": 0.0}, DuelClip.SMOOTH)
		c.key(0.16, {&"hand_l": _v(0.88, 0.12, 0.62)}, DuelClip.SMOOTH)
		c.key(0.38, {&"hand_l": _v(0.64, 0.80, 0.60), &"weapon": _aim(0.0, 0.94, 0.34, 0.0, -0.34, 0.94), &"hand_r": _v(-0.62, -0.60, 0.10)}, DuelClip.OVERSHOOT)
	else:
		# Over the shoulder, the other fist on the hip.
		c.key(0.20, {&"hand_l": _v(0.88, 0.08, 0.56), &"weapon": _aim(-0.16, 0.80, 0.50, 0, -0.5, 0.8)}, DuelClip.OUT)
		c.key(0.40, {&"hand_l": _v(0.46, -0.24, 0.62), &"weapon": _aim(0.16, 0.70, -0.70, 0.1, 0.7, 0.7), &"hand_r": _v(-0.66, -0.66, 0.12)}, DuelClip.OVERSHOOT)
	return c
