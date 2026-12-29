class_name DuelMagicSprites
extends Node3D
## What magic is drawn with: flat sprites that turn to the camera, soft glows, and small solid pieces lit like the
## figures. A piece either lives by itself for a moment (puff) or is put somewhere for one picture only (paint).
##
## All sprites are one mesh with one material; every one has its own shape. Colours come from the spell.

enum Shape { FLAME, SMOKE, BALL, STAR, CRESCENT, RING, CLOUD, BOLT, SPARK, BEAM, TENDRIL, ORB, BUBBLE, SOLID }

const MAX_SPRITES: int = 260
const MAX_GLOWS: int = 12
const MAX_SOLIDS: int = 48
const TONES: Array[String] = ["core", "main", "deep", "smoke"]

## INSTANCE_CUSTOM: how old it is (0 to 1), seed, how far its pattern has moved, shape. COLOR.a: strength.
## The second column of an instance is its length and direction, the first one its width.
const SPRITE_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform vec3 deep : source_color;
uniform vec3 smoke : source_color;
varying vec4 kind;
varying vec2 at;
varying float strength;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 heat(float h) {
	h = clamp(h, 0.0, 1.0);
	return h < 0.45 ? mix(deep, main, h / 0.45) : mix(main, core, (h - 0.45) / 0.55);
}
void vertex() {
	kind = INSTANCE_CUSTOM;
	strength = COLOR.a;
	at = VERTEX.xy;
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 along = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xy;
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(along);
	along = high > 0.0001 ? along / high : vec2(0.0, 1.0);
	VERTEX = middle + vec3(vec2(along.y, -along.x) * wide * at.x + along * high * at.y, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float age = kind.x;
	int shape = int(kind.w + 0.5);
	float t = (at.y + 1.0) * 0.5;
	float r = length(at);
	vec2 q = at * 1.7 + vec2(kind.y * 17.0, kind.y * 31.0 - kind.z);
	float ragged = noise(q) * 0.65 + noise(q * 2.4) * 0.35 - 0.5;
	float a = 0.0;
	vec3 c = main;
	if (shape == 0) { // flame: a drop with its point upwards that gets thinner until it is gone
		float x = at.x + sin(t * 5.0 - kind.z * 3.0 + kind.y * 6.0) * 0.24 * t;
		float wide = 1.55 * sqrt(max(t, 0.0)) * pow(max(1.0 - t, 0.0), 0.95) * (1.0 - 0.80 * age * age);
		float body = 1.0 - abs(x) / max(wide, 0.001) + ragged * (0.75 + 0.9 * age) - 0.55 * age * age;
		a = smoothstep(0.0, 0.16, body) * (1.0 - smoothstep(0.70, 1.0, age));
		c = heat(1.12 - t * 0.85 + body * 0.30 - smoothstep(0.30, 0.0, body) * 0.42 - age * age * 0.9);
	} else if (shape == 1) { // smoke
		float body = (1.0 - r) * 1.25 + ragged * 0.45;
		a = smoothstep(0.2, 0.8, body) * 0.40 * (1.0 - age) * smoothstep(0.0, 0.2, age);
		c = smoke;
	} else if (shape == 2) { // ball of light, nearly white inside
		float body = (1.0 - r) * 1.25 + ragged * 0.42;
		a = smoothstep(0.14 + 0.8 * age, 0.24 + 0.8 * age, body);
		c = heat(body * 1.7 + 0.18 - age * 1.3);
		c = mix(c, mix(core, vec3(1.0), 0.65), smoothstep(0.42, 0.66, body - age * 0.5));
	} else if (shape == 3) { // star with four points
		float d = sqrt(abs(at.x)) + sqrt(abs(at.y));
		a = smoothstep(1.0, 0.95, d) * (1.0 - age * age);
		c = mix(mix(deep, main, smoothstep(0.96, 0.84, d)), mix(core, vec3(1.0), 0.6), smoothstep(0.84, 0.62, d));
	} else if (shape == 4) { // crescent
		float inner = length(at + vec2(0.0, 0.46)) - 1.0;
		float grain = 0.55 + 0.45 * noise(vec2(at.x * 9.0 + kind.y * 31.0, kind.z));
		a = smoothstep(1.0, 0.97, r) * smoothstep(0.0, 0.10, inner) * mix(1.0, grain, smoothstep(0.32, 0.0, inner)) * (1.0 - age * age);
		c = mix(mix(deep, main, smoothstep(0.03, 0.20, inner)), core, smoothstep(0.20, 0.34, inner));
		c = mix(c, deep, smoothstep(0.945, 0.975, r));
	} else if (shape == 5) { // ring
		float line = abs(r - 0.88 + ragged * 0.03);
		a = smoothstep(0.115, 0.09, line) * (1.0 - age);
		c = mix(mix(deep, main, smoothstep(0.095, 0.065, line)), core, smoothstep(0.05, 0.02, line));
	} else if (shape == 6) { // cloud, light from above
		float body = (1.0 - r) * 1.30 + ragged * 0.75;
		a = smoothstep(0.24 + 0.7 * age, 0.40 + 0.7 * age, body) * 0.90;
		c = mix(deep, smoke, smoothstep(0.22, 0.60, t + ragged * 0.8));
		c = mix(c, mix(smoke, core, 0.45), smoothstep(0.66, 0.80, t + ragged * 0.6));
	} else if (shape == 7) { // piece of a lightning
		float w = 1.0 - abs(at.x);
		a = smoothstep(0.0, 0.12, w) * (1.0 - age);
		c = mix(mix(deep, main, smoothstep(0.16, 0.30, w)), vec3(1.0), smoothstep(0.50, 0.66, w));
	} else if (shape == 8) { // spark
		float w = 1.0 - abs(at.x) * 2.2 - at.y * at.y;
		a = smoothstep(0.0, 0.25, w) * (1.0 - smoothstep(0.5, 1.0, age));
		c = mix(main, core, smoothstep(0.35, 0.8, w) * (1.0 - age));
	} else if (shape == 9) { // shaft of light from above
		float w = 1.0 - abs(at.x);
		float rays = 0.72 + 0.28 * noise(vec2(at.x * 6.0 + kind.y * 9.0, kind.z * 0.6));
		a = smoothstep(0.0, 0.55, w) * smoothstep(0.0, 0.05, t) * 0.62 * rays * (1.0 - age);
		c = mix(main, core, smoothstep(0.35, 0.95, w));
	} else if (shape == 10) { // tendril: rooted below, thin above
		float x = at.x - sin(t * 3.4 + kind.y * 6.3 + kind.z) * 0.5 * t;
		float wide = 0.34 * pow(1.0 - t, 0.8) + 0.02;
		float body = 1.0 - abs(x) / wide;
		a = smoothstep(0.0, 0.25, body) * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.6, 1.0, age));
		c = mix(main, deep, smoothstep(0.10, 0.55, body));
	} else if (shape == 11) { // dark orb with a bright rim
		float edge = r + ragged * 0.16;
		a = smoothstep(1.0, 0.94, edge);
		c = mix(deep, main, smoothstep(0.55, 0.84, edge));
		c = mix(c, core, smoothstep(0.82, 0.93, edge) * 0.8);
	} else if (shape == 12) { // bubble
		float line = smoothstep(0.16, 0.05, abs(r - 0.82));
		float shine = smoothstep(0.24, 0.12, length(at - vec2(-0.35, 0.40)));
		a = max(max(line * 0.95, shine), step(r, 0.82) * 0.42) * (1.0 - smoothstep(0.85, 1.0, age));
		c = mix(main, core, max(line * 0.6, shine));
	}
	ALBEDO = c;
	ALPHA = a * strength;
}
"
const GLOW_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
varying vec2 at;
varying vec4 tint;
void vertex() {
	tint = COLOR;
	at = VERTEX.xy;
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	VERTEX = middle + vec3(at * length(MODEL_MATRIX[0].xyz), 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float near = clamp(1.0 - length(at), 0.0, 1.0);
	// It tints what is behind it: added light would only turn a bright sky white.
	ALBEDO = mix(main, core, pow(near, 1.6));
	ALPHA = clamp((pow(near, 1.7) * 0.75 + pow(near, 5.0) * 0.5) * tint.a, 0.0, 1.0);
}
"
## A circle of signs on the ground: two rings, a star between them, and marks that run round.
const CIRCLE_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform float strength = 0.0;
uniform float turn = 0.0;
varying vec2 at;
void vertex() { at = VERTEX.xz * 2.0; }
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	float r = length(at);
	float angle = atan(at.y, at.x);
	float a = line(r - 0.94, 0.050) + line(r - 0.74, 0.034);
	float sign_at = fract((angle + turn) / 6.28318 * 18.0);
	float which = floor((angle + turn) / 6.28318 * 18.0);
	float high = 0.35 + 0.65 * fract(sin(which * 12.9) * 437.5);
	a += step(abs(r - 0.845), 0.060 * high) * smoothstep(0.30, 0.20, abs(sign_at - 0.5)) * 0.9;
	float star = 0.0;
	for (int i = 0; i < 6; i++) {
		float way = float(i) * 1.047198 - turn * 1.6;
		star = max(star, line(dot(at, vec2(cos(way), sin(way))) - 0.37, 0.032));
	}
	a += star * step(r, 0.74);
	a = clamp(a, 0.0, 1.0) + smoothstep(1.0, 0.0, r) * 0.30;
	ALBEDO = mix(main, core, clamp(a - 0.75, 0.0, 1.0) * 0.6);
	ALPHA = clamp(a, 0.0, 1.0) * strength * step(r, 1.0);
}
"
## The ward: part of a ball in front of whoever defends with magic, with cells that light up from where it is hit.
const WARD_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 core : source_color;
uniform vec3 main : source_color;
uniform float strength = 0.0;
uniform float hit = 0.0;
varying vec2 at;
varying float side;
float cell(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(dot(g, s * 0.5), g.x);
}
void vertex() { at = UV * 2.0 - 1.0; }
void fragment() {
	float r = length(at);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float lines = smoothstep(0.075, 0.02, cell(at * 3.2));
	float rim = smoothstep(0.80, 0.95, r) * smoothstep(1.0, 0.97, r);
	float wave = smoothstep(0.24, 0.0, abs(r - hit * 1.15)) * step(0.001, hit) * (1.0 - hit * 0.6);
	float a = 0.14 + 0.30 * pow(1.0 - facing, 2.0) + lines * (0.40 + wave) + rim * 0.75 + wave * 0.45;
	ALBEDO = mix(main, core, clamp(lines * 0.5 + rim * 0.6 + wave, 0.0, 1.0));
	ALPHA = clamp(a, 0.0, 0.95) * strength * step(r, 1.0);
}
"

