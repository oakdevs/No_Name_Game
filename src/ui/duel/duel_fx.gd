class_name DuelFx
extends Node3D
## Effects of the duel, all in the 3D scene and all on the duel's own clock (they slow down in a hit-stop):
## the blade trail, sparks, dust and chips built from small solid shapes like the figures, and short lights.

const MAX_BITS: int = 160
const TRAIL_LIFE: float = 0.11

var _trail_mesh: ImmediateMesh = ImmediateMesh.new()
var _trail_mat: ShaderMaterial = null
var _trail: Array[Dictionary] = []
## How much faster than usual the trail fades.
var _trail_haste: float = 1.0
var _bits: Array[Dictionary] = []
var _spark_mm: MultiMesh = null
var _chunk_mm: MultiMesh = null
var _dust_mm: MultiMesh = null
var _lights: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

const TRAIL_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.75, 0.88, 1.0);
uniform float strength = 1.0;
void fragment() {
	float age = UV.x;
	float across = UV.y;
	float body = pow(across, 2.2) * smoothstep(1.0, 0.86, across) * 0.75;
	float rim = smoothstep(0.80, 0.93, across) * smoothstep(1.0, 0.95, across);
	float fade = pow(1.0 - age, 1.7) * smoothstep(0.0, 0.05, age + 0.03);
	ALBEDO = mix(vec3(1.0), tint, clamp(age * 1.8 + 0.25, 0.0, 1.0)) * (body * 0.8 + rim * 0.8) * fade * strength;
}
"

## Dust is a ball that thins out towards its outline, so overlapping puffs read as one soft cloud.
const DUST_SHADER: String = "
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_disabled;
void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * pow(facing, 2.2);
}
"


func _init() -> void:
	_rng.seed = 91
	var shader: Shader = Shader.new()
	shader.code = TRAIL_SHADER
	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = shader
	var trail: MeshInstance3D = MeshInstance3D.new()
	trail.mesh = _trail_mesh
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 6, 10))
	add_child(trail)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	_spark_mm = _make_multimesh(_octa(), glow, false)
	var solid: StandardMaterial3D = StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.roughness = 1.0
	_chunk_mm = _make_multimesh(_octa(), solid, false)
	var cloud: Shader = Shader.new()
	cloud.code = DUST_SHADER
	var haze: ShaderMaterial = ShaderMaterial.new()
	haze.shader = cloud
	var ball: SphereMesh = SphereMesh.new()
	ball.radial_segments = 14
	ball.rings = 8
	ball.radius = 1.0
	ball.height = 2.0
	_dust_mm = _make_multimesh(ball, haze, false)


func _make_multimesh(mesh: Mesh, mat: Material, shadows: bool) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX_BITS
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 8, 12))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


static func _octa() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var tri: Array[Vector3] = [Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)]
				if sx * sy * sz < 0.0:
					tri.reverse()
				for v: Vector3 in tri:
					st.set_normal(v)
					st.add_vertex(v)
	return st.commit()


func clear() -> void:
	_trail.clear()
	_bits.clear()
	for l: Dictionary in _lights:
		(l["node"] as OmniLight3D).hide()
		(l["node"] as Node).queue_free()
	_lights.clear()
	advance(0.0)


func start_trail(tint: Color, strength: float) -> void:
	_trail.clear()
	_trail_haste = 1.0
	_trail_mat.set_shader_parameter("tint", tint)
	_trail_mat.set_shader_parameter("strength", strength)


## The blade was stopped: its trail is gone two pictures later.
func cut_trail() -> void:
	_trail_haste = 8.0


func add_trail_sample(marks: PackedVector3Array, age: float) -> void:
	_trail.append({"base": marks[0], "tip": marks[1], "age": age})


