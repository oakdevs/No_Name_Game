class_name DuelWingPose
extends DuelRidePose
## Pose of a wyvern and its rider: a ride pose whose `hoof_hl` and `hoof_hr` are its two paws (it has no
## forelegs, `hoof_fl` and `hoof_fr` say nothing), with the wings on top.
##
## Wings are given for the left one and mirrored. The angles of a bone are where it points, seen from the trunk: x upwards from
## level, y backwards from straight out to the side, z turns it about its own length, negative with the hanging edge down.

## Upper arm, forearm and hand with its three fingers.
var wing_arm: Vector3 = Vector3(0.0, -17.0, 0.0)
var wing_fore: Vector3 = Vector3(0.0, -22.0, 0.0)
var wing_hand: Vector3 = Vector3(0.0, -23.0, 0.0)
## Degrees between the first and the last finger.
var fan: float = 78.0
## Bends the ends of the fingers downwards.
var curl: float = 0.0
## Air under the skin: metres it bulges up between the bones.
var billow: float = 0.0
## 1 beats the wings as in flight, less makes smaller strokes about the pose given above. `beat` is where in the beat they are,
## see phase(): two of them mix the short way round, so any beat can follow any other.
var flap: float = 0.0
var beat: Vector3 = Vector3.RIGHT
## 1 takes the paws off the ground and draws them up under the trunk.
var air: float = 0.0
## 1 sets the wrists on the ground, where they carry like forelegs; arm and forearm follow from that. `wrist_*` moves them from there.
var lean: float = 0.0
var wrist_l: Vector3 = Vector3.ZERO
var wrist_r: Vector3 = Vector3.ZERO
## Curls the end of the tail upwards (degrees).
var tip: float = 0.0

const WING_CHANNELS: Array[StringName] = [
	&"wing_arm", &"wing_fore", &"wing_hand", &"fan", &"curl", &"billow", &"flap", &"beat", &"air", &"tip", &"lean", &"wrist_l", &"wrist_r",
]
static var _every: Array[StringName] = CHANNELS + RIDE_CHANNELS + WING_CHANNELS


## A point of the wing beat as a direction: 0 the highest point, 0.38 the lowest, 1 the highest again.
static func phase(beat_: float) -> Vector3:
	return Vector3(cos(beat_ * TAU), sin(beat_ * TAU), 0.0)


func channels() -> Array[StringName]:
	return _every


func duplicate_pose() -> DuelPose:
	var p: DuelWingPose = DuelWingPose.new()
	p.copy_from(self)
	return p


## On the ground: it leans on its wrists, the fingers folded up and back along the flank.
func fold() -> DuelWingPose:
	lean = 1.0
	wing_arm = Vector3(-50.0, 50.0, -30.0)
	wing_fore = Vector3(-70.0, -20.0, -30.0)
	wing_hand = Vector3(17.0, 88.0, 86.0)
	fan = 29.0
	curl = 0.0
	billow = 0.0
	return self
