extends RefCounted
## Check the join between getting caught and recoiling in the fitted shot.

const NEEDS_TREE: bool = true

const MagicTests = preload("res://tests/test_duel_magic.gd")

var _context: TestContext


func run_tests(t: TestContext) -> void:
	_context = t
	t.run_case("fitted_casts", _run)
	t.run_case("element_reactions", _elements)
	t.run_case("caster_joins", _performances)
	t.run_case("caster_dodge", _dodge)
	t.run_case("caster_clock_left", _clock.bind(true))
	t.run_case("caster_clock_right", _clock.bind(false))


func _run() -> void:
	for pair: Array in [["maren", "malakor"], ["zogzog", "armory_acolyte"], ["akane", "veil_queen"], ["amara", "fizzik"], ["wren", "neris"], ["trial_hexer", "frost_caster"]]:
		for left: bool in [true, false]:
			var a: DuelActor = DuelActor.new()
			var b: DuelActor = DuelActor.new()
			var home: float = DuelTheatre.HOME if left else DuelTheatre.APART[1]
			a.setup(pair[0], "player", DuelStyles.TOME, left, home)
			b.setup(pair[1], "enemy", DuelStyles.TOME, not left, home)
			_shot(a, b)
			_shot(b, a)
			a.free()
			b.free()


func _shot(a: DuelActor, b: DuelActor) -> void:
	var name: String = a.rig.key + " against " + b.rig.key
	var shot: DuelExchange = DuelExchange.new(a, b, "hit", true, false)
	var kill: DuelExchange = DuelExchange.new(a, b, "hit", true, true)
	_context.assert_true(shot.release == kill.release and shot.contact == kill.contact, name + " same timing")
	_context.assert_true(shot.release == (0.82 if DuelMagicClips.has_shaft(a.style) else 0.76), name + " signature")
	for plan: DuelExchange in [shot, kill]:
		var c: DuelClip = plan.attack
		var pause: Vector2 = DuelTheatre._pause(plan)
		var duration: float = c.time_of(&"free") + pause.x + pause.y * 0.65
		_context.assert_true(duration >= 1.6 and duration <= 2.4, name + " duration %.3f" % duration)
		for channel: StringName in c.tracks:
			var previous: float = -1.0
			for key: Array in c.tracks[channel]:
				_context.assert_true(key[0] > previous, name + " order " + String(channel))
				previous = key[0]
		plan.solve(plan.release)
		_context.assert_true(a.focus().distance_to(plan.flight[0].origin) < 0.001, name + " leaves the hand")
		plan.solve(plan.contact + DuelExchange.HELD)
		var local: Vector3 = b.transform.affine_inverse() * plan.arrow_at(plan.contact).origin
		var gap: float = INF
		for part: String in ["head", "chest", "hips"]:
			gap = minf(gap, b.rig.distance_to(part, local))
		_context.assert_true(gap < 0.02, name + " burst %.3f" % gap)
		_clearance(plan)
	var end: float = shot.attack.time_of(&"free")
	shot.solve(end)
	var wrist: Vector3 = a.bone("hand_r")
	kill.solve(end)
	_context.assert_true(wrist.distance_to(a.bone("hand_r")) > 0.035, name + " kill finish")


func _clearance(plan: DuelExchange) -> void:
	for actor: DuelActor in [plan.attacker, plan.target]:
		var low: float = INF
		var body: float = INF
		var face: float = INF
		var where: float = 0.0
		var at: float = 0.0
		var start: float = 0.0 if actor == plan.attacker else plan.brace_at
		var end: float = plan.attack.length if actor == plan.attacker else plan.contact + 1.0
		for frame: int in range(floori(start * 60), ceili(end * 60) + 1):
			var time: float = frame / 60.0
			plan.solve(time)
			for q: Vector3 in actor.rig.outline(["weapon", "shield", "weapon_l"]):
				low = minf(low, q.y)
				var d: float = actor.rig.distance_to("head", q)
				if d < face:
					face = d
					where = time
				d = minf(actor.rig.distance_to("chest", q), actor.rig.distance_to("hips", q))
				if d < body:
					body = d
					at = time
		var name: String = actor.rig.key + (" casts" if actor == plan.attacker else " struck")
		_context.assert_true(low > -0.004, name + " floor %.3f" % low)
		_context.assert_true(face >= 0.0, name + " face %.3f at %.3f" % [face, where])
		_context.assert_true(body >= 0.0, name + " torso %.3f at %.3f" % [body, at])


func _dodge() -> void:
	var a: DuelActor = DuelActor.new()
	a.setup("zogzog", "enemy", DuelStyles.TOME, false, DuelTheatre.HOME)
	for extra: float in [0.0, 0.3, 0.6]:
		var c: DuelClip = DuelMagicClips.dodge(a.style, extra)
		for frame: int in range(50):
			a.solve_clip(c, frame / 60.0)
			var p: DuelPose = a.probed_pose()
			_context.assert_true(p.foot_l.distance_to(p.foot_r) < 0.36, "Zogzog keeps both boots under him")
	a.free()


