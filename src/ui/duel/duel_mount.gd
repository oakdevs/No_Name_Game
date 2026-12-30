class_name DuelMount
extends Node3D
## The animal under a rider (assets/models/duel/beast_<name>.glb, built by tools/duel_rig/build_mounts.py).
##
## It belongs to the rider's DuelRig, which asks seat() for every pose: the animal is posed first, then the rider on it.
## Legs are solved from the hooves up. In a gallop the hoofprints depend on nothing but the distance covered, so a hoof
## on the ground cannot slide, however fast or slow the animal goes. Tail, mane, reins and straps follow in apply().

const MODEL_DIR: String = DuelRig.MODEL_DIR
## Model of the rider -> model of the animal.
const BEASTS: Dictionary = {
	"aldric": "horse_aldric",
	"cavalier_1": "horse_cavalier",
	"paladin": "horse_paladin",
	"vexis": "wyvern_vexis",
	"wyvern_rider": "wyvern_teal",
}
## The same rider with a sword in the hand is a model of its own under this name, on the same animal.
const WITH_SWORD: String = "_sword"
## A weapon that reaches further than this is a lance.
const LANCE: float = 0.70
## Further from the middle of the stage than a fighter on foot: room for the animal and for a run-up.
const HOME: float = 1.70
## A big animal stands further back still, by this share of what it is above its model.
const HEAD_ROOM: float = 0.50
## Giants need room for their arms: from this size on they stand further back, by this share of what is above it.
const GIANT: float = 1.22
const ELBOW_ROOM: float = 0.9
## Metres covered by one stride, and by the body while one hoof is on the ground.
const STRIDE: float = 1.46
const STANCE: float = 0.50
## When each hoof lands (share of a stride) and where, from its place in rest: far hind, near hind, far fore, near fore.
const LANDS: Dictionary = {"hl": 0.0, "hr": 0.17, "fl": 0.36, "fr": 0.54}
const AHEAD: Dictionary = {"hl": 0.265, "hr": 0.275, "fl": 0.235, "fr": 0.255}
## How high and how folded a hoof is carried forward in the gallop.
const CARRY: Dictionary = {"h": 0.17, "f": 0.23}
const LEGS: Array[String] = ["fl", "fr", "hl", "hr"]
## Where the hips of a rider rest, the tread of the stirrup and the middle of the sole on it, in the resting animal.
## Degrees a rider can turn the head away from the chest.
const NECK: float = 70.0
const SEAT: Vector3 = Vector3(0.0, 0.845, 0.0)
const TREAD: Vector3 = Vector3(0.240, 0.418, 0.030)
const TREAD_DROP: float = 0.082
## How high the hips of a rider are above the leather of the saddle: that does not grow with the animal.
const ABOVE_SADDLE: float = 0.06
## The haunches the trunk rears on, the forehand it dips over, and the middle it rocks around.
const HAUNCH: Vector3 = Vector3(0.0, 0.62, -0.20)
const FOREHAND: Vector3 = Vector3(0.0, 0.60, 0.28)
const MIDDLE: Vector3 = Vector3(0.0, 0.62, 0.02)
const NECK_SHARES: Array[float] = [0.42, 0.32, 0.26]
const SUBSTEP: float = 1.0 / 120.0
const MAX_DROP: float = 0.16

## A hoof comes down: where (in the fighter's space) and how hard (0 to 1).
signal stepped(at: Vector3, force: float)

## The seat and the stirrups of this animal.
var seat_at: Vector3 = SEAT
var tread_at: Vector3 = TREAD
## How big the animal is against its model. It is posed in the measures of the model; the rider, and everybody who asks, gets
## those of the stage.
var size: float = 1.0

var materials: Array[StandardMaterial3D] = []
## Which hooves carry weight in the last solved pose, and their marks on the ground.
var planted: Dictionary = {}

var _skel: Skeleton3D = null
var _mesh: MeshInstance3D = null
var _id: Dictionary = {}
var _rest: Array[Transform3D] = []
var _parent: PackedInt32Array = PackedInt32Array()
var _xf: Array[Transform3D] = []
var _hulls: Dictionary = {}
var _rider: DuelRig = null
var _croup: int = -1
var _faces: Array[StandardMaterial3D] = []
var _overlay: StandardMaterial3D = null
var _out: DuelPose = DuelPose.new()
var _now: DuelRidePose = null
var _hung: Array[_Strand] = []
var _tail: _Strand = null
var _time_left: float = 0.0
var _in_air: Dictionary = {}
## The camera samples future poses without swinging the tail, mane, reins or stirrups.
## Carry their last live shapes with the trunk in those samples.
var _carried: Dictionary = {}
var _last_body: Transform3D = Transform3D.IDENTITY
var _seated: float = 1.0
static var _hull_cache: Dictionary = {}


