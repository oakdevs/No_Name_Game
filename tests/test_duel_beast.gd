extends RefCounted

const NEEDS_TREE: bool = true


func run_tests(t: TestContext) -> void:
	t.run_case("hyena_performances", func() -> void: _check(t))
	t.run_case("hyena_vault", func() -> void: _vault(t))
	t.run_case("hyena_clock", func() -> void: _clock(t))
	t.run_case("hyena_paired_reactions", func() -> void: _paired(t))
	t.run_case("hyena_companion", func() -> void: _companion(t))
	t.run_case("hyena_ground_contact", func() -> void: _ground(t))
	t.run_case("hyena_weight_transfer", func() -> void: _weight(t))
	t.run_case("hyena_fitted_exchange", func() -> void: _exchange(t))
	t.run_case("hyena_theatre", func() -> void: _theatre(t))
	t.run_case("hyena_purchase", func() -> void: _purchase(t))


## Use the solved back, since grip and leg reach can both move it off the keys.
func _vault(t: TestContext) -> void:
	var peaks: Array[float] = []
	for big: bool in [false, true]:
		var a := DuelBeast.new()
		a.load_hyena()
		var clip := DuelBeastClips.attack(big)
		a.play(clip)
		var top := -INF
		var catch := roundi(60.0 * clip.time_of(&"land"))
		var touch_height := 0.0
		var release := Vector3.ZERO
		for f: int in range(1, catch + 4):
			a.advance(1.0 / 60.0)
			if a.elapsed <= clip.time_of(&"contact"):
				top = maxf(top, a.bone("body").y)
			if f == roundi(60.0 * clip.time_of(&"release")):
				release = a.bone("body")
			if f == catch:
				t.assert_true(release.z - a.bone("body").z < 0.36, "Short push away from chest")
				touch_height = a.bone("body").y
				t.assert_true(a.planted.fl and not a.planted.hl and not a.planted.hr, "Forepaw catches the fall")
		t.assert_true(touch_height - a.bone("body").y > 0.04, "Compresses after landing")
		peaks.append(top)
		a.free()
	print("Attack and critical peak heights ", peaks)
	t.assert_true(peaks[1] - peaks[0] > 0.30, "Critical clears the ordinary leap by a body height")


func _clock(t: TestContext) -> void:
	var a := DuelBeast.new()
	var b := DuelBeast.new()
	a.load_hyena()
	b.load_hyena()
	var clip := DuelBeastClips.attack(true)
	var events: Array[StringName] = []
	a.moment.connect(func(_beast: DuelBeast, event: StringName) -> void: events.append(event))
	a.play(clip)
	b.play(clip)
	var gap := 0.0
	for i: int in ceili(clip.length * 30.0):
		a.advance(1.0 / 30.0)
		for j: int in 4:
			b.advance(1.0 / 120.0)
		for k: int in a._xf.size():
			gap = maxf(gap, a._xf[k].origin.distance_to(b._xf[k].origin))
	t.assert_true(events.count(&"contact") == 1, "One contact event")
	t.assert_true(gap < 0.0001, "Same position at 30 and 120 Hz")
	print("Clock drift ", gap)
	# Cross the contact in a single long update and inspect the pose in the callback.
	var samples: Array[Vector3] = []
	b.moment.connect(func(beast: DuelBeast, event: StringName) -> void:
		if event == &"contact":
			samples.append(beast.bone("bite"))
	)
	var target := Vector3(0.02, 0.59, 2.25)
	b.play(DuelBeastClips.attack(false, target))
	b.advance(1.04)
	t.assert_true(samples.size() == 1 and samples[0].distance_to(target) < 0.001, "Event sees actual contact pose")
	a.free()
	b.free()


