class_name DuelPoleClips
extends RefCounted
## Performances with a long shaft: spear and shield, spear and lantern, lance in both hands, halberd, and the
## dragoon's leap. DuelClips hands over to these for every style that DuelStyles calls a pole.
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


## Level shaft whose point looks `turn` degrees to the left of the opponent, edge forward in the sweep to the left.
static func _level(turn: float, up: float) -> Quaternion:
	var way: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(turn))
	return DuelPose.aim(way + Vector3.UP * up, Vector3(1, 0, 0).rotated(Vector3.UP, deg_to_rad(turn)))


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

static func attack(style: String, crit: bool, a: float, rise: float, other: bool = false) -> DuelClip:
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
	match style:
		SPEAR, LANTERN:
			return _wheel(style, a, rise)
		HALBERD:
			return _mill(a, rise)
		DRAGOON:
			return _dive(a, rise)
		_:
			return _sweep(a, rise)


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


## Critical of the lance: coiled up behind the lance, then one great cut from the grass on the near side up through the
## opponent and out over the far shoulder, with both hands and the whole body behind it.
static func _sweep(a: float, rise: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 1.00)
	c.key(0.24, {&"hips": _v(-0.03, -0.15, -0.09), &"hips_rot": _v(12, -62, 0), &"stretch": 0.93}, DuelClip.OUT_HARD)
	c.key(0.27, {&"chest": _v(12, -36, 5), &"head": _v(-6, 44, 0)}, DuelClip.OUT_HARD)
	# Up and back over the shoulder, not across the picture.
	# First away from the chest, so that the shaft goes past it.
	c.key(0.06, {&"hand_r": _at(-30.0, -0.56, -0.30, 0.62), &"weapon": _level(-14.0, 1.10)}, DuelClip.OUT)
	c.key(0.14, {&"hand_r": _at(-76.0, -0.62, -0.42, -0.05), &"weapon": _level(-50.0, 1.50), &"apart": 0.20}, DuelClip.IN)
	c.key(0.28, {&"hand_r": _at(-98.0, -0.66, -0.36, 0.28), &"weapon": _level(-138.0, -0.10), &"apart": 0.11}, DuelClip.OUT)
	c.key(0.42, {&"hips": _v(-0.03, -0.17, -0.10), &"chest": _v(13, -40, 5), &"weapon": _level(-146.0, -0.14), &"foot_l_rot": &"stay"}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.42, 0.575, _v(0.05, 0.0, a + 0.21), 0.09, DuelClip.SMOOTH)
	c.key(0.53, {&"foot_l_rot": _v(-16, 16, 0)}, DuelClip.OUT)
	c.key(0.585, {&"foot_l_rot": _v(0, 24, 0)}, DuelClip.IN)
	c.key(0.50, {&"foot_r_rot": _v(38, -46, 0)}, DuelClip.IN)
	c.step(&"foot_r", 0.50, 0.68, _v(-0.08, 0.0, a - 0.20), 0.05, DuelClip.OUT)
	c.key(0.68, {&"foot_r_rot": _v(36, -12, 0)}, DuelClip.OUT)
	# The hips pull, the lance still trails.
	c.key(0.53, {&"hips": _v(-0.01, -0.12, a * 0.60), &"hips_rot": _v(12, -40, 0), &"stretch": 1.0}, DuelClip.IN)
	c.key(0.53, {&"chest": _v(12, -40, 3), &"head": _v(-4, 30, 0)}, DuelClip.LINEAR)
	c.key(0.53, {&"hand_r": _at(-80.0, -0.74, -0.46, 0.20), &"weapon": _level(-112.0, -0.16)}, DuelClip.IN)
	c.key(0.57, {&"hand_r": _at(-44.0, -0.66, -0.44, 0.52), &"weapon": _level(-64.0, 0.02 + rise * 0.5)}, DuelClip.LINEAR)
	c.key(0.61, {&"hips": _v(0, -0.12, a), &"hips_rot": _v(12, 16, 0), &"stretch": 0.97}, DuelClip.LINEAR)
	c.key(0.615, {&"chest": _v(8, 10, -4), &"head": _v(-4, -14, 0)}, DuelClip.IN)
	c.key(0.61, {&"hand_r": _at(26.0, -0.12, -0.26, 0.92), &"weapon": _level(-10.0, 0.0 + rise), &"apart": 0.12}, DuelClip.LINEAR)
	c.key(0.66, {&"hand_r": _at(46.0, 0.28, 0.10, 0.84), &"weapon": _level(26.0, 0.50 + rise)}, DuelClip.LINEAR)
	c.key(0.75, {&"hand_r": _at(66.0, 0.34, 0.34, 0.72), &"weapon": _level(44.0, 1.60), &"chest": _v(2, 34, -6), &"hips_rot": _v(8, 30, 0), &"hips": _v(0.02, -0.09, a + 0.05)}, DuelClip.OUT_HARD)
	c.key(0.94, {&"hand_r": _at(66.0, 0.34, 0.30, 0.70), &"weapon": _level(48.0, 1.66), &"chest": _v(3, 33, -6), &"hips": _v(0.02, -0.09, a + 0.04)}, DuelClip.SMOOTH)
	c.key(1.08, {&"weapon": _level(20.0, 0.30), &"hand_r": _at(0.0, -0.20, -0.40, 0.40), &"apart": 0.26}, DuelClip.SMOOTH)
	_withdraw(c, 0.97, a, true)
	c.at(&"gather", 0.0).at(&"push", 0.50).at(&"swing", 0.50).at(&"land", 0.575).at(&"contact", 0.61).at(&"free", 1.20)
	return c


