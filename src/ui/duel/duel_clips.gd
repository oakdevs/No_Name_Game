class_name DuelClips
extends RefCounted
## All duel performances. See DuelPose for the space and units, DuelClip for how keys work.
##
## Attacks take `a`, the distance the body must travel so that the blade meets the target; DuelActor works
## it out from the contact pose, so the same clip fits every pair of fighters.
## Moments: "push" (feet leave), "land", "swing" (whoosh), "contact", "free" (the next blow may start), "lift" (a
## weapon that swung into the ground is pulled out; DuelActor adds "bite" where it went in), "seat" and "fall".

const SWORD: String = DuelStyles.SWORD
const AXE: String = DuelStyles.AXE
const GREATAXE: String = DuelStyles.GREATAXE


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _aim(x: float, y: float, z: float, ex: float, ey: float, ez: float) -> Quaternion:
	return DuelPose.aim(Vector3(x, y, z), Vector3(ex, ey, ez))


## Carried against the right shoulder with the head up, by a body turned `yaw` degrees to the left.
static func _shouldered(yaw: float) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(yaw)) * _aim(-0.38, 0.88, -0.22, 0.0, 0.25, 1.0)


# ---------------------------------------------------------------------------
# Guard stances
# ---------------------------------------------------------------------------

## The living guard pose at `time`: breathing, a slow shift of weight, and a weapon that never quite rests.
static func guard(style: String, time: float, p: DuelPose) -> void:
	if style == DuelStyles.CROSSBOW:
		DuelCrossbowClips.guard(time, p)
		return
	if style == DuelStyles.WYVERN:
		DuelWingClips.guard(style, time, p)
		return
	if DuelStyles.is_mounted(style):
		DuelMountClips.guard(style, time, p)
		return
	if DuelStyles.is_pole(style):
		DuelPoleClips.guard(style, time, p)
		return
	if DuelStyles.is_bow(style):
		DuelBowClips.guard(style, time, p)
		return
	if DuelStyles.is_magic(style):
		DuelMagicClips.guard(style, time, p)
		return
	p.draw = 0.0
	var breath: float = sin(time * 2.6)
	var late: float = sin(time * 2.6 - 0.7)
	var sway: float = sin(time * 1.15 + 0.6)
	p.gaze = 0.6
	p.stretch = 1.0 + 0.008 * breath
	p.slide = 0.0
	p.two_hand = 0.0
	p.apart = -0.15
	match style:
		GREATAXE, AXE:
			p.foot_l = _v(0.03, 0.0, 0.11)
			p.foot_r = _v(-0.05, 0.0, -0.11)
			p.foot_l_rot = _v(0.0, 6.0, 0.0)
			p.foot_r_rot = _v(0.0, -40.0, 0.0)
			p.hips = _v(-0.012 + 0.014 * sway, -0.035 + 0.006 * breath, 0.004 * sway)
			p.hips_rot = _v(6.0, -24.0, 1.5 * sway)
			p.chest = _v(7.0 + 1.8 * breath, -6.0, -1.5 * sway)
			p.head = _v(6.0 - 1.2 * late, -14.0, 0.0)
			if style == GREATAXE:
				p.two_hand = 1.0
				p.slide = 0.20
				p.hand_r = _v(-0.29, -0.04 + 0.03 * late, 0.55)
				p.hand_l = _v(-0.2, -0.6, 0.7)
				p.weapon = _aim(-0.22, 0.70, -0.68 + 0.05 * late, 0.1, 0.68, 0.7)
			else:
				p.hand_r = _v(-0.58, -0.16 + 0.03 * late, 0.68)
				p.weapon = _aim(-0.30, 0.90, 0.05 + 0.05 * late, 0.0, -0.1, 1.0)
				p.hand_l = _v(0.05, -0.38 + 0.02 * late, 0.80)
				p.shield = DuelPose.face(_v(0.18, 0.05, 1.0))
		_:
			p.foot_l = _v(0.01, 0.0, 0.10)
			p.foot_r = _v(-0.03, 0.0, -0.12)
			p.foot_l_rot = _v(0.0, 6.0, 0.0)
			p.foot_r_rot = _v(0.0, -42.0, 0.0)
			p.hips = _v(0.008 * sway, -0.028 + 0.005 * breath, 0.006 * sway)
			p.hips_rot = _v(4.0, -24.0, 0.8 * sway)
			p.chest = _v(5.0 + 1.5 * breath, -6.0, -0.8 * sway)
			p.head = _v(2.0 - 1.0 * late, -16.0, 0.0)
			p.hand_r = _v(-0.42, -0.70 + 0.03 * late, 0.50)
			p.weapon = _aim(-0.10, 0.44 + 0.03 * late, 0.88, 0.0, -0.88, 0.44)
			p.hand_l = _v(-0.02, -0.34 + 0.025 * late, 0.84)
			p.shield = DuelPose.face(_v(0.16, 0.06 + 0.02 * breath, 1.0))


# ---------------------------------------------------------------------------
# Attacks
# ---------------------------------------------------------------------------

## `rise`: how much steeper a long weapon has to point to meet this opponent.
## `other`: the second ordinary attack of the style, for whoever strikes again.
static func attack(style: String, crit: bool, a: float, rise: float = 0.0, other: bool = false) -> DuelClip:
	if style == DuelStyles.WYVERN:
		return DuelWingClips.attack(style, crit, a, rise)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.attack(style, crit, a, rise)
	var c: DuelClip = null
	if DuelStyles.is_pole(style):
		c = DuelPoleClips.attack(style, crit, a, rise, other)
	elif DuelStyles.is_far(style):
		c = shot(style, crit, 0.2, Vector2(0.0, rise), other, false)
	elif style == GREATAXE or style == AXE:
		c = _axe_crit(style, a) if crit else (_axe_rise(style, a) if other else _axe_chop(style, a))
	else:
		c = _sword_crit(a) if crit else (_sword_lunge(a) if other else _sword_slash(a))
	c.catches_up = true
	return c


## The weapon itself flies, see DuelThrowClips. `flight` and `aim` as in shot().
static func throw(style: String, crit: bool, flight: float, aim: Vector2) -> DuelClip:
	return DuelThrowClips.attack(style, crit, flight, aim)


## A shot that arrives `flight` seconds after it has left, at a slope of `aim`. See DuelBowClips.attack().
static func shot(style: String, crit: bool, flight: float, aim: Vector2, other: bool, near: bool) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.shot(crit, flight, aim, other, near)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.attack(style, crit, flight, aim, other)
	return DuelBowClips.attack(style, crit, flight, aim, other, near)