## Something that hangs and trails: bones in a row, each a point on a spring towards where it rests.
class _Strand:
	var bones: PackedInt32Array = PackedInt32Array()
	var points: PackedVector3Array = PackedVector3Array()
	var last: PackedVector3Array = PackedVector3Array()
	var offsets: PackedVector3Array = PackedVector3Array()
	var anchor: int = -1
	var stiffness: float = 60.0
	var drag: float = 7.0
	var weight: float = 3.0


static func beast_of(key: String) -> String:
	var beast: String = String(BEASTS.get(key.trim_suffix(WITH_SWORD), ""))
	return beast if beast != "" and ResourceLoader.exists("%sbeast_%s.glb" % [MODEL_DIR, beast]) else ""


## Whether the animal stands in its place on all four hooves, so that something new can begin.
static func all_hooves_home(now: DuelPose, guard: DuelPose) -> bool:
	var a: DuelRidePose = now as DuelRidePose
	var b: DuelRidePose = guard as DuelRidePose
	if a == null or b == null:
		return true
	for leg: String in LEGS:
		var hoof: StringName = StringName("hoof_" + leg)
		if (a.get(hoof) as Vector3).distance_to(b.get(hoof) as Vector3) > 0.015:
			return false
	return a.ride.distance_to(b.ride) < 0.06 and absf(a.ride_rot.y - b.ride_rot.y) < 6.0


static func home(key: String, on_foot: float) -> float:
	return HOME + (FigureSizes.beast(beast_of(key)) - 1.0) * HEAD_ROOM if beast_of(key) != "" else on_foot + maxf(FigureSizes.duel(key) - GIANT, 0.0) * ELBOW_ROOM


func setup(key: String, rider: DuelRig) -> bool:
	var beast: String = beast_of(key)
	size = FigureSizes.beast(beast)
	scale = Vector3.ONE * size
	var scene: PackedScene = DuelModels.fetch("beast_" + beast) if beast != "" else null
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	add_child(model)
	_skel = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_mesh = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_mesh.layers = 1 | DuelStage.FIGURE_LAYER
	_mesh.custom_aabb = AABB(Vector3(-3.0, -0.5, -3.5), Vector3(6.0, 4.0, 8.0))
	for i: int in range(_skel.get_bone_count()):
		_id[_skel.get_bone_name(i)] = i
		_parent.append(_skel.get_bone_parent(i))
		_rest.append(_skel.get_bone_global_rest(i))
	_xf = _rest.duplicate()
	_rider = rider
	if not _hull_cache.has(beast):
		_hull_cache[beast] = _find_hulls()
	_hulls = _hull_cache[beast]
	_prepare_materials()
	var croup: PackedVector3Array = _hang()
	for i: int in range(croup.size()):
		croup[i] *= size
	_croup = rider.add_support(croup)
	return true


## The animal for this rider: a DuelWyvern has wings.
static func create(key: String) -> DuelMount:
	return DuelWyvern.new() if beast_of(key).begins_with("wyvern") else DuelMount.new()


## How a rider with a weapon of this reach fights on this animal.
func style_for(reach: float) -> String:
	return DuelStyles.RIDER if reach > LANCE else DuelStyles.RIDER_SWORD


## How far it is above the ground, for its ring: 0 on its feet.
func lift() -> float:
	return 0.0


## An empty pose with every channel this animal has.
func new_pose() -> DuelRidePose:
	return DuelRidePose.new()


## Prepares what swings on the animal and returns the corners of its croup, where the cape of the rider comes to lie.
func _hang() -> PackedVector3Array:
	_tail = _strand(["tail_0", "tail_1", "tail_2", "tail_3", "tail_4", "tail_5"], 62.0, 12.0, 26.0)
	for i: int in range(4):
		_strand(["mane_%d" % i], 90.0, 8.0, 3.0, Vector3(-0.03, -0.10, -0.07))
	_strand(["bib"], 130.0, 16.0, 9.0, Vector3(0.0, -0.17, 0.0))
	var corners: PackedVector3Array = PackedVector3Array()
	for x: float in [-1.0, 1.0]:
		for c: Array in [[0.055, 0.800, -0.13], [0.115, 0.765, -0.13], [0.170, 0.69, -0.13], [0.182, 0.55, -0.13], [0.055, 0.785, -0.26], [0.115, 0.745, -0.26], [0.16, 0.66, -0.27], [0.16, 0.55, -0.27], [0.05, 0.73, -0.325], [0.09, 0.66, -0.34]]:
			corners.append(Vector3(c[0] * x, c[1], c[2]))
	return corners


func _prepare_materials() -> void:
	for s: int in range(_mesh.mesh.get_surface_count()):
		var m: StandardMaterial3D = (_mesh.mesh.surface_get_material(s) as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_BACK
		if m.metallic > 0.5:
			m.metallic = 0.62
			m.roughness = maxf(m.roughness, 0.34)
		if m.resource_name.contains("_faces4") or _mesh.mesh.surface_get_material(s).resource_name.contains("_faces4"):
			m.uv1_scale.x = 0.25
			_faces.append(m)
		_mesh.set_surface_override_material(s, m)
		materials.append(m)
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1.0, 0.95, 0.88, 0.0)


