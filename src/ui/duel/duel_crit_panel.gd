class_name DuelCritPanel
extends TextureRect
## A second performance for the lens. The same skinned models, without their mounts.
## Keep the blade in the foreground even when the real hand is far behind the back.

const STRIP: Shader = preload("res://src/ui/duel/duel_crit_panel.gdshader")
var view: SubViewport = SubViewport.new()
var _lens: Camera3D = Camera3D.new()
var _paint: ShaderMaterial = ShaderMaterial.new()
var _arrows: Array[DuelArrow] = []
var _faces: Array[DuelRig] = []
var _inks: Array[Color] = []
var _jewel: MeshInstance3D = MeshInstance3D.new()
var _glow: StandardMaterial3D = StandardMaterial3D.new()
var _fire: OmniLight3D = OmniLight3D.new()
var _rim: DirectionalLight3D = DirectionalLight3D.new()


func prepare(fighters: Array[Dictionary]) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.size = Vector2i(1088, 272)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	texture = view.get_texture()
	_paint.shader = STRIP
	material = _paint
	view.add_child(_lens)
	_lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	_lens.current = true
	var env: Environment = Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d1dfff")
	env.ambient_light_energy = 0.52
	_lens.environment = env
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 32, 0)
	key.light_color = Color("ffe1ba")
	key.light_energy = 1.45
	view.add_child(key)
	_rim.rotation_degrees = Vector3(-20, -132, 0)
	_rim.light_energy = 3.4
	view.add_child(_rim)
	view.add_child(_fire)
	var gem: SphereMesh = SphereMesh.new()
	gem.radial_segments = 10
	gem.rings = 5
	_jewel.mesh = gem
	_glow.emission_enabled = true
	_jewel.material_override = _glow
	view.add_child(_jewel)
	_fire.omni_range = 0.75
	for f: Dictionary in fighters:
		var face: DuelRig = DuelRig.new()
		view.add_child(face)
		face.setup(f["model"], f["faction"])
		face.set_face(&"effort")
		face.settle(DuelPose.new())
		var arrow: DuelArrow = DuelArrow.of(face.key) if face.has_string else null
		if arrow != null:
			face.add_child(arrow)
			arrow.hide()
		_arrows.append(arrow)
		_faces.append(face)
		_inks.append(DuelTheatre.SIDE_COLOR.get(f["faction"], Color.WHITE))
	hide()


