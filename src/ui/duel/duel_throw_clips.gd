class_name DuelThrowClips
extends RefCounted
## Throwing the weapon in the hand at somebody who stands too far away for a blow: a long one flies with its point
## first, any other turns over in the air. On a critical the next clip arms the thrower again.
##
## Moments besides the usual ones, as in DuelBowClips: "release", "contact" (`flight` seconds later) and "take" (a
## weapon is in the hand again). Riders throw from the saddle, and the animal stands or hovers meanwhile.

const RELEASE: float = 0.46
const RELEASE_CRITICAL: float = 0.74
## From the release until the hand is behind the back, and until the new weapon is up.
const TAKE: float = 0.40
const READY: float = 0.78


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _aim(x: float, y: float, z: float, ex: float, ey: float, ez: float) -> Quaternion:
	return DuelPose.aim(_v(x, y, z), _v(ex, ey, ez))


## A long weapon along the line of flight, its edge up.
static func _level(aim: Vector2) -> Quaternion:
	return DuelPose.aim(_v(aim.x, aim.y, 1.0).normalized(), Vector3.UP)


## `aim`: slope of the line to the left and up for a long weapon.
static func attack(style: String, crit: bool, flight: float, aim: Vector2, lethal: bool = false) -> DuelClip:
	var pole: bool = DuelStyles.is_pole(style)
	var c: DuelClip = DuelClip.new()
	c.thrust = pole
	if crit:
		return _cast(c, style, flight, aim, lethal)
	var t: float = RELEASE
	c.face(&"effort").face(&"normal", t + flight + 0.25)
	_arm(c, t, pole, aim)
	if DuelStyles.is_mounted(style):
		_from_the_saddle(c, t)
	else:
		_on_foot(c, t)
	c.key(t + READY + 0.10, {&"hand_r": null, &"hand_l": null, &"shield": null, &"slide": null, &"two_hand": null, &"head": null}, DuelClip.SMOOTH)
	c.key(t + READY + 0.12, {&"weapon": null}, DuelClip.SMOOTH)
	c.key(t + READY + 0.22, {&"hips": null, &"hips_rot": null, &"chest": null, &"stretch": null}, DuelClip.SMOOTH)
	c.at(&"whirl", t - 0.10).at(&"release", t).at(&"take", t + TAKE)
	return c.at(&"contact", t + flight).at(&"free", maxf(t + flight + 0.50, t + READY + 0.10))


