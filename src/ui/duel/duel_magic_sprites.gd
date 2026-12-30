class_name DuelMagicSprites
extends Node3D
## What magic is drawn with: flat sprites that turn to the camera, soft glows, and small solid pieces lit like the
## figures. A piece either lives by itself for a moment (puff) or is put somewhere for one picture only (paint).
##
## All sprites are one mesh with one material; every one has its own shape. Colours come from the spell.

enum Shape { STAR = 3, RING = 5, SPARK = 8, SCORCH = 18, CRACK, RIME, DUST, HALO = 40, FROST }

const MAX_SPRITES: int = 260
const MAX_PLUMES: int = 12
const MAX_GLOWS: int = 13
const MAX_SOLIDS: int = 48
const TONES: Array[String] = ["core", "main", "deep", "smoke"]

## INSTANCE_CUSTOM: how old it is (0 to 1), seed, how far its pattern has moved, shape. COLOR.a: strength.
## The second column of an instance is its length and direction, the first one its width.
const SPRITE_SHADER: Shader = preload("duel_magic_sprite.gdshader")
const GLOW_SHADER: Shader = preload("duel_magic_glow.gdshader")
## A circle of signs on the ground: two rings, a star between them, and marks that run round.
const CIRCLE_SHADER: Shader = preload("duel_magic_circle.gdshader")

var _pearl_halo: bool = false
var tint: Color = Color.WHITE
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var clock: float = 0.0

var _puffs: Array[Dictionary] = []
var _shown: Array[Dictionary] = []
var _solids: Array[Dictionary] = []
var _glows: Array[Dictionary] = []
var _sprite_mm: MultiMesh = null
var _plume_mm: MultiMesh = null
var _plumes: int = 0
var _glow_mm: MultiMesh = null
var _solid_mm: MultiMesh = null
var _circle: MeshInstance3D = null
var _ward: MeshInstance3D = null


func setup(spell: Dictionary) -> void:
	rng.seed = 17
	tint = spell["light"]
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_glow_mm = _many(quad, _material(GLOW_SHADER, spell, 0), MAX_GLOWS)
	var ink: ShaderMaterial = _material(SPRITE_SHADER, spell, -2 if spell.get("kiln", false) else 2)
	_sprite_mm = _many(quad, ink, MAX_SPRITES)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	_circle = _single(plane, _material(CIRCLE_SHADER, spell, 1))
	_ward = _single(_glass, _material(preload("duel_magic_glass.gdshader"), spell, 3))


static func _material(shader: Shader, spell: Dictionary, order: int) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = order
	for tone: String in TONES:
		mat.set_shader_parameter(tone, spell[tone])
	return mat


func _many(mesh: Mesh, mat: Material, count: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 8, 12))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = 1 | DuelStage.FIGURE_LAYER
	add_child(node)
	return mm


func _single(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


static var _glass: Mesh = _dome()


## Front and back of the glass meet at a bevel. Keep the existing ward transform,
## colors and hit clock so all defenders raise it at the same point.
static func _dome() -> Mesh:
	var mesh: SurfaceTool = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 48
	const STEPS: int = 10
	for row: int in range(2 * STEPS + 2):
		var inside: bool = row > STEPS
		var radius: float = float(2 * STEPS + 1 - row if inside else row) / STEPS
		for i: int in range(SIDES):
			var a: float = TAU * i / SIDES
			var p: Vector2 = Vector2(cos(a), sin(a)) * radius
			var z: float = -0.46 * radius * radius - (0.076 if inside else 0.0)
			mesh.set_normal(Vector3(p.x, p.y, 1.09).normalized() * (-1.0 if inside else 1.0))
			mesh.set_uv(p)
			mesh.set_uv2(Vector2(float(inside), radius))
			mesh.add_vertex(Vector3(p.x, p.y, z))
			if row > 0:
				var k: int = row * SIDES + i
				var next: int = row * SIDES + (i + 1) % SIDES
				for index: int in [k - SIDES, next, k, k - SIDES, next - SIDES, next]:
					mesh.add_index(index)
	return mesh.commit()


func anywhere() -> Vector3:
	return Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).limit_length(1.0)


## A piece that lives for `life` seconds. `more`: rise (metres per second squared), drag, grow (share of its size),
## long (times its width along its way), up (points there and not along its way), strength.
func puff(shape: int, at: Vector3, speed: Vector3, size: float, life: float, more: Dictionary = {}) -> void:
	if _puffs.size() >= MAX_SPRITES - 60:
		return
	_puffs.append({"shape": shape, "at": at, "speed": speed, "size": size, "life": life, "age": 0.0, "seed": rng.randf(), "more": more})
	# Keep the same seeded stream as the painted studies, which drew four more lots per spark.
	for i: int in range(4):
		rng.randf()


## A piece for this picture only.
func paint(shape: int, at: Vector3, along: Vector3, wide: float, age: float = 0.0, seed: float = 0.0, strength: float = 1.0) -> void:
	_shown.append({"shape": shape, "at": at, "along": along, "wide": wide, "age": age, "seed": seed, "strength": strength})