## The outermost points of every bone's part, in the bone's own space.
func _find_hulls() -> Dictionary:
	var bind: PackedInt32Array = PackedInt32Array()
	for i: int in range(_mesh.skin.get_bind_count()):
		var bone_name: String = _mesh.skin.get_bind_name(i)
		bind.append(int(_id[bone_name]) if _id.has(bone_name) else _mesh.skin.get_bind_bone(i))
	var dirs: PackedVector3Array = DuelRig._sides()
	var best: Dictionary = {}
	var outer: Dictionary = {}
	for s: int in range(_mesh.mesh.get_surface_count()):
		var arrays: Array = _mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / maxi(verts.size(), 1)
		for i: int in range(verts.size()):
			var most: int = i * per
			for k: int in range(most + 1, i * per + per):
				if weights[k] > weights[most]:
					most = k
			var b: int = bind[bones[most]]
			if not best.has(b):
				var least: PackedFloat32Array = PackedFloat32Array()
				least.resize(dirs.size())
				least.fill(-INF)
				var none: PackedVector3Array = PackedVector3Array()
				none.resize(dirs.size())
				best[b] = least
				outer[b] = none
			for d: int in range(dirs.size()):
				var far: float = verts[i].dot(dirs[d])
				if far > best[b][d]:
					best[b][d] = far
					outer[b][d] = verts[i]
	var out: Dictionary = {}
	for b: int in outer:
		var unique: Dictionary = {}
		for q: Vector3 in outer[b]:
			unique[_rest[b].affine_inverse() * q] = true
		out[b] = PackedVector3Array(unique.keys())
	return out


# ---------------------------------------------------------------------------
# Asked by others
# ---------------------------------------------------------------------------

## Outermost points of the animal in the last solved pose.
func outline() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var by: Transform3D = Transform3D.IDENTITY
	if not _carried.is_empty():
		by = _xf[_id["body"]] * _last_body.affine_inverse()
	for b: int in _hulls:
		var pose: Transform3D = by * _xf[b] if _carried.has(b) else _xf[b]
		out.append_array(_grown(pose) * (_hulls[b] as PackedVector3Array))
		if size > 1.0 and _carried.has(b):
			# A long tail comes later than the trunk: both places have to be in the picture.
			out.append_array(_grown(_xf[b]) * (_hulls[b] as PackedVector3Array))
	return out


## From the measures of the model to those of the stage.
func _grown(at: Transform3D) -> Transform3D:
	return at if size == 1.0 else Transform3D(at.basis * size, at.origin * size)


func bone(bone_name: String) -> Vector3:
	return _xf[_id[bone_name]].origin * size


func bone_transform(bone_name: String) -> Transform3D:
	return Transform3D(_xf[_id[bone_name]].basis, _xf[_id[bone_name]].origin * size)


## The point on the ground below the middle of the animal, for its ring.
func shadow() -> Vector3:
	return (_xf[_id["body"]].origin + _xf[_id["hips"]].origin) * Vector3(0.5, 0.0, 0.5) * size


func set_face(face: StringName) -> void:
	# What the rider's face says is true for the animal as well, except that it does not fall when the rider does.
	var cell: int = [&"normal", &"effort", &"hurt"].find(face)
	if face == &"blink":
		cell = 3
	if _seated < 0.5:
		cell = 0
	for m: StandardMaterial3D in _faces:
		m.uv1_offset.x = 0.25 * float(maxi(cell, 0))


func set_flash(amount: float) -> void:
	_overlay.albedo_color.a = clampf(amount, 0.0, 1.0)
	_mesh.material_overlay = _overlay if amount > 0.01 else null


# ---------------------------------------------------------------------------
# The animal, then the rider on it
# ---------------------------------------------------------------------------

## Poses the animal and returns the rider's pose as an ordinary one, in the fighter's space.
func seat(given: DuelPose) -> DuelPose:
	var p: DuelRidePose = given as DuelRidePose
	if p == null:
		return given
	_now = p
	_seated = p.seat
	_solve_animal(p)
	_out.copy_from(p)
	if p.seat <= 0.0:
		return _out
	var saddle: Transform3D = _xf[_id["body"]] * _rest[_id["body"]].affine_inverse()
	var turn: Vector3 = saddle.basis.get_euler(EULER_ORDER_YXZ)
	# The rider's back gives way: the seat goes with the animal, the shoulders stay much more upright.
	var hips: Basis = Basis.from_euler(Vector3(turn.x * 0.72, turn.y, turn.z * 0.7), EULER_ORDER_YXZ) * _basis(p.hips_rot)
	var chest: Vector3 = p.chest - Vector3(rad_to_deg(turn.x) * 0.50, 0.0, rad_to_deg(turn.z) * 0.4)
	var middle: Vector3 = saddle * seat_at * size - saddle.basis.y * ABOVE_SADDLE * (size - 1.0)
	var at: Vector3 = middle + saddle.basis * p.hips - _rider.rest_position("hips")
	var k: float = p.seat
	_out.hips = p.hips.lerp(at, k)
	_out.hips_rot = p.hips_rot.lerp(hips.get_euler(EULER_ORDER_YXZ) * (180.0 / PI), k)
	_out.chest = p.chest.lerp(chest, k)
	for side: String in ["l", "r"]:
		var out: float = 1.0 if side == "l" else -1.0
		var foot: StringName = StringName("foot_" + side)
		var rot: StringName = StringName("foot_%s_rot" % side)
		var on: Vector3 = middle + saddle.basis * ((tread_at - seat_at) * _legs() * Vector3(out, 1.0, 1.0) + (p.get(foot) as Vector3))
		on -= _rider.rest_position(foot) * Vector3(1, 0, 1)
		var tip: Vector3 = p.get(rot)
		var turned: Vector3 = tip.lerp(tip + Vector3(rad_to_deg(turn.x) * 0.5, rad_to_deg(turn.y), 0.0), k)
		# On the ground a foot turns on its ball; in the stirrup the ankle has to stay where it is in the saddle.
		on += saddle.basis * _ankle_shift(side, tip) - _ankle_shift(side, turned)
		_out.set(foot, (p.get(foot) as Vector3).lerp(on, k))
		_out.set(rot, turned)
	_turn_head(p, k)
	return _out


