class_name DuelCritWake
extends Node3D
## A travelling gust. Each piece starts when the same front that pushes the grass reaches it.
const COUNT: int = 48
const CLOUDS: int = 36
const SPEED: float = 6.2
var _loose: MultiMesh
var _powder: MultiMesh
var _faults: MultiMesh
var _size: Vector3
var _plants: Array[ShaderMaterial] = []
var _break: float = -1.0
var _age: float = 0.0
var _land: String
var _sides: Array[String] = []


func _batch(shape: Mesh, count: int, haze: ShaderMaterial = null) -> MultiMesh:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = count
	batch.visible_instance_count = 0
	node.multimesh = batch
	node.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 4, 8))
	if haze == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.94
		node.material_override = mat
	else:
		node.material_override = haze
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return batch


func prepare(stage: DuelStage) -> void:
	for ground: Dictionary in stage._grounds:
		match ground["path"]:
			"water": _sides.append("water")
			"flags": _sides.append("paving")
			"snow", "ice": _sides.append("snow")
			"sand": _sides.append("desert")
			_: _sides.append(stage._distance)
	_loose = _batch(_flake(), COUNT)
	_faults = _batch(BoxMesh.new(), 35)
	if "water" in _sides or "snow" in _sides or "desert" in _sides:
		var mist: Shader = Shader.new()
		mist.code = DuelFx.DUST_SHADER
		var haze: ShaderMaterial = ShaderMaterial.new()
		haze.shader = mist
		var ball: SphereMesh = SphereMesh.new()
		ball.radial_segments = 12
		ball.rings = 7
		ball.radius = 1.0
		ball.height = 2.0
		_powder = _batch(ball, CLOUDS, haze)
	for mat: ShaderMaterial in stage._materials.values():
		_plants.append(mat)


func start(at: Vector3, heavy: bool) -> void:
	position = at * Vector3(1, 0, 1)
	_break = -1.0
	_age = 0.0
	_land = _sides[0 if at.x < 0.0 else 1]
	var dark: Color = Color("819c29")
	var pale: Color = Color("f4ce52")
	_size = Vector3(0.042, 0.008, 0.020)
	match _land:
		"snow", "water":
			dark = Color("abc8f9")
			pale = Color.WHITE
			_size = Vector3(0.009, 0.005, 0.008) if _land == "snow" else Vector3(0.009, 0.023, 0.009)
		"desert":
			dark = Color("ae6334")
			pale = Color("ffe8b3")
			_size = Vector3(0.007, 0.004, 0.006)
		"mountain", "castle", "paving":
			dark = Color("655960")
			pale = Color("e8c091")
			_size = Vector3(0.024, 0.009, 0.017)
		"burned":
			dark = Color("302636")
			pale = Color("f29c55")
			_size = Vector3(0.028, 0.007, 0.011)
	if heavy and _land == "paving":
		fracture(position, Color("907c72"))
	for i: int in range(COUNT):
		_loose.set_instance_color(i, dark.lerp(pale, fmod(i * 0.317, 1.0)))


## A broken seam with a sunken face and an irregular raised lip, rooted under the blade.
func fracture(at: Vector3, color: Color) -> void:
	if _land in ["water", "desert", "snow"]:
		return
	_break = _age
	for j: int in range(3):
		var start: Vector3 = (at - position) * Vector3(1, 0, 1)
		for i: int in range(5):
			var branch: Basis = Basis(Vector3.UP, [0.0, PI, PI * 0.5][j] + 0.19 * sin(i * 4.4 + j))
			var step: Vector3 = branch.x * (0.15 + 0.06 * cos(i * 1.7 + j))
			for lip: int in range(2):
				var n: int = 6 * i + j * 2 + lip
				var scale: Vector3 = Vector3(step.length(), 0.01 + 0.012 * lip, (0.058 - 0.009 * i) * (1.0 - 0.31 * lip))
				var point: Vector3 = start + step * 0.5 + branch.z * scale.z * lip
				_faults.set_instance_transform(n, Transform3D((branch * Basis(Vector3.RIGHT, 0.42 * lip)).scaled_local(scale), point))
				_faults.set_instance_color(n, color.darkened(0.61 if lip == 0 else 0.19))
			start += step


static func push(age: float, distance: float) -> float:
	# The hem follows the passing front. Keep the peak pull within the rig's usual lift.
	var t: float = age - distance / SPEED - 0.075
	return smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.085, 0.28, t))


