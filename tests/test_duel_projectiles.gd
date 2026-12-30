extends RefCounted
## Check the fitted critical (including the return) on both sides of a short and a tall mark.

const NEEDS_TREE: bool = true
const Rigs = preload("res://tests/test_duel_rigs.gd")
const Mounts = preload("res://tests/test_duel_mounts.gd")
const ARCHERS: Dictionary = {"lyra": "bow", "archer_1": "bow", "talia": "shortbow", "faye": "bow", "seren": "bow", "silvan": "bow", "goblin_raider": "bow", "dolgrim": "crossbow"}
const THROWERS: Dictionary = {"bram": "axe", "thrain": "axe", "vexis": "axe", "knight_boss": "pike", "aldric": "pike", "boneguard": "spear", "vargan": "dragoon"}


func run_tests(t: TestContext) -> void:
	t.run_case("bow signatures", func() -> void: _signatures(t))
	t.run_case("physical criticals", func() -> void: _shots(t))
	t.run_case("contact through hit stop and dropped weapons", func() -> void: _arrival(t))
	t.run_case("shot speed and skip", func() -> void: _clock(t))


func _signatures(t: TestContext) -> void:
	# Same equipment, different fighters. The next aim pass must still get the same draw.
	var high: DuelClip = DuelBowClips.critical(DuelStyles.BOW, 0.22, Vector2.ZERO, "lyra", false)
	var low: DuelClip = DuelBowClips.critical(DuelStyles.BOW, 0.22, Vector2.ZERO, "faye", false)
	var again: DuelClip = DuelBowClips.critical(DuelStyles.BOW, 0.22, Vector2.ZERO, "lyra", false)
	t.assert_eq(high.tracks, again.tracks)
	t.assert_eq(high.moments, again.moments)
	var guard: DuelPose = DuelPose.new()
	DuelClips.guard(DuelStyles.BOW, 0.0, guard)
	var tall: DuelPose = DuelPose.new()
	var crouched: DuelPose = DuelPose.new()
	var release: float = high.time_of(&"release")
	high.sample(release, guard, guard, tall)
	low.sample(release, guard, guard, crouched)
	t.assert_gt(tall.hips.y - crouched.hips.y, 0.10)
	t.assert_gt(tall.weapon.angle_to(crouched.weapon), deg_to_rad(50.0))
	for c: DuelClip in [high, low]:
		var p: DuelPose = DuelPose.new()
		c.sample(release - 0.20, guard, guard, p)
		t.assert_gt(p.draw, DuelRig.FULL_DRAW * 0.88)
		c.sample(release, guard, guard, p)
		t.assert_gt(p.draw, DuelRig.FULL_DRAW)
		c.sample(release + 0.022, guard, guard, p)
		t.assert_lt(p.draw, 0.0)


func _shots(t: TestContext) -> void:
	for left: bool in [true, false]:
		var b: DuelActor = DuelActor.new()
		b.setup("goblin_raider" if left else "ice_king", "enemy", "bow" if left else "sword", not left, 1.30)
		for group: Dictionary in [ARCHERS, THROWERS]:
			for key: String in group:
				var a: DuelActor = DuelActor.new()
				t.assert_true(a.setup(key, "player", group[key], left, 1.30))
				if group == THROWERS:
					t.assert_true(a.take_aim())
				var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, false)
				var kill: DuelExchange = DuelExchange.new(a, b, "hit", true, true)
				t.assert_eq(plan.release, kill.release)
				t.assert_true(plan.arrow_at(plan.contact).is_equal_approx(kill.arrow_at(kill.contact)))
				t.assert_false(plan.attack.tracks == kill.attack.tracks)
				_measure(t, plan)
				_measure(t, kill)
				a.free()
		b.free()