## The rider keeps an eye on the opponent as far as a neck turns, and always over the same shoulder: the heading is
## counted on through half a turn, where the shorter way round would change sides.
func _turn_head(p: DuelRidePose, k: float) -> void:
	var chest: Basis = _basis(_out.hips_rot) * _basis(_out.chest)
	var way: float = p.ride_rot.y + p.hips_rot.y + p.chest.y
	var back: float = NECK * tanh(way * p.gaze / NECK)
	var now: Vector3 = chest.get_euler(EULER_ORDER_YXZ)
	var level: Basis = Basis.from_euler(Vector3(now.x * (1.0 - p.gaze), now.y - deg_to_rad(back), now.z * (1.0 - p.gaze)), EULER_ORDER_YXZ)
	var plain: Quaternion = chest.get_rotation_quaternion().slerp(Quaternion.IDENTITY, p.gaze)
	var head: Basis = Basis(plain.slerp(level.get_rotation_quaternion(), k)) * _basis(p.head)
	_out.gaze = 0.0
	_out.head = (chest.inverse() * head).get_euler(EULER_ORDER_YXZ) * (180.0 / PI)


## How the legs of the rider go round a bigger animal: further apart and a little less far down.
func _legs() -> Vector3:
	return Vector3(size, 1.0 - (size - 1.0) * 0.30, 1.0)


func _ankle_shift(side: String, rot: Vector3) -> Vector3:
	var foot: Transform3D = _rider._foot_transform(side, Vector3.ZERO, rot)
	var bone_: int = _rider._id["foot_" + side]
	foot.origin.y += maxf(0.0, _rider._under(bone_, foot) - _rider._under(bone_, _rider._rest[bone_]))
	return foot.origin - _rider.rest_position("foot_" + side)


static func _basis(deg: Vector3) -> Basis:
	return Basis.from_euler(deg * (PI / 180.0), EULER_ORDER_YXZ)


static func _about(pivot: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b, pivot - b * pivot)


func _solve_animal(p: DuelRidePose) -> void:
	var g: float = p.gait
	var beat: float = p.run / STRIDE
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(p.ride_rot.y))
	var wave: float = TAU * beat
	# Carried up between the strides, lowest over the leading foreleg; the nose comes up when the hind legs land.
	var rise: float = g * (0.004 + 0.034 * cos(wave - TAU * 0.80))
	var rock: float = -g * 7.5 * cos(wave - TAU * 0.93)
	var round_: float = p.loin + g * (3.0 + 12.0 * cos(wave - TAU * 0.84))
	var ground: Transform3D = Transform3D(yaw, p.ride * Vector3(1, 0, 1))
	var tip: Vector3 = Vector3(p.ride_rot.x, 0.0, p.ride_rot.z)
	var trunk: Transform3D = _about(HAUNCH if tip.x < 0.0 else FOREHAND, _basis(tip)) * _about(MIDDLE, _basis(Vector3(rock, 0.0, 0.0)))
	var whole: Transform3D = Transform3D(yaw, p.ride + Vector3.UP * rise) * trunk
	var marks: Dictionary = {}
	for leg: String in LEGS:
		marks[leg] = _hoof(p, leg, ground, yaw, beat)
	for _pass: int in range(2):
		_solve_trunk(whole, round_)
		var drop: float = 0.0
		for leg: String in LEGS:
			drop = maxf(drop, _short_of(leg, marks[leg]))
		if drop < 0.0005:
			break
		whole.origin.y -= minf(drop, MAX_DROP)
	_solve_neck(p, g, wave)
	for leg: String in LEGS:
		if leg.begins_with("f"):
			_solve_fore(leg, marks[leg])
		else:
			_solve_hind(leg, marks[leg])
			_solve_flap(leg[1])


