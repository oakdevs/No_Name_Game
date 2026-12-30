class_name DuelPoleClips
extends RefCounted
## Performances with a long shaft: spear and shield, spear and lantern, lance in both hands, halberd, and the
## dragoon lance. DuelClips hands over to these for every style that DuelStyles calls a pole.
##
## Bodies turn far to the side here, so hands are given in the directions of the stage (see _at) and not of the chest.
## `rise` is how much steeper than usual the shaft points when it meets the target; DuelActor works it out, so that the
## point goes where it should on tall and small opponents.

const SPEAR: String = DuelStyles.SPEAR
const LANTERN: String = DuelStyles.LANTERN
const PIKE: String = DuelStyles.PIKE
const HALBERD: String = DuelStyles.HALBERD
const DRAGOON: String = DuelStyles.DRAGOON
## Shaft below the first hand when `slide` is 0, whatever the model holds.
const BUTT: float = 0.16


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _aim(x: float, y: float, z: float, ex: float = 0.0, ey: float = -1.0, ez: float = 0.0) -> Quaternion:
	return DuelPose.aim(Vector3(x, y, z), Vector3(ex, ey, ez))


## A hand seen from its shoulder in arm lengths, in the directions of the stage, for a chest turned `yaw` degrees.
static func _at(yaw: float, x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).rotated(Vector3.UP, -deg_to_rad(yaw))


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
	p.two_hand = 0.0
	p.apart = 0.32
	p.foot_l_rot = _v(0.0, 6.0, 0.0)
	match style:
		SPEAR:
			# Behind the shield, the spear level above its rim and ready to stab over it.
			p.foot_l = _v(0.02, 0.0, 0.12)
			p.foot_r = _v(-0.04, 0.0, -0.13)
			p.foot_r_rot = _v(0.0, -48.0, 0.0)
			p.hips = _v(0.006 * sway, -0.045 + 0.005 * breath, 0.006 * sway)
			p.hips_rot = _v(5.0, -26.0, 0.8 * sway)
			p.chest = _v(6.0 + 1.5 * breath, -12.0, -0.8 * sway)
			p.head = _v(4.0 - 1.0 * late, -12.0, 0.0)
			p.slide = -0.24
			p.hand_r = _at(-38.0, -0.54, 0.18 + 0.03 * late, -0.30)
			p.weapon = _aim(0.14, -0.06 + 0.02 * late, 1.0, 0.0, 1.0, 0.0)
			p.hand_l = _v(-0.10, -0.36 + 0.025 * late, 0.84)
			p.shield = DuelPose.face(_v(0.14, 0.06 + 0.02 * breath, 1.0))
		LANTERN:
			# A watchman: upright, the light held out in front, the spear carried low beside him.
			p.foot_l = _v(0.01, 0.0, 0.09)
			p.foot_r = _v(-0.03, 0.0, -0.10)
			p.foot_r_rot = _v(0.0, -46.0, 0.0)
			p.hips = _v(0.008 * sway, -0.018 + 0.004 * breath, 0.004 * sway)
			p.hips_rot = _v(1.0, -28.0, 0.8 * sway)
			p.chest = _v(1.0 + 1.4 * breath, -14.0, -0.8 * sway)
			p.head = _v(2.0 - 1.0 * late, -10.0, 0.0)
			p.slide = -0.20
			p.hand_r = _at(-42.0, -0.34, -0.72 + 0.02 * late, -0.10)
			p.weapon = _aim(-0.05, 0.13 + 0.02 * late, 1.0)
			p.hand_l = _at(-42.0, 0.10, 0.02 + 0.03 * late, 0.90)
		HALBERD:
			# Proud and straight, the blade low in front and the hands high: whoever comes in runs into the upward cut.
			p.foot_l = _v(0.02, 0.0, 0.13)
			p.foot_r = _v(-0.04, 0.0, -0.13)
			p.foot_r_rot = _v(0.0, -56.0, 0.0)
			p.hips = _v(0.010 * sway, -0.028 + 0.005 * breath, 0.006 * sway)
			p.hips_rot = _v(-1.0, -38.0, 1.0 * sway)
			p.chest = _v(-2.0 + 1.6 * breath, -20.0, -1.0 * sway)
			p.head = _v(0.0 - 1.0 * late, -6.0, 0.0)
			p.two_hand = 1.0
			p.hand_r = _at(-58.0, -0.34, -0.20 + 0.03 * late, -0.26)
			p.weapon = _aim(0.05, -0.40 + 0.03 * late, 0.92, 0.0, -0.92, -0.40)
		DRAGOON:
			# Low like something about to jump, the spear drawn far back and pointing up at the throat.
			p.foot_l = _v(0.03, 0.0, 0.17)
			p.foot_r = _v(-0.05, 0.0, -0.17)
			p.foot_r_rot = _v(0.0, -58.0, 0.0)
			p.hips = _v(0.010 * sway, -0.095 + 0.008 * breath, -0.030 + 0.008 * sway)
			p.hips_rot = _v(10.0, -40.0, 1.0 * sway)
			p.chest = _v(12.0 + 2.0 * breath, -20.0, -1.0 * sway)
			p.head = _v(-6.0 - 1.0 * late, -4.0, 0.0)
			p.two_hand = 1.0
			p.apart = 0.38
			p.hand_r = _at(-60.0, -0.68, -0.42 + 0.03 * late, -0.32)
			p.weapon = _aim(0.16, 0.16 + 0.03 * late, 0.96)
		_:
			# Side on, the lance at the hip and its point at the opponent's chest.
			p.foot_l = _v(0.02, 0.0, 0.14)
			p.foot_r = _v(-0.04, 0.0, -0.15)
			p.foot_r_rot = _v(0.0, -56.0, 0.0)
			p.hips = _v(0.010 * sway, -0.050 + 0.006 * breath, 0.006 * sway)
			p.hips_rot = _v(4.0, -36.0, 1.0 * sway)
			p.chest = _v(5.0 + 1.7 * breath, -20.0, -1.0 * sway)
			p.head = _v(2.0 - 1.0 * late, -6.0, 0.0)
			p.two_hand = 1.0
			p.hand_r = _at(-56.0, -0.58, -0.42 + 0.03 * late, -1.00)
			p.weapon = _aim(-0.02, 0.10 + 0.025 * late, 1.0)


# ---------------------------------------------------------------------------
# Attacks
# ---------------------------------------------------------------------------

static func attack(style: String, crit: bool, a: float, rise: float, other: bool = false, fighter: String = "") -> DuelClip:
	if not crit:
		# From above or from the hip; whoever strikes twice does the other one next.
		var c: DuelClip = _stab(style, a, rise) if (style == SPEAR) != other else _thrust(style, a, rise)
		if DuelStyles.two_hands(style):
			# Let the shaft run out of the leading hand. Holding on would pull the butt into the breastplate.
			c.without([&"two_hand"])
			c.key(0.27, {&"two_hand": &"stay"}, DuelClip.HOLD)
			c.key(0.35, {&"two_hand": 0.0}, DuelClip.SMOOTH)
			c.key(0.54, {&"two_hand": 0.0}, DuelClip.HOLD)
			c.key(0.69, {&"two_hand": 1.0}, DuelClip.SMOOTH)
		return c
	return _critical(style, fighter, a, rise)


