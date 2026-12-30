class_name DuelArrow
extends Node3D
## An arrow of the duel: in the hand, in the air, stuck in whatever it hits, or tumbling to the ground.
## Its origin is at the nock and +Y goes to the point.

enum { IN_HAND, FLYING, STUCK, LOOSE }

const GRAVITY: float = 6.5
## Where it is no longer in anybody's picture.
const FAR_AWAY: float = 5.0
const VANISH: float = 0.16

var state: int = IN_HAND
## From the nock to the point.
var long: float = DuelExchange.ARROW

## What it is stuck in: a fighter, the part of the body, and how it lies in that part.
var _in: DuelActor = null
var _part: String = ""
var _in_part: Transform3D = Transform3D.IDENTITY
var _speed: Vector3 = Vector3.ZERO
var _spin: Vector3 = Vector3.ZERO
var _left: float = INF
## How it is going to lie on the ground, and how much of its length is left while it vanishes.
var _lies: Quaternion = Quaternion.IDENTITY
var _shown: float = 1.0


## The arrow of this fighter, or any other one if the model has none of its own.
static func of(key: String) -> DuelArrow:
	var path: String = "%sarrow_%s.glb" % [DuelRig.MODEL_DIR, key]
	if not ResourceLoader.exists(path):
		path = DuelRig.MODEL_DIR + "arrow_lyra.glb"
	if not ResourceLoader.exists(path):
		return null
	var arrow: DuelArrow = DuelArrow.new()
	arrow.add_child((load(path) as PackedScene).instantiate())
	var reach: float = 0.0
	for n: Node in arrow.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = n as MeshInstance3D
		mesh.layers = 1 | DuelStage.FIGURE_LAYER
		reach = maxf(reach, (mesh.transform * mesh.get_aabb()).end.y)
	if reach > 0.0:
		arrow.long = reach
	return arrow


## The weapon of this fighter, for one who throws it.
static func thrown_by(actor: DuelActor) -> DuelArrow:
	var arrow: DuelArrow = DuelArrow.new()
	arrow.add_child(actor.rig.weapon_model())
	arrow.long = actor.arrow_long
	return arrow


func point() -> Vector3:
	return transform * Vector3(0.0, long, 0.0)


## Stays in `part` of `who` and moves with it, for `seconds` or for good.
func stick(who: DuelActor, part: String, seconds: float = INF) -> void:
	state = STUCK
	_in = who
	_part = part
	_in_part = _bone().affine_inverse() * transform
	_left = seconds


## Turned aside, dropped or flown past: from here on it falls.
func let_loose(speed: Vector3, spin: Vector3, seconds: float = INF) -> void:
	state = LOOSE
	_speed = speed
	_spin = spin
	_left = seconds


func _bone() -> Transform3D:
	return _in.transform * _in.rig.transform * _in.rig.bone_transform(_part)


## True when it is gone for good.
func advance(delta: float) -> bool:
	if state == STUCK:
		transform = _bone() * _in_part
		transform.basis = transform.basis.orthonormalized()
		_shown = 1.0
	elif state == LOOSE and _lies != Quaternion.IDENTITY:
		_lie_down(delta)
	elif state == LOOSE and _speed != Vector3.ZERO:
		_speed.y -= GRAVITY * delta
		var middle: Vector3 = transform * Vector3(0.0, long * 0.5, 0.0) + _speed * delta
		if _spin.length_squared() > 0.0001:
			transform.basis = Basis(_spin.normalized(), _spin.length() * delta) * transform.basis
		transform.origin = middle - transform.basis.y * long * 0.5
		var low: float = minf(transform.origin.y, point().y)
		if low < 0.012 and _speed.y < 0.0:
			if _spin.length_squared() > 0.0001:
				# It stops at the ground, however far below it this frame would have taken it.
				transform.origin.y += 0.012 - low
			_come_to_rest()
		elif absf(transform.origin.x) > FAR_AWAY:
			_left = 0.0
	_left -= delta
	if _left < VANISH:
		# It shrinks into its point: that is what holds it.
		var left: float = clampf(_left / VANISH, 0.001, 1.0)
		var basis_now: Basis = transform.basis.orthonormalized()
		var tip: Vector3 = transform.origin + basis_now.y * long * _shown
		transform = Transform3D(basis_now * Basis.from_scale(Vector3.ONE * left), tip - basis_now.y * long * left)
		_shown = left
	return _left <= 0.0


## A straight arrow stays in the ground, a tumbling one falls flat, its long side to the camera.
func _come_to_rest() -> void:
	_speed = Vector3.ZERO
	if _spin.length_squared() < 0.0001:
		return
	var way: Vector3 = transform.basis.y
	_lies = DuelPose.aim(Vector3(1.0 if way.x >= 0.0 else -1.0, 0.0, clampf(way.z, -0.4, 0.4)).normalized(), Vector3.UP)


func _lie_down(delta: float) -> void:
	if _shown < 1.0:
		return
	var middle: Vector3 = transform * Vector3(0.0, long * 0.5, 0.0)
	transform.basis = Basis(transform.basis.get_rotation_quaternion().slerp(_lies, 1.0 - exp(-22.0 * delta)))
	middle.y = 0.014 + absf(transform.basis.y.y) * long * 0.5
	transform.origin = middle - transform.basis.y * long * 0.5
