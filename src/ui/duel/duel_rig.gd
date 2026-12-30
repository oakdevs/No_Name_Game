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
## Cloth that has to be moved further than this in one frame is looked at once more all over.
const HARD_PUSH: float = 0.02
## What a cape always keeps beyond the distance it was modelled with, because it bulges between its bones.
const CAPE_ROOM: float = 0.006
## The distance such cloth keeps beyond the usual one.
const SPARE: float = 0.03
## Cloth this much further away than it has to be cannot come too close within one frame.
const NEAR: float = 0.02
## Least distance between two hands on the same shaft.
const FIST: float = 0.09
## The most distance any cloth keeps from the body.
const CLOTH_ROOM: float = 0.06
## Parts that decide how much room a fighter takes in the picture.
## The way a bow string goes back at most, in metres.
const FULL_DRAW: float = 0.33
## Where an arrow lies on the bow: beside the grip on the near side, above the fist.
const ARROW_REST: Vector3 = Vector3(-0.018, 0.05, 0.0)
const WIDER: Vector3 = Vector3(0.42, 0.48, 0.0)
const OUTLINE: Array[String] = ["weapon", "weapon_l", "shield", "head", "chest", "hips", "hand_l", "hand_r", "foot_l", "foot_r", "mount"]
## How far a head on the ground can be pushed towards the chest, in radians.
const MAX_NOD: float = 0.6
## How far a broad back may prop up the trunk of a lying body, in radians. Beyond that it would look half seated.
const MAX_SLOPE: float = 0.28
## Half the width of the hips from which on a long shaft is held further out, and the points looked at along the shaft.
const BROAD: float = 0.155
const SHAFT_POINTS: int = 32
## The furthest it is moved.
const MOST_ASIDE: float = 0.08
## How far the second hand may be short of the shaft for it.
const OFF_THE_SHAFT: float = 0.048
const FACES: Array[StringName] = [&"normal", &"effort", &"hurt", &"closed"]
const FACTION_CLOTH: Dictionary = {
	"player": Color(0.05, 0.20, 0.72),
	"enemy": Color(0.62, 0.045, 0.05),
	"ally": Color(0.05, 0.42, 0.13),
}

## Weapon hand: "r" for nearly everyone, "l" for archers.
## Name of the model.
var key: String = ""
var weapon_side: String = "r"
var has_shield: bool = false
## A spear or another pole is kept off broad hips.
var hold_aside: bool = false
## The weapon is a bow with a string that can be drawn.
var has_string: bool = false
## A shield, a lantern or anything else is in the hand without the weapon.
var other_hand_full: bool = false
## Weapon length above the hand, and height of the model.
var reach: float = 0.5
## The weapon is a pole: if the second hand cannot reach it, the first one brings it closer.
var long_shaft: bool = false
## How much of the shaft is below the hand, and how far up the hand is moved from where the model holds it.
var butt: float = 0.1
var grip: float = 0.0
var height: float = 1.0
## How much taller or shorter than usual this figure is. Poses are made for usual ones, so that steps, crouches and the
## place of the feet grow and shrink with it.
var size: float = 1.0
var _fitted: DuelPose = null
var body_radius: float = 0.16
## Widest side of the striking end of the weapon.
var blade_width: float = 0.08
## True when the last solved pose had to stop the weapon at the ground.
var weapon_grounded: bool = false
## The weapon has left the hand and is not shown.
var weapon_gone: bool = false
var materials: Array[StandardMaterial3D] = []
## The animal below, if this is a rider. It turns every pose into one on its back.
var mount: DuelMount = null
## 0 to 1: how much a draught from the ground lifts hair and cloth.
var updraft: float = 0.0
## Air pushed back along the cape by a braking wyvern.
var wing_wind: float = 0.0

var _skel: Skeleton3D = null
var _mesh: MeshInstance3D = null
var _thrown_mesh: ArrayMesh
var _id: Dictionary = {}
var _rest: Array[Transform3D] = []
var _parent: PackedInt32Array = PackedInt32Array()
var _xf: Array[Transform3D] = []
var _chains: Array[_Chain] = []
var _time_left: float = 0.0
var _overlay: StandardMaterial3D = null
## Materials that carry several faces -> how many.
var _face_count: Dictionary = {}
var _face: StringName = &"normal"
## DuelPose.limp of the pose being solved.
var _limp: float = 0.0
## Bone index -> outermost points of that part, in the bone's own space.
var _hulls: Dictionary = {}
## Whether the hips are so wide that a long shaft has to be held further out.
var _broad: bool = false
## Where each boot rolls onto its toe, measured from the ankle.
var _toe: Dictionary = {}
## Bone index of hanging cloth -> half its width there.
var _cloth_width: Dictionary = {}
## Vertices which move together, including folds shared by several bones.
var _patches: Array[_Patch] = []
## Bone index -> the box around all points it has a part in.
var _patch_reach: Dictionary = {}

var _hard_push: bool = false
var _chest: int = -1
## Distance kept from the body beyond the usual one.
var _spare: float = 0.0
var _solids: Array[_Solid] = []
var _probes: Array[_Probe] = []
static var _hull_cache: Dictionary = {}
static var _directions: PackedVector3Array = _sides()
const OUTERMOST_AXES: int = 50
const UPDRAFT: Vector3 = Vector3(0.0, 9.0, 0.0)


class _Patch:
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	var points: PackedVector3Array = []
	var bounds: AABB
	## Lifted this much further, to cover what the rounding of the weights leaves out.
	var margin: float = 0.0


class _Chain:
	var bones: PackedInt32Array = PackedInt32Array()
	var points: PackedVector3Array = PackedVector3Array()
	var last: PackedVector3Array = PackedVector3Array()
	var lengths: PackedFloat32Array = PackedFloat32Array()
	var anchor: int = -1
	var partner: _Chain = null
	## How strongly the cloth falls back to where it hangs. Independent of its length.
	var stiffness: float = 60.0
	var drag: float = 10.0
	var weight: float = 5.0
	var radius: float = 0.02
	## Share of the body's movement the cloth follows at once instead of lagging behind (the free end follows less).
	var carry: float = 0.0
	var before: Transform3D = Transform3D.IDENTITY
	var is_cape: bool = false
	## How much the hanging shape leans with the body part it hangs from.
	var tilt: float = 0.0
	## How far it can swing out from where it hangs, in radians.
	var swing: float = 1.0
	## Where it hangs seen from the middle of the body; the body pushes it out to that side and never through itself.
	var outside: Vector3 = Vector3.BACK
	## The same in this frame: the way cloth is pushed.
	var aim: Vector3 = Vector3.ZERO
	var half_width: float = 0.0
	## Row of the cloth -> solids near enough in this frame, as indices.
	var near: Array[PackedInt32Array] = []


## A part of the body that cloth cannot pass, as the distance of its surface in the 26 directions of _sides().
class _Solid:
	var bone: int = -1
	var reach: PackedFloat32Array = PackedFloat32Array()
	var middle: Vector3 = Vector3.ZERO
	var radius: float = 0.0
	## Everything outside this box is far enough away, whatever the cloth.
	var box: AABB = AABB()
	# Where the part is in this frame.
	var at: Vector3 = Vector3.ZERO
	var inverse: Transform3D = Transform3D.IDENTITY
	## Arms and shield: cloth stays between them and the body, so it never hides a hand.
	var is_arm: bool = false
	## Something under the fighter that is no part of him, a horse for instance: where it is now. A cape is cut to lie
	## on it with its middle; only its edges have to be kept out, and those slide off to their side.
	var beneath: bool = false
	var place: Transform3D = Transform3D.IDENTITY
	## An arm that lies against the body: cloth goes round both, there is no room for it between them.
	var pressed: bool = false


