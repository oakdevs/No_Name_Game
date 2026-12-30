class_name DuelTheatre
extends Control
## Plays a duel as a 3D scene: stage, two rigged fighters, camera, effects and floating numbers.
## It knows nothing about the battle rules. The combat screen tells it what happened and awaits it.
##
## prepare() returns false when a fighter has no rigged model or nothing can be drawn (headless), and the
## caller keeps its older presentation.

const HOME: float = 0.80
## How far from the middle the fighters stand when they are two fields apart, and three or more.
const APART: Array[float] = [1.30, 1.55]
const WIDE: Dictionary = {"azimuth": 10.0, "elevation": 7.0, "distance": 3.85, "target": Vector3(0.0, 0.50, 0.0), "fov": 28.0}
## When the camera goes back to that after a blow, in seconds of the fight, and how fast.
const WIDE_AFTER: float = 0.18
const WIDE_AFTER_CRITICAL: float = 0.24
const WIDE_TIGHTNESS: float = 6.0
## Low angles over the attacker's shoulder for a critical, for an attacker on the left (mirrored on the right).
const CRITICAL: Dictionary = {"azimuth": -34.0, "elevation": 3.0, "distance": 2.95, "target": Vector3(-0.30, 0.52, 0.0), "fov": 34.0}
## How far ahead of the action the camera makes room.
const LOOK_AHEAD: float = 0.48
## Moments ahead to work out in one frame at most. A new blow has 15 to catch up with.
const LOOKS: int = 5
## Microseconds of planning after which the rest of it waits for the next frame, in a duel somebody watches.
const PLANNING: int = 4000
## In a fight with somebody taller than usual everything up to this height in metres stays in the picture, or up to so far
## above their heads.
const BRIM: float = 1.75
const ABOVE_HEADS: float = 0.08
## For looking ahead: the length of a picture, in seconds.
const FRAME: float = 1.0 / 60.0
## How far a reaction has gone when time stops at the impact.
const INTO_IMPACT: float = 0.022
## Seconds the camera has after a shot to get both fighters into the picture again.
const WIDENING: float = 0.5
## How fast cloth moves on while time stands still on a contact.
const CLOTH_IN_FREEZE: float = 0.45
const SIDE_COLOR: Dictionary = {"player": Color(0.16, 0.44, 1.0), "enemy": Color(1.0, 0.16, 0.13), "ally": Color(0.20, 0.80, 0.32)}

## The start of every frame while a duel runs, before anything moves.
signal ticked

## Called with a list of sound names, first available wins.
var play_sound: Callable = Callable()
## The unit cards at the bottom of the picture; fighters and weapons stay above their upper edge.
var cards: Control = null

var _viewport: SubViewport = null
var _picture: TextureRect = null
var _numbers: Control = null
var _curtain: ColorRect = null
var _world: Node3D = null
var _stage: DuelStage = null
var _fx: DuelFx = null
var _camera: DuelCamera = null
var _actors: Array[DuelActor] = []
## Half the distance between the fighters.
var _home: float = HOME
## The arrow in each fighter's hand (null for whoever has no bow), and those that have been shot.
var _held: Array[DuelArrow] = []
var _spent: Array[DuelArrow] = []
## The magic of each fighter, null for whoever has none.
var _magic: Array[DuelMagic] = []
## The arrow that is in the air.
var _flying: DuelArrow = null
var _terrains: Array[String] = ["plains", "plains"]
var _mood: Dictionary = {}
var _furnished: bool = false
var _speed: float = 1.0
var _skipped: bool = false
var _active: bool = false
var _freeze: float = 0.0
var _recoil: float = 0.0
var _slow: float = 0.0
var _struck: DuelActor = null
## The blow on its way: time stops exactly on its contact pose at any frame rate.
var _striker: DuelActor = null
var _strike_at: float = 0.0
var _on_landing: Callable = Callable()
## The blow being shown, for the camera; null between blows.
var _exchange: DuelExchange = null
## Everywhere the weapons go in both fighters' ordinary attacks. The wide shot always has room for it, so the
## camera can stay calm.
var _wide_room: PackedFloat32Array
var _wide_aspect: float
var _wide_floor: float
var _reach: PackedVector3Array = PackedVector3Array()
var _trailing: DuelActor = null
var _trail_until: float = 0.0
var _clock: float = 0.0
## Like _clock, but it does not stop in a hit-stop.
var _real_clock: float = 0.0
## When and where the sparks of a bite fly, or -1.
var _bite_at: float = -1.0
var _bite: Vector3 = Vector3.ZERO
## When the camera began to go back to the wide shot.
var _wide_from: float = 0.0
# Critical show: built under the curtain, driven by the two duel clocks.
var _show: DuelCritShow
## While the curtain is closed: draws every effect once.
var _warm_up: DuelWarmUp = null
## When the planning of the next blow began in this frame, in microseconds.
var _planning_since: int = 0
var _planning_limit: int = PLANNING
## Whether this duel is drawn. Only then is there a warm-up, and only then may the planning take several frames: tests
## without a display do not depend on the speed of the machine.
var _watched: bool = false
var _flash: float = 0.0
## Numbers in the picture: control, place in the scene, starting time and starting size.
var _shown: Array[Dictionary] = []
var _board_view: Viewport = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = TextureRect.new()
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	_numbers = Control.new()
	_numbers.set_anchors_preset(Control.PRESET_FULL_RECT)
	_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_numbers)
	_curtain = ColorRect.new()
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.03, 0.03, 0.05, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)
	visible = false


## fighters: left then right, each {"model": String, "faction": String, "style": String, "terrain": String}, and
## "strikes": true if this one attacks or answers, "spell": what it casts, a name in DuelSpells. `distance`: fields between the two on the board. Whoever strikes from
## afar shoots, casts, or throws the weapon.
func prepare(fighters: Array[Dictionary], mood: Dictionary, speed: float, distance: int = 1) -> bool:
	skip()
	_active = false
	visible = false
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return false
	_watched = true
	return set_up(fighters, mood, speed, distance)


## prepare() without asking for a display, so that tests can play whole duels.
func set_up(fighters: Array[Dictionary], mood: Dictionary, speed: float, distance: int = 1) -> bool:
	if fighters.size() != 2:
		return false
	for f: Dictionary in fighters:
		if not DuelRig.has_model(String(f["model"])):
			return false
	if _viewport != null:
		close()
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	_fit_viewport()
	_world = Node3D.new()
	_viewport.add_child(_world)
	_stage = DuelStage.new()
	_world.add_child(_stage)
	_actors.clear()
	_held.clear()
	_spent.clear()
	_magic.clear()
	_home = HOME if distance <= 1 else APART[mini(distance, 3) - 2]
	for i: int in range(2):
		var f: Dictionary = fighters[i]
		_terrains[i] = String(f["terrain"])
		var actor: DuelActor = DuelActor.new()
		_world.add_child(actor)
		if not actor.setup(String(f["model"]), String(f["faction"]), String(f["style"]), i == 0, DuelMount.home(String(f["model"]), _home)):
			_clear_picture()
			_viewport.queue_free()
			_viewport = null
			return false
		DuelCritShow.allow_for_hem(actor) # Critical show: cape clearance.
		if distance > 1 and bool(f.get("strikes", false)) and not DuelStyles.is_far(actor.style) and not actor.take_aim():
			_clear_picture()
			_viewport.queue_free()
			_viewport = null
			return false
		if DuelBeast.OWNERS.has(f["model"]):
			DuelBeast.join(actor)
		if actor.throws:
			actor.rig.prepare_throw()
		actor.moment.connect(_on_moment)
		if actor.rig.mount != null:
			actor.rig.mount.stepped.connect(_on_hoof.bind(actor))
		_actors.append(actor)
		var arrow: DuelArrow = DuelArrow.of(String(f["model"])) if actor.rig.has_string else null
		_held.append(arrow)
		if arrow != null:
			_world.add_child(arrow)
		var magic: DuelMagic = DuelCritShow.Casting.new() if DuelStyles.is_magic(actor.style) else null
		_magic.append(magic)
		if magic != null:
			actor.spell = String(f.get("spell", DuelSpells.USUAL))
			_world.add_child(magic)
			magic.begin(actor, actor.spell)
		_stage.add_ring(SIDE_COLOR.get(String(f["faction"]), Color.WHITE))
	_fx = DuelFx.new()
	_world.add_child(_fx)
	_camera = DuelCamera.new()
	_world.add_child(_camera)
	_camera.current = true
	_show = DuelCritShow.new()
	_world.add_child(_show)
	_show.prepare(self, fighters)
	_stage.further = (Vector2(absf(_actors[0].position.x), absf(_actors[1].position.x)) - Vector2.ONE * HOME) * 1.4
	_reach = DuelTheatre.ordinary_reach(_actors[0], _actors[1])
	_exchange = null
	_mood = mood
	_furnished = false
	_mind_the_cards()
	_camera.cut_to(WIDE, _reach)
	_place_rings()
	_picture.texture = _viewport.get_texture()
	for n: Node in _numbers.get_children():
		n.queue_free()
	_shown.clear()
	_speed = speed
	_skipped = false
	_active = true
	_freeze = 0.0
	_recoil = 0.0
	_slow = 0.0
	_flash = 0.0
	_trailing = null
	_striker = null
	_struck = null
	_curtain.color.a = 1.0
	# Hidden and not only covered: while the screen fades in, everything shines through everything.
	_picture.visible = false
	modulate = Color.WHITE
	visible = true
	return true


