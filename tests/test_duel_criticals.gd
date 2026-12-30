extends RefCounted
## The fighter chooses the cut before the first attempt at fitting it. Check the actual fitted
## performances too, as the camera holds the very pose in which the blade meets the body.

const NEEDS_TREE: bool = true
const Rigs = preload("res://tests/test_duel_rigs.gd")


func run_tests(t: TestContext) -> void:
	t.run_case("critical_signature", func() -> void: _signatures(t))
	t.run_case("critical_force", func() -> void: _force(t))
	t.run_case("critical_release", func() -> void: _release(t))
	t.run_case("critical_clock", func() -> void: _clock(t))
	t.run_case("critical_contact_on_both_sides", func() -> void: _contact(t))
	t.run_case("critical_staging", func() -> void: _staging(t))


func _signatures(t: TestContext) -> void:
	var edge: DuelClip = DuelClips.attack("sword", true, 0.5, 0.0, false, "rowan")
	var point: DuelClip = DuelClips.attack("sword", true, 0.5, 0.0, false, "samira")
	var heavy: DuelClip = DuelClips.attack("sword", true, 0.5, 0.0, false, "leona")
	t.assert_true(point.thrust and not edge.thrust and not heavy.thrust, "Samira leads with the point")
	t.assert_gt(heavy.time_of(&"contact"), edge.time_of(&"contact") + 0.08, "Leona waits longer")
	for c: DuelClip in [edge, point, heavy, DuelClips.attack("greataxe", true, 0.5), DuelClips.attack("axe", true, 0.5)]:
		t.assert_gt(c.time_of(&"push"), 0.50, "The fighter holds before committing")
		t.assert_lt(c.time_of(&"contact") - c.time_of(&"push"), 0.26, "One quick step")
		for channel: StringName in c.tracks:
			var last: float = -1.0
			for key: Array in c.tracks[channel]:
				t.assert_gt(key[0], last, "Keys in order on %s" % channel)
				last = key[0]
				if channel == &"hips_rot" and key[1] is Vector3:
					t.assert_lt(absf(key[1].y), 90.0, "Never turns away")


func _contact(t: TestContext) -> void:
	var rigs: Rigs = Rigs.new()
	for key: String in ["rowan", "samira", "leona", "ice_king", "brigand_1", "oswin", "brug_chieftain", "orc_warlord", "bram", "thrain"]:
		for left: bool in [true, false]:
			var a: DuelActor = rigs._actor(key, "sword" if key in ["rowan", "samira", "leona", "ice_king"] else "axe", left)
			var b: DuelActor = rigs._actor("goblin_raider" if left else "orc_warlord", "bow" if left else "axe", not left)
			a.advance(0.0)
			b.advance(0.0)
			var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, left)
			var pause: Vector2 = DuelTheatre._pause(plan)
			var landing: float = plan.contact + pause.x + pause.y * 0.65 + plan.reaction.time_of(&"fall" if left else &"land")
			t.assert_gt(pause.x, 0.15, "Contact lasts at least nine frames")
			t.assert_lt(landing, 2.4, "No long wait for the landing")
			plan.solve(plan.contact)
			t.assert_lt(plan._along_the_blade(), 0.06, "%s reaches %s" % [key, b.rig.key])
			var deep: float = 0.0
			for i: int in range(int(plan.attack.length * 60.0)):
				plan.solve(i / 60.0)
				deep = maxf(deep, Rigs._weapon_in(a, a, 0.14).x)
			t.assert_lt(deep, 0.06, "%s keeps the blade clear" % key)
			a.free()
			b.free()


## Use the same measurements as the full rig suite on the other signatures.
func _staging(t: TestContext) -> void:
	var rigs: Rigs = Rigs.new()
	for pair: Array in [["leona:sword", "brigand_1"], ["samira:sword", "orc_warlord"], ["thrain", "rattlebones:sword"], ["rowan", "ice_king:sword"]]:
		rigs._cast.append([pair[0], pair[1], [[true, "hit", true, false], [false, "hit", true, false], [true, "hit", true, true]]])
	rigs._cast.append(["eira:pike", "ice_king:sword", [[false, "hit", true, false], [false, "hit", true, true]]])
	rigs._cast.append(["oswin", "brigand_1", [[true, "hit", true, false], [true, "hit", true, true]]])
	rigs._test_fall(t)
	rigs._test_framing(t)
	rigs._test_first_touch(t)
	rigs._test_numbers(t)
	rigs._test_number_edges(t)
	rigs._test_ground(t)
	rigs._test_soles(t)


func _clock(t: TestContext) -> void:
	var frames: Array[int] = []
	for speed: float in [1.0, 2.0, 1.0]:
		var play: Rigs._Play = Rigs._Play.new()
		play.start(["rowan", "brigand_1"])
		var theatre: DuelTheatre = play.theatre
		theatre._speed = speed
		var hits: Array[int] = [0]
		var done: Array[bool] = [false]
		var perform: Callable = func() -> void:
			await theatre.strike(true, "hit", true, false, 18, func() -> void: hits[0] += 1)
			done[0] = true
		perform.call()
		var count: int = 0
		var held: int = 0
		while not done[0] and count < 160:
			if frames.size() == 2 and count == 8:
				theatre.skip()
			theatre._process(1.0 / 60.0)
			if theatre._freeze > 0.0:
				if held == 0:
					var label: Control = theatre._shown[0]["box"]
					var centre: Vector2 = label.position + label.pivot_offset
					var victim: Vector2 = theatre._camera.picture_position(theatre._exchange.target.bone("head")) * theatre.size
					t.assert_gt(centre.x, victim.x, "Damage stays on the outside shoulder")
				held += 1
				t.assert_lt(absf(theatre._exchange.time() - theatre._exchange.contact), 0.0005, "Held at contact")
			count += 1
		t.assert_eq(hits[0], 1, "Exactly one result even when skipped")
		t.assert_true(done[0], "Strike finished")
		if frames.size() < 2:
			t.assert_gte(held * speed, 10.0, "The pause follows the speed setting")
			t.assert_true(count * speed >= 96 and count * speed <= 144, "The return lands in 1.6 to 2.4 seconds")
		frames.append(count)
		theatre.close()
		theatre.free()
	t.assert_lt(absf(frames[0] - 2 * frames[1]), 5, "Double speed")
	t.assert_lt(frames[2], 11, "Skip releases the wait")