## Coil behind the shield, spring in low, cut from the right shoulder down to the left hip.
static func _sword_slash(a: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.62)
	# Hips lead, the chest follows, the blade comes last.
	c.key(0.17, {&"hips": _v(-0.02, -0.075, -0.06), &"hips_rot": _v(12, -46, 0)}, DuelClip.OUT)
	c.key(0.20, {&"chest": _v(6, -30, 4), &"head": _v(2, 30, 0), &"stretch": 0.95}, DuelClip.OUT)
	c.key(0.10, {&"hand_r": _v(-0.95, 0.04, 0.28), &"weapon": _aim(-0.62, 0.76, 0.08, 0, 0, 1)}, DuelClip.SMOOTH)
	c.key(0.21, {
		&"hand_r": _v(-0.92, 0.46, -0.36), &"weapon": _aim(-0.22, 0.34, -0.91, 0.0, 0.9, 0.35),
		&"hand_l": _v(-0.05, -0.12, 0.98), &"shield": DuelPose.face(_v(0.1, 0.05, 1)),
	}, DuelClip.OUT)
	# The leap: both feet are in the air, neither slides.
	c.step(&"foot_r", 0.25, 0.42, _v(-0.05, 0.0, a - 0.17), 0.08, DuelClip.OUT)
	c.step(&"foot_l", 0.20, 0.355, _v(0.03, 0.0, a + 0.17), 0.09, DuelClip.SMOOTH)
	c.key(0.24, {&"foot_r_rot": _v(48, -40, 0)}, DuelClip.IN)
	c.key(0.20, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.33, {&"foot_l_rot": _v(-16, 0, 0)}, DuelClip.OUT)
	c.key(0.37, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(0.42, {&"foot_r_rot": _v(34, -34, 0)}, DuelClip.OUT)
	c.key(0.27, {&"hips": _v(0, 0.015, a * 0.52), &"stretch": 1.06}, DuelClip.IN)
	c.key(0.37, {&"hips": _v(0, -0.085, a + 0.02), &"hips_rot": _v(15, 14, 0), &"stretch": 0.97}, DuelClip.OUT)
	c.key(0.30, {&"chest": _v(4, -28, 4)}, DuelClip.LINEAR)
	c.key(0.39, {&"chest": _v(10, 16, -4), &"head": _v(0, -18, 0)}, DuelClip.IN)
	# The cut: over the shoulder, down through the target, and out past the near leg.
	c.key(0.29, {&"hand_r": _v(-0.84, 0.62, -0.34), &"weapon": _aim(-0.20, 0.38, -0.90, 0.0, 0.9, 0.4)}, DuelClip.IN)
	c.key(0.335, {&"hand_r": _v(-0.54, 0.98, 0.28), &"weapon": _aim(-0.24, 0.96, 0.10, 0.1, -0.1, 1.0)}, DuelClip.IN)
	c.key(0.38, {&"hand_r": _v(-0.16, 0.30, 1.06), &"weapon": _aim(-0.02, 0.02, 1.0, -0.1, -1.0, 0.0)}, DuelClip.LINEAR)
	c.key(0.42, {&"hand_r": _v(-0.76, -0.52, 0.80), &"weapon": _aim(-0.16, -0.80, 0.58, -0.1, -0.6, -0.8)}, DuelClip.LINEAR)
	c.key(0.50, {
		&"hand_r": _v(-0.80, -0.66, -0.12), &"weapon": _aim(-0.42, -0.42, -0.80, 0.0, 0.8, -0.4),
		&"chest": _v(26, 10, 6), &"hips_rot": _v(20, 6, 0), &"hips": _v(0.0, -0.10, a + 0.05),
		&"hand_l": _v(0.55, -0.30, 0.45), &"shield": DuelPose.face(_v(0.75, 0.05, 0.6)),
	}, DuelClip.OUT_HARD)
	c.key(0.60, {&"head": _v(-4, -12, 0), &"stretch": 1.0}, DuelClip.SMOOTH)
	c.key(0.63, {&"hips": _v(0.0, -0.09, a + 0.04), &"chest": _v(23, 8, 5), &"hand_r": _v(-0.78, -0.62, -0.18), &"weapon": _aim(-0.42, -0.30, -0.85, 0.0, 0.8, -0.3)}, DuelClip.SMOOTH)
	c.key(0.78, {&"hand_r": _v(-0.86, -0.46, 0.32), &"hand_l": _v(0.65, -0.22, 0.44)}, DuelClip.SMOOTH)
	_hop_home(c, 0.62, a)
	c.at(&"push", 0.20).at(&"swing", 0.31).at(&"land", 0.355).at(&"contact", 0.38).at(&"free", 0.80)
	return c


## One leap back to the starting spot: down into the knees, both boots clearly off the ground, and down again with the
## weight on them. `stagger`: seconds between the two feet; light fighters hop, heavy ones all but step. `turn`: which
## way the hips stay turned.
static func spring_back(c: DuelClip, t: float, a: float, height: float, stagger: float, turn: float = 0.0) -> void:
	# The hips wait for the foot that leaves last, or its leg would be too short.
	c.key(t + 0.06 + stagger, {&"hips": _v(0, -0.12, a * 0.95 - 0.04), &"hips_rot": _v(10, turn, 0), &"stretch": 0.94}, DuelClip.SMOOTH)
	c.step(&"foot_r", t + 0.07, t + 0.29, null, height)
	c.step(&"foot_l", t + 0.07 + stagger, t + 0.29 + stagger, null, height * 0.9)
	c.key(t + 0.08, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.08 + stagger, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.14, {&"foot_r_rot": _v(30, -20, 0)}, DuelClip.OUT)
	c.key(t + 0.14 + stagger, {&"foot_l_rot": _v(30, 0, 0)}, DuelClip.OUT)
	c.key(t + 0.18 + stagger * 0.6, {&"hips": _v(0, height * 0.55, a * 0.45), &"hips_rot": _v(-4, turn, 0), &"stretch": 1.04}, DuelClip.SMOOTH)
	c.key(t + 0.24, {&"foot_r_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.24 + stagger, {&"foot_l_rot": null}, DuelClip.SMOOTH)
	c.key(t + 0.29 + stagger * 0.5, {&"hips": _v(0, -0.02, 0.0)}, DuelClip.IN)
	c.key(t + 0.36 + stagger, {&"hips": _v(0, -0.105, -0.03), &"hips_rot": null, &"stretch": 0.94}, DuelClip.OUT)


## The other ordinary attack: hidden behind the shield, then one long low lunge with the point first.
static func _sword_lunge(a: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	c.face(&"effort").face(&"normal", 0.62)
	# The arm stays outside: the blade lies beside the body and not in it.
	c.key(0.08, {&"hand_r": _v(-0.98, -0.30, 0.02), &"weapon": _aim(-0.30, 0.16, 0.95, 0.0, 1.0, -0.16)}, DuelClip.OUT)
	c.key(0.18, {&"hips": _v(-0.02, -0.11, -0.09), &"hips_rot": _v(6, -38, 0)}, DuelClip.OUT)
	c.key(0.20, {&"chest": _v(4, -22, 4), &"head": _v(2, 28, 0), &"stretch": 0.94}, DuelClip.OUT)
	c.key(0.21, {
		&"hand_r": _v(-1.02, -0.16, -0.30), &"weapon": _aim(-0.10, 0.10, 1.0, 0.0, 1.0, -0.1),
		&"hand_l": _v(-0.02, -0.14, 0.98), &"shield": DuelPose.face(_v(0.1, 0.05, 1)),
	}, DuelClip.OUT)
	c.step(&"foot_l", 0.20, 0.35, _v(0.03, 0.0, a + 0.20), 0.08, DuelClip.SMOOTH)
	c.step(&"foot_r", 0.28, 0.44, _v(-0.05, 0.0, a - 0.22), 0.06, DuelClip.OUT)
	c.key(0.20, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.31, {&"foot_l_rot": _v(-18, 0, 0)}, DuelClip.OUT)
	c.key(0.365, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(0.27, {&"foot_r_rot": _v(40, -44, 0)}, DuelClip.IN)
	c.key(0.44, {&"foot_r_rot": _v(32, -38, 0)}, DuelClip.OUT)
	c.key(0.28, {&"hips": _v(0, -0.05, a * 0.46), &"hips_rot": _v(12, -26, 0), &"stretch": 1.04}, DuelClip.IN)
	c.key(0.38, {&"hips": _v(0, -0.13, a + 0.01), &"hips_rot": _v(18, 16, 0), &"stretch": 1.0}, DuelClip.LINEAR)
	c.key(0.31, {&"chest": _v(6, -20, 3)}, DuelClip.LINEAR)
	c.key(0.385, {&"chest": _v(14, 22, -5), &"head": _v(-8, -22, 0)}, DuelClip.IN)
	c.key(0.31, {&"hand_r": _v(-0.92, -0.12, -0.10), &"weapon": _aim(-0.04, 0.06, 1.0, 0.0, 1.0, -0.06)}, DuelClip.IN)
	c.key(0.38, {&"hand_r": _v(-0.22, 0.10, 1.10), &"weapon": _aim(0.02, 0.03, 1.0, 0.0, 1.0, -0.03)}, DuelClip.LINEAR)
	# The shield flies back and gives the arm its reach.
	c.key(0.40, {&"hand_l": _v(0.72, -0.34, 0.10), &"shield": DuelPose.face(_v(0.95, 0.05, 0.3))}, DuelClip.SMOOTH)
	c.key(0.43, {&"hips": _v(0, -0.14, a + 0.04), &"chest": _v(16, 24, -5)}, DuelClip.OUT)
	c.key(0.52, {&"hand_r": _v(-0.22, 0.08, 1.08), &"weapon": _aim(0.02, 0.02, 1.0, 0.0, 1.0, -0.02)}, DuelClip.SMOOTH)
	c.key(0.62, {&"hips": _v(0, -0.13, a + 0.02), &"chest": _v(12, 4, 0), &"hand_r": _v(-0.50, -0.30, 0.30), &"weapon": _aim(-0.10, 0.20, 0.97, 0.0, 0.97, -0.2), &"stretch": 1.0}, DuelClip.SMOOTH)
	_hop_home(c, 0.60, a)
	c.at(&"push", 0.20).at(&"swing", 0.31).at(&"land", 0.35).at(&"contact", 0.38).at(&"free", 0.80)
	return c


## Spring back to the starting spot in one light hop and settle into guard.
static func _hop_home(c: DuelClip, t: float, a: float) -> void:
	spring_back(c, t, a, 0.16, 0.02)
	c.key(t + 0.32, {&"chest": _v(12, -8, 0)}, DuelClip.OUT)
	c.key(t + 0.32, {&"hand_r": null, &"hand_l": null, &"shield": null, &"slide": null, &"head": null}, DuelClip.SMOOTH)
	c.key(t + 0.36, {&"weapon": null}, DuelClip.SMOOTH)
	c.key(t + 0.54, {&"hips": null, &"chest": null, &"stretch": null}, DuelClip.SMOOTH)


## Gathers low, then a leaping full turn that lands with the whole body behind an overhead cut.
static func _sword_crit(a: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 1.12)
	c.key(0.26, {&"hips": _v(-0.03, -0.13, -0.09), &"hips_rot": _v(20, -62, 0)}, DuelClip.OUT_HARD)
	c.key(0.29, {&"chest": _v(14, -34, 6), &"head": _v(-8, 46, 0), &"stretch": 0.92}, DuelClip.OUT_HARD)
	c.key(0.30, {
		&"hand_r": _v(-0.70, -0.42, -0.62), &"weapon": _aim(-0.30, -0.22, -0.92, -0.5, -0.8, 0.3),
		&"hand_l": _v(-0.10, -0.05, 0.98), &"shield": DuelPose.face(_v(0.1, 0.1, 1)),
	}, DuelClip.OUT_HARD)
	c.key(0.41, {&"hips": _v(-0.03, -0.14, -0.10), &"chest": _v(16, -38, 6), &"weapon": _aim(-0.24, -0.28, -0.92, -0.5, -0.8, 0.3)}, DuelClip.SMOOTH)
	# Up and around: one full turn to the left.
	c.step(&"foot_r", 0.44, 0.80, _v(-0.05, 0.0, a - 0.16), 0.30, DuelClip.LINEAR)
	c.step(&"foot_l", 0.42, 0.765, _v(0.03, 0.0, a + 0.18), 0.34, DuelClip.LINEAR)
	c.key(0.46, {&"foot_l_rot": _v(40, 0, 0), &"foot_r_rot": _v(60, -40, 0)}, DuelClip.IN)
	c.key(0.60, {&"foot_l_rot": _v(35, 180, 0), &"foot_r_rot": _v(65, 170, 0)}, DuelClip.LINEAR)
	c.key(0.75, {&"foot_l_rot": _v(-10, 360, 0), &"foot_r_rot": _v(30, 325, 0)}, DuelClip.LINEAR)
	c.key(0.78, {&"foot_l_rot": _v(0, 364, 0)}, DuelClip.LINEAR)
	c.key(0.47, {&"hips": _v(0, 0.06, a * 0.14), &"hips_rot": _v(6, -10, 0), &"stretch": 1.12}, DuelClip.IN)
	c.key(0.60, {&"hips": _v(0, 0.36, a * 0.56), &"hips_rot": _v(4, 190, 0), &"stretch": 1.04}, DuelClip.OUT)
	c.key(0.70, {&"hips": _v(0, 0.27, a * 0.86), &"hips_rot": _v(2, 344, 0)}, DuelClip.IN)
	c.key(0.775, {&"hips": _v(0, -0.12, a + 0.02), &"hips_rot": _v(24, 372, 0), &"stretch": 0.90}, DuelClip.IN)
	c.key(0.56, {&"chest": _v(4, -20, 0), &"head": _v(0, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.70, {&"chest": _v(-16, -12, 4), &"head": _v(6, 6, 0)}, DuelClip.SMOOTH)
	c.key(0.78, {&"chest": _v(18, 14, -4), &"head": _v(-6, -10, 0)}, DuelClip.IN)
	# The blade trails the turn, rises overhead and comes down with the landing.
	c.key(0.48, {&"hand_r": _v(-0.95, -0.15, -0.25), &"weapon": _aim(-0.80, 0.05, -0.60, 0.4, -0.2, 0.9)}, DuelClip.IN)
	c.key(0.58, {&"hand_r": _v(-0.90, 0.35, 0.15), &"weapon": _aim(0.55, 0.45, 0.70, -0.8, 0.2, 0.5)}, DuelClip.LINEAR)
	c.key(0.69, {&"hand_r": _v(-0.28, 0.98, -0.12), &"weapon": _aim(-0.05, 0.62, -0.78, 0.1, 0.8, 0.6)}, DuelClip.OUT)
	c.key(0.735, {&"hand_r": _v(-0.10, 0.92, 0.42), &"weapon": _aim(-0.02, 0.96, 0.28, 0.1, -0.2, 1.0)}, DuelClip.IN)
	c.key(0.775, {&"hand_r": _v(0.06, 0.42, 1.02), &"weapon": _aim(0.02, 0.50, 0.86, 0.1, -0.86, 0.5)}, DuelClip.LINEAR)
	c.key(0.82, {&"hand_r": _v(0.24, -0.62, 0.86), &"weapon": _aim(0.12, -0.66, 0.74, 0.1, -0.7, -0.6)}, DuelClip.LINEAR)
	c.key(0.90, {
		&"hand_r": _v(0.34, -0.80, 0.50), &"weapon": _aim(0.24, -0.86, 0.42, 0.1, -0.4, -0.9),
		&"chest": _v(30, 20, -6), &"hips": _v(0, -0.14, a + 0.05), &"hand_l": _v(0.75, -0.25, -0.35), &"shield": DuelPose.face(_v(1, 0.1, -0.1)),
	}, DuelClip.OUT_HARD)
	c.key(1.10, {&"chest": _v(27, 18, -5), &"hips": _v(0, -0.13, a + 0.05), &"weapon": _aim(0.24, -0.84, 0.46, 0.1, -0.4, -0.9), &"stretch": 0.97}, DuelClip.SMOOTH)
	# One full turn is the same as none.
	c.key(1.101, {&"hips_rot": _v(24, 12, 0), &"foot_l_rot": _v(0, 4, 0), &"foot_r_rot": _v(30, -35, 0)}, DuelClip.HOLD)
	_hop_home(c, 1.12, a)
	c.at(&"gather", 0.0).at(&"push", 0.43).at(&"swing", 0.70).at(&"land", 0.765).at(&"contact", 0.775).at(&"free", 1.36)
	return c


## Heaves the axe overhead with both arms, stamps in and chops down through the target.
static func _axe_chop(style: String, a: float) -> DuelClip:
	var both: float = 1.0 if style == GREATAXE else 0.0
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.80)
	c.key(0.10, {&"hips": _v(0, -0.09, -0.02), &"hips_rot": _v(16, -30, 0), &"stretch": 0.95, &"slide": 0.24}, DuelClip.OUT)
	c.key(0.12, {&"hand_r": _v(-0.78, -0.21, 0.65), &"weapon": _aim(-0.55, 0.70, 0.35, 0.2, 0.0, 1.0), &"chest": _v(16, -14, 0)}, DuelClip.OUT)
	# Up and back.
	c.key(0.27, {&"hips": _v(-0.01, -0.01, -0.07), &"hips_rot": _v(-10, -30, 0), &"stretch": 1.07, &"slide": 0.26}, DuelClip.SMOOTH)
	c.key(0.29, {&"chest": _v(-20, -16, 0), &"head": _v(14, 24, 0)}, DuelClip.SMOOTH)
	c.key(0.21, {&"hand_r": _v(-0.80, 0.52, 0.74), &"weapon": _aim(-0.35, 0.94, -0.05, 0.1, 0.05, 1.0)}, DuelClip.SMOOTH)
	c.key(0.31, {&"hand_r": _v(-0.41, 1.04, 0.15), &"weapon": _aim(-0.12, 0.30, -0.95, 0.0, 0.95, 0.3), &"two_hand": both}, DuelClip.OUT)
	# Stamp in.
	c.step(&"foot_l", 0.24, 0.425, _v(0.05, 0.0, a + 0.16), 0.13, DuelClip.SMOOTH)
	c.step(&"foot_r", 0.31, 0.50, _v(-0.07, 0.0, a - 0.17), 0.09, DuelClip.OUT)
	c.key(0.31, {&"foot_r_rot": _v(46, -40, 0)}, DuelClip.IN)
	c.key(0.24, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.38, {&"foot_l_rot": _v(-20, 0, 0)}, DuelClip.OUT)
	c.key(0.43, {&"foot_l_rot": _v(0, 6, 0)}, DuelClip.IN)
	c.key(0.50, {&"foot_r_rot": _v(30, -34, 0)}, DuelClip.OUT)
	c.key(0.37, {&"hips": _v(0, 0.04, a * 0.60), &"hips_rot": _v(-4, -14, 0)}, DuelClip.IN)
	c.key(0.445, {&"hips": _v(0, -0.09, a + 0.0), &"hips_rot": _v(20, 4, 0), &"stretch": 0.93}, DuelClip.LINEAR)
	c.key(0.38, {&"chest": _v(-22, -12, 0)}, DuelClip.LINEAR)
	c.key(0.45, {&"chest": _v(16, 6, 0), &"head": _v(-10, -6, 0)}, DuelClip.IN)
	# Down.
	c.key(0.37, {&"hand_r": _v(-0.30, 1.08, 0.15), &"weapon": _aim(-0.10, 0.40, -0.91, 0.0, 0.9, 0.4)}, DuelClip.LINEAR)
	c.key(0.415, {&"hand_r": _v(-0.24, 0.95, 0.55), &"weapon": _aim(-0.06, 0.97, 0.12, 0.0, -0.12, 0.97)}, DuelClip.IN)
	c.key(0.445, {&"hand_r": _v(-0.14, 0.52, 0.98), &"weapon": _aim(0.18, 0.46, 0.89, 0.0, -0.89, 0.46)}, DuelClip.LINEAR)
	# Carry the edge outside the far boot and let the haft run through the hand as it bites.
	c.key(0.49, {&"slide": 0.25}, DuelClip.SMOOTH)
	c.key(0.74, {&"slide": 0.34}, DuelClip.SMOOTH)
	c.key(0.50, {&"hand_r": _v(-0.64, -0.35, 0.94), &"weapon": _aim(-0.08, -0.40, 0.91, 0.0, -0.91, -0.40)}, DuelClip.LINEAR)
	c.key(0.57, {
		&"hand_r": _v(-0.64, -0.60, 0.88), &"weapon": _aim(0.13, -0.42, 0.90, 0.0, -0.90, -0.42),
		&"chest": _v(30, 8, 0), &"hips": _v(0, -0.12, a + 0.03), &"hips_rot": _v(26, 6, 0),
	}, DuelClip.OUT_HARD)
	c.key(0.72, {&"chest": _v(28, 8, 0), &"hips": _v(0, -0.11, a + 0.03), &"hand_r": _v(-0.64, -0.58, 0.88), &"weapon": _aim(0.13, -0.39, 0.91, 0.0, -0.91, -0.39), &"stretch": 0.98}, DuelClip.SMOOTH)
	_trudge_home(c, 0.72, a)
	c.at(&"push", 0.27).at(&"swing", 0.37).at(&"land", 0.425).at(&"contact", 0.445).at(&"lift", 0.74).at(&"free", 0.92)
	return c


## The other ordinary attack: the axe hangs back low on the near side, then a step and one cut upwards through the
## opponent that ends high over the far shoulder.
static func _axe_rise(style: String, a: float) -> DuelClip:
	var both: float = 1.0 if style == GREATAXE else 0.0
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.78)
	c.key(0.16, {&"hips": _v(-0.02, -0.10, -0.06), &"hips_rot": _v(10, -44, 0), &"stretch": 0.95, &"slide": 0.10}, DuelClip.OUT)
	c.key(0.27, {&"hips": _v(-0.02, -0.13, -0.09), &"hips_rot": _v(12, -56, 0)}, DuelClip.SMOOTH)
	c.key(0.28, {&"chest": _v(14, -34, 6), &"head": _v(-4, 40, 0)}, DuelClip.SMOOTH)
	c.key(0.15, {&"hand_r": _v(-0.62, -0.50, 0.30), &"weapon": _aim(-0.62, 0.46, 0.30, 0.6, 0.0, 0.8), &"two_hand": 0.0}, DuelClip.SMOOTH)
	c.key(0.29, {&"hand_r": _v(-0.70, -0.48, -0.46), &"weapon": _aim(-0.50, -0.06, -0.86, 0.0, -1.0, 0.1)}, DuelClip.OUT)
	c.step(&"foot_l", 0.25, 0.425, _v(0.05, 0.0, a + 0.16), 0.12, DuelClip.SMOOTH)
	c.step(&"foot_r", 0.32, 0.50, _v(-0.07, 0.0, a - 0.17), 0.09, DuelClip.OUT)
	c.key(0.25, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.31, {&"foot_r_rot": _v(46, -40, 0)}, DuelClip.IN)
	c.key(0.38, {&"foot_l_rot": _v(-20, 0, 0)}, DuelClip.OUT)
	c.key(0.43, {&"foot_l_rot": _v(0, 6, 0)}, DuelClip.IN)
	c.key(0.50, {&"foot_r_rot": _v(30, -34, 0)}, DuelClip.OUT)
	c.key(0.37, {&"hips": _v(0, -0.03, a * 0.60), &"hips_rot": _v(12, -34, 0)}, DuelClip.IN)
	c.key(0.445, {&"hips": _v(0, -0.09, a), &"hips_rot": _v(8, 6, 0), &"stretch": 0.98}, DuelClip.LINEAR)
	c.key(0.39, {&"chest": _v(14, -26, 4)}, DuelClip.LINEAR)
	c.key(0.45, {&"chest": _v(4, 14, -4), &"head": _v(0, -14, 0)}, DuelClip.IN)
	c.key(0.385, {&"hand_r": _v(-0.62, -0.56, 0.20), &"weapon": _aim(-0.62, -0.18, -0.10, 0.0, -0.2, 1.0)}, DuelClip.IN)
	c.key(0.445, {&"hand_r": _v(-0.10, -0.10, 1.02), &"weapon": _aim(-0.16, 0.20, 0.96, 0.4, 0.88, -0.1)}, DuelClip.LINEAR)
	c.key(0.50, {&"hand_r": _v(0.10, 0.66, 0.86), &"weapon": _aim(0.24, 0.86, 0.44, 0.3, 0.3, -0.9)}, DuelClip.LINEAR)
	c.key(0.58, {
		&"hand_r": _v(0.10, 1.02, 0.36), &"weapon": _aim(0.42, 0.86, -0.28, 0.2, -0.3, -0.9),
		&"chest": _v(-12, 24, -4), &"hips": _v(0, -0.02, a + 0.03), &"hips_rot": _v(-2, 12, 0), &"stretch": 1.05,
	}, DuelClip.OUT_HARD)
	c.key(0.68, {&"hips": _v(0, -0.04, a + 0.03), &"chest": _v(-8, 20, -2), &"hand_r": _v(0.08, 0.98, 0.38), &"weapon": _aim(0.38, 0.88, -0.22, 0.2, -0.3, -0.9), &"two_hand": both}, DuelClip.SMOOTH)
	_trudge_home(c, 0.68, a)
	c.at(&"push", 0.27).at(&"swing", 0.37).at(&"land", 0.425).at(&"contact", 0.445).at(&"free", 0.90)
	return c


## Heavier return: wrench the weapon free, then a leap that lands one foot after the other.
static func _trudge_home(c: DuelClip, t: float, a: float) -> void:
	# Only when the blade is out of the ground.
	spring_back(c, t + 0.05, a, 0.14, 0.05)
	c.key(t + 0.10, {&"chest": _v(18, 0, 0)}, DuelClip.IN)
	c.key(t + 0.14, {&"hand_r": _v(-0.88, -0.22, 0.76), &"weapon": _aim(-0.10, 0.35, 0.92, 0.0, -0.9, 0.35)}, DuelClip.SMOOTH)
	c.key(t + 0.38, {&"chest": _v(16, -6, 0)}, DuelClip.OUT)
	c.key(t + 0.40, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"head": null, &"slide": null, &"two_hand": null}, DuelClip.SMOOTH)
	c.key(t + 0.60, {&"hips": null, &"chest": null, &"stretch": null}, DuelClip.SMOOTH)


## Turns once on the spot with the axe tucked against the shoulder to build speed, then brings it down in a leap.
## Until the leap neither body nor blade goes near the opponent: only the last swing may look like a blow.
static func _axe_crit(style: String, a: float) -> DuelClip:
	var both: float = 1.0 if style == GREATAXE else 0.0
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 1.30)
	c.key(0.22, {&"hips": _v(0.02, -0.11, -0.06), &"hips_rot": _v(14, -58, 4), &"stretch": 0.93, &"slide": 0.24}, DuelClip.OUT_HARD)
	c.key(0.25, {&"chest": _v(10, -36, 6), &"head": _v(0, 50, 0)}, DuelClip.OUT_HARD)
	c.key(0.26, {&"hand_r": _v(-0.55, -0.45, 0.10), &"weapon": _aim(-0.42, 0.02, -0.90, -0.9, 0.0, 0.42), &"two_hand": both * 0.9}, DuelClip.OUT_HARD)
	c.key(0.37, {&"hips": _v(0.02, -0.12, -0.07), &"chest": _v(11, -40, 6), &"weapon": _aim(-0.36, -0.04, -0.93, -0.9, 0.0, 0.36)}, DuelClip.SMOOTH)
	# First turn, feet stepping round.
	c.step(&"foot_r", 0.36, 0.52, _v(0.15, 0.0, a * 0.04 - 0.05), 0.07)
	c.step(&"foot_l", 0.48, 0.62, _v(-0.03, 0.0, a * 0.06 - 0.05), 0.06)
	c.key(0.36, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.48, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.52, {&"foot_r_rot": _v(0, 150, 0)}, DuelClip.SMOOTH)
	c.key(0.62, {&"foot_l_rot": _v(0, 330, 0)}, DuelClip.SMOOTH)
	c.key(0.62, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.65, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.46, {&"hips": _v(0.02, -0.07, a * 0.02), &"hips_rot": _v(8, 40, -6), &"slide": 0.08}, DuelClip.IN)
	c.key(0.60, {&"hips": _v(0.01, -0.08, a * 0.06), &"hips_rot": _v(4, 300, 0), &"stretch": 0.95, &"slide": 0.10}, DuelClip.LINEAR)
	c.key(0.48, {&"chest": _v(6, 14, 0), &"head": _v(0, 0, 0)}, DuelClip.IN)
	c.key(0.46, {&"hand_r": _v(-0.12, -0.42, 0.62), &"weapon": _shouldered(54.0)}, DuelClip.IN)
	c.key(0.53, {&"hand_r": _v(-0.08, -0.36, 0.64), &"weapon": _shouldered(178.0)}, DuelClip.LINEAR)
	c.key(0.60, {&"hand_r": _v(-0.10, 0.05, 0.70), &"weapon": _shouldered(300.0)}, DuelClip.LINEAR)
	# Up.
	c.key(0.71, {&"hips": _v(0, 0.25, a * 0.62), &"hips_rot": _v(-14, 346, 0), &"stretch": 1.10, &"slide": 0.30}, DuelClip.OUT)
	c.key(0.71, {&"chest": _v(-26, -8, 0), &"head": _v(18, 8, 0)}, DuelClip.OUT)
	c.key(0.71, {&"hand_r": _v(-0.02, 1.08, 0.0), &"weapon": _aim(-0.08, 0.25, -0.96, 0.0, 0.96, 0.25), &"two_hand": both}, DuelClip.OUT)
	c.step(&"foot_r", 0.62, 0.84, _v(-0.07, 0.0, a - 0.17), 0.20, DuelClip.LINEAR)
	c.step(&"foot_l", 0.65, 0.81, _v(0.05, 0.0, a + 0.17), 0.24, DuelClip.LINEAR)
	c.key(0.80, {&"foot_l_rot": _v(0, 366, 0), &"foot_r_rot": _v(34, 326, 0)}, DuelClip.LINEAR)
	# Down.
	c.key(0.76, {&"hips": _v(0, 0.22, a * 0.86), &"hand_r": _v(0.0, 1.10, 0.10), &"weapon": _aim(-0.06, 0.45, -0.89, 0.0, 0.89, 0.45)}, DuelClip.IN)
	c.key(0.805, {&"hand_r": _v(0.04, 0.96, 0.55), &"weapon": _aim(-0.04, 0.98, 0.10, 0.0, -0.10, 0.98)}, DuelClip.IN)
	c.key(0.835, {&"hips": _v(0, -0.12, a + 0.01), &"hips_rot": _v(28, 364, 0), &"stretch": 0.86}, DuelClip.IN)
	c.key(0.84, {&"chest": _v(20, 6, 0), &"head": _v(-12, -4, 0)}, DuelClip.IN)
	c.key(0.835, {&"hand_r": _v(0.08, 0.56, 1.0), &"weapon": _aim(0.0, 0.48, 0.88, 0.0, -0.88, 0.48)}, DuelClip.LINEAR)
	c.key(0.88, {&"hand_r": _v(0.12, -0.40, 0.98), &"weapon": _aim(-0.04, -0.42, 0.90, 0.0, -0.90, -0.42)}, DuelClip.LINEAR)
	c.key(0.94, {&"hand_r": _v(0.10, -0.63, 0.92), &"weapon": _aim(-0.06, -0.42, 0.90, 0.0, -0.90, -0.42), &"chest": _v(33, 6, 0), &"hips": _v(0, -0.14, a + 0.04)}, DuelClip.OUT_HARD)
	c.key(1.20, {&"chest": _v(31, 6, 0), &"hips": _v(0, -0.13, a + 0.04), &"stretch": 0.97}, DuelClip.SMOOTH)
	c.key(1.201, {&"hips_rot": _v(28, 4, 0), &"foot_l_rot": _v(0, 6, 0), &"foot_r_rot": _v(34, -34, 0)}, DuelClip.HOLD)
	_trudge_home(c, 1.22, a)
	c.at(&"gather", 0.0).at(&"push", 0.64).at(&"whirl", 0.42).at(&"swing", 0.76).at(&"land", 0.81).at(&"contact", 0.835).at(&"lift", 1.20).at(&"free", 1.44)
	return c


## The blow is stopped: the weapon springs back off the guard and the arm goes with it.
static func rebound(style: String, a: float) -> DuelClip:
	if style == DuelStyles.WYVERN:
		return DuelWingClips.rebound(style, a)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.rebound(style, a)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.rebound(style, a)
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.30)
	var heavy: bool = style != SWORD
	c.key(0.09, {&"hand_r": _v(-0.42, 0.62, 0.66) if not heavy else _v(-0.12, 0.66, 0.80), &"weapon": _aim(-0.30, 0.92, -0.10, 0.1, 0.1, 1.0) if not heavy else _aim(-0.22, 0.96, 0.10, 0.0, -0.1, 1.0)}, DuelClip.OUT_HARD)
	c.key(0.12, {&"chest": _v(-10, -10, 4), &"head": _v(6, 0, 0), &"hips": _v(0, -0.05, a - 0.07), &"hips_rot": _v(-4, -12, 0), &"stretch": 1.02}, DuelClip.OUT)
	c.step(&"foot_r", 0.01, 0.12, _v(-0.06, 0.0, a - 0.24), 0.04, DuelClip.OUT)
	c.step(&"foot_l", 0.0, 0.10, _v(0.04, 0.0, a + 0.12), 0.03, DuelClip.OUT)
	c.key(0.12, {&"foot_l_rot": _v(-6, 4, 0), &"foot_r_rot": _v(0, -40, 0)}, DuelClip.OUT)
	c.key(0.24, {&"hips": _v(0, -0.09, a - 0.10), &"chest": _v(4, -12, 2), &"hand_r": _v(-0.50, 0.40, 0.50)}, DuelClip.SMOOTH)
	if heavy:
		_trudge_home(c, 0.24, a)
	else:
		_hop_home(c, 0.20, a)
	c.at(&"contact", 0.0).at(&"free", 0.44)
	return c


# ---------------------------------------------------------------------------
# Reactions. They begin at the moment of contact, except block and dodge, which begin LEAD earlier.
# ---------------------------------------------------------------------------

const BLOCK_LEAD: float = 0.14
const DODGE_LEAD: float = 0.21
## When someone who dodged stands safely and could come back.
const DODGED: float = 0.45
## How much further than the shortest fall a killing blow throws somebody: an ordinary one and a critical one.
const DEATH_FAR: Vector2 = Vector2(0.10, 0.24)


## How long before the contact someone who is about to be hit starts to move.
static func caught_lead(style: String) -> float:
	if style == DuelStyles.WYVERN:
		return DuelWingClips.CAUGHT_LEAD
	if DuelStyles.is_mounted(style):
		return DuelMountClips.CAUGHT_LEAD
	if DuelStyles.is_pole(style):
		return DuelPoleClips.CAUGHT_LEAD
	if style == DuelStyles.CROSSBOW:
		return 0.10
	# Long enough to be seen as a movement: in less than this the whole body seems to jump from one picture to the next.
	return 0.10 if style == GREATAXE else 0.17


## Too late to parry. A shield is still low and outside when the blow arrives; a two-handed axe has only just begun to
## come up, and it is the blow that throws it aside.
static func caught(style: String) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.caught()
	if style == DuelStyles.WYVERN:
		return DuelWingClips.caught(style)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.caught(style)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.caught(style)
	if DuelStyles.is_bow(style):
		return DuelBowClips.caught(style)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.caught(style)
	var c: DuelClip = DuelClip.new()
	if style == GREATAXE:
		c.key(0.09, {&"hips": _v(-0.01, -0.05, -0.02), &"hips_rot": _v(1, -20, 0), &"chest": _v(0, 0, 1), &"head": _v(-2, -10, 0)}, DuelClip.SMOOTH)
		c.key(0.09, {&"hand_r": _v(-0.46, -0.16, 0.52), &"weapon": _aim(-0.34, 0.80, -0.50, 0.1, 0.5, 0.8), &"slide": 0.22, &"two_hand": 1.0}, DuelClip.SMOOTH)
		return stand_still(c, caught_lead(style) + 0.05)
	c.key(0.16, {&"hips": _v(0.0, -0.06, -0.03), &"hips_rot": _v(-2, -14, 0), &"chest": _v(-5, 10, 2), &"head": _v(-4, -6, 0), &"stretch": 0.98}, DuelClip.SMOOTH)
	c.key(0.16, {
		&"hand_r": _v(-0.96, -0.30, 0.08) if style == AXE else _v(-0.94, -0.56, -0.16), &"weapon": _aim(-0.45, -0.42, -0.20, 0.0, -0.3, 0.9),
		&"hand_l": _v(0.48, -0.84, -0.46), &"shield": DuelPose.face(_v(0.80, 0.05, -0.60)), &"two_hand": 0.0, &"slide": 0.0,
	}, DuelClip.SMOOTH)
	return stand_still(c, caught_lead(style) + 0.05)


## Flat along the neck of the horse, which lowers its head as well. Nobody leaves his place.
static func _duck_on_horseback() -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.62)
	c.key(0.17, {&"ride": _v(0.0, -0.05, -0.02), &"ride_rot": _v(3, 20, 0), &"loin": 8.0, &"neck": _v(16, 8, 0), &"poll": _v(8, 0, 0), &"ears": 0.8}, DuelClip.OUT)
	c.key(0.17, {&"hips": _v(0.0, -0.01, 0.02), &"hips_rot": _v(24, -14, 0), &"chest": _v(34, -8, 4), &"head": _v(-10, 6, 0), &"hand_r": _v(-0.80, -0.44, 0.10), &"weapon": DuelPose.aim(_v(-0.62, 0.40, -0.67), _v(0, 1, 0)), &"hand_l": _v(0.30, -0.60, 0.50)}, DuelClip.OUT)
	stand_still(c, 0.42)
	c.key(0.72, {&"ride": null, &"ride_rot": null, &"loin": null, &"neck": null, &"poll": null, &"ears": null, &"hips": null, &"hips_rot": null, &"chest": null, &"head": null, &"hand_r": null, &"weapon": null, &"hand_l": null}, DuelClip.SMOOTH)
	return c


## Keeps everything as it is until `time`: whoever is about to be hit does not go back into the stance.
static func stand_still(c: DuelClip, time: float) -> DuelClip:
	for channel: StringName in c.tracks:
		c.key(time, {channel: &"stay"}, DuelClip.HOLD)
	return c


## Rocked back by a normal hit: the head snaps, one foot catches the weight.
static func flinch(style: String) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.flinch()
	if style == DuelStyles.WYVERN:
		return DuelWingClips.flinch(style)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.flinch(style)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.flinch(style)
	if DuelStyles.is_bow(style):
		return DuelBowClips.flinch(style)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.flinch(style)
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"normal", 0.46)
	c.key(0.055, {&"hips": _v(0.01, -0.02, -0.11), &"hips_rot": _v(-15, 4, 0), &"chest": _v(-28, 22, -10), &"head": _v(-26, -30, -12), &"stretch": 0.95, &"gaze": 0.35}, DuelClip.OUT)
	# The weapon hand is beaten down and back, and the near shoulder with it.
	c.key(0.09, {&"hand_r": _v(-0.84, -0.56, -0.42), &"hand_l": _v(0.58, -0.80, -0.46), &"two_hand": 0.0, &"shield": DuelPose.face(_v(0.80, 0.10, -0.60))}, DuelClip.OUT)
	c.key(0.10, {&"weapon": _aim(-0.50, 0.02, -0.86, 0.3, 0.8, 0.0) if style == GREATAXE else _aim(-0.60, -0.35, -0.30, 0.0, -0.5, 0.8)}, DuelClip.OUT)
	c.step(&"foot_r", 0.03, 0.17, _v(-0.07, 0.0, -0.34), 0.07, DuelClip.OUT)
	c.key(0.20, {&"hips": _v(0.0, -0.095, -0.20), &"hips_rot": _v(4, -18, 0), &"chest": _v(18, 6, 4), &"head": _v(12, 4, 0), &"stretch": 0.94, &"gaze": 0.6}, DuelClip.SMOOTH)
	c.key(0.24, {&"hand_r": _v(-0.80, -0.66, 0.35), &"hand_l": _v(0.25, -0.55, 0.60), &"weapon": _aim(-0.70, 0.10, -0.70, 0.3, 0.8, 0.2) if style == GREATAXE else _aim(-0.30, 0.15, 0.90, 0.0, -0.9, 0.2)}, DuelClip.SMOOTH)
	c.key(0.34, {&"hips": _v(0.0, -0.085, -0.19), &"chest": _v(15, 2, 2)}, DuelClip.SMOOTH)
	c.step(&"foot_r", 0.34, 0.50, null, 0.05)
	c.key(0.52, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"head": null, &"two_hand": null}, DuelClip.SMOOTH)
	c.key(0.58, {&"hips": null, &"hips_rot": null, &"chest": null, &"stretch": null}, DuelClip.SMOOTH)
	return c


