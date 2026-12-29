class_name DuelRidePose
extends DuelPose
## Pose of a rider and the animal below. While `seat` is 1 the hips are measured from the seat and the feet from the
## stirrups, and all of it moves with the animal; at 0 they are an ordinary fighter's, on the ground.
##
## Everything of the animal is in the fighter's space (+Z ahead, metres and degrees): x leans forward or lowers,
## y turns to the left, z leans to the right. Hooves stay where they are until they are keyed, whatever the body does.

var seat: float = 1.0
## The body of the animal, from where it stands in guard, and its trunk. Nose up it turns on its haunches.
var ride: Vector3 = Vector3.ZERO
var ride_rot: Vector3 = Vector3.ZERO
## Rounds the back and brings the haunches under (degrees); negative stretches it.
var loin: float = 0.0
var neck: Vector3 = Vector3.ZERO
## Nods the head beyond what the neck does.
var poll: Vector3 = Vector3.ZERO
var jaw: float = 0.0
## 0 pricked, 1 flat back.
var ears: float = 0.0
## x lifts the tail, y swings it to the left.
var tail: Vector3 = Vector3.ZERO
## 1 moves the hooves as in a gallop: `run` is the distance covered so far, which alone decides where every hoof is.
var gait: float = 0.0
var run: float = 0.0
## Hooves on the ground from where they stand in rest: left and right, fore and hind. y lifts and folds the leg.
var hoof_fl: Vector3 = Vector3.ZERO
var hoof_fr: Vector3 = Vector3.ZERO
var hoof_hl: Vector3 = Vector3.ZERO
var hoof_hr: Vector3 = Vector3.ZERO

const RIDE_CHANNELS: Array[StringName] = [
	&"seat", &"ride", &"ride_rot", &"loin", &"neck", &"poll", &"jaw", &"ears", &"tail", &"gait", &"run",
	&"hoof_fl", &"hoof_fr", &"hoof_hl", &"hoof_hr",
]
static var _all: Array[StringName] = CHANNELS + RIDE_CHANNELS


func channels() -> Array[StringName]:
	return _all


func duplicate_pose() -> DuelPose:
	var p: DuelRidePose = DuelRidePose.new()
	p.copy_from(self)
	return p
