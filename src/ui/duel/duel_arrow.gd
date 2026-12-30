class_name DuelArrow
extends Node3D
## An arrow of the duel: in the hand, in the air, stuck in whatever it hits, or tumbling to the ground.
## Its origin is at the nock and +Y goes to the point.

enum { IN_HAND, FLYING, STUCK, LOOSE }

const GRAVITY: float = 6.5
## Where it is no longer in anybody's picture.
const FAR_AWAY: float = 5.0
const VANISH: float = 0.16

var state: int = IN_HAND
## From the nock to the point.
var long: float = DuelExchange.ARROW

## What it is stuck in: a fighter, the part of the body, and how it lies in that part.
var _in: DuelActor = null
var _part: String = ""
var _in_part: Transform3D = Transform3D.IDENTITY
var _speed: Vector3 = Vector3.ZERO
var _spin: Vector3 = Vector3.ZERO
var _left: float = INF
## How it is going to lie on the ground, and how much of its length is left while it vanishes.
var _lies: Quaternion = Quaternion.IDENTITY
var _shown: float = 1.0
var dropped: bool = false
var _floor_points: PackedVector3Array
var _grounded: bool = false
var _bounce: float = 0.0
var _ride_for: float = 0.0
var _clearance: float = 0.0
var _incoming: Vector3 = Vector3.ZERO
var _roll: float = 0.0


static func critical(actor: DuelActor, flight: float, aim: Vector2, near: bool, lethal: bool) -> DuelClip:
	if actor.throws:
		return DuelThrowClips.attack(actor.style, true, flight, aim, lethal)
	if actor.style == DuelStyles.CROSSBOW:
		return DuelCrossbowClips.shot(true, flight, aim, false, near, lethal)
	var c: DuelClip = DuelBowClips.critical(actor.style, flight, aim, actor.rig.key, lethal)
	# Start the loose hand exactly where the fitted string meets the fingers, even on a steep shot.
	actor.solve_clip(c, c.time_of(&"release"))
	var rig: DuelRig = actor.rig
	var reach: Vector3 = rig.bone_position("hand_r") - rig.bone_position("uarm_r")
	for key: Array in c.tracks[&"hand_r"]:
		if is_equal_approx(key[0], c.time_of(&"release")):
			key[1] = rig.bone_transform("chest").basis.inverse() * reach / rig.arm_length()
	return c


## The arrow of this fighter, or any other one if the model has none of its own.
static func of(key: String) -> DuelArrow:
	var path: String = "%sarrow_%s.glb" % [DuelRig.MODEL_DIR, key]
	if not ResourceLoader.exists(path):
		path = DuelRig.MODEL_DIR + "arrow_lyra.glb"
	if not ResourceLoader.exists(path):
		return null
	var arrow: DuelArrow = DuelArrow.new()
	arrow.add_child((load(path) as PackedScene).instantiate())
	var reach: float = 0.0
	for n: Node in arrow.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = n as MeshInstance3D
		mesh.layers = 1 | DuelStage.FIGURE_LAYER
		reach = maxf(reach, (mesh.transform * mesh.get_aabb()).end.y)
	if reach > 0.0:
		arrow.long = reach
	return arrow


## The weapon of this fighter, for one who throws it.
static func thrown_by(actor: DuelActor) -> DuelArrow:
	var arrow: DuelArrow = DuelArrow.new()
	arrow.add_child(actor.rig.weapon_model())
	arrow.long = actor.arrow_long
	return arrow


func point() -> Vector3:
	return transform * Vector3(0.0, long, 0.0)


## Stays in `part` of `who` and moves with it, for `seconds` or for good.
func stick(who: DuelActor, part: String, seconds: float = INF) -> void:
	state = STUCK
	_in = who
	_part = part
	_in_part = _bone().affine_inverse() * transform
	_left = seconds


## Turned aside, dropped or flown past: from here on it falls.
func let_loose(speed: Vector3, spin: Vector3, seconds: float = INF) -> void:
	state = LOOSE
	_speed = speed
	_spin = spin
	_left = seconds


func _bone() -> Transform3D:
	return _in.transform * _in.rig.transform * _in.rig.bone_transform(_part)