func move(age: float) -> void:
	_age = age
	var seen: int = 0
	if _powder != null:
		_drift(age)
	var flecks: int = COUNT if _land in ["snow", "water", "desert"] else (36 if _land in ["green", "burned"] else 22)
	for i: int in range(flecks):
		var radius: float = 0.12 + 1.72 * fmod(i * 0.419, 1.0)
		var t: float = age - radius / SPEED
		var life: float = 0.38 + 0.24 * fmod(i * 0.237, 1.0)
		if t <= 0.0 or t >= life:
			continue
		var u: float = t / life
		if _land == "desert":
			u *= 1.4
		if u >= 1.0:
			continue
		var out: Vector3 = Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var at: Vector3 = out * (radius + t * (2.1 - u)) + Vector3.UP * (u * (1.0 - u) * life * life * 5.6)
		var turn: Basis = Basis(Vector3.UP, i + t * 5) * Basis(Vector3.RIGHT, i + t * 14)
		match _land:
			"desert":
				at.y *= 0.14
			"snow", "green", "burned":
				at.y *= 1.61 + 0.52 * sin(i * 1.6)
				at += Vector3.RIGHT * sin(i + u * 6.0) * u * 0.22
				turn *= Basis(Vector3.FORWARD, 2.5 * sin(i + t * 11))
			"water":
				turn = Basis(Vector3.UP.cross(out), atan2(1.7, life * 5.6 * (1.0 - 2.0 * u)))
			_:
				at.y *= 0.67
		_loose.set_instance_transform(seen, Transform3D(turn.scaled_local(_size * (1.15 + 0.55 * sin(i * 4.0) + maxf(at.z, 0.0) * 0.24) * (1.0 - smoothstep(0.72, 1.0, u))), at))
		seen += 1
	_loose.visible_instance_count = seen
	_faults.visible_instance_count = int(30 * smoothstep(0.0, 0.075, age - _break)) if _break >= 0.0 and age < 1.0 else 0
	for mat: ShaderMaterial in _plants:
		mat.set_shader_parameter("front", Vector3(position.x, position.z, age if age < 1.0 else -1.0))


## Soft, lit volumes trail the grains. Snow hangs and drifts sideways, sand skims the floor.
func _drift(age: float) -> void:
	var seen: int = 0
	var snow: bool = _land == "snow"
	var sand: bool = _land == "desert"
	if not (snow or sand or _land == "water") or age >= 1.0:
		_powder.visible_instance_count = 0
		return
	var color: Color = Color("ffe3a6") if sand else Color("e5f4ff")
	for i: int in range(CLOUDS):
		var radius: float = 0.16 + 1.22 * fmod(i * 0.741, 1.0)
		var t: float = age - radius / SPEED - 0.038
		var u: float = t / ((0.55 if snow else 0.29) + 0.17 * fmod(i * 0.431, 1.0))
		if u <= 0.0 or u >= 1.0:
			continue
		var turn: Basis = Basis(Vector3.UP, i * 2.4)
		var at: Vector3 = turn.x * (radius + t * (2.6 - 1.5 * u if sand else 1.55 - u))
		var size: float = (0.15 + 0.055 * sin(i * 1.8)) * (0.50 + 1.45 * sqrt(u))
		var shape: Vector3 = Vector3(1.25, 0.8, 0.95)
		if snow:
			at.y = size * (0.34 + u * (1.37 + sin(i) * 0.45))
			at.x += 0.36 * u * u
		elif sand:
			shape = Vector3(2.4, 0.29, 1.05)
			at.y = size * 0.14
		else:
			shape = Vector3(0.85, 0.62, 0.75)
			at.y = size * 0.45
		color.a = 0.54 * smoothstep(0.0, 0.19, u) * (1.0 - smoothstep(0.2, 1.0, u))
		_powder.set_instance_color(seen, color)
		_powder.set_instance_transform(seen, Transform3D(turn.scaled_local(shape * size), at))
		seen += 1
	_powder.visible_instance_count = seen


## A folded leaf or a chip, with a broad lit face and a shaded reverse.
static func _flake() -> Mesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge: Array[Vector3] = [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
	for i: int in range(4):
		for sign_y: float in [1.0, -1.0]:
			var tri: Array[Vector3] = [Vector3.UP * sign_y, edge[i], edge[(i + 1) % 4]]
			if sign_y < 0.0:
				tri.reverse()
			for v: Vector3 in tri:
				tool.set_color(Color.WHITE)
				tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()
