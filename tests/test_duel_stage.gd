extends RefCounted
## Headless checks of the set a 3D duel is fought on: every terrain has a set of its own in every land, all pictures and
## models are there, the set stays light enough, and nothing grows out of a head.

const NEEDS_TREE: bool = true
const MOST_TRIANGLES: int = 60000
const LANDS: Array[String] = ["plains", "citadel", "highland", "desert", "frost", "ember", "dusk"]
## Where the fighters stand, step and fall.
const ARENA: AABB = AABB(Vector3(-1.75, 0.03, -0.75), Vector3(3.5, 1.2, 1.5))
const PICTURE_SIZES: Array[int] = [128, 256, 512, 768, 1024, 2048]


func run_tests(ctx: TestContext) -> void:
	ctx.run_case("all pictures and models are there", func() -> void: _test_files(ctx))
	ctx.run_case("the land is known from its mood", func() -> void: _test_lands(ctx))
	ctx.run_case("sight lines planned before the cards are in place", func() -> void: _test_early_plan(ctx))
	ctx.run_case("low and wide shots are told apart", func() -> void: _test_kinds_of_shots(ctx))
	ctx.run_case("every terrain in every land", func() -> void: _test_sets(ctx))
	ctx.run_case("the set stands still throughout a fight", func() -> void: _test_still(ctx))


## Every prop, ground and distance the tables name exists, in a size the card can take.
func _test_files(ctx: TestContext) -> void:
	var pictures: Dictionary = {}
	for distance: String in DuelLand.DISTANCES:
		pictures[DuelLand.PICTURES % ("distance_" + distance)] = true
		for terrain: String in DuelLand.SETS:
			ctx.assert_true(DuelLand.GROUNDS.has(terrain), "%s has a ground" % terrain)
			var ground: Dictionary = DuelLand.ground_of(terrain, distance)
			pictures[DuelLand.PICTURES % ("ground_" + String(ground["path"]))] = true
			pictures[DuelLand.PICTURES % ("ground_" + String(ground["verge"]))] = true
			for place: String in DuelLand.PLACES:
				for item: Array in DuelLand.props_of(terrain, place, distance):
					ctx.assert_true(ResourceLoader.exists(DuelLand.model_path(item[0])), "%s: model of %s" % [terrain, item[0]])
					ctx.assert_true(DuelLand.SHAPES.has(DuelLand.model_of(item[0])), "%s has a size" % item[0])
					pictures[DuelLand.picture_path(item[0])] = true
	for prop: String in DuelLand.WITH_BUMP:
		pictures[DuelLand.MODELS % (prop + "_n.png")] = true
	for path: String in pictures:
		ctx.assert_true(ResourceLoader.exists(path), "%s exists" % path)
		if not ResourceLoader.exists(path):
			continue
		var size: Vector2 = (load(path) as Texture2D).get_size()
		ctx.assert_true(int(size.x) in PICTURE_SIZES and int(size.y) in PICTURE_SIZES, "%s is %s" % [path, size])


## The land is known again from the board's own moods.
func _test_lands(ctx: TestContext) -> void:
	var board: BoardView = BoardView.new()
	for biome: String in LANDS:
		var mood: Dictionary = board._get_biome_mood(biome).duplicate()
		mood.erase("biome")
		ctx.assert_eq(DuelLand.biome_of(mood), biome, "Mood of %s" % biome)
	board.free()


## In the game the set is planned before the cards have found their place.
func _test_early_plan(ctx: TestContext) -> void:
	ctx.assert_eq(DuelTheatre.floor_under(0.0), DuelCamera.USUAL_FLOOR, "cards that lie at the top are not in their place yet")
	ctx.assert_eq(DuelTheatre.floor_under(0.74), 0.74, "cards in their place count")
	ctx.assert_eq(DuelTheatre.floor_under(1.3), 1.0, "cards below the picture leave all of it")


