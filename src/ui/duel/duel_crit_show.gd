class_name DuelCritShow
extends Node3D
## One show per theatre. The clip clocks the portrait, the theatre clocks the gust through hit-stop.
static var calm: bool = false
const LENGTH: float = 0.50
var panel: DuelCritPanel = DuelCritPanel.new()
var lamp: OmniLight3D = OmniLight3D.new()
var wake: DuelCritWake = DuelCritWake.new()
var _stage: DuelStage
var _camera: DuelCamera
var _plan: DuelExchange
var _open: float
var _at: float = -1.0
var _kick: Vector2
var _tint: Color
var _frames: int = 0
var _last: Vector2
var impact: Vector3
var stamp_scale: float = 1.0
var _picture: TextureRect
var _print: ShaderMaterial = ShaderMaterial.new()
var _launch: float
var _push: float
var _hold: float
var _before: Vector3


## The spell keeps its own approach and landing. Only its white flash gives way to the print of the whole picture.
class Casting extends DuelMagic:
	func _flash(at: Vector3, extent: float, life: float) -> void:
		if not DuelCritShow.calm and (_plan == null or not _plan.crit):
			super._flash(at, extent, life)


func prepare(theatre: DuelTheatre, fighters: Array[Dictionary]) -> void:
	_picture = theatre._picture
	_print.shader = preload("res://src/ui/duel/duel_crit_impact.gdshader")
	_stage = theatre._stage
	_camera = theatre._camera
	theatre.add_child(panel)
	theatre.move_child(panel, theatre._picture.get_index() + 1)
	panel.prepare(fighters)
	panel.frame(theatre._actors[0], 0.4, Color.WHITE, theatre.size)
	panel.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(wake)
	add_child(lamp)
	lamp.layers |= DuelStage.FIGURE_LAYER
	lamp.omni_range = 1.65
	lamp.omni_attenuation = 1.2
	lamp.light_specular = 0.38
	lamp.hide()


## Long robes can fold over the caster's trailing boot as the wind changes.
## Give the whole fold room to swing behind the body. The fixed shoulder seam stays put.
static func allow_for_hem(actor: DuelActor) -> void:
	if actor.style != DuelStyles.STAFF:
		return
	var rig: DuelRig = actor.rig
	for probe: DuelRig._Probe in rig._probes:
		if not probe.chain.is_cape:
			continue
		for i: int in range(probe.room.size()):
			if not rig._solids[i].is_arm:
				probe.room[i] += 0.038


func begin(plan: DuelExchange) -> void:
	reset()
	if not plan.crit:
		return
	_plan = plan
	_push = 0.0
	_tint = DuelStyles.trail(plan.attacker.style) if plan.spell.is_empty() else plan.spell["main"]
	_launch = plan.release if plan.shot else plan.rush_at()
	_open = maxf(0.0, minf(plan.contact - 0.12, _launch + 0.025) - LENGTH)


func hit(clock: float, spot: Vector3, fx: DuelFx, cloth: Array[Color]) -> void:
	if _plan == null:
		return
	_at = clock
	impact = spot
	_hold = DuelTheatre._pause(_plan).x
	_print.set_shader_parameter("steel", _tint)
	_last = Vector2.ZERO
	_frames = 0
	var actor: DuelActor = _plan.attacker
	var forward: Vector3 = actor.facing()
	var dir: Vector3 = forward
	if not _plan.shot and not _plan.attack.thrust:
		dir = (actor.bone("weapon_tip") - _before + forward * 0.06).normalized()
	elif _plan.shot:
		dir = _plan.flies_to().normalized()
	var heavy: bool = DuelStyles.is_heavy(actor.style) or actor.rig.key in ["leona", "ice_king"]
	_kick = Vector2(dir.dot(_camera.basis.x), dir.y).normalized() * (0.125 if heavy else 0.082) * (1.25 if _plan.lethal else 1.0)
	_camera.aim = impact
	if _plan.attack.thrust:
		_camera.punch_limit = 0.026 if heavy else 0.021
	lamp.position = spot + _camera.basis.z * 0.32 - forward * 0.15
	lamp.light_color = _tint.lerp(Color("ffebbf"), 0.42)
	wake.start(_plan.target.bone("hips"), heavy and not _plan.shot and not _plan.attack.moments.has(&"bite"))
	if _plan.attack.moments.has(&"blunt"):
		fx.sparks(spot, dir, 16, 0.80, true)
	else:
		fx.sparks(spot, dir, 10 if _plan.shot else 19, 1.25, true)
	fx.chips(spot, dir, cloth, 9, 1.2)