## Builds the set. This waits until the unit cards have found their place, because the camera stands where they leave
## room, and the set keeps clear of its view.
func _furnish() -> void:
	if _furnished:
		return
	_furnished = true
	_mind_the_cards()
	_stage.build(_terrains[0], _terrains[1], _mood, hash(_terrains[0] + _terrains[1]), _sight_lines())
	_show.panel.shut()
	_show.wake.prepare(_stage)


## From every place the camera looks from, to every head: [eye, head]. Nothing tall should stand behind those.
func _sight_lines() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	_look_past_heads(out, WIDE, _reach, 0.0, 0.0)
	_wide_room = _camera._room.duplicate()
	_wide_aspect = Vector2(_viewport.size).aspect()
	_wide_floor = _camera.floor_line
	for side: float in [1.0, -1.0]:
		# In a blow one steps forward and the other is thrown back. The wide shots stand far enough back for every
		# swing, as in intro() and strike().
		var blow: Dictionary = WIDE.duplicate()
		blow["azimuth"] = DuelExchange.watched_from(side)
		_look_past_heads(out, blow, _reach, 0.0, 0.0)
		_look_past_heads(out, blow, _reach, 0.35 * side, 0.45 * side)
		# A critical blow: the wind-up, the moment before contact, and the fall with the camera close by.
		var low: Dictionary = CRITICAL.duplicate()
		low["azimuth"] = float(CRITICAL["azimuth"]) * side
		low["target"] = CRITICAL["target"] * Vector3(side, 1, 1) + _further(-side)
		_look_past_heads(out, low, _live(), 0.0, 0.0)
		low.merge({"azimuth": DuelExchange.watched_from(side, true), "distance": 3.05, "target": Vector3(0.10 * side, 0.60, 0.0)}, true)
		_look_past_heads(out, low, _reach, 0.35 * side, 0.1 * side)
		low.merge({"azimuth": -4.0 * side, "distance": 3.4, "target": Vector3(0.40 * side, 0.52, 0.0) + _further(side)}, true)
		_look_past_heads(out, low, _live(), 0.0, 0.55 * side)
		if _home > HOME:
			_look_past_heads(out, _aiming_shot(side), PackedVector3Array(), 0.0, 0.0)
			_look_past_heads(out, _arrival_shot(side), PackedVector3Array(), 0.0, 0.0)
	return out


## How much further to one side than in close combat somebody stands.
func _further(side: float) -> Vector3:
	return Vector3((_home - HOME) * side, 0.0, 0.0)


## Close to someone who aims, with room in front of the bow.
func _aiming_shot(side: float) -> Dictionary:
	return {"azimuth": DuelExchange.watched_from(side), "elevation": 5.0, "distance": 2.6, "target": Vector3((0.50 - _home) * side, 0.52, 0.0), "fov": 28.0}


## Where the arrow arrives.
func _arrival_shot(side: float) -> Dictionary:
	return {"azimuth": DuelExchange.watched_from(side) * 0.5, "elevation": 5.0, "distance": 2.9, "target": Vector3((_home - 0.25) * side, 0.52, 0.0), "fov": 28.0}


## Adds the lines from the camera of `shot` past the heads: at rest if nobody moves, else where the one who strikes has
## moved `forward` and the one who is struck `back` along the stage.
func _look_past_heads(lines: Array[PackedVector3Array], shot: Dictionary, points: PackedVector3Array, forward: float, back: float) -> void:
	var eye: Vector3 = _camera.eye_of(shot, points)
	for actor: DuelActor in _actors:
		if actor.beast != null:
			lines.append(PackedVector3Array([eye, actor.transform * actor.beast.transform * actor.beast.bone("head")]))
		var head: Vector3 = actor.bone("head") + Vector3.UP * 0.12
		var moved: float = forward if actor.facing().x * back > 0.0 else back
		if moved != 0.0 or back == 0.0:
			lines.append(PackedVector3Array([eye, head + Vector3.RIGHT * moved]))


## Outlines of the weapons and heads during one ordinary attack from each side.
static func ordinary_reach(left: DuelActor, right: DuelActor) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for pair: Array in [[left, right], [right, left]]:
		var from: DuelActor = pair[0]
		var plan: DuelExchange = DuelExchange.new(from, pair[1], "hit", false, false)
		# Riders are costly to solve and move in wide, even arcs: every other moment is enough, and the contact itself.
		var step: float = DuelExchange.SAMPLE * (2.0 if from.rig.mount != null else 1.0)
		var times: Array[float] = [plan.contact]
		for i: int in range(int(plan.attack.length / step) + 1):
			times.append(float(i) * step)
		for at: float in times:
			from.solve_clip(plan.attack, at)
			out.append_array(from.outline(["weapon", "head", "mount"]))
	return below_the_brim(out, left, right)


## The camera does not back off for the tip of a giant's sword: that may leave the picture for a moment.
static func below_the_brim(points: PackedVector3Array, left: DuelActor, right: DuelActor) -> PackedVector3Array:
	if left.beast != null or right.beast != null:
		return points
	if maxf(left.rig.size, right.rig.size) <= 1.0 or left.rig.mount != null or right.rig.mount != null:
		return points
	var brim: float = maxf(BRIM, maxf(left.crown, right.crown) + ABOVE_HEADS)
	for i: int in range(points.size()):
		if points[i].y > brim:
			points[i].y = brim
	return points


## Everything that is in the picture at this moment.
func _live() -> PackedVector3Array:
	if _exchange != null and _exchange.shot:
		if not _exchange.wide:
			return _exchange.in_view(_exchange.time())
		if _real_clock < _wide_from + WIDENING:
			return below_the_brim(_exchange.target.outline(DuelRig.OUTLINE), _actors[0], _actors[1])
	var both: PackedVector3Array = _actors[0].outline(DuelRig.OUTLINE) + _actors[1].outline(DuelRig.OUTLINE)
	# A raised tail can extend behind both feet during a critical lunge.
	if _exchange != null and _exchange.crit:
		for actor: DuelActor in _actors:
			if actor.rig.has_bone("dyn_tail0_0"):
				both.append_array(actor.outline(["hips"]))
	# A critical comes so close that a giant's raised blade would leave the picture altogether.
	return both if _exchange != null and _exchange.crit else below_the_brim(both, _actors[0], _actors[1])


