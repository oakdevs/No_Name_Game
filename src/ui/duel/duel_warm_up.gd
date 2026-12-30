class_name DuelWarmUp
extends RefCounted
## Draws everything a duel can show once, while the curtain is still closed.
##
## The graphics driver builds a program the first time something is drawn, and another one the first time a lamp
## reaches it. In the middle of a blow that stops the picture for up to a second and a half. Nearly all effects are in
## the scene from the beginning, only empty or hidden, so it is enough to show them all for one picture with every lamp
## on and for one with the lamps off. Afterwards everything is as it was.

## Far enough for a lamp to reach the whole set.
const EVERYWHERE: float = 12.0
const LIT: int = 1
const DARK: int = 2

var _theatre: DuelTheatre
var _hidden: Array[Node3D] = []
var _empty: Array[MultiMesh] = []
## Lamps that are off, and how far each of them reaches.
var _lamps: Array[OmniLight3D] = []
var _reach: PackedFloat32Array = PackedFloat32Array()
var _aside: Control = null
var _step: int = 0


func _init(theatre: DuelTheatre) -> void:
	_theatre = theatre
	for root: Node in [theatre._world, theatre._show.panel.view]:
		for node: Node in root.find_children("*", "Node3D", true, false):
			var lamp: OmniLight3D = node as OmniLight3D
			if lamp != null:
				if not lamp.visible:
					_lamps.append(lamp)
					_reach.append(lamp.omni_range)
				continue
			if not (node as Node3D).visible:
				_hidden.append(node)
			var many: MultiMeshInstance3D = node as MultiMeshInstance3D
			if many != null and many.multimesh != null and many.multimesh.visible_instance_count == 0 and many.multimesh.instance_count > 0:
				_empty.append(many.multimesh)
	_put_aside()


## The print over the held picture and the big letters are flat. The one is drawn on two pixels, the others outside.
func _put_aside() -> void:
	_aside = Control.new()
	_aside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: ColorRect = ColorRect.new()
	ink.size = Vector2(2.0, 2.0)
	ink.color = Color.BLACK
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.material = _theatre._show._print
	_aside.add_child(ink)
	var stamp: Control = Control.new()
	stamp.position = Vector2(-4000.0, -4000.0)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aside.add_child(stamp)
	_theatre._stamp_line(stamp, "CRITICAL", 90, Color.WHITE, 51.0)
	_theatre._stamp_line(stamp, "0123456789", 184, Color.WHITE, 151.0)
	_theatre.add_child(_aside)
	_theatre.move_child(_aside, 0)


## Call this at the end of each frame, after the effects have set out what they show themselves. Returns whether it is over.
func step() -> bool:
	_step += 1
	if _step > DARK:
		end()
		return true
	for node: Node3D in _hidden:
		node.visible = true
	for many: MultiMesh in _empty:
		many.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.0, 0.5, 0.0)))
		many.visible_instance_count = 1
	for i: int in range(_lamps.size()):
		_lamps[i].visible = _step == LIT
		_lamps[i].omni_range = EVERYWHERE
	_theatre._fx.show_trail_once()
	for actor: DuelActor in _theatre._actors:
		actor.rig.set_flash(0.02)
	_theatre._show.panel.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return false


## Also when the duel is skipped or closed before it is over.
func end() -> void:
	for node: Node3D in _hidden:
		if is_instance_valid(node):
			node.visible = false
	for many: MultiMesh in _empty:
		many.visible_instance_count = 0
	for i: int in range(_lamps.size()):
		if is_instance_valid(_lamps[i]):
			_lamps[i].visible = false
			_lamps[i].omni_range = _reach[i]
	_hidden.clear()
	_empty.clear()
	_lamps.clear()
	_theatre._fx.hide_trail()
	for actor: DuelActor in _theatre._actors:
		actor.rig.set_flash(0.0)
	_theatre._show.panel.shut()
	if is_instance_valid(_aside):
		_aside.queue_free()
	_aside = null
