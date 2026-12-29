class_name DuelRig
extends Node3D
## A rigged duel model (assets/models/duel/duel_<key>.glb, built by tools/duel_rig) that can take a DuelPose.
##
## Solves arms and legs so that hands, blade and feet end up exactly where the pose puts them, and simulates
## capes, hair and loose cloth as small hanging chains that react to the motion.
## Knows the true outline of every solid part (measured from the mesh once per model), which keeps bodies and
## weapons above the ground and lets others fit distances and the camera to any fighter.

const MODEL_DIR: String = "res://assets/models/duel/"
const SUBSTEP: float = 1.0 / 120.0
## Parts that decide how much room a fighter takes in the picture.
const OUTLINE: Array[String] = ["weapon", "shield", "head", "chest", "hand_l", "hand_r", "foot_l", "foot_r"]
## How far a head on the ground can be pushed towards the chest, in radians.
const MAX_NOD: float = 0.6
## How far a broad back may prop up the trunk of a lying body, in radians. Beyond that it would look half seated.
const MAX_SLOPE: float = 0.28
const FACTION_CLOTH: Dictionary = {
	"player": Color(0.05, 0.20, 0.72),
	"enemy": Color(0.62, 0.045, 0.05),
	"ally": Color(0.05, 0.42, 0.13),
}

## Weapon hand: "r" for nearly everyone, "l" for archers.
var weapon_side: String = "r"
var has_shield: bool = false
## Weapon length above the hand, and height of the model.
var reach: float = 0.5
var height: float = 1.0
var body_radius: float = 0.16
## Widest side of the striking end of the weapon.
var blade_width: float = 0.08
## True when the last solved pose had to stop the weapon at the ground.
var weapon_grounded: bool = false
var materials: Array[StandardMaterial3D] = []

var _skel: Skeleton3D = null
var _mesh: MeshInstance3D = null
var _id: Dictionary = {}
var _rest: Array[Transform3D] = []
var _parent: PackedInt32Array = PackedInt32Array()
var _xf: Array[Transform3D] = []
var _chains: Array[_Chain] = []
var _time_left: float = 0.0
var _overlay: StandardMaterial3D = null
## DuelPose.limp of the pose being solved.
var _limp: float = 0.0
## Bone index -> outermost points of that part, in the bone's own space.
var _hulls: Dictionary = {}
static var _hull_cache: Dictionary = {}


class _Chain:
	var bones: PackedInt32Array = PackedInt32Array()
	var points: PackedVector3Array = PackedVector3Array()
	var last: PackedVector3Array = PackedVector3Array()
	var lengths: PackedFloat32Array = PackedFloat32Array()
	var anchor: int = -1
	var partner: _Chain = null
	var stiffness: float = 60.0
	var drag: float = 3.0
	var weight: float = 5.0
	var radius: float = 0.02
	## Share of the body's movement the cloth follows at once instead of lagging behind.
	var carry: float = 0.0
	var before: Transform3D = Transform3D.IDENTITY
	var is_cape: bool = false
	## How much the hanging shape leans with the body part it hangs from.
	var tilt: float = 0.0


static func has_model(key: String) -> bool:
	return key != "" and ResourceLoader.exists("%sduel_%s.glb" % [MODEL_DIR, key])


func setup(key: String, faction: String) -> bool:
	var scene: PackedScene = load("%sduel_%s.glb" % [MODEL_DIR, key]) as PackedScene
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	add_child(model)
	var skels: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if skels.is_empty() or meshes.is_empty():
		model.queue_free()
		return false
	_skel = skels[0] as Skeleton3D
	_mesh = meshes[0] as MeshInstance3D
	_mesh.layers = 1 | DuelStage.FIGURE_LAYER
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Poses move far outside the resting bounds.
	_mesh.custom_aabb = AABB(Vector3(-2.0, -0.5, -2.5), Vector3(4.0, 3.5, 5.0))
	for i: int in range(_skel.get_bone_count()):
		_id[_skel.get_bone_name(i)] = i
		_parent.append(_skel.get_bone_parent(i))
		_rest.append(_skel.get_bone_global_rest(i))
	_xf = _rest.duplicate()
	for need: String in ["hips", "chest", "head", "uarm_l", "uarm_r", "thigh_l", "thigh_r", "foot_l", "foot_r"]:
		if not _id.has(need):
			model.queue_free()
			return false
	_prepare_materials(faction)
	has_shield = _id.has("shield")
	if _id.has("weapon"):
		weapon_side = String(_skel.get_bone_name(_parent[_id["weapon"]])).right(1)
		reach = (_rest[_id["weapon_tip"]].origin - _rest[_id["weapon"]].origin).length()
	height = _mesh.get_aabb().end.y
	body_radius = clampf(absf(_rest[_id["uarm_l"]].origin.x) * 0.62, 0.11, 0.19)
	_measure(key)
	_build_chains()
	return true