func _put(bone_name: String, b: Basis) -> void:
	var i: int = _id[bone_name]
	var from: int = _parent[i]
	_xf[i] = Transform3D(b, _xf[from] * (_rest[from].affine_inverse() * _rest[i].origin))


func _solve_trunk(whole: Transform3D, round_: float) -> void:
	_xf[_id["root"]] = Transform3D.IDENTITY
	_xf[_id["body"]] = whole * _rest[_id["body"]]
	_put("hips", whole.basis * _basis(Vector3(-0.75 * round_, 0, 0)))
	_put("chest", whole.basis * _basis(Vector3(0.25 * round_, 0, 0)))
	_put("saddle", whole.basis)
	for side: String in ["l", "r"]:
		_put("fscap_" + side, _xf[_id["chest"]].basis)
		_put("hfem_" + side, _xf[_id["hips"]].basis)


func _solve_neck(p: DuelRidePose, g: float, wave: float) -> void:
	# In a gallop the neck reaches forward and swings against the trunk.
	var down: float = p.neck.x + g * (20.0 - 9.0 * cos(wave - TAU * 0.87))
	var b: Basis = _xf[_id["chest"]].basis
	for i: int in range(3):
		b = b * _basis(Vector3(down, p.neck.y, p.neck.z) * NECK_SHARES[i])
		_put("neck_%d" % i, b)
	var head: Basis = b * _basis(Vector3(-0.62 * down, 0.0, 0.0) + p.poll)
	_put("head", head)
	_put("jaw", head * _basis(Vector3(p.jaw, 0, 0)))
	_put("ear_l", head * _basis(Vector3(-62.0 * p.ears, 0.0, -10.0 * p.ears)))
	_put("ear_r", head * _basis(Vector3(-62.0 * p.ears, 0.0, 10.0 * p.ears)))


## Where a hoof is: {"at": middle of the coffin joint, "sole": turn of the hoof, "pastern": turn of the pastern, "down": carries weight}.
func _hoof(p: DuelRidePose, leg: String, ground: Transform3D, yaw: Basis, beat: float) -> Dictionary:
	var rest: Vector3 = _rest[_hoof_bone(leg)].origin
	var hind: bool = leg.begins_with("h")
	var own: Vector3 = p.get(StringName("hoof_" + leg))
	var mark: Vector3 = Vector3(rest.x, 0.0, rest.z) + own
	var lift: float = own.y
	var fold: float = clampf(own.y * 300.0, 0.0, 62.0)
	# The hooves take up the gallop one after the other, each while it is in the air.
	var late: float = {"hr": 0.0, "hl": 0.12, "fr": 0.24, "fl": 0.36}[leg]
	var w: float = smoothstep(late, late + 0.62, p.gait)
	if w > 0.0:
		var share: float = fposmod(beat - float(LANDS[leg]), 1.0)
		var stand: float = STANCE / STRIDE
		var along: float = float(AHEAD[leg]) - share * STRIDE
		var up: float = 0.0
		var bent: float = 0.0
		if share > stand:
			var u: float = (share - stand) / (1.0 - stand)
			var way: float = u * u * (3.0 - 2.0 * u)
			along = lerpf(float(AHEAD[leg]) - STANCE, float(AHEAD[leg]), way)
			up = float(CARRY[leg.left(1)]) * pow(sin(PI * u), 0.85) * (1.0 if hind else 1.0 + 0.25 * cos(PI * u))
			bent = (54.0 if hind else 70.0) * sin(PI * pow(u, 0.75)) - 14.0 * smoothstep(0.70, 0.95, u) * (1.0 - smoothstep(0.97, 1.0, u))
		else:
			# Rolls over the toe at the end.
			bent = 26.0 * smoothstep(0.72, 1.0, share / stand)
		var run: Vector3 = ground * Vector3(rest.x * 0.86, 0.0, rest.z + along)
		mark = mark.lerp(run, w)
		lift = lerpf(lift, up, w) + 0.10 * 4.0 * w * (1.0 - w)
		fold = lerpf(fold, bent, w) + 40.0 * 4.0 * w * (1.0 - w)
	var sole: Basis = yaw * _basis(Vector3(fold, 0, 0))
	# It tips over its toe, which stays where it is; the height counts from its lowest point.
	var toe: Vector3 = Vector3(0.0, -rest.y, 0.045)
	var at: Vector3 = Vector3(mark.x, rest.y, mark.z) + yaw * toe - sole * toe
	var low: float = INF
	for q: Vector3 in _hulls.get(_hoof_bone(leg), PackedVector3Array()):
		low = minf(low, (sole * q).y)
	at.y = lift - low if low != INF else rest.y + lift
	return {"at": at, "sole": sole, "pastern": yaw * _basis(Vector3(fold * 0.50, 0, 0)), "down": lift < 0.004, "mark": Vector3(mark.x, 0.0, mark.z)}


func _hoof_bone(leg: String) -> int:
	return _id["%shoof_%s" % [leg[0], leg[1]]]


