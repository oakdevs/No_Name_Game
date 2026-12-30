extends RefCounted
## Headless checks of the mounted fighters: whole duels are played and measured frame by frame. Hooves hold their place
## and stay above the ground, riders keep their seat and their stirrups, weapons and horses do not go through each other,
## and everything stays in the picture.

const NEEDS_TREE: bool = true
const RIGS = preload("res://tests/test_duel_rigs.gd")
const PICTURE: Vector2 = Vector2(1920, 1080)
const CARDS_TOP: float = 842.4
const LEGS: Array[String] = ["fl", "fr", "hl", "hr"]
## [left model, right model, blows, fields between them]; a blow is [left attacks, outcome, critical, lethal].
const DUELS: Array[Array] = [
	["aldric:rider", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false]]],
	["aldric:rider", "brigand_1", [[true, "miss", false, false], [false, "hit", true, false], [true, "hit", true, true]]],
	["aldric:rider", "brigand_1", [[true, "miss", true, false], [false, "block", false, false], [false, "hit", false, true]]],
	["brigand_1", "aldric:rider", [[true, "miss", false, false], [false, "hit", true, false], [true, "hit", true, true]]],
	["rowan", "aldric:rider", [[true, "hit", false, false], [false, "block", false, false], [true, "block", false, false], [false, "hit", false, true]]],
	["rowan", "aldric:rider", [[true, "miss", true, false], [false, "block", true, false], [true, "hit", false, true]]],
	["vargan:dragoon", "aldric:rider", [[true, "hit", false, false], [false, "miss", false, false], [true, "miss", false, false], [false, "hit", false, false]]],
	["aldric:rider", "aldric:rider", [[true, "hit", false, false], [false, "miss", false, false], [true, "block", false, false], [false, "hit", true, true]]],
	["aldric:rider", "aldric:rider", [[true, "miss", true, false], [false, "block", true, false], [true, "hit", false, true]]],
	["cavalier_1:rider", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, true]]],
	["cavalier_1:rider", "paladin:rider", [[true, "hit", false, false], [false, "block", false, false], [true, "miss", false, false], [false, "hit", true, true]]],
	["aldric_sword:rider_sword", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "aldric_sword:rider_sword", [[false, "block", false, false], [true, "hit", false, false], [false, "miss", true, false], [false, "hit", false, true]]],
	["paladin_sword:rider_sword", "cavalier_1:rider", [[true, "hit", false, false], [false, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, true]]],
	["cavalier_1_sword:rider_sword", "paladin_sword:rider_sword", [[true, "miss", true, false], [false, "block", true, false], [true, "hit", false, true]]],
	# People on foot who jump up to a rider, and blocked blows with their short way home.
	["rowan", "cavalier_1:rider", [[true, "hit", false, false], [true, "hit", true, false], [false, "hit", true, false], [false, "block", true, false], [true, "miss", true, false]]],
	["draven:lantern", "cavalier_1:rider", [[true, "block", false, false], [true, "hit", true, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["cavalier_1:rider", "citadel_warden:pike", [[true, "block", false, false], [false, "hit", true, false], [false, "miss", false, false], [false, "hit", false, true]]],
	["cavalier_1_sword:rider_sword", "aldric:rider", [[true, "block", false, false], [true, "hit", true, false], [true, "miss", false, false], [false, "hit", false, true]]],
	["cavalier_1_sword:rider_sword", "corvin:sword", [[true, "block", true, false], [false, "hit", true, false], [true, "hit", false, true]]],
	["archer_1:bow", "aldric:rider", [[true, "hit", false, false], [true, "block", false, false], [true, "miss", false, false], [true, "hit", true, false]], 2],
	["aldric:rider", "talia:shortbow", [[false, "miss", true, false], [false, "hit", false, false], [false, "hit", true, true]], 3],
	["aldric:rider", "lyra:bow", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, true]]],
	["archer_1:bow", "paladin_sword:rider_sword", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, true]], 2],
	["lyra:bow", "cavalier_1_sword:rider_sword", [[false, "hit", false, false], [false, "miss", false, false], [false, "block", false, false], [false, "hit", true, true]]],
]


