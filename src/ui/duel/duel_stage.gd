class_name DuelStage
extends Node3D
## The set a duel is fought on: ground made from the terrain under both fighters, scenery behind them built
## from the board's props, hills in the haze, and light and sky in the mood of the map's biome.

const TEXTURE_DIR: String = "res://assets/textures/terrain_%s.png"
const PROP_DIR: String = "res://assets/models/props/prop_%s.glb"

## Ground texture for terrains without their own.
const TEXTURE_FOR: Dictionary = {
	"cracked_wall": "fort", "barricade": "road", "rubble": "mountain", "burning_forest": "forest", "scorched_earth": "mountain",
}
## Scenery per terrain: [prop, how many, smallest scale, largest scale].
const SCENERY: Dictionary = {
	"plains": [["oak", 3, 2.0, 2.7], ["pine", 2, 2.2, 3.0]],
	"road": [["oak", 2, 2.0, 2.6], ["pine", 3, 2.2, 3.0]],
	"forest": [["pine", 7, 2.4, 3.6], ["oak", 4, 2.0, 2.9]],
	"burning_forest": [["burning_forest", 3, 1.9, 2.4], ["pine", 3, 2.4, 3.2]],
	"scorched_earth": [["rubble", 3, 1.4, 2.0]],
	"fort": [["fort", 2, 2.6, 3.0], ["rubble", 1, 1.3, 1.6]],
	"cracked_wall": [["cracked_wall", 3, 2.0, 2.4]],
	"barricade": [["barricade", 3, 1.7, 2.0], ["pine", 2, 2.2, 3.0]],
	"rubble": [["rubble", 3, 1.6, 2.2], ["cracked_wall", 1, 1.8, 2.0]],
	"mountain": [["mountain", 4, 2.2, 3.4]],
	"desert": [["desert_cactus", 3, 1.8, 2.6], ["mountain", 1, 2.0, 2.6]],
	"snow": [["snow_pine", 6, 2.3, 3.4]],
	"ice": [["ice_crystal", 4, 1.6, 2.6], ["snow_pine", 2, 2.2, 3.0]],
	"bridge": [["pine", 3, 2.2, 3.0]],
	"water": [["pine", 3, 2.2, 3.0]],
}
const DUST: Dictionary = {
	"plains": Color(0.50, 0.46, 0.30), "forest": Color(0.38, 0.31, 0.20), "road": Color(0.62, 0.54, 0.42), "desert": Color(0.80, 0.62, 0.38),
	"snow": Color(0.86, 0.91, 0.97), "ice": Color(0.76, 0.88, 0.97), "mountain": Color(0.48, 0.48, 0.50), "fort": Color(0.58, 0.55, 0.49),
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _rings: Array[MeshInstance3D] = []
var _sight_lines: Array[PackedVector3Array] = []
var _haze: StandardMaterial3D = null

## Render layer of the fighters, so that some lights can shape them without washing out the ground.
const FIGURE_LAYER: int = 2
## How much of the horizon's colour lies over the scenery, so that faces and weapons stand out against it.
const HAZE: float = 0.22

const GROUND_SHADER: String = "
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D left_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D right_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 left_tint : source_color = vec3(1.0);
uniform vec3 right_tint : source_color = vec3(1.0);
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float broad = texture(noise_tex, world.xz * 0.045).r;
	float fine = texture(noise_tex, world.xz * 0.23).r;
	// Two scales of the same texture hide the repeat.
	vec2 uv = world.xz * 0.52;
	vec2 far_uv = vec2(world.z, -world.x) * 0.31;
	float mixer = smoothstep(0.42, 0.62, broad);
	vec3 a = mix(texture(left_tex, uv).rgb, texture(left_tex, far_uv).rgb, mixer) * left_tint;
	vec3 b = mix(texture(right_tex, uv).rgb, texture(right_tex, far_uv).rgb, mixer) * right_tint;
	float edge = world.x + (fine - 0.5) * 1.5 + (broad - 0.5) * 1.2;
	vec3 c = mix(a, b, smoothstep(-0.12, 0.12, edge));
	c *= 0.82 + 0.36 * broad;
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
"
const RING_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 side_color : source_color = vec3(0.2, 0.4, 1.0);
uniform float strength = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float shade = smoothstep(0.80, 0.05, r) * 0.50;
	float ring = smoothstep(0.77, 0.80, r) * smoothstep(0.90, 0.87, r);
	float inner = smoothstep(0.62, 0.78, r) * step(r, 0.80) * 0.28;
	float a = max(shade, (ring * 0.78 + inner));
	ALBEDO = mix(vec3(0.02, 0.03, 0.05), side_color, clamp((ring + inner) / max(a, 0.001), 0.0, 1.0));
	ALPHA = a * strength;
}
"