## A tall fighter sends every camera further back; the stage still has to tell the low shots from the wide ones.
func _test_kinds_of_shots(ctx: TestContext) -> void:
	for foe: String in ["rowan", "brigand_1", "ice_king"]:
		var lines: Array[PackedVector3Array] = _sight_lines(foe)
		var close: float = DuelStage._close_shot(lines)
		var kinds: Dictionary = {-1: 0, 0: 0, 1: 0}
		for line: PackedVector3Array in lines:
			kinds[DuelStage._view_of(line, close)] += 1
		ctx.assert_eq(kinds, {-1: 5, 0: 10, 1: 5}, "Shots against %s" % foe)


func _test_sets(ctx: TestContext) -> void:
	var board: BoardView = BoardView.new()
	var lines: Array[PackedVector3Array] = _sight_lines()
	var terrains: Array = DuelLand.SETS.keys()
	for i: int in range(terrains.size()):
		for biome: String in LANDS:
			# On its own at home, next to every other terrain somewhere.
			var other: String = terrains[i] if biome == "plains" else terrains[(i + 1 + LANDS.find(biome)) % terrains.size()]
			_check_set(ctx, terrains[i], other, biome, board._get_biome_mood(biome), lines)
	# The biggest one stands among the crowns of the trees.
	var among_crowns: Array[PackedVector3Array] = _sight_lines("ice_king")
	for i: int in range(terrains.size()):
		_check_set(ctx, terrains[i], terrains[(i + 7) % terrains.size()], "frost", board._get_biome_mood("frost"), among_crowns)
	board.free()


## The real ones: from every place the camera of a duel goes to, past both heads.
func _sight_lines(foe: String = "brigand_1") -> Array[PackedVector3Array]:
	var theatre: DuelTheatre = DuelTheatre.new()
	theatre.size = Vector2(1920, 1080)
	var fighters: Array[Dictionary] = [
		{"model": "rowan", "faction": "player", "style": DuelClips.SWORD, "terrain": "road"},
		{"model": foe, "faction": "enemy", "style": DuelClips.AXE, "terrain": "road"},
	]
	theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0)
	var lines: Array[PackedVector3Array] = theatre._sight_lines()
	theatre.close()
	theatre.free()
	return lines


func _check_set(ctx: TestContext, left: String, right: String, biome: String, mood: Dictionary, lines: Array[PackedVector3Array]) -> void:
	var name: String = "%s/%s in %s" % [left, right, biome]
	var stage: DuelStage = DuelStage.new()
	stage.build(left, right, mood, hash(left + right), lines)
	var triangles: int = 0
	for node: Node in stage.find_children("*", "GeometryInstance3D", true, false):
		if node is MultiMeshInstance3D:
			var many: MultiMesh = (node as MultiMeshInstance3D).multimesh
			triangles += _triangles(many.mesh) * many.instance_count
		else:
			triangles += _triangles((node as MeshInstance3D).mesh)
	ctx.assert_true(stage._movers.size() >= 4, "%s has %d props" % [name, stage._movers.size()])
	ctx.assert_true(triangles < MOST_TRIANGLES, "%s has %d triangles" % [name, triangles])
	var close: float = DuelStage._close_shot(lines)
	for view: int in [0, -1, 1]:
		if view != 0:
			stage.cut_to(view)
		for line: PackedVector3Array in lines:
			if DuelStage._view_of(line, close) in [0, view]:
				_check_view(ctx, stage, line, name)
	stage.free()


func _check_view(ctx: TestContext, stage: DuelStage, line: PackedVector3Array, name: String) -> void:
	var way: Vector3 = (line[1] - line[0]).normalized()
	for prop: Node3D in stage._movers:
		var one: MeshInstance3D = prop as MeshInstance3D
		var box: AABB = one.transform * one.mesh.get_aabb()
		# Nobody stands or steps inside a prop.
		if box.intersects(ARENA):
			ctx.assert_false(_any_corner(one, func(at: Vector3) -> bool: return ARENA.has_point(at)), "%s: %s is where they fight" % [name, box])
		if box.grow(0.1).intersects_segment(line[1], line[1] + way * 30.0) != null and not _is_calm(one):
			ctx.assert_false(_any_corner(one, func(at: Vector3) -> bool: return _is_behind(at, line)), "%s: %s stands behind a head, seen from %s" % [name, box, line[0]])