## The room a part takes up, as its extent in many directions: cheap to ask how deep a point lies in it.
class _Room:
	const DIRECTIONS: int = 48
	static var _ways: PackedVector3Array = PackedVector3Array()
	var reach: PackedFloat32Array = PackedFloat32Array()

	func _init(points: PackedVector3Array) -> void:
		if _ways.is_empty():
			for i: int in range(DIRECTIONS):
				var y: float = 1.0 - 2.0 * (float(i) + 0.5) / float(DIRECTIONS)
				var turn: float = float(i) * PI * (3.0 - sqrt(5.0))
				_ways.append(Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y)))
		for d: Vector3 in _ways:
			var most: float = -INF
			for q: Vector3 in points:
				most = maxf(most, q.dot(d))
			reach.append(most)

	func depth(q: Vector3) -> float:
		var least: float = INF
		for i: int in range(DIRECTIONS):
			least = minf(least, reach[i] - q.dot(_ways[i]))
			if least <= 0.0:
				return 0.0
		return least


## What the mounts did in one frame.
class _Look:
	## Of every hoof that carries weight: its toe and its middle. It may roll over the one or turn on the other.
	var toes: Array[Dictionary] = [{}, {}]
	var mids: Array[Dictionary] = [{}, {}]
	var lowest: Array[float] = [INF, INF]
	var lowest_bone: Array[String] = ["", ""]
	## How far a hind hoof is from under its hip, along the ground.
	var astray: Array[float] = [0.0, 0.0]
	## Which way the rider's head faces, and how far it is turned from the chest, in degrees.
	var facing: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var twist: Array[float] = [0.0, 0.0]
	## How far the end of the tail is in front of its root, along the horse.
	var tail: Array[float] = [-1.0, -1.0]
	## The horse's head in the picture.
	var muzzle: Array[Dictionary] = [{}, {}]
	var off_seat: Array[float] = [0.0, 0.0]
	var off_tread: Array[float] = [0.0, 0.0]
	var off_iron: Array[float] = [0.0, 0.0]
	## The weapon of i in its own animal, and in the animal of the other.
	var own_shaft: Array[float] = [0.0, 0.0]
	var other_shaft: Array[float] = [0.0, 0.0]
	var where: Array[String] = ["", ""]
	## How deep an arrow on its way is in the animal of the one it is meant for.
	var arrow: float = 0.0
	var horses: float = 0.0
	var horses_where: String = ""
	var shown: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]


