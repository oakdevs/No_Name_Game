class_name DuelBeast
extends DuelMount
## Free-standing animal. Like DuelActor, stays at its home transform.
## All motion including the delayed motion of fur is sampled from absolute time.
signal moment(beast: DuelBeast, event: StringName)

## Figures that fight with the hyena at their side.
const OWNERS: Array[String] = ["torgal"]
const CLAMP_HOLD: float = 2.0 / 60.0

static var _form := Vector2.ZERO
var _hunt: DuelBeastClips.Motion
var _victim: DuelActor
var _stage: Transform3D
var _binding: Array[Array] = []
var _mourning := false
var motion: DuelBeastClips.Motion
var elapsed := 0.0
var clock := 0.0
var pose := DuelRidePose.new()
var _idle := DuelRidePose.new()
var _start := DuelRidePose.new()
var _stance: Dictionary = {}
var _height: float
var _reach: float
var _pads: Dictionary = {}
var _fired: Dictionary = {}
var _trailing: DuelBeastClips.Motion
var _trailing_start := DuelRidePose.new()
var _ended := -1.0


## The clip library can be asked for a preview before casting the animal.
static func dimensions() -> Vector2:
	if _form == Vector2.ZERO:
		var preview := DuelBeast.new()
		preview.load_hyena()
		preview.free()
	return _form


func load_hyena() -> bool:
	if not ResourceLoader.exists(MODEL_DIR + "beast_hyena.glb"):
		return false
	var scene := load(MODEL_DIR + "beast_hyena.glb") as PackedScene
	if not scene:
		return false
	var model := scene.instantiate()
	add_child(model)
	_skel = model.find_children("*", "Skeleton3D", true, false)[0]
	_mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
	_mesh.layers = 1 | DuelStage.FIGURE_LAYER
	_mesh.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 7))
	for i: int in _skel.get_bone_count():
		_id[_skel.get_bone_name(i)] = i
		_parent.append(_skel.get_bone_parent(i))
		_rest.append(_skel.get_bone_global_rest(i))
	_xf = _rest.duplicate()
	if not _hull_cache.has("hyena"):
		_hull_cache["hyena"] = _find_hulls()
	_hulls = _hull_cache["hyena"]
	_prepare_materials()
	_height = _rest[_id.body].origin.y
	_reach = _rest[_id.bite].origin.z - _rest[_id.body].origin.z
	_form = Vector2(_reach, _height)
	for leg: String in LEGS:
		var at := _rest[_hoof_bone(leg)].origin - _rest[_id.body].origin
		at.y = 0.0
		at.z += _height * (0.065 if leg[1] == "l" else -0.065)
		_stance[leg] = at
		var low := 0.0
		for q: Vector3 in _hulls[_hoof_bone(leg)]:
			low = minf(low, q.y)
		_pads[leg] = -low + 0.0017
	advance(0.0)
	return true


func play(c: DuelBeastClips.Motion) -> void:
	_start.copy_from(pose)
	elapsed = 0.0
	motion = c
	_fired.clear()

## A long update can cross contact. Notify listeners in the solved bite pose
## before consuming the rest of the frame.
func advance(delta: float) -> void:
	if motion and not _fired.has(&"contact"):
		var until := motion.time_of(&"contact", -1.0) - elapsed
		if until > 0.0 and until < delta - 0.000001:
			_sample(until)
			delta -= until
	_sample(delta)


func _sample(delta: float) -> void:
	clock += delta
	elapsed += delta
	DuelBeastClips.guard(clock, _idle)
	if motion:
		motion.sample(elapsed, _start, _idle, pose)
	else:
		pose.copy_from(_idle)
	var face := motion.face_at(elapsed) if motion else &"normal"
	if face == &"normal" and (not motion or elapsed > motion.length - 0.1):
		if fposmod(clock + 0.28 + 0.32 * sin(clock * 1.23), 3.17) < 0.106:
			face = &"blink"
	set_face(face)
	_solve()
	for i: int in _xf.size():
		_skel.set_bone_pose(i, _xf[i] if _parent[i] < 0 else _xf[_parent[i]].affine_inverse() * _xf[i])
	if motion:
		var current := motion
		for event: StringName in current.moments:
			if elapsed + 0.000001 >= current.time_of(event) and not _fired.has(event):
				_fired[event] = true
				moment.emit(self, event)
				if current != motion:
					return
		if elapsed + 0.000001 >= motion.length:
			_trailing = motion
			_trailing_start.copy_from(_start)
			_ended = clock - (elapsed - motion.length)
			motion = null