func _bit(kind: int, pos: Vector3, vel: Vector3, size: float, life: float, color: Color, gravity: float, drag: float, grow: float = 0.0) -> void:
	if _bits.size() >= MAX_BITS:
		return
	_bits.append({
		"kind": kind, "pos": pos, "vel": vel, "size": size, "life": life, "age": 0.0, "color": color,
		"gravity": gravity, "drag": drag, "grow": grow, "spin": Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized(), "turn": _rng.randf_range(-9.0, 9.0),
	})


func _spread(dir: Vector3, amount: float) -> Vector3:
	return (dir + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * amount).normalized()


## Steel on steel: thin hot streaks that fly off along the blow.
func sparks(pos: Vector3, dir: Vector3, count: int, power: float, along_only: bool = false) -> void:
	for i: int in range(count):
		var heat: float = _rng.randf()
		_bit(0, pos, _spread(dir, 0.75) * _rng.randf_range(1.2, 4.2) * power, _rng.randf_range(0.006, 0.012) * (0.54 if along_only else 1.0), _rng.randf_range(0.14, 0.34),
			Color(1.0, 0.62 + 0.36 * heat, 0.22 + 0.6 * heat), 7.0, 2.2)
	if along_only: # Critical show: the fan follows the blade.
		return
	# The first instant is the brightest: a short star of long streaks.
	for i: int in range(5):
		var out: Vector3 = Vector3(cos(TAU * (float(i) + 0.3) / 5.0), sin(TAU * (float(i) + 0.3) / 5.0), 0.15)
		_bit(0, pos + out * 0.03, out * 3.0 * power, 0.013 * sqrt(power), 0.06, Color(1.0, 0.96, 0.82), 0.0, 9.0)


## Small solid chips in the colours of whatever was struck.
func chips(pos: Vector3, dir: Vector3, colors: Array[Color], count: int, power: float) -> void:
	for i: int in range(count):
		_bit(1, pos, (_spread(dir, 0.8) + Vector3.UP * 0.5) * _rng.randf_range(0.8, 2.4) * power, _rng.randf_range(0.010, 0.022), _rng.randf_range(0.35, 0.6),
			colors[i % colors.size()], 9.0, 0.6)


## Low rolling dust from feet and falls.
func dust(pos: Vector3, dir: Vector3, count: int, size: float, color: Color) -> void:
	for i: int in range(count):
		var around: float = TAU * (float(i) + _rng.randf()) / float(count)
		var out: Vector3 = Vector3(cos(around), 0.0, sin(around)) * 0.6 + dir
		_bit(2, pos + out * 0.05 + Vector3.UP * size * 0.4, (out + Vector3.UP * _rng.randf_range(0.10, 0.45)) * _rng.randf_range(0.5, 1.1) * (0.6 + size * 8.0),
			size * _rng.randf_range(1.0, 1.9), _rng.randf_range(0.30, 0.60), color.lightened(_rng.randf_range(0.25, 0.45)), -0.5, 5.0, 1.6)


func flash_light(pos: Vector3, color: Color, energy: float, reach: float, life: float) -> void:
	if DuelCritShow.calm:
		return
	var l: OmniLight3D = OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.light_specular = 0.0
	l.shadow_enabled = false
	add_child(l)
	_lights.append({"node": l, "energy": energy, "life": life, "age": 0.0})