## Finds the outermost points of every solid part. Works on positions only, whatever the mesh density.
func _measure(key: String) -> void:
	if not _hull_cache.has(key):
		_hull_cache[key] = _find_hulls()
	_hulls = _hull_cache[key]
	if _id.has("weapon"):
		var low: Vector3 = Vector3.INF
		var high: Vector3 = -Vector3.INF
		var points: PackedVector3Array = _hulls.get(_id["weapon"], PackedVector3Array())
		for q: Vector3 in points:
			if q.y > reach * 0.55:
				low = low.min(q)
				high = high.max(q)
		if low.x <= high.x:
			blade_width = clampf(maxf(high.x - low.x, high.z - low.z), 0.05, 0.40)


func _find_hulls() -> Dictionary:
	var cells: Dictionary = {}
	var bind_bone: PackedInt32Array = PackedInt32Array()
	for i: int in range(_mesh.skin.get_bind_count() if _mesh.skin != null else 0):
		var bone_name: String = _mesh.skin.get_bind_name(i)
		var b: int = int(_id[bone_name]) if _id.has(bone_name) else _mesh.skin.get_bind_bone(i)
		bone_name = _skel.get_bone_name(b)
		bind_bone.append(-1 if bone_name.begins_with("dyn_") or bone_name.begins_with("cape_") else b)
	for s: int in range(_mesh.mesh.get_surface_count()):
		var arrays: Array = _mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / maxi(verts.size(), 1)
		if per == 0:
			continue
		for i: int in range(verts.size()):
			var most: int = i * per
			for k: int in range(most + 1, i * per + per):
				if weights[k] > weights[most]:
					most = k
			var b: int = bind_bone[bones[most]]
			if b >= 0:
				if not cells.has(b):
					cells[b] = {}
				# One point per centimetre is plenty.
				cells[b][Vector3i(verts[i] * 100.0)] = verts[i]
	var dirs: PackedVector3Array = PackedVector3Array()
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				if x != 0 or y != 0 or z != 0:
					dirs.append(Vector3(x, y, z).normalized())
	var hulls: Dictionary = {}
	for b: int in cells:
		var points: PackedVector3Array = _rest[b].affine_inverse() * PackedVector3Array((cells[b] as Dictionary).values())
		var best: PackedFloat32Array = PackedFloat32Array()
		best.resize(dirs.size())
		best.fill(-INF)
		var outer: PackedVector3Array = PackedVector3Array()
		outer.resize(dirs.size())
		for q: Vector3 in points:
			for d: int in range(dirs.size()):
				var far: float = q.dot(dirs[d])
				if far > best[d]:
					best[d] = far
					outer[d] = q
		var unique: Dictionary = {}
		for q: Vector3 in outer:
			unique[q] = true
		hulls[b] = PackedVector3Array(unique.keys())
	return hulls


func _prepare_materials(faction: String) -> void:
	for s: int in range(_mesh.mesh.get_surface_count()):
		var src: StandardMaterial3D = _mesh.mesh.surface_get_material(s) as StandardMaterial3D
		if src == null:
			continue
		var m: StandardMaterial3D = src.duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_BACK
		if m.metallic > 0.5:
			# Mirror-like steel turns black away from the sky; keep some body colour.
			m.metallic = 0.62
			m.roughness = maxf(m.roughness, 0.34)
		if src.resource_name.ends_with("_cloth") and FACTION_CLOTH.has(faction):
			m.albedo_color = FACTION_CLOTH[faction]
		if m.emission_enabled:
			m.emission_energy_multiplier = minf(m.emission_energy_multiplier, 1.2)
		_mesh.set_surface_override_material(s, m)
		materials.append(m)
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1.0, 0.95, 0.88, 0.0)


## Brightens the whole figure for a moment when it is struck (0 switches it off).
func set_flash(amount: float) -> void:
	if _mesh == null:
		return
	_overlay.albedo_color.a = clampf(amount, 0.0, 1.0)
	_mesh.material_overlay = _overlay if amount > 0.01 else null