class _Ride extends RIGS._Play:
	var looks: Array[_Look] = []
	## Where head, chest and hips were in the last frame.
	var last_seen: Array[Dictionary] = [{}, {}]
	## The models of both sides.
	var mounts: Array[String] = []
	var _boots: Array[Dictionary] = [{}, {}]
	var _rooms: Array[Dictionary] = [{}, {}]
	var _few: Array[Dictionary] = [{}, {}]

	func start(duel: Array) -> void:
		mounts.assign([model_of(duel[0]), model_of(duel[1])])
		super.start(duel)
		for i: int in range(2):
			var mount: DuelMount = theatre._actors[i].rig.mount
			if mount == null:
				continue
			for b: int in mount._hulls:
				var name: String = mount._skel.get_bone_name(b)
				if name.begins_with("tail") or name.begins_with("mane") or name.begins_with("bib") or name.begins_with("rein") or name.begins_with("ear") or name.begins_with("flap") or name.begins_with("stirrup") or name.begins_with("leather") or name.begins_with("saddle"):
					continue
				var hull: PackedVector3Array = mount._hulls[b]
				_rooms[i][b] = _Room.new(hull)
				var few: PackedVector3Array = PackedVector3Array()
				for k: int in range(0, hull.size(), maxi(1, hull.size() / 24)):
					few.append(hull[k])
				_few[i][b] = few

	func _look() -> RIGS._Shot:
		var shot: RIGS._Shot = super._look()
		var l: _Look = _Look.new()
		for i: int in range(2):
			var actor: DuelActor = theatre._actors[i]
			for part: String in ["head", "chest", "hips"]:
				last_seen[i][part] = actor.bone(part)
			var mount: DuelMount = actor.rig.mount
			if mount == null:
				continue
			for part: int in mount._hulls:
				for q: Vector3 in actor.transform * (mount._grown(mount._xf[part]) * (mount._hulls[part] as PackedVector3Array)):
					if q.y < l.lowest[i]:
						l.lowest[i] = q.y
						l.lowest_bone[i] = mount._skel.get_bone_name(part)
					l.shown[i].append(theatre._camera.picture_position(q) * PICTURE)
			var head: Basis = actor.rig.bone_transform("head").basis.orthonormalized()
			l.facing[i] = head.z
			l.twist[i] = rad_to_deg(head.z.angle_to(actor.rig.bone_transform("chest").basis.z))
			var croup: Transform3D = mount.bone_transform("hips")
			l.tail[i] = (mount.bone("tail_5") - mount.bone("tail_0")).dot(croup.basis.z)
			var face: PackedVector2Array = PackedVector2Array()
			for part: String in ["head", "jaw"]:
				if mount._hulls.has(mount._id[part]):
					for q: Vector3 in actor.transform * (mount._grown(mount._xf[mount._id[part]]) * (mount._hulls[mount._id[part]] as PackedVector3Array)):
						face.append(theatre._camera.picture_position(q) * PICTURE)
			l.muzzle[i] = {"muzzle": Geometry2D.convex_hull(face)}
			for leg: String in LEGS:
				if leg.begins_with("h"):
					var hip: Vector3 = mount.bone("hfem_" + leg[1])
					var end: Vector3 = mount._grown(mount._xf[mount._hoof_bone(leg)]).origin
					l.astray[i] = maxf(l.astray[i], Vector2(hip.x - end.x, hip.z - end.z).length())
				if mount.planted[leg]:
					var hoof: Transform3D = mount._grown(mount._xf[mount._hoof_bone(leg)])
					l.toes[i][leg] = actor.transform * (hoof * Vector3(0.0, -mount._rest[mount._hoof_bone(leg)].origin.y, 0.045))
					l.mids[i][leg] = actor.transform * hoof.origin
			var saddle: Transform3D = mount._grown(mount._xf[mount._id["body"]]) * mount._rest[mount._id["body"]].affine_inverse()
			if mount._seated >= 1.0:
				l.off_seat[i] = (saddle * DuelMount.SEAT).distance_to(actor.rig.bone_position("hips"))
				for side: String in ["l", "r"]:
					var foot: Transform3D = actor.rig.bone_transform("foot_" + side)
					var sole: Vector3 = foot * Vector3(0.0, -actor.rig.rest_position("foot_" + side).y, 0.045)
					l.off_iron[i] = maxf(l.off_iron[i], (sole + foot.basis.y.normalized() * DuelMount.TREAD_DROP).distance_to(mount.bone("stirrup_" + side)))
					# Where the boot was in the saddle's own space when the duel began.
					var boot: Vector3 = saddle.affine_inverse() * actor.rig.bone_position("foot_" + side)
					if not _boots[i].has(side):
						_boots[i][side] = boot
					l.off_tread[i] = maxf(l.off_tread[i], boot.distance_to(_boots[i][side]))
			var plan: DuelExchange = theatre._exchange
			if theatre._flying != null and plan != null and plan.target == actor:
				for k: int in range(9):
					var q: Vector3 = actor.transform.affine_inverse() * theatre._flying.transform.origin.lerp(theatre._flying.point(), float(k) / 8.0)
					for part: int in _rooms[i]:
						l.arrow = maxf(l.arrow, (_rooms[i][part] as _Room).depth(mount._grown(mount._xf[part]).affine_inverse() * q) * mount.size)
			l.own_shaft[i] = _in_animal(i, i, l)
			l.other_shaft[1 - i] = _in_animal(1 - i, i, l)
		if theatre._actors[0].rig.mount != null and theatre._actors[1].rig.mount != null and looks.size() % 2 == 0:
			_between(l)
		looks.append(l)
		return shot

	## How deep the weapon of `from` lies in the animal of `to`.
	func _in_animal(from: int, to: int, l: _Look) -> float:
		var a: DuelActor = theatre._actors[from]
		var b: DuelActor = theatre._actors[to]
		var tip: Vector3 = a.bone("weapon_tip")
		var fist: Vector3 = a.bone("hand_" + a.rig.weapon_side)
		var deepest: float = 0.0
		var back: Transform3D = b.transform.affine_inverse()
		for k: int in range(-6, 13):
			var q: Vector3 = back * fist.lerp(tip, float(k) / 12.0)
			if k < 0 and not DuelStyles.is_pole(a.style):
				continue
			for part: int in _rooms[to]:
				var deep: float = (_rooms[to][part] as _Room).depth(b.rig.mount._grown(b.rig.mount._xf[part]).affine_inverse() * q) * b.rig.mount.size
				if deep > deepest:
					deepest = deep
					l.where[from] = b.rig.mount._skel.get_bone_name(part)
		return deepest

	func _between(l: _Look) -> void:
		var a: DuelActor = theatre._actors[0]
		var b: DuelActor = theatre._actors[1]
		if a.rig.mount.bone("body").distance_to((a.transform.affine_inverse() * b.transform) * b.rig.mount.bone("body")) > 1.9:
			return
		var over: Transform3D = b.transform.affine_inverse() * a.transform
		for part: int in _few[0]:
			var to: Transform3D = over * a.rig.mount._grown(a.rig.mount._xf[part])
			for other: int in _rooms[1]:
				var on: Transform3D = b.rig.mount._grown(b.rig.mount._xf[other]).affine_inverse() * to
				if (on * Vector3.ZERO).length() > 0.75:
					continue
				var room: _Room = _rooms[1][other]
				for q: Vector3 in _few[0][part]:
					var deep: float = room.depth(on * q)
					if deep > l.horses:
						l.horses = deep
						l.horses_where = "%s in %s" % [a.rig.mount._skel.get_bone_name(part), b.rig.mount._skel.get_bone_name(other)]