## A solid piece for this picture only.
func solid(at: Transform3D, color: Color) -> void:
	_solids.append({"at": at, "color": color})


func glow(at: Vector3, size: float, strength: float) -> void:
	if _pearl_halo:
		paint(Shape.HALO, at, Vector3.UP * size, size, 0.0, 0.0, strength)
	else:
		_glows.append({"at": at, "size": size, "strength": strength})


func circle(at: Vector3, wide: float, strength: float) -> void:
	_circle.visible = strength > 0.01
	_circle.position = Vector3(at.x, 0.014, at.z)
	_circle.scale = Vector3(wide, 1.0, wide)
	var mat: ShaderMaterial = _circle.material_override
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("turn", clock * 1.3)


## `hit`: how far the wave has run over it since it was struck, 0 before.
func ward(at: Vector3, facing: Vector3, wide: float, strength: float, hit: float) -> void:
	_ward.visible = strength > 0.01
	var normal: Vector3 = (facing + Vector3.BACK * 0.48).normalized()
	_ward.transform = Transform3D(Basis(Vector3.UP.cross(normal).normalized(), Vector3.UP, normal).scaled(Vector3.ONE * wide), at)
	var mat: ShaderMaterial = _ward.material_override
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("hit", hit)


## Moves everything that lives by itself, draws it with what was shown for this picture, and forgets that.
func draw(delta: float) -> void:
	clock += delta
	var n: int = 0
	for i: int in range(_puffs.size() - 1, -1, -1):
		var p: Dictionary = _puffs[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_puffs.remove_at(i)
	for p: Dictionary in _puffs:
		var shape: int = p["shape"]
		var more: Dictionary = p["more"]
		var speed: Vector3 = (p["speed"] as Vector3) * exp(-float(more.get("drag", 0.0)) * delta) + Vector3.UP * float(more.get("rise", 0.0)) * delta
		p["speed"] = speed
		var at: Vector3 = (p["at"] as Vector3) + speed * delta
		if at.y < 0.01 and speed.y < 0.0:
			at.y = 0.01
			p["speed"] = Vector3(speed.x * 0.5, -speed.y * 0.25, speed.z * 0.5)
		p["at"] = at
		var u: float = float(p["age"]) / float(p["life"])
		var size: float = float(p["size"]) * (1.0 + float(more.get("grow", 0.0)) * (1.0 - (1.0 - u) * (1.0 - u)))
		var way: Vector3 = more["up"] if more.has("up") else (speed.normalized() if speed.length_squared() > 0.0001 else Vector3.UP)
		n = _put(n, shape, at, way * size * float(more.get("long", 1.0)), size, u, p["seed"], float(more.get("strength", 1.0)))
	if _plume_mm != null:
		_plume_mm.visible_instance_count = _plumes
		_plumes = 0
	for s: Dictionary in _shown:
		if n >= MAX_SPRITES:
			break
		n = _put(n, s["shape"], s["at"], s["along"], s["wide"], s["age"], s["seed"], s["strength"])
	_sprite_mm.visible_instance_count = n
	var g: int = 0
	for l: Dictionary in _glows:
		if g < MAX_GLOWS:
			_glow_mm.set_instance_transform(g, Transform3D(Basis.from_scale(Vector3.ONE * maxf(float(l["size"]), 0.001)), l["at"]))
			_glow_mm.set_instance_custom_data(g, Color(float(l.has("ground")), 0, 0, 0))
			_glow_mm.set_instance_color(g, Color(tint, l["strength"]))
			g += 1
	_glow_mm.visible_instance_count = g
	var k: int = 0
	for s: Dictionary in _solids:
		if k < MAX_SOLIDS:
			_solid_mm.set_instance_transform(k, s["at"])
			_solid_mm.set_instance_color(k, s["color"])
			k += 1
	if _solid_mm != null:
		_solid_mm.visible_instance_count = k
	_shown.clear()
	_glows.clear()
	_solids.clear()


func _put(n: int, shape: int, at: Vector3, along: Vector3, wide: float, age: float, seed: float, strength: float) -> int:
	if n >= MAX_SPRITES:
		return n
	wide = maxf(wide, 0.0005)
	if along.length_squared() < 0.0000001:
		along = Vector3.UP * wide
	_sprite_mm.set_instance_transform(n, Transform3D(Basis(Vector3.RIGHT * wide, along, Vector3.BACK * wide), at))
	_sprite_mm.set_instance_custom_data(n, Color(age, seed, clock * 1.6, float(shape)))
	_sprite_mm.set_instance_color(n, Color(1.0, 1.0, 1.0, strength))
	return n + 1


## These quads lie flat. Keep them just above the team's ring.
func mark(shape: int, at: Vector3, radius: float, age: float, strength: float = 1.0) -> void:
	paint(shape, Vector3(at.x, 0.018, at.z), Vector3.BACK * radius, radius, age, 0.0, strength)