## Arrows in the hands follow them, the one in the air follows its line, and the others do what became of them.
func _move_arrows(delta: float) -> void:
	for i: int in range(_held.size()):
		if _held[i] != null:
			_held[i].visible = _actors[i].has_arrow
			_held[i].transform = _actors[i].arrow_at(_actors[i]._pose)
	if _flying != null:
		var time: float = minf(_exchange.time(), _exchange.contact)
		_flying.transform = _exchange.arrow_at(time)
		if delta > 0.0:
			for i: int in range(3, -1, -1):
				var back: float = delta * float(i) / 4.0
				if time - back >= _exchange.release:
					var tail: Transform3D = _exchange.arrow_at(time - back)
					if _exchange.attacker.throws:
						tail = tail.translated_local(Vector3.UP * _exchange.long * 0.8)
					# A physical critical leaves a broader line from the nock or the turning edge.
					var width: Vector3 = Vector3.UP * (0.029 if _exchange.crit else 0.014)
					_fx.add_trail_sample(PackedVector3Array([tail.origin + width, tail.origin - width]), back - delta)
	for i: int in range(_spent.size() - 1, -1, -1):
		if _spent[i].advance(delta):
			_spent[i].queue_free()
			_spent.remove_at(i)


func _loose_arrow(actor: DuelActor) -> void:
	_flying = DuelArrow.thrown_by(actor) if actor.throws else DuelArrow.of(actor.rig.key)
	if _flying == null:
		return
	_world.add_child(_flying)
	_flying.state = DuelArrow.FLYING
	var critical: bool = _exchange != null and _exchange.crit
	_fx.start_trail(Color(1.0, 0.68, 0.22) if critical else DuelStyles.trail(actor.style), 1.45 if critical else 0.8)


## It slips out of the hand of someone who falls.
func _drop_arrow(actor: DuelActor) -> void:
	var arrow: DuelArrow = DuelArrow.of(actor.rig.key)
	if arrow == null:
		return
	_world.add_child(arrow)
	arrow.transform = actor.arrow_at(actor._pose)
	arrow.let_loose(-actor.facing() * 0.5 + Vector3(0.0, 1.5, 0.45), Vector3(0.6, 0.0, 6.0 * actor.facing().x))
	_spent.append(arrow)


## What becomes of the arrow in the moment it arrives.
func _end_flight(plan: DuelExchange) -> void:
	var arrow: DuelArrow = _flying
	_flying = null
	if arrow == null:
		return
	arrow.transform = plan.arrow_at(plan.contact)
	_spent.append(arrow)
	var way: Vector3 = arrow.transform.basis.y
	var speed: float = plan.speed()
	if plan.attacker.throws:
		# Too heavy to stay where it struck: it drops to the ground there.
		way = plan.flies_to()
		var turns: Vector3 = Vector3.UP.cross(way)
		if plan.outcome == "miss":
			arrow.let_loose(way * speed, turns * (9.0 if plan.tumbles else 0.3), 1.6)
		elif plan.crit and plan.outcome == "hit":
			arrow.break_free(way, plan.tumbles, plan.target)
		else:
			arrow.let_loose(Vector3(-way.x * 1.5, 0.2, 0.8), turns * (-5.0 if plan.tumbles else -2.5), 1.5)
		return
	if plan.outcome == "miss":
		arrow.let_loose(way * speed, Vector3.ZERO, 1.6)
	elif plan.outcome == "block" and not plan.target.rig.has_shield:
		arrow.let_loose(Vector3(-way.x * 1.6, 1.3, 0.7), Vector3(0.0, 2.0, -way.x * 17.0), 1.5)
	else:
		var parts: Array[String] = ["head", "chest", "hips"]
		if plan.outcome == "block":
			parts = ["shield"]
		var closest: String = parts[0]
		var least: float = INF
		for part: String in parts:
			var gap: float = plan.target.rig.distance_to(part, plan.target.transform.affine_inverse() * arrow.point())
			if gap < least:
				least = gap
				closest = part
		# An animal soon turns its neck back to where the arrow is.
		arrow.stick(plan.target, closest, INF if plan.lethal else (0.22 if plan.target.rig.mount != null else 0.85))


func _mind_the_cards() -> void:
	if cards != null and cards.is_visible_in_tree() and size.y > 1.0:
		_camera.floor_line = floor_under((cards.global_position.y - global_position.y) / size.y)


## Before the first picture the cards are not in their place yet. Believing that they cover half the picture would plan
## every camera much too far away.
static func floor_under(cards_begin: float) -> float:
	return minf(cards_begin, 1.0) if cards_begin > 0.6 else DuelCamera.USUAL_FLOOR


func _place_rings() -> void:
	for i: int in range(2):
		var animal: DuelMount = _actors[i].rig.mount
		if animal != null:
			_stage.move_ring(i, _actors[i].transform * animal.shadow(), animal.lift(), 1.65)
			continue
		var hips: Vector3 = _actors[i].bone("hips")
		var feet: float = minf(_actors[i].bone("foot_l").y, _actors[i].bone("foot_r").y)
		_stage.move_ring(i, hips.lerp(_actors[i].bone("chest"), 0.5), maxf(0.0, feet - 0.13))


func is_active() -> bool:
	return _active


## Takes the set down and lets the board draw again.
func close() -> void:
	skip()
	_active = false
	visible = false
	if _viewport != null:
		_show.panel.free()
		_picture.texture = null
		_clear_picture()
		_viewport.queue_free()
		_viewport = null
	_struck = null
	_actors.clear()
	_held.clear()
	_spent.clear()
	_magic.clear()
	_flying = null
	_rest_board(false)
	ticked.emit()
	_exchange = null


## The board behind the picture is not drawn while the duel covers it.
func _rest_board(resting: bool) -> void:
	if _board_view != null and is_instance_valid(_board_view):
		_board_view.disable_3d = resting
	if not resting:
		_board_view = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		_rest_board(false)
	if what == NOTIFICATION_EXIT_TREE and _active:
		# Nobody may go on waiting for a duel that is no longer on the screen.
		skip()
		_active = false
		ticked.emit()


## Leave the bodies in place, but nothing of the previous light or clock.
func _clear_effects() -> void:
	_show.reset()
	_show.panel.shut()
	_fx.clear()
	for magic: DuelMagic in _magic:
		if magic != null:
			magic.clear()
	_camera.rest()
	_freeze = 0.0
	_slow = 0.0
	_recoil = 0.0
	_flash = 0.0
	for actor: DuelActor in _actors:
		actor.rig.wing_wind = 0.0
		actor.rig.updraft = 0.0
		actor.rig.set_flash(0.0)
		actor.rig.position = Vector3.ZERO


func skip() -> void:
	_skipped = true
	if _warm_up != null:
		_warm_up.end()
		_warm_up = null
	if _active:
		_clear_effects()
		if _flying != null:
			_flying.hide()
			_flying.queue_free()
			_flying = null
		for spent: DuelArrow in _spent:
			spent.hide()
			spent.queue_free()
		_spent.clear()
		_striker = null
		_trailing = null
	_clear_picture()
	for i: int in range(_magic.size()):
		if is_instance_valid(_magic[i]):
			_magic[i].queue_free()
			_magic[i] = null


## No after-image crosses a cut, even if we leave during the contact stop.
func _clear_picture() -> void:
	_bite_at = -1.0
	for magic: DuelMagic in _magic:
		if is_instance_valid(magic):
			magic.clear()
	_flash = 0.0
	if is_instance_valid(_struck):
		_struck.rig.set_flash(0.0)
	for n: Dictionary in _shown:
		var box: Control = n["box"]
		box.hide()
		box.queue_free()
	_shown.clear()


