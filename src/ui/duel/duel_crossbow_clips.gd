class_name DuelCrossbowClips
extends RefCounted
## Dolgrim. The trigger fist drives the stock, the support hand works along it.
## For this rig hand_r is a grip offset in stage axes, hand_l is a point
## on the stock. plant blends to a fixed grip at plant_at. apart blends
## the support hand to a free reach in plant_on. two_hand seats the bolt.
## In the model +Y runs down the rail, -Z is above it, the loose string is at 330 mm.
const LOCK: float = 0.278
const FORE: Vector3 = Vector3(0.065, 0.113, 0.009)
const REAR: Vector3 = Vector3(-0.018, 0, -0.105)
const LEAD: Vector3 = Vector3(0.012, 0, 0.102)
const PIN: Vector3 = Vector3(0.065, 0.465, 0.405)

## Use the base IK and cloth simulation. The stock stays rigid under
## tension and the lock holds the draw without a hand on the string.
class StockRig extends DuelRig:
	var _stock_pose: DuelPose = DuelPose.new()
	var _arm_pose: DuelPose = DuelPose.new()

	var _skin: StandardMaterial3D
	var _atlas: Texture2D
	var _sighting: Texture2D

	# Folding foot iron and the turning lever. These are local fittings,
	# since the GLB bakes the gear and nose into one rigid mesh.
	var fittings: Array[MeshInstance3D] = []

	## The hands are in metres here, and `apart` and `plant_on` are not.
	func _lengths() -> Array[StringName]:
		return [&"hips", &"foot_l", &"foot_r", &"slide", &"draw", &"plant_at", &"hand_r", &"hand_l"]

	func setup(model_key: String, faction: String) -> bool:
		if not super.setup(model_key, faction):
			return false
		for i: int in 6:
			var bar: MeshInstance3D = MeshInstance3D.new()
			var mesh: BoxMesh = BoxMesh.new()
			mesh.size = Vector3.ONE
			var metal: StandardMaterial3D = StandardMaterial3D.new()
			metal.albedo_color = Color("d99c48") if i in [0, 5] else Color("686579")
			metal.metallic = 0.55
			mesh.material = metal
			bar.mesh = mesh
			bar.layers = _mesh.layers
			add_child(bar)
			fittings.append(bar)
		return true

	func _bar(i: int, a: Vector3, b: Vector3, width: float) -> void:
		a *= size
		b *= size
		width *= size
		var dir: Vector3 = b - a
		var axis: Basis = Basis(DuelPose.aim(dir, Vector3.FORWARD))
		axis.x *= width
		axis.z *= width
		axis.y *= dir.length() + 0.004
		fittings[i].transform = bone_transform("weapon") * Transform3D(axis, (a + b) * 0.5)

	func _hardware(p: DuelPose) -> void:
		var open: float = smoothstep(0.65, 0.98, -bone_transform("weapon").basis.y.y)
		var bridge: Vector3 = Vector3(0, 0.318, 0.023 + 0.046 * open)
		var side: Vector3 = Vector3.RIGHT * 0.113
		var toe: Vector3 = Vector3(0, 0.117 * open + 0.018 * (1 - open), 0.0)
		_bar(0, bridge - side, bridge + side, 0.018)
		_bar(1, bridge - side, bridge - side + toe, 0.016)
		_bar(2, bridge + side, bridge + side + toe, 0.016)
		_bar(3, Vector3(0, 0.318, 0.0), bridge, 0.023)
		var hub: Vector3 = Vector3(-0.089, 0.186, 0.044)
		var arm: Vector3 = Vector3(0, -0.067, 0).rotated(Vector3.LEFT, TAU * p.draw / LOCK if open > 0.999 else 0.0)
		_bar(4, hub, hub + arm, 0.018)
		_bar(5, hub + arm, hub + arm + Vector3.LEFT * 0.064, 0.022)

	# Limit relative swing after cloth collision resolution. With short,
	# thick braids the nearest side of a glove can switch in one tick.
	var _follow: float = 1.0
	var _trailing: Dictionary = {}

	func apply(p: DuelPose, delta: float) -> void:
		_follow = 1.0 - exp(-delta * 19.0)
		super.apply(p, delta)
		_hardware(p)

	func _pose_chain(c: _Chain) -> void:
		super._pose_chain(c)
		var root: Vector3 = _xf[c.bones[0]].origin
		for i: int in c.bones.size():
			var bone: int = c.bones[i]
			var goal: Transform3D = _xf[bone]
			goal.origin -= root
			var last: Transform3D = _trailing.get(bone, goal)
			var next: Transform3D = last.interpolate_with(goal, _follow)
			_trailing[bone] = next
			next.origin += root
			_xf[bone] = next

	# Keep the right eye on the rail. The other half of the face comes
	# from the closed expression. Do this once on the local material.
	func set_face(face: StringName) -> void:
		if _face == face:
			return
		super.set_face(face)
		if face == &"sight" and _skin == null:
			for material: StandardMaterial3D in _face_count:
				if _face_count[material] != 4 or material.albedo_texture == null:
					continue
				_skin = material
				_atlas = material.albedo_texture
				var page: Image = _atlas.get_image()
				if page == null or (page.is_compressed() and page.decompress() != OK):
					break
				var half: int = page.get_width() / 8
				var closed: Rect2i = Rect2i(7 * half, 0, half, page.get_height())
				page.blit_rect(page, closed, Vector2i(half, 0))
				if page.has_mipmaps():
					page.generate_mipmaps()
				_sighting = ImageTexture.create_from_image(page)
				break
		if _sighting != null:
			_skin.albedo_texture = _sighting if face == &"sight" else _atlas
			if _skin.emission_enabled:
				_skin.emission_texture = _skin.albedo_texture

	# The long coat is weighted to the thighs. Check its hem on shallow
	# squats as well as the deep falls covered by the base rig.
	func solve(p: DuelPose) -> void:
		super.solve(p)
		if size != 1.0:
			p = _fitted
		# Raise the seat just enough to clear the hem, re-solving the legs
		# around the planted feet. Leave the base rig's fall slope intact.
		for pass_index: int in 9:
			var sunk: float = maxf(_under(_id["thigh_l"], bone_transform("thigh_l")), _under(_id["thigh_r"], bone_transform("thigh_r")))
			for shin: String in ["shin_l", "shin_r"]:
				sunk = maxf(sunk, _under(_id[shin], bone_transform(shin)))
			if sunk < 0.0001:
				break
			for part: String in ["hips", "chest", "head"]:
				_xf[_id[part]].origin.y += sunk * 1.08
			var hips_b: Basis = bone_transform("hips").basis.orthonormalized()
			_solve_leg("l", p.foot_l, p.foot_l_rot, hips_b, p.hips_rot.y)
			_solve_leg("r", p.foot_r, p.foot_r_rot, hips_b, p.hips_rot.y)
			_solve_arms(p, _id["chest"], bone_transform("chest").basis.orthonormalized())

	func _solve_arms(p: DuelPose, chest: int, chest_b: Basis) -> void:
		_stock_pose = p
		# Right hand in metres from the pelvis, or fixed to the stirrup station.
		var grip_at: Vector3 = (bone_position("hips") + p.hand_r).lerp(p.plant_at, p.plant)
		var shoulder: Vector3 = _xf[chest] * (rest_position("uarm_r") - rest_position("chest"))
		_arm_pose.hand_r = chest_b.inverse() * (grip_at - shoulder) / arm_length()
		_arm_pose.weapon = p.weapon
		_arm_pose.slide = p.slide
		_limp = 0.0
		super._solve_arms(_arm_pose, chest, chest_b)
		# The off hand takes the weight. The right wrist can leave the
		# stock to turn the winch, draw a shaft, or let go in the fall.
		if p.plant > 0.0:
			var w: Transform3D = bone_transform("weapon")
			var shift: Vector3 = (p.plant_at - w.origin) * p.plant
			w.origin += shift
			shift.y += _under(_id["weapon"], w)
			for tag: String in ["weapon", "weapon_base", "weapon_tip"]:
				_xf[_id[tag]].origin += shift
			_bend_bow(p)
		if p.limp > 0.0:
			var loose: Vector3 = p.hand_r
			var wrist: Vector3 = bone_position("hand_r").lerp(loose, p.limp)
			_solve_arm("r", Vector3.ZERO, chest, chest_b, wrist, p.weapon.slerp(p.shield, p.limp), true, 1.0)

		# The soft upper sleeve hangs from the shoulder bone.
		# Carry its hem with the upper arm as the hand turns the wheel.
		for side: String in ["l", "r"]:
			_xf[_id["pauldron_" + side]].basis = _xf[_id["uarm_" + side]].basis

	func _bend_bow(_p: DuelPose) -> void:
		var p: DuelPose = _stock_pose
		var stock: Transform3D = bone_transform("weapon")
		if has_string:
			_xf[_id["weapon_string"]].origin = stock * Vector3(0, 0.330 * size - p.draw, -0.024 * size)
		# Left hand in stock coordinates. 'apart' frees it to go to the belt.
		var chest: int = _id["chest"]
		var b: Basis = _xf[chest].basis.orthonormalized()
		var free: Vector3 = _xf[chest] * (rest_position("uarm_l") - rest_position("chest")) + b * p.plant_on * arm_length()
		var at: Vector3 = (stock * p.hand_l).lerp(free, p.apart)
		_solve_arm("l", Vector3.ZERO, chest, b, at, Quaternion.IDENTITY, false, 1.0)

	func arrow(on_string: float, length: float) -> Transform3D:
		var stock: Transform3D = bone_transform("weapon")
		var rail: Vector3 = stock * Vector3(0, 0.330 * size - _stock_pose.draw, -0.04 * size)
		var way: Vector3 = stock.basis.y
		if on_string >= 0.9999:
			return Transform3D(Basis(DuelPose.aim(way, -stock.basis.z)), rail)
		# Draw point first from the quiver. Only the exposed shaft shows.
		var travel: float = clampf(on_string * 2, 0, 1)
		var seat: float = smoothstep(0.72, 1.0, on_string)
		var up: Vector3 = Vector3(-0.36, 0.93, -0.05).normalized()
		var dir: Vector3 = up.slerp(way, smoothstep(0.10, 0.68, on_string))
		var exposed: float = lerpf(0.55, 1.0, travel)
		var behind: float = lerpf(0.10, 0.15, travel) * size
		var nock: Vector3 = (bone_position("hand_r") - dir * behind).lerp(rail, seat)
		var axis: Basis = Basis(DuelPose.aim(dir, -stock.basis.z))
		axis.y *= exposed
		return Transform3D(axis, nock)


