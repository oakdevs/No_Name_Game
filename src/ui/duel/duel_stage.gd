class_name DuelStage
extends Node3D
## The set a duel is fought on: painted ground made from the terrain under both fighters, painted props behind them,
## a painted distance around the horizon, and the light of the map's biome. DuelLand says what belongs to which land.

## Terrains with a set of their own; every other one is played on the set of the plains.
const SCENERY: Dictionary = DuelLand.SETS
const DUST: Dictionary = {
	"plains": Color(0.50, 0.46, 0.30), "forest": Color(0.38, 0.31, 0.20), "road": Color(0.62, 0.54, 0.42), "desert": Color(0.80, 0.62, 0.38),
	"snow": Color(0.86, 0.91, 0.97), "ice": Color(0.76, 0.88, 0.97), "mountain": Color(0.48, 0.48, 0.50), "fort": Color(0.58, 0.55, 0.49),
}

## Render layer of the fighters, so that some lights can shape them without washing out the ground.
const FIGURE_LAYER: int = 2
## A camera planned nearer than this to the fighters' line is in one of the low shots of a critical blow. Tall fighters
## send every camera further back, so it is also a share of the furthest one.
const CLOSE_SHOT: float = 4.5
const CLOSE_SHARE: float = 0.87
## About where the camera of the wide shots stands.
const WIDE_SHOT: float = 5.2
## Above this height a head is among the crowns of the trees.
const GIANT_HEAD: float = 1.40
## How often a thing may step aside to look for a place before the duel begins.
const STEPS_ASIDE: int = 80

const GROUND_SHADER: Shader = preload("res://assets/models/duel/scenery/ground.gdshader")
const PROP_SHADER: Shader = preload("res://src/ui/duel/duel_crit_scenery.gdshader")
const SKY_SHADER: Shader = preload("res://assets/models/duel/scenery/sky.gdshader")
const FLAME_SHADER: Shader = preload("res://assets/models/duel/scenery/flame.gdshader")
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
const SHADE_SHADER: String = "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.05, 0.06, 0.13);
	ALPHA = smoothstep(1.0, 0.25, r) * 0.55 * COLOR.a;
}
"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _rings: Array[MeshInstance3D] = []
var _wide: Array[PackedVector3Array] = []
var _left: Array[PackedVector3Array] = []
var _right: Array[PackedVector3Array] = []
## Name of the painted distance and its entry in DuelLand.DISTANCES.
var _distance: String = "green"
var _land: Dictionary = {}
var _grounds: Array[Dictionary] = []
var _haze: Color = Color.WHITE
var _strip_tint: Color = Color.WHITE
var _night: float = 0.0
var _exposure: float = 1.0
var _grade: Vector2 = Vector2.ONE
## Makes sunlit scenery look as it is painted, whatever the strength of the lamps.
var _gain: float = 1.0
var _strip: Texture2D = null
var _noise: Texture2D = null
var _materials: Dictionary = {}
var _shade: ShaderMaterial = null
# Critical show: save daylight for the return from the wind-up.
var _sun: DirectionalLight3D
var _day: float
var _gather: float = 0.0
var _air: Environment
var _ambient: float
var _rim: DirectionalLight3D = null
## How much further out than usual the fighters stand, left and right; the corners in front make room for them.
var further: Vector2 = Vector2.ZERO
## Places behind the fight for each cut to a low camera, first from the left and then the right.
var _movers: Array[Node3D] = []
var _places: Array[PackedVector3Array] = []

## Pictures and models of the last set, so that the next duel in the same land starts at once.
static var _shelf: Dictionary = {}
static var _next_shelf: Dictionary = {}