## A spot on the cloth that is kept out of the body. It lies between two rows and, on a cape, between the two edges.
class _Probe:
	var chain: _Chain = null
	var row: int = 1
	var down: float = 1.0
	var across: float = 0.0
	## Sideways distance from a single chain.
	var aside: float = 0.0
	## Distance to keep from every solid. Smaller where the cloth already rests closer to it.
	var room: PackedFloat32Array = PackedFloat32Array()
	## For every solid the direction in which it was clear of it the last time. Mostly it still is.
	var clear: PackedInt32Array = PackedInt32Array()
	var touched: bool = false


static func has_model(key: String) -> bool:
	return key != "" and ResourceLoader.exists("%sduel_%s.glb" % [MODEL_DIR, key])


func setup(model_key: String, faction: String) -> bool:
	key = model_key
	var scene: PackedScene = DuelModels.fetch("duel_" + key)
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
	var other: int = int(_id.get("hand_l" if weapon_side == "r" else "hand_r", -1))
	has_string = _id.has("weapon") and _id.has("weapon_string")
	other_hand_full = other >= 0 and _parent.has(other)
	height = _mesh.get_aabb().end.y
	size = FigureSizes.duel(key)
	body_radius = clampf(absf(_rest[_id["uarm_l"]].origin.x) * 0.62, 0.11 * minf(size, 1.0), 0.19 * maxf(size, 1.0))
	_measure(key)
	_build_chains()
	return true


## Finds the outermost points of every solid part. Works on positions only, whatever the mesh density.
func _measure(key: String) -> void:
	if not _hull_cache.has(key):
		_hull_cache[key] = _find_hulls()
	_hulls = _hull_cache[key][0]
	for q: Vector3 in _hulls.get(_id["hips"], PackedVector3Array()):
		_broad = _broad or absf((_rest[_id["hips"]] * q).x) > BROAD * size
	_cloth_width = _hull_cache[key][1]
	_patches.assign(_hull_cache[key][2].values())
	_patch_reach = _hull_cache[key][3]
	# Find the effective pivot from the sole when the heel is halfway up. A long boot rolls further.
	for side: String in ["l", "r"]:
		var fi: int = _id["foot_" + side]
		var tipped: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI / 6.0), Vector3.ZERO)
		_toe[side] = (_depth(fi, tipped) - _rest[fi].origin.y * cos(PI / 6.0)) / sin(PI / 6.0)
	if _id.has("weapon"):
		var low: Vector3 = Vector3.INF
		var high: Vector3 = -Vector3.INF
		var points: PackedVector3Array = _hulls.get(_id["weapon"], PackedVector3Array())
		for q: Vector3 in points:
			if q.y > reach * 0.55:
				low = low.min(q)
				high = high.max(q)
			butt = maxf(butt, -q.y)
		if low.x <= high.x:
			blade_width = clampf(maxf(high.x - low.x, high.z - low.z), 0.05, 0.40)


## The weapon alone, as it is held: +Y to the tip, +Z to the edge, the origin at its lower end.
func weapon_model() -> MeshInstance3D:
	prepare_throw()
	var shown: MeshInstance3D = MeshInstance3D.new()
	shown.mesh = _thrown_mesh
	shown.layers = 1 | DuelStage.FIGURE_LAYER
	return shown


## Extract the weapon once while the curtain is down. Each throw uses its own
## transform but shares the same surfaces and the fighter's materials.
func prepare_throw() -> void:
	if _thrown_mesh != null:
		return
	var wi: int = _id["weapon"]
	var home: Transform3D = Transform3D(Basis.IDENTITY, Vector3.UP * butt) * _rest[wi].affine_inverse()
	var out: ArrayMesh = ArrayMesh.new()
	var binds: PackedInt32Array = PackedInt32Array()
	for i: int in range(_mesh.skin.get_bind_count() if _mesh.skin != null else 0):
		if (_id.get(String(_mesh.skin.get_bind_name(i)), _mesh.skin.get_bind_bone(i))) == wi:
			binds.append(i)
	for s: int in range(_mesh.mesh.get_surface_count()):
		var arrays: Array = _mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / maxi(verts.size(), 1)
		if per == 0:
			continue
		# Old number of a corner -> its number in the weapon, or -1.
		var place: PackedInt32Array = PackedInt32Array()
		place.resize(verts.size())
		place.fill(-1)
		var kept: PackedInt32Array = PackedInt32Array()
		for i: int in range(verts.size()):
			for k: int in range(i * per, i * per + per):
				if weights[k] > 0.5 and binds.has(bones[k]):
					place[i] = kept.size()
					kept.append(i)
		if kept.is_empty():
			continue
		var index: PackedInt32Array = PackedInt32Array()
		var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, all.size(), 3):
			if place[all[i]] >= 0 and place[all[i + 1]] >= 0 and place[all[i + 2]] >= 0:
				index.append_array(PackedInt32Array([place[all[i]], place[all[i + 1]], place[all[i + 2]]]))
		if index.is_empty():
			continue
		var part: Array = []
		part.resize(Mesh.ARRAY_MAX)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var at: PackedVector3Array = PackedVector3Array()
		var up: PackedVector3Array = PackedVector3Array()
		var tints: PackedColorArray = PackedColorArray()
		var uvs: PackedVector2Array = PackedVector2Array()
		for i: int in kept:
			at.append(home * verts[i])
			up.append((home.basis * normals[i]).normalized())
			if arrays[Mesh.ARRAY_COLOR] != null:
				tints.append(arrays[Mesh.ARRAY_COLOR][i])
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uvs.append(arrays[Mesh.ARRAY_TEX_UV][i])
		part[Mesh.ARRAY_VERTEX] = at
		part[Mesh.ARRAY_NORMAL] = up
		part[Mesh.ARRAY_INDEX] = index
		if not tints.is_empty():
			part[Mesh.ARRAY_COLOR] = tints
		if not uvs.is_empty():
			part[Mesh.ARRAY_TEX_UV] = uvs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		out.surface_set_material(out.get_surface_count() - 1, _mesh.get_active_material(s))
	_thrown_mesh = out


