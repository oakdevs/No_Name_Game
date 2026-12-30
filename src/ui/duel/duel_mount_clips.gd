class_name DuelMountClips
extends RefCounted
## The movements of a lancer on horseback, animal and rider in one clip. See DuelRidePose for the channels.
##
## The horse charges with the lance couched, slides to a halt, wheels round on its haunches, canters home and wheels back
## into the guard. All distances come from `a`, where the body of the horse is at the contact.

const STRIDE: float = DuelMount.STRIDE
## In guard the horse stands a little across, the near side with the lance open to the picture.
const YAW: float = 14.0
## It wheels round through the picture's side, away from the head of the other horse: facing home it has turned by this much.
const ABOUT: float = -180.0
## Metres per second in the charge and on the way home, for a short way and for one across the whole stage.
const SPEED: Vector2 = Vector2(3.4, 4.6)
const SPEED_HOME: Vector2 = Vector2(5.2, 6.8)
const WHEEL: float = 0.25
## Up to this way home the horse trots, a canter would have no room.
const TROT: float = 1.10
const SPEED_TROT: float = 2.9
## Part of the stride in which the lance arrives: stretched out over the leading foreleg; and in which it is back home.
const PHASE: float = 0.60
const HOMECOMING: float = 0.60
## What the horse still covers from the contact to the halt.
const RUN_OUT: float = 0.19
## The charge passes the target on the near side by this many degrees.
const COURSE: float = -3.2
## With a sword it passes on the far side instead, so far from the target's middle: someone on foot, someone on a horse.
const BESIDE: Vector2 = Vector2(0.50, 0.64)
const CAUGHT_LEAD: float = 0.20
## How far the horse shifts to the far side, so that a blow at the rider does not end in its shoulder.
const ASIDE: float = 0.08
## How far the horse bends neck and poll to duck under a sword.
const DUCK: Vector2 = Vector2(48.0, 6.0)
const LEGS: Array[String] = DuelMount.LEGS
const PLACE: Dictionary = {"fl": Vector3(0.089, 0, 0.345), "fr": Vector3(-0.089, 0, 0.345), "hl": Vector3(0.097, 0, -0.242), "hr": Vector3(-0.097, 0, -0.242)}


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _aim(x: float, y: float, z: float) -> Quaternion:
	return DuelPose.aim(Vector3(x, y, z), Vector3(0.0, -z, y + 0.001))


## Where a hoof belongs when the horse stands at `at`, turned by `yaw`; `more` moves it in the horse's own space.
static func _hoof(leg: String, yaw: float, at: Vector3 = Vector3.ZERO, more: Vector3 = Vector3.ZERO) -> Vector3:
	return at * Vector3(1, 0, 1) + Vector3(0, more.y, 0) + (PLACE[leg] + more * Vector3(1, 0, 1)).rotated(Vector3.UP, deg_to_rad(yaw)) - PLACE[leg]


static func _all_hooves(yaw: float, at: Vector3 = Vector3.ZERO, fore: Vector3 = Vector3.ZERO, hind: Vector3 = Vector3.ZERO) -> Dictionary:
	var out: Dictionary = {}
	for leg: String in LEGS:
		out[StringName("hoof_" + leg)] = _hoof(leg, yaw, at, fore if leg.begins_with("f") else hind)
	return out


static func _step(c: DuelClip, leg: String, from: float, to: float, target: Vector3, height: float = 0.07) -> void:
	c.step(StringName("hoof_" + leg), from, to, target, height, DuelClip.SMOOTH)


## A foreleg in the air while the trunk is reared by `pitch` degrees: `own` is the place of the hoof in the unreared horse.
static func _reared(leg: String, pitch: float, own: Vector3, yaw: float = YAW, at: Vector3 = Vector3.ZERO) -> Vector3:
	var side: float = signf(PLACE[leg].x)
	var q: Vector3 = DuelMount.HAUNCH + (Vector3(absf(own.x) * side, own.y, own.z) - DuelMount.HAUNCH).rotated(Vector3.RIGHT, deg_to_rad(-pitch))
	q = q.rotated(Vector3.UP, deg_to_rad(yaw)) + at
	return q - PLACE[leg]


static func guard(style: String, time: float, p: DuelPose) -> void:
	var r: DuelRidePose = p as DuelRidePose
	if r == null:
		# An ordinary pose gets what it has channels for: the rider without the horse.
		r = DuelRidePose.new()
		guard(style, time, r)
		p.copy_from(r)
		return
	var breath: float = sin(time * TAU / 2.6)
	var slow: float = sin(time * TAU / 5.7 + 0.8)
	r.seat = 1.0
	r.hips = _v(0.0, 0.0025 * breath, 0.0)
	r.hips_rot = _v(0.0, -YAW * 0.35, 0.0)
	r.chest = _v(2.0 + 0.9 * breath, -YAW * 0.35, 0.0)
	r.head = _v(0.6 * breath, -4.0 + 2.0 * slow, 0.0)
	r.gaze = 0.7
	r.hand_r = _v(-0.62, -0.60 + 0.012 * breath, 0.46)
	r.weapon = _aim(-0.02, 0.84 + 0.012 * breath, 0.54)
	if style == DuelStyles.RIDER_SWORD:
		r.hand_r = _v(-0.50, -0.62 + 0.012 * breath, 0.52)
		r.weapon = _aim(-0.10, 0.90 + 0.012 * breath, 0.36)
	r.hand_l = _v(0.14, -0.54 + 0.010 * breath, 0.48)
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
	# The horse: breathes, shifts its weight, plays with the ears, swishes the tail and paws the ground now and then.
	var paw: float = fmod(time + 1.2, 7.4)
	var up: float = smoothstep(3.0, 3.25, paw) * (1.0 - smoothstep(3.95, 4.15, paw))
	var scrape: float = up * sin(clampf((paw - 3.25) / 0.70, 0.0, 1.0) * TAU * 1.5)
	r.ride = _v(0.004 * slow, -0.0035 + 0.0035 * breath, -0.012 * up)
	r.ride_rot = _v(-1.2 * up, YAW + 0.5 * slow, 0.5 * slow)
	r.loin = 1.5 * breath
	r.neck = _v(3.0 + 1.6 * breath + 5.0 * up, -YAW * 0.5 + 3.0 * slow, 0.0)
	r.poll = _v(1.2 * breath + 4.0 * up, 0.0, 0.0)
	r.jaw = 0.0
	r.ears = 0.10 + 0.22 * smoothstep(0.90, 1.0, sin(time * 1.9 + 0.4)) + 0.30 * smoothstep(0.93, 1.0, sin(time * 1.13 + 2.0))
	var swish: float = pow(maxf(0.0, sin(time * TAU / 4.6)), 3.0)
	r.tail = _v(4.0 * swish, 26.0 * swish * sin(time * TAU / 1.15), 0.0)
	r.gait = 0.0
	r.run = 0.0
	for leg: String in LEGS:
		r.set(StringName("hoof_" + leg), _hoof(leg, YAW))
	r.hoof_fr = _hoof("fr", YAW, Vector3.ZERO, _v(0.0, 0.17 * up + 0.045 * scrape, 0.10 * up - 0.085 * scrape))