## `sight_lines`: [eye, head] pairs that scenery keeps clear of.
func build(left_terrain: String, right_terrain: String, mood: Dictionary, seed_value: int, sight_lines: Array[PackedVector3Array] = []) -> void:
	_rng.seed = seed_value
	var close: float = _close_shot(sight_lines)
	for line: PackedVector3Array in sight_lines:
		match _view_of(line, close):
			-1: _left.append(line)
			1: _right.append(line)
			_: _wide.append(line)
	_next_shelf = {}
	var biome: String = DuelLand.biome_of(mood)
	_distance = DuelLand.distance_of(left_terrain, right_terrain, biome)
	_land = DuelLand.DISTANCES[_distance]
	_grounds = [DuelLand.ground_of(left_terrain, _distance), DuelLand.ground_of(right_terrain, _distance)]
	_night = 1.0 if biome == "dusk" else 0.0
	_strip_tint = Color(0.30, 0.36, 0.62) if _night > 0.0 else Color.WHITE
	_haze = _times(_land["haze"], _strip_tint)
	_exposure = float(mood["exposure"])
	_grade = Vector2(mood["adjust_contrast"], mood["adjust_saturation"])
	_strip = _take(DuelLand.PICTURES % ("distance_" + _distance)) as Texture2D
	_noise = _make_noise()
	_build_light(mood)
	# At night the land lies as dark as the sky behind it, only the fighters are in the light.
	_gain = (0.52 if _night > 0.0 else 1.08) / (_exposure * (float(mood["sun_energy"]) * 1.05 * sin(deg_to_rad(41.0)) + float(mood["ambient_energy"]) * 1.25))
	_build_ground()
	for side: int in [-1, 1]:
		var terrain: String = left_terrain if side < 0 else right_terrain
		var corner: Node3D = Node3D.new()
		add_child(corner)
		# Leave room at the feet even when looking over a shoulder.
		corner.position.x = side * (0.20 + further[0 if side < 0 else 1])
		_build_scenery(terrain, side, corner)
		_build_growth(side, corner)
	_shelf = _next_shelf


static func dust_color(terrain: String) -> Color:
	return DUST.get(terrain, Color(0.52, 0.47, 0.38))


## A picture or model, from the last set if it was there too.
static func _take(path: String) -> Resource:
	var got: Resource = _next_shelf.get(path, _shelf.get(path))
	if got == null:
		got = load(path)
	_next_shelf[path] = got
	return got


static func _times(a: Color, b: Color) -> Color:
	return Color(a.r * b.r, a.g * b.g, a.b * b.b)