## The whole body goes into the point: drawn back over the rear leg, then hip, shoulder and arm in one line.
static func _thrust(style: String, a: float, rise: float) -> DuelClip:
	var both: bool = DuelStyles.two_hands(style)
	var low: float = -0.05 if style == DRAGOON else 0.0
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	c.face(&"effort").face(&"normal", 0.60)
	c.key(0.19, {&"hips": _v(-0.02, -0.085 + low, -0.12), &"hips_rot": _v(4, -48, 0)}, DuelClip.OUT)
	c.key(0.21, {&"chest": _v(2, -28, 3), &"head": _v(2, 12, 0), &"stretch": 0.95}, DuelClip.OUT)
	if not both:
		# The elbow goes out first, so that the shaft passes beside the chest.
		c.key(0.12, {&"hand_r": _at(-46.0, -0.94, -0.34, -0.10), &"weapon": _aim(-0.10, 0.12, 1.0)}, DuelClip.IN)
	c.key(0.22, {&"hand_r": _at(-76.0, -0.62, -0.42, -0.64), &"weapon": _aim(0.08, 0.06 + rise * 0.5, 1.0), &"apart": 0.40, &"slide": 0.0 if both else -0.14}, DuelClip.OUT)
	if not both:
		c.key(0.20, {&"hand_l": _at(-76.0, 0.20, -0.10, 0.80), &"shield": DuelPose.face(_v(0.10, 0.05, 1))}, DuelClip.OUT)
	# The lunge: the front foot reaches out, the rear one pushes and is dragged along.
	c.step(&"foot_l", 0.20, 0.335, _v(0.02, 0.0, a + 0.19), 0.06, DuelClip.SMOOTH)
	c.key(0.20, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.30, {&"foot_l_rot": _v(-16, 4, 0)}, DuelClip.OUT)
	c.key(0.35, {&"foot_l_rot": _v(0, 6, 0)}, DuelClip.IN)
	c.key(0.26, {&"foot_r_rot": _v(34, -50, 0)}, DuelClip.IN)
	c.step(&"foot_r", 0.27, 0.42, _v(-0.05, 0.0, a - 0.26), 0.035, DuelClip.OUT)
	c.key(0.42, {&"foot_r_rot": _v(30, -44, 0)}, DuelClip.OUT)
	c.key(0.28, {&"hips": _v(-0.01, -0.06 + low, a * 0.42), &"hips_rot": _v(12, -26, 0), &"stretch": 1.03}, DuelClip.IN)
	c.key(0.36, {&"hips": _v(0, -0.115 + low, a), &"hips_rot": _v(17, 2, 0), &"stretch": 1.0}, DuelClip.LINEAR)
	c.key(0.30, {&"chest": _v(6, -24, 2)}, DuelClip.LINEAR)
	c.key(0.37, {&"chest": _v(14, 18, -4), &"head": _v(-8, -16, 0)}, DuelClip.IN)
	c.key(0.29, {&"hand_r": _at(-46.0, -0.56, -0.46, -0.46), &"weapon": _aim(0.06, 0.02 + rise, 1.0), &"apart": 0.40}, DuelClip.IN)
	c.key(0.36, {&"hand_r": _at(18.0, -0.16, -0.12, 1.04), &"weapon": _aim(0.04, 0.02 + rise, 1.0), &"apart": 0.14}, DuelClip.LINEAR)
	if not both:
		# The light swings back and gives the thrust its counterweight.
		c.key(0.36, {&"hand_l": _at(18.0, 0.55, -0.35, -0.60), &"shield": DuelPose.face(_v(0.95, 0.05, 0.3))}, DuelClip.SMOOTH)
	# A little deeper with the weight that arrives, a moment of stillness, then out along the same line.
	c.key(0.41, {&"hips": _v(0, -0.125 + low, a + 0.035), &"chest": _v(16, 20, -4)}, DuelClip.OUT)
	c.key(0.45, {&"hips": _v(0, -0.12 + low, a + 0.03), &"hand_r": _at(20.0, -0.16, -0.14, 1.02), &"weapon": _aim(0.04, 0.0 + rise, 1.0), &"chest": _v(15, 19, -4)}, DuelClip.SMOOTH)
	c.key(0.53, {&"hand_r": _at(-30.0, -0.60, -0.40, -0.10), &"weapon": _aim(0.06, 0.06 + rise, 1.0), &"apart": 0.30}, DuelClip.IN)
	_withdraw(c, 0.54, a, both)
	c.at(&"push", 0.24).at(&"swing", 0.27).at(&"land", 0.335).at(&"contact", 0.36).at(&"free", 0.82)
	return c


## Back into the stance in one flat leap, the rear foot first, the point always towards the opponent.
static func _withdraw(c: DuelClip, t: float, a: float, both: bool) -> void:
	DuelClips.spring_back(c, t, a, 0.12, 0.06, -20.0)
	c.key(t + 0.12, {&"chest": _v(6, -10, 0)}, DuelClip.SMOOTH)
	var back: Dictionary = {&"hand_r": null, &"hand_l": null, &"shield": null, &"weapon": null, &"apart": null, &"slide": null, &"head": null, &"chest": null}
	if both:
		back[&"two_hand"] = null
	c.key(t + 0.38, back, DuelClip.SMOOTH)
	c.key(t + 0.58, {&"hips": null, &"stretch": null}, DuelClip.SMOOTH)


