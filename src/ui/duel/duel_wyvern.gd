class_name DuelWyvern
extends DuelMount
## A wyvern under its rider (assets/models/duel/beast_wyvern_<name>.glb, built by tools/duel_rig/models/wyvern.py).
##
## What it shares with a horse comes from DuelMount: the seat, stirrups, reins, trailing tail, faces and outlines. Its own are the
## two legs with paws, which it draws up in flight, and the wings: they are its arms, and on the ground it leans on their wrists. The arm and three fingers of a wing are bones that turn; the
## skin between them hangs on a net of bones that only move: on the arm, on the fingers, and between them, where the skin
## folds when they come together.

const SADDLE: Vector3 = Vector3(0.0, 0.850, -0.005)
const IRON: Vector3 = Vector3(0.250, 0.425, 0.050)
const WITHERS: Vector3 = Vector3(0.0, 0.58, 0.16)
const LOINS: Vector3 = Vector3(0.0, 0.545, -0.325)
## The eight keys of a wing beat from Astra's study: share of the beat, elevation of arm, forearm and hand, fan.
const BEAT: Array[Array] = [
	[0.000, 62.0, 74.0, 66.0, 68.0], [0.127, 40.0, 58.0, 38.0, 78.0], [0.255, 10.0, 4.0, -4.0, 82.0], [0.382, -34.0, -46.0, -44.0, 74.0],
	[0.527, -30.0, -14.0, -62.0, 40.0], [0.691, 30.0, 52.0, -40.0, 30.0], [0.855, 50.0, 68.0, 26.0, 58.0], [1.000, 62.0, 74.0, 66.0, 68.0],
]
## Where the paws are drawn up to in flight, in the resting trunk, and how far they hang down there; trailed behind, they point back.
const DRAWN: Vector3 = Vector3(0.160, 0.215, -0.400)
const HANGS: float = 62.0
const PAWS: Array[String] = ["hl", "hr"]
## Where the joint of the wrist and the middle of a paw are when it stands, in the fighter's space.
const WRIST: Vector3 = Vector3(0.318, 0.056, 0.080)
const PAW: Vector3 = Vector3(0.186, 0.0, -0.415)
## Outside of the thigh, and how much further back the paws stand then.
const THIGH: float = 0.262
const BEHIND: float = 0.060
## How much higher the rider flies for a wyvern of twice the size.
const RISES: float = 0.55
## How much higher it draws up its paws, and how much flatter it strokes its wings close to the ground.
const DRAWN_IN: float = 0.14
const FLATTER: float = 0.90
## In the air claws and wings keep this far off the ground.
const CLEAR: float = 0.012
## Bones of a wing that can meet the ground.
const LOW_ONES: Array[String] = ["whand_%s", "finger_%s_00", "finger_%s_01", "finger_%s_10", "finger_%s_11", "finger_%s_20", "finger_%s_21"]

## Metres the skin bulges and degrees the finger tips bend for every metre per second of the hand of the wing.
const SKIN_LAG: float = 0.020
const TIP_LAG: float = 4.0
## Seconds the skin takes to follow.
const FOLLOWS: float = 0.045
## Degrees one piece of the tail bends against the one before it, beyond its shape in rest and the curl asked for.
const TAIL_BEND: float = 15.0
## The tail is kept this far above the ground.
const TAIL_FLOOR: float = 0.075
## Its root is thicker.
const TAIL_ROOT: float = 0.120

var _wing: DuelWingPose = null
## Degrees the wings are held higher than their pose because the ground is in the way, left and right.
var _raised: Dictionary = {"l": 0.0, "r": 0.0}
## Way from the wrist to the tip of its claw in the resting model.
const _thumb: Vector3 = Vector3(0.64, 0.0, 0.78)
## Speed of the hand of the wing against the air, upwards, as the skin feels it, and where hand and trunk were before.
## The wings of the next frame bend to it: solving them once more in this one would cost as much again and show nothing.
var _stroke: float = 0.0
var _hand: Vector3 = Vector3.ZERO
var _hand_was: Vector3 = Vector3.INF
var _trunk_was: Vector3 = Vector3.INF


