extends RefCounted

const STYLE: String = DuelStyles.CROSSBOW
const FRAME: float = 1.0 / 60
const PARTS: Array[String] = ["hips", "chest", "head", "uarm_l", "uarm_r", "farm_l", "farm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r", "weapon"]


func run_tests(t: TestContext) -> void:
	t.run_case("Dolgrim | stock and footing", func() -> void: _motion(t))
	t.run_case("Dolgrim | bolt and lock", func() -> void: _cycle(t))
	t.run_case("Dolgrim | release to contact", func() -> void: _exchanges(t))
	t.run_case("Dolgrim | working crank", func() -> void: _hardware(t))
	t.run_case("Dolgrim | sleeve and bolt", func() -> void: _reload(t))


func _motion(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	t.assert_true(actor.setup("dolgrim", "player", STYLE, true, 0.8))
	t.assert_eq(actor.style, STYLE)
	t.assert_eq(DuelStyles.named("bow", STYLE), STYLE)
	t.assert_true(actor.has_arrow)
	var clips: Dictionary = {
		"guard": DuelClip.new().at(&"wait", 5.0),
		"shoulder": DuelClips.shot(STYLE, false, 0.18, Vector2.ZERO, false, false),
		"belt": DuelClips.shot(STYLE, false, 0.18, Vector2.ZERO, true, false),
		"critical": DuelClips.shot(STYLE, true, 0.22, Vector2.ZERO, false, false),
		"block": DuelClips.block(false, STYLE),
		"dodge": DuelClips.dodge(0.35, STYLE),
		"duck": DuelClips.duck(STYLE),
		"caught": DuelClips.caught(STYLE),
		"flinch": DuelClips.flinch(STYLE),
		"heavy": DuelClips.heavy_hit(STYLE),
		"victory": DuelClips.victory(STYLE),
		"death": DuelClips.death(true, STYLE)
	}
	for label: String in clips:
		_measure(t, actor, label, clips[label])
	actor.free()


func _measure(t: TestContext, a: DuelActor, label: String, c: DuelClip) -> void:
	var low: float = INF
	var slip: float = 0
	var turn: float = 0
	var worst: String = ""
	var gap: float = INF
	var where: String = ""
	var last: Dictionary = {}
	var soles: Dictionary = {}
	var runs: Dictionary = {}
	var reach_error: float = 0
	var pin_error: float = 0
	var reverse: float = 0
	var airborne: bool = false
	var jumps: int = 0
	var launch: float = 0
	var apex: float = 0
	var end: float = c.time_of(&"still", c.length)
	for i: int in ceili(end / FRAME) + 1:
		var time: float = minf(i * FRAME, end)
		a.solve_clip(c, time)
		var p: DuelPose = a.probed_pose()
		if label == "guard":
			DuelClips.guard(STYLE, time, p)
			a.solve_pose(p)
		# Project each middle joint onto its prescribed side of the
		# shoulder-wrist / hip-ankle line. Ignore fully extended limbs.
		var chest: Basis = a.rig.bone_transform("chest").basis
		for side: String in ["l", "r"]:
			var pole: Vector3 = chest * Vector3(0.75 if side == "l" else -0.75, -0.55, -0.45)
			if chest.y.y < 0.5:
				pole.y = maxf(pole.y, 0.15)
			var forward: Vector3 = a.rig.bone_transform("foot_" + side).basis.z + a.rig.bone_transform("hips").basis.z * 0.6 + Vector3.UP * 0.15
			reverse = minf(reverse, _bend(a.rig, "uarm_", "farm_", "hand_", side, pole))
			reverse = minf(reverse, _bend(a.rig, "thigh_", "shin_", "foot_", side, forward))
		var up: bool = minf(p.foot_l.y, p.foot_r.y) > 0.01
		var height: float = a.bone("hips").y
		if up and not airborne:
			launch = height
			apex = height
			jumps += 1
		elif up:
			apex = maxf(apex, height)
		elif airborne:
			t.assert_gt(apex, maxf(launch, height) + 0.02, label + " airborne pelvis arc")
		airborne = up
		for q: Vector3 in a.outline():
			low = minf(low, q.y)
		for part: String in PARTS:
			var b: Transform3D = a.rig.bone_transform(part)
			var rot: Quaternion = b.basis.orthonormalized().get_rotation_quaternion()
			if last.has(part):
				var angle: float = rad_to_deg(rot.angle_to(last[part]))
				if angle > turn:
					turn = angle
					worst = "%s %.3f" % [part, time]
			last[part] = rot
		for foot: String in ["foot_l", "foot_r"]:
			var now: PackedVector3Array = a.outline([foot])
			var before: PackedVector3Array = soles.get(foot, PackedVector3Array())
			var moved: float = INF
			for k: int in before.size():
				if now[k].y < 0.012 and before[k].y < 0.012:
					moved = minf(moved, ((now[k] - before[k]) * Vector3(1, 0, 1)).length())
			runs[foot] = (float(runs.get(foot, 0.0)) + moved) if moved < INF else 0.0
			slip = maxf(slip, runs[foot])
			soles[foot] = now
		var w: Transform3D = a.rig.bone_transform("weapon")
		if p.apart < 0.001:
			reach_error = maxf(reach_error, (w * (p.hand_l * a.rig.size)).distance_to(a.rig.bone_position("hand_l")))
		if p.plant > 0.999:
			pin_error = maxf(pin_error, w.origin.distance_to(p.plant_at * a.rig.size))
		for j: int in range(-3, 12):
			var pos: Vector3 = w * Vector3(0, j * 0.04 * a.rig.size, 0)
			for body: String in ["head", "chest", "hips"]:
				var d: float = a.rig.distance_to(body, pos)
				if d < gap:
					gap = d
					where = "%s %.3f %d" % [body, time, j]
	print("%s low %.5f drift %.5f turn %.2f %s rail %.4f %s support %.4f pin %.4f" % [label, low, slip, turn, worst, gap, where, reach_error, pin_error])
	t.assert_eq(jumps, 0, label + " airborne phases")
	t.assert_false(airborne, label + " lands")
	t.assert_gte(reverse, -0.001, label + " bend direction")
	t.assert_lt(slip, 0.01, label + " sole drift")
	t.assert_gte(low, -0.001, label + " ground")
	t.assert_lt(turn, 45, label + " joint turn per frame")
	t.assert_lt(reach_error, 0.01, label + " support grip")
	t.assert_lt(pin_error, 0.01, label + " reload pin")
	t.assert_gte(gap, 0.0, label + " rail centreline outside torso")
	for at: float in [0.0, c.length]:
		a.solve_clip(c, at)
		for channel: StringName in a.guard_pose().channels():
			var expected: Variant = a.guard_pose().get(channel)
			var actual: Variant = a.probed_pose().get(channel)
			var same: bool = is_equal_approx(expected, actual) if expected is float else expected.is_equal_approx(actual)
			t.assert_true(same, label + " guard " + String(channel))
	a.restore()


func _bend(rig: DuelRig, root: String, joint: String, end: String, side: String, pole: Vector3) -> float:
	var origin: Vector3 = rig.bone_position(root + side)
	var line: Vector3 = rig.bone_position(end + side) - origin
	var offset: Vector3 = rig.bone_position(joint + side) - origin
	var bend: Vector3 = offset - offset.project(line)
	return bend.dot(pole.normalized()) if bend.length() > 0.006 else 0.0


func _cycle(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	actor.setup("dolgrim", "player", STYLE, false, 1.3)
	for variant: int in 3:
		var c: DuelClip = DuelClips.shot(STYLE, variant == 2, 0.19, Vector2.ZERO, variant == 1, false)
		t.assert_eq(c.face_at(0.0), &"effort")
		t.assert_eq(c.face_at(c.time_of(&"contact")), &"effort")
		t.assert_eq(c.face_at(c.length), &"normal")
		actor.play(c)
		var release: float = c.time_of(&"release")
		actor.advance(release - 0.001)
		t.assert_true(actor.has_arrow)
		t.assert_gt(actor.current_pose().draw, 0.27)
		t.assert_eq(actor.current_pose().two_hand, 1.0, "bolt still seated at the trigger")
		var before: DuelPose = actor.current_pose()
		actor.solve_clip(c, release - 0.055)
		t.assert_true(actor.probed_pose().chest.is_equal_approx(before.chest), "no early recoil")
		actor.restore()
		actor.advance(0.0011)
		t.assert_false(actor.has_arrow)
		actor.advance(c.time_of(&"contact") - actor.clip_time())
		t.assert_true(is_equal_approx(actor.clip_time(), release + 0.19))
		t.assert_lt(absf(actor.current_pose().draw), 0.001)
		actor.advance(c.time_of(&"take") - actor.clip_time() + 0.001)
		t.assert_true(actor.has_arrow)
		t.assert_lt(actor.current_pose().two_hand, 0.01)
		actor.advance(c.length - actor.clip_time() + 0.001)
		t.assert_true(actor.is_idle() and actor.has_arrow)
		t.assert_gt(actor.current_pose().two_hand, 0.999)
	actor.free()


func _exchanges(t: TestContext) -> void:
	var angle: float = 0
	var deep: float = -INF
	var count: int = 0
	# The point of the bolt that is seen, however long the game takes it to be.
	var model: Node = (load(DuelRig.MODEL_DIR + "arrow_dolgrim.glb") as PackedScene).instantiate()
	var bolt: float = 0.0
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		bolt = maxf(bolt, ((n as MeshInstance3D).transform * (n as MeshInstance3D).get_aabb()).end.y)
	model.free()
	t.assert_lt(absf(bolt - 0.25 * FigureSizes.duel("dolgrim")), 0.01, "a bolt is half as long as an arrow")
	for left: bool in [true, false]:
		for key: String in ["goblin_raider", "orc_warlord"]:
			var a: DuelActor = DuelActor.new()
			var b: DuelActor = DuelActor.new()
			a.setup("dolgrim", "player", STYLE, left, 0.8)
			b.setup(key, "enemy", "axe", not left, 0.8)
			for distance: float in [DuelTheatre.HOME, DuelTheatre.APART[1]]:
				a.position.x = -a.facing().x * distance
				b.position.x = -a.position.x
				for variant: int in 3:
					a.other_way = variant == 1
					for outcome: String in ["hit", "block", "miss"]:
						var p: DuelExchange = DuelExchange.new(a, b, outcome, variant == 2, false)
						t.assert_true(p.shot and p.release < p.contact and p.attack.time_of(&"take") > p.contact)
						a.solve_clip(p.attack, p.release)
						var nock: Transform3D = a.arrow_at(a.probed_pose())
						var flight: Transform3D = p.arrow_at(p.release)
						t.assert_lt(nock.origin.distance_to(flight.origin), 0.001)
						angle = maxf(angle, rad_to_deg(nock.basis.y.angle_to(flight.basis.y)))
						p.solve(p.contact)
						var point: Vector3 = p.arrow_at(p.contact) * (Vector3.UP * bolt)
						if outcome == "hit":
							var d: float = INF
							for part: String in ["head", "chest", "hips"]:
								d = minf(d, b.rig.distance_to(part, b.transform.affine_inverse() * point))
							deep = maxf(deep, d)
						elif outcome == "block":
							t.assert_lt(point.distance_to(b.guard_mark()), 0.031)
						else:
							for q: Vector3 in b.outline(["head", "chest"]):
								t.assert_gt(point.y, q.y)
						count += 1
						a.restore()
						b.restore()
			a.free()
			b.free()
	print("%d shots: worst angle %.4f degrees, shallowest hit %.4f m" % [count, angle, deep])
	t.assert_lt(angle, 1)
	t.assert_lt(deep, 0)


func _hardware(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	actor.setup("dolgrim", "player", STYLE, true, 1.3)
	var stock: DuelCrossbowClips.StockRig = actor.rig as DuelCrossbowClips.StockRig
	var clip: DuelClip = DuelClips.shot(STYLE, false, 0.18, Vector2.ZERO, false, false)
	var floor_y: float = INF
	var wheel_error: float = 0.0
	var furthest: float = 0.0
	var last: Vector3 = Vector3.INF
	var turn: float = 0.0
	actor.play(clip)
	for frame: int in range(1, ceili(clip.length * 60)):
		actor.advance(FRAME)
		var time: float = frame * FRAME
		for bar: MeshInstance3D in stock.fittings:
			var b: Basis = bar.transform.basis
			var low: float = bar.position.y - 0.5 * (absf(b.x.y) + absf(b.y.y) + absf(b.z.y))
			floor_y = minf(floor_y, low)
		if time >= clip.time_of(&"wind") and time <= clip.time_of(&"catch"):
			var handle: Vector3 = stock.fittings[5].position
			var hand: Vector3 = stock.bone_position("hand_r")
			var hub: Vector3 = stock.bone_transform("weapon") * (Vector3(-0.121, 0.186, 0.044) * stock.size)
			wheel_error = maxf(wheel_error, handle.distance_to(hand))
			if last.is_finite():
				turn += (last - hub).signed_angle_to(hand - hub, Vector3.RIGHT)
			last = hand
			var nose: Vector3 = stock.bone_transform("weapon") * (Vector3(0, 0.464, 0) * stock.size)
			furthest = maxf(furthest, nose.distance_to(Vector3(0.065, 0.001, 0.405) * stock.size))
	print("Windlass floor %.5f grip %.5f nose %.5f arc %.1f degrees" % [floor_y, wheel_error, furthest, rad_to_deg(turn)])
	t.assert_gte(floor_y, -0.001)
	t.assert_lt(wheel_error, 0.01)
	t.assert_lt(furthest, 0.001)
	t.assert_gt(absf(turn), deg_to_rad(330))
	actor.free()


## The bell of each sleeve surrounds the arm even when it goes over the head.
## Measure at the model's hem, and check the bolt itself as it comes out of the quiver.
func _reload(t: TestContext) -> void:
	var a: DuelActor = DuelActor.new()
	a.setup("dolgrim", "player", STYLE, true, 1.3)
	var r: DuelRig = a.rig
	var c: DuelClip = DuelClips.shot(STYLE, false, 0.18, Vector2.ZERO, false, false)
	var offset: float = 0.0
	var shortest: float = INF
	var gap: float = 0.0
	for i: int in range(ceili(c.length * 60)):
		var at: float = i * FRAME
		a.solve_clip(c, at)
		for side: String in ["l", "r"]:
			var sleeve: String = "pauldron_" + side
			var hem: Vector3 = Vector3(0.184 if side == "l" else -0.184, 0.468, -0.012) * r.size
			hem = r.bone_transform(sleeve) * (hem - r.rest_position(sleeve))
			var arm: Vector3 = Geometry3D.get_closest_point_to_segment(hem, r.bone_position("uarm_" + side), r.bone_position("farm_" + side))
			offset = maxf(offset, hem.distance_to(arm))
		if at >= c.time_of(&"take") and a.probed_pose().two_hand < 0.8:
			var bolt: Transform3D = a.arrow_at(a.probed_pose())
			var tip: Vector3 = bolt * (Vector3.UP * a.arrow_long)
			var hand: Vector3 = a.bone("hand_r")
			shortest = minf(shortest, tip.distance_to(bolt.origin))
			gap = maxf(gap, hand.distance_to(Geometry3D.get_closest_point_to_segment(hand, bolt.origin, tip)))
	t.assert_lt(offset, 0.02, "upper sleeve stays around the arm")
	t.assert_gt(shortest, 0.10, "the bolt shows beyond the glove")
	t.assert_lt(gap, 0.025, "bolt in the fist until it meets the rail")
	a.free()