## Solid outlines, cloth widths and groups of vertices with the same skin weights.
func _find_hulls() -> Array[Dictionary]:
	var patches: Dictionary = {}
	var cells: Dictionary = {}
	var wide: Dictionary = {}
	var bind_bone: PackedInt32Array = PackedInt32Array()
	for i: int in range(_mesh.skin.get_bind_count() if _mesh.skin != null else 0):
		var bone_name: String = _mesh.skin.get_bind_name(i)
		var b: int = int(_id[bone_name]) if _id.has(bone_name) else _mesh.skin.get_bind_bone(i)
		bone_name = _skel.get_bone_name(b)
		bind_bone.append(b)
		if bone_name.begins_with("dyn_") or bone_name.begins_with("cape_"):
			wide[b] = 0.0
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
			# Keep the blend for the floor. A point halfway between two cape edges can be well below both.
			# Tenths are fine enough, and they leave a few hundred groups instead of thousands.
			var blend: int = 0
			for k: int in range(i * per, i * per + per):
				var part: int = roundi(weights[k] * 10.0)
				if part > 0:
					blend += hash(bind_bone[bones[k]] * 32 + part)
			if not patches.has(blend):
				var piece: _Patch = _Patch.new()
				var sum: float = 0.0
				for k: int in range(i * per, i * per + per):
					var part: int = roundi(weights[k] * 10.0)
					if part > 0:
						piece.bones.append(bind_bone[bones[k]])
						piece.weights.append(part)
						sum += part
				for k: int in range(piece.weights.size()):
					piece.weights[k] /= sum
				piece.margin = 0.0025 if piece.bones.size() == 1 else 0.004
				patches[blend] = piece
			(patches[blend] as _Patch).points.append(verts[i])
			# A robe hangs on several chains at once: it is cloth as soon as they hold a good part of it together.
			var hanging: float = 0.0
			for k: int in range(i * per, i * per + per):
				hanging += weights[k] if wide.has(bind_bone[bones[k]]) else 0.0
			if not wide.has(b) and hanging > 0.2:
				continue
			if wide.has(b):
				wide[b] = maxf(wide[b], absf(verts[i].x - _rest[b].origin.x))
			else:
				if not cells.has(b):
					cells[b] = {}
				# One point per centimetre is plenty.
				cells[b][Vector3i(verts[i] * 100.0)] = verts[i]
	var dirs: PackedVector3Array = _directions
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
	var reach_of: Dictionary = {}
	for patch: _Patch in patches.values():
		patch.points = _outermost(patch.points)
		patch.bounds = AABB(patch.points[0], Vector3.ZERO)
		for q: Vector3 in patch.points:
			patch.bounds = patch.bounds.expand(q)
		for b: int in patch.bones:
			reach_of[b] = patch.bounds.merge(reach_of.get(b, patch.bounds))
	return [hulls, wide, patches, reach_of]


## The points furthest out in about a hundred directions. Sorting turned copies is many times faster than comparing one by one.
static func _outermost(points: PackedVector3Array) -> PackedVector3Array:
	if points.size() <= _directions.size():
		return points
	var found: Dictionary = {}
	for d: int in range(OUTERMOST_AXES):
		# Evenly spread over half a sphere, the other half comes with the far end of each axis.
		var y: float = (d + 0.5) / OUTERMOST_AXES
		var around: float = d * PI * (3.0 - sqrt(5.0))
		var axis: Vector3 = Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
		var turned: Basis = Basis(Quaternion(axis, Vector3.RIGHT))
		var sorted: PackedVector3Array = Transform3D(turned, Vector3.ZERO) * points
		sorted.sort()
		found[(turned.inverse() * sorted[0]).snappedf(0.0001)] = true
		found[(turned.inverse() * sorted[sorted.size() - 1]).snappedf(0.0001)] = true
	return PackedVector3Array(found.keys())


## The 26 directions in which the parts are measured.
static func _sides() -> PackedVector3Array:
	var dirs: PackedVector3Array = PackedVector3Array()
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				if x != 0 or y != 0 or z != 0:
					dirs.append(Vector3(x, y, z).normalized())
	return dirs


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
		var mark: int = src.resource_name.rfind("_faces")
		if mark >= 0:
			_face_count[m] = maxi(1, src.resource_name.substr(mark + 6).to_int())
			m.uv1_scale.x = 1.0 / float(_face_count[m])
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
	if mount != null:
		mount.set_flash(amount)


## Shows one of the faces "normal", "effort", "hurt", "closed" or "blink". Models with a single face ignore it.
##
## A material called "<name>_faces<n>" carries n equally wide pictures side by side in this order: normal, effort,
## hurt, closed. The model's UVs are the same as for a single picture. Without a fourth picture "closed" shows "hurt", and nobody blinks.
func set_face(face: StringName) -> void:
	if mount != null:
		mount.set_face(face)
	if face == _face:
		return
	_face = face
	for m: StandardMaterial3D in _face_count:
		var count: int = _face_count[m]
		var cell: int = maxi(FACES.find(face), 0)
		if face == &"blink" and count >= 4:
			cell = 3
		elif cell >= count:
			cell = 2 if face == &"closed" and count == 3 else 0
		m.uv1_offset.x = float(cell) / float(count)


func bone_position(bone_name: String) -> Vector3:
	return _xf[_id[bone_name]].origin if _id.has(bone_name) else Vector3(0.0, height * 0.6, 0.0)


func bone_transform(bone_name: String) -> Transform3D:
	return _xf[_id[bone_name]] if _id.has(bone_name) else Transform3D.IDENTITY


## Outermost points of the named parts in the last solved pose; "mount" is the whole animal. An empty list means every solid part.
func outline(parts: Array[String] = []) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if parts.is_empty():
		for b: int in _hulls:
			out.append_array(_xf[b] * (_hulls[b] as PackedVector3Array))
	if mount != null and parts.has("mount"):
		out.append_array(mount.outline())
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
	return (w.origin - w.basis.y * (p.slide * size - grip)).distance_to(_xf[_parent[_id["weapon"]]].origin)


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
	if mount != null:
		p = mount.seat(p)
	elif size != 1.0:
		p = _sized(p)
	var chest: int = _id["chest"]
	var hips_b: Basis = _euler(p.hips_rot)
	var chest_b: Basis = hips_b * _euler(p.chest)
	_solve_trunk(p, hips_b, chest_b, 0.0)
	if chest_b.y.y < 0.75 or p.hips.y < -0.10 * size or _under(_id["hips"], _xf[_id["hips"]]) > 0.0:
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
			_solve_leg("l", p.foot_l, p.foot_l_rot, hips_b, p.hips_rot.y)
			_solve_leg("r", p.foot_r, p.foot_r_rot, hips_b, p.hips_rot.y)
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
	_solve_leg("l", p.foot_l, p.foot_l_rot, hips_b, p.hips_rot.y)
	_solve_leg("r", p.foot_r, p.foot_r_rot, hips_b, p.hips_rot.y)


## Channels of a pose that are measured in metres.
func _lengths() -> Array[StringName]:
	return [&"hips", &"foot_l", &"foot_r", &"slide", &"apart", &"draw", &"plant_at", &"plant_on"]


## The same pose for a figure of this size.
func _sized(p: DuelPose) -> DuelPose:
	if _fitted == null:
		_fitted = DuelPose.new()
	_fitted.copy_from(p)
	for channel: StringName in _lengths():
		_fitted.set(channel, p.get(channel) * size)
	return _fitted