## The picture is drawn at screen resolution, not at the size of the UI canvas.
func _fit_viewport() -> void:
	if not is_inside_tree():
		_viewport.size = Vector2i(size).max(Vector2i(320, 180))
		return
	var px: Vector2 = size * get_viewport().get_final_transform().get_scale()
	var shrink: float = minf(1.0, 1440.0 / maxf(px.y, 1.0))
	var want: Vector2i = Vector2i(px * shrink).max(Vector2i(320, 180))
	if _viewport.size != want:
		_viewport.size = want


func _process(delta: float) -> void:
	if not _active:
		return
	ticked.emit()
	if not _active or _skipped:
		return
	_fit_viewport()
	var real: float = minf(delta, 0.05) * _speed
	var dt: float = real
	_real_clock += real
	if _bite_at >= 0.0 and _real_clock >= _bite_at:
		_bite_at = -1.0
		DuelBeast.burst(_fx, _bite, _exchange.attacker.facing())
	if _freeze > 0.0:
		_freeze -= real
		dt = 0.0
	elif _slow > 0.0:
		_slow -= real
		dt = real * 0.35
	if _striker != null and dt > 0.0:
		dt = clampf(_strike_at - _striker.clip_time(), 0.0, dt)
	_clock += dt
	for a: DuelActor in _actors:
		# A wing stroke carries the whole outline. Hold its tips with the lance.
		if dt == 0.0 and a.style == DuelStyles.WYVERN and _exchange != null and _exchange.crit:
			continue
		var give: float = minf(_recoil, real * INTO_IMPACT / 0.05) if a == _struck else 0.0
		_recoil -= give
		a.advance(dt + give, maxf(dt + give, real * CLOTH_IN_FREEZE))
		a.rig.position = Vector3.ZERO
	# After both have moved: the teeth follow the one they hold.
	for a: DuelActor in _actors:
		if a.beast != null:
			a.beast.advance(dt)
	_move_arrows(dt)
	if _striker != null and _striker.clip_time() >= _strike_at - 0.0005:
		# In the very frame the blade arrives, so sparks and recoil never lag behind it.
		_striker = null
		_on_landing.call()
		if not _active or _skipped:
			return
	if _struck != null and _freeze > 0.0 and not DuelCritShow.calm and (_exchange == null or not _exchange.crit):
		# The struck figure shivers while time stands still.
		_struck.rig.position = Vector3(0.0, 0.0, sin(_freeze * 160.0) * 0.010)
	_flash = maxf(0.0, _flash - real * 16.0)
	if _struck != null:
		_struck.rig.set_flash(_flash * 0.12)
	if _trailing != null and dt > 0.0:
		if _exchange != null and _exchange.crit:
			# Join consecutive live edges. The blade has already been solved this frame.
			_fx.add_trail_sample(PackedVector3Array([_trailing.bone("weapon_base"), _trailing.bone("weapon_tip")]), -dt)
		else:
			for i: int in range(5, -1, -1):
				var back: float = dt * float(i) / 6.0
				_fx.add_trail_sample(_trailing.blade_at(back), back - dt)
		if _clock >= _trail_until:
			_trailing = null
	_fx.advance(dt if dt > 0.0 else real * 0.12, real * 0.5)
	for magic: DuelMagic in _magic:
		if magic != null:
			magic.advance(maxf(dt, real * 0.5))
	if _exchange != null:
		if _striker != null:
			_exchange.prepare()
		if _exchange.crit and _exchange.outcome == "hit":
			# The rush fits the live silhouettes. Use the prepared poses on the return,
			# without solving another half second of motion on each change of shot.
			if _exchange.wide:
				_camera.include(_exchange.recovery())
		else:
			_camera.include(_exchange.coming(_exchange.time() + LOOK_AHEAD, LOOKS))
	_show.advance(_real_clock, size) # Critical show: fit around the live portrait.
	if _freeze > 0.0 and _exchange != null and _exchange.crit:
		_camera.advance(0.0, _live()) # Critical show: hold the lens, leaving only the impulse.
	else:
		_camera.advance(real if _freeze <= 0.0 else real * 0.5, _live())
	_show.frame_hit(_real_clock, size)
	if _exchange != null and _exchange.crit and _exchange.attacker.style == DuelStyles.WYVERN:
		DuelWingClips.downwash(_exchange)
	_place_rings()
	_place_numbers()
	if _warm_up != null and _warm_up.step():
		_warm_up = null


## Goes on as soon as `done` says so, at the start of a frame. Also ends when the duel is skipped or taken down.
func _until(done: Callable) -> void:
	while _active and not _skipped and not done.call():
		await ticked


## Lets a frame go by if the planning has already taken long enough. Whoever skips does not wait for the rest of it.
func _breathe() -> void:
	if _skipped or not _active or not _watched or Time.get_ticks_usec() - _planning_since < _planning_limit:
		return
	await ticked
	_planning_since = Time.get_ticks_usec()


func _wait(seconds: float) -> void:
	var end: float = _real_clock + seconds
	await _until(func() -> bool: return _real_clock > end)


## How much of this control is let through by everything it belongs to.
func _opacity() -> float:
	var all: float = 1.0
	var node: Node = self
	while node is CanvasItem:
		all *= (node as CanvasItem).modulate.a
		node = node.get_parent()
	return all


func _sound(names: Array) -> void:
	if play_sound.is_valid() and not _skipped:
		play_sound.call(names)


func _on_hoof(at: Vector3, force: float, actor: DuelActor) -> void:
	if not _active:
		return
	var i: int = _actors.find(actor)
	_fx.dust(actor.transform * at, -actor.facing() * 0.5 * force, int(3.0 + 7.0 * force), 0.016 + 0.012 * force, DuelStage.dust_color(_terrains[i]))
	if force > 0.6:
		_sound(["move_step"])


func _on_moment(actor: DuelActor, name: StringName) -> void:
	var i: int = _actors.find(actor)
	var ground: Color = DuelStage.dust_color(_terrains[i])
	var other_ground: Color = DuelStage.dust_color(_terrains[1 - i])
	match name:
		&"wake": # Wyvern low pass.
			DuelWingClips.wake(_fx, actor, ground)
		&"buffet": # Wyvern braking stroke.
			var at: Vector3 = actor.bone("hips") * Vector3(1, 0, 1)
			_fx.dust(at, actor.facing() * 2.5, 26, 0.033, other_ground)
			_fx.dust(at, -actor.facing() * 1.5, 16, 0.027, ground)
		&"push":
			_fx.dust(actor.bone("foot_r") * Vector3(1, 0, 1), -actor.facing() * 0.9, 12, 0.026, ground)
		&"land" when _exchange != null and _exchange.crit and actor == _exchange.target:
			_fx.dust(actor.bone("foot_r") * Vector3(1, 0, 1), -actor.facing(), 30, 0.043, ground)
			_sound(["terrain_hit", "move_step"])
		&"land":
			_fx.dust(actor.bone("foot_l") * Vector3(1, 0, 1), actor.facing() * 0.5, 12, 0.026, other_ground)
			_sound(["move_step"])
		&"charge":
			if _magic[i] != null and _exchange != null:
				_magic[i].gather(_exchange)
		&"release" when _magic[i] != null:
			_magic[i].release()
			_sound(["spell_cast", "attack_magic"])
		&"release":
			_loose_arrow(actor)
			_sound(["bow_release", "attack_ranged"] if not actor.throws else ["swing_light", "attack_melee"])
		&"whirl":
			_sound(["swing_heavy", "attack_melee"])
		&"swing":
			if not _exchange.attack.moments.has(&"blunt"):
				_trailing = actor
				_trail_until = _clock + 0.24
				_fx.start_trail(Color(1.0, 0.64, 0.14) if _exchange.crit else DuelStyles.trail(actor.style), 1.15 if _exchange.crit else 1.0)
			_sound(["swing_heavy", "attack_melee"] if DuelStyles.is_heavy(actor.style) else ["swing_light", "attack_melee"])
		&"bite":
			var at: Vector3 = actor.transform * actor.rig.weapon_low_point()[0]
			if _exchange != null and _exchange.crit and _exchange.outcome == "hit":
				_show.wake.fracture(at, other_ground)
			_fx.dust(at, Vector3.ZERO, 16, 0.030, other_ground)
			_fx.chips(at, Vector3.UP, [other_ground.darkened(0.3)], 5, 0.8)
			if _exchange == null or not _exchange.crit:
				_camera.shake(0.016)
			_sound(["terrain_hit"])
		&"seat":
			_fx.dust(actor.bone("hips") * Vector3(1, 0, 1), Vector3.ZERO, 12, 0.028, ground)
		&"fall":
			actor.fallen = true
			if _exchange != null and _exchange.crit and _exchange.attacker.style == DuelStyles.WYVERN:
				_fx.dust(actor.bone("chest") * Vector3(1, 0, 1) + Vector3(0, 0, 0.12), -actor.facing() * 2.7, 54, 0.076, ground.darkened(0.26))
			_fx.dust(actor.bone("chest") * Vector3(1, 0, 1), Vector3.ZERO, 26, 0.036, ground)
			if _exchange == null or not _exchange.crit:
				_camera.shake(0.018)
			_sound(["unit_fall", "terrain_hit"])


