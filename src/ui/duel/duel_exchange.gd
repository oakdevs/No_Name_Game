class_name DuelExchange
extends RefCounted
## One blow between two fighters, worked out before it starts: which clips both play and when, fitted to their
## real bodies and weapons. The theatre plays it; the camera asks it where everything is about to be.
##
## Both timelines count from the start of the attack. Until `contact` the target may already brace, dodge or
## be caught in the open; from `contact` on it reacts.

const SAMPLE: float = 1.0 / 30.0
## Smallest gap left between a blade and the fighter it misses, whatever the size of the weapon.
const DAYLIGHT: float = 0.10
## How deep a hit goes into the body it strikes.
const DEPTH: float = 0.08

var attacker: DuelActor = null
var target: DuelActor = null
var outcome: String = "hit"
var crit: bool = false
var lethal: bool = false
var contact: float = 0.0
var attack: DuelClip = null
## What the attacker does from the contact on when the blow is stopped; null when the attack swings through.
var rebound: DuelClip = null
## What the target does shortly before the contact, and when it starts.
var brace: DuelClip = null
var brace_at: float = 0.0
## What the target does from the contact on; null when it simply goes on with `brace`.
var reaction: DuelClip = null

var _seen: float = 0.0


class _Line:
	## One fighter's clips: [starting time, clip, pose at the start].
	var actor: DuelActor = null
	var parts: Array[Array] = []

	func add(time: float, clip: DuelClip) -> void:
		if clip != null:
			parts.append([time, clip, actor.current_pose() if parts.is_empty() else pose_at(time)])

	func pose_at(time: float) -> DuelPose:
		var out: DuelPose = actor.current_pose()
		for part: Array in parts:
			if time >= float(part[0]) or part == parts[0]:
				var clip: DuelClip = part[1]
				if time - float(part[0]) >= clip.length:
					out.copy_from(actor.guard_pose())
				elif time >= float(part[0]):
					clip.sample(time - float(part[0]), part[2], actor.guard_pose(), out)
		return out

var _attacker_line: _Line = _Line.new()
var _target_line: _Line = _Line.new()


func _init(from: DuelActor, to: DuelActor, what: String, critical: bool, kills: bool) -> void:
	attacker = from
	target = to
	outcome = what
	crit = critical
	lethal = kills and what == "hit"
	_attacker_line.actor = attacker
	_target_line.actor = target
	var stop: float = 0.0
	if outcome == "block":
		brace = DuelClips.block(target.rig.has_shield, target.style)
		stop = _guard_front()
	else:
		brace = DuelClips.caught(target.style)
		stop = _body_front()
	attack = attacker.fitted_attack(crit, stop, outcome == "block" and target.rig.has_shield, outcome != "block")
	contact = attack.time_of(&"contact")
	_attacker_line.add(0.0, attack)
	match outcome:
		"block":
			rebound = attacker.rebound()
			_attacker_line.add(contact, rebound)
			brace_at = contact - DuelClips.BLOCK_LEAD
		"miss":
			brace_at = contact - DuelClips.DODGE_LEAD
			brace = DuelClips.dodge(_room_to_dodge())
		_:
			brace_at = contact - DuelClips.caught_lead(target.style)
			if lethal:
				reaction = DuelClips.death(crit, target.style)
			else:
				reaction = DuelClips.heavy_hit(target.style) if crit else DuelClips.flinch(target.style)
	_target_line.add(brace_at, brace)
	_target_line.add(contact, reaction)
	attacker.restore()
	target.restore()


## Where along the stage the target's shield or weapon will be when it meets the blow.
func _guard_front() -> float:
	target.solve_clip(brace, DuelClips.BLOCK_LEAD)
	return target.guard_mark().x


## Where along the stage an unprotected target's body is met by the blow.
func _body_front() -> float:
	target.solve_clip(brace, DuelClips.caught_lead(target.style))
	var forward: float = attacker.facing().x
	var front: float = INF
	for q: Vector3 in target.outline(["chest"]):
		front = minf(front, q.x * forward)
	return (front + DEPTH) * forward


## The compass direction a blow is watched from, in degrees: more from behind the one who strikes.
static func watched_from(attacker_side: float, critical: bool = false) -> float:
	return -26.0 * attacker_side if critical else 10.0 - 5.0 * attacker_side


## How much further than usual the target has to spring back so that light shows between it and the weapon,
## as seen by the camera.
func _room_to_dodge() -> float:
	var side: float = attacker.facing().x
	var angle: float = deg_to_rad(watched_from(side, crit))
	var forward: Vector3 = Vector3(cos(angle), 0.0, -sin(angle)) * side
	var wanted: float = clampf(attacker.rig.blade_width, DAYLIGHT, 0.20) + (0.04 if crit else 0.0)
	var reaches: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(-6, 13):
		attacker.solve_clip(attack, contact + float(i) / 60.0)
		var reach: float = -INF
		for q: Vector3 in attacker.outline(["weapon"]):
			reach = maxf(reach, q.dot(forward))
		reaches.append(reach)
	var more: float = 0.0
	for _pass: int in range(3):
		var clip: DuelClip = DuelClips.dodge(more)
		var gap: float = INF
		for i: int in range(-6, 13):
			target.solve_clip(clip, contact + float(i) / 60.0 - brace_at)
			for q: Vector3 in target.outline():
				gap = minf(gap, q.dot(forward) - reaches[i + 6])
		more = maxf(more + wanted - gap, -0.10)
		if absf(wanted - gap) < 0.01:
			break
	return more


## Poses both fighters as they will be `time` after the start of the attack (for looking ahead).
func solve(time: float) -> void:
	attacker.solve_pose(_attacker_line.pose_at(time))
	target.solve_pose(_target_line.pose_at(time))


## Outlines of both fighters at every moment up to `until` that has not been asked for yet.
func coming(until: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	until = minf(until, length())
	while _seen <= until:
		solve(_seen)
		out.append_array(attacker.outline(DuelRig.OUTLINE))
		out.append_array(target.outline(DuelRig.OUTLINE))
		_seen += SAMPLE
	if not out.is_empty():
		attacker.restore()
		target.restore()
	return out


## Asks for the moments from `time` on again, for a new camera shot.
func look_from(time: float) -> void:
	_seen = maxf(0.0, time)


## Time since the start of the attack, on the attacker's own clock.
func time() -> float:
	if attacker.is_playing(attack):
		return attacker.clip_time()
	if rebound != null and attacker.is_playing(rebound):
		return contact + attacker.clip_time()
	return length()


func length() -> float:
	var end: float = attack.length if rebound == null else contact + rebound.length
	# A fallen body stays as it is; the last key of its clip is far away.
	end = maxf(end, brace_at + brace.length)
	return maxf(end, contact + (reaction.time_of(&"still", reaction.length) if reaction != null else 0.0))