var _played: Array[_Ride] = []


func _plays() -> Array[_Ride]:
	if _played.is_empty():
		for duel: Array in _duels():
			var play: _Ride = _Ride.new()
			play.run(duel)
			_played.append(play)
	return _played


func _duels() -> Array[Array]:
	var out: Array[Array] = []
	for duel: Array in DUELS:
		if DuelRig.has_model(RIGS._Play.model_of(duel[0])) and DuelRig.has_model(RIGS._Play.model_of(duel[1])):
			out.append(duel)
	return out


func run_tests(t: TestContext) -> void:
	t.run_case("mounts_are_complete", func() -> void: _test_models(t))
	t.run_case("riders_take_the_weapon_of_the_battle", func() -> void: _test_casting(t))
	t.run_case("mounted_clips_end_in_the_guard", func() -> void: _test_clips(t))
	t.run_case("mounted_blows_arrive_and_only_then", func() -> void: _test_contact(t))
	t.run_case("arrows_find_riders_and_spare_their_animals", func() -> void: _test_arrows(t))
	t.run_case("mounted_miss_shows_daylight", func() -> void: _test_daylight(t))
	t.run_case("hooves_hold_their_place", func() -> void: _test_hooves(t))
	t.run_case("hooves_stay_above_the_ground", func() -> void: _test_ground(t))
	t.run_case("riders_keep_seat_and_stirrups", func() -> void: _test_seat(t))
	t.run_case("riders_turn_the_head_like_people", func() -> void: _test_heads(t))
	t.run_case("tails_stay_behind", func() -> void: _test_tails(t))
	t.run_case("lances_keep_clear_of_the_animals", func() -> void: _test_shafts(t))
	t.run_case("horses_do_not_go_through_each_other", func() -> void: _test_horses(t))
	t.run_case("mounts_stay_in_the_picture", func() -> void: _test_picture(t))
	t.run_case("fallen_riders_lie_clear_of_the_hooves", func() -> void: _test_fallen(t))


func _keys() -> Array[String]:
	var out: Array[String] = []
	for key: String in DuelMount.BEASTS:
		if DuelMount.beast_of(key) == "":
			continue
		for each: String in [key, key + DuelMount.WITH_SWORD]:
			if DuelRig.has_model(each):
				out.append(each)
	return out