# ---------------------------------------------------------------------------
# What the combat screen calls
# ---------------------------------------------------------------------------

## Curtain up: from black to the wide shot while both fighters breathe in guard.
func intro() -> void:
	_curtain.color.a = 1.0
	# The first pictures of a new scene may still show models in their resting pose and cards out of place, and
	# the screen this belongs to may still be fading in: nothing is shown before both are over.
	var warm: Array[int] = [0]
	await _until(func() -> bool:
		warm[0] += 1
		if warm[0] == 3:
			_furnish()
			if _watched:
				_warm_up = DuelWarmUp.new(self)
		return warm[0] > 5 and _warm_up == null and _opacity() > 0.99 or warm[0] > 30
	)
	_furnish()
	_picture.visible = true
	if _active and is_inside_tree():
		_board_view = get_viewport()
		_rest_board(true)
	_mind_the_cards()
	_clear_picture()
	_camera.cut_to({"azimuth": -8.0, "distance": 4.9, "elevation": 10.0}, _reach)
	_camera.glide_to(WIDE, _reach, 7.0)
	var start: float = _real_clock
	await _until(func() -> bool:
		_curtain.color.a = 1.0 - clampf((_real_clock - start) / 0.22, 0.0, 1.0)
		return _curtain.color.a <= 0.0
	)
	_curtain.color.a = 0.0
	await _wait(0.06)


## One blow. `outcome`: "hit", "block" or "miss". on_contact runs at the moment the blade lands.
func strike(left_attacks: bool, outcome: String, crit: bool, lethal: bool, damage: int, on_contact: Callable) -> void:
	if outcome == "miss" and DuelStyles.is_magic(_actors[0 if left_attacks else 1].style):
		# A spell that goes past needs the wide shot of an ordinary one.
		crit = false
	var attacker: DuelActor = _actors[0 if left_attacks else 1]
	var target: DuelActor = _actors[1 if left_attacks else 0]
	var side: float = 1.0 if left_attacks else -1.0
	if crit and attacker.beast != null:
		await _until(func() -> bool: return attacker.is_idle() and not attacker.beast.motion)
	# Someone who is still stepping back finishes that first.
	await _until(func() -> bool: return attacker.is_idle() or attacker.clip_time() > 0.30 and attacker.nearly_home() and not attacker.shoots() and not _is_attacking(attacker))
	if crit:
		# The camera cuts to this one, so the other has to be back from a blow of his own as well.
		await _until(func() -> bool: return not _is_attacking(target) or target.nearly_home())
	if _skipped or not _active:
		on_contact.call()
		return
	_furnish()
	_mind_the_cards()
	# Every second ordinary blow looks different, by number and not by chance, so that a replay stays the same.
	attacker.other_way = not crit and attacker.blows % 2 == 1 and target.rig.mount == null
	attacker.blows += 0 if crit else 1
	if crit or (_exchange != null and _exchange.crit):
		_clear_effects()
	var plan: DuelExchange = DuelExchange.new(attacker, target, outcome, crit, lethal, true)
	_planning_since = Time.get_ticks_usec()
	await plan.plan_gradually(_breathe)
	if _skipped or not _active:
		on_contact.call()
		return
	# Clear fallen throws on the change of angle, at full size.
	for spent: DuelArrow in _spent.duplicate():
		if spent.dropped:
			spent.visible = false
			_spent.erase(spent)
			spent.queue_free()
	_exchange = plan
	_show.begin(plan) # Critical show: no extra wait.
	plan.expect(_after_the_blow(plan))
	DuelBeast.begin(plan)
	attacker.play(plan.attack)
	var landed: Array[bool] = [false]
	_striker = attacker
	_strike_at = plan.contact
	_on_landing = func() -> void:
		landed[0] = true
		on_contact.call()
		if _active and not _skipped:
			_land_blow(plan, damage)
		_on_landing = Callable()
	if crit or plan.shot:
		# Whatever still hangs in the air belongs to the picture before the cut or the swing of the camera.
		_clear_picture()
	if crit:
		var low: Dictionary = CRITICAL.duplicate()
		low["azimuth"] = float(CRITICAL["azimuth"]) * side
		low["target"] = CRITICAL["target"] * Vector3(side, 1, 1) + _further(-side)
		if attacker.beast != null:
			# The muzzle stays in profile through the leap.
			low["azimuth"] = -9.0 * side
		_stage.cut_to(-int(side))
		_camera.cut_to(low, _live())
		var angle: float = DuelExchange.watched_from(side, true)
		# A sword coming up from the ground can hide the rider's boot before the blow.
		if attacker.rig.key == "ice_king" and outcome == "hit":
			angle = -6.0 * side
		if target.style == DuelStyles.WYVERN and attacker.style == DuelStyles.SWORD:
			angle += 3.0 * side
		if attacker.beast != null:
			# From the side, or the jaws cross the raised shield in the picture long before they close.
			angle = 3.0 * side
		_camera.glide_to({"azimuth": angle, "distance": 3.05 if not plan.shot else 2.5, "target": Vector3(0.10 * side, 0.60, 0.0) if not plan.shot else Vector3((0.40 - _home) * side, 0.50, 0.0)}, _live(), 8.0 if not plan.shot else 2.5)
		_sound(["magic_charge", "swing_heavy"])
	elif plan.shot:
		_camera.glide_to(_aiming_shot(side), _live(), 8.0)
	else:
		_camera.glide_to({"azimuth": DuelExchange.watched_from(side), "elevation": 6.0, "distance": 3.5, "target": Vector3(0.05 * side, 0.49, 0.0)}, _reach, 8.0)
	if plan.shot:
		_follow_arrow(plan, side)
	await _until(func() -> bool: return attacker.clip_time() >= plan.brace_at)
	if not _skipped:
		target.play(plan.brace)
		if crit and target.beast != null and outcome == "miss":
			target.beast.play(DuelBeastClips.dodge())
		if outcome == "block" and _magic[_actors.find(target)] != null:
			_magic[_actors.find(target)].defend(plan)
		target.advance(attacker.clip_time() - plan.brace_at)
		if outcome == "miss":
			_sound(["dodge_whoosh", "miss"])
	await _until(func() -> bool: return landed[0])
	if not landed[0]:
		_striker = null
		_on_landing = Callable()
		on_contact.call()
	if _skipped:
		return
	await _until(func() -> bool: return plan.time() >= plan.contact + _return_time(plan))
	if _skipped or not _active:
		return
	_wide_shot(_return_speed(plan))
	var free: float = plan.contact + plan.rebound.time_of(&"free") if plan.rebound != null else plan.attack.time_of(&"free")
	await _until(func() -> bool: return plan.time() >= free)