## True when it is gone for good.
func advance(delta: float) -> bool:
	if dropped:
		if _ride_for > 0.0:
			# Only the point follows the rider. The tail has too much inertia to turn with him.
			transform.origin = _bone() * _in_part.origin - transform.basis.y * long
			_ride_for -= delta
			if _ride_for > 0.0:
				return false
			delta = -_ride_for
			_in = null
			_clearance = 0.14
			let_loose(Vector3(-_incoming.x * 1.65, 1.3, 1.38), Vector3.UP.cross(_incoming).normalized() * 3.6)
		_drop(delta)
		return false
	if state == STUCK:
		transform = _bone() * _in_part
		transform.basis = transform.basis.orthonormalized()
		_shown = 1.0
	elif state == LOOSE and _lies != Quaternion.IDENTITY:
		_lie_down(delta)
	elif state == LOOSE and _speed != Vector3.ZERO:
		_speed.y -= GRAVITY * delta
		var middle: Vector3 = transform * Vector3(0.0, long * 0.5, 0.0) + _speed * delta
		if _spin.length_squared() > 0.0001:
			transform.basis = Basis(_spin.normalized(), _spin.length() * delta) * transform.basis
		transform.origin = middle - transform.basis.y * long * 0.5
		var low: float = minf(transform.origin.y, point().y)
		if low < 0.012 and _speed.y < 0.0:
			if _spin.length_squared() > 0.0001:
				# It stops at the ground, however far below it this frame would have taken it.
				transform.origin.y += 0.012 - low
			_come_to_rest()
		elif absf(transform.origin.x) > FAR_AWAY:
			_left = 0.0
	_left -= delta
	if _left < VANISH:
		# It shrinks into its point: that is what holds it.
		var left: float = clampf(_left / VANISH, 0.001, 1.0)
		var basis_now: Basis = transform.basis.orthonormalized()
		var tip: Vector3 = transform.origin + basis_now.y * long * _shown
		transform = Transform3D(basis_now * Basis.from_scale(Vector3.ONE * left), tip - basis_now.y * long * left)
		_shown = left
	return _left <= 0.0


## A straight arrow stays in the ground, a tumbling one falls flat, its long side to the camera.
func _come_to_rest() -> void:
	_speed = Vector3.ZERO
	if _spin.length_squared() < 0.0001:
		return
	var way: Vector3 = transform.basis.y
	_lies = DuelPose.aim(Vector3(1.0 if way.x >= 0.0 else -1.0, 0.0, clampf(way.z, -0.4, 0.4)).normalized(), Vector3.UP)


func _lie_down(delta: float) -> void:
	if _shown < 1.0:
		return
	var middle: Vector3 = transform * Vector3(0.0, long * 0.5, 0.0)
	transform.basis = Basis(transform.basis.get_rotation_quaternion().slerp(_lies, 1.0 - exp(-22.0 * delta)))
	middle.y = 0.014 + absf(transform.basis.y.y) * long * 0.5
	transform.origin = middle - transform.basis.y * long * 0.5


## Keep the edge turning towards the floor. The handle can reach it first.
func break_free(way: Vector3, axe: bool, rider: DuelActor = null) -> void:
	dropped = true
	_roll = PI * 0.5 if axe else 0.0
	_floor_points = (get_child(0) as MeshInstance3D).mesh.get_faces()
	if rider != null and rider.rig.mount != null and not axe:
		_in = rider
		_part = "chest"
		_in_part.origin = _bone().affine_inverse() * point()
		_ride_for = 0.036
		_incoming = way
		return
	let_loose(Vector3(-way.x * 1.48, -0.86, 0.66), Vector3.UP.cross(way).normalized() * (3.7 if axe else 2.55))


func _lowest() -> Vector3:
	var down: Vector3 = transform.basis.inverse() * Vector3.DOWN
	var best: Vector3 = Vector3.ZERO
	var depth: float = -INF
	for v: Vector3 in _floor_points:
		if down.dot(v) > depth:
			best = v
			depth = down.dot(v)
	return best