## Sparks and chips keep flying and the trail keeps fading, slowly, while a hit-stop holds the blade (`bits_least`).
func advance(delta: float, bits_least: float = 0.0) -> void:
	delta = maxf(delta, bits_least)
	_advance_trail(delta)
	var sparks_n: int = 0
	var chunks_n: int = 0
	var dust_n: int = 0
	for i: int in range(_bits.size() - 1, -1, -1):
		var b: Dictionary = _bits[i]
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) >= float(b["life"]):
			_bits.remove_at(i)
			continue
		var vel: Vector3 = b["vel"]
		vel = vel * exp(-float(b["drag"]) * delta) + Vector3.DOWN * float(b["gravity"]) * delta
		var pos: Vector3 = b["pos"] + vel * delta
		if pos.y < 0.008:
			pos.y = 0.008
			vel = Vector3(vel.x * 0.6, absf(vel.y) * 0.35, vel.z * 0.6)
		b["vel"] = vel
		b["pos"] = pos
		var t: float = float(b["age"]) / float(b["life"])
		var size: float = float(b["size"])
		if int(b["kind"]) == 0:
			var dir: Vector3 = vel.normalized() if vel.length_squared() > 0.001 else Vector3.UP
			var side: Vector3 = dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.UP).normalized()
			var thin: float = size * (1.0 - t * t)
			var streak: float = thin * (1.5 + minf(vel.length() * 2.2, 9.0))
			_spark_mm.set_instance_transform(sparks_n, Transform3D(Basis(side * thin, dir * streak, side.cross(dir) * thin), pos))
			_spark_mm.set_instance_color(sparks_n, (b["color"] as Color) * (1.6 - t))
			sparks_n += 1
		elif int(b["kind"]) == 2:
			var c: Color = b["color"]
			c.a = 0.34 * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.15, 1.0, t))
			var r: float = size * (1.0 + float(b["grow"]) * (1.0 - pow(1.0 - t, 3.0)))
			_dust_mm.set_instance_transform(dust_n, Transform3D(Basis.from_scale(Vector3(r, r * 0.8, r)), pos))
			_dust_mm.set_instance_color(dust_n, c)
			dust_n += 1
		else:
			var s: float = size * (1.0 - smoothstep(0.45, 1.0, t))
			var spin: Basis = Basis(b["spin"], float(b["turn"]) * float(b["age"]))
			_chunk_mm.set_instance_transform(chunks_n, Transform3D(spin.scaled(Vector3.ONE * maxf(s, 0.0001)), pos))
			_chunk_mm.set_instance_color(chunks_n, b["color"])
			chunks_n += 1
	_spark_mm.visible_instance_count = sparks_n
	_chunk_mm.visible_instance_count = chunks_n
	_dust_mm.visible_instance_count = dust_n
	for i: int in range(_lights.size() - 1, -1, -1):
		var l: Dictionary = _lights[i]
		l["age"] = float(l["age"]) + delta
		var left: float = 1.0 - float(l["age"]) / float(l["life"])
		if left <= 0.0:
			(l["node"] as Node).queue_free()
			_lights.remove_at(i)
		else:
			(l["node"] as OmniLight3D).light_energy = float(l["energy"]) * left * left


## A sliver of the trail, so that it has been drawn before the first blow. See DuelWarmUp.
func show_trail_once() -> void:
	_trail_mesh.clear_surfaces()
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_mat)
	for i: int in range(4):
		_trail_mesh.surface_set_uv(Vector2(0.5, float(i % 2)))
		_trail_mesh.surface_add_vertex(Vector3(0.001 * float(i / 2), 0.5 + 0.001 * float(i % 2), 0.0))
	_trail_mesh.surface_end()


func hide_trail() -> void:
	_trail_mesh.clear_surfaces()


func _advance_trail(delta: float) -> void:
	_trail_mesh.clear_surfaces()
	for s: Dictionary in _trail:
		s["age"] = float(s["age"]) + delta * _trail_haste
	while not _trail.is_empty() and float(_trail[0]["age"]) > TRAIL_LIFE:
		_trail.pop_front()
	if _trail.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_mat)
	for s: Dictionary in _trail:
		var u: float = clampf(float(s["age"]) / TRAIL_LIFE, 0.0, 1.0)
		_trail_mesh.surface_set_uv(Vector2(u, 0.0))
		_trail_mesh.surface_add_vertex(s["base"])
		_trail_mesh.surface_set_uv(Vector2(u, 1.0))
		_trail_mesh.surface_add_vertex(s["tip"])
	_trail_mesh.surface_end()
