extends RefCounted
## Both dives must keep the whole lance clear of the wing through the return to hover.

const NEEDS_TREE: bool = true

const Mounts = preload("res://tests/test_duel_mounts.gd")
const Rigs = preload("res://tests/test_duel_rigs.gd")

var _context: TestContext


func run_tests(t: TestContext) -> void:
	_context = t
	t.run_case("wing_criticals", _run)


func _run() -> void:
	var contacts: Array[float] = []
	for fighter: String in ["vexis", "wyvern_rider"]:
		var attack: DuelClip = DuelClips.attack(DuelStyles.WYVERN, true, 1.4, 0.0, false, fighter)
		contacts.append(attack.time_of(&"contact"))
		_context.assert_true(attack.thrust and attack.time_of(&"push") > 0.6, fighter + " holds before thrust")
		for channel: StringName in attack.tracks:
			var last: float = -1.0
			for k: Array in attack.tracks[channel]:
				_context.assert_true(k[0] > last, fighter + " keys in order on " + String(channel))
				last = k[0]
		var normal: int = _clock(fighter, 1.0, false)
		var quick: int = _clock(fighter, 2.0, false)
		_context.assert_true(absi(normal - 2 * quick) < 5, fighter + " double speed")
		_context.assert_true(_clock(fighter, 1.0, true) < 11, fighter + " skip releases the wait")
		for left: bool in [true, false]:
			_fitted(fighter, left, "goblin_raider", "bow", left)
			_fitted(fighter, left, "ice_king", "sword", not left)
			_fitted(fighter, left, "vexis", "lance", left)
			_fitted(fighter, left, "rowan", "sword", left)
		for fatal: bool in [true, false]:
			var recoil: DuelClip = DuelClips.death(true) if fatal else DuelClips.heavy_hit()
			DuelWingClips.struck(recoil, DuelStyles.SWORD, fatal, fighter != "vexis")
			_context.assert_true(is_equal_approx(recoil.tracks[&"chest"][0][0], DuelExchange.HELD), "chest at hit-stop")
			if fatal:
				_context.assert_true(recoil.time_of(&"fall") < recoil.tracks[&"foot_r"].back()[0], "back down before heels")
	_context.assert_true(contacts[0] != contacts[1], "The riders choose different attacks")


func _fitted(key: String, left: bool, foe: String, style: String, kill: bool) -> void:
	var name: String = "%s %s against %s, lethal %s" % [key, "left" if left else "right", foe, kill]
	var a: DuelActor = DuelActor.new()
	var b: DuelActor = DuelActor.new()
	a.setup(key, "enemy", "lance", left, DuelMount.HOME)
	b.setup(foe, "player", style, not left, DuelMount.home(foe, DuelTheatre.HOME))
	a.advance(0.0)
	b.advance(0.0)
	var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, kill)
	var c: DuelClip = plan.attack
	var pause: Vector2 = DuelTheatre._pause(plan)
	var end: float = c.time_of(&"free") + pause.x + pause.y * 0.65
	_context.assert_true(end >= 1.6 and end <= 2.4, name + " duration")
	plan.solve(plan.contact)
	_context.assert_true(plan._along_the_blade() <= 0.0, name + " contact %.3f m" % plan._along_the_blade())
	if foe == "rowan":
		var drop: float = a.bone("hand_r").y - a.bone("weapon_tip").y
		if key == "vexis":
			_context.assert_true(drop > 0.4, name + " driving down")
			var last: Vector3 = Vector3.ZERO
			for j: int in range(-12, 1):
				plan.solve(plan.contact + j * 0.02)
				var tip: Vector3 = a.bone("weapon_tip")
				if j > -12:
					_context.assert_true((tip - last).dot(a.facing()) > 0.04 and tip.y < last.y, name + " descending diagonal")
				last = tip
		else:
			# On a bigger animal the rider sits higher and has to point a little further down.
			_context.assert_true(drop < 0.2 + (a.rig.mount.size - 1.0) * DuelWyvern.RISES, name + " level bank %.2f m" % drop)
			_context.assert_true(animal_reach(a) > 0.25, name + " leading foot")
		for j: int in range(46):
			plan.solve(plan.contact + j / 60.0)
			_context.assert_true(Rigs._weapon_in(b, b, 0.14).x <= 0.0, name + " defender at " + str(j))
	a.solve_clip(c, plan.contact + 0.07)
	_context.assert_true(((a._probe as DuelWingPose).ride_rot.z < -15.0) == (key != "vexis"), name + " bank through release")
	a.solve_clip(c, plan.contact + 0.68)
	_context.assert_true((a._probe.hand_r.y > 0.5) == kill, name + " held flourish")
	var held: Vector3 = a.bone("hips")
	a.solve_clip(c, plan.contact + 0.52)
	if kill:
		_context.assert_true(a.bone("hips").distance_to(held) < 0.01, name + " stationary finish")
	_context.assert_true((a._probe.hand_r.y > 0.5) == kill, name + " finish")
	var animal: DuelMount = a.rig.mount
	var parts: Dictionary = {}
	for id: int in animal._hulls:
		var part: String = animal._skel.get_bone_name(id)
		if part.begins_with("wing_") or part.begins_with("wfore_") or part.begins_with("whand_") or part.begins_with("finger_") or part.begins_with("thumb_") or part.begins_with("neck_") or part in ["body", "head", "jaw", "chest"]:
			parts[id] = Mounts._Room.new(animal._hulls[id])
	var low: float = INF
	var deepest: float = 0.0
	var where: String = ""
	for i: int in range(ceili(c.length * 60.0)):
		var time: float = i / 60.0
		a.solve_clip(c, time)
		for point: Vector3 in animal.outline():
			low = minf(low, point.y)
		var weapon: Transform3D = a.rig.bone_transform("weapon")
		for id: int in parts:
			var local: Transform3D = animal._grown(animal._xf[id]).affine_inverse() * weapon
			if local.origin.length() > 1.45:
				continue
			var room: Mounts._Room = parts[id]
			var fist: Vector3 = animal._grown(animal._xf[id]).affine_inverse() * a.rig.bone_position("hand_r")
			var tip: Vector3 = animal._grown(animal._xf[id]).affine_inverse() * a.rig.bone_position("weapon_tip")
			for k: int in range(-6, 13):
				var beyond: float = room.depth(fist.lerp(tip, k / 12.0))
				_context.assert_lt(beyond * animal.size, 0.02 if animal.size == 1.0 else 0.11, name + " shaft extension")
			for j: int in range(49):
				var point: Vector3 = local.origin + local.basis.y * lerpf(-a.rig.butt, a.rig.reach, j / 48.0)
				var depth: float = room.depth(point)
				if depth > deepest:
					deepest = depth
					where = "%s at %.3f" % [animal._skel.get_bone_name(id), time]
		_context.assert_true(Rigs._weapon_in(a, a, 0.14).x <= 0.0, "%s rider at %.3f" % [name, time])
	if foe == "rowan":
		for outcome: String in ["miss", "block"]:
			var stopped: DuelExchange = DuelExchange.new(a, b, outcome, true, false)
			stopped.solve(stopped.contact)
			if outcome == "miss":
				_context.assert_true(stopped._along_the_blade() > 0.0, name + " dodge")
			else:
				var at: Vector3 = a.bone("hips")
				stopped.solve(stopped.contact + 0.005)
				_context.assert_true(a.bone("hips").distance_to(at) < 0.04, name + " shield catch")
	_context.assert_true(deepest <= (0.0 if animal.size == 1.0 else 0.075), "%s %.4f m in %s" % [name, deepest, where])
	_context.assert_true(low >= -0.004, name + " mount ground " + str(low))
	a.free()
	b.free()