func _solve() -> void:
	var yaw := Basis(Vector3.UP, deg_to_rad(pose.ride_rot.y))
	var spine := _basis(pose.ride_rot)
	var bend := 0.0
	if motion and motion.moments.has(&"land"):
		var wheel := elapsed * 60.0 - motion.time_of(&"land") * 60.0
		var bank := 32.0 if motion.lock_frame < 0 else (30.0 if motion.lock_frame > 70 else 27.0)
		# Head first through both turns. The haunches follow on the next step.
		bend = -15.0 * (1.0 - smoothstep(0.0, 10.0, absf(wheel - bank)))
		var into_turn := elapsed * 60.0 - motion.time_of(&"free") * 60.0 + 12.0
		bend += 19.0 * (1.0 - smoothstep(0.0, 12.0, absf(into_turn)))
	_xf[_id.body] = Transform3D(spine, _rest[_id.body].origin + pose.ride)
	_put("hips", spine * _basis(Vector3(-pose.loin, -bend, 0)))
	_put("chest", spine * _basis(Vector3(0.42 * pose.loin, 0.57 * bend, 0)))
	var chest := bone_transform("chest").basis
	var neck := pose.neck
	neck.x = neck.x * 0.69 - 0.65 * (pose.ride_rot.x + 0.42 * pose.loin)
	_put("neck_0", chest * _basis(0.55 * neck))
	_put("neck_1", chest * _basis(neck))
	var skull := yaw * _basis(pose.poll)
	_put("head", skull)
	_put("bite", skull)
	_put("jaw", skull * _basis(Vector3(pose.jaw, 0, 0)))
	# Counter the roll of the shoulders through both bounds. Rotate the two
	# cervical links together, preserving their lengths and the skull's gaze.
	var frame := elapsed * 60.0
	if motion and motion.moments.has(&"push"):
		var run := frame - 60.0 * motion.time_of(&"push") + 31.0
		var home := frame - motion.time_of(&"free") * 60.0 + 40.0
		var weight := 0.86 * smoothstep(-4.0, 0.0, run) * (1.0 - smoothstep(27.0, 31.0, run))
		weight += 0.82 * smoothstep(-34.0, -27.0, home) * (1.0 - smoothstep(-3.0, 3.0, home))
		if weight > 0.0:
			var span := bone("head") - bone("neck_0")
			var along := span.dot(yaw.z)
			var radius := Vector2(span.y, along).length()
			var wanted := _height * 0.68 - bone("bite").y + span.y
			var tip := atan2(span.y, along) - asin(clampf(wanted / radius, -0.91, 0.91))
			var turn := Basis(yaw.x, weight * clampf(tip, -0.61, 0.61))
			_put("neck_0", turn * bone_transform("neck_0").basis)
			_put("neck_1", turn * bone_transform("neck_1").basis)
			_put("head", skull)
			_put("bite", skull)
			_put("jaw", skull * _basis(Vector3(pose.jaw, 0, 0)))
	# Move the airborne mass around the teeth while they grip.
	if motion:
		var f := frame - motion.lock_frame
		var lock := smoothstep(-2.5, 0.0, f) * (1.0 - smoothstep(15.0, 21.0, f))
		if motion.lock_frame < 0 and motion.moments.has(&"contact"):
			f = frame - 60.0 * motion.time_of(&"contact")
			lock = smoothstep(-5.0, 0.0, f) * (1.0 - smoothstep(0.0, 6.0, f))
		var target := motion.grip(f) if motion.lock_frame > 0 else motion.aim
		if motion == _hunt and _victim and f >= -4.0 and f < 21.0:
			target = _stage.affine_inverse() * patch(_victim)
		var offset := (target - bone("bite")) * lock
		# Keep the nose travelling as the spine pitches over the crest.
		# A miss carries straight through the old mark until the feet brake.
		if motion.moments.has(&"push"):
			var since := frame - 60.0 * motion.time_of(&"push")
			var miss := motion.lock_frame < 0
			var vault := motion.lock_frame > 70
			var speed := _reach * (0.056 if vault else 0.059)
			# Save the final neck extension for the closing jaws.
			if vault and motion == _hunt and _victim:
				speed += _reach * 0.024 * (1.0 - smoothstep(3.0, 13.0, -f))
			var through := 1.0 - smoothstep(3.0, 9.0, f) if miss else 1.0 - smoothstep(-1.0, 0.0, f)
			var drive := smoothstep(-4.0, 0.0, since) if vault else smoothstep(-1.0, 4.0, since)
			offset.z = lerpf(offset.z, motion.aim.z + speed * f - bone("bite").z, through * drive)
			if vault and since >= 0.0 and f < 0.0:
				var u := since / 30.0
				var lift := lerpf(_height * 0.66, motion.aim.y, u) + _height * 2.6 * u * (1.0 - u)
				offset.y = lerpf(offset.y, lift - bone("bite").y, 1.0 - smoothstep(-2.0, 0.0, f))
			if not miss and f > 15.0 and f < 26.0:
				var pull := motion.aim.z - _reach * (0.26 if motion == _hunt and _victim else 0.12) - _reach * 0.34 * smoothstep(15.0, 23.0, f)
				offset.z = lerpf(offset.z, pull - bone("bite").z, smoothstep(15.0, 16.0, f) * (1.0 - smoothstep(22.0, 26.0, f)))
		for part: String in ["body", "hips", "chest", "neck_0", "neck_1", "head", "jaw", "bite"]:
			_xf[_id[part]].origin += offset
	for side: String in ["l", "r"]:
		var sign_ := 1.0 if side == "l" else -1.0
		var flick := pow(0.5 + 0.5 * cos(clock * (4.3 + sign_ * 0.84) + sign_ * 1.7), 24.0)
		_put("ear_" + side, skull * _basis(Vector3(-62.0 * pose.ears - 24.0 * flick, sign_ * 15.0 * flick, -sign_ * 14.0 * pose.ears)))
		_put("fscap_" + side, yaw)
		_put("hfem_" + side, yaw)
	var feet := {}
	# Keep support a little longer when leaving the floor at speed.
	var fast := motion != null and (motion.moments.has(&"push") or motion.moments.has(&"stagger"))
	var unload := 0.037 if fast else 0.024
	var lower := 0.0
	for leg: String in LEGS:
		var foot := _paw(leg, yaw, frame, fast)
		feet[leg] = foot
		var to := _fetlock(leg, foot)
		var h := leg[0] == "h"
		var side := leg[1]
		if not h:
			var ahead := yaw.inverse() * (to - bone("fscap_" + side))
			_xf[_id["fscap_" + side]].basis = yaw * _basis(Vector3(clampf(-(ahead.z - _height * 0.2) * 110.0, -33.0, 26.0), 0, 0))
			_put("fhum_" + side, yaw)
		var from := bone(("hfem_" if h else "fhum_") + side)
		var full := _hind_group(side).length() + _span("hshin_", "hcan_", side) if h else _span("fhum_", "farm_", side) + _span("farm_", "fcan_", side) + _span("fcan_", "fpas_", side)
		var flat := (from - to) * Vector3(1, 0, 1)
		var drop := from.y - to.y - sqrt(maxf(0.0, pow(full - 0.005, 2) - flat.length_squared()))
		lower = maxf(lower, drop * (1.0 - smoothstep(0.001, unload, foot.lift)))
	for i: int in _xf.size():
		if i != _id.root:
			_xf[i].origin.y -= lower
	for leg: String in LEGS:
		_limb(leg, feet[leg], yaw)
	_fur(yaw)


