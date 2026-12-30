class_name DuelMagicVolume
extends RefCounted
## Round forms for the duel. Instances last one picture. The caller supplies the
## clock, so a held blow keeps its exact silhouette, down to the last wisp.

enum { HEART, BODY, SKIN, TAIL, CLOUD, DUST }
enum { FIRE, AIR, STONE, CHIP }

var batches: Array[MultiMesh] = []
var _materials: Array[ShaderMaterial] = []
var _used: PackedInt32Array = [0, 0, 0, 0]
var _lamps: Array[OmniLight3D] = []
var _lit: int = 0
var _trail: Array[Dictionary] = []


func setup(owner: DuelMagicSprites) -> void:
	# Jets take turns with these lamps. Keep them off the painted ground.
	for i: int in range(6):
		var lamp_node: OmniLight3D = OmniLight3D.new()
		lamp_node.light_color = owner.tint
		lamp_node.light_cull_mask = DuelStage.FIGURE_LAYER
		lamp_node.omni_range = 0.72
		lamp_node.visible = false
		owner.add_child(lamp_node)
		_lamps.append(lamp_node)
	var flame: Shader = preload("duel_magic_flame.gdshader")
	var basalt: Shader = preload("duel_magic_basalt.gdshader")
	_batch(owner, flame, 16, 10, 46, 1)
	_batch(owner, flame, 16, 9, 48, -1)
	_batch(owner, basalt, 40, 26, 1, 0)
	_batch(owner, basalt, 9, 5, 40, 0)


func _batch(owner: DuelMagicSprites, shader: Shader, sides: int, rings: int, count: int, order: int) -> void:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = sides
	mesh.rings = rings
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = order
	_materials.append(mat)
	batches.append(owner._many(mesh, mat, count))


func begin(clock: float, source: Vector3) -> void:
	_used.fill(0)
	_lit = 0
	for mat: ShaderMaterial in _materials:
		mat.set_shader_parameter("seconds", clock)
		mat.set_shader_parameter("source", source)


func finish() -> void:
	for i: int in range(batches.size()):
		batches[i].visible_instance_count = _used[i]
	for i: int in range(_lit, _lamps.size()):
		_lamps[i].visible = false


func _put(batch: int, at: Vector3, axes: Basis, data: Color) -> void:
	var n: int = _used[batch]
	var mm: MultiMesh = batches[batch]
	if n >= mm.instance_count:
		return
	mm.set_instance_transform(n, Transform3D(axes, at))
	mm.set_instance_custom_data(n, data)
	_used[batch] += 1


## Turn the local pole along the wake. The root of a tongue starts at the equator.
static func frame(pole: Vector3, spin: float) -> Basis:
	var x: Vector3 = pole.cross(Vector3.BACK if absf(pole.z) < 0.95 else Vector3.UP).normalized()
	return Basis(x, pole, x.cross(pole)).rotated(pole, spin)


func burn(at: Vector3, radius: float, spin: float, heat: float = 1.0, pole: Vector3 = Vector3.UP, skin_only: bool = false, crust: float = 1.0) -> void:
	if radius < 0.002:
		return
	for layer: int in range(SKIN if skin_only else HEART, SKIN + 1):
		var r: float = radius * (0.68 + layer * 0.20)
		if layer == SKIN:
			if crust <= 0.0:
				continue
			r *= crust
		var axes: Basis = frame(pole, spin * (1.0 + layer * 0.27)).rotated(Vector3.BACK, spin)
		_put(FIRE, at, axes.scaled(Vector3.ONE * r), Color(layer, spin * 0.12, heat, 0.0))


## A pressure front shares the fire layers but deforms in stage space.
## Its outer layer cools in patches while the inside is still burning.
func billow(at: Vector3, radii: Vector3, spin: float, heat: float, rough: float) -> void:
	if radii[radii.min_axis_index()] < 0.002 or heat < 0.01:
		return
	for layer: int in range(3):
		var axes: Basis = Basis(Vector3(0.48, 0.36, 0.8), spin * (1.0 + 0.14 * layer))
		_put(FIRE, at, axes.scaled(radii * (0.66 + layer * 0.21)), Color(layer, spin * 0.22, heat, rough))


func streamer(at: Vector3, pole: Vector3, length: float, width: float, orbit: float, angle: float, heat: float) -> void:
	if minf(width, length) < 0.003:
		return
	var axes: Basis = frame(pole, angle) * Basis.from_scale(Vector3(width, length, width))
	_put(FIRE, at, axes, Color(-1.0, angle, heat, orbit / width))


func tongue(at: Vector3, pole: Vector3, length: float, width: float, orbit: float, angle: float, heat: float = 1.0) -> void:
	if minf(width, length) < 0.003:
		return
	var axes: Basis = frame(pole, angle) * Basis.from_scale(Vector3(width, length, width))
	_put(FIRE, at, axes, Color(TAIL, angle, heat, orbit / width))


func smoke(at: Vector3, radius: float, spin: float, opacity: float, heat: float, dust: bool = false) -> void:
	if radius < 0.003 or opacity < 0.01:
		return
	var axes: Basis = Basis(Vector3(0.6, 0.0, 0.8), spin) * Basis.from_scale(Vector3(1.16, 0.91, 1.0) * radius)
	_put(AIR, at, axes, Color(DUST if dust else CLOUD, spin, heat, opacity))


func rock(at: Vector3, size: Vector3, spin: float, heat: float, front: Vector3 = Vector3.ZERO, large: bool = false) -> void:
	if size.length() < 0.004:
		return
	var axes: Basis = Basis(Vector3(0.36, 0.48, 0.8), spin) * Basis.from_scale(size)
	_put(STONE if large else CHIP, at, axes, Color(front.x, front.y, front.z, heat))


func trail(at: Vector3, radius: float, offset: Vector3, spin: float) -> void:
	_trail.append({"at": at, "radius": radius, "offset": offset, "spin": spin, "age": 0.0})


func drift(delta: float) -> void:
	for i: int in range(_trail.size() - 1, -1, -1):
		var b: Dictionary = _trail[i]
		var u: float = b["age"] + delta / 0.35
		if u >= 1.0:
			_trail.remove_at(i)
			continue
		b["age"] = u
		var at: Vector3 = b["at"] + (b["offset"] + Vector3.UP * (0.29 + 0.21 * sin(b["spin"]))) * u
		smoke(at, float(b["radius"]) * (1.05 + u * 0.86), b["spin"] + u * 1.6, 0.45 * (1.0 - u * u), 1.0 - smoothstep(0.09, 0.63, u))


func lamp(at: Vector3, power: float) -> void:
	if power < 0.01 or _lit >= 6:
		return
	var lamp_node: OmniLight3D = _lamps[_lit]
	lamp_node.position = at + Vector3.UP * 0.21
	lamp_node.light_energy = power
	lamp_node.visible = true
	_lit += 1


func clear() -> void:
	_trail.clear()
	_used.fill(0)
	_lit = 0
	finish()
