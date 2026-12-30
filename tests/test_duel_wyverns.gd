extends RefCounted
## Headless checks of the wyverns and their riders: two legs and two wings, joints that hold together in every pose, wrists and paws
## that carry and keep their places, a rider who stays in the saddle and whose face no wing covers. The calm movements hover() and
## stand() are played frame by frame; the joints are also led through their whole range.

const NEEDS_TREE: bool = true
const MOUNTS = preload("res://tests/test_duel_mounts.gd")
const RIDERS: Array[String] = ["vexis", "wyvern_rider"]
const STEP: float = 1.0 / 60.0
const SIDES: Array[String] = ["l", "r"]
## Bones that have to keep their distance: a limb that comes apart shows here.
const LIMBS: Array[Array] = [
	["wing_%s", "wfore_%s"], ["wfore_%s", "whand_%s"], ["whand_%s", "finger_%s_01"], ["whand_%s", "finger_%s_11"], ["whand_%s", "finger_%s_21"],
	["neck_0", "neck_1"], ["neck_1", "neck_2"], ["neck_2", "head"], ["head", "jaw"],
	["tail_0", "tail_1"], ["tail_1", "tail_2"], ["tail_2", "tail_3"], ["tail_3", "tail_4"], ["tail_4", "tail_5"], ["tail_5", "tail_6"], ["tail_6", "tail_7"],
]


func run_tests(t: TestContext) -> void:
	t.run_case("wyverns_have_two_legs_and_two_wings", func() -> void: _test_models(t))
	t.run_case("standing_wrists_and_paws_keep_their_places", func() -> void: _test_stand(t))
	t.run_case("hovering_is_clear_of_the_ground", func() -> void: _test_hover(t))
	t.run_case("wyvern_limbs_hold_together", func() -> void: _test_limbs(t))
	t.run_case("wings_move_without_jumps", func() -> void: _test_smooth(t))
	t.run_case("wyvern_riders_keep_their_seat", func() -> void: _test_seat(t))
	t.run_case("wings_leave_the_face_free", func() -> void: _test_face(t))
	t.run_case("neck_jaw_and_tail_follow_the_pose", func() -> void: _test_ends(t))
	t.run_case("wyvern_clips_end_in_the_hover", func() -> void: _test_clips(t))
	var flights: _Flights = _Flights.new()
	t.run_case("wyvern_blows_arrive_and_only_then", func() -> void: flights._test_contact(t))
	t.run_case("wyvern_arrows_find_riders", func() -> void: flights._test_arrows(t))
	t.run_case("wyvern_ducks_the_whole_javelin", func() -> void: _test_javelin(t))
	t.run_case("wyvern_miss_shows_daylight", func() -> void: flights._test_daylight(t))
	t.run_case("wyvern_fights_above_the_ground", func() -> void: flights._test_ground(t))
	t.run_case("wyvern_lances_keep_clear_of_the_animals", func() -> void: flights._test_shafts(t))
	t.run_case("wyvern_lances_only_graze_their_own_wings", func() -> void: flights._test_grazes(t))
	t.run_case("wyverns_do_not_go_through_animals", func() -> void: flights._test_horses(t))
	t.run_case("wyverns_do_not_go_through_fighters", func() -> void: flights._test_bodies(t))
	t.run_case("wyvern_riders_turn_the_head_like_people", func() -> void: flights._test_heads(t))
	t.run_case("wyverns_stay_in_the_picture", func() -> void: flights._test_picture(t))
	t.run_case("wyvern_riders_fall_clear_of_the_animal", func() -> void: flights._test_fallen(t))


func _rig(key: String) -> DuelRig:
	var rig: DuelRig = DuelRig.new()
	rig.setup(key, "player")
	rig.mount = DuelMount.create(key)
	rig.add_child(rig.mount)
	rig.mount.setup(key, rig)
	return rig


## Plays a calm movement and calls `look(time)` after every frame.
func _play(rig: DuelRig, move: Callable, seconds: float, look: Callable) -> void:
	var p: DuelPose = rig.mount.new_pose()
	move.call("", 0.0, p)
	rig.settle(p)
	rig.mount.settle()
	for i: int in range(int(seconds / STEP)):
		move.call("", float(i) * STEP, p)
		rig.apply(p, STEP)
		look.call(float(i) * STEP)


