class_name DuelPose
extends RefCounted
## One full-body pose of a duel fighter, described by where things go instead of by joint angles.
##
## Space: +Z is towards the opponent, +Y up, -X is the fighter's right hand. Positions are in metres
## except for the hands, which are measured from their shoulder in arm lengths, in the space of the chest,
## so that the same clip fits a tall knight and a stocky goblin. Angles are degrees:
## x leans forward, y turns towards the fighter's left, z leans to the fighter's right.

## Hips offset from the standing position, and their rotation.
var hips: Vector3 = Vector3.ZERO
var hips_rot: Vector3 = Vector3.ZERO
## Chest relative to the hips.
var chest: Vector3 = Vector3.ZERO
## Head relative to a mostly level gaze at the opponent.
var head: Vector3 = Vector3.ZERO
var hand_r: Vector3 = Vector3(-0.18, -0.66, 0.58)
var hand_l: Vector3 = Vector3(0.18, -0.66, 0.58)
## Orientation of the weapon (+Y to the tip, +Z to the edge) and of the shield (+Z out of the face).
var weapon: Quaternion = Quaternion.IDENTITY
var shield: Quaternion = Quaternion.IDENTITY
## How far the weapon has slid up through the hand, in metres.
var slide: float = 0.0
## 1 when the second hand holds the weapon too, and how far up the shaft from the first hand it does so.
var two_hand: float = 0.0
var apart: float = -0.15
## How far a bow string is pulled back. With `two_hand` the hand without the bow is on that string.
var draw: float = 0.0
## Foot offsets from the standing position. Rotation: x lifts the heel, y turns the toes to the left.
var foot_l: Vector3 = Vector3.ZERO
var foot_r: Vector3 = Vector3.ZERO
var foot_l_rot: Vector3 = Vector3.ZERO
var foot_r_rot: Vector3 = Vector3.ZERO
## Vertical stretch of the body, sideways squash follows.
var stretch: float = 1.0
## A weapon stuck in the ground: 1 pins the point `plant_on` (in the weapon's own space) to `plant_at`, so that
## the hands go to the shaft instead of the shaft to the hands.
var plant: float = 0.0
var plant_at: Vector3 = Vector3.ZERO
var plant_on: Vector3 = Vector3.ZERO
## 1 lets arms, weapon and shield sink to the ground under their own weight.
var limp: float = 0.0
## How much the head keeps level (0 follows the chest completely, for a fallen body).
var gaze: float = 0.6

const CHANNELS: Array[StringName] = [
	&"hips", &"hips_rot", &"chest", &"head", &"hand_r", &"hand_l", &"weapon", &"shield", &"slide",
	&"two_hand", &"apart", &"draw", &"foot_l", &"foot_r", &"foot_l_rot", &"foot_r_rot", &"stretch", &"gaze", &"plant", &"plant_at", &"plant_on", &"limp",
]


## Every channel of this kind of pose. A rider's has more of them, see DuelRidePose.
func channels() -> Array[StringName]:
	return CHANNELS


func copy_from(other: DuelPose) -> void:
	for c: StringName in channels():
		set(c, other.get(c))


func duplicate_pose() -> DuelPose:
	var p: DuelPose = DuelPose.new()
	p.copy_from(self)
	return p


## Rotation of something long held in a hand: `dir` is where the tip points, `edge` where it cuts.
static func aim(dir: Vector3, edge: Vector3) -> Quaternion:
	var y: Vector3 = dir.normalized()
	var z: Vector3 = edge - y * edge.dot(y)
	if z.length_squared() < 0.0001:
		z = Vector3.RIGHT - y * y.x
	z = z.normalized()
	return Basis(y.cross(z), y, z).get_rotation_quaternion()


## Rotation of a shield whose face looks along `face`.
static func face(dir: Vector3, up: Vector3 = Vector3.UP) -> Quaternion:
	var z: Vector3 = dir.normalized()
	var x: Vector3 = up.cross(z).normalized()
	return Basis(x, z.cross(x), z).get_rotation_quaternion()


static func mix(a: Variant, b: Variant, t: float) -> Variant:
	if a is Quaternion:
		return (a as Quaternion).slerp(b as Quaternion, t)
	if a is Vector3:
		return (a as Vector3).lerp(b as Vector3, t)
	return lerpf(float(a), float(b), t)