func bone_position(bone_name: String) -> Vector3:
	return _xf[_id[bone_name]].origin if _id.has(bone_name) else Vector3(0.0, height * 0.6, 0.0)


## Outermost points of the named parts in the last solved pose. An empty list means every solid part.
func outline(parts: Array[String] = []) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if parts.is_empty():
		for b: int in _hulls:
			out.append_array(_xf[b] * (_hulls[b] as PackedVector3Array))
	for part: String in parts:
		if _id.has(part) and _hulls.has(_id[part]):
			out.append_array(_xf[_id[part]] * (_hulls[_id[part]] as PackedVector3Array))
	return out


## The lowest point of the weapon in the last solved pose, and the same point in the weapon's own space.
func weapon_low_point() -> Array[Vector3]:
	var b: int = _id["weapon"]
	var low: Vector3 = Vector3.INF
	var own: Vector3 = Vector3.ZERO
	for q: Vector3 in _hulls[b]:
		var at: Vector3 = _xf[b] * q
		if at.y < low.y:
			low = at
			own = q
	return [low, own]


## How far the hand is from the grip it should hold (0 unless the arm cannot reach a planted weapon).
func grip_gap(p: DuelPose) -> float:
	var w: Transform3D = _xf[_id["weapon"]]
	return (w.origin - w.basis.y * p.slide).distance_to(_xf[_parent[_id["weapon"]]].origin)


## How far a part would be under the ground at `xf`.
func _under(b: int, xf: Transform3D) -> float:
	return maxf(0.0, _depth(b, xf))


## The same, but negative for a part above the ground.
func _depth(b: int, xf: Transform3D) -> float:
	var low: float = INF
	for q: Vector3 in _hulls.get(b, PackedVector3Array()):
		low = minf(low, xf.origin.y + xf.basis.x.y * q.x + xf.basis.y.y * q.y + xf.basis.z.y * q.z)
	return -low if low != INF else -xf.origin.y


func has_bone(bone_name: String) -> bool:
	return _id.has(bone_name)


func rest_position(bone_name: String) -> Vector3:
	return _rest[_id[bone_name]].origin if _id.has(bone_name) else Vector3.ZERO


# ---------------------------------------------------------------------------
# Posing
# ---------------------------------------------------------------------------

## Computes where every solid bone goes. Cheap enough to run several times per frame for the blade trail.
func solve(p: DuelPose) -> void:
	var chest: int = _id["chest"]
	var hips_b: Basis = _euler(p.hips_rot)
	var chest_b: Basis = hips_b * _euler(p.chest)
	_solve_trunk(p, hips_b, chest_b, 0.0)
	if chest_b.y.y < 0.75 or p.hips.y < -0.10:
		# A falling body comes to rest on the ground, never in it. Thick hair or a helmet pushes the chin to the chest,
		# and on a broad back the trunk slopes, so that the seat lies on the ground as well.
		var down: float = smoothstep(0.55, 0.15, chest_b.y.y)
		var slope: float = 0.0
		var nod: float = 0.0
		if down > 0.0:
			for _pass: int in range(8):
				var seat: float = _depth(_id["hips"], _xf[_id["hips"]])
				var back: float = _depth(chest, _xf[chest])
				var skull: float = _depth(_id["head"], _xf[_id["head"]])
				var room: float = maxf(seat, back)
				if skull > room + 0.002 and nod < MAX_NOD * down:
					nod = minf(nod + atan((skull - room) / 0.15), MAX_NOD * down)
				else:
					var upper: float = maxf(back, skull)
					if absf(upper - seat) < 0.002 or slope <= 0.0 and upper < seat:
						break
					var more: float = atan((upper - seat) / maxf(_xf[_id["head"]].origin.distance_to(_xf[_id["hips"]].origin), 0.1)) * down
					more = clampf(more, -slope, MAX_SLOPE - slope)
					if absf(more) < 0.002:
						break
					slope += more
					var turn: Basis = Basis(hips_b.x.normalized(), more)
					hips_b = turn * hips_b
					chest_b = turn * chest_b
				_solve_trunk(p, hips_b, chest_b, 0.0, nod - slope)
		var under: float = 0.0
		for part: String in ["hips", "chest", "head"]:
			under = maxf(under, _depth(_id[part], _xf[_id[part]]))
		if under > 0.0:
			_solve_trunk(p, hips_b, chest_b, under, nod - slope)
		# Shoulder plates turn with the arms and the legs hang on the hips, so those have to be known first.
		_limp = p.limp
		var lift: float = under
		for _pass: int in range(3):
			_solve_arms(p, chest, chest_b)
			_solve_leg("l", p.foot_l, p.foot_l_rot, hips_b)
			_solve_leg("r", p.foot_r, p.foot_r_rot, hips_b)
			var sunk: float = 0.0
			for part: String in ["pauldron_l", "pauldron_r", "thigh_l", "thigh_r", "shin_l", "shin_r"]:
				if _id.has(part):
					sunk = maxf(sunk, _depth(_id[part], _xf[_id[part]]))
			if sunk < 0.001:
				break
			lift += sunk
			_solve_trunk(p, hips_b, chest_b, lift, nod - slope)
	_limp = p.limp
	_solve_arms(p, chest, chest_b)
	_solve_leg("l", p.foot_l, p.foot_l_rot, hips_b)
	_solve_leg("r", p.foot_r, p.foot_r_rot, hips_b)