func _solve_arms(p: DuelPose, chest: int, chest_b: Basis) -> void:
	var w: String = weapon_side
	var o: String = "l" if w == "r" else "r"
	var hand: Vector3 = p.hand_r if w == "r" else p.hand_l
	if mount != null and mount.size > 1.0:
		# On a broader animal the weapon is carried further out and higher.
		hand += WIDER * Vector3(-1.0 if w == "r" else 1.0, 1.0, 1.0) * (mount.size - 1.0)
	var held: Quaternion = p.weapon
	_solve_arm(w, hand, chest, chest_b, Vector3.INF, held, true)
	weapon_grounded = false
	var second: Vector3 = Vector3.INF
	if _id.has("weapon"):
		var wi: int = _id["weapon"]
		var slide: float = p.slide - grip
		_place_weapon(held, slide)
		var pinned: Vector3 = Vector3.INF
		if p.plant > 0.001:
			# The blade is stuck: swing the shaft towards the hand and move the hand onto it.
			var grip: Vector3 = _xf[_parent[wi]].origin
			# When the elbow is straight the hand can no longer follow the haft.
			# Turn it towards the shoulder before the arm runs out of reach.
			var shoulder: Vector3 = _xf[_id["uarm_" + w]].origin
			var reach: float = _arm_length(w) * 1.17
			var free: Basis = Basis(held)
			var turned: Basis = free
			for _pass: int in range(4):
				turned = Basis(_arc(free * (p.plant_on + Vector3.UP * slide), p.plant_at - grip)) * free
				# The butt of a long shaft has to stay above the ground as well.
				var sunk: float = _under(wi, Transform3D(turned, p.plant_at - turned * p.plant_on))
				var to_hand: Vector3 = p.plant_at - turned * (p.plant_on + Vector3.UP * slide) - shoulder
				if to_hand.length() > reach:
					grip = shoulder + to_hand.limit_length(reach)
				elif sunk < 0.0005:
					break
				grip.y += sunk * 1.1
			held = held.slerp(turned.get_rotation_quaternion(), p.plant)
			pinned = p.plant_at - turned * (p.plant_on + Vector3.UP * slide)
			_solve_arm(w, hand, chest, chest_b, pinned, held, true, p.plant)
			_place_weapon(held, slide)
		if long_shaft and p.two_hand > 0.001 and p.plant < 0.001:
			# Two arms on one shaft: if the second one is too short, the first gives way and brings the shaft closer.
			for _pass: int in range(2):
				var gap: Vector3 = _short_of_shaft(o, chest, _xf[wi].origin - _xf[wi].basis.y * slide, _xf[wi].basis.y, p.apart)
				if gap.length_squared() < 0.000004:
					break
				pinned = _xf[_parent[wi]].origin + gap * p.two_hand
				_solve_arm(w, hand, chest, chest_b, pinned, held, true, 1.0)
				_place_weapon(held, slide)
		if hold_aside and _broad and p.plant < 0.001 and p.limp < 0.001:
			# On broad hips the shaft is held a little further out, or it runs through them, as far as both hands stay on it.
			var aside: Vector3 = (_xf[chest].basis.x * (-1.0 if w == "r" else 1.0) * Vector3(1, 0, 1)).normalized()
			var from: Vector3 = _xf[_parent[wi]].origin
			var was: Vector3 = pinned
			var out: float = 0.0
			for _pass: int in range(3):
				var inside: float = _shaft_inside(wi)
				if inside < 0.002 or out >= MOST_ASIDE * size:
					break
				out = minf(out + inside * 1.15, MOST_ASIDE * size)
				pinned = from + aside * out
				_solve_arm(w, hand, chest, chest_b, pinned, held, true, 1.0)
				_place_weapon(held, slide)
			for _pass: int in range(5):
				if out == 0.0 or p.two_hand < 0.001 or _short_of_shaft(o, chest, _xf[wi].origin - _xf[wi].basis.y * slide, _xf[wi].basis.y, p.apart).length() * p.two_hand < OFF_THE_SHAFT:
					break
				out = out * 0.6 if _pass < 4 else 0.0
				pinned = from + aside * out if out > 0.0 else was
				_solve_arm(w, hand, chest, chest_b, pinned, held, true, 0.0 if pinned == Vector3.INF else 1.0)
				_place_weapon(held, slide)
		var lift: float = 0.0
		for _pass: int in range(6):
			# Let the edge catch before the wrist rolls over. Leave a sliver of light above the paving.
			var under: float = _depth(wi, _xf[wi]) + 0.009 * _limp
			if under < 0.0005:
				break
			weapon_grounded = true
			lift += under
			_solve_arm(w, hand, chest, chest_b, pinned, held, true, (1.0 if p.plant < 0.001 else p.plant) if pinned != Vector3.INF else 0.0, lift)
			_place_weapon(held, slide)
		if p.two_hand > 0.001:
			second = _pulled_string(p.draw) if has_string else _on_shaft(o, chest, _xf[wi].origin - _xf[wi].basis.y * slide, _xf[wi].basis.y, p.apart)
	var other: Vector3 = p.hand_l if o == "l" else p.hand_r
	if has_string and weapon_side == "l" and p.two_hand > 0.001 and p.two_hand < 1.0:
		# On the way to the string the fingers go round the ribs, not along the chord through them.
		var around: Vector3 = Vector3(-0.16, 0.05, 0.18) * size
		second += around * (4.0 * (1.0 - p.two_hand))
	_solve_arm(o, other, chest, chest_b, second, p.shield, false, p.two_hand)
	if has_string:
		_bend_bow(p)
	if _id.has("shield"):
		_place_shield(p)
		var under: float = _under(_id["shield"], _xf[_id["shield"]])
		if under > 0.0005:
			_solve_arm(o, other, chest, chest_b, second, p.shield, false, p.two_hand, under)
			_place_shield(p)
	# A second weapon follows its hand as it was made, until a pose steers it by itself.
	if p.limp > 0.0 and _id.has("weapon_l"):
		# Roll the second wrist too, so the dagger comes to rest flat alongside the fingers.
		var wrist: int = _id["hand_l"]
		var blade: Basis = _xf[wrist].basis * _rest[wrist].basis.inverse() * _rest[_id["weapon_l"]].basis
		var flat: Vector3 = Vector3(0.78, 0.0, -0.62).normalized()
		var roll: Quaternion = _arc(blade.y, flat)
		_xf[wrist].basis = Basis(Quaternion.IDENTITY.slerp(roll, p.limp)) * _xf[wrist].basis
	for tag: String in ["weapon_l", "weapon_l_tip", "weapon_l_base"]:
		if _id.has(tag):
			var i: int = _id[tag]
			_xf[i] = _xf[_parent[i]] * (_rest[_parent[i]].affine_inverse() * _rest[i])


## How deep the shaft runs in the own hips or chest.
func _shaft_inside(wi: int) -> float:
	var butt_at: Vector3 = _xf[wi].origin - _xf[wi].basis.y * butt
	var tip: Vector3 = _xf[_id["weapon_tip"]].origin
	var out: float = 0.0
	for part: String in ["hips", "chest"]:
		var middle: Vector3 = _xf[_id[part]].origin
		for j: int in range(SHAFT_POINTS + 1):
			var at: Vector3 = butt_at.lerp(tip, float(j) / SHAFT_POINTS)
			if at.distance_squared_to(middle) < 0.16 * size * size:
				out = maxf(out, -distance_to(part, at))
	return out


## The middle of the string when it is pulled back by `draw`.
func _pulled_string(draw: float) -> Vector3:
	var at: Vector3 = _rest[_id["weapon"]].affine_inverse() * _rest[_id["weapon_string"]].origin
	return _xf[_id["weapon"]] * (at + Vector3.FORWARD * draw)


## The string follows the hand that holds it, also if the arm is too short for the whole way, and the limbs give.
func _bend_bow(p: DuelPose) -> void:
	var wi: int = _id["weapon"]
	var si: int = _id["weapon_string"]
	var hand: Vector3 = _xf[_id["hand_l" if weapon_side == "r" else "hand_r"]].origin
	var at: Vector3 = _pulled_string(p.draw).lerp(hand, smoothstep(0.9, 1.0, p.two_hand))
	var bent: float = clampf(p.draw / (FULL_DRAW * size), 0.0, 1.0)
	_xf[wi].basis = _xf[wi].basis * Basis.from_scale(Vector3(1.0, 1.0 - 0.07 * bent, 1.0 + 0.35 * bent))
	for tag: String in ["weapon_tip", "weapon_base"]:
		_xf[_id[tag]] = _xf[wi] * (_rest[wi].affine_inverse() * _rest[_id[tag]])
	_xf[si].origin = at