func _measure(t: TestContext, p: DuelExchange) -> void:
	var a: DuelActor = p.attacker
	var c: DuelClip = p.attack
	var name: String = "%s vs %s kill %s" % [a.rig.key, p.target.rig.key, p.lethal]
	var stop: Vector2 = DuelTheatre._pause(p)
	var total: float = c.time_of(&"free") + stop.x + stop.y * 0.65
	t.assert_true(total >= 1.60 and total <= 2.40, "%s duration %.3f" % [name, total])
	t.assert_gt(p.release, 0.60)
	for channel: StringName in c.tracks:
		var last: float = -1.0
		for k: Array in c.tracks[channel]:
			t.assert_gt(k[0], last, name + " ordered " + channel)
			last = k[0]
	p.solve(p.contact)
	var at: Transform3D = p.arrow_at(p.contact)
	var point: Vector3 = at * (Vector3(0, p.long * DuelExchange.HEAD_OF_IT, a.rig.blade_width * 0.5) if p.tumbles else Vector3.UP * p.long)
	var gap: float = INF
	for part: String in ["head", "chest", "hips"]:
		gap = minf(gap, p.target.rig.distance_to(part, p.target.transform.affine_inverse() * point))
	t.assert_lt(gap, 0.01, name + " touches")
	var deep: float = 0.0
	var turn: float = 0.0
	var worst: String = ""
	var blade: String = ""
	var previous: Dictionary = {}
	var low: float = INF
	var animal: float = 0.0
	var rooms: Dictionary = {}
	if a.rig.mount != null:
		for id: int in a.rig.mount._hulls:
			rooms[id] = Mounts._Room.new(a.rig.mount._hulls[id])
	var back: Transform3D = a.transform.affine_inverse()
	var taken: float = 0.0 if a.has_arrow else c.time_of(&"take")
	for i: int in range(ceili(c.length * 60) + 1):
		var time: float = i / 60.0
		a.solve_clip(c, time)
		for q: Vector3 in a.outline():
			low = minf(low, q.y)
		for part: String in ["uarm_l", "uarm_r", "farm_l", "farm_r", "thigh_l", "thigh_r", "shin_l", "shin_r"]:
			var r: Quaternion = a.rig.bone_transform(part).basis.orthonormalized().get_rotation_quaternion()
			if previous.has(part):
				var change: float = rad_to_deg(r.angle_to(previous[part]))
				if change > turn:
					turn = change
					worst = "%s %.3f" % [part, time]
			previous[part] = r
		var flying: bool = time > p.release and time < p.contact
		var second: bool = time >= c.time_of(&"take", INF) and time > p.contact
		var holding: bool = time <= p.release and time >= taken
		if a.throws and not (flying or second or holding):
			continue
		var base: Vector3 = a.rig.bone_position("weapon_base")
		var tip: Vector3 = a.rig.bone_position("weapon_tip")
		if flying or holding or second:
			# The back end can be longer than the blade. Check the entire missile.
			var shaft: Transform3D = back * (p.arrow_at(time) if flying else a.arrow_at(a.probed_pose()))
			for j: int in 25:
				var q: Vector3 = shaft * (Vector3.UP * p.long * j / 24.0)
				for part: String in ["head", "chest", "hips"]:
					var depth: float = -a.rig.distance_to(part, q)
					if depth > deep:
						deep = depth
						blade = "shaft %s %.3f %d" % [part, time, j]
				for id: int in rooms:
					var local: Vector3 = a.rig.mount._xf[id].affine_inverse() * q
					animal = maxf(animal, (rooms[id] as Mounts._Room).depth(local))
		if a.throws and flying:
			continue
		for j: int in 25:
			var pos: Vector3 = base.lerp(tip, j / 24.0)
			for part: String in ["head", "chest", "hips"]:
				var d: float = -a.rig.distance_to(part, pos)
				if d > deep:
					deep = d
					blade = "%s %.3f %d" % [part, time, j]
	t.assert_lt(animal, 0.001, name + " mount")
	t.assert_lt(turn, 45.0, name + " " + worst)
	t.assert_lt(deep, 0.001, name + " weapon " + blade)
	t.assert_gt(low, -0.001, name + " ground")
	a.restore()
	p.target.restore()


## Let the theatre run its own hit-stop and speed scaling. Skip both during the draw and in flight.
func _clock(t: TestContext) -> void:
	var normal: int = 0
	for trial: int in 4:
		var play: Rigs._Play = Rigs._Play.new()
		play.start(["lyra:bow", "goblin_raider:bow", [], 2])
		var theatre: DuelTheatre = play.theatre
		theatre._speed = 2.0 if trial == 1 else 1.0
		var hits: Array[int] = [0]
		var done: Array[bool] = [false]
		var perform: Callable = func() -> void:
			await theatre.strike(true, "hit", true, false, 18, func() -> void: hits[0] += 1)
			done[0] = true
		perform.call()
		var count: int = 0
		var skipped: int = -1
		while not done[0] and count < 160:
			if skipped < 0 and ((trial == 2 and count == 9) or (trial == 3 and theatre._flying != null)):
				skipped = count
				theatre.skip()
			theatre._process(1.0 / 60.0)
			count += 1
		t.assert_eq(hits[0], 1)
		t.assert_true(done[0])
		if trial == 0:
			normal = count
			t.assert_true(normal >= 96 and normal <= 144)
		elif trial == 1:
			t.assert_lt(absi(count * 2 - normal), 5)
		else:
			t.assert_true(skipped >= 0 and count - skipped <= 2)
		theatre.close()
		theatre.free()