func _mark(leg: String, step: DuelBeastClips.Footprint) -> Vector3:
	if step.first == 0 or step.last >= motion.length * 60.0 - 1:
		return _stance[leg]
	var base: Vector3 = _stance[leg]
	base.z -= _height * (0.065 if leg[1] == "l" else -0.065)
	return step.mark + base.rotated(Vector3.UP, step.heading)


func _paw(leg: String, yaw: Basis, frame: float, fast: bool) -> Dictionary:
	var mark: Vector3 = _stance[leg]
	var heading := 0.0
	var fold := 0.0
	var lift := 0.0
	if motion and motion.prints.has(leg):
		var prev: DuelBeastClips.Footprint = motion.prints[leg][0]
		for s: DuelBeastClips.Footprint in motion.prints[leg]:
			if frame >= float(s.first):
				prev = s
				mark = _mark(leg, s)
				heading = s.heading
			elif frame > float(prev.last):
				var u: float = (frame - prev.last) / (s.first - prev.last)
				var arc := sin(PI * u)
				var w := smoothstep(0.04, 0.96, u)
				mark = mark.lerp(_mark(leg, s), w)
				heading = lerp_angle(heading, s.heading, w)
				var fore := leg[0] == "f"
				var local: Vector3 = _stance[leg]
				# Limit the backward sweep when the shoulder is already travelling fast.
				var sweep := 0.04 if fast else 0.048
				local.z += (-0.022 if fore else 0.026) - sweep * sin(TAU * u) * smoothstep(4.0, 11.0, s.first - prev.last)
				# For a leap, leave the hocks streaming behind, then gather
				# them under the belly. Reach out with the wrists before landing.
				var strike := frame - 60.0 * motion.time_of(&"contact", -2.0)
				var release := 13.0 if motion.lock_frame > 0.0 else -3.0
				var fly := smoothstep(0.0, 5.0, minf(frame - prev.last, s.first - frame)) * smoothstep(-17.0, -7.0, strike) * (1.0 - smoothstep(release, release + 10.0, strike))
				if fly > 0.0:
					var side := 1.0 if leg[1] == "l" else -1.0
					var tuck := smoothstep(-4.0, 12.0, strike)
					local.z = lerpf(local.z, (0.29 - 0.131 * tuck if fore else -0.34 + 0.24 * tuck) + 0.034 * side, fly)
					local.x += side * 0.025 * fly
				var brace := 0.0
				var descend := 0.0
				if motion.lock_frame > 0.0:
					# Lead with the far wrist, load both paws against the opponent,
					# then separate the reaching forelegs from the trailing hocks.
					var air := frame - motion.time_of(&"push") * 60.0
					var vault := smoothstep(-1.0, 5.0, air) * (1.0 - smoothstep(-18.0, -7.0, strike))
					var landing := frame - motion.time_of(&"land") * 60.0
					descend = smoothstep(17.0, 23.0, strike) * (1.0 - smoothstep(-6.0, -1.0, landing))
					var tuck_amount := smoothstep(1.0, 10.0, strike)
					var kick := smoothstep(14.0, 20.0, strike) * (1.0 - smoothstep(18.0, 26.0, strike))
					brace = smoothstep(-5.0, 4.0, strike) * (1.0 - smoothstep(18.0, 26.0, strike))
					if fore:
						local.z = lerpf(local.z, 0.60 if leg == "fl" else 0.09, vault)
						local.z = lerpf(local.z, (0.275 if leg == "fl" else 0.172) - 0.082 * tuck_amount + 0.13 * kick, brace)
						local.z = lerpf(local.z, 0.256, descend)
					else:
						local.z = lerpf(local.z, -0.54 if leg == "hl" else -0.49, vault)
						local.z -= 0.043 * kick + 0.087 * descend
						if leg == "hr":
							local.z += _height * 0.21 * fly
				if motion.moments.has(&"stagger") and leg == "fr":
					local.z = lerpf(local.z, 0.185, smoothstep(6.0, 13.0, frame) * (1.0 - smoothstep(20.0, 26.0, frame)))
				local.z = lerpf(local.z, local.z + (0.15 if fore else -0.15), maxf(fly, brace))
				var carry := bone("body") + yaw * local
				var blend := smoothstep(0.0, minf(5.0, 0.45 * (s.first - prev.last)), minf(frame - prev.last, s.first - frame))
				mark = mark.lerp(carry, blend)
				lift = arc * float(s.lift) + blend * maxf(0.0, carry.y - _height * 0.95)
				fold = arc * ((38.0 if fore else 24.0) + 21.0 * cos(PI * u))
				if fore:
					fold -= 38.0 * fly
					lift += (0.145 if leg == "fl" else 0.024) * fly + (0.138 if leg == "fl" else 0.042) * brace - 0.015 * descend
					fold -= 28.0 * brace + 21.0 * descend
				else:
					fold += 12.0 * fly
					lift += (0.074 if leg == "hr" else 0.0) * fly + 0.075 * descend + 0.068 * brace + 0.065 * fly * (1.0 - smoothstep(-10.0, -4.0, strike))
				break
			else:
				break
	var anchor := bone(("fscap_" if leg[0] == "f" else "hfem_") + leg[1])
	var room := anchor.y - _height * (0.88 if leg[0] == "f" else 0.63)
	if leg[0] == "f" and motion and motion.moments.has(&"push"):
		# Carry the bent wrist through the first part of the spring.
		var launch := frame - 60.0 * motion.time_of(&"push")
		var gather := smoothstep(-4.0, 0.0, launch) * (1.0 - smoothstep(1.0, 6.0, launch))
		lift = lerpf(lift, maxf(0.01, room - 0.01), gather)
	if motion and motion.moments.has(&"stagger") and leg == "fr":
		room += 0.085 * smoothstep(14.0, 20.0, frame) * (1.0 - smoothstep(29.0, 34.0, frame))
	if motion and motion.moments.has(&"push") and leg == "fl":
		room += _height * 0.36 * smoothstep(2.0, 9.0, frame - motion.time_of(&"push") * 60.0) * (1.0 - smoothstep(-4.0, 7.0, frame - motion.time_of(&"contact") * 60.0))
	if leg[0] == "f" and motion and motion.lock_frame > 0.0:
		# Keep the wrists tucked while the haunches bear the pull.
		var held := frame - motion.lock_frame
		room += _height * 0.22 * smoothstep(3.0, 9.0, held) * (1.0 - smoothstep(16.0, 23.0, held))
	if leg[0] == "h" and motion and motion.lock_frame > 70.0:
		var air := frame - motion.time_of(&"push") * 60.0
		var stream := smoothstep(1.0, 7.0, air) * (1.0 - smoothstep(13.0, 24.0, air))
		mark = mark.lerp(anchor - yaw.z * _height * (0.88 if leg == "hl" else 0.74), stream)
		room += _height * 0.51 * stream
		lift = lerpf(lift, maxf(0.01, anchor.y - _height * 0.23), stream)
		fold = lerpf(fold, 47.0, stream)
	var capacity := clampf(room, 0.009, _height * 2.1)
	fold *= minf(1.0, capacity / maxf(0.001, lift))
	lift = minf(lift, capacity)
	planted[leg] = lift < 0.00001
	mark.y = float(_pads[leg]) + lift
	var sole := Basis(Vector3.UP, heading)
	fold *= smoothstep(0.0, 0.055, lift)
	var pad := sole * _basis(Vector3(fold, 0, 0))
	for q: Vector3 in _hulls[_hoof_bone(leg)]:
		mark.y = maxf(mark.y, 0.0017 + lift * 0.6 - (pad * q).y)
	return {"at": mark, "sole": pad,
		"pastern": sole * _basis(Vector3(0.52 * fold, 0, 0)), "lift": lift}