## Exercise the real theatre clock and the skip path on each side of release.
func _clock(left: bool) -> void:
	var normal: int = 0
	for trial: int in range(4):
		var play: MagicTests._Cast = MagicTests._Cast.new()
		play.start(["maren:tome:fire", "malakor:tome:dark", [], 2])
		var theatre: DuelTheatre = play.theatre
		theatre._speed = 2.0 if trial == 1 else 1.0
		var hits: Array[int] = [0]
		var done: Array[bool] = [false]
		var cast: Callable = func() -> void:
			await theatre.strike(left, "hit", true, not left, 18, func() -> void: hits[0] += 1)
			done[0] = true
		cast.call()
		var frames: int = 0
		while not done[0] and frames < 160:
			if trial == 2 and frames == 9 or trial == 3 and frames == 55:
				theatre.skip()
			theatre._process(1.0 / 60.0)
			frames += 1
		_context.assert_true(done[0] and hits[0] == 1, "One contact per cast")
		match trial:
			0:
				normal = frames
				_context.assert_true(frames >= 96 and frames <= 144, "Normal speed")
			1:
				_context.assert_true(absi(normal - frames * 2) < 5, "Double speed")
			2, 3:
				_context.assert_true(frames <= (11 if trial == 2 else 57), "Skip during charge or flight")
		theatre.close()
		theatre.free()


func _elements() -> void:
	for pair: Array in [["maren", "malakor", "fire"], ["maren", "veil_queen", "fire"], ["veil_queen", "maren", "dusk"], ["armory_acolyte", "wren", "miasma"], ["wren", "armory_acolyte", "gale"], ["zogzog", "rowan", "dark"]]:
		var a: DuelActor = DuelActor.new()
		var b: DuelActor = DuelActor.new()
		a.setup(pair[0], "player", DuelStyles.TOME, true, DuelTheatre.APART[0])
		b.setup(pair[1], "enemy", DuelStyles.SWORD if pair[1] == "rowan" else DuelStyles.TOME, false, DuelTheatre.APART[0])
		a.spell = pair[2]
		for kill: bool in [false, true]:
			var p: DuelExchange = DuelExchange.new(a, b, "hit", true, kill)
			_clearance(p)
			for clip: DuelClip in [p.attack, p.reaction]:
				for channel: StringName in clip.tracks:
					var prev: float = -1.0
					for k: Array in clip.tracks[channel]:
						_context.assert_true(k[0] > prev, a.spell + " order " + String(channel))
						prev = k[0]
			p.solve(p.contact + DuelExchange.HELD)
			var point: Vector3 = b.transform.affine_inverse() * p.struck
			_context.assert_true(minf(b.rig.distance_to("hips", point), b.rig.distance_to("chest", point)) < 0.02, a.spell + " contact")
			if a.spell == DuelSpells.FIRE:
				_context.assert_true(p.reaction.tracks[&"foot_l"][0][0] > DuelExchange.HELD, "Fire holds the toe")
				_context.assert_true(p._target_line.pose_at(p.contact + DuelExchange.HELD).hips.y <= 0.0, "Fire compresses before lift")
			if a.spell == DuelSpells.DARK:
				_context.assert_true(p.arrow_at(p.contact - 1.0 / 60.0).origin.distance_to(p.struck) < 0.08, "Dark reaches the breastplate")
			if a.spell == DuelSpells.GALE:
				_context.assert_true(p._target_line.pose_at(p.contact + DuelExchange.HELD).hand_r.y < 0.0, "book trails below shoulder")
				a.solve_clip(p.attack, p.release + 2.0 / 60.0)
				_context.assert_true(a.probed_pose().hand_r.z > 0.75, "open palm stays forward")
			if a.spell == DuelSpells.DUSK:
				a.solve_clip(p.attack, 0.45)
				_context.assert_true(a.probed_pose().hand_l.z > 0.80, "low claw clears the robe")
			if kill and a.spell == DuelSpells.DUSK:
				var previous: Vector3 = Vector3.ZERO
				for frame: int in range(16):
					p.solve(p.contact + frame / 60.0)
					var shaft: Vector3 = (b.bone("weapon_tip") - b.bone("weapon_base")).normalized()
					if frame > 0:
						_context.assert_true(rad_to_deg(previous.angle_to(shaft)) < 20.0, "staff turns gradually through lift")
					previous = shaft
			if kill and a.spell in [DuelSpells.GALE, DuelSpells.DUSK]:
				a.solve_clip(p.attack, p.contact + 0.90)
				var salute: DuelPose = a.probed_pose()
				_context.assert_true(maxf(salute.hand_l.y, salute.hand_r.y) > 0.75, "salute before banner")
			if a.spell == DuelSpells.MIASMA:
				_context.assert_true(p.arrow_at(p.contact).origin.distance_to(p.struck) < 0.001, "fog rises to the burst")
			if kill and a.spell == DuelSpells.DARK:
				p.solve(p.contact + 0.60)
				_context.assert_true(absf(a.bone("head").x - a.bone("weapon_tip").x) > 0.20, "gem clear of face")
				_context.assert_true(absf(a.rig.weapon_low_point()[0].y) < 0.005, "butt touches ground")
		a.free()
		b.free()


## Watch the joins between blows as well as the fitted clips. In particular the early
## catch in Gale must finish rolling the boot before the sole takes the weight.
func _performances() -> void:
	var rigs: RefCounted = MagicTests.RIGS.new()
	var fights: Array[Array] = [
		["maren:tome:fire", "veil_queen:tome:dusk", [[true, "hit", true, false], [false, "hit", true, true]], 1],
		["rowan:sword", "zogzog:tome:dark", [[false, "hit", true, false], [true, "miss", false, false], [false, "hit", true, true]], 1],
		["wren:tome:gale", "armory_acolyte:tome:miasma", [[true, "hit", true, false], [false, "hit", true, false], [true, "hit", true, true]], 2],
	]
	for duel: Array in fights:
		var play: MagicTests._Cast = MagicTests._Cast.new()
		play.run(duel)
		rigs._cast.append(duel)
		rigs._played.append(play)
	var t: TestContext = _context
	rigs._test_fall(t)
	rigs._test_framing(t)
	rigs._test_soles(t)
	rigs._test_numbers(t)
	rigs._test_number_edges(t)
	rigs._test_ground(t)