func _arrival(t: TestContext) -> void:
	for pair: Array in [["talia", "shortbow", "rowan", "sword"], ["knight_boss", "pike", "aldric", "pike"], ["bram", "axe", "brigand_1", "axe"], ["brigand_1", "axe", "bram", "axe"], ["dolgrim", "crossbow", "trial_sentinel", "sword"], ["lyra", "bow", "archer_1", "bow"], ["talia", "shortbow", "goblin_raider", "bow"]]:
		var a: DuelActor = DuelActor.new()
		var b: DuelActor = DuelActor.new()
		t.assert_true(a.setup(pair[0], "player", pair[1], false, 1.30))
		t.assert_true(b.setup(pair[2], "enemy", pair[3], true, 1.30))
		a.take_aim()
		for lethal: bool in [true, false]:
			var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, lethal)
			var label: String = "%s against %s lethal %s" % [pair[0], pair[2], lethal]
			if b.rig.mount != null:
				for hoof: StringName in [&"hoof_fl", &"hoof_fr"]:
					t.assert_false(plan.brace.tracks.has(hoof), label)
					t.assert_gt(plan.reaction.tracks[hoof][0][0], DuelExchange.HELD, label)
			if b.rig.has_string:
				t.assert_false(plan.brace.tracks.has(&"hand_l"), label + " keeps guard")
			if b.style == DuelStyles.SWORD and b.rig.has_shield:
				t.assert_true(plan.brace.tracks.has(&"shield"), label)
				var rim: float = INF
				for frame: int in range(2, 10):
					var time: float = plan.contact - frame / 60.0
					plan.solve(time)
					var tip: Vector3 = plan.arrow_at(time) * (Vector3.UP * plan.long)
					rim = minf(rim, b.rig.distance_to("shield", b.transform.affine_inverse() * tip))
				t.assert_gt(rim, 0.0, label + " clears shield")
			var at: Transform3D = plan.arrow_at(plan.contact)
			var point: Vector3 = at * (Vector3(0, plan.long * DuelExchange.HEAD_OF_IT, a.rig.blade_width * 0.5) if plan.tumbles else Vector3.UP * plan.long)
			for dt: float in [0.0, DuelExchange.HELD]:
				plan.solve(plan.contact + dt)
				var gap: float = INF
				for part: String in ["head", "chest", "hips"]:
					gap = minf(gap, b.rig.distance_to(part, b.transform.affine_inverse() * point))
				t.assert_lt(gap, 0.01, label + " at %.3f" % dt)
			if a.throws:
				t.assert_false(plan.attack.moments.has(&"take"), label)
				var drop: DuelArrow = DuelArrow.thrown_by(a)
				drop.transform = at
				drop.break_free(plan.flies_to(), plan.tumbles)
				var depth: float = 0.0
				for i: int in 72:
					drop.advance(1.0 / 60.0)
					if i == 2:
						t.assert_lt(drop.point().y, point.y + (plan.long * (1.0 - DuelExchange.HEAD_OF_IT) if plan.tumbles else 0.0), label)
					depth = minf(depth, (drop.transform * drop._lowest()).y)
				t.assert_gt(depth, -0.001, label + " floor")
				t.assert_lt(absf(drop.transform.basis.y.y), 0.01, label + " flat")
				t.assert_gt(drop.transform.basis.determinant(), 0.99, label + " full size")
				drop.free()
				if b.rig.mount != null:
					# Test the moving breastplate and deflection as well as the free fall.
					var spear: DuelArrow = DuelArrow.thrown_by(a)
					spear.transform = at
					spear.break_free(plan.flies_to(), false, b)
					var breast: Vector3 = b.bone("chest")
					plan.solve(plan.contact + DuelExchange.HELD + 0.025)
					spear.advance(0.025)
					t.assert_lt(absf(spear.point().distance_to(b.bone("chest")) - point.distance_to(breast)), 0.002, label)
					for frame: int in 90:
						spear.advance(1.0 / 60.0)
						if frame == 11:
							t.assert_gt(absf(spear.point().x - point.x), 0.72, label)
							t.assert_gt(spear.point().z, point.z + 0.15, label)
						t.assert_gt((spear.transform * spear._lowest()).y, -0.001, label)
					t.assert_lt(absf(spear.transform.basis.y.y), 0.01, label)
					spear.free()
			a.restore()
			b.restore()
		a.free()
		b.free()