## Couple thigh and metatarsus. In front, solve the elbow against a
## progressively folded wrist. Both triangles have fixed sides.
func _limb(leg: String, foot: Dictionary, yaw: Basis) -> void:
	var side := leg[1]
	var h := leg[0] == "h"
	var a: int = _id[("hfem_" if h else "fhum_") + side]
	var b: int = _id[("hshin_" if h else "farm_") + side]
	var c: int = _id[leg[0] + "can_" + side]
	var d: int = _id[leg[0] + "pas_" + side]
	var ab := _rest[b].origin - _rest[a].origin
	var bc := _rest[c].origin - _rest[b].origin
	var cd := _rest[d].origin - _rest[c].origin
	var from := _xf[a].origin
	var to := _fetlock(leg, foot)
	# Keep the wrist below the elbow even in the deepest gather.
	var gap := _height * (0.46 if h else 0.41)
	to.y = minf(to.y, maxf(to.y - minf(foot.lift * 0.32, 0.014), from.y - gap))
	var flex := _basis(Vector3(43.0 * smoothstep(_height * 0.86, _height * 0.45, from.distance_to(to)), 0, 0))
	var upper := ab + cd if h else ab
	var lower := bc if h else bc + flex * cd
	# Soften extension in flight, fading completely before the pad plants.
	var reach := upper.length() + lower.length()
	var slack := minf(0.078, float(foot.lift) * 1.4)
	var remaining := reach - from.distance_to(to)
	if slack > 0.00001 and remaining < slack:
		to = from + from.direction_to(to) * (reach - slack * exp(remaining / slack - 1.0))
	var bent := DuelRig._bend(from, to, upper.length(), lower.length(), yaw.z if h else -yaw.z, 1.0)
	var first := _turned(upper, bent[0] - from, yaw)
	var second := _turned(lower, bent[1] - bent[0], yaw)
	_xf[a].basis = first
	_xf[b] = Transform3D(second, from + first * ab)
	_xf[c] = Transform3D(first if h else second * flex, _xf[b].origin + second * bc)
	_put_hoof(leg, bent[1], foot)