func _solve_arms(p: DuelPose, chest: int, chest_b: Basis) -> void:
	var w: String = weapon_side
	var o: String = "l" if w == "r" else "r"
	var hand: Vector3 = p.hand_r if w == "r" else p.hand_l
	var held: Quaternion = p.weapon
	_solve_arm(w, hand, chest, chest_b, Vector3.INF, held, true)
	weapon_grounded = false
	var second: Vector3 = Vector3.INF
	if _id.has("weapon"):
		var wi: int = _id["weapon"]
		_place_weapon(held, p.slide)
		var pinned: Vector3 = Vector3.INF
		if p.plant > 0.001:
			# The blade is stuck: swing the shaft towards the hand and move the hand onto it.
			var grip: Vector3 = _xf[_parent[wi]].origin
			var free: Basis = Basis(held)
			var turned: Basis = free
			for _pass: int in range(4):
				turned = Basis(_arc(free * (p.plant_on + Vector3.UP * p.slide), p.plant_at - grip)) * free
				# The butt of a long shaft has to stay above the ground as well.
				var sunk: float = _under(wi, Transform3D(turned, p.plant_at - turned * p.plant_on))
				if sunk < 0.0005:
					break
				grip.y += sunk * 1.1
			held = held.slerp(turned.get_rotation_quaternion(), p.plant)
			pinned = p.plant_at - turned * (p.plant_on + Vector3.UP * p.slide)
			_solve_arm(w, hand, chest, chest_b, pinned, held, true, p.plant)
			_place_weapon(held, p.slide)
		var lift: float = 0.0
		for _pass: int in range(3):
			var under: float = _under(wi, _xf[wi])
			if under < 0.0005:
				break
			weapon_grounded = true
			lift += under
			_solve_arm(w, hand, chest, chest_b, pinned, held, true, p.plant if pinned != Vector3.INF else 0.0, lift)
			_place_weapon(held, p.slide)
		if p.two_hand > 0.001:
			second = _xf[wi] * Vector3(0.0, -p.slide - 0.15, 0.0)
	var other: Vector3 = p.hand_l if o == "l" else p.hand_r
	_solve_arm(o, other, chest, chest_b, second, p.shield, false, p.two_hand)
	if _id.has("shield"):
		_place_shield(p)
		var under: float = _under(_id["shield"], _xf[_id["shield"]])
		if under > 0.0005:
			_solve_arm(o, other, chest, chest_b, second, p.shield, false, p.two_hand, under)
			_place_shield(p)


func _solve_trunk(p: DuelPose, hips_b: Basis, chest_b: Basis, lift: float, nod: float = 0.0) -> void:
	var hips: int = _id["hips"]
	var chest: int = _id["chest"]
	var head: int = _id["head"]
	var hips_p: Vector3 = _rest[hips].origin + p.hips
	hips_p.y -= _drop_to_reach(p, hips_p, hips_b)
	hips_p.y += lift
	var wide: float = 1.0 / sqrt(maxf(p.stretch, 0.2))
	var squash: Basis = Basis.from_scale(Vector3(wide, p.stretch, wide))
	_xf[_id["root"]] = Transform3D.IDENTITY
	_xf[hips] = Transform3D(hips_b * squash, hips_p)
	_xf[chest] = Transform3D(chest_b * squash, _xf[hips] * (_rest[chest].origin - _rest[hips].origin))
	var level: Quaternion = chest_b.get_rotation_quaternion().slerp(Quaternion.IDENTITY, p.gaze)
	# `nod` tips the head forward, in radians: back where the trunk slopes, forward where the ground is in the way.
	_xf[head] = Transform3D(Basis(chest_b.x.normalized(), nod) * Basis(level) * _euler(p.head), _xf[chest] * (_rest[head].origin - _rest[chest].origin))