## Stands, takes off, hovers and lands again.
func _rise(style: String, time: float, p: DuelPose) -> void:
	var q: DuelWingPose = DuelWingPose.new()
	DuelWingClips.stand(style, time, p)
	DuelWingClips.hover(style, time, q)
	var u: float = smoothstep(1.0, 1.7, time) - smoothstep(4.0, 4.8, time)
	for c: StringName in p.channels():
		p.set(c, DuelPose.mix(p.get(c), q.get(c), u))


func _lowest(mount: DuelMount) -> float:
	var low: float = INF
	for q: Vector3 in mount.outline():
		low = minf(low, q.y)
	return low


func _test_models(t: TestContext) -> void:
	for key: String in RIDERS:
		var actor: DuelActor = DuelActor.new()
		t.assert_true(actor.setup(key, "player", DuelStyles.RIDER, true, DuelMount.HOME) and actor.rig.mount is DuelWyvern, "%s rides a wyvern" % key)
		t.assert_eq(actor.style, DuelStyles.WYVERN, "%s fights from the air" % key)
		var mount: DuelMount = actor.rig.mount
		var legs: int = 0
		var wings: int = 0
		for bone: String in mount._id:
			legs += int(bone.contains("hoof_"))
			wings += int(bone.begins_with("whand_"))
			t.assert_true(not bone.begins_with("fhum") and not bone.begins_with("farm") and not bone.begins_with("fhoof") and not bone.begins_with("ftoe"), "%s: %s belongs to a foreleg" % [key, bone])
		t.assert_eq(legs, 2, "%s: legs" % key)
		t.assert_eq(wings, 2, "%s: wings" % key)
		for bone: String in ["body", "hips", "chest", "head", "jaw", "tail_0", "tail_7", "saddle", "hhoof_l", "hhoof_r", "htoe_l", "htoe_r", "thumb_l", "thumb_r"]:
			t.assert_true(mount._id.has(bone), "%s: the wyvern has %s" % [key, bone])
		var triangles: int = 0
		for s: int in range(mount._mesh.mesh.get_surface_count()):
			triangles += (mount._mesh.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
		t.assert_true(triangles <= 30000, "%s: the wyvern has %d triangles" % [key, triangles])
		t.assert_true(mount.materials.size() <= 6, "%s: %d materials" % [key, mount.materials.size()])
		actor.free()


func _test_stand(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var first: Dictionary = {}
		var worst: Dictionary = {"slide": 0.0, "off": 0.0, "low": INF}
		_play(rig, DuelWingClips.stand, 6.0, func(_time: float) -> void:
			for side: String in SIDES:
				for bone: String in ["whand_" + side, "hhoof_" + side]:
					var at: Vector3 = rig.mount.bone(bone)
					worst["slide"] = maxf(worst["slide"], at.distance_to(first.get_or_add(bone, at)))
				worst["off"] = maxf(worst["off"], absf(rig.mount.bone("whand_" + side).y - DuelWyvern.WRIST.y * rig.mount.size))
				t.assert_true(rig.mount.planted["h" + side], "%s stands on its paws" % key)
			worst["low"] = minf(worst["low"], _lowest(rig.mount)))
		t.assert_true(worst["slide"] < 0.003, "%s: wrists and paws slide by %.4f m" % [key, worst["slide"]])
		t.assert_true(worst["off"] < 0.003, "%s: a wrist is %.4f m off its height" % [key, worst["off"]])
		t.assert_true(worst["low"] > -0.015, "%s: reaches %.4f m below the ground" % [key, worst["low"]])
		rig.free()


func _test_hover(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var worst: Dictionary = {"low": INF, "top": -INF, "bottom": INF}
		_play(rig, DuelWingClips.hover, 6.3, func(_time: float) -> void:
			worst["low"] = minf(worst["low"], _lowest(rig.mount))
			worst["top"] = maxf(worst["top"], rig.mount.bone("body").y)
			worst["bottom"] = minf(worst["bottom"], rig.mount.bone("body").y))
		t.assert_true(worst["low"] > 0.0, "%s: wings, paws and tail come down to %.3f m" % [key, worst["low"]])
		t.assert_true(worst["top"] - worst["bottom"] > 0.05, "%s: the strokes carry the trunk by %.3f m" % [key, worst["top"] - worst["bottom"]])
		rig.free()


func _test_limbs(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var mount: DuelMount = rig.mount
		var worst: Dictionary = {}
		_play(rig, _rise, 6.0, func(_time: float) -> void:
			for limb: Array in LIMBS:
				for side: String in SIDES:
					var a: String = String(limb[0]).replace("%s", side)
					var b: String = String(limb[1]).replace("%s", side)
					var long: float = mount._rest[mount._id[a]].origin.distance_to(mount._rest[mount._id[b]].origin)
					worst[a + "-" + b] = maxf(worst.get(a + "-" + b, 0.0), absf(mount.bone(a).distance_to(mount.bone(b)) / (long * mount.size) - 1.0)))
		for limb: String in worst:
			t.assert_true(worst[limb] < 0.02, "%s: %s changes its length by %.1f %%" % [key, limb, 100.0 * worst[limb]])
		rig.free()


func _test_smooth(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var was: Dictionary = {}
		var worst: Dictionary = {}
		_play(rig, _rise, 6.0, func(_time: float) -> void:
			for side: String in SIDES:
				for bone: String in ["wfore_" + side, "whand_" + side, "finger_%s_01" % side, "hhoof_" + side, "tail_7"]:
					var at: Vector3 = rig.mount.bone(bone)
					worst[bone] = maxf(worst.get(bone, 0.0), at.distance_to(was.get(bone, at)))
					was[bone] = at)
		for bone: String in worst:
			t.assert_true(worst[bone] < 0.16, "%s: %s jumps %.3f m in one frame" % [key, bone, worst[bone]])
		rig.free()


## Where the hips of a rider belong: on the leather, which grows with the animal, and above it as much as on any other.
func _hips_over(mount: DuelMount) -> Vector3:
	var trunk: Transform3D = mount._xf[mount._id["body"]] * mount._rest[mount._id["body"]].affine_inverse()
	return trunk * (mount.seat_at + Vector3.DOWN * DuelMount.ABOVE_SADDLE) * mount.size + trunk.basis.y * DuelMount.ABOVE_SADDLE


func _test_seat(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var mount: DuelMount = rig.mount
		var worst: Dictionary = {"seat": 0.0, "wing": INF}
		_play(rig, _rise, 6.0, func(_time: float) -> void:
			worst["seat"] = maxf(worst["seat"], _hips_over(mount).distance_to(rig.bone_position("hips")))
			for side: String in SIDES:
				var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(mount.bone("wing_" + side), mount.bone("wfore_" + side), rig.bone_position("shin_" + side), rig.bone_position("foot_" + side))
				worst["wing"] = minf(worst["wing"], near[0].distance_to(near[1])))
		t.assert_true(worst["seat"] < 0.03, "%s: is %.3f m off the saddle" % [key, worst["seat"]])
		t.assert_true(worst["wing"] > 0.075, "%s: the wing comes within %.3f m of the leg" % [key, worst["wing"]])
		rig.free()


## Seen from the side, as in a duel: no bone or skin of a wing in front of the face.
func _test_face(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var mount: DuelMount = rig.mount
		var hidden: Dictionary = {"frames": 0}
		_play(rig, DuelWingClips.hover, 5.25, func(_time: float) -> void:
			var head: Transform3D = rig.bone_transform("head")
			var ahead: Vector3 = Basis(Vector3.UP, deg_to_rad(DuelWingClips.YAW)) * Vector3.BACK
			var face: Vector2 = Vector2((head.origin + ahead * 0.085).dot(ahead), head.origin.y + 0.055)
			for side: String in SIDES:
				var wing: PackedVector2Array = PackedVector2Array()
				for q: String in ["a0", "a2", "a4", "g0m", "g0e", "g1e", "c4", "c0"]:
					var at: Vector3 = mount.bone("skin_%s_%s" % [q, side])
					wing.append(Vector2(at.dot(ahead), at.y))
				if Geometry2D.is_point_in_polygon(face, wing):
					hidden["frames"] += 1)
		t.assert_eq(hidden["frames"], 0, "%s: frames in which a wing covers the face" % key)
		rig.free()


func _test_ends(t: TestContext) -> void:
	for key: String in RIDERS:
		var rig: DuelRig = _rig(key)
		var mount: DuelMount = rig.mount
		var at: Dictionary = {}
		for pose: Array in [["calm", {}], ["jaw", {&"jaw": 30.0}], ["left", {&"neck": Vector3(0, 40, 0)}], ["down", {&"neck": Vector3(35, 0, 0)}], ["tail", {&"tail": Vector3(20, 0, 0)}], ["low", {&"tail": Vector3(-25, 0, 0)}]]:
			var p: DuelWingPose = mount.new_pose() as DuelWingPose
			DuelWingClips.hover("", 0.0, p)
			for c: StringName in pose[1]:
				p.set(c, pose[1][c])
			rig.settle(p)
			mount.settle()
			for i: int in range(90):
				rig.apply(p, STEP)
			at[pose[0]] = {"head": mount.bone_transform("head"), "jaw": mount.bone_transform("jaw"), "tail": mount.bone("tail_7")}
		var open: float = rad_to_deg((at["calm"]["jaw"] as Transform3D).basis.get_rotation_quaternion().angle_to((at["jaw"]["jaw"] as Transform3D).basis.get_rotation_quaternion()))
		t.assert_true(open > 20.0, "%s: the jaw opens by %.0f degrees" % [key, open])
		t.assert_true((at["left"]["head"] as Transform3D).origin.x > (at["calm"]["head"] as Transform3D).origin.x + 0.05, "%s: the head goes to the left" % key)
		t.assert_true((at["down"]["head"] as Transform3D).origin.y < (at["calm"]["head"] as Transform3D).origin.y - 0.05, "%s: the head goes down" % key)
		# The tail of a big one soon lies on the ground.
		var room: float = 0.20 if mount.size == 1.0 else 0.07
		t.assert_true((at["tail"]["tail"] as Vector3).y > (at["low"]["tail"] as Vector3).y + room, "%s: the tail rises and sinks (%.2f m, %.2f m)" % [key, (at["low"]["tail"] as Vector3).y, (at["tail"]["tail"] as Vector3).y])
		rig.free()


## No clip leaves anything behind, and none is the horse's.
func _test_clips(t: TestContext) -> void:
	var style: String = DuelStyles.WYVERN
	var clips: Dictionary = {
		"attack": DuelClips.attack(style, false, 1.4), "critical": DuelClips.attack(style, true, 1.4), "rebound": DuelClips.rebound(style, 1.4), "flinch": DuelClips.flinch(style),
		"heavy_hit": DuelClips.heavy_hit(style), "block": DuelClips.block(false, style), "block with a shield": DuelClips.block(true, style), "dodge": DuelClips.dodge(0.1, style),
		"duck": DuelClips.duck(style), "victory": DuelClips.victory(style), "flinch to the other side": DuelClips.flinch(style), "dodge to the other side": DuelClips.dodge(0.1, style),
	}
	for name: String in clips:
		var clip: DuelClip = clips[name]
		if name.ends_with("other side"):
			DuelWingClips.other_side(clip)
		var guard: DuelWingPose = DuelWingPose.new()
		DuelClips.guard(style, 0.3, guard)
		var end: DuelWingPose = DuelWingPose.new()
		clip.sample(clip.length + 0.01, guard, guard, end)
		for channel: StringName in guard.channels():
			var gap: float = MOUNTS._gap(end.get(channel), guard.get(channel))
			t.assert_true(gap < 0.02, "%s ends in the hover (%s is off by %.3f)" % [name, channel, gap])
		t.assert_true(clip.tracks.has(&"beat"), "%s beats the wings" % name)
		for channel: StringName in [&"gait", &"run", &"hoof_fl", &"hoof_fr"]:
			t.assert_true(not clip.tracks.has(channel), "%s has no %s of a horse" % [name, channel])
	t.assert_true(clips["critical"].time_of(&"contact") > clips["attack"].time_of(&"contact") + 0.4, "A critical takes a longer run")
	t.assert_true(_highest(clips["critical"]) > _highest(clips["attack"]) + 0.3, "A critical comes from higher up")


static func _highest(clip: DuelClip) -> float:
	var top: float = 0.0
	for k: Array in clip.tracks[&"ride"]:
		if k[1] is Vector3:
			top = maxf(top, (k[1] as Vector3).y)
	return top


## Whole duels, measured like those of the horses.
class _Flights extends "res://tests/test_duel_mounts.gd":
	const FLIGHTS: Array[Array] = [
		["vexis:lance", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "miss", false, false], [true, "hit", true, true]]],
		["vexis:lance", "rowan", [[true, "hit", true, false], [false, "hit", true, false], [true, "block", false, false], [false, "miss", false, false], [false, "hit", false, true]]],
		["brigand_1", "wyvern_rider:lance", [[false, "hit", false, false], [true, "block", false, false], [false, "miss", true, false], [true, "hit", true, true]]],
		["rowan", "wyvern_rider:lance", [[true, "hit", false, false], [false, "block", true, false], [true, "miss", true, false], [false, "hit", false, true]]],
		["aldric:rider", "vexis:lance", [[true, "hit", false, false], [false, "hit", false, false], [true, "miss", false, false], [false, "block", false, false], [true, "hit", true, true]]],
		["vexis:lance", "cavalier_1_sword:rider_sword", [[false, "hit", false, false], [true, "hit", true, false], [false, "miss", false, false], [false, "block", false, false], [true, "hit", false, true]]],
		["vexis:lance", "wyvern_rider:lance", [[true, "hit", false, false], [false, "hit", true, false], [true, "block", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
		["knight_boss:pike", "wyvern_rider:lance", [[true, "hit", false, false], [false, "hit", false, false], [true, "miss", false, false], [false, "miss", false, false]]],
		["archer_1:bow", "vexis:lance", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, true]], 2],
		# The sword goes by where the animal would shy to.
		["aldric_sword:rider_sword", "vexis:lance", [[true, "hit", false, true]]],
		["cavalier_1_sword:rider_sword", "wyvern_rider:lance", [[true, "hit", true, true]]],
	]

	func _duels() -> Array[Array]:
		var out: Array[Array] = []
		for duel: Array in FLIGHTS:
			if DuelRig.has_model(RIGS._Play.model_of(duel[0])) and DuelRig.has_model(RIGS._Play.model_of(duel[1])):
				out.append(duel)
		return out

	func _plays() -> Array[_Ride]:
		if _played.is_empty():
			for duel: Array in _duels():
				var play: _Flight = _Flight.new()
				play.run(duel)
				_played.append(play)
		return _played

	## The butt of the lance swings where the near wing beats. A brush for a moment is let through until the fine animation is made;
	## head, neck and trunk have the limit of the horses, see _test_shafts().
	func _test_grazes(t: TestContext) -> void:
		for d: int in range(_duels().size()):
			var play: _Flight = _plays()[d]
			t.assert_true(play.graze < (0.07 if _biggest(play) == 1.0 else 0.11), "Duel %d: a lance goes no deeper than a brush into the arm of its own wing (%.3f m, %s)" % [d, play.graze, play.graze_at])
			t.assert_true(play.grazing < (8 if _biggest(play) == 1.0 else 50), "Duel %d: and only for a moment (%d frames in a row, %s)" % [d, play.grazing, play.grazing_at])

	func _test_bodies(t: TestContext) -> void:
		t.assert_eq(_duels().size(), FLIGHTS.size(), "All fighters of these duels have models")
		for d: int in range(_duels().size()):
			var play: _Flight = _plays()[d]
			t.assert_true(play.covered <= (0 if _biggest(play) == 1.0 else 1), "Duel %d: frames where a returning wing covers the face of the fighter just struck (%s)" % [d, play.covered_at])
			t.assert_true(play.deepest < 0.03, "Duel %d: no part of a wyvern goes through the other fighter (%.3f m, %s)" % [d, play.deepest, play.deepest_at])


	class _Flight extends _Ride:
		var covered: int = 0
		var covered_at: String = ""
		var deepest: float = 0.0
		var deepest_at: String = ""
		var graze: float = 0.0
		var graze_at: String = ""
		## Most frames in a row in which a lance is more than 2 cm in its own wing.
		var grazing: int = 0
		var grazing_at: String = ""
		var _row: Array[int] = [0, 0]

		## The arms of its own wings are looked at apart from the rest of the animal.
		func _in_animal(from: int, to: int, l: _Look) -> float:
			if from != to or not theatre._actors[to].rig.mount is DuelWyvern:
				return super._in_animal(from, to, l)
			var all: Dictionary = _rooms[to]
			var skel: Skeleton3D = theatre._actors[to].rig.mount._skel
			var arms: Dictionary = {}
			var rest: Dictionary = {}
			for part: int in all:
				var name: String = skel.get_bone_name(part)
				if name.begins_with("wing_") or name.begins_with("wfore_") or name.begins_with("whand_") or name.begins_with("finger_") or name.begins_with("thumb_"):
					arms[part] = all[part]
				else:
					rest[part] = all[part]
			_rooms[to] = arms
			var brush: float = super._in_animal(from, to, l)
			if brush > graze:
				graze = brush
				graze_at = "%s, blow %d, %.2f s" % [l.where[from], _beat, theatre._exchange.time() - theatre._exchange.contact if theatre._exchange != null else INF]
			_row[from] = _row[from] + 1 if brush > 0.02 else 0
			if _row[from] > grazing:
				grazing = _row[from]
				grazing_at = "%s of %d, blow %d, %.2f s" % [l.where[from], from, _beat, theatre._exchange.time() - theatre._exchange.contact if theatre._exchange != null else INF]
			_rooms[to] = rest
			var deep: float = super._in_animal(from, to, l)
			_rooms[to] = all
			return deep

		func start(duel: Array) -> void:
			super.start(duel)
			for i: int in range(2):
				var mount: DuelMount = theatre._actors[i].rig.mount
				if mount is DuelWyvern:
					for part: int in _rooms[i].keys():
						# Skin is thin and gives way.
						if mount._skel.get_bone_name(part).begins_with("skin"):
							_rooms[i].erase(part)
							_few[i].erase(part)

		func _look() -> RIGS._Shot:
			var shot: RIGS._Shot = super._look()
			for i: int in range(2):
				var actor: DuelActor = theatre._actors[i]
				var other: DuelActor = theatre._actors[1 - i]
				if not actor.rig.mount is DuelWyvern:
					continue
				# A wing well clear of the head can still hide it from the camera during the turn.
				var plan: DuelExchange = theatre._exchange
				if plan != null and plan.attacker == actor and plan.outcome == "hit" and not plan.crit and not plan.lethal and shot.since > 0.0:
					var face: Vector2 = theatre._camera.picture_position(other.bone("head") + Vector3.UP * 0.05 * other.rig.size)
					for side: String in ["l", "r"]:
						var rim: PackedVector2Array = PackedVector2Array()
						for key: String in ["a0", "a2", "a4", "g0m", "g0e", "f1e", "g1e", "f0e", "c4", "c2", "c0"]:
							rim.append(theatre._camera.picture_position(actor.transform * actor.rig.mount.bone("skin_%s_%s" % [key, side])))
						if Geometry2D.is_point_in_polygon(face, rim):
							covered += 1
							covered_at = "blow %d, %.2f s" % [shot.beat, shot.since]
							break
				var to: Transform3D = other.transform.affine_inverse() * actor.transform
				for part: int in _few[i]:
					var on: Transform3D = to * actor.rig.mount._grown(actor.rig.mount._xf[part])
					if on.origin.distance_to(other.rig.bone_position("chest")) > 1.0:
						continue
					for q: Vector3 in _few[i][part]:
						for body: String in ["head", "chest", "hips"]:
							var deep: float = -other.rig.distance_to(body, on * q)
							if deep > deepest and deep < INF:
								deepest = deep
								deepest_at = "%s of %d in %s, blow %d, %.2f s" % [actor.rig.mount._skel.get_bone_name(part), i, body, shot.beat, shot.since]
			return shot


## The tip missed at contact. Follow the falling shaft until the butt is past too.
func _test_javelin(t: TestContext) -> void:
	var rider: DuelActor = DuelActor.new()
	var target: DuelActor = DuelActor.new()
	rider.setup("aldric", "player", DuelStyles.RIDER, true, DuelMount.HOME)
	target.setup("vexis", "enemy", DuelStyles.WYVERN, false, DuelMount.HOME)
	rider.take_aim()
	var plan: DuelExchange = DuelExchange.new(rider, target, "miss", false, false)
	var spear: DuelArrow = DuelArrow.thrown_by(rider)
	spear.transform = plan.arrow_at(plan.contact)
	var way: Vector3 = plan.flies_to()
	spear.let_loose(way * plan.speed(), Vector3.UP.cross(way) * 0.3, 1.6)
	var gap: float = INF
	for i: int in range(1, 25):
		spear.advance(STEP)
		plan.solve(plan.contact + i * STEP)
		for k: int in range(41):
			var at: Vector3 = spear.transform.origin.lerp(spear.point(), float(k) / 40.0)
			gap = minf(gap, target.rig.distance_to("head", target.transform.affine_inverse() * at))
	t.assert_gt(gap, 0.02, "Aldric's javelin passes above Vexis (%.3f m)" % gap)
	spear.free()
	target.free()
	rider.free()