var tint: Color = Color.WHITE
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var clock: float = 0.0

var _puffs: Array[Dictionary] = []
var _shown: Array[Dictionary] = []
var _solids: Array[Dictionary] = []
var _glows: Array[Dictionary] = []
var _sprite_mm: MultiMesh = null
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
	_sprite_mm = _many(quad, _material(SPRITE_SHADER, spell, 2), MAX_SPRITES)
	var solid: StandardMaterial3D = StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.roughness = 0.30
	solid.emission_enabled = true
	solid.emission = spell["solid"]
	solid.emission_energy_multiplier = float(spell.get("shine", 0.0))
	_solid_mm = _many(_crystal(), solid, MAX_SOLIDS)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	_circle = _single(plane, _material(CIRCLE_SHADER, spell, 1))
	_ward = _single(_dome(), _material(WARD_SHADER, spell, 3))


static func _material(code: String, spell: Dictionary, order: int) -> ShaderMaterial:
	var shader: Shader = Shader.new()
	shader.code = code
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


## Pointed above and below with six flat sides, so that every side catches the light by itself.
static func _crystal() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(6):
		var a: Vector3 = Vector3(cos(TAU * float(i) / 6.0), 0.1, sin(TAU * float(i) / 6.0))
		var b: Vector3 = Vector3(cos(TAU * float(i + 1) / 6.0), 0.1, sin(TAU * float(i + 1) / 6.0))
		for tri: Array in [[a, b, Vector3.UP], [b, a, Vector3.DOWN]]:
			st.set_normal(((tri[2] as Vector3) - tri[0]).cross((tri[1] as Vector3) - tri[0]).normalized())
			for v: Vector3 in tri:
				st.add_vertex(v)
	return st.commit()