func _euler(deg: Vector3) -> Basis:
	return Basis.from_euler(deg * (PI / 180.0), EULER_ORDER_YXZ)


func _place_weapon(held: Quaternion, slide: float) -> void:
	var wi: int = _id["weapon"]
	var wx: Transform3D = Transform3D(Basis(held), _xf[_parent[wi]].origin)
	wx.origin += wx.basis.y * slide
	_xf[wi] = wx
	for tag: String in ["weapon_tip", "weapon_base"]:
		var ti: int = _id[tag]
		_xf[ti] = wx * (_rest[wi].affine_inverse() * _rest[ti])


func _place_shield(p: DuelPose) -> void:
	var sh: int = _id["shield"]
	_xf[sh] = Transform3D(Basis(p.shield), _xf[_parent[sh]].origin)
	_xf[_id["shield_face"]] = _xf[sh] * (_rest[sh].affine_inverse() * _rest[_id["shield_face"]])


func _solve_arm(side: String, target_rel: Vector3, chest: int, chest_b: Basis, second: Vector3, held: Quaternion, is_weapon: bool, second_weight: float = 0.0, lift: float = 0.0) -> void:
	var ui: int = _id["uarm_" + side]
	var fi: int = _id["farm_" + side]
	var hi: int = _id["hand_" + side]
	var shoulder: Vector3 = _xf[chest] * (_rest[ui].origin - _rest[chest].origin)
	var rest_u: Vector3 = _rest[fi].origin - _rest[ui].origin
	var rest_f: Vector3 = _rest[hi].origin - _rest[fi].origin
	var la: float = rest_u.length()
	var lb: float = rest_f.length()
	var target: Vector3 = shoulder + chest_b * (target_rel * (la + lb))
	if second != Vector3.INF:
		target = target.lerp(second, second_weight)
	target.y = lerpf(target.y, 0.04, _limp)
	var out: float = 1.0 if side == "l" else -1.0
	var pole: Vector3 = chest_b * Vector3(out * 0.75, -0.55, -0.45)
	if chest_b.y.y < 0.5:
		# Lying down: hands and elbows stay on top of the ground.
		target.y = maxf(target.y, 0.035)
		pole.y = maxf(pole.y, 0.15)
	target.y += lift
	var hold: Array[Vector3] = _bend(shoulder, target, la, lb, pole, 1.18)
	var ub: Basis = Basis(_arc(chest_b * rest_u, hold[0] - shoulder)) * chest_b
	var fb: Basis = Basis(_arc(chest_b * rest_f, hold[1] - hold[0])) * chest_b
	_xf[ui] = Transform3D(ub, shoulder)
	_xf[fi] = Transform3D(fb, hold[0])
	var hb: Basis = fb
	var item: String = "weapon" if is_weapon else "shield"
	if _id.has(item):
		hb = Basis(held) * _rest[_id[item]].basis.inverse()
	elif second_weight > 0.5 and _id.has("weapon"):
		hb = _xf[_id["weapon"]].basis * _rest[_id["weapon"]].basis.inverse()
	_xf[hi] = Transform3D(hb, hold[1])
	if chest_b.y.y < 0.5:
		# Whatever the arm can reach: the hand itself never goes into the ground.
		_xf[hi].origin.y += _under(hi, _xf[hi])
	var pi: int = _id["pauldron_" + side]
	var follow: Quaternion = chest_b.get_rotation_quaternion().slerp(ub.get_rotation_quaternion(), 0.38)
	_xf[pi] = Transform3D(Basis(follow), shoulder)