static func _barrel(pitch: float, yaw: float = 0, roll: float = 0) -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(90 - pitch), deg_to_rad(yaw), 0)).get_rotation_quaternion() * Quaternion(Vector3.UP, deg_to_rad(roll))


static func guard(time: float, p: DuelPose) -> void:
	var beat: float = time * 2.18 + 0.43 * sin(time * 0.75)
	var breath: float = sin(beat)
	var lag: float = sin(beat - 0.61)
	var shift: float = sin(time * 1.07)
	var check: float = pow(maxf(0, cos(time * 0.83 - 3.1)), 14)
	p.foot_l = LEAD
	p.foot_r = REAR
	p.foot_l_rot = Vector3(0, 6, 0)
	p.foot_r_rot = Vector3(0, -40, 0)
	p.hips = Vector3(0.009 * shift, -0.047 + 0.005 * breath, -0.008 + 0.009 * shift)
	p.hips_rot = Vector3(4, -24, 0)
	p.chest = Vector3(5 + 1.9 * breath, -13 + 3 * shift, -3)
	p.head = Vector3(-2 - lag + 12 * check, 10 + 4 * shift, 2 + 4 * check)
	p.hand_r = Vector3(-0.166, 0.078 + 0.009 * lag + 0.018 * check, 0.114)
	p.weapon = _barrel(-17 + 2 * lag + 5 * check, 12 + 2 * shift, -16)
	p.hand_l = FORE
	p.draw = LOCK
	p.two_hand = 1.0
	p.apart = 0.0
	p.plant_at = PIN
	p.plant_on = Vector3(0.4, -0.75, -0.1)