## Thrown back by a critical: off the ground, a hard landing on the back foot, a second catch step.
static func heavy_hit(style: String = SWORD) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.heavy_hit()
	if style == DuelStyles.WYVERN:
		return DuelWingClips.heavy_hit(style)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.heavy_hit(style)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.heavy_hit(style)
	if DuelStyles.is_bow(style):
		return DuelBowClips.heavy_hit(style)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.heavy_hit(style)
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"normal", 0.80)
	c.key(0.06, {&"hips": _v(0.0, 0.03, -0.12), &"hips_rot": _v(-20, 0, 0), &"chest": _v(-32, 22, -10), &"head": _v(-30, -28, -10), &"stretch": 1.05}, DuelClip.OUT)
	if style == GREATAXE:
		c.key(0.10, {&"hand_r": _v(-0.95, 0.15, 0.40), &"weapon": _aim(-0.80, 0.30, -0.30, 0.0, -0.4, 0.8)}, DuelClip.OUT)
	else:
		# A one-handed weapon trails low, clear of the face.
		c.key(0.10, {&"hand_r": _v(-0.92, -0.40, -0.12), &"weapon": _aim(-0.62, -0.30, -0.55, 0.0, -0.5, 0.8)}, DuelClip.OUT)
	c.key(0.10, {&"hand_l": _v(0.70, -0.62, -0.48), &"shield": DuelPose.face(_v(0.80, 0.15, -0.55)), &"two_hand": 0.0}, DuelClip.OUT)
	c.step(&"foot_r", 0.02, 0.24, _v(-0.06, 0.0, -0.52), 0.12, DuelClip.OUT)
	c.step(&"foot_l", 0.05, 0.29, _v(0.05, 0.0, -0.26), 0.14, DuelClip.OUT)
	c.key(0.05, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.14, {&"foot_l_rot": _v(-28, 0, 0), &"foot_r_rot": _v(20, -40, 0)}, DuelClip.OUT)
	c.key(0.29, {&"foot_l_rot": _v(0, 6, 0), &"foot_r_rot": _v(0, -42, 0)}, DuelClip.IN)
	c.key(0.26, {&"hips": _v(0, -0.12, -0.42), &"hips_rot": _v(4, -18, 0), &"stretch": 0.88}, DuelClip.LINEAR)
	c.key(0.32, {&"chest": _v(26, 6, 4), &"head": _v(16, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.36, {&"hand_r": _v(-0.55, -0.70, 0.35), &"hand_l": _v(0.45, -0.60, 0.55), &"weapon": _aim(-0.50, 0.05, 0.85, 0.0, -0.9, 0.2)}, DuelClip.SMOOTH)
	c.key(0.62, {&"hips": _v(0, -0.105, -0.40), &"chest": _v(22, 2, 2), &"stretch": 0.96}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.66, 0.84, null, 0.05)
	c.step(&"foot_r", 0.74, 0.94, null, 0.05)
	c.key(0.92, {&"hips": null, &"hips_rot": null, &"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"two_hand": null}, DuelClip.SMOOTH)
	c.key(1.0, {&"chest": null, &"head": null, &"stretch": null}, DuelClip.SMOOTH)
	c.at(&"land", 0.25)
	return c


## Meets the blow on the shield, or on the weapon held across, and gives a little ground. `up` is how much higher
## than usual the shield is held, in arm lengths, and `across` how far it is brought over to the side of the
## weapon by arm and chest; 1 is as far as looks easy.
static func block(with_shield: bool, style: String, up: float = 0.0, across: float = 0.0) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.block()
	if style == DuelStyles.WYVERN:
		return DuelWingClips.block(with_shield, style, up, across)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.block(with_shield, style, up, across)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.block(with_shield, style, up, across)
	if DuelStyles.is_bow(style) and not with_shield:
		return DuelBowClips.block(style)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.block(style)
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.42)
	var hit: float = BLOCK_LEAD
	var turn: float = -30.0 * across
	c.key(hit - 0.03, {&"hips": _v(0, -0.085, 0.03), &"hips_rot": _v(12, 10 if with_shield else -10, 0), &"chest": _v(12, 6 + turn, 0), &"head": _v(8, -0.6 * turn, 0), &"stretch": 0.95}, DuelClip.OUT)
	if with_shield:
		c.key(hit - 0.03, {&"hand_l": _v(-0.28 - 0.6 * across, 0.30 + up, 1.0), &"shield": DuelPose.face(_v(-0.05, 0.30, 1)), &"hand_r": _v(-0.60, -0.62, -0.30)}, DuelClip.OUT)
		c.key(hit + 0.05, {&"hand_l": _v(-0.22 - 0.4 * across, 0.28 + up, 0.66), &"shield": DuelPose.face(_v(-0.05, 0.46, 1))}, DuelClip.OUT)
	else:
		# Upright in front of the body, both fists low, so that the bare shaft between them and the axe head can be seen
		# to stop the blade.
		var low: Vector3 = _v(-0.10, 0.02, 0.98) if style != GREATAXE else _v(0.42, -0.62, 0.86)
		c.key(hit - 0.03, {&"hand_r": low, &"weapon": _aim(0.75, 0.62, 0.15, 0.0, 0.2, 1.0) if style != GREATAXE else _aim(-0.06, 0.98, 0.08, 0.3, 0.0, 1.0), &"slide": 0.30 if style == GREATAXE else 0.0}, DuelClip.OUT)
		c.key(hit + 0.05, {&"hand_r": low * _v(1.0, 1.0, 0.86)}, DuelClip.OUT)
		c.key(hit + 0.24, {&"hand_r": low * _v(1.0, 1.0, 0.92)}, DuelClip.SMOOTH)
		if style != GREATAXE:
			# Back round the outside, not with the shaft over the chest.
			c.key(hit + 0.33, {&"hand_r": _v(-0.42, -0.16, 0.92), &"weapon": _aim(0.05, 0.96, 0.20, 0.0, -0.1, 1.0)}, DuelClip.SMOOTH)
		else:
			# Lifted in front of the chest first, then on to the shoulder.
			c.key(hit + 0.33, {&"hand_r": _v(0.10, -0.22, 0.98), &"weapon": _aim(-0.20, 0.96, 0.12, 0.2, 0.0, 1.0)}, DuelClip.SMOOTH)
	c.key(hit + 0.06, {&"hips": _v(0, -0.10, -0.09), &"hips_rot": _v(2, 6 if with_shield else -14, 0), &"chest": _v(-4, 6 + turn, 0)}, DuelClip.OUT)
	c.step(&"foot_r", hit, hit + 0.12, _v(-0.05, 0.0, -0.22), 0.03, DuelClip.OUT)
	c.key(hit + 0.24, {&"hips": _v(0, -0.08, -0.07), &"chest": _v(8, 2, 0)}, DuelClip.SMOOTH)
	c.step(&"foot_r", hit + 0.24, hit + 0.40, null, 0.04)
	c.key(hit + 0.44, {&"hips": null, &"hips_rot": null, &"chest": null, &"head": null, &"hand_r": null, &"hand_l": null, &"shield": null, &"weapon": null, &"slide": null, &"stretch": null}, DuelClip.SMOOTH)
	return c


## Sees it coming and springs back out of reach: the elbow pulls the shield in and the weapon goes behind, so that
## nothing is left in front for the blade to touch. `more` is how much further than usual the leap has to go.
static func dodge(more: float = 0.0, style: String = SWORD) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.dodge(more)
	if style == DuelStyles.WYVERN:
		return DuelWingClips.dodge(style, more)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.dodge(style, more)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.dodge(style, more)
	if DuelStyles.is_bow(style):
		return DuelBowClips.dodge(style, more)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.dodge(style, more)
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.46)
	c.key(0.05, {&"hips": _v(0, -0.09, 0.02), &"hips_rot": _v(8, -20, 0), &"stretch": 0.94}, DuelClip.OUT)
	c.step(&"foot_l", 0.06, 0.24, _v(0.03, 0.0, -0.36 - more), 0.09, DuelClip.OUT)
	c.step(&"foot_r", 0.04, 0.21, _v(-0.05, 0.0, -0.66 - more), 0.11, DuelClip.OUT)
	c.key(0.17, {&"hips": _v(0.0, 0.0, -0.46 - more), &"hips_rot": _v(-16, -40, 0), &"chest": _v(-22, -18, 8), &"head": _v(12, 26, 0), &"stretch": 1.05}, DuelClip.OUT)
	c.key(0.14, {&"hand_l": _v(0.34, -0.42, 0.12), &"shield": DuelPose.face(_v(0.55, 0.1, 0.8))}, DuelClip.OUT)
	c.key(0.17, {&"hand_r": _v(-0.78, -0.30, -0.40) if style == SWORD else _v(-0.96, 0.20, -0.22), &"weapon": _aim(-0.50, 0.62, -0.55, 0.0, 0.5, 0.8), &"slide": 0.05 if style == SWORD else 0.25, &"two_hand": 0.0}, DuelClip.OUT)
	c.key(0.06, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.16, {&"foot_l_rot": _v(-24, 0, 0)}, DuelClip.OUT)
	c.key(0.28, {&"hips": _v(0.0, -0.115, -0.54 - more), &"hips_rot": _v(4, -34, 0), &"chest": _v(-8, -12, 4), &"foot_l_rot": _v(0, 4, 0), &"stretch": 0.92}, DuelClip.SMOOTH)
	c.key(0.44, {&"hips": _v(0.0, -0.085, -0.53 - more), &"chest": _v(4, -8, 0), &"stretch": 1.0, &"hand_l": _v(0.30, -0.42, 0.20), &"hand_r": _v(-0.74, -0.34, -0.30) if style == SWORD else _v(-0.94, 0.16, -0.19)}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.47, 0.66, null, 0.07)
	c.step(&"foot_r", 0.51, 0.74, null, 0.07)
	c.key(0.74, {&"hips": null, &"hips_rot": null, &"hand_r": null, &"hand_l": null, &"head": null, &"weapon": null, &"shield": null, &"slide": null, &"two_hand": null}, DuelClip.SMOOTH)
	c.key(0.82, {&"chest": null, &"stretch": null}, DuelClip.SMOOTH)
	c.at(&"push", 0.05).at(&"land", 0.22)
	return c


## Down under an arrow, with the head lower than the shoulders were, and up again. Hands and weapon move as in a dodge.
static func duck(style: String) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.duck()
	if style == DuelStyles.WYVERN:
		return DuelWingClips.duck(style)
	if DuelStyles.is_mounted(style):
		return _duck_on_horseback()
	if DuelStyles.is_magic(style):
		return DuelMagicClips.duck(style)
	var c: DuelClip = dodge(0.0, style).without([&"hips", &"hips_rot", &"chest", &"head", &"stretch", &"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot"])
	c.moments.clear()
	if DuelStyles.is_pole(style):
		# Bent low, the head comes to where the shaft would be: it is held further out.
		c.without([&"weapon"])
		c.key(0.15, {&"weapon": _aim(-0.62, 0.78, -0.10, 0.0, 0.2, 1.0)}, DuelClip.OUT)
		c.key(0.46, {&"weapon": _aim(-0.40, 0.80, 0.40, 0.0, -0.2, 1.0)}, DuelClip.SMOOTH)
		c.key(0.74, {&"weapon": null}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.03, 0.15, _v(0.05, 0.0, 0.24), 0.04, DuelClip.OUT)
	c.step(&"foot_r", 0.05, 0.18, _v(-0.08, 0.0, -0.24), 0.04, DuelClip.OUT)
	c.key(0.17, {&"hips": _v(0.0, -0.27, -0.05), &"hips_rot": _v(27, -26, 0), &"chest": _v(28, -8, 6), &"head": _v(10, 10, 0), &"stretch": 0.90}, DuelClip.OUT)
	c.key(0.20, {&"foot_r_rot": _v(34, -40, 0)}, DuelClip.OUT)
	c.key(0.40, {&"hips": _v(0.0, -0.265, -0.05), &"hips_rot": _v(26, -26, 0), &"chest": _v(26, -8, 6), &"head": _v(-6, 14, 0)}, DuelClip.SMOOTH)
	c.key(0.60, {&"hips": null, &"hips_rot": null, &"foot_r_rot": null, &"stretch": 1.02}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.52, 0.66, null, 0.05)
	c.step(&"foot_r", 0.60, 0.74, null, 0.05)
	c.key(0.70, {&"chest": null, &"head": null}, DuelClip.SMOOTH)
	c.key(0.82, {&"stretch": null}, DuelClip.SMOOTH)
	return c


## The blow lifts the body off its feet and turns it. It lands, the rear knee gives, the seat hits the ground, then the shoulders,
## and the weapon last. Heights are only wishes: DuelRig lets the body rest on the ground, whatever its size.
static func death(hard: bool, style: String = SWORD) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.death(hard)
	if style == DuelStyles.WYVERN:
		return DuelWingClips.death(hard, style)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.death(hard, style)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.death(hard, style)
	if DuelStyles.is_bow(style):
		return DuelBowClips.death(hard, style)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.death(hard, style)
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"closed", 0.62)
	var far: float = DEATH_FAR.y if hard else DEATH_FAR.x
	c.key(0.06, {&"hips": _v(0.0, 0.03, -0.14), &"hips_rot": _v(-18, 2, 0), &"chest": _v(-32, 22, -12), &"head": _v(-28, -26, -10), &"two_hand": 0.0, &"stretch": 1.04}, DuelClip.OUT)
	# The arms fly open. The weapon goes out and back, on the near side, and from here on only sinks to the ground.
	c.key(0.12, {&"hand_r": _v(-0.94, -0.30, -0.18), &"weapon": _aim(-0.86, -0.44, -0.20, 0.3, 0.8, 0.0), &"slide": 0.22 if style == GREATAXE else 0.0, &"hand_l": _v(0.88, -0.45, -0.10), &"shield": DuelPose.face(_v(0.95, 0.20, 0.0))}, DuelClip.OUT)
	c.step(&"foot_r", 0.02, 0.22, _v(-0.06, 0.0, -0.42 - far), 0.24, DuelClip.SMOOTH)
	c.key(0.13, {&"hips": _v(0.0, 0.19, -0.26 - far * 0.6), &"hips_rot": _v(-32, 0, 4), &"chest": _v(-14, 18, -8), &"stretch": 1.03}, DuelClip.OUT)
	# The rear knee gives way under the weight: down first, only then back. The chest never straightens up again.
	c.key(0.25, {&"hips": _v(-0.01, -0.12, -0.34 - far), &"hips_rot": _v(-36, -6, 3), &"chest": _v(-2, 12, -4), &"head": _v(2, -10, -6), &"stretch": 0.97}, DuelClip.LINEAR)
	c.key(0.40, {&"hips": _v(-0.02, -0.36, -0.52 - far), &"hips_rot": _v(-46, -8, 2), &"chest": _v(6, 6, -3), &"head": _v(20, 4, -4), &"stretch": 0.95}, DuelClip.IN)
	c.key(0.34, {&"foot_r_rot": _v(34, -36, 0), &"foot_l_rot": _v(-14, 10, 0)}, DuelClip.SMOOTH)
	c.key(0.26, {&"hand_r": _v(-0.90, -0.56, -0.06), &"hand_l": _v(0.82, -0.35, 0.10), &"weapon": _aim(-0.60, -0.46, -0.65, 0.3, 0.8, 0.0)}, DuelClip.SMOOTH)
	c.key(0.40, {&"hand_r": _v(-0.90, -0.50, 0.0), &"weapon": _aim(-0.62, -0.32, -0.71, 0.5, 0.5, -0.4)}, DuelClip.SMOOTH)
	c.key(0.42, {&"limp": 0.0}, DuelClip.LINEAR)
	# Seated for a moment, then the shoulders follow and the legs slide out.
	c.key(0.60, {&"hips": _v(-0.02, -0.46, -0.58 - far), &"hips_rot": _v(-80, -6, 0), &"chest": _v(-6, 2, 0), &"gaze": 0.0}, DuelClip.IN)
	c.key(0.62, {&"head": _v(-14, 8, 0)}, DuelClip.IN)
	c.key(0.53, {&"hand_r": _v(-0.96, -0.06, 0.0), &"hand_l": _v(0.90, 0.05, 0.05), &"weapon": _aim(-0.72, -0.06, -0.69, 0.7, 0.0, -0.7), &"limp": 0.45}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.03, 0.20, _v(0.04, 0.0, -0.06 - far), 0.26, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.22, 0.68, _v(0.09, 0.0, 0.02 - far), 0.05, DuelClip.SMOOTH)
	c.step(&"foot_r", 0.44, 0.66, _v(-0.08, 0.0, -0.20 - far), 0.04, DuelClip.SMOOTH)
	c.key(0.64, {&"foot_l_rot": _v(-58, 20, 0), &"foot_r_rot": _v(-10, -30, 0)}, DuelClip.IN)
	c.key(0.67, {&"hips": _v(-0.02, -0.44, -0.60 - far), &"hips_rot": _v(-84, -6, 0), &"chest": _v(0, 2, 0)}, DuelClip.OUT)
	# Hands, shield and blade are the last to lie still.
	c.key(0.605, {&"hand_r": _v(-0.98, 0.08, -0.40), &"hand_l": _v(0.98, 0.05, -0.40), &"shield": DuelPose.face(_v(0.15, 1.0, 0.05), Vector3.FORWARD), &"weapon": _aim(-0.78, 0.0, -0.62, 0.62, 0.0, -0.78), &"limp": 1.0}, DuelClip.IN)
	c.key(0.75, {&"hips": _v(-0.02, -0.50, -0.60 - far), &"hips_rot": _v(-86, -6, 0), &"chest": _v(-2, 2, 0), &"head": _v(4, 14, 0)}, DuelClip.IN)
	c.key(0.627, {&"weapon": _aim(-0.78, 0.085, -0.62, 0.62, 0.0, -0.78), &"limp": 0.90}, DuelClip.OUT)
	c.key(0.65, {&"weapon": _aim(-0.78, 0.0, -0.62, 0.62, 0.0, -0.78), &"limp": 1.0}, DuelClip.IN)
	c.key(0.92, {&"head": _v(2, 26, 0)}, DuelClip.SMOOTH)
	c.key(30.0, {&"head": _v(2, 26, 0)}, DuelClip.LINEAR)
	c.at(&"seat", 0.32).at(&"fall", 0.60).at(&"still", 0.95)
	return c


## Short flourish for the one still standing.
static func victory(style: String) -> DuelClip:
	if style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.victory()
	if style == DuelStyles.WYVERN:
		return DuelWingClips.victory(style)
	if DuelStyles.is_mounted(style):
		return DuelMountClips.victory(style)
	if DuelStyles.is_pole(style):
		return DuelPoleClips.victory(style)
	if DuelStyles.is_bow(style):
		return DuelBowClips.victory(style)
	if DuelStyles.is_magic(style):
		return DuelMagicClips.victory(style)
	var c: DuelClip = DuelClip.new()
	c.key(0.16, {&"hips": _v(0, -0.06, 0), &"chest": _v(12, -14, 0), &"stretch": 0.96}, DuelClip.OUT)
	c.key(0.36, {&"hips": _v(0, 0.0, 0.02), &"hips_rot": _v(-4, -14, 0), &"chest": _v(-10, 4, 0), &"head": _v(-8, 0, 0), &"stretch": 1.04}, DuelClip.OVERSHOOT)
	if style == GREATAXE:
		c.key(0.38, {&"hand_r": _v(-0.61, 0.83, 0.42), &"weapon": _aim(-0.20, 0.97, 0.05, 0, 0, 1), &"two_hand": 0.0, &"slide": 0.05, &"hand_l": _v(0.45, -0.55, 0.45)}, DuelClip.OVERSHOOT)
	else:
		c.key(0.38, {&"hand_r": _v(-0.63, 0.85, 0.32), &"weapon": _aim(-0.10, 0.99, 0.12, 0, 0, 1), &"hand_l": _v(0.25, -0.55, 0.60)}, DuelClip.OVERSHOOT)
	c.key(30.0, {&"hips": _v(0, 0.0, 0.02)}, DuelClip.LINEAR)
	return c
