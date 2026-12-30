class_name DuelThrowClips
extends RefCounted
## Throwing the weapon in the hand at somebody who stands too far away for a blow: a long one flies with its point
## first, any other turns over in the air. Whoever threw reaches behind the back and has the next one.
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
static func attack(style: String, crit: bool, flight: float, aim: Vector2) -> DuelClip:
	var pole: bool = DuelStyles.is_pole(style)
	var c: DuelClip = DuelClip.new()
	c.thrust = pole
	var t: float = RELEASE_CRITICAL if crit else RELEASE
	c.face(&"effort").face(&"normal", t + flight + 0.25)
	_arm(c, t, crit, pole, aim)
	if DuelStyles.is_mounted(style):
		_from_the_saddle(c, t, crit)
	else:
		_on_foot(c, t, crit)
	c.key(t + READY + 0.10, {&"hand_r": null, &"hand_l": null, &"shield": null, &"slide": null, &"two_hand": null, &"head": null}, DuelClip.SMOOTH)
	c.key(t + READY + 0.12, {&"weapon": null}, DuelClip.SMOOTH)
	c.key(t + READY + 0.22, {&"hips": null, &"hips_rot": null, &"chest": null, &"stretch": null}, DuelClip.SMOOTH)
	if crit:
		c.at(&"gather", 0.0)
	c.at(&"whirl", t - 0.10).at(&"release", t).at(&"take", t + TAKE)
	return c.at(&"contact", t + flight).at(&"free", maxf(t + flight + 0.50, t + READY + 0.10))


## Back over the shoulder, past the ear, and gone; then over the shoulder again.
static func _arm(c: DuelClip, t: float, crit: bool, pole: bool, aim: Vector2) -> void:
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
	if not pole and not crit:
		c.key(back * 0.7, {&"two_hand": 0.0, &"slide": 0.26}, DuelClip.SMOOTH)
		c.key(t - 0.09, {&"slide": &"stay"}, DuelClip.HOLD)
		c.key(t, {&"slide": 0.0}, DuelClip.SMOOTH)
	else:
		c.key(back * 0.7, {&"two_hand": 0.0, &"slide": 0.0}, DuelClip.SMOOTH)
	# The other arm points at the mark and is pulled back when the throw comes.
	c.key(back, {&"hand_l": _v(0.06, 0.02, 0.96), &"shield": DuelPose.face(_v(0.45, 0.05, 0.9))}, DuelClip.OUT)
	c.key(t - 0.06, {&"hand_l": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.06, {&"hand_l": _v(0.55, -0.45, 0.30), &"shield": DuelPose.face(_v(0.85, 0.05, 0.5))}, DuelClip.SMOOTH)
	c.key(t + 0.12, {&"hand_r": _v(0.10, -0.42, 0.84) if not crit else _v(0.18, -0.60, 0.72)}, DuelClip.OUT)
	c.key(t + 0.18, {&"hand_r": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.29, {&"hand_r": _v(-0.76, 0.18, 0.10)}, DuelClip.IN)
	# The new weapon comes up beside the head and leans away from it, a long one even more.
	var lean: float = -0.62 if pole else -0.30
	c.key(t + TAKE, {&"hand_r": _v(-0.74, 0.42, -0.46), &"weapon": _aim(lean, 0.85, -0.25, 0.0, 0.25, 0.85)}, DuelClip.OUT)
	c.key(t + TAKE + 0.16, {&"hand_r": _v(-0.80, 0.20, 0.16), &"weapon": _aim(lean, 0.90, 0.15, 0.0, -0.15, 0.90)}, DuelClip.SMOOTH)


## The weight goes back, then the front foot comes down and hips, chest and arm follow one after the other. The critical
## one is thrown with a leap.
static func _on_foot(c: DuelClip, t: float, crit: bool) -> void:
	var back: float = t - 0.20
	var deep: float = -0.13 if crit else -0.06
	c.key(back, {&"hips": _v(-0.01, deep, -0.07), &"hips_rot": _v(-2, -50, 0), &"stretch": 0.96 if crit else 1.0}, DuelClip.OUT)
	c.key(back + 0.02, {&"chest": _v(-8, -28, 4), &"head": _v(4, 40, 0)}, DuelClip.OUT)
	c.step(&"foot_l", back - 0.02, t - 0.05, _v(0.04, 0.0, 0.26), 0.17 if crit else 0.09, DuelClip.SMOOTH)
	c.key(back - 0.02, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(t - 0.05, {&"foot_l_rot": _v(0, 0, 0)}, DuelClip.SMOOTH)
	if crit:
		c.step(&"foot_r", back + 0.04, t + 0.03, _v(-0.05, 0.0, 0.0), 0.13, DuelClip.SMOOTH)
		c.key(t - 0.12, {&"hips": _v(0, 0.06, 0.05), &"stretch": 1.05}, DuelClip.SMOOTH)
		c.at(&"push", back).at(&"land", t - 0.05)
	c.key(back + 0.04, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(t, {&"foot_r_rot": _v(36, -30, 0)}, DuelClip.SMOOTH)
	c.key(t - 0.03, {&"hips_rot": _v(8, -2, 0)}, DuelClip.IN)
	c.key(t, {&"hips": _v(0, -0.06, 0.12), &"chest": _v(6, 10, -4), &"head": _v(0, -8, 0), &"stretch": 1.0}, DuelClip.IN)
	c.key(t + 0.12, {&"hips": _v(0, -0.09, 0.14), &"hips_rot": _v(14, 6, 0), &"chest": _v(18, 18, -4)}, DuelClip.OUT)
	c.key(t + 0.24, {&"hips": _v(0, -0.08, 0.13), &"chest": _v(12, 10, -2)}, DuelClip.SMOOTH)
	c.key(t + TAKE, {&"hips": _v(0, -0.045, 0.06), &"hips_rot": _v(2, -20, 0), &"chest": _v(-4, -10, 2)}, DuelClip.SMOOTH)
	c.step(&"foot_l", t + 0.44, t + 0.62, null, 0.05)
	c.key(t + 0.62, {&"foot_l_rot": null}, DuelClip.SMOOTH)
	if crit:
		c.step(&"foot_r", t + 0.62, t + 0.76, null, 0.05)
	c.key(t + 0.76, {&"foot_r_rot": null}, DuelClip.SMOOTH)


## Only the rider moves, rising in the stirrups.
static func _from_the_saddle(c: DuelClip, t: float, crit: bool) -> void:
	var back: float = t - 0.20
	var more: float = 1.5 if crit else 1.0
	c.key(back, {&"hips_rot": _v(-2, -12, 0), &"chest": _v(-8 * more, -26, 3), &"head": _v(4, 26, 0)}, DuelClip.OUT)
	c.key(t, {&"hips": _v(0, 0.02 * more, 0.02), &"hips_rot": _v(4, 0, 0), &"chest": _v(6, 10, -3), &"head": _v(0, -6, 0)}, DuelClip.IN)
	c.key(t + 0.12, {&"hips": _v(0, 0.01, 0.02), &"chest": _v(14 * more, 14, -3)}, DuelClip.OUT)
	c.key(t + TAKE, {&"hips": _v(0, 0, 0), &"hips_rot": _v(0, -6, 0), &"chest": _v(-3, -10, 2)}, DuelClip.SMOOTH)