static func _home(c: DuelClip, t: float) -> DuelClip:
	var reset: Dictionary = {}
	for ch: StringName in c.tracks:
		if ch != &"foot_r" and ch != &"foot_l":
			reset[ch] = null
	return c.key(t, reset)


static func shot(crit: bool, flight: float, aim: Vector2, other: bool, near: bool, lethal: bool = false) -> DuelClip:
	var c: DuelClip = DuelClip.new()
	var t: float = 0.69 if crit else (0.43 if other else 0.87)
	var line: Vector3 = Vector3(aim.x, aim.y, 1).normalized()
	var sight: Quaternion = DuelPose.aim(line, Vector3.DOWN) * Quaternion(Vector3.UP, deg_to_rad(-38 if other and not crit else -4))
	var grip: Vector3 = Vector3(-0.214, 0.297, 0.106)
	c.at(&"gather", 0).at(&"release", t).at(&"contact", t + flight)
	if crit:
		grip.x = -0.226
		# Drive the heel of the stock into the shoulder. The stirrup falls through the sight line
		# as the front boot lands; the last correction is only a few degrees.
		c.face(&"effort").face(&"sight", 0.39)
		c.key(0.17, {&"hips": Vector3(-0.018, -0.041, -0.048), &"chest": Vector3(-11, -10, 6), &"head": Vector3(4, 12, -3)})
		c.key(0.21, {&"hand_r": Vector3(-0.235, 0.23, 0.14), &"weapon": _barrel(46, 8, -22)})
		c.step(&"foot_l", 0.14, 0.35, Vector3(0.026, 0, 0.15 if near else 0.19), 0.105)
		c.at(&"land", 0.35)
		c.key(0.36, {&"hips": Vector3(0, -0.174, 0.063), &"chest": Vector3(17, -27, 1), &"head": Vector3(3, 24, -2)}, DuelClip.IN)
		c.key(0.41, {&"hand_r": grip, &"weapon": Quaternion(Vector3.RIGHT, 0.08) * sight}, DuelClip.OUT)
		c.key(0.49, {&"hips": Vector3(0, -0.155, 0.056), &"chest": Vector3(13, -32, 4), &"weapon": sight})
	elif other:
		# Turn from the belt, cant the limbs and fire under the front arm.
		grip = Vector3(-0.196, 0.092, 0.112)
		c.face(&"effort")
		c.key(0.12, {&"hips": Vector3(-0.02, -0.077, -0.058), &"chest": Vector3(-7, -2, 2), &"head": Vector3(4, 4, -5)})
		c.key(0.16, {&"hand_r": Vector3(-0.198, 0.089, 0.065), &"weapon": _barrel(-23, 24, -38)})
		c.key(0.33, {&"hips": Vector3(0, -0.101, 0.044), &"chest": Vector3(9, -32, 2), &"head": Vector3(-7, 21, 6)}, DuelClip.OUT)
		c.key(0.39, {&"hand_r": grip, &"weapon": sight})
	else:
		# Load the knees before the lift. Find the cheek, settle on the exhale.
		c.face(&"effort").face(&"sight", 0.51)
		c.key(0.16, {&"hips": Vector3(0, -0.078, 0.02), &"chest": Vector3(14, -9, 0), &"head": Vector3(-6, 13, 0)})
		c.key(0.20, {&"hand_r": Vector3(-0.176, 0.052, 0.14), &"weapon": _barrel(-24, 10, -11)})
		c.key(0.38, {&"hips": Vector3(0, -0.026, -0.016), &"chest": Vector3(-5, -21, 3)})
		c.key(0.49, {&"hand_r": Vector3(-0.224, 0.303, 0.097), &"weapon": Quaternion(Vector3.RIGHT, 0.185) * sight})
		c.key(0.74, {&"hips": Vector3(0, -0.057, 0.031), &"chest": Vector3(8, -31, 5), &"head": Vector3(-1, 10, 6)})
		c.key(0.76, {&"hand_r": grip, &"weapon": sight})
	# Keep the bolt seated and the shoulder loaded right through release.
	# Otherwise OUT starts the kick at the previous aiming key.
	c.key(t, {&"two_hand": 1.0, &"chest": &"stay", &"head": &"stay"}, DuelClip.HOLD)
	c.key(t, {&"hips": Vector3(0, -0.161 if crit else (-0.093 if other else -0.059), 0.032), &"hand_r": grip, &"weapon": sight, &"draw": LOCK})
	_recoil(c, t, grip, sight, crit, other)
	if crit:
		_hand_span(c, t, lethal)
		c.at(&"free", t + (1.10 if lethal else 1.20))
	else:
		_reload(c, t)
	return c