## An arrow in the hand that draws, in the last solved pose: +Y to its point, the origin at the nock. On the string it lies
## on the bow, otherwise it hangs from the fist.
func arrow(on_string: float, length: float) -> Transform3D:
	var hand: Transform3D = _xf[_id["hand_l" if weapon_side == "r" else "hand_r"]]
	# On its way to the string it stays between the fingers.
	var nock: Vector3 = hand.origin
	var rest: Vector3 = _xf[_id["weapon"]].origin + _xf[_id["weapon"]].basis.orthonormalized() * ARROW_REST * size
	var hang: Vector3 = Vector3(-0.64, -0.32, 0.84).normalized()
	var way: Vector3 = hang.slerp((rest - nock).normalized(), smoothstep(0.55, 1.0, on_string))
	# The point stays above the ground: the lower the hand, the flatter the arrow.
	var steepest: float = clampf((0.03 - nock.y) / length, -1.0, 0.9)
	if way.y < steepest:
		var level: Vector3 = Vector3(way.x, 0.0, way.z).normalized() * sqrt(1.0 - steepest * steepest)
		way = Vector3(level.x, steepest, level.z)
	return Transform3D(Basis(DuelPose.aim(way, Vector3.UP)), nock)


## The way the shaft has to move until the arm of the second hand reaches it.
func _short_of_shaft(side: String, chest: int, from: Vector3, way: Vector3, apart: float) -> Vector3:
	var shoulder: Vector3 = _xf[chest] * (_rest[_id["uarm_" + side]].origin - _rest[chest].origin)
	var to: Vector3 = shoulder - _on_shaft(side, chest, from, way, apart)
	var far: float = to.length() - _arm_length(side) * 1.06
	return to.normalized() * far if far > 0.0 else Vector3.ZERO


## From the shoulder of the shield arm (or the one without the weapon) to its hand.
func arm_length() -> float:
	return _arm_length("l" if weapon_side == "r" else "r")


func _arm_length(side: String) -> float:
	var elbow: Vector3 = _rest[_id["farm_" + side]].origin
	return elbow.distance_to(_rest[_id["uarm_" + side]].origin) + elbow.distance_to(_rest[_id["hand_" + side]].origin)


## Where the second hand holds the shaft: `apart` up from the first one at `from`, or as near to that as its arm reaches.
func _on_shaft(side: String, chest: int, from: Vector3, way: Vector3, apart: float) -> Vector3:
	var ui: int = _id["uarm_" + side]
	var shoulder: Vector3 = _xf[chest] * (_rest[ui].origin - _rest[chest].origin)
	var arm: float = 1.06 * _arm_length(side)
	var nearest: float = (shoulder - from).dot(way)
	var span: float = sqrt(maxf(arm * arm - (from + way * nearest).distance_squared_to(shoulder), 0.0))
	var at: float = clampf(apart, nearest - span, nearest + span)
	# Two fists need two places.
	at = maxf(at, FIST * size) if apart > 0.0 else minf(at, -FIST * size)
	return from + way * at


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
	for tag: String in ["weapon_tip", "weapon_base", "weapon_string"]:
		if not _id.has(tag):
			continue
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
	# Even upright a fist can touch down before the axe, or on the way back to the shaft.
	if _xf[hi].origin.y < 0.20 * size:
		var sunk: float = _under(hi, _xf[hi])
		if sunk > 0.0005 and lift == 0.0 and chest_b.y.y >= 0.5:
			_solve_arm(side, target_rel, chest, chest_b, second, held, is_weapon, second_weight, sunk)
			return
		_xf[hi].origin.y += sunk
	var pi: int = _id["pauldron_" + side]
	var follow: Quaternion = chest_b.get_rotation_quaternion().slerp(ub.get_rotation_quaternion(), 0.38)
	_xf[pi] = Transform3D(Basis(follow), shoulder)


## `hips_yaw`: how far the hips themselves are turned, counted like the turn of the foot.
func _solve_leg(side: String, offset: Vector3, rot: Vector3, hips_b: Basis, hips_yaw: float) -> void:
	var ti: int = _id["thigh_" + side]
	var si: int = _id["shin_" + side]
	var fi: int = _id["foot_" + side]
	var hip: Vector3 = _xf[_id["hips"]] * (_rest[ti].origin - _rest[_id["hips"]].origin)
	# The height of a step counts from the lowest point of the boot, however it is tipped.
	var foot: Transform3D = _foot_transform(side, offset * Vector3(1, 0, 1), rot)
	foot.origin.y += maxf(0.0, _under(fi, foot) - _under(fi, _rest[fi])) + offset.y
	var rest_t: Vector3 = _rest[si].origin - _rest[ti].origin
	var rest_s: Vector3 = _rest[fi].origin - _rest[si].origin
	var forward: Vector3 = (foot.basis.z + hips_b.z * 0.6 + Vector3(0.0, 0.15, 0.0)).normalized()
	var j: Array[Vector3] = _bend(hip, foot.origin, rest_t.length(), rest_s.length(), forward, 1.14)
	var base: Basis = hips_b * Basis(Vector3.UP, deg_to_rad(knee_turn(rot, hips_yaw)))
	_xf[ti] = Transform3D(Basis(_arc(base * rest_t, j[0] - hip)) * base, hip)
	_xf[si] = Transform3D(Basis(_arc(base * rest_s, j[1] - j[0])) * base, j[0])
	_xf[fi] = Transform3D(foot.basis, j[1])
	# A leg that cannot reach its mark must not push the foot into the ground instead.
	_xf[fi].origin.y += maxf(0.0, _under(fi, _xf[fi]) - _under(fi, _rest[fi]))


## How far thigh and shin turn against the hips: half of what the foot does, so that the knee stays between the two.
## Whole turns of the body do not count. A foot that points the other way pulls to neither side, and lifted toes pull
## less, so there is no angle at which the leg would flip over.
static func knee_turn(foot: Vector3, hips_yaw: float) -> float:
	var apart: float = wrapf(foot.y - hips_yaw, -180.0, 180.0)
	return signf(apart) * minf(absf(apart), 180.0 - absf(apart)) * 0.5 * smoothstep(-60.0, -30.0, foot.x)


## A foot turns on its ball, a lifted heel pivots around it as well and lifted toes around the heel, so that whatever
## touches the ground stays where it is. `offset` is where the ankle would be with the foot turned as in the guard.
func _foot_transform(side: String, offset: Vector3, rot: Vector3) -> Transform3D:
	var rest: Vector3 = _rest[_id["foot_" + side]].origin
	var ball: Vector3 = Vector3(0.0, -rest.y, 0.09 * size)
	var pivot: Vector3 = ball if rot.x > 0.0 else Vector3(0.0, -rest.y, -0.05 * size)
	var stance: Basis = Basis(Vector3.UP, deg_to_rad(6.0 if side == "l" else -40.0))
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(rot.y))
	var b: Basis = yaw * Basis(Vector3.RIGHT, deg_to_rad(rot.x))
	# Beyond the ball the boot rolls on over its toe cap.
	var roll: Vector3 = yaw.z * (float(_toe[side]) - ball.z) * (1.0 - cos(deg_to_rad(maxf(rot.x, 0.0))))
	return Transform3D(b, rest + offset + stance * ball - yaw * ball + yaw * pivot - b * pivot + roll)