func _drop(dt: float) -> void:
	if dt <= 0.0 or _speed.length_squared() < 0.00001:
		return
	if not _grounded:
		# Glance out over the lowered neck, then turn point down in the clear.
		var turn_time: float = dt
		if _clearance > 0.0:
			var clear: float = minf(dt, _clearance)
			transform.origin.x -= _incoming.x * clear * 4.9
			_clearance -= clear
			turn_time -= clear
		_speed.y -= 12.0 * dt
		var centre: Vector3 = transform.basis.y * (long * 0.62)
		transform.basis = Basis(_spin.normalized(), _spin.length() * turn_time) * transform.basis
		transform.origin += centre - transform.basis.y * (long * 0.62) + _speed * dt
		var low: float = (transform * _lowest()).y
		if low > 0.0:
			return
		transform.origin.y -= low
		_grounded = true
		_speed.y = 0.0
		_speed *= 0.46
		return
	# Rock about the first end, then let the other end rebound once.
	var pivot: Vector3 = _lowest()
	var at: Vector3 = transform * pivot
	var axis: Vector3 = transform.basis.y
	var flat: Vector3 = axis.slide(Vector3.UP).normalized()
	var angle: float = axis.angle_to(flat)
	if angle > 0.001:
		transform.basis = Basis(axis.cross(flat).normalized(), minf(angle, dt * 4.8)) * transform.basis
		if angle <= dt * 4.8:
			_bounce = 0.48
	elif _roll > 0.0:
		# When the haft is down the blade can tip onto its broad face.
		var turn: float = minf(_roll, dt * 9.0)
		transform.basis = Basis(axis, turn) * transform.basis
		_roll -= turn
	transform.origin = at - transform.basis * pivot + _speed * dt
	_bounce -= 9.8 * dt
	transform.origin.y = maxf(0.0, at.y + _bounce * dt) - (transform.basis * _lowest()).y
	_speed *= exp(-7.0 * dt)


## Keep the guard until the point arrives. A horse ducks its nose to the far side.
static func brace_for(actor: DuelActor, lead: float) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.key(lead, {&"head": null})
	if actor.rig.mount != null:
		if actor.style == DuelStyles.WYVERN:
			return DuelClips.caught(actor.style)
		else:
			# Rise in the stirrups above the lowered mane.
			c.key(lead, {&"hips": Vector3(0, 0.055, 0.01)}, DuelClip.OUT)
			c.key(lead * 0.60, {&"neck": Vector3(59, 15, 0), &"poll": Vector3(15, 0, 0)}, DuelClip.OUT)
			c.key(lead, {&"hand_r": Vector3(-0.60, -0.66, -0.12), &"weapon": DuelPose.aim(Vector3(-0.6, 0.65, -0.64), Vector3.BACK)}, DuelClip.OUT)
	elif actor.rig.has_shield and actor.style == DuelStyles.SWORD:
		# Turn the rim down before the bolt passes over the wrist.
		c.key(lead * 0.78, {&"hand_l": Vector3(0.63, -0.79, 0.20), &"shield": DuelPose.face(Vector3(0.91, 0.26, 0.31))}, DuelClip.OUT)
		c.key(lead, {&"chest": Vector3(6, 5, 0)})
	elif actor.style == DuelStyles.AXE or actor.style == DuelStyles.GREATAXE:
		c.key(lead, {&"hand_r": Vector3(-0.68, -0.52, 0.32), &"weapon": DuelPose.aim(Vector3(-0.6, 0.38, -0.73), Vector3.UP), &"two_hand": 0.0}, DuelClip.OUT)
	# The sampled reaction starts from this pose even when contact lands exactly on the last key.
	c.length = maxf(c.length, lead + 0.04)
	return c