func _solve_leg(side: String, offset: Vector3, rot: Vector3, hips_b: Basis) -> void:
	var ti: int = _id["thigh_" + side]
	var si: int = _id["shin_" + side]
	var fi: int = _id["foot_" + side]
	var hip: Vector3 = _xf[_id["hips"]] * (_rest[ti].origin - _rest[_id["hips"]].origin)
	var foot: Transform3D = _foot_transform(fi, offset, rot)
	foot.origin.y += maxf(0.0, _under(fi, foot) - _under(fi, _rest[fi]))
	var rest_t: Vector3 = _rest[si].origin - _rest[ti].origin
	var rest_s: Vector3 = _rest[fi].origin - _rest[si].origin
	var forward: Vector3 = (foot.basis.z + hips_b.z * 0.6 + Vector3(0.0, 0.15, 0.0)).normalized()
	var j: Array[Vector3] = _bend(hip, foot.origin, rest_t.length(), rest_s.length(), forward, 1.14)
	var turn: Quaternion = Quaternion(Vector3.UP, deg_to_rad(rot.y) * 0.5) if rot.x > -45.0 else Quaternion.IDENTITY
	var base: Basis = hips_b * Basis(turn)
	_xf[ti] = Transform3D(Basis(_arc(base * rest_t, j[0] - hip)) * base, hip)
	_xf[si] = Transform3D(Basis(_arc(base * rest_s, j[1] - j[0])) * base, j[0])
	_xf[fi] = Transform3D(foot.basis, j[1])
	# A leg that cannot reach its mark must not push the foot into the ground instead.
	_xf[fi].origin.y += maxf(0.0, _under(fi, _xf[fi]) - _under(fi, _rest[fi]))


## A lifted heel pivots around the ball of the foot, so the toes stay where they are.
func _foot_transform(fi: int, offset: Vector3, rot: Vector3) -> Transform3D:
	var rest: Vector3 = _rest[fi].origin
	var ball: Vector3 = Vector3(0.0, -rest.y, 0.09)
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(rot.y))
	var b: Basis = yaw * Basis(Vector3.RIGHT, deg_to_rad(rot.x))
	return Transform3D(b, rest + offset + yaw * ball - b * ball)


## How far the hips must sink so that both legs reach their feet.
func _drop_to_reach(p: DuelPose, hips_p: Vector3, hips_b: Basis) -> float:
	var drop: float = 0.0
	for side: String in ["l", "r"]:
		var ti: int = _id["thigh_" + side]
		var si: int = _id["shin_" + side]
		var fi: int = _id["foot_" + side]
		var leg: float = _rest[ti].origin.distance_to(_rest[si].origin) + _rest[si].origin.distance_to(_rest[fi].origin)
		var hip: Vector3 = hips_p + hips_b * (_rest[ti].origin - _rest[_id["hips"]].origin)
		var foot: Vector3 = _foot_transform(fi, p.foot_l if side == "l" else p.foot_r, p.foot_l_rot if side == "l" else p.foot_r_rot).origin
		var flat: float = Vector2(hip.x - foot.x, hip.z - foot.z).length()
		var rise: float = sqrt(maxf(leg * leg * 0.985 - flat * flat, 0.0))
		drop = maxf(drop, hip.y - foot.y - rise)
	return clampf(drop, 0.0, 0.14)


## Two-bone solve. Returns the middle joint and the end; the chain may stretch a little for fast reaches.
static func _bend(a: Vector3, target: Vector3, la: float, lb: float, pole: Vector3, max_stretch: float) -> Array[Vector3]:
	var d: Vector3 = target - a
	var dist: float = maxf(d.length(), 0.001)
	var dir: Vector3 = d / dist
	var full: float = la + lb
	var s: float = clampf(dist / full, 1.0, max_stretch)
	la *= s
	lb *= s
	dist = clampf(dist, absf(la - lb) + 0.005, (la + lb) * 0.9995)
	var x: float = (la * la - lb * lb + dist * dist) / (2.0 * dist)
	var h: float = sqrt(maxf(la * la - x * x, 0.0))
	var side: Vector3 = pole - dir * pole.dot(dir)
	side = side.normalized() if side.length_squared() > 0.0001 else Vector3.UP
	return [a + dir * x + side * h, a + dir * dist]


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var a: Vector3 = from.normalized()
	var b: Vector3 = to.normalized()
	if a.dot(b) < -0.9995:
		return Quaternion(a.cross(Vector3.RIGHT if absf(a.x) < 0.8 else Vector3.UP).normalized(), PI)
	return Quaternion(a, b)


## Solves the pose, advances cloth by `delta` seconds and hands everything to the skeleton.
func apply(p: DuelPose, delta: float) -> void:
	solve(p)
	_time_left = minf(_time_left + delta, 0.05)
	while _time_left >= SUBSTEP:
		_time_left -= SUBSTEP
		for c: _Chain in _chains:
			_step_chain(c, SUBSTEP)
	for c: _Chain in _chains:
		_pose_chain(c)
	for i: int in range(_xf.size()):
		var local: Transform3D = _xf[i] if _parent[i] < 0 else _xf[_parent[i]].affine_inverse() * _xf[i]
		_skel.set_bone_pose(i, local)