## How far the hips must sink so that both legs reach their feet.
func _drop_to_reach(p: DuelPose, hips_p: Vector3, hips_b: Basis) -> float:
	var drop: float = 0.0
	for side: String in ["l", "r"]:
		var ti: int = _id["thigh_" + side]
		var si: int = _id["shin_" + side]
		var fi: int = _id["foot_" + side]
		var leg: float = _rest[ti].origin.distance_to(_rest[si].origin) + _rest[si].origin.distance_to(_rest[fi].origin)
		var hip: Vector3 = hips_p + hips_b * (_rest[ti].origin - _rest[_id["hips"]].origin)
		var foot: Vector3 = _foot_transform(side, p.foot_l if side == "l" else p.foot_r, p.foot_l_rot if side == "l" else p.foot_r_rot).origin
		var flat: float = Vector2(hip.x - foot.x, hip.z - foot.z).length()
		var rise: float = sqrt(maxf(leg * leg * 0.985 - flat * flat, 0.0))
		drop = maxf(drop, hip.y - foot.y - rise)
	return clampf(drop, 0.0, 0.14 * size)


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
	var moved: bool = false
	while _time_left >= SUBSTEP:
		_time_left -= SUBSTEP
		_swing_cloth(SUBSTEP)
		moved = true
	if moved:
		_keep_cloth_out()
	for c: _Chain in _chains:
		_pose_chain(c)
	var landing: bool = p.limp > 0.0 or weapon_grounded or p.plant > 0.0
	var posed: Array[Transform3D] = []
	for i: int in range(_xf.size()):
		var local: Transform3D = _xf[i] if _parent[i] < 0 else _xf[_parent[i]].affine_inverse() * _xf[i]
		if weapon_gone and i == _id.get("weapon", -1):
			local = local.scaled_local(Vector3.ONE * 0.0001)
		_skel.set_bone_pose(i, local)
		if landing:
			# Skeleton3D keeps rotation and scale separately. After a squash, the transforms
			# it actually draws may differ from the ones the arm and leg solvers used.
			posed.append((Transform3D.IDENTITY if _parent[i] < 0 else posed[_parent[i]]) * _skel.get_bone_pose(i))
	if landing:
		_rest_on_floor(posed, p.limp > 0.0)
	if mount != null:
		mount.apply(delta)


## Project the lowest skinned point of each fold onto the floor. Distribute the correction over
## its bones, keeping already clear neighbours in place. This does not add velocity to the cloth.
func _rest_on_floor(posed: Array[Transform3D], fallen: bool) -> void:
	var skin: Array[Transform3D] = []
	var lift: PackedFloat32Array = []
	lift.resize(posed.size())
	for i: int in range(posed.size()):
		skin.append(posed[i] * _rest[i].affine_inverse())
	# A blended point is never lower than the lowest of its bones would carry it.
	var near_floor: PackedByteArray = []
	near_floor.resize(posed.size())
	for b: int in _patch_reach:
		var down: Vector3 = -Vector3(skin[b].basis.x.y, skin[b].basis.y.y, skin[b].basis.z.y)
		near_floor[b] = int(skin[b].origin.y - down.dot((_patch_reach[b] as AABB).get_support(down)) < 0.004)
	var weapon: int = _id.get("weapon", -1)
	for patch: _Patch in _patches:
		if not fallen and patch.bones[0] != weapon:
			continue
		var near: bool = false
		for b: int in patch.bones:
			near = near or near_floor[b] == 1
		if not near:
			continue
		var up: Vector3 = Vector3.ZERO
		var height_at_origin: float = 0.0
		for j: int in range(patch.bones.size()):
			var xf: Transform3D = skin[patch.bones[j]]
			up += Vector3(xf.basis.x.y, xf.basis.y.y, xf.basis.z.y) * patch.weights[j]
			height_at_origin += xf.origin.y * patch.weights[j]
		var deepest: float = -height_at_origin - up.dot(patch.bounds.get_support(-up))
		if deepest <= -patch.margin:
			continue
		var total: float = 0.0
		for weight: float in patch.weights:
			total += weight * weight
		# Skipped where the lift found so far already covers all of it.
		var covered: bool = true
		for j: int in range(patch.bones.size()):
			covered = covered and lift[patch.bones[j]] >= (deepest + patch.margin) * patch.weights[j] / total
		if covered:
			continue
		var depth: float = -patch.margin
		for q: Vector3 in patch.points:
			depth = maxf(depth, -height_at_origin - up.dot(q))
		if depth <= -patch.margin:
			continue
		for j: int in range(patch.bones.size()):
			var b: int = patch.bones[j]
			lift[b] = maxf(lift[b], (depth + patch.margin) * patch.weights[j] / total)
	for tag: String in ["weapon", "weapon_l", "shield"]:
		if _id.has(tag):
			var item: int = _id[tag]
			var hand: int = _parent[item]
			lift[item] = maxf(lift[item], lift[hand])
			lift[hand] = lift[item]
	# Move in stage space: an elbow coming up must not also raise the wrist.
	for i: int in range(posed.size()):
		var parent: int = _parent[i]
		if parent >= 0 and lift[i] != lift[parent]:
			var offset: Vector3 = posed[parent].basis.inverse() * Vector3.UP * (lift[i] - lift[parent])
			_skel.set_bone_pose_position(i, _skel.get_bone_pose_position(i) + offset)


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
			c.stiffness = 72.0
			c.drag = 10.5
			c.weight = 9.0
			c.tilt = 0.18
			c.radius = CLOTH_ROOM
			c.carry = 0.55
			# The shorter the drop, the less room the hem has to flare above the belt.
			c.swing = 0.68 if size < 0.8 else 0.95
			c.is_cape = true
		elif tag.contains("hair"):
			c.stiffness = 95.0
			c.drag = 9.0
			c.weight = 6.0
			c.carry = 0.62
			c.tilt = 0.6
			c.swing = 0.9
		elif tag.contains("bandana"):
			c.stiffness = 60.0
			c.drag = 6.0
			c.weight = 4.0
			c.carry = 0.45
			c.tilt = 0.6
			c.swing = 1.2
		else:
			c.stiffness = 70.0
			c.drag = 9.0
			c.weight = 8.0
			c.carry = 0.45
			c.tilt = 0.4
			c.swing = 1.0
			c.radius = 0.012
		groups[tag] = c
		_chains.append(c)
	if groups.has("cape_l") and groups.has("cape_r"):
		(groups["cape_l"] as _Chain).partner = groups["cape_r"]
		(groups["cape_r"] as _Chain).partner = groups["cape_l"]
	_build_solids()
	for c: _Chain in _chains:
		_build_probes(c)


## Lets cloth lie on something outside the body. `points`: its corners in a space of its own; place_support() moves it.
func add_support(points: PackedVector3Array) -> int:
	var s: _Solid = _solid_of(points)
	s.beneath = true
	_solids.append(s)
	for probe: _Probe in _probes:
		probe.room.append(probe.chain.radius * 0.6)
		probe.clear.append(0)
	return _solids.size() - 1


func place_support(index: int, at: Transform3D) -> void:
	_solids[index].place = at


func _build_solids() -> void:
	for part: String in ["hips", "chest", "head", "thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r", "farm_l", "farm_r", "hand_l", "hand_r", "shield"]:
		if not _id.has(part) or not _hulls.has(_id[part]):
			continue
		var s: _Solid = _solid_of(_hulls[_id[part]])
		s.bone = _id[part]
		s.is_arm = part.begins_with("farm") or part.begins_with("hand") or part == "shield"
		_solids.append(s)