## The fetlock joint above a hoof.
func _fetlock(leg: String, hoof: Dictionary) -> Vector3:
	var pas: int = _id["%spas_%s" % [leg[0], leg[1]]]
	return (hoof["at"] as Vector3) - (hoof["pastern"] as Basis) * (_rest[_hoof_bone(leg)].origin - _rest[pas].origin)


## How far the trunk has to come down so that a hoof on the ground can stay there.
func _short_of(leg: String, hoof: Dictionary) -> float:
	planted[leg] = hoof["down"]
	if not hoof["down"]:
		return 0.0
	var to: Vector3 = _fetlock(leg, hoof)
	var from: Vector3 = Vector3.ZERO
	var full: float = 0.0
	if leg.begins_with("f"):
		var scap: int = _id["fscap_" + leg[1]]
		from = _shoulder_point(leg[1], to)
		full = _span("fhum_", "farm_", leg[1]) + _span("farm_", "fcan_", leg[1]) + _span("fcan_", "fpas_", leg[1]) - 0.004
		assert(scap >= 0)
	else:
		from = _xf[_id["hfem_" + leg[1]]].origin
		full = _hind_group(leg[1]).length() + _span("hshin_", "hcan_", leg[1]) - 0.004
	var flat: float = Vector2(from.x - to.x, from.z - to.z).length()
	return maxf(0.0, from.y - to.y - sqrt(maxf(full * full - flat * flat, 0.0)))


func _span(a: String, b: String, side: String) -> float:
	return _rest[_id[a + side]].origin.distance_to(_rest[_id[b + side]].origin)


## Thigh and cannon of a hind leg stay side by side, as its tendons have it: together they act as one bone.
func _hind_group(side: String) -> Vector3:
	return _rest[_id["hshin_" + side]].origin - _rest[_id["hfem_" + side]].origin + _rest[_id["hpas_" + side]].origin - _rest[_id["hcan_" + side]].origin


## The shoulder blade swings with the leg.
func _blade(side: String, to: Vector3) -> Basis:
	var chest: Basis = _xf[_id["chest"]].basis
	var from: Vector3 = _xf[_id["fscap_" + side]].origin
	var ahead: float = (chest.inverse() * (to - from)).z - 0.12
	return chest * _basis(Vector3(clampf(-ahead * 55.0, -15.0, 13.0), 0, 0))


func _shoulder_point(side: String, to: Vector3) -> Vector3:
	return _xf[_id["fscap_" + side]].origin + _blade(side, to) * (_rest[_id["fhum_" + side]].origin - _rest[_id["fscap_" + side]].origin)


func _turned(from: Vector3, to: Vector3, base: Basis) -> Basis:
	return Basis(DuelRig._arc(base * from, to)) * base


func _solve_fore(leg: String, hoof: Dictionary) -> void:
	var side: String = leg[1]
	var to: Vector3 = _fetlock(leg, hoof)
	var scap: int = _id["fscap_" + side]
	var hum: int = _id["fhum_" + side]
	var arm: int = _id["farm_" + side]
	var can: int = _id["fcan_" + side]
	var blade: Basis = _blade(side, to)
	_xf[scap].basis = blade
	var point: Vector3 = _shoulder_point(side, to)
	var rest_h: Vector3 = _rest[arm].origin - _rest[hum].origin
	var rest_a: Vector3 = _rest[can].origin - _rest[arm].origin
	var rest_c: Vector3 = _rest[_id["fpas_" + side]].origin - _rest[can].origin
	# The elbow opens just as far as the leg needs it.
	var full: float = (rest_a.length() + rest_c.length()) * 0.997
	var open: Quaternion = DuelRig._arc(blade * rest_h, to - point)
	var least: float = 0.0
	var most: float = 1.0
	if (point + blade * rest_h).distance_to(to) > full:
		for _pass: int in range(9):
			var mid: float = (least + most) * 0.5
			if (point + Quaternion.IDENTITY.slerp(open, mid) * (blade * rest_h)).distance_to(to) > full:
				least = mid
			else:
				most = mid
	else:
		most = 0.0
	var upper: Basis = Basis(Quaternion.IDENTITY.slerp(open, most)) * blade
	var elbow: Vector3 = point + upper * rest_h
	var bent: Array[Vector3] = DuelRig._bend(elbow, to, rest_a.length(), rest_c.length(), blade.z + Vector3.UP * 0.2, 1.08)
	_xf[hum] = Transform3D(upper, point)
	_xf[arm] = Transform3D(_turned(rest_a, bent[0] - elbow, blade), elbow)
	_xf[can] = Transform3D(_turned(rest_c, bent[1] - bent[0], blade), bent[0])
	_put_hoof(leg, bent[1], hoof)