func advance(clock: float, canvas: Vector2) -> void:
	if _plan == null:
		return
	var time: float = _plan.time()
	if _at < 0.0 and not _plan.shot and not _plan.attack.thrust:
		_before = _plan.attacker.bone("weapon_tip")
	var phase: float = (time - _open) / minf(LENGTH, maxf(0.01, _plan.contact - 0.045))
	_camera.rush = 0.0
	if not calm and _push < 1.0:
		var start: float = minf(_launch, _plan.contact - 0.18)
		var push: float = smoothstep(start, _plan.contact, time)
		if _at >= 0.0:
			push = 1.0
		_camera.rush = (push - _push) / (1.0 - _push)
		_camera.aim = impact if _at >= 0.0 else _plan.target.bone("chest")
		_push = push
	if _at < 0.0 and time < _plan.contact - 0.04:
		var breath: float = smoothstep(0.0, 0.15, time)
		_stage.breathe(breath)
		# Make room before a late release. Short attacks open on the camera cut itself.
		var room: float = smoothstep(-0.17, 0.0, time - _open) if _open > 0.17 else 1.0
		var height: float = 0.38 if _plan.lethal else 0.32
		_camera.strip = (height + 0.005) * room * (1.0 - smoothstep(0.87, 1.0, phase))
		if phase >= 0.0 and phase < 1.0:
			panel.frame(_plan.attacker, phase, _tint, canvas, height)
		else:
			panel.shut()
		return
	_camera.strip = 0.0
	panel.shut()
	if _at < 0.0:
		if time >= _plan.contact:
			reset()
		return
	var age: float = clock - _at
	if age >= 1.0:
		reset()
		return
	# Keep the floor, cast shadows and skyline through the entire hold.
	if calm:
		_stage.breathe(1.0 - smoothstep(_hold, _hold + 0.34, age))
	else:
		_stage.breathe(1.0 - smoothstep(_hold * 0.55, _hold, age))
	lamp.visible = not calm and age < 0.046 and _frames < 3
	lamp.light_energy = 1.65 * (1.0 - smoothstep(0.0, 0.05, age))
	_frames += 1
	_camera.punch = Vector2.ZERO if calm else _kick * (1.0 - smoothstep(0.0, 0.082, age))
	wake.move(age)
	for actor: DuelActor in [_plan.attacker, _plan.target]:
		actor.rig.updraft = DuelCritWake.push(age, actor.position.distance_to(wake.position))


## Project only after the lens has moved. The kick and the drawn rays share the wound.
func frame_hit(clock: float, canvas: Vector2) -> void:
	if _at < 0.0:
		return
	var u: float = (clock - _at) / _hold
	if calm or u >= 1.0:
		_picture.material = null
		return
	_print.set_shader_parameter("wound", _camera.picture_position(impact))
	_print.set_shader_parameter("aspect", canvas.aspect())
	_print.set_shader_parameter("beat", 0 if u < 0.27 else (1 if u < 0.59 else 2))
	_print.set_shader_parameter("progress", (u - 0.59) / 0.41)
	_picture.material = _print