## The camera swings over with the arrow and is there when it arrives.
func _follow_arrow(plan: DuelExchange, side: float) -> void:
	var follow: float = plan.release + (2.0 / 60.0 if plan.crit and plan.attacker.spell == DuelSpells.GALE else 0.0)
	await _until(func() -> bool: return plan.time() >= follow)
	if _skipped or _exchange != plan or plan.wide:
		return
	plan.look_from(plan.first_look())
	# Critical show: finish the follow on the far side of a ranged lane.
	if plan.crit and _home > HOME and plan.spell.is_empty() and not plan.attacker.throws:
		var arrival: Dictionary = _arrival_shot(side)
		arrival["azimuth"] = -14.0 * side
		arrival["target"] = Vector3((_home + 0.12) * side, 0.56, 0.0)
		_camera.glide_to(arrival, PackedVector3Array(), 31.0)
	else:
		_camera.glide_to(_arrival_shot(side), PackedVector3Array(), 15.0)


## Caster recoil: use the same return for the live shot and the number forecast.
static func _return_time(plan: DuelExchange) -> float:
	if plan.crit and not plan.spell.is_empty():
		return 0.012
	if DuelArrow.held_finish(plan):
		return 0.15
	return WIDE_AFTER_CRITICAL if plan.crit else WIDE_AFTER


static func _return_speed(plan: DuelExchange) -> float:
	if DuelArrow.held_finish(plan):
		return 10.0
	return 17.0 if plan.crit and not plan.spell.is_empty() else WIDE_TIGHTNESS


## Back to the shot that shows everything, with room for what is still to come of the running blow.
func _wide_shot(tightness: float) -> void:
	_glide_wide(_live(), tightness)
	if _exchange != null:
		_exchange.wide = true
		_wide_from = _real_clock
		_exchange.look_from(_exchange.time())


func _glide_wide(points: PackedVector3Array, tightness: float) -> void:
	# The same wide shot was fitted when the set was built. Reuse its four
	# extremes unless the window or the cards have moved since then.
	if _wide_floor == _camera.floor_line and is_equal_approx(_wide_aspect, Vector2(_viewport.size).aspect()):
		_camera.glide_to(WIDE, PackedVector3Array(), tightness)
		_camera._room = _wide_room.duplicate()
		_camera.include(points)
	else:
		_camera.glide_to(WIDE, _reach + points, tightness)


func _is_attacking(actor: DuelActor) -> bool:
	return actor._clip != null and actor._clip.moments.has(&"contact")


func _land_blow(plan: DuelExchange, damage: int) -> void:
	var attacker: DuelActor = plan.attacker
	var target: DuelActor = plan.target
	var forward: Vector3 = attacker.facing()
	var side: float = signf(forward.x)
	# On the target's surface, where the blade is.
	var blade: Vector3 = attacker.bone("weapon_tip").lerp(attacker.bone("weapon_base"), 0.3)
	if plan.shot:
		blade = plan.arrow_at(plan.contact) * Vector3(0.0, plan.long, 0.0) if plan.spell.is_empty() else plan.struck
		_end_flight(plan)
	var magic: DuelMagic = _magic[_actors.find(attacker)] if plan.shot else null
	var spot: Vector3 = Vector3(target.bone("chest").x - forward.x * target.rig.body_radius * 0.8, blade.y, maxf(blade.z, 0.0) + 0.06)
	# In front of the figures, where it can be seen.
	if plan.crit and attacker.beast != null:
		spot = attacker.transform * attacker.beast.transform * attacker.beast.bone("bite")
	DuelBeast.react(plan)
	spot += (_camera.position - spot).normalized() * 0.12
	if magic != null:
		# Critical show: the last step of a bolt can be almost a frame long.
		if plan.outcome == "hit":
			magic._at = plan.struck
			spot = plan.struck
			if plan.crit and attacker.spell == DuelSpells.DARK:
				spot += forward * 0.035
			elif plan.crit and attacker.spell == DuelSpells.FIRE:
				spot += Vector3(0.0, 0.07, 0.06)
		magic.land(plan, spot)
	if plan.outcome == "miss":
		_number(target, "Miss", Color(0.86, 0.90, 0.96), 44)
		return
	_struck = target
	if plan.outcome == "block":
		var face: Vector3 = target.guard_mark().lerp(blade, 0.5)
		_fx.cut_trail()
		_trailing = null
		if plan.rebound != null:
			attacker.play(plan.rebound)
		_exchange.look_from(plan.contact)
		_freeze = _pause(plan).x
		face += (_camera.position - face).normalized() * 0.16
		if magic == null:
			_fx.sparks(face, (-forward + Vector3.UP * 0.6), 20, 1.0)
			_fx.flash_light(face - forward * 0.15, Color(1.0, 0.85, 0.6), 0.6, 1.0, 0.10)
		if not plan.crit:
			_camera.shake(0.010)
		_number(target, "0" if damage <= 0 else str(damage), Color(0.80, 0.86, 0.94), 50)
		_sound(["guard_block", "armor_clang"])
		return
	_flash = 0.0 if plan.crit or DuelCritShow.calm else 1.0
	if plan.lethal and target.has_arrow:
		_drop_arrow(target)
	target.play(plan.reaction)
	# The held picture shows the impact.
	if not plan.crit and not plan.lethal and target.style in [DuelStyles.PIKE, DuelStyles.DRAGOON]:
		# Let the shoulders give during the first three pictures of the pause.
		_recoil = INTO_IMPACT
		target.advance(0.0)
	else:
		target.advance(INTO_IMPACT)
	_move_arrows(0.0)
	# Critical show: follow the point into the first recoil pose.
	if plan.crit and plan.shot and magic == null and not attacker.throws and not _spent.is_empty():
		spot = _spent.back().point()
	var cloth: Array[Color] = []
	for m: StandardMaterial3D in target.rig.materials:
		cloth.append(m.albedo_color)
	if plan.crit:
		_freeze = _pause(plan).x
		_slow = _pause(plan).y
		if plan.attack.moments.has(&"blunt"):
			spot = attacker.bone("weapon_tip")
		elif plan.tumbles:
			spot = plan.struck
		if attacker.style == DuelStyles.RIDER_SWORD:
			_trailing = null
			_fx.cut_trail()
		if attacker.beast != null:
			# The jaws are seen to hold before the burst, which is thrown out beyond the struck arm.
			_bite = spot + forward * target.rig.body_radius * 0.94
			_bite_at = _real_clock + DuelBeast.CLAMP_HOLD
		_show.hit(_real_clock, spot, _fx, cloth) # Critical show: a single contact.
		_camera.settle(_live()) # Critical show: no second pan after the freeze.
		_exchange.look_from(plan.contact)
		_number(target, str(damage), Color(1.0, 0.84, 0.30), 184, "CRITICAL")
		_sound(["crit_impact", "crit"] if magic == null else ["spell_impact", "crit_impact"])
	else:
		_freeze = _pause(plan).x
		_slow = _pause(plan).y
		if magic == null:
			_fx.sparks(spot, forward + Vector3.UP * 0.25, 16, 1.0)
			_fx.flash_light(spot + Vector3(0.0, 0.12, 0.42) - forward * 0.1, Color(1.0, 0.88, 0.70), 0.22, 1.0, 0.10)
		_fx.chips(spot, forward, cloth, 6, 0.9)
		_camera.shake(maxf(0.022 if DuelStyles.is_heavy(attacker.style) or plan.lethal else 0.014, float(plan.spell.get("shake", 0.0))))
		_camera.glide_to({"distance": 2.85 if plan.lethal else 3.25, "target": Vector3(0.16 * side, 0.49, 0.0) + _further(side) * 1.3}, _live(), 8.0)
		_exchange.look_from(plan.contact)
		_number(target, str(damage), Color(1.0, 0.97, 0.92), 60)
		_sound(["hit"] if magic == null else ["spell_impact", "hit"])