func setup(key: String, rider: DuelRig) -> bool:
	# It has no forelegs: whoever asks for them hears that they carry nothing.
	planted["fl"] = false
	planted["fr"] = false
	if not super.setup(key, rider):
		return false
	seat_at = SADDLE
	tread_at = IRON
	return true


## Standing on paws and wrists with the trunk turned by `yaw` degrees at `at`: what the four channels have to say, because like a
## horse's hooves they are places on the ground and do not follow the trunk by themselves.
static func stance(yaw: float, at: Vector3 = Vector3.ZERO) -> Dictionary:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	var m: Vector3 = Vector3(-1, 1, 1)
	return {
		&"hoof_hl": b * PAW + at - PAW, &"hoof_hr": b * (PAW * m) + at - PAW * m,
		&"wrist_l": b * WRIST + at - WRIST, &"wrist_r": b * (WRIST * m) + at - WRIST * m,
	}


func new_pose() -> DuelRidePose:
	return DuelWingPose.new()


func style_for(_reach: float) -> String:
	return DuelStyles.WYVERN


## What swings on it and where the cape of the rider comes to lie.
func _hang() -> PackedVector3Array:
	_tail = _strand(["tail_0", "tail_1", "tail_2", "tail_3", "tail_4", "tail_5", "tail_6", "tail_7"], 120.0, 17.0, 4.0)
	var corners: PackedVector3Array = PackedVector3Array()
	for x: float in [-1.0, 1.0]:
		for c: Array in [[0.10, 0.800, -0.13], [0.155, 0.71, -0.13], [0.165, 0.58, -0.13], [0.06, 0.745, -0.27], [0.14, 0.68, -0.27], [0.17, 0.56, -0.29], [0.04, 0.69, -0.42], [0.11, 0.62, -0.42]]:
			corners.append(Vector3(c[0] * x, c[1], c[2]))
	return corners


func _hoof_bone(leg: String) -> int:
	return _id["%shoof_%s" % [leg[0], leg[1]]]


# ---------------------------------------------------------------------------
# Trunk, neck and legs
# ---------------------------------------------------------------------------

func _solve_animal(p: DuelRidePose) -> void:
	_wing = p as DuelWingPose
	if _wing == null:
		_wing = DuelWingPose.new().fold()
		for c: StringName in p.channels():
			_wing.set(c, p.get(c))
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(p.ride_rot.y))
	var tipped: Vector3 = Vector3(p.ride_rot.x, 0.0, p.ride_rot.z)
	var pivot: Vector3 = (LOINS if tipped.x < 0.0 else WITHERS).lerp(MIDDLE, _wing.air)
	var whole: Transform3D = Transform3D(yaw, _fitted(p.ride)) * _about(pivot, _basis(tipped))
	var marks: Dictionary = {}
	for _pass: int in range(2):
		_solve_trunk(whole, p.loin)
		var drop: float = 0.0
		for leg: String in PAWS:
			marks[leg] = _paw(leg, yaw, whole)
			planted[leg] = marks[leg]["down"]
			if planted[leg]:
				drop = maxf(drop, _short_of(leg, marks[leg]))
		for side: String in ["l", "r"]:
			drop = maxf(drop, _arm_short(side) * _wing.lean)
		if drop < 0.0005:
			break
		whole.origin.y -= minf(drop, MAX_DROP)
	_solve_neck(p, 0.0, 0.0)
	for leg: String in PAWS:
		_solve_hind(leg, marks[leg])
	_solve_wings()


## The clips say where the rider flies; a bigger wyvern hangs lower under the same rider, as far as its paws allow.
func _fitted(ride: Vector3) -> Vector3:
	if size == 1.0:
		return ride
	var high: float = (seat_at.y + ride.y + (size - 1.0) * RISES) / size - seat_at.y
	return Vector3(ride.x / size, lerpf(ride.y, high, _wing.air), ride.z / size)


## The same way for a paw or a wrist whose `place` on the ground is given: see stance(). How far it turns with the trunk grows
## with the animal, how far it goes does not.
func _under_trunk(own: Vector3, place: Vector3) -> Vector3:
	var turned: Vector3 = Basis(Vector3.UP, deg_to_rad(_now.ride_rot.y)) * place - place
	return turned + (own - turned) * Vector3(1.0 / size, 1.0, 1.0 / size)