func _clock(fighter: String, speed: float, skip: bool) -> int:
	var play: Rigs._Play = Rigs._Play.new()
	play.start(["rowan", fighter + ":lance"])
	var theatre: DuelTheatre = play.theatre
	theatre._speed = speed
	var hits: Array[int] = [0]
	var done: Array[bool] = [false]
	var perform: Callable = func() -> void:
		await theatre.strike(false, "hit", true, false, 18, func() -> void: hits[0] += 1)
		done[0] = true
	perform.call()
	var frames: int = 0
	var wind: float = 0.0
	var seen: bool = false
	var first: Vector2 = Vector2.INF
	var drift: float = 0.0
	while not done[0] and frames < 160:
		if skip and frames == 8:
			theatre.skip()
		theatre._process(1.0 / 60.0)
		if theatre._freeze > 0.0:
			var q: Vector2 = theatre._camera.picture_position(theatre._show.impact)
			if first == Vector2.INF:
				first = q
			drift = maxf(drift, q.distance_to(first))
		wind = maxf(wind, theatre._actors[0].rig.updraft)
		for actor: DuelActor in theatre._actors:
			for point: Vector3 in actor.outline(["head"]):
				var q: Vector2 = theatre._camera.picture_position(point)
				_context.assert_true(Rect2(0, 0, 1, 1).has_point(q), fighter + " head in picture")
		for number: Dictionary in theatre._shown:
			seen = true
			var box: Control = number["box"]
			var drawn: Vector2 = box.size * box.scale
			var place: Rect2 = Rect2(box.position + box.pivot_offset - drawn * 0.5, drawn)
			_context.assert_true(Rect2(Vector2.ZERO, theatre.size).grow(0.01).encloses(place), fighter + " number in picture")
		frames += 1
	_context.assert_true(hits[0] == 1 and done[0], fighter + " completes with one contact")
	if not skip:
		_context.assert_true(first != Vector2.INF and drift < 0.03, fighter + " hold on armour")
		_context.assert_true(seen, fighter + " shows damage")
		_context.assert_true(wind > 0.9 and theatre._actors[0].rig.updraft == 0.0 and theatre._actors[0].rig.wing_wind == 0.0, fighter + " gust subsides")
		_context.assert_true(frames * speed >= 96 and frames * speed <= 144, fighter + " timing")
	theatre.close()
	theatre.free()
	return frames


func animal_reach(a: DuelActor) -> float:
	var animal: DuelMount = a.rig.mount
	return animal.bone("htoe_r").z - animal.bone("htoe_l").z