## `sight_lines`: [eye, head] pairs that scenery keeps clear of.
func build(left_terrain: String, right_terrain: String, mood: Dictionary, seed_value: int, sight_lines: Array[PackedVector3Array] = []) -> void:
	_rng.seed = seed_value
	_sight_lines = sight_lines
	_haze = StandardMaterial3D.new()
	_haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_haze.albedo_color = Color(mood["sky_horizon"], HAZE)
	_build_light(mood)
	_build_ground(left_terrain, right_terrain)
	_build_hills(mood)
	_build_scenery(left_terrain, -1.0)
	_build_scenery(right_terrain, 1.0)
	_build_tufts(left_terrain, -1.0)
	_build_tufts(right_terrain, 1.0)


static func dust_color(terrain: String) -> Color:
	return DUST.get(terrain, Color(0.52, 0.47, 0.38))


func _build_light(mood: Dictionary) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = mood["sun_color"]
	sun.light_energy = float(mood["sun_energy"]) * 1.05
	sun.light_specular = 0.7
	sun.rotation_degrees = Vector3(-41.0, -56.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.86
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 13.0
	add_child(sun)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_color = mood["fill_color"]
	fill.light_energy = float(mood["fill_energy"]) * 1.0
	fill.light_specular = 0.2
	fill.rotation_degrees = Vector3(-14.0, 38.0, 0.0)
	fill.light_cull_mask = FIGURE_LAYER
	add_child(fill)
	# From behind the set towards the camera: cuts both figures out of the background.
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_color = mood["rim_color"]
	rim.light_energy = 0.75
	rim.light_specular = 0.9
	rim.rotation_degrees = Vector3(-28.0, 158.0, 0.0)
	rim.light_cull_mask = FIGURE_LAYER
	add_child(rim)

	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = mood["sky_top"]
	sky_mat.sky_horizon_color = mood["sky_horizon"]
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = mood["ground_bottom"]
	sky_mat.ground_horizon_color = mood["sky_horizon"]
	sky_mat.sun_angle_max = 24.0
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = mood["ambient_color"]
	env.ambient_light_energy = float(mood["ambient_energy"]) * 1.15
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = float(mood["exposure"])
	env.adjustment_enabled = true
	env.adjustment_contrast = float(mood["adjust_contrast"])
	env.adjustment_saturation = float(mood["adjust_saturation"])
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = (mood["sky_horizon"] as Color)
	env.fog_light_energy = 1.0
	env.fog_depth_begin = 9.0
	env.fog_depth_end = 46.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.85
	env.fog_sky_affect = 0.0
	var node: WorldEnvironment = WorldEnvironment.new()
	node.environment = env
	add_child(node)


static func _texture(terrain: String) -> Texture2D:
	var id: String = terrain
	if not ResourceLoader.exists(TEXTURE_DIR % id):
		id = TEXTURE_FOR.get(terrain, "plains")
	return load(TEXTURE_DIR % id) as Texture2D


static func _tint(terrain: String) -> Color:
	match terrain:
		"scorched_earth":
			return Color(0.45, 0.40, 0.38)
		"burning_forest":
			return Color(0.75, 0.55, 0.45)
		"snow":
			return Color(0.86, 0.90, 0.95)
	return Color.WHITE


static func _height(x: float, z: float) -> float:
	# Level where the fighters move, gentle swells further out, rising towards the back.
	var away: float = smoothstep(1.5, 5.0, absf(z + 0.2)) + smoothstep(3.0, 7.0, absf(x))
	return away * (0.10 * sin(x * 1.1 + z * 0.7) + 0.08 * sin(z * 1.7 - x * 0.6)) + 0.55 * smoothstep(-5.0, -13.0, z)


func _build_ground(left_terrain: String, right_terrain: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell: float = 0.5
	for iz: int in range(-36, 10):
		for ix: int in range(-30, 30):
			var c: Array[Vector3] = []
			for o: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var x: float = (ix + o.x) * cell
				var z: float = (iz + o.y) * cell
				c.append(Vector3(x, _height(x, z), z))
			for t: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(c[t])
	st.index()
	st.generate_normals()
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.02
	var img: Image = noise.get_seamless_image(128, 128)
	img.generate_mipmaps()
	var shader: Shader = Shader.new()
	shader.code = GROUND_SHADER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("left_tex", _texture(left_terrain))
	mat.set_shader_parameter("right_tex", _texture(right_terrain))
	mat.set_shader_parameter("noise_tex", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("left_tint", _tint(left_terrain))
	mat.set_shader_parameter("right_tint", _tint(right_terrain))
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = st.commit()
	ground.material_override = mat
	add_child(ground)


func _build_hills(mood: Dictionary) -> void:
	var haze: Color = mood["sky_horizon"]
	var far_rock: Color = (mood["sky_top"] as Color).lerp(haze, 0.35)
	for layer: int in range(3):
		# Far mountains first, then two softer ridges in front of them.
		var z: float = [-27.0, -21.0, -16.0][layer]
		var tall: float = [5.4, 2.7, 1.5][layer]
		var sharp: float = [1.0, 0.45, 0.25][layer]
		var color: Color = [far_rock, far_rock.lerp(Color(0.20, 0.36, 0.26), 0.55), Color(0.17, 0.33, 0.20).lerp(haze, 0.18)][layer]
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cols: int = 40
		var rows: int = 3
		var grid: Array[Vector3] = []
		var phase: float = _rng.randf() * TAU
		for i: int in range(cols + 1):
			var x: float = lerpf(-30.0, 30.0, float(i) / cols)
			var swell: float = 0.55 + 0.25 * sin(x * 0.23 + phase) + 0.20 * sin(x * 0.51 + phase * 2.3)
			var peak: float = tall * maxf(0.15, swell + sharp * (_rng.randf() - 0.5) * 0.7)
			for r: int in range(rows + 1):
				var down: float = float(r) / rows
				grid.append(Vector3(x + _rng.randf_range(-0.35, 0.35), peak * (1.0 - pow(down, 0.8)) - 0.6 * down, z + down * 4.0 + _rng.randf_range(-0.5, 0.5) * (1.0 - down)))
		for i: int in range(cols):
			for r: int in range(rows):
				var k: int = i * (rows + 1) + r
				var q: Array[Vector3] = [grid[k], grid[k + rows + 1], grid[k + rows + 2], grid[k + 1]]
				for t: int in ([0, 1, 2, 0, 2, 3] if (i + r) % 2 == 0 else [0, 1, 3, 1, 2, 3]):
					st.add_vertex(q[t])
		st.set_smooth_group(-1)
		st.generate_normals()
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = st.commit()
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _build_scenery(terrain: String, side: float) -> void:
	var taken: Array[Vector2] = []
	for entry: Array in SCENERY.get(terrain, SCENERY["plains"]):
		var path: String = PROP_DIR % String(entry[0])
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		var shape: Vector2 = _prop_shape(scene)
		for i: int in range(int(entry[1])):
			var size: float = 1.0
			var spot: Vector2 = Vector2.ZERO
			var least: float = INF
			for _try: int in range(120):
				# Only where a camera about five metres in front of the fight can see it.
				var deep: float = _rng.randf_range(-10.5, -3.0)
				var here: Vector2 = Vector2(side * _rng.randf_range(0.3, (5.0 - deep) * 0.46), deep)
				var big: float = _rng.randf_range(float(entry[2]), float(entry[3]))
				# Leave a window behind the fight so the figures stand against open ground and sky.
				if absf(here.x) < 1.6 and here.y > -6.0:
					continue
				if not taken.all(func(o: Vector2) -> bool: return o.distance_to(here) > 1.3):
					continue
				var bad: float = _behind_heads(here, shape * big)
				if bad < least:
					least = bad
					spot = here
					size = big
				if bad <= 0.0:
					break
			if least > 0.28:
				# Better one tree less than one growing out of somebody's head.
				continue
			taken.append(spot)
			var prop: Node3D = scene.instantiate() as Node3D
			prop.position = Vector3(spot.x, _height(spot.x, spot.y) - 0.03, spot.y)
			prop.rotation.y = _rng.randf_range(0.0, TAU)
			prop.scale = Vector3.ONE * size
			for mesh: Node in prop.find_children("*", "MeshInstance3D", true, false):
				(mesh as MeshInstance3D).material_overlay = _haze
			add_child(prop)


## Half the width and the height of a prop at scale 1.
static func _prop_shape(scene: PackedScene) -> Vector2:
	var prop: Node3D = scene.instantiate() as Node3D
	var box: AABB = AABB()
	for node: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var here: Transform3D = Transform3D.IDENTITY
		var up: Node = mesh
		while up != prop and up is Node3D:
			here = (up as Node3D).transform * here
			up = up.get_parent()
		box = box.merge(here * mesh.get_aabb())
	prop.free()
	return Vector2(maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)), box.end.y)


## How badly something this wide and tall at `spot` gets behind a head: 0 not at all, 1 if there is a view in
## which a head is right in front of its middle.
func _behind_heads(spot: Vector2, shape: Vector2) -> float:
	var bad: float = 0.0
	for line: PackedVector3Array in _sight_lines:
		var eye: Vector3 = line[0]
		var far: float = (spot.y - eye.z) / minf(line[1].z - eye.z, -0.1)
		var at: Vector3 = eye + (line[1] - eye) * far
		if _height(spot.x, spot.y) + shape.y < at.y - 0.25 * far:
			continue
		# A head and the hair around it are about 0.4 m wide; a crown is rarely as wide as its longest branch.
		var room: float = shape.x * 0.75 + 0.2 * far
		bad = maxf(bad, 1.0 - absf(spot.x - at.x) / room)
	return bad


func _build_tufts(terrain: String, side: float) -> void:
	var grassy: bool = terrain in ["plains", "forest", "road", "bridge", "barricade", "water"]
	var stone: Color = dust_color(terrain).darkened(0.25)
	var blades: SurfaceTool = SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rocks: SurfaceTool = SurfaceTool.new()
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball: Mesh = _pebble()
	for i: int in range(150 if grassy else 26):
		var x: float = side * _rng.randf_range(0.1, 6.5)
		var z: float = _rng.randf_range(-6.0, 2.2)
		if absf(z) < 0.62 and absf(x) < 2.4:
			continue
		var p: Vector3 = Vector3(x, _height(x, z), z)
		if grassy and i % 14 != 0:
			var tall: float = _rng.randf_range(0.05, 0.13)
			var green: Color = Color(0.24, 0.50, 0.10).lerp(Color(0.50, 0.72, 0.20), _rng.randf())
			for b: int in range(5):
				var ang: float = _rng.randf_range(0.0, TAU)
				var out: Vector3 = Vector3(cos(ang), 0, sin(ang))
				var wide: Vector3 = Vector3(-out.z, 0, out.x) * tall * 0.13
				var tip: Vector3 = p + out * tall * _rng.randf_range(0.2, 0.7) + Vector3.UP * tall * _rng.randf_range(0.7, 1.1)
				for v: Array in [[p - wide, 0.7], [p + wide, 0.7], [tip, 1.0]]:
					blades.set_normal((Vector3.UP + out * 0.4).normalized())
					blades.set_color(green * float(v[1]))
					blades.add_vertex(v[0])
		else:
			var s: float = _rng.randf_range(0.03, 0.09)
			var xf: Transform3D = Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)).scaled(Vector3(s * 1.3, s * 0.75, s)), p)
			rocks.append_from(ball, 0, xf)
	for pair: Array in [[blades, Color.WHITE, true], [rocks, stone, false]]:
		var mesh: ArrayMesh = (pair[0] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = pair[1]
		mat.vertex_color_use_as_albedo = bool(pair[2])
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED if bool(pair[2]) else BaseMaterial3D.CULL_BACK
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat
		add_child(node)


## The disc a miniature stands on, drawn on the ground: contact shadow plus a ring in the side's colour.
func add_ring(color: Color) -> int:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var shader: Shader = Shader.new()
	shader.code = RING_SHADER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("side_color", color)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = quad
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_rings.append(node)
	return _rings.size() - 1


func move_ring(index: int, under: Vector3, lift: float) -> void:
	var node: MeshInstance3D = _rings[index]
	node.position = Vector3(under.x, 0.006 + index * 0.001, under.z)
	(node.material_override as ShaderMaterial).set_shader_parameter("strength", clampf(1.0 - lift * 2.2, 0.15, 1.0))


## A faceted ball, squashed and turned into every small rock on the ground.
static func _pebble() -> Mesh:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 7
	ball.rings = 4
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(ball, 0)
	st.deindex()
	st.set_smooth_group(-1)
	st.generate_normals()
	return st.commit()