func _solid_of(points: PackedVector3Array) -> _Solid:
	var s: _Solid = _Solid.new()
	s.reach.resize(_directions.size())
	s.reach.fill(-INF)
	s.box = AABB(points[0], Vector3.ZERO)
	for q: Vector3 in points:
		s.middle += q / float(points.size())
		s.box = s.box.expand(q)
	for q: Vector3 in points:
		s.radius = maxf(s.radius, q.distance_to(s.middle))
		for d: int in range(_directions.size()):
			s.reach[d] = maxf(s.reach[d], q.dot(_directions[d]))
	s.box = s.box.grow(CLOTH_ROOM)
	return s


## Spreads probes over the cloth, dense enough that no leg fits between them.
func _build_probes(c: _Chain) -> void:
	var middle: Vector3 = Vector3.ZERO
	for b: int in c.bones:
		middle += _rest[b].origin / float(c.bones.size())
	if c.partner != null:
		middle.x = 0.0
	c.outside = ((middle - _rest[_id["hips"]].origin) * Vector3(1, 0, 1)).normalized()
	c.near.resize(c.points.size())
	if c.partner != null and _chains.find(c.partner) < _chains.find(c):
		return  # the first edge looks after the whole cape
	for row: int in range(1, c.points.size()):
		c.half_width = maxf(c.half_width, _cloth_width.get(c.bones[row], 0.0))
		for down: float in [0.5, 1.0]:
			var half: float = lerpf(_cloth_width.get(c.bones[row - 1], 0.0), _cloth_width.get(c.bones[row], 0.0), down)
			for k: int in range(7 if c.partner != null else (3 if half > 0.03 else 1)):
				var probe: _Probe = _Probe.new()
				probe.chain = c
				probe.row = row
				probe.down = down
				if c.partner != null:
					probe.across = float(k) / 6.0
				elif half > 0.03:
					probe.aside = (float(k) - 1.0) * half
				var at: Vector3 = _probe_position(probe)
				# Folds are deeper towards the hem.
				var room: float = c.radius * lerpf(0.4, 1.0, (float(row - 1) + down) / float(c.points.size() - 1))
				for s: _Solid in _solids:
					probe.room.append(minf(room, _distance(s, _rest[s.bone].affine_inverse() * at)))
					probe.clear.append(0)
				_probes.append(probe)


func _probe_position(probe: _Probe) -> Vector3:
	var c: _Chain = probe.chain
	var at: Vector3 = c.points[probe.row - 1].lerp(c.points[probe.row], probe.down)
	if c.partner != null:
		return at.lerp(c.partner.points[probe.row - 1].lerp(c.partner.points[probe.row], probe.down), probe.across)
	if probe.aside != 0.0:
		at += _xf[c.anchor].basis.x.normalized() * probe.aside
	return at


## Distance of a point (in the bone's own space) from the surface, negative inside.
func _distance(s: _Solid, q: Vector3) -> float:
	var far: float = -INF
	for d: int in range(_directions.size()):
		far = maxf(far, q.dot(_directions[d]) - s.reach[d])
	return far


## How far a point is from the surface of a solid part, negative inside; INF for parts that are not solid.
func distance_to(part: String, at: Vector3) -> float:
	for s: _Solid in _solids:
		if s.bone == _id.get(part, -1):
			return _distance(s, _xf[s.bone].affine_inverse() * at)
	return INF


func _swing_cloth(dt: float) -> void:
	for c: _Chain in _chains:
		_swing_chain(c, dt)
	for c: _Chain in _chains:
		_hold_together(c)


## Moves all cloth out of the body and off the ground. Once per frame is enough, because the body moves only once.
func _keep_cloth_out() -> void:
	for s: _Solid in _solids:
		if not s.beneath:
			s.place = _xf[s.bone]
		s.at = s.place * s.middle
		s.inverse = s.place.affine_inverse()
	for s: _Solid in _solids:
		s.pressed = s.is_arm and minf(distance_to("chest", s.at), distance_to("hips", s.at)) < s.radius
	var body: Basis = _xf[_id["hips"]].basis
	_chest = _id["chest"]
	var core: float = _xf[_chest].origin.x
	for c: _Chain in _chains:
		c.aim = body.z.normalized() * c.outside.z + body.x.normalized() * c.outside.x
		for row: int in range(1, c.points.size()):
			# Only what is near this strip of the cloth has to be looked at more closely.
			var bounds: AABB = AABB(c.points[row - 1], Vector3.ZERO).expand(c.points[row])
			if c.partner != null:
				bounds = bounds.expand(c.partner.points[row - 1]).expand(c.partner.points[row])
			else:
				bounds = bounds.grow(c.half_width)
			var near: PackedInt32Array = PackedInt32Array()
			for k: int in range(_solids.size()):
				var s: _Solid = _solids[k]
				var closest: Vector3 = s.at.clamp(bounds.position, bounds.end)
				if s.is_arm and not s.pressed:
					closest.x = s.at.x
				var enough: float = s.radius + CLOTH_ROOM + NEAR
				if closest.distance_squared_to(s.at) >= enough * enough:
					continue
				if s.is_arm and not s.pressed:
					# See _keep_out(): an arm in front of the body, or on the far side of the cloth, does nothing.
					var side: float = s.at.x - core
					var outermost: float = bounds.end.x - s.at.x if side > 0.0 else s.at.x - bounds.position.x
					if absf(side) < 0.06 or outermost < -enough:
						continue
				near.append(k)
			c.near[row] = near
	_hard_push = false
	for probe: _Probe in _probes:
		probe.touched = _keep_out(probe)
	for c: _Chain in _chains:
		_hold_together(c)
	# After a hard push, as in a whirl, spots beside the one that was pushed may have been drawn into the body, and
	# the twisted cloth bulges between its bones.
	var all: bool = _hard_push
	_spare = SPARE if all else 0.0
	for _pass: int in range(3):
		for probe: _Probe in _probes:
			if probe.touched or all and probe.chain.is_cape:
				probe.touched = _keep_out(probe)
	_spare = 0.0
	for c: _Chain in _chains:
		for i: int in range(1, c.points.size()):
			_shift(c, i, Vector3.UP * maxf(0.0, 0.012 - c.points[i].y))