## How long time stands still when a blow lands, and how long it is slow after that.
static func _pause(plan: DuelExchange) -> Vector2:
	if plan.outcome == "miss":
		return Vector2.ZERO
	if plan.outcome == "block":
		return Vector2(0.07, 0.0)
	if plan.crit:
		if plan.attack.impact == &"pierce":
			return Vector2(0.152, 0.075)
		if plan.attack.moments.has(&"blunt"):
			return Vector2(0.16, 0.09)
		if plan.attack.impact == &"chop" and plan.attacker.style == DuelStyles.SWORD:
			return Vector2(0.18, 0.21)
		if plan.attack.moments.has(&"halt"):
			return Vector2(0.135 if plan.lethal else 0.12, 0.16)
		return Vector2(0.18, 0.16) if plan.lethal else Vector2(0.165, 0.10)
	return Vector2(0.17, 0.10) if plan.lethal else Vector2(0.085, 0.0)


## The moments _clear_spot() looks at.
func _after_the_blow(plan: DuelExchange) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	if plan.crit and plan.outcome == "hit":
		for step: int in range(24):
			out.append(plan.contact + step * DuelExchange.SAMPLE)
		return out
	var clock: Array[float] = [0.0, 0.0, 0.0]
	clock[1] = _pause(plan).x
	clock[2] = _pause(plan).y
	var age: float = 0.0
	while age < NUMBER_LIFE:
		out.append(plan.contact + clock[0] + _lead(plan))
		for _frame: int in range(2):
			_tick(clock, FRAME)
			age += FRAME
	var i: int = 0
	while i * DuelExchange.SAMPLE <= clock[0] + LOOK_AHEAD and plan.contact + i * DuelExchange.SAMPLE <= plan.length():
		out.append(plan.contact + i * DuelExchange.SAMPLE)
		i += 1
	return out


## Whoever is struck stays that far ahead.
static func _lead(plan: DuelExchange) -> float:
	return INTO_IMPACT if plan.outcome == "hit" else 0.0


## The same clock as in _process(): [time since the blow, what is left of the pause, and of the slow time].
static func _tick(clock: Array[float], real: float) -> void:
	if clock[1] > 0.0:
		clock[1] -= real
	elif clock[2] > 0.0:
		clock[2] -= real
		clock[0] += real * 0.35
	else:
		clock[0] += real


## Waits for the body to come to rest, then gives the winner a moment.
func finish(loser_is_left: bool) -> void:
	var loser: DuelActor = _actors[0 if loser_is_left else 1]
	var winner: DuelActor = _actors[1 if loser_is_left else 0]
	var side: float = -1.0 if loser_is_left else 1.0
	await _until(func() -> bool: return loser.fallen or loser.is_idle())
	if _exchange != null and _exchange.attacker == winner and _exchange.attack.moments.has(&"salute"):
		await _wait(0.18)
		return
	await _until(func() -> bool: return winner.is_idle())
	if _skipped:
		return
	var pose: DuelClip = DuelClips.victory(winner.style) if not DuelStyles.is_magic(winner.style) else DuelMagicClips.victory(winner.style, side, winner.rig.key)
	if winner._clip != null and winner._clip.keep_ground:
		pose.key(0.0, {&"foot_l": &"stay", &"foot_r": &"stay", &"foot_l_rot": &"stay", &"foot_r_rot": &"stay"})
		for k: Array in pose.tracks[&"hips"]:
			k[1] = (k[1] as Vector3) + Vector3.BACK * winner._clip.approach
	var room: PackedVector3Array = _live()
	for i: int in range(1, 13):
		winner.solve_clip(pose, float(i) * 0.04)
		room.append_array(winner.outline(DuelRig.OUTLINE))
	# Clear the spent throw before the separate victory clip equips its prop.
	for arrow: DuelArrow in _spent:
		if arrow.dropped:
			arrow.visible = false
	winner.play(pose)
	_exchange = null
	# With an animal beside them the picture looks across, so that the fallen face stays visible.
	_camera.glide_to({"azimuth": (24.0 if loser.beast != null else -12.0) * side, "elevation": 12.0 if loser.beast != null else 6.0, "distance": 3.7, "target": Vector3(0.18 * side, 0.56, 0.0)}, room, 5.0)
	await _wait(DuelBeast.ending(winner, loser))


## Someone fell: waits until the body lies still. Also lets a fighter fall who was not felled by a blow.
func collapse(is_left: bool) -> void:
	var actor: DuelActor = _actors[0 if is_left else 1]
	if not actor.dying:
		actor.play(DuelClips.death(false, actor.style))
	if actor.beast != null:
		actor.beast.mourn(actor)
	await _until(func() -> bool: return actor.fallen)
	await _wait(0.06)


## Fades back to the board, together with `along` (the unit cards).
func outro(along: CanvasItem) -> void:
	_rest_board(false)
	var start: float = _real_clock
	await _until(func() -> bool:
		modulate.a = 1.0 - clampf((_real_clock - start) / 0.18, 0.0, 1.0)
		along.modulate.a = modulate.a
		return modulate.a <= 0.0
	)


func rest(seconds: float) -> void:
	await _wait(seconds)


# ---------------------------------------------------------------------------
# Numbers. They hang in the scene, so that they stay beside their fighter while the camera moves.
# ---------------------------------------------------------------------------

const NUMBER_RISE: float = 0.13
const NUMBER_HOLD: float = 0.47
const NUMBER_LIFE: float = 0.69
## Share of the picture that stays free between a number and the edge.
const NUMBER_BORDER: float = 0.035
## Room between a number and weapons or heads, as a share of the height of the picture, if there is any to be had.
const NUMBER_ROOM: float = 0.035
## The corner of the picture with the key for skipping, from here to the right and up. Numbers hang below it.
const SKIP_CORNER: Vector2 = Vector2(0.89, 0.075)


## Both lines share one pocket of air. The number lands just after the word.
const STAMP_FACE: Font = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const SECOND_BEAT: float = 0.105


func _stamp_line(box: Control, text: String, pixels: int, color: Color, y: float) -> void:
	var line: Label = Label.new()
	line.text = text
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("font", STAMP_FACE)
	line.add_theme_font_size_override("font_size", pixels)
	line.add_theme_color_override("font_color", color)
	line.add_theme_color_override("font_outline_color", Color("210f1a"))
	line.add_theme_color_override("font_shadow_color", Color("a13719"))
	line.add_theme_constant_override("shadow_offset_y", 5)
	line.add_theme_constant_override("shadow_outline_size", 12)
	line.add_theme_constant_override("outline_size", 14)
	box.add_child(line)
	line.size = line.get_combined_minimum_size()
	line.pivot_offset = line.size * 0.5
	line.position = Vector2(box.size.x * 0.5, y) - line.pivot_offset


func _number(target: DuelActor, text: String, color: Color, font_size: int, caption: String = "") -> void:
	if caption != "":
		var stamp: Control = Control.new()
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_numbers.add_child(stamp)
		stamp.size = Vector2(332.0, 248.0)
		stamp.pivot_offset = stamp.size * 0.5
		stamp.rotation = -0.105
		_stamp_line(stamp, caption, 90, color, 51.0)
		_stamp_line(stamp, text, font_size, Color("fff2ac"), 151.0)
		for child: Node in stamp.get_children():
			var line: Label = child as Label
			if line.size.x > 310.0:
				line.scale.x = 310.0 / line.size.x
		_shown.append({"box": stamp, "follow": target, "since": _real_clock})
		return
	var box: Label = Label.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_numbers.add_child(box)
	box.text = text
	box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_theme_font_size_override("font_size", TacticalUiTheme.text_size(int(float(font_size) * size.y / 720.0)))
	box.add_theme_color_override("font_color", color)
	box.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.05, 0.95))
	box.add_theme_constant_override("outline_size", 12)
	box.size = box.get_combined_minimum_size()
	box.pivot_offset = box.size * 0.5
	_shown.append({"box": box, "at": _clear_spot(target, box.size, 1.4), "since": _real_clock})
	_place_numbers()