func _force(t: TestContext) -> void:
	var guard: DuelPose = DuelPose.new()
	var pose: DuelPose = DuelPose.new()
	DuelClips.guard("sword", 0.0, guard)
	for key: String in ["rowan", "samira", "leona", "thrain", "oswin"]:
		var style: String = "axe" if key == "thrain" else ("greataxe" if key == "oswin" else "sword")
		var attack: DuelClip = DuelClips.attack(style, true, 0.5, 0.0, false, key)
		var hit: float = attack.time_of(&"contact")
		if key in ["leona", "thrain", "oswin"]:
			attack.sample(hit - 0.045, guard, guard, pose)
			t.assert_lt(pose.foot_l.y, 0.001, "Front boot lands before the chop")
			if key != "thrain":
				t.assert_gt(pose.two_hand, 0.95, "Second hand helps the heave")
		attack.sample(hit + 0.48, guard, guard, pose)
		t.assert_lt(pose.foot_l.y + pose.foot_r.y, 0.001, "Hold the finish through the fall")
		for lethal: bool in [false, true]:
			var take: DuelClip = DuelClips.death(true, "sword", attack.impact) if lethal else DuelClips.heavy_hit("sword", attack.impact)
			take.sample(0.09, guard, guard, pose)
			if key == "rowan":
				t.assert_gt(pose.hips.y, 0.0, "The rising edge lifts")
			elif key == "samira":
				t.assert_gt(pose.chest.x, 36.0, "Fold over the point")
				t.assert_lt(pose.hips.z, -0.21, "The belt leads")
			else:
				t.assert_lt(pose.hips.y, -0.13, "Weight goes down")
				t.assert_gt(pose.chest.z, 12.0, "One shoulder leads")
			if lethal:
				t.assert_false(take.moments.has(&"seat"), "No second landing")
				t.assert_lt(take.time_of(&"fall"), 0.48, "Shoulder arrives during the finish")
	var axe: DuelClip = DuelClips.attack(DuelStyles.GREATAXE, true, 0.5)
	for style: String in [DuelStyles.SWORD, DuelStyles.PIKE, DuelStyles.SHORTBOW, DuelStyles.TOME]:
		DuelClips.guard(style, 0.0, guard)
		for reaction: DuelClip in [DuelClips.heavy_hit(style, axe.impact), DuelClips.death(true, style, axe.impact)]:
			reaction.sample(0.09, guard, guard, pose)
			t.assert_lt(pose.hips.y, -0.13, "The great axe drives %s down" % style)
			t.assert_false(reaction.moments.has(&"seat"), "No second landing for %s" % style)


## Compare the point and the moving head after release. The victory pose inherits both footholds.
func _release(t: TestContext) -> void:
	var rigs: Rigs = Rigs.new()
	for pair: Array in [["samira", "orc_warlord"], ["rattlebones", "thrain"], ["oswin", "brigand_1"], ["thrain", "rattlebones"], ["leona", "brigand_1"]]:
		var key: String = pair[0]
		var style: String = "axe" if key in ["oswin", "thrain"] else "sword"
		var a: DuelActor = rigs._actor(key, style, true)
		var b: DuelActor = rigs._actor(pair[1], "sword" if pair[1] == "rattlebones" else "axe", false)
		a.advance(0.0)
		b.advance(0.0)
		for lethal: bool in [false, true]:
			var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, lethal)
			var clip: DuelClip = plan.attack
			var at: float = plan.contact
			plan.solve(at)
			var tip: Vector3 = a.bone("weapon_tip")
			if clip.thrust:
				plan.solve(at + 0.08)
				t.assert_gt(tip.x - a.bone("weapon_tip").x, 0.25, "The point comes straight out")
				for frame: int in range(6, 24):
					plan.solve(at + frame / 60.0)
					t.assert_gt(b.bone("head").x - a.bone("weapon_tip").x, 0.20, "The head clears the point")
			if key == "oswin":
				t.assert_true(clip.moments.has(&"blunt") and not clip.moments.has(&"bite"), "The mace never sticks")
				plan.solve(at + 0.22)
				t.assert_gt(a.bone("weapon_tip").y, tip.y, "The mace rebounds")
			if key == "thrain":
				t.assert_lt(clip.time_of(&"lift") - at, 0.23, "Wrench free before the shoulder lands")
			if lethal:
				plan.solve(at + 0.48)
				var boot: Vector3 = a.bone("foot_l")
				plan.solve(clip.length - 0.01)
				t.assert_lt(a.bone("foot_l").distance_to(boot), 0.01, "The winner holds the front foot")
			a.restore()
			b.restore()
		a.free()
		b.free()
