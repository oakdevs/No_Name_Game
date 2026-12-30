extends RefCounted
## Three fitted charges on foot and mounted targets.

const NEEDS_TREE: bool = true

var _context: TestContext


func run_tests(t: TestContext) -> void:
	_context = t
	t.run_case("mounted_clock", _run)
	t.run_case("mounted_charges", _charges)


func _run() -> void:
	for rider: String in ["aldric", "cavalier_1", "paladin_sword"]:
		var normal: int = _clock(rider, 1.0)
		var fast: int = _clock(rider, 2.0)
		_context.assert_true(absi(normal - fast * 2) < 5, rider + " double speed")
		_context.assert_true(_clock(rider, 1.0, 8) < 11, rider + " skip during the hold")
		_context.assert_true(_clock(rider, 1.0, 55) < 58, rider + " skip at contact")


func _charges() -> void:
	for key: String in ["aldric", "cavalier_1", "paladin", "aldric_sword", "cavalier_1_sword", "paladin_sword"]:
		for left: bool in [true, false]:
			var a: DuelActor = DuelActor.new()
			_context.assert_true(a.setup(key, "player", DuelStyles.RIDER, left, DuelMount.HOME), key)
			for foe: String in ["goblin_raider", "ice_king", "aldric", "paladin", "cavalier_1"]:
				var b: DuelActor = DuelActor.new()
				var style: String = DuelStyles.BOW if foe == "goblin_raider" else DuelStyles.SWORD
				_context.assert_true(b.setup(foe, "enemy", style, not left, DuelMount.home(foe, DuelTheatre.HOME)), foe)
				_charge(a, b)
				b.free()
			a.free()