## Independent of the solver's stance flags. Follow the sole through
## the whole interval including its approach and departure below 4 mm.
func _ground(t: TestContext) -> void:
	var a := DuelBeast.new()
	a.load_hyena()
	var drift := 0.0
	var low := INF
	var marks := {}
	for clip: DuelBeastClips.Motion in [DuelBeastClips.attack(), DuelBeastClips.attack(true),
			DuelBeastClips.miss(), DuelBeastClips.hit(), DuelBeastClips.dodge(),
			DuelBeastClips.fall(), DuelBeastClips.victory()]:
		a.play(clip)
		for frame: int in range(roundi(240.0 * clip.length) + 2):
			a.advance(1.0 / 240.0)
			for leg: String in DuelMount.LEGS:
				var id := a._hoof_bone(leg)
				var sole := a._xf[id]
				var bottom := INF
				for point: Vector3 in a._hulls[id]:
					bottom = minf(bottom, (sole * point).y)
				low = minf(low, bottom)
				if bottom >= 0.004:
					marks.erase(leg)
					continue
				var pad := sole * Vector3(0.0, -a._rest[id].origin.y, 0.0)
				if not marks.has(leg):
					marks[leg] = pad
				drift = maxf(drift, pad.distance_to(marks[leg]))
	print("Ground check at 240 Hz, minimum ", low, ", maximum drift ", drift)
	t.assert_true(drift < 0.01, "Paw stays in place throughout contact")
	t.assert_true(low >= 0.0, "Paw hull clears the ground between film frames")
	a.free()


func _check(t: TestContext) -> void:
	var a := DuelBeast.new()
	t.assert_true(a.load_hyena(), "Hyena loads")
	var clips := {"guard": null, "attack": DuelBeastClips.attack(), "critical": DuelBeastClips.attack(true),
		"hit": DuelBeastClips.hit(), "dodge": DuelBeastClips.dodge(), "miss": DuelBeastClips.miss(),
		"fall": DuelBeastClips.fall(), "victory": DuelBeastClips.victory()}
	for label: String in clips:
		var clip: DuelBeastClips.Motion = clips[label]
		if clip:
			a.play(clip)
		var first_bound := 0.0
		var push := roundi(clip.time_of(&"push") * 60.0) if clip else 0
		var planted := {}
		var low := INF
		var below := ""
		var slip := 0.0
		var worst := ""
		var speed := 0.0
		var fast := ""
		var stretch := 0.0
		var bend := INF
		var local_speed := 0.0
		var landings := {"fl": 0, "fr": 0, "hl": 0, "hr": 0}
		var frames := roundi(clip.length * 60.0) if clip else 480
		for frame: int in range(1, frames + 1):
			var previous_jaw := a.pose.jaw
			var prev: Array[Transform3D] = a._xf.duplicate()
			a.advance(1.0 / 60.0)
			if label == "hit" and frame == roundi(60.0 * clip.time_of(&"stagger")):
				t.assert_true(a.bone("body").x < -0.35, "Blow throws the body sideways")
				t.assert_true(a.planted.fl and a.planted.hl and a.planted.hr and a.bone("fhoof_r").y > 0.08, "Stumbles on three paws")
			if label in ["attack", "critical"] and frame == roundi(60.0 * clip.time_of(&"contact")):
				t.assert_true(previous_jaw > 20.0, "Jaw open one frame before contact")
				print(label, " bite ", a.bone("bite"), " jaw ", a.pose.jaw)
				t.assert_true(a.bone("bite").distance_to(clip.aim) < 0.001 and a.pose.jaw < 0.01, "Teeth close on target")
			for leg: String in DuelMount.LEGS:
				var side := leg[1]
				var h := leg[0] == "h"
				var start := a.bone(("hfem_" if h else "fhum_") + side)
				var pivot := a.bone(("hshin_" if h else "farm_") + side)
				var end := a.bone(leg[0] + "pas_" + side)
				if h:
					pivot += end - a.bone("hcan_" + side)
				var axis := start.direction_to(end)
				var forward := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(a.pose.ride_rot.y))
				bend = minf(bend, (pivot - start).slide(axis).dot(forward) * (1.0 if h else -1.0))
				var pad := a._xf[a._hoof_bone(leg)].origin
				if a.planted[leg]:
					if not planted.has(leg):
						planted[leg] = pad
						if clip and frame > 1 and frame < clip.time_of(&"contact") * 60.0:
							landings[leg] += 1
					var drift := pad.distance_to(planted[leg])
					if drift > slip:
						slip = drift
						worst = "%s %d" % [leg, frame]
				else:
					planted.erase(leg)
			for i: int in a._xf.size():
				var parent := a._parent[i]
				if parent < 0:
					continue
				var at := a._xf[i]
				var change := rad_to_deg(prev[i].basis.get_rotation_quaternion().angle_to(at.basis.get_rotation_quaternion()))
				var old := prev[parent].basis.inverse() * prev[i].basis
				var now := a._xf[parent].basis.inverse() * at.basis
				local_speed = maxf(local_speed, rad_to_deg(old.get_rotation_quaternion().angle_to(now.get_rotation_quaternion())))
				if frame >= push - 31 and frame < push - 16:
					first_bound = maxf(first_bound, change)
				if change > speed:
					speed = change
					fast = "%s %d" % [a._skel.get_bone_name(i), frame]
				if parent != a._id.root:
					var span := a._rest[i].origin.distance_to(a._rest[parent].origin)
					stretch = maxf(stretch, absf(at.origin.distance_to(a._xf[parent].origin) - span))
				for q: Vector3 in at * (a._hulls.get(i, PackedVector3Array()) as PackedVector3Array):
					if q.y < low:
						low = q.y
						below = "%s %d" % [a._skel.get_bone_name(i), frame]
		if label in ["attack", "critical"]:
			print(label, " first bound degrees ", first_bound)
			t.assert_true(first_bound < 33.0, "First bound spreads the leg folds over several frames")
			for leg: String in landings:
				t.assert_true(landings[leg] >= 2, "Two strides on " + leg)
		t.assert_true(a.motion == null and a.pose.ride.is_equal_approx(a._idle.ride) and a.pose.poll.is_equal_approx(a._idle.poll), label + " ends in live guard")
		t.assert_true(bend > 0.0, label + " knees forward, elbows back")
		print("local ", local_speed, " bend ", bend)
		print(label, " ", frames, " low ", low, " ", below, " slip ", slip, " ", worst, " deg ", speed, " ", fast, " span ", stretch)
		t.assert_true(low >= 0.0, label + " above floor")
		t.assert_true(slip < 0.01, label + " planted paws")
		t.assert_true(stretch < 0.0001, label + " fixed lengths")
		t.assert_true(local_speed < 50.0, label + " local joint change")
		t.assert_true(speed < 40.0, label + " continuous rotations")
	a.free()