## Over the rim of the shield: a step in behind it, then the spear comes down from above the shoulder.
static func _stab(style: String, a: float, rise: float) -> DuelClip:
	var both: bool = DuelStyles.two_hands(style)
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	c.face(&"effort").face(&"normal", 0.60)
	c.key(0.18, {&"hips": _v(-0.01, -0.09, -0.07), &"hips_rot": _v(2, -40, 0)}, DuelClip.OUT)
	c.key(0.20, {&"chest": _v(-8, -24, 4), &"head": _v(8, 18, 0), &"stretch": 0.97}, DuelClip.OUT)
	if style == HALBERD:
		# From low in front the shaft comes up past the chest, not through it.
		c.key(0.07, {&"hand_r": _at(-58.0, -0.60, 0.0, -0.30)}, DuelClip.OUT)
	c.key(0.21, {&"hand_r": _at(-64.0, -0.62, 0.44, -0.68), &"weapon": _aim(0.12, 0.02 + rise * 0.4, 1.0, 0.0, 1.0, 0.0), &"slide": -0.24}, DuelClip.OUT)
	if both:
		c.key(0.20, {&"apart": 0.30}, DuelClip.OUT)
		c.key(0.35, {&"apart": 0.12}, DuelClip.IN)
	else:
		c.key(0.20, {&"hand_l": _v(-0.06, -0.16, 0.98), &"shield": DuelPose.face(_v(0.06, 0.10, 1))}, DuelClip.OUT)
	c.step(&"foot_l", 0.17, 0.315, _v(0.03, 0.0, a + 0.18), 0.08, DuelClip.SMOOTH)
	c.key(0.17, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.27, {&"foot_l_rot": _v(-18, 2, 0)}, DuelClip.OUT)
	c.key(0.33, {&"foot_l_rot": _v(0, 4, 0)}, DuelClip.IN)
	c.key(0.24, {&"foot_r_rot": _v(40, -46, 0)}, DuelClip.IN)
	c.step(&"foot_r", 0.25, 0.41, _v(-0.05, 0.0, a - 0.22), 0.06, DuelClip.OUT)
	c.key(0.41, {&"foot_r_rot": _v(34, -36, 0)}, DuelClip.OUT)
	c.key(0.27, {&"hips": _v(0, -0.02, a * 0.52), &"hips_rot": _v(2, -28, 0), &"stretch": 1.05}, DuelClip.IN)
	c.key(0.37, {&"hips": _v(0, -0.10, a), &"hips_rot": _v(18, 12, 0), &"stretch": 0.98}, DuelClip.LINEAR)
	c.key(0.29, {&"chest": _v(-12, -24, 4)}, DuelClip.LINEAR)
	c.key(0.375, {&"chest": _v(18, 18, -6), &"head": _v(-10, -20, 0)}, DuelClip.IN)
	c.key(0.30, {&"hand_r": _at(-50.0, -0.46, 0.70, -0.36), &"weapon": _aim(0.05, -0.10 + rise, 1.0, 0.0, 1.0, 0.0)}, DuelClip.IN)
	c.key(0.37, {&"hand_r": _at(30.0, -0.20, 0.34, 1.02), &"weapon": _aim(0.05, -0.30 + rise, 1.0, 0.0, 1.0, 0.0)}, DuelClip.LINEAR)
	if not both:
		c.key(0.38, {&"hand_l": _v(0.34, -0.40, 0.62), &"shield": DuelPose.face(_v(0.55, 0.05, 0.8))}, DuelClip.SMOOTH)
	c.key(0.42, {&"hips": _v(0, -0.115, a + 0.035), &"chest": _v(22, 20, -6), &"hand_r": _at(32.0, -0.20, 0.22, 1.02), &"weapon": _aim(0.05, -0.34 + rise, 1.0, 0.0, 1.0, 0.0)}, DuelClip.OUT)
	c.key(0.46, {&"hips": _v(0, -0.11, a + 0.03), &"chest": _v(20, 19, -6)}, DuelClip.SMOOTH)
	c.key(0.46, {&"hand_r": _at(32.0, -0.20, 0.22, 1.0)}, DuelClip.SMOOTH)
	c.key(0.53, {&"hand_r": _at(-20.0, -0.60, 0.30, 0.10), &"weapon": _aim(0.06, -0.10 + rise, 1.0, 0.0, 1.0, 0.0)}, DuelClip.SMOOTH)
	_withdraw(c, 0.54, a, both)
	c.at(&"push", 0.22).at(&"swing", 0.28).at(&"land", 0.315).at(&"contact", 0.37).at(&"free", 0.82)
	return c


## Run the shaft through the guide hand. The hips are already halfway there when the rear fist leaves the belt.
static func _lever(c: DuelClip, a: float, rise: float, both: bool, long_cape: bool) -> void:
	c.key(0.22, {&"hips": _v(-0.02, -0.16, -0.12), &"hips_rot": _v(12, -46, 0)}, DuelClip.OUT)
	c.key(0.25, {&"chest": _v(11, -28, 5), &"head": _v(-8, 18, 0), &"stretch": 0.94}, DuelClip.OUT)
	c.key(0.075, {&"hand_r": _at(-60, -0.72, -0.25, -0.24), &"weapon": _aim(-0.14, 1.02, 1), &"slide": -0.26}, DuelClip.OUT_HARD)
	c.key(0.31, {&"hand_r": _at(-74, -0.68, -0.62, -0.52), &"weapon": _aim(0.04, 0.22, 1), &"slide": -0.24, &"apart": 0.46})
	c.key(0.59, {&"hips": _v(-0.02, -0.205, -0.18), &"hips_rot": _v(17, -54, 0), &"chest": _v(17, -28, 6), &"head": _v(-16, 24, 0)})
	c.key(0.61, {&"hand_r": _at(-82, -0.79, -0.53, -0.74), &"weapon": _aim(0.01, 0.10 + rise * 0.22, 1), &"slide": -0.39})
	c.key(0.68, {&"hips": _v(0, -0.10, a * 0.46), &"hips_rot": _v(18, -26, 0), &"stretch": 1.04}, DuelClip.IN)
	c.key(0.695, {&"chest": _v(13, -24, 3), &"hand_r": _at(-46, -0.44, -0.54, -0.43), &"weapon": _aim(0.04, 0.0 + rise * 0.6, 1)}, DuelClip.IN)
	c.key(0.76, {&"hips": _v(0, -0.145, a), &"hips_rot": _v(20, 2, 0), &"stretch": 1.0}, DuelClip.LINEAR)
	c.key(0.76, {&"chest": _v(15, 18, -4), &"head": _v(-12, -15, 0)}, DuelClip.IN)
	c.key(0.76, {&"hand_r": _at(20, -0.14, -0.14, 1.04), &"weapon": _aim(0.04, 0.05 + rise, 1), &"apart": 0.14, &"slide": 0.0}, DuelClip.LINEAR)
	# Begin the lift against the ribs before the trailing boot comes off the floor.
	c.key(0.804, {&"hips": _v(0, -0.115, a + 0.08), &"chest": _v(13, 20, -4), &"hand_r": _at(22, -0.12, 0.06, 1.04), &"weapon": _aim(0.04, 0.16 + rise, 1)}, DuelClip.LINEAR)
	c.key(0.86, {&"hand_r": _at(22, -0.10, 0.22, 0.97), &"weapon": _aim(0.03, 0.44 + rise * 0.72, 1), &"slide": -0.10}, DuelClip.LINEAR)
	c.key(0.96, {&"hips": _v(0, -0.075, a + 0.02), &"hips_rot": _v(9, 4, 0), &"chest": _v(3, 18, -5), &"head": _v(1, -12, 0), &"hand_r": _at(22, -0.04, 0.28, 0.98), &"weapon": _aim(0.02, 0.70, 1)}, DuelClip.OUT)
	c.key(1.10, {&"hips": &"stay", &"hips_rot": &"stay", &"chest": &"stay", &"head": &"stay", &"hand_r": &"stay", &"weapon": &"stay"}, DuelClip.HOLD)
	c.key(1.22, {&"hand_r": _at(-30, -0.46, -0.30, 0.16), &"weapon": _aim(-0.06, 0.24, 1), &"apart": 0.32, &"slide": -0.16})
	# Shift the hips back with the heel to keep the long hem behind it.
	_recover(c, 1.12, a, both, long_cape)


