extends RefCounted
## Sample the butt as well as the blade.

const NEEDS_TREE: bool = true

const Rigs = preload("res://tests/test_duel_rigs.gd")
const CAST: Dictionary = {
	"eira": "pike", "sigrun": "pike", "vargan": "dragoon", "rhaska": "halberd",
	"krex": "spear", "boneguard": "spear", "draven": "lantern", "knight_boss": "pike",
	"highland_scaleblade": "pike", "trial_commander": "spear",
}


## Follow both signatures past the saddle, including the first frames after hit-stop.
class Riders extends "res://tests/test_duel_mounts.gd":
	func _duels() -> Array[Array]:
		return [
			["eira:pike", "cavalier_1:rider", [[true, "hit", true, false]]],
			["aldric:rider", "rhaska:halberd", [[false, "hit", true, true]]],
			["draven:lantern", "paladin:rider", [[true, "hit", true, true]]],
			["cavalier_1:rider", "vargan:dragoon", [[false, "hit", true, false]]],
			["boneguard:spear", "aldric:rider", [[true, "hit", true, false]]],
		]


func run_tests(t: TestContext) -> void:
	t.run_case("pole_signatures", func() -> void: _signatures(t))
	t.run_case("pole_fits", func() -> void: _fits(t))
	t.run_case("pole_clock", func() -> void: _clock(t))
	t.run_case("pole_pin_and_salute", func() -> void: _pin_and_salute(t))
	t.run_case("pole_weight_transfer", func() -> void: _weight_transfer(t))
	var riders: Riders = Riders.new()
	t.run_case("pole_rider_contact", func() -> void: riders._test_contact(t))
	t.run_case("pole_horse_clearance", func() -> void: riders._test_shafts(t))
	t.run_case("pole_rider_ground", func() -> void: riders._test_ground(t))


func _signatures(t: TestContext) -> void:
	var low: DuelClip = DuelClips.attack("pike", true, 0.5, 0, false, "eira")
	var high: DuelClip = DuelClips.attack("pike", true, 0.5, 0, false, "sigrun")
	t.assert_gt(high.time_of(&"contact"), low.time_of(&"contact") + 0.06)
	for key: String in CAST:
		var clip: DuelClip = DuelClips.attack(CAST[key], true, 0.5, 0, false, key)
		t.assert_eq(clip.tracks, DuelClips.attack(CAST[key], true, 0.5, 0, true, key).tracks)
		t.assert_gt(clip.time_of(&"push"), 0.50)
		t.assert_lt(clip.time_of(&"contact") - clip.time_of(&"push"), 0.26)
		t.assert_true(clip.thrust)
		t.assert_lt(clip.time_of(&"contact") - clip.time_of(&"push"), 0.18, "A short final step")
		var guard: DuelPose = DuelPose.new()
		DuelClips.guard(CAST[key], 0.0, guard)
		var ordinary: DuelPose = DuelPose.new()
		var kill: DuelPose = DuelPose.new()
		var time: float = clip.time_of(&"contact") + 0.67
		clip.sample(time, guard, guard, ordinary)
		DuelPoleClips.finish(clip, CAST[key])
		clip.sample(time, guard, guard, kill)
		t.assert_gt(ordinary.weapon.angle_to(kill.weapon), 0.6)
		for channel: StringName in clip.tracks:
			var last: float = -1.0
			for k: Array in clip.tracks[channel]:
				t.assert_gt(k[0], last, channel)
				last = k[0]


func _fits(t: TestContext) -> void:
	var rigs: Rigs = Rigs.new()
	for key: String in CAST:
		for left: bool in [true, false]:
			t.assert_true(DuelRig.has_model(key), key)
			var a: DuelActor = rigs._actor(key, CAST[key], left)
			var b: DuelActor = rigs._actor("goblin_raider" if left else "ice_king", "bow" if left else "sword", not left)
			a.advance(0.0)
			b.advance(0.0)
			for lethal: bool in [false, true]:
				var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, lethal)
				var label: String = "%s vs %s kill %s" % [key, b.rig.key, lethal]
				var stagger: DuelPose = DuelPose.new()
				plan.reaction.sample(0.26, DuelPose.new(), DuelPose.new(), stagger)
				t.assert_lt(stagger.hips.z, -0.60, "Carry the defender beyond the ordinary catch")
				plan.solve(plan.contact)
				t.assert_lt(plan._along_the_blade(), 0.06, label)
				var pause: Vector2 = DuelTheatre._pause(plan)
				var ready: float = plan.attack.time_of(&"free") + pause.x + pause.y * 0.65
				t.assert_true(ready >= 1.6 and ready <= 2.4, label)
				var deep: float = 0.0
				var worst: float = 0.0
				for i: int in range(ceili(plan.attack.length * 60)):
					var time: float = i / 60.0
					plan.solve(time)
					var grip: float = plan._attacker_line.pose_at(time).slide
					var depth: float = Rigs._weapon_in(a, a, (grip - DuelPoleClips.BUTT) * a.rig.size).x
					if depth > deep:
						deep = depth
						worst = time
				t.assert_lt(deep, 0.04, "%s at %.3f" % [label, worst])
			a.free()
			b.free()