func reset() -> void:
	if _plan == null:
		return
	_picture.material = null
	_camera.rush = 0.0
	_camera.aim = Vector3.ZERO
	_stage.breathe(0.0)
	_camera.strip = 0.0
	_camera.punch = Vector2.ZERO
	_camera.punch_limit = 0.0
	_camera.rest()
	panel.shut()
	lamp.hide()
	if _at >= 0.0:
		wake.move(1.0)
	_plan.attacker.rig.updraft = 0.0
	_plan.target.rig.updraft = 0.0
	_at = -1.0
	_plan = null


## Follow the victim in screen space. Inflate each outline by the stamp's half size
## once. Then even a narrow space between crossing blades costs just a point test.
func stamp(victim: DuelActor, box: Vector2, canvas: Vector2) -> Vector2:
	stamp_scale = 1.0
	if _plan == null:
		return Vector2(0.5, 0.2)
	var view: Dictionary = _camera.view()
	var avoid: Array[PackedVector2Array] = []
	for actor: DuelActor in [_plan.target, _plan.attacker]:
		for part: String in ["head", "weapon"]:
			if actor.rig.has_bone(part):
				var points: PackedVector2Array = _camera.all_from(view, actor.outline([part]), canvas)
				avoid.append(Geometry2D.convex_hull(points))
	if _frames <= 16:
		var wound: Vector2 = _camera.picture_from(view, impact)
		avoid.append(DuelTheatre._corners(Rect2(wound * canvas, Vector2.ZERO).grow(0.045 * canvas.y)))
	var head: Vector2 = _camera.picture_from(view, victim.bone("head"))
	var side: float = -victim.facing().x
	var home: Vector2 = head + Vector2(side * 0.22, -0.08)
	var near: Vector2 = home if _last == Vector2.ZERO else _last.lerp(home, 0.07)
	var best: Vector2 = home
	var least: float = INF
	for weight: float in [1.0, 0.86, 0.72, 0.60]:
		var half: Vector2 = (box * weight * 0.5 + Vector2.ONE * canvas.y * 0.019) / canvas
		var border: Vector2 = half + Vector2(0.036, 0.036)
		var bottom: float = _camera.floor_line - border.y
		if border.x >= 0.5 or border.y > bottom:
			continue
		var forbidden: Array[PackedVector2Array] = []
		var offsets: PackedVector2Array = DuelTheatre._corners(Rect2(-half, 2.0 * half))
		for hull: PackedVector2Array in avoid:
			var expanded: PackedVector2Array = []
			for q: Vector2 in hull:
				for offset: Vector2 in offsets:
					expanded.append(q + offset * canvas)
			if expanded.size() >= 4:
				forbidden.append(Geometry2D.convex_hull(expanded))
		for i: int in range(64):
			var at: Vector2 = near
			if i > 0:
				var x: float = float((i - 1) % 9) * 0.125
				if side > 0.0:
					x = 1.0 - x
				var y: float = floorf((i - 1) / 9.0) / 6.0
				at = Vector2(lerpf(border.x, 1.0 - border.x, x), lerpf(border.y, bottom, y))
			at = at.clamp(border, Vector2(1.0 - border.x, bottom))
			if at.x + half.x > DuelTheatre.SKIP_CORNER.x - 0.05:
				at.y = maxf(at.y, half.y + DuelTheatre.SKIP_CORNER.y)
			var cost: float = near.distance_squared_to(at) + home.distance_squared_to(at) * 0.15 + (1.0 - weight) * 0.24
			if (at.x - head.x) * side <= 0.0:
				cost += 0.36
			if cost >= least:
				continue
			for shape: PackedVector2Array in forbidden:
				if Geometry2D.is_point_in_polygon(at * canvas, shape):
					cost += 3.0
					if cost >= least:
						break
			if cost < least:
				least = cost
				best = at
				stamp_scale = weight
			if least < 0.0004:
				break
		if least < (1.0 - weight + 0.13) * 0.24:
			break
	_last = best
	return best