static func _recoil(c: DuelClip, t: float, grip: Vector3, sight: Quaternion, crit: bool, other: bool) -> void:
	var kick: float = 0.56 if crit else (0.22 if other else 0.34)
	c.key(t, {&"apart": 0.0, &"plant_on": Vector3(-0.34, -0.51, 0.67)})
	c.key(t + 0.023, {&"draw": -0.008}, DuelClip.LINEAR)
	c.key(t + (0.08 if crit else 0.06), {&"draw": 0.0, &"weapon": Quaternion(Vector3.RIGHT, -kick) * sight, &"hand_r": grip + Vector3(-0.004, 0.036, -0.042)}, DuelClip.OUT)
	c.key(t + (0.125 if crit else 0.09), {&"chest": Vector3(-24 if crit else -13, -34, 0), &"head": Vector3(-14, 12, -3)}, DuelClip.OUT)
	c.key(t + 0.032, {&"hips": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.14, {&"hips": Vector3(-0.016, -0.091, -0.055 if crit else -0.052)}, DuelClip.OUT)
	c.step(&"foot_r", t + 0.045, t + 0.19, Vector3(-0.035, 0, -0.215 if crit else -0.186), 0.036)
	c.key(t + 0.21, {&"hand_r": Vector3(-0.225, 0.083, 0.164), &"weapon": _barrel(12 if crit else -2, 7, -9), &"head": Vector3(5, 12, 2)})
	c.face(&"effort", t + 0.018).face(&"normal", maxf(t + 0.22, c.time_of(&"contact") + 0.01))
	c.step(&"foot_r", t + 0.24, t + 0.43, null, 0.05)
	if crit:
		c.step(&"foot_l", t + 0.44, t + 0.60, null, 0.056)


## Keep the weight in the forward hand. Pull the string straight back and thumb a fresh bolt onto the rail.
## On a kill the empty stock stays high instead, with the boot still braced.
static func _hand_span(c: DuelClip, t: float, lethal: bool) -> void:
	if lethal:
		c.key(t + 0.48, {&"hips": Vector3(0, -0.04, -0.026), &"chest": Vector3(-11, -18, 4), &"head": Vector3(7, 16, -3), &"hand_r": Vector3(-0.21, 0.14, 0.16), &"weapon": _barrel(52, 8, -16)})
		c.key(t + 1.17, {&"weapon": &"stay", &"hand_r": &"stay", &"chest": &"stay", &"head": &"stay"}, DuelClip.HOLD)
		c.key(t + 1.42, {&"weapon": null, &"hand_r": null, &"chest": null, &"hips": null, &"head": null})
		return
	var at: Vector3 = Vector3(-0.20, 0.317, 0.145)
	var rail: Quaternion = _barrel(8, 9, -19)
	c.key(t + 0.23, {&"plant": 0.0, &"limp": 0.0, &"draw": 0.0, &"two_hand": 1.0})
	c.key(t + 0.41, {&"plant": 1.0, &"plant_at": at, &"weapon": rail, &"limp": 1.0, &"shield": rail, &"hand_r": at + rail * Vector3(-0.03, 0.33, -0.04), &"chest": Vector3(12, 2, -6), &"head": Vector3(14, -6, 0)})
	c.key(t + 0.60, {&"draw": LOCK, &"hand_r": at + rail * Vector3(-0.03, 0.052, -0.04), &"chest": Vector3(-8, -15, 4)}, DuelClip.IN)
	c.at(&"catch", t + 0.60)
	c.key(t + 0.74, {&"hand_r": Vector3(-0.29, 0.55, -0.18), &"shield": _barrel(68, -12), &"two_hand": 0.0})
	c.at(&"take", t + 0.74)
	c.key(t + 0.88, {&"hand_r": Vector3(-0.34, 0.55, 0.15), &"shield": _barrel(9), &"two_hand": 0.5})
	c.key(t + 1.02, {&"hand_r": at + rail * Vector3(0, 0.08, -0.045), &"shield": rail, &"two_hand": 1.0, &"plant": 1.0, &"plant_at": at, &"limp": 1.0, &"weapon": rail})
	c.key(t + 1.12, {&"plant": 0.0, &"limp": 0.0, &"hand_r": Vector3(-0.18, 0.085, 0.14)})
	_home(c, t + 1.22)


static func _reload(c: DuelClip, t: float) -> void:
	# Carry the nose out before turning it down. The left fist takes the
	# butt as the front boot goes through the stirrup.
	c.key(t + 0.10, {&"slide": 0.0, &"hips_rot": &"stay"}, DuelClip.HOLD)
	c.key(t + 0.30, {&"apart": 1.0, &"plant_on": Vector3(-0.24, -0.62, 0.60)})
	c.key(t + 0.38, {&"hand_r": Vector3(-0.117, 0.041, 0.304), &"slide": 0.06, &"weapon": _barrel(-19, 5, -4)})
	c.key(t + 0.46, {&"hips": Vector3(0, -0.041, 0.012), &"chest": Vector3(-9, 34, -4), &"head": Vector3(11, -32, 2)})
	c.key(t + 0.49, {&"weapon": _barrel(-47, -14), &"hand_r": Vector3(0.09, 0.112, 0.34), &"hand_l": Vector3(0.046, 0.013, 0.041), &"slide": 0.0, &"plant": 0.0})
	c.key(t + 0.63, {&"plant": 1.0, &"apart": 0.0, &"weapon": _barrel(-90), &"hips": Vector3(0, -0.09, 0.068), &"hips_rot": Vector3(4, -12, 0), &"chest": Vector3(-3, 20, -2), &"head": Vector3(6, -8, 0)}, DuelClip.OUT)
	c.step(&"foot_l", t + 0.48, t + 0.71, Vector3(-0.063, 0, 0.293), 0.079)
	c.key(t + 0.55, {&"limp": 0.0, &"shield": _barrel(-70)})
	c.key(t + 0.74, {&"limp": 1.0, &"chest": Vector3(0, 16, -6), &"draw": 0.0, &"shield": _barrel(-22)})
	c.at(&"wind", t + 0.74)
	# Load builds on the upward stroke. Sample one turn with linear
	# tangents so the elbow does not stop at the quadrants.
	for i: int in 25:
		var u: float = i / 24.0
		var a: float = TAU * u
		var at: float = t + 0.74 + 0.58 * u - 0.035 * sin(PI * u)
		var wrist: Vector3 = PIN + Vector3(-0.122, -0.186 + 0.067 * cos(a), -0.067 * sin(a) - 0.044)
		c.key(at, {&"hand_r": wrist, &"draw": LOCK * u}, DuelClip.LINEAR)
	c.key(t + 0.94, {&"hips": Vector3(0.018, -0.13, 0.102), &"chest": Vector3(3, 20, -7), &"head": Vector3(8, -10, 1)})
	c.key(t + 1.14, {&"hips": Vector3(0.012, -0.102, 0.116), &"chest": Vector3(-2, 33, -5)})
	c.key(t + 1.32, {&"hips": Vector3(0.01, -0.045, 0.072), &"chest": Vector3(-9, 19, -4), &"head": Vector3(6, -9, -3)})
	c.at(&"catch", t + 1.32)
	c.face(&"effort", t + 0.74).face(&"normal", t + 1.41)
	c.key(t + 1.41, {&"plant_at": PIN, &"weapon": _barrel(-90), &"hand_r": &"stay", &"hand_l": &"stay", &"hips": &"stay", &"chest": &"stay"}, DuelClip.HOLD)
	c.step(&"foot_l", t + 1.42, t + 1.65, null, 0.074)
	c.key(t + 1.55, {&"plant_at": Vector3(0.122, 0.434, 0.355), &"weapon": _barrel(-41, -47), &"hand_r": Vector3(-0.315, 0.385, 0.135), &"shield": _barrel(30)})
	c.key(t + 1.70, {&"plant_at": Vector3(0.10, 0.340, 0.362), &"weapon": _barrel(-10, -49, -14), &"hand_r": Vector3(-0.32, 0.49, -0.133), &"hips_rot": Vector3(2, -15, 0), &"chest": Vector3(-9, -3, -2), &"head": Vector3(1, -12, 0)})
	c.key(t + 1.82, {&"hand_r": Vector3(-0.226, 0.558, -0.225), &"shield": _barrel(68, -12), &"two_hand": 0.0})
	c.at(&"take", t + 1.82)
	c.key(t + 1.96, {&"hand_r": Vector3(-0.38, 0.625, -0.069), &"two_hand": 0.21, &"head": Vector3(11, 7, 3), &"chest": Vector3(-10, -18, 0)})
	c.key(t + 2.10, {&"hand_r": Vector3(-0.329, 0.553, 0.187), &"shield": _barrel(9), &"two_hand": 0.52, &"hand_l": Vector3(0.058, -0.045, 0.012), &"plant_at": Vector3(-0.037, 0.321, 0.366), &"weapon": _barrel(-5, -31, -24)})
	c.key(t + 2.20, {&"plant_at": Vector3(-0.13, 0.345, 0.327), &"weapon": _barrel(-6, -10, -20)})
	c.key(t + 2.24, {&"hand_r": Vector3(-0.183, 0.415, 0.261), &"shield": _barrel(-8, 9, -19), &"two_hand": 0.84, &"hand_l": Vector3(0.083, 0.012, 0.031)})
	c.key(t + 2.34, {&"hand_r": Vector3(-0.156, 0.416, 0.275), &"two_hand": 1.0, &"plant_at": Vector3(-0.163, 0.364, 0.218), &"weapon": _barrel(-9, 9, -19), &"limp": 1.0, &"plant": 1.0})
	c.key(t + 2.45, {&"limp": 0.0, &"plant": 0.0, &"hand_r": Vector3(-0.18, 0.086, 0.145), &"head": Vector3(-5, 12, 0)})
	c.at(&"free", t + 2.60)
	_home(c, t + 2.68)


static func caught() -> DuelClip:
	var c: DuelClip = DuelClip.new()
	c.key(0.10, {&"chest": Vector3(-4, 6, 4), &"head": Vector3(-7, 7, 0), &"hand_r": Vector3(-0.232, 0.055, 0.067), &"weapon": _barrel(-24, -10, -8), &"apart": 0.75})
	return _home(c, 0.44)


static func flinch() -> DuelClip:
	var c: DuelClip = DuelClip.new().face(&"hurt").face(&"normal", 0.33)
	c.key(0.066, {&"head": Vector3(3, -19, -13), &"chest": Vector3(-7, 26, 9), &"hips": Vector3(0, -0.065, -0.026)}, DuelClip.OUT)
	c.key(0.10, {&"hand_r": Vector3(-0.311, 0.073, 0.018), &"weapon": _barrel(-16, -18, 2), &"apart": 1.0, &"plant_on": Vector3(0.15, -0.75, 0.43)})
	c.key(0.19, {&"chest": Vector3(8, 9, 5), &"head": Vector3(5, 7, -4), &"hips": Vector3(0, -0.084, -0.011)})
	c.key(0.32, {&"weapon": _barrel(-22, 5, -19), &"hand_r": Vector3(-0.185, 0.064, 0.134)})
	return _home(c, 0.45)


static func heavy_hit() -> DuelClip:
	var c: DuelClip = DuelClip.new().face(&"hurt").face(&"effort", 0.49).face(&"normal", 0.89)
	c.key(0.08, {&"head": Vector3(-25, -16, -14), &"chest": Vector3(-27, 37, 7)}, DuelClip.OUT)
	c.key(0.064, {&"hips_rot": &"stay"}, DuelClip.HOLD)
	c.key(0.22, {&"hips_rot": Vector3(-2, -4, 3)})
	c.key(0.13, {&"hips": Vector3(0, -0.071, -0.104), &"hand_r": Vector3(-0.324, 0.114, 0.118), &"weapon": _barrel(19, -24, 13), &"apart": 1.0, &"plant_on": Vector3(0.38, -0.12, 0.75)}, DuelClip.OUT)
	c.step(&"foot_r", 0.01, 0.16, REAR + Vector3(0, 0, -0.161), 0.069)
	c.step(&"foot_l", 0.17, 0.32, LEAD + Vector3(0, 0, -0.17), 0.08)
	c.key(0.29, {&"hips": Vector3(-0.015, -0.157, -0.206), &"chest": Vector3(9, 13, -9), &"head": Vector3(18, 3, 9)})
	c.key(0.49, {&"hips": Vector3(0, -0.154, -0.19), &"hips_rot": Vector3(5, -8, 1), &"chest": Vector3(27, 5, -7), &"hand_r": Vector3(-0.213, 0.024, 0.204), &"weapon": _barrel(-17, 6, -9), &"plant_on": Vector3(0.45, -0.78, 0.32)})
	c.key(0.62, {&"head": Vector3(-8, 13, 0), &"apart": 0.22})
	c.step(&"foot_l", 0.63, 0.82, null, 0.056)
	c.key(0.83, {&"hips": Vector3(0, -0.083, -0.071), &"chest": Vector3(13, -9, -3)})
	c.step(&"foot_r", 0.84, 1.03, null, 0.054)
	return _home(c, 1.12)


static func block() -> DuelClip:
	var t: float = DuelClips.BLOCK_LEAD
	var c: DuelClip = DuelClip.new().face(&"effort").face(&"normal", 0.48)
	c.key(t - 0.08, {&"hand_r": Vector3(-0.15, 0.134, 0.239)})
	c.key(t - 0.021, {&"hips": Vector3(0, -0.082, 0.045), &"chest": Vector3(-4, 11, -2), &"head": Vector3(2, 2, 8), &"hand_r": Vector3(-0.051, 0.19, 0.29), &"weapon": _barrel(65, 22, -9), &"hand_l": Vector3(0.044, 0.009, 0.028)})
	DuelClips.stand_still(c, t)
	c.key(t + 0.06, {&"hips": Vector3(0, -0.107, 0.037), &"chest": Vector3(-6, 8, 6), &"hand_r": Vector3(-0.062, 0.211, 0.28), &"weapon": _barrel(71, 22, -8)}, DuelClip.OUT)
	c.key(t + 0.18, {&"chest": Vector3(4, 8, 1), &"hand_r": Vector3(-0.095, 0.174, 0.305), &"weapon": _barrel(49, 35, -22)})
	return _home(c, t + 0.53)


static func dodge(more: float) -> DuelClip:
	var c: DuelClip = DuelClip.new().face(&"effort").face(&"normal", 0.61)
	var back: float = clampf(0.35 + more, 0.28, 0.451)
	c.key(0.034, {&"weapon": &"stay", &"hand_r": Vector3(-0.215, 0.084, 0.115), &"hips": Vector3(0, -0.088, -0.032), &"chest": Vector3(11, -10, 3)})
	c.key(0.12, {&"hips": Vector3(0, -0.111, -back * 0.345), &"chest": Vector3(-21, 6, 5), &"head": Vector3(6, 3, 0)})
	c.key(0.17, {&"hand_r": Vector3(-0.318, 0.083, -0.011), &"weapon": _barrel(9, -81, -15), &"apart": 1.0, &"plant_on": Vector3(0.6, -0.64, 0.11)})
	c.step(&"foot_r", 0.008, 0.12, REAR + Vector3(0, 0, -back * 0.57), 0.053)
	c.step(&"foot_l", 0.121, 0.237, LEAD + Vector3(0, 0, -back), 0.046)
	c.step(&"foot_r", 0.238, 0.35, REAR + Vector3(0, 0, -back), 0.048)
	c.key(0.238, {&"hips": Vector3(0, -0.114, -back * 0.84)})
	c.key(0.35, {&"hips": Vector3(0, -0.136, -back), &"chest": Vector3(6, -7, -3), &"head": Vector3(-4, 12, 4)}, DuelClip.OUT)
	c.key(0.53, {&"hips": Vector3(0, -0.094, -back), &"weapon": _barrel(-8, -38, -8), &"hand_r": Vector3(-0.282, 0.071, 0.126)})
	c.step(&"foot_r", 0.53, 0.70, REAR + Vector3(0, 0, -back * 0.41), 0.057)
	c.step(&"foot_l", 0.705, 0.94, null, 0.067)
	c.step(&"foot_r", 0.947, 1.11, null, 0.046)
	c.key(0.70, {&"hips": Vector3(0, -0.083, -back * 0.69), &"chest": Vector3(13, -13, -3)})
	c.key(0.94, {&"hips": Vector3(0, -0.107, -back * 0.18)})
	c.at(&"push", 0.034).at(&"land", 0.12)
	return _home(c, 1.18)


static func duck() -> DuelClip:
	var c: DuelClip = DuelClip.new().face(&"effort").face(&"normal", 0.48)
	c.key(0.17, {&"hips": Vector3(0, -0.154, -0.05), &"hips_rot": Vector3(18, -18, 0), &"chest": Vector3(32, -12, -7), &"head": Vector3(16, 9, 0), &"hand_r": Vector3(-0.235, 0.062, 0.225), &"weapon": _barrel(-13, 11, -9)})
	DuelClips.stand_still(c, 0.34)
	return _home(c, 0.69)


static func death(hard: bool) -> DuelClip:
	var c: DuelClip = DuelClip.new().face(&"hurt").face(&"closed", 0.32)
	c.key(0.11, {&"hips": Vector3(0, -0.042, -0.064), &"chest": Vector3(-31 if hard else -16, 18, 5), &"head": Vector3(-21, 0, 0), &"apart": 1.0, &"hand_r": Vector3(-0.28, 0.104, 0.036), &"weapon": _barrel(8, -21)}, DuelClip.OUT)
	c.step(&"foot_r", 0.02, 0.22, Vector3(-0.028, 0, -0.245), 0.067)
	c.key(0.30, {&"hips": Vector3(0, -0.192, -0.152), &"hips_rot": Vector3(-35, -9, 0), &"chest": Vector3(32, 4, -5), &"head": Vector3(22, 7, 4)}, DuelClip.IN)
	c.key(0.39, {&"hips": Vector3(0, -0.224, -0.21), &"hand_r": Vector3(-0.362, 0.041, 0.027), &"weapon": _barrel(-15, -32), &"plant_on": Vector3(1.0, -0.30, 0.20)}, DuelClip.OUT)
	c.step(&"foot_l", 0.23, 0.54, Vector3(0.068, 0, -0.187), 0.057)
	c.key(0.50, {&"hips": Vector3(-0.045, -0.32, -0.287), &"hips_rot": Vector3(-60, -13, 8), &"chest": Vector3(29, 12, -9), &"head": Vector3(18, 9, 5)})
	c.key(0.65, {&"hips": Vector3(0, -0.32, -0.29), &"hips_rot": Vector3(-84, 0, 0), &"chest": Vector3(-4, 0, 0), &"gaze": 0.0, &"head": Vector3(4, 4, 0)}, DuelClip.IN)
	c.key(0.62, {&"hand_r": Vector3(-0.421, 0.064, -0.08), &"weapon": _barrel(9, -16), &"limp": 0.0, &"plant": 0.0, &"plant_at": Vector3(-0.39, 0.167, -0.436), &"shield": _barrel(9, -16), &"plant_on": Vector3(1.02, 0.06, -0.24)})
	c.key(0.76, {&"hand_r": Vector3(-0.338, 0.111, -0.494), &"limp": 1.0, &"plant": 1.0, &"plant_at": Vector3(-0.43, 0.082, -0.406), &"weapon": _barrel(-8, -12), &"shield": _barrel(-15, -26)}, DuelClip.IN)
	c.key(0.85, {&"weapon": _barrel(6, -10), &"plant_at": Vector3(-0.436, 0.071, -0.406)}, DuelClip.OUT)
	c.key(0.94, {&"weapon": _barrel(-2, -10), &"plant_at": Vector3(-0.442, 0.065, -0.406)}, DuelClip.IN)
	c.key(1.03, {&"weapon": _barrel(0, -10)})
	c.key(0.81, {&"hand_r": Vector3(-0.31, 0.066, -0.505), &"hips": Vector3(0, -0.34, -0.29), &"head": Vector3(2, 24, -2)})
	c.at(&"seat", 0.32).at(&"fall", 0.65).at(&"still", 1.07)
	# Match the theatre death hold. Only a full clip preview sees the reset.
	DuelClips.stand_still(c, 30.0)
	c.step(&"foot_l", 30.0, 30.6, null)
	c.step(&"foot_r", 30.6, 31.0, null)
	return _home(c, 31.1)


static func victory() -> DuelClip:
	# Roll the catch into view. Test it once and nod after the spring returns.
	var c: DuelClip = DuelClip.new()
	c.key(0.18, {&"hips": Vector3(0, -0.074, 0.026), &"chest": Vector3(8, -8, 0), &"head": Vector3(14, 12, 1)})
	c.key(0.48, {&"hips": Vector3(0, -0.022, -0.024), &"chest": Vector3(-10, 10, -4), &"hand_r": Vector3(-0.142, 0.105, 0.224), &"weapon": _barrel(8, 21, 33), &"head": Vector3(10, 3, -8)})
	c.key(0.64, {&"hand_l": Vector3(0.085, 0.092, -0.068)})
	c.key(0.78, {&"hand_l": Vector3(0.049, 0.067, -0.035), &"weapon": _barrel(3, 21, 29)}, DuelClip.IN)
	c.key(0.86, {&"weapon": _barrel(9, 21, 32)}, DuelClip.OUT)
	c.key(1.05, {&"head": Vector3(-8, 11, 0), &"hand_l": FORE})
	c.key(1.23, {&"head": Vector3(14, 10, 0)}, DuelClip.OUT)
	c.key(1.39, {&"head": Vector3(1, 9, 0)})
	return _home(c, 1.67)