func _clock(t: TestContext) -> void:
	for left: bool in [true, false]:
		var frames: Array[int] = []
		for speed: float in [1.0, 2.0, 1.0]:
			var play: Rigs._Play = Rigs._Play.new()
			play.start(["eira:pike", "knight_boss:pike"])
			var theatre: DuelTheatre = play.theatre
			theatre._speed = speed
			var hits: Array[int] = [0]
			var done: Array[bool] = [false]
			var perform: Callable = func() -> void:
				await theatre.strike(left, "hit", true, false, 18, func() -> void: hits[0] += 1)
				done[0] = true
			perform.call()
			var count: int = 0
			while not done[0] and count < 160:
				if frames.size() == 2 and count == 8:
					theatre.skip()
				theatre._process(1.0 / 60.0)
				if theatre._freeze > 0.0:
					t.assert_lt(absf(theatre._exchange.time() - theatre._exchange.contact), 0.0005)
				count += 1
			t.assert_eq(hits[0], 1)
			t.assert_true(done[0])
			frames.append(count)
			theatre.close()
			theatre.free()
		t.assert_true(frames[0] >= 96 and frames[0] <= 144)
		t.assert_lt(absf(frames[0] - 2 * frames[1]), 5)
		t.assert_lt(frames[2], 11)


## Sample both sides of the stop, then run through the result banner.
func _pin_and_salute(t: TestContext) -> void:
	for high: bool in [true, false]:
		var play: Rigs._Play = Rigs._Play.new()
		play.start(["eira:pike", "knight_boss:pike"])
		var theatre: DuelTheatre = play.theatre
		var winner: DuelActor = theatre._actors[int(high)]
		var loser: DuelActor = theatre._actors[int(not high)]
		var plan: DuelExchange = DuelExchange.new(winner, loser, "hit", true, false)
		var guard: DuelPose = DuelPose.new()
		var pose: DuelPose = DuelPose.new()
		DuelClips.guard(loser.style, 0.0, guard)
		plan.brace.sample(0.095, guard, guard, pose)
		t.assert_lt(pose.weapon.angle_to(guard.weapon), 0.001)
		t.assert_eq(pose.two_hand, 1.0)
		plan.reaction.sample(0.06, guard, guard, pose)
		t.assert_true(pose.hips.y < -0.10 if high else pose.hips.y > 0.05)
		t.assert_lt((pose.weapon * Vector3.UP).y, -0.20)
		var done: Array[bool] = [false]
		var perform: Callable = func() -> void:
			await theatre.strike(not high, "hit", true, true, 18, func() -> void: pass)
			await theatre.collapse(high)
			await theatre.finish(high)
			done[0] = true
		perform.call()
		var frames: int = 0
		while not done[0] and frames < 160:
			theatre._process(1.0 / 60.0)
			frames += 1
		t.assert_true(done[0] and frames >= 96 and frames <= 144)
		for i: int in range(12):
			theatre._process(1.0 / 60.0)
			t.assert_gt((winner._pose.weapon * Vector3.UP).y, 0.95)
		theatre.close()
		theatre.free()

## The pin has no flight phase. The lever takes the weight before both feet leave.
func _weight_transfer(t: TestContext) -> void:
	var guard: DuelPose = DuelPose.new()
	DuelClips.guard("pike", 0.0, guard)
	var pose: DuelPose = DuelPose.new()
	for pin: bool in [true, false]:
		for lethal: bool in [true, false]:
			var reaction: DuelClip = DuelClips.death(true, "pike") if lethal else DuelClips.heavy_hit("pike")
			DuelPoleClips.drive_back(reaction, lethal, pin, "pike")
			for frame: int in range(96):
				var time: float = frame / 120.0
				reaction.sample(time, guard, guard, pose)
				if pin or time <= 0.075 or time >= 0.34:
					t.assert_lt(minf(pose.foot_l.y, pose.foot_r.y), 0.001, "Grounded at %.3f" % time)
				if not lethal and time > 0.34:
					t.assert_lt(absf(pose.foot_l.z - pose.foot_r.z), 0.61)
			if not lethal:
				reaction.sample(0.24, guard, guard, pose)
				t.assert_lt((pose.weapon * Vector3.UP).y, 0.0)
	var rise: DuelClip = DuelPoleClips.attack("pike", true, 0.4, 0.0)
	rise.sample(0.80, guard, guard, pose)
	t.assert_gt((pose.weapon * Vector3.UP).y, 0.13)
	for style: String in ["halberd", "pike"]:
		var high: DuelClip = DuelPoleClips.attack(style, true, 0.4, 0.0, false, "knight_boss")
		high.sample(1.0, guard, guard, pose)
		t.assert_eq(pose.two_hand, 1.0 if style == "halberd" else 0.0)