func _charge(a: DuelActor, b: DuelActor) -> void:
	var pair: String = "%s against %s" % [a.rig.key, b.rig.key]
	var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, false)
	var c: DuelClip = plan.attack
	var kill: DuelExchange = DuelExchange.new(a, b, "hit", true, true)
	var again: DuelExchange = DuelExchange.new(a, b, "hit", true, false)
	_context.assert_true(c.tracks == again.attack.tracks, pair + " changed on replay")
	for channel: StringName in c.tracks:
		var last: float = 0.0
		for k: Array in c.tracks[channel]:
			_context.assert_true(float(k[0]) >= last, pair + " out of order " + String(channel))
			last = float(k[0])
	var held: DuelRidePose = plan._attacker_line.pose_at(0.40) as DuelRidePose
	var pitch: float = -held.ride_rot.x
	if a.style == DuelStyles.RIDER_SWORD:
		_context.assert_true(pitch > 18 and held.hand_r.y > 0.35 and not c.thrust, pair + " lost the high cut")
	elif a.rig.key == "aldric":
		_context.assert_true(pitch > 40 and c.thrust, pair + " lost the rear")
	else:
		_context.assert_true(pitch < 14 and held.hand_r.z < -0.35 and c.thrust, pair + " lost the couch")
	var bound: DuelRidePose = plan._attacker_line.pose_at(plan.contact - 0.065) as DuelRidePose
	var hit: DuelRidePose = plan._attacker_line.pose_at(plan.contact) as DuelRidePose
	var after: DuelRidePose = plan._attacker_line.pose_at(plan.contact + 0.11) as DuelRidePose
	_context.assert_true(after.run - hit.run > 0.34, pair + " stride stops on contact")
	if not c.thrust:
		_context.assert_true((after.weapon * Vector3.UP).y < -0.4 and after.hand_r.z < 0, pair + " cut did not pass the stirrup")
	elif a.rig.key == "aldric":
		_context.assert_true(bound.hand_r.y > 0.50 and (bound.weapon * Vector3.UP).y < 0, pair + " lost the plunge")
	else:
		_context.assert_true(bound.hand_r.y < -0.30 and bound.chest.x > 10, pair + " lost the tuck")
	var bank: DuelRidePose = plan._attacker_line.pose_at(c.time_of(&"halt") + 0.13) as DuelRidePose
	_context.assert_true(bank.chest.z > 6 and bank.ride_rot.z > 5, pair + " lost the bank")
	_context.assert_true(c.time_of(&"free") - c.time_of(&"halt") < 0.88, pair + " long return")
	if b.rig.mount != null:
		var catch: DuelRidePose = plan._target_line.pose_at(plan.contact + 0.23) as DuelRidePose
		if not c.thrust:
			var loose: DuelRidePose = kill._target_line.pose_at(kill.contact + 0.17) as DuelRidePose
			_context.assert_true(loose.hips.z < -0.68, pair + " fell across the neck")
		elif a.rig.key == "aldric":
			_context.assert_true(hit.hand_r.y > 0.72 and (hit.weapon * Vector3.UP).y < -0.18, pair + " shallow plunge")
			_context.assert_true(catch.chest.x > 25 and catch.ride_rot.x > 0, pair + " missed the fold")
		else:
			_context.assert_true(bound.chest.x > 24 and bound.hand_r.z > 0.25 and bound.slide > 0.12, pair + " short reach")
			_context.assert_true(catch.ride_rot.x < -20, pair + " lost the shove")
		var thrown: DuelRidePose = kill._target_line.pose_at(kill.contact + 0.215) as DuelRidePose
		_context.assert_true(thrown.seat < 0.01, pair + " still seated")
		_context.assert_true((thrown.hips_rot.z > 45) != c.thrust, pair + " wrong fall")
	var salute: DuelRidePose = kill._attacker_line.pose_at(kill.attack.time_of(&"free")) as DuelRidePose
	_context.assert_true(salute.hand_r.y > 0.5 and absf(salute.ride_rot.y) < 50, pair + " lost the salute")
	_context.assert_true(salute.hand_r.z < -0.45 and salute.head.x > 12, pair + " salute across face")
	var halt: float = c.time_of(&"halt") + 0.10
	_context.assert_true(kill._attacker_line.pose_at(halt).hand_r.y > plan._attacker_line.pose_at(halt).hand_r.y + 0.4, pair + " lost the finish")
	for move: DuelExchange in [plan, kill]:
		var ready: float = move.attack.time_of(&"free") + (0.38 if move.lethal else 0.30)
		_context.assert_true(ready >= 1.6 and ready <= 2.4, pair + " ready at %.3f" % ready)
		move.solve(move.contact)
		var gap: float = move._along_the_blade()
		_context.assert_true(gap < 0.035, pair + " gap %.4f" % gap)
		var deepest: float = 0.0
		for frame: int in range(ceili(move.attack.length * 60.0)):
			a.solve_clip(move.attack, frame / 60.0)
			var tip: Vector3 = a.rig.bone_position("weapon_tip")
			var base: Vector3 = a.rig.bone_position("weapon_base")
			for k: int in range(17):
				var q: Vector3 = base.lerp(tip, k / 16.0)
				for part: String in ["head", "chest", "hips"]:
					deepest = maxf(deepest, -a.rig.distance_to(part, q))
		_context.assert_true(deepest < 0.02, pair + " weapon in own body %.4f" % deepest)


## A skip before or during the freeze must leave exactly one result.
func _clock(key: String, speed: float, skip_at: int = -1) -> int:
	var stage: DuelTheatre = DuelTheatre.new()
	stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
	stage.size = Vector2(1280, 720)
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	var fighters: Array[Dictionary] = [
		{"model": key, "style": DuelStyles.RIDER, "faction": "player", "terrain": "road"},
		{"model": "cavalier_1", "style": DuelStyles.RIDER, "faction": "enemy", "terrain": "road"},
	]
	stage.set_up(fighters, DuelCasting.PLAIN_MOOD, speed, 1)
	var hits: Array[int] = [0]
	var done: Array[bool] = [false]
	var play: Callable = func() -> void:
		await stage.strike(true, "hit", true, false, 18, func() -> void: hits[0] += 1)
		done[0] = true
	play.call()
	var frames: int = 0
	while not done[0] and frames < 160:
		if frames == skip_at:
			stage.skip()
		stage._process(1.0 / 60.0)
		frames += 1
	_context.assert_true(hits[0] == 1 and done[0], key + " must resolve once")
	if skip_at < 0:
		_context.assert_true(frames * speed >= 96 and frames * speed <= 144, key + " return at frame %d" % frames)
	stage.close()
	stage.free()
	return frames