## A curved plate of radius 1 that looks along +Z.
static func _dome() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 14
	for i: int in range(N):
		for k: int in range(N):
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var uv: Vector2 = Vector2(float(i + c.x), float(k + c.y)) / float(N)
				var p: Vector2 = uv * 2.0 - Vector2.ONE
				var n: Vector3 = Vector3(p.x, p.y, 1.15).normalized()
				st.set_uv(uv)
				st.set_normal(n)
				st.add_vertex(Vector3(p.x, p.y, -0.42 * p.length_squared()))
	return st.commit()


func anywhere() -> Vector3:
	return Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).limit_length(1.0)


## A piece that lives for `life` seconds. `more`: rise (metres per second squared), drag, grow (share of its size),
## long (times its width along its way), up (points there and not along its way), strength.
func puff(shape: int, at: Vector3, speed: Vector3, size: float, life: float, more: Dictionary = {}) -> void:
	if _puffs.size() >= MAX_SPRITES - 60:
		return
	_puffs.append({"shape": shape, "at": at, "speed": speed, "size": size, "life": life, "age": 0.0, "seed": rng.randf(), "more": more, "spin": anywhere().normalized(), "turn": rng.randf_range(-9.0, 9.0)})


## A piece for this picture only.
func paint(shape: int, at: Vector3, along: Vector3, wide: float, age: float = 0.0, seed: float = 0.0, strength: float = 1.0) -> void:
	_shown.append({"shape": shape, "at": at, "along": along, "wide": wide, "age": age, "seed": seed, "strength": strength})