func _fur(yaw: Basis) -> void:
	var past := DuelRidePose.new()
	for i: int in 4:
		var lag := 0.027 + 0.039 * i
		DuelBeastClips.guard(clock - lag, past)
		# Delayed samples can still belong to the previous performance.
		if motion and elapsed >= lag:
			motion.sample(elapsed - lag, _start, past, past)
		elif _trailing and clock - lag < _ended:
			_trailing.sample(_trailing.length + clock - lag - _ended, _trailing_start, past, past)
		var delta := past.ride_rot - pose.ride_rot
		var tail := past.tail + Vector3(0.52 * delta.x, 0.48 * delta.y, 0)
		tail.x = maxf(tail.x, 14.0 + maxf(0.0, _height * 0.87 - bone("hips").y) * 340.0)
		_put("tail_%d" % i, yaw * _basis(tail))
		var name_ := "mane_%d" % i
		var base := _xf[_parent[_id[name_]]].basis
		_put(name_, base * _basis(0.58 * delta + 0.38 * (past.poll - pose.poll)))


## The actor carries the mirror. The negative local X lane passes on the
## camera side of the axe. Keep the solver independent of the scene tree.
static func join(actor: DuelActor) -> void:
	var animal := DuelBeast.new()
	if not animal.load_hyena():
		animal.free()
		return
	actor.add_child(animal)
	actor.beast = animal
	animal.position = Vector3(-animal._height * 1.08, 0, -animal._reach * 1.12)