## Match the stage placement used by the reel. Follow a point on the
## chest in local bone coordinates throughout the grip.
func _paired(t: TestContext) -> void:
	for kind: String in ["attack", "critical", "miss"]:
		var big := kind == "critical"
		var evade := kind == "miss"
		var a := DuelBeast.new()
		a.load_hyena()
		a.rotation.y = PI / 2.0
		a.position.x = -1.13
		var r := DuelActor.new()
		t.assert_true(r.setup("brigand", "enemy", "axe", false, 1.36), "Brigand loads")
		r.position.z = -0.365
		var clip := DuelBeastClips.miss() if evade else DuelBeastClips.attack(big)
		var contact := roundi(clip.time_of(&"contact") * 60.0)
		a.play(clip)
		r.play(DuelBeastClips.defend(big, evade))
		var separation := 0.0
		var patch := Vector3(0.20201, 0.280336, 0.130288) if big else Vector3(0.183366, 0.235032, 0.169703)
		var held := Vector3.ZERO
		var height := 0.0
		for frame: int in range(1, contact + 16):
			a.advance(1.0 / 60.0)
			r.advance(1.0 / 60.0)
			var bite := a.transform * a.bone("bite")
			var wrist := r.bone("hand_r")
			if frame == contact:
				height = bite.y
				if evade:
					t.assert_true(a.pose.jaw < 0.01 and a.bone("bite").distance_to(clip.aim) < 0.001, "Snaps on the previous target")
					t.assert_true(wrist.distance_to(bite) > 0.3, "Defender clears the bite")
				else:
					held = bite
					t.assert_true(wrist.x > bite.x + 0.35, "Axe hand behind bite")
			if not evade and frame >= contact:
				var chest: Transform3D = r.transform * r.rig._xf[r.rig._id.chest]
				separation = maxf(separation, bite.distance_to(chest * patch))
				if big and frame == contact + 7:
					t.assert_true(bite.y < height - 0.06, "Dive drives down during grip")
				elif frame == contact + 7:
					t.assert_true(bite.distance_to(held) < 0.001, "Teeth hold before wrench")
				if frame == contact + 15:
					t.assert_true(bite.y < height - 0.10 and bite.z > held.z + 0.08, "Wrenches down and sideways")
		if evade:
			t.assert_true(a.bone("chest").z > clip.aim.z, "Shoulders run past the old mark")
		else:
			print(kind, " maximum bite to chest mark ", separation)
			t.assert_true(separation < 0.04, "Grip follows the chest")
		a.free()
		r.free()