# ---------------------------------------------------------------------------
# Cloth and hair
# ---------------------------------------------------------------------------

func _build_chains() -> void:
	var groups: Dictionary = {}
	for bone_name: String in _id:
		if bone_name.begins_with("dyn_") or bone_name.begins_with("cape_"):
			var cut: int = bone_name.rfind("_")
			var tag: String = bone_name.left(cut)
			if not groups.has(tag):
				groups[tag] = 0
			groups[tag] = maxi(int(groups[tag]), int(bone_name.substr(cut + 1)) + 1)
	for tag: String in groups:
		var c: _Chain = _Chain.new()
		for i: int in range(int(groups[tag])):
			var b: int = _id["%s_%d" % [tag, i]]
			c.bones.append(b)
			c.points.append(_rest[b].origin)
			if i > 0:
				c.lengths.append(_rest[b].origin.distance_to(c.points[i - 1]))
		c.last = c.points.duplicate()
		c.anchor = _parent[c.bones[0]]
		if tag.begins_with("cape"):
			c.stiffness = 30.0
			c.drag = 4.2
			c.weight = 8.5
			c.tilt = 0.18
			c.radius = 0.035
			c.carry = 0.50
			c.is_cape = true
		elif tag.contains("hair"):
			c.stiffness = 95.0
			c.drag = 5.0
			c.weight = 6.0
			c.carry = 0.62
			c.tilt = 0.6
		elif tag.contains("bandana"):
			c.stiffness = 60.0
			c.drag = 3.5
			c.weight = 3.0
			c.carry = 0.4
			c.tilt = 0.6
		else:
			c.stiffness = 45.0
			c.drag = 4.0
			c.weight = 6.0
			c.carry = 0.3
			c.tilt = 0.4
		groups[tag] = c
		_chains.append(c)
	if groups.has("cape_l") and groups.has("cape_r"):
		(groups["cape_l"] as _Chain).partner = groups["cape_r"]
		(groups["cape_r"] as _Chain).partner = groups["cape_l"]


func _step_chain(c: _Chain, dt: float) -> void:
	var anchor: Transform3D = _xf[c.anchor] * _rest[c.anchor].affine_inverse()
	var n: int = c.points.size()
	var damp: float = exp(-c.drag * dt)
	if c.carry > 0.0:
		var follow: Transform3D = anchor * c.before.affine_inverse()
		for i: int in range(1, n):
			var shift: Vector3 = (follow * c.points[i] - c.points[i]) * c.carry
			c.points[i] += shift
			c.last[i] += shift
		c.before = anchor
	c.points[0] = anchor * _rest[c.bones[0]].origin
	# Cloth remembers how it hangs, not how it was tilted: only the heading of the body turns its shape.
	var ahead: Vector3 = anchor.basis.z * Vector3(1, 0, 1)
	if absf(anchor.basis.y.y) < 0.35 or ahead.length_squared() < 0.02:
		ahead = Vector3.BACK
	var upright: Basis = Basis(_arc(Vector3.BACK, ahead.normalized()))
	# On a body that lies down cloth is spread along it instead of hanging from the shoulders or the belt.
	var lying: float = smoothstep(0.65, 0.25, anchor.basis.y.normalized().y)
	var tilt: float = lerpf(c.tilt, 1.0, lying)
	if tilt > 0.0:
		upright = Basis(upright.get_rotation_quaternion().slerp(anchor.basis.orthonormalized().get_rotation_quaternion(), tilt))
	for i: int in range(1, n):
		var here: Vector3 = c.points[i]
		var vel: Vector3 = (here - c.last[i]) * damp
		var home: Vector3 = c.points[0] + upright * (_rest[c.bones[i]].origin - _rest[c.bones[0]].origin)
		# The shape memory fades towards the free end.
		var hold: float = c.stiffness * lerpf(1.0, 0.35, float(i) / float(n - 1))
		var pull: Vector3 = (home - here) * hold + Vector3.DOWN * c.weight * float(i) / float(n)
		c.last[i] = here
		c.points[i] = here + vel.limit_length(0.05) + pull * dt * dt
	for _pass: int in range(2):
		for i: int in range(1, n):
			var a: Vector3 = c.points[i - 1]
			var d: Vector3 = c.points[i] - a
			c.points[i] = a + d * (c.lengths[i - 1] / maxf(d.length(), 0.0001))
		for i: int in range(1, n):
			c.points[i] = _push_out(c.points[i], c.radius)
			if c.is_cape:
				c.points[i] = _keep_behind(c.points[i], float(i) / float(n - 1), anchor, lying)
	if c.partner != null:
		# Keep the two edges of a cape about as far apart as they were cut.
		for i: int in range(1, n):
			var o: _Chain = c.partner
			var want: float = _rest[c.bones[i]].origin.distance_to(_rest[o.bones[i]].origin)
			var d: Vector3 = c.points[i] - o.points[i]
			var l: float = maxf(d.length(), 0.0001)
			c.points[i] += d / l * (want - l) * 0.25