func bounds(actor: DuelActor, parts: Array[String]) -> PackedVector3Array:
	var stage := actor.transform * transform
	if parts.has("mount") or parts.is_empty():
		return stage * outline()
	if parts.has("weapon") and motion and motion.moments.has(&"contact"):
		return stage * bone_transform("jaw") * (_hulls[_id.jaw] as PackedVector3Array)
	return PackedVector3Array()


static func begin(exchange: DuelExchange) -> void:
	if exchange.crit and exchange.attacker.beast:
		exchange.attacker.beast.play(exchange.attacker.beast._hunt)
	if exchange.target.beast and exchange.outcome == "miss" and not exchange.crit:
		exchange.target.beast.play(DuelBeastClips.dodge())


## Leave the jaws readable through the first two frames of hit-stop.
static func burst(fx: DuelFx, spot: Vector3, forward: Vector3) -> void:
	fx.sparks(spot, forward + Vector3.UP * 0.35, 34, 1.5)
	fx.flash_light(spot + Vector3(0.0, 0.12, 0.42), Color(1.0, 0.86, 0.62), 0.8, 1.5, 0.14)


static func react(exchange: DuelExchange) -> void:
	var animal := exchange.target.beast
	if animal and exchange.outcome != "miss":
		if exchange.lethal:
			animal.mourn(exchange.target, exchange.reaction)
		else:
			animal.play(DuelBeastClips.hit())


func mourn(actor: DuelActor, down: DuelClip = null) -> void:
	if _mourning:
		return
	_mourning = true
	# A lethal critical sends him farther back. Locate the cheek after
	# the fall, in the same local space as the animal's footsteps.
	if not down:
		down = actor._clip
	actor.solve_clip(down, down.time_of(&"still", down.length))
	var head := actor.rig.bone_position("head") - position
	actor.restore()
	play(DuelBeastClips.fall(head.x - 0.70 * _height, head.z + 2.05 * _reach))


static func ending(winner: DuelActor, loser: DuelActor) -> float:
	if winner.beast:
		winner.beast.play(DuelBeastClips.victory())
		return winner.beast.motion.length
	if loser.beast:
		return maxf(0.55, 2.62 - loser.beast.elapsed)
	return 0.55