static func _plain(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _make_noise() -> Texture2D:
	const KEY: String = "noise"
	if _shelf.has(KEY):
		_next_shelf[KEY] = _shelf[KEY]
		return _shelf[KEY]
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.02
	var img: Image = noise.get_seamless_image(128, 128)
	img.generate_mipmaps()
	_next_shelf[KEY] = ImageTexture.create_from_image(img)
	return _next_shelf[KEY]


## What every shader needs to draw the painted distance.
func _set_strip(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("strip", _strip)
	mat.set_shader_parameter("strip_place", Vector4(_land["turns"], _land["begin"], 512.0 / 768.0, TAU / float(_land["turns"]) * 768.0 / 2048.0))
	mat.set_shader_parameter("strip_tint", _strip_tint)
	mat.set_shader_parameter("strip_light", 1.0 / _exposure)
	mat.set_shader_parameter("grade", _grade)
	mat.set_shader_parameter("gain", _gain)


func _build_light(mood: Dictionary) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = (mood["sun_color"] as Color).lerp(_land["key"], 0.25 if _night > 0.0 else 0.6)
	sun.light_energy = float(mood["sun_energy"]) * (0.80 if _night > 0.0 else 1.05)
	_sun = sun
	_day = sun.light_energy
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
	rim.layers |= FIGURE_LAYER
	fill.layers |= FIGURE_LAYER
	sun.layers |= FIGURE_LAYER
	add_child(rim)
	_rim = rim

	var sky_mat: ShaderMaterial = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	_set_strip(sky_mat)
	sky_mat.set_shader_parameter("night", _night)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# The shade is as cool as the sky above it.
	env.ambient_light_color = (mood["ambient_color"] as Color).lerp(_land["fill"], 0.85)
	env.ambient_light_energy = float(mood["ambient_energy"]) * 1.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = _exposure
	env.adjustment_enabled = true
	env.adjustment_contrast = float(mood["adjust_contrast"])
	env.adjustment_saturation = float(mood["adjust_saturation"])
	var node: WorldEnvironment = WorldEnvironment.new()
	_air = env
	_ambient = env.ambient_light_energy
	node.environment = env
	add_child(node)


static func _height(x: float, z: float) -> float:
	# Level where the fighters move, gentle swells further out.
	var away: float = smoothstep(1.5, 5.0, absf(z + 0.2)) + smoothstep(3.0, 7.0, absf(x))
	return away * (0.10 * sin(x * 1.1 + z * 0.7) + 0.08 * sin(z * 1.7 - x * 0.6))


## Height of the set at a place: built floors are level, water lies below a bridge.
func _floor(x: float, z: float) -> float:
	var ground: Dictionary = _grounds[0 if x < 0.0 else 1]
	if ground["path"] == "flags":
		return _height(x, z) * 0.0
	var edge: Vector2 = ground["edge"]
	if ground["path"] == "planks":
		if z > edge.x - 0.04 and z < edge.y + 0.04:
			return 0.0
		# Next to land the water begins shallow.
		var ashore: bool = _grounds[1 if x < 0.0 else 0]["path"] != "planks"
		return -0.12 * smoothstep(0.0, 1.0, absf(x)) if ashore else -0.30
	return _height(x, z) * (0.35 if ground["path"] == "water" else 1.0)


func _build_ground() -> void:
	var lip: float = float(_land["lip"])
	if lip != 0.0 and not (_ends_at_lip(0) and _ends_at_lip(1)):
		lip = 0.0
	var rows: PackedFloat32Array = PackedFloat32Array()
	var last: float = lip if lip != 0.0 else -15.0
	# Far enough towards the camera for the shots of the biggest figures.
	var z: float = 9.0
	while z > last + 0.2:
		rows.append(z)
		z -= 0.45 if z > -5.0 else 1.1
	rows.append(last)
	for ground: Dictionary in _grounds:
		if ground["path"] == "planks":
			for at: float in [-0.05, -0.03]:
				rows.append((ground["edge"] as Vector2).x + at)
				rows.append((ground["edge"] as Vector2).y - at)
	rows.sort()
	rows.reverse()
	const COLUMNS: int = 48
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var index: PackedInt32Array = PackedInt32Array()
	var ragged: bool = lip != 0.0 and not (_grounds[0]["path"] == "flags" and _grounds[1]["path"] == "flags")
	for r: int in range(rows.size()):
		# Wider the further away, as wide as any camera sees.
		var half: float = 9.0 + 2.2 * maxf(0.0, -rows[r])
		for c: int in range(COLUMNS + 1):
			var u: float = float(c) / COLUMNS * 2.0 - 1.0
			var at: Vector3 = Vector3(half * (0.45 * u + 0.55 * u * u * u), 0.0, rows[r])
			if ragged and r == rows.size() - 1:
				at.z += 0.16 * sin(at.x * 2.3) + 0.10 * sin(at.x * 5.1 + 1.0)
			at.y = _floor(at.x, at.z)
			points.append(at)
			normals.append(Vector3(_floor(at.x - 0.1, at.z) - _floor(at.x + 0.1, at.z), 0.2, _height(at.x, at.z - 0.1) - _height(at.x, at.z + 0.1)).normalized())
			if r > 0 and c > 0:
				var k: int = r * (COLUMNS + 1) + c
				index.append_array([k - COLUMNS - 2, k - 1, k, k - COLUMNS - 2, k, k - COLUMNS - 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	_set_strip(mat)
	mat.set_shader_parameter("noise_tex", _noise)
	mat.set_shader_parameter("haze", _haze)
	mat.set_shader_parameter("dapple", _land["dapple"])
	mat.set_shader_parameter("melt", (DuelLand.MELT_BRIDGE if _grounds[0]["path"] == "planks" and _grounds[1]["path"] == "planks" else DuelLand.MELT) if lip == 0.0 else Vector2(90.0, 100.0))
	for i: int in range(2):
		var name: String = ["left_", "right_"][i]
		for part: String in ["path", "verge"]:
			mat.set_shader_parameter(name + part, _take(DuelLand.PICTURES % ("ground_" + String(_grounds[i][part]))))
			mat.set_shader_parameter(name + part + "_tint", _plain(_grounds[i][part + "_tint"]))
	var a: Dictionary = _grounds[0]
	var b: Dictionary = _grounds[1]
	mat.set_shader_parameter("repeats", Vector4(a["often"].x, b["often"].x, a["often"].y, b["often"].y))
	mat.set_shader_parameter("edges", Vector4(a["edge"].x, a["edge"].y, b["edge"].x, b["edge"].y))
	mat.set_shader_parameter("ways", Vector4(a["wavy"], b["wavy"], a["mirror"], b["mirror"]))
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _ends_at_lip(side: int) -> bool:
	return _grounds[side]["path"] in ["flags", "stony"]


# ---------------------------------------------------------------------------
# Props
# ---------------------------------------------------------------------------

func _build_scenery(terrain: String, side: int, corner: Node3D) -> void:
	var giant: bool = false
	for line: PackedVector3Array in _wide:
		giant = giant or line[1].y > GIANT_HEAD
	for place: String in ["right", "far", "front_right"] if side > 0 else ["left", "far", "front"]:
		for item: Array in DuelLand.props_of(terrain, place, _distance):
			var spot: Vector2 = Vector2(side * float(item[1]), item[2])
			var turn: float = deg_to_rad(float(item[3])) * (1.0 if place != "far" or side > 0 else -1.0)
			if place.begins_with("front"):
				_place(item[0], spot, turn, item[4], corner)
				continue
			var shape: Vector2 = DuelLand.shape_of(item[0]) * float(item[4])
			# A tower must also clear the archer on the way from the wide shot to the bow.
			# At its depth the extra distance between the fighters spans a little more ground.
			if item[0] == "tower":
				spot.x += side * further[0 if side < 0 else 1] * (1.0 - spot.y / WIDE_SHOT)
			# The palms lean, and their leaves hang down to head height.
			if item[0] == "palm":
				shape.x = 1.4 * float(item[4])
			var broad: bool = item[0] in DuelLand.CALM
			# A giant's head is as high as the crowns of the trees, not beside their trunks.
			var wide_shape: Vector2 = shape
			if giant:
				wide_shape.x = maxf(shape.x * 1.15, _mesh_of(item[0]).get_aabb().size.x * 0.5 * float(item[4]))
			if not broad:
				spot = _clear_place(spot, wide_shape, [])
			var node: Node3D = _place(item[0], spot, turn, item[4], self)
			_movers.append(node)
			var places: PackedVector3Array = []
			# From below an oak's crown can be as close to a head as the trunk.
			var low_shape: Vector2 = wide_shape
			if item[0] == "snow_fir":
				# The loaded lower branches reach towards the lens as well as sideways.
				low_shape.x += _mesh_of(item[0]).get_aabb().size.z * 0.42 * float(item[4])
			elif item[0] in ["oak", "oak_burned"]:
				low_shape.x = _mesh_of(item[0]).get_aabb().size.x * 0.55 * float(item[4])
			elif item[0] == "frozen_tree":
				# From the side the branches nearest the camera stand well clear of the trunk.
				low_shape.x += _mesh_of(item[0]).get_aabb().size.z * 0.5 * float(item[4])
			elif item[0] == "tower":
				low_shape.x *= 1.5
			for lines: Array[PackedVector3Array] in [_left, _right]:
				var low: Vector2 = spot if broad else _clear_place(spot, wide_shape, lines, low_shape)
				places.append(node.position if low == spot else Vector3(low.x, _floor(low.x, low.y) - 0.02 * float(item[4]), low.y))
			_places.append(places)


## Only a cut gives us another chance to dress the set. Leave it there through the glide back and all ordinary blows.
func cut_to(view: int) -> void:
	for i: int in range(_movers.size()):
		_movers[i].position = _places[i][0 if view < 0 else 1]


static func _close_shot(lines: Array[PackedVector3Array]) -> float:
	var farthest: float = 0.0
	for line: PackedVector3Array in lines:
		farthest = maxf(farthest, line[0].z)
	return maxf(CLOSE_SHOT, farthest * CLOSE_SHARE)


## A blow from the left is watched from the left. When it lands the camera stands nearly in the middle and only the one
## who is struck is in its way.
static func _view_of(line: PackedVector3Array, close: float) -> int:
	if line[0].z > close:
		return 0
	return int(signf(line[0].x if absf(line[0].x) > 0.5 else -line[1].x))


## The nearest place outwards or further back where the prop is behind no head.
func _clear_place(spot: Vector2, shape: Vector2, low: Array[PackedVector3Array], low_shape: Vector2 = Vector2.ZERO) -> Vector2:
	var best: Vector2 = spot
	var least: float = INF
	for step: int in range(STEPS_ASIDE):
		for way: Vector2 in [Vector2(signf(spot.x), 0.0), Vector2(signf(spot.x) * 0.7, -0.7), Vector2(0.0, -1.0)]:
			var here: Vector2 = spot + way * float(step) * 0.20
			var bad: float = maxf(_behind_heads(here, shape, _wide), _behind_heads(here, low_shape, low, true))
			if bad < least:
				least = bad
				best = here
			if bad <= 0.02:
				return here
	return best


func _place(prop: String, spot: Vector2, turn: float, size: float, parent: Node3D) -> Node3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _mesh_of(prop)
	node.material_override = _material_of(prop)
	node.position = Vector3(spot.x, _floor(spot.x, spot.y) - 0.02 * size, spot.y)
	node.rotation.y = turn
	node.scale = Vector3.ONE * size
	parent.add_child(node)
	if prop == "banner_wall":
		node.position.y = 0.80
		return node
	_add_shade(node, DuelLand.shape_of(prop).x)
	if prop == "brazier":
		_add_flame(node, 0.66, 0.46, true)
	elif prop == "embers":
		_add_flame(node, 0.04, 0.34, false)
	return node


static func _mesh_of(prop: String) -> Mesh:
	var key: String = "mesh " + prop
	if _shelf.has(key):
		_next_shelf[key] = _shelf[key]
	if not _next_shelf.has(key):
		var model: Node = (load(DuelLand.model_path(prop)) as PackedScene).instantiate()
		var found: MeshInstance3D = model as MeshInstance3D
		if found == null:
			found = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_next_shelf[key] = found.mesh
		model.free()
	return _next_shelf[key]


func _material_of(prop: String) -> ShaderMaterial:
	var picture: String = DuelLand.picture_path(prop)
	if _materials.has(picture):
		return _materials[picture]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PROP_SHADER
	mat.set_shader_parameter("tuft", prop in ["grass", "flower", "fern"])
	_set_strip(mat)
	mat.set_shader_parameter("haze", _haze)
	if ResourceLoader.exists(picture):
		mat.set_shader_parameter("picture", _take(picture))
	var model: String = DuelLand.model_of(prop)
	if model in DuelLand.WITH_BUMP:
		mat.set_shader_parameter("bump", _take(DuelLand.MODELS % (model + "_n.png")))
		mat.set_shader_parameter("bumpy", 1.0)
	mat.set_shader_parameter("tint", _plain(DuelLand.TINTS.get(picture.get_file().get_basename(), Color.WHITE)))
	mat.set_shader_parameter("veil", Vector3(6.5, 18.0, 0.42))
	_materials[picture] = mat
	return mat


func _add_flame(under: Node3D, height: float, size: float, lamp: bool) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	mat.set_shader_parameter("noise_tex", _noise)
	mat.set_shader_parameter("beat", _rng.randf() * 7.0)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = quad
	node.material_override = mat
	node.position.y = height
	node.scale = Vector3.ONE * size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(node)
	if lamp:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.28)
		light.light_energy = 0.30 + 0.9 * _night
		light.omni_range = 1.3
		light.position = Vector3(0.0, height + 0.3, 0.3)
		light.light_cull_mask = ~FIGURE_LAYER
		under.add_child(light)


## A soft dark patch where a prop touches the ground.
func _add_shade(under: Node3D, radius: float) -> void:
	if _shade == null:
		var shader: Shader = Shader.new()
		shader.code = SHADE_SHADER
		_shade = ShaderMaterial.new()
		_shade.shader = shader
		_shade.render_priority = -1
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(3.0, 2.2) * radius
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = quad
	node.material_override = _shade
	node.position = Vector3(0.0, 0.032 / under.scale.x, 0.0) + (Vector3(0.12, 0.0, 0.0) * radius).rotated(Vector3.UP, -under.rotation.y)
	node.rotation.y = -under.rotation.y
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(node)


## How badly something at `spot` gets behind a head. Zero is clear. One reaches the centre of a head.
## `shape`: half its width at the height of heads, and its height.
func _behind_heads(spot: Vector2, shape: Vector2, lines: Array[PackedVector3Array], sweep: bool = false) -> float:
	var bad: float = 0.0
	var top: float = _floor(spot.x, spot.y) + shape.y
	for line: PackedVector3Array in lines:
		var eye: Vector3 = line[0]
		var far: float = (spot.y - eye.z) / minf(line[1].z - eye.z, -0.1)
		var at: Vector3 = eye + (line[1] - eye) * far
		if top < at.y - 0.16 * far:
			continue
		# A head and the hair around it are about 0.4 m wide.
		var room: float = shape.x + 0.2 * far
		# A tree between two clear views still crosses a head on the way back. Keep it outside the whole turn.
		var gap: float = signf(spot.x) * (spot.x - at.x) if sweep and shape.y > 1.5 else absf(spot.x - at.x)
		bad = maxf(bad, 1.0 - gap / room)
	return bad


# ---------------------------------------------------------------------------
# Small things: grass, flowers, pebbles, shade
# ---------------------------------------------------------------------------

## Colours of the blades: dark and light end, by painted distance.
const BLADES: Dictionary = {
	"green": [Color(0.55, 0.72, 0.16), Color(0.78, 0.88, 0.30)], "castle": [Color(0.50, 0.64, 0.18), Color(0.70, 0.78, 0.28)], "mountain": [Color(0.52, 0.65, 0.18), Color(0.76, 0.80, 0.30)],
	"burned": [Color(0.16, 0.13, 0.12), Color(0.52, 0.34, 0.20)], "desert": [Color(0.72, 0.52, 0.18), Color(0.88, 0.70, 0.30)], "snow": [Color(0.60, 0.70, 0.80), Color(0.85, 0.90, 0.98)],
}


## The corners in front lie in the half shade of something outside the picture.
const CORNER_SHADE: Color = Color(0.80, 0.82, 0.88)


func _build_growth(side: int, corner: Node3D) -> void:
	var ground: Dictionary = _grounds[0 if side < 0 else 1]
	var lush: float = ground["grass"]
	var edge: Vector2 = ground["edge"]
	var built: bool = ground["path"] == "flags"
	var back: float = edge.x if edge.x > -20.0 else (float(_land["lip"]) if float(_land["lip"]) != 0.0 else -3.0)
	var near: Array[Transform3D] = []
	var here: Array[Transform3D] = []
	if lush > 0.0:
		# Along the far edge of the path, thinner towards the meadow; in tufts between the slabs of a floor.
		for i: int in range(int(80 * lush)):
			var deep: float = back - 0.12 - 0.95 * _rng.randf() * _rng.randf()
			if built or edge.x < -20.0:
				deep = back + 0.10 + 0.30 * _rng.randf() if i % 3 != 0 else _rng.randf_range(back + 0.3, -1.2)
			here.append(_tuft(side * _rng.randf_range(0.0, 7.0), deep, 0.75, 1.15))
		if not built:
			for i: int in range(int(34 * lush)):
				here.append(_tuft(side * _rng.randf_range(0.2, 8.0), _rng.randf_range(minf(back - 1.0, -2.4), -5.8), 0.8, 1.2) if float(_land["lip"]) == 0.0 else _tuft(side * _rng.randf_range(2.0, 6.0), _rng.randf_range(back + 0.2, -1.2), 0.8, 1.3))
			# The corner in front.
			var shore: float = 0.35 if ground["path"] == "water" else 0.0
			for i: int in range(int(110 * lush)):
				var deep: float = _rng.randf_range(0.95 + 2.0 * shore, 2.35)
				var out: float = 1.18 + shore + 0.30 * maxf(0.0, 1.9 - deep) + absf(_rng.randfn(0.0, 0.52))
				near.append(_tuft(side * out, deep, 0.7, 1.15))
	var tones: Array = BLADES[_distance]
	_scatter("grass", here, tones[0], tones[1], self)
	_scatter("grass", near, _times(tones[0], CORNER_SHADE), _times(tones[1], CORNER_SHADE), corner)
	if _distance in ["green", "castle", "mountain"] and lush > 0.3:
		for patch: int in range(2):
			var bloom: Array[Transform3D] = []
			var tone: Color = [Color(1.0, 1.0, 1.0), Color(1.0, 0.86, 0.22)][patch]
			for bed: int in range(4):
				var mid: Vector2 = Vector2(side * _rng.randf_range(1.0, 5.0), _rng.randf_range(minf(back, -1.4) - 1.6, minf(back, -1.4) - 0.3) if float(_land["lip"]) == 0.0 else _rng.randf_range(back + 0.2, -1.4))
				for i: int in range(6 if patch == 0 else 3):
					bloom.append(_tuft(mid.x + _rng.randfn(0.0, 0.30), mid.y + _rng.randfn(0.0, 0.14), 0.9, 1.3))
			_scatter("flower", bloom, tone, tone, self)
			var close: Array[Transform3D] = []
			for i: int in range(4):
				close.append(_tuft(side * _rng.randf_range(1.35, 1.75), _rng.randf_range(1.55, 2.05) + (0.6 if ground["path"] == "water" else 0.0), 1.1, 1.4))
			_scatter("flower", close, tone, tone, corner)
	# Pebbles everywhere, flat stones in the dirt of the high road.
	var stones: Array[Transform3D] = []
	var grain: Color = {"desert": Color(0.98, 0.66, 0.50), "snow": Color(0.62, 0.70, 0.90), "burned": Color(0.42, 0.38, 0.40)}.get(_distance, Color.WHITE)
	for i: int in range(9 if ground["path"] in ["earth", "stony", "sand"] else 3):
		var at: Vector2 = Vector2(side * _rng.randf_range(0.2, 3.4), _rng.randf_range(maxf(back, -2.4), 1.6))
		if absf(at.y) > 0.62 or absf(at.x) > 2.4:
			stones.append(_tuft(at.x, at.y, 0.35, 1.0))
	if ground["path"] not in ["planks", "water", "ice", "snow"]:
		_scatter("pebble", stones, grain, grain, self)
	if ground["path"] == "stony":
		var slabs: Array[Transform3D] = []
		for at: Vector2 in [Vector2(1.55, -0.95), Vector2(2.0, -0.72), Vector2(0.55, -1.45), Vector2(2.5, 0.15), Vector2(1.75, 0.95), Vector2(0.62, 1.05), Vector2(1.15, 1.45), Vector2(0.15, 1.75)]:
			var slab: Transform3D = _tuft(side * at.x + _rng.randfn(0.0, 0.12), at.y + _rng.randfn(0.0, 0.06), 0.55, 1.05)
			slabs.append(slab.translated(Vector3(0.0, -0.014 * slab.basis.get_scale().y, 0.0)))
		_scatter("slab", slabs, Color(0.86, 0.80, 0.76), Color(0.98, 0.93, 0.90), self)


func _tuft(x: float, z: float, small: float, large: float) -> Transform3D:
	var size: float = _rng.randf_range(small, large)
	return Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * size), Vector3(x, _floor(x, z) - 0.004, z))


func _scatter(prop: String, places: Array[Transform3D], dark: Color, light: Color, parent: Node3D) -> void:
	if places.is_empty():
		return
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _mesh_of(prop)
	many.instance_count = places.size()
	for i: int in range(places.size()):
		many.set_instance_transform(i, places[i])
		many.set_instance_color(i, Color(dark.lerp(light, _rng.randf()).srgb_to_linear(), 1.0))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _material_of(prop)
	if prop == "grass" or prop == "flower":
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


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


func move_ring(index: int, under: Vector3, lift: float, wide: float = 1.0) -> void:
	var node: MeshInstance3D = _rings[index]
	node.position = Vector3(under.x, 0.006 + index * 0.001, under.z)
	node.scale = Vector3(wide, 1.0, wide)
	(node.material_override as ShaderMaterial).set_shader_parameter("strength", clampf(1.0 - lift * 2.2, 0.15, 1.0))


## Critical show: on release the original map light and breeze return exactly.
func breathe(amount: float) -> void:
	if amount == _gather:
		return
	_gather = amount
	_rim.light_energy = 0.75 + 1.85 * amount
	_sun.light_energy = _day * (1.0 - 0.83 * amount)
	_air.ambient_light_energy = _ambient * (1.0 - 0.65 * amount)
	(_air.sky.sky_material as ShaderMaterial).set_shader_parameter("strip_light", (1.0 - 0.84 * amount) / _exposure)
	for mat: ShaderMaterial in _materials.values():
		mat.set_shader_parameter("wind", 0.02 * (1.0 - amount))