## Keeps cloth outside the body and above the ground.
func _push_out(p: Vector3, r: float) -> Vector3:
	var hips: Vector3 = _xf[_id["hips"]].origin
	var neck: Vector3 = _xf[_id["head"]].origin
	p = _push_capsule(p, hips, hips.lerp(neck, 0.8), body_radius + r)
	for side: String in ["l", "r"]:
		var knee: Vector3 = _xf[_id["shin_" + side]].origin
		p = _push_capsule(p, _xf[_id["thigh_" + side]].origin, knee, 0.075 + r)
		p = _push_capsule(p, knee, _xf[_id["foot_" + side]].origin, 0.065 + r)
	p.y = maxf(p.y, 0.012)
	return p


## A cape never comes round to the front: it stays behind a plane through the back.
func _keep_behind(p: Vector3, down: float, anchor: Transform3D, lying: float) -> Vector3:
	var hips: Transform3D = _xf[_id["hips"]] * _rest[_id["hips"]].affine_inverse()
	# Level, so that a cape on a leaning back still hangs down instead of standing up.
	var back: Vector3 = -(anchor.basis.z.normalized().lerp(hips.basis.z.normalized(), down)) * Vector3(1.0, lying, 1.0)
	if back.length_squared() < 0.05:
		return p
	back = back.normalized()
	var on_body: Vector3 = _xf[_id["chest"]].origin.lerp(_xf[_id["hips"]].origin, down)
	var depth: float = (p - on_body).dot(back)
	var least: float = lerpf(0.09, 0.02, down)
	if depth < least:
		p += back * (least - depth)
		p.y = maxf(p.y, 0.012)
	return p


static func _push_capsule(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab: Vector3 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	var q: Vector3 = a + ab * t
	var d: Vector3 = p - q
	var l: float = d.length()
	if l >= r or l < 0.0001:
		return p
	return q + d / l * r


func _pose_chain(c: _Chain) -> void:
	var anchor: Transform3D = _xf[c.anchor] * _rest[c.anchor].affine_inverse()
	var n: int = c.points.size()
	var carry: Basis = anchor.basis.orthonormalized()
	for i: int in range(n):
		var a: int = mini(i, n - 2)
		var down: Vector3 = c.points[a + 1] - c.points[a]
		var rest_down: Vector3 = _rest[c.bones[a + 1]].origin - _rest[c.bones[a]].origin
		if c.partner != null:
			var across: Vector3 = c.partner.points[i] - c.points[i]
			var rest_across: Vector3 = _rest[c.partner.bones[i]].origin - _rest[c.bones[i]].origin
			carry = _frame(down, across) * _frame(rest_down, rest_across).transposed()
		else:
			carry = Basis(_arc(carry * rest_down, down)) * carry
		_xf[c.bones[i]] = Transform3D(carry, c.points[i])


static func _frame(down: Vector3, across: Vector3) -> Basis:
	var y: Vector3 = down.normalized()
	var x: Vector3 = (across - y * across.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Lets the cloth settle into the current pose before anyone sees it.
func settle(p: DuelPose) -> void:
	solve(p)
	for c: _Chain in _chains:
		var anchor: Transform3D = _xf[c.anchor] * _rest[c.anchor].affine_inverse()
		for i: int in range(c.points.size()):
			c.points[i] = anchor * _rest[c.bones[i]].origin
		c.last = c.points.duplicate()
		c.before = anchor
	for _i: int in range(45):
		for c: _Chain in _chains:
			_step_chain(c, SUBSTEP)
	apply(p, 0.0)
