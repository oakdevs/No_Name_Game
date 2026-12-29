extends RefCounted
## Headless checks of the 3D duel's models and clips: every rig is complete, blows arrive where they should,
## planted feet stay planted, and without a display the combat screen keeps its 2D presentation.

const STEP: float = 1.0 / 120.0
const FRAME: float = 1.0 / 60.0
## The picture the played duels are measured in, and where DuelCamera expects the unit cards if there are none.
const PICTURE: Vector2 = Vector2(1920, 1080)
const CARDS_TOP: float = 842.4
## Every kind of blow, and both sides in both places: [left model, right model, blows]. A blow is
## [left attacks, outcome, critical, lethal].
const DUELS: Array[Array] = [
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false]]],
	["rowan", "brigand_1", [[true, "miss", false, false], [false, "hit", true, false]]],
	["rowan", "brigand_1", [[true, "block", false, false], [false, "block", false, false]]],
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "hit", false, true]]],
	["brigand_1", "rowan", [[true, "miss", true, false], [false, "miss", true, false], [true, "hit", true, true]]],
	["brigand_1", "rowan", [[true, "hit", false, false], [false, "hit", false, true]]],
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


## Plays a whole duel in a real DuelTheatre, frame by frame, without drawing anything.
class _Play:
	const PARTS: Array[String] = ["weapon", "shield", "head", "chest", "hips", "hand_l", "hand_r", "foot_l", "foot_r"]
	var shots: Array[_Shot] = []
	var theatre: DuelTheatre = DuelTheatre.new()
	var blade_width: Array[float] = []
	var _beat: int = -1
	var _falling: bool = false
	var _done: bool = false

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
			var knight: bool = String(duel[i]) == "rowan"
			fighters.append({"model": duel[i], "faction": "player" if knight else "enemy", "style": DuelClips.SWORD if knight else DuelClips.AXE, "terrain": "road"})
		theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0)
		for actor: DuelActor in theatre._actors:
			blade_width.append(actor.rig.blade_width)

	func step() -> void:
		theatre._process(FRAME)
		shots.append(_look())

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
		for number: Dictionary in theatre._shown:
			var box: Control = number["box"]
			shot.numbers.append(Rect2(box.position, box.size))
		return shot


var _played: Array[_Play] = []


func _plays() -> Array[_Play]:
	if _played.is_empty():
		for duel: Array in DUELS:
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


func _keys() -> Array[String]:
	var keys: Array[String] = []
	for file: String in ResourceLoader.list_directory(DuelRig.MODEL_DIR):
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
	for left: bool in [true, false]:
		for crit: bool in [true, false]:
			var a: DuelActor = _actor("rowan" if left else "brigand_1", DuelClips.SWORD if left else DuelClips.AXE, left)
			var b: DuelActor = _actor("brigand_1" if left else "rowan", DuelClips.AXE if left else DuelClips.SWORD, not left)
			var clip: DuelClip = a.fitted_attack(crit, b.position.x - a.facing().x * b.rig.body_radius * 0.55)
			a.play(clip)
			a.advance(clip.time_of(&"contact"))
			var tip: Vector3 = a.bone("weapon_tip")
			var gap: float = absf(tip.x - b.position.x)
			t.assert_true(gap < 0.45, "%s crit=%s: blade is at the target (%.2f m away)" % [a.style, crit, gap])
			t.assert_true(tip.y > 0.35 and tip.y < 1.3, "%s crit=%s: blade is at body height (%.2f)" % [a.style, crit, tip.y])
			a.free()
			b.free()


func _test_feet(t: TestContext) -> void:
	for style: String in [DuelClips.SWORD, DuelClips.GREATAXE]:
		var clips: Dictionary = {
			"attack": DuelClips.attack(style, false, 0.6), "critical": DuelClips.attack(style, true, 0.6), "flinch": DuelClips.flinch(style),
			"heavy_hit": DuelClips.heavy_hit(), "block": DuelClips.block(style == DuelClips.SWORD, style), "dodge": DuelClips.dodge(),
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
	for d: int in range(DUELS.size()):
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
	for d: int in range(DUELS.size()):
		var blows: Array = DUELS[d][2]
		for b: int in range(blows.size()):
			var from: int = 0 if blows[b][0] else 1
			var what: String = blows[b][1]
			var early: float = 0.0
			var met: bool = false
			for shot: _Shot in _plays()[d].shots:
				if shot.beat != b:
					continue
				var touch: bool = _touches(shot.flat[from]["weapon"], shot.flat[1 - from], _Play.PARTS)
				if touch and shot.since < -0.05:
					early = minf(early, shot.since)
				met = met or touch and absf(shot.since) < 0.02
			t.assert_true(early == 0.0, "Duel %d blow %d: the weapon does not cross the target before it lands (%.2f s early)" % [d, b, -early])
			t.assert_eq(met, what != "miss", "Duel %d blow %d (%s): the weapon meets the target only if it does not miss" % [d, b, what])


func _test_daylight(t: TestContext) -> void:
	for d: int in range(DUELS.size()):
		var blows: Array = DUELS[d][2]
		for b: int in range(blows.size()):
			if blows[b][1] != "miss":
				continue
			var from: int = 0 if blows[b][0] else 1
			var dark: int = 0
			for shot: _Shot in _plays()[d].shots:
				if shot.beat != b or shot.since > 0.3:
					continue
				var blade: PackedVector2Array = shot.flat[from]["weapon"]
				if _touches(blade, shot.flat[1 - from], _Play.PARTS, 24.0):
					dark += 1
			t.assert_eq(dark, 0, "Duel %d blow %d: light shows between the blade and the one who dodges" % [d, b])


func _test_ground(t: TestContext) -> void:
	for d: int in range(DUELS.size()):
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
	for d: int in range(DUELS.size()):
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
	for d: int in range(DUELS.size()):
		var last: Array = (DUELS[d][2] as Array).back()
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
			rise = maxf(rise, shot.shoulder[who] - lowest)
			lowest = minf(lowest, shot.shoulder[who])
			if shot.since > 0.10:
				# The shaft may lie in front of the near side all along, but the weapon only ever moves away.
				var covered: float = _covered(shot, who)
				least = minf(least, covered)
				back = maxf(back, covered - least)
				for part: String in ["head", "chest", "hips"]:
					if Geometry2D.is_point_in_polygon(shot.blade[who], shot.flat[who][part]):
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
	for d: int in range(DUELS.size()):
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
	while not play.theatre._picture.visible and hidden < 60:
		play.step()
		hidden += 1
	t.assert_true(hidden >= 3 and hidden < 60, "The first pictures of a new scene stay hidden (%d)" % hidden)
	t.assert_true(play.theatre._curtain.color.a > 0.9, "The curtain is still closed when the picture appears")
	for i: int in range(2):
		var actor: DuelActor = play.theatre._actors[i]
		var ring: Vector3 = play.theatre._stage._rings[i].position
		t.assert_true(ring.distance_to(actor.bone("hips") * Vector3(1, 0, 1)) < 0.25, "A fighter stands on its ring from the first picture on")
	play.theatre.close()
	play.theatre.free()