## Raise the butt above the shoulder. The stride carries the point over the guard, then the back folds over it.
static func _pin(c: DuelClip, a: float, rise: float, both: bool, hook: bool) -> void:
	c.key(0.22, {&"hips": _v(0, -0.07, -0.08), &"hips_rot": _v(-4, -38, 0)}, DuelClip.OUT)
	c.key(0.26, {&"chest": _v(-10, -24, 4), &"head": _v(12, 14, 0), &"stretch": 1.04}, DuelClip.OUT)
	c.key(0.075, {&"hand_r": _at(-56, -0.72, 0.12, -0.28), &"weapon": _aim(-0.16, 0.82, 1), &"slide": -0.28}, DuelClip.OUT_HARD)
	c.key(0.32, {&"hand_r": _at(-62, -0.54, 1.14, -0.70), &"weapon": _aim(-0.04, 0.92, 1), &"slide": -0.26, &"apart": 0.52})
	c.key(0.67, {&"hips": _v(0, -0.13, -0.165), &"hips_rot": _v(-5, -46, 0), &"chest": _v(-10, -24, 4), &"head": _v(10, 24, 0)})
	c.key(0.69, {&"hand_r": _at(-70, -0.62, 1.12, -0.82), &"weapon": _aim(0.04, 1.05 + rise * 0.12, 1), &"slide": -0.39})
	# Lead with the elbow. Roll the point down in one arc as the belt travels forward.
	c.key(0.756, {&"hips": _v(0, 0.035, a * 0.40), &"hips_rot": _v(0, -26, 0), &"stretch": 1.05}, DuelClip.IN)
	c.key(0.756, {&"chest": _v(-10, -20, 4), &"hand_r": _at(-46, -0.50, 0.98, -0.26), &"weapon": _aim(0.04, 0.58 + rise * 0.28, 1)}, DuelClip.IN)
	c.key(0.80, {&"hips": _v(0, 0.0, a * 0.83), &"hips_rot": _v(7, -8, 0), &"chest": _v(0, -4, 0), &"hand_r": _at(-12, -0.38, 0.76, 0.46), &"weapon": _aim(0.06, 0.20 + rise * 0.60, 1), &"slide": -0.20}, DuelClip.LINEAR)
	c.key(0.84, {&"hips": _v(0, -0.065 if hook else -0.115, a), &"hips_rot": _v(10 if hook else 18, 12, 0), &"chest": _v(8 if hook else 18, 18, -6), &"head": _v(-10, -20, 0), &"stretch": 0.98}, DuelClip.LINEAR)
	c.key(0.84, {&"hand_r": _at(30, -0.18, 0.50 if hook else 0.34, 0.85 if hook else 1.02), &"weapon": _aim(0.05, -0.30 + rise, 1), &"apart": -0.14 if hook else 0.14, &"slide": -0.06}, DuelClip.LINEAR)
	c.at(&"pin", 0.84)
	if hook:
		# Catch the butt with the free hand. Pull down and across with the crescent.
		c.key(0.93, {&"hips": _v(0, -0.13, a + 0.10), &"chest": _v(16, 12, -6), &"hand_r": _at(24, -0.32, 0.38, 0.93), &"weapon": _aim(0.05, -0.42 + rise, 1)}, DuelClip.OUT)
		c.key(1.055, {&"hips": _v(-0.04, -0.16, a + 0.04), &"hips_rot": _v(9, -14, 0), &"chest": _v(16, -12, -8), &"hand_r": _at(-26, -0.42, 0.34, 0.42), &"weapon": _aim(-0.14, -0.59 + rise * 0.52, 1), &"slide": -0.27, &"apart": -0.15})
		c.key(1.18, {&"apart": -0.15, &"hips": _v(0, -0.11, a), &"chest": _v(6, -15, 0), &"hand_r": _at(-29, -0.54, 0.22, 0.18), &"weapon": _aim(-0.18, -0.22, 1), &"head": &"stay"})
	else:
		c.key(0.94, {&"hips": _v(0, -0.17, a + 0.075), &"chest": _v(24, 20, -6), &"hand_r": _at(32, -0.18, 0.22, 1.02), &"weapon": _aim(0.05, -0.39 + rise * 0.90, 1), &"stretch": 0.94}, DuelClip.OUT)
		c.key(1.02, {&"hand_r": _at(32, -0.18, 0.14, 1.02), &"weapon": _aim(0.05, -0.42 + rise * 0.72, 1)})
		c.key(1.18, {&"hips": _v(0, -0.14, a + 0.02), &"hips_rot": &"stay", &"chest": &"stay", &"head": &"stay", &"hand_r": &"stay", &"weapon": &"stay"})
	c.key(1.30, {&"hand_r": _at(-30, -0.48, 0.16, 0.16), &"weapon": _aim(-0.06, -0.08, 1), &"apart": 0.32, &"slide": -0.18})
	_recover(c, 1.20, a, both)