## A solid piece for this picture only.
func solid(at: Transform3D, color: Color) -> void:
	_solids.append({"at": at, "color": color})


func glow(at: Vector3, size: float, strength: float) -> void:
	_glows.append({"at": at, "size": size, "strength": strength})


## Lightning between two places: ever other corners, `rough` metres off the straight line.
func lightning(from: Vector3, to: Vector3, wide: float, rough: float, seed: int, strength: float = 1.0) -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = seed
	var way: Vector3 = to - from
	var side: Vector3 = way.cross(Vector3.BACK).normalized()
	var steps: int = clampi(int(way.length() / 0.11), 3, 14)
	var last: Vector3 = from
	for i: int in range(1, steps + 1):
		var u: float = float(i) / float(steps)
		var next: Vector3 = from + way * u + side * chance.randf_range(-rough, rough) * (1.0 if i < steps else 0.0)
		var thin: float = wide * 1.7 * lerpf(1.25, 0.75, u)
		paint(Shape.BOLT, (last + next) * 0.5, (next - last) * 0.54, thin, 0.0, 0.0, strength)
		if i < steps and chance.randf() < 0.28:
			var out: Vector3 = (way.normalized() + side * chance.randf_range(-1.6, 1.6)).normalized() * chance.randf_range(0.10, 0.24)
			paint(Shape.BOLT, next + out * 0.5, out * 0.5, thin * 0.5, 0.0, 0.0, strength)
		last = next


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
	_ward.transform = Transform3D(Basis(Vector3.UP.cross(facing).normalized(), Vector3.UP, facing).scaled(Vector3.ONE * wide), at)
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
	# Smoke and clouds lie behind the rest.
	for behind: bool in [true, false]:
		for p: Dictionary in _puffs:
			var shape: int = p["shape"]
			if (shape == Shape.SMOKE or shape == Shape.CLOUD) != behind:
				continue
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
			if shape == Shape.SOLID:
				var small: float = size * (1.0 - smoothstep(0.55, 1.0, u))
				solid(Transform3D(Basis(p["spin"], float(p["turn"]) * float(p["age"])).scaled(Vector3(small, small * float(more.get("long", 1.0)), small)), at), more.get("color", Color.WHITE))
				continue
			var way: Vector3 = more["up"] if more.has("up") else (speed.normalized() if speed.length_squared() > 0.0001 else Vector3.UP)
			n = _put(n, shape, at, way * size * float(more.get("long", 1.0)), size, u, p["seed"], float(more.get("strength", 1.0)))
	for s: Dictionary in _shown:
		n = _put(n, s["shape"], s["at"], s["along"], s["wide"], s["age"], s["seed"], s["strength"])
	_sprite_mm.visible_instance_count = n
	var g: int = 0
	for l: Dictionary in _glows:
		if g < MAX_GLOWS:
			_glow_mm.set_instance_transform(g, Transform3D(Basis.from_scale(Vector3.ONE * maxf(float(l["size"]), 0.001)), l["at"]))
			_glow_mm.set_instance_color(g, Color(tint, l["strength"]))
			g += 1
	_glow_mm.visible_instance_count = g
	var k: int = 0
	for s: Dictionary in _solids:
		if k < MAX_SOLIDS:
			_solid_mm.set_instance_transform(k, s["at"])
			_solid_mm.set_instance_color(k, s["color"])
			k += 1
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