func _companion(t: TestContext) -> void:
	var l := DuelActor.new()
	t.assert_true(l.setup("torgal", "player", "axe", true, 1.42), "Torgal loads")
	l.position.z = -0.42
	l.play(DuelBeastClips.collapse(l.style))
	var a := DuelBeast.new()
	a.load_hyena()
	a.position.x = -1.13
	a.rotation.y = PI / 2.0
	a.play(DuelBeastClips.fall())
	var clearance := INF
	for frame: int in range(1, 150):
		a.advance(1.0 / 60.0)
		l.advance(1.0 / 60.0)
		var bite := a.transform * a.bone("bite")
		var glove := l.bone("hand_r")
		if frame < 48:
			clearance = minf(clearance, glove.distance_to(a.transform * a.bone("chest")))
		if frame in [98, 126]:
			t.assert_true(bite.distance_to(l.bone("head")) < bite.distance_to(glove) and bite.y > 0.27, "Nose beside face above arm")
		if frame in [106, 134]:
			t.assert_true(bite.y > 0.38, "Lifts between nudges")
	t.assert_true(clearance > 0.35, "Glove clears the chest during the collapse")
	a.free()
	l.free()


func _weight(t: TestContext) -> void:
	var a := DuelBeast.new()
	a.load_hyena()
	var left := -INF
	var right := INF
	for frame: int in 216:
		a.advance(1.0 / 60.0)
		left = maxf(left, a.bone("chest").x)
		right = minf(right, a.bone("chest").x)
	print("Guard chest excursion ", left - right)
	t.assert_true(left - right > 0.06, "Guard shifts across the feet")
	for clip: DuelBeastClips.Motion in [DuelBeastClips.attack(), DuelBeastClips.attack(true), DuelBeastClips.miss()]:
		a.play(clip)
		var land := roundi(60.0 * clip.time_of(&"land"))
		var pivot := roundi(60.0 * clip.time_of(&"free")) - 27
		var fore := Vector3.ZERO
		var rear := Vector3.ZERO
		var hold := 0.0
		var brake := 0.0
		for f: int in range(1, roundi(60.0 * clip.length) + 1):
			a.advance(1.0 / 60.0)
			if f == land:
				brake = a.bone("body").z
			if f == land + 8 and clip.lock_frame < 0:
				t.assert_true(a.bone("body").z - brake > 0.15, "Carries past first braking plant")
			if f == pivot:
				fore = a.bone("fhoof_r")
				rear = a.bone("hhoof_r")
			if f >= pivot and f <= pivot + 8:
				hold = maxf(hold, fore.distance_to(a.bone("fhoof_r")))
			if f == pivot + 8:
				t.assert_true(hold < 0.01 and rear.distance_to(a.bone("hhoof_r")) > 0.2, "Hind feet step around loaded forepaw")
	a.free()