## Pick a point on the inside seam of the presented upper arm.
## Track the skin so a buckle of the knees carries the grip too.
func plan(exchange: DuelExchange) -> void:
	var victim := exchange.target
	var empty := exchange.outcome == "miss"
	var caught := exchange.outcome == "hit"
	exchange.brace = DuelBeastClips.defend(not empty, empty, caught)
	exchange.contact = (60.0 if empty else 86.0) / 60.0
	var at := exchange.contact
	if exchange.outcome == "block":
		exchange.brace = DuelClips.block(victim.rig.has_shield, victim.style)
		exchange.brace_at = at - DuelClips.BLOCK_LEAD
	_stage = exchange.attacker.transform * transform
	if caught:
		fit_bite(victim, exchange.brace, _stage, true)
	else:
		# Snap at the old mark on a miss, or meet the raised guard.
		victim.solve_clip(DuelBeastClips.defend(false, false, true) if empty else exchange.brace, at - exchange.brace_at)
		var aim := victim.bone("uarm_r") + victim.facing() * victim.rig.body_radius if empty else victim.guard_mark()
		var local := _stage.affine_inverse() * aim
		victim.restore()
		_victim = null
		var form := Vector2(_reach, _height)
		_hunt = DuelBeastClips.miss(local, form) if empty else DuelBeastClips.attack(true, local, form)
	exchange.attack = DuelBeastClips.command(false, _reach * 1.19)
	exchange.attack.at(&"gather", 0.0).at(&"push", _hunt.time_of(&"push"))
	exchange.attack.at(&"contact", at).at(&"free", _hunt.length)
	if caught:
		exchange.reaction = DuelBeastClips.pulled(exchange.brace, at, victim.style, exchange.lethal)


## Both sizes of bite use the same moving skin attachment.
func fit_bite(victim: DuelActor, brace: DuelClip, stage: Transform3D, big: bool) -> DuelBeastClips.Motion:
	_stage = stage
	_victim = victim
	victim.solve_clip(brace, (86.0 if big else 60.0) / 60.0)
	var joint := victim.rig.bone_transform("uarm_r")
	var seam := joint.origin + Vector3(0.12, -0.23, 0.12) * victim.rig.body_radius
	var best := INF
	var mark := Vector3.ZERO
	for q: Vector3 in victim.rig.outline(["uarm_r"]):
		var gap := q.distance_squared_to(seam)
		if gap < best:
			best = gap
			mark = joint.affine_inverse() * q
	_bind_patch(victim.rig, mark)
	var local := stage.affine_inverse() * patch(victim)
	victim.restore()
	_hunt = DuelBeastClips.attack(big, local, Vector2(_reach, _height))
	return _hunt


## Rig outlines are sparse and rigid. Near a seam that point may move with
## several bones. Recover the vertex's skin weights once, while fitting.
func _bind_patch(rig: DuelRig, mark: Vector3) -> void:
	_binding.clear()
	var rest := rig._rest[rig._id.uarm_r] * mark
	var skin := rig._mesh.skin
	for surface: int in rig._mesh.mesh.get_surface_count():
		var arrays := rig._mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var found := vertices.find(rest)
		if found < 0:
			for i: int in vertices.size():
				if vertices[i].distance_squared_to(rest) < 0.000000001:
					found = i
					break
		if found < 0:
			continue
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var count := indices.size() / vertices.size()
		for k: int in range(found * count, (found + 1) * count):
			if weights[k] > 0:
				var slot := indices[k]
				var id: int = rig._id.get(skin.get_bind_name(slot), skin.get_bind_bone(slot))
				_binding.append([id, skin.get_bind_pose(slot) * vertices[found], weights[k]])
		return
	_binding.append([rig._id.uarm_r, mark, 1.0])


func patch(victim: DuelActor) -> Vector3:
	var point := Vector3.ZERO
	for influence: Array in _binding:
		point += (victim.rig._xf[influence[0]] * (influence[1] as Vector3)) * float(influence[2])
	return victim.transform * point


## The number selector asks for future silhouettes while the animal is
## still running. Sample the grip without firing events or changing the rig.
func predict(at: float) -> PackedVector3Array:
	if not motion or motion != _hunt:
		return PackedVector3Array()
	var live := pose
	var before := elapsed
	var bones := _xf
	var feet := planted
	_xf = bones.duplicate()
	planted = {}
	pose = DuelRidePose.new()
	elapsed = at
	motion.sample(at, _start, _idle, pose)
	_solve()
	var points := _stage * outline()
	elapsed = before
	pose = live
	_xf = bones
	planted = feet
	return points