# ---------------------------------------------------------------------------
# Charge
# ---------------------------------------------------------------------------

static func attack(style: String, crit: bool, a: float, rise: float = 0.0) -> DuelClip:
	var sword: bool = style == DuelStyles.RIDER_SWORD
	return _rearing_charge(a, rise, sword) if crit else _charge(a, rise, sword)


## The line of the charge, in degrees from straight ahead. With a sword it depends on how far away the target is: only
## someone on a horse stands so far off.
static func _course(sword: bool, a: float) -> float:
	if not sword:
		return COURSE
	return rad_to_deg(atan2(lerpf(BESIDE.x, BESIDE.y, _on_horseback(a)), maxf(a, 0.6)))


## 1 if the target is so far away that it must be on a horse, 0 if it stands on its own feet.
static func _on_horseback(a: float) -> float:
	return smoothstep(2.15, 2.55, a)


## Gathers on the haunches, one long leap into the gallop, and the lance arrives with the whole weight behind it.
static func _charge(a: float, rise: float, sword: bool) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = not sword
	c.face(&"effort")
	c.key(0.20, {&"ride": _v(0.0, -0.030, -0.13), &"ride_rot": _v(-10, 5, 0), &"loin": 13.0, &"neck": _v(-7, -2, 0), &"poll": _v(9, 0, 0), &"ears": 0.45, &"tail": _v(10, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.20, {&"hips": _v(0, 0.0, -0.015), &"hips_rot": _v(2, 0, 0), &"chest": _v(4, 4, 0), &"head": _v(-2, -4, 0), &"hand_l": _v(0.12, -0.56, 0.42)}, DuelClip.SMOOTH)
	_gather(c, 0.18)
	_step(c, "fr", 0.06, 0.20, _hoof("fr", YAW, _v(0, 0, -0.06)), 0.10)
	_gallop(c, 0.20, -0.13, a)
	var tc: float = _arrival(0.20, -0.13, a)
	if sword:
		_cut(c, 0.10, 0.40, tc)
	else:
		_couch(c, 0.10, 0.44, tc, rise)
	_veer(c, 0.20, _run_out(c, tc, a, false, sword), _course(sword, a))
	return c


## The hind hooves step under the body: it may still have been on its way back from a dodge.
static func _gather(c: DuelClip, until: float) -> void:
	_step(c, "hr", 0.0, until * 0.60, _hoof("hr", YAW, Vector3.ZERO, _v(0, 0, 0.03)), 0.045)
	_step(c, "hl", until * 0.45, until, _hoof("hl", YAW, Vector3.ZERO, _v(0, 0, 0.03)), 0.045)


## The horse rears to its full height, neighs and beats the air, comes down and charges out of the plunge.
static func _rearing_charge(a: float, rise: float, sword: bool) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.thrust = not sword
	c.face(&"effort")
	c.key(0.15, {&"ride": _v(0.0, -0.045, -0.05), &"ride_rot": _v(-7, 9, 0), &"loin": 14.0, &"neck": _v(6, -4, 0), &"poll": _v(12, 0, 0), &"ears": 0.3}, DuelClip.SMOOTH)
	c.key(0.15, {&"hips_rot": _v(5, 0, 0), &"chest": _v(8, 0, 0), &"head": _v(2, 0, 0), &"hand_r": _v(-0.62, -0.72, 0.30), &"weapon": _aim(-0.06, 0.72, 0.60)}, DuelClip.SMOOTH)
	_gather(c, 0.17)
	# Up, a moment of balance, and down.
	c.key(0.46, {&"ride": _v(0.0, -0.010, -0.02), &"ride_rot": _v(-47, 7, 0), &"loin": 8.0, &"neck": _v(-3, 6, 0), &"poll": _v(-8, 0, 0), &"ears": 0.15, &"jaw": 17.0, &"tail": _v(-14, 0, 0)}, DuelClip.OUT)
	c.key(0.60, {&"ride": _v(0.0, -0.012, -0.02), &"ride_rot": _v(-49, 5, 0), &"loin": 9.0, &"neck": _v(3, 6, 0), &"poll": _v(8, 0, 0), &"jaw": 12.0}, DuelClip.SMOOTH)
	c.key(0.76, {&"ride": _v(0.0, -0.030, 0.03), &"ride_rot": _v(-8, 1, 0), &"loin": 12.0, &"neck": _v(4, 0, 0), &"poll": _v(4, 0, 0), &"ears": 0.6, &"jaw": 2.0, &"tail": _v(14, 0, 0)}, DuelClip.IN)
	c.key(0.46, {&"hips": _v(0, 0.01, 0.01), &"hips_rot": _v(8, 0, 0), &"chest": _v(4, -16, 0), &"head": _v(-2, -8, 0), &"hand_l": _v(0.36, -0.44, 0.54)}, DuelClip.OUT)
	c.key(0.50, {&"hand_r": _v(-0.74, 0.50, -0.05), &"weapon": _aim(-0.08, 0.62, 0.78)}, DuelClip.OUT)
	c.key(0.61, {&"hand_r": _v(-0.72, 0.54, -0.12), &"weapon": _aim(-0.08, 0.55, 0.84)}, DuelClip.SMOOTH)
	c.key(0.76, {&"hips": _v(0, 0.02, 0.0), &"hips_rot": _v(4, 0, 0), &"chest": _v(12, 6, 0), &"head": _v(-6, -4, 0)}, DuelClip.IN)
	for leg: String in ["fl", "fr"]:
		var late: float = 0.0 if leg == "fr" else 0.045
		var name: StringName = StringName("hoof_" + leg)
		c.key(0.15 + late, {name: &"stay"}, DuelClip.HOLD)
		c.key(0.33 + late, {name: _reared(leg, 28.0, _v(0.085, 0.27, 0.40))}, DuelClip.OUT)
		c.key(0.45 + late, {name: _reared(leg, 46.0, _v(0.090, 0.40, 0.37))}, DuelClip.SMOOTH)
		c.key(0.54 + late, {name: _reared(leg, 49.0, _v(0.090, 0.29, 0.50))}, DuelClip.SMOOTH)
		c.key(0.60 + late, {name: _reared(leg, 49.0, _v(0.090, 0.40, 0.36))}, DuelClip.SMOOTH)
		c.key(0.71 + late, {name: _reared(leg, 20.0, _v(0.085, 0.16, 0.46), 0.0)}, DuelClip.IN)
	c.at(&"whirl", 0.40)
	_gallop(c, 0.72, 0.02, a)
	var tc: float = _arrival(0.72, 0.02, a)
	if sword:
		_cut(c, 0.64, 0.84, tc)
	else:
		_couch(c, 0.64, 0.90, tc, rise)
	_veer(c, 0.72, _run_out(c, tc, a, true, sword), _course(sword, a))
	return c


static func _speed(range_: Vector2, way: float) -> float:
	return lerpf(range_.x, range_.y, smoothstep(1.4, 2.5, way))


## When a gallop that starts at `t` from `from` has the horse at `a`.
static func _arrival(t: float, from: float, a: float) -> float:
	var speed: float = _speed(SPEED, a)
	return t + 0.17 + maxf(a - from - 0.5 * speed * 0.17, 0.12) / speed


## From the leap at `t` to the contact. `run` goes along with the ground covered, so that the hooves hold.
static func _gallop(c: DuelClip, t: float, from: float, a: float) -> void:
	var tc: float = _arrival(t, from, a)
	var leap: float = 0.5 * _speed(SPEED, a) * 0.17
	var at_contact: float = (3.0 + PHASE) * STRIDE
	c.key(t, {&"run": at_contact - (a - from), &"gait": 0.0}, DuelClip.HOLD)
	c.key(t, {&"ride": _v(0.0, -0.030, from)}, DuelClip.SMOOTH)
	c.key(t + 0.17, {&"ride": _v(0.0, 0.0, from + leap), &"run": at_contact - (a - from) + leap}, DuelClip.IN)
	c.key(tc, {&"ride": _v(0.0, 0.0, a), &"run": at_contact}, DuelClip.LINEAR)
	c.key(t + 0.22, {&"gait": 1.0}, DuelClip.LINEAR)
	c.key(t + 0.18, {&"ride_rot": Vector3.ZERO, &"loin": 0.0, &"neck": _v(2, 0, 0), &"poll": Vector3.ZERO, &"tail": _v(8, 0, 0)}, DuelClip.SMOOTH)
	c.key(tc, {&"ears": 0.75, &"jaw": 5.0, &"neck": _v(7, 5, 0)}, DuelClip.SMOOTH)
	c.at(&"push", t + 0.03)


## The lance comes down along the horse's neck and under the arm; at the contact arm and shoulders push it home.
static func _couch(c: DuelClip, from: float, down: float, tc: float, rise: float) -> void:
	var slope: float = -0.04 + rise
	down = minf(down, tc - 0.16)
	c.key(from, {&"weapon": &"stay", &"hand_r": &"stay"}, DuelClip.HOLD)
	c.key(down, {&"weapon": _aim(0.04, slope + 0.05, 1.0), &"hand_r": _v(-0.42, -0.52, 0.14)}, DuelClip.SMOOTH)
	c.key(down, {&"hips": _v(0, 0.022, 0.03), &"hips_rot": _v(13, 0, 0), &"chest": _v(12, 8, 0), &"head": _v(-10, -8, 0), &"hand_l": _v(0.12, -0.56, 0.66), &"shield": DuelPose.face(_v(0.62, 0.0, 0.78))}, DuelClip.SMOOTH)
	c.key(tc - 0.08, {&"weapon": _aim(0.14, slope, 1.0), &"hand_r": _v(-0.44, -0.52, -0.34), &"chest": _v(12, 0, 0), &"hips_rot": _v(12, 0, 0)}, DuelClip.SMOOTH)
	c.key(tc, {&"weapon": _aim(0.22, slope, 1.0), &"hand_r": _v(-0.34, -0.44, 0.62), &"chest": _v(17, 20, 0), &"hips_rot": _v(15, 5, 0), &"head": _v(-12, -18, 0)}, DuelClip.IN_HARD)
	c.key(tc, {&"hips": _v(0, 0.030, 0.045)}, DuelClip.SMOOTH)
	c.at(&"swing", tc - 0.14).at(&"contact", tc)


## The sword goes up behind the shoulder; the rider rises in the stirrups and cuts down past the horse's neck to the near side.
static func _cut(c: DuelClip, from: float, up: float, tc: float) -> void:
	up = minf(up, tc - 0.20)
	c.key(from, {&"weapon": &"stay", &"hand_r": &"stay"}, DuelClip.HOLD)
	c.key(up, {&"weapon": _aim(-0.30, 0.86, -0.42), &"hand_r": _v(-0.66, 0.42, 0.10), &"hips": _v(0, 0.026, 0.02), &"hips_rot": _v(8, -4, 0), &"chest": _v(4, -18, 0), &"head": _v(-4, 0, 0), &"hand_l": _v(0.62, -0.38, 0.50), &"shield": DuelPose.face(_v(0.62, 0.0, 0.78))}, DuelClip.SMOOTH)
	c.key(tc - 0.12, {&"weapon": _aim(-0.34, 0.62, -0.72), &"hand_r": _v(-0.60, 0.62, -0.20), &"hips": _v(0, 0.036, 0.02), &"hips_rot": _v(8, -12, 0), &"chest": _v(-4, -30, 0), &"head": _v(-2, -8, 0)}, DuelClip.SMOOTH)
	c.key(tc - 0.04, {&"weapon": _aim(-0.34, 0.80, 0.42), &"hand_r": _v(-0.62, 0.46, 0.56)}, DuelClip.IN)
	c.key(tc, {&"weapon": _aim(-0.56, -0.10, 0.80), &"hand_r": _v(-0.66, -0.12, 0.72), &"hips": _v(0, 0.018, 0.03), &"hips_rot": _v(13, -4, 0), &"chest": _v(18, 8, 0), &"head": _v(-8, -26, 0)}, DuelClip.LINEAR)
	c.at(&"swing", tc - 0.12).at(&"contact", tc)


## After the contact: the last bound, the halt on the haunches, then home.
static func _run_out(c: DuelClip, tc: float, a: float, hard: bool, sword: bool = false) -> float:
	var at_contact: float = (3.0 + PHASE) * STRIDE
	var far: float = RUN_OUT + (0.06 if hard else 0.0)
	var stop: float = tc + 2.0 * far / _speed(SPEED, a) + 0.05
	var z: float = a + far
	c.key(stop, {&"ride": _v(0.0, -0.055, z), &"run": at_contact + far}, DuelClip.OUT)
	_halt(c, tc + 0.05, stop, z)
	# The arm takes the lance back before the point goes up.
	if sword:
		# The cut runs through beside the horse, then the blade comes up again behind.
		# Against another rider it stays level, above the neck of the horse.
		var level: float = _on_horseback(a)
		c.key(tc + 0.08, {&"hand_r": _v(-0.78, -0.62, 0.20).lerp(_v(-0.76, 0.02, 0.44), level), &"weapon": _aim(-0.52, -0.72, 0.30).slerp(_aim(-0.80, 0.34, 0.48), level), &"chest": _v(20, 14, 0)}, DuelClip.OUT)
		c.key(tc + 0.17, {&"hand_r": _v(-0.84, -0.50, -0.30).lerp(_v(-0.86, -0.06, -0.10), level), &"weapon": _aim(-0.50, -0.40, -0.74).slerp(_aim(-0.70, 0.62, -0.36), level)}, DuelClip.SMOOTH)
	else:
		c.key(tc + 0.11, {&"hand_r": _v(-0.46, -0.48, 0.02), &"weapon": _aim(0.0, 0.0, 1.0)}, DuelClip.OUT)
		c.key(tc + 0.17, {&"hand_r": _v(-0.52, -0.48, -0.20), &"weapon": _aim(-0.04, 0.04, 1.0)}, DuelClip.LINEAR)
	c.key(stop + 0.10, {&"hand_r": _v(-0.62, -0.42, 0.04), &"weapon": _aim(-0.14, 0.80, 0.62)}, DuelClip.SMOOTH)
	c.key(stop, {&"hips": _v(0, 0.0, -0.01), &"hips_rot": _v(-4, 0, 0), &"chest": _v(-2, 0, 0), &"head": Vector3.ZERO, &"hand_l": _v(0.16, -0.50, 0.36), &"shield": DuelPose.face(_v(0.75, 0.0, 0.66))}, DuelClip.SMOOTH)
	return _home(c, stop + 0.02, z, -ABOUT if sword else ABOUT)


## Hind hooves slide under the body, forelegs brace.
static func _halt(c: DuelClip, from: float, stop: float, z: float) -> void:
	c.key(from, {&"gait": 1.0}, DuelClip.LINEAR)
	c.key(from, _all_hooves(0.0, _v(0, 0, z), _v(0, 0, 0.11), _v(0, 0, 0.13)), DuelClip.HOLD)
	c.key(stop, {&"gait": 0.0}, DuelClip.LINEAR)
	c.key(stop, {&"ride_rot": _v(-13, 0, 0), &"loin": 15.0, &"neck": _v(-9, 0, 0), &"poll": _v(12, 0, 0), &"ears": 0.6, &"jaw": 7.0, &"tail": _v(-6, 0, 0)}, DuelClip.SMOOTH)


## Wheels round, canters back and wheels into the guard. The second turn goes back the way of the first. Returns when it is
## back on its place.
static func _home(c: DuelClip, t: float, z: float, about: float = ABOUT) -> float:
	# Head and shoulders lead the way round.
	var way_round: float = -signf(about)
	c.face(&"normal", t)
	var turned: float = t + WHEEL
	# On the haunches: they stay where they are and the forehand swings round.
	var haunch: float = DuelMount.HAUNCH.z
	var back: float = z + 2.0 * haunch
	_wheel(c, t, turned, 0.0, about, _v(0, 0, z + haunch), haunch)
	c.key(t + WHEEL * 0.7, {&"neck": _v(-8, -20 * way_round, 0), &"poll": _v(8, 0, 0), &"loin": 12.0, &"ears": 0.2, &"jaw": 0.0, &"tail": _v(2, 24 * way_round, 0)}, DuelClip.SMOOTH)
	c.key(t + WHEEL * 0.5, {&"hips_rot": _v(4, -12 * way_round, 0), &"chest": _v(6, -14 * way_round, 0), &"head": _v(0, -20 * way_round, 0), &"hand_l": _v(0.40, -0.46, 0.42), &"shield": DuelPose.face(_v(-0.66, 0.0, 0.75)), &"weapon": _aim(-0.10, 0.92, 0.02)}, DuelClip.SMOOTH)
	c.key(turned, {&"neck": Vector3.ZERO, &"poll": Vector3.ZERO, &"hips_rot": _v(6, 0, 0), &"chest": _v(7, 0, 0), &"head": _v(-3, 0, 0), &"loin": 8.0}, DuelClip.SMOOTH)
	c.key(turned, {&"weapon": _aim(-0.02, 0.86, -0.50), &"shield": DuelPose.face(_v(-0.80, 0.0, -0.60)), &"hand_r": _v(-0.60, -0.55, 0.42)}, DuelClip.SMOOTH)
	# Canter, already moving while the forehand comes down.
	var go: float = turned - 0.05
	var way: float = maxf(back, 0.05)
	var arrive: float = go + 0.12 + way / _speed(SPEED_HOME, way)
	var trots: bool = way < TROT
	if trots:
		go = turned
		arrive = go + 0.10 + way / SPEED_TROT
	var first: float = (3.0 + HOMECOMING) * STRIDE - way
	c.key(go, {&"run": first, &"gait": 0.0}, DuelClip.HOLD)
	c.key(arrive, {&"run": first + way}, DuelClip.SMOOTH)
	c.key(go, {&"ride": _v(0.0, 0.0, back)}, DuelClip.SMOOTH)
	c.key(arrive, {&"ride": Vector3.ZERO}, DuelClip.SMOOTH)
	c.key(arrive - 0.02, {&"ride_rot": _v(0, about, 0)}, DuelClip.LINEAR)
	if trots:
		# Three beats, the hooves in pairs across.
		for beat: Array in [["hl", "fr", 0.0, 0.40, 0.45], ["hr", "fl", 0.30, 0.74, 0.0], ["hl", "fr", 0.62, 1.0, 0.0]]:
			for leg: String in [beat[0], beat[1]]:
				_step(c, leg, lerpf(go, arrive, beat[2]), lerpf(go, arrive, beat[3]) - 0.021, _hoof(leg, about, _v(0, 0, back * float(beat[4]))), 0.09)
		c.key(arrive - 0.02, {&"hoof_fl": &"stay", &"hoof_fr": &"stay"}, DuelClip.HOLD)
	else:
		c.key(go + 0.16, {&"gait": 1.0}, DuelClip.LINEAR)
		c.key(arrive - 0.15, {&"gait": 1.0}, DuelClip.LINEAR)
		c.key(arrive - 0.14, _all_hooves(about), DuelClip.HOLD)
	c.key(arrive + 0.02, {&"gait": 0.0}, DuelClip.LINEAR)
	var there: float = arrive + WHEEL
	_wheel(c, arrive - 0.02, there, about, YAW, Vector3.ZERO, 0.0)
	c.key(arrive + WHEEL * 0.45, {&"neck": _v(-6, 24 * way_round, 0), &"loin": 10.0, &"head": _v(0, 20 * way_round, 0), &"chest": _v(4, 12 * way_round, 0), &"hand_l": _v(0.20, -0.52, 0.42), &"shield": DuelPose.face(_v(-0.66, 0.0, 0.75)), &"weapon": _aim(-0.10, 0.92, 0.02), &"tail": _v(2, -24 * way_round, 0)}, DuelClip.SMOOTH)
	c.key(there + 0.03, {&"neck": null, &"poll": null, &"loin": null, &"ears": null, &"tail": null, &"weapon": null, &"shield": null, &"hand_r": null, &"hand_l": null, &"hips": null, &"hips_rot": null, &"chest": null, &"head": null}, DuelClip.SMOOTH)
	c.key(there + 0.06, {&"ride": null, &"ride_rot": null}, DuelClip.SMOOTH)
	c.at(&"free", there - 0.06)
	return arrive


## Turns everything the horse does after `from` a little, about the place it started from: it charges along another line
## and comes home along the same one. From `back` on the turn runs out.
static func _veer(c: DuelClip, from: float, back: float, line: float) -> void:
	for channel: StringName in [&"ride", &"ride_rot", &"hoof_fl", &"hoof_fr", &"hoof_hl", &"hoof_hr"]:
		for k: Array in c.tracks.get(channel, []):
			if float(k[0]) <= from or not k[1] is Vector3:
				continue
			var course: float = line * (1.0 - clampf((float(k[0]) - back + 0.02) / 0.17, 0.0, 1.0))
			var turn: float = deg_to_rad(course)
			var v: Vector3 = k[1]
			if channel == &"ride_rot":
				k[1] = v + _v(0, course, 0)
			elif channel == &"ride":
				k[1] = v.rotated(Vector3.UP, turn)
			else:
				var place: Vector3 = PLACE[String(channel).trim_prefix("hoof_")]
				k[1] = (v + place).rotated(Vector3.UP, turn) - place


## Turns the horse from one direction to another between two moments. `pivot` is the spot it turns on, `off` where that is
## in the horse (0 for its middle). The forehand is carried round in the air, the hind hooves step.
static func _wheel(c: DuelClip, t: float, end: float, from: float, to: float, pivot: Vector3, off: float) -> void:
	var at: Callable = func(u: float) -> Vector3:
		return pivot - Vector3(0, 0, off).rotated(Vector3.UP, deg_to_rad(lerpf(from, to, u)))
	for i: int in range(1, 7):
		var u: float = float(i) / 6.0
		var time: float = lerpf(t, end, u)
		var way: float = u * u * (3.0 - 2.0 * u)
		var light: float = sin(PI * u)
		c.key(time, {&"ride": at.call(way) + _v(0, -0.025 * light, 0), &"ride_rot": _v(-17.0 * light, lerpf(from, to, way), 0)}, DuelClip.LINEAR)
		for leg: String in ["fl", "fr"]:
			var late: float = clampf(u * 1.12 - (0.12 if (leg == "fr") == (to > from) else 0.0), 0.0, 1.0)
			late = late * late * (3.0 - 2.0 * late)
			c.key(time, {StringName("hoof_" + leg): _hoof(leg, lerpf(from, to, late), at.call(late), _v(0, 0.26 * pow(sin(PI * late), 0.6), 0.05 * sin(PI * late)))}, DuelClip.LINEAR)
	# Two steps with each hind hoof, the outer one first.
	var order: Array[String] = ["hr", "hl"]
	if to < from:
		order.reverse()
	for i: int in range(4):
		var a: float = lerpf(t, end, 0.02 + 0.235 * float(i))
		var goal: float = [0.40, 0.55, 1.0, 1.0][i]
		_step(c, order[i % 2], a, a + 0.27 * (end - t), _hoof(order[i % 2], lerpf(from, to, goal), at.call(goal)), 0.06)


# ---------------------------------------------------------------------------
# Meeting a blow
# ---------------------------------------------------------------------------

## The lance is stopped by a shield: the horse props, the shaft jumps up.
static func rebound(style: String, a: float) -> DuelClip:
	var sword: bool = style == DuelStyles.RIDER_SWORD
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.30)
	var at_contact: float = (3.0 + PHASE) * STRIDE
	var z: float = a + 0.10
	c.key(0.0, {&"run": at_contact, &"gait": 1.0}, DuelClip.HOLD)
	c.key(0.16, {&"ride": _v(0, -0.05, z), &"run": at_contact + 0.10}, DuelClip.OUT)
	c.key(0.02, _all_hooves(0.0, _v(0, 0, z), _v(0, 0, 0.10), _v(0, 0, 0.14)), DuelClip.HOLD)
	c.key(0.22, {&"gait": 0.0}, DuelClip.LINEAR)
	c.key(0.14, {&"ride_rot": _v(-15, 0, 0), &"loin": 15.0, &"neck": _v(-14, 6, 0), &"poll": _v(-8, 0, 0), &"ears": 0.8, &"jaw": 13.0}, DuelClip.OUT)
	c.key(0.09, {&"hand_r": _v(-0.60, -0.10, 0.12), &"weapon": _aim(-0.22, 0.42, 0.86), &"hips": _v(0, 0, -0.03), &"hips_rot": _v(-6, -6, 0), &"chest": _v(-12, -16, -3), &"head": _v(-8, 10, 0)}, DuelClip.OUT)
	c.key(0.26, {&"hand_r": _v(-0.60, -0.34, 0.24), &"weapon": _aim(-0.14, 0.80, 0.58), &"hips": Vector3.ZERO, &"hips_rot": Vector3.ZERO, &"chest": Vector3.ZERO, &"head": Vector3.ZERO}, DuelClip.SMOOTH)
	c.key(0.26, {&"neck": _v(-6, 0, 0), &"poll": _v(8, 0, 0), &"jaw": 2.0, &"ears": 0.4}, DuelClip.SMOOTH)
	_veer(c, -1.0, _home(c, 0.28, z, -ABOUT if sword else ABOUT), _course(sword, a))
	return c


## What the horse does in this clip, done to its other side: mirrored about the line it stands on in guard.
static func other_side(c: DuelClip) -> void:
	var across: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(YAW))
	var hooves: Dictionary = {}
	for leg: String in LEGS:
		var name: StringName = StringName("hoof_" + leg)
		if not c.tracks.has(name):
			continue
		var twin: String = leg.left(1) + ("r" if leg.ends_with("l") else "l")
		for k: Array in c.tracks[name]:
			if k[1] is Vector3:
				k[1] = ((k[1] as Vector3) + PLACE[leg]).bounce(across) - PLACE[twin]
		hooves[StringName("hoof_" + twin)] = c.tracks[name]
		c.tracks.erase(name)
	c.tracks.merge(hooves)
	for channel: StringName in [&"ride", &"ride_rot", &"neck", &"poll", &"tail"]:
		for k: Array in c.tracks.get(channel, []):
			if not k[1] is Vector3:
				continue
			var v: Vector3 = k[1]
			if channel == &"ride":
				k[1] = v.bounce(across)
			else:
				k[1] = _v(v.x, (2.0 * YAW if channel == &"ride_rot" else 0.0) - v.y, -v.z)