func _test_models(t: TestContext) -> void:
	t.assert_true(_keys().size() > 0, "There are mounted fighters")
	for key: String in _keys():
		var actor: DuelActor = DuelActor.new()
		t.assert_true(actor.setup(key, "player", DuelStyles.RIDER, true, DuelMount.HOME) and actor.rig.mount != null, "%s has an animal" % key)
		if actor.rig.mount is DuelWyvern:  # two legs and wings: see test_duel_wyverns
			actor.free()
			continue
		t.assert_eq(actor.style, DuelStyles.RIDER_SWORD if key.ends_with(DuelMount.WITH_SWORD) else DuelStyles.RIDER, "%s fights with what is in the hand" % key)
		var rig: DuelRig = actor.rig
		for bone: String in ["body", "hips", "chest", "head", "jaw", "tail_0", "saddle", "fhoof_l", "fhoof_r", "hhoof_l", "hhoof_r"]:
			t.assert_true(rig.mount._id.has(bone), "%s: the animal has %s" % [key, bone])
		var triangles: int = 0
		for s: int in range(rig.mount._mesh.mesh.get_surface_count()):
			triangles += (rig.mount._mesh.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
		t.assert_true(triangles <= 30000, "%s: the animal has %d triangles" % [key, triangles])
		t.assert_true(rig.mount.materials.size() <= 6, "%s: %d materials" % [key, rig.mount.materials.size()])
		actor.free()


## Who rides in a duel, and with the lance or the sword, follows from the unit and its weapon.
func _test_casting(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	t.assert_empty(reg.load_all(), "The data load")
	for id: String in ["aldric_lancer", "aldric", "cavalier_1"]:
		var unit: UnitInstance = UnitInstance.create_from_spawn({"unit_id": "a", "character_id": id}, reg)
		var key: String = "cavalier_1" if id == "cavalier_1" else "aldric"
		for with: Array in [["lance", key, DuelStyles.RIDER], ["sword", key + DuelMount.WITH_SWORD, DuelStyles.RIDER_SWORD]]:
			var cast: Dictionary = DuelCasting.fighter(unit, reg, with[0], "plains")
			t.assert_eq(cast.get("model", ""), with[1], "%s with a %s" % [id, with[0]])
			t.assert_eq(cast.get("style", ""), with[2], "%s fights with a %s" % [id, with[0]])
	var captain: UnitInstance = UnitInstance.create_from_spawn({"unit_id": "b", "character_id": "garrison_captain"}, reg)
	t.assert_true(not DuelStyles.is_mounted(DuelCasting.fighter(captain, reg, "sword", "plains").get("style", "")), "The captain of the garrison fights on foot")


func _test_clips(t: TestContext) -> void:
	for style: String in [DuelStyles.RIDER, DuelStyles.RIDER_SWORD]:
		_test_clips_of(t, style)


func _test_clips_of(t: TestContext, style: String) -> void:
	var clips: Dictionary = {
		"attack": DuelClips.attack(style, false, 1.4), "critical": DuelClips.attack(style, true, 1.4), "rebound": DuelClips.rebound(style, 1.4), "flinch": DuelClips.flinch(style),
		"heavy_hit": DuelClips.heavy_hit(style), "block": DuelClips.block(true, style), "dodge": DuelClips.dodge(0.1, style), "victory": DuelClips.victory(style),
		"flinch to the other side": DuelClips.flinch(style), "dodge to the other side": DuelClips.dodge(0.1, style),
	}
	for name: String in clips:
		if name.ends_with("other side"):
			DuelMountClips.other_side(clips[name])
	for name: String in clips:
		var clip: DuelClip = clips[name]
		var guard: DuelRidePose = DuelRidePose.new()
		DuelClips.guard(style, 0.0, guard)
		var end: DuelRidePose = DuelRidePose.new()
		clip.sample(clip.length + 0.01, guard, guard, end)
		var off: float = 0.0
		var what: StringName = &""
		for channel: StringName in guard.channels():
			if channel == &"run" or channel == &"gait":
				continue
			var gap: float = _gap(end.get(channel), guard.get(channel))
			if gap > off:
				off = gap
				what = channel
		t.assert_true(off < 0.02, "%s: %s ends in the guard (%s is off by %.3f)" % [style, name, what, off])
		t.assert_true(end.gait < 0.001, "%s: %s does not end in a gallop" % [style, name])


static func _gap(a: Variant, b: Variant) -> float:
	if a is Vector3:
		return (a as Vector3).distance_to(b)
	if a is Quaternion:
		return (a as Quaternion).angle_to(b)
	return absf(float(a) - float(b))


func _test_contact(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var blows: Array = _duels()[d][2]
		var play: _Ride = _plays()[d]
		for b: int in range(blows.size()):
			var from: int = 0 if blows[b][0] else 1
			if DuelStyles.is_far(play.styles[from]):
				continue
			var what: String = blows[b][1]
			# A shaft may lie across the rim of the shield it goes past.
			# The outline of a bow is mostly the air between string and wood.
			var parts: Array[String] = RIGS._Play.BODY if (DuelStyles.is_pole(play.styles[0]) or DuelStyles.is_pole(play.styles[1]) or DuelStyles.is_mounted(play.styles[1 - from]) or DuelStyles.is_bow(play.styles[1 - from])) and what != "block" else RIGS._Play.PARTS
			var early: float = 0.0
			var where: String = ""
			var met: bool = false
			for shot: RIGS._Shot in play.shots:
				if shot.beat != b:
					continue
				var touch: bool = RIGS._touches(shot.flat[from]["weapon"], shot.flat[1 - from], parts)
				if touch and shot.since < (-0.07 if DuelStyles.is_mounted(play.styles[from]) else -0.05):
					early = minf(early, shot.since)
					for part: String in parts:
						if RIGS._touches(shot.flat[from]["weapon"], shot.flat[1 - from], [part] as Array[String]):
							where += part + " "
				met = met or touch and absf(shot.since) < 0.02
			t.assert_true(early == 0.0, "Duel %d blow %d: the weapon does not cross the rider before it lands (%.2f s early, %s)" % [d, b, -early, where])
			t.assert_eq(met, what != "miss", "Duel %d blow %d (%s): the weapon meets the target only if it does not miss" % [d, b, what])


func _test_arrows(t: TestContext) -> void:
	RIGS.check_shots(t, _duels(), _plays())
	for d: int in range(_duels().size()):
		var deep: float = 0.0
		var at: String = ""
		for n: int in range(_plays()[d].looks.size()):
			if _plays()[d].looks[n].arrow > deep:
				deep = _plays()[d].looks[n].arrow
				at = "blow %d, %.2f s" % [_plays()[d].shots[n].beat, _plays()[d].shots[n].since]
		t.assert_true(deep < 0.01, "Duel %d: no arrow goes through the animal (%.3f m, %s)" % [d, deep, at])


func _test_daylight(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var blows: Array = _duels()[d][2]
		var play: _Ride = _plays()[d]
		for b: int in range(blows.size()):
			if blows[b][1] != "miss":
				continue
			var from: int = 0 if blows[b][0] else 1
			if DuelStyles.is_far(play.styles[from]):
				continue
			var dark: int = 0
			var where: String = ""
			for shot: RIGS._Shot in play.shots:
				if shot.beat == b and shot.since <= 0.3 and RIGS._touches(shot.flat[from]["weapon"], shot.flat[1 - from], RIGS._Play.BODY, 16.0):
					dark += 1
					for part: String in RIGS._Play.BODY:
						if RIGS._touches(shot.flat[from]["weapon"], shot.flat[1 - from], [part] as Array[String], 16.0):
							where = "%s, %.2f s" % [part, shot.since]
			t.assert_eq(dark, 0, "Duel %d blow %d: light shows between the blade and the one who dodges (%s)" % [d, b, where])
			var grazed: String = ""
			for n: int in range(play.shots.size()):
				var shot: RIGS._Shot = play.shots[n]
				if shot.beat == b and absf(shot.since) <= 0.3 and RIGS._touches(shot.flat[from]["weapon"], play.looks[n].muzzle[1 - from], ["muzzle"] as Array[String], 3.0):
					grazed += " %.2f" % shot.since
			t.assert_eq(grazed, "", "Duel %d blow %d: the blade does not graze the nose of the animal that dodges" % [d, b])


func _test_heads(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var play: _Ride = _plays()[d]
		for i: int in range(2):
			if play.looks[0].muzzle[i].is_empty():
				continue
			var jump: float = 0.0
			var twist: float = 0.0
			var at: String = ""
			for n: int in range(play.looks.size()):
				if play.shots[n].falling:
					continue
				twist = maxf(twist, play.looks[n].twist[i])
				if n > 0 and play.shots[n].beat == play.shots[n - 1].beat:
					var by: float = rad_to_deg(play.looks[n].facing[i].angle_to(play.looks[n - 1].facing[i]))
					if by > jump:
						jump = by
						at = "blow %d, %.2f s" % [play.shots[n].beat, play.shots[n].since]
			t.assert_true(jump < 25.0, "Duel %d fighter %d: the head turns and does not jump (%.0f degrees in a frame, %s)" % [d, i, jump, at])
			t.assert_true(twist < 95.0, "Duel %d fighter %d: no neck is wrung (%.0f degrees)" % [d, i, twist])


func _test_tails(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var play: _Ride = _plays()[d]
		for i: int in range(2):
			if play.looks[0].muzzle[i].is_empty():
				continue
			var most: float = -INF
			for l: _Look in play.looks:
				most = maxf(most, l.tail[i])
			t.assert_true(most < 0.05, "Duel %d fighter %d: the tail does not swing forward over the flank (%.2f m)" % [d, i, most])


func _test_hooves(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		for i: int in range(2):
			var play: _Ride = _plays()[d]
			var worst: float = 0.0
			var at: String = ""
			var drift: float = 0.0
			var slid: String = ""
			var from: Dictionary = {}
			for n: int in range(1, play.looks.size()):
				for leg: String in LEGS:
					if not play.looks[n].toes[i].has(leg):
						from.erase(leg)
						continue
					if not from.has(leg):
						from[leg] = n
					var stood: float = _moved(play.looks[from[leg]], play.looks[n], i, leg)
					if stood > drift:
						drift = stood
						slid = "%s, blow %d, %.2f s" % [leg, play.shots[n].beat, play.shots[n].since]
					if play.looks[n - 1].toes[i].has(leg):
						var way: float = _moved(play.looks[n - 1], play.looks[n], i, leg)
						if way > worst:
							worst = way
							at = "%s, blow %d, %.2f s" % [leg, play.shots[n].beat, play.shots[n].since]
			t.assert_true(worst < 0.012, "Duel %d fighter %d: a hoof on the ground moved %.4f m in one frame (%s)" % [d, i, worst, at])
			var astray: float = 0.0
			for n: int in range(play.looks.size()):
				if play.looks[n].astray[i] > astray:
					astray = play.looks[n].astray[i]
					at = "blow %d, %.2f s" % [play.shots[n].beat, play.shots[n].since]
			t.assert_true(astray < 0.53, "Duel %d fighter %d: no hind leg is left behind (%.2f m from under its hip, %s)" % [d, i, astray, at])
			t.assert_true(drift < 0.03, "Duel %d fighter %d: a hoof slid %.3f m while it stood (%s)" % [d, i, drift, slid])


static func _moved(before: _Look, now: _Look, who: int, leg: String) -> float:
	var flat: Vector3 = Vector3(1, 0, 1)
	return minf((before.toes[who][leg] * flat).distance_to(now.toes[who][leg] * flat), (before.mids[who][leg] * flat).distance_to(now.mids[who][leg] * flat))


func _test_ground(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var low: float = 0.0
		var part: String = ""
		for n: int in range(_plays()[d].looks.size()):
			for i: int in range(2):
				# The thick tail of a big one may sink two centimetres into the grass.
				var grass: float = 0.02 if _biggest(_plays()[d]) > 1.0 and _plays()[d].looks[n].lowest_bone[i].begins_with("tail_") else 0.0
				if _plays()[d].looks[n].lowest[i] + grass < low:
					low = _plays()[d].looks[n].lowest[i] + grass
					part = "horse %d %s, blow %d, %.2f s," % [i, _plays()[d].looks[n].lowest_bone[i], _plays()[d].shots[n].beat, _plays()[d].shots[n].since]
				if _plays()[d].shots[n].lowest[i] < low:
					low = _plays()[d].shots[n].lowest[i]
					part = "fighter %d %s, blow %d, %.2f s," % [i, _plays()[d].shots[n].lowest_part[i], _plays()[d].shots[n].beat, _plays()[d].shots[n].since]
		t.assert_true(low > -0.004, "Duel %d: neither hooves nor riders nor weapons are under the ground (%s %.3f m)" % [d, part, low])


func _test_seat(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var play: _Ride = _plays()[d]
		for i: int in range(2):
			var seat: float = 0.0
			var tread: float = 0.0
			var iron: float = 0.0
			var at: String = ""
			for n: int in range(play.looks.size()):
				iron = maxf(iron, play.looks[n].off_iron[i])
				seat = maxf(seat, play.looks[n].off_seat[i])
				if play.looks[n].off_tread[i] > tread:
					tread = play.looks[n].off_tread[i]
					at = "blow %d, %.2f s" % [play.shots[n].beat, play.shots[n].since]
			t.assert_true(seat < 0.07, "Duel %d fighter %d: the rider stays in the saddle (%.3f m off)" % [d, i, seat])
			t.assert_true(iron < 0.03, "Duel %d fighter %d: the stirrups stay on the boots (%.3f m off)" % [d, i, iron])
			t.assert_true(tread < 0.13, "Duel %d fighter %d: the feet stay beside the girth (%.3f m off, %s)" % [d, i, tread, at])


func _biggest(play: _Ride) -> float:
	var out: float = 1.0
	for model: String in play.mounts:
		var beast: String = DuelMount.beast_of(model)
		out = maxf(out, FigureSizes.beast(beast) if beast != "" else 1.0)
	return out


func _test_shafts(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var play: _Ride = _plays()[d]
		for i: int in range(2):
			var own: float = 0.0
			var own_at: String = ""
			var other: float = 0.0
			var other_at: String = ""
			for n: int in range(play.looks.size()):
				var l: _Look = play.looks[n]
				var when: String = "%s, blow %d, %.2f s" % [l.where[i], play.shots[n].beat, play.shots[n].since]
				if l.own_shaft[i] > own:
					own = l.own_shaft[i]
					own_at = when
				if l.other_shaft[i] > other:
					other = l.other_shaft[i]
					other_at = when
			var big: float = _biggest(play)
			t.assert_true(own < 0.02 * (1.0 if big == 1.0 else big * 1.2), "Duel %d fighter %d: the lance keeps out of its own horse (%.3f m in %s)" % [d, i, own, own_at])
			# The neck and wings of a big animal are in front of its rider: a blow at him brushes them for a moment.
			t.assert_true(other < (0.05 if big == 1.0 else 0.115), "Duel %d fighter %d: the weapon does not go through the other's horse (%.3f m in %s)" % [d, i, other, other_at])


func _test_horses(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var worst: float = 0.0
		var at: String = ""
		var play: _Ride = _plays()[d]
		for n: int in range(play.looks.size()):
			if play.looks[n].horses > worst:
				worst = play.looks[n].horses
				at = "%s, blow %d, %.2f s" % [play.looks[n].horses_where, play.shots[n].beat, play.shots[n].since]
		t.assert_true(worst < (0.03 if _biggest(play) == 1.0 else 0.09), "Duel %d: the horses pass beside each other (%.3f m, %s)" % [d, worst, at])


func _test_picture(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var least: float = INF
		var over_cards: float = INF
		var lowest: String = ""
		for n: int in range(_plays()[d].looks.size()):
			var shot: RIGS._Shot = _plays()[d].shots[n]
			if shot.beat < 0:
				continue
			var points: PackedVector2Array = PackedVector2Array()
			for i: int in range(2):
				if not shot.watched[i]:
					continue
				points.append_array(_plays()[d].looks[n].shown[i])
				for part: String in shot.flat[i]:
					points.append_array(shot.flat[i][part])
			for q: Vector2 in points:
				least = minf(least, minf(q.y, minf(q.x, PICTURE.x - q.x) * PICTURE.y / PICTURE.x) / PICTURE.y)
				if CARDS_TOP - q.y < over_cards:
					over_cards = CARDS_TOP - q.y
					lowest = "blow %d, %.2f s, %.0f px from the left" % [shot.beat, shot.since, q.x]
		t.assert_true(least > 0.02, "Duel %d: everything stays inside the picture, the closest to its edge by %.1f %%" % [d, least * 100.0])
		t.assert_true(over_cards > 10.0, "Duel %d: everything stays above the unit cards by %.0f px (%s)" % [d, over_cards, lowest])


func _test_fallen(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var last: Array = (_duels()[d][2] as Array).back()
		var who: int = 1 if last[0] else 0
		if not last[3] or not DuelStyles.is_mounted(_plays()[d].styles[who]):
			continue
		var play: _Ride = _plays()[d]
		var body: Array[Vector2] = []
		for part: String in ["head", "chest", "hips"]:
			var p: Vector3 = play.last_seen[who][part]
			body.append(Vector2(p.x, p.z))
			t.assert_true(p.y < 0.35, "Duel %d: the rider lies on the ground (%s at %.2f m)" % [d, part, p.y])
		var nearest: float = INF
		for leg: String in play.looks.back().toes[who]:
			var hoof: Vector3 = play.looks.back().toes[who][leg]
			for q: Vector2 in body:
				nearest = minf(nearest, q.distance_to(Vector2(hoof.x, hoof.z)))
		t.assert_true(nearest > 0.20, "Duel %d: no hoof stands on the fallen rider (%.2f m)" % [d, nearest])