func _solve_trunk(whole: Transform3D, round_: float) -> void:
	_xf[_id["root"]] = Transform3D.IDENTITY
	_xf[_id["body"]] = whole * _rest[_id["body"]]
	_put("hips", whole.basis * _basis(Vector3(-0.75 * round_, 0, 0)))
	_put("chest", whole.basis * _basis(Vector3(0.25 * round_, 0, 0)))
	_put("saddle", whole.basis)
	for side: String in ["l", "r"]:
		_put("hfem_" + side, _xf[_id["hips"]].basis)


func _solve_neck(p: DuelRidePose, _g: float, _wave: float) -> void:
	var b: Basis = _xf[_id["chest"]].basis
	for i: int in range(3):
		b = b * _basis(p.neck * NECK_SHARES[i])
		_put("neck_%d" % i, b)
	var head: Basis = b * _basis(Vector3(-0.75 * p.neck.x, 0.0, 0.0) + p.poll)
	_put("head", head)
	_put("jaw", head * _basis(Vector3(p.jaw, 0, 0)))


## Where a paw is: {"at": its joint, "sole": turn of the paw, "toes": turn of the toes, "down": carries weight}.
func _paw(leg: String, yaw: Basis, whole: Transform3D) -> Dictionary:
	var rest: Vector3 = _rest[_hoof_bone(leg)].origin
	var toe: Vector3 = _rest[_id["%stoe_%s" % [leg[0], leg[1]]]].origin - rest
	var own: Vector3 = _wing.get(StringName("hoof_" + leg))
	if size != 1.0:
		own = _under_trunk(own, PAW * Vector3(1.0 if leg[1] == "l" else -1.0, 1, 1)).lerp(own + Vector3.UP * (size - 1.0) * DRAWN_IN, _wing.air)
	var fold: float = clampf(own.y * 420.0, 0.0, 48.0)
	rest.z -= BEHIND * _wing.lean
	var above: float = maxf(own.y, 0.0)
	var sole: Basis = yaw * _basis(Vector3(fold, 0, 0))
	# It rolls over its toes, which stay where they are.
	var at: Vector3 = Vector3(rest.x, 0.0, rest.z) + own * Vector3(1, 0, 1) + yaw * toe * Vector3(1, 0, 1) + Vector3.UP * (rest.y + toe.y + above) - sole * toe
	var toes: Basis = yaw * _basis(Vector3(fold * 0.45, 0, 0))
	if _wing.air > 0.0:
		var out: float = 1.0 if leg[1] == "l" else -1.0
		var up: Vector3 = whole * (DRAWN * Vector3(out, 1, 1) + own)
		var hang: Basis = whole.basis * _basis(Vector3(maxf(-26.0, HANGS - own.z * 220.0), 0, 0))
		at = at.lerp(up, _wing.air)
		toes = toes.slerp(hang * _basis(Vector3(16.0, 0, 0)), _wing.air)
		sole = sole.slerp(hang, _wing.air)
		if size > 1.0:
			var low: float = _lowest(_hoof_bone(leg), Transform3D(sole, at))
			low = minf(low, _lowest(_id["%stoe_%s" % [leg[0], leg[1]]], Transform3D(toes, at + sole * toe)))
			at.y += maxf(CLEAR - low, 0.0) * smoothstep(0.0, 0.25, _wing.air)
	return {"at": at, "sole": sole, "toes": toes, "down": own.y < 0.004 and _wing.air < 0.02}


func _lowest(b: int, at: Transform3D) -> float:
	var low: float = INF
	for q: Vector3 in _hulls.get(b, PackedVector3Array()):
		low = minf(low, (at * q).y)
	return low


func _short_of(leg: String, paw: Dictionary) -> float:
	var to: Vector3 = paw["at"]
	var from: Vector3 = _xf[_id["hfem_" + leg[1]]].origin
	var full: float = _hind_group(leg[1]).length() + _span("hshin_", "hcan_", leg[1])
	var flat: float = Vector2(from.x - to.x, from.z - to.z).length()
	return maxf(0.0, from.y - to.y - sqrt(maxf(full * full * 0.985 - flat * flat, 0.0)))