func _solve_hind(leg: String, hoof: Dictionary) -> void:
	var side: String = leg[1]
	var to: Vector3 = _fetlock(leg, hoof)
	var fem: int = _id["hfem_" + side]
	var shin: int = _id["hshin_" + side]
	var can: int = _id["hcan_" + side]
	var from: Vector3 = _xf[fem].origin
	var base: Basis = _xf[_id["hips"]].basis
	var group: Vector3 = _hind_group(side)
	var rest_s: Vector3 = _rest[can].origin - _rest[shin].origin
	var bent: Array[Vector3] = DuelRig._bend(from, to, group.length(), rest_s.length(), base.z, 1.06)
	var stretch: float = (bent[0] - from).length() / group.length()
	var outer: Basis = _turned(group, bent[0] - from, base)
	var inner: Basis = _turned(rest_s, bent[1] - bent[0], base)
	_xf[fem] = Transform3D(outer, from)
	_xf[shin] = Transform3D(inner, from + outer * (_rest[shin].origin - _rest[fem].origin) * stretch)
	_xf[can] = Transform3D(outer, _xf[shin].origin + inner * rest_s * stretch)
	_put_hoof(leg, bent[1], hoof)


## The blanket gives way to the thigh, so that it never comes through.
func _solve_flap(side: String) -> void:
	var body: Basis = _xf[_id["body"]].basis
	var thigh: Vector3 = body.inverse() * (_xf[_id["hfem_" + side]].basis * Vector3.UP)
	var swung: float = rad_to_deg(absf(atan2(thigh.z, thigh.y)))
	var out: float = clampf((swung - 8.0) * 0.40, 0.0, 15.0)
	_put("flap_" + side, body * _basis(Vector3(0, 0, out if side == "l" else -out)))


func _put_hoof(leg: String, at: Vector3, hoof: Dictionary) -> void:
	var pas: int = _id["%spas_%s" % [leg[0], leg[1]]]
	var foot: int = _hoof_bone(leg)
	var pastern: Basis = hoof["pastern"]
	_xf[pas] = Transform3D(pastern, at)
	_xf[foot] = Transform3D(hoof["sole"], at + pastern * (_rest[foot].origin - _rest[pas].origin))


# ---------------------------------------------------------------------------
# What trails behind
# ---------------------------------------------------------------------------

func _strand(names: Array[String], stiffness: float, drag: float, weight: float, tip: Vector3 = Vector3.ZERO) -> _Strand:
	var s: _Strand = _Strand.new()
	s.stiffness = stiffness
	s.drag = drag
	s.weight = weight
	for bone_name: String in names:
		s.bones.append(_id[bone_name])
	s.anchor = _parent[s.bones[0]]
	for i: int in range(s.bones.size()):
		var next: Vector3 = _rest[s.bones[i + 1]].origin if i + 1 < s.bones.size() else _rest[s.bones[i]].origin + (tip if tip != Vector3.ZERO else _rest[s.bones[i]].origin - _rest[s.bones[i - 1]].origin)
		s.offsets.append(next - _rest[s.bones[i]].origin)
	_hung.append(s)
	return s


## Moves what hangs by `delta` seconds and hands everything to the skeleton. The rider has been solved by now.
func apply(delta: float) -> void:
	var frame: Transform3D = _rider.global_transform if _rider.is_inside_tree() else Transform3D.IDENTITY
	assert(frame.basis.determinant() != 0.0)
	_time_left = minf(_time_left + delta, 0.05)
	while _time_left >= SUBSTEP:
		_time_left -= SUBSTEP
		for s: _Strand in _hung:
			_swing(s, SUBSTEP)
	for s: _Strand in _hung:
		_pose_strand(s)
	_solve_stirrups()
	_solve_reins()
	_last_body = _xf[_id["body"]]
	if _carried.is_empty():
		for strand: _Strand in _hung:
			for bone_id: int in strand.bones:
				_carried[bone_id] = true
		for b: int in _hulls:
			var part: String = _skel.get_bone_name(b)
			if part.begins_with("rein") or part.begins_with("leather") or part.begins_with("stirrup"):
				_carried[b] = true
	var trunk: Transform3D = _xf[_id["body"]] * _rest[_id["body"]].affine_inverse()
	_rider.place_support(_croup, Transform3D(trunk.basis, trunk.origin * size))
	for i: int in range(_xf.size()):
		_skel.set_bone_pose(i, _xf[i] if _parent[i] < 0 else _xf[_parent[i]].affine_inverse() * _xf[i])
	for leg: String in LEGS:
		if planted[leg] and bool(_in_air.get(leg, false)):
			stepped.emit(_xf[_hoof_bone(leg)].origin * Vector3(1, 0, 1) * size, clampf(0.35 + 0.65 * _now.gait, 0.0, 1.0))
		_in_air[leg] = not planted[leg]


## Puts everything that hangs where it rests.
func settle() -> void:
	for s: _Strand in _hung:
		s.points.clear()


func _root_basis(s: _Strand) -> Basis:
	if s != _tail:
		return _xf[s.anchor].basis
	# Lifting turns the tail up behind the croup, swinging goes to the sides.
	return _xf[s.anchor].basis * _basis(Vector3(0.0, _now.tail.y, 0.0)) * _basis(Vector3(_now.tail.x, 0.0, 0.0))