static func _critical(style: String, fighter: String, a: float, rise: float) -> DuelClip:
	var high: bool = style == HALBERD or fighter in ["sigrun", "knight_boss", "boneguard", "highland_scaleblade"]
	var both: bool = DuelStyles.two_hands(style)
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	var t: float = 0.84 if high else 0.76
	c.face(&"effort").face(&"normal", t + 0.42)
	# Krex lifts the lead boot just before the push to clear the long hem.
	c.step(&"foot_l", t - (0.185 if fighter == "krex" else 0.17), t - 0.022, _v(0.03, 0, a + 0.22), 0.14 if high else 0.08)
	c.step(&"foot_r", t - 0.115, t + 0.05, _v(-0.035, 0, a - 0.17), 0.09 if high else 0.04, DuelClip.OUT)
	c.key(t - 0.115, {&"foot_l_rot": &"stay", &"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(t - 0.075, {&"foot_l_rot": _v(-18, 4, 0), &"foot_r_rot": _v(40, -48, 0)}, DuelClip.OUT)
	c.key(t - 0.022, {&"foot_l_rot": _v(0, 6, 0)}, DuelClip.IN)
	c.key(t + 0.05, {&"foot_r_rot": _v(32, -38, 0)}, DuelClip.OUT)
	if both:
		# Let the haft run out of the forward hand before the shoulders change places.
		if high:
			# Cast over the shoulder like a javelin. Sight along the open guide hand.
			c.key(0.09, {&"two_hand": &"stay"}, DuelClip.HOLD)
			c.key(0.29, {&"two_hand": 0.0, &"hand_l": _at(-62, 0.18, 0.08, 0.94)})
			c.key(t - 0.115, {&"hand_l": _at(-70, 0.14, 0.02, 1.02)})
		else:
			c.key(t - 0.115, {&"two_hand": &"stay"}, DuelClip.HOLD)
		c.key(t - 0.04, {&"two_hand": 0.0, &"hand_l": _at(-12, 0.08, -0.2, 0.96)})
		if style == HALBERD:
			c.key(t, {&"two_hand": 0.0}, DuelClip.HOLD)
			c.key(t + 0.10, {&"two_hand": 1.0})
			c.key(t + 0.23, {&"two_hand": &"stay"}, DuelClip.HOLD)
			c.key(t + 0.30, {&"two_hand": 0.0})
			c.key(t + 0.46, {&"two_hand": &"stay"}, DuelClip.HOLD)
		else:
			c.key(t + 0.06, {&"hand_l": _at(24, 0.66, -0.34, -0.56)})
			c.key(t + 0.42, {&"two_hand": &"stay"}, DuelClip.HOLD)
	else:
		c.key(0.26, {&"hand_l": _at(-68, 0.18, 0.04, 0.94), &"shield": DuelPose.face(_v(0.10, 0.05, 1))}, DuelClip.OUT)
		c.key(t - 0.115, {&"hand_l": &"stay", &"shield": &"stay"}, DuelClip.HOLD)
		c.key(t + 0.03, {&"hand_l": _at(24, 0.60, -0.24, -0.62), &"shield": DuelPose.face(_v(0.95, 0.05, 0.3))})
	if high:
		_pin(c, a, rise, both, style == HALBERD)
	else:
		_lever(c, a, rise, both, fighter == "krex")
	if style == SPEAR:
		# The shield guard carries the edge up. Keep that roll all the way through the throw.
		for k: Array in c.tracks[&"weapon"]:
			if k[1] is Quaternion:
				k[1] = k[1] * Quaternion(Vector3.UP, PI)
	c.at(&"point", t).at(&"gather", 0.0).at(&"push", t - 0.17).at(&"swing", t - (0.09 if high else 0.105)).at(&"land", t - 0.022).at(&"contact", t).at(&"free", t + 0.72)
	return c


## Take the weight back across the split stance. One sole stays down throughout.
static func _recover(c: DuelClip, t: float, a: float, both: bool, long_cape: bool = false) -> void:
	c.key(t, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.step(&"foot_r", t, t + 0.16, null, 0.088)
	c.step(&"foot_l", t + 0.16, t + 0.35, null, 0.095)
	c.key(t + 0.16, {&"hips": _v(0, -0.14, a * 0.50 + (-0.06 if long_cape else 0.10)), &"hips_rot": _v(9, -19, 0), &"foot_r_rot": null, &"chest": _v(6, -10, 0)})
	c.key(t + 0.35, {&"hips": _v(0, -0.09, 0), &"hips_rot": null, &"foot_l_rot": null})
	c.key(t + 0.38, {&"hand_r": null, &"hand_l": null, &"shield": null, &"weapon": null, &"apart": null, &"slide": null, &"head": null, &"chest": null})
	if both:
		c.key(t + 0.38, {&"two_hand": null})
	c.key(t + 0.48, {&"hips": null, &"stretch": null})


## Keep the hands together until the point gets past the guard.
static func brace_for_point(c: DuelClip, style: String) -> void:
	if style == DuelStyles.GREATAXE:
		c.without([&"hand_r", &"weapon", &"two_hand"])
		c.key(0.045, {&"hand_r": &"stay", &"weapon": &"stay", &"two_hand": &"stay"}, DuelClip.HOLD)
		c.key(0.13, {&"hand_r": _at(-20, -0.56, -0.34, -0.79), &"weapon": _aim(-0.40, 0.28, -0.92), &"two_hand": 0.0}, DuelClip.OUT)
		return
	if style == DuelStyles.AXE:
		c.without([&"hand_r", &"weapon"])
		c.key(0.055, {&"hand_r": &"stay", &"weapon": &"stay"}, DuelClip.HOLD)
		c.key(0.16, {&"hand_r": _at(-4, -0.94, -0.32, -0.24), &"weapon": _aim(-0.64, 0.38, -0.64)}, DuelClip.OUT)
		return
	if not DuelStyles.is_pole(style):
		# Leave the short weapon in its own guard until the last part of the brace.
		for channel: StringName in HANDS:
			if c.tracks.has(channel):
				var keys: Array = c.tracks[channel]
				keys.push_front([float(keys.front()[0]) * 0.55, &"stay", DuelClip.HOLD])
		return
	c.without(HANDS)
	c.key(0.10, {&"hand_r": &"stay", &"weapon": &"stay", &"two_hand": &"stay"}, DuelClip.HOLD)
	c.key(CAUGHT_LEAD, {&"hand_r": _at(-24, -0.72, -0.64, 0.06), &"weapon": _aim(-0.66, -0.34, 0.72), &"two_hand": 0.62 if DuelStyles.two_hands(style) else 0.0}, DuelClip.IN)


## Break the knees under the descending point. The rising point keeps the airborne catch.
static func drive_back(c: DuelClip, lethal: bool, pin: bool, style: String) -> void:
	if style == DuelStyles.GREATAXE:
		# The near elbow stays behind the ribs until the descending blade has passed.
		c.tracks[&"hand_r"].push_front([0.045, _at(12, -0.62, -0.44, -0.74), DuelClip.OUT])
		c.tracks[&"weapon"].push_front([0.045, _aim(-0.48, 0.12, -0.86), DuelClip.OUT])
	if DuelStyles.is_pole(style):
		if lethal:
			c.tracks[&"weapon"][0][1] = _aim(-0.92, -0.26, -0.18, 0, 1, 0.2)
		else:
			# Trail level outside the elbow through the catch. Lift beside the shoulder.
			c.without([&"weapon", &"hand_r"])
			c.key(0.065, {&"hand_r": _at(14, -0.81, -0.52, 0.05), &"weapon": _aim(-0.94, -0.29, 0.12)}, DuelClip.OUT)
			c.key(0.28, {&"hand_r": _at(-22, -0.82, -0.36, 0.02), &"weapon": _aim(-0.98, -0.10, -0.14)})
			c.key(0.48, {&"hand_r": _at(-32, -0.76, -0.42, 0.12), &"weapon": _aim(-0.88, 0.22, 0.24)})
			c.key(0.655, {&"hand_r": _at(-45, -0.68, -0.45, 0.05), &"weapon": _aim(-0.46, 0.36, 0.84)})
			c.key(0.83, {&"hand_r": null, &"weapon": null})
	if lethal:
		_fall(c, pin)
		return
	c.without([&"hips", &"hips_rot", &"chest", &"head", &"stretch", &"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot"])
	if pin:
		var heavy: bool = style in [DuelStyles.AXE, DuelStyles.GREATAXE]
		c.key(0.06, {&"hips": _v(0, -0.12, -0.07), &"hips_rot": _v(-6, -8, 0), &"chest": _v(9, 24, -12), &"head": _v(-16, -12, 0), &"stretch": 0.92}, DuelClip.OUT)
		c.step(&"foot_r", 0.024, 0.146, _v(-0.06, 0, -0.57 if heavy else -0.63), 0.052)
		c.step(&"foot_l", 0.15, 0.279, _v(0.04, 0, -0.29), 0.058)
		c.key(0.17, {&"hips": _v(-0.075, -0.21, -0.26), &"hips_rot": _v(8, -22, 8), &"chest": _v(30, 4, 16), &"stretch": 0.88})
		c.key(0.26, {&"hips": _v(-0.08, -0.205, -0.61 if heavy else -0.65), &"chest": _v(36, -12, 12), &"head": _v(18, 0, 0)}, DuelClip.SMOOTH)
		c.at(&"land", 0.146)
	else:
		c.key(0.022, {&"hips": &"stay"}, DuelClip.HOLD)
		c.key(0.06, {&"hips": _v(0, 0.056, -0.08), &"hips_rot": _v(-10, 0, 0), &"chest": _v(-17, 22, -10), &"head": _v(-24, -22, -8), &"stretch": 1.04}, DuelClip.IN)
		c.key(0.12, {&"hips": _v(0, 0.15, -0.29), &"hips_rot": _v(-22, 0, 0), &"chest": _v(-28, 30, -14)}, DuelClip.OUT)
		c.step(&"foot_r", 0.055, 0.245, _v(-0.06, 0, -0.78), 0.16)
		c.step(&"foot_l", 0.08, 0.31, _v(0.05, 0, -0.25), 0.18)
		c.key(0.26, {&"hips": _v(-0.04, -0.18, -0.67), &"hips_rot": _v(4, -18, 0), &"stretch": 0.88}, DuelClip.IN)
		c.key(0.32, {&"chest": _v(34, -10, 9), &"head": _v(16, 0, 0)})
		c.at(&"land", 0.245)
	# Bring the back foot under the belt before the front one moves home.
	c.key(0.44, {&"hips": _v(0, -0.15, -0.32), &"hips_rot": _v(5, -25, 0), &"chest": _v(27, -8, 6), &"stretch": 0.94})
	c.step(&"foot_r", 0.34, 0.46, _v(-0.05, 0, -0.42), 0.055)
	c.step(&"foot_l", 0.465, 0.62, null, 0.06)
	c.step(&"foot_r", 0.625, 0.755, null, 0.045)
	c.key(0.68, {&"hips": null, &"hips_rot": null, &"stretch": null})
	c.key(0.78, {&"chest": null, &"head": null})


## Keep each style's grip and prone pose. Carry the hips past the heels in one fall.
static func _fall(c: DuelClip, pin: bool) -> void:
	for channel: StringName in c.tracks:
		for k: Array in c.tracks[channel]:
			if k[0] > 0.13:
				k[0] = 0.13 + (k[0] - 0.13) * 0.60
	c.without([&"hips", &"hips_rot", &"foot_l", &"foot_r", &"chest", &"foot_l_rot", &"foot_r_rot"])
	c.key(0.06, {&"foot_l_rot": &"stay", &"foot_r_rot": &"stay"}, DuelClip.HOLD)
	if pin:
		c.key(0.16, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.12 if pin else 0.24, {&"foot_r_rot": _v(-10, -30, 0)})
	c.key(0.29, {&"foot_l_rot": _v(-58, 20, 0)})
	if not pin:
		c.key(0.022, {&"hips": &"stay"}, DuelClip.HOLD)
	c.key(0.06, {&"hips": _v(0, -0.12 if pin else 0.06, -0.05 if pin else -0.06), &"hips_rot": _v(-14, 2, 0), &"chest": _v(4 if pin else -12, 24, -10)}, DuelClip.OUT)
	c.key(0.14, {&"hips": _v(0, -0.16 if pin else 0.27, -0.245 if pin else -0.36), &"hips_rot": _v(-26, 0, 4), &"chest": _v(-12, 18, -8)}, DuelClip.OUT)
	if pin:
		c.key(0.205, {&"hips": _v(-0.015, -0.345, -0.495)}, DuelClip.LINEAR)
	c.key(0.30, {&"hips": _v(-0.02, -0.39, -0.82 if pin else -1.02), &"hips_rot": _v(-52, -8, 2), &"chest": _v(-2, 6, -3)}, DuelClip.IN)
	c.key(0.41, {&"hips": _v(-0.02, -0.50, -0.91 if pin else -1.14), &"hips_rot": _v(-86, -6, 0), &"chest": _v(-2, 2, 0)}, DuelClip.IN)
	c.step(&"foot_r", 0.02 if pin else 0.055, 0.14 if pin else 0.29, _v(-0.08, 0, -0.54 if pin else -0.84), 0.078 if pin else 0.28)
	c.step(&"foot_l", 0.14 if pin else 0.08, 0.31 if pin else 0.34, _v(0.09, 0, -0.50 if pin else -0.73), 0.082 if pin else 0.30)
	c.at(&"seat", 0.30).at(&"fall", 0.41).at(&"still", 0.68)
	c.face(&"closed", 0.42)


## Against a rider take the point outside the horse before the legs come down.
## Keep it there until the retreat, even for the pin that normally follows the body down.
static func clear_saddle(c: DuelClip) -> void:
	var hit: DuelPose = DuelPose.new()
	var t: float = c.time_of(&"contact")
	# The clip adds swerve when played. Read the authored keys before that correction.
	for channel: StringName in [&"weapon", &"hand_r"]:
		for k: Array in c.tracks[channel]:
			if is_equal_approx(k[0], t):
				hit.set(channel, k[1])
			elif is_equal_approx(k[0], t + 0.34):
				k[1] = &"stay"
	c.glance_off(hit)


## Carry the withdrawal straight into the salute, without passing through guard.
static func finish(c: DuelClip, style: String) -> void:
	var t: float = c.time_of(&"contact")
	for channel: StringName in [&"weapon", &"hand_r", &"two_hand", &"head"]:
		if c.tracks.has(channel):
			var keys: Array = c.tracks[channel]
			while not keys.is_empty() and keys.back()[0] > t + 0.35:
				keys.pop_back()
	if style in [SPEAR, PIKE] and c.moments.has(&"pin"):
		c.key(t + 0.40, {&"hand_r": _at(-6, -0.78, 0.16, 0.60)})
	c.key(t + 0.47, {&"two_hand": 0.0, &"head": _v(10, 8, 0), &"hand_r": _at(-24, -0.74, 0.06, 0.34), &"weapon": _aim(-0.28, 0.78, 0.56, 0, -0.56, 0.78)})
	if style == HALBERD:
		c.key(t + 0.70, {&"hand_r": _v(-0.40, -0.22, 0.62), &"weapon": _aim(-0.34, 0.60, -0.72, 0, 0.72, 0.60)}, DuelClip.OUT)
	else:
		c.key(t + 0.68, {&"hand_r": _v(-0.62, -0.06, 0.56), &"weapon": _aim(-0.04, 1, 0.02, 0, 0, 1)}, DuelClip.OUT)
	c.at(&"salute", t + 0.98)


## The point is beaten aside: up and outwards, and the body has to follow it.
static func rebound(style: String, a: float) -> DuelClip:
	var both: bool = DuelStyles.two_hands(style)
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.30)
	c.key(0.10, {&"hand_r": _at(-20.0, -0.40, 0.16, 0.56), &"weapon": _aim(-0.30, 0.66, 0.80, 0.0, -0.8, 0.66), &"apart": 0.22}, DuelClip.OUT_HARD)
	c.key(0.12, {&"chest": _v(-8, -14, 5), &"head": _v(6, 2, 0), &"hips": _v(0, -0.07, a - 0.06), &"hips_rot": _v(0, -18, 0), &"stretch": 1.02}, DuelClip.OUT)
	c.step(&"foot_r", 0.01, 0.13, _v(-0.06, 0.0, a - 0.30), 0.03, DuelClip.OUT)
	c.step(&"foot_l", 0.0, 0.10, _v(0.02, 0.0, a + 0.16), 0.02, DuelClip.OUT)
	c.key(0.13, {&"foot_l_rot": _v(-6, 6, 0), &"foot_r_rot": _v(0, -48, 0)}, DuelClip.OUT)
	c.key(0.24, {&"hand_r": _at(-30.0, -0.40, -0.20, 0.20), &"weapon": _aim(-0.12, 0.44, 0.90)}, DuelClip.SMOOTH)
	_withdraw(c, 0.20, a, both)
	c.at(&"contact", 0.0).at(&"free", 0.44)
	return c


# ---------------------------------------------------------------------------
# Reactions: the bodies move as for every other weapon, only the hands and the shaft have their own way.
# ---------------------------------------------------------------------------

const HANDS: Array[StringName] = [&"hand_r", &"hand_l", &"weapon", &"shield", &"slide", &"two_hand", &"apart"]


## How long before the contact a long shaft starts to move out of the way of whoever comes in.
const CAUGHT_LEAD: float = 0.17


## Too late: the shaft comes up between the two, but not far enough.
static func caught(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.caught(DuelStyles.SWORD).without(HANDS)
	if DuelStyles.two_hands(style):
		# Let go with the front hand before turning the shaft away from the blow.
		c.key(0.16, {&"two_hand": 0.0, &"hand_l": _v(0.36, -0.30, 0.62)}, DuelClip.SMOOTH)
		c.key(0.17, {&"hand_r": _at(-4.0, -0.82, -0.42, 0.12), &"weapon": _aim(-0.68, 0.22, 0.72)}, DuelClip.SMOOTH)
	else:
		c.key(0.14, {&"hand_r": _at(-30.0, -0.80, -0.42, -0.20), &"weapon": _aim(-0.46, 0.84, -0.10, 0.0, 0.1, 1.0)}, DuelClip.OUT)
		c.key(0.14, _open(style), DuelClip.OUT)
	return DuelClips.stand_still(c, CAUGHT_LEAD + 0.05)


## The other hand thrown aside, with whatever it holds.
static func _open(style: String) -> Dictionary:
	if style == LANTERN:
		return {&"hand_l": _v(0.86, -0.20, 0.20)}
	return {&"hand_l": _v(0.52, -0.80, -0.44), &"shield": DuelPose.face(_v(0.80, 0.08, -0.60))}


static func flinch(style: String) -> DuelClip:
	var both: bool = DuelStyles.two_hands(style)
	var c: DuelClip = DuelClips.flinch(DuelStyles.SWORD).without(HANDS)
	# Knocked back over the near shoulder: the shaft gives way with the body and leaves the head free.
	c.key(0.09, {&"hand_r": _at(20.0, -0.72, -0.52, 0.16), &"weapon": _aim(-0.94, 0.20, -0.10), &"two_hand": 0.0, &"apart": 0.20}, DuelClip.OUT)
	c.key(0.16, {&"weapon": _aim(-0.96, 0.10, 0.22)}, DuelClip.SMOOTH)
	c.key(0.09, _open(SPEAR if both else style), DuelClip.OUT)
	c.key(0.28, {&"two_hand": 0.0}, DuelClip.HOLD)
	c.key(0.44, {&"two_hand": 1.0 if both else 0.0}, DuelClip.SMOOTH)
	c.key(0.30, {&"hand_r": _at(-12.0, -0.82, -0.42, 0.22), &"weapon": _aim(-0.24, 0.46, 0.86), &"apart": 0.26, &"hand_l": _v(0.25, -0.50, 0.62)}, DuelClip.SMOOTH)
	c.key(0.52, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"apart": null, &"two_hand": null}, DuelClip.SMOOTH)
	return c


## Hit by something that came flying: nobody stands close, so the shaft need not swing out of the way and stays up in
## front, leaning away from the head.
static func from_afar(brace: DuelClip, reaction: DuelClip) -> void:
	brace.without([&"weapon"])
	brace.key(0.14, {&"weapon": _aim(-0.40, 0.70, 0.60, 0.0, -0.6, 0.7)}, DuelClip.OUT)
	reaction.without([&"weapon"])
	reaction.key(0.10, {&"weapon": _aim(-0.52, 0.80, 0.30, 0.0, -0.3, 0.8)}, DuelClip.OUT)
	reaction.key(0.32, {&"weapon": _aim(-0.30, 0.72, 0.62, 0.0, -0.6, 0.7)}, DuelClip.SMOOTH)
	reaction.key(maxf(reaction.length - 0.02, 0.50), {&"weapon": null}, DuelClip.SMOOTH)


static func heavy_hit(style: String) -> DuelClip:
	var both: bool = DuelStyles.two_hands(style)
	var c: DuelClip = DuelClips.heavy_hit(DuelStyles.SWORD).without(HANDS)
	c.key(0.10, {&"hand_r": _at(20.0, -0.84, -0.30, 0.10), &"weapon": _aim(-0.72, 0.08, -0.68, 0.0, 1.0, 0.1), &"apart": 0.18, &"two_hand": 0.0}, DuelClip.OUT)
	c.key(0.10, _open(SPEAR if both else style), DuelClip.OUT)
	# The butt catches some of the weight.
	c.key(0.34, {&"hand_r": _at(-18.0, -0.62, -0.42, 0.10), &"weapon": _aim(-0.30, 0.80, 0.50, 0.0, -0.5, 0.8), &"hand_l": _v(0.45, -0.60, 0.55)}, DuelClip.SMOOTH)
	c.key(0.62, {&"hand_r": _at(-18.0, -0.56, -0.44, 0.10), &"weapon": _aim(-0.26, 0.72, 0.60, 0.0, -0.6, 0.7), &"two_hand": 1.0 if both else 0.0}, DuelClip.SMOOTH)
	c.key(0.92, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"apart": null, &"two_hand": null}, DuelClip.SMOOTH)
	return c


## On the shield as with every other weapon; otherwise on the shaft, held upright across the way.
static func block(with_shield: bool, style: String, up: float, across: float) -> DuelClip:
	var hit: float = DuelClips.BLOCK_LEAD
	var c: DuelClip = DuelClips.block(with_shield, DuelStyles.SWORD, up, across).without([&"hand_r", &"weapon", &"slide"])
	if with_shield:
		c.key(hit - 0.02, {&"slide": -0.04, &"hand_r": _at(-30.0, -0.88, -0.44, -0.30), &"weapon": _aim(-0.42, 0.84, -0.20, 0.0, 0.2, 1.0)}, DuelClip.OUT)
	else:
		var post: Vector3 = _at(-4.0, 0.16, -0.50, 0.96)
		c.key(hit - 0.02, {&"hand_r": post, &"weapon": _aim(-0.10, 0.97, 0.24, 0.0, -0.2, 1.0), &"apart": 0.26, &"slide": 0.0}, DuelClip.OUT)
		c.key(hit + 0.05, {&"hand_r": post * _v(1.0, 1.0, 0.88), &"weapon": _aim(-0.24, 0.96, 0.14, 0.0, -0.1, 1.0)}, DuelClip.OUT)
		if not DuelStyles.two_hands(style):
			c.without([&"hand_l"])
			c.key(hit, {&"hand_l": _v(0.70, -0.10, 0.10)}, DuelClip.OUT)
			c.key(hit + 0.44, {&"hand_l": null}, DuelClip.SMOOTH)
	c.key(hit + 0.24, {&"hand_r": _at(-30.0, -0.46, -0.50, 0.10), &"weapon": _aim(-0.10, 0.50, 0.86)}, DuelClip.SMOOTH)
	c.key(hit + 0.44, {&"hand_r": null, &"weapon": null, &"apart": null, &"slide": null}, DuelClip.SMOOTH)
	return c


static func dodge(style: String, more: float) -> DuelClip:
	var c: DuelClip = DuelClips.dodge(more, DuelStyles.SWORD).without(HANDS)
	if DuelStyles.two_hands(style):
		c.key(0.15, {&"slide": 0.06, &"hand_r": _at(-58.0, -0.96, -0.24, 0.12), &"weapon": _aim(-0.12, 0.96, -0.16, 0.0, 0.3, 0.9), &"apart": 0.24, &"two_hand": 0.0}, DuelClip.OUT)
	else:
		c.key(0.15, {&"hand_r": _at(-56.0, -0.62, -0.36, -0.40), &"weapon": _aim(-0.30, 0.86, -0.42, 0.0, 0.4, 0.9)}, DuelClip.OUT)
		c.key(0.14, {&"hand_l": _v(0.34, -0.42, 0.12), &"shield": DuelPose.face(_v(0.55, 0.1, 0.8))}, DuelClip.OUT)
	c.key(0.46, {&"hand_r": _at(-46.0, -0.90, -0.46, -0.14), &"weapon": _aim(-0.24, 0.70, 0.62)}, DuelClip.SMOOTH)
	c.key(0.74, {&"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"apart": null, &"slide": null, &"two_hand": null}, DuelClip.SMOOTH)
	return c


## The shaft falls beside the body and along it, so that neither lies on the other.
static func death(hard: bool, style: String) -> DuelClip:
	var c: DuelClip = DuelClips.death(hard, DuelStyles.SWORD).without([&"weapon", &"slide", &"two_hand", &"chest"])
	c.key(0.08, {&"two_hand": 0.0, &"slide": 0.0}, DuelClip.OUT)
	c.key(0.08, {&"chest": _v(-28, 30, -10)}, DuelClip.OUT)
	c.key(0.24, {&"chest": _v(-16, 12, -4)}, DuelClip.SMOOTH)
	c.key(0.42, {&"chest": _v(-6, 6, -3)}, DuelClip.SMOOTH)
	c.key(0.60, {&"chest": _v(-6, 2, 0)}, DuelClip.SMOOTH)
	c.key(0.67, {&"chest": _v(0, 2, 0)}, DuelClip.OUT)
	c.key(0.75, {&"chest": _v(-2, 2, 0)}, DuelClip.IN)
	c.key(0.12, {&"weapon": _aim(-0.90, -0.16, -0.24, 0.0, 1.0, 0.2)}, DuelClip.OUT)
	# Level: pointing up here, the shaft would swing over head and chest once more, on narrow shoulders most of all.
	c.key(0.30, {&"weapon": _aim(-0.78, 0.0, -0.48, 0.0, 1.0, 0.3)}, DuelClip.SMOOTH)
	c.key(0.54, {&"weapon": _aim(-0.62, 0.22, -0.72, 0.3, 0.8, 0.0)}, DuelClip.IN)
	c.key(0.62, {&"weapon": _aim(-0.34, 0.0, -0.94, 0.94, 0.0, -0.34)}, DuelClip.IN)
	c.key(0.65, {&"weapon": _aim(-0.32, 0.03, -0.94, 0.94, 0.0, -0.32)}, DuelClip.OUT)
	c.key(0.68, {&"weapon": _aim(-0.32, 0.0, -0.94, 0.94, 0.0, -0.32)}, DuelClip.IN)
	return c


static func victory(style: String) -> DuelClip:
	var c: DuelClip = DuelClips.victory(DuelStyles.SWORD).without(HANDS)
	match style:
		SPEAR:
			c.key(0.14, {&"slide": 0.0}, DuelClip.OUT)
			c.key(0.38, {&"hand_r": _v(-0.34, 0.92, 0.22), &"weapon": _aim(-0.24, 0.96, 0.10, 0.0, 0.0, 1.0), &"hand_l": _v(0.10, -0.42, 0.80), &"shield": DuelPose.face(_v(0.2, 0.1, 1))}, DuelClip.OVERSHOOT)
		HALBERD:
			# Thrown onto the shoulder.
			c.key(0.20, {&"hand_r": _v(-0.40, 0.10, 0.60), &"weapon": _aim(-0.20, 0.80, 0.56, 0.0, 0.56, -0.8), &"two_hand": 0.0, &"hand_l": _v(0.40, -0.60, 0.40)}, DuelClip.OUT)
			c.key(0.40, {&"hand_r": _v(-0.30, -0.22, 0.62), &"weapon": _aim(-0.34, 0.60, -0.72, 0.0, 0.72, 0.60), &"hand_l": _v(0.42, -0.72, 0.10)}, DuelClip.OVERSHOOT)
		_:
			# The butt set on the ground: it is over.
			c.key(0.20, {&"hand_r": _v(-0.72, 0.36, 0.44), &"weapon": _aim(-0.06, 0.99, 0.06, 0.0, 0.0, 1.0), &"two_hand": 0.0, &"hand_l": _v(0.40, -0.50, 0.40)}, DuelClip.OUT)
			c.key(0.20, {&"slide": 0.0}, DuelClip.SMOOTH)
			c.key(0.40, {&"slide": -0.65, &"hand_r": _v(-0.62, -0.06, 0.56), &"weapon": _aim(-0.02, 1.0, 0.02, 0.0, 0.0, 1.0), &"hand_l": _v(0.42, -0.72, 0.10) if style != LANTERN else _v(0.20, 0.50, 0.80)}, DuelClip.IN)
	return c