## Moves the free points on: they keep their speed, fall back to where they hang and never swing out too far.
func _swing_chain(c: _Chain, dt: float) -> void:
	var anchor: Transform3D = _xf[c.anchor] * _rest[c.anchor].affine_inverse()
	var n: int = c.points.size()
	var damp: float = exp(-c.drag * dt)
	var follow: Transform3D = anchor * c.before.affine_inverse()
	for i: int in range(1, n):
		_shift(c, i, (follow * c.points[i] - c.points[i]) * lerpf(1.0, c.carry, float(i) / float(n - 1)))
	c.before = anchor
	c.points[0] = anchor * _rest[c.bones[0]].origin
	# Cloth remembers how it hangs, not how it was tilted: only the heading of the body turns its shape.
	var ahead: Vector3 = anchor.basis.z * Vector3(1, 0, 1)
	if absf(anchor.basis.y.y) < 0.35 or ahead.length_squared() < 0.02:
		ahead = Vector3.BACK
	var upright: Basis = Basis(_arc(Vector3.BACK, ahead.normalized()))
	# On a body that lies down cloth is spread along it instead of hanging from the shoulders or the belt.
	var lying: float = _lying(anchor)
	var tilt: float = lerpf(c.tilt, 1.0, lying)
	if tilt > 0.0:
		upright = Basis(upright.get_rotation_quaternion().slerp(anchor.basis.orthonormalized().get_rotation_quaternion(), tilt))
	for i: int in range(1, n):
		var here: Vector3 = c.points[i]
		var vel: Vector3 = (here - c.last[i]) * damp
		var hang: Vector3 = upright * (_rest[c.bones[i]].origin - _rest[c.bones[0]].origin)
		# The free end answers a little later, which makes the cloth roll instead of turning like a board.
		var hold: float = c.stiffness * lerpf(1.25, 0.8, float(i) / float(n - 1))
		var pull: Vector3 = (c.points[0] + hang - here) * hold + (Vector3.DOWN * c.weight + UPDRAFT * updraft) * float(i) / float(n)
		if c.is_cape and wing_wind != 0.0:
			pull.z -= wing_wind * float(i) / float(n)
			# The launched body outruns the hem. Keep it trailing below the back.
			if wing_wind < 0.0:
				var trail: Vector3 = Vector3(0, -0.42, 1).normalized() * hang.length()
				pull += (c.points[0] + trail - here) * minf(-wing_wind, 240.0) * lying
		c.last[i] = here
		c.points[i] = here + vel.limit_length(0.04) + pull * dt * dt
		var out: Vector3 = c.points[i] - c.points[0]
		var angle: float = hang.angle_to(out)
		# The hem stays lower than the part above it, so the cloth sags in an arch even at its highest.
		var most: float = lerpf(c.swing * lerpf(1.15, 0.85, float(i) / float(n - 1)), PI, lying)
		if angle > most:
			_shift(c, i, Basis(hang.cross(out).normalized(), most - angle) * out - out)


## 1 for a body that lies on the ground, 0 for one that stands or crouches.
func _lying(anchor: Transform3D) -> float:
	return smoothstep(0.65, 0.25, anchor.basis.y.normalized().y)


## Moves a point without giving it speed, so that nothing the body does can fling the cloth up.
func _shift(c: _Chain, i: int, by: Vector3) -> void:
	c.points[i] += by
	c.last[i] += by


## Cloth neither stretches nor folds up into a strip.
func _hold_together(c: _Chain) -> void:
	for i: int in range(1, c.points.size()):
		var d: Vector3 = c.points[i] - c.points[i - 1]
		_shift(c, i, d * (c.lengths[i - 1] / maxf(d.length(), 0.0001) - 1.0))
	if c.partner != null:
		var anchor: Transform3D = _xf[c.anchor] * _rest[c.anchor].affine_inverse()
		var n: int = c.points.size()
		for i: int in range(1, n):
			var o: _Chain = c.partner
			var want: float = _rest[c.bones[i]].origin.distance_to(_rest[o.bones[i]].origin)
			var d: Vector3 = c.points[i] - o.points[i]
			var l: float = maxf(d.length(), 0.0001)
			_shift(c, i, d / l * (want - l) * 0.5)
			_shift(o, i, d / l * (l - want) * 0.5)
			_shift(c, i, _keep_behind(c.points[i], float(i) / float(n - 1), anchor, _lying(anchor)) - c.points[i])


## Pushes a spot of the cloth out of the body and moves the points around it along.
func _keep_out(probe: _Probe) -> bool:
	var c: _Chain = probe.chain
	var at: Vector3 = _probe_position(probe)
	var push: Vector3 = Vector3.ZERO
	for k: int in c.near[probe.row]:
		var s: _Solid = _solids[k]
		var aim: Vector3 = c.aim
		if s.beneath:
			if probe.across < 0.01 or probe.across > 0.99:
				var aside: Vector3 = _slide_off(s, at, probe.room[k])
				at += aside
				push += aside
			continue
		# A lock of hair is thin: it stays on the body's side of an arm even if that arm lies against the body.
		var beside: bool = s.is_arm and (not s.pressed or c.anchor == _id["head"])
		if beside:
			var core: float = _xf[_chest].origin.x
			# Cloth beside an arm belongs on the side of the body, however far out it is.
			var side: float = s.at.x - core
			if absf(side) < 0.06 or (at.x - s.at.x) * signf(side) < -s.radius - CLOTH_ROOM:
				continue
			if absf(at.y - s.at.y) > s.radius + CLOTH_ROOM or absf(at.z - s.at.z) > s.radius + CLOTH_ROOM:
				continue
			aim = Vector3(-signf(side), 0.0, 0.0)
		elif at.distance_squared_to(s.at) > (s.radius + CLOTH_ROOM) * (s.radius + CLOTH_ROOM):
			continue
		var q: Vector3 = s.inverse * at
		if not beside and not s.box.has_point(q):
			continue
		var room: float = probe.room[k]
		if c.is_cape:
			# On a larger figure the folds at the hem are deeper by the same proportion.
			var hem: float = CAPE_ROOM + c.radius * maxf(0.0, size - 1.0)
			if s.bone == _id["foot_r"] or s.bone == _id["foot_l"]:
				hem += 0.01
			room += maxf(_spare, hem)
		var last: int = probe.clear[k]
		var still_clear: bool = room - q.dot(_directions[last]) + s.reach[last] < 0.0015
		if still_clear and not beside:
			continue
		aim = aim * _xf[s.bone].basis
		if still_clear and _directions[last].dot(aim) >= -0.3:
			continue
		var least: float = INF
		var way: Vector3 = Vector3.ZERO
		var out_at: int = 0
		for d: int in range(_directions.size()):
			var dir: Vector3 = _directions[d]
			var facing: float = dir.dot(aim)
			if beside and facing < -0.3:
				continue
			var gap: float = room - q.dot(dir) + s.reach[d]
			if gap < 0.0015:
				probe.clear[k] = d
				least = INF
				break
			if facing > 0.25 and gap < least:
				least = gap
				way = dir
				out_at = d
		if least != INF:
			way = _xf[s.bone].basis * way * (minf(least, 0.03) if s.is_arm else least)
			at += way
			push += way
			probe.clear[k] = out_at
	if push == Vector3.ZERO:
		return false
	_hard_push = _hard_push or c.is_cape and push.length_squared() > HARD_PUSH * HARD_PUSH
	var up: float = 1.0 - probe.down if probe.row > 1 else 0.0
	var low: float = probe.down
	var near: float = 1.0 - probe.across
	var total: float = (up * up + low * low) * (near * near + probe.across * probe.across)
	push /= maxf(total, 0.2)
	if up > 0.0:
		_shift(c, probe.row - 1, push * up * near)
	_shift(c, probe.row, push * low * near)
	if c.partner != null and probe.across > 0.0:
		if up > 0.0:
			_shift(c.partner, probe.row - 1, push * up * probe.across)
		_shift(c.partner, probe.row, push * low * probe.across)
	return true


## The way level to the side out of something under the fighter, however deep the spot is inside.
func _slide_off(s: _Solid, at: Vector3, room: float) -> Vector3:
	var q: Vector3 = s.inverse * at
	var side: float = signf(q.x - s.middle.x)
	var least: float = INF
	for d: int in range(_directions.size()):
		var gap: float = room - q.dot(_directions[d]) + s.reach[d]
		if gap <= 0.0:
			return Vector3.ZERO
		if _directions[d].x * side > 0.3:
			least = minf(least, gap / (_directions[d].x * side))
	return s.place.basis.x * side * minf(least, 0.08)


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
	for i: int in range(60):
		_swing_cloth(SUBSTEP)
		if i % 2 == 1:
			_keep_cloth_out()
	apply(p, 0.0)