## Critical behind a shield: a full turn on the front foot, the spear trailing at arm's length and cutting round.
static func _wheel(style: String, a: float, rise: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 1.06)
	c.key(0.24, {&"hips": _v(-0.02, -0.13, -0.08), &"hips_rot": _v(12, -56, 0), &"stretch": 0.94}, DuelClip.OUT_HARD)
	c.key(0.26, {&"chest": _v(10, -32, 4), &"head": _v(-4, 44, 0)}, DuelClip.OUT_HARD)
	c.key(0.27, {&"hand_r": _at(-88.0, -0.62, -0.42, -0.55), &"weapon": _level(-150.0, 0.02), &"slide": -0.12}, DuelClip.OUT)
	c.key(0.26, {&"hand_l": _v(-0.10, -0.10, 0.98), &"shield": DuelPose.face(_v(0.05, 0.08, 1))}, DuelClip.OUT)
	c.key(0.36, {&"hips": _v(-0.02, -0.14, -0.09), &"weapon": _level(-156.0, 0.0)}, DuelClip.SMOOTH)
	# Round to the left: right foot, left foot, and in.
	c.step(&"foot_r", 0.36, 0.51, _v(0.12, 0.0, a * 0.24), 0.06)
	c.key(0.36, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.51, {&"foot_r_rot": _v(0, 140, 0)}, DuelClip.SMOOTH)
	c.step(&"foot_l", 0.46, 0.625, _v(0.02, 0.0, a + 0.18), 0.09)
	c.key(0.46, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.625, {&"foot_l_rot": _v(0, 364, 0)}, DuelClip.SMOOTH)
	c.key(0.56, {&"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.step(&"foot_r", 0.56, 0.70, _v(-0.06, 0.0, a - 0.20), 0.09)
	c.key(0.70, {&"foot_r_rot": _v(32, 330, 0)}, DuelClip.SMOOTH)
	c.key(0.47, {&"hips": _v(0.02, -0.08, a * 0.02 - 0.05), &"hips_rot": _v(6, 60, 0), &"stretch": 1.0}, DuelClip.IN)
	c.key(0.57, {&"hips": _v(0.02, -0.08, a * 0.52), &"hips_rot": _v(4, 236, 0)}, DuelClip.LINEAR)
	c.key(0.665, {&"hips": _v(0, -0.12, a), &"hips_rot": _v(12, 372, 0), &"stretch": 0.95}, DuelClip.LINEAR)
	c.key(0.46, {&"chest": _v(4, -14, 0), &"head": _v(0, 14, 0)}, DuelClip.SMOOTH)
	c.key(0.60, {&"chest": _v(2, -24, 0), &"head": _v(0, 20, 0)}, DuelClip.SMOOTH)
	c.key(0.67, {&"chest": _v(10, 16, -4), &"head": _v(-4, -18, 0)}, DuelClip.IN)
	# A long spear has to stand steeper, or its point reaches the opponent during the turn.
	# Hand and shaft are given for a body that turns with them.
	c.key(0.47, {&"hand_r": _v(-0.66, -0.30, -0.16), &"weapon": _level(-60.0, 1.25)}, DuelClip.IN)
	c.key(0.52, {&"hand_r": _v(-0.72, -0.22, -0.10), &"weapon": _level(40.0, 1.30)}, DuelClip.LINEAR)
	c.key(0.57, {&"hand_r": _v(-0.92, -0.16, 0.00), &"weapon": _level(140.0, -0.04)}, DuelClip.LINEAR)
	c.key(0.62, {&"hand_r": _v(-0.90, -0.12, 0.20), &"weapon": _level(256.0, -0.02 + rise * 0.6)}, DuelClip.LINEAR)
	c.key(0.665, {&"hand_r": _at(28.0, -0.06, -0.06, 0.98), &"weapon": _level(357.0, -0.02 + rise)}, DuelClip.LINEAR)
	c.key(0.72, {&"hand_r": _at(44.0, 0.44, -0.06, 0.84), &"weapon": _level(418.0, 0.04 + rise)}, DuelClip.LINEAR)
	c.key(0.80, {&"hand_r": _at(56.0, 0.72, 0.06, 0.52), &"weapon": _level(456.0, 0.18), &"chest": _v(12, 30, -4), &"hips": _v(0, -0.13, a + 0.04), &"hand_l": _v(0.70, -0.40, -0.10), &"shield": DuelPose.face(_v(1, 0.1, 0.2))}, DuelClip.OUT_HARD)
	c.key(0.98, {&"hand_r": _at(56.0, 0.70, 0.04, 0.50), &"weapon": _level(460.0, 0.18), &"chest": _v(11, 29, -4), &"hips": _v(0, -0.12, a + 0.04)}, DuelClip.SMOOTH)
	c.key(0.981, {&"hips_rot": _v(12, 12, 0), &"foot_l_rot": _v(0, 4, 0), &"foot_r_rot": _v(32, -30, 0)}, DuelClip.HOLD)
	c.key(1.10, {&"weapon": _level(395.0, 0.30), &"hand_r": _at(10.0, -0.30, -0.10, 0.60)}, DuelClip.SMOOTH)
	_withdraw(c, 1.00, a, false)
	c.at(&"gather", 0.0).at(&"whirl", 0.44).at(&"push", 0.46).at(&"swing", 0.51).at(&"land", 0.625).at(&"contact", 0.665).at(&"free", 1.24)
	return c


## Critical of the halberd: a great wheel beside the body, back, down and up again, and the blade falls from the top of it.
static func _mill(a: float, rise: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 1.16)
	c.key(0.22, {&"hips": _v(0.0, -0.09, -0.02), &"hips_rot": _v(12, -30, 0), &"chest": _v(10, -8, 0), &"head": _v(-4, 6, 0), &"stretch": 0.95}, DuelClip.OUT)
	c.key(0.22, {&"hand_r": _at(-38.0, -0.40, -0.40, 0.20), &"weapon": _aim(-0.16, -0.36, 0.93, 0.0, 0.93, 0.36), &"apart": -0.16, &"slide": -0.16}, DuelClip.OUT)
	# Up, over, back and round: the edge leads all the way.
	c.key(0.32, {&"hand_r": _at(-40.0, -0.34, 0.50, 0.50), &"weapon": _aim(-0.16, 0.80, 0.58, 0.0, 0.58, -0.80), &"hips": _v(0.0, -0.01, -0.05), &"hips_rot": _v(-6, -34, 0), &"chest": _v(-8, -14, 0), &"stretch": 1.05}, DuelClip.IN)
	c.key(0.39, {&"hand_r": _at(-60.0, -0.78, 0.46, -0.10), &"weapon": _aim(-0.24, 0.40, -0.88, 0.0, -0.88, -0.40), &"head": _v(2, 20, 0)}, DuelClip.LINEAR)
	c.key(0.46, {&"hand_r": _at(-70.0, -0.54, -0.12, -0.16), &"weapon": _aim(-0.26, -0.26, -0.92, 0.0, -0.92, 0.26), &"hips_rot": _v(6, -48, 0), &"chest": _v(6, -26, 4), &"hips": _v(0.0, -0.09, a * 0.10), &"slide": -0.32}, DuelClip.LINEAR)
	c.key(0.53, {&"hand_r": _at(-50.0, -0.52, -0.08, 0.24), &"weapon": _aim(-0.34, -0.30, 0.88, 0.0, 0.88, 0.30), &"slide": -0.32}, DuelClip.LINEAR)
	c.key(0.60, {&"hand_r": _at(-40.0, -0.62, 0.46, 0.40), &"weapon": _aim(-0.24, 0.90, 0.40, 0.0, 0.40, -0.90), &"apart": -0.20, &"slide": -0.18}, DuelClip.LINEAR)
	# The leap under the falling blade.
	c.step(&"foot_l", 0.50, 0.70, _v(0.04, 0.0, a + 0.17), 0.15, DuelClip.SMOOTH)
	c.key(0.50, {&"foot_l_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.62, {&"foot_l_rot": _v(-20, 4, 0)}, DuelClip.OUT)
	c.key(0.705, {&"foot_l_rot": _v(0, 6, 0)}, DuelClip.IN)
	c.key(0.57, {&"foot_r_rot": _v(48, -50, 0)}, DuelClip.IN)
	c.step(&"foot_r", 0.53, 0.77, _v(-0.07, 0.0, a - 0.17), 0.10, DuelClip.OUT)
	c.key(0.77, {&"foot_r_rot": _v(32, -36, 0)}, DuelClip.OUT)
	c.key(0.60, {&"hips": _v(0, 0.07, a * 0.55), &"hips_rot": _v(-10, -34, 0), &"chest": _v(-14, -18, 0), &"head": _v(12, 20, 0), &"stretch": 1.09}, DuelClip.SMOOTH)
	c.key(0.66, {&"hand_r": _at(-40.0, -0.24, 1.08, 0.22), &"weapon": _aim(-0.16, 0.70, -0.70, 0.0, 0.70, 0.70), &"apart": -0.22, &"slide": -0.12}, DuelClip.LINEAR)
	c.key(0.67, {&"hips": _v(0, 0.05, a * 0.84), &"chest": _v(-20, -12, 0)}, DuelClip.LINEAR)
	c.key(0.715, {&"hand_r": _v(0.02, 0.96, 0.55), &"weapon": _aim(-0.05, 0.96, 0.14, 0.0, -0.14, 0.96)}, DuelClip.IN)
	c.key(0.745, {&"hips": _v(0, -0.12, a), &"hips_rot": _v(24, 4, 0), &"stretch": 0.90}, DuelClip.IN)
	c.key(0.75, {&"chest": _v(18, 6, 0), &"head": _v(-12, -6, 0)}, DuelClip.IN)
	c.key(0.745, {&"hand_r": _v(0.08, 0.52, 0.98), &"weapon": _aim(0.0, 0.46 + minf(rise, 0.0) * 0.22, 0.89, 0.0, -0.89, 0.46)}, DuelClip.LINEAR)
	c.key(0.79, {&"hand_r": _v(0.12, -0.40, 0.98), &"weapon": _aim(-0.04, -0.40, 0.91, 0.0, -0.91, -0.40)}, DuelClip.LINEAR)
	c.key(0.86, {&"hand_r": _v(0.10, -0.62, 0.88), &"weapon": _aim(-0.06, -0.40, 0.91, 0.0, -0.91, -0.40), &"chest": _v(32, 6, 0), &"hips": _v(0, -0.14, a + 0.04)}, DuelClip.OUT_HARD)
	c.key(1.08, {&"chest": _v(29, 6, 0), &"hips": _v(0, -0.13, a + 0.04), &"stretch": 0.97}, DuelClip.SMOOTH)
	c.key(1.20, {&"hand_r": _at(-30.0, -0.20, -0.40, 0.30), &"weapon": _aim(0.0, -0.16, 1.0), &"apart": -0.12, &"slide": -0.08}, DuelClip.SMOOTH)
	_withdraw(c, 1.10, a, true)
	c.at(&"gather", 0.0).at(&"whirl", 0.34).at(&"push", 0.54).at(&"swing", 0.66).at(&"land", 0.70).at(&"contact", 0.745).at(&"lift", 1.08).at(&"free", 1.34)
	return c


## The dragoon's leap: out of a deep crouch high into the air, over, and down with the whole weight on the point.
static func _dive(a: float, rise: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = true
	c.face(&"effort").face(&"normal", 1.34)
	c.key(0.26, {&"hips": _v(0, -0.21, -0.07), &"hips_rot": _v(26, -30, 0), &"chest": _v(22, -14, 0), &"head": _v(-26, 4, 0), &"stretch": 0.88}, DuelClip.OUT_HARD)
	c.key(0.26, {&"hand_r": _at(-44.0, -0.40, -0.50, -0.46), &"weapon": _aim(-0.10, 0.30, 0.95), &"apart": 0.28}, DuelClip.OUT)
	c.key(0.36, {&"hips": _v(0, -0.225, -0.06), &"stretch": 0.86}, DuelClip.SMOOTH)
	# Up, knees drawn in, the spear lifted over the shoulder.
	c.step(&"foot_l", 0.42, 0.955, _v(0.03, 0.0, a + 0.14), 1.02, DuelClip.LINEAR)
	c.step(&"foot_r", 0.44, 0.975, _v(-0.06, 0.0, a - 0.14), 1.14, DuelClip.LINEAR)
	c.key(0.42, {&"foot_l_rot": _v(40, 6, 0), &"foot_r_rot": _v(52, -58, 0)}, DuelClip.IN)
	c.key(0.45, {&"hips": _v(0, 0.10, a * 0.06), &"hips_rot": _v(4, -20, 0), &"chest": _v(-6, -8, 0), &"head": _v(-8, 0, 0), &"stretch": 1.16}, DuelClip.IN)
	c.key(0.47, {&"hand_r": _at(-28.0, -0.44, 0.10, 0.40), &"weapon": _aim(-0.10, 0.52, 0.85)}, DuelClip.IN)
	c.key(0.66, {&"hips": _v(0, 0.80, a * 0.44), &"hips_rot": _v(-14, -30, 0), &"chest": _v(-20, -16, 0), &"head": _v(30, 14, 0), &"stretch": 1.02}, DuelClip.OUT)
	c.key(0.62, {&"foot_l_rot": _v(40, 6, 0), &"foot_r_rot": _v(76, -40, 0)}, DuelClip.SMOOTH)
	# Over: at the top of the leap both hands take the shaft in the middle and the point turns down.
	c.key(0.66, {&"hand_r": _at(-46.0, -0.40, 0.80, -0.30), &"weapon": _aim(-0.06, 0.05, 1.0), &"apart": -0.14, &"slide": -0.26}, DuelClip.SMOOTH)
	c.key(0.76, {&"hips": _v(0, 1.02, a * 0.70), &"hips_rot": _v(16, -20, 0), &"chest": _v(-4, -14, 0), &"head": _v(24, 12, 0)}, DuelClip.LINEAR)
	c.key(0.76, {&"hand_r": _at(-34.0, -0.14, 0.86, 0.10), &"weapon": _aim(0.0, -0.76 + rise, 0.70), &"apart": -0.20, &"slide": -0.40}, DuelClip.SMOOTH)
	# Down with everything.
	c.key(0.80, {&"foot_l_rot": _v(46, 6, 0), &"foot_r_rot": _v(80, -40, 0)}, DuelClip.LINEAR)
	c.key(0.86, {&"hips": _v(0, 0.68, a), &"hips_rot": _v(32, -2, 0), &"stretch": 1.08}, DuelClip.IN)
	c.key(0.86, {&"chest": _v(18, 4, 0), &"head": _v(-6, -8, 0), &"hand_r": _at(2.0, 0.24, -0.06, 0.94), &"weapon": _aim(0.02, -0.80 + rise, 0.68)}, DuelClip.IN)
	c.key(0.955, {&"foot_l_rot": _v(0, 8, 0), &"foot_r_rot": _v(44, -36, 0)}, DuelClip.LINEAR)
	c.key(0.965, {&"hips": _v(0, -0.17, a + 0.03), &"hips_rot": _v(22, 0, 0), &"stretch": 0.88, &"hand_r": _at(4.0, 0.12, 0.02, 0.72), &"weapon": _aim(0.02, -0.72, 0.72), &"chest": _v(20, 4, 0)}, DuelClip.LINEAR)
	c.key(1.12, {&"hips": _v(0, -0.15, a + 0.06), &"stretch": 0.95, &"chest": _v(22, 4, 0), &"hand_r": _at(0.0, 0.06, 0.04, 0.62), &"weapon": _aim(0.02, -0.68, 0.76)}, DuelClip.SMOOTH)
	# And away again in one long spring backwards.
	c.key(1.25, {&"hips": _v(0, -0.18, a), &"hips_rot": _v(14, -8, 0), &"hand_r": _at(-20.0, -0.28, -0.34, 0.20), &"weapon": _aim(0.05, 0.05, 1.0), &"apart": -0.12, &"slide": -0.40}, DuelClip.SMOOTH)
	c.step(&"foot_l", 1.24, 1.50, null, 0.16)
	c.step(&"foot_r", 1.22, 1.46, null, 0.14)
	c.key(1.26, {&"foot_l_rot": _v(24, 6, 0)}, DuelClip.IN)
	c.key(1.22, {&"foot_l_rot": &"stay", &"foot_r_rot": &"stay"}, DuelClip.HOLD)
	c.key(1.48, {&"foot_l_rot": null, &"foot_r_rot": null}, DuelClip.SMOOTH)
	c.key(1.36, {&"hips": _v(0, 0.05, a * 0.42), &"hips_rot": _v(2, -26, 0), &"chest": _v(4, -14, 0), &"stretch": 1.05}, DuelClip.LINEAR)
	c.key(1.50, {&"hips": _v(0, -0.13, -0.05), &"hips_rot": null, &"stretch": 0.93, &"chest": null, &"head": null}, DuelClip.OUT)
	c.key(1.52, {&"hand_r": null, &"weapon": null, &"apart": null, &"slide": null, &"two_hand": null}, DuelClip.SMOOTH)
	c.key(1.66, {&"hips": null, &"stretch": null}, DuelClip.SMOOTH)
	c.at(&"gather", 0.0).at(&"push", 0.44).at(&"whirl", 0.45).at(&"swing", 0.77).at(&"contact", 0.86).at(&"land", 0.955).at(&"lift", 1.05).at(&"free", 1.44)
	return c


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