## Keep each style's hands and equipment. Change how the legs take the blow.
static func receive(plan: DuelExchange) -> void:
	var c: DuelClip = plan.reaction
	var actor: DuelActor = plan.target
	if actor.rig.mount != null:
		if actor.style != DuelStyles.WYVERN:
			if plan.lethal:
				# Finish turning the near heel before it lands beside the horse.
				c.tracks[&"foot_r_rot"][1][0] = 0.60
			c.tracks[&"hips"][0][1] = Vector3(0, 0.05, -0.025)
			for body: StringName in [&"hips", &"hips_rot", &"chest", &"ride", &"ride_rot"]:
				c.tracks[body][0][2] = DuelClip.SMOOTH
			# The rider goes first. The forehand follows once the shaft is clear.
			for part: StringName in [&"ride", &"ride_rot", &"loin", &"hoof_fl", &"hoof_fr", &"hoof_hr", &"hoof_hl"]:
				for key: Array in c.tracks[part]:
					key[0] += 0.075
				c.tracks[part].push_front([0.075, &"stay", DuelClip.HOLD])
			for channel: StringName in [&"neck", &"poll"]:
				c.tracks[channel][0][0] = 0.25
				c.tracks[channel][0][2] = DuelClip.SMOOTH
				c.tracks[channel].push_front([0.105, &"stay", DuelClip.HOLD])
			c.tracks[&"weapon"][0][1] = DuelPose.aim(Vector3(-0.74, 0.28, -0.68), Vector3.BACK)
		return
	# The leading 22 ms belong to the head and arms. Keep the wound under the edge through the stop.
	for channel: StringName in [&"hips", &"hips_rot", &"chest", &"stretch"]:
		if c.tracks.has(channel) and c.tracks[channel][0][0] >= 0.06:
			c.tracks[channel][0][0] = 0.083
			c.tracks[channel][0][2] = DuelClip.IN if plan.tumbles or plan.attacker.style == DuelStyles.CROSSBOW else DuelClip.SMOOTH
	if DuelStyles.is_pole(actor.style) or DuelStyles.is_magic(actor.style) or actor.style == DuelStyles.CROSSBOW:
		return
	if actor.rig.size < 0.86 and plan.lethal:
		# Sweep the heels forward as the near hip goes down. No intermediate landing.
		c.without([&"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot"])
		c.step(&"foot_r", 0.022, 0.49, Vector3(-0.09, 0, -0.44), 0.104)
		c.step(&"foot_l", 0.063, 0.61, Vector3(0.10, 0, -0.37), 0.15)
		c.key(0.14, {&"foot_l_rot": &"stay", &"foot_r_rot": &"stay"}, DuelClip.HOLD)
		c.key(0.26, {&"foot_r_rot": Vector3(-18, -40, 0), &"foot_l_rot": Vector3(-40, 20, 0)})
		c.key(0.41, {&"foot_r_rot": Vector3(-10, -30, 0), &"foot_l_rot": Vector3(-52, 20, 0)})
		c.tracks[&"hips"][0][1] = Vector3(0, 0.035, -0.12)
		c.tracks[&"hips"][1][1] = Vector3(-0.03, 0.024, -0.28)
		c.tracks[&"hips"][2][1] = Vector3(-0.07, -0.13, -0.52)
		c.tracks[&"hips_rot"][2][1] = Vector3(-50, -8, 12)
		c.tracks[&"hips_rot"][3][1] = Vector3(-69, -8, 9)
		c.tracks[&"chest"][3][1] = Vector3(-4, 6, -4)
		c.tracks[&"hips_rot"][4][2] = DuelClip.LINEAR
		# The shoulder hits earlier too. Let the bow arm go slack with it.
		if actor.rig.has_string:
			for channel: StringName in [&"hand_l", &"hand_r", &"weapon"]:
				for key: Array in c.tracks[channel]:
					if key[0] >= 0.50:
						key[0] -= 0.075
			# The hip folds before the shoulder rolls over it.
			c.tracks[&"hips_rot"][3][0] = 0.45
		return
	var chop: bool = plan.tumbles
	var bolt: bool = plan.attacker.style == DuelStyles.CROSSBOW
	var arrow: bool = not bolt and not plan.attacker.throws and not plan.lethal
	var catch: float = 0.14 if chop else (0.19 if bolt else 0.16)
	if actor.style == DuelStyles.AXE or actor.style == DuelStyles.GREATAXE:
		c.tracks[&"hand_l"][0][1] = Vector3(0.83, -0.12, 0.12)
		c.tracks[&"hand_r"][0][1] = Vector3(-0.88, -0.54, -0.14)
		c.tracks[&"weapon"][0][1] = DuelPose.aim(Vector3(-0.72, -0.18, -0.68), Vector3.UP)
	c.without([&"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot"])
	c.tracks[&"hips"][0][1] = Vector3(0, -0.04, -0.16 if bolt else -0.12)
	c.tracks[&"chest"][0][1] = Vector3(-13, 24, -10) if chop else Vector3(-28, 14, -5)
	# The rear boot catches first, then the lead foot drags back under the belt.
	var rear: float = -0.58 if bolt else (-0.34 if chop else (-0.44 if arrow else -0.54))
	var front: float = -0.34 if plan.lethal or bolt else (-0.18 if chop else -0.13)
	c.step(&"foot_r", 0.022, catch, Vector3(-0.06, 0, rear), 0.065, DuelClip.SMOOTH if chop or bolt else DuelClip.OUT)
	c.key(0.115, {&"foot_r_rot": Vector3(-22, -32, 0), &"foot_l_rot": Vector3(14, 6, 0)})
	c.key(0.18, {&"foot_r_rot": Vector3(0, -34, 0)})
	var lift: float = 0.054 if chop else (0.095 if plan.lethal or bolt else 0.16)
	c.step(&"foot_l", lift, 0.22 if chop or bolt else 0.30, Vector3(0.06, 0, front), 0.054 if chop or arrow else 0.09)
	c.key(0.32, {&"foot_l_rot": Vector3.ZERO})
	if plan.lethal:
		c.tracks[&"hips"][1][1] = Vector3(-0.03, -0.14, -0.26)
		c.tracks[&"hips"][2][1] = Vector3(-0.06, -0.26, -0.44)
		c.tracks[&"hips_rot"][1][1] = Vector3(-24, 22, -16) if chop else Vector3(-24, 0, 4)
		c.tracks[&"chest"][1][1] = Vector3(-8, 18, -16) if chop else Vector3(-14, 18, -8)
		if chop:
			c.tracks[&"hips_rot"][2][1] = Vector3(-39, 16, -15)
			c.tracks[&"hips_rot"][3][1] = Vector3(-56, 6, -3)
			c.tracks[&"chest"][2][1] = Vector3(-5, 14, -5)
		var far: float = DuelClips.DEATH_FAR.y
		c.step(&"foot_l", 0.33, 0.72, Vector3(0.08, 0, -0.18 - far), 0.075)
		c.step(&"foot_r", 0.33 if chop else 0.44, 0.66, Vector3(-0.08, 0, -0.20 - far), 0.075 if chop else 0.04)
		c.key(0.65, {&"foot_r_rot": Vector3(-10, -30, 0), &"foot_l_rot": Vector3(-36, 25, 0)})
		c.key(0.76, {&"foot_l_rot": Vector3(-16, 25, 0)}, DuelClip.IN)
	else:
		c.tracks[&"hips"][1][1] = Vector3(-0.04, -0.16, -0.30) if chop else Vector3(-0.04, -0.135, -0.41)
		c.tracks[&"chest"][1][1] = Vector3(22, 10, -6) if chop else Vector3(19, -8, 4)
		if chop:
			c.tracks[&"head"][0][1] = Vector3(-13, -12, -6)
			c.tracks[&"hips_rot"][1][1] = Vector3(3, -6, -9)
			c.tracks[&"hips"][2][1] = Vector3(-0.04, -0.14, -0.32)
			c.tracks[&"chest"][2][1] = Vector3(23, 8, -7)
		elif arrow:
			c.tracks[&"chest"][0][1] = Vector3(-12, 39, -13)
			c.tracks[&"hips_rot"][0][1] = Vector3(-8, 4, -4)
			c.tracks[&"hips"][1][1] = Vector3(0, -0.09, -0.30)
			c.tracks[&"hips"][2][1] = Vector3(0, -0.07, -0.26)
			c.tracks[&"chest"][1][1] = Vector3(26, 16, -10)
			if actor.rig.has_string:
				c.tracks[&"hand_r"][1][1] = Vector3(0.44, -0.32, 0.45)
				c.tracks[&"hand_r"].insert(2, [0.60, &"stay", DuelClip.HOLD])
		elif bolt:
			c.tracks[&"hips"][1][1] = Vector3(0, -0.18, -0.52)
			c.tracks[&"hips"][2][1] = Vector3(0, -0.17, -0.50)
			c.tracks[&"chest"][0][1] = Vector3(-35, 6, 0)
			c.tracks[&"chest"][1][1] = Vector3(9, -3, 2)
			c.tracks[&"chest"][2][1] = Vector3(32, -6, 4)
		c.at(&"land", catch)
		c.step(&"foot_l", 0.62, 0.80, null)
		c.step(&"foot_r", 0.74, 0.94, null)
		c.key(0.94, {&"foot_l_rot": null, &"foot_r_rot": null})


## Start widening while the loser is still on the way down.
static func held_finish(plan: DuelExchange) -> bool:
	return plan.shot and plan.crit and (plan.lethal or DuelStyles.is_bow(plan.attacker.style)) and plan.spell.is_empty()