func _is_calm(prop: MeshInstance3D) -> bool:
	for name: String in DuelLand.CALM:
		if DuelStage._mesh_of(name) == prop.mesh:
			return true
	return false


## In the picture this point is covered by the head, 0.2 m wide.
func _is_behind(at: Vector3, line: PackedVector3Array) -> bool:
	var far: float = (at.z - line[0].z) / (line[1].z - line[0].z)
	return far > 1.0 and at.distance_to(line[0].lerp(line[1], far)) < 0.10 * far


func _any_corner(prop: MeshInstance3D, found: Callable) -> bool:
	for surface: int in range(prop.mesh.get_surface_count()):
		for at: Vector3 in prop.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if found.call(prop.transform * at):
				return true
	return false


func _triangles(mesh: Mesh) -> int:
	var sum: int = 0
	for surface: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		sum += (index.size() if index != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return sum


## Play both kinds of blow, including the whole way back from the low camera.
func _fight(theatre: DuelTheatre, done: Array[bool]) -> void:
	await theatre.intro()
	await theatre.strike(true, "hit", false, false, 7, func() -> void: pass)
	await theatre.strike(false, "hit", true, false, 12, func() -> void: pass)
	await theatre.rest(1.0)
	await theatre.outro(theatre)
	done[0] = true


## Only the two discs belong to the fighters. Include the corners and everything under them.
func _snapshot(stage: DuelStage) -> Dictionary:
	var places: Dictionary = {stage: [stage.global_transform, stage.visible]}
	for node: Node3D in stage.find_children("*", "Node3D", true, false):
		if not node is MeshInstance3D or node not in stage._rings:
			places[node] = [node.global_transform, node.visible]
			if node is MultiMeshInstance3D:
				var many: MultiMesh = (node as MultiMeshInstance3D).multimesh
				places[many] = [many.visible_instance_count, many.buffer]
	return places


func _test_still(ctx: TestContext) -> void:
	var theatre: DuelTheatre = DuelTheatre.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
	theatre.set_anchors_preset(Control.PRESET_TOP_LEFT)
	theatre.size = Vector2(1280, 720)
	var fighters: Array[Dictionary] = [
		{"model": "rowan", "faction": "player", "style": DuelClips.SWORD, "terrain": "road"},
		{"model": "brigand_1", "faction": "enemy", "style": DuelClips.AXE, "terrain": "forest"},
	]
	theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0)
	var done: Array[bool] = [false]
	_fight(theatre, done)
	var first: Dictionary = {}
	var low: bool = false
	var changed: int = -1
	for frame: int in range(600):
		theatre._process(1.0 / 60.0)
		if not theatre._picture.visible:
			continue
		var stage: DuelStage = theatre._stage
		# We advance the theatre by hand, so give the stage its usual turn after the camera.
		if stage.is_processing():
			stage.notification(Node.NOTIFICATION_PROCESS)
		# Only the first frame of this critical is a cut. The opening may also start at 34 degrees.
		var cut: bool = not low and theatre._exchange != null and theatre._exchange.crit and theatre._camera.fov > 33.0
		if first.is_empty() or cut:
			first = _snapshot(stage)
		elif changed == -1 and first != _snapshot(stage):
			changed = frame
		low = low or cut
		if done[0]:
			break
	ctx.assert_true(done[0] and low and theatre._camera.fov < 28.1, "From wide to critical and back")
	ctx.assert_eq(changed, -1, "First frame on which the set moved")
	theatre.close()
	theatre.free()