## The axe hangs behind the shoulder until the heel bites. The javelin slides straight back beside
## the cheek, its point already on the mark. The horse gathers under the rider before the cast.
static func _cast(c: DuelClip, style: String, flight: float, aim: Vector2, lethal: bool) -> DuelClip:
	var mounted: bool = DuelStyles.is_mounted(style)
	var pole: bool = c.thrust
	var t: float = RELEASE_CRITICAL if pole else 0.79
	var hit: float = t + flight
	# A long flight already spends part of the hold, particularly from the saddle.
	var back: float = hit + 0.32 if lethal else hit + 0.12
	c.at(&"gather", 0.0).at(&"whirl", t - 0.11).at(&"release", t).at(&"contact", hit)
	c.face(&"effort").face(&"normal", hit + 0.25)
	if mounted:
		# Lift the butt forward of the beating wing before bringing the point level.
		c.key(0.055, {&"hand_r": _v(-0.94, 0.10, 0.48), &"slide": 0.22}, DuelClip.OUT)
	c.key(0.16, {&"two_hand": 0.0, &"slide": 0.0, &"hand_r": _v(-0.82, 0.32, 0.29), &"weapon": _level(aim + Vector2(-0.16, 0.48)) if pole else _aim(-0.32, 0.92, 0.22, 0, -0.2, 1)})
	var wind: Vector3 = _v(-0.77, 0.52, -0.47) if mounted else _v(-1.0, 0.36, -0.32)
	var horse: bool = mounted and style != DuelStyles.WYVERN
	if pole and style != DuelStyles.WYVERN:
		wind = _v(-0.38, 1.02, 0.04)
	if horse:
		c.key(0.33, {&"ride": _v(0, -0.028, -0.064), &"ride_rot": _v(-4, 8, 0), &"neck": _v(9, 4, 0), &"loin": 8.0, &"hips": _v(0, 0.01, -0.03)})
		c.key(t - 0.18, {&"ride": &"stay", &"ride_rot": &"stay", &"neck": &"stay", &"hips": &"stay"}, DuelClip.HOLD)
		c.key(t + 0.03, {&"ride": _v(0, -0.045, 0.04), &"ride_rot": _v(6, 6, 0), &"neck": _v(16, 6, 0), &"poll": _v(-8, 0, 0), &"loin": -3.0}, DuelClip.OUT)
		c.key(t + 0.43, {&"ride": null, &"ride_rot": null, &"neck": null, &"poll": null, &"loin": null})
	var over: Quaternion = _level(aim + Vector2(0, 0.07) if style == DuelStyles.WYVERN else Vector2(-0.04, 0.43)) if pole else _aim(-0.08, 0.48, -0.87, 0, 0.87, 0.48)
	c.key(0.25, {&"hand_r": _v(-0.97, 0.46, -0.21) if pole else _v(-0.97, 0.14, -0.28)})
	c.key(0.36, {&"weapon": over, &"hand_r": wind if pole else _v(-0.96, 0.29, -0.36), &"hand_l": _v(0.32, -0.21, 0.86) if pole else _v(0.25, 0.04, 0.93), &"shield": DuelPose.face(_v(0.45, 0.05, 0.9))}, DuelClip.OUT)
	c.key(0.32, {&"hips_rot": _v(-3, -25 if horse else (-14 if mounted else (-28 if pole else -16)), 0), &"chest": _v(-16, -27, 5) if horse else _v(-10 if pole else -14, -19 if pole else -12, 4), &"head": _v(6, 24 if style == DuelStyles.WYVERN else (38 if pole else 2), 0)}, DuelClip.OUT)
	if not mounted:
		c.key(0.32, {&"hips": _v(0, -0.115, -0.081), &"stretch": 0.96}, DuelClip.OUT)
		c.key(t - 0.21, {&"hips": _v(0, -0.13, -0.09)})
		if not pole:
			c.step(&"foot_l", 0.04, 0.24, _v(0.01, 0, 0.29), 0.078)
		c.step(&"foot_l", t - 0.22, t - 0.065, _v(0.04, 0, 0.30), 0.105)
		c.key(t - 0.22, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
		c.key(t - 0.065, {&"foot_l_rot": _v(0, 0, 0)})
		c.at(&"land", t - 0.065)
		c.key(t - 0.07, {&"hips": _v(0, -0.05, 0.035), &"stretch": 1.03})
		# Keep the rear boot planted as the weight passes to the leading leg.
		if lethal:
			back = minf(back, 1.51)
		c.step(&"foot_l", back + 0.16, back + 0.36, null, 0.065)
		c.key(back + 0.36, {&"foot_l_rot": null, &"foot_r_rot": null})
	# First the hips, then the shoulders. Leave the arm behind for the last six frames.
	c.key(t - 0.19, {&"hips_rot": &"stay", &"chest": &"stay", &"head": &"stay"}, DuelClip.HOLD)
	c.key(t - 0.174, {&"weapon": &"stay", &"hand_r": &"stay", &"hand_l": &"stay"}, DuelClip.HOLD)
	c.key(t - 0.04, {&"hips_rot": _v(5, -6, 0)}, DuelClip.IN)
	c.key(t - 0.083, {&"hand_r": _v(-0.98, 0.56, -0.10)}, DuelClip.LINEAR)
	c.key(t, {&"hips": _v(0, 0.055, 0.06) if horse else _v(0, 0.028, 0.02) if mounted else _v(0, -0.074, 0.105), &"chest": _v(6, 10, -4), &"head": _v(0, -8, 0), &"stretch": 1.0}, DuelClip.IN)
	c.key(t, {&"hand_r": _v(-0.69, 0.51, 0.66) if pole else _v(-0.6, 0.69, 0.60), &"weapon": _level(aim) if pole else _aim(-0.08, 0.90, 0.43, 0, -0.43, 0.9)}, DuelClip.LINEAR)
	c.key(t + 0.06, {&"hand_l": _v(0.55, -0.45, 0.22), &"shield": DuelPose.face(_v(0.85, 0.05, 0.5))})
	c.key(t + 0.145, {&"hips": _v(0, 0.012, 0.04) if horse else Vector3.ZERO if mounted else _v(0, -0.12, 0.13), &"hips_rot": _v(8, 6, 0), &"chest": _v(24 if horse else (15 if pole else 25), 17, -6), &"hand_r": _v(-0.16, -0.16, 0.96) if pole else _v(-0.16, -0.63, 0.81)}, DuelClip.SMOOTH)
	c.key(back, {&"hand_r": &"stay", &"chest": &"stay", &"hips": &"stay", &"hips_rot": &"stay"}, DuelClip.HOLD)
	c.key(t, {&"slide": 0.0, &"two_hand": 0.0}, DuelClip.HOLD)
	# Finish with the throwing hand empty, the fingers still pointing down the line.
	if lethal:
		c.key(back + 0.16, {&"chest": _v(6, 12, -4), &"hips_rot": _v(3, 5, 0), &"hand_r": _v(-0.35, -0.36 if pole else -0.72, 0.81), &"hips": Vector3.ZERO if mounted else _v(0, -0.055, 0.02)})
		if pole and not mounted:
			c.key(back + 0.36, {&"chest": _v(-9, 35, -7), &"hand_r": _v(0.61, 0.17, 0.73), &"hand_l": _v(0.83, -0.41, -0.18)})
		c.key(back + 0.68, {&"chest": &"stay", &"hand_r": &"stay", &"hips": &"stay"}, DuelClip.HOLD)
		c.key(back + 0.93, {&"hand_r": null, &"hand_l": null, &"shield": null, &"slide": null, &"two_hand": null, &"head": null, &"weapon": null, &"hips": null, &"hips_rot": null, &"chest": null, &"stretch": null})
		return c.at(&"free", minf(back + 0.55, 2.0))
	# The next clip equips the spare after the spent weapon leaves the stage.
	c.key(back + 0.28, {&"hand_r": _v(-0.47, -0.44, 0.68), &"chest": _v(4, 12, -3), &"hips_rot": _v(1, 4, 0)})
	c.key(back + 0.56, {&"hand_r": null, &"hand_l": null, &"shield": null, &"slide": null, &"two_hand": null, &"head": null, &"weapon": null, &"hips": null, &"hips_rot": null, &"chest": null, &"stretch": null})
	return c.at(&"free", back + 0.55)


## Back over the shoulder, past the ear, and gone; then over the shoulder again.
static func _arm(c: DuelClip, t: float, pole: bool, aim: Vector2) -> void:
	var back: float = t - 0.20
	if pole:
		c.key(back * 0.55, {&"hand_r": _v(-0.86, 0.26, 0.10), &"weapon": _level(aim + Vector2(0.0, 0.25))}, DuelClip.SMOOTH)
		c.key(back, {&"hand_r": _v(-0.92, 0.40, -0.50), &"weapon": _level(aim + Vector2(0.0, 0.10))}, DuelClip.OUT)
		c.key(t - 0.09, {&"hand_r": _v(-0.92, 0.44, -0.48), &"weapon": _level(aim + Vector2(0.0, 0.03))}, DuelClip.SMOOTH)
		c.key(t, {&"hand_r": _v(-0.52, 0.50, 0.78), &"weapon": _level(aim)}, DuelClip.IN)
	else:
		c.key(back * 0.55, {&"hand_r": _v(-0.72, 0.30, 0.42), &"weapon": _aim(-0.25, 0.96, 0.10, 0.0, -0.1, 1.0)}, DuelClip.SMOOTH)
		c.key(back, {&"hand_r": _v(-0.66, 0.78, -0.40), &"weapon": _aim(-0.10, 0.45, -0.89, 0.0, 0.89, 0.45)}, DuelClip.OUT)
		c.key(t - 0.09, {&"hand_r": _v(-0.64, 0.82, -0.40), &"weapon": _aim(-0.08, 0.36, -0.93, 0.0, 0.93, 0.36)}, DuelClip.SMOOTH)
		c.key(t, {&"hand_r": _v(-0.34, 0.68, 0.72), &"weapon": _aim(-0.04, 0.90, 0.43, 0.0, -0.43, 0.90)}, DuelClip.IN)
	# Take the axe near the butt so the handle goes past the ribs on the way up.
	if not pole:
		c.key(back * 0.7, {&"two_hand": 0.0, &"slide": 0.26}, DuelClip.SMOOTH)
		c.key(t - 0.09, {&"slide": &"stay"}, DuelClip.HOLD)
		c.key(t, {&"slide": 0.0}, DuelClip.SMOOTH)
	else:
		c.key(back * 0.7, {&"two_hand": 0.0, &"slide": 0.0}, DuelClip.SMOOTH)
	# The other arm points at the mark and is pulled back when the throw comes.
	c.key(back, {&"hand_l": _v(0.06, 0.02, 0.96), &"shield": DuelPose.face(_v(0.45, 0.05, 0.9))}, DuelClip.OUT)
	c.key(t - 0.06, {&"hand_l": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.06, {&"hand_l": _v(0.55, -0.45, 0.30), &"shield": DuelPose.face(_v(0.85, 0.05, 0.5))}, DuelClip.SMOOTH)
	c.key(t + 0.12, {&"hand_r": _v(0.10, -0.42, 0.84)}, DuelClip.OUT)
	c.key(t + 0.18, {&"hand_r": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.29, {&"hand_r": _v(-0.76, 0.18, 0.10)}, DuelClip.IN)
	# The new weapon comes up beside the head and leans away from it, a long one even more.
	var lean: float = -0.62 if pole else -0.30
	c.key(t + TAKE, {&"hand_r": _v(-0.74, 0.42, -0.46), &"weapon": _aim(lean, 0.85, -0.25, 0.0, 0.25, 0.85)}, DuelClip.OUT)
	c.key(t + TAKE + 0.16, {&"hand_r": _v(-0.80, 0.20, 0.16), &"weapon": _aim(lean, 0.90, 0.15, 0.0, -0.15, 0.90)}, DuelClip.SMOOTH)


## The weight goes back, then the front foot comes down and hips, chest and arm follow one after the other.
static func _on_foot(c: DuelClip, t: float) -> void:
	var back: float = t - 0.20
	var deep: float = -0.06
	c.key(back, {&"hips": _v(-0.01, deep, -0.07), &"hips_rot": _v(-2, -50, 0), &"stretch": 1.0}, DuelClip.OUT)
	c.key(back + 0.02, {&"chest": _v(-8, -28, 4), &"head": _v(4, 40, 0)}, DuelClip.OUT)
	c.step(&"foot_l", back - 0.02, t - 0.05, _v(0.04, 0.0, 0.26), 0.09, DuelClip.SMOOTH)
	c.key(back - 0.02, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(t - 0.05, {&"foot_l_rot": _v(0, 0, 0)}, DuelClip.SMOOTH)
	c.key(back + 0.04, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(t, {&"foot_r_rot": _v(36, -30, 0)}, DuelClip.SMOOTH)
	c.key(t - 0.03, {&"hips_rot": _v(8, -2, 0)}, DuelClip.IN)
	c.key(t, {&"hips": _v(0, -0.06, 0.12), &"chest": _v(6, 10, -4), &"head": _v(0, -8, 0), &"stretch": 1.0}, DuelClip.IN)
	c.key(t + 0.12, {&"hips": _v(0, -0.09, 0.14), &"hips_rot": _v(14, 6, 0), &"chest": _v(18, 18, -4)}, DuelClip.OUT)
	c.key(t + 0.24, {&"hips": _v(0, -0.08, 0.13), &"chest": _v(12, 10, -2)}, DuelClip.SMOOTH)
	c.key(t + TAKE, {&"hips": _v(0, -0.045, 0.06), &"hips_rot": _v(2, -20, 0), &"chest": _v(-4, -10, 2)}, DuelClip.SMOOTH)
	c.step(&"foot_l", t + 0.44, t + 0.62, null, 0.05)
	c.key(t + 0.62, {&"foot_l_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.76, {&"foot_r_rot": null}, DuelClip.SMOOTH)


## Only the rider moves, rising in the stirrups.
static func _from_the_saddle(c: DuelClip, t: float) -> void:
	var back: float = t - 0.20
	c.key(back, {&"hips_rot": _v(-2, -12, 0), &"chest": _v(-8, -26, 3), &"head": _v(4, 26, 0)}, DuelClip.OUT)
	c.key(t, {&"hips": _v(0, 0.02, 0.02), &"hips_rot": _v(4, 0, 0), &"chest": _v(6, 10, -3), &"head": _v(0, -6, 0)}, DuelClip.IN)
	c.key(t + 0.12, {&"hips": _v(0, 0.01, 0.02), &"chest": _v(14, 14, -3)}, DuelClip.OUT)
	c.key(t + TAKE, {&"hips": _v(0, 0, 0), &"hips_rot": _v(0, -6, 0), &"chest": _v(-3, -10, 2)}, DuelClip.SMOOTH)