func _swing(s: _Strand, dt: float) -> void:
	var b: Basis = _root_basis(s)
	var at: Vector3 = _xf[s.anchor] * (_rest[s.anchor].affine_inverse() * _rest[s.bones[0]].origin)
	if s.points.is_empty():
		var q: Vector3 = at
		for o: Vector3 in s.offsets:
			q += b * o
			s.points.append(q)
		s.last = s.points.duplicate()
	var from: Vector3 = at
	for i: int in range(s.points.size()):
		var now: Vector3 = s.points[i]
		var home_: Vector3 = from + b * s.offsets[i]
		var soft: float = 1.0 - 0.62 * float(i) / float(maxi(s.points.size() - 1, 1))
		var v: Vector3 = (now - s.last[i]) / dt
		v += ((home_ - now) * s.stiffness * soft * (3.0 if s.points.size() == 1 else 1.0) - v * s.drag + Vector3.DOWN * s.weight * (0.35 if s.points.size() > 1 else 0.0)) * dt
		var next: Vector3 = now + v * dt
		var way: Vector3 = next - from
		next = from + way.normalized() * s.offsets[i].length()
		if s == _tail:
			# It may swing round the croup but not forward over the flank and the rider's leg.
			var ahead: Vector3 = (_xf[s.anchor].basis.z * Vector3(1, 0, 1)).normalized()
			next -= ahead * maxf((next - at).dot(ahead) + 0.03, 0.0)
			next = from + (next - from).normalized() * s.offsets[i].length()
			next.y = clampf(next.y, 0.105, at.y + 0.05 + 0.02 * float(i))
		s.last[i] = now
		s.points[i] = next
		# Each piece hangs on the one before it.
		b = Basis(DuelRig._arc(b * s.offsets[i], next - from)) * b
		from = next


func _pose_strand(s: _Strand) -> void:
	var b: Basis = _root_basis(s)
	var from: Vector3 = _xf[s.anchor] * (_rest[s.anchor].affine_inverse() * _rest[s.bones[0]].origin)
	for i: int in range(s.bones.size()):
		if i < s.points.size():
			b = Basis(DuelRig._arc(b * s.offsets[i], s.points[i] - from)) * b
		_xf[s.bones[i]] = Transform3D(b, from)
		if i < s.points.size():
			from = s.points[i]


## A stirrup hangs on the boot while there is one in it, else straight down.
func _solve_stirrups() -> void:
	for side: String in ["l", "r"]:
		var top: int = _id["leather_" + side]
		var ring: int = _id["stirrup_" + side]
		_put("leather_" + side, _xf[_id["saddle"]].basis)
		var hang: Vector3 = _rest[ring].origin - _rest[top].origin
		var free: Vector3 = _xf[top].origin + (_xf[_id["body"]].basis * hang * Vector3(1, 0.4, 1) + Vector3(0.0, hang.y * 0.6, 0.0))
		var foot: Transform3D = _rider.bone_transform("foot_" + side)
		var sole: Vector3 = foot * Vector3(0.0, -_rider.rest_position("foot_" + side).y, 0.045)
		var held: Vector3 = sole / size + foot.basis.y.normalized() * TREAD_DROP
		var at: Vector3 = free.lerp(held, smoothstep(0.75, 1.0, _seated))
		var b: Basis = _turned(hang, at - _xf[top].origin, _xf[_id["saddle"]].basis)
		# The strap gives a little instead of coming off.
		_xf[top].basis = b * Basis.from_scale(Vector3(1.0, clampf((at - _xf[top].origin).length() / hang.length(), 0.85, 1.2), 1.0))
		_xf[ring] = Transform3D(b.slerp(foot.basis.orthonormalized(), smoothstep(0.75, 1.0, _seated) * 0.7), at)


## From the bit to the hand that holds them, or to the withers when nobody does.
func _solve_reins() -> void:
	var head: Transform3D = _xf[_id["head"]] * _rest[_id["head"]].affine_inverse()
	var body: Transform3D = _xf[_id["chest"]] * _rest[_id["chest"]].affine_inverse()
	var hand: String = "hand_l" if _rider.weapon_side == "r" else "hand_r"
	var end: Vector3 = (body * Vector3(0.0, 0.865, 0.165)).lerp(_rider.bone_position(hand) / size, smoothstep(0.80, 1.0, _seated))
	for side: String in ["l", "r"]:
		var out: float = 1.0 if side == "l" else -1.0
		var from: Vector3 = head * _rest[_id["rein_%s_0" % side]].origin
		var slack: float = clampf((0.62 - from.distance_to(end)) * 0.5, 0.02, 0.15)
		for i: int in range(6):
			var t: float = float(i) / 5.0
			var bow: float = sin(t * PI)
			var q: Vector3 = from.lerp(end, t) + Vector3.DOWN * slack * bow
			q += body.basis.x * out * 0.10 * sin(minf(t * 1.25, 1.0) * PI)
			_xf[_id["rein_%s_%d" % [side, i]]] = Transform3D(Basis.IDENTITY, q)