## How much too high the shoulder is for the wrist on the ground.
func _arm_short(side: String) -> float:
	var out: Vector3 = Vector3(1, 1, 1) if side == "l" else Vector3(-1, 1, 1)
	var from: Vector3 = _xf[_id["chest"]] * (_rest[_id["chest"]].affine_inverse() * _rest[_id["wing_" + side]].origin)
	var to: Vector3 = WRIST * out + _under_trunk(_wing.wrist_l if side == "l" else _wing.wrist_r, WRIST * out)
	var full: float = (_span("wing_", "wfore_", side) + _span("wfore_", "whand_", side)) * 0.992
	return maxf(0.0, from.y - to.y - sqrt(maxf(full * full - Vector2(from.x - to.x, from.z - to.z).length_squared(), 0.0)))


func _hind_group(side: String) -> Vector3:
	return _rest[_id["hshin_" + side]].origin - _rest[_id["hfem_" + side]].origin + _rest[_id["hhoof_" + side]].origin - _rest[_id["hcan_" + side]].origin


func _solve_hind(leg: String, paw: Dictionary) -> void:
	var side: String = leg[1]
	var fem: int = _id["hfem_" + side]
	var shin: int = _id["hshin_" + side]
	var can: int = _id["hcan_" + side]
	var from: Vector3 = _xf[fem].origin
	var base: Basis = _xf[_id["hips"]].basis
	# Thigh and hock stay side by side, together they act as one bone.
	var group: Vector3 = _hind_group(side)
	var rest_s: Vector3 = _rest[can].origin - _rest[shin].origin
	var out: float = 0.30 if side == "l" else -0.30
	var bent: Array[Vector3] = DuelRig._bend(from, paw["at"], group.length(), rest_s.length(), base.z + base.x * out, 1.05)
	var stretch: float = (bent[0] - from).length() / group.length()
	var outer: Basis = _turned(group, bent[0] - from, base)
	var inner: Basis = _turned(rest_s, bent[1] - bent[0], base)
	_xf[fem].basis = outer
	_xf[shin] = Transform3D(inner, from + outer * (_rest[shin].origin - _rest[fem].origin) * stretch)
	_xf[can] = Transform3D(outer, _xf[shin].origin + inner * rest_s * stretch)
	_put_paw(leg, bent[1], paw)


func _put_paw(leg: String, at: Vector3, paw: Dictionary) -> void:
	_xf[_hoof_bone(leg)] = Transform3D(paw["sole"], at)
	_put("%stoe_%s" % [leg[0], leg[1]], paw["toes"])


## From the mask to the hand, or to the front of the saddle when nobody holds them. They run outside the thick neck.
func _solve_reins() -> void:
	var head: Transform3D = _xf[_id["head"]] * _rest[_id["head"]].affine_inverse()
	var body: Transform3D = _xf[_id["body"]] * _rest[_id["body"]].affine_inverse()
	var hand: String = "hand_l" if _rider.weapon_side == "r" else "hand_r"
	var end: Vector3 = (body * Vector3(0.0, 0.870, 0.125)).lerp(_rider.bone_position(hand) / size, smoothstep(0.80, 1.0, _seated))
	var neck: Vector3 = _xf[_id["neck_1"]].origin
	for side: String in ["l", "r"]:
		var out: Vector3 = body.basis.x * (1.0 if side == "l" else -1.0)
		var from: Vector3 = head * _rest[_id["rein_%s_0" % side]].origin
		var by: Vector3 = neck + out * 0.158 + (from + end) * 0.10 - neck * 0.20 + Vector3.UP * 0.035
		# A curve that passes the neck at its side: twice the way out there, less what the ends give.
		var bend: Vector3 = by * 2.0 - (from + end) * 0.5
		for i: int in range(6):
			var t: float = float(i) / 5.0
			var q: Vector3 = from * (1.0 - t) * (1.0 - t) + bend * 2.0 * t * (1.0 - t) + end * t * t
			_xf[_id["rein_%s_%d" % [side, i]]] = Transform3D(Basis.IDENTITY, q)