## Exercise the stage transforms, mirrored rig, contact clock and exchange
## fitter together. A mark on the undeformed mesh can move with several bones.
func _exchange(t: TestContext) -> void:
	for pair: Array in [["rowan", "sword", true, 0.8], ["goblin_raider", "bow", false, 0.8],
			["orc_warlord", "axe", true, 1.3], ["rowan", "sword", false, 1.55]]:
		var from := DuelActor.new()
		var to := DuelActor.new()
		t.assert_true(from.setup("torgal", "enemy", "axe", pair[2], pair[3]), "Tamer loads")
		t.assert_true(to.setup(pair[0], "player", pair[1], not pair[2], pair[3]), "Opponent loads")
		if pair[3] > 1.0:
			t.assert_true(from.take_aim(), "Ranged axe")
		DuelBeast.join(from)
		var a := from.beast
		var ordinary := DuelExchange.new(from, to, "hit", false, false)
		t.assert_true(ordinary.shot == from.throws and not a.motion, "Ordinary axe keeps its delivery")
		var plan := DuelExchange.new(from, to, "hit", true, false)
		DuelBeast.begin(plan)
		t.assert_true(not plan.shot and plan.contact == a.motion.time_of(&"contact"), "Only the jaw delivers the critical")
		var contact := roundi(plan.contact * 60.0)
		var start := Vector3.ZERO
		var gap := 0.0
		var low := INF
		var drift := 0.0
		var planted := {}
		for f: int in range(1, roundi(a.motion.length * 60.0) + 1):
			plan.solve(f / 60.0)
			a.advance(1.0 / 60.0)
			for q: Vector3 in a.outline():
				low = minf(low, q.y)
			for leg: String in DuelMount.LEGS:
				if not a.planted[leg]:
					planted.erase(leg)
					continue
				var pad := a._xf[a._hoof_bone(leg)].origin
				if not planted.has(leg):
					planted[leg] = pad
				drift = maxf(drift, pad.distance_to(planted[leg]))
			if f < contact or f > contact + 15:
				continue
			var bite := from.transform * a.transform * a.bone("bite")
			if f == contact:
				start = bite
				var distance := _nearest_vertex(to.rig, to.transform.affine_inverse() * bite)
				print(pair[0], " at ", pair[3], " bite to skinned vertex ", distance)
				t.assert_true(distance < 0.001, "Closes at the visible surface")
			var patch := a.patch(to)
			gap = maxf(gap, bite.distance_to(patch))
			if f == contact + 15:
				t.assert_true(start.y - bite.y > 0.12, "Buckle during the hold")
		t.assert_true(gap < 0.001, "Grip stays on the same spot")
		t.assert_true(low >= 0.0 and drift < 0.01, "Floor and support in fitted run")
		t.assert_true(not a.motion, "Home by the end of the command")
		from.free()
		to.free()


func _nearest_vertex(rig: DuelRig, point: Vector3) -> float:
	var mesh := rig._mesh.mesh
	var skin := rig._mesh.skin
	var skinning: Array[Transform3D] = []
	for i: int in skin.get_bind_count():
		skinning.append(rig.bone_transform(skin.get_bind_name(i)) * skin.get_bind_pose(i))
	var least := INF
	for surface: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var count := indices.size() / vertices.size()
		for i: int in vertices.size():
			var at := Vector3.ZERO
			for k: int in range(i * count, i * count + count):
				at += weights[k] * (skinning[indices[k]] * vertices[i])
			least = minf(least, at.distance_to(point))
	return least


## Use the same scaled clock as the theatre. The jaw, including during
## the hold, must be visible to the callback in the frame of the blow.
func _theatre(t: TestContext) -> void:
	for skip: bool in [false, true]:
		var stage := DuelTheatre.new()
		stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
		stage.size = Vector2(1280, 720)
		(Engine.get_main_loop() as SceneTree).root.add_child(stage)
		var fighters: Array[Dictionary] = [
			{"model": "rowan", "style": "sword", "terrain": "desert", "faction": "player"},
			{"model": "torgal", "style": "axe", "terrain": "desert", "faction": "enemy"}]
		t.assert_true(stage.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0), "Duel set up")
		var owner := stage._actors[1]
		var a := owner.beast
		var hits: Array[float] = []
		stage.strike(false, "hit", true, false, 7, func() -> void: hits.append(a.elapsed))
		var hold := 0
		var error := 0.0
		for frame: int in (50 if skip else 270):
			if skip and frame == 18:
				stage.skip()
			stage._process(1.0 / 60.0)
			if stage._freeze > 0.0:
				hold += 1
				var bite := owner.transform * a.transform * a.bone("bite")
				error = maxf(error, bite.distance_to(a.patch(stage._actors[0])))
		t.assert_true(hits.size() == 1, "One callback, including a skipped command")
		if not skip:
			t.assert_true(absf(hits[0] - stage._exchange.contact) < 0.0001, "Contact on the shared clock")
			t.assert_true(hold > 5 and error < 0.001, "Bite held through hit-stop")
			t.assert_true(not a.motion, "Animal returned before next turn")
		stage.close()
		stage.free()