## The horse drops its head: the blade that comes over its neck at the rider stays in sight and well clear of it.
## `until`: later keys stay as they are.
static func duck(c: DuelClip, until: float = INF) -> void:
	for k: Array in c.tracks.get(&"neck", []):
		if k[1] is Vector3 and float(k[0]) <= until:
			var v: Vector3 = k[1]
			k[1] = _v(maxf(v.x, 0.0) * 0.4 + DUCK.x, v.y * 0.6, v.z)
	for k: Array in c.tracks.get(&"poll", []):
		if k[1] is Vector3 and float(k[0]) <= until:
			k[1] = _v(DUCK.y, (k[1] as Vector3).y, 0.0)


## Too late: the horse shies with the forehand to the far side, which opens the rider's near side.
static func caught(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	_aside(c, 0.0, CAUGHT_LEAD, 34.0, 0.0)
	c.key(CAUGHT_LEAD, {&"hips_rot": _v(-2, -16, 0), &"chest": _v(-6, -12, 0), &"head": _v(-2, -4, 0), &"hand_r": _v(-0.72, -0.52, 0.10), &"weapon": _aim(-0.34, 0.90, 0.20), &"hand_l": _v(0.40, -0.70, 0.30), &"shield": DuelPose.face(_v(0.95, 0.0, 0.25))}, DuelClip.OUT)
	return c


## Forehand to the far side by a hop of both forelegs, the weight goes to the haunches.
static func _aside(c: DuelClip, t: float, end: float, yaw: float, back: float) -> void:
	var at: Vector3 = _v(ASIDE, -0.03, -0.05 - back)
	c.key(end, {&"ride": at, &"ride_rot": _v(-6, yaw, 0), &"loin": 9.0, &"neck": _v(-9, yaw * 0.35, 0), &"poll": _v(-4, 0, 0), &"ears": 0.75, &"jaw": 4.0}, DuelClip.OUT)
	_step(c, "fl", t, end - 0.02, _hoof("fl", yaw, at, _v(0.0, 0, 0.03)), 0.11)
	_step(c, "fr", t + 0.02, end, _hoof("fr", yaw, at, _v(0.0, 0, 0.03)), 0.11)


## Back to where it stands, in a few steps.
static func _settle(c: DuelClip, t: float) -> void:
	_step(c, "hr", t, t + 0.18, _hoof("hr", YAW), 0.05)
	_step(c, "fr", t + 0.05, t + 0.26, _hoof("fr", YAW), 0.08)
	_step(c, "hl", t + 0.20, t + 0.38, _hoof("hl", YAW), 0.05)
	_step(c, "fl", t + 0.24, t + 0.44, _hoof("fl", YAW), 0.08)
	c.key(t + 0.46, {&"ride": null, &"ride_rot": null, &"loin": null, &"neck": null, &"poll": null, &"ears": null, &"jaw": null, &"tail": null}, DuelClip.SMOOTH)
	c.key(t + 0.40, {&"hips": null, &"hips_rot": null, &"chest": null, &"head": null, &"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null, &"foot_l": null, &"foot_r": null}, DuelClip.SMOOTH)


static func flinch(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"normal", 0.42)
	c.key(0.07, {&"hips": _v(0, 0.0, -0.035), &"hips_rot": _v(-12, -14, 0), &"chest": _v(-20, -18, -4), &"head": _v(-18, -8, -4), &"hand_r": _v(-0.80, -0.36, 0.0), &"weapon": _aim(-0.46, 0.84, -0.10), &"hand_l": _v(0.34, -0.52, 0.42), &"shield": DuelPose.face(_v(0.94, 0.1, 0.2))}, DuelClip.OUT)
	c.key(0.22, {&"hips": _v(0, 0.0, -0.02), &"hips_rot": _v(-4, -10, 0), &"chest": _v(6, -8, 0), &"head": _v(10, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.10, {&"ride": _v(ASIDE, -0.045, -0.12), &"ride_rot": _v(-10, 32, 2), &"loin": 13.0, &"neck": _v(-16, 14, 0), &"poll": _v(-14, 0, 0), &"ears": 1.0, &"jaw": 15.0, &"tail": _v(-14, 10, 0)}, DuelClip.OUT)
	c.key(0.26, {&"ride": _v(ASIDE, -0.02, -0.10), &"ride_rot": _v(-3, 26, 0), &"neck": _v(2, 6, 0), &"poll": _v(6, 0, 0), &"ears": 0.6, &"jaw": 3.0}, DuelClip.SMOOTH)
	_step(c, "fr", 0.0, 0.15, _hoof("fr", 30.0, _v(ASIDE, 0, -0.10)), 0.09)
	_step(c, "fl", 0.05, 0.20, _hoof("fl", 30.0, _v(ASIDE, 0, -0.10)), 0.09)
	_settle(c, 0.28)
	return c


## Thrown back: the horse goes up in front with uneven forelegs and both nearly lose their balance.
static func heavy_hit(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"effort", 0.52).face(&"normal", 0.80)
	c.key(0.09, {&"hips": _v(0, 0.01, -0.05), &"hips_rot": _v(-10, -16, 2), &"chest": _v(-26, -22, -8), &"head": _v(-24, -10, -6), &"hand_r": _v(-0.90, -0.06, -0.14), &"weapon": _aim(-0.62, 0.74, -0.22), &"hand_l": _v(0.60, -0.30, 0.40), &"shield": DuelPose.face(_v(0.9, 0.3, 0.2)), &"foot_r": _v(-0.04, 0.03, 0.05)}, DuelClip.OUT)
	c.key(0.34, {&"hips": _v(0, 0.01, 0.0), &"hips_rot": _v(14, -12, 0), &"chest": _v(18, -8, 0), &"head": _v(12, 4, 0), &"hand_l": _v(0.44, -0.36, 0.54), &"foot_r": null}, DuelClip.SMOOTH)
	c.key(0.34, {&"hand_r": _v(-0.78, -0.40, 0.10), &"weapon": _aim(-0.34, 0.90, 0.10)}, DuelClip.SMOOTH)
	c.key(0.17, {&"ride": _v(ASIDE, -0.055, -0.20), &"ride_rot": _v(-33, 30, 3), &"loin": 16.0, &"neck": _v(-20, 14, 0), &"poll": _v(-24, 0, 0), &"ears": 1.0, &"jaw": 20.0, &"tail": _v(-20, 14, 0)}, DuelClip.OUT)
	c.key(0.34, {&"ride": _v(ASIDE, -0.05, -0.26), &"ride_rot": _v(-30, 28, 0), &"neck": _v(-10, 8, 0), &"poll": _v(-8, 0, 0), &"jaw": 10.0}, DuelClip.SMOOTH)
	c.key(0.56, {&"ride": _v(ASIDE, -0.03, -0.24), &"ride_rot": _v(2, 26, 0), &"loin": 4.0, &"neck": _v(12, 6, 0), &"poll": _v(6, 0, 0), &"ears": 0.7, &"jaw": 3.0}, DuelClip.IN)
	for leg: String in ["fl", "fr"]:
		var near: bool = leg == "fr"
		var name: StringName = StringName("hoof_" + leg)
		var back: Vector3 = _v(ASIDE, 0, -0.24)
		c.key(0.17, {name: _reared(leg, 33.0, _v(0.09, 0.39, 0.36) if near else _v(0.09, 0.28, 0.50), 30.0, back)}, DuelClip.OUT)
		c.key(0.33, {name: _reared(leg, 30.0, _v(0.09, 0.28, 0.49) if near else _v(0.09, 0.38, 0.37), 28.0, back)}, DuelClip.SMOOTH)
		c.key(0.55 if near else 0.59, {name: _hoof(leg, 26.0, back)}, DuelClip.IN)
	_step(c, "hr", 0.04, 0.20, _hoof("hr", 30.0, _v(ASIDE, 0, -0.22)), 0.05)
	_step(c, "hl", 0.18, 0.34, _hoof("hl", 28.0, _v(ASIDE, 0, -0.26)), 0.05)
	_settle(c, 0.66)
	return c


## Shield (or shaft) across the front. The horse turns its head out of the way and sits against the blow.
static func block(with_shield: bool, _style: String, up: float = 0.0, across: float = 0.0) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"effort").face(&"normal", 0.42)
	var lead: float = DuelClips.BLOCK_LEAD
	_aside(c, 0.0, lead, 36.0, 0.0)
	c.key(lead, {&"hips": _v(0, 0.01, 0.02), &"hips_rot": _v(4, -18, 0), &"chest": _v(6, -26, 0), &"head": _v(2, 6, 0)}, DuelClip.OUT)
	if with_shield:
		c.key(lead, {&"hand_l": _v(-0.42 - 0.4 * across, -0.20 + up, 0.86), &"shield": DuelPose.face(_v(-0.06, 0.04, 1.0)), &"hand_r": _v(-0.74, -0.50, 0.0), &"weapon": _aim(-0.25, 0.90, -0.05)}, DuelClip.OUT)
	else:
		c.key(lead, {&"hand_r": _v(-0.10, -0.06 + up, 0.84), &"weapon": _aim(0.60, 0.78, 0.10), &"slide": -0.05}, DuelClip.OUT)
	# The blow drives them back a hand's breadth.
	c.key(lead + 0.09, {&"ride": _v(ASIDE, -0.055, -0.16), &"ride_rot": _v(-12, 38, 0), &"loin": 14.0, &"neck": _v(-13, 14, 0), &"jaw": 8.0, &"ears": 0.9}, DuelClip.OUT)
	c.key(lead + 0.09, {&"hips": _v(0, 0, -0.02), &"chest": _v(-6, -20, 0), &"head": _v(4, 4, 0)}, DuelClip.OUT)
	if with_shield:
		c.key(lead + 0.09, {&"hand_l": _v(-0.36 - 0.4 * across, -0.24 + up, 0.66)}, DuelClip.OUT)
	c.key(lead + 0.24, {&"ride": _v(ASIDE, -0.03, -0.12), &"ride_rot": _v(-5, 34, 0), &"neck": _v(-4, 8, 0), &"jaw": 2.0, &"ears": 0.6, &"chest": _v(3, -20, 0)}, DuelClip.SMOOTH)
	_settle(c, lead + 0.28)
	return c


## A bound backwards and to the far side; `more` metres further than usual.
static func dodge(_style: String, more: float = 0.0) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var lead: float = DuelClips.DODGE_LEAD
	var back: Vector3 = _v(0.10, 0, -0.40 - more)
	c.face(&"effort").face(&"normal", lead + 0.24)
	c.key(0.07, {&"ride": _v(0.01, -0.055, -0.04), &"ride_rot": _v(-6, 20, 0), &"loin": 12.0, &"neck": _v(-8, 6, 0), &"ears": 0.7}, DuelClip.SMOOTH)
	c.key(lead, {&"ride": back + _v(0, 0.035, 0), &"ride_rot": _v(-15, 40, 3), &"loin": 9.0, &"neck": _v(-14, 16, 0), &"poll": _v(-6, 0, 0), &"jaw": 6.0, &"tail": _v(12, 0, 0)}, DuelClip.OUT)
	c.key(lead + 0.12, {&"ride": back + _v(0, -0.045, -0.02), &"ride_rot": _v(-5, 40, 0), &"loin": 13.0, &"neck": _v(-15, 20, 0), &"poll": _v(-6, 4, 0)}, DuelClip.SMOOTH)
	c.key(lead + 0.24, {&"ride": back + _v(0, -0.02, 0), &"ride_rot": _v(-1, 36, 0), &"loin": 5.0, &"neck": _v(-12, 20, 0), &"poll": _v(-4, 4, 0), &"jaw": 0.0, &"ears": 0.4}, DuelClip.SMOOTH)
	_step(c, "fr", 0.01, lead + 0.06, _hoof("fr", 40.0, back), 0.17)
	_step(c, "fl", 0.03, lead + 0.08, _hoof("fl", 40.0, back), 0.17)
	_step(c, "hr", 0.03, lead, _hoof("hr", 38.0, back), 0.09)
	_step(c, "hl", 0.045, lead + 0.03, _hoof("hl", 38.0, back), 0.09)
	c.key(lead, {&"hips": _v(0, 0.02, 0.02), &"hips_rot": _v(6, -16, 0), &"chest": _v(-8, -16, 6), &"head": _v(-4, -2, 0), &"hand_r": _v(-0.74, -0.40, 0.06), &"weapon": _aim(-0.40, 0.88, 0.0), &"hand_l": _v(0.46, -0.42, 0.52), &"shield": DuelPose.face(_v(0.62, 0.0, 0.78))}, DuelClip.OUT)
	c.key(lead + 0.14, {&"hips": Vector3.ZERO, &"chest": _v(6, -14, 0)}, DuelClip.SMOOTH)
	# Home again in two bounds of the same kind, three if it had to go far.
	var t: float = lead + 0.32
	var left: Array[float] = [0.42, 0.0]
	var beat: float = 0.30
	if back.z < -0.95:
		left = [0.66, 0.30, 0.0]
		beat = 0.24
	for i: int in range(left.size()):
		var from: float = t + beat * float(i)
		for leg: String in ["hr", "fl", "hl", "fr"]:
			var late: float = 0.0 if leg in ["hr", "fl"] else beat * 0.53
			_step(c, leg, from + late, from + late + beat * 0.57, _hoof(leg, lerpf(YAW, 40.0, left[i]), back * left[i]), 0.08)
		if left[i] > 0.0:
			c.key(from + beat + 0.02, {&"ride": back * (left[i] + 0.03), &"ride_rot": _v(1, lerpf(YAW, 40.0, left[i]), 0), &"neck": _v(6, 2, 0)}, DuelClip.LINEAR)
	t += beat * float(left.size() - 2)
	c.key(t + 0.66, {&"ride": null, &"ride_rot": null, &"loin": null, &"neck": null, &"poll": null, &"ears": null, &"jaw": null, &"tail": null}, DuelClip.OUT)
	c.key(t + 0.40, {&"hips": null, &"hips_rot": null, &"chest": null, &"head": null, &"hand_r": null, &"hand_l": null, &"weapon": null, &"shield": null}, DuelClip.SMOOTH)
	return c


## The rider slides off over the near side and lies on his back. The horse steps clear of him, then lowers its head to him.
static func death(hard: bool, style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"hurt").face(&"closed", 0.70)
	var x: float = -0.66
	var z: float = -0.30 - (0.10 if hard else 0.0)
	# Out of the saddle: hips and feet are the rider's own from here on.
	c.key(0.10, {&"seat": 1.0}, DuelClip.LINEAR)
	c.key(0.30, {&"seat": 0.0}, DuelClip.SMOOTH)
	c.key(0.09, {&"hips": _v(-0.02, 0.0, -0.05), &"hips_rot": _v(-14, -14, 8), &"chest": _v(-26, -14, -4), &"head": _v(-22, -10, -4), &"gaze": 0.4}, DuelClip.OUT)
	c.key(0.12, {&"hand_r": _v(-0.92, -0.12, -0.10), &"weapon": _aim(-0.30, 0.90, -0.30), &"hand_l": _v(0.70, -0.10, 0.36), &"shield": DuelPose.face(_v(0.9, 0.35, 0.2))}, DuelClip.OUT)
	c.key(0.30, {&"hips": _v(-0.34, 0.30, -0.16), &"hips_rot": _v(-40, -10, 26), &"chest": _v(-14, -6, 6), &"head": _v(6, 0, 0)}, DuelClip.LINEAR)
	c.key(0.54, {&"hips": _v(x, -0.36, z), &"hips_rot": _v(-62, -6, 6), &"chest": _v(4, 2, 0), &"head": _v(18, 0, 0), &"gaze": 0.0}, DuelClip.IN)
	c.key(0.70, {&"hips": _v(x, -0.47, z - 0.02), &"hips_rot": _v(-84, -6, 0), &"chest": _v(-4, 2, 0)}, DuelClip.IN)
	c.key(0.72, {&"head": _v(-12, 8, 0)}, DuelClip.IN)
	c.key(0.84, {&"hips": _v(x, -0.50, z - 0.02), &"hips_rot": _v(-86, -6, 0), &"chest": _v(-2, 2, 0), &"head": _v(4, 14, 0)}, DuelClip.OUT)
	# The far leg follows over the croup.
	c.key(0.12, {&"foot_l": Vector3.ZERO, &"foot_r": Vector3.ZERO}, DuelClip.LINEAR)
	c.key(0.30, {&"foot_l": _v(-0.10, 0.84, -0.06), &"foot_r": _v(-0.42, 0.44, 0.16)}, DuelClip.LINEAR)
	c.key(0.46, {&"foot_l": _v(x + 0.18, 0.62, 0.04), &"foot_r": _v(x - 0.06, 0.16, 0.12)}, DuelClip.LINEAR)
	c.key(0.62, {&"foot_l": _v(x + 0.09, 0.10, 0.20), &"foot_r": _v(x - 0.08, 0.0, 0.10)}, DuelClip.IN)
	c.key(0.72, {&"foot_l": _v(x + 0.09, 0.0, 0.22)}, DuelClip.IN)
	c.key(0.46, {&"foot_l_rot": _v(-30, 10, 0), &"foot_r_rot": _v(-20, -20, 0)}, DuelClip.SMOOTH)
	c.key(0.70, {&"foot_l_rot": _v(-58, 20, 0), &"foot_r_rot": _v(-10, -30, 0)}, DuelClip.IN)
	c.key(0.30, {&"weapon": _aim(-0.62, 0.60, -0.50), &"hand_r": _v(-0.95, -0.14, 0.02)}, DuelClip.SMOOTH)
	c.key(0.46, {&"hand_r": _v(-0.92, -0.30, 0.0), &"hand_l": _v(0.80, 0.10, 0.20), &"weapon": _aim(-0.90, 0.02, -0.42), &"limp": 0.2}, DuelClip.SMOOTH)
	# Turn the sword flat as the arm lands, so neither end of the crossguard digs in.
	var down: Quaternion = _aim(-0.94, 0.0, -0.34)
	if style == DuelStyles.RIDER_SWORD:
		down = DuelPose.aim(_v(-0.94, 0.0, -0.34), Vector3.BACK)
	c.key(0.70, {&"hand_r": _v(-0.98, 0.08, -0.40), &"hand_l": _v(0.98, 0.05, -0.40), &"shield": DuelPose.face(_v(0.15, 1.0, 0.05), Vector3.FORWARD), &"weapon": down, &"limp": 1.0}, DuelClip.IN)
	# The horse: a start, then two steps to the far side.
	var clear: Vector3 = _v(0.20, 0, -0.06)
	c.key(0.14, {&"ride": _v(ASIDE, -0.05, -0.12), &"ride_rot": _v(-12, 26, 0), &"loin": 13.0, &"neck": _v(-16, 14, 0), &"poll": _v(-14, 0, 0), &"ears": 1.0, &"jaw": 15.0, &"tail": _v(-14, 12, 0)}, DuelClip.OUT)
	c.key(0.55, {&"ride": clear + _v(0, -0.02, 0), &"ride_rot": _v(-1, 20, 0), &"loin": 4.0, &"neck": _v(-6, 4, 0), &"poll": _v(2, 0, 0), &"ears": 0.4, &"jaw": 2.0, &"tail": _v(0, -10, 0)}, DuelClip.SMOOTH)
	_step(c, "fl", 0.02, 0.18, _hoof("fl", 22.0, clear * 0.6), 0.10)
	_step(c, "hl", 0.14, 0.30, _hoof("hl", 20.0, clear), 0.06)
	_step(c, "fr", 0.22, 0.42, _hoof("fr", 20.0, clear), 0.10)
	_step(c, "hr", 0.32, 0.48, _hoof("hr", 20.0, clear), 0.06)
	_step(c, "fl", 0.42, 0.58, _hoof("fl", 20.0, clear), 0.07)
	# It looks round for him.
	c.key(0.95, {&"neck": _v(6, -18, 0), &"poll": _v(4, -6, 0), &"ears": 0.0, &"loin": 0.0, &"ride": clear + _v(0, -0.004, 0)}, DuelClip.SMOOTH)
	c.key(1.75, {&"neck": _v(56, -46, 0), &"poll": _v(10, -10, 0), &"ride": clear + _v(-0.02, -0.012, 0), &"ride_rot": _v(2, 18, 0), &"jaw": 0.0, &"tail": Vector3.ZERO}, DuelClip.SMOOTH)
	c.key(2.10, {&"neck": _v(50, -44, 0)}, DuelClip.SMOOTH)
	c.key(2.50, {&"neck": _v(56, -46, 0)}, DuelClip.SMOOTH)
	c.key(30.0, {&"head": _v(4, 14, 0), &"neck": _v(54, -45, 0)}, DuelClip.LINEAR)
	c.at(&"seat", 0.56).at(&"fall", 0.70).at(&"still", 1.05)
	return c


## Lance high, the horse half up on its haunches.
static func victory(_style: String) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.face(&"normal")
	c.key(0.14, {&"ride": _v(0, -0.04, -0.03), &"ride_rot": _v(-5, YAW, 0), &"loin": 13.0, &"neck": _v(2, -4, 0), &"poll": _v(10, 0, 0)}, DuelClip.SMOOTH)
	c.key(0.44, {&"ride": _v(0, -0.03, -0.02), &"ride_rot": _v(-29, YAW, 0), &"loin": 12.0, &"neck": _v(-9, -6, 0), &"poll": _v(8, 0, 0), &"ears": 0.0, &"tail": _v(6, 0, 0)}, DuelClip.OUT)
	c.key(0.80, {&"ride": _v(0, -0.03, -0.02), &"ride_rot": _v(-27, YAW, 0), &"neck": _v(-6, -8, 0), &"poll": _v(12, 0, 0)}, DuelClip.SMOOTH)
	c.key(1.08, {&"ride": null, &"ride_rot": null, &"loin": null, &"neck": null, &"poll": null, &"tail": null, &"ears": null}, DuelClip.IN)
	c.key(0.40, {&"hips_rot": _v(8, -4, 0), &"chest": _v(4, -8, 0), &"head": _v(-6, -2, 0), &"hand_r": _v(-0.46, 0.72, 0.30), &"weapon": _aim(-0.10, 0.96, 0.20), &"hand_l": _v(0.12, -0.60, 0.56)}, DuelClip.OUT)
	c.key(0.96, {&"hand_r": _v(-0.46, 0.74, 0.28)}, DuelClip.SMOOTH)
	c.key(1.40, {&"hand_r": null, &"weapon": null, &"hips_rot": null, &"chest": null, &"head": null, &"hand_l": null}, DuelClip.SMOOTH)
	for leg: String in ["fl", "fr"]:
		var late: float = 0.0 if leg == "fr" else 0.04
		var name: StringName = StringName("hoof_" + leg)
		c.key(0.13 + late, {name: &"stay"}, DuelClip.HOLD)
		c.key(0.42 + late, {name: _reared(leg, 28.0, _v(0.088, 0.37, 0.37))}, DuelClip.OUT)
		c.key(0.78 + late, {name: _reared(leg, 27.0, _v(0.088, 0.35, 0.39))}, DuelClip.SMOOTH)
		c.key(1.06 + late, {name: null}, DuelClip.IN)
	return c