# ---------------------------------------------------------------------------
# What comes later than the trunk
# ---------------------------------------------------------------------------

func apply(delta: float) -> void:
	if delta > 0.0001:
		var hand: Vector3 = _hand
		var trunk: Vector3 = _xf[_id["chest"]].origin
		if _hand_was != Vector3.INF:
			var up: Vector3 = _xf[_id["chest"]].basis.y
			var speed: float = (hand.y - _hand_was.y) / delta + 0.6 * (trunk - _trunk_was).dot(up) / delta
			_stroke += (clampf(speed, -9.0, 9.0) - _stroke) * (1.0 - exp(-delta / FOLLOWS))
		_hand_was = hand
		_trunk_was = trunk
	super.apply(delta)


func settle() -> void:
	super.settle()
	_stroke = 0.0
	_hand_was = Vector3.INF


## How far the animal is above the ground it would stand on.
func lift() -> float:
	return maxf(0.0, _xf[_id["body"]].origin.y - _rest[_id["body"]].origin.y) * 0.45 * size


## The tail follows the trunk through the air, every piece later than the one before it. `tip` curls its end upwards.
func _swing(s: _Strand, dt: float) -> void:
	if s != _tail:
		super._swing(s, dt)
		return
	var b: Basis = _root_basis(s)
	var at: Vector3 = _xf[s.anchor] * (_rest[s.anchor].affine_inverse() * _rest[s.bones[0]].origin)
	var curl: float = _wing.tip if _wing != null else 0.0
	var n: int = s.points.size()
	if s.points.is_empty():
		var q: Vector3 = at
		for o: Vector3 in s.offsets:
			q += b * o
			s.points.append(q)
		s.last = s.points.duplicate()
		return
	var from: Vector3 = at
	for i: int in range(n):
		var now: Vector3 = s.points[i]
		if i > 0:
			b = b * _basis(Vector3(-curl / float(n - 1), 0.0, 0.0))
		var home_: Vector3 = from + b * s.offsets[i]
		var soft: float = 1.0 - 0.55 * float(i) / float(n - 1)
		var v: Vector3 = (now - s.last[i]) / dt
		v += ((home_ - now) * s.stiffness * soft - v * s.drag + Vector3.DOWN * s.weight * 0.35) * dt
		var next: Vector3 = now + v * dt
		next = from + (next - from).normalized() * s.offsets[i].length()
		# It may swing round the croup but not forward over the flank and the rider's leg.
		var ahead: Vector3 = _xf[s.anchor].basis.z
		next -= ahead * maxf((next - at).dot(ahead) + 0.03, 0.0)
		next = from + (next - from).normalized() * s.offsets[i].length()
		var straight: Vector3 = home_ - from
		var bent: float = straight.angle_to(next - from)
		if bent > deg_to_rad(TAIL_BEND):
			next = from + straight.normalized().slerp((next - from).normalized(), deg_to_rad(TAIL_BEND) / bent) * s.offsets[i].length()
		var ground: float = lerpf(TAIL_ROOT, TAIL_FLOOR, minf(float(i) / 4.0, 1.0)) if size > 1.0 else TAIL_FLOOR
		if next.y < ground and (from.y > ground or size > 1.0):
			# It glides along the ground and keeps its length.
			var flat: Vector3 = (next - from) * Vector3(1, 0, 1)
			var down: float = clampf(from.y - ground, -s.offsets[i].length() * 0.8, INF)
			next = from + Vector3.DOWN * down + flat.normalized() * sqrt(maxf(s.offsets[i].length_squared() - down * down, 0.0))
		s.last[i] = now
		s.points[i] = next
		b = Basis(DuelRig._arc(b * s.offsets[i], next - from)) * b
		from = next


# ---------------------------------------------------------------------------
# Wings
# ---------------------------------------------------------------------------