## A place near the target's head where no weapon and no head passes while the number can be read. If there is none, the
## one where least of it is covered: the still picture of the impact counts most, the moment of fading least.
func _clear_spot(target: DuelActor, box: Vector2, starts: float) -> Vector3:
	# What the coming moments will look like: weapons and heads in the picture, the camera, and the size of the number.
	var shapes: Array[Array] = []
	var bounds: Array[Array] = []
	var views: Array[Dictionary] = []
	var scales: PackedFloat32Array = PackedFloat32Array()
	var weight: PackedFloat32Array = PackedFloat32Array()
	var before: Dictionary = _camera.remember()
	var looked: float = _exchange.looked_to()
	var was_wide: bool = _exchange.wide
	var gliding: bool = false
	var clock: Array[float] = [0.0, _pause(_exchange).x, _pause(_exchange).y]
	var age: float = 0.0
	while age < NUMBER_LIFE:
		var there: Array = _exchange.foresee(_exchange.contact + clock[0] + _lead(_exchange))
		var view: Dictionary = _camera.view()
		var seen: Array[PackedVector2Array] = []
		var around: Array[Rect2] = []
		for k: int in range(2, 6):
			var flat: PackedVector2Array = _camera.all_from(view, there[k], size)
			var room: Rect2 = Rect2(flat[0], Vector2.ZERO) if not flat.is_empty() else Rect2()
			for q: Vector2 in flat:
				room = room.expand(q)
			seen.append(Geometry2D.convex_hull(flat))
			around.append(room)
		shapes.append(seen)
		bounds.append(around)
		views.append(view)
		scales.append(_number_scale(age, starts))
		weight.append(2.0 if age < NUMBER_HOLD else 1.0)
		for _frame: int in range(2):
			_camera.include(_exchange.coming(_exchange.contact + clock[0] + LOOK_AHEAD))
			_camera.advance(FRAME if clock[1] <= 0.0 else FRAME * 0.5)
			_tick(clock, FRAME)
			age += FRAME
		if not gliding and clock[0] >= _return_time(_exchange):
			gliding = true
			_glide_wide((there[0] as PackedVector3Array) + (there[1] as PackedVector3Array), _return_speed(_exchange))
			_exchange.wide = true
			_exchange.look_from(_exchange.contact + clock[0])
	_camera.recall(before)
	_exchange.wide = was_wide
	_exchange.look_from(looked)
	_exchange.stand_again()
	# Above the head and a little behind it is best; further back, then further up, if something is there, then in front.
	var head: Vector3 = target.bone("head")
	var spots: PackedVector3Array = PackedVector3Array()
	if target.beast != null:
		# Rather over the struck shoulder than over the animal.
		for rise: float in [0.46, 0.62, 0.78]:
			spots.append(head + Vector3.UP * rise + target.facing() * target.rig.body_radius)
	for up: float in [0.46, 0.60, 0.76, 0.30, 0.95]:
		for back: float in [0.12, 0.24, 0.0, 0.36, 0.50, -0.14, 0.64, -0.30, 0.80, -0.46, 1.0, 1.2, 1.4]:
			spots.append(head + Vector3.UP * up - target.facing() * back)
	var on_picture: Array[PackedVector2Array] = []
	for view: Dictionary in views:
		on_picture.append(_camera.all_from(view, spots, Vector2.ONE))
	var best: Vector3 = Vector3.INF
	var least: float = INF
	for n: int in range(spots.size()):
		var covered: float = 0.0
		for i: int in range(shapes.size()):
			var spot: Rect2 = ink(_number_rect(on_picture[i][n], box * scales[i]), size.y)
			# With some room around it, and then as it is.
			var wide: Rect2 = spot.grow(size.y * NUMBER_ROOM)
			for k: int in range(4):
				if not wide.intersects(bounds[i][k]) or Geometry2D.intersect_polygons(_corners(wide), shapes[i][k]).is_empty():
					continue
				covered += weight[i] * (0.08 if Geometry2D.intersect_polygons(_corners(spot.grow(size.y * 0.006)), shapes[i][k]).is_empty() else 1.0)
			if covered >= least:
				break
		if covered == 0.0:
			return spots[n]
		if covered < least:
			least = covered
			best = spots[n]
	return best


static func _corners(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])


## It jumps out large and settles.
static func _number_scale(age: float, starts: float) -> float:
	var u: float = clampf(age / NUMBER_RISE, 0.0, 1.0) - 1.0
	return lerpf(starts, 1.0, 1.0 + 2.7 * u * u * u + 1.7 * u * u)


## What is really drawn of a number: a line of text has empty room above and below its figures. `high`: of the picture.
static func ink(box: Rect2, high: float) -> Rect2:
	return box.grow_individual(0.0, -0.016 * high, 0.0, -0.016 * high)


## Where a number of this size (as drawn) hangs. `at`: its spot in the picture (0..1). It never comes closer to the edge than NUMBER_BORDER
## and never under the key for skipping.
func _number_rect(at: Vector2, box: Vector2, rise: float = 0.0) -> Rect2:
	var home: Vector2 = at * size - box * 0.5 + Vector2.UP * rise
	var border: Vector2 = size * NUMBER_BORDER
	home = home.clamp(border, (size - box - border).max(border))
	# It gives way smoothly while it drifts towards the corner.
	var under: float = clampf((home.x + box.x - (SKIP_CORNER.x - 0.05) * size.x) / (0.05 * size.x), 0.0, 1.0)
	home.y = maxf(home.y, SKIP_CORNER.y * size.y * under)
	return Rect2(home, box)


func _place_numbers() -> void:
	for i: int in range(_shown.size() - 1, -1, -1):
		var n: Dictionary = _shown[i]
		var box: Control = n["box"]
		var age: float = _real_clock - float(n["since"])
		if age >= NUMBER_LIFE:
			box.queue_free()
			_shown.remove_at(i)
			continue
		var gone: float = clampf((age - NUMBER_HOLD) / (NUMBER_LIFE - NUMBER_HOLD), 0.0, 1.0)
		box.modulate.a = 1.0 - gone
		if n.has("follow"):
			_place_stamp(box, n["follow"], age)
			continue
		box.scale = Vector2.ONE * _number_scale(age, 1.4)
		var drawn: Rect2 = _number_rect(_camera.picture_position(n["at"]), box.size * box.scale, 26.0 * gone * gone)
		box.position = drawn.get_center() - box.pivot_offset


func _place_stamp(box: Control, victim: DuelActor, age: float) -> void:
	var numeral: Control = box.get_child(1) as Control
	numeral.visible = age >= SECOND_BEAT
	var beat: float = age - SECOND_BEAT if numeral.visible else age
	var unit: float = minf(size.y / 720.0, size.x / 1152.0)
	var kick: float = 0.0 if DuelCritShow.calm else 1.0 - smoothstep(0.0, 0.095, beat)
	var shift: Vector2 = Vector2(6.0, -4.0) * kick * cos(beat * 92.0)
	box.scale = Vector2.ONE * unit * (1.0 + kick * (0.14 if numeral.visible else 0.19))
	# Fit the rotated corners too, including the little sideways jolt on each beat.
	var bounds: Vector2 = (box.size + Vector2(box.size.y, box.size.x) * 0.11 + Vector2(12, 8)) * box.scale
	var at: Vector2 = _show.stamp(victim, bounds, size)
	box.scale *= _show.stamp_scale
	box.position = at * size + shift * box.scale - box.pivot_offset
