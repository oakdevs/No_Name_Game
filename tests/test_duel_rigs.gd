extends RefCounted
## Headless checks of the 3D duel's models and clips: every rig is complete, blows arrive where they should,
## planted feet stay planted, and without a display the combat screen keeps its 2D presentation.

const STEP: float = 1.0 / 120.0
const FRAME: float = 1.0 / 60.0
## The picture the played duels are measured in, and where DuelCamera expects the unit cards if there are none.
const PICTURE: Vector2 = Vector2(1920, 1080)
const CARDS_TOP: float = 842.4
## Every kind of blow, and both sides in both places: [left model, right model, blows]. A blow is
## [left attacks, outcome, critical, lethal]. A model may name its style ("vargan:dragoon"); duels whose models do not
## exist (yet) are left out.
const DUELS: Array[Array] = [
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false]]],
	["rowan", "brigand_1", [[true, "miss", false, false], [false, "hit", true, false]]],
	["rowan", "brigand_1", [[true, "block", false, false], [false, "block", false, false]]],
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "hit", false, true]]],
	["brigand_1", "rowan", [[true, "miss", true, false], [false, "miss", true, false], [true, "hit", true, true]]],
	["brigand_1", "rowan", [[true, "hit", false, false], [false, "hit", false, true]]],
	["cedric", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["cedric", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "cedric", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["thrain", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["thrain", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "thrain", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["vargan:dragoon", "knight_boss:pike", [[true, "hit", false, false], [false, "hit", false, false]]],
	["vargan:dragoon", "knight_boss:pike", [[true, "hit", true, false], [false, "hit", true, false]]],
	["vargan:dragoon", "knight_boss:pike", [[true, "block", false, false], [false, "block", false, false]]],
	["knight_boss:pike", "vargan:dragoon", [[true, "miss", true, false], [false, "miss", true, false], [true, "hit", false, true]]],
	["rhaska:halberd", "boneguard:spear", [[true, "hit", true, false], [false, "hit", true, false]]],
	["rhaska:halberd", "boneguard:spear", [[true, "block", false, false], [false, "block", false, false]]],
	["boneguard:spear", "rhaska:halberd", [[true, "miss", false, false], [false, "miss", true, false], [true, "hit", true, true]]],
	["draven:lantern", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false]]],
	["draven:lantern", "brigand_1", [[true, "miss", false, false], [false, "block", false, false]]],
	["draven:lantern", "brigand_1", [[true, "hit", true, false], [false, "hit", true, true]]],
	["rowan", "knight_boss:pike", [[true, "hit", true, false], [false, "block", false, false]]],
	["rowan", "knight_boss:pike", [[true, "miss", false, false], [false, "miss", false, false], [true, "hit", false, true]]],
	# Two ordinary blows of the same fighter: the second one is another attack.
	["rowan", "brigand_1", [[true, "hit", false, false], [true, "hit", false, false], [false, "hit", false, false], [false, "hit", false, false]]],
	["thrain", "draven:lantern", [[true, "miss", false, false], [true, "block", false, false], [false, "miss", false, false], [false, "hit", false, false]]],
	# A long robe hangs around the legs and must not hold up the body when it falls.
	["oswin", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "block", false, false], [false, "hit", false, true]]],
	["brigand_1", "oswin", [[true, "hit", true, true]]],
	["rowan", "armory_reaver", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "armory_reaver", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["armory_reaver", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "brug_chieftain", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "brug_chieftain", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brug_chieftain", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "orc_warlord", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["orc_warlord", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "trial_reaver", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "trial_reaver", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["trial_reaver", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["ishiro:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["trial_commander:spear", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["draven:lantern", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["garrison_captain:sword", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["citadel_warden:pike", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["gauntlet_champion:pike", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false]]],
	["leona:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "leona:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["knight_boss:pike", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false]]],
	["brigand_1", "knight_boss:pike", [[false, "hit", true, false], [true, "hit", true, false], [false, "block", false, false]]],
	["glacier_castellan:pike", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "glacier_castellan:pike", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["krex:spear", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["brigand_1", "krex:spear", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rattlebones", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "rattlebones", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rattlebones", "rowan", [[true, "miss", false, false], [false, "block", false, false], [false, "hit", true, true]]],
	["boneguard:spear", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["brigand_1", "boneguard:spear", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["bram", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["bram", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "bram", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "dune_duelist:sword", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "dune_duelist:sword", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["dune_duelist:sword", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "crag", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "crag", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["crag", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["trial_sentinel:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["trial_sentinel:sword", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "trial_sentinel:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
]


## One drawn frame of a played duel. Outlines are flattened onto the picture, in pixels.
class _Shot:
	var beat: int = -1
	var falling: bool = false
	## Time since the contact of the running blow.
	var since: float = INF
	var flat: Array[Dictionary] = [{}, {}]
	var lowest: Array[float] = [INF, INF]
	var lowest_part: Array[String] = ["", ""]
	var shoulder: Array[float] = [0.0, 0.0]
	## Where the point of the weapon that is stuck in the ground is, and where it went in.
	var stuck: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hole: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var weapon_tip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## The middle of the blade in the picture.
	var blade: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var bitten: Array[bool] = [false, false]
	var grip: Array[float] = [0.0, 0.0]
	var numbers: Array[Rect2] = []
	## Which of the numbers were already there before the blow began.
	var left_over: bool = false
	## How deep the cape goes into the body beyond the way it rests on it, and into which part.
	var cape_depth: Array[float] = [0.0, 0.0]
	var cape_part: Array[String] = ["", ""]
	## How high the hem of the cape is above the shoulder blades it hangs from (below is negative).
	var hem_rise: Array[float] = [-1.0, -1.0]
	## Outermost points of both feet, on the stage.
	var feet: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var cut: bool = false


## Corners of a cape, moved with the bones as the card does it, to see where the cloth really is.
class _Cape:
	const SAMPLES: int = 160
	var rig: DuelRig = null
	var corners: PackedVector3Array = PackedVector3Array()
	var pulls: Array[Dictionary] = []
	## For every corner: solid part -> how deep it lies in it when nobody moves.
	var rest: Array[Dictionary] = []

	func _init(of: DuelRig) -> void:
		rig = of
		var names: PackedStringArray = PackedStringArray()
		for i: int in range(rig._mesh.skin.get_bind_count()):
			var bone_name: String = rig._mesh.skin.get_bind_name(i)
			names.append(bone_name if bone_name != "" else rig._skel.get_bone_name(rig._mesh.skin.get_bind_bone(i)))
		var all: Array[Array] = []
		for s: int in range(rig._mesh.mesh.get_surface_count()):
			var arrays: Array = rig._mesh.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / maxi(verts.size(), 1)
			for i: int in range(verts.size()):
				var pull: Dictionary = {}
				var cloth: float = 0.0
				for k: int in range(i * per, i * per + per):
					if weights[k] > 0.0:
						pull[rig._id[names[bones[k]]]] = weights[k]
						cloth += weights[k] if names[bones[k]].begins_with("cape_") else 0.0
				if cloth > 0.9:
					all.append([verts[i], pull])
		for i: int in range(0, all.size(), maxi(1, all.size() / SAMPLES)):
			var deep: Dictionary = {}
			for solid: DuelRig._Solid in rig._solids:
				deep[solid.bone] = minf(0.0, rig._distance(solid, rig._rest[solid.bone].affine_inverse() * (all[i][0] as Vector3)))
			corners.append(all[i][0])
			pulls.append(all[i][1])
			rest.append(deep)

	func measure(shot: _Shot, who: int) -> void:
		if corners.is_empty():
			return
		var moved: Dictionary = {}
		for pull: Dictionary in pulls:
			for b: int in pull:
				if not moved.has(b):
					moved[b] = rig._xf[b] * rig._rest[b].affine_inverse()
		var inverse: Dictionary = {}
		for solid: DuelRig._Solid in rig._solids:
			if not solid.is_arm:
				inverse[solid] = rig._xf[solid.bone].affine_inverse()
		for i: int in range(corners.size()):
			var at: Vector3 = Vector3.ZERO
			for b: int in pulls[i]:
				at += (moved[b] as Transform3D * corners[i]) * float(pulls[i][b])
			for solid: DuelRig._Solid in inverse:
				var q: Vector3 = inverse[solid] as Transform3D * at
				if solid.box.has_point(q):
					var deep: float = float(rest[i][solid.bone]) - rig._distance(solid, q)
					if deep > shot.cape_depth[who]:
						shot.cape_depth[who] = deep
						shot.cape_part[who] = rig._skel.get_bone_name(solid.bone)
		var last: int = 0
		while rig.has_bone("cape_l_%d" % (last + 1)):
			last += 1
		shot.hem_rise[who] = maxf(rig.bone_position("cape_l_%d" % last).y - rig.bone_position("cape_l_0").y, rig.bone_position("cape_r_%d" % last).y - rig.bone_position("cape_r_0").y)


## Plays a whole duel in a real DuelTheatre, frame by frame, without drawing anything.
class _Play:
	const PARTS: Array[String] = ["weapon", "shield", "head", "chest", "hips", "hand_l", "hand_r", "foot_l", "foot_r"]
	const BODY: Array[String] = ["head", "chest", "hips", "foot_l", "foot_r"]
	var shots: Array[_Shot] = []
	var styles: Array[String] = []
	var caped: Array[bool] = []
	var theatre: DuelTheatre = DuelTheatre.new()
	var blade_width: Array[float] = []
	var _capes: Array[_Cape] = []
	var _beat: int = -1
	var _falling: bool = false
	var _done: bool = false

	static func model_of(who: String) -> String:
		return who.get_slice(":", 0)

	static func style_of(who: String) -> String:
		if who.contains(":"):
			return who.get_slice(":", 1)
		return DuelClips.SWORD if who in ["rowan", "cedric"] else DuelClips.AXE

	func run(duel: Array) -> void:
		start(duel)
		_perform(duel[2])
		while not _done and shots.size() < 1500:
			step()
		theatre.close()
		theatre.free()

	func start(duel: Array) -> void:
		theatre.set_anchors_preset(Control.PRESET_TOP_LEFT)
		theatre.size = PICTURE
		var fighters: Array[Dictionary] = []
		for i: int in range(2):
			fighters.append({"model": model_of(duel[i]), "faction": "enemy" if model_of(duel[i]) in ["brigand_1", "armory_reaver", "brug_chieftain", "orc_warlord", "trial_reaver"] else "player", "style": style_of(duel[i]), "terrain": "road"})
		theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0)
		for actor: DuelActor in theatre._actors:
			blade_width.append(actor.rig.blade_width)
			styles.append(actor.style)
			caped.append(actor.rig.has_bone("cape_l_0"))
			_capes.append(_Cape.new(actor.rig))

	func step() -> void:
		var eye: Vector3 = theatre._camera._eye
		theatre._process(FRAME)
		var shot: _Shot = _look()
		shot.cut = eye.distance_to(theatre._camera._eye) > 0.5
		shots.append(shot)

	func _perform(blows: Array) -> void:
		await theatre.intro()
		for blow: Array in blows:
			_beat += 1
			await theatre.strike(blow[0], blow[1], blow[2], blow[3], 7, func() -> void: _falling = _falling or bool(blow[3]))
			if blow[3]:
				await theatre.collapse(not blow[0])
				await theatre.finish(not blow[0])
		_done = true

	func _look() -> _Shot:
		var shot: _Shot = _Shot.new()
		shot.beat = _beat
		shot.falling = _falling
		if theatre._exchange != null:
			shot.since = theatre._exchange.time() - theatre._exchange.contact
		for i: int in range(2):
			var actor: DuelActor = theatre._actors[i]
			for part: String in PARTS:
				if not actor.rig.has_bone(part):
					continue
				var on_picture: PackedVector2Array = PackedVector2Array()
				for q: Vector3 in actor.outline([part]):
					on_picture.append(theatre._camera.picture_position(q) * PICTURE)
					if q.y < shot.lowest[i]:
						shot.lowest[i] = q.y
						shot.lowest_part[i] = part
				shot.flat[i][part] = Geometry2D.convex_hull(on_picture)
			shot.shoulder[i] = actor.bone("uarm_l").y
			shot.stuck[i] = actor.transform * (actor.rig._xf[actor.rig._id["weapon"]] * actor._pose.plant_on)
			shot.hole[i] = actor.transform * actor._pose.plant_at
			shot.weapon_tip[i] = actor.bone("weapon_tip")
			shot.blade[i] = theatre._camera.picture_position(actor.bone("weapon_tip").lerp(actor.bone("weapon_base"), 0.5)) * PICTURE
			shot.bitten[i] = actor._clip != null and actor._clip.moments.has(&"bite") and actor.clip_time() >= actor._clip.time_of(&"bite") and actor.clip_time() <= actor._clip.time_of(&"lift")
			shot.grip[i] = actor.rig.grip_gap(actor._pose)
			shot.feet[i * 2] = actor.outline(["foot_l"])
			shot.feet[i * 2 + 1] = actor.outline(["foot_r"])
			_capes[i].measure(shot, i)
		for number: Dictionary in theatre._shown:
			var box: Control = number["box"]
			var drawn: Vector2 = box.size * box.scale
			shot.numbers.append(Rect2(box.position + box.pivot_offset - drawn * 0.5, drawn))
			shot.left_over = shot.left_over or theatre._real_clock - float(number["since"]) > FRAME * 1.5
		return shot


var _played: Array[_Play] = []
var _cast: Array[Array] = []


## The duels whose fighters have models.
func _duels() -> Array[Array]:
	if _cast.is_empty():
		for duel: Array in DUELS:
			if DuelRig.has_model(_Play.model_of(duel[0])) and DuelRig.has_model(_Play.model_of(duel[1])):
				_cast.append(duel)
	return _cast


func _plays() -> Array[_Play]:
	if _played.is_empty():
		for duel: Array in _duels():
			var play: _Play = _Play.new()
			play.run(duel)
			_played.append(play)
	return _played


static func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return not Geometry2D.intersect_polygons(a, b).is_empty()


## Whether a weapon covers any part of a fighter in the picture, or comes closer than `margin` pixels.
static func _touches(weapon: PackedVector2Array, body: Dictionary, parts: Array[String], margin: float = 0.0) -> bool:
	var blade: PackedVector2Array = weapon
	if margin > 0.0:
		var wide: Array[PackedVector2Array] = Geometry2D.offset_polygon(weapon, margin)
		blade = wide[0] if not wide.is_empty() else weapon
	for part: String in parts:
		if body.has(part) and _overlap(blade, body[part]):
			return true
	return false


func run_tests(t: TestContext) -> void:
	t.run_case("duel_rigs_are_complete", func() -> void: _test_rigs(t))
	t.run_case("duel_blows_reach_the_target", func() -> void: _test_reach(t))
	t.run_case("duel_planted_feet_do_not_slide", func() -> void: _test_feet(t))
	t.run_case("duel_needs_a_display_and_models", func() -> void: _test_fallback(t))
	t.run_case("duel_weapons_stay_in_the_picture", func() -> void: _test_framing(t))
	t.run_case("duel_first_touch_is_the_blow", func() -> void: _test_first_touch(t))
	t.run_case("duel_miss_shows_daylight", func() -> void: _test_daylight(t))
	t.run_case("duel_nothing_goes_under_the_ground", func() -> void: _test_ground(t))
	t.run_case("duel_axe_stops_in_the_ground_and_leaves_from_there", func() -> void: _test_bite(t))
	t.run_case("duel_fallen_do_not_get_up", func() -> void: _test_fall(t))
	t.run_case("duel_numbers_keep_clear", func() -> void: _test_numbers(t))
	t.run_case("duel_setup_stays_hidden", func() -> void: _test_curtain(t))
	t.run_case("duel_capes_hang_and_stay_out_of_the_body", func() -> void: _test_capes(t))
	t.run_case("duel_blocks_stop_clear_of_the_fist", func() -> void: _test_block_spot(t))
	t.run_case("duel_blocks_land_on_the_shield", func() -> void: _test_shields(t))
	t.run_case("duel_numbers_stay_inside_and_end_with_a_cut", func() -> void: _test_number_edges(t))
	t.run_case("duel_feet_on_the_ground_hold_their_place", func() -> void: _test_soles(t))
	t.run_case("duel_the_way_back_is_a_leap", func() -> void: _test_way_back(t))
	t.run_case("duel_faces", func() -> void: _test_faces(t))
	t.run_case("duel_styles_suit_the_weapon", func() -> void: _test_styles(t))
	t.run_case("duel_every_style_meets_every_other", func() -> void: _test_pairings(t))
	t.run_case("duel_models_carry_the_key_of_a_unit", func() -> void: _test_model_keys(t))


## A model under any other name, such as that of a portrait, would never be shown.
func _test_model_keys(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	for file_key: String in _keys():
		# A rider with a sword is the same unit with another weapon.
		var key: String = file_key.trim_suffix(DuelMount.WITH_SWORD)
		var known: bool = registry.get_character_def(key) != null or registry.get_class_def(key) != null
		known = known or ResourceLoader.exists("res://assets/models/units/mini_%s.glb" % key)
		t.assert_true(known, "duel_%s.glb belongs to a character, a class or a figure of the board" % key)


func _keys() -> Array[String]:
	var keys: Array[String] = []
	for file: String in ResourceLoader.list_directory(DuelRig.MODEL_DIR):
		if not file.begins_with("duel_"):
			continue
		if file.ends_with(".glb"):
			keys.append(file.get_basename().trim_prefix("duel_"))
	return keys


func _actor(key: String, style: String, left: bool) -> DuelActor:
	var a: DuelActor = DuelActor.new()
	a.setup(key, "player" if left else "enemy", style, left, DuelTheatre.HOME)
	return a


func _test_rigs(t: TestContext) -> void:
	t.assert_true(_keys().size() > 0, "There are duel models")
	for key: String in _keys():
		var rig: DuelRig = DuelRig.new()
		t.assert_true(rig.setup(key, "player"), "%s loads" % key)
		for bone: String in ["hips", "chest", "head", "foot_l", "foot_r", "hand_l", "hand_r", "weapon", "weapon_tip", "weapon_base"]:
			t.assert_true(rig.has_bone(bone), "%s has %s" % [key, bone])
		rig.free()


func _test_reach(t: TestContext) -> void:
	for pair: Array in [["rowan", "brigand_1"], ["brigand_1", "rowan"], ["cedric", "brigand_1"], ["brigand_1", "cedric"], ["thrain", "brigand_1"], ["brigand_1", "thrain"], ["rowan", "orc_warlord"], ["orc_warlord", "rowan"], ["rowan", "trial_reaver"], ["trial_reaver", "rowan"], ["rowan", "armory_reaver"], ["armory_reaver", "rowan"], ["rowan", "brug_chieftain"], ["brug_chieftain", "rowan"], ["bram", "brigand_1"], ["brigand_1", "bram"], ["rowan", "crag"], ["crag", "rowan"], ["rowan", "dune_duelist:sword"], ["dune_duelist:sword", "rowan"], ["trial_sentinel:sword", "brigand_1"], ["brigand_1", "trial_sentinel:sword"]]:
		var left: bool = _Play.model_of(pair[0]) in ["rowan", "cedric", "thrain", "bram", "trial_sentinel"]
		for crit: bool in [true, false]:
			var a: DuelActor = _actor(_Play.model_of(pair[0]), _Play.style_of(pair[0]), left)
			var b: DuelActor = _actor(_Play.model_of(pair[1]), _Play.style_of(pair[1]), not left)
			var clip: DuelClip = a.fitted_attack(crit, Vector3(b.position.x - a.facing().x * b.rig.body_radius * 0.55, b.bone("chest").y + 0.1, 0.0))
			a.play(clip)
			a.advance(clip.time_of(&"contact"))
			var tip: Vector3 = a.bone("weapon_tip")
			var gap: float = absf(tip.x - b.position.x)
			t.assert_true(gap < 0.45, "%s against %s crit=%s: blade is at the target (%.2f m away)" % [pair[0], pair[1], crit, gap])
			t.assert_true(tip.y > 0.35 and tip.y < 1.3, "%s against %s crit=%s: blade is at body height (%.2f)" % [pair[0], pair[1], crit, tip.y])
			a.free()
			b.free()


func _test_feet(t: TestContext) -> void:
	for style: String in DuelStyles.TABLE:
		var clips: Dictionary = {
			"attack": DuelClips.attack(style, false, 0.6), "critical": DuelClips.attack(style, true, 0.6), "flinch": DuelClips.flinch(style),
			"heavy_hit": DuelClips.heavy_hit(style), "block": DuelClips.block(not DuelStyles.two_hands(style), style), "dodge": DuelClips.dodge(0.1, style),
		}
		for name: String in clips:
			var clip: DuelClip = clips[name]
			var guard: DuelPose = DuelPose.new()
			DuelClips.guard(style, 0.0, guard)
			var before: DuelPose = guard.duplicate_pose()
			var now: DuelPose = DuelPose.new()
			var worst: float = 0.0
			for i: int in range(1, int(clip.length / STEP) + 1):
				clip.sample(float(i) * STEP, guard, guard, now)
				for foot: StringName in [&"foot_l", &"foot_r"]:
					var p: Vector3 = now.get(foot)
					var q: Vector3 = before.get(foot)
					if p.y < 0.001 and q.y < 0.001:
						worst = maxf(worst, Vector2(p.x - q.x, p.z - q.z).length())
				before.copy_from(now)
			t.assert_true(worst < 0.004, "%s %s: a foot on the ground moved %.4f m in one step" % [style, name, worst])


func _test_fallback(t: TestContext) -> void:
	t.assert_true(not DuelRig.has_model("nobody_has_this_name"), "Unknown models are reported as missing")
	var theatre: DuelTheatre = DuelTheatre.new()
	var none: Array[Dictionary] = []
	t.assert_true(not theatre.prepare(none, DuelCasting.PLAIN_MOOD, 1.0), "Without a display the 3D duel declines")
	theatre.free()


func _test_framing(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var least: float = INF
		var over_cards: float = INF
		var shown: int = 0
		for shot: _Shot in _plays()[d].shots:
			if shot.beat < 0:
				continue
			shown += 1
			for i: int in range(2):
				for part: String in shot.flat[i]:
					for q: Vector2 in shot.flat[i][part]:
						least = minf(least, minf(q.y, minf(q.x, PICTURE.x - q.x) * PICTURE.y / PICTURE.x) / PICTURE.y)
						over_cards = minf(over_cards, CARDS_TOP - q.y)
		t.assert_true(shown > 60, "Duel %d was played (%d frames)" % [d, shown])
		t.assert_true(least > 0.045, "Duel %d: everything stays inside the picture, the closest to its edge by %.1f %%" % [d, least * 100.0])
		t.assert_true(over_cards > 24.0, "Duel %d: everything stays above the unit cards by %.0f px" % [d, over_cards])


func _test_first_touch(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var blows: Array = _duels()[d][2]
		for b: int in range(blows.size()):
			var from: int = 0 if blows[b][0] else 1
			var what: String = blows[b][1]
			# Two long shafts cross in the picture as soon as both stand on guard.
			var parts: Array[String] = _Play.BODY if DuelStyles.is_pole(_plays()[d].styles[1 - from]) and what != "block" else _Play.PARTS
			var early: float = 0.0
			var met: bool = false
			var shown: int = 0
			for shot: _Shot in _plays()[d].shots:
				if shot.beat != b:
					continue
				shown += 1
				# Still on guard in the first moments: a long lance may stand before the other weapon in the picture.
				var on_guard: bool = shown <= 3 and DuelStyles.is_pole(_plays()[d].styles[from])
				var touch: bool = _touches(shot.flat[from]["weapon"], shot.flat[1 - from], _Play.BODY if on_guard else parts)
				if touch and shot.since < -0.05:
					early = minf(early, shot.since)
				met = met or touch and absf(shot.since) < 0.02
			t.assert_true(early == 0.0, "Duel %d blow %d: the weapon does not cross the target before it lands (%.2f s early)" % [d, b, -early])
			t.assert_eq(met, what != "miss", "Duel %d blow %d (%s): the weapon meets the target only if it does not miss" % [d, b, what])


func _test_daylight(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var blows: Array = _duels()[d][2]
		for b: int in range(blows.size()):
			if blows[b][1] != "miss":
				continue
			var from: int = 0 if blows[b][0] else 1
			var parts: Array[String] = _Play.BODY if DuelStyles.is_pole(_plays()[d].styles[1 - from]) else _Play.PARTS
			var dark: int = 0
			for shot: _Shot in _plays()[d].shots:
				if shot.beat != b or shot.since > 0.3:
					continue
				var blade: PackedVector2Array = shot.flat[from]["weapon"]
				if _touches(blade, shot.flat[1 - from], parts, 24.0):
					dark += 1
			t.assert_eq(dark, 0, "Duel %d blow %d: light shows between the blade and the one who dodges" % [d, b])


func _test_ground(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var low: float = 0.0
		var part: String = ""
		for shot: _Shot in _plays()[d].shots:
			for i: int in range(2):
				if shot.lowest[i] < low:
					low = shot.lowest[i]
					part = shot.lowest_part[i]
		t.assert_true(low > -0.004, "Duel %d: no body part and no weapon is under the ground (%s, %.3f m)" % [d, part, low])


func _test_bite(t: TestContext) -> void:
	var bites: int = 0
	for d: int in range(_duels().size()):
		for i: int in range(2):
			var before: bool = false
			var moved: float = 0.0
			var grip: float = 0.0
			for shot: _Shot in _plays()[d].shots:
				if shot.bitten[i]:
					bites += 0 if before else 1
					moved = maxf(moved, shot.stuck[i].distance_to(shot.hole[i]))
					grip = maxf(grip, shot.grip[i])
				before = shot.bitten[i]
			t.assert_true(moved < 0.02, "Duel %d: a blade in the ground stays where it went in (moved %.3f m)" % [d, moved])
			t.assert_true(grip < 0.03, "Duel %d: the hand stays on the shaft (%.3f m off)" % [d, grip])
	t.assert_true(bites >= 5, "Axes that swing through end in the ground (%d)" % bites)


## Area a weapon covers of its own fighter's head and chest in the picture, as a share of those.
static func _covered(shot: _Shot, who: int) -> float:
	var over: float = 0.0
	var all: float = 0.0
	for part: String in ["head", "chest"]:
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(shot.flat[who]["weapon"], shot.flat[who][part]):
			over += _area(piece)
		all += _area(shot.flat[who][part])
	return over / maxf(all, 1.0)


static func _area(shape: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(shape.size()):
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return absf(sum) * 0.5


func _test_fall(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var last: Array = (_duels()[d][2] as Array).back()
		if not last[3]:
			continue
		var who: int = 1 if last[0] else 0
		var lowest: float = INF
		var rise: float = 0.0
		var blade_over: int = 0
		var least: float = INF
		var back: float = 0.0
		var down_at: int = -1
		var still_at: int = 0
		var shots: Array[_Shot] = _plays()[d].shots
		var end: _Shot = shots.back()
		for n: int in range(shots.size()):
			var shot: _Shot = shots[n]
			if not shot.falling:
				continue
			# A killing blow lifts them first; from the top on it only goes down.
			if shot.since > 0.14:
				rise = maxf(rise, shot.shoulder[who] - lowest)
				lowest = minf(lowest, shot.shoulder[who])
			if shot.since > 0.10:
				# The shaft may lie in front of the near side all along, but the weapon only ever moves away.
				var covered: float = _covered(shot, who)
				least = minf(least, covered)
				back = maxf(back, covered - least)
				for part: String in ["head", "chest", "hips"]:
					# Thrown through the air they may turn past it for a moment.
					if shot.since > 0.16 and Geometry2D.is_point_in_polygon(shot.blade[who], shot.flat[who][part]):
						blade_over += 1
			if down_at < 0 and shot.shoulder[who] < end.shoulder[who] + 0.03:
				down_at = n
			if shot.weapon_tip[who].distance_to(end.weapon_tip[who]) > 0.02:
				still_at = n + 1
		t.assert_true(rise < 0.05, "Duel %d: the struck one never comes up again (%.3f m)" % [d, rise])
		t.assert_eq(blade_over, 0, "Duel %d: the blade is never in front of the fallen body" % d)
		t.assert_true(back < 0.10, "Duel %d: the weapon does not come back across the body (%.0f %% more covered)" % [d, back * 100.0])
		t.assert_true(end.shoulder[who] < 0.40, "Duel %d: the body ends on the ground (shoulder at %.2f m)" % [d, end.shoulder[who]])
		t.assert_true(still_at - down_at >= 2 and still_at - down_at <= 12, "Duel %d: the weapon settles shortly after the shoulders (%d frames)" % [d, still_at - down_at])


func _test_numbers(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var seen: int = 0
		var covered: int = 0
		for shot: _Shot in _plays()[d].shots:
			for box: Rect2 in shot.numbers:
				seen += 1
				var frame: PackedVector2Array = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
				for i: int in range(2):
					if _overlap(frame, shot.flat[i]["weapon"]) or _overlap(frame, shot.flat[i]["head"]):
						covered += 1
		t.assert_true(seen > 30, "Duel %d shows its numbers" % d)
		t.assert_true(covered <= seen / 20, "Duel %d: numbers hang clear of weapons and heads (%d of %d frames)" % [d, covered, seen])


func _test_curtain(t: TestContext) -> void:
	var play: _Play = _Play.new()
	play.start(DUELS[0])
	play.theatre.intro()
	var hidden: int = 0
	t.assert_true(not play.theatre._furnished, "The set waits until the unit cards have found their place")
	while not play.theatre._picture.visible and hidden < 60:
		play.step()
		hidden += 1
	t.assert_true(hidden >= 3 and hidden < 60, "The first pictures of a new scene stay hidden (%d)" % hidden)
	t.assert_true(play.theatre._curtain.color.a > 0.9, "The curtain is still closed when the picture appears")
	for i: int in range(2):
		var actor: DuelActor = play.theatre._actors[i]
		var ring: Vector3 = play.theatre._stage._rings[i].position
		t.assert_true(ring.distance_to(actor.bone("hips") * Vector3(1, 0, 1)) < 0.25, "A fighter stands on its ring from the first picture on")
	t.assert_true(play.theatre._furnished and not play.theatre._stage._sight_lines.is_empty(), "The set stands when the picture appears")
	play.theatre.close()
	play.theatre.free()
	var view: SubViewport = SubViewport.new()
	var board: BoardView = BoardView.new()
	view.add_child(board)
	t.assert_true(not DuelCasting.mood_of(view).has("biome"), "Without a map no land is named")
	board._weather_biome = "frost"
	t.assert_eq(DuelCasting.mood_of(view).get("biome", ""), "frost", "The land of the map goes to the duel")
	view.free()


func _test_capes(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		for i: int in range(2):
			if not _plays()[d].caped[i]:
				continue
			var worst: float = 0.0
			var part: String = ""
			var inside: int = 0
			var hem: float = -INF
			for shot: _Shot in _plays()[d].shots:
				# On the ground the body lies on its cape.
				if shot.falling:
					continue
				hem = maxf(hem, shot.hem_rise[i])
				inside += 1 if shot.cape_depth[i] > 0.02 else 0
				if shot.cape_depth[i] > worst:
					worst = shot.cape_depth[i]
					part = shot.cape_part[i]
			t.assert_true(worst < 0.07, "Duel %d: the cape never cuts deep into the body (%s, %.3f m)" % [d, part, worst])
			t.assert_true(inside <= 8, "Duel %d: the cape touches the body for a moment at most (%d frames)" % [d, inside])
			t.assert_true(hem < -0.12, "Duel %d: the hem never flies up to the shoulder blades (%.2f m)" % [d, hem])
	# Whatever the cape did, it hangs again soon after the body comes to rest.
	var rig: DuelRig = DuelRig.new()
	rig.setup("rowan", "player")
	var pose: DuelPose = DuelPose.new()
	DuelClips.guard(DuelClips.SWORD, 0.0, pose)
	rig.settle(pose)
	var stand: DuelPose = pose.duplicate_pose()
	var hangs: Vector3 = rig.bone_position("cape_l_5")
	for i: int in range(24):
		var on: float = 0.6 * smoothstep(0.0, 9.0, float(i))
		pose.hips.z = stand.hips.z + on
		pose.foot_l.z = stand.foot_l.z + on
		pose.foot_r.z = stand.foot_r.z + on
		rig.apply(pose, FRAME)
		if i == 8:
			t.assert_true(rig.bone_position("cape_l_5").z < hangs.z + 0.6 - 0.12, "The cape lags behind a quick step")
	for _i: int in range(9):
		rig.apply(pose, FRAME)
	t.assert_true(rig.bone_position("cape_l_5").distance_to(hangs + Vector3(0.0, 0.0, 0.6)) < 0.05, "The cape hangs again 0.4 s after the step (%.3f m off)" % rig.bone_position("cape_l_5").distance_to(hangs + Vector3(0.0, 0.0, 0.6)))
	rig.free()


func _test_block_spot(t: TestContext) -> void:
	for keys: Array in [["rowan", "brigand_1"], ["brigand_1", "brigand_1"]]:
		var a: DuelActor = _actor(keys[0], DuelClips.SWORD if keys[0] == "rowan" else DuelClips.AXE, true)
		var b: DuelActor = _actor(keys[1], DuelClips.AXE, false)
		var plan: DuelExchange = DuelExchange.new(a, b, "block", false, false)
		plan.solve(plan.contact)
		var fist: Vector3 = b.bone("hand_" + b.rig.weapon_side)
		var spots: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a.bone("weapon_base"), a.bone("weapon_tip"), fist, fist + (b.bone("weapon_tip") - b.bone("weapon_base")).normalized() * b.rig.reach * 1.5)
		var above: float = (spots[1] - fist).dot((b.bone("weapon_tip") - b.bone("weapon_base")).normalized())
		t.assert_true(above > 0.15, "%s against %s: the blow is stopped clear of the fist (%.2f m above it)" % [keys[0], keys[1], above])
		t.assert_true(spots[0].distance_to(spots[1]) < 0.14, "%s against %s: weapon meets weapon (%.2f m apart)" % [keys[0], keys[1], spots[0].distance_to(spots[1])])
		a.free()
		b.free()


## On a shield the weapon really arrives: high or low, on the near side or the far one, on tall and on short fighters.
func _test_shields(t: TestContext) -> void:
	for pair: Array in [["orc_warlord", "rowan"], ["trial_reaver", "rowan"], ["armory_reaver", "rowan"], ["brug_chieftain", "rowan"], ["brigand_1", "rowan"], ["cedric", "rowan"], ["thrain", "rowan"], ["brigand_1", "thrain"], ["rowan", "thrain"], ["cedric", "thrain"], ["knight_boss:pike", "rowan"], ["rhaska:halberd", "thrain"], ["crag", "rowan"], ["dune_duelist:sword", "rowan"], ["bram", "dune_duelist:sword"], ["trial_sentinel:sword", "dune_duelist:sword"], ["crag", "trial_sentinel:sword"], ["dune_duelist:sword", "trial_sentinel:sword"]]:
		if not DuelRig.has_model(_Play.model_of(pair[0])):
			continue
		for left: bool in [true, false]:
			for crit: bool in [false, true]:
				var a: DuelActor = _actor(_Play.model_of(pair[0]), _Play.style_of(pair[0]), left)
				var b: DuelActor = _actor(_Play.model_of(pair[1]), _Play.style_of(pair[1]), not left)
				var plan: DuelExchange = DuelExchange.new(a, b, "block", crit, false)
				plan.solve(plan.contact)
				var gap: float = INF
				for q: Vector3 in a.outline(["weapon"]):
					gap = minf(gap, b.rig.distance_to("shield", b.transform.affine_inverse() * q))
				t.assert_true(absf(gap) < 0.07, "%s against the shield of %s, crit=%s: the weapon touches it (%.3f m off)" % [pair[0], pair[1], crit, gap])
				a.free()
				b.free()


func _test_number_edges(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var least: float = INF
		var left_over: int = 0
		for shot: _Shot in _plays()[d].shots:
			for box: Rect2 in shot.numbers:
				least = minf(least, minf(minf(box.position.x, PICTURE.x - box.end.x) / PICTURE.x, minf(box.position.y, PICTURE.y - box.end.y) / PICTURE.y))
			left_over += 1 if shot.cut and shot.left_over else 0
		t.assert_true(least > 0.03, "Duel %d: numbers keep off the edge of the picture (%.1f %%)" % [d, least * 100.0])
		t.assert_eq(left_over, 0, "Duel %d: no number outlives a cut" % d)


func _test_soles(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		for foot: int in range(4):
			var run: float = 0.0
			var worst: float = 0.0
			var before: PackedVector3Array = PackedVector3Array()
			for shot: _Shot in _plays()[d].shots:
				var now: PackedVector3Array = shot.feet[foot]
				var moved: float = INF
				for i: int in range(mini(before.size(), now.size())):
					# A boot may roll, but something of it that touches the ground has to stay where it is.
					if now[i].y < 0.012 and before[i].y < 0.012:
						moved = minf(moved, Vector2(now[i].x - before[i].x, now[i].z - before[i].z).length())
				# Less than a millimetre in a frame is the rounding of the sole.
				run = run + (moved if moved > 0.0008 else 0.0) if moved < INF else 0.0
				worst = maxf(worst, run)
				before = now
			t.assert_true(worst < 0.01, "Duel %d: foot %d does not slide on the ground (%.1f cm)" % [d, foot, worst * 100.0])
			# And one in the air has to be clearly off it before it travels.
			var skim: float = 0.0
			var skimmed: float = 0.0
			before = PackedVector3Array()
			for shot: _Shot in _plays()[d].shots:
				var now: PackedVector3Array = shot.feet[foot]
				var moved: float = INF
				for i: int in range(mini(before.size(), now.size())):
					moved = minf(moved, Vector2(now[i].x - before[i].x, now[i].z - before[i].z).length())
				var low: bool = _lowest(now) < 0.02 and _lowest(before) < 0.02
				skim = skim + (moved if moved > 0.0008 else 0.0) if low and moved < INF else 0.0
				skimmed = maxf(skimmed, skim)
				before = now
			t.assert_true(skimmed < 0.045, "Duel %d: foot %d does not skim the ground (%.1f cm)" % [d, foot, skimmed * 100.0])


## Whoever struck goes back to the starting place in a leap, both boots clearly off the ground at once.
func _test_way_back(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(actor)
	actor.setup("rowan", "player", DuelClips.SWORD, true, 0.8)
	for style: String in [DuelClips.SWORD, DuelClips.AXE, DuelClips.GREATAXE, DuelStyles.PIKE, DuelStyles.SPEAR, DuelStyles.HALBERD, DuelStyles.LANTERN, DuelStyles.DRAGOON]:
		for crit: bool in [false, true]:
			var clip: DuelClip = DuelClips.attack(style, crit, 0.35)
			var pose: DuelPose = DuelPose.new()
			var highest: float = 0.0
			var time: float = clip.time_of(&"contact") + 0.10
			while time < clip.length:
				clip.sample(time, DuelPose.new(), DuelPose.new(), pose)
				highest = maxf(highest, minf(pose.foot_l.y, pose.foot_r.y))
				time += 1.0 / 60.0
			t.assert_true(highest > 0.06, "%s%s: both feet leave the ground on the way back (%.2f m)" % [style, " critical" if crit else "", highest])
	actor.free()


static func _lowest(points: PackedVector3Array) -> float:
	var y: float = INF
	for q: Vector3 in points:
		y = minf(y, q.y)
	return y


func _test_faces(t: TestContext) -> void:
	var rig: DuelRig = DuelRig.new()
	rig.setup("rowan", "player")
	rig.set_face(&"hurt")
	rig.set_face(&"no_such_face")
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	rig._face_count[skin] = 3
	var seen: Array[float] = []
	for face: StringName in [&"effort", &"hurt", &"closed", &"blink", &"normal"]:
		rig.set_face(face)
		seen.append(snappedf(skin.uv1_offset.x * 3.0, 0.01))
	t.assert_eq(seen, [1.0, 2.0, 2.0, 0.0, 0.0] as Array[float], "Three faces: normal, effort, hurt; closed eyes borrow hurt, blinking is left out")
	rig.free()
	for style: String in DuelStyles.TABLE:
		for crit: bool in [false, true]:
			var clip: DuelClip = DuelClips.attack(style, crit, 0.5)
			t.assert_eq(clip.face_at(0.0), &"effort", "The effort shows from the wind-up on")
			t.assert_eq(clip.face_at(clip.time_of(&"contact")), &"effort", "and lasts until the blow has landed")
			t.assert_eq(clip.face_at(clip.length), &"normal", "but not into the guard")
	t.assert_eq(DuelClips.flinch(DuelClips.SWORD).face_at(0.0), &"hurt", "A hit hurts at once")
	t.assert_eq(DuelClips.death(false).face_at(1.0), &"closed", "The fallen close their eyes")


func _test_styles(t: TestContext) -> void:
	t.assert_eq(DuelStyles.named("sword"), DuelStyles.SWORD, "A sword is used like a sword")
	t.assert_eq(DuelStyles.named("lance"), DuelStyles.PIKE, "A lance has its usual style")
	t.assert_eq(DuelStyles.named("lance", "dragoon"), DuelStyles.DRAGOON, "unless a style is asked for")
	t.assert_eq(DuelStyles.named("sword", "dragoon"), DuelStyles.SWORD, "A style for another weapon does not count")
	t.assert_eq(DuelStyles.named("lance", "no_such_style"), DuelStyles.PIKE, "nor does an unknown one")
	t.assert_eq(DuelStyles.named("no_such_weapon"), "", "Weapons without moves are left to the 2D duel")
	t.assert_eq(DuelStyles.fitting(DuelStyles.PIKE, 1.2, true), DuelStyles.SPEAR, "With a shield the lance is used in one hand")
	t.assert_eq(DuelStyles.fitting(DuelStyles.LANTERN, 1.2, false), DuelStyles.PIKE, "Without a lantern in both")
	t.assert_eq(DuelStyles.fitting(DuelStyles.PIKE, 0.5, true), DuelStyles.SWORD, "A model with a short weapon does not thrust with a shaft it has not got")
	t.assert_eq(DuelStyles.fitting(DuelStyles.SWORD, 1.2, false), DuelStyles.PIKE, "nor does a lance cut like a sword")
	for style: String in DuelStyles.TABLE:
		for key: String in ["alone", "paired"]:
			t.assert_true(DuelStyles.TABLE.has(DuelStyles.TABLE[style].get(key, style)), "%s %s is a style" % [style, key])


## Every style against every other from both sides: the blow arrives on the body or is stopped by the guard, a weapon
## held in both hands stays in both, and nothing goes through a body that it should not touch.
func _test_pairings(t: TestContext) -> void:
	var cast: Array[String] = ["rowan", "cedric", "thrain", "brigand_1:greataxe", "orc_warlord:greataxe", "trial_reaver:greataxe", "armory_reaver:greataxe", "brug_chieftain:greataxe", "bram:greataxe", "crag:greataxe", "dune_duelist:sword", "trial_sentinel:sword", "brigand:axe", "vargan:dragoon", "knight_boss:pike", "rhaska:halberd", "boneguard:spear", "rattlebones:sword", "draven:lantern"]
	for one: String in cast:
		for other: String in cast:
			if one == other or not DuelRig.has_model(_Play.model_of(one)) or not DuelRig.has_model(_Play.model_of(other)):
				continue
			for blow: Array in [["hit", false, false], ["hit", true, false], ["block", false, false], ["miss", false, false], ["miss", true, false], ["hit", false, true], ["block", false, true], ["miss", false, true]]:
				var a: DuelActor = _actor(_Play.model_of(one), _Play.style_of(one), true)
				a.other_way = blow[2]
				var b: DuelActor = _actor(_Play.model_of(other), _Play.style_of(other), false)
				_check_pairing(t, a, b, blow[0], blow[1])
				a.free()
				b.free()


func _check_pairing(t: TestContext, a: DuelActor, b: DuelActor, what: String, crit: bool) -> void:
	var name: String = "%s against %s, %s%s" % [a.style, b.style, "critical " if crit else ("second " if a.other_way else ""), what]
	var plan: DuelExchange = DuelExchange.new(a, b, what, crit, false)
	plan.solve(plan.contact)
	if what == "hit":
		var gap: float = INF
		var tip: Vector3 = a.bone("weapon_tip")
		for i: int in range(9):
			var q: Vector3 = tip.lerp(a.bone("weapon_base"), float(i) / 8.0)
			for part: String in ["head", "chest", "hips"]:
				gap = minf(gap, _depth_line(b, part, q))
		t.assert_true(gap < 0.10, "%s: the blade is at the body (%.2f m off)" % [name, gap])
	var off: float = 0.0
	var through: float = 0.0
	var part_hit: String = ""
	for f: int in range(int(plan.length() * 30.0)):
		var time: float = float(f) / 30.0
		plan.solve(time)
		for i: int in range(2):
			var who: DuelActor = a if i == 0 else b
			var line: DuelExchange._Line = plan._attacker_line if i == 0 else plan._target_line
			if DuelStyles.is_pole(who.style) and DuelStyles.two_hands(who.style) and line.pose_at(time).two_hand > 0.98:
				var fist: Vector3 = who.bone("hand_r")
				var way: Vector3 = (who.bone("weapon_tip") - fist).normalized()
				var from: Vector3 = who.bone("hand_l") - fist
				off = maxf(off, (from - way * from.dot(way)).length())
			if i == 0 and time > plan.contact - 0.05 and what != "miss":
				continue
			var foe: DuelActor = b if i == 0 else a
			for k: int in range(9):
				var q: Vector3 = who.bone("weapon_tip").lerp(who.bone("hand_" + who.rig.weapon_side), float(k) / 9.0)
				for part: String in ["head", "chest", "hips"]:
					var deep: float = -_depth_line(foe, part, q)
					if deep > through:
						through = deep
						part_hit = "%s at %.2f of %.2f" % [part, time, plan.contact]
	t.assert_true(off < 0.05, "%s: both hands stay on the shaft (%.2f m off)" % [name, off])
	t.assert_true(through < 0.02, "%s: no weapon goes through the other (%s, %.2f m)" % [name, part_hit, through])


## How far a point is outside the hull of a body part; negative inside.
static func _depth_line(who: DuelActor, part: String, at: Vector3) -> float:
	var b: int = who.rig._id[part]
	for solid: DuelRig._Solid in who.rig._solids:
		if solid.bone == b:
			return who.rig._distance(solid, (who.transform * who.rig._xf[b]).affine_inverse() * at)
	return INF