## Elevation of arm, forearm and hand, and the fan, at a point of the wing beat.
static func beat_at(beat: float) -> Vector4:
	var t: float = fposmod(beat, 1.0)
	var n: int = BEAT.size() - 1
	for i: int in range(n):
		if t <= float(BEAT[i + 1][0]):
			var u: float = (t - float(BEAT[i][0])) / (float(BEAT[i + 1][0]) - float(BEAT[i][0]))
			var out: Vector4 = Vector4.ZERO
			for k: int in range(4):
				out[k] = cubic_interpolate(BEAT[i][k + 1], BEAT[i + 1][k + 1], BEAT[(i + n - 1) % n][k + 1], BEAT[(i + 2) % n if i + 2 > n else i + 2][k + 1], u)
			return out
	return Vector4(BEAT[0][1], BEAT[0][2], BEAT[0][3], BEAT[0][4])


## Turns a bone that rests in the level plane at `rest` degrees backwards to where `way` wants it.
static func _aimed(way: Vector3, rest: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(way.y)) * Basis(Vector3.BACK, deg_to_rad(way.x)) * Basis(Vector3.RIGHT, deg_to_rad(way.z)) * Basis(Vector3.UP, deg_to_rad(-rest))


static func _back_of(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.z, d.x))


func _at(bone_name: String) -> Vector3:
	return _rest[_id[bone_name + "_l"]].origin


func _solve_wings() -> void:
	if _wing.lean > 0.0:
		_solve_wing(["l"])
		_solve_wing(["r"])
	else:
		_solve_wing(["l", "r"])
	if size == 1.0 or _wing.lean > 0.99:
		return
	# A wing that would strike the ground is held higher, each side for itself.
	for side: String in ["l", "r"]:
		for _pass: int in range(4):
			var shoulder: Vector3 = _xf[_id["wing_" + side]].origin
			var deep: float = 0.0
			var far: float = 1.0
			for bone_name: String in LOW_ONES:
				var b: int = _id[bone_name % side]
				var below: float = CLEAR - _lowest(b, _xf[b])
				if below > deep:
					deep = below
					far = maxf(Vector2(_xf[b].origin.x - shoulder.x, _xf[b].origin.z - shoulder.z).length(), 0.35)
			if deep < 0.002:
				break
			_raised[side] = minf(_raised[side] + rad_to_deg(atan2(deep, far)) * 1.1, 75.0)
			_solve_wing([side])
		_raised[side] = 0.0


## Direction of a bone as the pose gives it: degrees up and back, with the turn about its length left as it is.
static func _angles(d: Vector3, turn: float) -> Vector3:
	return Vector3(rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0))), _back_of(d), turn)


static func _between(a: Vector3, b: Vector3, t: float) -> Vector3:
	return Vector3(lerpf(a.x, b.x, t), a.y + wrapf(b.y - a.y, -180.0, 180.0) * t, lerpf(a.z, b.z, t))