func shut() -> void:
	hide()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func frame(actor: DuelActor, phase: float, tint: Color, canvas: Vector2, height: float = 0.32) -> void:
	var side: float = actor.facing().x
	var index: int = 0 if side > 0 else 1
	var face: DuelRig = _faces[index]
	_faces[1 - index].hide()
	face.show()
	var p: DuelPose = DuelPose.new()
	var snap: float = smoothstep(0.64, 0.86, phase)
	face.set_face(&"normal" if phase < 0.38 else &"effort")
	p.chest.y = 12.0 + actor._pose.chest.y * 0.24 + snap * 12.0
	p.head = actor._pose.head * 0.2 + Vector3(-2.0 + phase * 13.0, 16.0 + 18.0 * phase, -8.0 + snap * 10.0)
	face.updraft = phase
	var h: float = face.height
	var draw: bool = actor.style in [DuelStyles.BOW, DuelStyles.SHORTBOW] and face.has_string
	var shaft: bool = actor.style in [DuelStyles.SPEAR, DuelStyles.LANTERN, DuelStyles.PIKE]
	if draw or shaft:
		_grip(actor, face, p, draw)
	# Only the face and grip fit this lens. Keep the settled folds on their
	# anchors instead of simulating a third cape outside the portrait.
	face.apply(p, 0.0)
	var center: Vector3 = face.bone_position("head") + Vector3.UP * h * 0.095
	_lens.size = h * (0.322 - 0.048 * phase)
	_lens.position = center + Vector3(0.12 * h, 0, 1.6)
	if shaft:
		_lens.position.x -= 0.16 * h
	var cut: Vector3 = center + Vector3.RIGHT * 0.30 * h
	var along: Vector3 = Vector3(1, 0.48, 0)
	_jewel.visible = actor.style == DuelStyles.STAFF and face.has_bone("weapon")
	_fire.visible = DuelStyles.is_magic(actor.style)
	_fire.light_color = tint
	_fire.light_energy = 0.2 + 2.7 * phase * phase
	_fire.position = center + Vector3(0.22, 0.02, 0.20)
	if draw:
		var arrow: DuelArrow = _arrows[index]
		if arrow != null:
			arrow.visible = actor.has_arrow
			arrow.transform = face.arrow(1.0, arrow.long)
		cut = face.bone_position("weapon_string")
		along = face.bone_position("weapon_tip") - cut
	elif shaft:
		cut = face.bone_position("hand_" + face.weapon_side)
		along = face.bone_transform("weapon").basis.y
	elif face.has_bone("weapon"):
		# The weapon and its children turn as a unit about the grip.
		var bow: bool = DuelStyles.is_bow(actor.style)
		var axe: bool = DuelStyles.TABLE[actor.style]["category"] == "axe"
		var angle: float = (0.30 if bow else 0.72) + phase * 0.15 + snap * 0.36
		var axes: Basis = Basis(Vector3.BACK, -angle) * Basis(Vector3.UP, 1.35)
		var length: float = face.reach - (0.067 if axe else 0.14)
		if bow:
			length = 0.0
		var at: Vector3 = center + Vector3(0.34 if axe else 0.30, 0.096 if axe else -0.018, 0.36) * h - axes.y * length
		var tip: Vector3 = actor._pose.weapon * Vector3.UP
		if axe:
			at.z = center.z - 0.245 * h
			at.x += h * (minf(0.0, tip.z) * 0.86 + 0.17 * snap)
			at.y += h * (tip.y * 0.075 - snap * 0.08)
		else:
			at += h * Vector3(0.075 * tip.z, 0.065 * tip.y - 0.065 * snap, 0.0)
		if _jewel.visible:
			_jewel.position = at + axes.y * (face.reach - 0.034)
			_jewel.scale = Vector3.ONE * (0.02 + 0.076 * phase) * h
			_glow.albedo_color = tint
			_glow.emission = tint
			_glow.emission_energy_multiplier = 0.6 + phase * 3.0
			_fire.position = _jewel.position + Vector3(0, 0, 0.04)
		cut = at + axes.y * length
		along = axes.y
		var bone: int = face._id["weapon"]
		face._skel.set_bone_pose(bone, face._xf[face._parent[bone]].affine_inverse() * Transform3D(axes, at))
	_rim.light_color = tint
	_paint.set_shader_parameter("ink", _inks[index])
	_paint.set_shader_parameter("steel", tint)
	_paint.set_shader_parameter("side", side)
	_paint.set_shader_parameter("phase", phase)
	# Orthographic projection in strip coordinates. Latch the line when the weapon opens the gap.
	if phase <= 0.81:
		var offset: Vector3 = (cut - _lens.position) / _lens.size
		var normal: Vector2 = Vector2(along.y * 4.0, along.x)
		_paint.set_shader_parameter("origin", Vector2(0.5 + offset.x * 0.25, 0.5 - offset.y))
		_paint.set_shader_parameter("across", normal.normalized() if normal.length() > 0.01 else Vector2.UP)
	size = Vector2(canvas.x, canvas.y * height)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()


## Bring the fist up beside the cheek. Use the field's weapon rotation in side view,
## then let the arm solver carry the shaft or pull the live string to the second hand.
func _grip(actor: DuelActor, face: DuelRig, p: DuelPose, draw: bool) -> void:
	face.solve(p)
	var h: float = face.height
	var hand: String = face.weapon_side
	var chest: Transform3D = face.bone_transform("chest")
	var shoulder: Vector3 = chest * (face.rest_position("uarm_" + hand) - face.rest_position("chest"))
	var tip: Vector3 = actor._pose.weapon * Vector3.UP
	var target: Vector3 = face.bone_position("head")
	p.weapon = Quaternion(Vector3.UP, PI * 0.5) * actor._pose.weapon
	if draw:
		p.draw = actor._pose.draw
		p.two_hand = 1.0
		target += Vector3(0.35 + 0.07 * p.draw, -0.016 - 0.045 * tip.z, 0.145) * h
	else:
		p.slide = actor._pose.slide - actor.rig.grip
		target += Vector3(-0.21 + 0.035 * tip.z, 0.05 + 0.036 * tip.y, -0.085) * h
	var reach: Vector3 = chest.basis.inverse() * (target - shoulder) / face._arm_length(hand)
	if hand == "l":
		p.hand_l = reach
	else:
		p.hand_r = reach
	if draw:
		# The field shot can be aimed down from a jump. Let the nock come
		# back to the cheek without carrying the glove up over the eyes.
		face.solve(p)
		var nock: Vector3 = face.bone_position("weapon_string")
		var grip: Vector3 = face.bone_position("weapon")
		var high: float = nock.y - face.bone_position("head").y + 0.027 * h
		var tilt: float = clampf(atan2(high, maxf(0.08, grip.x - nock.x)), 0.0, 0.58)
		p.weapon = Quaternion(Vector3.BACK, tilt) * p.weapon