## Check the silhouette cues on the fitted pair, in stage coordinates.
func _purchase(t: TestContext) -> void:
	var owner := DuelActor.new()
	var rowan := DuelActor.new()
	owner.setup("torgal", "enemy", "axe", false, 0.8)
	rowan.setup("rowan", "player", "sword", true, 0.8)
	DuelBeast.join(owner)
	var a := owner.beast
	var stage := owner.transform * a.transform
	for big: bool in [false, true]:
		var brace := DuelBeastClips.defend(big, false, true)
		var clip := a.fit_bite(rowan, brace, stage, big)
		a.play(clip)
		rowan.play(brace)
		var at := roundi(clip.time_of(&"contact") * 60.0)
		var push := roundi(clip.time_of(&"push") * 60.0)
		var previous := Vector3.ZERO
		var slowest := INF
		var fastest := 0.0
		var gap := 0.0
		var shoulder := Vector3.ZERO
		var braced := true
		var opening := 0.0
		var withdrawal := 0.0
		var peak := 0.0
		for f: int in range(1, roundi(clip.length * 60.0) + 1):
			rowan.advance(1.0 / 60.0)
			a.advance(1.0 / 60.0)
			var bite := stage * a.bone("bite")
			if f > push and f <= at:
				peak = maxf(peak, bite.y)
				slowest = minf(slowest, previous.x - bite.x)
				fastest = maxf(fastest, previous.x - bite.x)
			if f == at:
				shoulder = rowan.bone("uarm_r")
				t.assert_true(shoulder.y < rowan.bone("uarm_l").y - 0.06, "Struck shoulder is down at contact")
				t.assert_true(shoulder.distance_to(bite) < rowan.rig.body_radius, "Upper arm between the teeth")
			if f >= at and f <= at + 15:
				gap = maxf(gap, a.patch(rowan).distance_to(bite))
			if f == at + 15:
				t.assert_true(rowan.bone("uarm_r").x > shoulder.x + 0.09, "Dragged toward the hyena")
				opening = bite.x
			if f >= at + 8 and f <= at + 18:
				braced = braced and a.planted.hl and a.planted.hr
			if f == at + 8:
				var spread := a.bone("hhoof_l") - a.bone("hhoof_r")
				print("Hind stance ", spread)
				t.assert_true(absf(spread.x) > a._height * 0.5 and absf(spread.z) > a._height * 0.18, "Wide staggered plant")
			if f == at + 22:
				withdrawal = bite.x - opening
			previous = bite
		print("Muzzle peak ", peak, ", withdrawal ", withdrawal)
		t.assert_true(braced, "Both hind feet support the wrench and opening")
		t.assert_true(withdrawal > a._reach * 0.24, "Muzzle draws away on release")
		print("Forward travel per frame ", slowest, " to ", fastest, ", grip error ", gap)
		t.assert_true(gap < 0.001, "Same armour seam throughout the wrench")
		if big:
			t.assert_true(slowest > 0.018 and fastest < 0.06, "Vault travels through the crest")
	var miss := DuelExchange.new(owner, rowan, "miss", true, false)
	DuelBeast.begin(miss)
	var least := INF
	var before := 0.0
	for f: int in range(1, 98):
		miss.solve(f / 60.0)
		a.advance(1.0 / 60.0)
		var nose := stage * a.bone("bite")
		if f == 58:
			before = nose.x
		if f == 62:
			t.assert_true(before - nose.x > 0.13, "Jaw carries through an empty snap")
		if f >= 60:
			for point: Vector3 in rowan.outline(["foot_l", "foot_r"]):
				least = minf(least, nose.x - point.x)
	print("Miss, minimum horizontal boot gap ", least)
	t.assert_true(least > 0.35, "Skid and turn clear of the boots")
	owner.free()
	rowan.free()