## Solves the left wing and gives it to these sides. Leaning, each has a place of its own on the ground.
func _solve_wing(sides: Array[String]) -> void:
	var p: DuelWingPose = _wing
	var chest: Transform3D = _xf[_id["chest"]] * _rest[_id["chest"]].affine_inverse()
	var arm: Vector3 = p.wing_arm
	var fore: Vector3 = p.wing_fore
	var hand: Vector3 = p.wing_hand
	var fan: float = p.fan
	var billow: float = p.billow
	var curl: float = p.curl
	var strokes: float = p.flap * minf(p.beat.length(), 1.0)
	if strokes > 0.0:
		var now: Vector4 = beat_at(atan2(p.beat.y, p.beat.x) / TAU)
		arm = arm.lerp(Vector3(now.x, arm.y, 0.0), strokes)
		fore = fore.lerp(Vector3(now.y, fore.y, 0.0), strokes)
		hand = hand.lerp(Vector3(now.z, hand.y + 0.45 * (78.0 - now.w), 0.0), strokes)
		fan = lerpf(fan, now.w, strokes)
	if size > 1.0:
		var over: float = _xf[_id["body"]].origin.y - _rest[_id["body"]].origin.y
		var flat: float = 1.0 - (size - 1.0) * FLATTER * smoothstep(0.45, 0.05, over) * (1.0 - p.lean)
		arm.x = maxf(arm.x, arm.x * flat)
		fore.x = maxf(fore.x, fore.x * flat)
		hand.x = maxf(hand.x, hand.x * flat)
	var higher: float = float(_raised[sides[0]]) * (1.0 - p.lean)
	arm.x += higher
	fore.x += higher
	hand.x += higher
	# The air holds against the stroke: the skin bulges and the finger tips come later.
	billow += clampf(-SKIN_LAG * _stroke, -0.05, 0.075)
	curl += clampf(TIP_LAG * _stroke, -17.0, 17.0)
	var s: Vector3 = _at("wing")
	var e: Vector3 = _at("wfore")
	var w: Vector3 = _at("whand")
	var thumb: Basis = Basis.IDENTITY
	if p.lean > 0.0:
		var out: Vector3 = Vector3(1, 1, 1) if sides[0] == "l" else Vector3(-1, 1, 1)
		var own: Vector3 = _under_trunk(p.wrist_l if sides[0] == "l" else p.wrist_r, WRIST * (Vector3.ONE if sides[0] == "l" else Vector3(-1, 1, 1)))
		var yaw: Basis = Basis(Vector3.UP, deg_to_rad(p.ride_rot.y))
		var spot: Vector3 = (chest.affine_inverse() * (WRIST * out + own)) * out
		var bent: Array[Vector3] = DuelRig._bend(s, spot, (e - s).length(), (w - e).length(), Vector3(0.45, 0.15, -1.0), 1.0)
		arm = _between(arm, _angles(bent[0] - s, arm.z), p.lean)
		fore = _between(fore, _angles(bent[1] - bent[0], fore.z), p.lean)
		# The thumb lies on the ground and points ahead, a little outwards.
		var flat: Basis = Basis.from_scale(out) * chest.basis.inverse() * yaw * Basis.from_scale(out)
		thumb = flat * Basis(Vector3.UP, atan2(0.30, 1.0)) * Basis(Vector3.UP, -atan2(_thumb.x, _thumb.z))
	var place: Dictionary = {}
	var turn: Dictionary = {}
	turn["wing"] = _aimed(arm, _back_of(e - s))
	place["wing"] = s
	turn["wfore"] = _aimed(fore, _back_of(w - e))
	place["wfore"] = s + turn["wing"] * (e - s)
	var first: float = _back_of(_rest[_id["finger_l_01"]].origin - w)
	var last: float = _back_of(_rest[_id["finger_l_21"]].origin - w)
	turn["whand"] = _aimed(hand, first)
	var wrist: Vector3 = place["wfore"] + turn["wfore"] * (w - e)
	place["whand"] = wrist
	turn["thumb"] = (turn["whand"] as Basis).slerp(thumb, p.lean)
	place["thumb"] = wrist
	var open: float = fan / (last - first)
	var knuckle: Array[Vector3] = []
	var ends: Array[Vector3] = []
	var up: Array[Vector3] = []
	for i: int in range(3):
		var mid: Vector3 = _rest[_id["finger_l_%d1" % i]].origin
		var own: float = _back_of(mid - w)
		var b: Basis = turn["whand"] * Basis(Vector3.UP, deg_to_rad((own - first) * (open - 1.0)))
		var end: Vector3 = _rest[_id["skin_%s_l" % ["g0e", "g1e", "c4"][i]]].origin
		var more: float = wrapf(_back_of(end - mid) - own, -180.0, 180.0)
		var axis: Vector3 = (mid - w).normalized().cross(Vector3.UP)
		var b2: Basis = b * Basis(axis, deg_to_rad(-curl)) * Basis(Vector3.UP, deg_to_rad(more * (open - 1.0) * 0.6))
		turn["finger_%d0" % i] = b
		place["finger_%d0" % i] = wrist
		turn["finger_%d1" % i] = b2
		place["finger_%d1" % i] = wrist + b * (mid - w)
		knuckle.append(place["finger_%d1" % i])
		ends.append(knuckle[i] + b2 * (end - mid))
		up.append(b.y)
	var net: Dictionary = {}
	var facing: Dictionary = {}
	for i: int in range(5):
		var on: String = ["wing", "wing", "wfore", "wfore", "whand"][i]
		net["a%d" % i] = (place[on] as Vector3) + (turn[on] as Basis) * (_at("skin_a%d" % i) - _at(on))
		facing["a%d" % i] = (turn[on] as Basis).y
	_hand = knuckle[1]
	net["g0m"] = knuckle[0]
	net["g0e"] = ends[0]
	net["g1m"] = knuckle[1]
	net["g1e"] = ends[1]
	net["b4"] = knuckle[2]
	net["c4"] = ends[2]
	facing["g0m"] = up[0]
	facing["g0e"] = up[0]
	facing["g1m"] = up[1]
	facing["g1e"] = up[1]
	facing["b4"] = up[2]
	facing["c4"] = up[2]
	net["b0"] = _at("skin_b0")
	net["c0"] = _at("skin_c0")
	# From the flank to the last finger: straight while it is stretched, in soft folds when there is too much of it.
	var chord: Vector3 = (net["c4"] as Vector3) - (net["c0"] as Vector3)
	var loose: float = maxf(0.0, _at("skin_c4").distance_to(_at("skin_c0")) - chord.length())
	for i: int in range(1, 4):
		var u: float = float(i) / 4.0
		var c: Vector3 = (net["c0"] as Vector3) + chord * u
		var from: Vector3 = net["a%d" % i]
		var ahead: Vector3 = ((net["a%d" % mini(i + 1, 4)] as Vector3) - (net["a%d" % (i - 1)] as Vector3)).normalized()
		var n: Vector3 = (chord.normalized() + ahead * 0.3).cross(c - from)
		n = n.normalized() if n.length_squared() > 0.0001 else (facing["a%d" % i] as Vector3)
		if n.dot(facing["a%d" % i]) < 0.0 and loose < 0.25:
			n = -n
		var wave: float = minf(loose * 0.10, 0.030) * (1.0 if i % 2 == 1 else -1.0)
		c += n * (wave + billow * 0.7 * sin(u * PI)) + Vector3.DOWN * minf(loose * 0.10, 0.05) * sin(u * PI)
		var half: Vector3 = (from + c) * 0.5 + n * billow
		if p.lean > 0.0:
			# Folded, it lies over the thigh.
			c.x = lerpf(c.x, maxf(c.x, THIGH), p.lean)
			half.x = lerpf(half.x, maxf(half.x, THIGH), p.lean)
		net["c%d" % i] = c
		net["b%d" % i] = half
		facing["b%d" % i] = n
		facing["c%d" % i] = n
	facing["b0"] = facing["b1"]
	facing["c0"] = facing["c1"]
	for k: int in range(2):
		var i: int = 2 - k
		for z: String in ["m", "e"]:
			var a: Vector3 = net[("b4" if z == "m" else "c4") if k == 0 else "g1" + z]
			var b: Vector3 = net[("g1" if k == 0 else "g0") + z]
			var wide: float = _at("skin_f%d%s" % [k, z]).distance_to(_at("skin_" + (("g1" if k == 0 else "g0") + z))) * 2.0
			var deep: float = 0.5 * sqrt(maxf(wide * wide - a.distance_squared_to(b), 0.0))
			var n: Vector3 = (up[i] + up[i - 1]).normalized()
			net["f%d%s" % [k, z]] = (a + b) * 0.5 + n * (minf(deep * 0.16, 0.030) + billow)
			facing["f%d%s" % [k, z]] = n
	for side: String in sides:
		var m: Vector3 = Vector3(1, 1, 1) if side == "l" else Vector3(-1, 1, 1)
		var mirror: Basis = Basis.from_scale(m)
		for bone_name: String in turn:
			var full: String = bone_name + "_" + side if not bone_name.begins_with("finger") else "finger_%s_%s" % [side, bone_name.right(2)]
			_xf[_id[full]] = chest * Transform3D(mirror * (turn[bone_name] as Basis) * mirror, (place[bone_name] as Vector3) * m)
		for q: String in net:
			# The net carries the skin by its places alone, so what lies between two points is a straight mixture of them.
			var y: Vector3 = ((facing[q] as Vector3) * m).normalized()
			var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			_xf[_id["skin_%s_%s" % [q, side]]] = chest * Transform3D(Basis(x * 0.001, y, x.cross(y) * 0.001), (net[q] as Vector3) * m)
